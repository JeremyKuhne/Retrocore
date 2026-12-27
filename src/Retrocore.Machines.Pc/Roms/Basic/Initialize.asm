; retrocore: style=strict

;; Starting BASIC: the variables' first values, the layout of memory, and the message of the free bytes. The end of the
;; ROM also has parts of other modules that later versions needed room for.

;; Starts BASIC, from the ROM's first instruction or after an error during the start.
;;
;; It puts BASIC's data, stack and program in one segment at $0060, copies the variables' first values there from the
;; ROM, finds the end of memory and goes on in <SetUpMachine>.
.proc Initialize
    cli
    mov dx, $60                         ; the segment above the BIOS's data
    mov ds, dx
    mov es, dx
    mov ss, dx
    xor al, al
    mov [ProtectedProgram], al

    ; Copy the first 145 bytes of the variables from the ROM.
    mov ch, 145
    mov bx, 0
    mov dx, InitialMemory-ROM_BASE
    ;; Also: MORMOV (GWBAS)
    CopyVariable:
    mov si, dx
    cs
    lodsb
    mov [bx], al
    inc bx
    inc dx
    dec ch
    jne CopyVariable

    ; Find the last byte of the segment: at the end of memory, or $FFFF when more than 64K follows.
    mov sp, $070E
    int $12                             ; AX = the memory in units of 1K
    cli
    mov bx, $0040
    mul bx                              ; AX = the memory in paragraphs of 16 bytes
    mov bx, ds
    sub ax, bx
    mov bx, 0
    test ah, $F0
    jne HaveSize                        ; 64K or more
    mov cl, 4
    shl ax, cl
    mov bx, ax
    HaveSize:
    dec bx
    mov [StackTop], bx
    mov sp, bx
    jmp SetUpMachine
.endproc

;; Lays memory out: the blocks of files 0 to 4, the program, the strings and the stack. Then it prints the free bytes
;; and goes to the prompt.
;;
;; The current line is $FFFE until then, so an error here goes back to <Initialize>.
;;
;; Errors: `Out of memory`
.proc LayOutMemory
    mov al, ','
    mov [InputComma], al
    mov bx, CrunchColon
    mov byte [bx], ':'
    xor al, al
    mov [InputBufferEnd], al
    mov [FakeLineEnd], al
    mov [Chaining], al
    mov [Merging], al
    mov [LastError], al
    mov bx, StringTemporaries
    mov [NextTemporary], bx             ; no string temporaries
    mov bx, PreviousParameters
    mov [ParameterChain], bx
    mov bx, [StackTop]
    dec bx
    mov [StringsTop], bx
    dec bx
    push bx                             ; the top of memory, less 2

    ; Make the table of the file blocks, five words, with a block of 52 bytes for each file after it.
    mov bx, FileBlocks
    mov al, 4
    mov [HighestFile], al
    push bx
    mov [FileBlockTable], bx
    mov al, [HighestFile]
    inc al
    add al, al
    mov dl, al
    mov dh, 0
    add bx, dx                          ; BX = the end of the table, where file 0's block starts
    pop dx
    xchg bx, dx
    mov bx, [FileBlockTable]
    mov [bx], dl
    inc bx
    mov [bx], dh
    inc bx
    mov al, [HighestFile]
    mov cx, 52
    or al, al
    je TableDone
    NextBlock:
    xchg bx, dx
    add bx, cx
    xchg bx, dx
    mov [bx], dx
    inc bx
    inc bx
    dec al
    jne NextBlock

    ; The program starts after the last block and two more bytes.
    TableDone:
    xchg bx, dx
    add bx, cx
    inc bx
    push bx
    dec al
    mov [KeepFilesOpen], al             ; $FF
    mov bx, [FileBlockTable]
    mov dx, [bx]
    mov bx, $33
    add bx, dx
    mov [FileZeroBuffer], bx
    pop bx
    inc bx
    mov [ProgramStart], bx
    mov [StatementStack], bx

    ; Take an eighth of the rest for the stack, but at most 512 bytes. DX = the top, at an even address.
    pop dx
    mov al, dl
    and al, $FE
    mov dl, al
    mov al, dl
    sub al, bl
    mov bl, al
    mov al, dh
    sbb al, bh
    mov bh, al                          ; BX = the bytes from the program's start to the top
    jae HaveRoom
    jmp OutOfMemoryError
    HaveRoom:
    mov cl, 3
    shr bx, cl
    mov al, bh
    cmp al, 2
    jb PlaceStack
    mov bx, 512

    ;; Also: SMLSTK (GWBAS)
    PlaceStack:
    mov al, dl
    sub al, bl
    mov bl, al
    mov al, dh
    sbb al, bh
    mov bh, al                          ; BX = the top less the stack's size
    jae StoreLimits
    jmp OutOfMemoryError
    StoreLimits:
    mov [StringsTop], bx                ; the strings end where the stack's room starts
    xchg bx, dx
    mov [StackTop], bx
    mov [StringsBottom], bx
    mov sp, bx
    mov [StatementStack], bx

    ; Print the bytes from the program's start to the stack's room, less 2.
    mov bx, [ProgramStart]
    xchg bx, dx
    call CheckMemoryRoom
    sub bx, dx
    dec bx
    dec bx
    push bx
    pop bx
    call PrintInteger
    mov bx, BytesFreeMessage-ROM_BASE
    call PrintText
    call PrintNewLine
    jmp FinishFileSetup
.endproc

;; What follows the number of free bytes when BASIC starts.
BytesFreeMessage:
    .byte " Bytes free", 0

;; The byte that makes the sum of the ROM's last 8K, $FC000 to $FDFFF, zero.
LastChecksumByte:
.if VERSION = 1
    .byte $15

;; Unused bytes.
UnusedAtEnd:
    .res 23, 0
.else
.if VERSION = 2
    .byte $14
.else
    .byte $D8
.endif

;; Puts the zeros after the point of a number below 1 for `PRINT USING`, then goes on in <PutFieldDigits>.
;;
;; A part of <FormatFloatField>. The two words that it pushes are what <PutFieldDigits> pops: C1.00 goes there without
;; them, so it pops the wrong words.
;;
;; In: AL = the number of zeros, BX = where they go, DX = the word that <PutFieldDigits> pops into DX
.proc FinishSmallField
    call PutZeros
    xor cx, cx
    push dx
    push word [FieldDecimals]
    jmp PutFieldDigits
.endproc

;; The number 9999999999999999.25 in double precision. <ScaleToDigits> divides a number above it by ten, so that
;; rounding cannot make a digit too many.
LargestSixteenDigits:
    .byte $FD, $FF, $03, $BF, $C9, $1B, $0E, $B6

;; Unused bytes.
UnusedAtEnd:
    .res 2, 0
.endif
