CT ?= ct
.PHONY: test test-ct stage check
test: test-ct
stage:
	@sh tests/stage.sh
test-ct: stage
	@"$(CT)" test build/stage/MissedThat --tests tests --client both
check:
	@mkdir -p build; for c in Vanilla Camelot; do grep -v '^## Interface' MissedThat/MissedThat_$$c.toc > build/$$c.toc; done
	@grep -qx '## Interface: 11509' MissedThat/MissedThat_Vanilla.toc && grep -qx '## Interface: 16001' MissedThat/MissedThat_Camelot.toc
	@diff build/Vanilla.toc build/Camelot.toc && echo "ok  both TOCs match"
