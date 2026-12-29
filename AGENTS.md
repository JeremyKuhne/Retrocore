# Agent instructions

## Reference material first, and license exposure

Retrocore is MIT-licensed, and nothing may go into it that would need that license to change. New machines, chips,
devices, formats and ROM sources, and parts being reworked, are designed from reference material first.
[XeroxAltoHardware.md](docs/XeroxAltoHardware.md#how-it-is-designed) is a worked example.

- **The documentation is the primary source**: the maker's manuals, data sheets, schematics and technical
  references, published specifications, articles and books the plan lists, and the dumps' contents (read, never
  committed, but for the dots of a printer's characters, which its font needs exactly). Design each part and write its tests from these, and record in the code or the plan which document,
  section or sheet each behavior comes from. A backlog plan names the documents and copies them into the private
  `plans` repository (`RetroCore/assets/docs/<folder>`) before implementation starts; without access to it, record
  what is missing and ask the owner. Where no documentation exists (homebrew boards, undocumented behavior), say so
  in the plan and ask the owner before going to an emulator for it.
- **Permissively licensed emulators come second**: code under MIT, BSD-2-Clause, BSD-3-Clause, ISC, zlib or Apache-2.0
  (whose NOTICE text then goes into THIRD-PARTY-NOTICES). Any other license, including custom ones, is not read until
  the owner decides, and a file whose license can't be determined is treated as copyleft. Check a file's license from
  its first lines only (MAME gives one per file: `head -3` or a search for `// license:`; a file with no license line of
  its own falls under its repository's LICENSE), and stop there unless it is on that list. Read a permissive emulator
  only after the part's documentation-based design and tests exist, to check them or to settle what the documents leave
  open, and never port or translate it. Running any emulator as a program, as an oracle, is allowed at any time; where
  it and the documents differ, the documents decide.
- **Attribution follows what was learned.** When a permissive source taught something the reference material does
  not cover, and the implementation uses it, credit it: a THIRD-PARTY-NOTICES entry in the shape of the existing
  MAME ones (entry 15: the version or commit, the files, what was taken, the holders and the license text), and a
  remark on the class or source file saying what came from it. Reading code only to confirm what the documents
  already say is fact checking, and needs no credit.
- **Copyleft code is never read**: GPL, AGPL and LGPL sources. Don't open, quote, port or paraphrase them, even for
  facts, and don't take facts from summaries, comments or search snippets of them. They may only be run as separate
  programs (an oracle, a server) and compared by behavior; copyleft test programs and data may be run unmodified as
  test inputs fetched outside the repository, as the FUSE, ZEXALL and Klaus Dormann tests are. If copyleft code was
  read by mistake, say so in the change, and have the facts taken again from the documents by an agent that hasn't
  seen it; what the documents don't settle stays open for the owner.
- **Existing work stays as it is.** Code that already follows MAME's BSD-3 sources keeps its credits. A class that
  says it takes something from an emulator but has no THIRD-PARTY-NOTICES entry gets one when it is next changed.
- **Vendor listings and sources** used for checking (Xerox's microcode, Apple's and Coleco's listings) give names and
  facts only and stay out of the repository, as [ConvertingSources.md](docs/ConvertingSources.md) says; it also says
  what vendor-derived code the ROM sources may carry, and MIT-licensed vendor code such as Microsoft's BASIC is carried
  with its license.

## Assembly sources

Retrocore's sources are being converted for developers new to the old platforms: names say what things are, and
the names manuals and listings used are kept as historical names (`;; Also:`), so old documents and code still lead
to the right definitions. Before writing, converting or disassembling assembly, read
[ConvertingSources.md](docs/ConvertingSources.md) (the philosophy, the method and the rules learned so far), the
[style guide](docs/AssemblyStyle.md) and the [conversion logs](docs/conversions/README.md), and use the
[native-assembly](.claude/skills/retrocore-native-assembly/SKILL.md) and
[disassembly](.claude/skills/retrocore-disassembly/SKILL.md) skills.

## Media libraries

To build or fill in a library of disks and tapes for someone, use the
[media-library](.claude/skills/retrocore-media-library/SKILL.md) skill.

## Pascal sources

The SDK's Apple Pascal sources follow [PascalStyle.md](docs/PascalStyle.md): each compiles back to Apple's segments,
fits every version's Editor, and keeps historical names in `(** *)` comments' `Also:` sections. Read it before
writing or converting one; `PascalSourceTests.SdkSourcesPassTheLint` checks the style.

## Performance regressions

Tests check that machines are right, not that they're fast, so a slowdown merges unnoticed. Consider it whenever a change
touches code that runs every clock, instruction or memory access: processors, shared chips, buses, machine and debug
target stepping, video and sound.

- **Think about the machines the change isn't for.** A feature for one model often sits on a path that others share. The
  Apple IIc Plus slowed every Apple IIe by 11%, and the R800 slowed several Z80 machines by 4-7%.
- **Keep rare cases off the common path:** choose once at construction, use a rare branch that's already there, or move the
  work to its own method. Let idle devices sleep until something wakes them, rather than asking them every clock.
  For a device that is busy when nothing looks at it, follow [OnDemandDevices.md](docs/OnDemandDevices.md).
- **Measure when the risk is real:** compare the machines that share the code, before and after, and give the numbers in the
  change summary. If you didn't measure, say so.

From time to time, assess the baselines of all the machines too, as
[Assessing baselines](.claude/skills/performance-testing/overlay.md#assessing-baselines) says.

## Native AOT PGO maintenance

Windows x64 Release Desktop publishing uses a bundled application PGO profile, trained on machines of every family. Editing a
method that runs on every clock, instruction or memory access loses its tuning, on any of them, and no test shows it. Before
changing one, or the .NET SDK, the publish settings or the training workloads, read
[when to refresh the profile](.claude/skills/performance-testing/overlay.md#when-to-refresh).

In short: time the machines that run it before and after. Within about 5%, leave the profile. If one is slower than that,
retrain, or say that a refresh is owed. Retrain once for a group of related changes. Refresh the binary profile and its
provenance together, and check correctness and speed before accepting them. State the decision in the change summary, and what
wasn't measured. Documentation-only and cosmetic changes don't need any of this.

## Before external review

For behavioral changes, use [pre-pr-self-review](.claude/skills/pre-pr-self-review/SKILL.md) before publishing the first reviewable version. Route media save/eject/replace/recovery work through [retrocore-media-lifecycle](.claude/skills/retrocore-media-lifecycle/SKILL.md) and its local persistence contract; don't add guards for cross-PC journals, hostile local data, or mismatched clients. Route emulator, dialect, format, memory-map, or ROM-contract changes through [retrocore-conformance](.claude/skills/retrocore-conformance/SKILL.md). For extension changes involving actual editor interaction, follow the evidence guidance in [retrocore-self-host](.claude/skills/retrocore-self-host/SKILL.md).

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
