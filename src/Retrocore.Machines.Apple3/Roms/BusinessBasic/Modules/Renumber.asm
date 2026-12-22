; retrocore: style=strict
;; RENUMBER.INV: an invokable module of Business BASIC's that renumbers and joins programs, and lists the references to
;; their lines.
;;
;; `PERFORM RENUM(@IN$,@OUT$,%BEGIN,%END,%START,%INC)` renumbers a program, `PERFORM RESEQNCE` with the same arguments
;; can also move the lines to another place in it, `PERFORM APPEND(@FIRST$,@SECOND$,@OUT$)` joins two programs end to
;; end, `PERFORM MERGE(@FIRST$,@SECOND$,@OUT$)` puts their lines in order, and `PERFORM XLIST(@IN$,@OUT$)` and
;; `PERFORM XREF(@IN$,@OUT$)` list the lines that refer to each line. Apple's disk has RENUMBER.DOC, a program that
;; describes the module.
;;
;; The strings are the names of program files, read and written a line at a time, but for the lists' `OUT$`, a text file
;; or a device. A program's name with no characters is the program in memory, to read only, which RENUMBER.DOC doesn't
;; say.
;;
;; Renumbering and listing go through a program twice. The first time makes a table (<TableStart>), in a segment of
;; memory from SOS (<MakeTable>): an entry for each line, for renumbering, or for each reference to a line, for a list.
;; The second time writes the result from it.
;;
;; The names in this file's `Also:` sections are the ones Apple's code file keeps to link the procedures; the rest are
;; ours. The first procedure holds nearly all of the code, and the others only start what they do.

.include "ModuleCalls.asm"

; ---------------------------------------------------------------------------------------------------------------------
; Zero page
; ---------------------------------------------------------------------------------------------------------------------

;; Where <ReadLine> goes on in the second program, as <InputMark> does for the first.
SecondMark = ReferencePointers+6

;; Where the next bytes go in <InputLine>.
InputPointer = ReferencePointers+8

;; Where the next characters go in <OutputLine>.
OutputPointer = ReferencePointers+10

;; Where <ReadLine> goes on in the program: a place in its file, 3 bytes, the last at BASIC's X-byte page, or a pointer
;; with its X-byte to the program in memory.
InputMark = ReferencePointers+12

;; <SecondMark>'s third byte or X-byte.
SecondMarkXByte = SecondMark+X_BYTE_OFFSET

;; <InputPointer>'s X-byte, 0 for an address in the module's own bank.
InputPointerXByte = InputPointer+X_BYTE_OFFSET

;; <OutputPointer>'s X-byte, 0 as <InputPointerXByte> is.
OutputPointerXByte = OutputPointer+X_BYTE_OFFSET

;; <InputMark>'s third byte or X-byte.
InputMarkXByte = InputMark+X_BYTE_OFFSET

;; Where <ReadMemory> puts what it reads, with its X-byte at <SourceEndXByte>.
CopyPointer = SourceEnd

;; '0' once <PutDigit> has put a digit other than 0, and 0 before.
DigitSeen = SourceEnd

;; Where a scan of <InputLine> goes on, past the number <FindLineNumber> found.
ScanIndex = SourceStart

;; Where the number <FindLineNumber> found starts in <InputLine>.
NumberIndex = SourceStart+1

;; Where <CopyText>'s next copy of <InputLine> starts, past the number that ended the last one.
CopiedIndex = DestinationEnd

;; The length of the renumbered line so far.
OutputLength = DestinationEnd+1

; ---------------------------------------------------------------------------------------------------------------------
; Values
; ---------------------------------------------------------------------------------------------------------------------

;; The size of a line's buffer, more than a line's 255 bytes.
LINE_BUFFER_SIZE = 598

;; A table entry's size for renumbering: the line's new number, its old one, and where it is in the program (3 bytes).
RENUMBER_ENTRY_SIZE = 7

;; A table entry's size for a list: the line that refers, the line it refers to, and a byte with bit 7 set
;; (<REFERENCE_LISTED>) once the reference has been listed.
REFERENCE_ENTRY_SIZE = 5

;; The last byte of a listed reference's entry.
REFERENCE_LISTED = $80

;; The bytes of a program line before its tokens: its length, which counts them, and its number.
LINE_HEADER_SIZE = 3

;; The most bytes read of a line's rest: with <LINE_HEADER_SIZE>, 255.
MOST_LINE_TEXT = 252

;; The bytes of a program file before its first line.
FILE_HEADER_SIZE = 2

;; The high byte of the first number past a line's, 64000.
LINE_NUMBER_LIMIT = $FA

;; The high byte of a program's line number once the program has ended: higher than any line's.
NO_LINE = $FF

;; The column a list's references start at.
REFERENCE_COLUMN = 8

;; How many columns before `OUTREC` a list's line stops taking numbers, so that a number of 5 digits fits.
NUMBER_COLUMNS = 5

;; <LastColumn> when `OUTREC` is 0, for no limit, or less than <NUMBER_COLUMNS>.
DEFAULT_COLUMN = 240

;; Pages of memory left to BASIC while the module has the table, and how many fewer to ask SOS for each time.
TABLE_PAGES_STEP = 8

;; Pages of memory given to SOS for a file's buffer.
FILE_BUFFER_PAGES = 4

;; The number the table's segment is known by.
TABLE_SEGMENT_ID = $21

;; `FIND_SEG`'s search mode for a segment anywhere, in more than one bank too.
SEARCH_ANYWHERE = 2

;; Marks, with a file type in <FileTypeWanted>, a file to write.
TO_WRITE = $80

;; What makes NEWLINE's reads stop at its character.
NEWLINE_ON = $80

;; The mode that keeps the program's lines in order, or lists every line (<ProcedureMode>).
MODE_STRICT = $80

;; `PERFORM APPEND(@FIRST$,@SECOND$,@OUT$)`: joins two programs, all of whose lines must be before or after the other's.
;; In: ReferencePointersXByte = the banks of the variables; their addresses are on the stack
;; Errors: <ERROR_RANGE> = a line number both programs have, or lines of one between the other's; and
;;   <MergeFiles>'s
;; Also: APPEND (BBINV)
.proc Append
    jmp MergeFiles::InOrder
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; The module's variables
; ---------------------------------------------------------------------------------------------------------------------

;; The size of a table entry: <RENUMBER_ENTRY_SIZE> or <REFERENCE_ENTRY_SIZE>.
EntrySize:
    .byte 1

;; The entry <SortTable> is moving.
HeldEntry:
    .res RENUMBER_ENTRY_SIZE

;; The table's first entry, with its X-byte at <TableStartXByte>.
TableStart:
    .res 2

;; The start of the segment's last page, which the table doesn't use, and then the table's end, with its X-byte at
;; <TableEndXByte>.
TableEnd:
    .res 2

;; <TableStart>'s X-byte.
TableStartXByte:
    .res 1

;; <TableEnd>'s X-byte.
TableEndXByte:
    .res 1

;; The new number of the entry before, as <SortTable> goes through the table.
PreviousLine:
    .res 2

;; The number <FindTableEntry> looks for.
WantedLine:
    .res 2

;; A number in decimal, two digits a byte, the lowest first. <ReadMemory> keeps X and Y in the first two, and
;; <EndWithError> its error in the first.
Digits:
    .res 3

;; A digit, or the file <ReadLine> reads, 0 for the program in memory.
Temporary:
    .res 1

;; $80 to read <ByteCount> bytes, or 0 to stop at a byte of 0, a line's end.
ReadWholeCount:
    .res 1

;; Where the program's first line is, kept to go through it again.
SavedMark:
    .res 3

;; How far apart the new numbers are.
;; Also: BUMP (BBINV)
Increment:
    .res 2

;; The next new number.
;; Also: START (BBINV)
NextNumber:
    .res 2

;; The first number to change.
;; Also: LOWRNGE (BBINV)
FirstNumber:
    .res 2

;; The number to stop changing at: a line with this number keeps it.
;; Also: HIGHRNGE (BBINV)
LastNumber:
    .res 2

;; The output file's reference number: until the output is open, the last call's, or 0 at the first.
OutputReference:
    .res 1

;; Which of two procedures runs. <MODE_STRICT> is `APPEND`, whose programs must not mix, `RENUM`, whose lines must stay
;; in order, or `XLIST`, which lists every line; 0 is `MERGE`, `RESEQNCE` or `XREF`.
;; Also: MERGEOK (BBINV)
ProcedureMode:
    .res 1

;; The column from which a list's line takes no more numbers.
LastColumn:
    .res 1

;; Bit 7 is set when <FindLineNumber> found a number just before, so a comma, a minus sign or `TO` can have another
;; after it. It is the same byte as <LastProgram>, which only joining programs uses.
NumberFound:

;; Which program <MergePrograms> took a line from last: $80 the first, $40 the second.
LastProgram:
    .res 1

;; How many times <MergePrograms> went from one program to another in <MODE_STRICT>, the first line's counted.
ProgramChanges:
    .res 1

;; The X-byte of the table's segment: 0 until the call gets one, and still set once it is given back.
TableBank:
    .res 1

;; Bit 7 is set once <SortTable> has a <PreviousLine>.
PreviousKnown:
    .res 1

;; Not 0 once the program in memory has been named.
MemoryNamed:
    .res 1

;; The file type <OpenFile> wants, with <TO_WRITE> for the output.
FileTypeWanted:
    .res 1

;; A line feed when the output is a character device, which needs one after a return, or 0.
LineFeed:
    .res 1

;; The reference number of the file opened last, then of the program <ReadInputLine> reads: 0 for the one in memory.
InputReference:
    .res 1

;; The second program's reference number, 0 for the program in memory.
;; Also: FILNUM2 (BBINV)
SecondReference:
    .res 1

;; How many bytes to read or write, or were read, or are in <OutputLine>.
ByteCount:
    .res 1

;; The program line read, or a file's name with its length first.
InputLine:
    .res LINE_BUFFER_SIZE

;; The line to write, or the second program's line.
OutputLine:
    .res LINE_BUFFER_SIZE

;; <InputLine>'s address.
InputLineAddress:
    .word InputLine

;; <OutputLine>'s address.
OutputLineAddress:
    .word OutputLine

; ---------------------------------------------------------------------------------------------------------------------
; The table
; ---------------------------------------------------------------------------------------------------------------------

;; Finds the table's first entry whose second number is <WantedLine>: a line's old number, or a line referred to.
;; Out: zero = set when there is one, Pointer1 = the entry
;; Uses: A, Y
;; Entry: FromHere = looks from the entry at <Pointer1> on. It compares that entry even at the table's end, so what the
;;   segment's memory held can pass for one more reference in a list.
.proc FindTableEntry
    jsr FirstEntry

    ;; Compares an entry.
    FromHere:
    ldy #2
    lda (Pointer1),Y
    cmp WantedLine
    bne Next
    iny
    lda (Pointer1),Y
    cmp WantedLine+1
    bne Next
    rts                                     ; found

    ;; Goes on to the next entry.
    Next:
    jsr NextEntry
    bcc FromHere
    lda #$FF                                ; none
    rts
.endproc

;; Moves <Pointer1> to the next entry.
;; Out: carry = set at the table's end or past it, Pointer1 = the next entry
;; Uses: A, Y
.proc NextEntry
    lda Pointer1
    clc
    adc EntrySize
    sta Pointer1
    bcc Compare
    ldy Pointer1+1                          ; the next page
    iny
    cpy #POINTER_PAGE_LIMIT
    bcc SetPage                             ; still in this pair of banks
    ldy #POINTER_PAGE_FIRST
    inc Pointer1XByte

    ;; Sets the page.
    SetPage:
    sty Pointer1+1

    ;; Compares <Pointer1> with the table's end.
    Compare:
    lda Pointer1XByte
    cmp TableEndXByte
    bne Done
    lda Pointer1+1
    cmp TableEnd+1
    bne Done
    lda Pointer1
    cmp TableEnd

    ;; Returns.
    Done:
    rts
.endproc

;; Points <Pointer1> at the table's first entry.
;; Out: Pointer1 = the entry
;; Uses: A
.proc FirstEntry
    lda TableStart
    sta Pointer1
    lda TableStart+1
    sta Pointer1+1
    lda TableStartXByte
    sta Pointer1XByte
    rts
.endproc

;; Sorts the table by the lines' new numbers. In <MODE_STRICT> an entry out of order is an error instead.
;;
;; An entry lower than the one before it is taken out, the entries from its place up to it move up one, and it is put
;; there; then the sort goes on from its place.
;; Uses: A, X, Y, Pointer1, SourceStart, SourceEnd, DestinationEnd, HeldEntry
;; Errors: <ERROR_RANGE> = two lines with one number, or an entry out of order
.proc SortTable
    lda #0
    sta PreviousLine
    sta PreviousLine+1
    sta PreviousKnown
    jsr FirstEntry

    ;; Compares an entry's number with the one before's.
    Compare:
    ldy #0
    lda (Pointer1),Y
    cmp PreviousLine
    php                                     ; whether the low bytes are the same
    sta PreviousLine
    iny
    lda (Pointer1),Y
    tax
    sbc PreviousLine+1
    stx PreviousLine+1
    bcc Lower                               ; lower
    bne Higher                              ; higher
    plp
    bne Advance
    bit PreviousKnown                       ; the same, but it may be the first
    bpl Advance
    jmp RangeError                          ; two lines with one number

    ;; Drops the flags.
    Higher:
    pla

    ;; Goes on to the next entry.
    Advance:
    jsr NextEntry
    lda #$80
    sta PreviousKnown
    bcc Compare
    rts

    ;; Takes out an entry lower than the one before.
    Lower:
    pla
    bit ProcedureMode
    bpl TakeOut
    jmp OrderError                          ; not in order

    ;; Holds the entry, whose start is the end of what moves.
    TakeOut:
    lda Pointer1
    sta SourceEnd
    lda Pointer1+1
    sta SourceEnd+1
    lda Pointer1XByte
    sta SourceEndXByte
    ldy EntrySize
    dey

    ;; Copies a byte of the entry.
    HoldByte:
    lda (Pointer1),Y
    sta HeldEntry,Y
    dey
    bpl HoldByte
    jsr NextEntry
    lda Pointer1                            ; the entry's end is where the move ends
    sta DestinationEnd
    lda Pointer1+1
    sta DestinationEnd+1
    lda Pointer1XByte
    sta DestinationEndXByte
    jsr FirstEntry

    ;; Compares an entry with the one held, whose number is now in <PreviousLine>.
    FindPlace:
    ldy #0
    lda (Pointer1),Y
    cmp PreviousLine
    iny
    lda (Pointer1),Y
    sbc PreviousLine+1
    bcs PlaceFound
    jsr NextEntry
    bcc FindPlace

    ;; Moves the entries from here up one, and puts the held one in.
    PlaceFound:
    lda Pointer1
    sta SourceStart
    lda Pointer1+1
    sta SourceStart+1
    lda Pointer1XByte
    sta SourceStartXByte
    lda #ROUTINE_MOVE_UP
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    ldy EntrySize
    dey

    ;; Copies a byte of the entry back.
    ReturnByte:
    lda HeldEntry,Y
    sta (Pointer1),Y
    dey
    bpl ReturnByte
    jsr NextEntry
    jmp Compare
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Reading and writing
; ---------------------------------------------------------------------------------------------------------------------

;; Reads <ByteCount> bytes of the program into <InputLine>. Nothing calls it here, only at its entry.
;; Entry: FromReference = reads from either program, to where X's pointer says
.proc ReadBytes
    ldy #InputMark
    ldx #InputPointer

    ;; Reads the file <InputReference> names.
    FromInput:
    lda InputReference

    ;; Reads from file A, or, when A is 0, from the program in memory, with the zero flag telling which.
    ;;
    ;; The place in a file is kept in 2 bytes, so a program is read only up to 64K; the third stays 0.
    ;; In: A = the reference number, X = the pointer to where the bytes go, Y = the mark to read from,
    ;;   ReadWholeCount = $80 to read them all, or 0 to stop after a byte of 0, ByteCount = how many
    ;; Out: ByteCount = how many were read; the mark is after them
    ;; Uses: A
    ;; Errors: SOS's
    FromReference:
    bne ReadFile
    jmp ReadMemory

    ;; Reads from a file.
    ReadFile:
    sta ReadReference
    pha
    stx ReadPointer                         ; the pointer's place in the zero page
    lda #0
    sta ReadPointer+1
    sta ReadRequest+1
    pla
    pha
    jsr SetMark
    pla
    jsr SetNewline::ForFile
    lda ByteCount
    sta ReadRequest
    brk
    .byte SOS_READ
    .word ReadList
    bne EndWithSosError
    lda ReadCount
    sta ByteCount
    clc
    adc a:0,Y                               ; the mark is after the bytes now
    sta a:0,Y
    lda #0
    adc a:1,Y
    sta a:1,Y
    rts

    ;; `READ`'s parameters: the file, the pointer to the bytes' place, how many, and how many were read.
    ReadList:
    .byte 4

    ;; The file in <ReadList>.
    ReadReference:
    .res 1

    ;; The pointer's address in <ReadList>.
    ReadPointer:
    .res 2

    ;; The bytes asked for in <ReadList>.
    ReadRequest:
    .res 2

    ;; The bytes read in <ReadList>.
    ReadCount:
    .res 2
.endproc

;; Reads the line of a table entry into <InputLine>.
;; In: Pointer1 = the entry
;; Out: zero = set at the program's end, ByteCount = the line's length, 0 at the end
;; Uses: A, X, Y
.proc ReadEntryLine
    ldy #4
    lda (Pointer1),Y
    sta InputMark
    iny
    lda (Pointer1),Y
    sta InputMark+1
    iny
    lda (Pointer1),Y
    sta InputMarkXByte
    jmp ReadInputLine
.endproc

;; Has reads of a file stop after a byte of 0, or not, by <ReadWholeCount>. Nothing calls it here, only at its entry.
;; Uses: A
;; Errors: SOS's
;; Entry: ForFile = the same for file A
.proc SetNewline
    lda InputReference

    ;; Sets the file and whether NEWLINE is on.
    ForFile:
    sta NewlineReference
    lda ReadWholeCount
    eor #NEWLINE_ON                         ; <NEWLINE_ON> to stop
    sta NewlineOn
    brk
    .byte SOS_NEWLINE
    .word NewlineList
    bne EndWithSosError
    rts

    ;; `NEWLINE`'s parameters: the file, whether it is on, and the character.
    NewlineList:
    .byte 3

    ;; The file in <NewlineList>.
    NewlineReference:
    .byte 0

    ;; <NEWLINE_ON> or 0 in <NewlineList>.
    NewlineOn:
    .byte 0
    .byte 0                                 ; the character: a line's last byte
.endproc

;; Closes the files, gives the table's memory back, and ends the statement with an SOS error.
;; In: A = SOS's error
.proc EndWithSosError
    pha
    jsr CloseFiles
    jsr ReleaseTable
    pla
    ldx #ROUTINE_REPORT_SOS_ERROR
    stx ModuleRoutineNumber
    jsr ModuleCallJump
.endproc

;; Moves to a place in a file.
;; In: A = the file, Y = the mark's place in the zero page
;; Uses: A
;; Errors: SOS's
.proc SetMark
    sta MarkReference
    lda a:0,Y
    sta MarkPlace
    lda a:1,Y
    sta MarkPlace+1
    lda X_BYTE_OFFSET,Y
    sta MarkPlace+2
    brk
    .byte SOS_SET_MARK
    .word MarkList
    bne EndWithSosError
    rts

    ;; `SET_MARK`'s parameters: the file, that the place counts from the start, and the place, 4 bytes.
    MarkList:
    .byte 3

    ;; The file in <MarkList>.
    MarkReference:
    .byte 0
    .byte 0                                 ; from the file's start

    ;; The place in <MarkList>.
    MarkPlace:
    .res 4
.endproc

;; Reads bytes of the program in memory: up to <ByteCount> of them, or up to a byte of 0 when <ReadWholeCount> is 0.
;; In: X = the pointer to where they go, Y = the pointer to them
;; Out: ByteCount = how many were read; the pointer is after them
;; Keeps: X, Y
;; Uses: A, CopyPointer, Digits
.proc ReadMemory
    sty Digits
    stx Digits+1
    lda 0,X
    sta SourceEnd
    lda 1,X
    sta SourceEnd+1
    lda X_BYTE_OFFSET,X
    sta SourceEndXByte
    ldy #0
    ldx Digits

    ;; Copies a byte.
    CopyByte:
    lda (0,X)
    sta (CopyPointer),Y
    iny
    pha
    inc 0,X
    bne CheckByte
    inc 1,X
    lda 1,X
    cmp #POINTER_PAGE_LIMIT                 ; into the next pair of banks
    bcc CheckByte
    sbc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    sta 1,X
    inc X_BYTE_OFFSET,X

    ;; Stops at a byte of 0, unless the whole count is wanted.
    CheckByte:
    pla
    ora ReadWholeCount
    beq Done
    cpy ByteCount
    bcc CopyByte

    ;; Gives the count, and X and Y back.
    Done:
    sty ByteCount
    ldx Digits+1
    ldy Digits
    rts
.endproc

;; Writes <ByteCount> bytes of <OutputLine>.
;; In: OutputPointer = the bytes
;; Uses: A, X, Y (X only for an error)
;; Errors: SOS's, and <ERROR_DUPLICATE_FILE> with no output file
;; Entry: FromPointer = writes the bytes at the pointer whose place in the zero page is Y
.proc WriteBytes
    ldy #OutputPointer

    ;; Writes the bytes at Y's pointer.
    FromPointer:
    lda #$80
    sta ReadWholeCount
    lda OutputReference
    beq NoOutput
    sta WriteReference
    sty WritePointer
    lda ByteCount
    sta WriteCount
    brk
    .byte SOS_WRITE
    .word WriteList
    beq Done
    jmp EndWithSosError

    ;; Returns.
    Done:
    rts

    ;; `WRITE`'s parameters: the file, the pointer to the bytes, and how many.
    WriteList:
    .byte 3

    ;; The file in <WriteList>.
    WriteReference:
    .res 1

    ;; The pointer's address in <WriteList>.
    WritePointer:
    .res 2

    ;; How many bytes in <WriteList>.
    WriteCount:
    .res 2

    ;; Ends with an error: the output isn't open.
    NoOutput:
    jmp OpenFile::ToDuplicateError
.endproc

;; Puts <LineNumber> in the output in decimal, and starts <ByteCount> again.
;;
;; The number loses the zeros before it, and 0 has no digits at all.
;; In: Y = the pointer to the output
;; Out: X = the pointer to the output, ByteCount = the digits; LineNumber = 0
;; Uses: A, Y, DigitSeen, Digits
;; Entry: Append = adds to <ByteCount> instead
.proc PutNumber
    lda #0
    sta ByteCount

    ;; Turns the number into decimal.
    Append:
    lda #0
    sta Digits
    sta Digits+1
    sta Digits+2
    sta DigitSeen
    sed
    ldx #16

    ;; Doubles the digits and adds the number's next bit.
    AddBit:
    asl LineNumber
    rol LineNumber+1
    lda Digits
    adc Digits
    sta Digits
    lda Digits+1
    adc Digits+1
    sta Digits+1
    lda Digits+2
    adc Digits+2
    sta Digits+2
    dex
    bne AddBit
    cld
    tya
    tax
    ldy #2

    ;; Puts a byte's two digits.
    PutDigits:
    lda Digits,Y
    pha
    lsr
    lsr
    lsr
    lsr
    jsr PutDigit
    pla
    and #$0F
    jsr PutDigit
    dey
    bpl PutDigits
    rts
.endproc

;; Puts digit A in the output, unless it is a 0 before any other digit.
;; In: A = 0 to 9, X = the pointer to the output
;; Uses: A
.proc PutDigit
    ora DigitSeen
    beq PutCharacter::Done
    ora #'0'                                ; the digit's character
    ; Falls into PutCharacter.
.endproc

;; Puts character A in the output.
;; In: A = the character, X = the pointer to the output
;; Uses: A, DigitSeen
.proc PutCharacter
    sta (0,X)
    lda #'0'                                ; the zeros after a digit count
    sta DigitSeen
    inc 0,X
    bne Count
    inc 1,X

    ;; Counts the character.
    Count:
    inc ByteCount

    ;; Returns.
    Done:
    rts
.endproc

;; Reads a line of a program: its length and number, then the rest to its 0.
;; In: A = the file, or 0 for the program in memory, X = the pointer to where the line goes, Y = the mark to read from
;; Out: zero = set at the program's end, ByteCount = the line's length, 0 at the end; the mark is after the line
;; Uses: A
;; Errors: SOS's
.proc ReadLine
    sta Temporary
    lda #$80
    sta ReadWholeCount
    lda #LINE_HEADER_SIZE
    sta ByteCount
    lda Temporary
    jsr ReadBytes::FromReference
    lda (0,X)
    beq Done                                ; a length of 0: the program's end
    lda #LINE_HEADER_SIZE
    clc
    adc 0,X
    sta 0,X
    bcc ReadRest
    inc 1,X

    ;; Reads the line's rest.
    ReadRest:
    lda #0
    sta ReadWholeCount
    lda #MOST_LINE_TEXT
    sta ByteCount
    lda Temporary
    jsr ReadBytes::FromReference
    lda ByteCount
    clc
    adc #LINE_HEADER_SIZE

    ;; Sets the length.
    Done:
    sta ByteCount
    rts
.endproc

;; Points <OutputPointer> at <OutputLine>.
;; Uses: A
;; Also: SETBUF (BBINV)
.proc PointAtOutput
    lda OutputLineAddress
    sta OutputPointer
    lda OutputLineAddress+1
    sta OutputPointer+1
    lda #0
    sta OutputPointerXByte
    rts
.endproc

;; Reads the second program's next line into <OutputLine>.
;; Out: zero = set at the program's end, ByteCount = the line's length, 0 at the end; the mark is after the line
;; Uses: A, X, Y
.proc ReadSecondLine
    jsr PointAtOutput
    lda SecondReference
    ldx #OutputPointer
    ldy #SecondMark
    jmp ReadLine
.endproc

;; Points <InputPointer> at <InputLine>.
;; Uses: A
.proc PointAtInput
    lda InputLineAddress
    sta InputPointer
    lda InputLineAddress+1
    sta InputPointer+1
    lda #0
    sta InputPointerXByte
    rts
.endproc

;; Reads the program's next line into <InputLine>.
;; Out: zero = set at the program's end, ByteCount = the line's length, 0 at the end; the mark is after the line
;; Uses: A, X, Y
.proc ReadInputLine
    jsr PointAtInput
    lda InputReference
    ldx #InputPointer
    ldy #InputMark
    jmp ReadLine
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Joining programs
; ---------------------------------------------------------------------------------------------------------------------

;; Writes the lines of two programs in the order of their numbers.
;;
;; A program that has ended counts as one with a line past any other: 65535 for the second, but for the first only the
;; number's high byte is set. A new file this module wrote ends at its last length, so there the low byte is still that
;; of the last line's number, and when it is 255, as line 255's is, the two ends count as lines with one number.
;; Uses: A, X, Y
;; Errors: <ERROR_RANGE> = a line both programs have, or, in <MODE_STRICT>, programs that mix; and SOS's
;; Entry: WriteEnd = writes a program's last byte, a length of 0
.proc MergePrograms
    lda #0
    sta LastProgram
    sta ProgramChanges
    jsr ReadInputLine
    beq FirstEnded

    ;; Reads the second program's next line.
    ReadSecond:
    jsr ReadSecondLine
    bne Compare
    lda #NO_LINE
    sta OutputLine+1
    sta OutputLine+2

    ;; Compares the two programs' lines.
    Compare:
    lda InputLine+1
    cmp OutputLine+1
    php
    lda InputLine+2
    sbc OutputLine+2
    bcc FirstLower
    bne SecondLower
    plp
    bne TakeSecond
    jmp RangeError                          ; a line in both

    ;; Drops the flags.
    SecondLower:
    pla

    ;; Writes the second program's line.
    TakeSecond:
    lda OutputLine
    beq WriteEnd                            ; both have ended
    sta ByteCount
    jsr WriteSecondLine
    jmp ReadSecond

    ;; Writes the first program's line, and reads its next.
    FirstLower:
    pla
    lda InputLine
    beq WriteEnd                            ; both have ended
    sta ByteCount
    ldy #InputPointer
    jsr WriteFirstLine
    jsr ReadInputLine
    bne Compare

    ;; Has the first program's end count as a line after any other.
    FirstEnded:
    lda #NO_LINE
    sta InputLine+2
    bne Compare

    ;; Writes a length of 0.
    WriteEnd:
    lda #0
    sta InputLine
    lda #1
    sta ByteCount
    ldy #InputPointer
    jsr PointAtInput
    jmp WriteBytes::FromPointer
.endproc

;; Writes the second program's line.
;; In: ByteCount = its length
;; Uses: A, X, Y (X only for an error)
.proc WriteSecondLine
    lda #$40
    jsr NoteProgram
    jsr PointAtOutput
    jmp WriteBytes
.endproc

;; Ends the statement with a range error.
.proc OrderError
    ldx #ERROR_RANGE
    jmp EndWithError
.endproc

;; Writes the first program's line.
;; In: ByteCount = its length, Y = <InputPointer>
;; Uses: A, X, Y (both only for an error)
.proc WriteFirstLine
    lda #$80
    jsr NoteProgram
    jsr PointAtInput
    jmp WriteBytes::FromPointer
.endproc

;; Notes which program a line comes from. In <MODE_STRICT>, a third change is an error: the first line, and the one
;; where the other program starts, are two.
;; In: A = $80 for the first program or $40 for the second
;; Uses: A
;; Errors: <ERROR_RANGE> = the programs mix
.proc NoteProgram
    pha
    eor LastProgram
    beq Keep
    lda ProcedureMode
    beq Keep
    inc ProgramChanges
    lda ProgramChanges
    cmp #3
    bcc Keep
    jmp OrderError

    ;; Keeps the program.
    Keep:
    pla
    sta LastProgram
    rts
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Listing references
; ---------------------------------------------------------------------------------------------------------------------

;; Lists the lines that refer to each line of a program.
;;
;; Each output line has a line's number, then the numbers of the lines that refer to it from column
;; <REFERENCE_COLUMN> on, and once it is at <LastColumn> they go on in another. A line with no references is listed only
;; for `XLIST` (<MODE_STRICT>). The last line, after a question mark, has the numbers referred to that no line has.
;; Uses: A, X, Y
;; Errors: <ERROR_OUT_OF_MEMORY> = a full table; and SOS's
;; Also: XREFER (BBINV)
.proc ListReferences
    lda OutputRecordLength
    beq UseDefault
    sec
    sbc #NUMBER_COLUMNS
    bcs SetWidth

    ;; Takes the usual width.
    UseDefault:
    lda #DEFAULT_COLUMN

    ;; Sets the width, and starts the table.
    SetWidth:
    sta LastColumn
    lda #REFERENCE_ENTRY_SIZE
    sta EntrySize
    jsr FirstEntry
    jsr SaveMark

    ;; Reads a line, to put its references in the table.
    ReadNext:
    jsr ReadInputLine
    beq TableMade
    lda #LINE_HEADER_SIZE
    sta ScanIndex

    ;; Looks for the line's next reference, with the line's number in the entry already.
    NextReference:
    lda InputLine+1
    ldy #0
    sta (Pointer1),Y
    lda InputLine+2
    iny
    sta (Pointer1),Y
    ldy ScanIndex
    jsr FindLineNumber
    beq ReadNext
    sty ScanIndex
    lda LineNumber
    ldy #2
    sta (Pointer1),Y
    iny
    lda LineNumber+1
    sta (Pointer1),Y
    iny
    tya                                     ; 4, whose bit 7 is clear: not listed yet
    sta (Pointer1),Y
    jsr NextEntry
    bcc More
    jmp OutOfMemory

    ;; Looks for another.
    More:
    jmp NextReference

    ;; Ends the table, and goes through the program again from its start.
    TableMade:
    jsr RestoreMark
    lda Pointer1
    sta TableEnd
    lda Pointer1+1
    sta TableEnd+1
    lda Pointer1XByte
    sta TableEndXByte
    jsr PointAtOutput
    lda #0
    sta ByteCount

    ;; Ends an output line.
    EndLine:
    ldx #OutputPointer
    jsr EndOutputLine

    ;; Lists the next line.
    ListNext:
    jsr ReadInputLine
    beq ListMissing
    lda InputLine+1
    sta WantedLine
    sta LineNumber
    lda InputLine+2
    sta WantedLine+1
    sta LineNumber+1
    ldy #OutputPointer
    jsr PutNumber
    jsr FirstEntry

    ;; Goes to the column of the references.
    Indent:
    jsr PutSpace
    lda ByteCount
    cmp #REFERENCE_COLUMN
    bcc Indent

    ;; Looks for a line that refers to this one.
    FindNext:
    jsr FindTableEntry::FromHere
    beq AddReference
    lda ProcedureMode                       ; `XLIST` lists the line even so
    bne EndLine
    lda ByteCount
    cmp #REFERENCE_COLUMN+1
    bcs EndLine
    jsr PointAtOutput                       ; `XREF` leaves it out
    jmp ListNext

    ;; Nothing comes here.
    Unused:
    bne EndLine

    ;; Adds the line that refers to this one.
    AddReference:
    ldy #0
    lda (Pointer1),Y
    sta LineNumber
    iny
    lda (Pointer1),Y
    sta LineNumber+1
    ldy #4
    lda #REFERENCE_LISTED
    sta (Pointer1),Y
    ldy #OutputPointer
    jsr PutNumber::Append
    jsr PutSpace
    jsr NextEntry
    lda ByteCount
    cmp LastColumn
    bcc FindNext
    ldx #OutputPointer
    jsr EndOutputLine
    jmp Indent

    ;; Lists the numbers no line has.
    ListMissing:
    jsr FirstEntry
    jsr NextMissing
    bcc Finish
    lda #'?'
    ldx #OutputPointer

    ;; Goes to the column of the references, after a question mark.
    IndentMissing:
    jsr PutCharacter
    lda ByteCount
    cmp #REFERENCE_COLUMN
    lda #' '
    bcc IndentMissing

    ;; Adds a number.
    AddMissing:
    ldy #OutputPointer
    jsr PutNumber::Append
    jsr PutSpace
    jsr NextEntry
    lda ByteCount
    cmp LastColumn
    bcc FindMissing
    ldx #OutputPointer
    jsr EndOutputLine

    ;; Looks for the next number.
    FindMissing:
    jsr NextMissing
    bcs AddMissing

    ;; Ends the list's last line.
    Finish:
    ldx #OutputPointer
    jmp EndOutputLine
.endproc

;; Finds the next line number that <InputLine> refers to: one after `GOTO`, `GOSUB`, `THEN`, `ELSE`, `LIST`, `DEL` or
;; `USING`, or after a number found just before and a comma, a minus sign or `TO`. The number after `RUN` isn't found.
;; In: Y = where to look from, counted from the line's length byte
;; Out: zero = set when there is none, LineNumber = the number, NumberIndex = where it starts, Y = where it ends
;; Uses: A, X, NumberFound
.proc FindLineNumber
    lda InputLine,Y
    bne CheckToken
    rts

    ;; Looks for a word that takes line numbers.
    CheckToken:
    cmp #TOKEN_GOTO
    beq CheckNumber
    cmp #TOKEN_ELSE
    beq CheckNumber
    cmp #TOKEN_LIST
    beq CheckNumber
    cmp #TOKEN_DEL
    beq CheckNumber
    cmp #TOKEN_GOSUB
    beq CheckNumber
    cmp #'-'
    beq CheckList
    cmp #','
    bne CheckSecondList

    ;; Takes a comma, a minus sign or `TO` only after a number.
    CheckList:
    bit NumberFound
    bmi CheckNumber

    ;; Looks for a word of the second list.
    CheckSecondList:
    cmp #TOKEN_ESCAPE
    bne Pass
    iny
    lda InputLine,Y
    cmp #TOKEN_THEN
    beq CheckNumber
    cmp #TOKEN_TO
    beq CheckList
    cmp #TOKEN_USING
    bne Pass

    ;; Looks for a digit after it.
    CheckNumber:
    iny
    lda InputLine,Y
    cmp #'0'
    bcc NoNumber
    cmp #'9'+1
    bcs NoNumber
    sty NumberIndex
    ldx #0
    stx LineNumber+1
    stx LineNumber
    lda #$80
    sta NumberFound

    ;; Adds a digit: 10 times the number so far, and the digit.
    AddDigit:
    lda InputLine,Y
    cmp #'0'
    bcc Found
    cmp #'9'+1
    bcs Found
    and #$0F
    sta Temporary
    asl LineNumber
    rol LineNumber+1
    lda LineNumber
    tax
    lda LineNumber+1
    pha
    asl LineNumber
    rol LineNumber+1
    asl LineNumber
    rol LineNumber+1
    txa
    adc LineNumber
    bcc AddLow
    inc LineNumber+1
    clc

    ;; Adds the digit.
    AddLow:
    adc Temporary
    sta LineNumber
    pla
    adc LineNumber+1
    sta LineNumber+1
    iny
    bne AddDigit

    ;; Gives the number.
    Found:
    lda #$FF
    rts

    ;; Passes a byte.
    Pass:
    iny

    ;; Goes on, with no number before.
    NoNumber:
    lda #0
    sta NumberFound
    jmp FindLineNumber
.endproc

;; Finds the next reference that hasn't been listed, from the entry at <Pointer1> on.
;;
;; It takes the entry there without a look at whether the table has ended.
;; Out: carry = set when there is one, LineNumber = the number referred to
;; Uses: A, Y
.proc NextMissing
    ldy #4
    lda (Pointer1),Y
    bpl Found
    jsr NextEntry
    bcc NextMissing
    clc
    rts

    ;; Gives its number.
    Found:
    dey
    lda (Pointer1),Y
    sta LineNumber+1
    dey
    lda (Pointer1),Y
    sta LineNumber
    sec
    rts
.endproc

;; Ends the output line and writes it.
;; In: X = the pointer to the output
;; Out: ByteCount = 0
;; Uses: A, X, Y (X only for an error)
.proc EndOutputLine
    jsr PutLineEnd
    jsr PointAtOutput
    jsr WriteBytes
    lda #0
    sta ByteCount

    ;; Returns.
    Done:
    rts
.endproc

;; Puts a return in the output, and a line feed for a device.
;; In: X = the pointer to the output
;; Uses: A
.proc PutLineEnd
    lda #CHARACTER_RETURN
    jsr PutCharacter
    lda LineFeed
    beq EndOutputLine::Done
    .byte $2C                               ; BIT absolute skips PutSpace's LDA
.endproc

;; Puts a space in the output.
;; In: X = the pointer to the output
;; Uses: A
.proc PutSpace
    lda #' '
    jmp PutCharacter
.endproc

;; Keeps <InputMark>, to go through the program again.
;; Uses: A
.proc SaveMark
    lda InputMark
    sta SavedMark
    lda InputMark+1
    sta SavedMark+1
    lda InputMarkXByte
    sta SavedMark+2
    rts
.endproc

;; Puts <InputMark> back at the program's first line.
;; Uses: A
.proc RestoreMark
    lda SavedMark
    sta InputMark
    lda SavedMark+1
    sta InputMark+1
    lda SavedMark+2
    sta InputMarkXByte
    rts
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Renumbering
; ---------------------------------------------------------------------------------------------------------------------

;; Renumbers a program: makes the table of its lines, sorts it, and writes the lines in its order.
;;
;; The lines from <FirstNumber> up to, but not including, <LastNumber> get new numbers, though RENUMBER.DOC calls the
;; second the ending line number.
;; Uses: A, X, Y
;; Errors: <ERROR_RANGE> = a number of 64000 to 65535 would come next, though one past that isn't noticed, or
;;   <SortTable>'s; <ERROR_OUT_OF_MEMORY> = a full table; <WriteRenumbered>'s
;; Also: RENUMER (BBINV)
.proc Renumber
    lda #RENUMBER_ENTRY_SIZE
    sta EntrySize
    jsr SaveMark
    jsr FirstEntry

    ;; Puts a line in the table, with where it is.
    ReadNext:
    ldy #4
    lda InputMark
    sta (Pointer1),Y
    iny
    lda InputMark+1
    sta (Pointer1),Y
    iny
    lda InputMarkXByte
    sta (Pointer1),Y
    jsr ReadInputLine
    beq WriteRenumbered
    ldy InputLine+1
    cpy FirstNumber
    ldx InputLine+2
    txa
    sbc FirstNumber+1
    bcc StoreNumbers                        ; before the first number to change
    cpy LastNumber
    txa
    sbc LastNumber+1
    bcs StoreNumbers                        ; at the number to stop at, or after
    lda NextNumber
    tay
    adc Increment                           ; with carry clear
    sta NextNumber
    lda NextNumber+1
    tax
    adc Increment+1
    sta NextNumber+1
    cmp #LINE_NUMBER_LIMIT
    bcs RangeError                          ; no line can have the next number

    ;; Stores the new number, whose low byte is in Y and high byte in X, and the old one.
    StoreNumbers:
    tya
    ldy #0
    sta (Pointer1),Y
    iny
    txa
    sta (Pointer1),Y
    iny
    lda InputLine+1
    sta (Pointer1),Y
    iny
    lda InputLine+2
    sta (Pointer1),Y
    jsr NextEntry
    bcc ReadNext
    ; Falls into OutOfMemory.
.endproc

;; Ends the statement with an out-of-memory error.
.proc OutOfMemory
    ldx #ERROR_OUT_OF_MEMORY
    .byte $2C                               ; BIT absolute skips RangeError's LDX
.endproc

;; Ends the statement with a range error.
.proc RangeError
    ldx #ERROR_RANGE
    ; Falls into EndWithError.
.endproc

;; Closes the files, gives the table's memory back, and ends the statement with an error.
;; In: X = the error, an ERROR_ value
.proc EndWithError
    stx Digits
    jsr ReleaseTable
    ldx Digits
    lda #ROUTINE_REPORT_ERROR
    sta ModuleRoutineNumber
    jsr CloseFiles
    jsr ModuleCallJump
.endproc

;; Writes the renumbered program from the table, whose end is at <Pointer1>.
;; Uses: A, X, Y
;; Errors: <SortTable>'s; <ERROR_STRING_TOO_LONG> = a new number that makes a line longer than 255 bytes, though text
;;   that does isn't noticed; <ERROR_UNDEFINED_STATEMENT> = a reference to a line that isn't there; and SOS's
.proc WriteRenumbered
    jsr RestoreMark
    lda Pointer1
    sta TableEnd
    lda Pointer1+1
    sta TableEnd+1
    lda Pointer1XByte
    sta TableEndXByte
    jsr SortTable
    jsr FirstEntry

    ;; Writes the next entry's line, first its new number.
    NextLine:
    jsr ReadEntryLine
    beq Finish
    jsr PointAtOutput
    ldy #0
    sty CopiedIndex
    lda InputLine+1
    sta LineNumber
    lda InputLine+2
    sta LineNumber+1
    jsr NewNumber
    ldx #OutputPointer
    jsr PutCharacter                        ; the length's place
    lda LineNumber
    jsr PutCharacter
    lda LineNumber+1
    jsr PutCharacter
    ldy #LINE_HEADER_SIZE
    sty ScanIndex
    sty CopiedIndex
    sty OutputLength

    ;; Copies the line up to its next line number, and changes that.
    NextReference:
    jsr FindLineNumber
    beq CopyRest
    jsr CopyText
    jsr NewNumber
    ldy #OutputPointer
    jsr PutNumber
    clc
    lda ByteCount
    adc OutputLength
    sta OutputLength
    ldy ScanIndex
    bcc NextReference
    ldx #ERROR_STRING_TOO_LONG
    jmp EndWithError

    ;; Copies the rest of the line, and writes it.
    CopyRest:
    iny                                     ; with the 0 at its end
    sty NumberIndex
    jsr CopyText
    jsr PointAtOutput
    ldy OutputLength
    sty OutputLine
    sty ByteCount
    jsr WriteBytes
    jsr NextEntry
    bcs Finish
    jmp NextLine

    ;; Writes the program's end.
    Finish:
    jmp MergePrograms::WriteEnd
.endproc

;; Copies <InputLine>'s text up to the number found to the output.
;; In: Y = where the scan goes on, OutputPointer = the output
;; Out: CopiedIndex, ScanIndex = Y's
;; Uses: A, X, Y
.proc CopyText
    lda CopiedIndex
    sty CopiedIndex
    sty ScanIndex
    tay
    ldx #OutputPointer

    ;; Copies a byte.
    CopyByte:
    lda InputLine,Y
    jsr PutCharacter
    inc OutputLength
    iny
    cpy NumberIndex
    bcc CopyByte
    rts
.endproc

;; Changes <LineNumber> to the line's new number.
;; Uses: A, Y, WantedLine
;; Keeps: Pointer1
;; Errors: <ERROR_UNDEFINED_STATEMENT> = no such line
.proc NewNumber
    lda Pointer1
    pha
    lda Pointer1+1
    pha
    lda Pointer1XByte
    pha
    lda LineNumber
    sta WantedLine
    lda LineNumber+1
    sta WantedLine+1
    jsr FindTableEntry
    bne NoLine
    ldy #0
    lda (Pointer1),Y
    sta LineNumber
    iny
    lda (Pointer1),Y
    sta LineNumber+1
    pla
    sta Pointer1XByte
    pla
    sta Pointer1+1
    pla
    sta Pointer1
    rts

    ;; Ends with an error: the program has no such line.
    NoLine:
    ldx #ERROR_UNDEFINED_STATEMENT
    jmp EndWithError
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Memory for the table
; ---------------------------------------------------------------------------------------------------------------------

;; Gets the table a segment of memory: gives BASIC's free memory to SOS but for <TABLE_PAGES_STEP> pages, and asks for
;; <TABLE_PAGES_STEP> pages less than the largest block there is.
;; Out: TableStart = the segment, TableEnd = its last page, TableBank = its X-byte
;; Uses: A, X, Y
;; Errors: <ERROR_OUT_OF_MEMORY> = no block of <TABLE_PAGES_STEP> pages; and SOS's
;; Also: FINDTAB (BBINV)
.proc MakeTable
    lda #0
    ldx #ROUTINE_GIVE_MEMORY
    stx ModuleRoutineNumber
    jsr ModuleCallJump
    lda #TABLE_PAGES_STEP                   ; and takes some back, for its strings
    ldx #ROUTINE_TAKE_MEMORY
    stx ModuleRoutineNumber
    jsr ModuleCallJump
    lda #$FF                                ; more than there is, so SOS tells the most it has
    sta PageCount
    sta PageCount+1

    ;; Asks for the pages.
    Find:
    brk
    .byte SOS_FIND_SEGMENT
    .word FindList
    beq Found
    cmp #SOS_ERROR_SEGMENT_DENIED
    bne ToError
    lda PageCount                           ; fewer
    sec
    sbc #TABLE_PAGES_STEP
    sta PageCount
    bcs Find
    dec PageCount+1
    bpl Find
    jmp OutOfMemory

    ;; Ends the statement with SOS's error.
    ToError:
    jmp EndWithSosError

    ;; Makes pointers of the segment's first and last pages.
    Found:
    sta TableStart
    sta TableEnd
    lda FirstPage
    ora #X_BYTE_ON
    sta TableBank
    tay
    lda FirstPage+1
    sec
    sbc #>WINDOW_START
    jsr NormalizePage
    sta TableStart+1
    sty TableStartXByte
    lda LastPage
    ora #X_BYTE_ON
    tay
    lda LastPage+1
    sec
    sbc #>WINDOW_START
    jsr NormalizePage
    sta TableEnd+1
    sty TableEndXByte
    rts

    ;; `FIND_SEG`'s parameters: how to look, what to call it, how many pages, its first and last banks and pages, and
    ;; its number.
    FindList:
    .byte 6, SEARCH_ANYWHERE, TABLE_SEGMENT_ID

    ;; The pages in <FindList>.
    PageCount:
    .res 2

    ;; The first bank and page in <FindList>.
    FirstPage:
    .res 2

    ;; The last bank and page in <FindList>.
    LastPage:
    .res 2

    ;; The segment's number in <FindList>.
    SegmentNumber:
    .res 1
.endproc

;; Keeps a pointer's page in the range BASIC's pointers have, going to the pair of banks before or after.
;; In: A = the page, less the window's, Y = the X-byte, carry = clear when the page was below the window
;; Out: A = the page, Y = the X-byte, carry = set
;; Entry: Return = returns at once
.proc NormalizePage
    bcs CheckLow
    dey
    dey

    ;; Checks for a page too low.
    CheckLow:
    cmp #POINTER_PAGE_FIRST
    bcs CheckHigh
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    dey

    ;; Checks for a page too high.
    CheckHigh:
    cmp #POINTER_PAGE_LIMIT
    bcc Done
    sbc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    iny

    ;; Sets the carry.
    Done:
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Gives the table's segment back to SOS, and has BASIC take back its memory.
;; Uses: A, X, Y
;; Errors: SOS's
;; Also: RELTAB (BBINV)
.proc ReleaseTable
    lda TableBank
    beq NormalizePage::Return               ; there is no segment
    lda MakeTable::SegmentNumber
    sta ReleaseNumber
    brk
    .byte SOS_RELEASE_SEGMENT
    .word ReleaseList
    beq TakeBack
    jmp EndWithSosError

    ;; Has BASIC take what SOS has, as A is 0.
    TakeBack:
    ldx #ROUTINE_TAKE_MEMORY
    stx ModuleRoutineNumber
    jmp ModuleCallJump

    ;; `RELEASE_SEG`'s parameters: the segment.
    ReleaseList:
    .byte 1

    ;; The segment's number in <ReleaseList>.
    ReleaseNumber:
    .res 1
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Files
; ---------------------------------------------------------------------------------------------------------------------

;; Opens a program to read.
;; In: X = the pointer to the string with its name
;; See: <OpenFile>
;; Also: OPENBI (BBINV)
.proc OpenProgram
    lda #FILE_TYPE_BASIC_PROGRAM
    .byte $2C                               ; BIT absolute skips CreateProgram's LDA
.endproc

;; Opens a program file to write, making it when it isn't there.
;; In: X = the pointer to the string with its name
;; See: <OpenFile>
;; Also: OPENBO (BBINV)
.proc CreateProgram
    lda #TO_WRITE|FILE_TYPE_BASIC_PROGRAM
    .byte $2C                               ; BIT absolute skips CreateText's LDA
.endproc

;; Opens a text file or a device to write, making the file when it isn't there.
;; In: X = the pointer to the string with its name
;; See: <OpenFile>
;; Also: OPENTO (BBINV)
.proc CreateText
    lda #TO_WRITE|FILE_TYPE_TEXT
    ; Falls into OpenFile.
.endproc

;; Opens a file of a type, or, for a name with no characters, takes the program in memory.
;;
;; A file that is there is written over from its start, and keeps what is past the new end.
;; In: A = the type, with <TO_WRITE> to write, X = the pointer to the string with its name
;; Out: InputReference = the file, 0 for the program in memory, InputMark = where to start, OutputReference = the file
;;   when it is to write, LineFeed = a line feed for a character device
;; Uses: A, X, Y, InputLine
;; Errors: <ERROR_TYPE_MISMATCH> = a file of another type, or no name for one that must have it; <ERROR_DUPLICATE_FILE>
;;   = the program in memory named twice; and SOS's
.proc OpenFile
    sta FileTypeWanted
    lda 0,X
    sta Pointer1
    lda 1,X
    sta Pointer1+1
    lda X_BYTE_OFFSET,X
    sta Pointer1XByte
    lda #ROUTINE_FIND_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    sta InputLine
    tay
    bne CopyName
    jmp UseMemory

    ;; Copies the name.
    CopyName:
    dey

    ;; Copies a character.
    CopyCharacter:
    lda (Pointer1),Y
    sta InputLine+1,Y
    dey
    bpl CopyCharacter

    ;; Opens the file.
    Open:
    brk
    .byte SOS_OPEN
    .word OpenList
    beq Opened
    cmp #SOS_ERROR_FILE_NOT_FOUND
    bne CheckMemory                         ; perhaps no memory for its buffer
    ldx FileTypeWanted
    bpl ToError                             ; a file to read must be there
    txa
    and #TO_WRITE-1
    sta CreateType
    brk
    .byte SOS_CREATE
    .word CreateList
    bne ToError
    beq Open                                ; open it now

    ;; Gives SOS memory for the buffer, when that is what it lacked.
    CheckMemory:
    cmp #SOS_ERROR_OUT_OF_MEMORY
    beq GiveMemory

    ;; Ends the statement with SOS's error.
    ToError:
    jmp EndWithSosError

    ;; Has BASIC give SOS some memory.
    GiveMemory:
    lda #FILE_BUFFER_PAGES
    ldx #ROUTINE_GIVE_MEMORY
    stx ModuleRoutineNumber
    jsr ModuleCallJump
    jmp Open

    ;; Asks what the file is.
    Opened:
    sta InputMark
    sta InputMark+1
    sta InputMarkXByte
    lda OpenReference
    sta InputReference
    brk
    .byte SOS_GET_FILE_INFO
    .word InformationList
    beq CheckType
    cmp #SOS_ERROR_NOT_BLOCK_DEVICE
    bne ToInformationError
    lda #CHARACTER_LINE_FEED
    sta LineFeed
    lda #FILE_TYPE_TEXT                     ; a device counts as a text file
    sta InformationType
    bne CheckType

    ;; Ends the statement with SOS's error.
    ToInformationError:
    jmp EndWithSosError

    ;; Compares the types.
    CheckType:
    lda FileTypeWanted
    and #TO_WRITE-1
    cmp InformationType
    beq TypeMatches

    ;; Ends the statement with a type error.
    ToTypeError:
    ldx #ERROR_TYPE_MISMATCH
    jmp EndWithError

    ;; Starts a program after the file's first two bytes.
    TypeMatches:
    cmp #FILE_TYPE_BASIC_PROGRAM
    bne CheckOutput
    lda #FILE_HEADER_SIZE
    ldy #InputMark
    sta InputMark
    lda InputReference
    jsr SetMark

    ;; Keeps the output's reference number.
    CheckOutput:
    lda FileTypeWanted
    bpl Done
    lda InputReference
    sta OutputReference

    ;; Returns.
    Done:
    rts

    ;; Takes the program in memory, once.
    UseMemory:
    sta InputReference
    lda FileTypeWanted
    cmp #FILE_TYPE_BASIC_PROGRAM
    bne ToTypeError
    lda ProgramStart
    sta InputMark
    lda ProgramStart+1
    sta InputMark+1
    lda ProgramStartXByte
    sta InputMarkXByte
    lda MemoryNamed
    bne ToDuplicateError
    lda #$80
    sta MemoryNamed
    rts

    ;; Ends the statement with an error: the program in memory named twice.
    ToDuplicateError:
    ldx #ERROR_DUPLICATE_FILE
    jmp EndWithError

    ;; `OPEN`'s parameters: the name, the reference number SOS gives, and no more.
    OpenList:
    .byte 4
    .word InputLine

    ;; The reference number in <OpenList>.
    OpenReference:
    .byte 0
    .word OpenReference
    .byte 0

    ;; `CREATE`'s parameters: the name, and 8 bytes at <CreateType>.
    CreateList:
    .byte 3
    .word InputLine
    .word CreateType
    .byte 8

    ;; The new file's type, then an auxiliary type of 512, a seedling's storage, and an end of file at 2.
    CreateType:
    .byte 0
    .word 512
    .byte 1
    .word 2, 0

    ;; `GET_FILE_INFO`'s parameters: the name, and 2 bytes at <InformationAccess>.
    InformationList:
    .byte 3
    .word InputLine
    .word InformationAccess
    .byte 2

    ;; The file's access, which nothing reads.
    InformationAccess:
    .byte 0

    ;; The file's type.
    InformationType:
    .byte 0
.endproc

;; `MERGE`'s and `APPEND`'s work: opens the two programs and the output, and joins them.
;; In: ReferencePointersXByte = the banks of the variables; their addresses are on the stack, above the return address
;; Errors: <OpenFile>'s and <MergePrograms>'s
;; Entry: InOrder = for `APPEND`, whose programs must not mix
;; Also: GOMESH (BBINV)
.proc MergeFiles
    lda #0
    .byte $2C                               ; BIT absolute skips InOrder's LDA

    ;; Joins the programs end to end.
    InOrder:
    lda #MODE_STRICT
    sta ProcedureMode
    pla
    tax
    pla
    tay
    pla                                     ; the three addresses, which BASIC has in ReferencePointers too
    pla
    pla
    pla
    pla
    pla
    tya
    pha
    txa
    pha
    jsr StartFiles
    ldx #ReferencePointers+2                ; the second program first
    jsr OpenProgram
    lda InputReference
    sta SecondReference
    lda InputMark
    sta SecondMark
    lda InputMark+1
    sta SecondMark+1
    lda InputMarkXByte
    sta SecondMarkXByte
    ldx #ReferencePointers+4                ; the output
    jsr CreateProgram
    ldx #ReferencePointers                  ; the first program
    jsr OpenProgram
    jsr MergePrograms
    jsr WriteLength
    ; Falls into CloseFiles.
.endproc

;; Closes the module's files, and puts SOS's level back.
;; Uses: A
;; Also: CLSALL (BBINV)
.proc CloseFiles
    brk
    .byte SOS_CLOSE
    .word CloseList
    jsr GetLevel
    dec Level
    jmp SetLevel
.endproc

;; Reads SOS's file level into <LevelList>.
;; Uses: A
.proc GetLevel
    brk
    .byte SOS_GET_LEVEL
    .word LevelList
    rts
.endproc

;; Sets SOS's file level from <LevelList>.
;; Uses: A
.proc SetLevel
    brk
    .byte SOS_SET_LEVEL
    .word LevelList
    rts
.endproc

;; Forgets the last call's files and table, and raises SOS's file level, so <CloseFiles> closes only the module's files.
;; Uses: A
;; Also: OPENLEV (BBINV)
.proc StartFiles
    lda #0
    sta TableBank
    sta MemoryNamed
    sta LineFeed
    jsr GetLevel
    inc Level
    jmp SetLevel
.endproc

;; `CLOSE`'s parameters: every file of the level or above.
CloseList:
    .byte 1, 0

;; `GET_LEVEL`'s and `SET_LEVEL`'s parameters: the level.
LevelList:
    .byte 1

;; The level in <LevelList>.
Level:
    .byte 0

;; Writes where the output program ends in the file's first two bytes. BASIC 1.0, 1.1 and 1.2 have the program's
;; length there, 2 less, and later versions 0.
;; In: OutputPointer = <OutputLine>
;; Uses: A, Y, Pointer1
;; Errors: SOS's
;; Also: CLSOUT (BBINV)
.proc WriteLength
    lda OutputReference
    sta GetMarkReference
    sta InputReference
    brk
    .byte SOS_GET_MARK
    .word GetMarkList
    sta Pointer1                            ; A is 0: the file's start
    sta Pointer1+1
    sta Pointer1XByte
    ldy #Pointer1
    lda InputReference
    jsr SetMark
    lda #FILE_HEADER_SIZE
    sta ByteCount
    lda GetMarkPlace
    sta OutputLine
    lda GetMarkPlace+1
    sta OutputLine+1
    jmp WriteBytes

    ;; `GET_MARK`'s parameters: the file, and the place it gives, 4 bytes.
    GetMarkList:
    .byte 2

    ;; The file in <GetMarkList>.
    GetMarkReference:
    .res 1

    ;; The place in <GetMarkList>: the end of what was written.
    GetMarkPlace:
    .res 4
    EndProcedure 383
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; The other procedures
; ---------------------------------------------------------------------------------------------------------------------

;; `PERFORM RESEQNCE(@IN$,@OUT$,%BEGIN,%END,%START,%INC)`: renumbers a program's lines, which can move them.
;; In: ReferencePointersXByte = the banks of the variables; the arguments are on the stack
;; Errors: <RenumberLines>'s
;; Also: RESEQNCE (BBINV)
.proc Resequence
    lda #0
    jmp RenumberLines::InMode
    EndProcedure 1
.endproc

;; `PERFORM RENUM(@IN$,@OUT$,%BEGIN,%END,%START,%INC)`: renumbers a program's lines, which must stay in their order.
;; In: ReferencePointersXByte = the banks of the variables; the arguments are on the stack
;; Errors: <OpenFile>'s, <MakeTable>'s and <Renumber>'s
;; Also: RENUM (BBINV)
.proc RenumberLines
    lda #MODE_STRICT

    ;; Renumbers in mode A, <MODE_STRICT> or 0.
    ;; Also: RENUMEN (BBINV)
    InMode:
    sta ProcedureMode
    pla
    tax
    pla
    tay
    pla
    sta Increment
    pla
    sta Increment+1
    pla
    sta NextNumber
    pla
    sta NextNumber+1
    pla
    sta LastNumber
    pla
    sta LastNumber+1
    pla
    sta FirstNumber
    pla
    sta FirstNumber+1
    pla                                     ; the two addresses, which BASIC has in ReferencePointers too
    pla
    pla
    pla
    tya
    pha
    txa
    pha
    jsr StartFiles
    ldx #ReferencePointers+2
    jsr CreateProgram
    ldx #ReferencePointers
    jsr OpenProgram
    jsr PointAtOutput
    jsr MakeTable
    jsr Renumber
    jsr WriteLength
    jsr ReleaseTable
    jmp CloseFiles
    EndProcedure 18
.endproc

;; `PERFORM XLIST(@IN$,@OUT$)`: lists every line of a program, with the lines that refer to it.
;; In: ReferencePointersXByte = the banks of the variables; their addresses are on the stack
;; Errors: <OpenFile>'s, <MakeTable>'s and <ListReferences>'s
;; Also: XLIST (BBINV)
.proc ListLines
    lda #MODE_STRICT

    ;; Lists in mode A, <MODE_STRICT> or 0.
    ;; Also: XLISTER (BBINV)
    InMode:
    sta ProcedureMode
    pla
    tax
    pla
    tay
    pla                                     ; the two addresses, which BASIC has in ReferencePointers too
    pla
    pla
    pla
    tya
    pha
    txa
    pha
    jsr StartFiles
    ldx #ReferencePointers+2
    ldy #4                                  ; <CreateText> doesn't use it
    jsr CreateText
    ldx #ReferencePointers
    jsr OpenProgram
    jsr PointAtOutput
    jsr MakeTable
    jsr ListReferences
    jsr ReleaseTable
    jmp CloseFiles
    EndProcedure 9
.endproc

;; `PERFORM XREF(@IN$,@OUT$)`: lists the lines of a program that others refer to, with the lines that do.
;; In: ReferencePointersXByte = the banks of the variables; their addresses are on the stack
;; Errors: <ListLines>'s
;; Also: XREF (BBINV)
.proc ListReferredLines
    lda #0
    jmp ListLines::InMode
    EndProcedure 1
.endproc

;; `PERFORM MERGE(@FIRST$,@SECOND$,@OUT$)`: puts the lines of two programs together in the order of their numbers.
;; In: ReferencePointersXByte = the banks of the variables; their addresses are on the stack
;; Errors: <MergeFiles>'s
;; Also: MERGE (BBINV)
.proc Merge
    jmp MergeFiles
    EndProcedure 1
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry Merge
    ProcedureEntry ListReferredLines
    ProcedureEntry ListLines
    ProcedureEntry RenumberLines
    ProcedureEntry Resequence
    ProcedureEntry Append
    EndDictionary 6

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "APPEND  ", 1, 3
    ProcedureRecord "RESEQNCE", 2, 6
    ProcedureRecord "RENUM   ", 3, 6
    ProcedureRecord "XLIST   ", 4, 2
    ProcedureRecord "XREF    ", 5, 2
    ProcedureRecord "MERGE   ", 6, 3
