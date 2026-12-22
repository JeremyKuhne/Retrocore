# Backlog: the 6809 and the TRS-80 Color Computer

Status: **built**: the MC6809 and the Color Computer 1, 2 and 3, phases 0-7, ROM sources included, so the machine
needs nothing external. The Hitachi 6309 is an option of each, and OS-9 runs from its own disks. What remains is the
known gaps below. The next CPU after the Z80, and the machine built around it, following the path the Z80 and the
Model I took.

## Why the 6809

It is the third great 8-bit CPU, and the Color Computer is the TRS-80 line's continuation. Its instruction set
also tests the shared ISA model where the 6502 and Z80 did not:

- a prefix-paged opcode map ($10 and $11 pages);
- indexed addressing with a postbyte that encodes the register, the offset size, auto-increment and indirection;
- PSHS and PULS register lists;
- TFR and EXG register pairs;
- two stack pointers.

## The CPU (done)

[`Retrocore.Cpu.M6809`](../../src/Retrocore.Cpu.M6809), like `Retrocore.Cpu.Z80`:

1. **The instruction set as data** ([`M6809Isa.txt`](../../src/Retrocore.Cpu.M6809/M6809Isa.txt)). The `$10` and
   `$11` prefix pages and postbyte operand fields (`indexed`, `pair`, `sysmask`, `usermask`) drive the assembler,
   disassembler, flow analyzer and documentation checks. The shared code knows those fields only through
   `PostbyteCodec`; [`M6809PostbyteCodec`](../../src/Retrocore.Cpu.M6809/M6809PostbyteCodec.cs) supplies the
   MC6809's, one per instruction set, and
   [`HD6309PostbyteCodec`](../../src/Retrocore.Cpu.M6809/HD6309PostbyteCodec.cs) the 6309's (its `W` indexed modes and
   extra `TFR` registers).
2. **The native syntax.**
   - `LDA [,X]`, `LDA 5,X`, `LDA ,X++`, `LEAX -2,U`, `LEAY Table,PCR`, `JMP [$FFFE]`;
   - immediate `#`;
   - direct-page versus extended chosen by value, or forced with `<` and `>` as Motorola does;
   - indexed offsets sized by value, a zero offset as none (`0,X` is `,X`, as Motorola's assembler and lwasm
     encode it), or forced with `<<` (5-bit), `<` and `>`;
   - register pairs for `TFR` and `EXG`, and register lists for `PSHS`/`PULS`/`PSHU`/`PULU`.
3. **A cycle-exact state-machine core.** Allocation-free per-clock stepping and snapshots, including the internal
   cycles of indexed modes, `SYNC`, `CWAI`, `FIRQ`, `IRQ` and `NMI`, verified against the pinned MC6809
   functional, cycle-count and interrupt test suites ([`Fetch-M6809Tests.ps1`](../../tools/Fetch-M6809Tests.ps1))
   and focused per-cycle bus traces.
4. **The 6309**, as a variant of the core: [below](#the-hitachi-6309).

## The Hitachi 6309

A CMOS 6809 that many CoCo owners fitted. In emulation mode it runs 6809 code cycle for cycle; its native mode is
faster, and both have its extra registers and instructions.

- **The core: built 2026-12-21**, as `M6809Variant.HD6309` of `M6809Processor`: E, F, W, Q, V, MD and the zero
  register, every added instruction and indexed mode, native mode, the undefined instruction and division by zero
  traps, and block transfers that an interrupt stops and that go on after it.
- **The instruction set: built 2026-12-21**, as `.cpu HD6309` in the assembler and disassembler, with hovers,
  highlighting and register and flag effects ([`HD6309Isa.txt`](../../src/Retrocore.Cpu.M6809/HD6309Isa.txt),
  [operands](../NativeAssembly.md#hd6309-operands)). Cycles are emulation mode's.
- **The CoCo's option: built 2026-12-21**: `cpu` of the launch, Start Machine and the Desktop, or a project target whose
  `cpu` is `6309`. The debugger lists the added registers and follows native mode's frames and the traps
  ([Coco.md](../Coco.md#debugging)).

The instructions, flags and times are from "The 6309 Book" (Burke & Burke, 1993) and the "HD63B09EP Technical
Reference Guide" (Chet Simpson and Alan DeKok), and what they leave out or have wrong from David Banks's
[Undocumented 6309 Behaviours](https://github.com/hoglet67/6809Decoder/wiki/Undocumented-6309-Behaviours), tested on
real chips. The checks:

- the 6809 programs in emulation mode, and the pinned suite's two 6309 programs
  ([`M6809ConformanceTests`](../../tests/Retrocore.Tests/M6809ConformanceTests.cs)). The 6809 functional program
  expects the 6809's `DAA` of an A of `$80`-`$99` with C set, which real 6309s do otherwise;
- the Book's programming card, in both modes
  ([`HD6309CycleTests`](../../tests/Retrocore.Tests/HD6309CycleTests.cs));
- MAME, an instruction at a time with random operands
  ([`HD6309OracleTests`](../../tests/Retrocore.Tests/HD6309OracleTests.cs)). The test lists the times and flags in
  which MAME differs from the documents.

Where the sources differ:

- **The Guide over the Book's card** for `SEXW` (4 cycles), `EIM ,X` and `TIM` extended (7, from the Guide's opcode
  table; its other tables have the Book's 5 for `TIM`), the inherent instructions of D, E and F and `CLRW` (3, and 2 in
  native mode), and `n,W` (5 and 2 added cycles, where the Book has 4). The card's `NEGW`, `ASRW` and `ASLW`, which the
  Guide does not have, trap: that leaves the 330 undefined opcodes Banks counted.
- **`SEXW`** extends W's sign into D, as the Guide has it; the Book has F's into W.
- **Indirect modes** add three cycles to the direct mode's emulation time. The Book agrees but for `[E,R]` and `[F,R]`
  (7, not 4) and `[n,W]` (7, not 8); the Guide has several figures too low for the pointer to be read. Native mode saves
  nothing in them, as both documents have one figure. MAME saves a cycle in `[n16,R]`.
- **The bit instructions.** Their postbyte has the source's bit number in bits 3-5 and the destination's in bits 0-2,
  as the Guide says, so `STBT` alone has the register's in bits 3-5; the Book has memory's there for `STBT`
  too. `BAND` to `BIEOR` change the register, as the Book says; the Guide's `BOR` example changes memory.
- **`LDQ`** and V: Banks found it unchanged, the Book has it cleared. Here the immediate form leaves it and the others
  clear it, as the functional program expects.
- **`TFR` and `EXG`** from an 8-bit register to a 16-bit one copy it to both bytes, as in MAME; the Guide has `TFR A,X`
  act as `TFR D,X`.
- **`BITMD`** changes only Z, as the functional program expects; the Book also has it set N and clear V.
- **CC and DP in 16-bit register arithmetic** read as CC in the low byte and DP in the high one, over zeros. MAME reads
  0. Banks found an internal register under DP, which holds the last value a read-modify-write instruction wrote back,
  among others, and which is not modelled.
- **`SYNC` in native mode** right after a one-cycle instruction loses that instruction's flags on real chips, now and
  then. That is not modelled.

## The CPU: undocumented behaviour (built 2026-11-12)

The core, the instruction-set description and the hover docs follow David Banks's
[Undocumented 6809 Behaviours](https://github.com/hoglet67/6809Decoder/wiki/Undocumented-6809-Behaviours) and David
Flamand's
[Comprehensive Document of 6809 Undocumented and Undefined Behavior](https://gitlab.com/dfffffff/6809_undoc/-/blob/main/6809_undocumented_behavior.pdf),
both from real chips, over MAME's `m6809` core where they differ (`X18`, `XADDU`, `DAA`'s V, halt and catch fire
taking interrupts, the store-immediate flags). [`M6809UndocumentedTests`](../../tests/Retrocore.Tests/M6809UndocumentedTests.cs)
pins each behaviour cycle by cycle, with MAME bug [06797](https://mametesters.org/view.php?id=6797) (`$10 $4F` is
`CLRA` on a real CoCo).

Decided 2026-11-12, and kept as is unless new evidence turns up:

- **Indexed mode `1RRI1010`** runs as `,R`. Flamand (page 6) describes an address formed from PC and a change to
  A in terms too ambiguous to build, and no known software uses it.
- **`$3E` (`XRES`)** leaves I and F alone, as the wiki states explicitly and MAME agrees; Flamand's table says it
  sets them.
- **`$10 $8D`** runs as `BSR`, as MAME does; Flamand found it unreliable on hardware, so no choice matches it.
- **Dummy reads.** Internal cycles stay bus-idle, where the chip reads PC or `$FFFF` as MAME models. Revisit with a
  MAME bus trace once the CoCo 2 runs, if I/O at those addresses turns out to matter.
- **`RESET` held for a single cycle** fetches a corrupted vector on hardware (Flamand, page 10); not modelled, as
  the machines hold RESET for many cycles and Flamand's account is incomplete.
- **Non-canonical indexed postbytes** (modes 7, 10 and 14, `$8F`, indirect `,R+` and `,-R`) execute but
  disassemble as bytes, which round-trip exactly; syntax waits for real code that uses them.

## The machines: Color Computer 1, 2 and 3

All three models are variants of one machine, as the Apple II family is: one project, one launch id, a model
setting. What they share and where they differ:

| | CoCo 1 (1980) | CoCo 2 (1983) | CoCo 3 (1986) |
| --- | --- | --- | --- |
| CPU | MC6809E, 0.89 MHz | MC6809E, 0.89 MHz | MC6809E (68B09E), 0.89 or 1.79 MHz |
| Memory map, clock | MC6883 SAM | MC6883 SAM (74LS785 on later boards) | GIME: MMU in 8 KB pages, 128 KB or 512 KB |
| Video | MC6847 VDG | MC6847, MC6847T1 with lowercase on the 2B | GIME: the VDG modes plus 40/80-column text and higher-resolution graphics, a 16-color palette, RGB or composite |
| RAM | 4, 16, 32 or 64 KB | 16 or 64 KB | 128 or 512 KB |
| ROM | Color BASIC 1.0-1.2, optional Extended 1.0-1.1 | Color BASIC 1.2-1.3 and Extended 1.1 | 32 KB: Color, Extended and Super Extended BASIC |
| Shared | Two MC6821 PIAs (keyboard matrix, joysticks, cassette, 6-bit DAC, sound multiplexer, sync interrupts), the cartridge port, the serial port | | Plus the GIME's own IRQ and FIRQ sources and timer |

MAME's drivers are the oracle: `coco` (1 and 2, with BASIC 1.0-1.2 as BIOS choices), `coco2b` and `coco3`.

### Decisions (agreed 2026-11-12)

- **Project and naming.** A new `Retrocore.Machines.Coco`, apart from the Model I's project: the CPU, memory map,
  video and storage share nothing with it but the floppy model. Launch id `coco` with `model: "coco1" | "coco2" |
  "coco3"`; the 2B (MC6847T1, BASIC 1.3) is an option of `coco2`, and RAM size an option of every model.
- **Shared chips.** The MC6821 PIA goes in `Retrocore.Machines.Chips`, as the Apple III's 6522 did.
- **Order.** CoCo 1 and 2 first (they are one design), then the CoCo 3, then disks, so each step runs software.
- **Defaults.** CoCo 1: 16 KB, Color BASIC 1.2 with Extended 1.1. CoCo 2: 64 KB, BASIC 1.2 with Extended 1.1
  (the 2B option, 1.3). CoCo 3: 128 KB, NTSC.
- **ROMs** are dumps you supply, as for the IIe and Model I, until native sources exist.
- **Review.** All phases are built, then reviewed once.

### Phases

Phases 0-6 are built (2026-11-12) and await review: fixtures, the CoCo 1 and 2, the VDG, cassette, sound,
joysticks and cartridges, the CoCo 3's GIME, the disk controller with the 6809's HALT input, and the debugger and
extension. [Coco.md](../Coco.md) describes what they emulate. Phase 7 followed:

7. **Native ROM sources** for Color, Extended, Disk and Super Extended BASIC, byte-identical and pinned by digest,
   maintained by hand: [CocoRomSources.md](CocoRomSources.md). Built: every model runs and debugs on the sources,
   with nothing external.

Known gaps in what is built:

- **GIME video.** Palette, border and compatible color-set writes show from the beam's dot; `$FF98`, `$FF99`,
  `$FF9F` and the VDG's other mode bits take effect at the line's picture start, where MAME's `gime.cpp` takes the
  GIME's mode, resolution and offset; it takes the lines per row at its first recording of the line's picture in the
  GIME's modes, and the lines per row, the VDG's other bits and the SAM's mode at each recording in the compatible
  mode, and applies `$FF98`'s burst phase and monochrome bits, taken here as the line starts, to the whole frame
  ([Coco.md](../Coco.md#the-coco-3)). Composite artifacts are MAME's artifacter in two-color graphics at 256 and 320
  dots, and at 512 and 640 dots in two and four colors, whose dots are a quarter of a color cycle, Retrocore's NTSC
  decode, anchored to the 256-dot colors but not checked against a capture of a real CoCo 3; colored palette entries
  there mix channel by channel. Four colors at 256 and 320 dots show their dots.
- **GIME interrupts.** Tested against MAME's `gime.cpp` (`CocoGimeTests`), with the 1986 and 1987 timers as the `gime`
  option; the MAME comparison, `Coco3GimeTimerAndBordersMatchMame`, passes on MAME 0.289 (2026-12-21), whose
  field is one line shorter. The slow timer counts lines as they start, the horizontal sync Tandy's service manual
  names as its input, where MAME times line lengths from the write, and the keyboard interrupt follows the strobed
  rows' falling edge where MAME fires as the first key goes down and as the last comes up.
- **Super Extended BASIC.** It has the BASIC thread and `basic` launches, as Color BASIC has on the CoCo 1 and 2
  ([debugging BASIC programs](BasicDebugging.md#color-basic)), and stops on the ?UL ERROR a missing ON ERR or ON BRK
  line raises past ERROR's hook.
- **Cassette.** `.wav` recordings play as sound through the comparator and save as `.cas` or `.wav`; recordings
  through the DAC still record as `.cas` bytes, written as `.wav` from them, not as the DAC's samples.
- **Serial.** The serial I/O port and the RS-232 Pak send to files and receive through `ISerialLine`
  ([Coco.md](../Coco.md#serial-ports)), and the host sends them characters with `retro/device`'s `send`. The port's
  carrier detect (PIA 1's CA1) is not driven, as nothing in the ROMs reads it. The pak's terminal ROM is the SDK
  source `Rs232Pak.asm`, or its dump.

OS-9 (done, 2026-12-22): Level One, Level Two and Multi-Vue boot from their disks and run
([Coco.md](../Coco.md#os-9)). It took two changes: the disk controller's READY is tied true, and headerless images of
two-sided OS-9 disks are read as such.

## Tooling

The assembler, disassembler, debugger and extension need no new structure; a 6809 debug target adds:

- a call tracker for JSR, BSR, LBSR and the interrupts, which stack the whole register set, verified against
  the stack as the Z80's is;
- the register view, with both stacks, DP and CC's flags;
- `Keeps:` sections naming 6809 registers, and its flags by the shared words (`carry`, `half-carry`; the
  6809's E and F flags need words of their own), from `flag` lines in its instruction-set description.

[More dialects](Dialects.md) covers the Motorola, EDTASM+ and lwasm syntaxes.

## Testing

- The CPU against the pinned MC6809 functional, cycle-count and interrupt programs and the HD6309 functional and
  interrupt programs (`tools\Fetch-M6809Tests.ps1`) and Motorola Appendix F per-cycle bus traces.
- The machines against MAME's `coco`, `coco2b` and `coco3` with the same keystroke oracle the Model I uses
  ([`Trs80Oracle.lua`](../../tools/Trs80Oracle.lua) generalized).
- The ROM sources pinned by digest.
- A DAP script like the Model I's.

Every download (ROM dumps, test suites, MAME's machine) is approved first, as before.
