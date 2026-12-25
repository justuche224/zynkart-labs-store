# Store Pages and Listings Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign labs.zynkart.app and fill out the F-Droid listings, using real screenshots taken on the owner's phone.

**Architecture:** Side-by-side debug copies of Rewind and Docs, plus the existing 53XY dev app, are filled with made-up content and captured over `adb`. The captures become F-Droid screenshots and web images. The site stays static HTML with one shared stylesheet, assembled by the existing `scripts/publish.sh`.

**Tech Stack:** adb, Gradle, Expo dev client, SQLite, ffmpeg, ImageMagick, HTML/CSS, Playwright for checks, fdroidserver.

**Spec:** `docs/superpowers/specs/2026-12-25-store-pages-and-listings-design.md`

## Global Constraints

- Never uninstall, clear or overwrite `com.zynkart.rewind`, `com.zynkart.docs` or `com.jvstuche.fiftythreexy`.
- No edits in the `REWIND`, `53XY-Docs` or `53XY` projects.
- No real messages, contacts, file names or videos in any capture. Look at every image before it enters this repo.
- Repo address, fingerprint, install links and signing stay as they are.
- No commit, push or deploy until the owner says so.
- Working files go in `~/Projects/zynkart-labs/_shots/` (`$KIT`). It's outside every git repo, and survives a reboot, which matters for undoing phone changes.

## Review Focus

1. The phone is unplugged or restarts midway: `restore.sh` still puts everything back, from the saved file. (Task 1)
2. A real notification arrives during a capture: it doesn't appear in the image. (Task 1)
3. Someone opens an install page who already has F-Droid: the links work exactly as today. (Task 6)
4. A slow connection: the pitch and Install button work before images load, and the first screen's images total under 300 KB. (Task 6)
5. Large text or 200% zoom: nothing is cut off or overlaps. (Task 6)

## Files

| Path | Purpose |
|---|---|
| `$KIT/phone.sh` | `save`, `clean`, `shot <name>`, `restore` |
| `$KIT/side-by-side.init.gradle` | Adds `.shots` to the debug app ID |
| `$KIT/raw/<app>/NN-name.png` | Captures |
| `fdroid/metadata/<id>/en-US/phoneScreenshots/N.png`, `featureGraphic.png` | F-Droid images |
| `site/assets/store.css`, `site/assets/store.js` | Shared look; copy button |
| `site/<app>/shots/*.webp` | Web images |
| `site/index.html`, `site/<app>/index.html` | Pages |
| `apps.conf` | Rewind's folder |

---

### Task 1: Safe phone setup

**Produces:** `phone.sh save|clean|shot|restore`; the init script used by Tasks 2 and 3.

- [ ] **Step 1:** Write `phone.sh save`. It records to `$KIT/phone-state.txt`, and refuses to overwrite an existing file: global `sysui_demo_allowed`, `heads_up_notifications_enabled`, `stay_on_while_plugged_in`; system `accelerometer_rotation`, `user_rotation`; night mode; the dev app's `READ_MEDIA_VIDEO` grant; and `versionCode`, `firstInstallTime`, `lastUpdateTime` of the three real apps.
- [ ] **Step 2:** Write `restore`: put back every recorded value (a value of `null` means delete the setting), exit demo mode, then compare the three real apps with the record and fail loudly on any difference.
- [ ] **Step 3:** Write `clean` (pop-up notifications off, stay awake, demo status bar: 10:00, full battery and signal, notification icons hidden) and `shot` (`adb exec-out screencap -p`).
- [ ] **Step 4:** Test the round trip: `save`, `clean`, post a test notification with `adb shell cmd notification post`, `shot test`, `restore`. Expected: 1080x2340, clean status bar, no pop-up, and `restore` reports no differences. If Samsung ignores the demo status bar, crop it from web images and paint a plain one on F-Droid images.
- [ ] **Step 5:** Write the init script: for `com.android.application` projects, set the debug build type's `applicationIdSuffix` to `.shots`.

### Task 2: Rewind captures

**Produces:** `$KIT/raw/rewind/01-chats.png`, `02-deleted.png`, `03-edited.png`, `04-media.png`, `05-disguise.png`

- [ ] **Step 1:** Build `:app:assembleDirectDebug` with the init script. Check with `aapt2 dump badging` that the ID is `com.zynkart.rewind.shots` **before** installing, then `adb install`.
- [ ] **Step 2:** Open it once so it creates `echovault.db`, then stop it. Build a filled database from that file with 8 invented chats across WhatsApp, Telegram, Instagram and Messages. Include one chat with a deleted message as its focus, one with an edit and its revision, one group, and a few drawn images for the media screen. Set `isEnabled = 0` for every package in `DEFAULT_MESSAGING_PACKAGES`. Copy it in with `run-as`.
- [ ] **Step 3:** Finish onboarding without granting notification access. If a screen then shows a missing-access warning, access may be granted only while those rows are `0`; the listener ignores disabled apps. Afterwards check that the copy's `messages` table still holds only seeded rows.
- [ ] **Step 4:** Capture the five screens and look at each one.

### Task 3: 53XY Docs captures

**Produces:** `$KIT/raw/docs/01-library.png`, `02-reader.png`, `03-sheet.png`, `04-search.png`, `05-folders.png` (dark theme)

- [ ] **Step 1:** Build, check the ID is `com.zynkart.docs.shots`, install, as in Task 2.
- [ ] **Step 2:** Make about 9 documents with believable names and real content: a PDF guide, a DOCX letter, an XLSX budget, a PPTX, an EPUB of a public-domain book, Markdown notes, a source file, JSON and a log.
- [ ] **Step 3:** Import them, hide the bundled samples, and add reading progress, two favourites, a collection, and a highlight in the PDF.
- [ ] **Step 4:** Capture the five screens and look at each one. Retake any with clipped text.

### Task 4: 53XY Video Player captures

**Produces:** `$KIT/raw/player/01-home.png`, `02-show.png`, `03-player.png` (landscape), `04-moments.png`, `05-playlists.png`

- [ ] **Step 1:** Compare `HEAD` with the commit build 32 came from. If a screen changed since, capture from that commit in a separate worktree under `$KIT`.
- [ ] **Step 2:** Stop the dev app and save its data: `run-as com.jvstuche.fiftythreexy.dev tar cf - databases files shared_prefs > $KIT/dev-app-data.tar`. Check it lists `files/SQLite/p53xy.db`.
- [ ] **Step 3:** Render about 10 short original animated scenes with ffmpeg, named as episodes of two invented shows plus three home clips, with one `.srt`. Push them to `/sdcard/Movies/53XY-demo/`.
- [ ] **Step 4:** Revoke the dev app's `READ_MEDIA_VIDEO` and choose only the demo clips in Android's "Select photos and videos" picker. **Gate:** open the library and confirm only demo clips are listed before taking anything.
- [ ] **Step 5:** Start Metro with `APP_VARIANT=development npx expo start --dev-client --no-dev --minify` and `adb reverse tcp:8081 tcp:8081`. If the installed dev app is too old for the code, stop and tell the owner rather than replacing it.
- [ ] **Step 6:** Watch part of two episodes, save three Moments, make a playlist. Capture the five screens and look at each one.
- [ ] **Step 7:** Put the phone back: stop the dev app, restore its data from the tar, grant `READ_MEDIA_VIDEO`, delete `/sdcard/Movies/53XY-demo/`, uninstall only the two `.shots` apps, run `phone.sh restore`. Expected: no differences, and the dev app shows its original library.

### Task 5: F-Droid listings

- [ ] **Step 1:** Change Rewind's folder in `apps.conf` to `~/Projects/zynkart-labs/REWIND`.
- [ ] **Step 2:** Copy the captures to each `phoneScreenshots/` as `1.png` to `5.png`, in the order above, losslessly compressed.
- [ ] **Step 3:** Make each `featureGraphic.png` at 1024x500: icon, name, pitch and one phone, in the app's colours from the spec. Keep text away from the edges, because F-Droid crops them.
- [ ] **Step 4:** Rewrite each `description.txt` as: one-line pitch, one or two sentences, a `•` list of what it does, then the existing permission note in full. Existing claims only.
- [ ] **Step 5:** Run `scripts/publish.sh docs --no-build --dry-run`. Expected: it finishes, and `dist/fdroid/repo/index-v2.json` lists 5 phone screenshots and a feature graphic for all three apps, with the same versions and fingerprint as the live index.

### Task 6: The site

**Consumes:** captures from Tasks 2-4. **Produces:** the four pages.

- [ ] **Step 1:** Write `$KIT/check-site.mjs` (Playwright, against `dist/`). It fails if, at 360, 390, 768 or 1440 px or with 200% text: the page scrolls sideways or text is clipped; an image lacks `alt` or fails to load; a local link is broken; the first screen's images exceed 300 KB; or the F-Droid download link, `fdroidrepos://` link, copyable address or QR code differs from the live page.
- [ ] **Step 2:** Run it against the current pages. Expected: fails on missing screenshots only.
- [ ] **Step 3:** Export web images: WebP at 2x their display size.
- [ ] **Step 4:** Write `store.css` with one set of layout rules and colour variables chosen by `<body data-app="rewind|docs|player|home">`. Phone frames are plain CSS. The screenshot row uses native scroll snapping. Motion sits behind `prefers-reduced-motion: no-preference`.
- [ ] **Step 5:** Rebuild the home page and three app pages in the spec's order. Keep `__FINGERPRINT__`, the install wording and the footer notes. Install buttons link to `#install`.
- [ ] **Step 6:** Build with `scripts/publish.sh --site-only --dry-run` and run the checker. Expected: pass.
- [ ] **Step 7:** Look at every page at 390 and 1440 px and fix what reads badly.

### Task 7: Show, then publish

- [ ] **Step 1:** Update `docs/guide.md`: where screenshots, banners and shared styles live, and that listing changes need a normal publish rather than `--site-only`.
- [ ] **Step 2:** Serve `dist/` locally and show the owner the pages, banners and screenshots.
- [ ] **Step 3:** After their OK: commit, then `scripts/publish.sh docs --no-build`.
- [ ] **Step 4:** Check live: all four pages load, the index lists the images, and one screenshot per app downloads with a matching checksum. On the phone, refresh F-Droid and look at the three listings.
- [ ] **Step 5:** Ask before deleting `$KIT`.
