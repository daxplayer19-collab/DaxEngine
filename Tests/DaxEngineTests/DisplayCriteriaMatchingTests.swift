import Testing
import CoreMedia
@testable import DaxEngine

@Suite("Display criteria: matching only the frame rate, or only the dynamic range")
struct DisplayCriteriaMatchingTests {

    private func request(_ format: VideoFormat, rate: Bool, range: Bool, panel: VideoFormat = .sdr,
                         frameRate: Double? = 23.976) -> (format: VideoFormat, frameRate: Double?)? {
        DisplayCriteriaController.matchedRequest(
            format: format, frameRate: frameRate, matchesFrameRate: rate, matchesDynamicRange: range,
            panelFormat: panel, panelRate: 60)
    }

    @Test("both on asks for the content as it is")
    func both() {
        #expect(request(.dolbyVision, rate: true, range: true)?.format == .dolbyVision)
        #expect(request(.dolbyVision, rate: true, range: true)?.frameRate == 23.976)
        #expect(request(.sdr, rate: true, range: true, panel: .hdr10)?.format == .sdr)
        #expect(request(.sdr, rate: true, range: true, panel: .dolbyVision)?.frameRate == 23.976)
    }

    @Test("range only keeps the display's own rate")
    func rangeOnly() {
        #expect(request(.hdr10, rate: false, range: true)?.format == .hdr10)
        #expect(request(.hdr10, rate: false, range: true)?.frameRate == 60)
        #expect(request(.sdr, rate: false, range: true, panel: .dolbyVision)?.format == .sdr)
        #expect(request(.sdr, rate: false, range: true, panel: .dolbyVision)?.frameRate == 60)
    }

    @Test("rate only on a display in SDR keeps it in SDR")
    func rateOnly() {
        #expect(request(.dolbyVision, rate: true, range: false)?.format == .sdr)
        #expect(request(.dolbyVision, rate: true, range: false)?.frameRate == 23.976)
        #expect(request(.sdr, rate: true, range: false)?.format == .sdr)
        #expect(request(.sdr, rate: true, range: false)?.frameRate == 23.976)
    }

    @Test("rate only on a display in HDR: SDR content asks for the display's HDR mode at its own rate")
    func rateOnlySDRContentOnAnHDRDisplay() {
        #expect(request(.sdr, rate: true, range: false, panel: .hdr10)?.format == .hdr10)
        #expect(request(.sdr, rate: true, range: false, panel: .hdr10)?.frameRate == 23.976)
        #expect(request(.sdr, rate: true, range: false, panel: .dolbyVision)?.format == .dolbyVision)
        #expect(request(.sdr, rate: true, range: false, panel: .dolbyVision)?.frameRate == 23.976)
        #expect(request(.sdr, rate: true, range: false, panel: .hdr10, frameRate: 50)?.frameRate == 50)
    }

    @Test("rate only on a display in HDR: HDR content goes out in its own HDR format")
    func rateOnlyHDRContentOnAnHDRDisplay() {
        #expect(request(.hdr10, rate: true, range: false, panel: .dolbyVision)?.format == .hdr10)
        #expect(request(.dolbyVision, rate: true, range: false, panel: .hdr10)?.format == .dolbyVision)
        #expect(request(.hlg, rate: true, range: false, panel: .hdr10)?.frameRate == 23.976)
    }

    @Test("rate only with no rate to match leaves a display in HDR alone")
    func rateOnlyWithoutARate() {
        #expect(request(.sdr, rate: true, range: false, panel: .hdr10, frameRate: nil) == nil)
        #expect(request(.sdr, rate: true, range: false, panel: .dolbyVision, frameRate: nil) == nil)
    }

    @Test("the display's own format: SDR, the engine's HDR criteria still in force, or its best HDR mode")
    func panelFormat() {
        typealias C = DisplayCriteriaController
        #expect(C.panelFormat(isHDR: false, ownHDRFormat: nil, offersDolbyVision: true) == .sdr)
        #expect(C.panelFormat(isHDR: false, ownHDRFormat: .hdr10, offersDolbyVision: true) == .sdr)
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: nil, offersDolbyVision: true) == .dolbyVision)
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: nil, offersDolbyVision: false) == .hdr10)
        // The display is in its other HDR mode because the engine put it there: ask for that one again.
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: .hdr10, offersDolbyVision: true) == .hdr10)
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: .hlg, offersDolbyVision: true) == .hlg)
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: .dolbyVision, offersDolbyVision: false) == .dolbyVision)
        #expect(C.panelFormat(isHDR: true, ownHDRFormat: .sdr, offersDolbyVision: false) == .hdr10)
    }

    @Test("the content's codec tag rides only with criteria that describe the content")
    func codecTag() {
        typealias C = DisplayCriteriaController
        let dvh1: FourCharCode = 0x64766831
        let avc1: FourCharCode = 0x61766331
        #expect(C.criteriaCodecTag(requested: .dolbyVision, content: .dolbyVision, contentTag: dvh1) == dvh1)
        #expect(C.criteriaCodecTag(requested: .hdr10, content: .hdr10, contentTag: nil) == nil)
        // SDR content on a display kept in HDR: its tag stays out of the HDR criteria.
        #expect(C.criteriaCodecTag(requested: .hdr10, content: .sdr, contentTag: avc1) == nil)
        #expect(C.criteriaCodecTag(requested: .dolbyVision, content: .sdr, contentTag: avc1) == nil)
        // HDR content on a display kept in SDR, and SDR content as it is.
        #expect(C.criteriaCodecTag(requested: .sdr, content: .dolbyVision, contentTag: dvh1) == nil)
        #expect(C.criteriaCodecTag(requested: .sdr, content: .sdr, contentTag: avc1) == nil)
    }

    @Test("criteria for the display's HDR mode are HDR criteria: the load waits for the switch")
    func hdrModeForSDRContentIsAnHDRWrite() {
        typealias C = DisplayCriteriaController
        let target = C.AppliedCriteria(isHDR: true, effectiveRate: 23.976, codecType: 0x64766831, hasExtensions: true)
        guard case .willSwitch = C.applyOutcome(didApply: false, last: nil, target: target) else {
            Issue.record("HDR criteria for SDR content must be treated as a switch"); return
        }
        guard case .unchanged = C.applyOutcome(didApply: true, last: target, target: target) else {
            Issue.record("the same criteria twice must not be written twice"); return
        }
    }

    @Test("neither writes nothing")
    func neither() {
        #expect(request(.hdr10, rate: false, range: false) == nil)
        #expect(request(.sdr, rate: false, range: false, panel: .hdr10) == nil)
        var options = LoadOptions()
        #expect(options.engineWritesDisplayCriteria)
        options.matchesFrameRate = false
        #expect(options.engineWritesDisplayCriteria)
        options.matchesDynamicRange = false
        #expect(!options.engineWritesDisplayCriteria)
        #expect(!options.awaitsInboundCriteriaWrite)
    }
}
