import AVFoundation
import Foundation
import Testing
@testable import Cicada

private func benchMs(_ iterations: Int = 1, _ body: () -> Void) -> Double {
    let t0 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<iterations { body() }
    return (CFAbsoluteTimeGetCurrent() - t0) * 1000
}

private func benchUs(_ iterations: Int, _ body: () -> Void) -> Double {
    let t0 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<iterations { body() }
    return (CFAbsoluteTimeGetCurrent() - t0) * 1_000_000 / Double(iterations)
}

@Suite(.serialized) struct PerfBenchTests {
    static let enabled = ProcessInfo.processInfo.environment["EAR_PERF_BENCH"] != nil

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkLoggingAndDiagnostics() async {
        debugLog("perf-bench-warmup")
        let logUs = benchUs(500) {
            debugLog("perf-bench-line")
        }
        print(String(format: "BENCH debugLog_us=%.2f", logUs))

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ear-bench-diag-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let diagUs = await MainActor.run {
            let d = Diagnostics()
            d.enabled = { true }
            d.folder = { dir }
            d.begin()
            let sample = SentenceTiming(at: Date(), side: "them", chars: 42, recognize: 0.35, queue: 0.0,
                                        translate: 0.22, voice: nil, failed: 0, via: "qwen-mt", fallbacks: [])
            return benchUs(300) { d.record(sample) }
        }
        print(String(format: "BENCH diagnostics_record_us=%.2f", diagUs))
    }

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkAudioPipeline() {
        let fmt48 = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 1, interleaved: false)!
        let frames: AVAudioFrameCount = 512
        let buf = AVAudioPCMBuffer(pcmFormat: fmt48, frameCapacity: frames)!
        buf.frameLength = frames
        for i in 0..<Int(frames) { buf.floatChannelData![0][i] = sin(Float(i) * 0.05) * 0.1 }

        final class Sink: RecognitionStream, @unchecked Sendable {
            let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
            let results = AsyncThrowingStream<Recognition.Piece, Error> { $0.finish() }
            func append(_ buffer: AVAudioPCMBuffer) {}
            func finalize(through seconds: Double) async throws {}
            func finish() async {}
            func cancel() async {}
        }

        let router = AudioRouter()
        router.holdAudio(10)
        router.setVoiceCapture(true)
        router.attach(Sink())

        let totalBuffers = 10_000
        let t0 = CFAbsoluteTimeGetCurrent()
        for _ in 0..<totalBuffers { router.push(buf) }
        _ = router.stats()
        let routerMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000
        print(String(format: "BENCH audio_router_10k_bufs_ms=%.2f per_buf_us=%.2f", routerMs, routerMs * 1000 / Double(totalBuffers)))

        for _ in 0..<400 { router.push(buf) }
        let contendedReadUs = benchUs(50) {
            _ = router.takeLevel()
            _ = router.clock()
            _ = router.fedSeconds()
        }
        _ = router.stats()
        let clockUs = benchUs(5000) {
            _ = router.takeLevel()
            _ = router.clock()
            _ = router.fedSeconds()
        }
        print(String(format: "BENCH audio_router_reads_idle_us=%.2f contended_us=%.2f", clockUs, contendedReadUs))

        let gate = EchoGate()
        var now = 1000.0
        let gateUs = benchUs(3000) {
            now += 0.02
            if Int(now * 50) % 3 == 0 { gate.hold(now: now) }
            gate.roomLevel(0.02, seconds: 0.02, now: now)
        }
        print(String(format: "BENCH echo_gate_step_us=%.2f", gateUs))

        let pcm = [Int16](repeating: 1234, count: 16_000 * 8)
        let wavUs = benchUs(20) { _ = CloudHearing.wav(pcm) }
        print(String(format: "BENCH cloud_wav_8s_us=%.2f", wavUs))

        var seg = CloudSegmenter()
        let chunk = [Int16](repeating: 1500, count: 480)
        let segUs = benchUs(2000) { seg.feed(chunk) { _ in } }
        print(String(format: "BENCH cloud_segmenter_frame_us=%.2f", segUs))
    }

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkTextAndWire() {
        let dirty = ", and......... in alternative infrastructure routes that let's.................   , ,  "
        let cleanUs = benchUs(2000) { _ = HeardText.clean(dirty) }
        print(String(format: "BENCH heard_clean_us=%.2f", cleanUs))

        let zh = "站着是会弯一点，但是松开它可以恢复原样那真正屁股坐上去的场景实际受力面积会比这个还要大一些所以很多人设想的"
        let en = "and then we went over all of the numbers for the next quarter with the team in Berlin, and decided to ship"
        let boundZhUs = benchUs(300) { _ = HeardText.boundaries(zh, language: "zh") }
        let boundEnUs = benchUs(300) { _ = HeardText.boundaries(en, language: "en") }
        print(String(format: "BENCH heard_boundaries_zh_us=%.2f en_us=%.2f", boundZhUs, boundEnUs))

        let pcm = Data(repeating: 0x12, count: 3200)
        let chunkUs = benchUs(2000) { _ = ScribeWire.chunk(pcm, commit: false) }
        let partialJSON = #"{"message_type":"partial_transcript","text":"We should ship the new release on Friday after the design review"}"#
        let diarizedJSON = #"{"message_type":"diarized_transcript","segment_index":12,"words":[{"text":"We","start":1.0,"end":1.1,"type":"word","speaker_id":"speaker_0"},{"text":" ","type":"spacing","speaker_id":null},{"text":"should","start":1.1,"end":1.3,"type":"word","speaker_id":"speaker_0"},{"text":" ","type":"spacing","speaker_id":null},{"text":"ship","start":1.3,"end":1.5,"type":"word","speaker_id":"speaker_0"}]}"#
        let qwenJSON = #"{"header":{"event":"result-generated"},"payload":{"output":{"sentence":{"begin_time":6790,"end_time":10810,"text":"The city asked for revisions.","sentence_end":true}}}}"#
        let parseScribeUs = benchUs(2000) { _ = ScribeWire.parse(partialJSON); _ = ScribeWire.parse(diarizedJSON) }
        let parseQwenUs = benchUs(2000) { _ = QwenWire.parse(qwenJSON) }
        print(String(format: "BENCH wire_chunk_us=%.2f scribe_parse_us=%.2f qwen_parse_us=%.2f", chunkUs, parseScribeUs, parseQwenUs))
    }

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkSessionStoreAndSettings() async {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ear-bench-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }

        let (mutateUs, saveMs, loadMs) = await MainActor.run {
            let store = SessionStore(root: root)
            let s = store.begin()
            for i in 0..<500 {
                store.append(TranscriptLine(id: "h\(i)", t: Double(i) * 2, speaker: "them",
                                            src: "Sentence number \(i) discussing architecture and latency budgets.",
                                            dst: nil, srcLang: "en", dstLang: "zh-CN"))
            }
            let mUs = benchUs(500) {
                store.setTranslation(lineID: "h499", "第499句讨论架构和延迟预算。")
                store.setVoice(lineID: "h499", 1)
                _ = store.lineHeard(as: "Sentence number 499 discussing architecture and latency budgets.")
            }
            let sMs = benchMs(10) { store.saveAsync(s.id) } / 10.0
            store.saveNow(s.id)

            for k in 0..<25 {
                let extra = store.begin()
                for i in 0..<40 {
                    store.append(TranscriptLine(id: "e\(k)-\(i)", t: Double(i), speaker: "them",
                                                src: "Meeting \(k) line \(i) text content.",
                                                dst: "会议 \(k) 第 \(i) 句。", srcLang: "en", dstLang: "zh-CN"))
                }
                store.saveNow(extra.id)
                store.end()
            }
            let lMs = benchMs(3) { _ = SessionStore(root: root) } / 3.0
            return (mUs, sMs, lMs)
        }
        print(String(format: "BENCH store_mutate_us=%.2f save_500lines_ms=%.2f load_26sessions_ms=%.2f", mutateUs, saveMs, loadMs))

        let tccUs = benchUs(200) { _ = SystemAudioPermission.status() }
        print(String(format: "BENCH tcc_status_us=%.2f", tccUs))

        let settingsUs = await MainActor.run {
            let s = AppSettings()
            let orig = s.overlayHideAfter
            defer { s.overlayHideAfter = orig }
            return benchUs(200) { s.overlayHideAfter = orig == 4 ? 5 : 4 }
        }
        print(String(format: "BENCH settings_write_us=%.2f", settingsUs))
    }

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkSpeakerID() throws {
        let repo = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let audio = repo.appendingPathComponent("Resources/sample/sample.m4a")
        let modelURL = repo.appendingPathComponent("Resources/models/SpeakerEmbedding.mlpackage")
        let all = try #require(Voiceprints.samples(of: audio))
        let clip = Array(all.prefix(16_000 * 10))

        let fbankMs = benchMs(5) { _ = Fbank.compute(clip) } / 5.0
        print(String(format: "BENCH fbank_10s_ms=%.2f", fbankMs))

        let loadMs = benchMs(1) { _ = try? Voiceprints.load(packageURL: modelURL) }
        let model = try Voiceprints.load(packageURL: modelURL)
        let shortClip = Array(all.prefix(16_000 * 2))
        _ = model.embed(shortClip)
        let embed2sMs = benchMs(5) { _ = model.embed(shortClip) } / 5.0
        let embed10sMs = benchMs(3) { _ = model.embed(clip) } / 3.0
        print(String(format: "BENCH voiceprint_load_ms=%.2f embed_2s_ms=%.2f embed_10s_ms=%.2f", loadMs, embed2sMs, embed10sMs))

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ear-bench-profiles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SpeakerProfileStore(url: dir.appendingPathComponent("profiles.json"))
        for i in 0..<50 {
            var v = [Float](repeating: 0.01, count: SpeakerEmbedding.dimensions)
            v[i % SpeakerEmbedding.dimensions] = 1
            store.remember(name: "Speaker\(i)", embedding: v)
        }
        var probe = [Float](repeating: 0.01, count: SpeakerEmbedding.dimensions)
        probe[0] = 1
        let matchUs = benchUs(500) { _ = store.match(probe) }
        print(String(format: "BENCH profile_match_50_us=%.2f", matchUs))
    }

    @Test(.enabled(if: PerfBenchTests.enabled))
    func benchmarkDraftTranslationLatency() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ear-bench-key-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        final class MockStream: RecognitionStream, @unchecked Sendable {
            let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
            let results: AsyncThrowingStream<Recognition.Piece, Error>
            let cont: AsyncThrowingStream<Recognition.Piece, Error>.Continuation
            init() { (results, cont) = AsyncThrowingStream.makeStream() }
            func append(_ buffer: AVAudioPCMBuffer) {}
            func finalize(through seconds: Double) async throws {}
            func finish() async { cont.finish() }
            func cancel() async { cont.finish() }
        }

        final class NullAudioSource: AudioSource {
            var onAudio: ((AVAudioPCMBuffer) -> Void)?
            func start() throws {}
            func stop() {}
        }

        final class FastStub: URLProtocol, @unchecked Sendable {
            nonisolated(unsafe) static var onRequest: ((Double) -> Void)?
            nonisolated(unsafe) static var delayMs: UInt32 = 0
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func stopLoading() {}
            override func startLoading() {
                Self.onRequest?(CFAbsoluteTimeGetCurrent())
                if Self.delayMs > 0 { usleep(Self.delayMs * 1000) }
                let json = #"{"choices":[{"message":{"content":"测试翻译"}}]}"#
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(json.utf8))
                client?.urlProtocolDidFinishLoading(self)
            }
        }

        let mock = MockStream()
        let prevHost = Recognition.host
        Recognition.host = { _, _ in mock }
        defer { Recognition.host = prevHost }

        let (firstDraftMs, chainedDraftMs): (Double, Double) = try await {
            var reqTimes: [Double] = []
            let lock = NSLock()
            var firstWaiter: CheckedContinuation<Void, Never>?
            var secondWaiter: CheckedContinuation<Void, Never>?
            FastStub.delayMs = 50
            FastStub.onRequest = { t in
                lock.withLock {
                    reqTimes.append(t)
                    if reqTimes.count == 1 { firstWaiter?.resume(); firstWaiter = nil }
                    if reqTimes.count == 2 { secondWaiter?.resume(); secondWaiter = nil }
                }
            }
            let engine = await MainActor.run { () -> ListenEngine in
                AIKey.folderOverride = dir
                AIKey.save("sk-test", "custom")
                let settings = AppSettings()
                settings.hearEngine = LiveEngine.local.rawValue
                settings.sourceMode = .fixed(sourceLanguages[0])
                settings.target = "zh-CN"
                let ling = LingClient()
                ling.config = { AIConfig(provider: .custom, base: URL(string: "http://127.0.0.1:8796/v1/"), textModel: "hy-mt2") }
                let cfg = URLSessionConfiguration.ephemeral
                cfg.protocolClasses = [FastStub.self]
                let sess = URLSession(configuration: cfg)
                ling.session = sess
                let translator = TranslationService(ling: ling)
                translator.session = sess
                let eng = ListenEngine(settings: settings)
                eng.translator = translator
                eng.audioSourceOverride = { NullAudioSource() }
                eng.start()
                return eng
            }
            try await Task.sleep(for: .milliseconds(50))
            let tYield1 = CFAbsoluteTimeGetCurrent()
            mock.cont.yield(Recognition.Piece(text: "Hello world draft one", isFinal: false, start: 0, end: 0.5, confidence: nil))
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                lock.withLock {
                    if reqTimes.count >= 1 { c.resume() } else { firstWaiter = c }
                }
            }
            let t1 = lock.withLock { reqTimes[0] }
            let d1 = (t1 - tYield1) * 1000

            mock.cont.yield(Recognition.Piece(text: "Hello world draft one updated", isFinal: false, start: 0, end: 0.6, confidence: nil))
            let tYield2 = CFAbsoluteTimeGetCurrent()
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                lock.withLock {
                    if reqTimes.count >= 2 { c.resume() } else { secondWaiter = c }
                }
            }
            let t2 = lock.withLock { reqTimes[1] }
            let d2 = (t2 - tYield2) * 1000
            await MainActor.run { engine.stop() }
            return (d1, d2)
        }()
        print(String(format: "BENCH draft_to_translate_ms=%.2f chained_draft_ms=%.2f", firstDraftMs, chainedDraftMs))

        let overlayUs = await MainActor.run {
            let ctrl = OverlayController()
            ctrl.setSubtitle(source: "We will ship the new release on Friday afternoon.", translation: "我们将在周五下午发布新版本。")
            let sameUs = benchUs(500) {
                ctrl.setSubtitle(source: "We will ship the new release on Friday afternoon.", translation: "我们将在周五下午发布新版本。")
            }
            var toggle = false
            let diffUs = benchUs(200) {
                toggle.toggle()
                ctrl.setSubtitle(source: toggle ? "We will ship the new release on Friday." : "We will ship the new release on Monday.",
                                 translation: toggle ? "我们将在周五发布新版本。" : "我们将在周一发布新版本。")
            }
            return (sameUs, diffUs)
        }
        print(String(format: "BENCH overlay_same_us=%.2f overlay_diff_us=%.2f", overlayUs.0, overlayUs.1))

        let (refreshUs, runningFires) = await MainActor.run {
            let m = AppModel()
            var fires = 0
            let cancellable = m.$running.dropFirst().sink { _ in fires += 1 }
            defer { cancellable.cancel() }
            m.refresh()
            fires = 0
            let us = benchUs(200) { m.refresh() }
            return (us, fires)
        }
        print(String(format: "BENCH appmodel_refresh_us=%.2f running_fires_per_200=%d", refreshUs, runningFires))

        let (pollUs, localLingMs, fixCtxUs) = try await {
            let m = await MainActor.run { AppModel() }
            let pUs = await MainActor.run { benchUs(50) { m.pollPermissions() } }

            let lMs: Double = try await Task { @MainActor in
                AIKey.folderOverride = dir
                AIKey.save("sk-test", "custom")
                let ling = LingClient()
                ling.config = { AIConfig(provider: .custom, base: URL(string: "http://127.0.0.1:8796/v1/"), textModel: "hy-mt2") }
                let cfg = URLSessionConfiguration.ephemeral
                cfg.protocolClasses = [FastStub.self]
                FastStub.delayMs = 0
                FastStub.onRequest = nil
                ling.session = URLSession(configuration: cfg)
                let t0 = CFAbsoluteTimeGetCurrent()
                for _ in 0..<4 {
                    _ = try await ling.chat(content: "hello", instruction: "Translate.", priority: .translate)
                }
                return (CFAbsoluteTimeGetCurrent() - t0) * 1000
            }.value

            let fUs: Double = await MainActor.run {
                let vocab = Vocabulary(url: nil)
                for i in 0..<150 { vocab.confirm(heard: "mish\(i)", word: "Term\(i)", source: "user") }
                let store = SessionStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("ear-bench-fix-\(UUID().uuidString)"))
                let s = store.begin()
                for i in 0..<500 {
                    store.append(TranscriptLine(id: "l\(i)", t: Double(i), speaker: "them",
                                                src: "We discussed Term12 and Term45 in segment \(i).",
                                                dst: nil, srcLang: "en", dstLang: "zh-CN"))
                }
                let settings = AppSettings()
                settings.fixMisheard = true
                let fixes = LiveFixes(store: store, vocabulary: vocab, settings: settings)
                let us = benchUs(300) {
                    let words = vocab.promptLines()
                    _ = TranslationService.cloudTerms(words, in: "We discussed Term12 and Term45 in segment 499.")
                }
                try? FileManager.default.removeItem(at: store.root)
                _ = s
                return us
            }
            return (pUs, lMs, fUs)
        }()
        print(String(format: "BENCH poll_permissions_main_us=%.2f local_ling_4calls_ms=%.2f cloud_terms_ctx_us=%.2f", pollUs, localLingMs, fixCtxUs))
    }
}
