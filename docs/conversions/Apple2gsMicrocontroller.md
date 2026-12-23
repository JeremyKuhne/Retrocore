# The Apple IIgs's keyboard microcontroller: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMicrocontroller.asm` and its folder: the firmware of the
microcomputer that runs the Apple Desktop Bus, the 341S0345 (3 KB, `$1400`-`$1FFF`) of the logic boards with ROM 00 or
01, and the 341S0632-2 (4 KB) of ROM 03's. It is written by the SDK from the chips' bytes; no Apple listing of it is
known. `Apple2gsMicrocontrollerSourceTests` checks both by SHA-256, and against the dumps when they are there. The
machine's tests run it, `Apple2gsAdbTests` above all.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 9 and appendix E, for the commands, the status byte
and the layouts; the *Apple IIGS Hardware Reference* (second edition), chapter 6, for the bus, the sticky keys and the
keypad's mouse; Apple's design paper *The ADB uC Tool Set* (1986) for the commands' lengths; Mitsubishi's *Series 740
Software User's Manual* (1989) and its data book of 1984 for the chip; and the logic board's schematic, sheet 5, for
its pins.

## Decisions

- N1. One source for both chips: `ROM_VERSION` 1 is the first one, which ROM 00's logic board has too, and 3 the second.
  Where they differ the source has `.if ROM_VERSION = 3`. Any other value is refused.
- N2. The second chip's source is at `$F000`-`$FFFF`, because its code has those addresses. The chip has 13 address
  lines, so the same memory is at `$1000`-`$1FFF`.
- N3. The chips' variables are at other addresses, so `Equates.asm` has two lists. A name in both means the
  same thing, but `BusModifiers` has the keys' bits in the second chip and counts of them in the first, and the first
  one's `KeyFlags` has two counts too.
- N4. The names are Retrocore's.
- N5. A bit of a port or a flag is named by its number, for `BBS`, `BBC`, `SEB` and `CLB`.

## Found in the code

- A tick comes about 120 times a second, from timers 1 and 2, and the keys' times are counted in it. Timer X is a
  watchdog: after about 0.28 seconds without a poll of the bus the program tells the 65C816 that it has lost its way,
  and starts again.
- The bus's bits are not timed. The code looks at the line from a row of branches, and the place where the line changed
  says whether the bit is a 0 or a 1.
- At a start it waits for the 65C816's Sync, and goes on with settings of its own (mouse 3, keyboard 2) when none comes.
- Sync, `$07`, takes four bytes in the first chip: the modes and those of the command `$06`. In the second it takes four
  more, those of `$12` and `$13`, which no document has.
- An answer goes to the 65C816 in the opposite order to the one that its bytes came in from the bus.
- In the first chip a Talk returns with the carry set when the command could not be sent, as if bytes had come. The
  second returns with it clear.
- In the first chip the speed's setting has a bit 3 that no document has: with it, Control does not make the repeat
  faster.
- Only the first chip reads the built-in keyboard of an Apple IIe that was made into a IIgs. A key's change counts when
  two looks in a row have it, and a look keeps three changes at most.
- The languages' and the layouts' numbers are the *Firmware Reference*'s, and Dvorak and Canada are layouts alone.
- The second chip has the commands `$12`-`$18`, `$20` and `$21`, which no document has: the mouse's tracking and the
  keypad's mouse, two keys that pulse outputs of port 1, those outputs, and turning the sticky keys and the keypad's
  mouse on and off. The logic board leaves port 1's pins alone, so nothing shows what they were for.
- With the sticky keys, a modifier key is down until the next key; twice locks it, and a third time lets it go. Shift
  five times by itself turns them on and off.
- The second chip's version is 6, and the first one's 5.
- A word at `$1FF2` of each chip makes the sum of its words, each carry added in, come out as the self-test expects.
- The commands `$41`-`$47`, which no document has, are taken as `$49`-`$4F`.
- When it has lost its way, only the first byte that it sends is the status that says so. While the 65C816 takes more,
  it sends `$17`, a number that was left in Y.
- In the first chip a key of the built-in keyboard that goes down overwrites the list of the column's other changes with
  the layout's number, so another key that changes with it may be taken at a later look.
- Control, Command and Escape's character is marked not to repeat, but the mark is lost before the repeat looks at it.
