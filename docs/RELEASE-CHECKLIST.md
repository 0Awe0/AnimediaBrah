# Publishing AnimediaBrah v1.1.2

The notes to paste into GitHub are in `RELEASE-NOTES.md` (copied from
`docs/RELEASE-v1.1.2.md`). The app version is `1.1.2+8`.
Use `build/github-release/v1.1.2/` for the
verified upload files. Keep local signing files in
`%USERPROFILE%\.animediabrah-signing` private and back them up separately.

## Do not use the original test builds

The original Windows ZIP and Android APK embed FFmpeg 6.0 via libmpv.
[FFmpeg's security advisories](https://ffmpeg.org/security.html) list fixes
released after 6.0. The Android and Windows builds in
`build/github-release/v1.1.1-security-hold/` are test candidates. Do not
attach them to a public release.

The project now pins mpv 0.42.0 and FFmpeg 9.1 with SHA-256 checks on both
platforms. Use fresh builds with those pins after completing the checks below.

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
