; retrocore: style=strict
;; TOS 1.00: SHOWING AND PRINTING A FILE
;;
;; What the Desktop of TOS 1.00 shows a file as text with, a page of 22 lines and the line `--MORE--` at a time, and
;; prints it with. The file is read 512 bytes at a time. Tos.EarlyTypeFile.asm has TOS 1.02's routines, and
;; Tos.TypeFile.asm those of the later versions.

;; Shows a file as text on the screen, which has been prepared for a program that doesn't use GEM.
;; In: a7 = the stack, with the return address and the file's path
;; Out: d0 = 1, or 0 when the file can't be opened
;; Uses: d1-d2, a0-a2
.proc ShowFile
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    move.w #1,[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Prints a file.
;; In: a7 = the stack, with the return address and the file's path
;; Out: d0 = 1, or 0 when the file can't be opened
;; Uses: d1-d2, a0-a2
.proc PrintFile
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem TypeFile
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Takes the next character of the file, and reads the next part of the file when it needs to. A part that isn't full
;; gets the byte $FF behind it, so a byte $FF in the file ends it as well.
;; In: a7 = the stack, with the return address, the file's handle, a word, and the address of the buffer
;; Out: d0 = the character, or $FF at the end, a word
;; Uses: d1-d2, a0-a2
.proc ReadFileCharacter
    .enum Frame
        HANDLE = 8
        BUFFER = $A
    .endenum
    ; A5: the buffer. D7: the count.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::BUFFER,a6],a5
    cmpi.w #-1,[CharacterPlace]
    bne TestIfEmpty
    move.w #END_OF_FILE,d0
    bra Return
    TestIfEmpty:
    cmpi.w #FILE_BUFFER_BYTES,[CharacterPlace]
    bne TakeIt
    clr.w [CharacterPlace]
    move.l a5,[a7]
    move.w #512,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem CallFread
    addq.l #4,a7
    move.w d0,d7
    cmp.w #FILE_BUFFER_BYTES,d7
    beq TakeIt
    movea.l a5,a0
    suba.l a1,a1
    movea.w d7,a1
    adda.l a1,a0
    move.b #END_OF_FILE,[a0]
    TakeIt:
    movea.w [CharacterPlace],a0
    move.b [0,a5,a0.w],d0
    ext.w d0
    and.w #$FF,d0
    addq.w #1,[CharacterPlace]
    Return:
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Shows a file as text on the screen, or prints it. While it is printed, each character looks at the keyboard first:
;; Control-C or Q ends it. A fault: whether there is memory for the file isn't looked at.
;; In: a7 = the stack, with the return address, the file's path, and a word: 1 to show it, or 0 to print it
;; Out: d0 = 1, or 0 when the file can't be opened
;; Uses: d1-d2, a0-a2
.proc TypeFile
    .enum Frame
        LOCALS = -8
        TO_PARALLEL_PORT = -8
        SETTINGS = -6
        GOES_ON = -4
        KEY = -2
        PATH = 8
        SHOWS = $C
    .endenum
    ; A5: the buffer. D6: the character. D7: the handle.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    clr.w [a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d7
    tst.w [GemdosFailed]
    beq IsOpen
    CantOpen:
    clr.w d0
    bra.w Return
    IsOpen:
    move.l #FILE_BUFFER_BYTES,[a7]
    CallGem CallMalloc
    movea.l d0,a5
    move.w #FILE_BUFFER_BYTES,[CharacterPlace]
    tst.w [Frame::SHOWS,a6]
    beq PrintIt
    move.l #WrapLines,[a7]
    move.w #GEMDOS_CCONWS,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ShowPages
    addq.l #2,a7
    bra.w CloseIt

    ; Which printer there is.
    PrintIt:
    move.w #-1,[a7]
    move.w #XBIOS_SETPRT,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    move.w d0,[Frame::SETTINGS,a6]
    btst #4,[Frame::SETTINGS + 1,a6]
    beq IsParallel
    clr.w [Frame::TO_PARALLEL_PORT,a6]
    bra TakeFirst
    IsParallel:
    move.w #1,[Frame::TO_PARALLEL_PORT,a6]
    TakeFirst:
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ReadFileCharacter
    addq.l #2,a7
    move.w d0,d6
    move.w #1,[Frame::GOES_ON,a6]
    bra TestCharacter
    NextCharacter:
    move.w #RAW_INPUT,[a7]
    CallGem CallCrawio
    move.w d0,[a7]
    CallGem ToCapital
    move.w d0,[Frame::KEY,a6]
    cmpi.w #3,[Frame::KEY,a6]
    beq Stop
    cmpi.w #'Q',[Frame::KEY,a6]
    bne PrintCharacter
    Stop:
    bra CloseIt
    bra ReadNextCharacter
    PrintCharacter:
    move.w [Frame::TO_PARALLEL_PORT,a6],[a7]
    move.w d6,-[a7]
    CallGem PrintFileCharacter
    addq.l #2,a7
    tst.w d0
    beq CloseIt
    ReadNextCharacter:
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ReadFileCharacter
    addq.l #2,a7
    move.w d0,d6
    TestCharacter:
    cmp.w #END_OF_FILE,d6
    beq AtEnd
    tst.w [Frame::GOES_ON,a6]
    bne NextCharacter
    AtEnd:
    move.w [Frame::TO_PARALLEL_PORT,a6],[a7]
    move.w #$D,-[a7]
    CallGem PrintFileCharacter
    addq.l #2,a7
    move.w [Frame::TO_PARALLEL_PORT,a6],[a7]
    move.w #$A,-[a7]
    CallGem PrintFileCharacter
    addq.l #2,a7
    CloseIt:
    move.w d7,[a7]
    CallGem CallFclose
    move.l a5,[a7]
    CallGem CallMfree
    moveq #1,d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows a file a page at a time, and asks after each one. The space key goes on for a page, Return for a line, and
;; Control-C or Q ends it. At the end of the file any key does.
;; In: a7 = the stack, with the return address, the file's handle, a word, and the address of the buffer
;; Uses: d0-d2, a0-a2
.proc ShowPages
    .enum Frame
        HANDLE = 8
        BUFFER = $A
    .endenum
    ; A5: the buffer. D6: whether it is done. D7: the handle.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    move.w [Frame::HANDLE,a6],d7
    movea.l [Frame::BUFFER,a6],a5
    clr.w d6
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ShowScreenful
    addq.l #2,a7
    NextPage:
    cmpi.w #-1,[CharacterPlace]
    bne Ask
    WaitForKey:
    move.w #RAW_INPUT,[a7]
    CallGem CallCrawio
    tst.w d0
    beq WaitForKey
    moveq #1,d6
    bra TestIfDone
    Ask:
    CallGem AskForMore
    bra ChooseKey
    End:
    moveq #1,d6
    bra TestIfDone
    GoOnForPage:
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ShowScreenful
    addq.l #2,a7
    bra TestIfDone
    GoOnForLine:
    move.l a5,[a7]
    move.w d7,-[a7]
    CallGem ShowLine
    addq.l #2,a7
    bra TestIfDone
    ChooseKey:
    cmp.w #CONTROL_C,d0
    beq End
    cmp.w #RETURN,d0
    beq GoOnForLine
    cmp.w #' ',d0
    beq GoOnForPage
    cmp.w #'Q',d0
    beq End
    TestIfDone:
    tst.w d6
    beq NextPage
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Shows `--MORE--` and waits for a key, and then takes the text away again.
;; Out: d0 = the key, a capital for a letter, a word
;; Uses: d1-d2, a0-a2
.proc AskForMore
    link a6,#-4
    move.l #MoreText,[a7]
    CallGem ShowPlainText
    WaitForKey:
    move.w #RAW_INPUT,[a7]
    CallGem CallCrawio
    move.w d0,[PageKey]
    beq WaitForKey
    move.w [PageKey],[a7]
    CallGem ToCapital
    move.w d0,[PageKey]
    move.w #8,[BackspacesLeft]
    bra TestBacks
    NextBack:
    move.w #BACKSPACE,[a7]
    CallGem CallCrawio
    TestBacks:
    move.w [BackspacesLeft],d0
    subq.w #1,[BackspacesLeft]
    tst.w d0
    bne NextBack
    move.w #27,[a7]
    CallGem CallCrawio
    move.w #'K',[a7]
    CallGem CallCrawio
    move.w [PageKey],d0
    ReturnGem 0
.endproc

;; Shows the next 22 lines of the file, or what is left of it.
;; In: a7 = the stack, with the return address, the file's handle, a word, and the address of the buffer
;; Out: d0 = 1 at the end of the file, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc ShowScreenful
    .enum Frame
        HANDLE = 8
        BUFFER = $A
    .endenum
    link a6,#-4
    move.w #22,[LinesLeft]
    bra TestLines
    NextLine:
    move.l [Frame::BUFFER,a6],[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem ShowLine
    addq.l #2,a7
    tst.w d0
    beq TestLines
    moveq #1,d0
    bra Return
    TestLines:
    move.w [LinesLeft],d0
    subq.w #1,[LinesLeft]
    tst.w d0
    bne NextLine
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Shows the file up to the end of the next line, or up to its own end.
;; In: a7 = the stack, with the return address, the file's handle, a word, and the address of the buffer
;; Out: d0 = 1 at the end of the file, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc ShowLine
    .enum Frame
        HANDLE = 8
        BUFFER = $A
    .endenum
    ; D7: the character.
    link a6,#0
    movem.l d6-d7,-[a7]
    bra NextCharacter
    ShowIt:
    and.w #$7F,d7
    move.w d7,[a7]
    CallGem CallCrawio
    cmp.w #LINE_FEED,d7
    beq TestIfEnd
    NextCharacter:
    move.l [Frame::BUFFER,a6],[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    CallGem ReadFileCharacter
    addq.l #2,a7
    move.w d0,d7
    cmp.w #END_OF_FILE,d7
    bne ShowIt
    TestIfEnd:
    cmp.w #END_OF_FILE,d7
    beq AtEnd
    clr.w d0
    bra Return
    bra Return
    AtEnd:
    CallGem StartNewLine
    move.l #EndOfFileText,[a7]
    CallGem ShowPlainText
    move.w #-1,[CharacterPlace]
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Shows a text on the screen with GEMDOS's `Crawio`.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
.proc ShowPlainText
    .enum Frame
        TEXT = 8
    .endenum
    link a6,#-4
    bra TestText
    NextCharacter:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    CallGem CallCrawio
    addq.l #1,[Frame::TEXT,a6]
    TestText:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne NextCharacter
    ReturnGem 0
.endproc

;; Starts a new line on the screen.
;; Uses: d0-d2, a0-a2
.proc StartNewLine
    link a6,#-4
    move.w #RETURN,[a7]
    CallGem CallCrawio
    move.w #LINE_FEED,[a7]
    CallGem CallCrawio
    ReturnGem 0
.endproc

;; Sends a character to the printer. When it takes none, an alert asks whether to try again.
;; In: a7 = the stack, with the return address, the character, and 1 for the printer at the parallel port or 0 for the
;;   serial one, two words
;; Out: d0 = not 0 when it was sent, and 0 when the user gave up
;; Uses: d1-d2, a0-a2
.proc PrintFileCharacter
    .enum Frame
        LOCALS = -2
        ANSWER = -2
        CHARACTER = 8
        IS_PARALLEL = $A
    .endenum
    ; D6: whether it is parallel. D7: the character.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.w [Frame::CHARACTER,a6],d7
    move.w [Frame::IS_PARALLEL,a6],d6
    tst.w d6
    bne ToParallelPort

    ; The serial port has no answer to look at.
    move.w d7,[a7]
    move.w #GEMDOS_CAUXOUT,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    moveq #1,d0
    bra ReturnAnswer
    ToParallelPort:
    clr.w [Frame::ANSWER,a6]
    bra TestIfSent
    SendIt:
    move.w d7,[a7]
    CallGem CallCprnout
    move.w d0,[Frame::ANSWER,a6]
    tst.w [Frame::ANSWER,a6]
    bne TestIfGivenUp
    move.w #1,[a7]
    clr.w -[a7]
    move.w #$11,-[a7]
    CallGem ShowSystemAlert
    addq.l #4,a7
    move.w d0,[Frame::ANSWER,a6]
    move.w #1,[a7]
    CallGem ShowBusy
    cmpi.w #1,[Frame::ANSWER,a6]
    beq GiveUp
    clr.w [Frame::ANSWER,a6]
    bra TestIfSent
    GiveUp:
    move.w #GAVE_UP,[Frame::ANSWER,a6]
    TestIfSent:
    tst.w [Frame::ANSWER,a6]
    beq SendIt
    TestIfGivenUp:
    cmpi.w #GAVE_UP,[Frame::ANSWER,a6]
    bne Answer
    clr.w [Frame::ANSWER,a6]
    Answer:
    move.w [Frame::ANSWER,a6],d0
    ReturnAnswer:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc
