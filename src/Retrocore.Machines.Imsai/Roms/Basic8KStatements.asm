; retrocore: style=strict
;; 8K BASIC's statements, for Basic8K.asm.

;; The statements. Each starts with HL at the text after its word, and most end by jumping to <Commands::RunNext>.
.scope Statements

;; GOTO: goes on with a line. Typed as a command, it runs the program from there with the variables that there are.
;; In: HL = the text with the line's number
;; Also: GOTO (IMSB8K)
.proc Goto
    xra a
    sta IsCommand
    sta IsImmediate
    call CheckNotEnd
    call ReadLineNumber
    call EndStatement
    ; Falls into GoToLine.
.endproc

;; Goes on with a line.
;; In: B, C = its number
;; Also: GOTO2 (IMSB8K)
.proc GoToLine
    call FindLine
    jc NoSuchLine
    shld Statement
    xra a
    sta HasMoreStatements
    jmp Commands::RunLine
.endproc

;; RESTORE: the next READ starts with the program's first DATA.
;; Also: RESTO (IMSB8K)
.proc Restore
    call EndStatement
    lxi h,Program - 1
    shld DataPointer
    jmp Commands::RunNext
.endproc

;; RETURN: goes back to the statement after the last GOSUB.
;;
;; The stack must have the GOSUB's four words on top. So a FOR that is still going doesn't matter, as <Loops> has it.
;; Also: RETUR (IMSB8K)
.proc Return
    call EndStatement
    pop psw
    cpi GOSUB_MARK
    jnz ReturnError
    pop h
    shld Statement
    pop h
    shld NextStatement
    pop psw
    sta HasMoreStatements
    jmp Commands::RunNext
.endproc

;; GOSUB: goes on with a line until a RETURN.
;; In: HL = the text with the line's number
;; Also: GOSUB (IMSB8K)
.proc Gosub
    call CheckNotEnd
    call ReadLineNumber
    call EndStatement
    ; Falls into CallLine.
.endproc

;; Leaves on the stack where to return to, and goes on with a line.
;; In: B, C = its number
;; Also: GOSU1 (IMSB8K)
.proc CallLine
    lda HasMoreStatements
    push psw
    lhld NextStatement
    push h
    lhld Statement
    push h
    mvi a,GOSUB_MARK
    push psw
    jmp GoToLine
.endproc

;; PRINT, or ?: shows values. A comma goes to the next tab stop, and a semicolon goes on right after the value. Either
;; at the end leaves the line open.
;; Also: PRINT (IMSB8K)
.proc Print
    xra a

    ;; Goes on with the next value, with A = 0 if the line is to end after what was shown.
    ;; Also: PRIN4 (IMSB8K)
    NextValue:
    sta LeavesLineOpen
    lxi d,LineBuffer
    rst SKIP_SPACES
    call CheckEnd
    jz End
    cpi ','
    jz Comma
    cpi ';'
    jz Semicolon
    push d
    push h
    lxi d,TabWord
    rst MATCH
    jz Tab
    pop h
    call Expressions::Evaluate
    pop d
    push h
    xchg
    lda ValueKind
    cpi TEXT_CODE
    jz CopyText
    call Conversion::Write
    inx h

    ;; Ends the text in <LineBuffer>, with HL at its end and the statement on the stack.
    ;; Also: PRIN7 (IMSB8K)
    EndText:
    xchg
    pop h

    ;; Shows what <LineBuffer> has up to DE.
    ;; Also: PRIN2 (IMSB8K)
    ShowValue:
    mvi a,END_OPEN
    stax d
    push h
    call ShowLine
    pop h
    jmp Print

    ;; Copies a text from <TextBuffer>.
    ;; Also: PRIN5 (IMSB8K)
    CopyText:
    lxi d,TextBuffer
    ldax d
    ora a
    jz EndText
    mov b,a

    ;; Copies a character.
    ;; Also: PRIN6 (IMSB8K)
    CopyCharacter:
    inx d
    ldax d
    mov m,a
    inx h
    dcr b
    jnz CopyCharacter
    jmp EndText

    ;; Goes to the next tab stop.
    ;; Also: PRIN8 (IMSB8K)
    Comma:
    call SkipToTab

    ;; Leaves the line open.
    ;; Also: PRIN9 (IMSB8K)
    Semicolon:
    inx h
    mvi a,1
    jmp NextValue

    ;; TAB: goes to a column, on the next line if the output is past it already, or 128 or more before it. The TAB
    ;; doesn't ask for a parenthesis after it, and nothing is needed between it and the next value.
    ;; Also: PRINA (IMSB8K)
    Tab:
    pop d
    call Expressions::Evaluate
    push h
    call GetByte
    push psw
    lxi h,Column
    sub m
    cm StartLine
    pop psw
    sub m
    pop h
    pop d
    mov b,a
    mvi a,' '

    ;; Puts B spaces into <LineBuffer>.
    ;; Also: PRINB (IMSB8K)
    AddSpace:
    jz ShowValue
    stax d
    inx d
    dcr b
    jmp AddSpace

    ;; Ends the statement, and the line unless it is to stay open or the output is stopped.
    ;; Also: PRINC (IMSB8K)
    End:
    call EndStatement
    lda LeavesLineOpen
    mov b,a
    lda OutputIsOff
    ora a
    ora b
    cz StartLine
    jmp Commands::RunNext
.endproc

;; FOR: starts a loop.
;;
;; A loop whose first value is past its limit isn't run at all. This looks for its NEXT in the lines that follow, as the
;; first word of a line and with the same variable.
;; Also: FOR (IMSB8K)
.proc For
    call ReadVariable
    xchg
    shld LoopName
    xchg
    cpi '='
    jnz SyntaxError
    inx h
    call Expressions::Evaluate
    xchg
    lhld LoopName

    ; The first value.
    xchg
    push h
    call FindVariable
    xchg
    shld Address
    rst STORE
    pop h
    lxi d,ToWord
    rst MATCH
    jnz SyntaxError
    call Expressions::Evaluate

    ; The limit.
    push h
    lxi h,FirstNumber
    rst STORE
    lxi h,Constants::One
    rst LOAD
    pop h
    mov a,m
    ora a
    jz CheckLoop
    push h

    ; The step, which is 1 without a STEP.
    lxi d,StepWord
    rst MATCH
    jz ReadStep
    pop h
    jmp CheckLoop

    ;; Reads the step.
    ;; Also: FOR1 (IMSB8K)
    ReadStep:
    pop d
    call Expressions::Evaluate

    ;; Checks whether the first value is past the limit: above it, or below it if the step is negative.
    ;; Also: FOR2 (IMSB8K)
    CheckLoop:
    push h
    lxi h,StepNumber
    rst STORE
    pop h
    call EndStatement
    call TestSign
    push psw
    lxi h,FirstNumber
    rst LOAD
    pop psw
    jp CheckUp
    lhld Address
    call Arithmetic::Subtract
    jz FindLoop
    jm FindLoop
    jmp FindNext

    ;; Checks it for a step that isn't negative.
    ;; Also: FOR4 (IMSB8K)
    CheckUp:
    lhld Address
    call Arithmetic::Subtract
    jz FindLoop
    jm FindNext

    ;; Looks for a loop with the same variable, whose place this one takes. The loops after it are dropped.
    ;; Also: FOR5 (IMSB8K)
    FindLoop:
    lxi d,Loops
    lhld LoopName
    xchg
    mov a,m
    mov b,a
    mvi c,1
    ora a
    inx h
    jz AddLoop

    ;; Compares an entry.
    ;; Also: FOR6 (IMSB8K)
    CheckEntry:
    mov a,m
    cmp d
    jnz NextEntry
    inx h
    mov a,m
    dcx h
    cmp e
    jz AddLoop

    ;; Goes to the next.
    ;; Also: FOR7 (IMSB8K)
    NextEntry:
    rst ADD_NEXT
    .byte 14
    inr c
    dcr b
    jnz CheckEntry

    ;; Puts the loop into <Loops> as the one with the number C.
    ;; Also: FOR8 (IMSB8K)
    AddLoop:
    mov a,c
    cpi MOST_LOOPS + 1
    jnc LoopError
    sta Loops
    mov m,d
    inx h
    mov m,e
    inx h
    push h
    lxi h,StepNumber
    rst LOAD
    pop h
    rst STORE
    push h
    lxi h,FirstNumber
    rst LOAD
    pop h
    rst STORE
    xchg
    lhld NextStatement
    dcx h
    xchg
    mov m,d
    inx h
    mov m,e
    inx h
    lda Statement + 1
    mov m,a
    inx h
    lda Statement
    mov m,a
    jmp Commands::RunNext

    ;; Looks for the NEXT in the lines that follow.
    ;;
    ;; The digit of the variable isn't compared if the FOR's has none, and then what follows must be the line's end. So
    ;; NEXT I1 isn't taken for NEXT I. After a digit that is the same, <EndOfNext> finds that digit instead of the
    ;; line's end, so such a NEXT is never found: that is an NX error.
    ;; Also: FOR9 (IMSB8K)
    FindNext:
    lhld Statement
    mov e,m
    mvi d,0
    dad d
    mov a,m
    ora a
    jz LoopError
    shld Statement
    rst ADD_NEXT
    .byte 3
    rst SKIP_SPACES
    lxi d,NextWord
    rst MATCH
    jnz FindNext
    rst SKIP_SPACES
    lda LoopName + 1
    cmp m
    jnz FindNext
    lda LoopName
    inx h
    cpi ' '
    jz EndOfNext
    cmp m
    jnz FindNext

    ;; Goes on after the NEXT, which must be all of its line. If the FOR isn't the last statement of its line, the rest
    ;; of that line comes first, although the loop isn't run.
    ;; Also: FORA (IMSB8K)
    EndOfNext:
    rst SKIP_SPACES
    mov a,m
    ora a
    jnz FindNext
    jmp Commands::RunNext
.endproc

;; IF: compares two numbers or two texts, and runs what follows a THEN, or a GOTO or a GOSUB.
;; Also: IFSTM (IMSB8K)
.proc If
    call Expressions::Evaluate
    push h
    lda ValueKind
    sta LeftKind
    cpi TEXT_CODE
    jnz KeepNumber
    lxi h,LineBuffer
    lxi d,TextBuffer
    ldax d
    inr a
    mov b,a
    call CopyToHL
    jmp ReadRelation

    ;; Keeps the left side's number.
    ;; Also: IF1 (IMSB8K)
    KeepNumber:
    lxi h,FirstNumber
    rst STORE

    ;; Reads one or two of =, > and <.
    ;; Also: IF2 (IMSB8K)
    ReadRelation:
    pop h
    xra a
    mov c,a
    mov b,a

    ;; Takes the next sign.
    ;; Also: IF3 (IMSB8K)
    NextSign:
    mov a,m
    inr b
    cpi '='
    jnz CheckGreater
    inr c
    inx h

    ;; Looks for a >.
    ;; Also: IF4 (IMSB8K)
    CheckGreater:
    cpi '>'
    jnz CheckLess
    inr c
    inr c
    inx h

    ;; Looks for a <.
    ;; Also: IF5 (IMSB8K)
    CheckLess:
    cpi '<'
    jnz EndSign
    mov a,c
    adi LESS
    mov c,a
    inx h

    ;; Goes back for a second sign. If there is none, the same code is there after the second look. Then it compares the
    ;; right side with the left.
    ;; Also: IF6 (IMSB8K)
    EndSign:
    mov a,c
    ora a
    push b
    jz SyntaxError
    pop b
    sta Relation
    mov a,b
    cpi 2
    jnz NextSign
    call Expressions::Evaluate
    shld Address
    lda ValueKind
    lxi h,LeftKind
    cmp m
    jnz SyntaxError
    cpi TEXT_CODE
    jz CompareTexts
    lxi h,FirstNumber
    call Arithmetic::Subtract
    lda Relation
    rar
    jnc Greater
    call TestSign
    jz IsTrue

    ;; Checks for a >: the right side less the left is negative.
    ;; Also: IF8 (IMSB8K)
    Greater:
    lda Relation
    ani GREATER
    jz Less
    call TestSign
    jm IsTrue

    ;; Checks for a <.
    ;; Also: IF9 (IMSB8K)
    Less:
    lda Relation
    ani LESS
    jz Commands::RunNext
    call TestSign
    jm Commands::RunNext
    jz Commands::RunNext

    ;; Runs what follows. A line's number alone after THEN is a GOTO.
    ;; Also: TRUE (IMSB8K)
    IsTrue:
    lhld Address
    lxi d,GotoWord
    rst MATCH
    jz Goto
    lhld Address
    lxi d,GosubWord
    rst MATCH
    jz Gosub
    lhld Address
    lxi d,ThenWord
    rst MATCH
    jnz SyntaxError
    call CheckDigit
    jz Goto
    jmp Commands::RunWord

    ;; Compares two texts. The shorter one goes on with spaces.
    ;; Also: IFF (IMSB8K)
    CompareTexts:
    lxi h,LineBuffer
    mov b,m
    lxi d,TextBuffer
    ldax d
    mov c,a

    ;; Goes on with the next two characters.
    ;; Also: IFG (IMSB8K)
    NextCharacters:
    inx d
    inx h
    mov a,b
    ora a
    jnz CheckRight
    mvi m,' '

    ;; Looks for the end of the right side.
    ;; Also: IFH (IMSB8K)
    CheckRight:
    mov a,c
    ora a
    jnz CompareCharacters
    mvi a,' '
    stax d

    ;; Compares the two.
    ;; Also: IFI (IMSB8K)
    CompareCharacters:
    ldax d
    cmp m
    jc LeftIsGreater
    jnz LeftIsLess
    mov a,b
    dcr a
    jm CountRight
    mov b,a

    ;; Counts the right side's.
    ;; Also: IFJ (IMSB8K)
    CountRight:
    mov a,c
    dcr a
    jm CheckEnd
    mov c,a

    ;; Goes on until both texts have ended. Then they are equal. A count of 129 or more never goes down, so such a text
    ;; has no end here, and what is after it in memory is compared too.
    ;; Also: IFK (IMSB8K)
    CheckEnd:
    mov a,b
    ora c
    jnz NextCharacters
    mvi b,EQUAL

    ;; Checks whether the relation is among those of the IF.
    ;; Also: IFL (IMSB8K)
    CheckRelation:
    lda Relation
    ana b
    jz Commands::RunNext
    jmp IsTrue

    ;; The left side is greater.
    ;; Also: IFM (IMSB8K)
    LeftIsGreater:
    mvi b,GREATER
    jmp CheckRelation

    ;; The left side is less.
    ;; Also: IFN (IMSB8K)
    LeftIsLess:
    mvi b,LESS
    jmp CheckRelation
.endproc

;; LET, or a statement without a word: gives a variable or an element a value. A command that isn't one gets WHAT.
;; In: HL = the text with the variable
;; Also: LET (IMSB8K)
.proc Let
    call FindTarget
    push b
    push d
    rst SKIP_SPACES
    cpi '='
    jz ReadValue
    lda IsCommand
    ora a
    jz SyntaxError
    lxi h,WhatText
    call ShowText
    jmp Commands::ReadCommand

    ;; Reads the value and stores it.
    ;; Also: LET1 (IMSB8K)
    ReadValue:
    inx h
    call Expressions::Evaluate
    call EndStatement
    pop h
    pop d
    mov a,e
    ora a
    lda ValueKind
    jm StoreText
    cpi NUMBER_CODE
    jnz SyntaxError
    rst STORE
    jmp Commands::RunNext

    ;; Stores a text.
    ;; Also: LET2 (IMSB8K)
    StoreText:
    cpi TEXT_CODE
    jnz SyntaxError
    call SetText
    jmp Commands::RunNext
.endproc

;; Stores the text in <TextBuffer> in a variable.
;;
;; If the length is another, the variable is deleted, the ones below it move up over it, and it is put in anew after
;; them all.
;; In: HL = the variable's text
;; Also: LET2A (IMSB8K)
.proc SetText
    lxi d,TextBuffer
    ldax d
    sub m
    jz CopyText
    mov d,h
    mov e,l
    mov a,m
    inr a

    ;; Goes up from the text to the variable's name.
    ;; Also: LET3 (IMSB8K)
    FindName:
    inx d
    dcr a
    jnz FindName
    inx d
    inx d
    ldax d
    mov c,a
    inx d
    ldax d
    mov b,a
    push b
    dcx h

    ;; Moves the next variable up.
    ;; Also: LET4 (IMSB8K)
    MoveVariable:
    mov a,m
    ora a
    jz AddVariable
    push h
    dcx h
    dcx h
    mov b,m
    dcx h
    mov c,m
    pop h

    ;; Moves a byte.
    ;; Also: LET5 (IMSB8K)
    MoveByte:
    mov a,m
    stax d
    dcx h
    dcx d
    inx b
    mov a,b
    ora c
    jnz MoveByte
    jmp MoveVariable

    ;; Adds the variable at the end, with the distance for its text's length: the length and 5 bytes more.
    ;; Also: LET6 (IMSB8K)
    AddVariable:
    xchg
    pop b
    mov m,b
    dcx h
    mov m,c
    lxi d,TextBuffer
    ldax d
    mvi b,$FF
    adi VARIABLE_HEADER + 1
    jz MarkEnd
    jnc MarkEnd
    mvi b,$FE

    ;; Ends the variables after it.
    ;; Also: LET7 (IMSB8K)
    MarkEnd:
    cma
    inr a
    mov c,a
    dcx h
    mov m,b
    dcx h
    mov m,c
    rst ADD_NEXT
    .byte 3
    dad b
    mvi m,0
    inx h

    ;; Copies the text.
    ;; Also: LET8 (IMSB8K)
    CopyText:
    ldax d
    inr a
    mov b,a

    ;; Copies a byte.
    ;; Also: LET9 (IMSB8K)
    CopyByte:
    ldax d
    mov m,a
    inx h
    inx d
    dcr b
    jnz CopyByte
    ret
.endproc

;; NEXT: steps a loop's variable, and goes on after the FOR unless the loop has ended.
;;
;; With a colon after the NEXT, the FOR must have one too. If not, <HasMoreStatements> is still on from the NEXT's when
;; the FOR's line ends, so the next line is run from its length on. That is nearly always an SN error.
;; Also: NEXT (IMSB8K)
.proc Next
    call ReadVariable
    call EndStatement
    xchg
    shld LoopName
    push h
    lxi h,Loops
    mov b,m
    mov a,b
    ora a
    jz LoopError
    inx h
    pop d

    ;; Compares a loop's variable.
    ;; Also: NEXT1 (IMSB8K)
    CheckLoop:
    mov a,m
    inx h
    cmp d
    jnz NextLoop
    mov a,m
    cmp e
    jz StepVariable

    ;; Goes to the next loop.
    ;; Also: NEXT2 (IMSB8K)
    NextLoop:
    rst ADD_NEXT
    .byte .sizeof(Loop) - 1
    dcr b
    jnz CheckLoop
    jmp LoopError

    ;; Drops the loops after this one, and adds the step to the variable. The variable itself is only changed if the
    ;; loop goes on.
    ;; Also: NEXT3 (IMSB8K)
    StepVariable:
    lda Loops
    sub b
    inr a
    sta Loops
    inx h
    push h
    call FindVariable
    xchg
    shld Address
    rst LOAD
    pop h
    push h
    call Arithmetic::Add
    lxi h,FirstNumber
    rst STORE

    ; The limit.
    pop h
    push h
    rst ADD_NEXT
    .byte Loop::LIMIT - Loop::INCREMENT
    call Arithmetic::Subtract
    jz GoAround
    pop h
    push h
    mov a,m
    ora a
    lda Accumulator
    jm CheckDown
    ora a
    jm GoAround

    ;; Drops the loop, and goes on after the NEXT.
    ;; Also: NEXT7 (IMSB8K)
    EndLoop:
    lxi h,Loops
    dcr m
    pop d
    jmp Commands::RunNext

    ;; Checks for the end with a step below 0.
    ;; Also: NEXT5 (IMSB8K)
    CheckDown:
    ora a
    jm EndLoop

    ;; Goes on after the FOR with the new value.
    ;; Also: NEXT6 (IMSB8K)
    GoAround:
    pop h
    rst ADD_NEXT
    .byte Loop::AFTER - Loop::INCREMENT
    mov d,m
    inx h
    mov e,m
    inx h
    mov a,m
    sta Statement + 1
    inx h
    mov a,m
    sta Statement
    xchg
    call EndStatement
    lhld Statement
    inx h
    shld RunningLine
    lxi h,FirstNumber
    rst LOAD
    lhld Address
    rst STORE
    jmp Commands::RunNext
.endproc

;; INPUT: asks for values. A text in quotes before the variables is shown first.
;;
;; Values are taken from one line as long as there are commas, and then a new line is asked for.
;; Also: INPUT (IMSB8K)
.proc Input
    lxi d,LineWord
    push h
    rst MATCH
    jz InputLine
    pop d
    lxi h,LineBuffer
    shld Address
    mvi m,0
    xchg

    ;; Goes on with the next variable, or with a text to show.
    ;; Also: INPU1 (IMSB8K)
    NextVariable:
    rst SKIP_SPACES
    cpi SINGLE_QUOTE
    jz ShowText
    cpi '"'
    jnz ReadValue

    ;; Shows a text. C is the quote that ends it.
    ;; Also: INPU2 (IMSB8K)
    ShowText:
    mov c,a
    lxi d,LineBuffer

    ;; Copies a character. The end of the line isn't looked for, so a text without its other quote is read past it.
    ;; Also: INPU3 (IMSB8K)
    CopyCharacter:
    inx h
    mov a,m
    cmp c
    jz EndText
    stax d
    inx d
    jmp CopyCharacter

    ;; Shows the text, and skips a comma or a semicolon.
    ;; Also: INPU4 (IMSB8K)
    EndText:
    inx h
    xchg
    mvi m,END_OPEN
    call ShowLine
    xchg
    rst SKIP_SPACES
    cpi ','
    jz SkipComma
    cpi ';'
    jnz ReadValue

    ;; Skips it.
    ;; Also: INPU5 (IMSB8K)
    SkipComma:
    inx h

    ;; Finds the variable, and reads a line unless the last one has more.
    ;; Also: INPU6 (IMSB8K)
    ReadValue:
    call FindTarget
    push h
    push d
    lhld Address
    mov a,m
    cpi ','
    inx h
    jz Convert
    mvi a,'?'
    call ReadLine

    ;; Converts the number.
    ;; Also: INPU7 (IMSB8K)
    Convert:
    rst SKIP_SPACES
    mov a,c
    ora a
    jm ReadText
    call Conversion::Read
    rst SKIP_SPACES
    cpi ','
    jz StoreNumber
    ora a
    jnz ConversionError

    ;; Stores it.
    ;; Also: INPU8 (IMSB8K)
    StoreNumber:
    shld Address
    pop h
    rst STORE

    ;; Goes on after a comma.
    ;; Also: INPU9 (IMSB8K)
    CheckMore:
    pop h
    mov a,m
    cpi ','
    inx h
    jz NextVariable
    dcx h

    ;; Ends the statement.
    ;; Also: INPUB (IMSB8K)
    End:
    call EndStatement
    jmp Commands::RunNext

    ;; Takes a text.
    ;; Also: INPUA (IMSB8K)
    ReadText:
    call ReadTextValue
    shld Address
    jmp CheckMore
.endproc

;; INPUT LINE: reads a whole line into a text, with its commas, its quotes and its spaces.
;; Also: INPL (IMSB8K)
.proc InputLine
    pop d
    call ReadVariable
    mov a,e
    ora a
    jp SyntaxError
    call FindVariable
    push d
    call EndStatement
    mvi a,1
    sta KeepsLine
    mvi a,'?'
    call ReadLine
    mvi b,0
    lxi d,TextBuffer + 1
    lxi h,LineBuffer + 1

    ;; Copies a character.
    ;; Also: INPL1 (IMSB8K)
    CopyCharacter:
    mov a,m
    ora a
    jz EndText
    inr b
    stax d
    inx d
    inx h
    jmp CopyCharacter

    ;; Stores the text.
    ;; Also: INPL2 (IMSB8K)
    EndText:
    sta KeepsLine
    mov a,b
    sta TextBuffer
    pop h
    call SetText
    jmp Commands::RunNext
.endproc

;; READ: gives variables the values of the DATA statements.
;; In: HL = the text after the word
;; Also: READ (IMSB8K)
.proc Read
    rst SKIP_SPACES
    call FindTarget
    push h
    push d
    lhld DataPointer
    mov a,m
    ora a
    jnz ReadValue
    inx h

    ;; Looks for the next line that starts with DATA. HL is at a line.
    ;; Also: READ1 (IMSB8K)
    FindData:
    mov a,m
    shld DataPointer
    ora a
    jz NoData
    rst ADD_NEXT
    .byte .sizeof(Line)
    lxi d,DataWord
    rst MATCH
    jz ReadValue
    lhld DataPointer
    mov e,m
    mvi d,0
    dad d
    jmp FindData

    ;; Reads a value.
    ;; Also: READ2 (IMSB8K)
    ReadValue:
    rst SKIP_SPACES
    mov a,c
    ora a
    jm ReadText
    call Conversion::Read
    mov a,m
    cpi ','
    jnz CheckEnd
    inx h

    ;; Stores the number.
    ;; Also: READ3 (IMSB8K)
    StoreNumber:
    shld DataPointer
    pop h
    rst STORE

    ;; Goes on after a comma.
    ;; Also: READ4 (IMSB8K)
    CheckMore:
    pop h
    mov a,m
    cpi ','
    inx h
    jz Read
    dcx h
    jmp Input::End

    ;; The line must end after a value without a comma.
    ;; Also: READ5 (IMSB8K)
    CheckEnd:
    ora a
    jz StoreNumber
    jmp ConversionError

    ;; Reads a text.
    ;; Also: READ6 (IMSB8K)
    ReadText:
    call ReadTextValue
    mov a,m
    cpi ','
    jz SkipComma
    ora a
    jnz CheckEnd
    jmp KeepPlace

    ;; Skips the comma.
    ;; Also: READ7 (IMSB8K)
    SkipComma:
    inx h

    ;; Keeps the place for the next value.
    ;; Also: READ8 (IMSB8K)
    KeepPlace:
    shld DataPointer
    jmp CheckMore
.endproc

;; The OUT statement: sends a byte to a port.
;;
;; The port's number is made a byte after its expression has ended, as a routine with the OUT for it is put together in
;; <PortRoutine>.
;; Also: OUTP (IMSB8K)
.proc Output
    call Expressions::Evaluate
    mov a,m
    cpi ','
    jnz SyntaxError
    inx h
    call GetByte
    lxi d,PortRoutine
    xchg
    mvi m,OUT_INSTRUCTION
    inx h
    mov m,a
    inx h
    mvi m,RETURN_INSTRUCTION
    xchg
    call Expressions::Evaluate
    call EndStatement
    call GetByte
    call PortRoutine
    jmp Commands::RunNext
.endproc

;; The 8080's OUT.
OUT_INSTRUCTION = $D3

;; The 8080's RET.
RETURN_INSTRUCTION = $C9

;; STOP: ends the program, for CON to go on with the next line.
;; Also: STOP (IMSB8K)
.proc Stop
    call EndStatement
    lxi h,StopText
    call ShowText
    call ShowLineNumber
    lda IsImmediate
    ora a
    jnz Commands::ShowReady
    sta HasMoreStatements
    lhld Statement
    mov e,m
    mvi d,0
    dad d
    inx h
    shld RunningLine
    lxi d,LineNumberText
    call WriteLineNumber
    xchg
    mvi m,0
    jmp Commands::ShowReady
.endproc

;; RANDOMIZE: goes on with the random numbers where they were before the last RUN.
;; Also: RANDO (IMSB8K)
.proc Randomize
    call EndStatement
    mvi a,1
    sta KeepsRandom
    lxi d,TrueRandomNumbers
    lxi h,RandomNumbers
    mvi b,RANDOM_SIZE
    call CopyToHL
    jmp Commands::RunNext
.endproc

;; ON: takes the line with the value's number from a list, for a GOTO or a GOSUB.
;; Also: ON (IMSB8K)
.proc On
    call Expressions::Evaluate
    call GetByte
    ora a
    jz SyntaxError
    mov c,a
    dcr c
    xra a
    sta Relation
    lxi d,GotoWord
    push h
    rst MATCH
    jz FindNumber
    pop h
    lxi d,GosubWord
    rst MATCH
    jnz SyntaxError
    mvi a,1
    sta Relation
    push h

    ;; Goes on to the number. The stack has an address that isn't needed any more.
    ;; Also: ON3 (IMSB8K)
    FindNumber:
    pop d

    ;; Finds the start of the next number, unless C is 0.
    ;; Also: ON3A (IMSB8K)
    NextNumber:
    mov a,c
    ora a
    jz CheckNumber
    rst SKIP_SPACES
    ora a
    jz SyntaxError
    cpi ','
    jnz SkipDigit
    inx h
    jmp NextNumber

    ;; Passes over its digits.
    ;; Also: ON4 (IMSB8K)
    SkipDigit:
    call CheckDigit
    jnz CountNumber
    inx h
    jmp SkipDigit

    ;; Counts it.
    ;; Also: ON5 (IMSB8K)
    CountNumber:
    dcr c
    jnz NextNumber

    ;; Finds the number asked for. If the list is shorter, that is an SN error.
    ;; Also: ON6 (IMSB8K)
    CheckNumber:
    call CheckNotEnd
    cpi ','
    jnz ReadNumber
    inx h
    jmp CheckNumber

    ;; Reads it.
    ;; Also: ON7 (IMSB8K)
    ReadNumber:
    call CheckDigit
    jnz SyntaxError
    call ReadLineNumber

    ;; Passes over the rest of the list.
    ;; Also: ON8 (IMSB8K)
    SkipRest:
    mov a,m
    call CheckEnd
    jz GoToNumber
    inx h
    jmp SkipRest

    ;; Goes to the line, or calls it.
    ;; Also: ON9 (IMSB8K)
    GoToNumber:
    call EndStatement
    lda Relation
    ora a
    jnz CallLine
    jmp GoToLine
.endproc

;; CHANGE: turns a text into an array of its length and its characters' codes, or such an array into a text.
;;
;; The array's elements are taken as they lie in memory, from (0,0). So an array of more than one column has a text
;; along its rows.
;; Also: CHANG (IMSB8K)
.proc Change
    call ReadVariable
    mov a,e
    ora a
    jp MakeText
    call FindVariable
    push d
    lxi d,ToWord
    rst MATCH
    jnz SyntaxError
    call ReadVariable
    mov a,d
    ori ARRAY
    mov d,a
    call FindVariable
    rst ADD_NEXT
    .byte <-(ARRAY_HEADER + NUMBER_SIZE - 1)
    pop d
    xchg
    call EndStatement
    xchg
    pop d
    ldax d
    mov b,a
    inr b

    ;; Stores the length, or a character's code, in the next element. More than the array has go on into the variables
    ;; below it.
    ;; Also: CHA1 (IMSB8K)
    StoreCode:
    push b
    push d
    push h
    call Functions::FromByte
    pop h
    rst STORE
    rst ADD_NEXT
    .byte <-(2 * NUMBER_SIZE)
    pop d
    pop b
    inx d
    ldax d
    dcr b
    jnz StoreCode
    jmp Commands::RunNext

    ;; Turns an array into a text.
    ;; Also: CHA2 (IMSB8K)
    MakeText:
    mov a,d
    ori ARRAY
    mov d,a
    call FindVariable
    rst ADD_NEXT
    .byte <-(ARRAY_HEADER + NUMBER_SIZE - 1)
    xthl
    lxi d,ToWord
    rst MATCH
    jnz SyntaxError
    call ReadVariable
    mov a,e
    ora a
    jp SyntaxError
    call EndStatement
    call FindVariable
    pop h
    push d
    lxi d,TextBuffer
    push d
    rst LOAD
    rst ADD_NEXT
    .byte <-(2 * NUMBER_SIZE)
    push h
    call GetByte
    pop h
    pop d
    mov b,a
    inr b

    ;; Takes the next element as a character. This is also done once more than the length, for a byte that doesn't
    ;; count.
    ;; Also: CHA3 (IMSB8K)
    StoreCharacter:
    stax d
    inx d
    push b
    push d
    rst LOAD
    rst ADD_NEXT
    .byte <-(2 * NUMBER_SIZE)
    push h
    call GetByte
    pop h
    pop d
    pop b
    dcr b
    jnz StoreCharacter
    pop h
    call SetText
    jmp Commands::RunNext
.endproc

;; DIM: makes an array, with a last row and a last column. The array is first made with <DEFAULT_ELEMENTS>, and then its
;; header is written anew.
;;
;; An array that is there already gets the new rows and columns if they need no more bytes than it has.
;; Also: DIM (IMSB8K)
.proc Dimension
    call ReadVariable
    jp SyntaxError
    call FindVariable
    xthl
    push psw
    mvi a,$FF
    sta IsSubscript
    call Expressions::Evaluate
    pop psw
    xthl
    push d
    push b
    inx b
    inx d
    push h
    push psw
    lxi h,0

    ;; Multiplies the rows by the columns.
    ;; Also: DIM1 (IMSB8K)
    AddRows:
    dad d
    dcx b
    mov a,b
    ora c
    jnz AddRows
    pop psw
    pop d
    dad h
    dad h
    lxi b,ARRAY_HEADER
    jm DimensionAgain
    push h
    dad b
    xchg
    dcx h
    dcx h
    mov a,e
    cma
    adi 1
    mov e,a
    mov a,d
    cma
    aci 0
    mov m,a
    dcx h
    mov m,e
    xchg
    pop h
    mov b,h
    mov c,l
    xchg
    pop d
    dcx h
    mov m,d
    dcx h
    mov m,e
    pop d
    dcx h
    mov m,d
    dcx h
    mov m,e
    dcx h

    ;; Clears the elements.
    ;; Also: DIM2 (IMSB8K)
    ClearByte:
    mvi m,0
    dcx h
    dcx b
    mov a,b
    ora c
    jnz ClearByte
    mvi m,0

    ;; Goes on after a comma.
    ;; Also: DIM3 (IMSB8K)
    CheckMore:
    pop h
    mov a,m
    cpi ','
    jnz End
    inx h
    jmp Dimension

    ;; Ends the statement.
    ;; Also: DIM4 (IMSB8K)
    End:
    call EndStatement
    jmp Commands::RunNext
.endproc

;; Gives an array that is there new rows and columns.
;; In: HL = the bytes of the new elements, DE = the array, BC = <ARRAY_HEADER>, the stack = the last row, the last
;; column and the statement
;; Also: REDIM (IMSB8K)
.proc DimensionAgain
    dad b
    dcx d
    dcx d
    ldax d
    mov b,a
    dcx d
    ldax d
    mov c,a
    dad b
    mov a,h
    ora a
    jm StoreHeader
    jnz SyntaxError
    mov a,l
    ora a
    jnz SyntaxError

    ;; Stores the new last row and last column.
    ;; Also: REDM1 (IMSB8K)
    StoreHeader:
    xchg
    dcx h
    pop d
    mov m,d
    dcx h
    mov m,e
    pop d
    dcx h
    mov m,d
    dcx h
    mov m,e
    jmp Dimension::CheckMore
.endproc

.endscope
