import XCTest
@testable import DaxEngineSMB

final class ScaffoldTests: XCTestCase {
    func testModuleLinks() {
        XCTAssertTrue(DaxEngineSMB.isAvailable)
    }
}
