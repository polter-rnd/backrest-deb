#!/bin/sh
# Move the packaging to an upstream release: debian/bump.sh 1.15.0
# Updates the backrest/ submodule, GO_VERSION, go.sum, webui-dist/ and
# debian/changelog, and leaves the result uncommitted for review.
# Needs curl, git, jq, openssl, unzip, xz.
set -eu
cd "$(dirname "$0")/.."

[ $# -eq 1 ] || { echo "usage: $0 <upstream version>" >&2; exit 1; }
version=${1#v}
case "$version" in
	*[!0-9.]*) echo "$version: only stable releases are supported" >&2; exit 1 ;;
esac

git -C backrest fetch --tags origin
git -C backrest checkout -q "v$version"

# Newest stable patch release of the Go minor version upstream asks for.
minor=$(sed -nE 's/^go ([0-9]+\.[0-9]+).*/\1/p' backrest/go.mod)
go=$(curl -fsSL 'https://go.dev/dl/?mode=json&include=all' | jq -r --arg m "go$minor." \
	'[.[] | select(.stable and (.version | startswith($m))) | .version][0] // empty | ltrimstr("go")')
[ -n "$go" ] || { echo "no stable Go $minor release found" >&2; exit 1; }
sed -i "s/^GO_VERSION := .*/GO_VERSION := $go/" debian/rules

debian/update-go-sum.sh
debian/update-webui.sh

if ! head -n 1 debian/changelog | grep -qF "backrest ($version+"; then
	maintainer=$(sed -n 's/^Maintainer: //p' debian/control)
	{
		printf 'backrest (%s+devass1) unstable; urgency=medium\n\n' "$version"
		printf '  * New upstream release.\n\n'
		printf ' -- %s  %s\n\n' "$maintainer" "$(LC_ALL=C date -R)"
		cat debian/changelog
	} > debian/changelog.new
	mv debian/changelog.new debian/changelog
fi

echo "Bumped to $version (Go $go). Review debian/changelog and git diff, then commit."
