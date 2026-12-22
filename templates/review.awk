# What still needs the owner's review. Used by `make review` and `make review-check`.
#
#   awk -v runs=runs.log -f review.awk hypothesis_log.md
#
# Every "### " heading in the log is an entry, whatever it is called. An entry counts
# toward REVIEW_LIMIT unless one of these is true:
#   - it is reviewed: "**Review**: REVIEWED <name> <date>" AND text on "**Owner account**:"
#   - it names an existing claim ("**Claim**: C1"), so the claim is counted instead
#   - it says "**Review**: NO RESULT" and contains no result lines
#   - it sits above the line "<!-- REVIEW STARTS HERE -->" (older work: listed, not counted)
# A claim ("### Claim C1 — ...") is reviewed only for the number of entries the owner
# signed for: "**Review**: REVIEWED <name> <date> entries=4". A fifth entry reopens it.
#
# Output is "KIND<tab>text", KIND being COUNT, OLD, OLDENTRY, NORESULT, UNLOGGED or APPROVED.
# Exits 2 if the log can't be read reliably, which callers treat as a refusal.

function die(msg) { print "  " msg > "/dev/stderr"; bad = 1; exit 2 }

/^[ \t]*```/                         { fence = !fence }
cur && /^(FINAL_RESULT|GATE|[A-Z0-9_]+_DIAG):/ { result[cur] = 1 }
fence                                { next }
/^<!-- REVIEW STARTS HERE -->[ \t]*$/ { if (!start) start = NR; cur = 0; next }
/^(#|##) / || /^---/                 { cur = 0; next }
/^### / {
  cur = ++n; title[n] = substr($0, 5); line[n] = NR
  if ($2 == "Claim") {
    if ($3 !~ /^C[0-9]+$/) die("claim heading needs an id like C1: " $0)
    if ($3 in claim) die("two claims are called " $3)
    claim[$3] = n; id[n] = $3
  }
  next
}
/^\*\*Runs\*\*:/ {
  s = $0; sub(/^\*\*Runs\*\*:/, "", s); k = split(s, r, /[ \t,`]+/)
  for (i = 1; i <= k; i++) logged[r[i]] = 1
}
!cur { next }
/^\*\*Result\*\*: *[^ []/             { result[cur] = 1 }
/^\*\*Claim\*\*:/                     { s = $0; sub(/^\*\*Claim\*\*:/, "", s); link[cur] = s }
/^\*\*Review\*\*: NO RESULT/          { none[cur] = 1 }
/^\*\*Owner account\*\*: *[^ []/      { acct[cur] = 1 }
/^\*\*Review\*\*: REVIEWED [^ []/ {
  rev[cur] = 1; covers[cur] = 0
  if (match($0, /entries=[0-9]+/)) covers[cur] = substr($0, RSTART + 8, RLENGTH - 8) + 0
}

END {
  if (bad) exit 2
  if (fence) die("unclosed ``` in the log, so entries after it can't be read")

  for (e = 1; e <= n; e++) {
    if (e in id) continue
    k = split(link[e], c, /[ \t,]+/); found = 0; missing = 0
    for (i = 1; i <= k; i++) {
      if (c[i] == "") continue
      if (!(c[i] in claim)) { missing = 1; continue }
      found = 1
    }
    attached[e] = found && !missing
    if (attached[e]) {
      split("", seen)
      for (i = 1; i <= k; i++) if (c[i] != "" && !(c[i] in seen)) {
        seen[c[i]] = 1; m = claim[c[i]]; size[m]++
        if (line[e] > start) fresh[m] = 1
      }
    }
  }

  for (e = 1; e <= n; e++) {
    if (e in id) {
      if (rev[e] && acct[e] && covers[e] >= size[e]) continue
      note = " (" size[e] + 0 " entries"
      if (rev[e]) note = note ", review covers " covers[e]
      note = note ")"
      print ((line[e] > start || fresh[e]) ? "COUNT" : "OLD") "\t" title[e] note
    } else if ((rev[e] && acct[e]) || attached[e]) continue
    else if (line[e] < start) print "OLDENTRY\t" title[e]
    else if (none[e] && !result[e]) print "NORESULT\t" title[e]
    else print "COUNT\t" title[e]
  }

  if (runs != "") while ((getline l < runs) > 0) {
    split(l, f, " "); x = f[3]; sub(/^exp=/, "", x)
    if (x != "" && !(x in logged) && !(x in shown)) { shown[x] = 1; print "UNLOGGED\t" x " (" f[2] ", " f[1] ")" }
    if (l ~ / approved=/) print "APPROVED\t" l
  }
}
