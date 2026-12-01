#!/usr/bin/env bash
set -euo pipefail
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
bt=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
"$bt/apksigner" verify --print-certs Jay-android.apk > cert.txt
test "$(sed -n 's/^Signer #[0-9]* certificate SHA-256 digest: //p' cert.txt)" = 595779309affcfebd61f591c3127a75c5471fbcd0f192539fbe5f52b951808e0
"$bt/aapt" dump badging Jay-android.apk > badging.txt
read -r package < badging.txt
[[ "$package" == "package: name='nz.work.minecraft.jay' versionCode='$BUILD_CODE' versionName='$DISPLAY_VERSION' "* ]]
previous=$(gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '[.[] | select(.draft==false) | .tag_name | capture("^v[0-9]+[.][0-9]+[.][0-9]+[.](?<n>[0-9]+)$").n | tonumber] | max // 0')
test "$BUILD_CODE" -gt "$previous"
sha256sum Jay-android.apk > SHA256SUMS.txt
dotnet "$GITHUB_WORKSPACE/signer/bin/Release/net10.0/Signer.dll" "$tag" "$BUILD_CODE" "$SOURCE_COMMIT" SHA256SUMS.txt SHA256SUMS.txt.sigs "$GITHUB_WORKSPACE/preview-metadata.pub"
if gh release view "$tag" -R "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
  test "$(gh release view "$tag" -R "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft)" = true
  gh release upload "$tag" Jay-android.apk SHA256SUMS.txt SHA256SUMS.txt.sigs -R "$GITHUB_REPOSITORY" --clobber
else
  gh release create "$tag" Jay-android.apk SHA256SUMS.txt SHA256SUMS.txt.sigs -R "$GITHUB_REPOSITORY" --draft --title "Jay Android $DISPLAY_VERSION (build $BUILD_CODE)" --notes "Android preview. Source commit: $SOURCE_COMMIT"
fi
gh release edit "$tag" -R "$GITHUB_REPOSITORY" --draft=false --latest
