; retrocore: style=strict
;; Macintosh 64K ROM: the self-test ($400678-$400903)
;;
;; The tests of the ROM and of memory at reset, and the icons that the startup draws without QuickDraw. As these run
;; before memory can be relied on, they take where to return to in A6 or A5, and the start of memory in A3. The tests'
;; numbers are the sad Macintosh's first two digits.

;; How far apart the lines of the screen that <DrawFace> draws are, after its two bytes.
FACE_SKIP = SCREEN_ROW_BYTES - 2

;; How far apart the lines of the screen that <DrawIcon> draws are, after its four bytes.
ICON_SKIP = SCREEN_ROW_BYTES - 4

;; The exceptions of the 68000's that have a handler each: vectors 2 to 11.
OWN_EXCEPTIONS = 10

;; The vectors after those that share the next handler, 12 to 24.
SHARED_EXCEPTIONS = 13

;; The interrupts' levels.
INTERRUPT_LEVELS = 7

;; The vectors of the TRAP instruction and the 16 after them.
TRAP_EXCEPTIONS = 32

;; The part of memory that <TestMemory> tests: 128K, on the 512K too.
TESTED_BYTES = $020000

;; How many groups of 12 bytes <TestPattern> fills from each end of memory, less one. The two meet in the middle.
FILLED_GROUPS = $1555

;; How many groups of 12 bytes it compares, less one, before the last two longs.
COMPARED_GROUPS = $2AA9

    rts

;; Tests the ROM's checksum.
;; In: a6 = where to return to
;; Out: d0 = the bits that were wrong, zero = set for none, d1 = the ROM's last word
;; Keeps: d4-d7, a1-a7
.proc TestRom
    moveq #0,d0
    moveq #0,d1
    lea [RomStart,pc],a0
    move.l [a0]+,d3
    move.w #(ROM_BYTES - 4) / 2 - 1,d2
    NextWord:
    move.w [a0]+,d1
    add.l d1,d0
    dbf d2,NextWord
    eor.l d3,d0
    jmp [a6]
.endproc

;; Tests the first 128K of memory, and stops at the first test that fails.
;; In: a3 = the start of memory, a4 = the last test's number, a6 = where to return to
;; Out: d1 = 0, or the bits that were wrong, a word, zero = set for 0, a4 = the last test, from the number given: 1 more
;; for the data lines, 2 for the bytes, 3 for the patterns, 4 for the addresses
;; Keeps: a3, a6, a7
.proc TestMemory
    ; The data lines: a one in each of a word's bits, eight times, all in the first word.
    moveq #0,d1
    addq.w #1,a4
    movea.l a3,a0
    moveq #1,d2
    moveq #$7F,d3
    NextBit:
    move.w d2,[a0]
    move.w [a0],d1
    eor.w d2,d1
    bne.w Return
    rol.w #1,d2
    dbf d3,NextBit

    ; The bytes, each with the other lines of a word: two of a long, then the other two.
    addq.w #1,a4
    move.w #$55AA,d2
    movep.w d2,[0,a0]
    movep.w d2,[1,a0]
    move.l [a0],d1
    eori.l #$5555AAAA,d1
    bne.w Return

    ; Three patterns, as the first longs in <Patterns> give them, a long further on each time.
    addq.w #1,a4
    moveq #0,d0
    lea [Patterns,pc],a2
    movem.l [a2],d2-d6
    lea [FirstDone,pc],a5
    bra.w TestPattern
    FirstDone:
    movem.l [4,a2],d2-d6
    lea [SecondDone,pc],a5
    bra.w TestPattern
    SecondDone:
    movem.l [8,a2],d2-d6
    lea [PatternsDone,pc],a5
    bra.w TestPattern

    ; D0 has a bit set for each that was wrong, in either half of a long.
    PatternsDone:
    moveq #0,d1
    move.w d0,d1
    swap d0
    or.w d0,d1
    cmpi.w #$FFFF,d1
    bne Return

    ; The addresses, a number of its own in each of the 65,536 words. This runs only when the patterns failed in every
    ; bit, and not after they passed.
    addq.w #1,a4
    movea.l a3,a0
    movea.l a0,a1
    moveq #-1,d2
    NextNumber:
    move.w d2,[a0]+
    dbf d2,NextNumber
    CompareNumber:
    move.w [a1]+,d3
    eor.w d2,d3
    or.w d3,d1
    dbf d2,CompareNumber
    bne Return
    or.w d0,d1
    Return:
    tst.w d1
    jmp [a6]
.endproc

;; Fills 128K with a pattern of three longs that repeats, from both ends to the middle, and reads it back.
;; In: d2-d6 = the pattern, five longs, so that the last three are the pattern as it ends, a2 = <Patterns>, a3 = the
;; start of memory, d0 = the bits wrong so far, a5 = where to return to
;; Out: d0 = with the bits found wrong here
;; Keeps: d2-d4, a2-a7
.proc TestPattern
    movem.l [$001C,a2],d1/a0-a1
    Fill:
    movem.l d2-d4,[a0]
    adda.w #12,a0
    movem.l d4-d6,-[a1]
    dbf d1,Fill
    movem.l [$001C,a2],d1/a0-a1
    swap d1
    Check:
    movem.l [a0]+,d5-d7
    eor.l d2,d5
    eor.l d3,d6
    eor.l d4,d7
    or.l d5,d6
    or.l d6,d7
    or.l d7,d0
    dbf d1,Check
    movem.l [a0]+,d5-d6
    eor.l d2,d5
    eor.l d3,d6
    or.l d5,d6
    or.l d6,d0
    jmp [a5]
.endproc

;; The patterns for <TestMemory>, two ones of every three bits: each is five longs, and starts a long further on.
;; <TestPattern>'s counts and addresses follow.
Patterns:
    .dbyt $DB6D, $B6DB, $6DB6
    .dbyt $DB6D, $B6DB, $6DB6
    .dbyt $DB6D, $B6DB, $6DB6
    .dbyt $DB6D, $B6DB, $6DB6
    .dbyt $DB6D, $B6DB
    .dbyt COMPARED_GROUPS, FILLED_GROUPS
    Long OverlayMemory
    Long OverlayMemory + TESTED_BYTES

;; <DrawIcon> with A2 counted from the start of memory.
;; In: a3 = the start of memory, the rest as for <DrawIcon>
DrawIconAt:
    adda.l a3,a2

;; Draws a packed icon, 32 lines of 32 pixels: a trap calls it too, $A9CA. Every eight bytes have a byte before them,
;; whose bits, the lowest first, say which are zero and left out. Each line after the first is then the exclusive or of
;; itself and the line above.
;; In: a4 = the packed icon, a2 = where on the screen, a6 = where to return to
;; Out: a4 = the address after the packed icon
;; Keeps: d0, d1, d5-d7, a3, a5-a7
.proc DrawIcon
    moveq #32 / 2 - 1,d3
    movea.l a2,a0
    moveq #4 - 1,d2

    ; Bit 8 tells when the eight are done.
    NextLines:
    move.w #$0100,d4
    move.b [a4]+,d4
    NextByte:
    lsr.w #1,d4
    beq Unpacked
    bcc Copy
    clr.b [a2]+
    bra Stored
    Copy:
    move.b [a4]+,[a2]+
    Stored:
    dbf d2,NextByte
    adda.w #ICON_SKIP,a2
    moveq #4 - 1,d2
    bra NextByte

    ; The bits' end is at a line's end, where the count and the address are as at the start.
    Unpacked:
    dbf d3,NextLines
    movea.l a0,a1
    moveq #32 - 2,d3
    NextLine:
    adda.w #SCREEN_ROW_BYTES,a1
    move.l [a0],d4
    eor.l d4,[a1]
    movea.l a1,a0
    dbf d3,NextLine
    jmp [a6]
.endproc

;; Draws the sad Macintosh.
;; In: a5 = where to return to, a3 = the start of memory
.proc DrawSadMac
    lea [SadFace,pc],a0

    ;; Draws a Macintosh with a face.
    ;; In: a0 = the face, a5 = where to return to, a3 = the start of memory
    DrawMac:
    lea [MacIcon,pc],a4
    move.l a0,d7
    movea.l #TopScreen + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [MacDrawn,pc],a6
    bra DrawIconAt
    MacDrawn:
    movea.l #TopScreen + (ICON_LINE + 6) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d7,a4
    lea [FaceDrawn,pc],a6
    bra.w DrawFaceAt
    FaceDrawn:
    jmp [a5]
.endproc

;; Draws the happy Macintosh.
;; In: a5 = where to return to, a3 = the start of memory
.proc DrawHappyMac
    lea [HappyFace,pc],a0
    bra DrawSadMac::DrawMac
.endproc

;; <DrawFace> with A2 counted from the start of memory.
;; In: a3 = the start of memory, the rest as for <DrawFace>
DrawFaceAt:
    adda.l a3,a2

;; Draws a face's 10 lines of 16 pixels.
;; In: a4 = the face, a2 = where on the screen, a6 = where to return to
;; Out: a2 = the address of the line after, a4 = the address after the face
;; Keeps: d0, d1, d3-d7, a0, a1, a3, a5-a7
.proc DrawFace
    moveq #10 - 1,d2

    ;; Draws lines of 16 pixels.
    ;; In: d2 = how many less one, a4 = the lines, a2 = where on the screen, a6 = where to return to
    DrawLines:
    move.b [a4]+,[a2]+
    move.b [a4]+,[a2]+
    adda.w #FACE_SKIP,a2
    dbf d2,DrawLines
    jmp [a6]
.endproc

;; The Macintosh without a face, packed as <DrawIcon> takes it.
MacIcon:
    .byte $00, $57, $FF, $FF, $D5, $FF, $FF, $FF, $FF, $06, $F8, $3F, $E1, $FF, $FF, $0F
    .byte $60, $E3, $FF, $FF, $8F, $E0, $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0
    .byte $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0, $0F
    .byte $06, $E0, $0F, $E3, $FF, $FF, $8F, $60, $E1, $FF, $FF, $0F, $E0, $0F, $66, $E0
    .byte $0F, $E0, $0F, $22, $E3, $3F, $0F, $E3, $3F, $0F, $66, $E0, $0F, $E0, $0F, $06
    .byte $E0, $0F, $FF, $FF, $FF, $FF, $60, $F7, $FF, $FF, $DF, $F0, $1F, $06, $F0, $1F
    .byte $F7, $FF, $FF, $DF

;; The disk, packed as <DrawIcon> takes it.
DiskIcon:
    .byte $00, $7F, $FF, $FF, $F5, $FE, $FF, $FE, $FF, $33, $70, $0F, $F8, $07, $F7, $03
    .byte $FF, $BB, $F8, $70, $98, $01, $FF, $FF, $FF, $FE, $FF, $00, $07, $FF, $FF, $E0
    .byte $0F, $FF, $FF, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $77, $FF, $FF, $EF

;; The happy Macintosh's face, 10 lines of 16 pixels.
HappyFace:
    .byte %00000000, %00000000
    .byte %00010001, %00010000
    .byte %00010001, %00010000
    .byte %00000001, %00000000
    .byte %00000001, %00000000
    .byte %00000011, %00000000
    .byte %00000000, %00000000
    .byte %00001000, %01000000
    .byte %00000111, %10000000
    .byte %00000000, %00000000

;; The sad Macintosh's face, 10 lines of 16 pixels.
SadFace:
    .byte %00101000, %00101000
    .byte %00010000, %00010000
    .byte %00101000, %00101000
    .byte %00000000, %00000000
    .byte %00000100, %10000000
    .byte %00000011, %00000000
    .byte %00000000, %00000000
    .byte %00001111, %11000000
    .byte %00010000, %00110000
    .byte %00000000, %00001000

;; The question mark on the disk, 15 lines of 16 pixels.
QuestionMark:
    .byte %00000000, %00000000
    .byte %00000000, %00000000
    .byte %00000111, %11100000
    .byte %00001111, %11110000
    .byte %00001100, %00110000
    .byte %00001100, %00110000
    .byte %00000000, %01110000
    .byte %00000000, %11100000
    .byte %00000001, %11000000
    .byte %00000001, %10000000
    .byte %00000001, %10000000
    .byte %00000000, %00000000
    .byte %00000001, %10000000
    .byte %00000001, %10000000
    .byte %00000000, %00000000

;; The cross on the disk, 15 lines of 16 pixels.
Cross:
    .byte %00000000, %00000000
    .byte %00000000, %00000000
    .byte %00010000, %00001000
    .byte %00111000, %00011100
    .byte %00011100, %00111000
    .byte %00001110, %01110000
    .byte %00000111, %11100000
    .byte %00000011, %11000000
    .byte %00000011, %11000000
    .byte %00000111, %11100000
    .byte %00001110, %01110000
    .byte %00011100, %00111000
    .byte %00111000, %00011100
    .byte %00010000, %00001000
    .byte %00000000, %00000000
