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

;; Where the listing loads, written in its first two bytes as a program file's load address is: $0401 is where a PET
;; keeps its BASIC program, so LOAD "$" puts the listing where LIST finds it.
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

;; The most characters a file's name has.
NAME_LENGTH = 16

;; The offset of the file's name in an entry, its <NAME_LENGTH> characters padded with shifted spaces ($A0).
ENTRY_NAME = 3

;; The offset after the last character of an entry's name.
ENTRY_NAME_END = ENTRY_NAME + NAME_LENGTH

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
;; In: DriveNumber = the drive, Track = the block's track, Sector = its sector
;; Out: carry = set when the block was already free, clear when it was marked free; BamPointer = the drive's BAM,
;;   X = the sector's bit in <BitMasks>, Y = the offset of the track's count, or of the bit's byte when the block was
;;   already free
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

    ;; Returns: carry set when the block was already free, clear after the count's ADC.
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
;; error lights it (<Errors::Recover>), and it stays lit until the next command starts (<Errors::SetOk>), the
;; error channel's message has been read, or UI or U9 reinitializes the DOS.
;; Out: Riot2PortB = the error LED's bit clear
;; Keeps: X, Y
;; Also: ERROFF (D4040)
.proc TurnOffErrorLed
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
    ;; Revision 1 jumps to the refill, whose end returns the byte as <DataByte>. But the refill reads the
    ;; directory, and when it goes on to the next directory block, <Files::FollowLink> reads through
    ;; <Files::ReadByte>, which stores the last byte of the block just left (the high byte of its eighth entry's block
    ;; count) in <DataByte>. The listing's byte, the 0 that ends the buffer's last line, is then replaced by that
    ;; byte: harmless while it is 0, but a file of 256 blocks or more in that place corrupts the line BASIC loads.
    ;; Revision 2 pushes A across the refill: the 0 the test above left, which is the byte, since a full buffer always
    ;; ends with a line's 0.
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

;; The bytes of a track's entry in the BAM: its count of free sectors, then three bytes of bits. A track's entry starts
;; at the track times this.
TRACK_ENTRY_SIZE = 4

;; The offset of the disk's format letter in the BAM sector, after the link to the directory's first block. A write to
;; a disk whose letter is not <FormatType> fails with 73 (<Jobs::Start>).
FORMAT_OFFSET = 2

;; Adds up the free blocks of <DriveNumber>'s disk, from the free count of each track in its BAM (<BamPages>), and puts
;; the sum in <BlockTotal>. The directory track, 18, is left out, as the directory's own: the listing's `BLOCKS FREE`
;; counts only the blocks a file can have.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks, low byte then high; A = the low byte, X = the high, Temporary = the BAM's address
;; Also: NUMFRE (D4040)
.proc CopyFreeBlocks
    ; Temporary points at the drive's BAM, and Y at track 1's count; X and A are the sum.
    ldx DriveNumber
    lda BamPages,x
    sta Temporary + 1
    ldy #TRACK_ENTRY_SIZE
    lda #0
    sta Temporary
    tax

    ;; Adds the track's count, carrying into X.
    ;; Also: NUMF1 (D4040)
    Add:
    clc
    adc (Temporary),y
    bcc NextTrack
    inx

    ;; On to the next track's count, past the directory track, to the last track.
    ;; Also: NUMF2 (D4040)
    NextTrack:
    iny
    iny
    iny
    iny
    cpy #Directory::DIRECTORY_TRACK * TRACK_ENTRY_SIZE
    beq NextTrack
    cpy #TRACK_LIMIT * TRACK_ENTRY_SIZE
    bne Add
    sta BlockTotal
    stx BlockTotal + 1
    rts
.endproc

.endscope

.scope Commands continued

;; A carriage return with bit 7 set, which the scan for a command's second names looks for to read the rest of the
;; string: a command line has none, so nothing ends the scan early.
SHIFTED_RETURN = $8D

;; Runs the string in <CommandBuffer>, which the PET sent to the command channel, or which came with an OPEN as a file
;; name. It first sets the error channel to 00, OK. A string that came with an OPEN on a data channel (bit 7 of
;; <SecondaryCommand> set, and a secondary address other than 15) is a file name, and goes to <Files::Open>. Any other
;; is a command: its first letter is looked up in <CommandLetters>, R, S and N have their names parsed first
;; (<ParseNames>), and the handler is reached through <CommandRoutinesLow> and <CommandRoutinesHigh>. Each handler ends
;; the command itself, usually with <Finish>.
;; In: CommandPointer = the string's length (its low byte, the command buffer's count)
;; Errors: 31 = SYNTAX ERROR, the letter is not a command's, through <Fail>; and each command's own
;; Also: PARSXQ (D4040)
.proc Execute
    jsr Errors::SetOk
    lda SecondaryCommand
    bpl CommandChannel
    and #$F
    cmp #COMMAND_SECONDARY
    beq CommandChannel
    jmp Files::Open

    ;; A command: the tables are cleared and the length set (<Prepare>), and the first letter goes to <Character>.
    ;; Also: PS05 (D4040)
    CommandChannel:
    jsr Prepare
    lda (CommandPointer),y
    sta Character
    ldx #COUNT - 1

    ;; Looks for the letter in <CommandLetters>, from the last; none matches, and the command is a 31 SYNTAX ERROR.
    ;; Also: PS10 (D4040)
    Search:
    lda CommandLetters,x
    cmp Character
    beq Found
    dex
    bpl Search
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; Found: <CommandNumber> = the command's index. From <FIRST_PARSED> on (R, S, N) the names are parsed first.
    ;; Also: PS20 (D4040)
    Found:
    stx CommandNumber
    cpx #FIRST_PARSED
    bcc Dispatch
    jsr ParseNames

    ;; Jumps to the handler's address from <CommandRoutinesLow> and <CommandRoutinesHigh>, through <Temporary>.
    ;; Also: PS30 (D4040)
    Dispatch:
    ldx CommandNumber
    lda CommandRoutinesLow,x
    sta Temporary
    lda CommandRoutinesHigh,x
    sta Temporary + 1
    jmp (Temporary)
.endproc

;; Ends a command successfully. If <PendingError> holds an error that a command left pending, <Fail> ends it with that
;; error instead; otherwise the message is 00, OK, with track 0 and sector 0. The error LED goes off, <LastDrive> =
;; <DriveNumber>, so that the next name without a drive goes to this drive, <CommandBuffer> is cleared and both internal
;; channels are freed.
;; Entry:
;;   Report = the scratch command ends here, with its message number in A (1, `FILES SCRATCHED`), the count in <Track>
;;     and Y as the sector
;; Errors: the error in <PendingError>, when there is one, through <Fail>
;; Also: ENDCMD (D4040)
.proc Finish
    lda PendingError
    bne Fail
    ldy #0
    tya
    sty Track

    ;; The scratch command ends here: message A with <Track> as the count and Y as the sector. The command buffer's
    ;; count is cleared too.
    ;; Also: SCREND (D4040)
    Report:
    sty Sector
    sty CommandPointer
    jsr Errors::SetMessage
    jsr Errors::TurnOffErrorLed
    lda DriveNumber
    sta LastDrive
    jsr ClearBuffer
    jmp Files::FreeInternalChannels
.endproc

;; Zeroes the <CommandBuffer>'s bytes, all <COMMAND_LENGTH_MAX> of them.
;; Out: CommandBuffer = 0 throughout, A = 0, Y = $FF
;; Keeps: X
;; Also: CLRCB (D4040)
.proc ClearBuffer
    ldy #COMMAND_LENGTH_MAX - 1
    lda #0

    ;; Each byte, from the last.
    ;; Also: CLRB2 (D4040)
    Loop:
    sta CommandBuffer,y
    dey
    bpl Loop
    rts
.endproc

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling in
;; <Errors::Abort>, which lights the error LED, frees the internal channels and goes back to the idle loop. It never
;; returns.
;; In: A = the error number, in BCD
;; Also: CMDERR (D4040)
.proc Fail
    ldy #0
    sty Track
    sty Sector
    ; Does not return: Errors::Abort ends the command.
    jmp Errors::Abort
.endproc

;; Finds the drive of a string that names at most a drive (I, V, and OPEN of "$" read as a file). <FileNameStart> is the
;; place before the ':', where a drive's digit is, or 0 when there is no ':'; then <FindDrive> sets <DriveNumber>.
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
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

    ;; Jumps to <FindDrive>.
    ;; Also: SP10 (D4040)
    ToFindDrive:
    jmp FindDrive
.endproc

;; Scans the string from its start for ':' (<ScanFor>).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
;; Also: PRSCLN (D4040)
.proc FindColon
    ldy #0
    ldx #0
    lda #':'
    jmp ScanFor
.endproc

;; Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in
;; <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. A command's names
;; are two lists ("streams"): those before the '=' and those after it, as in C0:NEW=0:OLD1,0:OLD2.
;;
;; <Structure>'s bit 7 means a pattern ('*' or '?') in the first names, bit 6 more than one first name, bit 5 first
;; names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second names. A bit that the
;; command's byte of <CommandPatterns> forbids is a syntax error.
;; Entry:
;;   AfterColon = with Y past the ':' and X its commas, as <FindColon> leaves them (C comes here)
;;   Equals = with <FileNameStart> set (<Files::LoadDirectory> comes here)
;; Out: X = the command's number, A = 0
;; Errors:
;;   30 = SYNTAX ERROR, the shape is forbidden for the command; <PendingError> holds the clashing bits until
;;     <Errors::Recover> clears it
;;   34 = SYNTAX ERROR, no ':' or a ',' before it
;; Also: TAGCMD (D4040)
.proc ParseNames
    jsr FindColon
    bne AfterColon

    ;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
    ;; Also: TC25 (D4040)
    NoName:
    lda #ERROR_NO_NAME
    jmp Fail

    ;; With Y past the ':' and X its commas, as <FindColon> leaves them (C comes here): <FileNameStart> = the place
    ;; before the ':', where the drive is.
    ;; Also: TC30 (D4040)
    AfterColon:
    dey
    dey
    sty FileNameStart
    txa
    bne NoName

    ;; With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='. Bit 6 if there is more than one
    ;; first name.
    ;; Also: TC35 (D4040)
    Equals:
    lda #'='
    jsr ScanFor
    txa
    beq FirstNames
    lda #%01000000

    ;; Sets <Structure>'s bit 5 and bit 0, with bit 6. <FirstStreamEnd> and <SecondStreamEnd> are the names' count, so
    ;; no second names yet. Bit 7 is set if any had a pattern, and <PatternFlag> is cleared for the second names.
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

    ;; Y = 0 means no '='. Otherwise the second names' start goes into <FileNameStart>, <SecondStreamStart> =
    ;; <FirstStreamEnd>, and the rest of the string is scanned (for <SHIFTED_RETURN>, which is not there);
    ;; <SecondStreamEnd> = the names in all. Bit 3 if they had a pattern.
    ;; Also: TC50 (D4040)
    SecondNames:
    tya
    beq Check
    sta FileNameStart,x
    lda FirstStreamEnd
    sta SecondStreamStart
    lda #SHIFTED_RETURN
    jsr ScanFor
    inx
    stx SecondStreamEnd
    dex
    lda PatternFlag
    beq CountSecond
    lda #%1000

    ;; Bit 2 if there is more than one second name.
    ;; Also: TC60 (D4040)
    CountSecond:
    cpx FirstStreamEnd
    beq SecondGiven
    ora #%0100

    ;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
    ;; Also: TC70 (D4040)
    SecondGiven:
    ora #%0011
    eor Structure
    sta Structure

    ;; <Structure> against the command's byte of <CommandPatterns>: a bit in both is a syntax error. Otherwise returns.
    ;; Also: TC75 (D4040)
    Check:
    lda Structure
    ldx CommandNumber
    and PATTERN_ORIGIN,x
    bne BadSyntax
    rts

    ;; <PendingError> = the clashing bits; 30 SYNTAX ERROR.
    ;; Also: TC80 (D4040)
    BadSyntax:
    sta PendingError
    lda #ERROR_SYNTAX
    jmp Fail
.endproc

;; Scans <CommandBuffer> from Y to <CommandLength> for the character A. On the way it puts the start of each name after
;; a ',' into <FileNameStart>+1,X, and marks the names with '*' or '?' by setting bit 7 of their <FileNameTrack> entry
;; (<PatternFlag> counts the pattern characters, and becomes $80 once one is marked). Each ',' passed adds 1 to X; when
;; X reaches <FILE_NAME_COUNT>-1 the scan stops as if the character were not there. Then <FileNameStart>+1,X =
;; <CommandLength>, the end of the last name.
;; In: A = the character to find, X = the index of the name being scanned, Y = where to start
;; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in + the commas passed;
;;   A = Y
;; Also: PARSE (D4040)
.proc ScanFor
    sta Character

    ;; The next character; the string's end is the not-found case.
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

    ;; '*' or '?': <PatternFlag> counts it.
    ;; Also: PR20 (D4040)
    Pattern:
    inc PatternFlag

    ;; A ',' ends a name: the next one's start goes into <FileNameStart>+1,X, and the name just ended is marked if it
    ;; had a pattern.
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

    ;; X on; at <FILE_NAME_COUNT>-1 names it stops as not found.
    ;; Also: PR28 (D4040)
    NextName:
    inx
    cpx #FILE_NAME_COUNT - 1
    bcc Next

    ;; Not found: Y = 0.
    ;; Also: PR30 (D4040)
    NotFound:
    ldy #0

    ;; The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark.
    ;; Also: PR35 (D4040)
    Found:
    lda CommandLength
    sta FileNameStart + 1,x
    lda PatternFlag
    and #$7F
    beq Return
    lda #$80
    sta FileNameTrack,x

    ;; A = Y, with zero set if it is 0.
    ;; Also: PR40 (D4040)
    Return:
    tya
    rts
.endproc

;; Sets <CommandLength> from the command buffer's count (the low byte of <CommandPointer>), without a RETURN at the end
;; (or one before the last character). More than <COMMAND_LENGTH_MAX> characters is a 32 SYNTAX ERROR, line too long,
;; with <CommandNumber> = $FF; only revision 2 can get one, since revision 1 stores no more than 41 bytes of a command
;; (<Files::AcceptByte>). Then falls into <Prepare::ClearTables>.
;; Entry:
;;   ClearTables = clears the buffer's count, the record size, file type and match type, the name counters,
;;     <PatternFlag> and <PendingError>, and the file name tables; <Files::LoadDirectory> enters here to search by name
;;     alone
;; Out: A = 0, X = 0, Y = 0, CommandPointer = the start of <CommandBuffer> (its low byte cleared)
;; Errors: 32 = SYNTAX ERROR, the command is too long, through <Fail> (in revision 2 only)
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

    ;; No RETURN: the whole count.
    ;; Also: CS07 (D4040)
    Whole:
    iny

    ;; <CommandLength> = Y, and the length is checked.
    ;; Also: CS08 (D4040)
    SetSize:
    sty CommandLength
    cpy #COMMAND_LENGTH_MAX + 1
    ldy #$FF
    bcc ClearTables
    sty CommandNumber
    lda #ERROR_LINE_TOO_LONG
    jmp Fail

    ;; Clears the buffer's count, <RecordSize>, <FileType>, <MatchType>, <NameIndex>, <SecondStreamStart>,
    ;; <FirstStreamEnd>, <SecondStreamEnd>, <PatternFlag> and <PendingError>, and the <FILE_NAME_COUNT> entries of each
    ;; file name table (<FileNameStart>, <FileNameEntry>, <FileNameDrive>, <FileNameTrack> and <FileNameSector>).
    ;; <Files::LoadDirectory> enters here to search by name alone.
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
    sta PendingError
    ldx #FILE_NAME_COUNT

    ;; Each table's entry X-1, from the last.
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

;; Takes only the first name, for N and OPEN, whose ',' parts are not names: <FirstStreamEnd> = <SecondStreamEnd>, and
;; <SecondStreamEnd> and <SecondStreamStart> = 1. Falls into <SetDrives>, for that one name.
;; Out: FileNameDrive, FileNameStart = for the first name
;; Also: ONEDRV (D4040)
.proc SetFirstDrive
    lda SecondStreamEnd
    sta FirstStreamEnd
    lda #1
    sta SecondStreamEnd
    sta SecondStreamStart
    ; Falls into SetDrives.
.endproc

;; Sets each name's drive, for names 0 to <SecondStreamEnd>-1: <DriveOfName>'s drive goes into <FileNameDrive>, bit
;; 7 set if it was not given, and <FileNameStart> is moved past its ':'. A name without a drive takes the drive of the
;; name before it, and the first <LastDrive>, the drive of the last command: so in C1:NEW=OLD1,0:OLD2,OLD3, OLD1 takes
;; drive 1 and OLD3 drive 0, each marked as defaulted.
;; Out: FileNameDrive, FileNameStart = for every name; NameIndex = the last name's index; Y = its drive
;; Also: ALLDRS (D4040)
.proc SetDrives
    ldy LastDrive
    ldx #0

    ;; Each name, <NameIndex> keeping the index, and Y the drive it defaults to.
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

;; Finds the drive in a name. A "0:" or "1:" there gives its drive; a ':' alone, or another character before the ':',
;; gives the default drive; a name with no ':' gives the default drive with bit 7 set, as defaulted.
;; In: A = the place of a name in <CommandBuffer>, Y = the default drive (bit 0; bit 7 is ignored)
;; Out: Y = the drive, with bit 7 set when it was not given; A = X = the place past the ':' when there is one, else the
;;   place as it came in
;; Also: SETDRV (D4040)
.proc DriveOfName
    tax
    lda #':'
    cmp CommandBuffer + 1,x
    beq Colon
    cmp CommandBuffer,x
    bne NoColon
    inx

    ;; The default drive, not marked as defaulted.
    ;; Also: SD20 (D4040)
    Default:
    tya

    ;; Bit 0 is the drive ('0' or '1', or the default).
    ;; Also: SD22 (D4040)
    Number:
    and #1

    ;; Y = the drive, A = the place.
    ;; Also: SD24 (D4040)
    Return:
    tay
    txa
    rts

    ;; A ':' after the first character: the character before it, '0' or '1', is the drive.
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

    ;; No ':' after the name: the default drive with bit 7 set, defaulted. The listing writes it as an equate (`=*`),
    ;; but it is a label.
    ;; Also: SD50 (D4040)
    NoColon:
    tya
    ora #$80
    and #$81
    bne Return
.endproc

;; Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's
;; last character, '0' or '1'. With neither, the drive is <LastDrive>, the last command's, and <Structure> = $FF. Then
;; lights the drive's LED (<TurnOnActivityLed>), which returns to the caller.
;; In: FileNameStart = where the drive's digit may be
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
;; Also: SETANY (D4040)
.proc FindDrive
    lda #0
    sta Structure
    ldy FileNameStart

    ;; Tests the character at Y; the next try is the last character.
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

    ;; No drive given: <Structure> = $FF, and the last command's drive.
    ;; Also: SA10 (D4040)
    Default:
    dec Structure
    lda LastDrive

    ;; <DriveNumber> = bit 0, and the LED.
    ;; Also: SA20 (D4040)
    Found:
    and #1
    sta DriveNumber
    jmp TurnOnActivityLed
.endproc

.endscope

.scope Directory continued

;; Changes <DriveNumber> to the other drive, 0 or 1: a search of both drives goes on to the other one.
;; In: DriveNumber = the drive
;; Out: DriveNumber = the other drive, A = it, with zero set for drive 0
;; Keeps: X, Y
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

;; Takes the file type off the names. With second names, the last is taken off (<SecondStreamEnd> down one) as a file
;; type: its first letter is looked up in <TypeFirstLetters> and <MatchType> = the type's number times 2, the way the
;; type sits in a found name's <FileNameDrive> (bits 1 to 4). Without second names, or for a letter not there (D is not
;; looked for), <MatchType> = 0, any type: S0:*=P scratches only the programs.
;; Out: MatchType = the type times 2, or 0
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

    ;; Each type letter but the first (D), from the last.
    ;; Also: FS10 (D4040)
    Search:
    cmp TypeFirstLetters,y
    beq Store
    dey
    bne Search

    ;; <MatchType> = Y times 2.
    ;; Also: FS15 (D4040)
    Store:
    tya
    asl a
    sta MatchType
    rts
.endproc

;; Tells whether a character is '0' or '1', a drive's digit.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
;; Keeps: X, Y
;; Also: TST0V1 (D4040)
.proc DriveDigit
    cmp #'0'
    beq Mask
    cmp #'1'
    beq Mask
    ora #$80

    ;; Keeps bits 7 and 0.
    ;; Also: T0V1 (D4040)
    Mask:
    and #$81
    rts
.endproc

;; Checks that the disk in <DriveNumber> is the one whose BAM the DOS holds, and reads the BAM again if the disk was
;; changed: the initialization (I) a command would otherwise need, done for every directory search.
;;
;; A seek to track 18 (<Bam::ReadDiskId>) makes the controller read the first header it finds there, whose disk ID it
;; leaves in the job's header in <JobHeaders>. The same ID as the one in <DiskId> means the same disk, and the job's
;; header is set back to the drive's own; a different one means a new disk, and the BAM is read
;; (<Bam::InitializeDrive>).
;; A drive with no disk (job code 3, no sync: 21, READ ERROR) is passed over while the search may take both drives
;; (<DriveSearches> nonzero): <DriveSearches> = 0, and the other drive is checked instead, so only it is searched.
;; <JobErrorReturn> is set so that the seek's error comes back here instead of aborting the command.
;; In: DriveNumber = the drive, DriveSearches = nonzero when the other drive may be searched instead
;; Out: DriveNumber = the drive with the disk, DriveSearches = 0 when the first had none
;; Errors: the seek's error (21, READ ERROR, when neither drive allowed has a disk), through <Errors::JobError>; and
;;   those of reading the BAM
;; Also: AUTOIT (D4040)
.proc AutoInitialize
    ldx #$FF
    stx JobErrorReturn
    jsr Bam::ReadDiskId
    cmp #3
    beq NoDisk

    ;; Any other code: 0 or 1 is a header found.
    ;; Also: CATID5 (D4040)
    CheckCode:
    cmp #2
    bcc CheckId

    ;; Any other error ends the command.
    ;; Also: CATID2 (D4040)
    ToJobError:
    jmp Errors::JobError

    ;; No disk: an error unless the other drive may be searched instead; then the other drive is checked, and the search
    ;; keeps to it. Revision 1 flips the drive itself; revision 2 calls <Directory::ToggleDrive>, which does the same
    ;; for a drive of 0 or 1 in three fewer bytes.
    ;; Also: CATID3 (D4040)
    NoDisk:
    ldy DriveSearches
    beq ToJobError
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

    ;; A header found: its ID (the job's header, X being the job's buffer) against the drive's <DiskId>. The same ID
    ;; puts the drive's own header back in the job (<Jobs::SetHeader::ForBuffer>) and returns.
    ;; Also: CATID4 (D4040)
    CheckId:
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
    bne ToInitializeDrive
    lda JobHeaders + 1,y
    cmp DiskId + 1,x
    bne ToInitializeDrive
    lda JobNumber
    jsr Jobs::SetHeader::ForBuffer
    rts

    ;; Another disk: its BAM is read, by <Bam::InitializeDrive>, which returns to the caller.
    ;; Also: CATID1 (D4040)
    ToInitializeDrive:
    jmp Bam::InitializeDrive
.endproc

.endscope

.scope Directory continued

; Bits of a name's FileNameDrive entry once MatchEntry has found its file. Bit 7 (defaulted) and bit 0 (the drive) are
; SetDrives', bit 6 is the entry's locked bit (ENTRY_LOCKED), and bits 1 to 4 are the file's type times 2.

;; The file was never closed: its entry's type lacks <ENTRY_CLOSED>.
NAME_NOT_CLOSED = $20

;; The file's type, times 2, as <MatchType> holds a type to match.
NAME_TYPE_BITS = $1E

;; Of a name's <FileNameEntry>: the sector of the directory block that holds its entry. The other three bits, $E0, are
;; the entry's place in the block, its offset with the low five bits cleared.
ENTRY_SECTOR_BITS = $1F

;; The entries of a directory block after the first, which <EntriesLeft> counts down from.
ENTRIES_AFTER_FIRST = 7

;; Chooses the drives to search for the stream's names: <DriveNumber>, the drive to search first, and <DriveSearches>,
;; how many more passes the search makes, each on the other drive. Each name adds a bit to a mask, which picks an entry
;; of <SearchOrder>: bit 0 for a name on drive 0 and bit 1 on drive 1, or bits 2 and 3 for a drive only defaulted.
;; Names that give their drives search only those (both, for names on both); a defaulted drive searches it first and
;; then the other.
;;
;; Unless <Bam::AutoInitializeOff> is set (no routine of the DOS sets it), each drive to search is checked for a
;; changed disk (<Commands::AutoInitialize>), and a drive with no disk is left out of a search of both. Ends by
;; lighting the drive's LED.
;; Out: DriveNumber = the drive to search first, DriveSearches = 0, 1 or 2, DriveSearchFlag = 0
;; Errors: those of <Commands::AutoInitialize>: 21, READ ERROR, when no drive searched has a disk
;; Also: OPTSCH (D4040)
.proc ChooseDrives
    lda #0
    sta Temporary
    sta DriveSearchFlag
    pha
    ldx SecondStreamEnd

    ;; Each name, from the last: adds the last name's drive bit to the mask on the stack, then works out this name's in
    ;; <Temporary>: 1, shifted twice for a defaulted drive.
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

    ;; Drive 1's bit is the one for drive 0 shifted once.
    ;; Also: OS15 (D4040)
    DriveBit:
    lsr a
    bcc NextName
    asl Temporary
    bne NextName

    ;; The mask picks <SearchOrder>'s entry; <DriveSearches> is its bits 0 and 1, and its bit 6 or 7 the drive.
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

    ;; <DriveNumber> = bit 0 of A. Unless automatic initialization is off, the drive's disk is checked, and with
    ;; another pass to make, the other drive's too, <DriveNumber> put back after it.
    ;; Also: OS35 (D4040)
    SetDrive:
    and #1
    sta DriveNumber
    lda Bam::AutoInitializeOff
    bne Done
    jsr Commands::AutoInitialize
    lda DriveSearches
    beq Done
    lda DriveNumber
    pha
    .if REVISION = 1
    eor #1
    sta DriveNumber
    .else
    ; Revision 2 calls ToggleDrive, the same for a drive of 0 or 1, a byte shorter.
    jsr ToggleDrive
    .endif
    jsr Commands::AutoInitialize
    pla
    sta DriveNumber

    ;; On to <TurnOnActivityLed>, which returns to the caller.
    ;; Also: OX0000 (D4040)
    Done:
    jmp TurnOnActivityLed

    ;; Bit 6 clear: the entry's bit 7, now in carry, is the drive to start on.
    ;; Also: OS40 (D4040)
    FixedDrive:
    rol a
    jmp SetDrive
.endproc

;; For each mask of drives the names ask for, 1 to 15 (bits 0 and 1 name drives 0 and 1, bits 2 and 3 the same drives
;; by default): bits 0 and 1 are the passes after the first, each on the other drive; bit 6 set means start on the first
;; name's drive, else bit 7 is the drive. Two passes after the first, for defaulted names on both drives, make a first
;; pass that matches each name only on its own drive (<MatchEntry>).
;; Also: SCHTBL (D4040)
SearchOrder:
    .byte 0, $80, $41
    .byte 1, 1, 1, 1
    .byte $81, $81, $81, $81
    .byte $42, $42, $42, $42

;; Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>,
;; <FileNameSector>, <FileNameDrive>, <FileNameEntry>) for each found, until all are or the passes end.
;;
;; A name with a pattern is never found (<NextUnfound>), so it would match the same entry again and again: the callers,
;; R and C, allow none.
;; Out: Found = nonzero when every name was found
;; Errors: those of <ChooseDrives> and of reading the directory
;; Also: LOOKUP (D4040)
.proc FindAll
    jsr ChooseDrives

    ;; A search from the drive's first directory block (<FreeEntryIndex> = 0: entries in use only).
    ;; Also: LK05 (D4040)
    SearchDrive:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare

    ;; The directory is used up: on to the other drive, if <DriveSearches> says so.
    ;; Also: LK10 (D4040)
    NextDrive:
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; <DriveSearchFlag> set, the drive toggled and its LED on, then its search.
    ;; Also: LK15 (D4040)
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed
    ; The two branches make one that is always taken.
    beq SearchDrive
    bne SearchDrive

    ;; The next entry in use; zero set at the directory's end.
    ;; Also: LK20 (D4040)
    NextEntry:
    jsr Search::Next
    beq EndOfDirectory

    ;; The entry against the names not yet found.
    ;; Also: LK25 (D4040)
    Compare:
    jsr MatchEntry
    lda Found
    beq NotAllFound
    rts

    ;; When no name matched (<EntryFound> negative) the next entry follows; otherwise the same entry again, for the
    ;; other names.
    ;; Also: LK26 (D4040)
    NotAllFound:
    lda EntryFound
    bmi NextEntry
    bpl Compare

    ;; The end of the directory: if not all are found, the other drive.
    ;; Also: LK30 (D4040)
    EndOfDirectory:
    lda Found
    beq NextDrive
    rts
.endproc

;; Finds the next entry that matches any name of the stream, after the one last found, whose block (<SearchSector>) is
;; read again; its details go into the name's tables. With <MatchType> set, only a file of that type matches. A search
;; that ends on one drive goes on to the other while <DriveSearches> allows.
;; Entry:
;;   First = finds the first matching entry, from the start of the directory (OPEN, LOAD "$", S and C enter here)
;;   Next = goes on with the search without reading the block again (the directory listing enters here)
;; Out: negative = clear when an entry matched, set when no entry is left to match; X = the matching name's index, as
;;   in <EntryFound>
;; Errors: those of reading the directory
;; Also: FFRE (D4040)
.proc FindFile
    jsr Search::Again
    beq EndOfDirectory
    bne Compare

    ;; <DriveSearchFlag> set, the drive toggled and its LED on, then a search from its start.
    ;; Also: FF15 (D4040)
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed

    ;; Finds the first matching entry, from the start of the directory (OPEN, LOAD "$", S and C enter here).
    ;; Also: FFST (D4040)
    First:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare
    sta Found

    ;; Done if <Found> says so, else the other drive, if <DriveSearches> has one left.
    ;; Also: FF10 (D4040)
    EndOfDirectory:
    lda Found
    bne Done
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; Finds the next matching entry, going on with the search without reading the block again (the directory listing
    ;; enters here).
    ;; Also: FNDFIL (D4040)
    Next:
    jsr Search::Next
    beq EndOfDirectory

    ;; The entry against the names; no match, and not all found: the next entry.
    ;; Also: FF25 (D4040)
    Compare:
    jsr MatchEntry
    ldx EntryFound
    bpl CheckType
    lda Found
    beq Next
    bne Done

    ;; A match: with <MatchType> set, its type must be that one, or the search goes on.
    ;; Also: FF30 (D4040)
    CheckType:
    lda MatchType
    beq Done
    lda FileNameDrive,x
    and #NAME_TYPE_BITS
    cmp MatchType
    bne Next

    ;; Returns.
    ;; Also: FF40 (D4040)
    Done:
    rts
.endproc

;; Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' (any
;; character) and '*' (any rest) as patterns. On a match <EntryFound> = the name's index, and the name's tables get the
;; entry's place (<FileNameEntry>: its offset's top three bits and its block's sector), its file's type and state
;; (<FileNameDrive>), its first block (<FileNameTrack>, keeping the pattern bit, and <FileNameSector>), and
;; <RecordSize>, if not yet set, its record size. Falls into <NextUnfound>.
;;
;; A name's drive must be this drive; a defaulted name matches on the other drive too, except on the first pass of a
;; search of both drives for defaulted names (<DriveSearches> = 2), which keeps to each name's own drive.
;; Out: EntryFound = the matching name's index, or $FF for none; Found = as <NextUnfound> leaves it
;; Also: COMPAR (D4040)
.proc MatchEntry
    ldx #$FF
    stx EntryFound
    inx
    stx PatternFlag
    jsr NextUnfound
    beq CheckDrive

    ;; Every name found: returns.
    ;; Also: CP02 (D4040)
    Done:
    rts

    ;; The next name not yet found.
    ;; Also: CP05 (D4040)
    NextName:
    jsr NextUnfound::Continue
    bne Done

    ;; The name's drive must be this one, or a default drive (bit 7, shifted to bit 6), unless this is the first of two
    ;; more passes.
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

    ;; From the name's start (<FileNameStart>, <StringEnd> for its end) and the entry's name, its byte 3.
    ;; Also: CP20 (D4040)
    CompareName:
    lda FileNameStart,x
    tax
    jsr Commands::FindNameEnd
    ldy #ENTRY_NAME
    jmp CheckPattern

    ;; A character: equal, or a '?' against anything but the name's padding.
    ;; Also: CP30 (D4040)
    CompareCharacter:
    lda CommandBuffer,x
    cmp (BufferPointer),y
    beq NextCharacter
    cmp #'?'
    bne NextName
    lda (BufferPointer),y
    cmp #NAME_PADDING
    beq NextName

    ;; Both on.
    ;; Also: CP32 (D4040)
    NextCharacter:
    inx
    iny

    ;; The name given ended, or has a '*', which matches the rest.
    ;; Also: CP33 (D4040)
    CheckPattern:
    cpx StringEnd
    bcs EndOfPattern
    lda CommandBuffer,x
    cmp #'*'
    beq Matched
    bne CompareCharacter

    ;; The name given has ended: so must the entry's, at its 16th character or its padding.
    ;; Also: CP34 (D4040)
    EndOfPattern:
    cpy #ENTRY_NAME_END
    bcs Matched
    lda (BufferPointer),y
    cmp #NAME_PADDING
    bne NextName

    ;; A match: <EntryFound> = the name's index, and its tables. <FileNameTrack> keeps only its pattern bit, also in
    ;; <PatternFlag>, for the track to go in; <FileNameEntry> = the entry's place and the block's sector.
    ;; Also: CP40 (D4040)
    Matched:
    ldx SecondStreamStart
    stx EntryFound
    lda FileNameTrack,x
    and #$80
    sta PatternFlag
    sta FileNameTrack,x
    lda EntryOffset
    and #$FF - ENTRY_SECTOR_BITS
    sta Temporary
    lda Sector
    ora Temporary
    sta FileNameEntry,x

    ; The entry's type byte: bit 6, locked, as it is; bit 7, closed, into carry; the type times 2.
    ldy #0
    lda (BufferPointer),y
    iny
    pha
    and #ENTRY_LOCKED
    sta Temporary
    pla
    asl a
    and #NAME_TYPE_BITS
    bcs StoreType
    ora #NAME_NOT_CLOSED

    ;; <FileNameDrive> = the name's defaulted bit, this drive, and the type and state; then the file's first block, and
    ;; the record size if not set yet.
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
    ldy #ENTRY_RECORD_SIZE
    lda (BufferPointer),y
    sta RecordSize
    ; Falls into NextUnfound.
.endproc

;; Finds a name of the stream still to be found, from the last down: one whose <FileNameTrack> is 0 (not found yet) or
;; has bit 7 set (a pattern, which may match more entries, so is never done). <Found> = 0 when there is one, and $FF
;; when every name is found; through `Continue`, <Found> is left as it was when none is left.
;; Entry:
;;   Continue = goes on below the name at <SecondStreamStart>, leaving <Found> as it is
;; Out: zero = set when a name is left, clear when none is; SecondStreamStart = the name's index ($FF for none), and X
;;   the same when a name is left
;; Also: CP50 (D4040)
;; Also: CMPCHK (D4040)
.proc NextUnfound
    lda #$FF
    sta Found
    lda SecondStreamEnd
    sta SecondStreamStart

    ;; The name below; none left returns, with zero clear.
    ;; Also: CC10 (D4040)
    Continue:
    dec SecondStreamStart
    bpl Check
    rts

    ;; A found name (track set, no pattern) is skipped.
    ;; Also: CC15 (D4040)
    Check:
    ldx SecondStreamStart
    lda FileNameTrack,x
    bmi NotFound
    bne Continue

    ;; This one: <Found> = 0, and zero set.
    ;; Also: CC20 (D4040)
    NotFound:
    lda #0
    sta Found
    rts
.endproc

;; Searches <DriveNumber>'s directory, track 18 from sector 1, through the internal read channel, for an entry in use
;; or, with <FreeEntryIndex> nonzero, a free one. Each block holds eight entries of 32 bytes, and links to the next; a
;; link to track 0 ends the directory. A search for entries in use notes the first free entry it passes, in
;; <FreeEntrySector> and <FreeEntryIndex>, for a new file to take.
;; Entry:
;;   Again = reads the block of the entry last found (<SearchSector>) again, and goes on after it
;;   Next = goes on with the entry after the last one found, in the block in the channel
;; In: DriveNumber = the drive, FreeEntryIndex = 0 to find entries in use, 1 to find a free one
;; Out: zero = clear when an entry was found, set at the directory's end; BufferPointer = the entry found, EntryOffset =
;;   its offset in its block, SearchSector = its block's sector (for a free entry, FreeEntryIndex = its offset
;;   instead); EntryFound = $FF
;; Errors: those of reading the directory
;; Also: SRCHST (D4040)
.proc Search
    ldy #0
    sty FreeEntrySector
    dey
    sty EntryFound
    lda #DIRECTORY_TRACK
    sta Track
    lda #FIRST_SECTOR
    sta Sector
    sta LastBlock
    jsr Files::OpenInternalRead

    ;; The next block, unless the last one's link was to track 0, which returns with zero set.
    ;; Also: SR10 (D4040)
    NextBlock:
    lda LastBlock
    bne ReadBlock
    rts

    ;; A block: eight entries, and its link's track, 0 for the last block, in <LastBlock>.
    ;; Also: SR15 (D4040)
    ReadBlock:
    lda #ENTRIES_AFTER_FIRST
    sta EntriesLeft
    lda #0
    jsr Files::PeekByte
    sta LastBlock

    ;; The entry at the channel's pointer: a type of 0 is a free entry. The first free one is noted, its block's sector
    ;; and its offset; a search for a free entry returns there, with A its offset.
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
    ; Zero from FreeEntryIndex before: 0 is a search for entries in use, which goes on.
    beq Next
    rts

    ;; An entry in use: found, unless the search is for a free entry.
    ;; Also: SR30 (D4040)
    InUse:
    ldx #1
    cpx FreeEntryIndex
    bne Found
    beq Next

    ;; Reads the block of the entry last found again (track 18, sector <SearchSector>), with the pointer at the entry.
    ;; Falls into <Next>.
    ;; Also: SRRE (D4040)
    Again:
    lda #DIRECTORY_TRACK
    sta Track
    lda SearchSector
    sta Sector
    jsr Files::OpenInternalRead
    lda EntryOffset
    jsr Files::SetPointer

    ;; The entry after the one at the pointer: 32 bytes on, or the next block after the eighth.
    ;; Also: SEARCH (D4040)
    Next:
    lda #$FF
    sta EntryFound
    lda EntriesLeft
    bmi EndOfBlock
    lda #ENTRY_SIZE
    jsr Files::AdvancePointer
    jmp NextEntry

    ;; The block's eighth entry is past: reads the block it links to, if any.
    ;; Also: SR40 (D4040)
    EndOfBlock:
    jsr Files::FollowLink
    jmp NextBlock

    ;; Found: <EntryOffset> and <SearchSector> keep its place; A = the sector, never 0, so zero is clear.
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

;; Copies a name from <CommandBuffer> into a buffer at its pointer, and pads it with shifted spaces ($A0) to a field of
;; A bytes: a directory entry's 16-character name (R), or the 27 bytes of a disk's label (N). A name is at most 16
;; characters (<FindNameEnd>); one longer than the field is copied whole, without padding.
;; In: A = the field's length, X = the name's place in <CommandBuffer>, Y = the buffer's number
;; Out: BufferPointer = the buffer's pointer, the field's start; Y = the bytes written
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
    lda #Directory::NAME_PADDING

    ;; Pads the rest of the field.
    ;; Also: TN10 (D4040)
    Pad:
    sta (BufferPointer),y
    iny
    dex
    bne Pad

    ;; Returns.
    ;; Also: TN20 (D4040)
    Return:
    rts
.endproc

;; Copies the bytes of <CommandBuffer> from X up to <StringEnd> (at least one) into buffer Y, from its pointer
;; (<BufferPositions>) on, stopping after 256 bytes (the buffer's end only from a pointer of 0).
;; In: X = the place of the first byte, Y = the buffer's number, StringEnd = the place after the last
;; Out: BufferPointer = the buffer's pointer, Y = the bytes copied, X = StringEnd (unless the 256 bytes ran out)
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

    ;; Each byte.
    ;; Also: TR10 (D4040)
    Loop:
    lda CommandBuffer,x
    sta (BufferPointer),y
    iny
    beq Return
    inx
    cpx StringEnd
    bcc Loop

    ;; Returns.
    ;; Also: TR20 (D4040)
    Return:
    rts
.endproc

;; Finds where the name at X in <CommandBuffer> ends: at a ',' or '=', the command's end, or after 16 characters, the
;; most a file's name has (<Directory::NAME_LENGTH>).
;; In: X = the name's place
;; Out: StringEnd = the place after the name, StringLength = its length, A = X
;; Keeps: X, Y
;; Also: FNDLMT (D4040)
.proc FindNameEnd
    lda #0
    sta StringLength
    txa
    pha

    ;; Each character, until a ',' or '='; the 16th or the command's last ends the name too.
    ;; Also: FL05 (D4040)
    Next:
    lda CommandBuffer,x
    cmp #','
    beq Done
    cmp #'='
    beq Done
    inc StringLength
    inx
    lda #Directory::NAME_LENGTH - 1
    cmp StringLength
    bcc Done
    cpx CommandLength
    bcc Next

    ;; <StringEnd> = X, and X back.
    ;; Also: FL10 (D4040)
    Done:
    stx StringEnd
    pla
    tax
    rts
.endproc

.endscope

.scope Directory continued

;; Where the BAM sector holds the disk's label: its 16-character name, two shifted spaces, its two-character ID, a
;; shifted space, then the DOS version ('2') and the format's letter, 23 bytes in all.
DISK_LABEL_OFFSET = $90

;; The bytes of the label that N writes as the name, padded with shifted spaces, before its ID and the rest are put in.
DISK_LABEL_LENGTH = 27

;; The offset of the disk's ID in its label.
LABEL_ID_OFFSET = $12

;; The bytes of the label the header line shows, from its name to its format letter.
LABEL_SHOWN = 23

;; The PET's reverse-video character, which starts the header line so that BASIC lists it in reverse.
REVERSE_ON = $12

;; Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel>
;; across it: the listing's own channel is the one being read.
;; Out: carry = clear after the last line, BlockTotal = the line's number
;; Errors: those of reading the directory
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

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear). The line's number goes in <BlockTotal>: a file's blocks, or the drive for a header.
;;
;; A listing of both drives steps through <DriveSearchFlag>: <FindFile> sets it to 1 when the search moves to the other
;; drive, and then the first drive's blocks-free line comes next ($FF after it), then the other drive's header (0 after
;; it), then its entries.
;; Out: carry = clear after the last line
;; Errors: those of reading the directory
;; Also: GNSUB (D4040)
.proc BuildLine
    ;; The place where the search for the name's end and the unshifting stop: 32, five past the line's 27 bytes.
    SCAN_END = 32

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
    jmp Return

    ;; An entry: <DriveSearchFlag> 0 means its line.
    ;; Also: GN05 (D4040)
    More:
    lda DriveSearchFlag
    beq Entry

    ;; <DriveSearchFlag> counts down: from 1, the first drive's blocks-free line (<DriveNumber> toggled back for the
    ;; count) and carry set; otherwise the next drive's header.
    ;; Also: GN050 (D4040)
    Pending:
    dec DriveSearchFlag
    bne Header
    dec DriveSearchFlag
    jsr ToggleDrive
    jsr FreeLine
    sec
    jmp ToggleDrive

    ;; A drive's header line (<HeaderLine>), with <DriveSearchFlag> and the line number's high byte cleared; carry set.
    ;; Also: GN051 (D4040)
    Header:
    lda #0
    sta BlockTotal + 1
    sta DriveSearchFlag
    jsr HeaderLine
    sec
    rts

    ;; A file's line: the blocks (the entry's <ENTRY_BLOCKS>) as its line number in <BlockTotal>, and X where the type
    ;; ends, one place less for 10 or more blocks and another for 100 or more (two for 256 or more), so the names line
    ;; up after the number BASIC lists.
    ;; Also: GN10 (D4040)
    Entry:
    ldx #BLOCK_COUNT_END
    ldy #ENTRY_BLOCKS + 1
    lda (BufferPointer),y
    sta BlockTotal + 1
    beq Low
    ldx #BLOCK_COUNT_END - 2

    ;; The low byte of the block count.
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

    ;; <ListingLine> blanked (Y = 0); the entry's type byte: '<' after a locked file's type (bit 6), and bit 7, closed,
    ;; into carry.
    ;; Also: GN14 (D4040)
    Type:
    jsr BlankLine
    lda (BufferPointer),y
    pha
    asl a
    bpl TypeLetters
    lda #'<'
    sta ListingLine + 1,x

    ;; The type's three letters, backwards, from <TypeFirstLetters>, <TypeSecondLetters> and <TypeThirdLetters>
    ;; (DEL, SEQ, PRG, USR, REL; a type above 4 reads past the tables). A '*' before them for a file never closed.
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

    ;; A shifted space, then the 16 characters of the name, backwards.
    ;; Also: GN20 (D4040)
    Name:
    lda #NAME_PADDING
    sta ListingLine,x
    dex
    ldy #ENTRY_NAME_END - 1

    ;; Each character, from the 16th; then the '"' before the name.
    ;; Also: GN22 (D4040)
    NameCharacters:
    lda (BufferPointer),y
    sta ListingLine,x
    dex
    dey
    cpy #ENTRY_NAME
    bcs NameCharacters
    lda #'"'
    sta ListingLine,x

    ;; A search for the name's end: a shifted space, a '"' or <SCAN_END>.
    ;; Also: GN30 (D4040)
    Quote:
    inx
    cpx #SCAN_END
    bcs CloseQuote
    lda ListingLine,x
    cmp #'"'
    beq CloseQuote
    cmp #NAME_PADDING
    bne Quote

    ;; The closing '"'.
    ;; Also: GN35 (D4040)
    CloseQuote:
    lda #'"'
    sta ListingLine,x

    ;; Bit 7 off for the rest, so the shifted spaces print as spaces. The loop goes on to place 31, past the line's 27
    ;; bytes, into bytes of drive 0's BAM page that the BAM does not use.
    ;; Also: GN37 (D4040)
    Unshift:
    inx
    cpx #SCAN_END
    bcs NextEntry
    lda #$7F
    and ListingLine,x
    sta ListingLine,x
    bpl Unshift

    ;; The next matching entry (<FindFile::Next>), found now for the next line; carry set.
    ;; Also: GN40 (D4040)
    NextEntry:
    jsr FindFile::Next
    sec

    ;; Returns.
    ;; Also: GN45 (D4040)
    Return:
    rts
.endproc

;; Fills <ListingLine>'s <LISTING_TEXT_LENGTH> bytes with spaces. The line is kept in the end of drive 0's BAM page
;; (<BamPages>), past the bytes the BAM sector uses.
;; Out: A = a space, Y = 0
;; Keeps: X
;; Also: BLKNB (D4040)
.proc BlankLine
    ldy #LISTING_TEXT_LENGTH
    lda #' '

    ;; Each byte, from the last.
    ;; Also: BLKNB1 (D4040)
    Loop:
    sta ListingLine - 1,y
    dey
    bne Loop
    rts
.endproc

;; Builds the listing's header line from the drive's BAM in RAM: the drive as the line number, reverse on, then the
;; disk's name in quotes, its ID, the DOS version and the format's letter, shifted spaces shown as spaces. The format's
;; letter shows as '1' when it is a shifted space.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the drive, BufferPointer = the drive's label, Temporary = $FF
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
    lda #DISK_LABEL_OFFSET
    sta BufferPointer
    ldy #LABEL_SHOWN - 1

    ;; The format's letter, the label's last byte shown: a shifted space shows as '1'.
    ;; Also: ND10 (D4040)
    FormatLetter:
    lda (BufferPointer),y
    cmp #NAME_PADDING
    bne Store
    lda #'1'
    .byte OPCODE_BIT                ; BIT absolute: skips Next's LDA, so the '1' is stored

    ;; Each byte down to the first: a shifted space becomes a space.
    ;; Also: ND15 (D4040)
    Next:
    lda (BufferPointer),y
    cmp #NAME_PADDING
    bne Store
    lda #' '

    ;; Into <ListingLine>+2 on. Then reverse on and the quotes around the name, and a space after it.
    ;; Also: ND20 (D4040)
    Store:
    sta ListingLine + 2,y
    dey
    bpl Next
    lda #REVERSE_ON
    sta ListingLine
    lda #'"'
    sta ListingLine + 1
    sta ListingLine + 2 + NAME_LENGTH
    lda #' '
    sta ListingLine + 3 + NAME_LENGTH
    rts
.endproc

;; Builds the line `BLOCKS FREE.` in <ListingLine>, with the drive's free blocks as its number
;; (<Bam::CopyFreeBlocks>).
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks
;; Also: MSGFRE (D4040)
.proc FreeLine
    jsr BlankLine
    ldy #BLOCKS_FREE_LENGTH - 1

    ;; Each character, from the last.
    ;; Also: MSG1 (D4040)
    Loop:
    lda FreeText,y
    sta ListingLine,y
    dey
    bpl Loop
    jmp Bam::CopyFreeBlocks
.endproc

;; The text `BLOCKS FREE.`, <BLOCKS_FREE_LENGTH> characters.
;; Also: FREMSG (D4040)
FreeText:
    .byte "BLOCKS FREE."
.endscope

.scope Commands continued

;; The N command: formats a disk and gives it a name and an ID (N0:NAME,ID), or clears the directory and BAM of a disk
;; already formatted, keeping its ID (N0:NAME).
;;
;; A command with no ':' fails in the parser with 34, SYNTAX ERROR (no name). The drive is the digit before the ':'; a
;; ':' with no digit before it means <LastDrive>. (The 33 the code checks for, a name whose drive was defaulted,
;; cannot happen: the parser's first name always has its ':'.) With an ID after the name's ',', the ID goes into the
;; drive's <DiskId> and the disk is formatted from track 1 (<Format>); without one, the BAM is read (which frees the
;; drive's channels), and the disk must have this DOS's format letter, else 73. Either way the BAM's page is cleared and
;; written to 18/1 as the directory's empty first block, then a new BAM is built in it (every block free but 18/0 and
;; 18/1, the format letter, and the label: the name, the ID, the DOS version and the format letter) and written to
;; 18/0. The command ends by jumping to <Finish>, which returns to the caller.
;;
;; With an ID, no channel is freed first, so a channel open on the drive keeps its buffers, and <Format> takes buffers
;; 0 to 2 whoever holds them.
;; In: CommandBuffer = the command, with the drive, the name and perhaps the ID
;; Errors: 73, CBM DOS V2, when no ID is given and the disk's format letter is not <FormatType>; the errors of
;;   <Format>, of reading the BAM, and of writing the two blocks (26, WRITE PROTECT ON, for one)
;; Also: NEW (D4040)
.proc New
    ; The drive: the command takes only the first name, and must name a drive.
    jsr SetFirstDrive
    lda FileNameDrive
    bpl Drive
    lda #ERROR_INVALID_NAME
    jmp Fail

    ;; Takes the drive's number, turns on its LED, points <BamPointer> at its BAM, and looks for the ID after the name's
    ;; comma: with one, the ID goes to <DiskId> for the drive, and the disk is formatted from track 1.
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

    ;; No ID: only the directory is cleared, after reading the BAM (<Bam::InitializeDrive>), and the disk's format
    ;; letter (the BAM's byte 2) must be the DOS's, else error 73, which <Jobs::VersionError> reports.
    ;; Also: N108 (D4040)
    Clear:
    jsr Bam::InitializeDrive
    ldy #Bam::FORMAT_OFFSET
    lda (BamPointer),y
    cmp FormatType
    beq Build
    jmp Jobs::VersionError

    ;; Clears the BAM's page, all 256 bytes.
    ;; Also: N110 (D4040)
    Build:
    lda #0
    tay

    ;; Each byte.
    ;; Also: N111 (D4040)
    ClearPage:
    sta (BamPointer),y
    iny
    bne ClearPage

    ; The page, with a link of 0 and $FF (the last block, full), is the directory's empty first block: written to 18/1
    ; through the drive's BAM buffer, whose pointer is left at the label for the name.
    lda DriveNumber
    clc
    adc #BAM_BUFFER
    sta JobNumber
    asl a
    tax
    lda #Directory::DISK_LABEL_OFFSET
    sta BufferPositions,x
    ldy #1
    sty Sector
    lda #$FF
    sta (BamPointer),y
    lda #Directory::DIRECTORY_TRACK
    sta Track
    jsr Jobs::WriteTrackSector

    ; A new BAM: every block free, the format letter in its byte 2, and 18/1 and 18/0 used.
    jsr Bam::BuildEmpty
    ldy #Bam::FORMAT_OFFSET
    lda FormatType
    sta (BamPointer),y
    jsr Bam::MarkUsed
    dec Sector
    jsr Bam::MarkUsed

    ; The label: the name, padded, then the ID, the DOS version and the format letter.
    ldy JobNumber
    ldx FileNameStart
    lda #Directory::DISK_LABEL_LENGTH
    jsr CopyName
    ldy #Directory::LABEL_ID_OFFSET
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
    lda #DOS_VERSION + '0'
    sta (BufferPointer),y
    iny
    lda FormatType
    sta (BufferPointer),y

    ; The BAM written to 18/0.
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; The S command: scratches (deletes) files, S0:NAME1,NAME2..., with patterns, and with =P (or S, U, R) after the
;; names to scratch only files of that type (<TakeType>). Each matching entry is skipped if its file is open or locked
;; (bit 6 of its type); otherwise the entry's type is cleared and its block written at once, a relative file's
;; side-sector chain is freed, then the file's own chain, unless the file was never closed (its blocks stay used until a
;; V). Ends with message 01, `FILES SCRATCHED`, its track the count of files. Reached through the command table.
;; Errors: those of the search and of reading and writing the directory, the chains and the BAM
;; Also: SCRTCH (D4040)
.proc Scratch
    jsr TakeType
    jsr SetDrives
    jsr Directory::ChooseDrives
    lda #0
    sta Work0
    jsr Directory::FindFile::First
    bmi Done

    ;; An entry that matches: an open or locked file is left.
    ;; Also: SC15 (D4040)
    Match:
    jsr Files::TestEntryOpen
    bcc NextMatch
    ldy #0
    lda (BufferPointer),y
    and #Directory::ENTRY_LOCKED
    bne NextMatch

    ; The entry is deleted, then a relative file's side sectors are freed.
    jsr Directory::DeleteEntry
    ldy #Directory::ENTRY_SIDE_SECTOR
    lda (BufferPointer),y
    beq Chain
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    jsr Bam::FreeChain

    ;; The file's own chain from <FileNameTrack> (without its pattern bit) and <FileNameSector>, unless the file was
    ;; never closed.
    ;; Also: SC17 (D4040)
    Chain:
    ldx EntryFound
    lda #Directory::NAME_NOT_CLOSED
    and FileNameDrive,x
    bne Count
    lda FileNameTrack,x
    and #$7F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr Bam::FreeChain

    ;; <Work0>, the count, up one.
    ;; Also: SC20 (D4040)
    Count:
    inc Work0

    ;; The next match (<Directory::FindFile>), which reads the directory block again.
    ;; Also: SC25 (D4040)
    NextMatch:
    jsr Directory::FindFile
    bpl Match

    ;; <Track> = the count; to <Finish::Report> with message 1.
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

;; Frees a chain of blocks from <Track> and <Sector> along their links: each block is freed in the BAM (<MarkFree>) and
;; read, on the internal read channel, for its link to the next. At the last block (a link to track 0), the BAM is
;; checked and written (<WriteForChannel>) and the channel freed. S uses it for a file's blocks and for a relative
;; file's side sectors.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: those of reading the chain, 71, DIR ERROR, when a track's count of free blocks does not match its bits, and
;;   those of writing the BAM
;; Also: DELFIL (D4040)
.proc FreeChain
    jsr MarkFree
    jsr Files::OpenInternalRead

    ;; Each block: the link at its start goes into <Track> and <Sector>; track 0 is the last.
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

    ;; Frees the next block and reads it.
    ;; Also: DEL1 (D4040)
    FreeNext:
    jsr MarkFree
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Directory continued

;; Gives the directory entry at <BufferPointer> type 0, deleted, and writes its block back and waits for it.
;; In: BufferPointer = the entry, in the internal read channel's buffer
;; Errors: those of writing the block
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

;; The buffer of the last block a pass of the duplicate command reads: it takes up to 11 blocks at a time, in buffers
;; 10 down to 0.
LAST_COPY_BUFFER = 10

;; The end of the copy of all's source pattern in <CommandBuffer>: the pattern is kept just below it, out of the way of
;; the names copied into the buffer's start.
COPY_ALL_END = 40

;; The D command, D1=0: duplicates the disk in one drive (after the '=') onto the disk in the other, track by track.
;; Unlike the 1541's, the 4040's D really copies: both drives are real, so it formats the destination disk with the
;; source's ID and then copies every block of every track, 1 to 35, the BAM and directory with the rest.
;;
;; Both drives' LEDs are lit. The source's BAM is read (<Bam::InitializeDrive>, which frees the source's channels), and
;; its disk must have this DOS's format letter, else 73. The source's ID becomes the destination's in <DiskId>, so that
;; the blocks read and the headers written carry it; the destination's BAM in RAM gets the format letter, so that the
;; writes pass <Jobs::Start>'s check; the destination's channels are freed, and the disk is formatted from track 1
;; (<Format>). Each track is then read and written (<CopyTrack>), up to 11 blocks at a time, through buffers 0 to 10.
;; At the end the destination's new BAM is read, and the command ends with <Finish>, which returns to the caller.
;; Errors: 30, SYNTAX ERROR, for a command without '=' or two drive digits (<ParseEquals>); 73, CBM DOS V2, for a
;;   source of another format; the errors of reading the BAM, of <Format>, and of reading and writing each block (a
;;   READ ERROR, 20 to 24 or 27, for a source block that cannot be read, which ends the copy part way)
;; Also: DUPLCT (D4040)
.proc Duplicate
    ; The drives: the source is the one after the '='. Both LEDs on.
    jsr ParseEquals
    lda FileNameDrive + 1
    sta DriveNumber
    lda #LED_DRIVE0 + LED_DRIVE1
    ora Riot2PortB
    sta Riot2PortB

    ; The source's BAM, which must be of this DOS's format.
    jsr Bam::InitializeDrive
    jsr Bam::SetPointer
    ldy #Bam::FORMAT_OFFSET
    lda (BamPointer),y
    cmp FormatType
    beq Destination
    jmp Jobs::VersionError

    ;; The destination (<Directory::ToggleDrive>): the source's ID copied to its <DiskId>, the format letter put in its
    ;; BAM, its channels freed, and its disk formatted.
    ;; Also: DUP1 (D4040)
    Destination:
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
    ldy #Bam::FORMAT_OFFSET
    lda FormatType
    sta (BamPointer),y
    jsr Files::FreeDriveChannels
    lda #1
    sta Track
    jsr Format

    ;; Each track from 1 to 35, its sectors from the last down. Then the new BAM is read.
    ;; Also: CPYD1 (D4040)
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

;; Copies <Track> from the other drive to <DriveNumber>'s, from <Sector> down to sector 0: up to 11 blocks at a time
;; are read into buffers (<SetCopyHeaders>, <ReadCopyBlocks>), then written (<WriteCopyBlocks>).
;; In: Track = the track, Sector = its last sector, DriveNumber = the destination
;; Out: Sector = $FF
;; Errors: those of reading and writing the blocks
;; Also: CPYTRK (D4040)
.proc CopyTrack
    jsr SetCopyHeaders
    jsr ReadCopyBlocks
    jsr WriteCopyBlocks
    lda Sector
    bpl CopyTrack
    rts
.endproc

;; Sets the headers of the next blocks to copy: buffer <LAST_COPY_BUFFER> gets <Sector>, the buffer below it the sector
;; below, and so on, until sector 0 or buffer 0. <JobCommand> = the source's drive, for <ReadCopyBlocks>. Each header
;; has <Track>, the sector and the destination's ID, the source's too.
;; In: Track = the track, Sector = the first sector to copy, DriveNumber = the destination
;; Out: Temporary2 = the lowest buffer used, Sector = the next sector to copy, $FF when the track is done
;; Also: SETRH (D4040)
.proc SetCopyHeaders
    lda DriveNumber
    eor #1
    sta JobCommand

    ;; From the last buffer.
    ;; Also: SETR5 (D4040)
    FirstBuffer:
    lda #LAST_COPY_BUFFER
    sta Temporary2

    ;; The buffer's header, then the sector and the buffer below; past buffer 0, <Temporary2> goes back to 0.
    ;; Also: SETR3 (D4040)
    NextSector:
    lda Temporary2
    jsr Jobs::SetHeader::ForBuffer
    dec Sector
    bmi Return
    dec Temporary2
    bpl NextSector
    inc Temporary2

    ;; Returns.
    ;; Also: SETR6 (D4040)
    Return:
    rts
.endproc

;; Reads the blocks whose headers <SetCopyHeaders> set, from the source drive: a read job is started for each buffer
;; from <Temporary2> to <LAST_COPY_BUFFER> (<Jobs::Start>), all queued at once for the controller, then each is waited
;; for (<Jobs::Wait>).
;; In: Temporary2 = the lowest buffer, JobCommand = the source's drive
;; Out: JobCommand = the read job's command, X = <LAST_COPY_BUFFER>
;; Errors: those of reading the blocks, through <Jobs::Wait>
;; Also: READS (D4040)
.proc ReadCopyBlocks
    lda JobCommand
    ora #JOB_READ
    sta JobCommand
    ldx Temporary2

    ;; Starts each buffer's read.
    ;; Also: READS1 (D4040)
    StartNext:
    lda JobCommand
    jsr Jobs::Start
    cpx #LAST_COPY_BUFFER
    beq WaitAll
    inx
    bne StartNext

    ;; Then waits for each, from the lowest buffer.
    ;; Also: READS8 (D4040)
    WaitAll:
    ldx Temporary2

    ;; Waits for the buffer's read.
    ;; Also: READS3 (D4040)
    WaitNext:
    jsr Jobs::Wait

    ;; The last buffer done returns.
    ;; Also: READ10 (D4040)
    CheckLast:
    cpx #LAST_COPY_BUFFER
    beq Return
    inx
    bne WaitNext

    ;; Returns.
    ;; Also: READ15 (D4040)
    Return:
    rts
.endproc

;; Writes the blocks <ReadCopyBlocks> read to the destination drive, <DriveNumber>: a write job is started for each
;; buffer from <Temporary2> to <LAST_COPY_BUFFER>, then each is waited for. The headers are the same as the reads', the
;; ID included.
;; In: Temporary2 = the lowest buffer, DriveNumber = the destination
;; Out: JobCommand = the write job's command, X = <LAST_COPY_BUFFER>
;; Errors: those of writing the blocks (26, WRITE PROTECT ON, for one), through <Jobs::Wait>
;; Also: WRITES (D4040)
.proc WriteCopyBlocks
    lda #JOB_WRITE
    ora DriveNumber
    sta JobCommand
    ldx Temporary2

    ;; Starts each buffer's write; A is still the command, as <Jobs::Start> leaves it.
    ;; Also: WRIT0 (D4040)
    StartNext:
    jsr Jobs::Start

    ;; Up to the last buffer.
    ;; Also: WRIT30 (D4040)
    CheckLastStarted:
    cpx #LAST_COPY_BUFFER
    beq WaitAll
    inx
    bne StartNext

    ;; Then waits for each, from the lowest buffer.
    ;; Also: WRIT5 (D4040)
    WaitAll:
    ldx Temporary2

    ;; Waits for the buffer's write.
    ;; Also: WRIT10 (D4040)
    WaitNext:
    jsr Jobs::Wait

    ;; The last buffer done returns.
    ;; Also: WRIT15 (D4040)
    CheckLast:
    cpx #LAST_COPY_BUFFER
    beq Return
    inx
    bne WaitNext

    ;; Returns.
    ;; Also: WRIT20 (D4040)
    Return:
    rts
.endproc

;; Formats the disk in <DriveNumber>: the controller does it, with code the DOS gives it. The three pages of
;; <FormatCode> are copied to <Buffers>, buffers 0 to 2 (which the controller sees at $0500, where the code is built to
;; run); buffer 0's header gets <Track> and the drive's <DiskId>, the ID every header will carry; and an execute job
;; (<JOB_EXECUTE>) for the drive is put in buffer 0's place in <JobQueue> directly, with no retries. The DOS waits for
;; the controller to finish. Buffers 0 to 2 are overwritten whatever holds them, but a channel gets the highest free
;; buffer (<Files::GetBuffer>), so one of them is in use only when nine others are, or when OPEN "#0" to "#2" asked for
;; it.
;; In: DriveNumber = the drive, Track = 1, the first track
;; Errors: a job code other than 1, OK, ends the command as code 3 would, 21, READ ERROR, with buffer 0's header's
;;   track and sector, through <Errors::JobError>
;; Also: FORMAT (D4040)
.proc Format
    ldy #0

    ;; Copies the code, a byte of each page at a time.
    ;; Also: FMT102 (D4040)
    CopyCode:
    lda FormatCode,y
    sta Buffers,y
    lda FormatCode + 256,y
    sta Buffers + 256,y
    lda FormatCode + 512,y
    sta Buffers + 512,y
    iny
    bne CopyCode
    lda #0
    jsr Jobs::SetHeader::ForBuffer
    lda DriveNumber
    ora #JOB_EXECUTE
    sta JobQueue

    ;; Waits while the job's bit 7 says it is being done; then 1 is done well.
    ;; Also: FMT105 (D4040)
    Wait:
    lda JobQueue
    bmi Wait
    cmp #1
    beq Return
    lda #3
    ldx #0
    jmp Errors::JobError

    ;; Returns.
    ;; Also: FMT110 (D4040)
    Return:
    rts
.endproc

;; The C command, which copies files on and between the drives.
;;
;; C0:NEW=1:OLD copies a file; C0:NEW=0:OLD1,1:OLD2 joins several into a new file (<CopyFiles>), or, when the new name
;; is also the first old one, appends the others to it. With a single source name and a destination name beginning with
;; '*', as in C1:*=0:A*, every file the source pattern matches is copied with its own name (<CopyAllFiles>). With no
;; ':', as in C1=0, every file on one drive (after the '=') is copied to the other. Patterns are allowed only in a copy
;; of all. Reached through the command table.
;; Errors:
;;   30 = SYNTAX ERROR, the names' shape is wrong (or, without ':', the drives are), through <Fail>
;;   34 = SYNTAX ERROR, a ',' before the ':', through <ParseNames::AfterColon>
;;   and those of the copy
;; Also: DSKCPY (D4040)
.proc Copy
    jsr FindColon
    bne Parse

    ; No ':': copies all of one drive to the other. The source's name is a '*' at <COPY_ALL_END> - 1, name 1, and
    ; there are two names, the destination's and the source's.
    jsr ParseEquals
    lda #'*'
    ldx #COPY_ALL_END - 1
    stx FileNameStart + 1
    sta CommandBuffer,x
    inx
    stx CommandLength
    ldx #1
    stx FirstStreamEnd
    inx
    stx SecondStreamEnd
    jmp CopyAllFiles::FirstFile

    ;; The names (<ParseNames::AfterColon>, which checks them against C's pattern).
    ;; Also: DX0000 (D4040)
    Parse:
    jsr ParseNames::AfterColon

    ;; Their drives. One source name, with a destination starting with '*': a copy of all the files it matches.
    ;; Also: DX0005 (D4040)
    CheckCopyAll:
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

    ;; 30 SYNTAX ERROR.
    ;; Also: DX0010 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; A copy of named files: no pattern (bits 7 and 3), one destination and second names given; then <CopyFiles>.
    ;; Also: DX0020 (D4040)
    NoPatterns:
    lda Structure
    and #%11011001
    bne BadSyntax
    jmp CopyFiles
.endproc

;; Reads the two drives of a command such as D1=0 or C1=0: the digit after the '=' is the source's, in
;; <FileNameDrive>+1, and the digit before it the destination's, in <FileNameDrive>. They must be '0' or '1', and
;; differ.
;; In: X = the name index for the scan (<ScanFor>), Y = where to scan from
;; Out: FileNameDrive = the destination drive, FileNameDrive+1 = the source drive
;; Errors: 30 = SYNTAX ERROR, no '=', a character that is not a drive's digit, or the same drive twice
;; Also: PRSEQ (D4040)
.proc ParseEquals
    lda #'='
    jsr ScanFor
    bne Drives

    ;; 30 SYNTAX ERROR.
    ;; Also: X0015 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; The digit after the '=', then the one before it.
    ;; Also: X0020 (D4040)
    Drives:
    lda CommandBuffer,y
    jsr DriveDigit
    bmi BadSyntax
    sta FileNameDrive + 1
    dey
    dey
    lda CommandBuffer,y
    jsr DriveDigit
    bmi BadSyntax
    cmp FileNameDrive + 1
    beq BadSyntax
    sta FileNameDrive
    rts
.endproc

;; Copies every file the source pattern (name 1) matches from its drive to the drive of name 0, each with its own name.
;;
;; The pattern is first moved to end at <COPY_ALL_END>-1, since each file's name is copied into the buffer at 3 for the
;; copy (<CopyEntryName>). For each matching entry the search's state (the place in the directory, <Directory::Found>
;; and the rest) is pushed, the name is looked up on the destination (<Directory::FindAll>), which must not have it, and
;; the file is copied (<CreateCopy>); then the state is pulled and the search goes on (<Directory::FindFile>). The first
;; name that exists on the destination ends the command with 63, FILE EXISTS. The command ends with <Finish>.
;; Entry:
;;   FirstFile = with the pattern already in place (a C without ':' comes here)
;; In: FileNameStart+1 = the pattern's place, FileNameDrive = the destination drive, FileNameDrive+1 = the source's
;; Errors: 63, FILE EXISTS, and those of the search and of <CreateCopy>
;; Also: CPYDTD (D4040)
.proc CopyAllFiles
    lda FileNameStart + 1
    sta Temporary
    ldy #COPY_ALL_END
    ldx CommandLength
    sty CommandLength

    ;; Moves the pattern, from its last character, to end at <COPY_ALL_END>-1.
    ;; Also: MOVLP1 (D4040)
    MoveName:
    dey
    dex
    lda CommandBuffer,x
    sta CommandBuffer,y
    cpx Temporary
    bne MoveName
    sty FileNameStart + 1

    ;; The first match: the drives, then the search from the start (a C without ':' comes here).
    ;; Also: MOVLP2 (D4040)
    FirstFile:
    jsr Directory::ChooseDrives
    jsr SetUpCopyAll
    jsr Directory::FindFile::First
    bpl CopyFile
    bmi Done

    ;; After a copy: the search's state pulled, in the reverse of the order <CopyFile> pushed it.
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

    ;; The next match, the search going on after the last.
    ;; Also: EXLP1 (D4040)
    FindNext:
    jsr SetUpCopyAll
    jsr Directory::FindFile
    bpl CopyFile

    ;; No more: the command ends.
    ;; Also: ENDIT (D4040)
    Done:
    jmp Finish

    ;; A match: the search's state is pushed, since the copy searches the directories too.
    ;; Also: FIXIT (D4040)
    CopyFile:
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

    ;; The entry's name as name 0, looked up on the destination alone; then the copy, from name 1, the entry found.
    ;; Also: EXLP2 (D4040)
    MakeCopy:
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

;; Copies the 16 characters of the name of the entry at <BufferPointer>, padding included, to <CommandBuffer> at the
;; same places, 3 to 18, and makes it name 0.
;; In: BufferPointer = the entry
;; Out: FileNameStart = 3, Y = 19
;; Keeps: X
;; Also: TRFNME (D4040)
.proc CopyEntryName
    ldy #Directory::ENTRY_NAME
    sty FileNameStart

    ;; Each character.
    ;; Also: TRF0 (D4040)
    Loop:
    lda (BufferPointer),y
    sta CommandBuffer,y
    iny
    cpy #Directory::ENTRY_NAME_END
    bne Loop
    rts
.endproc

;; Sets up the copy of all's search for the next file: one pass, on the source's drive (name 1's), for the pattern,
;; which becomes name 0's as well; both names not yet found; and <FreeEntrySector> nonzero, so that the searches that
;; go on from an entry pass free entries without noting them in <FreeEntryIndex>, which is part of the search's state
;; (the first file's search sets it back to 0, harmlessly).
;;
;; Revision 2 also clears <RecordSize>. <Directory::MatchEntry> takes an entry's record size only while it is 0, and
;; <Files::OpenRead> leaves the last source's in it, so in revision 1 a relative file found after another relative file
;; was copied with that one's record size.
;; Out: DriveNumber = the source drive, DriveSearches = 0, FileNameStart = the pattern's place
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

;; Copies named files: looks the names up (<Directory::FindAll>). With two or more sources, the first of which is the
;; destination itself (the same drive, state, type and entry), the rest are appended to it; a relative file or a program
;; cannot be (64, FILE TYPE MISMATCH). Otherwise <CreateCopy> makes a new file. Then <Finish>.
;; Errors:
;;   62 = FILE NOT FOUND, a source is missing, through <CheckSources>
;;   63 = FILE EXISTS, the destination exists, through <CheckFiles>
;;   64 = FILE TYPE MISMATCH, the file to append to is a relative file or a program
;;   and those of the search and the copy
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

    ; An append: the sources must exist, and the first, the destination, is opened to read.
    jsr CheckSources
    lda #1
    sta SecondStreamStart
    jsr OpenSource
    jsr Files::ChannelType
    beq Mismatch
    cmp #TYPE_PROGRAM
    bne Append

    ;; 64 FILE TYPE MISMATCH (<Fail> does not return).
    ;; Also: COP01 (D4040)
    Mismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jsr Fail

    ;; The append: the destination's channel is moved from the internal read address to the write one and positioned
    ;; at its end (<Files::Append>), then <CreateCopy::CopySources> goes on from the second source.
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

    ;; An ordinary copy: <CreateCopy>, then <Finish>.
    ;; Also: COP10 (D4040)
    ToNew:
    jsr CreateCopy
    jmp Finish
.endproc

;; Makes a new file from the sources: they must exist and the destination not (<CheckFiles>, which also gives the new
;; file the first source's type); the destination is opened on the internal write channel on name 0's drive and added
;; to the directory; then each source's bytes are copied to it, and the channel is closed, which writes its last block,
;; closes its entry and writes the BAM.
;;
;; A source's last byte comes with the channel's <RELATIVE_LAST_RECORD> flag set (<GetInternalByte> sets it for a file
;; that is not relative): it is copied too, except from a relative file.
;; Entry:
;;   CopySources = copies the sources from X to <SecondStreamEnd>-1 (the append enters here)
;; In: X = the first source, at CopySources
;; Errors: 62, FILE NOT FOUND, and 63, FILE EXISTS, through <CheckFiles>; and those of the channels, the directory and
;;   the blocks
;; Also: CY (D4040)
.proc CreateCopy
    jsr CheckFiles
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr Files::OpenInternalWrite
    jsr Directory::AddEntry
    ldx FirstStreamEnd

    ;; Each source from X: it is opened (<OpenSource>), and <MoreBytes> set, for more to come.
    ;; Also: CY10 (D4040)
    CopySources:
    stx SecondStreamStart
    jsr OpenSource
    lda #CHANNEL_MORE
    sta MoreBytes
    jmp NextByte

    ;; The byte to the write channel.
    ;; Also: CY15 (D4040)
    Put:
    jsr Files::AcceptInternalByte

    ;; The next byte (<GetInternalByte>), until the source's last.
    ;; Also: CY20 (D4040)
    NextByte:
    jsr GetInternalByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Put
    jsr Files::ChannelType
    beq NextFile
    jsr Files::AcceptInternalByte

    ;; The next source, if any; else the copy's channel and file are closed.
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

;; Opens source <SecondStreamStart> for reading on the internal read channel: its drive, its entry's block (track 18,
;; the sector in <FileNameEntry>) and place, <FileType> from <FileNameDrive>, and any record size, then
;; <Files::OpenRead>. The pointer is set to its first data byte (1 for a relative file, 2 for others).
;; In: SecondStreamStart = the source's index
;; Out: DriveNumber = the source's drive, RecordSize = its entry's record size
;; Errors: those of reading the blocks and of opening the channel
;; Also: OPIRFL (D4040)
.proc OpenSource
    ldx SecondStreamStart
    lda FileNameDrive,x
    and #1
    sta DriveNumber
    lda #Directory::DIRECTORY_TRACK
    sta Track
    lda FileNameEntry,x
    and #Directory::ENTRY_SECTOR_BITS
    sta Sector
    jsr Files::OpenInternalRead

    ; The pointer at the entry: its offset's top bits, and 2, past the block's link.
    ldx SecondStreamStart
    lda FileNameEntry,x
    and #$FF - Directory::ENTRY_SECTOR_BITS
    ora #2
    jsr Files::SetPointer

    ; The type, and the record size the entry has (0 asks for none).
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

    ;; The pointer to Y.
    ;; Also: OPIR10 (D4040)
    SetPointer:
    tya
    jmp Files::SetPointer
.endproc

;; Reads the next byte of the internal read channel (secondary address 17) into <DataByte>; falls into AnyChannel.
;; Entry:
;;   AnyChannel = the same from the channel <SecondaryAddress> selects (APPEND comes here)
;; Out: DataByte = the byte, MoreBytes = 0 if it was the last, X = the channel; a last byte of a file that is not
;;   relative sets the channel's <RELATIVE_LAST_RECORD> flag
;; Errors: those of reading the next block
;; Also: GIBYTE (D4040)
.proc GetInternalByte
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress

    ;; The same from the channel <SecondaryAddress> selects (APPEND comes here): <DataByte> = the byte, <MoreBytes> = 0
    ;; if it was the last, and then, for a file that is not relative, the channel's last-record flag is set.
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

    ;; Returns.
    ;; Also: GIB20 (D4040)
    Return:
    rts
.endproc

;; The R command, R0:NEW=OLD: renames a file. The new name goes on the old name's drive: unless it gave that drive
;; itself, it is marked as defaulted, so the search for it takes both drives. The old name must exist and the new not
;; (<CheckFiles>). The old entry's block (track 18, still in <Track> from the search) is read, the new name written over
;; the old (16 characters, padded), and the block written back. Reached through the command table.
;; Errors:
;;   62 = FILE NOT FOUND, the old name does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   and those of the search and of reading and writing the block
;; Also: RENAME (D4040)
.proc Rename
    jsr SetDrives
    lda FileNameDrive + 1
    and #1
    sta FileNameDrive + 1
    cmp FileNameDrive
    beq LookUp
    ora #$80

    ;; Both names looked up, the old one's drive and entry's block read.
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
    and #Directory::ENTRY_SECTOR_BITS
    sta Sector
    jsr Files::ReadBlock
    jsr Jobs::Wait

    ; The pointer at the entry's name (its offset, 2 past the link, then 3), the new name over it, and the block
    ; written.
    pla
    and #$FF - Directory::ENTRY_SECTOR_BITS
    ora #2 + Directory::ENTRY_NAME
    jsr Files::SetPointer
    jsr Files::GetActiveBuffer
    tay
    ldx FileNameStart
    lda #Directory::NAME_LENGTH
    jsr CopyName
    jsr Files::WriteBuffer
    jsr Jobs::Wait
    jmp Finish
.endproc

;; Checks that every source (names <FirstStreamEnd> to <SecondStreamEnd>-1) was found: its <FileNameTrack>, less the
;; pattern bit, is not 0. <FileType> = the first source's type.
;; Out: X = the last destination's index, one less than <FirstStreamEnd>, FileType = the first source's type
;; Errors: 62 = FILE NOT FOUND, through <Fail>
;; Also: CHKIN (D4040)
.proc CheckSources
    lda FileNameDrive + 1
    and #TYPE_MASK
    lsr a
    sta FileType
    ldx SecondStreamEnd

    ;; Each source, from the last.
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

    ;; Returns.
    ;; Also: CK20 (D4040)
    Return:
    rts
.endproc

;; Checks the sources (<CheckSources>), then that no destination (names 0 to <FirstStreamEnd>-1) exists.
;; Out: X = $FF, FileType = the first source's type
;; Errors: 62 = FILE NOT FOUND, through <CheckSources>; 63 = FILE EXISTS, through <Fail>
;; Also: CHKIO (D4040)
.proc CheckFiles
    jsr CheckSources

    ;; Each destination, from the last.
    ;; Also: CK25 (D4040)
    Test:
    lda FileNameTrack,x
    and #$7F
    beq Next
    lda #ERROR_FILE_EXISTS
    jmp Fail

    ;; The next.
    ;; Also: CK30 (D4040)
    Next:
    dex
    bpl Test
    rts
.endproc

.endscope

.scope Directory continued

;; The V command, V0: the BAM is rebuilt from the directory. Every block is marked free, then used for each closed
;; file's chain, for a relative file's side sectors too, and for the directory's own chain, from the BAM's block, 18/0.
;; An entry of a file that was never closed is deleted, so its blocks stay free. The BAM is then checked
;; (<Bam::WriteForChannel::ForDrive>) and written.
;;
;; A read error during the rebuild leaves the drive's BAM as it was: <Errors::JobError> reads it again for this
;; command. A 66, which <Jobs::Start> reports before any job runs, does not: the half-rebuilt BAM stays in RAM, to be
;; written with the next write of the BAM. The command ends by jumping to <Commands::Finish>, which returns to the
;; caller.
;; Errors: 66, ILLEGAL TRACK OR SECTOR, for a link off the disk; 71, DIR ERROR, for a track whose count does not
;;   match its bits; and the errors of reading the directory and the chains and of writing the BAM
;; Also: VERDIR (D4040)
;; Also: VALDAT (D4040)
.proc Validate
    ; The drive, its BAM read, then rebuilt in RAM with every block free; and the directory's first entry in use.
    jsr Commands::ParseDriveOnly
    jsr Bam::InitializeDrive
    jsr Bam::SetPointerAndBuildEmpty
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne CheckEntry

    ;; The directory's end: its own chain, from 18/0, is marked used, then the BAM is checked and written for the
    ;; drive.
    ;; Also: VD10 (D4040)
    Finish:
    lda #0
    sta Sector
    lda #DIRECTORY_TRACK
    sta Track
    jsr MarkFileBlocks
    lda DriveNumber
    jsr Bam::WriteForChannel::ForDrive
    jmp Commands::Finish

    ;; A closed file: its first block is kept on the stack while a relative file's side sectors are marked.
    ;; Also: VD15 (D4040)
    ClosedFile:
    iny
    lda (BufferPointer),y
    pha
    iny
    lda (BufferPointer),y
    pha
    ldy #ENTRY_SIDE_SECTOR
    lda (BufferPointer),y
    beq DataBlocks
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    jsr MarkFileBlocks

    ;; The file's own chain.
    ;; Also: VD17 (D4040)
    DataBlocks:
    pla
    sta Sector
    pla
    sta Track
    jsr MarkFileBlocks

    ;; The next entry in use, the block read again; the directory's end finishes.
    ;; Also: VD20 (D4040)
    NextFile:
    jsr Search::Again
    beq Finish

    ;; An entry: closed (bit 7 of its type), or deleted.
    ;; Also: VD25 (D4040)
    CheckEntry:
    ldy #0
    lda (BufferPointer),y
    bmi ClosedFile
    jsr DeleteEntry
    jmp NextFile
.endproc

;; Marks a chain of blocks used in <DriveNumber>'s BAM (<Bam::MarkUsed>), from <Track> and <Sector> along their links,
;; read on the internal read channel, which is freed at the end. A block already used is not counted again.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: 66, ILLEGAL TRACK OR SECTOR, for a link off the disk, and the errors of reading the blocks
;; Also: MRKBAM (D4040)
.proc MarkFileBlocks
    jsr Bam::SetPointer
    jsr Bam::MarkUsed
    jsr Files::OpenInternalRead

    ;; Each block: its link, track 0 for the last, when the channel is freed.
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

    ;; The next block used, and read.
    ;; Also: MRK1 (D4040)
    Mark:
    jsr Bam::MarkUsed
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Bam continued

;; Points <BamPointer> at <DriveNumber>'s BAM (<SetPointer>), then falls into <BuildEmpty>.
;; In: DriveNumber = the drive
;; Also: NEWMPV (D4040)
.proc SetPointerAndBuildEmpty
    jsr SetPointer
    ; Falls into BuildEmpty.
.endproc

;; Builds an empty BAM at <BamPointer>: the link to the directory's first block, 18/1, then for each track from 1 to
;; 35 its count of sectors (<SectorsOnTrack>) and a bit set for each, every block free, the directory's included. The
;; format letter (byte 2), byte 3 and the label are left as they are.
;; In: BamPointer = the BAM
;; Out: Y = the end of the tracks' entries, X = 3, the bytes of bits
;; Also: NEWMAP (D4040)
.proc BuildEmpty
    ldy #0
    lda #Directory::DIRECTORY_TRACK
    sta (BamPointer),y
    iny
    tya
    sta (BamPointer),y
    iny
    iny
    iny

    ;; A track's entry, at Y: its count of sectors, then as many bits set, from bit 0 of the first byte, shifted into
    ;; <Temporary> to <Temporary2>.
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

    ;; A bit for each sector.
    ;; Also: NM20 (D4040)
    SetBits:
    sec
    rol Temporary
    rol Temporary1
    rol Temporary2
    dex
    bne SetBits

    ;; The three bytes of bits; then the next track, up to the last.
    ;; Also: NM30 (D4040)
    StoreBits:
    lda Temporary,x
    sta (BamPointer),y
    iny
    inx
    cpx #TRACK_ENTRY_SIZE - 1
    bcc StoreBits
    cpy #TRACK_LIMIT * TRACK_ENTRY_SIZE
    bcc NextTrack
    rts
.endproc

.endscope

;; The $E000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $E0. Each revision's chip has its own.
;; Also: ECHKSM (D4040)
MiddleRomChecksum:
    .if REVISION = 1
    .byte $47
    .else
    .byte $45
    .endif

.scope Commands continued

;; The place in the command of an M command's count (for M-R and M-W), after M-, the letter and the address's two
;; bytes; M-W's bytes follow it.
MEMORY_COUNT = 5

;; M-R, M-W and M-E: reads, writes or executes the DOS processor's memory (M-R then the address and the count). The '-'
;; must be character 1, else 31 SYNTAX ERROR; the address comes from characters 3 and 4, as binary bytes, low first,
;; into <Temporary>. M-R reads, M-W writes from character 6 on (character 5 is the count), M-E jumps to the address.
;; None of them ends through <Finish>. M-W returns to the idle loop with the error channel as <Execute> set it, 00, OK.
;; M-R with a count points the error channel at the memory (<CommandPointer>+2 and +3,
;; <ChannelLastByte>+<MESSAGE_CHANNEL>, through <Files::NextByte::ErrorReady>), so the bytes are read on channel 15;
;; with one byte it sends <DataByte>, then a RETURN with EOI that ends the read, and the message is reset to 00, OK. M-E
;; returns only if the code it calls does. Reached through the command table.
;; Errors: 31 = SYNTAX ERROR, no '-' or a letter other than R, W or E, through <Fail>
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

    ;; M-E: jumps to the address; the code's RTS returns to the idle loop.
    ;; Also: MEMEX (D4040)
    Jump:
    jmp (Temporary)

    ;; M-R: the byte at the address goes into <DataByte>. With a count (character 5) of 0 or 2 or more, the error
    ;; channel's pointer is set to the address plus one (the first byte goes through <DataByte>; only the low byte
    ;; moves, so an address ending $FF wraps in its page) and its last byte to the address plus the count less one (0
    ;; gives 256 bytes), so the bytes are read on channel 15 straight from memory, within the address's page. A count of
    ;; 1, or none, takes <OneByte>.
    ;; Also: MEMRD (D4040)
    Read:
    lda (Temporary),y
    sta DataByte
    lda CommandLength
    cmp #MEMORY_COUNT + 1
    bcc OneByte
    ldx CommandBuffer + MEMORY_COUNT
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

    ;; One byte: <Files::NextByte::ErrorEnd> resets the error channel's pointer to its buffer less one, and
    ;; <Files::NextByte::ErrorReady> makes <DataByte> ready to talk.
    ;; Also: M30 (D4040)
    OneByte:
    jsr Files::FindReadChannel
    jmp Files::NextByte::ErrorEnd

    ;; 31 SYNTAX ERROR.
    ;; Also: MEMERR (D4040)
    BadSyntax:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of
    ;; 0 writes one, the loop testing at its end). Then returns to the idle loop without <Finish>. The listing's second
    ;; name, MEMWRT, is the same address as M10.
    ;; Also: MEMWRT (D4040)
    ;; Also: M10 (D4040)
    Write:
    lda CommandBuffer + MEMORY_COUNT + 1,y
    sta (Temporary),y
    iny
    cpy CommandBuffer + MEMORY_COUNT
    bcc Write
    rts
.endproc

;; U: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry (<UserJump>), then
;; <Finish>. Reached through the command table.
;; Entry:
;;   Reset = <UserVectorsPointer> = <UserCommandVectors>, the ROM's table (start-up calls it)
;; Also: USER (D4040)
.proc User
    ldy CommandBuffer + 1
    cpy #'0'
    bne Run

    ;; Sets <UserVectorsPointer> to <UserCommandVectors>, the ROM's table. Start-up calls it.
    ;; Also: USRINT (D4040)
    Reset:
    lda #<UserCommandVectors
    sta UserVectorsPointer
    lda #>UserCommandVectors
    sta UserVectorsPointer + 1
    rts

    ;; The entry for the character, then <Finish>.
    ;; Also: US10 (D4040)
    Run:
    jsr UserJump
    jmp Finish
.endproc

;; Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the
;; first (<UserRead>), U2 or UB the second (<UserWrite>), U3 to U8 (UC to UH) the six jumps into buffer 2 at $1300, U9
;; or UI the processor's NMI vector, U: or UJ its reset vector and U; or UK its interrupt vector, the ROM's table
;; ending with the 6502's own vectors. U< to U? (UL to UO) take an address from past the table's end, which wraps round
;; to the start of zero page. M-W can point <UserVectorsPointer> at a table of the user's own; U0 puts it back.
;; In: Y = the command's second character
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

;; OPEN "#": makes a direct-access channel, a buffer the block commands (B-R, B-W, B-P, U1, U2) read and write through.
;; "#" alone takes any free buffer; "#n" takes buffer n if it is free and below <BAM_BUFFER> (0 to 11), else 70, NO
;; CHANNEL. The channel can be read and written, its first byte is the buffer's number (which the computer reads to know
;; it), and its pointer is at 1. <Files::Open> jumps here; it ends through <Commands::Finish>.
;; In: CommandLength = the name's length, SecondaryAddress = the channel's secondary address
;; Errors: 70 = NO CHANNEL, the buffer is taken or does not exist, or no channel is free, through <Commands::Fail>
;; Also: OPNBLK (D4040)
.proc OpenDirect
    ldx CommandLength
    dex
    bne Requested
    lda #1
    jsr GetReadChannel
    jmp SetChannel

    ;; 70 NO CHANNEL.
    ;; Also: OB05 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; '#n': n from character 1 (parsed by <Commands::BlockParameters::FromY>) into <FileNameSector>; its bit is made in
    ;; <Temporary> and <Temporary1>.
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

    ;; The buffer's bit, carried up n places.
    ;; Also: OB15 (D4040)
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
    lda #0
    jsr GetReadChannel
    ldx Channel
    lda FileNameSector
    sta ChannelBuffer,x

    ;; The channel is set up: <SecondaryChannels>' bit 6 (reads and writes), <ChannelLastByte> $FF, ready to talk and
    ;; listen, the buffer's number as the first byte to read, the pointer at 1, the direct type. Then
    ;; <Commands::Finish>.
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

;; The cursor-right character ($1D), which the block commands accept between their numbers, as they do spaces and
;; commas.
CURSOR_RIGHT = $1D

;; B-: the block commands, B-A, B-F, B-R, B-W, B-E and B-P. It finds the '-', looks the next letter up in
;; <Block::Subcommands> (no ',' before it, else 30 SYNTAX ERROR; not there, 31), sets <CommandNumber> to its index with
;; bit 7 set, parses the numbers that follow (<BlockParameters>), and jumps to its handler. Reached through the command
;; table.
;; Entry:
;;   BadSyntax = 30 SYNTAX ERROR, which <BlockParameters> reaches too
;; Errors:
;;   30 = SYNTAX ERROR, a ',' before the '-' or too many numbers, through <Fail>
;;   31 = SYNTAX ERROR, no '-' or an unknown letter, through <Fail>
;; Also: BLOCK (D4040)
.proc Block
    ldy #0
    ldx #0
    lda #'-'
    jsr ScanFor
    bne Dash

    ;; 31 SYNTAX ERROR (no '-' or an unknown letter).
    ;; Also: BLK10 (D4040)
    BadCommand:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; 30 SYNTAX ERROR. An entry of <Block>, since <BlockParameters> comes here with too many numbers.
    ;; Also: BLK30 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; The '-': no ',' before it, then the letter after.
    ;; Also: BLK40 (D4040)
    Dash:
    txa
    bne BadSyntax
    ldx #BLOCK_SUBCOMMAND_COUNT - 1
    lda CommandBuffer,y

    ;; Each letter, from the last.
    ;; Also: BLK50 (D4040)
    Search:
    cmp Subcommands,x
    beq Dispatch
    dex
    bpl Search
    bmi BadCommand

    ;; <CommandNumber> = the index with bit 7 set; the numbers; then the handler from <SubcommandHandlers> into
    ;; <Temporary>, and jumps there.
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

    ;; The block commands' letters: A, F, R, W, E, P.
    ;; Also: BCTAB (D4040)
    Subcommands:
    .byte "AFRWEP"

    ;; Their handlers, in <Subcommands>' order: <BlockAllocate>, <BlockFree>, <BlockRead>, <BlockWrite>, <BlockExecute>,
    ;; <SetBufferPosition>.
    ;; Also: BCJMP (D4040)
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
;; <FirstStreamEnd> counts them. A fifth number is 30 SYNTAX ERROR.
;; Entry:
;;   FromY = from character Y (<Files::OpenDirect> comes here for "#n")
;; Out: FirstStreamEnd = the numbers, FileNameSector = their low bytes, FileNameTrack = their high
;; Errors: 30 = SYNTAX ERROR, too many numbers, through <Block::BadSyntax>
;; Also: BLKPAR (D4040)
.proc BlockParameters
    ldy #0
    ldx #0
    lda #':'
    jsr ScanFor
    bne FromY
    ldy #3

    ;; From character Y (<Files::OpenDirect> comes here for "#n"): a separator is skipped.
    ;; Also: BP05 (D4040)
    FromY:
    lda CommandBuffer,y
    cmp #' '
    beq Skip
    cmp #CURSOR_RIGHT
    beq Skip
    cmp #','
    bne Number

    ;; Past a separator; at the string's end, returns.
    ;; Also: BP10 (D4040)
    Skip:
    iny
    cpy CommandLength
    bcc FromY
    rts

    ;; A number, then the next; the fifth is a syntax error.
    ;; Also: BP20 (D4040)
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
;; Out: X = the list's index, <FirstStreamEnd>; SecondStreamStart = the place after the number, Temporary3 = the
;;   high byte
;; Also: ASCHEX (D4040)
.proc ParseNumber
    lda #0
    sta Temporary
    sta Temporary + 1
    sta Temporary + 3
    ldx #$FF

    ;; Each digit, the earlier ones moved up through <Temporary>, <Temporary1> and <Temporary2>.
    ;; Also: AH10 (D4040)
    Digit:
    lda CommandBuffer,y
    cmp #'0' + 16
    bcs Convert
    cmp #'0'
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

    ;; <SecondStreamStart> = Y; the digits times their place values are summed.
    ;; Also: AH20 (D4040)
    Convert:
    sty SecondStreamStart
    clc
    lda #0

    ;; Each place, units first (X from $FF; the first INX gives 0, <PlaceValues> entry 0 is 1; <Temporary> holds the
    ;; last digit), then tens and hundreds.
    ;; Also: AH30 (D4040)
    Place:
    inx
    cpx #3
    bcs Store
    ldy Temporary,x

    ;; Adds the place value once per unit of the digit, carrying into <Temporary3>.
    ;; Also: AH35 (D4040)
    Add:
    dey
    bmi Place
    adc PlaceValues,x
    bcc Add
    clc
    inc Temporary + 3
    bne Add

    ;; Into the parameter list at <FirstStreamEnd>.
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

;; 1, 10, 100: the decimal places.
;; Also: DECTAB (D4040)
PlaceValues:
    .byte 1, 10, 100

;; B-F drive track sector: checks the block (<CheckBlock>), frees it in the drive's BAM in RAM (<Bam::MarkFree>),
;; then <Finish>. The BAM goes to the disk when it is next written.
;; Errors: 66 = ILLEGAL TRACK OR SECTOR, through <CheckBlock>
;; Also: BLKFRE (D4040)
.proc BlockFree
    jsr CheckBlock
    jsr Bam::MarkFree
    jmp Finish
.endproc

;; B-A drive track sector: allocates a block in the drive's BAM in RAM. A free block is marked used and the command ends
;; well; a used one is 65, NO BLOCK, with the next free block after it in the message (the rest of its track, then the
;; following tracks to 35, the directory's included), not allocated, or track and sector 0 when none is left.
;; <PendingError> is used as a flag: nonzero once the block asked for was found used.
;; Errors: 65 = NO BLOCK, the block is in use, through <Errors::Abort>; 66 = ILLEGAL TRACK OR SECTOR, through
;;   <CheckBlock>; 71, DIR ERROR, for a track whose count does not match its bits (<Bam::LoadTrack>)
;; Also: BLKALC (D4040)
.proc BlockAllocate
    jsr CheckBlock
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1

    ;; The track's bits (<Bam::LoadTrack>), shifted down to the sector's.
    ;; Also: BA10 (D4040)
    NextTrack:
    jsr Bam::LoadTrack

    ;; The sector's bit into carry: set is free. A used one: the next sector, with <PendingError> set, and after the
    ;; track's last, sector 0 of the next track.
    ;; Also: BA20 (D4040)
    Search:
    jsr Bam::LoadTrack::ShiftOnce
    bcs Free
    ldx Sector
    inx
    stx Sector
    stx PendingError
    cpx Work0
    bcc Search
    lda #0
    sta Sector
    ldx Track
    inx
    stx Track
    cpx #TRACK_LIMIT
    bcs Taken
    jsr CheckBlock::CheckTrack
    jmp NextTrack

    ;; None left: track 0, with sector 0.
    ;; Also: BA30 (D4040)
    Taken:
    sta Track

    ;; 65 NO BLOCK, with <Track> and <Sector>.
    ;; Also: BA35 (D4040)
    NoBlock:
    lda #ERROR_NO_BLOCK
    jmp Errors::Abort

    ;; A free block: the one asked for is allocated; another is reported.
    ;; Also: BA40 (D4040)
    Free:
    ldx PendingError
    bne NoBlock
    jsr Bam::MarkUsed
    jmp Finish
.endproc

;; Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer
;; (<Jobs::ReadTrackSector>).
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, and the errors of reading the block
;; Also: BLKRD2 (D4040)
.proc FetchBlock
    jsr CheckChannelBlock
    jmp Jobs::ReadTrackSector
.endproc

;; Returns the channel's byte at its pointer, without moving it.
;; Out: A = the byte, X = twice the active buffer's number, Y = <Channel>
;; Also: GETSIM (D4040)
.proc PeekByte
    jsr Files::BufferIndexes
    lda (BufferPositions,x)
    rts
.endproc

;; Fetches the block (<FetchBlock>), then puts the block's first byte into <ChannelLastByte>, the last byte to read, and
;; makes the channel ready to talk and listen, its pointer at 0.
;; Out: Y = the channel
;; Errors: as <FetchBlock>'s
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

;; B-R channel drive track sector: reads the block, whose bytes are then read from byte 1 to the count in byte 0. Then
;; <Finish>.
;; Errors: as <FetchBlock>'s
;; Also: BLKRD (D4040)
.proc BlockRead
    jsr FetchCountedBlock
    jsr Files::NextByte::NextRandom
    jmp Finish
.endproc

;; U1 (the first entry of <UserCommandVectors>), U1:channel drive track sector: the parameters (<User> does not parse
;; them), the block, and all 256 bytes to read from byte 0, <ChannelLastByte> $FF. Then <Finish>.
;; Errors: as <FetchBlock>'s, and 30, SYNTAX ERROR, for too many numbers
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

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the last byte written, at least 1), the
;; block written, the channel's next byte made ready. Then <Finish>.
;;
;; Revision 1 makes the byte ready with Y as <Jobs::WriteTrackSector> leaves it, the buffer's number times 8 (from
;; <Jobs::SetHeader::ForBuffer>), not the channel, so the byte and the channel's status are stored at another channel's
;; place, or past the tables. Revision 2 loads Y with <Channel> first.
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, and the errors of writing the block
;; Also: BLKWT (D4040)
.proc BlockWrite
    jsr CheckChannelBlock
    jsr Files::GetPointer
    tay
    dey
    cmp #2
    bcs SetCount
    ldy #1

    ;; The count into byte 0; X, the buffer's place in <BufferPositions>, kept on the stack.
    ;; Also: BW10 (D4040)
    SetCount:
    lda #0
    jsr Files::SetPointer
    tya
    jsr Files::PutByte
    txa
    pha

    ;; The block written; then the channel's byte at its pointer, 1.
    ;; Also: BW20 (D4040)
    Write:
    jsr Jobs::WriteTrackSector
    pla
    tax
    .if REVISION = 2
    ldy Channel
    .endif
    jsr Files::NextByte::RandomAtPointer
    jmp Finish
.endproc

;; U2 (the second entry of <UserCommandVectors>), U2:channel drive track sector: the parameters, then the buffer
;; written as it is. Then <Finish>.
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, 30, SYNTAX ERROR, and the errors of writing the block
;; Also: UBLKWT (D4040)
.proc UserWrite
    jsr BlockParameters
    jsr CheckChannelBlock
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; <Finish>.
;; Errors: as <FetchBlock>'s, and those of the code called
;; Also: BLKEXC (D4040)
.proc BlockExecute
    jsr FetchBlock
    lda #0

    ;; <Temporary> = the buffer's address, page and low byte A.
    ;; Also: BE05 (D4040)
    SetAddress:
    sta Temporary
    ldx JobNumber
    lda BufferPages,x
    sta Temporary + 1
    jsr Call
    jmp Finish

    ;; JMP (<Temporary>), which the JSR before it makes a call.
    ;; Also: BE10 (D4040)
    Call:
    jmp (Temporary)
.endproc

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read. Then
;; <Finish>.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>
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

;; Takes the next parameter (<NameIndex>, moved on) as a channel's secondary address: 2 to 13 with an open channel, else
;; 70 NO CHANNEL. <SecondaryAddress> and <JobNumber>, its buffer, are set.
;; Out: SecondaryAddress = the secondary address, Channel = its channel, JobNumber = A = its active buffer
;; Errors: 70 = NO CHANNEL, through <Fail>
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

    ;; 70 NO CHANNEL.
    ;; Also: BT15 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Fail

    ;; <SecondaryAddress> set and the channel found.
    ;; Also: BT20 (D4040)
    Valid:
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcs NoChannel
    jsr Files::GetActiveBuffer
    sta JobNumber
    rts
.endproc

;; Finds the block command's channel (<FindBlockChannel>); falls into <CheckBlock>.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>; as <CheckBlock>'s
;; Also: BKOTST (D4040)
.proc CheckChannelBlock
    jsr FindBlockChannel
    ; Falls into CheckBlock.
.endproc

;; Reads the block's place from the parameters at <NameIndex>: <DriveNumber>, <Track> and <Sector>; the track and
;; sector are checked (<Jobs::CheckTrackSector>), then the drive's LED is lit.
;; Entry:
;;   CheckTrack = checks <Track> and <Sector> as they are (<BlockAllocate> comes here for each new track)
;; Out: Work0 = the track's count of sectors
;; Errors: 66 = ILLEGAL TRACK OR SECTOR, through <Jobs::CheckTrackSector>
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

    ;; The track and sector checked; <Work0> = the track's sectors; the LED.
    ;; Also: BT05 (D4040)
    CheckTrack:
    jsr Jobs::CheckTrackSector
    sta Work0
    jmp TurnOnActivityLed
.endproc

.endscope
