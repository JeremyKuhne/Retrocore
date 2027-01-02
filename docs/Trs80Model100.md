# The TRS-80 Model 100 and Tandy 102

Retrocore's Model 100 is [`Trs80Model100Machine`](../src/Retrocore.Machines.Trs80Model100/Trs80Model100Machine.cs): an
OKI 80C85, the 32 KB ROM with Microsoft BASIC and the built-in TEXT, TELCOM, ADDRSS and SCHEDL, 8 to 32 KB of RAM, an
option ROM socket, the 240x64 LCD, the keyboard, the uPD1990AC clock, and the 81C55 that ties them together. It runs the
ROM you supply, or the SDK's build of it, boots to its menu and runs BASIC, keeps its RAM between sessions as the
battery does, saves and loads tapes, sounds its buzzer, and prints and talks on its RS-232 port to files on the host.
It also uses a Tandy Portable Disk Drive (TPDD or TPDD-2) on that port. This guide covers what it emulates and how to
debug on it, and [the documents](#the-documents) its facts come from. [The backlog](backlog/Trs80Model100.md) lists the
remaining hardware and the Model 100's relatives.

## The ROM

The ROM is Microsoft's and Tandy's, so its dumps are not part of Retrocore, but the SDK's source
([`Model100.asm`](../src/Retrocore.Machines.Trs80Model100/Roms/Model100.asm)) builds either model's, byte-identical to
the US dumps. [The ROM library](Roms.md) finds it: in your own places, or as the SDK's build.

With a launch's `roms` as text, a `romDirectory` or a `rom`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds it instead: `sdk` builds it from the source (in `sdkRoms`, or
beside the host); `dumps` takes the user's dump; `auto` takes the dump `rom` or a named folder
gives; with neither, the cache's when it loads, else the SDK's build. A launch finds the dump as:

- `rom`: the ROM's file, as a path or a name in the ROM's folder (with `roms` `auto` or `dumps`, not `sdk`);
- otherwise in the ROM's folder, `romDirectory`, else the folder named by `RETROCORE_TRS80M100_ROMS`, else the
  cache's `trs80m100-roms` (`%USERPROFILE%\Retrocore`, or `RETROCORE_CACHE`), or in its `trs80m100`, `tandy102` or
  `trs80m100-roms` folder, under MAME's names, `m100rom.m12` for the Model 100 and `m102rom.m12` for the Tandy 102,
  or as `m100.bin` (`m100rom.bin`) and `t102.bin` (`t102_rom.bin`, `m102rom.bin`).

A `romDirectory` or `RETROCORE_TRS80M100_ROMS` that names a folder must hold the dump; only the cache's folder falls
back to the SDK's build when the dump is not there or cannot be read (not 32 KB, say). The model's dump is the one
looked for, so a cache holding only the Tandy 102's gives a launch without `model` the SDK's Model 100. The Hardware
view's ROM row says when the ROM was built. An edited copy of the source, in `sdkRoms`, builds and runs with its
edits, and the debugger maps it.

`model` picks which: `100` (the default) or `102`. The dumps known here are the US Model 100's (CRC32 `730a3611`)
and the US Tandy 102's (`08e9f89c`), as MAME has them; other 32 KB ROMs, such as the regional and Y2K-patched ones,
run as well.

## The machine

| Part | Addresses or ports | Emulated |
| --- | --- | --- |
| CPU | | The 80C85 at 2.4576 MHz, state for state ([`Retrocore.Cpu.I8080`](../src/Retrocore.Cpu.I8080)). |
| ROM | `$0000`-`$7FFF` | The main ROM, or the option ROM while port `$E0` bit 0 is set. |
| RAM | `$8000`-`$FFFF` | 8, 16, 24 or 32 KB (`ramKilobytes`, 32 by default), filled down from `$FFFF`. Addresses below it read `$FF` and lose writes. |
| 81C55 | Ports `$B0`-`$BF` | [`Pio8155`](../src/Retrocore.Machines.Chips/Pio8155.cs): ports A and B strobe the keyboard and select the LCD drivers; port A also drives the clock; port B turns the power off and drives the buzzer; port C reads the clock. Its timer can drive the buzzer. |
| LCD | Ports `$F0`-`$FF` | Ten HD44102 drivers ([`Lcd44102`](../src/Retrocore.Machines.Chips/Lcd44102.cs)); even ports take instructions and give status, odd ports display data. |
| Keyboard | Ports `$E0`-`$EF` (the ROM reads `$E8`) | The 9x8 matrix ([`Trs80Model100Keyboard`](../src/Retrocore.Machines.Trs80Model100/Trs80Model100Keyboard.cs)). |
| Clock | Port A, port C, `$E0` bit 2 | The uPD1990AC ([`Rtc1990`](../src/Retrocore.Machines.Chips/Rtc1990.cs)); its TP output drives RST 7.5 at 256 Hz. |
| Option ROM | `$0000`-`$7FFF` | Up to 32 KB (`optionRom`); an empty socket reads `$FF`. The Model 100's ROM looks for `TC` at its `$0040` (the 102's for `AB`), then takes a name for the menu from `$0042`-`$0047`. `CALL 63012` (`$F624`) starts it from BASIC. |
| UART | Ports `$C0`-`$CF`, `$D0`-`$DF` | The IM6402 ([`Uart6402`](../src/Retrocore.Machines.Chips/Uart6402.cs)), clocked by the 81C55's timer, on the RS-232 connector or the modem as port B bit 3 picks ([`Trs80Model100Serial`](../src/Retrocore.Machines.Trs80Model100/Trs80Model100Serial.cs)); its received data drives RST 6.5. |
| Printer | Port A, `$E0` bit 1, port C | The parallel printer port: the byte on port A as STROBE goes active. |
| Disk drive | The RS-232 connector, port C bits 4 and 5 | A Portable Disk Drive or Portable Disk Drive 2 ([`Trs80Model100DiskDrive`](../src/Retrocore.Machines.Trs80Model100/Trs80Model100DiskDrive.cs)) with a `.pdd1` or `.pdd2` disk or a host folder, plugged in while it holds one. |

The cassette, the buzzer, the RS-232 port, the printer and a Portable Disk Drive are connected (see
[The cassette](#the-cassette), [Sound](#sound), [The serial port and printer](#the-serial-port-and-printer) and
[The disk drive](#the-disk-drive)). The modem (`$A0`) has no telephone
line and the bar-code wand is not there.

**The CPU and interrupts.** The clock's TP drives RST 7.5, whose handler at `$003C` scans the keyboard every third
time (about every 11.7 ms), blinks the cursor and counts down to the automatic power-off. RST 6.5 is the UART's
received data. TRAP and RST 5.5 are not driven yet. SID is the cassette's input, and SOD its output.

**The LCD.** Ten HD44102 column drivers, five across the top half of the panel and five across the bottom. Each holds
four pages of 50 columns of 8 dots, bit 0 the top dot; the rightmost two show 40 of their columns. Port A's bits
select drivers 0-7 and port B's bits 0 and 1 drivers 8 and 9, and several can be selected at once. An instruction
byte sets the page (bits 6-7) and column (bits 0-5), turns the display on or off, picks counting up or down, or sets
the start page; each data byte moves on a column. The first read after setting an address is a dummy, as on the
chip. The ROM keeps a copy of the screen's 40x8 characters at `$FE00`-`$FF3F`, which the debugger shows as the text.

**The keyboard.** A key pulls its row low in a read of port `$E0`-`$EF` (the ROM reads `$E8`) while its column is strobed low; column 8, from port B
bit 0, holds SHIFT, CTRL, GRPH, CODE, NUM, CAPS LOCK and PAUSE/BREAK. Typed keys are held for 50 ms and released for
50 ms, since the ROM takes a key once it has seen it on two scans in a row. For its first second or so after a cold
start the ROM ignores the keyboard, though its menu shows sooner.

**The clock.** The uPD1990AC counts seconds to month and the day of the week; the year is the ROM's, in RAM. A
command on C0-C2 is taken when STB rises; the register commands and the TP commands are held apart, as NEC's data
sheet has it. A cold start sets it to January 1 (the menu shows "Jan 01,1900"); `time` starts the chip at a time of
your choosing (the host's by default) when the machine is built, which a cold start then clears but a warm start
from a RAM image shows.

**Power.** Software turns the power off with port B bit 4 (BASIC's `POWER OFF`, or the automatic power-off): the CPU
stops, the panel goes blank, and RAM and the clock go on. The debugger's Reset does what the power switch and the
RESET button both do: the CPU starts at `$0000` with the devices reset, the ROM finds RAM valid, and it comes back
to the menu, or to where it was after `POWER OFF,RESUME`.
While running at normal speed, Desktop and the debug host pace the continuing device clock even with the CPU
powered off. Debugger cycle counts still count only CPU states; power-on does not rewind elapsed machine time.
Powered-off device ticks do not fetch instructions or repeat the stopped CPU's instruction tracking; an instruction the
power cuts off is abandoned, and power-on starts tracking afresh.

## Debugging

`"machine": "trs80-model100"` debugs a Model 100 or Tandy 102 with the same source debugging, cycle counts, memory
view and breakpoints as the other machines:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Model 100",
    "machine": "trs80-model100",
    "ramImage": "${workspaceFolder}/m100.ram"
}
```

- `model`: `100` or `102`;
- `rom`, `romDirectory`, `roms`, `sdkRoms`: the ROM, as above;
- `ramKilobytes`: 8, 16, 24 or 32;
- `optionRom`: an option ROM's file;
- `ramImage`: a file that keeps the RAM between sessions, as the battery does. When it exists, it is loaded before the
  power comes on, and the ROM carries on where it was; when it does not, the machine starts cold. The RAM is saved to it
  as the session ends or another launch replaces the machine, and at the recovery journal's checkpoints (every 30
  seconds) once it differs from the last save or the launch's, so a host that crashes loses at most what changed since
  the last (the RAM is written just before the checkpoint's disks are kept, so a crash between the two leaves it a
  checkpoint ahead of them); a session that keeps no journal (another session keeps the machine's) saves it only as it
  ends. Each save goes through a file beside it, so one that fails leaves the old image and can be tried again. The
  CPU's state is not kept, as it is not when the power goes;
- `coldStart`: start from empty RAM even when `ramImage` exists;
- `time`: the clock's start, such as `2026-11-26T09:30:00`;
- `files`: host files to put in RAM's directory, so the menu lists them (see [Files](#files));
- `cassette`: a WAV file's tape, or a `.ba`, `.do` or `.co` file's, to put in the recorder (see
  [The cassette](#the-cassette)); `fastCassette`, true by default, runs the machine as fast as it can while the motor
  moves a tape;
- `tpdd`: a `.pdd1` or `.pdd2` disk image, or a folder, to put in the disk drive (see [The disk drive](#the-disk-drive));
- `sound`: `speaker` (the default) plays the buzzer, `off` doesn't.

A `source` or `program` loads at `$E000` by default, once the ROM has had 3 seconds to set up its RAM
(`bootSeconds`), and can call the ROM: `RST 4` writes the character in A to the screen. The call stack follows
`CALL`, `RST`, and the 8085's TRAP and RST 5.5, 6.5 and 7.5, which push the program counter with no opcode fetch,
so a breakpoint in a program shows the RST 7.5 handler's interruptions above it. The registers are the 8085's, with
its flags by name.

**Keys.** Typed keys are ASCII, with Ctrl and a letter for CTRL; the arrows are the codes the ROM gives them (28-31),
and Pause is PAUSE; 8, 9 and 13 (Ctrl+H, I and M) are DEL, TAB and ENTER. The display panel's buttons are F1-F8,
LABEL, PRINT, PASTE, PAUSE and BREAK (PAUSE/BREAK with SHIFT), since VS Code keeps its F keys; the Desktop takes
F1-F8 from the keyboard. GRPH, CODE and NUM are buttons too (codes 141, 142 and 143), each held with the next key
typed, with its SHIFT if it has one: GRPH then `p` types the ROM's `$80`, CODE then `p` `$AC`, and NUM then `j` a 1.

**The display** is the LCD, a pixel to a dot, in its dark dots on a gray-green ground, and the ROM's screen copy as
text. The Machine view lists the ROM, the option ROM, the RAM and its image, the clock's TP, the power and the files
in RAM.

## Files

The Model 100 keeps its files in RAM: the menu lists RAM's directory, 27 entries at `$F962`, each a type, an
address and a six-letter name with its two-letter extension. `.BA` files are tokenized BASIC, `.DO` files text in CR
LF lines ending in `$1A`, and `.CO` files machine code with its start, length and entry. They lie in that order from
the bottom of RAM, so adding, changing or removing one moves those after it. Retrocore writes them as the ROM's own
`SAVE`, `SAVEM` and `OPEN` do, byte for byte.

- **At launch**, `files` lists host files: `.ba`, `.do` and `.co` files as the Model 100 holds them, BASIC text as
  `.bas` (tokenized as Model 100 BASIC; `game.model100.bas` becomes `GAME.BA`), and text as `.txt` (its lines ended
  with CR LF). The ROM runs to its menu, the files go into RAM, each replacing any of the same name in its
  place, and the menu is drawn again with them. With a `ramImage`, they are kept in it when the session ends.

  ```json
  "files": ["${workspaceFolder}/game.model100.bas", "${workspaceFolder}/notes.txt"]
  ```

- **In a RAM image**, the `retrocore` host's `--model100` command lists, copies out, adds and removes them:

  ```text
  retrocore --model100 files m100.ram [--json]
  retrocore --model100 extract m100.ram GAME.BA game.ba [--list]
  retrocore --model100 add m100.ram notes.txt [NAME.DO]
  retrocore --model100 delete m100.ram NOTES.DO
  ```

  `--list` writes a `.BA` file's listing instead of its bytes. A change is written back only when it succeeds. Like
  the ROM's `KILL`, `delete` refuses the program BASIC has open.

## The cassette

The ROM writes a tape through the 8085's SOD and reads one through SID, and port `$E0` bit 3 runs the recorder's
motor through its REM jack. A bit is one cycle: 2400 Hz for a 1 and 1200 Hz for a 0. A block starts with the motor's
wait to reach speed (about two thirds of a second; 0.64 s in a recording of `CSAVE`), then a leader of 512 `$55` bytes
and a `$7F`, eight bits each, most significant first; its bytes follow, each a start bit of 0 and eight bits, then a
checksum (the negated sum of its bytes, leaving out a header's kind and a data block's mark) and 20 zeros. A file is a
header block (`$D3` for `.BA`, `$9C` for `.DO`, `$D0` for `.CO`, the six-character name and ten bytes from memory the
ROM keeps them in: the length for `.BA`, the load address, length and entry for `.CO`) and its data: one block of
`$8D` and the program (without its zero link) or the bytes for `.BA` and `.CO`, and blocks of `$8D` and 256 bytes of
text, the last padded with `$1A`, for `.DO`.

Retrocore keeps a tape as its level changes, timed in the 80C85's cycles while the motor runs, and reads and writes WAV
files (8, 16, 24 or 32-bit PCM or 32-bit float in, 16-bit 44.1 kHz out). The tape moves only while the motor runs. SID
reads the tape's level inverted, as MAME's driver has it, and is high with no tape playing.

- **Playing:** `cassette` in the launch, or **Insert** on the cassette in the **Drives** view, puts a tape in: a WAV
  file's, or a file's (below). It plays from its start once the ROM runs the motor, as `CLOAD` does.
- **Files as tapes:** a `.ba`, `.do` or `.co` file, as the Model 100 holds it in RAM (Club 100's files, and
  `--model100 extract`'s), goes in as the tape `CSAVE`, `SAVE "CAS:"` or `CSAVEM` would write of it, so `CLOAD`, `OPEN
  "CAS:..." FOR INPUT` and `CLOADM` read it. The tape's name is the file's first six characters that are not spaces or
  dots, in capitals; a `.ba` file's lines end at its zero link and a `.do` file's text at its first `$1A`, and the
  header's bytes the ROM takes from memory and does not use are zeros. A text of a whole number of 256-byte blocks gets
  a block of `$1A` after it, which the ROM's `CLOSE` leaves out, so a reader finds its end; such a text the ROM saved
  reads to the block that is not its own. **Save As** a `.ba`, `.do` or `.co` file writes the last file of that kind on
  the tape, a recording's newest; from a tape that is not that file alone, such as a recording, it asks before keeping
  only the file. A file's tape saved as WAV is its sound.
- **Recording:** **Record** in the **Drives** view names the WAV file to write, which is written blank at once (a
  `.ba`, `.do` or `.co` file is refused: Save As makes one of a recording). The
  tape takes SOD's changes while the motor runs, as `CSAVE` runs it, and is a changed tape ([Devices.md](Devices.md)):
  **Save** writes it to the file, **Eject** and **Insert** ask about it first, and the recovery journal keeps its
  half cycles across a stop or a crash. The session's end writes the RAM image, not the recording.

Checked by hand against MAME 0.264 (2026-11-27): `CLOAD` read MAME's recording of a `CSAVE`, and MAME's `CLOAD`
read Retrocore's. The tests check Retrocore's own `CSAVE` and `CLOAD` against each other, and the recording's blocks
against the format MAME's showed. A `.ba` file's tape has a `CSAVE` recording's blocks byte for byte (where the
header's unused bytes are zeros in RAM, as they are here), and the ROM's `CLOAD`, `CLOADM` and `OPEN "CAS:"` read
`.ba`, `.co` and `.do` tapes, a text of three blocks included (the `Trs80Model100CassetteTests`, which run the ROM: the
dump, else the SDK's build; the tapes' own tests do not). No byte-level tape format for the Model 100 was found (MAME's driver
takes WAV and FLAC), so the Model 100's own files stand in for one.

## Sound

The piezo buzzer follows port B bit 5 while bit 2 is set. With bit 2 clear, it follows the 81C55's timer output while
bit 5 is set, and keeps its level while bit 5 is clear, as MAME's driver has it. BASIC's `BEEP` and `SOUND` use the
timer. The display panel plays it while the machine runs at its own speed, as it does for the other machines.

## The serial port and printer

**The RS-232 port** is the IM6402 UART on the RS-232 connector, the `serial` device. Its 16x clock is the 81C55's timer
output, which the ROM sets to a sixteenth of the bit's length (a count of 8 for 19,200 baud, 512 for 300), so a
character takes its start, data, parity and stop bits at the rate and format `STAT`, `OPEN "COM:..."` or TELCOM set.
What the machine sends goes to the file **Record** names (`.txt` or `.bin`), as the other machines' serial ports do
([Devices.md](Devices.md)); what the host **sends** arrives as on a line with flow control: once the ROM has asserted
RTS (port B bit 7) with the UART on the connector and the timer running, a character's time later, and then a character
at a time, each once the last has been read, through RST 6.5 and the ROM's 64-character queue. So a program that opens
`COM:` gets what was waiting in the format it asked for. The host also stops at an XOFF ($13) the machine sends and goes
on at its XON ($11), as a terminal with XON/XOFF flow control does, so with XON/XOFF on (the setting's last letter, `E`)
the ROM's queue, which sends XOFF at 40 characters, never overflows. With it off (`D`) the ROM sends neither, and a
program slower than the line loses what passes 64, as it would on a real line; a $13 the program itself sends then holds
the host until a $11, or until the line closes (see below). Closing the port, stopping the 81C55's timer, the power
going off and a reset all end the host's hold. With XON/XOFF on, the ROM's own note that it sent XOFF (AUTXOF) survives
a `CLOSE`, so a port reopened while it was set sends no XOFF until the ROM has sent its XON, which it does at its first
read with fewer than 3 characters queued. A character that arrives before the last was read overwrites it and sets the
overrun bit, as the IM6402's data sheet has it; the host's never do. BASIC's `LINE INPUT #` reads the character after a
carriage return to see whether it is a line feed, so a line the host sends ends with both; text sent from the host's
**Send** goes with its line endings as carriage returns, so end it with an empty line too. CTS and DSR read asserted
only with the disk drive plugged in and the UART off the modem, and the ROM does not wait for them. With port B bit 3
set the UART is on the modem instead, which has no line: what it sends is lost and nothing arrives. A state the debugger
goes back to keeps the UART, a character in the middle of sending included, but not the host's files: running on sends
again what it sends again.

**The printer** is the parallel port, the `printer` device: the ROM puts each byte on the 81C55's port A and pulses
STROBE (port `$E0` bit 1), and the byte goes to the file Record names (`.txt` or `.prn`), always taken at once, or to
the printer that the launch's `printer` connects ([Printers.md](Printers.md)). Port C's bit 1 is 1 while the printer is
selected and bit 2 while it is busy, for which the ROM waits.
`LPRINT` ends a line with a carriage return alone, as the ROM's `LPTOUT` drops the line feed after it.

`PRINT #` to `COM:` sends the same bytes as MAME 0.264's `trsm100` sends to its null modem (checked 2026-12-10, at
9600 baud, 8N1). MAME's centronics printer never reads ready to the ROM, so the printer was checked against the
ROM's own code, and the receiving side against the ROM's queue, not MAME.

## The disk drive

The `tpdd` device is a Tandy Portable Disk Drive on the RS-232 connector, at the protocol level
([`TpddDrive`](../src/Retrocore.Machines.Chips/Tpdd/TpddDrive.cs)): it answers what TS-DOS, Floppy and the other
DOSes send it from a disk or a folder, and it is plugged in only while it holds one.

- **A disk image.** **Insert** in the **Drives** view, or the launch's `tpdd`, takes a `.pdd1` image (bkw777's dl2
  and pdd.sh), which makes the drive a TPDD (26-3808, 100 KB, one directory of 40 files), or a `.pdd2`, a TPDD-2
  (26-3814, 200 KB as two banks). **Start Machine** offers both formats in VS Code and Desktop. The legacy
  `retro/media` request accepts `device: "tpdd"` (`"disk"` is an alias); omitting `device` still selects the cassette.
  The disk is a disk like any other: the machine writes it in memory, and it is saved
  to its image, kept in the recovery journal and undone as a disk is ([Devices.md](Devices.md#saving)).
  A machine state captured with a disk is restored only while that disk is in the drive, not written or
  write-protected since.
- **A folder.** **Insert Folder** serves a folder on the host as a TPDD's disk, its files those whose names fit:
  a file TS-DOS saves is in the folder at once, there is nothing to save, and a restore of the machine's state does
  not undo it: a state captured in the middle of a save reopens the file at its end, so what was written after the
  capture stays and the save's rest is written again after it. A state is not restored once the folder is taken out
  or put back. The Model 100's 6.2 names are padded before the dot (`TEST  .DO`), so a host's `TEST.DO` is listed
  that way and a name saved that way is written without the spaces. Files whose names start with a dot are not
  served, a folder is never formatted, and names Windows takes as devices are refused. A saved machine
  configuration remembers the folder, as it does a disk's image.
- **The line.** While plugged in, the drive's cable asserts CTS and DSR (port C bits 4 and 5), which TS-DOS checks
  first, except while port B puts the UART on the modem. The drive takes what the UART sends, XON and XOFF among it
  as data, and answers at the line's rate whether or not the machine reads it; what it sends while the machine is
  off, the UART is on the modem or the timer is stopped is lost. The host's characters wait while it is plugged in.
  Empty, it is unplugged, and the port is the host's again.

The disks' files are as Tandy's *Portable Disk Drive Software Manual* (26-3808S) lays them out: 40 file control blocks
and a space management table in a directory sector, and each file's sectors chained through their ID sections. The
directory is kept sorted, and a TPDD lists it as its firmware does: the files whose attribute is the one asked for,
then the rest from the top, each "next" by its own request's attribute, which is how TS-DOS, asking for the first with
`F` and the others with `$F6`, lists every file. As in its firmware, a TPDD's listing replaces the file referenced,
and reading, writing, closing or deleting ends both. A TPDD-2 here lists its banks in directory order; its firmware's
order has not been traced. TS-DOS tells the drives apart by their answers to `$08` and the
carriage returns after it: a TPDD answers them in its FDC-emulation mode, a TPDD-2 answers `$08` with a parameter
error. Both drives' requests, the TPDD's FDC-emulation mode and the TPDD-2's sector buffer are supported. What is not
known about the real drives is in [the backlog](backlog/Trs80Model100.md#known-gaps).

TS-DOS 4.10, installed over the line as its loader is (`RUN "COM:98N1E"`), lists, loads from and saves to a `.pdd1`
disk, a `.pdd2` disk and a folder (`Trs80Model100TpddTests`, which need TS-DOS's loader and are inconclusive without
it). Its other paths are untested. The image explorer and the `media` commands read and change the disks' files too
([DiskImages.md](DiskImages.md)).

## The ROM's source

The SDK has the ROM as source, [`Model100.asm`](../src/Retrocore.Machines.Trs80Model100/Roms/Model100.asm) and its
modules, which assemble byte for byte to the US Model 100's ROM and, with `MODEL = 102`, to the Tandy 102's. A launch
without a dump boots from that build. A session running either ROM, the build or the dump, debugs in it: breakpoints, stepping and the call stack go through the ROM by its names,
such as `LCD` (Tandy's documented entry that `RST 4` reaches), `NEWSTT` and `CRUNCH`. Another dump of the ROM, such
as a regional or patched one, runs without it.

Every routine and variable is named ([the naming log](conversions/Model100.md)): Tandy's names for the entry points
the Technical Reference documents, the statements' and functions' keywords for their handlers (`ST_PRINT`),
Microsoft's where the code matches MBASIC's, and the SDK's own, after what the code does, for the rest.

### The ROM with symbols and no source

Each of the two ROMs also has a **symbol file**, in
[`Roms/Symbols`](../src/Retrocore.Machines.Trs80Model100/Roms/Symbols), with its names, documentation and addresses but
none of its instructions. Where the source isn't there, the debugger makes a listing from the file and the installed
ROM, and stops, steps and sets breakpoints in it. BASIC debugging works as it does with the source. A source of your
own, `Sdk\Roms\Trs80Model100\Model100.asm` in Retrocore's data folder, is used in place of either. [The Apple II
guide](Apple2.md#roms-with-symbols-and-no-source) has the rules, which are the same here.

`Retrocore.Debug --symbols model100 <folder>` makes the files again after a change to a source.

## BASIC

Model 100 BASIC is a dialect of its own, `model100`, with `.model100.bas` source files and `' retrocore model100` as
the pragma. Its tokens are the ROM's table at `$0080`, one byte each from `$80` (`END`) to `$FF` (`'`), and
the tokenizer stores lines as the ROM stores them when they are typed:
- numbers and line numbers stay as digits;
- lowercase becomes uppercase outside strings, `DATA` and remarks;
- `?` is `PRINT`, and `GOTO` may have spaces inside it;
- `ELSE` and an apostrophe remark are stored after a colon.

`.ba` files open as listings with **Retrocore: Open as BASIC Listing**, and `--basic list` lists them; `--basic
tokenize` makes them from text, and renumbering follows `RESTORE`'s line, which the Model 100 takes. Hover help
for its words is still to come.

While BASIC is at its prompt, **Retrocore: Open BASIC Program** edits the program BASIC has open as text: a `.BA`
file after `LOAD`, or its unsaved program. Saving writes it back over that file, moving the files after it; at the
menu, in TEXT or while a program runs, it is refused.

**Debugging BASIC.** With the ROM's source mapped (the US Model 100's or Tandy 102's ROM), a `basic` launch boots to
the menu, enters BASIC, writes the file's program over BASIC's and runs it, on a BASIC thread beside the 80C85's:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Model 100 BASIC",
    "machine": "trs80-model100",
    "basic": "${workspaceFolder}/game.model100.bas",
    "stopOnEntry": true
}
```

- Stepping goes statement by statement through colons, breakpoints go on the file's lines, and the call stack shows
  each GOSUB below the line it called.
- The Variables view shows BASIC's variables, arrays and FOR loops, and can change them. Numbers are the ROM's BCD,
  double precision unless `DEFSNG`, `DEFINT` or a suffix says otherwise, so `B=2.5` is a double named `B`.
- BASIC's errors stop at the statement that fails, with the ROM's message (`?UL Error in 10`); the exception filters
  choose whether an error that an `ON ERROR GOTO` handler takes stops too, and whether STOP, END and BREAK do.
- BASIC is at its prompt only while it is the program running, which the debugger follows from where the CPU has been:
  the menu runs from `MENU`, the loop it starts every program from, and BASIC's prompt and statements pass `READY`,
  `MAIN` and `GONE`. A program BASIC reaches by `CALL`, and the option ROM's, are not BASIC either: one in RAM or the
  option ROM has the PC there, outside the main ROM and the ROM's block of code and variables in RAM
  (`$F5F0`-`$F67F`), though one in RAM reads as BASIC while it calls the main ROM; and TEXT, TELCOM, ADDRSS and SCHEDL
  set the error handler at `$F652`, as the menu does, which BASIC sets only while `CLOAD` reads the tape. Their errors
  do not stop as BASIC's. When the source is added, it starts from memory: no program has set that handler, and the
  directory entry at `$FA8C`, of the program BASIC has open, is a `.BA` file's or BASIC's unsaved program's. A launch
  from a RAM image adds the source at reset, so memory says until the warm start reaches the menu or BASIC; a launch
  that boots first, to place files or a program, adds it where the boot stopped, and with the PC outside BASIC's code
  it is not BASIC, since a `.CO` program the menu started leaves memory as BASIC's prompt does.
- A `basic` launch presses RETURN only while the menu shows its files: from a RAM image that resumes in another program, such as TEXT on
  a file BASIC's `EDIT` opened, it waits for BASIC's prompt and does not type into the program.

## Testing

- `Model100ChipTests`: the 8155's timer and ports, the HD44102's addressing, dummy read, status and start page, and
  the uPD1990AC's shift register, commands and TP, as their data sheets describe them.
- `Trs80Model100MachineTests`: small 8085 programs in place of the ROM drive the clock's RST 7.5 at 256 Hz, the
  keyboard matrix, the option ROM's switch, the LCD's ports, the RAM sizes and the power-off bit. They need no ROM.
- `Trs80Model100RomTests`: both ROMs boot to the menu with the bytes free MAME 0.264 shows at each RAM size (MAME's
  Tandy 102 offers only 24 and 32 KB, so its 8 and 16 are the Model 100's figures), BASIC runs what is typed, sets the clock and keeps its variables through `POWER OFF,RESUME`, and the menu's LCD dots
  match MAME's screen. They read `m100.bin` and `t102.bin` from `RETROCORE_TRS80M100_ROMS` or the external test
  data's `trs80m100-roms` folder, and without them run on the SDK's builds, which have the same digests
  (`Trs80Model100RomSourceTests.SourceComparesWithTheDump` alone needs the dumps).
- `Trs80Model100DebugTargetTests`: the launch's messages for a missing ROM, the RAM image across sessions, cold
  starts, a mismatched size and failed saves, the launch's files on the menu, a tape recorded and played through the
  cassette's actions, a recording as a changed tape that an eject holds back until it is saved, and the session's end
  writing the RAM image and not the recording.
- `Trs80Model100RomSourceTests`: the ROM's source builds both models' ROMs, their digests pinned so no ROM is
  needed, with Microsoft's and Tandy's names where the ROM has them; with the ROMs, each build compares byte for
  byte. `Trs80Model100DebugTargetTests` check that the debugger maps the source onto either ROM and onto no other.
- `Model100BasicTests` and `tools/Test-Trs80Model100BasicDap.mjs` debug BASIC: the BCD numbers and FOR entries the
  ROM stored (pinned), and with the ROM, the variables and loops a program leaves, a value written that `PRINT` reads
  back, BASIC's prompt seen only in BASIC (`Trs80Model100DebugTargetTests` too, from where the CPU has been), and
  through the debug adapter on both models, a file launched and
  stopped on entry, stepped through colons, stopped in a GOSUB, its variables, loops and program, an error with its
  message, and one statement start for each pass through RST 7.5 interrupts it.
- `Model100BasicTests`: the tokenizer against the bytes the ROM stored for typed lines (pinned, so they need no ROM),
  listings, renumbering, and with the ROM, its keyword table, typed lines read back, and a program written into RAM
  that BASIC runs.
- `Model100FilesTests`: files written in the order the ROM saved them lie as the ROM left them (pinned), removing and
  replacing them, programs moved and linked again, bad names and full RAM; and with the ROM, files written at the
  menu matched byte for byte against the ROM's own `SAVE`, `SAVEM` and `OPEN`, then run and read by BASIC.
- `Model100CommandTests`: the `--model100` command on a RAM image, and host files read by kind.
- `Trs80Model100CassetteTests`:
  - tapes through WAV files, the motor, SID's polarity, and the buzzer's two sources, without the ROM;
  - with the ROM, `CSAVE` decoded into MAME's blocks and loaded back with `CLOAD`, and `BEEP`'s sound.
- [`tools/Test-Trs80Model100Dap.mjs`](../tools/Test-Trs80Model100Dap.mjs): a source's breakpoint, call stack, registers
  and output, a breakpoint in the ROM's source, the menu, BASIC, POWER OFF and Reset, a RAM image resumed in a new
  session, a launch's files on the menu, BASIC's program read and written, a tape `CSAVE`d through the cassette's
  actions and `CLOAD`ed in a new launch, and the Tandy 102, through the debug adapter, and the SDK's build booting to
  the menu. Without the dumps it checks the missing-ROM messages and the SDK's build, and reports the rest skipped.

## The documents

| Document | What it gives |
| --- | --- |
| Tandy, *TRS-80 Model 100 Technical Reference Manual* (26-3810), M100TR in the [bibliography](Bibliography.md) | The I/O map, circuits and timing. Chapter 10 reprints the data sheets of the 80C85, 81C55, uPD1990AC, IM6402, MC14412 and the LCD drivers. |
| Hitachi, *MOS LSI Data Book: LCD Driver LSI* (1983), on [archive.org](https://archive.org/details/bitsavers_hitachidatSLSIDataBookLCDDriverLSI_15075758) | The HD44102's instructions, counters and dummy read |
| Intel, *MCS-80/85 Family User's Manual*, on [archive.org](https://archive.org/details/Mcs80_85FamilyUsersManual) | The 8155's timer modes and commands |
| Covington, *Model 100 System Map* (1985), on [Bitchin100](https://bitchin100.com/wiki/index.php?title=Model_100_System_Map_Part_0) | The ports, the keyboard's matrix, file formats, ROM entry points and RAM variables |
| Bitchin100 on the [LCD](https://bitchin100.com/wiki/index.php?title=Model_100_LCD_Programming), the [serial interface](https://bitchin100.com/wiki/index.php?title=Model_100_Serial_Interface), [option ROMs](https://bitchin100.com/wiki/index.php?title=OPTROM_Switching) and the [TPDD](https://bitchin100.com/wiki/index.php?title=TPDD) | Chip selects, baud divisors, the option ROM's switch, the drives' protocol |
| Tandy, *Portable Disk Drive Software Manual* (26-3808S) | The disks' directory and files |
| MAME 0.264's `kyocera.cpp` (Curt Coder, BSD-3-Clause), read and not copied | Port decoding, the RAM map by size, the keyboard matrix, interrupt wiring |

Where they disagree or were found wrong:

- **The arrow keys.** The *System Map*'s matrix corrects the Technical Reference's, but its arrows are wrong too. Left,
  right, up and down are column 6's rows 4 to 7, as MAME has them and the ROM's `INKEY$` codes confirm.
- **The LCD's dots.** Bitchin100 guesses that a byte's bit 0 is the bottom dot. The HD44102's data sheet has it at the
  top. The LCD's register select is the address bus's A8, which an `IN` or `OUT` makes the port's bit 0.
- **RST 7.5's rate.** The *System Map* says every 4 microseconds; it is 4 milliseconds, the uPD1990AC's 256 Hz. The
  Technical Reference says the keys are scanned at each, where the ROM's handler scans at every third.
- **The clock's commands.** The Technical Reference lists C0 first, so its "100" for register shift and "110" for time
  read are commands 1 and 3.
- **The cassette** is 1200 baud: a 1 is a cycle at 2400 Hz and a 0 one at 1200 Hz, as MAME recorded a `CSAVE`.
- **The Tandy 102's ROM** has been called the 100's but for one byte. It has a different character set, a corrected
  arctangent coefficient and "Jul" for "Jly", among other changes, each an `.if MODEL = 100` in the source.
