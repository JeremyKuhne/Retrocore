; retrocore: style=strict

;; Floating-point functions: `SQR`, the ^ operator, `INT`, `LOG`, `RND`, `COS`, `SIN`, `TAN` and `ATN`, with the
;; normalizing, the rounding and the overflow handling that all the arithmetic shares. It also holds `NEXT`, and the
;; number fields of `PRINT USING`.
;;
;; A single-precision number in registers is in BX and DX: BH is the exponent, BL the sign and the high seven bits of
;; the mantissa, and DX the rest.

;; Returns the square root of the accumulator (the `SQR` function).
;;
;; The exponent is made 0 or 1, so the number lies from 0.5 up to 2. Four steps of Newton's method, each the mean of
;; the estimate and the number divided by it, then give the root, starting from the number itself. Half of the old
;; exponent is added at the end.
;;
;; In: FAC = the number, single precision
;; Out: FAC = the square root
;; Errors: `Illegal function call` for a negative number
;; Also: SQR (GWBAS)
.proc SqrFunction
    call GetNumberSign
    jns NotNegative
    jmp IllegalFunctionCall
    NotNegative:
    jne Reduce
    ret                                 ; the root of 0 is 0
    Reduce:
    mov al, [Fac]
    shr al, 1                           ; half the exponent; carry = the odd one
    push ax
    mov byte [Fac], $40
    rcl byte [Fac], 1                   ; $80, or $81 for an odd exponent
    mov bx, ArgumentLow
    call StoreSingleWords               ; keep the number
    mov cx, 4
    NextStep:
    push cx
    call PushSingleWords                ; the estimate
    mov dx, [ArgumentLow]
    mov bx, [ArgumentMiddle]
    call DivideBxDx
    pop dx
    pop bx
    call AddBxDx
    dec byte [Fac]                      ; half of the sum
    pop cx
    je Zero
    loop NextStep
    pop ax
    add al, $C0                         ; half of the exponent's bias of $80
    add [Fac], al
    ret
    Zero:
    jmp SetZero
.endproc

.if VERSION >= 2
;; Raises a single-precision number to a power (the ^ operator).
;;
;; A whole power below 32768 is worked out by <PowerByMultiplying>, and any other by <PowerByLogarithm>. A negative
;; power is worked out as a positive one, and <InvertPower> takes the reciprocal. Anything to the power 0 is 1. Only
;; the first overflow is reported, and <ClearOverflowState> ends that at the return.
;;
;; C1.00 tested the exponent of the wrong number in the check for too large a power of a negative number.
;;
;; In: BX:DX = the number, FAC = the power, both single precision
;; Out: FAC = the result
;; Errors: `Illegal function call` for a negative number and a power that is not whole, or is 2^24 or more
.proc PowerOfSingle
    mov di, ClearOverflowState-ROM_BASE
    push di
    mov di, OverflowPrint
    mov byte [di], 1                    ; report one overflow only
    call GetNumberSign
    jne PowerNotZero
    jmp ExpFunction                     ; the exponential of 0 is 1
    ;; Also: FP10 (GWBAS)
    PowerNotZero:
    jns PowerPositive
    or bh, bh
    jne CheckNumber
    jmp DivisionByZeroResult            ; zero to a negative power
    ;; Also: FP20 (GWBAS)
    PowerPositive:
    or bh, bh
    jne CheckNumber
    jmp SetZero
    ;; Also: FP25 (GWBAS)
    CheckNumber:
    or bl, bl
    jns CheckPower

    ; A negative number needs a whole power: compare it with its own whole part.
    cmp byte [Fac], $99
    jb CheckWhole
    jmp IllegalFunctionCall
    ;; Also: FP27 (GWBAS)
    CheckWhole:
    push dx
    push bx
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call FloorSingle
    pop bx
    pop dx
    call CompareBxDx
    call LoadBxDx                       ; the power again
    pop bx
    pop dx
    je CheckPower
    jmp IllegalFunctionCall
    ;; Also: FP30 (GWBAS)
    CheckPower:
    mov al, [AccumulatorHigh]
    or al, al
    jns ChooseMethod
    mov di, InvertPower-ROM_BASE        ; a negative power: 1 divided by the result
    push di
    and al, $7F
    mov [AccumulatorHigh], al
    ;; Also: FP30A (GWBAS)
    ChooseMethod:
    push bx
    push dx
    or bl, $7F                          ; the sign flag is the number's sign, and zero and carry are clear
    pushf
    push word [AccumulatorHigh]
    push word [AccumulatorLow]
    call FloorSingle
    pop dx
    pop bx                              ; BX:DX = the power
    call CompareBxDx
    jne PowerByLogarithm                ; not whole
    push dx
    push bx
    xor dx, dx
    mov bx, $9000                       ; 32768
    call CompareBxDx
    pop bx
    pop dx
    jns PowerByLogarithm                ; whole, but 32768 or more
    popf
    pop dx
    pop bx
    jmps PowerByMultiplying
.endproc

;; A byte that does nothing, left by the change from C1.00.
UnusedPowerByte:
    .byte $90

;; Replaces the accumulator by its reciprocal, at the end of a negative power.
.proc InvertPower
    xor dx, dx
    mov bx, $8100                       ; 1
    jmp DivideBxDx
.endproc
.else
;; Raises a single-precision number to a power (the ^ operator).
;;
;; A whole power below 32768 is worked out by <PowerByMultiplying>, and any other by <PowerByLogarithm>. A negative
;; power is worked out as a positive one, and <InvertPower> takes the reciprocal. Anything to the power 0 is 1. Only
;; the first overflow is reported, and <ClearOverflowState> ends that at the return.
;;
;; In: BX:DX = the number, FAC = the power, both single precision
;; Out: FAC = the result
;; Errors: `Illegal function call` for a negative number that is 2^24 or more, or whose power is not whole
.proc PowerOfSingle
    mov di, ClearOverflowState-ROM_BASE
    push di
    mov di, OverflowPrint
    mov byte [di], 1                    ; report one overflow only
    call GetNumberSign
    jne PowerNotZero
    jmp ExpFunction                     ; the exponential of 0 is 1
    PowerNotZero:
    jns PowerPositive
    or bh, bh
    jne CheckNumber
    jmp DivisionByZeroResult            ; zero to a negative power
    PowerPositive:
    or bh, bh
    jne CheckNumber
    jmp SetZero
    CheckNumber:
    or bl, bl
    jns CheckPower

    ; A negative number needs a whole power: compare it with its own whole part.
    cmp bh, $99                         ; the number's exponent; the power's was meant
    jb CheckWhole
    jmp IllegalFunctionCall
    CheckWhole:
    push dx
    push bx
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call FloorSingle
    pop bx
    pop dx
    call CompareBxDx
    call LoadBxDx                       ; the power again
    pop bx
    pop dx
    je CheckPower
    jmp IllegalFunctionCall
    CheckPower:
    mov al, [AccumulatorHigh]
    or al, al
    jns ChooseMethod
    mov di, InvertPower-ROM_BASE        ; a negative power: 1 divided by the result
    push di
    and al, $7F
    mov [AccumulatorHigh], al
    ChooseMethod:
    push bx
    push dx
    or bl, $7F                          ; the sign flag is the number's sign, and zero and carry are clear
    pushf
    push word [AccumulatorHigh]
    push word [AccumulatorLow]
    call FloorSingle
    pop dx
    pop bx                              ; BX:DX = the power
    call CompareBxDx
    jne PowerByLogarithm                ; not whole
    push dx
    push bx
    mov dx, 0
    mov bx, $9000                       ; 32768
    call CompareBxDx
    pop bx
    pop dx
    jns PowerByLogarithm                ; whole, but 32768 or more
    popf
    pop dx
    pop bx
    jmp PowerByMultiplying
.endproc

;; Replaces the accumulator by its reciprocal, at the end of a negative power.
.proc InvertPower
    mov dx, 0
    mov bx, $8100                       ; 1
    jmp DivideBxDx
.endproc
.endif

;; Finishes <PowerOfSingle> as the exponential of the power times the number's logarithm.
;;
;; A negative number with an odd power has <NegateFloat> put on the stack, which negates the result.
;;
;; In: BX:DX = the power without its sign, FAC = its whole part, the stack = the flags with the number's sign, then the
;;     number
;; Out: FAC = the result
;; Also: FP34 (GWBAS)
.proc PowerByLogarithm
    popf
    jns LoadNumber                      ; a positive number; carry is clear
    push bx
    push dx
    call FloorToInteger
    mov al, dl
    call NormalizeSingle
    pop dx
    pop bx
    rcr al, 1                           ; carry = set for an odd power
    ;; Also: FP40 (GWBAS)
    LoadNumber:
    pop word [AccumulatorLow]
    pop word [AccumulatorHigh]
    lahf
    and byte [AccumulatorHigh], $7F
    sahf
    jae TakeLogarithm
    mov di, NegateFloat-ROM_BASE
    push di
    ;; Also: FP60 (GWBAS)
    TakeLogarithm:
    push bx
    push dx
    call LogFunction
    pop dx
    pop bx
    call MultiplyBxDx
    jmp ExpFunction
.endproc

;; Finishes <PowerOfSingle> for a whole power, by repeated squaring.
;;
;; The power's bits are taken from the lowest up. For each, the number on the stack is multiplied into the result when
;; the bit is 1, and then it is squared if any bits are left.
;;
;; In: BX:DX = the number, FAC = the power, whole, positive and below 32768
;; Out: FAC = the result
;; Also: XTON (GWBAS)
.proc PowerByMultiplying
    push bx
    push dx
    call FloorToInteger
    mov [Argument], dx                  ; the bits of the power that are left
    mov word [AccumulatorLow], 0
    mov word [AccumulatorHigh], $8100   ; the result so far: 1
    ;; Also: XTON10 (GWBAS)
    NextBit:
    shr word [Argument], 1
    jae CheckMore
    pop dx
    pop bx
    push bx
    push dx
    call MultiplyBxDx
    ;; Also: XTON20 (GWBAS)
    CheckMore:
    test word [Argument], $FFFF
    je Done
    pop dx
    pop bx
    call PushSingleWords                ; keep the result
    call LoadBxDx
    call MultiplyBxDx                   ; square the number
    pop dx
    pop bx
    call PushSingleWords                ; stack the square
    call LoadBxDx                       ; the result again
    jmps NextBit
    ;; Also: XTON30 (GWBAS)
    Done:
    pop dx
    pop bx
    ret
.endproc

;; Rounds the double-precision accumulator down to a whole number.
;;
;; In: FAC = the number, double precision
;; Out: FAC = the largest whole number that is not above it
.proc FloorDouble
    mov cl, [Fac]
    sub cl, $B8
    jae ShiftDoubleToInteger::Done      ; 2^55 or more: whole already
    neg cl                              ; this sets carry: normalize the result
    ; Falls into <ShiftDoubleToInteger>.
.endproc

;; Shifts the double-precision accumulator right until its mantissa is an integer, rounded down.
;;
;; A negative number has 1 subtracted from its mantissa before the shift and added after it. So it is rounded away from
;; zero, which is down.
;;
;; In: FAC = the number, CL = the bits to shift, not 0, carry = set to normalize the result
;; Out: FAC = the whole number when carry was set; otherwise AccumulatorDoubleLow = its size as a 7-byte integer
.proc ShiftDoubleToInteger
    pushf
.if VERSION = 3
    test byte [Fac], $FF
    jne Shift
    popf                                ; the PCjr's version returns a zero at once
    ret
    Shift:
    mov bx, AccumulatorLow+1            ; the upper word of the mantissa
    mov al, [bx+1]
    mov [bx+3], al                      ; the sign goes to ResultSign
    or al, al
    pushf
    call PrepareDoubleShift             ; set the mantissa's top bit, and the exponent of an integer
    popf
    pushf
    jns Positive
    call DecrementDoubleMantissa
    nop
.else
    mov bx, AccumulatorLow+1            ; the upper word of the mantissa
    mov al, [bx+$0001]
    mov [bx+$0003], al                  ; the sign goes to ResultSign
    or al, al
    pushf
    or al, $80                          ; the mantissa's top bit is always 1, and the sign was in its place
    mov [bx+$0001], al
    mov byte [bx+$0002], $B8            ; the exponent of an integer
    popf
    pushf
    jns Positive
    call DecrementDoubleMantissa
.endif
    ;; Also: DNT10 (GWBAS)
    Positive:
    xor ch, ch
    call ShiftDoubleRight
    popf
    jns ClearGuard
    call IncrementDoubleMantissa
    ;; Also: DNT15 (GWBAS)
    ClearGuard:
    mov byte [AccumulatorGuard], 0
    popf
    jae Done
    jmp NormalizeDouble
    ;; Also: DNT20 (GWBAS)
    Done:
    ret
.endproc

;; Shifts a mantissa of four words right, filling with zeros.
;;
;; In: BX = the address of its highest word, CX = the bits to shift, not 0
;; Out: CX = 0
;; Keeps: AX, BX, DX, SI, DI
;; Also: SHRD10 (GWBAS)
.proc ShiftDoubleRight
    push cx
    push bx
    clc
    call RotateDoubleRight              ; one bit
    pop bx
    pop cx
    loop ShiftDoubleRight
    ret
.endproc

;; Subtracts 1 from the 7-byte mantissa of the double-precision accumulator, which must not be zero.
;;
;; Keeps: AX, BX, CX, DX
;; Also: DINTA (GWBAS)
.proc DecrementDoubleMantissa
    push bx
    mov bx, AccumulatorDoubleLow
    ;; Also: DINA10 (GWBAS)
    NextWord:
    sub word [bx], 1
    jae Done
    inc bx                              ; borrow from the next word
    inc bx
    jmps NextWord
    ;; Also: DINA20 (GWBAS)
    Done:
    pop bx
    ret
.endproc

;; Adds 1 to the 7-byte mantissa of the double-precision accumulator.
;;
;; Keeps: AX, BX, CX, DX
;; Also: ADD1D (GWBAS)
.proc IncrementDoubleMantissa
    push bx
    mov bx, AccumulatorDoubleLow
    ;; Also: ADD10 (GWBAS)
    NextByte:
    inc byte [bx]
    jne Done
    inc bx                              ; carry into the next byte
    jmps NextByte
    ;; Also: ADD20 (GWBAS)
    Done:
    pop bx
    ret
.endproc

;; Rounds the single-precision accumulator down to a whole number.
;;
;; In: FAC = the number, single precision
;; Out: FAC = the largest whole number that is not above it
.proc FloorSingle
    mov cl, [Fac]
    sub cl, $98
    jae ShiftSingleToInteger::RestoreSign ; 2^23 or more: whole already
    neg cl                              ; this sets carry: normalize the result
    ; Falls into <ShiftSingleToInteger>.
.endproc

;; Shifts the single-precision accumulator right until its mantissa is an integer, rounded down.
;;
;; A negative number has 1 subtracted from its mantissa before the shift and added after it. So it is rounded away from
;; zero, which is down.
;;
;; In: FAC = the number, CL = the bits to shift, carry = set to normalize the result
;; Out: FAC = the whole number when carry was set; otherwise BL:DX = it as a signed 24-bit integer
;; Also: QINTX (GWBAS)
.proc ShiftSingleToInteger
.if VERSION = 3
    mov dx, [AccumulatorLow]
    call LoadSingleOrZero               ; BX = the upper word; for a zero this returns to our caller with BL:DX = 0
    nop
    pushf
.else
    pushf
    mov dx, [AccumulatorLow]
    mov bx, [AccumulatorHigh]
.endif
    or bl, bl
    pushf
    mov [ResultSign], bl
    mov byte [Fac], $98                 ; the exponent of a 24-bit integer
    or bl, $80                          ; the mantissa's top bit is always 1, and the sign was in its place
    popf
    pushf
    jns Positive
    sub dx, 1
    sbb bl, 0
    ;; Also: INT10 (GWBAS)
    Positive:
    xor ch, ch
    or cl, cl
    je Shifted
    ;; Also: INT11 (GWBAS)
    ShiftRight:
    shr bl, 1
    rcr dx, 1
    loop ShiftRight
    ;; Also: INT12 (GWBAS)
    Shifted:
    popf
    lahf                                ; keep the number's sign
    jns CheckNormalize
    inc dx
    jne CheckNormalize
    inc bl
    ;; Also: INT15 (GWBAS)
    CheckNormalize:
    popf
    jae RestoreSign
    xor ah, ah                          ; no bits below the mantissa
    jmp NormalizeSingle
    ;; Also: INT20 (GWBAS)
    RestoreSign:
    sahf
    ; Falls into <NegateIfMinus>.
.endproc

;; Negates the 24-bit integer in BL:DX when the sign flag is set.
;;
;; In: BL:DX = the integer, sign = set to negate it
;; Out: BL:DX = the integer
;; Keeps: AX, BH, CX
;; Also: NGBLDX (GWBAS)
.proc NegateIfMinus
    jns Done
    not dx
    not bl
    add dx, 1                           ; not INC, which leaves carry alone
    adc bl, 0
    ;; Also: INT30 (GWBAS)
    Done:
    ret
.endproc

;; Converts the single-precision accumulator to a signed 24-bit integer, rounding down.
;;
;; The accumulator does not keep its value.
;;
;; In: FAC = the number, below 2^24 in size
;; Out: BL:DX = the integer
;; Also: QINT (GWBAS)
.proc FloorToInteger
    mov cl, $98
    sub cl, [Fac]
    clc                                 ; do not normalize
    jmps ShiftSingleToInteger
.endproc

;; Returns the natural logarithm of the accumulator (the `LOG` function).
;;
;; The mantissa, from 0.5 up to 1, gives a logarithm to the base 2 as the quotient of two polynomials. The exponent is
;; added to it, and the sum is multiplied by the natural logarithm of 2.
;;
;; In: FAC = the number, single precision
;; Out: FAC = its logarithm
;; Errors: `Illegal function call` for zero or a negative number
;; Also: LOG (GWBAS)
.proc LogFunction
    call GetNumberSign
    jle NotPositive
    mov dx, 0
    mov bx, $8100                       ; 1
    call CompareBxDx
    jne SplitNumber
    mov [AccumulatorLow], dx            ; exactly 0 for 1
    mov [AccumulatorHigh], dx
    ret
    ;; Also: LOG10 (GWBAS)
    SplitNumber:
    mov al, [Fac]
    sub al, $80
    cbw
    push ax                             ; the exponent as a signed integer
    mov byte [Fac], $80                 ; leaves the mantissa
    call PushSingleWords
    mov bx, LogNumerator-ROM_BASE
    call EvaluatePolynomial
    pop dx
    pop bx
    call PushSingleWords                ; the numerator
    call LoadBxDx                       ; the mantissa again
    mov bx, LogDenominator-ROM_BASE
    call EvaluatePolynomial
    pop dx
    pop bx
    call DivideBxDx
    pop dx
    call PushSingleWords
    call FloatInteger                   ; the exponent
    pop dx
    pop bx
    call AddBxDx
    mov bx, $8031
    mov dx, $7218                       ; BX:DX = 0.6931472, the logarithm of 2
    jmp MultiplyBxDx
    ;; Also: LG100 (GWBAS)
    NotPositive:
    jmp IllegalFunctionCall
.endproc

;; Reports `NEXT without FOR` for <StepLoop>.
;; Also: NF1 (GWBAS)
.proc ReportNextWithoutFor
    jmp NextWithoutFor
.endproc

;; Runs `NEXT`: steps the loop's variable, and goes back to the statement after the `FOR` unless the loop is finished.
;;
;; When a list of variables follows, the next one is stepped as soon as a loop is finished.
;;
;; In: BX = the text after NEXT, zero = set if no variable follows
;; Errors: `NEXT without FOR`, and `Overflow` when an integer variable leaves the integer range
;; Also: NEXT (GWBAS)
.proc NextLoopStatement
    lahf
    xchg ah, al
    push ax
    mov al, 1                           ; add the step
    jmps StepFromFor::SetMode
.endproc

;; Tests for `FOR` whether its loop runs at all.
;;
;; `FOR` has stacked its entry, and goes on here as if the program were at the loop's `NEXT`. The variable gets its
;; first value, <ForStart>, and the step is not added.
;;
;; In: BX = the text after the matching NEXT, the stack = the flags in the low byte of a word: zero set if no variable
;;     follows
;; Also: NEXTS (GWBAS)
.proc StepFromFor
    xor al, al
    ;; Also: NEXTS1 (GWBAS)
    SetMode:
    mov [SteppingLoop], al
    pop ax
    xchg al, ah
    sahf
    mov dx, 0                           ; no variable: take the innermost loop
    ; Falls into <StepLoop>.
.endproc

;; Steps the loop of the variable named at BX, or the innermost loop if none is named.
;;
;; A `FOR` entry on the stack is, from its lowest address: a word with <TOKEN_FOR> in its high byte, the loop
;; variable's address, the address of its NEXT's text, the sign of the step, the type of the loop ($FF for integer),
;; the step, the limit, the FOR's line number and the text after the FOR statement. The step and the limit are
;; single-precision numbers. In an integer loop they are words, with four filler bytes before them. The entry must be
;; for this same `NEXT`.
;;
;; In: BX = the text, zero = set if no variable follows, DX = 0 for any loop then
;; Errors: `NEXT without FOR`, and `Overflow` when an integer variable leaves the integer range
;; Also: NEXTC (GWBAS)
.proc StepLoop
    mov [NextText], bx
    je FindEntry
    call FindVariable                   ; DX = the variable's address
    ;; Also: NEXTC1 (GWBAS)
    FindEntry:
    mov [Work], bx                      ; the text after the variable, for FinishLoop
    call FindForFrame
    jne ReportNextWithoutFor
    mov sp, bx                          ; drop what was pushed after the entry, and the variable's address
    mov si, [NextText]
    cmp [bx], si
    jne ReportNextWithoutFor            ; the entry belongs to another NEXT
    push dx                             ; the variable's address again: the entry stays if the loop goes on
    mov ah, [bx+$0002]
    push ax                             ; AH = the sign of the step
    push dx
    add bx, 4
    test byte [bx+$FFFF], $80
    js StepIntegerLoop
    mov cx, 2
    cld
    mov si, bx
    mov di, AccumulatorLow
    rep
    movsw                               ; the accumulator = the step; SI = the address of the limit
    pop bx
    push si
    push bx
    test byte [SteppingLoop], $FF
    jne AddStep
    mov si, ForStart
    sub di, 4
    mov cx, 2
    rep
    movsw                               ; from FOR: the accumulator = the first value
    xor al, al
    je StoreValue                       ; always
    ;; Also: NXTDO (GWBAS)
    AddStep:
    call AddSingleAt                    ; the variable plus the step
    ;; Also: NXTDOA (GWBAS)
    StoreValue:
    pop di
    mov si, AccumulatorLow
    mov cx, 2
    cld
    rep
    movsw
    pop si
    mov dx, [si]
    mov cx, [si+$0002]
    add si, 4
    push si                             ; the address of the FOR's line in the entry
    call CompareSingle                  ; AL = the sign of the variable less the limit
    jmps EndOrRepeatLoop
.endproc

;; Steps an integer loop variable.
;;
;; In: BX = the address of the four filler bytes before the step in the `FOR` entry, the stack = the variable's
;;     address, then the step's sign
;; Also: INTNXT (GWBAS)
.proc StepIntegerLoop
    add bx, 4                           ; skip the filler
    mov cx, [bx]                        ; the step
    inc bx
    inc bx
    pop si
    mov dx, [si]
    test byte [SteppingLoop], $FF
    jne AddStep
    mov dx, [ForStart]                  ; from FOR: the first value
    jmps StoreValue
    ;; Also: INXTDO (GWBAS)
    AddStep:
    add dx, cx
    jo FinishLoop::Overflowed
    ;; Also: IFORIN (GWBAS)
    StoreValue:
    mov [si], dx
    push dx
    mov dx, [bx]                        ; the limit
    inc bx
    inc bx
    pop ax
    push bx                             ; the address of the FOR's line in the entry
    call CompareIntegers                ; AL = the sign of the variable less the limit
    ; Falls into <EndOrRepeatLoop>.
.endproc

;; Ends the loop when its variable is past the limit, and otherwise goes on after the `FOR` statement.
;;
;; In: AL = the sign of the variable less the limit, the stack = the address of the FOR's line in the entry, then the
;;     step's sign in the high byte of a word
;; Also: FINNXT (GWBAS)
.proc EndOrRepeatLoop
    pop bx
    pop cx
    sub al, ch                          ; the same sign: the variable is past the limit
    call LoadFourBytes                  ; DX = the FOR's line, CX = its text; the flags stay
    je FinishLoop
    mov [CurrentLine], dx
    mov dx, cx
    xchg dx, bx
    jmp ContinueFor
.endproc

;; Drops the entry of a finished loop, and steps the next variable after a comma or runs the next statement.
;;
;; In: BX = the address after the entry on the stack
;; Also: LOOPDN (GWBAS)
.proc FinishLoop
    mov sp, bx
    mov [StatementStack], bx
    mov bx, [Work]                      ; the text after the variable
    cmp byte [bx], ','
    jne Done
.if VERSION >= 2
    call StepNextVariable               ; this does not return, so the CALL below is left over
.else
    call GetNextCharacter
.endif
    call StepLoop                       ; a CALL, for the return address that FindForFrame skips; it does not return
    ;; Also: OV1 (GWBAS)
    Overflowed:
    jmp NumberOverflow
    Done:
    jmp NextStatement
.endproc

;; Shifts the double-precision mantissa left until its top bit is 1, and rounds it.
;;
;; Whole bytes are moved while the high byte is zero. At most 57 bits are shifted (56 in C1.00): after that, or when
;; the exponent runs out, the number is zero.
;;
;; In: AccumulatorGuard = the mantissa's eight bytes with the guard byte, Fac = its exponent, ResultSign = the sign
;; Out: FAC = the number
.proc NormalizeDouble
    push cx
    push bx
    push si
    push di
    push dx
.if VERSION >= 2
    mov dl, 57                          ; the bits it may still be shifted
.else
    mov dl, 56
.endif
    mov bx, AccumulatorGuard
    ;; Also: NORD5 (GWBAS)
    CheckNumber:
    mov di, AccumulatorHigh
    mov si, Fac
    jmps CheckHighByte
    ;; Also: NORD10 (GWBAS)
    ShiftBit:
    push bx
    mov cx, 4
    clc
    ;; Also: NORD20 (GWBAS)
    ShiftWord:
    rcl word [bx], 1
    inc bx
    inc bx
    loop ShiftWord
    pop bx
    test byte [bx], $40
    jne KeepLostBit
    CountBit:
    dec byte [si]
    je Finish
    dec dl
    je Finish
    ;; Also: NORD30 (GWBAS)
    CheckHighByte:
    test byte [di], $FF
    js Finish
    jne ShiftBit
    sub byte [si], 8                    ; the high byte is zero: move the others up
    jbe Finish
    sub dl, 8
    jbe Finish
    mov si, AccumulatorLow+1
    mov cx, 7
    std
    rep
    movsb
    and byte [AccumulatorGuard], $20
    jmps CheckNumber

    ; Bit 5 of the guard byte stands for bits that were lost. It must not move up, so it is set again.
    KeepLostBit:
    or byte [bx], $20
    jmps CountBit
    ;; Also: NORD40 (GWBAS)
    Finish:
    pop dx
    pop di
    pop si
    pop bx
    pop cx
    jbe Underflowed
    jmp RoundDouble
    ;; Also: NORD50 (GWBAS)
    Underflowed:
    jmp SetDoubleZero
.endproc

.if VERSION >= 2
;; Shifts a single-precision mantissa left until its top bit is 1, then rounds it and stores the number.
;;
;; When the exponent runs out, or all bits are zero, the number is zero.
;;
;; In: BL:DX = the mantissa, AH = the byte below it, Fac = the exponent, ResultSign = the sign
;; Out: FAC = the number
.proc NormalizeSingle
    mov bh, [Fac]
    mov cx, 4
    ;; Also: NOR10 (GWBAS)
    CheckHighByte:
    or bl, bl
    js Store
    jne ShiftBit
    sub bh, 8                           ; the high byte is zero: move the others up
    jb Zero
    mov bl, dh
    mov dh, dl
    mov dl, ah
    xor ah, ah
    loop CheckHighByte
    je Zero                             ; always: the XOR has set zero
    ;; Also: NOR15 (GWBAS)
    ShiftBit:
    clc
    rcl ah, 1
    rcl dx, 1
    rcl bl, 1
    dec bh
    jne CheckHighByte
    ;; Also: NOR17 (GWBAS)
    Zero:
    jmp SetZero
    ;; Also: NOR20 (GWBAS)
    Store:
    mov [Fac], bh
    jmp RoundSingle
.endproc

;; The end of C1.00's <NormalizeSingle>, which was longer; nothing uses these bytes.
UnusedNormalizeBytes:
    .byte $CC, $20, $EB, $F4, $88, $3E, $A6, $04
    .byte $E9, $78, $04
.else
;; Shifts a single-precision mantissa left until its top bit is 1, then rounds it and stores the number.
;;
;; When the exponent runs out, or the first three bytes and bit 5 of AH are zero, the number is zero. Bit 5 of AH stands
;; for bits that were lost, so it is set again when it moves up.
;;
;; In: BL:DX = the mantissa, AH = the byte below it, Fac = the exponent, ResultSign = the sign
;; Out: FAC = the number
.proc NormalizeSingle
    mov bh, [Fac]
    mov cx, 3
    CheckHighByte:
    or bl, bl
    js Store
    jne ShiftBit
    sub bh, 8                           ; the high byte is zero: move the others up
    jb Zero
    mov bl, dh
    mov dh, dl
    mov dl, ah
    and ah, $20
    loop CheckHighByte
    je Zero
    ShiftBit:
    clc
    rcl ah, 1
    rcl dx, 1
    rcl bl, 1
    test ah, $40
    jne KeepLostBit
    CountBit:
    dec bh
    jne CheckHighByte
    Zero:
    jmp SetZero
    KeepLostBit:
    or ah, $20
    jmps CountBit
    Store:
    mov [Fac], bh
    jmp RoundSingle
.endproc
.endif

;; Prints `Overflow` and makes the result infinity. No error is raised, and the program goes on.
;;
;; In: ResultSign = the result's sign, BH = 0 to make it positive whatever its sign is, ValueType = its type
;; Out: FAC = the largest number of the type
;; Keeps: BX
.proc OverflowResult
    push bx
    call WarnOverflow
    pop bx
    ret
.endproc

;; Does <OverflowResult>'s work, using BX.
;; Also: OVFLS (GWBAS)
.proc WarnOverflow
    call SetInfinity
    mov bx, ErrorMessages+$56-ROM_BASE  ; Overflow
    jmps PrintMathWarning
.endproc

;; Prints `Division by zero` and makes the result infinity. No error is raised, and the program goes on.
;;
;; In: ResultSign = the result's sign, BH = 0 to make it positive whatever its sign is, ValueType = its type
;; Out: FAC = the largest number of the type
;; Keeps: BX
.proc DivisionByZeroResult
    push bx
    call WarnDivisionByZero
    pop bx
    ret
.endproc

;; Does <DivisionByZeroResult>'s work, using BX.
;; Also: DIV0S (GWBAS)
.proc WarnDivisionByZero
    call SetInfinity
    mov bx, ErrorMessages+$AF-ROM_BASE  ; Division by zero
    ; Falls into <PrintMathWarning>.
.endproc

;; Prints a message and a new line, unless <OverflowPrint> says that one has been printed already.
;;
;; In: BX = the message's offset in the ROM, ending in a zero byte
;; Out: OverflowPrint = 2 if it was 1
;; Also: DV010 (GWBAS)
.proc PrintMathWarning
    cmp byte [OverflowPrint], 1
    js Print                            ; 0: print every one
    jne Done                            ; 2: this is not the first
    mov byte [OverflowPrint], 2
    ;; Also: DV015 (GWBAS)
    Print:
    call PrintConsoleText
    mov al, $0D
    call PrintConsoleCharacter
    mov al, $0A
    call PrintConsoleCharacter
    ;; Also: DV020 (GWBAS)
    Done:
    ret
.endproc

;; Puts the largest number of the accumulator's type into it: 1.701412E+38, or the negative of that.
;;
;; It is positive when BH is zero, whatever the sign. <AddBxDx> comes here with BH = 0, so a sum of two negative
;; numbers that overflows becomes positive.
;;
;; In: ResultSign = the sign, BH = 0 for the positive number in any case, ValueType = the type
;; Out: FAC = the number
;; Also: DOINF (GWBAS)
.proc SetInfinity
    cld
    or bh, bh
    mov si, PositiveInfinity-ROM_BASE
    je Copy
    test byte [ResultSign], $80
    jns Copy
    mov si, NegativeInfinity-ROM_BASE
    ;; Also: INF10 (GWBAS)
    Copy:
    call TestType
    jb Single
    mov di, AccumulatorDoubleLow
    mov cx, 4
    jmps NextWord
    ;; Also: INF20 (GWBAS)
    Single:
    add si, 4                           ; the upper half is the largest single
    mov di, AccumulatorLow
    mov cx, 2
    NextWord:
    cs
    movsw
    loop NextWord
    ret
.endproc

;; Works out x times a polynomial of x squared, which has only odd powers of x.
;;
;; In: FAC = x, single precision, BX = the table's offset in the ROM, as for <EvaluatePolynomial>
;; Out: FAC = the value
.proc EvaluateOddPolynomial
    call PushSingleWords
    push bx
    call GetBxDx
    call MultiplyBxDx                   ; x squared
    pop bx
    call EvaluatePolynomial
    pop dx
    pop bx
    jmp MultiplyBxDx
.endproc

;; Works out a polynomial of x by Horner's rule: starting with the coefficient of the highest power, it multiplies by x
;; and adds the next one.
;;
;; The table is a byte with the number of coefficients, and then the coefficients, the highest power's first, in single
;; precision.
;;
;; In: FAC = x, single precision, BX = the table's offset in the ROM
;; Out: FAC = the value
.proc EvaluatePolynomial
    cs
    mov al, [bx]
    cbw
    call PushSingleWords                ; stack x, then the count
    push ax
    inc bx
    cs
    mov ax, [bx]                        ; the accumulator = the first coefficient
    mov [AccumulatorLow], ax
    add bx, 2
    cs
    mov ax, [bx]
    mov [AccumulatorHigh], ax
    add bx, 2
    ;; Also: POL10 (GWBAS)
    NextCoefficient:
    pop ax
    pop dx
    pop cx
    dec ax
    je Done
    push cx
    push dx
    push ax
    push bx
    xchg bx, cx                         ; BX:DX = x
    call MultiplyBxDx
    pop bx
    push bx
    cs
    mov dx, [bx]
    cs
    mov bx, [bx+$0002]
    call AddBxDx
    pop bx
    add bx, 4
    jmps NextCoefficient
    ;; Also: POL30 (GWBAS)
    Done:
    ret
.endproc

;; Writes a floating-point number into a `PRINT USING` field.
;;
;; A field without an exponent takes the 7 or 16 digits of the number from <ScaleToDigits>. If they reach further to
;; the right than the field does, the number is divided by ten for each one too many, so that it is rounded at the
;; field's last place. Zeros fill the places that no digit reaches. A number of 10^16 or more is written as `PRINT`
;; does it, after a %.
;;
;; In: BX = where the digits go, FAC = the number without its sign, AL = the format's flags, FormatFlags = the format,
;;     FieldDigits = its digits before the point, FieldDecimals = its places after it, counting the point
;; Out: BX = the text, ending in a zero byte
.proc FormatFloatField
    push bx
    shr al, 1
    jae CheckSize
    jmp FormatExponentField
    ;; Also: PUF10 (GWBAS)
    CheckSize:
    mov bx, TenToSixteenth-ROM_BASE     ; 10^16
    call CopyDoubleConstant
    call CompareNumberAt
    jb CountDigits
    pop bx
    call FormatFree
    dec bx
    mov byte [bx], '%'
    ret
    ;; Also: PUF30 (GWBAS)
    CountDigits:
    call TestType
    mov ch, 16                          ; CH = the digits that PutDigits writes
    jae Scale
    mov ch, 7
    ;; Also: PUF40 (GWBAS)
    Scale:
    call GetNumberSign
    je Scaled                           ; zero needs no scaling; AL = 0
    call ScaleToDigits                  ; AL = the power of ten that is still to come
    ;; Also: PUF50 (GWBAS)
    Scaled:
    pop bx
    js HasFraction

    ; An integer: leading zeros, the digits, and a zero for each power of ten still to come.
    mov dl, al
    add al, ch
    sub al, [FieldDigits]
    jns PutWhole
    neg al
    call PutZeros
    ;; Also: PUF60 (GWBAS)
    PutWhole:
    xor cl, cl
    call PlacePointAndCommas
    push word [FieldDecimals]           ; PutPointOrComma counts in these bytes
    push dx
    call PutDigits
    pop dx
    pop word [FieldDecimals]
    push word [FieldDecimals]
    xor al, al
    or al, dl
    je PutPlaces
    call PutZerosAndPoint
    call PutPointOrComma
    ;; Also: PUF70 (GWBAS)
    PutPlaces:
    pop word [FieldDecimals]
    push word [FieldDecimals]
    mov al, [FieldDecimals]
    jmp PutTrailingZeros

    ; Some digits lie after the point: -DL of them. CL = the digits too many for the field, as a negative number.
    ;; Also: PUF80 (GWBAS)
    HasFraction:
    mov dl, al
    mov al, [FieldDecimals]
    or al, al
    je HavePlaces
    dec al                              ; not counting the point
    ;; Also: PUF90 (GWBAS)
    HavePlaces:
    mov dh, al                          ; DH = the field's places after the point
    add al, dl
    mov cl, al
    js CheckDrop
    xor al, al
    mov cl, al
    CheckDrop:
    jns PlaceNumber
    ;; Also: PUF100 (GWBAS)
    DropDigit:
    push ax
    push cx
    push dx
    push bx
    call DivideByTen
    pop bx
    pop dx
    pop cx
    pop ax
    inc al
    js DropDigit
    mov ah, cl
    ;; Also: PUF110 (GWBAS)
    PlaceNumber:
    mov al, dl
    sub al, cl
    add al, ch                          ; AL = the digits before the point
    jns StartsBeforePoint

    ; The first digit comes after the point: zeros for the field's digits, the point, and more zeros.
    mov al, [FieldDigits]
    call PutZeros
    mov byte [bx], '.'
.if VERSION >= 2
    mov [Work2], bx                     ; the point's address, for FitField
    inc bx
    xor cl, cl

    ; When the field has more places than the digits need, this gives too many zeros: .001 with 12 places is written as
    ; .000001.
    mov al, dh
    sub al, ch                          ; the zeros after the point, if the digits fill the field
    jmp FinishSmallField
.else

    ; C1.00 fails here. PutFieldDigits takes two words off the stack that nothing has put there, so BASIC goes astray
    ; for a number like .00001 in a field like #.########.
    inc bx
    xor cl, cl
    xor al, al
    sub al, dl
    sub al, ch                          ; the zeros after the point
    call PutZeros
    jmps PutFieldDigits
.endif
    ;; Also: PUF120 (GWBAS)
    StartsBeforePoint:
    mov al, [FieldDigits]
    push dx                             ; for PutFieldDigits
    push word [FieldDecimals]
    sub al, ch
    sub al, dl
    add al, cl
    js SetPoint
    call PutZeros
    ;; Also: PUF130 (GWBAS)
    SetPoint:
    call PlacePointAndCommas
    ; Falls into <PutFieldDigits>.
.endproc

;; Writes the digits of a number with a fraction into a `PRINT USING` field, then the zeros after them.
;;
;; When the last digit is just before the decimal point, the field loses its point, also when the format has one.
;;
;; In: BX = where the digits go, FAC = the number scaled for the field, CX = the counts for <PutPointOrComma>, the
;;     stack = the word at <FieldDecimals> as the format has it, then DL = the power of ten that the digits had, a
;;     negative number
;; Out: BX = the text, ending in a zero byte
.proc PutFieldDigits
    push word [FieldDecimals]
    call PutDigits
    mov al, [FieldDigits]               ; 0 only if the point was written last
    pop word [FieldDecimals]
    or al, al
    pop ax                              ; AL = the field's places after the point, plus one for the point
    pop dx
    jne FillPlaces
    mov bx, [Work2]
    jmp FitField
    ;; Also: PUF150 (GWBAS)
    FillPlaces:
    add al, dl
    dec al
    js Done
    call PutZeros
    ;; Also: PUF160 (GWBAS)
    Done:
    jmp FitField
.endproc

;; Sets the counts to the decimal point and to the first comma for <PutPointOrComma>.
;;
;; In: CH = the number's digits, DL = the power of ten still to come, CL = the digits dropped, as a negative number
;; Out: CH = the digits before the point plus 1, CL = the same for the first comma, or 0 without commas
;; Keeps: BX, DX, SI, DI
;; Also: DPCOM (GWBAS)
.proc PlacePointAndCommas
    mov al, ch
    add al, dl
    sub al, cl
    inc al
    mov ch, al
    ;; Also: DPC10 (GWBAS)
    SubtractThree:
    sub al, 3
    jg SubtractThree
    add al, 3                           ; 1, 2 or 3
    mov cl, al
    mov al, [FormatFlags]
    and al, $40
    jne Done
    mov cl, al
    Done:
    ret
.endproc

;; Writes a floating-point number into a `PRINT USING` field with an exponent.
;;
;; The field holds as many digits as it has places, less one for the sign when that comes first. If the number has more
;; digits, it is divided by ten for each one too many and rounded.
;;
;; In: FAC = the number without its sign, FormatFlags = the format, FieldDigits = its digits before the point,
;;     FieldDecimals = its places after it, counting the point, the stack = where the digits go
;; Out: BX = the text, ending in a zero byte
.proc FormatExponentField
    call TestType
    mov ah, 7                           ; AH = the digits that PutDigits writes
    jb CheckZero
    mov ah, 16
    ;; Also: PFE10 (GWBAS)
    CheckZero:
    call GetNumberSign
    pop bx
    stc                                 ; carry = set for zero, which has no exponent
    je CountPlaces
    push bx
    push ax
    call ScaleToDigits                  ; AL = the power of ten; carry = clear
    pop dx
    pop bx
    mov ah, dh
    ;; Also: PFE20 (GWBAS)
    CountPlaces:
    pushf
    push ax
    mov dx, [FieldDecimals]
    or dh, dh
    pushf
    or dl, dl
    je AddPlaces
    dec dl                              ; not counting the point
    ;; Also: PFE30 (GWBAS)
    AddPlaces:
    add dh, dl
    popf
    je CompareDigits
    test byte [FormatFlags], 4
    jne CompareDigits
    dec dh                              ; the sign takes a place
    ;; Also: PFE40 (GWBAS)
    CompareDigits:
    sub dh, ah
    mov ah, dh                          ; AH = the places more than the number has digits
    push ax
    js DropDigits
    jmp NothingDropped

    ; Too many digits: divide them off and round.
    ;; Also: PFE45 (GWBAS)
    DropDigits:
    push bx
    push ax
    ;; Also: PFE50 (GWBAS)
    DropDigit:
    push ax
    call DivideByTen
    pop ax
    inc ah
    jne DropDigit
    call AddHalf
    call IntFunction

    ; If the rounding has given one more digit, divide by ten again and add 1 to the exponent. AH is negative, so it
    ; steps back from 10^7 or 10^16 in the table.
    pop ax
    push ax
    mov cx, 3
    shl ah, cl                          ; eight bytes for each power
    call TestType
    jb CompareSingle
    mov al, ah
    cbw
    mov bx, TenToSixteenth-ROM_BASE     ; 10^16
    add bx, ax
    call CopyDoubleConstant
    call CompareDoubleAt
    jmps CheckRoundUp
    ;; Also: PFE55 (GWBAS)
    CompareSingle:
    mov bx, Ten+$34-ROM_BASE            ; the upper four bytes of 10^7
    mov al, ah
    cbw
    add bx, ax
    call CopySingleConstant
    call CompareSingleAt
    ;; Also: PFE57 (GWBAS)
    CheckRoundUp:
    pop ax
    pop bx
    js SetPoint                         ; the number is smaller than the power
    pop ax
    pop cx
    inc cl                              ; the exponent
    push cx
    push ax
    push bx
    push ax
    call DivideByTen
    pop ax
    pop bx
    jmps SetPoint
    ;; Also: PFE65 (GWBAS)
    NothingDropped:
    xor ah, ah

    ; PutDigits always writes 7 or 16 digits, so a zero comes first for each one that was dropped. The point follows
    ; them and the field's digits.
    ;; Also: PFE66 (GWBAS)
    SetPoint:
    neg ah
    mov al, [FieldDigits]
    add ah, al
    inc ah                              ; PutPointOrComma wants one more
    or al, al
    je PutNumber
    test byte [FormatFlags], 4
    jne PutNumber
    dec ah                              ; the sign takes a place
    ;; Also: PFE70 (GWBAS)
    PutNumber:
    mov ch, ah
    xor cl, cl                          ; no commas
    pop ax
    push word [FieldDecimals]
    push ax
    mov [FieldDigits], ch
    call PutDigits
    pop ax
    or ah, ah
    jle CheckPoint
    mov al, ah                          ; zeros for the places after the last digit
    call PutZerosAndPoint
    ;; Also: PFE80 (GWBAS)
    CheckPoint:
    pop ax
    mov [FieldDecimals], ax
    or al, al
    jne AddExponent
    dec bx                              ; no places after the point: drop a point that ends the digits
    mov al, [bx]
    cmp al, '.'
    je SavePoint
    inc bx
    ;; Also: PFE90 (GWBAS)
    SavePoint:
    mov [Work2], bx                     ; where the point would be, for FitField
    ;; Also: PFE100 (GWBAS)
    AddExponent:
    pop ax
    popf
    jb PutIt                            ; zero: AL = 0
    add al, ah
    mov ah, [FieldDigits]
    sub al, ah
    or ah, ah
    je PutIt
    test byte [FormatFlags], 4
    jne PutIt
    inc al                              ; one digit less stands before the point
    ;; Also: PFE110 (GWBAS)
    PutIt:
    or al, al
    call PutExponent
    mov bx, cx
    jmp FitField
.endproc

;; Converts a number to text in a `PRINT USING` field.
;;
;; In: AL = the format: bit 7 = always set by `PRINT USING`, bit 6 = commas, bit 5 = leading asterisks, bit 4 = a
;;     floating $, bit 3 = a + on positive numbers, bit 2 = the sign after the number, bit 0 = exponential notation
;;     (^^^^), CH = the field's digits before the decimal point, CL = the places after it, counting the point, FAC =
;;     the number, ValueType = its type
;; Out: BX = the text in <NumberBuffer>, ending in a zero byte, with a % first when the number does not fit
;; Errors: `Type mismatch` for a string, from C1.10 on
;; Also: PUFOUT (GWBAS)
.proc FormatWithFlags
    mov ah, al
    test ah, $40
    mov ah, 3                           ; three digits between commas
    jne Store
    xor ah, ah
    ;; Also: PFO05 (GWBAS)
    Store:
    mov [FormatFlags], ax
    mov [FieldDecimals], cx
    mov ah, al
    mov bx, NumberBuffer+1              ; the first byte is for a % that may be needed
    mov byte [bx], ' '
    test ah, 8
    je CheckSign
    mov byte [bx], '+'
    CheckSign:
    push bx
    call GetNumberSign
    pop bx
    jns PutFirstZero
    mov byte [bx], '-'
    push bx
    call NegateNumber
    pop bx
    PutFirstZero:
    inc bx
    mov byte [bx], '0'
    call TestType
    mov ax, [FormatFlags]
    mov cx, [FieldDecimals]
    js Integer
    jmp FormatFloatField
    Integer:
    jmp FormatIntegerField
.endproc

;; Finishes the text of a `PRINT USING` field: suppresses the leading zeros, puts the sign, and fits it into the field.
;;
;; The text starts at the address that leaves as many characters before the decimal point as the field has. While there
;; are more, a leading space or asterisk is dropped, or the 0 before a fraction. If that is not enough, a % goes before
;; the number.
;;
;; In: BX = the end of the text, Work2 = the address of its decimal point, FormatFlags = the format, FieldDigits =
;;     its digits before the point
;; Out: BX = the text, ending in a zero byte
.proc FitField
    push bx
    call SuppressLeadingZeros
    pop bx
    je PutEnd
    mov [bx], ch                        ; the sign after the number
    inc bx
    ;; Also: PFX10 (GWBAS)
    PutEnd:
    mov byte [bx], 0
    mov bx, NumberBuffer
    ;; Also: PFX20 (GWBAS)
    NextStart:
    inc bx
    ;; Also: PFX30 (GWBAS)
    CheckFit:
    mov di, [Work2]
    mov dx, [FieldDecimals]             ; nothing uses this
    mov al, [FieldDigits]
    xor ah, ah
    sub di, bx
    sub di, ax
    je Done                             ; it fits
    mov al, [bx]
    cmp al, ' '
    je NextStart
    cmp al, '*'
    je NextStart

    ; Stack the sign and the $, and look for a 0 that has a point and a digit after it. AH = 1 marks the last word to
    ; pop.
    mov ah, 1
    dec bx
    push bx                             ; where a % would go
    ;; Also: PFX40 (GWBAS)
    StackCharacter:
    push ax
    call GetNextNumberCharacter
    xor ah, ah
    cmp al, '-'
    je StackCharacter
    cmp al, '+'
    je StackCharacter
    cmp al, '$'
    je StackCharacter
    cmp al, '0'
    jne DoesNotFit
    inc bx
    call GetNextNumberCharacter
    jae DoesNotFit
    dec bx                              ; BX = the address of the point
    jmps NextStacked
    ;; Also: PFX50 (GWBAS)
    MoveUp:
    dec bx
    mov [bx], al                        ; over the 0, or the character after it
    ;; Also: PFX60 (GWBAS)
    NextStacked:
    pop ax
    or ah, ah
    je MoveUp
    add sp, 2
    jmps CheckFit
    ;; Also: PFX70 (GWBAS)
    DoesNotFit:
    pop ax
    or ah, ah
    je DoesNotFit
    pop bx
    mov byte [bx], '%'
    ;; Also: PFX90 (GWBAS)
    Done:
    ret
.endproc

;; Writes an integer into a `PRINT USING` field.
;;
;; In: BX = where the digits go, AccumulatorLow = the number without its sign, FormatFlags = the format, FieldDigits =
;;     its digits before the point, FieldDecimals = its places after it, counting the point
;; Out: BX = the text, ending in a zero byte
.proc FormatIntegerField
    mov ax, [FormatFlags]
    mov cl, ah                          ; 3 for commas, or 0
    mov ch, 6                           ; the point follows the five digits
    shr al, 1
    mov dx, [FieldDecimals]
    jae PutLeadingZeros
    push bx                             ; with an exponent: as single precision
    push dx
    call IntegerToSingle
    xor al, al
    pop dx
    jmp FormatExponentField
    ;; Also: PI10 (GWBAS)
    PutLeadingZeros:
    mov al, dh
    sub al, 5
    js PutNumber
    call PutZeros
    ;; Also: PI20 (GWBAS)
    PutNumber:
    push dx
    call PutInteger
    pop ax
    push ax
    ; Falls into <PutTrailingZeros>.
.endproc

;; Writes the zeros after the decimal point of a whole number in a `PRINT USING` field, and finishes the field.
;;
;; In: BX = the address after the point, AL = the field's places after it, counting the point, the stack = the word at
;;     <FieldDecimals> as the format has it
;; Out: BX = the text, ending in a zero byte
.proc PutTrailingZeros
    or al, al
    jne PutPlaces
    dec bx                              ; no places: the point goes too
    ;; Also: PI30 (GWBAS)
    PutPlaces:
    dec al
    js Finish
    call PutZeros
    mov byte [bx], 0
    ;; Also: PI40 (GWBAS)
    Finish:
    pop word [FieldDecimals]
    jmp FitField
.endproc

;; Returns a random number from 0 up to 1 (the `RND` function).
;;
;; A positive argument gives the next number, and zero the last one again. A negative argument is itself the seed from
;; which the next number is made.
;;
;; In: FAC = the argument, single precision
;; Out: FAC = the number
.proc RndFunction
    call GetNumberSign
    je RepeatRandom
    jns AdvanceRandom
    mov ax, [AccumulatorLow]
    mov [LastRandomNumber], ax
    mov al, [AccumulatorHigh]
    mov [LastRandomHigh], al
    ; Falls into <AdvanceRandom>.
.endproc

.if VERSION >= 2
;; Makes the next random number: the last one, a 24-bit integer, times 214013, plus 2531011, without the carries.
;;
;; The number is the mantissa of a single-precision number below 1.
;;
;; A missing change of segment spoils it. The high byte of the last number should take part, but the byte at the same
;; offset in the ROM is used instead. So the next number depends only on the low 16 bits, and the numbers repeat after
;; 65536. C1.00 has the same mistake in another place. A part of that product also stays in AH, so the number returned
;; is rounded and can differ from the one kept in its last bit.
;;
;; Out: FAC = the number, LastRandomNumber = the low 16 bits of its mantissa, LastRandomHigh = the high 8, ValueType =
;;     4
.proc AdvanceRandom
    mov ax, [LastRandomNumber]
    cs
    mul word [RandomMultiplier-ROM_BASE] ; the low words
    mov di, ax
    mov cl, dl                          ; CL adds up the high byte
    cs
    mov al, [RandomMultiplierHigh-ROM_BASE]
    mul byte [LastRandomNumber]
    add cl, al
    cs                                  ; a mistake: it reads the ROM, not LastRandomHigh
    mov al, [$000D]
    cs
    mul byte [RandomMultiplier-ROM_BASE]
    add cl, al
    xor al, al
    cs
    mov dx, [RandomIncrement-ROM_BASE]
    add dx, di
    cs
    mov bl, [RandomIncrementHigh-ROM_BASE]
    adc bl, cl
    mov [ResultSign], al                ; positive
    mov al, $80                         ; the exponent of a number below 1
    mov [Fac], al
    mov [LastRandomNumber], dx
    mov [LastRandomHigh], bl
    mov al, 4
    mov [ValueType], al
    jmp NormalizeSingle
.endproc

;; Fills the room that C1.00's <AdvanceRandom> took; nothing uses these bytes.
UnusedRandomBytes:
    .byte $00, $00, $00
.else
;; Makes the next random number: the last one, a 24-bit integer, times a constant, plus another, without the carries.
;;
;; The number is the mantissa of a single-precision number below 1. The multiplier should be 214013 and the addend
;; 2531011, but the high byte of both is wrong. That of the multiplier is read from the data segment, where the program
;; or its variables may be, because a change of segment is missing (<MisreadMultiplier>). That of the addend is taken
;; from the middle byte.
;;
;; Out: FAC = the number, LastRandomNumber = the low 16 bits of its mantissa, LastRandomHigh = the high 8, ValueType =
;;     4
.proc AdvanceRandom
    mov ax, [LastRandomNumber]
    cs
    mul word [RandomMultiplier-ROM_BASE] ; the low words
    mov di, ax
    mov cl, dl                          ; CL adds up the high byte
    mov al, [MisreadMultiplier]
    xor ah, ah
    mul word [LastRandomNumber]
    add cl, al
    xor ah, ah
    mov al, [LastRandomHigh]
    cs
    mul word [RandomMultiplier-ROM_BASE]
    add cl, al
    xor ah, ah                          ; no bits below the mantissa
    cs
    mov dx, [RandomIncrement-ROM_BASE]
    add dx, di
    cs
    mov bl, [RandomIncrementMiddle-ROM_BASE] ; the middle byte again; the next one was meant
    adc bl, cl
    mov [ResultSign], ah                ; positive
    mov al, $80                         ; the exponent of a number below 1
    mov [Fac], al
    mov [LastRandomNumber], dx
    mov [LastRandomHigh], bl
    mov al, 4
    mov [ValueType], al
    jmp NormalizeSingle
.endproc
.endif

;; Makes a seed from AX and the 32 words from <NumberBuffer> on, then the next random number. Nothing in the ROM calls
;; it.
;;
;; In: AX = a number to add
;; Out: FAC = the number
.proc SeedFromMemory
    mov bx, NumberBuffer
    mov cx, 32
    NextWord:
    add ax, [bx]
    inc bx
    inc bx
    loop NextWord
    and al, $FE
    mov [LastRandomNumber], ax
    jmps AdvanceRandom
.endproc

;; Returns the last random number again, for an argument of zero.
;;
;; Out: FAC = the number
.proc RepeatRandom
    mov dx, [LastRandomNumber]
    mov bl, [LastRandomHigh]
    xor ax, ax
    mov al, $80                         ; the exponent of a number below 1
    mov [Fac], al
    mov [ResultSign], ah                ; positive
    jmp NormalizeSingle
.endproc

;; Rounds a double by its guard byte, and puts the sign in.
;;
;; A guard byte of exactly one half rounds to the even neighbour.
;;
;; If the rounding overflows the largest exponent, C1.00 drops its own return address and returns to its caller's
;; caller. Later versions leave BX on the stack, so <OverflowResult> returns to that address, and BASIC goes astray.
;;
;; In: AccumulatorGuard = the mantissa's eight bytes with the guard byte, its top bit 1, Fac = its exponent, ResultSign
;;     = the sign
;; Out: FAC = the number
.proc RoundDouble
    push bx
    push cx
    mov bx, AccumulatorGuard
    add word [bx], $80                  ; half of the mantissa's last place, and the mantissa's low byte
    mov cx, 3
    jae Rounded
    CarryUp:
    inc bx
    inc bx
    inc word [bx]
    jne Rounded
    loop CarryUp
    inc byte [Fac]                      ; the mantissa was all ones
    rcr word [bx], 1
    Rounded:
    pop cx
    je Overflowed                       ; the exponent has become 0
    test byte [AccumulatorGuard], $FF
    jne PutSign
    and byte [AccumulatorDoubleLow], $FE ; it was exactly a half: make the result even
    PutSign:
    mov bx, AccumulatorHigh
    mov al, [bx]
    mov ah, [bx+$0002]                  ; ResultSign
    and al, $7F
    and ah, $80
    or ah, al
    mov [bx], ah
    pop bx
    ret
    ;; Also: RDD30 (GWBAS)
    Overflowed:
.if VERSION >= 2
    nop
    nop
    nop
.else
    add sp, 4
.endif
    jmp OverflowResult
.endproc

;; Rounds a single-precision mantissa by the upper three bits of the byte below it, and stores the number.
;;
;; In: BL:DX = the mantissa, its top bit 1, AH = the byte below it, Fac = the exponent, ResultSign = the sign
;; Out: FAC = the number
.proc RoundSingle
    and ah, $E0
    ; Falls into <RoundSingleByAh>.
.endproc

;; Rounds a single-precision mantissa by the byte below it, and stores the number.
;;
;; AH = $80, exactly one half, rounds to the even neighbour.
;;
;; In: BL:DX = the mantissa, its top bit 1, AH = the byte below it, Fac = the exponent, ResultSign = the sign
;; Out: FAC = the number
.proc RoundSingleByAh
    add ah, $80
    jae Store
    pushf
    inc dx
    jne CheckHalf
    popf
    inc bl
    jne Store
    stc
    rcr bl, 1                           ; the mantissa was all ones
    inc byte [Fac]
    jne Store
.if VERSION >= 2
    nop
.else
    pop ax                              ; C1.00 returns to its caller's caller after an overflow here
.endif
    jmp OverflowResult
    ;; Also: TSTEVN (GWBAS)
    CheckHalf:
    popf
    jne Store
    and dl, $FE                         ; it was exactly a half: make the result even
    ;; Also: PAKSP (GWBAS)
    Store:
    push si
    mov si, AccumulatorLow
    mov [si], dx
    inc si
    inc si
    mov bh, [ResultSign]
    and bx, $807F                       ; the sign from BH, the mantissa from BL
    or bl, bh
    mov [si], bl
    pop si
    ret
.endproc

;; Counts the zeros at the end of the accumulator's integer, for <FormatFloat>.
;;
;; The number is divided by ten, rounded down and multiplied by ten again until this changes it.
;;
;; In: FAC = the number from <ScaleToDigits>, CL = the count to add to
;; Out: CL = the count plus the zeros
;; Keeps: CH
.proc CountEndingZeros
    mov si, cx
    call PushByType                     ; keep the accumulator
    mov cx, si
    push cx
    call TestType
    jb CheckSingle
    cmp byte [Fac], $B8
    jns IsWhole
    jmps MakeWhole
    ;; Also: SI31 (GWBAS)
    CheckSingle:
    cmp byte [Fac], $98
    jns IsWhole
    ;; Also: SI32 (GWBAS)
    MakeWhole:
    call AddHalf
    call IntFunction
    ;; Also: SI20 (GWBAS)
    IsWhole:
    mov bx, ZerosNumber
    call StoreNumberWords
    pop cx
    ;; Also: SI30 (GWBAS)
    NextZero:
    push cx
    mov di, ZerosPrevious
    mov bx, ZerosNumber
    call CopyNumberWords
    mov bx, ZerosNumber
    call LoadNumberWords
    call DivideByTen
    call IntFunction
    mov bx, ZerosNumber
    call StoreNumberWords               ; the number without its last digit
    call MultiplyByTen
    mov bx, ZerosPrevious+6             ; the comparison starts at the upper word
    call TestType
    jae Compare
    sub bx, 4                           ; which is lower for a single
    ;; Also: SI35 (GWBAS)
    Compare:
    call CompareStoredNumber
    pop cx
    jne Done
    inc cl
    jmps NextZero
    ;; Also: SI40 (GWBAS)
    Done:
    mov bp, cx
    call PopByType
    mov cx, bp
    ret
.endproc

.if VERSION >= 2
;; Returns the cosine of the accumulator, in radians (the `COS` function).
;;
;; It is the sine of the angle plus a quarter of a turn.
;;
;; In: FAC = the angle, single precision
;; Out: FAC = its cosine, single precision
.proc CosFunction
    and byte [AccumulatorHigh], $7F     ; the cosine does not depend on the sign
    call ReduceAngle
    call LoadOne
    mov byte [Argument], $7F            ; an exponent two lower makes 1 a quarter
    call AddDouble
    call TakeFraction
    jmps SineOfTurns
.endproc

;; The end of a call that C1.00 had here; nothing uses these bytes.
UnusedCosineBytes:
    .byte $65, $ED

;; Returns the sine of the accumulator, in radians (the `SIN` function).
;;
;; C1.00 rounds the angle to single precision as soon as the whole turns are dropped. Later versions stay in double
;; precision until it is reduced to a quarter of a turn, which keeps more digits right.
;;
;; In: FAC = the angle, single precision
;; Out: FAC = its sine, single precision
;; Also: SIN (GWBAS)
.proc SinFunction
    mov ax, [AccumulatorHigh]
    cmp ah, $77
    jae CheckSign
    ret                                 ; below 2^-10: the sine is the angle
    ;; Also: SIN10 (GWBAS)
    CheckSign:
    or al, al
    jns Positive
    and al, $7F
    mov [AccumulatorHigh], al
    mov ax, NegateFloat-ROM_BASE        ; negate the result at the end
    push ax
    ;; Also: SIN20 (GWBAS)
    Positive:
    call ReduceAngle
    ; Falls into <SineOfTurns>.
.endproc

;; Returns the sine of an angle given in turns.
;;
;; In: FAC = the angle, from 0 up to 1 turn, double precision
;; Out: FAC = its sine, single precision
;; Also: SIN30 (GWBAS)
.proc SineOfTurns
    mov al, [Fac]
    or al, al
    je FindQuadrant
    add byte [Fac], 2                   ; in quarter turns
    ;; Also: SIN31 (GWBAS)
    FindQuadrant:
    call SplitWholePart                 ; the argument is now 0, 1, 2 or 3
    mov ax, [ArgumentHigh]
    cmp ah, $82                         ; the exponent of 2 and 3
    pushf                               ; zero = set in the second half turn, where the sine is negative
    test ah, 1                          ; the exponent of 1 is odd
    jne SaveDirection
    test al, $40                        ; the mantissa of 3 has this bit
    ;; Also: SIN40 (GWBAS)
    SaveDirection:
    pushf                               ; zero = clear for 1 and 3, where the sine goes back
    call SubtractWholePart
    popf
    je ToTurns
    mov bx, PowersOfTen-ROM_BASE        ; 1
    call LoadArgumentConstant
    call SubtractFromArgument           ; 1 less the angle
    ;; Also: SIN50 (GWBAS)
    ToTurns:
    sub byte [Fac], 2
    jae MakeSingle
    call SetDoubleZero                  ; it was 0
    ;; Also: SIN51 (GWBAS)
    MakeSingle:
    call DoubleToSingle
    mov al, [Fac]
    cmp al, $74
    jae UsePolynomial
    mov dx, $0FDB                       ; a small angle: its sine is the angle in radians
    mov bx, $8349                       ; BX:DX = 6.283185, 2 pi
    call MultiplyBxDx
    jmps SetSign
    ;; Also: SIN60 (GWBAS)
    UsePolynomial:
    mov bx, SinCoefficients-ROM_BASE
    call EvaluateOddPolynomial
    ;; Also: SIN65 (GWBAS)
    SetSign:
    popf
    jne Done
    xor byte [AccumulatorHigh], $80
    ;; Also: SIN70 (GWBAS)
    Done:
    ret
.endproc

;; Converts an angle from radians to turns and drops the whole turns.
;;
;; In: FAC = the angle, positive, single precision
;; Out: FAC = the angle, from 0 up to 1 turn, double precision
;; Also: RR (GWBAS)
.proc ReduceAngle
    mov bx, InverseTwoPi-ROM_BASE       ; 1 divided by 2 pi
    call LoadArgumentConstant
    call SingleToDouble
    call MultiplyDouble
    ; Falls into <TakeFraction>.
.endproc

;; Subtracts the whole part from the double-precision accumulator.
;;
;; Out: FAC = the fraction
;; Also: RR1 (GWBAS)
.proc TakeFraction
    call SplitWholePart
    ; Falls into <SubtractWholePart>.
.endproc

;; Subtracts the double-precision argument from the accumulator.
;;
;; Out: FAC = FAC less the argument
;; Also: RR2 (GWBAS)
.proc SubtractWholePart
    call SubtractFromArgument           ; the argument less the accumulator
    jmp NegateFloat
.endproc

;; Puts the whole part of the double-precision accumulator into the argument.
;;
;; Out: ArgumentLow = the whole part, FAC = the number as it was
;; Also: RR3 (GWBAS)
.proc SplitWholePart
    call PushByType
    call FloorDouble
    call AccumulatorToArgument
    call PopByType
    ret
.endproc

;; Puts 1 into the double-precision argument.
;; Also: ONEARG (GWBAS)
.proc LoadOne
    mov bx, PowersOfTen-ROM_BASE
    jmp LoadArgumentConstant
.endproc

;; The end of C1.00's <SplitWholePart>, the last of a call and a `ret`; nothing uses these bytes.
UnusedReductionBytes:
    .byte $B8, $F0, $C3
.else
;; Returns the cosine of the accumulator, in radians (the `COS` function).
;;
;; It is the sine of the angle plus half of pi. The whole turns are dropped first.
;;
;; In: FAC = the angle, single precision
;; Out: FAC = its cosine
.proc CosFunction
    and byte [AccumulatorHigh], $7F     ; the cosine does not depend on the sign
    call ReduceAngle
    mov dx, $0FDB
    mov bx, $8349                       ; BX:DX = 6.283185, 2 pi
    call MultiplyBxDx
    mov dx, $0FDB
    mov bx, $8149                       ; BX:DX = 1.570796, half of pi
    call AddBxDx
    ; Falls into <SinFunction>.
.endproc

;; Returns the sine of the accumulator, in radians (the `SIN` function).
;;
;; In: FAC = the angle, single precision
;; Out: FAC = its sine
;; Also: SIN (GWBAS)
.proc SinFunction
    mov ax, [AccumulatorHigh]
    cmp ah, $77
    jae CheckSign
    ret                                 ; below 2^-10: the sine is the angle
    CheckSign:
    or al, al
    jns Positive
    and al, $7F
    mov [AccumulatorHigh], al
    mov ax, NegateFloat-ROM_BASE        ; negate the result at the end
    push ax
    Positive:
    call ReduceAngle
    ; Falls into <SineOfTurns>.
.endproc

;; Returns the sine of an angle given in turns.
;;
;; The angle is first brought to between -1/4 and 1/4 of a turn: x stays below 1/4, then becomes 1/2 less x, and from
;; 3/4 on x less 1.
;;
;; In: FAC = the angle, from 0 up to 1 turn, single precision
;; Out: FAC = its sine
;; Also: SIN30 (GWBAS)
.proc SineOfTurns
    mov al, [Fac]
    cmp al, $74
    jae FindQuadrant
    mov dx, $0FDB                       ; a small angle: its sine is the angle in radians
    mov bx, $8349                       ; BX:DX = 6.283185, 2 pi
    jmp MultiplyBxDx
    FindQuadrant:
    xor dx, dx
    mov bx, $7F80
    and bl, $7F                         ; BX:DX = 1/4
    call CompareBxDx
    js UsePolynomial
    or bl, $80                          ; -1/4
    call AddBxDx
    call GetNumberSign
    pushf
    js AddQuarter
    xor dx, dx
    mov bx, $8080                       ; -1/2
    call AddBxDx
    call GetNumberSign
    js AddQuarter
    call NegateFloat
    AddQuarter:
    xor dx, dx
    mov bx, $7F00                       ; 1/4
    call AddBxDx
    popf
    js UsePolynomial
    call NegateFloat

    ; Take the sine without the sign, then put the sign back.
    UsePolynomial:
    mov bx, AccumulatorHigh
    xor al, al
    or al, [bx]
    pushf
    jns Evaluate
    xor byte [bx], $80
    Evaluate:
    mov bx, SinCoefficients-ROM_BASE
    call EvaluateOddPolynomial
    popf
    jns Done
    mov bx, AccumulatorHigh
    xor byte [bx], $80
    Done:
    ret
.endproc

;; Converts an angle from radians to turns and drops the whole turns.
;;
;; In: FAC = the angle, positive, single precision
;; Out: FAC = the angle, from 0 up to 1 turn, single precision
.proc ReduceAngle
    mov bx, InverseTwoPi-ROM_BASE       ; 1 divided by 2 pi
    call LoadArgumentConstant
    call SingleToDouble
    call MultiplyDouble
    ; Falls into <SplitWholePart>.
.endproc

;; Subtracts the whole part from the double-precision accumulator, and rounds the fraction to single precision.
;;
;; Out: FAC = the fraction, single precision
;; Also: RR3 (GWBAS)
.proc SplitWholePart
    call PushByType
    call FloorDouble
    call AccumulatorToArgument
    call PopByType
    call SubtractFromArgument           ; the whole part less the number
    call NegateFloat
    call DoubleToSingle
    ret
.endproc
.endif

;; Returns the tangent of the accumulator, in radians (the `TAN` function): its sine divided by its cosine.
;;
;; In: FAC = the angle, single precision
;; Out: FAC = its tangent
;; Also: TAN (GWBAS)
.proc TanFunction
    push word [AccumulatorHigh]
    push word [AccumulatorLow]
    call SinFunction
    pop dx
    pop bx                              ; BX:DX = the angle
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call LoadBxDx
    call CosFunction
    pop bx
    pop dx                              ; BX:DX = the sine
    jmp DivideBxDx
.endproc

;; Returns the angle in radians whose tangent is the accumulator (the `ATN` function).
;;
;; Three reductions bring the number x below 0.267949, the tangent of pi/12, and leave on the stack the addresses of
;; the routines that undo them. For a negative x the result is negated. For 1 or more it takes 1/x and subtracts the
;; result from half of pi. For what is still too large it takes (x * SQR(3) - 1) / (x + SQR(3)) and adds pi/6. The rest
;; is a polynomial.
;;
;; In: FAC = the tangent, single precision
;; Out: FAC = the angle
;; Also: ATN (GWBAS)
.proc AtnFunction
    mov ax, [AccumulatorHigh]
    or al, al
    jns Positive
    mov di, NegateFloat-ROM_BASE
    push di
    and al, $7F
    mov [AccumulatorHigh], al
    ;; Also: ATN10 (GWBAS)
    Positive:
    cmp ah, $81
    jb BelowOne
    mov di, SubtractFromHalfPi-ROM_BASE
    push di
    xor dx, dx
    mov bx, $8100                       ; 1
    call DivideBxDx
    ;; Also: ATN20 (GWBAS)
    BelowOne:
    mov dx, $30A2
    mov bx, $7F09                       ; BX:DX = 0.267949
    call CompareBxDx
    js UsePolynomial
    mov di, AddSixthPi-ROM_BASE
    push di
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    mov dx, $B3D7
    mov bx, $815D                       ; BX:DX = 1.732051, the square root of 3
    call AddBxDx
    pop bx
    pop dx
    push word [AccumulatorLow]          ; the denominator
    push word [AccumulatorHigh]
    call LoadBxDx
    mov bx, AtnShift-ROM_BASE           ; the square root of 3, and -1
    call EvaluatePolynomial
    pop bx
    pop dx
    push word [AccumulatorLow]          ; the numerator
    push word [AccumulatorHigh]
    call LoadBxDx
    pop bx
    pop dx
    call DivideBxDx
    ;; Also: ATN30 (GWBAS)
    UsePolynomial:
    mov bx, AtnCoefficients-ROM_BASE
    jmp EvaluateOddPolynomial
.endproc
