#!/usr/bin/env bash
set -euo pipefail
trap 'echo "::error::Publish failed at line $LINENO"' ERR
upstream=warriorleavestar/jay-launcher
[[ "$SOURCE_COMMIT" =~ ^[a-f0-9]{40}$ ]]
[[ "$DISPLAY_VERSION" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
[[ "$BUILD_CODE" =~ ^[1-9][0-9]{0,8}$ ]]
tag="v$DISPLAY_VERSION.$BUILD_CODE"
cd "$RUNNER_TEMP"
mkdir packages && cd packages
if [[ "$INPUT_SOURCE" = upstream ]]; then
  test "$(gh api "repos/$upstream/git/ref/tags/android-preview" --jq .object.sha)" = "$SOURCE_COMMIT"
  gh release download android-preview -R "$upstream" -p Jay-android-experimental.apk
  mv Jay-android-experimental.apk Jay-android.apk
  test "$(gh api "repos/$upstream/git/ref/tags/android-preview" --jq .object.sha)" = "$SOURCE_COMMIT"
else
  test "$(gh release view "$tag" -R "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft)" = true
  gh release download "$tag" -R "$GITHUB_REPOSITORY" -p Jay-android.apk
fi
bt="$ANDROID_HOME/build-tools/36.0.0"
"$bt/apksigner" verify --print-certs Jay-android.apk > cert.txt
fingerprints=$(sed -n 's/^Signer #[0-9][0-9]* certificate SHA-256 digest: //p' cert.txt)
printf 'APK signer SHA-256: %s\n' "$fingerprints"
test "$fingerprints" = 595779309affcfebd61f591c3127a75c5471fbcd0f192539fbe5f52b951808e0
"$bt/aapt" dump badging Jay-android.apk > badging.txt
python3 - "$BUILD_CODE" "$DISPLAY_VERSION" <<'PACKAGE'
import shlex, sys
from pathlib import Path
package = next(line for line in Path("badging.txt").read_text().splitlines() if line.startswith("package: "))
fields = dict(word.split("=", 1) for word in shlex.split(package)[1:] if "=" in word)
actual = [fields.get(k) for k in ("name", "versionCode", "versionName")]
expected = ["nz.work.minecraft.jay", *sys.argv[1:]]
print("APK package, build and version:", actual)
if actual != expected:
    raise SystemExit(f"Expected {expected}")
PACKAGE
previous=$(gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '[.[] | select(.draft==false) | .tag_name | capture("^v[0-9]+[.][0-9]+[.][0-9]+[.](?<n>[0-9]+)$").n | tonumber] | max // 0')
test "$BUILD_CODE" -gt "$previous"
assets=(Jay-android.apk)
if [[ -n "${CRITICAL_REASON:-}" ]]; then
  python3 - <<'PYTHON'
import os
from pathlib import Path
reason = os.environ["CRITICAL_REASON"].strip()
if not 1 <= len(reason.encode("utf-16-le")) // 2 <= 400 or not reason.isprintable():
    raise SystemExit("The critical update reason must be one printable line of 1–400 characters.")
Path("critical-update.txt").write_text(reason + "\n", encoding="utf-8")
PYTHON
  assets+=(critical-update.txt)
fi
sha256sum "${assets[@]}" > SHA256SUMS.txt
dotnet "$GITHUB_WORKSPACE/signer/bin/Release/net10.0/Signer.dll" "$tag" "$BUILD_CODE" "$SOURCE_COMMIT" SHA256SUMS.txt SHA256SUMS.txt.sigs "$GITHUB_WORKSPACE/preview-metadata.pub"
if gh release view "$tag" -R "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
  test "$(gh release view "$tag" -R "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft)" = true
  gh release upload "$tag" "${assets[@]}" SHA256SUMS.txt SHA256SUMS.txt.sigs -R "$GITHUB_REPOSITORY" --clobber
else
  gh release create "$tag" "${assets[@]}" SHA256SUMS.txt SHA256SUMS.txt.sigs -R "$GITHUB_REPOSITORY" --draft --title "Jay Android $DISPLAY_VERSION" --notes "Android preview. Source commit: $SOURCE_COMMIT"
fi
gh release edit "$tag" -R "$GITHUB_REPOSITORY" --title "Jay Android $DISPLAY_VERSION" --draft=false --latest
