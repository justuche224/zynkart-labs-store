# Store pages and F-Droid listings with real screenshots

Date: 2026-12-25

## Why

labs.zynkart.app and the app pages inside F-Droid are an icon and some text. People arrive from a link someone sent them, and have to set up F-Droid before they can install anything. They should be able to see what the app does, and want it, before they reach those steps.

## Goals

- The home page and the Rewind, 53XY Docs and 53XY Video Player pages are properly designed around real screenshots.
- Each app's F-Droid listing has a banner, 4-5 phone screenshots and a tidier description.
- One set of captures feeds both.

## Non-goals

- No changes to the three apps themselves.
- No change to how installing works, or to the repo address, fingerprint or signing.
- No new framework or build step for the site. It stays plain HTML and CSS, assembled by `scripts/publish.sh`.

## This would be a failure if

- anyone's real messages, contacts, file names or videos appear in a screenshot
- the owner's installed apps lose data, or the phone is left in a different state
- a screenshot shows something the published version doesn't do
- the install steps get harder to find or follow than they are today

## Approaches considered for the captures

| Way | Trade-off |
|---|---|
| Android emulator with made-up content | Cleanest separation from real data. Rejected by the owner: it performs badly on this Mac. |
| Rendering screens in tests, no device | No phone needed, but it can't cover the Expo app, and system bars and fonts would differ. |
| **The owner's phone, with debug builds and the 53XY dev client** | **Picked by the owner.** Real rendering at 1080x2340. Needs care to keep real data out and to clean up. |

## Capturing on the phone

The installed Rewind and 53XY Docs are release builds. Their debug builds have the same app ID and a different signing key, so installing one would mean uninstalling the real app and losing its data.

- **Never** uninstall, clear or overwrite `com.zynkart.rewind`, `com.zynkart.docs` or `com.jvstuche.fiftythreexy`.
- **Rewind and Docs:** build debug with a temporary ID suffix (`.shots`), added by a Gradle init script kept outside the projects. They install beside the real apps.
- **Rewind:** filled with made-up chats written to the copy's own database. The copy must never store a real notification, so it isn't given notification access while any app is being watched.
- **Docs:** filled with documents made for the shots.
- **Video Player:** uses the installed dev app, `com.jvstuche.fiftythreexy.dev`. Back up its data first. Limit its video access to clips made for the shots, so the owner's videos can't be listed. Afterwards restore its data and full video access.
- **Status bar:** fixed time, full battery, no notification icons.
- **Afterwards:** remove the `.shots` copies and the demo files, and put back every setting that was changed (record each value before changing it).
- Check every capture by eye for real data before it goes into this repo.

## Demo content

Invented people, documents and shows. Nothing copyrighted, and no real phone numbers.

## The site

A shared layout, with each app in its own colours.

| App | Look |
|---|---|
| Rewind | Near-black with the app's aqua (`#4FD8D0`); coral for deleted, amber for edited, as in the app |
| 53XY Docs | Light, with its blue and the coral and lilac shapes from its icon |
| 53XY Video Player | Deep violet, from its icon |

**Home:** the name and a one-line intro, a large Rewind panel with a phone showing a deleted message, then Docs and Video Player side by side, each with a phone. On a phone they stack.

**App page, top to bottom:**

1. Icon, name, one-line pitch, an Install button that jumps to the steps, the Android version needed, and a large phone screenshot.
2. A row of 4-5 screenshots with one short caption each. It swipes on a phone.
3. Three main features, each with a close-up.
4. Install in 3 steps: current wording, links, copy button and QR code. On a computer the QR code sits beside the steps.
5. The existing footer notes.

| App | Main features |
|---|---|
| Rewind | Deleted messages stay readable; edits show what it said before; everything stays on the phone |
| 53XY Docs | Opens almost any document; search, highlight and notes; no internet permission |
| 53XY Video Player | Episodes grouped by show; gestures; Moments |

Requirements: works from 360px wide up, readable without JavaScript, visible keyboard focus, respects reduced motion, screenshots have alt text, images are compressed, sized and lazy-loaded below the first screen.

## The F-Droid listings

- Banner (`featureGraphic`, 1024x500) matching the app's page.
- 4-5 plain full-screen captures in `phoneScreenshots`, strongest first.
- Descriptions tidied for scanning. Every claim already made stays true; no new claims without checking the app.
- Listing changes only reach phones when the repo index is rebuilt and signed. `--site-only` doesn't do that; a normal publish of any app does.

## Also fixed here

`apps.conf` points Rewind at `~/Projects/REWIND`. The project is now in `~/Projects/zynkart-labs/REWIND`, so publishing Rewind would fail.

## Going live

Build with `--dry-run`, check the pages at phone and desktop widths, and show the owner. Deploy only after they say so.

## Left to the builder

Type choices, exact spacing, which screens make the best 4-5 for each app, caption wording, and how phones are framed on the site.
