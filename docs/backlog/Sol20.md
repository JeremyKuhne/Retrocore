# Backlog: the Processor Technology Sol-20 and Sol-10

Status: **phases 0 to 8 complete, 2026-12-30.** The [SOLOS source](#rom-sources) is built and shipped in the
packaged SDK for dump-free launches, the `sol20` and `sol10` SDK targets build CUTS `.wav` tapes in the `solos`
environment and run from F5, all [questions for phase 0](#questions-for-phase-0) are answered, `SolMachine` (Sol-20
and Sol-10) has its board, serial and parallel ports, and CUTS cassette interface tested, `.ENT` and `.SVT` text tapes
are supported and tested across the full TOSEC corpus, `SolDebugTarget`, the VS Code extension, Start Machine, the
Desktop (with both 85-key and 70-key keyboards), and [docs/Sol.md](../Sol.md) are complete, the single-density
North Star MDS-A controller runs on the Sol-20 (booting CP/M 2.2, SOLGAMES, and North Star DOS/BASIC via `EXEC E900`
with save-back), the double-density North Star MDS-A-D controller runs on the Sol-20 (four drives, 512-byte DD and
256-byte SD sectors, booting CP/M 2.23DQ via `EXEC E800` with save-back), and the Helios II 8-inch PerSci 270
controller (`$F0`–`$F7`, `HOLD` DMA, `HELIOS raw` codec) boots PTDOS 1.5 via `BOOTLOAD`.
Jeremy asked for a plan for both models, with the Sol-20 as the primary machine. The [proposed decisions](#proposed-decisions)
stand as updated below.

The Sol is an 8080A computer of 1977: a main board, the Sol-PC, in a walnut-sided case with its keyboard. The board has
everything a small computer or a terminal needs: a 64 by 16 display, a cassette interface, a serial and a parallel
port, 1 KB of memory, and a plug-in "personality module" ROM. The two machines are the same board in different cases:

| | Sol-20 | Sol-10 |
| --- | --- | --- |
| What it was for | A computer | A "smart" terminal, "because of limited memory" [7] |
| S-100 slots | Five, on a backplane [1 I-3] | None [1 preface] |
| Memory | The board's 1 KB, and what its cards add | The board's 1 KB |
| Keyboard | 85 keys [1 I-2], with the arithmetic pad [7] | 70 keys; the pad an option [7] |
| Power and cooling | The larger supply, and a fan | A lighter supply [1 preface]; the price list gives only the Sol-20 a fan [9] |
| History | Sold until the company closed in 1979 | Listed in 1977, discontinued by the February 1978 printing of the manual [1 preface] |

So the Sol-10 is the Sol-20 with its slots taken out, and comes nearly free with it. The board on its own, the Sol-PC,
is not a third machine: it is a Sol-10 without a case. Sol Systems I to IV were Sol-20s sold with memory and a
monitor, the first two with a recorder and the last two with disks.

The goal is the same level of support as the other machines': the Sol at its own clock and field rate, tapes and disks
that save, the debugger, the extension, Start Machine and the Desktop, a guide, and Retrocore projects.

## The hardware

From the *Sol Systems Manual* [1] unless it says; the roman numerals are its sections and pages.

| Part | What it does | What Retrocore has |
| --- | --- | --- |
| CPU | An 8080A. The 14.31818 MHz dot clock is divided by 7 (2.045 MHz, the standard), 6 (2.386) or 5 (2.864) by jumper (VIII-8 to 11) | `Retrocore.Cpu.I8080` |
| Wait states | One on each access to the board's own memory page, `$C000-$CFFF`, and on each input or output (VIII-16) | The core's READY line, `I8080Signals.Wait` |
| Memory | Personality module at `$C000-$C7FF`, system RAM at `$C800-$CBFF`, display RAM at `$CC00-$CFFF`. Everything else is the S-100 bus's | New |
| Start | The first four fetches after a reset read the module at page 0, with PHANTOM holding off the card there, so its first jump reaches the module: `$C1AF` in SOLOS (VIII-12, 15). S1-1, or UPPER CASE and REPEAT together, restarts | New |
| Display | 64 by 16 cells of 9 by 13 dots; 918 dots a line, 260 lines, 59.99 fields a second. Bit 7 of a character is its cursor. Switches choose polarity, the cursor (solid, blinking or none) and blank control characters. Port `$FE` sets the first display RAM row and the first row shown, which makes scrolling a register write | New. The character patterns, 6574 and 6575, are printed in Figures 8-5 and 8-6 |
| Display conflicts | The CPU always wins the display RAM; the display blanks the character it was about to fetch | New |
| Scroll timer | Writing `$FE` starts a 250 ms one-shot, read back at bit 0 (VIII-33): 1 while it runs, by the schematic (X-17) | New |
| Keyboard | Encoded on its own board, at `$FC`; every key's code is in Table 7-4 (VII-18 to 21). Lights for SHIFT LOCK, UPPER CASE and LOCAL | New |
| Serial port | A UART at `$F8` and `$F9`, 75 to 9600 baud, RS-232 and 20 mA loop, with parity, length and stop bits on switches. The keyboard's LOCAL and BREAK act on the line in hardware | `Uart6402` (with framing/parity errors and break reception) and `SerialTerminal` |
| Parallel port | Eight bits each way at `$FD`, with handshakes in `$FA` | New |
| Cassette | A second UART at `$FA` and `$FB`. At 1200 baud a 1 is a cycle of 1200 Hz and a 0 half a cycle of 600 Hz; at 300 baud, eight cycles of 2400 Hz and four of 1200 Hz, the Kansas City standard [4]. Two recorders' motors, one audio path | The WAV player and tape slots; the modem is new |
| Interrupts | None on the board; the vectored interrupt lines are the S-100 cards' | Not needed at first: the core has no three-byte `CALL` acknowledge |

**Ports.** From Table 8-1 and the equates of the SOLOS listing (section IX):

| Port | Read | Write |
| --- | --- | --- |
| `$F8` | Serial status: 0 carrier detect, 1 data set ready, 2 parity error, 3 framing error, 4 overrun, 5 clear to send, 6 data ready, 7 transmitter empty. The three modem lines read 0 when true (VIII-22), the rest 1 when true | 4 request to send |
| `$F9` | Serial data | Serial data |
| `$FA` | 0 key ready, 1 parallel input ready, 2 parallel device ready (these three low when true), 3 tape framing error, 4 tape overrun, 6 tape data ready, 7 tape transmitter empty | 3 parallel input enable, 4 parallel unit select, 5 tape speed (1 for 300 baud), 6 recorder 2's motor, 7 recorder 1's motor |
| `$FB` | Tape data | Tape data |
| `$FC` | Keyboard data | |
| `$FD` | Parallel data | Parallel data |
| `$FE` | 0 scroll timer running, 1 the character counter's high bit, a position across the line (X-17) | 0-3 first display RAM row, 4-7 first row shown |
| `$FF` | The sense switches, S2 (closed is 0) | |

**SOLOS tapes.** A leader of at least ten zeros and a one, then a 16-byte header (a five-character name, a zero, the
type, size, load address, start address and three spares) with a check byte, then blocks of up to 256 bytes, each with
its own check byte [1 IX, listing pages 15 to 19]. SOLOS itself reads and writes them, so the machine needs only the
bytes and the tones.

**Personality modules.** The ROM is 2 KB at most, and decides what kind of machine a Sol is:

| Module | What it is | Dump |
| --- | --- | --- |
| SOLOS | The standard: a monitor with cassette files. 1.3 is listed in full in the manual | Good: the TOSEC text [10] converts to the bytes of the set MAME marks good |
| CONSOL | 1 KB, without SOLOS's file commands; the low-priced module | 1,019 bytes in [11]. With five zeros after them they are MAME's dump, which it marks bad |
| BOOTLOAD | SOLOS with its `TERM` command replaced by a Helios II bootstrap [1 I-3] | In [11]: SOLOS but for the command's name, its code and the last byte. MAME marks the same bytes bad, but a note at deramp.com, in the folder's `README.txt`, says a rebuilt source gives them exactly |
| SOLED | An editing terminal | None in hand |
| DPMON | Micro Complex's monitor, of 1981 [2] | In [11]; MAME marks the same bytes bad |

## The disk systems

Processor Technology's own disk was the Helios II, but many owners used other makers' S-100 controllers. The users'
group's newsletters [9] name North Star far more than any other maker's but Helios's.

| | North Star MDS-A | Helios II |
| --- | --- | --- |
| Drive | 5.25-inch, 35 tracks of 10 hard sectors of 256 bytes, one side, single density [5] | An 8-inch PerSci 270, which holds two diskettes of up to 384,000 bytes [8]; 16 sectors a track, which blocks of up to 4,095 bytes span, on 32-hole diskettes [12 7.4, 7.11.1] |
| Controller | 1 KB of addresses at `$E800-$EBFF`: reading an address is the command. A 256-byte boot PROM at `$E900`. The processor moves each byte, and waits on READY for it [5] | Ports `$F0-$F7`: status, transfer command, length, address and drive command [12 7.3]. Moves its own data by DMA, about 12 bytes at a time [12 7.7.4], so the core needs HOLD |
| Documents | Theory of operation, commands, status bits, sector layout and schematic [5]; the software's manual [6] | Its technical manual: ports, disk format, theory of operation and both boards' schematics [12]; a service manual [12]; PTDOS 1.5's manuals [8] |
| Software | CP/M 2.2 set up for a 48 KB Sol, two CP/M disks of Sol games, and North Star DOS disks not set up for it, all in [10]; 32 more images, five of them with a DOS, four of those at sector 4, where a system disk has it; the boot PROM, put together from the dumps of its two halves, in [11] | One disk with PTDOS 1.5 on it, as the bit timings read off it [10] |
| Oracle | MAME has the card, `mdsa` | None found |

So **North Star comes first**, and it is useful past the Sol: the card fits an Altair or an IMSAI too. Its later double
density controller, the MDS-A-D, has 512-byte sectors, is documented as well [5], and has a CP/M 2.2 disk for a 48 KB
Sol [10]. Helios II comes last, as the largest of the three, with one disk to run and no oracle.

The Helios II's documents agree with the software in hand. BOOTLOAD's bootstrap uses the ports as the manual gives them.
The PTDOS disk, read by the manual's format, gives 518 blocks on its 77 tracks: all 518 headers and 515 of the data
blocks pass a CRC of polynomial `$1021` preset to `$FFFF`. Two things to know before phase 8:

- Table 7-4 leaves out bit 3 of the transfer command, port `$F1`. The text has it: a header or data transfer
  starts only if it is 0 [12 7.10.1 G].
- The manual's second printing describes the boards of early 1978. The service manual's chapter 2 has the later changes.

## Proposed decisions

1. **One machine, two models.** `Retrocore.Machines.Sol` has one `SolMachine`, launched as `"machine": "sol"` with
   `model` `sol20` (the default) or `sol10`. The Sol-10 differs by data: no slots, no memory past the board's, and the
   70-key keyboard. Start Machine lists both, the Sol-20 first.
2. **The Sol-20's default is 48 KB with SOLOS.** 48 KB fills `$0000-$BFFF`, up to the module, and is what Systems III
   and IV have in the July 1978 price list [9]. Sizes from none to 48 KB are settings. The Sol-10 has no such setting.
3. **SOLOS stays the default on both the Sol-20 and Sol-10.** Owner decision (2026-12-29): although an early price
   list offered CONSOL on both [9], CONSOL boots to blank `TERM` mode with non-standard entry points and no `SAVE` or
   `SET`. SOLOS is the default on both models, with CONSOL, BOOTLOAD, and DPMON selectable.
4. **S-100 cards are shared, not the Sol's.** `AltairBus` holds the Altair's boards directly, and is not a slot model.
   The Sol-20 makes a small card interface (memory and ports claimed, wait states, reset, PHANTOM) in the shared S-100
   parts that the [IMSAI](../Imsai8080.md) uses too, and North Star's controller is a card on it, so the IMSAI
   and Altair can take the card. The Altair moves onto it only if that costs its speed nothing.
   The interface, [`IS100Card`](../../src/Retrocore.Machines.S100/IS100Card.cs), was built for the Altair first, which
   has one slot for such a card and is as fast as before; its own boards stay as they were. It has memory pages, the
   card's clock and READY, which North Star's card uses. Ports, reset and PHANTOM are for the Sol-20 to add with the first card
   that needs them.
5. **North Star MDS-A first, then MDS-A-D, then Helios II.**
6. **ROMs are the user's**, from the plans repository in development, as for the other machines.
7. **Designed from documents.** The manual [1] covers every part of the board, with schematics (section X). MAME's
   `skeleton/ptcsol.cpp`, `formats/sol_cas.cpp` and `bus/s100/nsmdsa.cpp` are BSD-3-Clause by their own first lines, and
   are read only after a part is designed and tested; until then MAME is run as an oracle. No license was found for the
   TOSEC set's disassemblies or for the Solace emulator, so they are not read.

### ROM sources

SOLOS has its source, [Solos.asm](../../src/Retrocore.Machines.Sol/Roms/Solos.asm), which builds to the dump's bytes and
keeps the names of the listing the manual prints ([log](../conversions/Solos.md)). It is copyright 1977 by Software
Technology Corporation, and no grant of a license was found: Jeremy decided on 2026-12-22 that it may be carried, as
[ConvertingSources.md](../ConvertingSources.md) records. It is shipped in the packaged SDK (`Sdk/Roms/Sol/`) and
built by default when no dump is present.

## Phases

Each phase is one or two pull requests, and ends with the machine usable for what it covers.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Documents | Answer the [questions](#questions-for-phase-0) | Each has a cited answer, or is Jeremy's to decide |
| 1. The board | `SolMachine` with the memory map, the reset sequence, wait states, the display, keyboard, scroll timer and sense switches; memory on the Sol-20; the character patterns taken from Figures 8-5 and 8-6 | SOLOS signs on, and `ENTR`, `DUMP` and `EXEC` work, on both models; its screens match MAME's; a wait-state test counts the manual's clocks |
| 2. Ports and tapes | Both UARTs, with framing and parity errors; the parallel port as a printer; the CUTS modem to and from WAV at both speeds; both recorders | SOLOS saves a file and reads it back; a tape MAME wrote loads here, and the reverse; the recordings of TREK80 and BASIC in [10] load and run on the Sol-20 |
| 3. Launch and debugger | The `sol` launch and its debug target, SOLOS's names in the disassembly, the extension, Start Machine, the Desktop with both keyboards, and `docs/Sol.md` | F5 starts each model, stops at a breakpoint in the ROM, and shows the screen, ports and tapes |
| 4. Text tapes | `.ENT` files, the text of SOLOS's own `ENTR` commands [2], and `.SVT` virtual tapes, by their form in the TOSEC set | Each `.ENT` and `.SVT` in the set opens, or is refused by an error that names the line: `util.b` and `tassm.s` have damaged lines, and `dutil-com` starts with another command; on the Sol-20, BASIC/5, TREK80 and an `.SVT` program run |
| 5. North Star | The [MDS-A card](../Altair8800.md#the-machine), its drives and `.nsi` images, built and tested on the Altair, in the Sol-20's slot: `$E800-$EBFF`, with the card's `cpuHertz` the Sol's clock | The Sol's CP/M 2.2 disk boots by `EXEC E900`; a game runs from SOLGAMES; North Star's DOS and BASIC run with the Sol's console routines; changed disks save |
| 6. Double density | The MDS-A-D card, with its 512-byte sectors | Its CP/M 2.2 disk for the Sol boots, and passes the checks that the Altair's CP/M does |
| 7. ROM sources and projects | `Solos.asm` in the packaged SDK, for a launch without a dump; the `sol` SDK target; projects, which build to a tape | A launch without a dump runs the source; a project runs from F5 on both models |
| 8. Helios II | The controller, with the 8080's HOLD, a codec for its disks, and PTDOS, from the manual [12] | PTDOS boots from the disk in [10] and lists that disk's files |

Phases 1 to 4 and 7 are the whole of a Sol-10. After these, if wanted: BASIC/5 and Extended Cassette BASIC as dialects
with BASIC debugging, the ALS-8 and FOCAL, the 6 and 5 clock divisors, and the VDM-1, the S-100 display card that is the
Sol's relative and would give an Altair a screen.

## Questions for phase 0

All five questions are answered (2026-12-29):

1. **Character generators.** Both `6574.bin` and `6575.bin` match Figures 8-5 and 8-6 (pp. VIII-30..31) 100% across
   all 128 characters (`$20–$7F` identical; `$00–$1F` geometric symbols on 6574, 2-letter ASCII control mnemonics on
   6575; the 7 `▼` characters `, ; g j p q y` shift down 3 scanlines inside `U25`, p. VIII-29). Table 1-1 (p. I-5) makes
   6574 primary and 6575 alternate.
2. **CONSOL and SOLED.** `consol.bin` (`$C000–$C3FA`, 1,019 bytes) matches the CONSOL v1.6.5 (18.11.76) listing in
   *ACCESS* 1.1 (*EPT* Vol. 1, Ch. 2, `1 EPT 2-7..13`) byte for byte; the 5 unused bytes `$C3FB–$C3FF` are `$00` on
   erased MM5204 EPROMs (confirmed by `4.1_s3.bin`'s `$C7FF`), while unpopulated upper sockets `$C400–$C7FF` read
   `$FF`. SOLED was never completed or released (*PROTEUS News* Vol. 3, 1980: "SOLED work-in-progress"). Owner
   decision (2026-12-29): SOLOS stays the default on both Sol-20 and Sol-10 (CONSOL boots to blank `TERM` mode with
   non-standard entry points and no `SAVE`/`SET`), with CONSOL, BOOTLOAD, and DPMON selectable.
3. **Unanswered memory and ports.** Unanswered memory (`$0000–$BFFF`, `$D000–$FFFF`, and `$C400–$C7FF` on a 1 KB
   module) and unanswered ports (`$00–$F7`) select non-inverting `74LS253` multiplexers `U65/U66/U78/U79` (`102002`
   Sheet 1, `X-14`) whose undriven TTL inputs float high, reading `$FF`. Unused bits also float high: `IN $FA` bit 5
   (`1`) and `IN $FE` bits 2–7 (`0xFC`).
4. **North Star DOS console I/O.** None of the staged North Star DOS images are personalized for Sol console I/O
   (`$200D–$2018` jumps + `$2900–$29FF` SD / `$2800–$28FF` DD user area, *North Star System Software Manual* Rev. 2.1
   §I-G/H). Owner decision (2026-12-29): keep disk mounting pure (no silent auto-patching), document the ~31-byte MIT
   Sol personalization recipe calling SOLOS `$C019`/`$C01F` in `docs/Sol.md`, and apply it only to temporary disk
   copies in Phase 5 tests.
5. **Helios II short reads.** When Helios II's 12-bit transfer-length counter (`U28–U30`, `74LS191`) hits zero at byte
   832 (`$0340` in `BOOTLOAD` `$C367–$C3BE`), `U16/U17` ends `HOLD` DMA at `$033F`, latches `TC` (`IN $F0` bit 0 =
   `1`, `U33-4`), leaves `ABORT` (bit 2 = `0`), masks `FIFO DEPLETED` (`U35-8` gated by `TC*`), and leaves
   `CRC ERROR`/`CRC CHECKED` (bits 3–4 = `0`, clocked only on missing-clock sync `RMC`, `U14-4/5`). `BOOTLOAD` polls
   `IN $F0` (`ANI $1B`, checks `ANI $08 == 0`, `ANI $03 != 0`) and immediately executes `RST 0` (*Helios II Disk
   Memory System Manual* §7.10.2 & Fig. 8-11).

## Documents and dumps

In the plans repository's `RetroCore/assets`, each folder with a `README.txt` of sources; `SHA256SUMS` has the digests.
The text beside a scan is OCR, to be checked against it.

1. `docs/sol/sol-systems-manual-1978`: *Sol Systems Manual*, 730000, fourth printing (Processor Technology, 1978):
   assembly, operation (section VII), theory of operation (VIII), software with SOLOS's listing (IX) and drawings (X).
   `sol-pc-documentation-rev-d` is the earlier board's, and `sol-pcb-early-letter` its announcement.
2. `docs/sol/solos-cuter-users-manual-1977`: the *SOLOS/CUTER User's Manual*. Beside it, `dpmon-manual`, `sol-20-ecns`
   (the board's change notices) and `sol-terminal-computer-users-manual-1978`.
3. `docs/sol/basic5-source-listing-1976`: BASIC/5's source listing.
4. `docs/sol/cuts-assembly-and-test-1977`: the CUTS cassette card's manual, the standard that the Sol's tapes follow.
5. `docs/sol/north-star-mds-a-1977` and `north-star-mds-a-d-1978`: the manuals of North Star's single and double density
   controllers.
6. `docs/sol/north-star-system-software-manual-1979`: North Star's DOS, BASIC and Monitor, with
   `north-star-cpm2-double-density-notes-1979` and `north-star-dos-version-2r3`.
7. `docs/sol/catalog-1977`: Processor Technology's catalog, with the Sol-20 and Sol-10.
8. `docs/sol/helios-ii-users-manual-1979`, `ptdos-1.5-users-manual-os` and `ptdos-1.5-users-manual-applications`,
   `extended-disk-basic-users-manual`, `helios-ii-brochure` and `cpm-on-helios-notes-1979`.
9. `docs/sol/SOLUS_News_*`, `PROTEUS_News_*` and `Encyclopedia_Processor_Technica_V01`: the users' group's newsletters,
   1978 to 1983, and its collection of the maker's papers. Text only; the `README.txt` links the scans.
10. `sol-media`: TOSEC's Sol-20 set of 2012, 664 titles, mostly tapes as text; 32 North Star single density disks from
    bitsavers; `north-star-sol`, disks for a Sol from deramp.com; `wav`, recordings of two tapes; and `helios-ii`, a
    PTDOS 1.5 disk read bit by bit, from sol20.org. Commercial software, never shipped.
11. `sol-roms`: SOLOS, CONSOL and DPMON from the TOSEC set, BOOTLOAD from bitsavers' dump of its four PROMs, both
    character generators, the keyboard's PROM, and the PROMs of North Star's MDC-A4 board, the MDS-A's controller.
12. `docs/sol/helios-ii-disk-memory-system-manual-1978`: the *Helios II Disk Memory System Manual*, 730009, second
    printing (Processor Technology, March 1978), the technical manual: theory of operation (section 7) and drawings (8),
    which `helios-ii-drawings` has as whole sheets. `helios-ii-service-manual-1982` is volume 9 of the *Encyclopedia
    Processor Technica*, with the later board changes and the PerSci drives' schematics. All from deramp.com.
