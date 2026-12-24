; retrocore: style=strict
;; TOS: THE BIOS'S PRINTER AND SERIAL PORT
;;
;; The picture's printing (Tos.Printing.asm) reaches the printer and the serial port by these routines, which go through
;; the system's vectors. Tos.asm describes the system as a whole.

;; Asks <prv_lsto>'s routine whether the printer is ready, for <PrintPicture>.
;; Out: d0 = -1 when it is, or 0
.proc GetPrinterStatus
    movem.l d3-d7/a3-a6,-[a7]
    suba.l a5,a5
    movea.l [prv_lsto,a5],a0
    jsr [a0]
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Gives a byte to <prv_lst>'s routine for the printer, for <PrintPicture>. The byte is on the stack twice: for that
;; routine, and for the one that a program may have put before it.
;; Out: d0 = 0 when the printer didn't answer
.proc PrintCharacter
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    movem.l d3-d7/a3-a6,-[a7]
    move.w d0,-[a7]
    move.w d0,-[a7]
    suba.l a5,a5
    movea.l [prv_lst,a5],a0
    jsr [a0]
    addq.w #4,a7
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Asks <prv_auxo>'s routine whether the serial port can take a byte, for <PrintPicture>.
;; Out: d0 = -1 when it can, or 0
.proc GetSerialStatus
    movem.l d3-d7/a3-a6,-[a7]
    suba.l a5,a5
    movea.l [prv_auxo,a5],a0
    jsr [a0]
    movem.l [a7]+,d3-d7/a3-a6
    rts
.endproc

;; Gives a byte to <prv_aux>'s routine for the serial port, for <PrintPicture>.
.proc SendCharacter
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    movem.l d3-d7/a3-a6,-[a7]
    move.w d0,-[a7]
    move.w d0,-[a7]
    suba.l a5,a5
    movea.l [prv_aux,a5],a0
    jsr [a0]
    addq.w #4,a7
    movem.l [a7]+,d3-d7/a3-a6

    rts
.endproc
