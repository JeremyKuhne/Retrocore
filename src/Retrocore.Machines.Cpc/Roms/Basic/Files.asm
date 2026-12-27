; retrocore: style=strict

;; Opening and closing files, on the tape or, with the disk ROM, on the disk.

.scope Files

;; CAT: shows what is on the disk or the tape.
;; Keeps: HL
.proc Cat
    RET NZ
    PUSH HL
    CALL Abandon
    CALL Memory::MakeBuffers
    CALL Cassette::ShowCatalog
.if MODEL = 464
    CALL Memory::ReleaseOutputBuffer
    POP HL
    RET
.else
    JP Z,Errors::RaiseFileError
    POP HL
    JP Memory::ReleaseUnusedBuffers
.endif
.endproc

.if MODEL = 464

;; OPENOUT: opens a file for output.
.proc OpenOut
    CALL PrepareOpen
    CALL Memory::MakeBuffers            ; DE = the output's buffer
    JP Cassette::OpenOutput
.endproc

.else

;; OPENOUT: opens a file for output.
.proc OpenOut
    CALL PrepareOpen
    CALL Memory::GetOutputBuffer        ; DE = the output's buffer
    CALL Streams::StartFile
    JP Cassette::OpenOutput
.endproc

.endif

;; OPENIN: opens a file for input.
.proc OpenIn
    CALL OpenInput
    CP TEXT_FILE
    RET Z
.if MODEL = 464
    LD E,Error::WRONG_FILE_TYPE
    JP Errors::Raise
.else
    CALL Errors::RaiseInline
    .byte Error::WRONG_FILE_TYPE
.endif
.endproc

;; Opens a file for input, with the name from the statement.
;; In: HL = the text
;; Out: HL = the text after the name; A = the file's type; DE = where its data was; BC = its length
.proc OpenInput
    CALL PrepareOpen
    CALL Memory::GetInputBuffer
    JP Cassette::OpenInput
.endproc

;; Reads a file's name, and runs the rest of the caller with it, which has to open the file. The caller's caller gets
;; what the rest gives, but HL = the text after the name.
.proc PrepareOpen
.if MODEL != 464
    CALL Memory::MakeBuffers
.endif
    CALL Arguments::GetString
    EX [SP],HL                          ; on the stack: the text; HL = the rest of the caller
    EX DE,HL
    CALL SetMessages
.if MODEL = 464
    JP Z,Errors::BreakIn
    POP HL
    RET C
    LD E,Error::FILE_ALREADY_OPEN
    JP Errors::Raise
.else
    JP Z,Errors::RaiseFileError
    POP HL
    RET C
    CALL Errors::RaiseInline            ; no error of the disk or the tape
    .byte Error::FILE_ALREADY_OPEN
.endif
.endproc

;; Switches the tape's messages off if a name starts with `!`, and then goes to DE.
;; In: HL = the name; B = its length; DE = where to go
;; Out: HL, B = the name without the `!`
.proc SetMessages
    PUSH DE
.if MODEL = 464
    LD C,0
.endif
    LD A,B
    OR A
    JR Z,Set
    LD A,[HL]
    CP '!'
.if MODEL != 464
    LD A,0
.endif
    JR NZ,Set
    INC HL
    DEC B
.if MODEL = 464
    DEC C
    Set:
    LD A,C
.else
    CPL                                 ; $FF without messages
    Set:
.endif
    JP Cassette::SetMessages
.endproc

;; CLOSEIN: closes the input file.
;; Keeps: HL
.proc CloseIn
    PUSH HL
    CALL Cassette::CloseInput
.if MODEL = 464
    CALL Memory::ReleaseInputBuffer
    POP HL
    RET
.else
    POP HL
    JP Memory::ReleaseInputBuffer
.endif
.endproc

;; CLOSEOUT: writes the rest of the output file and closes it.
.proc CloseOut
    PUSH HL
    CALL Cassette::CloseOutput
.if MODEL = 464
    JP Z,Errors::BreakIn
    CALL Memory::ReleaseOutputBuffer
    POP HL
    RET
.else
    JP Z,Errors::RaiseFileError
    POP HL
    JP Memory::ReleaseOutputBuffer
.endif
.endproc

;; Forgets both files. What the output file still has in its buffer is lost.
;; Keeps: BC, DE, HL
.proc Abandon
    PUSH BC
    PUSH DE
    PUSH HL
    CALL Cassette::AbandonInput
    CALL Memory::ReleaseInputBuffer
    CALL Cassette::AbandonOutput
    CALL Memory::ReleaseOutputBuffer
    POP HL
    POP DE
    POP BC
    RET
.endproc

.endscope
