; retrocore: style=strict
;; TOS: HOW THE DESKTOP SHOWS AND PRINTS TEXT
;;
;; The Desktop's way to show a document that belongs to no program: as text on the screen, page by page, or on the
;; printer.

;; Shows a file as text on the screen, or prints it. To show it, the screen has been prepared for a program that doesn't
;; use GEM. While it is printed, the Desktop's stays.
;; In: a7 = the stack, with the return address, the file's path, and a word: 1 to print it, or 0
;; Uses: d0-d2, a0-a2
.proc TypeFile
    .enum Frame
        LOCALS = -$12
        TEXT = -$12
        KEY_CODE = -$E
        KEY = -$C
        BUFFER = -8
        DEVICE = -4
        COUNT = -2
        PATH = 8
        PRINTS = $C
    .endenum
    ; D7: how many characters have come since the last line's end. D6: the file, or -1. D5: how many bytes were read.
    ; D4: the index of the character, and A5: its address.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]
    clr.w d7
    move.w d7,[Frame::COUNT,a6]
    moveq #-1,d6
    move.l #FILE_BUFFER,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l d0,[Frame::BUFFER,a6]
    bne OpenIt
    .if TOS_VERSION < $106
    tst.w [Frame::PRINTS,a6]
    beq TellNoMemory
    .endif
    clr.l [a7]
    move.l #1 << 16 | DesktopText::OUT_OF_MEMORY,-[a7]
    CallGem ShowDesktopAlert
    addq.l #4,a7
    bra.w GiveBuffer
    .if TOS_VERSION < $106
    bra NoMemory
    TellNoMemory:
    pea [Frame::TEXT,a6]
    move.l #TEXT_RESOURCE << 16 | DesktopText::NO_MEMORY,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l [Frame::TEXT,a6],[a7]
    CallGem ShowPlainText
    move.l #LineEnd,[a7]
    CallGem ShowPlainText
    NoMemory:
    bra.w WaitForEnd
    .endif
    OpenIt:
    clr.w [a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.w d0,d6
    bge IsOpen
    .if TOS_VERSION < $106
    tst.w [Frame::PRINTS,a6]
    beq TellError
    .endif
    move.w #GEM_NO_FILE,[a7]
    CallGem ShowGemdosErrorAndYield
    bra.w GiveBuffer
    .if TOS_VERSION < $106
    bra NoFile
    TellError:
    pea [Frame::TEXT,a6]
    move.l #TEXT_RESOURCE << 16 | DesktopText::CANNOT_OPEN,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l [Frame::TEXT,a6],[a7]
    CallGem ShowPlainText
    move.l [Frame::PATH,a6],[a7]
    CallGem ShowPlainText
    move.l #LineEnd2,[a7]
    CallGem ShowPlainText
    NoFile:
    bra.w WaitForEnd
    .endif
    IsOpen:
    tst.w [Frame::PRINTS,a6]
    beq.w ShowIt

    ; The printer is at the parallel port, device 0 of the BIOS, or at the serial one, device 1.
    move.w #-1,[a7]
    move.w #PRINTER_KIND_CALL,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    and.w #$10,d0
    beq IsParallel
    moveq #1,d0
    bra SetPrinter
    IsParallel:
    clr.w d0
    SetPrinter:
    move.w d0,[Frame::DEVICE,a6]
    clr.w d7
    bra.w ReadToPrint
    PrintBlock:
    movea.l [Frame::BUFFER,a6],a5
    clr.w d4
    bra.w TestIfPrinted

    ; The column isn't used when the file is printed.
    PrintCharacter:
    move.b [a5],d0
    ext.w d0
    bra Choose
    IsReturn:
    clr.w d7
    bra SendIt
    IsBackspace:
    subq.w #1,d7
    bra SendIt
    IsOther:
    cmpi.b #' ',[a5]
    bcs OtherDone
    addq.w #1,d7
    OtherDone:
    bra SendIt
    Choose:
    cmp.w #8,d0
    beq IsBackspace
    cmp.w #13,d0
    beq IsReturn
    bra IsOther
    SendIt:
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios
    addq.l #4,a7
    tst.l d0
    bne WasSent
    move.w #2,[a7]
    clr.l -[a7]
    move.w [PrintAlert],-[a7]
    CallGem ShowSystemAlert
    addq.l #6,a7
    cmp.w #2,d0
    beq SendIt
    bra.w CloseIt

    ; At every 16th character a key can end it: Control-C, Q or Undo.
    WasSent:
    addq.w #1,[Frame::COUNT,a6]
    move.w [Frame::COUNT,a6],d0
    cmp.w #16,d0
    blt NextToPrint
    clr.w [Frame::COUNT,a6]
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    tst.l d0
    beq NextToPrint
    move.w #2,[a7]
    move.w #BIOS_INPUT,-[a7]
    CallGem AskBios
    addq.l #2,a7
    move.l d0,[Frame::KEY,a6]
    move.w d0,[Frame::KEY_CODE,a6]
    cmpi.w #CTRL_C,[Frame::KEY_CODE,a6]
    beq.w CloseIt
    cmpi.w #'q',[Frame::KEY_CODE,a6]
    beq.w CloseIt
    cmpi.w #'Q',[Frame::KEY_CODE,a6]
    beq.w CloseIt
    move.l [Frame::KEY,a6],d0
    and.l #$FF0000,d0
    cmp.l #UNDO_KEY,d0
    beq.w CloseIt
    NextToPrint:
    addq.w #1,d4
    addq.l #1,a5
    TestIfPrinted:
    move.w d4,d0
    ext.l d0
    cmp.l d0,d5
    bgt.w PrintCharacter
    ReadToPrint:
    move.l [Frame::BUFFER,a6],[a7]
    move.l #FILE_BUFFER,-[a7]
    move.w d6,-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,d5
    bgt.w PrintBlock
    bra.w CloseIt
    ShowIt:
    bra.w ReadToShow
    ShowBlock:
    movea.l [Frame::BUFFER,a6],a5
    clr.w d4
    bra.w TestIfShown
    ShowCharacter:
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    CallGem AskBios
    addq.l #4,a7
    addq.w #1,d7
    cmpi.b #$A,[a5]
    bne TestColumn
    clr.w d7
    addq.w #1,[Frame::COUNT,a6]
    cmpi.w #PAGE_LINES,[Frame::COUNT,a6]
    blt LineDone
    pea [Frame::TEXT,a6]
    move.l #TEXT_RESOURCE << 16 | DesktopText::MORE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l #LineStart,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    pea [Frame::COUNT,a6]
    move.w #1,-[a7]
    CallNear AskForMore
    addq.l #6,a7
    tst.w d0
    bne.w CloseIt
    move.l #ClearLine,[a7]
    CallNear ShowPlainText
    LineDone:
    bra NextToShow

    ; From the 16th character of a line on, the keys are looked at for each one.
    TestColumn:
    cmp.w #16,d7
    blt NextToShow
    pea [Frame::COUNT,a6]
    clr.w -[a7]
    CallNear AskForMore
    addq.l #6,a7
    tst.w d0
    BranchOver bne, CloseIt
    NextToShow:
    addq.w #1,d4
    addq.l #1,a5
    TestIfShown:
    move.w d4,d0
    ext.l d0
    cmp.l d0,d5
    BranchOver bgt, ShowCharacter
    ReadToShow:
    move.l [Frame::BUFFER,a6],[a7]
    move.l #FILE_BUFFER,-[a7]
    move.w d6,-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,d5
    bgt.w ShowBlock
    tst.l d5
    bge AtEnd
    pea [Frame::TEXT,a6]
    move.l #TEXT_RESOURCE << 16 | DesktopText::READ_ERROR,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l #LineEnd3,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    bra WaitForEnd
    AtEnd:
    pea [Frame::TEXT,a6]
    move.l #TEXT_RESOURCE << 16 | DesktopText::END_OF_FILE,-[a7]
    CallGem FindResourceAndYield
    addq.l #8,a7
    move.l #LineEnd4,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    WaitForEnd:
    pea [Frame::COUNT,a6]
    move.w #1,-[a7]
    CallNear AskForMore
    addq.l #6,a7
    CloseIt:
    tst.w d6
    blt GiveBuffer
    move.w d6,[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    GiveBuffer:
    tst.l [Frame::BUFFER,a6]
    beq Return
    move.l [Frame::BUFFER,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    Return:
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

.if TOS_VERSION >= $106
;; Asks for a key while a file is shown. The mouse's left button counts as the space key, and its right one as
;; Control-C.
;; Out: d0 = the key, as the BIOS gives it, or 0 without one; zero = set without one
;; Uses: d1-d2, a0-a2
.proc AskForKey
    link a6,#-4
    btst #LEFT_PRESSED_BIT,[ButtonsNow + 1]
    beq TestRight
    moveq #' ',d0
    bra Return
    TestRight:
    btst #RIGHT_PRESSED_BIT,[ButtonsNow + 1]
    beq AskKeyboard
    moveq #CTRL_C,d0
    bra Return
    AskKeyboard:
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    tst.l d0
    beq NoKey
    move.w #2,[a7]
    move.w #BIOS_INPUT,-[a7]
    CallGem AskBios
    addq.l #2,a7
    bra Return
    NoKey:
    clr.l d0
    Return:
    unlk a6
    rts
.endproc
.endif

;; Looks for a key while a file is shown, or waits for one.
;;
;; The space key goes on for a page, Return for a line, and D or Control-D for half a page. Q, Control-C and Undo end
;; it. Control-S stops until one of these keys or Control-Q comes.
;; In: a7 = the stack, with the return address, a word, 1 to wait for a key or 0 to go on without one, and the address
;;   of the count of the lines on the page
;; Out: d0 = 1 to end, or 0 to go on
;; Uses: d1-d2, a0-a2
.proc AskForMore
    .enum Frame
        LOCALS = -$A
        IS_PAUSED = -6
        KEY = -4
        WAITS = 8
        COUNT_ADDRESS = $A
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::IS_PAUSED,a6]
    bra.w TestIfWaiting
    TakeKey:
    .if TOS_VERSION >= $106
    move.l [Frame::KEY,a6],d0
    .else
    move.w #2,[a7]
    move.w #BIOS_INPUT,-[a7]
    CallGem AskBios
    addq.l #2,a7
    move.l d0,[Frame::KEY,a6]
    .endif
    and.w #$FF,d0
    bra Choose
    HalfPage:
    movea.l [Frame::COUNT_ADDRESS,a6],a0
    move.w #PAGE_LINES / 2,[a0]
    clr.w d0
    bra.w Return
    WholePage:
    movea.l [Frame::COUNT_ADDRESS,a6],a0
    clr.w [a0]
    clr.w d0
    bra.w Return
    OneLine:
    movea.l [Frame::COUNT_ADDRESS,a6],a0
    move.w #PAGE_LINES - 1,[a0]
    clr.w d0
    bra Return
    Pause:
    move.w #1,[Frame::IS_PAUSED,a6]
    bra TestIfWaiting
    Resume:
    clr.w [Frame::IS_PAUSED,a6]
    bra TestIfWaiting
    Stop:
    moveq #1,d0
    bra Return
    TestUndo:
    move.l [Frame::KEY,a6],d0
    and.l #$FF0000,d0
    cmp.l #UNDO_KEY,d0
    bne NotUndo
    moveq #1,d0
    bra Return
    NotUndo:
    bra TestIfWaiting
    Choose:
    ext.l d0
    movea.l #ViewerKeys,a0
    moveq #$A,d1
    NextKey:
    cmp.l [a0]+,d0
    dbeq d1,NextKey
    movea.l [$28,a0],a0
    jmp [a0]
    TestIfWaiting:
    .if TOS_VERSION >= $106
    ; A turn without a key goes on in <TakeKey> too, with 0, the last of <ViewerKeys>, whose
    ; routine finds that it isn't Undo and asks again.
    bsr.w AskForKey
    move.l d0,[Frame::KEY,a6]
    bne TakeKey
    tst.w [Frame::WAITS,a6]
    bne TakeKey
    .else
    tst.w [Frame::WAITS,a6]
    bne.w TakeKey
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    tst.l d0
    bne.w TakeKey
    .endif
    tst.w [Frame::IS_PAUSED,a6]
    bne.w TakeKey
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Shows a text on the screen with the BIOS.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
.proc ShowPlainText
    .enum Frame
        TEXT = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    bra TestIfDone
    NextCharacter:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    move.l #SHOW_ON_CONSOLE,-[a7]
    CallGem AskBios
    addq.l #4,a7
    TestIfDone:
    tst.b [a5]
    bne NextCharacter
    ReturnGem SAVED_A5
.endproc
