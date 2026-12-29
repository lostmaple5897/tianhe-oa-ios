import Foundation
import Security

final class Prefs {
    static let shared = Prefs()
    private let defaults = UserDefaults(suiteName: "th_oa_approval_prefs") ?? .standard
    private let keychainService = "com.sdsthxf.oa.approval"

    private init() {}

    private let pubA = "http://221.2."
    private let pubB = "67.134:66/th/"
    private let lanA = "http://192.168."
    private let lanB = "0.250:66/th/"

    var serverPublic: String { pubA + pubB }
    var serverLan: String { lanA + lanB }

    var server: String {
        get {
            let s = defaults.string(forKey: "server") ?? serverPublic
            return s.hasSuffix("/") ? s : s + "/"
        }
        set {
            var s = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.hasPrefix("http://") && !s.hasPrefix("https://") { s = "http://" + s }
            if !s.hasSuffix("/") { s += "/" }
            defaults.set(s, forKey: "server")
        }
    }

    var serverLabel: String {
        if server == serverPublic { return "外网" }
        if server == serverLan { return "内网" }
        return "自定义"
    }

    var user: String {
        get { defaults.string(forKey: "user") ?? "" }
        set { defaults.set(newValue, forKey: "user") }
    }

    var userName: String {
        get { cleanName(defaults.string(forKey: "userName") ?? "") }
        set { defaults.set(cleanName(newValue), forKey: "userName") }
    }

    private func cleanName(_ s: String) -> String {
        var s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.count >= 2 && ((s.hasPrefix("\"") && s.hasSuffix("\""))
                || (s.hasPrefix("'") && s.hasSuffix("'"))) {
            s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return s
    }

    var token: String {
        get { defaults.string(forKey: "token") ?? "" }
        set { defaults.set(newValue, forKey: "token") }
    }

    var remember: Bool {
        get { defaults.object(forKey: "remember") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "remember") }
    }

    var autoLogin: Bool {
        get { defaults.object(forKey: "autoLogin") as? Bool ?? false }
        set { defaults.set(newValue, forKey: "autoLogin") }
    }

    var notifyEnabled: Bool {
        get { defaults.object(forKey: "notify") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "notify") }
    }

    var pollMinutes: Int {
        get {
            if !defaults.bool(forKey: "pollMigrated202") {
                defaults.set(true, forKey: "pollMigrated202")
                defaults.set(1, forKey: "pollMinutes")
                return 1
            }
            return max(1, defaults.integer(forKey: "pollMinutes") == 0 ? 1 : defaults.integer(forKey: "pollMinutes"))
        }
        set { defaults.set(newValue, forKey: "pollMinutes") }
    }

    var lastApprovalCount: Int {
        get { defaults.integer(forKey: "lastCount") }
        set { defaults.set(newValue, forKey: "lastCount") }
    }

    var lastPollTime: TimeInterval {
        get { defaults.double(forKey: "lastPoll") }
        set { defaults.set(newValue, forKey: "lastPoll") }
    }

    var notifiedIds: Set<String> {
        get {
            guard let raw = defaults.string(forKey: "notifiedIds"),
                  let arr = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String] else { return [] }
            return Set(arr)
        }
        set {
            let arr = Array(newValue).sorted()
            if let data = try? JSONSerialization.data(withJSONObject: arr, options: []) {
                defaults.set(String(data: data, encoding: .utf8) ?? "[]", forKey: "notifiedIds")
            }
        }
    }

    var history: [[String: Any]] {
        get {
            guard let raw = defaults.string(forKey: "history"),
                  let arr = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [[String: Any]] else { return [] }
            return arr
        }
        set {
            let trimmed = Array(newValue.suffix(60))
            if let data = try? JSONSerialization.data(withJSONObject: trimmed, options: []) {
                defaults.set(String(data: data, encoding: .utf8) ?? "[]", forKey: "history")
            }
        }
    }

    var hasUnreadNotify: Bool {
        get { defaults.bool(forKey: "notifyDot") }
        set { defaults.set(newValue, forKey: "notifyDot") }
    }

    /// 密码保存在系统钥匙串，比 Android 版的异或混淆更安全
    func getPwd() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: "saved_password",
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    func savePwd(_ pwd: String, remember: Bool) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: "saved_password"
        ]
        if !remember || pwd.isEmpty {
            SecItemDelete(query as CFDictionary)
            return
        }
        let data = Data(pwd.utf8)
        let add = query.merging([
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]) { _, new in new }
        if SecItemAdd(add as CFDictionary, nil) == errSecDuplicateItem {
            SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
    }

    func prepareNotifiedIdsForUser(_ user: String, server: String) {
        let owner = server + "|" + user
        let saved = defaults.string(forKey: "notifiedOwner") ?? ""
        if owner != saved {
            defaults.set(owner, forKey: "notifiedOwner")
            defaults.removeObject(forKey: "notifiedIds")
            defaults.removeObject(forKey: "history")
            defaults.removeObject(forKey: "notifyDot")
        }
    }

    func clearLogin() {
        defaults.removeObject(forKey: "token")
        savePwd("", remember: false)
    }

    func clearHistory() {
        defaults.removeObject(forKey: "history")
        defaults.removeObject(forKey: "notifyDot")
    }

    func addHistory(_ item: [String: Any]) {
        var arr = history
        arr.append(item)
        history = arr
    }
}
