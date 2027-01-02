# Backlog: the Commodore VIC-20, 64 and 128

Status: **built.** The [VIC-20](../Vic20.md), the [64](../C64.md) and the [128](../C128.md), with their tapes,
cartridges, 1540, 1541, 1571 and 1581 drives, ROM sources, debuggers and clients, are done. What is left is below.

## Later

- The 64C (the 8580 and 251913-01's combined ROM), the SX-64, the VIC-1001, the 128D and 128DCR.
- A light pen for the host to point (the VIC-II's latch is built).
- The CIA's PC handshake pin, for user-port parallel cables.
- [RS-232](../C64.md#debugging) cables that use the CIAs' serial ports to go faster than the kernal's 2400 baud.
- [Disk speed](MediaSpeed.md): skipping proven standard operations without changing the true-drive path that fast
  loaders and uploaded code need.
- A closer model of the filter distortion of the 6581 and the 8580. reSID, which MAME and VICE use, is GPL, so the SID
  is our own model and stays so.

Not planned: the Plus/4 and 16 (the TED chip), the CBM-II, the 65 and the 64DTV, and third-party ROMs such as JiffyDOS.

## Known gaps

**All three**

- Keys and game controllers are the 64's joysticks in every client, but the VIC-20's and the 128's only in the
  Desktop.
- A 1571 joins the 128 only. The 64 takes 1541s and 1581s, and the VIC-20 1540s and 1541s; a 1571 would run there as a 1541.

**VIC-20**

- Banked cartridges (Mega-Cart, Final Expansion).
- What the photographs and notes with VICE's programs show of real chips: a row that the line's end cuts short moves the
  rows after it (`vic_9000test`), and the 6560 counts to raster line 0 some 33 cycles late (`vic_line0`).

**64**

- VICE's VIC-II screenshot programs that the 64 fails are in
  [`C64TestProgramKnownFailures.txt`](../../tests/Retrocore.Tests/C64TestProgramKnownFailures.txt), with what is known
  of each. Most look like faults in VICE's references: the captures of real machines in the `modesplit` program's
  `screenshots` folder agree with the 64, not with its references. Those in the `videomode` program's settle little of
  the few dots left on PAL: of `videomode1`'s, `videomode-v`'s and `videomode-z`'s they show one clearly, as the 64
  has it in the first two and as the reference has it in the third, and for `videomode-x` the 6569R1's agrees with the
  64 and the 6569R5's with neither throughout.
- EasyFlash's flash is read as ROM, so nothing can be written to it, and its boot jumper is not modeled.
- The Action Replay's Mk2 to Mk4 boards, and other freezers.
- The Terminator 2 multicart (a 512 KB Ocean cartridge) has not been seen to start.
- Whether a Final Cartridge III's freeze selects bank 0. Here it keeps its bank. The Final Cartridge's and the III's
  freezes are tested on the bus alone, not through their ROMs as the Action Replay's is.
- VICE's spritegap3 passes, matching the 6569R1's dump. The R3's differs for sprite 0 at X 0, unexplained.
- The SID, where it has not been checked against the chip. perfect6581, the netlist its voices were checked against,
  simulates voice 3 and the digital parts alone, and VICE's test programs, which carry what real chips gave, read voice
  3 alone, which leaves:
  - waveforms selected together, mostly the AND of their parts, where chips of both models give less;
  - noise with the pulse on the 6581, which reads 0 here and on a chip rises to `$FC` in TEST;
  - sync, which needs voices 1 and 2, and ring modulation by a source whose bit 23 is set;
  - how a voice with no waveform fades (here all at once, after about two seconds), and how long TEST takes to fill the
    noise register (`$A000` cycles here);
  - the filter's curves, the same for both models, the DAC's non-linearity and the DC offset's size;
  - how long the data lines hold the last byte (`$2000` cycles on the 6581, `$A2000` on the 8580), and
    whether it fades all at once;
  - the 8580's shift at TEST's end for the pairs of waveforms on which two measured chips differ (one of them is
    unstable from noise with the pulse to the same, so the other is followed there), and what RING does to the noise
    the triangle writes back.
- Whether the 6522's interrupt reaches the processor a cycle after its flag in the 1541, 1571 and PET too, as measured on
  the VIC-20: `timera`, measured on 1541s, passes either way.
- VICE's `skew1` expects a D64's tracks not to line up, as a real format leaves them; here they do.
- Which of CIA 1's PA6 and PA7 connects which port's paddles to the SID, and whether high connects them, taken from the
  64's references.
- The SID's EXT IN pin.
- `C64Machine` and `C128Machine` are internal, where the VIC-20's and the PET's are public. The 64 was to stay so until
  it had its tapes and cartridges, which it now has, so whether to make them public is open.
- The keypad joystick and the key bar have not been tried in a real editor window.

**128 and 1571**

- Whether CIA 1's FLAG also takes the fast serial bus's SRQ. The Programmer's Reference Guide's map says so, but with
  it connected the boot's fast byte sets FLAG where MAME's trace does not, so FLAG follows only the tape.
- Whether common RAM at the top of memory overrides a page pointer's bank byte, as common RAM at the bottom does. The
  guide doesn't settle it.
- The 1571's motor reaches speed at once. No document at hand gives its start time, and MAME's DOS retries its first
  jobs where ours succeed.
- The debugger and the clients cannot put an MFM disk in a 1571. `Cbm1571.InsertFloppy` takes one, but a GCR disk put
  in later takes it out without handing it to anyone, which must be fixed first.
- A cartridge or a function ROM in the 128. `C128Bus` takes both, but no launch option or client puts one in.
- What the RESET line does to the VDC, which keeps its state here.
- CP/M's boot disk is a 1571's or a 1541's: the 1581's own CP/M disk has no boot sector, so it is drive B.
- What the 1571's VIA 1 drives with PA6, which its DOS makes an output.
- What the high nibble of the color RAM reads as. `C128Bus` reads `$F`; the 64 reads the VIC-II's last fetch there.
- `$D030`'s test bit. VICE's `d030` programs that set it (`d030-*_02_*`, `d030-*_03_*`, `d030-32c*` and `d030-vadjust*`)
  draw another picture than their references, which were made with VICE. No capture of a real 128 has been found to go
  by.
- A black stretch in the picture's first line, which VICE's references for `d030-2mhzmode0` to `7`, `d030-2mhzdec` and
  `d030-2mhz_hb_80` have and the 128 doesn't. The rest of those pictures agrees, but for 4 dots of `d030-2mhzdec`.
- A PAL 128. `C128Machine` takes the VIC-IIe's model, but no launch option gives it one.
- A Retrocore project can target the `c128` with the `bare` environment, but there is no `machine.inc` for it yet.
- The WD1770's status bits 7 (motor on) and 5 (spin-up done), its spin-up sequence and its track 0 input. DOS 3.0
  needs none of them.
