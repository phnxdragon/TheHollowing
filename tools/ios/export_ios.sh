#!/usr/bin/env bash
# iOS export -> Xcode archive -> TestFlight upload. STUB.
# BLOCKED: M0-07 (Apple Developer Program account, owner Brad) and
#          M0-07b / D-25 (Mac build path: Brad's Mac or cloud macOS CI).
# Planned steps (run on macOS with Xcode, Godot 4.7.2-stable + templates):
#   1. godot --headless --export-release "iOS" exports/ios/Hollowing.xcodeproj
#      with team id / bundle id injected from env (IOS_TEAM_ID, IOS_BUNDLE_ID).
#   2. xcodebuild archive -> exports/ios/Hollowing.xcarchive
#   3. xcodebuild -exportArchive (ExportOptions.plist, method app-store)
#   4. xcrun altool / notarytool-era upload with App Store Connect API key from
#      CI secret store (ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8). Never committed.
set -euo pipefail
echo "BLOCKED (owner Brad, need: Apple Developer account M0-07 / Mac build path M0-07b)" >&2
exit 2
