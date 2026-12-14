# Notice

DaxEngine is a modified copy of **AetherEngine 7.83.0**.

- Original work: AetherEngine, Copyright (C) 2026 Vincent Herbst, https://github.com/superuser404notfound/AetherEngine
- License: GNU Lesser General Public License, version 3, with the App Store / DRM exception. The full original text is in [LICENSE](LICENSE) and is unchanged.
- This copy: https://github.com/daxplayer19-collab/DaxEngine, kept for the Cobalt app. The complete source of this modified version is this repository.

## Changes in this copy

- **2026-11-26:** frozen at upstream 7.75.0, renamed to DaxEngine, with its libraries (FFmpegBuild, LibDovi, LibTrueHD, SMBClient) pinned to exact versions in our own copies.
- **2026-12-04 to 2026-12-05:** separate Match Frame Rate and Match Dynamic Range options (`LoadOptions.matchesFrameRate`, `LoadOptions.matchesDynamicRange`) on tvOS, plus plain display log wording.
- **2026-12-08 to 2026-12-09:** merged upstream 7.76.0 (binaural spatial headphones, progressive VOD segments, chroma siting) and plain wording on internal binaural log lines.
- **2026-12-11:** merged upstream 7.82.0 (FFmpeg n9.1 via FFmpegBuild 4.1.1-dax.1, LibTrueHD 3.2.1-dax.1, EWA Lanczos upscaling, Picture Fill/Fit, Atmos/wide PCM heights under audio shaping, silent JOC fallback, HDR10+ strip, live startup and scrub thumbnail speedups), keeping Cobalt's separate Match Frame Rate / Match Dynamic Range options and clean internal log wording.

- **2026-12-14:** merged upstream 7.83.0 (FFmpegBuild 4.1.3-dax.1 with LGPL ac3dsp NEON and dec3 addbsi length guard, 10-bit AV1 simulator staging copy, 60 fps drift grid fix, SD Lanczos-3 upscaling without MetalFX, hardware H.264/HEVC decode under upscaling, live codec switch, faster VOD starts/seeks and remote Matroska resume), preserving Cobalt's separate Match Frame Rate / Match Dynamic Range options, ST 2094-40 `DolbyVisionHandling.baseLayerOnlyWhenHDR10Plus`, and clean internal log wording.

The LICENSE file and every third-party copyright notice in the sources are kept as they were.
