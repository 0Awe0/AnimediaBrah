# Privacy

AnimediaBrah is a local-first reader and player. It does not have user
accounts, analytics, advertising, telemetry, or crash reporting.

## What stays on your device

- Your library, chapter lists, reading and watching progress, bookmarks,
  collections, activity history, and downloads.
- Local profiles and appearance settings. A profile PIN is stored only as a
  PBKDF2-HMAC-SHA256 verifier in `profiles.json`; it locks the profile screen
  in the app and does **not** encrypt the database, downloads, or backups.
- Library backups and library JSON files you export. These are plaintext JSON
  files created only when you ask for them, and they include titles, links,
  and (for backups) progress plus bookmarks. Store or share them carefully.

## When the app uses the network

AnimediaBrah only contacts these destinations, and only when needed:

- **Pages you add or open.** Importing a link fetches that public page as HTML
  without running its scripts. Opening a chapter, reading a novel, or playing
  or downloading an episode fetches the page and the images, text, video, or
  audio it references.
- **Saved source pages for update checks.** If you leave automatic checks on,
  the app re-fetches your saved series pages to look for new chapters. You can
  turn this off under **Library updates**.
- **Sites you choose to search.** The optional "Search added sources online"
  action opens the source you select in your browser with your query; only
  that source receives it.
- **Website playback.** Choosing **Watch in app** or playing a saved episode
  without a direct stream loads the page in the system web view to display the
  video. The website can run its own scripts and store browser
  data. This view is separate from Brave and is never used to import links.
- **Brave.** Links open in your installed Brave browser, and only after you
  tap **Open in Brave** or choose a source. Trackers (AniList, MyAnimeList,
  MangaUpdates) are plain links you open in Brave.
- **Cast and text-to-speech.** Casting uses Google Cast on your local network
  and may involve Google Play services according to Google's own terms.
  Text-to-speech uses your device's system TTS engine.

No analytics or advertising SDKs are included, and the developers receive no
data from your use of the app. Standard web requests to the sites you choose
are subject to those sites' own privacy practices.

## Children and adult content

Titles marked as adult are hidden by default and require an "I am an adult"
confirmation to show. The app ships no catalog and does not knowingly collect
information from anyone, including children.

## Changes and contact

This policy may be updated with the app; the current version lives in the
repository at `PRIVACY.md`. Questions or requests can be raised through the
project's GitHub issues page.
