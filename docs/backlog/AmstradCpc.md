# Backlog: the Amstrad CPC computers

Status: **started, 2026-12-26.** Jeremy asked for the CPC 464, 664 and 6128. The three machines run, in
[`Retrocore.Machines.Cpc`](../../src/Retrocore.Machines.Cpc); nothing launches them yet. The [decisions](#decisions) and
the [phases](#phases) go ahead as written unless he changes them.

Amstrad's CPC 464 (1984) is a Z80A, a ROM with the firmware and Locomotive BASIC, 64K of RAM, a 6845 and one custom chip,
the gate array, which makes the picture and shares the RAM with the Z80. It has a cassette recorder in its case. The 664
(1985) has a 3-inch disk drive there instead, with the disk interface that was sold for the 464 as the DDI-1, and a
later BASIC. The 6128 (1985) is a 664 with a second 64K of RAM.

## Decisions

1. **One machine id, `cpc`**, with the computer as its `model`: `464`, `664` and `6128`.
2. **The British ROMs**, 50 Hz, with Amstrad's name in the links that the firmware reads.
3. **Hitachi's HD6845S** as the 6845, which the diagrams have. Later boards have other makers', which differ in what
   programs that change it in the middle of a frame can do.
4. **A 464 can have the DDI-1**: giving it the disk ROM fits the interface and two drives.
5. **The 464 plus, 6128 plus and GX4000** (1990), with another gate array, are left out.

## The hardware

From the *CPC 464/664/6128 Firmware* manual (SOFT 968), Appendix XII, and the service manuals' circuit diagrams.

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | A Z80A at 4 MHz, a quarter of the 16 MHz crystal. The gate array holds its WAIT, so that it uses the memory or a port in one T-state of every four | `Retrocore.Cpu.Z80`, `CpcMachine` |
| Memory | 64K of RAM, or 128K, with the firmware's ROM over the first 16K and BASIC's or the disk interface's over the last, for reading only | `CpcBus` |
| Banks | The 6128's PAL: eight arrangements of its 16K blocks. The picture is always from the first 64K | `CpcBus` |
| Video | 160, 320 or 640 dots by 200 in 16, 4 or 2 of 27 colours, at an address and with a frame that the 6845 has, and a border | `CpcVideo`, `Crtc6845` |
| Interrupt | The gate array's, at every 52nd line, six a frame, in step with the vertical sync | `CpcVideo` |
| Sound | An AY-3-8912 at 1 MHz: channel A on the left, C on the right and B on both | `CpcAudio`, `Ay38910` |
| Keyboard | Ten rows of eight keys, two joysticks among them, chosen by the 8255 and read through the sound chip | `CpcKeyboard` |
| Printer | A latch of seven bits and the strobe, with `BUSY` read back | `CpcBus`, `ParallelPort` |
| Disks | A µPD765A with no interrupt and no DMA, for two drives of one side | `Upd765FloppyDrives` |
| Cassette | A level out, a level in and the motor, through the 8255, played from and recorded on `.cdt` tapes, and played from `.wav` | `CpcCassette`, `CpcTapeListener`, `SpectrumTapePlayer` |

Two things about the interrupt's counter were measured with programs run on MAME, and are in `CpcVideo`'s remarks:

- The counter of lines must have reached 32 for the vertical sync to interrupt as it starts the counter again. The
  manual doesn't say how many.
- The mode byte's bit 4 clears the whole counter, where the manual has it clear the top bit, as an acknowledge does.

One is a choice: the gate array shows two bytes as it reads the next two.

## Checked against MAME

`CpcOracleTests` runs MAME's `cpc464`, `cpc664` and `cpc6128` next to this machine. They take the same instructions in
the same microseconds from power-on to the first interrupt; every instruction of `SpectrumInstructionProgram` takes as
long, run from RAM; 600 interrupts that a program puts off and moves about come on the same lines; and the first screens
are the same, as is one whose border, colours and mode change all through the frame. The differences left are MAME's own or
follow a document here:

- An `OTIR` or `OTDR` that repeats takes MAME a microsecond more than its T-states and the wait rule come to.
- MAME answers an interrupt in a microsecond less than they come to.
- MAME's interrupt comes 45 microseconds later in the picture than the firmware manual's 125 after the vertical sync.
- MAME draws the first pixel of each line of the picture in another pen, and half levels as `$60`, not `$80`.

`CpcSoftwareTests` runs BASIC on each model, saves, lists and runs a program with AMSDOS, and starts CP/M 2.2 on a 664
and CP/M Plus on a 6128. Of 19 other disks tried on a 6128, 17 start their programs. One is the second side of a game,
with nothing to start, and one, *Bubble Bobble*, stops at an empty screen on MAME's 6128 too.

Of the 39 tapes in the plans repository's part of MAME's `cpc_cass` list, 36 load on a 464 up to the program's title or
its first question. The other three do no better on MAME's: two reset the computer (*Bomb Jack*, whose other copy loads, and
an *Elite*), and one's first record can't be read (an *R-Type*).

## Phases

1. **The three machines**, with their disk drives. Done: see above.
2. **Tapes**: `.cdt`, which is `.tzx` by another name, played and recorded, and `.wav`, played. Done. The signal's
   player and the device are the Spectrum's (`SpectrumTapePlayer`, `SpectrumTapeDrive`). `CpcTapeTests` saves a program
   and loads it back at both of BASIC's speeds.
3. **Launch and debug** in VS Code and the Desktop, and `docs/AmstradCpc.md`. A `.dsk` file must start the machine
   whose disk it is, a CPC or a Spectrum +3.
4. **Locomotive BASIC**: its language, 1.0 and 1.1, and debugging its programs.

Snapshots and the ROMs as source are not planned yet. Amstrad's permission for its ROMs in emulators covers the CPC's,
but says that parts of them are Locomotive Software's, whose permission is needed too.

## Documents

In the plans repository, `RetroCore/assets/docs/cpc`; its `README.txt` says where each came from. The first is the one
the machine follows.

- SOFT 968, the *CPC 464/664/6128 Firmware* manual, whose Appendix XII is the hardware
- The service manuals of the 464, 664, 6128 and the DDI-1, with the circuit diagrams
- SOFT 158A, the disk interface's firmware: AMSDOS, and the disks' formats
- SOFT 157, *Amstrad BASIC: The Complete Technical Specification*
- *The Anatomy of the CPC's*, with the gate array's pins

The ROMs are in `RetroCore/assets/cpc-roms`, and MAME's cassettes and disks in `RetroCore/assets/cpc-media`.
