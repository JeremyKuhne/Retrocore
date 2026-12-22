# Backlog: language server SDK index speed

Status: **the first round is done (2026-11-24 and 25); the candidates below are left.** The language server indexes
every SDK ROM source when it starts, for links to other modules and workspace search (`SdkIndex`, 69 roots then).
Thirteen steps took it from 1,162 ms and 1,389 MB allocated to 815 ms and 641 MB; AppleSoft's root alone went from 50.1
ms and 67.7 MB to 27.2 ms and 26.5 MB. This page keeps how that is measured, where the time and memory go now and the
candidates, so a later round starts from evidence.

## How it is measured

- **Benchmark:** `SdkIndexBenchmarks` in `tests/Retrocore.Perf`. `Index` builds the index as `SdkIndex` does, every
  root or AppleSoft's alone; `Assemble` is the assembly and analysis without parsing the documentation. Its cleanup
  checks each root's success, bytes, symbol count and topic count against setup.

  ```powershell
  dotnet run -c Release --project tests/Retrocore.Perf -- --filter *SdkIndexBenchmarks* --affinity 80
  ```

- **Every row** is in [SdkIndexResults.csv](../../tests/Retrocore.Perf/SdkIndexResults.csv), one per step and case.
- **Where time goes:** ETW through filtrace's `Capture-BenchmarkTrace.ps1 -Profiler ETW`, with `--native-symbols` for
  the GC. **Where allocations go:** `dotnet-trace` on the benchmark run `--inProcess`, with the runtime provider
  `0x4C14FCCBD` at level 5, ranked with `filtrace rank --metric alloc`.
- **Equivalence gate:** every change must leave the editor exactly as it was. A dump of all 181 ROM roots (repository
  and SDK) is compared with `main`'s: each root's assembled bytes' SHA-256, the editor's documentation diagnostics,
  the lint, every historical name's definition, every definition with its position and value, the CPU at every
  line, and scoped name lookups (133,007 lines; 148,971 after the rebase). It has matched exactly after every step.
- Release, Ryzen 9 9950X3D, pinned to two physical cores (`--affinity 80`), BenchmarkDotNet's default job. These are
  steady-state numbers; a fresh process also pays JIT and first use, about 3.5 s in total before this round.

## What the index keeps

A heap walk with ClrMD (`Microsoft.Diagnostics.Runtime`) after building the index as `SdkIndex` does and forcing full
collections. Each field's bytes count each object once, for the first field that reaches it.

| | After step 12 | After step 13 |
| --- | --- | --- |
| Live | 184 MB, 2.27 M objects | 171 MB, 2.27 M objects |
| On the large object heap | 15.8 MB | 8.4 MB |
| `Result` (the assembly's result) | 76 MB | 90 MB |
| `_documentation` | 53 MB | 40 MB |
| `_lines` | 23 MB | 23 MB |
| `_text` | 17 MB | 0 MB |
| `_definitions` | 11 MB | 11 MB |

By type after step 13: strings 68 MB; the source map's entries 26 MB, their operands 12 MB and locations 15 MB
(264,000 entries); documentation comments, topics, sections and entries about 16 MB; symbol sites about 8 MB.
Dropping the build's file cache frees nothing, as everything in it is also reached from the analyses.

## Where the time and memory go now

ETW traces of `Index` over every root, through filtrace's `Capture-BenchmarkTrace.ps1 -Profiler ETW` and
`filtrace classify --native-symbols`, at the baseline (run `20261124-183310-87def9d1`) and after step 12 (run
`20261125-041157-d3315fd5`). Profiling slows each run, so the times below are the profiled runs'; those in the status
above are not profiled. Allocations are BenchmarkDotNet's, exact either way.

| | Baseline | After step 12 |
| --- | --- | --- |
| Profiled time per index | 1,338 ms | 1,056 ms |
| The GC's share of CPU | 27.5% | 34.7% |
| **The GC's time per index** | **368 ms** | **366 ms** |
| **Everything else** | **970 ms** | **690 ms** (−29%) |
| Allocated | 1,389 MB | 641 MB |
| Collections per index: gen 0, gen 1 | 27, 19 | 12, 11 |

- **The GC costs what it did before the round.** Halving the allocations halved the collections, but nearly every
  collection is now a gen 1 one, and each costs twice as much: its time goes on what survives, not on what was
  allocated. In the GC, planning the compaction (`plan_phase`) is 28% of all CPU and moving the survivors
  (`relocate_phase`) 15%; marking is 8%, of which 6% is `mark_through_cards_for_uoh_objects`, large arrays on the
  large object heap that point at young objects.
- What survives is what the index keeps: every root's analysis, with its lines, statements and documentation, and
  during a build, the cache's texts and lines. Allocating less no longer cuts the GC's time; keeping less, or keeping
  it where the GC does not scan it again, would.
- **Our own work** fell 29% across the round. Of all CPU now, the preprocessor is 48% (macro expansion 24%, the ca65
  path 11%), the documentation 21%, the compiler 14%, the analysis's constructor 14% and reading the files 5%,
  each including its share of the GC.
- AppleSoft's root alone is 22.8% GC: one root keeps less.

## Candidates

- **What the SDK's analyses keep** (next). The index's analyses are reached only through `SdkAnalyses()` and
  `AllAnalyses()`, never through `AnalysisOf`, so hover, completion and the outline never use them. Once
  `SdkIndex.Index` has built an analysis's documentation, its readers need only these of `Result`:

  | Reader | What it uses |
  | --- | --- |
  | Links, lint, historical names and deprecations (`ResolverFor`, `HistoricalNames`, `Deprecated`) | `Documentation` |
  | Definitions in the SDK and links by name (`Find`) | the definitions, `Result.Success` |
  | References and workspace symbols | the definitions, the lines |
  | The documentation set it built | `Result.Symbols`, `Result.SkippedLines` |

  The source map (entries, operands, locations: about 56 MB), the sections' bytes (4 MB), the symbol definitions,
  files and usings are read only while the documentation is built. `Result.HistoricalNames` and the bytes by line
  (`Emitted`) are read only from the workspace's own analyses. Two ways to shed the rest, about a third of what the
  index keeps, which might also cut the GC's time, as every later root's collections would have less to keep:

  - **A summary result.** `Index` replaces `Result` with one that keeps the diagnostics, symbols, skipped lines
    and historical names and leaves the rest empty, before the analysis is published. Small, but a later reader of
    an SDK analysis's source map or bytes would get nothing, silently.
  - **A narrower type.** The index keeps only what it answers (root, members, lines, definitions, documentation,
    success), and the shared readers take an interface both types implement. More churn (`SymbolReferences`, the
    workspace symbols, `LanguageWorkspace`'s documentation and `LanguageHost`), but the compiler then says what the
    index can answer, and a feature that needs an SDK module's bytes has to add them on purpose.

  Agreed order: find what keeps about 14 MB of file text reachable from `Result` (not the locations, which hold only
  paths) with a ClrMD root path, then try the summary result as a throwaway to measure the live heap and the GC's
  time, then choose. `SdkIndexBenchmarks`' cleanup hashes `Result.Sections`, so it would hash in setup or check bytes
  in the `Assemble` case only.
- **Strings**, at 68 MB of what the index keeps, may repeat across roots and could be shared.
- **Reading definitions** (B3): `Define` and `LabelKind`, for each documented definition.
- **A lighter `Also:` pass.** Now one parse per file per build, it still builds every comment whole (summary,
  remarks, every section and its entries, label kinds, usings) though it reads only six things and the `Also:`
  names. A reader for the assembler could skip the rest; about three quarters of the SDK's documented definitions
  have an `Also:` section, so skipping comments without one is not enough by itself.
- Spans have been enough so far, as the parser keeps only strings; Touki's `StringSegment` would pay where slices of a
  line are kept.
- **The documentation parsed twice.** The assembler's `Also:` pass parses without style checks and without the
  assembly's knowledge; the editor's with both. Sharing more than the lines needs care.
- **Growing lists and dictionaries**: statement lists and name maps grow by resizing.
- **The ca65 path's copies** (M2): `PrepareCa65` copies a line it expands, its operation and an upper-cased
  copy of that; `ExpandCa65Functions` copies every `.`-token.
- **The rest of macro expansion**: each invocation's argument list, parameter dictionary and a location for every
  body line, and `Emit`.
- **Shared files preprocessed per root.** AppleSoft and each PET BASIC root preprocess the shared BASIC sources again;
  the result depends on each root's definitions and branches.

Touki is already a dependency of the assembler. The source generator compiles the assembler's and documentation's
sources for netstandard2.0, so any Touki types they use are linked into it as sources.
