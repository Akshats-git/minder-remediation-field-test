# Results

Run on 2026-12-17 against
[Akshats-git/remediation-playground](https://github.com/Akshats-git/remediation-playground),
with `mindev` built from minder `482ef3c4` and rules from
minder-rules-and-profiles `d850220`. 21 repository rules; the two release
rules (osps-le-02-02, osps-le-03-02) need a release entity and were not run.

## 1. Dry run before any change

`results/20261217-190917-dry_run/summary.txt`

| Result | Rules |
| --- | --- |
| pass (11) | ac-02-01, br-01-01, br-01-03, br-03-01, br-03-02, do-01-01, do-02-01, gv-02-01, qa-01-01, qa-05-01, qa-05-02 |
| fail, has remediation (3) | ac-03-01 (rest), ac-03-02 (rest), br-07-01 (pull_request) |
| fail, no remediation (6) | do-04-01, gv-03-01, le-02-01, le-03-01, qa-01-02, vm-02-01 |
| skipped (1) | qa-02-01 |

Only 3 of 21 repository rules can remediate. The previews were:

- **ac-03-01 / ac-03-02:** a full `curl -X POST .../rulesets` with the JSON
  body, with the token shown as `$TOKEN`. Only visible at `--log-level debug`.
- **br-07-01:** a JSON list of files to commit (`.gitignore`, mode `100644`).
  Only visible at `warn`; at debug the same run panics after printing the PR
  title (#7271, recovered by the engine).

## 2. Apply (`remediate: on`)

`results/20261217-190943-on/`

- **ac-03-01 and ac-03-02:** two rulesets were created on the repo, matching
  the preview exactly.
- **br-07-01:** failed with
  `cannot get primary email: ... GET https://api.github.com/user/emails: 404 Not Found`.
  The token used (`gh auth token`) has `repo` but not `user:email`; GitHub
  answers a missing scope here with 404, so the error reads like a missing
  endpoint rather than a permission problem. Not yet re-run with a
  fine-grained PAT that has Email addresses (read).
- After a successful apply, the command output still ends with
  `Message: Error on execute / Details: ... evaluation failure: denied`.
  That reflects the evaluation *before* remediation; nothing above debug level
  says the remediation succeeded. You only find out by re-running.

## 3. Re-check

`results/20261217-191013-dry_run/`: ac-03-01 and ac-03-02 now **pass**;
br-07-01 still fails.

## 4. Applying again when the ruleset exists but is disabled

`results/idempotence/second-apply.log`

I set the force-push ruleset to `enforcement: disabled`, so ac-03-01 failed
again, and applied a second time. The remediation is a plain `POST`, so it
tried to create a new ruleset with the same name and GitHub refused:
`422 Validation Failed: Name must be unique`. The existing ruleset stayed
disabled. So this remediation can create a missing ruleset but cannot repair
one that exists in the wrong state, and the rule stays failing.
minder-rules-and-profiles#471 describes the same 422 for a one-cycle delay
right after creation; here it doesn't go away.

## 5. Other things noticed

- **br-07-01 passes by default on new public repos.** It passes if either a
  `.gitignore` exists *or* secret-scanning push protection is enabled, and
  GitHub enables push protection by default on new public repos. I had to turn
  push protection off to make the pull-request remediation fire at all.
- Right after turning push protection off, one dry run still reported br-07-01
  as passing; the next run failed as expected (GitHub API delay, same family as
  rules#471).
- `mindev ruletype test` can't read the `.rego` rule types directly
  (mindersec/minder#7526); `tools/rego2yaml` works around it.

## Still to do

- [ ] Re-run br-07-01 with a fine-grained PAT that has Email addresses (read),
      and compare the PR against the dry-run file list.
- [ ] Re-enable push protection on the playground afterwards.
- [ ] Re-run everything myself from a clean clone.

## My takeaways for local remediation

<!-- To be written by me after re-running it myself. -->
