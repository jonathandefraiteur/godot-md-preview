SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

.PHONY: help import editor smoke start check lint-comments

HELP_WIDTH := 16
GODOT ?= godot
START_FRAMES := 120
SMOKE_TIMEOUT := 90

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

##? Needs    Know that the plugin still hooks into the script editor of
##?          the installed Godot version, without opening a window.
##? Does     Starts the editor headless with MD_PREVIEW_SMOKE=1: the smoke
##?          plugin opens the sample files, checks the panel and the
##?          toggle, restores the sample, then quits with a non-zero code
##?          on failure.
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
##? Does     Fails if a GDScript line starts with a comment.
##? Usage    make lint-comments
lint-comments: ## Fail if a GDScript file contains comments
	@if grep -rnE '^\s*#' --include=*.gd addons; then exit 1; fi; \
		echo "No comments in GDScript files."

##? Needs    One command before each commit.
##? Does     Runs lint-comments, start and smoke in that order.
##? Usage    make check
check: lint-comments start smoke ## Run every check
