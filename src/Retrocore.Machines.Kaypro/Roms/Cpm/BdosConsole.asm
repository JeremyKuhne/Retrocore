; retrocore: style=strict
;; CP/M 2.2's BDOS: the console, and functions 1 to 11
;;
;; What the BDOS prints goes through <PrintToConsole>, but for the backspaces that rub a character out, and function 6.
;; It keeps the column for tabs, copies to the printer while Control-P has that on, and lets Control-S stop the screen.
;; <ReadLine> is the line editor behind the CCP's prompt.

;; Waits for a key: the one <CheckKey> has read already, if any.
;; Out: A = the character
;; Also: conin (DRICPM22)
.proc ReadKey
    ld hl,WaitingKey
    ld a,[hl]
    ld [hl],0
    or a
    ret nz
    jp BiosConsoleInput
.endproc

;; Waits for a key and echoes it, unless it is a control character that isn't shown.
;; Out: A = the character
;; Also: conech (DRICPM22)
.proc ReadKeyWithEcho
    call ReadKey
    call IsPrintable
    ret c
    push af
    ld c,a
    call PrintExpandingTabs
    pop af
    ret
.endproc

;; Tells whether a character can be printed as it is: anything from a space up, or a carriage return, line feed, tab or
;; backspace.
;; In: A = the character
;; Out: carry = set for any other control character
;; Keeps: A, BC, DE, HL
;; Also: echoc (DRICPM22)
.proc IsPrintable
    cp Ascii::CR
    ret z
    cp Ascii::LF
    ret z
    cp Ascii::HT
    ret z
    cp Ascii::BS
    ret z
    cp ' '
    ret
.endproc

;; Tells whether a key is waiting. Control-S isn't kept: it stops here until another key, where Control-C warm boots and
;; any other goes on.
;; Out: A = 1 when a key is waiting, else 0
;; Also: conbrk (DRICPM22)
.proc CheckKey
    ld a,[WaitingKey]
    or a
    jp nz,Waiting
    call BiosConsoleStatus
    and 1
    ret z
    call BiosConsoleInput
    cp Ascii::DC3
    jp nz,Keep

    ; Control-S: wait for another key.
    call BiosConsoleInput
    cp Ascii::ETX
    jp z,WarmBootJump
    xor a
    ret

    ;; Also: conb0 (DRICPM22)
    Keep:
    ld [WaitingKey],a

    ;; Also: conb1 (DRICPM22)
    Waiting:
    ld a,1
    ret
.endproc

;; Prints a character, keeping count of the column, and copies it to the printer while that is on. While
;; <MeasuringOnly> is set it only counts.
;; In: C = the character
;; Also: conout (DRICPM22)
.proc PrintToConsole
    ld a,[MeasuringOnly]
    or a
    jp nz,CountColumn

    ; A key pressed can stop the screen.
    push bc
    call CheckKey
    pop bc
    push bc
    call BiosConsoleOutput
    pop bc
    push bc
    ld a,[PrinterEcho]
    or a
    call nz,BiosListOutput
    pop bc

    ;; Also: compout (DRICPM22)
    CountColumn:
    ld a,c
    ld hl,Column
    cp Ascii::DEL
    ret z
    inc [hl]
    cp ' '
    ret nc

    ; A control character takes no column, a backspace gives one back, and a line feed starts again at 0.
    dec [hl]
    ld a,[hl]
    or a
    ret z
    ld a,c
    cp Ascii::BS
    jp nz,NotBackspace
    dec [hl]
    ret

    ;; Also: notbacksp (DRICPM22)
    NotBackspace:
    cp Ascii::LF
    ret nz
    ld [hl],0
    ret
.endproc

;; Prints a character, showing a control character as a caret and its letter.
;; In: C = the character
;; Also: ctlout (DRICPM22)
.proc PrintShowingControls
    ;; What makes a control character its letter.
    TO_LETTER = $40

    ld a,c
    call IsPrintable
    jp nc,PrintExpandingTabs
    push af
    ld c,'^'
    call PrintToConsole
    pop af
    or TO_LETTER
    ld c,a
    ; Falls into PrintExpandingTabs.
.endproc

;; Function 2, <BdosFunction::CONSOLE_OUTPUT>: prints a character, a tab as spaces up to the next column that is a
;; multiple of eight.
;; In: C = the character
;; Also: tabout (DRICPM22), func2 (DRICPM22)
.proc PrintExpandingTabs
    ;; A tab stop's columns, less one.
    TAB_MASK = 7

    ld a,c
    cp Ascii::HT
    jp nz,PrintToConsole

    ;; Also: tab0 (DRICPM22)
    NextSpace:
    ld c,' '
    call PrintToConsole
    ld a,[Column]
    and TAB_MASK
    jp nz,NextSpace
    ret
.endproc

;; Rubs out the character before the cursor on the screen: a backspace, a space and a backspace. The column doesn't
;; change.
;; Also: backup (DRICPM22)
.proc RubOut
    call PrintBackspace
    ld c,' '
    call BiosConsoleOutput
    ; Falls into PrintBackspace.
.endproc

;; Sends the console a backspace, leaving the column.
;; Also: pctlh (DRICPM22)
.proc PrintBackspace
    ld c,Ascii::BS
    jp BiosConsoleOutput
.endproc

;; Ends a line that is given up or shown again with a `#`, and moves to the column on the next where the line started.
;; Also: crlfp (DRICPM22)
.proc StartLineAgain
    ld c,'#'
    call PrintToConsole
    call NewLine

    ;; Also: crlfp0 (DRICPM22)
    NextSpace:
    ld a,[Column]
    ld hl,LineStartColumn
    cp [hl]
    ret nc
    ld c,' '
    call PrintToConsole
    jp NextSpace
.endproc

;; Starts a new line.
;; Also: crlf (DRICPM22)
.proc NewLine
    ld c,Ascii::CR
    call PrintToConsole
    ld c,Ascii::LF
    jp PrintToConsole
.endproc

;; Prints a text.
;; In: BC = the text, which ends with a dollar sign
;; Also: print (DRICPM22)
.proc PrintText
    ld a,[bc]
    cp '$'
    ret z
    inc bc
    push bc
    ld c,a
    call PrintExpandingTabs
    pop bc
    jp PrintText
.endproc

;; Function 10, <BdosFunction::READ_CONSOLE_BUFFER>: reads a line, with these editing keys, until a return or a line
;; feed or until the buffer is full.
;;
;; | Key | Does |
;; | --- | --- |
;; | Control-H (backspace) | Takes the last character off the screen and the line. |
;; | Rubout (DEL) | Takes the last character off the line and prints it again. |
;; | Control-E | Goes on at the start of the screen's next line; the line isn't changed. |
;; | Control-P | Turns copying to the printer on or off. |
;; | Control-X | Rubs the line out and starts again. |
;; | Control-U | Leaves the line on the screen with a `#`, and starts again on the next. |
;; | Control-R | Shows the line again on the next, without what was rubbed out. |
;; | Control-C | Warm boots, as a line's first character only. |
;;
;; While it runs, B is the characters so far, C the most the buffer holds, and HL the last one's address. Control-H
;; can't know how wide the last character is on the screen, a tab or a caret and letter being wider than one column, so
;; it measures the line without it, by "printing" with <MeasuringOnly> set, and rubs out the difference.
;; In: Parameter = the buffer: the most characters it holds, then a byte for how many were read and room for them,
;;      which this fills in
;; Also: read (DRICPM22), func10 (DRICPM22)
.proc ReadLine
    ld a,[Column]
    ld [LineStartColumn],a
    ld hl,[Parameter]
    ld c,[hl]
    inc hl
    push hl                         ; where the count goes
    ld b,0

    ;; Also: readnx (DRICPM22)
    NextKey:
    push bc
    push hl

    ;; Read a key, with BC and HL on the stack.
    ;; Also: readn0 (DRICPM22)
    ReadSaved:
    call ReadKey
    and $7F
    pop hl
    pop bc
    cp Ascii::CR
    jp z,EndLine
    cp Ascii::LF
    jp z,EndLine

    ; Control-H.
    cp Ascii::BS
    jp nz,NotBackspace
    ld a,b
    or a
    jp z,NextKey
    dec b
    ld a,[Column]
    ld [MeasuringOnly],a
    jp ShowLine

    ;; Also: noth (DRICPM22)
    NotBackspace:
    cp Ascii::DEL
    jp nz,NotRubout
    ld a,b
    or a
    jp z,NextKey
    ld a,[hl]
    dec b
    dec hl
    jp Echo

    ;; Also: notrub (DRICPM22)
    NotRubout:
    cp Ascii::ENQ
    jp nz,NotNewLine

    ; Control-E.
    push bc
    push hl
    call NewLine
    xor a
    ld [LineStartColumn],a
    jp ReadSaved

    ;; Also: note (DRICPM22)
    NotNewLine:
    cp Ascii::DLE
    jp nz,NotPrinter

    ; Control-P.
    push hl
    ld hl,PrinterEcho
    ld a,1
    sub [hl]
    ld [hl],a
    pop hl
    jp NextKey

    ;; Also: notp (DRICPM22)
    NotPrinter:
    cp Ascii::CAN
    jp nz,NotEraseLine

    ; Control-X.
    pop hl

    ;; Also: backx (DRICPM22)
    EraseNext:
    ld a,[LineStartColumn]
    ld hl,Column
    cp [hl]
    jp nc,ReadLine
    dec [hl]
    call RubOut
    jp EraseNext

    ;; Also: notx (DRICPM22)
    NotEraseLine:
    cp Ascii::NAK
    jp nz,NotNewStart

    ; Control-U.
    call StartLineAgain
    pop hl
    jp ReadLine

    ;; Also: notu (DRICPM22)
    NotNewStart:
    cp Ascii::DC2
    jp nz,Store

    ;; Control-R shows the line again, and Control-H comes here to measure it.
    ;; Also: linelen (DRICPM22)
    ShowLine:
    push bc
    call StartLineAgain
    pop bc
    pop hl
    push hl
    push bc

    ;; Also: rep0 (DRICPM22)
    ShowNext:
    ld a,b
    or a
    jp z,Shown
    inc hl
    ld c,[hl]
    dec b
    push bc
    push hl
    call PrintShowingControls
    pop hl
    pop bc
    jp ShowNext

    ;; HL is the last character's address, and BC is still on the stack.
    ;; Also: rep1 (DRICPM22)
    Shown:
    push hl
    ld a,[MeasuringOnly]
    or a
    jp z,ReadSaved

    ; It was measured: the column has the line's new end, and MeasuringOnly the old, so rub out the difference. That
    ; counts MeasuringOnly down to 0, which ends the measuring.
    ld hl,Column
    sub [hl]
    ld [MeasuringOnly],a

    ;; Also: backsp (DRICPM22)
    RubOutNext:
    call RubOut
    ld hl,MeasuringOnly
    dec [hl]
    jp nz,RubOutNext
    jp ReadSaved

    ;; Any other key goes in the line.
    ;; Also: notr (DRICPM22), rdecho (DRICPM22)
    Store:
    inc hl
    ld [hl],a
    inc b

    ;; Also: rdech1 (DRICPM22)
    Echo:
    push bc
    push hl
    ld c,a
    call PrintShowingControls
    pop hl
    pop bc
    ld a,[hl]
    cp Ascii::ETX
    ld a,b
    jp nz,CheckFull
    cp 1
    jp z,WarmBootJump

    ;; Also: notc (DRICPM22)
    CheckFull:
    cp c
    jp c,NextKey

    ;; Also: readen (DRICPM22)
    EndLine:
    pop hl
    ld [hl],b
    ld c,Ascii::CR
    jp PrintToConsole
.endproc

;; Function 1, <BdosFunction::CONSOLE_INPUT>: waits for a key and echoes it.
;; Out: ReturnValue = the character
;; Also: func1 (DRICPM22)
.proc ConsoleInputFunction
    call ReadKeyWithEcho
    jp ReturnA
.endproc

;; Function 3, <BdosFunction::READER_INPUT>: reads a character from the reader.
;; Out: ReturnValue = the character
;; Also: func3 (DRICPM22)
.proc ReaderInputFunction
    call BiosReaderInput
    jp ReturnA
.endproc

;; Function 6, <BdosFunction::DIRECT_CONSOLE_IO>: the console with nothing between: no echo, tabs, column or Control-S.
;; In: C = $FF to read a key, $FE for the console's status, or a character to print
;; Out: ReturnValue = the key, or 0 when none is waiting. For $FE, A = the BIOS's status, but the program gets 0
;; Also: func6 (DRICPM22)
.proc DirectConsoleFunction
    ld a,c
    inc a
    jp z,Input
    inc a
    jp z,BiosConsoleStatus
    jp BiosConsoleOutput

    ;; Also: dirinp (DRICPM22)
    Input:
    call BiosConsoleStatus
    or a
    jp z,LeaveBdos
    call BiosConsoleInput
    jp ReturnA
.endproc

;; Function 7, <BdosFunction::GET_IO_BYTE>.
;; Out: ReturnValue = <IoByte>
;; Also: func7 (DRICPM22)
.proc GetIoByteFunction
    ld a,[IoByte]
    jp ReturnA
.endproc

;; Function 8, <BdosFunction::SET_IO_BYTE>.
;; In: C = the new <IoByte>
;; Also: func8 (DRICPM22)
.proc SetIoByteFunction
    ld hl,IoByte
    ld [hl],c
    ret
.endproc

;; Function 9, <BdosFunction::PRINT_STRING>.
;; In: DE = the text, which ends with a dollar sign
;; Also: func9 (DRICPM22)
.proc PrintStringFunction
    ex de,hl
    ld c,l
    ld b,h
    jp PrintText
.endproc

;; Function 11, <BdosFunction::GET_CONSOLE_STATUS>.
;; Out: ReturnValue = 1 when a key is waiting, else 0
;; Also: func11 (DRICPM22)
.proc ConsoleStatusFunction
    call CheckKey
    ; Falls into ReturnA.
.endproc

;; Has the function return a byte.
;; In: A = the byte
;; Out: ReturnValue = the byte, in its low half
;; Keeps: A, BC, DE, HL
;; Also: staret (DRICPM22)
.proc ReturnA
    ld [ReturnValue],a
    ; Falls into ReturnToCaller.
.endproc

;; Returns. Functions 38 and 39, which CP/M 2.2 doesn't have, come here.
;; Keeps: A, BC, DE, HL
;; Also: funcret (DRICPM22), func38 (DRICPM22), func39 (DRICPM22)
.proc ReturnToCaller
    ret
.endproc

;; Has the function return 1: the end of a file, or no room for another extent.
;; Out: A = 1, ReturnValue = 1
;; Also: setlret1 (DRICPM22)
.proc ReturnOne
    ld a,1
    jp ReturnA
.endproc

; The console's data.

;; While it isn't 0, <PrintToConsole> only counts columns. <ReadLine> also keeps a column in it.
;; Also: compcol (DRICPM22)
MeasuringOnly:
    .byte 0

;; The column where the line being read started.
;; Also: strtcol (DRICPM22)
LineStartColumn:
    .byte 0

;; The console's column, from 0.
;; Also: column (DRICPM22)
Column:
    .byte 0

;; 1 while what is printed goes to the printer too.
;; Also: listcp (DRICPM22)
PrinterEcho:
    .byte 0

;; A key that <CheckKey> has read, or 0.
;; Also: kbchar (DRICPM22)
WaitingKey:
    .byte 0

;; The program's stack pointer.
;; Also: entsp (DRICPM22)
CallerStack:
    .res 2

    .res STACK_LEVELS * 2

;; The top of the BDOS's stack.
;; Also: lstack (DRICPM22)
BdosStack:

; What the console and the files share.

;; The user number.
;; Also: usrcode (DRICPM22)
UserNumber:
    .byte 0

;; The current drive, 0 for A:.
;; Also: curdsk (DRICPM22)
SelectedDrive:
    .byte 0

;; The function's parameter, DE: for the file functions, the FCB's address.
;; Also: info (DRICPM22)
Parameter:
    .res 2

;; What the function returns. Its low byte is most functions' result.
;; Also: aret (DRICPM22), lret (DRICPM22)
ReturnValue:
    .res 2
