# Static analysis of assembly sources

Retrocore checks what assembly sources promise without running them: that a routine keeps the registers its `Keeps:`
names and changes no others than its `Uses:` lists, which branches never go one way, and which code only those would
reach. The checks are rules of the editor's lint, and `retrocore build` prints them with the assembler's own warnings.
This page says how they work and what they cannot see. [Checked contracts](DocComments.md#5-checked-contracts) lists the
lint's rules, and [turning a rule off](AssemblyStyle.md#turning-a-rule-off) says how to exclude one. What is still to do
is in the [backlog](backlog/StaticAnalysis.md).

- [In the editor](#in-the-editor)
- [The assembler's warnings](#the-assemblers-warnings)
- [Flow analysis](#flow-analysis)
- [Register and flag effects](#register-and-flag-effects)
- [The Keeps and Uses check](#the-keeps-and-uses-check)
- [Flag values](#flag-values)

## In the editor

The analyses are lint rules in the language server (`AnalysisLint`, in `Retrocore.Assembler`), which `retrocore build`
also runs ([The assembler's warnings](#the-assemblers-warnings)). They are warnings and information under four rule IDs,
so `ignore=`, its quick fixes, rule completion and hover work for them as for the others
([DocComments.md](DocComments.md#5-checked-contracts)):

| ID | Severity | What it reports, and where |
|---|---|---|
| `keeps` | Warning | A register or flag `Keeps:` (or an entry's keeps clause) lists that a path to a return surely changes, at the instruction that changes it, named for the item (`keeps:X`), with the `;;` section as related information. Where the paths only disagree at a join, at the section. |
| `uses` | Warning | A register a routine with `Uses:` surely changes that `Uses:`, `Out:` and `Keeps:` don't list, the same way (`uses:Y`). |
| `never-taken` | Information | A conditional branch, call or return the known flags always decide against, faded as unnecessary. |
| `unreachable` | Information | A run of code only the way a fixed condition never goes reaches, faded as unnecessary, with the condition as related information. |

### How it is placed

- **Language-server warnings, not assembler ones.** The editor is where the documentation lint already runs, with
  exclusions, quick fixes and a CI gate over every source, and the analyses need what it has: the documentation
  set, other modules' documentation for `Inherit:`, and the assembled image. The assembler's warnings
  are published beside them ([The assembler's warnings](#the-assemblers-warnings)).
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
  one: memory holds where values came from but no bits, and a ROM table decides no branch.
- **Keeps: items not verified** are not reported: there is no rule off by default, and they are analysis limits, not
  problems in the source.

### How it runs

- The workspace publishes the assembly's and the documentation's diagnostics, then runs the analyses in
  the same background attempt and publishes again with theirs added. The documentation lint does not judge
  the analysis rules' exclusions; the second pass checks those alone, so one is not called unused before the analyses
  ran. They run once the SDK is indexed and only on an assembly without errors.
- The next edit cancels them: the token is checked before each routine's analysis and every 4,096 steps of one,
  and a root's checks run one at a time, so one canceled finishes its step before the next starts. Until they
  run again, the root's publish carries what they found last in the files whose lines an edit has not added or
  removed, so their diagnostics do not flicker off with each edit while typing nor sit on lines that moved; an
  assembly they will not run on, as one with errors, drops them, and closing a root's last open file frees its
  cache and drops them too.
- **A cache per routine** (`AnalysisRoutineCache`) keeps each analysis from one check to the next, with the bytes of the
  instructions it reached (and the bytes the CPU may read after them), which of those the source assembles and which a
  store may change, and what it took of each callee. The next check takes it where all of those are the same, comparing
  a callee's summary by what the engine takes of it. A routine an edit leaves alone, and that calls nothing the edit
  changed, is not analyzed again, but one that the edit moves to another address is. It works without a memory map only,
  as a map makes data tables part of an analysis.

An exclusion's reason says which limit it works around: arithmetic that restores a value, memory a callee saves, a
branch decided by memory or by what callers pass, a compare that proves a register equals the constant then loaded, a
call that never returns, or two branches on one pushed status with a join between. CI's
`EveryRepositorySourceIsCleanInTheEditor` runs the analyses over every source under `src`, `sample` and the templates.
`AnalysisLintBenchmarks` (in `Retrocore.Perf`) times them; they follow the edit's first diagnostics, which do not wait
for them.

## The assembler's warnings

The assembler's diagnostics have a severity (`AssemblyDiagnosticSeverity`): an error fails the
assembly, a warning does not. A warning names a lint rule (`AssemblyDiagnostic.Rule`), from the same table as the
documentation lint's (`DocumentationRules.AssemblerRules`), so `ignore=`, its quick fixes, rule completion and hover
work for it unchanged, and `AssemblyResult.Warnings` gives a successful assembly's, before exclusions:

| ID | What it reports |
|---|---|
| `user-warning` | A `.warning` directive's message, in native syntax and ca65's, where conditional assembly keeps it, and a ca65 `.smart` that can't follow a status mask that is not yet a constant. |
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
  after.
- **CI**'s check of every repository source runs them too.

ca65's `.assert e, warning, "message"` and `ldwarning` fail as `error` does, and `--assemble` prints no warnings.

## Flow analysis

`AnalysisEngine` (`src/Retrocore.Assembler/Assembler/AnalysisEngine.cs`) follows code from entry points and the
CPU's vectors, without recursion, and records which instruction owns each byte, so a target in the middle of an
operand is told apart from an instruction boundary. A caller can pin ranges as code or data
(`AnalysisRegionKind`), and mark calls that never return or that take inline bytes or a zero-terminated string
(`AnalysisCallKind`: `NoReturn`, `InlineBytes`, `InlineZeroTerminated`). It reports references by kind: call,
jump, branch, vector, indirect jump, read, write and read-write.

What it knows of each CPU comes from the instruction-set descriptions (`OpcodeTables.txt`, `Z80Isa.txt` and the rest):
the `flow` lines (`InstructionFlow`), the `access` lines (`MemoryAccess`), the vectors, the flags by word, and quirks
such as `indirect-page-wrap Mos6502`. Most descriptions also say which registers and flags each instruction reads and
writes, in the [effects lines](#register-and-flag-effects) that the checks need.

Three features use it:

- **The disassembler** (`retrocore-disassembly` skill), with a JSON hints file (`entries`, `data`, `names`,
  `comments`, `noReturn`, `inline`), a byte-identical reassembly check, and a report of the bytes no followed code
  reached.
- **Retrocore Memory's listing** (`DebugSession.MemoryAnalysis.cs`, [Memory.md](Memory.md)), which guesses at
  code and data where no source describes the bytes ([Memory.md](Memory.md#retrocore-memory)).
- **A file's instructions** in a disk or tape image (`CodeMap`, [DiskImages.md](DiskImages.md)), which also looks for
  tables of addresses and for routines that nothing calls.

## Register and flag effects

Each instruction's register and flag effects are data in its CPU's instruction-set description, for the 6502 family
(`OpcodeTables.txt`: the NMOS 6502 with its undocumented opcodes, the WDC and Rockwell 65C02s, and the 65SC02 subset),
the 65C816, the Z80, the 6809 and the HD6309, the 6800 family, the MELPS 740, and the 8080 and 8085. Undocumented
opcodes are included; the HD6309's division by zero, which traps, is not. All but the 65C816's are checked against
execution. The 65C816's routines are not followed yet, as the engine models flat 16-bit addresses. The other
descriptions, as the 8088's, 80286's, 68000's and TMS 9900's, have no effects, so nothing checks those CPUs' routines.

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

The cores do not read the data, and the generator that builds the 6502 cores skips `[isa]`, so execution does not depend
on it.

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
  says no more than the cores do, and no less.
  The HD6309 runs in the 6809's test, in both of its modes, with short block transfers and without divisions by zero.
- `M6800EffectsTests.EffectsMatchExecution` and `M740AssemblerTests.EffectsMatchExecution` run every encoding too, but
  check only that what the data leaves out keeps its value and that constants take theirs, and on the 6800 that indexed
  forms read X.
- `M6502EffectsMatchSingleStepVectors` and `Z80EffectsMatchSingleStepVectors` (category `Conformance`) check the
  same unchanged, constant and stack claims against the SingleStepTests vectors the cores are certified against:
  7,660,000 for the 6502 family and the Z80's 1,604 files. They need the fixtures from
  `tools/Fetch-ProcessorTests.ps1` and `tools/Fetch-Z80Tests.ps1` and are inconclusive without them. The 6809
  has no such vectors; its core is checked by the functional, cycle and interrupt programs
  (`M6809ConformanceTests`, from `tools/Fetch-M6809Tests.ps1`) and `M6809UndocumentedTests`, so its effects are
  as good as the core. So are the 8080's: its core runs 8080PRE, TST8080, CPUTEST and 8080EXM
  (`I8080ExerciserTests`, from `tools/Fetch-I8080Tests.ps1`), the 8085 the first two, and the 8085's K and V follow
  Ken Shirriff's tracing of the silicon, which the core cites, more than any exerciser.
- `BranchConditionTests.ConditionsMatchExecution` runs every conditional branch, call and return of the 6502, both
  65C02s, the Z80 and R800, the 6800, the 6809, the 8080 and the 8085 on its core, 64 times from random flags with a
  fixed seed, and checks it goes where its condition says, and that a conditional call or return moves the stack exactly
  when taken; every conditional encoding must have a condition, but `DJNZ`, `BBR` and `BBS`, and every one with a
  condition must be one it runs.
- `MemoryAccessDataTests.WritesAreDeclared` runs every encoding of the same sets on its core and checks the
  `access` lines: one that writes memory beyond what it pushes is a write or a read-write, and one that is writes.
  The Z80's `INI`-style block inputs, which a port feeds, are given by hand.
- `InstructionFlagsTests`: every hover's and inspector's flags come from the data, and match flags listed by hand
  (`M6502HoverFlagsComeFromTheEffects`, `OtherHoverFlagsComeFromTheEffects`). Only documented flags are shown, so the
  Z80's X and Y and the 8085's K and V are left out, and "all" means every documented flag. B, only a bit of the byte
  `BRK` and `PHP` push, is no flag, so `BRK` shows I, and D I on the 65C02s. Each row of a hover's table has its
  encoding's flags, and where the operands decide, the mnemonic's line lists each possibility, fewest first: `ADD` on
  the Z80 shows "H N C or all, by operands", and `TFR`'s row "none or all", from its postbytes.

## The Keeps and Uses check

`AnalysisContracts` (in `Retrocore.Assembler`) takes an assembled source, its documentation and the instruction set,
follows each routine that documents `Keeps:` or `Uses:` from its entry, and reports what the code contradicts: a
register or flag `Keeps:` names that some path changes, and, where there is a `Uses:`, a register some path changes that
`Uses:`, `Out:` and `Keeps:` do not list. `Check()` returns the findings with the routines checked, the `Keeps:` items
it could not verify, and the routines it skipped, with the reason. The debugger checks the same contracts as the code
runs (`checkContracts` and `checkUses`).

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
  restoring return; bytes the source does not assemble; an address for which statements assemble different code, or
  different data, as Pascal's interpreter does in its two banks at `$D000-$DFFF` (code over data stays); and any
  65C816 code. A routine that pushes data and then calls such a
  helper, as SAVE_X_Y does, changes its own caller's stack, so its callers are skipped too. A routine with other
  paths that return is followed in part: a sure change on those is still a finding, but the routine is listed with
  the skipped ones, not counted as checked, and the `Keeps:` items it does not contradict are not verified.

### Entries that rely on their callers

An `Entry:` label's promise may hold only because of what its callers pass, as the MOS's SET_STATUS_BITS keeps carry
only because every caller passes a bit to set. An entry whose own analysis, with nothing known, contradicts its promise
is checked again from each direct call to it, starting with what the caller's registers and flags hold there, but not
its stack pointer, which the call moves: a sure change with any caller's values is a finding. Each call's values come
from its straight run of code, followed from the run's start with nothing known there, as for each caller's `lda
#CFS_INPUT_OPEN` then `jsr SET_STATUS_BITS`. A run starts at a label (not an equate), a jump's or branch's target, an
address the code writes as a number (an operand that is no direct target, or any two bytes of one data statement, and
the address after it, for an RTS) where an instruction starts, as an RTS table's `CATALOGUE-1` is at CATALOGUE, since a
font's bytes may read as numbers too, or after an instruction that may go elsewhere (a jump, branch or return), and is
cut short after 64 instructions. The first finding stands where some call's run cannot be followed to the call, where a
patched byte, or data that code falls into, jumps to, or that a number in data points at, as a `JMP (Vector)` may go
(not one an instruction only reads, as `lda Table`), comes just before a run, as a skip written `.byte $2C`, or a way in
lies inside one of its instructions, as a jump to an operand byte, and for an entry whose address the code also takes as
data or writes as a number, or that is exported, since programs outside the assembly may call it with any values. A jump
or branch to an entry is no call: the code that takes it is followed through the entry with its own values. But one from
outside the entry's routine may follow a pushed return address, as a JSR would, so such an entry keeps its finding, as
does one that code from outside its routine falls into. Not seen: a number that points into the middle of an
instruction, as a `JMP (table)` into an operand byte; a return address pushed as two numbers rather than a name; a jump
within the entry's own routine after a pushed return address; and a way in before a run whose instructions, decoded from
there, take more than one step to reach it.

### What it does not see

- **Branches decided by memory or by what a caller passes,** as the MOS's `ora VDU_STATUS` then `bne ... ;
  always: a bit is set`: [flag values](#flag-values) decide branches on constants, so `ldy #0` then `beq` and
  `lda #CFS_ACIA_WRITING` then `bne` go one way, but not these. An `Entry:` is checked again with each caller's
  values, from the caller's run of code, where its own analysis contradicts its promise, but a routine's start is
  not, nor a branch inside a routine on what its own caller passed; an address the code computes, as from two
  bytes loaded apart, is not seen as a way into a run.
- **Arithmetic that restores a value,** as IsLetter's `sbc #$5B` and `sbc #$A5`, which leave A as it was.
- **Memory saved by a callee,** as NetFS's SAVE_CALL_REGISTERS stores X and Y for NFS_CALL_RETURN to load back:
  a summary would need the fixed addresses a routine stores and writes.
- **Data pushed by the caller** and pulled by the routine, as the MOS's INVERT_TEXT_CELL documents with
  `STACK = the flags and A`.
- **Calls into other modules,** which run into unassembled bytes; cross-module
  contracts would let them be checked.
- **Calls that never return or take inline bytes,** which a source cannot say yet.
- `Keeps:` of memory is not checked, only of registers and flags.
- **Stack addresses through memory or the stack,** as a stack pointer stored with `LD [nn],SP` and loaded back, or
  pushed and pulled, are not known to be stack addresses again, so a write through them is not seen as one; nor
  are those a callee the analysis cannot see leaves. A callee it follows passes on those it works out, and while
  the caller holds one, every register a callee changes may be one, as INX on the X a TSX gave; a call then to a
  routine that writes through a pointer or an index, or that the analysis cannot see, stops the routine, as the
  callee may write into the caller's stack through the address it is given.
- **Stores to a fixed address in the stack,** as the 6502's `STY $0104`, are not seen as writes into it, since
  where the stack pointer is at entry is not known.

## Flag values

The same engine (`AnalysisRoutineEngine`) finds values, which decide branches. Each register, flag and stacked value
carries the bits of it that are known, all of them for a constant, beside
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
  branch or jump drops them, as a loop may wait for an interrupt to change the byte. Calls forget memory.
- In ROM, a byte the source assembles as data, as a `.byte` table, reads as itself, so `lda Table,x` with X known
  to be 0 to 3 has the bits all four entries share. Code bytes do not: code may run elsewhere, as AppleSoft's
  character reader is copied to page zero and run there with its `lda $EA60` operand rewritten, and its `$EA60`
  would otherwise read as AppleSoft's ROM. A store to ROM is not remembered.
- A device, or nothing, gives back nothing known, and a store there is not remembered.

The editor and the build have no map yet. `ContractAnalysisSdkTests.SdkSourcesReport`, which runs the check over the
larger SDK sources and prints what it finds, captures each module's map from its machine in the state it runs in
(`MemoryMapTests` check them against the machines' documentation):

| Module | Machine | State |
|---|---|---|
| Monitor, AppleSoft, the IIc's and IIc Plus's ROMs | Apple IIe | After reset: RAM, I/O at `$C000-$C0FF`, the system ROM over the language card |
| IIe firmware | Apple IIe | With SETINTCXROM, so the internal ROM is at `$C100-$CFFF` |
| BBC MOS, BASIC, DFS | Model B | After reset: RAM to `&7FFF`, paged ROM and the MOS, I/O at `&FC00-&FEFF` |
| CoCo 3 BASIC, ROM | CoCo 3 | Running from RAM, as reset leaves BASIC: the MMU on, the SAM all RAM |
| Kaypro MBASIC, CCP, BDOS and BIOS | CP/M | All RAM |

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

### What values miss

- **Some CPUs' results.** Instructions of the 6801, HD6301 and MELPS 740 are not run, so only the effects lines'
  constants are known there, and `LDA #0` decides no branch.
- **Writes through other pointers** are taken to miss the stack: only one through a stack pointer, or a register
  holding its entry value, changes what was pushed, and one at an offset past what the routine pushed, into its
  caller's data, is not seen.
- **Patched code** is found only through stores to a fixed address or an indexed one from a base; one through a
  pointer, a base register (the Z80's `[IX+d]`) or the 6809's direct page is not.
- **Names later in a section** that share a meaning, as `carry = set when found, X, Y = the offset`, are read as
  part of the meaning before them, so the check takes them as not documented. Name them first, as OSFILE_SEARCH and
  NFS_OSFILE_INFO do.
- **Maps are of one state.** A program that switches banks, as an Apple II one that runs from the language card,
  needs the map of the state each part runs in; a source cannot say it yet. Where the map is wrong, a table reads
  as the wrong bytes. RAM bits are kept between a store and a load with no loop between, which code that an
  interrupt changes memory under, without a loop, would break.
- **Known bits of RAM in a read:** the core takes a RAM byte only when it is all known.
- **Wider unknowns:** an instruction with more than 12 unknown bits, as a compare of two unknown bytes or a
  16-bit index, is not run, so its result is unknown.
- **Code no documented routine reaches** is not analyzed, so a fixed condition is fixed in the routines followed.

`FlagValueAnalysisTests` cover how values are found and decide branches, and `AnalysisSoundnessTests` hold the cases
where the analysis once claimed what the code does not do.
