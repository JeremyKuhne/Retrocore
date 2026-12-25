# ZX Spectrum

Sinclair's ZX Spectrum of 1982 is a Z80 at 3.5 MHz, a 16 KB ROM with Sinclair BASIC, RAM and one custom chip, the ULA,
which makes the picture and the sound and reads the keyboard and the tape. The 128 of 1986 adds RAM in pages, a second
ROM and a sound chip. Retrocore has four of its models:

| `model` | Machine | Has |
| --- | --- | --- |
| `48k` | ZX Spectrum 48K, and the Spectrum+ of 1984, the same board in a better case | 48 KB of RAM |
| `16k` | ZX Spectrum 16K | 16 KB of RAM, all of it shared with the ULA |
| `128k` | ZX Spectrum 128 | 128 KB of RAM in 8 pages, two ROMs and an AY-3-8912 sound chip |
| `plus2` | ZX Spectrum +2, Amstrad's grey one of 1986 | What the 128 has, a cassette recorder and two joystick ports |

[`SpectrumMachine`](../src/Retrocore.Machines.Spectrum/SpectrumMachine.cs) runs them all. [The backlog](backlog/Spectrum.md)
has the hardware, how it was measured, and what comes next: the +2A and +3.

## The ROMs

A machine needs its ROMs' dumps, as the SDK has no source for them. They are in `romDirectory`, else
`RETROCORE_SPECTRUM_ROMS`, else the cache's `spectrum-roms/extract`, there or in the folder of MAME's set.

| Model | MAME's set | Files |
| --- | --- | --- |
| `48k`, `16k` | `spectrum` | `spectrum.rom` |
| `128k` | `spec128` | `zx128_0.rom`, `zx128_1.rom` |
| `plus2` | `specpls2` | `zxp2_0.rom`, `zxp2_1.rom` |

## Launching

`"machine": "spectrum"` starts the 48K, and with another `model` that one. Start Machine and the Desktop's machine list
have all four.

| Option | What it does |
| --- | --- |
| `model` | `48k` (the default), `16k`, `128k` or `plus2` |
| `cassette` | A `.tzx` or `.tap` [tape](#tapes) or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `executable` | A `.z80` or `.sna` [snapshot](#snapshots), which goes on from the moment it was saved |
| `cartridge` | A `.rom` or `.bin` image of a [cartridge's](#cartridges) ROM |
| `joystickInterface` | `kempston`, `sinclair`, `cursor` or `none`, by default `kempston`, and on the +2 `sinclair`: [what the joysticks are on](#joysticks) |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the ROM runs before a program loads: 3 seconds, which takes BASIC or the 128's menu to its start, and 0 with a snapshot or no program |

A program or source file goes in RAM at `$8000`, or `$6000` on the 16K, unless it says otherwise. It can be anywhere
after the screen, from `$5B00`. The ROM stays at `$0000` for it to call. A project targets the machines as `spectrum`,
`spectrum16`, `spectrum128` and `spectrumplus2`, in the `bare` environment. The debugger doesn't read BASIC's lines yet.

On a 128 or +2, a program finds the machine as BASIC's `USR` would leave it: the 48K's ROM at `$0000`, page 0 at `$C000`
and BASIC's stack, not the menu's. The debugger's hardware list says which page and ROM are in place, which page the
screen is in, and whether the machine is locked as a 48K.

## The 128's menu

The 128 and the +2 start at a menu. The arrows move in it and Enter chooses. **Tape Loader** loads a tape, **128 BASIC**
has an editor in which words are typed letter by letter, and **48 BASIC** is the 48K's, which locks the machine as a 48K
until a reset.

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

The Desktop types `LOAD ""` when you open a tape, or chooses the 128's Tape Loader. In VS Code type `j""` and Enter once
the copyright line shows, or press Enter at the 128's menu.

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
version 1, 2 or 3. A 16K's snapshot runs on any model, a 48K's on any but the 16K, and a 128's or +2's on the 128 or the
+2. The Desktop opens each on the 48K or the 128 by what is in it.

## Cartridges

The ZX Interface 2 has a slot for a ROM of 16 KB, which takes the place of the Spectrum's own, or of 8 KB, which shows
twice. A cartridge can go in or out while the machine runs, and takes effect at the next reset
([CartridgeSlots.md](CartridgeSlots.md)). All 18 of MAME's `spectrum_cart` list start.

## Joysticks

| `joystickInterface` | Joysticks | How a program reads them |
| --- | --- | --- |
| `kempston` | One | Port `$1F`, or any other whose A5 to A7 are 0 |
| `sinclair` | Two, on the Interface 2 or in the +2 | As the keys 6 to 0, and 1 to 5 |
| `cursor` | One | As the keys 5 to 8 and 0 |

The first game controller is joystick 1, and on `sinclair` a second is joystick 2. The **Joystick** button puts one on the numeric
keypad.

## The picture

The frame is 352 by 296 dots: the ULA's 256 by 192 in 8 colors, bright or not, with a border. The debugger's screen text
is the squares whose shape is one of the ROM's characters, dark or light, and a space for every other.
