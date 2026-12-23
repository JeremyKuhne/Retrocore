# The Atari ST's keyboard's program: conversion log

`src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm`: the program of the HD6301V1 in the keyboards of the ST
family, MAME's `keyboard.u1` (`$F000`-`$FFFF`). It assembles byte for byte to that ROM. Atari published no listing of
it, so the names are the SDK's own.

## Sources and citations

- **IKBD85**: what the program does, before its code was read: the commands and their parameters, the reports, the
  keys' codes, and the test at power-on.
- *IKBD Internals* (ST Development Kit part 4, Atari, 1985): the same commands and codes in short, and the keyboard's
  hardware.
- The *HD6301/HD6303 Series Handbook* (Hitachi, 1989): the instructions, the registers and their bits, and the
  interrupts. The registers' names here say what they do (`SerialStatus` for the handbook's TRCSR), as elsewhere in
  the SDK's converted sources.
- The keys' columns and rows, and the mouse's and joysticks' lines, are those of the ST's schematic and service manual,
  as `StKeyboardPins` has them.
- No other listing, disassembly or emulator of the program was read.

## How it was done

1. **Finding the code.** The vectors, the table of commands and the tables' readers gave the disassembler its entry
   points and data.
2. **Naming.** Each routine and each byte of RAM, read from the code and checked against IKBD85.
3. **Writing the source.** The disassembly was rewritten a part at a time in the maintained style, and assembled and
   compared with the ROM after each. It is maintained by hand from here.
4. **Checking the comments.** `StKeyboardTests` runs the program and asks it: its modes, its clock over the ends of
   days, months and years, the mouse's position and scale, and most of the faults below.

## Decisions

- IKB-1. One root, which has the overview, and ten files: the equates, the RAM, and eight of code in address order
  (start and main loop, keys, mouse, joysticks, commands, inquiries, reports, interrupts).
- IKB-2. RAM that several routines use for different things is `Work1` to `Work4`; a routine's comment says what it has
  in them. Bytes with two uses have two names, the second defined from the first (`KnownFire = RepeatCountdown`).
- IKB-3. State bits are masks named for what is true when they are set, documented with the byte they are in.
- IKB-4. Faults and differences from IKBD85 are documented where they are, not fixed:
  - of the keys that are stuck at power-on only the first is reported (`Reset`);
  - a step of the mouse moves its position by the scale, where IKBD85 has the scale as the steps that move it by one,
    and the second of two steps that are found together by the position's high byte (`MoveCoordinate`);
  - a wheel of the mouse that trembles on an edge moves on in its last direction (`ReadWheel`);
  - the command that keeps the mouse's position doesn't reset it (`SetMousePosition`);
  - joystick 1's button gives no key when joystick 0 gives arrow keys (`ArrowsFromJoystick`);
  - a load of memory leaves out bytes of 0, where IKBD85 has it take any, and the byte after it is taken as the
    parameter of the last byte loaded (`LoadMemory`);
  - after a load of no bytes the program takes no more commands until power-on or a break that
    resets it (`LoadMemory`);
  - after a refused reset a command that takes parameters runs with old ones (`ResetCommand`);
  - keys are still reported while the fire button is watched, as the timer's interrupt tests that with `BITB` and then
    branches on the carry, which `BITB` leaves alone (`TimerInterrupt`);
  - the same test loses about one tick in 65, and all those of a break, while there are two joysticks;
  - the tenths of a second that time the arrows' repeats take 101 of the ticks that are left, and the hundredths that
    time the reports of monitored joysticks 11 (`TENTH_TICKS`, `HUNDREDTH_TICKS`).
- IKB-5. The bytes between the sum's byte and the vectors are what the ROM has there (`Unused`). The program doesn't
  reach them, and its sum leaves them out.

## Checks

- `StKeyboardRomSourceTests` pins the digest, and compares the build with the dump when `RETROCORE_ATARIST_ROMS` names
  a folder that has it.
- The Atari ST's tests run this build, so those of the keyboard need no dump, and `StKeyboardDebugTests` stops at a
  breakpoint in the source.
- `AtariStDocumentationIsCleanInTheEditor` runs the editor's lint on it.
