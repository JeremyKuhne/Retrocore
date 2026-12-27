; retrocore: style=strict

;; Writing on the screen through the BIOS, the printer's output, and the statements for the screen and the keys: `KEY`,
;; `SCREEN`, `CLS`, `COLOR` and `LOCATE`. A cursor position is a word with the line in the low byte and the column in
;; the high byte, both from 1.

;; Where the BIOS keeps the offset of the display's current page, in segment 0. <SetPageStart> changes it.
PageStart = $044E

;; The scan codes of Alt with the letters A to Z. <ReadKey> finds the letter in them.
AltLetterCodes:
    .byte $1E, $30, $2E, $20, $12, $21, $22, $23 ; A to H
    .byte $17, $24, $25, $26, $32, $31, $18, $19 ; I to P
    .byte $10, $13, $1F, $14, $16, $2F, $11, $2D ; Q to X
    .byte $15, $2C                      ; Y and Z

;; Turns the scan code of a key without a character into the control character that the screen editor has for it.
;;
;; In: AH = the scan code
;; Out: AL = the control character, or 0 for a key that <ExtendedKeyCodes> does not have
;; Keeps: BX, CX, SI
.proc TranslateExtendedKey
    push bx
    push cx
    push si
    mov si, ExtendedKeyCodes-ROM_BASE
    mov cl, 14
    NextKey:
    cld
    cs
    lodsb
    cmp ah, al
    je Found
    inc si
    dec cl
    jne NextKey
    xor al, al
    jmps Done
    Found:
    cs
    lodsb
    Done:
    pop si
    pop cx
    pop bx
    ret
.endproc

;; The keys that <TranslateExtendedKey> knows: each key's scan code, then its control character.
ExtendedKeyCodes:
    .byte $47, $0B                      ; Home
    .byte $48, $1E                      ; up
    .byte $4B, $1D                      ; left
    .byte $4D, $1C                      ; right
    .byte $50, $1F                      ; down
    .byte $1C, $0A                      ; Enter
    .byte $74, $06                      ; Ctrl-right
    .byte $73, $02                      ; Ctrl-left
    .byte $76, $01                      ; Ctrl-Page Down
    .byte $52, $12                      ; Ins
    .byte $53, $7F                      ; Del
    .byte $4F, $0E                      ; End
    .byte $75, $05                      ; Ctrl-End
    .byte $77, $0C                      ; Ctrl-Home

;; The control characters that move the cursor when they are printed. <WriteOnScreen> finds the routine for each in
;; <CursorActions>, which has them in the opposite order.
CursorControls:
    .byte $1F, $1E, $1D, $1C            ; down, up, left, right
    .byte $0D, $0C, $0B, $0A            ; Return, form feed, home, line feed

;; Writes a character on the screen at the cursor and moves the cursor, or carries out a control character.
;;
;; 7 beeps, 12 clears the screen, and the others in <CursorControls> move the cursor. Every other character is written
;; as the BIOS shows it, except that a graphics mode leaves $FF out.
;;
;; In: AL = the character
;; Keeps: AX, BX, CX, DX
.proc WriteOnScreen
    pushf
    push bx
    push cx
    push dx
    push ax
    cmp al, 7
    je Beep

    ; A listing blanks the rest of each line at its Return.
    cmp al, $0D
    jne SkipBlank
    test byte [ListingOnScreen], $FF
    je SkipBlank
    call BlankLineEnd
    SkipBlank:
    call TestForGraphics
    je FindControl
    cmp al, $FF
    je Done
    FindControl:
    cmp al, $0C
    je ClearScreen

    ; Look for a control character, and jump to its routine so that it returns to Done.
    mov bx, CursorControls-ROM_BASE-1
    mov cx, 8
    NextControl:
    inc bx
    dec cl
    js WriteCharacter                   ; not one of the eight
    cs
    cmp al, [bx]
    jne NextControl
    shl cl, 1                           ; CX = the offset: 14 for the first control to 0 for the last
    mov bx, cx
    mov cx, Done-ROM_BASE
    push cx
    cs
    push word [bx+CursorActions-ROM_BASE]
    mov bx, [CursorLine]
    ret
    ClearScreen:
    call ClsStatement
    jmps Done
    WriteCharacter:
    call ReturnToCursor
    call WriteAtCursor
    call AdvanceCursor
    jmps Done
    Beep:
    call BeepStatement
    Done:
    pop ax
    pop dx
    pop cx
    pop bx
    popf
    ret
.endproc

;; Writes a character with <TextAttribute> where the BIOS's cursor is, on the active page. The cursor stays.
;;
;; In: AL = the character
;; Out: BH = the active page, BL = the attribute, CX = 1
;; Keeps: AX
.proc WriteAtCursor
    push ax
    mov bh, [ActivePage]
    mov bl, [TextAttribute]
    mov cx, 1
    mov ah, 9
    int $10
    pop ax
    ret
.endproc

;; Writes a character at a position of the active page. The BIOS's cursor stays there.
;;
;; In: AL = the character, BL = the line, BH = the column
;; Out: CX = 1
;; Keeps: AX, BX
.proc WriteCharacterAt
    push bx
    call PlaceBiosCursor
    call WriteAtCursor
    pop bx
    ret
.endproc

;; Reads the character at a position of the active page. The BIOS's cursor stays there.
;;
;; In: BL = the line, BH = the column
;; Out: AL = the character, AH = its attribute in a text mode
;; Keeps: BX
.proc ReadCharacterAt
    push bx
    call PlaceBiosCursor                ; BH = the active page after it, for the BIOS
    mov ah, 8
    int $10
    pop bx
    ret
.endproc

;; Reads the character at a position of the active page into both AL and CH.
;;
;; In: BL = the line, BH = the column
;; Out: AL, CH = the character, AH, CL = its attribute in a text mode
;; Keeps: BX
.proc ReadCharacterInto
    call ReadCharacterAt
    mov ch, al
    mov cl, ah
    ret
.endproc

;; Puts the BIOS's cursor back at BASIC's own.
;;
;; Out: BX = the cursor's position
;; Keeps: AX, DX
.proc ReturnToCursor
    mov bx, [CursorLine]
    ; Falls into <MoveCursor>.
.endproc

;; Moves BASIC's cursor and the BIOS's cursor to a position. It keeps the flags.
;;
;; In: BL = the line, BH = the column
;; Keeps: AX, BX, DX
.proc MoveCursor
    mov [CursorLine], bx
    pushf
    push bx
    call PlaceBiosCursor
    pop bx
    popf
    ret
.endproc

;; Returns the cursor's column, counted from 0.
;;
;; Out: AL = the column, zero = set in the first column
.proc GetConsoleColumn
    mov al, [CursorColumn]
    dec al
    ; Falls into <SetConsoleColumn>.
.endproc

;; Does nothing. The console output calls it to store a new column, but here only the cursor has the column.
.proc SetConsoleColumn
    ret
.endproc

;; Blanks the cursor's line from the cursor to its end, with <BlankAttribute>.
;;
;; Keeps: AX
.proc BlankLineEnd
    push ax
    mov cl, [ScreenWidth]
    sub cl, [CursorColumn]
    inc cl
    mov ch, 0                           ; CX = the columns from the cursor on
    mov bh, [ActivePage]
    mov bl, [BlankAttribute]
    mov al, ' '
    mov ah, 9
    int $10

    ; Place the BIOS's cursor, which counts from 0.
    mov dx, [CursorLine]
    xchg dh, dl
    dec dh
    dec dl
    mov ah, 2
    int $10
    pop ax
    ret
.endproc

;; Blanks a line with <BlankAttribute>, and leaves the BIOS's cursor at its start.
;;
;; In: BL = the line, BH = 1, the first column
;; Out: BH = the active page
.proc BlankLine
    push bx
    call PlaceBiosCursor
    mov bh, [ActivePage]
    mov bl, [BlankAttribute]
    mov cl, [ScreenWidth]
    mov ch, 0
    mov al, ' '
    mov ah, 9
    int $10
    pop bx
    ; Falls into <PlaceBiosCursor>.
.endproc

;; Moves the BIOS's cursor to a position of the active page, without a change to BASIC's own.
;;
;; In: BL = the line, BH = the column
;; Out: BH = the active page
;; Keeps: AX, DX
.proc PlaceBiosCursor
    push ax
    push dx
    mov dx, bx
    xchg dh, dl
    dec dh                              ; the BIOS counts from 0
    dec dl
    mov bh, [ActivePage]
    mov ah, 2
    int $10
    pop dx
    pop ax
    ret
.endproc

;; Scrolls lines of the active page up by one, and blanks the last of them.
;;
;; In: BH = the first line, BL = the last line
;; Keeps: BX, DX
.proc ScrollLinesUp
    push bx
    push dx
    mov cl, 0
    mov ch, bh
    mov dh, bl
    call SetUpScroll
    mov ah, 6
    int $10
    jmps FinishScroll
.endproc

;; Scrolls lines of the active page down by one, and blanks the first of them.
;;
;; In: BL = the first line, BH = the last line
;; Keeps: BX, DX
.proc ScrollLinesDown
    push bx
    push dx
    mov cl, 0
    mov ch, bl
    mov dh, bh
    call SetUpScroll
    mov ah, 7
    int $10
    ; Falls into <FinishScroll>.
.endproc

;; Ends a scroll: gives the BIOS the visual page again, and returns from <ScrollLinesUp> or <ScrollLinesDown> with
;; the DX and BX that they saved on the stack.
.proc FinishScroll
    call UseVisualPage
    pop dx
    pop bx
    ret
.endproc

;; Sets the BIOS up to scroll a band of lines by one line, on the active page.
;;
;; In: CH = the first line, DH = the last line, from 1
;; Out: AL = 1, BH = <BlankAttribute>, CH and DH = the lines from 0, DL = the last column
;; Keeps: BL, CL
.proc SetUpScroll
    call UseActivePage
    mov dl, [ScreenWidth]
    dec dl
    dec dh
    dec ch
    mov al, 1
    mov bh, [BlankAttribute]
    ret
.endproc

;; Makes the BIOS scroll the active page, through <SetPageStart>. Its scroll functions work on the page being shown.
;;
;; Keeps: BX, CX, DX
.proc UseActivePage
    mov al, [ActivePage]
    jmps SetPageStart
.endproc

;; Gives the BIOS the page being shown again, after <UseActivePage>.
;;
;; Keeps: BX, CX, DX
.proc UseVisualPage
    mov al, [VisualPage]
    ; Falls into <SetPageStart>.
.endproc

;; Stores the offset of a page in the BIOS's own variable, <PageStart>. The display itself does not change.
;;
;; It does nothing in a graphics mode or on the monochrome display, which have one page.
;;
;; In: AL = the page
;; Keeps: BX, CX, DX
.proc SetPageStart
    call TestForGraphics
    jne Done
    mov ah, [ScreenMode]
    cmp ah, 7
    je Done
    push dx
    mov dx, $0800                       ; 2048 bytes for a page of 40 columns
    cmp ah, 2
    jb HavePageSize
    shl dh, 1                           ; 4096 bytes for one of 80 columns
    HavePageSize:
    xor ah, ah
    mul dx
    push ds
    mov ds, dx                          ; the product's high word is 0
    mov [PageStart], ax
    pop ds
    pop dx
    Done:
    ret
.endproc

.if VERSION >= 2
;; Prints a character on the printer LPT1, with a line feed after a Return. It keeps the flags.
;;
;; In: AL = the character
;; Errors: `Out of Paper`, `Device Fault` and `Device Timeout`
;; Keeps: AX, BX, DX
.proc WriteToPrinter
    pushf
    push bx
    push dx
    push ax
    mov dx, 0                           ; LPT1
    mov ah, 0
    int $17                             ; AH = the printer's status

    ; Bit 5 is no paper, bit 3 an error, and bit 0 a timeout. No paper counts only with an error.
    mov al, ah
    and ah, $28
    cmp ah, $28
    je OutOfPaper
    test ah, 8
    jne DeviceFault
    test al, 1
    je Printed
    mov dl, 24                          ; Device Timeout
    jmps Report
    OutOfPaper:
    mov dl, 27                          ; Out of Paper
    jmps Report
    DeviceFault:
    mov dl, 25                          ; Device Fault
    Report:
    jmp ReportError
    Printed:
    pop ax
    push ax
    cmp al, $0D
    jmp AddLineFeed                     ; prints the line feed and returns
.endproc

;; Bytes that C1.00 left, the end of its <WriteToPrinter>. Nothing uses them.
UnusedPrinterBytes:
    .byte $58, $5A, $5B, $9D, $C3
.else
;; Prints a character on the printer LPT1, with a line feed after a Return. It keeps the flags.
;;
;; In: AL = the character
;; Errors: `Out of Paper` and `Device Timeout`, but never `Device Fault`, since the test for it is of the wrong bit
;; Keeps: AX, BX, DX
.proc WriteToPrinter
    pushf
    push bx
    push dx
    push ax
    mov dx, 0                           ; LPT1
    mov ah, 0
    int $17                             ; AH = the printer's status

    ; Bit 5 is no paper and bit 0 a timeout. An error is bit 3, but this tests bit 2, which the BIOS never sets. The
    ; later versions test bit 3.
    test ah, $20
    jne OutOfPaper
    test ah, 4
    jne DeviceFault
    test ah, 1
    je Printed
    mov dl, 24                          ; Device Timeout
    jmps Report
    OutOfPaper:
    mov dl, 27                          ; Out of Paper
    jmps Report
    DeviceFault:
    mov dl, 25                          ; Device Fault
    Report:
    jmp ReportError
    Printed:
    pop ax
    push ax
    cmp al, $0D
    jne Done
    mov al, $0A
    call WriteToPrinter
    Done:
    pop ax
    pop dx
    pop bx
    popf
    ret
.endproc
.endif

;; Runs `KEY`: `KEY n, text$` sets a function key's text, `KEY ON` and `KEY OFF` show and hide line 25, and `KEY LIST`
;; lists the texts.
;;
;; In: AL = the character at BX, BX = the text
;; Out: BX = the text after the statement
;; Errors: `Illegal function call` for a key that is not 1 to 10, and the errors of the expressions
;; Also: KEYS (GWBAS)
.proc KeyStatement
    cmp al, TOKEN_LIST
    je ListKeys
    cmp al, TOKEN_ON
    je TurnOn
    cmp al, TOKEN_OFF
    je TurnOff

    ; Find the key's 16 bytes.
    call EvaluateByte
    or al, al
    je BadKey
    dec al
    cmp al, 10
    jae BadKey
    mov dx, $10
    mul dl
    mov dl, al
    add dx, FunctionKeys
    push dx

    ; Copy the string's first 15 characters there, with a zero byte after them.
    call CheckCharacter
    .byte ','
    call EvaluateExpression
    push bx
    call FreeStringOperand              ; BX = the string's descriptor
    mov cl, [bx]
    cmp cl, 15
    jb HaveLength
    mov cl, 15
    ;; Also: KEY1 (GWBAS)
    HaveLength:
    inc bx
    mov si, [bx]
    pop bx                              ; the text pointer
    pop di                              ; the key's bytes
    push bx
    mov ch, 0
    cld
    rep
    movsb
    mov [di], ch
.if VERSION >= 2
    call RedrawKeysIfShown
.else
    call DrawKeyLine
.endif
    pop bx
    ret
    BadKey:
    jmp IllegalFunctionCall

    ;; Also: KEYON (GWBAS)
    TurnOn:
    mov al, $FF
    jmps SetKeyLine
    ;; Also: KEYOF (GWBAS)
    TurnOff:
    mov al, 0
    ;; Also: KEYOX (GWBAS)
    SetKeyLine:
    cmp al, [KeyLineShown]
    mov [KeyLineShown], al
    je EndStatement                     ; as it was
    call DrawKeyLine
    ;; Also: KEYOXX (GWBAS)
    EndStatement:
    call GetNextCharacter               ; past ON, OFF or LIST
    ret

    ; List the ten keys: CH = the key's number, CL = the keys left.
    ;; Also: KEYLST (GWBAS)
    ListKeys:
    push bx
    mov si, FunctionKeys
    mov cx, 10
    ;; Also: KEYLS0 (GWBAS)
    ListNextKey:
    inc ch
    push si
    mov al, 'F'
    call PrintCharacter
    push cx
    mov bl, ch
    mov bh, 0
    call PrintInteger
    mov al, ' '
    call PrintCharacter
    pop cx
    pop si
    push si
    push cx
    ;; Also: KEYLS1 (GWBAS)
    ListNextByte:
    cld
    lodsb
    or al, al
    je EndOfKey
    call PrintKeyCharacter
    jmps ListNextByte
    ;; Also: KEYLS2 (GWBAS)
    EndOfKey:
    mov al, $0D
    call PrintCharacter
    pop cx
    pop si
    add si, 16
    dec cl
    jne ListNextKey
    pop bx
    jmps EndStatement
.endproc

;; Prints a character of a function key's text for `KEY LIST`. A Return shows as the arrow, character $1B.
;;
;; In: AL = the character
;; Keeps: SI
;; Also: KEYLSP (GWBAS)
.proc PrintKeyCharacter
    push si
    cmp al, $0D
    jne Print
    mov al, $1B
    ;; Also: KEYLSQ (GWBAS)
    Print:
    call PrintCharacter
    pop si
    ret
.endproc

;; Tests whether the screen is in a graphics mode: 4 or above, except 7.
;;
;; Out: zero = set in a text mode
;; Keeps: AX, BX, CX, DX
.proc TestForGraphics
    push ax
    mov al, [ScreenMode]
    cmp al, 7                           ; the monochrome display shows text
    je TextMode
    cmp al, 4
    jae SetFlags
    TextMode:
    xor al, al
    SetFlags:
    or al, al
    pop ax
    ret
.endproc

;; Shows the start of each function key's text in line 25, or blanks the line when the keys are off.
;;
;; Each key takes a digit, six characters and a gap, so there are five keys in 40 columns and ten in 80. The characters
;; are in reverse, unless the background has a color or the mode has graphics.
;;
;; Keeps: BX
;; Also: KEYDSP (GWBAS)
.proc DrawKeyLine
    push bx
    int $AD                             ; a hook for Disk and Advanced BASIC
    mov dh, 24                          ; the 25th line
    mov dl, 0
    mov bh, [ActivePage]
    mov ah, 2
    int $10
    mov al, [KeyLineShown]
    or al, al
    jne ShowKeys

    ; Blank the line.
    mov bl, [BlankAttribute]
    mov cl, [ScreenWidth]
    mov ch, 0
    mov ah, 9                           ; AL = 0, which looks blank
    int $10
    call ReturnToCursor
    pop bx
    ret

    ; BL = the attribute of the texts.
    ShowKeys:
    mov bl, 7
    call TestForGraphics
    jne HaveAttribute
    mov al, [BackgroundColor]
    or al, al
    jne HaveAttribute
    mov bl, $70                         ; reverse
    HaveAttribute:
    mov si, FunctionKeys
    mov ch, 5
    mov al, [ScreenWidth]
    cmp al, 40
    mov al, '1'
    je NextKey
    mov ch, 10

    ; Show the key's digit, AL, then its text. CH = the keys left.
    NextKey:
    push ax
    push bx
    mov bl, [TextAttribute]
    call DrawKeyCharacter
    pop bx
    push si
    mov cl, 6
    ;; Also: KNXTCH (GWBAS)
    NextCharacter:
    push cx
    cld
    lodsb
    or al, al
    pushf
    push si
    jne DrawIt
    xor al, al
    ;; Also: KEYDS4 (GWBAS)
    DrawIt:
    call DrawKeyCharacter
    pop si
    popf
    jne CountCharacter
    dec si                              ; stay at the text's end, to blank the rest of the six
    ;; Also: KEYDS5 (GWBAS)
    CountCharacter:
    pop cx
    dec cl
    jne NextCharacter
    call DrawKeyGap
    pop si
    add si, 16
    pop ax
    inc al
    cmp al, '9'+1
    jb CountKey
    mov al, '0'                         ; key 10 shows as 0
    CountKey:
    dec ch
    jne NextKey
    call ReturnToCursor
    pop bx
    ret
.endproc

;; Writes the blank after a key in line 25, through <DrawKeyCharacter>.
;;
;; In: BH = the page, DH = the line, DL = the column, from 0
;; Out: DL = the next column
;; Keeps: BX, CX
.proc DrawKeyGap
    xor al, al
    ; Falls into <DrawKeyCharacter>.
.endproc

;; Writes a character of line 25 and moves the BIOS's cursor on. A Return shows as the arrow, character $1B.
;;
;; In: AL = the character, or 0 for a blank with <BlankAttribute>; BL = the attribute, BH = the page, DH = the line, DL
;;     = the column, from 0
;; Out: DL = the next column
;; Keeps: BX, CX
;; Also: KEYDCH (GWBAS)
.proc DrawKeyCharacter
    push bx
    or al, al
    jne CheckReturn
    mov al, ' '
    mov bl, [BlankAttribute]
    CheckReturn:
    cmp al, $0D
    jne Write
    mov al, $1B
    Write:
    push cx
    mov cx, 1
    mov ah, 9
    int $10
    inc dl
    mov ah, 2
    int $10
    pop cx
    pop bx
    ret
.endproc

;; Runs `SCREEN mode, burst, active page, visual page`. Each value may be left out.
;;
;; The mode is 0 for text, 1 for medium resolution and 2 for high resolution graphics. A new mode clears the screen and
;; sets the colors to white on black. Otherwise only the pages change. Without a visual page, the active page is shown.
;;
;; In: AL = the character at BX, BX = the text
;; Out: BX = the text after the statement
;; Errors: `Illegal function call` for a bad mode or page, and the errors of the expressions
;; Also: SCREEN (GWBAS)
.proc ScreenStatement

    ; Start with what there is: CL = the active page, CH = the mode, with bit 7 for the burst in the BIOS's odd modes.
    mov cl, [ActivePage]
    mov ch, 0
    mov ah, [ScreenMode]
    test ah, 1
    je FindMode
    or ch, $80
    FindMode:
    cmp ah, 4
    jb ReadMode
    inc ch
    cmp ah, 6
    jb ReadMode
    inc ch

    ; Read the values, with CX on the stack.
    ReadMode:
    push cx
    cmp al, ','
    je ReadBurst
    call EvaluateByte
    pop cx
    mov ch, al                          ; the mode, without the burst
    push cx
    call CurrentCharacter
    je LastPageRead
    ReadBurst:
    call CheckCharacter
    .byte ','
    cmp al, ','
    je ReadActivePage
    call EvaluateByte
    or al, al
    je SetBurst
    mov al, $80
    SetBurst:
    pop cx
    and ch, 3
    or ch, al
    push cx
    call CurrentCharacter
    je LastPageRead
    ReadActivePage:
    call CheckCharacter
    .byte ','
    cmp al, ','
    je ReadVisualPage
    call EvaluateByte
    pop cx
    mov cl, al
    push cx
    call CurrentCharacter
    je LastPageRead
    ReadVisualPage:
    call CheckCharacter
    .byte ','
    call EvaluateByte
    mov dh, al
    pop cx
    jmps CheckPages
    BadValue:
    jmp IllegalFunctionCall
    LastPageRead:
    pop cx
    mov dh, cl                          ; show the active page

    ; Check the pages: only 0 with graphics, up to 7 with 40 columns, and up to 3 with 80.
    CheckPages:
    mov ah, [ScreenWidth]
    mov al, ch
    and al, $7F                         ; AL = the mode
    or al, al
    je CheckTextPages
    xor dl, dl
    or dl, dh
    or dl, cl
    jne BadValue
    jmps FindBiosMode
    CheckTextPages:
    cmp ah, 40
    je CheckNarrowPages
    cmp dh, 4
    jae BadValue
    cmp cl, 4
    jb FindBiosMode
    jmps BadValue
    CheckNarrowPages:
    cmp dh, 8
    jae BadValue
    cmp cl, 8
    jae BadValue

    ; Find the BIOS's mode, CL, and the width, AH. DX = the two pages.
    FindBiosMode:
    mov dl, cl
    or al, al
    je TextMode
    cmp byte [ScreenMode], 7
    je StartMode                        ; no graphics on the monochrome display: only clear it
    mov cl, 6
    cmp al, 2
    mov ah, 80
    je SetMode
    mov ah, 40
    dec cl                              ; mode 5, without colors
    dec al
    jne BadValue
    test ch, $80
    jne SetMode
    dec cl                              ; mode 4: medium resolution has colors when the burst is 0
    jmps SetMode
    TextMode:
    mov cl, 2
    cmp ah, 40
    je NarrowText
    test ch, $80
    je SetMode
    inc cl                              ; mode 3, with colors
    jmps SetMode
    NarrowText:
    dec cl                              ; mode 1, with colors
    test ch, $80
    jne SetMode
    dec cl                              ; mode 0

    ; Store them. A mode that differs from the old one, AL, resets the colors.
    SetMode:
    mov [ScreenWidth], ah
    mov ax, [ScreenMode]
    mov [ScreenMode], cl
    mov [ActivePage], dx                ; and VisualPage
    cmp al, cl
    je ShowPage
    mov ax, 7
    mov [ForegroundColor], ax           ; 7, with BackgroundColor 0
    xchg al, ah
    mov [BorderColor], ax               ; 0, with TextAttribute 7
    mov [BlankAttribute], ah
    call TestForGraphics
    je StartMode
    mov [BlankAttribute], al            ; 0 for graphics
    StartMode:
    call SetScreenMode                  ; it goes back to page 0
    ShowPage:
    mov al, [VisualPage]
    mov ah, 5
    int $10
    ret
.endproc

;; Changes the screen to 40 or 80 columns for `WIDTH`, and clears it.
;;
;; Medium and high resolution graphics change into each other. The monochrome display stays at 80 columns.
;;
;; In: AL = the width
;; Out: AL = the screen's width now
;; Errors: `Illegal function call` for another width than 40, 80 or the present one
;; Keeps: BX
.proc SetScreenWidth
    cmp al, [ScreenWidth]
    je Done
    mov ah, [ScreenMode]
    cmp al, 80
    je ChangeWidth
    cmp al, 40
    je ChangeWidth
    jmp IllegalFunctionCall
    ChangeWidth:
    cmp ah, 7
    jne FindMode
    mov al, 80
    jmps Done
    FindMode:
    xor ah, 2                           ; modes 0 and 2, 1 and 3, 4 and 6
    cmp ah, 7
    jne SetMode
    dec ah                              ; mode 5 becomes 6 as well
    SetMode:
    push ax
    mov [ScreenWidth], al
    mov [ScreenMode], ah
    mov word [ActivePage], 0            ; and VisualPage
    call SetScreenMode
    pop ax
    Done:
    ret
.endproc

;; Runs `CLS`: blanks the active page and puts the cursor at the top left. Line 25 is drawn again.
;;
;; Keeps: BX
;; Also: CLS (GWBAS)
.proc ClsStatement
    push bx
    call UseActivePage

    ; DL = the last column.
.if VERSION = 3
    mov dl, [ScreenWidth]
    dec dl
    nop
    nop
    nop
    nop
    nop
.else
    mov dl, 39
    cmp byte [ScreenWidth], 40
    je Clear
    mov dl, 79
.endif

    ; Scroll with a count of 0, which blanks the window: here all 25 lines.
    Clear:
    mov dh, 24
    mov bh, [BlankAttribute]
    mov cx, 0
    mov al, cl
    mov ah, 6
    int $10
    mov dx, 0
    mov bh, [ActivePage]
    mov ah, 2
    int $10
    jmps FinishClear
.endproc

;; Has the BIOS start the mode in <ScreenMode>, which clears the screen, with page 0 as both the active and the visual
;; page.
;;
;; Keeps: BX
.proc SetScreenMode
    push bx
    mov cx, 0
    mov [ActivePage], cx                ; and VisualPage
    mov al, [ScreenMode]
    mov ah, 0
    int $10
    ; Falls into <FinishClear>.
.endproc

;; Sets BASIC's records of the screen up again after it is cleared: the lines and the cursor, line 25 and the graphics.
;; Its caller has pushed the BX that it returns.
.proc FinishClear
    call ResetScreenLines
.if VERSION >= 2
    call RedrawKeysForWidth
.else
    call DrawKeyLine
.endif
    call SetUpGraphics
    call UseVisualPage
    pop bx
    ret
.endproc

;; Runs `COLOR`. In text it is `COLOR foreground, background, border`, and in medium resolution `COLOR background,
;; palette`. Values that are left out stay as they are.
;;
;; In: AL = the character at BX, BX = the text
;; Out: BX = the text after the statement
;; Errors: `Illegal function call` in high resolution and for a foreground above 31 or a background or border above 15,
;;     and the errors of the expressions
;; Also: COLOR (GWBAS)
.proc ColorStatement
    call TestForGraphics
    je TextColors

    ; Graphics: CL = the number of the value, 0 for the background and 1 for the palette, and SI = where it is kept.
    ; Two more values are taken and passed to the BIOS.
    mov cl, 0
    mov si, GraphicsColors
    cmp byte [ScreenMode], 6
    jne NextValue
    jmp IllegalFunctionCall
    NextValue:
    mov ch, [si]
    push si
    push cx
    call CurrentCharacter
    je NoValue
    cmp al, ','
    je SetValue                         ; left out: the old value
    call EvaluateByte
    pop cx
    mov ch, al
    push cx
    SetValue:
    pop cx
    push cx
    push bx
    mov bh, cl
    mov bl, ch
    cmp bh, 0
    jne CallBios
    cmp bl, 8
    jb CallBios
    or bl, $10                          ; a bright background
    CallBios:
    mov ah, $0B
    int $10
    pop bx
    call CurrentCharacter
    je KeepValue
    call GetNextCharacter               ; past the comma, zero = set at the end of the statement
    KeepValue:
    pop cx
    pop si
    mov [si], ch
    je GraphicsDone
    inc si
    inc cl
    cmp cl, 4
    jb NextValue
    GraphicsDone:
    mov byte [BlankAttribute], 0
    ret
    NoValue:
    pop cx
    pop si
    ret

    ; Text: DL = the border on the stack, and over it CL = the foreground and CH = the background.
    TextColors:
    push word [BorderColor]
    push word [ForegroundColor]
    cmp al, ','
    je ReadBackground
    call EvaluateByte
    cmp al, 32
    jae BadColor
    pop cx
    mov cl, al
    push cx
    call CurrentCharacter
    je SetColors
    ReadBackground:
    call CheckCharacter
    .byte ','
    cmp al, ','
    je ReadBorder
    call EvaluateByte
    cmp al, 16
    jb KeepBackground
    BadColor:
    jmp IllegalFunctionCall
    KeepBackground:
    pop cx
    mov ch, al
    push cx
    call CurrentCharacter
    je SetColors
    ReadBorder:
    call CheckCharacter
    .byte ','
    call EvaluateByte
    cmp al, 16
    jae BadColor
    pop cx
    pop dx
    mov dl, al
    push dx
    push cx

    ; Make the attribute in CH: blinking, three bits of background and four of foreground.
    SetColors:
    pop cx
    pop dx
    mov dh, cl
    and dh, $0F
    mov [ForegroundColor], cx           ; and BackgroundColor
    mov al, ch
    shl al, 1
    and al, $10
    or al, dl                           ; AL = the border, and in bit 4 the background's bit 3
    and ch, 7
    shl ch, 1
    shl ch, 1
    shl ch, 1
    shl ch, 1
    test cl, $10
    je JoinForeground
    or ch, $80                          ; a foreground of 16 or more blinks
    JoinForeground:
    or ch, dh
    push bx
    mov bl, al
    mov bh, 0
    and al, $0F
    mov [BorderColor], al
    mov [TextAttribute], ch
    mov [BlankAttribute], ch
    mov ah, $0B                         ; the BIOS sets the border's color
    int $10
    pop bx
    ret
.endproc

;; Runs `LOCATE line, column, cursor, start, stop`. A value that is left out keeps what it was, with three exceptions:
;; the start can't be left out before a stop, a start without a cursor value shows a hidden cursor again, and a start
;; without a stop changes the stop too.
;;
;; The cursor value is 0 to hide the cursor and another number to show it, and the start and the stop are the cursor's
;; scan lines. Without a stop, it is the same as the start.
;;
;; In: AL = the character at BX, BX = the text
;; Out: BX = the text after the statement
;; Errors: `Illegal function call` for a position off the screen, for line 25 while it shows the keys, and for a scan
;;     line above 31, and the errors of the expressions
;; Also: LOCATE (GWBAS)
.proc LocateStatement
    push word [CursorLine]              ; DL = the line, DH = the column
    cmp al, ','
    je ReadColumn
    call EvaluateByte
    or al, al
    je BadValue
    cmp al, 26
    jae BadValue
    mov ah, [KeyLineShown]
    or ah, ah
    je KeepLine
    cmp al, 25
    jae BadValue
    KeepLine:
    pop dx
    mov dl, al
    push dx
    call CurrentCharacter
    je Place
    ReadColumn:
    call CheckCharacter
    .byte ','
    cmp al, ','
    je ReadVisible
    call EvaluateByte
    or al, al
    je BadValue
    mov ah, [ScreenWidth]
    cmp ah, al
    jb BadValue
    pop dx
    mov dh, al
    push dx
    call CurrentCharacter
    je Place

    ; Read the cursor's values: CH = the first scan line, with bit 5 to hide it, and CL = the last.
    ReadVisible:
    push word [CursorLines]
    call CheckCharacter
    .byte ','
    cmp al, ','
    je ReadStart
    call EvaluateByte
    or al, al
    mov al, 0
    jne KeepVisible
    mov al, $20
    KeepVisible:
    pop cx
    or ch, al
    push cx
    call CurrentCharacter
    je SetShape
    jmps ReadStart
    BadValue:
    jmp IllegalFunctionCall
    ReadStart:
    call CheckCharacter
    .byte ','
    call EvaluateByte
    cmp al, 32
    jae BadValue
    pop cx
    and ch, $20
    or ch, al
    mov cl, al                          ; the stop, unless one follows
    push cx
    call CurrentCharacter
    je SetShape
    call CheckCharacter
    .byte ','
    call EvaluateByte
    cmp al, 32
    jae BadValue
    pop cx
    mov cl, al
    push cx
    SetShape:
    pop cx
    push cx
    and ch, $0F                         ; the hiding bit goes, and bit 4 of the first line with it
    mov [CursorLines], cx
    pop cx
    mov ah, 1
    int $10

    ; Move both cursors there. The BIOS counts from 0.
    Place:
    pop dx
    mov [CursorLine], dx
    xchg dh, dl
    dec dh
    dec dl
    push bx
    mov bh, [ActivePage]
    mov ah, 2
    int $10
    pop bx
    ret
.endproc

;; Shows the cursor at BASIC's position. It keeps the flags.
;;
;; Keeps: AX, BX, CX, DX
.proc ShowCursor
    push ax
    mov al, 0
    jmps SetCursorShape
.endproc

;; Hides the cursor, and puts it at BASIC's position. It keeps the flags.
;;
;; Keeps: AX, BX, CX, DX
.proc HideCursor
    push ax
    mov al, $20
    ; Falls into <SetCursorShape>.
.endproc

;; Sets the cursor's shape from <CursorLines>, or makes it a taller one from scan line 4 while <InsertMode> is on.
;;
;; Its caller has pushed the AX that it returns.
;;
;; In: AL = 0 to show the cursor, or $20 to hide it
;; Keeps: BX, CX, DX
.proc SetCursorShape
    pushf
    push cx
    push bx
    push ax
    call ReturnToCursor
    pop ax
    pop bx
    mov cx, [CursorLines]
    test byte [InsertMode], $FF
    je SetShape
    mov ch, 4
    SetShape:
    or ch, al                           ; bit 5 of the first line hides the cursor
    mov ah, 1
    int $10
    pop cx
    popf
    pop ax
    ret
.endproc
