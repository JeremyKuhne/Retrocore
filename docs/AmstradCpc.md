# Amstrad CPC

Amstrad's CPC 464 of 1984 is a Z80 at 4 MHz, 32 KB of ROM with the firmware and Locomotive BASIC, 64 KB of RAM, a 6845,
a sound chip and one custom chip, the gate array, which makes the picture and shares the RAM with the Z80. It has a
cassette recorder in its case. The 664 and the 6128 of 1985 have a 3-inch disk drive there instead. Retrocore has the
three:

| `model` | Machine | Has |
| --- | --- | --- |
| `6128` | CPC 6128 | 128 KB of RAM, two disk drives and BASIC 1.1 |
| `664` | CPC 664 | 64 KB of RAM, two disk drives and BASIC 1.1 |
| `464` | CPC 464 | 64 KB of RAM and BASIC 1.0, and with [the DDI-1](#disks) two disk drives |

[`CpcMachine`](../src/Retrocore.Machines.Cpc/CpcMachine.cs) runs them all. They are the British ones, at 50 Hz, with
Amstrad's name in the links that the firmware reads. The 464 plus, 6128 plus and GX4000 of 1990 have another gate array
and aren't here. [The hardware](#the-hardware) and [how it is checked](#how-it-is-checked) are at the end.

## The ROMs

The machines' ROMs come from [the ROM library](Roms.md): from your own places, or the SDK's build. The debugger shows the
sources of the firmware, BASIC and AMSDOS where the machine runs them ([conversion log](conversions/AmstradCpc.md)).

With a launch's `roms` as `auto`, `sdk` or `dumps`, or a `romDirectory`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds them instead: dumps in `romDirectory`, else `RETROCORE_CPC_ROMS`, else
the cache's `cpc-roms/extract`, there or in the folder of MAME's set, or without them the SDK's build.

| Model | MAME's set | Files |
| --- | --- | --- |
| `464` | `cpc464` | `cpc464.rom`, and for the DDI-1 `cpcados.rom`, which is in the other two sets and in `cpc_ddi1` |
| `664` | `cpc664` | `cpc664.rom`, `cpcados.rom` |
| `6128` | `cpc6128` | `cpc6128.rom`, `cpcados.rom` |

### ROMs with symbols and no source

Each ROM also has a **symbol file**, in [`Roms/Symbols`](../src/Retrocore.Machines.Cpc/Roms/Symbols), with its names,
documentation and addresses but none of its instructions. Where the source isn't there, the debugger makes a listing
from the file and the installed ROM, and stops, steps and sets breakpoints in it. The part of the firmware that it
copies to the RAM has its names and lines there. A source of your own, such as `Sdk\Roms\Cpc\Basic\Basic.asm` with the
files it includes in Retrocore's data folder, is used in place of either. [The Apple II
guide](Apple2.md#roms-with-symbols-and-no-source) has the rules, which are the same here.

`Retrocore.Debug --symbols cpc <folder>` makes the files again after a change to a source.

## Launching

`"machine": "cpc"` starts the 6128, and with another `model` that one. Start Machine and the Desktop's machine list have
all three.

| Option | What it does |
| --- | --- |
| `model` | `6128` (the default), `664` or `464` |
| `diskInterface` | `true` fits a 464 with the DDI-1 and two drives, as `disks` do |
| `disks` | Up to two [disk](#disks) images for drives A and B |
| `cassette` | A `.cdt` or `.tzx` [tape](#tapes) or a `.wav` recording |
| `basic` | A [BASIC program](#locomotive-basic), such as `game.locomotive.bas`, to load and run |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `printer` | A [printer](Printers.md) on the printer port |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the firmware runs before a program loads: 1.5 seconds, which takes BASIC to its prompt, and 0 with no program |

A program or source file goes in RAM at `$4000` unless it says otherwise, from `$0040` up. The firmware's variables and
jump block are from `$B100` to `$BFFF` and the screen after them, so a program that uses the firmware stays below `$B100`. A project targets the machines as `cpc464`, `cpc664` and `cpc6128`, in the `bare` environment.

The program starts as the firmware's `MC START PROGRAM` starts one, in place of BASIC: both ROMs off, the firmware set up
afresh, interrupts on and an empty stack. A `RET` from it restarts the computer. The firmware's calls, such as
`CALL $BB5A` to print a character, work from there. It first looks at the keyboard 256 interrupts after that, about
0.85 seconds, so a key let go before then is missed.

The debugger's hardware list says which arrangement a 6128's banks are in, and its memory view shows what the Z80 reads,
ROM or RAM, at each address.

## Locomotive BASIC

A listing with a name such as `game.locomotive.bas`, or a first line of `REM retrocore locomotive`, is Locomotive BASIC. VS
Code colors it and checks it as you type, and a launch's `basic` option loads it and types `RUN`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Squares",
    "machine": "cpc",
    "model": "6128",
    "basic": "${workspaceFolder}/squares.locomotive.bas"
}
```

A word is found where it stands alone, in either case, so `total` is a name, and so is `printa`. The 464's BASIC 1.0 lacks
`COPYCHR$`, `CURSOR`, `DERR`, `FILL`, `FRAME`, `GRAPHICS` and `MASK`, which are names there; the editor takes them as 1.1's
words.

The BASIC thread has breakpoints on lines and statements, steps, GOSUBs on the call stack, FOR loops, and the variables
and arrays, which can be changed. What `AFTER`, `EVERY`, `ON SQ` and `ON BREAK` call is on the call stack too, with what called it.
Set Next Statement moves to another statement, and the BASIC filters stop at errors, STOP, END, a break and the program's
end. An error that `ON ERROR GOTO` takes counts as handled. For a real number's overflow or division
by zero BASIC only prints a message and goes on, so the debugger doesn't stop there unless `ON ERROR GOTO` is on. A statement after `THEN` or `ELSE`
runs as a part of its `IF`, so a step goes past both.

Names are shown in capitals with their type's sign, as `N$` and `TOTAL%`, and a real's `!` only after a `DEFINT` or
`DEFSTR` for its letter. The Debug Console works out expressions with the ROM's own arithmetic, to the last bit but for
functions such as `SIN` and `LOG`, which can differ in the last digit. `PEEK` reads the RAM, as BASIC's own does. Functions
that read or change the machine, such as `RND`, `INKEY$`, `JOY` and `TEST`, aren't available there, nor is `DEC$`. While
BASIC is at its prompt, **Retrocore: Open BASIC Program** edits the program in memory.

The debugger knows the three models' own ROMs. With another in BASIC's place there is no BASIC thread.

## Disks

The 664 and 6128 have two drives of 3-inch disks, 40 tracks on a side: A, their own, and B, the external one. The 464 has
them on the DDI-1 disk interface. `disks` puts images in them, and **Insert** and **Eject** change them while the machine
runs. A 3-inch disk turned over is another image.

- [`.dsk`](DiskImages.md#cpc-and-spectrum-3-dsk-images), `.ipf`, IMD, DMK and [HFE](DiskImages.md#hfe-images) images and
  [flux captures](DiskImages.md#flux-captures) go in. A changed disk saves as `.dsk`, IMD, DMK or HFE.
- In BASIC `CAT` lists the disk, `RUN"name"` starts a program, and `SAVE"name"` and `LOAD"name"` use it. The names are
  AMSDOS's. BASIC can't format a disk: CP/M does.
- `|CPM` starts a disk with CP/M on it: CP/M 2.2 on any of them, and CP/M Plus on the 6128. `|` is Shift+`@` on a CPC and
  `|` on the PC.
- [`retrocore media`](DiskImages.md) and the desktop app's image explorer list a disk's files and change them. AMSDOS's disks are CP/M's. A
  BASIC program or a binary file that AMSDOS saved starts with its header of 128 bytes, and one without a header is text to
  AMSDOS, so a listing saved as text can be put on a disk and run.
- The Desktop opens a CPC's `.dsk` or `.ipf` on the 6128, and types what starts its program: `|CPM` for a system
  disk with CP/M and its commands, else `RUN"DISC"` or `RUN"DISK"` when the disk has a program of that name, or `RUN"` and the
  name when `CAT` shows just one program: a `.BAS`, or if there is none, one without a type, or if there is none, a `.BIN`. With more it
  leaves the choice to you. A `.dsk` whose first
  track has a sector 1 is a Spectrum +3's to it, unless it has just sectors 1 to 8, as the CPC's IBM format has.

## Tapes

The Desktop opens a `.cdt` on the 464, types `RUN"` and presses the key that BASIC asks for. In VS Code type `RUN"` and
Enter, then any key. BASIC on a computer with disk drives needs `|TAPE` first, which turns its commands to the recorder,
and `|DISC` turns them back.

- The computer runs the recorder's motor, so the tape moves only while a program wants it to.
- A `.cdt` tape is the Spectrum's `.tzx` format by another name, and its times are the Spectrum's. One with a CSW recording
  in it (block `$18`) is refused.
- **Record** takes what is written to the tape, as a `.cdt` or `.tzx` file by the name you give. `SPEED WRITE 1` makes
  BASIC write twice as fast.

Of the 39 tapes tried from MAME's `cpc_cass` list, 36 load on a 464 up to the program's title or its first question. The
other three do no better on MAME's: two reset the computer (*Bomb Jack*, whose other copy loads, and an *Elite*), and
one's first record can't be read (an *R-Type*).

## The keyboard

A PC's letters, digits and signs type the CPC's, and `` ` `` and £ type theirs. The other keys are:

| PC | CPC |
| --- | --- |
| Esc | ESC, which pauses a BASIC program, and pressed again breaks it |
| F1 to F9, F10, or VS Code's buttons | The function keys f1 to f9, f0 |
| Insert | COPY |
| Home | The small ENTER |
| End | CAPS LOCK |
| Backspace, Delete | DEL, CLR |
| Arrows | The cursor keys |

The display has buttons for ESC, COPY, the small ENTER and CAPS LOCK.

## Joysticks

The first game controller is joystick 1 and a second is joystick 2, which the firmware calls 0 and 1. The first button is
fire 2, the one that an ordinary joystick has, and the second is fire 1. The **Joystick** button puts one on the numeric keypad.

## Printing

The printer port takes one of [the printers](Printers.md) by the `printer` option, or a file named with **Record** for the
characters as they are sent. `PRINT #8` and `LIST #8` print. With neither, the port's `BUSY` line is on, as on a CPC with
nothing plugged in, and they wait until there is one. The port has seven data lines, so a character's eighth bit is
always 0: a printer's graphics lose their bottom or top row, and codes from 128 up can't be sent.

## The picture

The frame is 768 by 544 dots, each of mode 2's: 640 by 400 with a border. Mode 0 has 160 dots across in 16 colors, mode 1
320 in 4 and mode 2 640 in 2, of 27 colors. The debugger's screen text is what the firmware's characters show, in any two
pens, and a space for any other square. A program that gives the 6845 characters of another height
than eight lines has no screen text.

## The hardware

From the *CPC 464/664/6128 Firmware* manual (SOFT 968), Appendix XII, and the service manuals' circuit diagrams.

| Part | What it does | Class |
| --- | --- | --- |
| CPU | A Z80A at 4 MHz, a quarter of the 16 MHz crystal. The gate array holds its WAIT, so that it uses the memory or a port in one T-state of every four | `Retrocore.Cpu.Z80`, `CpcMachine` |
| Memory | 64K of RAM, or 128K, with the firmware's ROM over the first 16K and BASIC's or the disk interface's over the last, for reading only | `CpcBus` |
| Banks | The 6128's PAL: eight arrangements of its 16K blocks. The picture is always from the first 64K | `CpcBus` |
| Video | 160, 320 or 640 dots by 200 in 16, 4 or 2 of 27 colors, at an address and with a frame that the 6845 has, and a border | `CpcVideo`, `CpcBeam`, `Hd6845S` |
| Monitor | A beam that follows the syncs, so that a picture whose syncs move slides, bends or rolls | `CpcMonitor` |
| Interrupt | The gate array's, at every 52nd line, six a frame, in step with the vertical sync | `CpcVideo` |
| Sound | An AY-3-8912 at 1 MHz: channel A on the left, C on the right and B on both | `CpcAudio`, `Ay38910` |
| Keyboard | Ten rows of eight keys, two joysticks among them, chosen by the 8255 and read through the sound chip | `CpcKeyboard` |
| Printer | A latch of seven bits and the strobe, with `BUSY` read back, on without a printer | `CpcBus`, `ParallelPort` |
| Disks | A µPD765A with no interrupt and no DMA, for two drives of one side | `Upd765FloppyDrives` |
| Cassette | A level out, a level in and the motor, through the 8255 | `CpcCassette`, `CpcTapeListener`, `SpectrumTapePlayer` |

The video and the sound [run on demand](OnDemandDevices.md). They count their microseconds, and do the work when a port,
the debugger or the window looks at them or something changes them, when a write reaches RAM that the 6845 may be showing,
and before the gate array could ask for an interrupt or a block of sound is full.

The 6845 is Hitachi's HD6845S, which the diagrams have. Later boards have other makers', which differ in what programs that
change it in the middle of a frame can do. `Hd6845S` is for such programs: it settles what the next line is where the chip
does, in the first three characters of a line, and takes each write in the character that it comes in. The other machines
with a 6845, but for the BBC Micro, keep the shared `Crtc6845`, which is the same for a program that sets the registers and
leaves them, to a display and syncs that end before the lines and the frame do, none of them 0 wide or high, without
interlace.

What the gate array, the chip and the monitor do within a line is from Longshot's *Amstrad CPC CRTC Compendium*, version
1.11, whose CRTC 0 this is, and the classes' remarks say what is from where:

- A byte that the Z80 puts out reaches the chips a T-state into the third microsecond of an `OUT (C),r`, and as the last
  starts of an `OUTI`.
- The gate array shows two bytes as it reads the next two, so a sync comes a microsecond before the character it is in.
- A color shows from the middle of the character that is going out.
- A mode is taken two microseconds into the horizontal sync, or as it is written in the four after.
- The mode changes at the fifth dot of a character, in the middle of a byte. The byte has been shifted by then as far as
  the old mode needed, with zeros behind it as in a gate array 40010, and the new mode takes the rest of its pens from that.
- The picture is black from the fourth dot of a character as the horizontal sync starts, for as long as it lasts, and for 26
  lines from the vertical sync.
- Mode 2's dots are one to the left of the other modes'.
- In interlace sync and video mode the raster counter counts as ever, and each line shows twice its count, or one more in
  the odd field. When R9 is odd they swap on every other row, as it starts. A write of R8
  changes what R9 is compared with at once and what is shown on the next line.
- The interrupt reaches the Z80 as a `NOP`'s third T-state starts, too late for a `DEC DE` that ends in that microsecond.

The monitor is a model of the one in the photographs that Longshot published with the SHAKER tests. How far a sync pulls the
picture is measured from them and is approximate.

Two things about the interrupt's counter were measured with programs run on MAME, and are in `CpcVideo`'s remarks:

- The counter of lines must have reached 32 for the vertical sync to interrupt as it starts the counter again. The
  manual doesn't say how many.
- The mode byte's bit 4 clears the whole counter, where the manual has it clear the top bit, as an acknowledge does.

## How it is checked

`CpcOracleTests` runs MAME's `cpc464`, `cpc664` and `cpc6128` next to this machine. They take the same instructions in
the same microseconds from power-on to the first interrupt; every instruction of `SpectrumInstructionProgram` takes as
long, run from RAM; 600 interrupts that a program puts off and moves about come on the same lines; and the first screens
are the same, as is one whose border, colors and mode change all through the frame. The differences left are MAME's own or
follow a document here:

- An `OTIR` or `OTDR` that repeats takes MAME a microsecond more than its T-states and the wait rule come to.
- MAME answers an interrupt in a microsecond less than they come to.
- MAME's interrupt comes 45 microseconds later in the picture than the firmware manual's 125 after the vertical sync.
- MAME draws the first pixel of each line of the picture in another pen, and half levels as `$60`, not `$80`.
- MAME's colors change as a character starts, not in its middle, and its mode 2 isn't a dot to the left. The photograph of
  SHAKER's screen A9 A has a color start on the half microsecond.
- MAME starts no vertical sync when R7 is written with the row that is being drawn after its first line. The photograph of
  screen DT I has the sync, as the Compendium's 16.4 does.

`CpcSoftwareTests` runs BASIC on each model, saves, lists and runs a program with AMSDOS, and starts CP/M 2.2 on a 664
and CP/M Plus on a 6128. Of 19 other disks tried on a 6128, 17 start their programs. One is the second side of a game,
with nothing to start, and one, *Bubble Bobble*, stops at an empty screen on MAME's 6128 too. It also reads and changes
the files of MAME's `cpc_flop` list, and has AMSDOS run a file written here and the other way around; `CpcVolumeTests`
makes disks of the three formats. The Desktop knows what to type for 192 of that list's 235 disks. `CpcTapeTests` saves
a program and loads it back at both of BASIC's speeds, `LocomotiveBasicTests` and `LocomotiveMemoryTests` have the 464's
and 6128's ROMs store and list lines, work out over 400 expressions and make variables beside the debugger's own code,
`LocomotiveBasicDebuggingTests` run programs on all three, and `CpcDebugTargetTests` launches the machines and has the
Desktop load a tape.

`Hd6845STests` and `CpcBeamTests` check the rules of the 6845, the gate array and the monitor within a line, a register at a
time. They came from running SHAKER 2.7, Longshot's tests of the CPC's 6845, whose 472 screens for CRTC 0 were compared with
the captures of another emulator that he published with them, and those that differ with his photographs of a real CPC. The
disk isn't needed for the tests here.

## Documents

In the plans repository, `RetroCore/assets/docs/cpc`; its `README.txt` says where each came from. The first is the one
the machine follows.

- SOFT 968, the *CPC 464/664/6128 Firmware* manual, whose Appendix XII is the hardware
- The service manuals of the 464, 664, 6128 and the DDI-1, with the circuit diagrams
- SOFT 158A, the disk interface's firmware: AMSDOS, and the disks' formats
- SOFT 157, *Amstrad BASIC: The Complete Technical Specification*
- *The Anatomy of the CPC's*, with the gate array's pins
- Longshot's *Amstrad CPC CRTC Compendium*, version 1.11: what each maker's 6845, the gate array and the monitor do as a
  program changes the registers

The ROMs are in `RetroCore/assets/cpc-roms`, and MAME's cassettes and disks in `RetroCore/assets/cpc-media`. Amstrad's
permission for its ROMs in emulators covers the CPC's, but says that parts of them are Locomotive Software's, whose
permission is needed too.
