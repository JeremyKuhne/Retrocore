; retrocore: style=strict
;; 8K BASIC's commands, and how it runs a program, for Basic8K.asm.

;; The commands, and the running of statements. A command starts with HL at the text after its word.
.scope Commands

;; Shows a text, and then READY.
;; In: HL = the text
;; Also: RDYM (IMSB8K)
.proc ShowTextAndReady
    call ShowText
    ; Falls into ShowReady.
.endproc

;; Shows READY.
;; Also: RDY (IMSB8K)
.proc ShowReady
    lxi h,ReadyText
    call ShowText
    ; Falls into ReadCommand.
.endproc

;; Reads a line and does what it says, over and over. A line that starts with a number goes into the program, and any
;; other is run.
;;
;; The line is put together as a <Line> in <NewLine>. A line with a number and nothing else has 4 bytes, and only
;; deletes. 0 isn't a line number: a line that starts with it is run.
;; Also: GETCM (IMSB8K)
.proc ReadCommand
    mvi a,':'
    sta IsCommand
    lhld StackStart
    sphl
    call ReadLine
    call ReadLineNumber
    mov a,b
    ora c
    jz RunCommand
    push b
    lxi d,NewLine + Line::NUMBER
    xchg
    mov m,b
    inx h
    mov m,c
    inx h
    mvi b,.sizeof(Line)

    ;; Copies the text and the 0 after it, and then looks for a line with the number.
    ;; Also: EDIT1 (IMSB8K)
    CopyCharacter:
    ldax d
    mov m,a
    inr b
    inx h
    inx d
    ora a
    jnz CopyCharacter
    mov a,b
    sta NewLine
    pop b
    call FindLine
    push h
    jc InsertLine
    ; Falls into DeleteLine.
.endproc

;; Deletes a line by moving up what follows it, and goes on to <InsertLine>.
;; In: HL = the line, and its address on the stack
;; Also: EDIT2 (IMSB8K)
.proc DeleteLine
    mov d,h
    mov e,l
    mvi b,0
    mov c,m
    dad b

    ;; Moves the next line up.
    ;; Also: EDIT3 (IMSB8K)
    MoveLine:
    mov a,m
    ora a
    jz MarkEnd
    mov b,a
    call CopyFromHL
    jmp MoveLine

    ;; Ends the program after the last one.
    ;; Also: EDIT8 (IMSB8K)
    MarkEnd:
    xchg
    mov m,a
    shld ProgramEnd
    ; Falls into InsertLine.
.endproc

;; Puts <NewLine> into the program, if it has any text, by moving down what is from there on, from the end. The address
;; where it goes is on the stack.
;;
;; The address in <ProgramEnd> isn't checked against <Variables>, so a program that is too long overwrites them.
;; Also: EDIT5 (IMSB8K)
.proc InsertLine
    lda NewLine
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

    ;; Moves a byte down, and stops below the line's address.
    ;; Also: EDIT6 (IMSB8K)
    MoveByte:
    ldax d
    mov m,a
    dcx d
    dcx h
    mov a,d
    cmp b
    jz CompareLow
    jnc MoveByte

    ;; Compares the low bytes of the addresses.
    ;; Also: EDIT7 (IMSB8K)
    CompareLow:
    mov a,e
    cmp c
    jnc CheckBoundary
    jmp CopyText

    ;; If the line's address ends in $00, the move has passed it at the address below, which ends in $FF. The high bytes
    ;; aren't compared for this. So if the program goes on for 256 bytes or more from there, the move stops 256 bytes
    ;; too early, and the line goes into the middle of others.
    ;; Also: ED7A (IMSB8K)
    CheckBoundary:
    cma
    cmp c
    jnz MoveByte
    ora a
    jnz MoveByte

    ;; Copies the line into the space.
    ;; Also: ED7B (IMSB8K)
    CopyText:
    inx d
    lxi h,NewLine
    mov b,m
    call CopyFromHL
    jmp ReadCommand
.endproc

;; Clears <Loops>, the modes and the switches up to <ClearedMemoryEnd>, and starts the random numbers over.
;; Out: HL = <TrueRandomNumbers>
;; Also: IRAM (IMSB8K)
.proc ClearMemory
    lxi h,Memory
    mvi b,ClearedMemoryEnd - Memory
    call Clear
    lxi d,FirstRandomNumbers
    lxi h,RandomNumbers
    mvi b,RANDOM_SIZE
    jmp CopyToHL
.endproc

;; Runs the line typed as a statement without a line number.
;; In: A = 0
;; Also: EXEC (IMSB8K)
.proc RunCommand
    sta HasMoreStatements
    sta IsInDefinition
    inr a
    sta IsImmediate
    lxi h,LineBuffer + 1
    lxi d,NewLine

    ;; Copies the line to <NewLine>, since a statement may use <LineBuffer>.
    ;; Also: EXEC1 (IMSB8K)
    CopyCharacter:
    mov a,m
    stax d
    inx d
    inx h
    ora a
    jnz CopyCharacter
    lxi h,Constants::NoLineNumber
    shld RunningLine
    lxi h,NewLine
    jmp RunStatement
.endproc

;; NEW: deletes the program and the variables. NEW* deletes only the program.
;; In: HL = the text after the word
;; Also: NEW (IMSB8K)
.proc New
    push h
    lxi h,ReadCommand
    xthl
    rst SKIP_SPACES
    sbi '*'
    jz ClearProgram

    ;; Deletes the variables.
    ;; Also: NEW0 (IMSB8K)
    ClearVariables:
    xra a
    lhld Variables
    mov m,a

    ;; Deletes the program. A is 0.
    ;; Also: NEW1 (IMSB8K)
    ClearProgram:
    lxi h,Program
    shld ProgramEnd
    mov m,a
    ret
.endproc

;; FRE: shows how many bytes there are between the program and the first variable. The variables themselves, which are
;; below that, aren't taken off.
;; Also: FREE (IMSB8K)
.proc ShowFreeMemory
    lhld Variables
    xchg
    lhld ProgramEnd
    mov a,e
    sub l
    mov e,a
    mov a,d
    sbb h
    mov d,a
    call FromWord
    lxi h,LineBuffer
    call Conversion::Write
    mvi m,0
    call ShowLine
    jmp ReadCommand
.endproc

;; TAPE: starts the paper tape's reader. What it reads isn't shown, until KEY.
;; Also: TAPE (IMSB8K)
.proc ReadTape
    mvi a,TAPE_READS
    sta TapeMode
    mvi a,READER_ON
    call ShowCharacter
    jmp ReadCommand
.endproc

;; END, and the end of the program. After SAVE it puts KEY on the tape, for when the tape is read.
;; Also: ENDIT (IMSB8K)
.proc End
    lda TapeMode
    cpi TAPE_PUNCHES
    jnz ShowReady
    lxi h,KeyWord
    call ShowText
    call PunchGap
    ; Falls into ReadKeys.
.endproc

;; KEY: stops the paper tape, and shows READY.
;; Also: KEY (IMSB8K)
.proc ReadKeys
    xra a
    sta TapeMode
    lxi h,TapeOffText
    jmp ShowTextAndReady
.endproc

;; Punches 25 rubouts, before the program or after it.
;; Out: A = 0, B = 0, zero = set
;; Keeps: C, D, E, H, L
;; Also: HDRTL (IMSB8K)
.proc PunchGap
    mvi b,25

    ;; Punches one.
    ;; Also: HDR1 (IMSB8K)
    NextRubout:
    mvi a,DELAY_CHARACTER
    call ShowCharacter
    dcr b
    xra a
    cmp b
    rz
    jmp NextRubout
.endproc

;; RUN: deletes the variables, and runs the program from its first line.
;; Also: RUNCM (IMSB8K)
.proc Run
    xra a
    lhld Variables
    mov m,a
    ; Falls into RunWithData.
.endproc

;; XEQ: runs the program with the variables that there are.
;; Also: XEQ (IMSB8K)
.proc RunWithData
    call ClearMemory
    lxi h,Program - 1
    shld DataPointer
    mvi m,0
    inx h
    shld Statement
    jmp RunLine
.endproc

;; Goes on with the next statement, in the same line or in the next. Statements end here.
;; Also: RUN (IMSB8K), FALSE (IMSB8K)
.proc RunNext
    lxi h,HasMoreStatements
    mov a,m
    ora a
    jz NextLine
    mvi m,0
    lhld NextStatement
    jmp RunStatement

    ;; Finds the next line.
    ;; Also: RUN1 (IMSB8K)
    NextLine:
    lhld Statement
    mov e,m
    mvi d,0
    dad d
    shld Statement
    ; Falls into RunLine.
.endproc

;; Runs a line of the program. After a statement that was typed it goes back for a command instead.
;; In: HL = the line, which <Statement> has too
;; Also: RUN2 (IMSB8K)
.proc RunLine
    lda IsImmediate
    ora a
    jnz ReadCommand
    mov a,m
    ora a
    jz End
    inx h
    shld RunningLine
    inx h
    inx h
    ; Falls into RunStatement.
.endproc

;; Runs a statement.
;; In: HL = its text
;; Also: RUN3 (IMSB8K)
.proc RunStatement
    rst SKIP_SPACES
    ; Falls into RunWord.
.endproc

;; Runs the statement at HL, whose first character isn't a space. Without a word it knows it takes the statement for a
;; LET.
;; In: HL = the text
;; Also: RUN4 (IMSB8K)
.proc RunWord
    shld Address
    call PollKeys
    lxi d,Words
    call FindWord
    jz NoWord
    push h
    ldax d
    mov l,a
    inx d
    ldax d
    mov h,a
    xthl
    ret

    ;; It has none of the words.
    ;; Also: RUN7 (IMSB8K)
    NoWord:
    lhld Address
    jmp Statements::Let
.endproc

;; SAVE: lists the program on the paper tape's punch. What follows the word is as for LIST.
;; In: HL = the text after the word
;; Also: SAVE (IMSB8K)
.proc Save
    mvi a,TAPE_PUNCHES
    sta TapeMode
    mvi a,PUNCH_ON
    call ShowCharacter
    call PunchGap
    ; Falls into List.
.endproc

;; LIST: lists the program, or one line, or the lines from one number to another, with a comma between the numbers.
;; In: HL = the text after the word
;; Also: LIST (IMSB8K)
.proc List
    rst SKIP_SPACES
    lxi d,0
    xchg
    shld FirstListed
    lxi h,LAST_LINE_NUMBER
    shld LastListed
    xchg
    ora a
    jz FirstLine
    call ReadLineNumber
    mov d,b
    mov e,c
    xchg
    shld FirstListed
    shld LastListed
    xchg
    rst SKIP_SPACES
    cpi ','
    jnz FirstLine
    inx h
    rst SKIP_SPACES
    call ReadLineNumber
    mov h,b
    mov l,c
    shld LastListed

    ;; Starts with the first line.
    ;; Also: LIST1 (IMSB8K)
    FirstLine:
    lxi h,Program

    ;; Compares the next line's number with <FirstListed>.
    ;; Also: LIST2 (IMSB8K)
    NextLine:
    call PollKeys
    mov a,m
    ora a
    jz End
    sui .sizeof(Line)
    mov b,a
    inx h
    xchg
    lhld FirstListed
    xchg
    mov a,m
    cmp d
    jc SkipLine
    jnz CheckLast
    inx h
    mov a,m
    dcx h
    cmp e
    jc SkipLine

    ;; Compares it with <LastListed>.
    ;; Also: LIST4 (IMSB8K)
    CheckLast:
    xchg
    lhld LastListed
    xchg
    mov a,m
    cmp d
    jz CompareLow
    jnc End
    jmp ListLine

    ;; Compares the low bytes.
    ;; Also: LIST5 (IMSB8K)
    CompareLow:
    inx h
    mov a,m
    dcx h
    cmp e
    jz ListLine
    jnc End

    ;; Shows the line's number.
    ;; Also: LIST6 (IMSB8K)
    ListLine:
    lxi d,LineBuffer
    call WriteLineNumber

    ;; Copies its text after it, with the 0, and shows the line.
    ;; Also: LIST7 (IMSB8K)
    CopyText:
    mov a,m
    stax d
    inx d
    inx h
    dcr b
    jnz CopyText
    push h
    call ShowLine
    pop h
    jmp NextLine

    ;; Passes over the line. B has the bytes of its text, and HL its number's address.
    ;; Also: LIST8 (IMSB8K)
    SkipLine:
    mov e,b
    mvi d,0
    dad d
    inx h
    inx h
    jmp NextLine
.endproc

;; CON: goes on after the line whose STOP ended the program, by the number of the next line in <LineNumberText>. Without
;; one there is an SN error.
;; Also: CONTI (IMSB8K)
.proc Continue
    lxi h,LineNumberText
    mov a,m
    ora a
    jz Statements::Let
    ; Falls into Goto.
.endproc

.endscope
