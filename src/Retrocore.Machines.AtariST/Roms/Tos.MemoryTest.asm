; retrocore: style=strict
;; TOS 2.06: THE MEMORY TEST
;;
;; The test of the memory that TOS 2.06 does while it waits for the hard disks after the power came on
;; (<StartFromHardDisk>), one block of 128 KB at a time, so that a key can end it. Tos.asm describes the system as a
;; whole.

;; Does the next step of the memory test: a block of the ST's memory, and then of that which <ramtop> says a TT has
;; besides. A bar has one column for each part that is still to be tested, and each becomes a line, or an X if the part
;; is bad.
;; Out: d0 = 0 while there is more to do, and then -1
.proc TestMemory
    ; Goes on where the last step has left off.
    movea.l [MemoryTestStep],a0
    move.l a0,d0
    beq StartTest
    jmp [a0]
    StartTest:
    movea.l #MemoryTestText,a0
    bsr.w ShowOnConsole
    clr.l [MemoryTestPlace]

    ; The memory is counted from 0 on, but only what is free is tested, in whole blocks.
    move.l [phystop],[MemoryTestEnd]
    move.l [_membot],d0
    add.l #TEST_BLOCK - 1,d0
    move.l #TEST_BLOCK - 1,d1
    not.l d1
    and.l d1,d0
    move.l d0,[MemoryTestStart]
    move.l [_memtop],d0
    and.l d1,d0
    move.l d0,[MemoryTestLimit]
    clr.w [MemoryIsBad]
    move.l #TestStMemory,[MemoryTestStep]
    bra.w ShowMemoryBar
    TestStMemory:
    bsr.w TestBlock
    move.w [MemoryIsBad],d1
    or.w d0,d1
    move.w d1,[MemoryIsBad]
    move.l [MemoryInColumn],d0
    sub.l #TEST_BLOCK,d0
    move.l d0,[MemoryInColumn]
    bgt TestEnd
    move.l [MemoryPerColumn],d0
    add.l d0,[MemoryInColumn]

    ; The bar's next column is done.
    tst.w [MemoryIsBad]
    beq IsGood
    move.w #'X',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    bra HasColumn
    IsGood:
    move.w #'-',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    HasColumn:
    clr.w [MemoryIsBad]
    TestEnd:
    move.l [MemoryTestPlace],d0
    cmp.l [MemoryTestEnd],d0
    bne IsNotDone

    ; At the end the size takes the place of the bar's last nine columns.
    move.l d7,-[a7]
    moveq #9 - 1,d7
    NextBack:
    move.w #BACKSPACE,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    dbf d7,NextBack
    move.l [a7]+,d7
    move.w #' ',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.l [phystop],d0
    asr.l #8,d0
    asr.l #2,d0
    bsr.w ShowPaddedNumber
    movea.l #KilobytesText,a0
    bsr.w ShowOnConsole
    move.l #TestTtMemory,[MemoryTestStep]
    IsNotDone:
    clr.l d0
    rts

    ; The TT's own memory, from <TT_MEMORY> on.
    TestTtMemory:
    clr.w [MemoryIsBad]
    move.l [ramtop],d0
    beq.w EndTest
    cmp.l #TT_MEMORY,d0
    beq.w EndTest
    move.l d0,[MemoryTestEnd]
    move.l #TT_MEMORY,[MemoryTestPlace]
    move.l [MemoryTestPlace],[MemoryTestStart]
    move.l #TEST_BLOCK - 1,d1
    not.l d1
    and.l d1,d0
    move.l d0,[MemoryTestLimit]
    movea.l #TtMemoryText,a0
    bsr.w ShowOnConsole
    move.l #TestTtBlock,[MemoryTestStep]
    bra.w ShowMemoryBar
    TestTtBlock:
    bsr.w TestBlock
    move.w [MemoryIsBad],d1
    or.w d0,d1
    move.w d1,[MemoryIsBad]
    move.l [MemoryInColumn],d0
    sub.l #TEST_BLOCK,d0
    move.l d0,[MemoryInColumn]
    bgt TestEnd2
    move.l [MemoryPerColumn],d0
    add.l d0,[MemoryInColumn]
    tst.w [MemoryIsBad]
    beq IsGood2
    move.w #'X',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    bra HasColumn2
    IsGood2:
    move.w #'-',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    HasColumn2:
    clr.w [MemoryIsBad]
    TestEnd2:
    move.l [MemoryTestPlace],d0
    cmp.l [MemoryTestLimit],d0
    bne IsNotDone2
    move.l d7,-[a7]
    moveq #9 - 1,d7
    NextBack2:
    move.w #BACKSPACE,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    dbf d7,NextBack2
    move.l [a7]+,d7
    move.w #' ',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.l [ramtop],d0
    sub.l #TT_MEMORY,d0
    asr.l #8,d0
    asr.l #2,d0
    bsr.w ShowPaddedNumber
    movea.l #KilobytesText,a0
    bsr.w ShowOnConsole
    move.l #EndTest,[MemoryTestStep]
    IsNotDone2:
    clr.l d0
    rts
    EndTest:
    movea.l #TestCompleteText,a0
    bsr.w ShowOnConsole
    move.l #IsDone,[MemoryTestStep]
    clr.l d0
    rts
.endproc

;; Ends the memory test early, and says so. It does nothing before the test or after its end.
;; Out: d0 = -1
.proc AbortMemoryTest
    tst.l [MemoryTestStep]
    beq IsDone
    cmpi.l #IsDone,[MemoryTestStep]
    beq IsDone
    movea.l #TestAbortedText,a0
    bsr.w ShowOnConsole
    move.l #IsDone,[MemoryTestStep]
.endproc

;; The step after the memory test's end, and the end of <AbortMemoryTest>.
;; Out: d0 = -1
IsDone:
    moveq #-1,d0
    rts

;; Shows the bar of the memory test in inverse letters, with a column for each block, or 32 columns for more than 4 MB,
;; and goes back to its start.
;; Out: d0 = 0
.proc ShowMemoryBar
    ; Up to 1 MB the bar is so short that the size would later cover the text before it, so spaces come between them.
    move.l [MemoryTestEnd],d0
    sub.l [MemoryTestPlace],d0
    cmp.l #$100000,d0
    bhi HasSpaces
    movea.l #SpacesText,a0
    bsr.w ShowOnConsole
    HasSpaces:
    movea.l #InverseText,a0
    bsr.w ShowOnConsole
    move.l [MemoryTestEnd],d0
    sub.l [MemoryTestPlace],d0
    cmp.l #$400000,d0
    ble OneBlockEach
    move.l d0,d2
    lsr.l #5,d2
    move.l d2,[MemoryPerColumn]
    moveq #32,d2
    bra HasColumns
    OneBlockEach:
    move.l #TEST_BLOCK,[MemoryPerColumn]
    move.l d0,d2
    clr.w d2
    swap d2
    lsr.l #1,d2
    HasColumns:
    move.l d7,-[a7]
    move.l [MemoryPerColumn],[MemoryInColumn]
    move.l d2,d7
    move.l d2,-[a7]
    NextColumn:
    move.w #' ',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    subq.l #1,d7
    bne NextColumn
    move.l [a7]+,d7
    NextBack:
    move.w #BACKSPACE,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    subq.l #1,d7
    bne NextBack
    move.l [a7]+,d7
    clr.l d0
    rts
.endproc

;; What the memory test shows first.
MemoryTestText:
    .byte "Memory Test:", 13, 10, "ST RAM ", 0

;; What it shows before the TT's memory.
TtMemoryText:
    .byte 13, 10, "TT RAM ", 0

;; What it shows at its end.
TestCompleteText:
    .byte 13, 10, "Memory Test Complete.", 13, 10, 0

;; What comes after a size: the end of the inverse letters, and nothing behind it in the line.
KilobytesText:
    .byte " KB", 27, "q", 27, "K", 0

;; What a key brings.
TestAbortedText:
    .byte 13, 10, "Memory Test Aborted.", 27, "q", 13, 10, 0

;; The start of inverse letters.
InverseText:
    .byte 27, "p", 0

;; Room for the size of a short bar.
SpacesText:
    .byte "       ", 0

;; Shows a text on the console.
;; In: a0 = the text, which ends with 0
.proc ShowOnConsole
    ; A5: the place.
    move.l a5,-[a7]
    movea.l a0,a5
    NextCharacter:
    move.b [a5]+,d0
    beq Done
    move.w d0,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    bra NextCharacter
    Done:
    movea.l [a7]+,a5
    rts
.endproc

;; Tests a block of 128 KB, if it isn't in use, with all bits set, a bit that wanders, and all bits clear, which stay.
;; The next step has the block after it.
;; Out: d0 = 0 when the block is good or in use, and otherwise -1
.proc TestBlock
    moveq #0,d0
    move.l [MemoryTestPlace],d1
    cmp.l [MemoryTestStart],d1
    bcs HasAnswer
    cmp.l [MemoryTestLimit],d1
    bcc HasAnswer

    ; All bits set.
    move.l #TEST_BLOCK / 4 - 1,d0
    move.l d0,d1
    movea.l [MemoryTestPlace],a0
    moveq #-1,d2
    NextWrite:
    move.l d2,[a0]+
    dbf d0,NextWrite
    movea.l [MemoryTestPlace],a0
    move.l d1,d0
    NextRead:
    cmp.l [a0]+,d2
    dbne d0,NextRead
    bne IsBad

    ; A bit that goes up by one place from each long to the next.
    movea.l [MemoryTestPlace],a0
    move.l d1,d0
    moveq #1,d2
    NextWrite2:
    rol.l #1,d2
    move.l d2,[a0]+
    dbf d0,NextWrite2
    movea.l [MemoryTestPlace],a0
    move.l d1,d0
    moveq #1,d2
    NextRead2:
    rol.l #1,d2
    cmp.l [a0]+,d2
    dbne d0,NextRead2
    bne IsBad

    ; All bits clear.
    movea.l [MemoryTestPlace],a0
    move.l d1,d0
    moveq #0,d2
    NextWrite3:
    move.l d2,[a0]+
    dbf d0,NextWrite3
    movea.l [MemoryTestPlace],a0
    move.l d1,d0
    NextRead3:
    cmp.l [a0]+,d2
    dbne d0,NextRead3
    bne IsBad
    moveq #0,d0
    bra HasAnswer
    IsBad:
    moveq #-1,d0
    HasAnswer:
    movea.l [MemoryTestPlace],a0
    adda.l #TEST_BLOCK,a0
    move.l a0,[MemoryTestPlace]
    rts
.endproc

;; Shows a number on the console. Nothing calls it.
;; In: d0 = the number, below 100000
.proc ShowNumber
    movem.l d3-d4,-[a7]
    moveq #1,d4
    bra ShowPaddedNumber::StartNumber
    ; It goes on in <ShowPaddedNumber>.
.endproc

;; Shows a number on the console, with spaces before it for five digits.
;; In: d0 = the number, below 100000
.proc ShowPaddedNumber
    ; D2: the place's value. D3: not zero after the first digit. D4: not zero to leave the spaces out.
    movem.l d3-d4,-[a7]
    clr.l d4
    StartNumber:
    move.l #10000,d2
    clr.w d3

    ; 64 MB has its digits written out, though the division below could do it too.
    cmp.l #$10000,d0
    bne NextDigit
    move.w #'6',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.w #'5',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.w #'5',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.w #'3',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    move.w #'6',-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    bra Done

    ; The digit is the division's result, and the rest goes on to the next.
    NextDigit:
    divu d2,d0
    swap d0
    move.w d0,d1
    swap d0
    movem.l d1-d2,-[a7]
    or.b d0,d0
    bne IsDigit
    tst.w d3
    bne IsDigit
    cmpi.l #1,d2
    beq IsDigit
    tst.w d4
    bne HasShown
    move.b #' ',d0
    bra ShowIt
    IsDigit:
    addi.b #'0',d0
    moveq #1,d3
    ShowIt:
    move.w d0,-[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    trap #13
    addq.w #6,a7
    HasShown:
    movem.l [a7]+,d1-d2
    move.l d1,d0
    moveq #10,d1
    divu d1,d2
    bne NextDigit
    Done:
    movem.l [a7]+,d3-d4
    rts
.endproc
