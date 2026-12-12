#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."
site=.github/docs-site/public
mkdir -p "$site/docs"

pandoc --from=gfm-raw_html --standalone --metadata=pagetitle:"DevOps Bootcamp Project" \
  --lua-filter=.github/docs-site/links.lua --output="$site/index.html" README.md
pandoc --from=gfm-raw_html --standalone --metadata=pagetitle:"Seni bina" \
  --lua-filter=.github/docs-site/links.lua --output="$site/architecture.html" architecture.md

cp docs/web_saiful-izam.png docs/monitoring_saiful-izam.png "$site/docs/"
cp vpc-design.png "$site/"
