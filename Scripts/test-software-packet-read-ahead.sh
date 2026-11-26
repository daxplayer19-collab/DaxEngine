#!/bin/bash
set -euo pipefail
TASK_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TASK_TMP=$(mktemp -d "${TMPDIR:-/tmp}/daxengine-packet-read-ahead.XXXXXX")
trap 'rm -f "$TASK_TMP/check"; rmdir "$TASK_TMP"' EXIT
# Pure Foundation concurrency/data test; no macOS/iOS application target is built. The three
# Diagnostics files are the real ones, not stubs: the read-ahead logs its QoS transitions (AE#519),
# and a standalone build that shimmed those would compile a different file from the one it claims to
# cover. Each is self-contained (Foundation / os / Darwin), so the list stays cheap. A new dependency
# in the file under test lands here as a link error, which is the whole point of a separate build.
xcrun swiftc \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwareStoredPacket.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwarePacketCoverage.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwareAudioPacketCoverage.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwareVideoPacketCoverage.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwarePacketDiskFIFO.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Video/SessionDirectoryLiveness.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwarePacketStore.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/SoftwarePacketReadAhead.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Native/LiveTimelineFold.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Diagnostics/EngineLog.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Diagnostics/LogRedaction.swift" \
  "$TASK_ROOT/Sources/DaxEngine/Diagnostics/QoSClassName.swift" \
  "$TASK_ROOT/Scripts/tests/SoftwarePacketReadAheadStandalone.swift" -o "$TASK_TMP/check"
"$TASK_TMP/check"
