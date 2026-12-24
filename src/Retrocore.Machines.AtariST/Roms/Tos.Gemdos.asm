; retrocore: style=strict
;; TOS: GEMDOS'S TRAP, START AND TIME
;;
;; What GEMDOS does with its trap: it keeps the program's registers in and below its <BasePage>, runs the call on a
;; stack of its own, and goes back to the program that <CurrentProgram> says, which after `Pexec` or the end of a
;; program is another one. Then the start of GEMDOS, its time, and the way back from an error of a disk. Tos.asm
;; describes the system as a whole.

;; Sets the vectors of GEMDOS's trap 1, of the trap 2 for GEM, and <etv_timer>'s, and prepares GEMDOS's records.
.proc InstallTraps
    ; The old trap 2 is kept for the numbers that <GemTrap> doesn't know. The AES later puts its own routine before this
    ; one.
    move.l #GemdosTrap,[GemdosVector]
    move.l [GemVector],[OldTrap2]
    move.l #GemTrap,[GemVector]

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

;; Makes an XBIOS call for compiled C. Nothing uses it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
.proc CallXbios
    move.l [a7]+,[BiosReturn]
    trap #14
    move.l [BiosReturn],-[a7]
    rts
.endproc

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
    bsr.w Terminate
    illegal
    rte
.endproc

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
    movea.l [Frame::WORD,a7],a0
    move.w [a0],d0
    ror.w #8,d0
    move.w d0,[a0]
    rts
.endproc

;; Turns the order of the four bytes of a long in memory round.
;; In: a7 = the stack, with the return address and the long's address
.proc SwapLong
    .enum Frame
        LONG = 4
    .endenum
    movea.l [Frame::LONG,a7],a0
    move.l [a0],d0
    ror.w #8,d0
    swap d0
    ror.w #8,d0
    move.l d0,[a0]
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
    move.l [Frame::OLD_FRAME,a6],[a0]+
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
    moveq #1,d0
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
    .endif
    cmpi.w #SUPER_CALL,[6,a7]
    .if TOS_VERSION = $106
    TestSuper:
    nop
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
    .if TOS_VERSION = $106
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
    .if TOS_VERSION = $106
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
    .if TOS_VERSION = $106
    ; With long frames, everything is one word further on, and the new frame gets that word too. A fault: <KeepStack>
    ; doesn't count the word.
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

;; Sets <CurrentTime> and <CurrentDate> by the clock chip, if there is one; from TOS 1.06 on, by the XBIOS's clock,
;; whichever it is.
.proc TakeClockTime
    .if TOS_VERSION >= $106
    move.w #XBIOS_GET_TIME,-[a7]
    trap #14
    addq.l #2,a7
    .else
    jsr [FindClock]
    bcs Return
    jsr [ReadClock]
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
    tst.l [a7]+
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

;; Starts GEMDOS: gives it its four buffers, for the BIOS too, and sets its vectors. The current drive is the start
;; disk's.
.proc StartGemdos
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS

    ; Two lists of two buffers each, all empty.
    move.l #TableBuffers2,[TableBuffers]
    move.l #FileBuffers2,[FileBuffers]
    move.w #NO_DRIVE,[TableBuffers + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[TableBuffers2 + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[FileBuffers + SectorBuffer::DRIVE]
    move.w #NO_DRIVE,[FileBuffers2 + SectorBuffer::DRIVE]
    move.l #TableBuffer,[TableBuffers + SectorBuffer::BYTES]
    move.l #TableBuffer2,[TableBuffers2 + SectorBuffer::BYTES]
    move.l #FileBuffer,[FileBuffers + SectorBuffer::BYTES]
    move.l #FileBuffer2,[FileBuffers2 + SectorBuffer::BYTES]
    move.l #TableBuffers,[_bufl]
    move.l #FileBuffers,[_bufl + 4]
    jsr [InstallTraps]
    move.w [_bootdev],[a7]
    jsr [SetDrive]
    unlk a6
    rts
.endproc

;; The routine of the numbers that are no GEMDOS call.
;; Out: d0 = <ERROR_NOT_A_CALL>
.proc RefuseCall
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    moveq #ERROR_NOT_A_CALL,d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Sversion`.
;; Out: d0 = <VERSION>
.proc GetVersion
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    move.l #VERSION,d0
    unlk a6
    rts
.endproc

;; Prepares GEMDOS's memory, the lists of the memory for programs, the first base page, and the characters typed ahead.
.proc PrepareGemdos
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    jsr [SetUpRecords]
    jsr [GetMemoryPool]
    move.l #FirstProgram,d0
    move.l d0,[CurrentProgram]
    movea.l d0,a5
    movea.l a5,a4
    moveq #BasePage::SIZE / 4,d7
    bra TestLong
    NextLong:
    clr.l [a4]+
    subq.w #1,d7
    TestLong:
    tst.w d7
    bne NextLong

    ; The standard handles.
    clr.w d7
    bra TestHandle
    NextHandle:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    movea.w d7,a1
    adda.l #StandardHandles,a1
    move.b [a1],[BasePage::HANDLES,a0]
    addq.w #1,d7
    TestHandle:
    cmp.w #STANDARD_HANDLES,d7
    blt NextHandle
    clr.w d0
    move.b d0,[TypedCounts + 2]
    move.b d0,[TypedCounts + 1]
    move.b d0,[TypedCounts]
    move.l #TypedKeys,d0
    move.l d0,[TypedEnds]
    move.l d0,[TypedStarts]
    move.l #TypedKeys + 320,d0
    move.l d0,[TypedEnds + 4]
    move.l d0,[TypedStarts + 4]
    move.l #TypedKeys + 640,d0
    move.l d0,[TypedEnds + 8]
    move.l d0,[TypedStarts + 8]
    clr.b [CallCount]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Frees the records of a directory, of all in it and of all after it.
.proc ForgetDirectories
    .enum Frame
        DIRECTORY = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    tst.l [Directory::CHILD,a0]
    beq TestNext
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::CHILD,a0],[a7]
    bsr ForgetDirectories
    TestNext:
    movea.l [Frame::DIRECTORY,a6],a0
    tst.l [Directory::NEXT,a0]
    beq TestFile
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::NEXT,a0],[a7]
    bsr ForgetDirectories
    TestFile:
    movea.l [Frame::DIRECTORY,a6],a0
    tst.l [Directory::FILE,a0]
    beq HasNoFile
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::FILE,a0],[a7]
    jsr [FreeRecord]

    ; No program has it as its current one any more.
    HasNoFile:
    clr.w d7
    bra TestEntry
    NextEntry:
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Directories,a1
    move.l [0,a0,a1.l],d0
    cmp.l [Frame::DIRECTORY,a6],d0
    bne StepEntry
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l #0,[a0]
    StepEntry:
    addq.w #1,d7
    TestEntry:
    cmp.w #DIRECTORY_COUNT,d7
    blt NextEntry
    move.l [Frame::DIRECTORY,a6],[a7]
    jsr [FreeRecord]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Frees the records and handles of a disk's open files.
.proc ForgetFiles
    .enum Frame
        DISK = 8
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    clr.w d7
    bra TestHandle
    NextHandle:
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    movea.l [a0],a5
    move.l a5,d0
    ble StepHandle
    move.l [OpenFile::DISK,a5],d0
    cmp.l [Frame::DISK,a6],d0
    bne StepHandle
    move.l a5,[a7]
    jsr [FreeRecord]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l #0,[4,a0]
    move.w d7,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    clr.w [8,a0]
    StepHandle:
    addq.w #1,d7
    TestHandle:
    cmp.w #HANDLE_COUNT,d7
    blt NextHandle
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Runs a GEMDOS call: a call for a character device whose standard handle stands for a file goes to its part from
;; <HandleCalls>, a call with a device's handle to the device, and all others to their routines from <GemdosCalls>, with
;; their arguments.
;; Out: d0 = the call's answer
.proc RunGemdosCall
    .enum Frame
        LOCALS = -$3A
        UNUSED = -$3A
        OPEN_FILE = -$36
        LENGTH = -$32
        WRITTEN = -$2E
        CALL = -$2A
        FILE = -$26
        ANSWER = -$22
        LEFT = -$1E
        DEVICE = -$1C
        NUMBER = -$1A
        INDEX = -$18
        HANDLE = -$16
        KIND = -$14
        BUFFER = -$12
        CHARACTER = -$E
        NAME = -$C
        TEXT = -8
        MORE_ARGUMENTS = -4
        ARGUMENTS = 8
    .endenum
    link a6,#Frame::LOCALS
    addq.b #1,[CallCount]
    clr.w [Tries]

    ; The call starts again from here after the disk was changed.
    Start:
    addq.w #1,[Tries]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [a0],[Frame::NUMBER,a6]
    cmpi.w #LAST_CALL,[Frame::NUMBER,a6]
    ble IsCall
    moveq #ERROR_NOT_A_CALL,d0
    bra.w Return

    ; An error of a disk comes back here.
    IsCall:
    move.l #CallReturnPoint,[a7]
    jsr [SetReturnPoint]
    move.l d0,[Frame::ANSWER,a6]
    beq.w HasPlace
    cmpi.l #ERROR_DISK_CHANGED,[Frame::ANSWER,a6]
    bne IsOtherError
    move.l [Frame::ANSWER,a6],[a7]
    move.w [ErrorDrive],-[a7]
    bsr.w ForgetDisk
    addq.l #2,a7
    move.l d0,[Frame::ANSWER,a6]
    beq IsForgotten
    move.l [Frame::ANSWER,a6],d0
    bra.w Return
    IsForgotten:
    clr.l [LastError]
    clr.w [ErrorDrive]
    bra Start

    ; Another error: the drive's buffers are empty, and the error is the answer.
    IsOtherError:
    clr.w [Frame::INDEX,a6]
    bra TestList
    NextList:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestBuffer
    NextBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.w [4,a0],d0
    cmp.w [ErrorDrive],d0
    bne StepBuffer
    movea.l [Frame::BUFFER,a6],a0
    move.w #NO_DRIVE,[4,a0]
    StepBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne NextBuffer
    addq.w #1,[Frame::INDEX,a6]
    TestList:
    cmpi.w #BUFFER_LISTS,[Frame::INDEX,a6]
    blt NextList
    move.l [Frame::ANSWER,a6],d0
    bra.w Return

    ; The call.
    HasPlace:
    move.w [Frame::NUMBER,a6],d0
    muls #GemdosCall::SIZE,d0
    add.l #GemdosCalls,d0
    move.l d0,[Frame::CALL,a6]
    movea.l [Frame::CALL,a6],a0
    move.w [GemdosCall::KIND,a0],[Frame::KIND,a6]
    tst.w [Frame::KIND,a6]
    beq.w TestHandleCall

    ; The calls of the character devices, with a standard handle that was redirected to a file.
    tst.w [Frame::NUMBER,a6]
    beq.w TestHandleCall
    cmpi.w #CALL_OUTPUT_STATUS - 4,[Frame::NUMBER,a6]
    blt IsCharacterCall
    cmpi.w #CALL_OUTPUT_STATUS,[Frame::NUMBER,a6]
    blt.w TestHandleCall
    cmpi.w #CALL_SERIAL_STATUS,[Frame::NUMBER,a6]
    bgt.w TestHandleCall

    ; `Crawio` reads or writes, and so has one of two standard handles.
    IsCharacterCall:
    cmpi.w #CALL_RAW_IO,[Frame::NUMBER,a6]
    bne GetHandle
    movea.l [Frame::ARGUMENTS,a6],a0
    cmpi.w #RAW_INPUT,[CallArguments::FIRST,a0]
    bne IsWriting
    clr.w d0
    bra HasRawHandle
    IsWriting:
    moveq #1,d0
    HasRawHandle:
    add.w #$80,d0
    move.w d0,[Frame::KIND,a6]
    GetHandle:
    movea.l [CurrentProgram],a0
    move.w [Frame::KIND,a6],d1
    and.w #KIND_BITS,d1
    move.b [BasePage::HANDLES,a0,d1.w],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    tst.w [Frame::HANDLE,a6]
    ble.w IsDevice
    move.w [Frame::NUMBER,a6],d0
    bra.w FindRoutine

    ; `Crawio`.
    DoRawIo:
    movea.l [Frame::ARGUMENTS,a6],a0
    cmpi.w #RAW_INPUT,[CallArguments::FIRST,a0]
    bne DoWrite
    pea [Frame::CHARACTER,a6]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    adda.w #$A,a7
    cmp.l #1,d0
    bne IsAtEnd
    move.b [Frame::CHARACTER,a6],d0
    ext.w d0
    ext.l d0
    bra.w Return
    Unreached:
    bra DoRead
    IsAtEnd:
    clr.l d0
    bra.w Return

    ; The calls that read a character.
    DoRead:
    pea [Frame::CHARACTER,a6]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    adda.w #$A,a7
    move.b [Frame::CHARACTER,a6],d0
    ext.w d0
    ext.l d0
    bra.w Return

    ; The calls that write a character.
    DoWrite:
    move.l [Frame::ARGUMENTS,a6],[a7]
    addq.l #CallArguments::FIRST + 1,[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Write]
    addq.l #6,a7
    clr.l d0
    bra.w Return

    ; `Cconws`.
    DoWriteLine:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [CallArguments::FIRST,a0],[Frame::TEXT,a6]
    clr.l [Frame::LENGTH,a6]
    bra TestCharacter
    CountCharacter:
    addq.l #1,[Frame::LENGTH,a6]
    TestCharacter:
    movea.l [Frame::LENGTH,a6],a0
    movea.l [Frame::TEXT,a6],a1
    tst.b [0,a0,a1.l]
    bne CountCharacter
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::LENGTH,a6],-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Write]
    addq.l #6,a7
    move.l d0,[Frame::WRITTEN,a6]
    bge TestWritten
    move.l [Frame::WRITTEN,a6],d0
    bra.w Return
    Unreached2:
    bra DoReadLine
    TestWritten:
    move.l [Frame::WRITTEN,a6],d0
    cmp.l [Frame::LENGTH,a6],d0
    bge IsWritten
    moveq #-1,d0
    bra.w Return
    Unreached3:
    bra DoReadLine
    IsWritten:
    clr.l d0
    bra.w Return

    ; `Cconrs`: reads a line, and shows it.
    DoReadLine:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [CallArguments::FIRST,a0],[Frame::TEXT,a6]
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[Frame::LEFT,a6]
    addq.l #1,[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],d0
    addq.l #1,d0
    move.l d0,[Frame::NAME,a6]
    clr.w [Frame::INDEX,a6]
    bra TestRead
    NextCharacter:
    move.l [Frame::NAME,a6],[a7]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    addq.l #6,a7
    cmp.l #1,d0
    bne IsEndOfFile
    move.l [Frame::NAME,a6],[a7]
    move.l #1,-[a7]
    move.l #SHOW_CHARACTER_CALL,-[a7]
    jsr [CallGemdos]
    addq.l #8,a7
    movea.l [Frame::NAME,a6],a0
    cmpi.b #RETURN,[a0]
    bne IsNoReturn

    ; The line feed after it, too.
    pea [Frame::CHARACTER,a6]
    move.l #1,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    jsr [Read]
    adda.w #$A,a7
    bra LineDone
    IsNoReturn:
    bra CountRead
    IsEndOfFile:
    bra LineDone
    CountRead:
    addq.w #1,[Frame::INDEX,a6]
    addq.l #1,[Frame::NAME,a6]
    TestRead:
    move.w [Frame::LEFT,a6],d0
    subq.w #1,[Frame::LEFT,a6]
    tst.w d0
    bne NextCharacter
    LineDone:
    move.w [Frame::INDEX,a6],d0
    movea.l [Frame::TEXT,a6],a1
    move.b d0,[a1]
    clr.l d0
    bra.w Return

    ; The calls that ask whether there is a character.
    DoInputStatus:
    move.w [Frame::HANDLE,a6],[a7]
    jsr [GetOpenFile]
    move.l d0,[Frame::OPEN_FILE,a6]
    bne IsOpen
    clr.l d0
    bra.w Return
    IsOpen:
    movea.l [Frame::OPEN_FILE,a6],a0
    move.l [OpenFile::PLACE,a0],d0
    movea.l [Frame::OPEN_FILE,a6],a1
    move.l [OpenFile::BYTES,a1],d1
    cmp.l d1,d0
    beq HasNoMore
    moveq #-1,d0
    bra.w Return
    HasNoMore:
    clr.l d0
    bra.w Return

    ; The calls that ask whether one can be written.
    DoOutputStatus:
    moveq #-1,d0
    bra.w Return
    Unreached4:
    bra IsDevice
    FindRoutine:
    subq.w #1,d0
    cmp.w #LAST_HANDLE_CALL - 1,d0
    bhi IsDevice
    asl.w #2,d0
    movea.w d0,a0
    adda.l #HandleCalls,a0
    movea.l [a0],a0
    jmp [a0]

    ; The device itself. `Cconws` and `Cconrs` have an address, a long, as their argument.
    IsDevice:
    cmpi.w #CALL_READ_LINE,[Frame::NUMBER,a6]
    beq HasAddress
    cmpi.w #CALL_PRINT_LINE,[Frame::NUMBER,a6]
    bne HasNoAddress
    HasAddress:
    move.w #1,[Frame::KIND,a6]
    bra TestHandleCall
    HasNoAddress:
    clr.w [Frame::KIND,a6]

    ; The calls with a handle, which may stand for a character device.
    TestHandleCall:
    btst #USES_HANDLE_BIT,[Frame::KIND + 1,a6]
    beq.w TestName
    cmpi.w #HANDLE_AFTER_LONG,[Frame::KIND,a6]
    bne HandleIsFirst
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],[Frame::HANDLE,a6]
    bra HasHandle
    HandleIsFirst:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],[Frame::HANDLE,a6]
    HasHandle:
    cmpi.w #FIRST_HANDLE,[Frame::HANDLE,a6]
    blt IsStandard
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],[Frame::FILE,a6]
    bra TestFile
    IsStandard:
    tst.w [Frame::HANDLE,a6]
    blt IsNegative
    movea.w [Frame::HANDLE,a6],a0
    movea.l [CurrentProgram],a1
    move.b [$30,a0,a1.l],d0
    ext.w d0
    move.w d0,[Frame::HANDLE,a6]
    ble IsNoFile
    move.w [Frame::HANDLE,a6],d0
    subq.w #FIRST_HANDLE,d0
    muls #Handle::SIZE,d0
    add.l #Handles,d0
    movea.l d0,a0
    move.l [a0],[Frame::FILE,a6]
    bra HasStandard
    IsNoFile:
    movea.w [Frame::HANDLE,a6],a0
    move.l a0,[Frame::FILE,a6]
    HasStandard:
    bra TestFile
    IsNegative:
    movea.w [Frame::HANDLE,a6],a0
    move.l a0,[Frame::FILE,a6]
    TestFile:
    tst.l [Frame::FILE,a6]
    bne HasFile
    moveq #ERROR_BAD_HANDLE,d0
    bra.w Return

    ; A device: `Fread` from it reads one character or a line, and `Fwrite` writes to it. The other calls do nothing.
    HasFile:
    tst.l [Frame::FILE,a6]
    bge.w TestName
    move.l [Frame::FILE,a6],d0
    move.w d0,[Frame::DEVICE,a6]
    move.l [Frame::ARGUMENTS,a6],d0
    addq.l #CallArguments::FOURTH,d0
    move.l d0,[Frame::MORE_ARGUMENTS,a6]
    cmpi.w #CALL_READ,[Frame::NUMBER,a6]
    bne TestWrite
    movea.l [Frame::ARGUMENTS,a6],a0
    tst.w [CallArguments::SECOND,a0]
    beq ReadDevice
    clr.l d0
    bra.w Return
    ReadDevice:
    movea.l [Frame::ARGUMENTS,a6],a0
    cmpi.w #1,[CallArguments::THIRD,a0]
    bne ReadDeviceLine
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],-[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    jsr [ReadAndShow]
    addq.l #2,a7
    movea.l [a7]+,a0
    move.b d0,[a0]
    moveq #1,d0
    bra.w Return
    ReadDeviceLine:
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    jsr [EditLine]
    addq.l #4,a7
    ext.l d0
    bra.w Return
    TestWrite:
    cmpi.w #CALL_WRITE,[Frame::NUMBER,a6]
    bne IsOtherCall
    movea.l [Frame::MORE_ARGUMENTS,a6],a0
    move.l [a0],[Frame::TEXT,a6]
    addq.w #CHARACTER_DEVICES,[Frame::DEVICE,a6]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [CallArguments::SECOND,a0],[Frame::FILE,a6]
    bra TestLeft
    NextWritten:
    cmpi.w #CONSOLE_DEVICE,[Frame::DEVICE,a6]
    bne IsNotConsole
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    jsr [WriteExpanded]
    addq.l #2,a7
    addq.l #1,[Frame::TEXT,a6]
    bra TestLeft
    IsNotConsole:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    addq.l #1,[Frame::TEXT,a6]
    TestLeft:
    move.l [Frame::FILE,a6],d0
    subq.l #1,[Frame::FILE,a6]
    tst.l d0
    bne NextWritten
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [CallArguments::SECOND,a0],d0
    bra.w Return
    IsOtherCall:
    clr.l d0
    bra.w Return

    ; `Fcreate` and `Fopen` of a device's name give its negative number as a word: the high word is 0.
    TestName:
    clr.l [Frame::ANSWER,a6]
    cmpi.w #CALL_OPEN,[Frame::NUMBER,a6]
    beq HasName
    cmpi.w #CALL_CREATE,[Frame::NUMBER,a6]
    bne.w TestAnswer
    HasName:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.l [CallArguments::FIRST,a0],[Frame::NAME,a6]
    move.l #ConsoleName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsConsole
    move.l #LowerConsoleName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestSerial
    IsConsole:
    move.l #-1 & $FFFF,[Frame::ANSWER,a6]
    bra.w TestAnswer
    TestSerial:
    move.l #SerialName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsSerial
    move.l #LowerSerialName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestPrinter
    IsSerial:
    move.l #-2 & $FFFF,[Frame::ANSWER,a6]
    bra TestAnswer
    TestPrinter:
    move.l #PrinterName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    bne IsPrinter
    move.l #LowerPrinterName,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.w #DEVICE_NAME_BYTES,-[a7]
    jsr [AreBytesEqual]
    addq.l #6,a7
    tst.w d0
    beq TestAnswer
    IsPrinter:
    move.l #-3 & $FFFF,[Frame::ANSWER,a6]

    ; All others: with their arguments, as many as they may have.
    TestAnswer:
    tst.l [Frame::ANSWER,a6]
    bne.w GetAnswer
    andi.w #KIND_BITS,[Frame::KIND,a6]
    move.w [Frame::KIND,a6],d0
    bra.w FindArguments
    CallWithTwo:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    addq.l #4,a7
    move.l d0,[Frame::ANSWER,a6]
    bra.w GetAnswer
    CallWithFour:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    bra.w GetAnswer
    CallWithSix:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SIXTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIFTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    adda.w #$C,a7
    move.l d0,[Frame::ANSWER,a6]
    bra GetAnswer
    CallWithSeven:
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SEVENTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SIXTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIFTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FOURTH,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::THIRD,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::SECOND,a0],-[a7]
    movea.l [Frame::ARGUMENTS,a6],a0
    move.w [CallArguments::FIRST,a0],-[a7]
    movea.l [Frame::CALL,a6],a0
    movea.l [a0],a0
    jsr [a0]
    adda.w #$E,a7
    move.l d0,[Frame::ANSWER,a6]
    bra GetAnswer
    FindArguments:
    tst.w d0
    beq.w CallWithTwo
    cmp.w #1,d0
    beq.w CallWithFour
    cmp.w #2,d0
    beq.w CallWithSix
    cmp.w #3,d0
    beq CallWithSeven
    GetAnswer:
    move.l [Frame::ANSWER,a6],d0
    Return:
    unlk a6
    rts
.endproc

;; Counts <CurrentTime> on, and at midnight <CurrentDate>.
.proc CountTime
    .enum Frame
        MILLISECONDS = 8
    .endenum
    ; D7: the month.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::MILLISECONDS,a6],d0
    ext.l d0
    add.l d0,[TickedLong]
    move.w [Frame::MILLISECONDS,a6],d0
    add.w d0,[TickedTime]
    cmpi.w #TWO_SECONDS,[TickedTime]
    blt.w Return
    subi.w #TWO_SECONDS,[TickedTime]

    ; Two seconds.
    addq.w #1,[CurrentTime]
    move.w [CurrentTime],d0
    and.w #SECONDS_BITS,d0
    cmp.w #SECONDS_END,d0
    bne.w Return

    ; A minute.
    andi.w #~SECONDS_BITS,[CurrentTime]
    addi.w #MINUTE_STEP,[CurrentTime]
    move.w [CurrentTime],d0
    and.w #MINUTE_BITS,d0
    cmp.w #MINUTE_END,d0
    bne.w Return

    ; An hour.
    andi.w #~MINUTE_BITS,[CurrentTime]
    addi.w #HOUR_STEP,[CurrentTime]
    move.w [CurrentTime],d0
    and.w #HOUR_BITS,d0
    cmp.w #HOUR_END,d0
    bne.w Return

    ; A day. The 28th is the last only of a February.
    clr.w [CurrentTime]
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #31,d0
    beq NextMonth
    addq.w #1,[CurrentDate]
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #28,d0
    bls.w Return
    move.w [CurrentDate],d7
    asr.w #5,d7
    and.w #MONTH_BITS >> 5,d7
    cmp.w #2,d7
    bne TestDay
    move.w [CurrentDate],d0
    and.w #LEAP_YEAR_BITS,d0
    bne TestDay
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    cmp.w #29,d0
    bls Return
    bra NextMonth
    TestDay:
    move.w [CurrentDate],d0
    and.w #DAY_BITS,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #MonthDays,a1
    move.w [a1],d1
    cmp.w d1,d0
    bls Return

    ; A month.
    NextMonth:
    andi.w #~DAY_BITS,[CurrentDate]
    addi.w #MONTH_STEP + 1,[CurrentDate]
    move.w [CurrentDate],d0
    and.w #MONTH_BITS,d0
    cmp.w #DECEMBER,d0
    bls Return

    ; A year.
    andi.w #~(MONTH_BITS | DAY_BITS),[CurrentDate]
    addi.w #YEAR_STEP + MONTH_STEP + 1,[CurrentDate]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Forgets all about a disk that was changed: its files, directories and buffers. Then the new one's parameters are
;; read.
;; Out: d0 = 0, or the error
.proc ForgetDisk
    .enum Frame
        LOCALS = -$12
        UNUSED2 = -$12
        UNUSED = -$E
        BUFFER = -$A
        ROOT = -6
        INDEX = -2
        DRIVE = 8
        ERROR = $A
    .endenum
    link a6,#Frame::LOCALS

    ; The files.
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    move.l [$26,a0],[Frame::ROOT,a6]
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    move.l [0,a0,a1.l],[a7]
    bsr.w ForgetFiles

    ; The table's.
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    tst.l [$1E,a0]
    beq HasNoTable
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    movea.l [0,a0,a1.l],a0
    move.l [$1E,a0],[a7]
    jsr [FreeRecord]

    ; The programs' current directories.
    HasNoTable:
    clr.w [Frame::INDEX,a6]
    bra TestEntry
    NextEntry:
    movea.w [Frame::INDEX,a6],a0
    movea.l #DirectoryUses,a1
    tst.b [0,a0,a1.l]
    beq StepEntry
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Directories,a1
    movea.l [0,a0,a1.l],a0
    move.l [$24,a0],d0
    movea.l [Frame::ROOT,a6],a1
    move.l [Directory::DISK,a1],d1
    cmp.l d1,d0
    bne StepEntry
    movea.l #DirectoryUses,a0
    movea.w [Frame::INDEX,a6],a1
    adda.l a1,a0
    clr.b [a0]
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Directories,a0
    move.l #0,[a0]
    StepEntry:
    addq.w #1,[Frame::INDEX,a6]
    TestEntry:
    cmpi.w #DIRECTORY_COUNT,[Frame::INDEX,a6]
    blt NextEntry

    ; All directories, and the disk.
    tst.l [Frame::ROOT,a6]
    beq HasNoRoot
    move.l [Frame::ROOT,a6],[a7]
    bsr.w ForgetDirectories
    HasNoRoot:
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #Disks,a1
    move.l [0,a0,a1.l],[a7]
    jsr [FreeRecord]
    movea.w [Frame::DRIVE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #Disks,a0
    move.l #0,[a0]

    ; The buffers.
    clr.w [Frame::INDEX,a6]
    bra TestList
    NextList:
    movea.w [Frame::INDEX,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #_bufl,a0
    move.l [a0],[Frame::BUFFER,a6]
    bra TestBuffer
    NextBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.w [SectorBuffer::DRIVE,a0],d0
    cmp.w [Frame::DRIVE,a6],d0
    bne StepBuffer
    movea.l [Frame::BUFFER,a6],a0
    move.w #NO_DRIVE,[SectorBuffer::DRIVE,a0]
    StepBuffer:
    movea.l [Frame::BUFFER,a6],a0
    move.l [a0],[Frame::BUFFER,a6]
    TestBuffer:
    tst.l [Frame::BUFFER,a6]
    bne NextBuffer
    addq.w #1,[Frame::INDEX,a6]
    TestList:
    cmpi.w #BUFFER_LISTS,[Frame::INDEX,a6]
    blt NextList
    move.l [Frame::ERROR,a6],[a7]
    move.w [Frame::DRIVE,a6],-[a7]
    bsr ReadDisk
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; Reads a new disk's parameters and makes its records.
;; Out: d0 = 0, or the error for a disk that has none
.proc ReadDisk
    .enum Frame
        DRIVE = 8
        ERROR = $A
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    move.w [Frame::DRIVE,a6],[a7]
    move.w #BIOS_DISK_PARAMETERS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne HasParameters
    moveq #1,d0
    move.w [Frame::DRIVE,a6],d1
    asl.w d1,d0
    not.w d0
    and.w d0,[UsedDrives]
    move.l [Frame::ERROR,a6],d0
    bra Return
    HasParameters:
    move.w [Frame::DRIVE,a6],[a7]
    move.l a5,-[a7]
    jsr [AddDisk]
    addq.l #4,a7
    tst.l d0
    beq IsAdded
    moveq #ERROR_NO_MEMORY,d0
    bra Return
    IsAdded:
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tgetdate`.
;; Out: d0 = <CurrentDate>
.proc GetSystemDate
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    clr.l d0
    move.w [CurrentDate],d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tsetdate`: sets the date, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for a month or a day that is too high. A day 0 is taken
.proc SetSystemDate
    .enum Frame
        DATE = 8
    .endenum
    ; D6: the day. D7: the month.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DATE,a6],d7
    asr.w #5,d7
    and.w #MONTH_BITS >> 5,d7
    move.w [Frame::DATE,a6],d6
    and.w #DAY_BITS,d6
    move.w [Frame::DATE,a6],d0
    moveq #9,d1
    asr.w d1,d0
    cmp.w #LAST_YEAR,d0
    ble IsYear
    moveq #-1,d0
    bra Return
    IsYear:
    cmp.w #12,d7
    ble IsMonth
    moveq #-1,d0
    bra Return
    IsMonth:
    cmp.w #2,d7
    bne IsNoLeapDay
    move.w [Frame::DATE,a6],d0
    and.w #LEAP_YEAR_BITS,d0
    bne IsNoLeapDay
    cmp.w #29,d6
    ble IsLeapDay
    moveq #-1,d0
    bra Return
    IsLeapDay:
    bra IsDay
    IsNoLeapDay:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #MonthDays,a0
    cmp.w [a0],d6
    ble IsDay
    moveq #-1,d0
    bra Return
    IsDay:
    move.w [Frame::DATE,a6],[CurrentDate]
    jsr [PassTimeOn]
    clr.l d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tgettime`.
;; Out: d0 = <CurrentTime>
.proc GetSystemTime
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    clr.l d0
    move.w [CurrentTime],d0
    unlk a6
    rts
.endproc

;; The GEMDOS call `Tsettime`: sets the time, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for no time
.proc SetSystemTime
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        TIME = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::TIME,a6],d0
    and.w #SECONDS_BITS,d0
    cmp.w #SECONDS_END,d0
    blt HasSeconds
    moveq #-1,d0
    bra Return
    HasSeconds:
    move.w [Frame::TIME,a6],d0
    and.w #MINUTE_BITS,d0
    cmp.w #MINUTE_END,d0
    blt HasMinute
    moveq #-1,d0
    bra Return
    HasMinute:
    move.w [Frame::TIME,a6],d0
    and.w #HOUR_BITS,d0
    cmp.w #HOUR_END,d0
    bcs HasHour
    moveq #-1,d0
    bra Return
    HasHour:
    move.w [Frame::TIME,a6],[CurrentTime]
    jsr [PassTimeOn]
    clr.l d0
    Return:
    unlk a6
    rts
.endproc
