; retrocore: style=strict

;; The rest of the statements of this ROM: those that print, draw or read.

;; The statement LPRINT.
.proc LprintStatement
    LD A,PRINTER_STREAM
    JR PrintStatement::ToStream
.endproc

;; The statement PRINT.
.proc PrintStatement
    LD A,SCREEN_STREAM
    ToStream:
    CallBasic Basic48::IsRunning
    JR Z,StreamSet
    CallBasic Basic48::OpenChannel
    StreamSet:
    CallBasic Basic48::SetTemporaryColors
    CallBasic Basic48::PrintItems
    CALL EndOfStatement
    RET
.endproc

;; The statement INPUT.
.proc InputStatement
    CallBasic Basic48::IsRunning
    JR Z,Start
    LD A,LOWER_CHANNEL_STREAM
    CallBasic Basic48::OpenChannel
    CallBasic Basic48::ClearLowerScreen
    Start:
    LD [IY+ScreenFlags-ErrorNumber],1<<LOWER_SCREEN ; and its other flags are clear
    CallBasic Basic48::InputStatementNextItem
    CALL EndOfStatement
    CallBasic Basic48::InputStatementFinish
    RET
.endproc

.if MODEL = MODEL_PLUS3
.include "../Plus3/CopyStatement.asm"
.else

;; The statement COPY.
.proc CopyStatement
    JP PrintScreen
.endproc

.endif

;; The statement NEW: the RAM disk stays.
.proc NewStatement128
    DI
    .if MODEL = MODEL_PLUS3
    CallEditor EditorRom::StartAgainKeepingUserArea
    .else
    JP StartSound::KeepingRamDisk
    .endif
.endproc

;; The statement CIRCLE.
.proc CircleStatement
    RST $18
    CP ','
    JR NZ,DimStatement::Nonsense
    RST $20
    CallBasic Basic48::GetNumber
    CALL EndOfStatement
    CallBasic Basic48::CircleStatementDraw
    RET
.endproc

;; The statement DRAW.
.proc DrawStatement
    RST $18
    CP ','
    JR Z,Arc
    CALL EndOfStatement
    CallBasic Basic48::DrawLinesStraight
    RET
    Arc:
    RST $20
    CallBasic Basic48::GetNumber
    CALL EndOfStatement
    CallBasic Basic48::DrawStatementDrawArc
    RET
.endproc

;; The statement DIM.
.proc DimStatement
    CallBasic Basic48::LookUpVariable
    JR NZ,Nonsense
    CallBasic Basic48::IsRunning
    JR NZ,Running
    RES 6,C                             ; only the syntax: a string's indexes are read as a number's
    CallBasic Basic48::GetElement
    CALL EndOfStatement
    Running:
    CallBasic Basic48::DimStatementRunning
    RET
    Nonsense:
    CALL RaiseError
    .byte ErrorCode::NONSENSE
.endproc

;; Clears the screen, if BASIC has printed on it.
.proc ClearUsedScreen
    BIT SCREEN_USED,[IY+MoreFlags-ErrorNumber]
    RET Z
    CallBasic Basic48::ClearAll
    RET
.endproc
