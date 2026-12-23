# The Apple IIgs's sound tools: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSound.asm` and its folder: the Toolbox's tool set 8 in ROM 01's bank
`$FF`, `$3E00`-`$47FF`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsSoundToolTests` calls the
tools in the ROMs, through the Toolbox's dispatcher, and plays waves with them.

Documents: the *Apple IIGS Toolbox Reference*, volume 2 (1988), chapter 21, for the functions, the parameter block and
the errors; volume 3 (draft of 1989), chapter 47, for the sound chip's modes; the *Apple IIGS Hardware Reference*
(1989), chapter 5, for its registers; Apple's note *Ensoniq DOC* of 1985 for what a reset leaves in the chip.

## Decisions

- N1. ROM 01 only, as `Apple2gsAdb.asm`. The root refuses the other ROMs, which have other revisions of the code. ROM
  03's is in bank `$FC`.
- N2. The functions have Retrocore's names. A comment starts with the Toolbox's.
- N3. The bytes of the tools' page that the reference leaves to the application, 1-15 of a generator's block, are named
  as the Free-Form Synthesizer uses them.

## Found in the code

What differs from the reference:

- `FFStartSound` does not end a sound that is playing on the generator and start the new one. It gives `$0815`, and
  does so after the sound has ended too: the generator stays in use, and its bit in `FFSoundStatus` stays 1, until
  `FFStopSound`.
- `FFSoundDoneStatus` gives `$FFFF` when the generator has stopped and 0 when it plays, as volume 3 corrects volume 2.
- `FFStartSound` can give `$0817` too, when there is no handler for the sound chip's interrupts. Starting the tools sets
  one.
- `GetSoundVolume` sets the low byte of its result alone.

Bugs:

- `FFStopSound` for several generators frees only the last that it stops, the one with the lowest number. For the
  others it writes its zeros in the wrong place of bank 0: the high byte of X comes from the mask. ROM 00 also loses
  the number of the generator after the first one, so it does not stop the rest. ROM 03 has it right.
- `FFStopSound` adds the byte at `$20` of the tools' page, and not `$20`, to find the pitch's high byte. So that byte
  stays, and with generator 2 in use the zeros go to the second oscillator's pitch, or to its wave's address. ROM 00
  does not touch the pitches.
- It stops the oscillators with their mode as it was. In swap mode, stopping one of a pair starts the other, so after it
  the first oscillator plays on, with a volume of 0. ROM 03 changes the mode.
- When a wave ends in the second half of the buffer at its start, and no wave follows it, the second oscillator gets no
  pitch, volume or address. It plays that half with those of the sound before it. When there was none, its pitch is 0:
  the half never ends, and `FFSoundDoneStatus` stays 0. ROMs 00 and 03 do so too.
- When one short wave follows another, the generator starts as the one before it did: after a wave that fits in half a
  buffer the first oscillator does not start the second. ROM 00 does so too; ROM 03 has it right.
- The interrupt handler sets up an oscillator again after a new wave starts, by the parameter block that was read last.
  When another generator has read one since, the oscillator gets that one's pitch, volume and size.
- `SoundBootInit` counts the bytes of the sound RAM with X as the dispatcher left it, `$0108`, so the last `$0108` bytes
  are not filled. ROM 03 does so too, and ROM 00 fills them all.
- `WriteRamBlock` puts the error for a machine without a sound chip in the wrong register. The byte it looks at is
  always 0.

Other facts:

- Control-Reset leaves the sound chip with one oscillator enabled, and `SoundStartUp` does not enable the others. The
  start of the machine does, and in ROMs 01 and 03 `SoundShutDown`.
- The jump at `$E10148` gets the interrupts of oscillators 30 and 31, which the reference has as the system's.
- Error `$0816`, which the reference does not list, has code that nothing reaches.
