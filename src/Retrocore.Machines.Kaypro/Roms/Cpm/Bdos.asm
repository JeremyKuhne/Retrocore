; retrocore: style=strict
;; CP/M 2.2: the basic disk operating system, BDOS ($EC00-$F9FF on the Kaypro II)
;;
;; What a program calls through <BdosJump>, with a function (<BdosFunction>) in C and its parameter in DE: the console
;; and the other character devices, and files on up to 16 drives. The BDOS knows no hardware. It calls the machine's
;; BIOS through the jump table that follows it, and learns each drive's shape from the tables the BIOS gives it.
;;
;; The files, in memory order:
;;
;; - This one: the entry, the table of functions, the errors, and the BDOS's data.
;; - BdosConsole.asm: the console's editing and echoing, and functions 1 to 11.
;; - BdosDisk.asm: selecting a drive, finding a record's track and sector, a file's blocks, and the drive's state.
;; - BdosDirectory.asm: reading the directory, the allocation bits, and searching, renaming and deleting.
;; - BdosFiles.asm: opening, making and closing files, and reading and writing them, in order and at random.
;; - BdosFunctions.asm: functions 12 to 40, and the way back to the program.
;;
;; A drive is logged in when it is first selected: the BDOS reads its directory to work out which blocks are in use
;; (<LogInDrive>), and keeps a checksum of each directory record. If a checksum is wrong later, the disk was changed,
;; and the drive is made read-only until it is reset, as a warm boot does.
;;
;; The code is Digital Research's, from its source (DRICPM22, os3bdos.asm), with the names and comments Retrocore's. The
;; Kaypro's disk differs from that source in one place, <WriteFileRecord::CheckUpdate>. docs/conversions/Cpm.md has
;; the decisions. Maintained by hand; KayproCpmTests check that it assembles to the bytes on Kaypro's CP/M 2.2 disk.

.cpu Z80
.include "CpmEquates.asm"

; The BIOS's jump table, which the BDOS calls it by. KayproBios.asm says what each takes and gives.

;; The BIOS's warm boot.
;; Also: wbootf (DRICPM22)
BiosWarmBoot = BIOS_BASE + 3 * 1

;; The BIOS's console status: A = 0 when no key is waiting.
;; Also: constf (DRICPM22)
BiosConsoleStatus = BIOS_BASE + 3 * 2

;; The BIOS's console input: waits for a key, in A.
;; Also: coninf (DRICPM22)
BiosConsoleInput = BIOS_BASE + 3 * 3

;; The BIOS's console output, of C.
;; Also: conoutf (DRICPM22)
BiosConsoleOutput = BIOS_BASE + 3 * 4

;; The BIOS's printer output, of C.
;; Also: listf (DRICPM22)
BiosListOutput = BIOS_BASE + 3 * 5

;; The BIOS's punch output, of C.
;; Also: punchf (DRICPM22)
BiosPunchOutput = BIOS_BASE + 3 * 6

;; The BIOS's reader input, in A.
;; Also: readerf (DRICPM22)
BiosReaderInput = BIOS_BASE + 3 * 7

;; The BIOS's move to track 0.
;; Also: homef (DRICPM22)
BiosHome = BIOS_BASE + 3 * 8

;; The BIOS's drive select: C = the drive, bit 0 of E = clear the first time; HL = its parameter header, or 0.
;; Also: seldskf (DRICPM22)
BiosSelectDisk = BIOS_BASE + 3 * 9

;; The BIOS's track, BC.
;; Also: settrkf (DRICPM22)
BiosSetTrack = BIOS_BASE + 3 * 10

;; The BIOS's sector, BC.
;; Also: setsecf (DRICPM22)
BiosSetSector = BIOS_BASE + 3 * 11

;; The BIOS's address for the next record, BC.
;; Also: setdmaf (DRICPM22)
BiosSetDma = BIOS_BASE + 3 * 12

;; The BIOS's read of a record: A = 0 when it worked.
;; Also: readf (DRICPM22)
BiosRead = BIOS_BASE + 3 * 13

;; The BIOS's write of a record: C = <WRITE_NORMAL>, <WRITE_DIRECTORY> or <WRITE_NEW_BLOCK>; A = 0 when it worked.
;; Also: writef (DRICPM22)
BiosWrite = BIOS_BASE + 3 * 14

;; The BIOS's sector translation: BC = the record on the track, DE = the drive's table; HL = the sector.
;; Also: sectran (DRICPM22)
BiosTranslateSector = BIOS_BASE + 3 * 16

; Constants.

;; What <BdosFunction::RETURN_VERSION_NUMBER> returns: CP/M 2.2.
;; Also: dvers (DRICPM22)
BDOS_VERSION = $22

;; The levels of the BDOS's stack, two bytes each.
;; Also: ssize (DRICPM22)
STACK_LEVELS = 24

;; A flag that is set. 0 is one that is clear.
;; Also: true (DRICPM22)
SET = $FF

.org BDOS_BASE

;; The BDOS's serial number, 0 here.
BdosSerialNumber:
    .res SERIAL_NUMBER_SIZE

;; The BDOS's entry. <CallBdos> is the rest of it.
;; In: C = the function, DE = its parameter
.proc BdosEntry
    jp CallBdos
.endproc
.assert BdosEntry = BDOS_ENTRY, "The entry follows the serial number."

; The routines the BDOS goes to for its four errors, by these addresses, so that a program or a BIOS can put its own
; here.

;; The routine for a record that couldn't be read or written.
;; Also: pererr (DRICPM22)
BadSectorVector:
    .word BadSectorError

;; The routine for a drive that isn't there.
;; Also: selerr (DRICPM22)
SelectVector:
    .word SelectError

;; The routine for a write to a read-only drive.
;; Also: roderr (DRICPM22)
ReadOnlyDriveVector:
    .word ReadOnlyDriveError

;; The routine for a change to a read-only file.
;; Also: roferr (DRICPM22)
ReadOnlyFileVector:
    .word ReadOnlyFileError

;; Runs a function on the BDOS's own stack, and goes back to the program by way of <EndCall>.
;; In: C = the function, DE = its parameter
;; Out: HL = the result, which starts as 0 for a function that sets none, A = its low byte, B = its high byte
;; Also: bdose (DRICPM22)
.proc CallBdos
    ex de,hl
    ld [Parameter],hl
    ex de,hl
    ld a,e
    ld [ParameterLow],a
    ld hl,0
    ld [ReturnValue],hl

    ; Change to the BDOS's stack.
    add hl,sp
    ld [CallerStack],hl
    ld sp,BdosStack
    xor a
    ld [FcbDrive],a
    ld [DriveReselected],a
    ld hl,EndCall
    push hl

    ; Jump to the function, with a byte parameter in C and a word one in DE.
    ld a,c
    cp FUNCTION_COUNT
    ret nc
    ld c,e
    ld hl,FunctionTable
    ld e,a
    ld d,0
    add hl,de
    add hl,de
    ld e,[hl]
    inc hl
    ld d,[hl]
    ld hl,[Parameter]
    ex de,hl
    jp [hl]
.endproc

;; The functions' routines, by number (<BdosFunction>). Digital Research's source counts the first twelve as diskf, the
;; first disk function.
;; Also: functab (DRICPM22)
FunctionTable:
    .word BiosWarmBoot, ConsoleInputFunction, PrintExpandingTabs, ReaderInputFunction
    .word BiosPunchOutput, BiosListOutput, DirectConsoleFunction, GetIoByteFunction
    .word SetIoByteFunction, PrintStringFunction, ReadLine, ConsoleStatusFunction
    .word VersionFunction, ResetDisksFunction, SelectDiskFunction, OpenFileFunction
    .word CloseFileFunction, SearchFirstFunction, SearchNextFunction, DeleteFileFunction
    .word ReadSequentialFunction, WriteSequentialFunction, MakeFileFunction, RenameFileFunction
    .word LoginVectorFunction, CurrentDiskFunction, SetDmaFunction, AllocationFunction
    .word ProtectDrive, ReadOnlyVectorFunction, SetAttributesFunction, DiskParametersFunction
    .word UserCodeFunction, ReadRandomFunction, WriteRandomFunction, FileSizeFunction
    .word SetRandomRecord, ResetDriveFunction, ReturnToCaller, ReturnToCaller
    .word WriteZeroFillFunction

;; How many functions there are. This number or a greater one does nothing, and returns 0.
;; Also: nfuncs (DRICPM22)
FUNCTION_COUNT = (* - FunctionTable) / 2
.assert FUNCTION_COUNT = BdosFunction::WRITE_RANDOM_ZERO_FILL + 1, "The table has an entry for each function."

; The errors.

;; `Bdos Err On A: Bad Sector`: waits for a key. Control-C warm boots; any other goes on as if the record were good.
;; Also: persub (DRICPM22)
.proc BadSectorError
    ld hl,BadSectorText
    call PrintError
    cp Ascii::ETX
    jp z,WarmBootJump
    ret
.endproc

;; `Bdos Err On A: Select`: waits for a key, then warm boots.
;; Also: selsub (DRICPM22)
.proc SelectError
    ld hl,SelectText
    jp WaitAndReboot
.endproc

;; `Bdos Err On A: R/O`: waits for a key, then warm boots.
;; Also: rodsub (DRICPM22)
.proc ReadOnlyDriveError
    ld hl,ReadOnlyText
    jp WaitAndReboot
.endproc

;; `Bdos Err On A: File R/O`: waits for a key, then warm boots.
;; Also: rofsub (DRICPM22)
.proc ReadOnlyFileError
    ld hl,ReadOnlyFileText
    ; Falls into WaitAndReboot.
.endproc

;; Prints an error, waits for a key and warm boots.
;; In: HL = the text, as <PrintError> takes it
;; Also: waiterr (DRICPM22)
.proc WaitAndReboot
    call PrintError
    jp WarmBootJump
.endproc

;; The start of every error.
;; Also: dskmsg (DRICPM22)
ErrorText:
    .byte "Bdos Err On "

;; The drive's letter goes in the first of these.
;; Also: dskerr (DRICPM22)
ErrorDrive:
    .byte " : $"

;; Also: permsg (DRICPM22)
BadSectorText:
    .byte "Bad Sector$"

;; Also: selmsg (DRICPM22)
SelectText:
    .byte "Select$"

;; The read-only file's text goes on into the drive's.
;; Also: rofmsg (DRICPM22)
ReadOnlyFileText:
    .byte "File "

;; Also: rodmsg (DRICPM22)
ReadOnlyText:
    .byte "R/O$"

;; Prints an error on a new line, and waits for a key.
;; In: HL = the text, which ends with a dollar sign
;; Out: A = the key
;; Also: errflg (DRICPM22)
.proc PrintError
    push hl
    call NewLine
    ld a,[SelectedDrive]
    add a,'A'
    ld [ErrorDrive],a
    ld bc,ErrorText
    call PrintText
    pop bc
    call PrintText
    ; Falls into ReadKey.
.endproc

.include "BdosConsole.asm"
.include "BdosDisk.asm"
.include "BdosDirectory.asm"
.include "BdosFiles.asm"
.include "BdosFunctions.asm"

; The BDOS's data.

;; What <MakeEntry> searches for, a free entry.
;; Also: efcb (DRICPM22)
EmptyFcb:
    .byte EMPTY_ENTRY

;; A bit for each read-only drive, A: in bit 0.
;; Also: rodsk (DRICPM22)
ReadOnlyDrives:
    .word 0

;; A bit for each drive that is logged in, A: in bit 0.
;; Also: dlog (DRICPM22)
LoggedInDrives:
    .word 0

;; Where the program's records are read to and written from.
;; Also: dmaad (DRICPM22)
RecordAddress:
    .word DefaultBuffer

; The current drive's addresses, from its disk parameter header, which the BIOS keeps. The first three are of scratch
; words in the header itself, so that each drive has its own.

;; The address of the word that counts the directory's entries up to the last one used.
;; Also: cdrmaxa (DRICPM22)
DirectoryEndPointer:
    .res 2

;; The address of the word that holds the track the drive is on.
;; Also: curtrka (DRICPM22)
TrackPointer:
    .res 2

;; The address of the word that holds that track's first record.
;; Also: curreca (DRICPM22)
TrackRecordPointer:
    .res 2

;; The buffer for a directory record, which the drives share. This and the next three are copied from the header.
;; Also: buffa (DRICPM22)
DirectoryBuffer:
    .res 2

;; The drive's parameter block, copied to <RecordsPerTrack> on.
;; Also: dpbaddr (DRICPM22)
ParameterBlock:
    .res 2

;; The checksums of the directory's records, a byte each.
;; Also: checka (DRICPM22)
ChecksumVector:
    .res 2

;; The allocation bits: one for each block, from bit 7 of the first byte, set when the block is in use.
;; Also: alloca (DRICPM22)
AllocationVector:
    .res 2

;; The size of the addresses copied from the header.
;; Also: addlist (DRICPM22)
HEADER_ADDRESSES_SIZE = * - DirectoryBuffer

; The current drive's parameters, copied from its parameter block.

;; The records on a track.
;; Also: sectpt (DRICPM22)
RecordsPerTrack:
    .res 2

;; The block size, as the power of two that is its records: 3 for 1K, to 7 for 16K.
;; Also: blkshf (DRICPM22)
BlockShift:
    .res 1

;; The records in a block, less one.
;; Also: blkmsk (DRICPM22)
BlockMask:
    .res 1

;; The extents a directory entry holds, less one.
;; Also: extmsk (DRICPM22)
ExtentMask:
    .res 1

;; The last block's number.
;; Also: maxall (DRICPM22)
LastBlock:
    .res 2

;; The last directory entry's number.
;; Also: dirmax (DRICPM22)
LastEntry:
    .res 2

;; The first 16 allocation bits, which have the directory's own blocks set.
;; Also: dirblk (DRICPM22)
DirectoryBlocks:
    .res 2

;; How many directory records have checksums: 0 for a disk that can't be changed.
;; Also: chksiz (DRICPM22)
CheckedRecords:
    .res 2

;; The tracks before the directory, which hold CP/M itself.
;; Also: offset (DRICPM22)
ReservedTracks:
    .res 2

;; The size of the parameters copied from the block.
;; Also: dpblist (DRICPM22)
PARAMETER_BLOCK_SIZE = * - RecordsPerTrack

; Variables.

;; The drive's sector translation table, or 0 for none.
;; Also: tranv (DRICPM22)
TranslateTable:
    .res 2

;; Set when <CloseFile> has written the entry, for <OpenNextExtent>.
;; Also: fcbcopied (DRICPM22)
EntryWritten:
    .res 1

;; Set for a read, clear for a write.
;; Also: rmf (DRICPM22)
Reading:
    .res 1

;; What the functions that work on every matching file return: 0 once a search has found one, else <NOT_FOUND>.
;; Also: dirloc (DRICPM22)
AnyFound:
    .res 1

;; How a record is read or written: <ACCESS_SEQUENTIAL>, <ACCESS_RANDOM> or <ACCESS_ZERO_FILL>.
;; Also: seqio (DRICPM22)
AccessMode:
    .res 1

;; The low byte of the parameter.
;; Also: linfo (DRICPM22)
ParameterLow:
    .res 1

;; The place in the disk map of a block being added.
;; Also: dminx (DRICPM22)
MapIndex:
    .res 1

;; How many of an entry's bytes the search compares.
;; Also: searchl (DRICPM22)
MatchLength:
    .res 1

;; The FCB the search compares with.
;; Also: searcha (DRICPM22)
MatchFcb:
    .res 2

;; Not used.
;; Also: tinfo (DRICPM22)
UnusedParameter:
    .res 2

;; Set when the disk map's block numbers are bytes, clear when they are words.
;; Also: single (DRICPM22)
ByteBlocks:
    .res 1

;; Set when <SelectFcbDrive> has run, so that <EndCall> puts the drives back.
;; Also: resel (DRICPM22)
DriveReselected:
    .res 1

;; The drive that was current when the function was called.
;; Also: olddsk (DRICPM22)
DriveBefore:
    .res 1

;; The FCB's drive byte as the program had it, or 0 when the FCB named no drive.
;; Also: fcbdsk (DRICPM22)
FcbDrive:
    .res 1

;; The extent's record count.
;; Also: rcount (DRICPM22)
RecordCount:
    .res 1

;; Which of its directory entry's extents the FCB is on.
;; Also: extval (DRICPM22)
ExtentInEntry:
    .res 1

;; The record in the extent. The second byte isn't used.
;; Also: vrecord (DRICPM22)
CurrentRecord:
    .res 2

;; The record or, while it is worked out, the block to read or write, counted from the directory's start.
;; Also: arecord (DRICPM22)
DiskRecord:
    .res 2

;; The first record of the block.
;; Also: arecord1 (DRICPM22)
BlockRecord:
    .res 2

;; The current directory entry's offset in <DirectoryBuffer>: 0, 32, 64 or 96.
;; Also: dptr (DRICPM22)
EntryOffset:
    .res 1

;; The current directory entry's number, or <NO_ENTRY>.
;; Also: dcnt (DRICPM22)
EntryNumber:
    .res 2

;; The directory record in the buffer.
;; Also: drec (DRICPM22)
DirectoryRecord:
    .res 2

.assert * <= BIOS_BASE, "The BDOS fits below the BIOS."
