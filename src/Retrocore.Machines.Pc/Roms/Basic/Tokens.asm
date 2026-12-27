; retrocore: style=strict

;; Entering a program line: turning the text typed into tokens, putting the line into the program or running it, linking
;; the program's lines, and finding a line by its number.

;; Tokenizes the line at BX, runs it when it has no line number, and otherwise puts it into the program.
;;
;; The line replaces the one with that number, or is inserted before the next higher one. A number alone deletes its
;; line, with an `Undefined line number` error when there is none. A protected program (<CheckProtection>) can't be
;; changed. The program's line pointers are made line numbers again first (<RestoreLineNumbers>), and the variables are
;; cleared after (<ResetProgramState>). It does not return: it ends in <RunDirectStatement> or <CommandLoop>.
;;
;; In: BX = the line, past any line number, DX = the line number, the stack = the flags, carry set when there is a line
;;     number
;; Also: EDENT (GWBAS)
.proc EnterLine
    push dx
    call Tokenize                       ; CX = the line's length in the program
    pop dx
    popf                                ; carry when there is a line number
    mov [StatementText], bx             ; for an error in a direct statement
    int $8C                             ; a hook for Disk and Advanced BASIC
    jb HasNumber
    jmp RunDirectStatement              ; no number: run it
    HasNumber:
    push dx                             ; the line number
    push cx                             ; and the length
    call CheckProtection                ; a protected program can't be changed
    call GetNextCharacter
    or al, al                           ; zero when only the number was typed
    pushf
    mov [DotLine], dx
    call FindLine                       ; CX = its place, BX = the line after it
    jb ToLineNumbers                    ; the line exists
    popf
    pushf
    jne NewLine
    jmp UndefinedLine                   ; there is no line to delete
    ;; Also: LXISTS (GWBAS)
    NewLine:
    or al, al                           ; carry clear: no old line

    ;; Also: INONLY (GWBAS), LEXIST (GWBAS)
    ToLineNumbers:
    push cx
    pushf
    push bx
    call RestoreLineNumbers             ; make line pointers line numbers again
    pop bx
    popf
    pop cx
    push cx                             ; the place to insert
    jae PlaceLine
    call RemoveText                     ; delete the old line, from CX up to BX
    ;; Also: NODEL (GWBAS)
    PlaceLine:
    pop dx                              ; DX = the place to insert
    popf                                ; zero when only the number was typed
    push dx                             ; where LinkFromLine starts
    je ProgramChanged
    pop dx
    mov al, [Chaining]                  ; while CHAINing, keep the strings
    or al, al
    jne MakeRoom
    mov bx, [StringsTop]                ; drop the strings, so MoveBlockUp has the room
    mov [StringsBottom], bx

    ;; Also: LEVFRE (GWBAS)
    MakeRoom:
    mov bx, [VariablesStart]            ; the program's end
    pop si                              ; BX = the line's length, and the end goes on the stack
    xchg bx, si
    push si
    pop cx                              ; CX = the old end
    push bx                             ; the length
    add bx, cx                          ; BX = the new end
    push bx                             ; the new end
    call MoveBlockUp                    ; move the rest of the program up
    pop bx
    mov [VariablesStart], bx
    xchg bx, dx                         ; BX = the new line
    mov [bx], bh                        ; a link that is not zero, so LinkFromLine goes on
    pop cx                              ; CX = the length
    pop dx                              ; DX = the line number
    push bx                             ; where LinkFromLine starts

    ; Store the line number, then copy the tokens and their zero byte after it.
    inc bx
    inc bx
    mov [bx], dx
    inc bx
    inc bx
    mov dx, CrunchBuffer
    dec cx                              ; less the link and number
    dec cx
    dec cx
    dec cx

    ;; Also: MLOOPR (GWBAS)
    CopyProgramByte:
    mov si, dx
    lodsb
    mov [bx], al
    inc bx
    inc dx
    dec cx
    mov al, cl
    or al, ch
    jne CopyProgramByte
    ; Falls into <ProgramChanged>.
.endproc

;; Finishes a change to the program, as <FinishProgramChange> does. `DELETE` ends here too.
;;
;; In: SP = at the address of the first line whose link may be wrong
.proc ProgramChanged
    int $8D                             ; a hook for Disk and Advanced BASIC
    ; Falls into <FinishProgramChange>.
.endproc

;; Finishes a change to the program: relinks the lines from the one changed, clears the variables and goes back to
;; <CommandLoop>.
;;
;; <ResetProgramState> stops the use of a file, so <ActiveFile> is kept while it runs: a program that is being loaded as
;; text comes through here for each line.
;;
;; In: SP = at the address of the first line whose link may be wrong
;; Also: FINI (GWBAS), EDTXIT (GWBAS)
.proc FinishProgramChange
    pop dx                              ; the first line whose link may be wrong
    call LinkFromLine
    mov bx, [ActiveFile]                ; keep the file being read
    mov [Work2], bx
    call ResetProgramState              ; clear the variables
    int $8E                             ; a hook for Disk and Advanced BASIC
    mov bx, [Work2]
    mov [ActiveFile], bx
    jmp CommandLoop
.endproc

;; Rebuilds the links of all the program's lines, as <LinkFromLine> does.
;;
;; Out: BX = the second byte of the zero link that ends the program
;; Also: LINKER (GWBAS)
.proc LinkProgram
    mov bx, [ProgramStart]
    xchg bx, dx
    ; Falls into <LinkFromLine>.
.endproc

;; Rebuilds the links of the program's lines from the line at DX to the end.
;;
;; A line is the next line's address, the line number, the tokens and a zero byte. A line's end is found by stepping
;; over each constant with <GetNextCharacter>, so that a zero byte in a number does not end the line.
;;
;; In: DX = the first line to relink
;; Out: BX = the second byte of the zero link that ends the program
;; Also: CHEAD (GWBAS)
.proc LinkFromLine
    mov bh, dh
    mov bl, dl
    mov al, [bx]                        ; a zero link ends the program
    inc bx
    or al, [bx]
    jne LinkThisLine
    ; Falls into <LineWalkDone>.
.endproc

;; Returns, for <LinkFromLine> and <NextProgramLine>.
.proc LineWalkDone
    ret
.endproc

;; Finds the end of one line for <LinkFromLine>, and stores the address after it as the line's link.
;;
;; In: BX = the second byte of the line's link, DX = the line
.proc LinkThisLine
    inc bx                              ; skip the line number
    inc bx

    ;; Also: CZLOOP (GWBAS)
    NextLinkByte:
    inc bx
    mov al, [bx]

    ;; Also: CZLOO2 (GWBAS)
    SkipLinkedConstant:
    or al, al
    je StoreLink
    cmp al, $20
    jae NextLinkByte                    ; a character or a token
    cmp al, $0B                         ; OCTAL_CONSTANT
    jb NextLinkByte                     ; a tab or a line feed
    call CurrentCharacter               ; take in the constant
    call GetNextCharacter               ; and step past it
    jmps SkipLinkedConstant

    ;; Also: CZLIN (GWBAS)
    StoreLink:
    inc bx                              ; BX = the next line
    xchg bx, dx                         ; BX = this line, DX = the next
    mov [bx], dx
    jmps LinkFromLine
.endproc

;; Reads a line range (n, n-, -n, n-m or nothing) for `LIST` and `DELETE`, then finds its first line.
;;
;; A period is the current line (<ReadLineOrDot>). A comma may end the range too, for a file name after it.
;;
;; In: BX = the text, at the range, AL = its first character, zero = set when the statement ends there
;; Out: DX = the first line number, the stack = the last line number, 65530 when it is open, Work = the text after the
;;     range, CX, BX, carry = the first line, as <FindLine> gives it
;; Errors: Syntax error after the range
;; Also: SCNLIN (GWBAS)
.proc ReadLineRange
    mov dx, 0                           ; from the start
    push dx
    je ToLastLine                       ; no range: list it all
    cmp al, ','
    je ToLastLine
    pop dx
    call ReadLineOrDot                  ; DX = the first line number
    push dx
    je SingleLine                       ; one line: DX is the last one too
    cmp al, ','
    je SingleLine
    call CheckCharacter                 ; otherwise a minus sign must follow
    .byte TOKEN_MINUS
    je ToLastLine                       ; n-: to the end
    cmp al, ','

    ;; Also: ALLLST (GWBAS)
    ToLastLine:
    mov dx, $FFFA                       ; 65530: to the end
    je CheckRangeEnd
    call ReadLineOrDot                  ; DX = the last line number
    CheckRangeEnd:
    je SingleLine
    cmp al, ','
    je SingleLine
    jmp SyntaxError

    ;; Also: SNGLIN (GWBAS)
    SingleLine:
    mov [Work], bx
    xchg bx, dx                         ; BX = the last line number
    pop dx                              ; DX = the first
    ; Falls into <PushAndFindLine>.
.endproc

;; Leaves BX on the stack under the return address, then finds the line DX (<FindLine>).
;;
;; In: BX = the word to leave on the stack, DX = the line number
;; Out: the stack = BX, CX, BX, carry, zero = as <FindLine> gives them
;; Also: FNDLN1 (GWBAS)
.proc PushAndFindLine
    pop si
    xchg bx, si
    push si
    push bx
    ; Falls into <FindLine>.
.endproc

;; Finds the program line whose number is in DX.
;;
;; In: DX = the line number
;; Out: carry = set when found: CX = the line, BX = the next line, zero = set. Else CX = the first line with a higher
;;     number, BX = the line after that, zero = clear, or, past the program's last line, CX = BX = the zero link that
;;     ends it, zero = set
;; Keeps: DX
;; Also: FNDLIN (GWBAS)
.proc FindLine
    mov bx, [ProgramStart]
    ; Falls into <NextProgramLine>.
.endproc

;; Finds the program line whose number is in DX as <FindLine> does, from the line at BX.
;;
;; In: DX = the line number, BX = the line to start with
;; Out: CX, BX, carry, zero = as <FindLine> gives them
;; Keeps: DX
;; Also: LOOP (GWBAS)
.proc NextProgramLine
    mov cx, bx                          ; CX = this line
    mov al, [bx]                        ; a zero link ends the program
    inc bx
    or al, [bx]
    lahf
    dec bx
    sahf
    je LineWalkDone
    inc bx
    inc bx
    mov bx, [bx]                        ; BX = its number
    cmp bx, dx
    mov bx, cx
    mov bx, [bx]                        ; BX = the next line
    cmc
    je LineWalkDone                     ; equal: carry set
    cmc
    jae LineWalkDone                    ; past it: carry clear
    jmps NextProgramLine
.endproc

;; Turns the line at BX into tokens in <CrunchBuffer>: reserved words become tokens and numbers binary constants.
;;
;; Text in quotation marks, after `REM` or an apostrophe, and in a `DATA` statement stays as typed. A number is a line
;; number after a word in <LineNumberTokens> (<NumberMode> = 1), stored as <LINE_NUMBER> and two bytes, and otherwise a
;; constant: <SMALL_INTEGER> and up for 0 to 9, <SHORT_INTEGER> and a byte for 10 to 255, then $1C, $1D and $1F with 2,
;; 4 and 8 bytes for other integers, single and double precision. Digits in a variable's name (<NumberMode> = $FF) stay
;; digits. Characters from $80 up are dropped outside such text.
;;
;; In: BX = the line, ending in a zero byte
;; Out: BX = <CrunchBuffer>-1, CX = the line's length in the program: the bytes stored plus 5, for its zero byte, link
;;     and line number. Three zero bytes follow the line in <CrunchBuffer>.
;; Errors: Line buffer overflow when <CrunchBuffer> fills
;; Also: CRUNCH (GWBAS)
.proc Tokenize
    xor al, al
    mov [NumberMode], al                ; numbers are constants
    mov [TokenizeState], al             ; look for reserved words
    int $8F                             ; a hook for Disk and Advanced BASIC
    mov cx, $013B                       ; CX = the room left, 315 bytes
    mov dx, CrunchBuffer                ; DX = where the next byte goes
    ; Falls into <NextTextByte>.
.endproc

;; Goes on with the next character of the line for <Tokenize>.
;;
;; In: BX = the text, DX = where the next byte goes in <CrunchBuffer>, CX = the room left
;; Also: KLOOP (GWBAS)
.proc NextTextByte
    mov al, [bx]
    or al, al
    jne CrunchByte
    ; Falls into <FinishCrunching>.
.endproc

;; Ends the line in <CrunchBuffer> for <Tokenize>, and returns from it.
;;
;; The first zero ends the line. The other two are a zero link, so that a direct statement ends like a program.
;; Also: CRDONE (GWBAS)
.proc FinishCrunching
    mov bx, $0140                       ; CX = 320 less the room left, so the bytes stored plus 5
    mov al, bl
    sub al, cl
    mov cl, al
    mov al, bh
    sbb al, ch
    mov ch, al
    mov bx, CrunchBuffer-1              ; a statement starts one byte before its text
    xor al, al
    mov di, dx
    stosb
    inc dx
    mov di, dx
    stosb
    inc dx
    mov di, dx
    stosb
    ret
.endproc

;; Picks what to do with a character that is not the line's end: copy it, or look for a word or a number.
;;
;; In: AL = the character, BX = the text at it
;; Also: NCRDON (GWBAS)
.proc CrunchByte
    cmp al, '"'
    jne NotQuote
    jmp StartString                     ; copy a string as typed
    NotQuote:
    cmp al, ' '
    je StoreAndTestColon
    mov al, [TokenizeState]             ; not zero in DATA: copy as typed
    or al, al
    mov al, [bx]
    je CrunchCharacter
    ; Falls into <StoreAndTestColon>.
.endproc

;; Stores the character or token in AL, and sets how to go on: a colon ends a `DATA` statement, `DATA` starts one, and
;; `REM` copies the rest of the line.
;;
;; In: AL = the character or token, BX = the text at it, or at a word's last character, DX and CX as in <NextTextByte>
;; Also: STUFFH (GWBAS)
.proc StoreAndTestColon
    inc bx
    push ax
    call StoreCrunchByte
    pop ax
    sub al, ':'                         ; a colon: look for words again
    je SetCopyState
    cmp al, TOKEN_DATA-':'
    jne NotData
    mov al, 1                           ; DATA: copy as typed

    ;; Also: COLIS (GWBAS)
    SetCopyState:
    mov [TokenizeState], al
    mov [NumberMode], al

    ;; Also: NODATT (GWBAS)
    NotData:
    sub al, TOKEN_REM-':'
    jne NextTextByte
    push ax                             ; REM: copy up to a zero, the line's end
    ; Falls into <CopyUntil>.
.endproc

;; Copies the text for <Tokenize> up to a terminator or the line's end.
;;
;; The byte that equals the terminator is stored by <StoreAndTestColon>, and tokenizing goes on after it.
;;
;; In: BX = the text, the stack = a word with the terminator in its low byte
;; Also: STR1 (GWBAS)
.proc CopyUntil
    mov al, [bx]
    or al, al
    pop ax
    je FinishCrunching
    cmp al, [bx]
    je StoreAndTestColon
    ; Falls into <StartString>.
.endproc

;; Copies one character whatever it is, then goes on with <CopyUntil>. A string starts here with its quotation mark.
;;
;; In: AL = the terminator, BX = the text
;; Also: STRNG (GWBAS)
.proc StartString
    push ax                             ; AL = the terminator
    mov al, [bx]
    ; Falls into <CopyStringByte>.
.endproc

;; Stores the byte in AL, steps past the text's character, and goes on with <CopyUntil>.
;;
;; In: AL = the byte, BX = the text at the character that it stands for, the stack = the terminator
;; Also: STRNG2 (GWBAS)
.proc CopyStringByte
    inc bx
    call StoreCrunchByte
    jmps CopyUntil
.endproc

.if VERSION >= 2
;; Looks at a character outside strings and `DATA`: a question mark, a letter, or something else.
;;
;; `GO TO` and `GO SUB` are matched here. After `GO` and a space <GetNextCharacter> steps over one character and any
;; spaces after it. So `GO SUB` with one space goes on with "UB" (<UbSuffix>), while `GO TO` with one space is left to
;; its own entry in <WordsG>. With more spaces `GO TO` matches <ToWord>. C1.00 then stores `GOSUB`'s token for it by
;; mistake.
;;
;; In: AL = the character, BX = the text at it
;; Also: NTDATA (GWBAS)
.proc CrunchCharacter
    inc bx
    or al, al
    js NextTextByte                     ; drop a character from $80 up
    dec bx
    cmp al, '?'                         ; ? for PRINT
    mov al, TOKEN_PRINT
    push dx                             ; kept under the token for StoreWithMode
    push cx
    jne NotQuestion
    jmp CheckLineToken
    NotQuestion:
    mov dx, OperatorCharacters-ROM_BASE ; not used: TryOperator sets it again
    call ReadUppercase
    call IsLetter                       ; carry when not a letter
    jae IsWord
    jmp TryNumber
    IsWord:
    push bx
    mov dx, GoSpace-ROM_BASE            ; GO TO and GO SUB may have spaces after GO
    call MatchWord
    jne TryReservedWord
    call GetNextCharacter               ; skip a character and any spaces
    mov dx, ToWord-ROM_BASE
    call MatchWord
    mov al, TOKEN_GOTO
    jne TryGoSub
    jmps StoreGoToken                   ; C1.10 mended this jump
.endproc

;; The byte left by the shorter jump before it. It is never run.
UnusedNop:
    .byte $90
.else
;; Looks at a character outside strings and `DATA`: a question mark, a letter, or something else.
;;
;; `GO TO` and `GO SUB` are matched here. After `GO` and a space <GetNextCharacter> steps over one character and any
;; spaces after it. So `GO SUB` with one space goes on with "UB" (<UbSuffix>), while `GO TO` with one space is left to
;; its own entry in <WordsG>. With more spaces `GO TO` matches <ToWord>. C1.00 then stores `GOSUB`'s token for it by
;; mistake.
;;
;; In: AL = the character, BX = the text at it
;; Also: NTDATA (GWBAS)
.proc CrunchCharacter
    inc bx
    or al, al
    js NextTextByte                     ; drop a character from $80 up
    dec bx
    cmp al, '?'                         ; ? for PRINT
    mov al, TOKEN_PRINT
    push dx                             ; kept under the token for StoreWithMode
    push cx
    jne NotQuestion
    jmp CheckLineToken
    NotQuestion:
    mov dx, OperatorCharacters-ROM_BASE ; not used: TryOperator sets it again
    call ReadUppercase
    call IsLetter                       ; carry when not a letter
    jae IsWord
    jmp TryNumber
    IsWord:
    push bx
    mov dx, GoSpace-ROM_BASE            ; GO TO and GO SUB may have spaces after GO
    call MatchWord
    jne TryReservedWord
    call GetNextCharacter               ; skip a character and any spaces
    mov dx, ToWord-ROM_BASE
    call MatchWord
    mov al, TOKEN_GOTO
    jne TryGoSub
    jmp UseGosub                        ; wrong: this loads the GOSUB token over GOTO's
.endproc
.endif

;; Matches the rest of `GO SUB`, after "GO S", or goes on with <TryReservedWord>.
.proc TryGoSub
    mov dx, UbSuffix-ROM_BASE
    call MatchWord
    jne TryReservedWord
    ; Falls into <UseGosub>.
.endproc

;; Stores the token of `GOSUB`.
.proc UseGosub
    mov al, TOKEN_GOSUB
    ; Falls into <StoreGoToken>.
.endproc

;; Stores the token in AL for `GO TO` or `GO SUB`.
;;
;; BX is past the word here, but <CheckLineToken> takes it as the word's last character. So the character after the
;; word, normally a space, is lost.
;;
;; In: AL = the token, the stack = the start of the word
;; Also: GPUTRS (GWBAS)
.proc StoreGoToken
    pop cx                              ; drop the saved text pointer
    jmp CheckLineToken
.endproc

;; Compares the text at BX, in uppercase, with the word at DX in the ROM.
;;
;; In: BX = the text, DX = the word, ending in a zero
;; Out: zero = set when it matches, BX = the text after the word when it matches, else the first character that differs
;; Keeps: CH
;; Also: CHKRES (GWBAS)
.proc MatchWord
    mov si, dx
    cs
    lodsb
    or al, al
    jne Compare
    Return:
    ret                                 ; zero: all of it matched
    Compare:
    mov cl, al
    call ReadUppercase
    cmp al, cl
    jne Return
    inc bx
    inc dx
    jmps MatchWord
.endproc

;; "GO " as <CrunchCharacter> looks for it.
GoSpace:
    .byte $47, $4F, $20, $00

;; "TO" as <CrunchCharacter> looks for it after "GO " and more spaces.
ToWord:
    .byte $54, $4F, $00

;; "UB" as <TryGoSub> looks for it: the S was skipped as if it were a space.
UbSuffix:
    .byte $55, $42, $00

;; Goes on for <Tokenize> at a letter: looks for a reserved word in that letter's list in <ReservedWordIndex>.
;;
;; The word must not go on with a letter, a digit or a period, unless it ends in a parenthesis or is `FN` or `USR`.
;; Otherwise the text is a variable's name (<CopyName>). Functions are stored as <TOKEN_FUNCTION> and their number with
;; bit 7 set.
;;
;; In: SP = at the stacked text at the letter, then the room left, then where the next byte goes
;; Also: NOTGOS (GWBAS)
.proc TryReservedWord
    pop bx
    call ReadUppercase                  ; AL = the letter
    push bx
    int $90                             ; a hook for Disk and Advanced BASIC
    mov bx, ReservedWordIndex-ROM_BASE
    sub al, 'A'
    add al, al
    mov cl, al
    mov ch, 0
    add bx, cx
    cs
    mov dx, [bx]                        ; DX = the letter's list
    pop bx
    inc bx                              ; the words are stored without their letter

    ;; Also: TRYAGA (GWBAS)
    TryWord:
    push bx                             ; where this word's comparison starts

    ;; Also: LOPPSI (GWBAS)
    NextLetter:
    call ReadUppercase
    mov cl, al                          ; CL = the text's character
    mov si, dx
    cs
    lodsb
    and al, $7F
    jne CompareLetter
    jmp CopyName                        ; the list's end: not a reserved word
    CompareLetter:
    inc bx
    cmp al, cl
    jne SkipWord
    mov si, dx
    cs
    lodsb
    inc dx
    or al, al
    jns NextLetter                      ; bit 7 marks the word's last letter
    mov al, cl
    cmp al, '('                         ; TAB( and the like need no separator
    je FoundWord
    mov si, dx
    cs
    lodsb
    cmp al, TOKEN_FN
    je FoundWord
    cmp al, TOKEN_USR
    je FoundWord
    call ReadUppercase
    cmp al, '.'                         ; a dot continues a name
    je CheckWordEnd
    call IsLetterOrDigit                ; carry clear for a letter or digit

    ;; Also: ISVARS (GWBAS)
    CheckWordEnd:
    mov al, 0
    jb FoundWord                        ; nothing that goes on a name
    jmp CopyName                        ; only the start of a name

    ;; Also: ISRESW (GWBAS)
    FoundWord:
    pop ax                              ; drop the start of the comparison
    mov si, dx
    cs
    lodsb
    int $91                             ; a hook for Disk and Advanced BASIC
    or al, al
    jns IsFunction
    jmp StoreToken                      ; a statement or operator
    IsFunction:
    pop cx                              ; the room left
    pop dx                              ; where the next byte goes
    or al, $80
    push ax
    mov al, TOKEN_FUNCTION
    call StoreCrunchByte
    xor al, al
    mov [NumberMode], al                ; numbers are constants
    pop ax
    call StoreCrunchByte
    jmp NextTextByte

    ;; Also: LOPSKP (GWBAS)
    SkipWord:
    pop bx                              ; back to the start of the word

    ;; Also: LOPSK2 (GWBAS)
    SkipLetter:
    mov si, dx
    cs
    lodsb
    inc dx
    or al, al
    jns SkipLetter
    inc dx                              ; and the token after it
    jmps TryWord
.endproc

;; Stores the token in AL for a word that <TryReservedWord> has matched.
;;
;; In: AL = the token, BX = the text after the word, the stack = the room left, then where the next byte goes
;; Also: NOTFNT (GWBAS)
.proc StoreToken
    dec bx                              ; StoreAndTestColon steps past it again
    ; Falls into <CheckLineToken>.
.endproc

;; Stores the token in AL, and sets <NumberMode> by whether line numbers may follow it.
;;
;; In: AL = the token, BX = the text at the word's last character, the stack = the room left, then where the next byte
;;     goes
;; Also: NOTFN2 (GWBAS)
.proc CheckLineToken
    push ax
    int $92                             ; a hook for Disk and Advanced BASIC
    mov dx, LineNumberTokens-ROM_BASE
    mov cl, al

    ;; Also: NOTFN3 (GWBAS)
    NextLineToken:
    mov si, dx
    cs
    lodsb
    or al, al
    je NoLineNumber
    inc dx
    cmp al, cl
    jne NextLineToken
    jmps LineNumberFollows
.endproc

;; The tokens that line numbers may follow, ending with a zero.
LineNumberTokens:
    .byte $8C, $AA, $AB, $A9, $A6, $A8, $D4, $A1
    .byte $8A, $93, $9E, $89, $8E, $CD, $8D, $00

;; Sets <NumberMode> to 0, constants, for a token that no line number follows.
;;
;; In: SP = at the stacked token, the room left, where the next byte goes
;; Also: NOTFN4 (GWBAS)
.proc NoLineNumber
    xor al, al
    jmps StoreWithMode
.endproc

;; Sets <NumberMode> to 1, line numbers, for a token in <LineNumberTokens>.
;;
;; In: SP = at the stacked token, the room left, where the next byte goes
;; Also: NOTRS2 (GWBAS)
.proc LineNumberFollows
    mov al, 1
    ; Falls into <StoreWithMode>.
.endproc

;; Stores a character or token after setting <NumberMode>, with the tokens that must go with it.
;;
;; `ELSE` gets a colon before it, so that a statement ends there. `WHILE` gets a plus after it. An apostrophe becomes a
;; colon, `REM` and the apostrophe's token, and the rest of the line is copied as typed.
;;
;; In: AL = <NumberMode>'s new value, BX = the text at the character or the word's last character, the stack = the
;;     character or token, the room left, where the next byte goes
;; Also: NOTRS6 (GWBAS)
.proc StoreWithMode
    mov [NumberMode], al
    pop ax
    pop cx
    pop dx
    cmp al, TOKEN_ELSE
    push ax
    jne NoColon
    call StoreColon
    NoColon:
    pop ax
    cmp al, TOKEN_WHILE
    jne Apostrophe
    call StoreCrunchByte
    mov al, TOKEN_PLUS                  ; a plus changes no value

    ;; Also: CKSNGQ (GWBAS)
    Apostrophe:
    cmp al, TOKEN_APOSTROPHE
    je StoreRemark
    jmp StoreTextByte
    StoreRemark:
    push ax
    call StoreColon
    mov al, TOKEN_REM
    call StoreCrunchByte
    pop ax
    push ax                             ; CopyUntil's terminator: a typed $D9 would end the remark
    jmp CopyStringByte                  ; the apostrophe and the rest as typed
.endproc

;; Goes on for <Tokenize> at a character that is not a letter: a number, or a character for <TryOperator>.
;;
;; In: BX = the text at the character, the stack = the room left, then where the next byte goes
;; Also: TSTNUM (GWBAS)
.proc TryNumber
    mov al, [bx]
    cmp al, '.'                         ; a number may start with a dot
    je NumberKind
    cmp al, '9'+1
    jb NotAboveNine
    jmp TryOperator
    NotAboveNine:
    cmp al, '0'
    jae NumberKind
    jmp TryOperator

    ;; Also: NUMTRY (GWBAS)
    NumberKind:
    mov al, [NumberMode]
    or al, al
    mov al, [bx]
    pop cx
    pop dx
    jns NotInName
    jmp StoreAndTestColon               ; NumberMode is $FF: a digit in a name
    NotInName:
    je StoreNumber                      ; 0: a constant
    cmp al, '.'                         ; LIST . and EDIT .
    jne StoreLineNumber
    jmp StoreAndTestColon
    StoreLineNumber:
    mov al, LINE_NUMBER
    call StoreCrunchByte
    push dx
    call ReadLineNumber                 ; DX = the line number
    call SkipTrailingSpace
    ; Falls into <StoreIntegerValue>.
.endproc

;; Stores the integer in DX as two bytes, the low one first, after its token.
;;
;; In: DX = the integer, BX = the text after the number, CX = the room left, the stack = where the next byte goes
;; Also: SAVINT (GWBAS)
.proc StoreIntegerValue
    pop si                              ; BX = where the next byte goes, and the text goes on the stack
    xchg bx, si
    push si
    xchg bx, dx                         ; BX = the number, DX = where the next byte goes
    ; Falls into <StoreLowByte>.
.endproc

;; Stores the two bytes of BX, the low one first.
;;
;; In: BX = the two bytes, DX = where the next byte goes, CX = the room left, the stack = the text
;; Also: SAVI (GWBAS)
.proc StoreLowByte
    mov al, bl
    call StoreCrunchByte
    mov al, bh
    ; Falls into <StoreHighByte>.
.endproc

;; Stores the last byte of a constant, and goes on with the text.
;;
;; In: AL = the byte, DX = where it goes, CX = the room left, the stack = the text
;; Also: POPSTF (GWBAS)
.proc StoreHighByte
    pop bx                              ; BX = the text
    call StoreCrunchByte
    jmp NextTextByte
.endproc

;; Stores the number at BX as a constant, in the shortest form for its value and type.
;;
;; In: BX = the text at the number, DX = where the next byte goes in <CrunchBuffer>, CX = the room left
;; Also: FLTGET (GWBAS)
.proc StoreNumber
    push dx
    push cx
    mov al, [bx]
    call ParseNumber                    ; the accumulator = the number, ValueType = its type
    call SkipTrailingSpace
    pop cx
    pop dx
    push bx
    mov al, [ValueType]
    cmp al, 2
    jne TypedConstant
    mov bx, [AccumulatorLow]
    mov al, bh
    or al, al
    mov al, 2
    jne TypedConstant                   ; an integer of 256 or more
    mov al, bl
    mov bh, bl
    mov bl, SHORT_INTEGER               ; the token, then the byte
    cmp al, $0A
    jae StoreLowByte
    add al, SMALL_INTEGER               ; 0 to 9: the token alone
    jmps StoreHighByte

    ;; Also: NTINTG (GWBAS)
    TypedConstant:
    push ax                             ; AL = ValueType, which is the bytes to copy
    ror al, 1
    add al, $1B                         ; $1C, $1D or $1F for 2, 4 or 8 bytes
    call StoreCrunchByte                ; INTEGER_CONSTANT is $1C
    mov bx, AccumulatorLow
    call TestValueType                  ; carry clear for double precision
    jb CopyValue
    mov bx, AccumulatorDoubleLow

    ;; Also: NTDBL (GWBAS)
    CopyValue:
    pop ax

    ;; Also: MOVCON (GWBAS)
    CopyConstantByte:
    push ax
    mov al, [bx]
    call StoreCrunchByte
    pop ax
    inc bx
    dec al
    jne CopyConstantByte
    pop bx                              ; BX = the text
    jmp NextTextByte
.endproc

;; Stores a character that is not a letter or a digit: an operator's token from <OperatorCharacters>, or the character.
;;
;; In: BX = the text at the character, the stack = the room left, then where the next byte goes
;; Also: SRCSPC (GWBAS)
.proc TryOperator
    mov dx, OperatorCharacters-1-ROM_BASE

    ;; Also: SRCSP2 (GWBAS)
    NextOperator:
    inc dx
    mov si, dx
    cs
    lodsb
    and al, $7F
    jne CompareOperator
    jmp StoreUnlisted                   ; not in the table
    CompareOperator:
    inc dx
    cmp al, [bx]
    mov si, dx
    cs
    lodsb                               ; its token, with the comparison's flags kept
    jne NextOperator
    jmp StoreAndEndName
.endproc

;; Stores the character or token in AL, or for & an octal or hexadecimal constant.
;;
;; In: AL = the character or token, BX = the text at it, DX = where the next byte goes in <CrunchBuffer>, CX = the room
;;     left
;; Also: NTSNGT (GWBAS)
.proc StoreTextByte
    cmp al, '&'
    je StoreRadixConstant
    ; Falls into <StoreTypedByte>.
.endproc

;; Stores the character or token in AL and goes on after it, for <StoreTextByte>.
.proc StoreTypedByte
    jmp StoreAndTestColon
.endproc

;; Stores the octal or hexadecimal constant at BX as its token and two bytes.
;;
;; In: BX = the text at the &, DX = where the next byte goes in <CrunchBuffer>, CX = the room left
.proc StoreRadixConstant
    push bx
    call GetNextCharacter
    pop bx
    call ConvertToUppercase             ; to uppercase
    cmp al, 'H'                         ; &H; anything else is octal
    mov al, OCTAL_CONSTANT
    jne StoreRadixToken
    mov al, HEX_CONSTANT

    ;; Also: WUZOCT (GWBAS)
    StoreRadixToken:
    call StoreCrunchByte
    push dx
    push cx
    call ReadRadixConstant              ; DX = the value
    pop cx
    jmp StoreIntegerValue
.endproc

;; Stores a colon in <CrunchBuffer>, as <StoreCrunchByte> does.
;;
;; In: DX = where it goes in <CrunchBuffer>, CX = the room left
;; Out: DX = after it, CX = the room left
;; Errors: Line buffer overflow when <CrunchBuffer> is full
;; Keeps: BX
;; Also: KRNSVC (GWBAS)
.proc StoreColon
    mov al, ':'
    ; Falls into <StoreCrunchByte>.
.endproc

;; Stores the byte in AL in <CrunchBuffer>.
;;
;; In: AL = the byte, DX = where it goes in <CrunchBuffer>, CX = the room left
;; Out: DX = after it, CX = the room left
;; Errors: Line buffer overflow when <CrunchBuffer> is full
;; Keeps: BX
;; Also: KRNSAV (GWBAS)
.proc StoreCrunchByte
    mov di, dx
    stosb
    inc dx
    dec cx
    mov al, cl
    or al, ch
    je LineBufferOverflow
    ret
.endproc

;; Reports `Line buffer overflow` (23) through <ReportError>.
;; Also: LBOERR (GWBAS)
.proc LineBufferOverflow
    mov dl, ERROR_LINE_BUFFER_OVERFLOW
    jmp ReportError
.endproc

;; Copies a variable's name for <Tokenize>, in uppercase, and sets <NumberMode> to $FF.
;;
;; In: AL = 0, the stack = the text after the name's first letter, the room left, where the next byte goes
;; Also: NOTRFN (GWBAS)
.proc CopyName
    int $93                             ; a hook for Disk and Advanced BASIC
    pop bx
    dec bx                              ; BX = the first letter
    dec al
    mov [NumberMode], al                ; $FF: digits after it belong to a name
    pop cx
    pop dx
    call ReadUppercase

    ;; Also: KRNVAR (GWBAS)
    StoreNameByte:
    call StoreCrunchByte
    inc bx
    call ReadUppercase
    call IsLetter                       ; carry when not a letter
    jae StoreNameByte
    cmp al, '9'+1
    jae BackToText
    cmp al, '0'
    jae StoreNameByte
    cmp al, '.'
    je StoreNameByte

    ;; Also: JKLOOP (GWBAS)
    BackToText:
    jmp NextTextByte
.endproc

;; Stores a character that <OperatorCharacters> lacks, as a space if it is a control character other than tab or line
;; feed.
;;
;; In: BX = the text at the character, the stack = the room left, then where the next byte goes
;; Also: NOTRS5 (GWBAS)
.proc StoreUnlisted
    mov al, [bx]
    cmp al, ' '
    jae StoreAndEndName
    cmp al, 9                           ; tab
    je StoreAndEndName
    cmp al, $0A                         ; line feed
    je StoreAndEndName
    mov al, ' '
    ; Falls into <StoreAndEndName>.
.endproc

;; Stores the character or token in AL, which ends any variable's name before it.
;;
;; In: AL = the character or token, BX = the text at it, the stack = the room left, then where the next byte goes
;; Also: NOTRS1 (GWBAS)
.proc StoreAndEndName
    push ax
    mov al, [NumberMode]
    inc al                              ; after a name, numbers are constants again
    je RestoreMode
    dec al                              ; otherwise NumberMode stays

    ;; Also: JNTRS6 (GWBAS)
    RestoreMode:
    jmp StoreWithMode
.endproc

;; Backs BX up over the spaces, tabs and line feeds before it.
;;
;; In: BX = the text just after them
;; Out: BX = the text just after the last other character, AL = that character
;; Keeps: CX, DX
;; Also: BAKSP (GWBAS)
.proc SkipTrailingSpace
    dec bx
    mov al, [bx]
    cmp al, ' '
    je SkipTrailingSpace
    cmp al, 9                           ; tab
    je SkipTrailingSpace
    cmp al, $0A                         ; line feed
    je SkipTrailingSpace
    inc bx
    ret
.endproc
