; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE DISK COMMANDS AND THE VECTORS ($F8C8-$FFFF)
;
; The commands that work on whole disks and on blocks: N, S, D, C, R and V, then M, U, OPEN "#" and the B- commands,
; with the BAM and directory helpers they share. The ROM ends with the U commands' table, whose last three words are
; the 6502's vectors.

.scope Commands continued

;; The sectors on the directory's track, 18: 20, as on every track of DOS 1.2's second zone (18 to 24).
DIRECTORY_SECTORS = 20

;; The sectors between the blocks of track 18 that N writes, in the order it writes them.
CLEAR_INTERLEAVE = 3

;; The disk label's length in the BAM block, from <Directory::DISK_LABEL_OFFSET>: the name, padded with shifted spaces
;; ($A0), then the ID and two spaces.
LABEL_LENGTH = 27

;; Where the disk ID is in the label: after the name's 16 characters and two shifted spaces.
LABEL_ID_OFFSET = 18

;; <FileNameDrive>'s bit for a file whose entry was never closed (its type's bit 7 clear), which <Directory::MatchEntry>
;; sets.
NAME_NOT_CLOSED = $20

;; Message 01, `FILES SCRATCHED`: not an error, the message S ends with, its track the count of files.
ERROR_FILES_SCRATCHED = $01

;; Message 22, `READ ERROR`, which the block commands give for a track or sector off the disk. DOS 2.0 has 66,
;; ILLEGAL TRACK OR SECTOR, for it; DOS 1.2 has no such message.
ERROR_BLOCK_OFF_DISK = $22

;; <FileNameEntry>'s bits that hold the sector of the entry's directory block; the other three are the entry's offset
;; in the block, a multiple of 32.
ENTRY_SECTOR_BITS = %00011111

;; Where a directory entry's name starts, after its type and its first block's track and sector.
ENTRY_NAME = 3

;; A file name's length in a directory entry, padded with shifted spaces.
NAME_LENGTH = 16

;; The N command: formats a disk and gives it a name and an ID (N0:NAME,ID), or clears the directory and BAM of a disk
;; already formatted, keeping its ID (N0:NAME).
;;
;; The drive is the digit before the ':', or <LastDrive> without one (the 33 the code checks for, a name whose drive
;; was defaulted, cannot happen: the parser's first name always has its ':'). With an ID after the name's ',', the ID
;; goes into the drive's <DiskId> and the disk is formatted (<Format>); without one, the drive is initialized
;; (<Bam::InitializeDrive>, which frees its channels and reads its ID). Either way the BAM's page is cleared and written
;; to every block of track 18 from 2 to 19, three sectors apart, then to 18/1 as the directory's empty first block (a
;; link of 0 and $FF); then a new BAM is built in it (<Bam::BuildEmpty>: every block free but 18/0 and 18/1) with the
;; label (the name, the ID and two spaces) and written to 18/0. The command ends by jumping to <Finish>, which returns
;; to the caller.
;;
;; Unlike DOS 2.0's, there is no format letter to check or write. With an ID, no channel is freed first, so a channel
;; open on the drive keeps its buffers, and <Format> takes buffers 0 and 1 whoever holds them.
;; In: CommandBuffer = the command, with the drive, the name and perhaps the ID
;; Errors: 21, READ ERROR, for a format that fails (<Format>); those of initializing the drive and of writing the
;;   blocks (26, WRITE PROTECT ON, for one); the parser's 34 and 30 before the command runs
.proc New
    ; The drive: the command takes only the first name, and must name a drive.
    jsr SetFirstDrive
    lda FileNameDrive
    bpl Drive
    lda #ERROR_INVALID_NAME
    jmp Fail

    ; Its LED on, X its place in DiskId; an ID after the name's comma means a format from track 1.
    Drive:
    and #$01
    sta DriveNumber
    asl a
    tax
    jsr Bam::TurnOnActivityLed
    ldy FileNameStart + 1
    cpy CommandLength
    beq ReadBam
    lda a:CommandBuffer,y
    sta DiskId,x
    lda a:CommandBuffer + 1,y
    sta DiskId + 1,x
    lda #$01
    sta Track
    jsr Format

    ; Format returns only on success, with zero set: always taken.
    beq Build

    ; No ID: the drive initialized, its ID read from the disk.
    ReadBam:
    jsr Bam::InitializeDrive

    ; The BAM's page, at <Pointer>, cleared.
    Build:
    ldx DriveNumber
    lda BamPages,x
    sta Pointer + 1
    lda #$00
    sta Pointer
    tay
    ClearPage:
    sta (Pointer),y
    iny
    bne ClearPage

    ; The page is written through the drive's BAM buffer, whose pointer is left at the label for the name.
    txa
    clc
    adc #BAM_BUFFER
    sta JobNumber
    asl a
    tax
    lda #Directory::DISK_LABEL_OFFSET
    sta BufferPositions,x

    ; Every block of track 18 but 0 and 1 is written with it, cleared, three sectors apart: 4 to 19, 3 to 18, then
    ; 2 to 17, the lap that would reach 1 ending the loop.
    lda #1 + CLEAR_INTERLEAVE
    sta Sector
    lda #Directory::DIRECTORY_TRACK
    sta Track
    ClearNext:
    jsr Jobs::WriteTrackSector
    lda Sector
    clc
    adc #CLEAR_INTERLEAVE
    sta Sector
    cmp #DIRECTORY_SECTORS
    bcc ClearNext
    sbc #DIRECTORY_SECTORS - 1
    sta Sector
    tax
    dex
    bne ClearNext

    ; 18/1, the directory's first block: empty, with a link of 0 and $FF, the last block, all used.
    ldy #$01
    lda #$FF
    sta (Pointer),y
    jsr Jobs::WriteTrackSector

    ; A new BAM, with 18/0 and 18/1 used: track 18's count 2 short, and their bits clear.
    dec Sector
    jsr Bam::BuildEmpty
    ldy #Directory::DIRECTORY_TRACK * 4
    lda #DIRECTORY_SECTORS - 2
    sta (Pointer),y
    iny
    lda #%11111100
    sta (Pointer),y

    ; The label: the name, padded, then the ID and two spaces.
    ldy JobNumber
    ldx FileNameStart
    lda #LABEL_LENGTH
    jsr CopyName
    ldy #LABEL_ID_OFFSET
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta (BufferPointer),y
    iny
    lda DiskId + 1,x
    sta (BufferPointer),y
    iny
    lda #' '
    sta (BufferPointer),y
    iny
    sta (BufferPointer),y

    ; The BAM written to 18/0.
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; The S command: scratches (deletes) files, S0:NAME1,NAME2..., with patterns, and with =P (or S, U, D) after the
;; names to scratch only files of that type (<TakeType>). Each matching entry is deleted and its block written at once
;; (<Directory::DeleteEntry>), then the file's chain is freed (<Bam::FreeChain>, which writes the BAM), unless the file
;; was never closed (its blocks stay as the BAM has them until a V). Ends with message 01, `FILES SCRATCHED`, its track
;; the count of files, through <Finish>'s entry that takes the message in A, which returns to the caller.
;;
;; Unlike DOS 2.0's, it scratches open files too, and DOS 1.2 has no locked files or side sectors.
;; Errors: those of the search and of reading and writing the directory, the chains and the BAM (71, DIR ERROR, for a
;;   track whose count no longer matches its bits); the parser's 34 and 30 before the command runs
.proc Scratch
    jsr TakeType
    jsr SetDrives
    jsr Directory::ChooseDrives
    lda #$00
    sta FilesScratched
    jsr Directory::FindFile::First
    bmi Done

    ; A match: its entry deleted, then its chain freed unless it was never closed.
    Match:
    jsr Directory::DeleteEntry
    ldx EntryFound
    lda #NAME_NOT_CLOSED
    and FileNameDrive,x
    bne Count
    ldx EntryFound
    lda FileNameTrack,x
    and #$7F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr Bam::FreeChain

    ; One more scratched; the next match, the search going on from the entry.
    Count:
    inc FilesScratched
    jsr Directory::FindFile
    bpl Match

    ; Message 01 with the count as its track and sector 0.
    Done:
    lda FilesScratched
    sta Track
    lda #ERROR_FILES_SCRATCHED
    ldy #$00
    sty Sector
    jmp Finish::Report
.endproc

.endscope

.scope Bam continued

;; Frees a chain of blocks from <Track> and <Sector> along their links: each block is freed in the BAM (<MarkFree>) and
;; read, on the internal read channel, for its link to the next. At the last block (a link to track 0), the BAM is
;; checked and written (<WriteForChannel>) and the channel freed. S uses it for a file's blocks.
;;
;; DOS 1.2's <MarkFree> counts a block free whatever its bit was, so a chain with a block already free leaves its
;; track's count one too high, and the BAM's check fails with 71.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: those of reading the chain (20, READ ERROR, for a link to a track off the disk), 71, DIR ERROR, when a
;;   track's count of free blocks does not match its bits, and those of writing the BAM
.proc FreeChain
    jsr MarkFree
    jsr Files::OpenInternalRead

    ; Each block: the link at its start goes into Track and Sector; track 0 is the last.
    Next:
    lda #$00
    jsr Files::SetPointer
    jsr Files::ReadByte
    sta Track
    jsr Files::ReadByte
    sta Sector
    lda Track
    bne FreeNext
    jsr WriteForChannel
    jmp Files::FreeChannel

    ; Frees the next block and reads it.
    FreeNext:
    jsr MarkFree
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Directory continued

;; Deletes the directory entry at <BufferPointer> (its type and its first block's track set to 0), and writes its block
;; back and waits for it.
;;
;; The block written is <JobNumber>'s buffer, which the search set; the active buffer the routine looks up is not used.
;; DOS 2.0's clears only the type.
;; In: BufferPointer = the entry, JobNumber = the buffer that holds its block, Track = the block's track,
;;   Sector = its sector, DriveNumber = the drive
;; Errors: those of writing the block
.proc DeleteEntry
    ldy #$00
    tya
    sta (BufferPointer),y
    iny
    sta (BufferPointer),y
    dey
    jsr Files::GetActiveBuffer
    jmp Jobs::WriteTrackSector
.endproc

.endscope

.scope Commands continued

;; The tries a pass of <ReadCopyBlocks> allows its failed reads between them, before it gives up.
COPY_RETRIES = 10

;; The D command, D1=0: duplicates the disk in one drive onto the disk in the other, track by track: both drives are
;; real, so it formats the destination disk (the drive before the '=') with the source's ID and then copies every
;; block of every track, 1 to 35, that the source has written.
;;
;; The digit after the '=' is checked, but not used: the source is always the other drive, so D1=1 copies drive 0
;; onto drive 1. Both drives' LEDs are lit. The source is initialized (<Bam::InitializeDrive>, which frees its channels
;; and reads its ID and BAM); its ID becomes the destination's in <DiskId>, so that the headers written and the blocks
;; copied carry it; the destination is formatted from track 1 (<Format>). Each track is then copied (<CopyTrack>), up to
;; 11 blocks at a time, through buffers 0 to 10, whoever holds them. At the end the destination is initialized, which
;; frees its channels and reads its new BAM, and the command ends with <Finish>, which returns to the caller.
;;
;; A block the source never wrote (DOS 1.2's format writes only headers) is not written to the destination, which
;; keeps the copy's format. Unlike DOS 2.0's, the destination's channels are not freed before the format.
;; Errors: 30, SYNTAX ERROR, for a command without '=' or with a character other than 0 or 1 on either side of it; those
;;   of initializing the drives; 21, READ ERROR, for a format that fails; a READ ERROR (20, 21 or 23 to 29) for a source
;;   block that still fails after the pass's ten retries, which ends the copy part way. A write that fails is retried
;;   for ever (<WriteCopyBlocks>), so a write-protected destination hangs the drive.
.proc Duplicate
    ; The '=' and a drive digit on each side of it.
    lda #'='
    jsr ScanFor
    bne Drives
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail
    Drives:
    lda a:CommandBuffer,y
    jsr DriveDigit
    bmi BadSyntax
    tax
    dey
    dey
    lda a:CommandBuffer,y
    jsr DriveDigit
    bmi BadSyntax

    ; The source is the destination's other drive. Both LEDs on, and the source initialized.
    eor #$01
    sta DriveNumber
    lda #LED_DRIVE0 + LED_DRIVE1
    ora Riot2PortB
    sta Riot2PortB
    jsr Bam::InitializeDrive

    ; The destination: the source's ID copied to its place in DiskId (Y the destination's, X the source's), and its
    ; disk formatted.
    lda DriveNumber
    eor #$01
    sta DriveNumber
    asl a
    tay
    eor #$02
    tax
    lda DiskId,x
    sta a:DiskId,y
    lda DiskId + 1,x
    sta a:DiskId + 1,y
    lda #$01
    sta Track
    jsr Format

    ; Each track from 1 to 35, its sectors from the last down. Then the destination's new BAM is read.
    NextTrack:
    lda Track
    jsr SectorsOnTrack
    sta Sector
    dec Sector
    jsr CopyTrack
    inc Track
    lda Track
    cmp #TRACK_LIMIT
    bne NextTrack
    jsr Bam::InitializeDrive
    jmp Finish
.endproc

;; Copies <Track> from the other drive to <DriveNumber>'s, from <Sector> down to sector 0: every copy buffer's job is
;; given the track (<SetCopyTracks>), then up to 11 blocks at a time are read (<SetCopyHeaders>, <ReadCopyBlocks>) and
;; written (<WriteCopyBlocks>).
;; In: Track = the track, Sector = its last sector, DriveNumber = the destination
;; Out: Sector = $FF
;; Errors: as <ReadCopyBlocks>'
.proc CopyTrack
    jsr SetCopyTracks

    ; Each pass, until the track is done.
    NextPass:
    jsr SetCopyHeaders
    jsr ReadCopyBlocks
    jsr WriteCopyBlocks
    lda Sector
    bpl NextPass
    rts
.endproc

;; Sets the copy buffers' entries of <JobTracks>, 0 to <LAST_COPY_BUFFER>, to <Track>: DOS 1.2 gives the controller
;; each job's track apart from its header.
;; In: Track = the track
;; Out: X = $FF, A = the track
;; Keeps: Y
.proc SetCopyTracks
    ldx #LAST_COPY_BUFFER
    lda Track
    NextBuffer:
    sta JobTracks,x
    dex
    bpl NextBuffer
    rts
.endproc

;; Sets the headers of the next blocks to copy: buffer <LAST_COPY_BUFFER> gets <Sector>, the buffer below it the sector
;; below, and so on, until sector 0 or buffer 0. Each header has <DriveNumber>'s ID (the source's, copied), <Track> and
;; the sector. <JobCommand> = the source's drive, for <ReadCopyBlocks>.
;; In: Track = the track, Sector = the first sector to copy, DriveNumber = the destination
;; Out: Temporary+2 = the lowest buffer used, Sector = the next sector to copy, $FF when the track is done,
;;   JobCommand = the source's drive
.proc SetCopyHeaders
    lda DriveNumber
    eor #$01
    sta JobCommand
    lda #LAST_COPY_BUFFER
    sta Temporary + 2

    ; The buffer's header, at 8 times its number; then the sector and the buffer below. Past buffer 0, Temporary+2
    ; goes back to 0.
    NextSector:
    lda Temporary + 2
    asl a
    asl a
    asl a
    tay
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta JobHeaders,y
    lda DiskId + 1,x
    sta JobHeaders + 1,y
    lda Track
    sta JobHeaders + 2,y
    lda Sector
    sta JobHeaders + 3,y
    dec Sector
    bmi Return
    dec Temporary + 2
    bpl NextSector
    inc Temporary + 2
    Return:
    rts
.endproc

;; Reads the blocks whose headers <SetCopyHeaders> set, from the source drive: a read job is put in <JobQueue> for each
;; buffer from <Temporary>+2 to <LAST_COPY_BUFFER>, all queued at once for the controller, then each is waited for. A
;; read that ends with <Controller::RESULT_NO_DATA_BLOCK>, a sector the source never wrote, is taken as done, for
;; <WriteCopyBlocks> to skip; any other failure is queued again, up to <COPY_RETRIES> times for the whole pass.
;; In: Temporary+2 = the lowest buffer, JobCommand = the source's drive
;; Out: JobCommand = the read job's code, X = <LAST_COPY_BUFFER>
;; Errors: a READ ERROR from the failed job's result, with its header's track and sector, through <Errors::JobError>,
;;   once the retries are spent
.proc ReadCopyBlocks
    lda JobCommand
    ora #JOB_READ
    sta JobCommand
    ldx Temporary + 2

    ; Each buffer's read queued.
    StartNext:
    sta JobQueue,x
    cpx #LAST_COPY_BUFFER
    beq WaitAll
    inx
    bne StartNext

    ; Then each waited for, from the lowest buffer, while bit 7 says the controller is on it.
    WaitAll:
    ldx Temporary + 2
    ldy #COPY_RETRIES
    WaitNext:
    lda JobQueue,x
    bmi WaitNext
    cmp #Controller::RESULT_NO_DATA_BLOCK
    beq CheckLast
    cmp #Controller::RESULT_OK
    beq CheckLast
    dey
    bpl Retry
    jmp Errors::JobError

    ; A failure queued again; the job code has bit 7 set, so the branch is always taken.
    Retry:
    lda JobCommand
    sta JobQueue,x
    bmi WaitNext

    ; The last buffer done returns.
    CheckLast:
    cpx #LAST_COPY_BUFFER
    beq Return
    inx
    bne WaitNext
    Return:
    rts
.endproc

;; Writes the blocks <ReadCopyBlocks> read to the destination drive, <DriveNumber>: a write job is queued for each
;; buffer from <Temporary>+2 to <LAST_COPY_BUFFER>, then each is waited for. A buffer whose read found no data block is
;; not written: its place in <JobQueue> is set to <Controller::RESULT_OK>. The headers are the reads', the ID included.
;;
;; A write that fails is queued again with no limit, so a write that can never succeed (a write-protected disk, 26)
;; hangs the drive here; DOS 2.0 reports it.
;; In: Temporary+2 = the lowest buffer, DriveNumber = the destination
;; Out: JobCommand = the write job's code, X = <LAST_COPY_BUFFER>
.proc WriteCopyBlocks
    lda #JOB_WRITE
    ora DriveNumber
    sta JobCommand
    ldx Temporary + 2

    ; Each buffer: a write queued, or for a block the source lacks, done at once. A is the job's code throughout.
    StartNext:
    ldy JobQueue,x
    cpy #Controller::RESULT_NO_DATA_BLOCK
    bne Start
    lda #Controller::RESULT_OK
    sta JobQueue,x
    lda JobCommand
    bne CheckLastStarted
    Start:
    sta JobQueue,x
    CheckLastStarted:
    cpx #LAST_COPY_BUFFER
    beq WaitAll
    inx
    bne StartNext

    ; Then each waited for, from the lowest buffer; a failure is queued again, the branch always taken.
    WaitAll:
    ldx Temporary + 2
    WaitNext:
    lda JobQueue,x
    bmi WaitNext
    cmp #Controller::RESULT_OK
    beq CheckLast
    lda JobCommand
    sta JobQueue,x
    bmi WaitNext

    ; The last buffer done returns.
    CheckLast:
    cpx #LAST_COPY_BUFFER
    beq Return
    inx
    bne WaitNext
    Return:
    rts
.endproc

;; Formats the disk in <DriveNumber>: the controller does it, with code the DOS gives it. The two pages from
;; <FormatCode> are copied to <Buffers>, buffers 0 and 1 (which the controller sees at $0500, where the code is built
;; to run); buffer 0's header gets <Track> and the drive's <DiskId>, the ID every header will carry, and its entry of
;; <JobTracks> track 1; and an execute job (<JOB_EXECUTE>) for the drive is put in buffer 0's place in <JobQueue>
;; directly, with no retries. The DOS waits for the controller to finish. Buffers 0 and 1 are overwritten whatever holds
;; them.
;; In: DriveNumber = the drive, Track = 1, the first track
;; Out: zero = set (it returns only on success)
;; Errors: a result other than <Controller::RESULT_OK> ends the command as <Controller::RESULT_NO_SYNC> would, 21,
;;   READ ERROR, with buffer 0's header's track and sector, through <Errors::JobError>
.proc Format
    ldy #$00

    ; The code, a byte of each page at a time.
    CopyCode:
    lda FormatCode,y
    sta Buffers,y
    lda FormatCode + $100,y
    sta Buffers + $100,y
    iny
    bne CopyCode

    ; Buffer 0's header and track, then its execute job.
    lda #$00
    jsr Jobs::SetHeader::ForBuffer
    lda #$01
    sta JobTracks
    lda DriveNumber
    ora #JOB_EXECUTE
    sta JobQueue

    ; Waits while the job's bit 7 says it is being done.
    Wait:
    lda JobQueue
    bmi Wait
    cmp #Controller::RESULT_OK
    beq Return
    lda #Controller::RESULT_NO_SYNC
    ldx #$00
    jmp Errors::JobError
    Return:
    rts
.endproc

;; The C command, which copies files on and between the drives: C0:NEW=1:OLD copies a file; C0:NEW=0:OLD1,1:OLD2 joins
;; several into a new file, byte for byte (a program's load address included). The new file gets the first source's
;; type. It is written on the internal write channel (<Files::OpenInternalWrite>, its entry made at once with
;; <Directory::AddEntry>), each source read on the internal read channel, and the new file closed (<Files::Close>, which
;; closes its entry and writes the BAM). Ends with <Finish>, which returns to the caller.
;;
;; DOS 1.2's C has no copy of all files (C1=0) and no patterns; DOS 2.0 adds them.
;; Errors:
;;   62 = FILE NOT FOUND, a source does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   72 = DISK FULL, through the allocation
;;   and those of the search, of reading and writing the files, and the parser's 34 and 30 before the command runs
.proc Copy
    ; The names looked up; the new file's type is the first source's, from its directory entry.
    jsr SetDrives
    jsr Directory::ChooseDrives
    jsr Directory::FindAll
    lda FileNameDrive + 1
    lsr a
    and #$0F
    sta FileType
    jsr CheckFiles

    ; The new file on the destination's drive: its channel, its entry, and the channel's entry and type set.
    lda FileNameDrive
    and #$01
    sta DriveNumber
    lda #$00
    sta NameIndex
    jsr Files::OpenInternalWrite
    jsr Directory::AddEntry
    ldy Channel
    sty WriteChannel
    ldx NameIndex
    lda FileNameEntry,x
    sta ChannelEntry,y
    lda DriveNumber
    lsr a
    lda FileType
    rol a
    sta a:ChannelFileType,y
    ldx FirstStreamEnd

    ; Each source, names FirstStreamEnd to SecondStreamEnd - 1: its first block (without the pattern bit) read on its
    ; drive, its channel kept in ReadChannel.
    NextSource:
    stx SecondStreamStart
    lda FileNameSector,x
    sta Sector
    lda FileNameTrack,x
    and #$3F
    sta Track
    lda FileNameDrive,x
    and #$01
    sta DriveNumber
    jsr Files::OpenInternalRead
    lda Channel
    sta ReadChannel
    bpl ReadNext

    ; A byte that is not the source's last is written, then the next read. The LED follows the drive last used.
    CopyByte:
    lda WriteChannel
    sta Channel
    pla
    jsr Files::WriteByte
    jsr Bam::TurnOnActivityLed
    lda ReadChannel
    sta Channel
    ReadNext:
    jsr Files::ReadByte
    pha
    jsr Bam::TurnOnActivityLed
    ldx Channel
    lda ChannelStatus,x
    cmp #CHANNEL_TALK_LAST
    bne CopyByte

    ; The source's last byte written; the next source, or the new file closed.
    lda WriteChannel
    sta Channel
    pla
    jsr Files::WriteByte
    ldx SecondStreamStart
    inx
    cpx SecondStreamEnd
    bcc NextSource
    jsr Files::Close
    jmp Finish
.endproc

;; The R command, R0:NEW=OLD: renames a file. The new name goes on the old name's drive: unless it gave that drive
;; itself, it is marked as defaulted, so the search for it takes both drives. The old name must exist and the new not
;; (<CheckFiles>). The old entry's block (track 18, still in <Track> from the search) is read into the search's buffer,
;; the new name written over the old (16 characters, padded), and the block written back. Ends with <Finish>, which
;; returns to the caller.
;; Errors:
;;   62 = FILE NOT FOUND, the old name does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   and those of the search and of reading and writing the block, and the parser's 34 and 30 before the command runs
.proc Rename
    jsr SetDrives
    lda FileNameDrive + 1
    and #$01
    sta FileNameDrive + 1
    cmp FileNameDrive
    beq LookUp
    ora #$80

    ; Both names looked up, the old one's drive and entry's block read.
    LookUp:
    sta FileNameDrive
    jsr Directory::ChooseDrives
    jsr Directory::FindAll
    jsr CheckFiles
    lda FileNameDrive + 1
    and #$01
    sta DriveNumber
    lda FileNameEntry + 1
    pha
    and #ENTRY_SECTOR_BITS
    sta Sector
    jsr Jobs::ReadTrackSector

    ; The pointer at the entry's name (its offset, 2 past the link, then 3), the new name over it, and the block
    ; written.
    pla
    and #$FF - ENTRY_SECTOR_BITS
    ora #2 + ENTRY_NAME
    jsr Files::SetPointer
    jsr Files::GetActiveBuffer
    tay
    ldx FileNameStart
    lda #NAME_LENGTH
    jsr CopyName
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; Checks that every source (names <FirstStreamEnd> to <SecondStreamEnd>-1) was found, its <FileNameTrack> less the
;; pattern bit not 0, and that no destination (names 0 to <FirstStreamEnd>-1) was. DOS 2.0 splits the sources' half
;; off as a routine of its own.
;; Out: X = $FF
;; Errors: 62 = FILE NOT FOUND, 63 = FILE EXISTS, through <Fail>
;; Keeps: Y
.proc CheckFiles
    ldx SecondStreamEnd

    ; Each source, from the last.
    NextSource:
    dex
    cpx FirstStreamEnd
    bcc TestDestination
    lda FileNameTrack,x
    and #$7F
    bne NextSource
    lda #ERROR_FILE_NOT_FOUND
    jmp Fail

    ; Each destination, from the last.
    TestDestination:
    lda FileNameTrack,x
    and #$7F
    beq NextDestination
    lda #ERROR_FILE_EXISTS
    jmp Fail
    NextDestination:
    dex
    bpl TestDestination
    rts
.endproc

.endscope

.scope Directory continued

;; The V command, V0: the BAM is rebuilt from the directory. Every block is marked free, then used for each closed
;; file's chain and for the directory's own chain, from the BAM's block, 18/0. An entry of a file that was never closed
;; is deleted, so its blocks stay free. The BAM is then checked and written (<Bam::WriteForChannel>), and the command
;; ends by jumping to <Commands::Finish>, which returns to the caller.
;;
;; DOS 1.2 does not read the BAM again after an error, so an error part way leaves the half-rebuilt BAM in RAM, to be
;; written with the drive's next BAM write unless the drive is initialized first.
;; Errors: 20, READ ERROR, for a link to a track off the disk (after its bits are changed); 71, DIR ERROR, for a track
;;   whose count does not match its bits; and the errors of initializing the drive, of reading the directory and the
;;   chains and of writing the BAM
.proc Validate
    ; The drive, its BAM read, then rebuilt in RAM with every block free; and the directory's first entry in use.
    jsr Commands::ParseDriveOnly
    jsr Bam::TurnOnActivityLed
    jsr Bam::InitializeDrive
    jsr Bam::SetPointerAndBuildEmpty
    lda #$00
    sta FreeEntryIndex
    jsr Search
    bne CheckEntry

    ; The directory's end: its own chain, from 18/0, is marked used, then the BAM is checked and written.
    EndOfDirectory:
    lda #$00
    sta Sector
    lda #DIRECTORY_TRACK
    sta Track
    jsr MarkFileBlocks
    jsr Bam::WriteForChannel
    jmp Commands::Finish

    ; A closed file: its chain, from the entry's first block.
    ClosedFile:
    iny
    lda (BufferPointer),y
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    jsr MarkFileBlocks

    ; The next entry in use, its block read again; the directory's end finishes.
    NextFile:
    jsr Search::Again
    beq EndOfDirectory

    ; An entry (Y is 0): closed (bit 7 of its type), or deleted.
    CheckEntry:
    lda (BufferPointer),y
    bmi ClosedFile
    jsr DeleteEntry
    jmp NextFile
.endproc

;; Marks a chain of blocks used in <DriveNumber>'s BAM (<Bam::MarkUsed>), from <Track> and <Sector> along their links,
;; read on the internal read channel, which is freed at the end. A block already used is not counted again.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: 20, READ ERROR, for a link to a track off the disk, and the errors of reading the blocks
.proc MarkFileBlocks
    jsr Bam::SetPointer
    jsr Bam::MarkUsed
    jsr Files::OpenInternalRead

    ; Each block: its link, track 0 for the last, when the channel is freed.
    Next:
    lda #$00
    jsr Files::SetPointer
    jsr Files::GetByte
    sta Track
    jsr Files::GetByte
    sta Sector
    lda Track
    bne Mark
    jmp Files::FreeChannel

    ; The next block used, and read.
    Mark:
    jsr Bam::MarkUsed
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Bam continued

;; The speed zones, each with its own count of sectors a track.
ZONE_COUNT = 4

;; Points <Pointer> (not <BamPointer>) at <DriveNumber>'s BAM, then falls into <BuildEmpty>.
;; In: DriveNumber = the drive
;; Out: Y = 3, X = <ZONE_COUNT>
;; Keeps: Sector
.proc SetPointerAndBuildEmpty
    lda DriveNumber
    clc
    adc #>Drive0Bam
    sta Pointer + 1
    lda #$00
    sta Pointer
    ; Falls into BuildEmpty.
.endproc

;; Builds an empty BAM at <Pointer>: for each track from 1 to 35 its entry of four bytes, the count of its zone's
;; sectors (<ZoneSectorCounts>) and a bit set for each sector, every block free, the directory's included; then the
;; first four bytes, 18 and 1, the link to the directory's first block, 18/1, a 1 (where DOS 2.0 keeps its format
;; letter) and a 0. The label after the entries, at <Directory::DISK_LABEL_OFFSET>, is left as it is.
;; In: Pointer = the BAM
;; Out: Y = 3, X = <ZONE_COUNT>
;; Keeps: Sector
.proc BuildEmpty
    lda Sector
    pha

    ; A track's entry, at Y: its zone's count and bits. <Sector> counts the tracks, from 0 (whose entry the BAM's first
    ; bytes then replace); X is the zone, moving on past its last track.
    ldx #$00
    ldy #$00
    sty Sector
    NextTrack:
    lda ZoneSectorCounts,x
    sta (Pointer),y
    iny
    lda #$FF
    sta (Pointer),y
    iny
    sta (Pointer),y
    iny
    lda ZoneHighSectorBits,x
    sta (Pointer),y
    iny
    inc Sector
    lda ZoneLastTracks,x
    cmp Sector
    bcs NextTrack
    inx
    cpx #ZONE_COUNT
    bcc NextTrack

    ; The first four bytes: the link to 18/1, then 1 and 0.
    ldy #$00
    lda #Directory::DIRECTORY_TRACK
    sta (Pointer),y
    iny
    tya
    sta (Pointer),y
    iny
    sta (Pointer),y
    iny
    lda #$00
    sta (Pointer),y
    pla
    sta Sector
    rts
.endproc

.endscope

.scope Commands continued

;; The place in the command of M-W's count, after M-, the letter and the address's two bytes; the bytes follow it.
MEMORY_COUNT = 5

;; M-R, M-W and M-E: reads, writes or executes the DOS processor's memory. The '-' must be character 1, else 31 SYNTAX
;; ERROR; the address comes from characters 3 and 4, as binary bytes, low first, into <Temporary> (<SetMemoryAddress>).
;;
;; M-R reads one byte, with no count (DOS 2.0's takes one): the byte at the address becomes the error channel's next
;; byte, and the channel's pointer and last byte are set to the message's start, so the computer reads the byte, then
;; the message's first character again and again until the next message. The byte is also stored at
;; <Directory::ListingLine>, a page below <ErrorBuffer>, where nothing reads it for M-R. M-W writes the bytes from
;; character 6 on, as many as character 5 says (0 writes one, the loop testing at its end; a count past the command's
;; end copies the zero page after it). M-E calls the address. None of them ends through <Finish>: the error channel
;; keeps its message, and each returns to the caller after clearing <CommandPointer>. Reached through the command table.
;; Errors: 31 = SYNTAX ERROR, no '-' or a letter other than R, W or E, through <Fail>
.proc Memory
    lda CommandBuffer + 1
    cmp #'-'
    bne BadCommand
    lda CommandBuffer + 2
    cmp #'W'
    beq Write
    cmp #'R'
    beq Read
    cmp #'E'
    bne BadCommand

    ; M-E: calls the address.
    jsr SetMemoryAddress
    jsr Call

    ; Returns with the command buffer emptied.
    Done:
    lda #$00
    sta CommandPointer
    rts

    ; JMP (<Temporary>), which the JSR before it makes a call.
    Call:
    jmp (Temporary)

    ; M-R: the byte as the error channel's next, its pointer and last byte at the message's start.
    Read:
    jsr SetMemoryAddress
    lda (Temporary),y
    sta Directory::ListingLine
    sta ChannelByte + MESSAGE_CHANNEL
    lda #<ErrorBuffer
    sta CommandPointer + 2
    sta ChannelLastByte + MESSAGE_CHANNEL
    jmp Done

    ; 31 SYNTAX ERROR.
    BadCommand:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ; M-W: the bytes from character 6, as many as character 5 says.
    Write:
    jsr SetMemoryAddress
    WriteNext:
    lda a:CommandBuffer + MEMORY_COUNT + 1,y
    sta (Temporary),y
    iny
    cpy CommandBuffer + MEMORY_COUNT
    bcc WriteNext
    jmp Done
.endproc

;; Takes the M command's address, characters 3 and 4, low byte first, into <Temporary>.
;; Out: Temporary = the address, Y = 0
;; Keeps: X
.proc SetMemoryAddress
    lda CommandBuffer + 3
    sta Temporary
    lda CommandBuffer + 4
    sta Temporary + 1
    ldy #$00
    rts
.endproc

;; The U command: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry
;; (<UserJump>), then <Finish>. Reached through the command table.
;; Entry:
;;   Reset = <UserVectorsPointer> = <UserCommandVectors>, the ROM's table (<Startup::Initialize> comes here)
.proc User
    ldy CommandBuffer + 1
    cpy #'0'
    bne Run

    ; U0, and the start-up: the ROM's table.
    Reset:
    L_FD49:                         ; retrocore: ignore=address-name -- until Startup.asm uses User::Reset
    lda #<UserCommandVectors
    sta UserVectorsPointer
    lda #>UserCommandVectors
    sta UserVectorsPointer + 1
    rts

    ; The entry for the character, then Finish.
    Run:
    jsr UserJump
    jmp Finish
.endproc

;; Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the
;; first (<UserRead>), U2 or UB the second (<UserWrite>), U3 to U5 (UC to UE) the three jumps into buffer 2 at $1300,
;; U6 to U8 (UF to UH) the expansion ROM's three, U9 or UI the processor's NMI vector, U: or UJ its reset vector and U;
;; or UK its interrupt vector, the ROM's table ending with the 6502's own vectors. U< to U? (UL to UO) take an address
;; from past the table's end, which wraps round to the start of the zero page, the command buffer's own characters.
;; M-W can point <UserVectorsPointer> at a table of the user's own; U0 puts it back. The routine jumped to returns to
;; this routine's caller.
;; In: Y = the command's second character
.proc UserJump
    dey
    tya
    and #$F
    asl a
    tay
    lda (UserVectorsPointer),y
    sta Pointer
    iny
    lda (UserVectorsPointer),y
    sta Pointer + 1
    jmp (Pointer)
.endproc

.endscope

.scope Files continued

;; OPEN "#": makes a direct-access channel, a buffer the block commands (B-R, B-W, B-P, U1, U2) read and write through.
;; "#" alone takes any free buffer (the highest); "#n" takes buffer n if it is free and a data buffer (0 to 12), else
;; 70, NO CHANNEL. The channel is both the secondary address's read and write channel, its first byte to read is the
;; buffer's number (which the computer reads to know it), and its pointer is at 1. <Files::Open> jumps here; it ends
;; through <Commands::Finish>.
;;
;; A write channel already open on the secondary address is not freed, only replaced in <SecondaryChannels>, so its
;; channel and buffers stay taken.
;; In: CommandLength = the name's length, SecondaryAddress = the channel's secondary address
;; Errors: 70 = NO CHANNEL, the buffer is taken or does not exist, or no channel or buffer is free, through
;;   <Commands::Fail>
.proc OpenDirect
    ldx CommandLength
    dex
    bne Requested
    lda #$01
    jsr GetReadChannel
    jmp SetChannel

    ; 70 NO CHANNEL.
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ; '#n': n from character 1 (parsed by <Commands::BlockParameters>) into FileNameSector; its bit made in Temporary
    ; and Temporary+1.
    Requested:
    ldy #$01
    jsr Commands::BlockParameters::FromY
    ldx FileNameSector
    cpx #BUFFER_COUNT
    bcs NoChannel
    lda #$00
    sta Temporary
    sta Temporary + 1
    sec
    Bit:
    rol Temporary
    rol Temporary + 1
    dex
    bpl Bit

    ; Taken is 70; otherwise it is marked used in BuffersInUse, and a channel with no buffer of its own gets it.
    lda Temporary
    and BuffersInUse
    bne NoChannel
    lda Temporary + 1
    and BuffersInUse + 1
    bne NoChannel
    lda Temporary
    ora BuffersInUse
    sta BuffersInUse
    lda Temporary + 1
    ora BuffersInUse + 1
    sta BuffersInUse + 1
    lda #$00
    jsr GetReadChannel
    lda Channel
    asl a
    tax
    lda FileNameSector
    sta ChannelBuffer,x

    ; The channel set up: the write channel too, last byte $FF, ready to talk and listen, the buffer's number as the
    ; first byte to read, the pointer at 1, the direct type.
    SetChannel:
    lda SecondaryAddress
    asl a
    tax
    lda SecondaryChannels,x
    sta SecondaryChannels + 1,x
    tay
    lda #$FF
    sta a:ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta a:ChannelStatus,y
    tya
    asl a
    tax
    lda ChannelBuffer,x
    sta ChannelByte,y
    asl a
    tax
    lda #$01
    sta BufferPositions,x
    lda #TYPE_DIRECT + TYPE_DIRECT
    sta a:ChannelFileType,y
    jmp Commands::Finish
.endproc

.endscope

.scope Commands continued

;; B-: the block commands, B-A, B-F, B-R, B-W, B-E and B-P. It finds the '-', looks the next letter up in
;; <Block::Subcommands> (no ',' before the '-', else 30 SYNTAX ERROR; not there, 31), sets <CommandNumber> to its
;; index, parses the numbers that follow (<BlockParameters>), and jumps to its handler. Reached through the command
;; table.
;; Entry:
;;   BadSyntax = 30 SYNTAX ERROR, which <BlockParameters> reaches too
;; Errors:
;;   30 = SYNTAX ERROR, a ',' before the '-' or too many numbers, through <Fail>
;;   31 = SYNTAX ERROR, no '-' or an unknown letter, through <Fail>
.proc Block
    ldy #$00
    ldx #$00
    lda #'-'
    jsr ScanFor
    bne Dash

    ; 31 SYNTAX ERROR (no '-' or an unknown letter).
    BadCommand:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ; 30 SYNTAX ERROR.
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ; The '-': no ',' before it, then the letter after, each letter tried from the last.
    Dash:
    txa
    bne BadSyntax
    ldx #BLOCK_SUBCOMMAND_COUNT - 1
    lda a:CommandBuffer,y
    Search:
    cmp Subcommands,x
    beq Dispatch
    dex
    bpl Search
    bmi BadCommand

    ; CommandNumber = the index; the numbers; then the handler from SubcommandHandlers into Temporary, and jumps
    ; there.
    Dispatch:
    stx CommandNumber
    jsr BlockParameters
    lda CommandNumber
    asl a
    tax
    lda SubcommandHandlers + 1,x
    sta Temporary + 1
    lda SubcommandHandlers,x
    sta Temporary
    jmp (Temporary)

    ;; The block commands' letters: A, F, R, W, E, P.
    Subcommands:
    .byte "AFRWEP"
    .assert * = Subcommands + BLOCK_SUBCOMMAND_COUNT, "BLOCK_SUBCOMMAND_COUNT letters."

    ;; Their handlers, in <Subcommands>' order: <BlockAllocate>, <BlockFree>, <BlockRead>, <BlockWrite>, <BlockExecute>,
    ;; <SetBufferPosition>.
    SubcommandHandlers:
    .word BlockAllocate
    .word BlockFree
    .word BlockRead
    .word BlockWrite
    .word BlockExecute
    .word SetBufferPosition
.endproc

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights, each
;; into the parameter list (<ParseNumber>): <FileNameSector> the low bytes, <FileNameTrack> the high, and
;; <FirstStreamEnd> counts them. Any other character is a number, 0 if it is no digit. A fifth number is 30 SYNTAX
;; ERROR.
;; Entry:
;;   FromY = from character Y (<Files::OpenDirect> comes here for "#n")
;; Out: FirstStreamEnd = the numbers, FileNameSector = their low bytes, FileNameTrack = their high
;; Errors: 30 = SYNTAX ERROR, too many numbers, through <Block::BadSyntax>
.proc BlockParameters
    ldy #$00
    ldx #$00
    lda #':'
    jsr ScanFor
    bne FromY
    ldy #$03

    ; From character Y: a separator is skipped.
    FromY:
    lda a:CommandBuffer,y
    cmp #' '
    beq Skip
    cmp #CURSOR_RIGHT
    beq Skip
    cmp #','
    bne Number

    ; Past a separator; at the command's end, returns.
    Skip:
    iny
    cpy CommandLength
    bcc FromY
    rts

    ; A number, then the next; the fifth is a syntax error.
    Number:
    jsr ParseNumber
    inc FirstStreamEnd
    ldy SecondStreamStart
    cpx #FILE_NAME_COUNT - 1
    bcc Skip
    bcs Block::BadSyntax
.endproc

;; Reads the decimal number at Y into the parameter list at X = <FirstStreamEnd>: <FileNameSector>,X the low byte and
;; <FileNameTrack>,X the high. Only its last three digits count, and any character from $30 to $3F is taken as a digit,
;; by its low four bits (so ':' counts as 10). <SecondStreamStart> = the place after it.
;; In: Y = the number's place in <CommandBuffer>
;; Out: X = the list's index, <FirstStreamEnd>; A = the low byte, SecondStreamStart = the place after the number,
;;   Temporary+3 = the high byte
.proc ParseNumber
    lda #$00
    sta Temporary
    sta Temporary + 1
    sta Temporary + 3
    ldx #$FF

    ; Each digit, the earlier ones moved up through Temporary, Temporary+1 and Temporary+2.
    Digit:
    lda a:CommandBuffer,y
    cmp #'0' + 16
    bcs Convert
    cmp #'0'
    bcc Convert
    and #$0F
    pha
    lda Temporary + 1
    sta Temporary + 2
    lda Temporary
    sta Temporary + 1
    pla
    sta Temporary
    iny
    cpy CommandLength
    bcc Digit

    ; The digits times their place values are summed.
    Convert:
    sty SecondStreamStart
    clc
    lda #$00

    ; Each place, units first (X from $FF; the first INX gives 0, <PlaceValues>' 1; Temporary holds the last digit),
    ; then tens and hundreds.
    Place:
    inx
    cpx #$03
    bcs Store
    ldy Temporary,x

    ; Adds the place value once per unit of the digit, carrying into Temporary+3.
    Add:
    dey
    bmi Place
    adc PlaceValues,x
    bcc Add
    clc
    inc Temporary + 3
    bne Add

    ; Into the parameter list at FirstStreamEnd.
    Store:
    pha
    ldx FirstStreamEnd
    lda Temporary + 3
    sta FileNameTrack,x
    pla
    sta FileNameSector,x
    rts
.endproc

;; 1, 10, 100: the decimal places.
PlaceValues:
    .byte 1, 10, 100

;; B-F drive track sector: checks the block (<CheckBlock>), frees it in the drive's BAM in RAM (<Bam::MarkFree>),
;; then <Finish>. The BAM goes to the disk when it is next written.
;;
;; DOS 1.2's <Bam::MarkFree> counts the block free whatever its bit was, so freeing a free block leaves its track's
;; count one too high, and the next BAM write fails its check with 71, DIR ERROR.
;; Errors: 22 = READ ERROR, the track or sector is off the disk, through <CheckBlock>
.proc BlockFree
    jsr CheckBlock
    jsr Bam::MarkFree
    jmp Finish
.endproc

;; B-A drive track sector: allocates a block in the drive's BAM in RAM. A free block is marked used and the command ends
;; well; a used one is 65, NO BLOCK, with the next free block after it in the message (the rest of its track, then the
;; following tracks to 35, the directory's included), not allocated, or track and sector 0 when none is left.
;; <PendingError> is used as a flag: nonzero once the block asked for was found used.
;;
;; Only <BamPointer>'s high byte is set; its low byte is trusted to be 0. It is <CommandBuffer>'s 41st byte, so a
;; command of 41 characters or more stores its 41st character there, and a B-A before anything sets the pointer again
;; works on the BAM's bytes from that offset.
;; Errors: 65 = NO BLOCK, the block is in use, through <Errors::Abort>; 22 = READ ERROR, the track or sector is off the
;;   disk, through <CheckBlock>; 71, DIR ERROR, for a track whose count does not match its bits (<Bam::LoadTrack>)
.proc BlockAllocate
    jsr CheckBlock
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1

    ; The track's bits (<Bam::LoadTrack>), shifted down to the sector's.
    NextTrack:
    jsr Bam::LoadTrack

    ; The sector's bit into carry: set is free. A used one: the next sector, with PendingError set, and after the
    ; track's last, sector 0 of the next track.
    Search:
    jsr Bam::LoadTrack::ShiftOnce
    bcs Free
    ldx Sector
    inx
    stx Sector
    stx PendingError
    cpx SectorLimit
    bcc Search
    lda #$00
    sta Sector
    ldx Track
    inx
    stx Track
    cpx #TRACK_LIMIT
    bcs Taken

    ; The next track's count of sectors; the check always passes, with carry clear.
    jsr CheckBlock::CheckTrack
    bcc NextTrack

    ; None left: track 0, with sector 0.
    Taken:
    sta Track

    ; 65 NO BLOCK, with Track and Sector.
    NoBlock:
    lda #ERROR_NO_BLOCK
    jmp Errors::Abort

    ; A free block: the one asked for is allocated; another is reported.
    Free:
    ldx PendingError
    bne NoBlock
    jsr Bam::MarkUsed
    jmp Finish
.endproc

;; Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer
;; (<Jobs::ReadTrackSector>).
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, and the errors of reading the block
.proc FetchBlock
    jsr CheckChannelBlock
    jmp Jobs::ReadTrackSector
.endproc

;; Returns the channel's byte at its pointer, without moving it.
;; Out: A = the byte, X = twice the active buffer's number, Y = <Channel>
.proc PeekByte
    jsr Files::BufferIndexes
    lda (BufferPositions,x)
    rts
.endproc

;; B-R channel drive track sector: reads the block, whose bytes are then read from byte 1 to the count in byte 0
;; (<SetLastByte>, then <Files::NextByte>'s entry that moves the pointer on and takes the byte). Then <Finish>.
;;
;; <SetLastByte>'s bug leaves the channel's status as it was: after a read to the end of the buffer, its first byte
;; comes with EOI.
;; Errors: as <FetchBlock>'s
.proc BlockRead
    jsr FetchBlock
    lda #$00
    jsr Files::SetPointer
    jsr PeekByte
    jsr SetLastByte
    jsr Files::NextByte::NextRandom
    jmp Finish
.endproc

;; Sets the channel's last byte to A, and meant to make it ready to talk and listen. A bug: <CHANNEL_RANDOM> is stored
;; into <ChannelByte> (the byte to send), not <ChannelStatus>, so the status is not changed.
;; In: A = the last byte's place, Y = the channel
;; Keeps: X, Y
.proc SetLastByte
    sta a:ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta ChannelByte,y
    rts
.endproc

;; U1 (the first entry of <UserCommandVectors>), U1:channel drive track sector: the parameters (<User> does not parse
;; them), the block, and all 256 bytes to read, <ChannelLastByte> $FF, the pointer at 0. Then <Finish>.
;;
;; The byte to send is set to the channel's old last byte, then <SetLastByte>'s bug overwrites it with $89
;; (<CHANNEL_RANDOM>): the computer reads $89 first, not byte 0, then bytes 1 to 255, the last with EOI. DOS 2.0's U1
;; sends byte 0 first.
;; Errors: as <FetchBlock>'s, and 30, SYNTAX ERROR, for too many numbers
.proc UserRead
    jsr BlockParameters
    jsr FetchBlock
    ldy Channel
    lda a:ChannelLastByte,y
    sta ChannelByte,y
    lda #$FF
    jsr SetLastByte
    lda #$00
    jsr Files::SetPointer
    jmp Finish
.endproc

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the last byte written, at least 1), the
;; block written, the channel's next byte made ready. Then <Finish>.
;;
;; The byte is made ready with Y as <Jobs::WriteTrackSector> leaves it, the buffer's number times 8 (from
;; <Jobs::SetHeader>), not the channel, so the byte and perhaps a status are stored at another channel's place, or past
;; the tables. DOS 2.0's first revision has the same bug.
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, and the errors of writing the block
.proc BlockWrite
    jsr CheckChannelBlock
    jsr Files::GetPointer
    tay
    dey
    cmp #$02
    bcs SetCount
    ldy #$01

    ; The count into byte 0; X, the buffer's place in BufferPositions, kept on the stack.
    SetCount:
    lda #$00
    jsr Files::SetPointer
    tya
    jsr Files::PutByte
    txa
    pha

    ; The block written; then the byte at the pointer, 1, made ready.
    jsr Jobs::WriteTrackSector
    pla
    tax
    jsr Files::NextByte::RandomAtPointer
    jmp Finish
.endproc

;; U2 (the second entry of <UserCommandVectors>), U2:channel drive track sector: the parameters, then the buffer
;; written as it is. Then <Finish>.
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, 30, SYNTAX ERROR, for too many numbers, and the
;;   errors of writing the block
.proc UserWrite
    jsr BlockParameters
    jsr CheckChannelBlock
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; <Finish>.
;; Errors: as <FetchBlock>'s, and those of the code called
.proc BlockExecute
    jsr FetchBlock
    lda #$00
    sta Temporary
    ldx JobNumber
    lda BufferPages,x
    sta Temporary + 1
    jsr Call
    jmp Finish

    ; JMP (<Temporary>), which the JSR before it makes a call.
    Call:
    jmp (Temporary)
.endproc

;; B-P channel position: sets the channel's buffer pointer to the position and makes the byte there ready to read
;; (<Files::NextByte>'s entry for a direct channel, from the position less one). Then <Finish>.
;;
;; A position one past <ChannelLastByte>, such as 0 after U1 (whose last byte is $FF), gives position 1, as the read
;; wraps round from the last byte.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>
.proc SetBufferPosition
    jsr FindBlockChannel
    lda JobNumber
    asl a
    tax
    ldy FileNameSector + 1
    dey
    sty BufferPositions,x
    jsr Files::NextByte::RandomByte
    jmp Finish
.endproc

;; Takes the next parameter (<NameIndex>, moved on) as a channel's secondary address: 2 to 14 with a read channel open,
;; else 70 NO CHANNEL. Any channel serves, not only a direct one. <SecondaryAddress> and <JobNumber>, its active buffer,
;; are set.
;; Out: SecondaryAddress = the secondary address, Channel = its channel, JobNumber = A = its active buffer
;; Errors: 70 = NO CHANNEL, through <Fail>
.proc FindBlockChannel
    ldx NameIndex
    inc NameIndex
    lda FileNameSector,x
    tay
    dey
    dey
    cpy #COMMAND_SECONDARY - 2
    bcc Valid

    ; 70 NO CHANNEL.
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Fail

    ; SecondaryAddress set and the channel found.
    Valid:
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcs NoChannel
    jsr Files::GetActiveBuffer
    sta JobNumber
    rts
.endproc

;; Reads the block's place from the parameters at <NameIndex>: <DriveNumber> (its bit 0), <Track> and <Sector>; checks
;; that the track is 1 to 35 and the sector below its count, then lights the drive's LED (<Bam::TurnOnActivityLed>).
;; Only the numbers' low bytes count.
;; Entry:
;;   CheckTrack = checks <Track> and <Sector> as they are (<BlockAllocate> comes here for each new track)
;; Out: SectorLimit = the track's count of sectors, carry = clear
;; Errors: 22 = READ ERROR, the track or sector is off the disk, with them, through <Errors::Abort>
;; Keeps: Y
.proc CheckBlock
    ldx NameIndex
    lda FileNameSector,x
    and #$01
    sta DriveNumber
    lda FileNameSector + 2,x
    sta Sector
    lda FileNameSector + 1,x
    sta Track

    ; The track, 1 to 35; the sector, below its count.
    CheckTrack:
    lda Track
    tax
    dex
    cpx #TRACK_LIMIT - 1
    bcs OffDisk
    jsr SectorsOnTrack
    sta SectorLimit
    lda Sector
    cmp SectorLimit
    bcs OffDisk
    jmp Bam::TurnOnActivityLed

    ; 22 READ ERROR.
    OffDisk:
    lda #ERROR_BLOCK_OFF_DISK
    jmp Errors::Abort
.endproc

;; Finds the block command's channel (<FindBlockChannel>), then checks its block (<CheckBlock>).
;; Out: Channel = the channel, JobNumber = its active buffer, SectorLimit = the track's count of sectors
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>; as <CheckBlock>'s
.proc CheckChannelBlock
    jsr FindBlockChannel
    jmp CheckBlock
.endproc

.endscope

;; The U commands' table, which <Commands::UserVectorsPointer> points to: U1 to U9, then U: and U;, each the word at
;; the byte offset twice the digit less one (<Commands::UserJump>). U1 and U2 read and write a block, U3 to U5 jump into
;; buffer 2, U6 to U8 into the expansion ROM, and the last three words are the 6502's NMI, reset and IRQ vectors.
UserCommandVectors:
    .word Commands::UserRead
    .word Commands::UserWrite

    ; U3 to U5: three bytes apart in buffer 2, room for a JMP each.
    .word Buffers + $200
    .word Buffers + $200 + 3
    .word Buffers + $200 + 6

    ; U6 to U8: the expansion ROM's entries.
    .word ExpansionRomUser6
    .word ExpansionRomUser6 + 3
    .word ExpansionRomUser6 + 6

    ; The 6502's vectors: NMI, RESET and IRQ, which ATN's interrupt is.
    .assert * = $FFFA, "The processor's vectors end the user commands' table."
    .word ExpansionRomNmi
    .word Startup::Reset
    .word Ieee::AtnInterrupt