; retrocore: style=strict
;; TOS: THE ROUTINE FOR THE SHORT CALLS
;;
;; What runs for the instructions $F000 to $FFFF, by which the AES and the Desktop call their routines up to TOS 1.04.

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
