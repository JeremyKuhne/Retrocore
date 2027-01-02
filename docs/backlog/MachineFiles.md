# Backlog: machine files, data folders and libraries

What is left of the plan for keeping machines in files that VS Code and Retrocore Desktop share. The rest is built:
[MachineFiles.md](../MachineFiles.md) has the files, [Devices.md](../Devices.md#libraries) what machines do with them
and [Libraries.md](../Libraries.md) the libraries.

- **ROM libraries.** Libraries of ROM dumps (`"kind": "roms"` in `library.retrocore`; a data folder's would be `ROMs\`),
  with each dump found by its SHA-256. A machine that needs a dump would look in them before `RETROCORE_CACHE`, and a
  launch's explicit paths would still win. Done when a machine whose dumps are only in a ROM library, under other names,
  starts with them. The Apple IIe, the VIC-20, the Commodore 64 and 128 and their disk drives, and the IBM PC, PC XT and PC AT do so from folders, with
  [the ROM library](../Roms.md). For the others, Retrocore Desktop searches those folders by the files' names, and VS Code doesn't look in them.
- **Whole-machine snapshots**: the processor, memory and devices, in a `Snapshots\` folder beside the machine file. One
  could name versions in the [media history](../Devices.md#the-media-history) rather than copy the disks.
- **A copied machine keeps its id.** The plan was to give the copy a new one the first time Retrocore sees both. Now the
  two share a recovery journal and the history of their built disks: while one runs, the other keeps no journal.
- **OneDrive's conflict copies** of a machine file (`name-PC.machine.retrocore`) were to be marked as conflicts. They
  are listed as machines like any other.
- **A machine file changed on disk while it is open** was to be read again, or reported when the open machine changed
  too. The hosts read it again only as they write it, and nothing watches it.
- **Not in the editor tests:** offering a machine file's journal after a crash, the stop notice's Save as Machine...,
  and Save as Machine... of a launch configuration.
- **The cache in the scripts.** The scripts in `tools\` each work out `RETROCORE_CACHE`'s default themselves, where the
  hosts and tests take it from `RetrocorePlaces`.
