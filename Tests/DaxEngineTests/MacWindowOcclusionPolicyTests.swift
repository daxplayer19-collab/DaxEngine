#if os(macOS)
import Testing
@testable import DaxEngine

@Suite("Mac Window Occlusion Policy")
struct MacWindowOcclusionPolicyTests {

    @Test("Quick app switch cancels grace before entering audio-only")
    func quickSwitchCancelsGrace() {
        var policy = MacWindowOcclusionPolicy()
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .armGrace)
        #expect(policy.isGraceArmed)
        #expect(!policy.isAudioOnlyActive)

        #expect(policy.reconcile(isOccluded: false, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .cancelGrace)
        #expect(!policy.isGraceArmed)
        #expect(!policy.isAudioOnlyActive)

        // Late grace expiry after becoming visible must be a no-op.
        #expect(policy.graceExpired(isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .none)
    }

    @Test("Extended occlusion enters audio-only on grace expiry and resumes on visible")
    func extendedOcclusionEntersAndExits() {
        var policy = MacWindowOcclusionPolicy()
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .armGrace)
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .none)

        #expect(policy.graceExpired(isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .enterAudioOnly)
        #expect(policy.isAudioOnlyActive)
        #expect(!policy.isGraceArmed)

        // Repeated occluded checks stay quiet while audio-only is active.
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .none)

        // Pausing while audio-only stays audio-only until window returns.
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: false, hasSoftwareHost: true) == .none)
        #expect(policy.isAudioOnlyActive)

        // Window becomes visible -> exits audio-only immediately.
        #expect(policy.reconcile(isOccluded: false, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .exitAudioOnly)
        #expect(!policy.isAudioOnlyActive)
    }

    @Test("Picture in Picture prevents audio-only and exits it immediately when started")
    func pipKeepsVideoAlive() {
        var policy = MacWindowOcclusionPolicy()
        #expect(policy.reconcile(isOccluded: true, isPiPActive: true, isPlaying: true, hasSoftwareHost: true) == .none)
        #expect(!policy.isGraceArmed)
        #expect(!policy.isAudioOnlyActive)

        // Enter audio-only without PiP, then activate PiP -> immediately exit audio-only.
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .armGrace)
        #expect(policy.graceExpired(isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .enterAudioOnly)
        #expect(policy.reconcile(isOccluded: true, isPiPActive: true, isPlaying: true, hasSoftwareHost: true) == .exitAudioOnly)
        #expect(!policy.isAudioOnlyActive)
    }

    @Test("Native host and paused playback do not arm grace; session reset clears state")
    func nativeHostPausedAndReset() {
        var policy = MacWindowOcclusionPolicy()
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: false) == .none)
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: false, hasSoftwareHost: true) == .none)

        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .armGrace)
        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: false, hasSoftwareHost: true) == .cancelGrace)

        #expect(policy.reconcile(isOccluded: true, isPiPActive: false, isPlaying: true, hasSoftwareHost: true) == .armGrace)
        #expect(policy.sessionReset() == .cancelGrace)
        #expect(!policy.isGraceArmed)
        #expect(!policy.isAudioOnlyActive)
    }

    @MainActor
    @Test("DaxEngine occlusion tracker resets cleanly on stop")
    func engineOcclusionResetOnStop() throws {
        let engine = try DaxEngine()
        engine.macWindowOcclusionGraceSeconds = 0
        engine.reconcileMacWindowOcclusion(occludedOverride: true)
        // Idle engine has no software host so it must not enter audio-only.
        #expect(!engine.macOcclusionTracker.policy.isAudioOnlyActive)
        engine.stop()
        #expect(!engine.macOcclusionTracker.policy.isGraceArmed)
        #expect(!engine.macOcclusionTracker.policy.isAudioOnlyActive)
    }
}
#endif
