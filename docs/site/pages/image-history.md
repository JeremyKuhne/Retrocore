---
title: Image history
nav: disks
summary: See the earlier versions of a disk or tape, and put one back.
---
Retrocore keeps earlier versions of the disks and tapes that your machines change. If a program overwrites a file, a game saves over a good position, or you save something you didn't mean to, you can go back.

It is on from the start, and there is nothing to set up. The versions are in Retrocore's own folder, so nothing is added beside your files.

## Go back to a version

1. Select the drive's icon at the left edge of the window.
2. Select **Show History** <img class="icon" src="images/app/history.png" alt="">. The newest version is at the top. Each has its time, why it was kept, and how it differs from the one before.

   <img class="wide" src="images/app/history-list.png" alt="The versions of My programs.d64, newest first, each with its time and what had changed.">

3. Choose a version, and then **Restore to Drive**.

   <img class="wide" src="images/app/history-actions.png" alt="What can be done with a version: Restore to Drive, Pin and Delete.">

The machine now has that version in its drive. **Your file hasn't changed.** Save the disk <img class="icon" src="images/app/disk-save.png" alt=""> if you want the old version in it, or select **Undo** in the message to go back to what was in the drive.

Restoring loses nothing, because Retrocore also keeps the disk you replace as a version. Most programs won't notice that the disk has changed, so restart the program, or list the directory again.

## When versions are kept

- When you put the disk in a drive, and when the machine ejects it.
- While the machine is changing it, every 30 seconds.
- When the machine stops, and each time you save.
- Before you restore a version, discard changes, or go back to your file with **Revert to Image**.
- When the image explorer changes the file.

A new disk has no history until you have saved it to a file. The history belongs to the file's name and folder, so **Save Disk As...** starts a new one.

## How long they stay

Retrocore thins out the older ones as it goes:

| From | It keeps |
| --- | --- |
| The last hour | Every version |
| The last day | The newest of each hour |
| The last month | The newest of each day |
| Before that | The newest of each week |

If all of the versions together take more than 1 GB, the oldest go first. The newest version of each disk always stays, and so does the newest one that matches your file.

**Pin** a version to keep it for good, such as a disk just after you set it up. **Delete** removes a version you don't need.

To change the size, or to turn history off, select the gear icon, and look for **History** and **History size**, from 256 MB to 8 GB.

## In VS Code

The **Drives** view has the same history for the machine that you are debugging. The clock at its top turns history on or off, and the gear sets its size.

[The guide to Retrocore Desktop](../../../docs/Desktop.md) has the details. Back to [Disks and tapes](disks-and-tapes.md).
