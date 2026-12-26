#!/usr/bin/env bash
# Fetch the official PEP 730 Python iOS XCFramework for the M0 CPython spike
# (DESIGN §3.1 D13–D14, §6.7; docs.python.org/3.14/using/ios.html §7.2.2).
#
# python.org publishes the iOS support builds on its FTP site (listed at
# python.org/downloads/ios/). The spike pins one build and verifies its
# sha256 on every fetch, so CI and every dev machine get byte-identical bits;
# the framework itself (~100 MB unpacked) is NEVER committed — Vendor/ is
# gitignored, and the app's build reads it from there (project.yml's
# PythonSpike target Embed & Signs it).
#
# The pin: 3.15.3 is the newest stable official PEP 730 build. python.org
# publishes no iOS XCFramework for any 3.14.x (the 3.14 documentation
# describes the platform, but the prebuilt iOS support starts at 3.15.0b1);
# the web's Pyodide is 3.14, and the engine is plain Python — the spike's
# own transcript (Task 3) is the witness that 3.15 runs it unchanged.
#
# Usage: bash tools/ios/fetch_python.sh
# Idempotent: a verified marker matching the pin skips the download.

set -euo pipefail

PYTHON_VERSION="3.15.3"
URL="https://www.python.org/ftp/python/${PYTHON_VERSION}/python-${PYTHON_VERSION}-iOS-XCframework.tar.gz"
# Recorded from the official HTTPS download (python.org serves .sig/.sigstore
# for this file alongside it); pinned here so a moved or corrupted download
# fails loudly instead of building a different Python.
SHA256="0b397be1701f9a82169a0105fb726ec094b42cf0c8e8e53a0a23eb459481278e"

# The repo root: this script lives at tools/ios/, two levels down.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VENDOR="$ROOT/Vendor/Python"
FRAMEWORK="$VENDOR/Python.xcframework"
MARKER="$VENDOR/.fetched-sha256"

if [ -f "$MARKER" ] && [ "$(cat "$MARKER")" = "$SHA256" ] && [ -d "$FRAMEWORK" ]; then
    echo "fetch_python: Python ${PYTHON_VERSION} iOS XCFramework already fetched and verified (${SHA256:0:16}…)"
    exit 0
fi

mkdir -p "$VENDOR"
TMP="$(mktemp "${TMPDIR:-/tmp}/python-ios-XXXXXX.tar.gz")"
trap 'rm -f "$TMP"' EXIT

echo "fetch_python: downloading ${URL}"
curl -fL --retry 3 --proto '=https' -o "$TMP" "$URL"

echo "fetch_python: verifying sha256"
ACTUAL="$(shasum -a 256 "$TMP" | awk '{print $1}')"
if [ "$ACTUAL" != "$SHA256" ]; then
    echo "fetch_python: error: sha256 mismatch — expected ${SHA256}, got ${ACTUAL}" >&2
    exit 1
fi

echo "fetch_python: extracting to $VENDOR"
rm -rf "$FRAMEWORK"
tar -xzf "$TMP" -C "$VENDOR"
# The tarball also carries CPython's own iOS testbed project; the spike does
# not need it (the official guide's steps are what project.yml carries).
rm -rf "$VENDOR/testbed"

printf '%s' "$SHA256" >"$MARKER"
echo "fetch_python: done — $FRAMEWORK (sha256 ${SHA256:0:16}… verified)"