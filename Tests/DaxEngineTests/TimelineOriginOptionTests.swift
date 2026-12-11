import Foundation
import Testing
@testable import DaxEngine

/// `LoadOptions.timelineOrigin`: the item second a remote HLS stream's first segment shows.
@MainActor
struct TimelineOriginOptionTests {

    @Test("only a finite origin above zero is an origin", .timeLimit(.minutes(3)))
    func effectiveOriginNormalises() {
        for value in [nil, 0, -1, Double.nan, Double.infinity] as [Double?] {
            var options = LoadOptions()
            options.timelineOrigin = value
            #expect(options.effectiveTimelineOrigin == nil)
        }
        var options = LoadOptions()
        options.timelineOrigin = 31.25
        #expect(options.effectiveTimelineOrigin == 31.25)
    }

    @Test("the origin names the session, so a reload cannot change it", .timeLimit(.minutes(3)))
    func originIsALoadIdentityField() {
        let base = LoadOptions()
        var proposed = base
        proposed.timelineOrigin = 10
        #expect(SessionOptionCorrection.refusedFields(from: base, to: proposed) == ["timelineOrigin"])
    }

    @Test("an origin off the remote HLS route is refused before anything loads", .timeLimit(.minutes(3)))
    func originWithoutRemoteHLSFails() async {
        var options = LoadOptions()
        options.timelineOrigin = 10
        options.nativeRemoteHLS = false
        let engine = try! DaxEngine()
        await #expect(throws: DaxEngineError.self) {
            try await engine.load(url: URL(fileURLWithPath: "/nonexistent/timeline-origin.m3u8"), options: options)
        }
        #expect(throws: DaxEngineError.self) {
            try DaxEngine.validateTimelineOrigin(options, isCustomSource: false)
        }
        options.nativeRemoteHLS = true
        #expect(throws: DaxEngineError.self) {
            try DaxEngine.validateTimelineOrigin(options, isCustomSource: true)
        }
        try? DaxEngine.validateTimelineOrigin(options, isCustomSource: false)
        options.timelineOrigin = nil
        options.nativeRemoteHLS = false
        #expect((try? DaxEngine.validateTimelineOrigin(options, isCustomSource: false)) != nil)
    }

    @Test("a live load cannot carry an origin: its window slides under the gap's numbering", .timeLimit(.minutes(3)))
    func liveOriginIsRefused() {
        var options = LoadOptions(isLive: true, nativeRemoteHLS: true)
        options.timelineOrigin = 10
        #expect(throws: DaxEngineError.self) {
            try DaxEngine.validateTimelineOrigin(options, isCustomSource: false)
        }
    }

    @Test("a seek under an origin lands inside the stream: at the origin from just before it, at the end past it", .timeLimit(.minutes(3)))
    func seekLandingClamps() {
        #expect(DaxEngine.timelineSeekLanding(31.21, origin: 31.25, duration: 0) == 31.25)
        #expect(DaxEngine.timelineSeekLanding(50, origin: 31.25, duration: 0) == 50, "a growing stream has no end yet")
        #expect(DaxEngine.timelineSeekLanding(95, origin: 31.25, duration: 90) == 90)
        #expect(DaxEngine.timelineSeekLanding(40, origin: 31.25, duration: 90) == 40)
    }
}
