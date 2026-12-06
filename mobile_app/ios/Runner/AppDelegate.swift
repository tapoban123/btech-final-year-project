import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let audioConverterChannelName = "com.tapobanray.omnidocai/audio_converter"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: audioConverterChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "convertToWav16k" {
        guard
          let args = call.arguments as? [String: Any],
          let inputPath = args["inputPath"] as? String,
          let outputPath = args["outputPath"] as? String,
          !inputPath.isEmpty,
          !outputPath.isEmpty
        else {
          result(
            FlutterError(
              code: "INVALID_ARGS",
              message: "Both inputPath and outputPath are required",
              details: nil
            )
          )
          return
        }

        DispatchQueue.global(qos: .userInitiated).async {
          do {
            try NativeAudioConverter.convertToWav16k(
              inputPath: inputPath,
              outputPath: outputPath
            )
            DispatchQueue.main.async {
              result(outputPath)
            }
          } catch {
            DispatchQueue.main.async {
              result(
                FlutterError(
                  code: "AUDIO_CONVERSION_FAILED",
                  message: error.localizedDescription,
                  details: nil
                )
              )
            }
          }
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

private enum NativeAudioConverter {
  static func convertToWav16k(inputPath: String, outputPath: String) throws {
    let inputURL = URL(fileURLWithPath: inputPath)
    let outputURL = URL(fileURLWithPath: outputPath)
    let fileManager = FileManager.default

    guard fileManager.fileExists(atPath: inputPath) else {
      throw NSError(
        domain: "AudioConverter",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Input audio file does not exist: \(inputPath)"]
      )
    }

    let parentDir = outputURL.deletingLastPathComponent()
    if !fileManager.fileExists(atPath: parentDir.path) {
      try fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)
    }
    if fileManager.fileExists(atPath: outputPath) {
      try fileManager.removeItem(at: outputURL)
    }

    let asset = AVURLAsset(url: inputURL)
    let audioTracks = asset.tracks(withMediaType: .audio)
    guard !audioTracks.isEmpty else {
      throw NSError(
        domain: "AudioConverter",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "No audio track found in \(inputPath)"]
      )
    }

    let reader = try AVAssetReader(asset: asset)
    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: 16000.0,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]

    let readerOutput = AVAssetReaderAudioMixOutput(
      audioTracks: audioTracks,
      audioSettings: outputSettings
    )
    readerOutput.alwaysCopiesSampleData = false

    guard reader.canAdd(readerOutput) else {
      throw NSError(
        domain: "AudioConverter",
        code: 3,
        userInfo: [NSLocalizedDescriptionKey: "Cannot attach AVAssetReaderAudioMixOutput"]
      )
    }
    reader.add(readerOutput)

    guard reader.startReading() else {
      throw reader.error ?? NSError(
        domain: "AudioConverter",
        code: 4,
        userInfo: [NSLocalizedDescriptionKey: "AVAssetReader failed to start reading"]
      )
    }

    fileManager.createFile(atPath: outputPath, contents: Data(count: 44))
    let handle = try FileHandle(forUpdating: outputURL)
    var pcmDataBytes: UInt32 = 0

    do {
      handle.seek(toFileOffset: 44)

      while reader.status == .reading {
        guard let sampleBuffer = readerOutput.copyNextSampleBuffer() else {
          break
        }
        defer { CMSampleBufferInvalidate(sampleBuffer) }

        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else {
          continue
        }

        var totalLength = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        let status = CMBlockBufferGetDataPointer(
          blockBuffer,
          atOffset: 0,
          lengthAtOffsetOut: nil,
          totalLengthOut: &totalLength,
          dataPointerOut: &dataPointer
        )

        if status == kCMBlockBufferNoErr, let ptr = dataPointer, totalLength > 0 {
          let chunk = Data(bytes: ptr, count: totalLength)
          handle.write(chunk)
          pcmDataBytes &+= UInt32(totalLength)
        }
      }

      if reader.status == .failed {
        throw reader.error ?? NSError(
          domain: "AudioConverter",
          code: 5,
          userInfo: [NSLocalizedDescriptionKey: "Audio conversion reader failed"]
        )
      }

      guard pcmDataBytes > 0 else {
        throw NSError(
          domain: "AudioConverter",
          code: 6,
          userInfo: [NSLocalizedDescriptionKey: "Decoded audio produced 0 PCM bytes"]
        )
      }

      let header = buildWavHeader(dataSize: pcmDataBytes, sampleRate: 16000)
      handle.seek(toFileOffset: 0)
      handle.write(header)
      handle.closeFile()
    } catch {
      handle.closeFile()
      try? fileManager.removeItem(at: outputURL)
      throw error
    }
  }

  private static func buildWavHeader(dataSize: UInt32, sampleRate: UInt32) -> Data {
    let channels: UInt16 = 1
    let bitsPerSample: UInt16 = 16
    let byteRate: UInt32 = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
    let blockAlign: UInt16 = channels * (bitsPerSample / 8)
    let chunkSize: UInt32 = 36 + dataSize

    var data = Data()
    data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
    data.append(contentsOf: withUnsafeBytes(of: chunkSize.littleEndian) { Array($0) })
    data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
    data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
    var subchunk1Size: UInt32 = 16
    data.append(contentsOf: withUnsafeBytes(of: subchunk1Size.littleEndian) { Array($0) })
    var audioFormat: UInt16 = 1 // PCM
    data.append(contentsOf: withUnsafeBytes(of: audioFormat.littleEndian) { Array($0) })
    var ch = channels.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: ch) { Array($0) })
    var sr = sampleRate.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: sr) { Array($0) })
    var br = byteRate.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: br) { Array($0) })
    var ba = blockAlign.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: ba) { Array($0) })
    var bps = bitsPerSample.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: bps) { Array($0) })
    data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
    var ds = dataSize.littleEndian
    data.append(contentsOf: withUnsafeBytes(of: ds) { Array($0) })
    return data
  }
}
