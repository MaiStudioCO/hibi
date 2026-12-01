# Hibi 日々

A quiet, local journal for the Mac. One page a day — a sentence, a sound, a picture, a few lines — kept on your Mac and nowhere else.

- **Today** — write, record a voice note (⌘R), add a photo, a sketch or a quick note.
- **Journal** — list, calendar, photos, and the year in seventy-two little seasons (七十二候): every day you write inks one stroke of the season's drawing.
- **Search** — runs on this Mac only.
- **Menu-bar capture** — hold ⌥ Space anywhere to record a thought to today.
- **Transcription** — voice notes become text on this Mac with Whisper (Turkish, English and more), so Search finds what you said. Turn it on in Settings › Voice; the model (646 MB, or 216 MB for the smaller one) downloads once into `~/Library/Application Support/Hibi/Models`.
- **Search by meaning** — optional: finds days by what they're about, across Turkish and English ("a walk with mum" finds "Annemle sahilde yürüdük"). It runs [EmbeddingGemma 2](https://huggingface.co/google/embeddinggemma-2) (Google, Apache 2.0) on this Mac through [llama.cpp](https://github.com/ggml-org/llama.cpp). Turn it on in Settings › Search; the model (310 MB) downloads once into `…/Hibi/Models`, and the index lives in `…/Hibi/Index`.
- **Encrypted backups** to a folder or drive you choose, Touch ID lock, and a few optional rituals.

No account, no analytics, no cloud sync.

---

## Install (for the person writing in it)

**[Download Hibi](https://github.com/MaiStudioCO/hibi/releases/latest/download/Hibi.dmg)**, open the file, and drag **Hibi** onto **Applications**. Then open it from Applications.

After that Hibi updates itself: when a new version is out, a persimmon dot appears on the gear at the bottom of the sidebar; open Settings and click **Update and reopen**. (You can also check any time in Settings › About.)

Prefer Terminal? This does the same in one line:

```bash
curl -fsSL https://raw.githubusercontent.com/MaiStudioCO/hibi/main/install.sh | bash
```

Your journal lives in `~/Library/Application Support/Hibi` and is never touched by installing or updating.

## Develop

Requirements: macOS 14+, Xcode 16+ (command-line tools are enough).

```bash
swift build && swift test           # compile and run the tests
scripts/build.sh                    # makes build/Hibi.app (universal, signed)
open build/Hibi.app
```

Try it against a throwaway journal instead of your own:

```bash
open -n --env HIBI_DATA_DIR=/tmp/hibi-dev build/Hibi.app
```

`HIBI_SNAPSHOT_DIR=/tmp/shots` makes the app walk through its screens, save a PNG of each and quit — handy for checking the UI against the design.

### Ship an update

Commit your changes, then:

```bash
scripts/release.sh 1.1.0 "What changed, in a sentence"
```

This bumps `VERSION`, builds and signs `Hibi.app` with Developer ID, has Apple notarize it, tags `v1.1.0`, pushes, and publishes a GitHub Release with `Hibi.dmg` (the download link) and `Hibi.zip` (used by the in-app updater). Installed copies check GitHub every few hours and offer the update.

One-time setup for releasing: a *Developer ID Application* certificate (Xcode › Settings › Accounts › Manage Certificates › +) and saved notarization credentials:

```bash
xcrun notarytool store-credentials hibi-notary --team-id 7XWWL64VJP
```

Signing: `scripts/build.sh` signs with your *Developer ID* or *Apple Development* certificate if one is in your keychain (falls back to ad-hoc); releases require Developer ID. The updater only installs updates signed by the same Apple team (`HIBI_TEAM_ID` in `scripts/config.sh`). A stable identity matters — it keeps the microphone permission and the keychain-stored backup password across updates. Always release from the same Mac/certificate.

### Layout

```
Sources/Hibi/          SwiftUI app
  Views/               Today, Journal, Seasons, Search, Settings, menu bar, sketch
  JournalStore.swift   plain-file storage (one folder per day: entry.json + media)
  Backup.swift         encrypted backups (AES-GCM, PBKDF2 key from your password)
  Updater.swift        GitHub Releases self-update
  Transcriber.swift    on-device Whisper transcription (WhisperKit); ModelDownloader.swift fetches the models
  MeaningSearch.swift  search by meaning: Embedder.swift (llama.cpp + EmbeddingGemma), MeaningIndex.swift (chunks, ranking)
  Seasons.swift        the 72 little seasons; Motif.swift draws their ink motifs
Resources/             fonts (SIL OFL), app icon, entitlements
scripts/               build, release, icon
install.sh             one-line installer
design/                reference designs (not committed)
```

## Fonts

Newsreader, Inter and Shippori Mincho (subset to the characters Hibi uses) are bundled under the SIL Open Font License — see `Resources/Fonts/OFL-*.txt`.
