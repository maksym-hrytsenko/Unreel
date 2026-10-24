#!/usr/bin/env bash
# Compiles Shared/ with the lock unit tests and runs them on the Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$(mktemp -d)"
swiftc -O -o "$out/lock-tests" Shared/Platform.swift Shared/FilterSettings.swift Shared/ProtectionLock.swift tools/LockTests/main.swift
"$out/lock-tests"
