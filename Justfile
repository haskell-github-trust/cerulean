#!/usr/bin/env -S just --justfile

# Core first: Hackage needs it before the clients that depend on it
clients := `ls -d cerulean-* | grep -vx cerulean-core | tr '\n' ' '`

default:
    @just --list

# Regenerate every client from the pinned Azure REST API specs
gen:
    schema/refresh.sh

# Build Haddock tarballs for Hackage
docs:
    stack haddock --haddock-for-hackage

[private]
check-token:
    @test -n "${HACKAGE_KEY:-}" || { echo "HACKAGE_KEY is not set" >&2; exit 1; }

# Upload packages and docs as Hackage candidates
candidate: check-token docs
    for p in cerulean-core {{clients}}; do stack upload --candidate --test-tarball "$p"; done
    for p in cerulean-core {{clients}}; do stack upload --candidate --documentation "$p"; done

# Publish packages and docs to Hackage
release: check-token docs
    for p in cerulean-core {{clients}}; do stack upload --test-tarball "$p"; done
    for p in cerulean-core {{clients}}; do stack upload --documentation "$p"; done
