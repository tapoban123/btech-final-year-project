#include "whisper_plugin.h"
#include "whisper.h"

#define DR_WAV_IMPLEMENTATION
#include "dr_wav.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <fstream>
#include <iostream>
#include <thread>
#include <algorithm>

#if defined(__ANDROID__)
#include <android/log.h>
#define LOG_TAG "WhisperPlugin"
#define LOGI(...) do { __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__); } while(0)
#define LOGE(...) do { __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__); } while(0)
#else
#include <cstdio>
#define LOGI(...) do { printf(__VA_ARGS__); fflush(stdout); } while(0)
#define LOGE(...) do { fprintf(stderr, __VA_ARGS__); fflush(stderr); } while(0)
#endif

static void whisper_custom_logger(enum ggml_log_level level, const char * text, void * user_data) {
    (void)level;
    (void)user_data;
    if (text) {
#if defined(__ANDROID__)
        __android_log_print(ANDROID_LOG_INFO, "WhisperEngine", "%s", text);
#else
        fputs(text, stdout);
        fflush(stdout);
#endif
    }
}

extern "C" {

WHISPER_EXPORT int whisper_plugin_is_available(void) {
    return 1;
}

WHISPER_EXPORT int whisper_transcribe_file(
    const char* model_path,
    const char* wav_path,
    const char* output_txt_path,
    const char* language
) {
    // Route internal whisper.cpp engine logs to debug console with immediate flush
    whisper_log_set(whisper_custom_logger, nullptr);

    LOGI("[WhisperPlugin] Starting on-device transcription:\n  Model: %s\n  Audio: %s\n  Output: %s\n  Language: %s\n",
         model_path ? model_path : "null",
         wav_path ? wav_path : "null",
         output_txt_path ? output_txt_path : "null",
         language ? language : "auto");

    if (!model_path || strlen(model_path) == 0) {
        LOGE("[WhisperPlugin] Error: Empty model path\n");
        return 1;
    }

    if (!wav_path || strlen(wav_path) == 0) {
        LOGE("[WhisperPlugin] Error: Empty wav path\n");
        return 2;
    }

    if (!output_txt_path || strlen(output_txt_path) == 0) {
        LOGE("[WhisperPlugin] Error: Empty output txt path\n");
        return 3;
    }

    // 1. Read WAV audio samples using dr_wav
    drwav wav;
    if (!drwav_init_file(&wav, wav_path, nullptr)) {
        LOGE("[WhisperPlugin] Error: Failed to open WAV file at %s\n", wav_path);
        return 4;
    }

    if (wav.channels != 1 && wav.channels != 2) {
        LOGE("[WhisperPlugin] Error: Audio must be mono or stereo. Found channels: %u\n", wav.channels);
        drwav_uninit(&wav);
        return 5;
    }

    if (wav.sampleRate != 16000) {
        LOGE("[WhisperPlugin] Error: Audio must be 16000 Hz. Found sample rate: %u\n", wav.sampleRate);
        drwav_uninit(&wav);
        return 6;
    }

    const uint64_t n_frames = wav.totalPCMFrameCount;
    if (n_frames == 0) {
        LOGE("[WhisperPlugin] Error: Audio contains 0 PCM frames\n");
        drwav_uninit(&wav);
        return 7;
    }

    std::vector<int16_t> pcm16(n_frames * wav.channels);
    drwav_read_pcm_frames_s16(&wav, n_frames, pcm16.data());
    drwav_uninit(&wav);

    // Convert 16-bit integer PCM to normalized 32-bit float [-1.0f, 1.0f]
    std::vector<float> pcmf32(n_frames);
    if (wav.channels == 1) {
        for (uint64_t i = 0; i < n_frames; i++) {
            pcmf32[i] = float(pcm16[i]) / 32768.0f;
        }
    } else {
        for (uint64_t i = 0; i < n_frames; i++) {
            pcmf32[i] = float(pcm16[2 * i] + pcm16[2 * i + 1]) / 65536.0f;
        }
    }

    LOGI("[WhisperPlugin] Loaded %llu audio samples (%.2f seconds)\n",
         (unsigned long long)n_frames, (double)n_frames / 16000.0);

    // 2. Initialize Whisper context with model from model_path
    struct whisper_context_params cparams = whisper_context_default_params();
    struct whisper_context* ctx = whisper_init_from_file_with_params(model_path, cparams);
    if (!ctx) {
        LOGE("[WhisperPlugin] Error: Failed to initialize whisper context from model %s\n", model_path);
        return 8;
    }

    // 3. Configure inference parameters
    struct whisper_full_params params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    params.print_progress = false;
    params.print_special = false;
    params.print_realtime = false;
    params.print_timestamps = false;
    params.translate = false;
    params.no_context = true;
    params.single_segment = false;
    params.suppress_blank = true;
    params.suppress_non_speech_tokens = true;

    // Use up to 4 threads for mobile CPU inference
    int max_threads = (int)std::thread::hardware_concurrency();
    params.n_threads = std::max(1, std::min(4, max_threads));

    const char* lang = (language && strlen(language) > 0) ? language : "auto";
    params.language = lang;
    // NOTE: detect_language must remain false!
    // When params.language is "auto", whisper.cpp auto-detects language internally
    // and continues decoding. If detect_language is true, whisper_full exits early
    // without transcribing.
    params.detect_language = false;

    LOGI("[WhisperPlugin] Running whisper_full with %d threads, language: %s\n", params.n_threads, lang);

    // 4. Run Whisper inference
    int ret = whisper_full(ctx, params, pcmf32.data(), pcmf32.size());
    if (ret != 0) {
        LOGE("[WhisperPlugin] Error: whisper_full failed with code %d\n", ret);
        whisper_free(ctx);
        return 9;
    }

    // 5. Collect transcribed text from segments
    const int n_segments = whisper_full_n_segments(ctx);
    std::string full_text;
    for (int i = 0; i < n_segments; ++i) {
        const char* segment_text = whisper_full_get_segment_text(ctx, i);
        if (segment_text) {
            full_text += segment_text;
        }
    }

    whisper_free(ctx);

    // Strip [BLANK_AUDIO] or non-speech markers
    const std::string blank_marker = "[BLANK_AUDIO]";
    size_t pos = 0;
    while ((pos = full_text.find(blank_marker, pos)) != std::string::npos) {
        full_text.erase(pos, blank_marker.length());
    }

    // Trim leading and trailing whitespace
    size_t first = full_text.find_first_not_of(" \t\n\r");
    if (first == std::string::npos) {
        full_text = "[No speech detected]";
    } else {
        size_t last = full_text.find_last_not_of(" \t\n\r");
        full_text = full_text.substr(first, (last - first + 1));
    }

    LOGI("[WhisperPlugin] Transcription finished. Output length: %zu characters\nText: %s\n",
         full_text.length(), full_text.c_str());

    // 6. Write to output text file
    std::ofstream out(output_txt_path, std::ios::out | std::ios::trunc);
    if (!out.is_open()) {
        LOGE("[WhisperPlugin] Error: Failed to open output file for writing: %s\n", output_txt_path);
        return 10;
    }

    out << full_text << "\n";
    out.close();

    LOGI("[WhisperPlugin] Transcript successfully written to %s\n", output_txt_path);
    return 0; // Success
}

} // extern "C"
