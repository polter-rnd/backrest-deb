#!/bin/sh
# Regenerate the top-level go.sum for the OBS scm-sync build.
#
# OBS (obs-build PBuild/RemoteAssets.pm, golang_parse/golang_fetch) turns every
# go.sum entry into a build-gomodcache/ GOPROXY asset, fetched server-side and
# checked against its h1: hash before the offline build. The top-level go.sum
# is backrest/go.sum (the submodule's, which the build uses unchanged) plus:
#
#   Go toolchain  the golang.org/toolchain modules for amd64 and arm64
#   restic        the github.com/restic/restic module and its own go.sum
#
# `go mod download` verifies both against sum.golang.org. The go used for that
# is checked against the sha256 go.dev publishes.
#
# Run after moving the backrest/ submodule or bumping GO_VERSION in debian/rules.
# Needs curl, jq, unzip.
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)

GO_VERSION=$(sed -n 's/^GO_VERSION := //p' debian/rules)
RESTIC_VERSION=$(sed -n 's/.*RequiredResticVersion = "\(.*\)"/\1/p' \
	backrest/internal/resticinstaller/resticinstaller.go)
[ -n "$RESTIC_VERSION" ] || { echo "RequiredResticVersion not found in backrest/" >&2; exit 1; }
case "$(uname -m)" in
	x86_64) host=amd64 ;;
	aarch64) host=arm64 ;;
	*) echo "unsupported host $(uname -m)" >&2; exit 1 ;;
esac
tmp=$(mktemp -d)
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT
cd "$tmp"

# --- Host go, checked against the sha256 go.dev publishes ---
go=go$GO_VERSION.linux-$host.tar.gz
curl -fsSLO "https://dl.google.com/go/$go"
echo "$(curl -fsSL "https://dl.google.com/go/$go.sha256")  $go" | sha256sum -c -
tar -xzf "$go"

# --- Module hashes, verified by go against sum.golang.org ---
export GOMODCACHE="$tmp/gomodcache" GOTOOLCHAIN=local GOFLAGS=-mod=mod \
	GOPROXY=https://proxy.golang.org GOSUMDB=sum.golang.org
go/bin/go mod download -json \
	"golang.org/toolchain@v0.0.1-go$GO_VERSION.linux-amd64" \
	"golang.org/toolchain@v0.0.1-go$GO_VERSION.linux-arm64" \
	"github.com/restic/restic@v$RESTIC_VERSION" > mods.json || { cat mods.json >&2; exit 1; }
# Each module becomes two go.sum lines: one for its zip, one for its go.mod.
jq -r '"\(.Path) \(.Version) \(.Sum)", "\(.Path) \(.Version)/go.mod \(.GoModSum)"' mods.json > extra.sum

unzip -p "$GOMODCACHE/cache/download/github.com/restic/restic/@v/v$RESTIC_VERSION.zip" \
	"github.com/restic/restic@v$RESTIC_VERSION/go.sum" > restic.sum

cat "$ROOT/backrest/go.sum" extra.sum restic.sum | LC_ALL=C sort -u > "$ROOT/go.sum"
echo "go.sum: $(wc -l < "$ROOT/go.sum") lines"
