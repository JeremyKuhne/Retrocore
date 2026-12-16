# The Lisa boot ROM: naming log

`src/Retrocore.Machines.Lisa/Roms/`: the Lisa 2's 16K boot ROM, revision H (341-0175-H and 341-0176-H), as
`BootRom.asm`, which includes `BootRom.Equates.asm`, `BootRom.Kernel.asm`, `BootRom.SecondaryTests.asm`,
`BootRom.Boot.asm`, `BootRom.Monitor.asm`, `BootRom.Graphics.asm` and `BootRom.Data.asm` and assembles byte for byte to
the ROM (`LisaBootRomSourceTests`). `BootRom.cfg` places it at `$FE0000` for the editor, which otherwise assembles a
root into the first 64K. The source is **converted**: `BootRom.Kernel.asm` (the vectors, the jump table and the kernel
tests), `BootRom.SecondaryTests.asm` (the secondary tests and the results they end with), `BootRom.Boot.asm` (booting
and power cycling), `BootRom.Monitor.asm` (the monitor), `BootRom.Graphics.asm` (the drawing) and `BootRom.Data.asm`
(the font, the icons, the texts and the ROM's ID) are named and documented throughout and opt in to the style checks, as
the root and the equates do.

## Sources and citations

- **LBRM84**: Apple's [Lisa Boot ROM Manual](https://archive.org/details/bitsavers_applelisaL3Feb84_1653564),
  version 1.3 (February 1984), which describes revision H (341-0175-H): the tests in the order they run (section 2),
  the jump table at `$FE0084` (section 5.0), the low memory the ROM saves its results in (appendix B), each jump
  table routine's registers (appendix C), power cycling's parameter memory (appendix D), and Apple's six source files
  (appendix E). It gives no labels: it is not a listing. Only names and facts come into the source.
- **LHRM83**: the [Lisa Hardware Reference Manual](https://archive.org/details/Lisa_Hardware_Reference_Manual_1983-05-31_Apple)
  (May 1983), for special I/O space and the MMU's registers (section 2.4) and the processor board's latches (section
  4.7.2), as `LisaBus` and `LisaMmu` already follow it.

No listing of the ROM is at hand, so no name here is historical: every name is this source's own, and none has an
`Also:`. Apple's source for this ROM (its files RM248.E.TEXT and so on, LBRM84 appendix E) is not public.

## How it was done

1. **Tracing the code.** `--disassemble lisa-boot-h.rom boot.asm --origin $FE0000 --cpu M68000 --hints hints.json`
   follows the code from the reset entry and the hints' entries. The ROM's own conventions give most of them, found
   by script and added until no more turn up:
   - a call that returns through a register, `LEA [ret,PC],A4` (or A2, A6) and then `BRA routine` or `JMP`, which the
     routine ends with `JMP [A4]`: the return address is where the code goes on, and is the line after the jump;
   - a handler the code installs in an exception vector, `LEA [handler,PC],A3` and then `MOVE.L A3,[$0008].W`;
   - the jump table's entries at `$FE0080` to `$FE00C4` (the manual's table starts at `$FE0084`; the entry before
     it, which restarts the tests, it doesn't list), the vectors' targets (`$FE0030` and `$FE00CA`), and the
     targets of the table of word offsets at `$FE29DC` (`LoopTests`), which a `JMP [A0]` after
     `ADDA.W [$00,A0,D2.W],A0` reaches;
   - routines whose address is passed in a register for a routine to call (`$FE06EC`, the handler every vector gets
     at first, and the drawing routines' inner loops), and five short runs no code reaches (`$FE0A60`, `$FE0A66`,
     `$FE15DC`, `$FE26F0` and `$FE3106`), which decode as code and are written as code.

   The rest is data: the vectors and the jump table, the font, the key table, the mouse pointer, the compressed
   icons, the text and the ROM's ID and checksum (`$FE37BA` to the end), and small data in the code: the string
   `KAS`, the serial controller's register settings, a table of key codes, and `LoopTests`, the word offsets of the tests the
   monitor's loop-on-test option runs.
2. **One fix to the tools first.** An instruction whose brief extension word has bits 8 to 10 set, which the 68000
   ignores and the syntax cannot show, is written as bytes (`ExtensionWordCodec.IsExact`), so the source assembles
   back to the same bytes. Only data decoded as code had such a word.
3. **Writing the source.** A script wrote `BootRom.Code.asm` from the disassembly: memory operands' equates replaced
   by the names in `BootRom.Equates.asm` (an address inside a named area as the area plus an offset), mnemonics and
   registers in lower case, and the data written by hand from the ROM: the font and glyphs in binary, the text as
   strings. Immediates that are these addresses were named by hand where the code shows the use
   (`movea.l #ParameterLastClock,a1`); those that are sizes, such as the MMU segment's $20000 or the screen's $8000,
   and a few whose use isn't settled yet, are still numbers. From here the source is
   maintained by hand.

## Decisions

The drafter's, recorded for the owner's review.

- LB-D1 (2026-12-13). The names are this source's own, in the maintained style, since no listing gives historical
  names: routines PascalCase after what they do, the jump table's after the manual's description of each
  (`ReadHardDiskBlock` for "Read hard disk block"), and the low-memory areas after appendix B's contents
  (`PowerUpStatus`, `SavedRegisters`). Two words the manual lists as reserved are named for how the code uses them:
  `ExceptionD0` (`$28E`), where the exception handlers save D0's low word, and `RomFlags` (`$2A2`), whose first byte
  holds the ROM's flags. Appendix D's power cycling indicator in parameter memory, "$CX" in the scan, is a high
  nibble of $F in the code (`ParameterBootDevice`, boot device 15).
- LB-D2 (2026-12-13). The source is one code module for now. Apple's six files (equates, the kernel tests, the
  secondary tests, booting, the monitor and graphics) are where it splits, as each part is converted; their bounds
  in the ROM are not settled yet.
  Note (2026-12-14): LB-D5 settles the kernel's bounds, and LB-D9 where booting starts.
- LB-D3 (2026-12-13). The processor board's latches are switch pairs, the feature with `On` and `Off`
  (`SetupOn` at `$FCE010`, `SetupOff` at `$FCE012`), as ConvertingSources.md has soft switches. The MMU's registers
  the ROM writes by address are named for their segment's use: `IoSegmentLimit` (segment 126, I/O space) and
  `SpecialSegmentLimit` (segment 127, special I/O).
- LB-D4 (2026-12-13). A long word is written with the `Long` macro (two `.dbyt` words), as the native dialect has no
  big-endian 32-bit directive.
- LB-D5 (2026-12-14). The kernel module, `BootRom.Kernel.asm`, runs from the vectors to the exception handlers'
  end (`$FE0000` to `$FE0773`): the code the manual's sections 2.1 to 2.5 describe (the reset check, the checksum,
  the MMU registers, memory sizing and the first 2K), which needs nothing but the processor board, and what it uses
  of its own. The secondary tests start at `$FE0774` (`SecondaryTests`), with the I/O board (section 2.6). Routines
  the kernel calls that lie in later parts, such as `SetContrastOff` and `SoundTone`, stay there and are named
  where they are. The kernel's routines take where to return in a register and return with a jump, as the ROM
  writes them, and their contracts say which register. The power-up status's bits are the `StatusBit` enumeration,
  from appendix B, with the ROM's own two at the top (`WARM_START`, `LOOPING`); the scratch area's first long word,
  which the ROM uses as where the next COPS code goes, is `CopsCodeNext`.
  Note (2026-12-14): bits 28 and 29 are the ROM's own too, `BOOT_KEY` and `MENU_KEY` (LB-D7).
  Note (2026-12-14): `SetContrastOff` and `SoundTone` are now in `BootRom.SecondaryTests.asm` (LB-D6).
- LB-D6 (2026-12-14). The secondary tests' module, `BootRom.SecondaryTests.asm`, starts at `$FE0774` and grows a
  PR at a time: the first holds sections 2.6 to 2.9, to `$FE0E01`; the memory tests (`MemoryTests`) start at
  `$FE0E02`. The
  VIAs' registers are the `Via` enumeration, by number, with each VIA's stride (`KEYBOARD_VIA_STRIDE`,
  `PARALLEL_VIA_STRIDE`), so an operand reads as `[KEYBOARD_VIA_STRIDE * Via::INTERRUPT_FLAGS,a0]`. The error codes
  the ROM saves for a device that bus-errors are written as `STATUS_ERROR_CODE` plus the device's status bit, as
  appendix A numbers them (40 for bit 0, the MMU, to 60 for bit 20).
  Note (2026-12-14): the module now runs to `$FE1399` (LB-D7), then to `$FE16DD` (LB-D8).
- LB-D7 (2026-12-14). The secondary tests' module ends at `$FE1399`, after the I/O slots' check (section 2.12):
  `ReportResults` (`$FE139A`), where every test goes when it ends, starts `BootRom.Code.asm`. The power-up status's
  bits 28 and 29, which the manual doesn't list, are the ROM's own like 30 and 31: `StatusBit::BOOT_KEY`, set when a
  key sequence chose the boot device, and `StatusBit::MENU_KEY`, set when another key asks for the boot menu (section
  3.0). The test screen's other three icons are named for the tests that mark them (`MEMORY_ICON`, `IO_BOARD_ICON`,
  `SLOTS_ICON`), as which picture each is isn't settled. The serial controller's register settings are written with
  the `SccWrite` macro, a register's number and its value, and the code reaches its registers from `SccControlB` by
  `SCC_CHANNEL_A` and `SCC_DATA`, as the bus decodes them (address bit 1 for channel A, bit 2 for data).
  Note (2026-12-14): `ReportResults` has moved to the end of `BootRom.SecondaryTests.asm`, and the images the test
  screen draws for these icons settle which picture each is (LB-D8).
- LB-D8 (2026-12-14). `ReportResults` and the routines that show its error codes and sound its tones, to `$FE16DD`,
  end the secondary tests' module, since every test goes there; booting (`$FE16DE`) starts `BootRom.Code.asm`. Seven
  icons are named for the errors and tests the ROM shows them for, as appendix A lists the icons and their tones:
  `ProcessorBoardImage`, `MemoryBoardImage`, `IoBoardImage` and `SlotCardImage`, which the test screen also shows, in
  that order by position, `KeyboardImage`, `MouseImage`, and `SystemImage` for an unexpected exception (likely
  appendix A's "entire Lisa system"; the image isn't decoded yet). The others keep their addresses.
  Note (2026-12-14): booting has moved to `BootRom.Boot.asm`; `BootRom.Code.asm` now starts at the boot menu (LB-D9).
- LB-D9 (2026-12-14). Booting is its own module, `BootRom.Boot.asm`, from `$FE16DE` (`StartBoot`), as Apple's
  sources had one; it grows a PR at a time like the secondary tests. The first holds the choice of boot device and
  parameter memory's checksum routines, to `$FE18F7`; the boot menu (`$FE18F8`) starts `BootRom.Code.asm`. The
  routine is `StartBoot`, not `Boot`, since the editor's lint takes the word in "Lisa Boot ROM Manual" for a name.
  Parameter memory's first byte is `ParameterMemory`.
  Note (2026-12-14): the module now runs to `$FE1BCB`, with the boot menu (LB-D10), then to `$FE1ECD` (LB-D11), then
  to `$FE2239` (LB-D12), then to `$FE2543` (LB-D13).
- LB-D10 (2026-12-14). The boot menu (`BootMenu`, `$FE18F8`-`$FE1BCB`) joins `BootRom.Boot.asm`, with the routines that
  add its items (`AddBootMenuItem`, `AddMenuItem`, `AddSlotMenuItems`, `CountSlotIcons`) and `FindHardDisk`, the
  parallel port handshake that section 3.0 describes; `BootRom.Code.asm` now starts at booting from a floppy disk
  (`$FE1BCC`). The menu's variables are `MenuItemBox`, `MenuItemIcon` and `MenuItems`. A slot card's icon count, its low
  two bits, sizes the menu's box, but the menu adds one item for a count of 1 and two for any other. A compressed icon
  is 48 by 32 pixels, 6 bytes a line, as 24 groups of 8 bytes: a flag byte, then the group's bytes whose flag bits, low
  bit first, are clear (a set bit is a zero byte); then each line after the first is exclusive-ored with the line above
  as decoded. Decoded that way, four icons are named for what they show: `WaitImage` (an hourglass), `ProFileImage`,
  `BuiltInDiskImage` (a Lisa 2/10's hard disk) and `FloppyImage`, which the menu uses for every floppy drive.
  Note (2026-12-14): booting from a floppy disk has moved to `BootRom.Boot.asm` too; `BootRom.Code.asm` now starts at
  booting from a hard disk (LB-D11).
- LB-D11 (2026-12-14). Booting from a floppy disk (`BootFromFloppy`, `$FE1BCC`-`$FE1ECD`) joins `BootRom.Boot.asm`, with
  its error display (`FloppyBootError`), the handlers that catch boot code failing as it starts (`FloppyBootFault`,
  `FloppyBootException`, which `SetBootVectors` installs), `RunBootCode`, which the hard disk and slot boots also use,
  and the floppy controller's commands (`ReadFloppySector`, `WaitFloppyCommand`, `WaitFloppyInterrupt`,
  `ClearFloppyInterrupts`, `EjectFloppy`, `DisableFloppyInterrupts`); `BootRom.Code.asm` now starts at booting from a
  hard disk (`$FE1ECE`). Error codes in the code are hexadecimal and the manual's decimal: $07 is 7 (disk not clamped,
  no disk), $17 is 23 (a read error), $26 is 38 (a bad header), $27 is 39 (a timeout) and $4B is 75 (the boot failed).
  The commands' codes are the hardware manual's (LHRM83, figures 2-6 and 2-7), but its drive select byte is the other
  way round from the ROM's, which uses $00 for the upper drive and $80 for the lower. Two more icons are named, decoded
  as LB-D10 describes: `InsertDisketteImage`, a diskette going into a drive, and `DisketteImage`, appendix A's diskette.
  The drive being booted is `FloppyBootDrive`.
  Note (2026-12-14): the hard disk and slot boots have moved to `BootRom.Boot.asm` too; `BootRom.Code.asm` now starts
  at power cycling (LB-D12).
- LB-D12 (2026-12-14). Booting from a hard disk (`BootFromHardDisk`) and from an I/O slot card (`BootFromSlot`,
  `CheckSlotRom`), `$FE1ECE`-`$FE2239`, join `BootRom.Boot.asm`, with `ShowBootError`, which the floppy and slot boot
  errors and the hard disk's, but for 80 without a boot key, end in, and the hard disk's parallel port protocol:
  `ReadHardDiskBlock` (the jump table entry), `SendHardDiskCommand`, `HardDiskHandshake`, `AnswerHardDisk`,
  `ReadParallelBytes`, the waits on BSY/ and `ResetHardDisk`; `BootRom.Code.asm` now starts at power cycling
  (`$FE223A`). Error codes are decimal as in LB-D11: 80 to 85 the hard disk's ($50 to $55), 90 to 93 a slot card's ($5A
  to $5D). `SendHardDiskCommandBytes` has a second handshake that is never reached, as D0 still holds the first one's
  error; the source keeps it, as it does every byte. A slot card's ROM is copied to `$1FFFC` on, so that its word 2 is
  at `BootLoad`, where the ROM runs a card's status routine, and its word 3 at `BootLoad + 2`, where it runs the boot
  code. `ReadHardDiskBlock`'s waits between tries change D4, its sparing threshold, so a command tried after a wait
  sends what is left of a wait's count instead.
  Note (2026-12-14): power cycling has moved to `BootRom.Boot.asm` too; `BootRom.Code.asm` now starts at the monitor
  (LB-D13).
- LB-D13 (2026-12-14). Power cycling (`PowerCycle`, `$FE223A`-`$FE2543`, appendix D) ends `BootRom.Boot.asm`, as the
  boot device that reaches it, with `SendClockNibbles`, `TestFloppyTracks`, `ShowRunTime` and `ShowFloppyErrorCount`;
  `BootRom.Code.asm` now starts at the monitor (`$FE2544`). The COPS's clock commands are the hardware manual's (LHRM83,
  figure 2-14): `$2C` and `$2D` enter clock set mode, `$25` leaves it with the clock running, and `$23` leaves it and
  powers off with the alarm set to power on again. Error codes are decimal as in LB-D11: 61 ($3D) the clock couldn't be
  set, 62 ($3E) the alarm couldn't.
  Note (2026-12-14): the monitor has moved to `BootRom.Monitor.asm` in part; `BootRom.Code.asm` now starts at the
  monitor's input (LB-D14).
- LB-D14 (2026-12-14). The monitor (LBRM84, section 4.0) is its own module, `BootRom.Monitor.asm`, from `$FE2544`, as
  Apple's RM248.M.TEXT is; its first part, to `$FE2C45`, holds the jump table's `Monitor`, `EnterMonitor` and the
  customer mode's alert (`CustomerMode`, `Restart`, `ContinueTests`), the service mode and its options (`ServiceMode`,
  `DisplayMemory`, `SetMemory`, `CallProgram`, `LoopOnTest`, `AdjustVideo`, `ServicePowerCycle`) and the line input they
  read hex numbers from (`Prompt`, `ReadLine`, `ParseHex`, with `InputLine`, `InputColumn`, `OutputLine` and
  `OutputColumn`); `BootRom.Code.asm` now starts at the monitor's input (`$FE2C46`). The buttons' and options' IDs are
  key codes (`$F4` is 1, `$F1` 2, `$F2` 3, `$F6` S, by `KeyCharacters`), so Restart is Apple-1, Continue Apple-2 and
  Startup From... Apple-3. Continue is offered unless the ROM's flags hide it (`RomFlags` bit 1), the power-up status
  has one of bits 1, 3 to 13 or 17 to 20 set (`$001E3FFA`: the errors section 4.1.2 doesn't list as non-fatal, though
  video, parity and a disconnected keyboard or mouse are left out too), or memory failed in the boot area.
  `ReportResults`' local `CustomerMode` and `StartBoot`'s local `EnterMonitor`, both of which go to the customer mode,
  became `ToCustomerMode`, so that neither hides a proc. Call Program loads D0-D7 and A0-A5 from the save area, where
  the manual says A0-A3.
  Note (2026-12-14): the monitor's input has joined `BootRom.Monitor.asm` too; `BootRom.Code.asm` now starts at the
  graphics (LB-D15).
- LB-D15 (2026-12-14). The monitor's input, `$FE2C46`-`$FE30D5`, ends `BootRom.Monitor.asm`: `WaitForChoice`, which the
  customer and service modes and the boot menu wait on, `ReadInputCode` and `ReadCopsByte` (the COPS's codes, with the
  clock's reading in `ClockData` and the power switch's `SwitchPowerOff`), `ItemAtPointer`, `HighlightKey` and
  `ToggleItem` (the menu's items), and the mouse pointer (`MovePointer`, `CenterMouse`, `ResetPointer`, `HidePointer`,
  `ShowPointer`, with the `Mouse` and `Pointer` variables at `$0486` to `$052B`); `BootRom.Code.asm` now starts at the
  graphics (`$FE30D6`). A COPS failure's code (`$80` `$FE` or `$FF`) comes back from `ReadInputCode` as error 52 or 53
  with carry set, as a key up's code does too; `WaitForChoice` skips both, and returns with carry clear on every path,
  so `ContinueTests::CopsError`, its callers' branch on carry, is never reached. A slow mouse move (X and Y together at
  most 8) moves the pointer X across and 5/8 of Y down, a faster one 3/2 of X across and Y down. The power switch (`$80`
  `$FB`) ejects both disks and has the COPS turn the power off (`$21`); if the power stays on, it reports error 52.
  `SwitchPowerOff` is not `PowerOff`, which `PowerCycle` has as a local.
  Note (2026-12-14): the graphics have moved to `BootRom.Graphics.asm`; `BootRom.Code.asm` now holds only the data
  (LB-D16).
- LB-D16 (2026-12-14). The graphics, `$FE30D6`-`$FE37B9`, are their own module, `BootRom.Graphics.asm`, as Apple's
  RM248.G.TEXT is: the desktop and boxes (`ShowDesktop`, `FillBox`, `InvertBox`, `DrawBox`, `DrawShadowBox`), the
  alerts, dialog and windows (`DrawAlertBox`, `ShowTestingAlert`, `DrawDialogBox`, `DrawWindow`, `ShowTitle`), buttons
  and menus (`AddButton`, `DrawButton`, `AddMenuItems`, `DrawMenuSides`), icons (`DecompressIcon`, `DrawIcon`,
  `ShowAlertIcon`, `ShowCrossedIcon`, `ShowNumberedIcon`, the test screen's `Show...Icon` and `Check...Icon`) and text
  (`ShowLocalized`, `ShowText`, `ShowCharacter`, the jump table's `DisplayMessage`). `BootRom.Code.asm` now starts at
  the font (`$FE37BA`), and has no address labels left: the variable `$052C` is `ButtonCorner`, where `DrawButton`
  leaves the offset of the byte right of a button's bottom line, and the three icons the ROM draws over or beside
  others are `QuestionMarkImage`, `CheckMarkImage` and `CrossImage` (a check mark and the other diagonal, which
  together cross an icon out). A text is drawn in the keyboard's language (`KeyboardId`): English, French or German,
  the three texts one after another, or all three. `ShowMessage` sets the column a carriage return goes to from D5,
  the line, not D6, so a message the monitor is given (LBRM84, section 5.0) starts its second line at column 126. A
  character's glyph is drawn from two lines below the line given (`ScreenAddress` adds one), and `ShowAlertIcon` draws
  at line 116 while `ShowNumberedIcon` crosses the icon out from line 115.
  Note (2026-12-14): `BootRom.Code.asm` is now `BootRom.Data.asm` (LB-D17).
- LB-D17 (2026-12-14). The data, `$FE37BA` to the end, is its own module, `BootRom.Data.asm`, in place of
  `BootRom.Code.asm`, and opts in to the style checks. Appendix E's six files name no data file; the data is apart
  here so that the graphics module holds only code. Every icon decodes (LB-D10's format) to what it is named for:
  `SystemImage`, which appendix A lists for an unexpected exception, is the whole Lisa, its screen, disk drives and
  keyboard. The $12 bytes before `RomId` are zeros that nothing in the source refers to.

## What is left

Nothing: the debugger maps a revision H dump to the source (`LisaDebugTarget.AddSdkModules`).
