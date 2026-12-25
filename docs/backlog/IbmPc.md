# Backlog: the IBM PC and PC AT

Status: **started, 2026-12-25.** Jeremy asked for the 8088 and 8086 and the original IBM PC and AT with the CGA and EGA
cards. The PC (5150) with either adapter runs in [`Retrocore.Machines.Pc`](../../src/Retrocore.Machines.Pc): it starts
Cassette BASIC and PC DOS 1.0 to 3.3. It can't be launched from VS Code or the Desktop yet.

## Decisions

These go ahead as written unless Jeremy changes them.

1. **The 64/256K system board of 1983**, whose schematics are in the April 1983 technical reference, with the BIOS of
   10/27/82. The older BIOSes run too; they don't look for an adapter's ROM, which the EGA has.
2. **640 KB, two 360 KB drives and an 80-column color display** when nothing else is asked for. More than 256 KB is
   memory cards, which are as fast as the board's own.
3. **The CGA is IBM's own first card**, with its waits and its snow.
4. **The EGA has 256 KB and the enhanced color display** when nothing else is asked for. Its switches follow the monitor.

## The hardware

From the schematics of the 64/256K board and of the adapters.

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | An 8088 in maximum mode at 4.772727 MHz, a third of the 14.31818 MHz crystal | `Retrocore.Cpu.I8086`, `PcMachine` |
| Memory | RAM from 0. Cassette BASIC is at `F6000h` and the BIOS at `FE000h` | `PcBus` |
| 8237 | Channel 0 refreshes memory, 2 is the diskette's; 1 and 3 are free. Page registers at `81h` to `83h` | `Dma8237`, `PcBus` |
| 8253 | At a quarter of the CPU's clock: counter 0 the tick on IRQ 0, 1 the refresh, 2 the speaker and the cassette | `Pit8253`, `PcBus` |
| 8259 | IRQ 0 the timer, 1 the keyboard, 6 the diskette | `Pic8259` |
| 8255 | Port A the keyboard's code or the first switches, B the board's controls, C the second switches and inputs | `Ppi8255`, `PcBus`, `PcSwitches` |
| Keyboard | 83 keys, with its own processor, buffer and repeat | `PcKeyboard`, `PcTyping` |
| Speaker | Counter 2 and port B's bit 1 | `PcSpeaker` |
| Diskettes | A µPD765 at `3F4h` and `3F5h` with its drive register at `3F2h` | `Upd765FloppyDrives`, `PcDisketteAdapter` |
| CGA | A 6845, 16 KB at `B8000h`, ports `3D0h` to `3DFh` | `Crtc6845`, `Cga` |
| EGA | Four planes of 16 to 64 KB, its BIOS at `C0000h`, ports `3C0h` to `3CFh` and `3B0h` or `3D0h`, IRQ 2 | `Ega`, `EgaMemory`, `EgaCrtc` |

### Time

The chips never touch the 8088's HOLD. Logic on the board waits for its status lines to go passive, answers the 8237
itself, and stops the 8088 with READY meanwhile, so a refresh costs only the clocks in which the processor wanted the
bus: up to six in every 72. Every port cycle has one wait state, and so does a DMA transfer of a byte. A
port's chip takes a write as the command ends, in T4, and the 8253 loads a new count only on a whole pulse of its clock.

`PcBoardTimingTests` runs the CPU test of the demo 8088 MPH and finds the same bus state and the same READY as
SingleStepTests' capture in each of its 6,725 clocks. That is a capture of an 8088 whose READY was driven as an IBM
XT's board does, and it takes as long as a trace of an XT.

The CGA gives the processor one turn at its memory in every 16 dots, for four to nine wait states. That number is read
from the gates' delays in the schematics, and no capture has checked it. 8088 MPH's own test of a machine's speed, which
called a first version without all of the above 2% off, passes: "4.77 MHz 8088: TRUE".

### Composite color

The CGA drives an RGB monitor and a composite one at once, and `Cga.Monitor` chooses which is shown. On the composite
output each color is a phase of the color subcarrier, so fine patterns of dots turn into other colors, which many games
draw with. `CgaMonitor.Television` shows all of them, and `CgaMonitor.Composite` only those that go on for three cycles
of the subcarrier, outside the text modes. `CgaComposite` works both out from the adapter's gates and resistors, for the
first version of the adapter.

With 80 columns the BIOS's horizontal sync ends before the adapter's burst would start, so the picture has no color. 8088
MPH's calibration screen is for this: it makes the sync longer or colors the border until the monitor finds a burst.
Its two color gradients come out without a seam.

### The enhanced graphics adapter

IBM's manual describes each register, but the chips behind them are IBM's own and have no data sheet. Where the manual
is wrong or silent, the listing of the adapter's BIOS and the schematics decide:

- Input status register 1's bit 0 is 1 while the picture is *off*, as on the CGA: the BIOS's power-on test counts the
  lines with it.
- The miscellaneous output register's page bit gives the even addresses when it is 1 (U29 and the inverting U53 on sheet
  4), which is what every mode of the BIOS uses.
- A 1 in the color don't care register makes a compare look at that plane. The BIOS
  reads characters back that way in modes 0Dh to 10h.
- Input status register 0's bit 7 is the interrupt line itself (sheets 3 and 9).
- A frame has two lines more than the vertical total register says, where the manual has as many. That makes the 262
  lines and the 370 of IBM's displays.
- The cursor's end line is the first without it, and the attribute controller's two ports are the same.
- Banks of memory that aren't there read high, which is how the BIOS finds 64, 128 or 256 KB. It is also why the manual
  gives 80-column text four pages with 64 KB.

The BIOS's power-on test, which times the frame, counts its lines and looks for each color, passes with all three
displays. How long the adapter holds the processor is an estimate from the manual's five memory cycles, of which the
picture takes two or four: no document gives the sequencer's timing.

The frame keeps one size for each display. A 350-line picture on the enhanced color display is one pixel to a line, with
dark bands above and below; the 200-line modes have two.

## Phases

1. **The PC with the CGA.** Done: see above.
2. **The EGA**, with its BIOS in ROM, 64 to 256 KB of memory and IBM's three displays. Done: see above.
3. **Launch and debug**: a debug target with the 8086's call stacks, VS Code, the Desktop, the `.img` disk formats, and
   `docs/IbmPc.md`.
4. **The PC AT (5170)**: two 8237s and two 8259s, the 8254, the clock with its CMOS memory, the 8042 keyboard
   controller, the 1.2 MB drives and the hard disk, on the 80286 (`Retrocore.Cpu.I80286`, which has its own thread).
5. **Cards and devices**: the monochrome adapter and printer port, the CGA's later version, serial port, joysticks, and
   the cassette recorder.

## Documents

In the plans repository, `RetroCore/assets/docs/ibmpc`; its README says where each came from.

- *IBM Personal Computer Technical Reference*, April 1983 (1502234): the boards, the BIOS's listing and schematics
- *IBM Personal Computer AT Technical Reference*, March 1984 (1502494)
- *IBM Options and Adapters Technical Reference*: the CGA, the diskette adapters and drives, and in volume 2 the EGA
  with its schematics and its BIOS's listing
- Intel's *8086 Family User's Manual* (9800722-03) and *iAPX 86/88, 186/188 User's Manual* (210912-001), and the data
  sheets in `docs/pc-chips`
- Texas Instruments' [*The TTL Data Book*, volume 2, 1985](https://archive.org/details/bitsavers_tidataBook1985_45945352),
  for the delays of the adapters' gates

The ROMs are in `RetroCore/assets/ibmpc-roms/extract` (`RETROCORE_IBMPC_ROMS`).
