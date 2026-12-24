; retrocore: style=strict
;; TOS: GEMDOS'S TRAP
;;
;; What GEMDOS does with its trap: it keeps the program's registers in and below its <BasePage>, runs the call on a
;; stack of its own, and goes back to the program that <CurrentProgram> says, which after `Pexec` or the end of a
;; program is another one. Then the way back from an error of a disk, and small routines for the compiled ones. Tos.asm
;; describes the system as a whole.

;; Sets the vectors of GEMDOS's trap 1, of the trap 2 for GEM, and <etv_timer>'s, and prepares GEMDOS's records.
.proc InstallTraps
    ; The old trap 2 is kept for the numbers that <GemTrap> doesn't know. The AES later puts its own routine before this
    ; one.
    .if TOS_VERSION >= $200
    move.l #GemdosTrap,[GemdosVector].w
    move.l [GemVector].w,[OldTrap2]
    move.l #GemTrap,[GemVector].w
    .else
    move.l #GemdosTrap,[GemdosVector]
    move.l [GemVector],[OldTrap2]
    move.l #GemTrap,[GemVector]
    .endif

    ; The timer, without interrupts.
    move sr,[SavedStatus]
    ori #$700,sr
    move.l #TimerRoutine,-[a7]
    move.w #TIMER_VECTOR,-[a7]
    move.w #BIOS_EXCEPTION,-[a7]
    trap #13
    addq.l #8,a7
    move.l d0,[OldTimerRoutine]
    move [SavedStatus],sr
    jsr [PrepareGemdos]
    rts
.endproc

;; Makes a BIOS call for compiled C, whose return address would be in the way.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
.proc CallBios
    move.l [a7]+,[BiosReturn]
    trap #13
    move.l [BiosReturn],-[a7]
    rts
.endproc

.if TOS_VERSION >= $104
;; Makes an XBIOS call for compiled C. Nothing uses it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
.proc CallXbios
    move.l [a7]+,[BiosReturn]
    trap #14
    move.l [BiosReturn],-[a7]
    rts
.endproc
.endif

;; The trap 2: the end of a program, as in CP/M, the VDI, or whatever had the trap before.
;; In: d0 = 0 for the end, <VDI_CALL>, or <VDI_ADDRESS_CALL> for the VDI's address
.proc GemTrap
    tst.w d0
    beq End
    cmp.w #VDI_CALL,d0
    bne TestAddress
    jsr [VdiTrap]
    rte
    TestAddress:
    cmp.w #VDI_ADDRESS_CALL,d0
    bne IsOthers
    move.l #VdiTrap,d0
    rte
    IsOthers:
    move.l [OldTrap2],-[a7]
    rts

    ; The program's end.
    End:
    movea.l [GemdosStack],a7
    clr.w -[a7]
    .if TOS_VERSION < $104
    jsr [Terminate]
    .else
    bsr.w Terminate
    .endif
    illegal
    rte
.endproc

.if TOS_VERSION >= $104
;; Makes a small letter large.
;; In: a7 = the stack, with the return address and the letter, a word
;; Out: d0 = the letter
.proc MakeCapital
    .enum Frame
        LETTER = 4
    .endenum
    move.w [Frame::LETTER,a7],d0
    cmp.b #'a',d0
    blt Return
    cmp.b #'z',d0
    bgt Return
    bclr #SMALL_LETTER_BIT,d0
    Return:
    rts
.endproc
.endif

;; <etv_timer>'s routine: counts the time, and goes on to the one that was there before.
;; In: a7 = the stack, with the return address and the milliseconds, a word
.proc TimerRoutine
    .enum Frame
        MILLISECONDS = 4
    .endenum
    move.w [Frame::MILLISECONDS,a7],-[a7]
    jsr [CountTime]
    addq.l #2,a7
    move.l [OldTimerRoutine],-[a7]
    rts
.endproc

;; Calls the routine whose address is on the stack.
;; In: a7 = the stack, with the return address and the routine's
.proc CallRoutine
    .enum Frame
        ROUTINE = 4
    .endenum
    move.l [Frame::ROUTINE,a7],-[a7]
    rts
.endproc

;; Exchanges the two bytes of a word in memory.
;; In: a7 = the stack, with the return address and the word's address
.proc SwapWord
    .enum Frame
        WORD = 4
    .endenum
    .if TOS_VERSION < $104
    link a6,#0
    movea.l [Frame::WORD + 4,a6],a0
    .else
    movea.l [Frame::WORD,a7],a0
    .endif
    move.w [a0],d0
    ror.w #8,d0
    move.w d0,[a0]
    .if TOS_VERSION < $104
    unlk a6
    .endif
    rts
.endproc

;; Turns the order of the four bytes of a long in memory round.
;; In: a7 = the stack, with the return address and the long's address
.proc SwapLong
    .enum Frame
        LONG = 4
    .endenum
    .if TOS_VERSION < $104
    link a6,#0
    movea.l [Frame::LONG + 4,a6],a0
    .else
    movea.l [Frame::LONG,a7],a0
    .endif
    move.l [a0],d0
    ror.w #8,d0
    swap d0
    ror.w #8,d0
    move.l d0,[a0]
    .if TOS_VERSION < $104
    unlk a6
    .endif
    rts
.endproc

;; Keeps the caller's place, to which <GoToReturnPoint> goes back.
;; Out: d0 = 0, or what <GoToReturnPoint> was given when it has come back here
.proc SetReturnPoint
    .enum Frame
        OLD_FRAME = 0
        RETURN = 4
        PLACE = 8
    .endenum
    link a6,#0
    movea.l [Frame::PLACE,a6],a0
    .if TOS_VERSION >= $200
    move.l [a6],[a0]+
    .else
    move.l [Frame::OLD_FRAME,a6],[a0]+
    .endif
    lea [Frame::PLACE,a6],a1
    move.l a1,[a0]+
    move.l [Frame::RETURN,a6],[a0]
    clr.l d0
    unlk a6
    rts
.endproc

;; Goes back to where <SetReturnPoint> was called, as if it returned again.
;; Out: d0 = the value, or 1 for 0
.proc GoToReturnPoint
    .enum Frame
        PLACE = 8
        VALUE = $C
    .endenum
    link a6,#0
    move.l [Frame::VALUE,a6],d0
    tst.l d0
    bne HasValue
    .if TOS_VERSION >= $200
    move.w #1,d0
    .else
    moveq #1,d0
    .endif
    HasValue:
    movea.l [Frame::PLACE,a6],a0
    movea.l [a0]+,a6
    movea.l [a0]+,a7
    move.l [a0],-[a7]
    rts
.endproc

;; GEMDOS's calls, `trap #1`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
.proc GemdosTrap
    ; `Super` changes the stacks, and so is done here.
    btst #SUPERVISOR_BYTE_BIT,[a7]
    bne IsSupervisor
    move usp,a0
    cmpi.w #SUPER_CALL,[a0]
    beq.w SuperFromUser
    bra SaveRegisters
    IsSupervisor:
    .if TOS_VERSION = $106
    ; The arguments are one word further on with long frames.
    tst.w [longframe]
    beq HasShortFrame
    cmpi.w #SUPER_CALL,[8,a7]
    bra TestSuper
    HasShortFrame:
    .elseif TOS_VERSION >= $200
    ; The arguments are one word further on with long frames.
    tst.w [longframe]
    bne HasLongFrame
    .endif
    cmpi.w #SUPER_CALL,[6,a7]
    .if TOS_VERSION = $106
    TestSuper:
    nop
    .elseif TOS_VERSION >= $200
    beq.w SuperFromSupervisor
    bra SaveRegisters
    HasLongFrame:
    cmpi.w #SUPER_CALL,[8,a7]
    .endif
    beq.w SuperFromSupervisor

    ; The registers from A3 on and D0 go to the base page.
    SaveRegisters:
    move.l a6,-[a7]
    movea.l [CurrentProgram],a6
    movem.l d0/a3-a5,[BasePage::SAVED_D0,a6]
    move.l [a7]+,[BasePage::SAVED_A6,a6]
    move.w [a7]+,d0
    movea.l [a7]+,a4
    .if TOS_VERSION = $106
    tst.w [longframe]
    beq HasFrame
    tst.w [a7]+
    HasFrame:
    nop
    .elseif TOS_VERSION >= $200
    tst.w [longframe]
    beq HasFrame
    addq.l #2,a7
    HasFrame:
    .endif
    btst #SUPERVISOR_BIT,d0
    bne IsFromSupervisor

    ; The others go to the caller's stack, below the arguments: from user mode to the user's.
    move usp,a5
    movem.l d1-d7/a0-a2,-[a5]
    move.l a4,-[a5]
    move.w d0,-[a5]
    movea.l a7,a0
    move.l a0,-[a5]
    move.l a5,[BasePage::SAVED_STACK,a6]
    movea.l #GemdosStackEnd,a7
    lea [$32,a5],a0
    bra Run
    IsFromSupervisor:
    movem.l d1-d7/a0-a2,-[a7]
    move.l a4,-[a7]
    move.w d0,-[a7]
    move usp,a0
    move.l a0,-[a7]
    move.l a7,[BasePage::SAVED_STACK,a6]
    lea [$32,a7],a0
    movea.l #GemdosStackEnd,a7

    ; Now the call.
    Run:
    move.l a0,-[a7]
    jsr [RunGemdosCall]
    addq.l #4,a7
.endproc

;; Goes on with the program that is <CurrentProgram>, with the registers that its last call has saved.
;; In: d0 = the call's answer
.proc ResumeProgram
    movea.l [CurrentProgram],a5
    move.l d0,[BasePage::SAVED_D0,a5]
    movea.l [BasePage::SAVED_STACK,a5],a6
    movea.l [a6]+,a4
    move.w [a6]+,d0
    movea.l [a6]+,a3
    movem.l [a6]+,d1-d7/a0-a2
    btst #SUPERVISOR_BIT,d0
    bne IsFromSupervisor
    movea.l a4,a7
    move a6,usp
    .if TOS_VERSION = $106 || TOS_VERSION >= $200
    ; A long frame has one more word, of 0 here.
    MakeFrame:
    tst.w [longframe]
    beq Finish
    clr.w -[a7]
    .endif
    Finish:
    move.l a3,-[a7]
    move.w d0,-[a7]
    movem.l [BasePage::SAVED_D0,a5],d0/a3-a6
    rte
    IsFromSupervisor:
    movea.l a6,a7
    move a4,usp
    .if TOS_VERSION = $106 || TOS_VERSION >= $200
    bra MakeFrame
    .else
    bra Finish
    .endif
.endproc

.if TOS_VERSION >= $106
;; Goes on with the program that is <CurrentProgram>, with the D0 that it has saved.
.proc ResumeWithSavedD0
    movea.l [CurrentProgram],a5
    move.l [BasePage::SAVED_D0,a5],d0
    bra ResumeProgram
.endproc
.endif

;; `Super` from user mode: to supervisor mode, with 0 on the user's own stack, or else on the stack that is given. With
;; 1 it only asks.
;; In: a0 = the user's stack, with the call's number and the stack's address; a7 = the trap's frame
;; Out: d0 = the old supervisor's stack; or 0 for user mode
.proc SuperFromUser
    move.l [SuperFrame::STACK,a0],d1
    beq Change
    subq.l #1,d1
    beq TellMode
    movea.l [SuperFrame::STACK,a0],a0
    Change:
    move.w [a7]+,d0
    .if TOS_VERSION = $106
    movea.l [a7]+,a1
    tst.w [longframe]
    beq HasFrame
    move.w [a7]+,-[a0]
    HasFrame:
    move.l a1,-[a0]
    .elseif TOS_VERSION >= $200
    move.l [a7]+,d1
    tst.w [longframe]
    beq HasFrame
    move.w [a7]+,-[a0]
    HasFrame:
    move.l d1,-[a0]
    .else
    move.l [a7]+,-[a0]
    .endif
    ori.w #SUPERVISOR,d0
    move.w d0,-[a0]
    move.l a7,d0
    movea.l a0,a7
    rte
.endproc

;; `Super` from supervisor mode: to user mode, with the supervisor's stack that is given, or with the present one for
;; the user. With 1 it only asks.
;; In: a7 = the trap's frame, after the call's number and the stack's address
;; Out: d0 = -1 for supervisor mode, when that was the question
.proc SuperFromSupervisor
    .if TOS_VERSION = $106 || TOS_VERSION >= $200
    ; With long frames, everything is one word further on, and the new frame gets that word too. A fault of TOS 1.06:
    ; <KeepStack> doesn't count the word.
    tst.w [longframe]
    beq HasShortFrame
    move.l [$A,a7],d1
    beq KeepStack
    subq.l #1,d1
    beq TellMode
    movea.l [$A,a7],a1
    move.w [a7]+,d0
    move.l [a7]+,d1
    move.w [a7]+,-[a1]
    move.l d1,-[a1]
    bra HasNewFrame
    HasShortFrame:
    .endif
    move.l [8,a7],d1
    beq KeepStack
    subq.l #1,d1
    beq TellMode
    movea.l [8,a7],a1
    move.w [a7]+,d0
    move.l [a7]+,-[a1]
    .if TOS_VERSION = $106
    HasNewFrame:
    nop
    .elseif TOS_VERSION >= $200
    HasNewFrame:
    .endif
    move.w d0,-[a1]
    move usp,a0
    cmpa.l a0,a7
    beq IsSameStack
    move.l [a7]+,-[a0]
    movea.l a1,a7
    bra SetUserStack
    IsSameStack:
    movea.l a1,a7
    bra Finish
    KeepStack:
    .if TOS_VERSION = $106
    lea [6,a7],a0
    .elseif TOS_VERSION >= $200
    lea [6,a7],a0
    tst.w [longframe]
    beq SetUserStack
    lea [8,a7],a0
    .else
    movea.l a7,a0
    addq.l #6,a0
    .endif
    SetUserStack:
    move a0,usp
    Finish:
    andi.w #~SUPERVISOR & $FFFF,[a7]
    rte
.endproc

;; `Super` with 1: which mode the caller is in.
;; In: a7 = the trap's frame
;; Out: d0 = 0 in user mode, and -1 in supervisor mode
.proc TellMode
    move.l #SUPERVISOR,d0
    and.w [a7],d0
    beq Return
    moveq #-1,d0
    Return:
    rte
.endproc

;; Makes a GEMDOS call from within GEMDOS, without the trap.
;; In: a7 = the stack, with the return address and the call's number and arguments
;; Out: d0 = the call's answer
.proc CallGemdos
    .enum Frame
        ARGUMENTS = 8
    .endenum
    link a6,#0
    move.l a0,-[a7]
    lea [Frame::ARGUMENTS,a6],a0
    move.l a0,-[a7]
    jsr [RunGemdosCall]
    addq.l #4,a7
    movea.l [a7]+,a0
    unlk a6
    rts
.endproc

.if TOS_VERSION >= $102

;; Sets <CurrentTime> and <CurrentDate> by the clock chip, if there is one; from TOS 1.06 on, by the XBIOS's clock,
;; whichever it is.
.proc TakeClockTime
    .if TOS_VERSION >= $106
    move.w #XBIOS_GET_TIME,-[a7]
    trap #14
    addq.l #2,a7
    .else
    .if TOS_VERSION < $104
    bsr.w FindClock
    .else
    jsr [FindClock]
    .endif
    bcs Return
    .if TOS_VERSION < $104
    bsr.w ReadClock
    .else
    jsr [ReadClock]
    .endif
    .endif
    move sr,d1
    ori #$700,sr
    move.w d0,[CurrentTime]
    swap d0
    move.w d0,[CurrentDate]
    move d1,sr
    Return:
    rts
.endproc

;; Has the XBIOS set the clock chip, or without one the keyboard's clock, by <CurrentTime> and <CurrentDate>.
.proc PassTimeOn
    move.w [CurrentTime],-[a7]
    move.w [CurrentDate],-[a7]
    move.w #SET_CLOCK_CALL,-[a7]
    trap #14
    addq.w #6,a7
    rts
.endproc

.endif

.if TOS_VERSION < $104
;; Makes a small letter a capital.
;; In: a7 = the stack, with the return address and the letter, a word whose high byte doesn't count
;; Out: d0 = the letter
.proc MakeCapital
    .enum Frame
        LETTER = 8
    .endenum
    ; D7: the letter.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.b [Frame::LETTER + 1,a6],d7
    cmp.b #'a',d7
    blt IsOther
    cmp.b #'z',d7
    bgt IsOther
    move.b d7,d0
    ext.w d0
    and.w #$5F,d0
    bra Return
    IsOther:
    move.b d7,d0
    ext.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc
.else
;; Multiplies two longs for compiled C.
;; Out: d0 = the product
.proc MultiplyLongs
    .enum Frame
        LOCALS = -4
        PRODUCT = -4
        FIRST = 8
        SECOND = $C
    .endenum
    ; D2: how many of the two are negative.
    link a6,#Frame::LOCALS
    clr.w d2
    tst.l [Frame::FIRST,a6]
    bge TestSecond
    neg.l [Frame::FIRST,a6]
    addq.w #1,d2
    TestSecond:
    tst.l [Frame::SECOND,a6]
    bge Multiply
    neg.l [Frame::SECOND,a6]
    addq.w #1,d2

    ; The product of the two high halves is too large in any case.
    Multiply:
    move.w [Frame::FIRST + 2,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.l d0,[Frame::PRODUCT,a6]
    move.w [Frame::FIRST,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.w [Frame::SECOND,a6],d1
    mulu [Frame::FIRST + 2,a6],d1
    add.w d1,d0
    add.w [Frame::PRODUCT,a6],d0
    move.w d0,[Frame::PRODUCT,a6]
    move.l [Frame::PRODUCT,a6],d0
    btst #0,d2
    beq Return
    neg.l d0
    Return:
    unlk a6
    rts
.endproc

;; Divides two longs for compiled C. The remainder goes to <Remainder>.
;; Out: d0 = the quotient
.proc DivideLongs
    .enum Frame
        LOCALS = -2
        UNUSED = -2
        DIVIDEND = 8
        DIVISOR = $C
    .endenum
    ; D3: the negatives. D4: the bit. D5: the quotient. D6: the divisor. D7: the dividend.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    clr.w d3
    clr.l d5
    move.l [Frame::DIVIDEND,a6],d7
    move.l [Frame::DIVISOR,a6],d6
    bne TestDivisor

    ; A division by 0 ends with the exception for it.
    move.l #$80000000,[Remainder]
    move.l #$80000000,d0
    divs #0,d0
    bra Return
    TestDivisor:
    bge TestDividend
    neg.l d6
    addq.w #1,d3
    TestDividend:
    tst.l d7
    bge Compare
    neg.l d7
    addq.w #1,d3
    Compare:
    cmp.l d7,d6
    bgt SetSigns
    bne IsLess
    moveq #1,d5
    clr.l d7
    bra SetSigns

    ; One division does when the dividend is a word.
    IsLess:
    cmp.l #WORD_LIMIT,d7
    bge IsLong
    divu d6,d7
    move.w d7,d5
    swap d7
    ext.l d7
    bra SetSigns

    ; Bit by bit: the divisor goes up until it is larger, and down again.
    IsLong:
    moveq #1,d4
    NextShift:
    cmp.l d6,d7
    bcs NextBit
    asl.l #1,d6
    asl.l #1,d4
    bra NextShift
    NextBit:
    tst.l d4
    beq SetSigns
    cmp.l d6,d7
    bcs StepBit
    or.l d4,d5
    sub.l d6,d7
    StepBit:
    lsr.l #1,d4
    lsr.l #1,d6
    bra NextBit

    ; The signs.
    SetSigns:
    cmp.w #1,d3
    bne IsPositive
    neg.l d7
    move.l d7,[Remainder]
    move.l d5,d0
    neg.l d0
    bra Return
    IsPositive:
    move.l d7,[Remainder]
    move.l d5,d0
    Return:
    .if TOS_VERSION >= $200
    addq.l #4,a7
    .else
    tst.l [a7]+
    .endif
    movem.l [a7]+,d3-d7
    unlk a6
    rts
.endproc

;; Copies bytes from a file's memory to a sector's buffer: <TransferBytes>'s routine for <WriteFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
.proc CopyToBuffer
    .enum Frame
        COUNT = 4
        BUFFER = 6
        MEMORY = $A
    .endenum
    movea.l [Frame::BUFFER,a7],a1
    movea.l [Frame::MEMORY,a7],a0
    bra CopyFromBuffer::Copy
.endproc

;; Copies bytes from a sector's buffer to a file's memory: <TransferBytes>'s routine for <ReadFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
.proc CopyFromBuffer
    .enum Frame
        COUNT = 4
        BUFFER = 6
        MEMORY = $A
    .endenum
    movea.l [Frame::BUFFER,a7],a0
    movea.l [Frame::MEMORY,a7],a1

    ; Longs, when the number and both addresses are even.
    Copy:
    move.w [Frame::COUNT,a7],d0
    btst #0,d0
    bne TestByte
    move.w a0,d1
    move.w a1,d2
    or.w d2,d1
    btst #0,d1
    bne TestByte
    move.w d0,d1
    asr.w #2,d1
    bra TestLong
    NextLong:
    move.l [a0]+,[a1]+
    TestLong:
    dbf d1,NextLong
    and.w #3,d0
    beq Return
    move.w [a0]+,[a1]+
    Return:
    rts
    NextByte:
    move.b [a0]+,[a1]+
    TestByte:
    dbf d0,NextByte
    rts
.endproc
.endif
