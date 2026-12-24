; retrocore: style=strict
;; TOS: THE START OF THE LINE-A ROUTINES
;;
;; How a program gets to the line-A routines, which draw for it without the VDI's arrays. Tos.asm describes the system
;; as a whole.

;; The line-A routines: the processor comes here for an instruction whose first hexadecimal digit is $A. The last three
;; digits are the routine's number, and one above 15 does nothing.
;; In: a7 = the exception's stack: the status register, and the address of the instruction
;; Out: d0-d2, a0-a2 = as the routine leaves them
.proc LineATrap
    .enum Frame
        RETURN = 2
    .endenum
    movea.l [Frame::RETURN,a7],a1
    move.w [a1],d2
    and.w #$0FFF,d2
    addq.l #2,a1
    move.l a1,[Frame::RETURN,a7]
    cmp.w #15,d2
    bhi Return
    lsl.w #2,d2
    movea.l [LineARoutines,pc,d2.w],a1
    movem.l d3-d7/a3-a5,-[a7]
    jsr [a1]
    movem.l [a7]+,d3-d7/a3-a5
    Return:
    rte
.endproc

;; The line-A routine 0: answers with the addresses of the variables, fonts and routines.
;; Out: d0 = the address of <ScreenPlanes>, from which the documents count the variables; a0 = the same; a1 =
;;   <LineAFonts>; a2 = <LineARoutines>
.proc GetLineA
    lea [ScreenPlanes],a0
    move.l a0,d0
    lea [LineAFonts],a1
    lea [LineARoutines],a2
    rts
.endproc

;; The line-A routines 0 to 15.
LineARoutines:
    Long GetLineA
    Long PutPixel
    Long GetPixel
    Long DrawLine
    Long DrawRow
    Long DrawRectangle
    Long DrawPolygonRow
    Long CopyBits
    Long DrawCharacter
    Long ShowPointerCall
    Long HidePointer
    Long SetPointerForm
    Long UndrawPointer
    Long DrawPointer
    Long CopyRaster
    Long FillContour

;; The headers of the three fonts, and 0 after them.
LineAFonts:
    Long Font6x6
    Long Font8x8
    Long Font8x16
    Long 0

;; <FillAbort> for the VDI's own contour fill: goes on.
;; Out: d0 = 0
.proc NeverAbort
    moveq #0,d0
    rts
.endproc
