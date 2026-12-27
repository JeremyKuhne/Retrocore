; retrocore: style=strict

;; Printing characters on the screen or to a file, new lines, reading a character from the keyboard or a file, the
;; check for Ctrl+Break, `INKEY$`, and the checks that the stack and the variables still have room.

;; Prints the character in AL on the current device: an open file, or the screen.
;;
;; With a file in use (<IsFileActive>), <PrintToFile> writes the character to it. On the screen, a tab prints spaces up
;; to the next multiple of 8 columns, other control characters go straight to <WriteOnScreen>, and any other character
;; starts a new line first when the column has reached <ScreenWidth>.
;;
;; In: AL = the character
;; Also: OUTDO (GWBAS)
.proc PrintCharacter
    int $B4                             ; a hook for Disk and Advanced BASIC
    lahf
    xchg al, ah
    push ax                             ; keep the character and the flags
    xchg al, ah
    push bx
    call IsFileActive                   ; is a file in use?
    je ToScreen
    jmp PrintToFile                     ; yes: write it, with AX and BX still stacked

    ToScreen:
    pop bx
    ; Falls into <PrintStackedCharacter>.
.endproc

.if VERSION >= 2
;; Prints a character that the caller has stacked, on the screen even when a file is in use.
;;
;; C1.00 handled a backspace here. Later versions leave it to the screen, and <SkipFailedStatement> uses the space.
;;
;; In: SP = at the character in the high byte and the flags in the low byte, then the return address
.proc PrintStackedCharacter
    pop ax
    xchg al, ah
    sahf                                ; AL = the character, and the flags as they were
    push cx
    lahf
    push ax                             ; AL again, for <SendToScreen>
    jmps PrintTab
.endproc

;; Ends the error trap and goes on after the statement that failed, for `RESUME NEXT`.
;;
;; In: BX = the text in the statement that failed
.proc SkipFailedStatement
    xor al, al
    mov [InErrorHandler], al            ; the trap routine has ended
    jmp DataStatement                   ; skip to the end of the statement
.endproc

;; The end of C1.00's code for a backspace, which this version's patch left; nothing uses it.
OldBackspace:
    .byte $19, $FE, $C8, $E8, $63, $23, $B0, $08
    .byte $EB, $38
.else
;; Prints a character that the caller has stacked, on the screen even when a file is in use.
;;
;; A backspace at the left edge of the screen is dropped.
;;
;; In: SP = at the character in the high byte and the flags in the low byte, then the return address
.proc PrintStackedCharacter
    pop ax
    xchg al, ah
    sahf                                ; AL = the character, and the flags as they were
    push cx
    lahf
    push ax                             ; AL again, for <SendToScreen>
    cmp al, 8                           ; a backspace?
    jne PrintTab
    call GetConsoleColumn               ; AL = the column, from 0
    or al, al
    je PrintTab::Done                   ; at the left edge: nothing to do
    dec al
    call SetConsoleColumn               ; does nothing: the screen keeps its own column
    mov al, 8
    jmps SendToScreen
.endproc
.endif

;; Prints a tab as spaces up to the next multiple of 8 columns, and passes other characters on.
;;
;; In: AL = the character, SP = at AX with it, then the caller's CX
.proc PrintTab
    cmp al, 9
    jne PrintWithinWidth

    NextSpace:
    mov al, ' '
    call PrintCharacter
    call GetConsoleColumn               ; AL = the column, from 0
    and al, 7
    jne NextSpace

    Done:
    pop ax
    sahf
    pop cx
    ret
.endproc

;; Starts a new line first when a printing character would go past the screen's width, then prints it.
;;
;; The screen moves on to the next line by itself after its last column, so the column seldom gets that far.
;;
;; In: AL = the character, SP = at AX with it, then the caller's CX
.proc PrintWithinWidth
    cmp al, ' '                         ; control characters don't move the column here
    jb SendToScreen
    mov al, [ScreenWidth]
    mov ch, al
    call GetConsoleColumn               ; AL = the column, from 0
    inc ch                              ; a width of 255 means no limit
    je CountCharacter
    dec ch
    cmp al, ch
    jne CheckNewLine
    call PrintNewLine                   ; at the edge: start a new line, zero set

    CheckNewLine:
    je SendToScreen                     ; zero is set only after a new line

    ; Count the character. The routine called here does nothing on the PC, since the screen keeps the column.
    CountCharacter:
    cmp al, $FF
    je SendToScreen
    inc al
    call SetConsoleColumn
    ; Falls into <SendToScreen>.
.endproc

;; Restores the stacked character and shows it on the screen.
;;
;; In: SP = at AX with the character in AL and the flags in AH, then the caller's CX
;; Out: AL = the character
.proc SendToScreen
    pop ax
    sahf
    pop cx
    lahf
    push ax
    pop ax
    sahf
    call WriteOnScreen

    Return:
    ret
.endproc

;; Reads a character from the file in use, or waits for a key when there is none.
;;
;; At the end of the file, which here is a program being loaded as text, it closes the file. Then a `CHAIN` goes on in
;; <FinishChainLoad>, a program to be run is started, and otherwise Ok is printed and a Return is returned, so that the
;; command loop sees an empty line.
;;
;; Out: AL = the character
;; Also: INCHR (GWBAS)
.proc ReadCharacter
    int $B5                             ; a hook for Disk and Advanced BASIC
    call IsFileActive
    je WaitForKey
    call ReadFileCharacter              ; carry at the end of the file
    jae SendToScreen::Return

    ; The end of the file: keep only the load flags in bits 7, 6 and 3, and close it.
    push cx
    push dx
    push bx
    mov al, [KeepFilesOpen]
    and al, $C8
    mov [KeepFilesOpen], al
    call CloseProgramFile
    pop bx
    pop dx
    pop cx

    mov al, [Chaining]
    or al, al
    je CheckRun
    jmp FinishChainLoad                 ; go on with the CHAIN

    CheckRun:
    mov al, [RunWhenLoaded]             ; nonzero to run the program
    or al, al
    je PromptAgain
    mov bx, NextStatement-ROM_BASE      ; where <ResetProgramState> returns to, with BX at the program's start
    push bx
    jmp ResetProgramState

    ;; Also: NORUNC (GWBAS)
    PromptAgain:
    push bx
    push cx
    push dx
    mov bx, OkText-ROM_BASE
    call PrintText
    pop dx
    pop cx
    mov al, $0D                         ; an empty line for the command loop
    pop bx
    ret
.endproc

;; Waits for a key.
;;
;; Out: AL = the key's character; 0 for a key without one, with its scan code in AH; or 3 for Ctrl+Break
.proc WaitForKey
    call ReadKey

    Return:
    ret
.endproc

;; Starts a new line on the screen, unless the cursor is at the start of one.
;;
;; Out: AL = 0
;; Also: CRDONZ (GWBAS)
.proc StartNewLine
    call GetConsoleColumn               ; AL = the column, from 0
    or al, al
    je WaitForKey::Return
    jmps PrintNewLine
.endproc

;; Ends a line of text with a zero and returns the address before <InputBuffer>. On the screen it also prints a new
;; line. Nothing in this ROM calls it.
;;
;; In: BX = where the line ends
;; Out: BX = <InputComma>, the byte before the line, AL = 0
;; Also: FININL (GWBAS)
.proc EndLine
    mov byte [bx], 0
    call IsFileActive
    mov bx, $01F6                       ; InputComma
    jne ResetColumn
    ; Falls into <PrintNewLine>.
.endproc

;; Prints a Return on the current device, which starts a new line there.
;;
;; Out: AL = 0, zero = set
;; Also: CRDO (GWBAS)
.proc PrintNewLine
    int $B6                             ; a hook for Disk and Advanced BASIC
    mov al, $0D
    call PrintCharacter
    ; Falls into <ResetColumn>.
.endproc

;; Marks the current device as being at column 0. It has nothing to do on the PC, where the screen keeps its column.
;;
;; Out: AL = 0, zero = set
;; Also: CRFIN (GWBAS)
.proc ResetColumn
    call IsFileActive
    je ResetScreenColumn
    xor al, al
    ret

    ResetScreenColumn:
    xor al, al
    call SetConsoleColumn               ; does nothing
    xor al, al
    ret
.endproc

;; Stops the program if Ctrl+Break has been pressed. <NextStatement> calls it before each statement.
;;
;; When it stops, it prints ^C and goes on in <StopStatement>, and does not return.
;;
;; In: BX = the text pointer, for `CONT`
.proc CheckForBreak
    int $B7                             ; a hook for Disk and Advanced BASIC
    mov al, [BreakPressed]              ; nonzero after Ctrl+Break
    or al, al
    jne Break
    ret

    Break:
    call WaitForKey                     ; AL = 3 and zero set, and the break is forgotten
    jne Stop
    call EchoControlCharacter           ; ^C and a new line, zero set

    Stop:
    jmp StopStatement
.endproc

;; Returns `INKEY$`: the key that is waiting, or an empty string when there is none.
;;
;; A key without a character gives a two-character string: a zero, then the key's scan code.
;;
;; In: BX = the text at `INKEY$`
;; Out: BX = the text after it, AccumulatorLow = the string's descriptor, ValueType = 3
;; Also: INKEY (GWBAS)
.proc InkeyFunction
.if VERSION >= 2
    call DropFinishedKeyText            ; past the token, and forget a function key's text that has run out
.else
    call GetNextCharacter               ; past the token
.endif
    push bx                             ; keep the text pointer
    call TestForKey                     ; is a key waiting?
    je EmptyString
    call WaitForKey
    or al, al
    jne OneCharacter

    ; A key without a character: AL = 0 and AH = its scan code, stored in that order.
    push ax
    mov al, 2
    call ReserveString
    mov bx, [DescriptorText]
    pop dx
    mov [bx], dx
    jmp MakeTemporary                   ; it pops the text pointer

    ;; Also: INKEY1 (GWBAS)
    OneCharacter:
    push ax
    call ReserveOneCharacter
    pop ax
    mov dl, al
    call ReturnOneCharacter             ; store it. This never comes back here: its return address is dropped.

    EmptyString:
    mov bx, $0006                       ; a zero byte serves as an empty string's descriptor
    mov [AccumulatorLow], bx
    mov al, 3                           ; a string
    mov [ValueType], al
    pop bx
    ret
.endproc

;; Checks that the stack has room for CL more words with 218 bytes to spare, and gives an error if not.
;;
;; In: CL = the number of words the caller is going to push
;; Out: CH = 0
;; Errors: Out of memory
;; Keeps: BX, CL, DX
;; Also: GETSTK (GWBAS)
.proc CheckStackRoom
    push bx
    mov bx, [StringsTop]                ; the lowest address the stack may use
    mov ch, 0
    add bx, cx
    add bx, cx                          ; plus two bytes for each word

    ; BX = $FF26 less that. Adding the stack pointer then carries when at least $DA (218) bytes are left.
    mov al, $26
    sub al, bl
    mov bl, al
    mov al, $FF
    sbb al, bh
    mov bh, al
    jb OutOfMemoryError                 ; too large even for the subtraction
    add bx, sp
    pop bx
    jae OutOfMemoryError

    Return:
    ret
.endproc

;; Reports `Out of memory` and empties the stack: all loops and subroutines are forgotten, which frees memory.
;;
;; Errors: Out of memory
;; Also: OMERR (GWBAS)
.proc OutOfMemoryError
    mov bx, [StackTop]
    dec bx                              ; keep the zero word at the bottom of the stack
    dec bx
    mov [StatementStack], bx            ; where the error resets the stack to

    ;; Reports `Out of memory`, and keeps the stack as it was when the statement started.
    ;; Also: OMERRR (GWBAS)
    Report:
    mov dx, ERROR_OUT_OF_MEMORY
    jmp ReportError
.endproc

;; Checks that memory is free up to BX: below the strings, after collecting the garbage in string space if needed.
;;
;; In: BX = the highest address that will be used
;; Errors: Out of memory, through <OutOfMemoryError::Report>
;; Keeps: BX, CX, DX
;; Also: REASON (GWBAS)
.proc CheckMemoryRoom
    cmp [StringsBottom], bx             ; the lowest string
    jae CheckStackRoom::Return
    push cx
    push dx
    push bx
    call CollectGarbage                 ; moves the strings in use together, at the top
    pop bx
    pop dx
    pop cx
    cmp [StringsBottom], bx
    jae CheckStackRoom::Return
    jmps OutOfMemoryError::Report
.endproc
