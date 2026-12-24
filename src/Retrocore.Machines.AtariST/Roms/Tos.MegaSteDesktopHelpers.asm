; retrocore: style=strict
;; TOS 2.05 AND 2.06: HELPERS OF THE DESKTOP
;;
;; Files, texts, trees of objects, dialogs, paths and numbers, for the other routines of the Desktop. Tos.asm describes
;; the system as a whole.

;; Looks for the first file or folder of a path with wildcards, in the cartridge when the path starts with `c`. The
;; mouse pointer is a bee in the meantime, but not for the cartridge.
;; In: a7 = the stack, with the return address, the path's address and the attributes that are allowed, a word
;; Out: d0 = 0 or GEMDOS's error; for the cartridge 0 when it has a program with that name, or else 1. When GEMDOS has
;;   found a file, <DesktopSearch> has it; for the cartridge it isn't changed
.proc LookForFile
    .enum Frame
        LOCALS = -6
        ANSWER = -2
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::PATH,a6],a0
    cmpi.b #'c',[a0]
    bne Search

    ; The cartridge's programs aren't on a disk.
    move.l [Frame::PATH,a6],[a7]
    CallGem IsOnCartridge
    tst.w d0
    beq NotThere
    clr.w d0
    bra AnswerCartridge
    NotThere:
    moveq #1,d0
    AnswerCartridge:
    bra Return
    bra Return
    Search:
    move.w #1,[a7]
    CallNear ShowBusy
    move.l #DesktopSearch,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w [Frame::ATTRIBUTES,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::ANSWER,a6]
    clr.w [a7]
    CallNear ShowBusy
    move.w [Frame::ANSWER,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Makes sure that there is room for a path: when it has more levels of folders than <FolderLevels>, <SetFolderLevels>
;; gets more memory for the paths.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = 1 when the path can be used, or 0 when there is not enough memory
.proc IsPathAllowed
    .enum Frame
        LOCALS = -6
        LEVELS = -2
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    CallNear CountLevels
    move.w d0,[Frame::LEVELS,a6]
    move.w [Frame::LEVELS,a6],d0
    cmp.w [FolderLevels],d0
    ble Answer
    move.w [Frame::LEVELS,a6],[a7]
    CallGem SetFolderLevels
    tst.w d0
    bne Answer
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Tells whether a disk can be read, by a search for its first file or folder.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it can, also when the disk is empty, or 0
.proc HasFiles
    .enum Frame
        LOCALS = -$14
        ANSWER = -$10
        PATH = -$E
        DRIVE = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Look for anything at all in the root.
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    move.l #DrivePattern,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.w [Frame::DRIVE,a6],d0
    move.b d0,[Frame::PATH,a6]
    move.l #DesktopSearch,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.w #ANY_ATTRIBUTES & $3F,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATH,[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,[Frame::ANSWER,a6]
    beq TestAnswer

    ; That nothing is there is no error.
    cmpi.w #ERROR_NO_FILE,[Frame::ANSWER,a6]
    bne TestAnswer
    clr.w [Frame::ANSWER,a6]
    TestAnswer:
    tst.w [Frame::ANSWER,a6]
    beq Answer
    clr.w d0
    bra Return
    Answer:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Tells the address of the details of one of the icons' shapes, <IconTreeObjects>.
;; In: a7 = the stack, with the return address, the shape, a word; one beyond the last counts as the last one
;; Out: d0 = the address of its <IconDetails>
.proc GetIconShape
    .enum Frame
        OBJECT = 8
    .endenum
    link a6,#-4
    move.w [Frame::OBJECT,a6],d0
    cmp.w [IconShapeCount],d0
    blt Answer
    move.w [IconShapeCount],d0
    subq.w #1,d0
    move.w d0,[Frame::OBJECT,a6]
    Answer:
    movea.l [IconTreeObjects],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    move.l [ScreenObject::DETAILS,a0,d1.l],d0
    ReturnGem 0
.endproc

;; Tells the address of one of the Desktop's trees of objects.
;; In: a7 = the stack, with the return address, the tree's number, <DesktopTree>, a word
;; Out: d0 = its address
.proc GetTree
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        TREE = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #4,[a7]
    move.w [Frame::TREE,a6],-[a7]
    clr.w -[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Tells the address of one of the Desktop's texts.
;; In: a7 = the stack, with the return address, the text's number, a word
;; Out: d0 = its address
.proc GetTextOfDesktop
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        TEXT = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    subq.l #4,[a7]
    move.w [Frame::TEXT,a6],-[a7]
    move.w #5,-[a7]
    CallGem FindResourceAndYield
    addq.l #4,a7
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Tells the address of the record of what a window shows at a place.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and the place in the window, from 1
;;   on, a word
;; Out: d0 = the address of the <FolderItem>
.proc GetWindowItem
    .enum Frame
        LOCALS = -$A
        ITEMS = -6
        ITEM = -2
        WINDOW = 8
        PLACE = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::FIRST_ITEM,a0],d0
    add.w [Frame::PLACE,a6],d0
    subq.w #1,d0
    move.w d0,[Frame::ITEM,a6]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ITEMS,a0],[Frame::ITEMS,a6]
    move.w [Frame::ITEM,a6],d0
    muls #FolderItem::SIZE,d0
    add.l [Frame::ITEMS,a6],d0
    ReturnGem 0
.endproc

;; Puts a window's items into its objects again, from the first one shown, and has the window drawn.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc RedrawContent
    .enum Frame
        WINDOW = 8
    .endenum
    link a6,#-4
    move.l [Frame::WINDOW,a6],[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::FIRST_ITEM,a0],-[a7]
    CallGem FillObjects
    addq.l #2,a7
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.w [DesktopWindow::HANDLE,a0],-[a7]
    CallGem DrawPieces
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Draws a window's content anew and sets its information line.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc RenewWindow
    .enum Frame
        WINDOW = 8
    .endenum
    link a6,#-4
    move.l [Frame::WINDOW,a6],[a7]
    bsr RedrawContent
    move.l [Frame::WINDOW,a6],[a7]
    CallGem SetInfoLine
    ReturnGem 0
.endproc

;; Puts together the path of one of a window's items.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>, and that of the name
;; Out: d0 = the address of the path, <DesktopWindow::ITEM_PATH>
.proc GetItemPath
    .enum Frame
        WINDOW = 8
        NAME = $C
    .endenum
    link a6,#-4
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ITEM_PATH,a0],[a7]
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::PATH,a0],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ITEM_PATH,a0],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallNear SetNameInPath
    addq.l #4,a7
    movea.l [Frame::WINDOW,a6],a0
    move.l [DesktopWindow::ITEM_PATH,a0],d0
    ReturnGem 0
.endproc

;; Tells whether an object of a tree can be seen: whether its top left corner is in the root's rectangle.
;; In: a7 = the stack, with the return address, the tree's address, and the object, a word
;; Out: d0 = 1 when it can, or 0
.proc IsObjectVisible
    .enum Frame
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#-4

    ; Work out where the object is on the screen: its place is relative to the root's.
    move.l [Frame::TREE,a6],[a7]
    addi.l #ScreenObject::X,[a7]
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::Y,a0,d1.l],-[a7]
    movea.l [Frame::TREE,a6],a0
    move.w [ScreenObject::Y,a0],d0
    add.w d0,[a7]
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::X,a0,d1.l],-[a7]
    movea.l [Frame::TREE,a6],a0
    move.w [ScreenObject::X,a0],d0
    add.w d0,[a7]
    CallGem IsInRectangle
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Puts a file's name into a dialog's field, without the period.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, the object, a word, and the name's
;;   address
.proc SetNameField
    .enum Frame
        LOCALS = -$18
        FIELD = -$14
        TREE = 8
        OBJECT = $C
        NAME = $E
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem SplitFileName
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::FIELD,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem SetDialogText
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Gives the mouse pointer one of the AES's shapes.
;; In: a7 = the stack, with the return address, the shape, a word
.proc SetPointer
    .enum Frame
        SHAPE = 8
    .endenum
    link a6,#-4
    clr.l [a7]
    move.w [Frame::SHAPE,a6],-[a7]
    CallGem ChangeMousePointer
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Makes the mouse pointer a bee, or an arrow again.
;; In: a7 = the stack, with the return address, 1 for the bee, or 0 for the arrow, a word
.proc ShowBusy
    .enum Frame
        LOCALS = -4
        IS_BUSY = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.l [a7]
    tst.w [Frame::IS_BUSY,a6]
    beq Arrow

    ; `graf_mouse`, shape 2 or 0.
    move.w #2,-[a7]
    bra SetShape
    Arrow:
    clr.w -[a7]
    SetShape:
    CallGem ChangeMousePointer
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Draws one object of a dialog again.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and the object, a word
.proc DrawPart
    .enum Frame
        LOCALS = -8
        AREA = -8
        TREE = 8
        OBJECT = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; Get the object's place on the screen, and its size.
    movea.l [Frame::TREE,a6],a5
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a5,d0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #ScreenObject::X,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.l a6,[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l a5,-[a7]
    CallGem FindObjectPlaceAndYield

    ; Draw it without its children, and nothing outside it.
    adda.l #10,a7
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],[a7]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.w [Frame::AREA + Rectangle::Y,a6],-[a7]
    move.w [Frame::AREA,a6],-[a7]
    clr.w -[a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l a5,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    ReturnGem SAVED_A5
.endproc

;; Looks for an entry of the list that programs and the BIOS keep at <p_cookies>.
;; In: a7 = the stack, with the return address, the entry's name, a long, and the address for its value, a long
;; Out: d0 = 1 when it is there, or 0
.proc FindCookie
    .enum Frame
        LOCALS = -8
        ENTRY = -4
        NAME = 8
        ANSWER = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [p_cookies],[Frame::ENTRY,a6]
    tst.l [Frame::ENTRY,a6]
    bne Begin
    clr.w d0
    bra Return
    Begin:
    bra TestIfLast
    TestName:
    movea.l [Frame::ENTRY,a6],a0
    move.l [a0],d0
    cmp.l [Frame::NAME,a6],d0
    bne NextEntry
    movea.l [Frame::ANSWER,a6],a0
    movea.l [Frame::ENTRY,a6],a1
    move.l [4,a1],[a0]
    moveq #1,d0
    bra Return
    NextEntry:
    addq.l #8,[Frame::ENTRY,a6]

    ; An entry of 0 ends the list.
    TestIfLast:
    movea.l [Frame::ENTRY,a6],a0
    tst.l [a0]
    bne TestName
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Puts a decimal number at the right end of a dialog's field, over spaces.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, the object, a word, and the number, a
;;   long
.proc PutNumberIntoField
    .enum Frame
        LOCALS = -$1A
        TEXT = -$16
        LENGTH = -$12
        FIELD_LENGTH = -$10
        DIGITS = -$E
        TREE = 8
        OBJECT = $C
        NUMBER = $E
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    addi.l #Frame::DIGITS,[a7]
    move.l [Frame::NUMBER,a6],-[a7]
    CallNear WriteNumber
    addq.l #4,a7

    ; Fill the field with spaces.
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.w [EditedText::TEXT_BYTES,a0],[Frame::FIELD_LENGTH,a6]
    subq.w #1,[Frame::FIELD_LENGTH,a6]
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::OBJECT,a6],d1
    muls #ScreenObject::SIZE,d1
    movea.l [ScreenObject::DETAILS,a0,d1.l],a0
    move.l [a0],[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],[a7]
    move.w #' ',-[a7]
    move.w [Frame::FIELD_LENGTH,a6],-[a7]
    CallGem FillMemory
    addq.l #4,a7

    ; Put the digits at its end.
    move.l a6,[a7]
    addi.l #Frame::DIGITS,[a7]
    CallGem MeasureText
    move.w d0,[Frame::LENGTH,a6]
    move.w [Frame::FIELD_LENGTH,a6],d0
    sub.w [Frame::LENGTH,a6],d0
    ext.l d0
    add.l [Frame::TEXT,a6],d0
    move.l d0,[a7]
    move.l a6,-[a7]
    addi.l #Frame::DIGITS,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Counts the backslashes in a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = their number
.proc CountLevels
    .enum Frame
        LOCALS = -6
        COUNT = -2
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    clr.w [Frame::COUNT,a6]
    bra TestIfEnd
    TestLetter:

    ; The compiler keeps the comparison's flags while it adds 1.
    movea.l [Frame::PATH,a6],a0
    cmpi.b #BACKSLASH,[a0]
    move sr,d0
    addq.l #1,[Frame::PATH,a6]
    move d0,ccr
    bne TestIfEnd
    addq.w #1,[Frame::COUNT,a6]
    TestIfEnd:
    movea.l [Frame::PATH,a6],a0
    tst.b [a0]
    bne TestLetter
    move.w [Frame::COUNT,a6],d0
    ReturnGem 0
.endproc

;; Puts a dialog into the middle of the screen and draws it.
;; In: a7 = the stack, with the return address, the dialog's number, <DesktopTree>, a word
;; Out: d0 = the address of its tree
.proc ShowDialog
    .enum Frame
        LOCALS = -8
        HEIGHT = -8
        WIDTH = -6
        Y = -4
        X = -2
        DIALOG = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    move.w [Frame::DIALOG,a6],[a7]
    CallNear GetTree

    ; Center it, and draw all of it.
    movea.l d0,a5
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #2,[a7]
    move.l a5,-[a7]
    CallGem CenterDialogAndYield
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    move.w #8,-[a7]
    clr.w -[a7]
    move.l a5,-[a7]
    CallGem DrawObjectsAndYield
    adda.l #14,a7
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Waits for messages and time events after a dialog has gone, and handles the messages, until there is none.
.proc WaitForDesktopEvent
    .enum Frame
        LOCALS = -$18
        UNUSED = -$14
        EVENTS = -$12
        MESSAGE = -$10
    .endenum
    link a6,#Frame::LOCALS

    ; `evnt_multi` for messages and for the time 0.
    Next:
    move.l a6,[a7]
    addi.l #Frame::UNUSED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::UNUSED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::UNUSED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::UNUSED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::UNUSED,[a7]
    move.l a6,-[a7]
    addi.l #Frame::UNUSED,[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l a6,-[a7]
    addi.l #Frame::MESSAGE,[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #1,-[a7]
    move.w #1,-[a7]
    move.w #2,-[a7]
    move.w #GemEvent::MESSAGE | GemEvent::TIMER,-[a7]
    CallGem WaitForEventsAndYield

    ; Bit 4 stands for a message.
    adda.l #56,a7
    move.w d0,[Frame::EVENTS,a6]
    btst #4,[Frame::EVENTS + 1,a6] ; <GemEvent::MESSAGE>
    beq NoMessage
    move.l a6,[a7]
    addi.l #Frame::MESSAGE,[a7]
    CallGem HandleMessage
    bra Handled
    NoMessage:
    bra Return
    Handled:
    bra.w Next
    Return:
    ReturnGem 0
.endproc

;; Has what a dialog has covered drawn again.
;; In: a7 = the stack, with the return address, the dialog's number, <DesktopTree>, a word
.proc HideDialog
    .enum Frame
        LOCALS = -$C
        X = -8
        Y = -6
        WIDTH = -4
        HEIGHT = -2
        DIALOG = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Where was it?
    move.l a6,[a7]
    subq.l #2,[a7]
    move.l a6,-[a7]
    subq.l #4,[a7]
    move.l a6,-[a7]
    subq.l #6,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w [Frame::DIALOG,a6],-[a7]
    CallNear GetTree
    addq.l #2,a7
    move.l d0,-[a7]
    CallGem CenterDialogAndYield

    ; `form_dial` 3 has the windows below drawn again.
    adda.l #16,a7
    move.w [Frame::HEIGHT,a6],[a7]
    move.w [Frame::WIDTH,a6],-[a7]
    move.w [Frame::Y,a6],-[a7]
    move.w [Frame::X,a6],-[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.w #3,-[a7]
    CallGem PrepareDialogAndYield
    adda.l #16,a7
    CallNear WaitForDesktopEvent
    ReturnGem 0
.endproc

;; Lets the user work with a dialog that is on the screen, and makes the button that ended it look unused again.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and the field to start with, a word
;; Out: d0 = the button
.proc AskInDialog
    .enum Frame
        LOCALS = -6
        BUTTON = -2
        TREE = 8
        FIELD = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem RunDialogAndYield
    addq.l #4,a7

    ; The highest bit tells of a double click. Clear the button's state.
    and.w #$7FFF,d0
    move.w d0,[Frame::BUTTON,a6]
    move.w [Frame::BUTTON,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::TREE,a6],d0
    movea.l d0,a0
    clr.w [ScreenObject::STATE,a0]
    move.w [Frame::BUTTON,a6],d0
    ReturnGem 0
.endproc

;; Shows a dialog, lets the user work with it, and takes it away.
;; In: a7 = the stack, with the return address, the dialog's number, <DesktopTree>, and the field to start with, two
;;   words
;; Out: d0 = the button that ended it
.proc RunDesktopDialog
    .enum Frame
        LOCALS = -$A
        BUTTON = -6
        TREE = -4
        DIALOG = 8
        FIELD = $A
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DIALOG,a6],[a7]
    CallNear ShowDialog
    move.l d0,[Frame::TREE,a6]
    move.w [Frame::FIELD,a6],[a7]
    move.l [Frame::TREE,a6],-[a7]
    bsr AskInDialog
    addq.l #4,a7
    move.w d0,[Frame::BUTTON,a6]
    move.w [Frame::DIALOG,a6],[a7]
    CallNear HideDialog
    move.w [Frame::BUTTON,a6],d0
    ReturnGem 0
.endproc

;; Writes a decimal number without a sign. It has to be below $80000000, as the division takes signs into account.
;; In: a7 = the stack, with the return address, the number, a long, and the address for the text
.proc WriteNumber
    .enum Frame
        LOCALS = -$16
        DIGITS = -$16
        REST = -$A
        PLACE = -6
        INDEX = -4
        DIGIT = -2
        NUMBER = 8
        TEXT = $C
    .endenum
    ; D7: what is left of the number. D6: the number of digits, which come out from the last one on.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::NUMBER,a6],d7
    clr.w d6
    clr.w [Frame::PLACE,a6]
    tst.l d7
    bne Begin

    ; The number 0.
    movea.w [Frame::PLACE,a6],a0
    adda.l [Frame::TEXT,a6],a0
    move.b #'0',[a0]
    addq.w #1,[Frame::PLACE,a6]
    bra.w EndText
    Begin:
    bra TestIfAll

    ; The remainder of a division by 10 is the next digit from the right.
    NextDigit:
    move.l #$A,-[a7]
    move.l d7,-[a7]
    CallGem DivideNumbers
    addq.l #8,a7
    move.l d0,[Frame::REST,a6]
    move.l #$A,-[a7]
    move.l [Frame::REST,a6],-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7
    move.l d0,-[a7]
    move.l d7,d0
    sub.l [a7]+,d0
    move.w d0,[Frame::DIGIT,a6]
    clr.w d0
    move.w [Frame::DIGIT,a6],d0
    add.w #'0',d0
    movea.l a6,a1
    movea.w d6,a2
    adda.l a2,a1
    move.b d0,[Frame::DIGITS,a1]
    addq.w #1,d6
    move.l [Frame::REST,a6],d7
    TestIfAll:
    tst.l d7
    bne NextDigit

    ; Write them in the other order.
    move.w d6,d0
    subq.w #1,d0
    move.w d0,[Frame::INDEX,a6]
    bra TestIfPut
    PutDigit:
    movea.w [Frame::PLACE,a6],a0
    adda.l [Frame::TEXT,a6],a0
    movea.l a6,a1
    movea.w [Frame::INDEX,a6],a2
    adda.l a2,a1
    move.b [Frame::DIGITS,a1],[a0]
    addq.w #1,[Frame::PLACE,a6]
    subq.w #1,[Frame::INDEX,a6]
    TestIfPut:
    tst.w [Frame::INDEX,a6]
    bge PutDigit
    EndText:
    movea.l [Frame::TEXT,a6],a0
    movea.w [Frame::PLACE,a6],a1
    adda.l a1,a0
    clr.b [a0]
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Finds the last backslash of a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = its address, or the path's address when there is none
.proc FindLastSlash
    .enum Frame
        LOCALS = -4
        START = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[Frame::START,a6]
    bra TestIfEnd
    NextLetter:
    addq.l #1,a5
    TestIfEnd:
    tst.b [a5]
    bne NextLetter
    bra TestIfSlash
    GoBack:
    cmpa.l [Frame::START,a6],a5
    beq Answer
    subq.l #1,a5
    TestIfSlash:
    cmpi.b #BACKSLASH,[a5]
    bne GoBack
    Answer:
    move.l a5,d0
    ReturnGem SAVED_A5
.endproc

;; Takes the name of the last folder out of a path that ends with a backslash and a mask.
;; In: a7 = the stack, with the return address, the path's address, the address for a text, and 1 to take the folder
;;   out of the path as well, a word. The text gets the folder's name without the mask, or when it is taken out, the
;;   mask
;; Out: d0 = 1, or 0 when the path is that of a drive
.proc GetFolderName
    .enum Frame
        LOCALS = -6
        END = -6
        LEVELS = -2
        PATH = 8
        NAME = $C
        TAKES_OUT = $10
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; A path with only one `\` has no folder.
    movea.l [Frame::PATH,a6],a5
    movea.l [Frame::NAME,a6],a0
    clr.b [a0]
    move.l a5,[a7]
    CallNear CountLevels
    move.w d0,[Frame::LEVELS,a6]
    cmpi.w #1,[Frame::LEVELS,a6]
    bgt FindFolder
    clr.w d0
    bra Return

    ; Take the mask with its `\`, and go back to the `\` before the folder's name.
    FindFolder:
    move.l a5,[a7]
    bsr FindLastSlash
    movea.l d0,a5
    move.l [Frame::NAME,a6],[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    subq.l #1,a5
    bra TestIfSlash
    GoBack:
    subq.l #1,a5
    TestIfSlash:
    cmpi.b #BACKSLASH,[a5]
    bne GoBack
    tst.w [Frame::TAKES_OUT,a6]
    beq CopyName

    ; Taking it out puts the mask in its place.
    move.l a5,[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra Answer
    CopyName:
    move.w #BACKSLASH,[a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l a5,-[a7]
    addq.l #1,[a7]
    CallGem CopyTextUpTo
    addq.l #8,a7
    move.l d0,[Frame::END,a6]
    movea.l [Frame::END,a6],a0
    clr.b [a0]
    Answer:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Makes a path that of the folder one level up.
;; In: a7 = the stack, with the return address, the path's address
.proc LeaveFolder
    .enum Frame
        LOCALS = -$E
        NAME = -$E
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.w #1,[a7]
    move.l a6,-[a7]
    addi.l #Frame::NAME,[a7]
    move.l a5,-[a7]
    CallNear GetFolderName
    addq.l #8,a7
    ReturnGem SAVED_A5
.endproc

;; Puts a folder's name into a path, before its mask.
;; In: a7 = the stack, with the return address, the addresses of the name and of the path
.proc EnterFolder
    .enum Frame
        LOCALS = -$18
        START = -$18
        MASK = -$14
        NAME = 8
        PATH = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    move.l a5,[Frame::START,a6]
    move.l a5,[a7]
    CallNear FindLastSlash

    ; Keep the mask, put the name in its place, and add the mask again.
    movea.l d0,a5
    move.l a6,[a7]
    addi.l #Frame::MASK,[a7]
    move.l a5,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    addq.l #1,a5
    move.l [Frame::START,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    bsr SetNameInPath
    addq.l #4,a7
    move.l a5,[a7]
    move.l a6,-[a7]
    addi.l #Frame::MASK,[a7]
    CallGem AppendText
    addq.l #4,a7
    ReturnGem SAVED_A5
.endproc

;; Puts a name in the place of what follows a path's last backslash.
;; In: a7 = the stack, with the return address, the addresses of the name and of the path
.proc SetNameInPath
    .enum Frame
        NAME = 8
        PATH = $C
    .endenum
    link a6,#-4
    move.l [Frame::PATH,a6],[a7]
    CallNear FindLastSlash
    move.l d0,[Frame::PATH,a6]
    addq.l #1,[Frame::PATH,a6]
    move.l [Frame::PATH,a6],[a7]
    move.l [Frame::NAME,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Shows one of the Desktop's texts as an alert.
;; In: a7 = the stack, with the return address, the button for Return, and the text's number, two words
;; Out: d0 = the button that was pressed
.proc ShowDesktopAlert
    .enum Frame
        BUTTON = 8
        TEXT = $A
    .endenum
    link a6,#-4
    move.w [Frame::TEXT,a6],[a7]
    CallNear GetTextOfDesktop
    move.l d0,[a7]
    move.w [Frame::BUTTON,a6],-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Shows one of the Desktop's texts as an alert, with the first button for Return.
;; In: a7 = the stack, with the return address, the text's number, a word
;; Out: d0 = the button that was pressed
.proc ShowPlainAlert
    .enum Frame
        TEXT = 8
    .endenum
    link a6,#-4
    move.w [Frame::TEXT,a6],[a7]
    move.w #1,-[a7]
    bsr ShowDesktopAlert
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Tells the middle of a rectangle.
;; In: a7 = the stack, with the return address, the address of the <Rectangle>, and that for the place, a column and a
;;   line, two words
.proc FindRectangleMiddle
    .enum Frame
        AREA = 8
        PLACE = $C
    .endenum
    link a6,#-4
    movea.l [Frame::AREA,a6],a0
    move.w [a0],d0
    movea.l [Frame::AREA,a6],a1
    move.w [Rectangle::WIDTH,a1],d1
    ext.l d1
    divs #2,d1
    add.w d1,d0
    movea.l [Frame::PLACE,a6],a1
    move.w d0,[a1]
    movea.l [Frame::AREA,a6],a0
    move.w [Rectangle::Y,a0],d0
    movea.l [Frame::AREA,a6],a1
    move.w [Rectangle::HEIGHT,a1],d1
    ext.l d1
    divs #2,d1
    add.w d1,d0
    movea.l [Frame::PLACE,a6],a1
    move.w d0,[Rectangle::Y,a1]
    ReturnGem 0
.endproc

;; Writes a number below 100 with two digits.
.proc PutTwoDigits
    .enum Frame
        NUMBER = 8
        TEXT = $A
    .endenum
    ; A5: the text. D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]

    ; Start with zeros.
    movea.l [Frame::TEXT,a6],a5
    clr.w d7
    bra TestIfTwo
    PutZero:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    move.b #'0',[a0]
    addq.w #1,d7
    TestIfTwo:
    cmp.w #2,d7
    blt PutZero

    ; A number of one digit goes behind a zero.
    clr.b [2,a5]
    move.l a6,[a7]
    addq.l #8,[a7]
    move.l #NumberFormat,-[a7]
    cmpi.w #9,[Frame::NUMBER,a6]
    bls OneDigit
    move.l a5,-[a7]
    bra WriteIt
    OneDigit:
    move.l a5,-[a7]
    addq.l #1,[a7]
    WriteIt:
    CallGem FormatText
    addq.l #8,a7
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Writes a file's time as six characters: the hour from 1 to 12 and the minute with two digits each, and `am` or `pm`.
.proc PutTime
    .enum Frame
        TIME = 8
        TEXT = $A
    .endenum
    ; A5: the text. D5: the hour. D6: whether it is afternoon. D7: the time.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.w [Frame::TIME,a6],d7
    movea.l [Frame::TEXT,a6],a5

    ; The hour is in the upper five bits, and the minute in the six below.
    move.w d7,d5
    and.w #$F800,d5
    moveq #$B,d0
    asr.w d0,d5
    and.w #$1F,d5
    cmp.w #12,d5
    blt TestMidnight
    cmp.w #12,d5
    ble IsNoon
    sub.w #12,d5
    IsNoon:
    moveq #1,d6
    bra PutHour
    TestMidnight:
    tst.w d5
    bne IsMorning
    moveq #$C,d5
    IsMorning:
    clr.w d6
    PutHour:
    move.l a5,[a7]
    move.w d5,-[a7]
    CallNear PutTwoDigits
    addq.l #2,a7

    ; The minute, and then `am` or `pm`.
    move.l a5,[a7]
    addq.l #2,[a7]
    clr.w d0
    move.w d7,d0
    and.w #MINUTE_BITS,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    andi.w #$3F,[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #4,[a7]
    tst.w d6
    beq Morning
    move.l #AfternoonText,-[a7]
    bra PutHalf
    Morning:
    move.l #MorningText,-[a7]
    PutHalf:
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Writes a file's date as six digits: the month, the day, and the year without its century.
.proc PutDate
    .enum Frame
        DATE = 8
        TEXT = $A
    .endenum
    ; A5: the text.
    link a6,#0
    movem.l d7/a5,-[a7]

    ; The month is in bits 5 to 8, the day in the lowest five.
    movea.l [Frame::TEXT,a6],a5
    move.l a5,[a7]
    clr.w d0
    move.w [Frame::DATE,a6],d0
    and.w #MONTH_BITS,d0
    lsr.w #5,d0
    move.w d0,-[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    move.l a5,[a7]
    addq.l #2,[a7]
    move.w [Frame::DATE,a6],-[a7]
    andi.w #DAY_BITS,[a7]
    CallNear PutTwoDigits
    addq.l #2,a7

    ; The year is in the upper seven bits, counted from 1980.
    move.l a5,[a7]
    addq.l #4,[a7]
    clr.w d0
    move.w [Frame::DATE,a6],d0
    moveq #9,d1
    lsr.w d1,d0
    and.w #$7F,d0
    add.w #80,d0
    swap d0
    clr.w d0
    swap d0
    divu #$64,d0
    swap d0
    move.w d0,-[a7]
    CallNear PutTwoDigits
    addq.l #2,a7
    ReturnGem SAVED_A5
.endproc

;; Writes the line that a window with text shows for a file or a folder: a mark for a folder or for a file that can't be
;; written, the name, the size, the date and the time.
;; In: a7 = the stack, with the return address, the address of the <FolderItem>, and that for the text
;; Out: d0 = the address of the text's end
.proc DescribeItem
    .enum Frame
        LOCALS = -$16
        PART_TEXT = -$16
        LENGTH = -$12
        PART = -$E
        ITEM = 8
        TEXT = $C
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]

    ; The first letter: a mark for what is only for reading, one for a folder, or a space.
    movea.l [Frame::TEXT,a6],a5
    lea [Frame::PART,a6],a0
    move.l a0,[Frame::PART_TEXT,a6]
    movea.l [Frame::ITEM,a6],a0
    btst #0,[FolderItem::ATTRIBUTES + 1,a0] ; <READ_ONLY_ATTRIBUTE>
    beq TestIfFolder
    move.b #$7F,[a5]+
    bra PutName
    TestIfFolder:
    movea.l [Frame::ITEM,a6],a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq NoMark
    moveq #FOLDER_CHARACTER,d0
    bra PutMark
    NoMark:
    moveq #' ',d0
    PutMark:
    move.b d0,[a5]+

    ; The name, up to its period, in eight letters.
    PutName:
    move.b #' ',[a5]+
    movea.l [Frame::ITEM,a6],a4
    adda.l #FolderItem::NAME,a4
    clr.w d7
    bra TestIfEight
    TestLetter:
    tst.b [a4]
    beq NameDone
    cmpi.b #'.',[a4]
    beq NameDone
    move.b [a4]+,[a5]+
    bra CountLetter
    NameDone:
    bra FillName
    CountLetter:
    addq.w #1,d7
    TestIfEight:
    cmp.w #NAME_CHARACTERS,d7
    blt TestLetter
    FillName:
    bra TestIfNine
    PutSpace:
    move.b #' ',[a5]+
    addq.w #1,d7
    TestIfNine:
    cmp.w #9,d7
    blt PutSpace

    ; The name's extension, in three letters.
    cmpi.b #'.',[a4]
    bne PutExtension
    addq.l #1,a4
    PutExtension:
    clr.w d7
    bra TestIfThree
    TestExtension:
    tst.b [a4]
    beq ExtensionSpace
    move.b [a4]+,d0
    ext.w d0
    bra PutLetter
    ExtensionSpace:
    moveq #' ',d0
    PutLetter:
    move.b d0,[a5]+
    addq.w #1,d7
    TestIfThree:
    cmp.w #EXTENSION_CHARACTERS,d7
    blt TestExtension

    ; The size, at the right end of its place, and none for a folder.
    move.l a5,[a7]
    move.w #' ',-[a7]
    move.w #$B,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    addq.l #1,a5
    movea.l [Frame::ITEM,a6],a0
    btst #4,[FolderItem::ATTRIBUTES + 1,a0] ; <FOLDER_ATTRIBUTE>
    beq PutSize
    movea.l [Frame::PART_TEXT,a6],a0
    move.b #' ',[a0]
    movea.l [Frame::PART_TEXT,a6],a0
    clr.b [1,a0]
    bra PlaceSize
    PutSize:
    move.l [Frame::PART_TEXT,a6],[a7]
    movea.l [Frame::ITEM,a6],a0
    move.l [FolderItem::BYTES,a0],-[a7]
    CallNear WriteNumber
    addq.l #4,a7
    PlaceSize:
    move.l [Frame::PART_TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,[Frame::LENGTH,a6]
    move.l a5,d0
    moveq #$A,d1
    sub.w [Frame::LENGTH,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    move.l [Frame::PART_TEXT,a6],-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The date, with a hyphen between its parts.
    adda.l #$A,a5
    move.b #' ',[a5]+
    move.b #' ',[a5]+
    move.l [Frame::PART_TEXT,a6],[a7]
    movea.l [Frame::ITEM,a6],a0
    move.w [FolderItem::DATE,a0],-[a7]
    CallNear PutDate
    addq.l #2,a7
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [1,a0],[a5]+
    move.b #'-',[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [2,a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [3,a0],[a5]+
    move.b #'-',[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [4,a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [5,a0],[a5]+
    move.b #' ',[a5]+
    move.b #' ',[a5]+

    ; The time.
    move.l [Frame::PART_TEXT,a6],[a7]
    movea.l [Frame::ITEM,a6],a0
    move.w [FolderItem::TIME,a0],-[a7]
    CallNear PutTime
    addq.l #2,a7
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [1,a0],[a5]+
    move.b #':',[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [2,a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [3,a0],[a5]+
    move.b #' ',[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [4,a0],[a5]+
    movea.l [Frame::PART_TEXT,a6],a0
    move.b [5,a0],[a5]+
    move.b #' ',[a5]+
    move.b #' ',[a5]+
    move.l a5,d0
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Finds the name at the end of a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = its address
.proc FindNameInPath
    .enum Frame
        LOCALS = -8
        NAME = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    CallNear FindLastSlash
    move.l d0,[Frame::NAME,a6]
    movea.l [Frame::NAME,a6],a0
    cmpi.b #BACKSLASH,[a0]
    bne Answer
    addq.l #1,[Frame::NAME,a6]
    Answer:
    move.l [Frame::NAME,a6],d0
    ReturnGem 0
.endproc

;; Copies the name at the end of a path.
;; In: a7 = the stack, with the return address, the path's address, and the address for the name
.proc CopyItemName
    .enum Frame
        PATH = 8
        NAME = $C
    .endenum
    link a6,#-4
    move.l [Frame::NAME,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    bsr FindNameInPath
    addq.l #4,a7
    move.l d0,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Copies the name of a path's last folder.
;; In: a7 = the stack, with the return address, the path's address, and the address for the name
.proc CopyFolderName
    .enum Frame
        PATH = 8
        NAME = $C
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l [Frame::NAME,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallNear GetFolderName
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Tells whether a path doesn't match another one that can end with a `*`.
;; In: a7 = the stack, with the return address, the addresses of the path with the `*`, and of the other one
;; Out: d0 = 1 when they differ, or 0; also 0 when the first one ends while the other one goes on, as nothing looks
;;   whether that has ended too
.proc DiffersFromMask
    .enum Frame
        MASK = 8
        PATH = $C
    .endenum
    link a6,#0
    movem.l d7/a4-a5,-[a7]

    ; On two drives the paths differ.
    movea.l [Frame::MASK,a6],a5
    movea.l [Frame::PATH,a6],a4
    move.b [a5],d0
    ext.w d0
    cmp.b [a4],d0
    beq TestIfSame
    moveq #1,d0
    bra Return
    TestIfSame:
    move.l a4,[a7]
    move.l a5,-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    bne Matches
    bra TestIfEnd
    TestLetter:
    move.b [a5],d0
    ext.w d0
    cmp.b [a4],d0
    beq TestIfShorter
    cmpi.b #'*',[a5]
    beq Matches
    moveq #1,d0
    bra Return
    TestIfShorter:
    tst.b [a4]
    bne NextLetter
    moveq #1,d0
    bra Return
    NextLetter:
    addq.l #1,a5
    addq.l #1,a4
    TestIfEnd:
    tst.b [a5]
    bne TestLetter
    Matches:
    clr.w d0
    Return:
    ReturnGem SAVED_A4 | SAVED_A5
.endproc

;; Shows one of the Desktop's texts as an alert with a file's name in it. From TOS 2.06 on, the characters `[`, `]` and
;; `|`, which mean something in an alert, are taken out of the name first, also in the caller's path.
;; In: a7 = the stack, with the return address, the path's address, and the text's number, a word
;; Out: d0 = the button that was pressed
.proc ShowNameAlert
    .enum Frame
        .if TOS_VERSION >= $206
        LOCALS = -$C
        PLACE = -8
        .else
        LOCALS = -8
        .endif
        NAME = -4
        PATH = 8
        TEXT = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    CallNear FindNameInPath
    move.l d0,[Frame::NAME,a6]
    .if TOS_VERSION >= $206
    move.l d0,[Frame::PLACE,a6]
    bra TestIfEnd
    TestLetter:
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #'[',[a0]
    beq TakeOut
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #']',[a0]
    beq TakeOut
    movea.l [Frame::PLACE,a6],a0
    cmpi.b #'|',[a0]
    bne NextLetter
    TakeOut:
    move.l [Frame::PLACE,a6],[a7]
    move.l [Frame::PLACE,a6],-[a7]
    addq.l #1,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    bra TestIfEnd
    NextLetter:
    addq.l #1,[Frame::PLACE,a6]
    TestIfEnd:
    movea.l [Frame::PLACE,a6],a0
    tst.b [a0]
    bne TestLetter
    .endif

    ; Put the name into the alert's text.
    move.l a6,[a7]
    subq.l #4,[a7]
    move.w [Frame::TEXT,a6],-[a7]
    CallNear GetTextOfDesktop
    addq.l #2,a7
    move.l d0,-[a7]
    move.l #AlertTextWithValues,-[a7]
    CallGem FormatText
    addq.l #8,a7
    move.l #AlertTextWithValues,[a7]
    move.w #1,-[a7]
    CallGem ShowAlertAndYield
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Reads a decimal number without a sign.
;; In: a7 = the stack, with the return address, the text's address, and the address for the number, a long
;; Out: d0 = 1, or 0 when the text has anything but digits or the number is found to be too large. Not every one is: of
;;   `6000000000` only the low 32 bits come out
.proc ReadNumber
    .enum Frame
        LOCALS = -$E
        UNUSED = -$A
        SUM = -8
        NUMBER = -4
        TEXT = 8
        ANSWER = $C
    .endenum
    link a6,#Frame::LOCALS
    clr.l [Frame::NUMBER,a6]
    clr.w [Frame::UNUSED,a6]
    clr.l [Frame::SUM,a6]
    bra TestIfEnd
    TestDigit:
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #'0',[a0]
    blt NotDigit
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #'9',[a0]
    bgt NotDigit
    move.l #$A,-[a7]
    move.l [Frame::SUM,a6],-[a7]
    CallGem MultiplyNumbers
    addq.l #8,a7

    ; Add the digit. A sum that is smaller than before has overflown, but one that has overflown can also be larger.
    movea.l [Frame::TEXT,a6],a1
    move.b [a1],d1
    ext.w d1
    add.w #-'0' & $FFFF,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::SUM,a6]
    move.l [Frame::SUM,a6],d0
    cmp.l [Frame::NUMBER,a6],d0
    blt TooLarge
    move.l [Frame::SUM,a6],[Frame::NUMBER,a6]
    bra DigitDone
    TooLarge:
    clr.w d0
    bra Return
    DigitDone:
    bra NextDigit
    NotDigit:
    clr.w d0
    bra Return
    NextDigit:
    addq.l #1,[Frame::TEXT,a6]
    TestIfEnd:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne TestDigit
    movea.l [Frame::ANSWER,a6],a0
    move.l [Frame::NUMBER,a6],[a0]
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Asks the VDI for the first answer of its escape 1, the lines of text on the screen.
;; In: a7 = the stack, with the return address, the address for the answer, a word
.proc GetTextRows
    .enum Frame
        ANSWER = 8
    .endenum
    link a6,#-4
    move.w #1,[VdiControl + ControlArray::SUBFUNCTION]
    clr.w [a7]
    clr.w -[a7]
    move.w #5,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    movea.l [Frame::ANSWER,a6],a0
    move.w [VdiAnswerWords],[a0]
    ReturnGem 0
.endproc

;; Opens a window for each path that the settings have given, and forgets the paths that can't be shown.
.proc OpenSavedWindows
    ; D7: the window. A5: the address of <WindowList>.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l #WindowList,a5
    clr.w d7
    bra TestIfAll
    OpenOne:
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l [DesktopWindow::PATH,a5,d0.l],a0
    tst.b [a0]
    beq NextWindow
    clr.w [a7]
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    move.l [DesktopWindow::PATH,a5,d0.l],-[a7]
    clr.w -[a7]
    CallNear OpenWindowFor
    addq.l #6,a7
    tst.w d0
    bne NextWindow

    ; It couldn't be opened: forget the path.
    move.w d7,d0
    muls #DesktopWindow::SIZE,d0
    movea.l [DesktopWindow::PATH,a5,d0.l],a0
    clr.b [a0]
    NextWindow:
    addq.w #1,d7
    TestIfAll:
    cmp.w #DESKTOP_WINDOWS,d7
    blt OpenOne
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Gives a window its path for its title. In a window as wide as the desktop, or with 127 letters or more, the start of
;; a path that is longer than the title's line is left out.
;; In: a7 = the stack, with the return address, the address of the <DesktopWindow>
.proc SetWindowTitle
    .enum Frame
        LOCALS = -6
        LENGTH = -6
        FITTING = -4
        LEFT_OUT = -2
        WINDOW = 8
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::WINDOW,a6],a5
    clr.w [Frame::LEFT_OUT,a6]
    move.l [DesktopWindow::PATH,a5],[a7]
    CallGem MeasureText

    ; Does it need shortening?
    move.w d0,[Frame::LENGTH,a6]
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    cmp.w [DesktopSpace + Rectangle::WIDTH],d0
    bge FindRoom
    cmpi.w #$7F,[Frame::LENGTH,a6]
    blt SetTitle
    FindRoom:
    move.w [DesktopWindow::AREA + Rectangle::WIDTH,a5],d0
    move.w [BoxWidth],d1
    asl.w #1,d1
    sub.w d1,d0
    ext.l d0
    divs [LetterWidth],d0
    move.w d0,[Frame::FITTING,a6]
    move.w [Frame::LENGTH,a6],d0
    cmp.w [Frame::FITTING,a6],d0
    ble SetTitle

    ; Leave out as many letters as are too many.
    move.w [Frame::LENGTH,a6],d0
    sub.w [Frame::FITTING,a6],d0
    move.w d0,[Frame::LEFT_OUT,a6]
    SetTitle:
    clr.w [a7]
    clr.w -[a7]
    move.l [DesktopWindow::PATH,a5],d0
    move.w [Frame::LEFT_OUT,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    move.w #WindowField::NAME,-[a7]
    move.w [DesktopWindow::HANDLE,a5],-[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    ReturnGem SAVED_A5
.endproc
