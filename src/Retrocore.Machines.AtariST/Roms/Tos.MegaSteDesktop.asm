; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE DESKTOP
;;
;; How the Desktop starts, what it does until a program is started, and what it does with the settings then. A file is
;; shown as text here too. Tos.asm describes the system as a whole.

;; Shows a file as text on the screen, or prints it.
;; In: a7 = the stack, with the return address, the address of the file's path, and 1 to print it, a word
;; Out: d0 = 1, also when a key has ended it or the file can't be read to its end; or 0 without memory, when the file
;;   can't be opened, or when the printer is silent and the user gives up
.proc TypeFile
    .enum Frame
        LOCALS = -$14
        TEXT = -$14
        KEY_CODE = -$10
        KEY = -$E
        BUFFER = -$A
        IS_GOOD = -6
        DEVICE = -4
        COUNT = -2
        PATH = 8
        PRINTS = $C
    .endenum
    ; D7: how many characters have come since the last line's end. D6: the file, or -1. D5: how many bytes were read.
    ; D4: the index of the character. A5: its address.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a5,-[a7]

    ; Get a buffer.
    clr.w d7
    move.w d7,[Frame::COUNT,a6]
    moveq #-1,d6
    move.w #1,[Frame::IS_GOOD,a6]
    move.l #FILE_BUFFER,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l d0,[Frame::BUFFER,a6]
    bne OpenIt
    clr.w [Frame::IS_GOOD,a6]
    move.w #DesktopText::NO_MEMORY,[a7]
    CallGem ShowPlainAlert
    bra.w GiveBuffer

    ; Open the file.
    OpenIt:
    clr.w [a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.w d0,d6
    bge IsOpen
    clr.w [Frame::IS_GOOD,a6]
    move.w #GEM_NO_FILE,[a7]
    CallGem ShowGemdosErrorAndYield
    bra.w GiveBuffer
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

    ; Send it. When the printer doesn't answer, the user can try again.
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
    move.w #DesktopText::PRINTER_SILENT,[a7]
    move.w #2,-[a7]
    CallGem ShowDesktopAlert
    addq.l #2,a7
    cmp.w #1,d0
    beq SendIt
    clr.w [Frame::IS_GOOD,a6]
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
    cmpi.w #3,[Frame::KEY_CODE,a6]
    beq.w CloseIt
    cmpi.w #'q',[Frame::KEY_CODE,a6]
    beq.w CloseIt
    cmpi.w #'Q',[Frame::KEY_CODE,a6]
    beq.w CloseIt

    ; The key Undo has no character, but its number.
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

    ; Write it with the BIOS. At a line's end, see whether the screen is full.
    ShowCharacter:
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    move.w #2,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios
    addq.l #4,a7
    addq.w #1,d7
    cmpi.b #LINE_FEED,[a5]
    bne TestColumn
    clr.w d7
    addq.w #1,[Frame::COUNT,a6]
    move.w [Frame::COUNT,a6],d0
    cmp.w [ViewerRows],d0
    blt LineDone

    ; Wait for a key at the bottom.
    move.l #MoreText,[Frame::TEXT,a6]
    move.l #LineStart,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    move.l a6,[a7]
    subq.l #2,[a7]
    move.w #1,-[a7]
    CallNear AskForMore
    addq.l #2,a7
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
    move.l a6,[a7]
    subq.l #2,[a7]
    clr.w -[a7]
    CallNear AskForMore
    addq.l #2,a7
    tst.w d0
    bne.w CloseIt
    NextToShow:
    addq.w #1,d4
    addq.l #1,a5
    TestIfShown:
    move.w d4,d0
    ext.l d0
    cmp.l d0,d5
    bgt.w ShowCharacter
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

    ; A negative count is an error.
    move.l #ReadErrorText,[Frame::TEXT,a6]
    move.l #LineEnd3,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    bra WaitForEnd
    AtEnd:
    move.l #EndOfFileText,[Frame::TEXT,a6]
    move.l #LineEnd3,[a7]
    CallNear ShowPlainText
    move.l [Frame::TEXT,a6],[a7]
    CallNear ShowPlainText
    WaitForEnd:
    move.l a6,[a7]
    subq.l #2,[a7]
    move.w #1,-[a7]
    CallNear AskForMore
    addq.l #2,a7

    ; After a print, feed the paper, unless the printer was silent.
    CloseIt:
    tst.w d6
    blt GiveBuffer
    tst.w [Frame::PRINTS,a6]
    beq CloseFile
    tst.w [Frame::IS_GOOD,a6]
    beq CloseFile
    move.w #$C,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios
    addq.l #4,a7
    CloseFile:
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
    move.w [Frame::IS_GOOD,a6],d0
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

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
    ReturnGem 0
.endproc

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
    move.l [Frame::KEY,a6],d0
    and.w #$FF,d0
    bra Choose

    ; The count of lines starts at the middle.
    HalfPage:
    move.w [ViewerRows],d0
    ext.l d0
    divs #2,d0
    movea.l [Frame::COUNT_ADDRESS,a6],a1
    move.w d0,[a1]
    clr.w d0
    bra.w Return
    WholePage:
    movea.l [Frame::COUNT_ADDRESS,a6],a0
    clr.w [a0]
    clr.w d0
    bra.w Return

    ; The count starts at the last line but one.
    OneLine:
    move.w [ViewerRows],d0
    subq.w #1,d0
    movea.l [Frame::COUNT_ADDRESS,a6],a1
    move.w d0,[a1]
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

    ; A turn without a key goes on in <TakeKey> too, with 0, the last of <ViewerKeys>, whose
    ; routine finds that it isn't Undo and asks again.
    TestIfWaiting:
    CallNear AskForKey
    move.l d0,[Frame::KEY,a6]
    bne.w TakeKey
    tst.w [Frame::WAITS,a6]
    bne.w TakeKey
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
    move.w #2,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios
    addq.l #4,a7
    TestIfDone:
    tst.b [a5]
    bne NextCharacter
    ReturnGem SAVED_A5
.endproc

;; Has the menu's last item show whether the caches or the blitter are on, just before that item is drawn: the routine
;; that the AES calls for <MenuItem::BLITTER>, the item before it. It draws nothing itself.
;; In: a7 = the stack, with the return address, the address of the <DrawingRequest>
;; Out: d0 = 0, a word
.proc RefreshCacheItem
    .enum Frame
        REQUEST = 8
    .endenum
    link a6,#-4
    clr.w [a7]
    CallNear SetCacheItem
    clr.w d0
    ReturnGem 0
.endproc

;; Reads the user's own icons, DESKICON.RSC, from drive C or A.
;; Out: d0 = 1, or 0 when the icons of the ROM stay
.proc LoadIcons
    .enum Frame
        LOCALS = -$34
        PATH = -$34
        RESOURCE = -$22
        KEPT = -$1E
    .endenum
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]

    ; Keep the AES's words about the ROM's resource while the user's one is loaded.
    move.w #$1E,[a7]
    move.l #DesktopGlobals,-[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEPT,[a7]
    CallGem CopyBytesDown
    addq.l #8,a7

    ; It is on drive C when there is one.
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    move.l #IconFile,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    CallGem ReadDrives
    and.w #DRIVE_C_BIT,d0
    beq UseFloppy
    moveq #'C',d0
    bra SetDrive
    UseFloppy:
    moveq #'A',d0
    SetDrive:
    move.b d0,[Frame::PATH,a6]
    .if TOS_VERSION >= $206

    ; None are loaded when Control was held at the AES's start.
    tst.w [SkipsAccessories]
    beq Load
    clr.w d0
    bra.w Return
    .endif
    Load:
    move.l a6,[a7]
    addi.l #Frame::PATH,[a7]
    CallGem LoadDesktopResource
    tst.w d0
    bne Take
    clr.w d0
    bra.w Return

    ; Give back the ones from before.
    Take:
    tst.l [OwnIconResource]
    beq TakeNew
    move.l [OwnIconResource],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7

    ; The trees of the new one, whose first has the icons.
    TakeNew:
    move.l #DesktopGlobals + GlobalArray::RESOURCE,[Frame::RESOURCE,a6]
    movea.l [Frame::RESOURCE,a6],a0
    move.l [a0],[OwnIconResource]
    clr.w [a7]
    CallGem GetTree

    ; The icons start behind the tree's root. Then take the old resource back.
    move.l d0,[IconTreeObjects]
    movea.l [IconTreeObjects],a0
    move.w [ScreenObject::LAST,a0],[IconShapeCount]
    addi.l #ScreenObject::SIZE,[IconTreeObjects]
    move.w #$1E,[a7]
    move.l a6,-[a7]
    addi.l #Frame::KEPT,[a7]
    move.l #DesktopGlobals,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l #DesktopGlobals,[a7]
    CallGem ChooseOwner
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Gets the memory for the <DesktopIcon> records, and gives each object of the desktop one of them. All are hidden.
;; Out: d0 = 1, or 0 when there is not enough memory
.proc MakeIconRecords
    .enum Frame
        LOCALS = -4
        DETAILS = -4
    .endenum
    ; D7: the object. A5: the desktop's tree. A4: the address of the <DesktopIcon>.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]

    ; Get the memory: a record for each object, the root too.
    move.w [DesktopObjectCount],d0
    addq.w #1,d0
    muls #DesktopIcon::SIZE,d0
    move.l d0,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[DesktopIcons]
    tst.l [DesktopIcons]
    bne StartWithFirst
    clr.w d0
    bra.w Return
    StartWithFirst:
    movea.l [DesktopTreeAddress],a5
    moveq #1,d7
    bra.w TestIfAll
    MakeRecord:

    ; Make its object a hidden icon without a state, as large as all are.
    move.w d7,d0
    muls #DesktopIcon::SIZE,d0
    movea.l d0,a4
    adda.l [DesktopIcons],a4
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectKind::ICON,[ScreenObject::KIND,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w #ObjectFlag::HIDDEN,[ScreenObject::FLAGS,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    clr.w [ScreenObject::STATE,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [IconWidth],[ScreenObject::WIDTH,a0]
    movea.l a5,a0
    move.w d7,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    move.w [IconHeight],[ScreenObject::HEIGHT,a0]

    ; Give the record the details of the first of the icons.
    movea.l [IconTreeObjects],a0
    move.l [ScreenObject::DETAILS,a0],[Frame::DETAILS,a6]
    movea.l [Frame::DETAILS,a6],a1
    movea.l a4,a0
    addq.l #DesktopIcon::ICON,a0
    moveq #$10,d0
    CopyDetails:
    move.w [a1]+,[a0]+
    dbf d0,CopyDetails

    ; The label is in the record itself, and it stands for nothing.
    lea [DesktopIcon::LABEL,a4],a0
    move.l a0,[DesktopIcon::ICON + IconDetails::LABEL,a4]
    movea.l a5,a1
    move.w d7,d2
    muls #ScreenObject::SIZE,d2
    adda.l d2,a1
    lea [DesktopIcon::ICON,a4],a0
    move.l a0,[ScreenObject::DETAILS,a1]
    clr.l [DesktopIcon::PATH,a4]
    addq.w #1,d7
    TestIfAll:
    cmp.w [DesktopObjectCount],d7
    ble.w MakeRecord
    moveq #1,d0
    Return:
    ReturnGem SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Moves one of the menus to the left when it would not fit on the screen.
;; In: a7 = the stack, with the return address, the menu's object, a word
.proc MoveMenuOnScreen
    .enum Frame
        LOCALS = -$E
        Y = -$A
        X = -8
        RIGHT = -6
        TREE = -4
        MENU = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Where is it, and where does it end?
    move.l [DesktopMenu],[Frame::TREE,a6]
    move.l a6,[a7]
    addi.l #Frame::Y,[a7]
    move.l a6,-[a7]
    subq.l #8,[a7]
    move.w [Frame::MENU,a6],-[a7]
    move.l [DesktopMenu],-[a7]
    CallGem FindObjectPlaceAndYield
    adda.l #10,a7
    movea.l [Frame::TREE,a6],a0
    move.w [Frame::MENU,a6],d1
    muls #ScreenObject::SIZE,d1
    move.w [ScreenObject::WIDTH,a0,d1.l],d0
    add.w [Frame::X,a6],d0
    move.w d0,[Frame::RIGHT,a6]
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    add.w [DesktopSpace],d0
    cmp.w [Frame::RIGHT,a6],d0
    bgt Return

    ; Move it left by what is too much, and by a letter's width.
    move.w [Frame::RIGHT,a6],d0
    move.w [DesktopSpace + Rectangle::WIDTH],d1
    add.w [DesktopSpace],d1
    sub.w d1,d0
    add.w [LetterWidth],d0
    move.w d0,[Frame::X,a6]
    move.w [Frame::X,a6],d0
    move.w [Frame::MENU,a6],d1
    muls #ScreenObject::SIZE,d1
    add.l [Frame::TREE,a6],d1
    movea.l d1,a1
    sub.w d0,[ScreenObject::X,a1]
    Return:
    ReturnGem 0
.endproc

;; Gets the Desktop's trees and icons, and works out the sizes that windows and icons need.
.proc PrepareDesktop
    .enum Frame
        LOCALS = -$E
        LINE_WIDTH = -$E
        DETAILS = -$C
        AREA = -8
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]

    ; The Desktop's own resource, and the menus that are the furthest to the right.
    move.l #DesktopGlobals,[a7]
    move.w #1,-[a7]
    CallGem ChooseResource
    addq.l #2,a7
    clr.w [a7]
    CallGem GetTree
    move.l d0,[DesktopMenu]
    move.w #MenuItem::INSTALL_ICON - 1,[a7]
    CallNear MoveMenuOnScreen
    move.w #MenuItem::ICONS - 1,[a7]
    CallNear MoveMenuOnScreen

    ; The user's icons, or those of the ROM.
    tst.l [IconTreeObjects]
    bne GetDesktopTree
    CallNear LoadIcons
    tst.w d0
    bne GetDesktopTree
    move.w #DesktopTree::ICONS,[a7]
    CallGem GetTree
    move.l d0,[IconTreeObjects]
    movea.l [IconTreeObjects],a0
    move.w [ScreenObject::LAST,a0],[IconShapeCount]
    addi.l #ScreenObject::SIZE,[IconTreeObjects]

    ; The desktop's tree, which is as large as the space that the AES leaves.
    GetDesktopTree:
    move.w #DesktopTree::DESKTOP,[a7]
    CallGem GetTree
    move.l d0,[DesktopTreeAddress]
    movea.l [DesktopTreeAddress],a0
    move.w [ScreenObject::LAST,a0],[DesktopObjectCount]
    move.l [DesktopTreeAddress],[a7]
    addi.l #$10,[a7]
    move.l #DesktopSpace,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; The first icon tells the places of all: that of its picture, for the outline that is dragged.
    movea.l [IconTreeObjects],a0
    move.l [ScreenObject::DETAILS,a0],[Frame::DETAILS,a6]
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    addi.l #IconDetails::AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7
    move.w [Frame::AREA,a6],[IconOutline]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    move.w d0,[IconOutline + 2]
    move.w d0,[IconOutline + 6]
    move.w [Frame::AREA + Rectangle::WIDTH,a6],d0
    add.w [IconOutline],d0
    move.w d0,[IconOutline + 4]
    move.w d0,[IconOutline + 8]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    add.w [IconOutline + 6],d0
    move.w d0,[IconOutline + 10]
    move.l a6,[a7]
    subq.l #8,[a7]
    move.l [Frame::DETAILS,a6],-[a7]
    addi.l #IconDetails::LABEL_AREA,[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; The outline goes around the picture and then around the label.
    move.w [Frame::AREA + Rectangle::WIDTH,a6],d0
    add.w [Frame::AREA,a6],d0
    move.w d0,[IconOutlineEnd]
    move.w d0,[IconOutline + 16]
    move.w [Frame::AREA + Rectangle::Y,a6],d0
    move.w d0,[IconOutlineEnd + 2]
    move.w d0,[IconOutline + 26]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    add.w [IconOutlineEnd + 2],d0
    move.w d0,[IconOutlineBottom]
    move.w d0,[IconOutline + 22]
    move.w [Frame::AREA,a6],d0
    move.w d0,[IconOutlineBottom + 2]
    move.w d0,[IconOutline + 24]
    move.w [IconOutline],d0
    move.w d0,[IconOutline + 28]
    move.w d0,[IconOutline + 32]
    move.w [IconOutline + 10],[IconOutline + 30]
    move.w [IconOutline + 2],[IconOutline + 34]
    clr.w [IconSize]
    clr.w [IconSize + 2]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::LABEL_AREA + Rectangle::WIDTH,a0],[IconWidth]
    movea.l [Frame::DETAILS,a6],a0
    move.w [IconDetails::AREA + Rectangle::HEIGHT,a0],d0
    movea.l [Frame::DETAILS,a6],a1
    move.w [IconDetails::LABEL_AREA + Rectangle::HEIGHT,a1],d1
    add.w d1,d0
    move.w d0,[IconHeight]
    move.l #IconCellSize,[a7]
    move.l #IconSize,-[a7]
    CallGem CopyRectangle
    addq.l #4,a7

    ; A cell of the desktop's grid is the icon and some room; what is left at the right and at the bottom is shared by
    ; all.
    addq.w #5,[IconCellWidth]
    addq.w #7,[IconCellHeight]
    move.w [DesktopSpace + Rectangle::WIDTH],d0
    ext.l d0
    divs [IconCellWidth],d0
    swap d0
    ext.l d0
    move.w [DesktopSpace + Rectangle::WIDTH],d1
    ext.l d1
    divs [IconCellWidth],d1
    divs d1,d0
    add.w d0,[IconCellWidth]
    move.w [DesktopSpace + Rectangle::HEIGHT],d0
    ext.l d0
    divs [IconCellHeight],d0
    swap d0
    ext.l d0
    move.w [DesktopSpace + Rectangle::HEIGHT],d1
    ext.l d1
    divs [IconCellHeight],d1
    divs d1,d0
    add.w d0,[IconCellHeight]
    move.w [LetterWidth],d0
    muls #$E,d0
    move.w d0,[Frame::LINE_WIDTH,a6]
    move.w #DesktopTree::TEXT_LINE,[a7]
    CallGem GetTree

    ; A line of text in place of an icon, with 14 letters; its outline is a rectangle.
    movea.l d0,a5
    clr.w d0
    move.w d0,[TextOutline]
    move.w d0,[TextOutline + 2]
    move.w d0,[TextOutlineRight + 2]
    move.w d0,[TextOutlineBottom + 2]
    move.w d0,[TextOutline + 16]
    move.w d0,[TextOutline + 18]
    move.w [Frame::LINE_WIDTH,a6],[TextOutlineRight]
    move.w [Frame::LINE_WIDTH,a6],[TextOutline + 8]
    move.w [ScreenObject::SIZE + ScreenObject::HEIGHT,a5],[TextOutlineBottom]
    move.w [ScreenObject::SIZE + ScreenObject::HEIGHT,a5],[TextOutline + 14]
    ReturnGem SAVED_A5
.endproc

;; The Desktop as a program of the AES: reads the settings, shows the desktop, handles its events until a program is
;; started or the resolution changes, and gives its memory back. Another settings file starts it anew.
;; Out: d0 = 0 after a change of the resolution, or 1 otherwise: when the AES has a program to start, or when there is
;;   not enough memory
.proc RunNewDesktop
    .enum Frame
        LOCALS = -$A
        UNUSED = -$A
        ANSWER = -2
    .endenum
    ; D7: the menu's object for the order of the items.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]

    ; The settings file's path, unless it is known from before.
    tst.b [SettingsPath]
    bne Start
    move.l #SettingsPath,[a7]
    CallGem MakeSettingsPath

    ; Say to the AES that this program runs.
    Start:
    .if TOS_VERSION >= $206
    move.l #DesktopGlobals,[a7]
    CallGem RegisterProgram
    move.w d0,[DesktopNumber]
    CallGem HoldBackErrors
    .else
    CallGem StartDesktopGlobals
    .endif

    ; Start without any programs, and with the busy pointer.
    move.w #1,[Frame::ANSWER,a6]
    clr.w [EndReasonNow]
    clr.l [ProgramMemory]
    clr.l [ProgramList]
    clr.w [ProgramCount]
    move.w #1,[a7]
    CallGem ShowBusy

    ; Get the space without the menu bar, then the trees, the icons' records and the memory for the programs.
    move.l #DesktopSpace + Rectangle::HEIGHT,[a7]
    move.l #DesktopSpace + Rectangle::WIDTH,-[a7]
    move.l #DesktopSpace + Rectangle::Y,-[a7]
    move.l #DesktopSpace,-[a7]
    move.w #WindowField::WORK_AREA,-[a7]
    clr.w -[a7]
    CallGem GetWindowFieldAndYield
    adda.l #16,a7
    CallNear PrepareDesktop
    CallNear MakeIconRecords
    tst.w d0
    .if TOS_VERSION >= $206
    beq GiveUp
    CallGem PreparePrograms
    tst.w d0
    bne SetUpWindows
    GiveUp:
    CallGem TakeErrorsAgain
    bra.w Leave
    .else
    beq.w Leave
    CallGem PreparePrograms
    tst.w d0
    beq.w Leave
    .endif
    SetUpWindows:
    CallGem PrepareWindows
    move.w [ColorCount],[ScreenColorCount]
    CallGem ReadSettings
    CallGem CopySettings
    .if TOS_VERSION >= $206
    CallGem TakeErrorsAgain
    .endif

    ; Set the menu's marks for the view and the order.
    move.w [NextResolution],[ResolutionSetting]
    tst.w [ShowsText]
    bne MarkText
    move.w #MenuItem::ICONS,[a7]
    bra MarkView
    MarkText:
    move.w #MenuItem::TEXT,[a7]
    MarkView:
    CallGem ChooseView
    move.w [SortsBy],d0
    bra TestOrder
    OnName:
    moveq #MenuItem::BY_NAME,d7
    bra ShowBackground
    OnDate:
    moveq #MenuItem::BY_DATE,d7
    bra ShowBackground
    OnBytes:
    moveq #MenuItem::BY_SIZE,d7
    bra ShowBackground
    OnKind:
    moveq #MenuItem::BY_KIND,d7
    bra ShowBackground
    OnNone:
    moveq #MenuItem::UNSORTED,d7
    bra ShowBackground
    TestOrder:
    cmp.w #SortOrder::NONE,d0
    bhi ShowBackground
    asl.w #2,d0
    movea.w d0,a0
    adda.l #MenuKindRoutines,a0
    movea.l [a0],a0
    jmp [a0]

    ; Give the AES the background to draw, and draw the menu bar and the desktop.
    ShowBackground:
    clr.w [a7]
    clr.w -[a7]
    move.l [DesktopTreeAddress],-[a7]
    move.w #WindowField::DESKTOP,-[a7]
    clr.w -[a7]
    CallGem SetWindowFieldAndYield
    adda.l #10,a7
    move.w d7,[a7]
    CallGem ChooseView
    CallNear FindMachine

    ; The menu's last item is for the caches on a 68030, and for the blitter otherwise.
    movea.l [DesktopMenu],a0
    move.l [MenuItem::CACHE * ScreenObject::SIZE + ScreenObject::DETAILS,a0],[a7]
    cmpi.w #30,[ProcessorNumber]
    bne NameBlitter
    move.l #CacheText,-[a7]
    bra NameItem
    NameBlitter:
    move.l #BlitterText,-[a7]
    NameItem:
    CallGem CopyTextToEnd
    addq.l #4,a7

    ; The object before it lies at the same place. A routine draws it, which so learns when the menu is shown.
    movea.l [DesktopMenu],a0
    move.w #$18,[MenuItem::BLITTER * ScreenObject::SIZE + ScreenObject::KIND,a0]
    move.l #RefreshCacheItem,[RedrawButton]
    movea.l [DesktopMenu],a0
    move.l #RedrawButton,[MenuItem::BLITTER * ScreenObject::SIZE + ScreenObject::DETAILS,a0]
    move.w #1,[a7]
    CallNear SetCacheItem
    move.w #1,[MenuIsShown]
    CallGem ShowMenuKeys
    move.w #1,[a7]
    .if TOS_VERSION >= $206
    CallGem LockScreenAndYield
    move.w #1,[a7]
    .endif
    move.l [DesktopMenu],-[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    clr.w [a7]
    move.l #DesktopSpace,-[a7]
    clr.w -[a7]
    CallGem DrawPieces
    addq.l #6,a7
    .if TOS_VERSION >= $206
    clr.w [a7]
    CallGem LockScreenAndYield
    .endif

    ; Open the windows that the settings tell of, and handle events until something ends the Desktop.
    CallGem OpenSavedWindows
    clr.w [a7]
    CallGem ShowBusy
    CallGem RunDesktop

    ; Close all, and give the memory back.
    move.w #1,[a7]
    CallGem LockScreenAndYield
    move.w #1,[a7]
    CallGem ShowBusy
    CallGem DiscardAllWindows
    move.l [KeptPaths],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [ProgramMemory],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [DesktopIcons],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [SettingsCopy],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.w [a7]
    clr.l -[a7]
    CallGem ShowMenuBarAndYield
    addq.l #4,a7
    clr.w [a7]
    CallGem LockScreenAndYield
    Leave:
    .if TOS_VERSION >= $206
    CallGem LeaveProgram
    .else
    CallGem LeaveGem
    .endif

    ; After other settings were read, start again.
    cmpi.w #EndReason::SETTINGS,[EndReasonNow]
    bne TestIfResolution
    CallGem ResetAesWindows
    bra.w Start

    ; Icons that were loaded are of the old resolution.
    TestIfResolution:
    cmpi.w #EndReason::RESOLUTION,[EndReasonNow]
    bne Answer
    clr.l [IconTreeObjects]
    tst.l [OwnIconResource]
    beq ForgetSettings
    move.l [OwnIconResource],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.l [OwnIconResource]
    ForgetSettings:
    clr.w [Frame::ANSWER,a6]
    clr.b [SettingsPath]
    Answer:
    move.w [Frame::ANSWER,a6],d0
    ReturnGem SAVED_D7
.endproc

;; Finds out from the cookies `_VDO` and `_CPU` what the machine is, and which resolutions the preferences offer.
.proc FindMachine
    .enum Frame
        LOCALS = -8
        VALUE = -4
    .endenum
    link a6,#Frame::LOCALS

    ; Is it a TT's video hardware?
    move.w #1,[IsWithoutTtVideo]
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l #COOKIE_SHIFTER,-[a7]
    CallGem FindCookie
    addq.l #4,a7
    tst.w d0
    beq FindProcessor
    move.l [Frame::VALUE,a6],d0
    cmp.l #$20000,d0
    bne FindProcessor
    clr.w [IsWithoutTtVideo]
    FindProcessor:
    move.l a6,[a7]
    subq.l #4,[a7]
    move.l #COOKIE_PROCESSOR,-[a7]
    CallGem FindCookie
    addq.l #4,a7

    ; Offer no resolution at first.
    move.l [Frame::VALUE,a6],d0
    move.w d0,[ProcessorNumber]
    move.l #ResolutionsAllowed,[a7]
    clr.w -[a7]
    move.w #6,-[a7]
    CallGem FillMemory
    addq.l #4,a7

    ; A TT has all but the large monitor's, or only this one.
    tst.w [IsWithoutTtVideo]
    bne TestIfHigh
    cmpi.w #5,[NextResolution]
    bne OfferColors
    move.b #1,[ResolutionsAllowed + 4]
    bra OfferedTt
    OfferColors:
    move.l #ResolutionsAllowed,[a7]
    move.w #1,-[a7]
    move.w #4,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.b #1,[ResolutionsAllowed + 5]
    OfferedTt:
    bra Return

    ; The others have one for a monochrome monitor, or two for one with colors.
    TestIfHigh:
    cmpi.w #3,[NextResolution]
    bne OfferTwo
    move.b #1,[ResolutionsAllowed + 2]
    bra Return
    OfferTwo:
    move.b #1,[ResolutionsAllowed]
    move.b #1,[ResolutionsAllowed + 1]
    Return:
    ReturnGem 0
.endproc

;; Changes the register of a 68020's or 68030's caches.
;; In: a7 = the stack, with the return address, the value for it, or -1 to leave it, a long
;; Out: d0 = its value now
.proc SwitchCaches
    .enum Frame
        VALUE = 8
    .endenum
    ; D7: the value for the register.
    link a6,#0
    movem.l d6-d7,-[a7]

    ; The assembler doesn't know these instructions of the later processors.
    move.l [Frame::VALUE,a6],d7
    .dbyt $4E7A, $0002 ; movec cacr,d0
    cmp.l #-1,d7
    beq Answer
    .dbyt $4E7B, $7002 ; movec d7,cacr
    Answer:
    .dbyt $4E7A, $0002 ; movec cacr,d0
    ReturnGem SAVED_D7
.endproc

;; Makes the menu's last item show whether the blitter, or on a 68030 the caches, are in use, and switches them on or
;; off. The item is gray without a blitter.
;; In: a7 = the stack, with the return address, 1 to set them as <BlitterIsOn> or <UsesCaches> says, or 0 only to read
;;   them, a word
.proc SetCacheItem
    .enum Frame
        LOCALS = -$C
        BLITTER = -8
        CACHES = -6
        IS_ON = -2
        SETS = 8
    .endenum
    link a6,#Frame::LOCALS

    ; Take the item for one that can be chosen.
    movea.l [DesktopMenu],a0
    andi.w #~ObjectState::DISABLED & $FFFF,[MenuItem::CACHE * ScreenObject::SIZE + ScreenObject::STATE,a0]
    cmpi.w #30,[ProcessorNumber]
    bne AskBlitter

    ; On a 68030, set the caches when asked, and see how they are.
    tst.w [Frame::SETS,a6]
    beq OnlyRead
    tst.w [UsesCaches]
    beq TurnOff
    move.l #CACHES_ON,d0
    bra SetValue
    TurnOff:
    move.l #EMPTY_CACHES,d0
    SetValue:
    move.l d0,[Frame::CACHES,a6]
    bra Switch
    OnlyRead:
    move.l #-1,[Frame::CACHES,a6]
    Switch:
    move.l [Frame::CACHES,a6],[a7]
    bsr SwitchCaches
    cmp.l #CACHES_ARE_ON,d0
    bne CachesAreOff
    move.w #1,[UsesCaches]
    bra MarkCaches
    CachesAreOff:
    clr.w [UsesCaches]
    MarkCaches:
    move.w [UsesCaches],[Frame::IS_ON,a6]
    bra.w MarkItem

    ; Is there a blitter, and is it on?
    AskBlitter:
    move.w #-1,[a7]
    move.w #XBIOS_BLITMODE,-[a7]
    CallGem AskXbios
    addq.l #2,a7
    move.w d0,[Frame::BLITTER,a6]
    and.w #2,d0
    beq NoBlitter
    tst.w [Frame::SETS,a6]
    beq TestIfOn
    tst.w [BlitterIsOn]
    beq SetBlitterOff
    move.w #1,[a7]
    bra SetBlitter
    SetBlitterOff:
    clr.w [a7]
    SetBlitter:
    move.w #XBIOS_BLITMODE,-[a7]
    CallGem AskXbios
    addq.l #2,a7

    ; Then look again.
    clr.w [Frame::SETS,a6]
    bra AskBlitter
    bra MarkBlitter
    TestIfOn:
    btst #0,[Frame::BLITTER + 1,a6]
    beq BlitterIsOff
    moveq #1,d0
    bra KeepState
    BlitterIsOff:
    clr.w d0
    KeepState:
    move.w d0,[BlitterIsOn]
    MarkBlitter:
    move.w [BlitterIsOn],[Frame::IS_ON,a6]
    bra MarkItem
    NoBlitter:
    clr.w [Frame::IS_ON,a6]
    movea.l [DesktopMenu],a0
    ori.w #ObjectState::DISABLED,[MenuItem::CACHE * ScreenObject::SIZE + ScreenObject::STATE,a0]

    ; Give the item its mark.
    MarkItem:
    tst.w [Frame::IS_ON,a6]
    beq Unmark
    movea.l [DesktopMenu],a0
    ori.w #ObjectState::CHECKED,[MenuItem::CACHE * ScreenObject::SIZE + ScreenObject::STATE,a0]
    bra Return
    Unmark:
    movea.l [DesktopMenu],a0
    andi.w #~ObjectState::CHECKED & $FFFF,[MenuItem::CACHE * ScreenObject::SIZE + ScreenObject::STATE,a0]
    Return:
    ReturnGem 0
.endproc

;; Copies the settings' text, which <RenamePaths> may change later.
;; Out: d0 = the address behind the copy's 0, or 0 when there is not enough memory. <SettingsCopy> has the copy's
;;   address
.proc CopySettings
    link a6,#-4
    move.l #SETTINGS_ROOM,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l d0,[SettingsCopy]
    beq Return
    clr.w [SettingsChanged]
    move.l [SettingsCopy],[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l [SettingsCopy],[a7]
    move.l #SettingLines,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    Return:
    ReturnGem 0
.endproc

;; Changes a path in the copied settings, wherever a line names a file or a folder, or takes the lines out.
;; In: a7 = the stack, with the return address, the address of the old path, and that of the new one, or 0
.proc RenamePaths
    .enum Frame
        LOCALS = -$38
        SLASH_LETTER = -$38
        END_LETTER = -$36
        ARGUMENTS = -$34
        NAME = -$28
        PATH_OFFSET = -$18
        HAS_ARGUMENTS = -$16
        IS_CHANGED = -$14
        LAST_SLASH = -$10
        PATH_END = -$C
        PATH = -8
        REST = -4
        OLD_PATH = 8
        NEW_PATH = $C
    .endenum
    ; D7: the line's letter. A5: the place in the settings. A4: the start of what isn't copied yet. A3: the place in the
    ; new settings.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]

    ; Go through the lines, each of which starts with `#`.
    movea.l [SettingsCopy],a5
    movea.l a5,a4
    clr.w [Frame::IS_CHANGED,a6]
    bra.w TestIfEnd
    TestLine:
    cmp.b #'#',d7
    bne.w TestIfEnd
    move.b [a5],d7
    move.b d7,d0
    ext.w d0
    bra ChooseLine

    ; A program: its path is at 10, or at 12 when three digits come first, and arguments follow.
    Program:
    move.w #$A,[Frame::PATH_OFFSET,a6]
    move.w #1,[Frame::HAS_ARGUMENTS,a6]
    cmpi.b #' ',[9,a5]
    beq ProgramDone
    move.w #$C,[Frame::PATH_OFFSET,a6]
    ProgramDone:
    bra ReadPath

    ; An icon on the desktop: its path is at 16.
    IconWithPath:
    move.w #$10,[Frame::PATH_OFFSET,a6]
    clr.w [Frame::HAS_ARGUMENTS,a6]
    bra ReadPath
    OtherLine:
    bra.w TestIfEnd
    bra ReadPath
    ChooseLine:
    ext.l d0
    movea.l #PathLetters,a0
    moveq #6,d1
    NextLetter:
    cmp.l [a0]+,d0
    dbeq d1,NextLetter
    movea.l [$18,a0],a0
    jmp [a0]

    ; The path ends with `@`; for a folder's icon, the last name is only the pattern.
    ReadPath:
    move.l a5,d0
    move.w [Frame::PATH_OFFSET,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::PATH,a6]
    move.w #'@',[a7]
    move.l [Frame::PATH,a6],-[a7]
    CallGem FindCharacter
    addq.l #4,a7
    move.l d0,[Frame::PATH_END,a6]
    movea.l [Frame::PATH_END,a6],a0
    move.b [a0],[Frame::END_LETTER,a6]
    movea.l [Frame::PATH_END,a6],a0
    clr.b [a0]
    cmp.b #'V',d7
    bne ReadRest
    move.l [Frame::PATH,a6],[a7]
    CallGem FindLastSlash
    move.l d0,[Frame::LAST_SLASH,a6]
    movea.l [Frame::LAST_SLASH,a6],a0
    move.b [a0],[Frame::SLASH_LETTER,a6]
    movea.l [Frame::LAST_SLASH,a6],a0
    clr.b [a0]

    ; Read the name behind it, and the arguments.
    ReadRest:
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l [Frame::PATH_END,a6],-[a7]
    addq.l #1,[a7]
    CallGem ReadName
    addq.l #4,a7
    move.l d0,[Frame::REST,a6]
    tst.w [Frame::HAS_ARGUMENTS,a6]
    beq ComparePaths
    movea.l [Frame::REST,a6],a0
    cmpi.b #RETURN,[1,a0]
    bne ReadArguments
    clr.b [Frame::ARGUMENTS,a6]
    addq.l #1,[Frame::REST,a6]
    bra ComparePaths
    ReadArguments:
    move.l a6,[a7]
    addi.l #Frame::ARGUMENTS,[a7]
    move.l [Frame::REST,a6],-[a7]
    addq.l #1,[a7]
    CallGem ReadName
    addq.l #4,a7
    move.l d0,[Frame::REST,a6]

    ; Is it the path?
    ComparePaths:
    move.l [Frame::PATH,a6],[a7]
    move.l [Frame::OLD_PATH,a6],-[a7]
    CallGem IsSameText
    addq.l #4,a7
    tst.w d0
    beq.w RestoreLine

    ; The first change: get memory for the new settings.
    tst.w [Frame::IS_CHANGED,a6]
    bne Change
    move.l #SETTINGS_ROOM,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    movea.l d0,a3
    move.l a3,d0
    beq NoRoom
    move.l a3,[a7]
    clr.w -[a7]
    move.w #SETTINGS_ROOM,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.w #1,[Frame::IS_CHANGED,a6]
    move.l a3,[NewSettings]
    bra Change
    NoRoom:
    bra.w RestoreLine
    Change:
    tst.l [Frame::NEW_PATH,a6]
    beq.w TakeOut

    ; Copy what comes before the path, and then the new path and the rest of the line.
    movea.l [Frame::PATH,a6],a0
    clr.b [a0]
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l d0,a3
    subq.l #1,a3
    move.l [Frame::NEW_PATH,a6],[a7]
    move.l a3,-[a7]
    CallGem WriteName
    addq.l #4,a7
    movea.l d0,a3
    cmp.b #'V',d7
    bne WriteRest
    move.l #FolderFiles,[a7]
    move.l a3,-[a7]
    subq.l #2,[a7]
    CallGem WriteName
    addq.l #4,a7
    movea.l d0,a3
    WriteRest:
    move.l a6,[a7]
    addi.l #Frame::NAME,[a7]
    move.l a3,-[a7]
    CallGem WriteName
    addq.l #4,a7
    movea.l d0,a3
    tst.w [Frame::HAS_ARGUMENTS,a6]
    beq EndLine
    move.l a6,[a7]
    addi.l #Frame::ARGUMENTS,[a7]
    move.l a3,-[a7]
    CallGem WriteName
    addq.l #4,a7
    movea.l d0,a3
    EndLine:
    move.b #RETURN,[a3]+
    move.b #LINE_FEED,[a3]+
    bra Changed

    ; Or leave the line out, and only copy what comes before it.
    TakeOut:
    clr.b [-1,a5]
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    movea.l d0,a3
    subq.l #1,a3
    move.b #'#',[-1,a5]
    Changed:
    movea.l [Frame::REST,a6],a5
    addq.l #3,a5
    movea.l a5,a4
    move.w #1,[SettingsChanged]

    ; Put back the letters that were replaced by a 0.
    RestoreLine:
    cmp.b #'V',d7
    bne RestoreEnd
    movea.l [Frame::LAST_SLASH,a6],a0
    move.b [Frame::SLASH_LETTER,a6],[a0]
    RestoreEnd:
    movea.l [Frame::PATH_END,a6],a0
    move.b [Frame::END_LETTER,a6],[a0]
    TestIfEnd:
    move.b [a5]+,d7
    bne.w TestLine

    ; Copy what is left, and take the new settings for the old.
    tst.w [Frame::IS_CHANGED,a6]
    beq Return
    move.l a3,[a7]
    move.l a4,-[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    move.l [SettingsCopy],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    move.l [NewSettings],[SettingsCopy]
    Return:
    ReturnGem SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc

;; Writes the copied settings back to their file when <RenamePaths> has changed them.
.proc SaveSettings
    ; D7: the file.
    link a6,#0
    movem.l d6-d7,-[a7]

    ; The file has to exist already, and is written anew.
    tst.w [SettingsChanged]
    beq.w Return
    move.w #1,[a7]
    CallGem ShowBusy
    clr.w [a7]
    move.l #SettingsPath,-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,d7
    ble Finish
    move.w d7,[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    clr.w [a7]
    move.l #SettingsPath,-[a7]
    move.w #GEMDOS_FCREATE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #6,a7
    move.w d0,d7
    ble Finish
    move.l [SettingsCopy],[a7]
    move.l [SettingsCopy],-[a7]
    CallGem MeasureText
    addq.l #4,a7
    ext.l d0
    move.l d0,-[a7]
    move.w d7,-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #8,a7
    move.w d7,[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskDesktopGemdos
    addq.l #2,a7
    Finish:
    clr.w [a7]
    CallGem ShowBusy
    clr.w [SettingsChanged]
    Return:
    ReturnGem SAVED_D7
.endproc
