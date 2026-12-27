import XCTest
@testable import KhutbaCore
final class QiblaTests: XCTestCase {
    func testMunich() throws { XCTAssertEqual(try XCTUnwrap(Qibla.bearing(latitude: 48.1374, longitude: 11.5755)), 129, accuracy: 3) }
    func testInvalid() { XCTAssertNil(Qibla.bearing(latitude: 91, longitude: 0)) }
    func testKaaba() { XCTAssertNil(Qibla.bearing(latitude: 21.4225, longitude: 39.8262)) }
}
