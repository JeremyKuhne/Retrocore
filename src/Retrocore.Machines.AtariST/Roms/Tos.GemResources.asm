; retrocore: style=strict
;; TOS: THE RESOURCES OF THE AES AND THE DESKTOP
;;
;; The resources of the AES and the Desktop, which are in the ROM and copied to the memory. Tos.asm describes the system
;; as a whole.

;; Changes to the resource of the AES or to that of the Desktop, or copies the text of the ROM's DESKTOP.INF. A resource
;; is prepared when it is chosen for the first time.
;; In: a7 = the stack, with the return address, a word, 0 for the AES's, 1 for the Desktop's, or 3 for the text, and the
;;   address of the program's <GlobalArray>, or for the text that for the copy
;; Out: d0 = for the text, its length
;; Uses: d1-d2, a0-a2
.proc ChooseResource
    .enum Frame
        LOCALS = -2
        SIZE = -2
        KIND = 8
        ADDRESS = $A
    .endenum
    ; D6: whether it is new. D7: the address.
    link a6,#Frame::LOCALS
    movem.l d5-d7,-[a7]
    move.l [Frame::ADDRESS,a6],d7
    cmpi.w #3,[Frame::KIND,a6]
    bne ForResource
    move.w [SettingsSize],[a7]
    move.l [RomSettings],-[a7]
    move.l d7,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.w [SettingsSize],d0
    bra.w Return
    ForResource:
    move.l d7,[ResourceOwner]
    moveq #1,d6
    tst.w [Frame::KIND,a6]
    bne ForDesktop
    tst.w [IsAesResourceReady]
    beq AesIsNew
    clr.w d6
    bra TakeAes
    AesIsNew:
    move.w #1,[IsAesResourceReady]
    TakeAes:
    move.l [AesResource],[ResourceNow]
    move.w [AesResourceSize],[Frame::SIZE,a6]
    bra SetIt
    ForDesktop:
    tst.w [IsDesktopResourceReady]
    beq DesktopIsNew
    clr.w d6
    bra TakeDesktop
    DesktopIsNew:
    move.w #1,[IsDesktopResourceReady]
    TakeDesktop:
    move.l [DesktopResource],[ResourceNow]
    move.w [DesktopResourceSize],[Frame::SIZE,a6]
    SetIt:
    movea.l d7,a0
    adda.l #GlobalArray::RESOURCE,a0
    move.l [ResourceNow],[a0]
    movea.l d7,a0
    adda.l #GlobalArray::RESOURCE_BYTES,a0
    move.w [Frame::SIZE,a6],[a0]
    tst.w d6
    beq Return
    move.w [Frame::SIZE,a6],[a7]
    move.l [ResourceNow],-[a7]
    CallGem AttachResource
    addq.l #4,a7
    move.l d7,[a7]
    CallGem FitResource
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Gives the resources' memory back.
;; Uses: d0-d2, a0-a2
.proc FreeResources
    link a6,#-4
    move.l [ResourceMemory],[a7]
    CallGem CallMfree, CallMfree2
    clr.l [AesResource]
    clr.l [DesktopResource]
    ReturnGem 0
.endproc

;; Copies the ROM's resources to memory, and marks them as not prepared. Without memory for them it shows a text and
;; waits for a key.
;; Uses: d0-d2, a0-a2
.proc CopyResources
    link a6,#-$12
    movem.l d7/a5,-[a7]
    movea.l #RomResourceData,a5
    clr.l d0
    move.w [RomResources::END,a5],d0
    move.l d0,[a7]
    CallGem CallMalloc
    move.l d0,[ResourceMemory]
    tst.l [ResourceMemory]
    bne CopyThem
    move.l #NoResourceMemory,[a7]
    move.w #CALL_PRINT_LINE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    WaitForKey:
    move.w #2,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    CallGem AskBios
    addq.l #2,a7
    tst.w d0
    beq WaitForKey
    BranchOver bra, Return
    CopyThem:
    move.w [RomResources::END,a5],[a7]
    move.l #RomResourceData,-[a7]
    move.l [ResourceMemory],-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    movea.l [ResourceMemory],a5
    move.l [ResourceMemory],d0
    add.l #$A,d0
    move.l d0,[AesResource]
    clr.l d0
    move.w [a5],d0
    add.l [ResourceMemory],d0
    move.l d0,[DesktopResource]
    clr.l d0
    move.w [RomResources::SETTINGS,a5],d0
    add.l [ResourceMemory],d0
    move.l d0,[RomSettings]
    move.w [a5],[AesResourceSize]
    move.w [RomResources::SETTINGS,a5],d0
    sub.w [a5],d0
    move.w d0,[DesktopResourceSize]
    move.w [RomResources::END,a5],d0
    sub.w [RomResources::SETTINGS,a5],d0
    move.w d0,[SettingsSize]
    clr.w [IsDesktopResourceReady]
    clr.w [IsAesResourceReady]
    Return:
    ReturnGem SAVED_A5
.endproc
