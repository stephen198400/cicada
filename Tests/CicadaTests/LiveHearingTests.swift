import AVFoundation
import Foundation
import Testing
@testable import Cicada

@Suite struct LiveHearingTests {
    @Test func languageByScript() {
        #expect(LiveText.language("我们的 ADU 项目超预算了") == "zh-CN")
        #expect(LiveText.language("The ADU 项目 is over budget this month") == "en")
        #expect(LiveText.language("これは家です") == "ja")
        #expect(LiveText.language("안녕하세요") == "ko")
        #expect(LiveText.language("123 …") == nil)
    }

    @Test func keytermsStayInsideTheLimits() {
        let many = (0..<150).map { "term\($0)" }
        #expect(ScribeWire.terms(many).count == 100)
        #expect(ScribeWire.terms([" ADU ", "ADU", "", String(repeating: "x", count: 51)]) == ["ADU"])
        #expect(ScribeWire.terms((0..<60).map { String(repeating: "a", count: 30) + "\($0)" }).joined().count <= 1000)
        let url = ScribeWire.url(keyterms: ["ADU", "Fremont"], language: nil).absoluteString
        #expect(url.contains("keyterms=ADU&keyterms=Fremont"))
        #expect(url.contains("multilang_mode=true"))
        #expect(url.contains("language_code=en&secondary_languages=zh"))
        #expect(ScribeWire.url(keyterms: [], language: "zh-CN").absoluteString.contains("language_code=zh&secondary_languages=en"))
    }

    @Test func scribeEvents() {
        #expect(ScribeWire.parse(#"{"message_type":"session_started","session_id":"x"}"#) == .started)
        #expect(ScribeWire.parse(#"{"message_type":"partial_transcript","text":"Good"}"#) == .draft("Good"))
        #expect(ScribeWire.parse(#"{"message_type":"committed_transcript","text":"Hi.","segment_index":3}"#)
                == .committed(index: 3, text: "Hi."))
        #expect(ScribeWire.parse(#"{"message_type":"auth_error","error":"bad key"}"#) == .failed("auth_error: bad key"))
        #expect(ScribeWire.parse(#"{"message_type":"commit_throttled","error":"slow down"}"#) == .other)
        #expect(ScribeWire.parse("not json") == .other)
        let diarized = #"{"message_type":"diarized_transcript","segment_index":1,"words":[{"text":"我","start":11.4,"end":11.6,"type":"word","speaker_id":"speaker_0"},{"text":" ","type":"spacing","speaker_id":null}]}"#
        #expect(ScribeWire.parse(diarized) == .diarized(index: 1, words: [
            .init(text: "我", start: 11.4, end: 11.6, speaker: "speaker_0"),
            .init(text: " ", start: nil, end: nil, speaker: nil, spacing: true)]))
    }

    private func words(_ spec: [(String, String)]) -> [ScribeWire.Word] {
        var out: [ScribeWire.Word] = []
        for (i, w) in spec.enumerated() {
            out.append(.init(text: w.0, start: Double(i), end: Double(i) + 0.5, speaker: w.1))
            out.append(.init(text: " ", start: nil, end: nil, speaker: nil, spacing: true))
        }
        return out
    }

    @Test func oneCommitSplitsWhereTheSpeakerChanges() {
        let runs = ScribeWire.runs(words([("Is", "a"), ("it", "a"), ("done?", "a"), ("Not", "b"), ("yet.", "b")]))
        #expect(runs.map(\.text) == ["Is it done?", "Not yet."])
        #expect(runs.map(\.speaker) == ["a", "b"])
        #expect(runs[0].start == 0 && runs[0].end == 2.5)
        #expect(runs[1].start == 3 && runs[1].end == 4.5)
    }

    @Test func oneStrayWordDoesNotSplitASentence() {
        let runs = ScribeWire.runs(words([("We", "a"), ("ship", "b"), ("on", "a"), ("Friday.", "a")]))
        #expect(runs.map(\.text) == ["We ship on Friday."])
        #expect(ScribeWire.runs(words([("Ready?", "a"), ("Yes.", "b")])).map(\.text) == ["Ready?", "Yes."])
        #expect(ScribeWire.runs([]).isEmpty)
    }

    @Test func aDraftAndItsFinalShareOneTranslation() {
        let draft = TranslationService.memoKey("Perfect。Then we can resubmit on Friday", target: "zh-CN")
        #expect(draft == TranslationService.memoKey("Perfect. Then we can resubmit on Friday.", target: "zh-CN"))
        #expect(draft != TranslationService.memoKey("Perfect. Then we can resubmit on Monday.", target: "zh-CN"))
        #expect(draft != TranslationService.memoKey("Perfect. Then we can resubmit on Friday.", target: "ja"))
    }

    @Test func cloudTranslationKeepsTheWordsOnTheList() {
        let terms = TranslationService.cloudTerms(["ADU", "Melchor (heard as Melcher, Melkor)", "Fremont"],
                                                  in: "Melchor needs the plan for the adu.")
        #expect(terms == [["source": "ADU", "target": "ADU"], ["source": "Melchor", "target": "Melchor"]])
        #expect(TranslationService.cloudTerms(["ADU"], in: "Nothing here.").isEmpty)
        #expect(TranslationService.cloudLanguage("zh-CN") == "Chinese")
        #expect(TranslationService.cloudLanguage("ja") == "Japanese")
    }

    @Test func timesSkipTheSilenceSentToKeepTheLineOpen() {
        let pads = [(at: 16000, count: 32000), (at: 80000, count: 16000)]
        #expect(LiveStream.unpadded(0.5, pads: pads) == 0.5)
        #expect(LiveStream.unpadded(2, pads: pads) == 1)
        #expect(LiveStream.unpadded(4, pads: pads) == 2)
        #expect(LiveStream.unpadded(7, pads: pads) == 4)
    }

    @Test func qwenEvents() {
        #expect(QwenWire.start(id: "t").contains(#""language_hints":["en","zh"]"#))
        #expect(QwenWire.start(id: "t", language: "zh-CN").contains(#""language_hints":["zh","en"]"#))
        #expect((try? JSONSerialization.jsonObject(with: Data(QwenWire.start(id: "t").utf8))) != nil)
        #expect(QwenWire.parse(#"{"header":{"event":"task-started"},"payload":{}}"#) == .started)
        #expect(QwenWire.parse(#"{"header":{"event":"task-failed","error_code":"InvalidApiKey","error_message":"no"}}"#)
                == .failed("InvalidApiKey: no"))
        let draft = #"{"header":{"event":"result-generated"},"payload":{"output":{"sentence":{"begin_time":6790,"end_time":null,"text":"The city","sentence_end":false}}}}"#
        #expect(QwenWire.parse(draft) == .sentence(text: "The city", begin: 6.79, end: nil, final: false))
        let done = #"{"header":{"event":"result-generated"},"payload":{"output":{"sentence":{"begin_time":6790,"end_time":10810,"text":"The city asked. ","sentence_end":true}}}}"#
        #expect(QwenWire.parse(done) == .sentence(text: "The city asked. ", begin: 6.79, end: 10.81, final: true))
    }

    @Test func fastPathDraftTriggersAndChainsImmediately() async throws {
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
        final class NullSource: AudioSource {
            var onAudio: ((AVAudioPCMBuffer) -> Void)?
            func start() throws {}
            func stop() {}
        }
        final class Stub: URLProtocol, @unchecked Sendable {
            nonisolated(unsafe) static var onReq: ((Double) -> Void)?
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func stopLoading() {}
            override func startLoading() {
                Self.onReq?(CFAbsoluteTimeGetCurrent())
                usleep(20_000)
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(#"{"choices":[{"message":{"content":"你好"}}]}"#.utf8))
                client?.urlProtocolDidFinishLoading(self)
            }
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ear-fastdraft-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let mock = MockStream()
        let prev = Recognition.host
        Recognition.host = { _, _ in mock }
        defer { Recognition.host = prev }

        let lock = NSLock()
        var times: [Double] = []
        var w1: CheckedContinuation<Void, Never>?
        var w2: CheckedContinuation<Void, Never>?
        Stub.onReq = { t in
            lock.withLock {
                times.append(t)
                if times.count == 1 { w1?.resume(); w1 = nil }
                if times.count == 2 { w2?.resume(); w2 = nil }
            }
        }
        let eng = await MainActor.run { () -> ListenEngine in
            AIKey.folderOverride = dir
            AIKey.save("sk-test", "custom")
            let settings = AppSettings()
            settings.hearEngine = LiveEngine.local.rawValue
            settings.sourceMode = .fixed(sourceLanguages[0])
            settings.target = "zh-CN"
            let ling = LingClient()
            ling.config = { AIConfig(provider: .custom, base: URL(string: "http://127.0.0.1:8796/v1/"), textModel: "hy-mt2") }
            let cfg = URLSessionConfiguration.ephemeral
            cfg.protocolClasses = [Stub.self]
            let sess = URLSession(configuration: cfg)
            ling.session = sess
            let tr = TranslationService(ling: ling)
            tr.session = sess
            let e = ListenEngine(settings: settings)
            e.translator = tr
            e.audioSourceOverride = { NullSource() }
            e.start()
            return e
        }
        try await Task.sleep(for: .milliseconds(30))
        let t0 = CFAbsoluteTimeGetCurrent()
        mock.cont.yield(Recognition.Piece(text: "First draft phrase", isFinal: false, start: 0, end: 0.4, confidence: nil))
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            lock.withLock { if times.count >= 1 { c.resume() } else { w1 = c } }
        }
        let firstDelay = lock.withLock { times[0] - t0 }
        mock.cont.yield(Recognition.Piece(text: "First draft phrase extended", isFinal: false, start: 0, end: 0.6, confidence: nil))
        let t1 = CFAbsoluteTimeGetCurrent()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            lock.withLock { if times.count >= 2 { c.resume() } else { w2 = c } }
        }
        let secondDelay = lock.withLock { times[1] - t1 }
        await MainActor.run { eng.stop() }
        #expect(firstDelay < 0.2)
        #expect(secondDelay < 0.2)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["EAR_LIVE_PCM"] != nil))
    func hearsARealRecording() async throws {
        let env = ProcessInfo.processInfo.environment
        let engine = LiveEngine(rawValue: env["EAR_LIVE_ENGINE"] ?? "scribe")!
        let pcm = try Data(contentsOf: URL(fileURLWithPath: env["EAR_LIVE_PCM"]!))
        let stream = LiveStream(engine: engine, key: try #require(engine.key), keyterms: ["ADU", "Fremont"])
        let feed = Task {
            let began = Date()
            for at in stride(from: 0, to: pcm.count, by: 3200) {
                let chunk = pcm.subdata(in: at..<min(pcm.count, at + 3200))
                let buffer = AVAudioPCMBuffer(pcmFormat: stream.format, frameCapacity: 1600)!
                buffer.frameLength = AVAudioFrameCount(chunk.count / 2)
                chunk.withUnsafeBytes { buffer.int16ChannelData![0].update(from: $0.bindMemory(to: Int16.self).baseAddress!, count: chunk.count / 2) }
                stream.append(buffer)
                try? await Task.sleep(for: .seconds(max(0, Double(at) / 32000 - Date().timeIntervalSince(began))))
            }
            await stream.finish()
        }
        var finals: [Recognition.Piece] = [], drafts = 0
        for try await piece in stream.results {
            if piece.isFinal { finals.append(piece); print(String(format: "FINAL %.1f–%.1f [%@] %@", piece.start, piece.end, piece.language ?? "-", piece.text)) }
            else { drafts += 1 }
        }
        await feed.value
        print("drafts \(drafts), finals \(finals.count)")
        #expect(finals.count >= 3)
        #expect(drafts > finals.count)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["EAR_LIVE_SILENCE"] != nil))
    func staysConnectedThroughSilence() async throws {
        let engine = LiveEngine(rawValue: ProcessInfo.processInfo.environment["EAR_LIVE_ENGINE"] ?? "scribe")!
        let stream = LiveStream(engine: engine, key: try #require(engine.key))
        let feed = Task {
            let quiet = ProcessInfo.processInfo.environment["EAR_LIVE_SILENCE"] == "idle"
            for i in 0..<250 {
                if quiet, i > 20 {
                    try? await Task.sleep(for: .milliseconds(100))
                    continue
                }
                let buffer = AVAudioPCMBuffer(pcmFormat: stream.format, frameCapacity: 1600)!
                buffer.frameLength = 1600
                stream.append(buffer)
                try? await Task.sleep(for: .milliseconds(100))
            }
            await stream.finish()
        }
        for try await _ in stream.results {}
        await feed.value
    }
}
