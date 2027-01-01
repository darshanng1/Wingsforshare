#!/usr/bin/env bash
# Deploy the static site from this checkout to the nginx webroot.
#
#   ./deploy/deploy.sh                 # pulls origin/main, then syncs site/ -> webroot
#   ./deploy/deploy.sh --no-pull       # just syncs what is checked out
#
# Webroot is /var/www/wingsforshare-v2 (nginx root).  Files that exist only in
# the webroot (pack-studio Next.js app, favicon.ico) are preserved.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEBROOT="${WEBROOT:-/var/www/wingsforshare-v2}"

cd "$REPO"

if [[ "${1:-}" != "--no-pull" ]]; then
  git fetch origin main
  git reset --hard origin/main
fi

if command -v rsync >/dev/null 2>&1; then
  rsync -a --delete \
    --exclude 'pack-studio/' \
    --exclude 'favicon.ico' \
    --exclude 'README.md' \
    --exclude '.well-known/' \
    ./site/ "$WEBROOT"/
else
  # fallback without rsync: copy over the top (does not prune removed files)
  cp -a ./site/. "$WEBROOT"/
fi

echo "deployed $(git rev-parse --short HEAD) $(git log -1 --format='%s') -> $WEBROOT"
