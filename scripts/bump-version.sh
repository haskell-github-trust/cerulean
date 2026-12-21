#!/usr/bin/env bash
# Usage: bump-version.sh <semver>   Lockstep PVP version (0.<semver>) in _common.yaml and the cerulean-core pins.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
version="0.$1"
sed -i -E "s/^version:.*/version: $version/" _common.yaml
sed -i -E "s/(cerulean-core == )[0-9.]+/\1$version/" cerulean-*/package.yaml
for p in cerulean-*/; do cp README.md CHANGELOG.md "$p"; done
