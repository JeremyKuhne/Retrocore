---
title: Get started in VS Code
nav: developers
theme: dev
summary: Write a small program, stop inside it, and step on into the computer's ROM.
---
The Retrocore extension turns VS Code into an editor, assembler and debugger for these computers, with the machine itself in a tab beside your code. This page takes you from nothing to your own project in about fifteen minutes. You don't need the Retrocore app.

## Install

1. Install [VS Code](https://code.visualstudio.com/), version 1.140 or later.
2. <a class="get" href="{{extension}}">Get the Retrocore extension</a>

   Or open **Extensions** in VS Code, search for `Retrocore`, and install the one by KlutzyNinja.
3. Retrocore runs on .NET 11. If you don't have it, the extension says so the first time and offers to install it.

## Write a program

1. Make an empty folder, and open it with **File** and **Open Folder...**. VS Code asks whether you trust the folder's authors. That's you, so say yes.
2. In **Explorer**, add a file named `hello.asm` and paste this into it. It is for the 6502, the kind of processor in the Commodore 64.

   ```asm
   .cpu Mos6502

   CHROUT = $FFD2          ; prints the character in A
   READY  = $A002          ; points to BASIC's READY prompt

   .org $C000

   Start:
           ldx #0
   Next:   lda Message,x
           beq Done
           jsr CHROUT
           inx
           bne Next
   Done:   jmp (READY)

   Message:
           .byte "HELLO FROM 1982", 13, 0
   ```

3. Save the file.

If it has no colors, select the language at the bottom right of the window, and choose **Retrocore Assembly**.

## Start it on a Commodore 64

1. Press **Ctrl+Shift+P** (Command+Shift+P on a Mac), type `start machine`, and choose **Retrocore: Start Machine...**
2. Type `commodore 64`, and choose **Commodore 64**.
3. Choose **hello.asm**, and then **Start**.

   <img class="wide" src="images/app/vscode-start.png" alt="The last of the three choices, over the source file. Start, for Commodore 64 and hello.asm, is first.">

The Commodore 64 opens beside your file. After a few seconds it is at its READY prompt, your program is in its memory, and the debugger has stopped on the first instruction.

<img class="wide" src="images/app/vscode-stopped.png" alt="hello.asm with the line ldx #0 marked, and the Commodore 64's screen beside it.">

Next time, **Retrocore: Start Last Machine** does all of this at once.

## Step into the ROM

1. Press **F10** three times. Each press runs one line, and the mark moves to `jsr CHROUT`.
2. Press **F11** (Step Into). `CHROUT` is not in your file. It is in the Commodore 64's own ROM, and that is where you are now: in its source, with comments.

   <img class="wide" src="images/app/vscode-rom.png" alt="Kernal.JumpTable.asm with the line jmp (CharacterOutVector) marked, below comments that explain the routine.">

3. Press **F11** two more times to follow the character further in. Hover over a name to see what it is, or press F12 to go to it.
4. Press **Shift+F11** (Step Out) to return to your program.
5. Press **F5** to let it run. The screen shows **HELLO FROM 1982**, and then BASIC's **READY.** The machine is yours to type on.

To stop somewhere else, click to the left of a line number, which sets a breakpoint. **Run and Debug** on the left shows the registers and the calls so far. **Shift+F5** turns the machine off, and **Retrocore: Start Last Machine** starts it again with the file as it is now.

## Or in BASIC

1. Add a file named `maze.cbmbasic.bas`. The middle of its name says which BASIC it is for, and `.applesoft.bas`, `.level2.bas` and `.spectrum.bas` are some of the others.

   ```text
   10 PRINT CHR$(205.5+RND(1));
   20 GOTO 10
   ```

2. Choose **Retrocore: Start Machine...**, **Commodore 64**, the file, and **Start**. It stops at the first statement.
3. Press **F10** to run a statement at a time, and **F5** to let it run.

The guide lists [all of the BASICs](../../../docs/VSCode.md#basic-files), and explains how to leave out the line numbers.

## Make a project

One file is enough to try something. A project builds a program for several machines, in VS Code, on the command line or on GitHub.

1. Press **Ctrl+Shift+P**, and choose **Retrocore: New Project...**
2. Choose a processor. **6502** covers the Apple II, the Commodores, the BBC Micro and more.
3. Tick the machines to build for. One of each family is ticked already. Select **OK**.
4. Type a name, such as `greeting`, and choose the folder to put the project in. Don't use `hello`, because the Apple II's disk already has a program with that name.
5. Select **Open** in the message that says it was created.
6. The bottom of the window shows the project's name and the machine it will start, such as `greeting · apple1-wozmon`. Click that, and choose **c64-basic**.
7. Open `src/main.s`, click in it, and press **F5**. Retrocore builds the program, starts the machine and stops where your program begins.
8. Press **F5** again. The program prints its greeting.

To run the same program on another machine, press **Shift+F5** to turn this one off, click the name at the bottom again, choose a machine, and press F5.

`retrocore.json` lists the machines and source files, and the project's `README.md` says how to build and test it on the command line.

## Where to go from here

- [Debugging with Retrocore](debugging.md) shows what else the debugger can do, from BASIC variables to scan lines.
- [For developers](developers.md) lists the guides by what you want to do.
- [Machines](machines.md) shows every computer, and what each of them needs to start.
- The [assembly language](../../../docs/NativeAssembly.md) and [the SDK](../../../docs/Sdk.md) each have a reference.

Something doesn't work? [Tell us]({{repository}}/issues).
