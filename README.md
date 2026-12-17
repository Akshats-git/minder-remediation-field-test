# minder-remediation-field-test

A small local harness that runs Minder's OpenSSF Security Baseline (level 1)
repository rules against a test repository with
[`mindev ruletype test`](https://github.com/mindersec/minder/blob/main/docs/docs/how-to/mindev.md),
first with `remediate: dry_run` and then with `remediate: on`, so the
remediation preview can be compared with what actually happens.

I built it to get hands-on with remediation before the LFX "Minder: Local
Remediation" project. The test target is
[remediation-playground](https://github.com/Akshats-git/remediation-playground).
What I observed is in [RESULTS.md](RESULTS.md).

> **AI assistance:** the harness (`run-all.sh`, `tools/rego2yaml`) was written,
> and the runs on 2026-12-17 were executed, with an AI coding assistant
> (Claude Code) to meet an application deadline. The raw logs in `results/` are
> unedited apart from replacing local paths. I'm re-running every step myself.

## What's here

| Path | What it is |
| --- | --- |
| `run-all.sh` | Runs every repository rule, one rule per one-rule profile, and writes `summary.txt`, full logs and a readable `*.preview.txt` per rule |
| `tools/rego2yaml` | Converts the baseline `.rego` rule types to YAML using Minder's own `pkg/fileconvert`, because `mindev ruletype test -r` only reads YAML (mindersec/minder#7526) |
| `entity.yaml` | The repository entity (the playground repo) |
| `rules/`, `data-sources/` | Converted rule types and the two baseline data sources, from minder-rules-and-profiles `d850220` |
| `results/` | Raw output of each run |

## Reproduce

Needs Go, `jq`, a checkout of [minder](https://github.com/mindersec/minder) and
[minder-rules-and-profiles](https://github.com/mindersec/minder-rules-and-profiles).

```bash
# 1. Build mindev and the converter
(cd ../minder && go build -o ../minder-remediation-field-test/bin/mindev ./cmd/dev)
(cd tools/rego2yaml && go build -o ../../bin/rego2yaml .)   # expects minder checked out next to this repo

# 2. Convert the rule types and copy data sources
RT=../minder-rules-and-profiles/security-baseline/rule-types
./bin/rego2yaml -o rules $RT/github/*.rego $RT/common/*.rego
cp $RT/github/osps-ac-02-01.yaml rules/
cp ../minder-rules-and-profiles/security-baseline/data-sources/*.yaml data-sources/

# 3. Point entity.yaml at a repo you own, then
read -rs TEST_AUTH_TOKEN && export TEST_AUTH_TOKEN
./run-all.sh dry_run      # preview only
./run-all.sh on           # actually remediates: use a throwaway repo
./run-all.sh dry_run      # re-check
```

The token needs Administration (write), Contents (write), Pull requests
(write) and Metadata (read) on the test repo, plus the account permission
Email addresses (read) for pull-request remediations.

Two workarounds are built into `run-all.sh`: REST rules run at
`--log-level debug` because the curl preview is only logged at debug
(mindersec/minder#7276), and pull-request rules run at `warn` because the
pull-request dry run panics at info/debug (mindersec/minder#7271).
