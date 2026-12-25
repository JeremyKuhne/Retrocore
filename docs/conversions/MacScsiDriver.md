# Apple's SCSI hard disk driver for the Macintosh: naming log

`src/Retrocore.Machines.Macintosh/Roms/ScsiDriver.asm` and the files it includes: version 7.3.5 of the driver that Apple's
formatting programs write on a Macintosh's hard disk (partition type `Apple_Driver43`, 1988-1995). The source has **the
whole driver**, all 9,392 bytes, in the maintained style, and assembles to it byte for byte
(`MacScsiDriverSourceTests`). The bytes are those that [MacIO](https://github.com/JeremyKuhne/MacIO) carries.

The driver runs at any address, so its addresses here are from its start.

| Module | What it has | Addresses |
| --- | --- | --- |
| `ScsiDriver.Header.asm` | The two entries, the driver's header, the way in for the Device Manager, and the icons | `$0000` to `$03D3` |
| `ScsiDriver.Start.asm` | Getting into the table of drivers | `$03D4` to `$0691` |
| `ScsiDriver.Opening.asm` | Reading the map of the partitions and making a drive of each | `$0692` to `$0E69` |
| `ScsiDriver.Transfers.asm` | Reads and writes | `$0E6A` to `$13E3` |
| `ScsiDriver.Calls.asm` | Control and status calls | `$13E4` to `$1935` |
| `ScsiDriver.OldManager.asm` | Commands by the original SCSI Manager | `$1936` to `$1BF3` |
| `ScsiDriver.BadBlocks.asm` | Blocks that go bad | `$1BF4` to `$1F77` |
| `ScsiDriver.CatalogFix.asm` | A correction for the ROM's File Manager | `$1F78` to `$21CB` |
| `ScsiDriver.Globals.asm` | Calls for the C routines, and the driver's globals | `$21CC` to `$24AF` |

`ScsiDriver.Definitions.asm` has what the system, the disk and the SCSI Managers define, and `ScsiDriver.Variables.asm`
the driver's own variables and numbers.

## Sources and citations

- **IMDEVICES**: the header of a driver, the SCSI Manager and the SCSI Manager 4.3 with their parameter blocks, and the
  map of the partitions.
- **INSIDEMAC2** to **INSIDEMAC5**: the Device Manager's calls, the queue of drives, and the volumes.
- [`PlusRom.asm`](MacPlusRom.md) and [`SeRom.asm`](MacSeRom.md), for what the correction of the File Manager changes.
- No listing of the driver is known, so the names of its routines and variables are the SDK's own. Some of the C
  library's routines have their names after them for a debugger (`c2pstr`, `_DATAINIT`, `uncompress_world`, `get_rl`,
  `relocate_world`, `ZEROBUFFER`), which the source keeps as data.

## How it was done

1. **Finding the code.** The two entries, the header and the table in `OpenDisk` gave the disassembler its entry points.
   What it didn't reach is data: icons, texts, tables and the names for a debugger.
2. **Reading and naming.** Each routine, its frame and its parameters, and each variable, from the code.
3. **Writing the source.** A script wrote it from the disassembly, the names and the comments, and compared its assembly
   with the driver. It is maintained by hand from here.
4. **Checking.** `MacScsiDriverSourceTests` starts a Macintosh Plus and an SE from a disk with the built driver.

## Decisions

- DRIVER-1. Most of the driver is from a C compiler. Each such routine has an enumeration of its frame from A6, and its
  `In:` gives the parameters where they are at the call. What the compiler does in a roundabout way stays as it is.
- DRIVER-2. The variables are offsets from A5 (`Global`), and a drive's (`DriveRecord`) from the drive's address.
- DRIVER-3. The driver's own entry in the map has settings that no document describes (`DriverSettings`): how to
  transfer, and on which computers without a wait for each byte. **Without them the driver refuses the disk**: a program
  that writes the driver has to write them too.
- DRIVER-4. Faults are documented where they are, not fixed:
  - a read or a write that doesn't wait in the queue isn't known as one (`ReadWriteFrame::IMMEDIATE`);
  - a partition of an unknown type with the file system's number $FFFE, which was to be left out, becomes a drive
    (`GetPartitionKind`);
  - what is left of a write of more than 65,535 blocks by the SCSI Manager 4.3 is read instead (`ContinueTransfer`);
  - a request for more than 32,767 blocks by the original SCSI Manager fails when a transfer mode is in use
    (`TransferOldWay`);
  - the block after a request's last one passes for one of the request's (`RepairBlock`);
  - a lack of memory for the globals isn't noticed (`MakeGlobals`).

## The correction of the File Manager

`InstallFix` changes the File Manager of the Macintosh Plus, SE, II, IIci and Portable. Its tables have places in those
ROMs, which the Plus's and SE's sources name:

| What | Plus | SE | In the ROMs' sources |
| --- | --- | --- | --- |
| `FindRecordPlaces` | `$6678` | `$813E` | `FindRecord` |
| `BadVolumePlaces` | `$3158` | `$4BA6` | `MountVolume::BadVolume` |
| `MountPlaces` | `$31E4` | `$4C64` | `CheckCatalog`, after its second call of `FindInCatalog` |
| `NextStepPlaces` | `$31FA` | `$4C7A` | `CheckCatalog`, after the catalog's division |
| `ExtentsPlaces` | `$3306` | `$4D86` | after the call of `FindTreeRecord` for the extents' file |

## Checks

- `MacScsiDriverSourceTests` pins the digest, and with `RETROCORE_MAC_DISKS` starts a Plus and an SE from a disk with two
  volumes, and the SE with several of the settings for the original SCSI Manager.
- `EveryRepositorySourceIsCleanInTheEditor` runs the editor's lint on it.
- What only the SCSI Manager 4.3 does is read, not run: no Macintosh here has it.
