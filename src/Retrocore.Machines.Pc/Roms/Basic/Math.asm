; retrocore: style=strict

;; Integer comparison and `MOD`, the searches of the variables, addition and division of single and double precision
;; numbers, and reading a number from text.
;;
;; The accumulator is the number at <AccumulatorDoubleLow>, or at <AccumulatorLow> for a single, up to <Fac>. The
;; argument is the double precision number at <ArgumentLow>. A single precision second number is in BX and DX: BH is
;; its exponent, BL its high mantissa byte with the sign, and DX its low mantissa word.
;;
;; While a mantissa is shifted right, a guard byte below it catches the bits that fall out. Bit 5 of that byte is
;; sticky: once a 1 reaches bit 4 it is set again, so that rounding knows that something was lost.

;; Negates a mantissa and turns the result's sign round.
;;
;; In: CL = the high mantissa byte, DX = the low word, CH = the bits below
;; Out: CL, DX, CH = the negated mantissa, ResultSign = the other sign
;; Also: NEGR (GWBAS)
.proc NegateMantissa
    int $CD                             ; a hook for Disk and Advanced BASIC
    xor byte [ResultSign], $80
    xor bx, bx
    neg ch                              ; carry = set unless CH was zero
    mov ax, bx
    sbb ax, dx
    mov dx, ax
    mov al, bl
    sbb al, cl
    mov cl, al

    ;; Also: NG10 (GWBAS)
    Return:
    ret
.endproc

;; Drops the fraction of the number in the accumulator (the `FIX` function).
;;
;; `INT` rounds down, so a negative number is made positive for it and negative again.
;;
;; Out: Fac = the whole number, in the type it had
;; Also: FIXER (GWBAS)
.proc FixFunction
    call TestType
    js NegateMantissa::Return           ; an integer has no fraction
    int $CE                             ; a hook for Disk and Advanced BASIC
    call GetNumberSign
    js Negative
    jmp IntFunction

    ;; Also: F4FX20 (GWBAS)
    Negative:
    call NegateFloat
    call IntFunction
    jmp NegateFloat
.endproc

;; Compares the integers BX and DX, for the relational operators (<IntegerOperators>).
;;
;; In: DX = the first operand, BX = the second
;; Out: AL = 1, 0 or $FF as the first is smaller, equal or larger, zero = set if equal
.proc CompareIntegerOperands
    mov ax, bx
    ; Falls into <CompareIntegers>.
.endproc

;; Compares the integers AX and DX.
;;
;; In: AX, DX = the integers
;; Out: AL = 1, 0 or $FF as AX is larger, equal or smaller, zero = set if equal
;; Keeps: BX, CX, DX
;; Also: ICMPA (GWBAS)
.proc CompareIntegers
    sub ax, dx
    je Return
    jo Overflowed
    js Smaller

    ;; Also: IC10 (GWBAS)
    Larger:
    xor al, al

    ;; Also: INRART (GWBAS)
    ReturnOne:
    inc al
    ret

    ; The difference did not fit, so its sign is wrong.

    ;; Also: IC20 (GWBAS)
    Overflowed:
    js Larger

    ;; Also: IC30 (GWBAS)
    Smaller:
    stc
    sbb al, al                          ; $FF

    ;; Also: IC40 (GWBAS)
    Return:
    ret
.endproc

;; Finds the remainder of the integer DX divided by BX, for the `MOD` operator. It has the sign of the dividend.
;;
;; A zero divisor gives the Division by zero message in the later versions, see <CheckModDivisor>. In C1.00 the
;; 8088's divide error interrupt follows, as it does in all versions for -32768 MOD -1.
;;
;; In: DX = the dividend, BX = the divisor
;; Out: AccumulatorLow, BX = the remainder, unless the divisor is zero
;; Also: IMOD (GWBAS)
.proc ModuloIntegers
    cmp bx, dx
    jne Divide
    xor bx, bx                          ; equal numbers, even two zeros: the remainder is 0
    jmp StoreRemainder

    ; Extend the numbers to 32 bits as <DivideToInteger> does. The divisor's high word is not used.

    ;; Also: IMD15 (GWBAS)
    Divide:
    mov ax, dx
    mov [AccumulatorLow], bx
    or bx, bx
.if VERSION >= 2
    call CheckModDivisor                ; it keeps the sign flag, and does not return for zero
    nop
    nop
    nop
.else
    mov word [AccumulatorHigh], 0
.endif
    jns ExtendDividend
    mov word [AccumulatorHigh], $FFFF

    ;; Also: IMD20 (GWBAS)
    ExtendDividend:
    or ax, ax
    mov dx, 0
    jns DivideWords
    mov dx, $FFFF

    ;; Also: IMD30 (GWBAS)
    DivideWords:
    idiv word [AccumulatorLow]
    mov bx, dx

    ;; Also: IMD40 (GWBAS)
    StoreRemainder:
    mov [AccumulatorLow], bx
    ret
.endproc

;; Compares one simple variable after another with the name that <FindVariable> looks for. <FindInVariables> starts it.
;;
;; A variable is its type, which is also its value's length, the first two characters of its name, the number of
;; characters after those, these characters, and the value.
;;
;; In: SI = the variable's address, BP = where the variables end, CL, CH = the first two characters of the name,
;;     NameLength = the number of the others, which follow it in memory, ValueType = the type, SP = at the text
;;     pointer
;; Out: DX = the value's address, BX = the text pointer, unless it goes to <VariableNotFound> at the end
;; Also: LOPTOP (GWBAS)
.proc CheckVariable
    lodsw                               ; AL = the type, AH = the first character
    cmp ah, cl
    je CheckTypeAndName

    ;; Also: NOTIT1 (GWBAS)
    SkipName:
    inc si
    add al, [si]                        ; the value's length, the name's, and the byte of the name's length
    inc al

    ;; Also: NOTIT0 (GWBAS)
    SkipBytes:
    cbw
    add si, ax

    ;; Also: NOTIT2 (GWBAS)
    CheckEnd:
    cmp si, bp
    jne CheckVariable
    mov dx, si
    jmp VariableNotFound                ; not found here

    ;; Also: ISIT (GWBAS)
    CheckTypeAndName:
    cmp al, [ValueType]
    jne SkipName
    cmp ch, [si]
    jne SkipName
    inc si
    mov dl, al                          ; DL = the value's length
    lodsb
    cmp al, [NameLength]
    je CompareRest
    add al, dl
    jmps SkipBytes

    ;; Also: LENMAT (GWBAS)
    CompareRest:
    or al, al
    je Found
    cbw
    xchg ax, cx                         ; CX = the length, AX keeps the two characters
    mov di, NameLength+1                ; the rest of the name looked for
    rep
    cmpsb
    xchg ax, cx                         ; AX = the characters not compared
    je Found
    add si, ax
    mov al, dl
    jmps SkipBytes

    ;; Also: FNDITV (GWBAS)
    Found:
    mov dx, si
    pop bx
    ret
.endproc

;; Looks for a simple variable from BX up to <SearchLimit>.
;;
;; In: BX = the first variable's address, and the rest as for <CheckVariable>
;; Out: DX, BX = as from <CheckVariable>
;; Also: LOPFND (GWBAS)
.proc FindInVariables
    mov si, bx
    mov bp, [SearchLimit]
    cld
    jmps CheckVariable::CheckEnd
.endproc

;; Looks for an array from BX up to <ArraysEnd>.
;;
;; An array starts as a simple variable does, but after the name come the length of the rest in a word, the number of
;; dimensions, their sizes and the elements. It goes to <ArrayFound> if it finds the array and to <CreateArray> if not.
;;
;; In: BX = the first array's address, CL, CH = the first two characters of the name, NameLength = the number of the
;;     others, ValueType = the type
;; Out: BX = the address of the number of dimensions and DX = the length of the rest if found, otherwise BX = the
;;      arrays' end
;; Also: LOPFD1 (GWBAS)
.proc FindInArrays
    mov si, bx
    mov bp, [ArraysEnd]
    cld
    jmp CheckEnd

    ;; Also: LOPFD0 (GWBAS)
    CheckArray:
    lodsw                               ; AL = the type, AH = the first character
    cmp ah, cl
    je CheckTypeAndName

    ;; Also: NMARY1 (GWBAS)
    SkipName:
    inc si
    lodsb

    ;; Also: NMARY3 (GWBAS)
    SkipRestOfName:
    cbw
    add si, ax

    ;; Also: NMARY4 (GWBAS)
    SkipElements:
    lodsw
    add si, ax

    ;; Also: LOPFDI (GWBAS)
    CheckEnd:
    cmp bp, si
    jne CheckArray
    mov bx, si
    jmp CreateArray

    ;; Also: ISARY (GWBAS)
    CheckTypeAndName:
    cmp al, [ValueType]
    jne SkipName
    cmp ch, [si]
    jne SkipName
    inc si
    lodsb
    cmp al, [NameLength]
    jne SkipRestOfName
    or al, al
    je Found
    cbw
    xchg ax, cx                         ; CX = the length, AX keeps the two characters
    mov di, NameLength+1                ; the rest of the name looked for
    rep
    cmpsb
    xchg ax, cx                         ; AX = the characters not compared
    je Found
    add si, ax
    jmps SkipElements

    ;; Also: CNOMAT (GWBAS)
    Found:
    lodsw
    mov dx, ax
    mov bx, si
    jmp ArrayFound
.endproc

;; Copies the argument to the accumulator, as the answer of an addition to zero.
;;
;; Out: Fac = the argument
;; Also: FADDX1 (GWBAS)
.proc ReturnArgument
    call ArgumentToAccumulator

    ;; Also: FADDX2 (GWBAS)
    Return:
    ret
.endproc

;; Subtracts the double precision accumulator from the argument.
;;
;; In: Fac, ArgumentLow = the numbers
;; Out: Fac = the argument less the accumulator
.proc SubtractFromArgument
    mov ax, [AccumulatorHigh]
    or ah, ah
    je ReturnArgument
    xor byte [AccumulatorHigh], $80
    ; Falls into <AddDoubleOperands>.
.endproc

;; Adds the double precision argument to the accumulator, for the + operator (<DoubleOperators>).
;;
;; In: Fac, ArgumentLow = the numbers
;; Out: Fac = the sum
.proc AddDoubleOperands
    int $D7                             ; a hook for Disk and Advanced BASIC
    ; Falls into <AddDouble>.
.endproc

;; Adds the double precision argument to the accumulator.
;;
;; The number with the smaller exponent goes to the argument and is shifted right to line up with the other. Then the
;; mantissas are added, or subtracted if the signs differ.
;;
;; In: Fac, ArgumentLow = the numbers
;; Out: Fac = the sum
;; Also: DADD (GWBAS)
.proc AddDouble
    mov al, 0
    mov [AccumulatorGuard], al          ; clear both guard bytes
    mov [ArgumentGuard], al
    mov al, [Argument]
    or al, al
    je ReturnArgument::Return           ; the argument is zero
    mov ax, [AccumulatorHigh]
    or ah, ah
    je ReturnArgument                   ; the accumulator is zero
    mov bx, [ArgumentHigh]
    or byte [AccumulatorHigh], $80      ; put the leading 1 in the place of the sign
    or byte [ArgumentHigh], $80
    mov cl, ah
    sub cl, bh                          ; CL = the difference of the exponents
    mov [ResultSign], al                ; the sign of the larger number
    je Combine
    jae ShiftSmaller

    ; The argument is larger: exchange the numbers.
    xchg al, bl
    neg cl
    mov [ResultSign], al
    mov [Fac], bh
    push ax
    push cx
    call SwapArgument
    pop cx
    pop ax

    ; C1.00 dropped the smaller number when it was 56 places lower, although its first bit is then the guard byte's.

    ;; Also: FDD20 (GWBAS)
    ShiftSmaller:
.if VERSION >= 2
    cmp cl, $39
.else
    cmp cl, $38
.endif
    jae ReturnLarger
    push bx
    clc
    call ShiftArgumentRight
    mov al, [ResultSign]
    pop bx

    ;; Also: FDD25 (GWBAS)
    Combine:
    xor al, bl                          ; sign = set if the signs differ
    mov bx, AccumulatorGuard            ; the accumulator's mantissa, from the guard byte
    mov si, ArgumentGuard
    mov cx, 4
    clc
    cld
    js Subtract

    ;; Also: FDD30 (GWBAS)
    AddWords:
    lodsw
    adc [bx], ax
    inc bx
    inc bx
    loop AddWords
    jae Round

    ; A carry: move the mantissa one bit right with the carry on top, and count the exponent up.

    ;; Also: FDD35 (GWBAS)
    ShiftCarryIn:
    mov bx, Fac
    inc byte [bx]
    je Overflow
    dec bx
    dec bx
    mov cx, 4

    ;; Also: FDD37 (GWBAS)
    ShiftWords:
    rcr word [bx], 1
    dec bx
    dec bx
    loop ShiftWords

    ;; Also: FDD40 (GWBAS)
    Round:
    jmp RoundDouble

    ;; Also: FDD50 (GWBAS)
    Subtract:
    lodsw
    sbb [bx], ax
    inc bx
    inc bx
    loop Subtract
    jae Normalize

    ; A borrow, which only equal exponents can give: negate the mantissa and turn the sign round.
    not byte [bx+$0001]                 ; <ResultSign>
    mov cx, 4

    ;; Also: FDD60 (GWBAS)
    InvertWords:
    dec bx
    dec bx
    not word [bx]
    loop InvertWords
    mov cx, 4

    ;; Also: FDD70 (GWBAS)
    AddOne:
    inc word [bx]
    jne Normalize
    inc bx
    inc bx
    loop AddOne
    je ShiftCarryIn

    ;; Also: FDD80 (GWBAS)
    Normalize:
    jmp NormalizeDouble

    ;; Also: FDD90 (GWBAS)
    Overflow:
    jmp OverflowResult

    ; The smaller number is too small to matter: put the sign back in the larger one.

    ;; Also: FDD95 (GWBAS)
    ReturnLarger:
    mov al, [ResultSign]
    and al, $80
    and byte [AccumulatorHigh], $7F
    or [AccumulatorHigh], al
    ret
.endproc

;; Stores the single precision number in BX and DX in the accumulator, as the answer of an addition to zero.
;;
;; In: BX, DX = the number
;; Out: Fac = the number
;; Keeps: AX, BX, CX, DX
;; Also: FEXIT1 (GWBAS)
.proc ReturnBxDx
    mov [AccumulatorHigh], bx
    mov [AccumulatorLow], dx

    ;; Also: EXIT2 (GWBAS)
    Return:
    ret
.endproc

;; Subtracts the single precision accumulator from the number in BX and DX.
;;
;; In: BX, DX = the number
;; Out: Fac = that number less the accumulator
.proc SubtractFromBxDx
    mov ax, [AccumulatorHigh]
    or ah, ah
    je ReturnBxDx
    xor byte [AccumulatorHigh], $80
    ; Falls into <AddBxDx>.
.endproc

;; Adds the single precision number in BX and DX to the accumulator.
;;
;; The mantissa with the smaller exponent goes to BL and DX, with the guard byte in AH, and is shifted right to line up
;; with the other, in AL and SI. Then they are added, or subtracted if the signs differ.
;;
;; In: BX, DX = the number
;; Out: Fac = the sum
.proc AddBxDx
    or bh, bh
    je ReturnBxDx::Return               ; BX and DX are zero
    mov ax, [AccumulatorHigh]
    or ah, ah
    je ReturnBxDx                       ; the accumulator is zero
    xor cx, cx
    mov si, [AccumulatorLow]
    mov [ResultSign], al                ; the sign of the larger number
    mov cl, ah
    sub cl, bh                          ; CX = the difference of the exponents
    jae Unpack

    ; The number in BX and DX is larger: exchange them. The word at <Fac> gets its exponent and its sign.
    neg cl
    xchg bl, bh
    mov [Fac], bx
    xchg bl, bh
    xchg ax, bx
    xchg dx, si

    ;; Also: FA20 (GWBAS)
    Unpack:
    mov ah, al
    xor ah, bl
    pushf                               ; sign = set if the signs differ
    mov ah, $80
    or al, ah                           ; the leading 1s
    or bl, ah
    xor ah, ah                          ; the guard byte
    mov bh, ah

    ;; Also: FA22 (GWBAS)
    ShiftSmaller:
    or cx, cx
    je Combine
    cmp cx, 25
    jb TryByte

    ; The smaller number is too small to matter. AL is the larger one's high byte: put the sign back.
    popf
    mov [AccumulatorLow], si
    mov ah, [ResultSign]
    and ax, $807F
    or al, ah
    mov [AccumulatorHigh], al
    ret

    ; Shift by whole bytes first. C1.00 forgot the bits that were in the guard byte before; the later versions keep them
    ; in its sticky bit.

    ;; Also: FA23 (GWBAS)
    TryByte:
    cmp cl, 8
    jb ShiftBits
.if VERSION >= 2
    jmp ShiftRightByte                  ; AH = DL and DL = DH, then back to ShiftByte
    .byte $90                           ; fills the room of the two instructions that were here
.else
    mov ah, dl
    mov dl, dh
.endif
    ShiftByte:
    mov dh, bl
    xor bl, bl
    sub cl, 8
    test ah, $1F
    je ShiftSmaller
    or ah, $20
    jmps ShiftSmaller

    ;; Also: FA25 (GWBAS)
    SetSticky:
    or ah, $20
    loop NextBit
    jmps Combine

    ;; Also: FA27 (GWBAS)
    ShiftBits:
    clc

    ;; Also: FA30 (GWBAS)
    NextBit:
    rcr bl, 1
    rcr dx, 1
    rcr ah, 1
    test ah, $10                        ; clears carry for the next bit
    jne SetSticky
    loop NextBit

    ;; Also: FA40 (GWBAS)
    Combine:
    popf
    jns Add
    sub cl, ah                          ; CL is zero here
    mov ah, cl
    sbb si, dx
    mov dx, si
    sbb al, bl
    mov bl, al
    jae Normalize

    ; A borrow, which only equal exponents can give: negate the mantissa and turn the sign round.
    not byte [ResultSign]
    not ah
    not dx
    not bl
    inc ah
    jne Normalize
    inc dx
    jne Normalize
    inc bl
    jne Normalize
    jmps ShiftCarryIn

    ;; Also: FA50 (GWBAS)
    Add:
    add dx, si
    adc bl, al
    jae Round

    ;; Also: FA60 (GWBAS)
    ShiftCarryIn:
    inc byte [Fac]
    je Overflow
    rcr bl, 1
    rcr dx, 1
    rcr ah, 1

    ;; Also: FA70 (GWBAS)
    Round:
    jmp RoundSingle

    ;; Also: FA80 (GWBAS)
    Overflow:
    jmp OverflowResult

    ;; Also: FA90 (GWBAS)
    Normalize:
    jmp NormalizeSingle
.endproc

;; Sets the double precision accumulator to zero, as the quotient of a zero dividend, for <DivideArgument>.
;;
;; Out: Fac = 0
;; Keeps: BX, DX
.proc ReturnZeroQuotient
    call SetDoubleZero
    ret
.endproc

;; Gives the Division by zero message and the largest number, for <DivideArgument>.
;;
;; <SetInfinity> gives the number the dividend's sign only if BH is not zero, and BX is whatever the caller left there.
;;
;; In: ArgumentHigh = the dividend's sign
;; Out: Fac = the largest number
.proc ReturnDivisionByZero
    mov al, [ArgumentHigh]
    mov [ResultSign], al
    jmp DivisionByZeroResult
.endproc

;; Divides the double precision argument by the accumulator.
;;
;; This is long division in binary. The divisor goes to <OperandBuffer> and the dividend in the argument becomes the
;; remainder. In each of 64 steps the divisor is subtracted if it fits, and the quotient in the accumulator takes in a
;; bit that says so.
;;
;; In: ArgumentLow = the dividend, Fac = the divisor
;; Out: Fac = the quotient
.proc DivideArgument
    test byte [Fac], $FF
    je ReturnDivisionByZero
    test byte [Argument], $FF
    je ReturnZeroQuotient
    mov bx, [ArgumentHigh]
    call SubtractExponents              ; <Fac> and <ResultSign> are the quotient's now
    mov [ArgumentHigh], bx              ; the dividend's leading 1, and no exponent

    ; Halve both mantissas, so that the remainder has a spare bit on top.
    mov bx, AccumulatorHigh-1
    clc
    call RotateDoubleRight
    mov bx, ArgumentHigh-1
    clc
    call RotateDoubleRight
    push word [Fac]
    call StartDoubleWork                ; the divisor moves, and the accumulator is cleared
    pop word [Fac]
    mov cx, $40
    push cx
    jmps TrySubtraction                 ; the first step needs no shift

    NextBit:
    push cx
    clc
    mov bx, ArgumentGuard
    call RotateDoubleLeft               ; the remainder times two

    ; Keep the remainder on the stack.
    TrySubtraction:
    mov di, sp
    sub sp, 8
    sub di, 2
    mov si, ArgumentHigh-1
    mov cx, 4
    std
    rep
    movsw
    mov si, OperandBuffer
    mov cx, 4
    mov bx, ArgumentGuard
    clc
    cld
    SubtractWords:
    lodsw
    sbb [bx], ax
    inc bx
    inc bx
    loop SubtractWords
    jae Fits

    ; The divisor does not fit: take the old remainder back, and the bit is 0.
    mov cx, 4
    mov si, sp
    mov di, ArgumentGuard
    cld
    rep
    movsw
    mov sp, si
    clc
    jmps StoreBit

    Fits:
    add sp, 8
    stc
    StoreBit:
    mov bx, AccumulatorGuard
    call RotateDoubleLeft
    pop cx
    loop NextBit

    ; The first bit is 1 if the dividend's mantissa was not the smaller one. If it was, one more shift is due. The
    ; increment takes <Fac> and <ResultSign> as a word, so an exponent that goes from $FF to 0 is found only if the sign
    ; byte is $FF too.
    test byte [AccumulatorHigh], $80
    je ShiftOnce
    inc word [Fac]
    jne Round
    jmp OverflowResult
    ShiftOnce:
    mov bx, AccumulatorGuard
    call RotateDoubleLeft
    Round:
    jmp RoundDouble
.endproc

;; Divides the single precision number in BX and DX by the accumulator.
;;
;; This is long division in binary, as in <DivideArgument>, with the numbers in registers: SI and DI are the remainder,
;; AX and BP the divisor, BX and DX the quotient.
;;
;; In: BX, DX = the dividend
;; Out: Fac = the quotient
.proc DivideBxDx
    call GetNumberSign
    jne TestDividend
    mov [ResultSign], bl                ; the largest number gets the dividend's sign
    jmp DivisionByZeroResult

    ;; Also: FDS00 (GWBAS)
    TestDividend:
    or bh, bh
    jne Divide
    jmp SetZero

    ;; Also: FDS10 (GWBAS)
    Divide:
    call SubtractExponents              ; <Fac> and <ResultSign> are the quotient's now
    mov di, dx
    xor dx, dx
    mov bh, dh
    mov si, bx
    mov bl, bh
    mov cx, $20
    push bp
    mov bp, [AccumulatorLow]
    mov al, [AccumulatorHigh]
    mov ah, bh
    jmps TrySubtraction                 ; the first step needs no shift

    NextBit:
    clc
    rcl di, 1
    rcl si, 1
    TrySubtraction:
    push si
    push di
    sub di, bp
    sbb si, ax
    jae Fits
    pop di                              ; the divisor does not fit: take the old remainder back
    pop si
    jmps StoreBit
    Fits:
    add sp, 4
    clc
    StoreBit:
    cmc
    rcl dx, 1
    rcl bx, 1
    loop NextBit

    ; The first bit is 1 if the dividend's mantissa was not the smaller one. If it was, one more shift is due.
    or bx, bx
    jns ShiftOnce
    inc byte [Fac]
    jne Round
    pop bp
    jmp OverflowResult
    ShiftOnce:
    rcl dx, 1
    rcl bx, 1
    Round:
    mov ah, dl                          ; the quotient's lowest byte is the guard byte
    mov dl, dh
    mov dh, bl
    mov bl, bh
    pop bp
    jmp RoundSingle
.endproc

;; Adds a digit to the number being read: ten times the accumulator plus the digit.
;;
;; The number is an integer while it fits, then a single, and a double when a single has reached 1,000,000 and could
;; lose a digit.
;;
;; In: AL = the digit's character, CX = -1 before the decimal point and 0 after it, DI = the digits after the point so
;;     far, carry = set, as <GetNextCharacter> leaves it for a digit
;; Out: Fac, AccumulatorLow = the number, DI = 1 more after the point
;; Keeps: BX, CX
.proc AddNumberDigit
    adc di, cx
    push bx
    push di
    push cx
    sub al, '0'
    push ax
    call TestType
    pop ax
    cbw                                 ; AX = the digit
    jns NotInteger
    mov bx, [AccumulatorLow]
    cmp bx, 3277
    jae IntegerFull
    mov cx, bx
    shl bx, 1
    shl bx, 1
    add bx, cx
    shl bx, 1                           ; times 10
    add bx, ax
    js IntegerFull                      ; 32768 or 32769
    mov [AccumulatorLow], bx
    jmps Return

    ;; Also: FI05 (GWBAS)
    NotInteger:
    push ax
    jb TestSingle
    jmps AddAsDouble

    ;; Also: FFI10 (GWBAS)
    IntegerFull:
    push ax
    call IntegerToSingle
    jmps AddAsSingle

    ;; Also: FFFI20 (GWBAS)
    TestSingle:
    mov word [OperandBufferSingle], $2400 ; 1,000,000 in single precision
    mov word [OperandBufferHigh], $9474
    mov bx, OperandBufferHigh
    call CompareSingleAt
    jns SingleFull

    ;; Also: FI30 (GWBAS)
    AddAsSingle:
    call MultiplyByTen
    pop dx
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call FloatInteger                   ; the digit
    pop bx
    pop dx
    call AddBxDx
    jmps Return

    ;; Also: FI35 (GWBAS)
    SingleFull:
    call SingleToDouble

    ;; Also: FI40 (GWBAS)
    AddAsDouble:
    call MultiplyByTen
    call AccumulatorToArgument
    pop dx
    call FloatInteger                   ; the digit
    call SingleToDouble
    call AddDouble

    ;; Also: FI50 (GWBAS)
    Return:
    pop cx
    pop di
    pop bx
    ret
.endproc

;; Reads the number at BX and chooses its type.
;;
;; The number is an integer while it fits, a single up to seven digits, and otherwise a double. A decimal point or an
;; exponent with E makes an integer a single, an exponent with D makes a double, and ! or # after the number settles its
;; type. A % does not change it: C1.00 gives a syntax error for a number that is not an integer, and later versions only
;; skip the %. A number that starts with & is octal or hexadecimal.
;;
;; In: BX = the text pointer, at the number's first character
;; Out: AccumulatorLow, Fac = the number, ValueType = its type, OverflowSaved = 2 if it overflowed, BX = the
;;      address after the number
;; Also: FIN (GWBAS)
.proc ParseNumber
    int $D9                             ; a hook for Disk and Advanced BASIC
    xor al, al                          ; begin with an integer
    jmp ParseNumberText
.endproc

;; Reads the number at BX as double precision, unless a ! follows it or it starts with &.
;;
;; In: BX = the text pointer, at the number's first character
;; Out: BX, Fac, ValueType, OverflowSaved = as from <ParseNumber>
;; Also: FINDBL (GWBAS)
.proc ParseDouble
    int $DA                             ; a hook for Disk and Advanced BASIC
    mov al, 1                           ; keep the type
    mov byte [ValueType], 8
    ; Falls into <ParseNumberText>.
.endproc

;; Reads the number at BX, for <ParseNumber> and <ParseDouble>, and returns through <SaveOverflowState>.
;;
;; In: BX = the text pointer, AL = 0 to begin with an integer, otherwise ValueType = the type to begin with
;; Out: BX, Fac, ValueType, OverflowSaved = as from <ParseNumber>
.proc ParseNumberText
    mov byte [OverflowPrint], 1         ; one overflow message is enough
    mov si, SaveOverflowState-ROM_BASE
    push si
    xor di, di                          ; DI = the digits after the decimal point
    mov cx, di
    mov si, di                          ; SI = the exponent's sign
    not cx                              ; CX = -1 until there is a decimal point
    push ax
    call SetZero
    pop ax
    or al, al
    jne TestRadix
    mov byte [ValueType], 2

    ;; Also: FN30 (GWBAS)
    TestRadix:
    mov al, [bx]
    cmp al, '&'
    jne TestSign
    jmp ReadRadixConstant

    ;; Also: FN40 (GWBAS)
    TestSign:
    cmp al, '-'
    pushf                               ; zero = set for a minus sign, until <ParseNumberText::ApplySign>
    je NextDigit
    cmp al, '+'
    je NextDigit
    dec bx                              ; no sign: read this character again

    ;; Also: FN50 (GWBAS)
    NextDigit:
    call GetNextNumberCharacter
    jae FindCharacter
    call AddNumberDigit
    jmp NextDigit

    ; Not a digit: look for it among the first eight <NumberCharacters>, the last one first.

    ;; Also: FN60 (GWBAS)
    FindCharacter:
    mov bp, NumberCharacters+7-ROM_BASE
    xor dx, dx                          ; no exponent
    mov si, dx

    ;; Also: FN70 (GWBAS)
    CompareCharacter:
    cs
    cmp al, [bp+$0000]
    je JumpByCharacter
    cmp bp, NumberCharacters-ROM_BASE
    je ApplyExponent                    ; the number ends here
    dec bp
    jmp CompareCharacter

    ;; Also: FN80 (GWBAS)
    JumpByCharacter:
    sub bp, NumberCharacters-ROM_BASE
    shl bp, 1
    cs
    jmp word [bp+CharacterRoutines-ROM_BASE]

    ;; Where to go for each of the first eight <NumberCharacters>.
    CharacterRoutines:
    .word DecimalPoint-ROM_BASE         ; .
    .word SingleExponent-ROM_BASE       ; e
    .word SingleExponent-ROM_BASE       ; E
    .word IntegerSuffix-ROM_BASE        ; %
    .word DoubleSuffix-ROM_BASE         ; #
    .word SingleSuffix-ROM_BASE         ; !
    .word DoubleExponent-ROM_BASE       ; D
    .word DoubleExponent-ROM_BASE       ; d

    ;; Also: FN92 (GWBAS)
    DoubleExponent:
    xor al, al                          ; zero set asks for double precision

    ;; Also: FN94 (GWBAS)
    ReadExponent:
    call ParseExponent                  ; DX = the exponent, SI = its sign

    ;; Also: FN96 (GWBAS)
    ApplyExponent:
    call ApplyDecimalExponent
    jmp ApplySign

    ;; Also: FN100 (GWBAS)
    DecimalPoint:
    inc cx
    jne ApplyExponent                   ; a second point ends the number
    call TestType
    jns NextDigit
    push cx
    push bx
    push di
    call IntegerToSingle                ; an integer becomes a single
    pop di
    pop bx
    pop cx
    jmp NextDigit

    ;; Also: FN200 (GWBAS)
    SingleExponent:
    call CheckElseOrEqv
    je ApplyExponent                    ; `ELSE` or `EQV`: the number ends before the E
    jmp ReadExponent                    ; zero clear asks for single precision

    ; C1.00 gives a syntax error for a number with % that is not an integer. The later versions only skip the %.

    ;; Also: FN400 (GWBAS)
    IntegerSuffix:
.if VERSION >= 2
    inc bx
    jmps ApplyExponent
    .byte $E9, $0B, $00                 ; the jump to <ParseNumberText::ApplySign> that was here; nothing uses it
.else
    call ApplyIntegerSuffix
    jmp ApplySign
.endif

    ;; Also: FN500 (GWBAS)
    DoubleSuffix:
    call ApplyDoubleSuffix
    jmp ApplySign

    ;; Also: FN600 (GWBAS)
    SingleSuffix:
    xor al, al
    call ApplyTypeSuffix

    ;; Also: FINF (GWBAS)
    ApplySign:
    popf
    jne Return
    call NegateNumber
    call TestType
    jp Return                           ; not a single
    push bx
    call FitMinus32768                  ; -32768 is an integer after all
    pop bx

    ;; Also: FN990 (GWBAS)
    Return:
    ret
.endproc
