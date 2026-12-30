#!/usr/bin/env bash
# Renders the overlay card to docs/*.png for the README. No permissions needed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
out="$(mktemp -d)"
xcrun swiftc -parse-as-library -o "$out/screenshot" \
  app/Sources/Model/Guidance.swift app/Sources/Overlay/OverlayView.swift tools/screenshot.swift
"$out/screenshot"
