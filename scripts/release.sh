#!/bin/zsh
# Builds, signs, notarizes and publishes a Copia release.
#
# Usage: scripts/release.sh <version>      e.g. scripts/release.sh 1.0.0
#
# What it does:
#   0. Refuses to run without the version's English and Turkish notes in
#      Copia/Resources/WhatsNew.json (owner-approved; see CLAUDE.md "Releases").
#   1. Archives Copia (Release) with the given marketing version and a build
#      number equal to the commit count, and exports it signed with Developer ID.
#   2. Notarizes the app with notarytool and staples the ticket.
#   3. Zips it, signs the zip for Sparkle (EdDSA) and adds an <item> to
#      appcast.xml in the releases repository checkout.
#   4. Creates the GitHub release with the zip in the releases repository,
#      pushes appcast.xml (served by GitHub Pages), and tags this repository.
#
# One-time setup (done by the owner, never by scripts or agents):
#   - Xcode signed in to the developer account (Settings › Accounts). Export uses
#     Apple's cloud-managed Developer ID certificate (-allowProvisioningUpdates),
#     so no local Developer ID certificate is required.
#   - `xcrun notarytool store-credentials copia-notary ...` (app-specific password).
#   - Sparkle's EdDSA key: `generate_keys` (private key stays in the keychain).
#   - A checkout of the public releases repository at $COPIA_RELEASES_DIR
#     (default ../Copia-releases) with GitHub Pages enabled on its main branch.
set -euo pipefail

VERSION="${1:?usage: scripts/release.sh <version, e.g. 1.0.0>}"
[[ "$VERSION" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || { echo "Version must look like 1.2.3" >&2; exit 1; }

ROOT="${0:A:h:h}"
RELEASES_REPO="bayramerenn/Copia-releases"
RELEASES_DIR="${COPIA_RELEASES_DIR:-$ROOT/../Copia-releases}"
NOTARY_PROFILE="${COPIA_NOTARY_PROFILE:-copia-notary}"
TAG="v$VERSION"
WORK="$(mktemp -d)/copia-release"
ZIP_NAME="Copia-$VERSION.zip"

cd "$ROOT"
[[ -z "$(git status --porcelain)" ]] || { echo "Working tree is not clean; commit first." >&2; exit 1; }
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && { echo "Tag $TAG already exists." >&2; exit 1; }
[[ -f "$RELEASES_DIR/appcast.xml" ]] || { echo "No appcast.xml in $RELEASES_DIR" >&2; exit 1; }
BUILD="$(git rev-list --count HEAD)"

# Every release needs user-facing notes in English and Turkish, approved by the
# owner, in the app's WhatsNew.json (shown once after the update, and used as
# the release notes here).
NOTES_EN="$(python3 - "$ROOT/Copia/Resources/WhatsNew.json" "$VERSION" en <<'PY'
import json, sys
path, version, lang = sys.argv[1:]
lines = json.load(open(path)).get(version, {}).get(lang) or []
print("\n".join(line.strip() for line in lines if line.strip()))
PY
)"
NOTES_TR="$(python3 - "$ROOT/Copia/Resources/WhatsNew.json" "$VERSION" tr <<'PY'
import json, sys
path, version, lang = sys.argv[1:]
lines = json.load(open(path)).get(version, {}).get(lang) or []
print("\n".join(line.strip() for line in lines if line.strip()))
PY
)"
[[ -n "$NOTES_EN" && -n "$NOTES_TR" ]] || {
  echo "No English and Turkish notes for $VERSION in Copia/Resources/WhatsNew.json; write them and get the owner's approval first." >&2
  exit 1
}
echo "Releasing Copia $VERSION (build $BUILD)"

echo "== Archive"
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Release \
  -archivePath "$WORK/Copia.xcarchive" -derivedDataPath "$WORK/dd" \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD" \
  -allowProvisioningUpdates archive -quiet

echo "== Export (Developer ID)"
xcodebuild -exportArchive -archivePath "$WORK/Copia.xcarchive" \
  -exportOptionsPlist "$ROOT/scripts/ExportOptions.plist" -exportPath "$WORK/export" -allowProvisioningUpdates -quiet
APP="$WORK/export/Copia.app"
codesign --verify --deep --strict "$APP"
# A build without Sparkle's public key can never update itself; refuse to ship it.
[[ -n "$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$APP/Contents/Info.plist" 2>/dev/null)" ]] \
  || { echo "SUPublicEDKey is empty: set SPARKLE_PUBLIC_ED_KEY in the project first." >&2; exit 1; }

echo "== Notarize"
ditto -c -k --keepParent "$APP" "$WORK/notarize.zip"
xcrun notarytool submit "$WORK/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
spctl --assess --type execute "$APP"

echo "== Zip and sign for Sparkle"
ditto -c -k --keepParent "$APP" "$WORK/$ZIP_NAME"
SIGN_UPDATE="$(find "$WORK/dd/SourcePackages/artifacts" -path '*Sparkle*/bin/sign_update' -type f | head -1)"
[[ -x "$SIGN_UPDATE" ]] || { echo "sign_update not found in Sparkle's package artifacts" >&2; exit 1; }
SIGNATURE_ATTRS="$("$SIGN_UPDATE" "$WORK/$ZIP_NAME")"   # sparkle:edSignature="..." length="..."
URL="https://github.com/$RELEASES_REPO/releases/download/$TAG/$ZIP_NAME"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$APP/Contents/Info.plist")"

echo "== Update appcast"
# Release notes: the English lines from WhatsNew.json, inline in the appcast.
NOTES="$NOTES_EN"
python3 - "$RELEASES_DIR/appcast.xml" "$VERSION" "$BUILD" "$URL" "$SIGNATURE_ATTRS" "$MIN_OS" "$NOTES" <<'PY'
import sys, email.utils, html
path, version, build, url, sig, min_os, notes = sys.argv[1:]
notes_html = "<ul>" + "".join(f"<li>{html.escape(line)}</li>" for line in notes.splitlines() if line.strip()) + "</ul>"
item = f"""    <item>
      <title>Copia {version}</title>
      <pubDate>{email.utils.formatdate(usegmt=True)}</pubDate>
      <sparkle:version>{build}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{min_os}</sparkle:minimumSystemVersion>
      <description><![CDATA[{notes_html}]]></description>
      <enclosure url="{url}" {sig} type="application/octet-stream"/>
    </item>
"""
text = open(path).read()
marker = "<!-- items -->"
if marker not in text:
    sys.exit("appcast.xml has no <!-- items --> marker")
open(path, "w").write(text.replace(marker, marker + "\n" + item, 1))
PY

echo "== Publish"
gh release create "$TAG" "$WORK/$ZIP_NAME" --repo "$RELEASES_REPO" \
  --title "Copia $VERSION" --notes "$(printf '%s\n' "$NOTES_EN" | sed 's/^/- /')

**Türkçe**

$(printf '%s\n' "$NOTES_TR" | sed 's/^/- /')"
git -C "$RELEASES_DIR" add appcast.xml
git -C "$RELEASES_DIR" commit -q -m "Copia $VERSION"
git -C "$RELEASES_DIR" push -q
git tag -a "$TAG" -m "Copia $VERSION"
git push -q origin "$TAG"

echo "Done: $URL"
echo "Work files: $WORK"
