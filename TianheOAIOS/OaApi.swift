import Foundation

enum OaApiError: Error {
    case authExpired
    case api(String)
    case network(String)
}

final class OaApi {
    static func base(_ server: String) -> String {
        server.hasSuffix("/") ? server : server + "/"
    }

    static func httpPost(_ url: String, _ body: String, _ contentType: String,
                         _ token: String?, _ timeout: TimeInterval) async throws -> String {
        guard let u = URL(string: url) else { throw OaApiError.network("无效地址") }
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        if let token = token, !token.isEmpty {
            req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        req.httpBody = Data(body.utf8)
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 200
        let text = String(data: data, encoding: .utf8) ?? ""
        if code == 401 || code == 403 { throw OaApiError.authExpired }
        return text
    }

    static func login(server: String, user: String, pwd: String) async throws -> [String: Any] {
        let base = base(server)
        var username = user
        do {
            let pkResp = try await httpPost(base + "JHSoft.WCF/findPublicKey", "{}",
                                            "application/json", nil, 8)
            if pkResp.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("["),
               let arr = try? JSONSerialization.jsonObject(with: Data(pkResp.utf8)) as? [[String: Any]],
               let first = arr.first,
               let pem = first["publicKey"] as? String, pem.count > 20 {
                let enc = try OAUtils.rsaEncrypt(pem: pem, plain: pwd + String(Int(Date().timeIntervalSince1970 * 1000)))
                username = user + "$" + enc.replacingOccurrences(of: "+", with: "%2B")
            }
        } catch {
            // 无 AD RSA 公钥时回退到标准 SHA1 密码登录
        }
        let form = "grant_type=password"
            + "&username=" + OAUtils.urlEncode(username)
            + "&password=" + OAUtils.urlEncode(OAUtils.sha1Hex(pwd))
            + "&client_id=m1&client_secret=s1"
        let resp = try await httpPost(base + "oauth/token", form,
                                      "application/x-www-form-urlencoded; charset=utf-8", nil, 12)
        guard let json = try? JSONSerialization.jsonObject(with: Data(resp.utf8)) as? [String: Any] else {
            throw OaApiError.api("服务器响应异常，请检查服务器地址")
        }
        if let err = json["error"] {
            let desc = OAUtils.str(json, "error_description")
            throw OaApiError.api(desc.isEmpty ? "用户名或密码错误" : desc)
        }
        let token = OAUtils.str(json, "access_token")
        if token.isEmpty { throw OaApiError.api("登录失败，未获取到访问令牌") }
        return json
    }

    static func getUserName(server: String, token: String, account: String) async throws -> String {
        let safe = account.replacingOccurrences(of: "'", with: "''")
        let sql = "select top 1 UserID,UserName from Users where LoginCode='" + safe
            + "' or UserID='" + safe + "'"
        let resp = try await httpPost(base(server) + "api/Model/SelectSqlH5",
                                      OAUtils.jsonQuote(sql),
                                      "application/json; charset=utf-8", token, 8)
        guard let obj = try? JSONSerialization.jsonObject(with: Data(resp.utf8)) else { return "" }
        return pickUserName(obj)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func pickUserName(_ obj: Any) -> String? {
        if let j = obj as? [String: Any] {
            for (k, v) in j {
                let low = k.lowercased()
                if (low == "username" || low == "name"), !(v is NSNull) {
                    let s = OAUtils.str(j, k)
                    if !s.isEmpty { return s }
                }
            }
            for k in ["listModel", "listInfo", "data", "rows", "result"] {
                if let v = j[k], !(v is NSNull), let s = pickUserName(v), !s.isEmpty { return s }
            }
        } else if let arr = obj as? [Any] {
            for item in arr {
                if let s = pickUserName(item), !s.isEmpty { return s }
            }
        }
        return nil
    }

    static func getWaitList(server: String, token: String) async throws -> [[String: Any]] {
        let body = "{\"key\":\"\",\"lastTime\":\"\",\"flag\":\"1\",\"count\":50,\"setload\":0,\"pageNo\":1}"
        let resp = try await httpPost(base(server) + "api/WorkFlow/getMyWFList", body,
                                      "application/json; charset=utf-8", token, 8)
        guard let json = try? JSONSerialization.jsonObject(with: Data(resp.utf8)) as? [String: Any] else { return [] }
        if let list = json["wfList"] as? [[String: Any]] { return list }
        if let data = json["data"] as? [String: Any], let list = data["wfList"] as? [[String: Any]] { return list }
        return []
    }

    static func buildApprovalUrl(server: String, item: [String: Any]) -> String {
        let base = base(server) + "OAPlus/view/"
        let appID = OAUtils.str(item, "appID")
        let appOID = OAUtils.str(item, "appOID")
        let appOValue = OAUtils.str(item, "appOValue")
        let appTID = OAUtils.str(item, "appTID")
        let title = OAUtils.str(item, "appTitle").replacingOccurrences(of: "~", with: "")
            .replacingOccurrences(of: "&", with: " ")
        let readOnly = OAUtils.str(item, "readOnly")
        let partUrl = OAUtils.str(item, "url")

        var page: String
        if !partUrl.isEmpty {
            var p = partUrl
            while p.hasPrefix("../") { p = String(p.dropFirst(3)) }
            while p.hasPrefix("/") { p = String(p.dropFirst()) }
            page = OaApi.base(server) + p
            if !page.hasSuffix(".html") { page = OaApi.base(server) + "workFlow/form.html" }
        } else if appOValue.count == 32 {
            page = OaApi.base(server) + "JForm/form.html"
        } else {
            page = OaApi.base(server) + "workFlow/form.html"
        }
        let para = "?newpage=1&newWebView=1&hideShare=1&doType=1"
            + "&fr=do&appid=" + OAUtils.urlEncode(appID)
            + "&appoid=" + OAUtils.urlEncode(appOID)
            + "&appovalue=" + OAUtils.urlEncode(appOValue)
            + "&apptid=" + OAUtils.urlEncode(appTID)
            + "&apptitle=" + OAUtils.urlEncode(title)
            + "&flowflag=1&isReadOnly=" + OAUtils.urlEncode(readOnly)
        return page + para
    }

    static func uploadFile(url: String, data: Data, fileName: String) async throws -> [String: Any] {
        guard let u = URL(string: url) else { throw OaApiError.network("上传地址无效") }
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.setValue(String(data.count), forHTTPHeaderField: "FileSize")
        req.setValue(OAUtils.urlEncode(fileName), forHTTPHeaderField: "UploadFileName")
        req.setValue("", forHTTPHeaderField: "FilePath")
        req.httpBody = data
        let (respData, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 200
        let text = String(data: respData, encoding: .utf8) ?? ""
        guard let json = try? JSONSerialization.jsonObject(with: respData) as? [String: Any] else {
            throw OaApiError.network("上传响应解析失败")
        }
        if code != 200 || OAUtils.str(json, "attachmentId").isEmpty {
            let msg = OAUtils.str(json, "exceptionMessage")
            throw OaApiError.network(msg.isEmpty ? OAUtils.str(json, "message") : msg)
        }
        return json
    }

    static func download(url: String, token: String) async throws -> (Data, String?) {
        guard let u = URL(string: url) else { throw OaApiError.network("下载地址无效") }
        var req = URLRequest(url: u)
        req.timeoutInterval = 30
        if !token.isEmpty { req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: req)
        let disp = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        return (data, disp)
    }
}
