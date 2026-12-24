# The Apple IIgs's self-test: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSelfTest.asm` and its folder: the test of the machine in bank `$FF`,
`$7400`-`$7FFF` in ROM 00, `$7140`-`$7FFF` in ROM 01 and `$6400`-`$75FF` in ROM 03. It is written by the SDK from the
ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump when it
is there. `Apple2gsSelfTestTests` runs it in the ROMs: all of it (with `RETROCORE_IIGS_SELF_TEST` set), and a ROM with a
wrong sum. No test runs the burn-in, which needs a bit of the Mega II's that Retrocore leaves clear.

Documents: Apple II technical note IIgs #95, "ROM Diagnostic Errors" (1990), for the tests' order and codes; IIGSFR87
(the *Apple IIGS Firmware Reference*) for the battery RAM, the vectors, the Pascal 1.1 protocol and `DIAGTYPE`, the bit
of the burn-in; the *Apple IIGS Hardware Reference* for the switches, the clock chip, the sound chip and the shadowing.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. The tests share page zero and the pages from `$0800` on, so one place has a name for each test that uses it.
- N3. ROM 01's reset code that jumps here is `ResetAdb`, in `Apple2gsAdb.asm`.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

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
- The last word of this code, `$7FFE`, has the address of the tests' table. Nothing in the ROM uses it.
- ROM 03 tests the sum of all four of its banks, and on the 1 MB logic board the RAM of banks `$02`-`$0F`. It finds the
  board by the version of the microcontroller. When that does not answer, the address test pulls a byte that it did not
  push, and returns to a wrong place.
- In ROM 03 the shadowing test has codes of its own, 1-4, the address test's codes are in bank 0, the test of the first
  1 KB of a bank starts at 0 and gives a message for bad RAM, without the bits, and the shadowing test ends with RTL.

### ROM 00

- It has eleven tests: the sound test is not there. It does not fill banks `$E0` and `$E1` first.
- The first pass of a burn-in that starts with Open Apple down leaves out the clock's test and the battery RAM's.
- When the microcontroller does not answer, `AdbTest` runs into a `brk`: an `lda` has a word where the registers have 8
  bits.
- The address test does the four banks by itself, with the address plus the bank in each word.
- The beep at the end counts its delay itself, at the slow speed.
