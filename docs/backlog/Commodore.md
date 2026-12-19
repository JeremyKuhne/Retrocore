# Backlog: the Commodore VIC-20, 64 and 128

Status: **agreed 2026-11-25** ("Start phase V1"). Phases V1 to V6 are built: V5's DOS source builds the 1540's and
every 1541 revision but 901229-04, which has no dump, and the drives run from it
([Dos1541.md](../conversions/Dos1541.md)). The dialect is `cbmbasic`, with `petbasic` kept as its alias. For the 64,
C1 to C4 are done, C1e with 23 of VICE's VIC-II screenshot programs kept as documented known failures. The 128's
phase D1 started 2026-12-18: D1a, the MMU and C128 mode's banking, is built.

Commodore's three home computers after the PET share most of what they are made of: a 6502 family processor,
Commodore BASIC 2 (7.0 on the 128), a kernal with the same jump table, the Datasette, and the serial bus with the
1540, 1541 and 1571 drives on it. Each adds its own video and sound chip, and the 64 and 128 add CIAs and the SID.

| Machine | Year | Processor | Video | Sound | What is new to Retrocore |
| --- | --- | --- | --- | --- | --- |
| VIC-20 | 1980 | 6502 at 1.02 MHz (NTSC) or 1.11 MHz (PAL) | VIC 6560/6561, 22 × 23 characters, colour RAM | In the VIC: three square voices, noise | The VIC chip, the serial bus, the 1540 and 1541, cartridges and RAM expansions |
| Commodore 64 | 1982 | 6510 at 1.02 MHz (NTSC) or 0.99 MHz (PAL) | VIC-II 6567/6569, 40 × 25, bitmaps, eight sprites | SID 6581 | The 6510's port, the PLA's banking, the VIC-II's cycle stealing, two CIAs, the SID, `.crt` cartridges |
| Commodore 128 | 1985 | 8502 at 1 or 2 MHz, and a Z80 | VIC-IIe for 40 columns, VDC 8563 for 80 | SID | The MMU, two processors on one bus, the VDC, C64 mode, CP/M 3.0, the 1571 |

The goal is the Apple IIe's level of support, for each machine:

- the models and their ROMs, built from byte-identical SDK sources in the maintained style
  ([ConvertingSources.md](../ConvertingSources.md));
- the video, keyboard, joysticks and paddles, sound, tape, cartridges and disks;
- the debugger at source level and at BASIC level;
- the extension, Start Machine and the Desktop;
- media that saves;
- MAME traces as the oracle.

The VIC-20 is first and is finished, through the debugger and clients, before the 64 starts. The 64 is finished
before the 128 starts, since the 128 contains a 64.

## What the PET already gives

The PET's work ([Pet.md](Pet.md)) is most of the groundwork:

- **The 6502 core**, with undocumented opcodes, RDY that holds reads only (as the VIC-II's BA needs), and SO (as the
  1541's byte-ready line needs). No core change is expected; the 6510's port is on the bus.
- **`Via6522`**: the VIC-20 has two, the 1540/1541 two, the 1571 two.
- **The shared Commodore BASIC modules** behind `Basic2.asm`. The VIC-20's and the 64's BASIC are BASIC 2 with
  other I/O, so each is a new root over the same modules.
- **`Retrocore.Media.Commodore`**: `CommodoreTape`, `TapFormat` (which already reads the VIC's and 64's clocks),
  `CommodoreWave`, `CommodoreTapeBuilder`, `CommodoreDisk`, `GcrLayout`, `D64Format` and `G64Format`. The 1541 writes
  the 4040's format, so a `.d64` is the same image.
- **`CommodoreDatasette`** (the PET's `PetDatasette`, renamed for the VIC-20 to share), counting its tape in the machine's cycles.
- **`Cbm4040Fdc`**, whose GCR read and write logic is the model for the 1541's gate array.
- **`PetBasicDialect`**, whose BASIC 2 tokens are the VIC's and the 64's exactly.
- **`WesternDigitalFloppyDiskController`**, which gains the WD1770 for the 1571.
- **The Z80 core and CP/M experience** (SoftCard, Kaypro), for the 128's CP/M mode.

## The hardware

From MAME's `vic20`, `c64` and `c128` drivers, Commodore's programmer's reference guides and schematics, and the
chips' data sheets. Each machine's first phase confirms its rows.

### VIC-20

| Part | What it is |
| --- | --- |
| CPU | 6502 at 1.0227 MHz (NTSC, 14.318 MHz / 14) or 1.1084 MHz (PAL, 4.434 MHz × 4 / 16). |
| RAM | 5 KB: 1 KB at `$0000-$03FF` and 4 KB at `$1000-$1FFF`, with the screen at `$1E00`. 3,583 bytes free. |
| Expansion | 3 KB at `$0400-$0FFF` (VIC-1210), and 8 KB blocks 1-3 at `$2000-$7FFF` (VIC-1110, VIC-1111). Block 5 at `$A000-$BFFF` is the cartridge's, and cartridges that start with `A0CBM` start themselves. With 8 KB or more the screen moves to `$1000`. |
| Character ROM | 4 KB at `$8000` (901460-03): upper case and graphics, and upper and lower case, each with reverse video. |
| VIC | 6560 (NTSC) or 6561 (PAL) at `$9000-$900F`. Sees 16 KB of its own, mapped onto the CPU's with A13 inverted, so it can show RAM at `$1000-$1FFF` and the character ROM, but not the expansion. Screen size, origin and character height (8 or 16) are registers. Colour RAM is 1 K × 4 bits at `$9400`. Sound: three square-wave voices an octave apart, noise, and a volume. Two paddles (POTX, POTY) and a light pen. |
| VIA 1 (`$9110`) | NMI. RESTORE on CA1, the serial bus's ATN out and its CLK and DATA in, joystick up, down, left and fire, the cassette sense and motor, and the user port. |
| VIA 2 (`$9120`) | IRQ. The keyboard matrix (8 × 8), the jiffy timer, the cassette read and write, the serial bus's CLK and DATA out, and joystick right. |
| Video | NTSC: 65 cycles × 261 lines. PAL: 71 cycles × 312 lines. 16 colours, with a border, a background, and a per-character colour from colour RAM; multicolour characters. |
| ROMs | BASIC 2 at `$C000` (901486-01), the kernal at `$E000` (901486-06 NTSC, -07 PAL). |
| Serial bus | ATN, CLK, DATA (and SRQ, unused by the VIC). Devices 4-30; drives at 8. |

### Commodore 64

| Part | What it is |
| --- | --- |
| CPU | 6510: a 6502 with a six-bit port at `$00`/`$01`. Bits 0-2 (LORAM, HIRAM, CHAREN) choose the banking, bits 3-5 the cassette write, sense and motor. |
| RAM | 64 KB, with 38,911 BASIC bytes free. |
| Banking | The 906114-01 PLA, from the port's three lines and the cartridge's GAME and EXROM, maps BASIC (`$A000`), the kernal (`$E000`), the I/O or character ROM (`$D000`) and the cartridge's ROML and ROMH, including the Ultimax mode. MAME has the PLA's fuse dump, so its logic can be checked exactly. |
| VIC-II | 6567 (NTSC: R8 has 65 cycles × 263 lines; the early R56A 64 × 262) or 6569 (PAL: 63 × 312). Sees one of four 16 KB banks, chosen by CIA 2. Text, bitmap, multicolour and extended colour modes, eight sprites with collisions, raster interrupts, smooth scrolling. Halts the CPU through BA and RDY on bad lines (40 cycles) and for sprite fetches. |
| SID | 6581: three voices of four waveforms with ADSR envelopes, ring modulation and sync, a multimode filter, a volume, and two paddle inputs. The 64C has the 8580. |
| CIA 1 (`$DC00`) | IRQ. The keyboard matrix, both joysticks, the paddle select, the jiffy timer, and the cassette read on FLAG. |
| CIA 2 (`$DD00`) | NMI. The serial bus, the VIC-II's bank, the user port and RS-232. RESTORE is wired to NMI as well. |
| ROMs | BASIC 2 at `$A000` (901226-01), the kernal at `$E000` (901227-01, -02 or -03, -03 the last), the character ROM (901225-01). |
| Expansion port | Cartridges: 8 KB, 16 KB and Ultimax, and bank-switched types in the `.crt` format. |

### Commodore 128

| Part | What it is |
| --- | --- |
| Processors | 8502 (a 6510 that can run at 2 MHz) and a Z80 at 4 MHz, clocked only in half of each cycle, so about 2 MHz. One runs at a time; the MMU switches them. |
| RAM | 128 KB in two 64 KB banks, with shared "common" RAM at either end and relocatable zero and stack pages. 122,365 BASIC bytes free. |
| MMU 8722 | The configuration register and its four presets, the mode (C128, C64, Z80), the common RAM, the page pointers, and the 40/80 key and the GAME and EXROM lines. With the 8721 PLA, which MAME has only as a bad dump, so it is built from the reference guide's memory maps and chip-select descriptions (zimmers.net's equations file is unlicensed code, and not read). |
| VIC-IIe | 8564 (NTSC) or 8566 (PAL): the VIC-II with two more keyboard lines and the 2 MHz bit. At 2 MHz the 40-column screen goes blank. |
| VDC 8563 | 80 × 25 RGBI from its own 16 KB of RAM (64 KB on the 128DCR), reached through two registers. Its own character set, attributes, block copy and fill, smooth scrolling and bitmaps. |
| SID, CIAs | As on the 64. CIA 1's serial port drives the fast serial bus. |
| Keyboard | The 64's matrix with the keypad and extra keys (ESC, TAB, ALT, HELP, LINE FEED, NO SCROLL, the cursor keys, 40/80, CAPS LOCK). |
| ROMs | BASIC 7.0 low and high (318018 and 318019), the kernal with the screen editor, the monitor and the Z80 BIOS (318020), the C64 ROMs (251913-01), and the character ROM (390059-01). Revisions -02/-03 (1985) and -04/-05 (1986). |
| 1571 | A 6502, two VIAs, a CIA for the fast serial bus, a WD1770, and the 1541's GCR logic. Double-sided: 340 KB as `.d71`, and MFM for CP/M disks. It runs as a 1541 on a VIC-20 or 64. |

## Answered questions

Answered 2026-11-25:

1. **Commodore's listings: the PET's rule.** Commodore's own listings survive for the VIC-20's and 64's BASIC and
   kernals, the 128's BASIC 7.0, kernal, editor and monitor, and the 1540, 1541 and 1571 DOS. Every source is our own,
   written from the dumps; the listings give names only, kept as `;; Also:`.
2. **NTSC is the default**, with PAL an option on every model, both tested from each machine's first phase.
3. **The 128's CP/M mode is in the plan**, as its own phase after C128 mode, C64 mode and the 1571.
4. **Every drive's DOS becomes a source**: the 1540 and 1541 after the VIC-20's ROMs (phase V5), the 1571 with the
   128's (phase D5). Added 2026-12-06: the PET's 2040 and 4040 too, with their controller ROMs and GCR PROM (the PET
   plan's phase 7, built the same day).

## Proposed decisions

1. **The project and ids.** All three join `Retrocore.Machines.Commodore`, in folders `Vic20`, `C64` and `C128`, with
   the shared serial bus and drives in `Serial`. The machine ids are `vic20`, `c64` and `c128`; `model` names the
   variant, as `pet` does.
2. **The models.**
   - `vic20`: `ramExpansion` none (the default), 3K, 8K, 16K, 24K, or 3K plus 24K (32K), and `video` ntsc or pal.
   - `c64`: `video` ntsc (6567R8), ntsc-r56a (the early 6567R56A) or pal (6569); `kernalRevision` 3 (the default), 2 or 1; `sid` 6581 or 8580.
   - `c128`: `video` ntsc or pal; `romRevision` 1986 (the default) or 1985. C64 mode and CP/M mode are how it runs,
     not models.
3. **The chips are shared parts.** `Cia6526`, `Sid` and `Vic6560` go into `Retrocore.Machines.Chips` beside `Via6522`
   and `Pokey`; the VIC-II and VDC stay in the Commodore project, since only it uses them.
4. **The SID is our own model**, written from the data sheet and Commodore's and Bob Yannes's descriptions, and
   checked against MAME's output and recordings of real chips. reSID, which MAME and VICE use, is GPL and Retrocore
   is MIT, so it is not ported or followed. The filter is the hard part: phase C1 builds it to the data sheet's
   curves, and a closer model of the 6581's distortion is in Later.
5. **The drives at the hardware level.** The 1540, 1541 and 1571 run their own DOS on an emulated 6502, as the 4040
   does. Fast loaders, which most 64 software uses, upload code to the drive, so a trap-based virtual drive would not
   run them. [Disk speed](MediaSpeed.md) can later Skip proven standard operations without changing the true-drive
   path for uploaded code or custom loaders.
6. **The sources** are in the maintained style: names that say what a thing is, and Commodore's published names
   (the reference guides' and *Mapping the VIC*'s and *Mapping the 64*'s labels, and the listings' names) as
   `;; Also:`. BASIC 2 for the VIC-20 and the 64 are roots over the shared Commodore modules. The kernals for each
   machine are one source per machine with switches for their revisions and video standards.
7. **The dialect.** `petbasic` becomes `cbmbasic`, which names every version (2, 4 and 7.0), with `petbasic` kept as
   an alias. A running machine reads and writes programs with its own version, as now. BASIC 7.0 is new tokenizing
   (two-byte tokens behind `$CE` and `$FE`) and gets its own conformance test against the 128's CRUNCH.
8. **The oracles.** MAME 0.289's `vic20`, `vic20p`, `c64`, `c64p`, `c128` and `c128p`, and its `c1541` and `c1571`,
   for traces. For the VIC-II's and SID's timing, public test programs (Wolfgang Lorenz's 6510 suite and the VICE
   test programs, run as fixtures, never committed) where MAME's timing is known to differ, as Altirra was for the
   Atari. perfect6581 (MIT), a simulation of the 6581's netlist, for voice 3 of the SID; its traces are committed.
9. **Each phase ends in a review** before the next one starts. Source phases have a review after each ROM.

## Phases

### 0. Fixtures and references

They are under `%USERPROFILE%\Retrocore` and are never committed. Each folder has a `README.txt` with sources and
hashes.

**Fetched 2026-11-25**, with your OK in the request:

- **`vic20-roms`**, **`c64-roms`**, **`c128-roms`**: MAME 0.264's non-merged `vic20`, `vic20p`, `vic1001`, `c1540`,
  `c1541`, `c64` (also `c64p`), `c64c`, `c128` (also `c128p`, `c128d`), `c128dcr`, `c1571` and `c1581` zips, from the
  archive.org item the PET's came from. Each is extracted, and each folder has a `mame` ROM path. MAME 0.289 verifies
  every set as good. The zips also hold third-party replacement ROMs (JiffyDOS and others) as MAME BIOS options; they
  are not Commodore's and are not used.
- **`vic20-media`**, **`c64-media`**, **`c128-media`**: MAME 0.202's software lists `vic1001_cart` (287 cartridges),
  `vic1001_cass`, `vic1001_flop`, `c64_cart`, `c64_cass`, `c64_flop` (including the 1541 demo disk), `c128_cart`,
  `c128_flop` (including CP/M 3.0) and `c128_rom`, verified against MAME 0.289's hash files. Only one image
  (`sargon2`'s first chip) has another checksum.
- **The references** (about 470 MB, from zimmers.net, archive.org and the authors' sites), each with a text version
  (archive.org's OCR or pdftotext) unless noted:
  - **`docs\vic20`**: the Programmer's Reference Guide, two user's guides, *Mapping the VIC*, the technical manual
    (990440) with schematics, and the 251027 and 324001 schematics (scans).
  - **`docs\c64`**: the Programmer's Reference Guide, the User's Guide, *Mapping the 64 and 64C*, Christian Bauer's
    VIC-II article, the PLA dissection, the 314001-02 and -03 service manuals, the 64doc 6510 notes, and the
    schematics of the 326106, 250425, 250466 and 250469 boards.
  - **`docs\c128`**: the Programmer's Reference Guide (the source for the 8502, VDC and MMU), the System Guide,
    *Mapping the 128*, the CP/M User's Guide, the 314001-08 service manual (scan only), the 1987 Developer's Package,
    the 8721 PLA's equations (a Verilog file with no license, not copied to the plans repository and not read), and
    the 128's and 128DCR's schematics.
  - **`docs\cbm-drives`**: the 1540, 1541 and 1571 user's guides and service manuals, the 1541 technical manual, the
    1541 and 1571 schematics, *Inside Commodore DOS*, the serial bus description, the 1530 manual, and the D64, G64,
    TAP and VICE file-format descriptions.
  - **`docs\cbm-chips`**: the 6500/6510, 6522, 6526, 6560/6561, 6567, 6581 and 6582 (the HMOS SID, nearest to the
    8580) data sheets.
  - Not found as separate data sheets: the 8502, 8563, 8722, 8580, 8521 and 8564/8566. The 128's reference guide and
    service manual describe them. No PAL VIC-20 board schematic was found.

Still to fetch, each shown before it is fetched:

- Commodore's listings from mist64/cbmsrc, for names only, into the scratchpad as the PET's were: `BASIC_VIC`,
  `KERNAL_VIC_04`, `DOS_1540` and `DOS_1541_05` for the VIC-20; `BASIC_C64` and `KERNAL_C64_01`-`03` for the 64; the
  128's BASIC, kernal, editor, monitor and `DOS_1571` sets for the 128. The `_REC` folders are third-party
  reconstructions and are never used.
- Lorenz's test suite and the VICE test programs, at phase C1.

### The VIC-20

#### V1. The machine and its screen

- `Vic20Machine`, `Vic20Bus` (the RAM blocks and expansions, the VIC's 16 KB view, colour RAM, I/O), the two VIAs
  wired as the schematic shows, the NMI from RESTORE and the IRQ from VIA 2.
- `Vic6560`: both standards' timing, the screen and border, the character and multicolour modes, 8 × 16 characters,
  the registers' effects mid-frame at the cycle the chip reads them, the raster register, the light pen, and the
  paddles.
- Its sound: the three voices, noise and volume, as 48 kHz stereo.
- The keyboard matrix with a host key map, RESTORE, and joystick 1.
- The ROMs from dumps (`romDirectory` or `RETROCORE_VIC20_ROMS`) until V4 adds the sources.
- **Done when** NTSC and PAL reach `READY.` with 3,583 bytes free unexpanded and the right count for each expansion,
  a typed program runs, colours and both character sets show, and traces match MAME's `vic20` and `vic20p` from
  power-on.

**Built 2026-11-25.** Phase V2 made one change to it: the VIC fetches only the board's RAM,
not the expansion port's 3K at `$0400`, which the Programmer's Reference Guide says it cannot access.

- **`Vic6560`** (in `Retrocore.Machines.Chips`, with `IVicMemory` and `VicVideoStandard`):
  - 65 cycles × 261 lines (NTSC) or 71 × 312 (PAL), at 14.318 MHz / 14 or 4.434 MHz / 4.
  - It draws four dots a cycle and fetches a character's code and colour, then its row of dots, two fetches in two
    cycles. It takes the window's columns at each line's second cycle and its rows at the frame's first line, as
    MAME does, and the other registers at the cycle it uses them, so mid-line changes to colours and addresses show.
  - The text window comes from registers 0-3. Characters are 8 × 8 or 8 × 16, hires or multicolour (00 background,
    01 border, 10 character, 11 auxiliary), and register 15's bit 3 reverses them. The raster line reads from
    registers 3 and 4, and the paddles from 8 and 9 (`$FF` with none connected).
  - The visible frame is 200 × 248 from line 12 (NTSC) or 224 × 296 from line 14 (PAL). The widths are MAME's, and
    PAL's starts on the line where MAME's does, while NTSC's starts a cycle later, so its picture sits 4 dots left of
    MAME's and the kernal's window is centred. The heights are taller than MAME's, which shows from line 28: 233
    lines on NTSC and 284 on PAL.
  - Sound: bass, alto and soprano count a clock prescaled by 128, 64 or 32 cycles and reload from
    (register + 1) & 127, toggling at each reload, which gives Mäkelä's measured periods and MAME's. Noise is MAME's:
    a 16-bit shift register stepped every 2 cycles' count, and an 8-bit ring on its rises. The voices are mixed in
    proportion to the volume (MAME uses a DAC table) as 48 kHz stereo.
  - The palettes are MAME's, the 6560's and the 6561's. Interlace is a register bit but is not drawn, and the light
    pen registers read 0, as no pen is connected.
  - Where it differs from MAME, the class remarks say so: a row's screen address, the 6560's raster registers, which
    MAME counts 37 cycles ahead, and what an unanswered read sees.
- **`Retrocore.Machines.Commodore.Vic20`** (in `Vic20/`):
  - `Vic20Machine` (id `vic20`), `Vic20Bus`, `Vic20Keyboard`, `Vic20Key`, `Vic20Roms`, `Vic20Expansion` and
    `Vic20MemoryArea`; the keyboard and its keys became `CommodoreKeyboard` and `CommodoreKey` in C1b.
    `CommodoreJoystick` is shared for the 64.
  - The bus: RAM, the expansion blocks (3K, blocks 1, 2, 3 and 5, in any mix), the VIC's 16K view (its A13 is A15
    inverted), the colour RAM's nybbles, and the VIC at `$9000-$90FF`. A4 and A5 select the VIAs in
    `$9100-$93FF`.
  - A read that nothing answers sees the VIC's last fetch, as Mäkelä measured; so do a colour RAM read's top four
    bits. MAME's decode differs slightly: it puts VIA 1 on any address with A4 set in `$9000-$93FF`, and the VIC at
    `$9000-$900F` only.
  - VIA 1's interrupt is the NMI and VIA 2's the IRQ. RESTORE is on VIA 1's CA1. The joystick is on VIA 1's PA2-PA5
    and VIA 2's PB7. The serial bus's lines are wired already (ATN from VIA 1's PA7, CLK and DATA from VIA 2's CA2
    and CB2, read back on VIA 1's PA0 and PA1), with nothing on the bus yet.
  - The keyboard matrix comes from the kernal's key table at `$EC5E`: column (VIA 2's port B) × 8 + row (port A).
    Typing holds each key three jiffies, with SHIFT or CTRL where PETSCII needs them: the colours, RVS, f1-f8, CLR,
    INST and the cursor keys.
- **Tests:**
  - `Vic20MachineTests`: both standards boot to `**** CBM BASIC V2 ****` with 3,583 bytes free, and 6,655, 11,775,
    19,967 and 28,159 with 3K, 8K, 16K and 24K. All the RAM gives 28,159, as the kernal skips the 3K once block 1
    has RAM.
  - They also check that the screen and colour RAM move with block 1, a typed program prints every symbol, the
    scanned frame shows the kernal's colours, `POKE 36869,242` picks the lower-case set, STOP-RESTORE breaks into a
    running program through the NMI, the joystick reads, and a voice makes a tone.
  - `Vic6560Tests`, on blank ROMs: the light pen reads 0, the VIC sees colour RAM, and the window takes its rows at
    the frame and its columns at the line.
  - `Vic20OracleTests` traces MAME's `vic20` and `vic20p`, unexpanded and with `-exp 3k`, `8k` and `16k`, for three
    emulated seconds: 150,000-476,000 instructions each. They match ours from power-on to the wait for a key.
    - The jiffy interrupt is VIA 2's timer on both, so no beam waits need to be left out.
    - The kernal's RAM test reads unconnected addresses, which see the VIC's bus: here its last fetch or its read of
      `$001C`, and in MAME the last byte on it, including the processor's accesses to RAM, the character ROM and the
      VIC's registers. So A, X and the compare's flags are left out of the test's rows (`$FDAF-$FDEA`, `$FE91-$FEA8`,
      the same in both kernals). The instructions still match.
  - `tools/PetOracle.lua` takes the CPU's tag in `RETRO_CPU` (the PET's `f3` by default, the VIC-20's `ue10`).
- **PGO:** no refresh. The profile trains Apple II workloads only. No Apple II, 6502 core or Desktop path changed;
  the new chip and machine run only on the VIC-20.
- **Speed:** a typed-program test runs about 8 emulated seconds in under half a second, with other tests in parallel,
  so well over ten times real time. That is a rough figure, not a benchmark.
- **Left for later phases:** the serial bus's devices (V3), the ROM sources (V4), the drives' DOS sources (V5), and
  the debugger, extension and Desktop (V6).

#### V2. Tape, cartridges and programs

- `CommodoreDatasette` (from `PetDatasette`) on the VIC's cassette port: TAP at the VIC's clocks, WAV, and `.prg`
  wrapped as a tape. Saves go back through the media pipeline.
- Cartridges: MAME's `.20`, `.40`, `.60`, `.70`, `.a0` and `.b0` chips by address, raw `.prg` images whose first two
  bytes say where, and VICE's `.crt`. Autostart from `A0CBM`.
- `.prg` programs loaded straight into memory, as the PET's debugger does.
- **Done when** LOAD, SAVE and VERIFY work against images MAME reads, both of MAME's tapes load, and a sample of
  cartridges from `vic1001_cart` (games, the Super Expander, the Programmer's Aid) starts on the right RAM size.

**Built 2026-11-25** after "Start phase V2". The Datasette's rename and the TAP changes landed first, with the
plan (#239).

- **`CommodoreDatasette`** is the PET's `PetDatasette`, renamed and given the machine's clock:
  - The tape's pulses are still microseconds. The Datasette works out each pulse's length in the machine's cycles as
    the head reaches it, and a recorded pulse's in microseconds, so the PET's timing is unchanged.
  - On the VIC-20 it is the machine's one device (`cassette`). VIA 1's PA6 senses the keys, its CA2 runs the motor
    (low runs it, as MAME's C2N has it), VIA 2's CA1 reads the tape and its PB3 writes it.
  - It keeps the TAP header it saves with: machine 1 (the VIC-20) and the standard's video byte.
- **`TapFormat` and `CommodoreTapeCodec`:**
  - TAP images are written for the machine that records them. A pulse is a byte of 8-cycle units where that reads
    back as the same pulse, and otherwise a zero and its length in cycles. The PET's and the VIC-20's cycles are no
    longer than a microsecond, so their images hold every pulse recorded to the microsecond exactly.
  - The codec carries the header's machine and video bytes. It keeps those it read from an image, and the debug
    host's Save picks them from the Datasette and keeps them in the recovery journal. Its losses now come from
    reading the image back, so a rounded pulse is listed as well as an over-long pause.
- **`Vic20Cartridge`:**
  - It holds chips at addresses in blocks 1, 2, 3 and 5, and any RAM it brings, such as the Super Expander's 3K.
  - A chip that fills an aligned part of its block is seen again through the rest, as VICE's `.crt` description says
    hardware does: a 4K chip at `$A000` is at `$B000` too, and the Programmer's Aid at `$7000` is at `$6000`.
  - It reads MAME's chips by extension (`.20`, `.40`, `.60`, `.70`, `.a0`, `.b0`), `.prg` images by their first two
    bytes, VICE's generic `.crt` (type 0, with ROM and RAM packets), and a file with no known name at `$A000`, as the
    Super Expander's `325323-01` is. Other `.crt` types are refused, as are chips that overlap or fall outside the
    blocks.
  - `Autostarts` says whether `A0CBM` is at `$A004`. The kernal does the rest.
  - The machine takes it in its constructor; its ROM takes the blocks it fills from any RAM there, and memory areas
    show it as `Cartridge`.
- **`Vic20Machine.LoadProgram`** loads a `.prg` straight into RAM, as LOAD does. A program at a BASIC start (`$0401`,
  `$1001` or `$1201`) goes to this machine's `TXTTAB`, its lines are linked again, and `VARTAB`, `ARYTAB` and
  `STREND` are set past it. Anything else goes where its address says.
- **Tests:**
  - `Vic20TapeTests`:
    - A program saved on NTSC and on PAL loads, runs and verifies, and loads on the other standard.
    - A `CommodoreTapeBuilder` tape, at the PET's pulse lengths, loads.
    - A `.prg` from an unexpanded machine loads into memory at `$1201` with 8K, relinked, and runs.
    - MAME's two tapes load: 3D Maze (TAP) and Speakeasy's PHONEME EDITOR (a WAV marked a bad dump).
    - TAP images carry the VIC-20's header and hold every pulse.
    - MAME's `vic20` loads a program ours saved, as TAP and as WAV, to the same bytes.
    - `tools/PetTapeLoad.lua` takes the CPU's tag in `RETRO_CPU`, as `PetOracle.lua` does.
  - `Vic20CartridgeTests`:
    - The cartridge formats, mirroring, `.crt` packets and refusals, including lengths too big for the file.
    - Avenger, Lode Runner, the Programmer's Aid, Adventureland and Story Machine, read by their files' names, fill
      the addresses MAME's hash file gives.
    - Avenger, Gorf and Lode Runner (PAL) start themselves on the unexpanded machine and run from their ROM.
    - The Super Expander adds its 3K and reaches `READY.`, and `SYS 28681` starts the Programmer's Aid without an
      error.
  - `Vic20OracleTests.CartridgeBootMatchesMame` traces MAME with the list's Avenger, Gorf, Donkey Kong (blocks 1 and
    5), Lode Runner (PAL, blocks 3 and 5), the Super Expander and the Programmer's Aid for three seconds; they match.
    - Lode Runner clears VIA 1's DDR and reads PA7 as an input, a pin nothing drives: high here, as an open TTL input
      is, and low in MAME. So after a load from `$9111` or `$911F` the comparison leaves out bit 7 and the N flag.
- **Not done here:**
  - Insert, Save and the Datasette's keys from the debugger and the Desktop come with the VIC-20's debug target in V6.
    The Datasette is an `IMediumSlot` and the codec is ready, but no client drives it yet.
  - The cartridge is chosen when the machine is built; changing it means building a new machine, as switching the
    VIC-20 off does. Banked cartridges (the Mega-Cart, the Final Expansion) are not modelled.
- **PGO:** no refresh. The Datasette's PET path changed only in working out each pulse's length once per pulse, and
  the profile trains Apple II workloads only.

#### V3. The serial bus and the 1540/1541

- `SerialBus`: ATN, CLK, DATA and SRQ as open-collector lines that any number of devices pull, with the VIC's VIAs on
  it as MAME wires them.
- `Cbm1541`: the 6502, the two VIAs (the bus and the head's stepper, motor, LED and write protect), the gate array's
  GCR read and write with its four speed zones and byte-ready on SO, and a half-track stepper on a `CommodoreDisk`.
  The 1540 works as the same board, with its own ROM (325303-01), for the VIC's faster serial timing.
- `.d64` and `.g64` saved back when written, by the existing formats.
- The drive as a device, numbers 8-11, with Add Card in the Machine view.
- **Done when** `LOAD"$",8` lists a disk, LOAD, SAVE and the DOS commands (`N`, `S`, `R`, `V`, `I`) work, the
  `vic1001_flop` disks load, and drive traces match MAME's `c1541` and `c1540` through a directory load.

**Built 2026-11-25** after "Start phase V3".

- **`Retrocore.Machines.Commodore.Serial`** (in `Serial/`):
  - `SerialBus`, `SerialPort` and `SerialLines`: ATN, CLK, DATA and SRQ, open collector, low while any device pulls
    them.
  - The VIC-20 pulls ATN from VIA 1's PA7, and CLK and DATA from VIA 2's CA2 and CB2. It reads CLK and DATA on VIA
    1's PA0 and PA1, and SRQ on VIA 2's CB1. After each drive cycle only those serial inputs are updated.
- **`Cbm1541`** (with `Cbm1541Bus`, `Cbm1541GateArray` and `Cbm1541Roms`):
  - A 6502 at 1 MHz, 2K of RAM, VIA 1 (the bus) at `$1800`, VIA 2 (the disk) at `$1C00` and 16K of DOS at `$C000`,
    all mirrored as MAME maps them. The 1540 works as the same board, with 325303-01. 901229's revisions 1 to 6 load, with 6
    as the default, as in MAME.
  - The XOR of ATN and ATNA pulls DATA, so every drive answers ATN in hardware.
  - **The gate array** follows the 64H156:
    - The 16 MHz clock recovery is the 4040's, with no GCR PROM: the DOS does the GCR coding itself.
    - Ten ones are SYNC. Every eighth bit after it pulls BYTE READY low for half a bit, when SOE lets it, until the
      quarters counter's bit 1 rises.
    - BYTE READY's fall sets V through SO and latches port A through CA1. The latched byte is the one held when
      BYTE READY fell, even within a microsecond.
    - Writing, the eighth bit loads the write register from port A, and its top bit goes to the head as the counter's
      bit 1 falls.
  - **VIA 1's undriven pins** float high before the DOS sets their direction, as the TTL inverters they drive hold
    them. So a 1540 holds CLK and DATA low at power-on, which is why 901229-05 added its `$FF10` patch.
  - **VIA 2's undriven pins** read low, as in MAME. The DOS reads port B and writes it back when it sets the port's
    direction, so pins read high would start the motor and push the stepper against its stop.
  - **The write-protect sensor:** an empty drive reads not protected, since light passes. A disk going in or out
    blocks the light for 0.1 second, which tells the DOS the disk changed, so it reads the new BAM.
  - The mechanism is the 4040's `CommodoreFloppyDrive`, as a single drive (`disk8` to `disk11`). It saves as G64 or
    D64.
- **`Vic20Machine.AddDisk` and `RemoveDisk`** plug drives 8-11 into the bus. The drives run at 1 MHz against the
  VIC-20's 14.318 MHz / 14 or 4.434 MHz / 4, counted without drift
  against the machine's own clock constants. The machine's reset resets them too, as the bus's RESET
  line does. `Devices` lists the Datasette, then each drive.
- **Tests:**
  - `Vic20DiskTests`:
    - `LOAD"$",8` lists the Data 20 disk on both drives.
    - On a blank disk on both drives: `N` formats, then SAVE, LOAD and VERIFY work. `R`, `S`, `V` and `I` answer on
      the command channel, and the disk saves as a D64 that names the file.
    - MAME's VIC File, VIC Writer and Simplicalc (G64s) and Speakeasy (a D64) load.
    - Drives 8 and 9 list their own disks. A disk swapped in drive 8 lists its own BAM's count.
    - A protected disk refuses a scratch with 26 WRITE PROTECT ON, and a format with 21 READ ERROR, as MAME's 1541
      does too.
    - The gate array reads every byte after each sync on track 18 as the image holds it.
  - `Vic20DiskOracleTests` traces the drive's 6502 in MAME (`tools/Pet4040Oracle.lua` now takes `RETRO_CPU` and
    makes it the debugger's visible CPU, so `tracelog` writes to its trace).
    - Power-on matches on both the 1541 and the 1540. The 1541's directory load matches through 9 seconds: the main
      program as far as the shorter trace goes, and all 508 of MAME's controller passes (46,889 rows), with 27 of
      ours skipped where a job came sooner.
    - The comparison differs from the 4040's, since DOS 2.6's interrupts return:
      - Each trace splits into the main program, without the handlers, and the controller's passes (`$F2B0` to
        `$FE7F`).
      - Loops of up to 64 rows collapse.
      - Passes may skip up to 100 on either side to agree again, as MAME types at its own pace and its jobs come at
        other passes.
      - Registers count until the first interrupt or the first read of a port's pins, and V never counts before the
        first interrupt.
    - **The 1540 directory load is not compared:** MAME's own 1540 on its `vic20` receives the LISTEN as `$2A` and
      ends in `?DEVICE NOT PRESENT`. Ours lists the directory.
- **Found and fixed while building:**
  - BYTE READY was re-checked only at the quarters counter's steps, so a pulse could start and end within one
    microsecond and be latched a bit late. That was data checksum errors.
  - The drive read port B before its inputs were set, which stepped the head half a track at power-on.
  - A VIA write replayed the last microsecond's BYTE READY edges.
  - BYTE READY's rise was lost when the motor stopped, or SOE fell, while it was low, so CA1 and SO missed the next
    byte's fall (found in review; `Cbm1541GateArrayTests`).
- **Not done here:**
  - Add Card and the drives in the Machine view come with the debug target in V6; the drives are `IMediumSlot`s
    already.
  - MAME's random flux on unformatted tracks (weak bits) wasn't modelled: a run of zeros past the counter's wrap read
    as ones there. It is now; see "After C2: read noise", in C2 below.
  - SRQ is wired, but no device drives it until the 128's fast bus.
- **Speed:** about 35× real time with no drive and 14.5× with a 1541, measured over 20 emulated seconds. Most of the
  cost is the drive's 6502, VIAs and gate array.
- **PGO:** no refresh. The new code runs only on the VIC-20, and the shared mechanism's code path is unchanged.

#### V4. ROM sources

- `Vic20/Basic.asm`: BASIC 2 for the VIC, a root over the shared Commodore modules, byte-identical to 901486-01.
- `Vic20/Kernal.asm`: the kernal, with the screen editor, the serial bus, the tape and RS-232, byte-identical to
  901486-06, with a `PAL` switch for -07.
- `Vic20/CharacterGenerator.asm`: 901460-03.
- A conversion log for each in `docs/conversions`, tests pinning each build by digest, and the machine booting from
  the SDK's builds without dumps.
- **Done when** every build is byte-identical, `SdkDocumentationIsClean` passes, and both standards boot from the
  SDK's builds.

**Built 2026-11-26** (started 2026-11-25 after "Start phase V4"); see [the conversion log](../conversions/Vic20.md).

- The character ROM is built: `Vic20/CharacterGenerator.asm` over the PET's source with a `VIC20` switch (£ at
  `$1C`, each set followed by its reversed copy), byte-identical to 901460-03 (`Vic20RomSourceTests`). The PET's two
  chips still assemble byte-identically.
- Decided: the kernal is in the maintained style from the start, one standalone source for now (sharing with the 64
  is decided at C3), and its rename table is reviewed whole, in parts, before conversion (K1-K3).
- Part 1 of the kernal's rename table, the variables, RAM vectors, VIAs and constants (199 rows), is accepted (K5).
  Part 2, the screen editor and keyboard (193 rows), is accepted (K6), and part 3, the serial bus (49 rows) (K7).
  Part 4, the tape (119 rows, with corrections to part 1's tape variables), is accepted (K8). Part 5, RS-232 and
  the NMI (72 rows), is accepted (K9). The owner left the rest to the drafter's judgement: part 6, the channels,
  files, messages, errors and clock (175 rows), and part 7, start-up, the IRQ, the jump table and the VIC's
  registers (94 rows), are settled as recommended (K10, K11), so
  [the table](../conversions/Vic20KernalRenames.md) is complete.
- The kernal is converted (`Vic20/Kernal.asm`): byte-identical to 901486-06 and, with `PAL = 1`, to -07, with
  every routine's contract written (the log's step 4).
- BASIC is built (`Vic20/Basic.asm`), byte-identical to 901486-01 and its part of each kernal chip, over the
  shared modules with new switches (the log's step 5), and the machine boots from the SDK's builds on both standards
  with no dumps (`Vic20SdkModules`, `Vic20RomSourceTests`).

#### V5. The drives' DOS sources

- `Serial/Dos1541.asm`: the 1541's DOS (325302-01 and 901229-xx, 16 KB), one source with a switch for each of the
  901229 revisions (-01 to -06), and the 1540's 325303-01 as another switch. 901229-04 has no dump, so it has no
  switch; the rename table and the inventory are in [Dos1541.md](../conversions/Dos1541.md).
- Reviewed in parts, as the Atari BASIC source was: the job loop and GCR code, the command parser, the file and
  directory code, and the serial bus.
- **Done when** every revision is byte-identical, the docs lint is clean, and the drive runs from the SDK's builds.

#### V6. The debugger and clients

- `Vic20DebugTarget` (machine `vic20`): BASIC, the kernal and user programs at source level; breakpoints, the call
  stack, memory, the screen, and the VIC's and VIAs' registers; launch options for the model, expansion, video,
  tape, cartridge and disks.
- BASIC debugging on the VIC as on the PET: the BASIC thread, line breakpoints, statement stepping and variables,
  from the running BASIC's symbols. The `cbmbasic` rename.
- The extension's `vic20` entries, launch schema and Start Machine (a `.prg`, a `.bas`, a tape, a cartridge, a disk,
  or a source); the key bar (RUN/STOP, RESTORE, CLR/HOME, the Commodore key, F1-F8); the display at the VIC's aspect.
- The Desktop's catalog entry, icon and key map.
- `docs/Vic20.md`, the README, the extension README, and a `tools/Test-Vic20Dap.mjs` and BASIC DAP script in CI.
- **Done when** a kernal breakpoint and a BASIC line breakpoint both stop, Start Machine runs a `.bas` file on each
  expansion, and the DAP scripts pass.

**Built 2026-11-27** after "Start phase V6". The `cbmbasic` rename followed on 2026-11-28: the dialect, its pragma
and file extension (`.cbmbasic.bas`), and the extension's `retrocore-cbmbasic` language and grammar, with `petbasic`
and `.petbasic.bas` still accepted everywhere and the `retrocore-petbasic` language id by the language server only.

- `Vic20DebugTarget` (machine `vic20`): `video`, `ramExpansion`, `cartridge`, `sound`, `cassette` and the drives'
  `diskUnits`, `diskModel`, `disks` and `driveRomDirectory`; BASIC and the kernal at source level from the SDK's
  builds, BASIC's source covering its end in the kernal's chip; the call stack, memory, the colour screen and its
  text, sound, the Datasette's keys, and 1541s and 1540s added and removed as devices 8-11. RESTORE, RUN/STOP with
  RESTORE, and SHIFT with the Commodore key are the key codes 256-258, held for a tenth of a second.
- BASIC on the BASIC thread: the dialect's VIC-20 variant, the PET's BASIC 2 with its page zero three bytes higher,
  and errors read through the numbered table. A `.prg` BASIC program moves to where the expansion puts BASIC.
- `Vic20SdkModules` assembles from the repository's layout as well as the SDK's copy beside the debug host.
- The extension's `vic20` entry, launch schema, Start Machine (a source, a `.prg`, a `.bas`, a cartridge, a disk or a
  tape), the key bar, the display's 4:3 aspect, and the 1541 and 1540 in Add Card; the projects' catalog entry.
- The Desktop's catalog entry, icon, key map and key bar.
- [`docs/Vic20.md`](../Vic20.md), the README and the extension's README; `tools/Test-Vic20Dap.mjs` and
  `tools/Test-Vic20BasicDap.mjs` in CI, and `Vic20DebugTargetTests`.

### The Commodore 64

#### C1. The machine, its screen and sound

- `C64Machine`, `C64Bus`: the 6510's port, with its unconnected bits' fading as the chip has it, the PLA's banking
  checked against MAME's fuse map for all 32 combinations, colour RAM, the I/O pages (`$DE00` and `$DF00` for
  cartridges).
- `Cia6526`: the timers, TOD clock, shift register, FLAG and interrupts, including the old and new CIA's timer IRQ
  difference.
- `VicII`: cycle-exact for 6567R8, 6567R56A and 6569. The 64 or 65 cycles of each line, bad lines and BA, sprite
  fetches, the sprites and their collisions, all the display modes, the borders (and opening them), raster
  interrupts, the light pen.
- `Sid`: the voices, envelopes, ring modulation, sync, the filter, the volume register's digi trick, and the
  paddles.
- The keyboard, both joysticks, the paddles, RESTORE.
- **Done when** NTSC and PAL reach `READY.` with 38,911 bytes free, traces match MAME's `c64` and `c64p` from
  power-on, Lorenz's CPU suite passes, and the chosen VICE VIC-II and CIA test programs pass.

Built in steps, each a pull request reviewed before the next (started 2026-11-28 after "Start the next item in the
Commodore plan"):

1. **C1a. The CIA.** `Cia6526` in `Retrocore.Machines.Chips`: the ports, both timers with their start, stop and load
   delays and every timer B input, PB6 and PB7, the time-of-day clock and alarm, the shift register, FLAG, and the
   interrupt control register, with the 6526's and 8521's IRQ timing as `Cia6526Revision`.
2. **C1b. The machine to `READY.`** `C64Machine`, `C64Bus` and `C64Roms`: the 6510's port, the PLA's banking against
   MAME's fuse map, colour RAM, the I/O pages, the keyboard and RESTORE, and the VIC-II's line timing, bad lines and
   BA, text and bitmap modes and raster interrupts. Fetches MAME 0.264's `c64` and `c64p` sets into the container
   as the VIC-20's were. Done when both standards reach `READY.` with 38,911 bytes free and traces match MAME's.
3. **C1c. The VIC-II's sprites and borders.** Sprite fetches and their BA, the sprites, priorities and collisions,
   the borders and opening them, the light pen, and drawing each cycle's eight dots as they are made.
4. **C1d. The SID**, and the paddles on it.
5. **C1e. The tests.** The joysticks, then Lorenz's suite and the chosen VICE VIC-II and CIA programs, each shown
   before it is fetched, and the fixes they find, including the CIA's delays.

**C1a built 2026-11-28.** `Cia6526` and `Cia6526Tests`. The timer delays, the revisions' differences (the 6526's
later IRQ and its lost timer B flag; since C1e, timer B underflowing in a read's cycle still interrupts, and only the
next read misses its flag) and the alarm comparing as it is written came from the data sheet, provisional
until C1e's test programs checked them; they fixed the timers (see C1e). The PC handshake pin is not modelled: the 64 has it only on the
user port, where a parallel cable for a drive would need it (Later).

**C1b built 2026-11-28** after "Start C1b". `C64Machine`, `C64Bus`, `C64Roms`, `C64Pla` and `VicII` in
`Retrocore.Machines.Commodore`'s `C64` folder, with MAME 0.264's `c64` set fetched into the container as the VIC-20's
was. The VIC-20's keyboard became `CommodoreKeyboard` and `CommodoreKey`, which both machines share, the 64 wiring
the keys to its own places (checked against the kernal's table at `$EB81`).

- The 6510's port with its pull-ups, the cassette's sense and the fading of bits 6 and 7 (and of bit 3, from C1e); the
  PLA's 32 configurations, which match MAME's fuse map of the 906114-01 for every page, read and write, and for the
  VIC-II's reads (`C64PlaTests`; the map shows its I10 is AEC inverted); colour RAM, the I/O pages, the CIAs on IRQ and
  NMI with the TOD at the mains, the keyboard on CIA 1's two ports, RESTORE's pulse, and the serial bus's lines on CIA 2.
- The VIC-II for the 6567R8, 6567R56A and 6569: the lines and cycles, VC, VCBASE, RC and VMLI (stepping only in display
  state, so a late bad line shifts its row), the display and idle states, bad lines with BA (cycles 12-54) holding the
  processor's reads through RDY and AEC, three cycles after BA, keeping them off the bus (the c-accesses before it read
  `$FF` in light grey, until C1e coloured them from the processor's byte), raster interrupts, the vertical border
  flip-flop and CSEL and RSEL, and the five valid modes. The chip runs each cycle before the processor's half of it, so
  an open-bus read sees that cycle's fetch. NTSC frames show line 41 on, past the vertical blank. Sprites, their
  fetches, the light pen, the side-border tricks, and drawing each cycle's dots rather than each line at its end (so a
  split lands where it is written) are C1c.
- The PLA's tests take VA14, VA13, VA12, BA and, for the VIC-II, the port's lines and R/W at every level; the map
  shows a read with BA low selects no I/O, which the held processor makes again once BA is high.
- Every model reaches `READY.` with 38,911 bytes free on the 901227-03 kernal, and the 6567R8 on -01 and -02 too, the
  kernal finds PAL on the 6569, and a typed line runs. `C64OracleTests` matches MAME's `c64` and `c64p` instruction by
  instruction, with the registers, for three seconds from power-on. MAME's VIC-II takes no cycles on bad lines (its beam
  moves as many cycles as the processor runs, all through the trace), so the kernal's wait for line 0 is left out;
  the bad lines' timing waits for the VICE programs (C1e). (Since C1e, the START bit of IOINIT's CRA read is left out
  of MAME's trace too; see below.)
- The traces found a CIA difference: MAME's 6526 starts a stopped one-shot timer when its high byte is written,
  which shows in the CRA the kernal reads back. The CIA does so too, provisionally: the data sheet says only that the
  write loads the counter, and the 8520 is documented to start, so C1e's CIA programs settle it. (Settled by C1e:
  it does not start. VICE's irqdelay-cia1-4-old and irqdelay-cia1-oneshot-4-old, whose expected values come from a
  6526, see no underflow from it, and Lorenz's CIA1PB6 passes either way. The comparison leaves that bit out of
  MAME's first CRA read at $FF73.)
- The 64 runs about 23 times real time with an NTSC VIC-II and 25 with the PAL one, with the screen on, measured by
  timing ten emulated seconds after boot on a four-core machine.

**C1c built 2026-12-01** after "Start C1c". `VicII` and `VicIISprite`, with `VicIISpriteTests`.

- Each cycle draws its eight dots at the chip's X coordinates, with the registers as they are in that cycle, so a
  register written mid-line splits it there. The main and vertical border flip-flops are compared at each dot as
  Bauer gives them, so CSEL or RSEL written at the right time opens the side or the top and bottom borders.
- The sprites: p-accesses from the matrix's last eight bytes, s-accesses with BA three cycles before and the bus in
  their second halves, DMA from cycle 55-56 of the line their Y matches, MC and MCBASE with Y expansion, X expansion,
  multicolour, the sprites' order and their priority against foreground dots, and sprite-sprite and sprite-data
  collisions with their interrupts, cleared by a read. A sprite shows on the 21 lines after its Y: its display stops
  in cycle 58 of a line without DMA, not in cycle 16 as Bauer has it, which would cut the 21st line.
- The light pen latches X / 2 and the line once a frame and interrupts; on the 64 its pin is CIA 1's PB4.
- The 6567s' p-access cycles were taken from the 6569's, wrapping at each line's end, provisionally until C1e's VICE
  programs. (Settled by C1e: the 6567s fetch a cycle later than the 6569.) The unscanned frame, drawn from memory,
  has no sprites.
- Before C1e's sprite sequencer, the 64 ran about 16-18 times real time at `READY.` with an NTSC or PAL VIC-II, from
  23-25 before drawing each cycle. With all eight sprites on, expanded both ways and multicolour (the three lines
  below, typed at `READY.`), it ran 11-12 times real time, where MAME 0.264's `c64` and `c64p` run about 8 times, with
  sprites or without, as `-bench 60` measures them on a four-core machine. Each cycle looked only at the sprites whose
  dots reach its eight, which took the sprites' cost from 35-45% to 25-30%; MAME draws each line whole, so its sprites
  cost it little. `FORI=832TO894:POKEI,255:NEXT`,
  `FORI=0TO7:POKE2040+I,13:POKE53248+I*2,24+I*28:POKE53249+I*2,80+I*12:NEXT`,
  `POKE53269,255:POKE53277,255:POKE53271,255:POKE53276,255`.

**C1d built 2026-12-01** after "Start C1d". `Sid`, `SidVoice`, `SidModel` and `SidEnvelopeState` in
`Retrocore.Machines.Chips`, with `SidTests`; the 64's bus routes the paddles and offers the sound as its audio.

- The voices: the 24-bit accumulator with TEST, SYNC and RING; the triangle, sawtooth, pulse and the 23-bit noise
  register (bit 22 exclusive-or bit 17, stepped the cycle after bit 19 rises, read at bits 20, 18, 14, 11, 9, 5, 2 and 0);
  combined waveforms as the AND of their parts, clearing the noise register's bits the AND leaves low.
- The envelopes: the 15-bit rate counter and its periods, attack straight, decay and release through the
  exponential divider (1, 2, 4, 8, 16, 30 at 255, 93, 54, 26, 14, 6), the freeze at 0, and the ADSR delay bug.
- OSC3, ENV3, the paddles read every 512 cycles, and the write-only registers reading the last byte written until it
  fades; the 64's 4066 switch gives the SID the paddles of the port CIA 1's PA6 and PA7 choose.
- The sound: each voice's waveform times its envelope, a state-variable filter from 30 Hz to 12 kHz with Q from 0.707
  to 2.1, voice 3 off, and the volume, with the 6581's DC offset so the volume alone plays samples.
- Provisional until checked against the chip (C1e): combined waveforms, the filter's curves (the same mapping for
  both models), the DAC, the offset's size, how fast the data lines fade (the 8580's $A2000 cycles especially), what
  a voice outputs with no waveform selected (held here), and the paddles' polarity through the 4066. Voice 3's
  oscillator, waveforms, noise and envelope were since checked against perfect6581, below; none of these were.
- Not modelled: the EXT IN pin, and the filter while no sink listens (it idles, since nothing hears it).
- Sources: the register and envelope facts follow the 6581 data sheet, public descriptions of the chip and the
  perfect6581 reference (MIT); no reSID (GPL) code was used.
- The 64 runs about 14-16 times real time silent at `READY.` and 10-11 with a voice playing through the filter.

**C1d checked against perfect6581 2026-12-01**, after it was approved as an oracle. perfect6581 (MIT) simulates the
digital parts of the 6581's netlist, and of its voices only voice 3. `SidTraceTests` replays ten traces of it
(`tests/Retrocore.Tests/SidTraces`, with the generator and how to rerun it), and voice 3 now matches it read for read:
the sawtooth, triangle and pulse, ring with a source whose bit 23 is clear, the noise from reset through TEST, attack
at every rate, decay to sustain, release at three rates through every divider step, the ADSR delay bug, and gates
against every phase of the rate counter, alone and as hard restarts. What it
changed:

- A write reaches its register after the cycle's clock; the pulse is high above the width, not at it; OSC3 reads the
  sawtooth's bit 23 a cycle early; RING takes hold a cycle after its write, and the triangle folds the other way:
  inverted while its bit 23 exclusive-or the source's is clear.
- The noise register shifts the cycle after bit 19 rises; TEST holds it rather than filling it at once (it fills after
  `$8000` cycles held, a provisional figure for the charge's leak), and TEST's end shifts it once with bit 17 inverted
  fed in, as a reset's end does (so a reset leaves `$7FFFFE`).
- The envelope runs as the netlist's pipeline, read from its nodes: a match enables a count at the next cycle's
  end, the count happens the cycle after (a step shows 3 cycles after the match, 4 with the divider in use), and the
  attack, decay and release states come from the gate a cycle late, attack being a flip-flop, so a gate coming on
  passes a cycle in decay and one going off from attack a cycle in attack. That settles hard restarts, a gate off and
  on within a few cycles, at every phase. A release begun at 0 before the freeze wraps to 255 (before, the counter
  went negative).
- Not checkable on it, so still provisional: sync, which needs voices 1 and 2; combined waveforms, which read 0
  throughout on the netlist but not on measured 6581s, so they stay the AND; the slow fill of a TEST-held noise
  register with ones and the fade of floating waveform lines, both analog; and everything after the DAC.

**C1e started 2026-12-01** after "Start C1e". The joysticks and the test programs' harness, with the CIA's timers
fixed by what the programs measure; the rest of C1e worked through the programs still failing (done 2026-12-06, below).

- The joysticks: `C64Bus.Joystick1` pulls CIA 1's port B lines 0-4 low and `Joystick2` port A's, through the
  keyboard's matrix, so a stick reads as keys and port 1's fire button is the light pen's pin.
- The programs, shown before they were fetched and approved in four groups: Lorenz's suite, VICE's CIA programs, and
  its VIC-II programs that pass by exit code and by screenshot, all as VICE's testbench lists them for `x64sc`.
  Fetched into `vice-testprogs` under `RETROCORE_CACHE` and never committed; `C64TestProgramTests` puts each in
  memory as a load would, runs it with VICE's debug cartridge at `$D7FF` (a write of 0 a pass), and compares the
  screenshot ones' frames with VICE's reference images colour for colour. The 64 gained the CIAs' revision as a
  choice and the debug cartridge for this.
- The CIA's timers now do what Lorenz's CIA1TA, CIA1TB, CIA1TB123, CIA1TAB, CIA1PB6 and CIA1PB7 measure, every case
  of the first two (about 20,600 each, read straight from the programs' own expected values) matching: a load holds
  the counter two cycles, the second loading the latch again; the underflow is the counter at 0 when the timer
  counts next, in place of showing 0; CNT and timer A's underflows count two cycles late; a one-shot underflow
  stops on RUNMODE before or after the cycle's write. A high-byte write loads a stopped timer without starting it, as
  VICE's irqdelay-cia1-4-old and irqdelay-cia1-oneshot-4-old show.
- The processor sees the 64's IRQ and NMI a cycle after the devices drive them, so a 6526's interrupt two cycles
  after its flag and an 8521's one, which Lorenz's IMR and CIA timer programs and VICE's IRQDELAY programs measure
  for IRQ, and for NMI since the processor's NMI poll below; MAME's boot traces still match, though the comparison
  leaves out the interrupts and the START bit of MAME's first CRA read.
- The shared 6502 core gained the NMOS interrupt quirks Lorenz's IRQ, NMI, CIA2TA and CIA2TB programs measure, kept
  apart from the 64's line delay: an NMI edge is taken after the instruction whose last cycle sees it, as IRQ is,
  and one arriving later waits for the next instruction; a taken branch that stays on its page polls on its second
  cycle, so an interrupt arriving on its third waits an instruction; and an NMI edge by the cycle that pushes P takes
  BRK's or an IRQ's vector, B still set in BRK's pushed P, while one later waits for the handler's first instruction.
  With the CIA's high-byte write fix, it passes all of VICE's IRQDELAY programs, the old CIAs' IRQDELAY and
  IRQDELAY-ONESHOT (CIA 2's NMI) included, CIA-TIMER (new CIAs), TIMER_TEST1 (old) and the four CIA-AcountsB
  programs (timer B counting timer A).
- The time-of-day clock follows VICE's `CIA/tod` programs: it is stopped after a reset until tenths are written
  (powerup); each digit is a binary counter that carries only as it passes 9, or 5 for the seconds' and minutes'
  high digits (fix-sec, fix-min, fix-hour); the alarm's flag is set as the time comes to match the alarm, not while
  it stays matched (4tod, 5tod); and the 50 or 60 Hz divider is compared only as it counts, wrapping at six
  (hzsync6). Those and hzsync1 now pass.
- The VIC-II's collision registers: a read sees the collisions of its cycle's first four dots, and the read that
  clears one loses those of the last four and of the next cycle, and their interrupts, which VICE's spritevssprite
  program shows as a window 20 dots wide between two reads four cycles apart; with it, spritevssprite and both
  spritecollisions cycle programs pass.
- The VIC-II's sprite sequencer, as VICE's spritex, spritegap, spritesteal, spritesplit and spritebug programs
  measure: each sprite is a shift register that its s-access cycle loads, started by the beam reaching its X and
  running out its dots whatever X becomes, until it is empty; its fetch halts it from its p-access to its s-access
  cycle, as the chip counts cycles, still showing its dot until it stops showing in the s-access cycle, so a sprite
  whose X falls there does not start (the gap spritegap shows); and the sequencer takes the processor's writes in the
  next cycle. The 6567s fetch the sprites a cycle later than the 6569, and check their DMA a cycle later, and the
  6567R8 their display too. With these, 17 more programs pass, the PAL and NTSC spritex testsuites, spritesteal and
  phi1timing among them. The sequencer's per-dot work costs about 7% of the 64's speed with no sprites and 14% with
  all eight on, measured against the code before it on the same machine.
- The VIC-II's sprites at their edges, its light pen and the VSP cycle, from VICE's spritegap3, spritecrunch,
  spriteenable, fuxxortest, lp-trigger, split-tests lightpen and vsp-tester programs. The sequencer takes the display
  switches before the comparison of their dot, so a sprite's last line still starts at X $163. MCBASE takes MC in cycle
  16, as VICE has it, and clearing Y expansion in cycle 15 crunches the sprite, MC becoming a mix of MC and MCBASE. A
  second-half s-access without DMA, or before BA has been low three cycles, latches the chip's data bus, `$FF` unless
  the processor reads or writes a register then (without DMA the middle byte is the idle read), so a sprite started
  before its first fetch shows `$FF`, the idle byte, `$FF`, which ef2-inst2's collisions in the open border need. The
  light pen latches in the cycle after its pin falls, X being the chip's cycle's first X plus four, halved; a fall in
  the frame's last line is lost, and a pin held low latches X `$D1` in the frame's second cycle. In the cycle a late bad
  line starts in idle state, that cycle's idle g-access reads `$38FF`, not `$3FFF`, which vsp-tester reads back through
  sprite-to-background collisions on the 6569 and 6567R8; and fldscroll-20-60 and -29-60 now pass too. spritegap3's log
  matches the 6569R1 dump, which the program accepts as a 6569; the R3 dump differs only for sprite 0 at X 0,
  unexplained. Still failing, for the colour timing the border and video mode work owns: a `$D020` or `$D021` write
  shows from the last 3 dots of its own cycle on the chip, which is all that spriteenable's 15 programs now differ by,
  and spritesplit's first difference. Measured as before, 10 emulated seconds after `READY.` against the code before it,
  the speed is unchanged within the noise: 18.6 against 19.0 times real time with no sprites and 17.4 against 17.3 with
  all eight on.
- The rest of VICE's CIA programs. A timer's choice of φ2 or its other input waits two cycles, as a start or stop
  does, which Lorenz's CNTO2 measures and FLIPOS, cia6 and cia9 depend on (each switched to or from φ2 while counting,
  where the old timer took the new input at once). Reading the interrupt control register, as dd0dtest measures
  with the two reads of `INC $DD0D,X`: the read lets the IRQ pin go at once; the 6526 clears the flags at once and
  bit 7 a cycle later, and the 8521 both a cycle later, so a second read sees them; a read in the cycle an interrupt
  is due keeps the pin from falling, though the 6526 still sets bit 7 and the 8521 shows it in the read; an 8521
  read in the cycle a flag is set delays the interrupt a cycle; and on the 6526, a mask write that disables the flag's
  interrupt two cycles after a read takes back one due. A 6526's timer B underflowing in the cycle of a read still
  interrupts but hides its flag from the next read (cia-timer-oldcias), where it had been dropped. With these, all
  of VICE's CIA programs the list chooses pass.
- Of the 727 tests, 637 pass, 23 are known failures in `C64TestProgramKnownFailures.txt` (inconclusive while they
  fail), and 67 are inconclusive for other reasons: they want the 8565 or 8562, which the 64 does not model, or have
  no reference image for the chip chosen. The known failures, each with its reason in the list, are all VIC-II
  screenshot programs, all but two of them mode splits; see "C1e done" below.
- The VIC-II's vertical border and DEN, as VICE's dentest and vborder2 programs measure: the top line with DEN set
  clears the vertical border flip-flop in any of its cycles, not only at the left edge and in cycle 63, while the
  bottom line sets it at the end of a line's first cycle or at its left edge; and DEN set in the first cycle of line
  `$31`, where the chip still checks line `$30`'s DEN, enables the frame's bad lines. With these, den01-49-1,
  den10-51-1, denrsel-1, -2, -s1 and -s2, and vborder2-22 and -36 pass.
- The bad line condition turns display state on after its cycle's g-access, not before, so a bad line that comes late
  in idle state (DMA delay) leaves its first cycle's g-access idle and the row starts a column later, as VICE's
  dmadelay programs measure: test1-2a-18, test2-28-18 and test3-28-1a and their NTSC versions (test1-2e-18-ntsc,
  test2-2c-18-ntsc, test3-2c-1a-ntsc) pass, and colorfetchbug's bitmap.
- The VIC-II's colour registers (`$D020-$D02E`) reach a cycle's last three dots after the processor's write in that
  cycle, as VICE's colour latency has it, on all three chips: a colour written shows three dots before the cycle that
  sees the write. Each dot's colour is kept as the register it comes from until then. With it, colorsplit,
  fetchsplit, greydot, rmwtest and rmwtest_ntsc, screenpos and screenpos_ntsc, lp-trigger's test1 and sequencer-bug
  pass, and among the sprite programs all of spriteenable's (PAL, NTSC and NTSC-old) and eleven of spritesplit's.
- The VIC-II's graphics are drawn by a sequencer, as VICE's x64sc draws them: a shift register that takes the g-access
  of the cycle before, with XSCROLL, at the chip's cycle start and loads it at the dot XSCROLL gives, with its
  multicolour flip-flop; the mode bits it takes in steps (MCM for the colours, and ECM and BMM set, at the chip cycle's
  fifth dot, ECM and BMM clear at its seventh, MCM for the pixels at its eighth); and outside the window and under the
  vertical border 0s with the matrix and colour bytes it last took, so an open border in bitmap mode shows the last
  column's colours. A g-access takes BMM set at once and clear a cycle late, and going from a RAM address to the
  character ROM's the address's low byte from the last cycle's mode. With these, all of border's programs (border-250,
  border-bm-idle, border-bm-ysh, border-bm-ysh2, border-mcbm, hvborder1 and hvborder2), vicii_reg_timing, videomode2,
  videomode-z_ntsc and _ntscold, and sbsprf24-163 and -164 pass.
- A c-access before the VIC-II has the bus reads `$FF`, and its colour, which the chip reads on four more lines, from
  the processor's side of the bus: the low four bits of the byte of RAM at the processor's program counter, as VICE has
  it, in place of light grey. With it, colorfetchbug's main2, main3 and main4, flibug's blackmail-ee and
  blackmail-fixed, and fldscroll-2A-60 and -2B-60 pass; colorfetchbug's main still differs in 7 dots of line `$30`'s
  first characters.
- The VIC-II compares the raster counter with the compare value once a cycle, before the processor's access, and raises
  the raster interrupt only as they start to match, as VICE has it: a compare value written as the line being drawn
  raises it in the next cycle, not at the write, and the match no longer resets at each line's start. So a compare value
  written as the next line in a line's last cycle never stops matching and raises none, which rasterirq_hold measures,
  holding the flag clear while it rewrites the compare value line by line; it now passes.
- Most of the remaining videomode failures, which VICE marks unsafe, look like their references rather than the chip;
  the list gives each one's evidence. The NTSC references of videomode-v, -x and -y, and all three of videomode-w's,
  show multicolour text in red and white where the programs set $D023 and $D022 to green and yellow, as videomode-v's
  and -y's PAL references and the 64 show them; videomode1's and videomode2's NTSC references lack the digit row the
  programs write. The PAL references of videomode-z and videomode1 want MCM's clearing a dot later, and videomode-y's
  BMM's a dot earlier, which the passing references of videomode-z_ntsc, videomode2 (PAL) and vicii_reg_timing
  contradict; most of videomode-x's and modesplit's PAL differences go if ECM's clearing reaches the next g-access's
  address a cycle late at every switch, which modesplit's NTSC references and the passing references of
  videomode-z_ntsc and vicii_reg_timing contradict. Each of these changes, tried, broke the passing references named.
  Still open then, on the chip's side or not yet traced: videomode-v's PAL difference, modesplit's NTSC differences, a
  dot column of vicii_reg_timing-a5 and -ff, and spritefetchbug's test-136-2a (see the next bullet for what came of
  them). colorfetchbug's main differs only in the idle g-access
  of the cycle line $30's bad line starts, where its reference shows `$3FFF`'s byte and vsp-tester wants `$38FF`, which
  the 64 reads: the two references disagree.
- Two mode-switch details, each kept only where two references agree, weighing the 6569 references, which the videomode
  and modesplit readmes say were matched against a breadbox 64, above videomode's NTSC ones, which have no such note
  (modesplit's NTSC one was matched against screenshots; the 8565 references are not run, as the 64 has no 8565).
  Leaving the invalid ECM and BMM mode by clearing BMM takes effect at the chip cycle's sixth dot, not its seventh, as
  modesplit's (to ECM text) and vicii_reg_timing-a5's and -ff's (to text) references show; both of those now pass, and
  videomode-w's references, already wrong on the same line, keep the black a dot longer. And in the cycle BMM sets, the
  g-access's bitmap address still takes the last cycle's ECM mask, as modesplit's 6569 and NTSC references (the NTSC one
  run on the 6567R8 and the 6567R56A) and videomode-v's show; videomode-z's has ECM clearing on time where BMM was
  already set, so the rule stops there. modesplit's differing pixels fall from 348 to 192 on the 6569, 1286 to 1226 on
  the 6567R8 and 1320 to 1260 on the 6567R56A, and videomode-v's from 6 to 5. ECM's mask a cycle late more widely would,
  tried, take 8 of videomode-x's 10 pixels and modesplit's section 2, but videomode-z's and vicii_reg_timing's
  references of the same switches contradict it. spritefetchbug, whose readme reports the bug differing between
  machines, and colorfetchbug's main, whose reference and vsp-tester disagree, are left as they were.
- A sprite's multicolour flip-flop clears when its multicolour bit changes, as the bits reach the sequencer, so on a
  switch from hires to multicolour its first pair comes a shift later (two dots with X expansion), as VICE's spritesplit
  ss-hires-mc and ss-hires-mc-exp show on the 6569; with them all 17 spritesplit programs pass on the 6569. The one
  sprite program still listed is spritefetchbug's test-136-2a, where the reference shows sprite 0's last multicolour
  pair before its fetch halts it as hires, the sprite fetch bug, which its readme says varies between machines.
- The 6510's port: bit 3, the cassette's write line, which nothing pulls, keeps the level it last drove as an input,
  as bits 6 and 7 do, so Lorenz's CPUPORT passes; how long bit 3 holds it is taken from bits 6 and 7, unmeasured.
- VICE's `fuxxortest` programs, the tests of Emu-Fuxx0r, a demo that hides itself from emulators, all pass. ef2-inst2
  reads sprite collisions at a line's end in the open side border, from sprites started before their first fetch.
  ef2-inst1 uploads code to a 1541 at device 8 and checks its answer on the serial bus, so since C2's drive the test
  programs' harness gives the programs that use one a 1541 (the others run without, as a drive steps every cycle).
  test-fuxxored chains the tests, each result the key that decrypts the next; its drive test takes the current device
  from `$BA`, as the load left it, so the harness's load now leaves device 8 there, as `LOAD"",8` does.

**C1e done 2026-12-06**, after "go with option 1": the remaining known failures are accepted as documented, not fixed.
C1's "Done when" holds but for them: both standards reach `READY.` with 38,911 bytes free and the traces match MAME's
(C1b), Lorenz's suite passes, every chosen CIA program passes, and of the chosen VIC-II programs all pass but these 23
screenshot programs, kept in `C64TestProgramKnownFailures.txt` with their evidence:

- 17 whose references look wrong rather than the chip. Nine references, all three of videomode-w's and the NTSC ones
  of videomode-v, -x and -y, draw multicolour text in red and white where the programs set green and yellow, as
  videomode-v's and -y's 6569 references and the 64 show them; four NTSC references of videomode1 and videomode2 lack
  the digit row the programs write; and the 6569 references of videomode-z, videomode1, videomode-y and videomode-x
  each want a mode edge a dot off, or ECM's mask a cycle late, that passing references contradict (each change, tried,
  broke them; videomode-x's would take 8 of its 10 pixels).
- 6 still open on the chip's side, or with references that disagree: modesplit on all three chips (on the 6569,
  section 2's ECM text to text, where its reference and vicii_reg_timing's passing one disagree; on the 6567s, not yet
  traced), videomode-v (5 pixels where its reference shifts the multicolour pairs a dot, not traced), spritefetchbug's
  test-136-2a (its readme reports the bug differing between machines, and the reference's machine is not recorded) and
  colorfetchbug's main (its reference and the passing vsp-tester disagree on an idle read).

The list still runs them: one that starts passing fails its test until its line goes. The next step for the open mode
splits (modesplit on its three chips and videomode-v), and for checking the 17 suspect references, is the captures
from real machines in videomode's and modesplit's `screenshots` folders, not fetched yet: pictures of 6567R8s, 6569s,
a 6572 and 856xs (and of a 6567R56A for videomode, but none for modesplit), per-machine folders, and videomode's
animations. The readmes say the references were crafted to match the supposed expected results; the 6569 ones were
then matched against a breadbox (videomode-z's also against two 6569s' screenshots), modesplit's NTSC one against
screenshots alone, and videomode's readme does not say how its NTSC ones were made. The 67 inconclusive tests are
outside what C1 can check: they want the 8565 or 8562, which the 64 does not model, or have no reference image for the
chip chosen.

#### C2. Tape, cartridges and the 1541

- The Datasette on the 6510's port and CIA 1's FLAG, and turbo tapes that time pulses themselves.
- `.crt` cartridges: 8 KB, 16 KB and Ultimax, then the common bank-switched types in MAME's list (Ocean, Magic Desk,
  Fun Play, System 3, Dinamic, Action Replay, Final Cartridge, EasyFlash), each by its `.crt` type.
- The 1541 from V3 on the 64's CIA 2.
- **Done when** LOAD and SAVE work to tape and disk, the 1541 demo disk runs, a sample of disk fast loaders and turbo
  tapes from MAME's lists loads, and a sample of each cartridge type starts.

Built in steps, each a pull request reviewed before the next (started 2026-12-02 after "Build phase C2"):

1. **C2a. The 1541 on the serial bus.** The VIC-20's `Cbm1541` on CIA 2, so LOAD and SAVE work to disk, the 1541
   demo disk runs, and a sample of the `c64_flop` list's fast loaders loads.
2. **C2b. The Datasette** on the 6510's port and CIA 1's FLAG: LOAD and SAVE to tape, then turbo tapes from the
   `c64_cass` list.
3. **C2c. `.crt` cartridges:** 8 KB, 16 KB and Ultimax, then the bank-switched types that need only ROM and I/O 1
   (Ocean, Magic Desk, Fun Play, System 3, Dinamic), from the `c64_cart` list.
4. **C2d. The freezers and flash:** Action Replay, the Final Cartridge and EasyFlash, which need RAM or flash, I/O 2,
   the freeze button's NMI and their own register sets (split from C2c when it was built).

Fetched for C2 on 2026-12-02, shown before they were fetched: MAME 0.264's `c64`, `c64p` and `c1541` sets into
`c64-roms`, and MAME 0.202's `c64_flop`, `c64_cass` and `c64_cart` lists into `c64-media`, each with a `README.txt`
of its sources and hashes.

**C2a built 2026-12-02.** `C64Machine.AddDisk` and `RemoveDisk` put the VIC-20's `Cbm1541` on the 64's serial bus as
devices 8-11, unchanged: the bus already pulled ATN, CLK and DATA from CIA 2's PA3-PA5 and read CLK and DATA on PA6 and
PA7 at each of its reads. Each drive runs at its 1 MHz against the 64's 14.318 MHz / 14 or 17.734 MHz / 18, counted
without drift, after the 64's cycle (changed by "After C2: the serial bus's timing", below: a drive's cycle now runs
before the 64's when its access lands at or before the 64's), and the 64's reset resets the drives, as the bus's RESET
line does. `Devices` lists the drives.

- `C64DiskTests`: `LOAD"$",8` lists the 1541 demo disk on the 6567R8, 6567R56A and 6569; its HOW TO USE runs, and
  C-64 WEDGE loads DOS 5.1, whose `@$` lists the disk. On a blank disk, `N` formats, SAVE, LOAD and VERIFY work and
  `R`, `S`, `V` and `I` answer, on NTSC and PAL; two drives list their own disks, and one taken off the bus is not
  present; the list's `c64demo` and `bldrdash` (Boulder Dash) disks load with `LOAD"*",8` (the program's end checked,
  not run).
- Fast loaders, which put code in the drive and move bytes over CLK and DATA on their own timing: the 1660 modem demo
  and Bionic Commando on NTSC (US releases, their loaders timed for it), 2nd Reality on both standards, and Bounty
  Bob Strikes Back on PAL. Bounty Bob's loader shows the drive's ATN acknowledge works as the board wires it: it
  sets port B's directions from the write protect sensor, so on a writable disk, a copy, ATNA is an input that
  floats high into the XOR gate, which pulls DATA whenever the 64 lets ATN go, and the copy stops with the loader's
  checksum error; on the original, protected, the drive's check of track 12 passes and the load goes on. The list's
  disks go in write protected for this, as MAME mounts its originals.
- Run by hand over the whole `c64_flop` list, not as a test (`LOAD"*",8,1` and RUN, 40 emulated seconds each, the
  screens read): most disks reach their menus or title screens. Not loading then: Defender of the Crown (V-MAX!) and
  Rambo III, whose protected loaders run on in the drive without finishing; see the serial bus's timing, after C2,
  below. Expected failures: the 1660 and 1670
  demos and Bionic Commando on PAL (NTSC loaders), the Finnish school programs and the Magic Voice demo (they need the
  Magic Voice module), and disks whose first file is not a program (`1764demo`, `geckos`).
- Speed, timed once by hand (`C64Machine.Run` over 10 emulated seconds after `READY.`, three runs each of NTSC and
  PAL, the branch and `main` interleaved on a four-core container, where runs differ by 20%): no measurable cost
  without a drive, about 9-12 times real time on both; about 7 times real time with a 1541 attached.
- PGO: no refresh. The profile trains Apple II workloads only, and the 6502 core the drive runs on is unchanged.

**C2b built 2026-12-02.** The VIC-20's `CommodoreDatasette` on the 64's cassette port, unchanged: the 6510's port
senses its keys on bit 4 (low while one is down), runs its motor unless bit 5 drives high (the motor's driver holds
the pin low as an input, so the motor runs from power-on until the kernal sets the port's direction), and writes with
bit 3; the tape's read line is CIA 1's FLAG, whose falling edge interrupts. TAP images it saves name the 64 (machine
0) and its standard. `C64Machine.Cassette`, and `Devices` lists the Datasette first. The debug target works the
Datasette's keys and tape through its device actions, as the VIC-20's does, and the session's media speed runs the 64
unthrottled while it plays (Fast, the default); its launch options and Machine view row are left to C4h (first planned
as C4e, which now covers the disks and works the Datasette through `retro/media` beside them).

- `C64TapeTests`: a program saved to tape loads, runs and verifies on NTSC and PAL, and loads on the other standard;
  the kernal's interrupt runs the motor only while a key is down; the TAP header names the 64 and its standard.
- MAME's `c64_cass` list: Mono-64 (TAP), Get Ready to Read (which starts itself) and Smoothtalker (a WAV recording)
  load and reach their screens, and Jack the Nipper II, the list's turbo tape, loads: the kernal loads its loader,
  which reads the rest of the tape from RAM in pages 2 and 3, timing the pulses at FLAG, and then the game's own code
  runs (its screens use its own characters, so the test follows the processor).
- Run by hand over the whole list, not as a test, for up to 15 emulated minutes each: all ten tapes load and reach
  their programs (CMK49, Midway Campaign, Poly-64, Robbers, Shado and Speakeasy too). The kernal's loads are slow:
  Midway Campaign's 16K takes about six minutes.
- Not modelled: SRQ, which the 64's schematic wires to FLAG with the read line, is pulled by no device yet.
- Speed, timed once by hand as for C2a (the branch and `main` interleaved, three runs each of NTSC and PAL): no
  measurable cost, both about 7-13 times real time with the same spread.
- PGO: no refresh, as for C2a.

**C2c built 2026-12-02.** `C64Cartridge` and `C64CartridgeType`: a cartridge's ROML and ROMH in 8K banks, its EXROM
and GAME lines, and the bank switching of its type through I/O 1, from the descriptions of VICE's `.crt` format and the
cartridges' documentation (no VICE or MAME code). `C64Machine` takes one in its constructor, as the VIC-20 does; the
bus reads ROML and ROMH where the PLA maps them, routes I/O 1 to the cartridge, takes its lines into the PLA, and in
Ultimax gives the VIC-II ROMH's last 4K at `$3000` of each bank. A reset shows bank 0.

- Read from VICE's `.crt` (header, CHIP packets) or a raw 8K, 16K or Ultimax image, and written back as `.crt`;
  `FromImages` takes MAME's chips. Types other than these are refused by number.
- Ocean: the low six bits of a write to `$DE00` choose one of up to 64 banks, which ROML shows and, in 16K mode, ROMH
  too, as one run: a 256K cartridge's second chip is banks 16-31. Chase HQ II, which selects banks 28-30, reaches its
  control options only so; read as two chips sharing the bank's low bits, it hung. Magic Desk: bits 0-6 choose the
  bank, bit 7 takes the cartridge out. Fun Play: bits 3-5 and 0 choose it, `$86` takes it out. System 3: the address
  written chooses it. Dinamic: the address read chooses it (a debugger's peek does not). A bank number wraps at the
  next power of two of the cartridge's banks, and a bank a dump leaves out reads as open bus.
- `C64CartridgeTests`: every kind round-trips through `.crt`; malformed files are refused; the bus maps and switches
  each type; and a sample of each type from MAME's `c64_cart` list, written as `.crt` and read back, starts and shows
  its screen: Dead Test (Ultimax), Print Technik Help (8K), Block Copy (16K), Magic Desk and Megafun (Magic Desk),
  Chase HQ II (Ocean, 256K in 16K mode), Fun Play, the C64 Game System (System 3) and After the War (Dinamic). The
  cartridges' boards come from MAME 0.202's `c64_cart.xml`, fetched into `c64-media/hash`, shown before fetching;
  without it or the list, those tests are inconclusive (the 64's ROMs are MAME's set or the SDK's builds).
- Run by hand, not as tests: Batman, Robocop 2, Shadow of the Beast (Ocean), Last Ninja Remix (System 3), the Magic
  Desk games and Power Play start too. The Terminator 2 multicart (Ocean, 512K) has not been seen to start: it runs
  its own code in ROML with the screen blank, which is not yet looked into.
- The debugger's launch option for a cartridge is left to C4h (first planned as C4e, which now covers the disks).
- Speed, timed by hand as for C2b, against C2b's head (three interleaved rounds of three runs each of NTSC and PAL,
  ten emulated seconds after `READY.`): no measurable cost, the branch's medians 9.5 (NTSC) and 10.3 (PAL) times real
  time against C2b's 9.8 and 10.0. The per-cycle paths change only where the PLA maps the cartridge.
- PGO: no refresh, as for C2a.

**C2d built 2026-12-02.** The freezers and EasyFlash, in `C64Cartridge` with four more `C64CartridgeType`s: the bus
gives the cartridge I/O 2 as well as I/O 1, writes to ROML and ROMH in Ultimax, and its NMI line, and
`C64Machine.FreezeCartridge` presses a freezer's button, which pulls NMI; the cartridge maps itself in Ultimax only
when the processor then reads the NMI vector at `$FFFA`, so the interrupted program finishes with its memory intact.

- Action Replay (4.x to 6, VICE type 1): 32K in four banks and 8K of RAM; its control register at I/O 1 sets GAME (bit
  0, low when set), EXROM (bit 1), the bank (bits 3-4) and RAM in ROML's place (bit 5), ends a freeze (bit 6) and takes
  the cartridge out until a reset or a freeze (bit 2); a freeze clears it; I/O 2 shows ROML's or the RAM's last page,
  and ROMH shows ROML's bank. The Final Cartridge and II (13): 16K, switched off by any access to I/O 1 and on by any to
  I/O 2, both showing ROML's last 512 bytes: BASIC's vectors point into its I/O 2 page, and a call there switches it on.
  The Final Cartridge III (3): four 16K banks and a register at `$DFFF` (the bank, EXROM, GAME, NMI while bit 6 is low,
  and bit 7 hiding it until a reset or a freeze). EasyFlash (32): 64 banks of ROML and ROMH, `$DE00` the bank and
  `$DE02` the lines, booting in Ultimax by its jumper, and 256 bytes of RAM at I/O 2; its flash is read as ROM.
- `C64CartridgeTests`: the four types round-trip through `.crt`; each type's registers and the RAM, and each freezer's
  NMI and its Ultimax at the vector fetch, are checked on the bus; Action Replay v5 and v6 start to their menus; v5's
  freeze stops BASIC in the freezer's menu, whose F3 restarts the frozen program with its screen back, BASIC then
  answering a PRINT; the Final Cartridge hooks BASIC's vectors into its I/O 2 page and BASIC runs; the Final Cartridge
  III's desktop and Prince of Persia's menu (EasyFlash) draw their bitmaps, counted by pixel.
- Not modelled: writing EasyFlash's flash (the AM29F040's commands) and its boot jumper (always fitted here), the
  Action Replay Mk2-Mk4 boards and other freezers. The Final Cartridge III's and Final Cartridge's freezes are
  modelled but tested only on the bus, not through their ROMs. The bus maps a freeze in at any processor read of
  `$FFFA` while it is pending, which in practice is the NMI vector fetch; with NMI already held low, as by an
  unacknowledged CIA 2, it waits for the next NMI the processor takes. Unchecked: whether a Final Cartridge III
  freeze selects bank 0 (here it keeps its bank).
- Speed, timed by hand as for C2c, against C2c's head timed again alongside, twice: the cartridge's NMI line, which
  the 64 now reads each cycle, and the freeze's check of the processor's reads cost little if anything. The medians
  were 9.7 and 10.0 (NTSC) against C2c's 9.7 and 10.2, and 10.9 and 10.5 (PAL) against 11.3 and 11.0: within the
  four-core container's noise, though PAL came out 3.5% and 4.5% slower.
- PGO: no refresh. The profile trains Apple II workloads only, which never reach the 64's bus, where the new checks
  are; the 6502 core is unchanged.

**C2 done 2026-12-02.** Its "Done when" holds: LOAD and SAVE work to tape (C2b) and disk (C2a), the 1541 demo disk
runs, a sample of disk fast loaders (C2a) and the `c64_cass` list's turbo tape (C2b) load, and a sample of each
cartridge type the section lists starts (C2c, C2d). The debugger's launch options for disks are C4e's, and for
tapes and cartridges C4h's.

**After C2: the serial bus's timing (2026-12-05).** Defender of the Crown's V-MAX! loader moves two bits at a time
over CLK and DATA with no handshake for each pair: the drive puts them out 6 cycles after its poll sees DATA let go,
and the 64 reads them 17 of its cycles after it let go, so a pair arrives only if the drive's write lands by the 64's
read. The 64 used to run each of its cycles before the drive cycles due by its end, so the drive saw the 64's writes
up to a cycle early, and both read the bus as it stood at the end of their cycles rather than when their ports sample
it. About a quarter of the loader's first bytes came through wrong (125 of 514), and it never got past its V-MAX!
screen.
- Now a drive's cycle runs before the 64's when its access lands at or before the 64's, each access landing at the end
  of its processor's cycle on a clock the 64 keeps for both, and CIA 2's port A and VIA 1's port B read the lines as
  they were half a cycle before their access (`SerialBus.SampledBy`), as a 6502 family chip samples its pins, going back
  past each later change the bus keeps (its last four), with the reader's own pulls, which its pins drive, as they are.
  The drive's ATN acknowledge (the XOR gate) isn't clocked, so it follows the bus as it is. The VIC-20 never sets the
  read time, so its reads are unchanged.
- Left: the XOR gate's pull is stamped with its drive's access, so with two drives, one running in the same microsecond
  sees the other's answer to a change of ATN a cycle late, when nothing else, its own pulls included, holds DATA low
  then. The bus working out the gates itself from ATN as it changes would fix it, and would change the VIC-20's drives
  too (done: "After C2: the ATN acknowledge on the bus", below).
- Defender of the Crown loads to Cinemaware's title (`DefenderOfTheCrownLoads`), and Rambo III's PAL first side to its
  attract mode with its score table whole (`RamboIiiLoadsItsScoreTable`), whose first rank came through lost before.
  Both fail on the old timing. The earlier survey ran Rambo III's NTSC disk on PAL.
- Rambo III's NTSC release (Taito, V-MAX! v3, the zip's first file) still stops at its first track. Its boot, hidden in
  the directory sector and run with `M-E`, writes `$EE` to `$1C00` (A, `$45` from the DOS's parse of `M-E`, XOR `$AB`),
  which selects zone 3 for track 20, recorded at speed 2. The loader looks for its sector with no sync, counting bits
  from a 10-one sync 26,728 bits back, past an 11-zero run where the image's track was joined; at zone 3 those 11
  zeros take 13 cells, one more zero, and the framing slips a bit on every turn. VICE 3.7.1 loads the image after
  20 to 40 seconds there: it, MAME and a real drive turn up the read amplifier's gain when no flux comes for about
  18 µs, until noise passes for flux, so the framing differs from turn to turn until it lines up. With such noise
  added by hand, as an experiment, the disk loads to its attract mode. The next step models it (`Cbm1541GateArray`),
  as V3's note on weak bits asks (done: "After C2: read noise", below).
- Speed, timed by hand as for C2c, NTSC only, three runs of three each, the branch and `main` interleaved: no drive
  11.33 against 11.35 times real time, a 1541 idle at `READY.` 7.47 against 7.42, and loading MAME's 1541 demo disk
  5.44 against 5.52, within the container's noise (a first run had the idle drive 3% slower).
- PGO: not refreshed. The profile's corpus now includes the 64's 1541 loads, which run the changed code; training needs
  Windows x64, which wasn't available, so the profile stays as it was.

**After C2: read noise (2026-12-05).** The 1541's read amplifier turns its gain up while no flux comes, until it takes
noise for flux. The gate array now has a change come from nowhere after 18 to 20 µs with no flux, and, with the gain
up, more at random 2 to 25 µs apart, until the disk's flux comes back (`Cbm1541GateArray`). GCR never leaves more than
two zeros between ones, a gap of 12 µs at zone 0, the slowest, so recorded data never meets the noise; a longer run, on
a track nothing was recorded on or where an image's track was joined, reads differently on each turn, as on a real
drive, VICE and MAME. The noise is a xorshift generator seeded as the logic resets (the drive's reset, and the motor
coming on), so a run repeats.
- Rambo III's NTSC release now loads past track 20's join to its attract mode's score table
  (`RamboIiiNtscLoadsPastItsTrackJoin`), within the test's 90 emulated seconds, as VICE takes 20 to 40 there; it fails
  on `main`'s code.
- `Cbm1541GateArrayTests`: data with GCR's longest gaps reads whole at zone 0 on every turn; a 16-byte run of zeros
  reads differently on different turns, with the data before it whole; and a new gate array reads the same turns. The
  first fails with the noise coming after 9 µs, the second with no noise or with an unseeded generator.
- The 2040's and 4040's read electronics (`Cbm4040Fdc`) work the same way and had no noise (done: "After C2: the
  2040's and 4040's read noise", below).
- Speed, timed by hand as before, NTSC, three runs of three each, the branch and `main` interleaved: no drive 11.62
  against 11.66 times real time, a 1541 idle at `READY.` 7.44 against 7.47, and loading MAME's 1541 demo disk 5.14
  against 5.29, 3% slower but within the container's noise (the loading runs spread from 4.42 to 5.56).
- PGO: not refreshed. The profile's corpus includes the 64's 1541 loads, which run the changed loop; training needs
  Windows x64, which wasn't available, so the profile stays as it was.

**After C2: the 2040's and 4040's read noise (2026-12-05).** The 2040's and 4040's read electronics (`Cbm4040Fdc`)
recover the clock as the 1541's gate array does, from the same 16 MHz count, and their zones' bits take as long, so
GCR's longest gap is again 12 µs at zone 0. MAME gives these drives the same no-flux noise as every floppy drive it
emulates (its floppy device's 16 µs threshold, which its 2040 controller reads through), while VICE runs their DOS
jobs a sector at a time with no flux at all. The noise now comes to them as it does to the 1541: one generator, a
`ReadNoise` both share, seeded as the logic resets and as a motor brings it out of idle, and waiting from no flux
again whenever reading starts (read select, a motor, a disk where there was none, or the other head). It comes only
for the selected drive, while reading a disk. No PET software is known to need it; it is there for the hardware's
behaviour and to match the 1541.
- `Cbm4040FdcTests`: data with GCR's longest gaps reads whole at zone 0 on every turn (`RecordedDataReadsWhole`), a
  16-byte run of zeros reads differently on different turns with the data before it whole
  (`LongGapReadsDifferentlyEachTurn`), and new electronics read the same turns (`SeededNoiseRepeats`). The first fails
  with the noise after 9 µs, the second with no noise, the third with a seed that differs between runs. With no flux
  the clock recovery reads a 1 every fourth bit by itself, so ones in the gap prove nothing; the tests don't count on
  them.
- The 4040's MAME oracle tests (`Pet4040OracleTests`) and the PET disk tests still pass. The 2040's
  (`Pet2040DiskTests`, and the oracle's DOS 1.2 cases) need DOS 1.2's chips from zimmers.net, which the container
  couldn't reach, so they were skipped.
- The 1541's gate array reads exactly as before: over four emulated seconds of tracks with long gaps at each zone,
  with read select and the motor toggled, its outputs hash the same on the branch and on `main`, and differently with
  the noise seeded differently.
- Speed, a PET 2001 with a 4040 over 10 emulated seconds, the branch and `main` interleaved, three rounds, medians:
  idle at `READY.` 1018 against 1011 ms, and reading the demo disk's directory in a loop 1327 against 1359 ms, within
  the container's noise.
- PGO: not refreshed. Training needs Windows x64, which wasn't available, so the profile stays as it was.

**After C2: the ATN acknowledge on the bus (2026-12-05).** Each drive's XOR gate of ATN and ATNA, which pulls DATA,
was worked out by the drive as it ran, from ATN as it stood then, and its pull stamped with that drive's access. So
with two drives, one running later in the same microsecond, which samples the bus half a cycle before that access,
saw the other's answer to a change of ATN a cycle late, when nothing else held DATA low; and a drive saw its own
answer only from its next cycle.
- Now the bus works the gates out itself whenever the lines or a drive's ATNA change: a port made with
  `SerialBus.Attach(answersAtn: true)` carries ATNA (`SerialPort.AtnAcknowledge`), and `SerialBus.Update` adds DATA
  while some gate's ATNA differs from whether ATN is held. A gate's answer to ATN is stamped with the access that
  changed ATN, and to ATNA with the drive's own, so every device, the drive itself included, sees it as the lines
  change. The drive carries VIA 1's PB1, PB3 and PB4 to its port together (`SerialPort.Drive`), only when VIA 1's
  outputs change, no longer every cycle.
- `SerialBusTests`, on a drive ROM of their own that sets ATNA from the device number:
  `AtnAcknowledgeAnswersAsAtnChanges` has a port without a gate sample the bus at the drive's read time, in the
  microsecond after ATN changes, and see the gate's answer with ATN, both ways (drive 8, ATNA clear, answers ATN pulled;
  drive 9, ATNA set, answers it let go); `DrivesSeeAtnAndItsAcknowledgeTogether` has two drives with ATNA clear, each
  running first in turn, see ATN pulled and DATA held together. Both fail on `main`'s code.
- The VIC-20's drives change too: the VIC-20 doesn't set the bus's times, so its reads see the lines as they are, and
  a drive's answer is now on the bus as soon as the VIC-20's VIA changes ATN, not from the drive's next microsecond.
  The kernal waits a millisecond after pulling ATN before it looks at DATA, so it sees no difference.
- Still passing: `C64DiskTests` (19, Defender of the Crown, both Rambo III releases, Bounty Bob and two drives
  among them), `SerialBusTests`, `Cbm1541GateArrayTests` and `C64MachineTests`. The VIC-20's disk tests weren't run:
  their fixtures weren't fetched for this.
- Speed, timed by hand as before, NTSC, three rounds, the branch and `main` interleaved, medians: no drive 11.71
  against 12.16 times real time, a 1541 idle at `READY.` 7.41 against 7.72, and loading MAME's 1541 demo disk 5.49
  against 5.45. The no-drive runs, which don't reach the changed code, spread as widely, so all three are within the
  container's noise (round by round the idle drive was 4%, 0.3% and 1% slower).
- PGO: not refreshed. The profile's corpus includes the 64's 1541 loads, which run the changed code; training needs
  Windows x64, which wasn't available, so the profile stays as it was.

#### C3. ROM sources

- `C64/Basic.asm` (901226-01), over the shared Commodore modules.
- `C64/Kernal.asm` with a `REVISION` switch for 901227-01, -02 and -03.
- `C64/CharacterGenerator.asm` (901225-01).
- **Done when** each build is byte-identical, the docs lint is clean, and the 64 boots from the SDK's builds.

**Built 2026-12-02**, in two steps; see [the conversion log](../conversions/C64.md).

- C3a, **built**: the character ROM, `C64/CharacterGenerator.asm`, byte-identical to 901225-01, and BASIC,
  `C64/Basic.asm`, over the VIC-20's shared modules with seven new switches, byte-identical to 901226-01 and to its
  part of each kernal chip (`REVISION` 1-3). The 64 starts to `READY.` on the SDK's BASIC and characters with each
  kernal chip's own code (`C64RomSourceTests`).
- C3b, **built**: the kernal, `C64/Kernal.asm` with `REVISION` for 901227-01, -02 and -03, byte-identical to each chip,
  in the VIC-20's arrangement and names (872 old names, [the rename table](../conversions/C64KernalRenames.md)). The 64
  boots from the SDK's builds alone, with no dumps, on each kernal with an NTSC VIC-II and on -03 with a PAL one too
  (`C64RomSourceTests`).

**C3 done 2026-12-06.** Its "Done when" holds, checked on `main` at `662f1889`: each build is byte-identical (the
character ROM, BASIC, and the kernal for 901227-01, -02 and -03), the docs lint is clean
(`SdkDocumentationTests.EveryRepositorySourceIsCleanInTheEditor`, which lints every project's sources, the 64's
included), and the 64 boots from the SDK's builds without dumps (`C64RomSourceTests`).

#### C4. The debugger and clients

- `C64DebugTarget` (machine `c64`), with the CIAs', VIC-II's and SID's registers, the bank the PLA has mapped shown
  on each memory area (so a breakpoint in BASIC stops only while BASIC is mapped), and launch options.
- BASIC debugging, the extension, Start Machine (`.prg`, `.bas`, `.tap`, `.crt`, `.d64`, `.g64`, sources), the key
  bar, joystick on the host's keys or a game controller, the Desktop, `docs/C64.md` and DAP scripts.
- **Done when** as for the VIC-20.

**C4 started 2026-12-02**, in parallel with C2 and C3, so built in steps, each a pull request reviewed before the next,
as V6 was:

1. **C4a. The debug host.** `C64DebugTarget`, its banks and the Chips scope, BASIC's thread, the joysticks, and the DAP
   scripts.
2. **C4b. The extension.** The `c64` entry, launch schema, Start Machine for a source, a `.prg` or a `.bas`, the key
   bar, the joystick on the host's keys, and the projects' catalog entry.
3. **C4c. The Desktop and the docs.** The catalog entry, icon, key map, key bar and joystick, `docs/C64.md`, and the
   Desktop's PGO decision.
4. **C4d. BASIC at source level**, from C3a's `C64/Basic.asm`, tied to BASIC's bank, and the kernal's once C3b's
   source is on `main`.
5. **C4e. Disks**, `.d64` and `.g64` in Start Machine, the Machine view and the Desktop, with C2a's 1541s.
6. **C4f. One ROM rule for the Commodores.** The PET, the VIC-20 and the 64 choose MAME's dumps or the SDK's build
   by one rule, `roms` (`auto`, `sdk` or `dumps`), then `romDirectory`, the machine's variable and the cache's
   folder; the 64 runs from the SDK's build without dumps. Every other machine is to follow the same rule.
7. **C4g. The kernal at source level**, from C3b's `C64/Kernal.asm`, and the 64's DAP scripts in CI.
8. **C4h. Tape and cartridges**, `.tap` and `.crt` in Start Machine, the Machine view and the Desktop, with C2b's
   Datasette and C2c's and C2d's cartridges.

Until C3b's kernal source was on `main`, the 64 ran MAME's `c64` set only (`romDirectory` or `RETROCORE_C64_ROMS`), so
its DAP scripts were not in CI, which has no dumps; C4f runs it from the SDK's build without them, and C4g puts the
scripts in CI and steps through the kernal's source.

**C4a built 2026-12-02.** `C64DebugTarget` (machine `c64`), `C64BasicSymbols`, `C64CharacterSet`, and the debugger's
Chips scope (`DebugChip`), with `C64DebugTargetTests`, `tools/Test-C64Dap.mjs` and `tools/Test-C64BasicDap.mjs`.

- Launch options: `video` (`ntsc` or `pal`), `vicModel` (`6567r56a` for the first NTSC chip), `kernal` (1-3), `sid`
  (`6581` or `8580`), `cia` (`6526` or `8521`), `sound`, `romDirectory`, `controllers` and `joystickPort`.
- The banks `ram`, `basic`, `kernal`, `char` and `io` read their own bytes wherever the PLA maps them, so a breakpoint
  at `basic:$A7AE` stops only while BASIC is mapped and one at `ram:$A7AE` only while RAM is; the Memory view names
  `$8000`, `$A000`, `$D000` and `$E000` by what is mapped there now, and writes under the ROMs reach RAM.
- The Chips scope, under the top frame, lists the VIC-II's, SID's and both CIAs' registers, decoded, with what no read
  shows: the raster compare, the timers' latches, the interrupt masks, the TOD alarm and the SID's write-only registers.
- BASIC's thread, from the SDK's VIC-20 BASIC source: the 64's BASIC is the VIC-20's moved down `$2000` (all but 34 of
  its 8,192 bytes, which `C64BasicSymbols` describes), with the same page zero but for USR's jump, so its names are the
  VIC-20's moved, checked against the running ROM. The thread is there while BASIC is mapped. `BasicDialect.C64Basic` is
  the VIC-20's with programs from `$0801` and two 40-column rows; a `.prg` at `$0801` is linked where BASIC starts.
- The joysticks: game controllers drive port 2 (or `joystickPort`), the second the other port, and `retro/joystick`
  holds a port's switches from the display's keys. RESTORE, RUN/STOP with RESTORE, and SHIFT with the Commodore key are
  the key codes 256-258, as on the VIC-20.

**C4b built 2026-12-02.** The extension's `c64` entry (video, SID and sound), its launch schema (`vicModel`, `kernal`,
`sid`, `cia`, `joystickPort`, and the 64 in `video`, `sound`, `controllers`, `romDirectory`, `program` and the rest)
and two launch configurations, Start Machine for a source, a `.prg` or a `.bas`, the display's key bar (Run/Stop,
Restore, Stop+Restore, Clr, Home, C= Shift, f1-f8, Joystick and Reset), its keys, title and square dots, and the
projects' catalog entry.

- **Joystick** makes the numeric keypad a joystick in port 2, then port 1: 8, 2, 4 and 6 push it (7, 9, 1 and 3
  diagonally), and 0, 5 or the keypad's Enter fire, through `retro/joystick`. A game controller drives port 2 by
  default, or the port `joystickPort` names, from C4a.
- The extension's unit tests, the panel's fake-DOM tests and the VS Code editor suite (under xvfb) pass. The keypad
  joystick and key bar were not tried in a real editor window, which the container has no way to drive.

**C4c built 2026-12-02.** The Desktop's `c64` catalog entry (video, SID and sound), its icon, key map (F1-F8 as
f1-f8), key bar with **Joystick** (the numeric keypad, in port 2 then port 1), the frame's square dots at its own
height, and the SID's sound tooltip. [`docs/C64.md`](../C64.md), linked from the README, and `RETROCORE_C64_ROMS` and
the 64's DAP scripts in `docs/Development.md`.

- **PGO.** No Commodore workload joins the Desktop's profile yet. The profile's corpus is trained on Windows x64 from
  pinned sources that need nothing external, and the 64 runs only from MAME's dumps until C3b's kernal lets it start
  without them. C4 changed no 6502 or Apple II path. The chips gained read-only accessors, and the Desktop's
  ScreenView.Aspect and SharpBase, which every drawn frame calls through PictureRect, take the frame's height and gained
  the 64's switch arm, which an Apple II frame does not reach. Their changed signatures leave the profile's entries for
  those two small methods unmatched, a negligible part of a frame beside the machine's own stepping, so the Apple II
  profile needs no refresh. Revisit once C3b lands, with the 64's VIC-II and SID, the costliest chips, as the workload.
- Still to come: C4d, BASIC at source level from C3a's source; C4e, `.d64` and `.g64`, and C4h, `.tap` and `.crt`,
  in Start Machine and the Desktop once C2's pieces are on `main`; and the kernal at source level, and the DAP scripts in CI,
  once C3b's kernal lets the 64 start without dumps.

**C4d built 2026-12-02.** BASIC at source level from C3a's `C64/Basic.asm`, built for the machine's kernal revision and
checked against its ROM byte for byte: its chip at `$A000` while the PLA maps BASIC, and its part of the kernal's chip
from `$E000` while the PLA maps the kernal, as two parts of one assembly (`RangeModule`), so a breakpoint on BASIC's
source stops only while the chip holding the line is mapped, not in a copy of BASIC in the RAM under it. The BASIC
thread takes its addresses from the same build; the VIC-20's, moved (`C64BasicSymbols`), are gone.
`tools/Test-C64Dap.mjs` stops in the shared output routine at `$BDDD` and the cold start at `$E394`, and not in BASIC's
copy in RAM. PGO: no refresh. No 6502, Apple II or emulation path changed. The shared debug host changed only where it
looks up a paused frame's routine and documentation, which runs when the debugger stops, never while a machine runs; the
rest is the 64's debug target; and the Desktop's training workloads run Apple II programs without stopping in it.

**C4e built 2026-12-02.** The 64's 1541s in the debugger and clients, with C2a's drives: `diskUnits` and `disks` connect
them as devices 8 to 11 and put `.d64` or `.g64` images in them, on MAME's `c1541` set or the SDK's build of its DOS;
the Machine view's Add Card and Remove Card, saved cards, and `retro/media`'s insert, eject, write protect and save,
with C2b's Datasette beside them, as the VIC-20's (whose launch and drive helpers the 64 shares); a disk in Start
Machine goes in a 1541 as device 8, and the extension's and the Desktop's Add Card offer the 1541 for the 64 but not the
1540. `tools/Test-C64Dap.mjs` formats a blank disk, saves a program and the D64 image, lists the directory, and loads
and runs the program. PGO: no refresh; this step's own commits changed no 6502, Apple II, emulation or Desktop drawing
path (the merged C2 steps record their own decisions), and the VIC-20's drive helpers became shared: its launch's unit
parsing moved into DiskUnits, and DiskState gained a static overload that takes the drives, with the same checks and
messages. Still to come: C4f, one ROM rule for the Commodores; C4g, the kernal at source level and the DAP scripts in
CI; and C4h, `.tap` and `.crt` with C2's Datasette and cartridges, now on `main`.

**C4f built 2026-12-02.** One ROM rule for the PET, the VIC-20 and the 64,
[`LaunchRoms`](../../src/Retrocore.Hosting/LaunchRoms.cs): the launch's `roms` (`auto`, the default, `sdk` or `dumps`);
then `romDirectory`, else the machine's variable, which must hold MAME's dumps; else the cache's `pet-roms`,
`vic20-roms` or `c64-roms` `extract` folder, used when the dumps load from it; else the SDK's build, which `dumps`
refuses. The 64 now runs from the SDK's build of BASIC, the kernal and the characters (`C64SdkModules.BuildRoms`)
without dumps, and the Machine view's ROM row says which. The drives look for their ROMs beside the machine's dumps. The
64's debugger tests and DAP scripts, like the PET's and the VIC-20's, pass no `romDirectory` of their own and assert
what the dumps and the SDK's build share, with `roms` where a check needs one kind; the Desktop already passed none. The
other machines are to follow the same rule ([MachineLaunch.md](MachineLaunch.md#agreed-one-rom-rule-for-every-machine)).
The drives look for their ROMs in that same folder whichever ROMs the machine runs, so with dumps in the cache a 4032
now gets its 4040 as device 8. PGO: no refresh. The checklist's triggers are execution paths (6502, Apple II memory and
devices, Desktop and debug-host hot paths); this step changed only how a launch chooses its ROMs, which runs once before
a machine starts, and the Desktop's training workloads are Apple II programs.

**C4g built 2026-12-02.** The kernal at source level: `C64/Kernal.asm`, built for the machine's revision, debugs from
where BASIC's part of the chip ends (`$E4AD` with 901227-01, `$E4B7` with -02 and -03) to `$FFFF` while the PLA maps the
kernal, when its build is the machine's kernal byte for byte, dumps included; so a stop at `READY.` is in the editor's
keyboard wait, documented from its source, and a breakpoint on `ScanKeyboard` stops in the jiffy interrupt.
`tools/Test-C64Dap.mjs` and `tools/Test-C64BasicDap.mjs`, which need no dumps since C4f, run in CI. PGO: no refresh,
assessed. While the 64 runs under the debugger, the debug host now finds a source position for each kernal instruction,
and checks the kernal's routines' contracts when contracts are on: a debug-host hot path. But only the Desktop's publish
consumes the profile (`MibcFile` is set only in `Retrocore.Desktop.csproj`), the Desktop runs no debug session, and
`SourceMapModule` and `DebugInfo` are unchanged, so the profile's entries are untouched; its training workloads are
Apple II programs. The kernal's source is assembled and checked at launch, not while the machine runs. Still to come:
C4h, `.tap` and `.crt`.

**C4h built 2026-12-02.** Tapes and cartridges for the 64 in the debugger and the extension, with C2b's Datasette and
C2c's and C2d's cartridges: the launch's `cassette` puts a `.tap`, `.wav`, `.prg` or `.t64` in the Datasette with PLAY
down; its `cartridge` puts one in the expansion port, a `.crt` of any type `C64CartridgeType` has (normal, Ocean, Fun
Play, System 3, Dinamic, Magic Desk, the Action Replay, the Final Cartridges and EasyFlash; others are refused) or a raw
8K or 16K ROM, `cartridgeUltimax` taking a raw 4K or 8K one as Ultimax; the Machine view lists the Datasette and the
cartridge; key 259, the display's **Freeze**, presses a freezer's button; and Start Machine takes the 64's tapes and
cartridges, as the VIC-20's, and the Drives view's Insert a `.prg` tape. A change of the `cartridge` option now starts a
saved machine afresh, on every machine that takes it (the VIC-20, the Atari's left slot and the Color Computer too), as
a change of tape or disk does; the Atari's `rightCartridge` and `basicCartridge` now do too (Atari800.md, phase 6).
A saved machine's fingerprint lists the options it always did and names an added one (`roms` since C4f, `cartridge`
and `cartridgeUltimax`) only when the launch gives it, so adding options no longer starts every saved machine afresh, as
C4f's `roms` did; machines saved in the hour between C4f's merge and this step's start afresh once more, and those saved
before C4f restore again, unless their launch gives `cartridge` or `cartridgeUltimax`, which now count. The Desktop runs
these launch options from its `--machine` configuration, and since 2026-12-05 its Start Machine starts the 64 with a
tape or a cartridge too ([its backlog's phase 3](Desktop.md#phase-3-machine-files-and-media)). Not done: saving
EasyFlash's flash, which C2d does not model.
PGO: no refresh, assessed against the checklist's Desktop and debug-host execution paths: the launch and the Machine
view run once, and `Key`, which the Desktop calls on a key press, gained one comparison, far from the profiled paths
(the 6502, the Apple II's memory and devices, and frame stepping).

**C4 done 2026-12-06.** Its "Done when", the VIC-20's, holds, checked on `main` at `662f1889`: a kernal breakpoint and
BASIC's source stop where their ROMs are mapped (`tools/Test-C64Dap.mjs`), a BASIC line breakpoint stops and a `.bas`
program runs through a launch, on NTSC and PAL as the 64 has no memory expansions (`tools/Test-C64BasicDap.mjs`), and
Start Machine offers a `.bas` for the 64 (the extension's `startFlow` tests); both DAP scripts pass, and CI runs them
without dumps. C4c's PGO revisit came with the Desktop's profile trained on the 64
([CoreOptimization.md](CoreOptimization.md#the-desktops-profile-trained-on-the-64-and-the-other-cores-2026-12-03));
the Desktop's Start Machine offers the 64's tapes and cartridges
([its backlog's phase 3](Desktop.md#phase-3-machine-files-and-media)). Saving EasyFlash's flash is not modelled, and the
keypad joystick and key bar were not tried in a real editor window.

### The Commodore 128

#### D1. C128 mode

The 128's references were copied into the plans repository on 2026-12-18 (`RetroCore/assets/docs/c128`, with the
ROMs in `c128-roms` and the software lists in `c128-media`): the Programmer's Reference Guide (chapter 13 for the
MMU, chapter 10 for the VDC, chapter 16 for the hardware), *Mapping the Commodore 128*, the System Guide, the 1987
Developer's Package, the 314001-08 service manual and the 310378 schematics. zimmers.net's `8721-pla.v` is not among
them: it is code with no license, so it is not read. D1 is built in steps, each from those documents first:

- **D1a, the MMU** (built): `C128Mmu` and `C128Pla`, the registers at `$D500` and `$FF00`, the configuration
  register's banking, the preconfiguration and load configuration registers, the mode register's lines, common RAM
  and the page pointers, from the guide's chapters 13 and 16 and *Mapping*'s MMU entries; `C128MmuTests` checks
  them against the books' examples and the 16 standard banks. Open: whether common RAM at the top overrides a page
  pointer's bank byte as the bottom's does; the guide's "Common memory overrides the page pointers" doesn't settle it.
- **D1b, the bus and the two processors** (built): `C128Bus` with both RAM banks, the ROMs, the 8502's port (the
  colour RAM banks on LORAM and HIRAM, CHAREN for the VIC-IIe's character ROM, the cassette and CAPS LOCK), stub
  registers for the VIC-IIe, SID, CIAs and VDC, and the Z80, which starts the machine (MCR bit 0 low at reset), runs
  the BIOS ROM's start-up at `$0000` (the kernal ROM's `$D000`), and hands the bus to the 8502, which then takes its
  reset vector. What the ROMs showed: the BIOS writes CR `$3F` (I/O off) and keeps running from `$0000`, so the Z80
  sees the BIOS in bank 0 whatever the I/O bit; it copies its 8502 start-up to RAM `$1100`, points `$FFFA`-`$FFFF`
  there, and switches with MCR `$B1` from `$FFE0`; the 8502 code at `$1100` sets CR `$00` and enters the kernal,
  whose START sets the RCR to `$04`. The BIOS's MMU table (`$0FAA`) leaves the RCR at `$0B`. A CIA stub that
  returned its power-on `$00` from `$DC01` made the BIOS see the Commodore key and pick C64 mode, so the stub's
  ports read `$FF` (no key down). `C128MachineTests` runs this for both ROM
  years.
- **D1c, the 40-column screen**, in two parts:
  - **D1c-1** (built): the 64's `VicII`, `Sid` and `Cia6526` on `C128Bus`, with the VIC-IIe's XSCAN (`$D02F`) and
    CLKRATE (`$D030`), the video bank from the RCR's bit 6 and CIA 2, CHAREN's character ROM at `$1000` of every 16K,
    HIRAM's colour RAM bank, IRQ, NMI and BA (which also holds the Z80), and `C128Vdc`, the 8563's registers and RAM
    with block write and copy: the kernal clears the 80-column screen at start-up, block-writing (its loop at
    `$C53C`) until R18/R19 reach the screen's end, so the boot needs them before the VDC's display (D1d).
    `C128MachineTests.BasicIsReadyOnTheFortyColumnScreen` boots both ROM years to the banner and `READY.`. The 8502
    ran at 1 MHz whatever CLKRATE said until D1e.
  - **D1c-2** (built): `C128Keyboard`, the 64's matrix plus `C128Key`'s 24 keys on XSCAN's K0-K2 lines (the
    guide's chapter 16 keyboard table and the kernal's key table, from `$FAC0`), and CAPS LOCK on the port's bit 6.
    `C128KeyboardTests` checks the matrix; `C128MachineTests` presses keypad, TAB and cursor keys into the kernal's
    buffer and checks CAPS LOCK reaches `$D3`.
- **D1d, the VDC** (built): `C128Vdc`'s frame timing from R0-R9 and R22/R25 (VBLANK and the version in the status
  register) and its display: text mode with attributes, the alternate set, underline, reverse, blink and the cursor, and
  bitmap mode, drawn as RGBI by `Render`, without interlace or the borders (D1g added pixel double width, smooth
  scrolling and semigraphics). The dot clock is 16 MHz, as the 310378 schematics' sheet 2 shows (the 16 MHz crystal
  module Y1 drives the 8563's DCLK); with the kernal's NTSC registers it gives about 60 frames a second (`TheVdcScansAboutSixtyFramesASecond`). The 40/80 key is
  `C128Mmu.Key4080Down`: down at power-on, both ROM years start on the 80-column screen to `READY.`
  (`BasicIsReadyOnTheEightyColumnScreen`). `C128VdcDisplayTests` checks the renderer without dumps. Showing either
  screen in the desktop is phase D6's.
- **D1e, 2 MHz** (built): with CLKRATE's bit 0 set the 8502 runs two cycles in each 1 MHz cycle but the VIC-IIe's
  five refresh cycles a line, the VIC-IIe never takes the bus (`VicII.ReleasesBus`: BA stays high), and a first-half
  access to a chip the 1 MHz clock drives is stretched to the cycle's end (the guide's chapter 16, "2 MHz
  operation", "System clock control" and "Clock stretching"). The chips that stretch are the VIC-IIe, the SID, the
  CIAs and I/O 1 and 2. The VDC doesn't, as *Mapping*'s `$D030` says it keeps up at 2 MHz, though the guide lists it
  in the PLA's I/O group; leaving out the MMU and the colour RAM is inferred. MAME can't settle any of the three (D1h):
  it doesn't model the stretching, and its FAST timing is not the chip's.
  `C128ClockTests` checks the cycle counts on a test kernal; `FastAndSlowSwitchTheClock` types `FAST` and `SLOW`.
- **D1f, function ROMs** (built): `C128Bus.InsertFunctionRom` fills the internal socket (32K) or the expansion port's
  (16K for the low space at `$8000`, or 32K for both), where the configuration register's bits 2-5 select them. The
  kernal's POLL logs a ROM's ID by its `CBM` key and starts ID 1 at once, and the kernal's PHOENIX, which BASIC's cold
  start calls, calls every logged ROM, including an auto-starter that returned (the guide's POLL: "as will any
  auto-starters that RTS") (`AnAutoStartFunctionRomRunsAtPowerOn`, `BasicCallsAFunctionRomThroughPhoenix`). The ROMs
  show the physical address table at `$0AC1-$0AC4` as internal high, internal low, external high, external low, unlike
  *Mapping*'s `$0AC1` entry. A 64 cartridge's EXROM and GAME lines are D2's.
- **D1g, the VDC's scrolling and pixel modes** (built): `C128Vdc.Render` draws R24(4-0)'s vertical and R25(3-0)'s
  horizontal smooth scrolling, pixel double width (R25 bit 4), semigraphics (R25 bit 5) and R22(3-0)'s shown pixels. The
  guide gives horizontal scrolling twice: chapter 10's text counts R25(3-0) up from 0, and the register reference counts
  it down from R22(7-4), with a table of R22(3-0) values. The guide's table of R25 values per chip ($40 for the
  8563-R7A, $47 for the R8 and R9) suggests the first is the R7A's (version 0) and the second the later chips', so the
  renderer follows the status register's version; that is inferred, and here the other chip's value moves every line 7
  pixels, more than the edge trouble the guide's note on the two chips describes. `C128VdcDisplayTests` checks scrolling
  on both versions, shown pixels, semigraphics and double width without dumps.
- **D1h, MAME's traces** (built): `C128OracleTests` runs MAME 0.289's `c128` as a separate program, with
  `tools/C128Oracle.lua` tracing its Z80 or 8502, and compares the traces with `C128Machine`'s for both ROM years. The
  Z80's start-up, from `$0000` to the hand-over at `$FFEB`, matches instruction for instruction and cycle for cycle (161
  instructions). The 8502's, from `$1100` through the kernal and BASIC to `READY.` and the wait for a key, matches
  instruction for instruction with the same registers on both screens, about 480,000 instructions on the 80-column
  screen and 440,000 on the 40. The comparison leaves out what MAME models otherwise (the class's remarks list each):
  its VIC-IIe takes no bad-line cycles, so the 8502's cycles diverge once the screen is on (its trace compares only
  instructions and registers, never cycles) and the kernal's raster wait loops differently; its 8563 has its own frame
  and block timing, so the kernal's waits for the VDC and the VBLANK bit and zero flag the status leaves are not
  compared; its 6526 starts a one-shot timer on a high-byte write (as the 64's oracle found); its colour RAM reads a
  high nibble of 0, where `C128Bus` reads `$F` (the 64 reads the VIC-II's last fetch there; which the 128 does is open);
  and it reads the configuration register's bit 7 as 1 whatever was written, which the script's memory taps undo, since
  the documents give the register as read and write. What MAME showed that the documents don't say: it starts with the
  40/80 key down, and its RAM powers up as 64 bytes of `$00` and 64 of `$FF` in turn (the kernal's check for `CBM` at
  bank 1's `$FFF5`-`$FFF7` reads `$FFF7` before writing it). What it can't settle: MAME runs the Z80 at a flat 4 MHz
  with no wait states, and its 8502's FAST mode doesn't keep the chip's time (a 400-cycle loop reads about 21 counts on
  CIA 1's timer at 2 MHz, where 200 are expected), so the Z80's clock and which chips stretch at 2 MHz stay as D1b
  and D1e inferred them (for D4, schematic 310378 shows the Z80's WAIT pulled up, so no wait states).

What D1 needs as a whole:

- `C128Machine`, `C128Bus`: the 8502 at 1 and 2 MHz, the MMU and 8721 PLA, both RAM banks and common RAM, the page
  pointers, and the internal and external function ROM sockets.
- `VicIIe` (the VIC-II with its extra lines), the shared SID and CIAs, and the extended keyboard.
- `Vdc8563` with 16 KB (64 KB as an option): its registers, the 80-column text and attributes, block copy and fill,
  the cursor and smooth scrolling, and bitmaps. The machine has two screens; the display view and the Desktop show
  either, and the 40/80 key picks which BASIC uses.
- **Done when** BASIC 7.0 reaches `READY.` with 122,365 bytes free on both screens, `FAST` and `SLOW` work, traces
  match MAME's `c128` from power-on, and the 64's chip tests pass on the 128's VIC-IIe.

#### D2. C64 mode

- `GO 64`, and the Commodore key held at reset, through the MMU into the 64's map and the 251913-01 ROMs.
- **Done when** C64 mode runs what C2 ran.

Built in steps:

- **D2a, the map and the ways in** (built): while the MCR's bit 6 is set, `C128Bus` decodes the 8502's map with the
  64's PLA rules (`C64Pla`) from the port's LORAM, HIRAM and CHAREN and the expansion port's GAME and EXROM, with
  251913-01 as BASIC (`$A000`) and the kernal (`$E000`) and the character ROM's 64 set (the guide's chapter 16, "C64
  mode"). The MMU leaves `$D500` and `$FF00` (chapter 13, figure 13-7); the VDC and the VIC-IIe's `$D02F` and `$D030`
  stay (*Mapping*'s appendix E). The VIC-IIe sees the character ROM only in its banks at `$0000` and `$8000`, and the
  colour RAM has one bank (chapter 8). RAM is bank 0's with no common RAM (chapter 13, the RCR) and no page
  relocation; that the CR's bank bit is ignored too is inferred, for the oracle to check. A 64 cartridge
  (`C128Bus.InsertCartridge`, the 64's `C64Cartridge`) drives GAME and EXROM into the MCR, maps at ROML and ROMH in
  C64 mode, and answers at I/O 1 and 2 in both modes. `C128C64ModeTests`: `GO 64`, the Commodore key at reset (both
  ROM years) and an 8K cartridge each reach the 64's BASIC or the cartridge; 251913-01 is byte for byte the 64's
  901226-01 and 901227-03, so the tests that start in C64 mode run on the SDK's build without the dumps.
- **D2b, the Datasette and the freeze button** (built): `C128Bus.Cassette`, the shared `CommodoreDatasette`, in both
  modes as on the 64: the port's bit 3 writes, bit 4 reads low while a key is down and the motor runs while bit 5
  drives low (*Mapping*'s `$01`), and the read line is CIA 1's FLAG (*Mapping*'s CIA 1 entry). Whether an input bit
  5 runs the motor, as the 64's driver does, is left open, as both kernals make it an output. `FreezeCartridge` pulls
  a freezer's NMI and maps it in Ultimax at the NMI vector fetch, as on the 64. `C128TapeTests` saves and loads a
  program in each mode; `AFreezerTakesTheNmi` checks the freeze.
- **D2c, a 1541 on the serial bus** (built): `C128Machine.AddDisk` and `RemoveDisk` put the 64's `Cbm1541` on the
  128's serial bus, run against the 128's 1 MHz cycle as `C64Machine` runs its drives, and the reset line resets
  them. Each mode's kernal drives it as a slow serial drive (the guide's chapter 16); in C128 mode BASIC's start-up
  looks for a boot disk in device 8 first (chapter 13, PHOENIX and BOOT CALL). At 2 MHz the 8502 reaches the slow
  serial lines through CIA 2, whose access lands at the cycle's end either way, and the 128 kernal's serial routines
  drop to 1 MHz anyway (*Mapping*'s `$E38C` and `$E573`).
  `C128DiskTests` formats a disk, saves, loads and runs a program in each mode.
- **D2d, MAME's lists in C64 mode** (built): `C128MameMediaTests` runs a sample of what C2 ran on the 64 from the plans
  repository's `c64-media` (MAME's `c64_flop` and `c64_cart` lists, the ones C2 used): two plain loads, the Second
  Reality demo's fast loader, which runs code in the drive's RAM and times its own serial transfers, and a cartridge of
  each of six kinds (Ultimax, 8K, Magic Desk, Fun Play, System 3 and Action Replay), which start C64 mode through the
  128's kernal. The 1571 and its fast serial bus are D3's.

#### D3. The 1571 and the fast serial bus

- `Cbm1571`: the 6502, two VIAs, the CIA's fast serial port, the WD1770 (a variant of the shared Western Digital
  controller), double-sided GCR and MFM, and the 1541 mode.
- `.d71` images, and MFM images for CP/M disks.
- **Done when** burst loads work in C128 mode, the drive runs as a 1541 for C64 mode and the VIC-20, and traces match
  MAME's `c1571`.

References: the plans repository's `RetroCore/assets/docs/c1571` (the 1571 service manual 314002-04 with the 310420
board's schematic, Abacus's *1571 Internals*, the 1571 User's Guide and the WD177X-00 data sheet), with the 128
guide's chapter 16 for the computer's side of the fast bus. D3 is built in four steps (D3d in two parts):

- **D3a, the board in the 1541 mode** (built): `Cbm1571` and `Cbm1571Roms` (310654-03 or -05) on the map the 64H157
  decodes (`Cbm1571Bus`): RAM, VIA 1 and 2, the WD1770 (the shared `WesternDigitalFloppyDiskController`, with no disk
  yet), the CIA and the 32K ROM. VIA 1's port A reads the track 0 sensor and BYTE READY, and PA5, the mode, high runs
  the processor, VIAs and CIA at 2 MHz. `ISerialDrive` lets `C128Machine` hold 1541s and 1571s alike. `Cbm1571Tests`:
  the map, DOS 3.0's version message, and a format, save and load in each of the 128's modes, the drive staying in the
  1541 mode (D3b replaced the C128-mode test). PA6, which the DOS also makes an output, is open.
- **D3b, the fast serial bus** (built): the CIA's SP and CNT on DATA and SRQ through VIA 1's PA1 in the drive, and CIA
  1's through the MMU's FSDIR in the 128 (`C128Bus.UpdateFastSerial`, input direction off in C64 mode); after the 128's
  fast byte the DOS turns to the 1571 mode (seen in the tests; *1571 Internals* 5.2.5 says only `U0>M1` selects it,
  which the 128 sends at reset: not checked), and burst loads work in C128 mode (a 19-block file took 6.65 million
  cycles against the 1541's 16.55 million when measured; the test asks for under half). The 40-pin gate array's TED
  input, whose low level clears the BYTE line in the 2 MHz mode (the service manual's pin list), is modelled as VIA 1's
  PA7 held low from BYTE's fall until the processor next reaches VIA 2 (inferred from DOS 3.0's loops at `$9B73` and
  `$9D76`). The 6526 now keeps each bit on SP from CNT's fall to the next fall and holds the last bit after the byte
  (the data sheet), which the fast bus's receiver, shifting on the rise, needs. The drive selects a side; formatting in
  the 1571 mode, which writes both sides, waited for D3c. CIA 1's FLAG, which the guide's map also names the SRQ input,
  still follows only the tape: with SRQ on it the boot's fast byte sets FLAG where MAME's trace does not
  (`C128OracleTests`), an open question for the oracle.
- **D3c, the second side** (built): `CommodoreDisk.Back` is a disk's second side, which any disk has (blank, and not
  a change, until written; its changes and write protection are the disk's), and VIA 1's PA2 picks it as the
  mechanism's surface. `GcrLayout` names side 1's tracks 36-70 in its headers (the 1571 User's Guide, appendix C).
  `D71Format` (1,366 sectors, optional error table) and G71 (`G64Format`, signed `GCR-1571`, half-tracks 85-168 the
  second side) follow the VICE manual (3.9's `doc/vice.pdf`, 17.3.2 and 17.7, read from archive.org's copy of the
  Windows build; VICE's code not read). Single-sided images list a written second side as a loss. The 1571 takes D64,
  D71, G64 and G71 and saves G71 first. `Cbm1571Tests`: the 1571 mode formats both sides of a blank disk (BAM byte 3
  `$80`, track 53's map), saves it as a D71 and loads it in another 128.
- **D3d, MFM and the traces**, in two parts:
  - **D3d-1, the traces** (built): `C128DiskOracleTests.PowerOnMatchesMame` traces the 1571's 6502 against MAME's
    `c1571` on its `c128` from power-on for three seconds, through the DOS's tests, the 128's start-up and its fast byte
    into the 1571 mode, compared as `Vic20DiskOracleTests` compares the 1541's; it matches with the head started at
    half-track 2, where MAME's DOS finds it off track 0. `Cbm1571` calls `ProcessorCycled` after each of its processor's
    cycles, two a microsecond in the 1571 mode, for the trace. A directory read is not compared: on MAME the DOS's first
    jobs after the motor starts end with `$03` (no sync) and are retried, where ours succeed at once after the same
    instructions, MAME's mechanism not yet giving flux; no document here gives the 1571 motor's start time.
  - **D3d-2, MFM** (built): `Cbm1571.InsertFloppy` puts a `FloppyDisk` (the shared MFM sector model, read from a Kaypro
    `.img`, IMD, DMK and the like) in an empty drive; a GCR disk put in takes it out. The WD1770's stepper lines are not
    wired (*1571 Internals* 5.2.3), so it reads the head where VIA 2's stepper put it (half-track position / 2), on the
    side PA2 picks, while VIA 2's motor runs; the index sensor's pulse (a hole of 4 ms of the 200 ms turn, assumed)
    reaches it from the mechanism with either kind of disk in, and its DDEN is grounded, so it is always MFM. The
    controller gains `wd1770`: busy is set at once and the command starts after the data sheet's 24 µs (MFM) sync delay,
    which DOS 3.0's wait for busy at `$8859` needs; a command it refuses (a write to a protected disk) also shows busy
    for that delay. Its settling delay is the WD1770's 30 ms. `Cbm1571Tests`, through BASIC and the USER 0 commands
    (*1571 Internals* 3.1.4, 4.2.3): a Kaypro II disk's next header and a sector read into the drive's buffer, a Kaypro
    4 disk's second side, a sector written, a write to a protected disk refused, an MFM read of a GCR disk ended by the
    index, and three IBM System 34 tracks formatted on a blank disk. Left open: the WD1770's status bit 7 (motor on),
    its spin-up sequence, bit 5 as spin-up done (it shows the WD179x's head loaded) and its track 0 input, which DOS 3.0
    has not needed; choosing MFM image files for the 1571 waits for the 128's debugger (D6), which must also keep an MFM
    disk that a GCR disk put in takes out (the drive hands it to no one). The 128's own CP/M disks (MAME's `c128_flop`
    `cpm` set) are GCR D64 and D71 images, which D3c reads.

#### D4. CP/M mode

- The Z80 on the 128's bus, its timing, its I/O map, the MMU's Z80 view, and the BIOS in the kernal chip.
- **Done when** CP/M 3.0 from `c128_flop` boots on a 1571 and runs its utilities in 40 and 80 columns.
- D4 (`C128CpmTests`): the Z80's INT is the system IRQ (schematic 310378, sheet 1), and the tests type into CP/M
  through it; its WAIT is pulled up, so there are no wait states, only the 2 MHz clock of AEC's low halves. Its memory
  cycles at `$1000-$13FF` reach the colour RAM while the configuration register selects I/O (inferred: the BIOS
  writes the 40-column attributes there with `LD` under `$3E` and keeps its key tables in bank 0's RAM there under
  `$3F`). The 8 DEC 85 system disk boots in 40 and 80 columns, `DIR` and `HELP` run, and `SHOW` runs from the
  utilities disk. CP/M's 80-column screen is ASCII, its 40-column one the lower-case set.

#### D5. ROM sources

- BASIC 7.0, the kernal and screen editor, the monitor, the Z80 BIOS and the character ROM, for both revisions. This
  is about 48 KB, the largest set yet, so it is staged by chip, with a review after each.
- The 1571's DOS (310654-03 and -05, 32 KB), as the 1541's was, sharing its GCR and file code where the bytes agree.
- **Done when** each chip is byte-identical in both revisions and the 128 and 1571 boot from the SDK's builds.

**D5 started 2026-12-18**, by chip, smallest first; see [the conversion log](../conversions/C128.md).

- D5a, **built**: the character ROM, `C128/CharacterGenerator.asm` over the 64's source with a `C128` switch,
  byte-identical to 390059-01 (`C128RomSourceTests`).
- D5b, **built**: the Z80 BIOS, `C128/Z80Bios.asm`, `$D000-$DFFF` of 318020 (the same in -03 and -05), with the 8502's
  boot code (BIOS02) as 6502 code under `.logicalorg`, byte-identical to both (`C128RomSourceTests`).
- D5c, **built**: the monitor, `C128/MachineLanguageMonitor.asm`, `$B000-$BFFF` of 318019 with `REVISION` 2 or 4,
  named from *Mapping the Commodore 128*, byte-identical to both (`C128RomSourceTests`).
- D5d, **built**: the screen editor, `C128/ScreenEditor.asm`, `$C000-$CFFF` of 318020 with `REVISION` 3 or 5 (-05's
  patches at `$CF00` and `$CF80`), byte-identical to both (`C128RomSourceTests`).
- D5e, **built**: the kernal, `C128/Kernal.asm`, `$E000-$FFFF` of 318020 with `REVISION` 3 or 5 (-05's patches at
  `$FC40`), named from Commodore's listing, byte-identical to both (`C128RomSourceTests`).
- D5f, **built**: BASIC 7.0, `C128/Basic7.asm` and its nine parts, `$4000-$AFFF` of 318018 and 318019 with `REVISION` 2
  or 4 (-04's patches at `$7E82` and `$AA6E`), named from Commodore's listing, byte-identical to both
  (`C128RomSourceTests`).
- D5g, **built**: the 1571's DOS 3.0, `Serial/Dos1571.asm` and its fourteen parts, all of 310654 with `REVISION` 3 or 5
  (-05's patches at `$AA3F` and `$C038`), named from Commodore's listing, byte-identical to both (`C128RomSourceTests`).
- D5h, **built**: `C128SdkModules.BuildRoms` puts the builds together as the chips of either year (with C64 mode's
  251913-01 from the 64's sources) and `BuildDriveRoms` as 310654. The 128 boots from them to `READY.` and a 1571 on
  either revision answers with message 73 (`C128RomSourceTests`); without the dumps the 128's and 1571's tests run on
  these builds. The 1571's upper half is not shared with the 1541's source: its hooks run through most routines (open
  in the conversion log).

**D5 done 2026-12-19.**

#### D6. The debugger and clients

- `C128DebugTarget` (machine `c128`): both processors as threads, with the Z80 and CP/M programs at source level as
  the SoftCard has them, the MMU's configuration on each memory area, and the VDC's registers and RAM.
- The dialect's BASIC 7.0, BASIC debugging, the extension, Start Machine, the key bar (40/80, ESC, ALT, HELP), both
  screens in the display, the Desktop, `docs/C128.md` and DAP scripts.
- **Done when** a breakpoint in BASIC 7.0, one on a BASIC line, one in the kernal in C64 mode and one in a CP/M
  program all stop, and the DAP scripts pass.
- D6a, **built**: `C128DebugTarget` (machine `c128`) with the 8502's thread. `C128Machine.StepCycle` runs one of the
  8502's cycles, so at 2 MHz the debugger sees each opcode fetch, or while the Z80 has the bus a 1 MHz cycle in which
  the 8502 runs none. `C128Bus.Area` names what the MMU and the PLA map at each address (`C128MemoryArea`: RAM bank 0
  or 1 through common RAM and page relocation, BASIC, the kernal's ROM, the character ROM, the function ROMs, C64
  mode's ROMs, each chip), and the banks `ram0`, `ram1`, `basic`, `kernal`, `char`, `function`, `expansion`,
  `basic64`, `kernal64`, `vdc` (the VDC's RAM) and `io` follow it. The Chips scope adds the MMU's and the VDC's
  registers to the 64's chips (`CommodoreChipViews`, shared with the 64). A launch, on the dumps or the SDK's build
  (`romYear` 1985 or 1986, `display` 40 or 80), runs the Z80's start-up and stops at the 8502's first instruction;
  through the debug adapter a breakpoint on the kernal's START stops (`C128DebugTargetTests`). Next: D6b, the Z80's
  thread and the drives.
- D6b, **built**: the Z80's thread (`C128Z80DebugProcessor`, after the 8502's), which the session steps while the
  MCR gives the Z80 the bus. `C128Machine.StepCycle` now runs one of the Z80's T-states there (two a 1 MHz cycle), so
  the debugger sees each of its opcode fetches; the Z80 stops in the T-state that hands the 8502 the bus, and finishes
  that instruction when it next has it. The bank `z80` is the Z80's memory, the BIOS ROM at `$0000-$0FFF` of bank 0
  and the colour RAM at `$1000-$13FF` while the I/O is mapped, else the 8502's map without its port. A `.cpu Z80`
  source launches on the Z80's thread (at `$3000` unless `loadAddress` says otherwise), which takes the bus from the
  8502. The launch connects drives as the 64's does (`disks`, `diskUnits`, and `diskModel` 1571, the default, or
  1541), on MAME's sets or the SDK's builds, and takes a `cassette`; `retro/hardware` adds (`add1571`, `add1541`) and
  removes them, though the clients' Add Card offers no drive for the 128 until D6's client work. Through
  the debug adapter a breakpoint in a Z80 program stops with its call stack, and one at `z80:0x0005` stops when CP/M,
  booted from its disk in a 1571, calls BDOS (`C128DebugTargetTests`). Next: D6c, BASIC 7.0.
- D6c-1, **built**: the ROMs' sources in the debugger. Each part whose SDK build for the launch's year is the
  machine's chip, dumps included, debugs against its source while the MMU maps the chip: `Basic7.asm` and
  `MachineLanguageMonitor.asm` in BASIC's ROM, `ScreenEditor.asm` and `Kernal.asm` in the kernal's, `Z80Bios.asm` on
  the Z80's thread where it reads the BIOS (its own area, `C128Z80MemoryArea.Bios`), and in C64 mode the 64's
  `Basic.asm` and `Kernal.asm` for its third kernal. Through the debug adapter a breakpoint on BASIC 7.0's cold start
  and one on the 64's kernal's reset, after a program calls C64MODE, stop (`C128DebugTargetTests`). Next: D6c-2, the
  BASIC 7.0 dialect and breakpoints on BASIC lines.
- D6c-2a, **built**: the BASIC 7.0 dialect, `basic7` (`BasicDialect.Basic7`). It has BASIC 2's words and its own
  from `$CC` to `$FD`, and stores the rest as two bytes: `$CE` and a function's token, `$FE` and a statement's.
  `CRUNCH` searches those first, as the ROM's does. Programs lie in bank 0 from `$1C01` to `TEXT_TOP`, with the
  variables in bank 1. Every word has hover help. The ROM's `CRUNCH`, run on a booted 128, stores what the
  library tokenizes (`Basic7DialectTests`).
- D6c-2b, **built**: the 128's BASIC thread in C128 mode, from the SDK's `Basic7.asm` when it builds the machine's
  ROM. Statements start at `XEQCM`; errors stop where `NERROR` records them (READY passes `ERROR` too), handled when a
  TRAP is set; GOSUBs and FOR loops come from BASIC's own stack, from `TOS` to `STKBOT`, past DO entries; variables,
  arrays and strings are read from RAM bank 1 (`IBasicMemory.ReadBank`). `tools/Test-C128BasicDap.mjs` runs a file
  on both years' ROMs: entry, steps, a breakpoint in a GOSUB inside FOR and DO, variables, an error, a trapped one, and
  one hit per pass despite the IRQ. C64 mode has no BASIC thread yet. Next: D6d, the clients.
- D6d split: D6d-1 the VS Code extension; D6d-2 the VDC's 80-column screen as a second display, in the panel and the
  Desktop; D6d-3 `docs/C128.md` and a machine-level DAP script. The Desktop's catalog entry came with D6d-1, as the
  tests that keep the catalogs in step require.
- D6d-1, **built**: the extension's `c128` entry (ROM year, display, drive model and sound), its launch schema
  (`romYear`, `display`, the 1571 in `diskModel`, and the 128 in the shared options' descriptions) and two launch
  configurations, Start Machine for a source, a `.prg`, a `.basic7.bas`, a disk (`.d64`, `.g64`, `.d71`, `.g71`) or a
  tape, the `retrocore-basic7` language with a grammar generated from BASIC 7.0's words in CRUNCH's order, Add Card's
  1571 and 1541, and the display's key bar (ESC, ALT, HELP, Line Feed, No Scroll, Caps Lock and 40/80 among the 64's
  keys, with codes up to 285) and keys (Tab is the 128's TAB). A `.prg` loads as BASIC's LOAD does
  (`C128DebugTarget.LoadPrg`): one saved from `$1C01` (or `$4001`, with a graphics screen) goes where BASIC's program starts, linked again, with TEXT_TOP
  after it, and RUN typed. The Desktop has the same machine (its choices, media, key bar and keys, the 1571 and 1541
  cards), and a project may target `c128` with the `bare` environment (no `machine.inc` yet).
- D6d-2, **built**: the VDC is the 128's second display (`C128VdcDisplay`, id `vdc`, 640x200 from the VDC's RGBI
  dots: a gun two-thirds lit by its line, intensity adding the rest, so RGBI 1100 is the System Guide's dark yellow).
  A launch with `display: "80"` gives frames `startDisplay: "vdc"`, which the panel and the Desktop show first; their
  Display button switches displays, keeping each one's newest pixels (as the extension's `PictureCache` does for a new
  panel), and a monitor choice (`ShowOn`) reaches every display that offers it. Snapshots and text reads use
  `IDebugTarget.StartDisplay`. Until the VDC is programmed its picture is a blank 640x200. The VDC's text rows are
  screen codes as BASIC writes them; CP/M's ASCII screen reads as them too (`C128Vdc.ReadTextScreen(ascii: true)` is
  not chosen automatically yet; fixed by the follow-up below).
- D6d-3, **built**: [`docs/C128.md`](../C128.md), and `tools/Test-C128Dap.mjs` in CI: READY with the VDC as a
  second display, a breakpoint on the kernal source's `IRQ`, a launch on 80 columns whose text reads follow the VDC, a
  breakpoint at `kernal64:0xEA31` after GO64, and, where MAME's `c128_flop` list is cached, one at CP/M's BDOS entry
  (`z80:0x0005`). With `Test-C128BasicDap.mjs`'s BASIC line breakpoints and
  `C128DebugTargetTests.BreakpointsInTheRomSourcesStop`'s BASIC 7.0 ROM breakpoint, D6's done criteria are met, the
  CP/M one where the media is cached (not in CI; `C128DebugTargetTests.BreakpointInCpmStops` stops at BDOS with it locally).
- D6 follow-up, **built**: text reads follow what the screens draw. The VDC reads each cell's glyph from its RAM
  against the character ROM's 128 sets (`C128Vdc.KnowGlyphs`), so CP/M's ASCII-ordered font and BASIC's lower case
  read as text without knowing which program wrote the screen (`C128CpmTests` finds CP/M's mixed-case banners on both
  screens); a glyph that isn't the ROM's (a redefined one, or before a font is loaded) reads as a space. The 40-column
  screen reads in the lower-case set when the VIC-IIe's character base is the ROM's lower-case half (`$1800`), as
  after `CHR$(14)` and in CP/M; a font in RAM or a cartridge (DEAD TEST's) still reads as screen codes of the
  upper-case set. `C128MachineTests.LowerCaseReadsAsLowerCase` covers both screens.
- D6 follow-up, **built**: a 128 whose drive holds a .d71 or .g71 put in after it started keeps its 1571. Changing
  `diskModel` to 1541 while the machine was off used to put the disk the machine started with back in its place,
  silently, in both clients. Both now refuse the change, as they refuse one for a machine that starts with such a
  disk: the Desktop from the drives' formats (`MachineCatalog.Refusal`'s `mediaFormats`,
  `DesktopMachineFileTests.ADoubleSidedDiskPutInKeepsThe1571`), the extension from the machine file's or saved
  machine's media (`holdsDoubleSidedDisk`, the editor tests' off-machine 128). Both tests fail without the fix.
- D6 follow-up, **built**: a source-line breakpoint in the Z80 BIOS through the debug adapter. `Test-C128Dap.mjs` sets
  one on `START` in `C128/Z80Bios.asm`, resets the machine (`retro/reset`), and stops on the **C128 Z80** thread at
  that line, then runs on to the READY prompt, on a screen the reset cleared.
- D6 follow-up, **built**: the BASIC thread in C64 mode. After GO64 it follows the 64's BASIC, as `C64DebugTarget`
  does: `C128DebugTarget.Basic64.cs` assembles `C64/Basic.asm` for kernal revision 3 (251913-01's) once, for both the
  thread's addresses and C64 mode's source modules, and each BASIC member follows the MMU's mode (GONE, ERRTAB, the
  8502's stack for GOSUB and FOR, STKINI's prompt). `C128DebugTargetTests.C64ModeFollowsTheSixtyFoursBasic` and the end
  of `Test-C128BasicDap.mjs` (an error inside a GOSUB, with both frames) cover it.

## Performance

The 64 with a 1541 runs two 6502s, the VIC-II and the SID every cycle; the 128 adds the VDC. Each must run well over
real time in the Debug host and the Desktop. Each machine's first phase measures it, and the chips are written for
speed from the start (the VIC-II by line and cycle tables, the SID by whole samples where it can) rather than
optimized later. The 6502 core is not expected to change. If it does, the change follows the
[PGO maintenance checklist](../../.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance). The
Desktop's profile trains Apple II workloads only; the debugger and clients phases decide whether a Commodore workload
joins it, and state the decision.

## Later

- A closer model of the 6581's filter distortion, and the 8580's.
- The 1581, the 64C (8580 SID, 251913-01's combined ROM), the SX-64, the VIC-1001, the 128D and 128DCR.
- The 1700/1750 RAM expansion units, the 1351 mouse, a light pen for the host to point (the VIC-II's latch is built),
  printers on the serial bus, RS-232 on the user port, and the CIA's PC handshake pin for user-port parallel cables.
- [Disk speed](MediaSpeed.md) support for verified standard operations.

## Not planned

- The Plus/4 and 16 (the TED chip), the CBM-II, the 65 and the 64DTV.
- Third-party ROMs such as JiffyDOS.
