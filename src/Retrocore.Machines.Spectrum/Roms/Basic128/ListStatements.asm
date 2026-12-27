; retrocore: style=strict

;; The statements that list the program.

;; The statement LLIST.
.proc LlistStatement
    LD A,PRINTER_STREAM
    JR ListStatement::ToStream
.endproc

;; The statement LIST.
.proc ListStatement
    LD A,SCREEN_STREAM
    ToStream:
    LD [IY+ScreenFlags-ErrorNumber],0
    CallBasic Basic48::IsRunning
    JR Z,TestStream
    CallBasic Basic48::OpenChannel
    TestStream:
    CallBasic Basic48::Restart18
    CallBasic Basic48::SelectStream
    JR C,NoStream
    CallBasic Basic48::Restart18
    CP ';'
    JR Z,GetLine
    CP ','
    JR NZ,FromStart
    GetLine:
    CallBasic Basic48::Restart20
    CALL GetNumber
    JR HaveLine
    FromStart:
    CallBasic Basic48::GetNumberOrZeroZero
    JR HaveLine
    NoStream:
    CallBasic Basic48::GetNumberOrZero
    HaveLine:
    CALL EndOfStatement
    CallBasic Basic48::ListStatementFromNumber
    RET
.endproc
