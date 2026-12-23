# Zynkart Labs store

The [labs.zynkart.app](https://labs.zynkart.app) site and the F-Droid repo that Zynkart Labs apps are installed and updated from.

| App | Install page | Code |
|---|---|---|
| Rewind | https://labs.zynkart.app/rewind/ | [REWIND](https://github.com/justuche224/REWIND) |
| 53XY Docs | https://labs.zynkart.app/docs/ | [53XY-Docs](https://github.com/justuche224/53XY-Docs) |

F-Droid repo address: https://labs.zynkart.app/fdroid/repo

## Publish

```
scripts/publish.sh rewind        # build Rewind's release, add it to the repo, deploy
scripts/publish.sh docs          # the same for 53XY Docs
scripts/publish.sh --site-only   # redeploy just the web pages
```

Add `--dry-run` to build everything into `dist/` without deploying. Release steps, adding an app, hosting, keys and backups are in [docs/guide.md](docs/guide.md).

## Layout

| Path | What's there |
|---|---|
| `apps.conf` | The list of apps and where their projects are |
| `fdroid/` | F-Droid repo settings, and each app's listing, icon and release notes |
| `site/` | The web pages |
| `worker.js`, `wrangler.jsonc` | Cloudflare hosting |
| `scripts/publish.sh` | Builds and deploys all of it |

The signed APKs and the generated repo aren't in git. Each app is built and signed by its own project's `scripts/release.sh`.

This started in the REWIND project; its [earlier history](https://github.com/justuche224/REWIND/commits/4a018a4/distribution) is there.
