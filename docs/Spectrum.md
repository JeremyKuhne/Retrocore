# ZX Spectrum

Sinclair's ZX Spectrum of 1982 is a Z80 at 3.5 MHz, a 16 KB ROM with Sinclair BASIC, RAM and one custom chip, the ULA,
which makes the picture and the sound and reads the keyboard and the tape. The 128 of 1986 adds RAM in pages, a second
ROM and a sound chip, and Amstrad's +2A and +3 of 1987 two more ROMs, more ways to page the RAM, a printer port and, in
the +3, a disk drive. Retrocore has six of its models:

| `model` | Machine | Has |
| --- | --- | --- |
| `48k` | ZX Spectrum 48K, and the Spectrum+ of 1984, the same board in a better case | 48 KB of RAM |
| `16k` | ZX Spectrum 16K | 16 KB of RAM, all of it shared with the ULA |
| `128k` | ZX Spectrum 128 | 128 KB of RAM in 8 pages, two ROMs and an AY-3-8912 sound chip |
| `plus2` | ZX Spectrum +2, Amstrad's grey one of 1986 | What the 128 has, a cassette recorder and two joystick ports |
| `plus2a` | ZX Spectrum +2A, Amstrad's black one | What the +2 has, four ROMs with +3 BASIC, and a printer port |
| `plus3` | ZX Spectrum +3 | What the +2A has, and [disk drives](#disks) in place of the recorder, which plugs in |

[`SpectrumMachine`](../src/Retrocore.Machines.Spectrum/SpectrumMachine.cs) runs them all. [The backlog](backlog/Spectrum.md)
has the hardware, how it was measured, and what comes next.

## The ROMs

The 48K's and 16K's ROM has the operating system and Sinclair BASIC. The SDK has its source,
[`Spectrum.asm`](../src/Retrocore.Machines.Spectrum/Roms/Spectrum.asm) and what it includes, which assembles to the same
bytes and is what these two run without a dump. The debugger shows it when the machine runs this ROM, so you can step into
a ROM call or break in a BASIC statement's routine; [its log](conversions/Spectrum.md) says where the names come from.

The other models need their ROMs' dumps, as the SDK has no source for them. Dumps are in `romDirectory`, else
`RETROCORE_SPECTRUM_ROMS`, else the cache's `spectrum-roms/extract`, there or in the folder of MAME's set. `"roms": "sdk"`
takes the SDK's build in any case, and `"roms": "dumps"` never.

Amstrad have kindly given their permission for the redistribution of their copyrighted material but retain that
copyright.

| Model | MAME's set | Files |
| --- | --- | --- |
| `48k`, `16k` | `spectrum` | `spectrum.rom` |
| `128k` | `spec128` | `zx128_0.rom`, `zx128_1.rom` |
| `plus2` | `specpls2` | `zxp2_0.rom`, `zxp2_1.rom` |
| `plus2a` | `specpl2a` | `40092.ic7`, `40093.ic8` |
| `plus3` | `specpls3` | `40092.ic7`, `40093.ic8` |

## Launching

`"machine": "spectrum"` starts the 48K, and with another `model` that one. Start Machine and the Desktop's machine list
have all six.

| Option | What it does |
| --- | --- |
| `model` | `48k` (the default), `16k`, `128k`, `plus2`, `plus2a` or `plus3` |
| `disks` | Up to two [disk](#disks) images for the +3's drives A and B |
| `cassette` | A `.tzx` or `.tap` [tape](#tapes) or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `executable` | A `.z80` or `.sna` [snapshot](#snapshots), which goes on from the moment it was saved |
| `cartridge` | A `.rom` or `.bin` image of a [cartridge's](#cartridges) ROM, on any but the +2A and +3 |
| `printer` | A [printer](Printers.md) on the +2A's or +3's port |
| `joystickInterface` | `kempston`, `sinclair`, `cursor` or `none`, by default `kempston`, and on the +2, +2A and +3 `sinclair`: [what the joysticks are on](#joysticks) |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the ROM runs before a program loads: 3 seconds, which takes BASIC or the 128's menu to its start, and 0 with a snapshot or no program |

A program or source file goes in RAM at `$8000`, or `$6000` on the 16K, unless it says otherwise. It can be anywhere
after the screen, from `$5B00`. The ROM stays at `$0000` for it to call. A project targets the machines as `spectrum`,
`spectrum16`, `spectrum128`, `spectrumplus2`, `spectrumplus2a` and `spectrumplus3`, in the `bare` environment. The debugger doesn't read BASIC's lines yet.

From the 128 on, a program finds the machine as BASIC's `USR` would leave it: the 48K's ROM at `$0000`, page 0 at `$C000`
and BASIC's stack, not the menu's. The debugger's hardware list says which page and ROM are in place, which page the
screen is in, whether the machine is locked as a 48K, and on a +2A or +3 the four pages when RAM is in all of the Z80's
space.

## The 128's menu

The 128 and the +2 start at a menu. The arrows move in it and Enter chooses. **Tape Loader** loads a tape, **128 BASIC**
has an editor in which words are typed letter by letter, and **48 BASIC** is the 48K's, which locks the machine as a 48K
until a reset.

The +2A's and +3's menu has **Loader**, which starts the disk in drive A or else loads a tape, **+3 BASIC**, whose editor is
the 128's, **Calculator** and **48 BASIC**. The first key after a report in +3 BASIC only brings the editor back.

## Disks

The +3 has two drives of 3-inch disks, 40 tracks on a side: A, its own, and B, the external one. `disks` puts images in
them, and **Insert** and **Eject** change them while the machine runs. The Desktop opens a +3's disk by choosing the
menu's Loader. A 3-inch disk turned over is another image.

- [`.dsk`](DiskImages.md#cpc-and-spectrum-3-dsk-images), `.ipf`, IMD, DMK and [HFE](DiskImages.md#hfe-images) images and
  [flux captures](DiskImages.md#flux-captures) go in. A changed disk saves as `.dsk`, IMD, DMK or HFE.
- `FORMAT "a:"` in +3 BASIC formats a disk, `SAVE "name"` and `LOAD "name"` use it, and `CAT` lists it. Drive M is a RAM
  disk, which the +2A has too.
- An `.ipf` image keeps a disk's copy protection. Of the 125 in MAME's `specpls3_flop` list, 122 start from the Loader.
  *Rex*, *Skatball* and *Welltris* ask for a tape there, as they do in MAME.

## The keyboard

A PC's letters, digits and signs type the Spectrum's, with the shift each needs, and `` ` `` types £ as £ does. `[`, `]`,
`{`, `}`, `\`, `|` and `~` take EXTEND MODE on a Spectrum, and type nothing here. The 48K's ROM decides what a key means by its
cursor: at **K**, where a line starts, a letter is a whole word, so `j` is `LOAD`, `p` is `PRINT` and `r` is `RUN`, and
at **L** it is the letter. `LOAD ""` is typed `j""`.

| PC | Spectrum |
| --- | --- |
| Esc | BREAK |
| Home | EDIT |
| Tab | EXTEND MODE |
| Insert | GRAPHICS |
| End | CAPS LOCK |
| Backspace | DELETE |
| Arrows | The cursor keys |

The display has buttons for the first five, and in VS Code for TRUE VIDEO and INV VIDEO too.

## Tapes

The Desktop types `LOAD ""` when you open a tape, or chooses the menu's Tape Loader or Loader. In VS Code type `j""` and Enter
once the copyright line shows, or press Enter at the menu. A +3 without a disk tries its drive first, and its report after
the program is then `Drive not ready`.

- A Spectrum can't start a recorder, so the tape starts itself when a program listens: when it reads the tape's port 64
  times in a tight loop with interrupts off. It stops 1.2 seconds after the last such read, or at a block of a `.tzx`
  tape that says to.
- A `.tzx` tape can have any loader's timing, as the *TZX Format* 1.20 describes. One with a CSW recording in it (block
  `$18`) is refused. A `.tap` tape has only blocks as the ROM saves them.
- **Record** takes what the ROM's `SAVE` writes, as a `.tzx` or `.tap` file by the name you give. Another way of writing
  to tape is not kept.

Of 27 programs tried from MAME's `spectrum_cass` list, 25 load on the 48K and reach their menu or first screen.
*Castlevania* loads on the 128, which it needs, and *Shadow of the Unicorn* needs the Mikro-Plus, which isn't modelled.

## Snapshots

A snapshot is the RAM and registers of a machine that another emulator saved: a `.sna` file, or a `.z80` file of
version 1, 2 or 3. A 16K's snapshot runs on any model, a 48K's on any but the 16K, a 128's or +2's on any
from the 128 on, and a +2A's or +3's on those two. The Desktop opens each on the 48K, the 128 or the +3 by what is in it.

## Cartridges

The ZX Interface 2 has a slot for a ROM of 16 KB, which takes the place of the Spectrum's own, or of 8 KB, which shows
twice. A cartridge can go in or out while the machine runs, and takes effect at the next reset
([CartridgeSlots.md](CartridgeSlots.md)). The +2A and +3 don't take one: their expansion port hasn't the line that turns
the ROM off. All 18 of MAME's `spectrum_cart` list start.

## Joysticks

| `joystickInterface` | Joysticks | How a program reads them |
| --- | --- | --- |
| `kempston` | One | Port `$1F`, or any other whose A5 to A7 are 0 |
| `sinclair` | Two, on the Interface 2 or in the +2, +2A and +3 | As the keys 6 to 0, and 1 to 5 |
| `cursor` | One | As the keys 5 to 8 and 0 |

The first game controller is joystick 1, and on `sinclair` a second is joystick 2. The **Joystick** button puts one on the numeric
keypad.

## Printing

The +2A and +3 have a parallel port, for one of [the printers](Printers.md) by the `printer` option. `LPRINT` and `LLIST`
print in +3 BASIC. The 128's and +2's serial port takes none here.

## The picture

The frame is 352 by 296 dots: the ULA's 256 by 192 in 8 colors, bright or not, with a border. The debugger's screen text
is the squares whose shape is one of the ROM's characters, dark or light, and a space for every other.
