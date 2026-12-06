; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE DIRECTORY, THE COMMAND PARSER AND OPEN ($EF28-$F8C7)
;
; The directory listing that LOAD "$" reads, the count of free blocks, the command channel's parser and its file name
; tables, the choice of drive, the directory search, a new file's directory entry, and OPEN.
;
; The 2040 is a dual drive: drive 0 and drive 1 are both real, each with its own BAM kept in RAM (<BamPages>), so a
; command's names can each name a drive, and a name without one is looked for on both. The DOS processor does no disk
; work itself: it puts a job (read, write, seek) in the job queue at <JobQueue> for a buffer, and the controller, the
; drive's second processor, does it (docs/Pet.md, the disk drives).
;
; These routines are the ancestors of DOS 2.0's (Dos4040.Commands.asm and Dos4040.Files.asm). DOS 1.2 has no relative
; files and no automatic initialization of a changed disk, keeps its command buffer in the zero page, and has slips
; DOS 2.0 put right; each routine's comment says where it differs.

; The directory's layout, which these routines share.
.scope Directory continued

;; The sector of the directory's first block. Sector 0 of track 18 is the BAM's, which links to it.
FIRST_SECTOR = 1

;; A directory entry's 32 bytes, eight entries to a block. The first entry's first two bytes are the
;; block's link; every other entry's two are unused, so an entry is reached at its type byte, 2 past its start.
ENTRY_SIZE = 32

;; The entries of a directory block after the first, which <EntriesLeft> counts down from.
ENTRIES_AFTER_FIRST = 7

;; The most characters a file's name has.
NAME_LENGTH = 16

;; The offset of the file's name in an entry, as <BufferPointer> points at the entry's type byte: its <NAME_LENGTH>
;; characters, padded with shifted spaces (<NAME_PADDING>).
ENTRY_NAME = 3

;; The offset after the last character of an entry's name.
ENTRY_NAME_END = ENTRY_NAME + NAME_LENGTH

;; The offset of the first block (track, then sector) of the chain that replaces the file's, when OPEN's name starts
;; with "@", until the file is closed (<CloseEntry>).
ENTRY_REPLACEMENT = 26

;; The offset of the file's size in blocks in an entry, a word, low byte first.
ENTRY_BLOCKS = 28

;; A file type's bit 6, which DOS 2.0 uses for a locked file. DOS 1.2 only copies it, into a found name's
;; <FileNameDrive> (<MatchEntry>).
ENTRY_LOCKED = $40

;; The shifted space ($A0) that pads a name to its 16 characters, which the PET shows as a space.
NAME_PADDING = $A0

; Bits of a name's FileNameDrive entry once MatchEntry has found its file. Bit 7 (defaulted) and bit 0 (the drive) are
; SetDrives', bit 6 is the entry's ENTRY_LOCKED bit, and bits 1 to 4 are the file's type times 2.

;; The file was never closed: its entry's type lacks bit 7, which the file's closing sets.
NAME_NOT_CLOSED = $20

;; The file's type, times 2, as <MatchType> holds a type to match.
NAME_TYPE_BITS = $1E

;; Of a name's <FileNameEntry>: the sector of the directory block that holds its entry. The other three bits, $E0, are
;; the entry's place in the block, its offset with the low five bits cleared.
ENTRY_SECTOR_BITS = $1F

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer.
;;
;; The program's first two bytes are its load address, <LISTING_LOAD_ADDRESS>. Then each line is a link word
;; (<LINK_PLACEHOLDER>), its line number, the line's 27 bytes of text from <ListingLine> and a 0: 32 bytes with the line
;; number's two, so a buffer holds eight lines. The first line is the disk's header, which <Files::LoadDirectory> has
;; built with <HeaderLine>; the others come from <NextLine>, until the `BLOCKS FREE.` line, then the zero bytes that
;; end the program. The header's text is two bytes shorter than the others', which makes room for the load address, so
;; the first buffer holds eight lines as well.
;;
;; The header's line number is <DriveNumber> as the listing starts (DOS 2.0 takes it from <BlockTotal>, which its
;; header routine sets): when a search of both drives found nothing on the first, that is the second drive's number,
;; under the first drive's header.
;;
;; A slip: after <Files::SetPointer> has set the buffer's pointer to 0, a second store of 0 goes to <BufferPositions>
;; plus the buffer's number, not twice it, so it lands in the pointer of the buffer numbered half as much (rounded
;; down): in its place for an even buffer, in its page for an odd one. DOS 2.0 dropped the store.
;; In: DriveNumber = the drive, ListingLine = the header's text, with the internal channel's search at the first
;;   matching entry
;; Out: A = <DataByte>, the channel's buffer full, or holding all of the listing, with its pointer at 0, the listing
;;   active and the channel ready to talk
;; Errors: 70, NO CHANNEL, when no channel or buffer is free; and the errors of reading the directory
;; Entry:
;;   FillBuffer = fills the active buffer with the next lines, from the next entry (<NextListingByte> enters here for
;;     each buffer after the first)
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
    ; The slip: X is the buffer's number, not its place in BufferPositions.
    lda #0
    sta BufferPositions,x

    ; The load address, then the header line: the placeholder link, the drive as its number, and its text.
    lda #<LISTING_LOAD_ADDRESS
    jsr Files::PutByte
    lda #>LISTING_LOAD_ADDRESS
    jsr Files::PutByte
    lda #LINK_PLACEHOLDER
    jsr Files::PutByte
    jsr Files::PutByte
    lda DriveNumber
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
    BufferFull:
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    lda #CHANNEL_TALK
    ldy Channel
    sta ListingActive
    sta a:ChannelStatus,y
    lda DataByte
    rts

    ;; Puts in the last line, `BLOCKS FREE.` with the drive's free blocks as its number, then the program's end, three
    ;; zeros: the line's own, and the zero link that no next line follows. The channel's last byte is the one before the
    ;; buffer's pointer, so reading stops there, with EOI. Ends in <BufferFull>.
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
    lda a:BufferPositions,y
    ldx Channel
    sta ChannelLastByte,x
    dec ChannelLastByte,x
    jmp BufferFull
.endproc

;; Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer.
;; Out: Y = <LISTING_TEXT_LENGTH>
;; Errors: 61, FILE NOT OPEN, when there is no active buffer
.proc PutLineText
    ldy #0

    ;; Puts each byte.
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
;; Out: A = the byte (but see Refill)
;; Errors: 61, FILE NOT OPEN, from the refill's <Files::PutByte>, and the errors of reading the directory for the next
;;   lines
.proc NextListingByte
    jsr Files::GetByte
    beq BufferEnd
    rts

    ;; The byte was the buffer's last: if the listing ends in this buffer, its status says the byte is the last, and
    ;; otherwise the next lines are put in.
    BufferEnd:
    sta DataByte
    ldy Channel
    lda a:ChannelLastByte,y
    beq Refill

    ; The listing's last byte.
    lda #CHANNEL_TALK_LAST
    sta a:ChannelStatus,y
    lda DataByte
    rts

    ;; Puts the next lines in the buffer, and gives the byte, as <StartListing::BufferFull> returns <DataByte>.
    ;;
    ;; A bug DOS 2.0 kept until its second revision: the refill reads the directory, and when it goes on to the next
    ;; directory block, <Files::FollowLink> reads through <Files::ReadByte>, which stores the last byte of the block
    ;; just left (the high byte of its eighth entry's block count) in <DataByte>. The listing's byte, the 0 that ends
    ;; the buffer's last line, is then replaced by that byte: harmless while it is 0, but a file of 256 blocks or more
    ;; in that place corrupts the line BASIC loads.
    Refill:
    jmp StartListing::FillBuffer
.endproc

.endscope

.scope Bam continued

;; Adds up the free blocks of <DriveNumber>'s disk, from the free count of each track in its BAM (<BamPages>), and puts
;; the sum in <BlockTotal>. The directory track, 18, is left out, as the directory's own: the listing's `BLOCKS FREE.`
;; counts only the blocks a file can have.
;;
;; DOS 2.0 counts up to the last track; this one counts the 34 tracks down in <Temporary>+2.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks, low byte then high; X = the drive, Y = 0
.proc CopyFreeBlocks
    ;; The bytes of a track's entry in the BAM: its count of free sectors, then three bytes of bits. Track 1's count
    ;; is at this offset.
    TRACK_BYTES = 4

    ;; The tracks counted: 1 to 35, but the directory's.
    TRACKS_COUNTED = TRACK_LIMIT - 2

    ; Temporary points at track 1's count in the drive's BAM, and Temporary+2 counts the tracks.
    ldx DriveNumber
    lda BamPages,x
    sta Temporary + 1
    lda #TRACK_BYTES
    sta Temporary
    lda #0
    sta BlockTotal
    sta BlockTotal + 1
    lda #TRACKS_COUNTED
    sta Temporary + 2

    ;; Adds the track's count to <BlockTotal>, a word.
    Add:
    ldy #0
    clc
    lda (Temporary),y
    adc BlockTotal
    sta BlockTotal
    lda BlockTotal + 1
    adc #0
    sta BlockTotal + 1
    lda Temporary

    ;; On to the next track's count, past the directory track's.
    NextTrack:
    clc
    adc #TRACK_BYTES
    cmp #Directory::DIRECTORY_TRACK * TRACK_BYTES
    beq NextTrack
    sta Temporary
    dec Temporary + 2
    bne Add
    rts
.endproc

.endscope

.scope Commands continued

;; The length of the name <FindNameEnd> found, in a temporary.
NameLength = Temporary + 3

;; Runs the string in <CommandBuffer>, which the PET sent to the command channel, or which came with an OPEN of
;; secondary address 15 (<Files::Open>). Its first letter is looked up in <CommandLetters>; C, R, S and N have their
;; names parsed first (<ParseNames>), and the handler is reached through <CommandRoutinesLow> and
;; <CommandRoutinesHigh>. Each handler ends the command itself, usually with <Finish>, which returns to this routine's
;; caller, or with <Fail>, which never returns.
;;
;; DOS 2.0 sets the error channel to OK first, and sends a file name that came with an OPEN here too; DOS 1.2's
;; <Files::AcceptByte> sends one to <Files::Open> itself.
;; In: CommandPointer = the string's length (the low byte of the command buffer's pointer: the buffer starts at 0)
;; Errors: 31, SYNTAX ERROR, when the letter is not a command's, through <Fail>; those of <Prepare> and
;;   <ParseNames>; and each command's own
.proc Execute
    jsr Prepare
    lda a:CommandBuffer,y
    sta Character
    ldx #COUNT - 1

    ;; Looks for the letter in <CommandLetters>, from the last; none matches, and the command is a 31 SYNTAX ERROR.
    Search:
    lda CommandLetters,x
    cmp Character
    beq Found
    dex
    bpl Search
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; Found: <CommandNumber> = the command's index. From <FIRST_PARSED> on (C, R, S, N) the names are parsed first.
    Found:
    stx CommandNumber
    cpx #FIRST_PARSED
    bcc Dispatch
    jsr ParseNames

    ;; Jumps to the handler's address from <CommandRoutinesLow> and <CommandRoutinesHigh>, through <Temporary>.
    Dispatch:
    ldx CommandNumber
    lda CommandRoutinesLow,x
    sta Temporary
    lda CommandRoutinesHigh,x
    sta Temporary + 1
    jmp (Temporary)
.endproc

;; Ends a command successfully: the message 00, OK, with track 0 and sector 0, and the command buffer's count cleared.
;; The error LED goes off, <LastDrive> = <DriveNumber>, so that the next name without a drive goes to this drive, and
;; the internal channel is freed (<Files::FreeInternalChannels>), whose return ends the command: the handlers jump
;; here, so it returns to the command's caller.
;;
;; DOS 2.0 first ends the command with an error that a command left in <PendingError>; DOS 1.2 never reports one.
;; Entry:
;;   Report = ends with message A, <Track> as its first number and Y as its sector (<Scratch> comes here with 1,
;;     `FILES SCRATCHED`, and the count in <Track>); Y also goes into the command buffer's count
.proc Finish
    ldy #0
    tya
    sty Track

    ;; Ends with message A: <Track> and Y as its numbers, and Y the command buffer's count.
    Report:
    sty Sector
    sty CommandPointer
    jsr Errors::SetMessage
    lda DriveNumber
    sta LastDrive
    lda Riot2PortB
    and #255 - LED_ERROR
    sta Riot2PortB
    jmp Files::FreeInternalChannels
.endproc

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling in
;; <Errors::Abort>, which lights the error LED, frees the internal channel and goes back to the idle loop. It never
;; returns.
;; In: A = the error number, in BCD
.proc Fail
    ldy #0
    sty Track
    sty Sector
    ; Does not return: Errors::Abort ends the command.
    jmp Errors::Abort
.endproc

;; Finds the drive of a string that names at most a drive (I, V, and OPEN of "$" read as a file). <FileNameStart> is the
;; place before the ':', where a drive's digit is, or 0 when there is no ':'; then <FindDrive> sets <DriveNumber>.
;; In: Y = 0, as <Prepare> leaves it
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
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
    ToFindDrive:
    jmp FindDrive
.endproc

;; Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in
;; <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. A command's names
;; are two lists ("streams"): those before the '=' and those after it, as in C0:NEW=0:OLD1,0:OLD2.
;;
;; <Structure>'s bit 7 means a pattern ('*' or '?') in the first names, bit 6 more than one first name, bit 5 first
;; names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second names. A bit that the
;; command's byte of <CommandPatterns> forbids is a syntax error.
;;
;; A bug DOS 2.0 put right: the check takes A as <Structure>, which it is only after second names. Without an '=', A
;; is 0 there, and nothing is forbidden: C and R without '=' and N with a pattern get past the parser.
;; Entry:
;;   Equals = with <FileNameStart> set, scans for '=' from Y (<Files::LoadDirectory> comes here)
;; Out: X = the command's number, A = 0
;; Errors:
;;   30 = SYNTAX ERROR, the shape is forbidden for the command; <PendingError> holds the clashing bits, which no
;;     routine reports (B-A uses the byte as a flag of its own)
;;   34 = SYNTAX ERROR, no ':' or a ',' before it
.proc ParseNames
    ldy #0
    ldx #0
    lda #':'
    jsr ScanFor
    bne AfterColon

    ;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
    NoName:
    lda #ERROR_NO_NAME
    jmp Fail

    ;; Y is past the ':' and X its commas: <FileNameStart> = the place before the ':', where the drive is.
    AfterColon:
    dey
    dey
    sty FileNameStart
    txa
    bne NoName

    ;; With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='. Bit 6 if there is more than one
    ;; first name.
    Equals:
    lda #'='
    jsr ScanFor
    txa
    beq FirstNames
    lda #%01000000

    ;; Sets <Structure>'s bit 5 and bit 0, with bit 6. <FirstStreamEnd> and <SecondStreamEnd> are the names' count, so
    ;; no second names yet. Bit 7 is set if any had a pattern, and <PatternFlag> is cleared for the second names.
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

    ;; Y = 0 means no '=', and goes to the check with A = 0. Otherwise the second names' start goes into
    ;; <FileNameStart>, <SecondStreamStart> = <FirstStreamEnd>, and the rest of the string is scanned (for
    ;; <SHIFTED_RETURN>, which is not there); <SecondStreamEnd> = the names in all. Bit 3 if they had a pattern.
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
    CountSecond:
    cpx FirstStreamEnd
    beq SecondGiven
    ora #%0100

    ;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2; A is left as <Structure>.
    SecondGiven:
    ora #%0011
    eor Structure
    sta Structure

    ;; A against the command's byte of <CommandPatterns>: a bit in both is a syntax error. Otherwise returns.
    Check:
    ldx CommandNumber
    and PATTERN_ORIGIN,x
    bne BadSyntax
    rts

    ;; <PendingError> = the clashing bits; 30 SYNTAX ERROR.
    BadSyntax:
    sta PendingError
    lda #ERROR_SYNTAX
    jmp Fail
.endproc

;; Scans <CommandBuffer> from Y to <CommandLength> for the character A. On the way it puts the start of each name after
;; a ',' into <FileNameStart>+1,X, and marks the names with '*' or '?' by setting bit 7 of their <FileNameTrack> entry
;; (<PatternFlag> counts the pattern characters, and becomes $80 once one is marked). Each ',' passed adds 1 to X; when
;; X reaches <FILE_NAME_COUNT>-1 the scan stops as if the character were not there. Then <FileNameStart>+1,X =
;; <CommandLength>, the end of the last name: with X at 4, the fifth name's end goes past the table, into
;; <FileNameEntry>'s first byte.
;; In: A = the character to find, X = the index of the name being scanned, Y = where to start
;; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in + the commas passed;
;;   A = Y
.proc ScanFor
    sta Character

    ;; The next character; the string's end is the not-found case.
    Next:
    cpy CommandLength
    bcs NotFound
    lda a:CommandBuffer,y
    iny
    cmp Character
    beq Found
    cmp #'*'
    beq Pattern
    cmp #'?'
    bne Comma

    ;; '*' or '?': <PatternFlag> counts it.
    Pattern:
    inc PatternFlag

    ;; A ',' ends a name: the next one's start goes into <FileNameStart>+1,X, and the name just ended is marked if it
    ;; had a pattern.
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
    NextName:
    inx
    cpx #FILE_NAME_COUNT - 1
    bcc Next

    ;; Not found: Y = 0.
    NotFound:
    ldy #0

    ;; The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark.
    Found:
    lda CommandLength
    sta FileNameStart + 1,x
    lda PatternFlag
    and #$7F
    beq Return
    lda #$80
    sta FileNameTrack,x

    ;; A = Y, with zero set if it is 0.
    Return:
    tya
    rts
.endproc

;; Sets <CommandLength> from the command buffer's count (<CommandPointer>, the low byte of its pointer), without a
;; RETURN at the end (or one before the last character). More than <COMMAND_LENGTH_MAX> characters is a 32 SYNTAX
;; ERROR, line too long, with <CommandNumber> = $FF: <Files::AcceptByte> stores up to 41. Then clears the parser's
;; tables.
;;
;; DOS 2.0 also clears <FileType> here.
;; Entry:
;;   ClearTables = with Y = 0, clears the buffer's count, <MatchType>, the name counters, <PatternFlag> and
;;     <PendingError>, and the file name tables (<Files::LoadDirectory> enters here to search by name alone)
;; Out: A = 0, X = 0, Y = 0, CommandPointer = 0
;; Errors: 32 = SYNTAX ERROR, the command is too long, through <Fail>
.proc Prepare
    ldy CommandPointer
    beq SetSize
    dey
    beq Whole
    lda a:CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    dey
    lda a:CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    iny

    ;; No RETURN: the whole count.
    Whole:
    iny

    ;; <CommandLength> = Y, and the length is checked.
    SetSize:
    sty CommandLength
    cpy #COMMAND_LENGTH_MAX + 1
    ldy #$FF
    bcc Fits
    sty CommandNumber
    lda #ERROR_LINE_TOO_LONG
    jmp Fail

    ;; The length fits: Y = 0.
    Fits:
    iny

    ;; Clears the buffer's count, <MatchType>, <NameIndex>, <SecondStreamStart>, <FirstStreamEnd>, <SecondStreamEnd>,
    ;; <PatternFlag> and <PendingError> to Y, 0, and the <FILE_NAME_COUNT> entries of each file name table
    ;; (<FileNameStart>, <FileNameEntry>, <FileNameDrive>, <FileNameTrack> and <FileNameSector>). <Files::LoadDirectory>
    ;; enters here to search by name alone.
    ClearTables:
    sty CommandPointer
    tya
    sta MatchType
    sta NameIndex
    sta SecondStreamStart
    sta FirstStreamEnd
    sta SecondStreamEnd
    sta PatternFlag
    sta PendingError
    ldx #FILE_NAME_COUNT

    ;; Each table's entry X-1, from the last.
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
.proc SetDrives
    ldy LastDrive
    ldx #0

    ;; Each name, <NameIndex> keeping the index, and Y the drive it defaults to.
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
.proc DriveOfName
    tax
    lda #':'
    cmp CommandBuffer + 1,x
    beq Colon
    cmp CommandBuffer,x
    bne NoColon
    inx

    ;; The default drive, not marked as defaulted.
    Default:
    tya

    ;; Bit 0 is the drive ('0' or '1', or the default).
    Number:
    and #1

    ;; Y = the drive, A = the place.
    Return:
    tay
    txa
    rts

    ;; A ':' after the first character: the character before it, '0' or '1', is the drive.
    Colon:
    lda CommandBuffer,x
    inx
    inx
    cmp #'0'
    beq Number
    cmp #'1'
    beq Number
    bne Default

    ;; No ':' at the name's start: the default drive with bit 7 set, defaulted.
    NoColon:
    tya
    ora #$80
    and #$81
    bne Return
.endproc

;; Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's
;; last character, '0' or '1'. With neither, the drive is <LastDrive>, the last command's, and <Structure> = $FF. Then
;; lights the drive's LED (<Bam::TurnOnActivityLed>), which returns to the caller.
;;
;; DOS 2.0 tests each character with <DriveDigit>; DOS 1.2 compares it here.
;; In: FileNameStart = where the drive's digit may be
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
.proc FindDrive
    lda #0
    sta Structure
    ldy FileNameStart

    ;; Tests the character at Y; the next try is the last character.
    Try:
    lda a:CommandBuffer,y
    cmp #'0'
    beq Found
    cmp #'1'
    beq Found
    iny
    cpy CommandLength
    bcs Default
    ldy CommandLength
    dey
    bne Try

    ;; No drive given: <Structure> = $FF, and the last command's drive.
    Default:
    dec Structure
    lda LastDrive

    ;; <DriveNumber> = bit 0, and the LED.
    Found:
    and #1
    sta DriveNumber
    jmp Bam::TurnOnActivityLed
.endproc

.endscope

.scope Directory continued

;; Changes <DriveNumber> to the other drive, 0 or 1: a search of both drives goes on to the other one.
;; In: DriveNumber = the drive
;; Out: DriveNumber = the other drive, A = it, with zero set for drive 0
;; Keeps: X, Y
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
.proc TakeType
    ldy #0
    lda FirstStreamEnd
    cmp SecondStreamEnd
    beq Store
    dec SecondStreamEnd
    ldy SecondStreamEnd
    lda a:FileNameStart,y
    tay
    lda a:CommandBuffer,y
    ldy #TYPE_COUNT - 1

    ;; Each type letter but the first (D), from the last.
    Search:
    cmp TypeFirstLetters,y
    beq Store
    dey
    bne Search

    ;; <MatchType> = Y times 2.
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
.proc DriveDigit
    cmp #'0'
    beq Mask
    cmp #'1'
    beq Mask
    ora #$80

    ;; Keeps bits 7 and 0.
    Mask:
    and #$81
    rts
.endproc

.endscope

.scope Directory continued

;; Chooses the drives to search for the stream's names: <DriveNumber>, the drive to search first, and <DriveSearches>,
;; how many more passes the search makes, each on the other drive. Each name adds a bit to a mask, which picks an entry
;; of <SearchOrder>: bit 0 for a name on drive 0 and bit 1 on drive 1, or bits 2 and 3 for a drive only defaulted.
;; Names that give their drives search only those (both, for names on both); a defaulted drive searches it first and
;; then the other. Ends by lighting the drive's LED.
;;
;; DOS 2.0 also checks each drive to search for a changed disk and reads its BAM again; DOS 1.2 leaves that to the I
;; command.
;; Out: DriveNumber = the drive to search first, DriveSearches = 0, 1 or 2, DriveSearchFlag = 0
;; Keeps: Y
.proc ChooseDrives
    lda #0
    sta Temporary
    sta DriveSearchFlag
    ; Stored twice: the second store does nothing more.
    sta DriveSearchFlag
    pha
    ldx SecondStreamEnd

    ;; Each name, from the last: adds the last name's drive bit to the mask on the stack, then works out this name's in
    ;; <Temporary>: 1, shifted twice for a defaulted drive.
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
    DriveBit:
    lsr a
    bcc NextName
    asl Temporary
    bne NextName

    ;; The mask picks <SearchOrder>'s entry; <DriveSearches> is its bits 0 and 1, and its bit 6 or 7 the drive.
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

    ;; <DriveNumber> = bit 0 of A, and its LED, which returns to the caller.
    SetDrive:
    and #1
    sta DriveNumber
    jmp Bam::TurnOnActivityLed

    ;; Bit 6 clear: the entry's bit 7, now in carry, is the drive to start on.
    FixedDrive:
    rol a
    jmp SetDrive
.endproc

;; For each mask of drives the names ask for, 1 to 15 (bits 0 and 1 name drives 0 and 1, bits 2 and 3 the same drives
;; by default): bits 0 and 1 are the passes after the first, each on the other drive; bit 6 set means start on the first
;; name's drive, else bit 7 is the drive. Two passes after the first, for defaulted names on both drives, make a first
;; pass that matches each name only on its own drive (<MatchEntry>).
SearchOrder:
    .byte 0, $80, $41
    .byte 1, 1, 1, 1
    .byte $81, $81, $81, $81
    .byte $42, $42, $42, $42

;; Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>,
;; <FileNameSector>, <FileNameDrive>, <FileNameEntry>) for each found, until all are or the passes end. C and R use it.
;;
;; A name with a pattern is never found (<NextUnfound>), so it would match the same entry again and again. The parser
;; checks patterns only in a command with "=" (<Commands::ParseNames>), so C0:X* or R0:X* reaches here with one, and
;; with a file that matches it the drive hangs (seen in the emulator).
;; Out: Found = nonzero when every name was found
;; Errors: those of reading the directory
.proc FindAll
    jsr ChooseDrives

    ;; A search from the drive's first directory block (<FreeEntryIndex> = 0: entries in use only).
    SearchDrive:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare

    ;; The directory is used up: on to the other drive, if <DriveSearches> says so.
    NextDrive:
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; <DriveSearchFlag> set, the drive toggled and its LED on, then its search.
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr Bam::TurnOnActivityLed
    ; The two branches make one that is always taken.
    beq SearchDrive
    bne SearchDrive

    ;; The next entry in use; zero set at the directory's end.
    NextEntry:
    jsr Search::Next
    beq EndOfDirectory

    ;; The entry against the names not yet found.
    Compare:
    jsr MatchEntry
    lda Found
    beq NotAllFound
    rts

    ;; When no name matched (<EntryFound> negative) the next entry follows; otherwise the same entry again, for the
    ;; other names.
    NotAllFound:
    lda EntryFound
    bmi NextEntry
    bpl Compare

    ;; The end of the directory: if not all are found, the other drive.
    EndOfDirectory:
    lda Found
    beq NextDrive
    rts
.endproc

;; Finds the next entry that matches any name of the stream, after the one last found, whose block (<SearchSector>) is
;; read again; its details go into the name's tables. With <MatchType> set, only a file of that type matches. A search
;; that ends on one drive goes on to the other while <DriveSearches> allows, and leaves <DriveNumber> there.
;; Entry:
;;   First = finds the first matching entry, from the start of the directory (OPEN, LOAD "$" and S enter here)
;;   Next = goes on with the search without reading the block again (the directory listing enters here)
;; Out: negative = clear when an entry matched, set when no entry is left to match; X = the matching name's index, as
;;   in <EntryFound>
;; Errors: those of reading the directory
.proc FindFile
    jsr Search::Again
    beq EndOfDirectory
    bne Compare

    ;; <DriveSearchFlag> set, the drive toggled and its LED on, then a search from its start.
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr Bam::TurnOnActivityLed

    ;; Finds the first matching entry, from the start of the directory (OPEN, LOAD "$" and S enter here).
    First:
    lda #0
    sta FreeEntryIndex
    jsr Search
    bne Compare
    sta Found

    ;; Done if <Found> says so, else the other drive, if <DriveSearches> has one left.
    EndOfDirectory:
    lda Found
    bne Done
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; Finds the next matching entry, going on with the search without reading the block again (the directory listing
    ;; enters here).
    Next:
    jsr Search::Next
    beq EndOfDirectory

    ;; The entry against the names; no match, and not all found: the next entry.
    Compare:
    jsr MatchEntry
    ldx EntryFound
    bpl CheckType
    lda Found
    beq Next
    bne Done

    ;; A match: with <MatchType> set, its type must be that one, or the search goes on.
    CheckType:
    lda MatchType
    beq Done
    lda FileNameDrive,x
    and #NAME_TYPE_BITS
    cmp MatchType
    bne Next

    ;; Returns.
    Done:
    rts
.endproc

;; Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' (any
;; character) and '*' (any rest) as patterns. On a match <EntryFound> = the name's index, and the name's tables get the
;; entry's place (<FileNameEntry>: its offset's top three bits and its block's sector), its file's type and state
;; (<FileNameDrive>), and its first block (<FileNameTrack>, keeping the pattern bit, and <FileNameSector>); then
;; <NextUnfound> runs again. <PatternFlag> is cleared, then set to the matched name's pattern bit.
;;
;; A name's drive must be this drive; a defaulted name matches on the other drive too, except on the first pass of a
;; search of both drives for defaulted names (<DriveSearches> = 2), which keeps to each name's own drive.
;;
;; DOS 1.2 walks the entry's name and DOS 2.0 the name given, with the same result but for a '*' that meets a '*' in
;; the entry's name: here it is an equal character, not the rest.
;; Out: EntryFound = the matching name's index, or $FF for none; Found = as <NextUnfound> leaves it
.proc MatchEntry
    ldx #$FF
    stx EntryFound
    inx
    stx PatternFlag
    jsr NextUnfound
    beq CheckDrive

    ;; Every name found: returns.
    Done:
    rts

    ;; The next name not yet found.
    NextName:
    jsr NextUnfound::Continue
    bne Done

    ;; The name's drive must be this one, or a default drive (bit 7, shifted to bit 6), unless this is the first of two
    ;; more passes.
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
    CompareName:
    lda FileNameStart,x
    tax
    jsr Commands::FindNameEnd
    ldy #ENTRY_NAME
    lda (BufferPointer),y

    ;; A character of the entry's: the name given must not have ended, and must have the same character or a '?';
    ;; another character goes to <NotEqual>.
    CompareCharacter:
    cpx StringEnd
    bcs NextName
    cmp CommandBuffer,x
    beq NextCharacter
    lda #'?'
    cmp CommandBuffer,x
    bne NotEqual

    ;; Both on, until the entry's name ends, at its padding or its 16th character.
    NextCharacter:
    iny
    inx
    lda (BufferPointer),y
    cmp #NAME_PADDING
    beq EntryEnded
    cpy #ENTRY_NAME_END
    bcc CompareCharacter

    ;; The entry's name has ended: a match if the name given has too, or goes on with a '*'.
    EntryEnded:
    lda #'*'
    cmp CommandBuffer,x
    beq Matched
    cpx StringEnd
    bcc NextName

    ;; A match: <EntryFound> = the name's index, and its tables. <FileNameTrack> keeps only its pattern bit, also in
    ;; <PatternFlag>, for the track to go in; <FileNameEntry> = the entry's place and the block's sector.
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

    ; The entry's type byte: bit 6 as it is; bit 7, closed, into carry; the type times 2.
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

    ;; <FileNameDrive> = the name's defaulted bit, this drive, and the type and state; then the file's first block; then
    ;; the names still to find.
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
    jmp NextUnfound

    ;; Characters that differ: a match only if the name given has a '*' there, which matches the rest.
    NotEqual:
    lda #'*'
    cmp CommandBuffer,x
    beq Matched
    jmp NextName
.endproc

;; Finds a name of the stream still to be found, from the last down: one whose <FileNameTrack> is 0 (not found yet) or
;; has bit 7 set (a pattern, which may match more entries, so is never done). <Found> = 0 when there is one, and $FF
;; when every name is found; through `Continue`, <Found> is left as it was when none is left.
;; Entry:
;;   Continue = goes on below the name at <SecondStreamStart>, leaving <Found> as it is
;; Out: zero = set when a name is left, clear when none is; SecondStreamStart = the name's index ($FF for none), and X
;;   the same when a name is left
.proc NextUnfound
    lda #$FF
    sta Found
    lda SecondStreamEnd
    sta SecondStreamStart

    ;; The name below; none left returns, with zero clear.
    Continue:
    dec SecondStreamStart
    bpl Check
    rts

    ;; A found name (track set, no pattern) is skipped.
    Check:
    ldx SecondStreamStart
    lda FileNameTrack,x
    bmi NotFound
    bne Continue

    ;; This one: <Found> = 0, and zero set.
    NotFound:
    lda #0
    sta Found
    rts
.endproc

;; Searches <DriveNumber>'s directory, track 18 from sector 1, through the internal channel, for an entry in use or,
;; with <FreeEntryIndex> 1, a free one. Each block holds eight entries of 32 bytes, and links to the next; a link to
;; track 0 ends the directory. A search notes the first free entry it passes, in <FreeEntrySector> and
;; <FreeEntryIndex>, for a new file to take; a search for a free entry returns there.
;; Entry:
;;   Again = reads the block of the entry last found (<SearchSector>) again, and goes on after it
;;   Next = goes on with the entry after the last one found, in the block in the channel
;; In: DriveNumber = the drive, FreeEntryIndex = 0 to find entries in use, 1 to find a free one
;; Out: zero = clear when an entry was found, set at the directory's end; BufferPointer = the entry found; for an entry
;;   in use, EntryOffset = its offset in its block and SearchSector = its block's sector; for a free one,
;;   FreeEntrySector = its block's sector and A = FreeEntryIndex = its offset; EntryFound = $FF
;; Errors: those of reading the directory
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
    NextBlock:
    lda LastBlock
    bne ReadBlock
    rts

    ;; A block: eight entries, and its link's track, 0 for the last block, in <LastBlock>.
    ReadBlock:
    lda #ENTRIES_AFTER_FIRST
    sta EntriesLeft
    lda #0
    jsr Files::PeekByte
    sta LastBlock

    ;; The entry at the channel's pointer: a type of 0 is a free entry. The first free one is noted, its block's sector
    ;; and its offset; a search for a free entry returns there, with A its offset.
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
    InUse:
    ldx #1
    cpx FreeEntryIndex
    bne Found
    beq Next

    ;; Reads the block of the entry last found again (track 18, sector <SearchSector>), with the pointer at the entry.
    ;; Falls into <Next>.
    Again:
    lda #DIRECTORY_TRACK
    sta Track
    lda SearchSector
    sta Sector
    jsr Files::OpenInternalRead
    lda EntryOffset
    jsr Files::SetPointer

    ;; The entry after the one at the pointer: 32 bytes on, or the next block after the eighth.
    Next:
    lda #$FF
    sta EntryFound
    lda EntriesLeft
    bmi EndOfBlock
    lda #ENTRY_SIZE
    jsr Files::AdvancePointer
    ; The two branches make one that is always taken.
    bne NextEntry
    beq NextEntry

    ;; The block's eighth entry is past: reads the block it links to, if any.
    EndOfBlock:
    jsr Files::FollowLink
    ; The two branches make one that is always taken.
    bne NextBlock
    beq NextBlock

    ;; Found: <EntryOffset> and <SearchSector> keep its place; A = the sector, never 0, so zero is clear.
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
;; A bytes: a directory entry's 16-character name (<Directory::AddEntry>, R), or the 27 bytes of a disk's label (N). A
;; name is at most 16 characters (<FindNameEnd>); one longer than the field is copied whole, without padding.
;; In: A = the field's length, X = the name's place in <CommandBuffer>, Y = the buffer's number
;; Out: BufferPointer = the buffer's pointer, the field's start; Y = the bytes written
.proc CopyName
    pha
    jsr FindNameEnd
    jsr CopyToBuffer
    pla
    sec
    sbc NameLength
    tax
    beq Return
    bcc Return
    lda #Directory::NAME_PADDING

    ;; Pads the rest of the field.
    Pad:
    sta (BufferPointer),y
    iny
    dex
    bne Pad

    ;; Returns.
    Return:
    rts
.endproc

;; Copies the bytes of <CommandBuffer> from X up to <StringEnd> (at least one) into buffer Y, from its pointer
;; (<BufferPositions>) on, stopping after 256 bytes (the buffer's end only from a pointer of 0).
;; In: X = the place of the first byte, Y = the buffer's number, StringEnd = the place after the last
;; Out: BufferPointer = the buffer's pointer, Y = the bytes copied, X = StringEnd (unless the 256 bytes ran out)
.proc CopyToBuffer
    tya
    asl a
    tay
    lda a:BufferPositions,y
    sta BufferPointer
    lda a:BufferPositions + 1,y
    sta BufferPointer + 1
    ldy #0

    ;; Each byte.
    Loop:
    lda CommandBuffer,x
    sta (BufferPointer),y
    iny
    beq Return
    inx
    cpx StringEnd
    bcc Loop

    ;; Returns.
    Return:
    rts
.endproc

.endscope

; A new directory entry.
.scope Directory continued

;; Writes the directory entry of the file being opened for writing, in the first free slot or, when there is none, in a
;; new block: its type, first track and sector and name. The file name tables then hold the entry's place.
;;
;; The OPEN's search of the directory, through the internal channel, noted the first free slot it passed
;; (<FreeEntrySector>, <FreeEntryIndex>). When that search was on the name's drive, the slot is used, or the search goes
;; on for one; on the other drive, the name's drive is searched from its start. The entry's type lacks its closed bit
;; until the file is closed (<CloseEntry>). Of the bytes after the name, those of the replacement block and the block
;; count are cleared; the seven between (three of them DOS 2.0's relative file's) are left as the slot had them.
;; In: Track = the file's first track, Sector = its first sector, FileType = its type, Commands::NameIndex = the name's
;;   index in the file name tables, with its drive in bit 0 of <FileNameDrive> and its place in <FileNameStart>,
;;   Channel = its channel, SecondaryAddress = its secondary address
;; Out: FileNameTrack, FileNameSector = the file's first block, FileNameEntry = the entry's place (its offset's top
;;   three bits and its block's sector), FileNameDrive = the type times 2 and the drive, X = the name's index
;; Errors: 72, DISK FULL, from <NewBlock>; and the errors of reading and writing the directory
;; Keeps: Channel, SecondaryAddress
.proc AddEntry
    lda SecondaryAddress
    pha
    lda Channel
    pha
    lda Sector
    pha
    lda Track
    pha

    ; The directory's channel, and the block it holds; was it on the name's drive?
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jsr Files::GetChannelBlock
    ldx JobNumber
    lda LastJobs,x
    ldx Commands::NameIndex
    eor FileNameDrive,x
    lsr a
    bcc SameDrive

    ; The search was on the other drive: the name's drive's directory searched for a free slot.
    lda FileNameDrive,x
    and #1
    sta DriveNumber
    ldx #1
    stx FreeEntryIndex
    dex
    stx FreeEntrySector
    jsr Search
    beq AddBlock
    bne WriteEntry

    ;; The search was on this drive: its first free slot, its block read in if need be.
    SameDrive:
    lda FreeEntrySector
    beq SearchOn
    cmp Sector
    beq WriteEntry
    sta Sector
    jsr Jobs::ReadTrackSector
    jmp WriteEntry

    ;; No free slot noted: the search goes on for one (<FreeEntryIndex> 1 asks for a free slot).
    SearchOn:
    lda #1
    sta FreeEntryIndex
    jsr Search::Next
    bne WriteEntry

    ;; None: a new block, its first slot.
    AddBlock:
    jsr NewBlock
    lda Sector
    sta FreeEntrySector
    lda #2
    sta FreeEntryIndex

    ;; The entry at <FreeEntryIndex>: its type, the first block, and the name, padded to 16 characters
    ;; (<Commands::CopyName>, which leaves <BufferPointer> at the name).
    WriteEntry:
    lda FreeEntryIndex
    jsr Files::SetPointer
    lda FileType
    jsr Files::PutByte
    pla
    ldx Commands::NameIndex
    sta FileNameTrack,x
    jsr Files::PutByte
    pla
    ldx Commands::NameIndex
    sta FileNameSector,x
    jsr Files::PutByte
    jsr Files::GetActiveBuffer
    tay
    ldx Commands::NameIndex
    lda FileNameStart,x
    tax
    lda #NAME_LENGTH
    jsr Commands::CopyName
    ldy #ENTRY_REPLACEMENT - ENTRY_NAME
    lda #0

    ;; The replacement block and the block count cleared, four bytes.
    ClearRest:
    sta (BufferPointer),y
    iny
    cpy #ENTRY_BLOCKS + 2 - ENTRY_NAME
    bcc ClearRest

    ; The block written; the secondary address and channel back; the entry's place and the file's type and drive.
    jsr Jobs::WriteTrackSector
    pla
    sta Channel
    pla
    sta SecondaryAddress
    ldx Commands::NameIndex
    lda FreeEntrySector
    and #ENTRY_SECTOR_BITS
    sta FileNameEntry,x
    lda FreeEntryIndex
    and #$FF - ENTRY_SECTOR_BITS
    ora FileNameEntry,x
    sta FileNameEntry,x
    lda FileType
    asl a
    and #NAME_TYPE_BITS
    ora DriveNumber
    sta FileNameDrive,x
    rts
.endproc

.endscope

.scope Commands continued

;; Finds where the name at X in <CommandBuffer> ends: at a ',' or '=', the command's end, or after 16 characters, the
;; most a file's name has (<Directory::NAME_LENGTH>).
;; In: X = the name's place
;; Out: StringEnd = the place after the name, NameLength = its length, A = X
;; Keeps: X, Y
.proc FindNameEnd
    lda #0
    sta NameLength
    txa
    pha

    ;; Each character, until a ',' or '='; the 16th or the command's last ends the name too.
    Next:
    lda CommandBuffer,x
    cmp #','
    beq Done
    cmp #'='
    beq Done
    inc NameLength
    inx
    lda #Directory::NAME_LENGTH - 1
    cmp NameLength
    bcc Done
    cpx CommandLength
    bcc Next

    ;; <StringEnd> = X, and X back.
    Done:
    stx StringEnd
    pla
    tax
    rts
.endproc

.endscope

.scope Directory continued

;; Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel>
;; across it: the listing's own channel is the one being read.
;; Out: carry = clear after the last line, BlockTotal = the line's number
;; Errors: those of reading the directory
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

;; Builds the next line on the internal channel: the next entry's line or, after the last, the blocks-free line (carry
;; clear). The line's number goes in <BlockTotal>: a file's blocks, or the drive for a header.
;;
;; A listing of both drives steps through <DriveSearchFlag>: <FindFile> sets it to 1 when the search moves to the other
;; drive with a match there, and then the first drive's blocks-free line comes next ($FF after it), then the other
;; drive's header (0 after it), then its entries.
;;
;; A bug DOS 2.0 put right: after the last entry the blocks-free line comes at once, without that check. When the second
;; drive has no match, the listing ends with its blocks free alone: the first drive's blocks-free line, and the second
;; drive's header, are left out.
;; Out: carry = clear after the last line
;; Errors: those of reading the directory
.proc BuildLine
    ;; The place where the search for the name's end and the unshifting stop: 32, five past the line's 27 bytes.
    SCAN_END = 32

    ;; Where a line's file type ends, for a block count below 10: one place less for 10 to 99, two for 100 or more, so
    ;; the names line up after the number BASIC lists.
    TYPE_END = 24

    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jsr Files::FindReadChannel
    jsr Files::GetPointer
    lda EntryFound
    bpl More
    jsr FreeLine
    clc
    jmp Return

    ;; An entry: <DriveSearchFlag> 0 means its line.
    More:
    lda DriveSearchFlag
    beq Entry

    ; DriveSearchFlag counts down: from 1, the first drive's blocks-free line (DriveNumber toggled back for the count)
    ; and carry set; otherwise the next drive's header.
    dec DriveSearchFlag
    bne Header
    dec DriveSearchFlag
    jsr ToggleDrive
    jsr FreeLine
    sec
    jmp ToggleDrive

    ;; A drive's header line (<HeaderLine>), with <DriveSearchFlag> and the line number's high byte cleared, and the
    ;; drive as its number; carry set.
    Header:
    lda #0
    sta BlockTotal + 1
    sta DriveSearchFlag
    jsr HeaderLine
    stx BlockTotal
    sec
    rts

    ;; A file's line: the blocks (the entry's <ENTRY_BLOCKS>) as its line number in <BlockTotal>, and X where the type
    ;; ends, one place less for 10 or more blocks and another for 100 or more (two for 256 or more).
    Entry:
    ldx #TYPE_END
    ldy #ENTRY_BLOCKS + 1
    lda (BufferPointer),y
    sta BlockTotal + 1
    beq Low
    ldx #TYPE_END - 2

    ;; The low byte of the block count.
    Low:
    dey
    lda (BufferPointer),y
    sta BlockTotal
    cpx #TYPE_END - 2
    beq Type
    cmp #10
    bcc Type
    dex
    cmp #100
    bcc Type
    dex

    ;; <ListingLine> blanked (Y = 0); the entry's type byte, its bit 7, closed, into carry. The type's three letters go
    ;; in backwards, from <TypeThirdLetters>, <TypeSecondLetters> and <TypeFirstLetters> (DEL, SEQ, PRG, USR; a type
    ;; above 3 reads past the tables), with a '*' before them for a file never closed. DOS 2.0 adds a '<' for a locked
    ;; file.
    Type:
    jsr BlankLine
    lda (BufferPointer),y
    pha
    asl a
    pla
    and #$0F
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
    Name:
    lda #NAME_PADDING
    sta ListingLine,x
    dex
    ldy #ENTRY_NAME_END - 1

    ;; Each character, from the 16th; then the '"' before the name.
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
    CloseQuote:
    lda #'"'
    sta ListingLine,x

    ;; Bit 7 off for the rest, so the shifted spaces print as spaces. The loop goes on to place 31, past the line's 27
    ;; bytes, into bytes of drive 0's BAM page that the BAM does not use.
    Unshift:
    inx
    cpx #SCAN_END
    bcs NextEntry
    lda #$7F
    and ListingLine,x
    sta ListingLine,x
    bpl Unshift

    ;; The next matching entry (<FindFile::Next>), found now for the next line; carry set.
    NextEntry:
    jsr FindFile::Next
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Fills <ListingLine>'s <LISTING_TEXT_LENGTH> bytes with spaces. The line is kept in the end of drive 0's BAM page
;; (<BamPages>), past the bytes the BAM sector uses.
;; Out: A = a space, Y = 0
;; Keeps: X
.proc BlankLine
    ldy #LISTING_TEXT_LENGTH
    lda #' '

    ;; Each byte, from the last.
    Loop:
    sta ListingLine - 1,y
    dey
    bne Loop
    rts
.endproc

;; Builds the listing's header line from the drive's BAM in RAM: reverse on, then the disk's name in quotes, a space,
;; and the label's next four bytes, its ID and the two after it. The bytes are copied as they are: the name's padding
;; stays shifted spaces (DOS 2.0 turns them into spaces, and shows the format's letter too). The caller sets the line's
;; number.
;; In: DriveNumber = the drive
;; Out: BufferPointer = the drive's label, X = the drive, Y = $FF, Temporary = $FF
.proc HeaderLine
    ;; The bytes of the label the header line shows: its name, two shifted spaces, its ID and the two bytes after it.
    LABEL_SHOWN = 22

    ;; The PET's reverse-video character, which starts the header line so that BASIC lists it in reverse.
    REVERSE_ON = $12

    jsr BlankLine
    lda #$FF
    sta Temporary
    ldx DriveNumber
    lda BamPages,x
    sta BufferPointer + 1
    lda #DISK_LABEL_OFFSET
    sta BufferPointer
    ldy #LABEL_SHOWN - 1

    ;; Each byte, from the last, into <ListingLine>+2 on.
    Loop:
    lda (BufferPointer),y
    sta ListingLine + 2,y
    dey
    bpl Loop

    ; Reverse on, and the quotes around the name, over the first shifted space; a space over the second.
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
.proc FreeLine
    jsr BlankLine
    ldy #BLOCKS_FREE_LENGTH - 1

    ;; Each character, from the last.
    Loop:
    lda FreeText,y
    sta ListingLine,y
    dey
    bpl Loop
    jmp Bam::CopyFreeBlocks
.endproc

;; The text `BLOCKS FREE.`, <BLOCKS_FREE_LENGTH> characters.
FreeText:
    .byte "BLOCKS FREE."
    .assert * = FreeText + BLOCKS_FREE_LENGTH, "BLOCKS_FREE_LENGTH is the text's length."

.endscope

; OPEN.
.scope Files continued

;; OPEN: takes the name sent and opens a channel for it, by the mode and type the name gives, then ends the command
;; (<Commands::Finish>). For secondary address 15 the name is a command: every channel of secondary addresses 1 to 14
;; is freed (<FreeAllChannels>), and the command runs (<Commands::Execute>).
;;
;; The name is in the command buffer, as <AcceptByte> took it: "[@][drive:]name[,type[,mode]]". The replace takes the
;; buffer's first byte as its "@", and without a ':' that stays part of the name. "*" with secondary address 0 loads the
;; last program loaded or saved (not one saved with "@"), or with none yet the first program found; "$" lists the
;; directory (secondary address 0) or reads it as a sequential file (others); "#" opens a direct channel (<OpenDirect>).
;; Secondary addresses 0 and 1, LOAD and SAVE, read and write a program file; the others read a sequential file unless
;; the name's second part gives a type (its first letter: S, P or U; another is S) and its third a mode (R, W or M;
;; another is R). Without a ':' the parts are counted twice, so a two-part name's second part is both its type and its
;; mode: FOO,W is a sequential file opened to write, where 0:FOO,W opens one to read (seen in the emulator). A file to
;; write must not exist, unless the command starts with "@", which replaces it; one never closed is deleted first,
;; though the blocks it holds are not given back.
;;
;; How DOS 1.2 differs from DOS 2.0, apart from relative files and append:
;; - Without a type, a secondary address from 2 on reads only a sequential file: a program needs ",P".
;; - M (modify) takes the way of a write: a file never closed is opened to read, but a closed one is 63, FILE EXISTS
;;   (or replaced, with "@"), and a missing one is created and written.
;; - The pattern a name to write must not have is checked in <PatternFlag>, which the search has reset
;;   (<Directory::MatchEntry>): a name with '*' or '?' is refused only when it matched a file, or when the search
;;   compared no entry; one that matches nothing is created, under its pattern.
;; - The new file's write channel is opened on <DriveNumber>, the drive the search ended on, not set from the name: a
;;   name with a defaulted drive that neither drive has ends the search on the second drive, so the file's blocks are
;;   taken there, while <Directory::AddEntry> writes its entry on the name's own drive.
;; In: SecondaryAddress = the secondary address, CommandBuffer = the name, as sent, CommandPointer = its length
;; Errors: 30, SYNTAX ERROR, for a ',' before the ':'; 33, SYNTAX ERROR, for a pattern to write; 60, WRITE FILE
;;   OPEN, for a file never closed, to read; 62, FILE NOT FOUND, for a file to read that is not there; 63, FILE
;;   EXISTS; 64, FILE TYPE MISMATCH; and any the directory search, the initialization, the channel's opening and the
;;   allocation of its first block give (70, NO CHANNEL, and 72, DISK FULL, among them)
.proc Open
    lda SecondaryAddress
    cmp #COMMAND_SECONDARY
    bne NotCommand
    jsr FreeAllChannels
    jmp Commands::Execute

    ;; A file: the command buffer's length and the parser's tables (<Commands::Prepare>, which leaves Y = 0).
    NotCommand:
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

    ; "*" loads the last program: LastProgramTrack holds its track times 2 and its drive.
    lsr a
    sta Track
    lda #0
    rol a
    sta DriveNumber
    ora #TYPE_PROGRAM + TYPE_PROGRAM
    sta FileNameDrive
    lda LastProgramSector
    sta Sector
    jsr OpenReadChannel
    lda FileNameDrive

    ;; The channel's type and drive, A; Y is the channel, as <OpenReadChannel> leaves it (the X loaded here goes
    ;; unused). The command ends.
    SetType:
    ldx Channel
    sta a:ChannelFileType,y
    jmp Commands::Finish

    ;; "$": a load lists the directory, another secondary address reads it as a sequential file.
    NotLastProgram:
    cpx #'$'
    bne NotDirectory
    lda SavedSecondary
    bne DirectoryAsFile
    jmp LoadDirectory

    ;; The directory track's blocks, from the BAM's, as a sequential file.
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
    NotDirectory:
    cpx #'#'
    bne ParseName
    jmp OpenDirect

    ;; "*" with no last program: the first program on the drives the name "*" chooses, after the drive in
    ;; <DriveNumber> is initialized. Y is then not 0, so the scan for ':' below finds none.
    NoLastProgram:
    lda #TYPE_PROGRAM + TYPE_PROGRAM
    sta MatchType
    jsr Bam::InitializeDrive

    ;; The name: from the drive's digit before a ':', or from the start without one; no ',' may come before the ':'.
    ParseName:
    ldx #0
    lda #':'
    jsr Commands::ScanFor
    beq SetName
    txa
    beq BeforeColon
    lda #ERROR_SYNTAX
    jmp Commands::Fail

    ;; The name starts at the place before the ':', its drive's digit, or at the ':' itself, the first character.
    BeforeColon:
    dey
    beq SetName
    dey

    ;; Counts the parts the commas divide (name, type, mode), takes the name's drive, and looks it up. Without a ':' the
    ;; first scan's commas are counted again here (X kept from it), so a two-part name counts as three.
    SetName:
    sty FileNameStart
    lda #Commands::SHIFTED_RETURN
    jsr Commands::ScanFor
    inx
    stx SecondStreamEnd
    jsr Commands::SetFirstDrive
    jsr Directory::ChooseDrives
    jsr Directory::FindFile::First

    ; Secondary addresses 0 and 1, LOAD and SAVE: a program file, read or written.
    ldx SavedSecondary
    stx SecondaryAddress
    cpx #2
    bcs TypeAndMode
    lda #TYPE_PROGRAM
    sta FileType
    stx Mode
    txa
    bne ForWrite
    jmp ForRead

    ;; Another: to read a sequential file, unless the second part's first letter is a type's (from <TypeFirstLetters>,
    ;; D not looked for).
    TypeAndMode:
    ldx #0
    stx Mode
    inx
    stx FileType
    cpx FirstStreamEnd
    bcs ByMode
    lda FileNameStart,x
    tay
    lda a:CommandBuffer,y
    ldy #TYPE_COUNT - 1

    ;; Each type letter, from the last; none is sequential.
    TypeLetter:
    cmp TypeFirstLetters,y
    beq SetFileType
    dey
    bne TypeLetter
    iny

    ;; <FileType> = Y; then the third part's first letter, as a mode from <FileModes>.
    SetFileType:
    sty FileType
    inx
    cpx FirstStreamEnd
    bcs ByMode
    lda FileNameStart,x
    tay
    lda a:CommandBuffer,y
    ldy #MODE_COUNT - 1

    ;; Each mode letter, from the last; none is R.
    ModeLetter:
    cmp FileModes,y
    beq SetMode
    dey
    bpl ModeLetter
    iny

    ;; <Mode> = Y.
    SetMode:
    sty Mode

    ;; R reads; W and M take the way of a write.
    ByMode:
    ldx Mode
    beq ForRead

    ;; A write: a pattern, as <PatternFlag> says after the search, is 33, SYNTAX ERROR.
    ForWrite:
    lda PatternFlag
    beq NotPattern
    lda #ERROR_INVALID_NAME
    jmp Commands::Fail

    ;; A file of the name never closed: M opens it to read; W deletes its entry and writes the file anew.
    NotPattern:
    lda #Directory::NAME_NOT_CLOSED
    bit FileNameDrive
    beq Closed
    lda Mode
    cmp #MODE_MODIFY
    beq CheckType
    jsr Directory::DeleteEntry
    jmp WriteNew

    ;; A file not there is written.
    Closed:
    lda FileNameTrack
    and #$3F
    bne Exists
    jmp WriteNew

    ;; There: "@" replaces it; otherwise 63, FILE EXISTS.
    Exists:
    lda CommandBuffer
    cmp #'@'
    beq Replace
    lda #ERROR_FILE_EXISTS
    jmp Commands::Fail

    ;; "@": replaces a file of the same type. A write channel is opened on a new chain, and the old entry gets the new
    ;; chain's first block in its <Directory::ENTRY_REPLACEMENT> bytes, until <Directory::CloseEntry> swaps the chains
    ;; when the file is closed. DOS 2.0 also marks the entry's type as being replaced. The command ends here, so the
    ;; file is not kept as the last program.
    Replace:
    lda FileNameDrive
    and #Directory::NAME_TYPE_BITS | 1
    pha
    lsr a
    cmp FileType
    bne TypeMismatch
    jsr OpenWriteChannel
    lda Channel
    sta WriteChannel
    lda #INTERNAL_SECONDARY
    sta SecondaryAddress
    jsr FindReadChannel
    lda EntryOffset
    jsr SetPointer
    ldy #Directory::ENTRY_REPLACEMENT
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    lda FileNameEntry
    ldx WriteChannel
    sta ChannelEntry,x
    pla
    sta ChannelFileType,x
    jsr GetChannelBlock
    jsr Jobs::WriteTrackSector
    jmp Commands::Finish

    ;; Reading: the file must be there, or it is 62, FILE NOT FOUND.
    ForRead:
    lda FileNameTrack
    and #$3F
    bne Found
    lda #ERROR_FILE_NOT_FOUND
    jmp Commands::Fail

    ;; ...and closed; otherwise 60, WRITE FILE OPEN.
    Found:
    lda #Directory::NAME_NOT_CLOSED
    bit FileNameDrive
    beq CheckType
    lda #ERROR_FILE_OPEN
    jmp Commands::Fail

    ;; The type must be the one asked for.
    CheckType:
    lda FileNameDrive
    lsr a
    and #$0F
    cmp FileType
    beq OpenRead

    ;; 64, FILE TYPE MISMATCH.
    TypeMismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jmp Commands::Fail

    ;; The file opened to read from its first block, kept in <Temporary>+4 and +5 too; the channel gets the entry's
    ;; place, and the file's type and drive.
    OpenRead:
    lda FileNameTrack
    and #$3F
    sta Track
    sta Temporary + 4
    lda FileNameSector
    sta Sector
    sta Temporary + 5
    jsr OpenReadChannel
    ldy Channel
    lda FileNameEntry
    sta ChannelEntry,y
    lda FileNameDrive
    and #Directory::NAME_TYPE_BITS | 1
    sta a:ChannelFileType,y
    jmp KeepProgram

    ;; A new file: a write channel on its first free block, and its directory entry (<Directory::AddEntry>), whose
    ;; place, with the file's type and drive, goes to the channel. The first block goes to <Temporary>+4 and +5.
    WriteNew:
    jsr OpenWriteChannel
    lda Track
    pha
    lda Sector
    pha
    jsr Directory::AddEntry
    ldx Channel
    lda FreeEntrySector
    and #Directory::ENTRY_SECTOR_BITS
    sta ChannelEntry,x
    lda FreeEntryIndex
    and #$FF - Directory::ENTRY_SECTOR_BITS
    ora ChannelEntry,x
    sta ChannelEntry,x
    lda FileType
    asl a
    ora DriveNumber
    sta ChannelFileType,x
    pla
    sta Temporary + 5
    pla
    sta Temporary + 4

    ;; A LOAD or SAVE keeps the file's first block in <LastProgramTrack> (its track times 2, and its drive) and
    ;; <LastProgramSector>, for "*".
    KeepProgram:
    ldx SavedSecondary
    dex
    dex
    bpl Done
    lda DriveNumber
    lsr a
    lda Temporary + 4
    rol a
    sta LastProgramTrack
    lda Temporary + 5
    sta LastProgramSector

    ;; The command ends.
    Done:
    jmp Commands::Finish
.endproc

;; Opens the directory for a LOAD, secondary address 0: parses the pattern ("$", "$0" or "$0:name", with "=type") and
;; starts the listing, a BASIC program the PET lists, leaving its first byte ready. Unlike a command, it does not end
;; through <Commands::Finish>: the error channel's message stays, and the internal channel stays open for the listing.
;;
;; "$" alone lists every file on the last drive used and then the other; "$0" or "$1" every file on that drive (DOS 2.0
;; initializes the drive first); a name lists the files that match it.
;; In: CommandBuffer = the name, CommandLength = its length, Y = 0
;; Errors: those of searching the directory and of the listing (<Directory::StartListing>)
.proc LoadDirectory
    lda #Commands::LOAD_STRUCTURE
    sta CommandNumber
    ldx CommandLength
    dex
    bne TwoOrMore

    ; "$" alone: the pattern "*" on the last drive, defaulted, so both drives.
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
    TwoOrMore:
    dex
    bne ByName
    lda CommandBuffer + 1
    jsr Commands::DriveDigit
    bmi ByName

    ; A drive alone: the pattern "*" on that drive.
    and #1
    sta FileNameDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    inc FileNameStart
    lda #$80
    sta FileNameTrack
    lda #'*'
    sta CommandBuffer + 1
    bne Search

    ;; A name, after a ':' or not; without one, the tables are cleared again and the name starts after the "$".
    ByName:
    ldx #0
    lda #':'
    jsr Commands::ScanFor
    bne SetName
    ldy #0
    jsr Commands::Prepare::ClearTables
    ldy #3

    ;; The name is parsed into the file name tables, from the drive's digit before the ':', or after the "$"; then
    ;; the type to list, and the drives.
    SetName:
    dey
    dey
    sty FileNameStart
    jsr Commands::ParseNames::Equals
    jsr Commands::TakeType
    jsr Commands::SetDrives

    ;; The drives to search, the header line, the first match.
    Search:
    jsr Directory::ChooseDrives
    jsr Directory::HeaderLine
    jsr Directory::FindFile::First

    ; The listing started, its first byte ready to talk; the channel a program file's, on the drive; the command
    ; buffer emptied.
    jsr Directory::StartListing
    jsr GetByte
    ldx Channel
    sta ChannelByte,x
    lda DriveNumber
    sta LastDrive
    ora #TYPE_PROGRAM + TYPE_PROGRAM
    sta ChannelFileType,x
    lda #0
    sta CommandPointer
    rts
.endproc

.endscope
