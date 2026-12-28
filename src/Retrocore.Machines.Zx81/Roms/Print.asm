; retrocore: style=strict

;; Printing: a character goes to the screen's text or to the printer's line.

;; Prints the character for a digit that is a 0 at a number's start, if there is to be one.
;; In: E = the character, or $FF for none
;; Also: LEAD_SP (ZX81ROM)
.proc PrintLeadingSpace
    LD A,E
    AND A
    RET M
    JR PrintCharacter
.endproc

;; Prints a digit of a number, or for a 0 at its start what E says.
;; In: HL = the number; BC = the digit's place: -1000, -100 or -10; E = a space, `0` or $FF
;; Out: HL = what is left; E = `0` once a digit is printed
;; Also: OUT_DIGIT (ZX81ROM)
.proc PrintPlace
    XOR A
    ;; Also: DIGIT_INC (ZX81ROM)
    Subtract:
    ADD HL,BC
    INC A
    JR C,Subtract
    SBC HL,BC
    DEC A
    JR Z,PrintLeadingSpace
.endproc

;; Prints a digit, or a letter from 10 on.
;; In: A = its value
;; Also: OUT_CODE (ZX81ROM)
.proc PrintDigit
    LD E,'0'
    ADD A,E
    ;; Also: OUT_CH (ZX81ROM)
    Print:
    AND A
    JR Z,PrintCharacter::Space
.endproc

;; Prints a character that is no space, for <Restart10>.
;; In: A = the character
;; Keeps: BC, DE, HL
;; Also: PRINT_CH (ZX81ROM)
.proc PrintCharacter
    RES NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    ;; Prints a space, or any character, and leaves <NO_LEADING_SPACE> as it is.
    ;; Also: PRINT_SP (ZX81ROM)
    Space:
    EXX
    PUSH HL
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR NZ,ToPrinter
    CALL PrintOnScreen
    JR Done
    ;; Also: LPRINT_A (ZX81ROM)
    ToPrinter:
    CALL PrintOnPrinter
    ;; Also: PRINT_EXX (ZX81ROM)
    Done:
    POP HL
    EXX
    RET
.endproc

;; Puts a character into the screen's text.
;;
;; With little RAM the screen's lines end after their last character, so the text may have to grow.
;; In: A = the character
;; Errors: Out of screen, Out of memory
;; Also: ENTER_CH (ZX81ROM)
.proc PrintOnScreen
    LD D,A
    LD BC,[PrintColumn]
    LD A,C
    CP COLUMN_0
    JR Z,TestLine
    ;; Also: TEST_N_L (ZX81ROM)
    TestNewLine:
    LD A,NEWLINE
    CP D
    JR Z,NextLine
    LD HL,[PrintAddress]
    CP [HL]                             ; the line ends here
    LD A,D
    JR NZ,Store
    DEC C
    JR NZ,Grow                          ; it isn't full
    INC HL
    LD [PrintAddress],HL
    LD C,COLUMN_0
    DEC B
    LD [PrintColumn],BC
    ;; Also: TEST_LOW (ZX81ROM)
    TestLine:
    LD A,B
    CP [IY+LowerLines-ErrorNumber]
    JR Z,OutOfScreen                    ; the lower lines are the editor's
    AND A
    JR NZ,TestNewLine
    ;; Also: REPORT_5 (ZX81ROM)
    OutOfScreen:
    LD L,ErrorCode::OUT_OF_SCREEN
    JP ReportErrorInL
    ;; Also: EXPAND_1 (ZX81ROM)
    Grow:
    CALL MakeOneSpace
    EX DE,HL
    ;; Also: WRITE_CH (ZX81ROM)
    Store:
    LD [HL],A
    INC HL
    LD [PrintAddress],HL
    DEC [IY+PrintColumn-ErrorNumber]
    RET
    ;; Also: WRITE_N_L (ZX81ROM)
    NextLine:
    LD C,COLUMN_0
    DEC B
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JP SetScreenPosition
.endproc
