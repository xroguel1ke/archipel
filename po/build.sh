#!/bin/bash
# Compile po/<widget>/<lang>.po into the widgets (plasmoids/<widget>/contents/locale/…).
# The .mo files are committed, so install.sh needs no gettext. Run after editing a .po file.
# New language: copy any .po, set "Language:", translate the msgstr lines, run this script.
set -euo pipefail
cd "$(dirname "$0")/.."
for po in po/*/*.po; do
    app=$(basename "$(dirname "$po")"); lang=$(basename "$po" .po)
    out="plasmoids/$app/contents/locale/$lang/LC_MESSAGES"
    mkdir -p "$out"
    msgfmt --check -o "$out/plasma_applet_$app.mo" "$po"
done
echo "translations built: $(ls po/*/*.po | wc -l) files"
