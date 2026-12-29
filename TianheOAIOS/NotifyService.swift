import Foundation
import UIKit
import UserNotifications
import BackgroundTasks

final class NotifyService {
    static let shared = NotifyService()
    static let countChanged = Notification.Name("OAApprovalCountChanged")
    static let authExpired = Notification.Name("OAAuthExpired")
    static let openApprovalURL = Notification.Name("OAOpenApprovalURL")
    static let bgTaskID = "com.sdsthxf.oa.approval.refresh"

    private let fgInterval: TimeInterval = 15
    private let minPollGap: TimeInterval = 5
    private var fgTimer: Timer?
    private var lastPollAt: Date = .distantPast
    private var polling = false

    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        UNUserNotificationCenter.current().delegate = UIApplication.shared.delegate as? UNUserNotificationCenterDelegate
    }

    func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.bgTaskID, using: nil) { task in
            self.handleBackgroundRefresh(task as! BGAppRefreshTask)
        }
    }

    func scheduleBackgroundRefresh() {
        guard Prefs.shared.notifyEnabled, !Prefs.shared.token.isEmpty else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.bgTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(Prefs.shared.pollMinutes * 60))
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // 模拟器或后台刷新未授权时会失败，属正常现象
        }
    }

    private func handleBackgroundRefresh(_ task: BGAppRefreshTask) {
        scheduleBackgroundRefresh()
        task.expirationHandler = { task.setTaskCompleted(success: false) }
        Task {
            await pollOnce(ignoreGap: true)
            task.setTaskCompleted(success: true)
        }
    }

    func startForegroundPolling() {
        guard fgTimer == nil else { return }
        stopForegroundPolling()
        fgTimer = Timer.scheduledTimer(withTimeInterval: fgInterval, repeats: true) { [weak self] _ in
            Task { await self?.pollOnce() }
        }
        fgTimer?.tolerance = 1
        RunLoop.main.add(fgTimer!, forMode: .common)
        scheduleBackgroundRefresh()
    }

    func stopForegroundPolling() {
        fgTimer?.invalidate()
        fgTimer = nil
    }

    func pollOnceAsync() {
        Task { await pollOnce(ignoreGap: true) }
    }

    func pollOnce(ignoreGap: Bool = false) async {
        guard Prefs.shared.notifyEnabled else { return }
        let now = Date()
        if !ignoreGap && now.timeIntervalSince(lastPollAt) < minPollGap { return }
        guard !polling else { return }
        polling = true
        lastPollAt = now
        let prefs = Prefs.shared
        let token = prefs.token
        let server = prefs.server
        defer { polling = false }
        guard !token.isEmpty else { return }

        do {
            let list = try await OaApi.getWaitList(server: server, token: token)
            let count = list.count
            prefs.lastApprovalCount = count
            prefs.lastPollTime = Date().timeIntervalSince1970
            DispatchQueue.main.async {
                UIApplication.shared.applicationIconBadgeNumber = count
                NotificationCenter.default.post(name: Self.countChanged, object: nil, userInfo: ["count": count])
            }
            var known = prefs.notifiedIds
            var current: Set<String> = []
            var sent = 0
            for item in list {
                let id = OAUtils.str(item, "appID") + "_" + OAUtils.str(item, "appBeginTime")
                let finalId = id.count >= 3 ? id : OAUtils.str(item, "appTitle")
                if finalId.count >= 3 { current.insert(finalId) }
                if known.contains(finalId) || sent >= 20 { continue }
                let title = OAUtils.str(item, "appTitle")
                if title.isEmpty { continue }
                let from = OAUtils.str(item, "appUserName")
                let time = OAUtils.str(item, "appBeginTime")
                let detailUrl = OaApi.buildApprovalUrl(server: server, item: item)
                showApprovalNotification(id: finalId, title: title, from: from, time: time, url: detailUrl)
                prefs.addHistory([
                    "id": finalId, "title": title, "from": from,
                    "time": time, "url": detailUrl
                ])
                prefs.hasUnreadNotify = true
                sent += 1
            }
            if count > 0 && (sent > 0 || known.isEmpty) {
                var merged = current
                for id in known {
                    if merged.count >= 200 { break }
                    merged.insert(id)
                }
                prefs.notifiedIds = merged
            }
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: Self.countChanged, object: nil, userInfo: ["count": count])
            }
        } catch OaApiError.authExpired {
            stopForegroundPolling()
            prefs.clearLogin()
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: Self.authExpired, object: nil)
            }
        } catch {
            // 网络异常时静默跳过，等待下一轮
        }
    }

    private func showApprovalNotification(id: String, title: String, from: String,
                                          time: String, url: String) {
        let content = UNMutableNotificationContent()
        content.title = "审批提醒 · " + title
        content.body = from.isEmpty ? "您有新的待办审批" : from + " 提交了新的审批"
        content.sound = .default
        content.userInfo = ["url": url]
        let identifier = "oa_\(abs(id.hashValue))"
        let req = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func showTestNotification() {
        let content = UNMutableNotificationContent()
        content.title = "审批提醒 · 测试消息"
        content.body = "通知通道正常，新待办审批会在此提醒"
        content.sound = .default
        let req = UNNotificationRequest(identifier: "oa_test_notify", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func clearApprovalNotifications() {
        UNUserNotificationCenter.current().getDeliveredNotifications { list in
            let ids = list.map { $0.request.identifier }.filter { $0.hasPrefix("oa_") }
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    func cancelAll() {
        stopForegroundPolling()
        clearApprovalNotifications()
        UIApplication.shared.applicationIconBadgeNumber = 0
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.bgTaskID)
    }
}
