<h1 align="center">DaxEngine</h1>

<p align="center">
  <b>A media player engine for Apple platforms.</b><br>
  FFmpeg demuxes. VideoToolbox decodes. AVPlayer handles Dolby Atmos.<br>
  Video, live TV with DVR timeshift, or a lean audio-only path with system Now-Playing. You ship the UI.
</p>

> **Modified copy.** DaxEngine is a frozen, modified copy of AetherEngine 7.75.0 by Vincent Herbst, kept for Dax Connect. See [NOTICE.md](NOTICE.md).
> Changed on 2026-11-26: the package, modules, public types, command-line tool, file names and docs were renamed to DaxEngine, and its libraries are pinned to our own frozen copies. Playback code is unchanged.
> The license is unchanged: [LGPL-3.0 with an App Store exception](LICENSE).

---

## What it is

DaxEngine is a video and audio player engine for iOS, tvOS, macOS and visionOS. It plays almost any file or stream and keeps Apple's own HDR, Dolby Vision and Dolby Atmos handling intact.

- **FFmpeg** opens the file. **VideoToolbox** decodes in hardware. **AVPlayer** presents the picture and passes Dolby Atmos through.
- Formats Apple cannot decode go to the engine's own software decoder (dav1d, libavcodec).
- You get one view and a few `async` methods. You build the controls.

## Highlights

- **Plays nearly everything:** MKV, MP4, WebM, MPEG-TS, AVI, WMV, DVD and Blu-ray ISOs and folders, on-demand MPEG-DASH, and every codec FFmpeg knows. [Full list](docs/features.md)
- **HDR done right:** HDR10, HDR10+, HLG, and Dolby Vision Profiles 5, 7, 8, 20 (3D) and AV1 Profile 10. On Apple TV the TV really switches into the matching HDR mode.
- **Dolby Atmos:** E-AC-3 Atmos is passed through untouched, to HDMI receivers and to AirPods with spatial audio.
- **Lossless height channels from TrueHD and DTS:X** (the overhead speakers of a Blu-ray Atmos or DTS:X mix), as an optional component.
- **Audio shaping:** dialogue lift, night mode and a loudness target for quiet films, all opt-in.
- **Upscaling:** low-resolution SDR video scaled up to the display, with a line-art scaler for animation, and Lanczos-3 for 1080p, opt-in.
- **Tone mapping:** HDR10 titles brighter than the display mapped down to its peak by the engine instead of the TV, opt-in.
- **Subtitles of every kind:** text, ASS, PGS, DVB, DVD, teletext, closed captions, external files, and subtitles that survive Picture in Picture and AirPlay.
- **Live TV:** the engine reads live HLS itself, with DVR timeshift (pause and rewind live TV), recording over the same connection, and recovery when a channel breaks.
- **Any source:** URLs, your own byte reader (`IOReader`), and SMB shares.
- **No UI, no analytics, no surprises.** Nothing leaves the device.

## Quick start

Add the package:

```swift
.package(url: "https://github.com/daxplayer19-collab/DaxEngine", from: "7.75.0")
```

Play a video:

```swift
import DaxEngine
import SwiftUI

struct PlayerView: View {
    // Create the engine once with `try DaxEngine()` and keep it for the app's lifetime.
    let engine: DaxEngine
    let url: URL

    var body: some View {
        DaxPlayerSurface(engine: engine)
            .task {
                do {
                    try await engine.load(url: url)   // starts playing on its own
                } catch {
                    print("Load failed: \(error)")
                }
            }
    }
}
```

Read the state from the published properties (`engine.$state`, `engine.clock.$currentTime`, `engine.audioTracks`, `engine.$subtitleCues`, ...). The [host guide](docs/guide.md) walks through everything a real player needs, and [`Examples/MinimalPlayer`](Examples/MinimalPlayer/MinimalPlayerApp.swift) is a complete single-file player to copy.

**On tvOS**, read [tvOS host setup](docs/guide.md#tvos-host-setup) before you ship HDR content.

## Documentation

| Document | What is in it |
| --- | --- |
| [Installation](docs/installation.md) | Adding the package, requirements, optional components, FFmpeg next to other players, versioning |
| [Host guide](docs/guide.md) | Building a player: loading, state, tracks, subtitles, live TV, tvOS setup, logging |
| [Features](docs/features.md) | What the engine plays and does, area by area |
| [API reference](docs/api.md) | Every public API, and the contracts your app has to answer |
| [Formats](docs/formats.md) | Codecs, containers, HDR, audio, subtitles, discs, known limits, in depth |
| [Architecture](docs/architecture.md) | How the playback pipelines fit together |
| [Native path](docs/architecture-native.md) | The native (AVPlayer) path in depth |
| [Software path](docs/architecture-software.md) | The software path in depth |
| [Source map](docs/source-map.md) | Which source file does what |
| [Measurements](docs/measurements.md) | Measurements and the evidence behind design decisions |
| [Dolby Vision FEL](docs/dolby-vision-fel.md) | How Profile 7 FEL is played |
| [daxctl](docs/cli.md) | The command-line tool that runs the real engine on a Mac |
| [How it compares](docs/comparison.md) | DaxEngine next to AVPlayer, KSPlayer, VLCKit and libmpv, with measurements |
| [Licensing](docs/licensing.md) | What you need to do to ship the engine and its dependencies |
| [Changelog](CHANGELOG.md) | Every release |

## Requirements

iOS 18, tvOS 18, macOS 15 and visionOS 1, built with Xcode 27 (Swift 6.4). Toolchains, CI and older OS versions: [Installation › Requirements](docs/installation.md#requirements).

## Optional components

Five components are only built when you turn on their package trait (a build switch you set on the package dependency):

- height channels from TrueHD (`TrueHDObjectAudio`) and DTS:X (`DTSXObjectAudio`)
- the Dolby Vision FEL curve fold (`DolbyVisionFelCurves`) and the FEL dual-layer composer (`DualLayerDolbyVision`), two ways to play Profile 7 Blu-ray sources
- Dolby Vision stills (`DolbyVisionStillReshaping`)

They may need third-party patent licences. How to turn them on and which FEL option to choose: [Installation › Optional components](docs/installation.md#optional-components).

## How it compares

DaxEngine combines the strengths of both usual choices. AVPlayer has the best OS integration but plays only Apple's formats. VLCKit and libmpv play everything but bypass Apple's Dolby Vision, Atmos and HDR handling. Feature table and power, CPU and memory measurements: [How it compares](docs/comparison.md).

## Stability and versioning

DaxEngine follows [Semantic Versioning](https://semver.org). Every `public` declaration in `Sources/DaxEngine/` is part of the contract: a major version breaks it, a minor version adds to it, a patch fixes bugs. Details: [Installation › Stability and versioning](docs/installation.md#stability-and-versioning).

## License

[LGPL-3.0 with an App Store exception](LICENSE): you can ship the engine in App Store apps, and changes to the engine itself stay LGPL. FFmpeg and the other dependencies keep their own licences. What you need to do: [Licensing](docs/licensing.md).

## Credits

DaxEngine is based on AetherEngine by Vincent Herbst. Original copyright and license: [LICENSE](LICENSE). What changed in this copy: [NOTICE.md](NOTICE.md).
