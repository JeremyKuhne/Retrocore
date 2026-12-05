# Ohio Scientific Model 400

Retrocore emulates the 1976 Model 400's serial configurations: the 6502-based 412A/414A and the MC6800-based
413A/415A. The board and its monitors are described in the
[Model 400 manual](https://osi.marks-lab.com/boards/schematics/OSI%20MODEL%20400%20MANUAL.pdf). The 414V's 440 video
board and keyboard, the 510's H/D/M boot PROM, other expansion boards, cassette hardware and BASIC are not
implemented.

The default 6502 board runs OSI's 65A monitor; the MC6800 board runs the OSI 68A2 monitor. Their maintained sources
are in [`Retrocore.Machines.Osi`](../src/Retrocore.Machines.Osi/Roms/); tests pin their SHA-256 digests and compare
against supplied image fixtures when present. The optional replacement monitor is independently written for
Retrocore; it is not OSI firmware and uses a different command set. Select it with `"monitor": "replacement"` on a
6502 launch.

## Board and terminal

| CPU address | Emulation |
| --- | --- |
| `$0000-$EFFF` | The same 1 KB RAM, mirrored every `$0400` bytes. |
| `$F000-$FBFF` | Unassigned. |
| `$FC00-$FCFF` | 6850 ACIA: even addresses are status/control, odd addresses receive/transmit data. |
| `$FD00-$FDFF` | Unassigned by default; an experimental 6821 PIA when `pia` is true. |
| `$FE00-$FEFF` | The 256-byte monitor PROM. |
| `$FF00-$FFFF` | A mirror of that PROM, or the second PROM if `upperRom` is supplied. The reset and interrupt vectors come from this page. |

The manual also describes an optional decoder that restricts RAM to `$0000-$03FF` for expansion; Retrocore models
the basic board's partial decoding instead. Unassigned addresses read `$FF` and ignore writes; that value is an
emulation convention, not a verified floating bus. The manual places an optional PIA at `$FDxx`; the emulated
register mirroring and wiring are not independently verified. ACIA and PIA interrupt requests reach the CPU's IRQ
input.

The CPU runs at a nominal 1 MHz. The external terminal is an 80-by-24 display with ADM-3A-style controls, not
hardware on the board. The ACIA and terminal exchange characters at `baudRate`, 9600 by default; ten-bit character
timing is modeled, not bit-level signaling or an external modem. Reset restarts the CPU and keeps RAM and the
terminal.

## Using an OSI monitor

Start **Ohio Scientific Model 400 (412A)** for the 6502 board, or **Ohio Scientific Model 400 (413A)** for the
MC6800 board, in Retrocore Desktop or VS Code. Both OSI monitors accept:

| Command | Result |
| --- | --- |
| `Lhhhh...` | Load hex bytes starting at address `hhhh`; send `R` to finish and restart the monitor. |
| `Phhhh` | Print bytes from address `hhhh`; press a key to stop the dump. |
| `G` | Run the address and register image held in RAM by the monitor. |

The 65A monitor reads and echoes a command after a carriage return and line feed; it does not print a prompt. The 68A
monitor sends a carriage return and line feed at reset, then echoes commands. Both use `R` as the load terminator and
restart command. The source comments document their RAM workspaces and observed command behavior.

The replacement 6502 monitor remains available with `monitor: "replacement"` and uses `Rhhhh`, `Whhhhvv` and
`Ghhhh` to read, write and jump. For example, `W0200A5` stores `$A5`, and `R0200` reads it back.

The terminal's **Reset** restarts the processor; **Clear Screen** clears only the external terminal. Ctrl+F12 also
resets. The arrow keys send the terminal's control characters, not a monitor line editor.

## Launching and debugging

The launch name is `osi400`. The default, `412A` or `414A` selects the 6502 board; `413A` or `415A` selects the
MC6800 board. For example:

```json
{
  "type": "retrocore",
  "request": "launch",
  "name": "Model 400 6800",
  "machine": "osi400",
  "model": "413A",
  "stopOnEntry": false
}
```

`source` or `program` loads a program into RAM, at `$0200` by default, and starts it there or at `entryAddress`.
The monitor runs for 0.05 emulated seconds first, so it can initialize the ACIA; `bootSeconds` overrides that time,
including zero to skip it. If a custom 6800 monitor waits for an interrupt during boot, it can launch without a program,
but a direct load must skip the monitor with `bootSeconds: 0`. The 1 KB of physical RAM is not increased by its
mirrors: a single load cannot exceed it or cross into non-RAM, and a source or project's sections, including reserved
BSS and explicitly untrimmed section padding, cannot occupy the same physical byte through different mirrors. Declared
padding is included in project binaries and loaded with its fill byte. Relocated BSS must also respect a project's
memory-map reservations; `.dum` address definitions do not allocate RAM.
The `bare` project's
[6502 memory map](../sdk/1/environments/bare/osi400.map.json) reserves the 65A's workspace; the
[6800 memory map](../sdk/1/environments/bare/osi400-413a.map.json) reserves the mirrored 68A workspace. A different
PROM may need a different memory map.

To use your own PROM files, add paths to the launch:

```json
{
  "machine": "osi400",
  "model": "413A",
  "monitorRom": "${workspaceFolder}/monitor.bin",
  "upperRom": "${workspaceFolder}/upper.bin"
}
```

Each supplied file must contain exactly 256 bytes. Omit `upperRom` to mirror the first PROM; omit `monitorRom` to
assemble the selected board's default OSI monitor. The replacement monitor can be selected explicitly for a 6502
launch. Missing or malformed files fail the launch. A monitor's debugger source map is loaded only when the
assembled source bytes match the PROM at its selected address.

The 6800 launch may use `monitor: "68a8k"` to build the same source at `$FE00`; the default `"68a2"` build is at
`$FF00`. The Model 400 mirrors its single PROM at both addresses.

Other launch options are `baudRate` (1–9600) and `pia` (the experimental interface, false by default). Memory views
distinguish RAM, I/O, ROM and unassigned addresses; debugger reads of I/O have no side effects. The monitor's text
and rendered terminal are available through the usual display and text requests.
