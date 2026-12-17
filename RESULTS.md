# Results

Run on 2026-12-17 against
[Akshats-git/remediation-playground](https://github.com/Akshats-git/remediation-playground),
with `mindev` built from minder `482ef3c4` and rules from
minder-rules-and-profiles `d850220`. 21 repository rules; the two release
rules (osps-le-02-02, osps-le-03-02) need a release entity and were not run.
Before the run, the playground had no rulesets, no `.gitignore`, and
secret-scanning push protection turned off (see section 5).

## 1. Dry run before any change

`results/20261217-213957-dry_run/summary.txt`

| Result | Rules |
| --- | --- |
| pass (11) | ac-02-01, br-01-01, br-01-03, br-03-01, br-03-02, do-01-01, do-02-01, gv-02-01, qa-01-01, qa-05-01, qa-05-02 |
| fail, has remediation (3) | ac-03-01 (rest), ac-03-02 (rest), br-07-01 (pull_request) |
| fail, no remediation (6) | do-04-01, gv-03-01, le-02-01, le-03-01, qa-01-02, vm-02-01 |
| skipped (1) | qa-02-01 |

Only 3 of 21 repository rules can remediate. The previews were:

- **ac-03-01 / ac-03-02:** a full `curl -X POST .../rulesets` with the JSON
  body, with the token shown as `$TOKEN`. Only visible at `--log-level debug`
  (mindersec/minder#7276).
- **br-07-01:** a JSON list of files to commit (`.gitignore`, mode `100644`).
  Only visible at `warn`; at info/debug the pull-request dry run panics
  (mindersec/minder#7271).

## 2. Apply (`remediate: on`)

`results/20261217-214022-on/`

| Rule | Preview | What happened | Match |
| --- | --- | --- | --- |
| ac-03-01 | POST ruleset "Prevent force push to default branch" | ruleset created, active | yes |
| ac-03-02 | POST ruleset "Prevent deletion of default branch" | ruleset created, active | yes |
| br-07-01 | commit `.gitignore` (9 lines, mode 100644) | [PR #1](https://github.com/Akshats-git/remediation-playground/pull/1) opened with exactly that file, committed as the token owner | yes |

In all three cases the command output still ended with
`Message: Error on execute / Details: ... evaluation failure: denied`. That is
the evaluation *before* remediation; nothing above debug level says the
remediation succeeded or what it created (no ruleset ID, no PR URL). You only
find out by re-running or looking on GitHub.

## 3. Re-check

`results/20261217-214050-dry_run/`

- ac-03-01 and ac-03-02 now **pass**.
- br-07-01 still **fails**: the fix is in an open PR, so it only counts once
  someone merges it. A local tool would need to say "fix proposed, waiting for
  merge" rather than report the same failure as before.
- **osps-qa-01-02 also passes now, though it has no remediation.** It accepts
  a `non_fast_forward` ruleset, which is exactly what the ac-03-01 fix
  created. It even flipped *during* the `on` run, because ac-03-01 ran earlier
  in the alphabetical loop. So fixing one rule can silently fix another, and
  the order rules run in changes what a single run reports.

After PR #1 was merged
(`results/assisted/20261217-221345-recheck-after-merge/`, assisted run),
br-07-01 passes too. Final tally: **15 pass, 5 fail, 1 skipped**, up from 11
pass. The 5 still failing (do-04-01, gv-03-01, le-02-01, le-03-01, vm-02-01)
have no remediation and need files a person has to write (support policy,
contributing guide, license, security policy).

## 4. Applying again when the ruleset exists but is disabled

`results/assisted/disabled-ruleset/disabled-ruleset-second-apply.log`
(assisted run)

With the force-push ruleset set to `enforcement: disabled`, ac-03-01 failed
again, and a second apply tried to `POST` a new ruleset with the same name.
GitHub refused: `422 Validation Failed: Name must be unique`, and the existing
ruleset stayed disabled. So this remediation can create a missing ruleset but
cannot repair one in the wrong state, and the rule stays failing.
minder-rules-and-profiles#471 describes the same 422 for a one-cycle delay
right after creation; here it doesn't go away.

## 5. Other things noticed

- **br-07-01 passes by default on new public repos.** It passes if either a
  `.gitignore` exists *or* secret-scanning push protection is enabled, and
  GitHub enables push protection by default on new public repos. Push
  protection had to be turned off for the pull-request remediation to fire;
  it was turned back on after the test.
- **Missing email permission gives a misleading error.** With a token that has
  `repo` but not `user:email`, the pull-request remediation fails with
  `GET https://api.github.com/user/emails: 404 Not Found`. GitHub answers a
  missing scope here with 404, so it reads like a missing endpoint. Adding the
  scope (`gh auth refresh -s user:email`) fixed it.
- `mindev ruletype test` can't read the `.rego` rule types directly
  (mindersec/minder#7526); `tools/rego2yaml` works around it.

## Takeaways for local remediation

> *Draft written by the AI assistant from the results above; I'm rewriting
> this section in my own words.*

- **A preview is only useful if it's easy to see.** The previews were
  accurate (all three matched what was applied), but each kind only shows up
  at a different log level, and one kind panics at the default. A local tool
  should print one structured plan for every remediation type by default.
- **After applying, report the result, not the old evaluation.** Every apply
  ended with "evaluation failure: denied". A local run should say what it
  changed (ruleset ID, PR URL) and re-evaluate, or at least say "re-run to
  confirm".
- **Remediations need to handle "exists but wrong", not just "missing".**
  The ruleset fix is create-only, so a disabled ruleset can never be repaired
  and every retry fails with 422. Updating in place (find by name, then
  PATCH) would make reruns safe, which matters more locally where people
  rerun often.
- **Rules aren't independent.** Fixing ac-03-01 also satisfied qa-01-02, and
  run order changed what one run reported. A local plan could show which other
  rules a fix is expected to affect, and evaluate everything before applying
  anything.
- **"Fixed" and "fix proposed" are different states.** A pull-request
  remediation only counts once someone merges it; until then the rule should
  show as pending, not failing.

Questions I'd like to explore with the mentors: should local remediation
reuse the server's action engine or have its own plan/apply step, and how
should it ask for and check token permissions up front (the `user:email`
404 case)?
