import Accelerate
import AppKit
import AVFoundation
import AudioToolbox
import CoreAudio
import CoreMedia
import os

// MARK: - Audio routing

final class AudioRouter: @unchecked Sendable {
    struct Stats {
        var voicedTotal: Double
        var silenceRun: Double
        var sinceGap: Double
        var recentVoiced: Double
    }

    static let gapSeconds = 1.5

    private struct RingItem {
        let buffer: AVAudioPCMBuffer
        let seconds: Double
        let voiced: Bool
    }

    private struct Snapshot {
        var peak: Float = 0
        var fed: Double = 0
        var silenceRun: Double = 0
        var pause: (end: Double, length: Double) = (0, 0)
        var gateThreshold: Float = VoiceGate.fixed
    }

    private let queue = DispatchQueue(label: "com.wquguru.cicada.audio", qos: .userInitiated)
    private let snapshotLock = OSAllocatedUnfairLock(initialState: Snapshot())
    private let converter = PCMConverter()
    private var format: AVAudioFormat?
    private var sink: RecognitionStream?
    private var ring: [RingItem] = []
    private var ringHead = 0
    private var ringSeconds = 0.0
    private var ringLimit = 10.0
    func holdAudio(_ seconds: Double) {
        queue.async { [self] in ringLimit = seconds }
    }
    private var activity = VoiceActivity(gap: AudioRouter.gapSeconds)

    private let voiceConverter = PCMConverter()
    private let voiceFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    private var voiceCapture = false
    private let voiceLimit = 90.0
    private let voiceCapacity = 90 * 16_000 + 16_000
    private var voiceRing: [Float] = []
    private var voiceHead = 0
    private var voiceCount = 0
    private var voiceStart = 0.0
    private var int16Scratch: [Float] = []

    func setVoiceCapture(_ on: Bool) {
        queue.async { [self] in
            voiceCapture = on
            if !on {
                voiceRing = []
                voiceHead = 0
                voiceCount = 0
                voiceStart = 0
            }
        }
    }

    func voiceSamples(from start: Double, to end: Double) -> [Float]? {
        queue.sync {
            let a = Int(((start - voiceStart) * 16000).rounded()), b = Int(((end - voiceStart) * 16000).rounded())
            guard a >= 0, b > a, b <= voiceCount + 1600 else { return nil }
            let hi = min(b, voiceCount, a + Int(Voiceprints.maxSeconds * 16000))
            guard hi > a, !voiceRing.isEmpty else { return nil }
            let count = hi - a
            var out = [Float](repeating: 0, count: count)
            let cap = voiceRing.count
            let startIdx = (voiceHead + a) % cap
            let first = min(count, cap - startIdx)
            out.withUnsafeMutableBufferPointer { dst in
                voiceRing.withUnsafeBufferPointer { src in
                    dst.baseAddress!.update(from: src.baseAddress! + startIdx, count: first)
                    if first < count {
                        (dst.baseAddress! + first).update(from: src.baseAddress!, count: count - first)
                    }
                }
            }
            return out
        }
    }

    private func appendVoiceSamples(_ ptr: UnsafePointer<Float>, count: Int) {
        guard count > 0 else { return }
        if voiceRing.isEmpty { voiceRing = [Float](repeating: 0, count: voiceCapacity) }
        if voiceCount == 0 { voiceStart = fed }
        let cap = voiceRing.count
        var srcOffset = 0
        var remaining = count
        if remaining >= cap {
            let skip = remaining - cap
            srcOffset += skip
            remaining = cap
            voiceStart += Double(voiceCount + skip) / 16000
            voiceHead = 0
            voiceCount = 0
        }
        let overflow = voiceCount + remaining - cap
        if overflow > 0 {
            voiceHead = (voiceHead + overflow) % cap
            voiceCount -= overflow
            voiceStart += Double(overflow) / 16000
        }
        let writeStart = (voiceHead + voiceCount) % cap
        let first = min(remaining, cap - writeStart)
        voiceRing.withUnsafeMutableBufferPointer { dst in
            (dst.baseAddress! + writeStart).update(from: ptr + srcOffset, count: first)
            if first < remaining {
                dst.baseAddress!.update(from: ptr + srcOffset + first, count: remaining - first)
            }
        }
        voiceCount += remaining
        let limit = Int(voiceLimit * 16000)
        let over = voiceCount - limit
        if over > 16000 {
            voiceHead = (voiceHead + over) % cap
            voiceCount -= over
            voiceStart += Double(over) / 16000
        }
    }

    private func keepVoice(_ mono: AVAudioPCMBuffer, converted: AVAudioPCMBuffer) {
        guard voiceCapture, sink != nil else { return }
        if converted.format.sampleRate == 16000 && converted.format.channelCount == 1 {
            let n = Int(converted.frameLength)
            guard n > 0 else { return }
            if converted.format.commonFormat == .pcmFormatFloat32, let d = converted.floatChannelData {
                appendVoiceSamples(d[0], count: n)
                return
            }
            if converted.format.commonFormat == .pcmFormatInt16, let d = converted.int16ChannelData {
                if int16Scratch.count < n { int16Scratch = [Float](repeating: 0, count: max(n, 2048)) }
                var scale: Float = 1.0 / 32768.0
                int16Scratch.withUnsafeMutableBufferPointer { dst in
                    vDSP_vflt16(d[0], 1, dst.baseAddress!, 1, vDSP_Length(n))
                    vDSP_vsmul(dst.baseAddress!, 1, &scale, dst.baseAddress!, 1, vDSP_Length(n))
                    appendVoiceSamples(dst.baseAddress!, count: n)
                }
                return
            }
        }
        guard let b = voiceConverter.convert(mono, to: voiceFormat), let d = b.floatChannelData else { return }
        appendVoiceSamples(d[0], count: Int(b.frameLength))
    }

    private var onLoud: (() -> Void)?
    func setOnLoud(_ f: (() -> Void)?) { queue.async { [self] in onLoud = f } }

    private var recordURL: URL?
    private var recorder: AVAudioFile?
    private var recordStart: Date?
    private var recordedFrames: AVAudioFramePosition = 0

    func setRoomGate(_ on: Bool) {
        queue.async { [self] in
            activity.gate = VoiceGate(adaptive: on)
            let thr = activity.gate.threshold
            snapshotLock.withLock { $0.gateThreshold = thr }
        }
    }

    func gateThreshold() -> Float { snapshotLock.withLock { $0.gateThreshold } }

    func takeLevel() -> Float {
        snapshotLock.withLock { s in
            defer { s.peak = 0 }
            return s.peak
        }
    }

    func push(_ mono: AVAudioPCMBuffer) {
        queue.async { [self] in process(mono) }
    }

    private func process(_ mono: AVAudioPCMBuffer) {
        let n = Int(mono.frameLength)
        guard n > 0, let data = mono.floatChannelData else { return }
        let seconds = Double(n) / mono.format.sampleRate
        let (voiced, rms) = activity.feedWithRMS(UnsafeBufferPointer(start: data[0], count: n), rate: mono.format.sampleRate,
                                                 clock: fed, pauses: sink != nil)
        if let onLoud, rms >= activity.gate.threshold { onLoud() }

        let converted = format.flatMap { converter.convert(mono, to: $0) }
        if let converted {
            sink?.append(converted)
            keepVoice(mono, converted: converted)
            if sink != nil { fed += seconds }
            record(converted)
            ring.append(RingItem(buffer: converted, seconds: seconds, voiced: voiced))
            ringSeconds += seconds
            while ringSeconds > ringLimit, ringHead < ring.count {
                ringSeconds -= ring[ringHead].seconds
                ringHead += 1
            }
            if ringHead >= 256, ringHead * 2 >= ring.count {
                ring.removeFirst(ringHead)
                ringHead = 0
            }
        }
        let fedNow = fed
        let silenceNow = activity.silenceRun
        let pauseNow = activity.pause
        let thrNow = activity.gate.threshold
        snapshotLock.withLock { s in
            if rms > s.peak { s.peak = rms }
            s.fed = fedNow
            s.silenceRun = silenceNow
            s.pause = pauseNow
            s.gateThreshold = thrNow
        }
    }

    func setRecording(_ url: URL?) {
        queue.sync {
            recorder = nil
            recordURL = url
            recordStart = url == nil ? nil : Date()
            recordedFrames = 0
        }
    }

    private func record(_ buffer: AVAudioPCMBuffer) {
        guard let url = recordURL else { return }
        if recorder == nil {
            recorder = AudioFileWriter.open(AudioFileWriter.partial(url), format: buffer.format)
            if recorder == nil { recordURL = nil; return }
        }
        if let recordStart {
            let rate = buffer.format.sampleRate
            let due = (Date().timeIntervalSince(recordStart) * rate).rounded() - Double(buffer.frameLength)
            let behind = due - Double(recordedFrames)
            if behind > rate / 4 { writeSilence(AVAudioFramePosition(behind), format: buffer.format) }
        }
        try? recorder?.write(from: buffer)
        recordedFrames += AVAudioFramePosition(buffer.frameLength)
    }

    private func writeSilence(_ frames: AVAudioFramePosition, format: AVAudioFormat) {
        let chunk = AVAudioFrameCount(format.sampleRate)
        guard let zeros = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else { return }
        zeros.frameLength = chunk
        for b in UnsafeMutableAudioBufferListPointer(zeros.mutableAudioBufferList) {
            if let data = b.mData { memset(data, 0, Int(b.mDataByteSize)) }
        }
        var left = frames
        while left > 0 {
            zeros.frameLength = AVAudioFrameCount(min(left, AVAudioFramePosition(chunk)))
            guard (try? recorder?.write(from: zeros)) != nil else { return }
            recordedFrames += AVAudioFramePosition(zeros.frameLength)
            left -= AVAudioFramePosition(zeros.frameLength)
        }
    }

    private var fed = 0.0
    func fedSeconds() -> Double { snapshotLock.withLock { $0.fed } }
    func clock() -> (fed: Double, silence: Double, pause: (end: Double, length: Double)) {
        snapshotLock.withLock { (fed: $0.fed, silence: $0.silenceRun, pause: $0.pause) }
    }

    func attach(_ stream: RecognitionStream, replaySeconds: Double = 0) {
        let format = stream.format
        queue.sync {
            fed = 0
            activity.clearPause()
            if self.format != format {
                ring.removeAll(keepingCapacity: true)
                ringHead = 0
                ringSeconds = 0
                voiceHead = 0
                voiceCount = 0
                voiceStart = 0
            } else if replaySeconds > 0 {
                var acc = 0.0
                var replay: [AVAudioPCMBuffer] = []
                var idx = ring.count - 1
                while idx >= ringHead {
                    if acc >= replaySeconds { break }
                    acc += ring[idx].seconds
                    replay.append(ring[idx].buffer)
                    idx -= 1
                }
                for buffer in replay.reversed() { stream.append(buffer) }
                fed = acc
                let keep = min(voiceCount, Int(acc * 16000))
                if keep < voiceCount, !voiceRing.isEmpty {
                    let drop = voiceCount - keep
                    voiceHead = (voiceHead + drop) % voiceRing.count
                    voiceCount = keep
                }
                voiceStart = max(0, acc - Double(voiceCount) / 16000)
            } else {
                voiceHead = 0
                voiceCount = 0
                voiceStart = 0
            }
            self.format = format
            self.sink = stream
            let fedNow = fed
            let pauseNow = activity.pause
            snapshotLock.withLock { s in
                s.fed = fedNow
                s.pause = pauseNow
            }
        }
    }

    func detach() {
        queue.sync {
            sink = nil
        }
    }

    func reset() {
        queue.sync {
            sink = nil
            ring.removeAll(keepingCapacity: true)
            ringHead = 0
            ringSeconds = 0
            voiceHead = 0
            voiceCount = 0
            voiceStart = 0
            fed = 0
            activity = VoiceActivity(gate: activity.gate, gap: Self.gapSeconds)
            let thr = activity.gate.threshold
            snapshotLock.withLock { s in
                s.peak = 0
                s.fed = 0
                s.silenceRun = 0
                s.pause = (0, 0)
                s.gateThreshold = thr
            }
        }
    }

    func stats(window: Double = 6) -> Stats {
        queue.sync {
            var acc = 0.0, voiced = 0.0
            var idx = ring.count - 1
            while idx >= ringHead {
                if acc >= window { break }
                let item = ring[idx]
                acc += item.seconds
                if item.voiced { voiced += item.seconds }
                idx -= 1
            }
            return Stats(voicedTotal: activity.voicedTotal, silenceRun: activity.silenceRun, sinceGap: activity.sinceGap,
                         recentVoiced: voiced)
        }
    }

    func voicedSnapshot(seconds: Double) -> (buffers: [AVAudioPCMBuffer], seconds: Double) {
        queue.sync {
            var acc = 0.0
            var out: [AVAudioPCMBuffer] = []
            var idx = ring.count - 1
            while idx >= ringHead {
                let item = ring[idx]
                if item.voiced {
                    if acc >= seconds { break }
                    acc += item.seconds
                    out.append(item.buffer)
                }
                idx -= 1
            }
            return (out.reversed(), acc)
        }
    }

    func snapshot(seconds: Double) -> [AVAudioPCMBuffer] {
        queue.sync {
            var acc = 0.0
            var out: [AVAudioPCMBuffer] = []
            var idx = ring.count - 1
            while idx >= ringHead {
                if acc >= seconds { break }
                let item = ring[idx]
                acc += item.seconds
                out.append(item.buffer)
                idx -= 1
            }
            return out.reversed()
        }
    }
}
