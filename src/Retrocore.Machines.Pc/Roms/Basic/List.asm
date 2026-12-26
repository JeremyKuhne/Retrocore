; retrocore: style=strict

;; `LIST` and `LLIST`, `DELETE` and `PEEK`. <ExpandLine>, which spells out a line's tokens, also serves the screen
;; editor.

;; Runs `LLIST`, which lists lines of the program on the printer.
;;
;; It opens file 0 on the printer, then goes on as `LIST`.
;;
;; In: BX = the text after `LLIST`
;; Errors: those of <ListStatement>
;; Also: LLIST (GWBAS)
.proc LlistStatement
    call OpenFileToPrinter              ; open file 0 on the printer
    dec bx                              ; the flags for the character after LLIST again
    call GetNextCharacter
    ; Falls into <ListStatement>.
.endproc

;; Runs `LIST`, which lists lines of the program on the screen, or in the file or on the device named after a comma.
;;
;; It does not return: <ListLines> goes back to direct mode when it is done, also in a program.
;;
;; In: BX = the text after `LIST`, zero = set at the end of the statement
;; Errors: `Illegal function call` for a protected program, `Syntax error` after the range or the name
;; Also: LIST (GWBAS)
.proc ListStatement
    int $A2                             ; a hook for Disk and Advanced BASIC
    pop cx                              ; drop the return address: LIST ends in direct mode
    call ReadLineRange                  ; CX = the first line, the last line number stacked
    push cx
    call CheckProtection
    mov bx, [Work]                      ; the text after the range
    dec bx
    call GetNextCharacter               ; zero: the statement ends, so list on the screen
    je ListLines
    call CheckCharacter
    .byte ','
    call EvaluateFileName               ; the name of the file or device
    mov dl, 2                           ; open it for output
    xor al, al                          ; as file 0
    call OpenFile
    ; Falls into <ListLines>.
.endproc

;; Prints the line at the top of the stack, and the lines after it up to the number under it.
;;
;; It stops at the end of the program (<ReadyForCommand>) or past the range (<ShowReady>), or when Ctrl+Break is
;; typed.
;;
;; In: SP = at the address of the line to list, then the last line number of the range
;; Also: LIST4 (GWBAS)
.proc ListLines
    mov bx, $FFFF                       ; direct mode: a Ctrl+Break must not set up CONT
    mov [CurrentLine], bx
    call IsFileActive
    jne TakeLine
    mov al, 1                           ; on the screen, a Return now clears the rest of its row
    mov [ListingOnScreen], al
    TakeLine:
    pop bx                              ; BX = the line
    pop dx                              ; DX = the last line number
    mov cl, [bx]                        ; CX = the link to the next line
    inc bx
    mov ch, [bx]
    inc bx
    mov al, ch                          ; a zero link ends the program
    or al, cl
    jne CheckBreak
    jmp ReadyForCommand
.if VERSION >= 2
    CheckBreak:
    call IsListedToFile                 ; zero: on the screen, on SCRN: or on LPT1:
.else
    CheckBreak:
    call IsFileActive                   ; zero: on the screen, not in a file
.endif
    jne CheckRange
    call CheckForBreak                  ; there, stop at a Ctrl+Break
    CheckRange:
    push cx                             ; keep the link
    mov cl, [bx]                        ; CX = the line's number
    inc bx
    mov ch, [bx]
    inc bx
    push cx
    pop si
    xchg bx, si
    push si
    xchg bx, dx                         ; BX = the last line number, DX = this one
    cmp bx, dx
    pop cx                              ; CX = the text pointer
    jae PrintNumber
    jmp ShowReady                       ; past the range: done. ShowReady drops the link
    PrintNumber:
    pop si                              ; stack the last line number, BX = the link
    xchg bx, si
    push si
    push bx                             ; the link, which becomes the next line
    push cx                             ; the text pointer
    xchg bx, dx                         ; BX = the line number
    mov [DotLine], bx                   ; the line that a period means in LIST and EDIT
    call PrintInteger
    pop bx                              ; BX = the line's text
    mov al, [bx]
    cmp al, 9                           ; a tab after the number needs no space
    je PrintLine
    mov al, ' '
    call PrintCharacter

    ;; Also: NOSPAL (GWBAS)
    PrintLine:
    call ExpandLine                     ; expand the line into InputBuffer
    mov bx, InputBuffer
    call PrintExpandedLine
    call PrintNewLine                   ; end the line
    jmps ListLines
.endproc

;; Prints the zero-terminated text at BX, as a line from <ExpandLine>.
;;
;; A line feed in it starts a new line (<PrintListedCharacter>).
;;
;; In: BX = the text
;; Out: BX = the zero at its end, AL = 0
;; Also: LISPRT (GWBAS)
.proc PrintExpandedLine
    mov al, [bx]
    or al, al
    jne PrintNext

    Done:
    ret

    PrintNext:
    call PrintListedCharacter           ; print it
    inc bx
    jmps PrintExpandedLine
.endproc

;; Expands the tokenized line at BX into <InputBuffer>, spelling out its reserved words and constants.
;;
;; At most 255 characters are stored; a longer line is cut short and gets no ending zero here. The low byte of
;; <WorkA> says what was stored last: 0 a special character, 1 part of a name or number, $FF a reserved word. From
;; it come the spaces that keep a reserved word apart from what is next to it. <TokenizeState> says where the line
;; is: bit 0 is set in a quoted string, bit 1 in a `DATA` statement and bit 2 in a remark, where bytes from $80 are
;; characters and not tokens.
;;
;; In: BX = the line's text, after its link and number
;; Out: InputBuffer = the line, ending in a zero unless it was cut short
;; Errors: `Illegal function call` (<CheckProtection>) if the program is protected
;; Also: BUFLIN (GWBAS)
.proc ExpandLine
    mov cx, InputBuffer                 ; CX = where to store
    mov dh, $FF                         ; DH = room left
    xor al, al
    mov [TokenizeState], al             ; not in a string, DATA or a remark
    xor al, al
    mov [WorkA], al                     ; a special character came last, so no space first
    call CheckProtection
    jmps SameCharacter

    ;; Also: PLOOP (GWBAS)
    NextCharacter:
    inc cx                              ; next place in InputBuffer
    inc bx                              ; next byte of the line
    dec dh
    je PrintExpandedLine::Done          ; the buffer is full: cut the line short

    ;; Also: PLOOP2 (GWBAS)
    SameCharacter:
    ; Store the byte as it is for now, which also ends the line with its zero.
    mov al, [bx]
    or al, al
    mov di, cx
    stosb
    je PrintExpandedLine::Done          ; the end of the line
    cmp al, OCTAL_CONSTANT              ; the bytes $0B to $1F are embedded constants
    jb NotConstant
    cmp al, $20
    mov dl, al
    jb InName                           ; a constant, spaced like a name
    cmp al, '"'
    jne CheckColon
    mov al, [TokenizeState]             ; a quotation mark starts or ends a string
    xor al, 1
    mov [TokenizeState], al
    mov al, '"'
    ;; Also: BFCHKC (GWBAS)
    CheckColon:
    cmp al, ':'
    jne NotConstant
    mov al, [TokenizeState]             ; a colon outside a string ends DATA
    rcr al, 1
    jb HaveColon
    rcl al, 1
    and al, $FD
    mov [TokenizeState], al
    ;; Also: QTCOLN (GWBAS)
    HaveColon:
    mov al, ':'

    ;; Also: NTEMBL (GWBAS)
    NotConstant:
    or al, al
    jns PlainCharacter
    jmp ReservedWord                    ; bit 7 set: a token, or a character of a string
    PlainCharacter:
    mov dl, al                          ; DL = the character
    cmp al, '.'                         ; a dot is part of a name
    je InName
    call IsLetterOrDigit
    jae InName
    xor al, al                          ; no: a special character
    jmps SetLast

    ;; Also: PRTVAR (GWBAS)
    InName:
    mov al, [WorkA]                     ; what came before?
    or al, al
    je MarkName                         ; a special character: no space
    inc al
    jne MarkName                        ; part of a name: no space
    mov al, ' '                         ; a reserved word: a space after it
    mov di, cx
    stosb
    inc cx
    dec dh
    jne MarkName
    Return:
    ret                                 ; the buffer is full, or no apostrophe token (below)

    ;; Also: PLOOPG (GWBAS)
    MarkName:
    mov al, 1                           ; now in a name or number

    ;; Also: PLOOPH (GWBAS)
    SetLast:
    mov [WorkA], al
    mov al, dl                          ; AL = the character again
    cmp al, OCTAL_CONSTANT
    jb Store
    cmp al, $20
    jae Store
    jmp ExpandConstant                  ; an embedded constant

    ;; Also: PLOOPZ (GWBAS)
    Store:
    mov di, cx
    stosb
    jmps NextCharacter

    ;; Also: PLOOPR (GWBAS)
    ReservedWord:
    ; A byte from $80 is a character in a string, in DATA and in a remark, and a token elsewhere.
    mov al, [TokenizeState]
    rcr al, 1
    jb CopyCharacter                    ; in a string
    rcr al, 1
    rcr al, 1
    jae ExpandReservedWord              ; not in a remark

    ; In a remark, only the apostrophe's token is spelled out. It is stored as a colon, REM and the token, so the four
    ; characters :REM before it go. The checks return to NotApostrophe if they are not there.
    mov al, [bx]
    cmp al, TOKEN_APOSTROPHE
    push bx
    push cx
    mov bx, NotApostrophe-ROM_BASE
    push bx
    jne Return
    dec cx                              ; step back over :REM if it was just stored
    mov si, cx
    lodsb
    cmp al, 'M'
    jne Return
    dec cx
    mov si, cx
    lodsb
    cmp al, 'E'
    jne Return
    dec cx
    mov si, cx
    lodsb
    cmp al, 'R'
    jne Return
    dec cx
    mov si, cx
    lodsb
    cmp al, ':'
    jne Return
    pop ax                              ; drop the address of NotApostrophe
    pop ax                              ; and the place after :REM
    pop bx                              ; BX = the line, CX = the place of the colon
    inc dh                              ; four more places left
    inc dh
    inc dh
    inc dh
    jmps ExpandReservedWord::SpellWord

    ;; Also: NOSNGQ (GWBAS)
    NotApostrophe:
    pop cx                              ; the place in InputBuffer
    pop bx                              ; the line
    mov al, [bx]

    ;; Also: GPLOOP (GWBAS)
    CopyCharacter:
    jmp NextCharacter
.endproc

;; Marks in <TokenizeState> that the line is in a `DATA` statement.
;;
;; Out: AL = 0
;; Also: DATSET (GWBAS)
.proc SetDataMode
    mov al, [TokenizeState]
    or al, 2
    ; Falls into <StoreMode>.
.endproc

;; Stores <TokenizeState> for <SetDataMode> and <SetRemarkMode>.
;;
;; In: AL = the new state
;; Out: AL = 0, so that the caller matches no other token
;; Keeps: BX, CX, DX
;; Also: SETDRS (GWBAS)
.proc StoreMode
    mov [TokenizeState], al
    xor al, al
    ret
.endproc

;; Marks in <TokenizeState> that the rest of the line is a remark.
;;
;; Out: AL = 0
;; Also: REMSET (GWBAS)
.proc SetRemarkMode
    mov al, [TokenizeState]
    or al, 4
    jmps StoreMode
.endproc

;; Spells out the reserved word whose token is at BX, for <ExpandLine>, and goes on with the line after it.
;;
;; The word comes from the lists that start at <WordsA>, one for each first letter, which the lists leave out.
;; <OperatorCharacters> follows them. The last character of a word has bit 7 set, and the token follows it.
;;
;; <ExpandReservedWord::SpellWord> spells the word whatever the state.
;;
;; In: AL = <TokenizeState> rotated right three times, so that bit 7 is set in a `DATA` statement, BX = the line at
;;     the token, CX = the place in <InputBuffer>, DH = the room left
;; Also: CHKDRS (GWBAS)
.proc ExpandReservedWord
    rcl al, 1
    jb ExpandLine::CopyCharacter        ; in DATA: a character
    mov al, [bx]
    cmp al, TOKEN_DATA                  ; DATA and REM: characters follow
    jne CheckRemark
    call SetDataMode
    CheckRemark:
    cmp al, TOKEN_REM
    jne SpellWord
    call SetRemarkMode

    ;; Also: RESEXP (GWBAS)
    SpellWord:
    mov al, [bx]
    inc al                              ; $FF comes before the token of a function
    mov al, [bx]                        ; AL = the word's token
    jne HaveToken
    inc bx
    mov al, [bx]                        ; the function's token
    and al, $7F                         ; without bit 7, as the word lists have it

    ;; Also: NTFNTK (GWBAS)
    HaveToken:
    inc bx                              ; past the token
    cmp al, TOKEN_ELSE                  ; ELSE is stored as :ELSE
    jne CheckWhile
    call DecrementCx                    ; take back the colon
    ;; Also: NOTELS (GWBAS)
    CheckWhile:
    cmp al, TOKEN_WHILE                 ; WHILE is stored with a + after it
    jne FindWord
    mov al, [bx]
    inc bx
    cmp al, TOKEN_PLUS                  ; skip the +
    mov al, TOKEN_WHILE
    je FindWord
    dec bx

    ;; Also: BFNTWH (GWBAS)
    FindWord:
    push bx
    push cx
    push dx
    int $A3                             ; a hook for Disk and Advanced BASIC
    mov bx, WordsA-1-ROM_BASE           ; before the first list
    mov ch, al                          ; CH = the token to find
    mov cl, $40                         ; CL = the list's letter, one before A

    ;; Also: RESSR3 (GWBAS)
    NextLetter:
    inc cl                              ; the next letter's list

    ;; Also: RESSR1 (GWBAS)
    NextWord:
    inc bx
    mov dh, bh                          ; DX = the start of this word
    mov dl, bl

    ;; Also: RESSR2 (GWBAS)
    SkipWord:
    cs
    mov al, [bx]
    or al, al
    je NextLetter
    lahf
    inc bx
    sahf
    jns SkipWord                        ; until the word's last character
    cs
    mov al, [bx]                        ; AL = the word's token
    cmp al, ch
    jne NextWord
    xchg bx, dx                         ; BX = the word, without its first letter
    cmp al, TOKEN_USR                   ; zero: USR or FN
    je HaveWord
    cmp al, TOKEN_FN

    ;; Also: NOISPA (GWBAS)
    HaveWord:
    mov al, cl                          ; AL = the word's first letter
    pop dx
    pop cx
    mov dl, al
    jne NotFunction
    mov al, [WorkA]                     ; a space before USR or FN unless a special character came before
    or al, al
    mov al, 0                           ; and none after it
    mov [WorkA], al
    jmps SpaceBefore

    ;; Also: NTFNEX (GWBAS)
    NotFunction:
    cmp al, $5B                         ; past Z: one of OperatorCharacters
    jne NotOperator
    xor al, al                          ; no spaces around an operator
    mov [WorkA], al
    jmps NextLetterOfWord               ; and it has no letter to store

    ;; Also: NTSPCH (GWBAS)
    NotOperator:
    mov al, [WorkA]                     ; a space unless a special character came before
    or al, al
    mov al, $FF                         ; now in a reserved word
    mov [WorkA], al

    ;; Also: MORLNZ (GWBAS)
    SpaceBefore:
    je FirstLetter
    mov al, ' '
    mov di, cx
    stosb
    inc cx
    dec dh
    jne FirstLetter
    jmp PopAxAndReturn                  ; the buffer is full: drop the line and return

    ;; Also: MORLN0 (GWBAS)
    FirstLetter:
    mov al, dl                          ; store the word's letter first
    jmps StoreWordLetter

    ;; Also: MORPUR (GWBAS)
    NextLetterOfWord:
    cs
    mov al, [bx]                        ; the word's next character
    inc bx
    mov dl, al

    ;; Also: MORLN1 (GWBAS)
    StoreWordLetter:
    and al, $7F
    mov di, cx
    stosb
    inc cx
    dec dh
    jne CheckLastLetter
    jmp PopAxAndReturn                  ; the buffer is full: drop the line and return
    CheckLastLetter:
    or al, dl                           ; bit 7 marks the word's last character
    jns NextLetterOfWord
    cmp al, $A8                         ; a ( with bit 7: SPC( and TAB( need no space after them
    jne WordDone
    xor al, al
    mov [WorkA], al

    ;; Also: NTSPCT (GWBAS)
    WordDone:
    pop bx                              ; back to the line
    jmp ExpandLine::SameCharacter
.endproc

;; Tests whether the character in AL is a letter or a digit.
;;
;; In: AL = the character
;; Out: carry = clear for a letter or digit
;; Keeps: AL, BX, CX, DX
;; Also: TSTANM (GWBAS)
.proc IsLetterOrDigit
    call IsLetter
    jb CheckDigit
    Return:
    ret                                 ; a letter, or carry set below 0
    CheckDigit:
    cmp al, '0'
    jb Return
    cmp al, $3A                         ; past 9?
    cmc                                 ; carry clear for a digit

    Done:
    ret
.endproc

;; Expands an embedded constant into <InputBuffer> as text, for <ExpandLine>.
;;
;; <LoadConstant> puts the constant into the FAC. <FormatOctal>, <FormatHex> or <FormatNumber> makes its text and
;; returns to <CopyConstant>.
;;
;; In: BX = the line at the constant's token, CX = the place in <InputBuffer>, DH = the room left
;; Also: NUMLIN (GWBAS)
.proc ExpandConstant
    dec bx                              ; GetNextCharacter starts with an INC
    call GetNextCharacter               ; read the constant, AL = its token
    push dx                             ; the room left
    push cx                             ; the place in InputBuffer
    push ax
    call LoadConstant                   ; the constant to FAC
    pop ax                              ; AL = its token
    mov cx, CopyConstant-ROM_BASE       ; the printing returns there
    push cx
    cmp al, OCTAL_CONSTANT
    jne CheckHex
    jmp FormatOctal
    CheckHex:
    cmp al, HEX_CONSTANT
    jne Decimal
    jmp FormatHex
    Decimal:
    mov bx, [ConstantLow]               ; not needed: FormatNumber formats the FAC
    jmp FormatNumber
.endproc

;; Copies a constant's text into <InputBuffer>, then goes on with the line.
;;
;; An octal constant gets &O before it and a hex one &H. A number gets the marker of its type, ! or #, after it,
;; unless its text shows the type: by a decimal point for single precision, or by an exponent.
;;
;; In: BX = the number's text, ending in a zero, SP = at the place in <InputBuffer>, then the room left (in the high
;;     byte)
;; Also: CONLIN (GWBAS)
.proc CopyConstant
    pop cx                              ; CX = the place in InputBuffer
    pop dx                              ; DH = room left
    mov al, [ConstantToken]
    mov dl, 'O'
    cmp al, OCTAL_CONSTANT
    je StoreRadix
    cmp al, HEX_CONSTANT
    mov dl, 'H'
    jne ChooseMarker

    ;; Also: SAVBAS (GWBAS)
    StoreRadix:
    mov al, '&'                         ; &O or &H first
    mov di, cx
    stosb
    inc cx
    dec dh
    je IsLetterOrDigit::Done            ; the buffer is full
    mov al, dl
    mov di, cx
    stosb
    inc cx
    dec dh
    je IsLetterOrDigit::Done            ; the buffer is full

    ;; Also: NUMSLN (GWBAS)
    ChooseMarker:
    mov al, [ConstantType]              ; 2 is an integer: no marker
    cmp al, 4
    mov dl, 0
    jb HaveMarker
    mov dl, '!'                         ; 4 is single precision
    je HaveMarker
    mov dl, '#'                         ; 8 is double

    ;; Also: TYPSET (GWBAS)
    HaveMarker:
    mov al, [bx]
    cmp al, ' '                         ; skip FormatNumber's leading space
    jne NextOctalDigit
    call IncrementBx

    ;; Also: NUMSL2 (GWBAS)
    NextOctalDigit:
    mov al, [bx]
    inc bx
    or al, al
    je AddMarker
    mov di, cx
    stosb
    inc cx
    dec dh
    je IsLetterOrDigit::Done            ; the buffer is full
    mov al, [ConstantType]
    cmp al, 4                           ; zero: single precision
    jb NextOctalDigit                   ; an integer: just copy
    lahf
    dec cx                              ; AL = the character just stored
    sahf
    mov si, cx
    lodsb
    lahf
    inc cx
    sahf
    jne CheckExponent                   ; a point does not show double precision
    cmp al, '.'
    je NoMarker

    ;; Also: DBLSCN (GWBAS)
    CheckExponent:
    cmp al, 'D'
    je NoMarker
    cmp al, 'E'
    jne NextOctalDigit

    ;; Also: ZERE (GWBAS)
    NoMarker:
    mov dl, 0                           ; no marker needed
    jmps NextOctalDigit

    ;; Also: NUMDN (GWBAS)
    AddMarker:
    mov al, dl                          ; add the marker, if any
    or al, al
    je ResumeLine
    mov di, cx
    stosb
    inc cx
    dec dh
    jne ResumeLine
    ret                                 ; the buffer is full

    ;; Also: NOD (GWBAS)
    ResumeLine:
    mov bx, [ConstantText]              ; the text after the constant
    jmp ExpandLine::SameCharacter
.endproc

;; Runs `DELETE`, which removes a range of lines from the program.
;;
;; It prints Ok before it deletes. Then it goes to <ProgramChanged>, which fixes the links, clears the variables and
;; waits for a command.
;;
;; In: BX = the text after `DELETE`, zero = set at the end of the statement
;; Errors: `Illegal function call` if the range's last line does not exist or comes before its first
;; Also: DELETE (GWBAS)
.proc DeleteStatement
    call ReadLineRange                  ; CX = the first line, the last line number stacked
    push cx
    call RestoreLineNumbers             ; line pointers back to numbers
    pop cx
    pop dx                              ; DX = the last line number
    push cx                             ; for ProgramChanged: where the links change
    push cx
    call FindLine                       ; find the last line
    jae CheckRange                      ; it must exist: carry is clear at CheckRange, an error
    mov dh, bh                          ; DX = the line after it
    mov dl, bl
    pop si                              ; stack the line after it, BX = the first line
    xchg bx, si
    push si
    push bx
    cmp bx, dx                          ; carry: the range is not empty

    ;; Also: FCERRG (GWBAS)
    CheckRange:
    jb RangeFound
    jmp IllegalFunctionCall
    RangeFound:
    mov bx, OkText-ROM_BASE
    call PrintText
    pop cx                              ; CX = the first line
    mov bx, ProgramChanged-ROM_BASE     ; where RemoveText returns
    pop si                              ; BX = the first line to keep
    xchg bx, si
    push si
    ; Falls into <RemoveText>.
.endproc

;; Removes program text from CX up to BX, moving the rest of the program down.
;;
;; In: CX = the first byte to remove, BX = the first byte to keep
;; Out: BX = the program's new end, also in <VariablesStart>
;; Uses: AX, CX, DX, SI, DI
;; Also: DEL (GWBAS)
.proc RemoveText
    xchg bx, dx                         ; DX = the first byte to keep
    mov bx, [VariablesStart]            ; BX = the program's end

    ;; Also: MLOOP (GWBAS)
    NextByte:
    mov si, dx
    lodsb
    mov di, cx
    stosb
    inc cx
    inc dx
    cmp bx, dx
    jne NextByte
    mov bx, cx
    mov [VariablesStart], bx
    ret
.endproc

;; Returns `PEEK`: the byte at an address in the segment that `DEF SEG` chose.
;;
;; In: AccumulatorLow = the address, any type of number
;; Out: AccumulatorLow = the byte, an integer
;; Errors: `Illegal function call` (<CheckDirectProtection>) in direct mode with a protected program
;; Also: PEEK (GWBAS)
.proc PeekFunction
    call ConvertToAddress               ; BX = the address
    call CheckDirectProtection
    push ds
    mov ds, [DefinedSegment]            ; DEF SEG's segment
    mov al, [bx]
    pop ds
    jmp ReturnByte
.endproc
