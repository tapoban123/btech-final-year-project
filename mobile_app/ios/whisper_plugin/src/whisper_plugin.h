#pragma once

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#define WHISPER_EXPORT __declspec(dllexport)
#else
#define WHISPER_EXPORT __attribute__((visibility("default")))
#endif

/**
 * Transcribes a 16kHz mono PCM WAV audio file using a GGML Whisper model file.
 *
 * @param model_path Path to ggml-base.bin model on the device filesystem.
 * @param wav_path Path to the 16kHz mono WAV audio file to transcribe.
 * @param output_txt_path Path where the output transcription .txt file will be written.
 * @param language Language code (e.g. "auto", "en", "hi", "bn").
 * @return 0 on success, or non-zero error code.
 */
WHISPER_EXPORT int whisper_transcribe_file(
    const char* model_path,
    const char* wav_path,
    const char* output_txt_path,
    const char* language
);

/**
 * Check if the native whisper plugin is loaded and available.
 * @return 1 if available, 0 otherwise.
 */
WHISPER_EXPORT int whisper_plugin_is_available(void);

#ifdef __cplusplus
}
#endif
