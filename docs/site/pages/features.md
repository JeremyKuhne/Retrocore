---
title: What Retrocore can do
nav: features
summary: What you can do in the app, in VS Code and on the command line.
---
Retrocore is free and open source, and comes in three parts that run the same machines. Install the ones you want.

Some of it you would expect from an emulator. Some you may not: a page printed by an old word processor can become a Word document, earlier versions of your disks are kept for you, and the debugger can step from your program into the commented source of the computer's ROM.

| Part | What it is for |
| --- | --- |
| **[Retrocore Desktop](#retrocore-desktop)** | An app for using the machines: games, programs, old disks and typing in BASIC |
| **[The VS Code extension](#the-vs-code-extension)** | Writing and debugging software for them, with the machine in a tab beside your code |
| **[The `retrocore` command](#the-command-line)** | Building, testing and disk work on the command line or on GitHub |

The app and VS Code have the same [machines and printers](#in-both-the-app-and-vs-code), and much the same tools for disks.

## In both the app and VS Code

### Machines

- **Dozens of computers**, from the Apple-1 to the Macintosh Classic: the Apple, Atari, Commodore, Sinclair, Amstrad, Acorn, Tandy, Texas Instruments and MSX families, early IBM PCs, CP/M machines, and a Xerox Alto. [See them all](machines.md).
- **Emulated cycle by cycle.** Programs that depend on exact timing, such as ones that change the picture while it is drawn, see the timing they were written for. [How the timing works](../../../docs/MachineTiming.md)
- **The hardware people added.** Memory cards, disk controllers, a Z80 SoftCard, an 80-column card, hard disks, Mockingboard and Ad Lib sound, a Roland MT-32, a KoalaPad, a mouse. [Set up a machine](set-up-a-machine.md)
- **Your ROM files, or ours.** A machine can start from your own ROM files, or from ones that Retrocore builds from documented source. Each guide says what the built ones leave out.
- **Your keyboard, mouse and game controllers** stand in for the machine's own, and a panel shows which key is which.
- **BASIC in an editor.** Open the [program in the machine's memory](../../../docs/Desktop.md#the-basic-program) with colors, completion and error checks, and put your changes back. A line typed on the machine shows up there too.
- **Faster when you want it.** Run at 2, 4 or 8 times the speed, or as fast as your computer can. Disks and tapes load at full speed by themselves.
- **Each machine can be a file of its own**, with its cards, settings and disks. Save it, star it, or keep several of the same model set up in different ways. [Machine files](../../../docs/MachineFiles.md)

### Disks, tapes and cartridges

- **Many formats**: each machine's usual disk, tape and hard drive files, the ones that keep copy protection, such as WOZ, MOOF, G64, STX and IPF, and raw recordings of real disks from Applesauce, KryoFlux and SuperCard Pro. Compressed files open as they are. [Every format](../../../docs/DiskImages.md)
- **Your files stay as they are** until you save. If Retrocore or the computer stops before that, the changes are there the next time.
- **[Image history](image-history.md)** keeps earlier versions of each disk and tape, so you can go back to one from an hour or a month ago.
- **See the files on a disk, tape or hard drive**, BASIC listings included. Copy, edit, convert, compare and repair them, recover deleted files, and see or change every sector. In the app this is [the image explorer](image-explorer.md), and in VS Code the **Disk Images** view.
- **Libraries** list your disks by title, with the machine each one starts on, and its manuals, notes and pictures. Packs put a library in one `.zip` to share or keep. [Libraries](../../../docs/Libraries.md)

### Printers

What a program prints can leave the old computer. **Save the pages as:**

- **A PDF** that looks like the paper, dot for dot, with text you can search and copy.
- **A Word document** to edit, with the bold, italic and underlined words, the paragraphs and the printer's own letters.
- **Plain text**, or the characters just as the computer sent them.

You can save the same pages in all of these, even after they have printed. [Printing](printing.md)

<img class="wide" src="images/app/printed.png" alt="A printed page in the dots of an Epson FX-80, with a wide heading, bold, italic and underlined words, a table, and a line of small print.">

There are **sixteen printers**, among them Epson's MX-80 and FX-80, Apple's ImageWriters, Commodore's MPS-801, Okidata's Microlines and the Sinclair ZX Printer, each with its own characters and control codes.

## Retrocore Desktop

The app also has:

- **Drop a file on the window.** Retrocore works out which machine it is for, starts it and types the commands to load it. Drop it on a drive's icon to put it in that drive. [Disks and tapes](disks-and-tapes.md)
- **The picture as it was, or as you like it.** The shape of a monitor of the time, sharp whole pixels, or as large as fits. Scan lines, a color tube's mask, phosphors that fade, green or amber screens, and an LCD for the portables. [The picture](../../../docs/Desktop.md#the-picture)
- **Two disk images side by side**, to copy files between them, or to and from the disk of a running machine.
- **Watch the paper** as a page prints, line by line, at the printer's real speed or at once.
- **A media library window**, to add titles, pictures and details. It can sort a folder of images into titles by itself, and tell you which are missing, changed or there twice.
- **Go To** (Ctrl+Shift+P) finds any machine, title or disk by name.
- **Launchers.** Retrocore adds itself to [ES-DE](../../../docs/Desktop.md#games-started-from-a-launcher), and each game keeps its own machine and saved positions.

<img class="wide" src="images/app/explorer.png" alt="The image explorer with the files of a Commodore disk, and the listing of one of its BASIC programs in colors.">

[Get started with the app](get-started.md)

## The VS Code extension

Everything here is in the extension, and you don't need the app for it.

### Debug

The debugger sees the whole machine, not only your program. [Debugging with Retrocore](debugging.md) goes through these with examples.

<img class="wide" src="images/app/vscode-rom.png" alt="VS Code stopped in the source of the Commodore 64's ROM, with comments that explain the routine.">

- **Step from your program into the ROM**, the BASIC or the operating system, and read its source with comments.
- **Debug BASIC by statement**, with its variables, loops and GOSUBs, in the same session as the machine code it calls. Apple Pascal too.
- **Stop when the machine does something**: reads or writes memory or a port, changes a BASIC variable, makes an operating system call, or draws a given scan line.
- **Debug more than one processor** in a machine, such as the Z80 on a SoftCard, the 6507 in each Atari disk drive, or the six controllers inside a Coleco Adam.
- **Look into memory bank by bank**, search it, compare it, freeze it, patch it with typed instructions, and see it in the machine's own characters.
- **See what each line cost** in cycles, beside the line.
- **Be told when a routine breaks its promise**, by changing a register that its comment says it keeps.

### Write

- **Assembly for nine families of processors**: the 6502 and its successors, 65C816, 6800 and 6801, 6809, 8080, Z80, 8086, 68000 and TMS 9900. Retrocore's own syntax reads the same on all of them. [Native assembly](../../../docs/NativeAssembly.md)
- **Sources written for ca65, Merlin and MACRO-10**, in their own syntax. A first line such as `; retrocore: dialect=ca65` says which. ca65 sources link as one object, and Merlin's can be for the 6502 and 65C02. [What is supported](../../../docs/VSCode.md#ca65-and-single-object-ld65-support)
- **Errors as you type**, completion, go to definition, find all references, and hovers that give an instruction's flags, cycles and bytes.
- **The ROMs are part of your project.** Search for `COUT` or `CHROUT` and read what it does, which registers it uses, and the code itself.
- **Static analysis** finds branches that are never taken, code that is never reached, and registers a routine changes without saying so. [Static analysis](../../../docs/StaticAnalysis.md)
- **BASIC in VS Code**, for more than a dozen machines' own dialects, with checks, completion and renumbering. You can leave out line numbers and use labels.

### Build and run projects

- **One project, several machines.** Name the targets, and Retrocore builds each one's disk, tape or program, and stops you from putting code in memory the machine uses. [The Retrocore SDK](../../../docs/Sdk.md)
- **Templates** for the 6502, Z80, 6809, 8088 and TMS 9900, from **New Project...**
- **Your own version of a ROM.** Change a routine, start the machine with it, and step through your change. The app's ROM library can then share it as a patch, a built ROM or source. [The ROM library](../../../docs/Roms.md)

[Get started in VS Code](vs-code.md)

## The command line

The `retrocore` command does the work below without opening a window, on your computer or on GitHub. It needs the [.NET 11 SDK](https://dotnet.microsoft.com/download/dotnet/11.0), and installs with:

```text
dotnet tool install --global KlutzyNinja.Retrocore
```

A project made with **New Project...** or `retrocore new` names its own version instead. In its folder, run `dotnet tool restore` once, and then `dotnet retrocore build --all`.

- **Build** a project for all its machines, and **create** new ones, with a workflow that builds and tests them on GitHub. [Building](../../../docs/Sdk.md#building)
- **Tests that play on the machine.** Write what to type and what the screen should then say, and `retrocore test` runs it without a window. [Testing under emulation](../../../docs/Sdk.md#testing-under-emulation)
- **Turn printer output into a PDF, Word document or text**, from a file of what a program sent. [Printing](printing.md#on-the-command-line)
- **Work with disk images**: list, copy, convert, compare and repair, for any format that the app reads. [Disk images](../../../docs/DiskImages.md)
- **From bytes back to source.** The disassembler writes source that assembles to the same bytes. It takes Apple II programs straight from a DOS disk, and names the ROM, BASIC and DOS routines they call. Apple Pascal programs decompile to Pascal. [Apple Pascal](../../../docs/Pascal.md)
- **Scripts can drive the debugger** through the same protocol as VS Code: type, wait for text on the screen, and read the screen or memory. [Debug adapter automation](../../../docs/DebugAdapter.md)

## The source

Retrocore has documented source for most of the machines' ROMs, BASICs and disk controllers, and for operating systems such as Apple DOS and SOS. What a source covers builds to the same bytes as the original, and tests check that. The debugger, the editor and your own projects all use it.

The printers' letters are also [fonts to install](printer-fonts/index.html) in other programs.
