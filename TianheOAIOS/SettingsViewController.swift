import UIKit
import ObjectiveC

final class SettingsViewController: UIViewController {
    private let prefs = Prefs.shared
    private var rows: [UIButton] = []
    private var notifySwitch = UISwitch()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "设置"
        view.backgroundColor = UIColor(hex: 0xF3F6FB)
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "返回", style: .plain,
                                                           target: self, action: #selector(back))
        setupUI()
        refresh()
    }

    @objc private func back() { dismiss(animated: true) }

    private func makeRow(_ title: String, value: String, action: @escaping () -> Void) -> UIButton {
        let btn = UIButton(type: .system)
        btn.backgroundColor = .white
        btn.layer.cornerRadius = 10
        btn.contentHorizontalAlignment = .fill
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 15)
        label.textColor = UIColor(hex: 0x1B2A41)
        let val = UILabel()
        val.text = value
        val.font = .systemFont(ofSize: 13)
        val.textColor = UIColor(hex: 0x71839B)
        val.textAlignment = .right
        let chev = UIImageView(image: UIImage(systemName: "chevron.right"))
        chev.tintColor = UIColor(hex: 0xB5C4D8)
        btn.addSubview(label)
        btn.addSubview(val)
        btn.addSubview(chev)
        label.translatesAutoresizingMaskIntoConstraints = false
        val.translatesAutoresizingMaskIntoConstraints = false
        chev.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            btn.heightAnchor.constraint(equalToConstant: 50),
            label.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            val.trailingAnchor.constraint(equalTo: chev.leadingAnchor, constant: -8),
            val.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            chev.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -14),
            chev.centerYAnchor.constraint(equalTo: btn.centerYAnchor)
        ])
        val.tag = 777
        let holder = TapHolder(action: action)
        objc_setAssociatedObject(btn, "oa_tap", holder, .OBJC_ASSOCIATION_RETAIN)
        btn.addTarget(holder, action: #selector(TapHolder.fire), for: .touchUpInside)
        rows.append(btn)
        return btn
    }

    private func setupUI() {
        let scroll = UIScrollView()
        view.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        scroll.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -30),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32)
        ])

        stack.addArrangedSubview(makeRow("OA 服务器", value: prefs.serverLabel) { [weak self] in
            self?.chooseServer()
        })
        stack.addArrangedSubview(makeRow("后台提醒检查频率", value: "\(prefs.pollMinutes) 分钟") { [weak self] in
            self?.chooseInterval()
        })

        let notifyRow = UIView()
        notifyRow.backgroundColor = .white
        notifyRow.layer.cornerRadius = 10
        let label = UILabel()
        label.text = "审批提醒"
        label.font = .systemFont(ofSize: 15)
        label.textColor = UIColor(hex: 0x1B2A41)
        notifySwitch.addTarget(self, action: #selector(notifyChanged), for: .valueChanged)
        notifyRow.addSubview(label)
        notifyRow.addSubview(notifySwitch)
        label.translatesAutoresizingMaskIntoConstraints = false
        notifySwitch.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            notifyRow.heightAnchor.constraint(equalToConstant: 50),
            label.leadingAnchor.constraint(equalTo: notifyRow.leadingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: notifyRow.centerYAnchor),
            notifySwitch.trailingAnchor.constraint(equalTo: notifyRow.trailingAnchor, constant: -16),
            notifySwitch.centerYAnchor.constraint(equalTo: notifyRow.centerYAnchor)
        ])
        stack.addArrangedSubview(notifyRow)
        stack.addArrangedSubview(makeRow("发送测试提醒", value: "") { [weak self] in
            NotifyService.shared.showTestNotification()
            self?.toast("已发送测试提醒，请查看通知栏")
        })
        stack.addArrangedSubview(makeRow("清除提醒历史与通知", value: "") { [weak self] in
            self?.prefs.clearHistory()
            NotifyService.shared.clearApprovalNotifications()
            self?.toast("已清除")
        })
        stack.addArrangedSubview(makeRow("退出登录", value: "") { [weak self] in
            self?.confirmLogout()
        })

        let note = UILabel()
        note.text = "当前账号：\(prefs.user)\n\n提醒策略：应用打开时每 15 秒检查一次新待办；退到后台后由 iOS 系统按「后台刷新」调度检查，间隔与实时性由系统决定。iOS 不允许后台常驻服务或开机自启，如需后台实时推送需由 OA 服务端接入 APNs。"
        note.font = .systemFont(ofSize: 12)
        note.textColor = UIColor(hex: 0x71839B)
        note.numberOfLines = 0
        stack.addArrangedSubview(note)
    }

    private func refresh() {
        if rows.count > 0 {
            setRowValue(rows[0], prefs.serverLabel)
            setRowValue(rows[1], "\(prefs.pollMinutes) 分钟")
        }
        notifySwitch.isOn = prefs.notifyEnabled
    }

    private func setRowValue(_ btn: UIButton, _ text: String) {
        for v in btn.subviews where v.tag == 777 {
            (v as? UILabel)?.text = text
        }
    }

    @objc private func notifyChanged() {
        prefs.notifyEnabled = notifySwitch.isOn
        if notifySwitch.isOn {
            NotifyService.shared.startForegroundPolling()
            NotifyService.shared.pollOnceAsync()
        } else {
            NotifyService.shared.cancelAll()
        }
    }

    private func chooseServer() {
        let sheet = UIAlertController(title: "切换 OA 服务器", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "外网", style: .default) { [weak self] _ in
            self?.prefs.server = self!.prefs.serverPublic; self?.refresh()
        })
        sheet.addAction(UIAlertAction(title: "内网", style: .default) { [weak self] _ in
            self?.prefs.server = self!.prefs.serverLan; self?.refresh()
        })
        sheet.addAction(UIAlertAction(title: "自定义服务器地址…", style: .default) { [weak self] _ in
            self?.promptCustom()
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }

    private func promptCustom() {
        let alert = UIAlertController(title: "自定义服务器", message: "请输入 OA 站点根路径", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "http://服务器:端口/th/" }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self] _ in
            guard let s = alert.textFields?.first?.text, !s.isEmpty else { return }
            self?.prefs.server = s
            self?.refresh()
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(alert, animated: true)
    }

    private func chooseInterval() {
        let sheet = UIAlertController(title: "后台提醒检查频率（前台固定 15 秒）", message: nil, preferredStyle: .actionSheet)
        for m in [1, 2, 3, 5, 10] {
            sheet.addAction(UIAlertAction(title: "每 \(m) 分钟", style: .default) { [weak self] _ in
                self?.prefs.pollMinutes = m
                NotifyService.shared.scheduleBackgroundRefresh()
                self?.refresh()
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }

    private func confirmLogout() {
        let alert = UIAlertController(title: "退出登录", message: "退出后需要重新输入 OA 账号密码，是否继续？", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "退出", style: .destructive) { [weak self] _ in
            NotifyService.shared.cancelAll()
            self?.prefs.clearLogin()
            let login = LoginViewController()
            login.modalPresentationStyle = .fullScreen
            if let window = self?.view.window {
                UIView.transition(with: window, duration: 0.25, options: .transitionCrossDissolve) {
                    window.rootViewController = login
                }
            }
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(alert, animated: true)
    }

    private func toast(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { alert.dismiss(animated: true) }
    }
}
