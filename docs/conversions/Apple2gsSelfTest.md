# The Apple IIgs's self-test: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSelfTest.asm` and its folder: the test of the machine in ROM 01's
bank `$FF`, `$7140`-`$7FFF`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsSelfTestTests` runs it in
the ROMs: all of it (with `RETROCORE_IIGS_SELF_TEST` set), and a ROM with a wrong sum. No test runs the burn-in, which
needs a bit of the Mega II's that Retrocore leaves clear.

Documents: Apple II technical note IIgs #95, "ROM Diagnostic Errors" (1990), for the tests' order and codes; IIGSFR87
(the *Apple IIGS Firmware Reference*) for the battery RAM, the vectors, the Pascal 1.1 protocol and `DIAGTYPE`, the bit
of the burn-in; the *Apple IIGS Hardware Reference* for the switches, the clock chip, the sound chip and the shadowing.

## Decisions

- N1. ROM 01 only, as `Apple2gsSmartPort.asm`. The root refuses the other ROMs, which have other revisions of the code.
- N2. The tests share page zero and the pages from `$0800` on, so one place has a name for each test that uses it.
- N3. The reset code that jumps here, at `$FF854E`, has no source yet.

## Found in the code

- The burn-in is the factory's: bit 7 of `$C046` chooses it. It runs the tests again and again and keeps a record in
  the battery RAM's bytes `$A1`-`$B6`: a mark, "KRG", the passes to do, a mask of the tests, the passes done, good and
  bad, and the last failure. It signals by annunciators 0 and 1 and by phases 1 and 2 of slot 6.
- The note has the first code of the sound test in `BB`. ROM 01 shows it in `DD`, the last. The note's codes for the
  serial test go on from 1 with 4, for a transmitter that is not empty; ROM 01 has 1 and 5 to 9, and no 4.
- The clock test and the shadowing test fail without a code of their own. The note's only code for the clock, 01 in
  `DD`, is the one that any fatal error of the system gives.
- The clock test leaves its test's time in the clock when it fails.
- The address test runs with bank `$E1` as the data bank, so its codes go to `$E1/0316`, and the message has zeros.
- A failure of the battery RAM's test leaves the test's bytes there: the settings are lost.
- The RAM test's part for the first 1 KB of banks `$01`, `$E0` and `$E1` starts at `$0001`: the register that should be
  0 has what the part before left. The last byte of each range is not tested: `$BFFF`, `$FFFF`, and `$DFFF` of the
  language card's first bank.
- Bad RAM in the first 1 KB of a bank ends in a crash and not in a message: the test leaves the byte's old value on
  the stack, and RTS takes it as part of its address. It also takes the bits from the wrong byte above `$00FF`, since Y
  is made 8 bits wide first.
- The sound RAM's address test does not fail when the byte that it wrote is nowhere.
- The ROM test puts "RM" at the start of the third line when the sum is wrong, as the note says, but the screen is
  cleared right after it: a failure shows its codes there instead. ROMs 00 and 03 show no "RM" either.
- The sum of the ROM is `$1234`, with the carry of each addition in the next. A word in it makes it so.
- The keyboard's microcontroller has one of two sums, `$F772` or `$2672`.
- A failure is printed on slot 1's port. The code copies one byte too many of the printer's settings, which becomes the
  first setting of the modem port, and one too many of the calls.
- The self-test starts by filling banks `$E0` and `$E1` from `$0800` to `$C000` with what A has, not with 0.
- The interrupt handler for the clock's second can turn a scan line's interrupt off, which nothing asks for: the note's
  code 7, for the scan line, does not come from ROM 01.
- The shadowing test ends with RTS where the others have RTL. The stack is set again for the next test, so the byte that
  stays does no harm.
- The word before the bank's end of this code, `$7FFE`, has the address of the tests' table. Nothing in the ROM uses it.
