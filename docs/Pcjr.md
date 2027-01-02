# The IBM PCjr

The PCjr (4860, 1983) is IBM's PC for the home: the PC's 8088 and BIOS functions, with 16-color graphics in the
system's own RAM, a sound chip with three tones and noise, two cartridge slots and a cordless keyboard.
[`PcjrMachine`](../src/Retrocore.Machines.Pc/PcjrMachine.cs) runs it. It starts Cassette BASIC, cartridges and PC DOS 2.10.

## The ROMs

The launch looks for MAME's `ibmpcjr` set, unzipped, with
`bios.rom` (the BIOS and Cassette BASIC, 64 KB) and `cga.chr`
(the characters), in `romDirectory`, else `RETROCORE_PCJR_ROMS`, else the cache's `pcjr-roms/extract`, there or in a folder
`ibmpcjr`.

When there are no dumps, or `roms` is `sdk`, the machine runs the SDK's build of the BIOS
([`PcjrBios.asm`](../src/Retrocore.Machines.Pc/Roms/Pcjr/PcjrBios.asm)), of Cassette BASIC C1.20
([`CassetteBasic.asm`](../src/Retrocore.Machines.Pc/Roms/Basic/CassetteBasic.asm)) and of the characters, which are the
color/graphics adapter's ([`ThickCharacters.asm`](../src/Retrocore.Machines.Pc/Roms/Characters/ThickCharacters.asm)). They
match IBM's byte for byte. The debugger shows the sources of the BIOS and of BASIC, with IBM's dump of them too.

### ROMs with symbols and no source

Without its source, the BIOS has its names from a symbol file, `PcjrBios.Pcjr.asm`, and a listing. Cassette BASIC, in
the same ROM, has its own. [The PC's guide](IbmPc.md#roms-with-symbols-and-no-source) tells more.

## Launching

`"machine": "pcjr"` starts it, as Start Machine and the Desktop's machine list do.

| Option | What it does |
| --- | --- |
| `ramKilobytes` | 64 or 128 (the default). The BIOS has 80 columns, and modes 9 and A, only with 128 |
| `floppyDrives` | `360` (the default) for the one drive that the machine takes, or `none` |
| `disks` | The drive's image |
| `cartridge`, `cartridge2` | Images for the left and the right slot |
| `cassette` | A `.wav` recording in the recorder |
| `fastDisk`, `fastCassette` | Run as fast as they can while the drive or the tape works; `false` runs them at their own speed |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed), in place of `fastDisk`. Skip takes the waits out of the diskette drives' transfers |
| `printer` | One of the [printers](Printers.md) on the Parallel Printer Attachment |
| `sound` | `speaker` (the default) or `off` |
| `screen` | `color` (the default), `composite` or `tv` ([composite color](#the-machine)), or `white`, `green` or `amber` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the BIOS runs before a program loads. Left out, it runs until it would start a disk, a cartridge or BASIC, and 4 seconds at most, or not at all with no program |

The BIOS tests the memory first, which takes about 6 seconds at the machine's own speed with 64 KB and 9 with 128. Before
a program loads, the launch leaves the test out, as the BIOS does after Ctrl+Alt+Del.

A program or source file, with `.cpu I8086` in it, goes in RAM at `$10000` unless it says otherwise, or at `$2000` with
64 KB, and starts there. The screen has the last 16 KB of the RAM, or the last 32 KB in modes 9 and A.

A project's target can be `pcjr`, as [the PC's is](IbmPc.md#projects). In the `bare` environment
it needs the 128 KB: its segment is `$0800`, below the 32 KB that modes 9 and A take from the end of the memory, and
with 64 KB no whole segment fits. `<machine.inc>` adds
the modes with more colors, the BIOS's functions for the palette, the sound source and the keyboard, the sound chip and
the video gate array to the PC's names, without the CGA's mode and color ports. The screen starts with 40 columns. In the
`msdos` environment the program runs under your own disk's PC DOS 2.10.

## Cartridges

The two slots are the devices `cartridge`, the left one, and `cartridge2`. A cartridge that goes in or comes out resets
the machine, as the real slots do. The BIOS starts one that has a program for it, during its tests or, when the
cartridge takes Cassette BASIC's place, once it has found no disk to start. Cartridge BASIC adds to Cassette BASIC, and
starts with its `BASIC` command from DOS too.

A `.rom` or `.bin` file is the contents of the cartridge's ROMs, one after the other, of 2 to 64 KB. The file doesn't say
where they go in memory, so the header that the BIOS looks for decides. A single ROM is at `E0000h` and `E8000h` both,
as some cartridges are at the one and some at the other; a second cartridge is at `D0000h`. Join the files of a cartridge
that has two ROMs into one, in the order of their addresses. A program on two cartridges, such as Lotus 1-2-3, takes both
slots. A file with a header from another program, such as `.jrc`, isn't read.

## Disks

The drive is a 5¼-inch one of 40 tracks, for the 160K, 180K, 320K and 360K disks, and takes the same images as [the
PC's](IbmPc.md#disks). The PCjr has no DMA: its 8088 moves each byte, and takes no other interrupt meanwhile, so keys
pressed while the drive reads can be lost, as they are on the real machine. PC DOS 2.10 starts on it.

## The cassette

The recorder works as [the PC's](IbmPc.md#the-cassette) does, with Cassette BASIC's `SAVE` and `LOAD`. A tape opened in
the Desktop goes in the recorder, and once BASIC is ready the Desktop types `LOAD"CAS1:",R`.

## The keyboard and joysticks

The keyboard has 62 keys. The screen's keys are held while they are down, by their place on a United States keyboard,
and F11 is Fn in the Desktop. VS Code keeps the function keys, so its panel has buttons for F1 to F10 and one that latches
Fn. The PC's keys that this one doesn't have press the keys that stand for them:

| PC | PCjr |
| --- | --- |
| F1 to F10 | Fn with 1 to 0 |
| Ctrl+Pause or Ctrl+Scroll Lock | Fn+B, Break, which stops a program |
| Ctrl+Num Lock | Fn+Q, Pause |
| Shift+Print Screen | Fn+P |
| Scroll Lock | Fn+S |
| Num Lock | Alt+Fn+N |
| Home, End, Page Up, Page Down | Fn with the up, down, left and right arrows |
| The keypad's minus and plus | Fn with `-` and `=` |
| Backslash, `\|`, `` ` `` and `~` | Alt with `/`, `[`, `'` and `]` |

Text that is pasted, or typed through the debugger, takes the key and shift that make each character, and waits while
the BIOS's buffer of 15 characters is full.

The first two game controllers are the two joysticks, and the numeric keypad can be either. Both are plugged in, and
centered without a controller. With `controllers` `false`, neither is until the Joystick button or the keypad sets it. Some games,
such as River Raid, wait for ever for a joystick that isn't there.

## Debugging

The debugger steps, steps over and steps out of 8088 code, shows CS, DS, ES, SS and the flags, and follows calls near and
far. An address is the 20-bit one on the bus. The memory areas are the RAM, the window on it at `$B8000`, the cartridges
and the ROM. The screen's text is read from the text modes; the graphics ones have none.

A keystroke comes as a non-maskable interrupt, which `CLI` doesn't stop: a program that wants none clears bit 7 of port
`A0h`.

## The machine

| Part | |
| --- | --- |
| CPU | 8088, 4.77 MHz (14.31818 MHz / 3) |
| RAM | 64 KB on the board, and 64 KB more on the Memory and Display Expansion |
| Video | 6845 and IBM's Video Gate Array, in system RAM |
| Sound | SN76496 at `C0h`, the timer's wave and a beeper |
| ROM | 64 KB at `F0000h` |

| Port | What it is |
| --- | --- |
| `20h`, `40h` | 8259 and 8253 |
| `60h` | The BIOS's own use |
| `61h` | Bit 0 gate of timer 2, 1 speaker data, 4 beeper off, 5-6 sound source |
| `62h` | In: 0 keyboard latch, 2 no diskette adapter, 3 no memory expansion, 4 cassette, 5 timer 2, 6 keyboard data |
| `A0h` | Out: bit 7 NMI enable. In: clears the keyboard latch |
| `C0h` | Sound chip, write only. It holds the CPU for 32 of its clocks, and a read holds it until a reset |
| `F2h`, `F4h`, `F5h` | Diskette adapter: drive, reset and watchdog, and the NEC 765 |
| `200h` | Joysticks |
| `2F8h` | The serial port, an INS8250 on interrupt 3 |
| `378h` | Printer |
| `3D4h`, `3D5h` | 6845 |
| `3DAh` | Video gate array: address and data in turn, and status |
| `3DFh` | Pages: bits 0-2 the one shown, 3-5 the CPU's at `B8000h`, 6-7 the 6845's row addresses |

Interrupts: 0 timer, 3 serial, 5 vertical sync, 6 the diskette adapter's watchdog. The BIOS starts the serial port as `COM1:`.

**Time.** ROM takes the 8088's four clocks. All of the RAM is the video's too, so the CPU waits for its place, two wait
states on average: a program in RAM runs slower than one in a cartridge.

**Video.** The CGA's text and graphics modes, and three more. Each color is masked by gate array register 1 and looks
up one of 16 palette registers.

| Mode | Pixels |
| --- | --- |
| 0-3 | Text, 40 or 80 columns |
| 4, 5 | 320×200, 4 colors |
| 6 | 640×200, 2 colors |
| 8 | 160×200, 16 colors |
| 9 | 320×200, 16 colors |
| A | 640×200, 4 colors |

A program written for the CGA that sets its registers at `3D8h` and `3D9h` shows wrongly, as the PCjr hasn't got them.

The video [runs on demand](OnDemandDevices.md). It counts its clocks, and draws them when a port or the debugger looks at
it or changes it, before the vertical sync next changes, and before a write to the 16 or 32 KB of RAM that it shows. So
anything new that writes the RAM must go through `PcjrVideo.WriteMemory`.

**Composite color.** The screen `color` is an RGB display, `composite` a composite monitor and `tv` a television, as on the
[CGA](IbmPc.md#composite-color): the monitor shows as colors only the patterns of dots that go on, and the television all
fine detail. The output's resistors are close to the new CGA's, so each color has a brightness of its own. The gate array
makes its signal inside, and IBM's manual doesn't say how: the hues' phases are taken to be the CGA's without the delays
of its gates, so patterns of dots may have other hues than on the real machine.

The BIOS's modes 0, 2, 5 and 6 turn the color off. The BIOS's logo and memory test are in color, but it sets mode 0 before
it looks for a disk. From then on the composite monitor and the television are gray, with no colors from dots either, until
a program or BASIC's `SCREEN 0,1` turns the color on.

**Sound.** Port `61h` bits 5-6 choose what the audio output gets: 0 the timer's wave, 1 the cassette, 2 the I/O channel, 3
the sound chip. The beeper inside only ever has the timer's wave.

The modem, the speech attachment, the light pen and other makers' memory past 128 KB aren't built.

## Documents

In the plans repository, `RetroCore/assets/docs/pcjr`; its `README.txt` says where each came from.

- *IBM PCjr Technical Reference* (November 1983), with its diagrams and BIOS listing
- *IBM PCjr BASIC*
