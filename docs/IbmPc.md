# The IBM PC

The IBM Personal Computer, the 5150 of 1981: a 4.77 MHz 8088 with up to 640 KB of memory, Cassette BASIC in ROM, up to
four diskette drives, and a color/graphics (CGA) or an enhanced graphics adapter (EGA).
[`PcMachine`](../src/Retrocore.Machines.Pc/PcMachine.cs) runs it. It starts Cassette BASIC, and PC DOS 1.0 to 3.3 from
a diskette. The [PC AT](IbmPcAt.md) has a guide of its own.

## The ROMs

The SDK has no source for IBM's ROMs. The launch looks in `romDirectory`, else `RETROCORE_IBMPC_ROMS`, else the cache's
`ibmpc-roms/extract`, there or in the set's folder:

| What | MAME's set | Files |
| --- | --- | --- |
| BIOS of October 27, 1982 | `ibm5150` | `1501476.u33` |
| Cassette BASIC C1.10, which can be left out | `ibm5150` | `5000019.u29`, `5000021.u30`, `5000022.u31`, `5000023.u32` |
| The CGA's characters, for a CGA | `cga` | `5788005.u33` |
| The EGA's BIOS, for an EGA | `ega` | `6277356.u44` |

## Launching

`"machine": "ibmpc"`, with `"model": "5150"` or none, starts it, as Start Machine and the Desktop's machine list do.

| Option | What it does |
| --- | --- |
| `ramKilobytes` | 16, 32, 48, or 64 to 640 (the default) in steps of 32 |
| `displayAdapter` | `cga` (the default) or `ega` |
| `monitor` | The EGA's: `enhanced` (the default), IBM's 5154; `color`, the 5153; or `monochrome`, the 5151 |
| `egaKilobytes` | The EGA's memory: 64, 128 or 256 (the default). With 64, 640×350 has 4 colors |
| `screen` | With a CGA, `color` is an RGB monitor, `composite` a composite one and `tv` a television. Every display can be `white`, `green` or `amber` |
| `floppyDrives` | `none`, or one to four drives, such as `360,360`. `auto`, the default, is two, or as many as the disks |
| `disks` | Images for drives A to D |
| `fastDisk` | Runs as fast as it can while the diskette controller works; `false` runs it at its own speed |
| `sound` | `speaker` (the default) or `off` |
| `bootSeconds` | How long the BIOS runs before a program loads: 5 seconds, 8 with an EGA, or 0 with no program |

The BIOS tests all of the memory first. Cassette BASIC comes up 63 seconds after the power with 640 KB, and 19 seconds
with 64 KB; an EGA's own test takes 7 seconds more. Before a program loads, the launch has the BIOS leave the memory
test out, as it does after Ctrl+Alt+Del.

A program or source file, with `.cpu I8086` in it, goes in RAM at `$10000` unless it says otherwise, and starts there.

## Projects

A project's target can be the PC: `"cpu": "8088"`, `"machine": "ibmpc"` and `"environment": "bare"`. The program has one
64K segment for its code, data and stack, as a `.COM` program has under MS-DOS, so it is assembled at offsets from `$0100`
and its labels are what the instructions use. The memory map puts the segment at `$1000`, on the second 64K, so the PC
needs 128K. With less, the target's `memoryMap` can give a lower `segment`, such as `$0800` for a PC of 96K.

The launch lets the BIOS finish any hardware interrupt it is handling, loads the program, and starts it at its
entry with CS, DS, ES and SS all its segment, SP `$FFFE` and interrupts on. `<machine.inc>` names the BIOS's services
and data, the CGA and the chips a program uses most ([the SDK's headers](../sdk/1/README.md#the-headers)). A program ends by looping, or with `INT
INT_BOOTSTRAP`.

```asm
.include <machine.inc>
Start:  mov si,Text
Next:   lodsb
        or al,al
        jz Done
        mov ah,VIDEO_TELETYPE
        xor bx,bx
        int INT_VIDEO
        jmps Next
Done:   jmps Done
Text:   .byte "HELLO", 0
```

`retrocore new 8088 hello --machines ibmpc,ibmpc:msdos` makes a project for both environments. `<rc.inc>`'s
[portable macros](../sdk/1/README.md#portable-macros) write, and read keys and lines, with the same source in
both, which the template does not use but [`sample/portable-8088`](../sample/portable-8088) does.

With `"environment": "msdos"` the program is a `.COM` file under PC DOS. The build makes a disk with your own PC DOS 2.10
or 3.30 disk's DOS, the program, the target's `files` and an `AUTOEXEC.BAT` that runs it
([the SDK's environments](../sdk/1/README.md#environments)). The launch boots the disk and stops where the DOS starts the
program, after 10 to 20 seconds of the PC's time, which take a few of yours. `<environment.inc>` names the DOS's
functions. The program ends with `RET` or `DOS_EXIT`, and the DOS's prompt comes back.

```asm
.include <environment.inc>
Start:  mov dx,Text
        mov ah,DOS_WRITE_STRING
        int INT_DOS
        ret
Text:   .byte "HELLO", RETURN, LINE_FEED, STRING_END
```

## Disks

The drives are 5¼-inch ones of 40 tracks, for the 160K, 180K, 320K and 360K disks. `.img` and `.ima` files hold the
disk's sectors in order. The drives read IMD, Teledisk, DMK, HFE and flux captures too, and
[DiskImages.md](DiskImages.md) says what each saves as. The Desktop makes new disks, and so does `media new` as `msdos`,
`msdos-160`, `msdos-180` and `msdos-320`. They hold files but don't start the machine: DOS's own `FORMAT /S` makes one
that does.

## The keyboard

The screen's keys are the PC's, held while they are down, by their place on a United States keyboard. The PC has the
cursor keys, Home, End, Page Up, Page Down, Ins and Del only on its keypad, where Num Lock makes them digits.

| Keys | What they do |
| --- | --- |
| Ctrl+Pause or Ctrl+Scroll Lock | Break, which stops a program |
| Ctrl+Num Lock | Pause |
| Shift+Print Screen, or Shift+`*` on the keypad | PrtSc |
| F1 to F10, or VS Code's buttons | F1 to F10 |

Text that is pasted, or typed through the debugger, takes the key and shift that make each character, and waits
while the BIOS's buffer of 15 characters is full.

## Debugging

The debugger steps, steps over and steps out of 8088 code, shows CS, DS, ES, SS and the flags, and follows calls near and
far. An address is the 20-bit one on the bus. The screen's text is read from the text modes; the graphics ones have none.
What it writes in the EGA's memory goes through the adapter's registers, as what the processor writes does.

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

## Documents

In the plans repository, `RetroCore/assets/docs/ibmpc`; its README says where each came from.

- *IBM Personal Computer Technical Reference*, April 1983 (1502234): the boards, the BIOS's listing and schematics
- *IBM Options and Adapters Technical Reference*: the CGA, the diskette adapters and drives, and in volume 2 the EGA
  with its schematics and its BIOS's listing
- *IBM DOS Technical Reference*, February 1985 (6138536): DOS 2.10 to 3.10's functions, for `msdos` projects
- Intel's *8086 Family User's Manual* (9800722-03) and *iAPX 86/88, 186/188 User's Manual* (210912-001), and the data
  sheets in `docs/pc-chips`
- Texas Instruments' [*The TTL Data Book*, volume 2, 1985](https://archive.org/details/bitsavers_tidataBook1985_45945352),
  for the delays of the adapters' gates

The ROMs are in `RetroCore/assets/ibmpc-roms/extract` (`RETROCORE_IBMPC_ROMS`).
