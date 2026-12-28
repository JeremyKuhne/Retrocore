# Backlog: saving media back to images

What is left of the plan for saving the disks and tapes that machines change, recovering unsaved ones and keeping their
history. The rest is built: [Devices.md](../Devices.md#saving) has what saving promises, the recovery journal and the
[media history](../Devices.md#the-media-history), and the `retrocore-media-lifecycle` skill the rules for changing them.

- **The history's store.** Judge whether capped copies of whole images could replace the store of 4 KB chunks, also for
  large images such as 32 MB ProFiles.
- **Confirmations.** Simplify the rest of what Desktop and VS Code check around a confirmation, keeping the mount's
  generation and the save's hash. Insert and New Blank Image are done: both check the machine and the mount once, as
  they act.
- **Settings.** The seconds between checkpoints (`media.checkpointInterval`), whether stopping keeps changed media or
  discards it (`media.onSessionEnd`), and a `display` section that both hosts share for the monitor were planned in
  `settings.json`, and no code reads any of them.
- **The drives on VS Code's display panel.** A click on a drive that shows it in the Drives view, and how many disks
  were left changed once the session has ended.
- **An image changed outside Retrocore** that a save replaces is kept only as the save's one backup, not as a version in
  the history.
- **Differences by file.** The history compares by track, block or byte. The image explorer now reads the file systems
  that would let it compare by file.
- **Blank floppies in VS Code.** New Blank Image makes tapes, some hard disks and the Lisa's, Macintosh's and Alto's
  disks, but no floppy for the Apple II and III, the TRS-80s, the Color Computers and others, which Desktop's New Blank
  Disk makes formatted. Done when a blank 800K disk that ProDOS formatted in the machine saves as `.po`.
- **A `.d13` writer** for a 13-sector disk in the machine, which now saves only as WOZ. The
  [disk tools](../DiskImages.md) do make and change `.d13` images.
- **Measurements.** What checkpoints cost with four 32 MB ProFiles and two sessions at once: the pause (the goal is
  under 5 ms for a 32 MB ProFile with a few hundred blocks changed), throughput, memory and how late they are. The age
  of the last checkpoint while a Disk II writes, with `tools/Measure-CheckpointAge.mjs`; block devices, a Color
  Computer's floppy and a Model I's tape were measured, with no commit more than 30 seconds after the one before.

Desktop's own gaps are in [its backlog](Desktop.md).

## Write-through

Writing each block of a raw image straight to its file, as a choice for hard disks. Before it is offered, it needs:

- what happens to changes already in memory when it is turned on (saved first, or it is refused), and what the disk is
  compared with once it is turned off;
- the file held for the drive alone, so the same image can't be mounted elsewhere, and no warnings about the drive's own
  writes;
- a failed write shown to the machine as the drive's write error and to the person, with the disk marked saved only
  after a write succeeds;
- what a checkpoint, a backup and a version in the history mean when the image is the medium.
