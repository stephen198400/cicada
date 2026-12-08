import Foundation
import NaturalLanguage
import os

enum HeardText {
    private static let cleanRules: [(NSRegularExpression, String)] = [
        (try! NSRegularExpression(pattern: #"\s*[.。]{2,}|\s*…+"#), "…"),
        (try! NSRegularExpression(pattern: #"…(?:[\s,，]*…)+"#), "…"),
        (try! NSRegularExpression(pattern: #"([,，])(?:\s*[,，])+"#), "$1"),
        (try! NSRegularExpression(pattern: #"[,，]\s*…|…\s*[,，]"#), "…"),
        (try! NSRegularExpression(pattern: #"\s+([,，.。…?？!！;；:：])"#), "$1"),
        (try! NSRegularExpression(pattern: #"\s{2,}"#), " "),
    ]

    private static let leadChars: Set<Character> = [".", ",", ";", ":", "!", "?", "…", "、", "，", "。", "；", "：", "！", "？", "-", "–", "—"]

    private static func needsRegexClean(_ text: String) -> Bool {
        var prev: UnicodeScalar?
        for s in text.unicodeScalars {
            let v = s.value
            if v == 0x2026 { return true }
            if let p = prev {
                let pv = p.value
                if (v == 0x2E || v == 0x3002) && (pv == 0x2E || pv == 0x3002) { return true }
                if (v == 0x2C || v == 0xFF0C) && (pv == 0x2C || pv == 0xFF0C) { return true }
                if p.properties.isWhitespace {
                    if s.properties.isWhitespace { return true }
                    switch v {
                    case 0x2C, 0xFF0C, 0x2E, 0x3002, 0x2026, 0x3F, 0xFF1F, 0x21, 0xFF01, 0x3B, 0xFF1B, 0x3A, 0xFF1A:
                        return true
                    default: break
                    }
                }
            }
            prev = s
        }
        return false
    }

    static func clean(_ text: String) -> String {
        var s = text
        if needsRegexClean(s) {
            let mutable = NSMutableString(string: s)
            for (re, tmpl) in cleanRules {
                re.replaceMatches(in: mutable, range: NSRange(location: 0, length: mutable.length), withTemplate: tmpl)
            }
            s = mutable as String
        }
        var start = s.startIndex
        while start < s.endIndex {
            let c = s[start]
            if leadChars.contains(c) || c.isWhitespace {
                start = s.index(after: start)
            } else {
                break
            }
        }
        var end = s.endIndex
        while end > start {
            let before = s.index(before: end)
            if s[before].isWhitespace || s[before].isNewline {
                end = before
            } else {
                break
            }
        }
        return start == s.startIndex && end == s.endIndex ? s : String(s[start..<end])
    }

    static func fuller(final: String, draft: String) -> String {
        let cjk = (final + draft).unicodeScalars.contains { $0.properties.isIdeographic }
        func size(_ s: String) -> Int {
            cjk ? s.filter { $0.isLetter || $0.isNumber }.count
                : s.split(whereSeparator: { $0.isWhitespace }).filter { $0.contains(where: { $0.isLetter || $0.isNumber }) }.count
        }
        let f = size(final), d = size(draft)
        guard d >= f + (cjk ? 6 : 3), Double(d) >= Double(f) * 1.15 else { return final }
        return clean(draft)
    }

    static func endsInLatin(_ text: String) -> Bool {
        let isCJK: (Character) -> Bool = { c in
            c.unicodeScalars.contains { (0x3040...0x9FFF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) }
        }
        let tail = text.reversed().prefix(while: { !isCJK($0) })
        return tail.filter { $0.isASCII && $0.isLetter }.count >= 15
    }

    static func endsSentence(_ draft: String) -> Bool {
        let t = draft.trimmingCharacters(in: .whitespaces)
        guard let last = t.last, "。！？.!?".contains(last), !t.hasSuffix(".."),
              !(last == "." && t.dropLast().last?.isNumber == true) else { return false }
        let cjk = t.unicodeScalars.contains { $0.properties.isIdeographic || (0x3040...0x30FF).contains($0.value) }
        return cjk ? t.filter(\.isLetter).count >= 12 : t.split(separator: " ").count >= 5
    }

    static func splitAtSentenceEnd(_ text: String) -> (head: String, tail: String)? {
        var i = text.endIndex
        while i > text.startIndex {
            i = text.index(before: i)
            let head = String(text[...i])
            guard "。！？.!?".contains(text[i]), endsSentence(head) else { continue }
            let tail = text[text.index(after: i)...].trimmingCharacters(in: .whitespaces)
            guard tail.contains(where: \.isLetter) else { return nil }
            return (head.trimmingCharacters(in: .whitespaces), tail)
        }
        return nil
    }

    enum Boundary: Int, Comparable {
        case word
        case clause
        case sentence
        static func < (a: Boundary, b: Boundary) -> Bool { a.rawValue < b.rawValue }
    }

    static let connectives: Set<String> = ["所以", "但是", "因为", "然后", "可是", "而且", "不过", "其实", "反正",
                                           "如果", "虽然", "或者", "另外", "接下来", "总之", "因此", "于是", "就是说"]
    private static let connectivesByFirst: [Character: [[Character]]] = {
        var m: [Character: [[Character]]] = [:]
        for c in connectives {
            let a = Array(c)
            if let f = a.first { m[f, default: []].append(a) }
        }
        return m
    }()
    static let particles: Set<String> = ["吧", "呢", "吗", "啊", "嘛", "呀", "啦"]

    private final class TokenizerPool: @unchecked Sendable {
        static let shared = TokenizerPool()
        private let lock = OSAllocatedUnfairLock()
        private let zh = NLTokenizer(unit: .word)
        private let generic = NLTokenizer(unit: .word)

        func tokenize(_ text: String, zh isZh: Bool, body: (Range<String.Index>) -> Void) {
            lock.withLock {
                let tok = isZh ? zh : generic
                tok.string = text
                if isZh { tok.setLanguage(.simplifiedChinese) }
                tok.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
                    body(range)
                    return true
                }
                tok.string = nil
            }
        }
    }

    static func insideConnectives(_ chars: [Character]) -> [Int: Int] {
        var out: [Int: Int] = [:]
        for p in chars.indices {
            guard let candidates = connectivesByFirst[chars[p]] else { continue }
            for w in candidates where p + w.count <= chars.count {
                var match = true
                for k in 1..<w.count where chars[p + k] != w[k] { match = false; break }
                if match {
                    for i in (p + 1)..<(p + w.count) { out[i] = p }
                }
            }
        }
        return out
    }

    static func isCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.isIdeographic || (0x3040...0x30FF).contains($0.value) }
    }

    static func size(_ text: String) -> Int {
        isCJK(text) ? text.filter(\.isLetter).count : text.split(whereSeparator: \.isWhitespace).count
    }

    static func clauseFrom(_ code: String) -> Int { code.hasPrefix("zh") ? 24 : (code == "ja" ? 40 : 20) }
    static func capped(_ code: String) -> Int { ["zh", "ja"].contains(where: code.hasPrefix) ? 60 : 25 }

    static func boundaries(_ text: String, language code: String) -> [(at: Int, kind: Boundary)] {
        let isZh = code.hasPrefix("zh")
        let isJa = code == "ja"
        let chars = Array(text)
        let n = chars.count
        guard n > 1 else { return [] }
        var out: [Int: Boundary] = [:]
        out.reserveCapacity(n / 2)
        func add(_ at: Int, _ kind: Boundary) {
            guard at > 0, at < n else { return }
            if let old = out[at] { if kind > old { out[at] = kind } } else { out[at] = kind }
        }
        for i in 0..<n {
            let ch = chars[i]
            if ch == "。" || ch == "！" || ch == "？" || ch == "!" || ch == "?" || (ch == "." && i + 1 < n) {
                add(i + 1, .sentence)
            }
            if isZh {
                if ch == "，" || ch == "," { add(i + 1, .clause) }
            } else if isJa {
                if ch == "、" || ch == "，" { add(i + 1, .clause) }
            } else {
                if ch == "," { add(i + 1, .clause) }
            }
        }
        var starts = Set<Int>()
        starts.reserveCapacity(n / 2)
        var cursor = text.startIndex
        var cursorOffset = 0
        TokenizerPool.shared.tokenize(text, zh: isZh) { range in
            while cursor < range.lowerBound {
                cursor = text.index(after: cursor)
                cursorOffset += 1
            }
            let start = cursorOffset
            starts.insert(start)
            add(start, .word)
            if isZh {
                var endCursor = cursor
                var endOffset = start
                while endCursor < range.upperBound {
                    endCursor = text.index(after: endCursor)
                    endOffset += 1
                }
                if endOffset - start == 1, particles.contains(String(chars[start])) {
                    add(endOffset, .clause)
                }
                cursor = endCursor
                cursorOffset = endOffset
            }
        }
        if isZh {
            var found: [Int: Int] = [:]
            for p in starts where p < n {
                guard let candidates = connectivesByFirst[chars[p]] else { continue }
                for w in candidates where p + w.count <= n && (starts.contains(p + w.count) || p + w.count == n) {
                    var match = true
                    for k in 1..<w.count where chars[p + k] != w[k] { match = false; break }
                    if match { found[p] = w.count }
                }
            }
            for p in found.keys where !found.contains(where: { $0.key + $0.value == p }) { add(p, .clause) }
            for (p, len) in found { for i in (p + 1)..<(p + len) where out[i] == .word { out[i] = nil } }
        }
        return out.keys.sorted().map { at in
            var a = at
            while a < n, chars[a].isWhitespace { a += 1 }
            return (a, out[at]!)
        }
    }

    static func split(_ text: String, near: Int, kind: Boundary, language code: String) -> (head: String, tail: String)? {
        if let s = split(text, near: near, kind: kind, within: max(8, near / 3), language: code) { return s }
        return kind > .word ? split(text, near: near, kind: .word, within: 3, language: code) : nil
    }

    private static func split(_ text: String, near: Int, kind: Boundary, within: Int,
                              language code: String) -> (head: String, tail: String)? {
        let fit = boundaries(text, language: code).filter { b in
            guard b.kind >= kind, abs(b.at - near) <= within else { return false }
            let head = String(text.prefix(b.at)), tail = String(text.dropFirst(b.at))
            return size(head) >= (isCJK(head) ? 12 : 5) && tail.contains(where: \.isLetter)
        }
        guard let best = fit.min(by: { (abs($0.at - near), -$0.kind.rawValue) < (abs($1.at - near), -$1.kind.rawValue) }) else { return nil }
        let head = text.prefix(best.at).trimmingCharacters(in: .whitespaces)
        let tail = text.dropFirst(best.at).trimmingCharacters(in: .whitespaces)
        return (head, tail)
    }

    static let joinGap = 1.5
    static let joinWords = 40

    static func continues(_ previous: String, _ next: String, gap: Double, cut: Bool) -> Bool {
        guard gap >= -0.5, gap <= joinGap, let last = previous.last, let first = next.first else { return false }
        let cjk = previous.unicodeScalars.contains { $0.properties.isIdeographic }
        let size = cjk ? previous.count / 2 : previous.split(separator: " ").count
        guard size < joinWords else { return false }
        if isCJK(previous + next), Self.size(previous + next) > capped("zh") { return false }
        switch last {
        case "?", "!", "？", "！": return false
        case ".", "。": return cut && first.isLowercase
        default: return true
        }
    }

    static func join(_ previous: String, _ next: String) -> String {
        let cjk = previous.unicodeScalars.contains { $0.properties.isIdeographic }
        var head = previous
        if head.hasSuffix(".") && !head.hasSuffix("…") { head.removeLast() }
        if head.hasSuffix("。") { head.removeLast() }
        return cjk ? head + next : head + " " + next
    }
}
