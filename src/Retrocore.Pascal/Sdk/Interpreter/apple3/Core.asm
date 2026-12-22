; retrocore: style=strict
;; Helpers the handlers share: big operands, static links and the heap's directory.

;; Reads a big operand: one byte for 0-127, or two, high byte first, when the first has bit 7 set.
;; In: Y = the operand's offset from <InstructionPointer>
;; Out:
;;   Offset = the operand times 2, the byte offset of the word it numbers
;;   InstructionPointer = one more when the operand took two bytes, so the caller's <Fetch::Skip2> or <Fetch::Skip3>
;;     steps over both
;; Keeps: X, Y
.proc GetBig
    ; One byte or two?
    lda (InstructionPointer),y
    bpl OneByte

    ; Two: keep the first as the high byte, and step InstructionPointer on to the second.
    sta Offset+1
    inc InstructionPointer
    bne LowByte
    inc InstructionPointer+1

    ; Double the operand; doubling drops the first byte's bit 7.
    LowByte:
    lda (InstructionPointer),y
    asl a
    sta Offset
    rol Offset+1
    rts

    ; One: double it.
    OneByte:
    asl a
    sta Offset
    lda #0
    sta Offset+1
    rts
.endproc

;; Finds the mark stack frame of the procedure X lexical levels out from the current one, by following static links up
;; from <LocalFrame>.
;; In: X = how many levels out
;; Out: Frame = that procedure's frame
.proc FindFrame

    ;; The static link's low byte, kept while <Frame>'s high byte changes.
    LinkLow = Pointer

    ; Start at the current procedure.
    lda LocalFrame
    sta Frame
    lda LocalFrame+1
    sta Frame+1
    lda XBytes+LocalFrame+1
    sta XBytes+Frame+1
    cpx #0
    beq Done

    ; Follow one static link a level.
    NextLevel:
    ldy #MarkStack::STATIC_LINK
    lda (Frame),y
    sta LinkLow
    iny
    lda (Frame),y
    sta Frame+1
    lda LinkLow
    sta Frame
    dex
    bne NextLevel

    Done:
    rts
.endproc

;; Gives the heap back down to the directory SYSTEM.PASCAL read onto it, if there is one, to make room for the
;; stack.
;; Out: HeapTop = <SyscomRecord::DIRECTORY> when it was set, and <SyscomRecord::DIRECTORY> = 0
;; Keeps: X
.proc FreeDirectory
    ; Is there a directory?
    ldy #SyscomRecord::DIRECTORY
    lda (SyscomPointer),y
    bne Free
    iny
    lda (SyscomPointer),y
    bne Free
    rts

    ; Put HeapTop back where the directory starts, and forget it.
    Free:
    ldy #SyscomRecord::DIRECTORY
    lda (SyscomPointer),y
    sta HeapTop
    lda #0
    sta (SyscomPointer),y
    iny
    lda (SyscomPointer),y
    sta HeapTop+1
    lda #0
    sta (SyscomPointer),y
    rts
.endproc
