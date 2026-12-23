; retrocore: style=strict
;; 8K BASIC's statements for memory, for Basic8K.asm.

;; PEEK, POKE and CALL.
.scope MemoryAccess

;; PEEK: the byte at an address.
;; Also: PEEK (IMSB8K)
.proc Peek
    call GetAddress
    xchg
    lxi d,0
    mov e,m
    jmp FromWord
.endproc

;; POKE: stores a byte.
;; In: HL = the text after the word
;; Also: POKE (IMSB8K)
.proc Poke
    call Expressions::Evaluate
    mov a,m
    cpi ','
    jnz SyntaxError
    inx h
    push h
    call GetAddress
    pop h
    push d
    call Expressions::Evaluate
    call EndStatement
    call GetByte
    pop h
    mov m,a
    jmp Commands::RunNext
.endproc

;; CALL: calls a machine language routine, which can end with a RET.
;; In: HL = the text after the word
;; Also: JUMP (IMSB8K)
.proc Call
    call Expressions::Evaluate
    call EndStatement
    call GetAddress
    lxi h,Commands::RunNext
    push h
    xchg
    pchl
.endproc

.endscope
