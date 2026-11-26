import Foundation
import CoreGraphics
import Testing
@testable import DaxEngine

/// AE#929: a bitmap channel keeps its decoded RGBA sized by the host's declared subtitle offset
/// reach instead of a fixed 60 s on each side. On the reporter's dense PGS title the fixed floor
/// and lead held 360 images that a PNG-backed history kept 110 MB smaller, while the host applies
/// no offset at all.
@MainActor
struct Issue929OffsetReachTests {

    private func track(id: Int, codec: String) -> TrackInfo {
        TrackInfo(id: id, name: codec, codec: codec, language: nil, isDefault: false)
    }

    @Test("the default reach keeps the floor and lead that shipped with AE#879")
    func defaultUnchanged() throws {
        let engine = try DaxEngine()
        #expect(engine.maximumSubtitleOffsetSeconds == DaxEngine.subtitleCueBitmapFloorSeconds)
        #expect(DaxEngine.bitmapCueFloorSeconds(offsetReach: engine.bitmapSubtitleHistoryReach) == 60)
        #expect(DaxEngine.subtitleDrainLead(isBitmap: true, offsetReach: engine.subtitleAdvanceReach)
                == DaxEngine.subtitleDrainLeadSeconds)
    }

    @Test("no offset shrinks both bitmap edges to the minimum, never below it")
    func zeroReachUsesMinimum() {
        #expect(DaxEngine.bitmapCueFloorSeconds(offsetReach: 0) == 15)
        #expect(DaxEngine.subtitleDrainLead(isBitmap: true, offsetReach: 0) == 15)
        #expect(DaxEngine.bitmapCueFloorSeconds(offsetReach: 10) == 15)
        #expect(DaxEngine.subtitleDrainLead(isBitmap: true, offsetReach: 30) == 30)
    }

    @Test("a reach past the drain lead extends the floor but not the lead")
    func largeReach() {
        #expect(DaxEngine.bitmapCueFloorSeconds(offsetReach: 120) == 120)
        #expect(DaxEngine.subtitleDrainLead(isBitmap: true, offsetReach: 120)
                == DaxEngine.subtitleDrainLeadSeconds)
    }

    @Test("a text channel keeps the full lead whatever the reach")
    func textUnaffected() throws {
        #expect(DaxEngine.subtitleDrainLead(isBitmap: false, offsetReach: 0)
                == DaxEngine.subtitleDrainLeadSeconds)
        let engine = try DaxEngine()
        engine.maximumSubtitleOffsetSeconds = 0
        engine.subtitleTracks = [track(id: 3, codec: "subrip"), track(id: 4, codec: "hdmv_pgs_subtitle")]
        #expect(engine.subtitleDrainLead(for: .primary, streamIndex: 3) == DaxEngine.subtitleDrainLeadSeconds)
        #expect(engine.subtitleDrainLead(for: .primary, streamIndex: 4) == 15)
    }

    @Test("the software PiP delay is covered even when the host declared less")
    func softwareDelayWidensReach() throws {
        let engine = try DaxEngine()
        engine.maximumSubtitleOffsetSeconds = 0
        engine.setSoftwareSubtitleDelay(-25)
        #expect(engine.subtitleAdvanceReach == 25)
        #expect(engine.bitmapSubtitleHistoryReach == 0)
        engine.setSoftwareSubtitleDelay(25)
        #expect(engine.bitmapSubtitleHistoryReach == 25)
        #expect(engine.subtitleAdvanceReach == 0)
    }

    @Test("negative and non-finite reaches are ignored")
    func invalidIgnored() throws {
        let engine = try DaxEngine()
        engine.maximumSubtitleOffsetSeconds = 5
        engine.maximumSubtitleOffsetSeconds = -1
        engine.maximumSubtitleOffsetSeconds = .nan
        engine.maximumSubtitleOffsetSeconds = .infinity
        #expect(engine.maximumSubtitleOffsetSeconds == 5)
    }

    @Test("only a declared reach gives up the bitmap history behind the floor")
    func declaredReachDropsHistory() throws {
        let engine = try DaxEngine()
        #expect(engine.bitmapCueHistoryByteBudget == DaxEngine.subtitleCueBitmapByteBudget)
        engine.maximumSubtitleOffsetSeconds = -1
        #expect(engine.bitmapCueHistoryByteBudget == DaxEngine.subtitleCueBitmapByteBudget)
        engine.maximumSubtitleOffsetSeconds = DaxEngine.subtitleCueBitmapFloorSeconds
        #expect(engine.bitmapCueHistoryByteBudget == 0)
    }

    @Test("with no history budget every cue behind the floor goes and the floor stays")
    func zeroBudgetKeepsOnlyFloor() {
        let ctx = CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 16,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = SubtitleImage(cgImage: ctx.makeImage()!, position: .zero)
        var cues = stride(from: 0.0, to: 120, by: 3).enumerated().map {
            SubtitleCue(id: $0.offset, startTime: $0.element, endTime: $0.element + 2, body: .image(image))
        }
        let playhead = 100.0
        let floor = playhead - DaxEngine.bitmapCueFloorSeconds(offsetReach: 0)
        #expect(DaxEngine.pruneCues(&cues, toBitmapBytes: 0, endedBefore: floor))
        #expect(cues.allSatisfy { $0.endTime >= floor })
        #expect(cues.contains { $0.startTime <= playhead && $0.endTime >= floor })
        #expect(cues.contains { $0.startTime > playhead })
    }

    @Test("a reach shrunk mid-session leaves the cursor's decoded lead alone until playback reaches it")
    func shrinkIsIdleNotReset() {
        let cursor = SubtitleDrainCursor(lastDecodedPts: 160, lastPlayhead: 100)
        let plan = SubtitleOverlayDrainer.drainPlan(
            cursor: cursor, playhead: 100.5,
            lead: DaxEngine.subtitleDrainLead(isBitmap: true, offsetReach: 0),
            backscan: DaxEngine.subtitleDrainBackscanSeconds,
            jumpThreshold: DaxEngine.subtitleDrainJumpThresholdSeconds)
        #expect(plan == .idle)
    }
}
