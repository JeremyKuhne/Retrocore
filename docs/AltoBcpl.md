# Building BCPL programs for the Xerox Alto

`retrocore bcpl` builds a program from BCPL sources on your computer and puts it on an Alto disk pack. The compiler and
the loader are the Alto's own: they run on an emulated Alto, from a copy of a pack that has them. A program can have
[sources in assembly](#assembly) too, for the Alto's assembler.

```console
> retrocore bcpl tdisk4.dsk hello.bcpl shout.bcpl --start
Wrote hello.RUN, 1068 bytes, on hello.dsk.
```

The new pack is a copy of the one named first, with the program on it. Boot it on the
[Xerox Alto](../extension/README.md) and type the program's name at the Executive's prompt; with `--start` it runs the
first time the pack boots, as the Executive then empties the file the command is in.

## The pack with the tools

It needs the operating system, the loader (`BLDR.RUN`) and `Sys.Bk`, which tells the loader where the operating system's
procedures are, and for the sources the compiler (`BCPL.RUN`) or the assembler (`ASM.RUN`). Retrocore has none of these.
Bitsavers' `tdisk4.dsk`, from its
[disks for the Salto simulator](https://bitsavers.trailing-edge.com/bits/Xerox/Alto/simulator/salto/disks/), has them
all, with the compiler of March 10, 1980; unpack the `.Z` file first. Its `bcpl.dsk` lacks `Sys.Bk`.

## The sources

- Name every source (`.bcpl` or `.asm`) and compiled file (`.br`) of the program, in the order the loader takes them.
  The program starts at the first procedure of the first one, which must be BCPL's, and has its name; `--name`
  gives it another.
- A file that a source gets (`get "defs.d"`) comes from beside that source or, if it isn't there, from the pack, which
  has `SYSDEFS.D`, `STREAMS.D` and others.
  Two sources can't get different files of the same name.
- The sources are ASCII, with your computer's line ends. A file's name has letters, digits and `+ - ! $`, one period and
  its type.
- The loader takes up to 2,560 words of code from each file, 512 names, and 256 statics, which external names count as.
- `--output` names the new pack, `<program>.dsk` otherwise. `--overwrite` lets it replace a file, which is kept as a
  backup. A program on the pack that has the new one's name is replaced in the copy.

A small program, which writes to the screen with the operating system's `Ws`:

```text
external [ Ws; Main ]

let Main() be Ws("Hello from BCPL*N")
```

## Assembly

A `.asm` file is assembled with `ASM.RUN`, and its procedures are called as BCPL's are:

```text
; AddUp(a, b) gives a + b.
.bext AddUp
.srel
AddUp:   .AddUp
.nrel
.AddUp:  add 1,0
         jmp 1,3
.end
```

`.bext` is BCPL's `external`, `.srel` has the statics, here the procedure's, and `.nrel` the code. The first two
arguments are in AC0 and AC1, the result goes in AC0, AC2 must be as it was, and the return is to the word after the
one AC3 has. BCPL calls it once a source has `external [ AddUp ]`.

- `.get "names.d"` and `.getnolist` take a file from beside the source, or from the pack, as `get` does. The assembler
  stops without an error at the fourth level of them.
- Upper and lower case are different, except in the assembler's own names, which are all in one or the other.
- Two sources can't have the same name with different types, as both would make `<name>.BR`.

## Errors

The compiler's errors are given at the lines of your files, and the loader's by file:

```console
> retrocore bcpl tdisk4.dsk hello.bcpl
hello.bcpl(6): error: UNDEFINED NAME: zork
```

The assembler gives an error's line itself. Its `BAD ADDRESS FIELD`, `BAD VALUE` and `IMPROPER VALUE FOR
STATIC` can mean a name that isn't defined, or is in another case. The rest here is about the compiler.

The line is where the compiler noticed the error, which can be after the mistake, and mending one can bring up others.
The compiler gives the source line and not its number, so for a line that is in more than one place, the error has the
line's text instead.
The compiler goes round for good on some very small sources, as it also does on another emulator, ContrAlto 2. All those
found use fewer than two names, and have others that they don't use, which a first procedure that isn't external is:
`external [ Ws ]` with a `Main` that calls only `Ws` is one. With `external [ Ws; Main ]` it compiles, so make the first
procedure external, and use at least one name besides it, as `Ws` is here. The command gives up when the compiler has
left the disk alone for a minute of the Alto's time, and says so.

## Debugging

A launch configuration can build the program itself. `bcpl` has its files, and the first pack in `disks` is the one with
the tools:

```json
{
  "type": "retrocore",
  "request": "launch",
  "name": "hello",
  "machine": "alto",
  "disks": ["${workspaceFolder}/tdisk4.dsk"],
  "bcpl": ["${workspaceFolder}/hello.bcpl", "${workspaceFolder}/shout.bcpl"]
}
```

F5 then compiles and loads the program, boots a copy of the pack that starts it, and stops at its first procedure. An
error in a source fails the launch, with its line. Building takes half a minute or more. The copy goes in drive 0 and
is in no file, so save it from the Drives view to keep what the program writes.

The debugger knows the names in the program's load map, `<program>.BS`, a text file with the address of each procedure
and static in octal. To debug a pack that `retrocore bcpl` made, copy the map out with
`retrocore media get hello.dsk hello.BS --text`, and boot the pack with a launch whose `debugFile` is the map.

In a program that the launch builds, breakpoints go on the lines of the sources, BCPL's and assembly's, and the steps are
by line, in the files that a source gets too.

- A breakpoint needs a line that has code: the one a statement begins on, or a procedure's closing bracket.
- The test of a `for`, a `while` or an `until` at the end of the loop is shown on the line with that word, and a switch's
  choice of a case on the line with the `switchon`. A breakpoint there stops once, as the loop or the switch begins.
- The test of a `repeatwhile` or a `repeatuntil` is mostly shown on the last line in the loop, as the compiler doesn't
  say where it begins.
- A file that is only on the pack has no lines, though the program can get it.
- VS Code takes breakpoints in the files it knows as BCPL, by their type `.bcpl`. For another, such as a `.d`, choose
  BCPL as its language.
- VS Code takes an `.asm` file for Retrocore's own assembly, so it can show errors that the Alto's assembler doesn't
  find. They don't matter to the launch. With Plain Text as the file's language there are none, but it takes breakpoints
  only with VS Code's setting `debug.allowBreakpointsEverywhere`.
- In assembly every line that makes a word of code, and not of the statics after `.srel` or `.zrel`, can have a
  breakpoint, but only one on an instruction stops. A file that `.getnolist` takes has no lines.
- A source whose listing, which the compiler or the assembler makes for this, is more than the pack has room for has no
  lines.

The Variables view has the local variables of each call in the call stack, under Locals, and their names can be used in
watches, hovers, conditions and log messages. A data breakpoint can be set on one there or on a watch. BCPL's values
have no types: each is a word, shown in hexadecimal and as a signed number.

- In an expression the word has no sign, as a register hasn't, so -1 is `$FFFF`, and `n > $7FFF` is true for a negative
  `n`. An address in BCPL is a word's, and the debugger's are bytes': what `p` points to is `[p * 2].w`.
- A procedure has its variables from its first statement on. A condition on a parameter goes there, not on the
  procedure's own line or name, where the stack frame is still the caller's.
- The compiler doesn't say where a block ends, so a variable stays until another takes its place in the stack frame. One
  that begins with `nil` is there after the first line that reads or sets it, for which `lv x` doesn't count.
- A register's name, such as `PC`, is the register's.

A function breakpoint takes the name of a procedure or a label of the program's, the [call stack](Breakpoints.md)
shows the procedures by name, and the disassembly and the memory view name the procedures and the static variables while
the program is in memory.

- The code after an inner procedure, in the one around it, has the inner one's name, as the map doesn't say where a
  procedure ends. In an assembly source, a label with a static of its own names the code after it, up to the next one.
- When two files, or two procedures, have the same name for something that isn't external, the first has the plain name
  and the next is `file::name`, then `file::name2`. The file's name has `_` for what isn't a letter or a digit, and
  before a first digit.
- An operating system procedure's name, such as `Ws`, stands for the static that has its address, so a function
  breakpoint on it never stops.
- The breakpoint is an address: another program that runs there before yours stops at it too.

The program's `<program>.SYMS` is for Swat, the Alto's own debugger.

Xerox's *BCPL Reference Manual* (September 1979) describes the language, the compiler and the loader, and the *Alto
Operating System Reference Manual* the procedures a program can call. The assembler is in *Alto Subsystems* (October
1979), and its instructions in the *Alto Hardware Manual*.
