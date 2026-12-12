SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

.PHONY: help import editor test smoke start check lint-comments screenshots package

HELP_WIDTH := 16
GODOT ?= godot
START_FRAMES := 120
SMOKE_TIMEOUT := 90
TEST_TIMEOUT := 300
OWN_CODE := addons/md_preview addons/md_preview_smoke tests
VERSION = $(shell sed -n 's/^version="\(.*\)"/\1/p' addons/md_preview/plugin.cfg)
PACKAGE_NAME := markdown-mermaid-preview
SCREENSHOT_SIZE := 1600x1000
SCREENSHOT_DIR := docs/images

##@ Help

##? Needs    Find out what this repository can do, or recall the exact
##?          syntax of a command without opening the Makefile.
##? Does     Without arguments: lists targets grouped by section. With
##?          TARGET: prints the full details of one target.
##? Usage    make help
##?          make help TARGET=<target>
help: ## Show this help
	@if [ -n "$(TARGET)" ]; then \
		awk -v t='$(TARGET)' ' \
			/^##\? / { block = block "  " substr($$0, 5) "\n"; next_line = 1; next } \
			$$0 ~ "^" t ":" && /## / { \
				summary = $$0; sub(/.*## /, "", summary); \
				printf "\n\033[1m%s\033[0m — %s\n\n%s\n", t, summary, block; \
				found = 1; exit \
			} \
			{ if (!next_line) block = ""; next_line = 0 } \
			END { if (!found) printf "\033[31mUnknown target: %s\033[0m\n", t } \
		' $(MAKEFILE_LIST); \
	else \
		awk 'BEGIN { FS = ":.*?## " } \
			/^##@ / { printf "\n\033[1m%s\033[0m\n", substr($$0, 5); next } \
			/^[a-zA-Z0-9_-]+:.*?## / { printf "  \033[36m%-$(HELP_WIDTH)s\033[0m %s\n", $$1, $$2 } \
		' $(MAKEFILE_LIST); \
		printf '\n\033[2mTarget details: make help TARGET=<target>\033[0m\n'; \
	fi

##@ Setup

##? Needs    Make the project usable after a clone: Godot builds its
##?          .godot/ cache and the .uid files on first import.
##? Does     Runs Godot without a window to import the project.
##? Usage    make import
##?          make import GODOT=/path/to/godot
import: ## Import the project resources
	@$(GODOT) --headless --path . --import

##@ Development

##? Needs    Try the plugin by hand: open a .md file from the FileSystem
##?          dock and look at the preview beside the script editor.
##? Does     Opens this development project in the Godot editor.
##? Usage    make editor
editor: ## Open the project in the Godot editor
	@$(GODOT) --path . --editor

##@ Checks

##? Needs    Check the pure logic and the Mermaid rendering without the
##?          editor. Rendering tests are pending when no Chromium-based
##?          browser is installed.
##? Does     Runs every test_*.gd under tests/ with GUT, in simulated time.
##? Usage    make test
##?          make test GODOT=/path/to/godot
test: ## Run the GUT tests
	@timeout $(TEST_TIMEOUT) $(GODOT) --headless --path . --fixed-fps 60 -s res://addons/gut/gut_cmdln.gd

##? Needs    Know that the plugin still hooks into the script editor of
##?          the installed Godot version, without opening a window.
##? Does     Starts the editor headless with MD_PREVIEW_SMOKE=1: the smoke
##?          plugin opens the sample files, checks the panel, the toggle
##?          and the diagrams, closes the files without saving, then quits
##?          with a non-zero code on failure.
##? Usage    make smoke
smoke: ## Run the editor smoke test
	@output=$$(MD_PREVIEW_SMOKE=1 timeout $(SMOKE_TIMEOUT) $(GODOT) --headless --editor --path . 2>&1) && status=0 || status=$$?; \
		grep -E 'PASS|FAIL|Smoke test' <<< "$$output" || true; \
		if grep -qE 'SCRIPT ERROR|Parse Error' <<< "$$output"; then grep -E 'ERROR|at:' <<< "$$output"; exit 1; fi; \
		exit $$status

##? Needs    Catch errors and warnings raised when the editor loads the
##?          plugin, outside of any test.
##? Does     Starts the editor headless for a few frames and fails if any
##?          error or warning is printed.
##? Usage    make start
start: ## Start the editor headless and fail on errors or warnings
	@output=$$($(GODOT) --headless --editor --path . --quit-after $(START_FRAMES) 2>&1); \
		if grep -E 'ERROR|WARNING' <<< "$$output"; then exit 1; fi; \
		echo "Editor started without errors or warnings."

##? Needs    Keep the code free of comments: explanations live in docs.
##? Does     Fails if a GDScript line of this project starts with a comment.
##?          Third-party addons such as GUT are not checked.
##? Usage    make lint-comments
lint-comments: ## Fail if a GDScript file contains comments
	@if grep -rnE '^\s*#' --include=*.gd $(OWN_CODE); then exit 1; fi; \
		echo "No comments in GDScript files."

##? Needs    One command before each commit.
##? Does     Runs lint-comments, start, test and smoke in that order.
##? Usage    make check
check: lint-comments start test smoke ## Run every check

##@ Release

##? Needs    Refresh the README screenshots after a visual change.
##? Does     Opens the editor three times, in English, on the samples (split
##?          view, diagrams in preview-only mode, stacked view), saves a
##?          screenshot each time in docs/images/ and closes the editor. A
##?          window shows on screen for a few seconds each time.
##? Usage    make screenshots
screenshots: ## Regenerate the README screenshots
	@MD_PREVIEW_SCREENSHOT=$(CURDIR)/$(SCREENSHOT_DIR)/split.png MD_PREVIEW_SCREENSHOT_MODE=split \
		$(GODOT) --language en --path . --editor --resolution $(SCREENSHOT_SIZE)
	@MD_PREVIEW_SCREENSHOT=$(CURDIR)/$(SCREENSHOT_DIR)/diagrams.png MD_PREVIEW_SCREENSHOT_MODE=preview \
		MD_PREVIEW_SCREENSHOT_FILE=diagrams.md MD_PREVIEW_SCREENSHOT_ANCHOR=sequence \
		$(GODOT) --language en --path . --editor --resolution $(SCREENSHOT_SIZE)
	@MD_PREVIEW_SCREENSHOT=$(CURDIR)/$(SCREENSHOT_DIR)/stacked.png MD_PREVIEW_SCREENSHOT_MODE=stacked \
		MD_PREVIEW_SCREENSHOT_ANCHOR=tables \
		$(GODOT) --language en --path . --editor --resolution $(SCREENSHOT_SIZE)

##? Needs    The archive to attach to a release or to upload to the Asset
##?          Store, with the plugin only.
##? Does     Builds dist/markdown-mermaid-preview-<version>.zip from the
##?          last commit with git archive: files marked export-ignore in
##?          .gitattributes (tests, samples, docs, dev tools) are left out.
##?          Uncommitted changes are not included.
##? Usage    make package
package: ## Build the release archive from the last commit
	@mkdir -p dist
	@git archive --format=zip --prefix=$(PACKAGE_NAME)-$(VERSION)/ -o dist/$(PACKAGE_NAME)-$(VERSION).zip HEAD
	@echo "dist/$(PACKAGE_NAME)-$(VERSION).zip"
