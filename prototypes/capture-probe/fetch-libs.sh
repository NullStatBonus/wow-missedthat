#!/bin/sh
# Downloads the public libraries the prototype is tested against. They stay out of git (LibToast is All Rights Reserved).
set -eu
cd "$(dirname "$0")"
c=.cache; rm -rf "$c"; mkdir -p "$c"
get() { gh api "repos/$1/contents/$2?ref=$3" -H "Accept: application/vnd.github.raw" > "$c/$4"; }
get Torhal/LibToast-1.0 LibToast-1.0.lua ea3b33e LibToast-1.0.lua
get Torhal/LibToast-1.0 LibStub/LibStub.lua ea3b33e LibStub.lua
get WowRarity/Rarity Libs/LibSink-2.0/LibSink-2.0/LibSink-2.0.lua af5be85bbee86992621b9372efff92fbf5d5c115 LibSink-2.0.lua
get NullStatBonus/wow-keepthat KeepThat/Libs/AceConsole-3.0/AceConsole-3.0.lua 60b53925066bf50b017e1b24b4b6aa902352ca39 AceConsole-3.0.lua
for a in ProbeHostEarly ProbeHostLate ProbeUpgrade; do mkdir -p "addons/$a/Libs"; cp "$c"/*.lua "addons/$a/Libs/"; done
u=addons/ProbeUpgrade/Libs
sed -i.bak 's/^local MAJOR,MINOR = "AceConsole-3.0", 7/local MAJOR,MINOR = "AceConsole-3.0", 99/' $u/AceConsole-3.0.lua
sed -i.bak 's/^local SINK20_MINOR = .*/local SINK20_MINOR = 999999/' $u/LibSink-2.0.lua
sed -i.bak 's/^local MINOR = 16.*/local MINOR = 99/' $u/LibToast-1.0.lua
rm -f $u/*.bak
grep -c 'MINOR = .*99' $u/AceConsole-3.0.lua $u/LibSink-2.0.lua $u/LibToast-1.0.lua
