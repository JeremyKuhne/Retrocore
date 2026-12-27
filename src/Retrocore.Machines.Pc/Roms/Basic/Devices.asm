; retrocore: style=strict

;; `SOUND`, the tables that send each file function to its device, what the devices' routines share, the search for a
;; cassette file by its header, and the devices `KYBD:` and `SCRN:`.

;; Timer channel 2, which makes the speaker's tone. The divisor of 1193180 Hz goes in low byte first.
TONE_PORT = $42

;; The timer's control port.
TIMER_CONTROL_PORT = $43

;; Runs `SOUND frequency,duration`: waits for the present sound to end, then starts this one and goes on with the
;; program. The duration is in clock ticks, 18.2 to a second, and 0 ends the present sound at once.
;;
;; In: BX = the text
;; Out: BX = the text after the duration
;; Errors: Illegal function call for a frequency from 0 to 36 Hz (a negative one counts as 32768 to 65535)
;; Also: SOUNDS (GWBAS)
.proc SoundStatement
    call EvaluateInteger
    cmp dx, 37
    jb BadFrequency
    push dx
    call CheckCharacter
    .byte ','
    call EvaluateAddress                ; DX = the duration, 0 to 65535
    pop cx                              ; CX = the frequency
    push dx                             ; the duration, for StartSound
    or dx, dx
    jne Play
    pop dx
    jmp EndSound
    ;; Also: SNDFCE (GWBAS)
    BadFrequency:
    jmp IllegalFunctionCall
    Play:
    call WaitForSound
    mov dx, $12                         ; DX and AX = 1193180, the timer's frequency
    mov ax, $34DC
    div cx                              ; AX = the divisor
    ; Falls into <StartSound>.
.endproc

;; Starts a tone and sets how long it lasts. <TimerTick> ends it.
;;
;; It takes the duration off the stack, so routines jump here or fall into it after pushing that.
;;
;; In: AX = 1193180 divided by the frequency, the stack = the duration in clock ticks, then the return address
;; Out: DX = the duration
;; Keeps: BX, CX
.proc StartSound
    test byte [SoundWaiting], $FF
    jne SetFrequency                    ; after another sound: the timer is set up and the speaker on
    push ax
    mov dx, TIMER_CONTROL_PORT
    mov al, $B6                         ; channel 2, two bytes, square wave
    out dx, al
    pop ax
    SetFrequency:
    mov dx, TONE_PORT
    out dx, al
    mov al, ah
    out dx, al
    jne SetDuration                     ; the flags are still those of the test
    mov dx, SPEAKER_PORT
    in al, dx
    or al, 3                            ; connect the speaker to the timer
    out dx, al
    SetDuration:
    pop dx
    mov [SoundTicks], dx
    mov byte [SoundWaiting], 0
    ret
.endproc

;; What the file `KYBD:`, the keyboard, does for each function of a file, a word for each.
;;
;; <CallDevice> picks the word by the function's number, which is even: 0 opens the file, 2 closes it, 6 writes a
;; character, 8 reads one, 10 is `LOC`, 12 `LOF`, 14 `EOF`, 18 takes back a character read so that it is read again, and
;; 20 sets the width. The ROM uses neither 4 nor 16. What a device can't do is an Illegal function call. The tables for
;; the other devices follow in the same form.
KeyboardFunctions:
    .word OpenKeyboard-ROM_BASE         ; open
    .word CloseDevice-ROM_BASE          ; close
    .word IllegalFunctionCall-ROM_BASE  ; 4: not used
    .word IllegalFunctionCall-ROM_BASE  ; write a character
    .word ReadKeyboard-ROM_BASE         ; read a character
    .word IllegalFunctionCall-ROM_BASE  ; LOC
    .word IllegalFunctionCall-ROM_BASE  ; LOF
    .word IllegalFunctionCall-ROM_BASE  ; EOF
    .word IllegalFunctionCall-ROM_BASE  ; 16: not used
    .word KeepKeyboardCharacter-ROM_BASE ; take back a character read
    .word IllegalFunctionCall-ROM_BASE  ; set the width

;; What the file `SCRN:`, the screen, does for each function of a file, as in <KeyboardFunctions>.
ScreenFunctions:
    .word OpenScreen-ROM_BASE           ; open
    .word CloseDevice-ROM_BASE          ; close
    .word IllegalFunctionCall-ROM_BASE  ; 4: not used
    .word WriteScreen-ROM_BASE          ; write a character
    .word IllegalFunctionCall-ROM_BASE  ; read a character
    .word IllegalFunctionCall-ROM_BASE  ; LOC
    .word IllegalFunctionCall-ROM_BASE  ; LOF
    .word IllegalFunctionCall-ROM_BASE  ; EOF
    .word IllegalFunctionCall-ROM_BASE  ; 16: not used
    .word IllegalFunctionCall-ROM_BASE  ; take back a character read
    .word SetScreenDeviceWidth-ROM_BASE ; set the width

;; What the file `LPT1:`, the printer, does for each function of a file, as in <KeyboardFunctions>.
PrinterFunctions:
    .word OpenPrinter-ROM_BASE          ; open
    .word CloseDevice-ROM_BASE          ; close
    .word IllegalFunctionCall-ROM_BASE  ; 4: not used
    .word OutputToPrinter-ROM_BASE      ; write a character
    .word IllegalFunctionCall-ROM_BASE  ; read a character
    .word IllegalFunctionCall-ROM_BASE  ; LOC
    .word IllegalFunctionCall-ROM_BASE  ; LOF
    .word IllegalFunctionCall-ROM_BASE  ; EOF
    .word IllegalFunctionCall-ROM_BASE  ; 16: not used
    .word IllegalFunctionCall-ROM_BASE  ; take back a character read
    .word SetPrinterWidth-ROM_BASE      ; set the width

;; What the file `CAS1:`, the cassette, does for each function of a file, as in <KeyboardFunctions>.
CassetteFunctions:
    .word OpenCassette-ROM_BASE         ; open
    .word CloseCassette-ROM_BASE        ; close
    .word IllegalFunctionCall-ROM_BASE  ; 4: not used
    .word OutputToCassette-ROM_BASE     ; write a character
    .word InputFromCassette-ROM_BASE    ; read a character
    .word IllegalFunctionCall-ROM_BASE  ; LOC
    .word IllegalFunctionCall-ROM_BASE  ; LOF
    .word TestCassetteEnd-ROM_BASE      ; EOF
    .word IllegalFunctionCall-ROM_BASE  ; 16: not used
    .word KeepCassetteCharacter-ROM_BASE ; take back a character read
    .word IllegalFunctionCall-ROM_BASE  ; set the width

;; Checks a device's file mode and sets up the file's block, when the file is opened.
;;
;; The modes are 1 for input, 2 for output, 4 when `OPEN` gives none, 8 for append, $80 for `SAVE` of a program as it is
;; in memory, and $92 for a protected one. In the block, byte 0 is the mode, 47 the width, 49 the type of a
;; cassette file, and 50 the column or the place in the buffer. Bytes 45 and 48 are cleared.
;;
;; In: BX = the block, DL = the mode, AL = the bits of the modes that the device can't do, CH = the width, CL = the
;;     type
;; Out: ActiveFile = the block, AL = 0, zero = set, carry = clear
;; Errors: Bad file mode
;; Keeps: BX, CX, DX
.proc SetUpFileBlock
    and al, dl
    jne BadMode
    pushf
    push ax
    push bx
    mov [ActiveFile], bx
    mov [bx], dl                        ; the mode
    add bx, 45
    mov byte [bx], 0
    inc bx                              ; past the device, at 46
    inc bx
    mov [bx], ch                        ; the width
    inc bx
    mov byte [bx], 0
    inc bx
    mov [bx], cl                        ; the type
    inc bx
    mov byte [bx], 0                    ; the column
    pop bx
    pop ax
    popf
    ret
    BadMode:
    jmp BadFileModeError
.endproc

;; Ends a device's open: drops the file number that <OpenFile> saved, and restores the text pointer.
;;
;; Out: BX = the text
.proc ReturnFromOpen
    pop ax
    pop bx
    ret
.endproc

;; Makes mode $80, `SAVE` of a program as it is in memory, into output, so that the program is written as text to the
;; screen or the printer.
;;
;; In: DL = the mode
;; Out: DL = 2 instead of $80, else unchanged
;; Keeps: AX, BX, CX
.proc MakeSaveOutput
    cmp dl, $80
    jne Return
    mov dl, 2
    Return:
    ret
.endproc

;; Ends a device's writing of a character: restores the registers that <PrintToFile> saved.
;;
;; Out: AL = the character, BX, CX, DX = as they were before the character was written, flags = the same
.proc ReturnFromOutput
    pop ax
    xchg al, ah
    sahf
    pop cx
    pop dx
    pop bx
    ret
.endproc

;; Ends a device's reading of a character: restores the registers that <ReadFileCharacter> saved. AL and the flags,
;; which hold the result, stay.
;;
;; Out: BX, CX, DX = as they were before the character was read
;; Keeps: AX, flags
.proc ReturnFromInput
    pop dx
    pop bx
    pop cx
    ret
.endproc

;; Finds which device a file is on, for `WIDTH`.
;;
;; In: BX = the file's block
;; Out: AL = 0 for `KYBD:`, 1 for `SCRN:`, 2 for `LPT1:` and 3 for `CAS1:`, and above $7F for a disk, BX = the block's
;;     byte 46, just before the width
;; Keeps: AH, CX, DX
.proc GetDeviceIndex
    add bx, 46
    mov al, [bx]                        ; the device: $FF, $FE, $FD, $FC, or a drive
    not al
    ret
.endproc

;; Points at the byte of the current file's block that tells how full the cassette record in the buffer is: the count of
;; its bytes in use, with the count itself, or 0 when the record is full and another follows.
;;
;; Out: BX = byte 43 of the block
;; Keeps: AX, CX, DX
.proc PointToRecordCount
    mov bx, [ActiveFile]
    add bx, 43
    ret
.endproc

;; Points at the current file's column, from 0. For the cassette it is the place in its buffer.
;;
;; Out: BX = byte 50 of the block
;; Keeps: AX, CX, DX
.proc PointToFileColumn
    mov bx, [ActiveFile]
    add bx, 50
    ret
.endproc

;; Gets the current file's width.
;;
;; Out: AL = the width, 255 for lines without end, BX = the file's block
;; Keeps: AH, CX, DX, flags
.proc GetFileWidth
    mov bx, [ActiveFile]
    mov al, [bx+$002F]                  ; byte 47
    ret
.endproc

;; Starts <TapeHeader>: stores its mark and the name of the file being opened.
;;
;; In: FileName = the name, 8 characters with spaces at the end
;; Keeps: AX, BX, CX, DX, SI, DI
.proc StartTapeHeader
    push si
    push di
    push cx
    mov byte [TapeHeader], $A5          ; the mark of a header
    mov si, FileName
    mov di, TapeHeaderName
    mov cx, 8
    cld
    NextByte:
    movsb
    loop NextByte
    pop cx
    pop di
    pop si
    ret
.endproc

;; Checks whether the cassette header just read is that of the file to open, and tells the user in direct mode.
;;
;; The file must have the name in <TapeHeader>, which when blank stands for any name, and suit the type there. Its own
;; type goes into byte 49 of the current file's block. The six routines from here to <ReturnTapeMatch> are one.
;;
;; In: CassetteBuffer = the header read, TapeHeader = the name and type wanted
;; Out: carry = clear if it is the file, set if not
;; Keeps: BX, CX
.proc CheckTapeHeader
    push bx
    push cx
    mov bx, TapeHeaderName
    mov cl, 8
    NextByte:
    cmp byte [bx], $20
    jne CompareTapeName
    inc bx
    dec cl
    jne NextByte
    ; Falls into <AcceptAnyName>.
.endproc

;; Goes on in <CheckTapeHeader> when no name is given: only the type counts.
.proc AcceptAnyName
    mov si, CassetteBuffer+9            ; the type read
    mov di, CassetteFileType            ; the type wanted
    jmps CompareTapeType
.endproc

;; Goes on in <CheckTapeHeader> when a name is given: compares it.
.proc CompareTapeName
    mov si, CassetteBuffer+1            ; the name read
    mov di, TapeHeaderName
    mov cl, 8
    cld
    NextByte:
    cmpsb
    jne SkipTapeFile
    dec cl
    jne NextByte
    ; Falls into <CompareTapeType>.
.endproc

;; Goes on in <CheckTapeHeader> after the name: compares the types.
;;
;; They must be the same, but a wanted type of 0, for `LOAD` and `OPEN`, takes every file except a memory image.
;;
;; In: SI = the type read, DI = the type wanted, just after the names, the stack = CX and BX
.proc CompareTapeType
    mov al, [di]
    cmp al, [si]
    je Found
    or al, al
    jne SkipTapeFile
    test byte [si], 1                   ; a memory image
    jne SkipTapeFile
    Found:
    mov al, [si]
    mov bx, [ActiveFile]
    mov [bx+$0031], al                  ; byte 49, the type
    mov bx, FoundMessage-ROM_BASE
    call ShowTapeFile
    xor al, al                          ; carry clear
    jmps ReturnTapeMatch
.endproc

;; Goes on in <CheckTapeHeader> when it is another file.
.proc SkipTapeFile
    mov bx, SkippedMessage-ROM_BASE
    call ShowTapeFile
    stc
    ; Falls into <ReturnTapeMatch>.
.endproc

;; Ends <CheckTapeHeader>, with the result in the carry flag.
.proc ReturnTapeMatch
    pop cx
    pop bx
    ret
.endproc

;; Prints the name of the cassette file whose header was read, a period, a letter for its type, and a message. While a
;; program runs it prints nothing.
;;
;; The letters are D for data, P for a protected program, B for a program as it is in memory, A for a program as text,
;; and M for a memory image.
;;
;; In: BX = the message in the ROM, ending with a 0, CassetteBuffer = the header
;; Keeps: DX
.proc ShowTapeFile
    push bx
    mov bx, [CurrentLine]
    inc bx
    or bx, bx                           ; $FFFF in direct mode becomes 0
    je DirectMode
    pop bx
    ret

    DirectMode:
    mov bx, CassetteBuffer
    push bx
    inc bx                              ; the name follows the mark
    mov cl, 8
    NextCharacter:
    mov al, [bx]
    call WriteOnScreen
    inc bx
    dec cl
    jne NextCharacter
    mov al, '.'
    call WriteOnScreen

    ; Find the letter for the type.
    pop bx
    add bx, 9
    mov al, 'D'
    test byte [bx], $E1
    je PrintMessage
    mov al, 'P'
    test byte [bx], $20
    jne PrintMessage
    mov al, 'B'
    test byte [bx], $80
    jne PrintMessage
    mov al, 'A'
    test byte [bx], $40
    jne PrintMessage
    mov al, 'M'
    PrintMessage:
    pop bx
    NextMessageCharacter:
    call WriteOnScreen                  ; the letter first, then the message
    cs
    mov al, [bx]
    inc bx
    or al, al
    jne NextMessageCharacter
    ret
.endproc

;; What <ShowTapeFile> prints after the name of the file wanted.
FoundMessage:
    .byte " Found."
    .byte $FF, $0D, 0

;; What <ShowTapeFile> prints after the name of a file passed over.
SkippedMessage:
    .byte " Skipped."
    .byte $FF, $0D, 0

;; Opens the file `KYBD:`, for input.
;;
;; In: BX = the file's block, DL = the mode, the stack = as <OpenFile> leaves it
;; Out: BX = the text
;; Errors: Bad file mode
.proc OpenKeyboard
    mov cx, 0                           ; no width, no type
    mov [KeptKey], cl
    mov al, $EA                         ; the modes it can't do: all but 1, 4 and $10
    call SetUpFileBlock
    jmp ReturnFromOpen
.endproc

;; Reads a character from the file `KYBD:`: the one given back, or else the next key, for which it waits.
;; It is reached from <ReadFileCharacter>, with CX, BX and DX on the stack.
;;
;; Out: AL = the character, carry = clear, as the keyboard has no end, BX, CX, DX = from the stack
.proc ReadKeyboard
    mov bx, KeptKey
    mov al, [bx]
    mov byte [bx], 0
    or al, al
    jne Return
    call ReadKey
    or al, al                           ; carry clear
    Return:
    jmp ReturnFromInput
.endproc

;; Takes back a character read from the file `KYBD:`, for <ReadKeyboard> to return again, and ends the item that
;; `INPUT #` was reading.
;;
;; In: CL = the character, the stack = what <RestoreEnd> expects
.proc KeepKeyboardCharacter
    mov [KeptKey], cl
    jmp RestoreEnd
.endproc

;; Opens the file `SCRN:`, for output. Its width is the screen's.
;;
;; In: BX = the file's block, DL = the mode, the stack = as <OpenFile> leaves it
;; Out: BX = the text
;; Errors: Bad file mode
.proc OpenScreen
    call MakeSaveOutput
    mov ch, [ScreenWidth]
    mov cl, 0
    mov al, $ED                         ; the modes it can't do: all but 2 and $10
    call SetUpFileBlock
    jmp ReturnFromOpen
.endproc

;; Writes a character to the file `SCRN:`, and stores the cursor's column as the file's. The character and the
;; registers are on the stack, from <PrintToFile>.
;;
;; Out: AL = the character, BX, CX, DX and the flags = from the stack
.proc WriteScreen
    pop ax
    push ax
    xchg al, ah                         ; AL = the character
    call WriteOnScreen
    mov cl, [CursorColumn]
    dec cl                              ; from 0
    mov bx, [ActiveFile]
    mov [bx+$0032], cl                  ; byte 50, the column
    jmp ReturnFromOutput
.endproc
