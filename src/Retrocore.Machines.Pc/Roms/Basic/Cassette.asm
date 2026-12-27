; retrocore: style=strict

;; The device routines of the printer, `LPT1:`, and of the cassette, `CAS1:`, with the screen's `WIDTH`. <CallDevice>
;; finds them in a table for each device, and the stack that they take depends on the call.

;; The function 2 of the BIOS's interrupt $15: read CX bytes from the cassette to ES:BX.
CASSETTE_READ = 2

;; The function 3 of the BIOS's interrupt $15: write CX bytes from ES:BX to the cassette.
CASSETTE_WRITE = 3

;; The size of a cassette file's header.
HEADER_SIZE = $11

;; Carries out `WIDTH "SCRN:"`, through <SetScreenWidth>. The width is on the stack, in the high byte of a word.
;;
;; Out: AL = the screen's width now
;; Errors: `Illegal function call` for a width that the screen does not have
;; Keeps: BX
.proc SetScreenDeviceWidth
    pop ax
    xchg al, ah
    jmp SetScreenWidth
.endproc

;; Opens `LPT1:`, for output only, with <PrinterWidth> as the file's width. The stack has two words for
;; <ReturnFromOpen>.
;;
;; In: DL = the file mode, BX = the file's block
;; Errors: `Bad file mode`
.proc OpenPrinter
    mov ch, [PrinterWidth]
    mov cl, 0
    call MakeSaveOutput                 ; saving a program is output too
    mov al, $6D                         ; the modes that are not allowed
    call SetUpFileBlock
    call PointToFileColumn
    mov al, [PrinterColumn]
    mov [bx], al                        ; the file's column is the printer's
    jmp ReturnFromOpen
.endproc

;; Prints a character on a file that is open on `LPT1:`.
;;
;; The stack has the character, in the high byte of a word, and CX, DX and BX for <ReturnFromOutput>.
;;
;; Errors: the printer's, from <WriteToPrinter>
.proc OutputToPrinter
    pop ax
    push ax
    xchg al, ah
    call PrintOnPrinter
    jmp ReturnFromOutput
.endproc

;; Prints a character on the printer, and a Return when that fills the line. It counts the column in <PrinterColumn> and
;; in the active file's block.
;;
;; C1.00 counts control characters as columns, and does not take the width $FF as no limit. The later versions do not
;; count characters below a space, and with the width $FF they leave the column in the block alone, except at a Return.
;;
;; In: AL = the character
;; Errors: the printer's, from <WriteToPrinter>
.proc PrintOnPrinter
    call WriteToPrinter
    mov bx, PrinterColumn
    cmp al, $0D
.if VERSION >= 2
    jne NotReturn
    jmp ClearPrinterColumn              ; column 0
    NotReturn:
    cmp al, ' '
    jae CountColumn
    Done:
    ret
    CountColumn:
    inc byte [bx]
    push bx
    call GetFileWidth                   ; AL = the file's width
    pop bx
    inc al
    je Done                             ; $FF: no limit
    dec al
    cmp [bx], al
    jmp EndFullPrinterLine              ; prints a Return if the line is full
.else
    je StartLine
    inc byte [bx]
    push bx
    call GetFileWidth                   ; AL = the file's width
    pop bx
    cmp [bx], al
    jb StoreColumn
    mov al, $0D
    jmps PrintOnPrinter
    StartLine:
    mov byte [bx], 0
    StoreColumn:
    mov al, [bx]
    call PointToFileColumn
    mov [bx], al
    ret
.endif
.endproc

;; Carries out `WIDTH "LPT1:"`: stores the width in <PrinterWidth>, for the files opened from now on. The width is on
;; the stack, in the high byte of a word.
;;
;; Out: AL = the width
;; Keeps: BX, CX, DX
.proc SetPrinterWidth
    pop ax
    xchg al, ah
    mov [PrinterWidth], al
    ret
.endproc

;; Opens a file on `CAS1:`, for input or output.
;;
;; For input it reads headers until one has the name and the type. For output of data or of a program as text it writes
;; the header now. A program in tokens and a memory image get theirs when they are saved. The stack has two words for
;; <ReturnFromOpen>.
;;
;; In: DL = the file mode, BX = the file's block
;; Errors: `File already open` when the cassette is in use, `Bad file mode`, `Device Timeout` and `Device I/O Error`
.proc OpenCassette
    mov al, [CassetteUse]
    or al, al
    je CassetteFree
    jmp FileAlreadyOpenError            ; File already open
    CassetteFree:
    and dl, $FB                         ; take the mode for random files,
    jne HaveMode
    mov dl, 1                           ; which is the default, as input
    HaveMode:
    mov [KeptCassetteCharacter], al     ; 0: no character given back
    inc al
    mov [CassetteHasMore], al

    ; Make the file's type in CL: $80 for a program in tokens, with $20 more for a protected one.
    mov cl, dl
    and cl, $80
    sub cl, 1
    cmc
    sbb cl, cl
    and cl, $80
    test dl, $10
    je CheckImage
    or cl, $20
    CheckImage:
    mov al, [MemoryTransfer]            ; nonzero for BLOAD and BSAVE
    or al, al
    je CheckText
    mov cl, 1                           ; a memory image
    CheckText:
    or cl, cl
    jne SetUpFile
    test byte [SavingAsText], $FF
    je SetUpFile
    mov cl, $40                         ; a program as text
    SetUpFile:
    mov [CassetteFileType], cl
    mov ch, $FF                         ; no width
    mov al, $68                         ; the modes that are not allowed
    call SetUpFileBlock
    mov ah, [bx]                        ; the mode
    call StartTapeHeader                ; the mark and the name
    test ah, 1
    jne OpenInput

    ; Output.
    test cl, $81
    jne HeaderLater
    call WriteCassetteHeader
    HeaderLater:
    mov al, $FF
    jmps StoreUse

    ; Input: find the file, and read the first block of one that has text or data.
    OpenInput:
    call ReadCassetteHeader
    call CheckTapeHeader
    jb OpenInput                        ; another file: skip it
    mov bx, [ActiveFile]
    test byte [bx+$0031], $81           ; the type in the file's block
    jne InputOpen
    call ReadCassetteBlock
    jae InputOpen
    mov byte [CassetteHasMore], 0       ; the file is empty
    InputOpen:
    mov al, 1
    StoreUse:
    mov [CassetteUse], al
    call PointToFileColumn
    mov byte [bx], 1                    ; the next byte's place in the buffer
    jmp ReturnFromOpen
.endproc

;; Writes the 17 bytes of the header, <TapeHeader>, to the cassette.
;;
;; In: ES = BASIC's data
.proc WriteCassetteHeader
    mov bx, TapeHeader
    mov cx, HEADER_SIZE
    mov ah, CASSETTE_WRITE
    int $15
    ret
.endproc

;; Reads the cassette until a block that starts with $A5, the mark of a header, and leaves it in <CassetteBuffer>.
;;
;; In: ES = BASIC's data
;; Out: BX = <CassetteBuffer>
;; Errors: `Device Timeout`, `Device I/O Error`, and `File not found` when Control-Break was pressed
.proc ReadCassetteHeader
    mov bx, CassetteBuffer
    NextBlock:
    mov cx, HEADER_SIZE
    push bx
    mov ah, CASSETTE_READ
    int $15
    jae BlockRead
    jmp ReportCassetteError
    BlockRead:
    pop bx
    mov al, [BreakPressed]
    or al, al
    jne Stopped
    cmp byte [bx], $A5
    jne NextBlock
    ret
    Stopped:
    jmp FileNotFoundError               ; File not found
.endproc

;; Closes the file on `CAS1:`. After output of data or text it writes the last block and lets the tape run on.
;; The stack has the file's block and BX for <CloseDevice>.
.proc CloseCassette
    mov al, [CassetteUse]
    inc al
    je CloseOutput
    Finish:
    xor al, al
    mov [CassetteUse], al
    mov [MemoryTransfer], al
    jmp CloseDevice
    CloseOutput:
    mov bx, [ActiveFile]
    test byte [bx+$0031], $81           ; a program or a memory image has no blocks
    jne Finish
    call WriteLastCassetteBlock
    call RunTapeOn
    jmps Finish
.endproc

;; Checks that the active file, on `CAS1:`, is open for input or for output, and that it has text or data.
;;
;; In: AH = 1 for input, $FF for output
;; Errors: `Bad file mode`
;; Keeps: AX, BX, CX, DX
.proc CheckCassetteUse
    push bx
    mov bx, CassetteUse
    cmp [bx], ah
    jne BadMode
    mov bx, [ActiveFile]
    test byte [bx+$0031], $81
    pop bx
    jne BadMode
    ret
    BadMode:
    jmp BadFileModeError                ; Bad file mode
.endproc

;; Writes a character to the file on `CAS1:`.
;;
;; The stack has the character, in the high byte of a word, and CX, DX and BX for <ReturnFromOutput>.
;;
;; Errors: `Bad file mode`
.proc OutputToCassette
    mov ah, $FF
    call CheckCassetteUse
    pop ax
    push ax
    xchg al, ah
    call PutCassetteByte
    jmp ReturnFromOutput
.endproc

;; Puts a byte into <CassetteBuffer>, and writes the block when it is full.
;;
;; In: AL = the byte
.proc PutCassetteByte
    call LocateCassetteByte
    mov [bx], al
    inc cl
    je WriteCassetteBlock               ; CL = 0: 256 bytes
    call PointToFileColumn
    mov [bx], cl
    ret
.endproc

;; Writes what is in <CassetteBuffer> as a file's last block.
.proc WriteLastCassetteBlock
    call PointToFileColumn
    mov cl, [bx]
    ; Falls into <WriteCassetteBlock>.
.endproc

;; Writes the block in <CassetteBuffer> to the cassette, with its length in the first byte, and starts another.
;;
;; In: CL = the bytes in the buffer, with the first one, or 0 for all 256; ES = BASIC's data
.proc WriteCassetteBlock
    mov bx, CassetteBuffer
    mov ch, 0
    dec cl                              ; these two make CX = 256 from 0, and CL as it was
    inc cx
    mov [bx], cl
    mov ah, CASSETTE_WRITE
    int $15
    call PointToFileColumn
    mov byte [bx], 1
    ret
.endproc

;; Finds the next byte's place in <CassetteBuffer> for the active file.
;;
;; Out: BX = the byte's address, CX = its number in the buffer
;; Keeps: AX, DX
.proc LocateCassetteByte
    call PointToFileColumn
    mov cl, [bx]
    mov ch, 0
    mov bx, CassetteBuffer
    add bx, cx
    ret
.endproc

;; Reads a character from the file on `CAS1:`. The stack has DX, BX and CX for <ReturnFromInput>.
;;
;; Out: AL = the character, carry = set at the end of the file
;; Errors: `Bad file mode`, `Device Timeout` and `Device I/O Error`
.proc InputFromCassette
    mov ah, 1
    call CheckCassetteUse
    call GetCassetteCharacter
    jmp ReturnFromInput
.endproc

;; Gets the file's next character: the one that was given back, if there is one, or the next from the tape.
;;
;; At the file's end it does not look for one that was given back, so the last character is lost if it was.
;;
;; Out: AL = the character, carry = set at the end of the file, when there is none
;; Errors: `Device Timeout` and `Device I/O Error`
.proc GetCassetteCharacter
    mov al, [CassetteHasMore]
    sub al, 1
    jae TryKept
    ret
    TryKept:
    mov bx, KeptCassetteCharacter
    mov al, [bx]
    mov byte [bx], 0
    or al, al
    je GetNext
    ret
    GetNext:
    call GetCassetteByte
    jae EndCassetteInput::Done          ; more follows
    ; Falls into <EndCassetteInput>.
.endproc

;; Notes that the character in AL is the file's last one.
;;
;; Out: carry = clear
;; Keeps: AX, BX, CX, DX
.proc EndCassetteInput
    mov byte [CassetteHasMore], 0
    or al, al
    Done:
    ret
.endproc

;; Takes the next byte from <CassetteBuffer>, and reads the next block after the last one of a full block.
;;
;; Out: AL = the byte, carry = set when it is the last because the next block is empty
;; Errors: `Device Timeout` and `Device I/O Error`
.proc GetCassetteByte
    call LocateCassetteByte
    mov al, [bx]
    inc cl
    call PointToFileColumn
    mov [bx], cl
    call PointToRecordCount             ; BX = the block's length
    cmp cl, [bx]
    je EndOfBlock
    or al, al                           ; clear the carry
    ret
    EndOfBlock:
    cmp byte [bx], 0
    jne EndCassetteInput                ; not a full block, so the last one
    push ax
    call ReadCassetteBlock
    pop ax
    ret
.endproc

;; Reads a block of 256 bytes from the cassette into <CassetteBuffer>, and starts at its first character.
;;
;; In: ES = BASIC's data
;; Out: carry = set when the block has no characters
;; Errors: `Device Timeout` and `Device I/O Error`
.proc ReadCassetteBlock
    mov bx, CassetteBuffer
    mov cx, $0100
    mov ah, CASSETTE_READ
    int $15
    jb ReportCassetteError
    mov al, [CassetteBuffer]
    call PointToRecordCount
    mov [bx], al
    call PointToFileColumn
    mov byte [bx], 1
    dec al                              ; a length of 1 is only the length itself
    stc
    je Done
    clc
    Done:
    ret
.endproc

;; Reports an error in reading the cassette.
;;
;; In: AH = the BIOS's error: 4 when it found no data, and other values for bad data
;; Errors: `Device Timeout` or `Device I/O Error`
.proc ReportCassetteError
    cmp ah, 4
    jne IoError
    mov dl, 24                          ; Device Timeout
    jmp ReportError
    IoError:
    jmp DeviceIoError                   ; Device I/O Error
.endproc

;; Returns `EOF` for the file on `CAS1:`: -1 at the end of the file, and otherwise 0.
.proc TestCassetteEnd
    mov al, [CassetteHasMore]
    sub al, 1
    sbb al, al
    jmp ByteToInteger
.endproc
