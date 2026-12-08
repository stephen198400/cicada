import AVFoundation
import Foundation

enum LiveEngine: String, CaseIterable, Identifiable {
    case local, scribe, qwen

    var id: String { rawValue }

    var name: String {
        switch self {
        case .local: return L("本机")
        case .scribe: return "Scribe v3 Live"
        case .qwen: return "Qwen 3.1 ASR"
        }
    }

    var keyService: String? {
        switch self {
        case .local: return nil
        case .scribe: return "elevenlabs"
        case .qwen: return "dashscope"
        }
    }

    var key: String? { keyService.flatMap { AIKey.read($0) } }
}

struct LiveFailure: LocalizedError, Equatable {
    let message: String
    var errorDescription: String? { message }
}

enum LiveText {
    static func language(_ text: String) -> String? {
        var han = 0, latin = 0
        for s in text.unicodeScalars {
            switch s.value {
            case 0x3040...0x30FF: return "ja"
            case 0xAC00...0xD7AF: return "ko"
            case 0x3400...0x4DBF, 0x4E00...0x9FFF: han += 1
            default: if s.value < 0x250, s.properties.isAlphabetic { latin += 1 }
            }
        }
        guard han + latin > 0 else { return nil }
        return han * 3 >= latin ? "zh-CN" : "en"
    }
}

enum ScribeWire {
    struct Word: Equatable {
        var text: String
        var start: Double?
        var end: Double?
        var speaker: String?
        var spacing = false
    }

    struct Run: Equatable {
        var text: String
        var start: Double?
        var end: Double?
        var speaker: String?
        var words = 0
    }

    enum Event: Equatable {
        case started
        case draft(String)
        case committed(index: Int?, text: String)
        case diarized(index: Int, words: [Word])
        case failed(String)
        case other
    }

    static let harmless: Set<String> = ["input_error", "commit_throttled", "chunk_size_exceeded", "insufficient_audio_activity",
                                        "keyterms_update_rejected"]

    static func terms(_ words: [String]) -> [String] {
        var out: [String] = [], total = 0
        for w in words {
            let t = w.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, t.count <= 50, !out.contains(t), total + t.count <= 1000 else { continue }
            out.append(t)
            total += t.count
            if out.count == 100 { break }
        }
        return out
    }

    static func url(keyterms: [String], language: String?) -> URL {
        var c = URLComponents(string: "wss://api.elevenlabs.io/v1/speech-to-text/realtime")!
        var q = [URLQueryItem(name: "model_id", value: "scribe_v3_live"),
                 URLQueryItem(name: "audio_format", value: "pcm_16000"),
                 URLQueryItem(name: "diarize", value: "true"),
                 URLQueryItem(name: "commit_strategy", value: "turn_prediction"),
                 URLQueryItem(name: "vad_silence_threshold_secs", value: "0.5")]
        if let language {
            q.append(URLQueryItem(name: "language_code", value: String(language.prefix(2))))
        } else {
            q.append(URLQueryItem(name: "multilang_mode", value: "true"))
        }
        q += terms(keyterms).map { URLQueryItem(name: "keyterms", value: $0) }
        c.queryItems = q
        return c.url!
    }

    static func chunk(_ pcm: Data, commit: Bool) -> String {
        "{\"message_type\":\"input_audio_chunk\",\"audio_base_64\":\"\(pcm.base64EncodedString())\",\"commit\":\(commit),\"sample_rate\":16000}"
    }

    static func parse(_ text: String) -> Event {
        guard let o = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let type = o["message_type"] as? String else { return .other }
        switch type {
        case "session_started": return .started
        case "partial_transcript": return .draft(o["text"] as? String ?? "")
        case "committed_transcript": return .committed(index: o["segment_index"] as? Int, text: o["text"] as? String ?? "")
        case "diarized_transcript":
            guard let index = o["segment_index"] as? Int else { return .other }
            let words = (o["words"] as? [[String: Any]] ?? []).map {
                Word(text: $0["text"] as? String ?? "", start: $0["start"] as? Double, end: $0["end"] as? Double,
                     speaker: $0["speaker_id"] as? String, spacing: $0["type"] as? String == "spacing")
            }
            return .diarized(index: index, words: words)
        default:
            guard !harmless.contains(type), type.hasSuffix("error") || o["error"] != nil else { return .other }
            return .failed("\(type): \(o["error"] as? String ?? o["message"] as? String ?? "")")
        }
    }

    static func runs(_ words: [Word]) -> [Run] {
        var out: [Run] = []
        for w in words {
            let turn = !w.spacing && w.speaker != nil && out.last?.speaker != nil && w.speaker != out.last?.speaker
            if out.isEmpty || turn { out.append(Run(text: "", start: nil, end: nil, speaker: nil)) }
            let i = out.count - 1
            out[i].text += w.text
            guard !w.spacing else { continue }
            out[i].words += 1
            if out[i].speaker == nil { out[i].speaker = w.speaker }
            if out[i].start == nil { out[i].start = w.start }
            if let e = w.end { out[i].end = e }
        }
        var merged: [Run] = []
        for (i, r) in out.enumerated() {
            let stray = r.words == 1 && i > 0 && i + 1 < out.count && merged.last?.speaker == out[i + 1].speaker
            if var last = merged.last, stray || last.speaker == r.speaker {
                last.text += r.text
                last.end = r.end ?? last.end
                last.words += r.words
                merged[merged.count - 1] = last
            } else {
                merged.append(r)
            }
        }
        return merged.map { var r = $0; r.text = r.text.trimmingCharacters(in: .whitespacesAndNewlines); return r }
            .filter { !$0.text.isEmpty }
    }
}

enum QwenWire {
    enum Event: Equatable {
        case started
        case sentence(text: String, begin: Double, end: Double?, final: Bool)
        case finished
        case failed(String)
        case other
    }

    static let url = URL(string: "wss://dashscope.aliyuncs.com/api-ws/v1/inference")!

    static func start(id: String) -> String {
        "{\"header\":{\"action\":\"run-task\",\"task_id\":\"\(id)\",\"streaming\":\"duplex\"},\"payload\":{\"task_group\":\"audio\","
            + "\"task\":\"asr\",\"function\":\"recognition\",\"model\":\"qwen-audio-3.1-asr-flash-streaming\","
            + "\"parameters\":{\"format\":\"pcm\",\"sample_rate\":16000},\"input\":{}}}"
    }

    static func finish(id: String) -> String {
        "{\"header\":{\"action\":\"finish-task\",\"task_id\":\"\(id)\",\"streaming\":\"duplex\"},\"payload\":{\"input\":{}}}"
    }

    static func parse(_ text: String) -> Event {
        guard let o = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let header = o["header"] as? [String: Any], let event = header["event"] as? String else { return .other }
        switch event {
        case "task-started": return .started
        case "task-finished": return .finished
        case "task-failed":
            return .failed("\(header["error_code"] as? String ?? "task-failed"): \(header["error_message"] as? String ?? "")")
        case "result-generated":
            guard let s = ((o["payload"] as? [String: Any])?["output"] as? [String: Any])?["sentence"] as? [String: Any] else { return .other }
            let ms = { (key: String) -> Double? in (s[key] as? NSNumber).map { $0.doubleValue / 1000 } }
            return .sentence(text: s["text"] as? String ?? "", begin: ms("begin_time") ?? 0, end: ms("end_time"),
                             final: s["sentence_end"] as? Bool ?? false)
        default: return .other
        }
    }
}

final class LiveStream: RecognitionStream, @unchecked Sendable {
    let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    let results: AsyncThrowingStream<Recognition.Piece, Error>
    let engine: LiveEngine
    private let continuation: AsyncThrowingStream<Recognition.Piece, Error>.Continuation
    private let queue = DispatchQueue(label: "com.stephen.ear.live")
    private let session = URLSession(configuration: .ephemeral)
    private let socket: URLSessionWebSocketTask
    private let taskID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    private var ready = false
    private var ended = false
    private var samples: [Int16] = []
    private var outbox: [Data] = []
    private var sent = 0
    private var lastEnd = 0.0
    private var draft = ""
    private var commits = 0
    private var held: [(index: Int, text: String)] = []
    private var lastAudio = Date()
    private var pads: [(at: Int, count: Int)] = []
    private var padded = 0
    private let idle: DispatchSourceTimer

    static func unpadded(_ seconds: Double, pads: [(at: Int, count: Int)]) -> Double {
        let at = Int(seconds * 16000)
        var gone = 0
        for p in pads where p.at < at { gone += min(p.count, at - p.at) }
        return seconds - Double(gone) / 16000
    }

    init(engine: LiveEngine, key: String, keyterms: [String] = [], language: String? = nil) {
        self.engine = engine
        (results, continuation) = AsyncThrowingStream.makeStream()
        var request: URLRequest
        if engine == .qwen {
            request = URLRequest(url: QwenWire.url)
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            request.setValue("disable", forHTTPHeaderField: "X-DashScope-DataInspection")
        } else {
            request = URLRequest(url: ScribeWire.url(keyterms: keyterms, language: language))
            request.setValue(key, forHTTPHeaderField: "xi-api-key")
        }
        request.timeoutInterval = 15
        socket = session.webSocketTask(with: request)
        idle = DispatchSource.makeTimerSource(queue: queue)
        socket.resume()
        if engine == .qwen { push(.string(QwenWire.start(id: taskID))) }
        listen()
        idle.schedule(deadline: .now() + 0.1, repeating: 0.1)
        idle.setEventHandler { [weak self] in self?.pad() }
        idle.resume()
    }

    deinit { idle.cancel() }

    private func pad() {
        guard ready, !ended, Date().timeIntervalSince(lastAudio) > 0.3 else { return }
        let at = sent - samples.count + padded
        if let last = pads.last, last.at + last.count == at {
            pads[pads.count - 1].count += 1600
        } else {
            pads.append((at, 1600))
            if pads.count > 200 { pads.removeFirst() }
        }
        padded += 1600
        let quiet = Data(count: 3200)
        push(engine == .qwen ? .data(quiet) : .string(ScribeWire.chunk(quiet, commit: false)))
    }

    private func real(_ seconds: Double) -> Double { Self.unpadded(seconds, pads: pads) }

    func append(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.int16ChannelData, buffer.frameLength > 0 else { return }
        let new = Array(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
        queue.async { [self] in
            guard !ended else { return }
            lastAudio = Date()
            samples += new
            sent += new.count
            while samples.count >= 1600 {
                frame(Array(samples.prefix(1600)))
                samples.removeFirst(1600)
            }
        }
    }

    func finalize(through seconds: Double) async throws {
        guard engine == .scribe else { throw LiveFailure(message: "no manual cut") }
        queue.sync { commit() }
    }

    func finish() async {
        queue.sync {
            guard !ended, ready else { return }
            if engine == .scribe { commit() } else {
                frame(samples)
                samples = []
                push(.string(QwenWire.finish(id: taskID)))
            }
        }
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(100))
            if queue.sync(execute: { ended || (engine == .scribe && held.isEmpty && draft.isEmpty) }) { break }
        }
        await cancel()
    }

    func cancel() async {
        queue.sync {
            guard !ended else { return }
            ended = true
            socket.cancel(with: .goingAway, reason: nil)
            session.invalidateAndCancel()
            continuation.finish()
        }
    }

    private var now: Double { Double(sent) / 16000 }

    private func commit() {
        guard !ended, ready else { return }
        let rest = samples.withUnsafeBufferPointer { Data(buffer: $0) }
        samples = []
        push(.string(ScribeWire.chunk(rest, commit: true)))
    }

    private func frame(_ pcm: [Int16]) {
        guard !pcm.isEmpty else { return }
        let data = pcm.withUnsafeBufferPointer { Data(buffer: $0) }
        guard ready else {
            outbox.append(data)
            if outbox.count > 600 { outbox.removeFirst(outbox.count - 600) }
            return
        }
        push(engine == .qwen ? .data(data) : .string(ScribeWire.chunk(data, commit: false)))
    }

    private func push(_ message: URLSessionWebSocketTask.Message) {
        socket.send(message) { [weak self] error in
            guard let self, let error else { return }
            self.queue.async { self.fail(error) }
        }
    }

    private func listen() {
        socket.receive { [weak self] result in
            guard let self else { return }
            self.queue.async {
                guard !self.ended else { return }
                switch result {
                case .failure(let error): self.fail(error)
                case .success(let message):
                    if case .string(let text) = message { self.engine == .qwen ? self.qwen(text) : self.scribe(text) }
                    self.listen()
                }
            }
        }
    }

    private func fail(_ error: Error) {
        guard !ended else { return }
        ended = true
        socket.cancel(with: .goingAway, reason: nil)
        session.invalidateAndCancel()
        continuation.finish(throwing: error)
    }

    private func open() {
        ready = true
        let waiting = outbox
        outbox = []
        for data in waiting { push(engine == .qwen ? .data(data) : .string(ScribeWire.chunk(data, commit: false))) }
    }

    private func yield(_ text: String, final: Bool, start: Double, end: Double, speaker: String? = nil) {
        continuation.yield(Recognition.Piece(text: text, isFinal: final, start: start, end: end, confidence: nil,
                                             language: final ? LiveText.language(text) : nil, speaker: speaker))
    }

    private func settle(_ text: String, start: Double, end: Double, speaker: String? = nil) {
        let from = min(start, end), to = max(from, end)
        yield(text, final: false, start: from, end: to)
        yield(text, final: true, start: from, end: to, speaker: speaker)
        lastEnd = to
    }

    private func scribe(_ text: String) {
        switch ScribeWire.parse(text) {
        case .started: open()
        case .draft(let text):
            draft = text
            yield(text, final: false, start: lastEnd, end: now)
        case .committed(let index, let text):
            draft = ""
            let index = index ?? commits
            commits = index + 1
            guard text.contains(where: { $0.isLetter || $0.isNumber }) else {
                yield("", final: false, start: lastEnd, end: now)
                return
            }
            held.append((index, text))
            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.release(through: index, words: nil) }
        case .diarized(let index, let words): release(through: index, words: words)
        case .failed(let why): fail(LiveFailure(message: why))
        case .other: break
        }
    }

    private func release(through index: Int, words: [ScribeWire.Word]?) {
        guard !ended, held.contains(where: { $0.index <= index }) else { return }
        while let first = held.first, first.index <= index {
            held.removeFirst()
            let runs = first.index == index ? ScribeWire.runs(words ?? []) : []
            if runs.isEmpty {
                settle(first.text, start: lastEnd, end: now)
            } else {
                for r in runs { settle(r.text, start: r.start.map(real) ?? lastEnd, end: r.end.map(real) ?? now, speaker: r.speaker) }
            }
        }
        if !draft.isEmpty { yield(draft, final: false, start: lastEnd, end: now) }
    }

    private func qwen(_ text: String) {
        switch QwenWire.parse(text) {
        case .started: open()
        case .sentence(let text, let begin, let end, let final):
            if !final {
                yield(text, final: false, start: real(begin), end: now)
            } else if text.contains(where: { $0.isLetter || $0.isNumber }) {
                settle(text.trimmingCharacters(in: .whitespacesAndNewlines), start: real(begin), end: end.map(real) ?? now)
            }
        case .finished:
            ended = true
            continuation.finish()
        case .failed(let why): fail(LiveFailure(message: why))
        case .other: break
        }
    }
}
