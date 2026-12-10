import AVFoundation
import ScreenCaptureKit
import CoreMedia

enum RecorderError: Error {
    case engineError(String)
}

final class AudioRecorder {
    private let engine = AVAudioEngine()
    private var micFile: AVAudioFile?
    private var stream: SCStream?
    private var streamOutput: SystemAudioStreamOutput?
    private(set) var isRecording = false

    private var micURL: URL?
    private var systemURL: URL?

    /// Starts recording the microphone, and (if enabled) system audio via ScreenCaptureKit.
    /// `completion` is called once the mic is confirmed recording (system audio starts async).
    func start(sessionTempDir: URL, captureSystemAudio: Bool, completion: @escaping (Bool) -> Void) {
        guard !isRecording else {
            completion(false)
            return
        }
        try? FileManager.default.createDirectory(at: sessionTempDir, withIntermediateDirectories: true)

        let micURL = sessionTempDir.appendingPathComponent("mic.caf")
        self.micURL = micURL
        self.systemURL = nil

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            NSLog("ATR: no hay entrada de micrófono disponible")
            completion(false)
            return
        }

        do {
            micFile = try AVAudioFile(forWriting: micURL, settings: inputFormat.settings)
        } catch {
            NSLog("ATR: no se pudo crear archivo de mic: \(error)")
            completion(false)
            return
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
            try? self?.micFile?.write(from: buffer)
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            NSLog("ATR: no se pudo iniciar AVAudioEngine: \(error)")
            completion(false)
            return
        }

        isRecording = true

        guard captureSystemAudio else {
            completion(true)
            return
        }

        let systemURL = sessionTempDir.appendingPathComponent("system.caf")
        self.systemURL = systemURL

        Task {
            await self.startSystemAudioCapture(outputURL: systemURL)
            completion(true)
        }
    }

    private func startSystemAudioCapture(outputURL: URL) async {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first else {
                NSLog("ATR: no se encontró pantalla para capturar audio del sistema")
                return
            }
            let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000
            config.channelCount = 2
            config.width = 2
            config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            config.queueDepth = 5

            let output = SystemAudioStreamOutput(fileURL: outputURL)
            self.streamOutput = output

            let stream = SCStream(filter: filter, configuration: config, delegate: nil)
            try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: DispatchQueue(label: "com.grabador.audio.sc"))
            try await stream.startCapture()
            self.stream = stream
        } catch {
            NSLog("ATR: no se pudo capturar audio del sistema (revisa permiso de Grabación de pantalla): \(error)")
            self.stream = nil
        }
    }

    func stop(completion: @escaping (_ micURL: URL?, _ systemURL: URL?) -> Void) {
        guard isRecording else {
            completion(nil, nil)
            return
        }
        isRecording = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        micFile = nil

        let finishedMicURL = micURL
        let finishedSystemURL = systemURL

        if let stream = stream {
            Task {
                try? await stream.stopCapture()
                self.stream = nil
                self.streamOutput?.close()
                self.streamOutput = nil
                completion(finishedMicURL, finishedSystemURL)
            }
        } else {
            completion(finishedMicURL, nil)
        }
    }
}

/// Receives system audio sample buffers from ScreenCaptureKit and writes them to disk.
/// ScreenCaptureKit delivers non-interleaved Float32 buffers; AVAudioFile only writes
/// interleaved data, so each buffer is converted before being written.
final class SystemAudioStreamOutput: NSObject, SCStreamOutput {
    private let fileURL: URL
    private var file: AVAudioFile?
    private var converter: AVAudioConverter?
    private var interleavedFormat: AVAudioFormat?
    private let lock = NSLock()

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }
        guard let pcmBuffer = AVAudioPCMBuffer.from(sampleBuffer: sampleBuffer) else { return }

        lock.lock()
        defer { lock.unlock() }

        if file == nil {
            guard let outFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: pcmBuffer.format.sampleRate,
                channels: pcmBuffer.format.channelCount,
                interleaved: true
            ) else { return }
            interleavedFormat = outFormat
            converter = AVAudioConverter(from: pcmBuffer.format, to: outFormat)
            do {
                file = try AVAudioFile(
                    forWriting: fileURL,
                    settings: outFormat.settings,
                    commonFormat: .pcmFormatFloat32,
                    interleaved: true
                )
            } catch {
                NSLog("ATR: no se pudo crear archivo de audio del sistema: \(error)")
                return
            }
        }

        guard let converter = converter, let outFormat = interleavedFormat,
              let converted = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: pcmBuffer.frameLength) else { return }

        var error: NSError?
        var consumed = false
        converter.convert(to: converted, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return pcmBuffer
        }
        if let error = error {
            NSLog("ATR: error convirtiendo audio del sistema: \(error)")
            return
        }
        do {
            try file?.write(from: converted)
        } catch {
            NSLog("ATR: error escribiendo audio convertido: \(error)")
        }
    }

    func close() {
        lock.lock()
        file = nil
        converter = nil
        lock.unlock()
    }
}

extension AVAudioPCMBuffer {
    static func from(sampleBuffer: CMSampleBuffer) -> AVAudioPCMBuffer? {
        guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer) else {
            NSLog("ATR: sin formatDescription")
            return nil
        }
        guard let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
            NSLog("ATR: sin ASBD")
            return nil
        }
        guard let format = AVAudioFormat(streamDescription: asbdPtr) else {
            NSLog("ATR: AVAudioFormat(streamDescription:) devolvió nil")
            return nil
        }

        let numSamples = CMSampleBufferGetNumSamples(sampleBuffer)
        guard numSamples > 0,
              let pcmBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(numSamples)) else {
            NSLog("ATR: numSamples=\(numSamples) o no se pudo crear AVAudioPCMBuffer")
            return nil
        }
        pcmBuffer.frameLength = AVAudioFrameCount(numSamples)

        var blockBuffer: CMBlockBuffer?
        var sizeNeeded = 0
        let sizeStatus = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: &sizeNeeded,
            bufferListOut: nil,
            bufferListSize: 0,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: nil
        )
        guard sizeStatus == noErr, sizeNeeded > 0 else {
            NSLog("ATR: no se pudo calcular tamaño de AudioBufferList (status=\(sizeStatus))")
            return nil
        }

        let rawListPointer = UnsafeMutableRawPointer.allocate(byteCount: sizeNeeded, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { rawListPointer.deallocate() }
        let ablPointer = rawListPointer.bindMemory(to: AudioBufferList.self, capacity: 1)

        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: ablPointer,
            bufferListSize: sizeNeeded,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: &blockBuffer
        )
        guard status == noErr else {
            NSLog("ATR: CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer falló (status=\(status))")
            return nil
        }

        let srcBuffers = UnsafeMutableAudioBufferListPointer(ablPointer)
        let dstBuffers = UnsafeMutableAudioBufferListPointer(pcmBuffer.mutableAudioBufferList)
        guard srcBuffers.count == dstBuffers.count else {
            NSLog("ATR: número de buffers no coincide src=\(srcBuffers.count) dst=\(dstBuffers.count)")
            return nil
        }
        for i in 0..<srcBuffers.count {
            guard let srcData = srcBuffers[i].mData, let dstData = dstBuffers[i].mData else { continue }
            let byteCount = min(Int(srcBuffers[i].mDataByteSize), Int(dstBuffers[i].mDataByteSize))
            memcpy(dstData, srcData, byteCount)
        }

        _ = blockBuffer
        return pcmBuffer
    }
}
