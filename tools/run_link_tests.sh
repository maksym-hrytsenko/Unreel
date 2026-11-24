#!/usr/bin/env bash
# Compiles ShortFormLink with the link tests and checks it against tools/fixtures/links.json.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$(mktemp -d)"
swiftc -O -o "$out/link-tests" Shared/Platform.swift Shared/FilterSettings.swift Shared/ProtectionLock.swift \
  Shared/ShortFormLink.swift tools/LinkTests/main.swift -framework WebKit
"$out/link-tests" tools/fixtures/links.json
