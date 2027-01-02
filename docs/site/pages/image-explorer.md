---
title: The image explorer
nav: disks
summary: See the files on a disk or tape, copy them, edit them, and look at every sector.
---
The image explorer opens a disk, tape or hard drive image as a window of files. It reads the formats of the machines themselves, such as Apple DOS and ProDOS, Commodore DOS, CP/M, MS-DOS and the Macintosh's, and no machine has to be running.

## Open an image

- **From a drive:** select its icon at the left edge of the window, and then **Explore Files** <img class="icon" src="images/app/explore.png" alt="">. You see the disk as the machine has it now, with what it has written since you saved.
- **From the media library:** choose **Explore Files** in an image's menu.
- **With the explorer open:** drop an image on it, or select **Open**. Each image has a tab.

<img class="wide" src="images/app/explorer.png" alt="The image explorer with the files of My programs.d64, and the listing of one of its BASIC programs in colors.">

## Read a file

Select a file, and open **Preview** under the list (Shift+F3). Retrocore picks the best way to show it. To choose another, use the list above the preview:

- **Source**, a BASIC program as its listing, in colors.
- **Text**, in the character set of the machine.
- **Disassembly**, for a program in machine language.
- **Hex**, for anything.

The search box looks through the file, and **All Files** through every file on the image, BASIC listings included.

## Copy files

- **To your computer:** drag them out of the window, or select **Extract...**
- **From your computer:** drag them in, or select **Add Files...**
- **To another image:** press F9 for a second pane, open the other image in it, and drag the files over or press F5. F6 moves them.

<img class="wide" src="images/app/explorer-two.png" alt="The image explorer with two panes, and a different disk in each.">

When the two systems store text or BASIC differently, Retrocore offers to convert it.

## Change a file

Type in the preview. A text file is edited as text, a BASIC program as its listing, and anything else as hex. Right-click a file to rename it (F2), delete it (F8), duplicate it or lock it.

**Nothing is written until you save** with Ctrl+S (Command+S on a Mac). A dot marks an image with changes, and Undo takes them back one at a time. For a disk in a machine's drive, saving puts it in that drive, and you then [save it to your file](disks-and-tapes.md#save-what-you-changed) from there.

An image in a `.gz` is compressed again when you save. An image in a `.zip` is read-only, so use **Convert...** to make a copy that you can change.

## See the sectors

**Sectors** (Ctrl+F3) is a map of the whole disk, with the files that own each part of it. Select a file to see where it lies, or a sector to see and change its bytes.

<img class="wide" src="images/app/explorer-sectors.png" alt="The map of a 1541 disk's sectors, with the ones in use marked.">

## Work on the whole image

**New** makes an empty disk or tape, ready for its system. The rest is in the **...** menu of each pane, for the images it applies to:

| To | Select |
| --- | --- |
| Write the image in another format, and see first what that format would lose | **Convert...** |
| Find damage, and repair what can be repaired | **Check for Damage...** |
| Get back files that were deleted | **Recover Deleted Files...** |
| See what differs between two images | **Compare With...** |
| Add, resize or format a hard disk's partitions | **Partitions...** |

[The guide to disk images](../../../docs/DiskImages.md#the-image-explorer) covers the explorer in full, and how to do the same with the `retrocore` command. Back to [Disks and tapes](disks-and-tapes.md).
