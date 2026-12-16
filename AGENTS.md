# Agent instructions

## Reference material first, and license exposure

Retrocore is MIT-licensed, and nothing may go into it that would need that license to change. Every machine, chip,
device, format and ROM source is designed from reference material first:

- **The primary source is the documentation**: the maker's manuals, data sheets, schematics and technical
  references, published specifications, and the dumps' own contents. Design each part and write its tests from
  these, and record in the code or the plan which document, section or sheet each behavior comes from. A backlog
  plan names the documents and puts copies in the private `plans` repository (`RetroCore/assets/docs/<machine>`)
  before implementation starts.
- **Permissively licensed emulators come second** (MIT, BSD, zlib, Apache; check the license of every file read,
  such as MAME's `// license:` line, not just the repository's). Read one only after the part's documentation-based
  design and tests exist, to check them or to settle what the documents leave open. Don't port or translate it. A
  part checked against one credits it, whether or not anything changed: a THIRD-PARTY-NOTICES entry and a remark on
  the class saying what was compared.
- **Copyleft code is never read**: GPL, AGPL and LGPL sources, and any file whose license is unclear. Don't open,
  quote, port or paraphrase it, even for facts. It may only be run as a separate program, as a trace oracle or a
  server, and compared by behavior. If copyleft code was read by mistake, say so in the change, and take the facts
  again from the documents.
- **Vendor listings and sources** (Xerox's microcode, Apple's and Coleco's listings) give names and facts only, as
  [ConvertingSources.md](docs/ConvertingSources.md) says, and stay out of the repository.

## Assembly sources

Retrocore's sources are being converted for developers new to the old platforms: names say what things are, and
the names manuals and listings used are kept as historical names (`;; Also:`), so old documents and code still lead
to the right definitions. Before writing, converting or disassembling assembly, read
[ConvertingSources.md](docs/ConvertingSources.md) (the philosophy, the method and the rules learned so far), the
[style guide](docs/AssemblyStyle.md) and the [conversion logs](docs/conversions/README.md), and use the
[native-assembly](.claude/skills/retrocore-native-assembly/SKILL.md) and
[disassembly](.claude/skills/retrocore-disassembly/SKILL.md) skills.

## Pascal sources

The SDK's Apple Pascal sources follow [PascalStyle.md](docs/PascalStyle.md): each compiles back to Apple's segments,
fits every version's Editor, and keeps historical names in `(** *)` comments' `Also:` sections. Read it before
writing or converting one; `PascalSourceTests.SdkSourcesPassTheLint` checks the style.

## Native AOT PGO maintenance

Windows x64 Release Desktop publishing uses a bundled application PGO profile. Before changing 6502
execution, Apple II memory/video/audio/device stepping, Desktop/debug-host hot paths, the .NET
SDK/compiler or publish settings, or training workloads, read the
[PGO maintenance checklist](.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance).

Assess whether the profile needs refreshing; do not silently assume an old profile remains effective.
Refresh the binary profile and its provenance together using the scripts, and validate correctness and
product performance before accepting them. Documentation-only and cosmetic changes do not require retraining.
State the refresh/validation decision in the change summary; if training is unavailable, report that limitation.

## Before external review

For behavioral changes, use [pre-pr-self-review](.claude/skills/pre-pr-self-review/SKILL.md) before publishing the first reviewable version. Route media save/eject/replace/recovery work through [retrocore-media-lifecycle](.claude/skills/retrocore-media-lifecycle/SKILL.md), and emulator, dialect, format, memory-map, or ROM-contract changes through [retrocore-conformance](.claude/skills/retrocore-conformance/SKILL.md). For extension changes involving actual editor interaction, follow the evidence guidance in [retrocore-self-host](.claude/skills/retrocore-self-host/SKILL.md).

Sweep before the pull request, so one change is one PR rather than a trail of follow-ups:

- When a change renames or retires a name, or corrects a documented fact or decision, first search the whole repository for it (sources, `Software/`, C#, tests, docs, comments, tables and logs), and fix in the same PR every hit that still states the old name or claim as current. Leave what is meant to keep it: historical names (`Also:`), quotations, files a conversion plan leaves on old names, files another agent owns, and the history in dated records ([Changing a log later](docs/conversions/README.md#changing-a-log-later) says how to note a change there). This is the general form of [ConvertingSources.md](docs/ConvertingSources.md)'s "Old names left behind" check.
- Fold in what reviewers find of the same name or fact, rather than offering it as the next PR; other findings follow copilot-review-loop and pre-pr-self-review as usual.
- Where the sweep would break copilot-review-loop's limits (about 3,000 changed lines, shared code in its own PR, stacks at most two deep), split it into PRs within them, and say in each PR's description which PRs carry the rest of the sweep.
- If a hit's fix is not clearly this change's (another area, an owner's decision), ask once before opening the PR when someone can answer; otherwise leave it and say so in the PR.

Report commands and outcomes accurately: a skipped fixture is not a pass, and an external review's resolution state is not independent proof of a fix. Use the applicable existing specialized skill rather than duplicating its procedure.

To size and stack pull requests and take them through Copilot's review, use [copilot-review-loop](.claude/skills/copilot-review-loop/SKILL.md): read every thread and the newest review's summary, resolve only answered threads, and wait for Copilot's review of the head. Two of its gates are easy to skip, so they are repeated here:

- Before requesting Copilot's first review, have the whole diff reviewed independently, by a reviewer that is given the diff but not your conclusions.
- After three Copilot rounds on one PR, or once fixes start breaking other things, stop fixing finding by finding and run that independent full review again.

When woken by pull-request activity (reviews, comments, CI), follow [steward](.claude/skills/steward/SKILL.md), which leads into copilot-review-loop. Where these skills and generic pull-request guidance differ, these skills win. If a skill named in this file is not in your checkout, because the branch predates it, read it from the default branch (`git fetch origin main`, then `git show origin/main:.claude/skills/<name>/SKILL.md`) rather than proceeding without it.
