; retrocore: style=strict
; `TYP`, `REC`, `CLOSE`, `PDL` and `BUTTON`, and the routines files share.

; ---------------------------------------------------------------------------------------------------------------------
; `TYP` and `REC`
; ---------------------------------------------------------------------------------------------------------------------

; Functions: `TYP` and `REC`.
.scope Functions continued

;; The `TYP` function: what the next item read from a file will be.
;;
;; It returns 0 for a file of unknown type and 8 for a text file. For a data file it looks at the next item's
;; descriptor in the record buffer, reading on through records that are used up, and returns
;; <Files::DescriptorTypNumbers>'s value for it: 1 a real, 2 an integer, 3 a long integer, 4 a string, or 5 at the
;; end of the data.
;;
;; 1.0 reads on only when the record has no room for an end-of-record mark.
;; In: Fac = the file number
;; See: <Rec>, <Files::DescriptorType>, <Files::PrepareDataFile>
;; Also: TYP (BB13)
.proc Typ
    jsr ConvertToByte
    jsr Files::TakeFileNumber::FromNumber
    beq Files::NotOpenError
    sec                                     ; this is a read, so the file must not grow
    ror FileAccessMode
    lda FileControlBlocks+FileControlBlock::TYPE_AND_ACCESS,Y
    and #Files::TYPE_MASK
    eor #FILE_TYPE_UNKNOWN
    beq ReturnByteValue                     ; unknown: 0
    eor #FILE_TYPE_UNKNOWN
    tay
    lda #Files::TYP_TEXT
    cpy #FILE_TYPE_TEXT
    beq ReturnByteValue
    jsr Files::PrepareDataFile

    ;; Looks at the next item's descriptor, reading on past the end of a record that held items.
    ;; Also: TYP1 (BB13)
    NextItem:
    jsr Files::PointAtItem
    .if VERSION = 100
    jsr Files::EndMarkFits
    bcs *+5
    jsr Files::NextRecord                   ; no room even for an end mark: the next record
    ldy #0
    lda (DataBufferPointer),Y               ; the next item's descriptor
    .else
    lda (DataBufferPointer),Y               ; the next item's descriptor
    bne Classify
    ldy FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::BUFFER_OFFSET,Y ; the end of the record: was anything read from it?
    ora FileControlBlocks+FileControlBlock::BUFFER_OFFSET+1,Y
    beq Classify                            ; no, so this is the end of the data
    jsr Files::NextRecord
    jmp NextItem
    .endif

    ;; Gives the descriptor's `TYP` number.
    ;; Also: TYP2 (BB13)
    Classify:
    jsr Files::DescriptorType
    lda a:Files::DescriptorTypNumbers,Y
    ; Falls into ReturnByteValue.
.endproc

;; Returns A as `TYP`'s or another function's value.
;; In: A = the value (0-255)
;; See: <ReturnByte>
;; Also: RTNVAL (BB13)
.proc ReturnByteValue
    tay
    jmp ReturnByte
.endproc

;; The `REC` function: the number of the record a file is at.
;;
;; For a text file, other than a catalog, the number is worked out from the file's mark first
;; (<Files::RecordFromMark>).
;; In: Fac = the file number
;; See: <Typ>, <Files::RecordFromMark>
;; Also: REC (BB13)
.proc Rec
    jsr ConvertToByte
    jsr Files::TakeFileNumber::FromNumber
    beq Files::NotOpenError
    lda FileControlBlocks+FileControlBlock::TYPE_AND_ACCESS,Y
    and #Files::TYPE_MASK
    cmp #FILE_TYPE_TEXT
    bne ReturnRecord
    lda FileControlBlocks+FileControlBlock::SEGMENT,Y
    beq ReturnRecord                        ; a catalog keeps its own count
    jsr Files::RecordFromMark

    ;; Returns the record number in the file's control block as `REC`'s value.
    ;; In: Y = the file's control block index
    ;; Also: GTREC (BB13)
    ReturnRecord:
    lda FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,Y
    pha
    lda FileControlBlocks+FileControlBlock::RECORD_NUMBER,Y
    tay
    pla
    jmp ReturnSignedWord
.endproc

.endscope

; Files: a file that isn't open, and a record number from a position.
.scope Files continued

;; Ends the statement with SOS's file-not-open error.
;; See: <SOS_ERROR_BAD_REFERENCE_NUMBER>
;; Also: NOTOPN (BB13)
.proc NotOpenError
    lda #SOS_ERROR_BAD_REFERENCE_NUMBER
    jmp ReportSosError
.endproc

;; Sets a file's record number from its mark: the mark (from `GET_MARK`) divided by <Divisor>.
;;
;; Nothing here sets <Divisor>; it holds the record length of whichever file was last positioned (<RecordPosition>) or
;; opened.
;; In: FileControlBlockIndex = the file's control block index
;; Out: the file's record number in its control block, Remainder = the offset in that record, Y =
;;   <FileControlBlockIndex>
;; Uses: A, X, Dividend, Quotient
;; See: <RecordFromEnd>, <Divide>
;; Also: GETRN (BB13)
.proc RecordFromMark
    ldy FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::REFERENCE_NUMBER,Y
    sta SosCalls::Reference
    ldy #SosCalls::CALL_GET_MARK
    jsr SosCalls::MakeFileCall
    ldy #POSITION_SIZE                      ; the mark is the dividend

    ;; Copies the mark's bytes.
    ;; Also: GTRN0 (BB13)
    CopyMark:
    lda SosCalls::Mark-1,Y
    sta Dividend-1,Y
    dey
    bne CopyMark
    beq RecordFromEnd::DivideByLength
.endproc

;; Sets a file's record number from its end of file, as <RecordFromMark> does from the mark: the end of file in
;; <SosCalls::FileEnd> divided by <Divisor>.
;; In: FileControlBlockIndex = the file's control block index, SosCalls::FileEnd = the end of file, Divisor = the record
;;   length
;; Out: the file's record number in its control block, Remainder = the bytes in its last record, Y =
;;   <FileControlBlockIndex>
;; Uses: A, X, Dividend, Quotient
;; Entry:
;;   DivideByLength = divides the position already in <Dividend>; <RecordFromMark> branches here
;; See: <Statements::Open>
;; Also: GETRN1 (BB13)
.proc RecordFromEnd
    ldy #POSITION_SIZE

    ;; Copies the end of file's bytes.
    ;; Also: GTRN2 (BB13)
    CopyEnd:
    lda SosCalls::FileEnd-1,Y
    sta Dividend-1,Y
    dey
    bne CopyEnd

    ;; Divides the position by the record length into the record number.
    ;; Also: GTRN3 (BB13)
    DivideByLength:
    jsr Divide
    ldy FileControlBlockIndex
    lda Quotient
    sta FileControlBlocks+FileControlBlock::RECORD_NUMBER,Y
    lda Quotient+1
    sta FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,Y
    rts
.endproc

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; CLOSE
; ---------------------------------------------------------------------------------------------------------------------

; Statements: CLOSE.
.scope Statements continued

;; The `CLOSE` statement: closes the file given, or with no file number every file.
;;
;; A record waiting to be written is written first. If that fails, the file is still closed and the error ends the
;; statement afterwards.
;;
;; 1.0 ends the statement at once when the write fails, and the file stays open.
;; In: zero = set when the statement ends after `CLOSE`
;; See: <Files::CloseFile>, <Files::CloseAll>
;; Also: DCLOSE (BB13)
.proc Close
    beq Files::CloseAll
    jsr Files::TakeFileNumber
    .if VERSION = 100
    jmp Files::CloseFile
    .else
    lda #0
    sta SubscriptMode                       ; no write error yet
    jsr Files::CloseFile

    ;; Ends the statement with the write error <Files::CloseFile> kept in <SubscriptMode>, if there was one, and clears
    ;; it.
    ;; Also: CLSDONE (BB13)
    Finish:
    ldx #0
    lda SubscriptMode
    stx SubscriptMode
    beq Return
    jmp ReportSosError
    Return:
    rts
    .endif
.endproc

.endscope

; Files: closing files.
.scope Files continued

;; Closes every open file, 10 down to 1, then ends the statement with a write error if closing one gave one. 1.0
;; stops at the first write error, with that file and the ones before it open.
;; See: <CloseFile>
;; Also: CLSALL (BB13)
.proc CloseAll
    .if VERSION >= 110
    lda #0
    sta SubscriptMode
    .endif
    lda #FILE_COUNT-1                       ; file 10's index

    ;; Closes the file whose number less one is in A, if it is open.
    ;; Also: CLSA1 (BB13)
    NextFile:
    pha
    tax
    jsr TakeFileNumber::FromIndex
    beq Skip                                ; not open
    jsr CloseFile

    ;; Steps to the file before.
    ;; Also: CLSAL2 (BB13)
    Skip:
    pla
    sec
    sbc #1
    bpl NextFile
    .if VERSION = 100
    rts
    .else
    jmp Statements::Close::Finish
    .endif
.endproc

;; Closes one file: writes its record if it was changed, frees its buffer, clears its control block and closes it.
;;
;; Closing the `OUTPUT#` file sends output back to the console. A write error is kept in <SubscriptMode> for
;; `Statements::Close::Finish`; a file that isn't open ends the statement with an error.
;;
;; In 1.0, output still goes to an `OUTPUT#` file after it is closed, and a write error ends the statement with the file
;; open.
;; In: X = the file number less one, Y and FileControlBlockIndex = the file's control block index
;; See: <CloseControlBlock>, <WriteRecord>
;; Also: CLOSEM (BB13)
.proc CloseFile
    .if VERSION >= 110
    cpx OutputFileNumber+1
    bne WriteBack
    lda #FILE_CONSOLE                       ; this is the `OUTPUT#` file: back to the console
    sta OutputFileNumber+1
    sta OutputFileNumber
    .endif

    ;; Writes the record back, keeping a write error, then frees the buffer.
    ;; Also: DNTCLS (BB13)
    WriteBack:
    sty SavedY
    jsr WriteRecord
    .if VERSION >= 110
    beq Written
    sta SubscriptMode                       ; the write failed
    Written:
    .endif
    ldy SavedY
    lda FileControlBlocks+FileControlBlock::REFERENCE_NUMBER,Y
    .if VERSION = 100
    beq NotOpenError
    .else
    bne IsOpen
    jmp NotOpenError
    IsOpen:
    .endif
    lda FileControlBlocks+FileControlBlock::SEGMENT,Y
    beq CloseControlBlock                   ; a catalog has no buffer
    cmp #TEXT_SEGMENT
    beq CloseControlBlock                   ; nor does a text file
    sta SosCalls::ReleasedSegment
    ldy #SosCalls::CALL_RELEASE_SEG
    jsr SosCalls::MakeFileCall
    ldy SavedY
    lda #0
    sta FileControlBlocks+FileControlBlock::SEGMENT,Y
    ; Falls into CloseControlBlock.
.endproc

;; Closes a file in SOS and clears its control block.
;; In: Y = the file's control block index
;; See: <CloseSosFile>
;; Also: CLOSEM2 (BB13)
.proc CloseControlBlock
    lda FileControlBlocks+FileControlBlock::REFERENCE_NUMBER,Y
    sta SosCalls::Reference
    .if VERSION = 100
    sty SavedY
    jsr CloseSosFile
    .endif
    ldx #FILE_CONTROL_BLOCK_SIZE
    .if VERSION = 100
    ldy SavedY
    .endif
    lda #0

    ;; Clears the control block's next byte.
    ;; Also: CLS3 (BB13)
    Clear:
    sta FileControlBlocks,Y
    iny
    dex
    bne Clear
    .if VERSION = 100
    rts
    .endif
    ; In later versions, falls into CloseSosFile.
.endproc

;; Closes the file whose reference number is in <SosCalls::Reference>, ending the statement if `CLOSE` fails.
;; See: <SosCalls::MakeFileCall>
;; Also: CLSEND (BB13)
.proc CloseSosFile
    ldy #SosCalls::CALL_CLOSE
    jmp SosCalls::MakeFileCall
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Finding files
; ---------------------------------------------------------------------------------------------------------------------

;; Takes a file number, `#` and an expression, from the statement and finds its control block.
;;
;; The number must be 1 to 10, or the statement ends with an illegal quantity error.
;; Out: X = the file number less one, Y = the control block index, also in <FileControlBlockIndex>, A = the file's
;;   reference number, also in <SosCalls::Reference>, zero = set when the file is not open
;; Uses: CurrentFileNumber, ForVariableType
;; Entry:
;;   FromNumber = takes the file number in X
;;   FromIndex = takes the file number less one in X
;; See: <FileControlBlocks>, <TakeFileAndRecord>
;; Also: GTFLNO (BB13)
.proc TakeFileNumber
    jsr CheckNumberSign
    jsr EvaluateByte

    ;; Takes the file number in X.
    ;; Also: GTFLNO0 (BB13)
    FromNumber:
    dex

    ;; Takes the file number less one in X.
    ;; Also: GTFLNO1 (BB13)
    FromIndex:
    txa
    bmi ToIllegalQuantityError
    cpx #FILE_COUNT
    bcs ToIllegalQuantityError
    stx CurrentFileNumber
    ldy #FILE_CONTROL_BLOCK_SIZE-1          ; the index is the number times FILE_CONTROL_BLOCK_SIZE
    sta ForVariableType

    ;; Adds the number in once for each byte of a control block.
    ;; Also: FCBMUL (BB13)
    Multiply:
    adc ForVariableType
    dey
    bne Multiply
    tay
    sty FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::REFERENCE_NUMBER,Y
    sta SosCalls::Reference
    rts
.endproc

;; Ends the statement with an illegal quantity error.
;; See: <IllegalQuantityError>
;; Also: BADBOY1 (BB13)
.proc ToIllegalQuantityError
    jmp IllegalQuantityError
.endproc

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; The joystick
; ---------------------------------------------------------------------------------------------------------------------

; Functions: `PDL` and `BUTTON`.
.scope Functions continued

;; How many paddles `PDL` reads, and how many buttons `BUTTON` reads: 0 to 3.
JOYSTICK_INPUTS = 4

;; The index of the X axis in the `JOYSTICK` call's result, after the two switches; the Y axis follows it.
JOYSTICK_AXES = 2

;; The `PDL` function: reads an axis of a joystick, 0-255, with SOS's `JOYSTICK` call.
;;
;; `PDL(0)` and `PDL(1)` read the X and Y axes with the mode's port bit clear (port B), `PDL(2)` and `PDL(3)` with it
;; set (port A): the modes 1, 2, 5 and 6.
;; In: Fac = the paddle number, 0-3
;; See: <ReadJoystick>
;; Also: PDLHNDL (BB13)
.proc Pdl
    jsr ConvertToByte
    cpx #JOYSTICK_INPUTS
    bcs Files::ToIllegalQuantityError
    txa
    pha
    eor #1                                  ; carry = 1 for X (an even number), 0 for Y
    lsr
    pla
    rol                                     ; the mode: twice the number, plus that bit
    sta SosCalls::JoystickMode
    txa
    and #1                                  ; the result's index: 2 for X, 3 for Y (1.0 adds the 2 later)
    .if VERSION >= 110
    ora #JOYSTICK_AXES
    .endif
    ; Falls into ReadJoystick.
.endproc

;; Makes the `JOYSTICK` call with the mode in <SosCalls::JoystickMode> and returns one byte of its result as the
;; function's value.
;; In: A = the byte's index in the result: 0-1 the switches, 2-3 the axes (in 1.0, 0-1 the axes)
;; See: <Pdl>
;; Also: READJOY (BB13)
.proc ReadJoystick
    pha
    ldy #SosCalls::CALL_JOYSTICK
    jsr SosCalls::MakeFileCall
    pla
    tax
    .if VERSION = 100
    lda SosCalls::JoystickMode+1+JOYSTICK_AXES,X
    .else
    lda SosCalls::JoystickMode+1,X
    .endif
    tay
    jmp ReturnByte
.endproc

.if VERSION >= 110

;; The `BUTTON` function: reads a joystick's switch, 255 when it is pressed and 0 when not.
;;
;; `BUTTON(0)` and `BUTTON(1)` read the two switches with the mode's port bit clear (port B), `BUTTON(2)` and
;; `BUTTON(3)` with it set (port A).
;; In: Fac = the button number, 0-3
;; See: <Pdl>, <ReadJoystick>
;; Also: BUTTON (BB13)
.proc Button
    jsr ConvertToByte
    cpx #JOYSTICK_INPUTS
    bcs Files::ToIllegalQuantityError
    txa
    and #$FE
    asl                                     ; the mode: 0 or 4, the port bit alone
    sta SosCalls::JoystickMode
    txa
    and #01                                 ; the result's index: the switch
    jmp ReadJoystick
.endproc
.endif

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; File names
; ---------------------------------------------------------------------------------------------------------------------

; Files: file names, and moving to a record.
.scope Files continued

;; Takes a file name from the statement into <NameBuffer>, with its length first as SOS wants it, and points
;; <SosCalls::Pathname> at it.
;;
;; In a program, and in immediate mode when the name starts with a quote or a token, the name is a string expression
;; (<TakeNameExpression>). Otherwise, in immediate mode, it is the text up to the next colon, comma, space or end of
;; line, as typed. Nothing checks the name fits <NameBuffer>.
;; In: X = where the name's length goes in <NameBuffer>, for AtIndex; from the top, the name goes first
;; Out: X = the index of the name's last character in <NameBuffer>, one more for a name as typed
;; Uses: Y, AssignedVariable
;; Entry:
;;   AtIndex = takes the name's place in X, for a second name
;; See: <Statements::Rename>, <OpenNamed>
;; Also: GETNAME (BB13)
.proc TakeName

    ldx #0

    ;; Takes the name's place in X.
    ;; Also: GETNAM2 (BB13)
    AtIndex:
    ldy CurrentLine+1
    stx AssignedVariable                    ; where the length goes
    iny
    bne TakeNameExpression                  ; a program is running
    jsr GetCurrentCharacter
    cmp #FIRST_TOKEN
    bcs TakeNameExpression                  ; a token
    cmp #'"'
    beq TakeNameExpression                  ; a quote
    dey                                     ; Y = $FF, X = the length's place

    ;; Copies the name's next character as typed.
    ;; Also: GTNM (BB13)
    NextCharacter:
    iny
    inx
    lda (TextPointer),Y
    sta NameBuffer,X
    beq EndOfName
    cmp #':'                                ; a colon,
    beq EndOfName
    cmp #' '                                ; a space
    beq EndOfName
    cmp #','                                ; or a comma ends it
    bne NextCharacter

    ;; Steps the text pointer over a name taken as typed.
    ;; In: Y = the name's length
    ;; Also: GOTNAM (BB13)
    EndOfName:
    tya
    pha
    jsr AdvanceTextPointer
    pla
    ; Falls into SetNameLength.
.endproc

;; Puts the name's length before it in <NameBuffer>, at the place in <AssignedVariable>, and points <SosCalls::Pathname>
;; at it.
;; In: A = the length
;; Out: A = the next character of the statement, from <GetCurrentCharacter>
;; Entry:
;;   AtY = takes the place in Y; <Statements::Catalog> enters here for the prefix
;; Also: GOTN2 (BB13)
.proc SetNameLength
    ldy AssignedVariable

    ;; Takes the place in Y.
    ;; Also: GOTN22 (BB13)
    AtY:
    sta NameBuffer,Y
    clc
    tya
    adc #<(NameBuffer)
    sta SosCalls::Pathname
    lda #0
    adc #>(NameBuffer)
    sta SosCalls::Pathname+1
    jmp GetCurrentCharacter
.endproc

;; Takes the name as a string expression and copies it into <NameBuffer>, freeing the string if it was a temporary one.
;;
;; 1.0 copies 256 characters for an empty string, over what follows <NameBuffer>.
;; In: AssignedVariable = where the length goes
;; Out: X = the index of the name's last character in <NameBuffer>
;; Entry:
;;   Return = returns; <TakeFileAndRecord> branches here
;; Also: DFRD (BB13)
.proc TakeNameExpression
    ldy #VALUE_TYPE_STRING                  ; a string is wanted
    sty ValueType
    jsr EvaluateExpression
    jsr Strings::FindFacString              ; A = its length, Pointer1 = its address
    ldx AssignedVariable
    pha
    jsr SetNameLength
    pla
    sta AssignedVariable                    ; now the count to copy
    .if VERSION >= 110
    beq Copied
    .endif
    ldy #$FF

    ;; Copies the string's next character.
    ;; Also: DFRD2 (BB13)
    CopyCharacter:
    iny
    inx
    lda (Pointer1),Y
    sta NameBuffer,X
    dec AssignedVariable
    bne CopyCharacter

    ;; Frees the string.
    ;; Also: DFRD3 (BB13)
    Copied:
    stx AssignedVariable
    jsr Strings::FreeFacTemporary
    ldx AssignedVariable

    ;; Returns; <TakeFileAndRecord> branches here.
    ;; Also: RTSQ7 (BB13)
    Return:
    rts
.endproc

; ---------------------------------------------------------------------------------------------------------------------
; Records
; ---------------------------------------------------------------------------------------------------------------------

;; Takes `#n` and, after a comma, a record number from a file statement; with a record number, writes out the record
;; in hand if it was changed and moves the file to the new one (<LoadRecord>).
;;
;; A file that isn't open ends the statement with an error.
;; Out: FileControlBlockIndex = the file's control block index, CurrentFileNumber = the file number less one
;; See: <TakeFileNumber>, <LoadRecord>
;; Also: FILNUM (BB13)
.proc TakeFileAndRecord
    jsr TakeFileNumber
    bne IsOpen
    jmp NotOpenError
    IsOpen:
    jsr GetCurrentCharacter
    cmp #','
    bne TakeNameExpression::Return          ; no record number
    jsr CheckComma
    jsr EvaluateNumber
    jsr FacToNonnegativeInteger
    .if VERSION = 100
    jsr WriteRecord
    .else
    jsr WriteRecordOrFail
    .endif
    ldy FileControlBlockIndex
    lda FacMantissa4
    sta FileControlBlocks+FileControlBlock::RECORD_NUMBER,Y
    lda FacMantissa3
    sta FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,Y
    ; Falls into LoadRecord.
.endproc

;; Moves a file to the record in its control block and, for a data file whose open is complete, reads the record into
;; its buffer.
;;
;; A read that finds the end of the file leaves an empty record: a <DATA_ITEM_END_OF_RECORD> at the buffer's start.
;; In: FileControlBlockIndex = the file's control block index
;; See: <SeekRecord>, <SetRecordTransfer>, <NextRecord>
;; Also: RPOSN (BB13)
.proc LoadRecord
    jsr SeekRecord
    ldy FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::TYPE_AND_ACCESS,Y
    and #TYPE_MASK
    cmp #FILE_TYPE_TEXT
    beq Done                                ; a text file has no record buffer
    jsr SetRecordTransfer
    lda FileControlBlocks+FileControlBlock::FLAGS,Y
    asl
    bmi Done                                ; FLAG_OPENING: read nothing yet
    ldy #SosCalls::CALL_READ
    jsr SosCalls::SetUp
    jsr SosCalls::Call
    beq Done
    cmp #SOS_ERROR_END_OF_FILE
    beq EndOfFile
    jmp ReportSosError

    ;; Leaves an empty record at the end of the file.
    ;; Also: READ25 (BB13)
    EndOfFile:
    jsr PointAtItem
    lda #DATA_ITEM_END_OF_RECORD
    ldy #0
    sta (DataBufferPointer),Y

    ;; Returns.
    ;; Also: RDGE (BB13)
    Done:
    rts
.endproc

;; Ends the statement with a file-not-open error, for <PrepareTextFile>'s branch.
;; See: <NotOpenError>
;; Also: DUMSHIT (BB13)
.proc ToNotOpenError
    jmp NotOpenError
.endproc

.endscope
