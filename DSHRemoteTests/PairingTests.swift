import XCTest
@testable import DSHRemote

final class PairingTests: XCTestCase {

    func testNormalizePairingCode() {
        XCTAssertEqual(AppState.normalizePairingCode("12345-67890"), "1234567890")
        XCTAssertEqual(AppState.normalizePairingCode(" ab-cd ef "), "ABCDEF")
    }

    func testParsePairingLineStandard() {
        let parsed = AppState.parsePairingLine("http://192.168.1.5:3090#12345-67890")
        XCTAssertEqual(parsed?.urls, ["http://192.168.1.5:3090"])
        XCTAssertEqual(parsed?.code, "1234567890")
    }

    func testParsePairingLineMultipleUrls() {
        let parsed = AppState.parsePairingLine(
            "http://192.168.1.5:3090,https://abc.trycloudflare.com#12345678"
        )
        XCTAssertEqual(parsed?.urls.count, 2)
        XCTAssertEqual(parsed?.urls.first, "http://192.168.1.5:3090")
        XCTAssertEqual(parsed?.code, "12345678")
    }

    func testParsePairingLineReversed() {
        let parsed = AppState.parsePairingLine("12345678#http://1.2.3.4:3090")
        XCTAssertEqual(parsed?.urls, ["http://1.2.3.4:3090"])
        XCTAssertEqual(parsed?.code, "12345678")
    }

    func testParsePairingLineStripsQuery() {
        let parsed = AppState.parsePairingLine("http://1.2.3.4:3090/?token=xyz#12345678")
        XCTAssertEqual(parsed?.urls, ["http://1.2.3.4:3090"])
    }

    func testParsePairingLineRejectsBadInput() {
        XCTAssertNil(AppState.parsePairingLine("http://1.2.3.4:3090"))
        XCTAssertNil(AppState.parsePairingLine("http://1.2.3.4:3090#123"))
        XCTAssertNil(AppState.parsePairingLine("1234567890#"))
    }

    func testMarkdownSegments() {
        let segments = MarkdownText.segments(from: "hello\n```swift\nlet x = 1\n```\nworld")
        XCTAssertEqual(segments.count, 3)
        if case .text(let first) = segments[0] {
            XCTAssertEqual(first, "hello")
        } else {
            XCTFail("first segment should be text")
        }
        if case .code(let code, let language) = segments[1] {
            XCTAssertEqual(language, "swift")
            XCTAssertEqual(code, "let x = 1")
        } else {
            XCTFail("second segment should be code")
        }
        if case .text(let last) = segments[2] {
            XCTAssertEqual(last, "world")
        } else {
            XCTFail("last segment should be text")
        }
    }
}
