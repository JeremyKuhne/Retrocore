# The IBM PC and PC XT

The IBM Personal Computer, the 5150 of 1981: a 4.77 MHz 8088 with up to 640 KB of memory, Cassette BASIC in ROM, a
cassette port, up to four diskette drives, a printer, and a color/graphics (CGA), an enhanced graphics (EGA), a video
graphics array (VGA) or a monochrome display and printer adapter (MDA).
[`PcMachine`](../src/Retrocore.Machines.Pc/PcMachine.cs) runs it. It starts Cassette BASIC, and PC DOS 1.0 to 3.3 from a
diskette. The PC XT, the 5160 of 1983, is nearly the same machine with room for hard disks and without the cassette:
[its section](#the-pc-xt) has what differs. The [PC AT](IbmPcAt.md) has a guide of its own.

## The ROMs

The PC's ROMs, and its display adapter's, come from [the ROM library](Roms.md), unless the launch's `roms` is `auto`, `sdk`
or `dumps` or it has a `romDirectory`. They are the chips below, or others that `roms` chooses, and come from your own files
or from the SDK's build of the BIOS
([`PcBios.asm`](../src/Retrocore.Machines.Pc/Roms/Bios/PcBios.asm)), of Cassette BASIC
([`CassetteBasic.asm`](../src/Retrocore.Machines.Pc/Roms/Basic/CassetteBasic.asm)) and of its display adapter's ROM, the
characters ([`CharacterRom.asm`](../src/Retrocore.Machines.Pc/Roms/Characters/CharacterRom.asm)), the EGA's BIOS
([`EgaBios.asm`](../src/Retrocore.Machines.Pc/Roms/Ega/EgaBios.asm)) or the VGA's
([`VgaBios.asm`](../src/Retrocore.Machines.Pc/Roms/Vga/VgaBios.asm)), which match IBM's byte for byte. The debugger shows
the sources of the PC's and the adapter's BIOS and of BASIC, for the dumps too, and for any of the three versions of the PC's BIOS and of
BASIC.

With `roms` `auto` or `dumps` or a `romDirectory`, the launch looks for these files in `romDirectory`, else
`RETROCORE_IBMPC_ROMS`, else the cache's `ibmpc-roms/extract`, there or in the set's folder. With `sdk`, or with `auto` when
no folder is named and the cache hasn't them, it has the SDK's build:

| What | MAME's set | Files |
| --- | --- | --- |
| BIOS of October 27, 1982 | `ibm5150` | `1501476.u33` |
| Cassette BASIC C1.10, which can be left out | `ibm5150` | `5000019.u29`, `5000021.u30`, `5000022.u31`, `5000023.u32` |
| The characters, for a CGA or an MDA, which have the same part | `cga` | `5788005.u33` |
| The EGA's BIOS, for an EGA | `ega` | `6277356.u44` |
| The VGA's BIOS, for a VGA | `ibm_vga` | `ibm-vga.bin` |

The ROM library has the two older BIOSes too, in the sets `ibm-pc-810424`, with Cassette BASIC C1.00, and
`ibm-pc-811019`. They don't look for an adapter's ROM, which the EGA and the VGA have, so they need a CGA or an MDA, and they
count at most 544 KB of memory: with `ramKilobytes` of 576 or more they find 512 less. A launch
that looks for the files above doesn't look for theirs.

[A changed BIOS or BASIC](Roms.md#building-a-rom) from your own sources goes in the chip that has it.

### ROMs with symbols and no source

Without its source a ROM has its names and documentation from a symbol file in
[`Roms/Symbols`](../src/Retrocore.Machines.Pc/Roms/Symbols), and the debugger stops in a listing that it writes from the
installed ROM. There are files for every version of the PC's, the XT's and [the AT's](IbmPcAt.md) BIOS and of
Cassette BASIC, and for [the PCjr's](Pcjr.md) BIOS, the EGA's, the VGA's, the XT's two fixed disk adapters' and the Tandy's hard disk card's. Versions whose names are the same share a
file. Your own source goes in `Sdk\Roms\Pc` in Retrocore's data folder, at its path in the SDK, such as
`Bios\PcBios.asm`, and comes before the SDK's. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) says how
these files and the listing work.

In a listing, a name with `- ROM_BASE` is the offset of that place in the ROM's segment. `Retrocore.Debug --symbols pc
<folder>` makes the files again after a change to a source.

## Launching

`"machine": "ibmpc"`, with `"model": "5150"` or none, starts it, as Start Machine and the Desktop's machine list do.
`"model": "5160"` is [the PC XT](#the-pc-xt).

| Option | What it does |
| --- | --- |
| `ramKilobytes` | 16, 32, 48, or 64 to 640 (the default) in steps of 32 |
| `displayAdapter` | `cga` (the default), `ega`, `vga` or `mda` |
| `cgaVersion` | The CGA's: `old` (the default) or `new`, which only the screens `composite` and `tv` tell apart ([composite color](#composite-color)) |
| `monitor` | The EGA's: `enhanced` (the default), IBM's 5154; `color`, the 5153; or `monochrome`, the 5151 |
| `egaKilobytes` | The EGA's memory: 64, 128 or 256 (the default). With 64, 640×350 has 4 colors |
| `vgaMonitor` | The VGA's: `color` (the default), such as IBM's 8513, or `monochrome`, such as the 8503, which shows 64 grays |
| `screen` | With a CGA, `color` is an RGB monitor, `composite` a composite one and `tv` a television. Every display can be `white`, `green` or `amber` |
| `printer` | [The printer](Printers.md) on the parallel port, such as `mx80`, or `none` (the default) |
| `floppyDrives` | `none`, or one to four drives, such as `360,360`, or `360,720` with [a 3½-inch one](#disks). `auto`, the default, is two of 360K, or as many as the disks |
| `disks` | Images for drives A to D |
| `fastDisk` | Runs as fast as it can while the diskette controller works; `false` runs it at its own speed |
| `diskSpeed` | [Normal, Fast or Skip](Devices.md#media-speed), in place of `fastDisk`. Skip takes the waits out of the diskette drives' transfers |
| `cassette` | A `.wav` recording in [the recorder](#the-cassette), with PLAY down |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `sound` | `speaker` (the default) or `off` |
| `soundCard` | `none` (the default) or `adlib`, [the Ad Lib card](AdLib.md) |
| `midiCard` | `none` (the default), `mpu401`, [Roland's MIDI interface](Mpu401.md), or `lapci`, [the same with a sound module on the card](Mt32.md) |
| `midiOut` | What the MIDI card plays on: `none` (the default), `mt32` or `cm32l`, [Roland's modules](Mt32.md), or `auto` or a part of a name, [the computer's MIDI device](Mpu401.md#launching) |
| `serialPort` | What is on [COM1](#the-serial-port): `file` (the default), a device that is always ready, or `mouse` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the BIOS runs before a program loads: 5 seconds, 8 with an EGA, 6 with a VGA, or 0 with no program |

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

`"options": { "displayAdapter": "vga" }` gives a target the VGA, and `<machines/ibmpc/vga.inc>` names its modes, its
BIOS's services, its ports and its registers. [`sample/vga`](../sample/vga) draws in 256 colors with them, moves the
colors between two pictures, and then writes in 50 rows, on the PC, on [the AT](IbmPcAt.md#projects) and on [the Tandy
1000 SX](Tandy1000.md#a-vga).

## The PC XT

`"machine": "ibmpc"` with `"model": "5160"` is the PC XT, `ibmpcxt` in the machine lists and as a project's target. Its
8088 runs at the PC's 4.77 MHz, and what this guide says of the PC's adapters, keyboard, serial port and programs is as
true of it. It takes the PC's launch options, but for these:

| Option | On the PC XT |
| --- | --- |
| `ramKilobytes` | 128, 192, or 256 to 640 (the default) in steps of 32 |
| `biosYear` | `1982` (the default), or `1986` for [the XT of that year](#the-pc-xt-of-1986) |
| `floppyDrives` | One to four drives, such as `360,720`. `auto`, the default, is two, or as many as the disks. Its switches have no place for none |
| `hardDisks` | Images for hard disks C and D, which bring the fixed disk adapter |
| `hardDiskCard` | `true` fits the adapter without an image, and `false` leaves it out. The default is whether there are `hardDisks` |
| `cassette`, `fastCassette` | Not here, as an XT has no cassette port |
| `bootSeconds` | 5 seconds, 7 with an EGA, 6.5 with a VGA, and 2 more with the fixed disk adapter; with `biosYear` 1986, 10.5, 12.5, 12 and 3.5 more |

The BIOS counts the memory on the screen as it tests it. With nothing to start from it goes to Cassette BASIC, which has
no cassette to save to.

### The PC XT of 1986

`biosYear` `1986` is the last XT, which IBM sold with a new BIOS, 101 keys and 3½-inch drives:

- **The BIOS** of May 9, 1986. It knows 720K drives and the new keyboard, and has most of the services of the PC AT's.
- **The 101-key keyboard**, with F11 and F12, a second Ctrl, Alt and Enter, and keys of their own for the cursor, which
  stay cursor keys with Num Lock on. A program reads F11 and F12 by `INT 16h`'s functions `10h` and `11h`. VS Code has no
  buttons for those two, and the Desktop has the keys.
- **720K drives**: a disk of 80 tracks gets one, unless `floppyDrives` says otherwise. PC DOS knows such disks from 3.20 on.
- **The fixed disk adapter's BIOS** of October 28, 1985, whose drives are of 10 and 20 MB.

### Its ROMs

The XT's ROMs, and its adapters', come from [the ROM library](Roms.md) as the PC's do. The SDK's builds of the BIOS, which is
[`PcBios.asm`](../src/Retrocore.Machines.Pc/Roms/Bios/PcBios.asm) too with `VERSION` 5, of Cassette BASIC and of the
fixed disk adapter's ROM ([`FixedDiskBios.asm`](../src/Retrocore.Machines.Pc/Roms/FixedDisk/FixedDiskBios.asm)) match
IBM's byte for byte, and the debugger shows their sources. The files have these names, and with `roms` `auto` or `dumps` or
a `romDirectory` they are looked for in [the PC's places](#the-roms), with the display adapter's:

| What | Folder | Files |
| --- | --- | --- |
| BIOS of November 8, 1982, with Cassette BASIC | `ibm5160`, MAME's set | `5000027.u19` and `1501512.u18` |
| The fixed disk adapter's BIOS of August 16, 1982, for a machine with one | `ibm_xebec` | `IBM_XEBEC_5000059_1982.BIN` |
| With `biosYear` 1986, the BIOS of May 9, 1986, with Cassette BASIC | `ibm5160`, MAME's set | `68x4370.u19` and `62x0890.u18` |
| With `biosYear` 1986, the adapter's BIOS of October 28, 1985 | `ibm_xebec` | `IBM_XEBEC_62X0822_1985.BIN` |

Those of 1986 have sources too, [`XtBios.asm`](../src/Retrocore.Machines.Pc/Roms/XtBios/XtBios.asm) and
[`FixedDiskBios1985.asm`](../src/Retrocore.Machines.Pc/Roms/FixedDisk1985/FixedDiskBios1985.asm). The sources also build the
XT's first BIOS, of August 16, 1982 (`PcBios.asm` with `VERSION` 4), whose dump is `5000026.u18`, and the one of January 10,
1986 (`XtBios.asm` with `VERSION` 1). The ROM library has both, in the sets `ibm-xt-820816` and `ibm-xt-860110`.

### Hard disks

The adapter is the XT's own from IBM, which Xebec made, for two drives. An image is of the disk's sectors alone (`.img` or
`.hda`), which Save writes back, or a [CHD](DiskImages.md#chd-images), which it saves as another. The adapter's BIOS
knows four drives, all with 17 sectors a track, and an image is of the one whose size it has, or the largest that it has
the sectors for:

| Cylinders | Heads | Size | New disk |
| --- | --- | --- | --- |
| 306 | 2 | 5.3 MB | 5 MB |
| 306 | 4 | 10.7 MB, the drive that an XT came with | 10 MB |
| 306 | 6 | 16.0 MB | 16 MB |
| 375 | 8 | 26.1 MB | 26 MB |

With `biosYear` 1986 the four are others:

| Cylinders | Heads | Size | New disk |
| --- | --- | --- | --- |
| 306 | 4 | 10.7 MB | 10 MB |
| 612 | 4 | 21.3 MB | |
| 615 | 4 | 21.4 MB, the drive that this XT came with | 20 MB |
| 306 | 8 | 21.3 MB, taken as 612 cylinders and 4 heads | |

A new disk has nothing on it. PC DOS 2.00 or later makes it one that starts the machine: start from the DOS disk, run
`FDISK` and take its first choice, and after the restart `FORMAT C: /S`. Then take the diskette out. A disk that is
inserted while the machine runs is there after the next start. `media partition create` makes a
table for new disks of these with `pc`, and for the drives of the adapter of 1982 with `pc-xt`, and the image explorer and `media ls` read [a partition's](DiskImages.md#a-hard-disks-partitions) files.

An adapter without a first disk is a fault to its BIOS, as an unplugged drive was: the XT shows `1701`, asks for F1, and
then starts from a diskette or in BASIC.

### Its board

What differs from the PC's, from the schematics of the XT's own manual:

- **One block of eight switches**, read on port C in two halves, which port B's bit 3 chooses. Port A is the keyboard's
  alone. `PcSwitches` sets them: no 8087, the memory on the board, the display adapter and the number of drives.
- **Memory** in up to four banks of 64 KB on the board, and the rest on adapters.
- **ROM** in two sockets of 32 KB at `F0000h` and `F8000h`.
- **No cassette**: port B's bit for its motor chooses the switches, and port C's bit 4 is the speaker's line.
- **The fixed disk adapter** has ports `320h` to `323h`, IRQ 5, DMA channel 3 and its ROM at `C8000h`. `XtFixedDiskAdapter` is this
  card and [the Tandy 1000's](Tandy1000.md#hard-disks), which takes the same commands; its ROM says which.

On an XT, and not on a PC, a DMA cycle can start during the 8088's halt cycle. Here it waits that out on both. The expansion
unit, the 5161, is left out.

## Disks

The drives are 5¼-inch ones of 40 tracks, for the 160K, 180K, 320K and 360K disks. `720` in `floppyDrives` is a 3½-inch one
of 80 tracks, for 720K disks. Only [the BIOS of 1986](#the-pc-xt-of-1986) knows what it is: with the others DOS uses it for
40 of its tracks until a driver says more, such as PC DOS 3.20's `DRIVER.SYS`. `.img` and `.ima` files hold the
disk's sectors in order. The drives read IMD, Teledisk, DMK, HFE and flux captures too, and
[DiskImages.md](DiskImages.md) says what each saves as. The Desktop makes new disks, and so does `media new` as `msdos`,
`msdos-160`, `msdos-180`, `msdos-320` and, for a 3½-inch drive, `msdos-720`. They hold files but don't start the machine: DOS's own `FORMAT /S` makes one
that does.

## The cassette

The PC has a port for a cassette recorder, which the XT and the AT haven't. The recorder is the device `cassette`: **Insert** puts a
`.wav` recording in with PLAY down, and **Record** starts a new one. The PC runs the motor, so the tape moves only while
a program has it on.

Cassette BASIC, which a PC without a disk starts, uses it: `SAVE "NAME"`, and `LOAD "NAME"`, or `LOAD "CAS1:"` for the
next program on the tape. DOS's own commands don't, but any program can through the BIOS's `INT 15h`. The tape doesn't
rewind: put it in again to read it from the start. A tape opened in the Desktop goes in the recorder, and once BASIC is
ready the Desktop types `LOAD"CAS1:",R`, which loads the first program and runs it.

There are 44,100 samples a second in what it records. A recording of a real tape plays too, as the levels a comparator
makes of it, which has been tried only with the PC's own recordings.

## The keyboard and joysticks

The screen's keys are the PC's, held while they are down, by their place on a United States keyboard. The PC has the
cursor keys, Home, End, Page Up, Page Down, Ins and Del only on its keypad, where Num Lock makes them digits. [The PC XT of 1986](#the-pc-xt-of-1986) has them beside it too.

| Keys | What they do |
| --- | --- |
| Ctrl+Pause, or with 83 keys Ctrl+Scroll Lock too | Break, which stops a program |
| Ctrl+Num Lock, or with 101 keys only the Pause key | Pause |
| Shift+Print Screen, or with 83 keys Shift+`*` on the keypad | PrtSc |
| F1 to F10, or VS Code's buttons | F1 to F10 |

The BIOS of 1986 takes its keyboard for one of 101 keys only once it has sent a key that the other doesn't have, other
than F11 and F12, as the keyboard answers the reset as IBM's manual says and not as the BIOS expects. Until then the 83 keys' combinations work too.

Text that is pasted, or typed through the debugger, takes the key and shift that make each character, and waits
while the BIOS's buffer of 15 characters is full.

The first two game controllers are the two joysticks, and the numeric keypad can be either. Both are plugged in, and
centered without a controller. With `controllers` `false`, neither is until the Joystick button or the keypad sets it.
The PC knows of them only by how long they take: a program fires the adapter with a write to `201h` and counts until
each axis's bit falls. In BASIC, `STICK(0)` to `STICK(3)` give the positions, and `STRIG` the buttons after `STRIG ON`.

## The serial port

COM1 is an output device, `serial`: what it sends goes to the file that **Record** names, and is held until there is one.
It takes what the host sends, a file or what is typed in its terminal, at the rate and format that the program set, each
character once the last has been read. The far end is always ready, so CTS, DSR and the carrier are on. There is no modem
and no second port yet.

DOS sends there with `COPY FILE.TXT COM1:`, after `MODE COM1:9600,N,8,1`, and Advanced BASIC with `OPEN "COM1:9600,N,8,1"
AS #1`.

With `serialPort` `mouse`, a mouse of two buttons that speaks as Microsoft's does is on COM1 instead. In the
editor, a click on the screen gives it the host's mouse, and Esc lets it go. In the desktop app the pointer over the
picture moves it. DOS knows no mouse of its own: load
a driver, such as Microsoft's `MOUSE.COM`, before a program that uses one. The mouse takes its power from the port's DTR
or RTS, and sends an `M` when a driver turns RTS off and on; then it sends three characters at 1200 baud when it moves or
a button changes. It moves by the picture's dots, but Microsoft's driver doubles quick
movements, so in the desktop app the two can drift apart; pushing against the screen's edge brings them together.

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
| 8259 | IRQ 0 the timer, 1 the keyboard, 4 the serial port, 6 the diskette, 7 the printer | `Pic8259` |
| 8255 | Port A the keyboard's code or the first switches, B the board's controls, C the second switches and inputs | `Ppi8255`, `PcBus`, `PcSwitches` |
| Keyboard | 83 keys, with its own processor, buffer and repeat | `PcKeyboard`, `PcTyping` |
| Speaker | Counter 2 and port B's bit 1 | `PcSpeaker` |
| [Ad Lib card](AdLib.md) | A YM3812 at `388h` and `389h` | `AdLibCard`, `Ym3812` |
| [MIDI card](Mpu401.md) | An MPU-401 at `330h` and `331h` on IRQ 2 | `Mpu401Card`, `Mpu401` |
| [MT-32, LAPC-I](Mt32.md) | Roland's sound modules on the MIDI card, with their own processor and firmware | `MidiModule`, `RolandModule` |
| Cassette | Port B's bit 3 is the motor, off with a 1. Counter 2 writes, 1 ms for a 1 and 0.5 ms for a 0, and port C's bit 4 reads; with the motor off it reads what counter 2 writes, inverted, which the BIOS tests | `PcCassette`, `PcCassetteDrive` |
| Diskettes | A µPD765 at `3F4h` and `3F5h` with its drive register at `3F2h` | `Upd765FloppyDrives`, `PcDisketteAdapter` |
| CGA | A 6845, 16 KB at `B8000h`, ports `3D0h` to `3DFh` | `Crtc6845`, `Cga` |
| EGA | Four planes of 16 to 64 KB, its BIOS at `C0000h`, ports `3C0h` to `3CFh` and `3B0h` or `3D0h`, IRQ 2 | `Ega`, `EgaMemory`, `EgaCrtc` |
| VGA | 256 KB in four planes, its 24 KB BIOS at `C0000h`, the EGA's ports with `3C6h` to `3C9h` for the colors, `46E8h` and `102h` to turn it on, IRQ 2 | `Vga`, `VgaMemory`, `VgaCrtc`, `ImsG171` |
| MDA | A 6845, 4 KB at `B0000h`, ports `3B0h` to `3BFh`, `3BCh` to `3BEh` the printer's | `Mda`, `PcPrinterPort` |
| Asynchronous Communications Adapter | A serial port at `3F8h` on IRQ 4, which DOS calls COM1, and a mouse on it | `Ins8250`, `PcSerialAdapter`, `PcSerialMouse` |
| Game Control Adapter | Two joysticks at `201h`: four one-shots of 24 to 1,124 µs, and four buttons | `PcGameAdapter` |
| Printer Adapter | A printer port at `378h`, in a PC without an MDA | `PcPrinterAdapter`, `PcPrinterPort` |

### Time

The chips never touch the 8088's HOLD. Logic on the board waits for its status lines to go passive, answers the 8237
itself, and stops the 8088 with READY meanwhile, so a refresh costs only the clocks in which the processor wanted the
bus: up to six in every 72. Every port cycle has one wait state, and a DMA transfer of a byte has one too. The
monochrome adapter's 6845 adds its own. A port's chip takes a write as the command ends, in T4, and the 8253 loads a new
count only on a whole pulse of its clock. Three smaller things show in programs that count clocks:

- A command that waits for the board's logic to give the bus back starts a clock after it could, since the 8288 holds it
  back for at least 105 ns. A port cycle beside a refresh so takes 8 to 11 clocks.
- A refresh that is asked for while the 8237 acknowledges the one before is lost.
- The processor sees the timer's interrupt two clocks after the timer counts out, because of the 8253's and the 8259's
  own delays.

They come from a recording: the author of the emulator MartyPC put a logic analyzer on an IBM PC while it ran the end of
the demo Area 5150, and [published it](https://github.com/dbalsom/marty_tools/tree/main/bus_sniffer/captures/area5150)
with [an article](https://martypc.blogspot.com/2025/05/emulator-debugging-area-5150s-lake.html). That part of the demo
counts every clock and rewrites the CGA's 6845 on each scan line. From the last time that it starts the timer to the
recording's end, over 290,000 clocks and 48,285 bus cycles, Retrocore has the same cycles with the same lengths, and the
same syncs and display enable from the 6845.

The CGA and the timer divide the same crystal, so they stay at one of four offsets that power-on leaves to chance.
Retrocore always starts at that of the recorded PC. At one of the other three the demo's lake tears. No recording says
whether it does on a PC that starts so.

`PcBoardTimingTests` checks the numbers from that recording. It also runs the CPU test of the demo 8088 MPH and finds
the same bus state and the same READY as SingleStepTests' capture in each of its 6,725 clocks. That is a capture of an
8088 whose READY was driven as an IBM XT's board does, and it takes as long as a trace of an XT.

The CGA is IBM's own first card, with its snow in text of 80 columns. It gives the processor one turn at its memory in
every 16 dots, for four to nine wait states. That number is read from the gates' delays in the schematics, and the
recording above has the same waits. 8088 MPH's own test of a machine's speed, which called a first version without all
of the above 2% off, passes: "4.77 MHz 8088: TRUE".

### Display cards run on demand

The CGA, EGA, VGA and MDA don't draw on each clock. They count the clocks they owe, and catch up when something looks at
them or changes them. What a program sees is the same, as `PcDisplayCardTests` checks by looking at one of two cards on
every clock. [Running devices on demand](OnDemandDevices.md) has the method. When adding to a card, or adding hardware
beside one:

- **A new way to read or change a card** catches it up first. Get the CRT controller or the memory from the card each
  time: one that is kept while the card is clocked is out of date.
- **An output that others see without asking**, such as an interrupt request, needs a deadline. The card works out when the
  line next changes, catches up then, and works it out again after each write or reset that could move it, as `Ega` and
  `Vga` do in `Schedule`. READY is a count of clocks, worked out as the access starts and again if the dot clock changes.
- **Hardware that watches the picture as it is drawn**, such as a genlock, a capture card, a light gun or something on the
  feature connector, should have a deadline too: it says at which clock it next needs the signal, and the card catches up
  by then. Hardware that needs every dot should take them a stretch at a time, as the card draws them. Nothing like this is
  emulated yet, so this is a direction and not a tested design.

There is no option to run the cards on each clock. It would be a second way of drawing to keep the same as the first.

### Composite color

The CGA drives an RGB monitor and a composite one at once, and `Cga.Monitor` chooses which is shown. On the composite
output each color is a phase of the color subcarrier, so fine patterns of dots turn into other colors, which many games
draw with. `CgaMonitor.Television` shows all of them, and `CgaMonitor.Composite` only those that go on for three cycles
of the subcarrier, outside the text modes. `CgaComposite` works both out from the adapter's gates and resistors.

IBM changed those resistors. On the old version, in the manual of April 1983, the six hues are equally bright, and in
black and white only the intensity tells colors apart. The new one, in the manual of April 1984, adds red, green and blue
to the output too, so that each color has its own brightness and its own gray. A solid color's hue is the same on
both. That of a pattern of white dots is 19 to 25° apart, because red, green and blue get there before the signal, which
goes through two more gates.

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
dark bands above and below, which the desktop app trims to a border; the 200-line modes have two.

### The video graphics array

The VGA is IBM's PS/2 Display Adapter of 1987, an 8-bit card, with `displayAdapter` `vga`. It works in the PC, the AT
and [the Tandy 1000 SX](Tandy1000.md#a-vga). The registers are from the *Personal System/2 Hardware Interface Technical
Reference*, and what the card adds is from its BIOS and from Video Seven's manual of a VGA for the same slot. IBM's
manual of the card itself, S68X-2251, hasn't been found.

- The card is off after a reset, until its BIOS turns it on at port `46E8h`: bit 3 enables the card, and bit 4 is its
  setup mode, in which port `102h` bit 0 enables it too. The port needs more address bits than the ten that the older
  cards see, in which it is `2E8h`. Here it looks at all 16. While the card is off its ROM still answers, as its BIOS
  runs from there then.
- Bits 0 to 2 of `46E8h` choose a part of the ROM on Video Seven's card. IBM's BIOS writes 6 there, and whether they do
  anything on IBM's isn't known, so they do nothing here.
- Its BIOS also writes 0 to port `4AE8h`, which is the 8514/A's, another card. Nothing answers there.
- Its vertical interrupt is IRQ 2, as the EGA's is. IBM's documents say so only of the PS/2.
- IBM allows a second display, on an MDA or a CGA beside the card. That is left out, as it is for the EGA.
- The frame is what the card doesn't blank, a pixel to a dot and a row to a line, so its size follows the mode, also one
  that a program made itself. It changes after two whole frames of the same new size. Text is 738×414 with its border,
  and 640×480 is 656×496. At the Sharp scale the display panel and the desktop app give each dot a whole number of
  pixels, whose shape is as near to a 4:3 screen as fits. Fit is 4:3, and Authentic makes the picture inside the border 4:3.
- The memory view shows what the processor reads at `A0000h`, which is one plane at a time in the modes with planes. It
  doesn't show the digital to analog converter's colors, which have no address.
- IBM's table gives the modes of 40 columns no border, but the BIOS's own register values make one, a character wide.
- The BIOS's power-on test tells a color monitor from a monochrome one by a sense bit, and watches the attribute
  controller's outputs with the screen off. So the screen off bit darkens the converters only.
- The line that matches the line compare register is the last of a split screen's upper part, as Michael Abrash's
  *Graphics Programming Black Book* says; IBM's manual leaves it open.
- The byte panning moves the picture by whole characters in every mode. IBM describes it for the modes whose serializers
  take two or four bytes at a time, and Video Seven has the same use for it, but its table of the shifts names no mode.
- In graphics with blinking on, the pixels follow a table of Video Seven's, as IBM's manual doesn't describe them.

How long the card holds the processor is an estimate: one memory cycle in five while the picture shows, three where the
dots go at half speed, and all of them otherwise. No document gives IBM's own times.

It was compared with MAME's `ibm_vga` by a disk of 31 screens: every mode of the BIOS but 8 with its registers, 28, 43
and 50 rows of text, 320×240 and 360×480, split and panned screens, and every write mode. All results of the memory's
write modes are the same, and so are 23 of the pictures. Seven of the other eight differ where MAME leaves out something
that the manuals describe: panning in text, a panning that stops at the split, the underline, the blinking in graphics,
the color plane enable register in graphics and the highest bit of the attribute mode control register. In the eighth,
and in one of those seven, the lower part of a split screen starts a line later here, as above. The registers read the
same but for the highest bit of the end vertical blanking register and the two highest of the attribute mode control
register, which MAME doesn't keep, and a reserved bit of the sequencer's memory mode register. The VGA's BIOS writes the
same to the card's ports, but for two of its power-on tests that stop early in MAME, the ones of the attribute
controller's outputs and of the monitor's load, and for a message of four characters that the PC's BIOS prints only
there, most likely its keyboard error 301.

These programs run: PC DOS 4.01 with `MODE CON LINES` of 43 and 50 on the AT; MS-DOS 5.00's QBasic with `SCREEN` 12 and
13 on both machines, and its 50 rows and Gorillas on the AT; Prince of Persia 1.3 in 256 colors on both; and
Wolfenstein 3-D 1.1 on the AT, up to its demo.

### The monochrome display and printer adapter

It has one mode, 80 columns by 25 lines on the green 5151, with characters of 9 dots by 14 lines. Its ten sheets of
schematics give all of it:

- A crystal of 16.257 MHz is the dot clock. In the nine dots of a character the adapter reads its memory once for the
  picture, and the rest is the processor's, so there is no snow. The processor waits for its turn, at the 6845's ports
  too: three to five wait states in the memory.
- The mode register's bit 0 gates the crystal. While it is 0, a cycle at the memory or the 6845 never ends, and the PC
  hangs, as the manual warns.
- An attribute is underlined when its lowest three bits are 001, nothing when both of its colors are 0, and reversed when
  they are 0 on 7. Every other one is plain, and bits 3 and 7 are the intensity and the blinking.
- The codes `C0h` to `DFh` repeat their eighth dot in the ninth, so that lines and blocks meet.
- The memory is there eight times in the 32 KB from `B0000h`.

Its printer port and the Printer Adapter's are the same circuit. A strobe is the control latch's bit 0 going to 1, and
IRQ 7 is the printer's acknowledgment while bit 4 is 1.

## Documents

In the plans repository, `RetroCore/assets/docs/ibmpc`; its README says where each came from.

- *IBM Personal Computer Technical Reference*, April 1983 (1502234): the boards, the BIOS's listing and schematics
- *IBM Personal Computer XT Technical Reference*, April 1983 (1502237): the XT's board and its fixed disk adapter, with the
  listings of both BIOSes and the schematics
- *IBM Options and Adapters Technical Reference*: the CGA, the MDA, the diskette adapters and drives, and in volume 2
  the EGA with its schematics and its BIOS's listing
- Logitech's [*LOGIMOUSE C7 Technical Reference Manual*, January
  1986](https://archive.org/details/bitsavers_logitechmoeC7FirmwareRev3.0Jan86_1143953): the serial mouse's format and power
- IBM's *Personal System/2 Hardware Interface Technical Reference*, May 1988, whose section on the video subsystem of
  type 1 describes the VGA, the *Personal System/2 and Personal Computer BIOS Interface Technical Reference*, April
  1987, and Announcement Letter 187-054, of the card
- Video Seven's *V7 VGA Technical Reference Manual*, June 1988, and INMOS's *Graphics Databook*, 1990, for the IMS G171,
  the VGA's converter, both in `docs/pc-chips`
- IBM's *VGA/XGA Technical Reference Manual*, a draft of May 1992, for the same registers in clean text
- Richard F. Ferraro, *Programmer's Guide to the EGA, VGA, and Super VGA Cards*, third edition, 1994, for port `46E8h` on
  cards in general. It is too large for the plans repository
- *IBM DOS Technical Reference*, February 1985 (6138536): DOS 2.10 to 3.10's functions, for `msdos` projects
- Intel's *8086 Family User's Manual* (9800722-03) and *iAPX 86/88, 186/188 User's Manual* (210912-001), and the data
  sheets in `docs/pc-chips`
- Texas Instruments' [*The TTL Data Book*, volume 2, 1985](https://archive.org/details/bitsavers_tidataBook1985_45945352),
  for the delays of the adapters' gates

Dumps of the ROMs are in `RetroCore/assets/ibmpc-roms/extract` (`RETROCORE_IBMPC_ROMS`), for the tests and for a launch with
`roms` as text.
