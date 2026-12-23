; retrocore: style=strict
;; Macintosh 64K ROM: the Font Manager's calls for programs ($40B5B2-$40B68F)
;;
;; The calls that find a font by its name or its number, and that keep the last one in memory. *Inside Macintosh*,
;; Volume I (INSIDEMAC1), lists them.

;; The frame and the parameters of <GetFNum>, from A6.
.enum FontNumberFrame
    ;; The number of the font's resource: a word.
    RESOURCE = -4
    ;; Its type.
    TYPE = -8
    ;; Its name, which must have room.
    FOUND_NAME = -270
    LOCALS = -270
    ;; Where the number goes: a word.
    NUMBER = 8
    ;; The name to look for.
    NAME = 12
.endenum

;; Gets a font's name: the GetFontName trap.
;; In: 4(a7) = where the name goes, a text with its length first, 8(a7) = the font's number, a word
;; Out: a7 = after the two; the name is empty if there is no such font
;; Keeps: d3-d7, a2-a6
.proc GetFontName
    move.l d3,-[a7]
    clr.w [ResLoad].w ; only the names are needed
    move.w [12,a7],d3
    cmpi.w #APPLICATION_FONT,d3
    bne HasNumber
    move.w [ApFontID].w,d3
    HasNumber:
    asl.w #7,d3 ; the name is on a font without a size
    bsr.w GetWhole
    beq NotFound
    move.l a0,-[a7]
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l [20,a7],-[a7]
    Trap GetResInfo
    Done:
    st [ResLoad].w
    move.l [a7]+,d3
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
    NotFound:
    movea.l [8,a7],a0
    clr.w [a0]
    bra Done
.endproc

;; Gets a font's number: the GetFNum trap.
;; In: 4(a7) = where the number goes, a word, 0 if there is no such font, 8(a7) = the name, a text with its length first
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc GetFNum
    link a6,#FontNumberFrame::LOCALS
    clr.w [ResLoad].w
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.l [FontNumberFrame::NAME,a6],-[a7]
    Trap GetNamedResource
    move.l [a7]+,d0
    beq NotFound
    move.l d0,-[a7]
    pea [FontNumberFrame::RESOURCE,a6]
    pea [FontNumberFrame::TYPE,a6]
    pea [FontNumberFrame::FOUND_NAME,a6]
    Trap GetResInfo
    movea.l [FontNumberFrame::NUMBER,a6],a0
    move.w [FontNumberFrame::RESOURCE,a6],d0
    lsr.w #7,d0 ; without the size
    move.w d0,[a0]
    Done:
    st [ResLoad].w
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
    NotFound:
    movea.l [FontNumberFrame::NUMBER,a6],a0
    clr.w [a0]
    bra Done
.endproc

;; Keeps the last font in memory, or frees it: the SetFontLock trap. The 128 KB ROM only lets its memory be
;; taken.
;; In: 4(a7) = not 0 to keep it, a byte
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc SetFontLock
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a1
    move.l a1,-[a7]
    tst.b [8,a7]
    bne Keep
    bset #PURGEABLE_BIT,[a1]
    Trap ReleaseResource
    Return:
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
    Keep:
    Trap LoadResource
    bclr #PURGEABLE_BIT,[a1]
    bra Return
.endproc

;; Finds if there is a font of a size, which needs no scaling: the RealFont trap.
;; In: 4(a7) = the size, a word, 6(a7) = the font's number, a word
;; Out: a7 = after the two, (a7) = 1 if there is one, and else 0, a byte that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc RealFont
    clr.w [8,a7]
    clr.w [ResLoad].w
    move.w [6,a7],d0
    asl.w #7,d0
    move.w [4,a7],d1
    andi.w #FONT_SIZE_MASK,d1
    beq Done
    or.w d1,d0
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.w d0,-[a7]
    Trap GetResource
    tst.l [a7]+
    beq Done
    addq.b #1,[8,a7]
    Done:
    st [ResLoad].w
    move.l [a7]+,[a7]
    rts
.endproc
