; retrocore: style=strict

;; Writing programs and memory images to the cassette and reading them, `MOTOR`, the exponents of a multiplication or
;; division, and `CALL`.

;; Takes back a character read from the file `CAS1:`, to be read again, and ends the item that `INPUT #` was reading.
;;
;; In: CL = the character, the stack = what <RestoreEnd> expects
.proc KeepCassetteCharacter
    mov [KeptCassetteCharacter], cl
    jmp RestoreEnd
.endproc

;; Writes a program or a memory image to the cassette, for `SAVE` and `BSAVE`: its header, then its bytes as one piece,
;; and a stretch of empty tape.
;;
;; A program comes from BASIC's data segment, and a memory image from <DefinedSegment>.
;;
;; In: BX = the offset of the first byte, SaveEnd = the offset past the last, MemoryTransfer = 0 for a program,
;;     TapeHeader = the mark, the name and the type
.proc WriteTapeImage
    mov byte [SavingAsText], 0
    push bx
    mov [TapeHeaderOffset], bx
    mov dx, [DefinedSegment]
    mov [TapeHeaderSegment], dx
    mov cx, [SaveEnd]
    sub cx, bx
    mov [TapeHeaderLength], cx
    push cx
    push dx
    call WriteCassetteHeader            ; write the header
    pop dx
    pop cx
    pop bx
    mov al, [MemoryTransfer]
    or al, al
    push es
    je Write                            ; a program: ES is right already
    mov es, dx
    Write:
    mov ah, 3                           ; write CX bytes from ES:BX to the cassette
    int $15
    pop es
    ; Falls into <RunTapeOn>.
.endproc

;; Runs the cassette for a second or so, to leave empty tape after a file, and stops it.
.proc RunTapeOn
    call StartTapeMotor
    mov dx, 5
    mov cx, 0                           ; 65536 times the first time too
    Wait:
    dec cx
    jne Wait
    dec dx
    jne Wait
    call StopTapeMotor
    ret
.endproc

;; Reads the bytes of a program or memory image from the cassette, for `LOAD` and `BLOAD`, once its header has been
;; found. An error erases the program in memory, even for `BLOAD`.
;;
;; In: BX = where a program goes, or the offset that `BLOAD` gives, CassetteBuffer = the header,
;;     MemoryTransfer = what to read, the stack = AX with the flags in AH, then the return address
;; Out: VariablesStart = past a program; it returns through <PopFlagsAndReturn>, with the flags from the stack
;; Errors: Out of memory for a program that is too long, Device Timeout when there are no data, Device I/O Error
.proc ReadTapeImage
    mov si, CassetteBuffer
    mov cx, [si+$000A]                  ; the length
    mov al, [MemoryTransfer]
    or al, al
    pushf                               ; zero = set for a program
    push cx
    jne ChooseOffset
    push ax
    push bx
    push cx
    push si
    add bx, cx                          ; the program's end must be below the strings
    call CheckLoadRoom
    pop si
    pop cx
    pop bx
    pop ax

    ; BLOAD without an offset uses the offset and segment in the header, and with one, the segment of DEF SEG.
    ChooseOffset:
    cmp al, 1
    jne ChooseSegment
    mov bx, [si+$000E]                  ; the offset in the header
    ChooseSegment:
    push es
    or al, al
    je Read                             ; a program: ES is right already
    mov dx, [si+$000C]                  ; the segment in the header
    dec al
    je SetSegment
    mov dx, [DefinedSegment]
    SetSegment:
    mov es, dx

    Read:
    mov ah, 2                           ; read CX bytes from the cassette to ES:BX
    int $15
    pop es
    jb ReadError
    pop cx
    popf
    jne Return
    mov bx, [ProgramStart]
    add bx, cx
    inc bx
    mov [VariablesStart], bx
    Return:
    jmp PopFlagsAndReturn

    ReadError:
    push ax
    call ClearProgram                   ; erase the program, of which only a part may be there
    pop ax
    cmp ah, 4                           ; no data on the tape
    jne DeviceError
    mov dl, 24                          ; Device Timeout
    jmp ReportError
    DeviceError:
    jmp DeviceIoError
.endproc

;; Runs `MOTOR`: a number other than 0 starts the cassette's motor, 0 stops it, and no number changes it over.
;;
;; In: BX = the text
;; Out: BX = the text after the number
;; Errors: those of <EvaluateByte>
;; Also: MOTOR (GWBAS)
.proc MotorStatement
    dec bx
    call GetNextCharacter
    jne ReadNumber
    mov al, [TapeMotorOff]              ; stopped now, so nonzero, starts it
    jmps Choose
    ReadNumber:
    call EvaluateByte
    Choose:
    or al, al
    jne StartTapeMotor
    ; Falls into <StopTapeMotor>.
.endproc

;; Stops the cassette's motor.
;;
;; Keeps: BX, CX, DX
.proc StopTapeMotor
    mov al, 1
    jmps SetTapeMotor
.endproc

;; Starts the cassette's motor.
;;
;; Keeps: BX, CX, DX
.proc StartTapeMotor
    mov al, 0
    ; Falls into <SetTapeMotor>.
.endproc

;; Starts or stops the cassette's motor, and keeps what it did in <TapeMotorOff>.
;;
;; In: AL = 0 to start it, 1 to stop it
;; Keeps: BX, CX, DX
.proc SetTapeMotor
    mov [TapeMotorOff], al
    mov ah, al                          ; the BIOS has the same numbers for its functions
    int $15
    ret
.endproc

;; Goes on after `CHAIN` has loaded a program. That is a matter for Disk and Advanced BASIC, whose hook does not return
;; here: what follows in the ROM has nothing to do with it. Cassette BASIC never sets <Chaining>.
.proc FinishChainLoad
    int $DB                             ; a hook for Disk and Advanced BASIC
    ; Falls into <AddExponents>.
.endproc

;; Works out the exponent and sign of a product: the exponents of the FAC and of the other number added.
;;
;; In: BH = the other number's exponent, BL = its sign and high mantissa byte, <Fac> and <AccumulatorHigh> = the
;;     FAC's, as in <CombineExponents>
;; Out: Fac = the exponent, and the rest as in <CombineExponents>
.proc AddExponents
    stc                                 ; add
    jmps CombineExponents
.endproc

;; Works out the exponent and sign of a quotient: the FAC's exponent subtracted from the other number's.
;;
;; In: BH = the dividend's exponent, BL = its sign and high mantissa byte, <Fac> and <AccumulatorHigh> = the
;;     divisor's, as in <CombineExponents>
;; Out: Fac = the exponent, and the rest as in <CombineExponents>
.proc SubtractExponents
    clc                                 ; subtract
    ; Falls into <CombineExponents>.
.endproc

;; Adds or subtracts two exponents, works out the result's sign, and puts the leading 1 of both mantissas in place of
;; their signs.
;;
;; It returns to its caller only when the exponent fits. When it doesn't, it drops that return address and goes back to
;; the caller's caller, with 0 as the result if the number is too small, or through <OverflowResult> if it is too big.
;;
;; In: carry = set to add and clear to subtract the FAC's exponent, BH = the other number's exponent, BL = its sign
;;     and high mantissa byte, Fac = the FAC's exponent, AccumulatorHigh = the FAC's sign and high mantissa byte
;; Out: Fac = the exponent, ResultSign = the sign in bit 7, BL = the other number's high mantissa byte with its
;;     leading 1, BH = 0, AccumulatorHigh = the FAC's high mantissa byte with its leading 1
;; Also: SES00 (GWBAS)
.proc CombineExponents
    mov si, bx
    pushf
    mov cx, [AccumulatorHigh]           ; CL = the FAC's sign and high mantissa byte, CH = its exponent
    mov al, bl
    xor al, cl
    mov [ResultSign], al                ; bit 7 = the signs differ

    ; Work with 16 bits. An exponent has $80 added, so a sum has it twice and a difference not at all.
    mov al, bh
    xor ah, ah
    mov bl, ch
    xor bh, bh
    popf
    jae Subtract
    add ax, bx
    sub ax, $0101                       ; take both off, and 1 more
    jmps CheckRange
    ;; Also: SES05 (GWBAS)
    Subtract:
    sub ax, bx
    ;; Also: SES07 (GWBAS)
    CheckRange:
    or ah, ah
    js Negative
    cmp ax, $80
    jb AddBias
    mov bx, si
    add sp, 2                           ; too big: drop the return address
    jmp OverflowResult
    ;; Also: SES10 (GWBAS)
    Negative:
    add ax, $80
    jns StoreExponent
    mov bx, si
    add sp, 2                           ; too small: drop the return address
    jmp SetZero
    ;; Also: SES20 (GWBAS)
    AddBias:
    add ax, $80
    ;; Also: SES30 (GWBAS)
    StoreExponent:
    mov [Fac], al
    mov bx, AccumulatorHigh
    or byte [bx], $80                   ; the leading 1
    mov bx, si
    xor bh, bh
    or bl, $80
    ret
.endproc

;; Runs `CALL variable[(variable,...)]`: calls a machine language routine in the segment that `DEF SEG` chose, at the
;; offset in the variable.
;;
;; The offset of each argument's value in BASIC's data segment is pushed in turn, so the last one is just above the
;; return address. The routine must take them off again, by returning with `retf n` for n bytes of arguments, and keep
;; the segment registers.
;;
;; In: BX = the text
;; Out: BX = the text after the arguments
;; Errors: Type mismatch for a string, Out of memory when the stack is nearly full, Syntax error
.proc CallStatement
    mov byte [SubscriptMode], $80       ; a parenthesis starts the arguments, not a subscript
    call FindVariable                   ; DX = the variable's value
    push bx
    mov bx, dx
    call LoadNumber
    call ConvertToAddress
    mov [WorkA], bx                     ; the routine's offset
    mov cl, $20                         ; room for 32 words
    call CheckStackRoom
    pop bx
    call CurrentCharacter
    je CallRoutine                      ; no arguments
    call CheckCharacter
    .byte '('
    NextArgument:
    call FindVariable
    push dx
    mov al, [bx]
    cmp al, ','
    jne EndArguments
    call GetNextCharacter
    jmps NextArgument
    EndArguments:
    call CheckCharacter
    .byte ')'

    ;; Calls the routine at <DefinedSegment> and <WorkA>, to return to <AfterRoutine>. BX = the text, which it keeps.
    ;; Also: CALLST (GWBAS)
    CallRoutine:
    mov [Work], bx
    push cs                             ; where the routine returns
    mov ax, AfterRoutine-ROM_BASE
    push ax
    push word [DefinedSegment]          ; where it is
    push word [WorkA]
    retf
.endproc

;; Goes on with the program when a routine that `CALL` ran returns.
;;
;; In: DS = BASIC's data segment, the stack = as it was before the arguments
;; Out: BX = the text after `CALL`
;; Also: CALLRT (GWBAS)
.proc AfterRoutine
    mov bx, [Work]
    ret
.endproc
