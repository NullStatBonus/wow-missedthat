#!/bin/sh
# Puts the addon next to the invented senders and the real libraries of the prototype. The libraries are downloaded once.
set -eu
cd "$(dirname "$0")/.."
probe=prototypes/capture-probe
[ -f $probe/addons/ProbeUpgrade/Libs/LibSink-2.0.lua ] || sh $probe/fetch-libs.sh
rm -rf build/stage; mkdir -p build/stage
cp -R MissedThat $probe/addons/Probe* build/stage/
# The real addon needs no other addon. The tests want one that brings the libraries early.
for toc in build/stage/MissedThat/*.toc; do { echo '## OptionalDeps: ProbeHostEarly'; cat "$toc"; } > "$toc.new"; mv "$toc.new" "$toc"; done
