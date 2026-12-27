; retrocore: style=strict

;; `COPY`, between the screen, arrays and files.

;; Runs `COPY` for the screen. `COPY` of files alone is the disk ROM's.
;; In: HL = the text at A
;; Out: carry = set for files alone, with HL as it was
.proc CopyStatement
    CP TOKEN_SCREEN
    JP Z,CopyScreenStatement
    LD [CopyText],HL
    CP '('
    JR Z,FromScreen
    CALL GetArrayOrFile
    LD [CopyFromX],DE
    LD [CopyFromY],BC
    JR NC,FromArray

    ; From a file.
    DEC HL
    RST $10
    JP Z,LeaveToDisk
    CP TOKEN_TO
    JR NZ,FileDirection
    RST $10
    CP '('
    JR NZ,FileToArray
    XOR A
    LD [CopyDirections],A
    JR FileToScreen
    FileDirection:
    CALL GetDirection
    FileToScreen:
    PUSH HL
    LD HL,CopyFileToScreen
    JR KeepRoutine
    FileToArray:
    CALL GetArrayOrFile
    JP C,LeaveToDisk
    LD [CopyToX],DE
    LD [CopyToY],BC
    PUSH HL
    LD HL,CopyFileToArray
    JR KeepAndRun
    FromArray:
    DEC HL
    RST $10
    CP TOKEN_TO
    JR NZ,ArrayDirection
    RST $10
    CP '('
    JR NZ,ArrayToFile
    XOR A
    LD [CopyDirections],A
    JR ArrayToScreen
    ArrayDirection:
    CALL GetDirection
    ArrayToScreen:
    PUSH HL
    LD HL,CopyArrayToScreen
    KeepRoutine:
    LD [CopyRoutine],HL
    POP HL
    JP ToScreen
    ArrayToFile:
    CALL GetArrayOrFile
    JP NC,SyntaxError
    LD [CopyToX],DE
    LD [CopyToY],BC
    PUSH HL
    LD HL,CopyArrayToFile
    KeepAndRun:
    LD [CopyRoutine],HL
    JP Run
    FromScreen:
    PUSH HL
    LD HL,CopyScreenToScreen
    LD [CopyRoutine],HL
    POP HL
    CALL ReadFirstPoint
    PUSH BC
    PUSH DE
    RST $08
    .byte TOKEN_MINUS
    CALL ReadPoint
    DEC HL
    RST $10
    CP TOKEN_TO
    LD A,[ActivePage]
    JR Z,HavePage
    RST $08
    .byte ','
    RST $28
    HavePage:
    CALL CheckPage
    JP C,IllegalFunctionCall
    LD [CopyFromPage],A
    POP DE
    POP BC
    RST $08
    .byte TOKEN_TO
    PUSH HL
    CALL ClipPoint
    LD [CopyFromX],BC
    LD A,E
    LD [CopyFromY],A

    ; Clip the second point too, in <GraphicX> and <GraphicY>. The first comes back as it was.
    CALL ClipAndExchange::ExchangePoints
    CALL ClipPoint
    CALL ClipAndExchange::ExchangePoints
    EX AF,AF'                           ; A' has the directions
    XOR A
    EX AF,AF'
    CALL GetXDistance
    JR NC,HaveWidth
    EX AF,AF'
    OR %0100
    EX AF,AF'
    HaveWidth:
    INC HL
    LD [CopyWidth],HL
    CALL GetYDistance
    JR NC,HaveHeight
    EX AF,AF'
    OR %1000
    EX AF,AF'
    HaveHeight:
    INC HL
    LD [CopyHeight],HL
    EX AF,AF'
    LD [CopyDirections],A
    EX AF,AF'

    ; Is there anything to copy?
    PUSH BC
    PUSH DE
    LD BC,[CopyWidth]
    LD E,L
    LD D,H
    CALL CheckCopySize
    JP C,IllegalFunctionCall
    POP DE
    POP BC
    POP HL
    DEC HL
    RST $10
    CP '('
    JR Z,ToScreen
    CALL GetArrayOrFile
    LD [CopyToX],DE
    LD [CopyToY],BC
    JR NC,ScreenToArray
    PUSH HL
    LD HL,CopyScreenToFile
    JP KeepScreenRoutine

    ; Does the array have room for the size and the pixels? It needs a byte more than they take. The products of more
    ; than 16 bits aren't noticed.
    ScreenToArray:
    PUSH HL
    PUSH BC
    PUSH DE
    LD BC,[CopyWidth]
    LD DE,[CopyHeight]
    CALL Multiply
    LD A,0
    ADD A,A
    LD E,A
    CALL GetPixelsPerByte
    DEC B
    JR Z,HaveSize
    DEC B
    JR Z,TwoPixels

    ; Four pixels to a byte.
    LD BC,3
    ADD HL,BC
    LD A,E
    ADC A,0
    SRL A
    RR H
    RR L
    SRL A
    RR H
    RR L
    JR HaveSize
    TwoPixels:
    LD BC,1
    ADD HL,BC
    LD A,E
    ADC A,0
    SRL A
    RR H
    RR L
    HaveSize:
    POP DE
    ADD HL,DE
    JR C,CheckFits
    NOP
    LD DE,4                             ; the width and height
    ADD HL,DE
    JR C,CheckFits
    NOP
    POP DE
    EX DE,HL
    AND A
    SBC HL,DE
    CheckFits:
    JP C,IllegalFunctionCall
    LD HL,CopyScreenToArray
    KeepScreenRoutine:
    LD [CopyRoutine],HL
    JR RequireBitmap
    ToScreen:
    CALL ReadPoint
    PUSH HL
    CALL ClipPoint
    LD [CopyToX],BC
    LD A,E
    LD [CopyToY],A
    POP HL
    XOR A
    LD [CopyToPage],A
    DEC HL
    RST $10
    LD A,[ActivePage]
    JR Z,HaveToPage
    RST $08
    .byte ','
    CP ','
    LD A,[ActivePage]
    CALL NZ,EvaluateByte
    HaveToPage:
    CALL CheckPage
    JP C,IllegalFunctionCall
    LD [CopyToPage],A
    CALL EvaluateLogicalOperation
    LD [CopyOperation],A
    PUSH HL
    RequireBitmap:
    CALL CheckBitmapScreen
    JP C,IllegalFunctionCall

    ; The routine at <CopyRoutine> returns to the code after this.
    Run:
    LD HL,Finish
    PUSH HL
    LD HL,[CopyRoutine]
    PUSH HL
    LD HL,CopyFromX
    RET
    Finish:
    POP HL
    JP C,IllegalFunctionCall
    AND A
    RET
.endproc

;; Gets an array, or a file's name.
;; In: HL = the text
;; Out: carry = set for a string, with HL = the text after it, and DE = the text before it, carry = clear for an array,
;;   with DE = its first byte, BC = its last one and HL = the text after it
.proc GetArrayOrFile
    PUSH HL
    CALL EvaluateExpression
    LD A,[ValueType]
    CP 3
    JR Z,FileName
    POP HL
    LD A,1                              ; only an array's name
    LD [SubscriptFlag],A
    CALL FindVariable
    JP NZ,IllegalFunctionCall
    LD [SubscriptFlag],A
    PUSH HL
    LD H,B
    LD L,C
    EX DE,HL
    ADD HL,DE
    DEC HL
    PUSH HL
    LD A,[BC]
    ADD A,A
    LD L,A
    LD H,0
    INC BC
    ADD HL,BC
    EX DE,HL
    POP BC
    POP HL
    AND A
    RET
    FileName:
    PUSH HL
    CALL FreeStringOperand
    POP HL
    POP DE
    SCF
    RET
.endproc

;; Reads a comma, the direction to draw in, and `TO`.
;; In: HL = the text
;; Out: HL = the text after it; the direction is in <CopyDirections>
.proc GetDirection
    RST $08
    .byte ','
    RST $28
    CP 3 + 1
    JP NC,IllegalFunctionCall
    ADD A,A
    ADD A,A
    LD [CopyDirections],A
    RST $08
    .byte TOKEN_TO
    RET
.endproc

;; Tells how many pixels a byte has.
;; Out: B = 1 for one pixel, on screen 8; 2 for two, and 4 for four, on screen 6
;; Keeps: C, DE, HL
.proc GetPixelsPerByte
    LD B,1
    LD A,[ScreenMode]
    CP 8
    RET Z
    INC B
    CP 5
    RET Z
    CP 7
    RET Z
    INC B
    INC B
    RET
.endproc

;; Returns from <CopyStatement> for files alone.
.proc LeaveToDisk
    XOR A
    LD [SubscriptFlag],A
    LD HL,[CopyText]
    SCF
    RET
.endproc

.if MODEL >= MODEL_FSA1WX
;; Keeps a span if any of its pixels was painted.
;; In: DE = the length
.proc PushSpanIfPainted
    LD A,[PaintedLeft]
    LD C,A
    LD A,[PaintedRight]
    OR C
    RET Z
    LD A,[PaintDirection]
    ;; Keeps a span with the direction in A.
    WithDirection:
    LD B,A
    CALL GetPixelPlace
    LD C,A
    ;; Keeps a span whose place is in HL and its mask in C, with the direction in B.
    WithPlace:
    EX [SP],HL
    PUSH BC
    PUSH DE
    PUSH HL

    ; Is there room, with 120 bytes to spare?
    LD C,2
    PUSH HL
    LD HL,[ArraysEnd]
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD A,<($FF88)
    SUB L
    LD L,A
    LD A,>($FF88)
    SBC A,H
    LD H,A
    JR C,NoRoom
    ADD HL,SP
    POP HL
    RET C
    NoRoom:
    JP OutOfMemoryError
.endproc

;; Paints to the right from the current pixel: <PaintRight>.
;; In: DE = as its
;; Out: HL = the pixels painted, zero = set if none
.proc PaintSpanRight
    CALL PaintRight
    LD [PaintSkip],DE
    LD [PaintMoved],HL
    LD A,H
    OR L
    LD A,C
    LD [PaintedRight],A
    RET
.endproc

;; Paints to the left of the pixel in <SavedPixelAddress>, and saves the current pixel in its place.
;; Out: HL = the pixels painted, A = 0 if all of them had <DrawColor> before
.proc PaintSpanLeft
    CALL GetPixelPlace
    PUSH HL
    PUSH AF
    LD HL,[SavedPixelAddress]
    LD A,[SavedPixelMask]
    CALL SetPixelPlace
    POP AF
    POP HL
    LD [SavedPixelAddress],HL
    LD [SavedPixelMask],A
    CALL PaintLeft
    LD A,C
    LD [PaintedLeft],A
    RET
.endproc

;; Brings a point onto the screen with <ClipPoint>.
;; In: BC, DE = the point
;; Out: BC, DE = the pixel
;; Keeps: HL
;; Errors: the point is off the screen: illegal function call
.proc RequireOnScreen
    PUSH HL
    CALL ClipPoint
    JP NC,IllegalFunctionCall
    POP HL
    RET
.endproc

;; Goes on for <PaintNextSpan> where more was painted than there was to pass: what sticks out by 2 pixels or more to the
;; right has to be looked at the other way too.
;; In: HL = the difference, below 0
.proc KeepOverhang
    CALL NegateHl
    DEC HL
    DEC HL
    LD A,H
    ADD A,A
    JR C,Next
    INC HL
    PUSH HL
    EX DE,HL
    LD HL,[PixelAddress]
    OR A
    SBC HL,DE
    LD [PixelAddress],HL
    POP DE
    LD A,[PaintDirection]
    CPL
    CALL PushSpanIfPainted::WithDirection
    Next:
    JP PaintNextSpan
    .res 10, $00
.endproc
.endif
