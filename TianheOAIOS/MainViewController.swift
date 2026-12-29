import UIKit
import WebKit
import ObjectiveC

final class MainViewController: UIViewController, WebBridgeHost {
    private enum Tab: Int { case approval = 0, start, query, me }
    private let prefs = Prefs.shared
    private let bridge = WebBridge()

    private var webView: WKWebView!
    private var progressView = UIProgressView(progressViewStyle: .default)
    private var errorView: UIView!
    private var meView: UIView!
    private var notifyDot = UIView()
    private var badgeLabel = UILabel()
    private var tabButtons: [UIButton] = []
    private var tabLabels: [UILabel] = []
    private var meNameLabel = UILabel()
    private var meServerLabel = UILabel()
    private var currentTab: Tab = .approval
    private var readonlyDetail = false
    private var loginRedirectRetries = 0
    private var lastTabClick: Date = .distantPast
    private var lastBackTap: Date = .distantPast
    private var userNameFetched = false
    private var pendingUpload: PendingUpload?
    private var pickerCoordinator: DocumentPickerCoordinator?
    private var webViewURLObserver: NSKeyValueObservation?

    private var jsFormCleaner = ""
    private var jsReadonlyGuard = ""
    private var jsUiSkin = ""
    private var jsUiDetailSkin = ""
    private var jsDefaultTitleCleaner = ""

    private let perfCSS = """
    (function(){if(document.getElementById('th_perf_css'))return;
    var s=document.createElement('style');s.id='th_perf_css';
    s.textContent='*{animation:none!important;transition:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;box-shadow:none!important;text-shadow:none!important}html,body{-webkit-overflow-scrolling:touch}';
    (document.head||document.documentElement).appendChild(s);})();
    """

    private var queryPageURL: URL {
        Bundle.main.url(forResource: "flow_query", withExtension: "html")
            ?? Bundle.main.url(forResource: "flow_query", withExtension: "html", subdirectory: "Resources")!
    }

    private var resourcesDirURL: URL {
        queryPageURL.deletingLastPathComponent()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(hex: 0xF3F6FB)
        loadAssets()
        setupTopBar()
        setupWebView()
        setupErrorView()
        setupMeView()
        setupTabBar()
        switchTab(.approval)
        updateBadge(prefs.lastApprovalCount)
        refreshNotifyDot()
        registerNotifications()
        NotifyService.shared.startForegroundPolling()
        NotifyService.shared.pollOnceAsync()
        verifyTokenAndStart()
    }

    deinit {
        webViewURLObserver?.invalidate()
        bridge.userContentController.removeScriptMessageHandler(forName: "OAQuery")
        NotificationCenter.default.removeObserver(self)
    }

    private func loadAssets() {
        func read(_ name: String) -> String {
            let url = Bundle.main.url(forResource: name, withExtension: "js")
                ?? Bundle.main.url(forResource: name, withExtension: "js", subdirectory: "Resources")
            guard let url = url, let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
            return text
        }
        jsFormCleaner = read("form_cleaner")
        jsReadonlyGuard = read("readonly_guard")
        jsUiSkin = read("ui_skin")
        jsUiDetailSkin = read("ui_detail_skin")
        jsDefaultTitleCleaner = read("default_title_cleaner")
    }

    private func setupTopBar() {
        let bar = UIView()
        bar.backgroundColor = UIColor(hex: 0x0B2E6F)
        view.addSubview(bar)
        bar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 92)
        ])

        let title = UILabel()
        title.text = "天河OA审批"
        title.textColor = .white
        title.font = .systemFont(ofSize: 17, weight: .semibold)
        title.textAlignment = .center
        bar.addSubview(title)
        title.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: bar.safeAreaLayoutGuide.topAnchor, constant: 10),
            title.centerXAnchor.constraint(equalTo: bar.centerXAnchor)
        ])

        let bell = UIButton(type: .system)
        bell.setImage(UIImage(systemName: "bell"), for: .normal)
        bell.tintColor = .white
        bell.addTarget(self, action: #selector(openNotifications), for: .touchUpInside)
        notifyDot.backgroundColor = UIColor(hex: 0xF04438)
        notifyDot.layer.cornerRadius = 4
        notifyDot.isHidden = true
        bell.addSubview(notifyDot)
        notifyDot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            notifyDot.topAnchor.constraint(equalTo: bell.topAnchor, constant: 4),
            notifyDot.trailingAnchor.constraint(equalTo: bell.trailingAnchor, constant: 4),
            notifyDot.widthAnchor.constraint(equalToConstant: 8),
            notifyDot.heightAnchor.constraint(equalToConstant: 8)
        ])

        let refresh = UIButton(type: .system)
        refresh.setImage(UIImage(systemName: "arrow.clockwise"), for: .normal)
        refresh.tintColor = .white
        refresh.addTarget(self, action: #selector(reloadCurrent), for: .touchUpInside)

        let more = UIButton(type: .system)
        more.setImage(UIImage(systemName: "ellipsis.circle"), for: .normal)
        more.tintColor = .white
        more.addTarget(self, action: #selector(openSettings), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [bell, refresh, more])
        stack.axis = .horizontal
        stack.spacing = 14
        bar.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -14),
            stack.centerYAnchor.constraint(equalTo: title.centerYAnchor)
        ])
    }

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptEnabled = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.applicationNameForUserAgent = "THXF_OA_iOS/1.0"
        config.userContentController.add(bridge, name: "OAQuery")
        config.userContentController.addUserScript(
            WKUserScript(source: WebBridge.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true),
            in: .pageWorld
        )
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(webView)
        webView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor, constant: 92),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -64)
        ])
        webViewURLObserver = webView.observe(\.estimatedProgress, options: .new) { [weak self] _, change in
            guard let p = change.newValue else { return }
            self?.progressView.progress = Float(p)
            self?.progressView.isHidden = p >= 0.999
        }
        progressView.progressTintColor = UIColor(hex: 0x165DFF)
        progressView.trackTintColor = .clear
        view.addSubview(progressView)
        progressView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: webView.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: webView.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: webView.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])
    }

    private func setupErrorView() {
        errorView = UIView()
        errorView.backgroundColor = UIColor(hex: 0xF3F6FB)
        errorView.isHidden = true
        view.addSubview(errorView)
        errorView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            errorView.topAnchor.constraint(equalTo: webView.topAnchor),
            errorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            errorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            errorView.bottomAnchor.constraint(equalTo: webView.bottomAnchor)
        ])
        let label = UILabel()
        label.text = "页面加载失败，请检查网络或服务器地址"
        label.font = .systemFont(ofSize: 14)
        label.textColor = UIColor(hex: 0x71839B)
        label.textAlignment = .center
        let btn = UIButton(type: .system)
        btn.setTitle("重新加载", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        btn.addTarget(self, action: #selector(reloadCurrent), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [label, btn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        errorView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: errorView.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: errorView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: errorView.trailingAnchor, constant: -24)
        ])
    }

    private func setupMeView() {
        meView = UIView()
        meView.backgroundColor = UIColor(hex: 0xF3F6FB)
        meView.isHidden = true
        view.addSubview(meView)
        meView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            meView.topAnchor.constraint(equalTo: webView.topAnchor),
            meView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            meView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            meView.bottomAnchor.constraint(equalTo: webView.bottomAnchor)
        ])
        let scroll = UIScrollView()
        meView.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: meView.topAnchor, constant: 16),
            scroll.leadingAnchor.constraint(equalTo: meView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: meView.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: meView.bottomAnchor)
        ])
        let box = UIView()
        box.backgroundColor = .white
        box.layer.cornerRadius = 12
        scroll.addSubview(box)
        box.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: scroll.topAnchor),
            box.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            box.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            box.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32)
        ])
        meNameLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        meNameLabel.textColor = UIColor(hex: 0x1B2A41)
        meServerLabel.font = .systemFont(ofSize: 12)
        meServerLabel.textColor = UIColor(hex: 0x71839B)
        let info = UIStackView(arrangedSubviews: [meNameLabel, meServerLabel])
        info.axis = .vertical
        info.spacing = 4
        box.addSubview(info)
        info.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            info.topAnchor.constraint(equalTo: box.topAnchor, constant: 18),
            info.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            info.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16)
        ])
        let rows = UIStackView()
        rows.axis = .vertical
        rows.spacing = 0
        rows.addArrangedSubview(meRow("提醒历史", icon: "bell") { [weak self] in self?.openNotifications() })
        rows.addArrangedSubview(meRow("设置", icon: "gearshape") { [weak self] in self?.openSettings() })
        rows.addArrangedSubview(meRow("清除缓存", icon: "trash") { [weak self] in self?.clearWebCache() })
        rows.addArrangedSubview(meRow("退出登录", icon: "rectangle.portrait.and.arrow.right", danger: true) { [weak self] in self?.logoutNow() })
        scroll.addSubview(rows)
        rows.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: box.bottomAnchor, constant: 14),
            rows.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            rows.bottomAnchor.constraint(lessThanOrEqualTo: scroll.bottomAnchor, constant: -24)
        ])
    }

    private func meRow(_ title: String, icon: String, danger: Bool = false, action: @escaping () -> Void) -> UIView {
        let cell = UIButton(type: .system)
        cell.backgroundColor = .white
        cell.layer.cornerRadius = 10
        let img = UIImageView(image: UIImage(systemName: icon))
        img.tintColor = danger ? UIColor(hex: 0xF04438) : UIColor(hex: 0x165DFF)
        img.contentMode = .scaleAspectFit
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 15)
        label.textColor = danger ? UIColor(hex: 0xF04438) : UIColor(hex: 0x1B2A41)
        let chev = UIImageView(image: UIImage(systemName: "chevron.right"))
        chev.tintColor = UIColor(hex: 0xB5C4D8)
        cell.addSubview(img)
        cell.addSubview(label)
        cell.addSubview(chev)
        img.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        chev.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            cell.heightAnchor.constraint(equalToConstant: 50),
            img.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 16),
            img.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            img.widthAnchor.constraint(equalToConstant: 20),
            label.leadingAnchor.constraint(equalTo: img.trailingAnchor, constant: 12),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            chev.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -14),
            chev.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        cell.tag = 900 + Int.random(in: 0...999999)
        let holder = TapHolder(action: action)
        objc_setAssociatedObject(cell, "oa_tap", holder, .OBJC_ASSOCIATION_RETAIN)
        cell.addTarget(holder, action: #selector(TapHolder.fire), for: .touchUpInside)
        return cell
    }

    private func setupTabBar() {
        let bar = UIView()
        bar.backgroundColor = .white
        view.addSubview(bar)
        bar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 64)
        ])
        let top = UIView()
        top.backgroundColor = UIColor(hex: 0xE7EDF5)
        bar.addSubview(top)
        top.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: bar.topAnchor),
            top.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            top.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            top.heightAnchor.constraint(equalToConstant: 0.5)
        ])
        let items: [(String, String)] = [
            ("checkmark.circle", "待办"), ("plus.circle", "发起"),
            ("doc.text.magnifyingglass", "查询"), ("person.circle", "我的")
        ]
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        bar.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: bar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bar.safeAreaLayoutGuide.bottomAnchor)
        ])
        for (idx, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.setImage(UIImage(systemName: item.0), for: .normal)
            btn.addTarget(self, action: #selector(tabTapped(_:)), for: .touchUpInside)
            let label = UILabel()
            label.text = item.1
            label.font = .systemFont(ofSize: 11)
            label.textAlignment = .center
            let cell = UIStackView(arrangedSubviews: [btn, label])
            cell.axis = .vertical
            cell.alignment = .center
            cell.spacing = 2
            stack.addArrangedSubview(cell)
            tabButtons.append(btn)
            tabLabels.append(label)
            if idx == 0 {
                badgeLabel.font = .systemFont(ofSize: 10, weight: .semibold)
                badgeLabel.textColor = .white
                badgeLabel.backgroundColor = UIColor(hex: 0xF04438)
                badgeLabel.layer.cornerRadius = 8
                badgeLabel.clipsToBounds = true
                badgeLabel.textAlignment = .center
                badgeLabel.isHidden = true
                btn.addSubview(badgeLabel)
                badgeLabel.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    badgeLabel.topAnchor.constraint(equalTo: btn.topAnchor, constant: -2),
                    badgeLabel.leadingAnchor.constraint(equalTo: btn.centerXAnchor, constant: 4),
                    badgeLabel.heightAnchor.constraint(equalToConstant: 16),
                    badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 16)
                ])
            }
        }
    }

    private func registerNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(onCountChanged(_:)),
                                               name: NotifyService.countChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onAuthExpired),
                                               name: NotifyService.authExpired, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onOpenURL(_:)),
                                               name: NotifyService.openApprovalURL, object: nil)
    }

    @objc private func onCountChanged(_ note: Notification) {
        let count = (note.userInfo?["count"] as? Int) ?? prefs.lastApprovalCount
        updateBadge(count)
    }

    @objc private func onAuthExpired() { goLogin() }

    @objc private func onOpenURL(_ note: Notification) {
        guard let url = note.userInfo?["url"] as? String, !url.isEmpty else { return }
        readonlyDetail = false
        meView.isHidden = true
        webView.isHidden = false
        loadWithToken(url)
    }

    private func updateBadge(_ count: Int) {
        badgeLabel.isHidden = count <= 0
        badgeLabel.text = count > 99 ? "99+" : (count > 0 ? String(count) : "")
    }

    private func refreshNotifyDot() {
        notifyDot.isHidden = !prefs.hasUnreadNotify
    }

    // MARK: - Tabs & loading

    private func tabURL(_ tab: Tab) -> String {
        let base = OaApi.base(prefs.server) + "OAPlus/view/"
        switch tab {
        case .approval: return base + "workFlow/myWaitApproval.html?title=待我审批"
        case .start: return base + "workFlow/index.html?title=发起流程"
        case .query: return "file://\(queryPageURL.path)"
        case .me: return ""
        }
    }

    @objc private func tabTapped(_ sender: UIButton) {
        let now = Date()
        if now.timeIntervalSince(lastTabClick) < 0.35 { return }
        lastTabClick = now
        guard let tab = Tab(rawValue: sender.tag) else { return }
        switchTab(tab)
    }

    private func selectTabVisual(_ tab: Tab) {
        for (i, btn) in tabButtons.enumerated() {
            let on = i == tab.rawValue
            btn.tintColor = on ? UIColor(hex: 0x165DFF) : UIColor(hex: 0x71839B)
            tabLabels[i].textColor = on ? UIColor(hex: 0x165DFF) : UIColor(hex: 0x71839B)
            tabLabels[i].font = .systemFont(ofSize: 11, weight: on ? .semibold : .regular)
        }
    }

    private func switchTab(_ tab: Tab) {
        currentTab = tab
        readonlyDetail = false
        errorView.isHidden = true
        selectTabVisual(tab)
        if tab == .me {
            meView.isHidden = false
            webView.isHidden = true
            refreshMe()
            return
        }
        meView.isHidden = true
        webView.isHidden = false
        loadWithToken(tabURL(tab))
        if tab == .approval { NotifyService.shared.pollOnceAsync() }
    }

    private func refreshMe() {
        let name = prefs.userName
        let user = prefs.user
        meNameLabel.text = !name.isEmpty ? name : (user.isEmpty ? "当前用户" : user)
        meServerLabel.text = "当前服务器：" + prefs.serverLabel
        if name.isEmpty && !user.isEmpty && !userNameFetched {
            userNameFetched = true
            let server = prefs.server
            let token = prefs.token
            Task {
                if let real = try? await OaApi.getUserName(server: server, token: token, account: user),
                   !real.isEmpty {
                    await MainActor.run {
                        prefs.userName = real
                        if currentTab == .me { refreshMe() }
                    }
                }
            }
        }
    }

    func injectToken(_ token: String) {
        let server = OaApi.base(prefs.server)
        let account = prefs.user
        let js = """
        (function(){try{
        localStorage.setItem('ar', JSON.stringify({access_token:\(OAUtils.jsonQuote(token))}));
        localStorage.setItem('access_token', \(OAUtils.jsonQuote(token)));
        localStorage.setItem('baseurl', \(OAUtils.jsonQuote(server)));
        localStorage.setItem('appServer', 'c6');
        localStorage.setItem('platfrom', 'c6');
        localStorage.setItem('browser', '1');
        localStorage.setItem('appType', '');
        window.__oaLoginAccount = \(OAUtils.jsonQuote(account));
        }catch(e){}})();
        """
        eval(js)
    }

    private func eval(_ js: String) {
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func loadWithToken(_ target: String) {
        webView.stopLoading()
        if target.isEmpty || target.hasPrefix("file://") {
            injectToken(prefs.token)
            webView.loadFileURL(queryPageURL, allowingReadAccessTo: resourcesDirURL)
            return
        }
        injectToken(prefs.token)
        if let u = URL(string: target) {
            webView.load(URLRequest(url: u))
        }
    }

    private func retryLoginRedirect() {
        if loginRedirectRetries < 2 {
            loginRedirectRetries += 1
            injectToken(prefs.token)
            loadWithToken(tabURL(currentTab))
        } else {
            loginRedirectRetries = 0
            goLogin()
        }
    }

    private func shouldApplyUiSkin(_ url: String) -> Bool {
        if readonlyDetail { return false }
        var path = url.lowercased()
        if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
        return path.hasSuffix("/workflow/mywaitapproval.html")
            || path.hasSuffix("/workflow/mydoneapproval.html")
            || path.hasSuffix("/workflow/index.html")
    }

    private func shouldApplyDetailSkin(_ url: String) -> Bool {
        !readonlyDetail && (url.lowercased().hasPrefix("http://") || url.lowercased().hasPrefix("https://"))
    }

    private func onPageFinished(_ url: String) {
        let u = url.lowercased()
        if u.contains("signin.html") || u.contains("oapluslogin.html") {
            retryLoginRedirect()
            return
        }
        loginRedirectRetries = 0
        if url.hasPrefix("file://") { return }

        eval(perfCSS)
        if shouldApplyUiSkin(url) {
            eval(jsUiSkin)
        } else if shouldApplyDetailSkin(url) {
            eval(jsUiDetailSkin)
        }
        eval("(function(){try{var n=localStorage.getItem('appUNM')"
            + "||sessionStorage.getItem('appUNM')||localStorage.getItem('loginUserName')||'';"
            + "if(n&&window.OAQuery){window.OAQuery.saveUserName(n);}}catch(e){}})();")
        if !jsDefaultTitleCleaner.isEmpty { eval(jsDefaultTitleCleaner) }
        if readonlyDetail {
            if !jsReadonlyGuard.isEmpty { eval(jsReadonlyGuard) }
        } else if u.contains("form") || u.contains("workflow") {
            if !jsFormCleaner.isEmpty { eval(jsFormCleaner) }
        }
    }

    private func handleNavigationURL(_ url: String) -> Bool {
        if url.hasPrefix("tel:") || url.hasPrefix("sms:") || url.hasPrefix("mailto:"),
           let u = URL(string: url) {
            UIApplication.shared.open(u, options: [:], completionHandler: nil)
            return true
        }
        if url.hasPrefix("jhoabrowser://") {
            return handleOaScheme(url)
        }
        let low = url.lowercased()
        if low.contains("signin.html") || low.contains("oapluslogin.html") {
            retryLoginRedirect()
            return true
        }
        return false
    }

    @objc func openNotifications() {
        prefs.hasUnreadNotify = false
        refreshNotifyDot()
        let vc = NotificationsViewController { [weak self] url in
            self?.onOpenURL(Notification(name: NotifyService.openApprovalURL,
                                         userInfo: ["url": url]))
        }
        present(UINavigationController(rootViewController: vc), animated: true)
    }

    @objc func openSettings() {
        present(UINavigationController(rootViewController: SettingsViewController()), animated: true)
    }

    @objc func reloadCurrent() {
        errorView.isHidden = true
        readonlyDetail = false
        if currentTab == .me { refreshMe(); return }
        if currentTab == .query {
            loadWithToken(tabURL(.query))
        } else {
            loadWithToken(tabURL(currentTab))
        }
    }

    private func clearWebCache() {
        let types: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache,
                                  WKWebsiteDataTypeLocalStorage, WKWebsiteDataTypeCookies,
                                  WKWebsiteDataTypeSessionStorage]
        WKWebsiteDataStore.default().removeData(ofTypes: types,
                                                modifiedSince: .distantPast) { [weak self] in
            self?.showToast("缓存已清除")
        }
    }

    private func logoutNow() {
        NotifyService.shared.cancelAll()
        prefs.clearLogin()
        goLogin()
    }

    private func goLogin() {
        prefs.clearLogin()
        let login = LoginViewController()
        login.modalPresentationStyle = .fullScreen
        if let window = view.window {
            UIView.transition(with: window, duration: 0.25, options: .transitionCrossDissolve) {
                window.rootViewController = login
            }
        } else {
            present(login, animated: true)
        }
    }

    private func verifyTokenAndStart() {
        let token = prefs.token
        if token.isEmpty { goLogin(); return }
        Task {
            do {
                _ = try await OaApi.getWaitList(server: prefs.server, token: token)
            } catch OaApiError.authExpired {
                await MainActor.run { goLogin() }
            } catch {}
        }
    }

    func showToast(_ text: String) {
        let alert = UIAlertController(title: nil, message: text, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            alert.dismiss(animated: true)
        }
    }

    // MARK: - WebBridgeHost

    func bridgeCallApi(path: String, body: String, cbId: String) {
        let server = OaApi.base(prefs.server)
        let token = prefs.token
        Task {
            let result: String
            do {
                result = try await OaApi.httpPost(server + path, body,
                                                  "application/json; charset=utf-8", token, 15)
            } catch OaApiError.authExpired {
                result = "{\"success\":0,\"auth\":1,\"mes\":\"\\u65e0\\u6743\\u9650\\u6216\\u767b\\u5f55\\u5df2\\u8fc7\\u671f\"}"
            } catch {
                result = "{\"success\":0,\"mes\":\"error\"}"
            }
            await MainActor.run {
                self.eval("window.__oaQueryCb && window.__oaQueryCb("
                    + OAUtils.jsonQuote(cbId) + "," + OAUtils.jsonQuote(result) + ");")
            }
        }
    }

    func bridgeOpenReadOnlyForm(appId: String, appOId: String, appOValues: String,
                                appTId: String, title: String) {
        readonlyDetail = true
        let base = OaApi.base(prefs.server) + "OAPlus/view/workFlow/form.html"
        let url = base + "?newpage=1&newWebView=1&hideShare=1&fr=done"
            + "&appid=" + OAUtils.urlEncode(appId)
            + "&appoid=" + OAUtils.urlEncode(appOId)
            + "&appovalue=" + OAUtils.urlEncode(appOValues)
            + "&apptid=" + OAUtils.urlEncode(appTId)
            + "&apptitle=" + OAUtils.urlEncode(title)
        loadWithToken(url)
    }

    func bridgeBackToApproval() { switchTab(.approval) }

    func bridgeSaveUserName(_ name: String) {
        let real = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !real.isEmpty {
            prefs.userName = real
            if currentTab == .me { refreshMe() }
        }
    }
}

final class TapHolder: NSObject {
    let action: () -> Void
    init(action: @escaping () -> Void) { self.action = action }
    @objc func fire() { action() }
}
