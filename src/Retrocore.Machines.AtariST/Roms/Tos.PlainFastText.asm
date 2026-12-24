; retrocore: style=strict
;; TOS: FAST TEXT WITHOUT THE BLITTER
;;
;; The processor's version of <BlitFastText>, which writes text a byte at a time. Tos.asm describes the system as a
;; whole.

;; <BlitFastText> without the blitter. It takes what <BlitFastText> does.
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
.proc DrawPlainFastText
    ; A0: the font's picture. A1: the byte on the screen. A2: the characters. D0: the bytes to the picture's next line.
    ; D1: those to the screen's. D3: the height less 1. D4: twice <WriteMode>.
    move.l a6,-[a7]
    muls [LineBytes - FontData,a5],d1

    ; The byte: the word's number times the planes, twice, and 1 for a right one.
    asr.w #4,d0
    subx.w d4,d4
    muls [ScreenPlanes - FontData,a5],d0
    add.w d4,d4
    addx.l d0,d0
    movea.l [_v_bas_ad],a1
    adda.l d0,a1
    adda.l d1,a1
    movea.l [a5]+,a0
    move.w [a5],d0
    movea.l [IntegerInput - FontBytes,a5],a2
    move.w [FormBytes - FontBytes,a5],d1
    move.w [WriteMode - FontBytes,a5],d4
    add.w d4,d4

    ; Without any lines this returns with two registers still on the stack, and so not to where it should.
    dbf d3,CountCharacter
    rts
    NextCharacter:
    move.l a1,-[a7]
    move.w [a2]+,d5
    lea [0,a0,d5.w],a3
    move.w [TextFront - FontBytes,a5],d6
    move.w [ScreenPlanes - FontBytes,a5],d5
    bra CountPlane

    ; The loop by the way to draw and the plane's bit of the color.
    NextPlane:
    move.w d4,d7
    ror.w #1,d6
    bcc GoToLoop
    addq.w #8,d7
    GoToLoop:
    move.w [FastTextLoops,pc,d7.w],d7
    jmp [FastTextLoops,pc,d7.w]
    StepPlane:
    addq.l #2,a1
    CountPlane:
    dbf d5,NextPlane

    ; The next character's byte: the word's other one, or the first after all planes of this word.
    movea.l [a7]+,a1
    addq.l #1,a1
    move.l a1,d7
    btst #0,d7
    bne CountCharacter
    move.w [ScreenPlanes - FontBytes,a5],d7
    subq.w #1,d7
    add.w d7,d7
    adda.w d7,a1
    CountCharacter:
    dbf d2,NextCharacter
    moveq #1,d0
    movea.l [a7]+,a6
    movea.l [a7]+,a5
    rts
.endproc

;; For each of <WriteModes>, the loops for a plane whose bit of the color is 0, and then those for one with 1, as
;; distances from here.
FastTextLoops:
    .dbyt FastClear - FastTextLoops
    .dbyt FastErase - FastTextLoops
    .dbyt FastInvert - FastTextLoops
    .dbyt FastEraseOthers - FastTextLoops
    .dbyt FastCopy - FastTextLoops
    .dbyt FastSet - FastTextLoops
    .dbyt FastInvert - FastTextLoops
    .dbyt FastSetOthers - FastTextLoops

;; Copies a character to a plane, and goes on.
;; In: a1 = the byte on the screen; a3 = the character's first byte in the font; d0, d1 = the bytes to their next lines;
;;   d3 = the lines less 1
;; Uses: d7, a4, a6
.proc FastCopy
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    bra DrawPlainFastText::StepPlane
.endproc

;; Clears a character's cell in a plane, and goes on. It takes what <FastCopy> does.
.proc FastClear
    movea.l a1,a6
    move.w d3,d7
    NextLine:
    clr.b [a6]
    adda.w d1,a6
    dbf d7,NextLine
    bra DrawPlainFastText::StepPlane
.endproc

;; Clears a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastErase
    ; D2's high word keeps its low one.
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    not.b d2
    and.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra DrawPlainFastText::StepPlane
.endproc

;; Sets a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastSet
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    or.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Clears a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastEraseOthers
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    and.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Sets a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastSetOthers
    swap d2
    movea.l a1,a6
    movea.l a3,a4
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    not.b d2
    or.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc

;; Inverts a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
.proc FastInvert
    swap d2
    movea.l a3,a4
    movea.l a1,a6
    move.w d3,d7
    NextLine:
    move.b [a4],d2
    eor.b d2,[a6]
    adda.w d0,a4
    adda.w d1,a6
    dbf d7,NextLine
    swap d2
    bra.w DrawPlainFastText::StepPlane
.endproc
