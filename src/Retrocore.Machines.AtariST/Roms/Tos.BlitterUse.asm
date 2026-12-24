; retrocore: style=strict
;; TOS: CHOOSING THE BLITTER
;;
;; The VDI draws with the blitter or without it. Tos.asm describes the system as a whole.

;; Has the VDI draw with the blitter or without it: chooses the ten routines from <DrawCharacterRoutine> on.
;; In: d0 = its bit 0 set for the blitter
;; Uses: d0, a0-a1
.proc SetBlitterUse
    move.w d0,[UsesBlitter]
    movea.l [PlainRoutines],a0
    btst #0,d0
    beq Choose
    movea.l [BlitterRoutines],a0
    Choose:
    lea [DrawCharacterRoutine],a1
    moveq #9,d0
    NextRoutine:
    move.l [a0]+,[a1]+
    dbf d0,NextRoutine
    rts
.endproc

;; Tells whether the VDI draws with the blitter.
;; Out: d0 = <UsesBlitter>
.proc GetBlitterUse
    move.w [UsesBlitter],d0
    rts
.endproc

;; The routines that use the blitter, in the order of the variables from <DrawCharacterRoutine> on.
WithBlitter:
    Long BlitCharacter
    Long BlitRowsUp
    Long BlitRowsDown
    Long BlitClearCells
    Long CopyWithBlitter
    Long BlitFastText
    Long BlitRectangle
    Long BlitVerticalLine
    Long BlitRow
    Long BlitText

;; The routines that do without it.
WithoutBlitter:
    Long DrawPlainCharacter
    Long MoveRowsUp
    Long MoveRowsDown
    Long ClearCellsWithoutBlitter
    Long CopyWithoutBlitter
    Long DrawPlainFastText
    Long FillPlainRectangle
    Long DrawPlainVerticalLine
    Long DrawPlainRow
    Long DrawText
