---
title: Set up a machine
nav: machines
summary: Add cards, drives and printers, change the memory and the display, and keep what you set up.
---
A new machine starts as a typical one of its kind. You can then add what people added to theirs, or change what it was sold with. This page is about Retrocore Desktop, and [VS Code](#in-vs-code) has the same choices.

## Choose the model

**New Machine** <img class="icon" src="images/app/new-machine.png" alt=""> in the Machine Library lists the machines by maker. Models that differ in their processor or ROM, such as the original and the enhanced Apple IIe, are buttons beside each other, and the description of the one you select is at the bottom.

## Open the machine's pane

Select the computer <img class="icon" src="images/app/machine.png" alt=""> at the top left of the window. The pane has the machine's drives, what has been added to it, and what it was built with.

**Stop the machine first.** As with the real one, most changes need it off. While it runs, what you can't change is dim or plain text.

## Add cards, drives and printers

Select **+** beside **Expansions**. The list shows what this machine accepts. If there is a choice of slot or kind, Retrocore then asks which.

<img class="wide" src="images/app/expansions.png" alt="An Apple IIe's pane with a Mockingboard in slot 4, a Z80 SoftCard in slot 5 and a Disk II controller in slot 6. Beside it is the list that the plus opens, with more cards to add.">

A card's own switches are checkboxes below it. To take something out, point at it and select the trash can.

Some of what you can add:

| Machine | What you can add |
| --- | --- |
| **Apple II, IIgs** | Disk II and 3.5-inch drives, ProFile and SCSI hard disks, a Mockingboard, a mouse, a Z80 SoftCard for CP/M (the system that business programs ran on before DOS), serial and printer cards |
| **Commodore 64, 128, VIC-20 and PET** | More drives, such as a 1541, 1571, 1581 or 4040, and memory expansions for all but the PET |
| **IBM PC, XT, AT and Tandy 1000** | An Ad Lib card and a MIDI card for a Roland MT-32, and on the XT and the Tandy a hard disk card |
| **TRS-80 and Color Computer** | The Model I's Expansion Interface, and disk drives |
| **Atari 8-bit, BBC Micro, Amstrad and MSX** | Disk drives, and the MSX's FM sound |
| **ZX Spectrum** | Sinclair's Interface 1 with its Microdrives, on all but the +2A and +3 |
| **TI-99/4A** | The expansion box's memory, disk, RS232 and p-code cards, and the Speech Synthesizer |
| **Macintosh** | A second drive, a printer and LocalTalk |
| **ColecoVision** | The Super Game Module |

Most of them take [a printer](printing.md) too.

Here an Apple II, II Plus or IIe has no disk drives at first, because with one it would wait for a disk. **Add Disk Drives**, in its pane, puts in the usual two.

## Change the memory, the display and more

**Built In** lists the machine's own settings. They depend on the machine: memory, the display adapter, PAL or NTSC, the kind of drives, or a KoalaPad instead of the joysticks. Each choice's tip explains it.

<img class="pane" src="images/app/built-in.png" alt="An IBM PC's Built In settings: 640 KB of memory, a CGA display adapter and its version, two diskette drives, the serial port and MIDI out.">

## Choose the ROMs

You can leave these alone. Retrocore has ROMs for a machine unless [its page](machines.md) says otherwise, so this is for when you want your own. To add a folder of ROM files, select the gear icon, **Open ROM Library...**, and then the plus beside **Where ROMs Come From**. An Apple IIe, a VIC-20, a Commodore 64 or 128 and an IBM PC, PC XT or PC AT also have **ROMs** in their pane, to choose another revision, or a file for any one chip. [The ROM library](../../../docs/Roms.md)

## Speed, sound and picture

These are at the bottom right of the window, and you can change them while the machine runs: how fast it goes, the volume, what kind of monitor shows the picture, and which keys and joysticks it has.

## Keep the machine

A dot after the machine's name means that you haven't saved it yet. Retrocore keeps the last ten unsaved machines, under **Recent**.

Open the **...** menu at the top of the pane, and select **Save as Machine...** to keep it for good. It gets a name, and a folder of its own, in **Retrocore** in your Documents, with the machine and, if you like, copies of its disks. From then on its cards, settings and disks are as you left them each time you open it.

- **Keep several of the same model**: an Apple IIe for games with a Mockingboard, and another for CP/M with a SoftCard.
- **Star** the ones you use most, to have them under **Starred** in the Machine Library.
- **Copy the folder** to another computer, and the machine goes along.

[What is in a machine's folder](../../../docs/MachineFiles.md)

## In VS Code

Retrocore's icon in the activity bar opens the **Machine** view, which shows the machine while it is off too. **Add Card** on a free slot puts one in, and **Settings** is where you change the memory, the display and so on. The **Machines** view lists the machines you saved, the same ones as in the app.

A project can also set its machines up in its files, so that everyone who opens it gets the same. [Start a machine in VS Code](../../../docs/VSCode.md#starting-a-machine)

Back to [Machines](machines.md).
