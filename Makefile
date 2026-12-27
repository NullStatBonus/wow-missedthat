CT ?= ct
.PHONY: test test-ct stage check plan screens package
test: test-ct
stage:
	@sh tests/stage.sh
test-ct: stage
	@"$(CT)" test build/stage/MissedThat --tests tests --client both
check:
	@mkdir -p build; for c in Vanilla Camelot; do grep -v '^## Interface' MissedThat/MissedThat_$$c.toc > build/$$c.toc; done
	@grep -qx '## Interface: 11509' MissedThat/MissedThat_Vanilla.toc && grep -qx '## Interface: 16001' MissedThat/MissedThat_Camelot.toc
	@diff build/Vanilla.toc build/Camelot.toc && echo "ok  both TOCs match"
	@v=MissedThat/Libs/LibThatThat-1.0; s=$$( (sha256sum $$v/LibThatThat-1.0.lua || shasum -a 256 $$v/LibThatThat-1.0.lua) 2>/dev/null | cut -d' ' -f1); test -n "$$s" && grep -q "$$s" $$v/Versions.lua && echo "ok  LibThatThat is the pinned file"
	@! grep -q "Release candidate" MissedThat/Libs/LibThatThat-1.0/Versions.lua || echo "note  LibThatThat is a release candidate: replace it before a release"
	@test -s MissedThat/Media/icon.tga && echo "ok  the icon is there"
# Checks the in-game test plans and writes the import text of each to build/<name>.ct.
plan: stage
	@set -e; for p in plans/*.yaml; do "$(CT)" validate $$p --strict --addon-src MissedThat; "$(CT)" compile $$p -o build/$$(basename $$p .yaml).ct; \
		"$(CT)" replay-flow $$p; "$(CT)" lines $$p --addon-src MissedThat --strict; "$(CT)" offline $$p --addons build/stage --client both; done
# Draws the window with invented notices, for a visual check.
screens: stage
	@"$(CT)" test build/stage/MissedThat --tests tests/render --client forever --render build/screens
# Builds the package that players install. It takes the committed files.
package:
	@sh tools/package.sh
