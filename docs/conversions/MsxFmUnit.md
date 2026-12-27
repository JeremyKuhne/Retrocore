# The CX5M's FM unit: conversion log

`src/Retrocore.Machines.Msx/Roms/FmUnit.asm`: the 32K ROM of Yamaha's SFG-05, MAME's `sfg05a.rom`, copyright 1984 and
version M5.00.013, for a unit with a YM2151. The CX5M runs it. It has the Music BIOS, a driver that programs call, in
most of its first half, and the program that `CALL MUSIC` starts in the rest. The root's header lists the modules,
which are in the `FmUnit` folder. It assembles byte for byte to the ROM (`MsxRomSourceTests`).

## Sources and citations

- **MBIOSM**, Yamaha's *SFG-05 Music BIOS Reference Manual*: the driver's entries, the setup and realtime calls with
  what they take and give, the fields of its blocks for all instruments (the MIDB), for each (the IDB) and for files,
  the voices' format, and the events. Its names are in `Also:` where the SDK's differ, and in backquotes in the
  comments.
- **The SFG-05's user's manual**, for what the program's screens and keys do, and its words for them.
- **MSXTDB** and **MSX2TH** ([the MSX's log](Msx.md)), for the BIOS's entries, the work area and the hooks that the
  program uses.
- Yamaha's YM2151 manual, the unit's schematic and the CX5M's service manual, for the registers. The YM2148 has no
  data sheet: its registers' names are those of the machine's model (`Ym2148`), read from this ROM.
- Our own reading of the code, for everything else: nothing describes the program of `CALL MUSIC`, so its names are
  ours.
- Not used: any other disassembly of the ROM.

## How it was done

The code was found from the entries, the tables of calls, and the program's tables of keys, menus and events. It was
read routine by routine with the manuals, and a script wrote the first text from the names and comments; from here all
of it is maintained by hand. The tables that draw the screens are macros, which a script made from the bytes.

`Cx5mContractTests` presses keys of both keyboards at random and sends MIDI, and checks each `Keeps:` when a routine
returns. In four runs of a minute, longer than the test's own, it checked 160 of the 221 routines that have one, and
found one false.

## Decisions

The IDs are FMU.

- FMU-1. The names are the SDK's, after what each routine or variable does. The driver's documented ones are in
  `Also:`.
- FMU-2. The routines that a call's number picks have the name of what they do, and the calls' numbers are the
  enumerations `SetupCall` and `RealtimeCall`.
- FMU-3. The program's variables, in the memory that BASIC has for `PLAY`, are names in `Equates.asm`; the driver's
  blocks, whose addresses programs choose, are structures.
- FMU-4. Jumps into the middle of an instruction, `LD HL,nn` hiding two bytes or `LD D,n` one, are a `.byte` with a
  comment on what it skips, as in the MSX's source (MSX-5).
- FMU-5. The last 128 bytes of each half are hidden by the unit's registers. They are in the source, as they are in
  the ROM.

## What was found

- **Pitch bend is wrong twice.** The manual says that `BendPitch` takes a signed bend, but the code takes 128 for
  none. It also starts its product from the address of the bend instead of 0, so every bend is off by that address.
- **`ReadSlot` reads the wrong address in an expanded slot:** it saves AF where the MSX BIOS, whose routine it is,
  saves HL.
- `AddSemitones` tests the sign of what was added again, not of the sum, so a pitch over 127 stays.
- `StopDrives` tests its hook the wrong way round: it calls the disk interface's routine only when there is no
  interface. It also takes the first letter of a name for the file's device.
- `TestCartridge` can't find the third size of cartridge that it looks for.
- `ClearEventBuffer` writes a stray word before the end mark.
- The accompaniment looks for a bass without an instrument at address 0, and finds a space of the copyright message
  there that says it has its channel.
- `SetUpScreen` copies the characters past the end of the video RAM.
- `TakeError` tests for a full queue the wrong way round, so it does nothing for one.
- `ClearReceived` clears the wrong bit, so a buffer of received MIDI that was full stays marked full.
- `LoadClockA` and `CountClockA` take clock A's low two bits from bits 2 and 3 of a byte, where the manual has bits 6
  and 7.
- `RecordEvent` counts its room down wrongly: it stops up to 256 bytes early, or not at all with a room under 256.
- `GetVoice` clears the voice before it looks if there is an instrument, and then clears 64 bytes elsewhere.
- `LinkKeyboard` can't stop the notes that sound in operating mode 2.0, as it has locked the channels, and its test
  for a rhythm that waits looks at the wrong register.
- `ClockNewTracks` records a long time twice.
- `ShowChosenName` and `WriteSprite` are never called.
