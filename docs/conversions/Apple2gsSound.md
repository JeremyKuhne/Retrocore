# The Apple IIgs's sound tools: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSound.asm` and its folder: the Toolbox's tool set 8: bank `$FF` of
ROM 00, `$3E00`-`$4AFF`, and of ROM 01, `$3E00`-`$47FF`, and ROM 03's bank `$FC`, `$CB53`-`$D6B1`. It is written by the
SDK from the ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the
dump when it is there. `Apple2gsSoundToolTests` calls the tools in the ROMs, through the Toolbox's dispatcher, and plays
waves with them.

Documents: the *Apple IIGS Toolbox Reference*, volume 2 (1988), chapter 21, for the functions, the parameter block and
the errors; volume 3 (draft of 1989), chapter 47, for the sound chip's modes; the *Apple IIGS Hardware Reference*
(1989), chapter 5, for its registers; Apple's *Ensoniq DOC ERS* (June 1986) for what a reset leaves in the chip.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. The functions have Retrocore's names. A comment starts with the Toolbox's.
- N3. The bytes of the tools' page that the reference leaves to the application, 1-15 of a generator's block, are named
  as the Free-Form Synthesizer uses them.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

What differs from the reference:

- `FFStartSound` does not end a sound that is playing on the generator and start the new one. It gives `$0815`, and
  does so after the sound has ended too: the generator stays in use, and its bit in `FFSoundStatus` stays 1, until
  `FFStopSound`.
- `FFSoundDoneStatus` gives `$FFFF` when the generator has stopped and 0 when it plays, as volume 3 corrects volume 2.
- A wave of 0 pages is one without pages, and not one of 65,536 as volume 3 has it. When the halves of the buffer have
  one page, the generator plays what was there before.
- `GetSoundVolume` sets the low byte of its result alone.

Bugs:

- `FFStopSound` for several generators does not free one when it also stops another of the 8 below it: `FFSoundStatus`
  has its bit at 0, but `FFStartSound` refuses it with `$0815`. Its zeros go to the wrong place of bank 0 then: the
  high byte of X comes from the mask. The generator with the lowest number is always freed. ROM 00 also loses the
  number of the generator after the first one, so it does not stop the rest. ROM 03 frees them all.
- `FFStopSound` adds the byte at `$20` of the tools' page, and not `$20`, to find the pitch's high byte. So the pitch's
  high byte stays, and with generator 2 in use the zeros go to the second oscillator's pitch, or to its wave's address.
  ROM 00 does not touch the pitches.
- It stops both oscillators in the mode of the first. In swap mode, stopping one of a pair starts the other, so after
  it the first oscillator plays on, with a volume of 0. ROM 03 changes the mode.
- When a wave of more than one half and at most two has no wave after it, the second oscillator gets no pitch, volume
  or address. It keeps those it had: after `FFStopSound` the volume is 0. After the start of the machine its pitch is
  0, so that half never ends and `FFSoundDoneStatus` stays 0. ROMs 00 and 03 do so too.
- In the same way a last wave that the interrupt handler starts, and that ends in the half it fills, plays with the
  pitch, the volume and the size of the wave before it.
- When a wave that fits in half the buffer has another after it, the generator starts as the last one without such a
  second wave did. If that one had a single oscillator, on whichever generator, the first oscillator does not start the
  second here. ROM 00 does so too; ROM 03 has it right.
- The interrupt handler sets up an oscillator again after a new wave starts, by the parameter block that was read last.
  When another generator has read one since, the oscillator gets that one's pitch, volume and size.
- `SoundBootInit` counts the bytes of the sound RAM with X as the dispatcher left it, `$0108`, so the last `$0108`
  bytes are not filled. ROM 03 does so too, and ROM 00 fills them all.
- `WriteRamBlock` puts the error for a machine without a sound chip in the wrong register. The byte it looks at is
  always 0.

Other facts:

- Control-Reset leaves the sound chip with one oscillator enabled, and `SoundStartUp` does not enable the others. The
  start of the machine does, and in ROMs 01 and 03 `SoundShutDown`.
- The jump at `$E10148` gets the interrupts of oscillators 30 and 31, which the reference has as the system's.
- Error `$0816`, which the reference does not list, has code that nothing reaches.
- `ReadDOCReg`, which only ROM 03 has, gets the generator's mode, and does not put it in the block, where volume 3 has
  it.
- In ROM 03 `FFStopSound` sets both bytes of the pitch to 0.

### ROM 00

- `UserSoundVector` gets the interrupts of the generators with a mode that is not a wave's. The start of the tools sets
  it to a stop of the machine with the error `$0814`, without a message of its own. Those of oscillators 30 and 31 are
  not kept apart: they read a byte past the end of `GeneratorBlocks`.
- `SelectSoundMemory` writes only the low byte of the address.
- `StopGenerators` loses its number after the first generator that it stops, so it goes on with a wrong one.
- `SoundShutDown` clears the tools' memory, 18 bytes, and the start of the tools does not set the pitches, the waves'
  addresses and their sizes to 0.
- The version is `$0100`.
