; retrocore: style=strict

;; Evaluates the arguments of statements: an expression as an integer (<EvaluateInteger>) or as a byte
;; (<EvaluateByte>).

;; Works out the last column where a comma in `PRINT` starts a print zone, and stores it in <LastPrintZone>.
;;
;; Zones are 14 columns wide. The last one starts at the width less its remainder by 14, less 14: 56 for 80 columns,
;; and 14 for 40.
;;
;; <WidthStatement> comes here with only AL right, a mistake. DL is 0 when it has changed the width with the function
;; keys' line off. That gives 230 or 232, so a comma never starts a new line. `WIDTH 40` on the monochrome display has
;; DL = 40 and AL = 80, which gives 16.
;;
;; In: AL, DL = the width of the screen
;; Out: AL = the column
;; Keeps: BX, CX, DX
.proc SetLastPrintZone
    sub al, $0E                         ; the remainder by 14, less 14
    jae SetLastPrintZone
    add al, $1C                         ; the remainder plus 14

    ; The width less that.
    not al
    inc al
    add al, dl
    mov [LastPrintZone], al
    ret
.endproc

;; Evaluates the expression after the next character as an integer.
;;
;; In: BX = the text, at the character before the expression
;; Out: DX = the integer, BX = the text after it, AL = DH, zero = set if it is 0 to 255, sign = set if it is negative
;; Errors: Overflow for a number that is not from -32768 to 32767, and the errors of <EvaluateExpression>
;; Also: GETINT (GWBAS)
.proc SkipAndEvaluateInteger
    call GetNextCharacter
    ; Falls into <EvaluateInteger>.
.endproc

;; Evaluates the expression at BX as an integer.
;;
;; In: BX = the text, at the expression
;; Out: DX = the integer, BX = the text after it, AL = DH, zero = set if it is 0 to 255, sign = set if it is negative
;; Errors: Overflow for a number that is not from -32768 to 32767, and the errors of <EvaluateExpression>
;; Also: GETIN2 (GWBAS)
.proc EvaluateInteger
    call EvaluateExpression
    ; Falls into <ConvertToInteger>.
.endproc

;; Converts the value in the accumulator to an integer in DX.
;;
;; In: AccumulatorLow = the value
;; Out: DX = the integer, AL = DH, zero = set if it is 0 to 255, sign = set if it is negative
;; Errors: Overflow for a number that is not from -32768 to 32767, Type mismatch for a string
;; Keeps: BX
;; Also: INTFR2 (GWBAS)
.proc ConvertToInteger
    push bx
    call CintFunction                   ; BX = the integer
    xchg bx, dx
    pop bx
    mov al, dh                          ; the flags tell about the high byte
    or al, al
    ret
.endproc

;; Evaluates the expression after the next character as a byte.
;;
;; In: BX = the text, at the character before the expression
;; Out: AL, DL = the byte, BX = the text after it, zero = set at the end of the statement
;; Errors: Illegal function call for a negative number or one past 255, and the errors of <EvaluateInteger>
;; Also: GTBYTC (GWBAS)
.proc SkipAndEvaluateByte
    call GetNextCharacter
    ; Falls into <EvaluateByte>.
.endproc

;; Evaluates the expression at BX as a byte.
;;
;; In: BX = the text, at the expression
;; Out: AL, DL = the byte, BX = the text after it, zero = set at the end of the statement
;; Errors: Illegal function call for a negative number or one past 255, and the errors of <EvaluateInteger>
;; Also: GETBYT (GWBAS)
.proc EvaluateByte
    call EvaluateExpression
    ; Falls into <ConvertToByte>.
.endproc

;; Converts the value in the accumulator to a byte, and reads the character at BX again.
;;
;; In: AccumulatorLow = the value, BX = the text
;; Out: AL, DL = the byte, BX = the text past any spaces, zero = set at the end of the statement
;; Errors: Illegal function call for a negative number or one past 255, and the errors of <ConvertToInteger>
;; Also: CONINT (GWBAS)
.proc ConvertToByte
    call ConvertToInteger
    je IsByte
    jmp IllegalFunctionCall             ; negative, or past 255
    IsByte:
    ; Read the character again for its flags.
    dec bx
    call GetNextCharacter
    mov al, dl
    ret
.endproc
