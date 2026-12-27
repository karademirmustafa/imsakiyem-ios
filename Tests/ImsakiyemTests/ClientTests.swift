import Foundation
import XCTest
@testable import Imsakiyem

final class ClientTests: XCTestCase {
    private var requests: [URLRequest] = []
    private var time: TimeInterval = 100
    private var codes: [Int] = []
    private let ok = Data(#"{"success":true}"#.utf8)
    private func client(noStore: Bool = false) -> Imsakiyem {
        Imsakiyem(send: { [self] req in
            requests.append(req)
            let status = codes.isEmpty ? 200 : codes.removeFirst()
            let headers = ["Retry-After": "8", "Cache-Control": noStore ? "no-store" : "public, max-age=90"]
            let response = HTTPURLResponse(url: req.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
            return (ok, response)
        }, now: { self.time })
    }

    func testDefaultIsAnonymousAndCacheHonorsExpiry() async throws {
        let api = client()
        for _ in 0..<2 {
            let value = try await api.prayerTimes(district: "9509", date: "2027-01-01")
            XCTAssertEqual(value, ok)
        }
        XCTAssertEqual(requests.count, 1)
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(requests[0].value(forHTTPHeaderField: "DPoP"))
        XCTAssertEqual(requests[0].url?.absoluteString, "https://ezanvakti.imsakiyem.com/api/v2/times?district=9509&period=daily&date=2027-01-01")
        time += 91
        _ = try await api.prayerTimes(district: "9509", date: "2027-01-01")
        XCTAssertEqual(requests.count, 2)
    }

    func testNoStore() async throws {
        let api = client(noStore: true)
        for _ in 0..<2 { _ = try await api.prayerTimes(district:"1",date:"2027-01-01",period:.monthly) }
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests.first?.url?.query, "district=1&period=monthly&date=2027-01-01")
    }

    func testNoQuotaBypass() async throws {
        codes = [429]
        let api = client()
        for _ in 0..<2 {
            do {
                _ = try await api.prayerTimes(district: "9509")
                XCTFail("Quota not enforced")
            } catch { XCTAssertEqual(error as? SDKError, .retryAfter(8)) }
        }
        XCTAssertEqual(requests.count, 1)
    }

    func testInvalidDistrict() async throws {
        do {
            _ = try await client().prayerTimes(district: "1&invalid")
            XCTFail("Invalid input accepted")
        } catch { XCTAssertEqual(error as? SDKError, .invalidInput) }
        XCTAssertTrue(requests.isEmpty)
    }
}
