---
title: For developers
nav: developers
theme: dev
summary: Write, debug and build software for these computers, from their BASIC down to the source of their ROMs.
---
New here? **[Get started in VS Code](vs-code.md)** goes from installing the extension to your own project in about fifteen minutes.

Retrocore has the assembler, the debugger and the machines in one place, both in VS Code and on the command line. It also has commented source for many of the machines' ROMs, so you can step from your program into the computer's own code. The guides below are on GitHub.

## Why debug here

- **The source doesn't stop at your program.** Step into the ROM, BASIC or the disk system and read it. Most of it is commented, more fully for some machines than for others.
- **BASIC, Pascal and machine code are in one session**, each with its own call stack and variables.
- **Breakpoints know the machine.** Stop on a memory bank, a port, an operating system call, a BASIC variable's change or a scan line, or log it and continue.
- **More than one processor.** Many machines that have several show each as a thread, such as a SoftCard's Z80, an Atari disk drive's 6507 or the controllers inside a Coleco Adam.
- **Each line shows its cycles**, and the debugger can say when a routine changes a register that it promised to keep.

**[Debugging with Retrocore](debugging.md)** has examples of these, and of the memory tools.

## Write

| To | Read |
| --- | --- |
| Learn the assembly language, for all its processors | [Native assembly](../../../docs/NativeAssembly.md) |
| Document routines so that the editor shows it | [Documentation comments](../../../docs/DocComments.md) |
| Use sources written for ca65, Merlin or MACRO-10 | [ca65](../../../docs/VSCode.md#ca65-and-single-object-ld65-support), [Merlin](../../../docs/VSCode.md#merlin-8pro-source), [MACRO-10](../../../docs/VSCode.md#macro-10-source-microsoft-basic). Outside a project, [choose the language](../../../docs/VSCode.md#select-the-assembly-language) for a `.s` file |
| Write and debug BASIC programs | [BASIC programs in VS Code](../../../docs/VSCode.md#basic-programs) |
| Write Apple Pascal | [Apple Pascal](../../../docs/Pascal.md) |
| Understand a warning from the assembler | [Static analysis](../../../docs/StaticAnalysis.md) |

## Debug

| To | Read |
| --- | --- |
| Start any machine from VS Code, with a program, disk or tape | [Starting a machine](../../../docs/VSCode.md#starting-a-machine) |
| Stop on an address, a condition, a memory write or a place on the screen | [Breakpoints](../../../docs/Breakpoints.md) |
| Look at memory and change it | [Memory views](../../../docs/Memory.md) |
| Use the real ROMs, other versions of them, or your own | [The ROM library](../../../docs/Roms.md) |
| Drive the debugger from a script or another editor | [Debug adapter automation](../../../docs/DebugAdapter.md) |

## Build and test

| To | Read |
| --- | --- |
| Build one program for several machines | [The Retrocore SDK](../../../docs/Sdk.md) |
| Install the `retrocore` command | [The command line](features.md#the-command-line) |
| Build on the command line or on GitHub | [Building](../../../docs/Sdk.md#building) |
| Test a program on the emulated machine | [Testing under emulation](../../../docs/Sdk.md#testing-under-emulation) |
| Change a ROM and try it in a machine | [Building a ROM](../../../docs/Roms.md#building-a-rom) |
| Read, write and convert disk images | [Disk images](../../../docs/DiskImages.md) |

## Find out about a machine

Each [machine's page](machines.md) ends with a link to its guide, which says what is emulated, its options and what its debugger shows. [Cycles and bus arbitration](../../../docs/MachineTiming.md) explains the timing, and the [bibliography](../../../docs/Bibliography.md) lists the documents it was built from.

## Work on Retrocore itself

Retrocore is open source, under the [MIT License](../../../LICENSE). [Development](../../../docs/Development.md) explains how to build it and run its tests. Report a problem or suggest something in [issues]({{repository}}/issues).

## Printer fonts

The letters of the printers of the time, such as the Epson MX-80, are also [fonts to install](printer-fonts/index.html) in Word and other programs.
