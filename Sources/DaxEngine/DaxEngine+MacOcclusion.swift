#if os(macOS)
import AppKit
import Foundation

/// Pure transition policy for skipping software video decode/render on macOS when the player
/// window is minimized, hidden, or completely occluded (and Picture in Picture is not active).
///
/// Uses a short grace delay (default 4 s) so brief app switches (`Cmd+Tab`) never drop video,
/// while extended background/minimized playback keeps audio running and frees GPU/CPU.
public struct MacWindowOcclusionPolicy: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case none
        case armGrace
        case cancelGrace
        case enterAudioOnly
        case exitAudioOnly
    }

    public private(set) var isOccluded = false
    public private(set) var isGraceArmed = false
    public private(set) var isAudioOnlyActive = false

    public init() {}

    public mutating func reconcile(
        isOccluded: Bool,
        isPiPActive: Bool,
        isPlaying: Bool,
        hasSoftwareHost: Bool
    ) -> Action {
        let effectiveOccluded = isOccluded && !isPiPActive
        self.isOccluded = effectiveOccluded

        if !effectiveOccluded {
            if isAudioOnlyActive {
                isAudioOnlyActive = false
                isGraceArmed = false
                return .exitAudioOnly
            }
            if isGraceArmed {
                isGraceArmed = false
                return .cancelGrace
            }
            return .none
        }

        guard hasSoftwareHost else {
            isAudioOnlyActive = false
            if isGraceArmed {
                isGraceArmed = false
                return .cancelGrace
            }
            return .none
        }

        if isAudioOnlyActive {
            return .none
        }

        if isPlaying {
            if !isGraceArmed {
                isGraceArmed = true
                return .armGrace
            }
            return .none
        } else {
            if isGraceArmed {
                isGraceArmed = false
                return .cancelGrace
            }
            return .none
        }
    }

    public mutating func graceExpired(
        isPiPActive: Bool,
        isPlaying: Bool,
        hasSoftwareHost: Bool
    ) -> Action {
        guard isGraceArmed else { return .none }
        isGraceArmed = false
        guard isOccluded, !isPiPActive, isPlaying, hasSoftwareHost else { return .none }
        isAudioOnlyActive = true
        return .enterAudioOnly
    }

    public mutating func sessionReset() -> Action {
        let hadGrace = isGraceArmed
        isGraceArmed = false
        isAudioOnlyActive = false
        return hadGrace ? .cancelGrace : .none
    }
}

/// Owns macOS window/app occlusion notification tokens and the grace timer so `DaxEngine`'s
/// MainActor deinit never touches non-Sendable observer handles under Swift 6.
final class MacWindowOcclusionTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var appTokens: [NSObjectProtocol] = []
    private var windowTokens: [NSObjectProtocol] = []
    private var graceTask: Task<Void, Never>?

    @MainActor weak var observedWindow: NSWindow?
    @MainActor var policy = MacWindowOcclusionPolicy()

    func setAppTokens(_ tokens: [NSObjectProtocol]) {
        lock.lock()
        let old = appTokens
        appTokens = tokens
        lock.unlock()
        for token in old { NotificationCenter.default.removeObserver(token) }
    }

    func setWindowTokens(_ tokens: [NSObjectProtocol]) {
        lock.lock()
        let old = windowTokens
        windowTokens = tokens
        lock.unlock()
        for token in old { NotificationCenter.default.removeObserver(token) }
    }

    func setGraceTask(_ task: Task<Void, Never>?) {
        lock.lock()
        let old = graceTask
        graceTask = task
        lock.unlock()
        old?.cancel()
    }

    func cancelGraceTask() {
        setGraceTask(nil)
    }

    deinit {
        lock.lock()
        let task = graceTask
        let allTokens = appTokens + windowTokens
        graceTask = nil
        appTokens = []
        windowTokens = []
        lock.unlock()
        task?.cancel()
        for token in allTokens { NotificationCenter.default.removeObserver(token) }
    }
}

extension DaxEngine {
    /// Installs process-wide macOS hide/unhide observers once at engine init.
    func setupMacOcclusionObservers() {
        let nc = NotificationCenter.default
        let hideToken = nc.addObserver(
            forName: NSApplication.didHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reconcileMacWindowOcclusion() }
        }
        let unhideToken = nc.addObserver(
            forName: NSApplication.didUnhideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reconcileMacWindowOcclusion() }
        }
        macOcclusionTracker.setAppTokens([hideToken, unhideToken])
    }

    /// Re-attaches `NSWindow` occlusion/miniaturize observers whenever the bound view or its
    /// window changes (e.g. full-screen switch, Mini Player handoff, or bind/unbind).
    func refreshMacWindowOcclusionObservation() {
        let window = boundView?.window
        if macOcclusionTracker.observedWindow !== window {
            macOcclusionTracker.observedWindow = window
            if let window {
                let nc = NotificationCenter.default
                let names: [Notification.Name] = [
                    NSWindow.didChangeOcclusionStateNotification,
                    NSWindow.didMiniaturizeNotification,
                    NSWindow.didDeminiaturizeNotification,
                ]
                let tokens = names.map { name in
                    nc.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                        Task { @MainActor [weak self] in self?.reconcileMacWindowOcclusion() }
                    }
                }
                macOcclusionTracker.setWindowTokens(tokens)
            } else {
                macOcclusionTracker.setWindowTokens([])
            }
        }
        reconcileMacWindowOcclusion()
    }

    /// True when the app is hidden or the bound player window is minimized/fully occluded.
    /// A temporarily detached view (`window == nil`) is not treated as occluded unless the app
    /// itself is hidden, preventing flicker during SwiftUI view swaps (e.g. Mini Player / Full Screen).
    var isMacPlayerWindowOccluded: Bool {
        if NSApp?.isHidden == true { return true }
        guard let window = boundView?.window else { return false }
        if window.isMiniaturized { return true }
        return !window.occlusionState.contains(.visible)
    }

    /// Re-evaluates macOS hidden-window video skip against current visibility, PiP, and playback state.
    func reconcileMacWindowOcclusion(occludedOverride: Bool? = nil) {
        let occluded = occludedOverride ?? isMacPlayerWindowOccluded
        let action = macOcclusionTracker.policy.reconcile(
            isOccluded: occluded,
            isPiPActive: pictureInPictureActive,
            isPlaying: state == .playing,
            hasSoftwareHost: softwareHost != nil
        )
        applyMacOcclusionAction(action)
    }

    func resetMacWindowOcclusionForSessionEnd() {
        let action = macOcclusionTracker.policy.sessionReset()
        applyMacOcclusionAction(action)
    }

    private func applyMacOcclusionAction(_ action: MacWindowOcclusionPolicy.Action) {
        switch action {
        case .none:
            return
        case .cancelGrace:
            macOcclusionTracker.cancelGraceTask()
        case .armGrace:
            let delay = max(0, macWindowOcclusionGraceSeconds)
            if delay == 0 {
                let next = macOcclusionTracker.policy.graceExpired(
                    isPiPActive: pictureInPictureActive,
                    isPlaying: state == .playing,
                    hasSoftwareHost: softwareHost != nil
                )
                applyMacOcclusionAction(next)
                return
            }
            let task = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled, let self else { return }
                let next = self.macOcclusionTracker.policy.graceExpired(
                    isPiPActive: self.pictureInPictureActive,
                    isPlaying: self.state == .playing,
                    hasSoftwareHost: self.softwareHost != nil
                )
                self.applyMacOcclusionAction(next)
            }
            macOcclusionTracker.setGraceTask(task)
        case .enterAudioOnly:
            macOcclusionTracker.cancelGraceTask()
            EngineLog.emit(
                "[DaxEngine] macOS window occluded: pausing software video decode while audio keeps playing",
                category: .engine
            )
            softwareHost?.noteAppInBackground(true)
            softwareHost?.enterBackgroundAudioOnly()
        case .exitAudioOnly:
            macOcclusionTracker.cancelGraceTask()
            EngineLog.emit(
                "[DaxEngine] macOS window visible: resuming software video decode",
                category: .engine
            )
            softwareHost?.noteAppInBackground(false)
            softwareHost?.exitBackgroundAudioOnly()
        }
    }
}
#endif
