#!/bin/sh
# Copies the addon files into the WoW Forever AddOns folder.
set -eu
dest="${1:-$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns}/GoingForASong"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$dest/Media"
cp "$here/GoingForASong.toc" "$here/Logic.lua" "$here/Core.lua" "$here/Skin.lua" "$here/UI.lua" "$here/Options.lua" "$here/Mail.lua" "$here/Auction.lua" "$here/Minimap.lua" "$here/Bindings.xml" "$dest"/
cp "$here/Media/icon.png" "$dest/Media/"
echo "installed to $dest"
