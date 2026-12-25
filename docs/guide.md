# Publishing Zynkart Labs apps

How apps get to people, how to release a new version, and what to back up.

## Why F-Droid

Sending people the APK file doesn't work for every app. When they open it from a browser, chat app or file manager, Android can show "App not installed". The cause is Google Play Protect's enhanced fraud protection: it blocks apps installed from those sources when they use sensitive permissions, such as the notification access Rewind needs. There's no override for the user. (Installs over USB with `adb` aren't affected, which is why it works on a developer's phone.)

Installs through an app store get through. So people install our apps with [F-Droid](https://f-droid.org), a free app store, from our own source:

- **Zynkart Labs source (repo):** https://labs.zynkart.app/fdroid/repo
- **Install pages to share:** https://labs.zynkart.app/rewind/, https://labs.zynkart.app/docs/ and https://labs.zynkart.app/player/
- **Apps page:** https://labs.zynkart.app

We use the official F-Droid app and host only our own repo. A rebranded store app would be a new unknown installer, which Play Protect distrusts. Apps in our repo don't need to be open source; only F-Droid's main catalog requires that.

## What users go through

Tested with Rewind on a Samsung phone (2026-12-16) from a clean state:

1. **Get F-Droid.** Download from the install page, open the file, Install. Chrome asks "Download from this site?". If the browser has never installed an app, Android asks once to allow it.
2. **Add the source.** "Add to F-Droid" on the install page opens F-Droid straight to "Zynkart Labs" (it's a `fdroidrepos://` link carrying the repo fingerprint). They tap Add repository. On a computer the page shows a QR code instead.
3. **Install the app.** The first time, Android asks to let F-Droid install apps; after turning it on, they go back and tap Install again. For a build Play Protect hasn't seen, it shows "App scan recommended": Scan app → "This app looks safe" → Install. This prompt can come back for each new release.

Updates arrive through F-Droid after that. Adding the source once covers every app in it.

## Releasing a new version

1. In the app's project, on an up-to-date `main`: raise `versionCode` in `app/build.gradle.kts` (F-Droid only offers higher ones) and set `versionName`.
2. Here: write the "what's new" note in `fdroid/metadata/<app id>/en-US/changelogs/<versionCode>.txt`.
3. Here: run `scripts/publish.sh <app>`. It builds the signed release in the app's project, adds it to the repo, signs the repo index and deploys the site.
4. Commit both: the version bump in the app's project; here, the note and the `Builds:` line the script added to `fdroid/metadata/<app id>.yml`. F-Droid's tools need that line to show the note, and `Builds:` has to stay last in the file.

Each deploy replaces the whole site, so the script always publishes every app together. It stops if:

- an app in `apps.conf` has no APK in `fdroid/repo/`, because deploying would take that app offline
- the versionCode is already published with a different APK, so a forgotten bump fails safely
- a file listed in the signed index is missing or changed, or a file is too big for Cloudflare
- a "what's new" note for a published version didn't make it into the index

### 53XY Video Player

It's built with Expo (EAS), which holds its signing key, so nothing is built here. Make its GitHub release first, following [its release guide](https://github.com/justuche224/53XY-Video-Player/blob/main/docs/releasing.md). Then write the note in `fdroid/metadata/com.jvstuche.fiftythreexy/en-US/changelogs/<versionCode>.txt` (the versionCode is the build number, such as 32), run `scripts/publish.sh player`, and commit, including `fdroid/downloads.json`.

- **The APK stays on GitHub.** It's over Cloudflare's 25 MiB file limit, so `worker.js` streams it from the GitHub release listed in `fdroid/downloads.json`. Don't delete or replace a release listed there: F-Droid downloads would fail.
- **Only the universal APK is listed.** F-Droid's tools don't allow two APKs with the same versionCode, and the per-phone builds share one. Listing the smaller ones needs a different versionCode for each.

| Command | Does |
|---|---|
| `scripts/publish.sh <app> --no-build` | Publishes the release APK already in the app's `app/build/` without rebuilding. No effect on `player`. |
| `scripts/publish.sh --site-only` | Redeploys the web pages only. Reuses the signed repo on this Mac, and refuses if it isn't there. |
| `--dry-run` (with any of the above) | Builds everything into `dist/` without deploying. |

## Editing the listing and pages

| What | Where |
|---|---|
| An app's F-Droid summary, description, icon | `fdroid/metadata/<app id>/en-US/` |
| An app's F-Droid screenshots and banner | `phoneScreenshots/1.png`, `2.png`… (shown in that order) and `featureGraphic.png` (1024x500), in the same folder |
| Category, author, website | `fdroid/metadata/<app id>.yml` |
| Repo name, description, icon | `fdroid/config.yml`, `fdroid/repo-icon.png` |
| labs.zynkart.app home page | `site/index.html` |
| Install pages | `site/<app>/index.html` (`__FINGERPRINT__` is filled in by the script, which also adds `icon.png` and `repo-qr.png`) |
| Screenshots on the web pages | `site/<app>/shots/` (WebP in two sizes each, named by width; `close-*` are the close-ups) |
| Look of every page | `site/assets/store.css`. Each page's `<body data-app="...">` picks its colours and typeface |

**F-Droid listing changes need a normal publish**, such as `scripts/publish.sh docs --no-build`. That rebuilds and signs the index for every app. `--site-only` doesn't, so F-Droid wouldn't see them.

**Banners:** F-Droid puts its back arrow over the top left and its menu over the top right, fades the lower half, and shows the app's icon and name right below. Leave the icon and name out, and keep the text between about 200 and 320 px from the top.

Screenshots use invented chats, files and videos. Never publish one showing real messages, contacts or file names.

## Adding an app

1. Give its project a `scripts/release.sh apk` that builds a signed release APK, with its own signing key. If the APK is over 25 MiB or built elsewhere, put it in a GitHub release instead.
2. Add a line to `apps.conf`, which explains both kinds.
3. Add its listing: `fdroid/metadata/<app id>.yml` and `fdroid/metadata/<app id>/en-US/`, including `icon.png`.
4. Add its install page at `site/<app>/index.html` (copy an existing one), its colours in `site/assets/store.css`, and a panel on `site/index.html`.
5. Run `scripts/publish.sh <app> --dry-run`, check `dist/`, then run it without `--dry-run`.
6. Add its key to the table below, and back the key up.

## Hosting

The site and repo are a Cloudflare Worker named `zynkart-labs`, serving static files, on the custom domain `labs.zynkart.app`. It lives in the Cloudflare account that owns the `zynkart.app` zone. Config: `wrangler.jsonc`.

- **Why a Worker, not Pages:** Cloudflare has folded Pages into Workers, and its Pages deploy command no longer works on its own. A static-assets Worker is the replacement, also free, and Wrangler can attach the custom domain and create its DNS record itself.
- **Why `worker.js` exists:** F-Droid names icon files like `icon_<base64>=.png`. Cloudflare redirects paths containing `=` to `%3D`, and F-Droid doesn't follow that redirect, so app icons showed as placeholders. The Worker serves `/fdroid/*` directly; everything else is plain static files. It also streams APKs that are too big for Cloudflare from GitHub.
- **DNS:** `zynkart.app` has a wildcard record pointing at the main Zynkart server. `labs` has its own record, created by Wrangler, that points at the Worker. Every other subdomain is unaffected.
- `site/_headers` makes F-Droid's index files always revalidate.

## Signing keys and backups

Back up the file **and** its password for each key, somewhere other than this Mac. For each, the store and key password are the same.

| Key | File | Password (macOS Keychain service) | Alias | If lost |
|---|---|---|---|---|
| F-Droid repo | `~/keys/zynkart-fdroid-repo.jks` | `zynkart-fdroid-repo` | `zynkart-labs` | The repo fingerprint changes: every user must remove and re-add the source, and the install pages' links stop matching. |
| Rewind | `~/keys/rewind-upload.jks` | `rewind-upload-keystore` | `upload` | No more updates to Rewind; users would have to uninstall and lose their data to get a new build. |
| 53XY Docs | `~/keys/docs-upload.jks` | `docs-upload-keystore` | `upload` | The same, for 53XY Docs. |
| 53XY Video Player | Held by Expo | Held by Expo | | The same, for 53XY Video Player. To keep your own copy, run `eas credentials` in its project and download the Android keystore. |

- **Repo fingerprint (public):** `8849368F96DF6FD630A55388B8393EFAA1C746E7D2D5610BEB4B0DC9B9738EC6`. A restored repo key must produce this same fingerprint.
- **Show a password** in Terminal (not in shared logs or chats): `security find-generic-password -s <service> -w`.
- **Never commit** `*.jks`, `*.keystore` or `.env`. `.gitignore` covers them.
- **No backup needed:** `fdroid/repo/` and `dist/` can be restored from the live site and rebuilt by the script.

## Setting up a new computer

1. Android Studio with the Android SDK (`~/Library/Android/sdk`), and the app projects in the folders listed in `apps.conf`.
2. Restore the keys to `~/keys/` and add their passwords to Keychain:
   ```
   security add-generic-password -s zynkart-fdroid-repo -a "$USER" -w
   security add-generic-password -s rewind-upload-keystore -a "$USER" -w
   security add-generic-password -s docs-upload-keystore -a "$USER" -w
   ```
   (`-w` with no value prompts for the password, so it stays out of shell history.)
3. Install the F-Droid server tools into `~/.venvs/fdroidserver`, using prebuilt packages so nothing gets compiled from source:
   ```
   python3 -m venv ~/.venvs/fdroidserver
   ~/.venvs/fdroidserver/bin/pip install --prefer-binary \
     --only-binary bcrypt,cryptography,pynacl,pillow,lxml,numpy,ruamel.yaml.clib,pyyaml,cffi,pycairo,psutil \
     fdroidserver qrcode
   ```
   Use a Python that has prebuilt wheels for those packages (3.14 worked; 3.15 didn't at the time). Avoid `brew install fdroidserver`, which compiles a long chain of media libraries.
4. Log Wrangler in to the Cloudflare account that owns `zynkart.app`: `npx wrangler@4.173.1 login`. The script pins this Wrangler version (`WRANGLER_VERSION` overrides it). If your login can use more than one account, the first deploy asks which; pick that same one. The choice is remembered in `.wrangler/`, which isn't in git.
5. The published APKs aren't in git. Restore the current one for each app from the live site (the versionCodes are in https://labs.zynkart.app/fdroid/repo/index-v2.json):
   ```
   mkdir -p fdroid/repo
   curl -f -o fdroid/repo/com.zynkart.rewind_1.apk https://labs.zynkart.app/fdroid/repo/com.zynkart.rewind_1.apk
   curl -f -o fdroid/repo/com.zynkart.docs_1.apk https://labs.zynkart.app/fdroid/repo/com.zynkart.docs_1.apk
   curl -f -o fdroid/repo/com.jvstuche.fiftythreexy_32.apk https://labs.zynkart.app/fdroid/repo/com.jvstuche.fiftythreexy_32.apk
   ```
   Then do a full publish once before using `--site-only`.

## Open items

- Check the claim in Rewind's F-Droid description that messages in an open or muted chat aren't captured.
- An unused `zynkart-labs` Worker from a first deploy attempt sits in a second Cloudflare account; it serves nothing and can be deleted from that account's dashboard.
