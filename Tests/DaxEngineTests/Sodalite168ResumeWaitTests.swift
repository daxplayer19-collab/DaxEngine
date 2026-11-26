import AVFoundation
import Testing
@testable import DaxEngine

/// Sodalite#168: a resume from pause passes through `waitingToPlay` with `evaluatingBufferingRate` for a
/// frame or two. Published as a rebuffer, it flashed a host's spinner and took its chrome down with it.
@Suite("Sodalite#168 native wait: evaluation is not a rebuffer")
struct Sodalite168ResumeWaitTests {

    @Test("A wait evaluating the buffering rate is not a rebuffer")
    func evaluationIsNotRebuffer() {
        #expect(!DaxEngine.nativeWaitIsRebuffer(status: .waitingToPlayAtSpecifiedRate,
                                                   reason: .evaluatingBufferingRate))
    }

    @Test("A wait short of media, or with any other or missing reason, still is")
    func otherWaitsAreRebuffers() {
        #expect(DaxEngine.nativeWaitIsRebuffer(status: .waitingToPlayAtSpecifiedRate,
                                                  reason: .toMinimizeStalls))
        #expect(DaxEngine.nativeWaitIsRebuffer(status: .waitingToPlayAtSpecifiedRate,
                                                  reason: .noItemToPlay))
        #expect(DaxEngine.nativeWaitIsRebuffer(status: .waitingToPlayAtSpecifiedRate, reason: nil))
    }

    @Test("Playing or paused is never a rebuffer, whatever reason is left over")
    func noWaitNoRebuffer() {
        #expect(!DaxEngine.nativeWaitIsRebuffer(status: .playing, reason: .toMinimizeStalls))
        #expect(!DaxEngine.nativeWaitIsRebuffer(status: .paused, reason: .toMinimizeStalls))
    }
}
