# Building BCPL programs for the Xerox Alto

`retrocore bcpl` builds a program from BCPL sources on your computer and puts it on an Alto disk pack. The compiler and
the loader are the Alto's own: they run on an emulated Alto, from a copy of a pack that has them.

```console
> retrocore bcpl tdisk4.dsk hello.bcpl shout.bcpl --start
Wrote hello.RUN, 1068 bytes, on hello.dsk.
```

The new pack is a copy of the one named first, with the program on it. Boot it on the
[Xerox Alto](../extension/README.md) and type the program's name at the Executive's prompt; with `--start` it runs when
the pack boots.

## The pack with the tools

It needs the operating system, the compiler (`BCPL.RUN`), the loader (`BLDR.RUN`) and `Sys.Bk`, which tells the loader
where the operating system's procedures are. Retrocore has none of these. Bitsavers' `tdisk4.dsk`, from its
[disks for the Salto simulator](https://bitsavers.trailing-edge.com/bits/Xerox/Alto/simulator/salto/disks/), has them
all, with the compiler of March 10, 1980; unpack the `.Z` file first. Its `bcpl.dsk` lacks `Sys.Bk`.

## The sources

- Name every source (`.bcpl`) and compiled file (`.br`) of the program, in the order the loader takes them. The program
  starts at the first procedure of the first one and has its name; `--name` gives it another.
- A file that a source gets (`get "defs.d"`) comes from beside that source or, if it isn't there, from the pack, which
  has `SYSDEFS.D`, `STREAMS.D` and others.
- The sources are ASCII, with your computer's line ends.
- `--output` names the new pack, `<program>.dsk` otherwise, and `--overwrite` lets it replace a file.

A small program, which writes to the screen with the operating system's `Ws`:

```text
external [ Ws; Main ]

let Main() be Ws("Hello from BCPL*N")
```

## Errors

The compiler's errors are given at the lines of your files, and the loader's by file:

```console
> retrocore bcpl tdisk4.dsk hello.bcpl
hello.bcpl(6): error: UNDEFINED NAME: zork
```

The line is where the compiler noticed the error, which can be after the mistake, and mending one can bring up others.
The compiler goes round for good on a source that defines nothing external and no static; the command gives up after a
minute of the Alto's time, and says so.

## Debugging

The pack also gets the program's load map, `<program>.BS`, a text file with the address of each procedure and static in
octal: `retrocore media get hello.dsk hello.BS --text` copies it out. Break at a procedure's address, and the
[call stack](Breakpoints.md) has the BCPL procedures that called it. The program's
`<program>.SYMS` is for Swat, the Alto's own debugger. The BCPL sources themselves can't be stepped through yet.

Xerox's *BCPL Reference Manual* (September 1979) describes the language, the compiler and the loader, and the *Alto
Operating System Reference Manual* the procedures a program can call.
