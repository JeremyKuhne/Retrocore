# Backlog: the Tandy 1000 and 1000 SX

Status: **started, 2026-12-25.** Jeremy asked for the Tandy 1000, the 1000 SX and their SN76489. Both machines start
their BIOS and MS-DOS 3.20 and run GW-BASIC's 16-color modes. Nothing launches them yet.

The Tandy 1000 (1984) is an IBM PC compatible with the graphics and sound of IBM's PCjr: the CGA's modes plus 16-color
ones in system RAM, and a four-voice sound chip. The 1000 SX (1986) is the same design with a faster CPU, DMA built in
and five slots.

## Decisions

1. **Two models of one machine**, `tandy1000`: `1000` and `1000sx`. The 1000A and the later 1000s (EX, HX, TX, SL, TL)
   come later, if at all.
2. **The SX manual is the primary source for both**, because it describes each custom chip register by register. The
   1000's service manual decides where the two differ.
3. **The PC's parts are shared, not copied.** What is Tandy's alone lives in `Retrocore.Machines.Tandy1000`.
4. **640 KB, two 360 KB drives and an RGB monitor are the default**, as most software expects. Smaller memories are an
   option.

## The hardware

| Part | 1000 | 1000 SX |
| --- | --- | --- |
| CPU | 8088, 4.77 MHz (28.63636 MHz / 6) | 8088-2, 7.16 or 4.77 MHz by port `62h` bit 3 |
| RAM | 128 KB on the board; 640 KB with expansion boards, which also bring the 8237 | 384 KB on the board, or 640 KB |
| Slots | 3 | 5 |
| Video | 6845 and a custom video array, in system RAM | The same, in one chip |
| Sound | SN76489-type chip at `C0h` | The same |
| ROM | 64 KB at `F0000h`; the dump is the same 32 KB twice | 32 KB, selected for all of `F0000h`-`FFFFFh`, so it is there twice |

### I/O ports

| Port | What it is |
| --- | --- |
| `00h`-`0Fh`, `80h`-`83h` | 8237 and its page registers |
| `20h`, `40h` | 8259 and 8253 |
| `60h` | The keyboard's scan code |
| `61h` | Bit 0 gate of timer 2, 1 speaker data, 4 internal speaker off (SX), 5-6 sound source, 7 keyboard clear |
| `62h` | Out: bits 1-2 keyboard data and clock, 3 fast CPU (SX). In: 5 timer 2, 4 256 KB video RAM and 6 mono monitor (SX) |
| `A0h` | Bits 1-3 which 128 KB the video RAM is at, 7 NMI enable; on the SX also 0 video off and 4 256 KB of video RAM |
| `C0h` | Sound chip, write only. It holds the CPU for 32 of its clocks |
| `200h` | Joysticks |
| `378h` | Printer |
| `3D4h`-`3DFh` | Video: 6845, mode `3D8h`, color `3D9h`, array address and status `3DAh`, array data `3DEh`, pages `3DFh` |
| `3F0h`-`3F7h` | Floppy controller: NEC 765 and its output register; on the SX `3F1h` swaps drives A and B |

Interrupts: 0 timer, 1 keyboard, 2 hard disk, 3 and 4 serial, 5 vertical sync, 6 floppy, 7 printer.

### DMA

The 1000 has it on the board that brings its memory past 128 KB. Channel 0 reads memory every 15 µs to refresh it,
as timer counter 1 asks, and channel 2 is the floppy controller's. The BIOS looks for the 8237 as it starts, and moves
the disk's bytes itself only without one. The 8237 runs at 4.77 MHz at either speed of the SX, and every transfer has a
wait state. The 1000's 8088 has HOLD and HLDA. The SX's is in maximum mode, and its timing chip makes the two from RQ/GT.

### Video

The 6845 counts characters of 8 dots (or 16 when `3D8h` bit 0 is clear) of a 14.31818 MHz clock. Every character
fetches two bytes, so a line of 80 fetches 160 bytes.

| Mode | Pixels | From each two bytes |
| --- | --- | --- |
| 0-3 | Text, 40 or 80 columns | Character, attribute |
| 4, 5 | 320×200, 4 colors | 8 pixels of 2 bits |
| 6 | 640×200, 2 colors | 16 pixels |
| 8 | 160×200, 16 colors | 4 pixels of 4 bits, 16 dots a character |
| 9 | 320×200, 16 colors | 4 pixels of 4 bits, 8 dots a character |
| A | 640×200, 4 colors | 8 pixels, the first byte their low bits and the second their high bits |

Every pixel becomes a 4-bit color, is masked by array register 1, and looks up one of 16 palette registers. The border
(register 2) joins after the palette. `3DFh` picks the 16 KB page shown (bits 0-2), the page the CPU sees at `B8000h`
(bits 3-5), and how the 6845's row address splits memory into banks (bits 6-7).

### Keyboard

90 keys on a serial link: eight bits, lowest first, then an end bit. A received code interrupts and holds the keyboard
off until port `61h` bit 7 clears it. Caps Lock and Num Lock send a make on one press and a break on the next.
The scan codes past the PC's 83 are Tandy's own.

### Sound

The timer's square wave enters the sound chip's audio input, so the chip's output has PC beeps too. On the 1000
the internal speaker always gets that output. Port `61h` bits 5-6 choose what the audio jack gets: 0 the timer's wave alone, 1 nothing, 2
the expansion bus's audio line, 3 the sound chip. On the SX the switch serves the speaker too, which gets the
bus's line from 2 and the sound chip from the rest, and bit 4 turns the speaker off.

## Phases

1. **Tandy's own parts**: video, keyboard, sound switching, joysticks, with tests written from the manual. Done, in
   [`Retrocore.Machines.Tandy1000`](../../src/Retrocore.Machines.Tandy1000).
2. **The Tandy 1000**: on the shared 8088, chips and floppy controller; its BIOS and MS-DOS 3.20 to a prompt, checked
   against MAME. Done: the 1000's screens are MAME's.
3. **The 1000 SX**: the CPU speed switch, and the 8237 on its board and on the 1000's expansion board, done; its screens
   compared with MAME's.
4. **Launch and debug**: VS Code, the Desktop, printer, `docs/Tandy1000.md`.

## Documents

In the plans repository, `RetroCore/assets/docs/tandy1000`; its `README.txt` says where each came from.

- *Tandy 1000 SX Technical Reference Manual*: theory of operation, I/O map, schematics, and a specification of each
  custom chip
- *Tandy 1000 Service Manual*
- *Tandy 1000A Service Manual supplement*
- *Tandy 1000 enhancements to MS-DOS and GW-BASIC*

The ROMs are in `RetroCore/assets/tandy1000-roms/extract` (`RETROCORE_TANDY1000_ROMS`) and disks in
`RetroCore/assets/tandy1000-media` (`RETROCORE_TANDY1000_MEDIA`).
