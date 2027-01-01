# The SDK's headers and memory maps, major version 1

A project's sources include three headers, which each target's build finds in its own folders:

```asm
.include <cpu.inc>          ; the CPU family's names
.include <machine.inc>      ; the machine's hardware and ROM entry points
.include <environment.inc>  ; the environment's calls and conventions
```

They ship beside the debug host and in the `retrocore` tool as `Sdk/1/`. [The Retrocore SDK](../../docs/Sdk.md)
describes a project and its commands; this file is the contract for its headers, maps and environments.

## Where an include is found

A target's angle-bracket includes search, in order:

1. `machines/<machine>/`, the catalog id's own folder, such as `machines/apple2-iie-enhanced/`, when there is one;
2. `machines/<family>/`, such as `machines/apple2/`;
3. `environments/<environment>/`, such as `environments/bare/`;
4. `cpus/<cpu>/`, then `cpus/<family's cpu>/`: `cpus/6502/` for every 65C02 and the 65C816;
5. `Sdk/1/`, so a model's header reaches its family's as `<machines/apple2/machine.inc>`;
6. `Sdk/`, the ROM sources and their entries files, such as `<Roms/Apple2/System/MonitorEntries.asm>`.

A `source` launch and `--assemble` search only `Sdk/`.

## ASCII characters

Include `<ascii.inc>` at file scope to use `Ascii::CR`, `Ascii::LF`, `Ascii::ESC`, and the other standard
ASCII control character names, including `Ascii::SP` and `Ascii::DEL`. The header emits no bytes and can be
included more than once. Its constants are raw 7-bit codes and do not follow `.charmap`. Use character and
string literals for printable text, and keep machine-specific encodings such as PETSCII under their own names.
For example, `cmp #Ascii::CR` is an immediate comparison on the 6502; `cmp Ascii::CR` reads from memory.

## The headers

| Header | Targets | What it gives |
| --- | --- | --- |
| `cpus/6502/cpu.inc` | every 6502, 65C02 and 65C816 target | the stack's page and the three vectors, and the 65C816's own |
| `cpus/6809/cpu.inc` | every 6809 and 6309 target | the seven vectors at the top of memory, and the 6309's trap vector |
| `cpus/tms9900/cpu.inc` | every TMS 9900 target | the vectors for reset, the interrupt levels, `XOP` and LOAD |
| `cpus/8088/cpu.inc` | every 8088 target | where the 8088 starts at reset, its interrupt vectors, and the interrupts it makes itself |
| `cpus/z80/cpu.inc` | every Z80 and R800 target | where the Z80 starts at reset, where RST `$38` and interrupt mode 1 go, and where the NMI goes |
| `environments/bare/environment.inc` | `bare` | nothing yet: a bare program calls its ROM |
| `environments/wozmon/environment.inc` | `wozmon` | nothing yet: the program calls the Woz Monitor, as the Apple-1's `<machine.inc>` names it |
| `environments/basic/environment.inc` | `basic` | `BASIC_START`, where the PRG loads (`$0401` on a PET, `$0801` on the 64, and on a VIC-20 `$1001`, `$0401` with the 3K expansion alone or `$1201` with RAM in block 1), and `SYS_TOKEN`, the token of its BASIC line's `SYS` |
| `environments/dfs/environment.inc` | `dfs` | OSFILE's loads and saves, the layout of its control block, and the Return that ends a file name |
| `environments/sos/environment.inc` | `sos` | `SosCall`, SOS's call numbers and their parameter counts (OPEN, NEWLINE, READ, WRITE, CLOSE, TERMINATE), the interpreter's extend page, and the console's Return, line feed and clear |
| `environments/prodos/environment.inc` | `prodos` | `MliCall` and the MLI's entry at `$BF00`, its call numbers and their parameter counts (QUIT, OPEN, NEWLINE, READ, WRITE, CLOSE), and the size of OPEN's I/O buffer |
| `environments/colorbasic/environment.inc` | `colorbasic` | nothing yet: the program calls Color BASIC, as the Color Computer's `<machine.inc>` names it, and goes back to it with `rts` |
| `environments/trsdos/environment.inc` | `trsdos` | On the Model III, LDOS 5's `DosExit` (`@EXIT`, `$402D`), `DosAbort` and `DisplayLine` (`@DSPLY`), beside the ROM's calls; on the Model 4 and 4P, the `Svc` macro (the SVC's number in A, then `RST $28`) and the SVCs a console program uses (`@KEY`, `@DSP`, `@KEYIN`, `@DSPLY`, `@ABORT`, `@EXIT`, `@HIGH$`); `ETX`, which ends a text without a new line; and `TRSDOS6`, 1 under TRSDOS 6 or LS-DOS 6.3 (the Model 4 and 4P) and 0 under LDOS 5 (the Model III) |
| `environments/cpm/environment.inc` | `cpm` | `BdosEntry` at `$0005` and `WarmBoot` at `$0000`, the default FCB and record buffer, the BDOS functions a console program and a file reader use (0, 1, 2, 6, 9, 10, 15, 16, 20, 26), and the characters that end a string and a line |
| `environments/msdos/environment.inc` | `msdos` | `INT_DOS` and the other interrupts a program uses, the program segment prefix by offset, DOS 2.0's functions for the console, files, vectors and the version, the handles that are open at the start, and the characters that end a string and a line |
| `environments/diskbasic/environment.inc` | `diskbasic` | nothing yet: as under `colorbasic`, the program calls Color BASIC and goes back with `rts` |
| `environments/level2/environment.inc` | `level2` | `BasicReady`, Level II's READY prompt, which a program goes back to |
| `environments/solos/environment.inc` | `solos` | nothing yet: the program calls SOLOS, as the Sol's `<machine.inc>` names it, and returns with `ret` or `ReturnToCommands` |
| `environments/dos33/environment.inc` | `dos33` | DOS 3.3's page-3 vector from `$03D0`, from DosInit.asm, and `DOS_COMMAND`, the Ctrl-D that starts a command a program writes |
| `machines/apple1/machine.inc` | `apple1` | the PIA, and the Woz Monitor's ECHO, PRBYTE, PRHEX and GETLINE, written here |
| `machines/sol/machine.inc` | `sol20`, `sol10` | the ports `$F8`-`$FF`, screen geometry, system RAM, `UserArea` (`$CAB4`), `StackTop` (`$CBFF`), and SOLOS 1.3's entry points (`$C000`-`$C022`) |
| `machines/apple2/machine.inc` | every Apple II | `IIeEquates.asm`, `MonitorEntries.asm`, and nine more Monitor entries |
| `machines/apple2gs/machine.inc` | `apple2gs`, `apple2gs-rom03` | `IIeEquates.asm`, the IIgs's own registers, Super Hi-Res's memory, the Toolbox's dispatcher, and the Monitor's routines a program most often calls |
| `machines/apple3/machine.inc` | `apple3` | `Apple3Equates.asm`, and text page 1 |
| `machines/pet/machine.inc` | every PET | `PetEquates.asm`, and the kernal's character in, character out and get |
| `machines/c64/machine.inc` | `c64` | the screen and colour RAM and the screen's size, the VIC-II's, the SID's and CIA 1's keyboard registers, and the kernal's character in, character out, STOP key test, get, screen size and cursor place, written here |
| `machines/vic20/machine.inc` | `vic20` | the screen and colour RAM, at `$1E00` and `$9600` or, with RAM in block 1 (`RC_RAM_KB` over 8), `$1000` and `$9400`, the screen's page and size, the VIC's first, volume and colour registers and VIA 2's keyboard ports, and the kernal's character in, character out, STOP key test, get, screen size and cursor place, written here |
| `machines/bbc/machine.inc` | `bbca`, `bbcb` | `MosEquates.asm` and `MosEntries.asm` |
| `machines/ti99/machine.inc` | `ti99-4a`, `ti99-4qi` | the scratchpad, with the bytes the keyboard scan uses and the console's workspace, the sound, VDP, speech and GROM ports, the screen's size, and the console ROM's keyboard scan, written here |
| `machines/coco/machine.inc` | every Color Computer | the text screen and its size, and Color BASIC's documented calls: the table of vectors at `$A000` (POLCAT, CHROUT, CSRDON, BLKIN, BLKOUT, JOYIN, WRTLDR) |
| `machines/trs80/machine.inc` | the TRS-80s whose ROM is Level II: the Model I with Level II, the Model III and the Model 4 (not the 4P, whose boot ROM loads it from a disk), but not in `cpm`, whose Model 4 system pages the ROM out | the keyboard's matrix, the video RAM and the screen's size, and Level II's documented calls: the keyboard scan, display, printer, line input, key wait and delay |
| `machines/ibmpc/machine.inc` | `ibmpc`, `ibmpcxt`, `ibmpcat`, `clone286` | `machines/ibmpc/bios.inc`: the BIOS's services, their functions, its data by address from 0, the CGA, and the ports of the interrupts, the timer, the keyboard and the speaker |
| `machines/pcjr/machine.inc` | `pcjr` | the same but the CGA's own mode and color ports, and the modes with 16 colors, the BIOS's added functions, the sound chip and the video gate array |
| `machines/tandy1000/machine.inc` | `tandy1000`, `tandy1000sx` | what the IBM PC's has, and the modes with 16 colors, the sound chip and the video array |
| `machines/ibmpc/adlib.inc` | `ibmpc`, `ibmpcxt`, `ibmpcat`, `clone286`, `tandy1000`, `tandy1000sx`, where a program includes it | the Ad Lib card's ports, registers and bits, for a target whose `soundCard` option is `adlib` |
| `machines/ibmpc/vga.inc` | `ibmpc`, `ibmpcxt`, `ibmpcat`, `clone286`, `tandy1000sx`, where a program includes it | the VGA's video modes, its BIOS's services and data, its ports and its registers, for a target whose `displayAdapter` option is `vga` |

Each `machine.inc` and `environment.inc` is assembled once a build however many sources include it (`<rc.inc>`
may include them too), and each header asserts the define of the targets it is for, so a header included for another
target fails at once with a message that names what it is for; the TRS-80's also stops in `cpm`, with a message that
says so. Each entry a header writes itself inherits the documentation of the ROM source's label (`;; Inherit:`) and
keeps the old names (`;; Also:`); a test checks that each is at its label's address.

## Portable macros

`<rc.inc>` gives a console and an ending that the same source can use on every target it is built for. It includes the
target's `<environment.inc>`, and its `<machine.inc>` where the routines use it, and assembles the routines its macros
call once a build, however many of the project's sources include it, into the program's CODE, RODATA, DATA and BSS
sections. Each target's routines use its ROM's or its system's own console, so a line is edited as the machine edits
one. Characters are ASCII, and `RC_NEWLINE` ends a line. Only letters are converted: on the Commodores, the Apple-1, the
Apple II Plus and the Color Computer, some of ASCII's other characters from `\` up show as the machine's own characters
for those codes.

| Macro | What it does |
| --- | --- |
| `rc_putchar` | writes the character in A |
| `rc_getkey` | waits for a key and gives its character in A, without showing it |
| `rc_getline buffer, size` | reads a line into `buffer`, at most `size` - 1 characters (`size` from 1 to 256) and a 0 after them, gives their count in A, and moves to the next line |
| `rc_cls` | clears the screen and puts the cursor at its top left (on the Apple-1, and under CP/M but on the Kaypro II, at its bottom left) |
| `rc_exit` | ends the program as its environment ends one |

Each keeps every register but A and the flags (`rc_putchar` keeps A too): X and Y on the 6502, BC, DE, HL, IX and IY on
the Z80, and B, X, Y and U on the 6809. On the 8088 the character is in AL and a line's count is AX, and the registers
but AX and the flags are kept. On the TMS 9900, which has no A, the character is in the high byte of R0, where `MOVB`
puts one, and a line's count is the word in R0; the other registers, and the status, are kept. They are built for the
6502 machines, the Apple-1, the Apple II family, the Apple III under SOS, the PET, the 64, the VIC-20 and the BBC Micro,
and for the Z80's: the TRS-80 under Level II, LDOS and TRSDOS 6, and CP/M on the Model 4, the Kaypro II and the
SoftCard, for the 6809's: the Color Computer 1, 2 and 3 under Color BASIC and Disk BASIC, for the TI-99/4A with the 32K
memory expansion, and for the 8088's: the IBM PC, the PC XT, the PC AT, a 286 clone, the PCjr and the Tandy 1000 and 1000 SX, bare and under DOS. Elsewhere
`<rc.inc>` stops the build with an error that says so. [`sample/portable`](../../sample/portable) builds one program for
each 6502 target, [`sample/portable-z80`](../../sample/portable-z80) one for each Z80 target,
[`sample/portable-6809`](../../sample/portable-6809) one for each 6809 target,
[`sample/portable-tms9900`](../../sample/portable-tms9900) one for the TI-99/4A and 99/4QI, and
[`sample/portable-8088`](../../sample/portable-8088) one for each 8088 target, and each plays its transcripts on them.
[`sample/adlib`](../../sample/adlib) plays a tune on the Ad Lib card with `<machines/ibmpc/adlib.inc>`,
[`sample/mt32`](../../sample/mt32) plays one on the MIDI card for a Roland MT-32, and
[`sample/vga`](../../sample/vga) moves rings of color on the VGA with `<machines/ibmpc/vga.inc>`.
Where the environment starts the program at its first byte, as `cpm`, `msdos` and `sos` do, the program puts a jump to
its entry in STARTUP (`portable-z80`'s `src/platform/cpm/start.s`, `portable-8088`'s `src/platform/msdos/start.s`,
`portable`'s `src/platform/sos/start.s`), which comes before the routines in CODE. Each sample's `long.transcript` types
a name longer than its buffer.

| Machine | What differs |
| --- | --- |
| Apple-1 | Capitals alone, both ways. A line is edited as the Woz Monitor edits one: `_` rubs out, Escape starts it again. The display cannot be cleared from a program, so `rc_cls` scrolls the old text off and leaves the cursor at the bottom left. `rc_exit` goes to the Woz Monitor under `wozmon`. |
| Apple II | Through the Monitor's hooks, so DOS 3.3 and ProDOS see the output. The Apple II and II Plus show lowercase as capitals; the IIe, IIc and IIc Plus show it. A line is read with the Monitor's GETLN1, which shows no prompt, but starts the line again with the Monitor's prompt character (`]` under Applesoft, `*` in the Monitor) after Control-X, a backspace at its start, or a 256th character. `rc_exit` goes to DOS's warm start under `dos33`, and ProDOS's QUIT under `prodos`. |
| Apple III | Under SOS, through .CONSOLE, which the routines open the first time one runs. A line is read with READ in new-line mode, edited by the console driver; keys past the room are dropped, unseen, until Return (a room of one character shows a second key before the rest are dropped, as the driver edits no one-byte read). `rc_getkey` turns the console's echo off while it reads. `RC_NEWLINE` writes a Return and a line feed. SOS's TERMINATE blanks the screen, so `rc_exit` waits for good, as in `bare`. |
| PET, 64, VIC-20 | Through the kernal's screen editor; a line is read from where the cursor is, as `INPUT` reads one. In the character set of capitals and graphics, which they start in, lowercase shows as capitals and keys give capitals; the business PET starts in the set with lowercase, and the routines swap each letter's case to PETSCII's and back. |
| BBC Micro | Through OSASCI and OSRDCH. A line is read with OSWORD 0; Escape ends it empty. `rc_getkey` gives Escape as `$1B`. |
| TRS-80 | Through Level II's documented calls, under Level II and LDOS on the Model III, or TRSDOS 6's SVCs on the Model 4 and 4P. A line is read with the ROM's line input or `@KEYIN`: the left arrow rubs out, and BREAK ends it empty. The Model I's ROM shows lowercase as capitals. `rc_exit` goes to Level II's READY, LDOS's exit or `@EXIT`. |
| Color Computer | Through Color BASIC's documented calls, POLCAT and CHROUT. The 32-column screen shows lowercase as inverse capitals, so `rc_putchar` writes capitals. A line is edited as Color BASIC's line input edits one: the left arrow rubs out, SHIFT-left arrow the whole line, and BREAK ends it empty. Color BASIC documents no clear, so `rc_cls` fills the text screen with spaces and sets the cursor address. `rc_exit` returns to the `EXEC` that started the program, so the stack must be as the entry found it. |
| CP/M | Through the BDOS, on every Z80 CP/M machine: `RC_NEWLINE` writes a Return and a line feed, a key is read with function 6 and a line with function 10, which ends as soon as the line fills, so the keys past its room are dropped, unseen, until Return or a line feed. CP/M has no call that clears the screen, so `rc_cls` writes the Kaypro II's clear and on other machines a screen of new lines, which leaves the cursor at the bottom left. `rc_exit` warm boots. |
| TI-99/4A | Its ROM gives a program no text screen, so the first macro that runs sets one up, black on cyan, with the characters the console has in GROM, whose lowercase letters are small capitals; a program with a screen of its own does not use the macros. A key is read by the console's keyboard scan, as TI BASIC reads one. A line is edited with FCTN-S, the left arrow, which rubs out, FCTN-3 (ERASE), which rubs out the whole line, and FCTN-4 (CLEAR), which ends it empty. Interrupts are off while a macro runs, which also moves the VDP's address and the GROMs'. |
| IBM PC, PC XT, PC AT, 286 clone, PCjr, Tandy 1000 | Under `msdos`, through DOS: a line is read with function 10, where Backspace rubs out, Escape starts it again, and keys past its room beep; it has at most 254 characters, DOS's most, though `size` gives 255. Ctrl+C ends the program. In `bare`, through the BIOS, which reads no line, so the routines edit one: Backspace rubs out, Escape rubs out the whole line, and keys past its room are dropped, unseen. `rc_getkey` passes over keys with no character, such as F1. `RC_NEWLINE` writes a Return and a line feed. DOS has no call that clears the screen, so `rc_cls` clears it through the BIOS in both, with an EGA or a VGA all of its rows, such as 43 or 50. DS must be the program's segment, as it starts. |

`rc_exit` waits for good in `bare`, as there is no system to go back to. Under `basic`, `dfs`, `colorbasic` and
`diskbasic`, whose `SYS`, `*RUN` and `EXEC` call the program as a subroutine, it returns from that call, so it must be
used where the stack is as the program's entry found it.

## The defines

Every target's build defines these, as the build, the `project` launch and the language server all do:

| Define | Value | Example |
| --- | --- | --- |
| `RC_SDK` | the SDK's major version | `RC_SDK = 1` |
| `RC_CPU_<cpu>` | 1 for the target's CPU and each CPU whose code it runs | `RC_CPU_6502`, `RC_CPU_65C02` |
| `RC_MACHINE_<family>` | 1 for the machine's family | `RC_MACHINE_APPLE2`, `RC_MACHINE_PET`, `RC_MACHINE_BBC` |
| `RC_MODEL_<machine>` | 1 for the machine, by its catalog id | `RC_MODEL_APPLE2_IIE_ENHANCED`, `RC_MODEL_PET4032` |
| `RC_ENV_<environment>` | 1 for the environment | `RC_ENV_BARE` |
| `RC_RAM_KB` | the RAM: the target's `ramKilobytes`, or the launch's default; on the VIC-20 by its `ramExpansion`; on the TI-99/4A 1, its 256 bytes rounded up, or 32 with `pcodeCard` or a `memoryExpansion` other than false, what the processor reaches at once of a card with more | `RC_RAM_KB = 32` |
| `RC_SCREEN_COLUMNS`, `RC_SCREEN_ROWS` | the text screen the ROM starts in; the Lisa has none, so by convention it is 90 columns of 8 dots by 30 rows of 12 of its 720 by 364 bitmap's lines, the Macintosh's is 64 by 28 of its 512 by 342, and the Atari ST's is the 40 by 25 of TOS's low resolution, its color monitor's | 40 and 24 on the Apple II |
| `RC_TARGET` | the target's name, a textual definition of a quoted string | `.byte RC_TARGET` |

A name's letters are capitals, and a `-` or `.` in it is `_`. A project's `defines` and its sources may not define a
name starting with `RC_`, in any case: the SDK keeps them, and the `rc_` macros to come.

## Memory maps

Each machine and environment has a map of the memory a program may use, with a file for each RAM size:
`environments/<environment>/<name>.map.json`, where the name is the first of `<catalog id>-<RAM>k`, `<catalog id>`,
`<family>-<RAM>k` and `<family>` that exists, and the RAM is the target's `RC_RAM_KB`. A machine with no map builds as
before, at its launch's load address with nothing checked; a machine whose family has maps, but none for its RAM, is
an error.

```jsonc
// environments/bare/apple2-48k.map.json, shortened
{
  "description": "The Apple II, II Plus, IIe, IIc and IIc Plus with 48K, bare: ...",
  "load": "$6000",
  "free": [{ "start": "$0300", "end": "$03CF" }, { "start": "$0800", "end": "$BFFF" }],
  "zeroPage": ["$06-$09", "$FA-$FD"],
  "reserved": [{ "start": "$0100", "end": "$01FF", "why": "the stack", "writable": true }, ...]
}
```

- **`load`** is where the program loads, in free RAM: the launch's own load address at a machine's default RAM, so a
  bare build loads where a `source` launch would. On the 8088 it is an offset in the program's segment.
- **`free`** and **`reserved`** account for every address from `$0100` once. Each reserved area says why, as a phrase
  that follows "overlaps". One a program may write, as it writes the stack, the screen, colour RAM and the I/O chips,
  is marked `"writable": true`; the build still keeps the program's sections out of it. An area that mixes them with the
  system's workspace stays kept, as SOS's low pages and the CP/M BIOS areas that hold a screen do.
- **`zeroPage`** gives the bytes a program may use, at least one; the rest of the zero page is the machine's. Runs
  that touch count as one. A map for a CPU with no zero page, the Z80's, the TMS 9900's, the 8088's and the 6809's (whose direct
  page is wherever DP puts it), leaves it out, and its `free` and `reserved` account for every address from `$0000`, so a section in the first page is checked as any other is.
- **`segment`**, on the 8088 alone and in `bare`, is the segment the program runs in: the other addresses are offsets in
  it, and its 64K holds the code, the data and the stack. All of it must be RAM that the target has, below the 16K that
  the PCjr's and the Tandy 1000's screens start with. Their two modes of 32K need the 16K below that too, which nothing checks.

**The build.** With no `linkerConfiguration`, a target links by one made from its map, which `retrocore build` and a
`project` launch write to `obj/<target>/memory.cfg` before they assemble, so it is there when the assembly or the map's
check fails. It places `STARTUP`, `CODE`, `RODATA`, `DATA` and `BSS` in that order from `load` (`BSS` defines
`__BSS_RUN__` and `__BSS_SIZE__`), and `ZEROPAGE` in the largest run of free zero-page bytes. Code in no section goes in
`CODE`. On the TMS 9900 each starts at an even address, where its words are, with a 0 before it when it needs one.
`STARTUP` is for an environment that starts a program at its first byte, `prodos`, `sos`, `cpm` and `msdos`: a
platform folder can put a `jmp` on to the entry there, ahead of whatever its family's folder puts first in `CODE`.
With a configuration or without, every section is checked against the map. One in zero page the map doesn't give, or
overlapping a reserved area, fails the build:

```text
<project>/retrocore.json: target t: apple1-4k.map.json:
section CODE ($0300-$1396) overlaps addresses with no RAM, as the machine has 4K from $0000 ($1000-$BFFF) on target t.
section RODATA ($1397-$2A9C) overlaps addresses with no RAM, as the machine has 4K from $0000 ($1000-$BFFF) on target t.
section BSS ($2A9D-$2CA1) overlaps addresses with no RAM, as the machine has 4K from $0000 ($1000-$BFFF) on target t.
The program does not fit: from $0300 its sections take 10658 bytes (CODE 4247, RODATA 5894, BSS 517), and the free RAM there ends at $0FFF, 3328 bytes, so it is 7330 bytes over.
```

**A target's `memoryMap`** changes its map: its `free` areas leave the reserved areas they overlap (a game that draws
on hi-res page 1 frees it this way), its `reserved` areas leave free RAM, and its `load`, `segment` and `zeroPage`
replace the map's. A map whose `high` gives an address places a program as high as it fits ending at or below it: the build links
it at `load` to take its size, sections from `STARTUP` to `BSS`, then links it again on the page boundary that far
below. A program too large for that, or that grows linked there, stays at `load`. A target's `memoryMap` gives its own
`high`, turns it off with `high` false, or gives `load` without `high`, a fixed address; a map's `high` that the
target's `reserved` areas leave outside the free RAM the program loads in ends with that RAM instead. A target with its
own linker configuration places its program itself.

**The memory guard.** A `project` launch watches what the program's own code writes (an instruction that starts in the
bytes the build loaded; the ROM's and the system's routines write their own workspace). A write into a reserved area
that is not `writable` is reported in the Debug Console once per area, until a reset from the debugger, naming the
value, the address, the area and the instruction:

```text
The program wrote $C1 to $03F0, in the vectors: ... ($03D0-$03FF), which its memory map keeps, at $6005. Free the area in the target's 'memoryMap' if the program means to use it.
```

The zero page is not watched, as a program sets the system's parameters there (the Apple II Monitor's prompt character
and text window, say), which the maps leave the system's. Writes from 16 bytes below the stack pointer to 8 above it
count as the stack's, wherever the stack is (on the 6502, and on the 65C816 in emulation mode, only in page 1). On the
Apple IIgs it watches the writes into bank `$00` that the program's code in that bank makes. The TMS 9900 has no stack,
so all of a TI-99/4A program's writes count, its workspace registers' too, which are in memory. The guard does
not watch an 8088's program, nor a `cpm` program on the Apple II, which runs on the SoftCard's Z80. The launch option `memoryGuard` is `warn` (the
default), `stop`, which also stops once the instruction ends, or `off`. A target's `memoryMap` that frees an area lets
the program write it; a `reserved` area it adds may say `"writable": true`.

The bare maps, from the ROM sources and the emulator (a test checks names from each `<machine.inc>` against them), the
Apple IIgs's from Apple's *Firmware Reference* and the emulator, the TI-99/4A's from TI's *Editor/Assembler* manual,
and the 8088 machines' from IBM's *Technical Reference* and the emulator:

| Map | Loads at | Free RAM | Zero page |
| --- | --- | --- | --- |
| `apple2-48k`, `-32k`, `-16k` | `$6000`; `$0800` at 16K | `$0300-$03CF`, `$0800` to the top of RAM | `$06-$09`, `$FA-$FD` |
| `apple1-4k` to `-32k` | `$0300` | `$0280` to the top of RAM | all but the Woz Monitor's `$24-$2B` |
| `sol20`, `sol10` | `$0100`; `$CAB4` | `$0100-$BFFF` on Sol-20; `$CAB4-$CBDF` on Sol-10 | none |
| `apple2gs` | `$2000` | bank `$00`'s `$0300-$03CF`, `$0800-$BFFF` | `$06-$09`, `$FA-$FD` |
| `apple3` | `$2000` | `$0200-$03FF`, `$0C00-$BFFF` | `$00-$BF` |
| `ti99` | `$8300` | `$8300-$836F`, `$8380-$83BF` of the scratchpad | none |
| `ti99-32k` | `$A000` | the same, and `$2000-$3FFF` and `$A000-$FFFB` | none |
| `pet-4k` to `-32k` | `$0800` | `$0400` to the top of RAM | `$00-$8C`, BASIC's, while it isn't running |
| `bbc-32k` (model B), `bbc-16k` (model A) | `$2000` | from PAGE (`$1900` with the DFS, `$0E00`) to MODE 7's screen | `$70-$8F` |
| `ibmpc` | `$0100` in segment `$1000` | `$0100-$FDFF` of the segment | none |
| `pcjr` | `$0100` in segment `$0800` | the same, with 128K; 64K has no room for a segment | none |
| `tandy1000`, `tandy1000-128k` | `$0100` in segment `$1000`; `$0800` at 128K | the same | none |

With the memory expansion, a TI-99/4A launch loads a program's bytes only at `$A000` and up: its other free RAM, at
`$2000` and in the scratchpad, is for uninitialized data (`BSS`) and for code or data the program copies there, and a
section with bytes there builds but does not launch.

The `wozmon` maps, `apple1-4k` to `-32k`, are the bare Apple-1's but for their descriptions (a test checks it): a
program typed in as hex, or read from the cassette interface's tape, loads where a bare one does, and runs with the
Woz Monitor as a bare one does.

The `dos33` maps, `apple2-48k` and the Apple II's `apple2-ii-48k`, are the bare one's with DOS 3.3 reserved from
`$9600` (its three file buffers, then DOS itself from `$9D00`), as the SDK builds DOS for a 48K machine: a target with
less RAM has no map. They also reserve HELLO, which BASIC is still running as the program loads: AppleSoft's at
`$0801` with its variables to `$08FF`, and on the II, Integer BASIC's variables there and its program below HIMEM,
`$9500-$95FF`. They load at `$6000` and have the bare map's zero page, which neither the Monitor nor DOS 3.3 uses.

The `dfs` maps, `bbc-32k` (the model B) and `bbc-16k` (a model A, with the disk interface its launch fits), load at
PAGE, `$1900`, where `*RUN` puts the program. The model B's is its bare map with that load address; the model A's
also reserves the DFS's workspace below PAGE, `$0E00-$18FF`, which a bare model A, with no DFS, has free.

The `basic` maps, `pet-4k` to `-32k`, are the bare ones with the PRG's BASIC line reserved, `$0400-$040F` (the zero
before BASIC's program, then `10 SYS` and the entry), and load at `$0410`, where the program follows the line. The
64's, `c64`, loads at `$0810`, after its line at `$0801`, and frees BASIC's RAM to `$9FFF` and the 4K at `$C000`,
with BASIC's and the kernal's ROMs and the I/O switched in as BASIC leaves them; its zero page is BASIC's,
`$02-$8F`, and `$FB-$FE`, which nothing in the ROMs uses, but not the 6510's port at `$00-$01`. The VIC-20's, one
for each `ramExpansion` by its RAM, `vic20-5k` (none), `-8k` (3K), `-13k` (8K), `-21k` (16K), `-29k` (24K) and `-32k`
(3K and 24K), load 15 bytes after BASIC's start: at `$1010` with no expansion, `$0410` with the 3K alone, and `$1210`
with RAM in block 1, which moves the screen to `$1000`. They free BASIC's RAM to the screen at `$1E00`, or with RAM in
block 1 to its top, `$3FFF`, `$5FFF` or `$7FFF`; with the 3K and 24K, BASIC does not use the 3K at `$0400-$0FFF`,
which the `-32k` map frees too. The zero page is BASIC's, `$00-$8F`, and `$FB-$FE`.

The `sos` map, `apple3`, has free RAM from `$2000`, the lowest an interpreter loads, to the kernel at `$B800`, and
places a program at the top of the interpreter's bank, ending at or below `$9FFF` (`high`), which leaves the memory
below it to SOS's drivers. Nothing the program declares then crosses `$A000`, which a buffer SOS reads or writes must
not: SOS takes `$2000-$9FFF` as the bank, and the system RAM above does not follow it. That RAM, `$A000-$B7FF`, is
the program's by address, `SYSTEM_RAM` in `environment.inc`. A program over 32K stays at `$2000` and runs on into that RAM.
The map gives all of the interpreter's own zero page (at `$1A00`) and reserves SOS's low pages and kernel.

The `level2` maps are `trs80-model1-level2-16k` to `-48k` and `trs80-model3-16k` to `-48k`, for the RAM from `$4000`.
Each has no zero page and reserves the ROM, the keyboard's matrix at `$3800`, the video RAM at `$3C00`, and the ROM's
own RAM from `$4000`: its vectors, device control blocks, BASIC's work area and input buffer, and the stack that
`SYSTEM` sets at `$4288` before it starts a program. A Model I program loads at `$4300`; the Model III keeps its
RS-232 and cassette state at `$41E5-$4224`, which moves BASIC's input buffer and program text up a page, so a program
loads at `$4400` there.

The `colorbasic` maps are `coco-16k` and `-64k` for the Color Computer 1 and 2, `coco-32k` for the 1, and `coco3-128k`
and `-512k`,
for the RAM below the ROMs that Color BASIC shows, at most 32K. Each has no zero page and reserves Color BASIC's
direct page and workspace, `$0000-$03FF`, the text screen at `$0400`, Extended BASIC's four graphics pages
`$0600-$1DFF`, the page `$1E00-$1EFF`, where BASIC's empty program starts at `$1E01` and its variables at `$1E03`,
growing up over the program once it goes back to BASIC, and the top 512 bytes of RAM, BASIC's string space and
the stack EXEC starts a program on. A program loads at `$1F00`. A `colorbasic` target runs under Extended Color
BASIC, whose memory this is, so a CoCo 1 or 2 target cannot give `extendedBasic` none.

The `diskbasic` maps are the `colorbasic` ones' names and sizes, for Disk Extended Color BASIC. Disk BASIC keeps its
workspace at `$0600-$0DFF` and moves the graphics pages up to `$0E00-$25FF`, so BASIC's empty program is at `$2601`,
its variables from `$2603`, and a program loads at `$2700`; the top 512 bytes are reserved as under `colorbasic`, and
the cartridge port's ROM from `$C000` is Disk BASIC's.

The `cpm` map, `kaypro2`, is the Kaypro II's under its CP/M 2.2: no zero page, page zero reserved for CP/M's jumps and
its default FCB and record buffer (which a program writes, so `writable`), free RAM from `$0100` to `$E3FF`, below the
CCP, and the CCP from `$E400`, the BDOS from `$EC00` and the BIOS from `$FA00` reserved, as the warm boot's and the
BDOS's jumps at `$0000` and `$0005` give them on that disk. A program loads at `$0100`. The `trs80-model4` map is the
Model 4's under Montezuma Micro's CP/M 2.2: free RAM from `$0100` to `$D3FF`, the CCP from `$D400`, the BDOS from
`$DC00` and the BIOS from `$EA00`. The `altair-64k` map is the Altair's with 64K under CP/M 2.2b (56K): free RAM from
`$0100` to `$B0FF`, the CCP from `$B100`, the BDOS from `$B900`, and the BIOS from `$C700` up to DBL's PROM at `$FF00`.
The `imsai-64k` map is the IMSAI's with 64K under CP/M 2.2 (54K): free RAM from `$0100` to `$BBFF`, the CCP from
`$BC00`, the BDOS from `$C400`, and the BIOS from `$D200`.
The `apple2` map is the SoftCard's under Microsoft's CP/M 2.20B (44K), in the Z80's addresses: free RAM from `$0100` to
`$93FF`, the CCP from `$9400`, the BDOS from `$9C00`, and the BIOS from `$AA00`, with the card's map of the Apple's
language card, I/O page and low memory above it, the same on the II Plus and both IIe models. Each was read from the
BDOS's jump at `$0005` and the warm boot's at `$0000` once the machine had booted its disk.

The `msdos` maps, `ibmpc`, `pcjr` and `tandy1000`, are of the program's own segment, whatever the RAM, as the DOS picks it: free
from `$0100` to `$FDFF`, with the program segment prefix below and the stack above, as the `bare` maps of the same
machines have them, so a program can build for both. They give no `segment`, and a target's `memoryMap` cannot. With
less than 64K free, the DOS starts the stack where the memory ends.

The `trsdos` maps are `trs80-model3-48k`, the Model III's under LDOS 5.1.3, `trs80-model4`, the Model 4's under TRSDOS 6
and LS-DOS 6.3, and `trs80-model4p`, the 4P's, which is the Model 4's, as it runs TRSDOS 6.2 and LS-DOS 6.3 as the Model
4 does, and a program starts at `$3000` on it as on the Model 4 (`TrsdosLaunchBootsItsDisk`). None has a zero page. On
the Model III a program loads at `$5200`, above LDOS's resident system, with free RAM to `$FFFF`; the ROM, the
keyboard's matrix and the video RAM below `$4000`, and the DOS from `$4000` to `$51FF`, are reserved. On the Model 4 it
loads at `$3000`, the start of TRSDOS 6's user memory, with free RAM to `$FFFF`, as the DOS gives a program all 64K as
RAM and its `@HIGH$` is `$FFFF` with nothing loaded high, and the DOS below `$3000` reserved; and so on the 4P.

The `prodos` map, `apple2-48k`, is for the II Plus with its language card (its launch's default), both IIe models, the
IIc and the IIc Plus. It loads at `$2000`, where ProDOS loads a system file, with free RAM in `$0300-$03CF` and from `$0800` to
ProDOS's global page at `$BF00`, and the bare map's zero page, which neither the Monitor nor ProDOS uses. ProDOS itself is in the
language card's RAM, `$D000-$FFFF`, so the map reserves it with the ROMs it lies over. The BIN form's map,
`apple2-48k-basic`, which a target whose image boots `basic` gets, is BASIC.SYSTEM's: it loads at `$2000` too, above
`STARTUP` at `$0801`, which goes on running once the program returns, with free RAM in `$0300-$03CF` and from `$0900` to
HIMEM, `$9600`, where BASIC.SYSTEM's file buffer starts, below BASIC.SYSTEM itself at `$9A00-$B9FF` and its global page
at `$BE00`, with `$BA00-$BDFF` between them kept back, as ProDOS 2.4.3's BASIC.SYSTEM sets them on the running machine
(HIMEM, and ProDOS's system bitmap at `$BF58`). Its zero page is the system form's, not yet checked against AppleSoft's.
A map for another way an image boots is named for it after the machine's map's name, `-<boot>`, and a target whose
`image.boot` names it gets it before the machine's own.

A bare Apple III program runs before SOS, in the power-on state: its zero page is physically the system bank's
`$FF00` page, whose `$FFCA-$FFCF` are the NMI and IRQ vectors, so the map leaves `$C0-$FF` to the machine. The
Apple-1's Woz Monitor points IRQ and BRK at `$0000` and NMI at `$0F00`, so a program that takes an interrupt puts its
handler there. The model B's free RAM starts at PAGE with its DFS fitted, `$1900`, as the emulator boots it (OSHWM at
`$0244` reads `$19` once the MOS has started).

## Environments

A target's environment decides how its program is loaded and started, and the file and image it is built as. The
build assembles every environment's program the same way, at its map's `load`, into one block, and writes
`artifacts/<target>/<name>.bin` with its debug information and map; the environment writes its own file and its
image beside them. `retrocore build` prints a line for each, and `obj/<target>/build.json` gives them as `file` and
`image`. An image that needs boot media the SDK does not build (ProDOS, CP/M, a TRS-80 DOS, PC DOS or MS-DOS), which is not found, fails
the build, naming what is missing and where it was looked for; `--allow-missing-media` builds the program alone.

| Environment | Its file | Its image | A launch |
| --- | --- | --- | --- |
| `bare` | the binary | none | loads the binary into RAM and starts at its entry |
| `wozmon` | `<name>.hex`, the Woz Monitor's hex: lines that store the bytes from `load`, then `<entry>R` | `<name>.wav`, an ACI tape of the bytes, which `C100R` and then `start.endR` read | loads the binary as if its hex had been typed, and starts at its entry as `R` would |
| `solos` | the binary | `<name>.wav`, a 1200-baud CUTS tape holding one executable SOLOS block (type 0) under the project's name in uppercase letters and digits cut to 5 | mounts the tape in Recorder 1 (`cassette1`), waits for SOLOS's `>` prompt, types `XEQ`, and stops at its entry |
| `dos33` | the binary, as the B file it is on the disk | `<name>.dsk`, a DOS 3.3 disk (DOS order) with DOS, `HELLO`, the program as a B file named for the project in capitals, the project's and target's `basic` sources as Applesoft (A) files, Integer BASIC (I) files on the Apple II, each named for its file up to the first dot, its letters and digits in capitals, and the target's `files`; `basic` sources need the disk, so such a target cannot give `"image": false` | boots the disk from slot 6, and `HELLO` starts the program: `BRUN` when its entry is its first byte, else `BLOAD` and `CALL`; or, when the project's `entry` is a `basic` source, `RUN`s that program, which loads the program itself; the launch then stops at power-on, or runs on from there, as the program starts only when BASIC calls it |
| `basic` | `<name>.prg`, loading at `$0401` (`$0801` on the 64, BASIC's start by its RAM on a VIC-20): the line `10 SYS<entry>`, zeros to `$0410` (`$0810`, or the VIC-20 map's load address), then the program; with `basic` sources, the program's bytes at its load address alone, which must be clear of the BASIC programs, and the project's `entry` must be one of them | `<name>.tap`, a TAP tape of the PRG, and `<name>.d64`, a 4040 disk (a 1541 disk on the 64 and VIC-20; CBM DOS 2) with it as a program file, each under the project's name in capitals, its letters, digits, `-` and `.`, cut to 16; with `"image": { "boot": "disk" }`, which `basic` sources need, the project's and target's `basic` sources too, each in the machine's BASIC at BASIC's start, named for its file up to the first dot, its letters, digits and `-` in capitals, cut to 16 | puts the tape in cassette 1 (the 64's or VIC-20's Datasette) with PLAY down and no disk unit on the bus, not even a BASIC 4 PET's 4040, types `LOAD` at BASIC's prompt and `RUN` once the program is in; with `"image": { "boot": "disk" }`, boots the disk in unit 8 with `LOAD"<NAME>",8` instead, on the 4040's ROMs (below), or on the 64 and VIC-20 in a 1541 on MAME's `c1541` set where its launch finds it and the SDK's build of the 1541's ROMs otherwise; when the project's `entry` is a `basic` source, the launch `LOAD`s that program, which loads the program itself with `LOAD"<NAME>",8,1` (a `LOAD` in a program starts it again, keeping its variables), and types `RUN` |
| `sos` | `<name>.interp`, the program as SOS.INTERP, placed at the top of its bank, ending at or below `$9FFF`: SOS starts it at its first byte, which is its entry or a `JMP` on to it | `<name>.dsk`, a SOS 1.3 boot disk from the SDK's sources or the user's disk (the boot loader, SOS.KERNEL, a SOS.DRIVER with the console's driver), the interpreter and the target's `files` as BIN files whose aux type is their `address` | boots the disk in `.D1`; SOS loads and starts the interpreter, and the launch maps its lines in the memory SOS runs it in: the switched bank SOS gives it below `$A000`, and the fixed system RAM above |
| `prodos` | the binary, as the system file `<NAME>.SYSTEM` it is on the disk (the project's name in capitals, its letters, digits and periods, cut to 8), or with `"image": { "boot": "basic" }` the BIN file `<NAME>` (cut to 15) | `<name>.po`, a ProDOS disk (ProDOS order) named for the project, with ProDOS 2.4.3's boot blocks and `PRODOS`, from its disk found by hash (below), then the program as a SYS file at `$2000`, and the target's `files` as BIN files whose aux type is their `address`; with `"image": { "boot": "basic" }`, ProDOS's `BASIC.SYSTEM`, then `STARTUP`, an AppleSoft program, then the program as a BIN file named for the project (cut to 15) whose aux type is its load address, instead of the SYS file, and the project's and target's `basic` sources as AppleSoft (BAS) files, each named for its file up to the first dot, its letters and digits in capitals, cut to 15 (`basic` sources need this form and its disk, so a target with them must give `"image": { "boot": "basic" }`); without ProDOS 2.4.3 the build fails saying what it needs, or with `--allow-missing-media` writes the binary alone | boots the disk from slot 6; ProDOS runs the volume's first system file whose name ends `.SYSTEM`, the program, at its first byte, which is its entry or a `JMP` on to it, with the boot volume as its prefix; or BASIC.SYSTEM, which runs `STARTUP`, which `BRUN`s the program, or `BLOAD`s it and `CALL`s its entry where that is not its first byte, and BASIC.SYSTEM's prompt follows once it returns; or, when the project's `entry` is a `basic` source, `RUN`s that program, which loads the program itself, and the launch stops at power-on, as under `dos33` |
| `level2` | the binary | `<name>.cas`, a 500 baud SYSTEM tape (CAS) of the bytes from `load`, in blocks of 256, under the project's name in capitals, its letters and digits from a letter, cut to 6, and the entry address; then the project's and target's `basic` sources, the `entry` first, each as `CSAVE` writes Level II BASIC under its file's first letter in capitals (`basic` sources need a BASIC `entry`, a letter each, the tape, and a program loading above the BASIC programs, from `$42E9` on the Model I and `$43E9` on the Model III, with 53 bytes for BASIC's strings and stack between, and at `$4417` and `$4517` or above, below which `MEMORY SIZE` leaves BASIC less than its ROM takes) | puts the tape in the cassette recorder and boots with no disk, answering the Model III's `Cass?` with `L` and `MEMORY SIZE?` with Return, then types `SYSTEM`, the tape's name at the `*?` prompt, and `/` once the program has loaded, which starts it at its entry; when the project's `entry` is a `basic` source, answers `MEMORY SIZE?` with the address below the program, presses BREAK at `*?` instead (which restarts the Model III, whose questions it answers again: the program stays in memory), types `CLOAD"<letter>"` and `RUN`, and stops; the BASIC program calls the routines through `USR` |
| `colorbasic` | the binary | `<name>.cas`, a 1500 baud cassette of one machine-language file: a name block (the project's name in capitals, its letters and digits from a letter, cut to 8, type 2, the address EXEC starts and the load address), then the bytes from `load` in blocks of 255; with `basic` sources, the `entry` first, then the program, then the others, each crunched as `CSAVE` writes it (type 0) under its file's name up to the first dot, its letters and digits from a letter in capitals, cut to 8 (`basic` sources need a BASIC `entry`, names that differ from each other's and the program's, the tape, and a program loading at least 256 bytes, for BASIC's variables, above the end of the BASIC programs, from `$1E01`) | puts the tape in the cassette recorder and boots with no disk controller; at BASIC's `OK` it types `CLOADM"<NAME>"`, and once the program is in and `OK` is back, `EXEC`, which starts it at its entry; when the project's `entry` is a `basic` source, types `CLOAD"<NAME>"` instead, and once it is in, `RUN`, and stops; the BASIC program loads the routines with `CLOADM` and calls them with `EXEC`, which starts at the file's entry, the program's first byte |
| `diskbasic` | the binary | `<name>.dsk`, a JVC image of a 35-track RS-DOS disk with the program as `<NAME>.BIN`, its name cut to 8, in Disk BASIC's binary format (its bytes from `load` as one block, then the entry as EXEC's address), the project's and target's `basic` sources as `<NAME>.BAS`, crunched as `SAVE` writes them (type 0), each named as under `colorbasic` (`basic` sources need a BASIC `entry`, names that differ, the disk, and a program loading at least 256 bytes above the end of the BASIC programs, from `$2601`), and the target's `files` | fits the disk controller with Disk BASIC, from the SDK's sources or the launch's ROM folder's dumps, and puts the disk in drive 0; at `OK` it types `LOADM"<NAME>"`, and once the program is in, `EXEC`, which starts it at its entry; when the project's `entry` is a `basic` source, types `RUN"<NAME>"` instead, which loads and runs it, and stops; the BASIC program loads the routines with `LOADM` and calls them with `EXEC`, which starts at the file's entry, the program's first byte |
| `trsdos` | `<name>.cmd`, the program as a `/CMD` load module: its bytes at their addresses from the map's load address, and its entry, where the DOS starts it | `<name>.dmk`, the machine's DOS disk, found by its hash (below), with the program added as `<NAME>/CMD`, its name cut to 8 and not a DOS library command's (`DIR`, `COPY`, `LIST` and the rest), and the target's `files`; without the disk the build fails saying what it needs, or with `--allow-missing-media` writes the `.cmd` alone. The Model III, 4 and 4P build; the Model I is refused until the SDK lists a DOS disk for it | fits the disk controller, puts the disk in drive 0, gives the DOS the date and time, and at its prompt types the program's name |
| `cpm` | `<name>.com`, the program's bytes from `$0100`, where the CCP loads and starts a command at its first byte, which is its entry or a `JP` to it | the machine's CP/M system disk, found by its hash (below), with the program added as `<NAME>.COM`, its name cut to 8 and not a CCP command's (`DIR`, `ERA`, `REN`, `SAVE`, `TYPE`, `USER`), and the target's `files`: the Kaypro II's as `<name>.img`, in its 4K free; the Model 4's as `<name>.dmk`, in its 10K free; the Altair's and the IMSAI's as `<name>.dsk`; the SoftCard's, on the Apple II Plus and IIe, as `<name>.dsk` in DOS order. Without the disk the build fails saying what it needs, or with `--allow-missing-media` writes the `.COM` alone. The Model 4P and the Apple II without its Plus do not build yet | puts the disk in drive A, and once CP/M shows `A>`, types the program's name |
| `msdos` | `<name>.com`, the program's bytes from `$0100`, where DOS loads and starts a `.COM` program at its first byte, which is its entry or a `JMP` to it | `<name>.img`, the sectors of a disk made from the machine's DOS disk, found by its hash (below): its boot sector, `IBMBIO.COM`, `IBMDOS.COM` and `COMMAND.COM`, then the program as `<NAME>.COM`, its name cut to 8 and not one of the DOS's own (`DIR`, `TYPE`, `CON` and the rest), the target's `files`, and an `AUTOEXEC.BAT` that runs the program; the DOS's utilities are left out, to make room. Without the DOS's disk the build fails saying what it needs, or with `--allow-missing-media` writes the `.com` alone | puts the disk in drive A and boots it, without the BIOS's memory test, until the DOS starts the program; its lines and labels are in the segment that the DOS picked |
| `dfs` | `<name>.uef`, a UEF tape of the same files, for `*TAPE` and `*RUN` | `<name>.ssd`, a DFS disk (80 tracks, one side) titled for the project, with the program as `$.<NAME>` (the project's name in capitals, the characters a DFS name takes but `.` and `|`, cut to 7), the target's `files`, and `$.!BOOT`, `*RUN <NAME>`, with the boot option set to `*EXEC` it; the project's and target's `basic` sources as `$.<NAME>`, each tokenized as `SAVE` writes BBC BASIC, loading at PAGE, `&1900`, and running at `&8023`, named for its file up to the first dot in capitals, the characters a DFS name takes but `|`, cut to 7, and then `!BOOT` is `CHAIN "<NAME>"` for the `entry` (`basic` sources need a BASIC `entry`, names no other file there has, the image, and a program loading at least 256 bytes, for BASIC's variables, above the end of the BASIC programs) | boots the disk from drive 0, holding SHIFT from power-on as SHIFT-BREAK does, and `!BOOT` runs the program, or with a BASIC `entry` CHAINs it, and the launch stops at power-on, as under `dos33` |

A launch that boots an image builds it as `retrocore build` does, puts it in its drive after a saved machine's media
and the recovery journal's disks have gone in, so the program debugged is the one just built (a changed disk it
replaces is kept, as one the machine ejects is), and runs the machine with nothing tracked until an instruction starts
at the program's entry with its bytes in memory. There it stops, or runs on, as a `bare` launch does from its entry.
A `dos33`, `prodos` or `dfs` target whose `entry` is a `basic` source has no such place to wait for, so its launch stops at power-on, or
runs on from there, and the disk boots as it runs; a `basic`, `level2` or `colorbasic` one stops once that program has
loaded and `RUN` is typed, and a `diskbasic` one once `RUN"<NAME>"` is typed. The image goes in from memory, so what the program writes to it
never reaches the build's output. A target with
`"image": false` builds, but cannot launch. On the Apple II, a `dos33` launch gives the machine the Autostart ROM,
which boots the disk at power-on, and its target cannot give the Disk II's options. Nor can a `prodos` target, nor,
on the II Plus, a `slot0` other than the language card, which ProDOS needs and its launch has by default. A `dfs`
launch fits the disk interface and holds SHIFT, and its target cannot give `disks`, `boot` or `diskInterface`. A
`level2` target cannot give `cassette`, `disks` or `diskController`: the launch plays its own tape, fast unless `fastCassette` is false, and boots
with no disk controller, so the ROM starts in BASIC rather than waiting for a disk. A `solos` target cannot give
`cassette` or `cassette1`: the launch mounts its own CUTS `.wav` tape in Recorder 1 and loads it with `XEQ`. A `colorbasic` target cannot give
`cassette` or `cartridge`, nor `disks` or `diskController`, as Disk BASIC is the `diskbasic` environment, nor
`multiPak`, which holds ROM packs and the disk controller (`rs232Pak` fits the RS-232 Pak alone), nor, on a CoCo 1 or
2, `extendedBasic` none. A `diskbasic` target cannot give `disks`, `diskController`, `cassette`,
`cartridge` or `multiPak`: its launch fits the controller in the cartridge port and puts its own disk in drive 0, and
Disk BASIC loads the program from the disk; nor, on a CoCo 1 or 2, `extendedBasic` none. A `cpm` target cannot give
`disks` or `command`, as its launch puts its own disk in drive A and types the program's name, nor on the Model 4, the
Altair and the IMSAI `diskController`, which the launch fits, nor on the Altair `proms` or `startProm`, as it boots through
DBL, or `console`, as CP/M 2.2b's console is the 2SIO, nor on the Apple II `softCard` or the Disk II's options, as the
launch fits the card in slot 4 and the Disk II in slot 6, nor the Mockingboard, or a mouse, 3.5-inch controller or
ProFile in slot 4, nor on the II Plus a `slot0` other than `languageCard`. On
the Apple II the launch stops at the entry on the SoftCard's Z80 thread. A `trsdos` target
cannot give `disks`, `diskController` or `command`, as its launch fits the controller, puts its own disk in drive 0 and
types the program's name. An `msdos` target cannot give `disks`. No launch that boots an
image takes `bootSeconds`: the machine boots the image from power-on.

A target's fields for its media, which an environment that has no use for one refuses, naming it:

- **`files`**: data files put beside the program on its disk, each a path (relative to the project's folder, with
  `${obj}` for its `obj/`, so a step's output can go on the disk) or `{ "path", "name", "address" }`, giving its name on
  the disk and the load address the disk records. Neither `bare` nor `wozmon` has a disk. On a `dos33` disk each is a B
  file, named by `name` or its file name in capitals, at `address` or `$0000`, which a program loads where it wants with
  `BLOAD` and `,A`. On a `dfs` disk each is `D.NAME`, in directory `D`, or `NAME` in `$`, by `name` as given, or its
  file name without its extension in capitals, at `address` or `&0000`, which a program loads where it wants with
  OSFILE. On its tape the name is `D.NAME` too, and the bare `NAME` for `$`, so OSFILE finds it under `*TAPE` by that
  name. On a `sos` disk each is a BIN file (type `$06`), by `name` or its file name in capitals, its aux type its
  `address` or 0, which a program reads with OPEN and READ. On a `prodos` disk each is a BIN file (type `$06`) in the
  same way, which a program reads with the MLI's OPEN and READ. On a `diskbasic` disk each is a binary data file (type
  1), by `name` or its file name in capitals, as `NAME.EXT`: a name of 1 to 8 capitals and digits from a letter and an
  extension of up to 3 from a letter, a narrower rule than Disk BASIC's, so a program can type each. It keeps no load
  address, so it takes no `address`, and holds at least a byte. On a `cpm` disk each is a user 0 file by `name` or its
  file name in capitals, as `NAME.TYP`, in the same narrower rule, keeping no load address either. On a `trsdos` disk
  each is a file by `name` or its file name in capitals, as `NAME/EXT` or `NAME.EXT`, in the same rule, keeping no load
  address either. On an `msdos` disk each is a file by `name` or its file name in capitals, as `NAME` or `NAME.EXT`,
  whose name may also have `_` and `-` and start with a digit, but is not a device's whatever the extension (`CON`,
  `PRN.TXT`), keeping no load address either.
- **`image`**: `false` leaves the image out (the `wozmon` tape), and `{ "template": "<disk>" }` starts it from a
  disk where the environment can.
- **`image.boot`**: which image a launch boots, where an environment builds more than one: `basic`'s `tape` (the
  default) or `disk`, and `prodos`'s `system` (the default), the program as ProDOS's system file, or `basic`, the BIN
  form, a BIN file that BASIC.SYSTEM's `STARTUP` runs, with its own map.
- **`bootImage`**: the folder of boot media or device dumps that are not SDK sources, for an environment that needs
  some: a `basic` target's 4040 ROMs, or on the 64 and VIC-20 a folder of the 1541's (optional when it names no
  `bootImage`: its disk then boots on the SDK's), a folder of a System Master or a SOS 1.3 disk for a `dos33` or `sos`
  target (optional too: its disk then has the SDK's build of DOS or SOS), a `prodos` target's ProDOS 2.4.3 disk, a `cpm`
  target's CP/M system disk, and a `trsdos` or `msdos` target's DOS disk.

**Boot media.** [`boot-media.json`](boot-media.json) lists the dumps and disks the SDK cannot build, each file with
its SHA-1: the one its usual source publishes where it publishes one, as MAME's sets do. There are nineteen sets. Where a
target's disk can be one of several, one that its `bootImage` has is taken before one elsewhere.

The 4040's ROMs, MAME's `c4040` set (DOS 2.0 revision 2, the controller's 901466-04 and the GCR PROM 901467), are
used, where found, only by booting a `basic` target's disk; without them the drive runs the SDK's build of its ROMs,
and the tape plays from the SDK's sources either way. A `basic` launch finds them by
size and hash, whatever their names, in the target's `bootImage`, the launch's `romDirectory` and the `c4040` folder
beside it, `RETROCORE_PET_ROMS` and `RETROCORE_CACHE` (by default `%USERPROFILE%\Retrocore`), each with its subfolders,
and copies them under their usual names to `obj/<target>/media/c4040/` for the machine to load. When they are not
found, the drive runs the SDK's build, unless the target names a `bootImage`: then the launch fails naming each file,
its hash, where it looked and where to put them. There is no download for them: they are the user's own dumps.

ProDOS 2.4.3's disk is `ProDOS_2_4_3.po`, the release that `tools/Fetch-M1Dependencies.ps1` fetches from prodos8.com
and checks by the SHA-256 it pins; the catalog's SHA-1 is that same file's. A `prodos` target's build looks for it by
size and hash in the target's `bootImage` and `RETROCORE_CACHE`, each with its subfolders, where the script puts it in
`m1-dependencies/`, and reads its boot blocks and `PRODOS` from it into the target's own disk. Without it the build
fails naming the disk, its hash and where it looked, as the target's launch does; `--allow-missing-media` writes the
binary and no disk.

A `dos33` target's disk has DOS 3.3 built from the SDK's source, and a `sos` target's has SOS 1.3. One that names a
`bootImage`, or is built by a copy of Retrocore without that source, takes them from the user's own disk instead, found in
the `bootImage` and `RETROCORE_CACHE`: DOS from Apple's System Master of 1983 or 1980 in DOS order, known by the SHA-1 of its
first 9,472 bytes, which are DOS, so whatever its files; SOS's loader, kernel and console driver from the SOS 1.3 System
Utilities or Business BASIC 1.23, for which `RETROCORE_APPLE3_DISKS` is looked in too. Without the disk the build and the launch
fail naming it, its hash and where they looked; `--allow-missing-media` writes the program alone.

The Kaypro II's CP/M 2.2 system disk is `cpm22-rom149.img`, the disk for its 81-149C ROM that the Kaypro's tests read
from `RETROCORE_KAYPRO`; it is the user's own, with no download. A `cpm` target's build looks for it by size and hash in
the target's `bootImage`, `RETROCORE_KAYPRO` and `RETROCORE_CACHE`, and adds the program to a copy of it. Without it the
build and the launch fail naming the disk, its hash and where they looked; `--allow-missing-media` writes the `.COM`
alone. The Model 4's CP/M 2.2 disk, Montezuma Micro's, is `cpm22.dsk` from the Internet Archive's item `cpm22_202207`,
which the Model 4's CP/M tests read from `model4-cpm` in the cache's `Test Media`; the Altair's is CP/M 2.2b's
`cpm22b23-56k.dsk` from deramp.com, which the Altair's disk tests read as `cpm22b-56k.dsk` from `altair-disk`. The
IMSAI's is z80pack's `cpm22.dsk` from its `imsaisim/disks/library`, which the IMSAI's tests read from
`RETROCORE_IMSAI_DISKS` or `imsai-disks` there, and which is looked for in both. The SoftCard's is Microsoft's CP/M 2.20B, `CPM2.2(56k).dsk` from the Asimov archive's `images/cpm/os`, which the SoftCard's tests read from
`softcard-disks`. Each is the user's own and is found the same way.

A `trsdos` target's DOS disk is the user's own too, from the Internet Archive items [the TRS-80's DOS
images](../../docs/Trs80Model3And2.md#doses) name, which the Model III's, 4's and 4P's tests read from `trs80-disks` in
`Test Media`: LDOS 5.1.3's `LDOS513.dsk` on the Model III, on the Model 4 the first found of TRSDOS 6.0's `TRSDOS60.dmk` or
`TRSDOS60.imd`, TRSDOS 6.2's `TRSDOS62.imd` and LS-DOS 6.3's `LSDOS63J.dsk`, which have 46K, 16K and 3K free, and on the
4P the first found of TRSDOS 6.2's and LS-DOS 6.3's, as TRSDOS 6.0's does not boot on Retrocore's 4P: it does not show
its date prompt within 20 seconds of the machine's time, as the other DOSes' do (`Model4PDoesNotBootTrsdos60`). The
build looks for it by size and hash in the target's `bootImage` and `RETROCORE_CACHE`, adds the program to a copy of it,
and writes the copy as DMK. Without it the build and the launch fail naming the disk, its hash and where they looked;
`--allow-missing-media` writes the `.cmd` alone.

An `msdos` target's DOS disk is the user's own as well. The IBM PC's is the first found of PC DOS 2.10's first disk,
`pcdos210-disk1.img`, and PC DOS 3.30's, `pcdos330-disk1.img`, from MAME's `ibm5150` software list, which the IBM PC's
tests read from `RETROCORE_IBMPC_MEDIA`; the PC AT's and the 286 clone's is PC DOS 3.30's, and the PCjr's PC DOS 2.10's, found the same way; the Tandy 1000's and 1000 SX's is the first disk of Tandy's MS-DOS 3.20,
`msdos320-disk1.img`, from the Internet Archive's item `ms-dos-for-tandy-1000`, which the Tandy's tests read from
`RETROCORE_TANDY1000_MEDIA`. The build looks for it by size and hash in the target's `bootImage`, that variable's folder
and `RETROCORE_CACHE`. Without it the build and the launch fail naming the disk, its hash and where they looked;
`--allow-missing-media` writes the `.com` alone.

Each target also assembles its environment's platform folder, `src/platform/<environment>/`, after its family's and
its model's: a file there takes the place of theirs of the same name, so an environment can give its own console or
the code that loads a program's data from its disk.
