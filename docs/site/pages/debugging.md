---
title: Debugging with Retrocore
nav: developers
theme: dev
summary: What the debugger shows you, from your own line down into the ROM, and what is unusual about it.
---
On an old computer, most of what your program does happens in someone else's code: the ROM, BASIC, the disk system. Debuggers usually show that part as bare instructions. Retrocore's emulators, assemblers and system sources were made together, so its debugger has the source on both sides of the call.

It works in VS Code with the usual keys and views, such as F5, F11, breakpoints, Watch and the call stack.

## The ROM is source, too

Press F11 on `jsr CHROUT` on a Commodore 64 or `JSR COUT` on an Apple II, and you are in the routine's source, with its comments and a call stack back to your own line. You can set breakpoints there, hover over a name to read what it is for, and step out again.

<img class="wide" src="images/app/vscode-rom.png" alt="VS Code stopped in the source of the Commodore 64's ROM, below comments that explain the routine.">

- **It works with the original ROMs as well.** The sources build to the same bytes, so they fit your own ROM files wherever those bytes match.
- **It never shows you the wrong source.** A line counts only while memory holds the bytes it was assembled to. When a program switches banks, or overwrites itself, the debugger follows.
- **Without source, you still get names.** The disassembly and the memory view use the labels of the ROM and the system.

## BASIC and machine code in one session

To see a machine's program, choose **Retrocore: Open BASIC Program**. To start from a file, put the name of its BASIC in the file name, such as `rows.applesoft.bas` or `maze.cbmbasic.bas`, and choose it in **Retrocore: Start Machine...**

BASIC has a thread of its own beside the processor's. You see the statement that is running, each GOSUB that led to it, the FOR loops in progress, and the variables and arrays, which you can change.

<img class="wide" src="images/app/vscode-basic.png" alt="VS Code stopped at line 130 of an Apple IIe BASIC program. The variables R, N and T are on the left, over a call stack with the processor in Applesoft's ROM and BASIC in a GOSUB from line 30. The machine's screen is on the right.">

Here an Apple IIe has stopped at line 130. The call stack has both: **BASIC**, in a GOSUB from line 30, and the **IIe CPU**, inside Applesoft's own `ExecuteStatement` in the ROM. Select either one to see its source.

- **Step Over** runs a statement. **Step Into** on a `CALL`, `SYS` or `USR` continues into the machine code.
- A breakpoint can have a condition in BASIC, such as `I>10 AND A$="Y"`.
- **Break when a value changes** works on a BASIC variable, even as BASIC moves it in memory.
- Edit the program while it is stopped or at the prompt, and save. It goes back into the machine as if you had typed it.

This works with the BASICs of the Apple II, TRS-80, Commodores, BBC Micro, Atari, Color Computer, Spectrum, ZX81, MSX, Amstrad CPC, TI-99/4A, Altair and Adam, each with its own rules. Apple Pascal has a thread as well, by source line, with its procedures and locals.

## Stop when the machine does something

| Stop when | Example | Set it |
| --- | --- | --- |
| Memory is read or written | Anything that touches `$D020`, from your program or the ROM | **Add Data Breakpoint at Address** |
| A Z80 or 8080 port is used | `port $FE` | A Watch expression, and **Break on Value Access** in its menu |
| Code runs in one memory bank | `aux:$0400`, and not main memory at the same address | **+** |
| The operating system is called | `sos OPEN` on an Apple III, `trap GetNextEvent` on a Macintosh, `gemdos Fopen` on an Atari ST, `tool NewWindow` on an Apple IIgs | **+** |
| The video beam gets to a place | `scanline 100:25` on an Apple II or III, even in the middle of an instruction | **+** |
| A BASIC error happens | Before the program's own error handler takes it, if you like | A checkbox |

All of this is in the **Breakpoints** view: select **+** at the top, and type the text from the example.

All but the BASIC errors take a condition and a hit count. The ones that you add with **+** can also write a line instead of stopping, and then you have a trace. This one is from a breakpoint on `sos`, which is every system call, as an Apple III starts a program:

```text
OPEN ".D1/SOS.INTERP" from $2077
READ ref 1, 61704 bytes from $209A
GET_DEV_NUM ".CONSOLE" from $84FA
```

[Breakpoints](../../../docs/Breakpoints.md) lists every kind, and the machines each works on.

## More than one processor

Some computers have several. On these, each is a thread with its own registers, call stack and source:

- the 6502 and the Z80 of an Apple II with a SoftCard
- the 8502 and the Z80 of a Commodore 128
- the Z80 and six 6801 controllers of a Coleco Adam, which run the keyboard, printer and drives
- the 6507 in each of an Atari's 810 and 1050 disk drives
- the 65C02 on Apple's 3.5-inch disk controller card, in an Apple II

On a TI-99/4A, GPL, the language that much of its ROM is written in, has a thread too. The processors in Commodore's disk drives run, but the debugger doesn't show them yet.

## Memory that knows the machine

- **Bank by bank.** Open main, auxiliary or a bank switched out of view. Looking never sets off a soft switch.
- **In the machine's own characters**, with inverse, flashing and graphics as its screen shows them.
- **With names and meanings.** Labels stand beside the bytes, and the inspector explains the address, such as *Text page 1, row 10, column 0*, and which instructions use it.
- **Compare** with the last stop, a snapshot or another bank. **Search** for bytes, text, a number or an instruction such as `STA $C0??`.
- **Find a value by how it changes**, such as a game's count of lives, and **freeze** it there.
- **Patch** by typing an instruction over the old one.
- **Name and comment** what you work out. The notes are kept, and the disassembler uses them to write you a source file.

[Memory views](../../../docs/Memory.md) covers these in full.

## What a line costs, and what it breaks

- **Cycles beside each line.** As you step, you see what the line's latest run took, and for a call, the whole routine.
- **Checked promises.** Write `;; Keeps: X, Y` above a routine. The editor warns where the code would break that, and the debugger writes to the Debug Console when a call comes back with one of them changed. To stop there, tick **Routine broke its Keeps: promise** in the Breakpoints view. Many of the ROM sources have these comments too, so you can see what a call leaves alone.
- **Macros unfold.** Step Over runs a whole macro, and Step Into goes through its lines, with a frame in the call stack for each level.

## When you don't have the source

The disassembler turns a part of memory, or an Apple II program from a DOS disk, into source that assembles back to the same bytes. It follows the code from its entry points, and uses the system's names for what it calls. For Apple Pascal there is a decompiler.

## From a script

The debugger is also a [debug adapter](../../../docs/DebugAdapter.md), so a script or another editor can start a machine, type on it, wait for text on the screen, and read its memory. `retrocore test` uses it to play a project's tests.

## Try it

[Get started in VS Code](vs-code.md) takes you from installing the extension to stepping into the Commodore 64's ROM.
