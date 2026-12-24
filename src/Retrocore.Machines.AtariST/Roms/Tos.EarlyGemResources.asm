; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE RESOURCES
;;
;; What copies the dialogs, the icons and the texts to memory and changes their distances to addresses.
;; Tos.GemResources.asm has the later versions'. Tos.asm describes the system as a whole.

;; Copies the ROM's resources to memory, and marks them as not prepared. A fault: without memory for them it goes on
;; with the address 0.
;; Uses: d0-d2, a0-a2
.proc CopyResources
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    .if TOS_VERSION < $102
    move.l #$4850,[a7]
    .else
    move.l #$4342,[a7]
    .endif
    CallGem CallMalloc
    movea.l d0,a5
    .if TOS_VERSION < $102
    move.w #$4850,[a7]
    .else
    move.w #$4342,[a7]
    .endif
    move.l #RomResourceData,-[a7]
    move.l a5,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7

    ; The resources start with the ends of five parts, words. The first part begins behind them. A fault: its size
    ; counts the five words as five bytes.
    lea [$A,a5],a0
    move.l a0,[ResourceParts]
    move.w [a5],d0
    subq.w #5,d0
    move.w d0,[ResourceParts + PART_SIZE]
    moveq #1,d6
    bra TestPart
    NextPart:
    move.l a5,d0
    movea.w d6,a1
    subq.w #1,a1
    adda.l a1,a1
    clr.w d1
    move.w [0,a5,a1.l],d1
    lsr.w #1,d1
    lsl.w #1,d1
    swap d1
    clr.w d1
    swap d1
    add.l d1,d0
    move.w d6,d1
    muls #RESOURCE_PART_BYTES,d1
    add.l #ResourceParts,d1
    movea.l d1,a1
    move.l d0,[a1]
    movea.w d6,a0
    adda.l a0,a0
    clr.w d0
    move.w [0,a5,a0.l],d0
    movea.w d6,a1
    subq.w #1,a1
    adda.l a1,a1
    clr.w d1
    move.w [0,a5,a1.l],d1
    sub.w d1,d0
    move.w d6,d1
    muls #RESOURCE_PART_BYTES,d1
    add.l #ResourceParts,d1
    movea.l d1,a1
    move.w d0,[PART_SIZE,a1]
    addq.w #1,d6
    TestPart:
    cmp.w #ICON_PICTURES_PART,d6
    blt NextPart

    ; The icons' pictures are in one part with their descriptions.
    move.l [ResourceParts + ICON_DETAILS_ENTRY],[ResourceParts + ICON_PICTURES_ENTRY]
    move.w [ResourceParts + ICON_DETAILS_ENTRY + PART_SIZE],[ResourceParts + ICON_PICTURES_ENTRY + PART_SIZE]
    move.l a5,d0
    move.w [6,a5],d1
    lsr.w #1,d1
    lsl.w #1,d1
    swap d1
    clr.w d1
    swap d1
    add.l d1,d0
    move.l d0,[ResourceParts + DISK_RESOURCE_PART * RESOURCE_PART_BYTES]
    move.w [8,a5],d0
    sub.w [6,a5],d0
    move.w d0,[ResourceParts + DISK_RESOURCE_PART * RESOURCE_PART_BYTES + PART_SIZE]
    move.w #1,[IsDesktopResourceReady]
    move.w #1,[IsDiskResourceNew]
    move.w #1,[IsAesResourceReady]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Changes to one of the resources, or copies one of the other parts of the ROM's resource data. A resource is prepared
;; when it is chosen for the first time, and its <GlobalArray> kept for the next.
;; In: a7 = the stack, with the return address, a word, 0 for the AES's resource, 1 for the Desktop's, 5 for that of the
;;   disks' dialogs, 2 for the descriptions of the icons, 4 for the pictures behind them, or 3 for the text of
;;   DESKTOP.INF, the address of the program's <GlobalArray>, or for the last three that for the copy, and a word, the
;;   length of the icons' descriptions for 2 and 4
;; Out: d0 = the length of the copy, for the parts that are copied
;; Uses: d1-d2, a0-a2
.proc ChooseResource
    .enum Frame
        LOCALS = -$A
        MENU_TREE = -$A
        SIZE = -6
        IS_NEW = -4
        INDEX = -2
        PART = 8
        ADDRESS = $A
        COUNT = $E
    .endenum
    ; D7: the part. D6: the address. D5: the length of the icons' descriptions. D4 and D3: the part's address and its
    ; size.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a5,-[a7]
    move.w [Frame::PART,a6],d7
    move.l [Frame::ADDRESS,a6],d6
    move.w [Frame::COUNT,a6],d5
    move.w d7,d0
    muls #RESOURCE_PART_BYTES,d0
    add.l #ResourceParts,d0
    movea.l d0,a0
    move.l [a0],d4
    move.w d7,d0
    muls #RESOURCE_PART_BYTES,d0
    add.l #ResourceParts,d0
    movea.l d0,a0
    move.w [PART_SIZE,a0],d3
    cmp.w #SETTINGS_RESOURCE,d7
    bne IsNotText
    move.w d3,[a7]
    move.l d4,-[a7]
    move.l d6,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w d3,d0
    bra.w Return
    bra.w Return
    IsNotText:
    cmp.w #ICON_DETAILS_PART,d7
    bne IsNotDetails
    move.w d5,[a7]
    move.l d4,-[a7]
    move.l d6,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w d5,d0
    bra.w Return
    bra.w Return
    IsNotDetails:
    cmp.w #ICON_PICTURES_PART,d7
    bne IsNotPictures
    move.w d3,[a7]
    move.w d5,d0
    sub.w d0,[a7]
    move.l d4,d0
    clr.l d1
    move.w d5,d1
    add.l d1,d0
    move.l d0,-[a7]
    move.l d6,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w d3,d0
    sub.w d5,d0
    bra.w Return
    bra.w Return
    IsNotPictures:
    cmp.w #ICON_DETAILS_PART,d7
    blt IsResource
    cmp.w #DISK_RESOURCE_PART,d7
    bne.w Return
    IsResource:
    ; Each resource's variable says once that it is new.
    clr.w [Frame::IS_NEW,a6]
    tst.w d7
    bne TestDesktops
    cmpi.w #1,[IsAesResourceReady]
    bne TestDesktops
    move.w #1,[Frame::IS_NEW,a6]
    clr.w [IsAesResourceReady]
    TestDesktops:
    cmp.w #DESKTOP_RESOURCE,d7
    bne TestDisks
    cmpi.w #1,[IsDesktopResourceReady]
    bne TestDisks
    move.w #1,[Frame::IS_NEW,a6]
    clr.w [IsDesktopResourceReady]
    TestDisks:
    cmp.w #DISK_RESOURCE_PART,d7
    bne TestIfNew
    cmpi.w #1,[IsDiskResourceNew]
    bne TestIfNew
    move.w #1,[Frame::IS_NEW,a6]
    clr.w [IsDiskResourceNew]
    TestIfNew:
    tst.w [Frame::IS_NEW,a6]
    beq IsKnown

    ; A new one gets its addresses, and its array is kept.
    move.l d6,[ResourceOwner]
    move.l d4,[ResourceNow]
    move.w d3,[a7]
    move.l d4,-[a7]
    CallGem AttachResource
    addq.l #4,a7
    cmp.w #DESKTOP_RESOURCE,d7
    beq KeepArray
    cmp.w #DISK_RESOURCE_PART,d7
    bne KeepAesArray
    KeepArray:
    cmp.w #DESKTOP_RESOURCE,d7
    bne KeepDiskArray
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l d6,-[a7]
    move.l #KeptDesktopArray,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    bra FitIt
    KeepDiskArray:
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l d6,-[a7]
    move.l #KeptDiskArray,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    FitIt:
    move.l d6,[a7]
    CallGem FitResource
    bra IsPrepared
    KeepAesArray:
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l d6,-[a7]
    move.l #KeptAesArray,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    IsPrepared:
    bra.w Return
    IsKnown:
    cmp.w #DESKTOP_RESOURCE,d7
    bne.w IsNotDesktops
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l #KeptDesktopArray,-[a7]
    move.l d6,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7

    ; The Desktop's menu gets the size of the screen: its root and the next object, the menu's bar, and the object 7,
    ; which is the screen below it.
    clr.w [a7]
    move.l a6,-[a7]
    addi.l #Frame::MENU_TREE,[a7]
    CallGem GetDesktopResource
    addq.l #4,a7
    move.w [TextColumns],d0
    muls [LetterWidth],d0
    move.w d0,[Frame::SIZE,a6]
    clr.w [Frame::INDEX,a6]
    bra TestRoot
    NextRoot:
    move.w [Frame::INDEX,a6],d0
    muls #ScreenObject::SIZE,d0
    add.l [Frame::MENU_TREE,a6],d0
    add.l #ScreenObject::WIDTH,d0
    movea.l d0,a0
    move.w [Frame::SIZE,a6],[a0]
    addq.w #1,[Frame::INDEX,a6]
    TestRoot:
    cmpi.w #2,[Frame::INDEX,a6]
    blt NextRoot
    move.w [LetterHeight],d0
    muls #25,d0
    movea.l [Frame::MENU_TREE,a6],a1
    adda.l #ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    move.w [LetterHeight],d0
    addq.w #2,d0
    movea.l [Frame::MENU_TREE,a6],a1
    adda.l #ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    movea.l [Frame::MENU_TREE,a6],a0
    adda.l #7 * ScreenObject::SIZE + ScreenObject::WIDTH,a0
    move.w [Frame::SIZE,a6],[a0]
    move.w [LetterHeight],d0
    muls #24,d0
    movea.l [Frame::MENU_TREE,a6],a1
    adda.l #7 * ScreenObject::SIZE + ScreenObject::HEIGHT,a1
    move.w d0,[a1]
    bra Return
    IsNotDesktops:
    cmp.w #DISK_RESOURCE_PART,d7
    bne IsAes
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l #KeptDiskArray,-[a7]
    move.l d6,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    bra Return
    IsAes:
    move.w #GlobalArray::SIZE / 2,[a7]
    move.l #KeptAesArray,-[a7]
    move.l d6,-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc
