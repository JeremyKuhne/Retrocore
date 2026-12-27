; retrocore: style=strict

;; Moving, comparing, negating and shifting the numbers in the accumulator and the argument, by type, and printing
;; messages from the ROM.
;;
;; Many of these routines take a number of four words for double precision or two words for single precision. The
;; single's words are at the upper end, in the place of a double's upper half, so both types end at the same address.

;; Takes the accumulator from half of pi, as the last step of <AtnFunction> for a number of 1 or more.
;;
;; In: Fac = the arctangent of 1 divided by the number
;; Out: Fac = the arctangent of the number
;; Also: ATN100 (GWBAS)
.proc SubtractFromHalfPi
    mov dx, $0FDB
    mov bx, $8149                       ; 1.570796
    jmp SubtractFromBxDx
.endproc

;; Adds a sixth of pi to the accumulator, the angle that <AtnFunction> took off with <AtnShift>.
;;
;; Out: Fac = the sum
;; Also: ATN200 (GWBAS)
.proc AddSixthPi
    mov dx, $0A92
    mov bx, $8006                       ; 0.5235988
    jmp AddBxDx
.endproc

;; Prints the character in AL and goes on with <PrintText>. After a carriage return it calls
;; <ResetColumn>, which does nothing on the PC.
;;
;; In: AL = the character, BX = the address of the next one in the ROM
;; Also: STOULP (GWBAS)
.proc PrintTextCharacter
    call PrintCharacter
    cmp al, $0D
    jne PrintText
    call ResetColumn
    ; Falls into <PrintText>.
.endproc

;; Prints the text in the ROM at BX, up to a zero byte.
;;
;; In: BX = the text's address
;; Out: AL = 0, BX = the address after the zero byte
;; Also: STROUT (GWBAS)
.proc PrintText
    cs
    mov al, [bx]
    inc bx
    or al, al
    jne PrintTextCharacter
    ret
.endproc

;; Sets the double precision accumulator to zero.
;;
;; Out: AccumulatorDoubleLow = 0, Fac = 0, AX, CX = 0
;; Keeps: BX, DX
.proc SetDoubleZero
    mov di, AccumulatorDoubleLow
    mov cx, 4
    mov ax, 0
    cld
    rep
    stosw
    ret
.endproc

;; Sets the accumulator to zero, as a single or an integer. A double is zero too, since its exponent is.
;;
;; Out: AccumulatorLow, Fac, AX = 0
;; Keeps: BX, CX, DX, flags
;; Also: ZERO (GWBAS)
.proc SetZero
    mov ax, 0
    mov [AccumulatorLow], ax
    mov [AccumulatorHigh], ax
    ret
.endproc

;; Finds the sign of the number in the accumulator, of any numeric type.
;;
;; C1.00 does not refuse a string here. The later versions do.
;;
;; Out: AL = 1, 0 or $FF as it is positive, zero or negative, zero and sign = as AL
;; Errors: Type mismatch for a string, in the later versions
;; Keeps: BX, CX, DX
;; Also: SIGN (GWBAS)
.proc GetNumberSign
.if VERSION >= 2
    call CheckNumeric
.else
    call TestType
.endif
    jns GetFloatSign
    mov ax, [AccumulatorLow]
    or ax, ax
    je SignOfHighByte::Return
    mov al, 1
    jns SignOfHighByte::Return          ; MOV leaves the flags alone
    neg al
    ret
.endproc

;; Finds the sign of the single or double precision accumulator.
;;
;; Out: AL = 1, 0 or $FF as it is positive, zero or negative, zero and sign = as AL
;; Keeps: BX, CX, DX
;; Also: SIS05 (GWBAS)
.proc GetFloatSign
    int $D4                             ; a hook for Disk and Advanced BASIC
    mov al, [Fac]
    or al, al
    je SignOfHighByte::Return
    mov al, [AccumulatorHigh]
    ; Falls into <SignOfHighByte>.
.endproc

;; Turns the high mantissa byte of a number that is not zero into a sign.
;;
;; In: AL = the high mantissa byte, with the sign in bit 7
;; Out: AL = 1 or $FF as the number is positive or negative, sign = set if negative, zero = clear
;; Keeps: BX, CX, DX
;; Also: SIGNAL (GWBAS)
.proc SignOfHighByte
    or al, al
    je Positive
    mov al, 1
    jns Return
    neg al
    ret

    ;; Also: SIS07 (GWBAS)
    Positive:
    or al, 1                            ; clears the zero flag

    ;; Also: SIS10 (GWBAS)
    Return:
    ret
.endproc

;; Tests the type of the value in the accumulator.
;;
;; Out: sign = set for an integer, zero = set for a string, parity = odd (clear) for a single, carry = clear for a
;;      double and set for the others, AL = <ValueType> - 3
;; Keeps: BX, CX, DX
.proc TestType
    mov al, [ValueType]
    cmp al, 8
    dec al                              ; DEC leaves carry alone
    dec al
    dec al
    ret
.endproc

;; Adds 0.5 to the accumulator, by its type.
;;
;; Out: Fac = the sum
.proc AddHalf
    call TestType
    jb AddSingleHalf
    ; Falls into <AddDoubleHalf>.
.endproc

;; Adds 0.5 to the double precision accumulator.
;;
;; Out: Fac = the sum
;; Keeps: BX
.proc AddDoubleHalf
    push bx
    mov bx, Half-ROM_BASE
    call LoadArgumentConstant
    call AddDouble
    pop bx
    ret
.endproc

;; Adds 0.5 to the single precision accumulator.
;;
;; Out: Fac = the sum
.proc AddSingleHalf
    xor dx, dx
    mov bx, $8000
    call AddBxDx
    ret
.endproc

;; Divides the accumulator by ten: it multiplies by 0.1.
;;
;; Out: Fac = the quotient, ValueType = 4 or 8, as it was
.proc DivideByTen
    call TestType
    mov bx, Tenth-ROM_BASE
    jb MultiplyBySingleConstant         ; MOV leaves the flags alone
    jmps MultiplyByConstant
.endproc

;; Multiplies the accumulator by ten.
;;
;; Out: Fac = the product, ValueType = 4 or 8, as it was
.proc MultiplyByTen
    call TestType
    mov bx, Ten-ROM_BASE
    jb MultiplyBySingleConstant
    ; Falls into <MultiplyByConstant>.
.endproc

;; Multiplies the double precision accumulator by a constant.
;;
;; In: BX = the address of the constant in the ROM, a double
;; Out: Fac = the product
;; Also: ML05 (GWBAS)
.proc MultiplyByConstant
    call LoadArgumentConstant
    call MultiplyDouble
    ret
.endproc

;; Multiplies the single precision accumulator by a double precision constant, rounded to single precision first.
;;
;; In: BX = the address of the constant in the ROM, a double
;; Out: Fac = the product, ValueType = 4
;; Also: ML10 (GWBAS)
.proc MultiplyBySingleConstant
    push word [AccumulatorHigh]
    push word [AccumulatorLow]
    mov byte [ValueType], 8
    call LoadDoubleConstant
    call DoubleToSingle                 ; it sets <ValueType> back to 4
    pop dx
    pop bx                              ; BX and DX = the number
    call MultiplyBxDx
    ret
.endproc

;; Moves four words one bit left, with carry coming in at the bottom.
;;
;; In: BX = the address of the lowest word, carry = the bit to put in
;; Out: BX = the address after the words, carry = the bit that came out at the top, CX = 0
;; Keeps: AX, DX
.proc RotateDoubleLeft
    mov cx, 4

    ;; Also: RDL120 (GWBAS)
    NextWord:
    rcl word [bx], 1
    inc bx                              ; INC leaves carry alone
    inc bx
    loop NextWord
    ret
.endproc

;; Moves four words one bit right, with carry coming in at the top.
;;
;; In: BX = the address of the highest word, carry = the bit to put in
;; Out: BX = the address of the word below the lowest, carry = the bit that came out at the bottom, CX = 0
;; Keeps: AX, DX
.proc RotateDoubleRight
    mov cx, 4

    NextWord:
    rcr word [bx], 1
    dec bx                              ; DEC leaves carry alone
    dec bx
    loop NextWord
    ret
.endproc

;; Sets the sticky bit of the argument's guard byte again after a 1 has moved out of it, and goes on shifting.
;;
;; In: BX = the address of <ArgumentGuard>, less 2, CX = the bits still to shift, with this one
;; Out: ArgumentLow, ArgumentGuard = the shifted mantissa, as from <ShiftArgumentRight>
;; Also: SHST (GWBAS)
.proc KeepLostBit
    or byte [bx+$0002], $20
    loop ShiftArgumentRight
    ret
.endproc

;; Shifts the argument's mantissa right, through its guard byte, to line it up for an addition.
;;
;; In: CL = the number of bits, ArgumentLow = the mantissa with its leading 1 in place
;; Out: ArgumentLow = the shifted mantissa, ArgumentGuard = the bits below it, with bit 5 set if a 1 was lost there
;; Keeps: DX
.proc ShiftArgumentRight
    mov bx, ArgumentHigh-1              ; the mantissa's highest word
    cmp cl, 8
    jb ShiftBit

    ; Eight bits or more: move the bytes down by one, and keep the old guard byte's sticky bit.
    push cx
    mov cx, 7
    mov bx, ArgumentGuard
    mov ah, [bx]

    ;; Also: SHRA11 (GWBAS)
    NextByte:
    mov al, [bx+$0001]
    mov [bx], al
    inc bx
    loop NextByte
    xor al, al
    mov [bx], al
    pop cx
    sub cl, 8
    and ah, $20
    je ShiftArgumentRight
    or [ArgumentGuard], ah
    jmp ShiftArgumentRight

    ;; Also: SHRA30 (GWBAS)
    ShiftBit:
    or cl, cl
    je Return
    push cx
    clc
    call RotateDoubleRight
    pop cx
    test byte [bx+$0002], $10           ; has a 1 moved out of bit 5?
    jne KeepLostBit
    loop ShiftArgumentRight

    ;; Also: SHRA40 (GWBAS)
    Return:
    ret
.endproc

;; Exchanges the double precision accumulator and the argument.
;;
;; Out: Fac, ArgumentLow = the numbers in each other's place, CX = 0
;; Keeps: BX, DX
.proc SwapArgument
    mov si, AccumulatorDoubleLow
    mov di, ArgumentLow
    cld
    mov cx, 4

    ;; Also: XCG10 (GWBAS)
    NextWord:
    mov ax, [di]
    movsw
    mov [si+$FFFE], ax                  ; the word that MOVSW has just read
    loop NextWord
    ret
.endproc

;; Copies a single precision constant to <OperandBufferSingle>, to be compared.
;;
;; In: BX = the constant's address in the ROM
;; Out: BX = <OperandBufferHigh>, as <CompareSingleAt> wants it, CX = 0
;; Keeps: DX
.proc CopySingleConstant
    mov di, OperandBufferSingle
    mov cx, 2
    jmps CopyDoubleConstant::CopyWords
.endproc

;; Copies a double precision constant to <OperandBuffer>, to be compared.
;;
;; In: BX = the constant's address in the ROM
;; Out: BX = <OperandBufferHigh>, as <CompareDoubleAt> wants it, CX = 0
;; Keeps: DX
.proc CopyDoubleConstant
    mov di, OperandBuffer

    ;; Also: MBF05 (GWBAS)
    CopyDouble:
    mov cx, 4

    ;; Also: MBF10 (GWBAS)
    CopyWords:
    cld

    ;; Also: MBF20 (GWBAS)
    NextWord:
    cs
    mov ax, [bx]
    stosw
    inc bx
    inc bx
    loop NextWord
    mov bx, di
    dec bx
    dec bx                              ; BX = the address of the last word stored
    ret
.endproc

;; Loads the argument with a double precision constant.
;;
;; In: BX = the constant's address in the ROM
;; Out: ArgumentLow = the constant, BX = <ArgumentHigh>, CX = 0
;; Keeps: DX
.proc LoadArgumentConstant
    mov di, ArgumentLow
    jmps CopyDoubleConstant::CopyDouble
.endproc

;; Loads the accumulator with a double precision constant. It does not set <ValueType>.
;;
;; In: BX = the constant's address in the ROM
;; Out: Fac = the constant, BX = <AccumulatorHigh>, CX = 0
;; Keeps: DX
.proc LoadDoubleConstant
    mov di, AccumulatorDoubleLow
    jmps CopyDoubleConstant::CopyDouble
.endproc

;; Loads the argument with the double precision number at BX.
;;
;; In: BX = the number's address
;; Out: ArgumentLow = the number, BX = the address after it, CX = 0
;; Keeps: AX, DX, SI
;; Also: MOVAM (GWBAS)
.proc LoadDoubleArgument
    mov di, ArgumentLow
    mov cx, 4
    ; Falls into <CopyWords>.
.endproc

;; Copies CX words from BX to DI.
;;
;; In: CX = the number of words, BX = the source, DI = the destination
;; Out: BX, DI = the addresses after them, CX = 0
;; Keeps: AX, DX, SI
;; Also: MOVEM (GWBAS)
.proc CopyWords
    xchg bx, si
    cld
    rep
    movsw
    xchg bx, si
    ret
.endproc

;; Copies the double precision accumulator to the argument.
;;
;; Out: ArgumentLow = the number
;; Keeps: AX, BX, CX, DX, SI, DI
.proc AccumulatorToArgument
    push cx
    push bx
    push di
    mov bx, AccumulatorDoubleLow
    mov di, ArgumentLow

    ;; Also: MAF05 (GWBAS)
    CopyDouble:
    mov cx, 4
    call CopyWords
    pop di
    pop bx
    pop cx
    ret
.endproc

;; Copies the argument to the double precision accumulator.
;;
;; Out: Fac = the number
;; Keeps: AX, BX, CX, DX, SI, DI
.proc ArgumentToAccumulator
    push cx
    push bx
    push di
    mov bx, ArgumentLow
    mov di, AccumulatorDoubleLow
    jmps AccumulatorToArgument::CopyDouble
.endproc

;; Loads the single precision accumulator from BX and DX.
;;
;; In: BX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the number
;; Keeps: AX, BX, CX, DX, flags
.proc LoadBxDx
    mov [AccumulatorLow], dx
    mov [AccumulatorHigh], bx
    ret
.endproc

;; Loads BX and DX from the single precision accumulator.
;;
;; Out: BX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Keeps: AX, CX, flags
.proc GetBxDx
    mov dx, [AccumulatorLow]
    mov bx, [AccumulatorHigh]
    ret
.endproc

;; Compares the single or double precision accumulator with a number in memory, of the same type.
;;
;; In: BX = the address of the number's highest word
;; Out: AL, zero, carry, sign = the answer, as from <CompareSingleAt>
.proc CompareNumberAt
    call TestType
    jb CompareSingleAt
    jmp CompareDoubleAt
.endproc

;; Compares the single precision accumulator with the number in BX and DX.
;;
;; When the exponents, or the low words of numbers that are otherwise equal, differ by more than half their range, the
;; sign flag may be clear although the accumulator is smaller. Carry is always right. The later versions look at zeros
;; first, since the other bytes of a zero mean nothing.
;;
;; In: BX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: AL = 1, 0 or $FF as the accumulator is larger, equal or smaller, zero = set if equal, carry = set if smaller
;; Keeps: BX, CX, DX, SI, DI
.proc CompareBxDx
.if VERSION >= 2
    call CompareIfZero                  ; if one is zero, it returns from here with the answer
.endif
    push bx
    push di
    mov al, bl
    xor al, [AccumulatorHigh]
    js CompareSingleAt::DifferentSigns
    or bl, bl
    js Negative
    mov ax, [AccumulatorHigh]
    sub ax, bx
    jb CompareSingleAt::Smaller
    jne CompareSingleAt::Larger
    mov ax, [AccumulatorLow]
    sub ax, dx
.if VERSION >= 2
    jmps ByDifference
.else
    jb CompareSingleAt::Smaller
    jne CompareSingleAt::Larger
    xor al, al
    jmps CompareSingleAt::Return
.endif

    ; Of two negative numbers, the one with the larger exponent and mantissa is the smaller.

    ;; Also: UFC10 (GWBAS)
    Negative:
    mov ax, bx
    sub ax, [AccumulatorHigh]
    jb CompareSingleAt::Smaller
    jne CompareSingleAt::Larger
    mov ax, dx
    sub ax, [AccumulatorLow]

    ;; Also: TSTFLG (GWBAS)
    ByDifference:
    jb CompareSingleAt::Smaller
    jne CompareSingleAt::Larger
    xor al, al
    jmps CompareSingleAt::Return
.if VERSION >= 2
    .byte $C0, $EB, $47                 ; the end of C1.00's code; nothing uses it
.endif
.endproc

;; Compares the single precision accumulator with a number in memory.
;;
;; The routine may leave the direction flag set. In the later versions it changes BP.
;;
;; In: BX = the address of the number's highest word
;; Out: AL = 1, 0 or $FF as the accumulator is larger, equal or smaller, zero = set if equal, carry and sign = set if
;;      smaller
;; Keeps: BX, CX, DX, DI
.proc CompareSingleAt
.if VERSION >= 2
    call CompareIfZeroAt                ; if one is zero, it returns from here; otherwise it does the first three
    nop                                 ; instructions of the C1.00 code below
    nop
.else
    push bx
    push di
    mov di, AccumulatorHigh
.endif
    mov ax, [bx]
    xor al, [AccumulatorHigh]
    jns SameSigns

    ;; Also: CPM05 (GWBAS)
    DifferentSigns:
    mov ah, [AccumulatorHigh]
    or ah, ah
    js Smaller

    ;; Also: CPM06 (GWBAS)
    Larger:
    mov al, 1
    or al, al
    jmps Return

    ;; Also: CPM10 (GWBAS)
    Smaller:
    mov al, $FF
    stc
    jmps Return

    ;; Also: CPM20 (GWBAS)
    SameSigns:
    push cx
    mov cx, 2

    ; Compare the words, the highest first. The number is at SI and the accumulator at DI, or the other way round if
    ; both are negative.

    ;; Also: CPM22 (GWBAS)
    CompareMagnitudes:
    xchg bx, si
    mov al, [AccumulatorHigh]
    or al, al
    jns Downward
    xchg si, di

    ;; Also: CPM25 (GWBAS)
    Downward:
    std

    ;; Also: CPM30 (GWBAS)
    NextWord:
    cmpsw
    jne Different
    loop NextWord
    mov al, 0
    jmps RestoreCx

    ;; Also: CPM50 (GWBAS)
    Different:
    jae MemoryLarger
    mov al, 1
    or al, al
    jmps RestoreCx

    ;; Also: CPM60 (GWBAS)
    MemoryLarger:
    mov al, $FF
    or al, al
    stc

    ;; Also: CPM70 (GWBAS)
    RestoreCx:
    pop cx

    ;; Also: CPM80 (GWBAS)
    Return:
    pop di
    pop bx
    ret
.endproc

;; Compares the double precision accumulator with the argument.
;;
;; Out: AL, zero, carry, sign = the answer, as from <CompareSingleAt>
.proc CompareArgument
    mov bx, ArgumentHigh
    ; Falls into <CompareDoubleAt>.
.endproc

;; Compares the double precision accumulator with a number in memory.
;;
;; In: BX = the address of the number's highest word
;; Out: AL, zero, carry, sign = the answer, as from <CompareSingleAt>
;; Keeps: BX, CX, DX, DI
.proc CompareDoubleAt
.if VERSION >= 2
    call CompareIfZeroAt                ; as in <CompareSingleAt>
    nop
    nop
.else
    push bx
    push di
    mov di, AccumulatorHigh
.endif
    mov al, [di]
    xor al, [bx]
    jns SameSigns
    jmps CompareSingleAt::DifferentSigns

    ;; Also: DC10 (GWBAS)
    SameSigns:
    push cx
    mov cx, 4
    jmps CompareSingleAt::CompareMagnitudes
.endproc

;; Makes the single precision accumulator an integer if it is -32768.
;;
;; The digits are read without their sign, and 32768 does not fit an integer.
;;
;; Out: ValueType = 2 and AccumulatorLow = -32768 if it was that, otherwise the number as it was
.proc FitMinus32768
    mov bx, SingleMinus32768-ROM_BASE
    call CopySingleConstant
    call CompareSingleAt
    jne Return
    mov byte [ValueType], 2
    mov word [AccumulatorLow], $8000

    ;; Also: CON10 (GWBAS)
    Return:
    ret
.endproc

;; Subtracts the value of a decimal place, three bytes, from the whole number in BL and DX.
;;
;; In: BL = the number's high byte, DX = its low word, BP = the value's address in the ROM, in <SinglePlaces>
;; Out: BL, DX = the difference, carry = set if the number was smaller
;; Keeps: AX, BH, CX, SI, DI, BP
.proc SubtractPlace
    cs
    sub dx, [bp+$0000]
    cs
    sbb bl, [bp+$0002]
    ret
.endproc

;; Makes the number in the accumulator positive, whatever its type (the `ABS` function).
;;
;; Out: AccumulatorLow, Fac = the number, ValueType = its type, which changes to single precision for the integer -32768
;; Also: ABSFN (GWBAS)
.proc AbsFunction
    call TestType
    js TestInteger
    mov al, [AccumulatorHigh]
    or al, al
    js NegateFloat
    ret

    TestInteger:
    mov ax, [AccumulatorLow]
    or ax, ax
    js NegateInteger::NegateAx
    ret
.endproc

;; Negates the number in the accumulator, whatever its type.
;;
;; Out: AccumulatorLow, Fac = the number, ValueType = its type, which changes to single precision for the integer -32768
;; Also: VNEG (GWBAS)
.proc NegateNumber
    call TestType
    js NegateInteger
    ; Falls into <NegateFloat>.
.endproc

;; Negates the single or double precision accumulator. A zero stays zero, since only its exponent counts.
;;
;; Out: Fac = the number
;; Keeps: AX, BX, CX, DX
;; Also: NEG (GWBAS)
.proc NegateFloat
    int $D2                             ; a hook for Disk and Advanced BASIC
    xor byte [AccumulatorHigh], $80
    ret
.endproc

;; Negates the integer in the accumulator. -32768 becomes 32768 in single precision.
;;
;; Out: AccumulatorLow, Fac = the number, ValueType = its type
;; Keeps: BX
.proc NegateInteger
    mov ax, [AccumulatorLow]

    ;; Also: VN15 (GWBAS)
    NegateAx:
    cmp ax, $8000
    jne Negate
    int $D3                             ; a hook for Disk and Advanced BASIC
    push bx
    call IntegerToSingle
    pop bx
    jmp NegateFloat

    ;; Also: VN20 (GWBAS)
    Negate:
    neg word [AccumulatorLow]
    ret
.endproc

;; Clears the room for a double precision product or quotient, after a copy of the accumulator to <OperandBuffer>.
;;
;; The copy starts one byte above <OperandBuffer>, whose first byte becomes 0, so that it lines up with a number that
;; has a guard byte. The 16 bytes that end at <Fac> are cleared, so the caller keeps <Fac> and <ResultSign> on the
;; stack.
;;
;; In: Fac = the number, ValueType = 8
;; Out: OperandBuffer = the number, ArgumentGuard = 0, AX, CX = 0
;; Keeps: DX, SI
.proc StartDoubleWork
    mov bx, OperandBuffer+1
    call StoreNumberWords
    mov di, AccumulatorDoubleLow-8      ; 16 bytes, up to <Fac>
    mov cx, 8
    mov ax, 0
    cld
    rep
    stosw
    mov [OperandBuffer], al
    mov [ArgumentGuard], al
    ret
.endproc

;; Loads the number at BX as the second operand: a double into the argument, a single into BX and DX. Nothing in this
;; ROM calls it.
;;
;; In: BX = the number's address, ValueType = its type
;; Out: ArgumentLow = the number, if double, BX, DX = the number, if single
.proc LoadSecondNumber
    call TestType
    jb Single
    jmp LoadDoubleArgument

    ;; Also: VM10 (GWBAS)
    Single:
    mov dx, [bx]
    mov bx, [bx+$0002]
    ret
.endproc

;; Copies a single or double precision number from BX to DI, by <ValueType>.
;;
;; In: BX = the source, DI = the destination
;; Out: BX, DI = the addresses after them, CX = 0
;; Keeps: DX, SI
.proc CopyNumberWords
    mov cx, 4
    call TestType
    jb Single
    jmp CopyWords

    ;; Also: VMM10 (GWBAS)
    Single:
    mov cx, 2
    jmp CopyWords
.endproc

;; Stores the single or double precision accumulator at BX, by <ValueType>.
;;
;; In: BX = where to store it
;; Out: DI = the address after it, BX = <ResultSign>, CX = 0
;; Keeps: DX, SI
.proc StoreNumberWords
    mov cx, 4
    xchg di, bx
    mov bx, AccumulatorDoubleLow
    call TestType
    jb Single
    jmp CopyWords

    ;; Also: VMVM1 (GWBAS)
    Single:
    xchg bx, di
    ; Falls into <StoreSingleWords>.
.endproc

;; Stores the single precision accumulator at BX.
;;
;; In: BX = where to store it
;; Out: DI = the address after it, BX = <ResultSign>, CX = 0
;; Keeps: AX, DX, SI
.proc StoreSingleWords
    mov cx, 2
    mov di, AccumulatorLow
    xchg di, bx
    jmp CopyWords
.endproc

;; Loads the accumulator with the single or double precision number at BX, by <ValueType>.
;;
;; In: BX = the number's address
;; Out: Fac = the number, BX = the address after it, CX = 0
;; Keeps: DX, SI
.proc LoadNumberWords
    mov cx, 4
    mov di, AccumulatorDoubleLow
    call TestType
    jb LoadSingleWords
    jmp CopyWords
.endproc

;; Loads the accumulator with the single precision number at BX.
;;
;; In: BX = the number's address
;; Out: Fac = the number, BX = the address after it, CX = 0
;; Keeps: AX, DX, SI
.proc LoadSingleWords
    mov cx, 2
    mov di, AccumulatorLow
    jmp CopyWords
.endproc

;; Compares the accumulator with a number in memory, exactly as <CompareNumberAt> does.
;;
;; In: BX = the address of the number's highest word
;; Out: AL, zero, carry, sign = the answer, as from <CompareSingleAt>
.proc CompareStoredNumber
    call TestType
    jb Single
    jmp CompareDoubleAt

    ;; Also: VCMP10 (GWBAS)
    Single:
    jmp CompareSingleAt
.endproc

;; Pushes the single or double precision accumulator, by <ValueType>. <PopByType> takes it back.
;;
;; Out: SP = at the number, the lowest word on top, CX = 0
;; Keeps: BX, DX, SI
.proc PushByType
    call TestType
    mov cx, 4                           ; MOV leaves the flags alone
    jae PushSingleWords::PushWords
    ; Falls into <PushSingleWords>.
.endproc

;; Pushes the single precision accumulator. POP DX and POP BX then take it back as <GetBxDx> gives it.
;;
;; <PushSingle> pushes the words in the other order.
;;
;; Out: SP = at the number, the low mantissa word on top, CX = 0
;; Keeps: AX, BX, DX, SI
.proc PushSingleWords
    mov cx, 2

    ;; Also: VPS10 (GWBAS)
    PushWords:
    pop bp                              ; the return address
    mov di, AccumulatorHigh

    ;; Also: VPS20 (GWBAS)
    NextWord:
    push word [di]
    dec di
    dec di
    loop NextWord
    push bp
    ret
.endproc

;; Pops a double precision number into the argument. Nothing in this ROM calls it.
;;
;; In: SP = at the number, as <PushByType> leaves it
;; Out: ArgumentLow = the number, CX = 0
;; Keeps: BX, DX, SI
.proc PopArgument
    mov di, ArgumentLow
    mov cx, 4
    jmps PopByType::PopWords
.endproc

;; Pops a single or double precision number into the accumulator, by <ValueType>.
;;
;; In: SP = at the number, as <PushByType> leaves it
;; Out: Fac = the number, CX = 0
;; Keeps: BX, DX, SI
.proc PopByType
    call TestType
    mov di, AccumulatorDoubleLow
    mov cx, 4
    jae PopWords                        ; MOV leaves the flags alone
    mov di, AccumulatorLow
    mov cx, 2

    ;; Also: VPO17 (GWBAS)
    PopWords:
    pop ax                              ; the return address

    ;; Also: VPO20 (GWBAS)
    NextWord:
    pop word [di]
    inc di
    inc di
    loop NextWord
    push ax
    ret
.endproc

;; Rounds the number in the accumulator down to a whole number, in the type it has (the `INT` function).
;;
;; Out: Fac = the whole number
;; Also: VINT (GWBAS)
.proc IntFunction
    call TestType
    jns NotInteger
    ret

    ;; Also: VIN05 (GWBAS)
    NotInteger:
    int $D5                             ; a hook for Disk and Advanced BASIC
    jb Single
    jmp FloorDouble
    Single:
    jmp FloorSingle
.endproc

;; Two zero bytes before the next module's code. Nothing uses them.
EndPadding:
    .byte $00, $00
