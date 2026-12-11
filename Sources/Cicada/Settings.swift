import AppKit
import Foundation
import os

enum SourceMode: Equatable {
    case auto
    case fixed(Lang)
}

@MainActor
final class AppSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var sourceMode: SourceMode {
        didSet {
            guard sourceMode != oldValue else { return }
            switch sourceMode {
            case .auto: defaults.set("auto", forKey: "sourceMode")
            case .fixed(let lang): defaults.set(lang.locale, forKey: "sourceMode")
            }
        }
    }
    @Published var target: String {
        didSet { if target != oldValue { defaults.set(target, forKey: "target") } }
    }
    @Published var subtitles: String {
        didSet { if subtitles != oldValue { defaults.set(subtitles, forKey: "subtitles") } }
    }
    @Published var notesLanguage: String {
        didSet { if notesLanguage != oldValue { defaults.set(notesLanguage, forKey: "notesLanguage") } }
    }
    @Published var speakEnabled: Bool {
        didSet { if speakEnabled != oldValue { defaults.set(speakEnabled, forKey: "speakEnabled") } }
    }
    @Published var speakConfirmed: Bool {
        didSet { if speakConfirmed != oldValue { defaults.set(speakConfirmed, forKey: "speakConfirmed") } }
    }
    @Published var speakHandsFree: Bool {
        didSet { if speakHandsFree != oldValue { defaults.set(speakHandsFree, forKey: "speakHandsFree") } }
    }
    @Published var speakFrom: String {
        didSet { if speakFrom != oldValue { defaults.set(speakFrom, forKey: "speakFrom") } }
    }
    @Published var speakTo: String {
        didSet { if speakTo != oldValue { defaults.set(speakTo, forKey: "speakTo") } }
    }
    @Published var speakOutput: String {
        didSet { if speakOutput != oldValue { defaults.set(speakOutput, forKey: "speakOutput") } }
    }
    @Published var autoSystemMic: Bool {
        didSet { if autoSystemMic != oldValue { defaults.set(autoSystemMic, forKey: "autoSystemMic") } }
    }
    @Published var speakMic: String {
        didSet { if speakMic != oldValue { defaults.set(speakMic, forKey: "speakMic") } }
    }
    @Published var savedSystemInput: String {
        didSet { if savedSystemInput != oldValue { defaults.set(savedSystemInput, forKey: "savedSystemInput") } }
    }
    @Published var recordAudio: Bool {
        didSet { if recordAudio != oldValue { defaults.set(recordAudio, forKey: "recordAudio") } }
    }
    @Published var exportOn: Bool {
        didSet { if exportOn != oldValue { defaults.set(exportOn, forKey: "exportOn") } }
    }
    @Published var exportFolder: String {
        didSet { if exportFolder != oldValue { defaults.set(exportFolder, forKey: "exportFolder") } }
    }
    @Published var importLanguage: String {
        didSet { if importLanguage != oldValue { defaults.set(importLanguage, forKey: "importLanguage") } }
    }
    @Published var importNotes: Bool {
        didSet { if importNotes != oldValue { defaults.set(importNotes, forKey: "importNotes") } }
    }
    @Published var overlayAuto: Bool {
        didSet { if overlayAuto != oldValue { defaults.set(overlayAuto, forKey: "overlayAuto") } }
    }
    @Published var overlayHideAfter: Double {
        didSet { if overlayHideAfter != oldValue { defaults.set(overlayHideAfter, forKey: "overlayHideAfter") } }
    }

    @Published var talkKey: Shortcut {
        didSet { if talkKey != oldValue { defaults.set(talkKey.stored, forKey: "talkKey") } }
    }
    @Published var toggleKey: Shortcut {
        didSet { if toggleKey != oldValue { defaults.set(toggleKey.stored, forKey: "toggleKey") } }
    }

    @Published var displayMode: String {
        didSet { if displayMode != oldValue { defaults.set(displayMode, forKey: "displayMode") } }
    }
    @Published var speakVoices: [String: String] {
        didSet { if speakVoices != oldValue { defaults.set(speakVoices, forKey: "speakVoices") } }
    }
    @Published var aiModel: String {
        didSet { if aiModel != oldValue { defaults.set(aiModel, forKey: "aiModel") } }
    }
    @Published var aiProvider: String {
        didSet { if aiProvider != oldValue { defaults.set(aiProvider, forKey: "aiProvider") } }
    }
    @Published var aiModels: [String: String] {
        didSet { if aiModels != oldValue { defaults.set(aiModels, forKey: "aiModels") } }
    }
    @Published var aiVoiceModels: [String: String] {
        didSet { if aiVoiceModels != oldValue { defaults.set(aiVoiceModels, forKey: "aiVoiceModels") } }
    }
    @Published var aiCustomBase: String {
        didSet { if aiCustomBase != oldValue { defaults.set(aiCustomBase, forKey: "aiCustomBase") } }
    }
    @Published var aiCustomVoiceBase: String {
        didSet { if aiCustomVoiceBase != oldValue { defaults.set(aiCustomVoiceBase, forKey: "aiCustomVoiceBase") } }
    }
    @Published var aiCustomVoice: String {
        didSet { if aiCustomVoice != oldValue { defaults.set(aiCustomVoice, forKey: "aiCustomVoice") } }
    }
    @Published var aiCustomHearModel: String {
        didSet { if aiCustomHearModel != oldValue { defaults.set(aiCustomHearModel, forKey: "aiCustomHearModel") } }
    }
    @Published var aiCustomHearBase: String {
        didSet { if aiCustomHearBase != oldValue { defaults.set(aiCustomHearBase, forKey: "aiCustomHearBase") } }
    }
    @Published var aiCustomRecognize: Bool {
        didSet { if aiCustomRecognize != oldValue { defaults.set(aiCustomRecognize, forKey: "aiCustomRecognize") } }
    }
    @Published var aiCustomNotesOwn: Bool {
        didSet { if aiCustomNotesOwn != oldValue { defaults.set(aiCustomNotesOwn, forKey: "aiCustomNotesOwn") } }
    }
    @Published var aiCustomNotesBase: String {
        didSet { if aiCustomNotesBase != oldValue { defaults.set(aiCustomNotesBase, forKey: "aiCustomNotesBase") } }
    }
    @Published var aiCustomOnly: Bool {
        didSet { if aiCustomOnly != oldValue { defaults.set(aiCustomOnly, forKey: "aiCustomOnly") } }
    }

    var provider: AIProvider { AIProvider.named(aiProvider) }

    var aiConfig: AIConfig {
        let p = provider
        switch p.id {
        case .ling:
            return AIConfig(provider: p, base: p.base, textModel: aiModel, voiceModel: p.voiceModels.first?.id, voiceBase: p.base)
        case .custom:
            let base = AIProvider.customBase(aiCustomBase)
            let voice = (aiVoiceModels["custom"] ?? "").trimmingCharacters(in: .whitespaces)
            let voiceBase = aiCustomVoiceBase.isEmpty ? base : AIProvider.customBase(aiCustomVoiceBase)
            let name = aiCustomVoice.trimmingCharacters(in: .whitespaces)
            let hear = aiCustomHearModel.trimmingCharacters(in: .whitespaces)
            let hearBase = aiCustomHearBase.isEmpty ? base : AIProvider.customBase(aiCustomHearBase)
            let recognizes = aiCustomRecognize && !hear.isEmpty
            let textModel = aiModels["custom"] ?? ""
            let notesModel = (aiModels["custom.notes"] ?? "").trimmingCharacters(in: .whitespaces)
            let notesAddress = aiCustomNotesOwn ? aiCustomNotesBase.trimmingCharacters(in: .whitespaces) : ""
            let notesBase = notesAddress.isEmpty ? nil : AIProvider.customBase(notesAddress)
            return AIConfig(provider: p, base: base, textModel: textModel, voiceModel: voice.isEmpty ? nil : voice,
                            voiceBase: voiceBase, customVoice: name.isEmpty ? nil : name,
                            hearModel: recognizes ? hear : nil, hearBase: recognizes ? hearBase : nil,
                            notesModel: notesModel.isEmpty || notesModel == textModel ? nil : notesModel,
                            notesBase: notesBase == base ? nil : notesBase, notesOwnService: aiCustomNotesOwn,
                            notesBadAddress: !notesAddress.isEmpty && notesBase == nil)
        default:
            return AIConfig(provider: p, base: p.base, textModel: aiModels[p.id.rawValue] ?? p.textModels.first?.id ?? "",
                            voiceModel: p.hasVoices ? aiVoiceModels[p.id.rawValue] ?? p.voiceModels.first?.id : nil, voiceBase: p.base)
        }
    }

    var textModel: String { aiConfig.textModel }

    @Published var showInDock: Bool {
        didSet { if showInDock != oldValue { defaults.set(showInDock, forKey: "showInDock") } }
    }

    @Published var startWithApp: Bool {
        didSet { if startWithApp != oldValue { defaults.set(startWithApp, forKey: "startWithApp") } }
    }
    @Published var endWithApp: Bool {
        didSet { if endWithApp != oldValue { defaults.set(endWithApp, forKey: "endWithApp") } }
    }
    @Published var silenceEnd: String {
        didSet { if silenceEnd != oldValue { defaults.set(silenceEnd, forKey: "silenceEnd") } }
    }
    @Published var silenceMinutes: Double {
        didSet { if silenceMinutes != oldValue { defaults.set(silenceMinutes, forKey: "silenceMinutes") } }
    }

    @Published var notesCapturable: Bool {
        didSet { if notesCapturable != oldValue { defaults.set(notesCapturable, forKey: "notesCapturable") } }
    }

    @Published var speakerVoices: Bool {
        didSet { if speakerVoices != oldValue { defaults.set(speakerVoices, forKey: "speakerVoices") } }
    }

    @Published var speakerEveryLine: Bool {
        didSet { if speakerEveryLine != oldValue { defaults.set(speakerEveryLine, forKey: "speakerEveryLine") } }
    }

    @Published var speakerMemory: Bool {
        didSet { if speakerMemory != oldValue { defaults.set(speakerMemory, forKey: "speakerMemory") } }
    }

    @Published var fixMisheard: Bool {
        didSet { if fixMisheard != oldValue { defaults.set(fixMisheard, forKey: "fixMisheard") } }
    }

    @Published var askNames: Bool {
        didSet { if askNames != oldValue { defaults.set(askNames, forKey: "askNames") } }
    }

    @Published var listenSource: String {
        didSet { if listenSource != oldValue { defaults.set(listenSource, forKey: "listenSource") } }
    }
    @Published var autoMicOnStart: Bool {
        didSet { if autoMicOnStart != oldValue { defaults.set(autoMicOnStart, forKey: "autoMicOnStart") } }
    }
    @Published var hearEngine: String {
        didSet { if hearEngine != oldValue { defaults.set(hearEngine, forKey: "hearEngine") } }
    }
    @Published var micHearEngine: String {
        didSet { if micHearEngine != oldValue { defaults.set(micHearEngine, forKey: "micHearEngine") } }
    }
    @Published var translateEngine: String {
        didSet { if translateEngine != oldValue { defaults.set(translateEngine, forKey: "translateEngine") } }
    }
    @Published var roomMicUID: String {
        didSet { if roomMicUID != oldValue { defaults.set(roomMicUID, forKey: "roomMicUID") } }
    }
    var listensToRoom: Bool { listenSource == "room" }
    var hearsRoom: Bool { listenSource != "system" }
    var hearsBoth: Bool { listenSource == "both" }

    @Published var diagnostics: Bool {
        didSet { if diagnostics != oldValue { defaults.set(diagnostics, forKey: "diagnostics") } }
    }

    var debug: Bool { defaults.bool(forKey: "debug") }

    init() {
        if let s = defaults.string(forKey: "sourceMode"), s != "auto",
           let lang = sourceLanguages.first(where: { $0.locale == s }) {
            sourceMode = .fixed(lang)
        } else {
            sourceMode = .auto
        }
        target = defaults.string(forKey: "target") ?? "system"
        subtitles = defaults.string(forKey: "subtitles") ?? "both"
        notesLanguage = defaults.string(forKey: "notesLanguage") ?? "mine"
        speakEnabled = defaults.bool(forKey: "speakEnabled")
        speakConfirmed = defaults.object(forKey: "speakConfirmed") as? Bool ?? defaults.bool(forKey: "speakEnabled")
        speakFrom = defaults.string(forKey: "speakFrom")
            ?? speakLocale(forLanguage: Cicada.myLanguage(systemLanguages: Locale.preferredLanguages))
        speakHandsFree = defaults.bool(forKey: "speakHandsFree")
        speakTo = defaults.string(forKey: "speakTo") ?? "room"
        speakOutput = defaults.string(forKey: "speakOutput") ?? ""
        autoSystemMic = defaults.object(forKey: "autoSystemMic") as? Bool ?? true
        speakMic = defaults.string(forKey: "speakMic") ?? ""
        savedSystemInput = defaults.string(forKey: "savedSystemInput") ?? ""
        recordAudio = defaults.object(forKey: "recordAudio") as? Bool ?? true
        exportOn = defaults.bool(forKey: "exportOn")
        exportFolder = defaults.string(forKey: "exportFolder") ?? ""
        importLanguage = defaults.string(forKey: "importLanguage") ?? "auto"
        importNotes = defaults.object(forKey: "importNotes") as? Bool ?? true
        overlayAuto = defaults.object(forKey: "overlayAuto") as? Bool ?? true
        overlayHideAfter = defaults.object(forKey: "overlayHideAfter") as? Double ?? 4
        talkKey = Shortcut(stored: defaults.string(forKey: "talkKey")) ?? .defaultTalk
        toggleKey = Shortcut(stored: defaults.string(forKey: "toggleKey")) ?? .defaultToggle
        aiModel = defaults.string(forKey: "aiModel") ?? "Ling-3.1-flash"
        aiProvider = defaults.string(forKey: "aiProvider") ?? "custom"
        aiModels = defaults.dictionary(forKey: "aiModels") as? [String: String] ?? [:]
        aiVoiceModels = defaults.dictionary(forKey: "aiVoiceModels") as? [String: String] ?? [:]
        aiCustomBase = defaults.string(forKey: "aiCustomBase") ?? ""
        aiCustomVoiceBase = defaults.string(forKey: "aiCustomVoiceBase") ?? ""
        aiCustomVoice = defaults.string(forKey: "aiCustomVoice") ?? ""
        aiCustomHearModel = defaults.string(forKey: "aiCustomHearModel") ?? ""
        aiCustomHearBase = defaults.string(forKey: "aiCustomHearBase") ?? ""
        aiCustomRecognize = defaults.bool(forKey: "aiCustomRecognize")
        aiCustomOnly = defaults.bool(forKey: "aiCustomOnly")
        aiCustomNotesOwn = defaults.bool(forKey: "aiCustomNotesOwn")
        aiCustomNotesBase = defaults.string(forKey: "aiCustomNotesBase") ?? ""
        displayMode = defaults.string(forKey: "displayMode") ?? "notes"
        speakVoices = defaults.dictionary(forKey: "speakVoices") as? [String: String] ?? [:]
        startWithApp = defaults.object(forKey: "startWithApp") as? Bool ?? true
        endWithApp = defaults.object(forKey: "endWithApp") as? Bool ?? true
        showInDock = defaults.object(forKey: "showInDock") as? Bool ?? true
        silenceEnd = defaults.string(forKey: "silenceEnd") ?? "prompt"
        silenceMinutes = defaults.object(forKey: "silenceMinutes") as? Double ?? 10
        listenSource = ["room", "both"].contains(defaults.string(forKey: "listenSource")) ? defaults.string(forKey: "listenSource")! : "system"
        autoMicOnStart = defaults.object(forKey: "autoMicOnStart") as? Bool ?? true
        hearEngine = defaults.string(forKey: "hearEngine") ?? LiveEngine.scribe.rawValue
        micHearEngine = defaults.string(forKey: "micHearEngine") ?? LiveEngine.qwen.rawValue
        translateEngine = defaults.string(forKey: "translateEngine") ?? "cloud"
        roomMicUID = defaults.string(forKey: "roomMicUID") ?? ""
        diagnostics = defaults.object(forKey: "diagnostics") as? Bool ?? DevBuild.isDev
        notesCapturable = defaults.bool(forKey: "notesCapturable")
        fixMisheard = defaults.object(forKey: "fixMisheard") as? Bool ?? true
        askNames = defaults.object(forKey: "askNames") as? Bool ?? true
        if defaults.bool(forKey: "speakerVoicesRegular") {
            speakerVoices = defaults.bool(forKey: "speakerVoices")
        } else {
            speakerVoices = true
            defaults.set(true, forKey: "speakerVoices")
            defaults.set(true, forKey: "speakerVoicesRegular")
        }
        speakerMemory = defaults.object(forKey: "speakerMemory") as? Bool ?? true
        speakerEveryLine = defaults.object(forKey: "speakerEveryLine") as? Bool ?? false
    }



    func resolvedTarget(source: String?) -> String {
        target == "system" ? followSystemTarget(source: source, systemLanguages: Locale.preferredLanguages) : target
    }

    var myLanguage: String {
        target == "system" ? Cicada.myLanguage(systemLanguages: Locale.preferredLanguages) : target
    }

    func systemTargetDescription() -> String {
        let prefs = Locale.preferredLanguages
        let mine = Cicada.myLanguage(systemLanguages: prefs)
        return [mine, followSystemTarget(source: mine, systemLanguages: prefs)].map(targetName).joined(separator: " / ")
    }

    var speakFromLang: Lang {
        sourceLanguages.first(where: { $0.locale == speakFrom }) ?? sourceLanguages[0]
    }
}

private final class AsyncDebugLog: @unchecked Sendable {
    static let shared = AsyncDebugLog()
    private let queue = DispatchQueue(label: "com.stephen.ear.log", qos: .utility)
    private let lock = OSAllocatedUnfairLock(initialState: (pending: [(Double, String)](), scheduled: false))
    private var fd: Int32 = -1
    private var openedPath = ""
    private var writesSinceStat = 0
    private var cachedDebug: Bool

    private init() {
        cachedDebug = UserDefaults.standard.bool(forKey: "debug")
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: nil) { [weak self] _ in
            self?.cachedDebug = UserDefaults.standard.bool(forKey: "debug")
        }
    }

    var isDebug: Bool { cachedDebug }

    func write(_ message: String) {
        let ts = CFAbsoluteTimeGetCurrent()
        let shouldSchedule = lock.withLock { state -> Bool in
            state.pending.append((ts, message))
            if state.scheduled { return false }
            state.scheduled = true
            return true
        }
        if shouldSchedule {
            queue.async { [self] in drain() }
        }
    }

    func flush() {
        queue.sync { drain() }
    }

    private func drain() {
        let batch = lock.withLock { state -> [(Double, String)] in
            state.scheduled = false
            let items = state.pending
            state.pending.removeAll(keepingCapacity: true)
            return items
        }
        guard !batch.isEmpty else { return }
        let handle = ensureFD(DevBuild.logPath)
        guard handle >= 0 else { return }
        var out = String()
        out.reserveCapacity(batch.count * 80)
        for (ts, msg) in batch {
            out.append(Date(timeIntervalSinceReferenceDate: ts).description)
            out.append(" ")
            out.append(msg)
            out.append("\n")
        }
        out.withUTF8 { buf in
            guard let base = buf.baseAddress, !buf.isEmpty else { return }
            _ = Darwin.write(handle, base, buf.count)
        }
    }

    private func ensureFD(_ path: String) -> Int32 {
        if fd >= 0 && openedPath == path {
            writesSinceStat += 1
            if writesSinceStat < 64 { return fd }
            writesSinceStat = 0
            var st = stat()
            if fstat(fd, &st) == 0 && st.st_nlink > 0 { return fd }
            close(fd)
            fd = -1
        } else if fd >= 0 {
            close(fd)
            fd = -1
        }
        let next = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
        if next >= 0 {
            fd = next
            openedPath = path
            writesSinceStat = 0
        }
        return fd
    }
}

func debugLog(_ message: String) {
    if Thread.isMainThread, debugLogCapture != nil { debugLogCapture?.append(message) }
    AsyncDebugLog.shared.write(message)
}

func contentLog(_ message: @autoclosure () -> String) {
    if AsyncDebugLog.shared.isDebug { debugLog(message()) }
}

extension AppSettings: FixSwitches {}

extension AppSettings: ImportSettings {}

extension AppSettings: FolderExportPrefs {}
