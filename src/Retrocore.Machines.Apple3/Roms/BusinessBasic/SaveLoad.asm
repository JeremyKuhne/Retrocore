; retrocore: style=strict
; `SAVE` and `LOAD`.

.scope Files continued

; ---------------------------------------------------------------------------------------------------------------------
; `SAVE` and `LOAD`
;
; A program file (type $09) holds two zero bytes, then the program as it is in memory from ProgramStart up to
; ArraysStart, its banks run together. The length is not stored: `LOAD` takes it from the end of file.
; ---------------------------------------------------------------------------------------------------------------------

;; The two bytes before the program in its file, which `SAVE` writes as zeros (<ProgramLength> clears them) and
;; `LOAD` reads and ignores.
ProgramHeader = UsingDigits

;; The size of <ProgramHeader>.
PROGRAM_HEADER_SIZE = 2

;; Whether <TransferProgram> reads or writes: <TRANSFER_READ> for `LOAD`, 0 for `SAVE`.
TransferDirection = UsingDigits

;; <TransferDirection>'s value to read.
TRANSFER_READ = 1

;; The four-byte count of the program's bytes still to move, low byte first; its top byte is always 0.
LengthLeft = UsingDigits+2

;; The base `SET_MARK` and `SET_EOF` count the displacement forward from the mark with (SOS's `ADJMARK`).
BASE_FORWARD_FROM_MARK = 2

;; The most bytes one `READ` or `WRITE` of the program moves, $7FFF, as four bytes for <SubtractPart>'s 32-bit
;; subtract.
;; See: <TransferProgram>
;; Also: BYTBLOCK (BB13)
ProgramPartSize:
    .dword $7FFF

.endscope

; Statements: `SAVE`.
.scope Statements continued

;; `SAVE`: writes the program to a BASIC program file (type $09), making it if need be; `SAVE name`.
;;
;; The file gets two zero bytes, then the program's bytes from <ProgramStart> up to <ArraysStart>, and its end of file
;; is set at the end of them. The two bytes are where earlier versions of BASIC kept the program's length; this one
;; skips them and takes the length from the end of file, so it loads those files too, but they cannot load its. In 1.3
;; the program's prefix is used for the name (`SETPROG`), and BASIC's own put back after (`SETSOS`).
;; See: <Load>, <Files::ProgramLength>, <Files::TransferProgram>
;; Also: SAVE (BB13)
.proc Save
    .using Files
    lda #0
    sta ProgramLoading
    .if VERSION >= 130
    jsr ProgramPrefix::UseProgram           ; 1.3: use the program's prefix
    .endif
    lda #OPEN_WRITE                         ; to write: OpenNamed makes the file if it is missing
    ldx #FILE_TYPE_BASIC_PROGRAM
    jsr OpenOfType
    jsr ProgramLength
    lda #PROGRAM_HEADER_SIZE                ; write the header's two zero bytes
    sta SosCalls::Request
    lda #0
    sta SosCalls::Request+1
    lda #<(ProgramHeader)
    sta SosCalls::Buffer
    lda #>(ProgramHeader)
    sta SosCalls::Buffer+1
    jsr WriteBlock
    lda ProgramStart                        ; then the program, from ProgramStart
    sta Pointer1
    lda ProgramStart+1
    sta Pointer1+1
    lda ProgramStartXByte
    sta Pointer1XByte
    jsr TransferProgram
    ldy #POSITION_SIZE-1                    ; set the end of file at the mark: 0 forward from it
    lda #0

    ;; Clears the displacement's next byte.
    ;; Also: DSP0LUP (BB13)
    ClearDisplacement:
    sta SosCalls::Displacement,Y
    dey
    bpl ClearDisplacement
    lda #BASE_FORWARD_FROM_MARK
    sta SosCalls::Displacement-1
    ldy #SosCalls::CALL_SET_EOF
    jsr SosCalls::MakeFileCall
    jsr CloseSosFile
    .if VERSION >= 130
    jsr ProgramPrefix::UseSos               ; 1.3: back to BASIC's own prefix
    .endif
    rts
.endproc

.endscope

; Files: opening and loading a program.
.scope Files continued

;; Opens the named file through <OpenNamed>, and closes it with a type mismatch unless its type is the one asked for.
;; In: A = the access: <OPEN_READ> to read, or <OPEN_WRITE> to write, making the file if it is missing; X = the file
;;   type
;; Out: SosCalls::Reference = the file's reference number, SosCalls::FileEnd = its end of file
;; See: <WrongTypeError>
;; Also: OPENIT (BB13)
.proc OpenOfType
    stx ForVariableType
    jsr OpenNamed
    ldx ForVariableType
    cpx SosCalls::FileType
    beq Done
    jmp WrongTypeError
    Done:
    rts
.endproc

;; Opens the named BASIC program for reading and loads it through <LoadProgram>.
;; See: <Statements::Load>
;; Also: DOLOAD (BB13)
.proc OpenAndLoadProgram
    lda #OPEN_READ
    ldx #FILE_TYPE_BASIC_PROGRAM
    jsr OpenOfType
    ; Falls into LoadProgram.
.endproc

;; Loads the program from the open file in <SosCalls::Reference> into memory at <ProgramStart>, setting <ArraysStart> to
;; its end, and closes the file.
;;
;; The two bytes at the start are read and ignored, which saves a `SET_MARK`; the length is the end of file, from the
;; file's information, less 2. A program that would reach <MemoryTop> in the top bank is an out-of-memory error before
;; anything more is read, and the file is left open.
;;
;; <ProgramLengthFromEnd> takes the 2 from the end of file's low byte only, without the borrow, so an end of file
;; whose low byte is 0 or 1 gives a length 256 too long. The read stops at the end of file, but <ArraysStart> lands 256
;; bytes past the program, and those bytes are saved with it next time, which repeats the fault on the next load.
;; See: <TransferProgram>, <Statements::Chain>
;; Also: DOLD2 (BB13)
.proc LoadProgram
    jsr ClearHandlers
    lda #<(ProgramHeader)                   ; read the two bytes at the start
    sta SosCalls::Buffer
    lda #>(ProgramHeader)
    sta SosCalls::Buffer+1
    lda #0
    sta SosCalls::Request+1
    lda #PROGRAM_HEADER_SIZE
    sta SosCalls::Request
    jsr ReadBlock
    jsr ProgramLengthFromEnd                ; the length, into LengthLeft
    ldy ProgramStartXByte                   ; work out the program's end, ArraysStart

    ;; Takes 64K at a time off the length, as a bank and a bank's pages.
    ;; Also: SVLP1 (BB13)
    TakeBanks:
    lda LengthLeft+2                        ; 64K or more?
    beq AddRest
    dec LengthLeft+2                        ; take 64K off: 32K onto the page byte,
    clc
    lda LengthLeft+1
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    sta LengthLeft+1
    iny                                     ; and 32K as a bank
    bcc TakeBanks
    iny                                     ; the page byte overflowed: two banks more
    iny
    bcs TakeBanks

    ;; Adds the rest to <ProgramStart> and checks the end is below <MemoryTop>.
    ;; Also: SVLP2 (BB13)
    AddRest:
    clc                                     ; add what is left to ProgramStart
    lda LengthLeft
    adc ProgramStart
    tax
    lda LengthLeft+1
    adc ProgramStart+1
    jsr Memory::NormalizeAfterAdd           ; keep the page between POINTER_PAGE_FIRST and POINTER_PAGE_LIMIT
    cpy MemoryTopXByte                      ; below the top bank: it fits
    bcc Fits
    bne ToOutOfMemoryError
    cpx MemoryTop                           ; in the top bank: below MemoryTop?
    pha
    sbc MemoryTop+1
    pla
    bcs ToOutOfMemoryError

    ;; Sets <ArraysStart> to the program's end and reads the program.
    ;; Also: SVLDPP (BB13)
    Fits:
    stx ArraysStart
    sta ArraysStart+1
    sty ArraysStartXByte
    jsr ProgramLengthFromEnd                ; the length again, for the read
    lda ProgramStart
    sta Pointer1
    lda ProgramStart+1
    sta Pointer1+1
    lda ProgramStartXByte
    sta Pointer1XByte
    lda #TRANSFER_READ                      ; read, for ReadOrWriteBlock
    sta TransferDirection
    jsr TransferProgram
    jmp CloseSosFile
.endproc

;; Closes the file, then ends the statement with a type mismatch: the file is not of the type asked for, such as a
;; BASIC program.
;; Also: NBP (BB13)
.proc WrongTypeError
    jsr CloseSosFile
    jmp ToTypeMismatchError
.endproc

;; Returns, for <ReadBlock>'s branch.
;; Also: SLRTS (BB13)
.proc TransferDone
    rts
.endproc

;; Ends the statement with an out-of-memory error.
;; Also: OUTOFM (BB13)
.proc ToOutOfMemoryError
    jmp ReportOutOfMemory
.endproc

.endscope

; Statements: `LOAD`.
.scope Statements continued

;; `LOAD`: loads a BASIC program and returns to the prompt; `LOAD name`.
;;
;; The variables are cleared, but open files stay open (<ClearVariables::KeepFiles>, not <ClearVariables>), and `TRACE`
;; goes off. In 1.3 the program's prefix is used for the name (`SETPROG`), and BASIC's own put back after (`SETSOS`).
;; See: <Files::OpenAndLoadProgram>, <Save>
;; Also: LOAD (BB13)
.proc Load
    lda #0
    sta ProgramLoading
    .if VERSION >= 130
    jsr ProgramPrefix::UseProgram           ; 1.3: use the program's prefix
    .endif
    jsr Files::OpenAndLoadProgram
    jsr ClearVariables::KeepFiles
    lsr TraceMode                           ; TRACE off
    .if VERSION >= 130
    jsr ProgramPrefix::UseSos               ; 1.3: back to BASIC's own prefix
    .endif
    jmp CommandLoop
.endproc

.endscope

; Files: moving the program's bytes.
.scope Files continued

;; Reads or writes the next part of the program, by <TransferDirection>: <TRANSFER_READ> for `LOAD`, 0 for `SAVE`.
;; See: <TransferProgram>
;; Also: RDWRT (BB13)
.proc ReadOrWriteBlock
    lda TransferDirection
    bne ReadBlock
    ; Falls into WriteBlock.
.endproc

;; Writes from the parameters in <SosCalls::Parameters>; an error closes the file and ends the statement.
;; Also: SVWRT (BB13)
.proc WriteBlock
    ldy #SosCalls::CALL_WRITE
    .byte $2C                               ; BIT absolute skips ReadBlock's LDY
    ; Falls into ReadBlock.
.endproc

;; Reads from the parameters in <SosCalls::Parameters>, or writes from them when entered from <WriteBlock>; an error
;; closes the file and ends the statement.
;; In: Y = `WRITE`'s index, from <WriteBlock>
;; Also: LDRED (BB13)
.proc ReadBlock
    ldy #SosCalls::CALL_READ
    jsr SosCalls::SetUp
    jsr SosCalls::Call
    beq TransferDone
    jmp CloseWithError
.endproc

;; Reads or writes the program's bytes from <Pointer1> on, in parts of at most <ProgramPartSize> bytes, until the length
;; in <LengthLeft> is done.
;;
;; The buffer address SOS gets is <Pointer1>'s own: a zero-page pointer with its bank in <Pointer1XByte>, which SOS
;; follows as an extended address.
;; In: Pointer1/Pointer1XByte = the program's start, TransferDirection = <TRANSFER_READ> to read or 0 to write,
;;   LengthLeft = the length
;; See: <ReadOrWriteBlock>, <SubtractPart>
;; Also: SAVE1 (BB13)
.proc TransferProgram
    lda LengthLeft+2                        ; LengthLeft+3 is always 0
    beq LastParts

    ;; Moves a full part and takes it off the length.
    ;; Also: LOOPAGIN (BB13)
    FullPart:
    lda ProgramPartSize
    sta SosCalls::Request
    lda ProgramPartSize+1
    sta SosCalls::Request+1
    lda #<(Pointer1)
    sta SosCalls::Buffer
    lda #>(Pointer1)
    sta SosCalls::Buffer+1
    jsr ReadOrWriteBlock
    lda Pointer1                            ; move Pointer1 past it
    clc
    adc ProgramPartSize
    sta Pointer1
    lda Pointer1+1
    adc ProgramPartSize+1
    ldy Pointer1XByte
    jsr Memory::NormalizeAfterAdd
    sty Pointer1XByte
    sta Pointer1+1
    jsr SubtractPart
    jmp TransferProgram

    ;; Under 64K left: moves a full part while more than one is left, then the rest.
    ;; Also: somewhere (BB13)
    LastParts:
    lda ProgramPartSize+1
    cmp LengthLeft+1                        ; more than a part left?
    bcc FullPart
    lda LengthLeft+1                        ; no: the rest
    sta SosCalls::Request+1
    lda LengthLeft
    sta SosCalls::Request
    lda #<(Pointer1)
    sta SosCalls::Buffer
    lda #>(Pointer1)
    sta SosCalls::Buffer+1
    jsr ReadOrWriteBlock
    rts
.endproc

;; Sets the program's length in <LengthLeft> from the end of file in <SosCalls::FileEnd>, less the two bytes before the
;; program.
;;
;; Only the low byte takes the 2 off, without the borrow; <LoadProgram> says what that does.
;; Uses: A, Y
;; Keeps: X
;; Also: LOOP1 (BB13)
.proc ProgramLengthFromEnd
    ldy #POSITION_SIZE-1                    ; the top three bytes as they are

    ;; Copies the end of file's next byte.
    ;; Also: LOOP1A (BB13)
    CopyByte:
    lda SosCalls::FileEnd,Y
    sta LengthLeft,Y
    dey
    bne CopyByte
    lda SosCalls::FileEnd,Y                 ; the low byte less 2
    sec
    sbc #PROGRAM_HEADER_SIZE
    sta LengthLeft,Y
    rts
.endproc

.endscope
