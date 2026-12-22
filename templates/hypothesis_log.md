# Hypothesis Log — [PROJECT]

This file is **NOT tracked by git**. It accumulates across all experiments and survives the
`git restore` that discards a failed one. Read it before every experiment (`make brief`).
Update it after every experiment.

Verify it is actually ignored: `git check-ignore -v hypothesis_log.md`

<!-- The three sections below Current Best are what `make brief` prints. The awk range
     stops at the first `---`, so keep those separators in place. -->

---

## Current Best

> **Nothing established.** No baseline has been measured. Every number below is a
> placeholder, and no treatment result means anything until they are filled in.

```
Control / blind baseline:        NOT MEASURED
Self-measured baseline:          NOT MEASURED
Current best:                    NOT MEASURED
Chosen [main axis]:              UNDECIDED
Reviewed by owner:               NO — provisional
```

Reference only — **do not gate against these**: [published numbers, with the reason they
are context rather than targets].

---

## Session 1 — [theme] (YYYY-MM-DD)

```markdown
### Experiment N — YYYY-MM-DD
**Phase**:
**Hypothesis**: [specific predicted direction — not "try X" but "X will move Y in
direction Z because W"]
**Owner prediction**: [optional, owner only, written before the result is known]
**Change**: [exact config/code change, one variable]
**Result**: [paste the machine-parseable lines verbatim]
**Gates**: [gate_id: PASS|FAIL for every gate this run touched]
**Verdict**: KEEP / DISCARD
**Interpretation**: [why did this happen? this is the part that outlasts the number]
**Next**: [what this implies for the next run]
**Runs**: [every EXP name this entry reports]
**Claim**: [C1, or leave empty if it belongs to no claim yet]
```

Every `### ` heading is an entry and is counted by `make review`, whatever it is called:
experiment, eval, rerun or note. Use `####` for subheadings. An entry with no result in it
says `**Review**: NO RESULT`.

## Claims

What the owner reviews. A claim groups the entries that bear on one conclusion, for and
against. A result with no claim counts on its own until it has one.

```markdown
### Claim C1 — [the claim in one sentence]
**Evidence for**: [every entry that supports it]
**Evidence against**: [every entry that cuts against it, or "none found" and where you looked]
**Explanation**: [3-5 sentences, plain language, for someone who has not read the code: what
was done, what happened, why you think so, and the weakest link in that reasoning]
**Check it yourself**: [the shortest path to the raw evidence: commands, file:line, samples]
**Would change this conclusion**: [a specific observation that would show it is wrong]
**Review**: PENDING
**Owner account**:
```

<!-- The owner, never the agent, fills in Owner prediction, Review and Owner account:
     **Review**: REVIEWED <name> <YYYY-MM-DD> entries=<how many entries make review shows>
     **Owner account**: in your own words, why the evidence supports the claim and what
     would change your mind. Start it on the same line. If you cannot write it, leave the
     claim PENDING and tell the agent what is unclear.
     Adding an entry to a reviewed claim reopens it. -->

---

## Ruled Out

*Tested and conclusively dead, with the reason. This section is what stops a later session
re-running a dead end — it only works if failures are written down as carefully as
successes.*

*Be specific. "9x at 720p, score 0.31 vs blind 0.28 — fails every stack-trace item while
the aggregate looks survivable" beats "9x was bad." The interpretation is what transfers;
the number will be superseded.*

---

## Open Questions

*Things worth investigating, not yet tested. Carry the unanswered items from research-runbook/INTAKE.md in
here on day one. Mark answered ones with strikethrough and the answer rather than deleting
them — "we already checked that" is itself a finding.*

1.
2.
