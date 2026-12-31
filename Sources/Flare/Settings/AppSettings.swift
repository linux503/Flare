import Foundation
import Carbon
import AppKit
import NaturalLanguage

final class AppSettings {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    var saveDirectory: URL {
        get {
            if let path = defaults.string(forKey: "saveDirectory"), !path.isEmpty {
                return URL(fileURLWithPath: path)
            }
            return FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Flare", isDirectory: true)
        }
        set {
            defaults.set(newValue.path, forKey: "saveDirectory")
            notify()
        }
    }

    /// 新建文档（TXT / Word / PPT / Excel）默认目录，与截图保存目录分开
    var documentDirectory: URL {
        get {
            if let path = defaults.string(forKey: "documentDirectory"), !path.isEmpty {
                return URL(fileURLWithPath: path)
            }
            return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Flare", isDirectory: true)
        }
        set {
            defaults.set(newValue.path, forKey: "documentDirectory")
            notify()
        }
    }

    var imageFormat: ImageFormat {
        get { ImageFormat(rawValue: defaults.string(forKey: "imageFormat") ?? "png") ?? .png }
        set { defaults.set(newValue.rawValue, forKey: "imageFormat"); notify() }
    }

    var copyToClipboard: Bool {
        get { defaults.object(forKey: "copyToClipboard") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "copyToClipboard"); notify() }
    }

    var openEditorAfterCapture: Bool {
        get { defaults.object(forKey: "openEditorAfterCapture") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "openEditorAfterCapture"); notify() }
    }

    var playSound: Bool {
        get { defaults.object(forKey: "playSound") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "playSound"); notify() }
    }

    var showMagnifier: Bool {
        get { defaults.object(forKey: "showMagnifier") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showMagnifier"); notify() }
    }

    /// 截图复制 / 保存 / 钉住时叠加高级水印；工具栏可当场开关
    var watermarkEnabled: Bool {
        get { defaults.object(forKey: "watermarkEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "watermarkEnabled"); notify() }
    }

    /// 录屏成片叠加水印
    var watermarkRecordEnabled: Bool {
        get { defaults.object(forKey: "watermarkRecordEnabled") as? Bool ?? false }
        set { defaults.set(newValue, forKey: "watermarkRecordEnabled"); notify() }
    }

    var watermarkText: String {
        get {
            let raw = defaults.string(forKey: "watermarkText") ?? ""
            return raw.isEmpty ? "FLARE PRO" : raw
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            defaults.set(trimmed.isEmpty ? "FLARE PRO" : String(trimmed.prefix(32)), forKey: "watermarkText")
            notify()
        }
    }

    var watermarkShowLogo: Bool {
        get { defaults.object(forKey: "watermarkShowLogo") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "watermarkShowLogo"); notify() }
    }

    var watermarkShowDate: Bool {
        get { defaults.object(forKey: "watermarkShowDate") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "watermarkShowDate"); notify() }
    }

    var watermarkPosition: WatermarkPosition {
        get { WatermarkPosition(rawValue: defaults.string(forKey: "watermarkPosition") ?? "") ?? .bottomRight }
        set { defaults.set(newValue.rawValue, forKey: "watermarkPosition"); notify() }
    }

    /// 0.7 … 1.4，默认 1.0
    var watermarkScale: Double {
        get {
            let value = defaults.object(forKey: "watermarkScale") as? Double ?? 1.0
            return min(1.4, max(0.7, value))
        }
        set { defaults.set(min(1.4, max(0.7, newValue)), forKey: "watermarkScale"); notify() }
    }

    /// 0.2 … 1.0，默认 0.78（底板透明，字标相对清晰）
    var watermarkOpacity: Double {
        get {
            let value = defaults.object(forKey: "watermarkOpacity") as? Double ?? 0.78
            return min(1.0, max(0.2, value))
        }
        set { defaults.set(min(1.0, max(0.2, newValue)), forKey: "watermarkOpacity"); notify() }
    }

    /// 打码样式：马赛克 / 模糊 / 涂黑 / 黑条
    var redactKind: RedactKind {
        get { RedactKind(rawValue: defaults.string(forKey: "redactKind") ?? "") ?? .mosaic }
        set { defaults.set(newValue.rawValue, forKey: "redactKind"); notify() }
    }

    var showInDock: Bool {
        get { defaults.object(forKey: "showInDock") as? Bool ?? false }
        set { defaults.set(newValue, forKey: "showInDock"); notify() }
    }

    var logoKind: AppLogoKind {
        get { AppLogoKind(rawValue: defaults.string(forKey: "logoKind") ?? "spark") ?? .spark }
        set {
            defaults.set(newValue.rawValue, forKey: "logoKind")
            LogoCatalog.invalidate()
            notify()
        }
    }

    var afterCaptureAction: AfterCaptureAction {
        get { AfterCaptureAction(rawValue: defaults.string(forKey: "afterCaptureAction") ?? "editor") ?? .editor }
        set { defaults.set(newValue.rawValue, forKey: "afterCaptureAction"); notify() }
    }

    /// 截图翻译的目标语言；原文语言由 OCR 自动识别
    var translateTargetLanguage: TranslateTargetLanguage {
        get {
            TranslateTargetLanguage(rawValue: defaults.string(forKey: "translateTargetLanguage") ?? "") ?? .zhHans
        }
        set { defaults.set(newValue.rawValue, forKey: "translateTargetLanguage"); notify() }
    }

    var translateAPIBaseURL: String {
        TranslateSecrets.payload()?.apiBaseURL ?? ""
    }

    var translateAPIKey: String {
        TranslateSecrets.payload()?.apiKey ?? ""
    }

    var translateAPIModel: String {
        TranslateSecrets.payload()?.model ?? ""
    }

    var translateAPIEndpoint: URL? {
        var base = translateAPIBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty else { return nil }
        return URL(string: base + "/chat/completions")
    }

    /// 历史记录保留时长；到期后自动清理应用管理的截图
    var historyRetention: HistoryRetention {
        get { HistoryRetention(rawValue: defaults.string(forKey: "historyRetention") ?? HistoryRetention.week.rawValue) ?? .week }
        set { defaults.set(newValue.rawValue, forKey: "historyRetention"); notify() }
    }

    /// 截图完成或复制/分享前，在本机检测密钥、证件、联系方式等
    var privacyModeEnabled: Bool {
        get { defaults.object(forKey: "privacyModeEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "privacyModeEnabled"); notify() }
    }

    /// 打开后不再弹窗，分享自动用遮挡图，原图只进本地历史
    var privacyAutoRedact: Bool {
        get { defaults.object(forKey: "privacyAutoRedact") as? Bool ?? false }
        set { defaults.set(newValue, forKey: "privacyAutoRedact"); notify() }
    }

    var appTheme: AppThemeKind {
        get { AppThemeKind.migrated(from: defaults.string(forKey: "appTheme")) }
        set { defaults.set(newValue.rawValue, forKey: "appTheme"); notify() }
    }

    /// 主窗口透明度：1 = 不透明，越低越通透（约 0.72…1.0）
    /// 静默写入，避免拖动滑块时反复重注册热键 / 重建菜单
    var windowOpacity: Double {
        get {
            let v = defaults.object(forKey: "windowOpacity") as? Double ?? 1.0
            return min(1, max(0.72, v))
        }
        set {
            defaults.set(min(1, max(0.72, newValue)), forKey: "windowOpacity")
        }
    }

    // MARK: - Recording

    var recordDirectory: URL {
        get {
            if let path = defaults.string(forKey: "recordDirectory"), !path.isEmpty {
                return URL(fileURLWithPath: path)
            }
            return FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Flare", isDirectory: true)
        }
        set {
            defaults.set(newValue.path, forKey: "recordDirectory")
            notify()
        }
    }

    var recordShowCursor: Bool {
        get { defaults.object(forKey: "recordShowCursor") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "recordShowCursor"); notify() }
    }

    var recordExcludeFlare: Bool {
        get { defaults.object(forKey: "recordExcludeFlare") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "recordExcludeFlare"); notify() }
    }

    var recordHideFlareWindows: Bool {
        get { defaults.object(forKey: "recordHideFlareWindows") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "recordHideFlareWindows"); notify() }
    }

    /// 开始录屏前倒计时秒数；0 = 立即开始
    var recordCountdownSeconds: Int {
        get {
            let v = defaults.object(forKey: "recordCountdownSeconds") as? Int ?? 3
            return min(10, max(0, v))
        }
        set { defaults.set(min(10, max(0, newValue)), forKey: "recordCountdownSeconds"); notify() }
    }

    var recordFPS: Int {
        get {
            let v = defaults.object(forKey: "recordFPS") as? Int ?? 30
            return [15, 24, 30, 60].contains(v) ? v : 30
        }
        set { defaults.set(newValue, forKey: "recordFPS"); notify() }
    }

    /// 默认录屏范围：全屏 / 区域 / 窗口
    var recordMode: RecordCaptureMode {
        get {
            let raw = defaults.string(forKey: "recordMode") ?? RecordCaptureMode.fullScreen.rawValue
            return RecordCaptureMode(rawValue: raw) ?? .fullScreen
        }
        set { defaults.set(newValue.rawValue, forKey: "recordMode"); notify() }
    }

    /// 清晰度预设
    var recordQuality: RecordQualityPreset {
        get {
            let raw = defaults.integer(forKey: "recordQuality")
            return RecordQualityPreset(rawValue: raw) ?? .high
        }
        set { defaults.set(newValue.rawValue, forKey: "recordQuality"); notify() }
    }

    /// 录屏声音：默认关闭。可选系统声音、麦克风，或两者。
    var recordAudioSource: RecordAudioSource {
        get {
            if let raw = defaults.string(forKey: "recordAudioSource"),
               let value = RecordAudioSource(rawValue: raw) {
                return value
            }
            return .off
        }
        set { defaults.set(newValue.rawValue, forKey: "recordAudioSource"); notify() }
    }

    // MARK: - Hotkeys

    func shortcut(for action: HotKeyAction) -> HotKeyShortcut {
        let def = action.defaultShortcut
        let codeKey = "\(action.rawValue)KeyCode"
        let modKey = "\(action.rawValue)Modifiers"
        guard defaults.object(forKey: codeKey) != nil || defaults.object(forKey: modKey) != nil else {
            return def
        }
        let code = UInt32(defaults.object(forKey: codeKey) as? Int ?? Int(def.keyCode))
        let mods = UInt32(defaults.object(forKey: modKey) as? Int ?? Int(def.modifiers))
        let stored = HotKeyShortcut(keyCode: code, modifiers: mods)
        if isCorrupted(stored) { return def }
        return stored
    }

    func setShortcut(_ shortcut: HotKeyShortcut, for action: HotKeyAction, notifyObservers: Bool = true) {
        guard !isCorrupted(shortcut) else { return }
        defaults.set(Int(shortcut.keyCode), forKey: "\(action.rawValue)KeyCode")
        defaults.set(Int(shortcut.modifiers), forKey: "\(action.rawValue)Modifiers")
        if notifyObservers { notify() }
    }

    func resetHotkeys() {
        for action in HotKeyAction.allCases {
            let def = action.defaultShortcut
            defaults.set(Int(def.keyCode), forKey: "\(action.rawValue)KeyCode")
            defaults.set(Int(def.modifiers), forKey: "\(action.rawValue)Modifiers")
        }
        notify()
    }

    /// 与旧字段兼容（若用户升级前已有设置）
    func migrateLegacyHotkeysIfNeeded() {
        let migratedKey = "hotkeysMigratedV2"
        guard defaults.bool(forKey: migratedKey) == false else { return }
        defaults.set(true, forKey: migratedKey)

        func absorb(_ legacyCode: String, _ legacyMod: String, _ action: HotKeyAction, _ fallbackMod: UInt32) {
            guard defaults.object(forKey: legacyCode) != nil else { return }
            let code = UInt32(defaults.integer(forKey: legacyCode))
            let mods = UInt32(defaults.object(forKey: legacyMod) as? Int ?? Int(fallbackMod))
            defaults.set(Int(code), forKey: "\(action.rawValue)KeyCode")
            defaults.set(Int(mods), forKey: "\(action.rawValue)Modifiers")
        }

        absorb("areaKeyCode", "areaModifiers", .area, HotKeyDefaults.cmdShift)
        absorb("windowKeyCode", "windowModifiers", .window, HotKeyDefaults.cmdShift)
        absorb("screenKeyCode", "screenModifiers", .screen, HotKeyDefaults.cmdShift)
        absorb("historyKeyCode", "historyModifiers", .history, HotKeyDefaults.cmdOption)
    }

    /// 修复曾把无效/半录制快捷键写成 ⌘A（keyCode=0, mods=cmd）导致热键失效
    func sanitizeHotkeysIfNeeded() {
        let key = "hotkeysSanitizedV3"
        var changed = false
        for action in HotKeyAction.allCases {
            let codeKey = "\(action.rawValue)KeyCode"
            let modKey = "\(action.rawValue)Modifiers"
            guard defaults.object(forKey: codeKey) != nil || defaults.object(forKey: modKey) != nil else { continue }
            let code = UInt32(defaults.object(forKey: codeKey) as? Int ?? 0)
            let mods = UInt32(defaults.object(forKey: modKey) as? Int ?? 0)
            let stored = HotKeyShortcut(keyCode: code, modifiers: mods)
            if isCorrupted(stored) {
                let def = action.defaultShortcut
                defaults.set(Int(def.keyCode), forKey: codeKey)
                defaults.set(Int(def.modifiers), forKey: modKey)
                changed = true
            }
        }
        if changed || defaults.bool(forKey: key) == false {
            defaults.set(true, forKey: key)
            if changed { notify() }
        }
    }

    /// 无修饰键，或「仅 ⌘ + A(keyCode 0)」——录制取消/写入失败时的常见坏值
    private func isCorrupted(_ shortcut: HotKeyShortcut) -> Bool {
        if shortcut.modifiers == 0 { return true }
        if shortcut.keyCode == 0 && shortcut.modifiers == UInt32(cmdKey) { return true }
        return false
    }

    /// 将旧的 ⌘⇧3/4/5（与系统截图冲突）迁移到 ⌘⌥3/4/5/6
    func migrateSystemConflictHotkeysIfNeeded() {
        let key = "hotkeysMigratedV5CmdOption"
        guard defaults.bool(forKey: key) == false else { return }
        defaults.set(true, forKey: key)

        let systemConflictMods = HotKeyDefaults.cmdShift
        let conflictKeys: Set<UInt32> = [
            HotKeyDefaults.delayKey,
            HotKeyDefaults.screenKey,
            HotKeyDefaults.areaKey,
            HotKeyDefaults.windowKey
        ]

        var changed = false
        for action in HotKeyAction.allCases {
            let codeKey = "\(action.rawValue)KeyCode"
            let modKey = "\(action.rawValue)Modifiers"
            if defaults.object(forKey: codeKey) == nil && defaults.object(forKey: modKey) == nil {
                let def = action.defaultShortcut
                defaults.set(Int(def.keyCode), forKey: codeKey)
                defaults.set(Int(def.modifiers), forKey: modKey)
                changed = true
                continue
            }
            let code = UInt32(defaults.object(forKey: codeKey) as? Int ?? 0)
            let mods = UInt32(defaults.object(forKey: modKey) as? Int ?? 0)
            if mods == systemConflictMods && conflictKeys.contains(code) {
                let def = action.defaultShortcut
                defaults.set(Int(def.keyCode), forKey: codeKey)
                defaults.set(Int(def.modifiers), forKey: modKey)
                changed = true
            }
        }
        // history 若仍是旧 cmdShift，也迁到默认
        let historyMods = UInt32(defaults.object(forKey: "historyModifiers") as? Int ?? 0)
        if historyMods == systemConflictMods {
            let def = HotKeyAction.history.defaultShortcut
            defaults.set(Int(def.keyCode), forKey: "historyKeyCode")
            defaults.set(Int(def.modifiers), forKey: "historyModifiers")
            changed = true
        }
        if changed { notify() }
    }

    func load() {
        TranslateSecrets.bootstrap()
        migrateDefaultLogoIfNeeded()
        migrateLegacyHotkeysIfNeeded()
        sanitizeHotkeysIfNeeded()
        migrateSystemConflictHotkeysIfNeeded()
        for action in HotKeyAction.allCases {
            let codeKey = "\(action.rawValue)KeyCode"
            let modKey = "\(action.rawValue)Modifiers"
            if defaults.object(forKey: codeKey) == nil || defaults.object(forKey: modKey) == nil {
                let def = action.defaultShortcut
                defaults.set(Int(def.keyCode), forKey: codeKey)
                defaults.set(Int(def.modifiers), forKey: modKey)
            }
        }
        // 目录创建挪到后台，不堵启动主线程
        let save = saveDirectory
        let docs = documentDirectory
        let records = recordDirectory
        DispatchQueue.global(qos: .utility).async {
            try? FileManager.default.createDirectory(at: save, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
        }
    }

    private func migrateDefaultLogoIfNeeded() {
        let flag = "logoDefaultSparkV1"
        guard defaults.bool(forKey: flag) == false else { return }
        defaults.set(true, forKey: flag)
        if defaults.string(forKey: "logoKind") == nil {
            defaults.set(AppLogoKind.spark.rawValue, forKey: "logoKind")
        }
    }

    private func notify() {
        NotificationCenter.default.post(name: .flareSettingsChanged, object: nil)
    }
}

enum ImageFormat: String, CaseIterable, Identifiable {
    case png, jpeg, tiff
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .png: return "PNG"
        case .jpeg: return "JPEG"
        case .tiff: return "TIFF"
        }
    }
    var fileExtension: String { rawValue }
}

enum WatermarkPosition: String, CaseIterable, Identifiable {
    case bottomRight, bottomLeft, topRight, topLeft
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .bottomRight: return L("右下")
        case .bottomLeft: return L("左下")
        case .topRight: return L("右上")
        case .topLeft: return L("左上")
        }
    }
}

enum TranslateTargetLanguage: String, CaseIterable, Identifiable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"
    case ko = "ko"
    case fr = "fr"
    case de = "de"
    case es = "es"
    case ru = "ru"
    case pt = "pt"
    case it = "it"
    case vi = "vi"
    case th = "th"
    case ar = "ar"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .zhHans: return L("简体中文")
        case .zhHant: return L("繁体中文")
        case .en: return L("英语")
        case .ja: return L("日语")
        case .ko: return L("韩语")
        case .fr: return L("法语")
        case .de: return L("德语")
        case .es: return L("西班牙语")
        case .ru: return L("俄语")
        case .pt: return L("葡萄牙语")
        case .it: return L("意大利语")
        case .vi: return L("越南语")
        case .th: return L("泰语")
        case .ar: return L("阿拉伯语")
        }
    }

    func matches(_ language: NLLanguage?) -> Bool {
        guard let language, language != .undetermined else { return false }
        let raw = language.rawValue.lowercased()
        let mine = rawValue.lowercased()
        if raw == mine { return true }
        switch self {
        case .zhHans:
            return raw == "zh" || raw.hasPrefix("zh-hans") || raw == "zh-cn"
        case .zhHant:
            return raw.hasPrefix("zh-hant") || raw == "zh-tw" || raw == "zh-hk"
        case .en:
            return raw == "en" || raw.hasPrefix("en-")
        case .ja:
            return raw == "ja" || raw.hasPrefix("ja-")
        case .ko:
            return raw == "ko" || raw.hasPrefix("ko-")
        default:
            return raw == mine || raw.hasPrefix(mine + "-")
        }
    }

    static func displayName(for language: NLLanguage?) -> String {
        guard let language, language != .undetermined else { return L("自动识别") }
        if let match = TranslateTargetLanguage.allCases.first(where: { $0.matches(language) }) {
            return match.displayName
        }
        return Locale.current.localizedString(forIdentifier: language.rawValue) ?? language.rawValue
    }
}

enum AfterCaptureAction: String, CaseIterable, Identifiable {
    case editor, clipboard, save, pin
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .editor: return L("打开编辑器")
        case .clipboard: return L("复制到剪贴板")
        case .save: return L("保存到文件")
        case .pin: return L("钉在屏幕上")
        }
    }
    var hint: String {
        switch self {
        case .editor: return L("双击选区后进入标注")
        case .clipboard: return L("双击选区后直接复制")
        case .save: return L("双击选区后写入保存目录")
        case .pin: return L("双击选区后钉在桌面")
        }
    }
}

enum HistoryRetention: String, CaseIterable, Identifiable {
    case hour
    case day
    case week
    case month

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hour: return L("1 小时")
        case .day: return L("1 天")
        case .week: return L("1 周")
        case .month: return L("1 月")
        }
    }

    var timeInterval: TimeInterval {
        switch self {
        case .hour: return 60 * 60
        case .day: return 24 * 60 * 60
        case .week: return 7 * 24 * 60 * 60
        case .month: return 30 * 24 * 60 * 60
        }
    }
}

enum RecordAudioSource: String, CaseIterable, Identifiable {
    case off
    case system
    case microphone
    case both

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .off: return L("关闭")
        case .system: return L("系统声音")
        case .microphone: return L("麦克风")
        case .both: return L("系统 + 麦克风")
        }
    }

    var capturesSystem: Bool { self == .system || self == .both }
    var capturesMicrophone: Bool { self == .microphone || self == .both }

    var toastHint: String {
        switch self {
        case .off: return ""
        case .system: return L(" · 系统声音")
        case .microphone: return L(" · 麦克风")
        case .both: return L(" · 系统+麦克风")
        }
    }
}

enum RecordCaptureMode: String, CaseIterable, Identifiable {
    case fullScreen
    case area
    case window

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fullScreen: return L("全屏")
        case .area: return L("区域")
        case .window: return L("窗口")
        }
    }

    var hint: String {
        switch self {
        case .fullScreen: return L("录当前显示器")
        case .area: return L("拖选一块画面")
        case .window: return L("单击要录的窗口")
        }
    }

    var glyph: SnapGlyph {
        switch self {
        case .fullScreen: return .screen
        case .area: return .area
        case .window: return .window
        }
    }
}

enum RecordQualityPreset: Int, CaseIterable, Identifiable {
    case performance = 0
    case standard = 1
    case high = 2
    case ultra = 3

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .performance: return L("流畅 720p")
        case .standard: return L("标准 1080p")
        case .high: return L("高清 原分辨率")
        case .ultra: return L("超清 高码率")
        }
    }

    /// 相对原生分辨率的缩放（区域录屏时作用于选区尺寸）
    var resolutionScale: CGFloat {
        switch self {
        case .performance: return 0.5
        case .standard: return 0.75
        case .high: return 1.0
        case .ultra: return 1.0
        }
    }

    var bitrateMultiplier: Double {
        switch self {
        case .performance: return 0.55
        case .standard: return 0.85
        case .high: return 1.0
        case .ultra: return 1.65
        }
    }
}

extension HotKeyShortcut {
    var nsModifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        return flags
    }

    /// 用于 NSMenuItem.keyEquivalent（单字符，小写）
    var menuKeyEquivalent: String {
        let name = HotKeyShortcut.keyName(keyCode: keyCode)
        if name.count == 1 { return name.lowercased() }
        // 功能键等菜单支持有限，留空（仍由全局热键触发）
        switch keyCode {
        case UInt32(kVK_Space): return " "
        default: return ""
        }
    }
}
