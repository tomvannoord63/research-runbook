# <PROJECT> — experiment driver
#
# Copied from the research-runbook template by `make init`. To adopt by hand:
#   1. Set PROJECT below.
#   2. Set the entry points (TRAIN/EVAL/PROBE) to whatever your code will be called.
#   3. Set DIAG_PREFIX to your domain diagnostic prefix (see research-runbook/CONVENTIONS.md).
#   4. Tune WATCH_PATTERN for your stack's crash strings.
# Everything else works unchanged.
#
# Inspection targets work before any code exists — they only parse the log conventions.
# Run targets check for their entry point and fail with a pointer rather than a traceback,
# so this file goes live unchanged the day the code lands.
#
# Usage:  make selftest                      # verify the harness before the first run
#         make exp EXP=e1-baseline WANDB=1
#         make gates-exp EXP=e1-baseline

SHELL := /bin/bash
.DEFAULT_GOAL := help

# --- configuration -----------------------------------------------------------------
PROJECT       ?= myproject
PY            ?= uv run python
LOGDIR        ?= /tmp
LOG            = $(LOGDIR)/$(PROJECT)-$(EXP).log
WANDB         ?= 0
WANDB_PROJECT ?= $(PROJECT)

# Your domain diagnostic prefix — the mechanism the headline metric cannot observe.
DIAG_PREFIX   ?= DOMAIN

# What a Monitor watches. Keep high-volume diagnostics OUT of this: one line per layer
# per checkpoint will bury a stack trace. Surface their health as a GATE: line instead.
WATCH_PATTERN ?= FINAL_RESULT|GATE:|Error|Traceback|CUDA out of memory

# Entry points. Change these here, not in the recipes.
TRAIN         ?= train.py
EVAL          ?= evaluate.py
PROBE         ?= probe.py

# How many claims (or results not yet tied to a claim) may await the owner's review before
# exp, eval and probe refuse to launch. The owner sets this; the agent never overrides it.
REVIEW_LIMIT  ?= 3
HLOG          ?= hypothesis_log.md
RUN_RECORD    ?= runs.log

WANDB_FLAG := $(if $(filter 1,$(WANDB)),--wandb --wandb-project $(WANDB_PROJECT) --wandb-name $(EXP),)
MAKE_Q     := $(MAKE) -s --no-print-directory

.PHONY: help setup brief exp smoke probe eval monitor-cmd status-exp result-exp \
        diag-exp gates-exp review review-check selftest logs ps kill-exp guard-EXP

# --- help --------------------------------------------------------------------------
help: ## Show this help
	@echo "$(PROJECT) — experiment driver"
	@echo
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo "  Vars: EXP (required for -exp targets), WANDB=1, LOGDIR=$(LOGDIR), PY='$(PY)'"

setup: ## Install dependencies
	@test -f pyproject.toml || { echo "no pyproject.toml yet"; exit 1; }
	uv sync

brief: ## Session bootstrap: Current Best, Ruled Out, Open Questions. Loop step 1
	@test -f hypothesis_log.md || { echo "no hypothesis_log.md — see research-runbook/SETUP.md"; exit 1; }
	@awk '/^## (Current Best|Ruled Out|Open Questions)/,/^---$$/' hypothesis_log.md
	@$(MAKE) -s --no-print-directory review

# --- guards ------------------------------------------------------------------------
guard-EXP:
	@test -n "$(EXP)" || { \
	  echo "EXP is required. Example: make $(firstword $(MAKECMDGOALS)) EXP=e1-baseline"; exit 1; }

define require
	@test -f $(1) || { \
	  echo ""; \
	  echo "  Not built yet: $(1)"; \
	  echo "  $(2)"; \
	  echo ""; exit 1; }
endef

# A missing log is always an error, never a silent pass. Every target that reads the log
# goes through this first, so "wrong EXP name" can never be mistaken for "nothing wrong."
define require_log
	@test -f $(LOG) || { \
	  echo ""; \
	  echo "  No log at $(LOG)"; \
	  echo "  Wrong EXP name, or the run never started. 'make logs' lists what exists."; \
	  echo ""; exit 1; }
endef

# --- human review ------------------------------------------------------------------
# review.awk decides what counts; its header has the rules. Any error reading the log is
# a refusal, never a pass.
REVIEW = awk -v runs="$(RUN_RECORD)" -f review.awk "$(HLOG)"

review: ## Claims and results awaiting the owner, plus runs nobody logged
	@test -f "$(HLOG)" || { echo "  no $(HLOG)"; exit 1; }
	@out=$$($(REVIEW)) || exit 1; \
	 show() { \
	   rows=$$(printf '%s\n' "$$out" | awk -F'\t' -v k="$$1" '$$1 == k { print "    " $$2 }'); \
	   if [ -n "$$rows" ]; then echo "  $$2"; echo "$$rows"; fi; }; \
	 n=$$(printf '%s\n' "$$out" | grep -c "^COUNT" || true); \
	 old=$$(printf '%s\n' "$$out" | grep -c "^OLDENTRY" || true); \
	 echo "  Awaiting owner review: $$n (runs stop at $(REVIEW_LIMIT))"; \
	 show COUNT "Counted:"; \
	 show OLD "Older claims, provisional, not counted:"; \
	 if [ "$$old" -gt 0 ]; then echo "  Older entries with no reviewed claim: $$old"; fi; \
	 show UNLOGGED "Launched, but not on any **Runs** line in the log:"; \
	 show NORESULT "Marked NO RESULT by the agent:"; \
	 show APPROVED "Launched past the limit with the owner's approval:"

review-check: ## Non-zero exit at REVIEW_LIMIT. Runs before exp, eval and probe
	@test -f "$(HLOG)" || { echo "  no $(HLOG)"; exit 1; }
	@out=$$($(REVIEW)) || { echo "  Can't read $(HLOG). Not launching."; exit 1; }; \
	 n=$$(printf '%s\n' "$$out" | grep -c "^COUNT" || true); \
	 if [ "$$n" -lt "$(REVIEW_LIMIT)" ]; then exit 0; fi; \
	 if [ -n "$${APPROVED:-}" ]; then echo "  Past the review limit, approved: $$APPROVED"; exit 0; fi; \
	 echo ""; echo "  $$n awaiting review, limit $(REVIEW_LIMIT). Not launching."; \
	 printf '%s\n' "$$out" | awk -F'\t' '$$1 == "COUNT" { print "    " $$2 }'; \
	 echo "  The owner reviews these in $(HLOG), or approves this one run:"; \
	 echo "  APPROVED=\"why it is needed\" (owner's decision only, recorded in $(RUN_RECORD))"; \
	 echo ""; exit 1

# tee would silently replace the earlier run's log, which is the evidence for whatever was
# concluded from it. LOGDIR is part of the check, so a batch can be rerun under its own names.
define fresh_log
	@test ! -e "$(LOG)" || { \
	  echo ""; echo "  $(LOG) already exists. Not overwriting it."; \
	  echo "  Use a new EXP name, or to rerun under the same names, a new LOGDIR."; \
	  echo ""; exit 1; }
endef

# Every launch is recorded, so a result that never reached the log still shows up in
# `make review`. APPROVED is read from the environment to survive quotes in the reason.
define record
	@printf '%s kind=%s exp=%s%s\n' "$$(date +%F)" $(1) "$(EXP)" \
	  "$${APPROVED:+ approved=$$(printf '%s' "$$APPROVED" | tr '\n' ' ')}" >> "$(RUN_RECORD)"
endef

# --- running -----------------------------------------------------------------------
# Launch these from the agent with the Bash tool and run_in_background:true — never with
# a shell '&', which detaches the job into invisibility (no completion notification).

exp: guard-EXP review-check ## Full run. make exp EXP=<name> [WANDB=1]
	$(call require,$(TRAIN),The training entry point.)
	$(call fresh_log)
	$(call record,exp)
	@$(MAKE) --no-print-directory monitor-cmd EXP=$(EXP)
	$(PY) -u $(TRAIN) --exp $(EXP) $(WANDB_FLAG) $(ARGS) 2>&1 | tee $(LOG)

smoke: guard-EXP ## Cheap sanity run, always before exp. Logs as <name>-smoke
	$(call require,$(TRAIN),The training entry point.)
	@$(MAKE) --no-print-directory monitor-cmd EXP=$(EXP)-smoke
	$(PY) -u $(TRAIN) --exp $(EXP) --smoke $(ARGS) 2>&1 | tee $(LOGDIR)/$(PROJECT)-$(EXP)-smoke.log

probe: guard-EXP review-check ## Diagnostics only, no training
	$(call require,$(PROBE),Diagnostic probe over the fixed probe set.)
	$(call fresh_log)
	$(call record,probe)
	@$(MAKE) --no-print-directory monitor-cmd EXP=$(EXP)
	$(PY) -u $(PROBE) --exp $(EXP) $(ARGS) 2>&1 | tee $(LOG)

eval: guard-EXP review-check ## Evaluate a checkpoint. make eval EXP=<name> CKPT=<path>
	$(call require,$(EVAL),Evaluation harness.)
	@test -n "$(CKPT)" || { echo "CKPT is required"; exit 1; }
	$(call fresh_log)
	$(call record,eval)
	$(PY) -u $(EVAL) --exp $(EXP) --checkpoint $(CKPT) $(ARGS) 2>&1 | tee $(LOG)

monitor-cmd: guard-EXP ## Print the log path and the Monitor command for a run
	@echo "log:     $(LOG)"
	@echo "monitor: tail -f $(LOG) | grep -E --line-buffered \"$(WATCH_PATTERN)\""
	@echo "         (--line-buffered is required: without it grep block-buffers in the"
	@echo "          pipe and the Monitor stays silent until the buffer flushes)"

# --- inspection (works before any code exists) --------------------------------------
status-exp: guard-EXP ## Tail the log
	$(call require_log)
	@tail -30 $(LOG)

result-exp: guard-EXP ## Last FINAL_RESULT line. Non-zero if the run printed none
	$(call require_log)
	@line=$$(grep -h "^FINAL_RESULT:" $(LOG) | tail -1); \
	 if [ -z "$$line" ]; then \
	   echo "  no FINAL_RESULT in $(LOG) — the run did not reach the end"; \
	   exit 1; \
	 fi; \
	 echo "$$line"

diag-exp: guard-EXP ## Last domain diagnostics
	$(call require_log)
	@out=$$(grep -h "^$(DIAG_PREFIX)_DIAG:" $(LOG) | tail -40); \
	 if [ -z "$$out" ]; then \
	   echo "  no $(DIAG_PREFIX)_DIAG lines in $(LOG)"; \
	   exit 0; \
	 fi; \
	 echo "$$out"

gates-exp: guard-EXP ## Every gate with value, threshold, verdict. Non-zero exit unless all PASS
	$(call require_log)
	@gates=$$(grep -h "^GATE:" $(LOG) || true); \
	 if [ -z "$$gates" ]; then \
	   echo "  no GATE: lines in $(LOG)"; \
	   echo "  a missing gate is not a passing gate — check that the run printed them"; \
	   exit 1; \
	 fi; \
	 echo "$$gates"; \
	 echo; \
	 passed=$$(printf '%s\n' "$$gates" | grep -cE "verdict=PASS([[:space:]]|$$)" || true); \
	 failed=$$(printf '%s\n' "$$gates" | grep -cE "verdict=FAIL([[:space:]]|$$)" || true); \
	 total=$$(printf '%s\n' "$$gates" | grep -c "^GATE:" || true); \
	 unknown=$$((total - passed - failed)); \
	 echo "  $$passed passed, $$failed failed"; \
	 if [ "$$unknown" -gt 0 ]; then \
	   echo "  $$unknown with no PASS/FAIL verdict — an unreadable gate is not a passing gate"; \
	 fi; \
	 if [ "$$failed" -gt 0 ]; then \
	   echo "  -> record the failure in hypothesis_log.md before changing anything"; \
	 fi; \
	 [ "$$passed" -eq "$$total" ]

# --- verification -------------------------------------------------------------------
# Setup step 7. Synthesizes a log using YOUR PROJECT and DIAG_PREFIX, so it verifies the
# configuration you actually have rather than the one the template shipped with.
selftest: ## Verify the log contract parses and that gates fail closed. Setup step 7
	@rc=0; base="$(LOGDIR)/$(PROJECT)-selftest"; \
	 printf '%s\n' \
	   "FINAL_RESULT: val_loss=3.141592" \
	   "GATE: selftest_pass value=80.1000 threshold=78.7000 verdict=PASS" \
	   "GATE: selftest_fail value=0.6200 threshold=0.7000 verdict=FAIL" \
	   "$(DIAG_PREFIX)_DIAG: layer=0 key=2.1000 ratio=0.7200" \
	   "COST: gpu_hours=1.00 usd=2.50 arm=selftest" > "$$base.log"; \
	 printf '%s\n' "FINAL_RESULT: val_loss=1.000000" > "$$base-nogates.log"; \
	 printf '%s\n' \
	   "GATE: selftest_pass value=80.1000 threshold=78.7000 verdict=PASS" \
	   "GATE: selftest_odd value=nan threshold=0.7000 verdict=ERROR" > "$$base-badverdict.log"; \
	 rm -f "$$base-missing.log"; \
	 say() { if [ "$$1" -eq 0 ]; then echo "  ok    $$2"; else echo "  FAIL  $$2"; rc=1; fi; }; \
	 echo; echo "  $(PROJECT) — harness selftest ($$base.log)"; echo; \
	 $(MAKE_Q) result-exp EXP=selftest 2>/dev/null | grep -q "^FINAL_RESULT:"; \
	   say $$? "result-exp extracts FINAL_RESULT"; \
	 $(MAKE_Q) diag-exp EXP=selftest 2>/dev/null | grep -q "^$(DIAG_PREFIX)_DIAG:"; \
	   say $$? "diag-exp extracts $(DIAG_PREFIX)_DIAG"; \
	 $(MAKE_Q) gates-exp EXP=selftest 2>/dev/null | grep -q "1 passed, 1 failed"; \
	   say $$? "gates-exp counts one PASS and one FAIL"; \
	 if $(MAKE_Q) gates-exp EXP=selftest >/dev/null 2>&1; \
	   then say 1 "gates-exp exits non-zero when a gate FAILs"; \
	   else say 0 "gates-exp exits non-zero when a gate FAILs"; fi; \
	 if $(MAKE_Q) gates-exp EXP=selftest-missing >/dev/null 2>&1; \
	   then say 1 "gates-exp exits non-zero on a missing log"; \
	   else say 0 "gates-exp exits non-zero on a missing log"; fi; \
	 if $(MAKE_Q) gates-exp EXP=selftest-nogates >/dev/null 2>&1; \
	   then say 1 "gates-exp exits non-zero when the log has no GATE: lines"; \
	   else say 0 "gates-exp exits non-zero when the log has no GATE: lines"; fi; \
	 if $(MAKE_Q) gates-exp EXP=selftest-badverdict >/dev/null 2>&1; \
	   then say 1 "gates-exp exits non-zero on an unrecognized verdict"; \
	   else say 0 "gates-exp exits non-zero on an unrecognized verdict"; fi; \
	 printf '%s\n' \
	   "### Note — older work" "FINAL_RESULT: x=1" "<!-- REVIEW STARTS HERE -->" \
	   "### Experiment 1 — signed" "**Review**: REVIEWED Ada 2026-01-01" "**Owner account**: because" \
	   "### Experiment 2 — signed, no account" "**Review**: REVIEWED Ada 2026-01-01" "**Owner account**:" \
	   "### Note — clean rerun, no fields" "FINAL_RESULT: x=1" \
	   "### Note — says no result, has one" "GATE: a verdict=PASS" "**Review**: NO RESULT" \
	   "### Note — really no result" "**Review**: NO RESULT" \
	   "### Claim C1 — signed for one entry, has two" "**Review**: REVIEWED Ada 2026-01-01 entries=1" "**Owner account**: because" \
	   "### Claim C2 — signed for its one entry" "**Review**: REVIEWED Ada 2026-01-01 entries=1" "**Owner account**: because" \
	   "### Eval a" "**Claim**: C1" "### Eval b" "**Claim**: C1, C2" > "$$base-review.log"; \
	 rcheck() { $(MAKE_Q) review-check HLOG="$$base-review.log" RUN_RECORD= APPROVED="$$2" REVIEW_LIMIT=$$1 >/dev/null 2>&1; }; \
	 if rcheck 4 ""; then t=1; else t=0; fi; \
	   say $$t "review-check blocks at the limit, counting notes, evals and reopened claims"; \
	 rcheck 5 ""; \
	   say $$? "review-check ignores signed, older and result-free entries"; \
	 rcheck 4 "owner's reason"; \
	   say $$? "review-check lets through a run the owner approved"; \
	 $(MAKE_Q) eval EXP=selftest CKPT=x EVAL=review.awk PY=true RUN_RECORD=/dev/null \
	   HLOG="$$base-review.log" REVIEW_LIMIT=99 2>&1 | grep -q "already exists"; \
	   say $$? "a run refuses to overwrite an earlier run's log"; \
	 printf '%s\n' '```' >> "$$base-review.log"; \
	 if rcheck 99 ""; then t=1; else t=0; fi; \
	   say $$t "review-check blocks when the log can't be read reliably"; \
	 if git check-ignore -q hypothesis_log.md 2>/dev/null; \
	   then say 0 "hypothesis_log.md is gitignored"; \
	   else say 1 "hypothesis_log.md is gitignored"; fi; \
	 rm -f "$$base.log" "$$base-nogates.log" "$$base-badverdict.log" "$$base-review.log"; \
	 echo; \
	 if [ "$$rc" -eq 0 ]; \
	   then echo "  harness verified — the contract parses and the gate fails closed."; \
	   else echo "  harness NOT verified — fix the FAILs before the first real run."; fi; \
	 echo; exit $$rc

logs: ## List experiment logs, newest first
	@ls -lt $(LOGDIR)/$(PROJECT)-*.log 2>/dev/null || echo "no logs in $(LOGDIR)"

# --- process management ------------------------------------------------------------
ps: ## Show running training/eval processes
	@pgrep -fl "$(TRAIN)|$(EVAL)|$(PROBE)" || echo "nothing running"

kill-exp: ## Kill all running training/eval processes
	@pkill -f "$(TRAIN)|$(EVAL)|$(PROBE)" && echo "killed" || echo "nothing running"
