; retrocore: style=strict

;; Text and numbers on the screen, `PLOT`, `BEEP`, `INKEY` and the ports.

    Header "TYPE", Roll

;; `TYPE` ( address n -- ). Prints a text.
.proc Type
    .word Code
    Code:
    CALL PopToBC
    RST $18
    CALL TypeText
    JP [IY]
    ;; Prints a text that has its length before it.
    ;; In: DE = where the length is
    ;; Out: DE = after the text; BC = 0
    TypeCounted:
    LD A,[DE]
    LD C,A
    INC DE
    LD A,[DE]
    LD B,A
    INC DE
    ;; Prints a text.
    ;; In: DE = the text; BC = its length
    ;; Out: DE = after the text; BC = 0
    TypeText:
    LD A,B
    OR C
    RET Z
    LD A,[DE]
    INC DE
    DEC BC
    RST $08
    JR TypeText
.endproc

    Header "<#", Type

;; `<#` ( -- ). Starts a number's text, which is made from its last character on, at the pad's end.
.proc BeginNumber
    .word Code
    Code:
    LD HL,PadEnd
    LD [NumberText],HL
    JP [IY]
.endproc

    Header "#>", BeginNumber

;; `#>` ( double -- address n ). Ends a number's text.
.proc EndNumber
    .word Code
    Code:
    RST $18
    RST $18
    LD DE,[NumberText]
    RST $10
    LD HL,PadEnd
    AND A
    SBC HL,DE
    EX DE,HL
    RST $10
    JP [IY]
.endproc

    Header ".", Sign

;; `.` ( n -- ). Prints a number and a space.
.proc PrintInteger
    .word ListCode
    .word BeginNumber, Dup, Absolute
    .word Zero                          ; the high cell
    .word AllDigits
    .word Rotate                        ; the number itself, for its sign
    .word Sign
    Finish:
    .word EndNumber, Type, Space, Exit
.endproc

    Header "U.", PrintInteger

;; `U.` ( n -- ). Prints a number without a sign, and a space.
.proc PrintUnsigned
    .word ListCode
    .word Zero, BeginNumber, AllDigits
    Jump RepeatJump, PrintInteger::Finish
.endproc

    Header "#S", PrintUnsigned

;; `#S` ( double -- 0 0 ). Adds all digits to a number's text, at least one.
.proc AllDigits
    .word ListCode
    NextDigit:
    .word OneDigit, Over, Over, BitwiseOr, ZeroEquals
    Jump UntilJump, NextDigit
    .word Exit
.endproc

    Header "#", AllDigits

;; `#` ( double -- double ). Adds the last digit to a number's text, and divides the number by the number base.
.proc OneDigit
    .word ListCode
    .word Base, FetchByte, DivideDouble, Rotate, DigitCharacter, Hold, Exit
.endproc

;; ( n -- character ). A digit's character.
.proc DigitCharacter
    .word Code
    Code:
    RST $18
    LD A,E
    ADD A,'0'
    CP '9'+1
    JR C,Done
    ADD A,'A'-'9'-1
    Done:
    LD E,A
    RST $10
    JP [IY]
.endproc

    Header "CLS", OneDigit

;; `CLS` ( -- ). Clears the screen but for the first row of the typed line, which goes to the bottom.
.proc ClearScreen
    .word Code
    Code:
    CALL ClearPrinted
    JP [IY]
.endproc

;; Clears the screen, and moves the typed line's first row to the bottom.
.proc ClearPrinted
    LD DE,INPUT_END-1
    LD HL,[InputBuffer]
    LD BC,SCREEN_COLUMNS
    ADD HL,BC
    DEC HL
    LDDR
    LD [PlotX],BC                       ; and <PlotY>
    LD HL,Screen
    LD [PrintAddress],HL
    INC DE
    EX DE,HL
    LD [InputBuffer],HL
    JP RemoveText::FillSpaces
.endproc

    Header "SIGN", EndNumber

;; `SIGN` ( n -- ). Adds a `-` to a number's text if n is negative.
.proc Sign
    .word Code
    Code:
    RST $18
    RL D
    LD E,'-'
    JR C,Hold::HoldIt
    JP [IY]
.endproc

    Header "HOLD", ClearScreen

;; `HOLD` ( character -- ). Adds a character to a number's text.
.proc Hold
    .word Code
    Code:
    RST $18
    HoldIt:
    LD HL,[NumberText]
    DEC L
    JR Z,Done                           ; the pad is full
    LD [NumberText],HL
    LD [HL],E
    Done:
    JP [IY]
.endproc

    Header "SPACE", Hold

;; `SPACE` ( -- ). Prints a space.
.proc Space
    .word Code
    Code:
    LD A,' '
    RST $08
    Done:
    JP [IY]
.endproc

    Header "SPACES", Space

;; `SPACES` ( n -- ). Prints n spaces.
.proc Spaces
    .word Code
    Code:
    RST $18
    NextSpace:
    DEC DE
    BIT 7,D
    JR NZ,Space::Done
    LD A,' '
    RST $08
    JR NextSpace
.endproc

    Header "CR", Spaces

;; `CR` ( -- ). Starts a new line.
.proc NewLine
    .word Code
    Code:
    LD A,RETURN
    RST $08
    JP [IY]
.endproc

    Header "EMIT", NewLine

;; `EMIT` ( character -- ). Prints a character.
.proc Emit
    .word Code
    Code:
    RST $18
    LD A,E
    RST $08
    JP [IY]
.endproc

    Header "F.", Emit

;; `F.` ( float -- ). Prints a floating point number and a space.
.proc PrintFloat
    .word Code
    Code:
    LD HL,[StackEnd]
    DEC HL
    BIT 7,[HL]                          ; [HL] = the exponent and the sign
    RES 7,[HL]
    JR Z,Positive
    LD A,'-'
    RST $08
    Positive:
    LD E,0                              ; no exponent is printed
    LD A,[HL]
    DEC A
    CP FLOAT_BIAS+9                     ; 1000000000 or more
    JR NC,WithExponent
    CP FLOAT_BIAS-4                     ; not below 0.0001
    JR NC,HaveExponent
    WithExponent:
    LD [HL],FLOAT_BIAS+1                ; one digit before the point
    INC A
    LD E,A                              ; the exponent, for later
    HaveExponent:
    LD A,FLOAT_BIAS
    SUB [HL]
    JR C,NextDigit                      ; there are digits before the point
    LD B,A
    INC B
    LD A,'.'
    NextZero:
    RST $08
    LD A,'0'
    DJNZ NextZero

    ; Print digits while there are some before the point, or others than 0 after it.
    NextDigit:
    LD A,FLOAT_BIAS
    CP [HL]
    SBC A,A
    DEC HL
    OR [HL]
    DEC HL
    OR [HL]
    DEC HL
    OR [HL]
    INC HL
    INC HL
    JR Z,DigitsDone
    XOR A
    CALL TakeDigit::ShiftIn
    ADD A,'0'
    RST $08
    INC HL
    LD A,[HL]
    CP FLOAT_BIAS
    JR NZ,NextDigit
    LD A,'.'
    RST $08
    JR NextDigit
    DigitsDone:
    LD A,E
    AND A
    JR NZ,PrintExponent
    LD A,' '
    RST $08
    JR Done
    PrintExponent:
    SUB FLOAT_BIAS+1
    LD L,A
    SBC A,A
    LD H,A
    LD A,'E'
    RST $08
    CALL PrintNumber
    Done:
    RST $18
    RST $18
    JP [IY]
.endproc

    Header "AT", PrintFloat

;; `AT` ( line column -- ). Sets where the next character goes.
.proc At
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD A,C
    CALL PlaceOnScreen
    LD [PrintAddress],HL
    JP [IY]
.endproc

;; Finds the address of a place on the screen.
;; In: A = the line; E = the column, of which only bits 0 to 4 count
;; Out: HL = the address
.proc PlaceOnScreen
    ADD A,<(Screen/SCREEN_COLUMNS)
    LD L,A
    LD H,>(Screen/SCREEN_COLUMNS)
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD D,0
    LD A,E
    AND SCREEN_COLUMNS-1
    LD E,A
    ADD HL,DE
    LD DE,[InputBuffer]
    SBC HL,DE
    ADD HL,DE
    RET C                               ; above the typed line
    RST $20
    .byte ErrorCode::BAD_POSITION
.endproc

    Header "PLOT", At

;; `PLOT` ( x y mode -- ). Clears a dot, a quarter of a character, with mode 0, sets it with 1, leaves it with 2 and
;; changes it with 3.
.proc Plot
    .word Code
    Code:
    CALL PopToBC
    RST $18
    LD [IX+PlotY-SystemVariables],E
    SRL E
    RL C                                ; C = the mode and whether it is the upper half
    LD A,SCREEN_LINES-1                 ; the line, from the top
    SUB E
    RST $18
    LD [IX+PlotX-SystemVariables],E
    SRL E
    RL C                                ; and whether it is the right half
    CALL PlaceOnScreen
    LD A,[HL]
    AND %01111000
    CP MOSAIC
    LD A,[HL]
    JR Z,HaveCharacter
    LD A,MOSAIC                         ; another character counts as an empty one
    HaveCharacter:
    LD E,A

    ; D = the bits of the character's code to change: 4 for the lower right quarter, 2 for the upper left and 1 for the
    ; upper right.
    LD D,INVERSE|%00000111              ; all, for the lower left one: only the other colors of a code have that
    LD A,C
    AND %00000011
    LD B,A
    JR Z,HaveQuarter
    CPL
    ADD A,2
    ADC A,3
    LD D,A
    LD B,E
    HaveQuarter:
    LD A,C
    RRCA
    RRCA
    RRCA                                ; carry = bit 0 of the mode
    SBC A,A
    BIT 3,C                             ; mode 3 changes the bits, and 2 doesn't
    JR NZ,Change
    XOR E                               ; bit 7: is the bit to be 1? In a code with <INVERSE>, a set quarter has a 0.
    RLCA
    SBC A,A
    XOR B                               ; for the lower left quarter B is 0: change all bits if bit 7 isn't right
    Change:
    AND D
    XOR E
    LD [HL],A
    JP [IY]
.endproc

    Header "BEEP", Plot

;; `BEEP` ( m n -- ). Makes a tone of n milliseconds, whose period is m times 8 microseconds.
.proc Beep
    .word ListCode
    .word Over
    Byte 125                            ; n * 125 / m periods
    .word Swap, Scale, MachineCode
    RST $18
    CALL PopToBC                        ; BC = m
    LD HL,$00F9                         ; m, less the rest of a half period, and $100 for the count in H
    ADD HL,BC
    INC L
    DI

    ; IN moves the loudspeaker one way, and OUT the other.
    NextPeriod:
    LD A,SPACE_ROW
    IN A,[<KeyboardPort]
    RRCA
    JR NC,Break
    CALL WaitHalfPeriod
    DEC DE
    LD A,D
    OUT [<KeyboardPort],A
    CALL WaitHalfPeriod
    OR E
    JP NZ,NextPeriod
    EI
    JP [IY]
    Break:
    RST $20
    .byte ErrorCode::BREAK
.endproc

;; Waits for half a period of a tone.
;; In: H = the high byte of m + 249; L = the low byte plus 1
;; Out: BC = $FF00
;; Keeps: A, DE, HL
.proc WaitHalfPeriod
    LD B,L
    LD C,H
    Wait:
    DJNZ Wait
    DEC B
    DEC C
    JP NZ,Wait
    RET
.endproc

    Header "INKEY", Beep

;; `INKEY` ( -- character ). The character of the key that is down, or 0.
.proc InKey
    .word Code
    Code:
    CALL ScanKeyboard
    LD E,A
    LD D,0
    RST $10
    JP [IY]
.endproc

    Header "IN", InKey

;; `IN` ( port -- byte ). Reads a port.
.proc PortIn
    .word Code
    Code:
    CALL PopToBC
    LD D,0
    IN E,[C]
    RST $10
    JP [IY]
.endproc

    Header "OUT", PortIn

;; `OUT` ( byte port -- ). Writes to a port.
.proc PortOut
    .word Code
    Code:
    CALL PopToBC
    RST $18
    OUT [C],E
    JP [IY]
.endproc
