; retrocore: style=strict
;; 4K BASIC's commands, its editing of the program and its running of statements, for Basic4K.asm.

;; The commands and the statements' order.
.scope Commands

;; Reads a line, and puts it in the program or runs it. A line with a number replaces the program's line of that number,
;; or deletes it if there is nothing after the number.
;; Also: GETCM (IMSB4K), READY (IMSB4K)
.proc ReadCommand
    xra a
    lhld StackStart
    sphl
    call Terminal::ReadLine
    call ReadLineNumber
    mov a,b
    ora c
    jz Run

    ; Puts it together as a line of the program.
    push b
    lxi d,NewLine + Line::NUMBER
    xchg
    mov m,b
    inx h
    mov m,c
    inx h
    mvi b,.sizeof(Line)

    ;; Copies its text, and counts it in B.
    ;; Also: EDIT1 (IMSB4K)
    NextCharacter:
    ldax d
    mov m,a
    inr b
    inx h
    inx d
    ora a
    jnz NextCharacter
    mov a,b
    sta NewLine + Line::LENGTH
    pop b
    lxi h,Program

    ;; Looks for its place.
    ;; Also: EDIT2 (IMSB4K)
    NextLine:
    mov a,m
    push h
    ora a
    jz Insert
    inx h
    mov a,m
    cmp b
    jc Lower
    jnz Insert
    inx h
    mov a,m
    cmp c
    jc Lower
    jnz Insert

    ; The number is there: moves the lines after it down over it.
    dcx h
    dcx h
    mov d,h
    mov e,l
    mvi b,0
    mov c,m
    dad b

    ;; Moves a line.
    ;; Also: EDIT3 (IMSB4K)
    MoveNextLine:
    mov a,m
    ora a
    jz EndProgram
    mov b,a
    call CopyFromHL
    jmp MoveNextLine

    ;; Goes on to the next line.
    ;; Also: EDIT4 (IMSB4K)
    Lower:
    pop h
    mvi d,0
    mov e,m
    dad d
    jmp NextLine

    ;; Ends the program after the last line moved.
    ;; Also: EDITX (IMSB4K)
    EndProgram:
    xchg
    mov m,a
    shld ProgramEnd

    ;; Moves the program up from the line's place, unless the line has no text. The stack has the place.
    ;; Also: EDIT5 (IMSB4K)
    Insert:
    lda NewLine + Line::LENGTH
    cpi .sizeof(Line) + 1
    jz ReadCommand
    mov c,a
    mvi b,0
    lhld ProgramEnd
    mov d,h
    mov e,l
    dad b
    shld ProgramEnd
    pop b

    ;; Moves a byte, from the last down to the place.
    ;;
    ;; At a place whose low byte is 0, the byte before it has a lower high byte, which is not looked at: the low bytes
    ;; are compared, and none is below 0. So the loop never ends, and moves all of memory. 8K BASIC's history has the
    ;; correction, "when program ends on 00 boundary (system used to go away)".
    ;; Also: EDIT6 (IMSB4K)
    MoveNextByte:
    ldax d
    mov m,a
    dcx d
    dcx h
    mov a,d
    cmp b
    jz SameHighByte
    jnc MoveNextByte

    ;; Compares the low bytes.
    ;; Also: EDIT7 (IMSB4K)
    SameHighByte:
    mov a,e
    cmp c
    jnc MoveNextByte

    ; Puts the line in.
    inx d
    lxi h,NewLine
    mov b,m
    call CopyFromHL
    jmp ReadCommand
.endproc

;; Runs the line typed: NEW, LIST, RUN or a statement.
;; Also: EXEC (IMSB4K)
.proc Run
    lxi d,Words::New
    lxi h,LineBuffer
    rst MATCH
    jnz NotNew

    ; NEW: no program and no variables.
    lxi h,Program
    shld ProgramEnd
    xra a
    mov m,a
    lhld Variables
    mov m,a
    jmp ReadCommand

    ;; Looks for the others.
    ;; Also: NOTSC (IMSB4K)
    NotNew:
    lxi d,Words::List
    lxi h,LineBuffer
    rst MATCH
    jz ListProgram
    lxi d,Words::Run
    lxi h,LineBuffer
    rst MATCH
    jz RunProgram

    ; A statement. A has a letter of <Words::Run>, which isn't 0.
    sta IsImmediate
    lxi h,LineBuffer
    lxi d,NewLine

    ;; Copies it, as <LineBuffer> is used for output.
    ;; Also: IMED (IMSB4K)
    NextCharacter:
    mov a,m
    stax d
    inx d
    inx h
    ora a
    jnz NextCharacter
    lxi h,NoLineNumber
    shld RunningLine
    lxi h,NewLine
    jmp RunStatement
.endproc

;; Runs the program from its first line, without variables.
;; Also: RUNIT (IMSB4K)
.proc RunProgram
    xra a
    sta IsImmediate
    sta Loops
    lhld Variables
    mvi m,0
    lxi h,Program - 1
    shld DataPointer
    inx h
    shld Statement
    jmp RunLine
.endproc

;; Goes on with the line after the running one. Statements end here, but for those that go to another line and STOP.
;; Also: RUN (IMSB4K)
.proc RunNext
    lhld Statement
    mov e,m
    mvi d,0
    dad d
    shld Statement
    ; Falls into RunLine.
.endproc

;; Runs a line, or goes back for a command after a statement without a number, or at the program's end.
;; In: HL = the line's address
;; Also: NEXTS (IMSB4K)
.proc RunLine
    lda IsImmediate
    ora a
    jnz ReadCommand
    mov a,m
    ora a
    jz ReadCommand

    ;; Runs its statement.
    ;; Also: NOTDO (IMSB4K)
    AtNumber:
    inx h
    shld RunningLine
    inx h
    inx h
    ; Falls into RunStatement.
.endproc

;; Finds the statement's routine by its first word, and goes to it with HL after the word. A statement whose word isn't
;; in <Words::Statements> is a LET.
;; In: HL = the statement
;; Also: IMMD (IMSB4K)
.proc RunStatement
    rst SKIP_SPACES

    ;; Looks the word up.
    ;; Also: CONTX (IMSB4K)
    AtWord:
    shld Address
    call Keys::Check
    lxi d,Words::Statements

    ;; Compares the next word.
    ;; Also: TABLO (IMSB4K)
    NextWord:
    ldax d
    ora a
    jz NotThere
    lhld Address
    rst MATCH
    jnz SkipWord

    ; Goes to the address after the word, by a return.
    push h
    inx d
    ldax d
    mov l,a
    inx d
    ldax d
    mov h,a
    xthl
    ret

    ;; Goes past the rest of the word and its address.
    ;; Also: NOJMP (IMSB4K)
    SkipWord:
    inx d
    ldax d
    ora a
    jnz SkipWord
    inx d
    inx d
    inx d
    jmp NextWord

    ;; Takes it as a LET.
    ;; Also: TABEN (IMSB4K)
    NotThere:
    lhld Address
    jmp Statements::Let
.endproc

;; Lists the program.
;; Also: LIST (IMSB4K)
.proc ListProgram
    lxi h,Program

    ;; Lists a line, whose text has its own 0.
    ;; Also: LISTX (IMSB4K)
    NextLine:
    mov a,m
    ora a
    jz ReadCommand
    sui .sizeof(Line)
    mov b,a
    inx h
    lxi d,LineBuffer
    call LineNumbers::Unpack
    call CopyFromHL
    call Keys::Check
    push h
    call Terminal::WriteLine
    pop h
    jmp NextLine
.endproc

.endscope
