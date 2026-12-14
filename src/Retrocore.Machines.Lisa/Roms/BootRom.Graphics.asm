; retrocore: style=strict
;; LISA BOOT ROM: THE GRAPHICS
;;
;; The ROM's drawing, $FE30D6-$FE37B9, after BootRom.Monitor.asm: the desktop, boxes, alerts, windows, buttons and
;; menus, icons and text, from the font and the icons in BootRom.Code.asm.

;; Clears the screen's first 363 lines and draws the desktop.
.proc ShowDesktop
    clr.l d2
    bsr FillScreenTop
    ; Falls into DrawDesktop.
.endproc

;; Draws the desktop: a black line under the menu bar, line 16, and gray from line 17 to the screen's end.
.proc DrawDesktop
    moveq #$5A,d0
    moveq #-$01,d2
    movea.w #$05A0,a1
    moveq #$01,d1
    bsr FillBox
    movea.w #$05FA,a6
    movea.w #$7FF8,a5
    ; Falls into FillGray.
.endproc

;; Fills lines with gray, alternate pixels set, each line the other way round from the one above.
;; In: d0 = 90, a line's bytes, which is also the step to the next line; a5 = the offset, from <ScreenBase>, to stop
;;     at; a6 = the first line's offset from <ScreenBase>
.proc FillGray
    move.l #$AAAA5555,d2
    Line:
    swap d2
    moveq #$01,d1
    movea.l a6,a1
    bsr.w FillBox
    adda.w d0,a6
    cmpa.w a5,a6
    blt Line
    rts

    ; Never reached.
    moveq #-$01,d2
.endproc

;; Fills the screen's first 363 lines with a word.
;; In: d2 = the word
.proc FillScreenTop
    move.w #$016B,d1
    moveq #$5A,d0
    suba.l a1,a1
    bsr FillBox
    rts
.endproc

;; Clears the menu bar, the screen's first 16 lines.
;; Keeps: d0-d2, a1
.proc ClearMenuBar
    movem.l d0-d2/a1,-[a7]
    moveq #$5A,d0
    moveq #$10,d1
    moveq #$00,d2
    suba.l a1,a1
    bsr FillBox
    movem.l [a7]+,d0-d2/a1
    rts
.endproc

;; Fills a box with a word, as <DrawBox> does.
.proc FillBox
    lea [DrawBox::Store,pc],a4
    bra DrawBox
.endproc

;; Inverts a box with a word, as <DrawBox> does.
.proc InvertBox
    lea [DrawBox::Invert,pc],a4
    ; Falls into DrawBox.
.endproc

;; Stores or exclusive-ors a word into each word of a box, the routine at A4 doing it; at AtAddress, A1 is the box's
;; address instead of its offset.
;; In: d0 = the box's width in bytes, even; d1 = its height in lines; d2 = the word; a1 = its top left's offset from
;;     <ScreenBase>; a4 = Store or Invert
;; Out: a1 = the address of the line below the box, at its left; d1 = 0; d3 = 90 less the width
;; Keeps: d0, d2, a2
.proc DrawBox
    adda.l [ScreenBase].w,a1
    AtAddress:
    move.l a2,-[a7]
    clr.l d3
    move.w d0,d3
    neg.l d3
    addi.l #$0000005A,d3
    movea.l a1,a2
    adda.l d0,a2
    Word:
    jmp [a4]
    Store:
    move.w d2,[a1]+
    bra Next
    Invert:
    eor.w d2,[a1]+
    Next:
    cmpa.l a1,a2
    beq LineDone
    bra Word
    LineDone:
    adda.l d3,a1
    adda.w #$005A,a2
    subq.w #1,d1
    bne Word
    movea.l [a7]+,a2
    rts
.endproc

;; Draws the alert box, setting the place for its text.
;; Out: d5 = 89, the text's line; d6 = 12, its column
.proc StartAlert
    moveq #$59,d5
    moveq #$0C,d6
    ; Falls into DrawAlertBox.
.endproc

;; Draws the alert box: 78 bytes wide and 164 lines high, at line 49, column 6, with a shadow.
;; Keeps: d0-d1, a1
.proc DrawAlertBox
    movem.l d0-d1/a1,-[a7]
    moveq #$4E,d0
    move.l #$000000A4,d1
    movea.w #$1140,a1
    bsr DrawShadowBox
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Draws the testing alert box, 70 bytes wide and 84 lines high at line 49, column 10, with "testing..." in the
;; keyboard's language and the processor board's, the I/O board's, the memory's and the I/O slots' icons.
;; Keeps: d0-d1, a1
.proc ShowTestingAlert
    movem.l d0-d1/a1,-[a7]
    moveq #$46,d0
    moveq #$54,d1
    movea.w #$1144,a1
    bsr DrawShadowBox
    moveq #$40,d5
    moveq #$0E,d6
    lea [TestingText,pc],a3
    moveq #-$01,d1
    bsr.w ShowLocalized
    bsr.w ShowProcessorIcon
    bsr.w ShowIoBoardIcon
    bsr.w ShowMemoryIcon
    bsr.w ShowSlotsIcon
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Draws the dialog box: 66 bytes wide and 20 lines high, at line 20, column 22, with a shadow.
;; Keeps: d0-d1, a1
.proc DrawDialogBox
    movem.l d0-d1/a1,-[a7]
    moveq #$42,d0
    moveq #$14,d1
    movea.w #$071E,a1
    bsr DrawShadowBox
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Draws a window: a box with a shadow, a black line 16 lines down under its title bar, and its title.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>;
;;     a3 = its title
;; Keeps: d0-d1, a1
.proc DrawWindow
    movem.l d0-d1/a1,-[a7]
    bsr DrawShadowBox
    move.l a1,-[a7]
    adda.w #$05A0,a1
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w FillBox
    movea.l [a7]+,a1
    bsr.w ShowTitle
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Clears a box and draws its outline, one pixel wide, with a shadow along its right and below it.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d4, a1-a4
.proc DrawShadowBox
    movem.l d0-d4/a1-a4,-[a7]
    movem.l d0-d1/a1,-[a7]
    clr.l d2
    bsr.w FillBox
    suba.l d3,a1
    suba.l d0,a1
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w DrawBox::AtAddress
    addq.w #2,a1
    moveq #$01,d1
    subq.w #2,d0
    bsr.w DrawBox::AtAddress
    movem.l [a7]+,d0-d1/a1
    movem.l d1/a1,-[a7]
    moveq #$01,d1
    bsr.w FillBox
    movem.l [a7]+,d4/a2
    moveq #$01,d2
    subq.w #2,d4
    subq.w #2,d0
    adda.l d0,a1
    move.l d4,d1
    clr.l d0
    bsr FillColumnWords
    move.w #$00B6,d0
    moveq #$07,d2
    move.l d4,d1
    bsr SetColumnBits
    move.w #$0110,d0
    moveq #$06,d2
    move.l d4,d1
    subq.w #1,d1
    bsr SetColumnBits
    movea.l a2,a1
    adda.l [ScreenBase].w,a1
    moveq #$5A,d0
    adda.l d0,a1
    move.w #$8000,d2
    move.l d4,d1
    clr.l d0
    bsr FillColumnWords
    movem.l [a7]+,d0-d4/a1-a4
    rts
.endproc

;; Stores a word into a column of lines.
;; In: d0 = the first word's offset from A1; d1 = the lines, at least 1; d2 = the word; a1 = an address
;; Out: d0 = the last word's offset from A1; d1 = 0
.proc FillColumnWords
    move.w d2,[$00,a1,d0.w]
    subq.w #1,d1
    beq Done
    addi.w #$005A,d0
    bra FillColumnWords
    Done:
    rts
.endproc

;; Sets a bit in a column of lines.
;; In: d0 = the first byte's offset from A1; d1 = the lines, at least 1; d2 = the bit, 7 the leftmost pixel;
;;     a1 = an address
;; Out: d0 = the last byte's offset from A1; d1 = 0
.proc SetColumnBits
    bset d2,[$00,a1,d0.w]
    subq.w #1,d1
    beq Done
    addi.w #$005A,d0
    bra SetColumnBits
    Done:
    rts
.endproc

;; Draws an alert's button, 80 by 28 pixels, with Apple and the key's character in its middle and its label at A2,
;; and adds it to <MenuItems>, its ID the key's code.
;; In: d0 = the key's code; d1 = nonzero to follow the label with an ellipsis; a1 = the button's top left's offset
;;     from <ScreenBase>; a2 = the label's; a3 = the label, in the languages <ShowLocalized> takes
;; Keeps: d1
.proc AddButton
    movem.l d1/a2,-[a7]
    lea [MenuItems].w,a2
    move.w [a2],d2
    mulu #$0005,d2
    add.w d2,d2
    addq.w #1,[a2]+
    move.w d0,[$00,a2,d2.w]
    bsr.w KeyCharacter
    move.w d0,d4
    bsr.w PlaceOf
    mulu #$0008,d6
    move.w d6,[$02,a2,d2.w]
    move.w d5,[$04,a2,d2.w]
    moveq #$0A,d0
    moveq #$1C,d1
    bsr DrawButton
    move.l a1,-[a7]
    movea.w [ButtonCorner].w,a1
    bsr.w PlaceOf
    mulu #$0008,d6
    move.w d6,[$06,a2,d2.w]
    move.w d5,[$08,a2,d2.w]
    movea.l [a7]+,a1
    movem.l d0-d4/a1-a3,-[a7]
    lsr.l #1,d0
    bsr.w PlaceOf
    add.l d0,d6
    lsr.l #1,d1
    subq.l #4,d1
    add.l d1,d5
    subq.w #1,d6
    clr.w d0
    bsr.w ShowCharacter
    move.l d4,d0
    bsr.w ShowCharacter
    movem.l [a7]+,d0-d4/a1-a3
    movem.l [a7]+,d1/a2
    movea.l a2,a1
    bsr.w PlaceOf
    bsr.w ShowLocalized
    rts
.endproc

;; Draws a button's outline, its right side in the byte after it, and sets <ButtonCorner>.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d4, a1-a3
.proc DrawButton
    movem.l d0-d4/a1-a3,-[a7]
    moveq #-$01,d2
    moveq #$01,d1
    bsr.w FillBox
    suba.l d3,a1
    move.l [$0004,a7],d1
    clr.l d0
    moveq #$07,d2
    bsr.w SetColumnBits
    movea.l [$0014,a7],a1
    adda.l [ScreenBase].w,a1
    move.l [$0004,a7],d1
    clr.l d0
    moveq #$07,d2
    bsr.w SetColumnBits
    adda.l d0,a1
    move.l [a7],d0
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w DrawBox::AtAddress
    suba.l d3,a1
    suba.l [ScreenBase].w,a1
    move.w a1,[ButtonCorner].w
    movem.l [a7]+,d0-d4/a1-a3
    rts
.endproc

;; Draws a menu's left and right sides, the outer pixels of its first and last bytes.
;; In: d0 = its width in bytes; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d1, a1
.proc DrawMenuSides
    movem.l d0-d1/a1,-[a7]
    adda.l [ScreenBase].w,a1
    moveq #$07,d2
    clr.l d0
    jsr [SetColumnBits,pc]
    move.l [a7],d0
    move.l [$0004,a7],d1
    adda.l d0,a1
    subq.w #1,a1
    clr.l d0
    clr.l d2
    jsr [SetColumnBits,pc]
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Draws a menu's items' texts, 11 lines apart, and adds the items to <MenuItems>, each with its bottom 11 lines below
;; its top; the entries are written from the list's first, so the list should be empty.
;; In: d0 = the items' width in bytes; d4 = how many; a1 = the first item's top left's offset from <ScreenBase>;
;;     a2 = its text's; a3 = the texts, each ending in a zero; a4 = the items' IDs, a byte each
;; Out: a3, a4 = after them
;; Keeps: d0-d3, a0
.proc AddMenuItems
    movem.l d0-d3/a0,-[a7]
    mulu #$0008,d0
    lea [MenuItems].w,a0
    move.w [a0]+,d1
    clr.l d2
    move.l #$000003DE,d3
    Item:
    addq.w #1,d1
    move.b [a4]+,d2
    move.w d2,[a0]+
    bsr PlaceOf
    mulu #$0008,d6
    move.w d6,[a0]+
    move.w d5,[a0]+
    add.w d0,d6
    move.w d6,[a0]+
    addi.w #$000B,d5
    move.w d5,[a0]+
    move.l a1,-[a7]
    movea.l a2,a1
    bsr PlaceOf
    bsr.w ShowText
    movea.l [a7]+,a1
    adda.l d3,a1
    adda.l d3,a2
    subq.w #1,d4
    bne Item
    move.w d1,[MenuItems].w
    movem.l [a7]+,d0-d3/a0
    rts
.endproc

;; Draws a window's title, centered four lines down, and inverts the title bar around it, 15 lines high.
;; In: d0 = the window's width in bytes; a1 = its top left's offset from <ScreenBase>; a3 = the title
;; Keeps: d0-d6, a0-a6
.proc ShowTitle
    movem.l d0-d6/a0-a6,-[a7]
    bsr TextLength
    lsr.l #1,d0
    lsr.l #1,d2
    sub.l d2,d0
    bsr PlaceOf
    addq.w #4,d5
    add.l d0,d6
    movem.l d5-d6,-[a7]
    bsr.w ShowText
    movem.l [a7]+,d5-d6
    subq.w #4,d5
    subq.w #2,d6
    andi.w #$FFFE,d6
    suba.l a6,a6
    bsr.w ScreenAddress::From
    movea.l a6,a1
    movea.l [$0028,a7],a3
    bsr.w TextLength
    addq.w #1,d2
    andi.w #$FFFE,d2
    move.l d2,d0
    addq.w #4,d0
    moveq #$0F,d1
    moveq #-$01,d2
    bsr.w InvertBox
    movem.l [a7]+,d0-d6/a0-a6
    rts
.endproc

;; Finds the line and the column of an offset from <ScreenBase>.
;; In: a1 = the offset
;; Out: d5 = the line; d6 = the column, in bytes
;; Keeps: d2
.proc PlaceOf
    move.l d2,-[a7]
    move.l a1,d2
    divu #$005A,d2
    move.w d2,d5
    swap d2
    move.w d2,d6
    move.l [a7]+,d2
    rts
.endproc

;; Measures a text.
;; In: a3 = the text, ending in a zero
;; Out: d2, a2 = its length plus 1
.proc TextLength
    movea.l a3,a2
    Character:
    move.b [a2]+,d2
    bne Character
    suba.l a3,a2
    move.l a2,d2
    rts
.endproc

;; Draws an uncompressed icon: 32 lines of 6 bytes.
;; In: a2 = the icon; a6 = the address of its top left
;; Out: a2 = after the icon; d6 = 1 more
.proc DrawIcon
    moveq #$05,d0
    moveq #$1F,d1
    bsr DrawBitmap
    rts
.endproc

;; Draws a bitmap, rows of bytes.
;; In: d0 = the bytes in a row, less 1; d1 = the rows, less 1; a2 = the bitmap; a6 = the address of its top left
;; Out: a2 = after the bitmap; d1 = -1; d6 = 1 more, the next character's column
;; Keeps: d0, d2-d4, a6
.proc DrawBitmap
    movem.l d2-d4/a6,-[a7]
    moveq #$5A,d3
    Row:
    clr.l d4
    move.w d0,d2
    bra Byte
    NextByte:
    addq.w #1,d4
    Byte:
    move.b [a2]+,[$00,a6,d4.w]
    dbf d2,NextByte
    adda.l d3,a6
    dbf d1,Row
    addq.w #1,d6
    movem.l [a7]+,d2-d4/a6
    rts
.endproc

;; Draws the alert box with an icon, crossed out from a line above the icon's top, and a number on it.
;; In: d1 = the number, 1, 2 or 3; a2 = the icon, its top bit set if uncompressed
.proc ShowNumberedIcon
    bsr.w ShowAlertIcon
    movea.w #$287E,a5
    bsr ShowIconNumber
    adda.l [ScreenBase].w,a5
    bsr.w CrossIcon
    rts
.endproc

;; Draws a small number on an icon, at a place that depends on the icon; on a Lisa 2 (<SystemType>), only on the
;; slot card's and the memory board's.
;; In: d1 = the number, 1, 2 or any other for 3; a2 = the icon; a5 = the offset from <ScreenBase> the number's place
;;     is measured from: the alert's callers pass the line above the icon's top left, the boot menu its top left
;; Keeps: d0
.proc ShowIconNumber
    move.l d0,-[a7]
    movea.l a5,a1
    bsr PlaceOf
    lea [SlotCardImage,pc],a3
    cmpa.l a2,a3
    bne NotSlotCard
    addi.w #$0016,d5
    addq.w #3,d6
    bra Place
    NotSlotCard:
    lea [MemoryBoardImage,pc],a3
    cmpa.l a2,a3
    bne NotMemory
    addi.w #$0010,d5
    addq.w #4,d6
    bra Place
    NotMemory:
    tst.b [SystemType].w
    bne Done
    lea [DisketteImage,pc],a3
    cmpa.l a2,a3
    bne NotDiskette
    addi.w #$0012,d5
    addq.w #4,d6
    bra Place
    NotDiskette:
    lea [FloppyImage,pc],a3
    cmpa.l a2,a3
    bne Other
    addq.w #6,d5
    addq.w #3,d6
    bra Place
    Other:
    subq.w #5,d5
    addq.w #4,d6
    Place:
    bsr.w ScreenAddress
    subq.w #1,d1
    bne NotOne
    lea [SmallOne,pc],a2
    bra Number
    NotOne:
    subq.w #1,d1
    bne Three
    lea [SmallTwo,pc],a2
    bra Number
    Three:
    lea [SmallThree,pc],a2
    Number:
    moveq #$00,d0
    moveq #$04,d1
    bsr.w DrawBitmap
    Done:
    move.l [a7]+,d0
    rts
.endproc

;; Draws the alert box with a compressed icon, crossed out.
;; In: a2 = the icon
.proc ShowCrossedIcon
    bsr.w DrawAlertBox
    moveq #$73,d5
    moveq #$10,d6
    bsr.w ScreenAddress
    movea.l a6,a5
    bsr.w DecompressIcon
    ; Falls into CrossIcon.
.endproc

;; Crosses out an icon, drawing <CheckMarkImage> and <CrossImage> over it.
;; In: a5 = the address of its top left
.proc CrossIcon
    lea [CheckMarkImage,pc],a2
    bsr OverlayIcon
    lea [CrossImage,pc],a2
    bsr OverlayIcon
    rts
.endproc

;; Draws a compressed icon over another: decompresses it to the 6 bytes to the right, ors it in and clears them.
;; In: a2 = the icon to draw; a5 = the address of the other's top left
;; Keeps: d0-d3, a2, a5-a6
.proc OverlayIcon
    movem.l d0-d3/a5-a6,-[a7]
    movea.l a5,a6
    addq.w #6,a6
    movem.l a5-a6,-[a7]
    bsr.w DecompressIcon
    movem.l [a7]+,a5-a6
    moveq #$54,d3
    moveq #$1F,d2
    Line:
    moveq #$02,d1
    Word:
    move.w [a6],d0
    or.w d0,[a5]+
    clr.w [a6]+
    dbf d1,Word
    adda.l d3,a5
    adda.l d3,a6
    dbf d2,Line
    movem.l [a7]+,d0-d3/a5-a6
    rts
.endproc

;; Draws the alert box with an icon, at line 116, column 16.
;; In: a2 = the icon, its top bit set if uncompressed
;; Out: a6 = the address of its top left, or of its last line for a compressed icon
;; Keeps: d0-d1, a2
.proc ShowAlertIcon
    movem.l d0-d1/a2,-[a7]
    bsr.w DrawAlertBox
    moveq #$73,d5
    moveq #$10,d6
    bsr.w ScreenAddress
    move.l a2,d1
    bpl Compressed
    bclr #$1F,d1
    movea.l d1,a2
    bsr.w DrawIcon
    bra Done
    Compressed:
    bsr.w DecompressIcon
    Done:
    movem.l [a7]+,d0-d1/a2
    rts
.endproc

;; Draws the alert box with a compressed icon and <QuestionMarkImage> to its right.
;; In: a2 = the icon
;; Out: a5 = the address of the icon's top left
.proc ShowQuestionedIcon
    bsr.w DrawAlertBox
    moveq #$73,d5
    moveq #$10,d6
    bsr.w ScreenAddress
    movea.l a6,a5
    bsr DecompressIcon
    lea [QuestionMarkImage,pc],a2
    movea.l a5,a6
    adda.w #$0006,a6
    bsr DecompressIcon
    rts
.endproc

;; Inverts an icon's place, 6 bytes wide and 32 lines high.
;; In: a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d2
.proc InvertIcon
    movem.l d0-d2,-[a7]
    moveq #$06,d0
    moveq #$20,d1
    moveq #-$01,d2
    bsr.w InvertBox
    movem.l [a7]+,d0-d2
    rts
.endproc

;; Draws the test screen's processor board icon.
.proc ShowProcessorIcon
    lea [ProcessorBoardImage,pc],a2
    movea.w #PROCESSOR_ICON,a6
    bra ShowTestIcon
.endproc

;; Draws the test screen's memory icon.
.proc ShowMemoryIcon
    lea [MemoryBoardImage,pc],a2
    movea.w #MEMORY_ICON,a6
    bra ShowTestIcon
.endproc

;; Draws the test screen's I/O board icon.
.proc ShowIoBoardIcon
    lea [IoBoardImage,pc],a2
    movea.w #IO_BOARD_ICON,a6
    bra ShowTestIcon
.endproc

;; Draws the test screen's I/O slots icon.
.proc ShowSlotsIcon
    lea [SlotCardImage,pc],a2
    movea.w #SLOTS_ICON,a6
    ; Falls into ShowTestIcon.
.endproc

;; Draws a compressed icon.
;; In: a2 = the icon; a6 = its top left's offset from <ScreenBase>
.proc ShowTestIcon
    adda.l [ScreenBase].w,a6
    bsr DecompressIcon
    rts
.endproc

;; Draws the test screen's processor board icon with a check mark, the test passed.
.proc CheckProcessorIcon
    bsr ShowProcessorIcon
    movea.w #PROCESSOR_ICON,a5
    bra CheckTestIcon
.endproc

;; Draws the test screen's memory icon with a check mark, the test passed.
.proc CheckMemoryIcon
    bsr ShowMemoryIcon
    movea.w #MEMORY_ICON,a5
    bra CheckTestIcon
.endproc

;; Draws the test screen's I/O board icon with a check mark, the test passed.
.proc CheckIoBoardIcon
    bsr ShowIoBoardIcon
    movea.w #IO_BOARD_ICON,a5
    bra CheckTestIcon
.endproc

;; Draws the test screen's I/O slots icon with a check mark, the test passed.
.proc CheckSlotsIcon
    bsr ShowSlotsIcon
    movea.w #SLOTS_ICON,a5
    ; Falls into CheckTestIcon.
.endproc

;; Draws <CheckMarkImage> over an icon.
;; In: a5 = the icon's top left's offset from <ScreenBase>
.proc CheckTestIcon
    lea [CheckMarkImage,pc],a2
    adda.l [ScreenBase].w,a5
    bsr.w OverlayIcon
    rts
.endproc

;; Draws a compressed icon, 32 lines of 6 bytes: 24 flag bytes, each followed by the bytes its clear bits take. Each
;; flag byte gives 8 of the icon's bytes, the lowest bit first: a set bit is a zero byte, a clear one the next unused
;; byte after its flag byte; then each line is exclusive-ored with the one above.
;; In: a2 = the icon; a6 = the address of its top left
;; Out: a6 = the address of its last line
;; Keeps: d0-d2, a0, a2
.proc DecompressIcon
    movem.l d0-d2/a0/a2,-[a7]
    movea.l a6,a0
    moveq #$17,d1
    moveq #$05,d2
    Flags:
    move.w #$0100,d0
    move.b [a2]+,d0
    Bit:
    lsr.w #1,d0
    beq FlagsDone
    bcc Copy
    clr.b [a6]+
    bra Next
    Copy:
    move.b [a2]+,[a6]+
    Next:
    dbf d2,Bit
    adda.w #$0054,a6
    moveq #$05,d2
    bra Bit
    FlagsDone:
    dbf d1,Flags
    movea.l a0,a6
    movea.l a6,a2
    adda.w #$005A,a2
    move.w #$001E,d1
    Line:
    move.l [a6]+,d0
    eor.l d0,[a2]+
    move.w [a6]+,d0
    eor.w d0,[a2]+
    adda.w #$0054,a2
    adda.w #$0054,a6
    dbf d1,Line
    movem.l [a7]+,d0-d2/a0/a2
    rts
.endproc

;; Draws a text in the keyboard's language (<KeyboardId>): the text's English, French and German, one after another,
;; English for no keyboard ID and, the ID's low 6 bits, for $00-$0F, $2F and $30-$3F other than $3D; French for $2D
;; and $27; German for $2E and $26; all three for the rest, on three lines from the line above, or on one with slashes
;; between in a menu (<RomFlags> bit 7). <OptionsText> is always in English.
;; In: d1 = nonzero to follow the text with an ellipsis, each of the three on three lines but only the last in a menu;
;;     d5 = the line; d6 = the column; a3 = the text
;; Keeps: d0, d2
.proc ShowLocalized
    movem.l d0/d2,-[a7]
    lea [OptionsText,pc],a2
    cmpa.l a2,a3
    beq Show
    movea.l a3,a2
    move.b [KeyboardId].w,d0
    beq Show
    andi.b #$3F,d0
    move.b d0,d2
    andi.b #$F0,d2
    beq Show
    cmpi.b #$30,d2
    bne NotThirty
    cmpi.b #$3D,d0
    beq AllThree
    bra Show
    NotThirty:
    cmpi.b #$20,d2
    bne AllThree
    cmpi.b #$2F,d0
    beq Show
    cmpi.b #$2E,d0
    beq German
    cmpi.b #$26,d0
    beq German
    cmpi.b #$2D,d0
    beq French
    cmpi.b #$27,d0
    beq French
    AllThree:
    btst #$07,[RomFlags].w
    bne Slashes
    subi.w #$000A,d5
    bsr ShowTextEllipsis
    addi.w #$000A,d5
    bsr ShowTextEllipsis
    addi.w #$000A,d5
    bra Show
    Slashes:
    bsr ShowTextSlash
    bsr ShowTextSlash
    bra Show
    German:
    tst.b [a3]+
    bne German
    French:
    tst.b [a3]+
    bne French
    movea.l a3,a2
    Show:
    bsr ShowTextEllipsis
    movem.l [a7]+,d0/d2
    rts
.endproc

;; Draws a text, with an ellipsis after it if D1 isn't 0.
;; In: d1 = nonzero for the ellipsis; d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: a3 = after the text
;; Keeps: d5-d6
.proc ShowTextEllipsis
    movem.l d5-d6,-[a7]
    bsr ShowText
    move.l a3,-[a7]
    tst.w d1
    beq Done
    lea [Ellipsis,pc],a3
    bsr ShowText
    Done:
    movea.l [a7]+,a3
    movem.l [a7]+,d5-d6
    rts
.endproc

;; Draws a text and a slash after it.
;; In: d5 = the line; d6 = the column; a3 = the text, ending in a zero
.proc ShowTextSlash
    bsr ShowText
    moveq #$2F,d0
    bsr ShowCharacter
    rts
.endproc

;; Draws a message to the right of the alert's icon, at line 126, column 24. A carriage return goes to column 126, as
;; the column is set from D5, the line, not D6.
;; In: a3 = the message, ending in a zero
;; Keeps: d4-d6
.proc ShowMessage
    movem.l d4-d6,-[a7]
    move.w #$007E,d5
    moveq #$18,d6
    move.w d5,d4
    bsr ShowText
    movem.l [a7]+,d4-d6
    rts
.endproc

;; Draws a message at a row of text, with the font's characters (LBRM84, section 5.0).
;; In: d4 = the column a carriage return goes to; d5 = the row, 10 lines each; d6 = the column; a3 = the message,
;;     ending in a zero
;; Out: d5 = the line, not the row, the message ends on; d6 = the column after it
.proc DisplayMessage
    mulu #$000A,d5
    bsr ShowText
    rts
.endproc

;; Draws a text and moves to the next line of text, at column 1.
;; In: d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: d5 = 10 more; d6 = 1
.proc ShowTextLine
    bsr ShowText
    addi.w #$000A,d5
    moveq #$01,d6
    rts
.endproc

;; Draws a text with <ShowCharacter>, scrolling the service mode's window before a character below line 332.
;; In: d4 = the column a carriage return goes to; d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: a3 = after the text
;; Keeps: d0
.proc ShowText
    move.l d0,-[a7]
    Next:
    cmpi.w #$014C,d5
    ble Character
    bsr.w ScrollServiceWindow
    Character:
    clr.l d0
    move.b [a3]+,d0
    beq Done
    bsr ShowCharacter
    bra Next
    Done:
    move.l [a7]+,d0
    rts
.endproc

;; Finds the address of a line's column, a line below the line given; at From, adds it to A6 instead.
;; In: d5 = the line; d6 = the column, in bytes
;; Out: a6 = the address
;; Keeps: d0
.proc ScreenAddress
    movea.l [ScreenBase].w,a6
    From:
    move.l d0,-[a7]
    clr.l d0
    move.w d5,d0
    mulu #$005A,d0
    addi.w #$005A,d0
    add.l a6,d0
    movea.l d0,a6
    clr.l d0
    move.w d6,d0
    adda.l d0,a6
    move.l [a7]+,d0
    rts
.endproc

;; Draws a character, 8 by 6 pixels, from line D5 plus 2, clearing the line above and the second below: <AppleGlyph>
;; for a zero, the <Font>'s space, minus to nine and capital letters, <QuestionMark>, and <InvertedQuestionMark>
;; for the rest; the top bit is ignored. A carriage return moves to the next line of text instead.
;; In: d0 = the character; d4 = the column a carriage return goes to; d5 = the line; d6 = the column
;; Out: d6 = 1 more, or for a carriage return d5 = 10 more and d6 = D4
;; Keeps: d0-d1, a2, a6
.proc ShowCharacter
    movem.l d0-d1/a2/a6,-[a7]
    bsr ScreenAddress
    andi.w #$007F,d0
    tst.b d0
    beq Apple
    cmpi.b #$20,d0
    beq Space
    cmpi.b #$0D,d0
    beq Return
    cmpi.b #$3F,d0
    beq Question
    subi.b #$2D,d0
    blt Unknown
    cmpi.b #$0C,d0
    ble Glyph
    subq.b #7,d0
    cmpi.b #$0D,d0
    blt Unknown
    cmpi.b #$26,d0
    ble Glyph
    Unknown:
    lea [InvertedQuestionMark,pc],a2
    bra Draw
    Space:
    lea [Font,pc],a2
    bra Draw
    Apple:
    lea [AppleGlyph,pc],a2
    bra Draw
    Return:
    addi.w #$000A,d5
    move.w d4,d6
    bra Done
    Question:
    lea [QuestionMark,pc],a2
    bra Draw
    Glyph:
    move.w d0,d1
    lsl.w #3,d0
    sub.w d1,d0
    sub.w d1,d0
    lea [Font + 6,pc,d0.w],a2
    Draw:
    clr.l d0
    moveq #$05,d1
    clr.b [a6]
    adda.l #$0000005A,a6
    bsr.w DrawBitmap
    clr.b [$0276,a6]
    Done:
    movem.l [a7]+,d0-d1/a2/a6
    rts

.endproc
