; retrocore: style=strict

;; Statements that an MSX2 and after have in the extension ROM, all or for some screens, and what is left between them
;; of the first MSXs' statements.

;; The COLOR statement: sets the colors, the palette's too, or the sprites'.
;;
;; In: HL = the text after COLOR, A = its character
;; Errors: Syntax error, Illegal function call
.proc ColorStatement
    LD IX,Extension::ColorStatement
    JP Bios::CallExtension
.endproc

;; Ends any MERGE, for <ReportError>, and what the video chip was drawing.
;;
;; In: A = 0
.proc EndMergeAndDrawing
    LD [LoadFlags],A
    DI
    OUT [VdpControl],A                  ; 0, stop, to register 46
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    RET
.endproc

;; The end of GET and PUT: a sprite, the clock or a kanji on the screen, or a record of a file.
;;
;; In: zero = set for a sprite; B = $80 for PUT, 0 for GET; HL = the text, A = its character
;; Errors: Syntax error, Illegal function call
.proc GetOrPut
    JP Z,PutSpriteStatement
    LD IX,Extension::GetOrPutStatement
    CALL Bios::CallExtension
    RET NC
    JP GetStatement::Record
.endproc

;; Relinks the program from a line, and has the variables start after it.
;;
;; In: DE = the line
.proc LinkAndSetEnd
    CALL LinkFromLine
    INC HL
    LD [VariablesStart],HL
    RET
.endproc

.if MODEL < MODEL_FSA1WX
;; What is left of the first MSXs' COLOR statement, which nothing calls.
UnusedColor:
    LD D,A
    PUSH DE
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,*+15
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    POP DE
    CP 16
    RET NC
    LD [BorderColor],A
    PUSH DE
    POP DE
    POP AF
    PUSH HL
    EX DE,HL
    LD [ForegroundColor],HL
    LD A,L
    LD [DrawColor],A
    CALL Bios::SetColors
    POP HL
    RET
.else
;; The CLS statement: clears the screen, but not a text screen that shows kanji.
;;
;; In: zero = set if nothing follows CLS
;; Out: zero = clear for a syntax error, as it was
;; Errors: Illegal function call while the text screen shows kanji
.proc ClearScreenStatement
    RET NZ
    LD A,[ScreenMode]
    CP 2
    JR NC,Clear

    ; Ask the kanji driver, device 17 of the extended BIOS, for its mode: 0 if it is off, or not there.
    PUSH HL
    XOR A
    LD DE,EXTENDED_KANJI << 8
    CALL HookExtended
    POP HL
    AND A
    JP NZ,IllegalFunctionCall
    Clear:
    XOR A
    JP Bios::ClearScreen
.endproc

.if MODEL < MODEL_FSA1ST
;; What is left of the first MSXs' COLOR statement, which nothing calls.
UnusedColor:
    DI
    LD A,L
    LD [DrawColor],A
    CALL Bios::SetColors
    POP HL
    RET
.else
;; Calls a cartridge's STATEMENT routine, for <CallStatement>, and moves the stack out of its way.
;;
;; In: IX = the routine's address, IY = its slot in the high byte, DE = the address again
;; Out: carry = set if it doesn't know the statement
.proc CallStatementRoutine
    EX AF,AF'
    BIT 7,D                             ; is it in page 2, where the stack may be?
    JP NZ,CallWithOwnStack
    EX AF,AF'
    JP Bios::CallSlot
.endproc
.endif
.endif

;; The SCREEN statement: sets the mode, the sprites' size, the keys' click, the cassette's speed, the kind of printer
;; and interlacing.
;;
;; In: HL = the text after SCREEN, A = its character
;; Errors: Syntax error, Illegal function call
.proc ScreenStatement
    CALL HookScreenStatement
    LD IX,Extension::ScreenStatement
    JP Bios::CallExtension
.endproc

;; The start of PSET and PRESET: <PsetStatement> goes on here with the first four screens.
.proc BeginPset
    CALL Bios::CheckBitmapScreen
    JR C,FirstScreens
    LD IX,Extension::PsetStatement
    JP Bios::CallExtension
    FirstScreens:
    PUSH AF
    CALL ReadPoint
    JP PsetStatement::HavePoint
.endproc

;; The start of LINE, which goes on in <DrawLineStatement> with the first four screens.
.proc BeginLine
    CALL Bios::CheckBitmapScreen
    JR C,FirstScreens
    LD IX,Extension::LineStatement
    JP Bios::CallExtension
    FirstScreens:
    CALL ReadFirstPoint
    JP DrawLineStatement::HaveFirstPoint
.endproc

;; The start of PAINT, which goes on in <PaintStatement> with the first four screens.
.proc BeginPaint
    CALL Bios::CheckBitmapScreen
    JR C,FirstScreens
    LD IX,Extension::PaintStatement
    JP Bios::CallExtension
    FirstScreens:
    CALL ReadFirstPoint
    JP PaintStatement::HaveFirstPoint
.endproc

;; The start of drawing a line, which goes on in <DrawLine> on the first four screens.
.proc BeginDrawLine
    CALL Bios::CheckBitmapScreen
    JR C,FirstScreens
    LD IX,Extension::ClipToScreen
    JP Bios::CallExtension
    FirstScreens:
    CALL Bios::ClipPoint
    JP DrawLine::FirstClipped
.endproc

;; A step in CLEAR's loop over the files, and a byte less at its end than the first MSXs leave.
;;
;; In: negative = set after the last file
.proc NextClearFile
    JP P,ClearStatement::Loop
    DEC HL
    JP ClearStatement::HaveTop
.endproc

;; What is left of the first MSXs' <ScreenStatement>, which nothing calls.
UnusedScreen:
    CALL EvaluateByte
    LD [PlainPrinter],A
    RET
