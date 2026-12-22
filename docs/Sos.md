# SOS sources

SOS is the Apple III's operating system. The SDK has its sources: the kernel, 1.3, 1.1 and 1.0, the bootstrap loader
that starts it, and its drivers, Apple's and three by others. Each assembles byte-identically to the files on the disks,
so the debugger shows SOS's source wherever SOS runs. They live in the Apple III's SDK sources under
[`Roms/Sos`](../src/Retrocore.Machines.Apple3/Roms/Sos):

| Path | What it builds |
| --- | --- |
| `Sos/SosKernel.asm` | SOS 1.3's `SOS.KERNEL`, 22,016 bytes. `VERSION = 110` builds SOS 1.1's of 1 February 1982, and `VERSION = 109` SOS 1.1's of 4 September 1981, both the same size. `VERSION = 100` builds SOS 1.0's, 18,944 bytes. |
| `Sos/SosBoot.asm` | Block 0 of a SOS disk: Apple's bootstrap loader 1.1, which the boot ROM reads to `$A000`. `SYSTEM_DEMO = 1` builds the System Demo disk's copy, and `ON_THREE = 1` On Three's revision. |
| `Sos/Drivers/<Name>/<Name>.asm` | One driver, as `SOS.DRIVER` holds it. |
| `Sos/SosEntries.asm` | Nothing: it names SOS's entry points for drivers, such as `ALLOCSIR` and `SYSERR`, as the SOS Device Driver Writer's Guide documents them. The drivers include it, and a driver of your own can. |
| `Sos/SosDriverHeader.asm` | `SOS.DRIVER`'s header: the built-in drives, Apple's STANDARD character set and its SHOLES keyboard layout. `DRIVES` sets the drive count, 3 by default. |

[`Apple3.md`](Apple3.md) covers the machine.

## The kernel

`SOS.KERNEL` is a series of modules. Each is assembled for the address it runs from and placed in the file at
the address it loads to. `SosOrg.asm` lists both for every module, and `SosKernel.asm` lays the file out. The
loader, the first module, moves the rest into place when SOS boots:

| Module | Runs at (1.3) | What it does |
| --- | --- | --- |
| SOSLDR (`SosLdr*.asm`) | `$1E00` | The loader: moves the kernel, reads `SOS.INTERP` and `SOS.DRIVER`, relocates and starts the drivers, shows the welcome screen and starts the interpreter. |
| INIT (`Init.asm`) | `$28F8` | Initializes the managers, from space the loader keeps for it. |
| SYSGLOB (`SysGlob.asm`) | `$18FC` | Global data, and the jump table drivers call SOS through. |
| BFM.INIT2 (`BfmInit2.asm`) | `$B800` | The file manager's second initialization; the space then holds the volume bitmaps. |
| BFM (`Bfm.asm` and its includes) | `$BC00` | The block file manager: SOS's file system. |
| OPRMSG (`OprMsg.asm`) | `$DE66` | Asks for a volume to be put in a drive. |
| IPL (`Ipl.asm`, `Ipl2.asm`) | `$DFC0` | Interrupts, events, NMI, and the entry from `BRK` that every SOS call takes. |
| UMGR (`UMgr.asm`) | `$E48B` | The fence, the clock and the joystick calls. |
| DISK3 (`Disk3*.asm`) | `$E899` | The Disk III driver for `.D1`-`.D4`. |
| SYSERR (`SysErr.asm`) | `$EE04` | Error returns, and the message for a fatal error. |
| DEVMGR (`DevMgr.asm`) | `$EED9` | The device manager and its system device table. |
| SCMGR (`ScMgr.asm`) | `$F05E` | Checks each SOS call and passes it on. |
| FMGR, CFMGR (`FMgr.asm`, `CfMgr.asm`) | `$F2F4` | Route file calls; files on character devices. |
| BUFMGR (`BufMgr.asm`) | `$F552` | The kernel's buffers in banked memory. |
| MEMMGR (`MemMgr*.asm`) | `$F86E` | Segments and the memory calls. |

Each module is a scope of its own, as Apple assembled each on its own; the names other modules use are defined at
the end of `SosKernel.asm`. Labels follow Apple's SOS 1.3 listing, and the comments are our own. Where that
listing's text is damaged, the source follows the disk: runs of spaces in strings had collapsed, two chains between the
loader's files were missing, and a line about `SOSQUIT` is not in 1.3. Apple's assembler used absolute addressing for
symbols other modules define and for the file manager's storage map, so those operands carry `a:`. Some reserved storage
in the file holds whatever was in memory when Apple built it; the sources spell those bytes out.

SOS 1.1's kernel of 1 February 1982 is on the System Demo, SOS 1.1 System Utilities and Pascal 1.0 disks. Most of its
code is 1.3's, at the same addresses. The differences:

- The global page has no `CLRBMASK` and no mask for it. `SET_FILE_INFO` takes the backup bit from the caller's
  attributes, so a program clears it there. It also accepts bit 4, which 1.3 refuses.
- `SET_TIME` gets the weekday wrong all through a leap year: the branch that corrects January and February is
  backward, so the correction goes to the other months.
- `WRAPADJ` leaves it to its callers to store the pointer it adjusts, and `WRITE` doesn't call it as it copies the
  caller's bytes.
- `SELC800` touches `$CFFF` before `$C020`, and `$Cn00` rather than `$CnFF`.
- OPRMSG runs at `$DE6B` and IPL at `$DFC5`, with an 8-byte patch area before them. The file manager from `FILEIO1` to
  its end is up to 9 bytes away from 1.3's.

The kernel of 31 January 1982, on Washington Apple Pi's sys-03b disk, differs from it only in its date.

The kernel of 4 September 1981, on the Business BASIC 1.1 disk, calls itself SOS 1.1 too. `VERSION = 109` builds it: a
number of our own, one below the other's. Beyond what sets 1.1 of 1982 apart from 1.3, it differs from that one mainly
in these:

- `CREATE` can't extend a full subdirectory. It takes a nonzero `D_ENTNUM` for a sign that `LOOKFILE` found a free
  entry, but that can be one passed in a directory above. The new file's entry then goes into that directory, while
  the full one's file count goes up.
- Changing a directory entry also dates the entries of the directories above it, up to the volume directory.
- A new subdirectory gets a password: seven bytes of page 2. Its password-enable byte comes from a table of eight,
  though always the first, `$76`. A subdirectory whose byte doesn't have five bits set gives `CPTERR`.
- When a volume isn't logged in and every volume control block is taken, a search by device name gives `VNFERR`, and one
  by volume name stops with no error code. Later kernels take over a block whose volume has no open files, as `VOLUME`
  always did. A disk that isn't a SOS volume usually ends a search by volume name with `NOTSOS`, so the devices after it
  aren't tried.
- `SET_FILE_INFO` always sets the backup bit when its list has five bytes or more: its copy loop goes back too far. It
  refuses attribute bit 4, as 1.3 does.
- The event queue has 24 entries instead of 7.
- `SYSERR` keeps its return address in zero page `$07` and `$08`, over whatever is there, instead of in `SDEATH_REGS`.
- The newline mode's bit in a file control block is `$20` instead of `$10`.
- On a volume of 4,096 blocks or a multiple, the bitmap block remembered as the first with free blocks is one too high.
- INIT doesn't turn off the clock chip's interrupts, and takes the clock's interrupt on its falling edge instead of the
  rising one, and the disk driver doesn't tell the mouse driver when it is busy.
- OPRMSG runs at `$DDFC`, IPL at `$DF56`, UMGR at `$E482`, DISK3 at `$E890`, SYSERR at `$EDF0` and DEVMGR at `$EEC4`. The
  modules after them are where they are in 1.3.

SOS 1.0's kernel, of 21 November 1980, is on its System Utilities disk. `VERSION = 100` builds it. SOS 1.2 was never
released. 1.0's kernel runs from `$C000`, so an interpreter can reach up to `$BFFF`. About half its code is in the later
kernels too: the file, memory, buffer and system call managers and the interrupt code are builds of the same sources.
The loader, the utility manager, the disk driver, the device manager, the character file manager and the start of the
interrupt system are its own, in `Kernel10`. There is no INIT, as each manager starts itself, and no OPRMSG. Its modules
run at:

| Module | Runs at | Module | Runs at |
| --- | --- | --- | --- |
| SOSLDR (`Kernel10/Loader.asm`) | `$1E00` | SYSERR | `$ED14` |
| SYSGLOB | `$18FC` | SCMGR | `$EDEA` |
| BFM | `$C000` | FMGR | `$F06C` |
| BFM.INIT2 | `$DC00` | CFMGR (`Kernel10/CfMgr.asm`) | `$F0B0` |
| IPL | `$E000` | DEVMGR (`Kernel10/DevMgr.asm`) | `$F2F4` |
| UMGR (`Kernel10/UMgr.asm`) | `$E5A6` | BUFMGR | `$F512` |
| DISK3 (`Kernel10/Disk3.asm`) | `$E9D2` | MEMMGR | `$F82F` |

What a program or a driver can notice:

- There are no file levels, and SOS never asks for a volume that isn't in a drive: the call fails.
- Without a clock, `GET_TIME` gives eighteen zeros and files are dated with zeros. `SET_TIME` keeps nothing, and sets the
  weekday it is given.
- `JOYSTICK` steadies a reading against the axis's last one, so a change of less than 5 usually shows as none. An axis not
  asked for gives 0.
- Every driver is in the system bank with the interpreter, and the device manager calls it with no change of bank. The
  global page has no debugger hook and no count of unclaimed interrupts, and its version text is at `$1982`, not `$1990`.
- The disk driver uses the boot ROM's block routine instead of code of its own.
- `SYSDEATH` copies the stack page to `$0200`, which later kernels copy to `$1700`.
- On a volume of more than 4,096 blocks, a search for a free block that leaves one bitmap block with no changes to write
  looks at the same one again, so it can report a full disk with blocks free in later ones. On a volume of a multiple of
  4,096 blocks, the free count includes the bits of the block after the bitmap.
- `SET_EOF` frees no blocks, and the new end of file reaches the disk only if the file is written to before it is closed.
- With three or more disk drives in use, SOS can stop responding while it looks for a buffer for a drive's bitmap
  (`FNDBMAP` in `Kernel/Alloc.asm`).
- A pointer SOS refuses in a call's parameters sets the error code, but the call still goes ahead.

## Drivers

A driver's source builds its code for address 0, as `SOS.DRIVER` stores it; SOS relocates it when it loads it. The
drivers on Apple's disks, by version:

| Driver | Folder | Builds |
| --- | --- | --- |
| `.CONSOLE` | `Console` | 1.31 (System Utilities), 1.30 (Business BASIC 1.23) with `VERSION = 130`, and 1.12 (System Demo, SOS 1.1 System Utilities, Business BASIC 1.1 and Pascal 1.0) with `VERSION = 112` |
| `.CONSOLE` | `Console10` | 1.00 (SOS 1.0 System Utilities and Business BASIC 1.0) |
| `.RS232` | `Rs232` | 1.30, and 1.01 (System Demo and Business BASIC 1.1) with `VERSION = 101` |
| `.PRINTER` | `Printer` | The serial printer driver, 1.10 (Business BASIC 1.1 and 1.23, and the System Demo), 1.30 (Business BASIC 1.3) with `VERSION = 130`, and 1.00 (Business BASIC 1.0) with `VERSION = 100` |
| `.PRINTER` | `Parallel` | The driver for a printer on Apple's Universal Parallel Interface Card, 1.30 (Pascal 1.1; the Business BASIC 1.3 disk calls it `.PARALLEL`) |
| `.PROFILE` | `Profile` | 1.30 |
| `.PROFILE` | `ProfileCache` | MicroMagic and Quark's driver for the ProFile, 1.00, which can keep blocks in memory (a Business BASIC disk) |
| `.FMTD1` | `Fmtd1` | The Disk III formatter, 1.30, 1.10 (SOS 1.1 System Utilities) with `VERSION = 110`, and 1.00 (SOS 1.0 System Utilities) with `VERSION = 100` |
| `.GRAFIX` | `Grafix` | 1.30, and 1.10 (System Demo, Business BASIC 1.1 and Pascal 1.0) with `VERSION = 110` |
| `.GRAFIX` | `Grafix10` | 1.00 (SOS 1.0 System Utilities and Business BASIC 1.0) |
| `.AUDIO` | `Audio` | Release $1000 |
| `.SILENTYPE` | `Silentype` | 1.04, and 1.00 (Business BASIC 1.0) with `VERSION = 100` |
| `.TCLOCK` | `Tclock` | Apple's driver for the Thunderclock Plus clock card, 1.30 |
| `.RAM` | `Ram` | D A DataSystems' RAM disk for Titan's III+IIe card (System Utilities) |
| `.RAM` | `TitanRam` | Harmony Systems' 280-block RAM disk for Titan's III+IIe card, 1.00 (Titan's startup disk) |

Labels follow Apple's driver listings for the drivers that have one: the console, RS-232, both printer, ProFile and
formatter drivers. David T. Craig published the listings, which are on [apple3.org](https://www.apple3.org). For
`.GRAFIX`, `.AUDIO`, `.SILENTYPE`, `.TCLOCK` and the two `.RAM` drivers the names are ours. Where a listing differs from
the disk's bytes, the source follows the bytes and says so.

The ProFile driver 1.00 is not Apple's, though more than two thirds of its code is the same as in Apple's 1.30. It has a
cache of up to 32 blocks, in memory that a program finds and gives it with its own control codes `$32`-`$34`. When a
write fails in a way that should reset the drive, the driver runs a variable instead of the routine that does it, and SOS
stops with a system failure. `ProfileCache.asm` describes the cache and what else goes wrong with it.

The `.RAM` drivers are not Apple's; both keep a RAM disk in the memory of Titan's III+IIe card. Titan's own, by
Harmony Systems, is a whole 280-block disk: 24 blocks inside the driver, which hold a formatted volume each time
SOS loads it, and the rest in the card's 128K. Titan's startup disk carries it in `RAMDISK.DRIVER`, a driver file
for the System Configuration Program. The System Utilities disk's, by D A DataSystems, is built from it with all
its blocks on the card. The debugger tells the two apart by their code, as it does the printer and ProFile drivers.

We found no good copy online of three other drivers: a RAM disk driver from Apple, if there was one (its 1988 list of
Apple III drivers has none); On Three's driver 0.2.0 for its 512K memory; and `.TCLOCK` 1.01, whose only copy
(`ThunderClock.po` on apple3.org) has lost a byte everywhere it had a carriage return.

Each source with more than one release says what the older ones do differently. In 40 columns the console 1.12 can
hang on a shift of the viewport to the right by two or more columns, but less than its width: it takes the color for
the column.

The console 1.00 has a source of its own, because 1.12 put the routines in another order and wrote about a third of the
code again. It has no control or status 18 and no Control-5, but its console state table, and status 12, 13 and 14, give
the keys that copy a character, delete one and delete the line. Its control code `$16` waits for vertical blanking to
end, not to start. A shift to the right works in 40 columns. `Console10.asm` has the main differences. Its routines have
1.31's names where 1.31 has the same ones.

The graphics driver 1.00 has one too. It draws a dot at a time, and 1.10 puts many of its faults right: the BIC transfer
mode ANDs, except in mode 1's color bytes; Plot Point leaves the pen where it was; Set Color Operator Table takes its
masks low byte first; and characters and blocks lose a column or row at the viewport's right and bottom edges.
`Grafix10.asm` has the main differences.

The parallel printer driver's listing is of 1.31; the disks have 1.30. Its option to drop a line feed after a carriage
return compares each byte with a zero-page location instead of with 13, so it can drop the wrong ones, or none; 1.31 fixes that.
The emulator has no Universal Parallel Interface Card, so with that driver a write to `.PRINTER` waits for a printer
that never gets ready.

The Thunderclock driver is in `TCLOCK.DRIVER`, a driver file for the System Configuration Program on a disk of new
drivers, REVISION.A01, with no slot set. It reads and sets the clock as a line of digits, `MMDDWHHMMSS` and a carriage
return. The emulator has no Thunderclock card, so with that driver the time it reads is not a time.

A driver with a comment, as SCP shows it, starts with its comment record: `$FFFF`, the comment's length and its
text. `SOS.DRIVER` keeps the comment apart from the code, so the code's addresses count from the driver's first DIB.

## SOS.DRIVER's header

`SOS.DRIVER` starts with `SOS DRVR` and a header that SOS's loader reads at fixed offsets: the number of built-in
floppy drives to configure, the character set (moved to `$0C00`) and the keyboard layout (moved to `$1700`), each
of the two after a 16-character name the loader skips. The drivers follow. `SosDriverHeader.asm` builds the header
as Apple's System Configuration Program wrote it. With `DRIVES = 3` it matches the Business BASIC 1.23 disk's,
and with `DRIVES = 2` the System Utilities disk's; nothing else differs between them. The keyboard layout's
comments explain how the console driver reads it.

## The bootstrap loader

The boot ROM reads a SOS disk's block 0 to `$A000` and runs it. The loader finds `SOS.KERNEL` in the volume
directory, reads it to `$1E00` in the highest bank, checks for `SOS KRNL` and jumps to the kernel's loader.
`SosBoot.asm` builds Apple's 1.1 by default, the System Demo's copy with `SYSTEM_DEMO = 1`, and with
`ON_THREE = 1` On Three's 1985 revision, 2.2, which the SOS 1.3 System Utilities disk carries and which looks for
more than 256K.

## Building a boot disk

The SDK's sources build a disk that boots SOS 1.3 and runs a program of your own as its interpreter, with nothing
from Apple's disks. `Apple3SdkModules.BuildSosBootDisk` puts together:

- block 0, the bootstrap loader, from `SosBoot.asm`;
- `SOS.KERNEL`, from `SosKernel.asm`;
- `SOS.DRIVER`, the header from `SosDriverHeader.asm` and the console driver, or the drivers asked for, written by
  `SosDriverFile.Write`;
- `SOS.INTERP`, the program, written by `SosInterpreterFile.Write`.

The program runs at the fixed address its file gives, from `$2000` up to the kernel at `$B800`, and starts at its
first byte; a project's build places it, by default, at the top of the interpreter's bank, ending at or below `$9FFF`. `SOS.INTERP` is `SOS NTRP`, a header count and that many bytes (usually none), the load address and
length, and the code; nothing is relocated. SOS's loader places the drivers below the program, or at the top of the bank below when there is no room. The disk's other files
go on with the builder's `Add`. `SosBootDisk.Create` does the same from the four pieces' bytes.

## Debugging

- **The kernel** maps wherever memory holds its bytes: the loader and INIT while they run, and the rest in the
  system bank once the loader has moved it. A breakpoint in `ScMgr.asm` stops at every SOS call. Names and positions are
  those of the kernel in memory, and 1.3's when it is none of the four.
- **The bootstrap loader** maps at `$A000` while it runs.
- **Drivers** map as SOS loads them. The debugger reads the device manager's table, assembles each driver's source
  for the address and bank SOS put it in, and maps it there. A breakpoint set in a driver's source before SOS boots
  binds once the driver is loaded. A driver none of the SDK's builds matches shows no source.
- `sos` function breakpoints and log messages trace SOS calls ([Breakpoints.md](Breakpoints.md#sos-call-breakpoints)).

## Testing

- `SosSourceTests` pins the kernel and the bootstrap loader by digest, and with Apple's disks
  (`RETROCORE_APPLE3_DISKS`) compares them with `SOS.KERNEL` and block 0.
- `SosDriverSourceTests` pins each driver build's code, and with the disks compares its code, relocation table and
  comment with the driver on that disk: in its `SOS.DRIVER`, or in a driver file for the System Configuration
  Program.
- `SosVolumeTests` reads SOS volumes and driver files.
- `SosDriverHeaderTests` pins the header by digest and compares it with the disks' headers. It checks that each
  driver build (`Apple3SdkModules.BuildSosDriver`) has the disk's code, relocations and comment, and that
  `SosDriverFile.Write` writes files that read back and rewrites the disks' `SOS.DRIVER` byte for byte.
- `SosBootDiskTests` and `SosInterpreterTests` build boot disks from the SDK's sources and read them back. Under
  emulation, with the boot ROM's dump, the disk boots SOS 1.3, and a small interpreter writes a line to `.CONSOLE`.
- `node tools/Test-Apple3Dap.mjs` stops at a breakpoint in the kernel's source while the System Utilities boot,
  and binds one in the formatter driver's source once SOS has loaded it.
