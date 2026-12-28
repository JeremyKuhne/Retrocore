; retrocore: style=strict

;; Listing a line of the program, or the line that is typed.

;; Lists a line.
;; In: HL = the line; E = 1 if the lines before it were before the current one
;; Out: HL = the next line; E = 0 if the line is after the current one, 1 if it is before it, as it was for the
;; current one; carry = clear at the program's end, or if the screen is full
.proc ListLine
    LD BC,[EditedLine]
    CALL CompareLineNumber
    LD D,'>'|INVERSE
    JR Z,HaveMarker
    LD DE,0
    RL E                                ; 1 if it is before the current one
    HaveMarker:
    LD A,[HL]
    CP $40                              ; carry = clear at the program's end
    CALL C,PrintLineNumber
    RET NC
    INC HL
    LD A,D
    RST $10
    RET NC
    ;; Lists a line's text, for the edited line too.
    ;; In: HL = the text
    ;; Out: HL = after its <NEWLINE>; carry = clear if the screen is full
    Text:
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    NextCharacter:
    LD BC,[ErrorPosition]
    AND A
    SBC HL,BC
    JR NZ,AfterError                    ; the error isn't here
    LD A,'S'|INVERSE
    RST $10
    RET Z                               ; there is no room: the screen is full
    AfterError:
    ADD HL,BC
    LD A,[HL]
    INC HL
    CP CURSOR_CODE
    JR Z,PrintMode

    ; Parity is even, the overflow, for $40 to $7F. That is <NEWLINE>, the last one.
    CP $C0
    JP PE,PrintCharacter
    JR C,Print                          ; no word
    CALL PrintToken
    JR Printed
    Print:
    CALL PrintCharacter
    Printed:
    RET NC
    JR NextCharacter
    PrintMode:
    BIT KEYWORD_MODE,[IY+Flags-ErrorNumber]
    JR NZ,PrintCursor                   ; A = <CURSOR_CODE>, a K
    INC A                               ; L
    PrintCursor:
    RST $10
    JR Printed
.endproc
