BINARY_NAME := CheAppleNotesMCP

.PHONY: build release release-signed install clean test test-unit test-e2e

build:
	swift build

release:
	swift build -c release

# The files of a release, signed and notarized, in dist/. Nothing is published.
# Needs DEVELOPER_ID and NOTARY_PROFILE; see "Signing and Notarization" in the README.
release-signed:
	./scripts/release.sh all

install: release
	cp .build/release/$(BINARY_NAME) ~/bin/$(BINARY_NAME)
	chmod +x ~/bin/$(BINARY_NAME)
	codesign --force --sign - ~/bin/$(BINARY_NAME)
	@echo "Installed: ~/bin/$(BINARY_NAME)"

test:
	swift test

# Unit tests only — safe for CI (no Notes.app, no Automation permission).
test-unit:
	swift test --filter CheAppleNotesMCPTests

# E2E tests — requires Notes.app, Full Disk Access, and Automation permission
# for the debug binary. Run `make build` implicitly so the subprocess target
# is up to date, then probe FDA via grant-debug-fda.sh (non-blocking: the
# script exits 1 if FDA missing, prints instructions, and we continue so
# AS-fallback tests still run).
test-e2e: build
	@./scripts/grant-debug-fda.sh || true
	swift test --filter CheAppleNotesMCPE2ETests

clean:
	swift package clean
