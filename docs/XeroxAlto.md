# The Xerox Alto

Retrocore's Alto is [`AltoMachine`](../src/Retrocore.Machines.Alto/AltoMachine.cs): the workstation that Xerox PARC
built from 1973 to try out personal computing, with a bitmapped portrait display, a mouse, removable disk packs and the
Ethernet. It has no microprocessor. A processor of TTL parts runs microcode for sixteen tasks that share it: the lowest,
the emulator, runs the instruction set that programs see, and the others are half of the display, the disk and the
Ethernet each. That microcode is documented SDK source, so the machine needs no ROM dumps; the programs run from images
of disk packs that you supply. This guide covers what it emulates, how to launch and use it, and debugging on it.
[Building BCPL programs](AltoBcpl.md) has a guide of its own, and [the documents and
findings](XeroxAltoHardware.md) that the machine was designed from another.

## The machine

There are two models: the Alto II XM, with its extended memory (`alto2`, the default), and the Alto I (`alto1`).

| Part | Emulated |
| --- | --- |
| Processor | [`AltoEngine`](../src/Retrocore.Cpu.Alto/AltoEngine.cs), a microinstruction in each 170 ns cycle but those that wait for memory and the one in which `RDRAM` or `WRTRAM` stops the clock: sixteen tasks, the ALU, shifter and constant ROM, the R and S registers. |
| Microcode | ROM0, which every Alto has: the emulated instructions, the devices' tasks and the boot. The Alto II's `controlStore` is `2kRom` (the default: ROM1's Mesa emulator, and 1K of RAM), `1kRom` (1K of RAM) or `3kRam` (3K of RAM). The Alto I has 1K of ROM and 1K of RAM. |
| Memory | The Alto II XM's 256K words of 16 bits, in four banks; the Alto I's 64K. `177000B`-`177777B` are the devices. There are no memory errors. |
| Display | 606 by 808 points, 30 frames a second of two fields each, with the 16 by 16 cursor. |
| Keyboard, mouse and keyset | The 61-key Microswitch keyboard, the three-button mouse and the five-finger keyset. |
| Disks | Two Diablo Model 31 drives (2.5 MB a pack), or one Model 44 with a removable pack and a fixed one. |
| Ethernet | The 3 Mb/s board, with its cable on this computer or over the local network. Optional. |
| Trident disks | The controller with up to eight T-80 (76 MB) and T-300 drives. Optional. |
| Dover printer | The Orbit image generator and a Dover laser printer, whose pages go into a PDF file. Optional. |
| Music hardware | A digital-to-analog converter, which the Smalltalk-72 music system plays with. Optional. |

The Alto's documents and tools write numbers in octal, as `177034B`, and so do the debugger's disassembly and this
guide.

## Launching

```json
{
    "type": "retrocore",
    "request": "launch",
    "name": "Xerox Alto",
    "machine": "alto",
    "disks": ["${env:USERPROFILE}/Retrocore/alto/allgames.dsk"]
}
```

| Option | Does |
| --- | --- |
| `model` | `alto2` (the default) or `alto1`. |
| `disks` | Images of the packs in drives 0 and 1. The machine boots the one in drive 0. |
| `diabloModel` | `auto` (the default), which follows the packs' sizes, `31` or `44`. |
| `controlStore` | The Alto II's microcode memory: `2kRom` (the default), `1kRom` or `3kRam`. |
| `ethernet` | `none` (the default), `computer` for a cable with the other Altos on this computer, or `network` for one that reaches the local network's. |
| `hostAddress` | The Ethernet board's address, 1 to 254 in decimal, which must differ from the other Altos' on the cable. Random without it. |
| `tridentDrives`, `hardDisks` | The number of Trident drives, or images of their packs, which fit as many drives. |
| `doverPrinter` | Fits the Orbit and the Dover printer. |
| `musicHardware` | Fits the converter that music plays through. `sound` turns it `off`. |
| `bootKeys` | Keys held at each boot, such as `BS` to boot from a server on the Ethernet. |
| `bcpl` | A BCPL program's files, to build and debug ([its guide](AltoBcpl.md)). |
| `debugFile` | A BCPL program's load map (`.BS`), whose names the debugger then shows. |

Run and Debug, Start Machine and the Desktop start it with a pack or without one. Projects can't target it.

## Using it

**Packs.** Bitsavers has [images of packs](https://bitsavers.trailing-edge.com/bits/Xerox/Alto/disk_images/): the
operating system with Bravo, Laurel, Draw and Sil, Smalltalk-72 and Smalltalk-76, the games, BCPL and the diagnostics. A
`.dsk` image is a Model 31's pack and a `.dsk44` a Model 44's. Drives' Save writes a changed pack back, and New makes a
blank one, which CopyDisk can write; without the Ethernet board it stops in Swat, where Ctrl+P goes on. `retrocore
media` and the Desktop's image explorer read and write the Alto's file system on both ([disk images](DiskImages.md)), and
Xerox's own Scavenger finds nothing wrong with a pack they changed. They do the same with the Trident's packs, `.dsk80`
and `.dsk300`, and make blank ones with a file system, which `TFU` takes as its own.

**The Executive.** An Alto that has booted shows the Executive's prompt. Type a program's name and Return. `?` lists the
pack's files after part of a name.

**Keys.** Typed characters go to the keys that make them, and Ctrl with a letter to CTRL and the letter, but for Ctrl+H,
I, J and M, which are BS, TAB, Line Feed and Return. The mouse's left, middle and right buttons are the Alto's red,
yellow and blue. Home and the arrow keys are the keyset, from left to right. Ctrl+F12 is the boot button at the back of
the keyboard.

**Programs that want something else than the default:**

| Program | Needs |
| --- | --- |
| Othello, on `allgames.dsk` | `controlStore` `1kRom`: it jumps to an address of its RAM microcode that the 2K ROM's board takes to ROM1. |
| BravoX | The Ethernet board, and `controlStore` `2kRom` or `3kRam`. |
| Chat | The Ethernet board, and a server to talk to. On a pack without Chat, such as `allgames.dsk`, the Executive asks a boot server for it. |
| `FTP`, Maze War, BattleShip, Invaders, the Mesa Chess | The Ethernet board. |
| `TRIEX` and `TFU`, for the Trident disks; `OrbitTest` and `Orbit`, for the printer | The Ethernet board, as well as what they are for. |
| Smalltalk-72's music | `model` `alto1`, `musicHardware` and the Ethernet board. |

### Two Altos on the Ethernet

Start two with the same `ethernet` and different `hostAddress`es. A program that asks for the other's name takes its
address: `0#2#` is host 2 on net 0, with the numbers in octal.

- **`FTP`**: start it on both. On host 1, `open 0#2#` connects to host 2, `store life.run` sends it a file, once you
  have typed the name to give it there, and `retrieve` takes one.
- **Maze War** (`mazewar`): answer `n` to help, type a name, and press Return to join any game. The keyset's keys turn
  around, turn left, go forward, turn right and back up.
- **BattleShip** (`battleship`): click the box under **Opponent** with the red button, type the other's address and
  press Return, on both. The ships are placed at random: the red button turns one and the yellow moves it. Click
  **Start** on both. The screen says who may shoot, by clicking a square of the opponent's grid and then **Open Fire**.
- **The Mesa Chess** (`chess`) opens after about a minute, when no server has answered its name lookups. Its
  **Opponent** box takes no typing, here or on ContrAlto 2, so two can't be connected.

With `ethernet` `network` the cable carries ContrAlto 2's datagrams, on UDP port 42424, so that its Altos can share a
network with these, which hasn't been tried. LCM+L's IFS, the file server, does work with them: with `bootKeys` `BS` an
Alto boots from IFS, with `BS '` it starts the server's Executive, and `FTP` lists and retrieves IFS's files. IFS and
ContrAlto drop the datagrams from their own computer's address, so they run on another computer or in a network
namespace.

### Printing on the Dover

Record on the printer, in the devices view, names the PDF file that the pages go into. `Orbit`, on `diags.dsk`, prints a
text file. Spruce 11.2, Xerox's print server, prints Press files: put `Sprint.Run`, `Spruce.Run` and `Spruce.Errors` on
a pack, run `Sprint` and then `Spruce/I`, choose the Trident for the fonts, spool and bands files of ContrAlto's Spruce
server's T-300 pack, wait for each (the fonts file takes a minute or two of the Alto's time), and then `Spruce print
align.press` prints a title page and the page.

### Smalltalk-72's music

With ContrAlto's `music.dsk`, give the Executive a date, such as `12/22 1200`, then `@hh@`. When the Executive is back
type `resume hh.sv2`, and to Smalltalk `hh p` and Line Feed (Ctrl+J).

## The SDK's sources

| Source | Covers |
| --- | --- |
| [`AltoIIRom0.mu`](../src/Retrocore.Cpu.Alto/Roms/AltoIIRom0.mu) | The Alto II's ROM0, microcode version 3: the emulated instructions with BITBLT, the boot, and the display, cursor, memory refresh, disk, Ethernet and parity tasks. |
| [`AltoIIRom1.mu`](../src/Retrocore.Cpu.Alto/Roms/AltoIIRom1.mu) | ROM1, the emulator of Mesa's byte codes, XM Mesa 5.1. |
| [`AltoIRom0.mu`](../src/Retrocore.Cpu.Alto/Roms/AltoIRom0.mu) | The Alto I's ROM0, microcode version 23. |
| [`AltoII.Constants.mu`](../src/Retrocore.Cpu.Alto/Roms/AltoII.Constants.mu), [`AltoII.Definitions.mu`](../src/Retrocore.Cpu.Alto/Roms/AltoII.Definitions.mu) | The constant ROM, and the names of the microinstructions' fields and functions. |

They are in the language of Mu, Xerox's microassembler, which
[`AltoMicroassembler`](../src/Retrocore.Cpu.Alto/AltoMicroassembler.cs) assembles, and each comes out as the dumped
PROMs bit for bit. The PROMs that steer the hardware are built in C# from the boards' schematics (`AltoControlProms`,
`AltoDisplayProms` and the others whose names end so), and match their dumps too, where there are any.

## Debugging

The main thread steps the emulated instructions, which are shown in octal in the notation of the Alto's assembler. The
microcode runs under them: an instruction step runs all the tasks until the emulator is ready for the next. Its **call
stack** has `JSR`'s callers and the interrupts. Those leave nothing on a stack, so the debugger follows them as they
run, and for programs written in BCPL, which most of the Alto's are, it knows a return from the procedure's stack frame.
Nothing is known of the calls made before the debugger was there.

A BCPL program that a launch's `bcpl` builds has source lines, local variables and names ([debugging
it](AltoBcpl.md#debugging)). One on a pack that `retrocore bcpl` made has the names, with its load map as `debugFile`.

A program in **Mesa**, such as Laurel or the Mesa Chess, has its byte codes on a thread of their own, **Mesa**,
on every model and control store. It breaks, pauses and steps there, with the callers from the local frames in memory,
and shows Mesa's registers and evaluation stack. A step over or out waits for the procedure to return, though another
Mesa process may run meanwhile. The main thread's instructions run then only for interrupts and what Mesa calls them
for, so step on the Mesa thread. The program counter can't be set there, and there are no names.

**Memory.** The debugger's addresses are bytes, so word `w` is at `2w`, its high byte first. The `mesa` bank has all of
the memory in the order that byte codes run, a word's right half first ([Memory](Memory.md)).

The microcode itself has no thread or source view in the debugger; its disassembler and debug view are in
`Retrocore.Cpu.Alto`, where the tests use them.

## What it doesn't do

- Names of Mesa's modules and procedures, and building Mesa programs. The pack images looked at have no Mesa compiler,
  and the documents at hand don't describe the files that hold the names.
- Smalltalk's contexts as a call stack.
- A [project](../extension/README.md#projects) that targets the Alto.
- The organ keyboard of the music hardware can't be played, and only the piece `hh` has been heard.
- The Diablo HyType printer, the Versatec, tape, RS-232 and the other communications boards, and an Ethernet interface
  of the computer's own.

## Tests

The tests of the engine, the boards, the microcode's sources and the emulated instructions need no files. The others are
inconclusive without what these variables name:

| Variable | Holds |
| --- | --- |
| `RETROCORE_ALTO_ROMS` | The PROM dumps of Bitsavers' `Alto_II_XM_Firmware.zip`, and the other sets, to compare. |
| `RETROCORE_ALTO_MEDIA` | The packs, for the tests that run Xerox's software. |
| `RETROCORE_ALTO_ORACLE` | What ContrAlto 2 did for the same instructions, boots and sessions, from the runner in the plans repository (`RetroCore/tools/contralto-oracle`). |
| `RETROCORE_ALTO_MICROCODE` | Xerox's own microcode source, to assemble with `AltoMicroassembler`. |

Run the software's tests in Release: a Debug build is slower than the Alto was.
