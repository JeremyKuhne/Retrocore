; retrocore: style=strict
;; 4K BASIC's statements, for Basic4K.asm.

;; The statements. Each is entered with HL after its word, and goes on to <Commands::RunNext>, or to
;; <Commands::RunLine> at another line. STOP has no routine here.
.scope Statements

;; GOSUB line: leaves the address of its line and a <GOSUB_MARK> on the stack, and goes to the line.
;; Also: GOSUB (IMSB4K)
.proc Gosub
    xchg
    lhld Statement
    push h
    mvi a,GOSUB_MARK
    push psw
    xchg
    ; Falls into Goto.
.endproc

;; GOTO line: goes on with the line. Typed without a line number of its own, it does nothing.
;;
;; The first two digits and the last two are compared on their own, and the search ends at the first line that has
;; neither pair below the ones wanted. If its last two are the same it is taken, whatever its first two are. So without
;; a line 10, GOTO 10 goes to 110, unless a line such as 20 comes before it, which is an error.
;; Also: GOTO (IMSB4K)
.proc Goto
    call ReadLineNumber
    lxi h,Program

    ;; Compares a line's number.
    ;; Also: GOTO1 (IMSB4K)
    NextLine:
    mov a,m
    ora a
    jz Errors::NoSuchLine
    inx h
    mov a,m
    cmp b
    jc Lower
    inx h
    mov a,m
    dcx h
    cmp c
    jc Lower
    jnz Errors::NoSuchLine
    dcx h
    shld Statement
    jmp Commands::RunLine

    ;; Goes on to the next line.
    ;; In: HL = the address of the line's number
    ;; Also: GOTO2 (IMSB4K)
    Lower:
    dcx h
    mov e,m
    mvi d,0
    dad d
    jmp NextLine
.endproc

;; RETURN: goes on after the last GOSUB.
;;
;; The address that each finished loop leaves on the stack is still there, so a subroutine that has run a loop to its
;; end gets an error here (see <Next>).
;; Also: RETUR (IMSB4K)
.proc Return
    pop psw
    cpi GOSUB_MARK
    jnz Errors::NoGosub
    pop h
    shld Statement
    jmp Commands::RunNext
.endproc

;; PRINT items: shows numbers and texts in quotes. A comma after an item goes on to the next tab stop, and a semicolon
;; goes on where the item ended. Either at the end leaves the line open. Items need nothing between them.
;; Also: PRINT (IMSB4K)
.proc Print
    xra a
    sta LeavesLineOpen

    ;; Looks at the next item.
    ;; Also: PR1 (IMSB4K)
    NextItem:
    lxi d,LineBuffer
    rst SKIP_SPACES
    cpi '"'
    jnz NotText

    ;; Copies the next character of a text.
    ;; Also: PR2 (IMSB4K)
    NextCharacter:
    inx h
    mov a,m
    ora a
    jz Errors::Syntax

    ;; Looks for the text's end.
    ;; Also: PR3 (IMSB4K)
    CheckQuote:
    cpi '"'
    jnz StoreCharacter
    inx h

    ;; Shows the item.
    ;; In: DE = the address after it in <LineBuffer>, HL = the rest of the statement
    ;; Also: PRNXT (IMSB4K)
    ShowItem:
    mvi a,END_OPEN
    stax d
    push h
    call Terminal::WriteLine
    pop h
    jmp Print

    ;; Ends the statement.
    ;; Also: PR4 (IMSB4K)
    AtEnd:
    lda LeavesLineOpen
    ora a
    cz Terminal::StartLine
    jmp Commands::RunNext

    ;; Stores a character of a text.
    ;; Also: PR5 (IMSB4K)
    StoreCharacter:
    stax d
    inx d
    jmp NextCharacter

    ;; Takes anything but a text.
    ;; Also: PR6 (IMSB4K)
    NotText:
    ora a
    jz AtEnd
    cpi ','
    jz Tab
    cpi ';'
    jz AfterItem

    ; A number, with a space after it.
    push d
    call Expressions::Evaluate
    pop d
    push h
    xchg
    call Conversion::Write
    inx h
    mvi m,' '
    inx h
    xchg
    pop h
    jmp ShowItem

    ;; Goes on to the next tab stop, or starts a line after the last.
    ;; Also: PR7 (IMSB4K)
    Tab:
    lda Column
    cpi LAST_TAB
    jnc TabToNewLine
    mov b,a
    xra a

    ;; Looks for the first stop after the column.
    ;; Also: TBLP (IMSB4K)
    NextStop:
    cmp b
    jz StopIsPassed
    jnc MoveToStop

    ;; Goes on to the next.
    ;; Also: TBLP2 (IMSB4K)
    StopIsPassed:
    adi TAB_WIDTH
    jmp NextStop

    ;; Works out the spaces.
    ;; Also: TBON (IMSB4K)
    MoveToStop:
    sta Column
    sub b
    mov b,a

    ;; Writes a space. <Terminal::Write> is called to wait for the 8251's room, but writes A too: the count of the
    ;; spaces, as a control character, and then a space. The next space takes that character's place in the 8251, unless
    ;; it is being sent already.
    ;; Also: TBSPA (IMSB4K)
    NextSpace:
    call Terminal::Write
    mvi a,' '
    out TERMINAL_DATA
    dcr b
    jnz NextSpace

    ;; Goes past the comma or semicolon. A isn't 0.
    ;; Also: PR8 (IMSB4K)
    AfterItem:
    inx h
    sta LeavesLineOpen
    jmp NextItem

    ;; Starts a line.
    ;; Also: TBEND (IMSB4K)
    TabToNewLine:
    call Terminal::StartLine
    jmp AfterItem

    ;; The columns between tab stops.
    TAB_WIDTH = 14

    ;; The last tab stop.
    LAST_TAB = 4 * TAB_WIDTH
.endproc

;; FOR variable = first TO limit `STEP` step: starts a loop, or goes on after its NEXT if the first value is past the
;; limit. The step is 1 without one.
;;
;; A loop still in the table should give its place to a new one with its variable. But the comparison of the second
;; characters is the wrong way round: only a loop with the same letter and another digit gives its place, so FOR I1 in a
;; loop of I takes that loop's, while each new FOR I takes another.
;; Also: FOR (IMSB4K)
.proc For
    call ReadVariable
    xchg
    shld LoopName
    xchg
    cpi '='
    jnz Errors::Syntax
    inx h
    call Expressions::Evaluate
    push h
    lhld LoopName
    xchg
    call FindVariable
    xchg
    shld Address
    rst STORE
    pop h
    lxi d,Words::To
    rst MATCH
    jnz Errors::Syntax
    call Expressions::Evaluate
    push h
    lxi h,FirstNumber
    rst STORE
    lxi h,Constants::One
    rst LOAD
    pop h
    mov a,m
    ora a
    jz StoreStep
    lxi d,Words::Step
    rst MATCH
    jnz Errors::Syntax

    ;; Works the step out.
    ;; Also: FORST (IMSB4K)
    ReadStep:
    call Expressions::Evaluate

    ;; Stores the step, and finds out if the loop is to run at all.
    ;; Also: NOSTP (IMSB4K)
    StoreStep:
    lxi h,StepNumber
    rst STORE
    call Arithmetic::Test
    push psw
    lxi h,FirstNumber
    rst LOAD
    lhld Address
    call Arithmetic::Subtract
    pop psw
    jp StepsUp

    ;; Compares for a step down.
    ;; Also: FORXE (IMSB4K)
    StepsDown:
    call Arithmetic::Test
    jz AddLoop
    jm AddLoop
    jmp FindNext

    ;; Compares for a step up, or of 0.
    ;; Also: FORPO (IMSB4K)
    StepsUp:
    call Arithmetic::Test
    jm FindNext

    ;; Puts the loop in the table.
    ;; Also: FORTA (IMSB4K)
    AddLoop:
    lxi d,Loops
    lhld LoopName
    xchg
    mov a,m
    mov b,a
    mvi c,1
    ora a
    inx h
    jz StoreLoop

    ;; Compares a loop's variable.
    ;; Also: FORLP (IMSB4K)
    NextLoop:
    mov a,m
    cmp d
    jnz SkipLoop
    inx h
    mov a,m
    dcx h
    cmp e
    jnz StoreLoop

    ;; Goes on to the next.
    ;; Also: FORNO (IMSB4K)
    SkipLoop:
    rst ADD_NEXT
    .byte .sizeof(Loop)
    inr c
    dcr b
    jnz NextLoop

    ;; Stores the loop, which is the last one now.
    ;; In: HL = its place, C = its number from 1
    ;; Also: FOREQ (IMSB4K)
    StoreLoop:
    mov a,c
    cpi MOST_LOOPS + 1
    jnc Errors::TooManyLoops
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
    lda Statement + 1
    mov m,a
    inx h
    lda Statement
    mov m,a
    jmp Commands::RunNext

    ;; Looks in the lines after this one for a NEXT of the variable, and goes on after it.
    ;; Also: LNEXT (IMSB4K)
    FindNext:
    lhld Statement
    mov e,m
    mvi d,0
    dad d
    mov a,m
    ora a
    jz Errors::NoNext
    shld Statement
    rst ADD_NEXT
    .byte .sizeof(Line)
    rst SKIP_SPACES
    lxi d,Words::Next
    rst MATCH
    jnz FindNext
    rst SKIP_SPACES
    lda LoopName + 1
    cmp m
    jnz FindNext
    lda LoopName
    inx h
    cpi ' '
    jz AfterName
    cmp m
    jnz FindNext

    ;; Checks that nothing follows. After a name with a digit, the digit does, as HL is still at it, so that NEXT is
    ;; never found.
    ;; Also: FORN1 (IMSB4K)
    AfterName:
    rst SKIP_SPACES
    ora a
    jnz FindNext
    jmp Commands::RunNext
.endproc

;; IF left relation right THEN line: goes to the line if the relation is true. The relation is one or two of the
;; signs for less, equal and greater.
;; Also: IF (IMSB4K)
.proc If
    call Expressions::Evaluate
    push h
    lxi h,FirstNumber
    rst STORE
    pop h
    xra a
    mov c,a
    mov b,a

    ;; Reads the next character of the relation, up to two.
    ;; Also: IFREL (IMSB4K)
    NextCharacter:
    mov a,m
    inr b
    cpi '='
    jnz NotEqual
    inr c
    inx h

    ;; Looks for >.
    ;; Also: IFEQ (IMSB4K)
    NotEqual:
    cpi '>'
    jnz NotGreater
    inr c
    inr c
    inx h

    ;; Looks for <.
    ;; Also: IFGT (IMSB4K)
    NotGreater:
    cpi '<'
    jnz NotLess
    mov a,c
    adi LESS
    mov c,a
    inx h

    ;; Goes on to the next character.
    ;; Also: IFLT (IMSB4K)
    NotLess:
    mov a,c
    ora a
    jz Errors::Syntax
    sta Relation
    mov a,b
    cpi 2
    jnz NextCharacter

    ; Takes the left side from the right.
    call Expressions::Evaluate
    push h
    lxi h,FirstNumber
    call Arithmetic::Subtract
    pop h
    lda Relation
    rar
    jnc TestGreater
    call Arithmetic::Test
    jz IsTrue

    ;; Tests for >.
    ;; Also: IFNOT (IMSB4K)
    TestGreater:
    lda Relation
    ani GREATER
    jz TestLess
    call Arithmetic::Test
    jm IsTrue

    ;; Tests for <.
    ;; Also: IFNTX (IMSB4K)
    TestLess:
    lda Relation
    ani LESS
    jz Commands::RunNext
    call Arithmetic::Test
    jm Commands::RunNext
    jz Commands::RunNext

    ;; Goes to the line after THEN.
    ;; Also: TRUE (IMSB4K)
    IsTrue:
    lxi d,Words::Then
    rst MATCH
    jnz Errors::Syntax
    jmp Goto

    ;; What > adds to <Relation>. An = adds 1.
    GREATER = 2

    ;; What < adds.
    LESS = 4
.endproc

;; LET variable = value, with or without the LET. Whatever follows the value is not looked at.
;; Also: LET (IMSB4K)
.proc Let
    call ReadVariable
    cpi '='
    jnz Errors::Syntax
    call FindVariable
    push d
    inx h
    call Expressions::Evaluate
    pop h
    rst STORE
    jmp Commands::RunNext
.endproc

;; NEXT variable: adds the step, and goes round the loop again unless that is past the limit. The loops inside it are
;; forgotten.
;;
;; A loop that ends leaves its variable as it was the last time round, and one word on the stack, which <Return> then
;; finds.
;; Also: NEXT (IMSB4K)
.proc Next
    call ReadVariable
    xchg
    shld LoopName
    push h
    lxi h,Loops
    mov b,m
    mov a,b
    ora a
    jz Errors::NoNext
    inx h
    pop d

    ;; Compares a loop's variable.
    ;; Also: NXLP (IMSB4K)
    NextLoop:
    mov a,m
    inx h
    cmp d
    jnz SkipLoop
    mov a,m
    cmp e
    jz Found

    ;; Goes on to the next.
    ;; Also: NXNE (IMSB4K)
    SkipLoop:
    rst ADD_NEXT
    .byte .sizeof(Loop) - 1
    dcr b
    jnz NextLoop
    jmp Errors::NoNext

    ;; Works out the new value.
    ;; Also: NXEQ (IMSB4K)
    Found:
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

    ; Compares it with the limit, by the step's sign.
    pop h
    push h
    rst ADD_NEXT
    .byte Loop::LIMIT - Loop::INCREMENT
    call Arithmetic::Subtract
    call Arithmetic::Test
    jz GoAround
    pop h
    push h
    mov a,m
    ora a
    lda Accumulator
    jm StepsDown

    ;; Ends the loop above the limit.
    ;; Also: NXTPO (IMSB4K)
    StepsUp:
    ora a
    jm GoAround
    jmp EndLoop

    ;; Ends the loop below the limit.
    ;; Also: NXTNE (IMSB4K)
    StepsDown:
    ora a
    jm EndLoop

    ;; Stores the value, and goes on after the FOR.
    ;; Also: NXTZR (IMSB4K)
    GoAround:
    pop h
    rst ADD_NEXT
    .byte Loop::STATEMENT - Loop::INCREMENT
    mov d,m
    inx h
    mov e,m
    xchg
    shld Statement
    lxi d,FirstNumber
    lhld Address
    mvi b,NUMBER_SIZE
    call CopyToHL
    jmp Commands::RunNext

    ;; Forgets the loop.
    ;; Also: NEXTZ (IMSB4K)
    EndLoop:
    lxi h,Loops
    dcr m
    jmp Commands::RunNext
.endproc

;; INPUT variables: reads numbers from the terminal, with commas between them, on as many lines as it takes.
;; Also: INPUT (IMSB4K)
.proc Input
    lxi d,LineBuffer
    xchg
    shld Address
    mvi m,0
    xchg

    ;; Reads the next variable's number.
    ;; Also: IN1 (IMSB4K)
    NextVariable:
    call ReadVariable
    call FindVariable
    push h
    push d
    lhld Address
    mov a,m
    cpi ','
    inx h
    jz ReadNumber
    ora a
    jnz Errors::Syntax
    mvi a,'?'
    call Terminal::ReadLine

    ;; Reads it from the line.
    ;; Also: IN2 (IMSB4K)
    ReadNumber:
    call Conversion::Read
    shld Address
    pop h
    rst STORE
    pop h
    rst SKIP_SPACES
    cpi ','
    inx h
    jz NextVariable
    dcx h
    jmp Commands::RunNext
.endproc

;; READ variables: reads numbers from the program's DATA statements, in their order.
;; Also: READ (IMSB4K)
.proc Read
    call ReadVariable
    call FindVariable
    push h
    push d
    lhld DataPointer
    mov a,m
    ora a
    jnz ReadNumber
    inx h

    ;; Looks at the next line.
    ;; Also: DATAN (IMSB4K)
    NextLine:
    mov a,m
    shld DataPointer
    ora a
    jz Errors::OutOfData
    inx h
    shld DataLine
    inx h
    inx h
    rst SKIP_SPACES
    lxi d,Words::Data
    rst MATCH
    jz ReadNumber
    lhld DataPointer
    mov e,m
    mvi d,0
    dad d
    jmp NextLine

    ;; Reads the number.
    ;; Also: NOTDT (IMSB4K)
    ReadNumber:
    call Conversion::Read
    mov a,m
    cpi ','
    jnz NotComma
    inx h

    ;; Stores it, and goes on to the next variable.
    ;; Also: DATOK (IMSB4K)
    StoreNumber:
    shld DataPointer
    pop h
    rst STORE
    pop h
    mov a,m
    cpi ','
    inx h
    jz Read
    dcx h
    jmp Commands::RunNext

    ;; Allows only the line's end after a number. An error is the DATA line's.
    ;; Also: NOTCO (IMSB4K)
    NotComma:
    ora a
    jz StoreNumber
    lhld DataLine
    shld RunningLine
    jmp Errors::Syntax
.endproc

.endscope
