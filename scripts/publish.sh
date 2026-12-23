#!/usr/bin/env bash
# Publish the Zynkart Labs F-Droid repo and site to https://labs.zynkart.app (a Cloudflare static-assets Worker)
#
#   scripts/publish.sh <app>              build that app's release APK, add it, deploy (apps are listed in apps.conf)
#                                         an app listed as github:... isn't built: its latest GitHub release is used
#   scripts/publish.sh <app> --no-build   use the APK already in the app's build/outputs
#   scripts/publish.sh --site-only        redeploy the site pages only; the apps and repo stay as published
#   scripts/publish.sh ... --dry-run      build the repo and site locally, don't deploy (combines with the others)
#
# The repo and site hold every app, whichever one is being released.
#
# Needs: fdroidserver in ~/.venvs/fdroidserver, the repo key at ~/keys/zynkart-fdroid-repo.jks
# (password in Keychain service "zynkart-fdroid-repo"), and `npx wrangler login` done once.
# Bump versionCode in the app's app/build.gradle.kts before each release: F-Droid only offers higher ones.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
FD=$ROOT/fdroid
DIST=$ROOT/dist
VENV=${VENV:-$HOME/.venvs/fdroidserver}

# apps.conf without comments, blank lines and padding: name|id|dir|apk
APPS=$(sed -e 's/#.*//' -e 's/[[:space:]]*|[[:space:]]*/|/g' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' apps.conf)
NAMES=$(cut -d'|' -f1 <<<"$APPS" | paste -sd' ' -)
usage() { echo "Usage: scripts/publish.sh <app> [--no-build] [--dry-run]   (apps: $NAMES)" >&2
          echo "       scripts/publish.sh --site-only [--dry-run]" >&2; exit 1; }

APP='' BUILD=1 DEPLOY=1 SITE_ONLY=0
for a in "$@"; do
  case $a in
    --no-build) BUILD=0 ;;
    --dry-run) DEPLOY=0 ;;
    --site-only) SITE_ONLY=1 ;;
    -*) echo "Unknown option: $a" >&2; usage ;;
    *) [[ -z $APP && " $NAMES " == *" $a "* ]] || { echo "Unknown app: $a" >&2; usage; }
       APP=$a ;;
  esac
done
# Exactly one of the two: an app to release, or --site-only.
if (( SITE_ONLY )); then [[ -z $APP ]] || usage; else [[ -n $APP ]] || usage; fi

[[ -x $VENV/bin/fdroid ]] || { echo "fdroidserver not found in $VENV" >&2; exit 1; }
if [[ -z "${JAVA_HOME:-}" && -d "/Applications/Android Studio.app/Contents/jbr/Contents/Home" ]]; then
  export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
fi
export ANDROID_HOME=${ANDROID_HOME:-$HOME/Library/Android/sdk}

if (( ! SITE_ONLY )); then
  IFS='|' read -r _ ID APP_DIR OUT < <(grep "^$APP|" <<<"$APPS")
  DIR_VAR=$(tr '[:lower:]-' '[:upper:]_' <<<"$APP")_DIR
  APP_DIR=${!DIR_VAR:-${APP_DIR/#\~/$HOME}}

  SOURCE=''
  if [[ $APP_DIR == github:* ]]; then
    # Already built and signed elsewhere: take the APK from the project's latest GitHub release.
    FOUND=0
    while IFS=$'\t' read -r file url digest; do
      # shellcheck disable=SC2053 # $OUT is a pattern
      if [[ $file == $OUT ]]; then FOUND=$((FOUND + 1)) SOURCE=$url SHA=${digest#sha256:}; fi
    done < <(gh release view -R "${APP_DIR#github:}" --json assets -q '.assets[] | [.name, .url, .digest] | @tsv')
    (( FOUND == 1 )) || { echo "Expected one $OUT in the latest release of ${APP_DIR#github:}, found $FOUND" >&2; exit 1; }
    mkdir -p "$FD/tmp"
    APK=$FD/tmp/${SOURCE##*/}
    if ! shasum -a 256 -c - >/dev/null 2>&1 <<<"$SHA  $APK"; then
      echo "Downloading $SOURCE"
      curl -fL --retry 3 -sS -o "$APK" "$SOURCE"
      shasum -a 256 -c - >/dev/null <<<"$SHA  $APK" || { echo "$APK doesn't match GitHub's checksum" >&2; exit 1; }
    fi
  else
    if (( BUILD )); then "$APP_DIR/scripts/release.sh" apk; fi
    APK=$APP_DIR/app/build/outputs/apk/$OUT
    [[ -f $APK ]] || { echo "No APK at $APK" >&2; exit 1; }
  fi

  # Name the APK after its package and versionCode so older releases can sit beside it.
  AAPT=$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)aapt2
  BADGING=$("$AAPT" dump badging "$APK")
  VC=$(sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" <<<"$BADGING")
  [[ $BADGING == "package: name='$ID'"* ]] || { echo "$APK is not $ID" >&2; exit 1; }
  mkdir -p "$FD/repo"
  if [[ -e $FD/repo/${ID}_$VC.apk ]] && ! cmp -s "$APK" "$FD/repo/${ID}_$VC.apk"; then
    echo "versionCode $VC is already published with a different APK. Bump versionCode first." >&2
    exit 1
  fi
  cp "$APK" "$FD/repo/${ID}_$VC.apk"
  # worker.js streams the files listed here from GitHub instead of from the site.
  if [[ -n $SOURCE ]]; then
    "$VENV/bin/python" - "$FD/downloads.json" "${ID}_$VC.apk" "$SOURCE" <<'PY'
import json, sys
path, name, url = sys.argv[1:]
with open(path) as f: links = json.load(f)
links[name] = url
with open(path, "w") as f: f.write(json.dumps(links, indent=2, sort_keys=True) + "\n")
PY
  fi
fi

# A deploy replaces every file on the site, so an app missing here would vanish from F-Droid.
while IFS='|' read -r name id _; do
  [[ -f $FD/metadata/$id.yml && -f $FD/metadata/$id/en-US/icon.png ]] || { echo "No F-Droid listing for $name in $FD/metadata" >&2; exit 1; }
  [[ -f $ROOT/site/$name/index.html ]] || { echo "No page for $name in $ROOT/site" >&2; exit 1; }
  compgen -G "$FD/repo/${id}_*.apk" >/dev/null || {
    echo "No $id APK in $FD/repo. Restore the published one first (docs/guide.md, \"Setting up a new computer\")." >&2
    exit 1
  }
done <<<"$APPS"

if (( ! SITE_ONLY )); then
  # fdroidserver keeps icon_<hash>=.png as a hard link to icon.png. If the folder was ever copied the link is
  # broken, and it would delete that file while still listing it. Drop such copies so it links them afresh.
  find "$FD/repo" -type f -name 'icon_*' -links 1 -delete
  # fdroidserver only puts a "what's new" note in index-v2 if the version is under Builds: in the app's .yml.
  # Add the ones that are missing. Builds: has to stay the last key in the file.
  "$VENV/bin/python" - "$FD" <<'PY'
import glob, os, re, sys
fd = sys.argv[1]
for apk in sorted(glob.glob(f"{fd}/repo/*.apk"), key=lambda p: int(p[:-4].rsplit("_", 1)[1])):
    app, code = os.path.basename(apk)[:-4].rsplit("_", 1)
    listing = f"{fd}/metadata/{app}.yml"
    if not (os.path.isfile(listing) and glob.glob(f"{fd}/metadata/{app}/*/changelogs/{code}.txt")): continue
    with open(listing) as f: text = f.read().rstrip("\n") + "\n"
    if re.search(rf"^  - versionCode: {code}$", text, re.M): continue
    if not re.search(r"^Builds:$", text, re.M): text += "Builds:\n"
    with open(listing, "w") as f: f.write(text + f"  - versionCode: {code}\n")
PY
  FDROID_KEYSTORE_PASS="$(security find-generic-password -s zynkart-fdroid-repo -w)"
  export FDROID_KEYSTORE_PASS
  (cd "$FD" && "$VENV/bin/fdroid" update --pretty)
  unset FDROID_KEYSTORE_PASS

  # Every "what's new" note for a published version must have reached the index.
  "$VENV/bin/python" - "$FD" <<'PY'
import glob, json, os, sys
fd = sys.argv[1]
with open(f"{fd}/repo/index-v2.json") as f: packages = json.load(f)["packages"]
missing = [
    note
    for app, package in packages.items()
    for version in package["versions"].values()
    for note in glob.glob(f"{fd}/metadata/{app}/*/changelogs/{version['manifest']['versionCode']}.txt")
    if os.path.getsize(note) and note.split(os.sep)[-3] not in version.get("whatsNew", {})
]
if missing: sys.exit("These notes didn't reach the F-Droid index, not publishing:\n  " + "\n  ".join(missing))
PY
fi
# --site-only reuses the signed repo from the last publish; going ahead without it would take the repo offline.
[[ -f $FD/repo/entry.jar && -f $FD/repo/index-v2.json ]] || {
  echo "No signed repo in $FD/repo. Publish an app (without --site-only) first." >&2
  exit 1
}

# The repo fingerprint is the SHA-256 of the index signing certificate (public, safe to embed).
FINGERPRINT=$("$JAVA_HOME/bin/keytool" -printcert -jarfile "$FD/repo/entry.jar" 2>/dev/null | sed -n 's/.*SHA256: //p' | tr -d ':')
[[ ${#FINGERPRINT} == 64 ]] || { echo "Could not read the repo fingerprint" >&2; exit 1; }

# Assemble the site: pages + repo, with the fingerprint filled in.
rm -rf "$DIST" && mkdir -p "$DIST/fdroid"
cp -R "$ROOT/site/." "$DIST/"
# Leave out the APKs that worker.js streams from GitHub.
"$VENV/bin/python" -c 'import json,sys; print(*json.load(open(sys.argv[1])), sep="\n")' "$FD/downloads.json" |
  rsync -a --exclude-from=- "$FD/repo/" "$DIST/fdroid/repo/"
BIG=$(find "$DIST" -type f -size +26214400c)
[[ -z $BIG ]] || { echo "Too big for Cloudflare (25 MiB a file), publish it from a GitHub release instead: $BIG" >&2; exit 1; }
while IFS='|' read -r name id _; do
  cp "$FD/metadata/$id/en-US/icon.png" "$DIST/$name/icon.png"
  sed -i '' "s/__FINGERPRINT__/$FINGERPRINT/g" "$DIST/$name/index.html"
  "$VENV/bin/python" -c "
import qrcode,sys; qrcode.make(sys.argv[1], border=1).save(sys.argv[2])" \
    "https://labs.zynkart.app/fdroid/repo?fingerprint=$FINGERPRINT" "$DIST/$name/repo-qr.png"
done <<<"$APPS"

# Every file the signed index lists must be there and unchanged, or F-Droid would show errors.
"$VENV/bin/python" - "$FD" "$DIST/fdroid/repo" <<'PY'
import hashlib, json, os, sys
fd, site = sys.argv[1:]
with open(f"{site}/index-v2.json") as f: index = json.load(f)
with open(f"{fd}/downloads.json") as f: links = json.load(f)
bad = []
def check(x):
    if isinstance(x, dict):
        if isinstance(x.get("name"), str) and "sha256" in x:
            name = x["name"].lstrip("/")
            path = f"{fd}/repo/{name}" if name in links else f"{site}/{name}"
            if not os.path.isfile(path): bad.append(f"missing: {name}")
            elif hashlib.sha256(open(path, "rb").read()).hexdigest() != x["sha256"]: bad.append(f"changed: {name}")
        x = list(x.values())
    if isinstance(x, list):
        for y in x: check(y)
check(index)
if bad: sys.exit("The site doesn't match the signed index, not publishing:\n  " + "\n  ".join(bad))
PY

echo "Repo fingerprint: $FINGERPRINT"
echo "Site built in $DIST"
if (( DEPLOY )); then
  WRANGLER_HIDE_BANNER=true npx -y wrangler@${WRANGLER_VERSION:-4.173.1} deploy --config "$ROOT/wrangler.jsonc"
  echo "Published: https://labs.zynkart.app/${APP:+$APP/}"
fi
