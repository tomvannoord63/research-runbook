# research-runbook

Setup instructions for running a coding agent as a research loop: it forms a hypothesis, makes a minimal change, launches a run, reads a gate, records the verdict, and iterates — without a human in the seat for every step, but with a named human who understands and answers for every result it accepts.

The loop shape comes from Karpathy's autoresearch work. Everything on top of it was added across three projects with wildly different iteration costs, and **the additions are not decoration** — each exists because something specific broke, and what broke was almost always a consequence of one iteration getting more expensive. `LINEAGE.md` traces that, and marks where the borrowed framing ends and my own claims begin.

## The thesis

**The machinery a research loop needs is a function of what one iteration costs.**

| One iteration costs | What the loop needs |
|---|---|
| Minutes | A metric and a log. Karpathy's shape works as-is. |
| Hours | Persistent memory across sessions, background execution + monitoring, machine-parseable output. |
| Hours **and dollars** | Gates with pre-declared thresholds, derived seed counts, a frozen-config list, cheap proxies for iteration. |

**Find your tier first.** It is the first question in `INTAKE.md` and it determines everything else.

## Files

| File | What it's for |
|---|---|
| `SETUP.md` | The process, in order. Start here when spinning up a project. |
| `LINEAGE.md` | Where each piece came from and what broke to cause it. Read once. |
| `CONVENTIONS.md` | The log-line contract — `FINAL_RESULT:`, `GATE:`, `*_DIAG:`. The load-bearing piece. |
| `INTAKE.md` | Questions to answer before writing code. Have the agent answer them with you. |
| `LESSONS.md` | Failure modes of the loop itself, accumulated. Distinct from your project's failure modes. |
| `templates/` | `CLAUDE.md`, `hypothesis_log.md`, `Makefile`, `review.awk`, `gitignore` — copy and fill. |
| `Makefile` | `make init` scaffolds a project out of `templates/`; `make selftest` verifies them. |

## Quickstart

```bash
git clone https://github.com/tomvannoord63/research-runbook
cd research-runbook
make init PROJECT=myproject DEST=../myproject

cd ../myproject && make selftest
```

`init` copies the templates, substitutes `PROJECT`, appends the gitignore, and verifies that `hypothesis_log.md` is actually ignored — the one line the whole loop depends on. It refuses to overwrite anything, so it is safe to re-run.

`selftest` synthesizes a log in your own `DIAG_PREFIX` and checks that every inspection target parses it and that `gates-exp` fails closed. It is setup step 7, and it works before a single line of training code exists — which is the point. A parser bug found now is one you don't find at the end of an expensive run, at the exact moment you're least able to tell "the parser is broken" from "the experiment failed."

Then work through `SETUP.md`.

## The invariants

Everything else is negotiable. The first four make it a loop rather than a series of runs. The fifth keeps it from outrunning the person it works for:

1. **`hypothesis_log.md` is gitignored.** It has to survive the `git restore` that discards a failed experiment. This single line is the reason the loop has memory.
2. **Every run prints machine-parseable results.** The agent greps; it does not interpret prose it wrote earlier.
3. **Every verdict is KEEP or DISCARD, written down before moving on.** Including — especially — the failures. `Ruled Out` is what stops session 9 from re-running session 3's dead end.
4. **Never block on `sleep`.** Background the run, set a Monitor, and use the wait to plan the next experiment.
5. **No result is accepted until its owner can explain it.** The agent groups results into claims written to be checked. The owner records, in their own words, why the evidence holds and what would change their mind. Training, evaluation and probe runs refuse to launch once too many claims are unreviewed.

## Provenance

- **Karpathy — autoresearch.** The loop shape and the agent-as-researcher framing. Link in `LINEAGE.md`.
- **UseLeSs** — hierarchical RL, 17+ experiments over 6 sessions. First version of the persistent log, the `FINAL_RESULT:` convention, and the background-process pattern. *Private.*
- **[nanoMoR](https://github.com/tomvannoord63/nanoMoR)** — Mixture-of-Recursions on a nanochat base. `EXP=`-named runs, domain diagnostic prefixes, Monitor integration. *Public — the generation-1 examples can be checked against it.*
- **saccade** — vision grafting onto a 33B MoE. Gates with thresholds, derived seed counts, the freeze list, cheap-proxy discipline. *Private.*

Methodology only. No experimental results from any of these appear in this repo.

## License

MIT. See `LICENSE`.
