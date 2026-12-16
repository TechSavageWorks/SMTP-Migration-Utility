# Agent rules index

The detailed rules that used to live in [`AGENTS.md`](../../AGENTS.md), moved word for word on 2026-12-15 so `AGENTS.md` stays short enough for every agent to load whole (at most 16,000 characters). Nothing was deleted and these rules still apply. Before you change a feature, search this folder for the feature, file or function you are touching and read what it says.

## Adding a rule

Give a new rule the next free number (rule 1 if `rules/` does not exist yet), put its full text in `rules/` (ten rules per file: `001-010.md`, `011-020.md` ..., each rule headed by `<a id="rule-N"></a>` and `## Rule N: <title>`) and add its line under "Numbered rules" below, in the same pull request. Numbers never change or get reused. To change a moved section, edit its file here. Add a short line to `AGENTS.md` only when every change needs the rule; CI fails when `AGENTS.md` grows past 16,000 characters (`docs/REPOSITORY_STANDARDS.md` section 5).

## Sections still in AGENTS.md

- [Standing release rules](../../AGENTS.md#standing-release-rules)
- [What this is](../../AGENTS.md#what-this-is)
- [Project rules](../../AGENTS.md#project-rules)
- [Never re-run tests on unchanged code; release fast](../../AGENTS.md#never-re-run-tests-on-unchanged-code-release-fast)
- [Versions and releases](../../AGENTS.md#versions-and-releases)
- [Updates (UI and install)](../../AGENTS.md#updates-ui-and-install)
- [Tests](../../AGENTS.md#tests)
- [Layout](../../AGENTS.md#layout)
- [Branches](../../AGENTS.md#branches)
- [Telling the owner what matters](../../AGENTS.md#telling-the-owner-what-matters)
- [Cloud agent handoffs](../../AGENTS.md#cloud-agent-handoffs)

## Numbered rules

None yet.

## Moved sections

- [Guide, guidance and reports (1.1.0)](guide-guidance-and-reports-1-1-0.md)
- [Gotchas](gotchas.md)
