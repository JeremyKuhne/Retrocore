# ZX Spectrum

Sinclair's ZX Spectrum of 1982 is a Z80 at 3.5 MHz, a 16 KB ROM with Sinclair BASIC, RAM and one custom chip, the ULA,
which makes the picture and the sound and reads the keyboard and the tape. Retrocore has two of its models:

| `model` | Machine | Has |
| --- | --- | --- |
| `48k` | ZX Spectrum 48K, and the Spectrum+ of 1984, the same board in a better case | 48 KB of RAM |
| `16k` | ZX Spectrum 16K | 16 KB of RAM, all of it shared with the ULA |

[`SpectrumMachine`](../src/Retrocore.Machines.Spectrum/SpectrumMachine.cs) runs both. [The backlog](backlog/Spectrum.md)
has the hardware, how it was measured, and what comes next: the 128, +2, +2A and +3.

## The ROM

The machine needs its ROM's dump, as the SDK has no source for it: MAME's `spectrum` set, whose file is `spectrum.rom`,
in `romDirectory`, else `RETROCORE_SPECTRUM_ROMS`, else the cache's `spectrum-roms/extract`, there or in its `spectrum`
folder.

## Launching

`"machine": "spectrum"` starts the 48K, and with `"model": "16k"` the 16K. Start Machine and the Desktop's machine list
have both.

| Option | What it does |
| --- | --- |
| `model` | `48k` (the default) or `16k` |
| `cassette` | A `.tzx` or `.tap` [tape](#tapes) or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `executable` | A `.z80` or `.sna` [snapshot](#snapshots), which goes on from the moment it was saved |
| `cartridge` | A `.rom` or `.bin` image of a [cartridge's](#cartridges) ROM |
| `joystickInterface` | `kempston` (the default), `sinclair`, `cursor` or `none`: [what the joysticks are on](#joysticks) |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the ROM runs before a program loads: 3 seconds, which takes BASIC to its start, and 0 with a snapshot or no program |

A program or source file goes in RAM at `$8000`, or `$6000` on the 16K, unless it says otherwise. It can be anywhere
after the screen, from `$5B00`. The ROM stays at `$0000` for it to call. A project targets the machines as `spectrum` and
`spectrum16`, in the `bare` environment. The debugger doesn't read BASIC's lines yet.

## The keyboard

A PC's letters, digits and signs type the Spectrum's, with the shift each needs, and `` ` `` types £ as £ does. `[`, `]`,
`{`, `}`, `\`, `|` and `~` take EXTEND MODE on a Spectrum, and type nothing here. The ROM decides what a key means by its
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

The Desktop types `LOAD ""` when you open a tape. In VS Code type `j""` and Enter once the copyright line shows.

- A Spectrum can't start a recorder, so the tape starts itself when a program listens: when it reads the tape's port 64
  times in a tight loop with interrupts off. It stops 1.2 seconds after the last such read, or at a block of a `.tzx`
  tape that says to.
- A `.tzx` tape can have any loader's timing, as the *TZX Format* 1.20 describes. One with a CSW recording in it (block
  `$18`) is refused. A `.tap` tape has only blocks as the ROM saves them.
- **Record** takes what the ROM's `SAVE` writes, as a `.tzx` or `.tap` file by the name you give. Another way of writing
  to tape is not kept.

Of 27 programs tried from MAME's `spectrum_cass` list, 25 load and reach their menu or first screen. *Castlevania* needs
a 128, and *Shadow of the Unicorn* needs the Mikro-Plus, which isn't modelled.

## Snapshots

A snapshot is the RAM and registers of a machine that another emulator saved: a 48K `.sna` file, or a `.z80` file of
version 1, 2 or 3 of a 16K or 48K machine. A 16K's snapshot runs on either model, and a 48K's needs the 48K. A 128's is
refused.

## Cartridges

The ZX Interface 2 has a slot for a ROM of 16 KB, which takes the place of the Spectrum's own, or of 8 KB, which shows
twice. A cartridge can go in or out while the machine runs, and takes effect at the next reset
([CartridgeSlots.md](CartridgeSlots.md)). All 18 of MAME's `spectrum_cart` list start.

## Joysticks

| `joystickInterface` | Joysticks | How a program reads them |
| --- | --- | --- |
| `kempston` | One | Port `$1F`, or any other whose A5 to A7 are 0 |
| `sinclair` | Two, on the Interface 2 | As the keys 6 to 0, and 1 to 5 |
| `cursor` | One | As the keys 5 to 8 and 0 |

The first game controller is joystick 1, and on `sinclair` a second is joystick 2. The **Joystick** button puts one on the numeric
keypad.

## The picture

The frame is 352 by 296 dots: the ULA's 256 by 192 in 8 colors, bright or not, with a border. The debugger's screen text
is the squares whose shape is one of the ROM's characters, dark or light, and a space for every other.
