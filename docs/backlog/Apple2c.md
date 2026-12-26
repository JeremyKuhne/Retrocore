# Backlog: the Apple IIc and IIc Plus

Status: **started, 2026-12-26.** Jeremy asked for the Apple IIc and IIc Plus. They run, in
[`Retrocore.Machines.Apple2`](../../src/Retrocore.Machines.Apple2/IIc), with each of their ROMs, from the SDK's source or dumps,
and start from launches, VS Code and Desktop ([guide](../Apple2.md#the-apple-iic)). The
[decisions](#decisions) and the [phases](#phases) go ahead as written unless he changes them.

The IIc (1984) is an enhanced IIe with 128K, and with a 5.25-inch drive, two serial ports, a mouse port and 80 columns built in
where the IIe has slots. Later ROMs add the UniDisk 3.5, a memory card and corrections. The IIc Plus (1988) has a
3.5-inch drive in the case and a 4 MHz processor with a cache.

## Decisions

1. **The order is the IIc, its launch and guide, the later ROMs' hardware, then the IIc Plus.**
2. **They are models of the `apple2` machine**, `iic` and `iic-plus`, as most of their hardware and programs are the
   IIe's. The ROM is an option of the IIc.
3. **The American keyboard and character ROM**, 60 Hz.

## The documents

In the plans repository's `RetroCore/assets/docs/apple2c`:

1. *Apple IIc Technical Reference Manual*, second edition (Apple, 1989): the hardware is chapter 11, the addresses
   appendix B, and the IIc Plus appendix H.
2. *The Apple IIc Reference Manual*, volumes 1 and 2 (Apple, 1984), with the first ROM's listing.
3. The schematics, 050-0093-A for the IIc, and the IIc Plus's.
4. *Apple IIc Memory Expansion Card Reference Manual*.
5. *IIc Plus Preliminary Reference* (Apple, November 1988).

The ROMs are in `apple2c-roms`, by MAME's names, and Apple's service diagnostics in `apple2c-disks`. `$FBBF` tells the
versions apart:

| `$FBBF` | ROM | MAME's set |
| --- | --- | --- |
| `$FF` | The first, 16K | `apple2c` |
| `$00` | UniDisk 3.5, 32K, as the rest are | `apple2c0` |
| `$03` | Memory expansion | `apple2c3` |
| `$04` | Revised memory expansion | `apple2c4` |
| `$05` | IIc Plus | `apple2cp` |

## The hardware

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | A 65C02 at the IIe's 1.02 MHz | `Retrocore.Cpu.M6502` |
| MMU, IOU and video | The IIe's memory, switches and picture, without its switches for slots | `Apple2Bus`, `Apple2Video` |
| Mouse port | The mouse's movement and vertical blanking interrupt, through the IOU. A joystick goes in the same connector | `Apple2cMousePort` |
| Disk port | An IWM, for the built-in 5.25-inch drive, one outside and up to three UniDisk 3.5 drives | `Iwm`, `DiskPort`, `SmartPortBus`, `UniDisk35Drive` |
| Serial ports | Two 6551s, at `$C098` and `$C0A8` | `Apple2cSerialPort` |
| Memory expansion card | 256K to 1M behind an address and a data register, at `$C0C0` | `Apple2cMemoryCard` |
| MIG | The IIc Plus's: shares the IWM among its 3.5-inch drive and those outside, and has 2K of RAM for their firmware | `Apple2cMig`, `DiskPort` |
| Accelerator | The IIc Plus's: the 65C02 at 4 MHz from an 8K cache | `Apple2cAccelerator` |
| ROM | 16K, or two banks of 16K that a program changes between at `$C028` | `Apple2Bus`, `Apple2Roms` |

Where Apple's documents disagree, or are silent:

- **`$C07E` reads 1 while the IOU's interrupt switches are off** (`IOUDis` on), and `$C07F` reads 1 while double hi-res
  is off. Tables 6-9 and 9-2 of [1] have the first the other way round. The later ROMs' own test of the switches, and MAME,
  settle it.
- **Reading `$C015`, `$C017` or `$C019` does not clear the interrupt**, though table 9-2 of [1] says so. The first ROM
  reads the mouse's twice for one interrupt.
- **`$C040` and `$C041` read 1 for a masked interrupt**, as documented. MAME has them the other way round.
- **X1 is high for a move to the right, and Y1 low for one down**, as X0 and Y0 rise, in every ROM. The text of chapter 11
  has X1 the other way round.
- **The mouse's button reads at `$C063` alone.** Chapter 9 says that it also sets `$C061`, but of the two optocouplers
  on the line, only `$C063`'s conducts when the button grounds it (schematic, sheet 3).
- **Any access to `$C020`-`$C02F` changes the ROM's bank.** The manual gives `$C028` and reserves the rest; MAME's
  machine answers them all.
- **The first board's 6551s run 3% slow**, from an eighth of the 14.318 MHz clock (schematic, sheet 4).
- **A mouse stops the paddles' timers from ending**, by way of pin 1 of the connector (schematic, sheet 3).
- **The MIG's addresses** are in none of the documents, which name its lines. They are the ones that the IIc Plus's ROM uses. That
  its page of 32 bytes goes on by itself is in [5].
- **The accelerator's registers**, at `$C05A`-`$C05F`, are read from its ROM's routine. In the word that says which parts are
  slow, a 1 is for slow and bit 0 is the speaker, as the ROM's own `$67` has it. Table H-1 of [1] has the speaker in
  bit 7, the ports from bit 0 and 1 for fast, while the word that [5] gives to speed up ports 1 and 2, `$61`, agrees with the ROM.
- **The accelerator's cache** is taken to have a place for each of the low 13 bits of an address, from its two chips of 8K.

## Checks

- Each ROM starts and asks for a disk, and the three that have a test of the machine say *System OK*.
- Apple's System Utilities starts with each ROM. The first ROM's and the diagnostic's screens were compared with MAME 0.289's by eye.
- Apple's service diagnostic for the IIc, 077-8125-A, passes its tests of the main board, with a cable between the serial
  ports, and of the drive's speed, reading, writing and write protection.
- The IIc Plus starts from its own drive, an external 3.5-inch one of either kind and a 5.25-inch one, writes to its 3.5-inch
  ones, and shows Apple's tour of it. Its firmware's calls change its speed.
- The firmware's mouse routines follow the mouse, and BASIC prints and reads through the serial ports.

The diagnostic also showed that a 6551 whose transmitter has nothing to send asks for its interrupt again after each
character's time, which none of the data sheets at hand says.

## Phases

1. **The IIc** (done): the hardware above.
2. **Starting one** (done): the `iic` model in launches, VS Code and Desktop, with the mouse, ImageWriter, joystick and
   80/40 switch, the debugger's hardware rows, and the guide in [Apple2.md](../Apple2.md).
3. **The later ROMs' hardware** (done): the memory card of 256K to 1M in port 4, and the UniDisk 3.5 on the disk port, through the
   firmware's SmartPort calls and packets (`SmartPortBus`).
4. **The IIc Plus** (done): the built-in 3.5-inch drive with its MIG chip, and the accelerator, which slows down for the ports.
5. **The ROMs as SDK source** (done), starting from the 1984 listing's names
   ([what the conversion found](../conversions/Apple2cFirmware.md)). A launch without dumps runs them.
6. **Saving a machine's state**, which refuses a IIc or IIc Plus so far.
