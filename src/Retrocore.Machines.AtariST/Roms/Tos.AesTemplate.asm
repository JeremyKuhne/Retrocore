; retrocore: style=strict
;; TOS: A TEXT IN ITS TEMPLATE
;;
;; How the text of a field gets into its template. Tos.asm describes the system as a whole.

;; Puts a text into the places of a template, from the left, or for a text that lies at the right from its end. A text
;; that starts with `@` is made empty.
;; In: a7 = the stack, with the return address; how the text lies, <EditedText::ALIGN>, a word; and the addresses of the
;;   text, the template and the room for the line
;; Uses: d0-d2, a0-a2
.proc FillTemplate
    .enum Frame
        LOCALS = -$C
        TEXT_END = -$C
        TEMPLATE_END = -8
        LINE_END = -4
        ALIGN = 8
        TEXT = $A
        TEMPLATE = $E
        LINE = $12
    .endenum
    ; D5: the text length. D6: the length. D7: the step.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #'@',[a0]
    bne MeasureThem
    .if TOS_VERSION < $102
    movea.l [Frame::TEXT,a6],a0
    .endif
    .if TOS_VERSION >= $206
    movea.l [Frame::TEXT,a6],a0
    .endif
    clr.b [a0]
    MeasureThem:
    movea.l [Frame::LINE,a6],a5
    movea.l [Frame::TEMPLATE,a6],a4
    movea.l [Frame::TEXT,a6],a3
    move.l [Frame::TEMPLATE,a6],[a7]
    CallGem MeasureText
    move.w d0,d6
    move.l [Frame::TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,d5
    .if TOS_VERSION = $205
    move.w #1,d7
    .else
    moveq #1,d7
    .endif
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    clr.b [a0]
    cmpi.w #1,[Frame::ALIGN,a6]
    bne SetEnds
    .if TOS_VERSION = $205
    move.w #-1,d7
    .else
    moveq #-1,d7
    .endif
    adda.w d6,a5
    subq.l #1,a5
    adda.w d6,a4
    subq.l #1,a4
    adda.w d5,a3
    subq.l #1,a3
    SetEnds:
    move.l a5,d0
    move.w d7,d1
    muls d6,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::LINE_END,a6]
    move.l a4,d0
    move.w d7,d1
    muls d6,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::TEMPLATE_END,a6]
    move.l a3,d0
    move.w d7,d1
    muls d5,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::TEXT_END,a6]
    bra TestIfDone
    NextCharacter:
    cmpi.b #'_',[a4]
    beq FillPlace
    move.b [a4],[a5]
    bra GoOn
    FillPlace:
    cmpa.l [Frame::TEXT_END,a6],a3
    beq LeavePlace
    move.b [a3],[a5]
    adda.w d7,a3
    bra GoOn
    LeavePlace:
    move.b #'_',[a5]
    GoOn:
    adda.w d7,a5
    adda.w d7,a4
    TestIfDone:
    cmpa.l [Frame::TEMPLATE_END,a6],a4
    bne NextCharacter
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
