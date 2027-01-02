# Jupiter Ace

Richard Altwasser and Steven Vickers, who had worked on the ZX Spectrum's hardware and ROM, made the Jupiter Ace in 1982.
It is a Z80 at 3.25 MHz with FORTH in its ROM in place of BASIC, 3 KB of RAM, a screen of characters, a loudspeaker and a
cassette port. [`JupiterAceMachine`](../src/Retrocore.Machines.JupiterAce/JupiterAceMachine.cs) runs it, for 50 Hz
television.

The American Ace 4000 made a 60 Hz picture, says chapter 1 of its own edition of the manual. No circuit diagram of it
was found, so it isn't here.

## The ROM

The machine's ROM, in two chips, comes from [the ROM library](Roms.md): from your own places, or the SDK's build of
[`JupiterAce.asm`](../src/Retrocore.Machines.JupiterAce/Roms/JupiterAce.asm)
([conversion log](conversions/JupiterAce.md)). The debugger shows that source in the ROM either way.

With a launch's `roms` as `auto`, `sdk` or `dumps`, or a `romDirectory`, [the older
rule](Development.md#roms-dumps-or-the-sdks-build) finds it instead: MAME's `jupace` set, `rom-a.z1` and `rom-b.z2`, in
`romDirectory`, else `RETROCORE_JUPITER_ACE_ROMS`, else the cache's `jupiter-ace-roms/extract`, there or in a folder named
`jupace`, or without them the SDK's build.

### The ROM with symbols and no source

The ROM also has a [**symbol file**](../src/Retrocore.Machines.JupiterAce/Roms/Symbols/JupiterAce.Ace.asm), with its names,
documentation and addresses but none of its instructions. Where the source isn't there, the debugger makes a listing from
the file and the installed ROM, and stops, steps and sets breakpoints in it. FORTH source files and the FORTH thread work
as they do with the source. A source of your own, `Sdk\Roms\JupiterAce\JupiterAce.asm` in Retrocore's data folder, is used
in place of either. [The Apple II guide](Apple2.md#roms-with-symbols-and-no-source) has the rules, which are the same here.

`Retrocore.Debug --symbols jupiterace <folder>` makes the file again after a change to the source.

## Launching

`"machine": "jupiterace"` starts it. Start Machine and the Desktop's machine list have it under Other makers.

| Option | What it does |
| --- | --- |
| `ramKilobytes` | `19` (the default), with a 16 KB RAM pack, `3`, what is inside, or `35` or `51` with a larger pack |
| `cassette` | A tape for the recorder: `.tap`, `.tzx` or `.wav` |
| `fastCassette` | Runs as fast as it can while the tape moves; `false` plays it at its own speed |
| `executable` | A snapshot to go on from, `.ace`, with the RAM pack that it needs unless `ramKilobytes` gives more |
| `forth` | A FORTH source file to compile and start ([below](#forth-source-files)) |
| `sound` | `speaker` (the default) or `off` |
| `bootSeconds` | How long the ROM runs before a program loads: 1 second, which starts FORTH, and 0 with no program |

A program or source file goes in RAM at `$6000`, or at `$3E00` with 3 KB, between FORTH's dictionary and its stack, unless
it says otherwise. It may end with a `RET`, which takes it back to FORTH, if it keeps `IX` and `IY`.

A project targets it as `jupiterace`, in the `bare` environment.

## FORTH source files

`"forth": "program.fth"` has the ROM compile a text file, as if its lines were typed one after another, and starts it. In
VS Code, Start Machine offers it as **A FORTH file**, and files that end in `.fth`, `.4th` or `.forth` have their words
colored.

```forth
\ Counts the squares that it shows.
0 VARIABLE SHOWN
: SQUARE ( n -- n*n )
  DUP * ;
: SQUARES ( n -- )
  1+ 1 DO
    I SQUARE . SHOWN @ 1+ SHOWN !
  LOOP ;
10 SQUARES
```

The launch compiles the lines up to the last one that defines something. The lines after it, such as `10 SQUARES`, start
the program, so they are typed once the breakpoints are there. A line before that one can also run words, such as those
that fill a table. Each line has a minute of the machine's time to finish. The lines that start the program have no
limit. Each is typed when FORTH waits for a line and nothing is on it, so a word that asks for input gets yours, and a
line that FORTH doesn't understand holds up those after it until you correct it.

- A line has at most the 702 characters of the ROM's typed line, and the text of a `."` or a comment in `( )` ends on
  its line.
- `FORGET` and the word after it end their line, in a file as on the keyboard: FORTH doesn't read what comes after them.
- A `\` on its own starts a comment, which the ROM never sees. Tabs count as spaces.
- An error in the lines that are compiled ends the launch, with the file's name, the line and what is wrong: FORTH's own
  errors, a word that it doesn't know, or a definition with no `;`. So does any line that can't be typed: one that is too
  long, has a character that the Ace doesn't, or has text or a comment without an end. FORTH's errors in the lines that
  start the program are on the screen, as if you had typed them.

Breakpoints, steps and the call stack go by the file's lines, on the FORTH thread. A breakpoint on a line that only has
`: NAME` stops where the word starts, and one on a line with `DOES>` or `RUNS>` where the words that it is for start.
`REDEFINE` moves the words after the one that it replaces, so a file that uses it has no lines for what came before
it or is on its line, and a word that the running program forgets or overwrites loses its lines too.

## Debugging FORTH

A word that `:` makes is a list of other words, by their addresses, and much of the ROM's FORTH is such lists too. The
debugger shows them on a thread of their own, **FORTH**, beside the Z80's. It is there with every launch on the ROM that
the SDK's source builds, and needs nothing in the program: words from a tape or a snapshot have it as typed ones do.

| | On the FORTH thread |
| --- | --- |
| Call stack | The words in progress, by their names |
| Steps | From word to word. Step into goes into a word that is a list, and step over runs it; the Z80's thread steps through machine code |
| `PC`, `RP` | The place in the list, and the return stack |
| `SP`, `DEPTH`, `TOP` to `FOURTH` | The data stack's end, how many numbers it has, and the last four, `0` where there are fewer |
| **Data stack**, among the variables | The memory of the numbers on it |
| Disassembly | The list as FORTH, such as `DUP`, `-300`, `." HELLO"` or `IF $3CA4`, the address that it goes on at when the number is 0 |

A function breakpoint `forth:SQUARE` stops when the word `SQUARE` starts, and one in the ROM's source stops at a line of its
lists. The word has to exist before the breakpoint finds it, so type or load it first. In expressions, a word's name
is the address where its list starts, or of what a variable or constant holds, so `[COUNT].w` is
`COUNT`'s number. Of words with one name it is the newest, in whichever vocabulary. A typed word's name comes before one in the ROM's source that is spelled the same.

The memory `forth:` is the Z80's, disassembled as lists. A data breakpoint there or on the data stack's bytes stops as
one on the Z80's memory does.

A word's place can be set only between two words. The return stack also has what `>R` and `DO` put there, so while a word
has its own return address off, with `R>`, the call stack marks its caller as suspended.

## Tapes and snapshots

| File | Holds |
| --- | --- |
| `.tap` | A tape's blocks. A Spectrum's `.tap` files have a byte more in each block, so the two don't read each other's |
| `.tzx` | A tape's blocks, with the ROM's own pulses |
| `.wav` | A recording, played as sound |
| `.ace` | The memory and the Z80's registers at one moment |

`LOAD name` loads words that `SAVE name` saved, and `0 0 BLOAD name` bytes that `BSAVE` saved, where they came from. The
name's capitals count. The tape runs while the ROM listens and stops when it doesn't, so there is nothing to press. The
Desktop types the command when it starts a machine with a tape. What to type then is up to the program: `VLIST` shows the
new words, first in the list.

To save, put a new tape in with the recorder's Record, and type `SAVE name`.

The `.ace` format is worked out from the files, as no description of it was found
([`JupiterAceSnapshot`](../src/Retrocore.Machines.JupiterAce/JupiterAceSnapshot.cs) has it). A file has at most 16 KB of
a RAM pack, so with a larger one the ROM starts first and the snapshot goes over what it left.

## The keyboard

Letters, digits and symbols are typed as they are on your keyboard.

| Key | On the Ace |
| --- | --- |
| Esc | BREAK, Shift with Space, which stops a word |
| Backspace, Delete | DELETE |
| Home | DELETE LINE |
| End | CAPS LOCK |
| Tab | INVERSE VIDEO |
| Insert | GRAPHICS, for the shapes on the digits, on and off |
| Arrows | The cursor keys |

FORTH doesn't take keys while it works on a line, so typed and pasted text waits after each ENTER until it does, and while
the tape moves. With the tape still, it goes on after four seconds, for a program that reads the keyboard
itself.

## The picture and the memory

The screen is 32 by 24 characters, white on black. A character's shape is eight bytes of RAM, which a program can change,
and the ROM fills in at the start.

| Address | What is there |
| --- | --- |
| `$0000` to `$1FFF` | The ROM |
| `$2000` to `$27FF` | The screen's 1 KB, twice |
| `$2800` to `$2FFF` | The characters' 1 KB, twice, which can only be written |
| `$3000` to `$3FFF` | 1 KB for FORTH, four times. The ROM uses the last, from `$3C00` |
| `$4000` and up | A RAM pack |

The picture's counters read the first two kilobytes too. At `$2400` and `$2C00` the Z80 waits until a line of text is over,
up to 128 of a line's 208 T-states. At `$2000` and `$2800` it doesn't, and the picture shows wrong dots for a moment.
The debugger's `visibleText` is the codes on the screen as ASCII, but for the pound sign, `$60`, and the copyright sign, `$7F`, whatever shapes a
program has given them.

Eight lines of each picture hold the interrupt low. The ROM's routine then counts the frame and reads the keyboard.

## How it is checked

The memory, the counters, the waits and the port come from B. Wenzel's circuit diagram and from Steven Vickers's manual.
The ROM's use of them comes from its bytes.

MAME's `jupace` is the oracle (`JupiterAceOracleTests`): instruction by instruction from power-on to the first interrupt,
less the T-states in which the Z80 waits here and MAME's doesn't, and to the dot for a screen of characters.

`JupiterAceForthTests` follows the lists from power-on, through typed words, errors and `QUIT`: each word that runs has a
line of the source or a typed word's name, and none is in progress after a line. It also compiles source files, this
guide's among them, checks which line each part of a word is from, and runs them.

`JupiterAceTapeTests` saves words and bytes with the ROM's `SAVE` and `BSAVE` and loads them with `LOAD` and `BLOAD`.
The TOSEC collection was tried once, by hand. All 195 `.ace` files go on from where they were saved. Of its 179 `.tap` files 175 load with their
first command, one of them only with 35 KB; the other four have blocks whose checksums are wrong.
