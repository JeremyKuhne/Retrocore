# The IMSAI 8080

Retrocore's IMSAI 8080 is [`ImsaiMachine`](../src/Retrocore.Machines.Imsai/ImsaiMachine.cs): a state-exact 8080, RAM,
the SIO 2 serial board with a terminal, the CP-A front panel, the FIF floppy system, and as options the RAM 4A's write
protection, the PIC-8 interrupt board, the MIO with its cassette, and the LIF printer interface. It boots CP/M and IMDOS
from disks, and runs IMSAI's Self-Contained System and its 4K, 8K and 9K BASICs, all from images you supply. This guide
covers what it emulates and how to debug on it. [The backlog](backlog/Imsai8080.md) has what comes next, the VIO-C video
board first.

## The machine

| Part | Addresses or ports | Emulated |
| --- | --- | --- |
| RAM | `$0000` up | 1 to 64 KB (`RamKilobytes`, 64 by default). Addresses past it read `$FF`, as the MPU-A's pull-ups leave the bus, and lose writes. |
| RAM 4A | Port `$FE` | With `memoryProtection`, programs protect 1 KB blocks from writes. |
| SIO 2 | Ports `$02`-`$05` and `$08` | Two 8251s: channel A's data at `$02` and status at `$03`, with the terminal; channel B's at `$04` and `$05`, with nothing connected; the control port at `$08`. |
| Front panel | Port `$FF` | `IN` reads the high 8 switches. `OUT` sets the PROGRAMMED OUTPUT lights, where a 0 bit lights its light. |
| FIF | Port `$FD` | The floppy system, when it is fitted: four 8-inch drives and a controller with an 8080 and firmware of its own. |
| PIC-8 | Port `$F7` | With `priorityInterrupts`, eight levels of interrupts and an interval clock. |
| MIO | Ports `$40`-`$43`, or `$00`-`$03` in the SIO 2's place | With `mio`, a cassette interface, two parallel ports and a serial port. |
| LIF | Port `$F6` | With `linePrinter`, a line printer. |

Every other port that chooses no part of the SIO 2 reads `$FF` and ignores writes.

**CPU.** The 8080 of the MPU-A runs at 2 MHz, with each machine cycle's bus access on the state the chip makes it
([`Retrocore.Cpu.I8080`](../src/Retrocore.Cpu.I8080)). The IMSAI has no ROM: a program arrives through the front panel,
the serial port or a disk. Nothing here interrupts the CPU without a [PIC-8](#the-other-boards), as the boards'
interrupts go to the bus's vectored lines. A RAM 4A's jumper to the CPU's own interrupt line, PINT (pin 73), is not
emulated.

**SIO 2.** Each channel is an Intel 8251 ([`Usart8251`](../src/Retrocore.Machines.Chips/Usart8251.cs)), which needs a
mode and then a command written to its status port before it works: `$4E` (16 clocks a bit, 8 bits, 1 stop bit) and
`$27` (transmit, receive, DTR and RTS) suit the terminal. Status bit 0 is set when the transmitter can take a
character, and bit 1 when a received one waits. The baud rate is the board's jumpers', for both channels: 75, 110, 150,
300, 600, 1200, 2400, 4800 or 9600, the default, at 16 clocks a bit. The low four bits of a port's address each choose
a part of the board: bit 1 channel A, bit 2 channel B, bit 3 the control port, and bit 0 an 8251's status port rather
than its data.

**Front panel.** The panel is the shared
[`S100FrontPanel`](../src/Retrocore.Machines.S100/S100FrontPanel.cs), which the Altair 8800 uses too. It stops the CPU
by holding READY low, so its lights show the machine cycle the CPU waits in. At power-on and after RESET the machine is
stopped at `$0000` until RUN, as machines with IMSAI's Rev. 4 modification of March 1977 are. The debugger presses RUN
for you at the start and after its own reset, as it has its own ways to stop; the panel's RESET switch leaves the machine
stopped. Its lights and switches are [on the screen](#the-front-panel), and
the launch's `switches` sets how the 16 switches start.

**FIF.** The [floppy system](#the-floppy-system) takes the bus from the CPU with HOLD to reach the computer's memory.

**Terminal.** The terminal is 80 by 24 characters and follows the ADM-3A's controls, as the
[Altair's](Altair8800.md) does.

## The other boards

**RAM 4A.** Each 1 KB block has a write protection that starts off. The high six bits of a byte written to port `$FE` are
the block's address, and the low two what to do: 1 lets the block be written, 2 protects it, 3 chooses its 4 KB board for
the status, and 0 clears the interrupt. A write to a protected block is lost and asks for an interrupt. Reading the port
gives the chosen board's number in the high four bits, and a 1 in the low four for each of its blocks that can be
written. RESET and EXTERNAL CLEAR let every block be written. The debugger writes protected blocks too.

**PIC-8.** The board takes the highest of eight levels to the CPU as `RST` 0 to 7. The boards' jumpers give each source
its level (`interruptLevels`): a write to a protected block 7, the board's clock 6, and the SIO 2's channels 5 and 4. The
MIO's and the FIF's interrupts are not connected. A byte written to port `$F7` has:

| Bits | |
| --- | --- |
| 0-2 | The complement of the level now running. Only higher levels interrupt. |
| 3 | 0 turns that comparison off, so that every level interrupts. |
| 4-6 | Start the clock at the first, second or third of `clockIntervals`: 1, 10 and 100 ms unless the launch says otherwise. |
| 7 | A transistor for the owner's use, which drives nothing here. |

An interrupt is taken once for each write, so a handler writes the port again before its `EI`. The board's manual gives
bit 3 the opposite sense. The data sheet of its Intel 8214 and IMSAI's own BOOT for CP/M agree on the one above.

**MIO.** Its ports are in the order that the manual's test programs have them:

| Port | |
| --- | --- |
| First | The cassette's data. |
| Second | The parallel port that control bit 7 chooses, 0 for the first. Nothing is connected, so inputs read `$FF`. |
| Third | The serial port's data: 8 bits and 2 stop bits at `baudRate`, with nothing to set up. |
| Fourth, read | Bit 0 is set when the serial port can send, bit 1 when it has received, bit 2 when the cassette is ready, bit 3 for a serial error, and bit 4 when the chosen parallel port has been written, or with control bit 6, read. |
| Fourth, written | Bit 4 turns on the cassette's write circuit and bit 5 its read circuit; with bit 6 the cassette is ready after each bit, to find a sync byte. |

A tape is a `.tap` file of the bytes on it, as the Altair's are, and `cassette` puts one in to play. The recorder has no
motor control. A program that turns the read circuit on finds the tape playing, and the tape stops when a tenth of a
second passes with nothing read, as if the operator had stopped it. Writing the control port or reading
the data starts it again. To record, use **Record** in Retro Devices before the
program writes.

**LIF.** No manual of this board has been found, so it does what IMSAI's software shows. A byte written with bit 7 clear
is a character to print, `$80` starts the interface, and `$82` stops the motor and feeds a page. Bit 2 read is set when
the printer is ready, as it always is here. What it prints is held until **Record** in Retro Devices names a file.

## The floppy system

The FIF is two boards: the IFM, a second computer with a 2 MHz 8080, 2 KB of firmware and 512 bytes of RAM, and the FIB,
which turns bytes into a disk's pulses and back. Retrocore runs the firmware on a second 8080, so its timing, retries,
formatting and error codes are its own. The SDK has its source,
[`Fifware.asm`](../src/Retrocore.Machines.Imsai/Roms/Fifware.asm), written from the listing in IMSAI's manual
([conversion log](conversions/Fifware.md)), so no ROM is needed.

A program sends the FIF one byte with `OUT $FD`. The high four bits say what to do:

| Byte | Action |
| --- | --- |
| `$0n` | Runs the command string that pointer *n* gives. |
| `$1n` | Sets pointer *n* from the next two bytes sent, the low one first. Pointer 0 starts at `$0080` and pointer *n* at `$n000`. |
| `$2d` | Restores the drives with a bit set in *d*, bit 0 for drive 0: the head finds track 0 again. |
| `$3d`, `$4d` | Protects those drives from writing, or lets them be written. |
| `$50`-`$F0` | Withdraws the interrupt request, which every byte does; no interrupt is connected here. |

A command string is in the computer's memory.
Its first four bytes are always there, and the rest follow in this order, each only when the command needs it:

| Bytes | Hold |
| --- | --- |
| 1 | The command in the high four bits: 1 writes a sector, 2 reads one, 3 formats a track, 4 verifies a sector, 5 marks one deleted, and 0 reads 64 raw bytes from the track, each after its clocks. 7 to 10 are 1 to 4 on a track whose ID fields have another number. The low four bits have one bit set for the drive. |
| 1 | The status, which must be 0 at the start. |
| 2 | 0, then the track, 0 to 76. |
| 1 | The sector, 1 to 26, for all but formatting; for 0, a delay in ms instead. |
| 2 | The address of the buffer, the low byte first, to read, write or read raw. A sector has 128 bytes. |
| 2 | 0, then the track number in the ID fields, for 7 to 10. |

The FIF writes the status when it is done, and a program waits for it to change:

| Status | Meaning |
| --- | --- |
| `$01` | Done. |
| `$91`-`$97` | An error of the disk: the drive failed, the wrong track, no such sector, a bad CRC in the ID field, a bad ID field, a bad data field, or a deleted sector. The FIF tries `$92`-`$96` 11 times first, and gives the last try's. |
| `$A1`-`$A3` | The drive is not ready, its disk is protected, or `$3d` has protected it. |
| `$C1`-`$C6`, `$C8` | A bad string: a status that isn't 0, no drive, more than one, or a bad command, track, sector or ID track. |

The computer's CPU stops from an `OUT $FD` until the firmware has read the byte. That is soon while the FIF idles, but a
FIF busy with a command reads the next byte only when that command is done.

**Booting.** At power-on and RESET, with a disk in drive 0, the firmware puts a jump at `$0000` and a loader at `$0080`
in the computer's memory, with nothing typed. The computer is stopped, and lets at most one byte through for each cycle
that the panel gives it, so on the machine an operator presses EXAMINE and then RUN. The debugger does it at each launch
and RESET. The loader reads track 0, sector 1 to `$0000` and jumps to it, and shows an error's code in the PROGRAMMED
OUTPUT lights.

**Disks.** The drives take 8-inch single-density disks in IBM's 3740 format: 77 tracks of 26 sectors of 128 bytes. An
image of the sectors alone (`.dsk` or `.img`) is 256,256 bytes; `.imd`, `.dmk` and `.td0` images work too. A changed
disk saves as `.dsk`, `.imd` or `.dmk`. An image of the sectors alone can't hold a deleted sector or a bad CRC.

## Debugging

The VS Code extension and Retrocore Desktop list **IMSAI 8080**; a launch configuration names it with
`"machine": "imsai"`. Its options are:

| Option | Default | |
| --- | --- | --- |
| `ramKilobytes` | 64 | RAM from `$0000`, 1 to 64 KB. |
| `switches` | 0 | The front panel's 16 switches, whose high 8 `IN $FF` reads. |
| `baudRate` | 9600 | The baud rate of the SIO 2 and of the MIO's serial port. |
| `upperCase` | false | Caps lock: letters type as capitals, as IMSAI's BASICs need. |
| `disks` | | Images for drives 0 to 3. Any fits the FIF. |
| `diskController` | true with `disks` or `floppyFirmware` | Fits the FIF without a disk, to insert one later. |
| `command` | | A command typed at the first CP/M prompt that stays a second with the disks idle, such as a program's name. |
| `floppyFirmware` | The SDK's | A 2 KB file with the FIF's firmware, to run in place of the SDK's build. |
| `memoryProtection` | false | The RAM is on RAM 4A boards, for programs to protect. |
| `priorityInterrupts` | false | Fits the PIC-8. |
| `interruptLevels` | | The PIC-8's levels: `memoryProtection` (7), `interval` (6), `serialA` (5) and `serialB` (4). |
| `clockIntervals` | [1, 10, 100] | The PIC-8's three clock intervals in milliseconds, each of 0.1, 0.2, 1, 2, 10, 20, 100, 200 and 1000. |
| `mio` | `none` | The MIO: `second` at `$40`, or `terminal` at `$00` in the SIO 2's place, with the terminal. |
| `cassette` | | A `.tap` tape for the MIO to play. |
| `cassetteBitRate` | 1500 | The cassette's bits a second: 800, 1500, 1689, 2400 or 4800. |
| `fastCassette` | true | Runs as fast as possible while a program reads or records the tape. |
| `linePrinter` | false | Fits the LIF and a printer. |
| `sdkRoms` | The SDK's | A folder with the SDK's ROM sources, to build the firmware from. |

A program (`source` or `program`) loads at `$0100` unless the launch says otherwise, and starts there. It must fit in
the RAM. With neither, the machine boots the disk in drive 0, or runs through empty RAM without one. With both a disk
and a program, the program runs and the disk stays in its drive. The exception filters include **Machine reset**, which
stops at `$0000`.

```asm
.cpu I8080
Start:  lxi sp,$1000
        mvi a,$4E           ; the 8251's mode: 16 clocks a bit, 8 bits, 1 stop bit
        out $03
        mvi a,$27           ; its command: transmit, receive, DTR and RTS
        out $03
        lxi h,Greeting
Next:   in $03
        rrc                 ; carry is set when the transmitter can take a character
        jnc Next
        mov a,m
        ora a
        jz Done
        out $02
        inx h
        jmp Next
Done:   hlt
Greeting: .byte "HELLO, IMSAI", 13, 10, 0
```

The call stack follows `CALL`, the conditional calls and `RST`, and watchpoints work on ports as well as memory. In a
[project](../sdk/1/README.md), the machine is `imsai`, and its programs use the `bare` or the `cpm` environment.

The panel shows the terminal. **Ctrl** with a letter types its control character, the arrow keys send ^H, ^J, ^K and
^L, and **Ctrl+F12** or **Ctrl+Break** is RESET; the key bar has **Esc**, **Reset** and **Clear Screen** (the debug
host's `imsai/clearScreen` request).

### The front panel

The panel is under the terminal in VS Code, where the key bar's **Front Panel** hides and shows it, and in a window of its
own in Retrocore Desktop, which **Front Panel** at the bottom of the window opens. Click the upper or lower half of a
switch to push it that way, or anywhere on one of the 16 on the left to flip it.

While a program runs, each light is as bright as the part of the time that it is on, from a sample every 499 CPU cycles,
which costs about 4% of the machine's top speed. With the machine stopped, the lights show the machine cycle it stopped in.
The layout is that of the photograph in IMSAI's sales brochure of May 1976, with the colors of the one of 1974.

- **RESET** leaves the machine stopped, as on one with the Rev. 4 modification, unlike the key bar's **Reset**, which
  also presses RUN. To boot the disk in drive 0 by hand, push RESET, then EXAMINE with the 16 switches down, then RUN.
- **While the debugger has the machine stopped**, only the 16 switches move. While the panel's STOP has it stopped, the
  debugger still shows it as running, and its Pause works. A step then waits five of the machine's seconds and pauses
  again, as the CPU is held.
- **PWR** does nothing.

The debug adapter's `retro/panel` request, with no arguments, returns the `layout` and the `panel`'s state: `lights`, a
level from 0 to 255 for each light in the layout's order, and `switches`, the value of the 16. Each `retro/frame` has
the same `panel`. With a `switch`'s id and `up`, true or false, the request pushes that switch.

Retro Devices has the drives, to insert, eject, save and protect disks, the MIO's cassette and the LIF's printer.

**The FIF's 8080** is a thread beside the computer's, `FIF 8080`, with its registers, a call stack, its own memory
(`fif:0x0800` in the memory view) and its firmware's source, `Fifware.asm`. Both run at once: a breakpoint in the
firmware stops the machine on that thread, and stepping it runs the computer along. The firmware shows its source when
its bytes are the SDK's build's; `floppyFirmware` may give others. The debugger writes only the board's RAM.

### IMSAI's software

The images are yours to supply. A disk needs only its path:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "IMSAI CP/M",
    "machine": "imsai",
    "disks": ["${workspaceFolder}/imsai-cpm13.dsk"],
    "stopOnEntry": false
}
```

To run a program from the disk, add `"command": "STAT"`: it is typed at the first CP/M prompt that stays a second with the
disks idle, and a breakpoint at `$0100` stops at the program's start.
[`retrocore --cpm add`](Apple2.md#slots-and-cards) puts a file on the disk, and a
[project](../sdk/1/README.md)'s `cpm` target does all of it: it builds a `.COM` file, puts it on a copy of z80pack's
CP/M 2.2 disk, and debugs it from its entry with its source.

CP/M 1.31 and 2.2 and IMDOS 2.02 and 2.05 boot to their prompts. Programs on their own are raw binary files; an Intel
HEX file has to be converted first. Each loads and starts at `$0000`:

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "IMSAI 8K BASIC",
    "machine": "imsai",
    "program": "${workspaceFolder}/basic8k.bin",
    "loadAddress": 0,
    "entryAddress": 0,
    "upperCase": true,
    "stopOnEntry": false
}
```

- **4K and 8K BASIC** need `NEW` before anything else, as their manual says; expressions fail without it.
- **9K BASIC** is the 8K's source with its `LARGE` switch on, which has to be assembled. It needs `"mio": "terminal"`, as
  its terminal and its cassette are the MIO's. `CSAVE` and a name records a program and `CLOAD` loads the tape's next
  one. With `"memoryProtection": true` it protects the 9 KB it is in.
- **CP/M and IMDOS** print on the LIF after ^P. CP/M 1.31 takes its printer from the switches as it boots, so it needs
  `"switches": 32768` (`$8000`) too.
- **SCS-1**, the Self-Contained System, is an editor, assembler and monitor. `DUMP 0 F` shows its first 16 bytes.

## How it is checked

- [`ImsaiMachineTests`](../tests/Retrocore.Tests/ImsaiMachineTests.cs) key the user manual's two test programs in
  through the switches, compare the lights with the manual's at each step of the first and the PROGRAMMED OUTPUT lights
  with the switches as the second runs, and check the other switches, the SIO 2's ports, interrupts and baud rates, and
  RESET and EXTERNAL CLEAR.
- [`MachinePanelTests`](../tests/Retrocore.Tests/MachinePanelTests.cs) check both machines' panels as they are shown:
  the lights and switches against the manuals' counts, the lights' levels as a program runs, a program put in and run
  with the switches, and `retro/panel`. `tools/Test-ImsaiDap.mjs` boots CP/M with the switches, given its disk.
- [`ImsaiSoftwareTests`](../tests/Retrocore.Tests/ImsaiSoftwareTests.cs) run SCS-1 and the BASICs from their
  terminals, and save and load 9K BASIC's programs on the cassette, with `scs1.hex`, `basic4k.hex`, `basic8k.hex` and
  `basic9k.hex` in `RETROCORE_IMSAI_ROMS` or the cache's `imsai-roms`
  folder.
- [`ImsaiInterruptTests`](../tests/Retrocore.Tests/ImsaiInterruptTests.cs) and
  [`ImsaiMioTests`](../tests/Retrocore.Tests/ImsaiMioTests.cs) check the PIC-8, the RAM 4A and the MIO against their
  manuals, and the LIF against what its software writes.
- [`ImsaiFirmwareSourceTests`](../tests/Retrocore.Tests/ImsaiFirmwareSourceTests.cs) build the FIF's firmware and
  compare its second half with the EPROM's dump.
- [`ImsaiFloppyTests`](../tests/Retrocore.Tests/ImsaiFloppyTests.cs) run the firmware's commands, errors, formatting and
  boot, and [`ImsaiDiskSoftwareTests`](../tests/Retrocore.Tests/ImsaiDiskSoftwareTests.cs) boot five CP/M and IMDOS
  disks, boot one again from its saved image to find a file saved on it, and step a program a launch names, and print
  from three of them, with the images in `RETROCORE_IMSAI_DISKS` or the cache's `imsai-disks` folder. No other simulator
  has read a disk formatted here yet.
- [`Usart8251Tests`](../tests/Retrocore.Tests/Usart8251Tests.cs) check the 8251 against its data sheet.
- [`ImsaiDebugTargetTests`](../tests/Retrocore.Tests/ImsaiDebugTargetTests.cs) check the launch's options, and that the
  machine runs after a launch and a reset.
- [`Test-ImsaiDap.mjs`](../tools/Test-ImsaiDap.mjs) drives the debug adapter: a breakpoint and the call stack, step out,
  the terminal's echo, the hardware rows, CLEAR SCREEN, a port watchpoint and RESET, and SCS-1 and a CP/M disk when
  their images are there.
