; retrocore: style=strict

;; The words for loops and conditions, and those for text in a word.
;;
;; A compiling word leaves an address for the one that belongs to it, and a <Structure> number that says which that has
;; to be. A jump in the list has the distance to its target as an operand, from the operand's second byte.

    Header "IF", RightBracket, RUNS_AT_ONCE

;; `IF` ( n -- ). Goes on after it if n isn't 0, and otherwise after `ELSE` or `THEN`. Compiled: ( -- address 2 ).
.proc If
    .word CompilingCode
    .word IfJump
    .word Here                          ; the jump's operand
    Byte Structure::IF
    .word AllotCell, Exit
.endproc

    Header "WHILE", If, RUNS_AT_ONCE

;; `WHILE` ( n -- ). Leaves the loop, to after `REPEAT`, if n is 0. Compiled: ( address 1 -- address address 4 ).
.proc While
    .word CompilingCode
    .word WhileJump
    Expect Structure::BEGIN
    .word Here
    Byte Structure::WHILE
    .word AllotCell, Exit
.endproc

    Header "ELSE", While, RUNS_AT_ONCE

;; `ELSE` ( -- ). Goes on after `THEN`. Compiled: ( address 2 -- address 2 ).
.proc Else
    .word CompilingCode
    .word ElseJump
    Expect Structure::IF
    .word AllotCell
    .word JumpHere                      ; `IF` goes on here
    .word Here, SubtractTwo
    Byte Structure::IF
    .word Exit
.endproc

    Header "THEN", Else, RUNS_AT_ONCE

;; `THEN` ( -- ). Ends what `IF` began. Compiled: ( address 2 -- ).
.proc Then
    .word CompilingCode
    .word ThenMark
    Expect Structure::IF
    .word JumpHere, Exit
.endproc

    Header "BEGIN", Then, RUNS_AT_ONCE

;; `BEGIN` ( -- ). Begins a loop. Compiled: ( -- address 1 ).
.proc Begin
    .word CompilingCode
    .word BeginMark
    .word Here
    Byte Structure::BEGIN
    .word Exit
.endproc

;; ( address -- ). Has the jump whose operand is at an address go to the dictionary's end.
.proc JumpHere
    .word ListCode
    .word Dup, Here, Swap, Subtract, SubtractOne, Swap, Store, Exit
.endproc

;; ( address -- ). Compiles a jump's operand, for a target that is there already.
.proc JumpBack
    .word ListCode
    .word Here, Subtract, SubtractOne, Comma, Exit
.endproc

    Header "REPEAT", Begin, RUNS_AT_ONCE

;; `REPEAT` ( -- ). Goes back to `BEGIN`. Compiled: ( address address 4 -- ).
.proc Repeat
    .word CompilingCode
    .word RepeatJump
    Expect Structure::WHILE
    .word Swap
    .word JumpBack                      ; this jump goes to `BEGIN`
    .word JumpHere                      ; and that of `WHILE` goes here
    .word Exit
.endproc

    Header "UNTIL", Repeat, RUNS_AT_ONCE

;; `UNTIL` ( n -- ). Goes back to `BEGIN` if n is 0. Compiled: ( address 1 -- ).
.proc Until
    .word CompilingCode
    .word UntilJump
    Expect Structure::BEGIN
    .word JumpBack, Exit
.endproc

    CompiledBy "ELSE", Else, 2

;; ( -- ). Jumps: what `ELSE` puts in the list.
.proc ElseJump
    .word RepeatJump::Jump
.endproc

    CompiledBy "REPEAT", Repeat, 2

;; ( -- ). Jumps: what `REPEAT` puts in the list. The ROM's own words use it too.
.proc RepeatJump
    .word Jump
    Jump:
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    ;; Goes on in the list at a distance.
    ;; In: HL = the place in the list; DE = the distance
    AddDistance:
    ADD HL,DE
    JP Next::AtAddress
.endproc

    CompiledBy "IF", If, 2

;; ( n -- ). Jumps if n is 0: what `IF` puts in the list.
.proc IfJump
    .word JumpIfZero
.endproc

    CompiledBy "WHILE", While, 2

;; ( n -- ). Jumps if n is 0: what `WHILE` puts in the list.
.proc WhileJump
    .word JumpIfZero
.endproc

    CompiledBy "UNTIL", Until, 2

;; ( n -- ). Jumps if n is 0: what `UNTIL` puts in the list.
.proc UntilJump
    .word JumpIfZero
.endproc

;; Takes a number off the stack, and jumps in the list if it is 0.
.proc JumpIfZero
    CALL PopToBC
    LD A,B
    OR C
    ;; Jumps, or goes on after the operand.
    ;; In: zero = set to jump
    OnZero:
    JR Z,RepeatJump::Jump
    POP HL
    INC HL
    INC HL
    JP Next::AtAddress
.endproc

    CompiledBy "BEGIN", Begin, 0

;; ( -- ). Does nothing: `BEGIN` in the list, for `LIST`.
.proc BeginMark
    .word Next
.endproc

    CompiledBy "THEN", Then, 0

;; ( -- ). Does nothing: `THEN` in the list, for `LIST`.
.proc ThenMark
    .word Next
.endproc

    Header "DO", Until, RUNS_AT_ONCE

;; `DO` ( limit n -- ). Begins a loop that counts from n. The limit and the counter are on the return stack. Compiled: (
;; -- address 3 ).
.proc Do
    .word CompilingCode
    .word DoStart
    .word Here
    Byte Structure::DO
    .word Exit
.endproc

    Header "LOOP", Do, RUNS_AT_ONCE

;; `LOOP` ( -- ). Adds 1 to the counter, and goes back to `DO` if it is below the limit. Compiled: ( address 3 -- ).
.proc Loop
    .word CompilingCode
    .word LoopEnd
    Finish:
    Expect Structure::DO
    .word JumpBack, Exit
.endproc

    Header "+LOOP", Loop, RUNS_AT_ONCE

;; `+LOOP` ( n -- ). Adds n to the counter, and goes back to `DO` if it hasn't reached the limit. Compiled: ( address 3
;; -- ).
.proc AddLoop
    .word CompilingCode
    .word AddLoopEnd
    Jump RepeatJump, Loop::Finish
.endproc

;; ( n -- ). Stops with an error if n isn't the byte that follows in the list.
.proc CheckStructure
    .word Code
    Code:
    RST $18
    POP HL
    LD A,[HL]
    INC HL
    PUSH HL
    SUB E
    OR D
    JR Z,DoStart::Done                  ; it is
    RST $20
    .byte ErrorCode::BAD_STRUCTURE
.endproc

    Header "I", Definitions

;; `I` ( -- n ). The loop's counter, or whatever else is on top of the return stack.
.proc LoopCounter
    .word Code
    Code:
    POP BC                              ; the place in the list
    POP DE
    PUSH DE
    PUSH BC
    RST $10
    JP [IY]
.endproc

    Header "I'", LoopCounter

;; `I'` ( -- n ). The loop's limit, the return stack's second number.
.proc LoopLimit
    .word Code
    Code:
    LD HL,4
    JR OuterCounter::PushReturnEntry
.endproc

    Header "J", LoopLimit

;; `J` ( -- n ). The counter of the loop around this one, the return stack's third number.
.proc OuterCounter
    .word Code
    Code:
    LD HL,6
    PushReturnEntry:
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    RST $10
    JP [IY]
.endproc

    Header "LEAVE", OuterCounter

;; `LEAVE` ( -- ). Ends a loop at the next `LOOP`: the counter becomes the limit.
.proc Leave
    .word Code
    Code:
    POP BC                              ; the place in the list
    POP HL                              ; the counter
    POP HL                              ; the limit
    PUSH HL
    PUSH HL
    PUSH BC
    JP [IY]
.endproc

    CompiledBy "DO", Do, 0

;; ( limit n -- ). What `DO` puts in the list.
.proc DoStart
    .word Code
    Code:
    CALL PopToBC
    RST $18
    POP HL                              ; the place in the list
    PUSH DE
    PUSH BC
    PUSH HL
    Done:
    JP [IY]
.endproc

    CompiledBy "LOOP", Loop, 2

;; ( -- ). What `LOOP` puts in the list.
.proc LoopEnd
    .word Code
    Code:
    LD DE,1
    JR AddLoopEnd::AddStep
.endproc

    CompiledBy "+LOOP", AddLoop, 2

;; ( n -- ). What `+LOOP` puts in the list.
.proc AddLoopEnd
    .word Code
    Code:
    RST $18
    AddStep:
    POP BC                              ; the place in the list
    POP HL                              ; the counter
    AND A
    ADC HL,DE
    LD A,D                              ; the step's sign
    POP DE
    SCF
    JP PE,EndOrGoOn                     ; the counter went past the largest number: the loop ends
    PUSH DE
    PUSH HL
    RLCA
    JR NC,Compare
    EX DE,HL                            ; down: the limit has to be below the counter
    Compare:
    CALL IsLess
    CCF
    JR NC,EndOrGoOn
    POP HL
    POP HL
    EndOrGoOn:
    PUSH BC
    SBC A,A                             ; 0 if carry is clear, to jump back
    JP JumpIfZero::OnZero
.endproc

    Header "(", LeftBracket, RUNS_AT_ONCE

;; `(` ( -- ). Compiles a comment, up to the `)`.
.proc Comment
    .word CompilingCode
    .word SkipComment
    Byte ')'
    CompileText:
    .word Here, Swap, AllotCell, TakeText, Swap, Store, Exit
.endproc

    CompiledBy "(", Comment, LENGTH_FOLLOWS

;; ( -- ). Skips the comment that follows in the list.
.proc SkipComment
    .word Code
    Code:
    POP HL
    LD E,[HL]                           ; its length
    INC HL
    LD D,[HL]
    INC DE
    JP RepeatJump::AddDistance
.endproc

    .byte '.', '"' | LAST_CHARACTER
    Link Comment, 2 | RUNS_AT_ONCE

;; `."` ( -- ). Compiles a text, up to the `"`, which the word prints.
.proc PrintQuoted
    .word CompilingCode
    .word PrintText
    Byte '"'
    Jump RepeatJump, Comment::CompileText
.endproc

    .byte LENGTH_FOLLOWS
    .word (PrintQuoted - 5 - * - 1) & $FFFF

;; ( -- ). Prints the text that follows in the list.
.proc PrintText
    .word Code
    Code:
    POP DE
    CALL Type::TypeCounted
    PUSH DE
    JP [IY]
.endproc

;; ( delimiter -- length ). Moves the typed text up to the delimiter to the end of the dictionary.
.proc TakeText
    .word Again
    Again:
    RST $18
    PUSH DE
    CALL FindText
    LD H,D
    LD L,E
    ADD HL,BC
    LD A,[HL]                           ; the character after the text
    POP HL
    CP L
    JR Z,Found

    ; The delimiter isn't there, so the line has to be corrected.
    EX DE,HL
    RST $10
    LD DE,Retype
    CALL PrintNumber::RunWord
    JR Again
    Found:
    PUSH DE
    PUSH BC
    LD HL,[DictionaryEnd]
    CALL MakeRoom
    POP BC
    POP DE
    PUSH DE
    PUSH BC
    EX DE,HL                            ; HL = the text; DE = its place in the dictionary
    LDIR
    POP BC
    LD D,B                              ; the length
    LD E,C
    RST $10
    POP DE
    CALL RemoveText
    JP [IY]
.endproc

    Header "[", AddLoop, RUNS_AT_ONCE

;; `[` ( -- ). Has the words that follow run, in the middle of a word.
.proc LeftBracket
    .word Code
    Code:
    RES COMPILING,[IX+Flags-SystemVariables]
    JP [IY]
.endproc

    Header "]", Leave

;; `]` ( -- ). Has the words that follow compiled again.
.proc RightBracket
    .word Code
    Code:
    SET COMPILING,[IX+Flags-SystemVariables]
    JP [IY]
.endproc

    Header "EXIT", PrintQuoted

;; `EXIT` ( -- ). Leaves the word that it is in.
.proc ExitWord
    .word Exit::Code
.endproc
