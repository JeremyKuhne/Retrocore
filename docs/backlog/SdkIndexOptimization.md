# Backlog: language server SDK index speed

Status: **the first round is done; the candidates below are left.** The language server indexes every SDK ROM source for
links to other modules and workspace search (`SdkIndex`), at the first assembly analysis or SDK lookup, and keeps only
what lookups need of each. Building it took 815 ms and allocated 641 MB for the 69 roots of November 2026, from 1,162 ms
and 1,389 MB before the round. This page keeps how that is measured, where the time goes and the candidates, so a later
round starts from evidence.

## How it is measured

- **Benchmark:** `SdkIndexBenchmarks` in `tests/Retrocore.Perf`. `Index` builds the index as `SdkIndex` does, every
  root or AppleSoft's alone; `Assemble` is the assembly and analysis without parsing the documentation. Its cleanup
  checks each root's success, resolved symbols and topic count against setup.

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
  line, and scoped name lookups (148,971 lines when last run). It has to match exactly after every step.
- Release, Ryzen 9 9950X3D, pinned to two physical cores (`--affinity 80`), BenchmarkDotNet's default job. These are
  steady-state numbers; a fresh process also pays JIT and first use.

## Where the time and memory go

From ETW traces of `Index` over every root after the round's allocation work, before the index dropped the assembled
images and source maps. Measure again before choosing a candidate.

- **The GC** takes about 35% of the CPU, and halving the allocations did not cut its time: there are half as many
  collections, but nearly all are gen 1, and their time goes on what survives, not on what was allocated. Keeping less,
  or keeping it where the GC does not scan it again, helps; allocating less no longer does. The index kept 171 MB, of
  which 90 MB was the assembly results, which it has since cut to what lookups use.
- **Our own work:** the preprocessor is 48% of all CPU (macro expansion 24%, the ca65 path 11%), the documentation 21%,
  the compiler 14%, the analysis's constructor 14% and reading the files 5%, each including its share of the GC.

## Candidates

- **Strings**, at 68 MB of what the index kept, may repeat across roots and could be shared.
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
- **The ca65 path's copies** (M2): `PrepareCa65` copies a line it expands, and an operation that starts with a `.`
  (any, once types are declared) with an upper-cased copy of that; `ExpandCa65Functions` copies the name before each `(`.
- **The rest of macro expansion**: each invocation's argument list, parameter dictionary and a location for every
  body line, and `Emit`.
- **Shared files preprocessed per root.** AppleSoft and each PET BASIC root preprocess the shared BASIC sources again;
  the result depends on each root's definitions and branches.

Touki is already a dependency of the assembler. The source generator compiles the assembler's and documentation's
sources for netstandard2.0, so any Touki types they use are linked into it as sources.
