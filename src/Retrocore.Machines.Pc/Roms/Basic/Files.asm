; retrocore: style=strict

;; `WHILE` and `WEND`, `WRITE`, and the files: device and file names, the files' control blocks, and `OPEN` and `CLOSE`.
;; The devices' own code is reached through <CallDevice>.

;; Runs WHILE: finds the matching WEND, puts an entry for the loop on the stack and evaluates the condition.
;;
;; The entry is eight bytes. From its lowest address: a word with the WHILE token in both bytes, which <EvaluateWhile>
;; pushes, the text after the WEND, the text after the WHILE, and the WHILE's line. If the loop already has an entry,
;; because a `GOTO` left it, that entry goes first, with everything above it.
;;
;; In: BX = the text after WHILE
;; Errors: WHILE without WEND
.proc WhileStatement
    mov [LoopText], bx
    call FindWend                       ; BX = the matching WEND
    call GetNextCharacter
    xchg bx, dx                         ; DX = the text after it
    call FindWhileEntry                 ; is this loop on the stack already?

    ; Drop the return address to NextStatement, keeping zero. The loop's entry takes its place.
    lahf
    inc sp
    sahf
    lahf
    inc sp
    sahf
    jne NewEntry
    add bx, cx                          ; drop the old entry and all above it
    mov sp, bx
    mov [StatementStack], bx

    ;; Pushes the loop's entry and goes on to evaluate the condition.
    ;; Also: WNOTOL (GWBAS)
    NewEntry:
    mov bx, [CurrentLine]               ; the WHILE's line
    push bx
    mov bx, [LoopText]                  ; the text after WHILE
    push bx
    push dx                             ; the text after WEND
    jmps EvaluateWhile
.endproc

;; Runs WEND: evaluates the condition of its WHILE again, and loops or goes on past the WEND.
;;
;; In: zero = set at the end of the statement, BX = the text after WEND
;; Errors: Syntax error if anything follows, WEND without WHILE
;; Also: WEND (GWBAS)
.proc WendStatement
    je FindEntry
    jmp SyntaxError                     ; WEND takes no argument

    FindEntry:
    xchg bx, dx                         ; DX = the text after WEND
    call FindWhileEntry                 ; BX = the loop's entry, past its token
    jne WendWithoutWhileError
    mov sp, bx                          ; drop the token and whatever is above it
    mov [StatementStack], bx
    mov dx, [CurrentLine]
    mov [LoopEndLine], dx               ; keep the WEND's line
    inc bx                              ; skip the WEND text pointer
    inc bx
    mov dx, [bx]                        ; DX = the text after WHILE
    inc bx
    inc bx
    mov bx, [bx]
    mov [CurrentLine], bx               ; back on the WHILE's line, for errors
    xchg bx, dx
    ; Falls into <EvaluateWhile>.
.endproc

;; Evaluates the WHILE condition: true runs the body with the WHILE token pushed, false continues after the WEND.
;;
;; In: BX = the condition's text, SP = at the WHILE entry without its token
;; Also: FNWEND (GWBAS)
.proc EvaluateWhile
    call EvaluateExpression
    push bx
    call GetSign                        ; zero = set for false
    pop bx
    je EndLoop
    mov cx, TOKEN_WHILE                 ; complete the entry
    mov ch, cl
    push cx
    jmp NextStatement

    ;; Ends the loop: drops the WHILE entry and continues after the WEND, on its line.
    ;; Also: FLSWHL (GWBAS)
    EndLoop:
    mov bx, [LoopEndLine]               ; the WEND's line
    mov [CurrentLine], bx
    pop bx                              ; the text after WEND
    pop cx                              ; drop the text after WHILE
    pop cx                              ; and the line number
    jmp NextStatement
.endproc

;; Searches the stack for the WHILE entry whose WEND text pointer is DX, skipping FOR entries and other loops.
;;
;; The search starts above two return addresses, this routine's and the one to <NextStatement>. It stops at the first
;; entry that is not a FOR or a WHILE, such as a GOSUB.
;;
;; In: DX = the text after the WEND
;; Out: zero = set if found, BX = the address of the entry's WEND text pointer if found, CX = 6 if found, the bytes from
;;     there to the entry's end
;; Keeps: DX
;; Also: FNDWND (GWBAS)
.proc FindWhileEntry
    mov bx, 4                           ; past the return addresses
    add bx, sp

    ;; Looks at the entry at BX, skipping a FOR entry.
    ;; Also: FNDWN2 (GWBAS)
    CheckEntry:
    inc bx                              ; the token is in both bytes of its word
    mov al, [bx]
    inc bx
    mov cx, TOKEN_FOR
    cmp al, cl
    jne CheckWhile

    ; The rest of a FOR entry, 18 bytes. C1.00 steps over only 16, a mistake: it takes the entry's last word for the
    ; next entry's token, so it does not find a WHILE entry beyond a FOR entry.
.if VERSION >= 2
    mov cx, $12
.else
    mov cx, $10
.endif
    add bx, cx
    jmps CheckEntry

    ;; Checks a WHILE entry's WEND text pointer, and returns if it matches or is not a WHILE entry.
    ;; Also: FNDWN3 (GWBAS)
    CheckWhile:
    mov cx, TOKEN_WHILE
    cmp al, cl
    je CompareLoop

    Return:
    ret                                 ; zero = set for the loop, clear for another kind of entry

    CompareLoop:
    cmp [bx], dx                        ; the same WEND?
    mov cx, 6                           ; the rest of a WHILE entry
    je Return
    add bx, cx
    jmps CheckEntry
.endproc

;; Reports a WEND without WHILE error (30).
;; Also: WEERR (GWBAS)
.proc WendWithoutWhileError
    mov dx, $1E
    jmp ReportError
.endproc

;; Runs WRITE and WRITE #: prints the values with commas between them, strings in quotes, and numbers without the
;; space that `PRINT` puts around them.
;;
;; In: BX = the text after WRITE, AL = its first character
;; Errors: Bad file number if the file is not open, Syntax error
.proc WriteStatement
    call SelectFileOperand              ; WRITE #n prints to the file
    dec bx
    call GetNextCharacter
    je EndLine                          ; no values: an empty line

    ;; Evaluates and prints the next value.
    ;; Also: WRTMLP (GWBAS)
    NextValue:
    call EvaluateExpression
    push bx
    call TestValueType                  ; zero = set for a string
    je PrintQuoted
    call FormatNumber                   ; the number as text
    call ScanString                     ; and as a string
    mov bx, [AccumulatorLow]            ; its descriptor
    inc bx
    mov dl, [bx]                        ; DX = its text
    inc bx
    mov dh, [bx]
    mov si, dx
    lodsb
    cmp al, ' '                         ; the space of a positive number?
    jne PrintNumber
    inc dx                              ; drop it: the text starts one later
    mov [bx], dh
    dec bx
    mov [bx], dl
    dec bx
    dec byte [bx]                       ; and is one character shorter

    ;; Prints the number.
    ;; Also: WRTNEG (GWBAS)
    PrintNumber:
    call PrintStringValue

    ;; Goes on after a value: the end of the statement, or a comma or semicolon and the next value.
    ;; Also: NXTWRV (GWBAS)
    AfterItem:
    pop bx
    dec bx
    call GetNextCharacter
    je EndLine
    cmp al, $3B                         ; a semicolon?
    je PrintComma
    call CheckCharacter
    .byte ','
    dec bx                              ; for the GetNextCharacter that follows

    ;; Skips the separator and prints a comma before the next value.
    ;; Also: WASEMI (GWBAS)
    PrintComma:
    call GetNextCharacter
    mov al, ','
    call PrintCharacter
    jmps NextValue

    ;; Prints a string value in quotes.
    ;; Also: WRTSTR (GWBAS)
    PrintQuoted:
    mov al, $22                         ; a quotation mark
    call PrintCharacter
    call PrintStringValue
    mov al, $22
    call PrintCharacter
    jmps AfterItem

    EndLine:
    call PrintNewLine
    jmp FinishPrint                     ; back to the screen
.endproc

;; Reads the device at the start of a file name, such as `CAS1:`, in capitals or small letters.
;;
;; A name without a colon is on the cassette. A colon that is the name's only character does not count.
;;
;; In: BX = the name, DL = its length
;; Out: AL = the device number, BX = the rest of the name, DL = its length
;; Errors: Bad file number for a device that <DeviceNames> does not have
.proc ScanDeviceName
    int $A8                             ; a hook for Disk and Advanced BASIC
    push bx
    mov dh, dl

    ; Look for a colon.
    call NextNameCharacter
    je NoDevice                         ; only one character

    FindColon:
    cmp al, ':'
    je FoundColon
    call NextNameCharacter
    jns FindColon                       ; the sign is set once past the end

    NoDevice:
    mov dl, dh                          ; the whole name again
    pop bx
    xor al, al
    mov al, CASSETTE_DEVICE
    int $AB                             ; a hook for Disk and Advanced BASIC
    ret

    FoundColon:
    mov al, dh
    sub al, dl
    dec al                              ; AL = the characters before the colon
    cmp al, 2
    jae CheckLength
    int $AC                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError              ; a single letter would be a disk drive, for Disk BASIC

    CheckLength:
    cmp al, 5
    jb FindDevice
    jmp BadFileNumberError              ; the names have four

    FindDevice:
    pop cx                              ; CX = the name
    push dx                             ; DL = the length after the colon
    push cx
    mov cl, al                          ; CL counts down the device name's characters
    mov ch, al                          ; and CH keeps their number
    mov dx, DeviceNames-ROM_BASE
    pop si                              ; push the text after the colon, with the name above it
    xchg bx, si
    push si
    push bx

    ; Compare a character, taking a small letter as a capital.
    CompareCharacter:
    mov al, [bx]
    cmp al, 'a'
    jb CompareCapital
    cmp al, 'z'+1
    jae CompareCapital
    sub al, $20

    CompareCapital:
    push cx
    mov ch, al
    mov si, dx
    cs
    lodsb                               ; AL = the character in the table
    inc bx
    inc dx
    cmp al, ch
    pop cx
    jne NextDevice
    dec cl
    jne CompareCharacter

    ; All characters match, but the table's name must end here too.
    CheckNameEnd:
    mov si, dx
    cs
    lodsb
    or al, al
    js ReturnDevice                     ; the device number ends a name
    jmp NextDevice

    ReturnDevice:
    pop bx                              ; drop the name
    pop bx                              ; BX = the text after the colon
    pop dx                              ; DL = its length
    or al, al
    ret

    NextDevice:
    or al, al
    js CheckNameEnd                     ; not taken: a name with a colon has at most four characters before it

    SkipDeviceName:
    mov si, dx
    cs
    lodsb
    or al, al
    lahf                                ; keep the sign over the INC
    inc dx
    sahf
    jns SkipDeviceName                  ; until past the device number
    mov cl, ch
    pop bx                              ; the name again
    push bx
    mov si, dx
    cs
    lodsb
    or al, al
    jne CompareCharacter
    jmp BadFileNumberError              ; the end of the table
.endproc

;; The device names, each followed by its device number, $FF down to $FC. A zero ends the table. <ScanDeviceName>
;; searches it.
DeviceNames:
    .byte "KYBD", $FF
    .byte "SCRN", $FE
    .byte "LPT1", $FD
    .byte "CAS1", $FC
    .byte 0

;; The function table of each device, for device numbers $FF down to $FC. A function table has 11 words, the addresses
;; of the device's routines for the operation numbers 0, 2, 4 and so on. <CallDeviceByIndex> reads both.
DeviceTables:
    .word KeyboardFunctions-ROM_BASE    ; KYBD:
    .word KeyboardFunctions+22-ROM_BASE ; SCRN:
    .word KeyboardFunctions+44-ROM_BASE ; LPT1:
    .word KeyboardFunctions+66-ROM_BASE ; CAS1:

;; Goes to a device's routine for an operation, for the device that a file is on.
;;
;; The routine starts with BX, CX, DX and AL as they are here and with this routine's caller to return to. What it
;; returns, and what it takes from the stack, depends on the operation.
;;
;; In: BX = the file's control block, AL = the operation, <DEVICE_OPEN> and the like, CX, DX = operands of the operation
.proc CallDevice
    int $A9                             ; a hook for Disk and Advanced BASIC
    push bx
    push dx
    lahf                                ; push AL, with the flags under it
    xchg al, ah
    push ax
    xchg al, ah
    mov dx, FILE_DEVICE
    add bx, dx
    mov al, $FF
    sub al, [bx]                        ; device $FF is the first
    add al, al
    mov dl, al                          ; DL = the device's offset in DeviceTables
    int $AA                             ; a hook for Disk and Advanced BASIC
    ; Falls into <CallDeviceByIndex>.
.endproc

;; Goes to a device's routine for an operation, for a device whose place in <DeviceTables> is known. `WIDTH` comes here
;; for a device it names without a file.
;;
;; In: DL = twice the device's index, 0 for `KYBD:`, SP = at the operation in the high byte of a word, then the DX
;;     and BX to give to the routine, then the address the routine returns to
.proc CallDeviceByIndex
    mov dh, 0
    mov bx, DeviceTables-ROM_BASE
    add bx, dx
    cs
    mov dl, [bx]                        ; DX = the device's function table
    inc bx
    cs
    mov dh, [bx]
    pop ax                              ; AL = the operation
    xchg al, ah
    sahf
    mov bl, al
    mov bh, 0
    add bx, dx
    cs
    mov dl, [bx]                        ; DX = the routine
    inc bx
    cs
    mov dh, [bx]
    xchg bx, dx
    pop dx
    pop si                              ; swap the routine for the BX on the stack
    xchg bx, si
    push si
    ret                                 ; and go to it
.endproc

;; The byte that makes the second 8K of the ROM add up to a multiple of 256, and 25 unused bytes.
SecondChecksumByte:
.if VERSION >= 2
    .byte $47
.else
    .byte $11
.endif
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00

;; Evaluates the string expression at BX as a file name, and reads the name into <FileName>.
;;
;; In: BX = the text
;; Out: AL, DH = the device number, FileName = the name, BX = the text after the expression
;; Errors: Bad file number for a bad name, Type mismatch
.proc EvaluateFileName
    call EvaluateExpression
    ; Falls into <ParseFileName>.
.endproc

;; Reads the string in the accumulator as a file name: a device and a colon, which may be missing, then a name and
;; perhaps a period and an extension.
;;
;; The name goes to <FileName> as eight characters and three, each filled up with spaces. A name without a period runs
;; on into the extension, and is cut after eleven characters. Letters are not made capitals.
;;
;; In: AccumulatorLow = the string's descriptor
;; Out: AL, DH = the device number, FileName = the name
;; Errors: Bad file number for an empty string, an unknown device, a control character, or a period in the wrong place,
;;     Type mismatch for a number
;; Keeps: BX
.proc ParseFileName
    push bx
    call FreeStringOperand
    mov al, [bx]
    or al, al
    je BadName                          ; an empty string
    inc bx
    mov dl, [bx]                        ; BX = the text
    inc bx
    mov bh, [bx]
    mov bl, dl
    mov dl, al                          ; DL = the length
    xor al, al
    mov [NameHasPeriod], al
    call ScanDeviceName                 ; AL = the device
    lahf                                ; push it, with the flags under it
    xchg al, ah
    push ax
    xchg al, ah
    mov cx, FileName                    ; CX = where the name goes
    mov dh, 11                          ; DH = the room left
    inc dl                              ; for the DEC that tests for the end

    CopyCharacter:
    dec dl
    je PadName
    mov al, [bx]
    cmp al, ' '
    jb BadName                          ; a control character
    cmp al, '.'
    je StartExtension
    mov di, cx
    stosb
    inc cx
    inc bx
    dec dh
    jne CopyCharacter

    ReturnName:
    pop ax                              ; AL = the device
    xchg al, ah
    sahf
    lahf                                ; and keep it on the stack
    xchg al, ah
    push ax
    xchg al, ah
    mov dh, al
    mov al, [FileName]
    inc al
    je BadName                          ; a name may not start with character 255
    pop ax
    xchg al, ah
    sahf
    pop bx
    ret

    BadName:
    jmp BadFileNumberError

    SkipPeriod:
    inc bx
    jmps CopyCharacter

    ; A period: fill the name up to eight characters.
    StartExtension:
    mov al, 1
    mov [NameHasPeriod], al

    PadToExtension:
    mov al, dh
    cmp al, 11
    je BadName                          ; nothing before the period
    cmp al, 3
    jb BadName                          ; more than eight characters before it
    je SkipPeriod
    mov al, ' '
    mov di, cx
    stosb
    inc cx
    dec dh
    jmps PadToExtension

    PadName:
    mov al, ' '
    mov di, cx
    stosb
    inc cx
    dec dh
    jne PadName
    jmps ReturnName
.endproc

;; Takes the next character of a name.
;;
;; In: BX = the name, DL = the characters left
;; Out: AL = the character, BX = the text after it, DL = one less, zero = set when it was the last, sign = set when the
;;     name had already ended
;; Keeps: CX, DH
.proc NextNameCharacter
    mov al, [bx]
    inc bx
    dec dl

    Return:
    ret
.endproc

;; Finds the control block of the file whose number is in the accumulator, for `EOF`, `LOC` and `LOF`.
;;
;; In: AccumulatorLow = the number
;; Out: BX = the control block, AL = the mode, zero and carry as from <FindFile>
;; Errors: Bad file number, and those of <ConvertToByte>
.proc FindFileOperand
    call ConvertToByte
    ; Falls into <FindFile>.
.endproc

;; Finds the control block of a file, and tells whether it is open.
;;
;; A control block has $34 bytes. The first is the mode: 0 = closed, 1 = input, 2 = output, 4 = random, 8 = append,
;; and bit 7 set for a tokenized program. At $2B is the number of bytes in the last tape record read, at <FILE_DEVICE>
;; the device number, at $2F the width, at <FILE_TYPE> the file type, at $32 the column or the place in the record, and
;; at <FILE_DATA> a buffer of one byte. The type's bits are $80 = a tokenized program, $40 = a program in text form,
;; $20 = a protected program and 1 = a memory image.
;;
;; In: AL = the file number
;; Out: BX = the control block, AL = the mode, zero = set if the file is closed, carry = set if it is open on a device
;;     that is not a disk
;; Errors: Bad file number above <HighestFile>, Internal error for a file on a disk
;; Keeps: CX
.proc FindFile
    mov bl, al
    mov al, [HighestFile]
    cmp al, bl
    jae FindBlock
    jmp BadFileNumberError

    FindBlock:
    mov bh, 0                           ; FileBlockTable has a word for each file
    add bx, bx
    xchg bx, dx
    mov bx, [FileBlockTable]
    add bx, dx
    mov bx, [bx]
    mov al, [KeepFilesOpen]
    inc al
    je NextNameCharacter::Return        ; $FF, starting up: AL = 0, as if closed
    mov al, [bx]
    or al, al
    je NextNameCharacter::Return        ; closed
    push bx
    mov dx, FILE_DEVICE
    add bx, dx
    mov al, [bx]
    cmp al, 9
    jae ReturnOpen                      ; not a disk drive
    int $DC                             ; a hook for Disk and Advanced BASIC
    jmp InternalError

    ReturnOpen:
    pop bx
    mov al, [bx]
    or al, al                           ; not zero
    stc
    ret
.endproc

;; Reads a file number, with or without its #, and makes the file the active one. The text pointer is left on the stack.
;;
;; In: BX = the text, at the # or the number
;; Out: SP = at the text after the number, BX = the file's control block, AL = its mode, ActiveFile = the block
;; Errors: Bad file number, also for a closed file
;; Also: FILSCN (GWBAS)
.proc EvaluateFileNumber
    dec bx
    call GetNextCharacter
    cmp al, '#'
    jne ReadNumber
    call GetNextCharacter

    ReadNumber:
    call EvaluateByte
    pop si                              ; push the text pointer under the return address
    xchg bx, si
    push si
    push bx
    ; Falls into <SelectFile>.
.endproc

;; Makes an open file the active one, for the input or output that follows.
;;
;; In: AL = the file number
;; Out: BX = the file's control block, AL = its mode, ActiveFile = the block
;; Errors: Bad file number, also for a closed file
.proc SelectFile
    call FindFile
    jne StoreActive
    jmp BadFileNumberError              ; not open

    StoreActive:
    mov [ActiveFile], bx
    ret
.endproc

;; Runs OPEN in both its forms: `OPEN mode$,[#]n,name$` and `OPEN name$ [FOR INPUT|OUTPUT|APPEND] AS [#]n`.
;;
;; Without FOR, the second form's mode is random, which the keyboard and the cassette take as input and the other
;; devices refuse. `FOR IBM` is a further mode. No device in this ROM takes it, or append: they give a Bad file mode
;; error.
;;
;; In: BX = the text after OPEN
;; Out: BX = the text after the statement, ActiveFile = 0
;; Errors: Bad file number, Bad file mode, File already open, Syntax error, Type mismatch
.proc OpenStatement
    mov cx, FinishPrint-ROM_BASE        ; end there, which sets ActiveFile to 0
    push cx
    call EvaluateExpression             ; the mode or the name
    mov al, [bx]
    cmp al, ','
    jne NameFirst

    ; The mode comes first: its first letter counts, small or capital.
    push bx
    call FreeStringOperand
    mov al, [bx]
    or al, al
    jne CheckMode
    jmp BadFileNumberError              ; an empty string

    CheckMode:
    inc bx
    mov bx, [bx]
    mov al, [bx]
    and al, $DF
    mov dl, 1
    cmp al, 'I'                         ; input
    je ReadOldForm
    mov dl, 2
    cmp al, 'O'                         ; output
    je ReadOldForm
    mov dl, 4
    cmp al, 'R'                         ; random
    je ReadOldForm
    mov dl, 8
    cmp al, 'A'                         ; append
    je ReadOldForm
    jmp BadFileModeError

    ReadOldForm:
    pop bx
    push dx                             ; the mode
    call CheckCharacter
    .byte ','
    cmp al, '#'
    jne ReadOldNumber
    call GetNextCharacter

    ReadOldNumber:
    call EvaluateByte                   ; DL = the file number
    call CheckCharacter
    .byte ','
    mov al, dl
    or al, al
    jne ReadOldName
    jmp BadFileNumberError              ; file 0 is BASIC's own

    ReadOldName:
    push ax
    call EvaluateFileName               ; DH = the device
    pop ax                              ; AL = the file number
    pop cx
    mov dl, cl                          ; DL = the mode
    int $DD                             ; a hook for Disk and Advanced BASIC
    jmp OpenFile

    ; The name comes first.
    NameFirst:
    call ParseFileName                  ; DH = the device
    mov al, [bx]
    cmp al, TOKEN_FOR
    mov dl, 4                           ; random, without a FOR
    jne ReadAs
    call GetNextCharacter
    cmp al, TOKEN_INPUT
    mov dl, 1                           ; input
    je SkipInput
    cmp al, 'O'
    je ReadOutput
    cmp al, 'I'
    je ReadIbm
    call CheckCharacter
    .byte 'A'
    call CheckCharacter
    .byte 'P'
    call CheckCharacter
    .byte 'P'
    call CheckCharacter
    .byte 'E'
    call CheckCharacter
    .byte 'N'
    call CheckCharacter
    .byte 'D'
    mov dl, 8                           ; append
    jmps ReadAs

    ReadOutput:
    call GetNextCharacter
    call CheckCharacter
    .byte 'U'
    call CheckCharacter
    .byte 'T'
    call CheckCharacter
    .byte 'P'
    call CheckCharacter
    .byte 'U'
    call CheckCharacter
    .byte 'T'
    mov dl, 2                           ; output
    jmps ReadAs

    ReadIbm:
    call GetNextCharacter
    call CheckCharacter
    .byte 'B'
    call CheckCharacter
    .byte 'M'
    mov dl, $20                         ; a mode that no device here takes
    dec bx

    ;; Also: GOTMD1 (GWBAS)
    SkipInput:
    call GetNextCharacter

    ;; Also: GOTMOD (GWBAS)
    ReadAs:
    call CheckCharacter
    .byte 'A'
    call CheckCharacter
    .byte 'S'
    push dx                             ; the mode and the device
    mov al, [bx]
    cmp al, '#'
    jne ReadNumber
    call GetNextCharacter

    ReadNumber:
    call EvaluateByte                   ; AL = the file number
    or al, al
    jne OpenIt
    jmp BadFileNumberError              ; file 0 is BASIC's own

    OpenIt:
    int $DE                             ; a hook for Disk and Advanced BASIC
    .byte $B4                           ; MOV AH,NN: skips the PUSH DX that follows, which is done already
    ; Falls into <OpenFile>.
.endproc

;; Opens a file on a device, and makes it the active one. The statement must end after it.
;;
;; The device's open routine sets up the control block and returns the text pointer in BX.
;;
;; In: AL = the file number, DL = the mode, DH = the device number, BX = the text, FileName = the name
;; Out: BX = the text, ActiveFile = the file's control block
;; Errors: Syntax error if anything follows, Bad file number, File already open, Bad file mode if the device does not
;;     take the mode, Internal error for a disk drive
.proc OpenFile
    push dx
    dec bx
    mov dl, al
    call GetNextCharacter
    je Prepare
    jmp SyntaxError

    Prepare:
    pop si                              ; BX = the mode and device, and push the text
    xchg bx, si
    push si
    mov al, dl
    lahf                                ; push the file number, in a high byte
    xchg al, ah
    push ax
    xchg al, ah
    push bx
    call FindFile
    je SetDevice
    jmp FileAlreadyOpenError            ; the file is open already

    SetDevice:
    pop dx                              ; DL = the mode, DH = the device
    mov al, dh
    cmp al, 9
    int $DF                             ; a hook for Disk and Advanced BASIC
    jae Open
    jmp InternalError                   ; a disk drive

    Open:
    push bx
    mov cx, FILE_DEVICE
    add bx, cx
    mov [bx], dh
    mov al, DEVICE_OPEN
    pop bx
    jmp CallDevice                      ; with the file number and the text on the stack
.endproc

;; Closes a file, if it is open. File 0 stays open while a program is being loaded from it.
;;
;; In: AL = the file number
;; Out: ActiveFile = 0, unless file 0 stays open
;; Errors: Bad file number
;; Keeps: BX
.proc CloseFile
    push bx
    or al, al
    jne Close
    mov al, [KeepFilesOpen]
    and al, 1
    je Close
    jmp ClearFileBuffer::Return         ; pop BX and return

    Close:
    call FindFile
    je MarkFileClosed                   ; not open
    mov [ActiveFile], bx
    push bx                             ; for CloseDevice
    mov al, DEVICE_CLOSE
    jae CloseOnDisk
    jmp CallDevice                      ; which ends in CloseDevice

    CloseOnDisk:
    int $E0                             ; a hook for Disk and Advanced BASIC
    jmp InternalError
.endproc

;; Finishes closing a file: the end of every device's close routine, and all of it for a device that has nothing to do.
;;
;; In: SP = at the file's control block, then <CloseFile>'s BX and return address
;; Out: AL = the mode the file had, BX = the BX on the stack, ActiveFile = 0
.proc CloseDevice
    call ClearFileBuffer                ; AL = 0
    pop bx
    ; Falls into <MarkFileClosed>.
.endproc

;; Marks a file as closed and makes no file active.
;;
;; In: AL = 0, BX = the file's control block, SP = at <CloseFile>'s BX and return address
;; Out: AL = the mode the file had, BX = the BX on the stack, ActiveFile = 0
.proc MarkFileClosed
    push bx
    mov dx, FILE_TYPE
    add bx, dx
    mov [bx], al
    mov bh, al
    mov bl, al
    mov [ActiveFile], bx
    pop bx
    add al, [bx]                        ; AL = the mode, zero set if the file was closed
    mov byte [bx], 0
    pop bx
    ret
.endproc
