# Backlog: the MSX computers

Status: **started, 2026-12-25.** Jeremy asked for the MSX. The machine itself runs, in
[`Retrocore.Machines.Msx`](../../src/Retrocore.Machines.Msx), and is launched and debugged from VS Code and the Desktop
([Msx.md](../Msx.md)). The
[decisions](#decisions) and the [phases](#phases) go ahead as written unless he changes them.

MSX is a standard, not a machine: from 1983 many makers sold computers with the same Z80, video, sound, I/O ports and
Microsoft BASIC, so that one cartridge or tape ran on all of them. What differs between makers is the size and place
of the memory, how the slots are wired, and extras. The MSX2 (1985), MSX2+ (1988) and turbo R (1990) each add to it.

## Decisions

1. **The original MSX first**, the MSX2 later.
2. **The Spectravideo SVI-728 is the first model** (1984, 64 KB). Its [service manual](#documents) has the schematics
   of the whole computer, so the machine is built from what its maker drew. Its slots are the simplest there are:
   ROM, RAM, cartridge and expansion bus, one to a slot, with none expanded. It is a plain MSX, so other makers'
   software runs on it.
3. **NTSC is the default**, with PAL as the `video` option. The SVI-728 was sold with both, a TMS9118 or a TMS9129,
   and the ROM in hand is the one that calls itself international and 60 Hz (its bytes at `$2B` and `$2C` are `$11`).
4. **One machine id, `msx`**, with the computer as its `model`, `svi728` when left out.
5. **The Philips NMS 8250 is the first MSX2** (1986), as the model `nms8250`. Its service manual has the schematics and
   the memory layout, and it has a disk drive built in. It is a PAL machine: slot 0 is the 32 KB ROM, 1 and 2 the
   cartridges, and 3 is expanded, with the second ROM in 3-0, 128 KB of RAM behind the memory mapper in 3-2 and the
   disk interface in 3-3.
6. **The Panasonic FS-A1WX is the first MSX2+** (1988), as the model `fsa1wx`. There is a schematic of the whole
   computer, dumps of its ROMs, and MAME runs it to compare with. It has MSX-MUSIC and a disk drive built in.
7. **The Yamaha CX5M is the first of the other makers' models** (1984), as the model `cx5m`. It is the MSX that musicians
   bought: an MSX1 with an FM synthesizer, a music keyboard and MIDI. Its service manual and the FM unit's circuit are at
   hand, with the ROMs. It is a PAL machine; the North American CX5MU is NTSC.

## The hardware

From the service manual's schematics, STM-728-001 to 009.

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | A Z80A at 3.579545 MHz, a third of the video crystal. The board adds one wait state to each opcode fetch; an interrupt acknowledge samples WAIT later and gets none | `Retrocore.Cpu.Z80`, `MsxMachine` |
| Slots | Port A of the 8255 chooses one of four slots for each 16 KB page. A reset shows slot 0 in all four until the 8255 is written | `MsxBus` |
| Slot 0 | 32 KB of ROM. The board does not decode A15, so the ROM repeats at `$8000` | `MsxRoms` |
| Slot 1 | 64 KB of RAM | `MsxBus` |
| Slot 2 | The cartridge slot | `MsxCartridgeSlot`, `MsxCartridge` |
| Slot 3 | The expansion bus, with a disk interface if the launch has one | `MsxDiskInterface`, or reads `$FF` |
| Video | A TMS9118 or TMS9129 (a TMS9918A or TMS9929A with other memory chips) at ports `$98` and `$99`, with its interrupt on INT | `Tms9918` |
| Sound | An AY-3-8910 at half the CPU's clock, at ports `$A0` to `$A2`; also the 8255's sound bit and the cartridge's sound input | `Ay38910`, `MsxAudio` |
| Keyboard | Ten rows of eight keys, a row chosen by the 8255's port C and read at port B | `MsxKeyboard` |
| Joysticks | Two, through the sound chip's ports | `MsxJoystick` |
| Cassette | 1200 or 2400 baud tones that the ROM makes and times itself; the motor is the 8255's PC4 | `MsxCassette` |
| Printer | A parallel port at `$90` and `$91` | `ParallelPort` |

A tape's 0 is one cycle of 1200 Hz and its 1 two cycles of 2400 Hz (twice that at 2400 baud); a byte has a start bit,
eight bits from the lowest, and two stop bits. A block starts with a long or a short header of 1s.

## Checked against MAME

`MsxOracleTests` runs MAME's `svi728` next to this machine. They take the same instructions at the same T-states for the
first 1.6 seconds, about 740,000 instructions, and draw the same pictures at 7.9 seconds without a cartridge, and then
or a frame later with 17 games, eleven of them with banks. The comparison of instructions stops at 1.6 seconds because
MAME times its picture with a rounded clock, which drifts by about one video clock a second and later moves an interrupt
by an instruction.

## Phases

1. **The machine.** Done: see above.
2. **Launch and debug.** Done: `"machine": "msx"` in VS Code and the Desktop, with cartridges, `.cas` and `.wav` tapes,
   a printer, joysticks from game controllers, typing, and `bare` projects; `docs/Msx.md`.
3. **Cartridges over 64 KB.** Done: Konami's boards, the SCC's sound, ASCII's 8 KB and 16 KB ones, battery RAM and
   R-Type's; `docs/Msx.md` has the table.
4. **Disks.** Done: the SVI-707's interface with National's FS-CF351 ROM, Disk BASIC and MSX-DOS; `docs/Msx.md`. An
   SVI-707 ROM, or its CP/M ROM, would go in the same interface if a dump turns up.
5. **MSX BASIC debugging.** Done: `docs/Msx.md`, with help for every word.
6. **The ROM as source.** Done: `Msx.asm`, with [its log](../conversions/Msx.md).
7. **The MSX2**, the NMS 8250:
   1. The V9938 video chip. Done: `V9938`, from Yamaha's data book. Its light pen and mouse inputs, digitizing and
      superimposing aren't modeled.
   2. The machine. Done: `MsxMachine.CreateNms8250`, with its expanded slot, memory mapper, RP5C01 clock chip and disk
      interface, and MAME's screens in every mode.
   3. VS Code, the Desktop and the guide. Done: `"model": "nms8250"`, with BASIC's debugging, 80-column text, the
      clock's memory in a file, and projects; `docs/Msx.md`.
   4. The second cartridge slot. Done: `cartridge2` and its board and RAM file; `docs/Msx.md`.
8. **The MSX2+**, Panasonic's FS-A1WX:
   1. The V9958 video chip. Done: `V9958`, from the *MSX turbo R Technical Handbook*. Its processor wait isn't modeled.
   2. The YM2413 (OPLL) music chip. Done: `Ym2413`, from Yamaha's application manual. Its test register isn't modeled.
   3. The machine. Done: `MsxMachine.CreateFsA1wx`, with both expanded slots, the built-in programs and their battery RAM,
      the Kanji ROM, the TC8566AF disk controller and a Japanese keyboard. The menu, BASIC 3.0's screens and Kanji are
      MAME's, and unlike MAME's it starts without a disk. Its 5.37 MHz mode and rapid-fire slider aren't modeled.
   4. VS Code, the Desktop and the guide. Done: `"model": "fsa1wx"`, with BASIC's debugging, the program switch, and the
      clock's memory and the built-in programs' RAM in one file; `docs/Msx.md`.
   5. Typing kana, Execute and Cancel. Done: its keys, with which the built-in word processor writes kanji; `docs/Msx.md`.
9. **The MSX turbo R**, Panasonic's FS-A1ST (1990), from its technical guide, which has the whole schematic:
   1. The R800 processor. Done: `Z80Processor` with `Z80Model.R800`, its times and multiplications from the handbook's
      instruction table. The machine adds the waits of memory.
   2. The machine. Done: `MsxMachine.CreateFsA1st`, with both processors, one held while the other runs, the S1990 that
      switches them (`MsxS1990`), the R800's waits (`MsxR800Waits`), 256K of RAM that can stand in for the ROMs, the system
      timer, the PCM sound, the PAUSE key and MSX-DOS2's disk interface. The sound's filters, a microphone, the rapid-fire
      slider and the main RAM through the built-in programs' banks aren't modeled.
   3. VS Code, the Desktop and the guide. Done: `"model": "fsa1st"`, with BASIC's debugging, a debugger that follows
      whichever processor runs, the program switch, and the PAUSE key; `docs/Msx.md`.
   4. `MULUB` and `MULUW` in the assembler, the disassembler and projects. Done: `.cpu R800`; `docs/NativeAssembly.md`.
10. **More models**: other makers' memory layouts. Yamaha's CX5M:
    1. The YM2151 (OPM) synthesizer chip. Done: `Ym2151`, from Yamaha's manual.
    2. The machine. Done: `MsxMachine.CreateCx5m`, with the FM unit (`MsxFmUnit`), the YM2148 for its music keyboard and
       MIDI, and `CALL MUSIC`'s screen as MAME draws it. The YM2164 of some units and the right channel's filter aren't
       modeled.
    3. VS Code, the Desktop and the guide. Done: `"model": "cx5m"`, with BASIC's debugging, projects, and the PC's keys
       and MIDI bytes to play it; `docs/Msx.md`.

## Documents

In the plans repository, `RetroCore/assets/docs/msx`; its `README.txt` says where each came from. The first is the one
the machine follows.

- *Spectravideo SVI-728 Service and Technical Manual*, which also covers the SVI-707 disk drive
- *Philips NMS 8250 Service Manual* and Yamaha's *V9938 MSX-VIDEO Technical Data Book*, for the MSX2
- Panasonic's FS-A1WX schematics, the *MSX turbo R Technical Handbook* (V9958 and Kanji BASIC) and Yamaha's YM2413
  application manual and catalogs, for the MSX2+
- Yamaha's CX5M service manual, the FM units' circuit diagrams and the YM2151 application manual, for the CX5M
- The *MSX Technical Data Book* and *MSX2 Technical Handbook*, for what every MSX has in common

The ROM is in `RetroCore/assets/msx-roms`, and MAME's cartridges, cassettes and MSX-DOS disks in
`RetroCore/assets/msx-media`.
