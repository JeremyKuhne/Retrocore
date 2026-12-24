; retrocore: style=strict
;; TOS: THE VDI'S START
;;
;; How a program gets to the VDI. Tos.LineATrap.asm has the way to the line-A routines. Tos.asm describes the system as
;; a whole.

.if TOS_VERSION < $102

;; The VDI, which GEMDOS's trap #2 comes to. It keeps the addresses of the call's five arrays, copies the points, as the
;; call changes them, and runs the call.
;; In: d1 = the address of five longs: the addresses of the control array, the words given, the points given, the words
;;   answered and the points answered
;; Out: d0 = <AnswersSizes>
.proc VdiTrap
    movem.l d1-d7/a0-a6,-[a7]
    movea.l d1,a0
    lea [CallControl],a1
    move.l [0,a0],[a1]+
    move.l [4,a0],[a1]+
    move.l #CallPoints,[a1]+
    move.l [$C,a0],[a1]+
    move.l [$10,a0],[a1]+
    movea.l [0,a0],a1
    move.w [2,a1],d0
    move.w d0,-[a7]
    beq Run
    asl.w #1,d0
    cmpi.w #$100,d0
    bls TestEnd
    move.w #$100,d0
    move.w #$80,[2,a1]
    TestEnd:
    subq.w #1,d0
    movea.l [8,a0],a0
    movea.l #CallPoints,a1
    CopyWord:
    move.w [a0]+,[a1]+
    dbf d0,CopyWord
    Run:
    jsr [RunVdi]
    movea.l [CallControl],a0
    move.w [a7]+,[ControlArray::INPUT_POINTS,a0]
    movem.l [a7]+,d1-d7/a0-a6
    move.w [AnswersSizes],d0
    rts
.endproc

.else

;; The VDI, which GEMDOS's trap #2 comes to. It keeps the addresses of the call's five arrays, copies the points, as the
;; call changes them, and runs the call.
;; In: d1 = the address of five longs: the addresses of the control array, the words given, the points given, the words
;;   answered and the points answered
;; Out: d0 = <AnswersSizes>
.proc VdiTrap
    movem.l d1-d7/a0-a6,-[a7]
    movea.l d1,a0
    lea [CallControl],a1
    lea [CallPoints],a3

    ; The points' address becomes that of the copy, <CallPoints>.
    movea.l [a0]+,a2
    move.l a2,[a1]+
    move.l [a0]+,[a1]+
    movea.l [a0]+,a4
    move.l a3,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+ ; <PointOutput>

    ; No more than <MOST_POINTS> are copied. The program's own number is changed meanwhile, and gets back its value
    ; after the call.
    move.w [2,a2],d0
    move.w d0,-[a7]
    beq Run
    .if TOS_VERSION < $104
    add.w d0,d0
    move.w #MOST_POINTS * 2,d1
    cmp.w d1,d0
    bls TestEnd
    move.w d1,d0
    move.w #MOST_POINTS,[2,a2]
    bra TestEnd
    CopyWord:
    move.w [a4]+,[a3]+
    TestEnd:
    dbf d0,CopyWord
    .else
    move.w #MOST_POINTS,d1
    cmp.w d1,d0
    ble CopyPoints
    move.w d1,d0
    move.w d1,[2,a2]

    ; A long for each point: first those that are left when the number is divided by eight, and then eight at a time.
    CopyPoints:
    move.w d0,d1
    asr.w #3,d0
    andi.w #7,d1
    add.w d1,d1
    neg.w d1
    jmp [TestEnd,pc,d1.w]
    CopyEight:
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    move.l [a4]+,[a3]+
    TestEnd:
    dbf d0,CopyEight
    .endif
    Run:
    jsr [RunVdi]
    movea.l [CallControl],a0
    move.w [a7]+,[ControlArray::INPUT_POINTS,a0]
    movem.l [a7]+,d1-d7/a0-a6
    move.w [AnswersSizes],d0
    rts
.endproc

.endif
