# Publishing AnimediaBrah v1.1.2

The notes to paste into GitHub are in `RELEASE-NOTES.md` (copied from
`docs/RELEASE-v1.1.2.md`). The app version is `1.1.2+8`. Use
`build/github-release/v1.1.2/` for the verified upload files. Keep local
signing files in `%USERPROFILE%\.animediabrah-signing` private and back them up
separately.

The Windows and Android packages pin mpv 0.42.0 and FFmpeg 9.1. Their
downloads are checked against SHA-256 values in
`windows/cmake/playback_libraries.cmake` and
`packages/media_kit_libs_android_video/android/build.gradle`.

## Before publishing binaries

1. Check the versions inside the actual packages as well as the Dart lockfile.
   Include the license notices, exact build recipes, and links to corresponding
   source (see [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md)).
2. Run `flutter analyze` and `flutter test` on the commit being released.
   Build a fresh Windows x64 ZIP and Android APK from that commit. Use the
   dedicated release key for the APK; keep the private key and its password
   out of Git and GitHub Releases.
3. Smoke-test both packages. Test launching, playback (including offline
   media), link import, and explicit opening in Brave. Verify the Android APK
   signature and compute SHA-256 checksums for the final upload files.
4. Push `main` and the `v1.1.2` tag to your GitHub repository. Create a release
   titled **AnimediaBrah v1.1.2** from that tag and paste the release notes.

## Release attachments

- `AnimediaBrah-v1.1.2-android.apk`
- `AnimediaBrah-v1.1.2-windows-x64.zip`
- `AnimediaBrah-v1.1.2-license-notices.zip`, regenerated for the actual native
  libraries being shipped
- `AnimediaBrah-android-signing-cert.pem` (the public certificate)
- `SHA256SUMS.txt`
