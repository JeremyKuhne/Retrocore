; retrocore: style=strict
; COMMODORE 4040 DOS: CHANNELS, BUFFERS, THE JOB QUEUE AND OPEN AND CLOSE ($EAB3-$FAB8; $EAAE-$FABB IN REVISION 2)
;
; How a relative file's record is found, the channels and their buffers, the bytes a channel takes and gives, the job
; queue the DOS shares with the controller, a new directory entry, OPEN and CLOSE, the channels' flags, the
; track and sector utilities, the side sectors' utilities and tests, and the channel's active buffer.

; The relative files' arithmetic: where a record lies in its file, by multiplying and dividing.
.scope Relative continued

;; The data bytes in a block: its 256 less the two of the link to the next block.
BLOCK_DATA_SIZE = 254

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry that
;; list that block.
;;
;; The record's byte offset in the file's data (<FindOffset>) is divided by <BLOCK_DATA_SIZE>: the remainder, plus 2 for
;; the block's link, is the place in the block (<BlockOffset>). The quotient, the block's number in the file, is divided
;; by <POINTERS_PER_SIDE_SECTOR>, the blocks a side sector lists: the quotient is the side sector
;; (<SideSectorNumber>), and the remainder, doubled and added to <SIDE_SECTOR_POINTERS>, the place in it of the block's
;; track and sector (<SideSectorIndex>).
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: BlockOffset, SideSectorNumber, SideSectorIndex
;; Uses: A, X, Product, Accumulator, Temporary
;; Also: FNDREL (D4040)
.proc FindRecord
    jsr FindOffset
    jsr DivideBy254
    lda Accumulator + 1
    sta BlockOffset
    jsr DivideBy120
    inc BlockOffset
    inc BlockOffset
    lda Product
    sta SideSectorNumber
    lda Accumulator + 1
    asl a
    clc
    adc #SIDE_SECTOR_POINTERS
    sta SideSectorIndex
    rts
.endproc

;; Multiplies out where the current channel's record starts: (record - 1) x record size + <RecordOffset>, the byte's
;; offset in the file's data. Records 0 and 1 are both the first, offset 0.
;;
;; It is a shift-and-add multiplication: each bit of the record size, low first, adds the record number, doubled once
;; for each bit passed, to the product.
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: Product = the offset, three bytes
;; Uses: A, X, Accumulator, Temporary
;; Also: MULPLY (D4040)
.proc FindOffset
    jsr ClearProduct
    sta Accumulator + 3
    ldx Channel
    lda ChannelRecord,x
    sta Accumulator + 1
    lda ChannelRecordHigh,x
    sta Accumulator + 2
    bne CountFromZero
    lda Accumulator + 1
    beq Multiply

    ;; Takes 1 from the record number, as the records count from 1.
    ;; Also: MUL25 (D4040)
    CountFromZero:
    lda Accumulator + 1
    sec
    sbc #1
    sta Accumulator + 1
    bcs Multiply
    dec Accumulator + 2

    ;; The record size into <Temporary>, the multiplier.
    ;; Also: MUL50 (D4040)
    Multiply:
    lda ChannelRecordSize,x
    sta Temporary

    ;; Each bit of the size, low first: a 1 adds the shifted record number to <Product>.
    ;; Also: MUL100 (D4040)
    NextBit:
    lsr Temporary
    bcc Double
    jsr AddToProduct

    ;; Doubles the record number for the next bit, until no bit of the size is left; then adds the byte in the record.
    ;; Also: MUL200 (D4040)
    Double:
    jsr Relative::Double
    lda Temporary
    bne NextBit
    lda RecordOffset
    clc
    adc Product
    sta Product
    bcc Done
    inc Product + 1
    bne Done
    inc Product + 2

    ;; Returns.
    ;; Also: MUL400 (D4040)
    Done:
    rts
.endproc

;; Divides <Product> by <BLOCK_DATA_SIZE>, the data bytes in a block: the quotient goes into <Product>, the remainder
;; into <Accumulator>+1.
;;
;; It loads the divisor and skips <DivideBy120>'s own load of 120 with a BIT, which is why <DivideBy120> must follow.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV254 (D4040)
.proc DivideBy254
    lda #BLOCK_DATA_SIZE
    .byte OPCODE_BIT                ; BIT absolute: skips DivideBy120's LDA #120, so the divisor stays 254
    .assert * = DivideBy120, "DivideBy254's BIT must take DivideBy120's first instruction as its operand."
.endproc

;; Divides <Product> by <POINTERS_PER_SIDE_SECTOR>, the blocks a side sector lists, or by the 254 that <DivideBy254>
;; has already loaded: the quotient goes into <Product>, the remainder into <Accumulator>+1.
;;
;; Each pass moves the dividend's whole 256s (or, for 120, its 128s) into the quotient and adds back what they were
;; short of the divisor, 2 each (or 8), until under 256 is left; the divisor is then taken off once more if it fits.
;; The divisor's top bit tells the two apart: 254 has it, 120 does not.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV120 (D4040)
.proc DivideBy120
    lda #POINTERS_PER_SIDE_SECTOR
    sta Temporary
    ldx #3

    ;; Swaps <Product> with <Accumulator>+1 to +3: the dividend into the accumulator.
    ;; Also: DIV100 (D4040)
    Swap:
    lda Accumulator,x
    pha
    lda Product - 1,x
    sta Accumulator,x
    pla
    sta Product - 1,x
    dex
    bne Swap
    jsr ClearProduct

    ;; Each step: the accumulator divided by 256...
    ;; Also: DIV150 (D4040)
    NextStep:
    ldx #0

    ;; ...a byte at a time, leaving the low byte in <Accumulator>; for 120, by 128, a bit more of it moved back.
    ;; Also: DIV200 (D4040)
    ShiftDown:
    lda Accumulator + 1,x
    sta Accumulator,x
    inx
    cpx #4
    bcc ShiftDown
    lda #0
    sta Accumulator + 3
    bit Temporary
    bmi AddQuotient
    asl Accumulator
    php
    lsr Accumulator
    plp
    jsr RotateLeft

    ;; Adds the step's quotient to <Product>, and makes it the leftover: times 2 for 254, times 8 for 120.
    ;; Also: DIV300 (D4040)
    AddQuotient:
    jsr AddToProduct
    jsr Double
    bit Temporary
    bmi AddRemainder
    jsr Quadruple

    ;; Adds the low byte back in.
    ;; Also: DIV400 (D4040)
    AddRemainder:
    lda Accumulator
    clc
    adc Accumulator + 1
    sta Accumulator + 1
    bcc TestSize
    inc Accumulator + 2
    bne TestSize
    inc Accumulator + 3

    ;; Another step while what is left is 256 or more.
    ;; Also: DIV500 (D4040)
    TestSize:
    lda Accumulator + 3
    ora Accumulator + 2
    bne NextStep
    lda Accumulator + 1
    sec
    sbc Temporary
    bcc Done
    inc Product
    bne SetRemainder
    inc Product + 1
    bne SetRemainder
    inc Product + 2

    ;; Under 256 but not under the divisor: one more in <Product>, the divisor off the remainder.
    ;; Also: DIV600 (D4040)
    SetRemainder:
    sta Accumulator + 1

    ;; Returns.
    ;; Also: DIV700 (D4040)
    Done:
    rts
.endproc

;; Clears <Product>'s three bytes.
;; Out: A = 0, Product = 0
;; Keeps: X, Y
;; Also: ZERRES (D4040)
.proc ClearProduct
    lda #0
    sta Product
    sta Product + 1
    sta Product + 2
    rts
.endproc

;; Multiplies <Accumulator>+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX4 (D4040)
.proc Quadruple
    jsr Double
    ; Falls into Double.
.endproc

;; Multiplies <Accumulator>+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX2 (D4040)
.proc Double
    clc
    ; Falls into RotateLeft.
.endproc

;; Rotates <Accumulator>+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACC200 (D4040)
.proc RotateLeft
    rol Accumulator + 1
    rol Accumulator + 2
    rol Accumulator + 3
    rts
.endproc

;; Adds <Accumulator>+1 to +3 to <Product>, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
;; Keeps: Y
;; Also: ADDRES (D4040)
.proc AddToProduct
    clc
    ldx #$FD

    ;; Each byte, low first, X counting up from $FD to 0.
    ;; Also: ADD100 (D4040)
    NextByte:
    lda Product + 3,x
    adc Accumulator + 4,x
    sta Product + 3,x
    inx
    bne NextByte
    rts
.endproc

.endscope

; Marking a block used in the BAM, and finding a block's bit.
.scope Bam continued

;; Marks a block used in the BAM: its bit is cleared and its track's count of free blocks goes down by one. A block that
;; is used already is left alone.
;;
;; The count goes down by a subtract of 0 with carry clear: <FindBit>'s addition, which never passes 255, leaves carry
;; clear, and the BAM's bytes are stored without touching it. Unlike the 1541's, it keeps no count of the whole disk's
;; free blocks and reports no DISK FULL: <AllocateNext> does that when it finds no free block.
;; In: BamPointer = the drive's BAM, Track = the block's track, Sector = its sector
;; Out: zero = set when the block was used already and nothing was done, or when the track's count drops to 0;
;;   Temporary = the offset of the track's count,
;;   X = the sector's bit
;; Uses: A, Y
;; Also: USEDTS (D4040)
.proc MarkUsed
    jsr FindBit
    beq Done
    lda (BamPointer),y
    eor BitMasks,x
    sta (BamPointer),y
    ldy Temporary
    lda (BamPointer),y
    sbc #0
    sta (BamPointer),y

    ;; Returns.
    ;; Also: USERTS (D4040)
    Done:
    rts
.endproc

;; Finds where a sector's bit is in the BAM, and whether the sector is free.
;;
;; The BAM in RAM (<Drive0Bam> or <Drive1Bam>, the block at track 18, sector 0) gives each track four bytes, from
;; the track times 4: the track's count of free sectors, then three bytes of bits, one a sector, set when the sector is
;; free. So the sector's byte is the track times 4, plus its sector divided by 8, plus 1.
;; In: BamPointer = the drive's BAM, Track = the track, Sector = the sector
;; Out: Y = the offset in the BAM of the byte with the sector's bit, X = the bit's number, Temporary = the offset of the
;;   track's count, A = the byte's value at that bit: zero = set when the sector is used, carry = clear
;; Also: FREUSE (D4040)
.proc FindBit
    lda Track
    asl a
    asl a
    sta Temporary
    lda Sector
    lsr a
    lsr a
    lsr a
    sec
    adc Temporary
    tay
    lda Sector
    and #7
    tax
    lda (BamPointer),y
    and BitMasks,x
    rts
.endproc

.endscope

;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with them,
;; so do the commands that mark blocks, and so the table is not in one family.
;; Also: BMASK (D4040)
BitMasks:
    .byte 1, 2, 4, 8, 16, 32, 64, 128

; Double buffering, and the bytes a channel receives.
.scope Files continued

;; Makes the current channel's other buffer the active one, and waits for that buffer's job.
;;
;; A channel's two buffers (<ChannelBuffer> and <ChannelSecondBuffer>) have bit 7 set on the one that is not active, so
;; flipping bit 7 of both swaps them. A file read or written block by block reads the next block, or writes the last, in
;; one buffer while the other is used. Unlike the 1541's, it never gets a second buffer or starts a read: the channel
;; must have two buffers already, and the caller starts the jobs.
;; In: Channel = the channel
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the buffer
;; Errors: the job's error, through <Jobs::Wait>
;; Also: DBLBUF (D4040)
.proc SwapBuffers
    ldx Channel
    lda ChannelBuffer,x
    eor #$80
    sta ChannelBuffer,x

    ;; The second buffer's bit flipped too.
    ;; Also: DBL1 (D4040)
    FlipSecond:
    lda ChannelSecondBuffer,x
    eor #$80
    sta ChannelSecondBuffer,x

    ;; Waits for the buffer that is now active.
    ;; Also: DBL2 (D4040)
    WaitForActive:
    jsr GetActiveBuffer
    tax
    jmp Jobs::Wait
.endproc

;; Takes a byte for the internal write channel, secondary address 18, which the copy command writes its new file
;; through, and turns the current drive's LED on.
;; In: DataByte = the byte, DriveNumber = the drive
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Entry:
;;   ToChannel = takes the byte for <SecondaryAddress> as it is
;; Also: PIBYTE (D4040)
.proc AcceptInternalByte
    ldx #INTERNAL_WRITE_SECONDARY
    stx SecondaryAddress

    ;; On to <AcceptByte>'s command or file path, by secondary address.
    ;; Also: PBYTE (D4040)
    ToChannel:
    jsr FindWriteChannel
    jsr TurnOnActivityLed
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    beq AcceptByte::ToCommand
    bne AcceptByte::ToFile
.endproc

;; Takes the byte the bus has received for the current secondary address.
;;
;; The bytes of secondary address 15, the command channel, and those that follow an OPEN (whose secondary command,
;; $Fn, has bit 7 set), go into the command buffer: an OPEN's bytes are the file's name. The last of them (<MoreBytes>
;; 0, the byte sent with EOI) tells the main loop a command is waiting. Other bytes go into the file: a sequential
;; file's, a relative file's record or a direct channel's buffer.
;;
;; The command buffer takes bytes until its pointer reaches the limit, and drops the rest. In revision 1 the limit is
;; 41 bytes, so a longer command is cut short. Revision 2 takes <COMMAND_LENGTH_MAX> + 1 bytes, one more than the
;; parser accepts, so that the parser sees a command too long and reports error 32, LINE TOO LONG.
;; In: DataByte = the byte, SecondaryCommand = the secondary command as the bus received it, MoreBytes = 0 for the last
;;   byte
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte> when the channel has no buffer; the writers' errors
;; Uses: A, X, Y, Channel
;; Entry:
;;   ToFile = a file's byte, by type (<AcceptInternalByte> enters here)
;;   ToCommand = into the command buffer, unless it is full (<AcceptInternalByte> enters here)
;; Also: PUT (D4040)
.proc AcceptByte
    lda SecondaryCommand
    and #$8F
    cmp #COMMAND_SECONDARY
    bcs ToCommand

    ;; A file's byte, by type: sequential, program and user files through <WriteByte>.
    ;; Also: L40 (D4040)
    ToFile:
    jsr ChannelType
    bcs NotSequential
    lda DataByte
    jmp WriteByte

    ;; Relative: <Relative::WriteByte>.
    ;; Also: L41 (D4040)
    NotSequential:
    bne Direct
    jmp Relative::WriteByte

    ;; Direct: stored, and the next byte made ready (<NextByte::RandomAtPointer>).
    ;; Also: L46 (D4040)
    Direct:
    lda DataByte
    jsr PutByte
    ldy Channel
    jmp NextByte::RandomAtPointer

    ;; Into the command buffer, unless it is full.
    ;; Also: L42 (D4040)
    ToCommand:
    lda #COMMAND_CHANNEL
    sta Channel
    jsr GetPointer
    .if REVISION = 1
    cmp #41
    .else
    cmp #COMMAND_LENGTH_MAX + 1
    .endif
    beq CheckEnd
    lda DataByte
    jsr PutByte

    ;; <MoreBytes> is not yet 0: more bytes are to come.
    ;; Also: L50 (D4040)
    CheckEnd:
    lda MoreBytes
    beq CommandReady
    rts

    ;; The last byte: <CommandWaiting> up, a command to run.
    ;; Also: L45 (D4040)
    CommandReady:
    inc CommandWaiting
    rts
.endproc

.endscope

; Waiting for a job, and its header.
.scope Jobs continued

;; The bits of a job's byte, in <JobQueue> or <LastJobs>, that hold its code (<JOB_READ> and the rest); bit 0 is the
;; drive.
JOB_CODE_BITS = $F0

;; Tests job X once, retrying it or recovering from its error if it has one.
;;
;; A job's byte in <JobQueue> has bit 7 set while the controller works on it, and then holds its result: 1 for success,
;; 2 and up for an error (2 for error 20, READ ERROR, 3 for 21, and so on). A failed job is first queued again, as its
;; last job (<LastJobs>), until its count of tries (<ErrorCounts>) runs out. Then, unless <JobErrorReturn> asks for the
;; error back or <Retries> bit 7 forbids it, the drive's head is bumped to track 1 (<JOB_BUMP>) and the job tried again
;; up to <Retries> bits 0 to 5 times before the error is reported.
;; In: X = the job
;; Out: carry = set while the job is still running, or queued again; clear when it is done, A = the job's result code,
;;   except after a recovery that worked, when A is the caller's Y
;; Errors: the job's error, reported through <Errors::JobError>, which does not return; <JobErrorReturn> bit 7 set
;;   returns it in A instead, once the tries have run out
;; Keeps: X, Y
;; Also: TSTJOB (D4040)
.proc Poll
    lda JobQueue,x
    bmi Busy
    cmp #2
    bcc Finished
    dec ErrorCounts,x
    bpl Again
    bit JobErrorReturn
    bmi Finished

    ;; The tries have run out: unless <Retries> bit 7 says not to, bumps the head of the job's drive to track 1.
    ;; Also: RECOV (D4040)
    Recover:
    bit Retries
    bmi GiveUp
    tya
    pha
    lda LastJobs,x
    and #1
    ora #JOB_BUMP
    sta JobQueue,x

    ;; Waits for the bump, then takes the count of tries again from <Retries>.
    ;; Also: REC1 (D4040)
    WaitForBump:
    lda JobQueue,x
    bmi WaitForBump
    lda Retries
    and #$3F
    tay

    ;; Runs the job again...
    ;; Also: REC2 (D4040)
    Retry:
    lda LastJobs,x
    sta JobQueue,x

    ;; ...and waits for it: success ends the recovery, an error tries again until the count runs out.
    ;; Also: REC3 (D4040)
    WaitForRetry:
    lda JobQueue,x
    bmi WaitForRetry
    cmp #2
    bcc Recovered
    dey
    bne Retry

    ;; Reports the job's error.
    ;; Also: REC4 (D4040)
    GiveUp:
    jmp Errors::JobError

    ;; The job worked: Y back.
    ;; Also: REC5 (D4040)
    Recovered:
    pla
    tay

    ;; Carry clear: done.
    ;; Also: OK (D4040)
    Finished:
    clc
    rts

    ;; Queues the job again, as it was.
    ;; Also: AGAIN (D4040)
    Again:
    lda LastJobs,x
    sta JobQueue,x

    ;; Carry set: still running.
    ;; Also: NOTYET (D4040)
    Busy:
    sec
    rts
.endproc

;; Waits for job X to finish, recovering from its errors, and then clears <JobErrorReturn>.
;; In: X = the job
;; Out: A = the job's result code, except after a recovery that worked, when A is the caller's Y
;; Errors: as <Poll>'s: the job's error, reported through <Errors::JobError>, or returned in A when <JobErrorReturn>
;;   bit 7 asks
;; Keeps: X, Y
;; Also: WATJOB (D4040)
.proc Wait
    jsr Poll
    bcs Wait
    pha
    lda #0
    sta JobErrorReturn
    pla
    rts
.endproc

;; Sets the active buffer's job header: the track and sector, and the disk ID the current drive's disk was read with.
;;
;; Each job has eight bytes in <JobHeaders>: the two ID bytes, the track and the sector, the checksum the controller
;; sets, and three unused. The controller checks the ID against the sector headers it reads, so a disk changed since it
;; was initialized is noticed.
;; In: Channel = the channel, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: X = twice the drive, Y = the job's offset in <JobHeaders>
;; Uses: A
;; Entry:
;;   ForBuffer = the same for the job of buffer A
;; Also: SETHDR (D4040)
.proc SetHeader
    jsr Files::GetActiveBuffer

    ;; The header of buffer A's job, eight bytes from <JobHeaders>.
    ;; Also: SETH (D4040)
    ForBuffer:
    asl a
    asl a
    asl a
    tay
    lda Track
    sta JobHeaders + 2,y
    lda Sector
    sta JobHeaders + 3,y
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta JobHeaders,y
    lda DiskId + 1,x
    sta JobHeaders + 1,y
    rts
.endproc

.endscope

.scope Files continued

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, when the channel has no active buffer
;; Keeps: Y
;; Entry:
;;   IntoBuffer = stores the byte on the stack into buffer A (<Relative::PutSideSectorByte> enters here)
;; Also: PUTBYT (D4040)
.proc PutByte
    pha
    jsr GetActiveBuffer
    bpl IntoBuffer
    pla
    lda #ERROR_FILE_NOT_OPEN
    jmp Commands::Fail

    ;; Stores the byte on the stack into buffer A, through its pointer in <BufferPositions>.
    ;; Also: PUTB1 (D4040)
    IntoBuffer:
    asl a
    tax
    pla
    sta (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

.endscope

; The initialize command.
.scope Commands continued

;; The I command: parses the drive number and initializes that drive, or, with none given, the last drive used and then
;; the other. It ends the command.
;; Errors: any a job's error gives
;; Also: INTDRV (D4040)
.proc Initialize
    jsr ParseDriveOnly
    jsr Bam::InitializeDrive
    lda Structure
    bpl Done
    jsr Directory::ToggleDrive
    jsr TurnOnActivityLed
    jsr Bam::InitializeDrive
    jsr Directory::ToggleDrive

    ;; Ends the command.
    ;; Also: ID20 (D4040)
    Done:
    jmp Finish
.endproc

.endscope

; Reading a drive's disk ID and BAM.
.scope Bam continued

;; Seeks the current drive's directory track, track 18, with the drive's BAM buffer, which reads the disk's ID into the
;; job's header.
;;
;; The BAM buffers are buffers 12 and 13 (<BAM_BUFFER> plus the drive), at <Drive0Bam> and <Drive1Bam>. A seek job
;; finds a sector header on its track and leaves that header's disk ID in the job's header.
;; In: DriveNumber = the drive
;; Out: JobNumber = the drive's BAM buffer, X = the same, Y = its job's offset in <JobHeaders>, Track = 18, Sector = 0
;; Errors: any a job's error gives
;; Also: INITSU (D4040)
.proc ReadDiskId
    lda DriveNumber
    clc
    adc #BAM_BUFFER
    sta JobNumber
    ldx #18
    stx Track
    ldx #0
    stx Sector
    jsr Jobs::SetHeader::ForBuffer
    ldx JobNumber
    lda DriveNumber
    ora #JOB_SEEK
    jmp Jobs::Queue::WithDrive
.endproc

;; Initializes the current drive: closes its channels, reads its disk's ID (<ReadDiskId>), reads the BAM, track 18,
;; sector 0, into the drive's BAM buffer, and keeps the ID in <DiskId>, so that later jobs' headers carry it.
;; In: DriveNumber = the drive
;; Errors: any a job's error gives
;; Also: INITDR (D4040)
.proc InitializeDrive
    jsr Files::FreeDriveChannels
    jsr ReadDiskId

    ; The header's sector set to 0 again, and the BAM read.
    lda #0
    sta JobHeaders + 3,y
    lda DriveNumber
    ora #JOB_READ
    jsr Jobs::Queue::WithDrive

    ; The ID the seek found, kept for the drive.
    lda DriveNumber
    asl a
    tax
    lda JobHeaders,y
    sta DiskId,x
    lda JobHeaders + 1,y
    sta DiskId + 1,x
    rts
.endproc

.endscope

; Reading and writing a file's blocks, and the channels a secondary address reads and writes.
.scope Files continued

;; Reads a file's block into the active buffer and, when the file goes on, starts the read of its next block into the
;; channel's other buffer, which <SwapBuffers> later makes active. Relative files use it.
;; In: Channel = the channel, with two buffers, Track = the block's track, Sector = its sector
;; Out: Track = the link's track, Sector = its sector, the active buffer's pointer = 2, past the link
;; Errors: any a job's error gives
;; Also: STRDBL (D4040)
.proc StartDoubleRead
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr Jobs::Wait
    jsr GetByte
    sta Track
    jsr GetByte
    sta Sector
    lda Track
    bne ReadNext
    rts

    ;; The other buffer: its header set to the link, and its read started; the first buffer active again.
    ;; Also: STR1 (D4040)
    ReadNext:
    jsr SwapBuffers
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jmp SwapBuffers
.endproc

;; Starts a read job on the active buffer, without waiting for it. Its header, the track and sector, is the caller's to
;; set already. The buffer's pointer is zeroed, and for a channel of a type below relative its block count goes up.
;; In: Channel = the channel
;; Out: X = the buffer
;; Errors: <Jobs::Start>'s error 66
;; Also: RDBUF (D4040)
.proc ReadFileBlock
    lda #JOB_READ
    bne WriteFileBlock::Start
.endproc

;; Starts a write job on the active buffer, without waiting for it. Its header is the caller's to set already. The
;; buffer's pointer is zeroed and, for a channel of a type below relative, the channel's block count goes up: it becomes
;; the file's size in its directory entry.
;;
;; The job goes to the drive of the buffer's last job, which <GetBuffer> set to the drive the buffer was taken for.
;; In: Channel = the channel
;; Out: X = the buffer
;; Errors: <Jobs::Start>'s errors 66, and 73 for a write
;; Entry:
;;   Start = starts the job in A on the active buffer, with the same effects (<ReadFileBlock> enters here)
;; Also: WRTBUF (D4040)
.proc WriteFileBlock
    lda #JOB_WRITE

    ;; Starts job A on the active buffer, and zeroes its pointer.
    ;; Also: STRTIT (D4040)
    Start:
    sta JobCommand
    jsr GetActiveBuffer
    tax
    jsr Jobs::StartOnLastDrive
    txa
    pha
    asl a
    tax
    lda #0
    sta BufferPositions,x

    ; Types below relative count the block in <ChannelBlocks>.
    jsr ChannelType
    cmp #TYPE_RELATIVE
    bcs Done
    inc ChannelBlocks,x
    bne Done
    inc ChannelBlocksHigh,x

    ;; X = the buffer.
    ;; Also: WRTC1 (D4040)
    Done:
    pla
    tax
    rts
.endproc

;; Finds the channel a secondary address reads: its number goes into <Channel>. Secondary address 15 reads the error
;; channel (16); addresses above 18 are taken modulo 16.
;;
;; Each secondary address's entry in <SecondaryChannels> holds its channel in bits 0 to 3, with bit 7 set for a write
;; channel and bit 6 for a relative file's channel, which is read and written; $FF is no channel.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the address
;;   has no read channel; clear, with <Channel> = the channel, when it has
;; Uses: A
;; Keeps: Y
;; Also: FNDRCH (D4040)
.proc FindReadChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc InRange
    and #$F

    ;; Secondary address 15 reads the error channel.
    ;; Also: FNDC20 (D4040)
    InRange:
    cmp #COMMAND_SECONDARY
    bne Lookup
    lda #MESSAGE_SECONDARY

    ;; The secondary address's entry in <SecondaryChannels>: bit 7 is clear for a read channel.
    ;; Also: FNDC25 (D4040)
    Lookup:
    tax
    sec
    lda SecondaryChannels,x
    bmi Done
    and #$F
    sta Channel
    tax
    clc

    ;; Returns.
    ;; Also: FNDC30 (D4040)
    Done:
    rts
.endproc

;; Finds the channel a secondary address writes: bit 7 of its entry in <SecondaryChannels> marks a write channel, and
;; bit 6 a relative file's, which is written too; both bits set is no channel. Addresses above 18 are taken modulo 16.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the address
;;   has no write channel; clear, with <Channel> = the channel, when it has
;; Uses: A, Y
;; Also: FNDWCH (D4040)
.proc FindWriteChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc Lookup
    and #$F

    ;; The secondary address's entry in <SecondaryChannels>, by its two top bits.
    ;; Also: FNDW13 (D4040)
    Lookup:
    tax
    lda SecondaryChannels,x
    tay
    asl a
    bcc ReadOnly
    bmi None

    ;; The channel is found: <Channel> = it, and carry is clear.
    ;; Also: FNDW10 (D4040)
    Found:
    tya
    and #$0F
    sta Channel
    tax
    clc
    rts

    ;; Bit 7 clear: a write channel only if bit 6 is set.
    ;; Also: FNDW15 (D4040)
    ReadOnly:
    bmi Found

    ;; Carry set: none.
    ;; Also: FNDW20 (D4040)
    None:
    sec
    rts
.endproc

;; Gets the current channel's file type, and compares it with the relative type. <ChannelFileType> holds the type in
;; bits 1 to 3.
;; In: Channel = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
;; Keeps: Y
;; Also: TYPFIL (D4040)
.proc ChannelType
    ldx Channel
    lda ChannelFileType,x
    lsr a
    and #7
    cmp #TYPE_RELATIVE
    rts
.endproc

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The relative
;; files' routines use it too.
;; In: Channel = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
;; Also: GETPRE (D4040)
.proc BufferIndexes
    jsr GetActiveBuffer
    asl a
    tax
    ldy Channel
    rts
.endproc

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (<ChannelLastByte> not 0), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's
;; end does.
;; In: Channel = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;;   buffer's number, Y = the channel
;; Also: GETBYT (D4040)
.proc GetByte
    jsr BufferIndexes
    lda ChannelLastByte,y
    beq NotLastBlock
    lda (BufferPositions,x)
    pha
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne Next
    lda #$FF
    sta BufferPositions,x

    ;; Pointer on.
    ;; Also: GETB2 (D4040)
    Next:
    pla
    inc BufferPositions,x
    rts

    ;; Not the last block: zero is set when the pointer wraps.
    ;; Also: GETB1 (D4040)
    NotLastBlock:
    lda (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

;; Reads a sequential file's next byte.
;;
;; At a buffer's end, the other buffer, which holds the next block, becomes the active one, and the read of the block
;; after it is started in the buffer just emptied. With the file's last byte, the channel is marked to send it with EOI
;; (<CHANNEL_TALK_LAST>).
;; In: Channel = the channel, with two buffers
;; Out: A = the byte
;; Errors: any a read job's error gives
;; Also: RDBYT (D4040)
.proc ReadByte
    jsr GetByte
    bne Done
    sta DataByte

    ;; The buffer's end: in the last block, it is the file's.
    ;; Also: RD0 (D4040)
    CheckLast:
    lda ChannelLastByte,y
    beq NextBlock
    lda #CHANNEL_TALK_LAST

    ;; The channel's status, and the byte back.
    ;; Also: RD01 (D4040)
    SetStatus:
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; The other buffer: its link, and a read of the block after into this one.
    ;; Also: RD1 (D4040)
    NextBlock:
    jsr SwapBuffers
    lda #0
    jsr SetPointer
    jsr GetByte
    cmp #0
    beq LastBlock
    sta Track
    jsr GetByte
    sta Sector
    jsr SwapBuffers
    jsr SetDriveFromBuffer
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr SwapBuffers
    lda DataByte

    ;; Returns.
    ;; Also: RD3 (D4040)
    Done:
    rts

    ;; A link track of 0: the link's sector is the last byte's place, <ChannelLastByte>.
    ;; Also: RD4 (D4040)
    LastBlock:
    jsr GetByte
    ldy Channel
    sta ChannelLastByte,y
    lda DataByte
    rts
.endproc

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started writing,
;; and the channel goes on in its other buffer.
;; In: A = the byte, Channel = the channel, with two buffers
;; Errors: error 72, <ERROR_DISK_FULL>, when no block is free; any a job's error gives
;; Entry:
;;   NextBlock = allocates the next block, links the full buffer to it, starts its write and swaps to the other buffer,
;;     its header the new block and its pointer 2 (<Append> enters here)
;; Also: WRTBYT (D4040)
.proc WriteByte
    jsr PutByte
    beq NextBlock
    rts

    ;; Allocates the next block after the active buffer's, links the full buffer to it and starts its write, and swaps
    ;; to the other buffer, its pointer 2 (<Append> enters here).
    ;; Also: WRT0 (D4040)
    NextBlock:
    jsr SetDriveFromBuffer
    jsr Bam::AllocateNext
    lda #0
    jsr SetPointer
    lda Track
    jsr PutByte
    lda Sector
    jsr PutByte
    jsr WriteFileBlock
    jsr SwapBuffers
    jsr Jobs::SetHeader
    lda #2
    jmp SetPointer
.endproc

;; Moves the active buffer's pointer on, and <BufferPointer> with it.
;; In: A = the amount, Channel = the channel
;; Out: A = the new pointer, X = twice the buffer's number, BufferPointer = the new place
;; Uses: Temporary
;; Keeps: Y
;; Also: INCPTR (D4040)
;; Also: INCPNT (D4040)
.proc AdvancePointer
    sta Temporary
    jsr GetPointer
    clc
    adc Temporary
    sta BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; Sets the current drive to the one the active buffer's last job was for: bit 0 of its <LastJobs> byte, as of every
;; job code.
;; In: Channel = the channel
;; Out: DriveNumber = the drive, A = the same, X = the buffer
;; Keeps: Y
;; Also: SETDRN (D4040)
.proc SetDriveFromBuffer
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    sta DriveNumber
    rts
.endproc

;; Allocates a write channel: <GetReadChannel> with carry set.
;; In: A = the number of buffers wanted, 0 to 2, SecondaryAddress = the secondary address
;; Out: Channel = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>
;; Also: GETWCH (D4040)
.proc GetWriteChannel
    sec
    bcs GetReadChannel::Allocate
.endproc

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. <SecondaryChannels>
;; records it, with bit 7 set for a write channel, and the channel's buffers are taken, the rest of its two slots
;; emptied ($FF).
;; In: A = the number of buffers wanted, 0 to 2, SecondaryAddress = the secondary address, carry = set for a write
;;   channel, DriveNumber = the drive the buffers are for
;; Out: Channel = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; the buffers taken are released
;; Entry:
;;   Allocate = carry set for a write channel (<GetWriteChannel> enters here)
;;   NoBuffer = releases the current channel's buffers and reports error 70 (<OpenReadChannel> and <OpenWriteChannel>
;;     come here when they have no buffer for the side sector)
;; Also: GETRCH (D4040)
.proc GetReadChannel
    clc

    ;; Carry set for a write channel (<GetWriteChannel> enters here).
    ;; Also: GETR2 (D4040)
    Allocate:
    php
    sta Temporary
    jsr FreeChannel
    jsr AllocateChannel
    sta Channel
    ldx SecondaryAddress
    plp
    bcc SetEntry

    ;; A write channel: bit 7 set.
    ;; Also: GETR52 (D4040)
    Write:
    ora #$80

    ;; The secondary address's entry in <SecondaryChannels> = the channel.
    ;; Also: GETR55 (D4040)
    SetEntry:
    sta SecondaryChannels,x

    ;; Both buffer slots emptied.
    ;; Also: GETBF (D4040)
    EmptySlots:
    and #$3F
    tay
    lda #$FF
    sta ChannelBuffer,y
    sta ChannelSecondBuffer,y

    ;; The first buffer, if wanted.
    ;; Also: GETR3 (D4040)
    First:
    dec Temporary
    bmi Done
    jsr GetBuffer
    bpl Second

    ;; Releases the buffers and gives error 70, NO CHANNEL (<OpenReadChannel> and <OpenWriteChannel> come here without a
    ;; side-sector buffer).
    ;; Also: GBERR (D4040)
    NoBuffer:
    jsr ReleaseBuffers
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; The first buffer is the channel's <ChannelBuffer>; the second, if wanted, <ChannelSecondBuffer>.
    ;; Also: GETR5 (D4040)
    Second:
    sta ChannelBuffer,y
    dec Temporary
    bmi Done
    jsr GetBuffer
    bmi NoBuffer
    sta ChannelSecondBuffer,y

    ;; Returns.
    ;; Also: GETR4 (D4040)
    Done:
    rts
.endproc

;; Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its buffers
;; released and its bit set in <FreeChannels>.
;; In: SecondaryAddress = the secondary address
;; Uses: A, X, Y, Channel
;; Also: FRECHN (D4040)
.proc FreeChannel
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    bne Free
    rts

    ;; Releases the channel, whether it was a read or a write channel.
    ;; Also: FRECO (D4040)
    ;; Also: FRERD (D4040)
    ;; Also: FREWRT (D4040)
    Free:
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    beq Done
    and #$3F
    sta Channel
    lda #$FF
    sta SecondaryChannels,x
    jsr ReleaseBuffers

    ;; The channel's bit in <FreeChannels>: 1 shifted left by the channel.
    ;; Also: RELINX (D4040)
    SetBit:
    ldx Channel
    lda #1

    ;; Each place.
    ;; Also: REL15 (D4040)
    Shift:
    dex
    bmi SetFree
    asl a
    bne Shift

    ;; Set: free.
    ;; Also: REL10 (D4040)
    SetFree:
    ora FreeChannels
    sta FreeChannels

    ;; Returns.
    ;; Also: FRE25 (D4040)
    Done:
    rts
.endproc

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots ($FF).
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: RELBUF (D4040)
.proc ReleaseBuffers
    ldx Channel
    lda ChannelBuffer,x
    cmp #$FF
    beq Second
    pha
    lda #$FF
    sta ChannelBuffer,x
    pla
    jsr FreeBuffer

    ;; The second buffer.
    ;; Also: REL1 (D4040)
    Second:
    ldx Channel
    lda ChannelSecondBuffer,x
    cmp #$FF
    beq SideSector
    pha
    lda #$FF
    sta ChannelSecondBuffer,x
    pla
    jsr FreeBuffer

    ;; The side sector's buffer, which only a relative file's channel has.
    ;; Also: REL2 (D4040)
    SideSector:
    ldx Channel
    lda ChannelSideSector,x
    cmp #$FF
    beq Done
    pha
    lda #$FF
    sta ChannelSideSector,x
    pla
    jsr FreeBuffer

    ;; Returns.
    ;; Also: REL3 (D4040)
    Done:
    rts
.endproc

;; Takes a free buffer: the highest-numbered whose bit in <BuffersInUse> is clear, which it sets. The buffer's job is
;; cleared and its last job given the current drive, so that the jobs <WriteFileBlock> starts on it go to that drive.
;;
;; <BuffersInUse> has a bit for each of 16 buffers, buffer n's at bit n of the 16-bit word. Buffers 12 to 15 (the BAMs,
;; the command buffer and the error buffer) are marked in use from the start, so only buffers 0 to 11 are given out.
;; The word is rotated with carry, a 17-bit ring, a bit at a time: 17 times when a buffer is found, which brings it back
;; round with that buffer's bit set, but only 16 times when none is, which leaves it one place short. With every bit
;; set, that puts the carry the routine was entered with into buffer 15's bit; a read channel's <GetReadChannel> enters
;; with carry clear, so buffer 15, the error channel's, is then marked free, and the next call takes it, though it is
;; no file buffer and has no page in <BufferPages>.
;;
;; Revision 2 first waits for the buffer's last job to finish: a buffer freed while its job was still running would
;; otherwise have that job's byte in <JobQueue> cleared under the controller.
;; In: DriveNumber = the drive
;; Out: A, X = the buffer's number, negative (A = $FF) when there is none
;; Keeps: Y
;; Also: GETBUF (D4040)
.proc GetBuffer
    lda #$FF
    sta Temporary + 1
    ldx #15

    ;; Each buffer's bit, from buffer 15 down, rotated out into carry.
    ;; Also: GETBU1 (D4040)
    NextBit:
    rol BuffersInUse
    rol BuffersInUse + 1
    bcs InUse
    stx Temporary + 1
    sec
    bcs Mark

    ;; In use: the next.
    ;; Also: GETBU2 (D4040)
    InUse:
    dex
    bpl NextBit

    ;; The buffer found, if any: its job cleared, and its last job the current drive.
    ;; Also: GETBU4 (D4040)
    Take:
    ldx Temporary + 1
    bmi Done
    .if REVISION = 2

    ; Waits for the buffer's last job to finish.
    WaitForJob:
    lda JobQueue,x
    bmi WaitForJob
    .endif
    lda #0
    sta JobQueue,x
    lda DriveNumber
    sta LastJobs,x

    ;; A = the buffer.
    ;; Also: GETB5 (D4040)
    Done:
    txa
    rts

    ;; Found: the buffer's bit set, from carry, and the ring rotated the rest of the way round.
    ;; Also: GETBU3 (D4040)
    Mark:
    rol BuffersInUse
    rol BuffersInUse + 1
    dex
    bpl Mark
    bmi Take
.endproc

;; Marks a buffer free in <BuffersInUse>, by rotating its 16 bits and carry once round, 17 places, and clearing the
;; buffer's bit on the way.
;; In: A = the buffer's number, in bits 0 to 3; the rest are ignored
;; Out: X = $FF
;; Uses: A, Y
;; Also: FREBUF (D4040)
.proc FreeBuffer
    and #$F
    tay
    iny
    ldx #16

    ;; Rotates the ring a place: after the buffer's number plus 1 places, its bit is in carry, and is cleared.
    ;; Also: FREB1 (D4040)
    Loop:
    ror BuffersInUse + 1
    ror BuffersInUse
    dey
    bne Next
    clc

    ;; The count.
    ;; Also: FREB2 (D4040)
    Next:
    dex
    bpl Loop
    rts
.endproc

;; Frees the channels of secondary addresses 14 down to 1. Nothing in this DOS calls it.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLRCHN (D4040)
.proc FreeAllChannels
    lda #14
    sta SecondaryAddress

    ;; Each one.
    ;; Also: CLRC1 (D4040)
    Loop:
    jsr FreeChannel
    dec SecondaryAddress
    bne Loop
    rts
.endproc

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive:
;; the channels of a drive being initialized.
;; In: DriveNumber = the drive
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLDCHN (D4040)
.proc FreeDriveChannels
    lda #14
    sta SecondaryAddress

    ;; Each secondary address with a channel.
    ;; Also: CLSD (D4040)
    Next:
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    beq Skip
    and #$3F
    sta Channel
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    cmp DriveNumber
    bne Skip
    jsr FreeChannel

    ;; The next.
    ;; Also: CLD2 (D4040)
    Skip:
    dec SecondaryAddress
    bpl Next
    rts
.endproc

;; Finds the first free channel in <FreeChannels>, where bit n is set while channel n is free, and marks it used.
;; Out: A = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when all are used
;; Keeps: X
;; Also: FNDLNX (D4040)
.proc AllocateChannel
    ldy #0
    lda #1

    ;; Each bit.
    ;; Also: FND10 (D4040)
    Loop:
    bit FreeChannels
    bne Found
    iny
    asl a
    bne Loop
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; Marked used.
    ;; Also: FND30 (D4040)
    Found:
    eor #$FF
    and FreeChannels
    sta FreeChannels
    tya
    rts
.endproc

;; Takes the next byte of a secondary address's read channel, with the current drive's LED on. The copy command reads
;; its source files with it.
;; In: SecondaryAddress = the secondary address
;; Out: A = the byte, X = the channel
;; Errors: as <NextByte>'s
;; Also: GBYTE (D4040)
.proc ReadChannelByte
    jsr FindReadChannel
    jsr TurnOnActivityLed
    jsr NextByte
    ldx Channel
    lda ChannelByte,x
    rts
.endproc

;; Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is
;; ready.
;;
;; The DOS works a byte ahead: the bus sends the byte already in <ChannelByte> and then asks for the next. A relative
;; file's comes from its record, the error channel's from the message, a directory listing's from the listing, and a
;; file's from its block, or the direct channel's buffer. After the last byte, sent with EOI, only a direct channel goes
;; on, from its buffer's byte 1: the pointer wraps to 0 and is stepped before the next read, so byte 0 is skipped.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Errors: any a read job's error gives
;; Entry:
;;   NextRandom = moves a direct channel's pointer on, then takes the byte (the block commands enter here)
;;   RandomAtPointer = takes the byte at a direct channel's pointer, and marks it the last at the channel's last byte
;;     (<AcceptByte> and the block commands enter here)
;;   ErrorEnd = the message's last byte went: the pointer goes back before the message, so that a RETURN comes next
;;   ErrorReady = marks the error channel ready to talk the byte in <DataByte> (the memory-read command enters here)
;; Also: GET (D4040)
.proc NextByte
    ldx Channel
    jsr ChannelType
    bne NotRelative
    jmp Relative::ReadByte

    ;; Not relative: secondary address 15 is the error channel.
    ;; Also: GET00 (D4040)
    NotRelative:
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    beq ErrorChannel
    lda ChannelStatus,x
    and #CHANNEL_MORE
    bne More
    jsr ChannelType
    cmp #TYPE_DIRECT
    bne NotReady
    lda #CHANNEL_RANDOM
    sta ChannelStatus,x
    jmp RandomByte

    ;; The last byte went with EOI: the channel is marked not ready.
    ;; Also: GET0 (D4040)
    NotReady:
    lda #CHANNEL_NOT_READY
    sta ChannelStatus,x
    rts

    ;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
    ;; Also: GET1 (D4040)
    More:
    lda SecondaryAddress
    beq Load

    ;; By type: below relative, a file read a block at a time; above it, the direct channel.
    ;; Also: GET2 (D4040)
    ByType:
    jsr ChannelType
    cmp #TYPE_RELATIVE
    bcc Sequential

    ;; A direct channel's next byte; after the last the pointer wraps to 0, then steps to byte 1 before the read. Only
    ;; the direct type (7) gets here: a user file (type 3) takes <Sequential>.
    ;; Also: RNDGET (D4040)
    RandomByte:
    jsr BufferIndexes
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne NextRandom
    lda #0
    sta BufferPositions,x

    ;; The pointer on, then the byte (the block commands enter here).
    ;; Also: RNGET1 (D4040)
    NextRandom:
    inc BufferPositions,x

    ;; The byte at the pointer (<AcceptByte> and the block commands enter here)...
    ;; Also: RNGET2 (D4040)
    RandomAtPointer:
    lda (BufferPositions,x)

    ;; ...goes into <ChannelByte>, and the channel is marked ready, with EOI at <ChannelLastByte>.
    ;; Also: RNGET4 (D4040)
    StoreRandom:
    sta ChannelByte,y
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne RandomDone
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y

    ;; Returns.
    ;; Also: RNGET3 (D4040)
    RandomDone:
    rts

    ;; A sequential file's byte, through <ReadByte>.
    ;; Also: SEQGET (D4040)
    Sequential:
    jsr ReadByte

    ;; The byte in A goes into <ChannelByte>.
    ;; Also: GET3 (D4040)
    Store:
    ldx Channel
    sta ChannelByte,x
    rts

    ;; With the directory listing active, the listing's next byte.
    ;; Also: GET6 (D4040)
    Load:
    lda ListingActive
    beq Sequential
    jsr Directory::NextListingByte
    jmp Store

    ;; The error channel: after the message's last byte comes a RETURN with EOI, and the message is reset to 00, OK, its
    ;; pointer at its first byte, which comes after the RETURN.
    ;; Also: GETERC (D4040)
    ErrorChannel:
    jsr GetPointer
    cmp #<(ErrorBuffer - 1)
    bne ErrorByte
    lda BufferPointer + 1
    cmp #>ErrorBuffer
    bne ErrorByte
    lda #CARRIAGE_RETURN
    sta DataByte
    jsr Errors::TurnOffErrorLed
    lda #0
    jsr Errors::SetMessageWithoutBlock
    dec CommandPointer + 2
    lda #CHANNEL_TALK_LAST
    bne SetError

    ;; The message's next byte.
    ;; Also: GE10 (D4040)
    ErrorByte:
    jsr GetByte
    sta DataByte
    bne ErrorReady

    ;; The message's last byte went: the pointer goes back before <ErrorBuffer>, so a RETURN comes next.
    ;; Also: GE15 (D4040)
    ErrorEnd:
    lda #<(ErrorBuffer - 1)
    jsr SetPointer
    lda #>ErrorBuffer
    sta BufferPositions + 1,x

    ;; The channel is marked ready to talk (the memory-read command enters here).
    ;; Also: GE20 (D4040)
    ErrorReady:
    lda #CHANNEL_TALK

    ;; The error channel's <ChannelStatus> and <ChannelByte>.
    ;; Also: GE30 (D4040)
    SetError:
    sta ChannelStatus + MESSAGE_CHANNEL
    lda DataByte
    sta ChannelByte + MESSAGE_CHANNEL
    rts
.endproc

;; Moves to the file's next block when the active buffer links to one: the pointer is set to the buffer's last byte,
;; and <ReadByte> takes it, which swaps to the next block and starts the read of the one after.
;; In: Channel = the channel, with two buffers
;; Out: zero = set when there is no next block, A = 0 then; otherwise A = the buffer's last byte, and zero says nothing
;; Errors: any a read job's error gives
;; Also: NXTBUF (D4040)
.proc FollowLink
    jsr GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    lda (BufferPositions,x)
    beq Done
    dec BufferPositions,x
    jmp ReadByte

    ;; Returns.
    ;; Also: NXTB1 (D4040)
    Done:
    rts
.endproc

.endscope

; Reading and writing a block by job number.
.scope Jobs continued

;; Reads <Track> and <Sector> of the current drive into the buffer of <JobNumber>, and waits for it.
;; In: JobNumber = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the job,
;;   JobCommand = the command
;; Errors: <Start>'s error 66, and the job's error, as <Wait>'s
;; Also: DRTRD (D4040)
.proc ReadTrackSector
    lda #JOB_READ
    bne WriteTrackSector::Start
.endproc

;; Writes the buffer of <JobNumber> to <Track> and <Sector> of the current drive, and waits for it.
;; In: JobNumber = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the job,
;;   JobCommand = the command
;; Errors: <Start>'s errors 66 and 73, and the job's error, as <Wait>'s
;; Entry:
;;   Start = runs the job in A for the current drive, with its header set, and waits (<ReadTrackSector> enters here)
;; Also: DRTWRT (D4040)
.proc WriteTrackSector
    lda #JOB_WRITE

    ;; The job for <DriveNumber>, its header set, run and waited for.
    ;; Also: DRT (D4040)
    Start:
    ora DriveNumber
    sta JobCommand
    lda JobNumber
    jsr SetHeader::ForBuffer
    ldx JobNumber
    jmp Queue::Repeat
.endproc

.endscope

; The internal channels.
.scope Files continued

;; Opens the internal read channel, secondary address 17, on <Track> and <Sector> as a sequential file, and sets its
;; pointer to 2, past the first block's link. The directory search, the freeing of a chain, the copy command and the
;; others that read a chain of blocks use it.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive
;; Errors: as <OpenReadChannel>'s
;; Also: OPNIRD (D4040)
.proc OpenInternalRead
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    lda #TYPE_SEQUENTIAL
    sta FileType
    jsr OpenReadChannel
    lda #2
    jmp SetPointer
.endproc

;; Opens the internal write channel, secondary address 18, which the copy command writes its new file through.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive, FileType = the type
;; Errors: as <OpenWriteChannel>'s
;; Also: OPNIWR (D4040)
.proc OpenInternalWrite
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp OpenWriteChannel
.endproc

.endscope

; A new directory block.
.scope Directory continued

;; Of a directory entry's type byte: the file is being replaced ("@" in OPEN's name), its new chain's first block in
;; the entry's <ENTRY_REPLACEMENT> bytes until it is closed (<CloseEntry>).
ENTRY_REPLACING = $20

;; Of a directory entry, from its type byte: the first block, track and sector, of the chain that replaces the file's
;; when it is closed.
ENTRY_REPLACEMENT = 26

;; Adds a block to the directory: allocates the next free block on the directory track, three sectors on from the
;; current one, links the current one to it and writes it, then clears the buffer for the new block, whose link is 0 and
;; $FF: a last block, used to its end.
;; In: SecondaryAddress = the directory channel's secondary address, whose channel it finds again and whose active
;;   buffer holds the directory's last block
;; Out: Track = the new block's track, Sector = its sector, the buffer's pointer = 2
;; Errors: error 72, <ERROR_DISK_FULL>, when the directory track has no free block; error 71, <ERROR_DIRECTORY>,
;;   when its count says it has one but no bit agrees; any a job's error gives
;; Also: NXDRBK (D4040)
.proc NewBlock
    jsr Files::GetChannelBlock
    lda #1
    sta Temporary
    lda SectorInterleave
    pha
    lda #3
    sta SectorInterleave
    jsr Bam::AllocateNext::Search
    pla
    sta SectorInterleave

    ; The link to the new block, and the current block written.
    lda #0
    jsr Files::SetPointer
    lda Track
    jsr Files::PutByte
    lda Sector
    jsr Files::PutByte
    jsr Files::WriteFileBlock
    jsr Jobs::Wait
    lda #0
    jsr Files::SetPointer

    ;; Zeros to the buffer's end, and then the link: 0 and $FF.
    ;; Also: NXDB1 (D4040)
    Clear:
    jsr Files::PutByte
    bne Clear
    jsr Files::PutByte
    lda #$FF
    jmp Files::PutByte
.endproc

.endscope

; The active buffer's pointer, and freeing the internal channels.
.scope Files continued

;; Sets the active buffer's pointer, and <BufferPointer> with it.
;; In: A = the pointer, Channel = the channel
;; Out: A = the pointer, X = twice the buffer's number, BufferPointer = the buffer's place
;; Uses: Temporary
;; Keeps: Y
;; Also: SETPNT (D4040)
.proc SetPointer
    sta Temporary
    jsr GetActiveBuffer
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda Temporary
    sta BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; Frees the internal read and write channels, secondary addresses 17 and 18. Every command ends with it.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: FREICH (D4040)
.proc FreeInternalChannels
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr FreeChannel
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp FreeChannel
.endproc

;; Sets <BufferPointer> to the active buffer's place.
;; In: Channel = the channel
;; Out: A = its low byte, the buffer's pointer, X = twice the buffer's number
;; Keeps: Y
;; Entry:
;;   OfBuffer = the same for the buffer in A (the side sectors' routines enter here)
;; Also: GETPNT (D4040)
.proc GetPointer
    jsr GetActiveBuffer

    ;; The pointer of the buffer in A: <BufferPointer> gets its place and its page.
    ;; Also: SETDIR (D4040)
    ;; Also: GP1 (D4040)
    OfBuffer:
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer, Channel = the channel
;; Out: A = the byte, X = the buffer, Y = 0
;; Uses: Temporary+2, Temporary+3
;; Also: DRDBYT (D4040)
.proc PeekByte
    sta Temporary + 2
    jsr GetActiveBuffer
    tax
    lda BufferPages,x
    sta Temporary + 3
    ldy #0
    lda (Temporary + 2),y
    rts
.endproc

.endscope

;; Each buffer's page, by its number: buffers 0 to 11 for files and channels, at $1100 to $1300, $2000 to $2300,
;; $3000 to $3300 and $4000, the RAM the DOS shares with the controller; 12 and 13 the BAMs of drives 0 and 1
;; (<Drive0Bam>, <Drive1Bam>); and 14 the command buffer (<CommandBuffer>). Buffer 15, the error channel's, is
;; <ErrorBuffer>, in the command buffer's page, and has no entry.
;; Also: BUFIND (D4040)
BufferPages:
    .byte $11, $12, $13
    .byte $20, $21, $22, $23
    .byte $30, $31, $32, $33
    .byte $40, $41, $42, $43

; Starting a job: checking its header and putting it in the queue.
.scope Jobs continued

;; Starts job X's command <JobCommand> on the drive of that job's last job: sets the command's drive bit from it, and
;; falls into <Start>.
;; In: X = the job, JobCommand = the command
;; Errors: as <Start>'s
;; Also: SETLJB (D4040)
.proc StartOnLastDrive
    lda LastJobs,x
    and #1
    ora JobCommand
    ; Falls into Start.
.endproc

;; Starts a job: checks its header and queues its command, without waiting for it.
;;
;; The header's track must be 1 to 35, and its sector below the track's count (<SectorsOnTrack>). A write's disk must
;; also be of this DOS's format: the format byte of the drive's BAM (its byte 2) must be <FormatType>, or 0, none read
;; yet. <JobCommand> holds the header's sector while it is checked. Bit 0 of every job code is the drive.
;; In: A = the command, with its drive bit, X = the job
;; Out: JobNumber = the job, X = the same, JobCommand = the command
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>, for a bad header; error 73, <ERROR_DOS_VERSION>, for a write to
;;   a disk of another format. Neither returns.
;; Keeps: Y
;; Also: SETJOB (D4040)
.proc Start
    pha
    stx JobNumber
    txa
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 3,x
    sta JobCommand
    lda JobHeaders + 2,x
    beq TrackSectorError
    cmp #TRACK_LIMIT
    bcs TrackSectorError
    tax

    ; A write checks the disk's format, by the command's drive bit.
    pla
    pha
    and #JOB_CODE_BITS
    cmp #JOB_WRITE
    bne Queue
    pla
    pha
    lsr a
    bcs SecondDriveVersion
    lda Drive0Bam + 2
    bcc CheckVersion

    ;; A = drive 1's format byte.
    ;; Also: SJB2 (D4040)
    SecondDriveVersion:
    lda Drive1Bam + 2

    ;; A format byte of 0 (no BAM read yet) passes; any other must be <FormatType>.
    ;; Also: SJB3 (D4040)
    CheckVersion:
    beq CheckSector
    cmp FormatType
    bne VersionError

    ;; The sector must be below the track's sector count; past it, this falls into <TrackSectorError>.
    ;; Also: SJB4 (D4040)
    CheckSector:
    txa
    jsr SectorsOnTrack
    cmp JobCommand
    beq TrackSectorError
    bcs Queue
    ; Falls into TrackSectorError.
.endproc

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into <Track> and <Sector> for the
;; message. It ends in <Errors::Abort>, which does not return.
;; In: JobNumber = the job
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>
;; Entry:
;;   Report = reports error 66 with <Track> and <Sector> as they are
;; Also: TSERR (D4040)
.proc TrackSectorError
    jsr LoadTrackSector

    ;; Reports 66 with <Track> and <Sector> as they are; <CheckTrackSector> branches here.
    ;; Also: TSER1 (D4040)
    Report:
    lda #ERROR_ILLEGAL_TRACK_SECTOR
    jmp Errors::Abort
.endproc

;; Sets <Track> and <Sector> to the header of <JobNumber>'s job.
;; In: JobNumber = the job
;; Out: Track = its header's track, Sector = its sector, A = the sector, X = the job's offset in <JobHeaders>
;; Keeps: Y
;; Also: HED2TS (D4040)
.proc LoadTrackSector
    lda JobNumber
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 2,x
    sta Track
    lda JobHeaders + 3,x
    sta Sector
    rts
.endproc

;; Checks <Track>, 1 to 35, and <Sector>, below the track's sector count, and returns if they are good.
;; In: Track = the block's track, Sector = its sector
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>, which does not return
;; Uses: A, X
;; Keeps: Y
;; Also: TSCHK (D4040)
.proc CheckTrackSector
    lda Track
    beq TrackSectorError::Report
    cmp #TRACK_LIMIT
    bcs TrackSectorError::Report
    jsr SectorsOnTrack
    cmp Sector
    beq TrackSectorError::Report
    bcc TrackSectorError::Report
    rts
.endproc

;; Reports error 73, DOS VERSION (the disk's format is not this DOS's), for the job's header. The NEW command without
;; an ID and the duplicate command jump here too, for a disk whose BAM is of another format. It ends in
;; <Errors::Abort>, which does not return.
;; In: JobNumber = the job
;; Errors: error 73, <ERROR_DOS_VERSION>
;; Also: VNERR (D4040)
.proc VersionError
    jsr LoadTrackSector
    lda #ERROR_DOS_VERSION
    jmp Errors::Abort
.endproc

;; Queues a job: the tail of <Start>, reached by a branch with the command on the stack. The job's count of tries
;; (<ErrorCounts>) is set from <Retries>, and the command goes into <JobCommand>, into <JobQueue>, where the controller
;; finds it and starts it, and into <LastJobs>, from which it is tried again.
;; In: JobNumber = the job, the stack = the command
;; Out: X = the job, A = the command
;; Keeps: Y
;; Entry:
;;   WithDrive = starts command A, which already has its drive bit, for job X, and waits for it
;;   Repeat = starts <JobCommand> again for job X, after a caller has set a new header, and waits for it
;; Also: SJB1 (D4040)
.proc Queue
    ldx JobNumber
    lda Retries
    and #$1F
    sta ErrorCounts,x
    pla
    sta JobCommand
    sta JobQueue,x
    sta LastJobs,x
    rts

    ;; Starts command A, which already has its drive bit, for job X, and waits.
    ;; Also: DOIT (D4040)
    WithDrive:
    sta JobCommand

    ;; Starts <JobCommand> for job X, and waits.
    ;; Also: DOIT2 (D4040)
    Repeat:
    lda JobCommand
    jsr Start
    jmp Wait
.endproc

.endscope

; A new directory entry.
.scope Directory continued

;; Writes the directory entry of the file being opened for writing, in the first free slot or, when there is none, in a
;; new block: its type, first track and sector and name, and for a relative file its side sector and record size. The
;; file name table and the channel then hold the entry's place.
;;
;; The OPEN's search of the directory, through the internal read channel (secondary address 17), noted the first free
;; slot it passed (<FreeEntrySector>, <FreeEntryIndex>). When that search was on the file's drive, the slot is used, or
;; the search goes on for one; on the other drive, the directory is searched from its start. A relative file's entry is
;; closed (bit 7 of its type, <Directory::ENTRY_CLOSED>) from the start; the others are closed when the file is
;; (<CloseEntry>).
;; In: Track = the file's first track, Sector = its first sector, FileType = its type, FileNameDrive = its drive in bit
;;   0, FileNameStart = its name's place in the command buffer, Channel = its channel, SecondaryAddress = its secondary
;;   address, SideSectorTrack = a relative file's side sector's track, SideSectorSector = its sector, RecordSize = its
;;   record size
;; Out: FileNameTrack = the file's first track, FileNameSector = its first sector, ChannelEntry = the entry's place,
;;   FileNameEntry = the entry's place (its offset's top three bits and its block's sector), FileNameDrive = the type
;;   times 2 and the drive, DriveNumber = the drive, X = the channel
;; Errors: error 72, <ERROR_DISK_FULL>, or 71, <ERROR_DIRECTORY>, from <NewBlock>; any a job's error gives
;; Keeps: Channel, SecondaryAddress
;; Also: ADDFIL (D4040)
.proc AddEntry
    lda SecondaryAddress
    pha
    lda Channel
    pha
    lda Sector
    pha
    lda Track
    pha

    ; The directory's channel, and the block it holds; the file's drive.
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr Files::GetChannelBlock
    lda FileType
    pha
    lda FileNameDrive
    and #1
    sta DriveNumber
    ldx JobNumber
    eor LastJobs,x
    lsr a
    bcc SameDrive

    ; The search was on the other drive: this drive's directory searched for a free slot.
    ldx #1
    stx FreeEntryIndex
    jsr Search
    beq AddBlock
    bne WriteEntry

    ;; The search was on this drive: its first free slot, its block read in if need be.
    ;; Also: AF08 (D4040)
    SameDrive:
    lda FreeEntrySector
    beq SearchOn
    cmp Sector
    beq WriteEntry
    sta Sector
    jsr Jobs::ReadTrackSector
    jmp WriteEntry

    ;; No free slot noted: the search goes on for one (<FreeEntryIndex> 1 asks for a free slot).
    ;; Also: AF10 (D4040)
    SearchOn:
    lda #1
    sta FreeEntryIndex
    jsr Search::Next
    bne WriteEntry

    ;; None: a new block, its first slot.
    ;; Also: AF15 (D4040)
    AddBlock:
    jsr Directory::NewBlock
    lda Sector
    sta FreeEntrySector
    lda #2
    sta FreeEntryIndex

    ;; The entry at <FreeEntryIndex>: its type, closed for a relative file.
    ;; Also: AF20 (D4040)
    WriteEntry:
    lda FreeEntryIndex
    jsr Files::SetPointer
    pla
    sta FileType
    cmp #TYPE_RELATIVE
    bne StoreType
    ora #ENTRY_CLOSED

    ;; The type, the first block, and the name, padded to 16 characters (<Commands::CopyName>, which leaves
    ;; <BufferPointer> at the name).
    ;; Also: AF25 (D4040)
    StoreType:
    jsr Files::PutByte
    pla
    sta FileNameTrack
    jsr Files::PutByte
    pla
    sta FileNameSector
    jsr Files::PutByte
    jsr Files::GetActiveBuffer
    tay
    lda FileNameStart
    tax
    lda #ENTRY_NAME_END - ENTRY_NAME
    jsr Commands::CopyName
    ldy #ENTRY_NAME_END - ENTRY_NAME
    lda #0

    ;; The rest of the entry cleared, from the name's end to the block count, 11 bytes; a relative file's side sector
    ;; and record size then set.
    ;; Also: AF30 (D4040)
    ClearRest:
    sta (BufferPointer),y
    iny
    cpy #ENTRY_BLOCKS + 2 - ENTRY_NAME
    bcc ClearRest
    lda FileType
    cmp #TYPE_RELATIVE
    bne WriteSector
    ldy #ENTRY_SIDE_SECTOR - ENTRY_NAME
    lda SideSectorTrack
    sta (BufferPointer),y
    iny
    lda SideSectorSector
    sta (BufferPointer),y
    iny
    lda RecordSize
    sta (BufferPointer),y

    ;; The block written; the secondary address and channel back; the entry's place and the file's type and drive.
    ;; Also: AF50 (D4040)
    WriteSector:
    jsr Jobs::WriteTrackSector
    pla
    sta Channel
    tax
    pla
    sta SecondaryAddress
    lda FreeEntrySector
    and #ENTRY_SECTOR_BITS
    sta FileNameEntry
    lda FreeEntryIndex
    and #$FF - ENTRY_SECTOR_BITS
    ora FileNameEntry
    sta FileNameEntry
    sta ChannelEntry,x
    lda FileType
    asl a
    and #NAME_TYPE_BITS
    ora DriveNumber
    sta FileNameDrive
    rts
.endproc

.endscope

; OPEN.
.scope Files continued

;; OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel
;; for it, by the mode and type the name gives, then ends the command (<Commands::Finish>).
;;
;; The name is in the command buffer, as <AcceptByte> took it: "[@][drive:]name[,type[,mode]]", or for a relative file
;; "name,L,size", the size a byte. "*" with secondary address 0 loads the last program loaded or saved (not one saved
;; with "@"), or with none yet the first program on drive 0; "$" lists the directory (secondary address 0) or reads it
;; as a file (others); "#" opens a direct channel (<OpenDirect>). Secondary addresses 0 and 1, LOAD and SAVE, read and
;; write, of a program file unless the name says otherwise; the others read unless the name gives a mode: W writes, A
;; appends, M modifies (reads a file that was never closed). A file to write must not exist, unless the name starts with
;; "@", which replaces it; one never closed is deleted first, though the blocks it holds are not given back.
;; In: SecondaryAddress = the secondary address, CommandBuffer = the name, as sent, CommandPointer = its end
;; Errors: error 30, <ERROR_SYNTAX>, for a comma before the colon; error 33, <ERROR_INVALID_NAME>, for a
;;   pattern to write; error 50, <ERROR_RECORD_NOT_PRESENT>, for a record size that differs; error 60,
;;   <ERROR_FILE_OPEN>, for a file not closed, to read; error 62, <ERROR_FILE_NOT_FOUND>, for a file to read that is
;;   not there; error 63, <ERROR_FILE_EXISTS>; error 64, <ERROR_FILE_TYPE_MISMATCH>; and any the directory search,
;;   the drives' initialization or the channel's opening gives
;; Also: OPEN (D4040)
.proc Open
    lda SecondaryAddress
    sta SavedSecondary
    jsr Commands::Prepare
    stx CommandNumber
    ldx CommandBuffer
    lda SavedSecondary
    bne NotLastProgram
    cpx #'*'
    bne NotLastProgram
    lda LastProgramTrack
    beq NoLastProgram

    ;; "*" loads the last program: <LastProgramTrack> holds its track times 2 and its drive.
    ;; Also: OP02 (D4040)
    LastProgram:
    lsr a
    sta Track
    lda #0
    rol a
    sta DriveNumber
    ora #TYPE_PROGRAM + TYPE_PROGRAM
    sta FileNameDrive
    jsr TurnOnActivityLed
    lda LastProgramSector
    sta Sector
    jsr OpenReadChannel
    lda FileNameDrive

    ;; The channel's type and drive, A; Y is the channel, as <OpenReadChannel> leaves it (the X loaded here goes
    ;; unused). The command ends.
    ;; Also: ENDRD (D4040)
    SetType:
    ldx Channel
    sta ChannelFileType,y
    jmp Commands::Finish

    ;; "$": a load lists the directory, another secondary address reads it as a sequential file.
    ;; Also: OP021 (D4040)
    NotLastProgram:
    cpx #'$'
    bne NotDirectory
    lda SavedSecondary
    bne DirectoryAsFile
    jmp LoadDirectory

    ;; The directory track's blocks, from the BAM's, as a sequential file.
    ;; Also: OP04 (D4040)
    DirectoryAsFile:
    jsr Commands::ParseDriveOnly
    lda #Directory::DIRECTORY_TRACK
    sta Track
    lda #0
    sta Sector
    jsr OpenReadChannel
    lda DriveNumber
    ora #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
    jmp SetType

    ;; "#": a direct channel.
    ;; Also: OP041 (D4040)
    NotDirectory:
    cpx #'#'
    bne ParseName
    jmp OpenDirect

    ;; "*" with no last program: the first program on drive 0, which is initialized.
    ;; Also: OP0415 (D4040)
    NoLastProgram:
    lda #TYPE_PROGRAM + TYPE_PROGRAM
    sta MatchType
    lda #0
    sta DriveNumber
    sta LastDrive
    jsr Bam::InitializeDrive

    ;; The name: from the drive's digit before a colon, or from the start without one.
    ;; Also: OP042 (D4040)
    ParseName:
    jsr Commands::FindColon
    bne HasColon
    ldx #0
    beq SetName

    ;; A colon: no comma may come before it.
    ;; Also: OP049 (D4040)
    HasColon:
    txa
    beq BeforeColon

    ;; Error 30, SYNTAX ERROR.
    ;; Also: OP05 (D4040)
    SyntaxError:
    lda #ERROR_SYNTAX
    jmp Commands::Fail

    ;; The name starts at the place before the colon, its drive's digit, or at the colon itself, the first character.
    ;; Also: OP10 (D4040)
    BeforeColon:
    dey
    beq SetName
    dey

    ;; Counts the parts the commas divide (name, type, mode), takes the name's drive, and looks it up; then the type and
    ;; mode, or a relative file's record size, from the parts after the name.
    ;; Also: OP20 (D4040)
    SetName:
    sty FileNameStart
    lda #Commands::SHIFTED_RETURN
    jsr Commands::ScanFor
    inx
    stx SecondStreamEnd
    jsr Commands::SetFirstDrive
    jsr Directory::ChooseDrives
    jsr Directory::FindFile::First
    ldx #0
    stx RecordSize
    stx Mode
    stx FileType
    inx
    cpx FirstStreamEnd
    bcs SetMode
    jsr ParseTypeAndMode
    inx
    cpx FirstStreamEnd
    bcs SetMode
    cpy #TYPE_RELATIVE
    beq SetRecordSize
    jsr ParseTypeAndMode

    ;; Secondary addresses 0 and 1, LOAD and SAVE, read and write, of a program file unless a type was given.
    ;; Also: OP40 (D4040)
    SetMode:
    ldx SavedSecondary
    stx SecondaryAddress
    cpx #2
    bcs DefaultType
    stx Mode
    lda FileType
    bne ByMode
    lda #TYPE_PROGRAM
    sta FileType

    ;; No type given: the type of the file found, or sequential for a new one.
    ;; Also: OP45 (D4040)
    DefaultType:
    lda FileType
    bne ByMode
    lda FileNameDrive
    and #TYPE_MASK
    lsr a
    sta FileType
    lda FileNameTrack
    and #$3F
    bne ByMode
    lda #TYPE_SEQUENTIAL
    sta FileType

    ;; Write, or read (append and modify read first).
    ;; Also: OP50 (D4040)
    ByMode:
    lda Mode
    cmp #MODE_WRITE
    beq ForWrite
    jmp ForRead

    ;; A relative file: the byte after "L," is its record size. A file not there yet is created: written.
    ;; Also: OP60 (D4040)
    SetRecordSize:
    ldy FileNameStart,x
    lda CommandBuffer,y
    sta RecordSize
    lda FileNameTrack
    and #$3F
    bne SetMode
    lda #MODE_WRITE
    sta Mode
    bne SetMode

    ;; Writing: a pattern in the name (bit 7 of <FileNameTrack>) is refused, unless replacing.
    ;; Also: OP75 (D4040)
    ForWrite:
    lda FileNameTrack
    and #$80
    tax
    bne Exists

    ;; A file of the name that was never closed: its entry is deleted, and the file written anew.
    ;; Also: OP77 (D4040)
    NotPattern:
    lda #Directory::NAME_NOT_CLOSED
    bit FileNameDrive
    beq CheckExists
    jsr Directory::DeleteEntry
    jmp OpenWrite

    ;; A file not there is written.
    ;; Also: OP80 (D4040)
    CheckExists:
    lda FileNameTrack
    and #$3F
    bne Exists
    jmp OpenWrite

    ;; There, or a pattern: "@" replaces it; otherwise error 63, FILE EXISTS, or 33 for a pattern.
    ;; Also: OP81 (D4040)
    Exists:
    lda CommandBuffer
    cmp #'@'
    beq Replace
    txa
    bne PatternName
    lda #ERROR_FILE_EXISTS
    jmp Commands::Fail

    ;; Error 33, SYNTAX ERROR (invalid name).
    ;; Also: OP815 (D4040)
    PatternName:
    lda #ERROR_INVALID_NAME
    jmp Commands::Fail

    ;; "@": replaces a file of the same type, not relative. A write channel is opened on a new chain, and the old entry
    ;; is marked as being replaced (bit 5 of its type) with the new chain's first block in its bytes 26 and 27 past its
    ;; type (<Directory::ENTRY_REPLACEMENT>; 28 and 29 of the entry), until <Directory::CloseEntry> swaps the chains
    ;; when the file is closed.
    ;; Also: OP82 (D4040)
    Replace:
    lda FileNameDrive
    and #TYPE_MASK
    lsr a
    cmp FileType
    bne TypeMismatch
    cmp #TYPE_RELATIVE
    beq TypeMismatch
    jsr OpenWriteChannel
    lda Channel
    sta WriteChannel
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr FindReadChannel
    lda EntryOffset
    jsr SetPointer
    ldy #0
    lda (BufferPointer),y
    ora #Directory::ENTRY_REPLACING
    sta (BufferPointer),y
    ldy #Directory::ENTRY_REPLACEMENT
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    lda FileNameEntry
    ldx WriteChannel
    sta ChannelEntry,x
    jsr GetChannelBlock
    jsr Jobs::WriteTrackSector
    jmp OpenWrite::Finish

    ;; Reading: the file must be there...
    ;; Also: OP90 (D4040)
    ForRead:
    lda FileNameTrack
    and #$3F
    bne Found

    ;; ...or it is error 62, FILE NOT FOUND.
    ;; Also: OP95 (D4040)
    NotFound:
    lda #ERROR_FILE_NOT_FOUND
    jmp Commands::Fail

    ;; ...and closed, except to modify; otherwise error 60, WRITE FILE OPEN.
    ;; Also: OP100 (D4040)
    Found:
    lda Mode
    cmp #MODE_MODIFY
    beq CheckType
    lda #Directory::NAME_NOT_CLOSED
    bit FileNameDrive
    beq CheckType
    lda #ERROR_FILE_OPEN
    jmp Commands::Fail

    ;; The type must be the one asked for.
    ;; Also: OP110 (D4040)
    CheckType:
    lda FileNameDrive
    lsr a
    and #$F
    cmp FileType
    beq TypeMatches

    ;; Error 64, FILE TYPE MISMATCH.
    ;; Also: OP115 (D4040)
    TypeMismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jmp Commands::Fail

    ;; To append, not to a relative file: the entry is marked not closed (its closed and replace bits cleared) and
    ;; written back, as the file is being written again.
    ;; Also: OP120 (D4040)
    TypeMatches:
    ldy #0
    sty SecondStreamStart
    ldx Mode
    cpx #MODE_APPEND
    bne ReadIt
    cmp #TYPE_RELATIVE
    beq TypeMismatch
    lda (BufferPointer),y
    and #Directory::ENTRY_LOCKED | $0F
    sta (BufferPointer),y
    lda SecondaryAddress
    pha
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr GetChannelBlock
    jsr Jobs::WriteTrackSector
    pla
    sta SecondaryAddress

    ;; The file opened to read; to append, read to its end and turned into a write channel.
    ;; Also: OP125 (D4040)
    ReadIt:
    jsr OpenRead
    lda Mode
    cmp #MODE_APPEND
    bne OpenWrite::Finish
    jsr Append
    jmp Commands::Finish
.endproc

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and
;; the entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: BufferPointer = the entry, SecondStreamStart = the name's place in the file name tables, RecordSize = the size
;;   asked, 0 for none, FileType = the type, SecondaryAddress = the secondary address
;; Out: SideSectorTrack = the entry's side sector's track, SideSectorSector = its sector, RecordSize = its record size,
;;   Track = the link's track, Sector = its sector, Y = the channel
;; Errors: error 50, <ERROR_RECORD_NOT_PRESENT>, when the record size differs; as <OpenReadChannel>'s
;; Also: OPREAD (D4040)
.proc OpenRead
    ldy #Directory::ENTRY_SIDE_SECTOR
    lda (BufferPointer),y
    sta SideSectorTrack
    iny
    lda (BufferPointer),y
    sta SideSectorSector
    iny
    lda (BufferPointer),y
    ldx RecordSize
    sta RecordSize
    txa
    beq OpenChannel
    cmp RecordSize
    beq OpenChannel
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail

    ;; The channel on the file's first block, and the entry's place for it.
    ;; Also: OP130 (D4040)
    OpenChannel:
    ldx SecondStreamStart
    lda FileNameTrack,x
    and #$3F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr OpenReadChannel
    ldy Channel
    ldx SecondStreamStart
    lda FileNameEntry,x
    sta ChannelEntry,y
    rts
.endproc

;; Opens a write channel on the drive of the name, and adds its directory entry; it falls into its `Finish`, which
;; <Open> enters too.
;; In: FileNameDrive = the drive in bit 0, FileType = the type, RecordSize = a relative file's record size,
;;   SecondaryAddress = the secondary address, FileNameStart = the name's place
;; Errors: as <OpenWriteChannel>'s and <Directory::AddEntry>'s
;; Entry:
;;   Finish = a LOAD or SAVE (secondary address 0 or 1) keeps the file's first block, for "*" to load the last program,
;;     and the command ends (<Open> enters here); a SAVE with "@" comes here with the internal read secondary address,
;;     so it isn't kept
;; Also: OPWRIT (D4040)
.proc OpenWrite
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr OpenWriteChannel
    jsr Directory::AddEntry

    ;; A LOAD or SAVE keeps the file's first block in <LastProgramTrack> (its track times 2, and its drive) and
    ;; <LastProgramSector>, for "*"; the command ends (<Open> enters here).
    ;; Also: OPFIN (D4040)
    Finish:
    lda SecondaryAddress
    cmp #2
    bcs Done
    jsr GetBufferBlock
    lda Track
    asl a
    ora DriveNumber
    sta LastProgramTrack
    lda Sector
    sta LastProgramSector

    ;; On to the command's end.
    ;; Also: OPF1 (D4040)
    Done:
    jmp Commands::Finish
.endproc

;; Reads one part of the name, after its first, as a mode letter (R, W, A, M, in <FileModes>) or a file type letter
;; (D, S, P, U, L, in <OpenTypeLetters>), and sets the mode or the type when it is one. Only the part's first letter
;; counts: "SEQ" is S.
;; In: X = the part's place in the file name tables
;; Out: Files::Mode, FileType = set when the letter is one, Y = the type, or $FF when the letter is no type
;; Keeps: X
;; Also: CKTM (D4040)
.proc ParseTypeAndMode
    ldy FileNameStart,x
    lda CommandBuffer,y
    ldy #MODE_COUNT

    ;; Each mode letter.
    ;; Also: CKM1 (D4040)
    Mode:
    dey
    bmi NoMode
    cmp FileModes,y
    bne Mode
    sty Files::Mode

    ;; Then the types.
    ;; Also: CKM2 (D4040)
    NoMode:
    ldy #TYPE_COUNT

    ;; Each type letter.
    ;; Also: CKT1 (D4040)
    Type:
    dey
    bmi Done
    cmp OpenTypeLetters,y
    bne Type
    sty FileType

    ;; Returns.
    ;; Also: CKT2 (D4040)
    Done:
    rts
.endproc

;; Prepares to append to a file opened to read: reads on to its end, then turns the channel into a write channel at the
;; file's end, in a new block if the last is full.
;;
;; The bytes are read through <Commands::GetInternalByte::AnyChannel>, which sets the channel's end flag
;; (<RELATIVE_LAST_RECORD> in <ChannelFileType>) with the last. The last block's link then gives the last byte's place.
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Errors: any a job's error gives; error 72, <ERROR_DISK_FULL>, when a new block is needed and none is free
;; Also: APPEND (D4040)
.proc Append
    jsr Commands::GetInternalByte::AnyChannel
    lda #RELATIVE_LAST_RECORD
    jsr TestFlag
    beq Append
    jsr ReadLink
    ldx Sector
    inx
    txa
    bne SetEnd
    jsr WriteByte::NextBlock
    lda #2

    ;; The pointer past the last byte; <ChannelStatus> ready to listen, <SecondaryChannels> marked for writing.
    ;; Also: AP30 (D4040)
    SetEnd:
    jsr SetPointer
    ldx Channel
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    lda #$80
    ora Channel
    ldx SecondaryAddress
    sta SecondaryChannels,x
    rts
.endproc

;; Opens the directory for a LOAD, secondary address 0: parses the pattern ("$", "$0" or "$:name", with "=type") and
;; starts the listing, a BASIC program the PET lists, leaving its first byte ready.
;;
;; "$" alone lists every file on the last drive used and then the other; "$0" or "$1" every file on that drive, which
;; is initialized first; a name lists the files that match it.
;; In: CommandBuffer = the command, CommandLength = its length
;; Errors: those of searching the directory, of initializing the drive, and of the listing (<Directory::StartListing>)
;; Also: LOADIR (D4040)
.proc LoadDirectory
    lda #Commands::LOAD_STRUCTURE
    sta CommandNumber
    ldx CommandLength
    dex
    bne TwoOrMore
    lda #'*'
    sta CommandBuffer
    lda #$80
    sta FileNameTrack
    ora LastDrive
    sta FileNameDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    bne Search

    ;; Two characters: "$" and a drive's digit, or a one-letter name.
    ;; Also: LD01 (D4040)
    TwoOrMore:
    dex
    bne ByName
    lda CommandBuffer + 1
    jsr Commands::DriveDigit
    bmi ByName

    ;; A drive alone: the pattern "*" on that drive, which is initialized.
    ;; Also: LD02 (D4040)
    AllFiles:
    and #1
    sta FileNameDrive
    sta DriveNumber
    jsr Bam::InitializeDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    inc FileNameStart
    lda #$80
    sta FileNameTrack
    lda #'*'
    sta CommandBuffer + 1
    bne Search

    ;; A name, after a colon or not.
    ;; Also: LD03 (D4040)
    ByName:
    jsr Commands::FindColon
    bne SetName
    jsr Commands::Prepare::ClearTables
    ldy #3

    ;; The name is parsed into the file name tables, from the drive's digit before the colon, or after the "$"; then
    ;; the type to list, and the drives.
    ;; Also: LD05 (D4040)
    SetName:
    dey
    dey
    sty FileNameStart
    jsr Commands::ParseNames::Equals
    jsr Commands::TakeType
    jsr Commands::SetDrives

    ;; The drives to search, the header line, the first match.
    ;; Also: LD10 (D4040)
    Search:
    jsr Directory::ChooseDrives
    jsr Directory::HeaderLine
    jsr Directory::FindFile::First

    ;; The listing started, its first byte ready to talk; the channel a program file's, on the drive; the command buffer
    ;; emptied.
    ;; Also: LD20 (D4040)
    Listing:
    jsr Directory::StartListing
    jsr GetByte
    ldx Channel
    sta ChannelByte,x
    lda DriveNumber
    sta LastDrive
    ora #TYPE_PROGRAM + TYPE_PROGRAM
    sta ChannelFileType,x
    lda #0
    sta BufferPositions + COMMAND_BUFFER_SLOT
    rts
.endproc

;; CLOSE: closes a secondary address's channel.
;;
;; Secondary address 0 ends the directory listing and frees its channel and the internal channels; 1 closes its channel
;; and frees the internal channels; neither ends a command. 15 closes every channel, 14 down to 0, and 2 to 14 their
;; own; both then end the command (<Commands::Finish>), which sets the error channel's message to OK unless an error
;; is waiting.
;; In: SecondaryAddress = the secondary address
;; Errors: any closing a channel gives
;; Also: CLOSE (D4040)
.proc Close
    lda SecondaryAddress
    bne NotLoad
    lda #0
    sta ListingActive
    jsr FreeChannel

    ;; The internal channels.
    ;; Also: CLS05 (D4040)
    FreeInternal:
    jmp FreeInternalChannels

    ;; Not secondary address 0: 15 closes every channel; others their own, and 1 the internal ones too.
    ;; Also: CLS10 (D4040)
    NotLoad:
    cmp #COMMAND_SECONDARY
    beq CommandChannel
    jsr CloseChannel
    lda SecondaryAddress
    cmp #2
    bcc FreeInternal
    jmp Commands::Finish

    ;; Secondary address 15: 14 down to 0, each closed.
    ;; Also: CLSALL (D4040)
    CommandChannel:
    lda #14
    sta SecondaryAddress

    ;; The next.
    ;; Also: CLS20 (D4040)
    Next:
    jsr CloseChannel
    dec SecondaryAddress
    bpl Next
    jmp Commands::Finish
.endproc

;; Closes a secondary address's channel by its type, and frees it. A direct channel writes its drive's BAM; a relative
;; file counts its blocks and closes its directory entry; a channel written writes its last block, closes its directory
;; entry and writes the BAM. A channel only read is just freed.
;; In: SecondaryAddress = the secondary address
;; Errors: any a job's error gives; those of <Directory::CloseEntry> and <Bam::WriteForChannel>
;; Also: CLSCHN (D4040)
.proc CloseChannel
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    bne Open
    rts

    ;; The channel, by type.
    ;; Also: CLSC28 (D4040)
    Open:
    and #$F
    sta Channel
    jsr ChannelType
    cmp #TYPE_DIRECT
    beq WriteBam
    cmp #TYPE_RELATIVE
    beq RelativeFile
    jsr FindWriteChannel
    bcs Free
    jsr CloseWrite
    jsr Directory::CloseEntry

    ;; The BAM is written out, through <Bam::WriteForChannel>.
    ;; Also: CLSC30 (D4040)
    WriteBam:
    jsr Bam::WriteForChannel

    ;; The channel is then freed.
    ;; Also: CLSC31 (D4040)
    Free:
    jmp FreeChannel

    ;; A relative file: its record written if changed, its last side sector found, and the block count worked out:
    ;; 120 for each full side sector, the entries of the last, and the side sectors' own blocks. Its entry is closed;
    ;; the BAM is not written.
    ;; Also: CLSREL (D4040)
    RelativeFile:
    jsr Flush
    jsr SwapBuffers
    jsr Relative::SeekEnd
    ldx SideSectorNumber
    stx Temporary4
    inc Temporary4
    lda #0
    sta Temporary1
    sta Temporary2
    lda SideSectorIndex
    sec
    sbc #SIDE_SECTOR_POINTERS - 2
    sta Temporary3
    jsr Relative::CountBlocks::Start
    ldx Channel
    lda Temporary1
    sta ChannelBlocks,x
    lda Temporary2
    sta ChannelBlocksHigh,x
    jsr Directory::CloseEntry
    jmp FreeChannel
.endproc

;; Writes a file's last block, and waits for it.
;;
;; A file with nothing written gets a RETURN. When the active buffer is empty (its pointer 2, just after
;; <WriteByte::NextBlock> moved on), the other buffer, the previous block, becomes the last: its link is rewritten as 0
;; and $FF and it is written again, the block count taken down by one first, as the write counts it again. The block
;; allocated for the empty buffer stays marked used in the BAM, though no file holds it. Otherwise the last block's link
;; is 0, with the last byte's place.
;; In: Channel = the channel, with two buffers
;; Errors: any a job's error gives
;; Also: CLSWRT (D4040)
.proc CloseWrite
    ldx Channel
    lda ChannelBlocks,x
    ora ChannelBlocksHigh,x
    bne NotEmpty
    jsr GetPointer
    cmp #2
    bne NotEmpty
    lda #CARRIAGE_RETURN
    jsr PutByte

    ;; The buffer's pointer: 2 is an empty buffer.
    ;; Also: CLSW10 (D4040)
    NotEmpty:
    jsr GetPointer
    cmp #2
    bne SetLast
    jsr SwapBuffers
    ldx Channel
    lda ChannelBlocks,x
    bne CountDown
    dec ChannelBlocksHigh,x

    ;; One block fewer.
    ;; Also: CLSW15 (D4040)
    CountDown:
    dec ChannelBlocks,x
    lda #0

    ;; The last byte's place = the pointer - 1 (with an empty buffer, 0 - 1 = $FF: the previous block is full).
    ;; Also: CLSW20 (D4040)
    SetLast:
    sec
    sbc #1
    pha
    lda #0
    jsr SetPointer
    jsr PutByte
    pla
    jsr PutByte
    jsr WriteFileBlock
    jsr Jobs::Wait
    jmp SwapBuffers
.endproc

.endscope

; Writing a drive's BAM.
.scope Bam continued

;; Writes the BAM of the drive that the active buffer's last job used, after checking each track's count of free
;; sectors against its bits, and waits for it.
;;
;; The BAM is the drive's BAM buffer (12 or 13), whose job header still names track 18, sector 0 from
;; <ReadDiskId>; the write is refused, error 73, if the BAM's format byte is not this DOS's (<Jobs::Start>).
;; In: Channel = the channel
;; Out: Track = 18, Sector = 0, for an error's message
;; Errors: error 71, <ERROR_DIRECTORY>, when a track's count and bits disagree (<CheckTrackCount>); <Jobs::Start>'s
;;   error 73; any a job's error gives
;; Uses: A, X, Y, Temporary..Temporary+5
;; Entry:
;;   ForDrive = writes the BAM of drive A, in bit 0 (the validate command enters here)
;; Also: MAPOUT (D4040)
.proc WriteForChannel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x

    ;; The BAM of drive A, from track 1.
    ;; Also: MO10 (D4040)
    ForDrive:
    and #1
    pha
    tax
    lda #0
    sta Sector
    lda BamPages,x
    sta Temporary + 5
    lda #0
    sta Temporary + 4
    lda #1
    sta Track

    ;; Each track's four bytes, its count and bits, checked (<CheckTrackCount>).
    ;; Also: MAPCHK (D4040)
    CheckTrack:
    lda Track
    asl a
    asl a
    tay
    lda (Temporary + 4),y
    sta Temporary + 3
    iny
    lda (Temporary + 4),y
    sta Temporary
    iny
    lda (Temporary + 4),y
    sta Temporary + 1
    iny
    lda (Temporary + 4),y
    sta Temporary + 2
    jsr CheckTrackCount
    inc Track
    lda Track
    cmp #TRACK_LIMIT
    bne CheckTrack

    ; The BAM buffer written to track 18, sector 0, and waited for.
    lda #Directory::DIRECTORY_TRACK
    sta Track
    pla
    tay
    clc
    adc #BAM_BUFFER
    tax
    tya
    ora #JOB_WRITE
    jmp Jobs::Queue::WithDrive
.endproc

.endscope

; Closing a directory entry.
.scope Directory continued

;; Closes a written file's directory entry: reads its block into the channel's active buffer, sets its closed bit and
;; block count, and writes the block back, waiting for it.
;;
;; The entry is found from the channel's <ChannelEntry>: its block's sector, and its place in the block. A replace (the
;; entry's <ENTRY_REPLACING> bit) instead puts the new chain's first block, from <ENTRY_REPLACEMENT>, in the entry, and
;; frees the old chain (<Bam::FreeChain>), which writes the BAM. The type byte keeps only the type and the closed bit,
;; so a locked file appended to or replaced loses its lock (<ENTRY_LOCKED>).
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Out: WriteChannel = the channel, SecondaryAddress = as it was, Channel, X = the secondary address's write channel,
;;   as <Files::FindWriteChannel> finds it again
;; Errors: error 67, <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>, when a replaced file has no new chain; any a job's
;;   error gives; those of <Bam::FreeChain>
;; Also: CLSDIR (D4040)
.proc CloseEntry
    ldx Channel
    stx WriteChannel
    lda SecondaryAddress
    pha

    ; The entry's block, track 18 and the sector in <ChannelEntry>, read into the channel's active buffer; the entry's
    ; type byte at its place, in <Work0>.
    lda ChannelEntry,x
    pha
    and #ENTRY_SECTOR_BITS
    sta Sector
    pla
    and #$FF - ENTRY_SECTOR_BITS
    ora #2
    sta EntryOffset
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    lda #DIRECTORY_TRACK
    sta Track
    jsr Files::GetActiveBuffer
    pha
    sta JobNumber
    jsr Jobs::ReadTrackSector
    ldy #0
    lda BufferPages,x
    sta Work0 + 1
    lda EntryOffset
    sta Work0
    lda (Work0),y
    and #ENTRY_REPLACING
    beq NotReplace

    ; A replace: the replace bit cleared, and the old first track kept; with no new chain, error 67.
    jsr Files::ChannelType
    beq SetBlocks
    lda (Work0),y
    and #ENTRY_CLOSED | $0F
    sta (Work0),y
    iny
    lda (Work0),y
    sta Track
    sty Temporary + 2
    ldy #ENTRY_REPLACEMENT + 1
    lda (Work0),y
    pha
    dey
    lda (Work0),y
    bne Swap
    sta Track
    pla
    sta Sector
    lda #ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR
    jsr Errors::Abort

    ;; The new chain's first block into the entry, the replacement's bytes cleared, and the old chain freed.
    ;; Also: CLSD4 (D4040)
    Swap:
    pha
    lda #0
    sta (Work0),y
    iny
    sta (Work0),y
    pla
    ldy Temporary + 2
    sta (Work0),y
    iny
    lda (Work0),y
    sta Sector
    pla
    sta (Work0),y
    jsr Bam::FreeChain
    jmp SetBlocks

    ;; Not a replace: the type, with the closed bit set.
    ;; Also: CLSD5 (D4040)
    NotReplace:
    lda (Work0),y
    and #$F
    ora #ENTRY_CLOSED
    sta (Work0),y

    ;; The block count, the block written and waited for, the secondary address and its channel back.
    ;; Also: CLSD6 (D4040)
    SetBlocks:
    ldx WriteChannel
    ldy #ENTRY_BLOCKS
    lda ChannelBlocks,x
    sta (Work0),y
    iny
    lda ChannelBlocksHigh,x
    sta (Work0),y
    pla
    tax
    lda #JOB_WRITE
    ora DriveNumber
    jsr Jobs::Queue::WithDrive
    pla
    sta SecondaryAddress
    jmp Files::FindWriteChannel
.endproc

.endscope

; Opening a channel to read or write a file.
.scope Files continued

;; Opens a read channel with two buffers on <Track> and <Sector>, of file type <FileType>: the first block is read and
;; the read of the second started. A sequential file's first byte is made ready to talk; a relative file also gets
;; read-write access, its record size, a third buffer with its first side sector, and its first record.
;; In: Track = the first block's track, Sector = its sector, FileType = the type, DriveNumber = the drive,
;;   SecondaryAddress = the secondary address, RecordSize = a relative file's record size, SideSectorTrack = its side
;;   sector's track, SideSectorSector = its sector
;; Out: Channel = the channel, Y = the same for a sequential file
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; any a job's error gives
;; Entry:
;;   FirstRecord = sets the first record up, and <Track> and <Sector> to the active buffer's block
;;     (<OpenWriteChannel> enters here for a new relative file)
;; Also: OPNRCH (D4040)
.proc OpenReadChannel
    lda #2
    jsr GetReadChannel
    jsr SetDriveOfBuffers
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x
    jsr StartDoubleRead
    ldx Channel
    lda Track
    bne NotLast
    lda Sector
    sta ChannelLastByte,x

    ;; (A one-block file: <ChannelLastByte> = the link's sector, the last byte's place.) Then by type.
    ;; Also: OR10 (D4040)
    NotLast:
    pla
    cmp #TYPE_RELATIVE
    bne Sequential
    ldy SecondaryAddress
    lda SecondaryChannels,y
    ora #$40
    sta SecondaryChannels,y
    lda RecordSize
    sta ChannelRecordSize,x
    jsr GetBuffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer

    ;; The side-sector buffer, and the first side sector read into it.
    ;; Also: OR20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    ldy SideSectorTrack
    sty Track
    ldy SideSectorSector
    sty Sector
    jsr Jobs::SetHeader::ForBuffer
    jsr Relative::ReadSideSector
    jsr Jobs::Wait

    ;; The next record is 2, the first record is set up, and <Track> and <Sector> are the active buffer's block
    ;; (<OpenWriteChannel> enters here for a new relative file).
    ;; Also: OROW (D4040)
    FirstRecord:
    ldx Channel
    lda #2
    sta ChannelNextRecord,x
    lda #0
    jsr SetPointer
    jsr Relative::ReadByte::LoadNextRecord
    jmp GetBufferBlock

    ;; The first byte into <ChannelByte>, ready to talk.
    ;; Also: OR30 (D4040)
    Sequential:
    jsr ReadByte
    ldx Channel
    sta ChannelByte,x
    lda #CHANNEL_TALK
    sta ChannelStatus,x
    rts
.endproc

;; Readies a new channel's two buffers: both get the current drive as their last job's drive, and both pointers 2, past
;; the link; the second is made the inactive one, its job marked done (its <JobQueue> byte is the drive, 0 or 1, a
;; result below 2) so that the first swap to it does not wait. The channel's block count and last byte are cleared.
;; In: Channel = the channel, with two buffers, DriveNumber = the drive
;; Out: X = the channel, A = 0
;; Uses: Y
;; Also: INTPNT (D4040)
.proc SetDriveOfBuffers
    ldx Channel
    lda DriveNumber
    ldy ChannelBuffer,x
    sta LastJobs,y
    ldy ChannelSecondBuffer,x
    sta LastJobs,y
    sta JobQueue,y
    lda ChannelBuffer,x
    asl a
    tay
    lda #2
    sta BufferPositions,y
    lda ChannelSecondBuffer,x
    ora #$80
    sta ChannelSecondBuffer,x
    asl a
    tay
    lda #2
    sta BufferPositions,y
    lda #0
    sta ChannelBlocks,x
    sta ChannelBlocksHigh,x
    lda #0
    sta ChannelLastByte,x
    rts
.endproc

;; Opens a write channel with two buffers on the first free block (<Bam::AllocateFirst>), ready to listen.
;;
;; A relative file is created whole: its channel gets read-write access, its record size and a third buffer, and its
;; first side sector is built and written (linking nothing, last byte 17, number 0, the record size, its own track and
;; sector as the first of the side sectors, and the first data block as its first entry). The first data block, filled
;; with empty records, is written, and the first record set up. Revision 2 then writes the BAM, so that the two blocks
;; are marked used on the disk too: closing a relative file does not write it, so in revision 1 they were marked used
;; only in memory until another command wrote the BAM.
;; In: FileType = the type, DriveNumber = the drive, SecondaryAddress = the secondary address, RecordSize = a relative
;;   file's record size
;; Out: Channel = the channel, Track = the first block's track, Sector = its sector
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; error 72, <ERROR_DISK_FULL>; any a job's
;;   error gives, and for a relative file in revision 2 <Bam::WriteForChannel>'s
;; Also: OPNWCH (D4040)
.proc OpenWriteChannel
    jsr Bam::AllocateFirst
    lda #2
    jsr GetWriteChannel
    jsr Jobs::SetHeader
    jsr SetDriveOfBuffers
    ldx Channel
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x
    pla
    cmp #TYPE_RELATIVE
    beq RelativeFile
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    rts

    ;; Read-write (bit 6 of its <SecondaryChannels> entry, bit 7 cleared), its record size, a side-sector buffer.
    ;; Also: OW10 (D4040)
    RelativeFile:
    ldy SecondaryAddress
    lda SecondaryChannels,y
    and #$3F
    ora #$40
    sta SecondaryChannels,y
    lda RecordSize
    sta ChannelRecordSize,x
    jsr GetBuffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer

    ;; The side sector: a block after the first data block, its header (link, last byte, number, record size, its own
    ;; place), the first data block's place; written. Then the first block of empty records, written.
    ;; Also: OW20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    jsr Relative::ClearBuffer
    jsr Bam::AllocateNext
    lda Track
    sta SideSectorTrack
    lda Sector
    sta SideSectorSector
    ldx Channel
    lda ChannelSideSector,x
    jsr Jobs::SetHeader::ForBuffer
    lda #0
    jsr Relative::SetSideSectorPointer
    lda #0
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS + 1
    jsr Relative::PutSideSectorByte
    lda #0
    jsr Relative::PutSideSectorByte
    lda RecordSize
    jsr Relative::PutSideSectorByte
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS
    jsr Relative::SetSideSectorPointer
    jsr GetBufferBlock
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    jsr Relative::WriteSideSector
    jsr Jobs::Wait
    lda #2
    jsr SetPointer
    ldx Channel
    sec
    lda #0
    sbc ChannelRecordSize,x
    sta ChannelNextRecord,x
    jsr Relative::FillEmptyRecords
    jsr Relative::EndLink
    jsr WriteBuffer
    jsr Jobs::Wait
    .if REVISION = 2

    ; Revision 2: the BAM written, with the new file's blocks.
    jsr Bam::WriteForChannel
    .endif
    jmp OpenReadChannel::FirstRecord
.endproc

.endscope

; Putting a byte into the side sector's buffer.
.scope Relative continued

;; Puts a byte into the channel's side-sector buffer at its pointer, through <Files::PutByte::IntoBuffer>. The opening
;; of a relative file uses it, as do the side sectors' own routines.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, X = twice the buffer's number
;; Keeps: Y
;; Also: PUTSS (D4040)
.proc PutSideSectorByte
    pha
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::PutByte::IntoBuffer
.endproc

.endscope

; The channel's flags, its write job, whether a file is open, and writing back a changed buffer.
.scope Files continued

;; Sets or clears the flag bits in A in the channel's <ChannelFileType>: carry set sets them, carry clear clears them.
;; Nothing calls it. It falls into <SetFlag> when carry is set.
;; In: A = the bits, carry = set to set them, clear to clear them, Channel = the channel
;; Uses: A, X
;; Also: SCFLG (D4040)
.proc SetOrClearFlag
    bcc ClearFlag
    ; Falls into SetFlag.
.endproc

;; Sets bits A in the current channel's <ChannelFileType>, whose top bits are the channel's flags
;; (<RELATIVE_LAST_RECORD>, <RELATIVE_READING>, <RELATIVE_OVERFLOW>) above its type and drive.
;;
;; A byte that comes out 0 falls into <ClearFlag> instead of branching to its end, which stores the same 0.
;; In: A = the bits, Channel = the channel
;; Out: A = the new byte, X = the channel
;; Keeps: Y
;; Also: SETFLG (D4040)
.proc SetFlag
    ldx Channel
    ora ChannelFileType,x
    bne ClearFlag::Store
.endproc

;; Clears bits A in the current channel's <ChannelFileType>.
;; In: A = the bits, Channel = the channel
;; Out: A = the new byte, X = the channel
;; Keeps: Y
;; Entry:
;;   Store = stores A as the channel's file type (<SetFlag> ends here)
;; Also: CLRFLG (D4040)
.proc ClearFlag
    ldx Channel
    eor #$FF
    and ChannelFileType,x

    ;; Stores A as the channel's file type (<SetFlag> ends here).
    ;; Also: CLRF10 (D4040)
    Store:
    sta ChannelFileType,x
    rts
.endproc

;; Tests bits A of the current channel's <ChannelFileType>.
;; In: A = the bits, Channel = the channel
;; Out: A = the file type ANDed with them, zero = set when they are all clear, X = the channel
;; Keeps: Y
;; Also: TSTFLG (D4040)
.proc TestFlag
    ldx Channel
    and ChannelFileType,x
    rts
.endproc

;; Tests whether the active buffer's last job was a write.
;; In: Channel = the channel
;; Out: zero = set for a write, carry = set for a write or a later job code, X = the buffer
;; Uses: A
;; Keeps: Y
;; Also: TSTWRT (D4040)
.proc TestWriteJob
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #Jobs::JOB_CODE_BITS
    cmp #JOB_WRITE
    rts
.endproc

;; Looks for a channel, of secondary addresses 0 to 15, that has the directory entry found open: the same drive, and
;; the same place in the directory (<ChannelEntry>). The scratch command uses it, so as not to delete an open file.
;; In: EntryFound = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
;; Uses: A, X, Y, Temporary+1, Temporary+2
;; Also: TSTCHN (D4040)
.proc TestEntryOpen
    ldx #0

    ;; Each secondary address with a channel.
    ;; Also: TSTC20 (D4040)
    Next:
    stx Temporary + 2
    lda SecondaryChannels,x
    cmp #$FF
    bne Compare

    ;; Not it: the next.
    ;; Also: TSTC30 (D4040)
    Skip:
    ldx Temporary + 2
    inx
    cpx #LAST_SECONDARY - 2
    bcc Next

    ;; None: carry set.
    ;; Also: TSTRTS (D4040)
    NotOpen:
    rts

    ;; The channel's drive and its entry's place against the entry's.
    ;; Also: TSTC40 (D4040)
    Compare:
    stx Temporary + 2
    and #$3F
    tay
    lda ChannelFileType,y
    and #1
    sta Temporary + 1
    ldx EntryFound
    lda FileNameDrive,x
    and #1
    cmp Temporary + 1
    bne Skip
    lda ChannelEntry,y
    cmp FileNameEntry,x
    bne Skip
    clc
    rts
.endproc

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is left
;; alone.
;; In: Channel = the channel
;; Errors: any a job's error gives
;; Also: SCRUB (D4040)
.proc Flush
    jsr GetActiveBufferState
    bvc Clean
    jsr WriteBuffer
    jsr Jobs::Wait

    ;; Clean, or written.
    ;; Also: SCR1 (D4040)
    Clean:
    rts
.endproc

.endscope

; A block's link, its first two bytes.
.scope Relative continued

;; Puts <Track> and <Sector> in the active buffer as its link, its first two bytes, and marks the buffer dirty
;; (<MarkDirty>).
;; In: Track = the track the link names, Sector = the sector, Channel = the channel
;; Out: Y = 1, X = the buffer's slot in <ChannelBuffer>
;; Also: SETLNK (D4040)
.proc SetLink
    jsr PointAtBuffer
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    jmp MarkDirty
.endproc

;; Reads the active buffer's link into <Track> and <Sector>, leaving the buffer's pointer alone.
;; In: Channel = the channel
;; Out: Track = the link's track, Sector = its sector, A = the sector, BufferPointer = the buffer's start, Y = 1, X =
;;   twice the buffer's number
;; Also: GETLNK (D4040)
.proc GetLink
    jsr PointAtBuffer
    lda (BufferPointer),y
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    rts
.endproc

;; Makes the active buffer the file's last block: its link's track 0, and its sector <ChannelNextRecord> less 1, the
;; place of its last byte in use.
;; In: Channel = the channel
;; Out: BufferPointer = the buffer's start, Y = 1
;; Uses: A, X
;; Also: NULLNK (D4040)
.proc EndLink
    jsr PointAtBuffer
    lda #0
    sta (BufferPointer),y
    iny
    ldx Channel
    lda ChannelNextRecord,x
    tax
    dex
    txa
    sta (BufferPointer),y
    rts
.endproc

;; Points <BufferPointer> at the start of the active buffer.
;; In: Channel = the channel
;; Out: BufferPointer = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
;; Also: SET00 (D4040)
.proc PointAtBuffer
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda #0
    sta BufferPointer
    ldy #0
    rts
.endproc

.endscope

; The track and sector utilities: a buffer's block, and starting a job on it.
.scope Files continued

;; Finds the read channel for <SecondaryAddress> (<FindReadChannel>), without looking at whether it found one, and falls
;; into <GetBufferBlock>.
;; In: SecondaryAddress = the channel's secondary address
;; Out: as <GetBufferBlock>'s, Channel = the channel
;; Also: CURBLK (D4040)
.proc GetChannelBlock
    jsr FindReadChannel
    ; Falls into GetBufferBlock.
.endproc

;; Reads the block the active buffer holds, from its job header, into <Track> and <Sector>.
;; In: Channel = the channel
;; Out: Track = the block's track, Sector = its sector, A = the sector, JobNumber = the buffer's number, Y = its job's
;;   offset in <JobHeaders>, X = the channel
;; Also: GETHDR (D4040)
.proc GetBufferBlock
    jsr GetActiveBuffer
    sta JobNumber
    asl a
    asl a
    asl a
    tay
    lda JobHeaders + 2,y
    sta Track
    lda JobHeaders + 3,y
    sta Sector
    rts
.endproc

;; Starts writing the active buffer to the block at <Track> and <Sector> of the current drive, through
;; <StartBlockJob>; the caller waits (<Jobs::Wait>).
;; In: Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: WRTAB (D4040)
.proc WriteBlock
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob
.endproc

;; Starts reading the block at <Track> and <Sector> of the current drive into the active buffer, through
;; <StartBlockJob>; the caller waits (<Jobs::Wait>).
;; In: Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: RDAB (D4040)
.proc ReadBlock
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob
.endproc

;; Starts writing the active buffer out to the block its header names, whether or not it is dirty (<Flush> tests that
;; first), and clears its dirty bit (<StartBlockJob::ClearDirty>); the caller waits (<Jobs::Wait>).
;;
;; After it comes a read of the active buffer from its header the same way, which nothing reaches: the branch before
;; it is always taken.
;; In: Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: WRTOUT (D4040)
.proc WriteBuffer
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob::ClearDirty

    ;; Not reached: would read the active buffer again from its block.
    ;; Also: RDIN (D4040)
    ReadAgain:
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob::ClearDirty
.endproc

.endscope

; Reading and writing the side sector.
.scope Relative continued

;; Starts writing the channel's side-sector buffer to the block its header names; the caller waits (<Jobs::Wait>). It
;; branches to <ReadSideSector::SetCommand>, which takes the command from A.
;; In: Channel = the channel
;; Errors: as <Files::StartBlockJob>'s
;; Also: WRTSS (D4040)
.proc WriteSideSector
    lda #JOB_WRITE
    sta JobCommand
    bne ReadSideSector::SetCommand
.endproc

;; Starts reading the channel's side-sector buffer from the block its header names; the caller waits (<Jobs::Wait>).
;; In: Channel = the channel
;; Errors: as <Files::StartBlockJob>'s
;; Entry:
;;   SetCommand = starts job A on the channel's side-sector buffer (<WriteSideSector> branches here)
;; Also: RDSS (D4040)
.proc ReadSideSector
    lda #JOB_READ

    ;; Puts the command in A in <JobCommand>, takes the channel's side-sector buffer into X and, if the channel has one,
    ;; starts the job (<Files::StartBlockJob::Start>). A channel with none has $FF, which is negative, so the branch is
    ;; not taken and the routine falls on into <Files::StartBlockJob>, which starts the job on the active buffer
    ;; instead, with its header set to <Track> and <Sector>.
    ;; Also: RDS5 (D4040)
    SetCommand:
    sta JobCommand
    ldx Channel
    lda ChannelSideSector,x
    tax
    bpl Files::StartBlockJob::Start
    ; Falls into Files::StartBlockJob.
.endproc

.endscope

.scope Files continued

;; Starts job <JobCommand> on the active buffer at <Track> and <Sector> of the current drive, without waiting: sets the
;; buffer's header, notes the drive in its <LastJobs> entry...
;; In: JobCommand = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the
;;   channel
;; Errors: <Jobs::Start>'s errors 66 and 73
;; Entry:
;;   ClearDirty = ...clears the active buffer's dirty bit and starts the job on its block as its header names it
;;   Start = ...and starts the job on buffer X, with the drive of its last job (<Jobs::StartOnLastDrive>)
;; Also: SJ10 (D4040)
.proc StartBlockJob
    jsr Jobs::SetHeader
    jsr GetActiveBuffer
    tax
    lda DriveNumber
    sta LastJobs,x

    ;; ...clears the buffer's dirty bit (<MarkClean>) and takes its number into X...
    ;; Also: SJ20 (D4040)
    ClearDirty:
    jsr MarkClean
    jsr GetActiveBuffer
    tax

    ;; ...and starts the job on buffer X, with the drive of its last job.
    ;; Also: SJ30 (D4040)
    Start:
    jmp Jobs::StartOnLastDrive
.endproc

;; Reads the active buffer's link into <Track> and <Sector> through its pointer, which is left at 2, past the link.
;; In: Channel = the channel
;; Out: Track = the link's track, Sector = its sector, A = the sector, X = twice the buffer's number, Y = the channel
;; Also: RDLNK (D4040)
.proc ReadLink
    lda #0
    jsr SetPointer
    jsr GetByte
    sta Track
    jsr GetByte
    sta Sector
    rts
.endproc

.endscope

; The side sectors' utilities and tests.
.scope Relative continued

;; Copies A bytes from the start of buffer Y to the start of buffer X, the last first. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends on `bpl`. Its one caller copies 16, a side sector's header
;; and its table of side sectors.
;; In: A = the count, Y = the source buffer's number, X = the destination's
;; Out: Y = $FF for a count of 1 to 129; count - 2 for the others
;; Uses: A, Temporary..Temporary+3
;; Keeps: X
;; Also: B0TOB0 (D4040)
.proc CopyBuffer
    pha
    lda #0
    sta Temporary
    sta Temporary + 2
    lda BufferPages,y
    sta Temporary + 1
    lda BufferPages,x
    sta Temporary + 3
    pla
    tay
    dey

    ;; Each byte, last first.
    ;; Also: B02 (D4040)
    NextByte:
    lda (Temporary),y
    sta (Temporary + 2),y
    dey
    bpl NextByte
    rts
.endproc

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
;; Uses: Temporary, Temporary+1
;; Keeps: X
;; Also: CLRBUF (D4040)
.proc ClearBuffer
    tay
    lda BufferPages,y
    sta Temporary + 1
    lda #0
    sta Temporary
    tay

    ;; Each of the 256 bytes.
    ;; Also: CB10 (D4040)
    NextByte:
    sta (Temporary),y
    iny
    bne NextByte
    rts
.endproc

;; Points <BufferPointer> at the start of the channel's side-sector buffer and reads the side sector's own number from
;; it (its byte 2).
;; In: Channel = the channel
;; Out: A = the number of the side sector in the buffer, BufferPointer = the buffer's start, X = the buffer, Y = 2
;; Also: SSSET (D4040)
.proc GetSideSectorNumber
    lda #0
    jsr PointAtSideSector
    ldy #2
    lda (BufferPointer),y
    rts
.endproc

;; Points <BufferPointer> at byte A of the channel's side-sector buffer.
;; In: A = the offset, Channel = the channel
;; Out: BufferPointer = the buffer's start plus A, X = the buffer's number
;; Keeps: Y
;; Also: SSDIR (D4040)
.proc PointAtSideSector
    sta BufferPointer
    ldx Channel
    lda ChannelSideSector,x
    tax
    lda BufferPages,x
    sta BufferPointer + 1
    rts
.endproc

;; Points <BufferPointer>, and the side-sector buffer's own pointer (<BufferPositions>), at byte A of the buffer.
;; In: A = the offset, Channel = the channel
;; Out: BufferPointer = the buffer's start plus A, BufferPositions = the same, the buffer's pointer, A = the offset, X =
;;   twice the buffer's number
;; Keeps: Y
;; Also: SETSSP (D4040)
.proc SetSideSectorPointer
    pha
    jsr PointAtSideSector
    pha
    txa
    asl a
    tax
    pla
    sta BufferPositions + 1,x
    pla
    sta BufferPositions,x
    rts
.endproc

;; Puts the side sector <SideSectorNumber> in its buffer, reading it if it exists and is not there, and points at entry
;; <SideSectorIndex>. Past the file's end it points at the file's last entry instead (<SeekEnd>).
;; In: SideSectorNumber, SideSectorIndex = the side sector and the entry wanted, Channel = the channel
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67, <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>, when the side sectors' links do not make sense (<SeekEnd>); any a
;;   job's error gives
;; Also: SSPOS (D4040)
.proc PositionSideSector
    jsr TestSideSector
    bmi OutOfRange
    bvc InRange
    ldx Channel
    lda ChannelSideSector,x
    jsr ReadLinkedSideSector
    jsr TestSideSector
    bpl InRange

    ;; Past the end: points at the last entry (<SeekEnd>), overflow set.
    ;; Also: SSP10 (D4040)
    OutOfRange:
    jsr SeekEnd
    bit BitOverflow
    rts

    ;; In the file: the pointer at <SideSectorIndex>, overflow clear.
    ;; Also: SSP20 (D4040)
    InRange:
    lda SideSectorIndex
    jsr SetSideSectorPointer
    bit BitNeither
    rts
.endproc

;; Reads a side sector into buffer A and waits. Its track and sector are at (<BufferPointer>),Y, and it is on the drive
;; of the channel in X.
;; In: A = the buffer's number, X = the channel, BufferPointer = the table of blocks, Y = the offset in it of the side
;;   sector's track and sector
;; Out: JobNumber = the buffer, X = the same, DriveNumber = the channel's drive, Track = the side sector's track, Sector
;;   = its sector
;; Errors: <Jobs::Start>'s error 66; any a job's error gives
;; Also: IBRD (D4040)
.proc ReadLinkedSideSector
    sta JobNumber
    lda #JOB_READ
    bne StartJob

    ;; Not reached: would write buffer A to the side sector's block the same way.
    ;; Also: IBWT (D4040)
    WriteJob:
    sta JobNumber
    lda #JOB_WRITE

    ;; The command, with the drive from the channel's file type, into <JobCommand>, and the track and sector into the
    ;; buffer's header; then <Jobs::Queue::Repeat> starts the job and waits.
    ;; Also: IBOP (D4040)
    StartJob:
    pha
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    pla
    ora DriveNumber
    sta JobCommand
    lda (BufferPointer),y
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    lda JobNumber
    jsr Jobs::SetHeader::ForBuffer
    ldx JobNumber
    jmp Jobs::Queue::Repeat
.endproc

;; Gets the side-sector buffer's pointer, with <BufferPointer> there (<Files::GetPointer::OfBuffer>).
;; In: Channel = the channel
;; Out: A = the pointer's low byte, BufferPointer = its place, X = twice the buffer's number
;; Keeps: Y
;; Also: GSSPNT (D4040)
.proc GetSideSectorPointer
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::GetPointer::OfBuffer
.endproc

;; Counts a relative file's blocks: the body of the loop adds <POINTERS_PER_SIDE_SECTOR> for each full side sector.
;; Callers enter after it, at Start.
;; In: X = the number of full side sectors, Temporary1 = the count so far, Temporary2 = its high byte, Temporary3 =
;;   twice the entries of the last side sector, Temporary4 = the side sectors' own blocks
;; Out: Temporary1 = the count, Temporary2 = its high byte
;; Entry:
;;   Start = adds 120 for each of X side sectors, half of <Temporary3> (the entries) and <Temporary4> (the side
;;     sectors' blocks): a file's block count. Falls into <AddToCount>. (<Files::CloseChannel> enters here, as do
;;     the relative files' routines.)
;; Also: SCAL1 (D4040)
.proc CountBlocks
    lda #POINTERS_PER_SIDE_SECTOR
    jsr AddToCount

    ;; Where callers enter: counts X down, adding 120 for each, then the entries and the side sectors' blocks.
    ;; Also: SSCALC (D4040)
    Start:
    dex
    bpl CountBlocks
    lda Temporary3
    lsr a
    jsr AddToCount
    lda Temporary4
    ; Falls into AddToCount.
.endproc

;; Adds A to the two-byte count in <Temporary1> and <Temporary2>.
;; In: A = the amount
;; Out: Temporary1 = the count plus A, Temporary2 = its high byte
;; Keeps: X, Y
;; Also: ADDT12 (D4040)
.proc AddToCount
    clc
    adc Temporary1
    sta Temporary1
    bcc Done
    inc Temporary2

    ;; Returns.
    ;; Also: ADDRTS (D4040)
    Done:
    rts
.endproc

;; Tests whether entry <SideSectorIndex> of side sector <SideSectorNumber> is in the buffer and used.
;;
;; The three exits are: negative and overflow clear, the entry is in the buffer and used; negative clear and overflow
;; set, that side sector exists but is not in the buffer; negative set, past the end, with overflow clear when the side
;; sector is in the buffer and set when there is no such side sector.
;; In: SideSectorNumber, SideSectorIndex = the entry, Channel = the channel
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector is not in the buffer
;; Also: SSTEST (D4040)
.proc TestSideSector
    jsr GetSideSectorNumber
    cmp SideSectorNumber
    bne NotLoaded
    ldy SideSectorIndex
    lda (BufferPointer),y
    beq PastEnd
    bit BitNeither
    rts

    ;; In the buffer, but the entry is empty: past the end.
    ;; Also: ST10 (D4040)
    PastEnd:
    bit BitNegative
    rts

    ;; Another side sector: looks for its block in the buffer's table of side sectors, from byte 4. Leaves
    ;; <BufferPointer> at the table and Y = twice the number, ready for <ReadLinkedSideSector>.
    ;; Also: ST20 (D4040)
    NotLoaded:
    lda SideSectorNumber
    cmp #SIDE_SECTOR_COUNT
    bcs NoSuchSideSector
    asl a
    tay
    lda #4
    sta BufferPointer
    lda (BufferPointer),y
    bne Exists

    ;; The number is 6 or more, or the table has no block for it: past the end.
    ;; Also: ST30 (D4040)
    NoSuchSideSector:
    bit BitBoth
    rts

    ;; It exists, but is not in the buffer.
    ;; Also: ST40 (D4040)
    Exists:
    bit BitOverflow
    rts
.endproc

.endscope

; The channel's active buffer.
.scope Files continued

;; Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its top bit is clear, else
;; <ChannelSecondBuffer>'s, with the dirty bit taken off.
;;
;; A buffer's byte holds its number in bits 0 to 3, bit 6 set when it is dirty (changed since it was read) and bit 7
;; set while it is the inactive one; $FF is no buffer.
;; In: Channel = the channel
;; Out: A = the buffer's number, negative = set if it has none, X = the channel
;; Keeps: Y
;; Also: GETACT (D4040)
.proc GetActiveBuffer
    ldx Channel
    lda ChannelBuffer,x
    bpl StripDirty
    lda ChannelSecondBuffer,x

    ;; Takes the dirty bit off.
    ;; Also: GA1 (D4040)
    StripDirty:
    and #$FF - BUFFER_DIRTY
    rts
.endproc

;; As <GetActiveBuffer>, and notes where the buffer's byte is, for writing it back, and its dirty bit.
;; In: Channel = the channel
;; Out: A = the buffer's number, ActiveBufferSlot = the index of its byte from <ChannelBuffer> (the channel, or the
;;   channel plus 8 for <ChannelSecondBuffer>), Temporary1 = the byte, negative = its bit 7, overflow = its bit 6, the
;;   dirty bit, X = the channel
;; Keeps: Y
;; Also: GAFLGS (D4040)
.proc GetActiveBufferState
    ldx Channel

    ;; The channel's first buffer, or its second when the first is inactive.
    ;; Also: GA2 (D4040)
    ForChannel:
    stx ActiveBufferSlot
    lda ChannelBuffer,x
    bpl TestFlags
    txa
    clc
    adc #CHANNEL_COUNT
    sta ActiveBufferSlot
    lda ChannelSecondBuffer,x

    ;; The buffer's number, with negative and overflow from the byte's top bits.
    ;; Also: GA3 (D4040)
    TestFlags:
    sta Temporary1
    and #$1F
    bit Temporary1
    rts
.endproc

.endscope
