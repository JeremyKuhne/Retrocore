# Backlog: static analysis of assembly sources

Status: **survey, with item 4's groundwork done for every CPU (the 6502 family, the Z80, the MC6809, the 8080 and the
8085), its first slice, [the Keeps and Uses check](#the-keeps-and-uses-check), and item 5's first slice,
[flag values](#flag-values), in the editor as lint rules ([In the editor](#in-the-editor))**. This note gathers
what Retrocore already checks, what other assemblers and tools check, and where the two differ, as the starting
point for a design. The [effects lines](#register-and-flag-effects) are decided, and so is where the checks run:
the language server, after its other diagnostics, and `retrocore build`, with the assembler's warnings.

## What Retrocore has

### Flow analysis

`AnalysisEngine` (`src/Retrocore.Assembler/Assembler/AnalysisEngine.cs`) follows code from entry points and the
CPU's vectors, without recursion, and records which instruction owns each byte, so a target in the middle of an
operand is told apart from an instruction boundary. A caller can pin ranges as code or data
(`AnalysisRegionKind`), and mark calls that never return or that take inline bytes or a zero-terminated string
(`AnalysisCallKind`: `NoReturn`, `InlineBytes`, `InlineZeroTerminated`). It reports references by kind: call,
jump, branch, vector, indirect jump, read, write and read-write.

What it knows of each CPU comes from the instruction-set descriptions (`OpcodeTables.txt`, `Z80Isa.txt`,
`M6809Isa.txt`, `HD6309Isa.txt`, `M740Isa.txt`, `I8080Isa.txt`): the `flow` lines (`InstructionFlow`), the `access` lines
(`MemoryAccess`), the vectors, the flags by word, and quirks such as `indirect-page-wrap Mos6502`. Every description also says which
registers and flags each instruction reads and writes (the [effects lines](#register-and-flag-effects)).

Two features use it:

- **The disassembler** (`retrocore-disassembly` skill), with a JSON hints file (`entries`, `data`, `names`,
  `comments`, `noReturn`, `inline`), a byte-identical reassembly check, and a report of the bytes no followed code
  reached.
- **Retrocore Memory's listing** (`DebugSession.MemoryAnalysis.cs`, [Memory.md](../Memory.md)), which guesses at
  code and data where no source describes the bytes ([Memory.md](../Memory.md#retrocore-memory)).

### The assembler

Every assembler error has one code (`RETROCOREASM001`, `AssemblyDiagnostic`). Out-of-range operands, branches and
displacements are errors. A successful assembly also has warnings, each under a lint rule
([The assembler's warnings](#the-assemblers-warnings)): `.warning`'s message, and an NMOS `JMP ($xxFF)`. `.out` is
accepted and ignored. `.assert e[, "message"]` is checked once every address is known, and `.error` and
`.fatal` fail ([NativeAssembly.md](../NativeAssembly.md#exports-assertions-and-messages)).

### The lint

The language server checks documentation and style under 19 rule IDs (`DocumentationRules`,
[DocComments.md](../DocComments.md#5-checked-contracts)): `line-length`, `ascii`, `trailing-doc`, `label-alone`,
`address-name`, `column-zero`, `indent`, `comment-indent`, `unlinked-name`, `link`, `ambiguous-link`, `also`,
`sections`, `historical-name`, `deprecated`, `using-shadow`, `undocumented-export`, `placement` and `exclusion`.
`unlinked-name` and `historical-name` are off by default.
Registers and flags in `In:`, `Out:`, `Keeps:` and `Uses:` are checked against the routine's CPU, and `Entry:`
labels must lie inside the routine. `; retrocore: ignore=` turns a rule off for a file, a line or a `;;` block, may
be narrowed to names, and is itself reported when it turns nothing off
([AssemblyStyle.md](../AssemblyStyle.md#turning-a-rule-off)).
`SdkDocumentationTests.EveryRepositorySourceIsCleanInTheEditor` lints every source under `src` and `sample` in CI.

### Contracts, checked at run time

The debugger checks `Keeps:` when a call returns (`checkContracts`: `warn`, `stop` or `off`) and `Uses:` with
`checkUses` (`DebugContracts.cs`). Nothing checks them without running the code. The SDK's sources already state a
great deal: about 1,040 `Keeps:` lines, 1,780 `Uses:`, 3,700 `In:`, 3,000 `Out:` and 750 `Entry:`, and 234 of 473
assembly files are `style=strict`.

### What conversions found by hand

The conversion logs record problems a reader found that a checker could have:

- AppleSoft's 10 unreachable bytes at $F530: carry is always clear after the `ror` before the last `bcc`
  ([Basic.md](../conversions/Basic.md), E-Q9). Flag values would find it.
- The 3.5 disk firmware's media check reads `MediaKind` at a leftover Y ([Disk35.md](../conversions/Disk35.md)).
  Register liveness would find it.
- DOS 3.2's dead `CHKPOSITION` ([Dos.md](../conversions/Dos.md), P20). Unreferenced code.
- Routines that fall into the next one: `NMARY1` into BAD SUBSCRIPT, `NOTIT` into `ISLETC`, `UPNXT`
  ([BasicRenames.md](../conversions/BasicRenames.md)). Fall-through edges.

### Other plans that touch it

- [I8080.md](I8080.md) and the 6809 ([`M6809Isa.txt`](../../src/Retrocore.Cpu.M6809/M6809Isa.txt)): flow
  analysis for those CPUs (the restarts, the 8085's interrupts, the 6809's fields through the
  instruction-set description).
- [DocComments.md](../DocComments.md#6-open-questions): linking bare names automatically.
- The extension's README: rename, semantic tokens and inlay hints are not done yet.

## What other tools do

Read from each project's manual or source, where the manual's site could not be reached, from its repository.

### Assemblers

- **64tass** ([manual](https://tass64.sourceforge.net/)): `-Wall`, `-Werror=name`, `-Wno-error=name`. Off by
  default: `branch-page`, `long-branch`, `unused` (`-label`, `-const`, `-macro`, `-variable`), `shadow`,
  `case-symbol`, `immediate` (immediate mode probably meant), `optimize`, `align`. On by default: `jmp-bug`
  (`JMP ($xxFF)`), `pitfalls`, `wrap-addr`, `wrap-dpage`, `wrap-pc` and the other wraps, `page`. `.page`/`.endp`
  checks a block stays in one page; `.cwarn` and `.cerror` are conditional messages.
- **RGBDS** ([rgbasm(1)](https://raw.githubusercontent.com/gbdev/rgbds/master/man/rgbasm.1),
  [rgbasm(5)](https://raw.githubusercontent.com/gbdev/rgbds/master/man/rgbasm.5)): `-Wall`, `-Wextra`,
  `-Weverything`; leveled warnings such as `-Wtruncation=0..2`; `PUSHO`/`POPO` with `OPT -Wno-...` for a region of
  source. `ASSERT` may wait for the linker (`ASSERT BANK(A) == BANK(B)`); `STATIC_ASSERT` may not. Both take
  `WARN`, `FAIL` or `FATAL`.
- **sjasmplus** ([documentation](https://raw.githubusercontent.com/z00m128/sjasmplus/master/docs/documentation.xml)):
  warnings with IDs, such as `rdlow` (a read from 0-255), `fwdref`, `out0`, `orgpage`, `nexstack`. A line turns one
  off with a comment containing `id-ok` (`; rdlow-ok`), the only per-line form found besides ours. `OPT -Wno-id`
  in source, `--help=warnings` lists them. Warnings without an ID can't be turned off.
- **ca65 and ld65** ([ca65](https://raw.githubusercontent.com/cc65/cc65/master/doc/ca65.sgml),
  [ld65](https://raw.githubusercontent.com/cc65/cc65/master/doc/ld65.sgml)): `-W n` levels;
  `.assert e, warning|error|ldwarning|lderror, "message"` is checked by the assembler if it can and again by the
  linker after placement. Range checks wait for the linker when the value isn't known. `.smart` follows `REP`/`SEP`
  for 65816 sizes but "cannot trace the execution flow". `--warn-align-waste`.
- **ACME** ([errors](https://raw.githubusercontent.com/meonwax/acme/master/docs/Errors.txt)): warns of `JMP ($xxFF)`,
  unstable `ANE`/`LXA #nonzero`, a zero-page pointer wrapping at $FF, an oversized addressing mode, overlapping
  segments, and `SED` on a CPU with the decimal bug. `-Wtype-mismatch` turns on address/integer types.
- **BeebAsm** ([README](https://raw.githubusercontent.com/stardot/beebasm/master/README.md)): `GUARD addr` fails on
  code assembled over it; overwriting assembled code fails unless `CLEAR`ed; `SKIPTO` fails going backwards.
- **Asar** ([warnings](https://raw.githubusercontent.com/RPGHacker/asar/master/docs/manual/warnings-list.html)):
  named warnings, `warnings enable|disable|push|pull` in source, `check bankcross` for bank crossings.
- **Kick Assembler** ([manual](https://theweb.dk/KickAssembler/webhelp/content/cpt_QuickReference.html)): its
  `.assert` and `.asserterror` are unit tests, comparing a value or two blocks' bytes, or expecting an error, and
  counted at the end ([testing](https://theweb.dk/KickAssembler/webhelp/content/cpt_Testing.html)). The build's
  checks are memory blocks overlapping in a segment (an error unless `allowOverlap`, a warning with `-aom`) and a
  segment's `min=`/`max=` ([segments](https://theweb.dk/KickAssembler/webhelp/content/ch10s11.html)). `.errorif`
  fails on a condition; `-warningsoff` is the only warning switch; `-asminfo` gives editors errors and syntax.
- **Merlin 32** ([page](https://www.brutaldeluxe.fr/products/crossdevtools/merlin/)): duplicate labels and macros
  and unknown lines; follows the 65816's M and X widths from `MX`, `SEP` and `REP` line by line, and asks for an
  `MX` after `PLP`, where it can't know them. No warning categories.
- **lwasm** ([pragmas](https://www.lwtools.ca/manual/x681.html), [listings](https://www.lwtools.ca/manual/x861.html)):
  pragmas in source or on the command line, stackable. `operandsizewarning` warns of an addressing mode larger than
  needed, such as a long branch that could be short; pragma `6809` makes 6309 instructions errors. Listings show
  cycle counts (`opt c`, by mode with `opt cd`, running totals with `opt ct`, `+?` where they vary). `testmode`
  checks each line against expected bytes or errors in `;.` comments.
- **vasm** ([manual](https://raw.githubusercontent.com/StarWolf3000/vasm-mirror/master/doc/vasm_main.texi)):
  `-nowarn=n`, `-wfail`, `-x` for undefined symbols; **DASM**, **WLA-DX**, **z88dk z80asm** and **6502.Net** add
  little beyond strict modes, assertions and unused-symbol listings.

### Analyzers and editors

- **SourceGen** ([analysis](https://raw.githubusercontent.com/fadden/6502bench/master/docs/sgmanual/analysis.html)):
  traces from entry points and carries each flag's state (N, V, M, X, D, Z, I, C), merging where paths join. A
  known flag prunes a branch, which is shown as never taken. It follows the 65816's M, X and E and the data bank.
  It does not track the stack; `PLP` makes the flags unknown unless "smart PLP" finds the `PHP`. Tags mark code
  starts, stops and inline data; cycle counts show `+` where a page crossing can add one. (Its "NiftyList" is a
  source of IIgs symbol names, from Dave Lyons' utility, not an analysis.)
- **Regenerator 2000** ([analysis](https://raw.githubusercontent.com/ricardoquesada/regenerator2000/main/docs/analysis.md)):
  five passes that classify operands, find address tables (split low and high too), name labels by how they are
  reached (`s_` subroutine, `j_` jump, `b_` branch, zero-page `zpa_`, `zpp_` and so on), keep cross-references by
  kind (read, write, call, jump), and resolve `JMP (ind)` through known tables. The zero-page labels and
  cross-references amount to a zero-page usage map.
- **Ghidra** ([processors](https://github.com/NationalSecurityAgency/ghidra/tree/master/Ghidra/Processors),
  [auto analysis](https://raw.githubusercontent.com/NationalSecurityAgency/ghidra/master/Ghidra/Features/Base/src/main/help/help/topics/AutoAnalysisPlugin/AutoAnalysis.htm)):
  6502 and 65C02 (not the 65816), Z80, 8085 and 6809. Its generic analyzers apply: functions from calls, stack
  frames from stack references, data references and the decompiler's parameters. How well they serve the 6502 was
  not checked. **IDA** ([6502](https://docs.hex-rays.com/core/disassembler/disassembly-gallery/6502-and-65c02-disassembler))
  disassembles the 6502, 65C02, Z80 and 6809; which of its analyses apply to them was not found.
- **DeZog** ([reverse engineering](https://raw.githubusercontent.com/maziac/DeZog/main/documentation/ReverseEngineeringUsage.md)):
  disassembles from the PC, redoes it when memory there changes (`JP (HL)`, interrupts and self-modifying code
  are beyond it), draws call graphs and flowcharts, and takes `ASSERTION`, `WPMEM` and `LOGPOINT` comments.
- **go6asm** ([analyze.go](https://raw.githubusercontent.com/carledwards/go6asm/main/analyze/analyze.go)): the
  closest to a 6502 linter. Reachability from the vectors and exports, with A0001 reachable `BRK`, A0002 an
  illegal opcode, A0003 an indirect jump, A0004 a write to ROM, A0005 an unmapped access from a device map, A0006
  control leaving the image. Its rule: indirect jumps, jump tables and self-modifying code are reported as
  boundaries, never assumed safe. Planned: reset hygiene (`CLD`, `TXS`), `RTI` against `RTS` in handlers,
  register preservation by liveness, `ADC` with an unknown carry, a stack-depth estimate, Apple II soft-switch
  read-modify-write.
- **SixtyPical** ([README](https://raw.githubusercontent.com/catseye/SixtyPical/master/README.md)): a 6502-level
  language whose effect system finds a missing `CLC` before `ADC`, a callee changing a register its caller
  relied on, and out-of-bounds table indexes.
- **llvm-mos**: a static stack from the call graph, overlaying zero page for functions never active together
  (release notes only).
- **asm-lsp**, **beeb-vsc**, **Z80 Assembly meter**: editor diagnostics come from running an assembler, or from
  reimplementing its checks; the meter counts T-states for a selection.

### By category

| Category | Who has it | Retrocore |
| --- | --- | --- |
| Warning categories and switches | 64tass, RGBDS, sjasmplus, Asar, vasm | The lint, and the assembler's warnings under its rules |
| Per-line and per-region suppression | sjasmplus (`id-ok`); RGBDS, Asar (push and pop) | `ignore=` for a file, a line, a `;;` block |
| Unused and shadowed symbols | 64tass, ca65 `-W2`, DASM | No |
| Larger addressing than needed | 64tass `optimize`, lwasm `operandsizewarning` | No |
| Range and truncation | All, as errors; RGBDS leveled | Errors |
| Page crossing and timing | 64tass `branch-page`, `.page`; SourceGen and lwasm cycle counts | Cycle counts in the debugger and hover |
| CPU bugs and wraps | 64tass, ACME | `indirect-page-wrap` warns for an NMOS `JMP ($xxFF)` |
| Memory map and overlap | BeebAsm, ACME, Asar, sjasmplus, go6asm, Kick Assembler (`min`/`max`, overlap) | No |
| Link-time assertions | ca65, RGBDS (Kick Assembler's `.assert` is a unit test) | `.assert` after layout |
| Reachability, code and data | SourceGen, DeZog, go6asm, Regenerator 2000, Ghidra | `AnalysisEngine`, for disassembly and memory |
| Flag and register dataflow | SourceGen (flags), SixtyPical; register widths in ca65 `.smart`, Merlin 32 | No |
| Stack balance | None | No |
| Calling contracts | SixtyPical | `Keeps:`/`Uses:` at run time |
| Call graph | DeZog, Ghidra | References from analysis, not shown as a graph |
| Zero-page usage | Regenerator 2000 (typed labels) | No |

No mainstream assembler checks register liveness, stack balance, self-modifying code or calling contracts. Those
exist only in SourceGen, SixtyPical, go6asm's plans and compilers.

## Where we differ

Retrocore is ahead in its lint: named rules that are a public contract, exclusions that must turn something off, a
CI gate over every source, and thousands of documented routine contracts. It is behind in the assembler's own
warnings, which most assemblers have many of; Retrocore's are [just started](#the-assemblers-warnings).

### Gaps others have filled

1. **A warning tier in the assembler.** Named, ignorable assembler warnings, through the same rule IDs and
   `ignore=` as the lint. Everything below needs it.
   Started: see [The assembler's warnings](#the-assemblers-warnings).
2. **Unused and shadowed symbols:** labels, constants and macros nothing uses, in the editor, where
   [`.using`](../NativeAssembly.md#using-a-scopes-names)'s name resolution already knows each use.
3. **CPU pitfalls:** NMOS `JMP ($xxFF)`, a zero-page pointer at $FF, undocumented or unstable opcodes on a CPU
   that has them, and, opted into like `.page`, a branch that crosses a page in timed code. Started: NMOS
   `JMP ($xxFF)`, in [The assembler's warnings](#the-assemblers-warnings).

### What no one does yet

4. **`Keeps:` and `Uses:` without running.** The instruction-set descriptions say what each instruction reads
   and writes, and a per-routine dataflow over `AnalysisEngine`'s flow would take each callee's documented
   contract at a `JSR` or `CALL`. It would find the leftover-Y kind of problem and contracts the documentation
   gets wrong. The effects are done for every CPU: see [Register and flag effects](#register-and-flag-effects).
   The dataflow is started: see [The Keeps and Uses check](#the-keeps-and-uses-check).
5. **Flag values,** as SourceGen carries them, to report branches never taken and the code only they reach.
   Started: see [Flag values](#flag-values).
6. **Unreferenced code and fall-through:** what no entry point reaches, and a routine that runs into the next,
   for the conversions to document.
7. **Stack balance:** pushes and pulls on every path through a routine, with a pushed address and `RTS` reported
   as a boundary, not a fault.
8. **Memory-map checks from the machines:** writes to ROM, a read-modify-write of an Apple II soft switch, indexed
   accesses that touch I/O twice.

## Register and flag effects

The groundwork for items 4 and 5: each instruction's register and flag effects, as data in the instruction-set
description, checked against execution. Done for the 6502 family (`OpcodeTables.txt`: the NMOS 6502 with its
undocumented opcodes, the WDC and Rockwell 65C02s, and the 65SC02 subset), the Z80 (`Z80Isa.txt`), the MC6809
(`M6809Isa.txt`), and the 8080 and 8085 (`I8080Isa.txt`), their undocumented opcodes included; and, since 2026-12-21,
the HD6309 (`HD6309Isa.txt`), except for a division by zero, which traps; and, since 2026-12-23, the MELPS 740
(`M740Isa.txt`, `M740AssemblerTests`).

### The format

`effects` lines go in `[isa]`, after the `registers` and `flags` lines, beside `flow` and `access`:

```text
stack S
effects ADC SBC                 reads A carry decimal   writes A negative overflow zero carry
effects BIT                     reads A                 writes negative=bit7 overflow=bit6 zero
effects BIT:Immediate           reads A                 writes zero
effects PHP                     reads P S               writes S                        push 1
effects CLC                                             writes carry=0
effects in Wdc65C02 BRK         reads P S               writes S interrupt=1 decimal=0  push 3
effects :AbsoluteIndexedX :ZeroPageIndexedX :ZeroPageIndexedIndirect :AbsoluteIndexedIndirect reads X
effects BRA JMP NOP STZ BBR BBS RMB SMB WAI STP JAM none
```

and for the Z80:

```text
parts AF=A,F BC=B,C DE=D,E HL=H,L IX=IXH,IXL IY=IYH,IYL
stack SP
effects LD                      reads $2                writes $1       copies $1=$2
effects RL RR                   reads $1 carry          writes $1 $2 F half-carry=0 subtract=0
effects CALL:NZ,nn CALL:Z,nn    reads zero SP           may-write SP                    may-push 2
effects XOR:A writes A negative=0 zero=1 Y=0 half-carry=0 X=0 overflow=1 subtract=0 carry=0
```

and for the 6809, whose postbytes name registers:

```text
parts D=A,B
stack S
effects :Direct                 reads DP
effects TFR                     reads $1                writes $2
effects PULU                    reads U                 writes $1 U                     pull U $1
effects RTI                     reads S                 writes CC S     may-write A B DP X Y U  pull 3  may-pull 9
```

The 8080 and 8085 share one description with a section each. Intel's syntax names a pair by its first register
(`INX B` is BC), so those forms have `Instruction:Form` lines, and M, the byte at HL, is read through `:Form`
lines such as `effects :M :A,M ... reads HL`. The description's lines are the 8080's, whose flag bits 5 and 3 read
0 and bit 1 reads 1, so its PSW is A and the five flags; `effects in I8085` lines add the 8085's K and V, by name,
to its arithmetic, K to `INX` and `DCX`, and the whole of F to PSW.

- A line names instructions, then any of `reads`, `writes`, `may-write`, `push`, `pull`, `may-push` and
  `may-pull`, or `none` for an instruction that touches no register or flag.
- `reads` lists what the instruction reads; `writes` what it assigns on every path, so the old value is dead
  afterwards; `may-write` what it changes on some paths only, as a conditional call's SP. What is in none of them
  keeps its value.
- Registers go by name and flags by the word documentation uses (`carry`, not `C`), so the Z80's C register and
  carry flag cannot be confused. A flag without a word, the Z80's undocumented X and Y, goes by its name. The
  flags register by name (`P`, `F`) means every flag, as `PHP` pushes them and `POP AF` pulls them.
- In `writes`, `flag=0` and `flag=1` are constants, and `flag=bitN` is a copy of bit N of the memory operand.
  `Name=?` is a register or flag written from state the effects leave out, which running the instruction cannot
  tell: the Z80's X and Y after `SCF`, `CCF` and `BIT b,[HL]` (from Q and WZ), the parity after `LD A,I` (IFF2), A
  and its flags after `LD A,R` (the refresh count), the 8085's A after `RIM`, the 6809's flags after an unprefixed
  store immediate (from the instruction before), and the NMOS 6502's results of `XAA` and `LAX #n` (a constant that
  differs from chip to chip).
- `taken Condition` says when a conditional branch, call or return is taken: `taken zero=1` for `BEQ`,
  `taken carry=0` for `RET NC`. Tests on flags (`flag=0`, `flag=1`, `flag=flag`, `flag!=flag`) join with `&`,
  then `|`, as the 6809's `BHI` (`carry=0&zero=0`), `BLS` (`carry=1|zero=1`) and `BGT`
  (`zero=0&negative=overflow`); at most four flags, all of them in `reads`. Conditions on something else, as
  `DJNZ`'s B and `BBR`'s memory bit, have none.
- `copies Dst=Src` says a written register takes another's value unchanged, as `TAX`, `LD A,B`, `MOV` and `TFR`
  do, and `EX DE,HL` and `XCHG` copy both ways (`copies D=H E=L H=D L=E`). Operand slots work as in `reads`; a
  copy between operands that are not single registers, as `LD A,[HL]` and `LD SP,HL`, copies nothing. An
  instruction holds at most four. `LD A,R` is not a copy, and `LD A,I` is.
- `parts Pair=Part,Part` makes a register stand for its parts: writing HL writes H and L, and the masks hold only
  the parts. A part the registers line lacks, as the Z80's IXH, is added for effects alone, so the debugger's
  frame, which holds the registers line, does not grow.
- `stack S` names the register `push n` and `pull n` move n bytes through; `push U 2` names another, for the
  6809's user stack. A line that pushes or pulls must read and write (or may-write) that register.
- `$1` to `$8` are the operands of the encoding's form name, split at commas: in `LD A,[HL]`, `$1` is A and `$2`
  is `[HL]`. A register operand is that register; a bracketed one is memory, and reads its address register
  (HL, or IX for `[IX+d]`) wherever the line names it; anything else (`n`, `nn`, a bit number) is nothing.
- Where a form's field is a postbyte, the description's `PostbyteCodec` says what each postbyte names
  (`TryGetEffects`), and `$1` and `$2` take it: a 6809 stack list's registers, or TFR's and EXG's two registers;
  `push $1` and `pull $1` move the list's bytes. An indexed postbyte's address registers add to every instruction
  in an indexed form: the index register, an accumulator offset (`B,X` reads B), PC for `PCR`, and the index
  register written by auto-increment and auto-decrement. Such an encoding's effects are marked
  `DependsOnPostbyte`.
- `Instruction:Form` replaces the instruction's own line, as `BIT:Immediate` changes only zero and `JP:NZ,nn`
  reads zero. A `:Form` line adds to every instruction in that form, as the index register an address is formed
  from, and the accumulator form's `reads A writes A` for the shifts, `INC` and `DEC`.
- `effects in Set` lines win over the description's in that set, the sets built on it (`[Rockwell65C02 :
  Wdc65C02]`) and its subsets (`65SC02`). Within a scope, `Instruction:Form` wins over `Instruction`.
- PC is left to the `flow` lines, but where a 6809 postbyte names it (`PULS PC`, `TFR X,PC`, a `PCR` offset), and
  the memory operand to the `access` lines. Those say every store and read-modify-write, through a pointer or an
  index too, as the Z80's `LD [HL],B` and `LDIR` and the 8080's `MOV M,B`; `access read` gives a form back its
  read, as the 6502's `ASL:Accumulator`. On the Z80 so are R's refresh
  count and the state the registers line does not list: WZ, Q, IFF1 and IFF2, and the interrupt mode. `LD A,R`
  and `LD R,A` name R. On the 6809, NMI's arming and the flags an unprefixed store immediate takes from the
  instruction before it are left out.

Once a description has any `effects` line, every encoding of every set must resolve to one, and every line must
name a known set and be taken by some encoding, so a gap, a misspelling or a line every set overrides fails the
build at its line (`IsaDescriptionGenerator`, RCGEN010).

Where an instruction's result does not depend on a register it reads, the data says so, for liveness: `XOR A`,
`SUB A` and `SBC A,A` do not read A, and `SBC A,A` and `SBC HL,HL` keep the carry, as the 8080's `SUB A`, `XRA A`,
`CMP A` and `SBB A` do. The 6809's `SWI`, `CWAI` and
`X18` set or shift E before it is seen, so they do not read the old E, and `XADDD` and `XADDU` set the flags
without writing D or U.

### The API

`InstructionSet.Effects(encoding)` returns an `InstructionEffects` by reference into an array built with the set,
so a lookup neither allocates nor copies; `DisassembledInstruction.Effects` returns a copy. It holds the registers read,
written and maybe written as bits by index in `IsaDescription.EffectRegisters`, which `RegisterMask(name)` gives
for a name (a pair's parts' bits); the flags read, written, maybe written, set and cleared as bits of the flags
register; the flags copied from the operand, with `OperandBit(flag)`; the bytes pushed and pulled, always and on
some paths; and the stack register. `ReadsAny(mask)` and `ChangesAny(mask)` test a register or pair.
`InstructionSet.HasEffects` says whether the description has them; without, `IsKnown` is false. Where
`DependsOnPostbyte` is set, `Effects(encoding)` leaves out what the postbyte names, and
`Effects(encoding, postbyte)` adds it from tables of every postbyte built with the set, so it too is an array
lookup that allocates nothing; `DisassembledInstruction.Effects` passes the postbyte. `CopyCount` and
`GetCopy(index, out destination, out source)` give the copies, by register bit. `ConditionFlags` are the flags a
condition decides on, held with a truth table of 16 bits; `Taken(known, values)` says whether it is taken from
the flags known (true, false, or null when the unknown ones decide), and `Implied(taken, ...)` what each outcome
tells of its flags, as `BHI` taken says carry and zero are clear.

What it costs, measured in Release: a lookup about 1.3 ns, with nothing allocated; the tables 56 bytes an encoding,
about 57 KB for the four 6502 family sets, 70 KB for the Z80's 1,255 encodings, and for the 6809 18 KB for its 320
encodings and about 20 KB of postbyte tables (four field kinds, 256 postbytes each); nothing for a set whose
description has no effects. Parsing a description, done once a process and only when first used, allocates 260 KB
(6502) and 395 KB (Z80) of short-lived memory more than without the lines, and takes roughly 0.5 to 1 ms more. The
cores do not read the data, and the generator that builds the 6502 cores skips `[isa]`, so execution is unchanged.

### How it is checked

- `InstructionEffectsTests.M6502EffectsMatchExecution`, `Z80EffectsTests.Z80EffectsMatchExecution`,
  `M6809EffectsTests.M6809EffectsMatchExecution` and `I8080EffectsTests.I8080EffectsMatchExecution` (8080 and 8085) run
  every encoding on the core from random states, 64 each on the 6502, Z80 and 8080 and 1,024 on the 6809 with a random
  valid postbyte each, some at the values where rare changes happen (BC at 1, low halves at $FF and 0, A at a 16-bit
  immediate's high byte). What the data says is not written must keep its value; constants must take theirs; a copied
  flag must be the operand's bit; the stack must move by the bytes pushed and pulled. Then each register and flag is
  changed in turn: one the data says is not read must change nothing else, neither the result nor any bus or port
  access. The data is also checked the other way: every register and flag it says is read must make a difference, and
  every one it says is written must change, in some case. Writing a register with its own value, as `LD B,B` and `AND A`
  do, is allowed. For a 6809 postbyte, the claims of all its cases are checked together. The data matches exactly, so it
  says no more than the cores do, and no less; planted errors in each description, and in the 6809 codec, were caught.
  The HD6309 runs in the 6809's test, in both of its modes, with short block transfers and without divisions by zero.
- `M6502EffectsMatchSingleStepVectors` and `Z80EffectsMatchSingleStepVectors` (category `Conformance`) check the
  same unchanged, constant and stack claims against the SingleStepTests vectors the cores are certified against:
  7,660,000 for the 6502 family and the Z80's 1,604 files. They need the fixtures from
  `tools/Fetch-ProcessorTests.ps1` and `tools/Fetch-Z80Tests.ps1` and are inconclusive without them. The 6809
  has no such vectors; its core is checked by the functional, cycle and interrupt programs
  (`M6809ConformanceTests`, from `tools/Fetch-M6809Tests.ps1`) and `M6809UndocumentedTests`, so its effects are
  as good as the core. So are the 8080's: its core runs 8080PRE, TST8080, CPUTEST and 8080EXM
  (`I8080ExerciserTests`, from `tools/Fetch-I8080Tests.ps1`), the 8085 the first two, and the 8085's K and V follow
  Ken Shirriff's tracing of the silicon, which the core cites, more than any exerciser.
- `BranchConditionTests.ConditionsMatchExecution` runs every conditional branch, call and return of the 6502,
  both 65C02s, the Z80, the 6809, the 8080 and the 8085 on its core, 64 times from random flags with a fixed seed,
  and checks it goes where its condition says, and that a conditional call or return moves the stack exactly when
  taken; every conditional encoding must have a condition, but `DJNZ`, `BBR` and `BBS`, and every one with a
  condition must be one it runs. A planted error in the 6809's `BGT` was caught.
- `MemoryAccessDataTests.WritesAreDeclared` runs every encoding of the same sets on its core and checks the
  `access` lines: one that writes memory beyond what it pushes is a write or a read-write, and one that is writes.
  It found 235 encodings missing: the Z80's and 8080's stores and read-modify-writes through HL, BC, DE, IX and
  IY, the block moves, `EX [SP],HL` and `XTHL`, the 6809's undocumented `XSTX`-style stores and the 8085's `SHLX`,
  and the 6502's accumulator shifts, which wrote nothing. The Z80's `INI`-style block inputs, which a port feeds,
  were added by hand.
- `InstructionFlagsTests`: every CPU's hover and inspector flags now come from the data, and match the flags the
  hovers listed by hand before, kept as the tests' expectations (`M6502HoverFlagsComeFromTheEffects`,
  `OtherHoverFlagsComeFromTheEffects`). Only documented flags are shown, so the Z80's X and Y and the 8085's K and V
  are left out, and "all" means every documented flag. B, only a bit of the byte `BRK` and `PHP` push, is no flag,
  so `BRK` shows I, and D I on the 65C02s. Each row of a hover's table has its encoding's flags, and where the
  operands decide, the mnemonic's line lists each possibility, fewest first: `ADD` on the Z80 shows "H N C or all,
  by operands", and `TFR`'s row "none or all", from its postbytes.

### Decisions

Taken on the open questions this work raised:

- One-path changes get `may-write`, `may-push` and `may-pull`, rather than counting as written, which would make
  liveness wrong after a conditional call.
- Pairs declare their parts, and effects keep bits on the parts alone.
- The undocumented IXH, IXL, IYH and IYL are IX's and IY's parts, so an instruction says exactly which half it
  touches.
- The Z80's X and Y flags are tracked, by name.
- `stack` sets the description's stack register, and a push or pull may name another.
- Every CPU's hover flags come from the data.
- The 6809's `PSHS`, `PULS`, `TFR` and `EXG`, and its indexed modes, take their registers from its
  `PostbyteCodec`, with a lookup that takes the postbyte.

### Follow-ups

- The analyses that use the data: [the Keeps and Uses check](#the-keeps-and-uses-check) and
  [flag values](#flag-values).

## The Keeps and Uses check

The first slice of item 4: `AnalysisContracts` (in `Retrocore.Assembler`) takes an assembled source, its
documentation and the instruction set, follows each routine that documents `Keeps:` or `Uses:` from its entry, and
reports what the code contradicts: a register or flag `Keeps:` names that some path changes, and, where there is a
`Uses:`, a register some path changes that `Uses:`, `Out:` and `Keeps:` do not list. `Check()` returns the findings
with the routines checked, the `Keeps:` items it could not verify, and the routines it skipped, with the reason.

### How it follows a routine

- Each register and flag holds its entry value, a value changed at an address, or a value unknown at an address,
  as after a call the analysis could not see. Paths join at each address until nothing changes; a joined value
  that differs is changed where it first was. Only definite changes are findings; unknown ones are counted as not
  verified, so the check does not report what it cannot show.
- Pushes save values on a model of each stack, and a pull of exactly the bytes and registers a push saved restores
  them; a push of the flags register saves its flags, as `PHP` and `PUSH AF` do. Paths that meet with different
  stacks, whichever arrives first, lose the stack. A store of one byte-wide register to a fixed address and a load
  of one back restore it too, as the BBC MOS saves X in zero page; a store of a pair or a 16-bit register, as
  `LD [nn],HL` and the 6809's `STX`, changes both bytes it writes, and a 16-bit load takes nothing from memory but
  what the core makes of its bytes. An address formed with a register, as `{},X` or `[IX+d]`, is not fixed: a
  write there, or through a pointer, forgets what memory held. A write through a stack pointer, or a register
  holding an address worked out from one, may land anywhere in the stack, under what was pushed as well: the 6809's
  `STB ,S`, the Z80's `EX [SP],HL` and `LD [HL],n` after `ADD HL,SP`, the 6502's `STA $0101,X` after `TSX`. An
  address stays one through arithmetic, copies and the 6809's `LEA` (its `access address` line), but not through
  a load, whose register holds data. `copies` carry a value from register to register, as `TXA ... TAX` does. A
  6809 register list pulls in its own order, CC first, so only a pull of the list pushed restores it; single
  registers and pairs, as `PUSH BC` then `POP DE`, pair up in order.
- At a call it applies the callee's documented contract, where there is one, else the callee's own analysis; a
  callee the analysis could not follow to its end keeps nothing. A call to an `Entry:` label takes the analysis of
  the code from there. The routine's `Keeps:` is checked from each entry as well as from its start, as the
  debugger checks it, except from an entry whose meaning ends in a keeps clause (`; keeps A`), which is checked
  against that clause, and from a label with a comment of its own, which is checked against that label's own
  contract, if it has one; a routine's own contract at its start wins over another routine's entry there. A jump to
  the start of another routine with a contract, with nothing pushed, is a tail call, whose contract applies; a jump
  to an internal label is followed.
- It gives up on a routine, and skips it, where the code does what the model cannot follow: an indirect jump, or
  a write of the program counter other than a return, as the 6809's `TFR X,PC` and `PULU PC`; a return through
  data it pushed, a pull of its return address, or a pull of other bytes than a push saved; a change of the stack
  pointer; a write into the stack through a pointer, as above; a
  call into a routine that changes the stack under its return address, as Acorn's SAVE_REGISTERS inserts a
  restoring return; and bytes the source does not assemble. A routine that pushes data and then calls such a
  helper, as SAVE_X_Y does, changes its own caller's stack, so its callers are skipped too. A routine with other
  paths that return is followed in part: a sure change on those is still a finding, but the routine is listed with
  the skipped ones, not counted as checked, and the `Keeps:` items it does not contradict are not verified.

### What it found

`ContractAnalysisTests` cover the rules on small sources for the 6502, the Z80 and the 6809.
`ContractAnalysisSdkTests.SdkSourcesReport` runs the check over the Monitor, the IIe firmwares, AppleSoft, the BBC
MOS, BASIC and DFS, three CoCo ROMs and Kaypro MBASIC, and prints the report: before flag values, 990 routines
checked, 30 findings and 30 `Keeps:` items not verified. Working through earlier reports fixed both the analysis
and the documentation:

- Real: Color BASIC's BLINK loads B, which its `Uses:` left out; it now lists it.
- The documentation parser dropped `Out:` and `In:` entries that name several registers with one meaning, as
  `HL, DE = past the bytes`, and the check took those outputs for undocumented changes. Names that start a section
  are now an entry each. Later in a section a comma may end a meaning (`the fraction, normalised, zero = ...`), so
  there `carry = set, X, Y = the offset` still reads X as part of carry's meaning; DFS's OSFILE_SEARCH now puts X
  and Y first.
- Most of the rest are analysis limits, not documentation errors, and each is a follow-up below.

### Limits and follow-ups

- **Branches decided by memory or by what a caller passes,** as the MOS's `ora VDU_STATUS` then `bne ... ;
  always: a bit is set`: [flag values](#flag-values) decide branches on constants, so `ldy #0` then `beq` and
  `lda #CFS_ACIA_WRITING` then `bne` now go one way, but not these. An `Entry:` is checked again with each caller's
  values, from the caller's run of code, where its own analysis contradicts its promise, but a routine's start is
  not, nor a branch inside a routine on what its own caller passed; an address the code computes, as from two
  bytes loaded apart, is not seen as a way into a run.
- **Arithmetic that restores a value,** as IsLetter's `sbc #$5B` and `sbc #$A5`, which leave A as it was.
- **Memory saved by a callee,** as NetFS's SAVE_CALL_REGISTERS stores X and Y for NFS_CALL_RETURN to load back:
  a summary would need the fixed addresses a routine stores and writes.
- **Data pushed by the caller** and pulled by the routine, as the MOS's INVERT_TEXT_CELL documents with
  `STACK = the flags and A`.
- **Calls into other modules,** which run into unassembled bytes (22 routines are skipped so); cross-module
  contracts would let them be checked.
- **Hints a source cannot give yet:** calls that never return or take inline bytes.
- `Keeps:` of memory is not checked, only of registers and flags.
- **Stack addresses through memory or the stack,** as a stack pointer stored with `LD [nn],SP` and loaded back, or
  pushed and pulled, are not known to be stack addresses again, so a write through them is not seen as one; nor
  are those a callee the analysis cannot see leaves. A callee it follows passes on those it works out, and while
  the caller holds one, every register a callee changes may be one, as INX on the X a TSX gave; a call then to a
  routine that writes through a pointer or an index, or that the analysis cannot see, stops the routine, as the
  callee may write into the caller's stack through the address it is given.
- **Stores to a fixed address in the stack,** as the 6502's `STY $0104`, are not seen as writes into it, since
  where the stack pointer is at entry is not known.
- It runs in the editor: see [In the editor](#in-the-editor).

## Flag values

The first slice of item 5, in the same engine as the Keeps and Uses check (`AnalysisRoutineEngine`). Each
register, flag and stacked value now carries the bits of it that are known, all of them for a constant, beside
where its value came from (`AnalysisValue`). Two paths that meet keep the bits both know alike.

### How values are found

- The effects lines give constants: `CLC`, `SEC`, `XOR A`'s flags.
- Otherwise `AnalysisEvaluator` runs the instruction on the CPU's own core, for every value of the bits it reads
  that are not known, the bytes it reads from memory among them, up to 12 bits in all. A bit it writes that comes
  out the same every time is known: `LDA #0`'s zero flag, `DEX` from a known X, `ADC #0` with a known carry (and,
  on the 6502, a known decimal flag; `CLD` gives one), and with only some bits known, `ORA` with a constant that
  has a bit set, which leaves the result non-zero whatever memory held, or `AND #$0F`, which leaves it positive.
  The core is the emulator's, checked against the single-step vectors, so the analysis has no rules of its own
  for how flags are computed.
- The instruction's bytes and the byte after them, which the 6502 reads ahead, come from the image; its other
  reads take the values being tried, one byte each in the order it reads, at most four. A run that reads more, or
  a different number from the first, or touches a port, gives no result, nor does one that pushes or pulls, nor
  one that goes back to itself, as the Z80's `LDIR` does until BC is 0. Each run starts from the core as it was
  built, so a `HALT` or `WAI` before leaves nothing behind.
- Code a store may change is not the code assembled, so the analysis stops where it reaches it: a byte in RAM that
  a store at a fixed address may write, with the byte after, as `STA Patch+1` does, or that an indexed store may
  reach from its base, with the byte after, as `STA Patch,Y` may reach Patch to Patch+256 (within the zero page
  for a zero-page form). MBASIC's LPTOUT stops so: its
  `CALL $0000` takes the BIOS's address from Init.asm.
- The runs try all ones and two alternations first, and stop as soon as every bit written has varied, so an
  instruction whose result is unknown costs a few runs. Flags the effects lines set or clear are not waited for.
  Only the registers an instruction reads are set and only those it writes read back, which the effects lines'
  exactness allows.
- Memory follows the [memory map](#memory-maps) the check is given. Without one, memory holds where a value came
  from but no bits of it, since a fixed address may be I/O: the BBC's keyboard scan stores 1 in the VIA's IFR and
  tests it with `BIT`, and a remembered constant there decided a branch the hardware decides.
- `copies` and pulls carry known bits with the values.

### Memory maps

`MemoryMap` (in `Retrocore.Core`) says what kind of memory each address is: RAM, ROM, devices (`Io`) or nothing.
`MemoryMap.Capture(machine)` takes it from a machine as it is, from the area its memory map reaches at each address
(`IMachine.MemoryArea`) and that area's kind (`IMachine.AreaKind`, which every machine gives for its own areas), so
the map is the emulator's own decoding, not a second table. `MemoryMap.AllRam` is a CP/M program's, and
`MemoryMap.FromRanges` builds one by hand. `AnalysisContracts` takes the map of the state the program runs in:

- In RAM, a store keeps its value's known bits for a load to read back. They do not go round a loop: a backward
  branch or jump drops them, as a loop may wait for an interrupt to change the byte. Calls forget memory, as before.
- In ROM, a byte the source assembles as data, as a `.byte` table, reads as itself, so `lda Table,x` with X known
  to be 0 to 3 has the bits all four entries share. Code bytes do not: code may run elsewhere, as AppleSoft's
  character reader is copied to page zero and run there with its `lda $EA60` operand rewritten, and its `$EA60`
  would otherwise read as AppleSoft's ROM. A store to ROM is not remembered.
- A device, or nothing, gives back nothing known, and a store there is not remembered.

The report captures each module's map from its machine in the state it runs in (`MemoryMapTests` check them
against the machines' documentation):

| Module | Machine | State |
|---|---|---|
| Monitor, AppleSoft | Apple IIe | After reset: RAM, I/O at `$C000-$C0FF`, the system ROM over the language card |
| IIe firmware | Apple IIe | With SETINTCXROM, so the internal ROM is at `$C100-$CFFF` |
| BBC MOS, BASIC, DFS | Model B | After reset: RAM to `&7FFF`, paged ROM and the MOS, I/O at `&FC00-&FEFF` |
| CoCo 3 BASIC, ROM | CoCo 3 | Running from RAM, as reset leaves BASIC: the MMU on, the SAM all RAM |
| Kaypro MBASIC | CP/M | All RAM |

The firmware's map is not the IIe's after reset, where `$C100-$CFFF` is the empty slots' space, and the CoCo 3's
is not its power-up map, where the GIME maps 16 KB of ROM and 16 KB of cartridge: the map must be the state the
code runs in, or its tables read as the wrong bytes or as nothing.

### How they decide branches

- A conditional branch whose `taken` condition the known flags decide goes only one way; one they do not decide
  goes both, and each way learns what its outcome says: past a `BCS` not taken, carry is clear, so a `BCC` there
  is always taken.
- A conditional return the flags decide returns or falls through; a conditional call not taken applies nothing of
  its callee, and one that may be taken joins both ways after it.
- Each summary keeps the ways each condition went (`Conditions`). `AnalysisContractReport.FixedConditions` are
  those that went one way in every routine that reached them, from its start and from each of its `Entry:` labels
  (SCAN_FOR_NEW_KEY clears carry and falls into SCAN_KEYBOARD, an entry where it is set). A routine the analysis
  gave up on may have left a way unfollowed, as MBASIC's QINT does at a call into a routine that changes the stack,
  so its conditions count as going both ways.
- Code no routine was followed through can reach a condition too, as BBC BASIC's `bne NUMBER_TO_STRING_POINT`
  does from a path no documented routine completes. So a condition stays fixed only if, walking back from it over
  fall-throughs and direct branches and jumps through instructions a complete analysis reached, it meets none such
  an analysis did not reach, nor a code address a table or an operand names other than as a branch's, jump's or
  call's target, which a vector or a pushed address may enter; the walk stops at any address analyzed as a
  routine's start, whose analysis took any values there.

### What it found

`FlagValueAnalysisTests` cover constants from loads, the core's results, what branches imply, the Z80's `XOR A`
with `JR NZ` and `RET Z`, the 6809's two-flag `BHI` and `BLS` from A (a part of D), the Z80's IXH and IXL through
IX, an untaken `CALL C`, bits known after `ORA`, `AND`, `OR` and `ANDA` with memory or A unknown, a ROM table read
through a known range of indexes but not ROM code, RAM that keeps a stored byte but not round a polling loop nor
at a device, and paths that join with only memory different.

`AnalysisSoundnessTests` hold the cases a review of the whole change found the analysis claiming what the code
does not do, each now fixed: a store through a pointer (on the Z80 and 8080, whose `access` lines lacked them)
or an index, a 16-bit store, stacks that differ where paths meet, pulls of other bytes than pushed, writes into the
stack, `LDIR` taken as one step, a callee followed only in part, patched code, and code a table enters. A closing
review found more, also fixed: values the core took from hidden state (the Z80's Q, WZ, IFF2 and refresh count, the
8085's interrupt masks), writes of the 6809's PC, addresses worked out from a stack pointer, writes under pushed
data, 6809 lists pulled in another order than pushed, calls to `Entry:` labels, and routines followed in part
counted as checked.

Following those joins found a bug the Keeps and Uses check had had all along: `AnalysisRoutineState.SameAs`, which
decides whether a join changed anything, compared registers, flags and stacks but not memory, so a path that
changed only what a fixed address held was not followed on. With known bits in memory it made BBC BASIC's
`bmi NUMBER_TO_STRING_SMALL` look never taken.

`SdkSourcesReport` now also compares the fixed conditions with the sources' own comments. Of the branches the
sources mark `always`, 122 are proved; 116 are not, mostly because a value from RAM or from a caller decides them,
as SET_VDU_STATUS's `ora VDU_STATUS` with the A its caller passes, or because a routine the analysis gave up on
reaches them. 12 conditions are fixed without the mark, and each was checked by hand: real always-branches such
as `ldy #TEXT_INVERSE` then `bne`, `clc` then `bcc`, a `bvs` followed by a `bvc`, AppleSoft's `bcs`, `dec` and
`bcc` to the same label and its `ldx #Fac` then `bne`, the Enhanced firmware's
`ora #MODE_CURSOR_OFF` then `bne`, whose comment is on the line above, and from the memory map, the DFS's
`bit FS_CONTROL_BLOCK_TEMPLATE_HIGH` of a ROM byte of `&FF`, then `bvs`.

For the Keeps and Uses check: 1,017 routines checked (from 990), 25 findings (from 30), 34 `Keeps:` items not
verified; NetFS's NFS_OSFILE_INFO now gives X and Y first in its `Out:`, so they parse. Gone: the Monitor's
ScreenOutNoInverse, the MOS's START_TRANSMITTING, VDU_PAGED_MODE_ON, SET_CURSOR_START and INVERT_TEXT_CELL, whose
paths only an impossible fall-through reached, and with known bits, the Enhanced firmware's CursorOff and the MOS's
SET_EOF. Routines followed now for the first time found three documentation errors in MBASIC, fixed:

- DHALVE underflows into ZERO, which clears A; its `Uses:` now lists A.
- DEL's `Out: VARTAB = HL = ...` named only VARTAB; it is now `HL, VARTAB = ...`.
- CHKRES's `Out:` had HL inside the zero flag's meaning; HL now has its own entry.

The closing review's fixes made the check stricter: 888 routines checked, 32 findings, 121 `Keeps:` items not
verified. Most of the drop is routines now listed as followed in part, about 120 of them, which were counted as
checked before; the rest write into the stack through an address worked out from a stack pointer. The 7 new findings
were all from `Entry:` labels, now checked too. Most were entries whose callers set something up first: Fill80::Aux
gets X back from ScrollBase, and DFS_OSBPUT_CHANNEL and SET_ENTRY_EXEC_ADDRESS_MERGE run after their callers'
SAVE_REGISTERS. For those, an `Entry:` meaning may now end in a keeps clause (`; keeps A`, `; keeps nothing`), which
the check and the debugger take in place of the routine's `Keeps:` for that entry, and the three entries say what
they keep. An entry label with a comment and a contract of its own now keeps that contract, as the debugger does,
rather than taking its routine's.

The last two were the MOS's SET_STATUS_BITS, an entry of SET_EOF: with A and CFS_STATUS both 0 it falls through its
`bne` into the next routine, so SET_EOF's `Keeps: X, Y, carry` holds from there only because every caller passes a bit
to set. So an entry whose own analysis, with nothing known, contradicts its promise is checked again from each direct
call to it, starting with what the caller's registers and flags hold there, but not its stack pointer, which the call
moves: a sure change with any caller's values is a finding. Each call's values come from its straight run of code,
followed from the run's start with nothing known there, as for each caller's `lda #CFS_INPUT_OPEN` then `jsr
SET_STATUS_BITS`. A run starts at a label (not an equate), a jump's or branch's target, an address the code writes as a
number (an operand that is no direct target, or any two bytes of one data statement, and the address after it, for an
RTS) where an instruction starts, as an RTS table's `CATALOGUE-1` is at CATALOGUE, since a font's bytes may read as
numbers too, or after an instruction that may go elsewhere (a jump, branch or return), and is cut short after 64
instructions. The first finding stands where some call's run cannot be followed to the call, where a patched byte, or
data that code falls into, jumps to, or that a number in data points at, as a `JMP (Vector)` may go (not one an
instruction only reads, as `lda Table`), comes just before a run, as a skip written `.byte $2C`, or a way in lies inside
one of its instructions, as a jump to an operand byte, and for an entry whose address the code also takes as data or
writes as a number, or that is exported, since programs outside the assembly may call it with any values. A jump or
branch to an entry is no call: the code that takes it is followed through the entry with its own values. But one from
outside the entry's routine may follow a pushed return address, as a JSR would, so such an entry keeps its finding, as
does one that code from outside its routine falls into. Not seen: a number that points into the middle of an
instruction, as a `JMP (table)` into an operand byte; a return address pushed as two numbers rather than a name; a jump
within the entry's own routine after a pushed return address; and a way in before a run whose instructions, decoded from
there, take more than one step to reach it. That brings the report to 894 routines checked, 25 findings and 121 `Keeps:`
items not verified.

What it costs, measured in Release over the MOS, the DFS and MBASIC with their maps: about 190 ms for the three
once warm, and 114 MB allocated (220 ms and 107 MB before the review's fixes). Without maps it was about 140 ms and
88 MB; with whole constants alone 150 to 200
ms and 58 MB, and without the core 52 MB. Each run sets and reads back only the registers the instruction uses; a
run on the core takes 1 to 3 us. Most of the growth is revisits: of joins where only memory changed, which the
fix above follows, and as known bits are joined away one at a time. The engine's copies of states are most of the
allocation, and a follow-up could cut them.

### Limits and follow-ups

- **Writes through other pointers** are taken to miss the stack: only one through a stack pointer, or a register
  holding its entry value, changes what was pushed, and one at an offset past what the routine pushed, into its
  caller's data, is not seen.
- **Patched code** is found only through stores to a fixed address or an indexed one from a base; one through a
  pointer, a base register (the Z80's `[IX+d]`) or the 6809's direct page is not.
- **Names later in a section** that share a meaning, as `carry = set when found, X, Y = the offset`, are read as
  part of the meaning before them: 76 `In:` and `Out:` lines in the sources have such a run, as Business BASIC's
  `FORPNT, FORPNTB = the variable, VALTYP, INTFLG, ISARA = its type`, and the check takes their names as not
  documented. A lint could ask for them first, as OSFILE_SEARCH and NFS_OSFILE_INFO now have them.
- **Maps are of one state.** A program that switches banks, as an Apple II one that runs from the language card,
  needs the map of the state each part runs in; a source cannot say it yet. Where the map is wrong, a table reads
  as the wrong bytes. RAM bits are kept between a store and a load with no loop between, which code that an
  interrupt changes memory under, without a loop, would break.
- **Known bits of RAM in a read:** the core takes a RAM byte only when it is all known.
- **Wider unknowns:** an instruction with more than 12 unknown bits, as a compare of two unknown bytes or a
  16-bit index, is not run; known bits of its result would need rules per operation, or ranges.
- **What a caller passes:** `In:` sections such as `carry = set` could seed an entry's flags.
- **Code no documented routine reaches** is not analyzed, so a fixed condition is fixed in the routines followed;
  item 6's reachability would say which code that is.
- **Reporting:** branches never taken, and the code only they reach, are lint rules now: see
  [In the editor](#in-the-editor).

## In the editor

The analyses are lint rules in the language server (`AnalysisLint`, in `Retrocore.Assembler`), which `retrocore build`
also runs ([The assembler's warnings](#the-assemblers-warnings)). They are warnings and information under four rule IDs,
so `ignore=`, its quick fixes, rule completion and hover work for them as for the others
([DocComments.md](../DocComments.md#5-checked-contracts)):

| ID | Severity | What it reports, and where |
|---|---|---|
| `keeps` | Warning | A register or flag `Keeps:` (or an entry's keeps clause) lists that a path to a return surely changes, at the instruction that changes it, named for the item (`keeps:X`), with the `;;` section as related information. Where the paths only disagree at a join, at the section. |
| `uses` | Warning | A register a routine with `Uses:` surely changes that `Uses:`, `Out:` and `Keeps:` don't list, the same way (`uses:Y`). |
| `never-taken` | Information | A conditional branch, call or return the known flags always decide against, faded as unnecessary. |
| `unreachable` | Information | A run of code only the way a fixed condition never goes reaches, faded as unnecessary, with the condition as related information. |

### How it is placed

- **Language-server warnings, not assembler ones.** The editor is where the documentation lint already runs, with
  exclusions, quick fixes and a CI gate over every source, and the analyses need what it has: the documentation
  set, other modules' documentation for `Inherit:`, and the assembled image. The assembler's warnings came later
  and are published beside them ([The assembler's warnings](#the-assemblers-warnings)).
- **In code, excluded with the promise.** A finding is reported where the code breaks the promise, but the line is
  often one with a comment of its own, which leaves no room for a trailing pragma, or in code another routine
  shares. So a finding carries the routine's own `;;` block as its promise (`DocumentationDiagnostic.Promise`):
  its section's line, or for a section it inherits, the start of its comment. An exclusion that covers that line
  covers the finding: `; retrocore: ignore=keeps:X -- why` on the plain
  comment line above the routine's `;;` block, where the reason sits with the contract it qualifies. The quick fix
  writes it there.
- **Which code is unreachable.** Code is live where something may enter it (a routine followed, a call's target, a
  documented definition, an exported label, an address a table or an operand names, a number the code or data
  holds, and a label nothing jumps or branches to), and from there along every way but those fixed conditions never
  go. A label only jumped or branched to is entered only that way. Code a condition's dead way reaches that is not
  live is reported, so the 6502's `bne ... ; always` before a label other code goes to reports nothing.
- **No memory map.** A source does not say yet what machine state it runs in, so the editor's check runs without
  one: memory holds where values came from but no bits, and a ROM table decides no branch. Without maps the
  report's findings were nearly the same (the MOS's 9 either way).
- **Keeps: items not verified** are not reported: there is no rule off by default, and they are analysis limits, not
  problems in the source.

### How it runs

- The workspace publishes the assembly's and the documentation's diagnostics as before, then runs the analyses in
  the same background attempt and publishes again with theirs added. The documentation lint no longer runs the
  analysis rules' exclusions (`DocumentationRules.NameRules`); the second pass checks those alone, so one is not
  called unused before the analyses ran. They run once the SDK is indexed and only on an assembly without errors.
- The next edit cancels them: the token is checked before each routine's analysis and every 4,096 steps of one,
  and a root's checks run one at a time, so one canceled finishes its step before the next starts. Until they
  run again, the root's publish carries what they found last in the files whose lines an edit has not added or
  removed, so their diagnostics do not flicker off with each edit while typing nor sit on lines that moved; an
  assembly they will not run on, as one with errors, drops them, and closing a root's last open file frees its
  cache and drops them too.
- **A cache per routine** (`AnalysisRoutineCache`) keeps each analysis from one check to the next, with the bytes of
  the instructions it reached (and the bytes the CPU may read after them), which of those the source assembles and
  which a store may change, and what it took of each callee. The next check takes it where all of those are the
  same, comparing a callee's summary by what the engine takes of it. A routine an edit leaves alone, and that calls
  nothing the edit changed, is not analyzed again. It works without a memory map only, as a map makes data
  tables part of an analysis.

### What it found

CI's `EveryRepositorySourceIsCleanInTheEditor` runs the analyses over every source under `src`, `sample` and the
templates. At first they reported 120 findings, all `keeps` and `uses`, and no `never-taken` or `unreachable`:

- **Documentation errors, fixed in the `;;` blocks:** 52. Most were `Uses:` sections of Business BASIC's
  arithmetic that left out A, X or Y (29); others were `Out:` lines the parser could not read as entries
  (`X incremented`, `A = $AA and Y = 0`, a register inside another's meaning), routines that change a register
  they say they keep (BASCALC1's A, FillBuffers' Y, Kaypro's SEKTRKCMP's A), the NFS's OSFIND, whose X and Y an
  OSBYTE &77 that closes a *SPOOL or *EXEC file on the network overwrites, and calls to `Entry:` labels that keep
  more than their routine does, which now say so with keeps clauses (KEYIN3, SET_ACIA_SPEED, CROUT).
- **Analysis errors, fixed with soundness tests:** 27. The check read each section's bytes at the address it loads
  at, not the one it assembles for, so the Apple III drivers' code after their `.logicalorg` read as the bytes 57
  to 63 before it (26); it now places each statement's bytes at its own address. Pascal's interpreter has two
  banks at `$D000-$DFFF`, and code in one ran into the other's bytes; where statements assemble different code, or
  different data, for one address, neither is followed now (code over data stays, as a driver's code over its
  comment record).
- **Analysis limits, excluded with a reason:** 41, of kinds the limits above list: arithmetic that restores a value
  (IsLetter's `sbc` pairs, Integer BASIC's INX and DEX in two routines), memory a callee saves (the NFS's NFS_CALL_XY,
  HiResGraphics' KeptX), branches decided by memory or by what callers pass (TEXT_WINDOW_LEFT, every caller's nonzero
  A), and a compare that proves A equal to the constant then loaded (READ_INPUT, QTSWC).

Placing bytes where they assemble also made the check stricter elsewhere: AppleSoft assembles over the whole
address space, and the 64K section's unassembled bytes read as zeros, which ran as `BRK` and ended paths. Those
bytes are not assembled now, so the paths that reached them are followed in part, and 14 more findings came up in
routines followed further or for the first time. Of those 14, 2 were documentation errors (the Enhanced firmware's
ParseOperand changes A, the Atari 810's SEEK's `Out:`), 2 the original code's own branch never taken and code
never reached in the Apple III Grafix and RAM drivers, each already marked so in a comment, which is now the
exclusion's reason, 2 exclusions became unused and went, and 8 were limits: a loop the analysis cannot bound that
falls into the data after it (NFS_ERROR's copy), calls that never return (SYSDEATH, Atari BASIC's error 14), two
branches on one pushed status with a join between (the Grafix driver's PLOT_140 and READ_140), flags changed
through A between a pull and a push (SIREXIT), a bit of memory the code knows (ROW_DOWN's ROW_A) and INX and DEX in
two routines (PrintNumber). A documented routine whose code never
returns on any path now does not return for its contract either, unless a path ends at a `BRK`, which may come
back, as an Apple III SOS call does. The report test now gives 893 routines checked,
21 findings and 121 `Keeps:` items not verified, and 10 conditions fixed without an `always` (AppleSoft's two went
with the zero bytes).

### What it costs

`AnalysisLintBenchmarks` (Retrocore.Perf, Release, BenchmarkDotNet's default job, on the Linux container) times,
for three large roots, the edit path that publishes the first diagnostics (the assembly and the documentation lint,
which this change leaves as it was) and the analyses after it: from nothing, again with nothing changed, as after
typing in a comment, and after an operand changed (`lda #1` to `#2`, two versions in turn):

| Root | Edit path | Analyses, cold | Unchanged | After an edit |
|---|---|---|---|---|
| BBC MOS | 134 ms, 39 MB | 72 ms, 51 MB | 16 ms, 10 MB | 17 ms, 10 MB |
| AppleSoft | 158 ms, 79 MB | 14 ms, 8 MB | 10 ms, 7 MB | 10 ms, 7 MB |
| Business BASIC | 251 ms, 134 MB | 150 ms, 132 MB | 24 ms, 16 MB | 23 ms, 16 MB |

The edit path on main, with the same benchmark and the short job (3 runs, so wide error bars), was 104, 149 and 202 ms
against 123, 158 and 193 ms here, allocating the same within 0.1 MB (39.1, 78.8 and 133.6 MB): it does the same work. So
typing waits no longer for its first diagnostics than before; the analyses' diagnostics follow 10 to 25 ms later once a
root has been checked, and 15 to 150 ms on its first check. What a check with every routine cached still costs is the
setup over the whole image (its scan for references and numbers), the conditions' walk and the dead code's, and checking
each cached routine's bytes. An edit that moves code moves every routine after it, so those are analyzed again: the edit
above changes no size.

### Limits and follow-ups

- **The assembler's warning tier** runs `AnalysisLint` in `retrocore build` now
  ([The assembler's warnings](#the-assemblers-warnings)).
- **A memory map from the source or target**, so the editor's check knows ROM tables, as the report test does.
- **Keeps: items not verified**, as an information rule a project turns on.
- **Paths kept apart** through a join, for flags pushed and tested twice; **constants a compare proves**, as
  `cmp #X` then `beq` then `lda #X`; **calls that never return** whose code the analysis cannot follow to its end.

## The assembler's warnings

Item 1's first slice. The assembler's diagnostics have a severity (`AssemblyDiagnosticSeverity`): an error fails the
assembly, a warning does not. A warning names a lint rule (`AssemblyDiagnostic.Rule`), from the same table as the
documentation lint's (`DocumentationRules.AssemblerRules`), so `ignore=`, its quick fixes, rule completion and hover
work for it unchanged, and `AssemblyResult.Warnings` gives a successful assembly's, before exclusions:

| ID | What it reports |
|---|---|
| `user-warning` | A `.warning` directive's message, in native syntax and ca65's, where conditional assembly keeps it. |
| `indirect-page-wrap` | An NMOS 6502 `JMP ($xxFF)`, which reads its target's high byte from `$xx00`: a check of the code laid out (`AssemblyWarnings`), on the CPUs the instruction-set description gives the quirk (`indirect-page-wrap Mos6502`). |

Where they go:

- **`retrocore build`** prints a built target's warnings, the assembler's and the static analyses' (`keeps` and `uses`,
  and as information `never-taken` and `unreachable`), as `path(line): warning rule: message` (or `info`), after the
  target's own lines. `AssemblyLint` reads the documentation of every file the assembly took a statement or definition
  from or a warning is in, each once for all the targets, adds a `deprecated` warning at each use of a definition with
  a `Deprecated:` section (the editor's check, `DeprecatedUses`), and applies the files' exclusions. The target's BASIC
  sources' warnings follow, by the editor's analysis in the dialect the target reads them in (rule `basic`, which no
  exclusion turns off). After the last target, an exclusion of the assembler's rules that turns nothing off in any
  target that read its file, other than on a line conditional assembly left out, is information, unless a target was
  left out (`--target`), did not build, or its check failed; the analyses' are left to the editor and CI, as the build
  cannot see a contract inherited from another module, and `deprecated`'s are too, as the build reports only the
  assembler's rules' unused exclusions. Links name the module as the editor does for a target's root,
  `<project>.<target>.s`. Warnings do not fail the build; `--warnings-as-errors` makes a target with one fail (its files
  are written all the same). A fault in checking them is reported and leaves the target built. A `project` launch builds
  the same way but does not run them.
- **The editor** shows the assembler's warnings with the documentation's, coded with their rules, and the analyses'
  after, as before.
- **CI**'s check of every repository source runs them too, and there are none.

Not yet:

- **More rules.** The rest of item 3, CPU pitfalls (a zero-page pointer at `$FF`, undocumented or unstable opcodes on
  a CPU that has them, a branch that crosses a page in timed code, opted into), and item 2, unused and shadowed
  symbols.
- **ca65's warning severities.** `.assert e, warning, "message"` (and `ldwarning`) still fails like `error`; it
  could warn under `user-warning`.
- **The other ways to assemble.** `--assemble` does not print warnings yet.
- **The editor's documentation set.** The build reads only the files the assembly took, so an `Inherit:` of another
  module's routine does not resolve there, and it gives the set no model (`Enhanced`, `Original`), so a section under a
  model condition does not apply. The two can differ either way: the editor's analyses can find what the build's do not,
  and a routine with its own `Uses:` that inherits another module's `Out:` gets a `uses` warning in the build alone
  where a path changes a register that `Out:` lists. Passing the SDK's documentation to the build would close it.

## Open questions

- Where analysis runs: decided, see [In the editor](#in-the-editor). The language server runs the analyses as
  lint rules, and CI fails on them through the editor's lint of every repository source. `retrocore build` prints
  them with the assembler's own warnings ([The assembler's warnings](#the-assemblers-warnings)), and fails on them
  only with `--warnings-as-errors`.
- How a source says what the hints file says for disassembly: entry points, calls that never return or take inline
  bytes, data. Perhaps `;;` sections, which documentation already uses for `Entry:`.
- How `.if` builds are analyzed: once per build, as the documentation lint resolves each build's topics.
