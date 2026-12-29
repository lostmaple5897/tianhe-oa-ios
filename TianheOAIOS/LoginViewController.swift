import UIKit

final class LoginViewController: UIViewController, UITextFieldDelegate {
    private let prefs = Prefs.shared
    private let userField = UITextField()
    private let pwdField = UITextField()
    private let serverLabel = UILabel()
    private let errorLabel = UILabel()
    private let rememberSwitch = UISwitch()
    private let autoSwitch = UISwitch()
    private let eyeButton = UIButton(type: .custom)
    private let loginButton = UIButton(type: .system)
    private var pwdVisible = false
    private var busy = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(hex: 0xF3F6FB)
        setupUI()
        userField.text = prefs.user
        pwdField.text = prefs.getPwd()
        rememberSwitch.isOn = prefs.remember
        autoSwitch.isOn = prefs.autoLogin
        refreshServerLabel()
        if prefs.autoLogin && !prefs.user.isEmpty && !prefs.getPwd().isEmpty {
            doLogin()
        }
    }

    private func setupUI() {
        let header = UIView()
        header.backgroundColor = UIColor(hex: 0x0B2E6F)
        view.addSubview(header)
        header.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 210)
        ])

        let logoPath = Bundle.main.path(forResource: "login_logo", ofType: "png")
        let logo = UIImageView(image: logoPath.flatMap { UIImage(contentsOfFile: $0) })
        logo.contentMode = .scaleAspectFit
        header.addSubview(logo)
        logo.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: header.centerXAnchor),
            logo.topAnchor.constraint(equalTo: header.safeAreaLayoutGuide.topAnchor, constant: 32),
            logo.heightAnchor.constraint(equalToConstant: 72),
            logo.widthAnchor.constraint(lessThanOrEqualTo: header.widthAnchor, multiplier: 0.6)
        ])

        let title = UILabel()
        title.text = "天河OA审批"
        title.textColor = .white
        title.font = .systemFont(ofSize: 23, weight: .bold)
        title.textAlignment = .center
        header.addSubview(title)
        title.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: logo.bottomAnchor, constant: 12),
            title.centerXAnchor.constraint(equalTo: header.centerXAnchor)
        ])

        let sub = UILabel()
        sub.text = "移动协同 · 高效审批"
        sub.textColor = UIColor.white.withAlphaComponent(0.78)
        sub.font = .systemFont(ofSize: 12)
        sub.textAlignment = .center
        header.addSubview(sub)
        sub.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            sub.centerXAnchor.constraint(equalTo: header.centerXAnchor)
        ])

        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        view.addSubview(card)
        card.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: header.bottomAnchor, constant: -28),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])

        let serverRow = UIButton(type: .system)
        serverRow.setTitle("OA 服务器", for: .normal)
        serverRow.titleLabel?.font = .systemFont(ofSize: 14)
        serverRow.contentHorizontalAlignment = .left
        serverRow.addTarget(self, action: #selector(chooseServer), for: .touchUpInside)
        serverLabel.text = prefs.serverLabel
        serverLabel.font = .systemFont(ofSize: 14, weight: .medium)
        serverLabel.textColor = UIColor(hex: 0x165DFF)
        serverLabel.textAlignment = .right
        card.addSubview(serverRow)
        card.addSubview(serverLabel)
        serverRow.translatesAutoresizingMaskIntoConstraints = false
        serverLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            serverRow.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            serverRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            serverRow.widthAnchor.constraint(equalToConstant: 90),
            serverRow.heightAnchor.constraint(equalToConstant: 36),
            serverLabel.centerYAnchor.constraint(equalTo: serverRow.centerYAnchor),
            serverLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])

        let sep1 = makeSeparator()
        card.addSubview(sep1)
        NSLayoutConstraint.activate([
            sep1.topAnchor.constraint(equalTo: serverRow.bottomAnchor, constant: 4),
            sep1.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            sep1.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])

        styleField(userField, placeholder: "请输入 OA 账号", isSecure: false)
        userField.returnKeyType = .next
        userField.delegate = self
        card.addSubview(userField)
        NSLayoutConstraint.activate([
            userField.topAnchor.constraint(equalTo: sep1.bottomAnchor, constant: 8),
            userField.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            userField.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            userField.heightAnchor.constraint(equalToConstant: 44)
        ])

        let sep2 = makeSeparator()
        card.addSubview(sep2)
        NSLayoutConstraint.activate([
            sep2.topAnchor.constraint(equalTo: userField.bottomAnchor),
            sep2.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            sep2.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])

        styleField(pwdField, placeholder: "请输入登录密码", isSecure: true)
        pwdField.returnKeyType = .done
        pwdField.delegate = self
        card.addSubview(pwdField)
        eyeButton.setImage(UIImage(systemName: "eye"), for: .normal)
        eyeButton.tintColor = UIColor(hex: 0x71839B)
        eyeButton.frame = CGRect(x: 0, y: 0, width: 40, height: 40)
        eyeButton.addTarget(self, action: #selector(togglePwd), for: .touchUpInside)
        pwdField.rightView = eyeButton
        pwdField.rightViewMode = .always
        NSLayoutConstraint.activate([
            pwdField.topAnchor.constraint(equalTo: sep2.bottomAnchor, constant: 0),
            pwdField.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            pwdField.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            pwdField.heightAnchor.constraint(equalToConstant: 44)
        ])

        let sep3 = makeSeparator()
        card.addSubview(sep3)
        NSLayoutConstraint.activate([
            sep3.topAnchor.constraint(equalTo: pwdField.bottomAnchor),
            sep3.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            sep3.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])

        let remember = makeCheckRow("记住密码", sw: rememberSwitch)
        let auto = makeCheckRow("自动登录", sw: autoSwitch)
        autoSwitch.addTarget(self, action: #selector(autoChanged), for: .valueChanged)
        card.addSubview(remember)
        card.addSubview(auto)
        NSLayoutConstraint.activate([
            remember.topAnchor.constraint(equalTo: sep3.bottomAnchor, constant: 8),
            remember.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            auto.topAnchor.constraint(equalTo: sep3.bottomAnchor, constant: 8),
            auto.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            auto.heightAnchor.constraint(equalToConstant: 36),
            card.bottomAnchor.constraint(equalTo: remember.bottomAnchor, constant: 14)
        ])

        errorLabel.textColor = UIColor(hex: 0xF04438)
        errorLabel.font = .systemFont(ofSize: 13)
        errorLabel.numberOfLines = 0
        errorLabel.isHidden = true
        view.addSubview(errorLabel)
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            errorLabel.topAnchor.constraint(equalTo: card.bottomAnchor, constant: 12),
            errorLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 4),
            errorLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -4)
        ])

        loginButton.setTitle("登  录", for: .normal)
        loginButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        loginButton.setTitleColor(.white, for: .normal)
        loginButton.backgroundColor = UIColor(hex: 0x165DFF)
        loginButton.layer.cornerRadius = 10
        loginButton.addTarget(self, action: #selector(doLogin), for: .touchUpInside)
        view.addSubview(loginButton)
        loginButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            loginButton.topAnchor.constraint(equalTo: errorLabel.bottomAnchor, constant: 16),
            loginButton.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            loginButton.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            loginButton.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    private func makeSeparator() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor(hex: 0xE7EDF5)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    private func styleField(_ tf: UITextField, placeholder: String, isSecure: Bool) {
        tf.placeholder = placeholder
        tf.isSecureTextEntry = isSecure
        tf.font = .systemFont(ofSize: 15)
        tf.textColor = UIColor(hex: 0x1B2A41)
        tf.backgroundColor = .clear
        tf.autocapitalizationType = .none
        tf.autocorrectionType = .no
        tf.spellCheckingType = .no
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.addTarget(self, action: #selector(clearError), for: .editingChanged)
    }

    private func makeCheckRow(_ title: String, sw: UISwitch) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 13)
        label.textColor = UIColor(hex: 0x465873)
        sw.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        row.addSubview(label)
        row.addSubview(sw)
        label.translatesAutoresizingMaskIntoConstraints = false
        sw.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            sw.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            sw.trailingAnchor.constraint(equalTo: row.trailingAnchor)
        ])
        return row
    }

    private func refreshServerLabel() {
        serverLabel.text = prefs.serverLabel
    }

    @objc private func clearError() { errorLabel.isHidden = true }

    @objc private func autoChanged() {
        if autoSwitch.isOn { rememberSwitch.isOn = true }
    }

    @objc private func togglePwd() {
        pwdVisible.toggle()
        pwdField.isSecureTextEntry = !pwdVisible
        eyeButton.setImage(UIImage(systemName: pwdVisible ? "eye.slash" : "eye"), for: .normal)
    }

    @objc private func chooseServer() {
        let sheet = UIAlertController(title: "选择 OA 服务器", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "外网", style: .default) { [weak self] _ in
            self?.prefs.server = self!.prefs.serverPublic
            self?.refreshServerLabel()
        })
        sheet.addAction(UIAlertAction(title: "内网", style: .default) { [weak self] _ in
            self?.prefs.server = self!.prefs.serverLan
            self?.refreshServerLabel()
        })
        sheet.addAction(UIAlertAction(title: "自定义服务器地址…", style: .default) { [weak self] _ in
            self?.promptCustomServer()
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }

    private func promptCustomServer() {
        let alert = UIAlertController(title: "自定义服务器", message: "请输入 OA 站点根路径", preferredStyle: .alert)
        alert.addTextField { tf in tf.placeholder = "http://服务器:端口/th/" }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self] _ in
            guard let s = alert.textFields?.first?.text, !s.isEmpty else { return }
            self?.prefs.server = s
            self?.refreshServerLabel()
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(alert, animated: true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == userField { pwdField.becomeFirstResponder() }
        else { view.endEditing(true); doLogin() }
        return true
    }

    @objc private func doLogin() {
        if busy { return }
        let user = userField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pwd = pwdField.text ?? ""
        if user.isEmpty { showError("请输入 OA 账号"); return }
        if pwd.isEmpty { showError("请输入登录密码"); return }
        busy = true
        setBusy(true)
        errorLabel.isHidden = true
        let server = prefs.server
        let remember = rememberSwitch.isOn || autoSwitch.isOn
        let auto = autoSwitch.isOn
        let oldUser = prefs.user

        Task {
            do {
                let json = try await OaApi.login(server: server, user: user, pwd: pwd)
                let token = OAUtils.str(json, "access_token")
                await MainActor.run {
                    if user != oldUser { prefs.userName = "" }
                    prefs.token = token
                    prefs.user = user
                    prefs.remember = rememberSwitch.isOn
                    prefs.autoLogin = autoSwitch.isOn
                    prefs.savePwd(pwd, remember: remember)
                    prefs.prepareNotifiedIdsForUser(user, server: server)
                    NotifyService.shared.scheduleBackgroundRefresh()
                    NotifyService.shared.startForegroundPolling()
                    let main = MainViewController()
                    if let window = self.view.window {
                        UIView.transition(with: window, duration: 0.25, options: .transitionCrossDissolve) {
                            window.rootViewController = main
                        }
                    } else {
                        main.modalPresentationStyle = .fullScreen
                        self.present(main, animated: true)
                    }
                    self.busy = false
                    self.setBusy(false)
                    Task {
                        if let name = try? await OaApi.getUserName(server: server, token: token, account: user),
                           !name.isEmpty {
                            await MainActor.run { self.prefs.userName = name }
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    self.busy = false
                    self.setBusy(false)
                    let msg: String
                    if let e = error as? OaApiError, case .api(let m) = e { msg = m }
                    else { msg = "无法连接服务器，请检查网络或服务器地址" }
                    self.showError(msg)
                }
            }
        }
    }

    private func setBusy(_ v: Bool) {
        loginButton.isEnabled = !v
        loginButton.setTitle(v ? "正在登录…" : "登  录", for: .normal)
    }

    private func showError(_ msg: String) {
        errorLabel.text = msg
        errorLabel.isHidden = false
    }
}
