; retrocore: style=strict

;; Turns numbers into other types and into text: the `CINT`, `CSNG` and `CDBL` functions, the exponent and the type
;; suffix of a typed number, and the digits that `PRINT`, `STR$`, `OCT$`, `HEX$` and `LIST` write. It also holds the
;; multiplications of floating-point numbers.
;;
;; A number is made into text at <NumberBuffer>. The byte after its first holds the sign, and the digits follow. A
;; floating-point number is first scaled by a power of ten to an integer of 7 or 16 digits (<ScaleToDigits>), and the
;; decimal point is then put among these digits.

.if VERSION >= 2
;; Multiplies the number just read by its power of ten: goes to <ScaleByExponent>.
;;
;; In: DX = the exponent's digits, SI = negative for a minus sign before them, DI = the digits after the point
;; Out: FAC = the number
.proc ApplyDecimalExponent
    jmp ScaleByExponent
.endproc

;; Steps the next variable of a `NEXT` that names several, after the comma.
;;
;; C1.00 went to <StepLoop> without setting <SteppingLoop>. When `FOR` had just found that its loop does not run at
;; all, the next variable of the list then got that loop's start value in place of its own next value.
;;
;; In: BX = the text at the comma
.proc StepNextVariable
    mov byte [SteppingLoop], $FF        ; add the step: only the first variable can be new
    call GetNextCharacter
    mov dx, sp                          ; if no name follows: an address that no loop variable has
    jmp StepLoop
.endproc

;; Compares the accumulator with a number when either is zero, since a zero has only its exponent to tell it.
;;
;; In: BX = the number's sign byte (BL) and exponent (BH)
;; Out: carry = set if one of them is zero, and then AL = 1, 0 or $FF as the accumulator is larger, equal or smaller
;; Also: ZCMPCK (GWBAS)
.proc CompareZero
    or bh, bh
    jne CheckAccumulator
    call GetFloatSign                   ; the number is zero: the accumulator's sign is the answer
    stc
    ret
    ;; Also: NZCOMP (GWBAS)
    CheckAccumulator:
    mov al, [Fac]
    or al, al                           ; this clears carry too
    jne Done
    mov al, bl                          ; the accumulator is zero: the number's sign, turned round
    not al
    call SignOfHighByte
    stc
    ;; Also: ZCMPRT (GWBAS)
    Done:
    ret
.endproc

;; Ends a single-precision comparison early when either number is zero. <CompareBxDx> calls it first.
;;
;; If neither is zero it returns normally. Otherwise it drops its return address, and so returns from the comparison
;; with the answer that <SetCompareFlags> makes.
;;
;; In: BX = the number's sign byte (BL) and exponent (BH)
.proc CompareIfZero
    call CompareZero
    pop bp                              ; BP = the return address into the comparison
    jb SetCompareFlags
    jmps ReturnToBp
.endproc

;; Ends a comparison early when either number is zero, and otherwise starts it. <CompareSingleAt> and <CompareDoubleAt>
;; call it first.
;;
;; If neither is zero it returns with BX and DI pushed, for the comparison to pop at its end. Otherwise it returns from
;; the comparison with the answer that <SetCompareFlags> makes.
;;
;; In: BX = the address of the number's sign byte, which its exponent follows
;; Out: DI = the address of the accumulator's sign byte, the stack = BX and DI as they were
;; Also: ZCMPBX (GWBAS)
.proc CompareIfZeroAt
    push bx
    mov bx, [bx]
    call CompareZero
    pop bx
    pop bp                              ; BP = the return address into the comparison
    jb SetCompareFlags
    push bx
    push di
    mov di, AccumulatorHigh
    nop
    ; Falls into <ReturnToBp>.
.endproc

;; Returns to the address in BP.
.proc ReturnToBp
    push bp
    ret
.endproc

;; Sets the flags for the result of a comparison.
;;
;; In: AL = 1, 0 or $FF
;; Out: zero = set for 0, carry and sign = set for $FF
;; Keeps: AX, BX, CX, DX
.proc SetCompareFlags
    inc al
    sub al, 1                           ; $FF has become 0, so this borrows
    ret
.endproc

;; Shifts the smaller number of a single-precision addition right by one byte, then goes on in <AddBxDx>.
;;
;; C1.00 dropped the byte shifted out, which could round the sum the wrong way. Here bit 5 of the new low byte says
;; that something was lost.
;;
;; In: BL:DX = the mantissa, AH = the byte below it
.proc ShiftRightByte
    test ah, $FF
    mov ah, dl
    je Shift
    or ah, $20                          ; bits that were not zero leave the number: remember it
    Shift:
    mov dl, dh
    jmp AddBxDx::ShiftByte
.endproc

;; The last byte of a jump that C1.00 had here; nothing uses it.
UnusedJumpByte:
    .byte $10
.else
;; Multiplies the number just read by its power of ten.
;;
;; C1.00 uses a table that holds the negative powers of ten too, which are all rounded. Later versions divide by the
;; positive power instead, which a double holds exactly up to 10^24.
;;
;; In: DX = the exponent's digits, SI = negative for a minus sign before them, DI = the digits after the point
;; Out: FAC = the number
.proc ApplyDecimalExponent
    or si, si
    jns HaveSign
    neg dx
    HaveSign:
    sub dx, di                          ; each digit after the point divides by ten
    jo Underflowed
    je Return
    js Negative
    cmp dx, 39
    jb Scale
    jmp OverflowResult
    Negative:
    push dx
    add dx, 38
    pop dx
    jns Scale

    ; Below 10^-38: multiply by 10^-38 first, returning to SecondScale, then by the rest.
    push dx
    mov dx, SecondScale-ROM_BASE
    push dx
    mov dx, ScalePowers+$100-ROM_BASE   ; 10^-38, the first power in the table
    jmps ScaleByEntry
    SecondScale:
    pop dx
    add dx, 38
    cmp dx, -38
    js Underflowed
    Scale:
    mov cx, 3                           ; eight bytes for each power
    shl dx, cl
    add dx, PowersOfTen-ROM_BASE        ; 10^0
    ScaleByEntry:
    xchg bx, dx
    push dx                             ; keep the text pointer
    call TestType
    jb NotDouble
    call LoadArgumentConstant
    call MultiplyDouble
    jmps RestoreText
    NotDouble:
    jns ScaleSingle
    push bx
    call IntegerToSingle
    pop bx
    ScaleSingle:
    call MultiplyBySingleConstant
    RestoreText:
    pop bx
    Return:
    ret
    Underflowed:
    jmp SetZero
.endproc
.endif

;; Reads the exponent of a number, after its E or D.
;;
;; The accumulator becomes double precision for a D and single precision for an E. A double stays a double.
;;
;; In: BX = the text at the letter, zero = set for a D, clear for an E
;; Out: BX = the text after the exponent, DX = its digits as a number, SI = $FFFF for a minus sign, otherwise 0
.proc ParseExponent
    lahf
    cmp byte [ValueType], 8
    jne ConvertNumber
    sahf
    jmp ReadSign
    ;; Also: EXA (GWBAS)
    ConvertNumber:
    sahf                                ; the caller's zero flag chooses the type
    push bx
    push di
    call ConvertForExponent
    pop di
    pop bx
    ;; Also: EXB (GWBAS)
    ReadSign:
    xor si, si
    mov dx, si
    call GetNextNumberCharacter
    jb AddDigit
    cmp al, '-'
    jne CheckPlus
    not si
    jmps NextDigit
    ;; Also: FX00 (GWBAS)
    CheckPlus:
    cmp al, '+'
    je NextDigit
    ret
    ;; Also: FX10 (GWBAS)
    NextDigit:
    call GetNextNumberCharacter
    jb AddDigit
    ret
    ;; Also: FX20 (GWBAS)
    AddDigit:
    cmp dx, 3276
    jb Accumulate
    mov dx, $7FFF                       ; too many digits: any large value will overflow
    jmps NextDigit
    ;; Also: FX30 (GWBAS)
    Accumulate:
    push ax                             ; DX = DX * 10 + the digit
    mov ax, 10
    mul dx
    pop dx
    sub dl, '0'
    xor dh, dh
    add dx, ax
    jmps NextDigit
.endproc

;; Ends a number that has the suffix #, which makes it double precision.
;;
;; In: BX = the text at the suffix, DI = the digits after the point
;; Out: BX = the text after the suffix, FAC = the number, ValueType = 8
.proc ApplyDoubleSuffix
    or al, 1                            ; clears zero
    ; Falls into <ApplyTypeSuffix>.
.endproc

.if VERSION >= 2
;; Ends a number that has the suffix ! or #.
;;
;; In: BX = the text at the suffix, DI = the digits after the point, zero = set for single precision (!)
;; Out: BX = the text after the suffix, FAC = the number, ValueType = 4 or 8
.proc ApplyTypeSuffix
    push bx
    push di
    jne MakeDouble
    call CsngFunction
    jmps Scale

    ;; Two instructions that do nothing, left by the change from C1.00.
    Unused:
    .byte $90, $90

    ;; Also: FC10 (GWBAS)
    MakeDouble:
    call CdblFunction
    ;; Also: FC20 (GWBAS)
    Scale:
    pop di
    pop bx
    xor si, si                          ; no exponent was written, so only the point counts
    mov dx, si
    call ScaleByExponent
    ; Falls into <SkipSuffix>.
.endproc
.else
;; Ends a number that has the suffix ! or #.
;;
;; C1.00 works in double precision, and rounds the result for a !.
;;
;; In: BX = the text at the suffix, DI = the digits after the point, zero = set for single precision (!)
;; Out: BX = the text after the suffix, FAC = the number
.proc ApplyTypeSuffix
    pushf
    push bx
    push di
    call CdblFunction
    pop di
    pop bx
    xor si, si                          ; no exponent was written, so only the point counts
    mov dx, si
    call ApplyDecimalExponent
    popf
    jne SkipSuffix
    push bx
    call CsngFunction
    pop bx
    ; Falls into <SkipSuffix>.
.endproc
.endif

;; Steps the text pointer past a number's type suffix.
;;
;; In: BX = the text at the suffix
;; Out: BX = the text after it
;; Keeps: AX, CX, DX
;; Also: FC30 (GWBAS)
.proc SkipSuffix
    inc bx
    ret
.endproc

;; Ends a number that has the suffix %: it must be an integer already.
;;
;; Only C1.00 comes here. Later versions let any number have the suffix, and ignore it.
;;
;; In: BX = the text at the suffix
;; Out: BX = the text after it
;; Errors: `Syntax error` when the number is not an integer
.proc ApplyIntegerSuffix
    call TestType
    js SkipSuffix
    jmp SyntaxError
.endproc

;; Converts the accumulator to double precision when zero is set, otherwise to single precision.
.proc ConvertForExponent
    je CdblFunction
    ; Falls into <CsngFunction>.
.endproc

;; Converts the accumulator to single precision (the `CSNG` function).
;;
;; Out: FAC = the number, ValueType = 4
;; Errors: `Type mismatch` for a string
;; Also: FRCSNG (GWBAS)
.proc CsngFunction
    call TestType
    jnp IntegerToSingle::Done           ; odd parity: single precision already
    jne IsNumber
    jmp TypeMismatchError
    ;; Also: FS10 (GWBAS)
    IsNumber:
    int $CF                             ; a hook for Disk and Advanced BASIC
    jns DoubleToSingle
    call IntegerToSingle
    jmps IntegerToSingle::Done
.endproc

;; Rounds the double-precision accumulator to single precision.
;;
;; Out: FAC = the number, ValueType = 4
.proc DoubleToSingle
    mov al, 4
    mov [ValueType], al
    mov bl, [AccumulatorHigh]
    mov [ResultSign], bl                ; the sign, where the rounding wants it
    mov dx, [AccumulatorLow]
    mov ah, [BitsBelowSingle]
    or ah, $40                          ; a half counts as more than a half, so it is rounded up
    or bl, $80                          ; the mantissa's top bit is always 1, and the sign was in its place
    jmp RoundSingleByAh
.endproc

;; Converts the accumulator to double precision (the `CDBL` function).
;;
;; Out: FAC = the number, ValueType = 8
;; Errors: `Type mismatch` for a string
;; Also: FRCDBL (GWBAS)
.proc CdblFunction
    call TestType
    jae IntegerToSingle::Done           ; double precision already
    jne IsNumber
    jmp TypeMismatchError
    ;; Also: FD10 (GWBAS)
    IsNumber:
    int $D0                             ; a hook for Disk and Advanced BASIC
    jns SingleToDouble
    call IntegerToSingle
    ; Falls into <SingleToDouble>.
.endproc

;; Makes the single-precision accumulator double precision, by adding four zero bytes.
;;
;; Out: FAC = the number, ValueType = 8, AX = 0
;; Keeps: BX, CX, DX, SI, DI
.proc SingleToDouble
    mov al, 8
    mov [ValueType], al
    xor ax, ax
    mov [AccumulatorDoubleLow], ax
    mov [AccumulatorMiddle], ax
    ret
.endproc

;; Converts the integer in the accumulator to single precision.
;;
;; Out: FAC = the number, ValueType = 4
;; Keeps: DX, SI
.proc IntegerToSingle
    push dx
    push si
    mov dx, [AccumulatorLow]
    call FloatInteger
    pop si
    pop dx
    ;; Also: FC200 (GWBAS)
    Done:
    ret
.endproc

;; Converts the accumulator to an integer in BX, rounding to the nearest (the `CINT` function).
;;
;; Halves round away from zero: 2.5 gives 3, and -2.5 gives -3.
;;
;; Out: BX = the integer, AccumulatorLow = the integer, ValueType = 2
;; Errors: `Type mismatch` for a string, `Overflow` when the result is outside -32768 to 32767
;; Also: FRCINT (GWBAS)
.proc CintFunction
    call TestType
    jns NotInteger
    mov bx, [AccumulatorLow]
    ret
    ;; Also: FI10 (GWBAS)
    NotInteger:
    int $D1                             ; a hook for Disk and Advanced BASIC
    jne IsNumber
    jmp TypeMismatchError
    ;; Also: FFI20 (GWBAS)
    IsNumber:
    mov al, [Fac]
    cmp al, $90
    jb Below32768
    je CheckLowest
    jmp NumberOverflow                  ; 65536 or more
    ;; Also: OVCHK (GWBAS)
    CheckLowest:
    mov al, [AccumulatorHigh]
    or al, al
    js Negative
    jmp NumberOverflow

    ; From -32768 down to just above -65536: only a number that rounds to -32768 will do.
    Negative:
    mov dx, 0
    mov bx, $8000                       ; BX:DX = 0.5
    call SubtractFromBxDx               ; 0.5 less the number
    call FloorSingle
    call NegateFloat
    mov dx, 0
    mov bx, $9080                       ; BX:DX = -32768
    call CompareBxDx
    je IsLowest
    jmp NumberOverflow
    IsLowest:
    mov bx, $8000
    jmps Store

    ; Below 32768 without its sign: add a half to that, drop the fraction, and put the sign back.
    Below32768:
    mov al, [AccumulatorHigh]
    or al, al
    pushf                               ; keep the sign
    jns AddHalf
    and al, $7F
    mov [AccumulatorHigh], al
    AddHalf:
    mov dx, 0
    mov bx, $8000                       ; BX:DX = 0.5
    call AddBxDx
    mov al, [Fac]
    cmp al, $90
    jne ToInteger
    popf                                ; it was rounded up to 32768, which only a negative number may be
    js IsLowest
    jmp NumberOverflow
    ToInteger:
    call FloorToInteger
    mov bx, dx
    popf
    jns Store
    neg bx
    Store:
    mov [AccumulatorLow], bx
    mov byte [ValueType], 2
    ret
.endproc

;; Converts the signed integer in DX to single precision in the accumulator.
;;
;; In: DX = the integer
;; Out: FAC = the number, ValueType = 4
.proc FloatInteger
    xor bx, bx
    xor ah, ah                          ; no bits below the mantissa
    mov si, ResultSign
    mov byte [si+$FFFF], $90            ; the exponent of a 16-bit integer, in Fac
    mov byte [si], 0                    ; the sign: positive
    or dx, dx
    jns Positive
    neg dx
    mov byte [si], $80
    ;; Also: FLT10 (GWBAS)
    Positive:
    mov bl, dh                          ; the integer is the mantissa's upper 16 bits, BL and DH
    mov dh, dl
    mov dl, bh
    mov byte [ValueType], 4
    jmp NormalizeSingle
.endproc

;; Multiplies two double-precision operands of an expression (the * operator).
;;
;; In: FAC = one number, ArgumentLow = the other
;; Out: FAC = the product
.proc MultiplyDoubleOperands
    int $D6                             ; a hook for Disk and Advanced BASIC
    ; Falls into <MultiplyDouble>.
.endproc

;; Multiplies the double-precision accumulator by the double at <ArgumentLow>.
;;
;; The accumulator's mantissa is copied to the byte after <OperandBuffer>, where a zero byte makes four words of it.
;; Each word is multiplied by each word of the argument, and the partial products are added up in the 16 bytes from
;; <ProductLow>. The upper half of these is the accumulator itself.
;;
;; In: FAC = one number, ArgumentLow = the other
;; Out: FAC = the product
.proc MultiplyDouble
    mov al, [Fac]
    or al, al
    je Return                           ; zero times anything
    mov al, [Argument]
    or al, al
    jne Multiply
    jmp SetDoubleZero
    ;; Also: FMD10 (GWBAS)
    Return:
    ret
    ;; Also: FMD20 (GWBAS)
    Multiply:
    mov bx, [ArgumentHigh]
    call AddExponents                   ; add the exponents and find the sign
    push word [Fac]                     ; the product's exponent and sign
    mov [ArgumentHigh], bx              ; the argument's mantissa with its top bit set
    call StartDoubleWork                ; copy the accumulator and clear the product; AX = 0

    ; SI steps through the words of the accumulator's copy, and DI through those of the argument.
    mov si, ax
    mov [Fac], ax
    mov bx, OperandBuffer
    mov [Argument], ax
    mov bp, ArgumentLow
    ;; Also: M1 (GWBAS)
    NextWord:
    mov ax, [bx+si]
    or ax, ax
    je StoreCarry                       ; a zero word adds nothing
    mov di, 0
    mov cx, di                          ; CX = the carry into the next word
    ;; Also: M4 (GWBAS)
    AddProduct:
    mov ax, [bx+si]
    mul word [bp+di]
    push bx
    mov bx, si
    add bx, di
    add bx, ProductLow                  ; BX = the word of the product to add to
    add ax, [bx]
    jae AddCarry
    inc dx
    ;; Also: M4A (GWBAS)
    AddCarry:
    add ax, cx
    jae StoreWord
    inc dx
    ;; Also: M4B (GWBAS)
    StoreWord:
    mov [bx], ax
    mov cx, dx
    pop bx
    cmp di, 6
    je RowDone
    inc di
    inc di
    jmps AddProduct
    ;; Also: M4C (GWBAS)
    RowDone:
    mov ax, cx
    ;; Also: M4D (GWBAS)
    StoreCarry:
    push bx
    mov bx, AccumulatorDoubleLow        ; four words above ProductLow
    mov [bx+si], ax
    pop bx
    cmp si, 6
    je CheckLostBits
    inc si
    inc si
    jmps NextWord

    ; Seven bytes of the product lie below the guard byte. If any is not zero, bit 5 of the guard byte says so.
    ;; Also: M5 (GWBAS)
    CheckLostBits:
    mov si, ProductLow+6
    std
    mov cx, 7
    ;; Also: M5AA (GWBAS)
    NextLostByte:
    lodsb
    or al, al
    loope NextLostByte
    je Normalize
    or byte [AccumulatorGuard], $20
    ;; Also: M5AB (GWBAS)
    Normalize:
    mov al, [AccumulatorHigh]
    or al, al                           ; is the product's top bit set?
    pop word [Fac]
    js AddOneToExponent
    mov bx, AccumulatorGuard            ; no: shift one bit left
    mov cx, 4
    ;; Also: M5A (GWBAS)
    ShiftLeft:
    rcl word [bx], 1
    inc bx
    inc bx
    loop ShiftLeft
    ;; Also: M5B (GWBAS)
    Round:
    jmp RoundDouble
    ;; Also: M6 (GWBAS)
    AddOneToExponent:
    inc byte [Fac]
    jne Round
    jmp OverflowResult
.endproc

;; Multiplies the single-precision accumulator by the number in BX:DX.
;;
;; The three partial products of 16 bits and more are added up in BX:CX. What the lowest one has below its upper 16
;; bits is dropped.
;;
;; In: BX = the number's sign, high mantissa byte and exponent (BH), DX = its low mantissa
;; Out: FAC = the product
.proc MultiplyBxDx
    call GetNumberSign
    je ReturnZero
    or bh, bh
    jne Multiply
    ;; Also: FMS00 (GWBAS)
    ReturnZero:
    jmp SetZero
    ;; Also: FMS05 (GWBAS)
    Multiply:
    call AddExponents                   ; add the exponents and find the sign; BX = the number's high mantissa byte
    mov cx, [AccumulatorHigh]
    xor ch, ch                          ; CX = the accumulator's high mantissa byte
    mov ax, [AccumulatorLow]
    mov bh, ch
    push bx                             ; for the third product: both high bytes
    push cx
    push dx                             ; for the second: the number's low word and the accumulator's high byte
    push cx
    push ax
    mul dx                              ; low word times low word, of which the upper half counts
    mov cx, dx
    pop ax
    mul bx                              ; the accumulator's low word times the number's high byte
    add cx, ax
    jae SecondProduct
    inc dx
    ;; Also: FMS10 (GWBAS)
    SecondProduct:
    mov bx, dx
    pop dx
    pop ax
    mul dx
    add cx, ax
    jae ThirdProduct
    inc dx
    ;; Also: FMS20 (GWBAS)
    ThirdProduct:
    add bx, dx
    pop dx
    pop ax
    mul dl
    add bx, ax
    jae CheckTopBit
    rcr bx, 1                           ; a carry out of the top: shift right again
    rcr cx, 1
    inc byte [Fac]
    jne CheckTopBit
    jmp OverflowResult
    ;; Also: FMS30 (GWBAS)
    CheckTopBit:
    or bh, bh
    jns ShiftLeft
    inc byte [Fac]
    jne Round
    jmp OverflowResult
    ;; Also: FMS35 (GWBAS)
    ShiftLeft:
    rcl cx, 1
    rcl bx, 1
    ;; Also: FMS37 (GWBAS)
    Round:
    mov dl, ch                          ; BL:DX = the mantissa, AH = the byte below it
    mov dh, bl
    mov bl, bh
    mov ah, cl
    jmp RoundSingle
.endproc

;; A `ret` that nothing reaches.
UnusedReturnByte:
    .byte $C3

;; Writes a floating-point number in free format, as `PRINT` does.
;;
;; The number is written with a plain decimal point when 7 digits (16 for a double) are enough for that, and otherwise
;; as one digit, a fraction and an exponent. A fraction loses its ending zeros.
;;
;; In: BX = where the text goes, after the sign, FAC = the number, positive and not zero, carry = set for single
;;     precision, parity as <TestType> gives it
;; Out: BX = the text at <NumberBuffer>+1, CX = its end, where a zero byte is
.proc FormatFloat
    push bx
    mov al, 8
    jb SetDigits
    mov al, $11
    ;; Also: FFM10 (GWBAS)
    SetDigits:
    mov ch, al                          ; CH and CL = the digits there are, plus one
    mov cl, al
    push cx
    pushf
    call ScaleToDigits                  ; AL = the power of ten that the integer of 7 or 16 digits needs
    or al, al
    je CheckSmall
    jns TooLarge
    ;; Also: FFM11 (GWBAS)
    CheckSmall:
    popf
    pop cx
    push ax
    jnp CheckSingle
    add al, $10
    pop ax
    jns PlainNotation
    jmps CountZeros
    ;; Also: FFM15 (GWBAS)
    TooLarge:
    popf
    pop cx
    jmps UseExponent
    ;; Also: FFM16 (GWBAS)
    CheckSingle:
    add al, 7
    pop ax
    jns PlainNotation

    ; Below 0.1: plain notation will do if the zeros that end the integer make room for those after the point.
    ;; Also: FFM17 (GWBAS)
    CountZeros:
    push ax
    call CountEndingZeros
    pop ax
    mov ah, al
    add ah, cl
    jle UseExponent
    add ch, al
    jmps SetPointPlace

    ; Plain notation: CH = the digits before the point plus 2, and AL = 2 makes the exponent 0.
    ;; Also: FFM18 (GWBAS)
    PlainNotation:
    add al, ch
    inc ch
    cmp ch, al
    mov ch, 3
    jb HavePlaces
    mov ch, al
    ;; Also: FFM19 (GWBAS)
    SetPointPlace:
    inc ch
    mov al, 2
    jmps HavePlaces

    ; Exponential notation: the point follows the first digit.
    ;; Also: FFM20 (GWBAS)
    UseExponent:
    add al, ch
    mov ch, 3
    ;; Also: FFM30 (GWBAS)
    HavePlaces:
    dec al
    dec al
    pop bx
    push ax                             ; the exponent, and in the flags whether it is zero and its sign
    pushf
    xor cl, cl                          ; no commas
    call PutPointAndZeros
    mov byte [bx], '0'
    jne PutNumber
    inc bx                              ; the point is written: keep this zero after it
    ;; Also: FFM40 (GWBAS)
    PutNumber:
    call PutDigits
    ;; Also: FFM50 (GWBAS)
    DropZeros:
    dec bx
    cmp byte [bx], '0'
    je DropZeros
    cmp byte [bx], '.'
    je PutEnd                           ; drop the point too when nothing follows it
    inc bx
    ;; Also: FFM60 (GWBAS)
    PutEnd:
    popf
    pop ax
    je EndNumberText
    ; Falls into <PutExponent>.
.endproc

;; Writes the exponent and ends the number: E or D, the sign and two digits.
;;
;; In: BX = where it goes, AL = the exponent, sign = set when it is negative, ValueType = 4 for an E or 8 for a D
;; Out: BX = the text at <NumberBuffer>+1, CX = its end, where a zero byte is
.proc PutExponent
    pushf
    push ax
    call TestType
    mov ah, 'E'
    jnp PutLetter                       ; odd parity: single precision
    mov ah, 'D'
    ;; Also: FFM70 (GWBAS)
    PutLetter:
    mov [bx], ah
    inc bx
    pop ax
    popf
    mov byte [bx], '+'
    jns SplitDigits
    mov byte [bx], '-'
    neg al
    ;; Also: FFM80 (GWBAS)
    SplitDigits:
    mov ah, '0'-1                       ; AH counts the tens
    ;; Also: FFM90 (GWBAS)
    NextTen:
    inc ah
    sub al, 10
    jae NextTen
    add al, '0'+10
    inc bx
    xchg al, ah
    mov [bx], ax                        ; the tens, then the units
    inc bx
    inc bx
    ; Falls into <EndNumberText>.
.endproc

;; Ends a number's text with a zero byte.
;;
;; In: BX = the end of the text
;; Out: BX = the text at <NumberBuffer>+1, CX = its end
;; Keeps: AX, DX, SI, DI
;; Also: FFM100 (GWBAS)
.proc EndNumberText
    mov byte [bx], 0
    xchg bx, cx
    mov bx, NumberBuffer+1
    ret
.endproc

;; Writes the decimal point and the zeros after it for a number below 1, and otherwise counts as <PutPointOrComma>.
;;
;; In: BX = where the text goes, CH = two more than the digits before the point, 1 to write the point now, or less than
;;     1 to write 1 - CH zeros after it too, CL = 0
;; Out: BX = the text after what was written, zero = set when the point was written, CX = the counts that are left
.proc PutPointAndZeros
    dec ch
    jns PutPointOrComma::Test
    mov [Work2], bx
    mov byte [bx], '.'
    ;; Also: FTN10 (GWBAS)
    NextZero:
    inc bx
    mov byte [bx], '0'
    inc ch
    jne NextZero
    inc bx
    xor cx, cx
    jmps PutPointOrComma::Save
.endproc

;; Writes the decimal point or a comma if one is due before the next digit.
;;
;; The digits are written from left to right, and this comes before each. The counts stay in <FieldDecimals> and
;; <FieldDigits> too. The point's address goes to <Work2>, for <FitField>.
;;
;; In: BX = where the text goes, CH = one more than the digits still to come before the point, CL = the same before a
;;     comma, or 0 for no commas
;; Out: BX = the text after what was written, CX = the counts that are left, zero = set when the point was written
;; Keeps: AX, DX, SI, DI
.proc PutPointOrComma
    dec ch
    ;; Also: FTD05 (GWBAS)
    Test:
    jne CheckComma
    mov byte [bx], '.'
    mov [Work2], bx
    inc bx
    xor cx, cx                          ; no more points or commas
    jmps Save
    ;; Also: FTD10 (GWBAS)
    CheckComma:
    dec cl
    jne Save
    mov byte [bx], ','
    inc bx
    mov cl, 3
    ;; Also: FTD20 (GWBAS)
    Save:
    mov [FieldDecimals], cx
    ret
.endproc

;; Writes the integer in the accumulator as five digits, with leading zeros.
;;
;; In: BX = where the digits go, AccumulatorLow = the integer, unsigned, CX = the counts for <PutPointOrComma>
;; Out: BX = the end of the digits, where a zero byte is
.proc PutInteger
    mov ah, 5
    mov bp, IntegerPlaces-ROM_BASE      ; 10000, 1000, 100, 10 and 1
    ; Falls into <PutIntegerDigits>.
.endproc

;; Writes the last digits of a number, by subtracting powers of ten.
;;
;; In: BX = where the digits go, AccumulatorLow = the number, AH = how many digits, BP = the first power's offset in
;;     the ROM, CX = the counts for <PutPointOrComma>
;; Out: BX = the end of the digits, where a zero byte is, AccumulatorLow = 0
;; Also: FCI10 (GWBAS)
.proc PutIntegerDigits
    call PutPointOrComma
    cs
    mov dx, [bp+$0000]
    inc bp
    inc bp
    mov si, [AccumulatorLow]
    mov al, '0'-1                       ; AL counts the subtractions as a digit
    ;; Also: FCI20 (GWBAS)
    Subtract:
    inc al
    sub si, dx
    jae Subtract
    add si, dx                          ; undo the one too many
    mov [bx], al
    inc bx
    mov [AccumulatorLow], si
    dec ah
    jne PutIntegerDigits
    call PutPointOrComma                ; the point may follow the last digit
    mov byte [bx], 0
    ret
.endproc

;; Writes the 16-bit number in the accumulator in octal, without leading zeros.
;;
;; In: AccumulatorLow = the number
;; Out: BX = the text in <NumberBuffer>, ending in a zero byte
.proc WriteOctal
    mov cx, $0301                       ; the first digit is 1 bit, and the others are 3
    mov si, 6
    jmps WriteByBits
.endproc

;; Writes the 16-bit number in the accumulator in hexadecimal, without leading zeros.
;;
;; In: AccumulatorLow = the number
;; Out: BX = the text in <NumberBuffer>, ending in a zero byte
.proc WriteHex
    mov cx, $0404                       ; every digit is 4 bits
    mov si, 4
    ; Falls into <WriteByBits>.
.endproc

;; Writes the 16-bit number in the accumulator in a base that is a power of two.
;;
;; In: AccumulatorLow = the number, SI = its digits, CL = the bits of the first digit, CH = the bits of the others
;; Out: BX = the text in <NumberBuffer> without leading zeros, ending in a zero byte
;; Also: FTH10 (GWBAS)
.proc WriteByBits
    mov di, NumberBuffer
    cld
    mov bx, HexDigits-ROM_BASE          ; the characters 0 to F
    mov dx, [AccumulatorLow]
    push si
    ;; Also: FTH20 (GWBAS)
    NextDigit:
    mov al, dh
    xor ah, ah
    shl ax, cl                          ; the top bits of DX go to AH
    xchg ah, al
    cs
    xlat
    stosb
    shl dx, cl
    mov cl, ch
    dec si
    jne NextDigit
    mov byte [di], 0

    ; Skip the leading zeros, but never the last digit.
    mov bx, NumberBuffer
    pop cx
    dec cl
    ;; Also: FTH40 (GWBAS)
    SkipZero:
    cmp byte [bx], '0'
    jne Done
    inc bx
    loop SkipZero
    ;; Also: FTH50 (GWBAS)
    Done:
    ret
.endproc

;; Writes the 7 digits of a single or the 16 digits of a double, rounded to an integer.
;;
;; In: BX = where the digits go, FAC = the number, positive and below 10^7 or 10^16, CX = the counts for
;;     <PutPointOrComma>
;; Out: BX = the end of the digits, where a zero byte is
.proc PutDigits
    call TestType
    jnp Single                          ; odd parity: single precision
    push cx
    push bx

    ; Add a half unless the number is an integer already: compare it with its own whole part.
    mov si, AccumulatorDoubleLow
    mov di, ArgumentLow
    mov cx, 4
    cld
    rep
    movsw
    call FloorDouble
    push bx
    mov bx, ArgumentHigh
    call CompareNumberAt
    pop bx
    mov si, ArgumentLow
    mov di, AccumulatorDoubleLow
    mov cx, 4
    cld
    rep
    movsw
    je MakeInteger
    call AddDoubleHalf
    ;; Also: FCV05 (GWBAS)
    MakeInteger:
    mov cl, [Fac]
    sub cl, $B8
    neg cl
    clc                                 ; leave a 7-byte integer in AccumulatorDoubleLow
    call ShiftDoubleToInteger
    pop bx
    pop cx

    ; The first nine digits: 10^15 down to 10^7.
    mov si, DoublePlaces-ROM_BASE
    mov al, 9
    ;; Also: FCV10 (GWBAS)
    NextDoubleDigit:
    call PutPointOrComma
    push ax
    mov al, '0'-1                       ; AL counts the subtractions as a digit
    push ax
    ;; Also: FCV20 (GWBAS)
    SubtractDouble:
    pop ax
    inc al
    push ax
    call SubtractPowerOfTen
    jae SubtractDouble
    call AddPowerOfTen                  ; undo the one too many, and go to the next power
    pop ax
.if VERSION >= 2
    jmps StoreDigit
.else
    cmp al, '9'+1
.endif

    ; C1.00: a number rounded up to 10^16 gives a first digit of ten. Later versions scale the number so that this
    ; cannot happen, and jump over the next five instructions.
    jne StoreDigit
    mov byte [bx], '1'
    inc bx
    mov byte [bx], '0'
    jmps DigitStored
    StoreDigit:
    mov [bx], al
    DigitStored:
    inc bx
    pop ax
    dec al
    jne NextDoubleDigit

    ; What is left is below 10^7 and goes where a single's integer would be.
    push cx
    mov si, AccumulatorDoubleLow
    mov di, AccumulatorLow
    mov cx, 2
    cld
    rep
    movsw
    pop cx
    jmps SevenDigits

    ; Single precision: the same rounding.
    ;; Also: FCV40 (GWBAS)
    Single:
    push bx
    push cx
    call PushSingleWords
    call FloorSingle
    pop dx
    pop bx                              ; BX:DX = the number as it was
    call CompareBxDx
    je ToInteger
    mov [AccumulatorHigh], bx
    mov [AccumulatorLow], dx
    call AddSingleHalf
    ;; Also: FCV45 (GWBAS)
    ToInteger:
    mov al, 1
    call FloorToInteger
    mov [AccumulatorHigh], bx
    mov [AccumulatorLow], dx
    pop cx
    pop bx

    ; Seven digits: three by the 3-byte powers 10^6 to 10^4, then four by words.
    ;; Also: FCV50 (GWBAS)
    SevenDigits:
    mov al, 3
    mov dx, SinglePlaces-ROM_BASE
    ;; Also: FCV60 (GWBAS)
    NextDigit:
    call PutPointOrComma
    push ax
    push bx
    push dx
    call GetBxDx                        ; BL:DX = the integer
    pop bp
    mov al, '0'-1
    push ax
    ;; Also: FCV70 (GWBAS)
    Subtract:
    pop ax
    inc al
    push ax
    call SubtractPlace
    jae Subtract
    cs
    add dx, [bp+$0000]                  ; undo the one too many
    cs
    adc bl, [bp+$0002]
    inc bp
    inc bp
    inc bp
    call LoadBxDx
    pop ax
    xchg dx, bp
    pop bx
    mov [bx], al
    inc bx
    pop ax
    dec al
    jne NextDigit
    inc dx                              ; skip 10000, the first of the powers in words
    inc dx
    mov bp, dx
    mov ah, 4
    jmp PutIntegerDigits
.endproc

;; Subtracts a power of ten from the 7-byte integer at <AccumulatorDoubleLow>.
;;
;; In: SI = the power's offset in the ROM
;; Out: carry = set when the integer was smaller than the power
;; Keeps: BX, CX, DX, SI
;; Also: DSUBI (GWBAS)
.proc SubtractPowerOfTen
    push cx
    push si
    mov cx, 7
    mov di, AccumulatorDoubleLow
    clc
    cld
    ;; Also: DSUBI1 (GWBAS)
    NextByte:
    cs
    lodsb
    sbb [di], al
    inc di
    loop NextByte
    pop si
    pop cx
    ret
.endproc

;; Adds a power of ten to the 7-byte integer at <AccumulatorDoubleLow>, and steps to the next power.
;;
;; In: SI = the power's offset in the ROM
;; Out: SI = the offset of the next power, seven bytes on
;; Keeps: BX, CX, DX
;; Also: DADDI (GWBAS)
.proc AddPowerOfTen
    push cx
    mov cx, 7
    mov di, AccumulatorDoubleLow
    clc
    cld
    ;; Also: DADDI1 (GWBAS)
    NextByte:
    cs
    lodsb
    adc [di], al
    inc di
    loop NextByte
    pop cx
    ret
.endproc

;; Scales the accumulator by a power of ten so that its digits lie before the decimal point: 7 of them for a single and
;; 16 for a double.
;;
;; <ScalePowers> gives the power of ten for each binary exponent. The exponent alone does not tell the exact number of
;; digits, so one more multiplication by ten may be needed.
;;
;; In: FAC = the number, positive and not zero
;; Out: FAC = the scaled number, AL = the power of ten to multiply it by to get the number back, zero and sign = set as
;;     AL is
;; Keeps: BX, CX
.proc ScaleToDigits
    push bx
    push cx
    xor di, di
    push di                             ; the power of ten so far

    ; Bring the number to about 10^6, for a double too.
    ;; Also: FNV10 (GWBAS)
    NextScale:
    mov bx, ScalePowers-ROM_BASE
    mov al, [Fac]
    cs
    xlat
    or al, al
    je Bracketed
    pop di
    cbw
    sub di, ax
    push di
.if VERSION >= 2
    mov dx, ax
    call MultiplyByPowerOfTen           ; multiply by 10^DX
    jmps NextScale
    ;; Also: FNV20 (GWBAS)
    Bracketed:
    mov bx, Ten+$2C-ROM_BASE            ; the upper four bytes of 10^6
    call CopySingleConstant
    call CompareSingleAt
    jae CheckType
    call MultiplyByTen
    pop di
    dec di
    push di
    ;; Also: FNV30 (GWBAS)
    CheckType:
    call TestType
    jb Done                             ; single precision has its 7 digits
    mov bx, Billion-ROM_BASE            ; 10^9
    call LoadArgumentConstant
    call MultiplyDouble
    pop ax
    sub al, 9
    push ax

    ; Later versions make sure that rounding cannot give 10^16, which would have 17 digits.
    mov bx, LargestSixteenDigits-ROM_BASE ; just below 10^16
    call CopyDoubleConstant
    call CompareDoubleAt
    jbe Done
    call DivideByTen
    pop ax
    inc al
    push ax
    ;; Also: FNV40 (GWBAS)
    Done:
    pop ax
    pop cx
    pop bx
    or al, al
    ret
.else
    mov bx, ax
    shl bx, 1                           ; eight bytes for each power
    shl bx, 1
    shl bx, 1
    add bx, PowersOfTen-ROM_BASE
    call TestType
    jae ScaleDouble
    call MultiplyBySingleConstant
    jmps NextScale
    ScaleDouble:
    call LoadArgumentConstant
    call MultiplyDouble
    jmps NextScale
    Bracketed:
    mov bx, Ten+$2C-ROM_BASE            ; the upper four bytes of 10^6
    call CopySingleConstant
    call CompareSingleAt
    jae CheckType
    call MultiplyByTen
    pop di
    dec di
    push di
    CheckType:
    call TestType
    jb PopPower                         ; single precision has its 7 digits
    mov bx, Billion-ROM_BASE            ; 10^9
    call LoadArgumentConstant
    call MultiplyDouble
    pop ax
    sub al, 9
    jmps PopRegisters
.endif

    ; C1.00 ends here. Nothing reaches these instructions in later versions.
    PopPower:
    pop ax
    PopRegisters:
    pop cx
    pop bx
    or al, al
    ret
.endproc

;; Replaces the leading zeros and commas of a number's text by spaces or asterisks, and puts the $ and the sign before
;; the first digit.
;;
;; In: NumberBuffer+1 = the sign character, then the digits, ending in a zero byte, FormatFlags = the format
;; Out: BX = the text's first character, zero = set unless the sign is to follow the number, and then CH = the sign
.proc SuppressLeadingZeros
    mov bx, NumberBuffer+1
    mov ch, [bx]                        ; CH = the sign character
    mov cl, ' '
    mov ah, [FormatFlags]
    test ah, $20
    je ReplaceCharacter
    cmp ch, cl
    mov cl, '*'                         ; asterisks fill the field
    jne ReplaceCharacter
    test ah, 4
    jne ReplaceCharacter
    mov ch, cl                          ; an asterisk instead of a space for the sign too
    ;; Also: FZ10 (GWBAS)
    ReplaceCharacter:
    mov [bx], cl
    call GetNextNumberCharacter
    je PutZero                          ; the end: the number is all zeros
    mov bp, NumberCharacters+9-ROM_BASE ; the last of ten characters, .eE%#!Dd,0
    ;; Also: FZ20 (GWBAS)
    NextSpecial:
    cs
    cmp al, [bp+$0000]
    je JumpByCharacter
    cmp bp, NumberCharacters-ROM_BASE ; the first of them
    je PutDollar
    dec bp
    jmps NextSpecial
    ;; Also: FZ30 (GWBAS)
    JumpByCharacter:
    sub bp, NumberCharacters-ROM_BASE
    shl bp, 1
    cs
    jmp word [bp+ByCharacter-ROM_BASE]

    ;; Where to go for each of the ten characters. Commas and zeros are replaced, and a zero goes before a point or a
    ;; D. The table takes the third character for a small e, but it is the capital: so an E without digits gets no
    ;; zero.
    ;; Also: FZ45 (GWBAS)
    ByCharacter:
    .word PutZero-ROM_BASE              ; .
    .word PutZero-ROM_BASE              ; e
    .word PutDollar-ROM_BASE            ; E
    .word PutDollar-ROM_BASE            ; %
    .word PutDollar-ROM_BASE            ; #
    .word PutDollar-ROM_BASE            ; !
    .word PutZero-ROM_BASE              ; D
    .word PutDollar-ROM_BASE            ; d
    .word ReplaceCharacter-ROM_BASE     ; ,
    .word ReplaceCharacter-ROM_BASE     ; 0

    ;; Also: FZ50 (GWBAS)
    PutZero:
    dec bx
    mov byte [bx], '0'
    ;; Also: FZ60 (GWBAS)
    PutDollar:
    mov ah, [FormatFlags]
    test ah, $10
    je CheckSign
    dec bx
    mov byte [bx], '$'
    ;; Also: FZ70 (GWBAS)
    CheckSign:
    test ah, 4
    jne Done
    dec bx
    mov [bx], ch
    xor ch, ch                          ; sets zero: no sign to follow
    ;; Also: FZ90 (GWBAS)
    Done:
    ret
.endproc

;; Writes zeros.
;;
;; In: BX = where they go, AL = how many
;; Out: BX = the address after them, AL = 0
;; Keeps: CX, DX, SI, DI
.proc PutZeros
    or al, al
    jmps Check
    ;; Also: FTZ10 (GWBAS)
    NextZero:
    mov byte [bx], '0'
    inc bx
    dec al
    ;; Also: FTZ15 (GWBAS)
    Check:
    jne NextZero
    ret
.endproc

;; Writes the point or comma that is due, then the zeros that <PutZerosAndPoint> has left.
;; Also: FTZC10 (GWBAS)
.proc PutPointThenZeros
    call PutPointOrComma
    ; Falls into <PutZerosAndPoint>.
.endproc

;; Writes zeros, with the decimal point and the commas that are due between them.
;;
;; In: BX = where they go, AL = how many, not 0, CX = the counts for <PutPointOrComma>
;; Out: BX = the address after them, AL = 0, CX = the counts that are left
.proc PutZerosAndPoint
    mov byte [bx], '0'
    inc bx
    dec al
    jne PutPointThenZeros
    ret
.endproc

;; Starts a number's text: its sign, a space or a -, and a first 0. The accumulator loses its sign.
;;
;; Out: BX = the address of the 0, <NumberBuffer>+2, zero = set when the number is zero, FAC = the number without its
;;     sign
;; Errors: `Type mismatch` for a string, from C1.10 on
.proc PutSign
    mov bx, NumberBuffer+1
    mov byte [bx], ' '
    push bx
    call GetNumberSign
    pop bx
    pushf
    jns PutFirstZero
    mov byte [bx], '-'
    push bx
    call NegateNumber
    pop bx
    or al, 1
    ;; Also: FO20 (GWBAS)
    PutFirstZero:
    inc bx
    mov byte [bx], '0'
    popf
    ret
.endproc

;; Converts a number of any type to text in free format, as `PRINT`, `STR$` and `LIST` show it.
;;
;; The text starts with a space or a -. A single or a double that is too large or too small for its digits gets an
;; exponent: see <FormatFloat>.
;;
;; In: FAC = the number, ValueType = its type
;; Out: BX = the text in <NumberBuffer>, its sign first, ending in a zero byte
;; Also: FOUT (GWBAS)
.proc FormatNumber
    int $D8                             ; a hook for Disk and Advanced BASIC
    ; Falls into <FormatFree>.
.endproc

;; Converts a number to text in free format, without <FormatNumber>'s hook.
;;
;; In: FAC = the number, ValueType = its type
;; Out: BX = the text in <NumberBuffer>, its sign first, ending in a zero byte
.proc FormatFree
    call PutSign
    jne FormatMagnitude
    inc bx
    mov byte [bx], 0                    ; the text for zero is a space and a 0
    mov bx, NumberBuffer+1
    ret
.endproc

;; Writes a number's digits after its sign, in free format.
;;
;; <StartNumberText> comes here with the number that <PrintInteger> prints, which may be up to 65535.
;;
;; In: BX = <NumberBuffer>+2, FAC = the number without its sign, ValueType = its type, NumberBuffer+1 = the sign
;; Out: BX = the text, its sign first, ending in a zero byte
.proc FormatMagnitude
    call TestType
    jns Float
    mov cx, $0700                       ; no commas, and a point only after more digits than there are
    xor ax, ax
    mov [FormatFlags], ax               ; no format
    mov [FieldDecimals], cx
    call PutInteger
    jmp SuppressLeadingZeros
    ;; Also: FO50 (GWBAS)
    Float:
    jmp FormatFloat
.endproc
