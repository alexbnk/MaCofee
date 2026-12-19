#!/bin/bash
# Sets the public address of the web site in every file that needs the full URL
# (canonical link, social tags, structured data, sitemap, robots.txt).
# Usage: scripts/set-site-url.sh https://example.com/macoffee/
set -euo pipefail
cd "$(dirname "$0")/.."

NEW="${1:?usage: scripts/set-site-url.sh https://example.com/}"
NEW="${NEW%/}/"
OLD="$(cat web/.site-url)"

grep -rlF "$OLD" web --include='*.html' --include='*.xml' --include='*.txt' | while read -r file; do
    OLD="$OLD" NEW="$NEW" perl -pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' "$file"
done
printf '%s\n' "$NEW" > web/.site-url
echo "Site URL is now $NEW"
