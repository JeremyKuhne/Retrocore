# The ZX Interface 1's ROM: conversion log

`src/Retrocore.Machines.Spectrum/Roms/Interface1/Interface1.asm`: the 8K ROM of Sinclair's ZX Interface 1, with the
Microdrives, the network, the serial port and the statements that it adds to Sinclair BASIC. Its header lists the modules
with their addresses. `VERSION` says which of the ROM's versions it assembles to:

| `VERSION` | Interfaces | MAME's file, in `spectrum_intf1` |
| --- | --- | --- |
| 1 | The first ones | `if1-1.rom` |
| 2 | The later ones, which the source has as its usual version | `if1-2.rom` |

Each assembles byte for byte to its ROM (`SpectrumInterface1RomSourceTests`).

## Sources and citations

- **SPECMD**, Ian Logan's *Spectrum Microdrive Book* (1983): the names of the variables, of a channel's parts and of some
  routines, which are in `Also:`, and what the hook codes and the ports' bits are for.
- Our own reading of the code, for everything else: how it works, all the comments and the names.
- Sinclair's circuit diagrams of the interface and the Microdrive, for what the code does with the hardware
  ([the guide](../Spectrum.md#the-interface-1)).
- The names of the Spectrum's ROM and variables are those of [its source](Spectrum.md).
- Not used: any disassembly of the ROM.

## How it was done

As the [Spectrum's](Spectrum.md) was. A script followed the code from the restarts, `$0008` and `$1708`, the
statements and the table of hook codes. The second version was read routine by routine, and a script wrote the first text
from the names and comments. The first version's code was then lined up with it, instruction by instruction, and what
differs was read. From here all of it is maintained by hand.

## Decisions

The IDs are INTERFACE1. The [Spectrum's](Spectrum.md#decisions) decisions 1 and 2 are this source's too.

- INTERFACE1-1. A routine of the Spectrum's ROM is in the scope `MainRom`, with the name that `Spectrum.asm` has for it. A
  test compares the addresses. The macro `CallMain` makes the calls.
- INTERFACE1-2. The channels are structures: `Channel` has what all have, and a serial port's has no more, and
  `MicrodriveChannel` and `NetworkChannel` are the others.
- INTERFACE1-3. An old name is under `Also:` only where the book has it. Most routines have none.
- INTERFACE1-4. The few instructions that the ROM copies into RAM have their addresses there (`.logicalorg`).

## What the versions differ in

The second version has these changes, and as the code moves, most bytes differ:

- **The `t` channel** has a column and a width, in two bytes that the first one doesn't use (`$5CB0`). It starts a new line
  when the width is reached, prints a comma and `TAB` with spaces, takes the numbers after `AT` and the colors, and
  leaves out a keyword's space after another space. The first prints a `?` or nothing for those.
- **BREAK** is one routine. In some places the first one stops for SPACE alone.
- **Memory.** For a Microdrive's or the network's channel it looks itself whether there is room. The first one leaves that
  to the Spectrum's ROM, which it calls to make the room.
- **A drive's map** stays when a second channel uses it. The first clears it, so all of the cartridge looks full until the
  sectors have gone by again.
- **Closing a stream** sends the last ENTER only for a `t` channel. The first one sends it for `b` too. If BREAK stops
  the sending of what is left, the second removes a Microdrive's or the network's channel, which stays in the first.
- **`SAVE` to the serial port or the network** keeps the channel's address, which sending a byte changes.
- **The tape.** The second gives up on a block that doesn't come, waits for the motor before it writes a record, and goes on
  until it has seen a few sectors more than the highest number, not 255.
- **`FORMAT`** writes `$FC` for 102 bytes after a record's data, reads all but the last two of them back, and leaves
  out the sector after a bad one as well.
- **Hook codes** `$33` and `$34` are new, and `$2B` makes a channel. The first version's opens a file.

## What was found

These are in the code as it is, and the comments at their places say so.

- **`FORMAT` leaves some sectors after a bad one free**, in the second version: a carry is lost between the map's bytes, so
  the sector after one whose number is a multiple of 8 stays free.
- **The hook code that receives a network packet** always says that one came, in the first version, as the routine that
  gives the border its color back clears the flag.
- **The hook codes that read a sector** don't put 0s in the buffer when it is a broken one. The routine for that has no
  instruction that puts a 0 in the first byte, so all the others get what that one has.
- **A network packet that is sent again** isn't answered: the test for one takes a packet a number ahead of the one that
  the channel waits for, not one behind it.
- **`Header mismatch error`** has a text, but nothing reports it. The second version has longer code before it, which took
  bytes from the text and left `er mismatch e`.
- **Code that nothing calls:** five routines that print bytes in hexadecimal, one that reports an error, and in the first
  version one that computes a longer checksum of a record, and lacks an instruction, and one that
  scrambles its data (`OldChecksums.asm`).
