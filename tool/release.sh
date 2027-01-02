#!/usr/bin/env bash
# Builds and checks the two APKs of a release: one for 32-bit phones, one for 64-bit ones.
#
#   tool/release.sh                       build and check only, into build/release
#   tool/release.sh --publish NOTES.md    then create the GitHub release, with those notes
#
# The version comes from pubspec.yaml. Publish from main, after `git flow release finish`:
# see docs/DEVELOPMENT.md.
set -euo pipefail
cd "$(dirname "$0")/.."

# SHA-256 of the public certificate that every release is signed with. Not a secret.
readonly CERTIFICATE=270216dec6a9f17220bb00eb959f7a743d1a88c7eea5c2037d1a70c81a47c3e1
readonly OUT=build/release
readonly SDK="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export JAVA_HOME="${JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

check_publishable() {
  [[ -s $notes ]] || fail "give a file with the release notes: $0 --publish NOTES.md"
  [[ -z $(git status --porcelain) ]] || fail "there are changes not committed"
  git fetch --quiet --tags origin main
  [[ $(git rev-parse HEAD) == $(git rev-parse origin/main) ]] || fail "HEAD is not what is on origin/main"
  [[ -z $(git tag --list "$tag") ]] || fail "$tag exists already: raise the version in pubspec.yaml"
}

# check_apk FILE ABI: the right processor only, our signature, the version of pubspec.yaml.
check_apk() {
  local apk=$1 abi=$2 tools libraries certificates badging library
  tools=$(find "$SDK/build-tools" -mindepth 1 -maxdepth 1 | sort -V | tail -1)
  libraries=$(unzip -Z1 "$apk" 'lib/*')
  for library in libapp.so libflutter.so; do
    grep -qx "lib/$abi/$library" <<<"$libraries" || fail "$apk has no $library for $abi"
  done
  if grep -qv "^lib/$abi/" <<<"$libraries"; then fail "$apk holds libraries for other processors"; fi
  certificates=$("$tools/apksigner" verify --print-certs "$apk" 2>/dev/null) || fail "$apk is not signed"
  grep -q "SHA-256 digest: $CERTIFICATE" <<<"$certificates" || fail "$apk is not signed with the release key"
  badging=$("$tools/aapt2" dump badging "$apk")
  grep -q "versionCode='$build' versionName='$version'" <<<"$badging" || fail "$apk has another version"
}

publish=false
notes=''
case "${1:-}" in
  '') ;;
  --publish)
    publish=true
    notes="${2:-}"
    ;;
  *) fail "unknown option $1" ;;
esac

full_version=$(sed -n 's/^version: *//p' pubspec.yaml)
version=${full_version%+*}
build=${full_version#*+}
tag="v$version"

[[ -f android/key.properties ]] || fail "android/key.properties is missing: see docs/DEVELOPMENT.md"
if $publish; then check_publishable; fi

# Also writes the Dart code of the translations, which git ignores.
fvm flutter pub get
fvm flutter analyze
fvm flutter test
fvm flutter build apk --split-per-abi --target-platform android-arm,android-arm64

mkdir -p "$OUT"
apk32="$OUT/solar-monitor-$version-32bit.apk"
apk64="$OUT/solar-monitor-$version-64bit.apk"
cp build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk "$apk32"
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk "$apk64"
check_apk "$apk32" armeabi-v7a
check_apk "$apk64" arm64-v8a
ls -lh "$apk32" "$apk64"

if ! $publish; then
  echo "Built and checked $version. Nothing was published."
  exit 0
fi

{
  cat "$notes"
  printf '\n## Quale file scaricare\n\n'
  printf -- '- **%s**: per quasi tutti i telefoni.\n' "$(basename "$apk64")"
  printf -- '- **%s**: per i telefoni più vecchi, se l'\''altro non si installa.\n\n' "$(basename "$apk32")"
  printf 'Serve Android 7.0 o successivo.\n'
} >"$OUT/notes.md"
gh release create "$tag" "$apk64" "$apk32" --target "$(git rev-parse HEAD)" \
  --title "Solar Monitor $version" --notes-file "$OUT/notes.md"
