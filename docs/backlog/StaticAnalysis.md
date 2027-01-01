# Backlog: static analysis of assembly sources

What is left to do for the [static analysis of assembly sources](../StaticAnalysis.md), which describes what is built
and what it cannot see. Of the assemblers, analyzers and editors surveyed when it was planned, only SourceGen follows
flag values and only SixtyPical checks calling contracts, and none checks stack balance.

## New checks

- **Unused and shadowed symbols:** labels, constants and macros that nothing uses, in the editor, where
  [`.using`](../NativeAssembly.md#using-a-scopes-names)'s name resolution already knows each use. 64tass (`unused`,
  `shadow`), ca65 (`-W2`) and DASM have it.
- **CPU pitfalls,** besides the NMOS `JMP ($xxFF)` that warns now: a zero-page pointer at `$FF`, undocumented or
  unstable opcodes on a CPU that has them, an addressing mode larger than needed (64tass's `optimize`, lwasm's
  `operandsizewarning`), and, opted into like `.page`, a branch that crosses a page in timed code.
- **Unreferenced code and fall-through:** what no entry point reaches, as DOS 3.2's dead `CHKPOSITION`, and a routine
  that runs into the next, as Applesoft's `NMARY1` does into BAD SUBSCRIPT, for the conversions to document. Code that
  no documented routine reaches is not analyzed at all now, and this would say which it is.
- **Registers read before anything sets them,** as the 3.5 disk firmware's media check reads `MediaKind` at a leftover Y
  ([Disk35.md](../conversions/Disk35.md)).
- **Stack balance:** pushes and pulls on every path through a routine, with a pushed address and `RTS` reported as a
  boundary, not a fault.
- **Checks from a machine's memory map:** writes to ROM, a read-modify-write of an Apple II soft switch, indexed
  accesses that touch I/O twice.
- **The other CPUs.** The 8088 and 8086, 80186, 80286, V30, 68000 and TMS 9900 have no `effects` lines, so no routine of
  theirs is checked. The 65C816 has them, but its routines need more than the engine's flat 16-bit addresses, and nothing
  runs its effects against the core. The analyses have no evaluator for the 6801, HD6301 and MELPS 740, so they know no flag
  values there. For the 6800, those three and the 65C816, no test checks that a read or write the data lists happens.
  The branch conditions and `access` lines of the 6801, HD6301, MELPS 740, 65C816 and HD6309 are not tested.

## The checks there are

- **A memory map from the source or target,** so the editor and the build know ROM tables and RAM, as the report test
  does. Code that switches banks needs the map of the state each part runs in, which a source cannot say yet.
- **Hints in a source.** How it says what the disassembler's hints file says: entry points, calls that never return or
  take inline bytes, data. Perhaps `;;` sections, which documentation already uses for `Entry:`.
- **`.if` builds.** Whether each is analyzed, once per build, as the documentation lint resolves each build's topics.
- **Paths kept apart** through a join, for flags pushed and tested twice; **constants that a compare proves,** as
  `cmp #X` then `beq` then `lda #X`; and **calls that never return** whose code the analysis cannot follow to its end.
- **Memory that a callee saves,** as NetFS's SAVE_CALL_REGISTERS: a summary would need the fixed addresses a routine
  stores and writes.
- **Contracts across modules,** for the calls that run into bytes another module assembles.
- **What a caller passes:** `In:` sections such as `carry = set` could seed an entry's flags.
- **Known bits through wider operations,** by rules for each operation, or ranges, where more than 12 bits are unknown.
- **`Keeps:` items not verified,** as an information rule that a project turns on.
- **A lint for names later in a section** that share a meaning, as `carry = set when found, X, Y = the offset`, which
  the check reads as part of the meaning before them.
- **Less copying.** The engine's copies of states are most of what the analyses allocate.

## The assembler's warnings

- **ca65's warning severities.** `.assert e, warning, "message"` (and `ldwarning`) fails like `error`; it could warn
  under `user-warning`.
- **`--assemble`** prints no warnings.
- **The build's documentation set.** The build reads only the files the assembly took, so an `Inherit:` of another
  module's routine does not resolve there, and it gives the set no model (`Enhanced`, `Original`), so a section under a
  model condition does not apply. The two can differ either way: the editor's analyses can find what the build's do not,
  and a routine with its own `Uses:` that inherits another module's `Out:` gets a `uses` warning in the build alone
  where a path changes a register that `Out:` lists. Passing the SDK's documentation to the build would close it.
