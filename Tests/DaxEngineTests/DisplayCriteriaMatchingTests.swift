import Testing
@testable import DaxEngine

@Suite("Display criteria: matching only the frame rate, or only the dynamic range")
struct DisplayCriteriaMatchingTests {

    private func request(_ format: VideoFormat, rate: Bool, range: Bool, panelIsHDR: Bool = false)
        -> (format: VideoFormat, frameRate: Double?)? {
        DisplayCriteriaController.matchedRequest(
            format: format, frameRate: 23.976, matchesFrameRate: rate, matchesDynamicRange: range,
            panelIsHDR: panelIsHDR, panelRate: 60)
    }

    @Test("both on asks for the content as it is")
    func both() {
        #expect(request(.dolbyVision, rate: true, range: true)?.format == .dolbyVision)
        #expect(request(.dolbyVision, rate: true, range: true)?.frameRate == 23.976)
        #expect(request(.sdr, rate: true, range: true, panelIsHDR: true)?.format == .sdr)
    }

    @Test("range only keeps the display's own rate")
    func rangeOnly() {
        #expect(request(.hdr10, rate: false, range: true)?.format == .hdr10)
        #expect(request(.hdr10, rate: false, range: true)?.frameRate == 60)
    }

    @Test("rate only keeps the display's own range")
    func rateOnly() {
        #expect(request(.dolbyVision, rate: true, range: false)?.format == .sdr)
        #expect(request(.dolbyVision, rate: true, range: false)?.frameRate == 23.976)
        #expect(request(.hdr10, rate: true, range: false, panelIsHDR: true)?.format == .hdr10)
        #expect(request(.sdr, rate: true, range: false, panelIsHDR: true) == nil)
    }

    @Test("neither writes nothing")
    func neither() {
        #expect(request(.hdr10, rate: false, range: false) == nil)
        var options = LoadOptions()
        #expect(options.engineWritesDisplayCriteria)
        options.matchesFrameRate = false
        #expect(options.engineWritesDisplayCriteria)
        options.matchesDynamicRange = false
        #expect(!options.engineWritesDisplayCriteria)
        #expect(!options.awaitsInboundCriteriaWrite)
    }
}
