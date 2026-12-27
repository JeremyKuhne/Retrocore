# Backlog: the VGA for the IBM PC and PC AT

Status: **started 2026-12-27.** Phases 1 to 6 are done: the PC and the AT start with the card in VS Code and the
Desktop, on the SDK's build of its BIOS or a dump. Jeremy asked for a plan for VGA support on the IBM PC compatible machines, and then for the work to start. The
[proposed decisions](#proposed-decisions) go ahead as written unless he changes them.

IBM sold its Video Graphics Array twice in 1987: on the system boards of the PS/2 models 50, 60 and 80, and on a card
for the machines Retrocore has, the *PS/2 Display Adapter*, an 8-bit card with a BIOS of its own [7]. IBM calls the two
functionally equivalent [6]. The card is what this plan builds. It adds 256 colors at 320×200, 16 at 640×480, text of
720×400, and a palette of 262,144 colors, and it keeps the CGA's, the MDA's and the EGA's modes [1 p. 8].

The goal is the level of support the [EGA](../IbmPc.md#the-enhanced-graphics-adapter) has: the card with its real BIOS
on both machines, the picture as the beam draws it, the debugger, VS Code, the Desktop, and the BIOS as an SDK source, so
that a VGA machine starts without a dump.

## Which machines

| Machine | VGA? | Why |
| --- | --- | --- |
| IBM PC (5150) | Yes | Its slots take the card, and its 1982 BIOS starts an adapter's ROM at `C0000h`, as it does the EGA's |
| PC AT (5170) | Yes | The same, with its three BIOSes |
| Tandy 1000 SX | Last, as an option | Its BIOS turns its own video off, starts ROMs from `C0000h`, and has code for an EGA in a slot ([`StartMachine.asm`](../../src/Retrocore.Machines.Tandy1000/Roms/Bios/StartMachine.asm)). Its bus has no general card slot here yet |
| Tandy 1000 | No | Its BIOS looks for ROMs only from `C8000h`, so it would never start the card's |
| PCjr | No | It has no PC slots, and its video is part of its memory |

The card's BIOS has been tried on the first two: MAME 0.264, run as a program with its `vga` card, starts PC DOS 3.30
from a diskette on `ibm5150` as far as the date prompt, and `ibm5170` gets through its memory test to "162-System
Options Not Set", which its empty configuration memory explains. Both draw text of 720×400.

## The hardware

From IBM's *Hardware Interface Technical Reference* [1], section "Video Subsystem (Type 1)", whose pages these are, unless
it says.

The VGA is an EGA with more in it, so most of [`EgaMemory`](../../src/Retrocore.Machines.Pc/EgaMemory.cs)'s and
[`EgaCrtc`](../../src/Retrocore.Machines.Pc/EgaCrtc.cs)'s behavior carries over. What differs:

| Part | The EGA here | The VGA |
| --- | --- | --- |
| Dot clocks | 14.318 and 16.257 MHz | 25.175 MHz for 640 and 320 dots, 28.322 MHz for 720 and 360 (p. 39) |
| Lines | 200 or 350 | 31.5 kHz always: 449 lines at 70 Hz, or 525 at 60 Hz for 480 lines. The modes of 200 lines show each twice (p. 57) |
| Registers | Mostly write-only | Read back too (pp. 37-42) |
| Miscellaneous output | One sync polarity picks 200 or 350 lines | Both polarities pick 350, 400 or 480 lines (p. 39); read at `3CCh` |
| Memory | Odd/even, or planes | Chain 4 as well: address bits 0 and 1 pick the plane, for mode 13h (p. 48) |
| Write modes | 0 to 2 | 0 to 3 (p. 73) |
| CRT controller | 9-bit line counts; a line is its register and 2 | 10-bit line counts; a line is its register and 5 (p. 50). A write protection for registers 0 to 7 (p. 60), a cursor-off bit, doubleword addresses, and line compare with 10 bits |
| Attribute controller | 16 of 64 colors, straight to the monitor | The same, then the color select register makes 8 bits for the DAC; 256-color mode; panning that stops at the split (pp. 78-83) |
| Sequencer | | Screen off, and 32-bit loads, "shift 4" (pp. 43-44) |
| DAC | None | An INMOS IMS G171: 256 colors of 18 bits at `3C6h` to `3C9h` [1 pp. 90-93] [4] |
| Monitor | Switches on the card, read one by one | Analog. The BIOS drives the DAC and reads one sense bit at `3C2h` to tell color from monochrome (p. 40) |
| BIOS | 16 KB, backwards in its chip | 24 KB from `C0000h` to `C5FFFh`, in order |

**The frame.** The manual's timing figures (pp. 101-105) work out to whole dots and lines. They agree with the clocks, and
give the picture with its border:

| Modes | Dots a line, lines a frame | Shown, border included |
| --- | --- | --- |
| Text of 720×400 | 900 × 449 | 738 × 414 |
| 640×200 and 320×200 in 256 colors, doubled | 800 × 449 | 656 × 414 |
| 640×350 | 800 × 449 | 656 × 362 |
| 640×480 | 800 × 525 | 656 × 496 |

The modes of 40 columns, but for mode 13h, have no border, IBM says. Read as the other modes' are, the BIOS's values for
them give one of a character on each side, 756 or 672 dots with the picture. The card here goes by the registers.

**What IBM's manuals leave out.** They describe the VGA on a PS/2's board, and no manual of the card itself is in hand
([question 1](#questions-for-phase-0)). Its BIOS and Video Seven's manual of its own VGA chip [8] show some of the rest:

- The BIOS writes `16h` to port `46E8h`, `01h` to `102h`, then `0Eh` to `46E8h`, and later `00h` to disable the card and
  `06h` to switch to another display. Those values fit the registers that Video Seven gives for a VGA on a card
  [8 pp. 3-15 to 3-17], and Ferraro's book gives `46E8h` the same two bits on cards in general [10 p. 68]:
  - `46E8h` can only be written, and is 0 after a reset. Bit 3 enables the card and bit 4 puts it in setup mode.
    With bit 3 off, the card ignores its video memory and every port but `46E8h`, and still shows its picture. Its ROM
    must still answer, because IBM's BIOS runs from it with bit 3 off.
  - `102h` answers only in setup mode. Its bit 0 enables the memory and the ports too, and on Video Seven's chip is 1
    after a reset. IBM describes it for the PS/2 [1 p. 10], where the DAC also doesn't answer in setup mode. IBM's BIOS
    writes it with bit 3 of `46E8h` off, which Video Seven's card would ignore. This plan assumes that on IBM's card
    setup mode is enough, as it is on the PS/2.
  - `3C3h`, the PS/2's enable register, normally does nothing on a card.
  - Bits 0 to 2 of `46E8h` choose a 4 KB bank of Video Seven's 32 KB ROM. IBM's BIOS writes 6 there, but its ROM has
    24 KB, so whether they do anything on IBM's card isn't known. They are left out.
- Port `46E8h` is `2E8h` in the ten address bits that the PC's older cards look at. So the buses give a card the whole
  address ([`IPcCard`](../../src/Retrocore.Machines.Pc/IPcCard.cs)), and the older cards ignore the high bits themselves.
  `PcBus` passes on `100h` to `1FFh` too, as `AtBus` does.
- It also writes 0 to `4AE8h`. That fits the `XXAE8`-`9` in the 8514/A's list of ports [9 p. 3-8]. Ferraro names it
  that card's `ADVFUNC_CNTL`, with 3 or 7 in its advanced modes [10 p. 983], so the 0 probably turns them off. Nothing
  answers there.
- These are word writes at the start, so an 8-bit slot also gets a 0 at the next port, `46E9h`, `103h` and `4AE9h`.

## Proposed decisions

1. **IBM's own card, not a clone's.** It is an 8-bit card that ran in the PC, has a dump that works, and its registers
   are IBM's documented ones. Tseng's or Paradise's cards would be a chip each, with their own documents and modes beyond
   the VGA's; they can come later as models.
2. **`displayAdapter` `vga`, beside `cga`, `ega` and `mda`.** The CGA stays the default, on the AT too.
   IBM allows an MDA or a CGA next to the card, for a second display [6]; that is left out, as it is for the EGA.
3. **`vgaMonitor` is `color` (the default) or `monochrome`**, IBM's 8513 and 8503. `monitor` stays the EGA's.
   There is no memory option: the VGA always has 256 KB [1 p. 1].
4. **Classes of its own**: `Vga`, `VgaCrtc`, `VgaMemory` and `VgaFrame` in `Retrocore.Machines.Pc`, and the DAC as
   `ImsG171` in `Retrocore.Machines.Chips`, where other cards can use it. The arithmetic on four planes at once moves out
   of `EgaMemory` into a helper that both use. The EGA gets no VGA branches, so its behavior and speed stay as they are.
5. **The frame is what the card doesn't blank, one pixel to a dot and one row to a scan line**, so it changes size
   with the mode, as the C128's 80-column display does. It takes a new size only between frames, up to a fixed limit, so a
   mode that a program made itself, such as 320×240 or 360×480, shows whole. The clients draw every size at 4:3, as a VGA
   monitor does. A fixed frame, the EGA's way, would have to resample 400 lines to 480.
6. **Drawn as the beam goes**, a character at a time, as the EGA is: programs change the start address, the palette and
   the split in the middle of a frame.
7. **How long the card holds the processor is an estimate** until a document says, worked out from the sequencer's memory
   cycles as the EGA's is, and `docs/IbmPc.md` says that it is one. Video Seven gives its shape: on IBM's VGA the
   processor's turns at the memory are evenly spaced, so a write right after a read waits the longest [8 p. 6-22].
   Ferraro gives a share to start from: at worst one memory cycle in five is the processor's [10 pp. 617, 341]. The first
   of those pages is about VGAs in general and the second about the EGA, so it isn't a measurement of IBM's card.
8. **The user's dump or the SDK's source**, as with the EGA: the dump is MAME's `ibm_vga` set, `ibm-vga.bin`.
9. **Designed from the documents below.** MAME and MartyPC may be run at any time. Their code may be read only as
   [AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure) allows: a file under a license on its list,
   after the part's own design and tests exist, with credit for what it taught.

## Phases

Each phase is one pull request, unless it says.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Documents | Answer the [questions](#questions-for-phase-0). The documents and the BIOS are in the plans repository already | Each has a cited answer, or an estimate that the code says is one |
| 1. The parts (done) | `ImsG171`, `VgaMemory` and `VgaCrtc`, with the shared plane arithmetic | Unit tests cover the sequencer's, the graphics controller's, the CRT controller's and the DAC's registers: every write and read mode, chain 4, line compare, protection, reading back, and the DAC's sequences. The timing tests give the table above. The EGA's tests pass untouched, and its machines' speed is the same, measured |
| 2. The card (done) | `Vga` with the general registers, the attribute controller, its picture and the BIOS, in the PC and the AT, and whole port addresses for cards | Both machines get through the BIOS's test without an error and start PC DOS 3.30, with each of the AT's three BIOSes. Every mode of the BIOS, 0 to 7 and 0Dh to 13h, shows the right picture on both monitors |
| 3. Launch and debugger (done, but for the DAC and planes in the memory view) | The launch options, the hardware row, the text of the screen in 25, 28, 43 and 50 rows, the DAC and planes in the memory view, VS Code, the Desktop, the mouse's scale, and the guides | F5 starts each machine with a VGA; the display resizes cleanly in both clients, with screen effects on and off; `Test-IbmPcDap.mjs` covers it |
| 4. The BIOS as a source (done) | `Roms/Vga/VgaBios.asm`, by the [EGA BIOS's method](../conversions/EgaBios.md) ([log](../conversions/VgaBios.md)) | It builds to the dump's 24 KB; a VGA machine starts without dumps, so CI runs phase 2's tests |
| 5. Checked against programs and MAME ([done](../IbmPc.md#the-video-graphics-array)) | Port logs of the start and of each mode set, and pictures, compared with MAME's `ibm_vga`; programs that use the hardware directly | Each difference is explained by a document or fixed. The programs [below](#programs-to-test-with) run |
| 6. Projects ([done](../IbmPc.md#projects)) | The VGA's ports, modes and services in the SDK's `<machines/ibmpc/vga.inc>`, `rc_cls` with 50 rows, the AT as a project's target, and a sample in mode 13h | The sample builds and runs on both machines |
| 7. Tandy 1000 SX | A slot for a display card on its bus, with its own video off | The SX's BIOS starts the card's and MS-DOS 3.20 comes up on it. If the card can't work there, the guide says why |

Phases 1 to 3 are the VGA that most people want. Phase 4 was the longest: 10,837 bytes of the BIOS are code, and about a
quarter of its instructions are the EGA's. Its characters of 8 and 14 lines are the same as the EGA's, too.

When it is finished, what is worth keeping goes to [IbmPc.md](../IbmPc.md) and [IbmPcAt.md](../IbmPcAt.md), and this
document is deleted.

### Things that are easy to miss

- The DAC's address and data ports keep a count of three across accesses, and reading `3C7h` gives the state, not the
  address (pp. 90-91).
- Reading input status register 1 resets the attribute controller's flip-flop, and `3C1h` reads its data.
- A program finds an EGA by `INT 10h` with `AH` 12h and a VGA with `AH` 1Ah [2 pp. 2-32, 2-39]. Both must answer.
- The AT's configuration memory and the PC's switches name no display for a card with a BIOS, as for the EGA; the AT's
  jumper for a monochrome display must follow `vgaMonitor`.
- `displayAdapter` is listed in the Desktop's catalog and in the extension, and tests compare the two. The display panel
  (`display.ts`) and the Desktop (`ScreenView.cs`) keep sizes for each machine, and take a PC's frame to be the CGA's and
  EGA's or the MDA's. Phase 3 changed them, and `PcFamilyDebugTarget`, to take a VGA's frame of any size.
- The memory view shows only addresses that the processor has. The DAC and the planes have none of their own, so showing
  them needs a way for a debug target to offer other memories, which would serve the MSX's video memory too.
- The display's clock is on the path of every processor clock on the PC. The AT clocks its cards at 4.77 MHz. With the
  BIOS waiting for a disk, a PC with phase 2's VGA ran 3.8 times real time where one with an EGA ran 5.7, and an AT 2.4
  times where one with an EGA ran 3.2.

### Programs to test with

They are in the plans repository, `RetroCore/assets/ibmpc-media`, whose README says where each came from. All of them run.

| Program | Set | What it tests |
| --- | --- | --- |
| PC DOS 4.01 | `pcdos4` | `MODE CON LINES` of 50, 43 and 25, the BIOS's fonts |
| MS-DOS 5.00's QBasic | `msdos5` | `SCREEN` 12 and 13 from a program, on the PC too |
| Prince of Persia 1.3 | `ppersia` | 256 colors on an 8088 |
| Wolfenstein 3-D, shareware | `wolf3dsw` | Planes in 256 colors and page flipping, on the AT |

## Questions for phase 0

1. **IBM's manual of the card.** It exists: the *Personal System/2 Display Adapter Technical Reference Manual*, S68X-2251,
   part 68X2251 [6]. (The letter's price list prints "8514A" beside that number, but it gives the 8514/A's manual as
   S68X-2248 in both of its lists, and that manual [9] names this one.) No copy was found on bitsavers, archive.org,
   minuszerodegrees.net or the Ardent Tool, nor by a web search for its number. It should settle question 2, and confirm
   question 3 and how the card uses `46E8h`, which only [8] and [10] describe, and `102h`.
2. **How long does the card hold the processor?** The manual says that access is faster outside the active
   picture [1 p. 1], and fastest with the screen-off bit set [1 p. 44], with no times. Video Seven gives the share of its
   own chip's cycles that the processor gets in each mode [8 app. A], which is not IBM's.
   Decision 7 is what happens without an answer.
3. **Does the card's vertical interrupt reach the slot, and is it IRQ 2?** Most likely yes. On a PS/2 it is IRQ 2
   [1 p. 61], and Video Seven says that a VGA's is normally connected to IRQ 2 in an AT [8 p. 3-8]. So the card gets IRQ 2,
   as the EGA has. IBM says that programs that use this interrupt may need a change [6].
4. **Does the card work in a Tandy 1000 SX?** In MAME, with no diskette, the one screen captured was black after a minute.
   That can be the SX's own display, turned off, so it says nothing yet. It is phase 7's to find out.
5. **What is wrong with the dump?** MAME marks it bad, without a reason in its listing. Its header says 24 KB, those bytes
   have the right checksum, the other 8 KB of the file are zeros, and it runs. A copy from the VGA Museum has the same
   24 KB, though it may come from the same dump, and the part number in it, 8222554, is on the chip in the photograph [7].
   Phase 4 read all of its code and found no damaged byte, so it is good as far as can be told.

## Documents

In the plans repository, `RetroCore/assets/docs`; its READMEs say where each came from.

- [1] IBM, *Personal System/2 Hardware Interface Technical Reference*, May 1988, "Video Subsystem (Type 1)" (`ibmpc`)
- [2] IBM, *Personal System/2 and Personal Computer BIOS Interface Technical Reference*, April 1987, `INT 10h` (`ibmpc`)
- [3] IBM, *VGA/XGA Technical Reference Manual*, a draft of May 1992, section 2: the same registers in clean text, for
  where the scan of [1] is hard to read (`ibmpc`)
- [4] INMOS, *Graphics Databook*, second edition, 1990, pages 13 to 36: the IMS G171, which the databook's overview calls
  the device that IBM uses in all PS/2 machines (`pc-chips`)
- [5] IBM, *Enhanced Graphics Adapter*, August 1984, in *Options and Adapters* volume 2 (`ibmpc`): what the VGA started from
- [6] IBM, Announcement Letter 187-054, April 2, 1987 (`ibmpc`): the card's machines (the PC, the XT, the XT Model 286,
  the AT and the PS/2 Model 30), its modes, its limits and its manuals' numbers
- [7] A photograph of the card (`ibmpc`), with its BIOS chip and its two oscillators, from minuszerodegrees.net, whose
  [list of VGA cards for the 5150](https://www.minuszerodegrees.net/5150/vga/5150_vga.htm) calls it an 8-bit card
- [8] Video Seven, *V7 VGA Technical Reference Manual*, June 30, 1988 (`pc-chips`): another maker's VGA. It is used for
  what a VGA needs on a card in a PC, not for its chip's extensions
- [9] IBM, *Personal System/2 Display Adapter 8514/A Technical Reference*, S68X-2248, April 1987 (`ibmpc`): another
  card, mostly its software interface. It lists that card's ports without describing them
- [10] Richard F. Ferraro, *Programmer's Guide to the EGA, VGA, and Super VGA Cards*, third edition, Addison-Wesley, 1994:
  a book for programmers, about all makers' cards. Where it and IBM's manuals differ, IBM's decide. It is too large for
  the plans repository, so Jeremy's copy is in the project's files

The BIOS, dated October 27, 1986, is `RetroCore/assets/ibmpc-roms/extract/ibm_vga/ibm-vga.bin`.
