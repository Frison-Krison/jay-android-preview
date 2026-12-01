# Jay Android preview

Android test builds for [Jay Launcher](https://github.com/warriorleavestar/jay-launcher). [Download the latest APK](https://github.com/Frison-Krison/jay-android-preview/releases/latest/download/Jay-android.apk).

Preview clients from build 97 check this repository automatically. Each release tag ends with the Android build number. The launcher verifies the channel's signed checksum list, downloads the APK, checks its application ID, signature and build number, then opens Android's installer. Exiting the game before updating lets it save the current world.

To publish a build, run **Publish signed Android preview** in Actions. Enter the source commit, display version and increasing build number. Select **upstream** to use the signed APK at the original pipeline's current preview tag, or **draft** to publish a channel-signed Jay-android.apk uploaded to a draft named vMAJOR.MINOR.PATCH.BUILD. APK signing keys stay with the original build channel. This repository signs only the preview update metadata.
