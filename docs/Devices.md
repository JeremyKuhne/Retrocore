# Devices

Each machine lists the devices installed in it, such as its floppy and tape drives, with what they are and
what they are doing. The debugger sends that list to VS Code, whose **Machine** and **Drives** views show it while a
Retrocore session runs and take media actions from it, and **Retrocore Desktop** drives the same model directly.

## The object model

The model is in [`Retrocore.Core`](../src/Retrocore.Core/Machines/Devices), so every machine shares it.
`IMachine.Devices` lists a machine's devices in the order its documentation does. Every property reads state
without side effects, so a debugger can show it at any time, even mid-instruction.

| Type | What it is |
| --- | --- |
| `IDevice` | Any device: its `Id` (stable for the machine's configuration, such as `disk0`), `Kind`, `Info`, `Media` and `Activity`. |
| `DeviceInfo` | What the device is, which does not change while the machine runs: `Name`, the `ShortName` its machine's commands use (such as `S6,D1` or `8`), `Description`, `Controller`, a floppy drive's `FloppySize`, the image `Formats` the host can insert, the `Operations` it allows (insert, eject, record, write protect, save, for a tape deck, keys pressed on its tape, and for a drive that serves one, a host folder as its medium), and its `Tracks` and `Sides`. |
| `MediaState` | The media in it: the host's `Label` for it (such as the image's path), its `Format`, whether it is `WriteProtected`, and whether the machine has `Changed` it since it was inserted. |
| `DeviceActivity` | `Idle`, `Seeking`, `Reading` or `Writing`. |
| `IDiskDrive` | A floppy drive. Its `Head` gives the motor, whether the controller has selected it, the track (with a fraction for a drive that steps in quarter tracks), the side, and the sector the controller is working on. |
| `ITapeDrive` | A tape drive. Its `Transport` gives the motor, the mode (stopped, playing or recording), and the bytes played or recorded and the tape's length. |
| `IBlockStorage` | Storage addressed by block, with its `BlockCount` and the `LastBlock` the machine read or wrote. |
| `IOutputDevice` | A printer or serial port, whose bytes go to a file the host names: what it holds, `Held`, sent while there was no file to take it, and the bytes `Written` to the file it has. Its `Media` is that file, null without one. |
| `ParallelPort` | A computer's Centronics port. Its `Device` is the output device of what is at the cable's end: until the host calls `Connect` with an `IParallelPrinter`, one that is always ready and keeps the characters as they come. The machine calls `Strobe` with a character and reads the printer's `Lines`: busy, acknowledge, out of paper, selected and fault. Programs wait for a printer that is busy. A `SerialPrinterInterface` puts one on a serial port, with 2K of characters waiting in it. |
| `PrinterPaper` | A dot matrix printer's paper, whose sheets (`PrintedSheet`) keep the head's strikes until they are torn off. `PaperFormat` says how large a sheet is and how fine the grid that its dots are drawn on, and `PrinterJob` keeps what the printer was sent and makes its sheets into a PDF, a Word document or text (`IPrintJob`, `Documents`); its `Watch` gives the sheets as they are printed on, which a `SheetPicture` draws. |
| `ISerialInput` | The far end of a serial port's line, which the host sends into: the characters `Pending`, a `Refusal` when the port cannot take any as it is set up, `Send` and `Clear`. An `OutputDevice` serial port the host can send into has one as its `Input`, whose `Refusal` says when the port, as set up, can take none (the Color Computer's serial I/O port always has one, refused on a printer's cable); `SerialSender` is the shared one, which paces characters at the port's rate. |

Inserting media belongs to the concrete devices, since the image formats are the machine's own:
`FloppyDrive.Insert(FloppyDisk, label, format)`, `Trs80CassetteDrive.Play` and `Record`, and
`Apple2FloppyDrive.Insert(WozDisk, label, format)`. `OutputDevice.Attach(stream, label, format)` gives a printer or
serial port the file it sends to, first writing what it holds.

Device lists describe the current hardware; an earlier list remains a snapshot of device references, not live
topology. Apple II drive wrappers stay with their Disk II controller. Slot 6 reuses its controller and wrappers
when reinstalled; other slots get new ones, and the wrapper cache does not keep unreferenced removed cards alive.
Removing a Disk II card ejects its caller-owned media without saving or acknowledging changes. Hosts must use the
media guard before removal; enumeration itself never saves, ejects, discards or transfers Undo.

CoCo lists the cassette followed by the current `CocoBus.DiskController`'s four drives, or just the cassette when
that reference is null. Replacing the reference changes bus routing and enumeration, not the outgoing controller's
mounted media or retained Undo. Core callers must retain and handle that controller's unsaved media. Runtime CoCo
controller replacement is not a debug/desktop hardware action; a host feature for it would need an explicit
save/retention/recovery policy, not implicit discard or transfer to similarly named drives. Mount generations,
not device ids alone, distinguish a pending media confirmation from a new controller's mount.

### The machines' devices

| Machine | Device | Id | Notes |
| --- | --- | --- | --- |
| Apple-1, Model I/III/4, Model 100/Tandy 102, CoCo, BBC Micro, Atari, Altair, IMSAI, MSX, ZX Spectrum, ZX81, Jupiter Ace, Amstrad CPC, IBM PC and PCjr | Cassette | `cassette` | Plays and records tape images in the machine's format (`.wav` on the Apple-1, `.wav` on the Model 100, which also plays a `.ba`, `.do` or `.co` file as the ROM saves it and saves a tape's file as one, `.cas` on the TRS-80s, `.cas` or a `.wav` recording on the Atari 410, `.cas` or a `.wav` recording on the CoCo, which plays it through the cassette input's comparator, `.uef` on the BBC Micro, `.tap` on the Altair 88-ACR and the IMSAI's MIO, `.cas` or a `.wav` recording on the MSX, `.tzx`, `.tap` or a `.wav` recording on the ZX Spectrum, whose tape starts when a program listens, `.tzx`, `.p`, `.p81` or a `.wav` recording on the ZX81 and `.tzx`, `.o` or `.wav` on the ZX80, and `.tap`, `.tzx` or `.wav` on the Jupiter Ace, which do the same, `.cdt`, `.tzx` or a `.wav` recording on the Amstrad CPC, a `.wav` recording on the IBM PC and PCjr). The Atari 410 has deck controls and independent write-protect toggling; on the others a playing tape shows as write-protected. A recording is a changed tape, saved like a disk (below). |
| Adam | Data Pack drives | `dataPack1`, `dataPack2` | Present with MAME's `adam_ddp` set, or with the SDK's build (`roms: sdk`, or no folder named and no whole set in the cache). Takes `.ddp` images (256 blocks of 1K), laid on the tape's two tracks as flux; the drive's 6801 firmware reads and records them. Supports insert, eject, a lock (the drive records nothing on a locked pack; the image doesn't keep it), and saving a changed pack to its image or as another `.ddp`, its changed blocks named. The drive moves the tape at 20 or 80 inches a second as its firmware selects; the host's tape speed setting applies while a pack moves. |
| Adam | Disk drive | `disk0` | Present with MAME's `adam_fdc` set, or with the SDK's build: the first disk drive (DS1, ADAMnet device 4), its own 6801 and WD2793 on ADAMnet. Takes 160K or 320K `.dsk` images (40 tracks of eight 512-byte sectors a side), IMD, DMK or HFE, and reads [flux captures](DiskImages.md#flux-captures); reads side 0 only, so a 320K image's second side is kept but not read. Supports insert, eject, write protect, and saving a changed disk to its image or as another `.dsk`, IMD, DMK or HFE. EOS boots it at power-on. |
| Adam | Disk drive | `disk1` | Present with MAME's `adam_fdc` set, or with the SDK's build, as in MAME's Adam: the second disk drive (DS2, ADAMnet device 5), the same as the first with its own 6801 and WD2793. Takes the same images and supports the same actions; EOS boots a disk in it when the first drive is empty. |
| Adam | Printer | `printer` | Present with MAME's `adam_prn` set, or with the SDK's build: the daisy wheel printer, ADAMnet device 2, its own 6801 running its firmware against a model of the wheel, carriage, platen and hammer. What it types goes to the file **Record** names as text, each character as it is typed: before it, a carriage return and line feed for each line the paper has moved on, a carriage return when it is at or left of the last character's column, and spaces to its column. With no file it is held, as on the other printers. |
| PET, VIC-20, C64 | Datasette | `cassette1`, `cassette2` (PET); `cassette` (VIC-20 and C64) | Plays `.tap`, `.wav`, `.prg`, and `.t64` tapes with deck keys (PLAY, RECORD, STOP, rewind); recordings save as `.tap` or `.wav`. A `.prg` is a tape input, not a save format. |
| Model I, III, 4, II, CoCo, Dragon, Altair, IMSAI, BBC Micro, Kaypro II and 4 | Floppy drives | `disk0`-`disk3` (`disk0`-`disk1` on BBC Micro and Kaypros) | Present when the machine's disk controller is fitted. Supports write-protect toggling and saving changed disks to their image or as supported formats (`.jv3`/`.dmk`/`.imd`/`.dsk`/`.jv1`/`.hfe` on the Model I, III, 4, and 4P; `.imd`/`.dmk`/`.jv3`/`.hfe` on the Model II family; a TRS-80 disk read from a Teledisk image or a flux capture saves only as another format; `.dsk`/`.jvc`/`.vdk`/`.dmk`/`.hfe` on CoCo and Dragon; `.dsk` on Altair; `.dsk`/`.imd`/`.dmk`/`.hfe` on IMSAI; `.ssd`/`.dsd`/`.hfe` on BBC Micro; `.img`/`.imd`/`.dmk`/`.hfe` on Kaypros, with an inserted `.dsk` also saving in place). On the Model I, drive 3 is single-sided since its select line is the other drives' side select. |
| Altair | North Star drives | `northStar1`-`northStar3` | Shugart SA-400 5.25-inch drives, present in place of MITS's with `diskController: "northStar"` or a launch whose first disk is an `.nsi` image ([Altair8800.md](Altair8800.md#north-stars-disks)). Take and save `.nsi` images of single-density disks, with write protection. |
| PET | Dual drives (4040, 2040) | `disk8-0`, `disk8-1` ... `disk15-1` | Two mechanisms per IEEE-488 unit (devices 8-15). Both take `.d64`, `.d67`, and `.g64` images and [flux captures](DiskImages.md#flux-captures); changed disks save back to their image, unless that is a capture, or as `.g64` / `.d64` (4040) / `.d67` (2040). |
| VIC-20, C64 | Serial-bus drives (1540, 1541, 1581) | `disk8`-`disk11` | The VIC-20 takes 1540s or 1541s; the C64 takes 1541s and 1581s. A 1581 takes `.d81`, `.imd`, `.dmk` and `.hfe` images and flux captures, and saves all but the captures; the others take and save `.d64` and `.g64`, and take [`.nib` and `.nbz`](DiskImages.md#1541-nib-and-nbz-images) and [flux captures](DiskImages.md#flux-captures), not DOS 1's `.d67`. A disk goes in a drive at one of the device numbers 8-11. |
| C128 | Serial-bus drives (1571, 1541, 1581) | `disk8`-`disk11` | As the C64's, and the 1571 takes and saves `.d71` and `.g71` too. It also takes [other machines' MFM disks](C128.md#debugging), as `.imd`, `.dmk`, `.td0`, `.img`, `.ima`, `.hfe` or a flux capture, and while one is in it saves as `.dmk`, `.imd`, `.img`, `.ima` or `.hfe`. |
| Atari | Disk drives (810, 1050 or SIO) | `d1`-`d4` | Up to four serial-bus drives, running the 810's or 1050's firmware at the hardware level or answering SIO commands directly; reads and saves `.atr` and `.xfd` images, and reads `.atx` ones, of copy-protected disks, and [flux captures](DiskImages.md#flux-captures). |
| Apple II | Drive 1-2 | `disk1`, `disk2` (slot 6); `slotNdisk1`, `slotNdisk2` (other slots) | Present for each installed Disk II card: slot 6 from `dos`, `diskController: "diskII"`, or, with no `diskController`, `diskBootRom` or a floppy `diskImage`, and any free slot via **Add Card**. Its ROMs are the SDK's 16- or 13-sector builds ([DiskII.md](DiskII.md)), or dumps given for slot 6 as `diskBootRom` and `diskSequencerRom`. Takes WOZ images, and DOS-order (`.dsk`, `.do`), ProDOS-order (`.po`) or 13-sector (`.d13`) sector images converted to WOZ, and [`.nib`](DiskImages.md#apple-nib-images) images and [flux captures](DiskImages.md#flux-captures), which save only as another format; only a 13-sector card reads a `.d13`, which saves back as one or as a `.woz`: the 16-sector images hold none of its sectors. A disk loads with its lock as the [default lock](#the-default-lock) says (a WOZ keeps its own; a sector image keeps none and loads unlocked, unless its file is read-only); the machine writes it in memory. The head reads while the motor turns and writes in the card's write mode; the track counts quarter tracks. |
| Apple III | Built-in and external drives | `disk1`-`disk4` | Built-in `.D1` and three external Disk III 5¼-inch drives (`.D2`-`.D4`), taking WOZ, DOS-order, ProDOS-order and `.nib` images and [flux captures](DiskImages.md#flux-captures) with write protection and saving as on the Apple II. |
| Apple II | 3.5 drive 1-2 | `disk35d1`, `disk35d2` | Present while the 3.5 disk controller, of either kind (`disk35Mode`), is in a slot (`disk35`, or **Add Card**). SuperDrives: 400K and 800K Apple disks and 720K and 1440K MFM disks, from `.po`, `.2mg`, `.hdv`, `.img` and 3.5-inch `.dsk` images; write protection can be changed, and a changed disk saves to its image (a 2MG keeps its header, comment and creator data, and its locked flag is the lock) or as `.po`, `.2mg`, `.hdv` or `.img`. The `simple` controller's head is where the last block was, its track, side and sector by the disk's layout, and a block shows as reading or writing for a thirtieth of a second; the `hardware` one's is the mechanism's own track and side, and it shows as reading while its disk turns. A program's CONTROL eject takes the disk out. |
| Apple II, Apple IIgs, Apple III | ProFile (slot N) | `slotNprofile` | Apple's ProFile hard disk on a ProFile card (`proFiles`, or **Add Card**). Takes ProDOS-order images (`.po`, `.hdv`, or a `.2mg` or [`.chd`](DiskImages.md#chd-images) of them) of up to 65535 blocks, which the machine can write unless locked; inserting, ejecting, locking and saving (to its image, unless that is a `.chd`, or as `.po`, `.hdv` or `.2mg`) are allowed. A ProFile has no write-protect tab, so a write to a locked image fails as a failed write does: an I/O error to ProDOS and SOS, which cannot be told why. A block it reads or writes shows as reading or writing for a thirtieth of a second. |
| Apple II, Apple IIgs | SCSI disk 6-0 (slot N) | `slotNscsi6`-`slotNscsi0` | The hard disks on an Apple II SCSI Card (`scsiCards`, or **Add Card**), named by their SCSI IDs: two places, or as many as the card's `disks` has. Takes raw images of a whole disk's 512-byte blocks (`.hda`, `.img`, `.hdv`, `.po`), saved to their images, or [`.chd`](DiskImages.md#chd-images) ones, which are only read; its blanks are 20 MB or a whole number of megabytes. The card's firmware looks for disks as the machine starts ([Apple2.md](Apple2.md)). |
| Apple II, Apple IIgs | Serial port (slot N) | `slotNserial` | A Super Serial Card (`superSerialCards`, or **Add Card**): what its 6551 sends at its programmed rate, to a file, a `.txt` one with bit 7 of each character clear or a `.bin` one with the bytes as sent. It takes what the host **sends** ([Apple2.md](Apple2.md)). |
| Apple II, Apple IIgs | ImageWriter or ImageWriter II (slot N) | `slotNprinter` | One of Apple's dot matrix printers on a Super Serial Card. **Record** names the same files as an Epson's ([Printers.md](Printers.md), [Apple2.md](Apple2.md)). |
| Apple II, Apple IIgs | Printer (slot N), or the printer's name | `slotNprinter` | A Grappler+ (`grapplerCards`, or **Add Card**): with one of [the printers](Printers.md) that have a parallel port on it, the pages; without one, everything it prints, to a file, a `.txt` one with bit 7 of each character clear or a `.bin` one with the bytes as sent, which pictures need ([Apple2.md](Apple2.md)). |
| Apple II | Retrocore Block Controller | `blockController` | Retrocore's own ProDOS block device card, which a launch installs in slot 7 with a `.po`, `.hdv`, `.2mg` or `.chd` `diskImage` (unless `diskController: "diskII"`, or `diskBootRom` with no `diskController`, asks for the Disk II), or empty with `diskController: "blockController"` and no `diskImage` or `dos`. Its disk can be inserted (`.po`, `.hdv`, `.2mg` or `.chd`, up to 65535 blocks) and ejected while the machine runs, and loads with its lock as the [default lock](#the-default-lock) says; the machine writes it in memory and it saves (to its image, unless that is a `.chd`, or as `.po`, `.hdv` or `.2mg`). The lock refuses writes at once (ProDOS's write-protected error, $2B), and the slot ROM's capability byte follows it at once. An empty slot answers $2F, device off-line, and a boot from it goes on with the startup scan ([Apple2.md](Apple2.md)). A block command shows as reading or writing for a thirtieth of a second. |
| Model I (with the Expansion Interface), II, 12, 16, III, 4, 4P, Kaypro II and 4, Model 100/Tandy 102, BBC Micro Model B, Atari, MSX, ZX Spectrum +2A and +3, Amstrad CPC, IBM PC, PC XT, PC AT, 286 clone and PCjr, Tandy 1000 and 1000 SX, IMSAI and Altair (with `linePrinter`) | Printer | `printer` | The parallel printer port, on the Atari an 850 Interface Module's ([Atari800.md](Atari800.md)): without a printer on it, the bytes the machine prints go to the file **Record** names (`.txt` or `.prn`), as they come. With no file they are held, none dropped, and go into the next file named first; only the Amstrad CPC prints none until then, as its port reads busy ([AmstradCpc.md](AmstradCpc.md#printing)). A reset leaves them; ejecting closes the file. |
| Atari | Serial ports | `serial1`-`serial4` | With the launch's `serialPorts`, what the 850 Interface Module's `R1:` to `R4:` send, to a file as the printer's are (`.txt` or `.bin`); each takes what the host **sends**, at the rate the program set, while the program has concurrent input active on it. See [Atari800.md](Atari800.md). |
| Model II, Kaypro II and 4 | Serial ports | `serialA`, `serialB` (Model II); `serial` (Kaypro, channel A) | What the SIO's channels send, to a file as the printer's are (`.txt` or `.bin`). The Kaypro's channel B is its keyboard, not a port. The Kaypro's port takes what the host **sends**, at the rate and format the program set, while its receiver is on; the Model II's receive nothing yet. See [Kaypro.md](Kaypro.md#the-machine). |
| Model 100/Tandy 102 | Portable Disk Drive | `tpdd` | A TPDD with a `.pdd1` disk or a TPDD-2 with a `.pdd2`, on the RS-232 connector while it holds one, or a folder on the host served as a TPDD's disk with **Insert Folder**. A disk saves in its own model's format, is journalled and can be undone; a folder takes the machine's writes as they come. See [Trs80Model100.md](Trs80Model100.md#the-disk-drive). |
| Model 100/Tandy 102 | RS-232 port | `serial` | What the IM6402 UART sends on the RS-232 connector at the rate and format the ROM set, to a file as the printer's are (`.txt` or `.bin`); it takes what the host **sends**, at that rate, through RST 6.5; see [Trs80Model100.md](Trs80Model100.md#the-serial-port-and-printer). |
| Apple IIgs | 3.5-inch drives | `disk35d1`, `disk35d2` | The disk port's Apple 3.5 Drives, slot 5: 400K and 800K disks as `.po`, `.2mg`, `.hdv`, `.img`, `.dsk` and `.woz` images, with write protection, and [flux captures](DiskImages.md#flux-captures), which save only as another format, and saving as on the Apple II. A disk that the machine ejects is kept to be saved. |
| Apple IIc Plus | 3.5-inch drives | `disk35d1`-`disk35d3` | The built-in drive, and up to two external Apple 3.5 Drives, as many as the launch's `disk35Images` has places for after the first. They take what the Apple IIgs's do. |
| Apple IIc Plus | 5.25-inch drives | `disk525d1`, `disk525d2` | Two external drives, slot 6, taking what the Apple IIgs's do. |
| Apple IIc, Apple IIc Plus, Apple IIgs | UniDisk 3.5 N | `unidisk1`-`unidisk4` (4 on the IIgs alone) | The launch's `uniDisks` on the disk port: 400K or 800K disks as `.po`, `.2mg`, `.hdv`, `.img` or `.dsk` images, with write protection and saving as on the Apple II. A disk that the machine ejects is kept to be saved. |
| Apple IIgs | 3.5 controller's drives | `slotNdisk35d1`, `slotNdisk35d2` | Present for each 3.5 controller with Apple's firmware, which **Add Card** puts in a slot. SuperDrives, as on the Apple II. |
| Apple IIgs | 5.25-inch drives | `disk525d1`, `disk525d2` | The disk port's Apple 5.25 Drives, slot 6, taking the Apple II's `.dsk`, `.do`, `.po`, `.woz` and `.nib` disks and [flux captures](DiskImages.md#flux-captures). |
| Apple IIgs | Disk II cards' drives | `disk1`, `disk2` (slot 6); `slotNdisk1`, `slotNdisk2` (other slots) | As on the Apple II, for each Disk II card that **Add Card** puts in a slot, besides the disk port's drives. |
| Apple IIgs | Retrocore Block Controller | `blockController` | As on the Apple II, in slot 7, for a `diskImage` larger than a floppy disk, or for one of any size or none with `diskController: "blockController"`. |
| Apple IIgs | Serial ports | `serial1`, `serial2` | What the printer port and the modem port send, at the rate and format their registers set, to a file as the printer's are (`.txt` or `.bin`); each takes what the host **sends**. See [AppleIIgs.md](AppleIIgs.md). |
| Lisa | Floppy and ProFile | `floppy`, `profile` | The Sony drive takes DiskCopy 4.2 `.image` or `.dc42` disks; the ProFile takes raw `.image` blocks or DiskCopy `.dc42` images. Both save to their images; [flux captures](DiskImages.md#flux-captures) of floppies are only read ([Lisa.md](Lisa.md)). |
| Lisa | Serial ports | `serialA`, `serialB` | What the Z8530's channels send, at the rate and format their registers set, to a file as the printer's are (`.txt` or `.bin`); each takes what the host **sends**, at the rate its transmitter is set to, while its receiver is on; see [Lisa.md](Lisa.md). |
| Atari ST | Floppy drives | `disk0`, `disk1` | Drives A and B: `.st` and `.msa` images, on the Mega STE high-density ones too, `.stx` images of protected disks, and DMK, IMD and [HFE](DiskImages.md#hfe-images), saved to their images, and `.ipf` images of protected disks and [flux captures](DiskImages.md#flux-captures), which are only read ([AtariST.md](AtariST.md)). |
| MSX | Floppy drives | `disk0`, `disk1` | Drives A and B, or the FS-A1WX's or FS-A1ST's A alone, present with the launch's `disks` or `diskController`, and always on the NMS 8250, the FS-A1WX and the FS-A1ST unless `diskController` is `false`: `.dsk`, IMD, DMK and [HFE](DiskImages.md#hfe-images) images of 180K to 720K disks, saved to their images, and [flux captures](DiskImages.md#flux-captures), which are only read ([Msx.md](Msx.md#disks)). |
| ZX Spectrum +3 | Floppy drives | `disk0`, `disk1` | Drives A and B: [`.dsk`](DiskImages.md#cpc-and-spectrum-3-dsk-images), IMD, DMK and [HFE](DiskImages.md#hfe-images) images of 3-inch disks, saved to their images, and `.ipf` images and [flux captures](DiskImages.md#flux-captures), which are only read ([Spectrum.md](Spectrum.md#disks)). |
| ZX Spectrum 16K, 48K, 128 and +2 | Microdrives | `microdrive1` to `microdrive8` | With the launch's `interface1`, `microdrives` or a `printer` on the ZX Interface 1: the ZX Interface 1's drives, two or as many as `microdrives` names. Take `.mdr` images of cartridges, saved to their images, and blank ones, which the ROM's `FORMAT` formats ([Spectrum.md](Spectrum.md#microdrives)). |
| ZX Spectrum 16K, 48K, 128 and +2 | Serial port | `serial` | With the ZX Interface 1: what its RS-232 port sends, at the launch's `serialBaud`, to a file as the printer's are (`.txt` or `.bin`); without a `printer` it takes what the host **sends** ([Spectrum.md](Spectrum.md#the-serial-port)). |
| Amstrad CPC | Floppy drives | `disk0`, `disk1` | Drives A and B, which the 464 has with `diskInterface` or a disk: [`.dsk`](DiskImages.md#cpc-and-spectrum-3-dsk-images), IMD, DMK and [HFE](DiskImages.md#hfe-images) images of 3-inch disks, saved to their images, and `.ipf` images and [flux captures](DiskImages.md#flux-captures), which are only read ([AmstradCpc.md](AmstradCpc.md#disks)). |
| IBM PC, PC XT | Diskette drives | `disk0`-`disk3` | Drives A to D, as many as the launch's `floppyDrives` says: `.img`, `.ima`, IMD, Teledisk, DMK and [HFE](DiskImages.md#hfe-images) images of 160K to 360K disks, and in a 720K drive of 720K ones, saved to their images but for Teledisk's, and [flux captures](DiskImages.md#flux-captures), which are only read ([IbmPc.md](IbmPc.md#disks)). |
| IBM PC XT | Fixed disks | `hd0`, `hd1` | With the launch's `hardDisks` or `hardDiskCard`: two places on IBM's Fixed Disk Adapter, with the PC AT's images ([IbmPc.md](IbmPc.md#hard-disks)). |
| IBM PC AT, 286 clone | Diskette drives | `disk0`, `disk1` | Drives A and B, or A alone, as the launch's `floppyDrives` says: the IBM PC's images, and those of 1.2 MB disks in a 1.2 MB drive. A 286 clone can have 3½-inch drives, for 720K and 1.44 MB disks ([IbmPcAt.md](IbmPcAt.md#disks)). |
| IBM PC AT, 286 clone | Fixed disks | `hd0`, `hd1` | Two places, on a 286 clone with Retrocore's BIOS for disks of any size: raw `.img` or `.hda` images of 512-byte blocks, saved to their images, or [`.chd`](DiskImages.md#chd-images), saved as another ([IbmPcAt.md](IbmPcAt.md#disks)). |
| IBM PC, PC XT, PC AT, 286 clone | Serial port | `serial` | COM1, IBM's Asynchronous Communications Adapter: what its INS8250 sends, at the rate and format its registers set, to a file as the printer's are (`.txt` or `.bin`); it takes what the host **sends** ([IbmPc.md](IbmPc.md#the-serial-port)). Not with `serialPort` `mouse`, which puts a mouse there. |
| IBM PC, PC XT, PC AT, 286 clone, Tandy 1000, 1000 SX | MIDI OUT | `midi` | With the launch's `midiCard`: what Roland's MPU-401 sends, to a `.bin` file ([Mpu401.md](Mpu401.md)). What it sends while there is no file is lost, not held. |
| IBM PCjr | Diskette drive | `disk0` | One, unless the launch's `floppyDrives` is `none`, with the IBM PC's images ([Pcjr.md](Pcjr.md#disks)). |
| IBM PCjr | Cartridge slots | `cartridge`, `cartridge2` | The left and the right slot: a `.rom` or `.bin` image of up to 64 KB; a change resets the machine ([Pcjr.md](Pcjr.md#cartridges)). |
| IBM PCjr | Serial port | `serial` | The board's own INS8250, as the IBM PC's COM1 is, with no mouse. |
| Tandy 1000, 1000 SX | Floppy drives | `disk0`, `disk1` | Drives A and B, or A alone, as the launch's `floppyDrives` says: `.img`, `.ima`, IMD, Teledisk, DMK and [HFE](DiskImages.md#hfe-images) images of 160K to 720K disks, saved to their images but for Teledisk's, and [flux captures](DiskImages.md#flux-captures), which are only read ([Tandy1000.md](Tandy1000.md#disks)). |
| Tandy 1000, 1000 SX | Fixed disks | `hd0`, `hd1` | With the launch's `hardDisks` or `hardDiskCard`: two places on Western Digital's card, with the PC AT's images ([Tandy1000.md](Tandy1000.md#hard-disks)). |
| Tandy 1000, 1000 SX | Serial port | `serial` | COM1, Tandy's RS-232 board, as the IBM PC's is, with `serialPort` too ([Tandy1000.md](Tandy1000.md#the-serial-port)). |
| Atari ST, Mega ST, STacy, STE, Mega STE | Cartridge port | `cartridge` | A `.bin`, `.img` or `.rom` image of up to 128 KB; a change asks for a reset ([CartridgeSlots.md](CartridgeSlots.md)). |
| MSX (CX5M) | MIDI ports | `midi` | What the FM unit sends, to a file; MIDI IN takes what the host **sends** ([Msx.md](Msx.md#the-cx5ms-music)). |
| Atari ST | Printer, serial and MIDI ports | `printer`, `serial`, `midi` | What each port sends, to a file, but for a printer port with the launch's `printer`; the serial port and MIDI IN take what the host **sends**. |
| Atari Mega STE | Two more serial ports | `modem2`, `serial2` | What the Z8530's channels send, as the `serial` port's; each takes what the host **sends**. |
| Atari ST, Mega ST, STacy, STE, Mega STE | Hard disks | `acsi0`-`acsi7` | One place, or as many as the launch's `hardDisks` has: raw `.img` or `.hda` images of 512-byte blocks, saved to their images, or [`.chd`](DiskImages.md#chd-images), saved as another ([AtariST.md](AtariST.md#hard-disks)). |
| Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD, Classic | Floppy drives | `disk1`-`disk3` | The internal drive, 400K on the 128K and 512K, 1.4 MB on the SE FDHD and the Classic and 800K on the others, and, when they are there, the external one, `disk2`, and the SEs' second internal one, `disk3`, take DiskCopy 4.2 `.dc42` or `.image` disks, raw `.img` or `.dsk` ones or `.moof` ones, and save to their images, and [flux captures](DiskImages.md#flux-captures), which are only read ([Macintosh.md](Macintosh.md)). |
| Macintosh Plus, SE, SE FDHD, Classic | SCSI hard disks | `scsi0`-`scsi6` | One place, or as many as the launch's `hardDisks` has: raw `.img` or `.hda` images of 512-byte blocks, saved to their images, or [`.chd`](DiskImages.md#chd-images), saved as another ([Macintosh.md](Macintosh.md)). |
| Macintosh 512K, 512K enhanced, Plus, SE, SE FDHD, Classic | Hard Disk 20s | `hd20-0`-`hd20-3` | One place on the external drive port, or as many as the launch's `hd20Disks` has, up to two on the SEs and the Classic: raw `.img` or `.hda` images of 512-byte blocks, saved to their images, or [`.chd`](DiskImages.md#chd-images), saved as another ([Macintosh.md](Macintosh.md#hard-disk-20)). |
| Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD, Classic | Serial ports | `serialA`, `serialB` | The modem and printer ports, on the Z8530's channels A and B, as the Lisa's are; what a port sends goes out while the program has RTS on, and a printer on the printer port gets it in the file's place ([Macintosh.md](Macintosh.md)). |
| Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD, Classic; Apple IIgs | ImageWriter or ImageWriter II | `printer` | With the launch's `printer`: Apple's dot matrix printer on the printer port, whose own device then gets nothing. **Record** names the same files as an Epson's ([Printers.md](Printers.md), [Macintosh.md](Macintosh.md#printing)). |
| Models I (with the Expansion Interface), II, 12, 16, III, 4, 4P and 100, Kaypro II and 4, Dragon, Atari and Atari ST, BBC Micro Model B, IMSAI, Altair, MSX, ZX Spectrum +2A and +3, Amstrad CPC, IBM PC, PC XT, PC AT, 286 clone and PCjr, Tandy 1000 and 1000 SX; CoCo, Apple IIgs, TI-99/4A, ZX Spectrum 16K, 48K, 128 and +2 with the ZX Interface 1 | Epson MX-80, FX-80, JX-80 or FX-850, Star Gemini-10X, Okidata Microline 80, 82A or 83A, Centronics 779, or Radio Shack DMP-100 | `printer` | With the launch's `printer`: the printer in the parallel port's place, or on the serial port, whose own device then gets nothing. **Record** names a `.pdf`, `.docx` or `.txt` file, which has everything printed so far once it is saved, and every sheet after it comes out, or a `.prn` file for the characters ([Printers.md](Printers.md)). |
| VIC-20, C64, C128 | Commodore MPS-801, MPS-802 or MPS-803 | `printer` | With the launch's `printer`: the printer on the serial bus, as device 4 or its `printerUnit`. It takes files as Epson's do ([Printers.md](Printers.md)). |
| VIC-20, C64, C128 | RS-232 interface | `rs232` | With the launch's `userPort` `rs232`: what the user port sends bit by bit, read at the launch's `serialBaud`, to a file as the printer's are (`.txt` or `.bin`); it takes what the host **sends** ([C64.md](C64.md#debugging)). |
| ZX81, ZX80, Timex Sinclair 1000 and 1500, ZX Spectrum 16K, 48K, 128 and +2 | Sinclair ZX Printer | `printer` | With the launch's `printer` `zxprinter`: the printer on the expansion port. **Record** names a `.pdf` file, or a `.prn` one for the rows of dots ([Printers.md](Printers.md#the-zx-printer)). |
| Xerox Alto | Diablo drives | `disk0`, `disk1` | Packs of the Model 31 (`.dsk`) or 44 (`.dsk44`), both drives the same model, saved to their images. |
| Xerox Alto | Trident drives | `trident0`-`trident7` | With the launch's `tridentDrives` or `hardDisks`: packs of the T-80 (`.dsk80`, 76 MB) or T-300 (`.dsk300`, 289 MB), saved to their images. A blank one has no format until the Alto's `TRIEX` or `TFU` writes it. |
| Xerox Alto | Dover printer | `printer` | With the launch's `doverPrinter`: the Orbit, Xerox's image generator, and a Dover laser printer on it. **Record** names a `.pdf` file, which has every sheet so far after each one comes out. Xerox's `Orbit` prints text files, and `Spruce` Press files, with the fonts on a Trident pack. |
| CoCo | Serial I/O, RS-232 Pak | `serial`; `rs232` (with `rs232Pak`, or in a `multiPak` slot) | What the serial I/O port sends bit by bit on PIA 1's PA1, read at the launch's `serialBaud` (600 by default, as `PRINT #-2` starts), and what the RS-232 Pak's 6551 sends at its programmed rate, to a file as the printer's are (`.txt` or `.bin`). Both take what the host **sends**: text or a file, into PB0 on a line's cable (`serialCable` `line`) at `serialBaud`, or into the 6551 at its rate; see [Coco.md](Coco.md#serial-ports). |
| Dragon | Printer | `printer` | What the Centronics port gets, to a file as the printers' are ([Dragon.md](Dragon.md)). |
| Dragon 64, Tano Dragon 64, Dragon 200, Dragon 200-E | Serial port | `serial` | What the 6551 sends at its programmed rate, to a file as the printer's are (`.txt` or `.bin`). It takes what the host **sends**, text or a file, while the program has DTR on ([Dragon.md](Dragon.md)). |

Cartridges are ROM inputs, whose image is never written back. The CoCo's and Dragon's cartridge ports, the
ColecoVision's, the MSX's, the ZX Spectrum's and the PCjr's slots and the Atari ST's port take a change of ROM while the machine runs, which mostly
asks for a reset, or on the PCjr makes one ([CartridgeSlots.md](CartridgeSlots.md) has the rules). The VIC-20's and C64's expansion ports, the
8-bit Atari's slots, and the Adam's and the TI-99/4A's are filled at launch only. Where a format names unsupported
cartridge hardware it is refused, and cartridges with volatile RAM or other runtime state remain launch-only, except the
MSX's, whose banks start again when they go in. That state, except a TI-99/4A or MSX cartridge's battery-backed RAM
(`cartridgeRam` and `cartridge2Ram`), is not written back, journalled or offered Undo; flash is not saved either. CoCo
disk-controller and RS-232 paks are hardware, not ROM-only cartridges.

## Media speed

The display offers **Tape speed** and **Disk speed** for the kinds of drives installed. Each has three choices:

- **Normal** runs every guest cycle at the selected machine speed.
- **Fast** runs every guest cycle but unthrottles the whole machine while the media is active.
- **Skip** omits supported transfers. Other operations run at Fast speed without changing your selection.

Unspecified tape and disk speeds both default to Fast, independently.

On a 286 clone with Retrocore's own BIOS, Fast and Skip also turn on [the disk
shortcut](IbmPcAt.md#the-286-clone), with which the BIOS's disk calls take fewer guest cycles. Normal turns it off.

On the Altair, disk activity for pacing expires one revolution after the last disk controller access, unless a write is
still running. A loaded head alone does not keep the host unthrottled.
On the BBC, CoCo and TRS-80 cassettes, stopping the tape restores pacing even if the motor relay remains on.

With a printer or a serial port that can send files, Desktop's **Print / Serial** speed offers **Normal** (the default)
or **Fast**. Set `printSpeed` to `normal` or `fast` in a machine file or debug launch. Fast unthrottles the machine
while the printer works or a host serial send is making progress, with a short grace period between bursts. A
stalled serial send returns to the selected machine speed. Fast does not change the printer's mechanism or the
serial baud rate. `printerSpeed: full` is separate and changes printer timing.

Skip supports project `LOAD` on cassette 1 and interactive `LOAD` on either cassette of a PET 4032 with BASIC 4
(graphics or business keyboard) or a PET 2001 with BASIC 2. Skip assumes the model's own ROMs; it checks the machine's
state at the ROM's tape entry but not the ROM bytes. No disk unit or tape in the other cassette may be connected. The
mounted tape must match the complete canonical single-program tape, with the program starting at `$0401`; a
synthesized `.prg`, a single-program `.t64` and an unmodified canonical `.tap` are examples. The ROM reads the header
and selects the file first; Skip checks both copies and takes the program from the mounted tape, then lets the ROM
finish `LOAD`. Named and unnamed direct-mode loads qualify; a `LOAD` run from a program uses the ROM. While the ROM
reads the header of a tape that qualifies, and nothing above keeps the load on the ROM, the tape is not reported as
falling back. That is a prediction: the transfer's boundary also checks the processor's and the tape chips' interrupt
state, which the ROM sets as the header ends. If it refuses there, the fallback is reported once the data starts to
play. Other tapes, VERIFY and saves fall back to Fast. Writes and saves still run all guest
cycles.

Skip preserves the program, load status, tape head and continuation, but not the skipped guest time, timer or tape
phase, intermediate interrupts, writes or debugger stops. A debugger breakpoint at the transfer boundary stops
before Skip, and one at its destination stops afterward; breakpoints inside the skipped interval do not fire.
Instruction stepping, data watchpoints, frozen-memory debugging and `retro/runUntil` automation execute the ROM
instead.
Pending keyboard input, including a queued Desktop paste, or any held key at the transfer boundary also leaves the
load to the ROM.
Fast PET project tape boots still run the firmware through the full tape load and keep its guest-cycle timing.
For unthrottled but cycle-accurate tests, choose Normal and machine speed `max`.

Skip is also supported for a `level2` project's SYSTEM tape boot on the Model I with Level II 1.2 or 1.3 and on the
Model III, with the SDK's verified ROMs and the 500 baud tape the build wrote, loading at or above `$4300` and within
the machine's RAM. The ROM plays the leader and matches the name as it does on a real load; at its loader's `GETDT`,
before the first block, the blocks go into memory, the tape head moves on to the end block, keeping its place in the
bit cell it had reached, and the registers and the blinking asterisk are set as the last block leaves them. The ROM
then reads the entry address and stops the motor itself. Skip preserves memory, the screen, every register except R
and where the tape stops, but not the skipped guest time. Other TRS-80 tapes, the Model 4 and 1500 baud fall back to
Fast.

Skip also supports `LOAD` from a 1541 on the C64, and from a 1541 or 1540 on the VIC-20, typed or in a program, with any
of the machines' own kernals and the drives' own DOS. The kernal and the DOS find and open the file as on a real load.
Once the file's address has arrived and its next byte is ready, the rest of the file is read from the disk's tracks, by the
DOS's rules, and stored; the kernal then closes the file, and the drive goes on as after any load. In the C64's time, a
program of 167 blocks loads in 4.8 seconds rather than 106. These run the drive, at Fast speed:

- a directory (`LOAD"$",8`), `VERIFY`, `SAVE`, and files a program opens and reads itself;
- a file with a block that is damaged, missing, or written with another disk's ID;
- a file that isn't a program, and a program that loads below `$0400`, at or above `$FF00`, over the I/O registers, or
  past the end of the machine's memory;
- a fast loader, or another maker's kernal or DOS;
- a 1571 or 1581, and every drive of a C128;
- a project's boot from the disk it builds.

Finding the file isn't reported as falling back. What the load leaves in memory, on the screen and in the kernal's load
status is the same as on a real load, but not the time it took, how far the jiffy clock or an interrupt's music has run,
or where the drive's head and motor are.

`LOAD` and BASIC 4's `DLOAD` from a 4040 Skip in the same way on a PET 2001 with BASIC 2 and on either PET 4032, with the
machines' own kernals and either revision of the drive's DOS 2.0. A program of 71 blocks loads in 4.5 seconds of the PET's
time rather than 12. What the list above says runs the drive does so here too, and so do a 2040 and a program that reaches
past the end of the PET's RAM.

On an Apple II, II Plus, IIe, IIc or IIc Plus, Skip takes the waits out of 5.25-inch disk transfers, and leaves the rest
to the machine. DOS 3.3, ProDOS 8, their boot loaders and the drive's boot ROM wait for a sector to come around under the
head, for the head to step, and for the motor to come up to speed. In Skip the disk turns at once to the sector they
look for, and their delays run one turn instead of all of them. They still read every byte, and write, check and retry,
themselves, so memory, errors and what is saved are as on a real drive. Only the time, the disk's angle and DOS's count
of the sectors that passed by differ. A `BLOAD` of 50 sectors under DOS 3.3 takes 7.8 seconds of the Apple's time rather
than 18.1, and a ProDOS boot keeps the drive busy for 3.6 seconds rather than 9.9. These run at Fast:

- DOS 3.2's wait for a sector, on its 13-sector disks; its other delays are shortened;
- a game or an operating system that reads the disk with code of its own, unless that code is a copy of DOS's;
- a project's boot from the disk it builds;
- an Apple II's 3.5-inch disks and hard disks.

A run of transfers is reported once. A breakpoint in a delay loop, or in the search for a sector,
stops fewer times.

On an Apple IIgs, Skip does the same for the 5.25-inch drives, and for the 3.5-inch drives on its disk port, whose
transfers the firmware makes, for GS/OS and ProDOS 8 too. Once the motor has started, which takes the firmware up to a
quarter of a second, the disk turns to the sector that the firmware looks for, and the heads and the firmware's delays
take a few milliseconds at most. The firmware still reads and writes every byte itself. At Fast a read fails when
another sector's damaged address passes before its own sector comes. In Skip that address isn't read, so the read
succeeds. A start of System 6.0.1 keeps the drive busy for 37 seconds of the IIgs's time rather than 72, and one of
System 3.2 for 23 rather than 76, with the same screen at the end. UniDisk 3.5 drives, a 3.5 controller's drives, hard
disks, and a program that reads a 3.5-inch disk with code of its own run at Fast.

On an Apple III, Skip does the same for the 5.25-inch drives, whose transfers the boot ROM and SOS make with routines of
the same kind. A SOS start keeps the drive busy for 19 seconds of its time rather than 39, with the same screen at the
end. What is left is mostly the reading and decoding of each byte. Hard disks, a project's boot from the disk it
builds, and a program that reads the disk with code of its own run at Fast.

On every Macintosh, Skip shortens what the ROM's floppy disk driver does, with 400K, 800K, 720K and 1.4 MB disks. The
driver waits by a timer for the heads, the motor and the time between two sectors. In Skip those waits end after a
millisecond, the disk turns at once to the next sector's address, which the driver still reads, and the sector's data
then goes into memory in one step, with its tags. On a Plus that starts System 6.0.8, the drive is busy for 7.4 seconds
of the Macintosh's time rather than 27.2, and for 9.0 rather than 31.1 on an SE FDHD with a 1.4 MB disk. At least 2.5
seconds of each are the motor, which the driver leaves on after a transfer. The driver reads a sector as on a real
drive, after the shorter waits, when it has an error or is compared with memory. Writes are its own too. These run at
Fast:

- a program that reads the disk with code of its own, as some copy protection does;
- a track that a flux capture has as times, without cells, but for the driver's waits, which are shortened there too;
- hard disks.

A run of transfers is reported once. A breakpoint where the driver starts to read a sector stops before the sector
comes, and one between there and its return doesn't stop.

On an IBM PC, PC AT, PCjr or Tandy 1000, an Amstrad CPC and a Spectrum +3, the disk controller itself leaves out the
waits, whatever program uses it. In Skip the disk turns at once to the sector that a command looks for, and the heads
step and load at once. The bytes still pass at the disk's own rate, and a command gives the same data and errors, so
copy protection that reads weak or damaged sectors still works. Protection that measures how long the disk takes to turn
may not: choose Fast for it. A start of PC DOS 3.3 on a PC keeps the drive busy for 3.8 seconds of the PC's time rather
than 13.2. These take the time that they take at Fast:

- a program's own waits, such as the second that a BIOS gives the motor;
- the turns of a search for a sector that isn't there or whose ID is damaged;
- formatting, and reading a whole track or a sector's ID;
- hard disks.

A run of transfers is reported once. Breakpoints, stepping and watchpoints work as at Fast, and Skip goes on there, and
while keys are pasted, since the program runs every instruction.

Use `tapeSpeed` and `diskSpeed` in a debug launch, with lower-case values. Existing `fastCassette` and `fastDisk`
booleans are still accepted (`false` selects Normal; `true` selects Fast), including for project boots and Desktop.
An explicit new setting wins. Project boot remains unpaced unless Normal is selected. The
[debug adapter guide](DebugAdapter.md#media-speed) describes the effective-mode reports. The
[backlog](backlog/MediaSpeed.md) tracks support for additional drives.

Desktop's **Paste** speed offers **Normal** (the default) or **Fast**. Set `pasteSpeed` to `normal` or `fast` in a
machine file or debug launch. Fast unthrottles the machine while its paste queue has keys; the guest still sees
the same time between keystrokes.
**Paste (fast)**, on the screen's menu and Ctrl+Shift+Insert, does that for one paste whatever the setting.

Desktop's **Settings** has every speed under **Speed**, whether or not the open machine has the device. The status bar's
speed has the ones it can use. A speed changed in one place is changed in the other.

## Startup scripts

Software that a machine does not start by itself needs its load and run commands typed. `startup` in a machine file or a
debug launch types them as the machine starts, in Retrocore Desktop and the debugger. `type` has lines, each typed once the
machine is at its prompt, with RETURN after it:

```json
"startup": { "type": ["LOAD\"*\",8,1", "RUN"] }
```

A program that starts itself never comes back to the prompt, so no line that is left is typed into it.

`steps` is for software that asks for more. Each step waits for all it names, then types:

```json
"startup": {
  "steps": [
    { "prompt": "READY.", "type": "LOAD\"GAME\",8\n" },
    { "prompt": "READY.", "type": "RUN\n" },
    { "screen": "NUMBER OF PLAYERS", "type": "1" }
  ]
}
```

| In a step | What it does |
| --- | --- |
| `prompt` | Waits until this is the last line on the screen, without the cursor. `\|` between prompts takes any of them |
| `screen` | Waits until this is anywhere on the screen |
| `seconds` | Waits at least this long after the step before |
| `type` | Types this. `\n` is RETURN |
| `limit` | Stops the script after waiting this long, and says which step waited. 600 seconds more than `seconds` when left out |

Text on the screen matches in any case, and times are the machine's own. Typing, a reset in the debugger or an error at a
prompt ends the script. The Lisa, the Macintosh, the Atari ST, the Adam, the ColecoVision and the Alto have no text that
can be read from their screens, so their steps can only wait for `seconds`. A machine file's script is typed as it is,
without variables such as `${env:NAME}` put in.

## The debug protocol

`retro/devices` returns `{ devices: [...] }`, one object per device:

```json
{
  "id": "disk0", "kind": "floppyDrive", "name": "Drive 0",
  "description": "5¼-inch floppy drive",
  "controller": "FD1771 with a Percom doubler's WD1791, in the Expansion Interface",
  "formats": ["dsk", "jv1", "jv3"], "operations": ["insert", "eject", "writeProtect"],
  "floppySize": "inch525", "tracks": 40, "sides": 2,
  "mountGeneration": 3,
  "media": { "label": "C:\\disks\\newdos.dsk", "format": "JV1", "writeProtected": false, "changed": false },
  "activity": "reading",
  "head": { "motor": true, "selected": true, "track": 17, "side": 0, "sector": 4 }
}
```

`floppySize` is `inch3`, `inch35`, `inch525` or `inch8`, and null for a device that takes no floppy disk.

A tape drive has `transport` (`motor`, `mode`, `position`, `length`) instead of `head`, and block storage has
`blocks` (`count`, `last`). A printer (`kind` `printer`) or serial port (`serialPort`) has `output` (`held`, the bytes
waiting for a file, and `written`, those written to the one it has); its `media` is the file, null without one. A
serial port with an input also has the `send` operation and `input` (`pending`, the characters waiting to go, and
`refusal`, why it can take none as it is set up, so a `send` is refused, or null).

Where a drive can tell, its `media` also has `contents`, what the media holds, and `warning`, why the machine
cannot read it. The TRS-80 cassettes give both, for a tape recorded for the other Level's ROM; the Drives view marks
the row ⚠ and shows them, and the session says the warning in the debug console as such a tape goes in, once while that tape stays in:

```json
"media": { "label": "C:\\tapes\\eliza.cas", "format": "CAS", "writeProtected": true, "changed": false,
  "contents": "Level I tape (250 baud)",
  "warning": "This tape was recorded by Level I BASIC (250 baud); Level II can't read it. Switch the ROM to Level I." }
```

The body also has `hardware`, the machine's installed hardware in order: built-in parts, then each slot or
option, empty ones included. Each row names the devices on it, by id:

```json
{ "id": "slot6", "name": "Slot 6", "value": "Disk II controller",
  "description": "Two 5.25-inch drives. The launch installs it with diskController diskII, ...",
  "devices": ["disk1", "disk2"], "actions": ["removeCard"] }
```

| Machine | Rows |
| --- | --- |
| IIe | `model`, `memory`, `builtIn`, `gamePort` (the game controllers driving it), `auxiliary` (the extended 80-column card, always installed), `slot1` to `slot7` (4 the Mockingboard, 6 the Disk II and 7 the Retrocore Block Controller when the launch or Add Card installs them, and any of them the mouse card, a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+, a SCSI card or the Z80 SoftCard) |
| II, II Plus | `model`, `memory`, `builtIn`, `gamePort`, `d0Socket` (the II only: Programmer's Aid #1 or empty, as the launch's `programmersAid` says), `slot0` (the language card, a firmware card with the other BASIC, or empty, as the launch's `slot0` says), `slot1` to `slot7` (as the IIe's, and slot 3 takes a card too, the Videoterm among them) |
| IIc | `model`, `rom`, `memory`, `memoryCard` (the memory expansion card), `builtIn` (with its 80/40 switch), `gamePort` (the mouse, or what the launch put in its place), `disk` (the disk port with its two drives and any UniDisk 3.5 drives), `serial` (the two serial ports), `printer` (the one on port 1) |
| IIc Plus | The IIc's, with `accelerator` (whether it runs at 4 MHz) after `rom` and no switch in `builtIn` |
| Apple IIgs | `model`, `rom`, `memory`, `sound`, `disk` (the disk port with its four drives and any UniDisk 3.5 drives), `serial` (the two serial ports), `printer` (the one on port 1), `gamePort`, `slot1` to `slot7` (a Disk II, a Mockingboard, a ProFile card, a 3.5 controller, a Super Serial Card, a Grappler+, a SCSI card, the Retrocore Block Controller in 7, or empty), `batteryRam` (its file) |
| Apple III | `model`, `video` (the Plus only, with its interlace switch), `memory`, `rom`, `disk` (the built-in controller with its four drives), `environment`, `joysticks` (the game controllers driving the joystick ports), `slot1` to `slot4` (a ProFile card, the SoftCard ///, or empty) |
| Model I | `model`, `rom`, `memory`, `cassette`, `expansion`, `printer` (the port and what is on it, with the Expansion Interface), `disk` (the controller and its doubler, with its drives), `lowercase` |
| Color Computer | `model`, `cpu`, `rom`, `memory`, `video`, `cassette`, `cartridge` (the ROM CTS selects), `disk` (the disk controller, with its drives unless it is in a Multi-Pak), `serial` (the serial I/O port, and the RS-232 Pak's output unless it is in a Multi-Pak), `printer` (the one on the serial I/O port); with a Multi-Pak, `multiPak` (its switch and the slots SCS and CTS go to, as they are now) and `multiPakSlot1` to `multiPakSlot4`, each with its pak's devices (the disk controller's drives, or the RS-232 Pak's `rs232`) |
| Dragon | `model`, `cpu`, `rom`, `memory`, `video`, `cassette`, `cartridge`, `disk`, `printer`, and, except on the Dragon 32, `serial` |

An empty slot's `value` is `empty`, and its `description` says what installs something there. A row's `actions`
say what `retro/hardware` can do to it: `addCard` on a free IIe slot (1, 2, 4 and 5, 6 without a Disk II, and 7
without the Retrocore Block Controller) or II and II Plus slot (those, 3, and an empty 0) or Apple IIgs slot (1 to 7, without the Retrocore Block Controller) or Apple III slot (1 to 4), `removeCard` on a Disk II card, the
Mockingboard, the mouse card, a ProFile card, the 3.5 disk controller, a Super Serial Card, a Grappler+, a SCSI card, the Videoterm, the Z80 SoftCard, the SoftCard ///, or the language or firmware card in slot 0, and `setPrinter` on a Super Serial Card or a
Grappler+, which connects its `printer`, or takes off the one it has for `none`, and leaves the card in. Its switches stay as they are,
but for those a connected printer needs: a Grappler+'s for the kind of printer, and a Super Serial Card's when it was set for
communications. A card left with another printer than the launch gave it, or none, has the SDK's ROM and the usual rate once
the machine is built again, as after it is stopped. A
ProFile card goes in any of them; the Apple III's slots also take the SoftCard ///, one at a time (`addSoftCard3`), and no
other card yet, and the Apple IIgs's take the Disk II, the ProFile card, the SCSI card, the Mockingboard, the Super Serial Card, the Grappler+ and the 3.5
controller with Apple's firmware, in any slot. The Videoterm goes only in slot 3 of a II or II Plus.

```json
{ "id": "slot5", "action": "addDiskII", "sectors": 16 }
{ "id": "slot4", "action": "addMockingboard" }
{ "id": "slot2", "action": "addMouse" }
{ "id": "slot5", "action": "addDisk35" }
{ "id": "slot4", "action": "addProFile" }
{ "id": "slot2", "action": "addSuperSerial" }
{ "id": "slot1", "action": "addSuperSerialImageWriter" }
{ "id": "slot1", "action": "addSuperSerialImageWriter2" }
{ "id": "slot1", "action": "addGrappler" }
{ "id": "slot1", "action": "addGrappler", "printer": "fx80" }
{ "id": "slot1", "action": "setPrinter", "printer": "none" }
{ "id": "slot1", "action": "setPrinter", "printer": "mx80" }
{ "id": "slot3", "action": "addVideoterm" }
{ "id": "slot5", "action": "addSoftCard" }
{ "id": "slot4", "action": "addSoftCard3" }
{ "id": "slot0", "action": "addLanguageCard" }
{ "id": "slot0", "action": "addFirmwareCard" }
{ "id": "slot5", "action": "removeCard" }
{ "id": "slot4", "action": "setSetting", "setting": "translation", "value": false }
```

A row may have `settings`, switches on its hardware, each with an `id`, a `label`, its `value` (on or off) and a
`description`. `setSetting` changes one. The Z80 SoftCard has two: `translation`, its address translation (DIP switch
S1-1 off, on by default), and `refresh`, the waiting 6502's read in each Z80 opcode fetch (on by default). A Super
Serial Card has three: `communications`, its mode, `lineFeeds` and `interrupts` ([Apple2.md](Apple2.md)), and with an ImageWriter on it `fullSpeed` and `paperAtPerforation`. A Grappler+ has
its four switches, `switch1` to `switch4`, and with a printer on it `fullSpeed`, `keepsLines` (Word
documents as printed), `completeFonts` (all of the fonts in them) and `paperAtPerforation` (where its pages start). The SoftCard /// has none. The Apple III Plus's `video` row has one, `interlace`, its
[interlace switch](Apple3.md#the-apple-iii-plus), and the IIc's `builtIn` row `fortyColumns`, its 80/40 switch down.

`retro/hardware` changes the machine at once, running or stopped, and returns the new `retro/devices` body. A Disk II
added to a slot answers at $C080 plus 16 times the slot and at its ROM page, $Cn00, with firmware built from the SDK's
sources (16- or 13-sector), so `PR#5` boots it, and the startup scan finds it after a reset. Its drives are
`slot5disk1` and `slot5disk2`; slot 6's keep `disk1` and `disk2`. The 3.5 disk controller, one per machine, answers
the same way with the SDK's own firmware (`Disk35.rom.asm`), or, added with `addSuperDrive`, with Apple's on its own
processor; its drives are `disk35d1` and `disk35d2` in whichever slot it is. An Apple IIgs, whose disk port has drives
of those names, takes one in any slot, or in several, with drives such as `slot5disk35d1` and `slot5disk35d2`. Removing a card
ejects its disks. On the Apple IIgs a card answers so only once the firmware gives it its slot, as the power next
comes on ([AppleIIgs.md](AppleIIgs.md#cards)). The changes last for the session, but for that slot's setting in an
Apple IIgs's `batteryRam` file; the launch configuration is unchanged. The session sends the same body as a
`retro/devices` event whenever any device's state changes: on each stop, and with the running frames while the machine
runs.

The body's `configuration` is what a later launch can restore: each slot's card (`languageCard` or `firmwareCard` in
slot 0 of a II or II Plus, `mockingboard`, `softCard`, `softCard3` (the Apple III's), `mouse`, `proFile`, `disk35` or `superDrive` (the 3.5 disk controller; a later launch keeps the kind it gives itself), `superSerial`, `superSerialImageWriter` or `superSerialImageWriter2`, `grappler` or, with a printer on it, `grapplerMx80`, `grapplerFx80`, `grapplerJx80`, `grapplerFx850`, `grapplerGemini10x`, `grapplerMl80`, `grapplerMl82a`, `grapplerMl83a`, `grapplerCentronics779` or `grapplerDmp100`, `scsi`, `videoterm`, `diskII16` or `diskII13`; `diskII` for one with the launch's ROM dumps, `blockController` (the Retrocore Block Controller), or
`empty`), and the media in each drive
that takes media, null when it is empty. Media the host cannot insert again, such as a disk a `dos` launch built, is
left out; the next launch builds it again, while a changed previous build can be kept in [history](#the-media-history).
A tape recording to a file is remembered as its path, written blank as recording starts, and goes back in to play;
the journal can keep its unsaved changes separately. Rows with switches add `settings`, each row's by its id, such as
`{ "slot4": { "translation": true, "refresh": false } }`, restored after the cards.

```json
{ "cards": { "1": "empty", "2": "empty", "4": "mockingboard", "5": "diskII16", "6": "empty", "7": "empty" },
  "media": { "slot5disk1": { "path": "C:\\disks\\games.dsk", "writeProtected": false }, "slot5disk2": null } }
```

The extension saves it for each launch configuration and gives it back as the launch's `machineState`, which the
host applies after building the machine from the other options: cards first, then media. A Disk II with ROM
dumps, which only the launch can install, stays as the launch made it. A saved Retrocore Block Controller goes in an Apple
II, II Plus or IIe whose launch has none, unless it has `dos` or `diskBootRom`, in place of the launch's own `diskImage`. A
disk image that no longer exists is reported in the Debug Console and skipped.

`retro/device` acts on one device and returns the new list:

```json
{ "id": "disk0", "action": "insert", "path": "games.jv3" }
{ "id": "disk0", "action": "writeProtect", "writeProtected": true }
{ "id": "cassette", "action": "record", "path": "program.cas" }
{ "id": "cassette", "action": "eject" }
{ "id": "disk2", "action": "save" }
{ "id": "disk2", "action": "save", "path": "copy.woz" }
{ "id": "disk2", "action": "save", "path": "copy.dsk", "acceptLosses": true }
{ "id": "disk2", "action": "save", "overwrite": { "sha256": "…" }, "generation": 3 }
{ "id": "slot5profile", "action": "save", "path": "hard.2mg" }
{ "id": "disk2", "action": "eject", "discards": [{ "device": "disk2", "generation": 3 }] }
{ "id": "disk2", "action": "eject", "discard": true }
{ "id": "profile", "action": "createBlank", "path": "Lisa ProFile.dc42",
  "blank": "MB", "size": 16, "generation": 3, "mountGeneration": 3 }
{ "id": "floppy", "action": "createBlank", "path": "Blank.dc42", "blank": "400K", "mountGeneration": 5 }
{ "id": "cassette", "action": "createBlank", "path": "Blank.cas", "blank": "tape", "mountGeneration": 2 }
{ "id": "printer", "action": "record", "path": "listing.txt" }
{ "id": "printer", "action": "eject" }
{ "id": "rs232", "action": "send", "text": "ATDT5551234\n" }
{ "id": "rs232", "action": "send", "path": "message.txt", "asText": true }
{ "id": "serial", "action": "send", "path": "program.bin" }
{ "id": "rs232", "action": "stopSending" }
{ "id": "rs232", "action": "watch", "watching": true }
```

The older `retro/media` request still accepts the machine's legacy device names: `disk`, with the drive's number as
`drive`, on the Kaypro, the Atari ST and the Macintosh, `hardDisk`, with the SCSI ID as `drive` on the Macintosh Plus
and SE and the controller's number on the Atari ST, `hd20Disk`, with the place as `drive`, on the Macintosh 512K and
later, `disk` and `profile` on the Lisa, and `cassette` (the default) or `tpdd` (`disk` also works) on the Model 100 and
Tandy 102. It uses the same save, revert and discard/Undo outcomes; a discard also returns the legacy media state.

An action the device does not support is an error.

A drive that makes blank media lists them in `blanks`, each with its `id`, `label`, `description`, the `formats` its
image is written as (the usual one first), the `fileSystem` it comes formatted with (null for one the machine's own
software formats), how it is made ready (`creation`, `insert` or `record`) and, for one whose size a person chooses,
`size` (`unit`, `minimum`, `maximum`, `default`); a drive that makes none has `blanks` null. `createBlank` writes a
new image of the blank `blank` names, with `size` the whole units for one of a chosen size, to `path`, whose extension
must be one of its `formats`, then inserts it or starts the machine's RECORD action as `creation` says. It needs the
drive's `mountGeneration`, never writes over a file already there or into a read-only library or an
[archive](#archives), and refuses an image
format that cannot hold the blank whole. **New Blank Image...** on a drive's row in VS Code
sends it; Desktop's **New Blank Disk...** makes the same blanks itself. The Lisa's ProFile makes
5, 10, 16 and 32 MB drives and any whole number of megabytes up to 64 (`MB`), and its floppy drive a 400K
disk, or with the 800K drive an 800K one too ([Lisa.md](Lisa.md)). The Macintosh's drives make a 400K disk, and the 512K
enhanced's, the Plus's and the SE's an 800K one too, and the SE FDHD's and the Classic's also a 1.4 MB one
(`1440K`); their SCSI disks, an Apple II SCSI Card's and
Hard Disk 20s are 20 MB or any whole number of megabytes up to 256 (`MB`).
If an image is written but cannot be attached, the error gives its path. The image is left there so it can be
inserted manually; Retrocore does not delete a file another process may have replaced.

Every tape drive but the Adam's Data Pack drives, which don't yet, makes a blank tape (`tape`), with nothing recorded on it.
A recorder whose `record` with a `path` names a new tape (the TRS-80's, CoCo's, Apple-1's, Altair's, IMSAI's, Model 100's,
BBC's, Atari's, TI-99/4A's, MSX's, ZX Spectrum's, ZX81's, Jupiter Ace's, Amstrad CPC's, IBM PC's and PCjr's) takes it as that `record`, with `new` set so the blank file is written only where none is, and
records onto it at once. The Datasette (PET, VIC-20, C64) inserts it as a TAP to play, for its RECORD key to record
onto in place; a WAV holds the pulses only to the nearest sample, so a blank is not made as one. Only the blanks whose
`creation` is `record` need a running machine; an inserted blank, such as a Datasette TAP, can be made while off and
will be ready to record when the machine next runs. Tape images go in the machine's `Tapes` folder. Other drives make
no blanks yet.

A dot matrix printer's `operations` have `nextPage`, which moves its paper to the start of the first sheet from the head's
on that nothing is printed on ([Printers.md](Printers.md)).

A printer's or serial port's `record` sends what it gets to the file at `path`, replacing it: what it held goes in first,
then each byte as the machine sends it, or a dot matrix printer's pages in the form that the extension names ([Printers.md](Printers.md)), with the file flushed
as the frames run and readable by other programs meanwhile. A Word document can't be added to, so each page replaces it as
a save does an image, only over what Retrocore wrote last; a failure is its media's `warning`, and the next page and
`eject` try again. Another `record` switches files, but if the new file cannot be opened, the first stays attached. A `record`
to the currently writable file is refused so it is not truncated. `eject` closes the file, and later bytes are held for
the next. A file that cannot be written keeps its place with the reason as the media's `warning` and every byte held, so
naming another file loses nothing; the Drives view marks it unwritable and gives the reason. A `record` or `eject` that
finds the file cannot take what is held fails with the reason, leaving the warning and the bytes. A failed flush leaves
the new destination untouched; asking again lets the file go, and a `record` then gives the new file every byte. When the
session ends the file is closed, and the debug console reports files that could not be written and bytes held for no file,
as they are not kept. A replacement is staged and published only while the selected path still has its entry revision;
a change meanwhile leaves the destination, old binding and held bytes alone. Retrocore Desktop shows the warning on
the device's row, and says the same things in a notification when it replaces the machine (stopping, restarting,
switching or changing a setting). Closing the window tries these output files and the machine's own recording file
first; a failure requires acknowledgement and leaves the binding or recording state available until the person closes.
Off the machine a printer cannot be given a file, as there is nothing to send to it.

A serial port's `send` queues characters for the machine to receive, after any already waiting, and answers `sent`, how
many were queued, `skipped`, characters left out, and `pending`, how many now wait, beside the devices. `text` is typed
or pasted text: CR LF, LF and CR each go as one CR, as a terminal's RETURN sends, and characters past `$FF` have no
byte and are left out. A file at `path` goes as its bytes, or with `asText` as text, Latin-1, the same way; a file of
more than a megabyte is refused. The characters go at the port's line rate as the machine runs, as the line at the far
end would deliver them; how a port paces them is its machine's ([Coco.md](Coco.md#serial-ports) for the Color
Computer's). `stopSending` forgets those not yet sent. A port that cannot take characters as it is set up refuses a
`send` with its `refusal`. Off the machine a serial port takes nothing, as there is no machine to receive it.

A serial port's `watch` with `watching` true has the host send what the port sends as `retro/serial` events, as a
terminal shows it, beside its file or what it holds: `{ "id": "rs232", "data": "UkVBRFkN" }`, the bytes in base64,
those sent since the last, as the frames run and when the machine stops. Up to 64 KB wait between events; past that,
bytes are left out of the events, not the file. `watching` false stops them. Any serial port can be watched, whether
or not it has an input.

A recording to a file is a changed tape. The recorders without keys (the Apple-1's, the TRS-80s', the Model 100's, the
Color Computer's, the Altair's, the IMSAI's, the TI-99/4A's, the MSX's, the ZX Spectrum's, the ZX81's, the Jupiter Ace's, the Amstrad CPC's, the IBM PC's and the PCjr's) write the recording's file blank when `record` starts, so the
file is the tape's image: the tape is `changed` once the recorder hears anything, `save` writes it there (CAS on the
TRS-80s and the MSX, CAS or WAV on the Color Computer as the path's extension says, TAP on the Altair and the IMSAI, TZX or TAP on the ZX Spectrum and the Jupiter Ace, TZX, P or P81 on the ZX81, TZX or O on the ZX80, CDT or TZX on the Amstrad CPC, WAV on the Apple-1, the TI-99/4A, the IBM PC and the PCjr, WAV, or the `.ba`, `.do` or `.co`
file on it, which Save As writes, on the Model 100) with the answers a disk's save gives, a file written at the path
since the recording started is a `conflict`, and an eject, an insert or another `record` over a changed recording
answers `changed` first. Recording to an occupied destination asks whether to replace it with a new recording before
detaching a changed tape. Cancel keeps both the file and the tape; to use a different file, start Record again. The
write rechecks the accepted revision under the image lock and does not authorize a file that appears or changes
afterward. After that initial blank, nothing but a save writes the recording's contents, not an eject and not the
session's end; the recovery journal keeps its unsaved changes (below).
A Datasette's RECORD without a path writes onto the mounted tape in place; an empty Datasette can receive a blank tape,
but with no backing image that tape is not journalled. A WAV save moves each change of level to its sample, which the
machines read the same, and says so in `notes`. The TRS-80's recorder holds the bits it hears until the motor stops,
to find where bytes start; a save or a snapshot while it records takes the bytes those bits make so far, without
stopping it. A `record` with `new` set, as `createBlank` sends, writes the blank file only where none is, and fails,
recording nothing, if one is there.

### The default lock

A disk's lock depends on where it came from. A disk from a read-only image loads locked: a file marked read-only, or any
image in a library `locations.json` marks read-only, into which nothing is written ([below](#libraries)). A disk from an
[archive](#archives) does not load locked for either, though it does for `loadLocked`. A disk from a library whose
`library.retrocore` says `"loadLocked": true` loads locked too, as master disks would, though the library is not
read-only and the machine can unlock it. Any other disk loads with the lock its image stores (a WOZ's write-protection
flag, a 2MG's locked flag, a JV3's or DMK's, bit 0 of an ATR's header flags), and unlocked when its format stores none.
A disk a `dos` launch builds still loads locked. The machine's saved state keeps a drive's choice, where it differs from
that, and the choice wins; a disk put back from the recovery journal has the lock it had. For an image that keeps its
lock, locking or unlocking the disk is a change to save, as a write is; a format that keeps none forgets it, though the
machine's state keeps the drive's choice; restoring that choice is no change to the disk. A locked ProFile, which has no
write-protect tab, fails a write as the drive does when one goes wrong, with an I/O error (`$27` from the Apple II's
ROM), while slot 7's disk answers `$2B`, write protected. Slot 7's disk loaded locked before it took the default lock,
so a saved machine from then that left it locked has no choice saved and now gives it its default lock. A tape keeps its
own lock, as its deck plays or records it.

### Saving

Retrocore is a single-user app, and promises this much about a disk or tape that the machine changes, with working local
storage:

- **A crash loses at most one checkpoint interval** (30 seconds) of changes to a disk or tape that came from an image,
  in a session that keeps a recovery journal, as each checkpoint puts them there. A checkpoint that fails or falls behind is said.
- **A save never corrupts the image.** One that fails leaves the image as it was.
- **An outside edit is noticed.** The image's length and SHA-256 are checked just before it is replaced. A program that
  writes the file in that same instant can still be overwritten, and the backup then has what Retrocore read.
- **One process at a time writes a machine's journal**, and saves to one image take turns, by locks in local data.

It does not cover several programs writing the same local data in any order, or one machine running on two computers.

An unchanged disk's save writes nothing, so its image stays byte for byte as it was. A changed one is written in the
image's format, which is one of two kinds: one that holds the whole medium, every track, ID, mark and error, such as
WOZ, DMK or 2MG's blocks; or one that holds only what the machine reads back, such as a `.dsk` or JV1. A save lists what
a format cannot hold and asks, and a save that lost something leaves the disk changed, with its full copy in the
journal. These changes are not asked about: an ATR's header keeps nothing but its sizes and its lock, so APE's CRC goes,
and a double-density image whose boot sectors were padded to 256 bytes is written with them at 128; a tape's CAS has the
bytes, not their timing; and a WAV is a recording at 44.1 kHz, which loads the same but is not cycle for cycle the tape
(the journal keeps the half cycles).

Disks the machine changes stay in memory, and `changed` shows that they differ from their images. An Apple drive's
`save` writes its disk to its own image, in the format and sector order it was read in, or to `path`: a `.woz` keeps the
disk's tracks as they are, lock included, and a `.dsk`, `.do` or `.po` reads them back as 35 to 40 tracks of sectors, in
DOS's order for `.dsk` and `.do` and ProDOS's for `.po`; a `.d13` holds 35 to 40 tracks of a 13-sector disk, its sectors
in the order of their numbers. A `.dsk` is read in the order its file system reads whole in (DOS 3.3's catalog, ProDOS's
volume directory or Apple Pascal's), else DOS's, and saved back in it. A sector image cannot hold a track that no longer
reads as its 16 sectors, or 13, data on a quarter or half track of its own, another track's sector, or a volume other
than 254. DOS 3.2's INIT leaves each sector without data until it is first written; a `.d13` has zeros for those, and
the save's `notes` say how many. The Apple II's block drives (a 3.5 drive, a ProFile and slot 7) save the same way:
their blocks to bare `.po`, `.hdv` or `.img` images, which keep no lock, or to a 2MG, which keeps the header, comment
and creator data of the 2MG the disk was read from (a save to bare blocks says it drops them) and writes the lock as its
locked flag. An Apple IIgs's 3.5 drives save a disk of [recorded
tracks](DiskImages.md#woz-and-moof-images-of-35-inch-disks) to a `.woz` too. The TRS-80's and the Color Computer's
floppies save to JV1, JV3, JVC, VDK, DMK, HFE or IMD: DMK holds everything, every ID, mark, density, CRC error and
sector order, and a disk read from DMK saves back in its image's layout: a track whose sectors are still the image's
keeps its gaps, ID offsets and fields it could not read, each sector written where it was, and any other track, or one
that no longer reads back as the disk has it once written in place or grown to a longer track length, is laid out afresh
(all of them, for a single-density-only image given a double-density sector); HFE holds as much, but for sectors of more
than 1024 bytes, and is written back in the same way; IMD holds a track of one density and sector size, writes `$F9` and
`$FA` as deleted, and a disk read from IMD keeps its comment, each track's mode and maps, which sectors were compressed
and the sectors with no data, so an unchanged disk saves byte for byte; a disk read from Teledisk (`.td0`), an IPF or a
flux capture (`.a2r`, `.scp` or KryoFlux's `.raw`), which are read only, saves only as another format; JV1 holds
single-density tracks of sectors 0-9 on one side, with `$FA` on track 17 and `$FB` elsewhere; JV3 cannot hold a sector
whose ID names another track or side, or a double-density mark other than `$FB` and `$F8`; JVC keeps the header it was
read with, or none unless its sides then need one, and holds tracks of that geometry in double density with `$FB`. On a
TRS-80 `.dsk` saves as JV1, and on the Color Computer as JVC. A disk saved as another format then comes from that image.
A drive's `saveFormats` lists what it saves as. A recorder's `recordFormats`, when it records to fewer formats than it
saves (the Model 100's records only to WAV), lists what Record offers; without it, Record offers what the drive saves
as, or, for one that saves nothing, what it takes. The Lisa's floppy and ProFile save to DiskCopy 4.2 images, and the
ProFile to raw blocks too ([Lisa.md](Lisa.md)); the Macintosh's drives save to DiskCopy 4.2 images, MOOF ones and raw
ones, and its hard disks, SCSI ones and Hard Disk 20s, to raw ones. Commodore's PET, VIC-20 and C64 floppy drives save
G64 and their DOS's sector format (D67 for a PET 2040, D64 for a PET 4040 or a serial 1540/1541), but a 1581 saves D81, IMD, DMK and HFE; the BBC Micro saves
SSD/DSD/HFE, the Atari ATR/XFD, the Altair DSK, or NSI in North Star's drives, the IMSAI DSK (an 8-inch disk's sectors),
IMD, DMK and HFE, and Kaypro IMG/IMD/DMK/HFE. The Model 100's TPDD saves a disk as its own PDD1 or PDD2 format. A drive that does not advertise
`save` has no host save action.

A save is safe: it writes a temporary file beside the
image and replaces the image with it, follows the image's own link to its target, retries a file another program holds
for a moment, and keeps the revision it replaced as the image's one backup in local data
(`%LOCALAPPDATA%\Retrocore\Backups`, or `RETROCORE_LOCAL_DATA`). It writes only over the revision of the image the disk
was read from, or, for a save to another `path`, only where there is no file, unless `overwrite.sha256` names the
revision there the person agreed to replace (a client sends the hash of the file the person chose in its save dialog;
`null` agrees to write where there is no file, as over an image deleted since). A file reads past a brief lock, as
writes do. An unchanged disk saved to its own image writes nothing.

What a person decides on comes back as an answer beside the devices, not as an error:

| `outcome` | When | What the client does |
| --- | --- | --- |
| `saved` | The disk was saved; `notes` and `losses` say what the save should, such as a WOZ1 image written as WOZ2 or a sector read from its second copy | Nothing, or shows the notes |
| `inserted` | A new blank image (`createBlank`) was written and inserted | Refreshes the device list |
| `changed` | An `eject`, an `insert` or `createBlank` over a disk, or **Remove Card** would take out a disk with changes not saved (`device`, `label`, `medium`, `generation`) | Saves it (with that `generation`), or sends the action again with the disk's `{ device, generation }` added to `discards`; a card's next changed disk is asked about in turn |
| `conflict` | The file at `path` is not the revision expected: it changed or went since the disk was read from it, or one is there that the person did not agree to replace (`baseline`, null for a save to another path, and `current`, null for no file: `length`, `written`, `sha256`) | Sends the save again with `overwrite.sha256` set to `current`'s and the `generation`, or saves as a new image |
| `losses` | The image's `format` cannot hold all of the disk (`losses`) | Sends the save again with `acceptLosses: true` and the `generation`, and the disk stays changed, or saves as a new image |
| `readOnly` | The image cannot be written: `reason` is `file` (a read-only file), `library` (an image in a read-only library or whose own link leads into one, or a new one asked for in it), `archive` (an image in an [archive](#archives), for a machine with no file of its own to keep a copy with, a new one asked for in it, or an older version of its disk), `access`, `noImage` (a disk a launch built) or `format` (an image that can only be read, as `.nib`) | Saves as a new image |

Every answer gives the mount `generation` it is about (a number no other mount in the host has had, even in a drive
whose card was put back in), and an answer holds only for that mount: a request whose `generation` is not the drive's
mount now is refused, and `discards` lets go only of the mounts it lists, so a question left open while another disk
went in never saves or lets go of the new one. `discard: true` lets every changed disk the action takes out go. A
drive's `media` also gives its `medium` id, mount `generation`, `version`, and `source`: `kind` `image` with its `path`,
or `built`; whether it `saves`; `readOnly`, `format` for an image that can only be read, `library` for one in a read-only library or whose own link leads into one when the disk was read or
last saved, or once a save was refused for it, `archive` for one in an archive when the machine has no copies of its
own, or `file` for a file marked read-only, else null; `archive`, the name of the archive its image is in, else
null; and `stale`, true once
the file changed or went since the disk matched it, with its `baseline` revision and the `current` one (null for no
file). The host watches each image a disk came from, and sends `retro/devices` when one changes, even while the machine
is stopped.

A medium slot also gives its current `mountGeneration` at the device level, even while empty. Actions chosen after a
dialog can send it to ensure the slot still has the same contents (or is still empty); `generation` continues to name a
mounted medium for media-change questions. The off-machine host uses a stable token for `mountGeneration` across
requests. `createBlank` works there too for a disk, keeping the image in the drive for the next start. If the disk is
saved before retrying creation, use the generations from the device in the successful save's response.

A disk can also leave its drive and come back. `revert` reads the disk's image again in its place, as an insert of
the image would (a bad image leaves the disk), and answers `reverted`; a changed disk it replaced, or one an `eject` or
`insert` let go of through `discards`, is kept, and the drive's `undo` (`{ id, label, format, why, when, changed }`)
names it until `undo` with `medium` set to that id puts it back (answering `changed` first for a changed disk in the
drive, as an eject does) and answers `undone`. A drive the machine ejects disks from by itself, the 3.5 drive, or the
Lisa's or the Macintosh's floppy drive, lists the changed ones it ejected as `ejected`, each kept until a `save`, `insertAgain` or
`discard` names it with `ejected` (a discard is kept for `undo` too); a save of one works as a save of the disk in
the drive does.
`differences` answers what the disk changed against its image, as `{ unit, count, summary }` in the image's unit
(`sector` for a `.dsk`, JV1, JVC or VDK, with the tracks they are on, and for a `.mdr`, by their numbers in the image;
`block` for a block image, 2MG or `.ddp`), or null for WOZ,
DMK and JV3, and for an image changed since the disk matched it, whose changes cannot be told from the disk's.

A launch's `recoveryId` (letters, digits, `-` and `_`) names the machine's recovery journal, in local data under
`Recovery\<recoveryId>\`: every 30 seconds, and as the machine stops or another launch replaces it, each changed disk
that came from an image, in a drive or ejected by the machine, is kept there as a lossless snapshot (WOZ2, MOOF, 2MG,
DMK or STX; a Microdrive cartridge as MDR and an Adam's Data Pack as DDP; a tape as CAS, TAP or its half cycles), with its image and the revision of the image it was read from. The next launch with the same `recoveryId` puts
each one back where it was, after the launch and its `machineState` have set the machine up, still changed against
its image (and stale or a conflict as the image is now), so a stop or relaunch loses no changes. A disk saved or let
go leaves the journal; one that cannot go back, as when its drive is gone, stays in it, and the Debug Console says so.
A second session that launches under a `recoveryId` a running one has keeps no journal. The extension gives each
launch configuration a `recoveryId` of its own, and `retro/devices` says `recovery: true` for a session that keeps
one. A disk a launch built, such as a `dos` launch's, is not in the journal: the next launch builds it again, and
the last run's changed build can be kept in [history](#the-media-history) as `rebuilt` and announced as `retro/rebuilt`.
A disk put back from the journal says `kept: true` in its `media` while it is still changed.

A launch's `machineFile` names a [machine file](MachineFiles.md#the-machine-file) (`.machine.retrocore`),
relative to `workspaceFolder` when it is not a full path. The file gives the machine, its options, what it runs, its
cards, settings and media (as `machineState` would), and its `id`, which is the `recoveryId`; `${workspaceFolder}`,
`${userHome}` and `${env:NAME}` in it are put in as VS Code puts them in a launch. The launch adds the debugger's
options, such as `stopOnEntry` or a `source`. A `machine` other than the file's, a `recoveryId` other than its id, or
a `machineState` is refused. An option that shapes the machine other than the file does, such as a `sound` or
`disks` the file does not give, wins for that launch only. Otherwise, once the machine's cards or media change,
running or off, the host reads the file again and writes them into it, keeping its own words where they are the same,
such as a path written with a variable, and a drive's entry whose image cannot be found now, as on another computer;
running the machine changes nothing in it, and a file of a newer format is never written. The journal's
`session.json` names the file. A project target's `machineFile` does the same for the target's launches, without the
file's run: the target's build gives what runs, and where it puts an image in a drive, the file is left as it is.

A drive's entry in a machine file refers to its image in one of three ways
([MediaReferences.cs](../src/Retrocore.Hosting/MediaReferences.cs)). **In a library**: `{ "library": "Software", "path":
"Apple II/dos33.dsk", "sha256": "…" }`, the library's name, the path inside it and the image's SHA-256. The libraries
are each data folder's `Software` and the folders `locations.json`'s `libraries` names
([MediaLibrary.cs](../src/Retrocore.Hosting/MediaLibrary.cs)), each named by its `library.retrocore`'s `name`, else the
default data folder's `Software`, another data folder's by that data folder's name, and any other by its own folder's,
or by its full path at a drive's root; two of one name are said, and the second is not used. So the machine works on a
PC whose library is on another drive; a data folder shared between PCs that is the default on one and not on the other
is named alike on both only when its `library.retrocore` names it. An image no longer at its path is looked for in its
library by its hash, among the images with its extension whose bytes are on the PC (not in the cloud only) and not
hidden or a system file, nor in a hidden or system folder, not past a symbolic link or junction: one found goes in the
drive, and for a launch that writes the file its new path is written into it; several are named with the launch's
problems, and none is chosen. **Relative**: to the machine's folder, as its own `Disks/Scratch.woz`, or within its git
repository, `../disks/build.dsk`, so the folder or repository can be copied anywhere. **Absolute**: any other, which is
one PC's. An image that cannot be found is said, and its drive is as the launch gives it; the file keeps the entry. When
the machine puts an image in a drive, the file refers to it as its own when it is in the machine's folder, in a library
when it is a file in one, relative when the two are in one git repository, and by its full path otherwise; and a save of
an image in a library writes its new hash into the file, though nothing else changed. A machine saved from a launch's
(**Save as Machine...**) refers to its images in the same ways.

A machine file's unsaved media stay in its recovery journal, in this PC's local data: saving a disk or tape is what
puts its changes where a backup of the machine's folder, or another PC, sees them. Earlier versions copied them into an
`Unsaved` folder beside the machine file; that folder is no longer written or read, and one already there is left as it
is, for the person to remove.

The periodic checkpoint starts capture at its timer tick (every 30 seconds by default) without waiting for a drive
to stop writing. A snapshot of a writing drive is marked `midWrite` in the journal. This is a target for starting
capture, not a deadline for the host to schedule it, acquire the machine lock, or finish writing the journal.
Other requests still wait up to five seconds for a writing drive while the machine runs, unless a timer tick joins
the request. The disks that can be kept meanwhile are committed without waiting. A disk the machine ejects is kept
without waiting for another drive or the next tick. A stopped machine does not wait for drives to become idle.
While a session keeps a journal, the `media` of each changed
disk a checkpoint keeps has `recovery`: `{ lastCheckpoint, behind, midWrite, problem }`, when the journal last kept it (null before it
has), whether that snapshot was caught mid-write, and `behind` when the journal does not hold its changes and its
checkpoints are failing (with the `problem`, such as a full disk) or more than two intervals late. The Drives view
marks such a disk with a warning and says in its tooltip what is kept. A journal that cannot be written leaves its last
commit standing, and the Debug Console says when it cannot be written and when it can again.

A session that did not stop cleanly, as when its host was killed, leaves its journal marked so, and its process's lock
on it gone. The language server's `retrocore/recovery/list` answers `{ journals: [{ id, name, machineFile, started,
kept, disks }] }` for each such journal with disks: its recovery id, the machine's name (the launch's `name`), the
machine file it was launched from or null, when the session started, when its disks were last kept, and their labels.
`retrocore/recovery/resolve` takes `{ id, action }`: `recover` keeps the disks for the next launch and the machine while
off and stops offering them; `discard` removes the journal and the snapshots it names. Either is refused while a session
has the journal. Each journal listed also has a `revision`, and `retrocore/recovery/list` given `{ id }` answers for
that journal alone, however its session ended; a discard given the `revision` it asked about lets nothing go and answers
`{ outcome: "changed" }` once the journal has changed since, as when the machine ran again. Deciding changes only the
journal in local data.

### Libraries

A library is a folder of images with a `library.retrocore` at its root, written atomically by
[LibraryFile.cs](../src/Retrocore.Hosting/LibraryFile.cs): `format`, `name`, `id`, `archive`, `compress` (an archive that
[stores its images compressed](Libraries.md#compressed-libraries)), `loadLocked`, and `items`, the user's
metadata for its images by each one's path inside the library, with the image's `sha256` and its disk's
`sectorsSha256` ([SectorHash.cs](../src/Retrocore.Media/Volumes/SectorHash.cs), the same in nearly every format); keys it does not know are
kept. Each library is indexed in local data (`Libraries\`, [LibraryIndex.cs](../src/Retrocore.Hosting/LibraryIndex.cs))
by each file's path, length and time, and a file is read only when it is new or its length or time changed, for its
hashes and what it says of itself ([ImageMetadata.cs](../src/Retrocore.Hosting/ImageMetadata.cs)): a WOZ's `META`
title, subtitle, publisher, developer, year, side, the machines it runs on and the memory it needs (else its `INFO`
chunk's), a MOOF's `META`, a 2MG's comment and creator, and a disk's file system and volume from its catalog (DOS 3.3 and 3.2, ProDOS and
SOS, Pascal). A file whose bytes are in the cloud only, as OneDrive's files-on-demand keeps it, is listed and not read.
Browsing a library reads its index and `library.retrocore`, never its unchanged images; an item's keys go over what the
image says. The language server answers `retrocore/libraries/list` with the libraries
([MediaLibraries.cs](../src/Retrocore.Hosting/MediaLibraries.cs)), each with its `name`, `id`, `root`, `readOnly`
(marked so, or inside a library that is), `archive`, `compress` and `loadLocked`, and `retrocore/libraries/images` with the
images a drive takes (`formats`, the extensions without their dot) that a catalog machine runs (`machine`: an image that
names machines must name it), from every library or one (`library`), with each image given once, in its innermost
library: each with its `library`, `path`, `file`, `title` (its file's name without its extension when nothing gives
one), the metadata's keys, `sha256` and `sectorsSha256` once read, and `inCloud`. The other `retrocore/libraries/` requests are for the
extension's Libraries view: the titles, starting one, and adding a library ([TitleRequests.cs](../src/Retrocore.Hosting/TitleRequests.cs)).

#### Titles

`titles` say what a library's images are ([LibraryTitles.cs](../src/Retrocore.Hosting/LibraryTitles.cs)): each title a
work, its releases each an edition for one platform, and each release's images in order, all with an `id` of their own.
They make the file format 2; one without them stays format 1. A title goes over what its images say of themselves, and
an image's item over that. An image is found by its path, or by its hash once it has moved, and a shared library's image
keeps its new hash there when a machine saves it. [Libraries](Libraries.md) shows the file and the commands that write it.

#### Archives

A library is **shared** or an **archive**. A machine writes a shared library's disk in place, so every machine that uses
the disk sees what one saves; that is what a library is unless its `library.retrocore` says `"archive": true`. Machines
never write an archive. Saving a disk from one writes the machine's own copy, in the `Disks` folder beside its machine
file, or `Tapes`, and the disk follows that copy from then on. The save's answer gives the `copy`'s path, and says in
`notes` that the original stays as it is. Only a machine is held to this: a person or an agent can still add, edit and
remove an archive's images, unless `locations.json` marks the library `readOnly`.

The machine file remembers which image each copy is of, in `copies`
([MachineHome.cs](../src/Retrocore.Hosting/MachineHome.cs)), so an `insert` of the archive's image puts in the machine's
newest copy of it. Side 1 of a game comes back with the saved game on it. An `insert` with `original: true` puts in the
archive's image itself, and saving that makes another copy. Resetting the machine keeps its copies, and a recent quick
start that has any is not dropped when newer ones take its place. A machine with no machine file, or one that does not
write its file, has nowhere to keep a copy, so its save answers `readOnly` with the reason `archive`.

Nothing else a machine makes goes into an archive: a recording, a printer's output, a new blank image, a file for
memory a battery keeps and Save As are refused there, and a drive does not serve a folder in one, which it would write
into. A machine file in an archive or a read-only library launches and still keeps its own state, but makes no
copies. An image in a library inside
another belongs to the innermost, so a shared library can be inside an archive. A file whose own link, or a
folder's on its way, leads into an archive is treated as the archive's. While a `library.retrocore` cannot be opened, its library is taken for an archive,
and one that is not valid JSON is still an archive when its text says so.

A [compressed image](Libraries.md#compressed-libraries) in an archive goes into a drive as an unpacked copy in local data
(`Unzipped/Libraries`), which counts as the archive's image: machines never write it, a machine file names the archive's own
file with the unpacked image's hash, and a save makes the machine's own copy.

#### Adding a library

Retrocore Desktop lists a folder as a library with **Add Library...**, which is in its Settings view's **Libraries**, at
the end of a drive's Insert list and, as a button, beside **Libraries** in the media library
([LibraryFolders.cs](../src/Retrocore.Hosting/LibraryFolders.cs)). It asks whether a folder with no `library.retrocore`
is an archive or shared, and writes one that says so, named for the folder, with a number when another library has that
name. A folder that has its own `library.retrocore` is added as it is, unless another library has its name, which is
said. The folder then goes in `locations.json`'s `libraries`. Settings also makes a library an archive or shared, unless
it is read-only or in one that is, and takes one off the list, which leaves the folder and its images where they are; a
data folder's `Software` is always a library, so it cannot be taken off.

A `path` in `libraries` can also be a [.zip file](Libraries.md#packs) of a library
([LibraryPack.cs](../src/Retrocore.Hosting/LibraryPack.cs)), which is an archive and read-only. Its images are the files it
is unpacked to in local data, `Packs\`, so a drive has them as it has a folder's, and `retrocore/libraries/list` gives that
folder as its `root` and the file as its `zip`.

A drive's **Insert** in Retrocore Desktop lists the libraries' images as VS Code's does: the ones the drive takes and
the machine runs, found by title, tag or folder. It shows up to 200 rows and says how many more there are, which typing
finds. With none, the file dialog opens at once.

#### Reading and changing images

The language server also reads images for the extension's Disk Images view, any file by its full `path`, which needs no library
([MediaImages.cs](../src/Retrocore.Debug/Language/MediaImages.cs)): `retrocore/media/open` gives an image's `readings`,
each with its `format`, `notes` and `volumes`; `retrocore/media/list` a directory's `files`, both as `retrocore media
--json` gives them; `retrocore/media/view` a file's `text`; and `retrocore/media/copy` copies files of one or more images'
volumes to a local folder, or, with names that are `taken` there and no answer about them, gives the names and copies nothing. An image is read
again when its file's length or time changed, unless it has changes that are not saved, and let go with
`retrocore/media/close`, which drops those; with `discard` it stays open. For the editor of a file's bytes
([MediaImages.Bytes.cs](../src/Retrocore.Debug/Language/MediaImages.Bytes.cs)), `retrocore/media/disassemble` lists the bytes
it has now as instructions, and `retrocore/media/find` finds one among them.

These change an image ([MediaImages.Changes.cs](../src/Retrocore.Debug/Language/MediaImages.Changes.cs)), and give the
paths of the images `changed`: `retrocore/media/write` stores a file's `text`, or its `data` in base 64;
`retrocore/media/add` copies local `files` in, or files of the `sources` on images, which it can `move`, or tells a file it
`converts`, and then the names `taken`, and changes nothing until it has answers about them; `retrocore/media/change` does an
`action`: `delete`, `lock`, `unlock`, `rename` or `makeDirectory`; and `retrocore/media/step` undoes or redoes a change. An image's
file is only written by `retrocore/media/save`, together with those of the images that files moved to or from, which `retrocore/media/open`
gives as `together`. It gives a `conflict` when a file is another than was read, and writes none. Until
then the changes are also kept in local data, and `retrocore/media/open` brings them back after the server stopped.
`retrocore/media/kinds` lists the new images that `retrocore/media/create` makes.

A library `locations.json` marks `readOnly` has nothing written into it: its images load locked, but for an
[archive](#archives)'s, whose saves are the machine's own copies; a save over one or a
save as a new image in it answers `readOnly` with the reason `library`, a recording into it is refused, and its index is
in local data. That holds for every file under its folder, even one in a writable library inside it, and even when the
library is not used because another has its name, and a save or recording to a file whose own link leads into it is
refused too (links to folders are not followed); while `locations.json` cannot be read, which the libraries' list says,
no library is known to be read-only. An image in libraries one inside another is in the innermost. A library whose
`library.retrocore` says `"loadLocked": true` loads its disks locked. A save of an image in a writable library keeps its
new hash in the library's item for it, when it has one: the item at its path, or else one with the hash it had whose own
path names no file, as browsing finds a moved image's item; a note says when it cannot. A load, a save or a request for
the libraries reads `locations.json`'s marks again whenever its length or time changed, and the libraries'
`library.retrocore` files when they were last read more than a few seconds before. A drive's `readOnly` says what its
disk's load or last save found, or `library` once a save is refused for one, until the disk is saved or read again.

### The media history

Every disk and tape keeps a history of versions in local data, under `History\`, as Time Machine keeps a file's. A
session that keeps a recovery journal adds a version of each medium as it goes in (`inserted`, or `built` for a disk the
launch built), at each checkpoint that changed it (`checkpoint`), as the session stops (`stopped`), before a revert, a
restore or a discard drops it (`reverted`, `restored`, `discarded`), as the image explorer replaces it with its own
(`rewritten`), as the machine ejects it (`ejected`), after each save (`saved`), and as a launch rebuilds a disk the last
run changed (`rebuilt`, below); a disk put back from the journal is first kept as `recovered`. A version is a manifest
of 4 KB chunks of the medium's lossless snapshot, each chunk named by its SHA-256 and stored once, however many versions
and media share it. New chunks are durable before moving them into place; then the manifest is published under a
short store lock, which thinning and clearing take too. On local NTFS, the store can write the temporary chunks'
data and metadata separately, then flush their shared device cache once. If that fails, it flushes each file before
moving it. A chunk no manifest names
is removed only once it is an hour old. A version whose chunks are gone is listed with
`missing`, the count gone, and refused when read; the history is not failed by it. The history of an image follows its
path, so a disk inserted again goes on with it; Save As starts a new one. The off machine reads the history and never
adds to it.

A disk a launch built (a `dos` launch's, an Atari ST `executable`'s, an Alto `bcpl` program's, or a project target's booted image) has the history of its drive in that
machine, named by the launch's `recoveryId` and the drive's id; a `dos` launch's goes in locked. When a launch builds it
afresh and that history's newest version is one the last run changed (`checkpoint` or `stopped`), the last run's disk is
kept again as `rebuilt` before the fresh build's `built`, so it stays beside the build rather than going back in the
drive. The Debug Console says so, and the client is told by `retro/rebuilt`:

```json
{ "id": "disk1", "drive": "Drive 1", "built": "hello.s", "source": "C:\\work\\hello.s",
  "version": "20261204T101530123-3f9c1a2b", "history": "0a2d58d5ab87da65119d8ddabc22dac6" }
```

`built` and `source` are the file it was built from: a `dos` launch's source or program, a
`bcpl` program's first file, or a project target's image.
Only the disks the launch built count; a disk or tape with no image put in later, or a tape a project target boots,
is kept as `built` without this. The extension's notice says "Drive 1 has a fresh build of hello.s. The last run's
disk had changes; it is in History.", with **Save Disk As...**, which saves that `version` as `saveVersion` with a
`path` does (by default beside the source, named for the last run, in the drive's first save format: for a Disk II,
`hello-last-run.woz`), and **Show**, which reveals the drive's History row. Retrocore Desktop builds no
disks for its machines, so it has no such notice.

Thinning keeps every version from the last hour, the newest of each hour for the last day, of each day for the last
month and of each week before that; then, while the history is larger than its target (1 GB, or the `size` setting
in megabytes), it drops the oldest it may. It never drops a pinned version, one that a saved state needs, a
medium's newest, or the newest that is its image as loaded or saved; what must be kept past the target is reported as `over`. Stop waits for version writes, not
for a queued cleanup pass. The first history write of a session checks whether cleanup is due, so short sessions
do not leave it until Stop. The shared store records the last completed pass so hosts do not repeat a scan within
ten minutes.

The settings are Retrocore's roaming `settings.json`'s `media.history` (`enabled` and `size`), which owns them; VS Code
has no settings of its own for them. Every host reads the file itself: a debug session as it launches and with each
`retro/mediaHistory` request, the language server with each history request, and Retrocore Desktop as it starts, so a
change one writes reaches another at its next history request. In VS Code, the Drives view's clock turns the history on
or off and its gear sets the size, writing the file through the language server (`retrocore/settings/get` and
`retrocore/settings/set`, holding `settings.json.lock` while it writes, as Retrocore Desktop does), so they need the
language server; the extension reads the file again when its window comes back into focus. A file that cannot be read
leaves the settings as they were. Retrocore Desktop's Settings view's **History** and **History size** write it too. A
value in the file the setting cannot be is read as its default, and the file keeps everything else it holds.

A drive's `media` has `history`: `{ enabled, own, id }`, whether its disk keeps a history, the disk's own choice (null
to follow the setting) and the history's id. `retro/mediaHistory` (and the language server's
`retrocore/machine/history`, with `configuration`, `machineState` and `arguments`, for a machine while off) takes:

- `{ id }`: the drive's disk's versions, newest first, as `{ history, enabled, own, versions, unreadable, size, total }`,
  each version `{ id, when, why, machine, drive, disk, writeProtected, length, pinned, inState, label, image, differences,
  missing }`, where `differences` is what changed since the version before (`{ unit, count, summary }`, by `track` for
  WOZ, MOOF, DMK and STX, `block` for 2MG, `byte` for anything else), `size` the bytes this disk's history takes and `total`
  `{ bytes, target, over }` for the whole history;
- `{ id, compare: { version, with } }`, `with` being `disk`, `previous` or another version's id: `{ title, text,
  differences }`, the text a document listing each track or block that differs;
- `{ clearAll: true }`, which empties every medium's history. Each request, and each launch, reads the history's
  settings from `settings.json` again.

`retro/device` acts on a version, named by its `version` id:

```json
{ "id": "disk2", "action": "restoreVersion", "version": "20261204T101530123-3f9c1a2b" }
{ "id": "disk2", "action": "saveVersion", "version": "20261204T101530123-3f9c1a2b", "path": "before-format.woz" }
{ "id": "disk2", "action": "saveVersion", "version": "20261204T101530123-3f9c1a2b" }
{ "id": "disk2", "action": "pinVersion", "version": "20261204T101530123-3f9c1a2b", "pinned": true, "label": "before FORMAT" }
{ "id": "disk2", "action": "deleteVersion", "version": "20261204T101530123-3f9c1a2b" }
{ "id": "disk2", "action": "history", "enabled": false, "clear": true }
{ "id": "disk2", "action": "clearHistory" }
```

`restoreVersion` makes the drive's disk that version (Restore to Drive), changed against its image unless the version is
the image as it is, and answers `restored`. Where the session keeps the disk's history, the disk it replaces is kept in
the history first, and for `undo`, which puts it back without asking while the restored disk is unchanged; where it does
not, as on a machine while off or with the disk's history off, a changed disk is asked about first, answering `changed`
as an eject does, and a disk let go is kept for `undo` as a discard's is. `saveVersion` writes the version as `save`
writes the disk, with the same answers: to `path` (Save As...), or without one over the disk's own image (Restore to
Image), after which the disk is changed against the file. `pinVersion` pins or labels a version (an empty label removes
it), `deleteVersion` deletes one, `history` sets the disk's own choice (`enabled` true or false, or null to follow the
setting) and with `clear` empties its history, and `clearHistory` empties it. With its history off a disk keeps no
versions, while the journal still keeps it, a save still keeps one backup and Undo still works.

## A machine that is off

The language server, which is the same `Retrocore.Debug.dll`, describes and changes a machine with no debug
session, built as a launch builds it and never run:

- `retrocore/machine/describe` takes `{ "configuration": { launch arguments }, "machineState": { saved } }`, the
  saved machine being the `configuration` above.
- `retrocore/machine/change` takes the same, plus `"request": "hardware"` or `"device"` and `"arguments"`, which are
  what `retro/hardware` or `retro/device` would take, such as `{ "id": "slot5", "action": "addDiskII", "sectors": 16 }`
  or `{ "id": "slot5disk1", "action": "insert", "path": "games.dsk" }`.
  If creating a blank replaces a recovery snapshot for a launch without a machine file, the response includes
  `blankRecovery` (`drive` and `snapshot`). The `configuration` carries the exact snapshot to retire alongside the
  new attachment. The editor persists them together before sending `retrocore/machine/blankKept` with those fields
  and the `recoveryId`. If acknowledgment fails, the next off-machine build or launch retries retirement before
  restoring recovered media; it reports an error rather than mounting the old snapshot if retirement still fails.
  A machine file likewise saves the attachment and the retirement together before updating the journal.

Both answer as `retro/devices` does, with the new saved machine as `configuration`, and add `problems`: what of the
saved machine could not be restored, such as a disk image that no longer exists. Nothing is kept between requests, so
the saved machine the editor holds is all of an off machine's state, and launching with it as `machineState` boots
the machine as it was described. A configuration with a `machineFile` takes the machine, its cards and media from the
file instead, with no `machineState`, and a change is written into the file, or `problems` says why it is not. A
configuration with a `recoveryId` also has the disks its journal kept, put back as
a launch puts them (unless a running session has the journal); a change goes through media's steps and answers as
`retro/device` and `retro/hardware` do, so a kept disk saves there, and is asked about before an eject or insert takes
it out, and the journal then drops a disk saved or let go. A launch image that is gone, of a disk the journal kept,
leaves its drive empty for the kept disk where leaving it out does (an image in a list such as `disks`, a tape's, or
an Apple II's `diskImage`, whose card stays, empty: the Retrocore Block Controller for a block image, unless
`diskController: "diskII"`, or `diskBootRom` with no `diskController`, gave the image to the Disk II, which stays
instead, as it does for a floppy; an Apple IIgs's `diskImage`, unless a `.woz`, `.moof`, `.do`, `.nib` or flux capture, leaves an empty Retrocore Block Controller); the disk shows its image as deleted and saves as another
image or, once asked, over where it was, and `problems` says the image is gone. A launch does the same, saying in the
Debug Console that the image is gone, unless another running session has the journal. Any other gone image still
fails the machine, as would a gone ROM: one the journal keeps nothing of, an Atari's `executable`, or a ProFile's. A disk let go of off has no Undo, as the
machine is built for each request. Game controllers are not opened while off; the game port's or the joysticks' row
says they are read while it runs. `tools/Test-OffMachine.mjs` checks that each machine lists the same hardware and
devices off as launched.

## The Machine and Drives views

Retrocore has its own icon in the activity bar, a small computer, which opens three views: Machine, Drives and
Machines.

With no Retrocore session, the views show a machine that is off ([offMachine.ts](../extension/src/offMachine.ts)):
the one last started, or the one **Switch Machine…** (`⇄` in the Machine view's title bar) or the Machines view picks:
the starred machines and those opened last, the workspace's launch configurations and the catalog's machines. The language server
describes it ([A machine that is off](#a-machine-that-is-off)) when either view comes into sight, so a closed
sidebar builds nothing. Its header says `off` with a dark screen, and its cards and media change as a running
machine's do, except that a tape cannot record and there is no changed disk to save.

Its **Settings**, the first rows under it, are the catalog's choices for the machine
([machines.ts](../extension/src/machines.ts)), the ones **Start Machine → Options…** offers; a launch.json entry that
leaves out its model is matched as the host reads it. While off, clicking one picks its value. The change goes where the
machine came from: its machine file, or the one its launch runs (a setting the launch gives itself is refused, as it
would win over the file, and a project target's launch of it takes none here), a setup the catalog gave, the launch.json
configuration (written there, its variables kept), or the configuration itself. Before it, the saved machine is cut down
to what differs from the machine its old settings give by themselves, so the new setting takes effect while the cards
and media someone added stay on top of it; what no longer fits is reported. While running, the settings show the
session's own values and do not change. Each change is saved in its machine file, or as its launch configuration's saved
machine, which its next launch restores; its `▶` starts it as it came (its machine file, a setup as a new quick start,
the launch.json configuration, or the configuration itself). When a session ends, the views show its machine off, with
what changed while it ran. A saved disk that can no longer be restored is reported once, and a machine that cannot be
built says why at the top of the Machine view. When no machine is selected, the Machine view's welcome text offers
**Start Machine** and **Select Machine**; its **...** menu always has **Start Machine…** and **Start Last Machine**.

While a Retrocore session runs, the **Machine** view is headed by the machine itself, such as `Apple IIe` with
`Enhanced, 65C02 · running`: its screen icon is lit while it runs and dark while it is stopped in the debugger.
Under it is the installed hardware, slot by slot, empty slots dimmed and a slot with drives saying how many. Below
the machine is **BASIC program** when the machine has a supported BASIC (showing the active dialect and line
count, and opening **Retrocore: Open BASIC Program** when clicked). Hovering a row says what it does and which
launch option installs it.

The **Drives** view lists each card or option that has drives, with its drives under it: Slot 6's Disk II drives
under Slot 6, the Model I's drives under its disk controller. Each drive shows its media, its head or tape
position and what it is doing, such as `newdos.dsk · track 17 sector 4 · reading`, and its image's state: `read-only
image`, `image changed on disk` or `image deleted`. Its icon is its own kind of drive (a 5.25-inch, 3.5-inch or 8-inch
floppy, a hard disk or a tape), in green while it reads, red while it writes and yellow while it seeks, and dimmed
while the drive is empty. A disk the machine cannot write says `write-protected`. The pictures are the ones Retrocore
Desktop draws. A printer with paper has its own picture too, and a port whose output only goes to a file has a plain
one. At the row's end, as Git marks a file, `●` is a disk changed and not saved, and `⚠` an image changed on disk since
the disk matched it, or a changed disk the recovery journal does not keep (`not kept for recovery`, such as a disk the
launch built, or every changed disk in a drive of a session that keeps no journal), whose changes Stop or a crash loses
unless it is saved first. Expanding a drive lists its state and metadata; hovering it says the image, whether it
changed, when the image changed and when it was read, the lock and where the head is. The view's badge counts the disks
changed and not yet saved to their images.

A drive's inline buttons, icons with tooltips, insert media (the libraries' images the drive takes and a catalog machine
runs, each once, in its innermost library, in a quick pick found by title, tag or folder, with **Open File...** first
for an open dialog filtered to its formats; the pick shows at once, busy while the libraries are read, and the dialog
opens in its place when no library has an image) or record to a new tape in an empty drive; in a full one, the lock
toggle, which shows the lock as it is ("Write-Protected (Click to Allow Writes)"), **Save** for a changed disk, and
eject. Its menu has **Save**, **Save As...**, **Insert...**, **Eject**, and **Lock** or **Unlock**. Save writes the
disk's own image at once and says so in the status bar for five seconds, and asks only when something is off: a format
that cannot hold all of the disk lists what it would lose and offers **Save as WOZ...** (DMK, 2MG, STX, a Spectrum +3's or CPC's `.dsk`) or **Save Anyway**;
an image changed on disk since the disk was read says when, and offers **Save As...**, the default, or **Overwrite**,
keeping the file's changes as a backup (the row's button says it will ask); a read-only file offers **Save As...** or
**Make Writable and Save**; an image in a read-only library, an image that can only be read, or a disk a
launch built, offers **Save As...**, which is then the row's button. A disk from an [archive](#archives) is saved to the
machine's own copy without asking, and a notification says so and offers **Use Original** when an insert put a copy in. Save As...'s dialog title says that a file it
replaces is kept as a backup. For a machine file, a recent quick start's only for a disk from an archive,
**Save As...** starts in the machine's `Disks` folder, or `Tapes` for a tape, and recording a tape in its `Tapes`
folder; the folder is made for the dialog, and removed after when it is still empty and the file chosen is not in it. A
machine file with no language server, or a launch's relative one with no folder, starts Save As... beside its image, and
a recording where the dialog would. **Revert to Image** in the drive's menu, and in the prompt for an image changed on
disk, reads the image again without asking, and a notification offers **Undo**, saying how many sectors or blocks were
dropped; ejecting a changed disk, inserting over it or undoing over it asks **Save**, **Save As...** or **Discard**,
saying what the machine changed, and a discard offers **Undo**. For an image changed on disk, neither gives a count. A
changed disk's tooltip says what changed once the pointer is on it. A disk the machine ejected with changes stays
under its drive as an **Ejected** row, with **Save**, **Insert Again** and **Discard**, until it is saved or let go;
the drive's row opens by itself when the disk is first shown, here and in Retrocore Desktop. A session that ends with
disks not saved says which, and that they are kept for the launch configuration's next launch, which puts them back in
their drives still changed; its notice offers **Save All**, **Review** (the machine while off, whose drives show them
as kept from the last run, to save there) and **Discard**. As the extension starts, a session of the workspace's that
did not stop cleanly is offered with **Recover**, **Review** and **Discard**. A slot's inline buttons in the Machine
view add or remove cards. The Machine view's title bar opens memory (**Retrocore: Open Memory...**) and refreshes both
views, and its **...** menu resets a launch configuration's saved cards and media (**Retrocore: Reset Saved
Machine...**) and keeps the machine shown as a machine file (**Save as Machine...**). The views redraw at most ten
times a second.

The **Machines** view ([machineFiles.ts](../extension/src/machineFiles.ts), the entry in
[machineEntry.ts](../extension/src/machineEntry.ts)) lists the machine files the language server's machine library
gives (`retrocore/machines/list`, [MachineLibrary.cs](../src/Retrocore.Hosting/MachineLibrary.cs)): under
**Starred**, the ones whose ids `settings.json`'s `machines.starred` lists; under each data folder, its `Machines`;
under **Workspace**, the workspace's `*.machine.retrocore` files that VS Code's file search finds; and under
**Recent** (`opened`), the quick starts in local data's `Recent\` and the ten other machines opened last, the last
opened first; a machine that is listed elsewhere too is in both places. Clicking one sets it up off, with its file's launch
as the off machine's configuration; its ▶ starts it. Either moves it first in Recent (`used`, which dates a quick start's folder, and marks another machine's id
in local data). **Start Machine** makes each machine it starts a quick start (`create` with `recent`) and launches its
file, and lists the starred machines and five recent ones before the catalog; **Start Last Machine** starts the
machine file started last, else the newest. Off, a change to the cards and media is written into the file, as a machine file's launch writes it, and a
setting is written to its options through `update`, keeping the cards and media that differ from what the setup
gives (`changesFrom`). The machine library keeps the last ten quick starts, and besides them any whose journal keeps
anything.

**Save as Machine...** keeps the machine shown: a quick start moves into the default data folder under the name given
(`keep`), its id and so its journal with it; another machine, a launch configuration's or a setup's, is made a machine
file there with its setup and its cards and media (`create`). A launch.json machine asks whether its entry should launch
the file from then on: yes keeps beside `machineFile` what the file has no place for, such as how it debugs and its own
ROMs or files (which the host takes as overrides), and gives the file the configuration's recovery id, so the disks its
journal keeps go with it; no leaves the entry and gives the file an id of its own, as a setup's or another
configuration's machine gets, since they keep launching with theirs. A project target's machine names its file in its
project instead. A quick start's stop notice, when its disks are not saved, offers Save as Machine... too. **New
Machine...** makes a catalog machine in the default data folder. Renaming, describing and the star go through `update`
and `star`; **Remove** moves the machine's folder, when it is its own, or its file to the trash, and asks before
deleting it outright where there is no trash; a folder that holds another machine file is not its own. A running machine
is not renamed or removed.

The Machine view's star, on the machine's row, stars the machine shown, or unstars it. A machine that is not a
machine file yet is saved as one first, as Save as Machine... saves it. As the extension starts, a crashed machine
file's journal is offered by the `machineFile` its `session.json` names, when the file still has its id, whichever
workspace launched it; a file kept or renamed since is found where this workspace last saw it, and in another
workspace, only once it is started again.

Retrocore Desktop ([MachineSession.cs](../src/Retrocore.Desktop/MachineSession.cs)) shows one machine file at a time:
the one it is given (`retrocore-desktop <file>`, the command its file association runs on Windows for a `.retrocore`
file, as Windows reads a machine file's extension from its last dot; one that is not a machine file, as a library's
`library.retrocore`, is said and not opened; a disk, tape, cartridge or program starts in the machine it is for), else the one it showed last, or
the last quick start that is free when another window has that one, else a new quick start of the Apple IIe;
local data's `desktop.json` names it and the machines set aside. **Start Machine**, **New Machine** and `--machine`
make a new recent quick start; the one left is set aside while its journal keeps anything, offered as the app starts
with **Show It** and **Discard**. Nothing starts by itself: a plain launch opens the Machine view with the last
machine set up, off, or the **Machine Library** when there is none or another window has it; a file or `--machine` opens the Machine view with
it off; `--start` starts it. Off, a setting is written into the file's options and the cards and media into its state, as the extension's off machine writes
them. The **Machine Library** view has **New Machine** and **Open Machine File** in its header, then **Recent** (the machines
opened last, quick starts and saved ones), **Starred** and **Saved** (each data folder's `Machines`, in a box of its own), each
with its star; clicking one shows it and switches to the Machine view, and its menu has **Open Machine** and, for
a quick start, **Save as Machine...**, which moves it into the data folder picked, under the name given (`keep`); the
one shown is moved only while off, and the app then offers to copy the images it uses from elsewhere into its folder. A
machine not saved yet, a quick start, has a dot after its name in the library and in the Machine view, and
a save action in the library and in the Machine view's **...** menu. A machine left for another, running or not, is kept in its file as it is first.
Save As and a tape's Record start in a machine file's `Disks` or `Tapes` folder, a quick start's only for a disk from an
archive, as the
extension's do. Saved has **Refresh**, and the **...** menu beside the machine's name has Open Machine File... and Save as
Machine... too. The star is there too, as on the extension's Machine view.

VS Code opens Run and Debug as a session starts and when it breaks (its `debug.openDebug` setting). When that
takes the sidebar from the Retrocore views within a moment of a Retrocore session starting or stopping, the
extension reveals the Machine view again without focusing it, so the keyboard stays with the display panel or the
editor.
