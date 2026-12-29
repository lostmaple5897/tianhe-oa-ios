import Foundation
import WebKit

protocol WebBridgeHost: AnyObject {
    func bridgeCallApi(path: String, body: String, cbId: String)
    func bridgeOpenReadOnlyForm(appId: String, appOId: String, appOValues: String, appTId: String, title: String)
    func bridgeBackToApproval()
    func bridgeSaveUserName(_ name: String)
}

final class WebBridge: NSObject, WKScriptMessageHandler {
    weak var host: WebBridgeHost?

    /// 让 H5 中 window.OAQuery 的调用方式与 Android 版完全一致
    static let shimJS = """
    (function(){
      if (window.OAQuery) return;
      window.OAQuery = {
        getLoginAccount: function(){ return window.__oaLoginAccount || ''; },
        callApi: function(path, body, cbId){
          window.webkit.messageHandlers.OAQuery.postMessage({action:'callApi',path:path||'',body:body||'',cbId:cbId||''});
        },
        openReadOnlyForm: function(a,b,c,d,e){
          window.webkit.messageHandlers.OAQuery.postMessage({action:'openReadOnlyForm',appId:a||'',appOId:b||'',appOValues:c||'',appTId:d||'',title:e||''});
        },
        backToApproval: function(){
          window.webkit.messageHandlers.OAQuery.postMessage({action:'backToApproval'});
        },
        saveUserName: function(name){
          window.webkit.messageHandlers.OAQuery.postMessage({action:'saveUserName',name:name||''});
        }
      };
    })();
    """

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "OAQuery", let dict = message.body as? [String: Any] else { return }
        let action = dict["action"] as? String ?? ""
        switch action {
        case "callApi":
            host?.bridgeCallApi(path: dict["path"] as? String ?? "",
                                body: dict["body"] as? String ?? "",
                                cbId: dict["cbId"] as? String ?? "")
        case "openReadOnlyForm":
            host?.bridgeOpenReadOnlyForm(appId: dict["appId"] as? String ?? "",
                                         appOId: dict["appOId"] as? String ?? "",
                                         appOValues: dict["appOValues"] as? String ?? "",
                                         appTId: dict["appTId"] as? String ?? "",
                                         title: dict["title"] as? String ?? "")
        case "backToApproval":
            host?.bridgeBackToApproval()
        case "saveUserName":
            host?.bridgeSaveUserName(dict["name"] as? String ?? "")
        default:
            break
        }
    }
}
