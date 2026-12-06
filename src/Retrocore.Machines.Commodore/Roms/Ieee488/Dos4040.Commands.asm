; retrocore: style=strict
; COMMODORE 4040 DOS: THE COMMAND CHANNEL AND THE COMMANDS ($DA1C-$EAB2; $DA13-$EAAD IN REVISION 2)
;
; What the DOS does with a string sent to the command channel (secondary address 15), and the directory work the
; commands share: freeing blocks, the directory listing that LOAD "$" reads, the command parser and its file name
; tables, the choice of drive and the automatic initialization of a disk that was changed, the directory search, then
; the commands themselves: N (new), S (scratch), D (duplicate), C (copy), R (rename), V (validate), M (memory), B (the
; block commands), U (the user commands) and the OPEN of a direct-access channel ("#").
;
; The 4040 is a dual drive: drive 0 and drive 1 are both real, each with its own BAM kept in RAM (<BamPages>), so
; a command's names can each name a drive, a name without one is looked for on both, and D copies a whole disk from one
; drive to the other. The DOS processor does no disk work itself: it puts a job (read, write, seek, execute) in the job
; queue at <JobQueue> for a buffer, and the controller, the drive's second processor, does it (docs/Pet.md, the disk
; drives).

; The directory's layout and the listing's program, which these routines share.
.scope Directory continued

;; Where the listing loads, written in its first two bytes as a program file's load address is: $0401 is where BASIC
;; keeps its program on a PET, and LOAD "$" relocates the listing to the PET's own start anyway.
LISTING_LOAD_ADDRESS = $0401

;; Each byte of a listing line's link word, which so reads $0101: a placeholder, since the drive cannot know where the
;; computer will put the line. BASIC links the lines again after the load.
LINK_PLACEHOLDER = $01

;; The directory's track, 18, in the middle of the disk, so that the head is never far from it.
DIRECTORY_TRACK = 18

;; The sector of the directory's first block. Sector 0 of track 18 is the BAM's, which links to it.
FIRST_SECTOR = 1

;; The bytes of a directory entry, 32 to a block, eight entries in a block. The first entry's first two bytes are the
;; block's link; every other entry's two are unused.
ENTRY_SIZE = 32

;; The offset of the file's first data block (track, then sector) in an entry, as <BufferPointer> points at it: the
;; entry's byte 0 is its file type.
ENTRY_FIRST_BLOCK = 1

;; The offset of the 16 characters of the file's name in an entry, padded with shifted spaces ($A0).
ENTRY_NAME = 3

;; The offset after the last character of an entry's name.
ENTRY_NAME_END = ENTRY_NAME + 16

;; The offset of a relative file's first side sector (track, then sector) in an entry: 0 for a file that is not
;; relative.
ENTRY_SIDE_SECTOR = 19

;; The offset of a relative file's record size in an entry.
ENTRY_RECORD_SIZE = 21

;; The offset of the file's size in blocks in an entry, a word, low byte first.
ENTRY_BLOCKS = 28

;; A file type's bit for a closed file: an entry without it is a file being written, or one never closed.
ENTRY_CLOSED = $80

;; A file type's bit for a locked file, which scratch leaves alone. No command of this DOS sets it.
ENTRY_LOCKED = $40

;; The shifted space ($A0) that pads a name to its 16 characters, which the PET shows as a space.
NAME_PADDING = $A0

.endscope

.scope Bam continued

;; Marks the block <Track> and <Sector> free in <DriveNumber>'s BAM: sets its bit and adds 1 to the track's count of
;; free blocks. A block already free is left as it is, so a chain freed twice is counted once.
;;
;; The BAM is the block allocation map, track 18 sector 0, which the DOS keeps in RAM for each drive (<BamPages>) and
;; writes back to the disk later (<Bam::WriteForChannel>). For each track it holds four bytes from the track times 4:
;; the count of free sectors, then three bytes of bits, one a sector, set when the sector is free.
;; In: DriveNumber = the drive, Track and Sector = the block
;; Out: carry = set, BamPointer = the drive's BAM, X = the sector's bit in <BitMasks>, Y = the offset of the track's
;;   count, or of the bit's byte when the block was already free
;; Also: FRETS (D4040)
.proc MarkFree
    jsr SetPointer
    jsr FindBit
    sec
    bne Done

    ; Not yet free: the bit is set, and the count goes up by the carry.
    lda (BamPointer),y
    ora BitMasks,x
    sta (BamPointer),y
    ldy Temporary
    lda (BamPointer),y
    adc #0
    sta (BamPointer),y

    ;; Returns, with carry set.
    ;; Also: FRERTS (D4040)
    Done:
    rts
.endproc

.endscope

;; Lights the activity LED of the drive in <DriveNumber> and turns the other drive's off, in RIOT 2's port B
;; (<Riot2PortB>), whose bits 3 and 4 drive the two LEDs on the 4040's front panel. The error LED, bit 5, is left as it
;; is.
;; In: DriveNumber = the drive, 0 or 1
;; Out: Riot2PortB = the drive's LED on and the other's off
;; Keeps: X, Y
;; Also: SETLDS (D4040)
.proc TurnOnActivityLed
    lda #$FF - LED_DRIVE0 - LED_DRIVE1
    and Riot2PortB
    pha
    lda DriveNumber
    beq Drive0
    pla
    ora #LED_DRIVE1
    bne Store

    ;; Drive 0: lights its LED.
    ;; Also: LEDS0 (D4040)
    Drive0:
    pla
    ora #LED_DRIVE0

    ;; Writes the LED bits to <Riot2PortB>.
    ;; Also: LEDS1 (D4040)
    Store:
    sta Riot2PortB
    rts
.endproc

.scope Errors continued

;; Turns the error LED off: clears its bit in RIOT 2's port B (<Riot2PortB>). On the 4040 the LED does not flash: an
;; error lights it (<Errors::Recover>), and it stays lit until the next command ends well or the error channel's
;; message has been read.
;; Out: Riot2PortB = the error LED's bit clear
;; Keeps: X, Y
;; Also: ERROFF (D4040)
.proc StopFlashing
    lda Riot2PortB
    and #$FF - LED_ERROR
    sta Riot2PortB
    rts
.endproc

.endscope

.scope Directory continued

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer.
;;
;; The program's first two bytes are its load address, <LISTING_LOAD_ADDRESS>. Then each line is a link word
;; (<LINK_PLACEHOLDER>), its line number, the line's 27 bytes of text from <ListingLine> and a 0: 32 bytes with the line
;; number's two, so a buffer holds eight lines. The first line is the disk's header, with the drive as its number, which
;; <Files::LoadDirectory> has built with <HeaderLine>; the others come from <NextLine>, until the `BLOCKS FREE` line,
;; then the zero bytes that end the program. The header's text is two bytes shorter than the others', which makes room
;; for the load address, so the first buffer holds eight lines as well.
;; In: BlockTotal = the header line's number, ListingLine = its text, with the first matching entry already found
;; Out: A = <DataByte>, the channel's first buffer full, or holding all of the listing, with its pointer at 0, the
;;   listing active and the channel ready to talk
;; Errors: 70, NO CHANNEL, when no channel or buffer is free, and the errors of reading the directory
;; Entry:
;;   FillBuffer = fills the active buffer with the next lines, from the next entry (<NextListingByte> enters here for
;;     each buffer after the first)
;; Also: STDIR (D4040)
.proc StartListing
    ; The channel, with one buffer, for secondary address 0, on the drive being listed.
    lda #0
    sta SecondaryAddress
    lda #1
    jsr Files::GetReadChannel
    lda #0
    jsr Files::SetPointer
    ldx Channel
    lda #0
    sta ChannelLastByte,x
    jsr Files::GetActiveBuffer
    tax
    lda DriveNumber
    sta LastJobs,x

    ; The load address, then the header line: the placeholder link, the drive as its number, and its text.
    lda #<LISTING_LOAD_ADDRESS
    jsr Files::PutByte
    lda #>LISTING_LOAD_ADDRESS
    jsr Files::PutByte
    lda #LINK_PLACEHOLDER
    jsr Files::PutByte
    jsr Files::PutByte
    lda BlockTotal
    jsr Files::PutByte
    lda #0
    jsr Files::PutByte
    jsr PutLineText

    ; The header's text ends two bytes sooner, where the 0 that ends the line goes.
    jsr Files::GetActiveBuffer
    asl a
    tax
    dec BufferPositions,x
    dec BufferPositions,x
    lda #0
    jsr Files::PutByte

    ;; Puts the lines of the next entries into the active buffer, until it is full or the entries end.
    ;;
    ;; <Files::PutByte> sets zero when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of
    ;; the eighth line.
    ;; Also: DIR1 (D4040)
    FillBuffer:
    ; A line: its placeholder link, then the next entry's line number, which is its block count, and its text.
    lda #LINK_PLACEHOLDER
    jsr Files::PutByte
    jsr Files::PutByte
    jsr NextLine
    bcc LastLine
    lda BlockTotal
    jsr Files::PutByte
    lda BlockTotal + 1
    jsr Files::PutByte
    jsr PutLineText
    lda #0
    jsr Files::PutByte
    bne FillBuffer

    ;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active and the channel
    ;; is ready to talk, and A is <DataByte>. The buffer is full, or has the end of the listing in it.
    ;; Also: DIR10 (D4040)
    BufferFull:
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    lda #CHANNEL_TALK
    ldy Channel
    sta ListingActive
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; Puts in the last line, `BLOCKS FREE` with the drive's free blocks as its number, then the program's end, three
    ;; zeros: the line's own, and the zero link that no next line follows. The channel's last byte is the one before the
    ;; buffer's pointer, so reading stops there, with EOI. Ends in <BufferFull>.
    ;; Also: DIR3 (D4040)
    LastLine:
    lda BlockTotal
    jsr Files::PutByte
    lda BlockTotal + 1
    jsr Files::PutByte
    jsr PutLineText

    ; This line's text, too, ends two bytes sooner, where its 0 goes, then the end of the program.
    jsr Files::GetActiveBuffer
    asl a
    tax
    dec BufferPositions,x
    dec BufferPositions,x
    lda #0
    jsr Files::PutByte
    jsr Files::PutByte
    jsr Files::PutByte

    ; The last byte's place, which ChannelLastByte keeps for the channel.
    jsr Files::GetActiveBuffer
    asl a
    tay
    lda BufferPositions,y
    ldx Channel
    sta ChannelLastByte,x
    dec ChannelLastByte,x
    jmp BufferFull
.endproc

;; Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer.
;; Out: Y = <LISTING_TEXT_LENGTH>
;; Errors: 61, FILE NOT OPEN, when there is no active buffer
;; Also: MOVBUF (D4040)
.proc PutLineText
    ldy #0

    ;; Puts each byte.
    ;; Also: MOVB1 (D4040)
    Loop:
    lda ListingLine,y
    jsr Files::PutByte
    iny
    cpy #LISTING_TEXT_LENGTH
    bne Loop
    rts
.endproc

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it.
;;
;; At the end of the last buffer the channel's status becomes <CHANNEL_TALK_LAST>, so the byte goes out with EOI; before
;; it, <StartListing::FillBuffer> refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte (but see Refill for revision 1)
;; Errors: 61, FILE NOT OPEN, with no active buffer, and the errors of reading the directory for the next lines
;; Also: GETDIR (D4040)
.proc NextListingByte
    jsr Files::GetByte
    beq BufferEnd
    rts

    ;; The byte was the buffer's last: if the listing ends in this buffer, its status says the byte is the last, and
    ;; otherwise the next lines are put in.
    ;; Also: GETD3 (D4040)
    BufferEnd:
    sta DataByte
    ldy Channel
    lda ChannelLastByte,y
    beq Refill

    ; The listing's last byte.
    lda #CHANNEL_TALK_LAST
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; Puts the next lines in the buffer, and gives the byte.
    ;;
    ;; Revision 1 jumps to the refill, whose end returns the byte as <DataByte>. But the refill reads the directory,
    ;; and when it goes on to the next directory block, <Files::FollowLink> reads through <Files::ReadByte>, which stores
    ;; the last byte of the block just left (the high byte of its eighth entry's block count) in <DataByte>. The listing
    ;; byte, the 0 that ends the buffer's last line, is then replaced by that byte: harmless while it is 0, but a file of
    ;; 256 blocks or more in that place corrupts the line BASIC loads. Revision 2 keeps the byte on the stack across the
    ;; refill.
    ;; Also: GD1 (D4040)
    Refill:
    .if REVISION = 1
    jmp StartListing::FillBuffer
    .else
    pha
    jsr StartListing::FillBuffer
    pla
    rts
    .endif
.endproc

.endscope
.scope Bam continued

;; TODO
;; Also: NUMFRE (D4040)
.proc CopyFreeBlocks
    ldx DriveNumber
    lda BamPages,x
    sta Temporary + 1
    ldy #4
    lda #0
    sta Temporary
    tax

    ;; TODO
    ;; Also: NUMF1 (D4040)
    Add:
    clc
    adc (Temporary),y
    bcc NextTrack
    inx

    ;; TODO
    ;; Also: NUMF2 (D4040)
    NextTrack:
    iny
    iny
    iny
    iny
    cpy #$48
    beq NextTrack
    cpy #$90
    bne Add
    sta BlockTotal
    stx BlockTotal + 1
    rts
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: PARSXQ (D4040)
.proc Execute
    jsr Errors::SetOk
    lda SecondaryCommand
    bpl CommandChannel
    and #$F
    cmp #$F
    beq CommandChannel
    jmp Files::Open

    ;; TODO
    ;; Also: PS05 (D4040)
    CommandChannel:
    jsr Prepare
    lda (CommandPointer),y
    sta Character
    ldx #COUNT - 1

    ;; TODO
    ;; Also: PS10 (D4040)
    Search:
    lda CommandLetters,x
    cmp Character
    beq Found
    dex
    bpl Search
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; TODO
    ;; Also: PS20 (D4040)
    Found:
    stx CommandNumber
    cpx #FIRST_PARSED
    bcc Dispatch
    jsr ParseNames

    ;; TODO
    ;; Also: PS30 (D4040)
    Dispatch:
    ldx CommandNumber
    lda CommandRoutinesLow,x
    sta Temporary
    lda CommandRoutinesHigh,x
    sta Temporary + 1
    jmp (Temporary)
.endproc

;; TODO
;; Also: ENDCMD (D4040)
.proc Finish
    lda ErrorFlash
    bne Fail
    ldy #0
    tya
    sty Track

    ;; TODO
    ;; Also: SCREND (D4040)
    Report:
    sty Sector
    sty CommandPointer
    jsr Errors::SetMessage
    jsr Errors::StopFlashing
    lda DriveNumber
    sta LastDrive
    jsr ClearBuffer
    jmp Files::FreeInternalChannels
.endproc

;; TODO
;; Also: CLRCB (D4040)
.proc ClearBuffer
    ldy #COMMAND_LENGTH_MAX - 1
    lda #0

    ;; TODO
    ;; Also: CLRB2 (D4040)
    Loop:
    sta CommandBuffer,y
    dey
    bpl Loop
    rts
.endproc

;; TODO
;; Also: CMDERR (D4040)
.proc Fail
    ldy #0
    sty Track
    sty Sector
    jmp Errors::Abort
.endproc

;; TODO
;; Also: SIMPRS (D4040)
.proc ParseDriveOnly
    ldx #0
    stx FileNameStart
    lda #':'
    jsr ScanFor
    beq ToFindDrive
    dey
    dey
    sty FileNameStart

    ;; TODO
    ;; Also: SP10 (D4040)
    ToFindDrive:
    jmp FindDrive
.endproc

;; TODO
;; Also: PRSCLN (D4040)
.proc FindColon
    ldy #0
    ldx #0
    lda #':'
    jmp ScanFor
.endproc

;; TODO
;; Also: TAGCMD (D4040)
.proc ParseNames
    jsr FindColon
    bne AfterColon

    ;; TODO
    ;; Also: TC25 (D4040)
    NoName:
    lda #ERROR_NO_NAME
    jmp Fail

    ;; TODO
    ;; Also: TC30 (D4040)
    AfterColon:
    dey
    dey
    sty FileNameStart
    txa
    bne NoName

    ;; TODO
    ;; Also: TC35 (D4040)
    Equals:
    lda #'='
    jsr ScanFor
    txa
    beq FirstNames
    lda #%01000000

    ;; TODO
    ;; Also: TC40 (D4040)
    FirstNames:
    ora #%00100001
    sta Structure
    inx
    stx FirstStreamEnd
    stx SecondStreamEnd
    lda PatternFlag
    beq SecondNames
    lda #%10000000
    ora Structure
    sta Structure
    lda #0
    sta PatternFlag

    ;; TODO
    ;; Also: TC50 (D4040)
    SecondNames:
    tya
    beq Check
    sta FileNameStart,x
    lda FirstStreamEnd
    sta SecondStreamStart
    lda #$8D
    jsr ScanFor
    inx
    stx SecondStreamEnd
    dex
    lda PatternFlag
    beq CountSecond
    lda #%1000

    ;; TODO
    ;; Also: TC60 (D4040)
    CountSecond:
    cpx FirstStreamEnd
    beq SecondGiven
    ora #%0100

    ;; TODO
    ;; Also: TC70 (D4040)
    SecondGiven:
    ora #%0011
    eor Structure
    sta Structure

    ;; TODO
    ;; Also: TC75 (D4040)
    Check:
    lda Structure
    ldx CommandNumber
    and PATTERN_ORIGIN,x
    bne BadSyntax
    rts

    ;; TODO
    ;; Also: TC80 (D4040)
    BadSyntax:
    sta ErrorFlash
    lda #ERROR_SYNTAX
    jmp Fail
.endproc

;; TODO
;; Also: PARSE (D4040)
.proc ScanFor
    sta Character

    ;; TODO
    ;; Also: PR10 (D4040)
    Next:
    cpy CommandLength
    bcs NotFound
    lda (CommandPointer),y
    iny
    cmp Character
    beq Found
    cmp #'*'
    beq Pattern
    cmp #'?'
    bne Comma

    ;; TODO
    ;; Also: PR20 (D4040)
    Pattern:
    inc PatternFlag

    ;; TODO
    ;; Also: PR25 (D4040)
    Comma:
    cmp #','
    bne Next
    tya
    sta FileNameStart + 1,x
    lda PatternFlag
    and #$7F
    beq NextName
    lda #$80
    sta FileNameTrack,x
    sta PatternFlag

    ;; TODO
    ;; Also: PR28 (D4040)
    NextName:
    inx
    cpx #FILE_NAME_COUNT - 1
    bcc Next

    ;; TODO
    ;; Also: PR30 (D4040)
    NotFound:
    ldy #0

    ;; TODO
    ;; Also: PR35 (D4040)
    Found:
    lda CommandLength
    sta FileNameStart + 1,x
    lda PatternFlag
    and #$7F
    beq Return
    lda #$80
    sta FileNameTrack,x

    ;; TODO
    ;; Also: PR40 (D4040)
    Return:
    tya
    rts
.endproc

;; TODO
;; Also: CMDSET (D4040)
.proc Prepare
    ldy BufferPositions + COMMAND_BUFFER_SLOT
    beq SetSize
    dey
    beq Whole
    lda CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    dey
    lda CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    iny

    ;; TODO
    ;; Also: CS07 (D4040)
    Whole:
    iny

    ;; TODO
    ;; Also: CS08 (D4040)
    SetSize:
    sty CommandLength
    cpy #COMMAND_LENGTH_MAX + 1
    ldy #$FF
    bcc ClearTables
    sty CommandNumber
    lda #ERROR_LINE_TOO_LONG
    jmp Fail

    ;; TODO
    ;; Also: CMDRST (D4040)
    ClearTables:
    ldy #0
    tya
    sta BufferPositions + COMMAND_BUFFER_SLOT
    sta RecordSize
    sta FileType
    sta MatchType
    sta NameIndex
    sta SecondStreamStart
    sta FirstStreamEnd
    sta SecondStreamEnd
    sta PatternFlag
    sta ErrorFlash
    ldx #FILE_NAME_COUNT

    ;; TODO
    ;; Also: CS10 (D4040)
    ClearEntry:
    sta FileNameStart - 1,x
    sta FileNameEntry - 1,x
    sta FileNameDrive - 1,x
    sta FileNameTrack - 1,x
    sta FileNameSector - 1,x
    dex
    bne ClearEntry
    rts
.endproc

;; TODO
;; Also: ONEDRV (D4040)
.proc SetFirstDrive
    lda SecondStreamEnd
    sta FirstStreamEnd
    lda #1
    sta SecondStreamEnd
    sta SecondStreamStart
.endproc

;; TODO
;; Also: ALLDRS (D4040)
.proc SetDrives
    ldy LastDrive
    ldx #0

    ;; TODO
    ;; Also: AD10 (D4040)
    Next:
    stx NameIndex
    lda FileNameStart,x
    jsr DriveOfName
    ldx NameIndex
    sta FileNameStart,x
    tya
    sta FileNameDrive,x
    inx
    cpx SecondStreamEnd
    bcc Next
    rts
.endproc

;; TODO
;; Also: SETDRV (D4040)
.proc DriveOfName
    tax
    lda #':'
    cmp CommandBuffer + 1,x
    beq Colon
    cmp CommandBuffer,x
    bne NoColon
    inx

    ;; TODO
    ;; Also: SD20 (D4040)
    Default:
    tya

    ;; TODO
    ;; Also: SD22 (D4040)
    Number:
    and #1

    ;; TODO
    ;; Also: SD24 (D4040)
    Return:
    tay
    txa
    rts

    ;; TODO
    ;; Also: SD40 (D4040)
    Colon:
    lda CommandBuffer,x
    inx
    inx
    cmp #'0'
    beq Number
    cmp #'1'
    beq Number
    bne Default
    ;; TODO
    ;; Also: SD50 (D4040)
    NoColon:
    tya
    ora #$80
    and #$81
    bne Return
.endproc

;; TODO
;; Also: SETANY (D4040)
.proc FindDrive
    lda #0
    sta Structure
    ldy FileNameStart

    ;; TODO
    ;; Also: SA05 (D4040)
    Try:
    lda (CommandPointer),y
    jsr DriveDigit
    bpl Found
    iny
    cpy CommandLength
    bcs Default
    ldy CommandLength
    dey
    bne Try

    ;; TODO
    ;; Also: SA10 (D4040)
    Default:
    dec Structure
    lda LastDrive

    ;; TODO
    ;; Also: SA20 (D4040)
    Found:
    and #1
    sta DriveNumber
    jmp TurnOnActivityLed
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: TOGDRV (D4040)
.proc ToggleDrive
    lda DriveNumber
    eor #1
    and #1
    sta DriveNumber
    rts
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: FS1SET (D4040)
.proc TakeType
    ldy #0
    lda FirstStreamEnd
    cmp SecondStreamEnd
    beq Store
    dec SecondStreamEnd
    ldy SecondStreamEnd
    lda FileNameStart,y
    tay
    lda (CommandPointer),y
    ldy #TYPE_COUNT - 1

    ;; TODO
    ;; Also: FS10 (D4040)
    Search:
    cmp TypeFirstLetters,y
    beq Store
    dey
    bne Search

    ;; TODO
    ;; Also: FS15 (D4040)
    Store:
    tya
    asl a
    sta MatchType
    rts
.endproc

;; TODO
;; Also: TST0V1 (D4040)
.proc DriveDigit
    cmp #'0'
    beq Mask
    cmp #'1'
    beq Mask
    ora #$80

    ;; TODO
    ;; Also: T0V1 (D4040)
    Mask:
    and #$81
    rts
.endproc

;; TODO
;; Also: AUTOIT (D4040)
.proc AutoInitialize
    ldx #$FF
    stx JobErrorReturn
    jsr Bam::ReadDiskId
    cmp #03
    beq TbdCatid3

    ;; TODO
    ;; Also: CATID5 (D4040)
    TbdCatid5:
    cmp #2
    bcc TbdCatid4

    ;; TODO
    ;; Also: CATID2 (D4040)
    TbdCatid2:
    jmp Errors::JobError

    ;; TODO
    ;; Also: CATID3 (D4040)
    TbdCatid3:
    ldy DriveSearches
    beq TbdCatid2
    lda #0
    sta DriveSearches
    .if REVISION = 1
    lda DriveNumber
    eor #1
    sta DriveNumber
    .else
    jsr Directory::ToggleDrive
    .endif
    jmp AutoInitialize

    ;; TODO
    ;; Also: CATID4 (D4040)
    TbdCatid4:
    txa
    asl a
    asl a
    asl a
    tay
    lda DriveNumber
    asl a
    tax
    lda JobHeaders,y
    cmp DiskId,x
    bne TbdCatid1
    lda JobHeaders + 1,y
    cmp DiskId + 1,x
    bne TbdCatid1
    lda JobNumber
    jsr Jobs::SetHeader::ForBuffer
    rts

    ;; TODO
    ;; Also: CATID1 (D4040)
    TbdCatid1:
    jmp Bam::InitializeDrive
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: OPTSCH (D4040)
.proc ChooseDrives
    lda #0
    sta Temporary
    sta DriveSearchFlag
    pha
    ldx SecondStreamEnd

    ;; TODO
    ;; Also: OS10 (D4040)
    NextName:
    pla
    ora Temporary
    pha
    lda #1
    sta Temporary
    dex
    bmi Choose
    lda FileNameDrive,x
    bpl DriveBit
    asl Temporary
    asl Temporary

    ;; TODO
    ;; Also: OS15 (D4040)
    DriveBit:
    lsr a
    bcc NextName
    asl Temporary
    bne NextName

    ;; TODO
    ;; Also: OS30 (D4040)
    Choose:
    pla
    tax
    lda SearchOrder - 1,x
    pha
    and #3
    sta DriveSearches
    pla
    asl a
    bpl FixedDrive
    lda FileNameDrive

    ;; TODO
    ;; Also: OS35 (D4040)
    SetDrive:
    and #1
    sta DriveNumber
    lda Bam::AutoInitializeOff
    bne TbdOx0000
    jsr Commands::AutoInitialize
    lda DriveSearches
    beq TbdOx0000
    lda DriveNumber
    pha
    .if REVISION = 1
    eor #1
    sta DriveNumber
    .else
    jsr ToggleDrive
    .endif
    jsr Commands::AutoInitialize
    pla
    sta DriveNumber

    ;; TODO
    ;; Also: OX0000 (D4040)
    TbdOx0000:
    jmp TurnOnActivityLed

    ;; TODO
    ;; Also: OS40 (D4040)
    FixedDrive:
    rol a
    jmp SetDrive
.endproc

;; TODO
;; Also: SCHTBL (D4040)
SearchOrder:
    .byte 0, $80, $41
    .byte 1, 1, 1, 1
    .byte $81, $81, $81, $81
    .byte $42, $42, $42, $42
;; TODO
;; Also: LOOKUP (D4040)
.proc FindAll
    jsr ChooseDrives

    ;; TODO
    ;; Also: LK05 (D4040)
    SearchDrive:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare

    ;; TODO
    ;; Also: LK10 (D4040)
    NextDrive:
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; TODO
    ;; Also: LK15 (D4040)
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed
    beq SearchDrive
    bne SearchDrive

    ;; TODO
    ;; Also: LK20 (D4040)
    NextEntry:
    jsr Search::Next
    beq EndOfDirectory

    ;; TODO
    ;; Also: LK25 (D4040)
    Compare:
    jsr MatchEntry
    lda Found
    beq NotAllFound
    rts

    ;; TODO
    ;; Also: LK26 (D4040)
    NotAllFound:
    lda EntryFound
    bmi NextEntry
    bpl Compare

    ;; TODO
    ;; Also: LK30 (D4040)
    EndOfDirectory:
    lda Found
    beq NextDrive
    rts
.endproc

;; TODO
;; Also: FFRE (D4040)
.proc FindFile
    jsr Search::Again
    beq EndOfDirectory
    bne Compare

    ;; TODO
    ;; Also: FF15 (D4040)
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed

    ;; TODO
    ;; Also: FFST (D4040)
    First:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare
    sta Found

    ;; TODO
    ;; Also: FF10 (D4040)
    EndOfDirectory:
    lda Found
    bne Done
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; TODO
    ;; Also: FNDFIL (D4040)
    Next:
    jsr Search::Next
    beq EndOfDirectory

    ;; TODO
    ;; Also: FF25 (D4040)
    Compare:
    jsr MatchEntry
    ldx EntryFound
    bpl CheckType
    lda Found
    beq Next
    bne Done

    ;; TODO
    ;; Also: FF30 (D4040)
    CheckType:
    lda MatchType
    beq Done
    lda FileNameDrive,x
    and #$1E
    cmp MatchType
    bne Next

    ;; TODO
    ;; Also: FF40 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: COMPAR (D4040)
.proc MatchEntry
    ldx #$FF
    stx EntryFound
    inx
    stx PatternFlag
    jsr NextUnfound
    beq CheckDrive

    ;; TODO
    ;; Also: CP02 (D4040)
    Done:
    rts

    ;; TODO
    ;; Also: CP05 (D4040)
    NextName:
    jsr NextUnfound::Continue
    bne Done

    ;; TODO
    ;; Also: CP10 (D4040)
    CheckDrive:
    lda DriveNumber
    eor FileNameDrive,x
    lsr a
    bcc CompareName
    and #$40
    beq NextName
    lda #2
    cmp DriveSearches
    beq NextName

    ;; TODO
    ;; Also: CP20 (D4040)
    CompareName:
    lda FileNameStart,x
    tax
    jsr Commands::FindNameEnd
    ldy #3
    jmp CheckPattern

    ;; TODO
    ;; Also: CP30 (D4040)
    CompareCharacter:
    lda CommandBuffer,x
    cmp (BufferPointer),y
    beq NextCharacter
    cmp #'?'
    bne NextName
    lda (BufferPointer),y
    cmp #$A0
    beq NextName

    ;; TODO
    ;; Also: CP32 (D4040)
    NextCharacter:
    inx
    iny

    ;; TODO
    ;; Also: CP33 (D4040)
    CheckPattern:
    cpx StringEnd
    bcs EndOfPattern
    lda CommandBuffer,x
    cmp #'*'
    beq Matched
    bne CompareCharacter

    ;; TODO
    ;; Also: CP34 (D4040)
    EndOfPattern:
    cpy #19
    bcs Matched
    lda (BufferPointer),y
    cmp #$A0
    bne NextName

    ;; TODO
    ;; Also: CP40 (D4040)
    Matched:
    ldx SecondStreamStart
    stx EntryFound
    lda FileNameTrack,x
    and #$80
    sta PatternFlag
    sta FileNameTrack,x
    lda EntryOffset
    and #$E0
    sta Temporary
    lda Sector
    ora Temporary
    sta FileNameEntry,x
    ldy #0
    lda (BufferPointer),y
    iny
    pha
    and #$40
    sta Temporary
    pla
    asl a
    and #$1E
    bcs StoreType
    ora #$20

    ;; TODO
    ;; Also: CP42 (D4040)
    StoreType:
    ora Temporary
    sta Temporary
    lda #$80
    and FileNameDrive,x
    ora DriveNumber
    ora Temporary
    sta FileNameDrive,x
    lda (BufferPointer),y
    ora FileNameTrack,x
    sta FileNameTrack,x
    iny
    lda (BufferPointer),y
    sta FileNameSector,x
    lda RecordSize
    bne NextUnfound
    ldy #21
    lda (BufferPointer),y
    sta RecordSize
.endproc

;; TODO
;; Also: CP50 (D4040)
;; Also: CMPCHK (D4040)
.proc NextUnfound
    lda #$FF
    sta Found
    lda SecondStreamEnd
    sta SecondStreamStart

    ;; TODO
    ;; Also: CC10 (D4040)
    Continue:
    dec SecondStreamStart
    bpl Check
    rts

    ;; TODO
    ;; Also: CC15 (D4040)
    Check:
    ldx SecondStreamStart
    lda FileNameTrack,x
    bmi NotFound
    bne Continue

    ;; TODO
    ;; Also: CC20 (D4040)
    NotFound:
    lda #0
    sta Found
    rts
.endproc

;; TODO
;; Also: SRCHST (D4040)
.proc Search
    ldy #0
    sty FreeEntrySector
    dey
    sty EntryFound
    lda #18
    sta Track
    lda #1
    sta Sector
    sta LastBlock
    jsr Files::OpenInternalRead

    ;; TODO
    ;; Also: SR10 (D4040)
    NextBlock:
    lda LastBlock
    bne ReadBlock
    rts

    ;; TODO
    ;; Also: SR15 (D4040)
    ReadBlock:
    lda #7
    sta EntriesLeft
    lda #0
    jsr Files::PeekByte
    sta LastBlock

    ;; TODO
    ;; Also: SR20 (D4040)
    NextEntry:
    jsr Files::GetPointer
    dec EntriesLeft
    ldy #0
    lda (BufferPointer),y
    bne InUse
    lda FreeEntrySector
    bne Next
    jsr Files::GetChannelBlock
    lda Sector
    sta FreeEntrySector
    lda BufferPointer
    ldx FreeEntryIndex
    sta FreeEntryIndex
    beq Next
    rts

    ;; TODO
    ;; Also: SR30 (D4040)
    InUse:
    ldx #1
    cpx FreeEntryIndex
    bne Found
    beq Next

    ;; TODO
    ;; Also: SRRE (D4040)
    Again:
    lda #18
    sta Track
    lda SearchSector
    sta Sector
    jsr Files::OpenInternalRead
    lda EntryOffset
    jsr Files::SetPointer

    ;; TODO
    ;; Also: SEARCH (D4040)
    Next:
    lda #$FF
    sta EntryFound
    lda EntriesLeft
    bmi EndOfBlock
    lda #32
    jsr Files::AdvancePointer
    jmp NextEntry

    ;; TODO
    ;; Also: SR40 (D4040)
    EndOfBlock:
    jsr Files::FollowLink
    jmp NextBlock

    ;; TODO
    ;; Also: SR50 (D4040)
    Found:
    lda BufferPointer
    sta EntryOffset
    jsr Files::GetChannelBlock
    lda Sector
    sta SearchSector
    rts
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: TRNAME (D4040)
.proc CopyName
    pha
    jsr FindNameEnd
    jsr CopyToBuffer
    pla
    sec
    sbc StringLength
    tax
    beq Return
    bcc Return
    lda #$A0

    ;; TODO
    ;; Also: TN10 (D4040)
    Pad:
    sta (BufferPointer),y
    iny
    dex
    bne Pad

    ;; TODO
    ;; Also: TN20 (D4040)
    Return:
    rts
.endproc

;; TODO
;; Also: TRCMBF (D4040)
.proc CopyToBuffer
    tya
    asl a
    tay
    lda BufferPositions,y
    sta BufferPointer
    lda BufferPositions + 1,y
    sta BufferPointer + 1
    ldy #0

    ;; TODO
    ;; Also: TR10 (D4040)
    Loop:
    lda CommandBuffer,x
    sta (BufferPointer),y
    iny
    beq Return
    inx
    cpx StringEnd
    bcc Loop

    ;; TODO
    ;; Also: TR20 (D4040)
    Return:
    rts
.endproc

;; TODO
;; Also: FNDLMT (D4040)
.proc FindNameEnd
    lda #0
    sta StringLength
    txa
    pha

    ;; TODO
    ;; Also: FL05 (D4040)
    Next:
    lda CommandBuffer,x
    cmp #','
    beq Done
    cmp #'='
    beq Done
    inc StringLength
    inx
    lda #15
    cmp StringLength
    bcc Done
    cpx CommandLength
    bcc Next

    ;; TODO
    ;; Also: FL10 (D4040)
    Done:
    stx StringEnd
    pla
    tax
    rts
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: GETNAM (D4040)
.proc NextLine
    lda SecondaryAddress
    pha
    lda Channel
    pha
    jsr BuildLine
    pla
    sta Channel
    pla
    sta SecondaryAddress
    rts
.endproc

;; TODO
;; Also: GNSUB (D4040)
.proc BuildLine
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr Files::FindReadChannel
    jsr Files::GetPointer
    lda EntryFound
    bpl More
    lda DriveSearchFlag
    bne Pending
    jsr FreeLine
    clc
    jmp TbdGn45

    ;; TODO
    ;; Also: GN05 (D4040)
    More:
    lda DriveSearchFlag
    beq Entry

    ;; TODO
    ;; Also: GN050 (D4040)
    Pending:
    dec DriveSearchFlag
    bne Header
    dec DriveSearchFlag
    jsr ToggleDrive
    jsr FreeLine
    sec
    jmp ToggleDrive

    ;; TODO
    ;; Also: GN051 (D4040)
    Header:
    lda #0
    sta BlockTotal + 1
    sta DriveSearchFlag
    jsr HeaderLine
    sec
    rts

    ;; TODO
    ;; Also: GN10 (D4040)
    Entry:
    ldx #BLOCK_COUNT_END
    ldy #29
    lda (BufferPointer),y
    sta BlockTotal + 1
    beq Low
    ldx #BLOCK_COUNT_END - 2

    ;; TODO
    ;; Also: GN12 (D4040)
    Low:
    dey
    lda (BufferPointer),y
    sta BlockTotal
    cpx #BLOCK_COUNT_END - 2
    beq Type
    cmp #10
    bcc Type
    dex
    cmp #100
    bcc Type
    dex

    ;; TODO
    ;; Also: GN14 (D4040)
    Type:
    jsr BlankLine
    lda (BufferPointer),y
    pha
    asl a
    bpl TypeLetters
    lda #'<'
    sta ListingLine + 1,x

    ;; TODO
    ;; Also: GN15 (D4040)
    TypeLetters:
    pla
    and #$F
    tay
    lda TypeThirdLetters,y
    sta ListingLine,x
    dex
    lda TypeSecondLetters,y
    sta ListingLine,x
    dex
    lda TypeFirstLetters,y
    sta ListingLine,x
    dex
    dex
    bcs Name
    lda #'*'
    sta ListingLine + 1,x

    ;; TODO
    ;; Also: GN20 (D4040)
    Name:
    lda #$A0
    sta ListingLine,x
    dex
    ldy #18

    ;; TODO
    ;; Also: GN22 (D4040)
    NameCharacters:
    lda (BufferPointer),y
    sta ListingLine,x
    dex
    dey
    cpy #3
    bcs NameCharacters
    lda #'"'
    sta ListingLine,x

    ;; TODO
    ;; Also: GN30 (D4040)
    Quote:
    inx
    cpx #$20
    bcs CloseQuote
    lda ListingLine,x
    cmp #'"'
    beq CloseQuote
    cmp #$A0
    bne Quote

    ;; TODO
    ;; Also: GN35 (D4040)
    CloseQuote:
    lda #'"'
    sta ListingLine,x

    ;; TODO
    ;; Also: GN37 (D4040)
    Unshift:
    inx
    cpx #$20
    bcs NextEntry
    lda #$7F
    and ListingLine,x
    sta ListingLine,x
    bpl Unshift

    ;; TODO
    ;; Also: GN40 (D4040)
    NextEntry:
    jsr FindFile::Next
    sec

    ;; TODO
    ;; Also: GN45 (D4040)
    TbdGn45:
    rts
.endproc

;; TODO
;; Also: BLKNB (D4040)
.proc BlankLine
    ldy #LISTING_TEXT_LENGTH
    lda #$20

    ;; TODO
    ;; Also: BLKNB1 (D4040)
    Loop:
    sta ListingLine - 1,y
    dey
    bne Loop
    rts
.endproc

;; TODO
;; Also: NEWDIR (D4040)
.proc HeaderLine
    jsr BlankLine
    lda #$FF
    sta Temporary
    ldx DriveNumber
    stx BlockTotal
    lda #0
    sta BlockTotal + 1
    lda BamPages,x
    sta BufferPointer + 1
    lda #$90
    sta BufferPointer
    ldy #22

    ;; TODO
    ;; Also: ND10 (D4040)
    TbdNd10:
    lda (BufferPointer),y
    cmp #$A0
    bne Store
    lda #'1'
    .byte $2C

    ;; TODO
    ;; Also: ND15 (D4040)
    Next:
    lda (BufferPointer),y
    cmp #$A0
    bne Store
    lda #$20

    ;; TODO
    ;; Also: ND20 (D4040)
    Store:
    sta ListingLine + 2,y
    dey
    bpl Next
    lda #$12
    sta ListingLine
    lda #'"'
    sta ListingLine + 1
    sta ListingLine + 18
    lda #$20
    sta ListingLine + 19
    rts
.endproc

;; TODO
;; Also: MSGFRE (D4040)
.proc FreeLine
    jsr BlankLine
    ldy #BLOCKS_FREE_LENGTH - 1

    ;; TODO
    ;; Also: MSG1 (D4040)
    Loop:
    lda FreeText,y
    sta ListingLine,y
    dey
    bpl Loop
    jmp Bam::CopyFreeBlocks
.endproc

;; TODO
;; Also: FREMSG (D4040)
FreeText:
    .byte "BLOCKS FREE."
.endscope

.scope Commands continued

;; TODO
;; Also: NEW (D4040)
.proc New
    jsr SetFirstDrive
    lda FileNameDrive
    bpl Drive
    lda #ERROR_INVALID_NAME
    jmp Fail

    ;; TODO
    ;; Also: N101 (D4040)
    Drive:
    and #1
    sta DriveNumber
    jsr TurnOnActivityLed
    jsr Bam::SetPointer
    lda DriveNumber
    asl a
    tax
    ldy FileNameStart + 1
    cpy CommandLength
    beq Clear
    lda CommandBuffer,y
    sta DiskId,x
    lda CommandBuffer + 1,y
    sta DiskId + 1,x
    lda #1
    sta Track
    jsr Format
    jmp Build

    ;; TODO
    ;; Also: N108 (D4040)
    Clear:
    jsr Bam::InitializeDrive
    ldy #2
    lda (BamPointer),y
    cmp FormatType
    beq Build
    jmp Jobs::VersionError

    ;; TODO
    ;; Also: N110 (D4040)
    Build:
    lda #0
    tay

    ;; TODO
    ;; Also: N111 (D4040)
    TbdN111:
    sta (BamPointer),y
    iny
    bne TbdN111
    lda DriveNumber
    clc
    adc #BAM_BUFFER
    sta JobNumber
    asl a
    tax
    lda #$90
    sta BufferPositions,x
    ldy #1
    sty Sector
    lda #$FF
    sta (BamPointer),y
    lda #18
    sta Track
    jsr Jobs::WriteTrackSector
    jsr Bam::BuildEmpty
    ldy #2
    lda FormatType
    sta (BamPointer),y
    jsr Bam::MarkUsed
    dec Sector
    jsr Bam::MarkUsed
    ldy JobNumber
    ldx FileNameStart
    lda #27
    jsr CopyName
    ldy #$12
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta (BufferPointer),y
    iny
    lda DiskId + 1,x
    sta (BufferPointer),y
    iny
    iny
    lda #DOS_VERSION + $30
    sta (BufferPointer),y
    iny
    lda FormatType
    sta (BufferPointer),y
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; TODO
;; Also: SCRTCH (D4040)
.proc Scratch
    jsr TakeType
    jsr SetDrives
    jsr Directory::ChooseDrives
    lda #0
    sta Work0
    jsr Directory::FindFile::First
    bmi Done

    ;; TODO
    ;; Also: SC15 (D4040)
    Match:
    jsr Files::TestEntryOpen
    bcc NextMatch
    ldy #0
    lda (BufferPointer),y
    and #$40
    bne NextMatch
    jsr Directory::DeleteEntry
    ldy #19
    lda (BufferPointer),y
    beq Chain
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    jsr Bam::FreeChain

    ;; TODO
    ;; Also: SC17 (D4040)
    Chain:
    ldx EntryFound
    lda #$20
    and FileNameDrive,x
    bne Count
    lda FileNameTrack,x
    and #$7F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr Bam::FreeChain

    ;; TODO
    ;; Also: SC20 (D4040)
    Count:
    inc Work0

    ;; TODO
    ;; Also: SC25 (D4040)
    NextMatch:
    jsr Directory::FindFile
    bpl Match

    ;; TODO
    ;; Also: SC30 (D4040)
    Done:
    lda Work0
    sta Track
    lda #1
    ldy #0
    jmp Finish::Report
.endproc

.endscope

.scope Bam continued

;; TODO
;; Also: DELFIL (D4040)
.proc FreeChain
    jsr MarkFree
    jsr Files::OpenInternalRead

    ;; TODO
    ;; Also: DEL2 (D4040)
    Next:
    lda #0
    jsr Files::SetPointer
    jsr Files::ReadByte
    sta Track
    jsr Files::ReadByte
    sta Sector
    lda Track
    bne FreeNext
    jsr WriteForChannel
    jmp Files::FreeChannel

    ;; TODO
    ;; Also: DEL1 (D4040)
    FreeNext:
    jsr MarkFree
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: DELDIR (D4040)
.proc DeleteEntry
    ldy #0
    tya
    sta (BufferPointer),y
    jsr Files::WriteBuffer
    jmp Jobs::Wait
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: DUPLCT (D4040)
.proc Duplicate
    jsr ParseEquals
    lda FileNameDrive + 1
    sta DriveNumber
    lda #LED_DRIVE0 + LED_DRIVE1
    ora Riot2PortB
    sta Riot2PortB
    jsr Bam::InitializeDrive
    jsr Bam::SetPointer
    ldy #2
    lda (BamPointer),y
    cmp FormatType
    beq TbdDup1
    jmp Jobs::VersionError

    ;; TODO
    ;; Also: DUP1 (D4040)
    TbdDup1:
    jsr Directory::ToggleDrive
    asl a
    tay
    eor #2
    tax
    lda DiskId,x
    sta DiskId,y
    lda DiskId + 1,x
    sta DiskId + 1,y
    jsr Bam::SetPointer
    ldy #2
    lda FormatType
    sta (BamPointer),y
    jsr Files::FreeDriveChannels
    lda #1
    sta Track
    jsr Format

    ;; TODO
    ;; Also: CPYD1 (D4040)
    TbdCpyd1:
    lda Track
    jsr SectorsOnTrack
    sta Sector
    dec Sector
    jsr CopyTrack
    inc Track
    lda Track
    cmp #TrackLimit
    bne TbdCpyd1
    jsr Bam::InitializeDrive
    jmp Finish
.endproc

;; TODO
;; Also: CPYTRK (D4040)
.proc CopyTrack
    jsr SetCopyHeaders
    jsr ReadCopyBlocks
    jsr WriteCopyBlocks
    lda Sector
    bpl CopyTrack
    rts
.endproc

;; TODO
;; Also: SETRH (D4040)
.proc SetCopyHeaders
    lda DriveNumber
    eor #1
    sta JobCommand

    ;; TODO
    ;; Also: SETR5 (D4040)
    TbdSetr5:
    lda #10
    sta Temporary + 2

    ;; TODO
    ;; Also: SETR3 (D4040)
    TbdSetr3:
    lda Temporary + 2
    jsr Jobs::SetHeader::ForBuffer
    dec Sector
    bmi TbdSetr6
    dec Temporary + 2
    bpl TbdSetr3
    inc Temporary + 2

    ;; TODO
    ;; Also: SETR6 (D4040)
    TbdSetr6:
    rts
.endproc

;; TODO
;; Also: READS (D4040)
.proc ReadCopyBlocks
    lda JobCommand
    ora #JOB_READ
    sta JobCommand
    ldx Temporary + 2

    ;; TODO
    ;; Also: READS1 (D4040)
    TbdReads1:
    lda JobCommand
    jsr Jobs::Start
    cpx #10
    beq TbdReads8
    inx
    bne TbdReads1

    ;; TODO
    ;; Also: READS8 (D4040)
    TbdReads8:
    ldx Temporary + 2

    ;; TODO
    ;; Also: READS3 (D4040)
    TbdReads3:
    jsr Jobs::Wait

    ;; TODO
    ;; Also: READ10 (D4040)
    TbdRead10:
    cpx #10
    beq TbdRead15
    inx
    bne TbdReads3

    ;; TODO
    ;; Also: READ15 (D4040)
    TbdRead15:
    rts
.endproc

;; TODO
;; Also: WRITES (D4040)
.proc WriteCopyBlocks
    lda #JOB_WRITE
    ora DriveNumber
    sta JobCommand
    ldx Temporary + 2

    ;; TODO
    ;; Also: WRIT0 (D4040)
    TbdWrit0:
    jsr Jobs::Start

    ;; TODO
    ;; Also: WRIT30 (D4040)
    TbdWrit30:
    cpx #10
    beq TbdWrit5
    inx
    bne TbdWrit0

    ;; TODO
    ;; Also: WRIT5 (D4040)
    TbdWrit5:
    ldx Temporary + 2

    ;; TODO
    ;; Also: WRIT10 (D4040)
    TbdWrit10:
    jsr Jobs::Wait

    ;; TODO
    ;; Also: WRIT15 (D4040)
    TbdWrit15:
    cpx #10
    beq TbdWrit20
    inx
    bne TbdWrit10

    ;; TODO
    ;; Also: WRIT20 (D4040)
    TbdWrit20:
    rts
.endproc

;; TODO
;; Also: FORMAT (D4040)
.proc Format
    ldy #0

    ;; TODO
    ;; Also: FMT102 (D4040)
    TbdFmt102:
    lda FormatCode,y
    sta Buffers,y
    lda FormatCode + 256,y
    sta Buffers + 256,y
    lda FormatCode + 512,y
    sta Buffers + 512,y
    iny
    bne TbdFmt102
    lda #0
    jsr Jobs::SetHeader::ForBuffer
    lda DriveNumber
    ora #JOB_EXECUTE
    sta JobQueue

    ;; TODO
    ;; Also: FMT105 (D4040)
    Wait:
    lda JobQueue
    bmi Wait
    cmp #1
    beq Return
    lda #3
    ldx #0
    jmp Errors::JobError

    ;; TODO
    ;; Also: FMT110 (D4040)
    Return:
    rts
.endproc

;; TODO
;; Also: DSKCPY (D4040)
.proc Copy
    jsr FindColon
    bne Parse
    jsr ParseEquals
    lda #'*'
    ldx #39
    stx FileNameStart + 1
    sta CommandBuffer,x
    inx
    stx CommandLength
    ldx #1
    stx FirstStreamEnd
    inx
    stx SecondStreamEnd
    jmp CopyAllFiles::FirstFile

    ;; TODO
    ;; Also: DX0000 (D4040)
    Parse:
    jsr ParseNames::AfterColon

    ;; TODO
    ;; Also: DX0005 (D4040)
    TbdDx0005:
    jsr SetDrives
    lda Structure
    and #%01010101
    bne NoPatterns
    ldx FileNameStart
    lda CommandBuffer,x
    cmp #'*'
    bne NoPatterns
    ldx #1
    stx FirstStreamEnd
    inx
    stx SecondStreamEnd
    jmp CopyAllFiles

    ;; TODO
    ;; Also: DX0010 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; TODO
    ;; Also: DX0020 (D4040)
    NoPatterns:
    lda Structure
    and #%11011001
    bne BadSyntax
    jmp CopyFiles
.endproc

;; TODO
;; Also: PRSEQ (D4040)
.proc ParseEquals
    lda #'='
    jsr ScanFor
    bne TbdX0020

    ;; TODO
    ;; Also: X0015 (D4040)
    TbdX0015:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; TODO
    ;; Also: X0020 (D4040)
    TbdX0020:
    lda CommandBuffer,y
    jsr DriveDigit
    bmi TbdX0015
    sta FileNameDrive + 1
    dey
    dey
    lda CommandBuffer,y
    jsr DriveDigit
    bmi TbdX0015
    cmp FileNameDrive + 1
    beq TbdX0015
    sta FileNameDrive
    rts
.endproc

;; TODO
;; Also: CPYDTD (D4040)
.proc CopyAllFiles
    lda FileNameStart + 1
    sta Temporary
    ldy #40
    ldx CommandLength
    sty CommandLength

    ;; TODO
    ;; Also: MOVLP1 (D4040)
    TbdMovlp1:
    dey
    dex
    lda CommandBuffer,x
    sta CommandBuffer,y
    cpx Temporary
    bne TbdMovlp1
    sty FileNameStart + 1

    ;; TODO
    ;; Also: MOVLP2 (D4040)
    FirstFile:
    jsr Directory::ChooseDrives
    jsr SetUpCopyAll
    jsr Directory::FindFile::First
    bpl TbdFixit
    bmi TbdEndit

    ;; TODO
    ;; Also: EXLP0 (D4040)
    NextFile:
    pla
    sta Directory::SearchSector
    pla
    sta FileNameStart + 1
    pla
    sta Directory::LastBlock
    pla
    sta Directory::EntriesLeft
    pla
    sta EntryOffset
    pla
    sta Directory::Found
    pla
    sta FreeEntryIndex
    pla
    sta Directory::DriveSearchFlag

    ;; TODO
    ;; Also: EXLP1 (D4040)
    TbdExlp1:
    jsr SetUpCopyAll
    jsr Directory::FindFile
    bpl TbdFixit

    ;; TODO
    ;; Also: ENDIT (D4040)
    TbdEndit:
    jmp Finish

    ;; TODO
    ;; Also: FIXIT (D4040)
    TbdFixit:
    lda Directory::DriveSearchFlag
    pha
    lda FreeEntryIndex
    pha
    lda Directory::Found
    pha
    lda EntryOffset
    pha
    lda Directory::EntriesLeft
    pha
    lda Directory::LastBlock
    pha
    lda FileNameStart + 1
    pha
    lda Directory::SearchSector
    pha

    ;; TODO
    ;; Also: EXLP2 (D4040)
    TbdExlp2:
    jsr CopyEntryName
    lda #1
    sta FirstStreamEnd
    sta SecondStreamEnd
    jsr Directory::FindAll
    lda #1
    sta FirstStreamEnd
    lda #2
    sta SecondStreamEnd
    jsr CreateCopy
    jmp NextFile
.endproc

;; TODO
;; Also: TRFNME (D4040)
.proc CopyEntryName
    ldy #3
    sty FileNameStart

    ;; TODO
    ;; Also: TRF0 (D4040)
    TbdTrf0:
    lda (BufferPointer),y
    sta CommandBuffer,y
    iny
    cpy #19
    bne TbdTrf0
    rts
.endproc

;; TODO
;; Also: PUPS1 (D4040)
.proc SetUpCopyAll
    lda #0
    .if REVISION = 2
    sta RecordSize
    .endif
    sta DriveSearches
    sta FileNameTrack
    sta FileNameTrack + 1
    lda FileNameDrive + 1
    and #1
    sta DriveNumber
    ora #1
    sta FreeEntrySector
    lda FileNameStart + 1
    sta FileNameStart
    rts
.endproc

;; TODO
;; Also: COPY (D4040)
.proc CopyFiles
    jsr Directory::FindAll
    lda SecondStreamEnd
    cmp #3
    bcc ToNew
    lda FileNameDrive
    cmp FileNameDrive + 1
    bne ToNew
    lda FileNameEntry
    cmp FileNameEntry + 1
    bne ToNew
    jsr CheckSources
    lda #1
    sta SecondStreamStart
    jsr OpenSource
    jsr Files::ChannelType
    beq Mismatch
    cmp #TYPE_PROGRAM
    bne Append

    ;; TODO
    ;; Also: COP01 (D4040)
    Mismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jsr Fail

    ;; TODO
    ;; Also: COP05 (D4040)
    Append:
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    lda SecondaryChannels + INTERNAL_READ_SECONDARY
    sta SecondaryChannels + INTERNAL_WRITE_SECONDARY
    lda #$FF
    sta SecondaryChannels + INTERNAL_READ_SECONDARY
    jsr Files::Append
    ldx #2
    jsr CreateCopy::CopySources
    jmp Finish

    ;; TODO
    ;; Also: COP10 (D4040)
    ToNew:
    jsr CreateCopy
    jmp Finish
.endproc

;; TODO
;; Also: CY (D4040)
.proc CreateCopy
    jsr CheckFiles
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr Files::OpenInternalWrite
    jsr Directory::AddEntry
    ldx FirstStreamEnd

    ;; TODO
    ;; Also: CY10 (D4040)
    CopySources:
    stx SecondStreamStart
    jsr OpenSource
    lda #CHANNEL_MORE
    sta MoreBytes
    jmp NextByte

    ;; TODO
    ;; Also: CY15 (D4040)
    Put:
    jsr Files::AcceptInternalByte

    ;; TODO
    ;; Also: CY20 (D4040)
    NextByte:
    jsr GetInternalByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Put
    jsr Files::ChannelType
    beq NextFile
    jsr Files::AcceptInternalByte

    ;; TODO
    ;; Also: CY30 (D4040)
    NextFile:
    ldx SecondStreamStart
    inx
    cpx SecondStreamEnd
    bcc CopySources
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp Files::CloseChannel
.endproc

;; TODO
;; Also: OPIRFL (D4040)
.proc OpenSource
    ldx SecondStreamStart
    lda FileNameDrive,x
    and #1
    sta DriveNumber
    lda #18
    sta Track
    lda FileNameEntry,x
    and #$1F
    sta Sector
    jsr Files::OpenInternalRead
    ldx SecondStreamStart
    lda FileNameEntry,x
    and #$E0
    ora #2
    jsr Files::SetPointer
    ldx SecondStreamStart
    lda FileNameDrive,x
    and #TYPE_MASK
    lsr a
    sta FileType
    lda #0
    sta RecordSize
    jsr Files::OpenRead
    ldy #1
    jsr Files::ChannelType
    beq SetPointer
    iny

    ;; TODO
    ;; Also: OPIR10 (D4040)
    SetPointer:
    tya
    jmp Files::SetPointer
.endproc

;; TODO
;; Also: GIBYTE (D4040)
.proc GetInternalByte
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress

    ;; TODO
    ;; Also: GCBYTE (D4040)
    AnyChannel:
    jsr Files::ReadChannelByte
    sta DataByte
    ldx Channel
    lda ChannelStatus,x
    and #CHANNEL_MORE
    sta MoreBytes
    bne Return
    jsr Files::ChannelType
    beq Return
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag

    ;; TODO
    ;; Also: GIB20 (D4040)
    Return:
    rts
.endproc

;; TODO
;; Also: RENAME (D4040)
.proc Rename
    jsr SetDrives
    lda FileNameDrive + 1
    and #1
    sta FileNameDrive + 1
    cmp FileNameDrive
    beq LookUp
    ora #$80

    ;; TODO
    ;; Also: RN10 (D4040)
    LookUp:
    sta FileNameDrive
    jsr Directory::FindAll
    jsr CheckFiles
    lda FileNameDrive + 1
    and #1
    sta DriveNumber
    lda FileNameEntry + 1
    pha
    and #$1F
    sta Sector
    jsr Files::ReadBlock
    jsr Jobs::Wait
    pla
    and #$E0
    ora #5
    jsr Files::SetPointer
    jsr Files::GetActiveBuffer
    tay
    ldx FileNameStart
    lda #16
    jsr CopyName
    jsr Files::WriteBuffer
    jsr Jobs::Wait
    jmp Finish
.endproc

;; TODO
;; Also: CHKIN (D4040)
.proc CheckSources
    lda FileNameDrive + 1
    and #TYPE_MASK
    lsr a
    sta FileType
    ldx SecondStreamEnd

    ;; TODO
    ;; Also: CK10 (D4040)
    Next:
    dex
    cpx FirstStreamEnd
    bcc Return
    lda FileNameTrack,x
    and #$7F
    bne Next
    lda #ERROR_FILE_NOT_FOUND
    jmp Fail

    ;; TODO
    ;; Also: CK20 (D4040)
    Return:
    rts
.endproc

;; TODO
;; Also: CHKIO (D4040)
.proc CheckFiles
    jsr CheckSources

    ;; TODO
    ;; Also: CK25 (D4040)
    Test:
    lda FileNameTrack,x
    and #$7F
    beq Next
    lda #ERROR_FILE_EXISTS
    jmp Fail

    ;; TODO
    ;; Also: CK30 (D4040)
    Next:
    dex
    bpl Test
    rts
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: VERDIR (D4040)
;; Also: VALDAT (D4040)
.proc Validate
    jsr Commands::ParseDriveOnly
    jsr Bam::InitializeDrive
    jsr Bam::SetPointerAndBuildEmpty
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne CheckEntry

    ;; TODO
    ;; Also: VD10 (D4040)
    Finish:
    lda #0
    sta Sector
    lda #18
    sta Track
    jsr MarkFileBlocks
    lda DriveNumber
    jsr Bam::WriteForChannel::TbdMo10
    jmp Commands::Finish

    ;; TODO
    ;; Also: VD15 (D4040)
    ClosedFile:
    iny
    lda (BufferPointer),y
    pha
    iny
    lda (BufferPointer),y
    pha
    ldy #19
    lda (BufferPointer),y
    beq DataBlocks
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    jsr MarkFileBlocks

    ;; TODO
    ;; Also: VD17 (D4040)
    DataBlocks:
    pla
    sta Sector
    pla
    sta Track
    jsr MarkFileBlocks

    ;; TODO
    ;; Also: VD20 (D4040)
    NextFile:
    jsr Search::Again
    beq Finish

    ;; TODO
    ;; Also: VD25 (D4040)
    CheckEntry:
    ldy #0
    lda (BufferPointer),y
    bmi ClosedFile
    jsr DeleteEntry
    jmp NextFile
.endproc

;; TODO
;; Also: MRKBAM (D4040)
.proc MarkFileBlocks
    jsr Bam::SetPointer
    jsr Bam::MarkUsed
    jsr Files::OpenInternalRead

    ;; TODO
    ;; Also: MRK2 (D4040)
    Next:
    lda #0
    jsr Files::SetPointer
    jsr Files::GetByte
    sta Track
    jsr Files::GetByte
    sta Sector
    lda Track
    bne Mark
    jmp Files::FreeChannel

    ;; TODO
    ;; Also: MRK1 (D4040)
    Mark:
    jsr Bam::MarkUsed
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Bam continued

;; TODO
;; Also: NEWMPV (D4040)
.proc SetPointerAndBuildEmpty
    jsr SetPointer
.endproc

;; TODO
;; Also: NEWMAP (D4040)
.proc BuildEmpty
    ldy #0
    lda #18
    sta (BamPointer),y
    iny
    tya
    sta (BamPointer),y
    iny
    iny
    iny

    ;; TODO
    ;; Also: NM10 (D4040)
    NextTrack:
    lda #0
    sta Temporary
    sta Temporary1
    sta Temporary2
    tya
    lsr a
    lsr a
    jsr SectorsOnTrack
    sta (BamPointer),y
    iny
    tax

    ;; TODO
    ;; Also: NM20 (D4040)
    SetBits:
    sec
    rol Temporary
    rol Temporary1
    rol Temporary2
    dex
    bne SetBits

    ;; TODO
    ;; Also: NM30 (D4040)
    StoreBits:
    lda Temporary,x
    sta (BamPointer),y
    iny
    inx
    cpx #3
    bcc StoreBits
    cpy #$90
    bcc NextTrack
    rts
.endproc

.endscope

;; TODO
;; Also: ECHKSM (D4040)
MiddleRomChecksum:
    .if REVISION = 1
    .byte $47
    .else
    .byte $45
    .endif

.scope Commands continued

;; TODO
;; Also: MEM (D4040)
.proc Memory
    lda CommandBuffer + 1
    cmp #'-'
    bne BadSyntax
    lda CommandBuffer + 3
    sta Temporary
    lda CommandBuffer + 4
    sta Temporary + 1
    ldy #0
    lda CommandBuffer + 2
    cmp #'W'
    beq Write
    cmp #'R'
    beq Read
    cmp #'E'
    bne BadSyntax

    ;; TODO
    ;; Also: MEMEX (D4040)
    TbdMemex:
    jmp (Temporary)

    ;; TODO
    ;; Also: MEMRD (D4040)
    Read:
    lda (Temporary),y
    sta DataByte
    lda CommandLength
    cmp #6
    bcc OneByte
    ldx CommandBuffer + 5
    dex
    beq OneByte
    txa
    clc
    adc Temporary
    inc Temporary
    sta ChannelLastByte + MESSAGE_CHANNEL
    lda Temporary
    sta CommandPointer + 2
    lda Temporary + 1
    sta CommandPointer + 3
    jmp Files::NextByte::ErrorReady

    ;; TODO
    ;; Also: M30 (D4040)
    OneByte:
    jsr Files::FindReadChannel
    jmp Files::NextByte::ErrorEnd

    ;; TODO
    ;; Also: MEMERR (D4040)
    BadSyntax:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; TODO
    ;; Also: MEMWRT (D4040)
    ;; Also: M10 (D4040)
    Write:
    lda CommandBuffer + 6,y
    sta (Temporary),y
    iny
    cpy CommandBuffer + 5
    bcc Write
    rts
.endproc

;; TODO
;; Also: USER (D4040)
.proc User
    ldy CommandBuffer + 1
    cpy #'0'
    bne Run

    ;; TODO
    ;; Also: USRINT (D4040)
    Reset:
    lda #<UserCommandVectors
    sta UserVectorsPointer
    lda #>UserCommandVectors
    sta UserVectorsPointer + 1
    rts

    ;; TODO
    ;; Also: US10 (D4040)
    Run:
    jsr UserJump
    jmp Finish
.endproc

;; TODO
;; Also: USREXC (D4040)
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

;; TODO
;; Also: OPNBLK (D4040)
.proc OpenDirect
    ldx CommandLength
    dex
    bne Requested
    lda #1
    jsr GetReadChannel
    jmp SetChannel

    ;; TODO
    ;; Also: OB05 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; TODO
    ;; Also: OB10 (D4040)
    Requested:
    ldy #1
    jsr Commands::BlockParameters::FromY
    ldx FileNameSector
    cpx #BAM_BUFFER
    bcs NoChannel
    lda #0
    sta Temporary
    sta Temporary + 1
    sec

    ;; TODO
    ;; Also: OB15 (D4040)
    Bit:
    rol Temporary
    rol Temporary + 1
    dex
    bpl Bit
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
    lda #0
    jsr GetReadChannel
    ldx Channel
    lda FileNameSector
    sta ChannelBuffer,x

    ;; TODO
    ;; Also: OB30 (D4040)
    SetChannel:
    ldx SecondaryAddress
    lda SecondaryChannels,x
    ora #$40
    sta SecondaryChannels,x
    ldy Channel
    lda #$FF
    sta ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    lda ChannelBuffer,y
    sta ChannelByte,y
    asl a
    tax
    lda #1
    sta BufferPositions,x
    lda #TYPE_DIRECT + TYPE_DIRECT
    sta ChannelFileType,y
    jmp Commands::Finish
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: BLOCK (D4040)
.proc Block
    ldy #0
    ldx #0
    lda #'-'
    jsr ScanFor
    bne Dash

    ;; TODO
    ;; Also: BLK10 (D4040)
    BadCommand:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; TODO
    ;; Also: BLK30 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; TODO
    ;; Also: BLK40 (D4040)
    Dash:
    txa
    bne BadSyntax
    ldx #BLOCK_SUBCOMMAND_COUNT - 1
    lda CommandBuffer,y

    ;; TODO
    ;; Also: BLK50 (D4040)
    Search:
    cmp Subcommands,x
    beq Dispatch
    dex
    bpl Search
    bmi BadCommand

    ;; TODO
    ;; Also: BLK60 (D4040)
    Dispatch:
    txa
    ora #$80
    sta CommandNumber
    jsr BlockParameters
    lda CommandNumber
    asl a
    tax
    lda SubcommandHandlers + 1,x
    sta Temporary + 1
    lda SubcommandHandlers,x
    sta Temporary
    jmp (Temporary)

    ;; TODO
    ;; Also: BCTAB (D4040)
    Subcommands:
    .byte "AFRWEP"

    ;; TODO
    ;; Also: BCJMP (D4040)
    SubcommandHandlers:
    .word BlockAllocate
    .word BlockFree
    .word BlockRead
    .word BlockWrite
    .word BlockExecute
    .word SetBufferPosition
.endproc

;; TODO
;; Also: BLKPAR (D4040)
.proc BlockParameters
    ldy #0
    ldx #0
    lda #':'
    jsr ScanFor
    bne FromY
    ldy #3

    ;; TODO
    ;; Also: BP05 (D4040)
    FromY:
    lda CommandBuffer,y
    cmp #' '
    beq Skip
    cmp #29
    beq Skip
    cmp #','
    bne Number

    ;; TODO
    ;; Also: BP10 (D4040)
    Skip:
    iny
    cpy CommandLength
    bcc FromY
    rts

    ;; TODO
    ;; Also: BP20 (D4040)
    Number:
    jsr ParseNumber
    inc FirstStreamEnd
    ldy SecondStreamStart
    cpx #FILE_NAME_COUNT - 1
    bcc Skip
    bcs Block::BadSyntax
.endproc

;; TODO
;; Also: ASCHEX (D4040)
.proc ParseNumber
    lda #0
    sta Temporary
    sta Temporary + 1
    sta Temporary + 3
    ldx #$FF

    ;; TODO
    ;; Also: AH10 (D4040)
    Digit:
    lda CommandBuffer,y
    cmp #$40
    bcs Convert
    cmp #$30
    bcc Convert
    and #$F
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

    ;; TODO
    ;; Also: AH20 (D4040)
    Convert:
    sty SecondStreamStart
    clc
    lda #0

    ;; TODO
    ;; Also: AH30 (D4040)
    Place:
    inx
    cpx #3
    bcs Store
    ldy Temporary,x

    ;; TODO
    ;; Also: AH35 (D4040)
    Add:
    dey
    bmi Place
    adc PlaceValues,x
    bcc Add
    clc
    inc Temporary + 3
    bne Add

    ;; TODO
    ;; Also: AH40 (D4040)
    Store:
    pha
    ldx FirstStreamEnd
    lda Temporary + 3
    sta FileNameTrack,x
    pla
    sta FileNameSector,x
    rts
.endproc

;; TODO
;; Also: DECTAB (D4040)
PlaceValues:
    .byte 1, 10, 100
;; TODO
;; Also: BLKFRE (D4040)
.proc BlockFree
    jsr CheckBlock
    jsr Bam::MarkFree
    jmp Finish
.endproc

;; TODO
;; Also: BLKALC (D4040)
.proc BlockAllocate
    jsr CheckBlock
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1

    ;; TODO
    ;; Also: BA10 (D4040)
    TbdBa10:
    jsr Bam::LoadTrack

    ;; TODO
    ;; Also: BA20 (D4040)
    Search:
    jsr Bam::LoadTrack::ShiftOnce
    bcs Full
    ldx Sector
    inx
    stx Sector
    stx ErrorFlash
    cpx Work0
    bcc Search
    lda #0
    sta Sector
    ldx Track
    inx
    stx Track
    cpx #36
    bcs Taken
    jsr CheckBlock::TbdBt05
    jmp TbdBa10

    ;; TODO
    ;; Also: BA30 (D4040)
    Taken:
    sta Track

    ;; TODO
    ;; Also: BA35 (D4040)
    TbdBa35:
    lda #ERROR_NO_BLOCK
    jmp Errors::Abort

    ;; TODO
    ;; Also: BA40 (D4040)
    Full:
    ldx ErrorFlash
    bne TbdBa35
    jsr Bam::MarkUsed
    jmp Finish
.endproc

;; TODO
;; Also: BLKRD2 (D4040)
.proc FetchBlock
    jsr CheckChannelBlock
    jmp Jobs::ReadTrackSector
.endproc

;; TODO
;; Also: GETSIM (D4040)
.proc PeekByte
    jsr Files::BufferIndexes
    lda (BufferPositions,x)
    rts
.endproc

;; TODO
;; Also: BLKRD3 (D4040)
.proc FetchCountedBlock
    jsr FetchBlock
    lda #0
    jsr Files::SetPointer
    jsr PeekByte
    sta ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    rts
.endproc

;; TODO
;; Also: BLKRD (D4040)
.proc BlockRead
    jsr FetchCountedBlock
    jsr Files::NextByte::NextRandom
    jmp Finish
.endproc

;; TODO
;; Also: UBLKRD (D4040)
.proc UserRead
    jsr BlockParameters
    jsr FetchCountedBlock
    lda ChannelLastByte,y
    sta ChannelByte,y
    lda #$FF
    sta ChannelLastByte,y
    jmp Finish
.endproc

;; TODO
;; Also: BLKWT (D4040)
.proc BlockWrite
    jsr CheckChannelBlock
    jsr Files::GetPointer
    tay
    dey
    cmp #2
    bcs SetCount
    ldy #1

    ;; TODO
    ;; Also: BW10 (D4040)
    SetCount:
    lda #0
    jsr Files::SetPointer
    tya
    jsr Files::PutByte
    txa
    pha

    ;; TODO
    ;; Also: BW20 (D4040)
    TbdBw20:
    jsr Jobs::WriteTrackSector
    pla
    tax
    .if REVISION = 2
    ldy Channel
    .endif
    jsr Files::NextByte::RandomAtPointer
    jmp Finish
.endproc

;; TODO
;; Also: UBLKWT (D4040)
.proc UserWrite
    jsr BlockParameters
    jsr CheckChannelBlock
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; TODO
;; Also: BLKEXC (D4040)
.proc BlockExecute
    jsr FetchBlock
    lda #0

    ;; TODO
    ;; Also: BE05 (D4040)
    TbdBe05:
    sta Temporary
    ldx JobNumber
    lda BufferPages,x
    sta Temporary + 1
    jsr Call
    jmp Finish

    ;; TODO
    ;; Also: BE10 (D4040)
    Call:
    jmp (Temporary)
.endproc

;; TODO
;; Also: BLKPTR (D4040)
.proc SetBufferPosition
    jsr FindBlockChannel
    lda JobNumber
    asl a
    tax
    lda FileNameSector + 1
    sta BufferPositions,x
    jsr Files::BufferIndexes
    jsr Files::NextByte::RandomAtPointer
    jmp Finish
.endproc

;; TODO
;; Also: BUFTST (D4040)
.proc FindBlockChannel
    ldx NameIndex
    inc NameIndex
    lda FileNameSector,x
    tay
    dey
    dey
    cpy #BAM_BUFFER
    bcc Valid

    ;; TODO
    ;; Also: BT15 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Fail

    ;; TODO
    ;; Also: BT20 (D4040)
    Valid:
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcs NoChannel
    jsr Files::GetActiveBuffer
    sta JobNumber
    rts
.endproc

;; TODO
;; Also: BKOTST (D4040)
.proc CheckChannelBlock
    jsr FindBlockChannel
.endproc

;; TODO
;; Also: BLKTST (D4040)
.proc CheckBlock
    ldx NameIndex
    lda FileNameSector,x
    and #1
    sta DriveNumber
    lda FileNameSector + 2,x
    sta Sector
    lda FileNameSector + 1,x
    sta Track

    ;; TODO
    ;; Also: BT05 (D4040)
    TbdBt05:
    jsr Jobs::CheckTrackSector
    sta Work0
    jmp TurnOnActivityLed
.endproc

.endscope

