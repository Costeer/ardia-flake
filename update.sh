#!/usr/bin/env bash
# Point sources.json at the latest stable Ardia release.
#
# The hash comes from the release's update manifest, which is only accepted
# with a valid signature from upstream-update-key.pem. That is the key Ardia
# ships for its own updater, so a swapped release asset is rejected here.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

repo=ardia-browser/ardia
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fetch() {
  curl --fail --silent --show-error --location --retry 3 --output "$2" "$1"
}

# releases/latest redirects to the newest release that isn't a prerelease.
latest=$(curl --fail --silent --show-error --retry 3 --output /dev/null \
  --write-out '%{redirect_url}' "https://github.com/$repo/releases/latest")
version=${latest##*/v}
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "unexpected latest release: $latest" >&2
  exit 1
fi

current=$(jq -r .version sources.json)
if [[ $version == "$current" ]]; then
  echo "already at $current"
  exit 0
fi
if [[ $(printf '%s\n' "$current" "$version" | sort -V | tail -n 1) != "$version" ]]; then
  echo "refusing to go back from $current to $version" >&2
  exit 1
fi

manifest=Ardia-$version-linux-update.txt
fetch "https://github.com/$repo/releases/download/v$version/$manifest" "$work/manifest"
fetch "https://github.com/$repo/releases/download/v$version/$manifest.sig" "$work/signature"
openssl pkeyutl -verify -pubin -inkey upstream-update-key.pem -rawin \
  -in "$work/manifest" -sigfile "$work/signature" >&2

# Signed lines: "version <V>" and "tarball <file> <sha256> <size>".
if [[ $(awk '$1 == "version" { print $2 }' "$work/manifest") != "$version" ]]; then
  echo "the signed manifest is for another version" >&2
  exit 1
fi
digest=$(awk -v file="Ardia-$version-linux-x64.tar.xz" \
  '$1 == "tarball" && $2 == file { print $3 }' "$work/manifest")
if [[ ! $digest =~ ^[0-9a-f]{64}$ ]]; then
  echo "the signed manifest has no x64 tarball" >&2
  exit 1
fi

hash=$(nix --extra-experimental-features nix-command \
  hash convert --hash-algo sha256 --to sri "$digest")
jq -n --arg version "$version" --arg hash "$hash" \
  '{ version: $version, hash: $hash }' >sources.json
echo "updated $current -> $version"
