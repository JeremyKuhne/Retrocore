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
    .if TOS_VERSION >= $200
    suba.w #$358,a0
    .else
    suba.l #$358,a0
    .endif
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
    .if TOS_VERSION >= $206
    move.l #$5C580000,[RenewedPath + 2] ; `\X`
    .else
    move.l #$5C5C5800,[RenewedPath + 2] ; `\\X`
    .endif
    .if TOS_VERSION >= $200
    move.l [hdv_bpb].w,[KeptParametersRoutine]
    move.l [hdv_mediach].w,[KeptMediaRoutine]
    move.l [hdv_rw].w,[KeptSectorsRoutine]
    move.l #TellRenewedParameters,[hdv_bpb].w
    move.l #TellRenewedMedia,[hdv_mediach].w
    move.l #RefuseSectors,[hdv_rw].w
    .else
    suba.l a0,a0
    move.l [hdv_bpb,a0],[KeptParametersRoutine]
    move.l [hdv_mediach,a0],[KeptMediaRoutine]
    move.l [hdv_rw,a0],[KeptSectorsRoutine]
    move.l #TellRenewedParameters,[hdv_bpb,a0]
    move.l #TellRenewedMedia,[hdv_mediach,a0]
    move.l #RefuseSectors,[hdv_rw,a0]
    .endif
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
    .if TOS_VERSION >= $200
    cmpi.l #TellRenewedParameters,[hdv_bpb].w
    .else
    cmpi.l #TellRenewedParameters,[hdv_bpb,a0]
    .endif
    bne Return
    moveq #1,d0
    .if TOS_VERSION >= $200
    move.l [KeptParametersRoutine],[hdv_bpb].w
    move.l [KeptMediaRoutine],[hdv_mediach].w
    move.l [KeptSectorsRoutine],[hdv_rw].w
    .else
    move.l [KeptParametersRoutine],[hdv_bpb,a0]
    move.l [KeptMediaRoutine],[hdv_mediach,a0]
    move.l [KeptSectorsRoutine],[hdv_rw,a0]
    .endif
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
    .if TOS_VERSION >= $200
    move.l [KeptParametersRoutine],[hdv_bpb].w
    move.l [KeptMediaRoutine],[hdv_mediach].w
    move.l [KeptSectorsRoutine],[hdv_rw].w
    .else
    suba.l a0,a0
    move.l [KeptParametersRoutine],[hdv_bpb,a0]
    move.l [KeptMediaRoutine],[hdv_mediach,a0]
    move.l [KeptSectorsRoutine],[hdv_rw,a0]
    .endif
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
;; For another drive the versions before 2.06 go on with the BIOS's routine for <hdv_mediach>, not with the one for
;; <hdv_rw>.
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
    .if TOS_VERSION >= $206
    movea.l [KeptSectorsRoutine],a0
    .else
    movea.l [KeptMediaRoutine],a0
    .endif
    jmp [a0]
.endproc
