# Conversion logs

What was decided for each source converted to the maintained style, and why: the precedents later conversions
follow. The method and the general rules are in [ConvertingSources.md](../ConvertingSources.md); the style itself
in [AssemblyStyle.md](../AssemblyStyle.md).

| Source | Status | Log |
| --- | --- | --- |
| The Apple II Monitor (`Roms/System/Monitor.asm` and `Monitor/`) | Converted | [Monitor.md](Monitor.md) |
| The Apple IIgs Monitor (`Roms/System/Apple2gsMonitor.asm` and `Apple2gsMonitor/`) | Written in the style | [Apple2gsMonitor.md](Apple2gsMonitor.md) |
| The Apple IIgs 80-column firmware (`Roms/System/Apple2gsFirmware.asm` and `Apple2gsFirmware/`) | Written in the style | [Apple2gsFirmware.md](Apple2gsFirmware.md) |
| The Apple IIgs firmware's functions (`Roms/System/Apple2gsFunctions.asm`, `Apple2gsSamples.asm` and their folders) | Written in the style | [Apple2gsFunctions.md](Apple2gsFunctions.md) |
| The Apple IIgs serial firmware (`Roms/System/Apple2gsSerial.asm` and `Apple2gsSerial/`) | Written in the style | [Apple2gsSerial.md](Apple2gsSerial.md) |
| The Apple IIgs 3.5-inch disk firmware (`Roms/System/Apple2gsDisk35.asm` and `Apple2gsDisk35/`) | Written in the style | [Apple2gsDisk35.md](Apple2gsDisk35.md) |
| The Apple IIgs SmartPort firmware (`Roms/System/Apple2gsSmartPort.asm` and `Apple2gsSmartPort/`) | Written in the style | [Apple2gsSmartPort.md](Apple2gsSmartPort.md) |
| The Apple IIgs self-test (`Roms/System/Apple2gsSelfTest.asm` and `Apple2gsSelfTest/`) | Written in the style | [Apple2gsSelfTest.md](Apple2gsSelfTest.md) |
| The Apple IIgs Memory Manager, RAM disk and Memory Peeker (`Roms/System/Apple2gsMemory.asm` and `Apple2gsMemory/`) | Written in the style | [Apple2gsMemory.md](Apple2gsMemory.md) |
| The Apple IIgs Toolbox in bank `$FE`, with ROM 03's parts in other banks (`Roms/System/Apple2gsToolbox.asm`, `Apple2gsSane.asm`, `Apple2gsScheduler.asm`, `Apple2gsToolCalls.asm`, `Apple2gsToolLocator.asm` and their folders) | Written in the style | [Apple2gsToolbox.md](Apple2gsToolbox.md) |
| The Apple IIgs tool sets in ROM 03 (`Roms/System/Apple2gsLineEdit.asm`, `Apple2gsDialogManager.asm`, `Apple2gsScrapManager.asm`, `Apple2gsFontManager.asm`, `Apple2gsListManager.asm`, `Apple2gsWindowManager.asm`, `Apple2gsMenuManager.asm`, `Apple2gsControlManager.asm` and their folders) | Written in the style | [Apple2gsToolSets.md](Apple2gsToolSets.md) |
| The Apple IIgs AppleTalk code (`Roms/System/Apple2gsAppleTalk.asm` and `Apple2gsAppleTalk/`) | Written in the style | [Apple2gsAppleTalk.md](Apple2gsAppleTalk.md) |
| The Apple IIgs sound tools (`Roms/System/Apple2gsSound.asm` and `Apple2gsSound/`) | Written in the style | [Apple2gsSound.md](Apple2gsSound.md) |
| The Apple IIgs Apple Desktop Bus tools (`Roms/System/Apple2gsAdb.asm` and `Apple2gsAdb/`) | Written in the style | [Apple2gsAdb.md](Apple2gsAdb.md) |
| The Apple IIgs keyboard microcontroller's firmware (`Roms/System/Apple2gsMicrocontroller.asm` and `Apple2gsMicrocontroller/`) | Written in the style | [Apple2gsMicrocontroller.md](Apple2gsMicrocontroller.md) |
| The Apple IIgs slot pages (`Roms/System/Apple2gsSlots.asm` and `Apple2gsSlots/`) | Written in the style | [Apple2gsSlots.md](Apple2gsSlots.md) |
| The IIe's shared equates (`Roms/System/IIeEquates.asm`) | Converted | [IIeEquates.md](IIeEquates.md) |
| The IIe internal firmware (`Roms/System/Firmware.*`) | Converted | [Firmware.md](Firmware.md) |
| The Apple IIc's firmware (`Roms/System/Apple2cFirmware.asm` and `Apple2cFirmware/`), and the second bank of the later ROMs (`Apple2cSecondBank.asm`, `Apple2cSecondBank/` and `Apple2cPlus/`) | Written in the style | [Apple2cFirmware.md](Apple2cFirmware.md) |
| Microsoft 6502 BASIC (`src/Retrocore.Basic/Roms/Microsoft6502Basic/MsBasic.*`, with AppleSoft's `src/Retrocore.Machines.Apple2/Roms/AppleSoft` and PET BASIC's `src/Retrocore.Machines.Commodore/Roms/Basic`) | Converted | [Basic.md](Basic.md) |
| DOS 3.3 and 3.2 (`Roms/Dos/`), with Boot13 and MasterCreate | Converted | [Dos.md](Dos.md) |
| SoftCard CP/M 2.20 and 2.20B's boot sector, loader and BIOS, the 6502's half and the Z80's (`Roms/SoftCard/`) | Written in the style | [SoftCard.md](SoftCard.md) |
| The ProFile card's and the Retrocore Block Controller's firmware (`Roms/ProFile.rom.asm`, `Roms/BlockController.rom.asm`) | Converted | [BlockDeviceFirmware.md](BlockDeviceFirmware.md) |
| The Disk II boot ROMs and sequencers (`Roms/DiskII/`), with the language card finder | Converted | [DiskII.md](DiskII.md) |
| The Apple II character generators (`Roms/System/CharacterGenerator.asm`) | Converted | [CharacterGenerator.md](CharacterGenerator.md) |
| The mouse card's firmware (`Roms/Mouse.rom.asm` and Apple's `Roms/Mouse/MouseInterface.asm`) | Converted | [Mouse.md](Mouse.md) |
| The Super Serial Card's firmware (`Roms/SuperSerial/`) | Written in the style | [SuperSerial.md](SuperSerial.md) |
| The Apple II SCSI Card's firmware (`Roms/Scsi/`) | Written in the style | [Scsi.md](Scsi.md) |
| Integer BASIC, with the floating point, the Mini-Assembler and SWEET16 (`Roms/IntegerBasic/`) | Converted | [IntegerBasic.md](IntegerBasic.md) |
| Programmer's Aid #1 (`Roms/ProgrammersAid/`) | Converted | [ProgrammersAid.md](ProgrammersAid.md) |
| The 3.5 disk controller (`Roms/Disk35/`, Apple's EPROM, and the emulator's `Roms/Disk35.rom.asm`) | Converted | [Disk35.md](Disk35.md) |
| Apple III Business BASIC (`src/Retrocore.Machines.Apple3/Roms/BusinessBasic/`), as its own source (the shared Microsoft modules not used yet) | Converted | [BusinessBasic.md](BusinessBasic.md) |
| CP/M 2.2 for the Kaypro II: the CCP, the BDOS, Kaypro's BIOS and the boot record (`src/Retrocore.Machines.Kaypro/Roms/Cpm/`) | Written in the style | [Cpm.md](Cpm.md) |
| MBASIC 5.21 for CP/M (`src/Retrocore.Machines.Kaypro/Roms/Mbasic/`), with Microsoft's names and where each came from | Converted | [Mbasic.md](Mbasic.md) |
| The TRS-80 Model 100's and Tandy 102's ROM (`src/Retrocore.Machines.Trs80Model100/Roms/`), named in part | Named in part, not converted | [Model100.md](Model100.md) |
| Apple Pascal 1.1's interpreter, SYSTEM.APPLE (`src/Retrocore.Pascal/Sdk/Interpreter/1.1/`) | Converted | [PascalInterpreter.md](PascalInterpreter.md), [renames](PascalInterpreterRenames.md) |
| Apple III Pascal 1.0's, 1.1's and 1.2's interpreter, SOS.INTERP, and the SOS 1.0, 1.1 and 1.3 System Utilities' (`src/Retrocore.Pascal/Sdk/Interpreter/apple3/`) | Written in the style | [Apple3PascalInterpreter.md](Apple3PascalInterpreter.md) |
| Apple Pascal 1.3's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.3/`) | Converted | [PascalCompiler13.md](PascalCompiler13.md), [renames](PascalCompiler13Renames.md) |
| Apple Pascal 1.2's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.2/`) | Converted | [PascalCompiler12.md](PascalCompiler12.md), [renames](PascalCompiler12Renames.md) |
| Apple Pascal 1.1's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.1/`) | Converted | [PascalCompiler11.md](PascalCompiler11.md), [renames](PascalCompiler11Renames.md) |
| Apple Pascal 1.0's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.0/`) | Converted | [PascalCompiler10.md](PascalCompiler10.md), [renames](PascalCompiler10Renames.md) |
| Apple III Pascal 1.2's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.2/`) | Converted | [PascalCompilerIII12.md](PascalCompilerIII12.md), [renames](PascalCompilerIII12Renames.md) |
| Apple III Pascal 1.1's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.1/`) | Converted | [PascalCompilerIII11.md](PascalCompilerIII11.md), [renames](PascalCompilerIII11Renames.md) |
| Apple III Pascal 1.0's Compiler, SYSTEM.COMPILER (`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.0/`) | Converted | [PascalCompilerIII10.md](PascalCompilerIII10.md) |
| The VIC-20's BASIC, kernal and character ROM (`src/Retrocore.Machines.Commodore/Roms/Vic20/`) | BASIC, the kernal and the character ROM converted | [Vic20.md](Vic20.md), [kernal renames](Vic20KernalRenames.md) |
| The 64's BASIC, kernal and character ROM (`src/Retrocore.Machines.Commodore/Roms/C64/`) | BASIC, the kernal and the character ROM converted | [C64.md](C64.md), [kernal renames](C64KernalRenames.md) |
| The 128's ROMs (`src/Retrocore.Machines.Commodore/Roms/C128/`) | The character ROM converted; BASIC 7.0, the monitor, the kernal, the screen editor and the Z80 BIOS to come | [C128.md](C128.md) |
| The 1541's and 1540's DOS (`src/Retrocore.Machines.Commodore/Roms/Serial/Dos1541.*`) | Converted | [Dos1541.md](Dos1541.md), [renames](Dos1541Renames.md) |
| The 1571's and the 1581's DOS (`src/Retrocore.Machines.Commodore/Roms/Serial/Dos1571.*`, `Dos1581.*`) | Converted | [C128.md](C128.md) |
| The 4040's DOS 2.0, the drives' controller ROMs and GCR PROM (`src/Retrocore.Machines.Commodore/Roms/Ieee488/`) | Converted | [Dos4040.md](Dos4040.md), [renames](Dos4040Renames.md) |
| The 2040's DOS 1.2 (`src/Retrocore.Machines.Commodore/Roms/Ieee488/Dos2040*.asm`) | Converted | [Dos2040.md](Dos2040.md) |
| The Color Computer's Deluxe RS-232 Program Pak's terminal ROM (`src/Retrocore.Machines.Coco/Roms/Rs232Pak*.asm`) | Converted | [Rs232Pak.md](Rs232Pak.md) |
| The Lisa 2's boot ROM, revision H (`src/Retrocore.Machines.Lisa/Roms/BootRom*.asm`) | Converted | [LisaBootRom.md](LisaBootRom.md) |
| The Atari ST's keyboard's program (`src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard*.asm`) | Written in the style | [IntelligentKeyboard.md](IntelligentKeyboard.md) |
| The first Atari STs' boot ROM (`src/Retrocore.Machines.AtariST/Roms/BootRom.asm`) | Written in the style | [AtariStBootRom.md](AtariStBootRom.md) |
| The Atari ST's TOS 1.00, 1.02, 1.04, 1.06, 1.62, 2.05 and 2.06 (`src/Retrocore.Machines.AtariST/Roms/Tos*.asm`) | Written in the style: the whole ROMs | [AtariStTos.md](AtariStTos.md) |
| The Macintosh Plus's ROM, revision 3, and 1 and 2 by a switch (`src/Retrocore.Machines.Macintosh/Roms/PlusRom*.asm`) | Written in the style: the whole ROM, with its drivers, definition procedures and packages | [MacPlusRom.md](MacPlusRom.md) |
| The Macintosh 128K's and 512K's ROM, one source with a switch (`src/Retrocore.Machines.Macintosh/Roms/Rom64K*.asm`) | Written in the style: the whole ROM | [Mac64KRom.md](Mac64KRom.md) |
| The Macintosh SE's, SE FDHD's and Classic's ROMs, with the Plus's files where they are mostly the same (`src/Retrocore.Machines.Macintosh/Roms/SeRom*.asm`), and its Apple Desktop Bus transceiver's firmware (`AdbTransceiver.asm`) | Written in the style: all three ROMs, the Classic's but for the startup disk in it, and the firmware | [MacSeRom.md](MacSeRom.md) |
| Apple's driver for the Macintosh's SCSI hard disks, version 7.3.5 (`src/Retrocore.Machines.Macintosh/Roms/ScsiDriver*.asm`) | Written in the style: the whole driver | [MacScsiDriver.md](MacScsiDriver.md) |
| The TI-99/4A's and the TI-99/4's console ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99Console.asm`) | Written in the style | [Ti99Console.md](Ti99Console.md) |
| The TI-99/4A's and the TI-99/4's console GROM 0 (`src/Retrocore.Machines.Ti99/Roms/Ti99Monitor.asm`), in GPL | Written in the style | [Ti99Monitor.md](Ti99Monitor.md) |
| The TI-99/4A's and the TI-99/4's console GROMs 1 and 2, TI BASIC (`src/Retrocore.Machines.Ti99/Roms/Ti99Basic.asm`), in GPL | Written in the style | [Ti99Basic.md](Ti99Basic.md) |
| The TI-99/4A's disk controller's ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99Disk.asm`) | Written in the style | [Ti99Disk.md](Ti99Disk.md) |
| The TI-99/4A's RS232 card's ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99Rs232.asm`) | Written in the style | [Ti99Rs232.md](Ti99Rs232.md) |
| The TI-99/4A's disk controllers by CorComp, their ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99CorComp.asm`) | Written in the style | [Ti99CorComp.md](Ti99CorComp.md) |
| The TI-99/4A's disk controller by Myarc, the DDCC-1's ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99Myarc.asm`) | Written in the style | [Ti99Myarc.md](Ti99Myarc.md) |
| Myarc's Hard and Floppy Disk Controller's ROM, for the TI-99/4A (`src/Retrocore.Machines.Ti99/Roms/Ti99Hfdc.asm`) | Written in the style | [Ti99Hfdc.md](Ti99Hfdc.md) |
| The TI-99/4A's Speech Synthesizer's vocabulary (`src/Retrocore.Machines.Ti99/Roms/Ti99Speech.asm`) | Written in the style | [Ti99Speech.md](Ti99Speech.md) |
| The TI Extended BASIC cartridge's GROMs and ROM (`src/Retrocore.Machines.Ti99/Roms/Ti99ExtendedBasic.asm`, `Ti99ExtendedBasicRom.asm` and what they include) | Written in the style | [Ti99ExtendedBasic.md](Ti99ExtendedBasic.md) |
| TI's P-Code card for the TI-99/4A: the interpreter in its ROMs (`src/Retrocore.Machines.Ti99/Roms/Ti99PcodeInterpreter.asm`) and the UCSD p-System's operating system in its GROMs (`Ti99PcodeSystem.asm` and what it includes) | Written in the style | [Ti99Pcode.md](Ti99Pcode.md) |
| The firmware of the IMSAI's FIF floppy system (`src/Retrocore.Machines.Imsai/Roms/Fifware*.asm`) | Written in the style | [Fifware.md](Fifware.md) |
| The firmware and character generator of the IMSAI's VIO-C video board (`src/Retrocore.Machines.Imsai/Roms/Vio*.asm`) | Written in the style | [Viorom.md](Viorom.md) |
| IMSAI's Self-Contained System, SCS-1 (`src/Retrocore.Machines.Imsai/Roms/Scs1*.asm`) | Written in the style | [Scs1.md](Scs1.md) |
| IMSAI's 4K BASIC, and its 8K BASIC with the switch for 9K (`src/Retrocore.Machines.Imsai/Roms/Basic4K*.asm`, `Basic8K*.asm`) | Written in the style | [ImsaiBasic.md](ImsaiBasic.md) |
| BOOT and the BIOS of IMSAI's CP/M 1.31 (`src/Retrocore.Machines.Imsai/Roms/Cpm*.asm`) | Written in the style | [ImsaiCpm.md](ImsaiCpm.md) |
| The IBM PC's BIOS, in three versions, the PC XT's, in two, and the display adapters' characters (`src/Retrocore.Machines.Pc/Roms/`) | Written in the style | [PcBios.md](PcBios.md) |
| The IBM PC's Cassette BASIC, C1.00, C1.10 and the PCjr's (`src/Retrocore.Machines.Pc/Roms/Basic/`) | Written in the style | [CassetteBasic.md](CassetteBasic.md) |
| The PC XT's BIOS of 1986, in two versions, and its Fixed Disk Adapter's of 1985 (`src/Retrocore.Machines.Pc/Roms/XtBios/`, `FixedDisk1985/`) | Written in the style | [XtBios.md](XtBios.md) |
| The IBM PC AT's BIOS, in three versions (`src/Retrocore.Machines.Pc/Roms/AtBios/`) | Written in the style | [AtBios.md](AtBios.md) |
| The PCjr's BIOS (`src/Retrocore.Machines.Pc/Roms/Pcjr/`) | Written in the style | [PcjrBios.md](PcjrBios.md) |
| The Tandy 1000's and 1000 SX's BIOSes and characters (`src/Retrocore.Machines.Tandy1000/Roms/`) | Written in the style | [Tandy1000Bios.md](Tandy1000Bios.md) |
| The Tandy 1000's hard disk card's BIOS (`src/Retrocore.Machines.Pc/Roms/HardDisk/`) | Written in the style | [HardDiskBios.md](HardDiskBios.md) |
| The BIOS of the PC XT's Fixed Disk Adapter, of 1982 (`src/Retrocore.Machines.Pc/Roms/FixedDisk/`) | Written in the style | [FixedDiskBios.md](FixedDiskBios.md) |
| The BIOS of the IBM PC's Enhanced Graphics Adapter (`src/Retrocore.Machines.Pc/Roms/Ega/`) | Written in the style | [EgaBios.md](EgaBios.md) |
| The BIOS of IBM's VGA card for the PC (`src/Retrocore.Machines.Pc/Roms/Vga/`) | Written in the style | [VgaBios.md](VgaBios.md) |
| The firmware and character generator of Videx's Videoterm (`src/Retrocore.Machines.Apple2/Roms/Videoterm/`) | Written in the style | [Videoterm.md](Videoterm.md) |
| The ZX Spectrum 16K's and 48K's ROM (`src/Retrocore.Machines.Spectrum/Roms/`) | Written in the style | [Spectrum.md](Spectrum.md) |
| The ZX Interface 1's ROM, in its two versions (`src/Retrocore.Machines.Spectrum/Roms/Interface1/`) | Written in the style | [Interface1.md](Interface1.md) |
| The Jupiter Ace's ROM (`src/Retrocore.Machines.JupiterAce/Roms/`) | Written in the style | [JupiterAce.md](JupiterAce.md) |
| The ZX80's ROM (`src/Retrocore.Machines.Zx81/Roms/Zx80/`) | Written in the style | [Zx80.md](Zx80.md) |
| The ZX81's ROM, in its three versions, and the Timex Sinclair 1500's (`src/Retrocore.Machines.Zx81/Roms/`) | Written in the style | [Zx81.md](Zx81.md) |
| The MSX's ROM, the BIOS and MSX BASIC of the Spectravideo SVI-728, Yamaha CX5M, Philips NMS 8250, Panasonic FS-A1WX and FS-A1ST (`src/Retrocore.Machines.Msx/Roms/Msx.asm`) | Written in the style | [Msx.md](Msx.md) |
| The ROMs of four MSX disk interfaces, with MSX-DOS 1 and Disk BASIC (`src/Retrocore.Machines.Msx/Roms/DiskRom.asm`) | Written in the style | [MsxDisk.md](MsxDisk.md) |
| The extension ROM of the MSX2 Philips NMS 8250, the MSX2+ Panasonic FS-A1WX and the MSX turbo R FS-A1ST (`src/Retrocore.Machines.Msx/Roms/ExtensionRom.asm`) | Written in the style | [MsxExtension.md](MsxExtension.md) |
| MSX-DOS2 in the Panasonic FS-A1ST, with Disk BASIC and the driver (`src/Retrocore.Machines.Msx/Roms/MsxDos2.asm`) | Written in the style | [MsxDos2.md](MsxDos2.md) |
| The Kanji driver, FM music and Kanji ROM of the Panasonic FS-A1WX and FS-A1ST (`src/Retrocore.Machines.Msx/Roms/`) | Written in the style | [MsxPanasonic.md](MsxPanasonic.md) |
| The Amstrad CPC 464's, 664's and 6128's firmware, Locomotive BASIC and the disk drives' ROM with AMSDOS (`src/Retrocore.Machines.Cpc/Roms/`) | Written in the style: the whole ROMs | [AmstradCpc.md](AmstradCpc.md) |
| The Altair 8800's boot PROMs (`src/Retrocore.Machines.Altair/Roms/Dbl.asm`, `Mdbl.asm`, `Dbl33.asm`, `Mbl.asm`, `Hdbl.asm`) | Converted | [AltairProms.md](AltairProms.md) |
| The boot PROM of North Star's MDS-A disk controller (`src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm`) | Written in the style | [NorthStarBoot.md](NorthStarBoot.md) |
| The Sol-20's SOLOS 1.3 ROM (`src/Retrocore.Machines.Sol/Roms/Solos.asm`) | Written in the style | [Solos.md](Solos.md) |
| OS7, the ColecoVision's and the Adam's ROM (`src/Retrocore.Machines.Coleco/Roms/Os7.asm`), with Coleco's names | Named, not converted | [Os7.md](Os7.md) |
| EOS 6, the Adam's operating system (`src/Retrocore.Machines.Coleco/Roms/Eos.asm`), with Coleco's names | Named, not converted | [Eos.md](Eos.md) |
| SmartWriter revision 57, the Adam's word processor (`src/Retrocore.Machines.Coleco/Roms/SmartWriter.asm`), with the SDK's names | Named, not converted | [SmartWriter.md](SmartWriter.md) |
| SmartBASIC 1.0, the Adam's BASIC from its Data Pack (`src/Retrocore.Machines.Coleco/Roms/SmartBasic.asm`), with the SDK's names | Named, not converted | [SmartBasic.md](SmartBasic.md) |
| The Adam keyboard's 6801 firmware (`src/Retrocore.Machines.Coleco/Roms/Keyboard.asm`), with the SDK's names | Named, not converted | [Keyboard.md](Keyboard.md) |
| The Adam printer's 6801 firmware (`src/Retrocore.Machines.Coleco/Roms/Printer.asm`), with the SDK's names | Named, not converted | [Printer.md](Printer.md) |
| The Adam Digital Data Pack drives' 6801 firmware (`src/Retrocore.Machines.Coleco/Roms/DataPack.asm`), with the SDK's names | Named, not converted | [DataPack.md](DataPack.md) |
| The Adam disk drive's 6801 firmware (`src/Retrocore.Machines.Coleco/Roms/Disk.asm`), with the SDK's names | Named, not converted | [Disk.md](Disk.md) |
| The Adam's ADAMnet master 6801's firmware (`src/Retrocore.Machines.Coleco/Roms/Master.asm`), with the SDK's names | Named, not converted | [Master.md](Master.md) |

Each decision has an ID, which commit messages and comments may cite.

## Changing a log later

A log records what was decided and when, so a later change adds to it rather than rewriting what was said. New
revisions use these forms:

- A settled decision, including a question settled as recommended, is revised in place and says so: "Revised by the
  owner (date), after <reason>", as [Basic.md](Basic.md)'s X10 does, giving the old wording where a reader needs it,
  as [Vic20KernalRenames.md](Vic20KernalRenames.md)'s K-P7-Q1 does.
- A question as put, a draft, or a question a separate decision settled stays as written, with one dated note after
  the part that changed, as Basic.md's D-Q5 (settled by X14) has at the end of its Exceptions list.
- A rename table keeps its New column as proposed, with a `Converted:` note at the end of the row's notes, as
  [BasicRenames.md](BasicRenames.md)'s row 2253 has.
