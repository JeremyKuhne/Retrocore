---
title: Disks and tapes
nav: disks
summary: Start a disk, put it in a drive, save what you change, go back to how it was, and look inside it.
---
Retrocore works with image files: copies of disks, tapes and cartridges, such as `.dsk`, `.woz`, `.d64`, `.adf`, `.tap` and `.rom`. [The guide to disk images](../../../docs/DiskImages.md) has every format, and what can be written to each.

Compressed files open as they are. In a `.zip`, a `.gz` (such as `game.dsk.gz`) or a ShrinkIt archive (`.shk`, `.sdk`, `.bxy`), Retrocore finds the image, and asks which one when there are several. The machine uses a copy of it, and the compressed file never changes. Extract a `.7z`, `.rar` or `.tar.gz` first.

## Where do I get software?

You should search for it, by the name of the program or of the computer. Consider [Bitsavers](https://bitsavers.org) and [Archive.org](https://archive.org), which are good places for manuals too.

## Start a disk or tape

Drop the file on Retrocore's window. Retrocore works out which machine it is for from the file system and the file's extension. It starts that machine with the file, and types any commands needed to load the program.

If a machine is already showing, Retrocore asks whether to put the file in one of its drives or start another machine with it.

If Retrocore chose the wrong model, select **Use Another Machine...** in the message at the bottom right. When a file suits several machines, Retrocore asks which to use.

## Put a disk in the current machine

**Drag the file to a drive at the left edge.** Floppy drives have an icon there, with the kind of disk it takes and its name, such as **S6,D1** on an Apple II or **8** on a Commodore 64. Drop the file on the icon, and it goes into that drive at once. A drive that can't take it refuses the drop.

A tape recorder has an icon when the machine has no floppy drive, or when a tape is in it. Other drives and slots, such as hard disks and cartridges, are in the machine's pane, under **Disks, Tapes and Cartridges**.

<img class="wide" src="images/app/drive.png" alt="Drive 8, opened from its icon at the left edge. It holds My programs.d64, with a dot after the name, and a row of buttons below it.">

There are two other ways:

- **Drop it anywhere else on the window.** Retrocore asks which drive to insert it in, or whether to start a new machine with it.
- **Select the drive's icon**, and use its buttons: **New Disk** <img class="icon" src="images/app/disk-new.png" alt="">, **Open File** <img class="icon" src="images/app/disk-open.png" alt=""> or **Open from Media Library**. **Eject** and **Write Protect** are in the same row. Right-click the icon for most of these without opening the pane.

The machine keeps running, as it did when you changed a real disk. The icon lights up while the drive is working, so let it finish first.

## Save what you changed

A machine writes to a copy of the disk in memory, not to your file. A dot after the disk's name says that the two differ.

- **Save** <img class="icon" src="images/app/disk-save.png" alt=""> in the drive's pane writes the disk to your file. If the disk came from a compressed file, that stays as it was, and **Save** keeps your changes in Retrocore's own copy.
- **Save Disk As...**, in the **...** menu while the machine is on, writes a new file and leaves yours as it was. Use it to get a disk out of a `.zip` with your changes.
- **When you stop the machine**, Retrocore offers **Discard** and **Save All**. If you choose neither, Retrocore keeps the changes for the next time.

## Go back to an earlier version

Retrocore keeps earlier versions of each disk and tape that a machine changes, from before and after you save. Select the drive's icon, and then **Show History** <img class="icon" src="images/app/history.png" alt="">, to see them and put one back in the drive.

<img class="wide" src="images/app/history-list.png" alt="The versions of My programs.d64, newest first, each with its time and what had changed.">

[Image history](image-history.md) shows how to restore a version, keep one for good, and set how much is kept.

## Look inside a disk

The image explorer lists the files on a disk or tape, and shows them: a BASIC program as its listing in colors, text, hex or disassembly. You can copy files between images or to your computer, edit them, and see which sectors each one uses. Select **Explore Files** <img class="icon" src="images/app/explore.png" alt=""> in the drive's pane.

<img class="wide" src="images/app/explorer.png" alt="The image explorer with the files of My programs.d64, and the listing of one of its BASIC programs in colors.">

[The image explorer](image-explorer.md) goes through what you can do with it.

## Use a new disk for your own programs

These steps are for the Commodore 64. Other machines are much the same, with their own commands for saving.

1. Choose a Commodore 64 in **New Machine**, but don't start it yet. Its pane is on the left. (If not, select <img class="icon" src="images/app/machine.png" alt="the icon of a computer"> at the left edge of the window.)
2. Select the plus beside **Expansions**, then **1541 disk drive**, and then **Device 8**. An Apple II has a button for this, **Add Disk Drives**.
3. Open the drive at the left edge of the window, and select **New Disk** <img class="icon" src="images/app/disk-new.png" alt="">. Give it a name and save it.
4. Start the machine, and type a program.
5. To save the program, type this, with any name you like:

   ```
   SAVE "MAZE",8
   ```

6. Open the drive, and select **Save** <img class="icon" src="images/app/disk-save.png" alt="">, and then **Save** again. Now the program is in the disk's file.
7. To get it back another day, type this, and then `RUN`:

   ```
   LOAD "MAZE",8
   ```

To keep the machine as it is now, with its drive and its disk, open the **...** menu in its pane, and select **Save as Machine...** If the machine is on, select **Stop and Save**. Give it a name. When it asks about the disk, select **Leave Where They Are**, which
keeps using the file that you made.

## Keep your disks in a library

When you have many, a library shows them by name, with pictures and instructions if you add them, and finds the ones for the machine that you are using.

1. Select the media library <img class="icon" src="images/app/media-library.png" alt=""> at the left edge of the window.
2. Select **Add Library...**, the folder with a plus beside **Libraries**. Choose **Folder**, and then the folder your files are in. Retrocore asks what the folder is: **Archive** keeps your files as they are.

Your files stay where they are. [The guide to libraries](../../../docs/Libraries.md) covers them in full.

Something doesn't work? [Tell us]({{repository}}/issues).
