; retrocore: style=strict
;; TOS: COORDINATES IN CHARACTERS
;;
;; How a coordinate of a resource, in characters and pixels, becomes one in pixels. Tos.asm describes the system as a
;; whole.

;; Makes pixels of a coordinate or a size in an AES resource. It has a number of characters in the low byte and pixels
;; to add in the high byte, which counts as below 0 from $81 on. 80 characters across, for a column or a width, are the
;; width of the screen.
;; In: a7 = the stack, with the return address, the address of the word, and not 0 for a column or a width or 0 for a
;;   line or a height, a word
;; Uses: d0-d2, a0-a2
.proc ScaleCoordinate
    .enum Frame
        LOCALS = -8
        SCALED = -4
        PIXELS = -2
        PLACE = 8
        IS_ACROSS = $C
    .endenum
    .if TOS_VERSION < $104
    link a6,#Frame::LOCALS
    movea.l [Frame::PLACE,a6],a0
    move.w [a0],[Frame::SCALED,a6]
    move.w [Frame::SCALED,a6],d0
    asr.w #8,d0
    and.w #$FF,d0
    move.w d0,[Frame::PIXELS,a6]
    andi.w #$FF,[Frame::SCALED,a6]
    tst.w [Frame::IS_ACROSS,a6]
    beq MultiplyIt
    cmpi.w #80,[Frame::SCALED,a6]
    bne MultiplyIt
    move.w [GemScreenWidth],[Frame::SCALED,a6]
    bra AddPixels
    MultiplyIt:
    move.w [Frame::SCALED,a6],d0
    tst.w [Frame::IS_ACROSS,a6]
    beq TakeHeight
    move.w [LetterWidth],d1
    bra Multiply
    TakeHeight:
    move.w [LetterHeight],d1
    Multiply:
    muls d1,d0
    move.w d0,[Frame::SCALED,a6]
    AddPixels:
    cmpi.w #128,[Frame::PIXELS,a6]
    ble TakePixels
    move.w [Frame::PIXELS,a6],d0
    add.w #-$100,d0
    bra SetIt
    TakePixels:
    move.w [Frame::PIXELS,a6],d0
    SetIt:
    add.w d0,[Frame::SCALED,a6]
    movea.l [Frame::PLACE,a6],a0
    move.w [Frame::SCALED,a6],[a0]
    ReturnGem 0
    .else
    ; D6: the pixels to add. D7: the characters, and then the result.
    link a6,#0
    movem.l d5-d7,-[a7]
    movea.l [Frame::PLACE,a6],a0
    move.w [a0],d7
    move.w d7,d6
    asr.w #8,d6
    and.w #$FF,d6
    and.w #$FF,d7
    tst.w [Frame::IS_ACROSS,a6]
    beq MultiplyIt
    cmp.w #80,d7
    bne MultiplyIt
    move.w [GemScreenWidth],d7
    bra AddPixels
    MultiplyIt:
    move.w d7,d0
    tst.w [Frame::IS_ACROSS,a6]
    beq TakeHeight
    move.w [LetterWidth],d1
    bra Multiply
    TakeHeight:
    move.w [LetterHeight],d1
    Multiply:
    muls d1,d0
    move.w d0,d7
    AddPixels:
    cmp.w #128,d6
    ble TakePixels
    move.w d6,d0
    add.w #-$100,d0
    bra SetIt
    TakePixels:
    move.w d6,d0
    SetIt:
    add.w d0,d7
    movea.l [Frame::PLACE,a6],a0
    move.w d7,[a0]
    ReturnGem SAVED_D6 | SAVED_D7
    .endif
.endproc
