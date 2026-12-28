# Business BASIC

Apple Business BASIC is the Apple III's BASIC. SOS loads the interpreter from a disk's `SOS.INTERP` file, and its
programs and variables live in the switchable banks, reached through extended addressing. Its SDK source,
[`BusinessBasic/BusinessBasic.asm`](../src/Retrocore.Machines.Apple3/Roms/BusinessBasic/BusinessBasic.asm), assembles
byte-identically to Business BASIC 1.23's `SOS.INTERP`, and to 1.0's, 1.1's, 1.2's and 1.3's.

[`Apple3.md`](Apple3.md) covers the machine, and [`Sos.md`](Sos.md) the operating system.

## The source

The files follow Apple's Business BASIC 1.3 source, in Apple's order and with Apple's file names; the names, the
structure and the comments are the SDK's. Each routine is a `.proc`, families are scopes (`Statements`, `Functions`,
`Float`, `Files`, `PrintUsing` ...), and each definition keeps the name Apple's listing gives it in its `Also:`
section, so Apple's names still assemble, link and resolve in the debugger: a breakpoint or watch on `GONE` finds
`ExecuteStatement`. [The conversion log](conversions/BusinessBasic.md) has the decisions and the rename table.
`BusinessBasic.asm` includes the files in Apple's order. The versions before 1.23 have parts of some of them in another
order, so those are in files of their own, named for what they hold (`ColdStart.asm`, `FileCommands.asm`,
`CatalogSummary.asm` ...), which the opening comment of the Apple file they come from lists. Their `SAVE` and `LOAD`
are in `SaveLoad11.asm`. By Apple's files:

| Files | What they hold |
| --- | --- |
| `B3Invok.asm`, `ZpgEqus.asm` | SOS call numbers, the zero-page and system-page variables, the interpreter's header, buffers and dispatch tables. |
| `B3Resvb.asm` | The reserved words, their tokens, and the error messages. |
| `Initial.asm`, `B3MainC.asm`, `Extras.asm` | The cold start, the error handler, the prompt and the line editor, and small statements. |
| `SosStuf.asm` | The console's parameter lists and events, and the parameter list every file call shares. |
| `B3ListD.asm`, `B3GotoE.asm`, `B3InpuF.asm` | LIST, the statement loop, RUN, GOTO, GOSUB and the other control statements, PRINT, INPUT, and the expression evaluator's first half. |
| `B3EvalG.asm`, `StrUtils.asm` | The expression evaluator's second half, and string space with the garbage collector. |
| `B3MathK.asm`, `B3MathL.asm`, `B3FinpM.asm`, `B3Expon.asm`, `B3DmpyT.asm`, `LongInt.asm` | Arithmetic: reals, integers and long integers, number input and output, and the functions. |
| `B3FreeR.asm`, `B3DimnH.asm`, `B3UdefI.asm`, `StrngStuf.asm` | Freeing strings, banked-pointer arithmetic, IF and WINDOW; variables and arrays; user-defined functions; and the string functions. |
| `Invoke.asm`, `Invoke1.asm` | INVOKE and PERFORM: loading and calling invokable modules. |
| `B3Pru1.asm`, `B3Pru2.asm` | PRINT USING. |
| `DiskStuf1.asm`, `DiskStuf2.asm`, `DisCmds.asm`, `FileStuf.asm`, `Catalog.asm` | Files: OPEN, READ#, WRITE#, LOAD, SAVE, the file commands and CATALOG. |
| `BasicEnd.asm` | The end of the interpreter. |

The file starts with SOS's interpreter header ("SOS NTRP", the load address and the length), loads at `$5200` (1.0's at
`$5F00`, 1.1's at `$5500`, 1.2's at `$5400`, 1.3's at `$5000`) and starts at `ColdStart` (Apple's `INIT`).

### Invokable modules

`INVOKE` loads modules of machine code, `.INV` files, and `PERFORM` calls their procedures. The sources of the seven
on Apple's 1.23 disk are in
[`BusinessBasic/Modules`](../src/Retrocore.Machines.Apple3/Roms/BusinessBasic/Modules):

| File | Procedures |
| --- | --- |
| `ReadCrt.asm` | `READC(@V%)` sets the low byte of `V%` to the character on the screen at the cursor. |
| `TimeSet.asm` | `TIMSET(%year,%month,%day,%weekday,%hour,%minute)` sets the clock; each two-digit value is the first digit times 256 plus the second. |
| `Volumes.asm` | `INITVOLUMES` and `GETVOLUMES(@A$)` describe SOS's devices, one at a call. |
| `Download.asm` | `GETFONT(@NAME$,@ARRAY$)` reads a font file into an array, and `LOADFONT(@ARRAY$)` shows it. |
| `Request.asm` | `CONTROL(%REQUEST,@LIST$) NAME$` and `STATUS(%REQUEST,@LIST$) NAME$` make a request of a device, `DEVINFO(@INFO$) NAME$` tells what it is, and `FILREAD(%FILE,@ARRAY$,%BYTES,@COUNT%)` and `FILWRITE(%FILE,@ARRAY$,%BYTES)` read and write an array in an open file. |
| `Bgraf.asm` | Graphics through SOS's `.GRAFIX` driver: `GRAFIXMODE(%MODE,%PAGE)`, `INITGRAFIX` and `GRAFIXON`; `MOVETO`, `DOTAT`, `LINETO`, and `MOVEREL`, `DOTREL`, `LINEREL` for distances, each `(%X,%Y)`; `PENCOLOR(%C)`, `FILLCOLOR(%C)`, `FILLPORT`, `VIEWPORT(%LEFT,%RIGHT,%BOTTOM,%TOP)`, `XFROPTION(%OPTION)` and `SETCTAB(%PEN,%SCREEN,%RESULT)`; `DRAWIMAGE`, `NEWFONT` and `SYSFONT`; `GSAVE.NAME$`, `GLOAD.NAME$` and `RELEASE`; and the functions `EXFN%.XYCOLOR`, `EXFN%.XLOC` and `EXFN%.YLOC`. |
| `Renumber.asm` | `RENUM(@IN$,@OUT$,%BEGIN,%END,%START,%INC)` renumbers a program file, and `RESEQNCE`, with the same arguments, can move the lines too; `APPEND(@FIRST$,@SECOND$,@OUT$)` joins two programs end to end, and `MERGE`, with the same arguments, mixes their lines; `XREF(@IN$,@OUT$)` lists the lines that refer to each line, and `XLIST` lists the other lines too. |

A source assembles a module as BASIC has it in memory, byte for byte Apple's but for the tables BASIC relocates it by.
`ModuleCalls.asm` has what a module needs of BASIC and SOS, and the macros for the parts `INVOKE` reads: each
procedure's table of words to relocate, the dictionary of procedures, and the records that name them. An `.INV` file is
an Apple III Pascal code file, and `BusinessBasicModule` in `Retrocore.Hosting` builds one from a source: it assembles
it at two addresses, lists the words that change, and lays the file out.

Found in Apple's code: `GETVOLUMES` doesn't know a ProFile for a block device, so it gives no volume for it; it never
describes a device 24, SOS's last; and with no blocks free it shows no number. `GETFONT` and `FILREAD` take an array one
integer short, and store 2 bytes past it, and a 255-character `ARRAY$` changes `GETFONT`'s code. `STATUS` always makes a
string of 255 characters, with what was in its buffer after the status, and `FILREAD` leaves a carriage return ending
BASIC's reads from the file, even a data file. An error in `GSAVE` once its file is open, such as a full disk, leaves
the file open, and the next procedures write the screen to it again, not their commands to the driver. `MOVEREL`,
`DOTREL` and `LINEREL` make -1 of a sum below -32768.

In RENUMBER, a name with no characters is the program in memory. The line numbered `%END` keeps its number, though
RENUMBER.DOC calls it the ending line number; the number after `RUN` is never changed; and a reference to a line whose
new number is 0 is written with no digits. The number after the last line's new one must be below 64000 too. `XREF` and
`XLIST` look past the end of their table, so a list can have numbers that aren't references: when the program has no
references, when its last is to a line it doesn't have, or when what was in memory there matches a line. A file written
over keeps its old length. `MERGE` and `APPEND` give a `RANGE ERROR` for a first program that RENUMBER wrote to a new
file and whose last line's number has a low byte of 255, as 255 has.

## Versions

`VERSION` picks the release:

- `123`, the default, builds 1.23. It lacks 1.3's program selector support: the `StartedBySelector`, `ProgramPath` and
  `SosPrefix` buffers (Apple's `SELECTOR`, `PROGPATH` and `SOSPATH`), the routines that keep the program's prefix apart
  from SOS's, the `PROGPREFIX$` keyword and the calls to them. Storage the source reserves holds whatever was in memory
  when Apple built the file, spelled out as bytes, and the file runs 21 bytes past the length its header gives.
- `100` builds 1.0, the first version (its sign-on says "11/20/80"). It is in 1.1's order, and what 1.1 lacks, it lacks
  too. It runs only on SOS 1.0: its code ends at `$BFFF`, past where the later kernels start. What differs from 1.1:
  - It has no `OUTREC`, `INDENT` or `BUTTON`. `LIST` indents two spaces for each `FOR` and doesn't wrap its lines.
  - `RND` is Microsoft's older generator, and starts from the same number each time BASIC starts and at each `NEW`.
  - Invokable modules call BASIC through `$1E00`, not `$E4`, and four of the numbered routines are others, so the later
    disks' modules that call BASIC don't run on it. An `EXFN.` can't have another in its arguments.
  - An error in a program empties the stack, so `CONT` after one has lost its `GOSUB`s and `FOR`s, and goes on with the
    last stop's line number.
  - `INPUT` with too much on the line prints `?EXTRA IGNORED` and the program goes on, even with `ON ERR` on. A bad
    number with `ON ERR` on goes to its line, but leaves `ERR` and `ERRLIN` as they were. `GET` of a number ends with a
    syntax error at most keys that aren't part of one.
  - `RUN` and `CLEAR` leave `ERR`, `ERRLIN` and `KBD` as they were, and `LOAD` and `RUN` of a file leave `TRACE` on.
  - `VAL` puts a zero after the string while it reads the number.
  - Reserved words: a period separates words, so `A.TO` holds `TO`; and `DATA` statements are tokenized.
  - It opens a file `AS OUTPUT` or `AS EXTENSION` with whatever access the file allows.
  - It has bugs that 1.1 fixed. In expressions and the program: `HPOS = n` adds n to the column BASIC keeps, and
    `PRINT USING` doesn't count strings and literal text, so a `TAB(` or a comma after either goes wrong. `ERRLIN` is
    negative for a line from 32768 up. `INSTR` tries one position past the last that fits. An element of more than one
    subscript, of an array that isn't there, stops BASIC in an expression, and `PRINT USING` never ends with values
    left over when a short image has a `/` after its last number or string. A name that starts with `DATA` is taken for
    `DATA`. `RESUME` with no error goes astray when an earlier run had one that `ON ERR` took. `ON KBD` and `ON EOF#1`
    overwrite each other.
  - In files: `AS EXTENSION` starts after the end-of-record mark of a last record that isn't full, which hides what it
    writes from `READ#`. `TYP` gives the end of the data at every end-of-record mark a record has room for. An empty
    file name overwrites BASIC's own data. `CLOSE` stops at a write error with the file still open, and doesn't send
    `OUTPUT#` back to the console. `NEW` forgets the open files without closing them. CATALOG marks no locked file
    whose backup bit is set.
  - A file position too high and a device with no blocks give `SOS CALL`, not `FILE TOO LARGE` and `TYPE MISMATCH`, and
    `FN` of a function whose `DEF` line is gone evaluates what is there now.
  - Two messages are short or misspelled: `REDIM` and `DEVICE DISCONECTED`.
- `110` builds 1.1, the version of 1981 (its sign-on says "1980, 1981"). Most of its code is 1.23's, in another
  order. What differs:
  - It has no `BYE`, and `!` isn't `REM`.
  - The RESET key stops a program, even with `ON ERR` on, which CONTROL-C doesn't: BASIC puts its own handler in SOS's
    interrupt for the key.
  - A stopped program prints `BREAK`; 1.23 and 1.3 print `PROGRAM INTERRUPTED`.
  - `SAVE` writes the program's length in the file's first two bytes, and `LOAD` reads it there. 1.23 and 1.3 write
    zeros and go by the end of file, so 1.1 loads nothing from a program they saved, and a program is at most 64K.
  - CATALOG names the file types only up to 15, takes the wrong six characters for a later one, marks only locked files,
    and prints no blank line after its headings.
  - `FOR` asks for one less free stack level.
  - It has bugs that later versions fixed: `SWAP` of an empty string with one that isn't leaves the other's back pointer
    wrong, and `SWAP` whose second is a simple variable not used yet exchanges a byte past the values instead of them;
    `PRINT USING` doesn't pad an empty string on its right; `INPUT#` after `INPUT` or `GET` can take a whole line for
    its first string, and from a directory it drops a line's last character; `WRITE#` takes the wrong length for a
    254-character string; and the statement token `$AF`, which no word gives, jumps to `$A200`, the debugger's address
    in Apple's `DEBUG` build and the middle of an instruction in 1.1.
- `120` builds 1.2 (its sign-on says "1980, 1981, 1982"), from a Washington Apple Pi disk. It is in 1.1's order, with
  some of 1.23's changes:
  - It has `BYE` and `!` for `REM`, and leaves the RESET key to SOS.
  - Its program files hold the program's length, as 1.1's do, so a program is at most 64K, and it loads nothing from a
    program 1.23 or 1.3 saved.
  - CATALOG names the file types up to 17, and shows a later one as `TYP=` and its number, or `PRO=` from `$C0` (from
    `$E0` in 1.23). It marks only locked files and prints no blank line after its headings, as 1.1 does.
  - A stopped program prints `BREAK`, and `FOR` asks for one less free stack level, as in 1.1.
  - The bugs of 1.1 above are fixed but one: `INPUT#` from a directory still drops a line's last character.
- `130` builds 1.3, which loads at `$5000`. Apple's source, both the printed one and the files on a 1.3 disk, has one
  call that the disk's `SOS.INTERP` lacks: before each prompt it also strips the program's prefix of a file name.

With `VERSION = 130`, `RUNTIME = 1` and `DEBUG = 1` select Apple's run-time and debugger variants, as printed. They
assemble, but nothing exists to check them against; digests pin them, and the root rejects any other combination.

Where the PDF's reformatting stretched the spaces in four error messages and in the sign-on, the source follows the
bytes. Its comments note what Apple's code does as found, among others: engineering-notation PRINT USING fills one
place; `SUB$` into an empty string with a one-character result writes 256 spaces; long-integer comparison is wrong when
the top bytes differ by `$80` or more, and negating -2^56 overflows; a program file whose length's low byte is `$00` or
`$01` loads its arrays 256 bytes high; CHAIN's room check ignores the variables it keeps; FLUSH always flushes every
file. RND is a Lehmer generator, not Microsoft's, and "MICROSOFT!" sits hidden after the sine constants.

## Programs

The BASIC library (`Retrocore.Basic`) reads Business BASIC programs as the `business` dialect:

- **In memory.** A program runs from `ProgramStart` up to `ArraysStart` (Apple's TXTTAB and ARYTAB): Business BASIC
  keeps its arrays before its simple variables. Each line is a length byte (to the next line's), the line number, the
  tokens and a zero; a zero length ends the program. BASIC's pointers are two bytes in its zero page (`$1A00`) with an
  X-byte in `$1600` beside each high byte, and their pages stay from `$02` to `$81`, so the program runs on from one
  bank pair into the next. The library reads them as flat addresses, through the X-bytes.
- **In files.** A program file (SOS type `$09`) is two bytes, which 1.0, 1.1 and 1.2 set to the program's length and
  later ones leave zero and ignore, then the program as it lies in memory. The library writes the length, so 1.0, 1.1
  and 1.2 load its files too, up to their limit of 64K.
- **As text.** Reserved words are one-byte tokens, or `$FF` and a token from a second list for the functions and words
  such as `THEN` and `TO`. The tokenizer is BASIC's `Tokenize` (Apple's `CRUNCH`): a word is reserved only with a
  separator (not a letter, digit or period) before and after it, so names may hold reserved words, as `PRINTER` does;
  `?` is PRINT and `!` is REM. A listing spaces words as BASIC's LIST does, and tokenizes back to the same bytes.

`--basic list file --dialect business` lists a program file, and `--basic tokenize file.business.bas out` writes
one. [`retrocore media`](DiskImages.md#changing-an-image) puts it on a SOS disk image, where BASIC can `LOAD` or `RUN` it
(`HELLO` in the boot disk's root runs when BASIC starts), and lists the programs already there:

```text
> retrocore --basic tokenize menu.business.bas menu.bin
> retrocore media put disk.dsk menu.bin MENU --type BASIC
> retrocore media view disk.dsk MENU
```

Most disks without the SOS kernel list as ProDOS ones. `BASIC` means AppleSoft there, so give the type as `'$09'`.

In the debugger, the program editor's **Import** and **Export** read and write such files on a disk image.

**Workspace files** are named `.business.bas`, or start with `REM retrocore business`, and may use labels in place
of line numbers, each label on a line of its own (`loop:`). A `basic` launch on the Apple III takes such a file with
the Business BASIC disk in `disks`: SOS boots the disk, BASIC runs its HELLO (which must end at the prompt, as
Apple's does), and the program is written into memory and RUN. **Retrocore: Start Machine** asks for the disk.
**Retrocore: Open BASIC Program** edits the program in memory, as for the other BASICs; writing one while a program
runs puts BASIC back at its prompt first.

**In the editor** a `.business.bas` file is Business BASIC: words are highlighted only where BASIC takes them,
between separators, so `PRINTER` stays a name. Hover gives each word's help and a variable's type (`&` is a long
integer), and diagnostics, go to definition, references, completion, the outline and **Retrocore: Renumber BASIC
Program** work as they do for the other BASICs. Names are significant in full, dots included; the name after
`EXFN.` is a function in an invoked module, not a variable. The words are 1.3's, so `PROGPREFIX$` is one, which 1.23
takes for a variable. A number that runs into a word, as in `IF A=1THEN 20`,
gets a warning: BASIC needs a separator before the word, so it reads the variable `THEN20`.

## Debugging

Business BASIC 1.23, 1.0, 1.1, 1.2 and 1.3 all debug; the debugger recognizes the version in memory by its bytes. The
interpreter maps where SOS loaded it, at `$5200` (1.0 at `$5F00`, 1.1 at `$5500`, 1.2 at `$5400`, 1.3 at `$5000`) in
the bank the `$2000-$9FFF` window shows while BASIC runs. A breakpoint can be set in its source before the disk boots,
and stops once the code is there: one on `ExecuteStatement` (Apple's `GONE`) in `B3ListD.asm` stops before every
statement BASIC runs. A name several versions define, in an expression or a function breakpoint, is that of the version
last in memory, and 1.23's before any is.

The invokable modules debug at their sources too. The debugger reads BASIC's records of what `INVOKE` loaded, assembles
each module's source at the address BASIC gave it, and maps it when nine in ten of its instructions are in memory,
whether the file is Apple's or one built from the source. A source with errors is not mapped. A breakpoint in a source
such as `Modules/ReadCrt.asm` can be set before the module is loaded, and stops from its first call. The next `INVOKE`
replaces every module, so the old ones' names and lines go, and a module loaded again at another address keeps its
breakpoints.

Once Business BASIC is in memory, the debugger shows a **BASIC** thread, as it does for AppleSoft:

- **The program in memory** opens as `Program.business.bas`. Breakpoints on its lines stop at a statement, with
  conditions and log messages in BASIC and hit counts.
- **Stepping** goes statement by statement, through colons; step over runs a GOSUB whole, and step out returns to
  the statement after it. Each GOSUB in progress is a frame below the current statement. Set Next Statement moves
  BASIC to another statement.
- **Stops:** the BASIC errors filter stops at an error with its message (`?UNDEF'D STATEMENT ERROR in 40 (code 8).`),
  and the stop filter at STOP, END, CONTROL-C and the program's end.
- **Variables:** the Variables scope lists the simple variables, the Arrays scope each array's elements, and the
  Loops scope each FOR in progress, with its limit and step; values can be set, a string going into string space as
  BASIC's LET puts it. Long integers are exact. The Program scope says where the program, the arrays, the simple
  variables and the strings are, as banked addresses such as `x81:$0201`. The Functions scope
  lists each DEF FN function with the formula of the last DEF that ran for it. Arrays of type `$C0`, which `!` after a
  name would make, are skipped: no program can make one, since `!` is REM.
- **Expressions** in watches, hovers, conditions and the Debug Console are Business BASIC: names of any length with
  `%`, `&` and `$`, `DIV` and `MOD`, `FN`, and the functions that need no machine (`RND(`, `TIME$` and `EOF`
  are refused). Numbers print as BASIC prints them, to six digits; a real mixed with a long integer is a
  type mismatch, as in BASIC.

PERFORM and EXFN count as calls into machine code, as CALL does on the Apple II. While a program has `ON KBD`
on, the console takes every key, CONTROL-C too, for it; RUN turns it off.

## Testing

`BusinessBasicDialectTests` checks the reserved words against the source's tables, the tokenizer, and that every program
on the 1.23 disk lists and tokenizes back. `BusinessBasicSourceTests` pins the seven builds by digest, so no disk is
needed. `Apple3BusinessBasicTests` boots each version from a SOS disk built from the SDK's sources, SOS 1.0 for BASIC
1.0, and checks that the debugger finds that version's hooks and source, its error message, the program, a variable,
and the `GOSUB`s and `FOR`s on the stack. `BusinessBasicModuleDebugTests` does the same with modules on the disk, and
stops in them across `INVOKE`s. With the Business BASIC disks, 1.23's, 1.0's, 1.1's, 1.2's and 1.3's
(`Apple3BusBasic1.23.dsk`, `Apple3BusBasic1.0.dsk`, `Apple3BusBasic.dsk`, `APPLE-3-WAP-pcl-06b.dsk` and
`APPLE-3-WAP-bsb-19a.dsk` in `RETROCORE_APPLE3_DISKS`, or in `apple3-disks` among the
[external files](Development.md#external-files)),
`BusinessBasicSourceTests` also compares those builds byte for byte with the disks' `SOS.INTERP` and names the first
difference. The documentation lint runs over the sources as the editor does. With the 1.23 disk, or the one
`RETROCORE_APPLE3_BUSINESS_BASIC` names, such as 1.0's, 1.1's, 1.2's or 1.3's, `tools/Test-Apple3Dap.mjs` boots it and
stops at `ExecuteStatement` as `HELLO` runs, and `tools/Test-BusinessBasicDap.mjs` types a program at the prompt and
debugs it on the BASIC thread.
