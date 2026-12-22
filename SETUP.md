# Setup — spinning up a research-runbook project

Work through this in order. Steps 1–7 are all doable **before any training code exists**, and should be. Step 7 in particular is much easier to get right when there is no real run around to confuse a broken parser with a broken experiment.

---

## Step 1 — Establish the tier

What does one iteration cost, in wall-clock and in dollars?

| Tier | Iteration | Build |
|---|---|---|
| 1 | Minutes, free | Loop shape + a metric. Name the owner, then skip to step 8 and use light review. |
| 2 | Hours, free | Everything except gates, freeze list, power gate. |
| 3 | Hours, billed | All of it. |

Also answer now, because the rest of the setup depends on it:

- **What is the sub-60-second quick test?** The command that proves nothing is broken. If you cannot name one, that is the first thing to build.
- **What is the cheap proxy for the expensive eval?** You will iterate against the proxy and spend the expensive eval only on things that already look real.

---

## Step 2 — Answer the intake questions

`INTAKE.md`. Do it *with* the agent — the point is not the answers, it's the shared model. The four that most often go unanswered and most often hurt:

- What is the **control** for each metric? (Not the baseline arm — the control. What score does cheating get?)
- What is the **minimum publishable unit**?
- Which questions are **primary vs secondary**, and is the project still a success if the secondary dies?
- What is the **git workflow** for KEEP/DISCARD?

Also name the **owner** and set `REVIEW_LIMIT` at the top of the project's Makefile once step 3 creates it (intake #28–29).

Write the answers into `CLAUDE.md` as you go.

---

## Step 3 — Create the files

From the kit:

```bash
make init PROJECT=<name> DEST=/path/to/your-project
```

That copies the templates, substitutes `PROJECT` into the Makefile and the log header, appends `templates/gitignore`, and runs `git check-ignore` on `hypothesis_log.md`.

**If that check fails, `init` stops.** It has to. The KEEP/DISCARD workflow reverts failed experiments with `git restore`; a tracked log gets reverted along with the code, deleting the record of *why* you discarded it. That is the one failure the setup cannot let you walk past.

`init` never overwrites. If `CLAUDE.md`, `hypothesis_log.md`, `Makefile` or `review.awk` already exists in `DEST`, it stops before creating anything — it does not fill in the missing ones. Move the existing file aside, run `init`, then merge yours back in. Everything except `PROJECT` has a working default.

**Adding owner review to a project already under way.** Back up `hypothesis_log.md` first, since git can't restore it. Then:

1. Copy `review.awk`, add `runs.log` to `.gitignore`, and merge the review parts of the Makefile and `CLAUDE.md`.
2. Put `<!-- REVIEW STARTS HERE -->` on its own line after the last old entry. Work above it is listed as provisional but doesn't count toward the limit. Don't raise `REVIEW_LIMIT` to fit the backlog: every old entry you review would then make room for a new unreviewed one.
3. Have the agent group the old entries into claims, written above that line. Review a couple a week, starting with the ones your next experiments depend on. New evidence on an old claim makes it count again.
4. Run `make review` and check that the list matches what you expect.

Do this between runs. A queued `make` command reads the Makefile when it starts, so the new check applies to it.

---

## Step 4 — Define the log-line contract

Before writing code, decide what every run prints. See `CONVENTIONS.md` for the full contract; the short version:

```python
print(f"FINAL_RESULT: {metric}={value:.6f}")
print(f"GATE: {gate_id} value={v:.4f} threshold={t:.4f} verdict={'PASS' if ok else 'FAIL'}")
print(f"{DOMAIN}_DIAG: layer={i} key={v:.4f} ...")
```

Two decisions here that are hard to change later:

**Which diagnostic prefix, and what goes in it.** Ask: *what mechanism can my headline metric not observe?* nanoMoR's val_loss could not see router collapse. saccade's benchmark score could not see whether image tokens were crowding into text experts. That mechanism gets its own prefix, logged every run, with documented healthy ranges — including the ranges that look bad but aren't. Getting this wrong means running twenty experiments blind to the thing that was actually happening.

**Which controls ride along in the same line.** If a number is meaningless without its control, put them in one line. Not two lines, not a separate file. They will drift apart otherwise.

---

## Step 5 — Write the freeze list

*(Tier 2–3. Skip at tier 1.)*

In `CLAUDE.md`, under "Things the Agent Must NOT Change," list everything whose modification silently invalidates a previously measured baseline. Typical members:

- Harness / eval framework and its version
- Sampling parameters — every one, with values
- Precision (**never** compare a baseline at one precision to a treatment at another)
- Serving configuration, if batching affects results
- Any fixed probe or item set
- Benchmark items, once scored
- The measured baseline numbers themselves
- `hypothesis_log.md` — append only

For each, one clause on *what breaks*. "Frozen at Phase 0. All conclusions are deltas measured inside one harness" is enforceable by a reader. "Don't change the harness" is not.

Prose is the weak version. Mechanize it — a committed config hash plus a `make freeze-check` that refuses to launch on mismatch — as soon as the configs exist. Silent invalidation should become a loud failure.

---

## Step 6 — Wire the loop into the Makefile

The template ships the targets. What you supply is the entry points at the top:

```make
TRAIN ?= train.py
EVAL  ?= evaluate.py
```

Before those files exist, the run targets fail with a pointer to your spec instead of a traceback. That is deliberate: the Makefile goes live unchanged the day the code lands, and until then the inspection targets are already useful.

Targets, and what each is for:

| Target | Loop step |
|---|---|
| `make selftest` | 0 — verify the harness before the first run (step 7) |
| `make brief` | 1 — Current Best / Ruled Out / Open Questions |
| `make review` | 10 — claims and results awaiting the owner, and runs nobody logged |
| `make smoke EXP=<n>` | 4 — cheap sanity run, always before `exp` |
| `make exp EXP=<n>` | 5 — the run; refuses once `REVIEW_LIMIT` claims are unreviewed |
| `make eval` / `make probe` | 5 — same check as `exp`; evaluations produce claims too |
| `make monitor-cmd EXP=<n>` | 5 — reprint the Monitor command |
| `make gates-exp EXP=<n>` | 7 — every gate + verdict, non-zero exit on any FAIL |
| `make status-exp` / `result-exp` / `diag-exp` | 7 — inspection |
| `make ps` / `kill-exp` / `logs` | housekeeping |

---

## Step 7 — Verify the harness against a synthetic log

**Do this before the first real run.**

```bash
make selftest
```

It synthesizes a log containing every line format in the contract — using *your* `PROJECT` and `DIAG_PREFIX`, so it exercises the configuration you actually have rather than the one the template shipped with — and then asserts:

- `result-exp` extracts the `FINAL_RESULT`
- `diag-exp` extracts your `<DOMAIN>_DIAG:` lines
- `gates-exp` counts PASS and FAIL correctly, and **exits non-zero** when a gate fails
- `gates-exp` **also exits non-zero** on a missing log, on a log with no `GATE:` lines, and on a verdict that is neither PASS nor FAIL
- `review-check` blocks at `REVIEW_LIMIT`, counting results whatever their heading, signatures with no owner account, and claims that gained entries since they were signed
- A run refuses to overwrite an earlier run's log
- `review-check` lets an approved run through, and blocks if it can't read the log
- `hypothesis_log.md` is gitignored

Non-zero exit if any check fails, so it drops straight into CI.

The exit-code checks are the ones that earn their keep. A `gates-exp` that prints FAIL and exits 0 is worse than no gate — it looks like enforcement and isn't. And a gate that silently passes because you mistyped `EXP` is the same failure wearing a different hat: you get a clean run and no verdict, which reads exactly like success.

Every parsing bug you find here is one you would otherwise have found at the end of an expensive run, at the exact moment you were least equipped to tell "the parser is broken" from "the experiment failed."

---

## Step 8 — Run the loop

```
1. make brief                              — what is established, what is ruled out
2. Formulate ONE hypothesis, with a predicted direction
3. Minimal change: config over code, code over architecture
4. make smoke                              — no crash AND diagnostics non-degenerate
5. Launch in background; set the Monitor
6. While waiting: plan the next experiment or analyze the last one. Never sleep.
7. Collect. make gates-exp
8. Append to hypothesis_log.md
9. KEEP → commit. DISCARD → git restore
10. Repeat, until REVIEW_LIMIT claims await review. Then the owner reviews
```

**Step 5, mechanically** (Claude Code):

- Bash tool with `run_in_background: true`. **Not** a shell `&` — a backgrounded shell job is invisible to the harness and you lose completion notification.
- Then set a Monitor on the log. `make exp` prints the exact command; `make monitor-cmd EXP=<name>` reprints it.
- `--line-buffered` is not optional. Without it grep block-buffers in the pipe and the Monitor stays silent — configured, and never firing.

**Step 6 is where the loop earns its name.** Waiting is the budget you spend on thinking. Analyze the previous result properly, draft the next hypothesis, look at actual samples rather than only aggregate scores.

**Step 9 is not optional and is the step people drop.** The log is gitignored precisely so `git restore` can throw away a failed experiment's code while the record of why survives. Skip the write-up and you have thrown away the only durable output of a failed run.

**Step 10 is where a person catches up with the loop.** For each pending claim, the owner:

1. Reads **Explanation** and **Evidence against**, then opens at least one raw result, not only the summary. The grouping is the agent's interpretation, so ask what was left out.
2. Closes the explanation and writes **Owner account** in their own words: why the evidence supports the verdict, and what would change their mind.
3. Sets **Review** to `REVIEWED <name> <date> entries=<n>`, with the entry count from `make review`. Later entries reopen the claim.

If you can't write step 2, don't sign. Tell the agent what is unclear; the claim stays pending. If one more run would settle it, approve that run with `APPROVED="why"`. Don't ask the agent to draft the account, because writing it is how you find out whether you understood.

**Before a result moves to a more expensive phase**, present the evidence and take questions from someone with relevant expertise. If nobody is available, have the agent question you. Log the answers, and carry anything you couldn't answer into Open Questions.

**Every few experiments, do some of the research yourself.** Write the hypothesis, or fill in **Owner prediction** before you see the result. A wrong prediction shows you where your understanding is thin, and the practice keeps your judgment sharp enough to review the rest.

The agent can keep working between reviews, so this costs autonomy only when understanding falls behind. If you keep hitting the limit, slow the loop or ask for clearer claims before you raise it. Two claims reviewed properly beat six signed. The check can't tell who typed the review and can't see runs launched outside `make`; it relies on the rules in `CLAUDE.md` and on the owner being honest.

### Light review, for fast projects

When runs finish faster than you can review them, reviewing each result can't work. Use the same tools with a lighter touch:

- **One entry per question, not per run.** List every run it covers on the `**Runs**` line. Twenty quick runs count once.
- **A higher `REVIEW_LIMIT`.** 10 is a reasonable start.
- **Full review only for conclusions something depends on** (intake #30). The rest stay provisional.
- **At the limit, sort.** Review the conclusions you rely on. For the rest, the owner moves the single `<!-- REVIEW STARTS HERE -->` line below them (or adds it, the first time), which sets them aside as provisional.

The agent may move a conclusion up to full review at any time, and says so when a project has outgrown light review: runs got slower, money got involved, or results started feeding other work. It never moves anything down. The limit exists to slow the agent, so loosening it is the owner's call.

---

## Step 9 — Maintain

- **`Ruled Out` is as important as `Current Best`.** It is what stops session 9 from re-running session 3's dead end, and it only works if failures get written with the same specificity as successes. "9x at 720p, score 0.31 vs blind 0.28 — fails every stack-trace item while the aggregate looks survivable" beats "9x was bad."
- **Record the interpretation, not just the number.** The number is superseded by the next run. The interpretation is what compounds.
- **Update `CLAUDE.md` when a decision settles.** Move it from Open to Settled with the reason. An undocumented settled decision gets re-litigated by the next session, which is pure waste.
- **Append to `LESSONS.md` in this repo when the loop itself fails you.** That is the file that makes the next project cheaper.
