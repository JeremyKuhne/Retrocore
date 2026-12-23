# The IMSAI 8080

Retrocore's IMSAI 8080 is [`ImsaiMachine`](../src/Retrocore.Machines.Imsai/ImsaiMachine.cs): a state-exact 8080, RAM,
the SIO 2 serial board with a terminal, and the CP-A front panel. It runs IMSAI's Self-Contained System and its 4K and
8K BASICs from images you supply. This guide covers what it emulates and how to debug on it.
[The backlog](backlog/Imsai8080.md) has what comes next, the FIF floppy system first.

## The machine

| Part | Addresses or ports | Emulated |
| --- | --- | --- |
| RAM | `$0000` up | 1 to 64 KB (`RamKilobytes`, 64 by default). Addresses past it read `$FF`, as the MPU-A's pull-ups leave the bus, and lose writes. The RAM 4A's write protection is not emulated. |
| SIO 2 | Ports `$02`-`$05` and `$08` | Two 8251s: channel A's data at `$02` and status at `$03`, with the terminal; channel B's at `$04` and `$05`, with nothing connected; the control port at `$08`. |
| Front panel | Port `$FF` | `IN` reads the high 8 switches. `OUT` sets the PROGRAMMED OUTPUT lights, where a 0 bit lights its light. |

Every other port that chooses no part of the SIO 2 reads `$FF` and ignores writes.

**CPU.** The 8080 of the MPU-A runs at 2 MHz, with each machine cycle's bus access on the state the chip makes it
([`Retrocore.Cpu.I8080`](../src/Retrocore.Cpu.I8080)). The IMSAI has no ROM: a program arrives through the front panel,
the serial port or, on the real machine, a disk. Nothing here interrupts the CPU, as the SIO 2's interrupts go to the
bus's vectored lines, which need a PIC-8.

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
for you each time, as it has its own ways to stop. The panel has no view yet; the launch's `switches` sets the
switches, and Retro Devices shows them and the PROGRAMMED OUTPUT byte.

**Terminal.** The terminal is 80 by 24 characters and follows the ADM-3A's controls, as the
[Altair's](Altair8800.md) does.

## Debugging

The VS Code extension and Retrocore Desktop list **IMSAI 8080**; a launch configuration names it with
`"machine": "imsai"`. Its options are:

| Option | Default | |
| --- | --- | --- |
| `ramKilobytes` | 64 | RAM from `$0000`, 1 to 64 KB. |
| `switches` | 0 | The front panel's 16 switches, whose high 8 `IN $FF` reads. |
| `baudRate` | 9600 | The SIO 2's baud rate. |
| `upperCase` | false | Caps lock: letters type as capitals, as IMSAI's BASICs need. |

A program (`source` or `program`) loads at `$0100` unless the launch says otherwise, and starts there. It must fit in
the RAM. With neither, the 8080 runs through empty RAM. The exception filters include **Machine reset**, which stops at
`$0000`.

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
[project](../sdk/1/README.md), the machine is `imsai`, and its programs use the `bare` environment.

The panel shows the terminal. **Ctrl** with a letter types its control character, the arrow keys send ^H, ^J, ^K and
^L, and **Ctrl+F12** or **Ctrl+Break** is RESET; the key bar has **Esc**, **Reset** and **Clear Screen** (the debug
host's `imsai/clearScreen` request).

### IMSAI's software

The images are yours to supply, as raw binary files; an Intel HEX file has to be converted first. Each loads and starts
at `$0000`:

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
- **SCS-1**, the Self-Contained System, is an editor, assembler and monitor. `DUMP 0 F` shows its first 16 bytes.

## How it is checked

- [`ImsaiMachineTests`](../tests/Retrocore.Tests/ImsaiMachineTests.cs) key the user manual's two test programs in
  through the switches, compare the lights with the manual's at each step of the first and the PROGRAMMED OUTPUT lights
  with the switches as the second runs, and check the other switches, the SIO 2's ports, interrupts and baud rates, and
  RESET and EXTERNAL CLEAR.
- [`ImsaiSoftwareTests`](../tests/Retrocore.Tests/ImsaiSoftwareTests.cs) run SCS-1 and both BASICs from their
  terminals, with `scs1.hex`, `basic4k.hex` and `basic8k.hex` in `RETROCORE_IMSAI_ROMS` or the cache's `imsai-roms`
  folder.
- [`Usart8251Tests`](../tests/Retrocore.Tests/Usart8251Tests.cs) check the 8251 against its data sheet.
- [`ImsaiDebugTargetTests`](../tests/Retrocore.Tests/ImsaiDebugTargetTests.cs) check the launch's options, and that the
  machine runs after a launch and a reset.
- [`Test-ImsaiDap.mjs`](../tools/Test-ImsaiDap.mjs) drives the debug adapter: a breakpoint and the call stack, step out,
  the terminal's echo, the hardware rows, CLEAR SCREEN, a port watchpoint and RESET, and SCS-1 when its image is there.
