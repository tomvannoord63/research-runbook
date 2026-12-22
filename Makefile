# research-runbook — kit driver
#
# This Makefile scaffolds new research projects out of templates/. It is not the
# experiment driver — that is templates/Makefile, which init copies into your project.
#
#   make init PROJECT=saccade DEST=../saccade
#   make selftest

SHELL := /bin/bash
.DEFAULT_GOAL := help

TEMPLATES := templates

.PHONY: help init selftest

help: ## Show this help
	@echo "research-runbook — setup kit for running a coding agent as a research loop"
	@echo
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo "  make init PROJECT=saccade DEST=../saccade"
	@echo "  Then work through SETUP.md."
	@echo

init: ## Scaffold a new project. make init PROJECT=<name> DEST=<path>
	@set -eu; \
	 test -n "$(PROJECT)" || { \
	   echo ""; echo "  PROJECT is required."; \
	   echo "  make init PROJECT=saccade DEST=../saccade"; echo ""; exit 1; }; \
	 test -n "$(DEST)" || { \
	   echo ""; echo "  DEST is required."; \
	   echo "  make init PROJECT=saccade DEST=../saccade"; echo ""; exit 1; }; \
	 for f in CLAUDE.md hypothesis_log.md Makefile review.awk; do \
	   test ! -e "$(DEST)/$$f" || { \
	     echo ""; echo "  Refusing to overwrite $(DEST)/$$f"; \
	     echo "  init never clobbers. Move it aside, or pick a different DEST."; \
	     echo ""; exit 1; }; \
	 done; \
	 mkdir -p "$(DEST)"; \
	 test -d "$(DEST)/.git" || git -C "$(DEST)" init -q; \
	 sed -e 's|^PROJECT[[:space:]]*?=.*|PROJECT       ?= $(PROJECT)|' \
	     -e 's|^# <PROJECT> |# $(PROJECT) |' \
	     "$(TEMPLATES)/Makefile" > "$(DEST)/Makefile"; \
	 sed -e 's|\[PROJECT\]|$(PROJECT)|g' \
	     "$(TEMPLATES)/hypothesis_log.md" > "$(DEST)/hypothesis_log.md"; \
	 sed -e 's|\[project\]|$(PROJECT)|g' \
	     "$(TEMPLATES)/CLAUDE.md" > "$(DEST)/CLAUDE.md"; \
	 cp "$(TEMPLATES)/review.awk" "$(DEST)/review.awk"; \
	 cat "$(TEMPLATES)/gitignore" >> "$(DEST)/.gitignore"; \
	 git -C "$(DEST)" check-ignore -q hypothesis_log.md || { \
	   echo ""; \
	   echo "  FAILED: hypothesis_log.md is not ignored in $(DEST)."; \
	   echo "  The persistent log would be reverted by the first DISCARD, taking the"; \
	   echo "  record of why with it. Fix the .gitignore before going further."; \
	   echo ""; exit 1; }; \
	 echo ""; \
	 echo "  $(PROJECT) scaffolded in $(DEST)"; \
	 echo ""; \
	 echo "    CLAUDE.md           agent instructions — fill the [brackets]"; \
	 echo "    hypothesis_log.md   persistent memory — gitignored (verified)"; \
	 echo "    Makefile            experiment driver — PROJECT=$(PROJECT)"; \
	 echo "    review.awk          decides what still needs the owner's review"; \
	 echo "    .gitignore          appended"; \
	 echo ""; \
	 echo "  Next:"; \
	 echo "    cd $(DEST) && make selftest      verify the harness (setup step 7)"; \
	 echo "    then work through SETUP.md from step 1"; \
	 echo ""

selftest: ## Verify the shipped templates by scaffolding a throwaway project
	@set -eu; \
	 tmp=$$(mktemp -d); \
	 trap 'rm -rf "$$tmp"' EXIT; \
	 $(MAKE) -s --no-print-directory init PROJECT=kitselftest DEST="$$tmp/proj" >/dev/null; \
	 test -f "$$tmp/proj/CLAUDE.md" || { echo "  FAIL  init did not write CLAUDE.md"; exit 1; }; \
	 grep -q '^PROJECT       ?= kitselftest' "$$tmp/proj/Makefile" \
	   || { echo "  FAIL  init did not substitute PROJECT into the Makefile"; exit 1; }; \
	 grep -q 'kitselftest' "$$tmp/proj/hypothesis_log.md" \
	   || { echo "  FAIL  init did not substitute PROJECT into hypothesis_log.md"; exit 1; }; \
	 ! grep -q '\[project\]' "$$tmp/proj/CLAUDE.md" \
	   || { echo "  FAIL  init left a [project] placeholder in CLAUDE.md"; exit 1; }; \
	 $(MAKE) -s --no-print-directory -C "$$tmp/proj" selftest
