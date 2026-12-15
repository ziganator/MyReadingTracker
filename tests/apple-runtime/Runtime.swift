import Foundation
import WebKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

final class Runtime: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var webView: WKWebView!
    let fixture: URL
    let output: URL
    let mode: String
    init(fixture: URL, output: URL, mode: String) {
        self.fixture = fixture; self.output = output; self.mode = mode
        super.init()
    }
    func start() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.userContentController.add(self, name: "runtimeTest")
        webView = WKWebView(frame: CGRect(x:0,y:0,width:1024,height:768),configuration:config)
        webView.navigationDelegate = self
        if mode == "file" { webView.loadFileURL(fixture,allowingReadAccessTo:fixture.deletingLastPathComponent()) }
        else { webView.loadHTMLString(try! String(contentsOf:fixture,encoding:.utf8),baseURL:fixture.deletingLastPathComponent()) }
        DispatchQueue.main.asyncAfter(deadline:.now()+45) { self.finish("{\"pass\":false,\"error\":\"Runtime test timed out\"}") }
    }
    func userContentController(_ userContentController: WKUserContentController,didReceive message: WKScriptMessage) {
        finish(String(describing:message.body))
    }
    func webView(_ webView: WKWebView,didFailProvisionalNavigation navigation: WKNavigation!,withError error: Error) {
        finish("{\"pass\":false,\"error\":\"Navigation failed\"}")
    }
    func finish(_ value:String) {
        try? value.write(to:output,atomically:true,encoding:.utf8)
        print(value)
        #if os(macOS)
        NSApplication.shared.terminate(nil)
        #endif
    }
}

#if os(macOS)
let app=NSApplication.shared
app.setActivationPolicy(.prohibited)
let args=CommandLine.arguments
let runner=Runtime(fixture:URL(fileURLWithPath:args[1]),output:URL(fileURLWithPath:args[3]),mode:args[2])
runner.start()
app.run()
#endif
