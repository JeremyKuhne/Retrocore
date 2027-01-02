# The MITS Altair 8800

Retrocore's Altair 8800 is [`AltairMachine`](../src/Retrocore.Machines.Altair/AltairMachine.cs): a state-exact 8080,
RAM, the 88-2SIO serial board or the original 88-SIO with a terminal, the 88-ACR cassette interface, the 88-DCDD
floppy controller with 8-inch drives or the 88-MDS with Minidisk drives, the 88-C700 printer interface, MITS's boot
PROMs, and the front panel's switches. North Star's 5.25-inch disk controller goes in a slot in place of MITS's. It runs
Altair BASIC, Disk BASIC, Minidisk BASIC, Altair DOS, North Star DOS and CP/M 2.2 from images you supply. This guide
covers what it emulates and how to debug on it.
[The backlog](backlog/Altair8800.md) has what comes next, CP/M's sources first.

## The machine

| Part | Addresses or ports | Emulated |
| --- | --- | --- |
| RAM | `$0000` up | 1 to 64 KB (`RamKilobytes`, 64 by default). Addresses past it read `$FF`, as the S-100 bus's pull-ups leave them, and lose writes. |
| 88-2SIO | Ports `$10`-`$11` and `$12`-`$13` | Two MC6850 ACIAs. The terminal is on the first unless it is on the 88-SIO; the second has nothing connected. |
| 88-SIO | Ports `$00`-`$01` | When the terminal is on it (`Console`). |
| 88-C700 | Ports `$02`-`$03` | The interface of MITS's C700 printer, for any parallel [printer](Printers.md) (`LinePrinter`, off by default). |
| 88-ACR | Ports `$06`-`$07` | An 88-SIO at 300 baud with a cassette recorder (`CassetteInterface`, on by default). |
| 88-DCDD | Ports `$08`-`$0A` | The floppy controller and its Pertec FD-400 8-inch drives (`DiskDrives`, 0 to 16; none by default). |
| 88-MDS | Ports `$08`-`$0A` | The Minidisk controller and its 5.25-inch drives, 0 to 4, in the 88-DCDD's place (`Minidisk`). |
| North Star MDS-A | `$E800`-`$EBFF` | North Star's single-density floppy controller and its three 5.25-inch drives, with its boot PROM at `$E900`, when it is in the slot. |
| DBL, MDBL or DBL 3.3 PROM | `$FF00`-`$FFFF` | MITS's disk boot loader 4.1, its Minidisk boot loader, or its early disk boot loader, from its dump or its SDK source, when fitted (`AltairRoms`). |
| MBL PROM | `$FE00`-`$FEFF` | MITS's multi-boot loader, which loads tapes, from its dump or its SDK source, when fitted. |
| HDBL PROMs | `$FC00`-`$FDFF` | The Turnkey Module's hard disk loader and monitor, from their dump or their SDK source, when fitted. |
| Sense switches | Port `$FF` | The front panel's high 8 switches (`HighSwitches`). |

Every other port reads `$FF` and ignores writes.

**CPU.** The 8080 runs at 2 MHz, a 500 ns state, with each machine cycle's bus access on the state the chip makes it
([`Retrocore.Cpu.I8080`](../src/Retrocore.Cpu.I8080)). The Altair has no ROM of its own: at power-on and RESET the
8080 starts at `$0000`, in whatever RAM holds. A PROM, when fitted, answers its addresses in place of RAM, and writes
there are lost.

**88-2SIO.** Each port is a Motorola MC6850 ACIA ([`Acia6850`](../src/Retrocore.Machines.Chips/Acia6850.cs)):
control and status at the even port, data at the odd one. Power-on and RESET leave it held in master reset, with
its transmit register shown full, until a control write selects a clock divide, so software resets it (`$03`) and
sets its format (`$15` is divide by 16, 8 data bits, 1 stop bit) first, as Altair BASIC and CP/M's BIOSes do. A
written character moves into the shift register at once if it is idle, so TDRE comes back straight away, and
leaves after a character time at the baud rate (`BaudRate`, 9600 by default: 2,083 cycles). The lines always have
carrier and are clear to send, and characters never have framing or parity errors.

**88-SIO.** MITS's first serial board ([`AltairSio`](../src/Retrocore.Machines.Altair/AltairSio.cs)), a UART with
status and control at the even port and data at the odd one, from its 1975 documentation, the errata and the revision 1
schematic. Its ready bits are low when ready:

| Status bit | Meaning |
| --- | --- |
| 7 | Low while the transmitter can take a character. |
| 6, 5, 1 | Not used, and read 1: the schematic gives the TTL buffers behind them nothing to read. |
| 4 | Overrun: the last character that arrived replaced one that had not been read. It stays until the next arrives. |
| 3, 2 | Framing and parity errors, which never happen here. |
| 0 | Low while a received character waits. |

It needs no setting up, since its format and baud rate are jumpers. Control bit 0 enables its input interrupt and bit 1
its output interrupt. Neither RESET nor CLR is wired to the board, so they leave both as they are.

**88-C700.** The interface board of MITS's Altair C700 printer
([`AltairPrinterCard`](../src/Retrocore.Machines.Altair/AltairPrinterCard.cs)), a Centronics port, from the *Altair C700
Printer User's Guide* (1977) and its schematic. Characters go out at port `$03`. Port `$02` is status when read:

| Status bit | Meaning when 1 |
| --- | --- |
| 7 | The board requests an interrupt. |
| 6 | Interrupts are enabled. |
| 5 | Never here: an optional line of the printer, `LN CT` on the schematic, which nothing drives. |
| 4, 3, 2 | The printer has a fault, is not selected, is out of paper. |
| 1 | The printer is not busy. The guide's table has this the other way around, but its schematic and CP/M agree on it. |
| 0 | The printer acknowledged the last character. The next one clears it. |

Written, bit 1 enables an interrupt at each acknowledge, which the next character clears; the board's switch for one at
the end of busy instead is not modeled. Bit 0 low would reset the printer, which does nothing here. RESET and CLR aren't
wired to this board either. MITS's other printer boards, the 88-LPC for the Okidata printer and the one for the Qume,
are not emulated.

**88-ACR.** The cassette interface is an 88-SIO at 300 baud with a modem
([`AltairCassette`](../src/Retrocore.Machines.Altair/AltairCassette.cs)); a tape is the bytes the modem carried, a
`.tap` file. The 88-ACR has no motor control, so a tape moves from the moment it goes in: it delivers a byte each
character time (66,666 cycles), whether or not the program reads it, and a byte not read before the next arrives is
lost, as on a real recorder. A tape that records takes each byte the program sends.

**88-DCDD.** MITS's floppy controller
([`AltairDiskController`](../src/Retrocore.Machines.Altair/AltairDiskController.cs)) drives up to 16 Pertec FD-400
8-inch drives ([`AltairDiskDrive`](../src/Retrocore.Machines.Altair/AltairDiskDrive.cs)) of hard-sectored disks: 77
tracks of 32 sectors of 137 bytes. It follows the I/O information (pp. 133-136) and the schematics of its two boards in
MITS's *Altair Floppy Disk Documentation*. Its one-shots' times
([`AltairDiskTiming`](../src/Retrocore.Machines.Altair/AltairDiskTiming.cs)) are the last MITS gave, in its notes *8"
Altair Floppy Disk Controller Timing*, with the 1977 timing modification that puts a sector's data later. The Disk IO
Timing paper agrees on the byte timing that MITS's read loops rely on:

- **The disk turns all the time**, a sector every 5.2 ms. Sector True is asserted for 30 µs after each sector's pulse.
- **Reading.** A sector's bytes come one every 32 µs from 449 µs into it, each setting NRDA and holding the data port
  until the next replaces it, which MITS's loops that read two bytes a pass rely on. Reading the port clears NRDA,
  as does the next sector's start, and the port keeps the last byte until another comes. An image holds nothing of the
  disk after a sector's 137 bytes, which read as the zeros MITS's software leaves the controller writing there. A head
  loaded, or stepped to another track, reads from the next byte; a byte waiting when the head steps, unloads or loads
  again still waits, until it is read or the next sector starts.
  The controller assembles bytes from the sector's first one bit, so a sector that does not start with bit 7 set
  reads shifted, its bytes that many 4 µs bit times later, and a blank sector gives no bytes at all.
- **Writing.** A write lasts from its write enable to the next sector's start, wherever in the sector it is enabled. It
  writes zeros until the 8080 sends a byte, and from then the data port's value each byte time, new or not. ENWD asks
  for a byte every 32 µs, at times that run from the write enable, but not in a sector's first 389 µs, and the byte is
  taken 28 µs later. The first 137 become the sector; a write enabled past the start of the data leaves the bytes
  before it. The drive's trim erase goes on for 475 µs into the next sector, holding off head movement, and an unloaded
  head stays down until it ends, though the status shows it unloaded at once. A write-protected disk keeps its sectors,
  as the drive would refuse to write, and a disk taken out during a write keeps the bytes written so far.
- **The head.** A step holds off further steps for 10.5 ms, when track 0 follows it, allows one for 1 ms, then holds
  them off while the head settles, until 43.5 ms. A head loaded, or stepped, is settled 50 ms later.
- **The sector position** shows while the head is loaded and settled, but after a drive is selected only from the first
  sector 0 to begin so, up to a revolution (167 ms) later: the board waits for the index hole to set its sector counter.
- **Selecting** a drive with no disk leaves the controller disabled, its status and position reading `$FF`.
  Selecting another drive without deselecting first also leaves it disabled, by the schematics: the first drive's
  letting go clears the enable. MITS's BASIC and DOS and the CP/M BIOSes all deselect first. Selecting the same drive
  again changes nothing. Status bit 5 shows the 8080's INTE, as the controller reads it from the bus. RESET and CLR
  leave the controller as it is, since only the bus's power-on clear resets it.
- **Interrupts.** With its interrupts enabled (control bit 4; bit 5 disables them) the controller requests one at each
  sector's start, whether or not the head is loaded, until the 8080 acknowledges an interrupt. A jumper takes the
  request to the bus's INT line or to the vectored line VI7; here it is on INT.

**88-MDS.** MITS's Minidisk controller
([`AltairMinidiskController`](../src/Retrocore.Machines.Altair/AltairMinidiskController.cs)) drives up to four 5.25-inch
drives of hard-sectored disks: 35 tracks of 16 sectors of 137 bytes. It follows MITS's *88-MDS Minidisk* manual (July
1977) and its schematics. It has the 88-DCDD's ports and most of its bits, so the two can't be in one machine, and
differs in these ways:

- **The drives turn only while one is enabled.** Enabling a drive starts its motor and loads its head, and a second
  later the status shows the head settled and the sectors go by, one every 12.5 ms. The manual doesn't say what a disk
  gives before then; here it gives nothing. Enabling another drive turns the first off.
- **The disable timer** turns the drive off when 512 sectors, 6.4 seconds, pass with no step. Command bit 2, the
  88-DCDD's head load, restarts it, so software that keeps reading sends it.
- **Bytes take 64 µs**, twice the 88-DCDD's time. A sector's first is ready 1.152 ms into it, and a write's first ENWD
  comes 1 ms into it at the earliest.
- **A step** holds off further steps, and the head's status, for 50 ms.
- **Command bits 3 and 6**, the 88-DCDD's head unload and head current, do nothing.

**Disk images** ([`AltairDisk`](../src/Retrocore.Media/Altair/AltairDisk.cs)) are SIMH's `.dsk` files: the
sectors in order, track by track, 337,568 bytes, or 76,720 for a Minidisk. Many archive images have 96 more bytes, or a
Minidisk's 80, which are kept, so an image saves back byte for byte. A controller's drives take only its own disks.

CP/M lays its records out on 8-inch disks this way, worked out from the "MITS Tapes" disk, where every record of its
twelve tapes passes its checksum. Two system tracks come first, then 2 KB blocks, 16 records to a block and two blocks a
track. Tracks 0-5 have the 128 data bytes at offset 3 of each sector, and tracks 6-76 at offset 7. A track's logical
record r is in the sector numbered h, where k = r mod 16 and h = 8(k mod 4) + 2(k div 4), plus 1 for r of 16 or more. On
tracks 0-5 that is image sector h; from track 6 it is image sector 17h mod 32, as the sector headers' numbers show.

**North Star MDS-A.** Many S-100 machines had North Star's Micro Disk System rather than their maker's drives. Its
controller ([`NorthStarController`](../src/Retrocore.Machines.S100/NorthStarController.cs)) is a card that is not the
Altair's own ([`IS100Card`](../src/Retrocore.Machines.S100/IS100Card.cs)), so another S-100 machine can be given a slot
for it, and follows its 1977 manual's theory of
operation and schematics. It has no ports: it answers reads of 1 KB of memory, in place of RAM.

| Read | What it does |
| --- | --- |
| `$E900`-`$E9FF` | The boot PROM. The place for a second, `$E800`-`$E8FF`, is empty and reads `$FF`. |
| `$EA00`-`$EAFF` | Writes the address's low byte to the disk. |
| `$EB00`-`$EBFF` | The address's low byte is a command. Bit 7 keeps the motors on; bit 6 reads the disk's data, and without it bit 5 chooses the B status over the A; bits 4-2 select a drive, start a write, step the head, set its direction, clear the sector flag or reset the card, with bits 1-0 as the operand. |

- **The card's clock** is its own, 2 MHz, 16 ticks to an 8 µs bit. The disk turns once in 200 ms with 10 sector holes
  and an index hole, which comes before sector 0 and sets the sector counter. Each sector raises the sector flag, and
  its window lasts 96 µs.
- **Waits.** The card holds READY low until the disk's next byte, every 64 µs, so its software has no status loop
  between bytes. The bytes' times go on without a disk, so a wait always ends. The front panel's
  switches act once the card lets go, and the debugger steps over the waits.
- **Sectors** are 256 bytes after 15 zeros and a sync character of `$FB`, with a check character after them. Software
  writes them all, so an image holds only the 256 bytes. A sector written with a wrong check character, or none of the
  form, reads back as written while the disk stays in the machine, but a saved image, and the recovery journal, keep
  only its 256 bytes.
- **The drives** are Shugart SA-400s ([`NorthStarDrive`](../src/Retrocore.Machines.S100/NorthStarDrive.cs)) of 35
  tracks. A step takes 40 ms and 10 ms to settle, and a selected drive's head 75 ms to load; a sector that starts sooner
  reads nothing. All the motors start together and stop 16 revolutions, 3.2 s, after the last command with bit 7 on.
- **Not modeled:** the motors' second of starting, which the software waits for, and the jumper that puts the sector
  flag on an interrupt line. A command acts as its read ends, so EXAMINE at the front panel, which on the real card
  issues the command whose address it shows at once, does nothing here until the CPU goes on. RESET leaves the
  card as it is, since only the bus's power-on clear reaches it.

Its disk images are `.nsi` files ([`NorthStarDisk`](../src/Retrocore.Media/NorthStar/NorthStarDisk.cs)): the sectors in
order, 89,600 bytes. Images of the later double-density controller's disks, 179,200 or 358,400 bytes, are refused by
name. The Disk Images tools ([DiskImages.md](DiskImages.md)) do not read or make them.

**Boot PROMs.** [`Dbl.asm`](../src/Retrocore.Machines.Altair/Roms/Dbl.asm) is MITS's disk boot loader 4.1: it copies
itself to `$2C00`, waits for drive 0, steps out to track 0, reads the disk from there into memory from `$0000`, as many
bytes as its sectors say, and runs it. The names of Martin Eberhard's disassembly of it, and of Geoff Harrison's of
MBL, are its and MBL's historical names ([conversion log](conversions/AltairProms.md)).
[`Mbl.asm`](../src/Retrocore.Machines.Altair/Roms/Mbl.asm) is the multi-boot loader, which loads a MITS tape from the
device that sense switches A11-A8 name, skipping its leader and checksum loader. The others are:

- [`Mdbl.asm`](../src/Retrocore.Machines.Altair/Roms/Mdbl.asm), the Minidisk boot loader, which is DBL changed for the
  88-MDS and runs at `$4C00`.
- [`Dbl33.asm`](../src/Retrocore.Machines.Altair/Roms/Dbl33.asm), an early DBL, taken to be version 3.3. It doesn't wait
  for a disk, so put one in drive 0 before starting it. It also has a loader for MITS's version 3.2 cassettes, at
  `$FF13`.
- [`Hdbl.asm`](../src/Retrocore.Machines.Altair/Roms/Hdbl.asm), the two PROMs of MITS's Turnkey Module for its 88-HDSK
  hard disk: the disk's loader at `$FC00`, and at `$FD00` a monitor in hexadecimal for a terminal on the 88-2SIO. After
  the monitor's period, `M` and an address of four digits show memory from there, taking a new byte or a space for each;
  `J` and an address run a program. Retrocore has no 88-HDSK, so `L`, which boots it, shows
  `LOAD ERROR:7F`.

All are documented sources that assemble byte-identically to the PROMs. So is
[`NorthStarBoot.asm`](../src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm), the PROM on North Star's controller, whose
names are the SDK's ([conversion log](conversions/NorthStarBoot.md)). It reads the first sector of the disk's DOS and
runs it, and has the routine by which the DOS and CP/M read and write sectors. Where its source isn't there, the
debugger uses [its symbol file](Sol.md#roms-with-symbols-and-no-source).

**Interrupts.** The serial boards' interrupt requests drive the 8080's INT line: on the 88-2SIO, a full receiver with
control bit 7 set, or an empty transmitter with bits 5-6 at `01`; on the 88-SIO, 88-ACR and 88-C700, as their control
bits enable. So does the disk controller's, at each sector's start. The Altair has no vectored interrupt board here, so
the acknowledge reads the floating bus's `$FF`, `RST 7`, and the handler is at `$0038`.

**Terminal.** An 80-by-24 glass teletype with the Lear Siegler ADM-3A's controls, the most common terminal on
Altairs: ^H left, ^J down, ^K up, ^L right, ^M to the first column, ^Z clear and home, ^^ home, and ESC `=` row
column, each plus `$20`, to place the cursor. Printable characters wrap after the 80th column, and the line after
the last scrolls the screen. Bit 7 is ignored, and other controls, ^I among them, do nothing. The characters are
8 by 8 in 8-by-10 cells, white on black. Typed keys go out one character time apart, and only into an empty
receive register, so typing ahead or pasting never overruns the serial port. With caps lock (`UpperCase`), typed
letters go out as capitals.

**Front panel.** [`S100FrontPanel`](../src/Retrocore.Machines.S100/S100FrontPanel.cs), which the IMSAI 8080 shares,
works as MITS's *Altair 8800 Theory of Operation* describes the Display/Control Board. It stops the CPU by holding READY
low, so STOP acts at the next opcode fetch and a stopped CPU waits inside a machine cycle, with its address and the byte
being read in the lights (`AltairMachine.Lights`). SINGLE STEP lets one machine cycle through. EXAMINE puts a `JMP` to
the 16 switches on the bus, so it moves the program counter, and EXAMINE NEXT a `NOP`. DEPOSIT writes the low 8 switches
at the address shown. All but RUN and STOP need a stopped CPU, and a halted one answers only an interrupt or RESET. The
debugger's run, stop, step and RESET stand apart from the panel's. PROTECT is not modeled, so its switch and light do
nothing, and the CPU runs at power-on, though a real panel's flip-flop comes up either way. RESET leaves a stopped CPU
stopped, and CLR resets the interface boards alone. Of those here only the 88-2SIO takes either line.

The panel is shown as [the IMSAI's](Imsai8080.md#the-front-panel) is, in VS Code and in Retrocore Desktop, with the
layout that the drawing on the *Altair 8800 Assembly Manual*'s cover and its Display/Control Board give. Its WO light is
the status byte's bit, which is on in every cycle but a write or an output.

### The Teletype

The **Display** choice, or a launch's `"terminal": "teletype"`, puts a Teletype Model 33 on the serial board in place of
the glass terminal. It prints on paper, 72 characters to a line, and has no small letters: those type and print as
capitals. It runs at 110 baud, 10 characters a second, which is then the default `baudRate`; `teletypeFast` leaves that at
9600. A carriage return without a line feed prints over the line, as on a real one, and a 73rd character starts the
next line, which was an option on the Model 33. The mouse's wheel looks back along the paper, and typing goes back to the
line being printed.

The type is TTY33MA-Book, a font made after the Model 33's typewheel, and the characters it has are those of the MA
typewheel in Teletype's Bulletin 310B, volume 1 (September 1974), figure 19. Form feeds, tabs, the answer-back drum, the
paper tape reader and the punch are not there.

## Altair BASIC

Altair BASIC is MITS's and Microsoft's, so it is not part of Retrocore. With a memory image, such as the
`4kbas32.bin`, `4kbas40.bin` and `8kbas.bin` in SIMH's `altsw.zip`, launch it as a program at `$0000` with caps lock
on, since BASIC takes only capitals:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "8K BASIC",
    "machine": "altair",
    "program": "${workspaceFolder}/8kbas.bin",
    "loadAddress": 0,
    "entryAddress": 0,
    "upperCase": true
}
```

BASIC asks for the memory size and the terminal width, where Return takes its defaults, all of RAM among them, and
which functions to keep. Answering 8K BASIC's first `MEMORY SIZE?` with `A` shows who wrote it, and it asks again.

BASIC picks its terminal by the sense switches:

| Version | 88-2SIO (`"console": "2sio"`) | 88-SIO (`"console": "sio"`) |
| --- | --- | --- |
| 4K BASIC 3.2 | A11 up: `"switches": 2048` | All down: `"switches": 0` |
| 4K BASIC 4.0, 8K BASIC 4.0 | All down: `"switches": 0` | A13 up: `"switches": 8192` |

The 4.0 BASICs read A15-A12 as the terminal's device number, where 0 is the 88-2SIO and 2 the 88-SIO. 8K BASIC 3.2
takes the same switches as 4K BASIC 3.2.

### Debugging BASIC programs

MITS's BASICs have the [BASIC thread](VSCode.md#the-basic-thread) of the other machines' while one is in
memory, however it got there: breakpoints and steps by statement, GOSUB's frames, variables, arrays and FOR loops, and
the program as text in the editor. These are the releases known:

| BASIC | Releases | A program's file |
| --- | --- | --- |
| 4K BASIC | 3.2, 4.0 | `.altair4k.bas` |
| 8K BASIC | 3.2, 4.0 | `.altair8k.bas` |
| Extended BASIC | 4.0, 4.1 | `.altairextended.bas` |
| Disk Extended BASIC | 4.0, 4.1, 5.0, 300-5-C, 300-5-F | `.altairdisk.bas` |

A `basic` launch puts a program in and runs it, with `program` naming BASIC's memory image, which loads and starts at
`$0000`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "A BASIC program",
    "machine": "altair",
    "basic": "${workspaceFolder}/squares.altair8k.bas",
    "program": "${workspaceFolder}/8kbas.bin"
}
```

For Disk BASIC, give its disk first in `disks` in place of `program`, and the launch boots it:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "A Disk BASIC program",
    "machine": "altair",
    "basic": "${workspaceFolder}/squares.altairdisk.bas",
    "disks": ["${workspaceFolder}/disk-basic-5.0.dsk"]
}
```

The launch turns caps lock on and answers BASIC's questions itself, taking all of RAM, keeping every function, and in
Disk BASIC giving Return for the drives and files. A 3.2 BASIC needs `"switches": 2048` for the 88-2SIO, and
`"ramKilobytes"` under 64 (below). A plain `.bas` can name its BASIC in its first line, as `REM retrocore altair8k`.
Start Machine asks for the image or the disk after the program.

- **Errors** stop as BASIC errors, with the meaning the reference manual gives them, such as `US: Undefined statement`
  in 4K and 8K BASIC. An error `ON ERROR GOTO` takes, in Extended and Disk BASIC, counts as handled.
- **4K BASIC** has numbers alone: names are a letter, or a letter and a digit; arrays have one dimension; only `IF`
  compares; and there is no `CONT`. It crunches the text of a `DATA` statement as it does any other.
- **An empty line at INPUT** stops the program in 8K BASIC 3.2, as Ctrl-C does, and **BASIC program end** stops there.
- **Extended and Disk BASIC** find a reserved word anywhere, in `SCORE` too, where the MBASIC that grew from them wants
  words set apart. An integer is a number rounded down: `A%=2.5` is 2, and `A%=-2.5` is -3.

A release is known by the few bytes of it that start each statement, and the debugger's places in it are those of MITS's
image, so patches that move nothing do no harm. Any other release runs with no BASIC thread.

### From MITS's tapes

MITS sold BASIC on cassette and paper tape. A launch with only a tape, without a program or the disk controller, loads
it with MITS's MBL PROM, which it fits and starts at:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "8K BASIC 4.0 from tape",
    "machine": "altair",
    "cassette": "${workspaceFolder}/8KBAS40.TAP",
    "upperCase": true
}
```

The launch sets the switches as MBL's manual gives them for a tape in the 88-ACR (A9 and A8 up) and for the terminal's
board, unless it gives `switches`. BASIC 4.0 and later find the terminal on either board. BASIC 3.2 reads the switches
its own way, so give it `"console": "sio"`: with the 88-2SIO, it needs A11 up, which MBL reads as part of the device's
number, so an operator changed the switches once the tape had loaded. The launch tells such a tape by its leader's `$AE`
bytes, where BASIC 4.0's are `$C2`, and leaves A13 down for it.

To load a tape that goes in later, start at MBL with `"startProm": "mbl"`; it waits for the tape. If MBL finds an error,
it lights INTE and fills the terminal with its code: `C` for a bad checksum, `I` for a device number it does not have,
`M` for bad memory, and `O` for a load over its own reading routine. In Retrocore Desktop, **Starts at** in the
machine's settings chooses the PROM, and a new Altair can start with a tape.

### With a bootstrap

Without MBL, loading a tape takes three steps:

1. The operator keys a 20-byte bootstrap in at `$0000` with the front panel.
2. The bootstrap reads the tape's checksum loader backwards into memory below the load address, skipping the
   leader (whose bytes are the load address's low byte), and jumps to it.
3. The checksum loader reads the rest of the tape in checksummed records, and starts BASIC.

As a source to launch with the tape in the 88-ACR:

```asm
.cpu I8080
        .org 0
Boot:   lxi h,$0FAE         ; the load address: see the table
Loop:   lxi sp,Stack        ; so each RET goes back to Loop
        in $06              ; the 88-ACR's status
        rrc                 ; bit 0 is low when a byte waits
        rc
        in $07
        cmp l               ; a leader byte?
        rz
        dcr l
        mov m,a             ; store it, backwards
        rnz
        pchl                ; run the checksum loader
Stack:  .word Loop
```

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "4K BASIC 3.2 from tape",
    "machine": "altair",
    "source": "${workspaceFolder}/boot.asm",
    "loadAddress": 0,
    "entryAddress": 0,
    "cassette": "${workspaceFolder}/4KBAS32.TAP",
    "console": "sio",
    "switches": 32768,
    "ramKilobytes": 32,
    "upperCase": true
}
```

The checksum loader reads its device from the sense switches too: the 3.2 loaders take the 88-ACR with A15 up, and
the 4.x loaders take device 3, the 88-ACR, in A11-A8. With the terminal's switches from the table above:

| Tape | Load address | Terminal | `switches` |
| --- | --- | --- | --- |
| 4K BASIC 3.2 | `$0FAE` | 88-SIO | `32768` (`$8000`) |
| 8K BASIC 3.2 | `$1FAE` | 88-SIO | `32768` (`$8000`) |
| 4K BASIC 4.0 | `$0FC2` | 88-2SIO | `768` (`$0300`) |
| 8K BASIC 4.0 | `$1FC2` | 88-2SIO | `768` (`$0300`) |
| Extended BASIC 4.0, 4.1 | `$3FC2` | 88-2SIO | `768` (`$0300`) |

A tape plays at 30 bytes a second, so 4K BASIC takes two and a half minutes and Extended BASIC nine; with
`fastCassette`, on by default, the machine runs as fast as it can meanwhile. Extended BASIC 4.1 also asks
`LINEPRINTER?`, where `C` is the C700 ([Printing](#printing)) and does no harm without one. The example gives 4K BASIC
3.2 32 KB, since its memory test runs past the top of 64 KB (below). The tapes come from altairclone.com's "MITS Tapes"
CP/M disk; the `.TAP` files on it are the tapes' bytes.

Things to know:

- **Type a line at a time.** BASIC reads the keyboard while it prints, to check for ^C, and drops what it reads
  there, as on a real Altair: keys typed while it is busy are lost.
- **4K and 8K BASIC 3.2 with 64 KB.** Their memory test runs past `$FFFF` and overwrites BASIC, so answer the memory
  size, or give it less RAM. A launch that starts at MBL has no such trouble, since the test stops at the PROM. SIMH
  avoids it only because its boot ROM sits at `$FF00`, and hangs the same way without it.
- **Tapes.** 8K BASIC's `CSAVE "P"` saves the program to the 88-ACR's tape, and `CLOAD "P"` reads it back. Record
  from the **Drives** view's cassette, or with `retro/media`. A recording is a changed tape
  ([Devices.md](Devices.md)): its TAP file is written blank as it starts, **Save** writes the recording there, an
  eject asks about one not saved, and the recovery journal keeps it across a stop or a crash. To load, type `CLOAD`,
  then insert the tape, since it starts playing as it goes in.

## Disks and CP/M

A launch with `.dsk` images in `disks` fits the 88-DCDD and the DBL PROM and starts at `$FF00`, as an operator boots an
Altair, so the disk in drive 0 boots ([North Star's disks](#north-stars-disks) are below):

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "CP/M 2.2",
    "machine": "altair",
    "disks": ["${workspaceFolder}/cpm22b23-56k.dsk"],
    "upperCase": true
}
```

These 8-inch images, from deramp.com's Altair software archive, boot this way:

| Disk | What it does |
| --- | --- |
| Mike Douglas's CP/M 2.2b, 24K and 56K | Boots to `A>` with its console on the 88-2SIO. |
| Burcon's CP/M 2.2, 48K and 56K | Signs on and boots to `A>`. |
| MITS Disk BASIC 4.0, 4.1, 5.0, 300-5-C and 300-5-F | Asks its start-up questions, then `OK`. |
| Altair DOS 1.0, and the same with Fortran | Asks its start-up questions, then `.`. |

A Minidisk boots the same way. When the first of the `disks` is one, by its image's size, the launch fits the 88-MDS and
MDBL instead, so all the disks must be Minidisks. These, from the same archive, boot:

| Minidisk | What it does |
| --- | --- |
| Mike Douglas's CP/M 2.2b, 56K | Boots to `A>`. |
| MITS Minidisk BASIC 300-5-E and 300-5-F | Asks its start-up questions, then `OK`. |
| Altair DOS 1.0 and 1.01 | Asks its start-up questions, then `.`. Its programs, such as the editor, are on a disk of their own. |

Minidisk BASIC formats a blank disk with `DSKINI 1`, which takes nearly four minutes, as it waits two of the disk's
turns for each sector.

Return takes the default for BASIC's and DOS's start-up questions, except that every BASIC but 4.0 needs an answer to
`LINEPRINTER?`, such as `O`. The highest disk number is 0 unless you give more, and DOS needs disk files (`2`, say) to
run its editor. Both then use a disk only once it is mounted: `MOUNT 0` and `FILES` in BASIC, `MNT 0` and `DIR 0` in
DOS; before taking the disk out, `UNLOAD 0` or `DSM 0`. Altair DOS loses keys that come a few milliseconds apart, so
text pasted into it in VS Code, whose keys come at once, loses characters.

The drives are `disk0`-`disk3` in the **Drives** view, where disks go in and come out, and a disk the machine has
changed can be saved to its image, saved as another, reverted or undone, as for the other machines' disks. Drive 0 is A:
to CP/M.

A launch with `diskController` and no disks has the drives empty: `true` fits the 88-DCDD and `"minidisk"` the 88-MDS.
DBL and MDBL wait for a disk in drive 0, so inserting one boots it.

`proms` chooses the PROMs, of `dbl`, `mdbl`, `dbl33`, `mbl` and `hdbl`: by default DBL with the 88-DCDD, MDBL with the
88-MDS, or MBL for a cassette with no program and no controller. `["dbl", "mbl"]` fits both, but only one of DBL, MDBL
and DBL 3.3 can be fitted, as all are at `$FF00`. They come from [the ROM library](Roms.md): from your own places, or the
SDK's build.

With a launch's `roms` as `auto`, `sdk` or `dumps`, or a `romDirectory`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds them instead. They are MITS's dumps, `dbl.bin`, `mdbl.bin`,
`dbl33.bin`, `mbl.bin` and `hdbl.bin` (from deramp.com's `DBL.HEX` and the others, with 0 for the 28 bytes from
`$FCE4` that `HDBL.HEX` leaves out), from `romDirectory` or `RETROCORE_ALTAIR_ROMS`, and without either, from the
cache's `altair-disk` folder when every fitted PROM loads from it; otherwise they are assembled from the SDK's
sources, or from `sdkRoms` when the launch gives it, which are byte-identical to the dumps. `roms` chooses between
them: `auto`, `sdk` to build them whatever dumps there are, or `dumps` to refuse the launch without them. The PROMs'
row says which. To run an edited `Dbl.asm` or another from `sdkRoms` while dumps are about, set `roms` to `sdk`: under
`auto` the dumps run, and a PROM's source maps to it only while the source assembles to the dump's bytes. A folder
with only some of the sources takes the others from the SDK.

`startProm` chooses the PROM to start at, by the same names, and fits it: `"dbl33"` in place of DBL. HDBL starts at its
monitor. By default (`auto`) a launch with a cassette and no program or controller starts at MBL, unless `proms` leaves
out MBL, and any other at the first PROM fitted, in the order above. With none, one with [North Star's
controller](#north-stars-disks) starts at its PROM.

### North Star's disks

A launch whose first disk is an `.nsi` image fits North Star's controller in place of MITS's, and starts at its
boot PROM, `$E900`, so the disk in the first drive boots:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "North Star DOS",
    "machine": "altair",
    "disks": ["${workspaceFolder}/NSDOS-51-SDC-ALTAIR.NSI"],
    "upperCase": true
}
```

`"diskController": "northStar"` fits it with the drives empty, or with a second disk alone. The boot PROM is
the SDK's build of [`NorthStarBoot.asm`](../src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm), or its dump,
`mds-a-boot.bin`, found as MITS's PROMs are. The dump is 256 bytes that start `31 14 21`, the two 4-bit
PROMs of bitsavers' dump of the MDC-A4 board put together.

These images, by Mike Douglas, from deramp.com's `north_star_floppy_controllers/single_density_controller`, boot with
their console on the 88-2SIO:

| Disk | What it does |
| --- | --- |
| North Star DOS 5.1, `NSDOS-51-SDC-ALTAIR.NSI` | Shows `*`. `LI` lists the disk, and `GO BASIC` starts North Star BASIC, which saves with `NSAVE` and `SAVE`. |
| CP/M 2.2b, 48K, `CPM22b14-48K-SDC-ALTAIR.NSI` | Boots to `A>`. |

North Star sold its DOS without console routines, which the owner wrote for the machine, so a disk needs ones for the
88-2SIO, as these have. The drives are `northStar1`-`northStar3` in the **Drives** view.

## Printing

`"printer"` in a launch, or **Printer** among the machine's choices, fits the 88-C700 with one of the
[printers](Printers.md) on its cable:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Disk BASIC with a printer",
    "machine": "altair",
    "disks": ["${workspaceFolder}/disk-basic-5.0.dsk"],
    "upperCase": true,
    "printer": "mx80"
}
```

- **BASIC.** Extended BASIC 4.1 and Disk BASIC 5.0 ask `LINEPRINTER?` as they start. Answer `C`, for the C700, and
  `LPRINT` and `LLIST` print. BASIC ends a line with a carriage return alone, since the C700 fed the paper by itself, so
  the printer feeds it here too. A C700 had 132 columns; the Okidata Microline 83A (`ml83a`) has the paper for them.
- **CP/M.** Mike Douglas's CP/M 2.2b starts with its list device on the terminal: `STAT LST:=LPT:` puts it on the
  printer. Burcon's always prints there. Then Ctrl-P prints what the terminal shows, and `PIP LST:=FILE.TXT` a file.
  CP/M sends a line feed after each carriage return, so set `"printerLineFeeds": "computer"`, or its lines are twice as
  far apart.

`"linePrinter": true` fits the board alone: what a program prints then goes to the file that **Record** names, as the
characters came.

## Debugging

`"machine": "altair"` debugs an Altair with source debugging, the 8080 call stack (`CALL`, the conditional calls, `RST`
and interrupts), registers with the flags by name, cycle counts, `Keeps:` checks and I/O port watchpoints. The launch
options are `ramKilobytes` (1-64), `switches` (0-65535), `baudRate` (110-9600, for the 88-2SIO and the 88-SIO),
`console` (`2sio` or `sio`), `terminal` (`glass`, `teletype` or `teletypeFast`, [the Teletype](#the-teletype)), `upperCase` (caps lock), `cassetteInterface` (the 88-ACR), `cassette` (a `.tap` tape that
plays from the start), `fastCassette` (run as fast as possible while a tape plays or records, on by default), `disks`
(up to four `.dsk` images, for drives 0-3, or three `.nsi` ones), `diskController` (the 88-DCDD, on with disks,
`minidisk`, the 88-MDS, or `northStar`), `linePrinter` and `printer` with its settings ([Printing](#printing)),
`command` (typed at CP/M's first prompt, such as a program's name), `proms` (the boot PROMs), `startProm` (the one to
start at), and `roms` and `romDirectory` (where the PROMs come from).

A `source` or `program` loads at `$0100` by default and starts there. With neither, the machine starts at a [boot
PROM](#disks-and-cpm) when one is fitted, [North Star's](#north-stars-disks) among them, and otherwise at `$0000` in
empty RAM, which executes `NOP`s. MITS's PROMs map to source lines, whether built from the sources or MITS's dumps,
which the sources assemble to; a PROM the sources do not assemble to has no source map, unless a source of [your
own](#proms-with-symbols-and-no-source) is for it. DBL's loader maps to them too once it runs from RAM at `$2C00`, as
MDBL's and DBL 3.3's do at `$4C00`, for as long as the RAM holds it.

```asm
.cpu I8080
        lxi sp,$1000
        mvi a,3             ; master reset the 88-2SIO's first ACIA
        out $10
        mvi a,$15           ; divide by 16, 8 bits, 1 stop bit
        out $10
        lxi h,Greeting
Print:  in $10              ; wait for TDRE
        ani 2
        jz Print
        mov a,m
        ora a
        jz Done
        out $11
        inx h
        jmp Print
Done:   hlt
Greeting: .byte "HELLO, ALTAIR", 13, 10, 0
```

The panel shows the terminal. **Ctrl** with a letter types its control character, the arrow keys send ^H, ^J, ^K and
^L as the ADM-3A's do, and **Ctrl+F12** or **Ctrl+Break** is RESET; the key bar has **Esc**, **Reset** and **Clear
Screen**.

### PROMs with symbols and no source

Each boot PROM also has a **symbol file**, in [`Roms/Symbols`](../src/Retrocore.Machines.Altair/Roms/Symbols) or, for
North Star's, the [S-100 cards' folder](../src/Retrocore.Machines.S100/Roms/Symbols), with its names, documentation
and addresses but none of its instructions. Where the source isn't there, the debugger makes a listing from the file
and the installed PROM, and stops, steps and sets breakpoints in it, also where a loader runs from RAM. A source of
your own, such as `Sdk\Roms\Altair\Dbl.asm` in Retrocore's data folder, is used in place of either. [The Apple II
guide](Apple2.md#roms-with-symbols-and-no-source) has the rules. They are the same here with one exception: a PROM
that takes the SDK's source, as `sdkRoms` lacks it, takes yours too.

`Retrocore.Debug --symbols altair <folder>` makes MITS's files again after a change to a source, and `--symbols s100`
North Star's.

## How it is checked

- [`AltairMachineTests`](../tests/Retrocore.Tests/AltairMachineTests.cs) run 8080 programs: printing, echoing,
  receive interrupts, the ACIA's master reset and overrun, the 88-SIO's status, overrun and both interrupts (a program
  prints by the output one), the 88-ACR's tape at 300 baud, playing and recording, sense switches, RAM size,
  the front panel and the terminal's controls.
- [`AltairBasicTests`](../tests/Retrocore.Tests/AltairBasicTests.cs) need SIMH's images in the
  `altair-basic` folder of [`Test Media`](Development.md#external-files) (or `RETROCORE_ALTAIR_BASIC`), and are
  inconclusive without them.
  - **From the images:** 4K BASIC 3.2 and 4.0 on both serial boards, and 8K BASIC 4.0 and Extended BASIC 4.0 on
    the 88-2SIO, each with SIMH's banner and bytes free at 32 KB, and a program's output.
  - **`CSAVE` and `CLOAD`:** 8K BASIC's `CSAVE` records the same bytes SIMH's tape punch does, and `CLOAD` reads them
    back.
  - **From MITS's tapes**, in the folder's `tapes` folder: 4K BASIC 3.2 and 4.0, 8K BASIC 3.2 and 4.0 and Extended
    BASIC 4.1 load through the front panel's bootstrap and the 88-ACR. The three SIMH has images of come up with
    the images' bytes free; SIMH has no 8K BASIC 3.2 or Extended BASIC 4.1 to compare with. 4K and 8K BASIC 3.2 and 4.0
    and Extended BASIC 4.1 also load through MBL, by a launch with only the tape.
- [`AltairBasicDebuggingTests`](../tests/Retrocore.Tests/AltairBasicDebuggingTests.cs) run the BASICs from
  the same images, MITS's 8K BASIC 3.2 and Extended BASIC 4.1 tapes, and five releases' Disk BASIC disks. Lines typed to
  each are stored and listed as the dialect stores and lists them, `PRINT` shows what the debugger works out, variables
  go both ways, and launched programs stop at breakpoints, steps, errors and `STOP`, move to another statement, and are
  replaced while they wait at `INPUT`.
- [`AltairPrinterTests`](../tests/Retrocore.Tests/AltairPrinterTests.cs) check the 88-C700's status, acknowledge latch
  and interrupt with a slow printer, and with the disks' images print from Disk BASIC 5.0 and CP/M 2.2b.
- [`AltairDiskTests`](../tests/Retrocore.Tests/AltairDiskTests.cs) check the 88-DCDD at exact cycles: selecting drives,
  the status bits, the head's load and settle, the wait for the index, stepping's timing and track 0, each byte's
  arrival and how long it holds the data port, the two-bytes-a-pass read, a sector read from its first one bit, writing
  at ENWD's handshakes, a write enabled mid-sector, the trim erase, sector interrupts, RESET, and write protection. They
  check the images' sizes and trailer, the drives' mounts, that DBL's and MBL's sources assemble to the PROMs' digests,
  that DBL's loader maps to its source in RAM, which PROM each kind of launch starts at, and a short tape loading
  through MBL. With the PROM dumps in the external test data's `altair-disk` folder and the disk
  images in that of [`Test Media`](Development.md#external-files) (or both in
  `RETROCORE_ALTAIR_DISK`, and for the PROMs `RETROCORE_ALTAIR_ROMS` when it is set), the sources match the dumps byte
  for byte, and CP/M 2.2b lists its disk, saves a file, which changes the disk, lists it with STAT and erases it.
- [`AltairDiskSessionTests`](../tests/Retrocore.Tests/AltairDiskSessionTests.cs) boot all eleven disks above through DBL
  and work them, as the same sessions on SIMH's `altairz80` (open-simh `87eb7d5`) did: each Disk BASIC saves a program
  and loads it back, Disk BASIC 5.0 does so on two drives, Altair DOS writes a file with its editor, and CP/M copies a
  file and erases another. The text matches SIMH's, and the disks end up byte for byte as SIMH leaves them. They need
  the same disk images.
- [`AltairMinidiskTests`](../tests/Retrocore.Tests/AltairMinidiskTests.cs) check the 88-MDS at exact cycles, and which
  controller and PROM a launch's disks bring. With their images, which are there too, they boot the Minidisks above through
  MDBL; Minidisk BASIC 300-5-F formats a disk and saves a program on it, Altair DOS 1.0 writes a file, and CP/M copies
  and erases some, and the disks end up as SIMH leaves them.
- [`AltairPromSourceTests`](../tests/Retrocore.Tests/AltairPromSourceTests.cs) check MDBL's, DBL 3.3's and HDBL's
  sources by digest and against the dumps, and change memory and run a program with HDBL's monitor.
- [`NorthStarTests`](../tests/Retrocore.Tests/NorthStarTests.cs) check North Star's controller by its manual: the
  window, sector and index holes, the motors' stop, stepping, reading and writing a sector byte by byte, write
  protection, the waits under the debugger's and the front panel's steps, and the launches. With the two disks
  above in `Test Media`'s `altair-disk`, as `ns-dos-5.1-sd.nsi` and `ns-cpm22b-48k-sd.nsi`, North Star DOS boots and BASIC
  saves a program that a second machine loads, and CP/M lists its disk and renames a file.
- [`NorthStarBootSourceTests`](../tests/Retrocore.Tests/NorthStarBootSourceTests.cs) check the source of its boot PROM
  by digest and against the dump, `mds-a-boot.bin`, boot a sector with it, and read sectors through its routine.
- [`RecoveryJournalTests`](../tests/Retrocore.Tests/RecoveryJournalTests.cs) keep a changed Altair disk, bring it
  back into a new machine's drive with its codec, and save it with the change and its trailer.
- The same programs, a greeting, an echo and a table of squares in decimal, print identically on SIMH's
  `altairz80` (open-simh `87eb7d5`, in 8080 mode), built outside the repository.
- [`Test-AltairDap.mjs`](../tools/Test-AltairDap.mjs) drives the debug adapter: breakpoints, the call stack,
  registers, step out, the terminal's frames, Clear Screen, typed keys, a port watchpoint, RESET, and a breakpoint
  after `HLT` that holds until a key's interrupt wakes the 8080, with the interrupt on the call stack. It records
  a tape through `retro/media` and plays it back from the `cassette` option. With 8K BASIC's image in the external
  test data it runs BASIC on the terminal, and with MITS's 4K BASIC 3.2 tape it loads BASIC with the bootstrap as
  a source and the tape in the 88-ACR. With CP/M 2.2b's image it boots CP/M from `disks`, checks the 88-DCDD's
  and PROMs' rows, lists the disk, saves a file under CP/M and saves the changed disk back to its image through
  `retro/device`.
