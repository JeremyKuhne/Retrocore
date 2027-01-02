# The Kaypro II and Kaypro 4

Retrocore's Kaypro II is [`KayproMachine`](../src/Retrocore.Machines.Kaypro/KayproMachine.cs): Non-Linear
Systems' 1982 luggable, a 2.5 MHz Z80 with 64K of RAM, an 80-by-24 green screen, a serial keyboard and two
single-sided double-density drives, running CP/M 2.2. It is also the first Kaypro 4 (1983, which Kaypro's manuals call
the 4/83): the same machine with a revised monitor ROM and double-sided drives. The monitor ROMs, character generator,
CP/M and MBASIC 5.21 are documented SDK sources, so stepping into any of them debugs at its source; the disks CP/M and
its programs run from are images you supply. This guide covers what it emulates and how to debug on it, MBASIC included.

## The machine

| Part | Addresses or ports | Emulated |
| --- | --- | --- |
| Monitor ROM | `$0000`-`$07FF`, while banked in | The Kaypro II's 81-149C, or the Kaypro 4's 81-232, which goes on to `$0FFF`, from [`Kaypro2.asm`](../src/Retrocore.Machines.Kaypro/Roms/Kaypro2.asm). The rest to `$2FFF` reads zero then; writes there are lost. |
| Video RAM | `$3000`-`$3FFF`, while banked in | 24 lines of 80 characters, each line 128 bytes apart. |
| RAM | `$0000`-`$FFFF` | 64K. The ROM and video RAM bank over its first 16K while the system port's bit 7 is set. |
| Baud rate generators | Ports `$00` (serial), `$0C` (keyboard) | The serial port receives at its rate; what it sends goes at once, and the keyboard's line runs as fast as the program reads it. |
| Z80 SIO | Ports `$04`-`$07` | Channel A the RS-232 port, the `serial` device, channel B the keyboard. Data at `$04`/`$05`, control at `$06`/`$07`. |
| General-purpose PIO | Ports `$08`-`$0B` | Port A the Centronics printer's data, which the `printer` device takes as bit 4 of the system port strobes it. |
| FD1793 | Ports `$10`-`$13` | Status and command, track, sector and data. |
| System PIO | Ports `$1C`-`$1F` | Port A the system port. |

Each device answers in its group of four ports; every other port reads `$FF` and ignores writes.

**Interrupts.** The SIO and the two PIOs make up the Z80's daisy chain, though only the PIOs interrupt here, in bit
control mode; the SIO never does, which the ROM, CP/M and MBASIC never ask of it. The machine ends the service of the
highest-priority interrupt when the Z80 fetches `ED` and then `4D` (RETI) as opcodes, as on the Model II, and as there,
what the chips do with an `ED` and a `4D` that are not one RETI is unverified ([the Model II's bus
timing](Trs80Model3And2.md#bus-timing-and-reti)).

**System port.** Bit 7 set banks the ROM and video RAM in, bit 6 set turns the drive motors off, bit 5 set selects
single density, bit 4 strobes the printer, bit 3 reads set while the printer is ready, bit 2 set selects side 1 of the
Kaypro 4's drives (it does nothing on the Kaypro II), and bits 1 and 0 select drives B and A. The system PIO drives the
bits once the ROM sets it to bit control mode; at reset the port reads `$80`, the ROM banked in.

**Disks.** The FD1793 is the shared Western Digital controller
([`WesternDigitalFloppyDiskController`](../src/Retrocore.Machines.Chips/WesternDigitalFloppyDiskController.cs)) at
5¼-inch timing. Its interrupt and data requests reach the Z80's NMI only while the Z80 is halted, which is how the ROM
moves each byte: `HALT`, then `INI` or `OUTI` when the NMI wakes it. The NMI vector, `$0066`, is a `RET` in the ROM, and
the ROM puts one in RAM there before it banks the ROM out to transfer. A disk is 40 tracks of ten 512-byte sectors
numbered 0-9: a raw image is 204,800 bytes (`.img` or `.dsk`); IMD, DMK and [HFE](DiskImages.md#hfe-images) images hold
single density too, and [flux captures](DiskImages.md#flux-captures) are read. The Kaypro 4's double-sided images are
409,600 bytes, side 1's sectors numbered 10-19, and it takes Kaypro II disks as well: its ROM looks for side 1's sectors
when it first selects a drive. A Kaypro II reads only side 0 of a double-sided disk. The 1984 Kaypros, which are other
machines with their system port at `$14`, have the same disks, but their CP/M doesn't start here. `retrocore media`
([disk images](DiskImages.md)) reads both machines' disks in any of these formats, and `--cpm` ([CP/M's
files](Apple2.md#slots-and-cards)) the raw images. Disks save back as raw images, IMD, DMK or HFE, an IMD, DMK or HFE
image in its own layout.

**Screen.** Each character cell is 7 dots wide and 10 scanlines high, the character generator giving the middle
five dots of its top eight. The display inverts a code's bit 7 before it addresses the character generator, whose
first half is blank, so a code with bit 7 set blinks: that is the ROM's cursor. Codes `$00`-`$1F` are the Greek
letters that ESC G shows for lowercase letters.

**Keyboard.** A serial device on the SIO's channel B. Typed codes go to the SIO one at a time, each a little after
the program reads the last, so typing ahead and pasting lose nothing. The cursor keys send `$F1`-`$F4` (up, down,
left, right), which the ROM's `KEYBOARD_IN` translates to `$80`-`$83`. A `$04` the program sends the keyboard sounds
its bell, 450 Hz for 283 ms. The keyboard's 8048 also clicks for each key (10 ms) until it is sent a `$08`, and clicks
again after a `$00`; a `$02` is a shorter beep (110 ms), and it answers a `$10` with `$AA`. Kaypro's manuals name only the
bell: the rest is from reading the 8048's program ([`KayproSpeaker`](../src/Retrocore.Machines.Kaypro/KayproSpeaker.cs)).
Here a key clicks as the program is given its code, so one typed ahead clicks when the program gets to it.

**Serial port.** What the SIO's channel A sends goes to the `serial` device's file, and what the host types in its
terminal or sends from a file comes in at the line's rate: the baud rate in port `$00` and the SIO's clock divider, data,
parity and stop bits, which the ROM sets to 300 baud, 8 bits, no parity and 1 stop bit. Each character waits until the
program has read the last, as a line with flow control would, so none is lost, and all wait while the receiver is off.
CP/M reads the port as `RDR:`, so `PIP B:NAME.TXT=RDR:` takes a text sent to it up to a `^Z`. A text
file sent as its bytes keeps CP/M's CR LF; sent as text, its lines end with CR alone.

## The SDK's sources

| Source | Covers |
| --- | --- |
| [`Kaypro2.asm`](../src/Retrocore.Machines.Kaypro/Roms/Kaypro2.asm) | The 81-149C monitor ROM, and with `MODEL = 4` the Kaypro 4's 81-232: the CP/M-style entry points, the SIO and PIO set-up, the boot, the disk routines (blocking and deblocking with Digital Research's Appendix G algorithm and names), the transfer routines it copies to the top of RAM, the keyboard, serial and printer drivers and the screen driver with its escape sequences. |
| [`Kaypro2CharacterGenerator.asm`](../src/Retrocore.Machines.Kaypro/Roms/Kaypro2CharacterGenerator.asm) | The 81-146A character generator, a glyph a row of dots at a time. |
| [`Cpm/`](../src/Retrocore.Machines.Kaypro/Roms/Cpm) | CP/M 2.2 as it is on Kaypro's system disk, byte for byte: [`Ccp.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/Ccp.asm), the command processor at `$E400`; [`Bdos.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/Bdos.asm), the BDOS at `$EC00`, in six modules; [`KayproBios.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/KayproBios.asm), Kaypro's BIOS at `$FA00`; and [`KayproBootRecord.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/KayproBootRecord.asm). The CCP and the BDOS are Digital Research's published source with the SDK's names and comments, and the BIOS was worked out from the disk. [Its log](conversions/Cpm.md) has the decisions and what was found. |
| [`Mbasic/Mbasic.asm`](../src/Retrocore.Machines.Kaypro/Roms/Mbasic/Mbasic.asm) | MBASIC 5.21 for CP/M, `$0100`-`$5FFF`, assembling to a program compatible byte for byte with MBASIC.COM. The root includes 19 modules in address order, following the modules of [GW-BASIC's MIT-licensed source](https://github.com/microsoft/GW-BASIC): the tables and variables, the interpreter, statements, evaluator, LIST, the math package, PTRGET, the console and PRINT USING, strings, the line editor, the disk files and the CP/M file layer, and start-up. The modules are in the maintained style, with Microsoft's names, from GW-BASIC's source and Level2.asm, in `Also:`. Every routine is documented; [its naming log](conversions/Mbasic.md) says which names are the SDK's own and which Microsoft names are in doubt. |

`KayproTests` and `KayproCpmTests` pin each source by SHA-256, so the tests need no dumps, and compare them byte for
byte with the dumps in `RETROCORE_KAYPRO` (`81-149c.rom`, `81-232.rom`, `81-146a.bin`, CP/M on `cpm22-rom149.img`, and
MBASIC.COM on `MBasic.img`) when they are there.

### The ROM with symbols and no source

Each monitor ROM also has a **symbol file**, in [`Roms/Symbols`](../src/Retrocore.Machines.Kaypro/Roms/Symbols), with
its names, documentation and addresses but none of its instructions. Where the source isn't there, the debugger makes a
listing from the file and the installed ROM, and stops, steps and sets breakpoints in it. The routines that the ROM
copies to the top of RAM have their names and lines there. A source of your own, `Sdk\Roms\Kaypro\Kaypro2.asm` in
Retrocore's data folder, is used in place of either. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has
the rules, which are the same here.

`Retrocore.Debug --symbols kaypro <folder>` makes the files again after a change to a source.

## Launching

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Kaypro II: MBASIC",
    "machine": "kaypro2",
    "disks": ["${env:USERPROFILE}/Retrocore/Test Media/kaypro/cpm22-rom149.img", "${env:USERPROFILE}/Retrocore/Test Media/kaypro/MBasic.img"],
    "command": "B:MBASIC",
    "basic": "${workspaceFolder}/squares.mbasic.bas"
}
```

| Option | Does |
| --- | --- |
| `model` | `2` (the default), the Kaypro II, or `4`, the Kaypro 4. |
| `disks` | Images for drives A and B. Drive A needs a CP/M system disk for the model to boot. |
| `command` | A CP/M command typed at the first prompt, such as `B:MBASIC`; `MBASIC` when the launch has `basic`. |
| `basic` | An MBASIC program, `.mbasic.bas`: once MBASIC is at its prompt the program goes into memory, and RUN starts it. |
| `roms` | The sets and chips of [the ROM library](Roms.md), which the ROMs come from without it too. Or `auto`, `sdk` or `dumps`, for [the older rule](Development.md#roms-dumps-or-the-sdks-build): whether the ROMs are the SDK's builds or MAME's dumps. `auto` takes the dumps from `romDirectory`, else `RETROCORE_KAYPRO_ROMS`, else the cache's `kaypro` folder (under `RETROCORE_CACHE` or `~/Retrocore`) when the monitor's dump is there, and otherwise the builds; `dumps` refuses the launch without them. |
| `romDirectory` | Chip dumps to run, by that rule, which must hold the monitor's: `81-149c.u47` or `81-149c.rom` (`81-232.u47` or `81-232.rom` for the Kaypro 4), and `81-146.u43` or `81-146a.bin` (built when it is not there; one of the wrong size fails the set, as the monitor's does), in it or in its `kayproii` or `kayproiv` folder. `rom` names another monitor dump. |
| `bootSeconds` | Machine time to run the ROM before the debugger takes over (0 by default). |
| `fastDisk` | Runs unthrottled while the disk controller is busy (true by default). |
| `sound` | `speaker` (the default) or `off`: what the display panel plays, the keyboard's bell and key clicks. Sound plays in time only at the machine's real speed. |
| `printer`, `printerSpeed`, `printerLayout`, `printerFonts`, `printerPaper`, `printerDensity` | `mx80`, `fx80`, `jx80` or `fx850` puts one of Epson's printers on the printer port, `gemini10x` a Star Gemini-10X, `ml80`, `ml82a` or `ml83a` an Okidata Microline, `centronics779` a Centronics 779, and `dmp100` Radio Shack's DMP-100, printing at its own speed (`real`, the default) or as fast as characters come (`full`). `printerLayout` is for its Word documents, and `printerDensity` is the 779's characters to the inch. See [Printers](Printers.md). |

## Debugging

The CPU thread steps through the monitor ROM in `Kaypro2.asm`, including the transfer routines where the ROM copies
them, through CP/M under `Cpm/`, and through MBASIC under `Mbasic/`. Each statement applies wherever memory holds the
bytes it assembled to, so a disk with another version of CP/M shows no source for what differs.
Function breakpoints take the sources' names, such as `READ`, the ROM's disk read that CP/M's BIOS calls, or
`SearchNext`, the BDOS's. Names are found in any case, but the spelling given wins: `read` is CP/M's. In the call stack,
a frame that a BDOS call made says which, as `(BDOS 15, OPEN_FILE)` after its name. Retrocore
Memory has banks for the RAM under the ROM, the ROM and video RAM, so they can be read and written whichever is
banked in.

While MBASIC is in memory, a **BASIC** thread runs beside the CPU's, as on the TRS-80 and the Apple II: breakpoints
and steps by statement, the GOSUB call stack, variables (names up to 40 characters, integer, single, double and
string) and arrays, FOR loops, BASIC expression watches, and stops at RUN, errors (with MBASIC's messages; ON ERROR
GOTO's handled errors on their own filter), STOP, END, the end of the program and Ctrl-C. BASIC's memory is read
from RAM even while the BIOS has the ROM banked in.

## MBASIC files

`.mbasic.bas` files are MBASIC source. The dialect's CRUNCH and LIST are MBASIC's own: reserved words must be set
apart from names, numbers are stored in binary (line numbers, integers, singles and doubles in Microsoft's format,
`&H` and `&O` constants), `ELSE` is stored as `:ELSE`, an apostrophe as `:REM'`, and `WHILE` with a plus after it.
`MbasicOracleTests` check them against MBASIC itself on the emulated Kaypro, for lines typed at it and for the
programs on its disk.

A double-precision constant has MBASIC's bits, its rounding included: `8.7388#` is stored a little high, so MBASIC lists
it as `8.738800000000001#`, which is another number when it is typed again. The editor lists a number as MBASIC does when
that reads back the same, and otherwise in others that do, here `8.7388#`.
For a few numbers of over 20 digits it finds none, and lists the line's bytes.
