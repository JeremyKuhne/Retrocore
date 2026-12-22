; retrocore: style=strict
; `SAVE` and `LOAD` as Business BASIC 1.0, 1.1 and 1.2 have them, with the program's length in its file.

.scope Files continued

; ---------------------------------------------------------------------------------------------------------------------
; `SAVE` and `LOAD`, before 1.23
;
; Their program file (type $09) holds the program's length, two bytes, then the program as it is in memory from
; ProgramStart up to ArraysStart, its banks run together. The length limits a program to 64K, and `SAVE` and `LOAD` each
; move it in one call. This file takes the place of SaveLoad.asm and ProgramLength.asm. Later versions (SaveLoad.asm)
; write zeros there and take the length from the end of file.
; ---------------------------------------------------------------------------------------------------------------------

;; The two bytes before the program in its file: its length, low byte first.
ProgramHeader = UsingDigits

;; The size of <ProgramHeader>.
PROGRAM_HEADER_SIZE = 2

;; The base `SET_MARK` and `SET_EOF` count the displacement forward from the mark with (SOS's `ADJMARK`).
BASE_FORWARD_FROM_MARK = 2

.endscope

; Statements: `SAVE`.
.scope Statements continued

;; `SAVE`: writes the program to a BASIC program file (type $09), making it if need be; `SAVE name`.
;;
;; The file gets the program's length in two bytes, then its bytes from <ProgramStart> up to <ArraysStart>, and its end
;; of file is set at the end of them.
;; See: <Load>, <Files::PrepareHeader>, <Files::PrepareProgram>
;; Also: SAVE (BB13)
.proc Save
    .using Files
    lda #OPEN_WRITE                         ; to write: OpenNamed makes the file if it is missing
    ldx #FILE_TYPE_BASIC_PROGRAM
    .if VERSION = 100
    jsr OpenNamed
    lda SosCalls::FileType
    cmp #FILE_TYPE_BASIC_PROGRAM
    bne WrongTypeError
    .else
    jsr OpenOfType
    .endif
    jsr PrepareHeader                       ; the length
    jsr WriteBlock
    jsr PrepareProgram                      ; then the program
    jsr WriteBlock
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
    jmp CloseSosFile
.endproc

.endscope

; Files: opening and loading a program.
.scope Files continued

.if VERSION >= 110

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
    bne WrongTypeError
    rts
.endproc
.endif

;; Opens the named BASIC program for reading and loads it through <LoadProgram>.
;; See: <Statements::Load>
;; Also: DOLOAD (BB13)
.proc OpenAndLoadProgram
    lda #OPEN_READ
    .if VERSION = 100
    jsr OpenNamed
    .else
    ldx #FILE_TYPE_BASIC_PROGRAM
    jsr OpenOfType
    .endif
    ; Falls into LoadProgram.
.endproc

;; Loads the program from the open file in <SosCalls::Reference> into memory at <ProgramStart>, setting <ArraysStart> to
;; its end, and closes the file.
;;
;; The length comes from the file's first two bytes. A program that would reach <MemoryTop> in the top bank is an
;; out-of-memory error before anything more is read, and the file is left open.
;; See: <PrepareHeader>, <PrepareProgram>, <Statements::Chain>
;; Also: DOLD2 (BB13)
.proc LoadProgram
    .if VERSION = 100
    lda SosCalls::FileType                  ; <OpenNamed> takes a file of any type
    cmp #FILE_TYPE_BASIC_PROGRAM
    bne WrongTypeError
    .endif
    jsr ClearHandlers
    jsr PrepareHeader                       ; the length
    jsr ReadBlock
    jsr PrepareProgram                      ; then the program
    jsr ReadBlock
    jmp CloseSosFile
.endproc

;; Closes the file, then ends the statement with a type mismatch: the file is not of the type asked for, such as a
;; BASIC program.
;; Also: NBP (BB13)
.proc WrongTypeError
    jsr CloseSosFile
    jmp ToTypeMismatchError
.endproc

;; Sets <SosCalls::Parameters> up to read or write <ProgramHeader>, and puts the length of the program in memory there,
;; <ArraysStart> less <ProgramStart>.
;;
;; When the program ends in a later bank than it starts in, it adds one bank's $80 pages (32K), however many banks lie
;; between. `LOAD` calls it for the parameters: the read then replaces the length.
;; Out: ProgramHeader = the length
;; Uses: A, Y
;; Keeps: X
;; See: <PrepareProgram>
.proc PrepareHeader
    lda #<(ProgramHeader)
    sta SosCalls::Buffer
    lda #>(ProgramHeader)
    sta SosCalls::Buffer+1
    lda #0
    sta SosCalls::Request+1
    lda #PROGRAM_HEADER_SIZE
    sta SosCalls::Request
    lda ArraysStart
    sec
    sbc ProgramStart
    sta ProgramHeader
    lda ArraysStart+1
    sbc ProgramStart+1
    ldy ArraysStartXByte
    cpy ProgramStartXByte                   ; in another bank?
    beq StorePages
    clc
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST ; yes: one bank's pages

    ;; Stores the pages' count.
    StorePages:
    sta ProgramHeader+1
    rts
.endproc

;; Sets <SosCalls::Parameters> up to read or write the program, of the length in <ProgramHeader>, and sets <ArraysStart>
;; to its end, or ends the statement with an out-of-memory error when that is not below <MemoryTop>.
;;
;; The buffer address SOS gets is that of <ProgramStart>: a zero-page pointer with its bank in <ProgramStartXByte>,
;; which SOS follows as an extended address.
;; In: ProgramHeader = the length
;; Entry:
;;   Done = returns, for <ReadBlock> too
;; See: <PrepareHeader>
.proc PrepareProgram
    lda ProgramStart
    clc
    adc ProgramHeader
    tax
    lda ProgramStart+1
    adc ProgramHeader+1
    ldy ProgramStartXByte
    jsr Memory::NormalizeAfterAdd           ; keep the page between POINTER_PAGE_FIRST and POINTER_PAGE_LIMIT
    cpy MemoryTopXByte                      ; below the top bank: it fits
    bcc Fits
    bne ToOutOfMemoryError
    cpx MemoryTop                           ; in the top bank: below MemoryTop?
    pha
    sbc MemoryTop+1
    pla
    bcs ToOutOfMemoryError

    ;; Sets <ArraysStart> to the program's end, and the call's parameters.
    Fits:
    stx ArraysStart
    sta ArraysStart+1
    sty ArraysStartXByte
    lda ProgramHeader
    sta SosCalls::Request
    lda ProgramHeader+1
    sta SosCalls::Request+1
    lda #<(ProgramStart)
    sta SosCalls::Buffer
    lda #>(ProgramStart)
    sta SosCalls::Buffer+1

    ;; Returns, for <ReadBlock> too.
    Done:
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
;; goes off (1.0 leaves it on).
;; See: <Files::OpenAndLoadProgram>, <Save>
;; Also: LOAD (BB13)
.proc Load
    jsr Files::OpenAndLoadProgram
    jsr ClearVariables::KeepFiles
    .if VERSION >= 110
    lsr TraceMode                           ; TRACE off
    .endif
    jmp CommandLoop
.endproc

.endscope

; Files: moving the program's bytes.
.scope Files continued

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
    beq PrepareProgram::Done
    jmp CloseWithError
.endproc

.endscope
