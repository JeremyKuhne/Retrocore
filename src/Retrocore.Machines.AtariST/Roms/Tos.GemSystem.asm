; retrocore: style=strict
;; TOS: WHAT THE AES AND THE DESKTOP NEED OF THE SYSTEM
;;
;; What the AES and the Desktop need of the rest of the system: calls of the BIOS and the XBIOS, the mouse pointer's
;; shape, a way to make GEMDOS forget a disk, the resources, and up to TOS 1.04 the routine for the instructions
;; $F000 to $FFFF.

;; Calls the BIOS. The return address is kept in memory for that time, so the BIOS sees its own arguments on the stack.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskBios
    move.l [a7]+,[AskBiosReturn]
    trap #13
    move.l [AskBiosReturn],-[a7]
    rts
.endproc

;; Calls the XBIOS, in the same way.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskXbios
    move.l [a7]+,[AskXbiosReturn]
    trap #14
    move.l [AskXbiosReturn],-[a7]
    rts
.endproc

;; Keeps the mouse pointer's shape for <RestoreMouseShape>.
;; Uses: d0-d2, a0-a2
.proc KeepMouseShape
    .dbyt $A000 ; the VDI's call that tells the address of its variables
    suba.l #$358,a0
    move.l a0,[KeptMouseShape]
    lea [KeptShape],a1
    move.w #36,d0
    NextWord:
    move.w [a0]+,[a1]+
    dbf d0,NextWord
    rts
.endproc

;; Gives the mouse pointer its shape from before <KeepMouseShape> back.
;; Uses: d0, a0-a1
.proc RestoreMouseShape
    lea [KeptShape],a0
    movea.l [KeptMouseShape],a1
    move.w #36,d0
    NextWord:
    move.w [a0]+,[a1]+
    dbf d0,NextWord
    clr.l [KeptMouseShape]
    rts
.endproc

;; Makes GEMDOS forget what it keeps of the disk in a drive. For this time it takes the place of the BIOS's routines for
;; disks, and says that the disk has changed, while a file is opened that doesn't matter.
;; In: a7 = the stack, with the return address and the drive, 0 for A, a word
;; Out: d0 = 1 when GEMDOS hasn't asked for the parameters of the disk and the routines were put back here, or 0
;; Uses: d1-d2, a0-a2
.proc RenewDisk
    .enum Frame
        DRIVE = 4
    .endenum
    move.w [Frame::DRIVE,a7],d0
    move.w d0,[RenewedDrive]
    add.b #'A',d0
    move.b d0,[RenewedPath]
    move.b #':',[RenewedPath + 1]
    move.l #$5C5C5800,[RenewedPath + 2] ; `\\X`
    suba.l a0,a0
    move.l [hdv_bpb,a0],[KeptParametersRoutine]
    move.l [hdv_mediach,a0],[KeptMediaRoutine]
    move.l [hdv_rw,a0],[KeptSectorsRoutine]
    move.l #TellRenewedParameters,[hdv_bpb,a0]
    move.l #TellRenewedMedia,[hdv_mediach,a0]
    move.l #RefuseSectors,[hdv_rw,a0]
    move.w #0,-[a7]
    move.l #RenewedPath,-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    trap #1
    addq.w #8,a7
    tst.l d0
    bmi TestIfAsked
    move.w d0,-[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    trap #1
    addq.w #4,a7
    TestIfAsked:
    moveq #0,d0
    cmpi.l #TellRenewedParameters,[hdv_bpb,a0]
    bne Return
    moveq #1,d0
    move.l [KeptParametersRoutine],[hdv_bpb,a0]
    move.l [KeptMediaRoutine],[hdv_mediach,a0]
    move.l [KeptSectorsRoutine],[hdv_rw,a0]
    Return:
    rts
.endproc

;; <hdv_bpb>'s routine during <RenewDisk>. When it is asked for that drive, it puts the BIOS's routines back, and goes
;; on with them.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = what the BIOS's routine answers: the address of the <Bpb>, or 0
;; Uses: d1-d2, a0-a2
.proc TellRenewedParameters
    .enum Frame
        DRIVE = 4
    .endenum
    move.w [RenewedDrive],d0
    cmp.w [Frame::DRIVE,a7],d0
    bne AskOldRoutine
    suba.l a0,a0
    move.l [KeptParametersRoutine],[hdv_bpb,a0]
    move.l [KeptMediaRoutine],[hdv_mediach,a0]
    move.l [KeptSectorsRoutine],[hdv_rw,a0]
    AskOldRoutine:
    movea.l [KeptParametersRoutine],a0
    jmp [a0]
.endproc

;; <hdv_mediach>'s routine during <RenewDisk>: says that the disk has changed.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = 2 for the drive, or what the BIOS's routine answers
;; Uses: d1-d2, a0-a2
.proc TellRenewedMedia
    .enum Frame
        DRIVE = 4
    .endenum
    move.w [RenewedDrive],d0
    cmp.w [Frame::DRIVE,a7],d0
    bne AskOldRoutine
    moveq #2,d0
    rts
    AskOldRoutine:
    movea.l [KeptMediaRoutine],a0
    jmp [a0]
.endproc

;; <hdv_rw>'s routine during <RenewDisk>: says that the disk has changed.
;;
;; For another drive it goes on with the BIOS's routine for <hdv_mediach>, not with the one for <hdv_rw>.
;; In: a7 = the stack, with the return address and the arguments of `Rwabs`
;; Out: d0 = the error for a changed disk, -14, for the drive
;; Uses: d1-d2, a0-a2
.proc RefuseSectors
    .enum Frame
        DRIVE = $E
    .endenum
    move.w [RenewedDrive],d0
    cmp.w [Frame::DRIVE,a7],d0
    bne AskOldRoutine
    moveq #-$E,d0
    rts
    AskOldRoutine:
    movea.l [KeptMediaRoutine],a0
    jmp [a0]
.endproc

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

;; Tells how many words of the AES's memory to clear, less 1.
;; Out: d0 = the number, a word
;; Uses: d1-d2, a0-a2
.proc MeasureGemMemory
    link a6,#-4
    move.w #$1992,d0
    ReturnGem 0
.endproc

.if TOS_VERSION < $106
;; The routine for the instructions $F000 to $FFFF, which Tos.GemCalls.asm describes. It runs from memory, where
;; <LineFVector> leads, because it changes one of its own instructions.
;; In: a7 = the stack, with the 68000's exception frame, and after an even word what the caller has put there
;; Uses: d1-d2, a0
.proc GemCallTrap
    move.w [a7]+,d2
    movea.l [a7]+,a0
    move.w [a0]+,d1
    btst #0,d1
    bne ReturnFromGem
    move d2,sr
    move.l a0,-[a7]
    andi.w #$FFF,d1
    movea.l #GemCalls,a0
    movea.l [0,a0,d1.w],a0
    jmp [a0]
    ReturnFromGem:
    andi.w #$FFE,d1
    beq LeaveFrame
    lsl.w #2,d1
    ori #$700,sr
    lea [Registers,pc],a0
    move.w d1,[a0]
    addq.l #4,a7
    .dbyt $4CDF
    Registers:
    .dbyt $0000
    LeaveFrame:
    move d2,sr
    unlk a6
    rts
.endproc
.endif
