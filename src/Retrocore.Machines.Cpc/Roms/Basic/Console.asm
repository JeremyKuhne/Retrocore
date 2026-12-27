; retrocore: style=strict

;; Lines from the keyboard and from files.

.scope Console continued

.if MODEL != 464

;; Reads a line for INPUT. After ESC the statement starts again, but first the event for ESC comes.
.proc ReadLineForStatement
    CALL ReadLine
    RET C
    CALL Streams::SelectScreen
    LD SP,STACK_TOP
    JP Statements::Repeat
.endproc

.endif

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Reads a new line with the line editor.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
;; Keeps: BC, DE
.proc ReadLine
    LD HL,InputLine
    LD [HL],0
    JP Editor::Edit
.endproc

;; Lets the user change <InputLine>.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
.proc EditLine
    LD HL,InputLine
    CALL Editor::Edit
    JP Streams::NewLine
.endproc

.if MODEL = 464

;; Reads a line from the file.
;; Out: carry = set, or clear at the end of the file; HL = <InputLine>
;; Keeps: BC
.proc ReadLineFromFile
    PUSH BC
    PUSH DE
    LD HL,InputLine
    PUSH HL
    LD B,1
    NoneBefore:
    LD C,0
    Next:
    CALL Cassette::ReadCharacter
    JP Z,Errors::BreakIn
    JR NC,Return
    LD [HL],A
    CP Ascii::CR
    JR Z,IsReturn
    LD C,0
    CP Ascii::LF
    JR NZ,IsNotLineFeed
    LD A,B                              ; a line feed at the start belongs to the line before
    DEC A
    JR Z,NoneBefore
    LD C,$FF
    IsNotLineFeed:
    LD A,B
    OR A
    LD E,Error::LINE_TOO_LONG
    JP Z,Errors::Raise
    INC HL
    INC B
    JR Next
    IsReturn:
    LD A,C
    OR A                                ; a return after a line feed is ignored
    JR NZ,Next
    LD [HL],A
    SCF
    Return:
    POP HL
    POP DE
    POP BC
    RET
.endproc

.else

;; Reads a line from the file.
;; Out: carry = set, or clear at the end of the file; HL = <InputLine>
;; Keeps: BC, DE, IY
.proc ReadLineFromFile
    PUSH BC
    LD HL,InputLine
    PUSH HL
    LD B,0                              ; the first character
    NoneBefore:
    LD C,$F5                            ; none before it
    Next:
    LD [HL],0
    CALL Streams::ReadFromFile
    JR NC,Return
    CP Ascii::CR
    JR Z,IsReturn
    LD C,A
    INC B
    DJNZ IsNotFirst
    CP Ascii::LF                        ; a line feed at the start belongs to the line before
    JR Z,NoneBefore
    IsNotFirst:
    LD [HL],A
    INC HL
    DJNZ Next
    CALL Errors::RaiseInline
    .byte Error::LINE_TOO_LONG
    IsReturn:
    LD A,C
    CP Ascii::LF                        ; a return after a line feed is ignored
    JR Z,NoneBefore
    SCF
    Return:
    POP HL
    POP BC
    RET
.endproc

.endif

.endscope
