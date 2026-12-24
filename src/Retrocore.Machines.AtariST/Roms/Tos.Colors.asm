; retrocore: style=strict
;; TOS 1.04: THE COLORS, AND FORMS FOR THE SCREEN
;;
;; The VDI's functions that set and tell the palette's colors, that tell a pixel's, and that turn a form's words into
;; the screen's order. Tos.asm describes the system as a whole.

;; The VDI's function 105, `v_get_pixel`: answers with a pixel's bits on the screen, and with the number of its color.
.proc AskPixel
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    jsr [GetPixel]
    move.w d0,d7
    movea.l [IntegerOutput],a5
    move.w d7,[a5]+

    ; The color with all of the planes' bits is always the number 1, which the table has at its end.
    cmpi.w #1,[DevicePlanes]
    bne TestTwoPlanes
    tst.w d7
    bne UseLast
    TestTwoPlanes:
    cmpi.w #2,[DevicePlanes]
    bne Answer
    cmp.w #3,d7
    bne Answer
    UseLast:
    moveq #15,d7
    Answer:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 110, `vr_trnfm`: turns a form whose planes follow each other into one with the screen's order of
;; words, or back.
.proc TransformForm
    movem.l d0-d4/a0-a2,-[a7]
    movea.l [CallControl],a2
    movea.l [ControlArray::FIRST,a2],a0
    movea.l [ControlArray::SECOND,a2],a1
    move.w [MemoryForm::PLANES,a0],d0
    move.w [MemoryForm::HEIGHT,a0],d1
    move.w [MemoryForm::LINE_WORDS,a0],d2
    tst.w [MemoryForm::IS_STANDARD,a0]
    bne ToScreen
    move.w #1,[MemoryForm::IS_STANDARD,a1]
    mulu d2,d1
    bra TestAddress
    ToScreen:
    clr.w [MemoryForm::IS_STANDARD,a1]
    mulu d2,d1
    exg d0,d1

    ; A form of so many lines and columns turned over: D0 words that belong together, D1 times.
    TestAddress:
    movea.l [MemoryForm::ADDRESS,a0],a0
    movea.l [MemoryForm::ADDRESS,a1],a1
    cmpa.l a0,a1
    beq SameForm
    bsr TurnForm
    bra Return
    SameForm:
    bsr TurnInPlace
    Return:
    movem.l [a7]+,d0-d4/a0-a2
    rts
.endproc

;; <TurnForm> within the same memory. Each word is taken out and put where it belongs, and all words between move on by
;; one.
;; In: a0 = the form; d0, d1 = as for <TurnForm>
;; Uses: d0-d4, d7, a0-a2
.proc TurnInPlace
    dbf d1,CountPlane
    rts
    NextPlane:
    clr.w d2
    move.w d1,d4
    bra CountWord
    NextWord:
    adda.w d0,a0
    lea [2,a0,d0.w],a0
    move.w [a0],d7
    movea.l a0,a1
    movea.l a0,a2
    add.w d0,d2
    move.w d2,d3
    bra CountMove
    MoveWord:
    movea.l a1,a2
    move.w -[a1],[a2]
    CountMove:
    dbf d3,MoveWord
    move.w d7,[a1]
    CountWord:
    dbf d4,NextWord
    movea.l a2,a0
    CountPlane:
    dbf d0,NextPlane
    rts
.endproc

;; Copies groups of words, so that the first words of all groups come first, then the second ones, and so on.
;; In: a0 = the form; a1 = the room for the other; d0 = the words of a group; d1 = the groups
;; Uses: d1, d3, d4, a0-a2
.proc TurnForm
    move.w d1,d4
    add.w d1,d1
    bra CountGroup
    NextGroup:
    movea.l a1,a2
    move.w d0,d3
    bra CountWord
    NextWord:
    move.w [a0]+,[a2]
    adda.w d1,a2
    CountWord:
    dbf d3,NextWord
    lea [2,a1],a1
    CountGroup:
    dbf d4,NextGroup
    rts
.endproc

;; The VDI's function 14, `vs_color`: sets a color of the palette, by its red, green and blue from 0 to 1000. What was
;; asked for is kept in <RequestedColors>.
.proc SetPaletteColor
    .if TOS_VERSION >= $106
    movem.w d3-d4,-[a7]
    .endif
    ; D0: the color's number. D4: the last color.
    movea.l [IntegerInput],a0
    move.w [a0]+,d0
    move.w [ScreenPlanes],d1
    move.b [LastColors - 1,pc,d1.w],d4
    cmp.b d4,d0
    bhi.w SetMonochrome::Return
    move.w d0,d2
    mulu #6,d2
    lea [RequestedColors],a1
    adda.w d2,a1
    subq.w #1,d1
    beq SetMonochrome

    ; The palette has eight levels, or the STE's 16.
    moveq #2,d3
    moveq #0,d1
    NextPart:
    moveq #0,d2
    move.w [a0]+,d2
    move.w d2,[a1]+
    bge TestHighest
    clr.w d2
    TestHighest:
    cmp.w #1000,d2
    ble GetLevel
    move.w #1000,d2
    GetLevel:
    .if TOS_VERSION >= $106
    mulu #STE_LEVELS - 1,d2
    add.w #1000 / 2,d2
    divu #1000,d2
    asl.w #4,d1

    ; The level's bit 0 goes in bit 3 of the hardware's digit, which an ST doesn't have.
    move.w d5,-[a7]
    move.w d2,d5
    andi.w #1,d5
    asl.w #3,d5
    asr.w #1,d2
    or.w d5,d2
    move.w [a7]+,d5
    .else
    add.w #COLOR_STEP / 2 + 1,d2
    divu #COLOR_STEP,d2
    asl.w #4,d1
    .endif
    or.w d2,d1
    dbf d3,NextPart
    lea [ColorNumbers],a0
    add.w d0,d0
    move.w [0,a0,d0.w],d0
    and.b d4,d0
    lea [Palette & BUS_LINES],a0
    add.w d0,d0
    move.w d1,[0,a0,d0.w]
    .if TOS_VERSION >= $106
    movem.w [a7]+,d3-d4
    .endif
    rts
.endproc

;; For 1 to 4 planes: the number of the last color. There is no screen with 3.
LastColors:
    .byte $01, $03, 0, $0F

;; <SetPaletteColor> for a screen with one plane, which can only exchange black and white: it does when a color is asked
;; for that is one of the two, and leaves the palette as it is for any other.
;; In: a0 = the red, green and blue that are asked for, words; a1 = the color's place in <RequestedColors>; d0 = the
;;   color's number, 0 or 1; from TOS 1.06 on, a7 = the stack, with the low words of D3 and D4 that <SetPaletteColor>
;;   has kept
;; Uses: d0-d2, a0, a1
.proc SetMonochrome
    move.w [a0]+,d1
    move.w d1,[a1]+
    bsr RoundColor
    move.w d1,d2
    move.w [a0]+,d1
    move.w d1,[a1]+
    bsr RoundColor
    add.w d1,d2
    move.w [a0]+,d1
    move.w d1,[a1]+
    bsr RoundColor
    add.w d1,d2

    ; All of it dark, or all of it full.
    beq SetFirstColor
    cmp.w #3 * 1000,d2
    bne Return
    not.w d0
    SetFirstColor:
    move.w d0,[Palette & BUS_LINES]
    Return:
    .if TOS_VERSION >= $106
    movem.w [a7]+,d3-d4
    .endif
    rts
.endproc

;; Makes a part of a color 0 when it is under the palette's first level, and 1000 when it is above the last but one.
;; In: d1 = the part
;; Out: d1 = the same, or 0 or 1000
.proc RoundColor
    .if TOS_VERSION >= $106
    cmp.w #1000 / (STE_LEVELS - 1) + 1,d1
    .else
    cmp.w #COLOR_STEP - 1,d1
    .endif
    blt IsDark
    .if TOS_VERSION >= $106
    cmp.w #1000 * (STE_LEVELS - 2) / (STE_LEVELS - 1) + 1,d1
    .else
    cmp.w #6 * COLOR_STEP,d1
    .endif
    blt Return
    move.w #1000,d1
    Return:
    rts
    IsDark:
    moveq #0,d1
    rts
.endproc

;; The VDI's function 26, `vq_color`: answers with a color's number and its red, green and blue, as they were asked for
;; or, when asked with a word that isn't 0, as the palette has them. The number is -1 for a color that isn't there.
.proc AskColor
    move.l d4,-[a7]
    movea.l [CallControl],a0
    move.w #4,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0]+,d0
    move.w [a0],d2
    movea.l [IntegerOutput],a0
    move.w [ScreenPlanes],d1
    move.b [LastColors - 1,pc,d1.w],d4
    cmp.b d4,d0
    bls HasColor
    move.w #$FFFF,[a0]
    bra Return
    HasColor:
    move.w d0,[a0]+
    tst.w d2
    bne AskPalette
    lea [RequestedColors],a1
    mulu #6,d0
    adda.w d0,a1
    move.w [a1]+,[a0]+
    move.w [a1]+,[a0]+
    move.w [a1],[a0]
    Return:
    move.l [a7]+,d4
    rts
    AskPalette:
    subq.w #1,d1
    beq AskMonochrome
    lea [ColorNumbers],a1
    add.w d0,d0
    move.w [0,a1,d0.w],d0
    and.b d4,d0
    lea [Palette & BUS_LINES],a1
    add.w d0,d0
    move.w [0,a1,d0.w],d0

    ; Red, green and blue, 4 bits each. An ST has the lowest 3; an STE's bit 3 is the level's bit 0.
    rol.w #5,d0
    moveq #2,d1
    NextPart:
    rol.w #4,d0
    move.w d0,d2
    .if TOS_VERSION >= $106
    move.w d2,d4
    andi.w #$E,d2
    asr.w #4,d4
    andi.w #1,d4
    or.w d4,d2
    add.w d2,d2
    .else
    and.w #$E,d2
    .endif
    move.w [PaletteLevels,pc,d2.w],[a0]+
    dbf d1,NextPart
    bra Return

    ; With one plane, the palette's bit 0 exchanges black and white.
    AskMonochrome:
    move.w [Palette & BUS_LINES],d1
    eor.w d1,d0
    moveq #0,d1
    btst #0,d0
    beq Answer
    move.w #1000,d1
    Answer:
    move.w d1,[a0]+
    move.w d1,[a0]+
    move.w d1,[a0]
    bra Return
.endproc

;; What the palette's eight levels are of 1000, or the STE's 16.
PaletteLevels:
    .if TOS_VERSION >= $106
    .dbyt 0, 67, 133, 200, 267, 333, 400, 467, 533, 600, 667, 733, 800, 867, 933, 1000
    .else
    .dbyt 0, 142, 285, 428, 571, 714, 857, 1000
    .endif
