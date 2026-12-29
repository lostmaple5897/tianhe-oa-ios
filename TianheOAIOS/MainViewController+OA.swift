import Foundation
import UIKit
import WebKit
import UniformTypeIdentifiers

struct PendingUpload {
    var uploadUrl: String
    var tag: String
    var imageCallback: Bool
    var maxCount: Int
    var singleSizeMB: Int
}

final class DocumentPickerCoordinator: NSObject, UIDocumentPickerDelegate {
    private let completion: ([URL]?) -> Void
    init(completion: @escaping ([URL]?) -> Void) {
        self.completion = completion
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        completion(urls)
    }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        completion(nil)
    }
}

extension MainViewController {
    private func b64Decode(_ s: String) -> String {
        var clean = s.replacingOccurrences(of: " ", with: "+")
        while clean.count % 4 != 0 { clean.append("=") }
        guard let data = Data(base64Encoded: clean) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func queryValue(_ query: String, _ key: String) -> String {
        for part in query.split(separator: "&") {
            let kv = part.split(separator: "=", maxSplits: 1)
            if kv.count == 2 && kv[0] == key {
                return String(kv[1]).replacingOccurrences(of: " ", with: "+")
            }
        }
        return ""
    }

    private func intOf(_ s: String, def: Int) -> Int {
        guard let v = Int(s.trimmingCharacters(in: .whitespaces)), v > 0 else { return def }
        return v
    }

    private func defaultUploadUrl() -> String {
        OaApi.base(prefs.server) + "JHSoft.WCF/Attachment/UploadFile?access_token="
            + prefs.token + "&attachmentId=&fileSetKey=ForEform"
    }

    /// 服务端返回的 localUrl 固定指向外网地址，改成当前所选服务器地址，保证内外网都能预览/下载附件
    private func rewriteHost(_ u: String) -> String {
        guard !u.isEmpty,
              let base = URL(string: OaApi.base(prefs.server)),
              let old = URL(string: u),
              let oldHost = old.host, let baseHost = base.host,
              var comps = URLComponents(url: old, resolvingAgainstBaseURL: false) else { return u }
        comps.scheme = base.scheme
        comps.host = baseHost
        comps.port = base.port
        return comps.url?.absoluteString ?? u
    }

    func handleOaScheme(_ url: String) -> Bool {
        let rest = String(url.dropFirst("jhoabrowser://".count))
        let parts = rest.split(separator: "?", maxSplits: 1)
        let action = String(parts.first ?? "")
        let query = parts.count > 1 ? String(parts[1]) : ""
        let args = b64Decode(queryValue(query, "args"))
        let tag = b64Decode(queryValue(query, "tag"))
        guard let outer = try? JSONSerialization.jsonObject(with: Data(args.utf8)) as? [String: Any],
              let bizStr = outer["businessJson"] as? String,
              let biz = try? JSONSerialization.jsonObject(with: Data(bizStr.utf8)) as? [String: Any] else {
            showToast("暂不支持该操作")
            return true
        }
        switch action {
        case "uploadFileForJC":
            let up = OAUtils.str(biz, "UploadURL").isEmpty ? defaultUploadUrl() : OAUtils.str(biz, "UploadURL")
            let max = intOf(OAUtils.str(biz, "AllowUploadFileNumber"), def: 20)
            let size = intOf(OAUtils.str(biz, "SingleFileSize"), def: 30)
            startOaPicker(PendingUpload(uploadUrl: up, tag: tag, imageCallback: false,
                                        maxCount: max, singleSizeMB: size))
            return true
        case "selectImgFuction":
            let up = OAUtils.str(biz, "picUploadUrl").isEmpty ? defaultUploadUrl() : OAUtils.str(biz, "picUploadUrl")
            let max = intOf(OAUtils.str(biz, "maxSelectNum"), def: 5)
            startOaPicker(PendingUpload(uploadUrl: up, tag: tag, imageCallback: true,
                                        maxCount: max, singleSizeMB: 30))
            return true
        case "downloadSingleFunction":
            let fileId = OAUtils.str(biz, "fileID")
            let name = OAUtils.urlDecode(OAUtils.str(biz, "fileName"))
            if !fileId.isEmpty {
                let dl = OaApi.base(prefs.server) + "download/download.action?attachmentId="
                    + fileId + "&fileName=" + OAUtils.urlEncode(name.isEmpty ? "附件" : name)
                downloadFile(dl, disposition: nil)
                return true
            }
        case "PicViewerForH5":
            let list = OAUtils.str(biz, "picUrlList")
            let pos = max(0, intOf(OAUtils.str(biz, "picCurrentPosition"), def: 1) - 1)
            let imgs = list.split(separator: "|").map(String.init).filter { !$0.isEmpty }
            if !imgs.isEmpty {
                showImageViewer(imgs, index: min(pos, imgs.count - 1))
                return true
            }
        case "jhwebviewGoback", "closeCurrentPagetFuction":
            if webView.canGoBack { webView.goBack() }
            else { backPressed() }
            return true
        default:
            break
        }
        showToast("暂不支持该操作")
        return true
    }

    private func startOaPicker(_ p: PendingUpload) {
        pendingUpload = p
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = nil
        let coordinator = DocumentPickerCoordinator { [weak self] urls in
            guard let self = self else { return }
            let pending = self.pendingUpload
            self.pendingUpload = nil
            self.pickerCoordinator = nil
            guard let urls = urls, !urls.isEmpty, let pending = pending else { return }
            self.uploadOaFiles(pending, urls: urls)
        }
        pickerCoordinator = coordinator
        picker.delegate = coordinator
        present(picker, animated: true)
    }

    private func startWebViewFilePicker(_ completion: @escaping ([URL]?) -> Void) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.allowsMultipleSelection = true
        let coordinator = DocumentPickerCoordinator { urls in
            completion(urls)
            self.pickerCoordinator = nil
        }
        pickerCoordinator = coordinator
        picker.delegate = coordinator
        present(picker, animated: true)
    }

    private func uploadOaFiles(_ p: PendingUpload, urls: [URL]) {
        let chosen = Array(urls.prefix(p.maxCount))
        if urls.count > p.maxCount { showToast("最多选择 \(p.maxCount) 个文件，已截取前 \(p.maxCount) 个") }
        showToast("正在上传 \(chosen.count) 个文件…")
        Task {
            var items: [[String: Any]] = []
            var firstError = ""
            for url in chosen {
                do {
                    let data = try Data(contentsOf: url)
                    if data.isEmpty { throw NSError(domain: "OA", code: -1, userInfo: [NSLocalizedDescriptionKey: "文件内容为空"]) }
                    if p.singleSizeMB > 0 && data.count > p.singleSizeMB * 1024 * 1024 {
                        throw NSError(domain: "OA", code: -1,
                                      userInfo: [NSLocalizedDescriptionKey: "超过单文件大小限制 \(p.singleSizeMB)MB"])
                    }
                    let rawName = url.lastPathComponent.isEmpty ? "attachment_\(Int(Date().timeIntervalSince1970))" : url.lastPathComponent
                    let json = try await OaApi.uploadFile(url: p.uploadUrl, data: data, fileName: rawName)
                    let fileName = OAUtils.urlDecode(OAUtils.str(json, "fileName"))
                    let webUrl = rewriteHost(!OAUtils.str(json, "webUrl").isEmpty
                                             ? OAUtils.str(json, "webUrl") : OAUtils.str(json, "localUrl"))
                    let ext = (rawName as NSString).pathExtension.lowercased()
                    items.append([
                        "webUrl": webUrl,
                        "localUrl": rewriteHost(OAUtils.str(json, "localUrl").isEmpty ? webUrl : OAUtils.str(json, "localUrl")),
                        "fileRealName": OAUtils.str(json, "strFileValue"),
                        "fileName": fileName.isEmpty ? rawName : fileName,
                        "attachmentId": OAUtils.str(json, "attachmentId"),
                        "fileExtension": ext.isEmpty ? OAUtils.str(json, "strFileType") : ext
                    ])
                } catch {
                    if firstError.isEmpty { firstError = url.lastPathComponent + "：" + error.localizedDescription }
                }
            }
            let payload = (try? JSONSerialization.data(withJSONObject: items)) ?? Data("[]".utf8)
            let payloadText = String(data: payload, encoding: .utf8) ?? "[]"
            await MainActor.run {
                if !items.isEmpty {
                    let js: String
                    if p.imageCallback {
                        js = "window.setLocalImgInfo&&window.setLocalImgInfo({code:'10000',businessJson:"
                            + OAUtils.jsonQuote(payloadText) + "}," + OAUtils.jsonQuote(p.tag) + ");"
                    } else {
                        js = "window.uploadFilesInfoForJC&&window.uploadFilesInfoForJC({businessJson:"
                            + OAUtils.jsonQuote(payloadText) + "}," + OAUtils.jsonQuote(p.tag) + ");"
                    }
                    self.eval(js)
                }
                self.showToast(firstError.isEmpty ? "上传成功" : "上传完成，\(items.count) 个成功；\(firstError)")
            }
        }
    }

    func downloadFile(_ url: String, disposition: String?) {
        Task {
            do {
                let (data, header) = try await OaApi.download(url: url, token: prefs.token)
                let hint = disposition ?? header ?? ""
                var name = guessFileName(url: url, disposition: hint)
                if name.isEmpty || name == "downloadfile" {
                    name = "OA附件_\(Int(Date().timeIntervalSince1970))"
                }
                let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let out = dir.appendingPathComponent(name)
                try data.write(to: out)
                await MainActor.run {
                    let vc = UIActivityViewController(activityItems: [out], applicationActivities: nil)
                    vc.popoverPresentationController?.sourceView = self.view
                    self.present(vc, animated: true)
                }
            } catch {
                await MainActor.run { self.showToast("附件下载失败：" + error.localizedDescription) }
            }
        }
    }

    private func guessFileName(url: String, disposition: String) -> String {
        if let range = disposition.range(of: "filename*=UTF-8''", options: .caseInsensitive) {
            let tail = String(disposition[range.upperBound...])
            return OAUtils.urlDecode(tail.components(separatedBy: ";").first ?? "")
        }
        if let range = disposition.range(of: "filename=", options: .caseInsensitive) {
            let tail = String(disposition[range.upperBound...])
            return tail.trimmingCharacters(in: CharacterSet(charactersIn: "\"'; "))
        }
        if let u = URL(string: url) {
            let last = u.lastPathComponent
            if !last.isEmpty && last != "download.action" { return OAUtils.urlDecode(last) }
        }
        return ""
    }

    private func showImageViewer(_ urls: [String], index: Int) {
        let vc = ImageViewerViewController(urls: urls, index: index, token: prefs.token)
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    func backPressed() {
        if !errorView.isHidden { errorView.isHidden = true; return }
        if readonlyDetail {
            readonlyDetail = false
            switchTab(.query)
            return
        }
        if webView.canGoBack { webView.goBack(); return }
        let now = Date()
        if now.timeIntervalSince(lastBackTap) < 2 {
            exit(0)
        } else {
            lastBackTap = now
            showToast("再按一次退出")
        }
    }
}

// MARK: - WKNavigationDelegate

extension MainViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url?.absoluteString, handleNavigationURL(url) {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        injectToken(prefs.token)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let url = webView.url?.absoluteString { onPageFinished(url) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        errorView.isHidden = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if !(webView.url?.absoluteString.hasPrefix("file://") ?? false) {
            errorView.isHidden = false
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = navigationAction.request.url {
            loadWithToken(u.absoluteString)
        }
        return nil
    }
}

// MARK: - WKUIDelegate

extension MainViewController: WKUIDelegate {
    @available(iOS 18.4, *)
    func webView(_ webView: WKWebView,
                 runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        startWebViewFilePicker(completionHandler)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        if message.contains("无权") || message.contains("无权限") || message.contains("没有权限")
            || message.contains("权限不足") || message.contains("禁止访问") {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: "提示", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "确认", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: "输入", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text ?? "")
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        present(alert, animated: true)
    }
}

final class ImageViewerViewController: UIViewController {
    private let urls: [String]
    private var index: Int
    private let token: String
    private let imageView = UIImageView()
    private let pageLabel = UILabel()

    init(urls: [String], index: Int, token: String) {
        self.urls = urls
        self.index = index
        self.token = token
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        imageView.contentMode = .scaleAspectFit
        view.addSubview(imageView)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -70)
        ])
        pageLabel.textColor = .white
        pageLabel.font = .systemFont(ofSize: 13)
        pageLabel.textAlignment = .center
        view.addSubview(pageLabel)
        pageLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pageLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            pageLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
        let close = UIButton(type: .system)
        close.setTitle("关闭", for: .normal)
        close.addTarget(self, action: #selector(dismissVC), for: .touchUpInside)
        view.addSubview(close)
        close.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            close.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8)
        ])
        if urls.count > 1 {
            let next = UIButton(type: .system)
            next.setTitle("下一张", for: .normal)
            next.addTarget(self, action: #selector(nextImage), for: .touchUpInside)
            view.addSubview(next)
            next.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                next.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
                next.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8)
            ])
        }
        loadCurrent()
    }

    @objc private func dismissVC() { dismiss(animated: true) }

    @objc private func nextImage() {
        index = (index + 1) % urls.count
        loadCurrent()
    }

    private func loadCurrent() {
        pageLabel.text = "\(index + 1) / \(urls.count)"
        guard let u = URL(string: urls[index]) else { return }
        var req = URLRequest(url: u)
        if !token.isEmpty { req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(for: req)
                await MainActor.run { imageView.image = UIImage(data: data) }
            } catch {
                await MainActor.run { pageLabel.text = "图片加载失败 · \(index + 1)/\(urls.count)" }
            }
        }
    }
}
