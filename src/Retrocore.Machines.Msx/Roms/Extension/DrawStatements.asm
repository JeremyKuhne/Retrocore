; retrocore: style=strict

;; `PSET`, `PRESET` and `LINE`, on the bitmap screens.

;; Runs `PSET` and `PRESET`.
;; In: HL = the text, A = the color if none is given
.proc PsetStatement
    PUSH AF
    CALL ReadPoint
    POP AF
    CALL EvaluateDrawColor::WithDefault
    CALL EvaluateLogicalOperation
    PUSH HL
    CALL ClipPoint
    JR NC,Finish
    CALL SelectPixel
    CALL SetPixel
    Finish:
    POP HL
    RET
.endproc

;; Evaluates the color after a comma, or else takes <ForegroundColor>, and makes it <DrawColor>.
;; In: HL = the text
;; Out: HL = the text after it, A = the character there, with carry and zero as <GetNextCharacter> sets them
;; Keeps: BC, DE
;; Errors: a text screen, or a color that the mode doesn't have: illegal function call
.proc EvaluateDrawColor
    LD A,[ForegroundColor]
    ;; In: HL = the text, A = the color if none is given
    WithDefault:
    PUSH BC
    PUSH DE
    LD E,A
    CALL CheckTextScreen
    JP C,IllegalFunctionCall
    DEC HL
    RST $10
    JR Z,HaveColor
    RST $08
    .byte ','
    CP ','
    JR Z,HaveColor
    RST $28
    HaveColor:
    LD A,E
    PUSH HL
    CALL SetDrawColor
    JP C,IllegalFunctionCall
    POP HL
    POP DE
    POP BC
    JP GetNextCharacter::CurrentCharacter
.endproc

;; Reads the logical operation after a comma, if there is one, into <LogicalOperation>. With T before it, the color 0
;; draws nothing.
;; In: HL = the text
;; Out: HL = the text after it, A = the operation
;; Keeps: BC, DE
;; Errors: no such operation, or one on a screen that isn't a bitmap: syntax error; nothing after the comma: missing
;;   operand
.proc EvaluateLogicalOperation
    LD A,0
    PUSH DE
    LD D,0
    LD E,A
    DEC HL
    RST $10
    JR Z,Convert
    RST $08
    .byte ','
    JP Z,MissingOperandError
    CP ','
    JR Z,Convert
    LD E,A
    CP 'T'
    JR Z,Transparent
    CP TOKEN_TO

    ; `TAND` begins with the function `TAN`, and `TOR` is `TO` and R.
    JR Z,TransparentOr
    INC A
    JR NZ,NextCharacter
    RST $10
    RST $08
    .byte FUNCTION_TAN
    RST $08
    .byte 'D'
    LD E,TOKEN_AND
    JR HaveToken
    TransparentOr:
    RST $10
    RST $08
    .byte 'R'
    LD E,TOKEN_OR
    HaveToken:
    DEC HL
    JR SetTransparent
    Transparent:
    RST $10
    JP Z,SyntaxError
    LD E,A
    SetTransparent:
    LD D,LOGICAL_TRANSPARENT
    NextCharacter:
    RST $10
    Convert:
    LD A,E
    CALL SetLogicalOperation
    JP C,SyntaxError
    POP DE
    RET
.endproc

;; Gets the distance between X and <GraphicX>.
;; In: BC = X
;; Out: HL = the distance, carry = set if X is the greater
;; Keeps: BC, DE
.proc GetXDistance
    LD HL,[GraphicX]
    AND A
    SBC HL,BC
    Absolute:
    RET NC
.endproc

;; Turns the sign of HL around.
;; Out: carry = set
;; Keeps: BC, DE
.proc NegateHl
    XOR A
    SUB L
    LD L,A
    SBC A,H
    SUB L
    LD H,A
    XOR A
    SUB 1
    RET
.endproc

;; Gets the distance between Y and <GraphicY>.
;; In: DE = Y
;; Out: HL = the distance, carry = set if Y is the greater
;; Keeps: BC, DE
.proc GetYDistance
    LD HL,[GraphicY]
    AND A
    SBC HL,DE
    JR GetXDistance::Absolute
.endproc

;; Clips a point with <ClipPoint>, and exchanges it with <GraphicX> and <GraphicY>.
;; In: BC, DE = the point
;; Out: BC, DE = the other point
;; Keeps: HL
.proc ClipAndExchange
    CALL ClipPoint
    ;; Exchanges a point with <GraphicX> and <GraphicY>.
    ;; In: BC, DE = the point
    ;; Out: BC, DE = the other point
    ;; Keeps: AF, HL
    ExchangePoints:
    CALL ExchangeY
    ;; Exchanges X with <GraphicX>.
    ;; In: BC = X
    ;; Out: BC = the other X
    ;; Keeps: AF, DE, HL
    ExchangeX:
    PUSH HL
    PUSH BC
    LD HL,[GraphicX]
    EX [SP],HL
    LD [GraphicX],HL
    POP BC
    POP HL
    RET
.endproc

;; Exchanges Y with <GraphicY>.
;; In: DE = Y
;; Out: DE = the other Y
;; Keeps: AF, BC, HL
.proc ExchangeY
    PUSH HL
    LD HL,[GraphicY]
    EX DE,HL
    JR LineStatement::SetGraphicY
.endproc

;; Runs `LINE`, with `B` for a box and `BF` for a filled one.
;; In: HL = the text at the first point
.proc LineStatement
    CALL ReadFirstPoint
    PUSH BC
    PUSH DE
    RST $08
    .byte TOKEN_MINUS
    CALL ReadPoint
    CALL EvaluateDrawColor
    POP DE
    POP BC
    DEC HL
    RST $10
    JR Z,Line
    RST $08
    .byte ','
    CP ','
    JR Z,Line
    RST $08
    .byte 'B'
    JR Z,Box
    CP ','
    JR Z,Box
    RST $08
    .byte 'F'
    ;; Draws a filled box.
    ;; In: HL = the text, BC, DE = the first point, GraphicX/GraphicY = the second, DrawColor = the color
    FilledBox:
    CALL EvaluateLogicalOperation
    PUSH HL
    CALL FillBox
    Finish:
    LD HL,[GraphicCursorX]
    LD [GraphicX],HL
    LD HL,[GraphicCursorY]
    SetGraphicY:
    LD [GraphicY],HL
    POP HL
    RET
    ;; Draws a line.
    ;; In: HL = the text, BC, DE = the first point, GraphicX/GraphicY = the second, DrawColor = the color
    Line:
    CALL EvaluateLogicalOperation
    PUSH HL
    CALL DrawBox::DrawLine
    JR Finish
    ;; Draws a box.
    ;; In: HL = the text, BC, DE = the first point, GraphicX/GraphicY = the second, DrawColor = the color
    Box:
    CALL EvaluateLogicalOperation
    PUSH HL
    CALL DrawBox
    JR Finish
.endproc
