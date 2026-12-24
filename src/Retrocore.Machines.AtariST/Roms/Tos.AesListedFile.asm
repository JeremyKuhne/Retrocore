; retrocore: style=strict
;; TOS: A LINE OF THE DESKTOP'S WINDOW
;;
;; The step from the AES to the Desktop's own drawing of a file's line. Tos.asm describes the system as a whole.

;; Draws a file's line of text, for the VDI's stack is too small for that: calls <DrawFileText>, or up to TOS 1.02
;; `DrawFileLine`, with the stack at <CallStack>.
;; In: a7 = the stack, with the return address and the address of the <DrawingRequest>
;; Out: d0 = what that routine says
.proc DrawListedFile
    .enum Frame
        REQUEST = 4
    .endenum
    move.l [Frame::REQUEST,a7],d0
    move.l a7,[StackBeforeDrawing]
    movea.l [CallStack],a7
    move.l d0,-[a7]
    .if TOS_VERSION < $104
    jsr [DrawFileLine]
    .else
    jsr [DrawFileText]
    .endif
    movea.l [StackBeforeDrawing],a7
    rts
.endproc
