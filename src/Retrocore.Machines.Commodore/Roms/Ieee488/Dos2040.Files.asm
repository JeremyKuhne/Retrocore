; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: CHANNELS, BUFFERS AND THE JOB QUEUE ($E7E3-$EF27)
;
; The channels and their buffers, the bytes a channel takes from the bus and readies for it, the job queue the DOS
; shares with the controller, the I command and a drive's initialization, opening and closing a file's channel,
; writing the BAM, a new directory block, the buffers' pointers and pages, freeing a block in the BAM, and the drives'
; LEDs.
;
; A channel (0-7; 6 and 7 are the command and error channels) has one buffer or two, in <ChannelBuffer> and
; <ChannelSecondBuffer>; a file is read and written through two, one being filled or emptied while the controller reads
; or writes the other. DOS 1.2 has no relative files, so these routines know three kinds of channel: a sequential or
; program file's, read or written a block at a time; a direct channel's ("#"), whose buffer the block commands fill;
; and the error channel's. Each channel table here has two bytes a channel, indexed by twice the channel, where
; DOS 2.0's have one.

; Double buffering, and the bytes a channel receives.
.scope Files continued

;; Makes the current channel's other buffer the active one, and waits for that buffer's job.
;;
;; A channel's two buffers (<ChannelBuffer> and <ChannelSecondBuffer>) have bit 7 set on the one that is not active, so
;; flipping bit 7 of both swaps them. A file read or written block by block has the controller read the next block, or
;; write the last, in one buffer while the other is used. The channel must have two buffers: with one, the flip would
;; turn <ChannelSecondBuffer>'s $FF, no buffer, into $7F.
;;
;; Each flip is followed by a BMI to the very next instruction, which does nothing either way.
;; In: Channel = the channel
;; Out: A = the job's result (0, or <Controller::RESULT_OK>), X = the buffer, carry = clear
;; Errors: the job's error, 20 to 29, through <Jobs::Wait>
;; Keeps: Y
.proc SwapBuffers
    lda Channel
    asl a
    tax
    lda ChannelBuffer,x
    eor #$80
    sta ChannelBuffer,x
    bmi FlipSecond                  ; to the next instruction either way

    FlipSecond:
    lda ChannelSecondBuffer,x
    eor #$80
    sta ChannelSecondBuffer,x
    bmi WaitForActive               ; to the next instruction either way

    ; Waits for the buffer that is now active.
    WaitForActive:
    jsr GetActiveBuffer
    tax
    jmp Jobs::Wait
.endproc

;; Takes the byte the bus has received for the current secondary address, from <Ieee::Listen>, with interrupts off.
;;
;; The bytes of secondary address 15, the command channel, and those that follow an OPEN (whose secondary command, $Fn,
;; has bit 7 set), go into the command buffer: an OPEN's bytes are the file's name. The command buffer takes bytes until
;; its pointer reaches <COMMAND_LENGTH_MAX> + 1 and drops the rest. Other bytes go into the channel's file: a direct
;; channel's buffer, or a sequential or program file through <WriteByte>.
;;
;; With the last byte (<MoreBytes> 0, the byte sent with EOI), a command for secondary address 15 is left for the idle
;; loop (<CommandWaiting>), but an OPEN's name is opened at once (<Open>), still inside <Ieee::Listen>. DOS 2.0 leaves
;; both to the idle loop.
;; In: DataByte = the byte, SecondaryCommand = the secondary command as the bus received it, MoreBytes = 0 for the last
;;   byte, Channel = the secondary address's write channel, as <FindWriteChannel> found it
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte> when the channel has no buffer; <WriteByte>'s errors;
;;   <Open>'s errors
.proc AcceptByte
    lda SecondaryCommand
    and #$8F                        ; bit 7, an OPEN's or CLOSE's, and the secondary address
    cmp #COMMAND_SECONDARY
    bcs ToCommand

    ; A file's byte: a direct channel's into its buffer, others through WriteByte.
    ldx Channel
    lda ChannelFileType,x
    eor #TYPE_DIRECT + TYPE_DIRECT
    beq Direct
    lda DataByte
    jmp WriteByte

    ; A direct channel: stored, and the byte at the new place readied for the bus (NextByte::RandomAtPointer).
    Direct:
    lda DataByte
    jsr PutByte
    ldy Channel
    jmp NextByte::RandomAtPointer

    ; Into the command buffer, unless it is full.
    ToCommand:
    lda #COMMAND_CHANNEL
    sta Channel
    jsr GetPointer
    cmp #COMMAND_LENGTH_MAX + 1
    beq CheckEnd
    lda DataByte
    jsr PutByte

    ; More bytes to come while MoreBytes is not 0.
    CheckEnd:
    lda MoreBytes
    beq LastByte
    rts

    ; The last byte: an OPEN's name is opened now.
    LastByte:
    lda SecondaryCommand
    bpl CommandReady
    jmp Open

    ; A command, for the idle loop to run.
    CommandReady:
    inc CommandWaiting
    rts
.endproc

.endscope

; Waiting for a job, and its header.
.scope Jobs continued

;; The tries <Run> gives a job, and the count <Files::WriteFileBlock> gives <Poll>.
TRIES = 10

;; Tests job X once, queueing it again if it failed and has tries left.
;;
;; A job's byte in <JobQueue> has bit 7 set while the controller works on it, and then holds its result: 1
;; (<Controller::RESULT_OK>) for success, 2 and up for an error. A 0, a buffer with no job (<Files::GetBuffer> clears
;; its byte), counts as done too: <Files::SetDriveOfBuffers> relies on that, and on 1, when it puts the drive in a new
;; second buffer's byte. A failed job is queued again, as its last job (<LastJobs>), until its count in <ErrorCounts>
;; goes below 0: <Files::WriteFileBlock> sets 10, so 11 tries in all. DOS 2.0 then bumps the head and tries again; DOS
;; 1.2 reports the error.
;; In: X = the job
;; Out: carry = set while the job is still running, or queued again; clear when it is done, with A = 0 or
;;   <Controller::RESULT_OK> and zero = set
;; Errors: the job's error, 20 to 29, reported through <Errors::JobError>, which does not return
;; Keeps: X, Y
.proc Poll
    lda JobQueue,x
    bmi Busy
    beq Finished
    cmp #Controller::RESULT_OK
    beq Finished
    dec ErrorCounts,x
    bpl Again
    jmp Errors::JobError

    ; Queues the job again, as it was.
    Again:
    lda LastJobs,x
    sta JobQueue,x

    ; Carry set: still running.
    Busy:
    sec
    rts

    ; Carry clear: done.
    Finished:
    clc
    rts
.endproc

;; Waits for job X to finish, through <Poll>.
;; In: X = the job
;; Out: A = 0, or <Controller::RESULT_OK>, zero = set, carry = clear
;; Errors: the job's error, 20 to 29, through <Errors::JobError>
;; Keeps: X, Y
.proc Wait
    jsr Poll
    bcs Wait
    rts
.endproc

;; Waits for the jobs of buffers 14 down to 0, every buffer's. Nothing calls it.
;; Out: X = $FF
;; Errors: a job's error, 20 to 29, through <Errors::JobError>
;; Keeps: Y
.proc WaitAll
    ldx #BAM_BUFFER + 1
    Next:
    jsr Wait
    dex
    bpl Next
    rts
.endproc

;; Sets the active buffer's job header: the track and sector, and the disk ID the current drive's disk was read with.
;;
;; Each job has <JOB_HEADER_SIZE> bytes in <JobHeaders>, a <Controller::Header>: the two ID bytes, the track and the
;; sector, and four the controller uses. The controller checks the ID against the sector headers it reads, so a disk
;; changed since it was initialized is noticed (29, DISK ID MISMATCH). The job's track for the head, in <JobTracks>, is
;; set when the job is started (<Files::WriteFileBlock>, <WriteTrackSector>).
;; In: Channel = the channel, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: X = twice the drive, Y = the job's offset in <JobHeaders>
;; Entry:
;;   ForBuffer = the same for the job of buffer A (<WriteTrackSector> and the block commands enter here)
.proc SetHeader
    jsr Files::GetActiveBuffer

    ; The header of buffer A's job, JOB_HEADER_SIZE bytes a job. The TAX does nothing: X is set again before it is read.
    ForBuffer:
    tax
    asl a
    asl a
    asl a
    tay
    lda Track
    sta JobHeaders + Controller::Header::TRACK,y
    lda Sector
    sta JobHeaders + Controller::Header::SECTOR,y

    ; The drive's disk ID, two bytes a drive.
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta JobHeaders + Controller::Header::ID,y
    lda DiskId + 1,x
    sta JobHeaders + Controller::Header::ID + 1,y
    rts

    ; TEMPORARY, until the lead renames the uses in Dos2040.DiskCommands.asm: the old name of ForBuffer.
    L_E86B = ForBuffer  ; retrocore: ignore=address-name -- temporary
.endproc

.endscope

; Putting a byte in a buffer, and the active buffer.
.scope Files continued

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, through <Commands::Fail>, when the channel has no active buffer
;; Keeps: Y
.proc PutByte
    pha
    jsr GetActiveBuffer
    bpl IntoBuffer
    pla
    lda #ERROR_FILE_NOT_OPEN
    jmp Commands::Fail

    ; Stores the byte on the stack into buffer A, through its pointer in BufferPositions.
    IntoBuffer:
    asl a
    tax
    pla
    sta (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

;; Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its bit 7 is clear, else
;; <ChannelSecondBuffer>'s.
;;
;; A buffer's byte holds its number, 0 to 16, with bit 7 set while it is the inactive one; $FF is no buffer. DOS 1.2 has
;; no dirty bit (DOS 2.0's bit 6), and its tables are indexed by twice the channel.
;; In: Channel = the channel
;; Out: A = the buffer's number, negative = set if the channel has none, X = twice the channel
;; Keeps: Y
.proc GetActiveBuffer
    lda Channel
    asl a
    tax
    lda ChannelBuffer,x
    bpl Done
    lda ChannelSecondBuffer,x
    Done:
    rts
.endproc

.endscope

; The initialize command.
.scope Commands continued

;; The I command: initializes the drive given or, with none given, the last drive used and then the other. It ends the
;; command with 00, OK.
;; Errors: a job's error, 20 to 29, when a disk can't be read (<Bam::InitializeDrive>)
.proc Initialize
    jsr ParseDriveOnly
    jsr Bam::InitializeDrive
    lda Structure
    bpl Done

    ; No drive given (ParseDriveOnly left Structure negative): the other drive too, with its LED.
    jsr Directory::ToggleDrive
    jsr Bam::TurnOnActivityLed
    jsr Bam::InitializeDrive
    jsr Directory::ToggleDrive

    Done:
    jmp Finish
.endproc

.endscope

; Reading a drive's disk ID and BAM.
.scope Bam continued

;; Initializes the current drive: frees its channels, bumps its head to track 1, seeks track 18 to read the disk's ID,
;; reads the BAM, track 18, sector 0, into the drive's BAM buffer, and keeps the ID in <DiskId>, so that later jobs'
;; headers carry it.
;;
;; The jobs run on the drive's BAM buffer, <BAM_BUFFER> plus the drive (13 or 14, at <Drive0Bam> and <Drive1Bam>),
;; through <Jobs::Run>. The seek finds the first sector header on track 18 and leaves its ID and track in the job's
;; header; the read then takes sector 0 with them. Unlike DOS 2.0's, it bumps the head every time.
;; In: DriveNumber = the drive
;; Out: JobNumber = the drive's BAM buffer, Y = its job's offset in <JobHeaders>, X = twice the drive
;; Errors: a job's error, 20 to 29, through <Jobs::Run>
.proc InitializeDrive
    jsr Files::FreeDriveChannels

    ; The bump, its job's track 1.
    lda DriveNumber
    clc
    adc #BAM_BUFFER
    sta JobNumber
    tax
    lda #1
    sta JobTracks,x
    lda DriveNumber
    ora #JOB_BUMP
    jsr Jobs::Run

    ; The seek to track 18, which reads a header there into the job's.
    lda #Directory::DIRECTORY_TRACK
    ldx JobNumber
    sta JobTracks,x
    lda DriveNumber
    ora #JOB_SEEK
    jsr Jobs::Run

    ; The header's sector set to 0, and the BAM read.
    lda JobNumber
    tax
    asl a
    asl a
    asl a
    tay
    lda #0
    sta JobHeaders + Controller::Header::SECTOR,y
    lda DriveNumber
    ora #JOB_READ
    jsr Jobs::Run

    ; The ID the seek found, kept for the drive.
    lda DriveNumber
    asl a
    tax
    lda JobHeaders + Controller::Header::ID,y
    sta DiskId,x
    lda JobHeaders + Controller::Header::ID + 1,y
    sta DiskId + 1,x
    rts
.endproc

.endscope

; Running a job to its end.
.scope Jobs continued

;; Runs job A on buffer X and waits for it, trying it up to <TRIES> times.
;;
;; The job's track, in <JobTracks>, must be 1 to 35: any other is reported as error 20 (<ERROR_TRACK_OFF_DISK>), with
;; that track and the header's sector, and the job is not run. The header in <JobHeaders> is the caller's to set.
;; Unlike <Poll>, which <Wait> uses, it waits on the queue itself.
;; In: A = the job code, with the drive in bit 0, X = the buffer
;; Out: A = <Controller::RESULT_OK>, zero = set, carry = set, JobCommand = the job code
;; Errors: the job's error, 20 to 29, through <Errors::JobError> once the tries have run out; error 20 for a track
;;   outside 1 to 35, through <Errors::Abort>; neither returns
;; Keeps: X, Y
;; Entry:
;;   WithCommand = runs the job code in <JobCommand> (<WriteTrackSector> enters here)
;;   IllegalTrack = reports track A as illegal for buffer X (<Files::WriteFileBlock> enters here)
.proc Run
    sta JobCommand

    ; The tries, and the track checked.
    WithCommand:
    lda #TRIES
    sta ErrorCounts,x
    lda JobTracks,x
    beq IllegalTrack
    cmp #TRACK_LIMIT
    bcs IllegalTrack

    ; Queues the job, and keeps it as the buffer's last.
    Queue:
    lda JobCommand
    sta JobQueue,x
    sta LastJobs,x

    ; Waits while bit 7 says the controller has it; a failure is queued again while tries are left.
    WaitForResult:
    lda JobQueue,x
    bmi WaitForResult
    cmp #Controller::RESULT_OK
    beq Done
    dec ErrorCounts,x
    bne Queue
    jmp Errors::JobError

    Done:
    rts

    ; The bad track and the header's sector, for the message.
    IllegalTrack:
    sta Track
    txa
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + Controller::Header::SECTOR,x
    sta Sector
    lda #ERROR_TRACK_OFF_DISK
    jmp Errors::Abort
.endproc

.endscope

; Reading and writing a file's blocks, and the channels a secondary address reads and writes.
.scope Files continued

;; Reads a file's block into the active buffer and, when the file goes on, starts the read of its next block into the
;; channel's other buffer, which <SwapBuffers> later makes active.
;;
;; The first call to <GetActiveBuffer> is wasted: <Jobs::SetHeader> makes it again.
;; In: Channel = the channel, with two buffers, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: Track = the link's track (0 for the file's last block), Sector = its sector (the last byte's place in the last
;;   block), the active buffer's pointer = 2, past the link
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
.proc StartDoubleRead
    jsr GetActiveBuffer
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr Jobs::Wait

    ; The link, the block's first two bytes.
    jsr GetByte
    sta Track
    jsr GetByte
    sta Sector
    lda Track
    bne ReadNext
    rts

    ; The file goes on: the next block's read started in the other buffer, and this one made active again.
    ReadNext:
    jsr SwapBuffers
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jmp SwapBuffers
.endproc

;; Starts a read job on the active buffer, without waiting for it, as <WriteFileBlock> starts a write.
;; In: Channel = the channel, the active buffer's header = the block
;; Out: A, X = the buffer, Y = its job's offset in <JobHeaders>
;; Errors: error 20 for a track outside 1 to 35 (<Jobs::Run::IllegalTrack>)
.proc ReadFileBlock
    lda #JOB_READ
    bne WriteFileBlock::Start       ; always
.endproc

;; Starts a write job on the active buffer, without waiting for it: <Jobs::Poll> or <Jobs::Wait> collects it. Its
;; header, the track and sector, is the caller's to set already (<Jobs::SetHeader>).
;;
;; The job's track goes into <JobTracks>, its tries (<Jobs::TRIES>) into <Jobs::ErrorCounts>, and the job to the drive
;; of the buffer's last job (bit 0 of <LastJobs>, which <SetDriveOfBuffers> set when the channel was opened). The
;; buffer's pointer is zeroed, and the channel's block count (<ChannelBlocks>) goes up, for reads as for writes: for a
;; file written it becomes the file's size in its directory entry (<Directory::CloseEntry>).
;; In: Channel = the channel, the active buffer's header = the block
;; Out: A, X = the buffer, Y = its job's offset in <JobHeaders>
;; Errors: error 20 for a track outside 1 to 35 (<Jobs::Run::IllegalTrack>)
;; Entry:
;;   Start = starts the job code in A on the active buffer, with the same effects (<ReadFileBlock> enters here)
.proc WriteFileBlock
    lda #JOB_WRITE

    ; The job's header, and its track checked.
    Start:
    sta JobCommand
    jsr GetActiveBuffer
    tax
    asl a
    asl a
    asl a
    tay
    lda JobHeaders + Controller::Header::TRACK,y
    beq Jobs::Run::IllegalTrack
    cmp #TRACK_LIMIT
    bcs Jobs::Run::IllegalTrack

    ; The job queued, on the drive of the buffer's last job.
    sta JobTracks,x
    lda #Jobs::TRIES
    sta Jobs::ErrorCounts,x
    lda LastJobs,x
    and #JOB_DRIVE
    ora JobCommand
    sta LastJobs,x
    sta JobQueue,x

    ; The buffer's pointer to 0.
    txa
    pha
    asl a
    tax
    lda #0
    sta BufferPositions,x

    ; One more block for the channel.
    lda Channel
    asl a
    tax
    inc ChannelBlocks,x
    bne Counted
    inc ChannelBlocksHigh,x
    Counted:
    pla
    tax
    rts
.endproc

;; Finds the channel a secondary address writes, as <FindReadChannel> finds the one it reads.
;; In: SecondaryAddress = the secondary address
;; Out: A, X, Channel = the channel, or $FF when the address has none, carry = set when it has none
;; Keeps: Y
.proc FindWriteChannel
    sec
    bcs FindReadChannel::ByCarry    ; always
.endproc

;; Finds the channel a secondary address reads: its number goes into <Channel>.
;;
;; Each secondary address, 0 to 16, has two entries in <SecondaryChannels>: the channel it reads, then the channel it
;; writes, $FF for none. Secondary address 15 reads the error channel and writes the command channel, and a direct
;; channel is in both of its address's entries. An address above 16, as the 32 a LISTEN or TALK sets until a secondary
;; address comes, is taken modulo 16, so 32 is 0's.
;; In: SecondaryAddress = the secondary address
;; Out: A, X, Channel = the channel, or $FF when the address has none, carry = set when it has none
;; Keeps: Y
;; Entry:
;;   ByCarry = the channel it writes with carry set, reads with carry clear (<FindWriteChannel> enters here)
.proc FindReadChannel
    clc

    ; The entry: twice the address, plus 1 to write.
    ByCarry:
    php
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc InRange
    and #$0F
    InRange:
    asl a
    plp
    adc #0
    tax
    lda SecondaryChannels,x
    sta Channel
    tax
    cmp #$FF
    beq None
    rts

    None:
    sec
    rts
.endproc

;; Gets the indexes the byte routines use: the active buffer's place in <BufferPositions>, and the channel.
;; In: Channel = the channel
;; Out: A, X = twice the active buffer's number, Y = the channel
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
.proc GetByte
    jsr BufferIndexes
    lda a:ChannelLastByte,y
    beq NotLastBlock

    ; The last block: after its last byte, the pointer to $FF, which the INC takes to 0.
    lda (BufferPositions,x)
    pha
    lda BufferPositions,x
    cmp a:ChannelLastByte,y
    bne Next
    lda #$FF
    sta BufferPositions,x
    Next:
    pla
    inc BufferPositions,x
    rts

    ; Not the last block: the byte, and the pointer on.
    NotLastBlock:
    lda (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

;; Reads a sequential or program file's next byte.
;;
;; At a buffer's end, the other buffer, which holds the next block, becomes the active one, and the read of the block
;; after it is started in the buffer just emptied. With the file's last byte, the channel is marked to send it with EOI
;; (<CHANNEL_TALK_LAST>).
;; In: Channel = the channel, with two buffers
;; Out: A = the byte
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
.proc ReadByte
    jsr GetByte
    bne Done

    ; The buffer's end: in the last block, the file's last byte, to send with EOI.
    sta DataByte
    lda a:ChannelLastByte,y
    beq NextBlock
    lda #CHANNEL_TALK_LAST
    sta a:ChannelStatus,y
    lda DataByte
    rts

    ; The other buffer, with the next block, made active; its link read.
    NextBlock:
    jsr SwapBuffers
    jsr GetByte
    cmp #0
    beq LastBlock
    sta Track
    jsr GetByte
    sta Sector

    ; The block after it, read into the buffer just emptied.
    jsr SwapBuffers
    jsr SetDriveFromBuffer
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr SwapBuffers
    lda DataByte
    Done:
    rts

    ; The new block is the last: its link's second byte is its last byte's place.
    LastBlock:
    jsr GetByte
    ldy Channel
    sta a:ChannelLastByte,y
    lda DataByte
    rts
.endproc

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated and linked, the full buffer
;; is started writing, and the channel goes on in its other buffer, its header the new block and its pointer 2.
;; In: A = the byte, Channel = the channel, with two buffers
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte>; error 72, <ERROR_DISK_FULL>, when no block is free, or 71,
;;   <ERROR_DIRECTORY>, for a bad BAM (<Bam::AllocateNext>); a job's error, 20 to 29; error 20 for a track outside 1 to
;;   35 (<Jobs::Run>)
.proc WriteByte
    jsr PutByte
    beq NextBlock
    rts

    ; The buffer is full: the next block allocated on its drive, and put in the link.
    NextBlock:
    jsr SetDriveFromBuffer
    jsr Bam::AllocateNext
    lda Track
    jsr PutByte
    lda Sector
    jsr PutByte

    ; The full buffer written, its pointer 2 ready for when it is active again, and the other buffer's header set.
    jsr WriteFileBlock
    lda #2
    jsr SetPointer
    jsr SwapBuffers
    jmp Jobs::SetHeader
.endproc

;; Moves the active buffer's pointer on, and <BufferPointer> with it.
;; In: A = the amount, Channel = the channel
;; Out: A = the new pointer, X = twice the buffer's number, BufferPointer = the new place
;; Uses: Temporary
;; Keeps: Y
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
.proc SetDriveFromBuffer
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #JOB_DRIVE
    sta DriveNumber
    rts
.endproc

;; Opens a read channel with two buffers on the file whose first block is <Track> and <Sector>, reads its first block
;; and starts the read of its second, and readies its first byte for the bus.
;;
;; The channel's type is set to sequential on drive 0 (<TYPE_SEQUENTIAL>, doubled); callers opening another type, or
;; on drive 1, set it again.
;; In: SecondaryAddress = the secondary address, Track = the first block's track, Sector = its sector, DriveNumber = the
;;   drive
;; Out: Channel = the channel, ChannelByte = the file's first byte
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; a job's error, 20 to 29; error 20 for a
;;   track outside 1 to 35 (<Jobs::Run>)
.proc OpenReadChannel
    lda #2
    jsr GetReadChannel
    jsr SetDriveOfBuffers
    jsr StartDoubleRead

    ; Ready to talk; a file of one block has its last byte's place now.
    ldx Channel
    lda #CHANNEL_TALK
    sta ChannelStatus,x
    lda #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
    sta ChannelFileType,x
    lda Track
    bne ReadFirst
    lda Sector
    sta ChannelLastByte,x

    ; The first byte, for the bus.
    ReadFirst:
    jsr ReadByte
    ldx Channel
    sta ChannelByte,x
    rts
.endproc

;; Readies a new channel's two buffers for a file: each buffer's last job is the drive (so <WriteFileBlock> starts its
;; jobs on that drive), the second is marked inactive, both pointers are 2, past the link, and the channel's block count
;; and last byte's place are 0.
;;
;; The second buffer's job byte is set to the drive too, 0 or 1, which <Jobs::Poll> takes as done, so the first
;; <SwapBuffers> to it does not wait.
;; In: Channel = the channel, with two buffers, DriveNumber = the drive
;; Out: X = the channel, A = 0
.proc SetDriveOfBuffers
    lda Channel
    asl a
    tax

    ; The drive into both buffers' last jobs, and the second's job byte.
    lda DriveNumber
    ldy ChannelBuffer,x
    sta LastJobs,y
    ldy ChannelSecondBuffer,x
    sta LastJobs,y
    sta JobQueue,y

    ; The first buffer's pointer 2; the second inactive, its pointer 2.
    lda ChannelBuffer,x
    asl a
    tay
    lda #2
    sta a:BufferPositions,y
    lda ChannelSecondBuffer,x
    ora #$80
    sta ChannelSecondBuffer,x
    asl a
    tay
    lda #2
    sta a:BufferPositions,y

    ; No blocks yet, and no last byte known.
    lda #0
    sta ChannelBlocks,x
    sta ChannelBlocksHigh,x
    ldx Channel
    lda #0
    sta ChannelLastByte,x
    rts
.endproc

;; Opens a write channel with two buffers for a new file, on the first free block (<Bam::AllocateFirst>), which becomes
;; the active buffer's header.
;;
;; The block is allocated before the channel: a NO CHANNEL then leaves it marked used in the BAM in RAM. The channel's
;; type is set to sequential on drive 0, as by <OpenReadChannel>.
;; In: SecondaryAddress = the secondary address, DriveNumber = the drive
;; Out: Channel = the channel, Track = the first block's track, Sector = its sector
;; Errors: error 72, <ERROR_DISK_FULL>, when no block is free, or 71, <ERROR_DIRECTORY>, for a bad BAM; error 70,
;;   <ERROR_NO_CHANNEL>, when no channel or buffer is free
.proc OpenWriteChannel
    jsr Bam::AllocateFirst
    lda #2
    jsr GetWriteChannel
    ldx Channel
    lda #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
    sta ChannelFileType,x
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    jsr SetDriveOfBuffers
    jmp Jobs::SetHeader
.endproc

;; Allocates a write channel with A buffers for the current secondary address, freeing the one it had first.
;; In: A = the buffers, 1 or 2, SecondaryAddress = the secondary address
;; Out: Channel = the channel
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free
.proc GetWriteChannel
    sta Temporary
    jsr FindWriteChannel
    bcs NoneYet
    jsr FreeWriteChannel
    NoneYet:
    sec
    bcs GetReadChannel::Allocate    ; always
.endproc

;; Allocates a read channel with A buffers for the current secondary address, freeing the one it had first.
;;
;; The channel's buffers go into <ChannelBuffer> and, with two, <ChannelSecondBuffer>, both active as taken:
;; <SetDriveOfBuffers> marks the second inactive. When a buffer can't be had, those taken are given back and the
;; command fails.
;; In: A = the buffers, 1 or 2, SecondaryAddress = the secondary address
;; Out: Channel = the channel, Temporary = $FF
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free
;; Entry:
;;   Allocate = a new channel, the read channel with carry clear, the write channel with carry set
;;     (<GetWriteChannel> enters here)
;;   ForChannel = the buffers in <Temporary> for channel A (<GetMessageBuffers> enters here)
.proc GetReadChannel
    sta Temporary
    jsr FindReadChannel
    bcs NoneYet
    jsr FreeReadChannel
    NoneYet:
    clc

    ; A free channel, put in the address's entry: twice the address, plus 1 to write.
    Allocate:
    php
    jsr AllocateChannel
    sta Channel
    lda SecondaryAddress
    asl a
    plp
    adc #0
    tax
    lda Channel
    sta SecondaryChannels,x

    ; No buffers yet.
    ForChannel:
    asl a
    tay
    lda #$FF
    sta a:ChannelBuffer,y
    sta a:ChannelSecondBuffer,y

    ; Each buffer, the first into ChannelBuffer and the second into the byte after it, ChannelSecondBuffer.
    NextBuffer:
    dec Temporary
    bmi Done
    jsr GetBuffer
    bpl TakeBuffer
    jsr ReleaseBuffers
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail
    TakeBuffer:
    sta a:ChannelBuffer,y
    iny
    bne NextBuffer                  ; always
    Done:
    rts
.endproc

;; Frees both of the current secondary address's channels, the one it reads and the one it writes, with their buffers.
;; Secondary address 15's, the command and error channels, are never freed.
;; In: SecondaryAddress = the secondary address
.proc FreeChannel
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    bne FreeBoth
    rts
    FreeBoth:
    jsr FreeReadChannel
    jmp FreeWriteChannel
.endproc

;; Frees the channel in entry X of <SecondaryChannels>, if it has one: the entry becomes $FF, the channel's buffers are
;; freed (<ReleaseBuffers>), and its bit in <FreeChannels> is set.
;;
;; A direct channel is in both of its address's entries, so <FreeChannel> frees it twice, which does no harm.
;; In: X = the entry
;; Out: Channel = the channel freed, unchanged if none
;; Entry:
;;   Done = returns (<ReleaseBuffers> branches here for its RTS)
.proc FreeChannelEntry
    lda SecondaryChannels,x
    cmp #$FF
    beq Done
    sta Channel
    lda #$FF
    sta SecondaryChannels,x
    jsr ReleaseBuffers

    ; The channel's bit, 1 shifted left by its number, set in FreeChannels.
    ldx Channel
    lda #1
    Shift:
    dex
    bmi SetFree
    asl a
    bne Shift                       ; always: the channel is below 8
    SetFree:
    ora FreeChannels
    sta FreeChannels
    Done:
    rts
.endproc

;; Frees the current secondary address's read channel (<FreeChannelEntry>).
;; In: SecondaryAddress = the secondary address
.proc FreeReadChannel
    lda SecondaryAddress
    asl a
    tax
    jmp FreeChannelEntry
.endproc

;; Frees the current secondary address's write channel (<FreeChannelEntry>).
;; In: SecondaryAddress = the secondary address
.proc FreeWriteChannel
    lda SecondaryAddress
    asl a
    tax
    inx
    jmp FreeChannelEntry
.endproc

;; Frees the current channel's buffers in <BuffersInUse>. The channel's <ChannelBuffer> and <ChannelSecondBuffer> keep
;; their numbers: <GetReadChannel> sets them to $FF when the channel is next taken.
;; In: Channel = the channel
.proc ReleaseBuffers
    lda Channel
    asl a
    tax
    lda ChannelBuffer,x
    cmp #$FF
    beq Second
    jsr FreeBuffer

    ; The second buffer, if any.
    Second:
    lda Channel
    asl a
    tax
    lda ChannelSecondBuffer,x
    cmp #$FF
    beq FreeChannelEntry::Done
    jmp FreeBuffer
.endproc

;; Takes a free buffer: the highest-numbered whose bit in <BuffersInUse> is clear, which it sets. The buffer's job byte
;; is cleared, so a wait on it ends at once.
;;
;; <BuffersInUse> has a bit for each of 16 buffers, buffer n's at bit n of the 16-bit word. Buffers 13 to 15 (the BAMs
;; and the command buffer) are marked in use from the start, so only buffers 0 to 12 are given out. The word is rotated
;; with carry, a 17-bit ring, a bit at a time: 17 times when a buffer is found, which brings it back round with that
;; buffer's bit set, but only 16 times when none is, which leaves it one place short. With every bit set, that puts the
;; carry the routine was entered with into buffer 15's bit. A bug, as in DOS 2.0: <GetReadChannel> calls it with carry
;; clear, so after a NO CHANNEL for want of a buffer, buffer 15 is marked free, and the next call takes it, though it is
;; the command buffer, and clears <JobTracks>' first byte as its job byte.
;; Out: A, X = the buffer's number, negative (A = $FF) when there is none
;; Uses: Temporary+1
;; Keeps: Y
.proc GetBuffer
    lda #$FF
    sta Temporary + 1
    ldx #15

    ; Each bit from 15 down, rotated into carry.
    Test:
    rol BuffersInUse
    rol BuffersInUse + 1
    bcs InUse
    stx Temporary + 1
    sec
    bcs Restore                     ; always: the bit, set, rotates back into its place

    InUse:
    dex
    bpl Test

    ; The buffer found, or $FF; its job byte cleared.
    Take:
    ldx Temporary + 1
    bmi Done
    lda #0
    sta JobQueue,x
    Done:
    txa
    rts

    ; The rest of the 17 rotations.
    Restore:
    rol BuffersInUse
    rol BuffersInUse + 1
    dex
    bpl Restore
    bmi Take                        ; always
.endproc

;; Marks a buffer free in <BuffersInUse>, by rotating its 16 bits and carry once round, 17 places, and clearing the
;; buffer's bit on the way.
;; In: A = the buffer's number, in bits 0 to 3; the rest, such as the inactive bit 7, are ignored
;; Out: A = the buffer's number, X = $FF, Y = 0
.proc FreeBuffer
    and #$0F
    tay
    iny
    ldx #16

    ; 17 rotations; the buffer's bit is in carry after the buffer's number plus 1.
    Rotate:
    ror BuffersInUse + 1
    ror BuffersInUse
    dey
    bne Next
    clc
    Next:
    dex
    bpl Rotate
    rts
.endproc

;; Frees the channels of secondary addresses 14 down to 1. An OPEN on secondary address 15 does, before it runs the
;; name as a command (<Open>); secondary address 0's channel and the internal ones stay.
;; Out: SecondaryAddress = 0
.proc FreeAllChannels
    lda #COMMAND_SECONDARY - 1
    sta SecondaryAddress
    Loop:
    jsr FreeChannel
    dec SecondaryAddress
    bne Loop
    rts
.endproc

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive:
;; the channels of a drive being initialized.
;; In: DriveNumber = the drive
;; Uses: A, X, Y, Temporary+3, SecondaryAddress, Channel
.proc FreeDriveChannels
    lda #COMMAND_SECONDARY * 2 - 1
    sta Temporary + 3

    ; Each entry of SecondaryChannels from secondary address 14's write channel down, and its drive.
    Next:
    ldx Temporary + 3
    lda SecondaryChannels,x
    cmp #$FF
    beq Skip
    sta Channel
    txa
    lsr a
    sta SecondaryAddress
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #JOB_DRIVE
    cmp DriveNumber
    bne Skip
    jsr FreeChannel
    Skip:
    dec Temporary + 3
    bpl Next
    rts
.endproc

;; Finds the first free channel in <FreeChannels>, where bit n is set while channel n is free, and marks it used.
;; Out: A = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when all are used
;; Keeps: X
.proc AllocateChannel
    ldy #0
    lda #1
    Test:
    bit FreeChannels
    bne Found
    iny
    asl a
    bne Test
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ; Its bit cleared.
    Found:
    eor #$FF
    and FreeChannels
    sta FreeChannels
    tya
    rts
.endproc

;; CLOSE: closes a secondary address's channel. It doesn't end a command: the error channel keeps its message.
;;
;; Secondary address 0, LOAD's, ends the directory listing and frees its channel and the internal channel. Any other but
;; 15, as 1 to 14, closes a file being written, writing its last block, its directory entry and the BAM, or for a direct
;; channel the BAM alone (the block commands may have changed it), and frees the address's channels. 15 closes every
;; file being written, of secondary addresses 0 to 14, and frees their channels.
;;
;; A bug: 15's loop doesn't check the type, so a direct channel, which is in its address's write entry too, is closed
;; as a file: its buffer is written to the block in its header with a link of 0 (or, with no block there, error 20),
;; and <Directory::CloseEntry> works on whatever entry the channel's <ChannelEntry> last named: one already closed is
;; taken for a replace, and its file's chain is freed.
;; In: SecondaryAddress = the secondary address
;; Errors: those of <CloseWrite>, <Directory::CloseEntry> and <Bam::WriteForChannel>
.proc Close
    lda SecondaryAddress
    beq CloseLoad
    cmp #COMMAND_SECONDARY
    beq CloseAll

    ; 1 to 14: a file being written closed; a direct channel's BAM written.
    jsr FindWriteChannel
    bcs Free
    ldx Channel
    lda ChannelFileType,x
    and #TYPE_MASK
    cmp #TYPE_DIRECT + TYPE_DIRECT
    beq WriteBam
    jsr CloseWrite
    jsr Directory::CloseEntry
    WriteBam:
    jsr Bam::WriteForChannel
    Free:
    jmp FreeChannel

    ; 15: each secondary address from 0 to 14, its file being written closed.
    CloseAll:
    lda #0
    sta SecondaryAddress
    NextSecondary:
    jsr FindWriteChannel
    bcs FreeNext
    jsr CloseWrite
    jsr Directory::CloseEntry
    jsr Bam::WriteForChannel
    FreeNext:
    jsr FreeChannel
    inc SecondaryAddress
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    bne NextSecondary
    rts

    ; 0: the listing ended, the channel and the internal one freed.
    CloseLoad:
    lda #0
    sta ListingActive
    jsr FreeChannel
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jmp FreeChannel
.endproc

;; Writes a file's last block, and waits for it: its link is 0, with the last byte's place, the pointer less 1.
;;
;; An empty active buffer (its pointer 2) gets a RETURN, so it is never written empty. That is a file with nothing
;; written, but also one whose length is a multiple of 254: <WriteByte::NextBlock> has already allocated the next block
;; and swapped to it, so the file gains a last block holding a single RETURN. DOS 2.0 instead makes the previous block
;; the last.
;; In: Channel = the channel, with two buffers
;; Out: A = the job's result (0, or <Controller::RESULT_OK>), X = the buffer
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
;; Uses: Y, Temporary
.proc CloseWrite
    jsr GetPointer
    cmp #2
    bne SetLast
    lda #CARRIAGE_RETURN
    jsr PutByte
    lda #2 + 1                      ; the pointer after the RETURN

    ; The link: 0, then the pointer less 1.
    SetLast:
    sta Temporary
    dec Temporary
    jsr GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    sta (BufferPositions,x)
    inc BufferPositions,x
    lda Temporary
    sta (BufferPositions,x)

    ; Written, and waited for.
    jsr WriteFileBlock
    jmp Jobs::Wait
.endproc

.endscope

; Writing a drive's BAM.
.scope Bam continued

;; Writes the BAM of the drive that the active buffer's last job used, after checking each track's count of free
;; sectors against its bits, and waits for it.
;;
;; The BAM is the drive's BAM buffer (13 or 14), whose job track and header still name track 18, sector 0 from
;; <InitializeDrive>.
;; In: Channel = the channel
;; Out: Track = 18, Sector = 0, A = <Controller::RESULT_OK>
;; Errors: error 71, <ERROR_DIRECTORY>, with the track, when a track's count and bits disagree (<CheckTrackCount>); a
;;   job's error, 20 to 29 (<Jobs::Run>)
;; Uses: X, Y, Temporary..Temporary+5
.proc WriteForChannel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x
    and #JOB_DRIVE
    pha

    ; A pointer to the drive's BAM in Temporary+4, from track 1.
    tax
    lda #0
    sta Sector
    lda BamPages,x
    sta Temporary + 5
    lda #0
    sta Temporary + 4
    lda #1
    sta Track

    ; Each track's four bytes, the count and three bytes of bits, checked.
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

    ; The write, on the drive's BAM buffer.
    lda #Directory::DIRECTORY_TRACK
    sta Track
    pla
    tay
    clc
    adc #BAM_BUFFER
    tax
    tya
    ora #JOB_WRITE
    jmp Jobs::Run
.endproc

.endscope

; The bytes a channel gives the bus.
.scope Files continued

;; Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is
;; ready.
;;
;; The DOS works a byte ahead: <Ieee::Talk> sends the byte already in <ChannelByte> and then asks for the next. The
;; error channel's comes from the message, a directory listing's from the listing, a file's from its block, and a direct
;; channel's from its buffer. After the last byte, sent with EOI, only a direct channel goes on, from its buffer's byte
;; 1: the pointer wraps to 0 and is stepped before the read, so byte 0 is skipped; other channels become not ready.
;;
;; The error channel's message is sent without EOI. After its RETURN the pointer goes back to the message's start and
;; the error LED goes off, but the message stays: reading on repeats it. DOS 2.0 sends the RETURN with EOI and resets
;; the message to 00, OK.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<ReadByte>)
;; Entry:
;;   RandomByte = a direct channel's next byte, after its last wrapping to byte 1 (the block commands enter here)
;;   NextRandom = moves a direct channel's pointer on, then takes the byte (the block commands enter here)
;;   RandomAtPointer = takes the byte at a direct channel's pointer, with the channel in Y and twice the buffer's number
;;     in X, and marks it the last at the channel's last byte (<AcceptByte> and the block commands enter here)
.proc NextByte
    ldx Channel
    lda ChannelStatus,x
    and #CHANNEL_MORE
    bne More

    ; The last byte went with EOI: a direct channel starts its buffer again; others are not ready.
    lda ChannelFileType,x
    eor #TYPE_DIRECT + TYPE_DIRECT
    lsr a
    bne NotReady
    lda #CHANNEL_RANDOM
    sta ChannelStatus,x
    jmp RandomByte

    NotReady:
    lda #CHANNEL_NOT_READY
    sta ChannelStatus,x
    rts

    ; Not after EOI: secondary address 0 is a load, 15 the error channel.
    More:
    lda SecondaryAddress
    beq Load
    cmp #COMMAND_SECONDARY
    bne ByType

    ; The error channel: after the message's last byte, its pointer back to its start, and the error LED off.
    jsr GetByte
    bne Store
    sta DataByte
    lda #<ErrorBuffer
    jsr SetPointer
    lda Riot2PortB
    and #255 - LED_ERROR
    sta Riot2PortB
    lda DataByte
    jmp Store

    ; A file's byte through ReadByte; a direct channel's from its buffer.
    ByType:
    ldx Channel
    lda ChannelFileType,x
    eor #TYPE_DIRECT + TYPE_DIRECT
    bne Sequential

    ; A direct channel's next byte; after its last, the pointer wraps to 0, then steps to byte 1.
    RandomByte:
    jsr GetActiveBuffer
    asl a
    tax
    ldy Channel
    lda BufferPositions,x
    cmp a:ChannelLastByte,y
    bne NextRandom
    lda #0
    sta BufferPositions,x

    NextRandom:
    inc BufferPositions,x

    ; The byte at the pointer into ChannelByte, marked the last at ChannelLastByte.
    RandomAtPointer:
    lda (BufferPositions,x)
    sta ChannelByte,y
    lda BufferPositions,x
    cmp a:ChannelLastByte,y
    bne RandomDone
    lda #CHANNEL_RANDOM_LAST
    sta a:ChannelStatus,y
    RandomDone:
    rts

    ; A sequential or program file's byte.
    Sequential:
    jsr ReadByte

    ; The byte in A goes into ChannelByte.
    Store:
    ldx Channel
    sta ChannelByte,x
    rts

    ; A load: the listing's next byte while the directory listing is active, else the file's.
    Load:
    lda ListingActive
    beq ByType
    jsr Directory::NextListingByte
    jmp Store

    ; TEMPORARY, until the lead renames the uses in Dos2040.DiskCommands.asm: the old names of three entries.
    L_ED1A = RandomByte  ; retrocore: ignore=address-name -- temporary
    L_ED2C = NextRandom  ; retrocore: ignore=address-name -- temporary
    L_ED2E = RandomAtPointer  ; retrocore: ignore=address-name -- temporary
.endproc

.endscope

; Closing a directory entry.
.scope Directory continued

;; Closes a written file's directory entry: reads its block into a buffer of its own, sets its closed bit and block
;; count, and writes the block back, waiting for it.
;;
;; The entry is found from the channel's <ChannelEntry>: its block's sector in bits 0-4, and its place in the block in
;; bits 5-7. A new file's entry was added with its closed bit clear. One with the bit already set is a replace (a save
;; with "@"): the entry keeps its old type byte, the new chain's first block, which <Files::Open> put at the entry's
;; <ENTRY_REPLACEMENT>, goes into the entry, and the old chain is freed (<Bam::FreeChain>), which writes the BAM. Unlike
;; DOS 2.0's, it leaves the replacement's bytes in the entry and doesn't check that there is a new chain.
;;
;; It doesn't check that <Files::GetBuffer> found a buffer: with none, it would run its jobs as buffer $FF, on bytes in
;; buffer 0, and wait for a job the controller never sees.
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Out: WriteChannel = the channel, SecondaryAddress = as it was, DriveNumber = the file's drive
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>); those of <Bam::FreeChain>
.proc CloseEntry
    ;; <ChannelEntry>'s bits 0-4: the sector of the entry's block. The rest, bits 5-7, are its place: the entry's
    ;; number in the block times 32.
    ENTRY_SECTOR_BITS = $1F
    ;; The offset of an entry's type byte from its place: the block's link comes first.
    ENTRY_TYPE = 2
    ;; The type byte's bit 7: set once the file is closed.
    ENTRY_CLOSED = $80
    ;; The offset from the type byte of the replacement's first track and sector, for a save with "@".
    ENTRY_REPLACEMENT = $1A
    ;; The offset from the type byte of the file's block count, two bytes.
    ENTRY_BLOCKS = $1C

    ldx Channel
    stx WriteChannel
    lda SecondaryAddress
    pha

    ; The entry's block, track 18 and the sector in ChannelEntry, on the file's drive; its type byte's offset.
    lda ChannelEntry,x
    pha
    and #ENTRY_SECTOR_BITS
    sta Sector
    pla
    and #$FF - ENTRY_SECTOR_BITS
    ora #ENTRY_TYPE
    sta EntryOffset
    lda ChannelFileType,x
    and #$01                        ; the channel's drive
    sta DriveNumber
    lda #DIRECTORY_TRACK
    sta Track

    ; Read into a buffer of its own, and EntryPointer at the type byte.
    jsr Files::GetBuffer
    pha
    sta JobNumber
    jsr Jobs::ReadTrackSector
    ldy #0
    lda BufferPages,x
    sta EntryPointer + 1
    lda EntryOffset
    sta EntryPointer
    lda (EntryPointer),y
    bpl MarkClosed

    ; A replace: the type and closed bit kept, the old chain's first block swapped for the replacement's, and freed.
    and #ENTRY_CLOSED | $0F
    sta (EntryPointer),y
    iny
    lda (EntryPointer),y
    sta Track
    sty Temporary + 2
    ldy #ENTRY_REPLACEMENT + 1
    lda (EntryPointer),y
    pha
    dey
    lda (EntryPointer),y
    ldy Temporary + 2
    sta (EntryPointer),y
    iny
    lda (EntryPointer),y
    sta Sector
    pla
    sta (EntryPointer),y
    jsr Bam::FreeChain
    jmp SetBlocks

    ; A new file: the closed bit set.
    MarkClosed:
    ora #ENTRY_CLOSED
    sta (EntryPointer),y

    ; The block count, the block written and waited for, its buffer freed and the secondary address back.
    SetBlocks:
    lda WriteChannel
    asl a
    tax
    ldy #ENTRY_BLOCKS
    lda ChannelBlocks,x
    sta (EntryPointer),y
    iny
    lda ChannelBlocksHigh,x
    sta (EntryPointer),y
    pla
    tax
    lda #JOB_WRITE
    ora DriveNumber
    jsr Jobs::Run
    txa
    jsr Files::FreeBuffer
    pla
    sta SecondaryAddress
    rts
.endproc

.endscope

; The buffers' pointers, set at the start.
.scope Startup continued

;; Points each buffer's entry in <BufferPositions> at the start of its page, from <BufferPages>, up to drive 1's BAM
;; (buffer 14), and the error message's (buffer 16's) at <ErrorBuffer>. The command buffer's entry, buffer 15's
;; (<CommandPointer>), is left as the zero-page test left it, 0: the command buffer is at $0000.
;; Out: X = twice 15, Y = 15
.proc SetBufferPointers
    ldx #0
    ldy #0
    Next:
    lda #0
    sta BufferPositions,x
    inx
    lda BufferPages,y
    sta BufferPositions,x
    inx
    iny
    cmp #>Drive1Bam
    bne Next

    ; The error message's.
    lda #<ErrorBuffer
    sta CommandPointer + 2
    lda #>ErrorBuffer
    sta CommandPointer + 3
    rts
.endproc

.endscope

; A file's next block, and a channel's block.
.scope Files continued

;; Moves a read channel on to its file's next block, when the active buffer links to one: the pointer goes to the
;; buffer's last byte and <ReadByte> reads it, which passes the buffer's end.
;; In: Channel = the channel, with two buffers
;; Out: A = 0 with zero set, the pointer 0, when the block is the file's last; else the next block's buffer active, its
;;   pointer 2
;; Errors: <ReadByte>'s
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
    Done:
    rts
.endproc

;; Gets the block the current secondary address's read channel has in its active buffer, from the buffer's job header.
;; It ignores <FindReadChannel>'s carry: the caller must know the channel exists.
;; In: SecondaryAddress = the secondary address
;; Out: Track = the block's track, Sector = its sector, JobNumber = the buffer, Channel = the channel
;; Keeps: Y
.proc GetChannelBlock
    jsr FindReadChannel
    jsr GetActiveBuffer
    sta JobNumber
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + Controller::Header::SECTOR,x
    sta Sector
    lda JobHeaders + Controller::Header::TRACK,x
    sta Track
    rts
.endproc

.endscope

; Reading and writing a block by job number.
.scope Jobs continued

;; Reads <Track> and <Sector> into the buffer of <JobNumber>, and waits for it.
;; In: JobNumber = the buffer, Track = the track, Sector = the sector, DriveNumber = the drive
;; Out: X = the buffer, Y = its job's offset in <JobHeaders>, A = <Controller::RESULT_OK>
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Run>)
.proc ReadTrackSector
    lda #JOB_READ
    bne WriteTrackSector::WithCode  ; always
.endproc

;; Writes the buffer of <JobNumber> to <Track> and <Sector>, and waits for it: the job's header and track are set, and
;; the job is run through <Run>.
;; In: JobNumber = the buffer, Track = the track, Sector = the sector, DriveNumber = the drive
;; Out: X = the buffer, Y = its job's offset in <JobHeaders>, A = <Controller::RESULT_OK>
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Run>)
;; Entry:
;;   WithCode = runs the job code in A, on the drive (<ReadTrackSector> enters here)
.proc WriteTrackSector
    lda #JOB_WRITE

    ; The code with the drive, the header, and the track.
    WithCode:
    ora DriveNumber
    sta JobCommand
    lda JobNumber
    jsr SetHeader::ForBuffer
    ldx JobNumber
    lda Track
    sta JobTracks,x
    jmp Run::WithCommand
.endproc

.endscope

; The internal channel.
.scope Files continued

;; Opens the internal channel, secondary address 16, to read the file whose first block is <Track> and <Sector>, with
;; its pointer at the first data byte, 2: <OpenReadChannel>'s read of the first byte is undone.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive
;; Out: Channel = the channel, SecondaryAddress = 16, BufferPointer = the first data byte
;; Errors: <OpenReadChannel>'s
.proc OpenInternalRead
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jsr OpenReadChannel
    lda #2
    jmp SetPointer
.endproc

;; Opens the internal channel, secondary address 16, to write a new file (<OpenWriteChannel>).
;; In: DriveNumber = the drive
;; Out: Channel = the channel, SecondaryAddress = 16, Track = the first block's track, Sector = its sector
;; Errors: <OpenWriteChannel>'s
.proc OpenInternalWrite
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jmp OpenWriteChannel
.endproc

.endscope

; A new directory block.
.scope Directory continued

;; Adds a block to the directory when its last block is full: allocates a free sector on track 18, links the last
;; block to it and writes that block, then empties the buffer for the new block.
;;
;; The directory never leaves track 18: <Bam::AllocateNext> is entered at its search, after its start, with the
;; directory's interleave, 3, in <SectorInterleave>, and reports DISK FULL when track 18 is full. The buffer is left
;; holding the new block's contents, all 0 but its link (0 and $FF, a last block), with its header still the old
;; block's; the caller adds the entry and writes the block with <Jobs::WriteTrackSector>.
;; In: SecondaryAddress = the address of the channel reading the directory, its last block in the active buffer
;; Out: Track = the new block's track, Sector = its sector, JobNumber = the buffer, the buffer's pointer = 2
;; Errors: error 72, <ERROR_DISK_FULL>, when track 18 is full, or 71, <ERROR_DIRECTORY>, for a bad BAM
;;   (<Bam::AllocateNext>); a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
.proc NewBlock
    ;; The sectors between the directory's blocks.
    DIRECTORY_INTERLEAVE = 3

    jsr Files::GetChannelBlock
    jsr Files::GetActiveBuffer
    sta NewBlockBuffer

    ; A free sector on the directory's track, one pass, at the directory's interleave.
    lda #1
    sta Temporary
    lda SectorInterleave
    pha
    lda #DIRECTORY_INTERLEAVE
    sta SectorInterleave
    jsr Bam::AllocateNext::Search
    pla
    sta SectorInterleave

    ; The last block linked to it, written and waited for.
    lda #0
    jsr Files::SetPointer
    lda Track
    jsr Files::PutByte
    lda Sector
    jsr Files::PutByte
    jsr Files::WriteFileBlock
    jsr Jobs::Wait

    ; The buffer cleared, the 0 in A from SetPointer, then the new block's link: 0 and $FF, a last block in full.
    lda #0
    jsr Files::SetPointer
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
;; In: A = the place in the buffer, Channel = the channel
;; Out: A = the place, X = twice the buffer's number, BufferPointer = the place
;; Uses: Temporary
;; Keeps: Y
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

;; Frees the error channel's buffers and gives it A new ones, as <GetReadChannel> gives a channel. Nothing calls it: the
;; error channel reads the message in <ErrorBuffer>, buffer 16, which is no buffer <Files::GetBuffer> gives, and
;; <ReleaseBuffers> would free buffer 0 for it, as <FreeBuffer> takes only a number's low four bits.
;; In: A = the buffers, 1 or 2
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no buffer is free
.proc GetMessageBuffers
    sta Temporary
    lda #MESSAGE_CHANNEL
    sta Channel
    jsr ReleaseBuffers
    lda Channel
    jmp GetReadChannel::ForChannel
.endproc

;; Frees the internal channels, secondary address 16's: the one it reads and the one it writes.
;; Out: SecondaryAddress = 16
.proc FreeInternalChannels
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jmp FreeChannel
.endproc

;; Gets the active buffer's pointer, and sets <BufferPointer> to the place it points at.
;; In: Channel = the channel
;; Out: A = the pointer, the place in the buffer, X = twice the buffer's number, BufferPointer = the place
;; Keeps: Y
.proc GetPointer
    jsr GetActiveBuffer
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; Reads byte A of the active buffer, without moving its pointer.
;; In: A = the place in the buffer, Channel = the channel
;; Out: A = the byte, X = the buffer, Y = 0
;; Uses: Temporary+2..Temporary+3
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

;; Each buffer's page, 15 of them, by its number: the data buffers 0-12, in the four buffer chips past the job queue's
;; page, then the BAMs' (<Drive0Bam>, <Drive1Bam>). The command buffer (15) and the error message (16) have none.
BufferPages:
    .byte >Buffers, >Buffers + 1, >Buffers + 2
    .byte $20, $21, $22, $23
    .byte $30, $31, $32, $33
    .byte $40, $41
    .byte >Drive0Bam, >Drive1Bam
    .assert * = BufferPages + BAM_BUFFER + 2, "A page for each data buffer and each BAM."

; Freeing a block in the BAM, and the drives' LEDs.
.scope Bam continued

;; Marks the block <Track> and <Sector> free in the BAM of the current drive: its bit is set and its track's count of
;; free sectors goes up by one.
;;
;; Unlike <MarkUsed>, it doesn't check the block's bit first: freeing a block already free counts it twice, and the
;; next check of the track's count against its bits (<CheckTrackCount>) reports error 71, DIR ERROR.
;; In: DriveNumber = the drive, Track = the track, Sector = the sector
;; Out: BamPointer = the drive's BAM, X = $FF, Y = the offset of the sector's byte in the BAM
;; Uses: A, Temporary
.proc MarkFree
    jsr SetPointer

    ; The track's count, at the track times 4, up by one.
    lda Track
    asl a
    asl a
    sta Temporary
    tay
    lda (BamPointer),y
    tax
    inx
    txa
    sta (BamPointer),y

    ; The sector's byte, after the count, and its bit, 1 shifted left by the sector's low three bits.
    lda Sector
    lsr a
    lsr a
    lsr a
    clc
    adc Temporary
    tay
    iny
    lda Sector
    and #$07
    tax
    lda #1
    Shift:
    dex
    bmi SetBit
    asl a
    bcc Shift                       ; always: the bit stays in the byte
    SetBit:
    ora (BamPointer),y
    sta (BamPointer),y
    rts
.endproc

;; Lights the LED of the drive in <DriveNumber> and turns the other's off.
;; In: DriveNumber = the drive
;; Keeps: X, Y
.proc TurnOnActivityLed
    lda #255 - LED_DRIVE1 - LED_DRIVE0
    and Riot2PortB
    sta Riot2PortB
    lda DriveNumber
    beq Drive0
    lda #LED_DRIVE1
    ora Riot2PortB
    sta Riot2PortB
    rts
    Drive0:
    lda #LED_DRIVE0
    ora Riot2PortB
    sta Riot2PortB
    rts
.endproc

.endscope
