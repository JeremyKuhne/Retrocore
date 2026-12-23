; retrocore: style=strict
;; The Self-Contained System's break points, for Scs1.asm.

;; The commands for break points, which are RST 1 instructions put in the user's program, and what happens at one.
.scope BreakPointCommands

;; Sets a break point at the parameter's address, or without one clears them all.
;; Also: BREAK (SCS76)
.proc Set
    lda FirstText
    ora a
    jz ClearAll
    mvi d,BREAK_POINT_COUNT
    lxi h,BreakPoints

    ;; Looks for a free place.
    ;; Also: B1 (SCS76)
    NextPlace:
    mov a,m
    inx h
    mov b,m
    ora b
    jz Free
    inx h
    inx h
    dcr d
    jnz NextPlace
    jmp Commands::Failed

    ;; Refuses an address in the vectors.
    ;; Also: B2 (SCS76)
    Free:
    dcx h
    xchg
    lhld FirstValue
    xchg
    mov a,d
    ora a
    jnz Put
    mov a,e
    cpi Vectors::Break + 3
    jc Commands::Failed

    ;; Puts the break point in the table and in the program.
    ;; Also: B3 (SCS76)
    Put:
    mov m,d
    inx h
    mov m,e
    inx h
    ldax d
    mov m,a
    mvi a,RESTART_1
    stax d

    ; The program may have written over the vector.
    mvi a,JUMP
    sta Vectors::Break
    lxi h,Reached
    shld Vectors::Break + 1
    ret
.endproc

;; Clears the break points, and puts back what they replaced.
;;
;; It counts the places in B, but puts each place's instruction in B too. So it goes on after a place until its
;; instruction, or the byte there, is 1, and clears two of each three bytes after the table: the directory of files, and
;; more. Where that memory has two bytes that aren't both 0, it takes them for an address and writes the byte after them
;; there.
;; Also: CLRB (SCS76)
.proc ClearAll
    lxi h,BreakPoints
    mvi b,BREAK_POINT_COUNT

    ;; Clears a place.
    ;; Also: CLBL (SCS76)
    NextPlace:
    xra a
    mov d,m
    mov m,a
    inx h
    mov e,m
    mov m,a
    inx h
    mov b,m
    inx h
    mov a,d
    ora e
    jz Free
    mov a,b
    stax d

    ;; Goes on to the next.
    ;; Also: CL2 (SCS76)
    Free:
    dcr b
    jnz NextPlace
    ret
.endproc

;; Stops the program at a break point: saves its registers, clears the break point, and says where it was. The front
;; panel's lights show A.
;; Also: BRKP (SCS76)
.proc Reached
    shld SavedRegisters + Registers::HL
    pop h
    dcx h
    shld SavedRegisters + Registers::PC
    push psw
    pop h
    shld SavedRegisters + Registers::FLAGS_AND_A
    lxi h,0
    dad sp
    lxi sp,SavedRegisters + Registers::HL
    push h
    push d
    push b
    cma
    out FRONT_PANEL

    ; Finds it in the table.
    lxi sp,STACK_TOP
    lhld SavedRegisters + Registers::PC
    xchg
    lxi h,BreakPoints
    mvi b,BREAK_POINT_COUNT

    ;; Compares a place's address.
    ;; Also: BL1 (SCS76)
    NextPlace:
    mov a,m
    inx h
    cmp d
    jnz Different
    mov a,m
    cmp e
    jz Found

    ;; Goes on to the next. An RST 1 of the program's own is in none, and gets a WHAT.
    ;; Also: BL2 (SCS76)
    Different:
    inx h
    inx h
    dcr b
    jz Commands::Failed
    jmp NextPlace

    ;; Puts back the instruction, and shows the address.
    ;; Also: BL3 (SCS76)
    Found:
    inx h
    mov a,m
    stax d
    xra a
    dcx h
    mov m,a
    dcx h
    mov m,a
    call Console::NewLine
    lda SavedRegisters + Registers::PC + 1
    call Numbers::ShowByte
    lda SavedRegisters + Registers::PC
    call Numbers::ShowByte
    lxi h,Message
    call Numbers::ShowText
    jmp Monitor
.endproc

;; What follows the address of a break point.
;; Also: BMES (SCS76)
Message:
    .byte " BREAK", RETURN

;; Goes on from the last break point, or at the parameter's address, with the registers in <SavedRegisters>.
;; Also: PROC (SCS76)
.proc Proceed
    lda FirstText
    ora a
    jz GoOn
    lhld FirstValue
    shld SavedRegisters + Registers::PC

    ;; Gets the registers.
    ;; Also: P1 (SCS76)
    GoOn:
    lxi sp,SavedRegisters
    pop psw
    pop b
    pop d
    pop h
    sphl
    lhld SavedRegisters + Registers::PC
    push h
    lhld SavedRegisters + Registers::HL
    ret
.endproc

.endscope
