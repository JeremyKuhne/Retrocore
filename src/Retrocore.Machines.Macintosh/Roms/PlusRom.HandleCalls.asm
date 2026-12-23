; retrocore: style=strict
;; Macintosh Plus and SE ROMs: calls that change blocks of data, and the calls of an object's routines ($415588-$4157B1
;; and $40FBB6-$40FDF3)
;;
;; <MungerRoutine> finds and replaces bytes in a block. The routines from <HandToHandRoutine> to <PtrAndHandRoutine>
;; copy blocks and add to them, and get their parameters in registers, as calls of the Operating System do. <CallMethod>
;; calls an object's routine.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls.

;; The frame of <MungerRoutine> and <MungeUsedBytes>, from A6.
.enum MungerCall
    LOCALS = -8
    ;; How many bytes the block had.
    BLOCK_BYTES = -8
    ;; How many bytes the block may have more than are used.
    SPARE = -4
    ;; How many bytes to put in.
    NEW_BYTES = 8
    ;; The address of those, or 0 to only find.
    NEW = 12
    ;; How many bytes to find, or less than 0 for all that follow.
    OLD_BYTES = 16
    ;; The address of those, or 0 to take whatever is there.
    OLD = 20
    ;; Where to start.
    START = 24
    ;; The block's handle.
    BLOCK = 28
    ;; The result of <MungerRoutine>, a long.
    RESULT = 32
    ;; Only for <MungeUsedBytes>: how many bytes more the block may have.
    SPARE_GIVEN = 32
    ;; Only for <MungeUsedBytes>: how many of the block's bytes are used.
    USED_BYTES = 36
    ;; The result of <MungeUsedBytes>, a long.
    SPARE_RESULT = 40
.endenum

;; What follows a call of <CallMethod> in a program: the last class that was called for, a word, and its routine, a
;; word, with the number of the entries less 1, a word, before them. Then come the entries, each a class and its
;; routine, with the highest class first.
.enum MethodTable
    ;; The last class.
    CLASS = 0
    ;; Its routine: with bit 0 set, how far it is from here, and else where its entry is in the jump table, from A5.
    ROUTINE = 2
    ;; The first of the entries.
    ENTRIES = 4
.endenum

;; Of <MethodTable::ROUTINE>, set if the routine is in the same segment.
NEAR_METHOD_BIT = 0

;; Finds bytes in a block, and replaces them: the Munger trap. The block becomes longer or shorter.
;; In: 4(a7) = how many bytes to put in, 8(a7) = their address, or 0 to only find, 12(a7) = how many bytes to find, or
;;   less than 0 for all that follow, 16(a7) = their address, or 0 to take what is at the start, 20(a7) = where to
;;   start, 24(a7) = the block's handle
;; Out: a7 = without the parameters, (a7) = the place after the new bytes, or where the old ones are if there were none
;;   to put in, or less than 0 if they weren't found, a long that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc MungerRoutine
    link a6,#MungerCall::LOCALS
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [MungerCall::BLOCK,a6],a2
    movea.l a2,a0
    Trap GetHandleSize
    move.l d0,d5
    move.l d0,[MungerCall::BLOCK_BYTES,a6]
    clr.l [MungerCall::SPARE,a6]
    bsr FindAndReplace
    move.l d2,[MungerCall::RESULT,a6]
    moveq #6 * 4,d1
    Done:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w d1,a7
    jmp [a0]
.endproc

;; Does the same for a block of which only a part is used, trap $A819: it is only made longer or shorter if it has to
;; be, and then with some bytes to spare.
;; In: 4(a7) to 27(a7) = as for <MungerRoutine>, 28(a7) = how many bytes to spare, a long, 32(a7) = how many of the
;;   block's bytes are used, a long
;; Out: a7 = without the parameters, (a7) = as for <MungerRoutine>
;; Keeps: d2-d7, a2-a6
.proc MungeUsedBytes
    link a6,#MungerCall::LOCALS
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [MungerCall::BLOCK,a6],a2
    movea.l a2,a0
    Trap GetHandleSize
    move.l d0,[MungerCall::BLOCK_BYTES,a6]
    move.l [MungerCall::USED_BYTES,a6],d5
    move.l [MungerCall::SPARE_GIVEN,a6],[MungerCall::SPARE,a6]
    bsr FindAndReplace
    move.l d2,[MungerCall::SPARE_RESULT,a6]
    moveq #8 * 4,d1
    bra MungerRoutine::Done
.endproc

;; Finds and replaces for both.
;; In: a6 = <MungerCall>'s frame, a2 = the block's handle, d5 = how many of its bytes are used
;; Out: d2 = the result, d0-d1 = changed, d3-d7 = changed, a0-a1 = changed, a3-a4 = changed
.proc FindAndReplace
    move.l [MungerCall::START,a6],d2
    movea.l [MungerCall::OLD,a6],a3
    movea.l [MungerCall::NEW,a6],a4
    move.l [MungerCall::OLD_BYTES,a6],d3
    beq.w Insert
    bpl OldKnown
    TakeRest:
    move.l d5,d3
    sub.l d2,d3

    ; If fewer bytes follow than those to find, they have to be the same as the first of those.
    OldKnown:
    move.l d5,d0
    sub.l d3,d0
    blt NotFound
    sub.l d2,d0
    blt TakeRest
    move.l a3,d0
    beq Replace
    move.l [a2],d6
    move.l d5,d7
    sub.l d3,d7
    add.l d6,d7
    add.l d2,d6
    TryPlace:
    move.l d3,d1
    subq.l #1,d1
    movea.l d6,a0
    movea.l a3,a1
    CompareNext:
    cmp.l d6,d7
    bcs NotFound
    cmpm.b [a0]+,[a1]+
    bne NextPlace
    dbf d1,CompareNext
    move.l d6,d2
    sub.l [a2],d2
    bra Found
    NextPlace:
    addq.l #1,d6
    bra TryPlace
    NotFound:
    moveq #-1,d2
    bra End

    ;; Moves bytes, if there are any and they aren't there already.
    ;; In: a0 = from, a1 = to, d0 = how many, a long
    ;; Out: d0 = 0
    MoveBytes:
    cmpa.l a0,a1
    beq NothingToDo
    subq.l #1,d0
    ble OneOrNone

    ; A single byte needs no call.
    addq.l #1,d0
    Trap BlockMove
    rts
    OneOrNone:
    blt NothingToDo
    move.b [a0],[a1]
    NothingToDo:
    moveq #0,d0
    rts

    ;; Makes the block longer or shorter, if it has to be.
    ;; In: d0 = how many bytes will be used, a long, a0 = the block's handle
    ;; Out: d0 = 0 or an error, and the zero flag for it
    Resize:
    move.l d0,-[a7]
    sub.l [MungerCall::BLOCK_BYTES,a6],d0
    beq KeepSize
    bgt SetSize
    neg.l d0
    cmp.l [MungerCall::SPARE,a6],d0
    bgt SetSize
    KeepSize:
    addq.w #4,a7
    bra NothingToDo
    SetSize:
    move.l [a7]+,d0
    add.l [MungerCall::SPARE,a6],d0
    Trap SetHandleSize
    rts
    Found:
    move.l a4,d0
    beq End
    Replace:
    move.l [MungerCall::NEW_BYTES,a6],d4
    bne Exchange

    ; Nothing to put in: what follows moves down.
    move.l d5,d0
    sub.l d3,d0
    move.l d0,d5
    sub.l d2,d0
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a1,a0
    adda.l d3,a0
    bsr MoveBytes
    movea.l a2,a0
    move.l d5,d0
    bsr Resize
    End:
    bra Return

    ; Nothing to find: what follows moves up.
    Insert:
    move.l [MungerCall::NEW_BYTES,a6],d4
    beq Return
    move.l d5,d0
    add.l d4,d0
    movea.l a2,a0
    bsr Resize
    bne Return
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a1,a0
    adda.l d4,a1
    move.l d5,d0
    sub.l d2,d0
    bsr MoveBytes
    CopyNew:
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a4,a0
    move.l d4,d0
    bsr.w MoveBytes
    add.l d4,d2
    Return:
    rts

    ; Makes the block longer before the move, but shorter after it.
    Exchange:
    move.l d4,d1
    sub.l d3,d1
    beq CopyNew
    bgt SizeFirst
    bsr MoveRest
    SizeFirst:
    movea.l a2,a0
    move.l d5,d0
    add.l d1,d0
    bsr.w Resize
    bne Return
    tst.l d1
    bmi CopyNew
    bsr MoveRest
    bra CopyNew

    ;; Moves what follows the old bytes to where the new ones will end.
    ;; In: a2 = the block's handle, d2 = where the old bytes are, d3 = how many there are, d4 = how many new ones,
    ;;   d5 = how many were used
    MoveRest:
    movea.l [a2],a1
    adda.l d2,a1
    movea.l a1,a0
    adda.l d3,a0
    adda.l d4,a1
    move.l d5,d0
    sub.l d3,d0
    sub.l d2,d0
    bra.w MoveBytes
.endproc

;; Copies a block: the HandToHand trap.
;; In: a0 = the block's handle
;; Out: a0 = the copy's handle, d0 = 0 or an error, d1 = the block's length, a1 = the block's handle, d2 = changed. In
;;   the Macintosh SE D1 is the same as D0, and A1 as A0
;; Keeps: d3-d7, a2-a6
.proc HandToHandRoutine
    .if SE_ROM
    Trap HGetState
    move.b d0,-[a7]
    .else
    move.b [a0],-[a7]
    .endif
    move.l a0,-[a7]

    ; It can't be purged meanwhile. Its flags are put back at the end.
    .if SE_ROM
    Trap HNoPurge
    .else
    bclr #PURGEABLE_BIT,[a0]
    .endif
    movea.l a0,a1
    Trap GetHandleSize
    tst.l d0
    bmi Restore
    move.l d0,d1
    Trap NewHandle
    movea.l [a1],a1
    bsr PtrToHandRoutine::CopyIfMade
    Restore:
    .if SE_ROM
    move.l d0,d1
    movea.l a0,a1
    movea.l [a7]+,a0
    move.b [a7]+,d0
    Trap HSetState
    move.l d1,d0
    movea.l a1,a0
    .else
    movea.l [a7]+,a1
    move.b [a7]+,[a1]
    .endif
    rts
.endproc

;; Copies bytes to a block that exists: the PtrToXHand trap.
;; In: a0 = the bytes, d0 = how many, a long, a1 = the block's handle
;; Out: a0 = the block's handle, d0 = 0 or an error, d1 = how many, a1 = changed, d2 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrToXHandRoutine
    exg a0,a1
    move.l d0,d1
    Trap SetHandleSize
    bra PtrToHandRoutine::CopyIfMade
.endproc

;; Copies bytes to a new block: the PtrToHand trap.
;; In: a0 = the bytes, d0 = how many, a long
;; Out: a0 = the new block's handle, d0 = 0 or an error, d1 = how many, a1 = changed, d2 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrToHandRoutine
    movea.l a0,a1
    move.l d0,d1
    Trap NewHandle

    ;; Copies bytes to a block's start, if the block could be made.
    ;; In: zero = set if it was made, a0 = its handle, a1 = the bytes, d1 = how many
    CopyIfMade:
    bne Done
    moveq #0,d2

    ;; Copies them to a place in it.
    ;; In: d2 = the place, a long
    CopyAfter:
    move.l a0,-[a7]
    movea.l [a0],a0
    adda.l d2,a0
    exg a0,a1
    move.l d1,d0
    Trap BlockMove
    movea.l [a7]+,a0
    Done:
    rts
.endproc

;; Adds a block's bytes to the end of another block: the HandAndHand trap.
;; In: a0 = the first block's handle, a1 = the other block's handle
;; Out: a0 = the other block's handle, d0 = 0 or an error, d1 = the first one's length, d2 = the other one's length
;;   before, a1 = the first block's handle. In the Macintosh SE D1 is the same as D0, and A1 as A0
;; Keeps: d3-d7, a2-a6
.proc HandAndHand
    .if SE_ROM
    Trap HGetState
    move.b d0,-[a7]
    .else
    move.b [a0],-[a7]
    .endif
    move.l a0,-[a7]
    .if SE_ROM
    Trap HNoPurge
    .else
    bclr #PURGEABLE_BIT,[a0]
    .endif
    Trap GetHandleSize
    tst.l d0
    bmi HandToHandRoutine::Restore
    move.l d0,d1
    exg a1,a0
    Trap GetHandleSize
    move.l d0,d2
    bmi HandToHandRoutine::Restore
    add.l d1,d0
    Trap SetHandleSize
    bne HandToHandRoutine::Restore
    movea.l [a1],a1
    bsr PtrToHandRoutine::CopyAfter
    bra HandToHandRoutine::Restore
.endproc

;; Adds bytes to the end of a block: the PtrAndHand trap.
;; In: a0 = the bytes, d0 = how many, a long, a1 = the block's handle
;; Out: a0 = the block's handle, d0 = 0 or an error, d1 = how many, d2 = the block's length before, a1 = changed
;; Keeps: d3-d7, a2-a6
.proc PtrAndHandRoutine
    move.l d0,d1
    exg a1,a0
    Trap GetHandleSize
    move.l d0,d2
    add.l d1,d0
    Trap SetHandleSize
    bne PtrToHandRoutine::Done
    bra PtrToHandRoutine::CopyAfter
.endproc

;; Calls an object's routine for a program that was written in Object Pascal, trap $A9F8. The object starts with the
;; number of its class, a word. If its class has no such routine, the class that it comes from is looked at, and so on
;; (<ClassTable>).
;; In: (a7) = the table that follows the call in the program: how many entries there are less 1, a word, and then a
;;   <MethodTable>, 8(a7) = the object's handle
;; Out: a7 = the program's return address, over the parameters
.proc CallMethod
    movea.l [a7]+,a0
    movea.l [4,a7],a1
    movea.l [a1],a1

    ; The object is often of the same class as the last time.
    move.w [a1],d0
    move.w [a0]+,d1
    cmp.w [a0],d0
    bne NewClass
    GoThere:
    move.w [MethodTable::ROUTINE,a0],d0
    bclr #NEAR_METHOD_BIT,d0
    .if SE_ROM
    bne NearMethod
    .else
    beq InJumpTable
    jmp [MethodTable::ROUTINE,a0,d0.w]
    .endif
    InJumpTable:
    jmp [0,a5,d0.w]
    .if SE_ROM
    NearMethod:
    jmp [MethodTable::ROUTINE,a0,d0.w]
    .endif
    NewClass:
    move.w d0,[a0]
    .if SE_ROM
    move.l a0,d2

    ; The object's own class first, among all the entries.
    NextOfList:
    addq.l #4,a0
    cmp.w [a0],d0
    dbcc d1,NextOfList
    beq Found
    .endif
    movea.l [ClassTable].w,a1
    movea.l [a1],a1
    .if SE_ROM
    bra GetParent
    .else
    move.l a0,d2
    .endif
    NextEntry:
    addq.l #4,a0
    Compare:
    cmp.w [a0],d0
    dbcc d1,NextEntry
    .if SE_ROM
    beq Found
    .else
    beq.w Found
    .endif

    ; The entries are in order, so the search for the class before goes on from here.
    .if SE_ROM
    GetParent:
    .endif
    move.w [0,a1,d0.w],d0
    bne Compare
    movea.l d2,a1
    clr.l [a1]
    movea.l [MissingMethod].w,a1
    jmp [a1]
    Found:
    movea.l d2,a1
    move.w [2,a0],[MethodTable::ROUTINE,a1]
    bra GoThere
.endproc
