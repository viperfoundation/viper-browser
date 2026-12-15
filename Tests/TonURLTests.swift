import Foundation
import Testing
@testable import ViperBrowser

struct TonURLTests {
    @Test func displayDropsSchemeAndRootSlash() {
        #expect(TonURL.display(URL(string: "http://vipermessenger.ton/")!) == "vipermessenger.ton")
        #expect(TonURL.display(URL(string: "http://vipermessenger.ton")!) == "vipermessenger.ton")
        #expect(TonURL.display(URL(string: "http://VIPERMESSENGER.ton/")!) == "vipermessenger.ton")
    }

    @Test func displayKeepsPathQueryAndFragment() {
        #expect(TonURL.display(URL(string: "http://vipermessenger.ton/blog/x")!) == "vipermessenger.ton/blog/x")
        #expect(TonURL.display(URL(string: "http://a.ton/blog/")!) == "a.ton/blog/")
        #expect(TonURL.display(URL(string: "http://a.ton/s?q=1#top")!) == "a.ton/s?q=1#top")
    }

    @Test(arguments: ["name.ton", "tonsite://name.ton", "http://name.ton", "https://name.ton", "  name.ton ", "TONSITE://name.ton/"])
    func everyInputFormLoadsTheSamePage(input: String) {
        let u = TonURL.from(input)
        #expect(u.map(TonURL.isTon) == true)
        #expect(u.map(TonURL.display) == "name.ton")
    }

    @Test func pathsSurviveParsing() {
        #expect(TonURL.from("tonsite://a.ton/blog/x?y=1")?.absoluteString == "http://a.ton/blog/x?y=1")
        #expect(TonURL.from("vipermessenger/blog")?.absoluteString == "http://vipermessenger.ton/blog")
    }

    @Test func shareGivesTonsiteForm() {
        #expect(TonURL.share(URL(string: "http://vipermessenger.ton/")!) == "tonsite://vipermessenger.ton")
        #expect(TonURL.share(URL(string: "http://a.ton/blog/x")!) == "tonsite://a.ton/blog/x")
    }

    @Test func displayRoundTripsThroughFrom() {
        for s in ["http://vipermessenger.ton/", "http://a.ton/b/c?d=e"] {
            let u = URL(string: s)!
            #expect(TonURL.from(TonURL.display(u)).map(TonURL.display) == TonURL.display(u))
            #expect(TonURL.from(TonURL.share(u)).map(TonURL.display) == TonURL.display(u))
        }
    }

    @Test func clearnetAndJunkAreNotTon() {
        #expect(TonURL.from("https://apple.com").map(TonURL.isTon) == false)
        #expect(TonURL.from("mailto:a@b.c").map(TonURL.isTon) != true)
        #expect(TonURL.from("") == nil)
        #expect(TonURL.from("two words") == nil)
        #expect(TonURL.display(URL(string: "https://apple.com/x")!) == "https://apple.com/x")
    }

    @Test(arguments: ["ton wallet", "telegram", "  c++ & rust  "])
    func wordsAreASearchNotASite(input: String) {
        #expect(TonURL.from(input) == nil)
        let u = TonURL.search(input)!
        #expect(u.host == "dogedogego.ton" && u.path == "/index.html")
        #expect(URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == input.trimmingCharacters(in: .whitespaces))
    }

    @Test func emptyInputIsNothing() {
        #expect(TonURL.search("   ") == nil)
    }
}
