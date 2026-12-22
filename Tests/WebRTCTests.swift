import Testing
import WebKit
@testable import ViperBrowser

// WebRTC talks UDP straight to STUN/TURN servers, around the TON proxy, so a .ton page could learn the real IP.
@MainActor
struct WebRTCTests {
    @Test func tonPageCannotGatherICECandidates() async throws {
        let web = WKWebView(frame: .zero, configuration: Browser.configuration())
        let nav = Loader()
        web.navigationDelegate = nav
        web.loadHTMLString("<!doctype html><body></body>", baseURL: URL(string: "http://webrtc-test.ton/"))
        await nav.done()
        let r = try await web.callAsyncJavaScript("""
            const f = document.createElement('iframe'); document.body.appendChild(f);
            const w = f.contentWindow;
            const ctors = [window.RTCPeerConnection, window.webkitRTCPeerConnection, w.RTCPeerConnection, w.webkitRTCPeerConnection].filter(Boolean);
            const media = !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia) || !!(w.navigator.mediaDevices && w.navigator.mediaDevices.getUserMedia);
            const types = [];
            if (ctors.length) {
                const pc = new ctors[0]({iceServers: [{urls: 'stun:stun.l.google.com:19302'}]});
                pc.createDataChannel('x');
                await new Promise(async done => {
                    pc.onicecandidate = e => e.candidate ? types.push(e.candidate.candidate.split(' ')[7]) : done();
                    await pc.setLocalDescription(await pc.createOffer());
                    setTimeout(done, 8000);
                });
                pc.close();
            }
            return {ctors: ctors.length, media: media, types: types.join(','), ua: navigator.userAgent};
            """, contentWorld: .page) as? [String: Any]
        print("WEBRTC-PROBE", r ?? [:])
        #expect(r?["ctors"] as? Int == 0)
        #expect(r?["media"] as? Bool == false)
        #expect(r?["types"] as? String == "")
    }
}

@MainActor
private final class Loader: NSObject, WKNavigationDelegate {
    private var cont: CheckedContinuation<Void, Never>?
    private var finished = false
    func done() async { if !finished { await withCheckedContinuation { cont = $0 } } }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished = true; cont?.resume(); cont = nil }
}
