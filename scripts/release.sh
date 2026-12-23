#!/bin/bash
# Makes the release files of CheAppleNotesMCP in dist/, from the commit that is checked out.
#
#   scripts/release.sh build       both architectures in one file
#   scripts/release.sh sign        Developer ID and hardened runtime; needs DEVELOPER_ID
#   scripts/release.sh notarize    sends the file to Apple and waits; needs NOTARY_PROFILE
#   scripts/release.sh pack        the .sha256 and the .mcpb, only of a file that Apple has notarized
#   scripts/release.sh all         the four steps, in this order
#
# DEVELOPER_ID    the signing identity, its name or its SHA-1 (security find-identity -v -p codesigning)
# NOTARY_PROFILE  the name of a keychain profile of notarytool (xcrun notarytool store-credentials)
#
# The script publishes nothing. A plain program cannot have a stapled ticket, so
# macOS asks Apple for it when the program is started for the first time.
set -euo pipefail

cd "$(dirname "$0")/.."
NAME=CheAppleNotesMCP
IDENTIFIER=com.checheng.CheAppleNotesMCP
SOURCES=Sources/$NAME
KEY=com.apple.security.automation.apple-events
BINARY=dist/$NAME
PACKAGE=dist/che-apple-notes-mcp.mcpb
# The one tool that is downloaded, in a fixed version. The packages that it needs are the ones of
# this day, so that nothing newer runs unseen in a release.
VALIDATOR=@anthropic-ai/mcpb@2.1.2
VALIDATOR_DAY=2026-12-23

fail() { echo "Error: $*" >&2; exit 1; }
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$2" 2>/dev/null || true; }

need_identity() {
    [ -n "${DEVELOPER_ID:-}" ] || fail "DEVELOPER_ID is not set. It is the signing identity: security find-identity -v -p codesigning"
    grep -qF -- "$DEVELOPER_ID" <<<"$(security find-identity -v -p codesigning)" || fail "the identity in DEVELOPER_ID is not in the keychain"
}

need_profile() {
    [ -n "${NOTARY_PROFILE:-}" ] || fail "NOTARY_PROFILE is not set. It is the name of a keychain profile: xcrun notarytool store-credentials"
}

need_binary() { [ -f "$BINARY" ] || fail "there is no $BINARY; run the step build first"; }

# The version is written in three files that end up in the release.
version() {
    local code info manifest
    code=$(sed -n 's/.*static let current = "\(.*\)".*/\1/p' "$SOURCES/Version.swift")
    info=$(plist CFBundleVersion "$SOURCES/Info.plist")
    manifest=$(/usr/bin/plutil -extract version raw -o - mcpb/manifest.json 2>/dev/null || true)
    [ -n "$code" ] && [ "$code" = "$info" ] && [ "$code" = "$manifest" ] ||
        fail "the versions differ: Version.swift '$code', Info.plist '$info', mcpb/manifest.json '$manifest'"
    echo "$code"
}

check_program() {
    local version arch
    version=$(version)
    [ "$(lipo -archs "$1" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || fail "$1 is not for arm64 and x86_64"
    for arch in arm64 x86_64; do
        [ "$(arch -$arch "$1" --version)" = "$NAME $version" ] ||
            fail "$1 did not run for $arch as version $version (an Apple silicon Mac needs Rosetta for x86_64)"
    done
}

build() {
    local work arch products rpath
    version >/dev/null
    [ -z "$(git status --porcelain --untracked-files=no)" ] || fail "there are changes that are not committed, and the release is built from the commit"
    work=$(mktemp -d)
    # shellcheck disable=SC2064
    trap "rm -rf '$work'" EXIT
    git clone -q --no-hardlinks . "$work/source"
    echo "Building $(git rev-parse --short HEAD) for arm64 and x86_64"
    # Without the flags of the Makefile for a version of the SDK that Swift 6 refuses: the build then ends in an error.
    for arch in arm64 x86_64; do
        (cd "$work/source" && swift build -c release --arch $arch --scratch-path "$work/$arch") >"$work/$arch.log" 2>&1 &
    done
    wait
    products=()
    for arch in arm64 x86_64; do
        # The folder of the products differs between the versions of Swift.
        products+=("$(find "$work/$arch" -name $NAME -type f -perm +111 -not -path '*.dSYM*')")
        [ -f "${products[${#products[@]} - 1]}" ] || { tail -20 "$work/$arch.log" >&2; fail "no program, or more than one, was built for $arch"; }
    done
    lipo -create "${products[@]}" -output "$work/$NAME"
    # Without these two, the program has paths of the Mac that built it.
    strip -S "$work/$NAME"
    for rpath in $(otool -l "$work/$NAME" | grep -A2 LC_RPATH | awk '/path/ { print $2 }' | grep '^/' | grep -v '^/usr/lib/' | sort -u); do
        install_name_tool -delete_rpath "$rpath" "$work/$NAME"
    done
    # Here `-` means every byte of the file, not the standard input. Without it most of the text is not looked at.
    if strings - "$work/$NAME" | grep -E '/(Users|Applications|Library/Developer|Volumes|opt|private|var/folders|tmp)/'; then fail "the program has these paths of this Mac"; fi
    check_program "$work/$NAME"
    mkdir -p dist
    rm -f "$BINARY" "$BINARY.sha256" "$PACKAGE"
    mv "$work/$NAME" "$BINARY"
    echo "Built $BINARY"
}

check_signature() {
    local details
    codesign --verify --strict --all-architectures "$1"
    details=$(codesign -dvv "$1" 2>&1)
    grep -q "^Identifier=$IDENTIFIER\$" <<<"$details" || fail "$1 is not signed as $IDENTIFIER"
    grep -q '^Authority=Developer ID Application' <<<"$details" || fail "$1 is not signed with a Developer ID"
    grep -q 'flags=.*(runtime)' <<<"$details" || fail "$1 does not have the hardened runtime"
    # Without this entitlement macOS refuses the access to Notes and does not ask the user.
    [ "$(codesign -d --entitlements - --xml "$1" 2>/dev/null | /usr/bin/plutil -convert json -o - - 2>/dev/null)" = "{\"$KEY\":true}" ] ||
        fail "$1 does not have the entitlement $KEY and no other one"
}

sign() {
    need_identity
    need_binary
    rm -f "$BINARY.sha256" "$PACKAGE"
    codesign --force --options runtime --timestamp --entitlements "$SOURCES/Entitlements.plist" \
        --identifier "$IDENTIFIER" --sign "$DEVELOPER_ID" "$BINARY"
    check_signature "$BINARY"
    check_program "$BINARY"
    echo "Signed $BINARY"
}

check_notarized() {
    check_signature "$1"
    codesign --verify --strict --all-architectures -R=notarized --check-notarization "$1" || fail "Apple has not notarized $1"
    grep -q '^source=Notarized Developer ID$' <<<"$(spctl -a -vvv -t install "$1" 2>&1)" || fail "macOS does not accept $1 as notarized"
}

notarize() {
    local work
    need_profile
    need_binary
    check_signature "$BINARY"
    work=$(mktemp -d)
    # shellcheck disable=SC2064
    trap "rm -rf '$work'" EXIT
    ditto -c -k "$BINARY" "$work/$NAME.zip"
    xcrun notarytool submit "$work/$NAME.zip" --keychain-profile "$NOTARY_PROFILE" --wait --timeout 30m 2>&1 | tee "$work/log" || true
    grep -qE '^ *status: Accepted' "$work/log" || fail "Apple did not accept the file; when there is an id above, xcrun notarytool log gives the reason"
    check_notarized "$BINARY"
    echo "Notarized $BINARY"
}

pack() {
    local work
    need_binary
    rm -f "$BINARY.sha256" "$PACKAGE"
    check_program "$BINARY"
    check_notarized "$BINARY"
    work=$(mktemp -d)
    # shellcheck disable=SC2064
    trap "rm -rf '$work'" EXIT
    mkdir "$work/server"
    cp "$BINARY" "$work/server/"
    cp mcpb/manifest.json mcpb/PRIVACY.md "$work/"
    # Not with npx, which takes a copy that this Mac has already, with whatever packages below it.
    npm install --prefix "$work/npm" --before="$VALIDATOR_DAY" --ignore-scripts --no-audit --no-fund --loglevel=error "$VALIDATOR" ||
        fail "the tool that checks the manifest could not be installed with npm"
    "$work/npm/node_modules/.bin/mcpb" validate "$work/manifest.json"
    (cd "$work" && zip -qr package.mcpb manifest.json PRIVACY.md server)
    # The hash alone, without the name of the file.
    shasum -a 256 "$BINARY" | awk '{ print $1 }' >"$BINARY.sha256"
    mv "$work/package.mcpb" "$PACKAGE"
    echo "Packed $PACKAGE and $BINARY.sha256"
}

case "${1:-}" in
    build | sign | notarize | pack) [ $# -eq 1 ] || fail "one step at a time"; "$1" ;;
    all) need_identity; need_profile; for step in build sign notarize pack; do scripts/release.sh $step; done ;;
    *) sed -n '2,/^set/p' scripts/release.sh | sed -n 's/^# \{0,1\}//p' >&2; exit 2 ;;
esac
