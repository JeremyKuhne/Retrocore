; retrocore: style=strict

;; The data stack, which grows up from after the dictionary, and the words for it and for the memory.

;; Takes a number off the data stack.
;; Out: BC = the number; HL = <StackEnd>, where it was
;; Keeps: AF, DE
.proc PopToBC
    LD HL,[StackEnd]
    DEC HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    LD [StackEnd],HL
    RET
.endproc

;; Goes on with <Restart18>, after the high byte.
;; In: HL = after the low byte
;; Out: DE = the number; HL = <StackEnd>
.proc PopToDE
    DEC HL
    LD E,[HL]
    LD [StackEnd],HL
    RET
.endproc

;; Goes on with <Restart10>, after the low byte.
;; In: HL = where the high byte goes
;; Out: HL = <StackEnd>
.proc PushFromDE
    LD [HL],D
    INC HL
    LD [StackEnd],HL
    RET
.endproc

    Header "DUP", Slow

;; `DUP` ( n -- n n ). Doubles the top number.
.proc Dup
    .word Code
    Code:
    RST $18
    RST $10
    RST $10
    JP [IY]
.endproc

    Header "DROP", Dup

;; `DROP` ( n -- ). Throws the top number away.
.proc Drop
    .word Code
    Code:
    RST $18
    JP [IY]
.endproc

    Header "SWAP", Drop

;; `SWAP` ( n1 n2 -- n2 n1 ). Swaps the two top numbers.
.proc Swap
    .word Code
    Code:
    RST $18
    CALL PopToBC
    RST $10
    LD D,B
    LD E,C
    RST $10
    JP [IY]
.endproc

    Header "C@", Swap

;; `C@` ( address -- byte ). Gets a byte from the memory.
.proc FetchByte
    .word Code
    Code:
    RST $18
    LD A,[DE]
    LD E,A
    LD D,0
    RST $10
    JP [IY]
.endproc

    Header "C!", FetchByte

;; `C!` ( n address -- ). Puts a number's low byte in the memory.
.proc StoreByte
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD A,C
    LD [DE],A
    JP [IY]
.endproc

    Header "@", StoreByte

;; `@` ( address -- n ). Gets a number from the memory.
.proc Fetch
    .word Code
    Code:
    RST $18
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RST $10
    JP [IY]
.endproc

    Header "!", Fetch

;; `!` ( n address -- ). Puts a number in the memory.
.proc Store
    .word Code
    Code:
    RST $18
    CALL PopToBC
    EX DE,HL
    LD [HL],C
    INC HL
    LD [HL],B
    JP [IY]
.endproc

    Header ">R", Store

;; `>R` ( n -- ). Moves a number to the return stack, which is the Z80's.
.proc ToReturn
    .word Code
    Code:
    RST $18
    POP BC                              ; the place in the list stays on top
    PUSH DE
    PUSH BC
    JP [IY]
.endproc

    Header "R>", ToReturn

;; `R>` ( -- n ). Moves a number back from the return stack.
.proc FromReturn
    .word Code
    Code:
    POP BC
    POP DE
    PUSH BC
    RST $10
    JP [IY]
.endproc

    Header "?DUP", FromReturn

;; `?DUP` ( n -- n n | 0 ). Doubles the top number unless it is 0.
.proc DupIfNotZero
    .word Code
    Code:
    RST $18
    RST $10
    LD A,D
    OR E
    CALL NZ,Restart10
    JP [IY]
.endproc

    Header "ROT", DupIfNotZero

;; `ROT` ( n1 n2 n3 -- n2 n3 n1 ). Moves the third number to the top.
.proc Rotate
    .word ListCode
    .word ToReturn, Swap, FromReturn, Swap, Exit
.endproc

    Header "OVER", Rotate

;; `OVER` ( n1 n2 -- n1 n2 n1 ). Copies the second number to the top.
.proc Over
    .word ListCode
    .word ToReturn, Dup, FromReturn, Swap, Exit
.endproc

    Header "PICK", Over

;; `PICK` ( n -- number ). Copies the nth number to the top, 1 for the first.
.proc Pick
    .word Code
    Code:
    CALL PickNumber
    JP [IY]
.endproc

    Header "ROLL", Pick

;; `ROLL` ( n -- ). Moves the nth number to the top, 1 for the first.
.proc Roll
    .word Code
    Code:
    CALL PickNumber
    EX DE,HL
    LD HL,[DictionaryEnd]
    SBC HL,DE
    JP NC,CheckStack::Underflow         ; it is below the stack
    LD H,D
    LD L,E                              ; the numbers above it move down
    INC HL
    INC HL
    LDIR
    LD [StackEnd],DE
    JP [IY]
.endproc

;; Copies a number of the stack to its top. The number that is there says which, 1 for the first under it.
;; Out: BC = twice that; HL = the copied number's address in the stack
.proc PickNumber
    CALL PopToBC
    DEC BC
    SLA C
    RL B
    INC BC
    INC BC
    JR NC,InRange                       ; carry = the sign
    RST $20
    .byte ErrorCode::BAD_OPERAND
    InRange:
    LD HL,[StackEnd]
    SBC HL,BC
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RST $10
    POP HL
    RET
.endproc
