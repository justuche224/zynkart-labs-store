#!/usr/bin/env bash
# Publish the Zynkart Labs F-Droid repo and site to https://labs.zynkart.app (a Cloudflare static-assets Worker)
#
#   scripts/publish.sh <app>              build that app's release APK, add it, deploy (apps are listed in apps.conf)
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

  if (( BUILD )); then "$APP_DIR/scripts/release.sh" apk; fi
  APK=$APP_DIR/app/build/outputs/apk/$OUT
  [[ -f $APK ]] || { echo "No APK at $APK" >&2; exit 1; }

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
  FDROID_KEYSTORE_PASS="$(security find-generic-password -s zynkart-fdroid-repo -w)"
  export FDROID_KEYSTORE_PASS
  (cd "$FD" && "$VENV/bin/fdroid" update --pretty)
  unset FDROID_KEYSTORE_PASS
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
cp -R "$FD/repo" "$DIST/fdroid/repo"
while IFS='|' read -r name id _; do
  cp "$FD/metadata/$id/en-US/icon.png" "$DIST/$name/icon.png"
  sed -i '' "s/__FINGERPRINT__/$FINGERPRINT/g" "$DIST/$name/index.html"
  "$VENV/bin/python" -c "
import qrcode,sys; qrcode.make(sys.argv[1], border=1).save(sys.argv[2])" \
    "https://labs.zynkart.app/fdroid/repo?fingerprint=$FINGERPRINT" "$DIST/$name/repo-qr.png"
done <<<"$APPS"

echo "Repo fingerprint: $FINGERPRINT"
echo "Site built in $DIST"
if (( DEPLOY )); then
  WRANGLER_HIDE_BANNER=true npx -y wrangler@${WRANGLER_VERSION:-4.173.1} deploy --config "$ROOT/wrangler.jsonc"
  echo "Published: https://labs.zynkart.app/${APP:+$APP/}"
fi
