; retrocore: style=strict

;; The numeric constants, and the arithmetic operators and conversions that the evaluator calls.
;;
;; A single or double precision number is stored lowest mantissa byte first and ends with its exponent. The exponent is
;; the power of two plus $80, and zero means that the number is 0. The mantissa is a fraction from 0.5 to 1, so its top
;; bit is always 1, and the sign is stored in that bit's place: 0 for positive. A single has three mantissa bytes and a
;; double seven. The constants are in the ROM, so they are read with a `cs` prefix or copied to RAM first.

;; Tells whether the E after a number's digits begins `ELSE` or `EQV` instead of an exponent.
;;
;; In: BX = the text pointer, at the E
;; Out: zero = set if the next character is L or Q, in either case
;; Keeps: BX
.proc CheckElseOrEqv
    push bx
    call GetNextNumberCharacter         ; AL = the character after the E
    cmp al, $6C                         ; a small l
    je Return
    cmp al, 'L'
    je Return
    cmp al, $71                         ; a small q
    je Return
    cmp al, 'Q'

    ;; Also: CK10 (GWBAS)
    Return:
    pop bx
    ret
.endproc

;; The power of ten to multiply a number by to print it, a signed byte for each exponent byte from 0 to 255.
;;
;; <ScaleToDigits> multiplies again and again, until it reads a zero here: the exponent is then $94 to $97 and the
;; number is about a million, so that its first digits are a whole number.
ScalePowers:
    .byte $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26, $26 ; Exponents $00 to $0F
    .byte $26, $26, $26, $26, $26, $26, $26, $26, $26, $25, $25, $25, $24, $24, $24, $23 ; Exponents $10 to $1F
    .byte $23, $23, $22, $22, $22, $22, $21, $21, $21, $20, $20, $20, $1F, $1F, $1F, $1F ; Exponents $20 to $2F
    .byte $1E, $1E, $1E, $1D, $1D, $1D, $1D, $1C, $1C, $1C, $1B, $1B, $1B, $1A, $1A, $1A ; Exponents $30 to $3F
    .byte $19, $19, $19, $19, $18, $18, $18, $17, $17, $17, $17, $16, $16, $16, $16, $15 ; Exponents $40 to $4F
    .byte $15, $15, $14, $14, $14, $13, $13, $13, $13, $12, $12, $12, $11, $11, $11, $10 ; Exponents $50 to $5F
    .byte $10, $10, $10, $0F, $0F, $0F, $0E, $0E, $0E, $0D, $0D, $0D, $0D, $0C, $0C, $0C ; Exponents $60 to $6F
    .byte $0B, $0B, $0B, $0A, $0A, $0A, $0A, $09, $09, $09, $08, $08, $08, $07, $07, $07 ; Exponents $70 to $7F
    .byte $06, $06, $06, $06, $05, $05, $05, $04, $04, $04, $03, $03, $03, $03, $02, $02 ; Exponents $80 to $8F
    .byte $02, $01, $01, $01, $00, $00, $00, $00, $FF, $FF, $FF, $FE, $FE, $FE, $FD, $FD ; Exponents $90 to $9F
    .byte $FD, $FD, $FC, $FC, $FC, $FB, $FB, $FB, $FA, $FA, $FA, $FA, $F9, $F9, $F9, $F8 ; Exponents $A0 to $AF
    .byte $F8, $F8, $F7, $F7, $F7, $F7, $F6, $F6, $F6, $F5, $F5, $F5, $F4, $F4, $F4, $F4 ; Exponents $B0 to $BF
    .byte $F3, $F3, $F3, $F2, $F2, $F2, $F1, $F1, $F1, $F1, $F0, $F0, $F0, $EF, $EF, $EF ; Exponents $C0 to $CF
    .byte $EE, $EE, $EE, $EE, $ED, $ED, $ED, $EC, $EC, $EC, $EB, $EB, $EB, $EB, $EA, $EA ; Exponents $D0 to $DF
    .byte $EA, $E9, $E9, $E9, $E8, $E8, $E8, $E7, $E7, $E7, $E7, $E6, $E6, $E6, $E5, $E5 ; Exponents $E0 to $EF
    .byte $E5, $E4, $E4, $E4, $E4, $E3, $E3, $E3, $E2, $E2, $E2, $E1, $E1, $E1, $E1, $E0 ; Exponents $F0 to $FF

.if VERSION = 1
;; The powers of ten from 1E-38 to 0.01, in double precision. <Tenth> and <PowersOfTen> follow, so that a power of ten
;; from -38 to 38 is found by adding eight times the power to the address of <PowersOfTen>.
;;
;; None of the powers below 1 is exact. The later versions divide by the powers above 1 instead, and use this room for
;; patches.
SmallPowers:
    .byte $23, $C7, $53, $ED, $DC, $C7, $59, $02 ; 1E-38
    .byte $76, $5C, $54, $14, $EA, $1C, $08, $06 ; 1E-37
    .byte $93, $73, $69, $99, $24, $24, $2A, $09 ; 1E-36
    .byte $78, $D0, $C3, $BF, $2D, $AD, $54, $0C ; 1E-35
    .byte $4B, $62, $DA, $97, $3C, $EC, $04, $10 ; 1E-34
    .byte $DE, $FA, $D0, $BD, $4B, $27, $26, $13 ; 1E-33
    .byte $95, $39, $45, $AD, $1E, $B1, $4F, $16 ; 1E-32
    .byte $FD, $43, $4B, $2C, $B3, $CE, $01, $1A ; 1E-31
    .byte $FD, $14, $5E, $F7, $5F, $42, $22, $1D ; 1E-30
    .byte $3C, $9A, $35, $F5, $F7, $D2, $4A, $20 ; 1E-29
    .byte $CB, $00, $83, $F2, $B5, $87, $7D, $23 ; 1E-28
    .byte $7F, $E0, $91, $B7, $D1, $74, $1E, $27 ; 1E-27
    .byte $9E, $58, $76, $25, $06, $12, $46, $2A ; 1E-26
    .byte $C6, $EE, $D3, $AE, $87, $96, $77, $2D ; 1E-25
    .byte $3C, $75, $44, $CD, $14, $BE, $1A, $31 ; 1E-24
    .byte $8B, $92, $95, $00, $9A, $6D, $41, $34 ; 1E-23
    .byte $2D, $F7, $BA, $80, $00, $C9, $71, $37 ; 1E-22
    .byte $7C, $DA, $74, $50, $A0, $1D, $17, $3B ; 1E-21
    .byte $1B, $11, $92, $64, $08, $E5, $3C, $3E ; 1E-20
    .byte $62, $95, $B6, $7D, $4A, $1E, $6C, $41 ; 1E-19
    .byte $5E, $1D, $92, $8E, $EE, $92, $13, $45 ; 1E-18
    .byte $B5, $A4, $36, $32, $AA, $77, $38, $48 ; 1E-17
    .byte $E2, $4D, $C4, $BE, $94, $95, $66, $4B ; 1E-16
    .byte $AD, $B0, $3A, $F7, $7C, $1D, $10, $4F ; 1E-15
    .byte $D9, $5C, $09, $35, $DC, $24, $34, $52 ; 1E-14
    .byte $0F, $B4, $4B, $42, $13, $2E, $61, $55 ; 1E-13
    .byte $89, $50, $6F, $09, $CC, $BC, $0C, $59 ; 1E-12
    .byte $AC, $24, $CB, $0B, $FF, $EB, $2F, $5C ; 1E-11
    .byte $D6, $ED, $BD, $CE, $FE, $E6, $5B, $5F ; 1E-10
    .byte $A6, $B4, $36, $41, $5F, $70, $09, $63 ; 1E-9
    .byte $CF, $61, $84, $11, $77, $CC, $2B, $66 ; 1E-8
    .byte $43, $7A, $E5, $D5, $94, $BF, $56, $69 ; 1E-7
    .byte $6A, $6C, $AF, $05, $BD, $37, $06, $6D ; 1E-6
    .byte $85, $47, $1B, $47, $AC, $C5, $27, $70 ; 1E-5
    .byte $66, $19, $E2, $58, $17, $B7, $51, $73 ; 1E-4
    .byte $E0, $4F, $8D, $97, $6E, $12, $03, $77 ; 1E-3
    .byte $D8, $A3, $70, $3D, $0A, $D7, $23, $7A ; 0.01
.else
;; Applies the exponent and the decimal point of a number that has been read as a whole number.
;;
;; When the number of digits after the point brings the exponent below -32768, as in 1.23E-99999, the jump to
;; <MultiplyByPowerOfTen::Underflow> is wrong: it pops two words that only <MultiplyByPowerOfTen> pushes, and the text
;; pointer in BX is lost.
;;
;; In: DX = the exponent as typed, without its sign, SI = negative if there was a minus sign, DI = the number of digits
;;     after the decimal point, Fac = the digits as a number
;; Out: Fac = the number
.proc ScaleByExponent
    or si, si
    jns SubtractDigits
    neg dx

    ;; Also: FIN05 (GWBAS)
    SubtractDigits:
    sub dx, di
    jo MultiplyByPowerOfTen::Underflow
    je MultiplyByPowerOfTen::Return     ; the number is right as it is
    ; Falls into <MultiplyByPowerOfTen>.
.endproc

;; Multiplies the accumulator by a power of ten, in double precision, and gives it its old precision back.
;;
;; A result that is too small becomes zero. One that is too large gives the Overflow message and the largest number.
;;
;; In: DX = the power, Fac = the number
;; Out: Fac = the product, in the precision it had, but single for an integer
;; Keeps: BX
;; Also: MDPTEN (GWBAS)
.proc MultiplyByPowerOfTen
    push bx
    call TestType
    pushf                               ; carry clear: it was double already
    jae TestPower
    call CdblFunction

    ;; Also: FIN20 (GWBAS)
    TestPower:
    or dx, dx
    js Divide
    cmp dx, 39
    jb LastPower

    ; 1E39 or more is too large for any digits but 0, and 0E39 overflows here too.
    popf
    jae Overflow
    call DoubleToSingle

    ;; Also: FIN25 (GWBAS)
    Overflow:
    pop bx
    jmp OverflowResult

    ; Division goes down to 1E-38 in one step. For less, divide by 1E38 at the end and by the rest first.

    ;; Also: FIN30 (GWBAS)
    Divide:
    cmp dx, -38
    jge LastPower
    add dx, 38
    cmp dx, -38
    jl Underflow
    call ApplyPowerOfTen
    mov dx, $FFDA                       ; -38

    ;; Also: FIN40 (GWBAS)
    LastPower:
    call ApplyPowerOfTen

    ;; Also: FIN45 (GWBAS)
    RestoreType:
    popf                                ; the number's old type
    jae RestoreText
    call DoubleToSingle

    ;; Also: FIN50 (GWBAS)
    RestoreText:
    pop bx

    ;; Also: FIN55 (GWBAS)
    Return:
    ret

    ;; Also: FIN80 (GWBAS)
    Underflow:
    call SetZero
    jmps RestoreType
.endproc

;; Multiplies the double precision accumulator by a power of ten from 1E-38 to 1E38.
;;
;; A negative power divides by the positive one, because those of <PowersOfTen> are more exact than their reciprocals.
;;
;; In: DX = the power, -38 to 38
;; Also: MDP10 (GWBAS)
.proc ApplyPowerOfTen
    or dx, dx
    pushf
    jns LoadPower
    neg dx

    ;; Also: POSEXP (GWBAS)
    LoadPower:
    mov cx, 3
    shl dx, cl                          ; eight bytes for each power
    add dx, PowersOfTen-ROM_BASE
    xchg bx, dx
    call LoadArgumentConstant           ; the argument = the power
    popf
    js Divide
    jmp MultiplyDouble
    Divide:
    call SwapArgument                   ; the number is the dividend, the power the divisor
    jmp DivideArgument
.endproc

;; Goes on with a printer line after a character, or starts a new one when the line is full.
;;
;; This and the routines after it are patches: the code they belong to jumps or calls here.
;;
;; In: BX = the address of the printer's column, $0063, flags = of the column compared with the width
.proc EndFullPrinterLine
    jb StorePrinterColumn
    mov al, $0D                         ; print a carriage return
    nop
    jmp PrintOnPrinter
.endproc

;; Sets the printer's column to 0, after a carriage return, and stores it as <StorePrinterColumn> does.
;;
;; In: BX = the address of the printer's column, $0063
.proc ClearPrinterColumn
    mov byte [bx], 0
    ; Falls into <StorePrinterColumn>.
.endproc

;; Copies the printer's column to the column in the current file's block.
;;
;; In: BX = the address of the printer's column, $0063
;; Out: AL = the column, BX = its address in the file block
.proc StorePrinterColumn
    mov al, [bx]
    call PointToFileColumn              ; BX = the column's address in the file block
    mov [bx], al
    ret
.endproc

;; Prints a line feed if the character just printed was a carriage return, and ends <WriteToPrinter>.
;;
;; In: zero = set for a carriage return, SP = at the AX, DX, BX and flags that <WriteToPrinter> saved, AX on top
.proc AddLineFeed
    jne Restore
    mov al, $0A
    nop
    call WriteToPrinter
    Restore:
    pop ax
    pop dx
    pop bx
    popf
    ret
.endproc

;; Ends a function key's text if all of it has been read, for `INKEY$`, and steps to the next character of the program.
;;
;; In C1.00 `INKEY$` took the zero byte at the text's end for a waiting key, and then waited until one was pressed.
;;
;; In: BX = the text pointer
;; Out: AL, BX, carry, zero = as from <GetNextCharacter>
.proc DropFinishedKeyText
    cmp byte [KeyTextState], 0          ; is a key's text being read?
    je Continue
    push ds
    push bx
    lds bx, [KeyTextPointer]
    cmp byte [bx], 0                    ; at its end?
    pop bx
    pop ds
    jne Continue
    mov byte [KeyTextState], 0
    Continue:
    jmp GetNextCharacter
.endproc

;; Reads another key after a function key's text ended with nothing to return.
;;
;; In: SP = at the DI and SI that <ReadKey> saved, DI on top
.proc ReadNextKey
    pop di
    pop si
    jmp ReadKey
.endproc

;; Checks the divisor of `MOD`. C1.00 did not, and the 8088's divide error interrupt followed.
;;
;; For zero it takes its own return address off the stack, so that <ModuloIntegers> ends too, with the Division by zero
;; message and the largest single precision number in the accumulator.
;;
;; In: BX = the divisor, zero and sign = as `or bx, bx` sets them, DX = the dividend
;; Out: AccumulatorHigh = 0, for the divisor's high word, zero and sign = as before
.proc CheckModDivisor
    jne NotZero
    pop bx                              ; drop the return address
    mov [ResultSign], dh                ; the largest number gets the dividend's sign
    mov bx, $1000                       ; BH is not zero: <SetInfinity> then looks at the sign
    mov byte [ValueType], 4
    jmp DivisionByZeroResult
    NotZero:
    mov word [AccumulatorHigh], 0
    ret
.endproc

.if VERSION = 2
;; Bytes that an earlier version left; nothing uses them. This is an older copy of <CheckModDivisor>, 24
;; bytes above the present one, without its first byte.
OldModDivisor:
    .byte $10, $5B, $88, $36, $A7, $04, $BB, $00
    .byte $10, $C6, $06, $FB, $02, $04, $E9, $10
    .byte $15, $C7, $06, $A5, $04, $00, $00, $C3

;; Bytes that an earlier version left; nothing uses them: the end of C1.00's table of the powers of ten from 1E-38 to
;; 0.01. The first byte belongs to 1E-11.
OldSmallPowers:
    .byte $5C, $D6, $ED, $BD, $CE, $FE, $E6, $5B, $5F ; the end of 1E-11, then 1E-10
    .byte $A6, $B4, $36, $41, $5F, $70, $09, $63 ; 1E-9
    .byte $CF, $61, $84, $11, $77, $CC, $2B, $66 ; 1E-8
    .byte $43, $7A, $E5, $D5, $94, $BF, $56, $69 ; 1E-7
    .byte $6A, $6C, $AF, $05, $BD, $37, $06, $6D ; 1E-6
    .byte $85, $47, $1B, $47, $AC, $C5, $27, $70 ; 1E-5
    .byte $66, $19, $E2, $58, $17, $B7, $51, $73 ; 1E-4
    .byte $E0, $4F, $8D, $97, $6E, $12, $03, $77 ; 1E-3
    .byte $D8, $A3, $70, $3D, $0A, $D7, $23, $7A ; 0.01
.else
;; Stops with "Cartridge Required" on a PCjr that has no Cartridge BASIC.
;;
;; The byte at $FFFF:$000E is $FD on a PCjr. The cartridge must then have nine bytes at $E800:$001A that match those
;; at <CartridgeMark>, "mec032183". BASIC's own start does not come here: <CheckCartridgeAndCopyKeys> calls this, and
;; only a program from outside the ROM calls that.
;;
;; Out: ES = DS, when it returns
;; Keeps: DS
.proc CheckCartridge
    push ds
    mov ax, $FFFF
    mov ds, ax
    mov bx, $0E                         ; the byte that tells the computer's model
    cmp byte [bx], $FD
    jne Return
    mov ax, $E800
    mov es, ax
    mov di, $1A
    mov si, CartridgeMark-ROM_BASE
    mov cx, 9
    rep
    cs
    cmpsb
    jne NoCartridge
    Return:
    pop ds
    push ds
    pop es
    ret

    ; Clear the screen, print the message and wait for ever.
    NoCartridge:
    pop ds
    push ds
    pop es
    mov byte [KeyLineShown], 0
    call ClsStatement
    mov si, CartridgeRequired-ROM_BASE
    NextCharacter:
    sti
    cs
    lodsb
    or al, al
    WaitForEver:
    je WaitForEver
    push si
    mov ah, $0E                         ; the BIOS's teletype output
    int $10
    pop si
    jmps NextCharacter
.endproc

;; Gives an unpacked double its leading 1 and the exponent of a whole number of 56 bits. It is a part of
;; <ShiftDoubleToInteger>.
;;
;; In: AL = the high mantissa byte, BX = the address of the byte below it
.proc PrepareDoubleShift
    or al, $80
    mov [bx+1], al
    mov byte [bx+2], $B8
    ret
.endproc

;; Loads the high word of the single precision accumulator. A zero ends the calling routine with 0 as its answer.
;;
;; C1.10 took the mantissa bytes even if the exponent said that the number was zero.
;;
;; Out: BX = the high mantissa byte and the exponent, or, for zero, BL = 0 and DX = 0, in the caller's caller
;; Keeps: AX, CX
.proc LoadSingleOrZero
    mov bx, [AccumulatorHigh]
    inc bh
    dec bh
    jne Return
    pop dx                              ; drop the return address
    xor bl, bl
    xor dx, dx
    Return:
    ret
.endproc

;; Bytes that an earlier version left; nothing uses them: the end of C1.00's 0.01 in double precision.
OldSmallPowers:
    .byte $3D, $0A, $D7, $23, $7A
.endif
.endif

;; 0.1 in double precision. <DivideByTen> multiplies by it.
Tenth:
    .byte $CD, $CC, $CC, $CC, $CC, $CC, $4C, $7D

;; The powers of ten from 1 up to 1E38, in double precision: this one, <Ten>, <Billion> and <TenToSixteenth> are one
;; table. A power's upper four bytes also serve as a single precision constant.
PowersOfTen:
    .byte $00, $00, $00, $00, $00, $00, $00, $81 ; 1

;; 10 in double precision, and the powers after it.
Ten:
    .byte $00, $00, $00, $00, $00, $00, $20, $84 ; 10
    .byte $00, $00, $00, $00, $00, $00, $48, $87 ; 100
    .byte $00, $00, $00, $00, $00, $00, $7A, $8A ; 1000
    .byte $00, $00, $00, $00, $00, $40, $1C, $8E ; 1E4
    .byte $00, $00, $00, $00, $00, $50, $43, $91 ; 1E5
    .byte $00, $00, $00, $00, $00, $24, $74, $94 ; 1E6
    .byte $00, $00, $00, $00, $80, $96, $18, $98 ; 1E7
    .byte $00, $00, $00, $00, $20, $BC, $3E, $9B ; 1E8

;; 1E9 in double precision, and the powers after it.
Billion:
    .byte $00, $00, $00, $00, $28, $6B, $6E, $9E ; 1E9
    .byte $00, $00, $00, $00, $F9, $02, $15, $A2 ; 1E10
    .byte $00, $00, $00, $40, $B7, $43, $3A, $A5 ; 1E11
    .byte $00, $00, $00, $10, $A5, $D4, $68, $A8 ; 1E12
    .byte $00, $00, $00, $2A, $E7, $84, $11, $AC ; 1E13
    .byte $00, $00, $80, $F4, $20, $E6, $35, $AF ; 1E14
    .byte $00, $00, $A0, $31, $A9, $5F, $63, $B2 ; 1E15

;; 1E16 in double precision, and the powers after it. `PRINT USING` compares with it.
TenToSixteenth:
    .byte $00, $00, $04, $BF, $C9, $1B, $0E, $B6 ; 1E16
    .byte $00, $00, $C5, $2E, $BC, $A2, $31, $B9 ; 1E17
    .byte $00, $40, $76, $3A, $6B, $0B, $5E, $BC ; 1E18
    .byte $00, $E8, $89, $04, $23, $C7, $0A, $C0 ; 1E19
    .byte $00, $62, $AC, $C5, $EB, $78, $2D, $C3 ; 1E20
    .byte $80, $7A, $17, $B7, $26, $D7, $58, $C6 ; 1E21
    .byte $90, $AC, $6E, $32, $78, $86, $07, $CA ; 1E22
    .byte $B5, $57, $0A, $3F, $16, $68, $29, $CD ; 1E23
    .byte $A2, $ED, $CC, $CE, $1B, $C2, $53, $D0 ; 1E24
    .byte $85, $14, $40, $61, $51, $59, $04, $D4 ; 1E25
    .byte $A6, $19, $90, $B9, $A5, $6F, $25, $D7 ; 1E26
    .byte $10, $20, $F4, $27, $8F, $CB, $4E, $DA ; 1E27
    .byte $0A, $94, $F8, $78, $39, $3F, $01, $DE ; 1E28
    .byte $0C, $B9, $36, $D7, $07, $8F, $21, $E1 ; 1E29
    .byte $4F, $67, $04, $CD, $C9, $F2, $49, $E4 ; 1E30
    .byte $23, $81, $45, $40, $7C, $6F, $7C, $E7 ; 1E31
    .byte $B6, $70, $2B, $A8, $AD, $C5, $1D, $EB ; 1E32
    .byte $E4, $4C, $36, $12, $19, $37, $45, $EE ; 1E33
    .byte $1C, $E0, $C3, $56, $DF, $84, $76, $F1 ; 1E34
    .byte $12, $6C, $3A, $96, $0B, $13, $1A, $F5 ; 1E35
    .byte $16, $07, $C9, $7B, $CE, $97, $40, $F8 ; 1E36
    .byte $DC, $48, $BB, $1A, $C2, $BD, $70, $FB ; 1E37
    .byte $89, $0D, $B5, $50, $99, $76, $16, $FF ; 1E38

;; 0.5 in double precision. Its last four bytes are 0.5 in single precision.
Half:
    .byte $00, $00, $00, $00, $00, $00, $00, $80

;; The square root of 0.5 in single precision. Nothing uses it.
RootOfHalf:
    .byte $F1, $04, $35, $80

;; The coefficients of a polynomial for <EvaluatePolynomial>: their number, then the numbers in single precision, the
;; highest power's first. This is the numerator of the approximation to the logarithm to base 2, for numbers from 0.5 to
;; 1.
;;
;; <EncodeProgram> and <DecodeProgram> also use the 13 bytes after the first as a key.
LogNumerator:
    .byte 4
    .byte $9A, $F7, $19, $83            ; 4.8114748
    .byte $24, $63, $43, $83            ; 6.1058521
    .byte $75, $CD, $8D, $84            ; -8.8626604
    .byte $A9, $7F, $83, $82            ; -2.0546668

;; The denominator for <LogNumerator>.
LogDenominator:
    .byte 4
    .byte $00, $00, $00, $81            ; 1
    .byte $E2, $B0, $4D, $83            ; 6.4278421
    .byte $0A, $72, $11, $83            ; 4.5451708
    .byte $F4, $04, $35, $7F            ; 0.35355341

;; The natural logarithm of 2 in single precision. Nothing uses it: <LogFunction> has its own copy.
LogOfTwo:
    .byte $18, $72, $31, $80

;; The characters that may follow the digits when a number is read. <ParseNumberText> jumps by the place in this list.
;; <SuppressLeadingZeros> uses the comma and the zero too, for the text of a formatted number.
NumberCharacters:
    .byte ".eE%#!Dd,0"

;; The value of each decimal place of a double precision number, as whole numbers of seven bytes. <PutDigits>
;; subtracts them to find the first nine digits. The last seven come from <SinglePlaces> and <IntegerPlaces>.
DoublePlaces:
    .byte $00, $80, $C6, $A4, $7E, $8D, $03 ; 1E15
    .byte $00, $40, $7A, $10, $F3, $5A, $00 ; 1E14
    .byte $00, $A0, $72, $4E, $18, $09, $00 ; 1E13
    .byte $00, $10, $A5, $D4, $E8, $00, $00 ; 1E12
    .byte $00, $E8, $76, $48, $17, $00, $00 ; 1E11
    .byte $00, $E4, $0B, $54, $02, $00, $00 ; 1E10
    .byte $00, $CA, $9A, $3B, $00, $00, $00 ; 1E9
    .byte $00, $E1, $F5, $05, $00, $00, $00 ; 1E8
    .byte $80, $96, $98, $00, $00, $00, $00 ; 1E7
    .byte $40, $42, $0F, $00, $00, $00, $00 ; 1E6

;; The values of the decimal places from 1,000,000 to 10,000, as whole numbers of three bytes.
SinglePlaces:
    .byte $40, $42, $0F                 ; 1,000,000
    .byte $A0, $86, $01                 ; 100,000
    .byte $10, $27, $00                 ; 10,000

;; The values of an integer's five decimal places.
IntegerPlaces:
    .word 10000
    .word 1000
    .word 100
    .word 10
    .word 1

;; -32768 in single precision. <FitMinus32768> compares with it.
SingleMinus32768:
    .byte $00, $00, $80, $90

;; The largest positive number, about 1.7E38, in double precision. The last four bytes are the largest single.
PositiveInfinity:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $7F, $FF

;; The largest negative number, in double precision. The last four bytes are the single precision one.
NegativeInfinity:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF

;; The logarithm of e to base 2 in single precision. Nothing uses it: <ExpFunction> has its own copy.
BinaryLogOfE:
    .byte $3B, $AA, $38, $81

;; The coefficients that give 2 to a power from 0 to 1, laid out as <LogNumerator>.
;;
;; <EncodeProgram> and <DecodeProgram> also use the 11 bytes after the first as a key.
ExpCoefficients:
    .byte 7
    .byte $7C, $88, $59, $74            ; 0.00020745577
    .byte $E0, $97, $26, $77            ; 0.0012710057
    .byte $C4, $1D, $1E, $7A            ; 0.0096506514
    .byte $5E, $50, $63, $7C            ; 0.055496566
    .byte $1A, $FE, $75, $7E            ; 0.24022713
    .byte $18, $72, $31, $80            ; 0.69314718
    .byte $00, $00, $00, $81            ; 1

;; The coefficients that give the sine of an angle in turns, laid out as <LogNumerator>. <EvaluateOddPolynomial> applies
;; them to the square of the angle and multiplies by the angle.
SinCoefficients:
    .byte 5
    .byte $FB, $D7, $1E, $86            ; 39.710918
    .byte $65, $26, $99, $87            ; -76.574989
    .byte $58, $34, $23, $87            ; 81.602234
    .byte $E1, $5D, $A5, $86            ; -41.341679
    .byte $DB, $0F, $49, $83            ; 6.2831855, twice pi

;; The square root of 3 and -1, as coefficients laid out as <LogNumerator>. `ATN` brings a large number nearer to zero
;; with (x * root 3 - 1) / (x + root 3), which takes 30 degrees off the angle.
AtnShift:
    .byte 2
    .byte $D7, $B3, $5D, $81            ; 1.7320508
    .byte $00, $00, $80, $81            ; -1

;; The coefficients that give the arctangent of a small number, used as <SinCoefficients> are.
AtnCoefficients:
    .byte 4
    .byte $62, $35, $83, $7E            ; -0.12813333
    .byte $50, $24, $4C, $7E            ; 0.19935727
    .byte $79, $A9, $AA, $7F            ; -0.33332422
    .byte $00, $00, $00, $81            ; 1

;; 1 divided by twice pi, in double precision: it turns radians into turns.
InverseTwoPi:
    .byte $0B, $44, $4E, $6E, $83, $F9, $22, $7E

;; The multiplier of the random number generator, 214013, in three bytes. <AdvanceRandom> multiplies the last
;; number by it, adds <RandomIncrement> and keeps the low 24 bits. <RandomMultiplierHigh> is the third byte.
RandomMultiplier:
    .byte $FD, $43

;; The high byte of <RandomMultiplier>.
RandomMultiplierHigh:
    .byte $03

;; The increment of the random number generator, 2531011, in three bytes, low byte first.
RandomIncrement:
    .byte $C3

;; The middle byte of <RandomIncrement>. C1.00 takes it for the high byte by mistake.
RandomIncrementMiddle:
    .byte $9E

;; The high byte of <RandomIncrement>. The later versions add this one.
RandomIncrementHigh:
    .byte $26

;; The number 1 in three bytes. Nothing uses it.
FirstRandomSeed:
    .byte $01, $00, $00

;; The digits for `HEX$` and `OCT$`.
HexDigits:
    .byte "0123456789ABCDEF"

.if VERSION >= 2
;; Raises e to the power in the accumulator, in single precision (the `EXP` function).
;;
;; e to the power x is 2 to the power y, where y is x times the logarithm of e to base 2. The whole part of y becomes an
;; exponent and <ExpCoefficients> gives 2 to the power of the rest, which is from 0 to 1. A power that is too large
;; gives the Overflow message and the largest number, and one that is too small gives zero.
;;
;; In: Fac = x, in single precision
;; Out: Fac = the result
.proc ExpFunction
    mov dx, $AA3B
    mov bx, $8138                       ; 1.442695, the logarithm of e to base 2
    call MultiplyBxDx
    mov al, [Fac]
    cmp al, $88
    jae OutOfRange                      ; y is 128 or more, or -128 or less
    cmp al, $68
    jb ReturnOne                        ; y is below 2 to the power -25: the result is 1
    push word [AccumulatorLow]          ; keep y
    push word [AccumulatorHigh]

    ; The whole part of y, rounded down, gives the exponent byte of the power of two.
    call FloorToInteger
    mov ah, dl
    add ah, $81
    je DropY                            ; y is 127 or more
    push ax
    test byte [ResultSign], $80         ; sign = set if y is negative
    call NegateIfMinus
    xor ah, ah
    call NormalizeSingle                ; the accumulator = the whole part
    pop ax
    pop bx
    pop dx
    push ax

    ; Two to the power of the fraction, times two to the whole part.
    call SubtractFromBxDx
    mov bx, ExpCoefficients-ROM_BASE
    call EvaluatePolynomial
    pop bx                              ; BH = the exponent
    xor dx, dx
    mov bl, dl
    jmp MultiplyBxDx

    ;; Also: EXP100 (GWBAS)
    DropY:
    add sp, 4

    ;; Also: EXP110 (GWBAS)
    OutOfRange:
    and byte [AccumulatorHigh], $80
    je Overflow
    jmp SetZero

    ;; Also: EXP115 (GWBAS)
    Overflow:
    xor ah, ah
    mov [ResultSign], ah                ; the largest positive number
    jmp OverflowResult

    ;; Also: EXP200 (GWBAS)
    ReturnOne:
    mov di, AccumulatorLow
    nop
    xor ax, ax
    cld
    stosw
    mov word [di], $8100
    ret
.endproc

;; Tests the type of the value in the accumulator as <TestType> does, but refuses a string.
;;
;; Out: sign = set for an integer, carry = clear for a double, AL = <ValueType> - 3
;; Errors: Type mismatch for a string
;; Keeps: BX, CX, DX
.proc CheckNumeric
    call TestType
    jne Return
    jmp TypeMismatchError
    Return:
    ret
.endproc
.else
;; Raises e to the power in the accumulator, in single precision (the `EXP` function).
;;
;; e to the power x is 2 to the power y, where y is x times the logarithm of e to base 2. The whole part of y becomes an
;; exponent and <ExpCoefficients> gives 2 to the power of the rest, which is from 0 to 1. For a negative y this version
;; divides 1 by the result for -y; the later ones round y down instead. A power that is too large gives the Overflow
;; message and the largest number, and one that is too small gives zero.
;;
;; In: Fac = x, in single precision
;; Out: Fac = the result
.proc ExpFunction
    mov dx, $AA3B
    mov bx, $8138                       ; 1.442695, the logarithm of e to base 2
    call MultiplyBxDx
    mov al, [Fac]
    cmp al, $88
    jb InRange
    and byte [AccumulatorHigh], $80     ; 128 or more overflows, -128 or less gives zero
    je Overflow
    jmp SetZero
    InRange:
    cmp al, $68
    jb ReturnOne                        ; y is below 2 to the power -25: the result is 1
    mov al, [AccumulatorHigh]
    or al, al
    jns SplitY
    and al, $7F                         ; make y positive
    mov [AccumulatorHigh], al
    mov bx, Reciprocal-ROM_BASE         ; and return through <ExpFunction::Reciprocal>
    push bx

    ; The whole part of y gives the exponent byte of the power of two.
    SplitY:
    push word [AccumulatorLow]          ; keep y
    push word [AccumulatorHigh]
    call FloorToInteger
    mov ah, dl
    add ah, $81
    je DropY                            ; y is 127 or more
    push ax
    xor ah, ah
    call NormalizeSingle                ; the accumulator = the whole part
    pop ax
    pop bx
    pop dx
    push ax

    ; Two to the power of the fraction, times two to the whole part.
    call SubtractFromBxDx
    mov bx, ExpCoefficients-ROM_BASE
    call EvaluatePolynomial
    pop bx                              ; BH = the exponent
    xor dx, dx
    mov bl, dl
    jmp MultiplyBxDx
    DropY:
    add sp, 4
    Overflow:
    xor ah, ah
    mov [ResultSign], ah                ; the largest positive number
    jmp OverflowResult

    ; 1 divided by the accumulator.
    Reciprocal:
    mov dx, 0
    mov bx, $8100
    jmp DivideBxDx
    ReturnOne:
    mov di, AccumulatorLow
    xor ax, ax
    ; Falls into <StoreOne>.
.endproc
.endif

;; Stores the single precision number 1, for <ExpFunction>.
;;
;; Only C1.00 comes here, from the end of <ExpFunction>. In the later versions these are bytes that nothing uses.
;;
;; In: DI = <AccumulatorLow>, AX = 0
.proc StoreOne
    cld
    stosw
    mov word [di], $8100
    ret
.endproc

;; Steps BX to the next character of a number's text, as <GetNextCharacter> does.
;;
;; In: BX = the text pointer
;; Out: AL = the character, BX = its address, carry = set for a digit, zero = set at the end
.proc GetNextNumberCharacter
    jmp GetNextCharacter
.endproc

;; Subtracts the double precision argument from the accumulator, for the - operator.
;;
;; <SubtractFromArgument> takes the accumulator from the argument, so both change their sign first.
;;
;; In: Fac, ArgumentLow = the numbers
;; Out: Fac = the accumulator less the argument
.proc SubtractDouble
    int $B9                             ; a hook for Disk and Advanced BASIC
    xor byte [AccumulatorHigh], $80
    xor byte [ArgumentHigh], $80
    jmp SubtractFromArgument
.endproc

;; Adds the single precision number in CX and DX to the accumulator, for the + operator.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the sum
;; Also: FADD (GWBAS)
.proc AddSingle
    int $BA                             ; a hook for Disk and Advanced BASIC
    xchg bx, cx
    jmp AddBxDx
.endproc

;; Subtracts the single precision accumulator from the number in CX and DX, for the - operator.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the difference
.proc SubtractSingle
    int $BB                             ; a hook for Disk and Advanced BASIC
    xchg bx, cx
    jmp SubtractFromBxDx
.endproc

;; Divides the double precision accumulator by the argument, for the / operator.
;;
;; In: Fac, ArgumentLow = the numbers
;; Out: Fac = the quotient
.proc DivideDoubleOperands
    int $BC                             ; a hook for Disk and Advanced BASIC
    call SwapArgument                   ; <DivideArgument> divides the argument
    jmp DivideArgument
.endproc

;; Divides the single precision number in CX and DX by the accumulator, for the / operator (<SingleOperators>).
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the quotient
.proc DivideSingle
    xchg bx, cx
    jmp DivideBxDx
.endproc

;; Converts the integer in BX to single precision, in the accumulator.
;;
;; In: BX = the integer
;; Out: Fac = the number, ValueType = 4
;; Also: CONSIH (GWBAS)
.proc SingleFromBx
    int $BD                             ; a hook for Disk and Advanced BASIC
    mov [AccumulatorLow], bx
    jmp IntegerToSingle
.endproc

;; Converts the signed byte in AL to single precision, in the accumulator. Nothing in this ROM calls it.
;;
;; In: AL = the number
;; Out: Fac = the number, ValueType = 4
;; Also: FLOAT (GWBAS)
.proc ByteToSingle
    int $BE                             ; a hook for Disk and Advanced BASIC
    push dx
    cbw
    mov dx, ax
    call FloatInteger
    pop dx
    ret
.endproc

;; Multiplies the single precision accumulator by the number in CX and DX, for the * operator.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the product
;; Also: FMULT (GWBAS)
.proc MultiplySingle
    int $BF                             ; a hook for Disk and Advanced BASIC
    xchg bx, cx
    jmp MultiplyBxDx
.endproc

;; Raises the single precision number in CX and DX to the power in the accumulator. Nothing in this ROM calls it.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: Fac = the result
;; Also: FPWR (GWBAS)
.proc RaiseSingle
    int $C0                             ; a hook for Disk and Advanced BASIC
    xchg bx, cx
    jmp PowerOfSingle
.endproc

;; Subtracts the integer BX from DX, for the - operator. The answer is single precision if it does not fit an integer.
;;
;; In: DX = the first operand, BX = the second
;; Out: AccumulatorLow, Fac = the difference, ValueType = its type
;; Errors: Overflow for -32768 taken from a number that is not negative
;; Also: ISUB (GWBAS)
.proc SubtractIntegers
    cmp bx, $8000
    jne Negate

    ; -32768 has no negative. Work out -(-32768 - DX) in single precision, and make it an integer again. The answer is
    ; one only when DX is negative: otherwise <CintFunction> stops with an Overflow error.
    int $C1                             ; a hook for Disk and Advanced BASIC
    call FloatInteger
    xor dx, dx
    mov bx, $9080
    call SubtractFromBxDx
    call NegateFloat
    jmp CintFunction

    ;; Also: IS10 (GWBAS)
    Negate:
    neg bx
    ; Falls into <AddIntegers>.
.endproc

;; Adds the integers BX and DX, for the + operator. The answer is single precision if it does not fit an integer.
;;
;; In: DX = the first operand, BX = the second
;; Out: AccumulatorLow, Fac = the sum, ValueType = its type
;; Also: IADD (GWBAS)
.proc AddIntegers
    push bx                             ; in case it must be done again
    add bx, dx
    jo AddAsSingles
    pop ax
    jmp StoreInteger

    ;; Also: IAD10 (GWBAS)
    AddAsSingles:
    int $C2                             ; a hook for Disk and Advanced BASIC
    call FloatInteger                   ; the first operand
    pop dx
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call FloatInteger                   ; the second
    pop bx
    pop dx
    jmp AddBxDx
.endproc

;; Multiplies the integers DX and BX, for the * operator. The answer is single precision if it does not fit an integer.
;;
;; In: DX = the first operand, BX = the second
;; Out: AccumulatorLow, Fac = the product, ValueType = its type
;; Also: IMULT (GWBAS)
.proc MultiplyIntegers
    mov ax, bx
    push dx
    imul dx
    pop dx                              ; DX = the first operand
    jb MultiplyAsSingles                ; carry: the product needs more than 16 bits
    mov bx, ax
    jmp StoreInteger

    ;; Also: IM10 (GWBAS)
    MultiplyAsSingles:
    int $C3                             ; a hook for Disk and Advanced BASIC
    push bx
    call FloatInteger                   ; the first operand
    pop dx
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    call FloatInteger                   ; the second
    pop bx
    pop dx
    jmp MultiplyBxDx
.endproc

;; Divides the integer DX by BX and drops the fraction, for the \ operator.
;;
;; A zero divisor gives the Division by zero message and the largest positive number in single precision.
;; -32768 \ -1 does not fit an integer, and the 8088's divide error interrupt follows.
;;
;; In: DX = the dividend, BX = the divisor
;; Out: AccumulatorLow, Fac = the quotient, ValueType = 2, or 4 after a division by zero
;; Also: IDIV (GWBAS)
.proc DivideToInteger
    or bx, bx
    jne Divide
    mov [ResultSign], dh                ; no use: BH is zero, and <SetInfinity> then takes the positive number
    mov byte [ValueType], 4
    jmp DivisionByZeroResult

    ; Extend both numbers to 32 bits: the dividend is DX and AX, the divisor is in the accumulator. The divisor's high
    ; word is not used.

    ;; Also: IDIV10 (GWBAS)
    Divide:
    mov [AccumulatorLow], bx
    mov ax, 0
    mov [AccumulatorHigh], ax
    xchg ax, dx
    or ax, ax
    jns ExtendDivisor
    mov dx, $FFFF

    ;; Also: IDV20 (GWBAS)
    ExtendDivisor:
    or bx, bx
    jns DivideWords
    mov word [AccumulatorHigh], $FFFF

    ;; Also: IDV30 (GWBAS)
    DivideWords:
    idiv word [AccumulatorLow]
    mov bx, ax
    jmp StoreInteger
.endproc

;; Loads the single precision accumulator from CX and DX.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Keeps: AX, BX, CX, DX
;; Also: MOVFR (GWBAS)
.proc LoadCxDx
    xchg bx, cx
    call LoadBxDx
    xchg bx, cx
    ret
.endproc

;; Loads the single precision accumulator from the four bytes at BX. Nothing in this ROM calls it.
;;
;; In: BX = the number's address
;; Out: BX = the address after the number
;; Keeps: AX, DX
;; Also: MOVFM (GWBAS)
.proc LoadSingle
    push bx
    call LoadSingleWords
    pop bx
    add bx, 4
    ret
.endproc

;; Loads CX and DX from the single precision accumulator.
;;
;; Out: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Keeps: AX, BX
;; Also: MOVRF (GWBAS)
.proc GetCxDx
    mov dx, [AccumulatorLow]
    mov cx, [AccumulatorHigh]
    ret
.endproc

;; Stores the single precision accumulator in the four bytes at BX.
;;
;; In: BX = where to store it
;; Out: BX = the address after it
;; Keeps: AX, DX, flags
;; Also: MOVMF (GWBAS)
.proc StoreSingle
    pushf
    push bx
    call StoreSingleWords
    pop bx
    add bx, 4
    popf
    ret
.endproc

;; Writes the number in the accumulator in octal, for `OCT$`.
;;
;; In: Fac = the number, from -32768 to 65535
;; Out: BX = the text, which ends with a zero byte
;; Also: FOUTO (GWBAS)
.proc FormatOctal
    call ConvertToAddress               ; BX = the number as 16 bits
    mov [AccumulatorLow], bx
    jmp WriteOctal
.endproc

;; Writes the number in the accumulator in hexadecimal, for `HEX$`.
;;
;; In: Fac = the number, from -32768 to 65535
;; Out: BX = the text, which ends with a zero byte
;; Also: FOUTH (GWBAS)
.proc FormatHex
    call ConvertToAddress               ; BX = the number as 16 bits
    mov [AccumulatorLow], bx
    jmp WriteHex
.endproc

;; Adds the single precision number at BX to the accumulator.
;;
;; In: BX = the number's address
;; Out: Fac = the sum
;; Also: FADDS (GWBAS)
.proc AddSingleAt
    int $C4                             ; a hook for Disk and Advanced BASIC
    mov dx, [bx]
    mov bx, [bx+$0002]
    jmp AddBxDx
.endproc

;; Pushes the single precision accumulator. POP CX and POP DX then take it back as <GetCxDx> gives it.
;;
;; Out: SP = at the number, the word with the exponent on top
;; Keeps: AX, BX, CX, DX, flags
;; Also: PUSHF (GWBAS)
.proc PushSingle
    pop si                              ; the return address
    push word [AccumulatorLow]
    push word [AccumulatorHigh]
    jmp si
.endproc

;; Compares the single precision accumulator with the number in CX and DX.
;;
;; In: CX = the high mantissa byte and the exponent, DX = the low mantissa word
;; Out: AL = 1, 0 or $FF as the accumulator is larger, equal or smaller, zero = set if equal, carry = set if smaller
;; Keeps: BX, CX, DX
;; Also: FCOMP (GWBAS)
.proc CompareSingle
    int $C5                             ; a hook for Disk and Advanced BASIC
    xchg bx, cx
    call CompareBxDx
    xchg bx, cx
    ret
.endproc

;; Checks that the accumulator holds a string.
;;
;; Errors: Type mismatch if it is a number
;; Keeps: BX, CX, DX
;; Also: CHKSTR (GWBAS), FRCSTR (GWBAS)
.proc CheckString
    call TestType
    je Return
    jmp TypeMismatchError

    ;; Also: CH10 (GWBAS)
    Return:
    ret
.endproc

;; Converts the unsigned number in BX to single precision, in the accumulator.
;;
;; In: BX = the number, 0 to 65535
;; Out: Fac = the number, ValueType = 4
;; Also: INEG2 (GWBAS)
.proc UnsignedToSingle
    xchg bx, dx
    call SetSingle
    xor al, al
    ; Falls into <SignedToSingle>.
.endproc

;; Converts the signed 24-bit number in AL and DX to single precision, in the accumulator.
;;
;; In: AL = the number's high byte, DX = its low word
;; Out: Fac = the number
;; Also: INEGAD (GWBAS)
.proc SignedToSingle
    mov ch, $98                         ; the exponent of a whole number of 24 bits
    int $C6                             ; a hook for Disk and Advanced BASIC
    mov bx, Fac
    mov cl, al
    mov [bx], ch
    mov ch, 0                           ; no bits below the mantissa
    inc bx
    mov [bx], ch                        ; <ResultSign> = positive
    rcl al, 1                           ; carry = the number's sign
    int $C7                             ; a hook for Disk and Advanced BASIC
    ; Falls into <NegateAndNormalize>.
.endproc

;; Makes a mantissa positive if it is negative, then normalizes and rounds it into the single precision accumulator.
;;
;; In: carry = set for a negative mantissa, CL = its high byte, DX = its low word, CH = the bits below, Fac = its
;;     exponent, ResultSign = the number's sign
;; Out: Fac = the number
;; Also: FADFLT (GWBAS)
.proc NegateAndNormalize
    jae Normalize
    call NegateMantissa

    ;; Also: FL10 (GWBAS)
    Normalize:
    mov ah, ch
    mov bl, cl
    jmp NormalizeSingle
.endproc

;; Returns the next random number for `RND` without an argument.
;;
;; In: BX = the text pointer, at the token of `RND`
;; Out: Fac = the number, ValueType = 4, BX = the address of the character after the token
;; Also: RNDMON (GWBAS)
.proc RandomWithoutArgument
    call GetNextNumberCharacter
    ; Falls into <NextRandomNumber>.
.endproc

;; Returns the next random number, as `RND(1)` does.
;;
;; Out: Fac = the number, ValueType = 4
;; Keeps: BX
;; Also: RNDMN2 (GWBAS)
.proc NextRandomNumber
    push bx
    xor bx, bx
    mov [AccumulatorLow], bx
    mov bh, $81
    mov [AccumulatorHigh], bx           ; the accumulator = 1
    mov byte [ValueType], 4
    call RndFunction
    pop bx
    mov byte [ValueType], 4
    ret
.endproc

;; Multiplies CX by DX, unsigned, for the size of an array or the place of an element.
;;
;; In: CX, DX = the numbers
;; Out: DX = the product
;; Errors: Subscript out of range if the product is over 65535
;; Keeps: BX, CX
;; Also: UMULT (GWBAS)
.proc MultiplyUnsigned
    mov ax, cx
    mul dx
    xchg ax, dx
    jae Return
    jmp SubscriptOutOfRangeError

    ;; Also: UM10 (GWBAS)
    Return:
    ret
.endproc

;; Loads the accumulator from <ArgumentLow>, by <ValueType>. Nothing in this ROM calls it.
;;
;; Out: BX = the address after the copy, DX = the address after the original
;; Also: VMOVFA (GWBAS)
.proc LoadFromArgument
    mov bx, ArgumentLow
    ; Falls into <LoadNumber>.
.endproc

;; Loads the accumulator from the value at BX, by <ValueType>. It copies as many bytes as the type's number.
;;
;; In: BX = the value's address
;; Out: BX = the address after the copy in the accumulator, DX = the address after the value
;; Also: VMOVFM (GWBAS)
.proc LoadNumber
    mov dx, CopyNumberToDx-ROM_BASE
    jmp CopyWithAccumulator
.endproc

;; Stores the accumulator in <ArgumentLow>, by <ValueType>.
;;
;; Also: VMOVAF (GWBAS)
.proc StoreInArgument
    mov bx, ArgumentLow
    ; Falls into <StoreNumberAt>.
.endproc

;; Stores the accumulator at BX, by <ValueType>.
;;
;; In: BX = where to store it
;; Out: BX = the address after it
;; Also: VMOVMF (GWBAS)
.proc StoreNumberAt
    mov dx, CopyNumber-ROM_BASE
    ; Falls into <CopyWithAccumulator>.
.endproc

;; Runs the copying routine in DX with DX = the first byte of the accumulator for the value's type.
;;
;; In: DX = the offset of <CopyNumberToDx> or <CopyNumber>, BX = the other address
;; Also: VMVVFM (GWBAS), VDFACS (GWBAS)
.proc CopyWithAccumulator
    push dx                             ; RET goes there
    mov dx, AccumulatorLow
    call TestType
    jb Return
    mov dx, AccumulatorDoubleLow

    ;; Also: VD15 (GWBAS)
    Return:
    ret
.endproc

;; Copies CH bytes from DX to BX.
;;
;; In: CH = the number of bytes, DX = the source, BX = the destination
;; Out: DX, BX = the addresses after them, CX = 0
;; Also: MOVE1 (GWBAS)
.proc CopyFewBytes
    mov cl, ch
    xor ch, ch
    jmps CopyBytesToBx
.endproc

;; Copies a value from BX to DX, by <ValueType>.
;;
;; In: BX = the source, DX = the destination
;; Out: DX = the address after the source, BX = the one after the destination, CX = 0
;; Also: MOVVFM (GWBAS)
.proc CopyNumberToDx
    xchg bx, dx
    ; Falls into <CopyNumber>.
.endproc

;; Copies a value from DX to BX, by <ValueType>, whose number is also the value's length in bytes.
;;
;; In: DX = the source, BX = the destination
;; Out: DX, BX = the addresses after them, CX = 0
;; Also: VMOVE (GWBAS)
.proc CopyNumber
    mov al, [ValueType]
    cbw
    mov cx, ax
    ; Falls into <CopyBytesToBx>.
.endproc

;; Copies CX bytes from DX to BX, the first byte first.
;;
;; In: CX = the number of bytes, DX = the source, BX = the destination
;; Out: DX, BX = the addresses after them, CX = 0
;; Keeps: AX
;; Also: F4VM10 (GWBAS)
.proc CopyBytesToBx
    cld
    mov si, dx
    mov di, bx
    rep
    movsb
    mov dx, si
    mov bx, di
    ret
.endproc

;; Moves a block up in memory, as <CopyBlockUp> does, after a check that it leaves room for the stack.
;;
;; In: BX = where the block's last byte goes, DX = the address of its first byte, CX = the address of its last
;; Out: BX = the address of the first byte, CX = where that byte went
;; Errors: Out of memory
;; Also: BLTU (GWBAS)
.proc MoveBlockUp
    call CheckMemoryRoom
    ; Falls into <CopyBlockUp>.
.endproc

;; Copies a block to a higher address, the last byte first, so that the two places may overlap.
;;
;; In: BX = where the block's last byte goes, DX = the address of its first byte, CX = the address of its last
;; Out: BX = the address of the first byte, CX = where that byte went
;; Keeps: AX, DX
;; Also: BLTUC (GWBAS)
.proc CopyBlockUp
    mov si, cx
    mov di, bx
    std
    sub cx, dx
    inc cx                              ; CX = the number of bytes
    rep
    movsb
    mov bx, dx
    mov cx, di
    inc cx
    cld
    ret
.endproc

;; Subtracts 1 from CX and leaves the flags alone.
;;
;; Out: CX = CX - 1
;; Keeps: AX, BX, DX, flags
;; Also: DCXBRT (GWBAS)
.proc DecrementCx
    pushf
    dec cx
    popf
    ret
.endproc

;; Finds the sign of the number in the accumulator.
;;
;; Out: AL = 1, 0 or $FF as it is positive, zero or negative, zero and sign = as AL
;; Errors: Type mismatch for a string
;; Keeps: BX, CX, DX
;; Also: VSIGN (GWBAS)
.proc GetSign
    call TestType
    jne Numeric
    jmp TypeMismatchError
    Numeric:
    int $C8                             ; a hook for Disk and Advanced BASIC
    js TestInteger
    jmp GetNumberSign

    ;; Also: ISI10 (GWBAS)
    TestInteger:
    mov ax, [AccumulatorLow]
    or ax, ax
    je Return

    ; MOV leaves the sign flag as the test set it.

    ;; Also: ISI15 (GWBAS)
    ReturnSign:
    mov al, 1
    jns Return
    mov al, $FF

    ;; Also: ISIGN1 (GWBAS)
    Return:
    ret
.endproc

;; Finds the sign of the integer in BX.
;;
;; In: BX = the integer
;; Out: AL = 1, 0 or $FF as it is positive, zero or negative, zero and sign = as AL
;; Keeps: BX, CX, DX
;; Also: ISIGN (GWBAS)
.proc GetIntegerSign
    xor ax, ax
    or bx, bx
    jne GetSign::ReturnSign
    ret
.endproc

;; Pops BX and returns: many routines end here, with the text pointer on the stack.
;;
;; In: SP = at the value for BX
;; Out: BX = that value
;; Keeps: AX, CX, DX, flags
;; Also: POPHRT (GWBAS)
.proc PopBxAndReturn
    pop bx
    ret
.endproc

;; Stores the signed byte in AL as an integer in the accumulator.
;;
;; In: AL = the number
;; Out: AccumulatorLow, BX, AX = the number, ValueType = 2
;; Keeps: CX, DX, flags
;; Also: CONIA (GWBAS)
.proc ByteToInteger
    cbw
    mov bx, ax
    ; Falls into <StoreInteger>.
.endproc

;; Stores the integer in BX in the accumulator.
;;
;; In: BX = the integer
;; Out: AccumulatorLow = the integer, ValueType = 2
;; Keeps: AX, BX, CX, DX, flags
;; Also: MAKINT (GWBAS)
.proc StoreInteger
    mov byte [ValueType], 2
    mov [AccumulatorLow], bx
    ret
.endproc

;; Sets <ValueType> to single precision.
;;
;; Out: ValueType = 4
;; Keeps: AX, BX, CX, DX, flags
;; Also: VALSNG (GWBAS)
.proc SetSingle
    mov byte [ValueType], 4
    ret
.endproc

;; Returns 1, 0 or -1 for a positive number, zero or a negative number (the `SGN` function).
;;
;; Out: AccumulatorLow = the integer, ValueType = 2
;; Errors: Type mismatch for a string
;; Also: SGN (GWBAS)
.proc SgnFunction
    call GetSign
    jmp ByteToInteger
.endproc

;; Divides the single precision number on the stack by the accumulator. <DivideIntegers> jumps here.
;;
;; In: SP = at the dividend, as <PushSingle> leaves it, Fac = the divisor
;; Out: Fac = the quotient
;; Also: FDIVT (GWBAS)
.proc DividePushedSingle
    int $C9                             ; a hook for Disk and Advanced BASIC
    pop bx
    pop dx
    jmp DivideBxDx
.endproc

;; Raises the single precision number on the stack to the power in the accumulator, for the ^ operator.
;;
;; In: SP = at the number, as <PushSingle> leaves it, Fac = the power, of any numeric type
;; Out: Fac = the result, ValueType = 4
;; Also: FPWRQ (GWBAS)
.proc RaiseToPower
    call CsngFunction

    ;; Also: FPWRT (GWBAS)
    PowerIsSingle:
    pop bx
    pop dx
    jmp PowerOfSingle
.endproc

;; Copies four bytes from DX to BX.
;;
;; In: DX = the source, BX = the destination
;; Out: DX, BX = the addresses after them, CX = 0
;; Keeps: AX
;; Also: MOVE (GWBAS)
.proc CopyFourBytes
    mov cx, 4
    jmp CopyBytesToBx
.endproc

;; Loads DX and CX from the four bytes at BX.
;;
;; In: BX = the address of two words
;; Out: DX = the first word, CX = the second, BX = the address after them
;; Keeps: AX, flags
;; Also: MOVRM (GWBAS)
.proc LoadFourBytes
    pushf
    mov dl, [bx]
    inc bx
    popf
    ; Falls into <LoadThreeBytes>.
.endproc

;; Loads DH and CX from the three bytes at BX.
;;
;; In: BX = the address of a byte and a word
;; Out: DH = the byte, CX = the word, BX = the address after them
;; Keeps: AX, DL, flags
;; Also: GETBCD (GWBAS)
.proc LoadThreeBytes
    pushf
    mov dh, [bx]
    inc bx
    mov cx, [bx]
    inc bx
    popf
    ; Falls into <IncrementBx>.
.endproc

;; Adds 1 to BX and leaves the flags alone.
;;
;; Out: BX = BX + 1
;; Keeps: AX, CX, DX, flags
;; Also: INXHRT (GWBAS)
.proc IncrementBx
    pushf
    inc bx
    popf
    ret
.endproc

;; Prints " in " and the line number in BX, as in "Break in 100".
;;
;; In: BX = the line number
;; Also: INPRT (GWBAS)
.proc PrintInLineNumber
    push bx
    mov bx, InText-ROM_BASE
    call PrintText
    pop bx
    ; Falls into <PrintInteger>.
.endproc

;; Prints the number in BX in decimal, without a space before it.
;;
;; In: BX = the number, 0 to 65535
;; Also: LINPRT (GWBAS)
.proc PrintInteger
    mov cx, PrintTextAfter-ROM_BASE
    push cx                             ; it prints the text at BX + 1: the space for the sign is left out
    call StoreInteger
    xor al, al                          ; no `PRINT USING` format
    int $CA                             ; a hook for Disk and Advanced BASIC
    ; Falls into <StartNumberText>.
.endproc

;; Starts the text of a positive number with a space and a zero, and writes the number after the space.
;;
;; In: AccumulatorLow, Fac = the number, AL = the format flags, or 0 for `PRINT`
;; Out: BX = the text
;; Also: FOUINI (GWBAS)
.proc StartNumberText
    mov [Work3], al
    mov bx, NumberBuffer+1              ; the second byte of the buffer for a number's text
    mov byte [bx], $20                  ; the place of the sign
    or al, [bx]
    inc bx
    mov byte [bx], $30                  ; a first zero, as PutSign writes; the digits overwrite it
    jmp FormatMagnitude
.endproc

;; Finds the sign of a number in the accumulator that is not zero. Nothing in this ROM calls it.
;;
;; Out: AL = 1 or $FF as the number is positive or negative, sign and carry = set if negative
;; Keeps: BX, CX, DX
;; Also: SIGNC (GWBAS)
.proc GetHighByteSign
    int $CB                             ; a hook for Disk and Advanced BASIC
    mov al, [AccumulatorHigh]
    jmps SignOfByte
.endproc

;; Compares the double precision numbers in the accumulator and the argument, for the relational operators.
;;
;; Out: AL = 1, 0 or $FF as the accumulator is smaller, equal or larger, zero = set if equal
;; Also: DCOMP (GWBAS)
.proc CompareDouble
    int $CC                             ; a hook for Disk and Advanced BASIC
    call CompareArgument                ; AL = 1 if the accumulator is larger
    je SignOfCarry::Return
    not al                              ; the other way round
    ; Falls into <SignOfByte>.
.endproc

;; Turns bit 7 of AL into a sign.
;;
;; In: AL = a number
;; Out: AL = $FF if bit 7 is set, otherwise 1, sign and carry = set for $FF, zero = clear
;; Keeps: BX, CX, DX
;; Also: ICOMPS (GWBAS)
.proc SignOfByte
    shl al, 1
    ; Falls into <SignOfCarry>.
.endproc

;; Turns the carry flag into a sign.
;;
;; In: carry = set for negative
;; Out: AL = $FF if carry is set, otherwise 1, sign and carry = set for $FF, zero = clear
;; Keeps: BX, CX, DX
;; Also: SIGNS (GWBAS)
.proc SignOfCarry
    sbb al, al
    je CompareIntegers::ReturnOne

    ;; Also: SG15 (GWBAS)
    Return:
    ret
.endproc
