# Backlog: tape and disk speed

Status: **built, with Skip for a few tapes, the 1541, the PET's 4040, the Apple II's and III's 5.25-inch disks, the
Apple IIgs's 3.5-inch and 5.25-inch disks, the Macintosh's floppy disks, and the floppy disks of the machines with a
µPD765: the IBM PC, PC AT, PCjr, Tandy 1000, Amstrad CPC and Spectrum +3.** The three choices, Normal, Fast and Skip,
and what Skip supports are in [Devices](../Devices.md#media-speed) and the [debug adapter
guide](../DebugAdapter.md#media-speed): canonical single-program tapes on a PET 4032 with BASIC 4 and a PET 2001 with
BASIC 2, and a TRS-80 `level2` project's SYSTEM tape, `LOAD` from a 1541 on the C64 and VIC-20 and from a 4040 on the
PET, DOS 3.3's and ProDOS's waits on an Apple II and IIgs, those of the Apple III's ROM and SOS, the waits of the IIgs's
own firmware, the reads of a Macintosh's ROM, and the µPD765's own waits. In Skip, everything else runs at Fast speed.
What is left is Skip for more of the drives, and the tests that still run at Fast or Normal speed.

## Skip for more drives

The candidates are separate follow-ups, not promises of Skip support. Profile the existing exact path before committing
to a shortcut.

| Priority | Drive or workload | Candidate and gate |
| --- | --- | --- |
| Next | **PET other tapes / BASIC 1** | Expand the cassette path one ROM or format at a time. Prove matching cleanup and recovery with a ROM SAVE fixture and real recordings before enabling it. Supported T64 archives play as a synthesized tape; one whose single program synthesizes the canonical tape qualifies as that tape does, but recognizing the archive alone does not accelerate LOAD. |
| Later | **More of the Apple II's 5.25-inch disks** | DOS 3.3, ProDOS 8 and the boot ROMs Skip their waits on a II, II Plus, IIe, IIc, IIc Plus and IIgs. DOS 3.2's RWTS looks for 13-sector address fields. What is left of a DOS 3.3 load is mostly its own copying a byte at a time. |
| Later | **BBC DFS / Intel 8271** | Little to gain: a `*LOAD` of 9.5 KB takes 4 seconds in all. Try command-level seek/rotation shortening before considering a complete read shortcut. The controller is already byte-level. Keep command/result semantics and data request/NMI pacing, overrun and error behavior; don't bypass DFS with a host file copy. |
| Later | **Apple III's byte decoding** | The ROM and SOS Skip their waits. What is left of a SOS start is mostly reading and decoding each byte. The Pascal self-rebuilds opt in to a standard-sector read shortcut on their private `.D2` tools disks, which could become general. |
| Later | **MSX2+ FS-A1WX and turbo R FS-A1ST** | Their TC8566AF is a µPD765, so it could leave out its waits as the PC's does. The other MSX disk interfaces have Western Digital controllers. |
| Later | **PET 2040, and project boots** | `LOAD` from a 4040 Skips with BASIC 2 and BASIC 4. The 2040's DOS 1.2 has other variables and its disks another layout. A project's boot from its disk on a 4040, the adventure's among them, doesn't Skip yet, and hasn't been measured. |
| Later, measure first | **Apple block devices / ProFile / 3.5-inch controllers; Atari SIO disks** | High-level devices may already avoid most physical work; separate cosmetic activity decay from guest-visible waits. Try only a measured, supported read command, preserving status, data and handshake; for Atari keep the real 810 drive variant separate from the SIO-command model. |
| Later, measure first | **TRS-80 floppy family / CoCo / Kaypro / Altair disks** | Benchmark by controller, ROM and disk format. Keep DRQ/INTRQ and lost-data behavior, DMA on Model II, CoCo HALT/NMI signaling, real status/error paths, and raw track operations. A shared WD controller is not proof of a shared firmware contract, but the µPD765's way, where the controller leaves out the turning and stepping and programs see the same bytes at the same rate, doesn't depend on the firmware. |
| Later, measure first | **VIC-20, Apple-1, BBC, TRS-80, CoCo, Altair and Atari tapes** (but for a TRS-80 `level2` project's 500 baud SYSTEM tape, which Skips) | Use verified ROM/loader receive boundaries with known image types, not a change to common waveform clocks. Preserve addresses, framing/checksums and status, transport and continuation. Distinguish variants such as TRS-80 250/500/1500 baud; test a real timing or unsupported-loader case for each. |
| Later | **Commodore serial 1571/1581, and the C128** | `LOAD` from a 1541 or 1540 Skips on the C64 and VIC-20. The 1571 has its own DOS and the C128 its own kernal, with a fast serial bus and burst loads; the 1581's DOS keeps a track in a cache. A C64 or VIC-20 project's boot from its disk doesn't Skip yet either. Each drive needs its own receive boundary and DOS variables. Keep the [true-drive design](../C64.md) for drive programs and fast loaders. |

Parent measurements across six SOS/DOS/DFS launches were **2.19 s** in combined disk boot and program load and
**2.02 s** in subsequent game-data reads, unpinned and already unthrottled. These are aggregate ceilings, not speedup
forecasts. Don't infer that a faster motor setting would recover them. For comparison, the PET's 194 million cycle
`LOAD` took 5.741 s in Normal at `max` and 0.258 s in Skip (medians of ten, Release JIT, Ryzen 7 9700X).

Loads and boots at Fast, but for the rows that say Skip, in one January 2027 run on a shared cloud machine, so only large
differences mean much. The 1541 was the slowest for what it loads, and so came first:

| Load | Guest seconds | Host seconds |
| --- | --- | --- |
| C64, 1541, a 167-block program | 106.4 | 25.9 |
| The same in Skip | 4.8 | 0.8 |
| C64, 1541, an 82-block program | 58.6 | 14.2 |
| Macintosh Plus, boot | 60 | 18.5 |
| The same, while the drive is on | 27.2 | 9 |
| The same in Skip | 7.4 | 3.5 |
| Macintosh SE FDHD, boot from a 1.4 MB disk, while the drive is on | 31.1 | 9.3 |
| The same in Skip | 9.0 | 3.2 |
| IBM PC, DOS 3.3 boot | 67.6 | 17 |
| Apple IIgs, boot | 40 | 9.6 |
| Apple IIgs, boot of System 6.0.1, while the drive is on | 72.3 | 18.1 |
| The same in Skip | 37.4 | 7.3 |
| Apple IIgs, boot of System 3.2, while the drive is on | 76.1 | 23.7 |
| The same in Skip | 23.2 | 4.7 |
| Atari 800, 810 boot | 11.1 | 2.4 |
| PET, 4040, `LOAD"*",8` | 5.9 | 1.3 |
| PET, 4040, a 71-block program | 12.1 | 2.7 |
| The same in Skip | 4.5 | 1.2 |
| Kaypro, CP/M boot | 3.9 | 1.2 |
| Apple IIe, DOS 3.3, `BLOAD FPBASIC` | 18.1 | 1.1 |
| The same in Skip | 7.8 | 0.6 |
| Apple IIe, ProDOS 2.4 boot, while the drive is on | 9.9 | |
| The same in Skip | 3.6 | |
| TRS-80 Model III, boot | 2.9 | 0.4 |
| BBC, `*CAT` | 2.0 | 0.3 |

While the drive is on in a boot from it, at Fast, in the same kind of run:

| Boot | Guest seconds | Host seconds |
| --- | --- | --- |
| Apple III, SOS | 39 | 3.8 |
| The same in Skip | 18.6 | 2.8 |
| CoCo 3, OS-9 | 17.8 | 2.9 |
| IBM PC, DOS 3.3 | 13.2 | 3.2 |
| The same in Skip | 3.8 | 1.0 |
| PC AT, DOS 3.3 | 10.4 | 3.0 |
| The same in Skip | 3.3 | 1.1 |
| PCjr, DOS 2.1 | 7.7 | 1.6 |
| The same in Skip | 2.3 | 0.5 |
| Spectrum +3, a game of 1988 | 26.9 | 4.0 |
| The same in Skip | 2.5 | 0.5 |
| Amstrad CPC 6128, a game of 1991 | 14.1 | 1.2 |
| The same in Skip | 3.9 | 0.4 |
| Apple IIgs, ProDOS from a 5.25-inch disk | 10.5 | 1.7 |
| The same in Skip | 4.6 | |
| Tandy 1000, DOS | 10 | 2.5 |
| The same in Skip | 4.9 | 1.2 |
| Atari 800, 810 | 7.3 | |

## What each follow-up needs

[`PetTapeSkip`](../../src/Retrocore.Hosting/PetTapeSkip.cs) and
[`Trs80TapeSkip`](../../src/Retrocore.Debug/Trs80TapeSkip.cs) are the pattern for a tape, and
[`SerialDiskSkip`](../../src/Retrocore.Hosting/SerialDiskSkip.cs) and
[`PetDiskSkip`](../../src/Retrocore.Hosting/PetDiskSkip.cs) for a drive with its own processor, which they leave
untouched. [`Apple2DiskSkip`](../../src/Retrocore.Hosting/Apple2DiskSkip.cs) is the pattern for a drive that the
computer's own processor reads byte by byte: it takes out only the waits, so there is no state to rebuild.
[`Apple2gsDiskSkip`](../../src/Retrocore.Hosting/Apple2gsDiskSkip.cs) does so for the IIgs's firmware, and gives the
5.25-inch disks to the Apple II's.
[`MacDiskSkip`](../../src/Retrocore.Hosting/MacDiskSkip.cs) goes a step further for such a drive: it also reads a sector
that is without errors, in place of the one routine that does.
[`Upd765DiskSkip`](../../src/Retrocore.Hosting/Upd765DiskSkip.cs) is the pattern for a controller that takes commands
for whole sectors: the controller leaves out its own waits, and no program needs to be recognized.

For each of them:

- **Capture the real transition first,** in Normal at `max`: memory, registers, status and work bytes, interrupt sources
  and the medium's position, just before the transfer and where the ROM goes on. Determine which changes the continuation
  needs, and which are only effects of elapsed time.
- **Intercept one call site, not every call to the reader.** The ROM still chooses the file and prints its messages.
  Check the caller, the medium and the RAM bounds there, and fall back before anything is changed if support isn't
  proven. Then let the ROM finish. Don't invent elapsed cycles or restore a snapshot of the whole machine.
- **Errors keep the real path.** Malformed data must not become a success, and a failure inside the transition is
  reported, not retried from a half-modified state.
- **Test Skip and the fallback separately.** Assert that the accelerated operation ran as Skip and used far fewer cycles;
  a passing transcript on the fallback isn't a Skip pass. Compare failures with the realistic path, and keep one short
  realistic timing test.
- **Measure one load before the full matrix,** in Release, with interleaved Normal and Skip runs of the same medium, ROM
  and launch settings. Assess the
  [Native AOT PGO profile](../../.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance) if a shared
  stepping or Desktop hot path changes.
- **Record** the exact supported variants, the oracle, the entry and return boundary, the unchanged state, the
  intentional timing losses and the fallback cases, and update the support documents in the same change.

## Tests that run at real speed

DAP and editor test launches default to Skip, and adopted machine tests use bounded completion waits. Some direct BBC
disk and tape (`BbcTapeTests`, `BbcDiskTests`), Atari tape and Model 100 cassette tests, SoftCard /// CP/M, and the
VIC-20 serial-disk command tests, which need disk-specific fidelity opt-outs, still run the machine directly. Convert
them where their fixtures are: MAME's `bbcb`, `a800` and `c1541` sets, the Model 100 ROM and the SoftCard /// master.
This is not a complete file inventory. Direct firmware, loader-timing and write tests must continue to exercise the
realistic path.
