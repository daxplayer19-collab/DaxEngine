// Tests/DaxEngineTests/LoadOptionsLiveTests.swift
import XCTest
@testable import DaxEngine

final class LoadOptionsLiveTests: XCTestCase {
    func testDvrWindowDefaultsNil() { XCTAssertNil(LoadOptions().dvrWindowSeconds) }
    func testDvrWindowSettable() {
        var o = LoadOptions(isLive: true); o.dvrWindowSeconds = 1800
        XCTAssertEqual(o.dvrWindowSeconds, 1800)
    }
    @MainActor func testLiveSurfacesIdleDefaults() throws {
        let e = try DaxEngine()
        XCTAssertFalse(e.isAtLiveEdge)
        XCTAssertNil(e.seekableLiveRange)
        XCTAssertEqual(e.behindLiveSeconds, 0)
        XCTAssertEqual(e.liveEdgeTime, 0)
    }
}
