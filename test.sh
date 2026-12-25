#!/bin/zsh
set -eu
cd "${0:A:h}"
tempdir=$(mktemp -d)
trap 'rm -rf "$tempdir"' EXIT
swiftc Draft.swift Tests.swift -o "$tempdir/tests"
"$tempdir/tests"
