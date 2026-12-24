; retrocore: style=strict
;; TOS 1.02: SHOWING AND PRINTING A FILE
;;
;; What the Desktop of TOS 1.02 shows a file as text with, and prints it with. Tos.FirstTypeFile.asm has the routines of
;; TOS 1.00. Tos.asm describes the system as a whole.

;; Shows a file as text on the screen, which has been prepared for a program that doesn't use GEM.
;; In: a7 = the stack, with the return address and the file's path
;; Out: d0 = 1, or 0 when the file can't be opened or there is no memory
;; Uses: d1-d2, a0-a2
.proc ShowFile
    move.w #1,-[a7]
    bra PrintFile::PutPath
.endproc

;; Prints a file. The Desktop's screen stays meanwhile.
;; In: a7 = the stack, with the return address and the file's path
;; Out: d0 = 1, or 0 when the file can't be opened or there is no memory
;; Uses: d1-d2, a0-a2
.proc PrintFile
    move.w #0,-[a7]
    PutPath:
    move.l [6,a7],-[a7]
    bsr TypeFile
    addq.l #6,a7
    rts
.endproc

;; Shows a file as text on the screen, or prints it, 4,096 bytes at a time. While it is printed, Control-C or Q ends it.
;; In: a7 = the stack, with the return address, the file's path, and a word: 1 to show it, or 0 to print it
;; Out: d0 = 1, or 0 when the file can't be opened or there is no memory. A file that was opened stays open in that
;;   case.
;; Uses: d1-d2, a0-a2
.proc TypeFile
    .enum Frame
        PATH = $28
        SHOWS = $2C
    .endenum
    ; D3: the file's handle. D4: 1 for a printer at the parallel port, or 0 for the serial one. D5: the character. A3:
    ; the address of the memory, and A6: its size.
    movem.l d3-d7/a3-a6,-[a7]
    movea.l #4096,a6
    clr.w [IsLastPart]
    clr.w -[a7]
    move.l [Frame::PATH + 2,a7],-[a7]
    CallGem CallFopen, CallFopen2
    addq.l #6,a7
    move.w d0,d3
    tst.w [GemdosFailed]
    beq IsOpen
    Fail:
    clr.w d0
    bra.w Return
    IsOpen:
    move.l a6,-[a7]
    CallGem CallMalloc, CallMalloc2
    addq.l #4,a7
    movea.l d0,a3
    tst.l d0
    beq Fail
    move.w a6,[CharacterPlace]
    tst.w [Frame::SHOWS,a7]
    beq Print
    bsr.w ShowPages
    bra Close
    Print:
    pea [PRINTER_KIND_CALL << 16 | $FFFF]
    CallGem AskXbios
    addq.l #4,a7
    andi.w #$10,d0
    beq IsParallel
    clr.w d4
    bra HasPort
    IsParallel:
    moveq #1,d4
    HasPort:
    bra ReadNext
    NextCharacter:
    move.w #$FF,-[a7]
    CallGem CallCrawio
    move.w d0,[a7]
    CallGem ToCapital
    addq.w #2,a7
    cmpi.w #CONTROL_C,d0
    beq Close
    cmp.b #'Q',d0
    beq Close
    bsr.w PrintFileCharacter
    beq Close
    ReadNext:
    bsr ReadFileCharacter
    bne NextCharacter

    ; A new line at the end.
    move.w #RETURN,d5
    bsr.w PrintFileCharacter
    move.w #LINE_FEED,d5
    bsr.w PrintFileCharacter
    Close:
    move.w d3,-[a7]
    CallGem CallFclose, CallFclose2
    move.l a3,-[a7]
    CallGem CallMfree
    addq.l #6,a7
    moveq #1,d0
    Return:
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Takes the next character of the file that <TypeFile> shows or prints, and reads the next part when it is needed. A
;; fault: a file whose length is a multiple of 4,096 has no end here. The last part is given again and again.
;; In: d3 = the file's handle, a3 = the address of the memory, a6 = its size
;; Out: d0 = 1, or 0 at the end, zero = set for 0, d5 = the character
;; Uses: d1-d2, d5, a0-a2
.proc ReadFileCharacter
    move.w [CharacterPlace],d1
    cmpi.w #-1,d1
    beq AtEnd
    cmp.w [CharacterEnd],d1
    bne TestIfRead
    tst.w [IsLastPart]
    beq TestIfRead
    AtEnd:
    clr.w d0
    bra Return
    TestIfRead:
    cmp.w a6,d1
    bne Take
    clr.w [CharacterPlace]
    move.l a3,-[a7]
    move.w a6,-[a7]
    move.w d3,-[a7]
    CallGem CallFread, CallFread2
    addq.l #8,a7
    move.w d0,[CharacterEnd]
    cmp.w a6,d0
    beq Take
    move.w #1,[IsLastPart]
    Take:
    move.w [CharacterPlace],d1
    move.b [0,a3,d1.w],d5
    ext.w d5
    and.w #$FF,d5
    addq.w #1,[CharacterPlace]
    moveq #1,d0
    Return:
    rts
.endproc

;; Shows a file, 22 lines at first. Then the space key goes on for as many, Return for one line, and Control-C or Q ends
;; it. At the end it waits for any key.
;; In: d3 = the file's handle, a3 = the address of the memory, a6 = its size
;; Uses: d0-d2, d5-d7, a0-a2, a4-a5
.proc ShowPages
    ; D7: 1 when it is over.
    clr.w d7
    pea [WrapLines]
    move.w #GEMDOS_CCONWS,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    bsr.w ShowScreenful
    Continue:
    cmpi.w #-1,[CharacterPlace]
    bne IsNotAtEnd
    AwaitKey:
    move.w #$FF,-[a7]
    CallGem CallCrawio
    addq.l #2,a7
    tst.w d0
    beq AwaitKey
    move.w #1,d7
    bra TestIfStopped
    IsNotAtEnd:
    bsr AskForMore
    cmp.b #'Q',d0
    bne TestControlC
    Stop:
    moveq #1,d7
    bra TestIfStopped
    TestControlC:
    cmpi.w #CONTROL_C,d0
    beq Stop
    cmpi.w #' ',d0
    bne TestReturn
    bsr ShowScreenful
    bra TestIfStopped
    TestReturn:
    cmpi.w #RETURN,d0
    bne TestIfStopped
    bsr ShowLine
    TestIfStopped:
    tst.w d7
    beq Continue
    rts
.endproc

;; Shows <MoreText>, waits for a key, and clears the line again.
;; Out: d0 = the character, as a capital letter
;; Uses: d1-d2, d5, a0-a2, a5
.proc AskForMore
    pea [MoreText]
    bsr.w ShowPlainText
    addq.l #4,a7
    AwaitKey:
    move.w #$FF,-[a7]
    CallGem CallCrawio
    addq.l #2,a7
    tst.w d0
    beq AwaitKey
    move.w d0,-[a7]
    CallGem ToCapital
    move.w d0,d5
    pea [ClearLine]
    move.w #GEMDOS_CCONWS,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.w d5,d0
    rts
.endproc

;; Shows 22 lines of a file, or less at its end.
;; In: d3 = the file's handle, a3 = the address of the memory, a6 = its size
;; Out: d0 = 1, or 0 at the end, zero = set for 0
;; Uses: d1-d2, d5-d6, a0-a2, a4-a5
.proc ShowScreenful
    moveq #21,d6
    NextLine:
    bsr ShowLine
    beq Return
    dbf d6,NextLine
    Return:
    rts
.endproc

;; Shows a file up to the next line feed. At its end it shows <EndOfFileText>.
;; In: d3 = the file's handle, a3 = the address of the memory, a6 = its size
;; Out: d0 = 1, or 0 at the end, zero = set for 0
;; Uses: d1-d2, d5, a0-a2, a4-a5
.proc ShowLine
    movea.w #1,a4
    bra ReadNext
    NextCharacter:
    move.w d5,-[a7]
    move.w #2,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios, AskBios2
    addq.w #6,a7
    cmp.w #LINE_FEED,d5
    beq LineDone
    ReadNext:
    bsr.w ReadFileCharacter
    movea.w d0,a4
    bne NextCharacter
    LineDone:
    cmpa.w #0,a4
    beq AtEnd
    moveq #1,d0
    bra Return
    AtEnd:
    move.w #RETURN,-[a7]
    CallGem CallCrawio
    move.w #LINE_FEED,-[a7]
    CallGem CallCrawio
    pea [EndOfFileText]
    bsr ShowPlainText
    addq.l #8,a7
    move.w #-1,[CharacterPlace]
    clr.w d0
    Return:
    rts
.endproc

;; Shows a text on the screen with GEMDOS.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2, a5
.proc ShowPlainText
    movea.l [4,a7],a5
    bra TestCharacter
    NextCharacter:
    move.b [a5],d2
    ext.w d2
    move.w d2,-[a7]
    CallGem CallCrawio
    addq.w #2,a7
    addq.l #1,a5
    TestCharacter:
    tst.b [a5]
    bne NextCharacter
    rts
.endproc

;; Prints a character of a file. When the printer at the parallel port doesn't take it, an alert asks whether to try
;; again.
;; In: d4 = 1 for the parallel port, or 0 for the serial one, d5 = the character
;; Out: d0 = not 0 when it was sent, -1 by the parallel port and 1 by the serial one, or 0 when it was given up, zero =
;;   set for 0
;; Uses: d1-d2, d6, a0-a2
.proc PrintFileCharacter
    tst.w d4
    beq IsSerial
    ; D6: 0 to try again, 99 to give up, and otherwise the character was taken.
    clr.w d6
    bra TestIfTaken
    Next:
    move.w d5,-[a7]
    move.w #GEMDOS_CPRNOUT,-[a7]
    CallGem AskGemdos
    addq.l #4,a7
    move.w d0,d6
    bne TestIfGivenUp
    move.w #1,-[a7]
    clr.w -[a7]
    move.w #$11,-[a7]
    CallGem ShowSystemAlert
    move.w d0,d6
    move.w #1,[a7]
    CallGem ShowBusy, ShowBusy2
    addq.l #6,a7
    cmp.w #1,d6
    bne TryAgain
    move.w #99,d6
    bra TestIfTaken
    TryAgain:
    clr.w d6
    TestIfTaken:
    tst.w d6
    beq Next
    TestIfGivenUp:
    cmp.w #99,d6
    bne HasAnswer
    clr.w d0
    HasAnswer:
    bra Return
    IsSerial:
    move.w d5,-[a7]
    move.w #GEMDOS_CAUXOUT,-[a7]
    CallGem AskGemdos
    addq.w #4,a7
    moveq #1,d0
    Return:
    rts
.endproc
