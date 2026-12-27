; retrocore: style=strict

;; The screen editor: it reads a line by letting the user move over the screen and change it, and takes the line back
;; from the screen's characters when Enter is pressed. The cursor's moves, scrolling, the table of line ends, the
;; actions of the editing keys, and the start of `EDIT` are here.
;;
;; A line of text can take several lines of the screen. <LineEnds> says for each screen line whether the text ends in
;; it or goes on in the next one. Positions are in BL (the line) and BH (the column), both counted from 1.

;; What <WriteOnScreen> does for the control characters $0A to $0D and $1C to $1F, in that order. The routines get the
;; cursor's line in BL and its column in BH.
CursorActions:
    .word ContinueScreenLine-ROM_BASE   ; $0A, line feed
    .word CursorHome-ROM_BASE           ; $0B
    .word ResetScreenLines-ROM_BASE     ; $0C, which <WriteOnScreen> handles before it looks here
    .word EndScreenLine-ROM_BASE        ; $0D, Return
    .word AdvanceCursor-ROM_BASE        ; $1C, cursor right
    .word CursorLeft-ROM_BASE           ; $1D
    .word CursorUp-ROM_BASE             ; $1E
    .word CursorDown-ROM_BASE           ; $1F

;; Moves the cursor right. After the last column it goes to the start of the next screen line, where the text goes on.
.proc AdvanceCursor
    mov bx, [CursorLine]
    call StepRight
    je LineFull

    Return:
    ret

    LineFull:
    jmps ContinueScreenLine
.endproc

;; Ends the text in the cursor's screen line and moves to the start of the next one, for a Return.
;;
;; In: BL = the cursor's line
;; Out: AL = 0 if the screen scrolled
.proc EndScreenLine
    mov al, 1
    jmps NextScreenLine
.endproc

;; Moves to the start of the next screen line, and lets the text go on there. A line feed does this too.
;;
;; In: BL = the cursor's line
;; Out: AL = 0 if the screen scrolled
.proc ContinueScreenLine
    mov al, $FF                         ; one more is 0, the mark of a line that goes on
    ; Falls into <NextScreenLine>.
.endproc

;; Marks the end of a screen line and moves to the start of the next one, scrolling up from the last one.
;;
;; In: AL = 1 if the text ends in this line, or $FF if it goes on, BL = the line
;; Out: AL = 0 if the screen scrolled
.proc NextScreenLine
    mov [LineEndKind], al
    inc al                              ; 2 or 0
    call SetLineEnd
    mov bh, 1
    call CursorDown                     ; zero set when there is no line below
    jne AdvanceCursor::Return
    call MoveCursor                     ; set the cursor
    call ScrollUp
    xor al, al

    Return:
    ret
.endproc

;; Moves the cursor down one line, unless it is on the last line that scrolls. From below that, it moves up to it.
;;
;; In: BL = the line, BH = the column
;; Out: BL = the new line, zero = set if there was no line below
.proc CursorDown
    mov al, [ScreenBottom]
    cmp al, bl
    je NextScreenLine::Return
    jae MoveDown
    mov bl, al                          ; from the line of the function keys
    xor al, al
    jmp MoveCursor                      ; it keeps the flags: zero set

    MoveDown:
    inc bl                              ; zero clear
    jmp MoveCursor
.endproc

;; Moves the cursor up one line, unless it is on the first one.
;;
;; In: BL = the line, BH = the column
;; Out: BL = the new line
.proc CursorUp
    mov al, [ScreenTop]
    cmp al, bl
    je NextScreenLine::Return
    mov al, 1
    cmp al, bl
    je NextScreenLine::Return
    dec bl
    jmp MoveCursor
.endproc

;; Moves the cursor right one column, unless it is in the last one.
;;
;; In: BL = the line, BH = the column
;; Out: BH = the new column, zero = set if the cursor was in the last column and stayed there
.proc StepRight
    mov al, [ScreenWidth]
    cmp al, bh
    je NextScreenLine::Return
    inc bh
    jmp MoveCursor                      ; it keeps the flags
.endproc

;; Moves the cursor to the top left corner. A line being typed starts there from now on.
;;
;; Out: BL = <ScreenTop>, BH = 1
.proc CursorHome
    mov bx, [ScreenTop]                 ; BL = the line
    mov bh, 1
    mov [InputStartLine], bx            ; the line and the column
    jmp MoveCursor
.endproc

;; Moves the cursor left. From the first column it goes to the last column of the line above.
.proc CursorLeft
    mov bx, [CursorLine]
    call StepLeft
    jne NextScreenLine::Return
    mov al, [ScreenWidth]
    mov bh, al
    jmps CursorUp
.endproc

;; Moves the cursor left one column, unless it is in the first one.
;;
;; In: BL = the line, BH = the column
;; Out: BH = the new column
.proc StepLeft
    mov al, 1
    cmp al, bh
    je NextScreenLine::Return
    dec bh
    jmp MoveCursor
.endproc

;; Scrolls the lines <ScreenTop> to <ScreenBottom> up by one, with their line ends and the start of the line being
;; typed. The last line becomes blank, and text ends in it.
.proc ScrollUp
    mov al, [ScreenTop]
    mov bh, al
    mov al, [ScreenBottom]
    mov bl, al
    sub al, bh
    jb NextScreenLine::Return           ; no lines at all
    inc al                              ; the number of lines
    push ax
    call ShiftLineEndsUp

    ; The start of the line being typed moves with its text, if it is among these lines.
    mov al, [InputStartLine]
    inc bl
    cmp al, bl
    dec bl                              ; it keeps carry
    jae Scroll                          ; the start is below
    cmp al, bh
    jb Scroll                           ; or above
    jne StoreStart
    mov al, 1                           ; it was on the first line and is gone: 0, less one below

    StoreStart:
    dec al
    mov [InputStartLine], al

    Scroll:
    pop ax
    dec al
    jne ScrollText
    jmp Return                          ; one line has nothing to scroll

    ScrollText:
    call ScrollLinesUp

    Return:
    ret
.endproc

;; Scrolls the lines <ScreenTop> to <ScreenBottom> down by one, with their line ends and the start of the line being
;; typed. The first line becomes blank, and text ends in it.
.proc ScrollDown
    mov al, [ScreenTop]
    mov bl, al
    mov al, [ScreenBottom]
    mov bh, al
    sub al, bl
    jb ScrollUp::Return                 ; no lines at all
    inc al                              ; the number of lines
    push ax
    call ShiftLineEndsDown

    ; The start of the line being typed moves with its text, if it is among these lines and not the last.
    mov al, [InputStartLine]
    cmp al, bl
    jb Scroll
    cmp al, bh
    js StoreStart
    jmp Scroll

    StoreStart:
    jne NextLine                        ; always taken: the last line has gone to Scroll
    mov al, $FF

    NextLine:
    inc al
    mov [InputStartLine], al

    Scroll:
    pop ax
    dec al
    je ScrollUp::Return                 ; one line has nothing to scroll
    jmp ScrollLinesDown
.endproc

;; Makes every screen line one where text ends, and moves the cursor to the top left corner, for a cleared screen. A
;; line being typed starts there from now on.
.proc ResetScreenLines
    mov bx, [ScreenTop]                 ; BL = the first line, BH = the last
    mov al, [LastTextLine]
    mov ch, al
    mov al, ch
    cmp al, bl                          ; neither may be past the last line for text
    jae CheckBottom
    mov bl, al

    CheckBottom:
    cmp al, bh
    jae CountLines
    mov bh, al

    CountLines:
    mov al, bh
    mov bh, 0
    sub al, bl
    inc al                              ; the number of lines

    ; Fill their line ends with the count, going down to 1. Only zero or not matters.
    mov dx, LineEnds-2                  ; plus the line number: the byte before the line's own
    push ax
    xchg bx, dx
    add bx, dx
    mov [bx], al
    inc bx

    NextLine:
    mov [bx], al
    inc bx
    dec al
    jne NextLine
    xchg bx, dx
    pop ax

    xor al, al
    mov [InputStartLine], al
    mov [InputStartColumn], al
    mov [InputEndColumn], al
    jmp CursorHome                      ; it sets <InputStartLine> and <InputStartColumn> again
.endproc

;; Moves the line ends up by one line, and lets text end in the last one.
;;
;; In: AL = the number of lines, BL = the last of them
;; Uses: AX, CX, DX, SI, DI
.proc ShiftLineEndsUp
    push ax                             ; count the lines on the stack
    call GetLineEnd                     ; DX = the last line's entry, AL = what it holds
    mov ch, 1                           ; the last line's new value
    mov cl, al

    NextLine:
    mov al, ch
    mov di, dx
    stosb                               ; store the value from the line below
    dec dx
    mov si, dx
    lodsb
    mov ch, cl                          ; this line's old value goes to the line above
    mov cl, al
    pop ax
    dec al
    jne More

    Return:
    ret

    More:
    push ax
    jmps NextLine
.endproc

;; Moves the line ends down by one line, and lets text end in the first one.
;;
;; In: AL = the number of lines, BL = the first of them
;; Uses: AX, CX, DX, SI, DI
.proc ShiftLineEndsDown
    push ax                             ; count the lines on the stack
    mov ch, 1                           ; the first line's new value
    call GetLineEnd                     ; DX = the first line's entry, AL = what it holds
    mov cl, al

    NextLine:
    mov al, ch
    mov di, dx
    stosb                               ; store the value from the line above
    inc dx
    mov si, dx
    lodsb
    mov ch, cl                          ; this line's old value goes to the line below
    mov cl, al
    pop ax
    dec al
    je ShiftLineEndsUp::Return
    push ax
    jmps NextLine
.endproc

;; Tells whether text ends in a screen line or goes on in the next one.
;;
;; In: BL = the line
;; Out: AL = its byte in <LineEnds>, DX = that byte's address, zero = set if the text goes on, carry = clear
;; Keeps: BX, CX
.proc GetLineEnd
    push bx
    mov dx, LineEnds
    mov bh, 0
    dec bl
    add bx, dx
    mov al, [bx]
    xchg bx, dx
    pop bx
    and al, al
    ret
.endproc

;; Records whether text ends in a screen line or goes on in the next one.
;;
;; In: AL = nonzero if it ends there, or 0 if it goes on, BL = the line
;; Out: DX = the line's address in <LineEnds>
;; Keeps: AL, BX, CX
.proc SetLineEnd
    push bx
    mov dx, LineEnds
    mov bh, 0
    dec bl
    add bx, dx
    mov [bx], al
    xchg bx, dx
    pop bx
    ret
.endproc

;; Reads a line for the command loop, from the file being loaded or from the screen.
;;
;; On the screen, the whole line that the cursor is in when Enter is pressed counts, so a line listed earlier can be
;; changed and entered again.
;;
;; Out: BX = <InputComma>, the byte before the line, carry = set if Ctrl+Break was pressed
;; Also: PINLIN (GWBAS)
.proc ReadProgramLine
    int $A6                             ; a hook for Disk and Advanced BASIC
    call ReadLineFromFile               ; it returns to our caller when a file is in use
    mov bx, [CursorLine]
    mov [InputStartLine], bx            ; the line and the column
    mov al, [ScreenWidth]
    inc al                              ; take the whole width of the screen line
    jmps EditScreenLine
.endproc

;; Prints "? " and reads a line for `INPUT`.
;;
;; Out: BX = <InputComma>, the byte before the line, carry = set if Ctrl+Break was pressed
;; Also: QINLIN (GWBAS)
.proc PromptAndReadLine
    mov al, '?'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    xor al, al
    mov [InputPromptFlag], al           ; nothing reads this
    ; Falls into <ReadInputLine>.
.endproc

;; Reads a line for `INPUT`, without the prompt before the cursor.
;;
;; Out: BX = <InputComma>, the byte before the line, carry = set if Ctrl+Break was pressed
;; Also: SINLIN (GWBAS)
.proc ReadInputLine
    int $A7                             ; a hook for Disk and Advanced BASIC
    call ReadLineFromFile               ; it returns to our caller when a file is in use
    mov bx, [CursorLine]
    mov [InputStartLine], bx            ; the line and the column, just after the prompt
    mov al, bh                          ; nothing typed yet
    ; Falls into <EditScreenLine>.
.endproc

.if VERSION >= 2
;; Lets the user type and edit on the screen until Enter or Ctrl+Break, and returns the line.
;;
;; C1.10 changed what counts as the typed line when the cursor leaves the screen line where it started: then that
;; screen line belongs to it from the start to the last column. C1.00 went by the columns the cursor had reached there.
;;
;; In: AL = the first value of <InputEndColumn>, InputStartLine = the cursor's line and column
;; Out: BX = <InputComma>, the byte before the line, carry = set if Ctrl+Break was pressed
;; Also: INLIN0 (GWBAS)
.proc EditScreenLine
    mov [InputEndColumn], al
    call ClearMarkedRow                 ; type over an "Ok" or another message
    dec bl
    je NextKey                          ; there is no line above the first
    mov al, 1                           ; the text above ends there, so a new one starts here
    call SetLineEnd

    NextKey:
    call ShowCursor                     ; show the cursor
    call InvertCursor                   ; draw it, in a graphics mode
    call ReadKey                        ; wait for a key
    call HideCursor                     ; hide the cursor
    call InvertCursor
    or al, al
    jne HaveKey
    call TranslateExtendedKey           ; a key without a character: AL = its control character, or 0

    ; Note how far the cursor has moved in the line where the typing started.
    HaveKey:
    push ax
    mov bx, [CursorLine]
    mov ah, [ScreenWidth]
    inc ah                              ; past the last column
    cmp bl, [InputStartLine]
    jne StoreEnd                        ; in another line: the start line counts to its last column
    cmp bh, [InputStartColumn]
    jae CheckEndColumn
    mov [InputStartColumn], bh          ; before the start: the line starts here now

    CheckEndColumn:
    cmp bh, [InputEndColumn]
    jbe DoKey
    mov ah, bh                          ; farther right than before

    StoreEnd:
    mov [InputEndColumn], ah

    DoKey:
    pop ax
    call HandleKey                      ; carry set for Enter and Ctrl+Break, zero set when the key is done
    jb ReturnTypedLine
    je NextKey
    call MakeRoom                       ; in insert mode
    call PrintCharacter
    jmps NextKey
.endproc

;; The end of C1.00's loop, which this version's patch left; nothing uses it.
OldKeyLoop:
    .byte $01, $E8, $93, $F9, $EB, $AD
.else
;; Lets the user type and edit on the screen until Enter or Ctrl+Break, and returns the line.
;;
;; In: AL = the first value of <InputEndColumn>, InputStartLine = the cursor's line and column
;; Out: BX = <InputComma>, the byte before the line, carry = set if Ctrl+Break was pressed
;; Also: INLIN0 (GWBAS)
.proc EditScreenLine
    mov [InputEndColumn], al
    call ClearMarkedRow                 ; type over an "Ok" or another message
    dec bl
    je NextKey                          ; there is no line above the first
    mov al, 1                           ; the text above ends there, so a new one starts here
    call SetLineEnd

    NextKey:
    call ShowCursor                     ; show the cursor
    call InvertCursor                   ; draw it, in a graphics mode
    call ReadKey                        ; wait for a key
    call HideCursor                     ; hide the cursor
    call InvertCursor
    cmp al, $1B                         ; Esc clears the line, as Ctrl+U does
    jne CheckExtended
    mov al, $15

    CheckExtended:
    or al, al
    jne HaveKey
    call TranslateExtendedKey           ; a key without a character: AL = its control character, or 0

    ; Note how far the cursor has moved in the line where the typing started.
    HaveKey:
    push ax
    mov bx, [InputStartLine]
    xchg bx, dx                         ; DL, DH = the start's line and column
    mov bx, [CursorLine]
    mov al, bl
    cmp al, dl
    jne DoKey                           ; in another line
    mov al, bh
    cmp al, dh
    jae CheckEndColumn
    mov [InputStartLine], bx            ; before the start: the line starts here now

    CheckEndColumn:
    mov al, [InputEndColumn]
    cmp al, bh
    jae DoKey
    mov al, bh                          ; farther right than before
    mov [InputEndColumn], al

    DoKey:
    pop ax
    call HandleKey                      ; carry set for Enter and Ctrl+Break, zero set when the key is done
    jb ReturnTypedLine
    je NextKey
    call MakeRoom                       ; in insert mode
    call PrintCharacter
    jmps NextKey
.endproc
.endif

;; Returns the line typed.
;;
;; In: AL = the key that ended it: 3 for Ctrl+Break, or $0D
;; Out: BX = <InputComma>, the byte before the line, carry = set for Ctrl+Break
.proc ReturnTypedLine
    cmp al, 3
    stc                                 ; carry is set only for 3. The zero flag stays.
    je PointToLine
    cmc

    PointToLine:
    mov bx, InputComma

    Return:
    ret
.endproc

;; Skips a semicolon after `INPUT` or `LINE INPUT`. This ROM does nothing else with it.
;;
;; In: BX = the text, AL = the character there
;; Out: BX = the text after the semicolon, or unchanged without one, AL = the character there
;; Also: SCNSEM (GWBAS)
.proc CheckSemicolon
    cmp al, ';'
    jne ReturnTypedLine::Return
    jmp GetNextCharacter
.endproc

;; Looks a key up in a table in the ROM.
;;
;; In: AL = the key, BX = the table, CL = its length
;; Out: sign = clear if the key was found, CL = the number of entries after it, BX = its address; otherwise sign = set,
;;     CL = $FF
;; Keeps: AL, CH, DX
.proc FindKey
    dec bx

    Next:
    inc bx
    dec cl
    js ReturnTypedLine::Return          ; the table has ended
    cs
    cmp al, [bx]
    jne Next
    ret                                 ; equal: sign clear
.endproc

.if VERSION >= 2
;; Does what an editing key asks for, or leaves the character to be printed.
;;
;; It goes on in the key's routine from <EditActions>, which gets the cursor's line in BL and its column in BH.
;;
;; In: AL = the key
;; Out: carry = set for Enter and Ctrl+Break, with AL = the key; otherwise zero = clear if AL is to be printed, or set
;;     if the key is done
.proc HandleKey
    mov bx, InsertEndingKeys-ROM_BASE
    mov cl, 14
    call FindKey
    jns EndInsert
    jmp FindAction

    EndInsert:
    push ax
    xor al, al
    mov [InsertMode], al                ; these keys end insert mode
    pop ax

    FindAction:
    mov bx, EditKeys-ROM_BASE
    mov cl, 12
    call FindKey
    jns HaveAction
    jmp PrintKey

    ; <FindKey> counted down, so CL is the index into <EditActions>, whose order is the reverse of the keys'.
    HaveAction:
    push ax
    mov al, cl
    or al, al
    rol al, 1                           ; two bytes for each address
    mov cl, al
    xor al, al
    mov ch, al
    mov bx, EditActions-ROM_BASE
    add bx, cx
    cs
    mov dl, [bx]
    inc bx
    cs
    mov dh, [bx]
    pop ax
    push dx                             ; return to the key's routine
    mov bx, [CursorLine]
    ret

    PrintKey:
    or al, al                           ; carry clear, and zero set only for a key without a meaning, 0
    ret
.endproc

;; The end of C1.00's test for control characters, which this version's patch left; nothing uses it.
OldControlTest:
    .byte $03, $22, $C0, $C3

;; Ends a program line that `EDIT` has shown, without a blank line when the text fills its last screen line.
;;
;; When it does, the cursor is already at the start of the next screen line, so it goes back to the last column first.
.proc EndListedLine
    mov bx, [CursorLine]
    cmp bh, 1
    jne SetPosition                     ; not at the start of a line
    dec bl
    call GetLineEnd                     ; does the text go on from the line above?
    jne EndLine
    mov bh, [ScreenWidth]

    SetPosition:
    call MoveCursor

    EndLine:
    jmp PrintNewLine
.endproc
.else
;; Does what an editing key asks for, or leaves the character to be printed.
;;
;; It goes on in the key's routine from <EditActions>, which gets the cursor's line in BL and its column in BH.
;; Control characters that neither edit nor move the cursor are dropped, except the bell. C1.10 prints them.
;;
;; In: AL = the key
;; Out: carry = set for Enter and Ctrl+Break, with AL = the key; otherwise zero = clear if AL is to be printed, or set
;;     if the key is done
.proc HandleKey
    mov bx, InsertEndingKeys-ROM_BASE
    mov cl, 14
    call FindKey
    jns EndInsert
    jmp FindAction

    EndInsert:
    push ax
    xor al, al
    mov [InsertMode], al                ; these keys end insert mode
    pop ax

    FindAction:
    mov bx, EditKeys-ROM_BASE
    mov cl, 12
    call FindKey
    jns HaveAction
    jmp PrintKey

    ; <FindKey> counted down, so CL is the index into <EditActions>, whose order is the reverse of the keys'.
    HaveAction:
    push ax
    mov al, cl
    or al, al
    rol al, 1                           ; two bytes for each address
    mov cl, al
    xor al, al
    mov ch, al
    mov bx, EditActions-ROM_BASE
    add bx, cx
    cs
    mov dl, [bx]
    inc bx
    cs
    mov dh, [bx]
    pop ax
    push dx                             ; return to the key's routine
    mov bx, [CursorLine]
    ret

    PrintKey:
    cmp al, ' '
    jb ControlCharacter

    Print:
    and al, al                          ; carry and zero clear
    ret

    ControlCharacter:
    cmp al, 7                           ; the bell
    je Print
    cmp al, 9                           ; a tab, though EditKeys has it already
    je Print
    cmp al, $0B                         ; Home
    je Print
    cmp al, $0C                         ; clear the screen
    je Print
    cmp al, $1C
    jb Drop
    cmp al, ' '                         ; $1C to $1F move the cursor
    jb Print

    Drop:
    xor al, al
    ; Falls into <NoFile>.
.endproc
.endif

;; Returns to <ReadLineFromFile>'s caller when no file is in use. In C1.00 it also ends <HandleKey>.
.proc NoFile
    ret
.endproc

;; The keys that end insert mode: those that leave the line or move the cursor, the ones that clear, and Del.
InsertEndingKeys:
    .byte $0D, $02, $06, $05, $03, $0B, $0C, $1C
    .byte $1D, $1E, $1F, $0E, $7F
.if VERSION >= 2
    .byte $1B
.else
    .byte $15
.endif

;; The editing keys. <EditActions> has their routines, in the reverse order.
EditKeys:
    .byte $09                           ; Tab
    .byte $0A                           ; Ctrl+Enter
    .byte $08                           ; Backspace
    .byte $12                           ; Ins
    .byte $02                           ; Ctrl+Left
    .byte $06                           ; Ctrl+Right
    .byte $05                           ; Ctrl+End
    .byte $03                           ; Ctrl+Break
    .byte $0D                           ; Enter
    .byte $0E                           ; End
    .byte $7F                           ; Del
.if VERSION >= 2
    .byte $1B                           ; Esc
.else
    .byte $15                           ; Ctrl+U, and Esc, which <EditScreenLine> turns into it
.endif

;; The routines of the keys in <EditKeys>, last key first.
;;
;; Each gets the key in AL and the cursor's line and column in BL and BH, and returns as <HandleKey> does.
EditActions:
    .word ClearLine-ROM_BASE            ; Esc
    .word DeleteKey-ROM_BASE            ; Del
    .word MoveToLineEnd-ROM_BASE        ; End
    .word FinishLine-ROM_BASE           ; Enter
    .word BreakLine-ROM_BASE            ; Ctrl+Break
    .word ClearToLineEnd-ROM_BASE       ; Ctrl+End
    .word NextWord-ROM_BASE             ; Ctrl+Right
    .word PreviousWord-ROM_BASE         ; Ctrl+Left
    .word ToggleInsertMode-ROM_BASE     ; Ins
    .word BackspaceKey-ROM_BASE         ; Backspace
    .word SplitLine-ROM_BASE            ; Ctrl+Enter
    .word TabKey-ROM_BASE               ; Tab

;; Reads a line from the file in use into <InputBuffer>, and returns to its caller's caller. Without a file it just
;; returns.
;;
;; Line feeds at the start of a line are skipped, and a line without a Return in 254 characters ends there.
;;
;; Out: with a file, BX = <InputComma>, the byte before the line, AL = 0, carry = clear
.proc ReadLineFromFile
    call IsFileActive
    je NoFile
    pop ax                              ; drop the return address
    mov ch, 254                         ; room for that many characters
    mov bx, InputBuffer

    NextCharacter:
    call ReadCharacter
    mov [bx], al
    cmp al, $0D
    je EndOfText
    cmp al, $0A
    jne Keep
    mov al, ch
    cmp al, 254                         ; a line feed as the first character?
    je NextCharacter

    Keep:
    inc bx
    dec ch
    jne NextCharacter
    dec ch

    EndOfText:
    xor al, al
    mov [bx], al
    mov bx, InputComma
    ret
.endproc

;; Handles Ctrl+Enter: goes on in the next screen line, within the same line of text. In insert mode the cursor stays.
;;
;; In insert mode it opens a new screen line below and fills the rest of this one with blanks, which pushes the text
;; from the cursor on into the new line. Otherwise the line feed is printed, and that moves the cursor.
;;
;; In: BL = the cursor's line, BH = its column
;; Out: AL = $0A to be printed with zero = clear, or AL = 0 with zero = set in insert mode, carry = clear
.proc SplitLine
    mov al, [InsertMode]
    or al, al
    je PrintLineFeed
    call GetLineEnd
    push ax                             ; whether the text ends in this line
    xchg bx, dx
    mov byte [bx], 0                    ; it goes on in the next one now
    xchg bx, dx
    inc bl
    call OpenRow
    mov al, [ScreenWidth]
    sub al, bh
    je MarkLines
    inc al                              ; as many blanks as there are columns from the cursor on

    NextBlank:
    push ax
    call MakeRoom                       ; insert a blank at the cursor
    pop ax
    dec al
    jne NextBlank

    MarkLines:
    mov bx, [CursorLine]
    call GetLineEnd                     ; DX = this line's entry
    pop ax
    mov cl, al
    xor al, al
    mov di, dx
    stosb                               ; the text goes on after this line
    inc dx
    mov al, cl
    mov di, dx
    stosb                               ; and the new line ends as this one did
    xor al, al
    ret

    PrintLineFeed:
    mov al, $0A
    or al, al
    ret
.endproc

;; Handles Enter: copies the line from the screen to <InputBuffer>, and moves the cursor below it.
;;
;; It takes all screen lines of the text that the cursor is in. When the first one is where the typing started, it
;; takes that one from <InputStartColumn> on, so that a prompt is left out, and when it is the only one, no farther
;; than the cursor has been. Spaces at the end of the line are dropped.
;;
;; In: BL = the cursor's line
;; Out: AL = $0D, BX = <InputComma>, carry = set
.proc FinishLine
    call FindLineStart
    mov dx, InputBuffer
    mov ch, 254                         ; room for that many characters
    mov al, [InputStartLine]
    cmp al, bl
    mov bh, 1                           ; from the first column to the last, for most lines
    mov al, [ScreenWidth]
    jne StoreLastColumn
    mov bx, [InputStartLine]            ; the start: the line and the column
    push dx
    call GetLineEnd
    pop dx
    mov al, [ScreenWidth]
    je StoreLastColumn                  ; the text goes on: to the last column
    mov al, [InputEndColumn]
    dec al

    ; From here on, <InputEndColumn> is the last column to copy.
    StoreLastColumn:
    mov [InputEndColumn], al
    call CopyScreenRow
    mov al, ch
    and al, al
    je CutSpaces                        ; no more room
    push dx
    call GetLineEnd
    pop dx
    jne CutSpaces                       ; the text ends here
    mov bh, 1
    inc bl
    mov al, [ScreenWidth]
    jmps StoreLastColumn

    ; Step back over the spaces at the end. The comma before <InputBuffer> stops this when the line is empty.
    CutSpaces:
    xchg bx, dx                         ; BX = past the last character, DL = the last screen line
    mov al, $FE
    sub al, dh
    mov dh, al                          ; a limit for nulls, which <CopyScreenRow> never stores
    dec bx

    NextBack:
    mov al, [bx]
    cmp al, ' '
    je StepBack
    or al, al
    jne EndText
    dec dh
    je EndText

    StepBack:
    dec bx
    jmps NextBack

    EndText:
    inc bx
    mov byte [bx], 0
    xchg bx, dx                         ; BL = the last screen line again
    mov al, $0D
    ; Falls into <LeaveLine>.
.endproc

;; Moves the cursor to the start of the screen line below the text, and tells the editor to return.
;;
;; In: AL = the key that ended the line, BL = the last screen line of the text
;; Out: AL = the key, BX = <InputComma>, carry = set
.proc LeaveLine
    push ax
    mov bh, 1
    call MoveCursor
    mov al, $0D
    call PrintCharacter
    mov bx, InputComma
    pop ax
    stc
    ret
.endproc

;; Handles Ctrl+Break: empties <InputBuffer> and moves the cursor below the text.
;;
;; In: BL = the cursor's line
;; Out: AL = 3, BX = <InputComma>, carry = set
.proc BreakLine
    xor al, al
    mov [InputBuffer], al

    FindEnd:
    call GetLineEnd                     ; look for the last screen line of the text
    jne HaveEnd
    inc bl
    jmps FindEnd

    HaveEnd:
    mov al, 3
    jmps LeaveLine
.endproc

;; Handles Tab: moves the cursor to the next multiple of 8 columns, or inserts blanks up to there in insert mode.
;;
;; The last column is as far as it goes.
;;
;; In: BL = the cursor's line, BH = its column
;; Out: zero = set, carry = clear
.proc TabKey
    mov al, bh
    dec al
    and al, $F8
    add al, 8
    inc al                              ; column 9, 17, 25 and so on
    mov ch, al
    mov al, [ScreenWidth]
    cmp al, ch
    jae HaveColumn
    mov ch, al

    HaveColumn:
    mov al, ch
    mov al, [InsertMode]
    or al, al
    mov al, ch
    jne InsertBlanks
    cmp al, bh
    je Done
    mov bh, al
    call MoveCursor

    Done:
    xor al, al

    Return:
    ret

    InsertBlanks:
    sub al, bh                          ; the number of blanks
    je Return

    NextBlank:
    push ax
    mov al, [BlankCharacter]
    call MakeRoom
    call PrintCharacter
    pop ax
    dec al
    jne NextBlank
    ret
.endproc

;; Handles Ins: turns insert mode on, or off again.
;;
;; Out: AL = 0, zero = set, carry = clear
.proc ToggleInsertMode
    mov al, [InsertMode]
    not al
    mov [InsertMode], al
    xor al, al
    ret
.endproc

;; Inserts a blank at the cursor when insert mode is on, to make room for a character.
;;
;; Keeps: AL, BX
.proc MakeRoom
    push bx
    mov bx, [CursorLine]
    push ax
    mov al, [InsertMode]
    or al, al
    je Skip
    call InsertBlank

    Skip:
    pop ax
    pop bx

    Return:
    ret
.endproc

;; Inserts a blank at a place on the screen, and moves the rest of the text right, over as many screen lines as it has.
;;
;; When the last screen line of the text is full, a new one is opened below it for the character that falls off.
;;
;; In: BL = the line, BH = the column
.proc InsertBlank
    mov al, [InputStartLine]
    cmp al, bl
    jne StartInsert
    push bx
    mov bx, InputEndColumn              ; the typed text gets a column longer, up to the screen's width
    inc byte [bx]
    mov al, [ScreenWidth]
    cmp al, [bx]
    jae LengthDone
    mov [bx], al

    LengthDone:
    pop bx

    StartInsert:
    mov al, [BlankCharacter]

    NextLine:
    mov cl, al                          ; insert this character
    call InsertIntoRow                  ; AL = the one that fell off
    jb LineBelow                        ; the text goes on in the line below
    je MakeRoom::Return                 ; only a blank fell off
    push ax
    xor al, al
    call SetLineEnd                     ; the text goes on in a new line
    inc bl
    call OpenRow
    pop ax
    dec bl

    LineBelow:
    inc bl                              ; put it at the start of the next line
    mov bh, 1
    jmps NextLine
.endproc

;; Handles Del: deletes the character at the cursor, by a backspace from the place after it.
;;
;; In the last column of a screen line where the text ends, it deletes the first character of the line below instead, a
;; mistake: <BackspaceKey> does not go back from there to another text.
;;
;; In: BL = the cursor's line, BH = its column
;; Out: AL = 0, zero = set, carry = clear
.proc DeleteKey
    push bx
    mov al, [ScreenWidth]
    cmp al, bh
    jne HaveLine
    mov bh, 0                           ; in the last column: the place after it is in the line below
    mov al, [LastTextLine]
    cmp al, bl
    jne LineBelow                       ; this test has no effect

    LineBelow:
    inc bl

    HaveLine:
    inc bh
    call BackspaceKey
    pop bx
    push bx
    call MoveCursor                     ; the cursor stays where it was
    xor al, al
    pop bx
    ret
.endproc

;; Handles Backspace: moves the cursor left, and deletes the character there.
;;
;; At the start of the text there is nothing to the left, so it deletes the character at the cursor.
;;
;; In: BL = the cursor's line, BH = its column
;; Out: AL = 0, zero = set, carry = clear
.proc BackspaceKey
    mov al, 1
    cmp al, bh
    je FirstColumn
    dec bh
    jmps HavePlace

    FirstColumn:
    push bx
    dec bl
    je Restore                          ; the first screen line
    mov al, [ScreenWidth]
    mov bh, al
    call GetLineEnd
    jne Restore                         ; the text above is another one
    pop si
    xchg bx, si
    push si                             ; use the last column of the line above

    Restore:
    pop bx

    HavePlace:
    call MoveCursor
    mov al, [InputStartLine]
    cmp al, bl
    jne CloseGap
    mov al, [InputEndColumn]            ; the typed text gets a column shorter
    dec al
    je CloseGap
    mov [InputEndColumn], al

    ; Move the rest of the text left, line by line. Each line's first character goes to the end of the line above.
    CloseGap:
    call DeleteFromRow                  ; BH = the last column
    push bx
    call GetLineEnd
    jne LastLine
    inc bl
    mov bh, 1
    call GetScreenCharacter
    pop si
    xchg bx, si
    push si                             ; BX = the last column, and the line below stacked
    call PutScreenCharacter
    pop bx
    jmps CloseGap

    LastLine:
    pop bx
    ; Falls into <RestoreCursor>.
.endproc

;; Puts the screen's cursor back at <CursorLine>, for an editing key that is done.
;;
;; Out: AL = 0, zero = set, carry = clear
.proc RestoreCursor
    call ReturnToCursor
    xor al, al
    ret
.endproc

.if VERSION >= 2
;; Handles End: moves the cursor after the last character of the text.
;;
;; It looks for the text's last screen line, but from <ScreenTop> it looks no farther. A test for the last line of the
;; screen may have been meant. If the last column is not blank, the cursor goes one past it.
;;
;; In: BL = the cursor's line
;; Out: AL = 0, zero = set, carry = clear
.proc MoveToLineEnd
    call GetLineEnd
    jne HaveLine
    mov al, [ScreenTop]
    cmp al, bl
    je HaveLine
    inc bl
    jmps MoveToLineEnd

    HaveLine:
    mov al, [ScreenWidth]
    mov bh, al
    mov al, [BlankCharacter]
    mov cl, al

    NextColumn:
    push cx
    call ReadCharacterAt                ; AL = the character there
    pop cx
    or al, al
    je Blank
    cmp al, cl
    je Blank

    PlaceCursor:
    inc bh
    call MoveCursor
    xor al, al
    ret

    Blank:
    dec bh
    je PlaceCursor                      ; all blank: the first column
    jmps NextColumn
.endproc
.else
;; Handles End: moves the cursor after the last character of the text.
;;
;; It looks for the text's last screen line, but from <ScreenTop> it looks no farther. A test for the last line of the
;; screen may have been meant. If the last column is not blank, the cursor goes one past it. When only the first
;; column has a character, the cursor stops on it instead of after it, which C1.10 corrects.
;;
;; In: BL = the cursor's line
;; Out: AL = 0, zero = set, carry = clear
.proc MoveToLineEnd
    call GetLineEnd
    jne HaveLine
    mov al, [ScreenTop]
    cmp al, bl
    je HaveLine
    inc bl
    jmps MoveToLineEnd

    HaveLine:
    mov al, [ScreenWidth]
    mov bh, al
    mov al, [BlankCharacter]
    mov cl, al

    NextColumn:
    push cx
    call ReadCharacterAt                ; AL = the character there
    pop cx
    dec bh
    je PlaceCursor                      ; the first column, whatever it holds
    or al, al
    je NextColumn
    cmp al, cl
    je NextColumn
    inc bh                              ; back to the character

    PlaceCursor:
    inc bh
    call MoveCursor
    xor al, al

    Return:
    ret
.endproc
.endif

;; Handles Esc: clears the whole text that the cursor is in, and moves the cursor to its start.
;;
;; In: BL = the cursor's line
;; Out: AL = 0, zero = set, carry = clear
.proc ClearLine
    call FindLineStart
    mov bh, 1
    call MoveCursor
    ; Falls into <ClearToLineEnd>.
.endproc

;; Handles Ctrl+End: clears from the cursor to the end of the text.
;;
;; In: BL = the cursor's line, BH = its column
;; Out: AL = 0, zero = set, carry = clear
.proc ClearToLineEnd
    push bx
    mov al, [BlankCharacter]
    call PutScreenCharacter
    pop bx
    inc bh
    mov al, [ScreenWidth]
    inc al
    cmp al, bh
    jne ClearToLineEnd
    call GetLineEnd
    jne RestoreCursor
    mov bh, 1                           ; the text goes on in the next line
    inc bl
    jmps ClearToLineEnd
.endproc

;; Handles Ctrl+Right: moves the cursor to the start of the next word, letters and digits after anything else.
;;
;; It stops at the end of the screen.
;;
;; Out: zero = set, carry = clear
.proc NextWord
.if VERSION >= 2
    mov byte [LineEndKind], 0
.else
    xor al, al
    mov [LineEndKind], al
.endif
    jmps LeaveWord

    ; First to the end of this word.
    InWord:
    call ReadCharacterInto              ; AL = the character there
    call IsAlphanumeric
    jb LeaveGap

    LeaveWord:
    call MoveForward
.if VERSION >= 2
    je NextWordDone::Return
.else
    je MoveToLineEnd::Return
.endif
    jmps InWord

    ; Then to the start of the next one.
    InGap:
    call ReadCharacterInto
    call IsAlphanumeric
    jae NextWordDone

    LeaveGap:
    call MoveForward
.if VERSION >= 2
    je NextWordDone::Return
.else
    je MoveToLineEnd::Return
.endif
    jmps InGap
.endproc

;; Tells <EditScreenLine> that a move by words is done.
;;
;; Out: AL = 0, zero = set, carry = clear
.proc NextWordDone
    xor al, al

    Return:
    ret
.endproc

;; Handles Ctrl+Left: moves the cursor to the start of the word before it, or of the word it is in.
;;
;; It stops at the top left corner.
;;
;; Out: zero = set, carry = clear
.proc PreviousWord
    xor al, al
    mov [LineEndKind], al
    jmps LeaveGap

    ; First back to a letter or digit.
    InGap:
    call ReadCharacterInto              ; AL = the character there
    call IsAlphanumeric
    jae LeaveWord

    LeaveGap:
    call MoveBackward
    je NextWordDone::Return
    jmps InGap

    ; Then back past the start of the word.
    InWord:
    call ReadCharacterInto
    call IsAlphanumeric
    jb PastStart

    LeaveWord:
    call MoveBackward
    je NextWordDone::Return
    jmps InWord

    PastStart:
    call MoveForward                    ; to its first character
    jmps NextWordDone
.endproc

;; Moves the cursor right, or to the start of the next line from the last column.
;;
;; Out: zero = clear, BL = the cursor's line, BH = its column, or zero = set at the end of the screen, where the cursor
;;     stays and BH is not its column
.proc MoveForward
    mov bx, [CursorLine]
    call StepRight
    jne NextWordDone::Return
    mov bh, 1
    jmp CursorDown
.endproc

;; Moves the cursor left, or to the last column of the line above from the first.
;;
;; Out: zero = clear, BL = the cursor's line, BH = its column, or zero = set at the top left corner, where the cursor
;;     stays and BH is not its column
.proc MoveBackward
    mov bx, [CursorLine]
    call StepLeft
    jne NextWordDone::Return
    mov al, [ScreenWidth]
    mov bh, al
    jmp CursorUp
.endproc

;; Finds the first screen line of a text.
;;
;; In: BL = one of its lines
;; Out: BL = the first one
;; Keeps: BH, CX
.proc FindLineStart
    dec bl
    je HaveStart                        ; there is no line above the first
    call GetLineEnd                     ; does the text go on from the line above?
    je FindLineStart

    HaveStart:
    inc bl
    ret
.endproc

;; Copies characters from a screen line to memory, as far as <InputEndColumn> and as there is room.
;;
;; In: BL = the line, BH = the first column, DX = where the characters go, CH = the room there
;; Out: DX = past the characters, CH = the room left
.proc CopyScreenRow
    push cx                             ; count the room on the stack

    NextColumn:
    mov al, [InputEndColumn]
    cmp al, bh
    jb Done
    call ReadCharacterInto              ; AL = the character there. It changes CX.
    call NullToSpace
    mov di, dx
    stosb
    inc dx
    pop si
    xchg bx, si
    push si                             ; BX = the stacked CX
    dec bh
    pop si
    xchg bx, si
    push si                             ; put it back. The flags stay.
    je Done
    inc bh                              ; the next column
    jmps NextColumn

    Done:
    pop cx
    ret
.endproc

;; Turns a null into a space, since the screen shows both as a blank.
;;
;; In: AL = the character
;; Out: AL = the character, or a space for a null
;; Keeps: BX, CX, DX
.proc NullToSpace
    or al, al
    jne Return
    mov al, ' '

    Return:
    ret
.endproc

;; Inserts a character into a screen line, and tells what to do with the one that falls off at its end.
;;
;; In: CL = the character, BL = the line, BH = the column
;; Out: AL = the character that fell off, carry = set if the text goes on in the next line; otherwise zero = set if the
;;     character was a blank
.proc InsertIntoRow
    call ShiftRowRight                  ; AL = CL = the character that fell off
    push ax
    call GetLineEnd
    je GoesOn
    pop ax
    and al, al                          ; a null, a space or the blank character
    je NullToSpace::Return
    cmp al, ' '
    je NullToSpace::Return
    mov al, [BlankCharacter]
    cmp al, cl
    je NullToSpace::Return
    mov al, cl
    and al, al                          ; carry and zero clear
    ret

    GoesOn:
    pop ax
    stc
    ret
.endproc

;; Deletes a character from a screen line: moves the ones after it left, and puts a blank in the last column.
;;
;; In: BL = the line, BH = the column
;; Out: BH = the last column
.proc DeleteFromRow
    mov al, [ScreenWidth]
    cmp al, bh
    je ClearLast
    inc bh

    NextColumn:
    call GetScreenCharacter
    push bx
    dec bh
    call PutScreenCharacter
    pop bx
    inc bh
    mov al, [ScreenWidth]
    inc al
    cmp al, bh
    jne NextColumn
    dec bh

    ClearLast:
    mov al, [BlankCharacter]
    call PutScreenCharacter
    ret
.endproc

;; Puts a character into a screen line, and moves the ones from there on right.
;;
;; In: CL = the character, BL = the line, BH = the column
;; Out: AL = CL = the character that fell off at the end
;; Keeps: BX
.proc ShiftRowRight
    push bx

    NextColumn:
    push cx
    call GetScreenCharacter
    pop cx
    push ax                             ; the character that was here
    mov al, cl
    call PutScreenCharacter
    pop ax
    mov cl, al                          ; it goes to the next column
    mov al, [ScreenWidth]
    inc al
    inc bh
    cmp al, bh
    jne NextColumn
    mov al, cl
    pop bx
    ret
.endproc

;; Makes a blank screen line, where text ends, by moving the lines from there on down.
;;
;; When the line is below the last one that scrolls, the whole screen scrolls up instead, and so does the cursor.
;;
;; In: BL = the line to open
;; Out: BL = the blank line, one less when the screen scrolled up
.proc OpenRow
    push bx
    mov al, [ScreenBottom]
    sub al, bl
    jb ScrollScreen
    je ClearRow                         ; the last line: nothing below to move

    ; Scroll down only the lines from here to <LastTextLine>, with <ScreenTop> and <ScreenBottom> changed for it.
    mov bx, [ScreenTop]                 ; both of them
    pop si
    xchg bx, si
    push si                             ; stack them, with BX = the line
    push bx
    mov al, bl
    mov [ScreenTop], al
    mov al, [LastTextLine]
    mov [ScreenBottom], al
    call ScrollDown
    pop bx
    pop si
    xchg bx, si
    push si
    mov [ScreenTop], bx                 ; put both back
    pop bx
    push bx

    ClearRow:
    mov bh, 1
    call BlankLine                      ; clear the line
    pop bx
    mov al, 1
    jmp SetLineEnd                      ; text ends there

    ScrollScreen:
    mov bx, [CursorLine]
    dec bl
    je CursorDone
    call MoveCursor                     ; the cursor moves up with the text

    CursorDone:
    call ScrollUp
    pop bx
    dec bl

    Return:
    ret
.endproc

;; Tests whether a character is a letter or a digit.
;;
;; In: AL = the character
;; Out: carry = clear for a letter or a digit
;; Keeps: AX, BX, CX, DX
.proc IsAlphanumeric
    cmp al, '0'
    jb OpenRow::Return
    cmp al, '9'+1
    jb Yes
    cmp al, 'A'
    jb OpenRow::Return
    cmp al, 'Z'+1
    jb Yes
    cmp al, 'a'
    jb OpenRow::Return
    cmp al, 'z'+1
    jb Yes
    stc
    ret

    ;; Also: ANYES (GWBAS)
    Yes:
    and al, al
    ret
.endproc

;; Clears the cursor's screen line if it holds the character $FF, which BASIC prints after Ok and other messages.
;;
;; So the user can type on the line of an old message without having it read as part of the text.
;;
;; Out: BL = the cursor's line
.proc ClearMarkedRow
    push bx
    mov bh, 1
    mov al, [ScreenWidth]
    mov ch, al                          ; count the columns

    NextColumn:
    push cx
    call ReadCharacterAt                ; AL = the character there
    pop cx
    cmp al, $FF
    je Clear
    inc bh
    dec ch
    jne NextColumn
    pop bx
    ret

    Clear:
    pop bx
    push bx
    mov bh, 1
    call BlankLine                      ; clear the line
    pop bx

    Return:
    ret
.endproc

;; Writes a character on the screen, through <WriteCharacterAt>. The cursor's place in <CursorLine> stays.
;;
;; In: AL = the character, BL = the line, BH = the column
.proc PutScreenCharacter
    jmp WriteCharacterAt
.endproc

;; Reads a character from the screen, through <ReadCharacterAt>.
;;
;; In: BL = the line, BH = the column
;; Out: AL = the character, AH = its attribute in a text mode
.proc GetScreenCharacter
    jmp ReadCharacterAt
.endproc

;; Starts `EDIT` on the line that had a syntax error, for <ReadyForCommand>, unless that was in direct mode.
;;
;; When it edits the line it doesn't return: <EditProgramLine> drops the return address.
;;
;; In: AL = 0
;; Out: LastError = 0, in direct mode, the only case where it returns
;; Also: ERREDT (GWBAS)
.proc EditErrorLine
    mov [LastError], al
    mov bx, [ErrorLine]                 ; the error's line
    or al, bh
    and al, bl
    inc al                              ; zero for line $FFFF, direct mode
    xchg bx, dx                         ; DX = the line
    je ClearMarkedRow::Return
    jmps EditProgramLine
.endproc

;; Stores the line typed for `AUTO`, through <EnterLine>, unless it is empty.
;;
;; In: DX = the line's number, zero = set if the line is empty
.proc EnterAutoLine
    mov bx, InputComma
    je ClearMarkedRow::Return
    stc                                 ; <EnterLine> takes carry from the stack: a line with a number
    pushf
    inc bx                              ; BX = <InputBuffer>
    jmp EnterLine
.endproc
