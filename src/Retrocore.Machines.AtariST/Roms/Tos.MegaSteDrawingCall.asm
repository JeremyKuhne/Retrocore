; retrocore: style=strict
;; TOS 2.06: THE CALL OF A PROGRAM'S DRAWING ROUTINE
;;
;; How the AES calls a routine of a program that draws an object.

;; Calls the routine of an <OwnDrawing> with the address of its <DrawingRequest>.
;; In: a7 = the stack, with the return address, the routine's address, and that of the request
;; Out: d0 = the routine's answer
.proc CallWithRequest
    .enum Frame
        ROUTINE = 8
        REQUEST = $C
    .endenum
    link a6,#-4
    move.l [Frame::REQUEST,a6],-[a7]
    movea.l [Frame::ROUTINE,a6],a0
    jsr [a0]
    addq.l #4,a7
    unlk a6
    rts
.endproc
