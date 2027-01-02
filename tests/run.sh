#!/bin/sh
set -e
command -v luac5.1 > /dev/null || { echo "luac5.1 is missing: the game's Lua 5.1 limits cannot be checked" >&2; exit 1; }
grep -v '^#' GoingForASong.toc | grep '\.lua' | tr -d '\r' | while read -r file; do luac5.1 -p "$file"; done
rm -f luac.out
luajit tests/test_logic.lua
luajit tests/test_bags.lua
out=$(timeout 120 luajit tests/smoke.lua 2>&1) || { printf "%s\n" "$out" | grep -v "^|cff" | tail -n 20; exit 1; }
printf "%s\n" "$out" | tail -n 1
