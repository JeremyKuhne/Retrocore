; retrocore: style=strict
;; Macintosh Plus ROM: the self-test ($400D76-$401081)
;;
;; The tests of the ROM and of memory at reset, the icons that the startup draws without QuickDraw, and the exceptions'
;; vectors. As these run before memory can be relied on, they take where to return to in A6 or A5.

;; The bits of <Debugger>'s high byte.
.enum DebuggerFlag
    ;; Set at the startup, with the ROM's own debugger. Nothing in the ROM looks at it.
    ROM_DEBUGGER_BIT = 5
    ;; Has every system error go to the debugger, and not only the interrupts that the ROM doesn't expect.
    ALL_ERRORS_BIT = 6
    ;; Set while a system error is shown, for an exception then not to change the registers that were kept.
    SHOWING_BIT = 7
.endenum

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

;; Tests the ROM's checksum and memory, and finds how much there is.
;; In: a3 = the start of memory, a6 = where to return to, d6 = for the mouse's button in bit 7, 0 (while it is down) to
;; leave out the long test
;; Out: d0 = the end of memory, unless a test before the patterns failed, a5 = as d0, d1 = 0, or the bits that were
;; wrong (a word), zero = set for 0, a4 = the last test, 1 for the ROM's checksum, 2 for the address lines, 3 for the
;; patterns
.proc TestRomAndMemory
    moveq #1,d0
    movea.l d0,a4
    moveq #0,d0
    moveq #0,d1
    lea [RomStart],a0
    move.l [a0]+,d3
    move.w #($20000 - 4) / 2 - 1,d2
    NextWord:
    move.w [a0]+,d0
    add.l d0,d1
    dbf d2,NextWord
    eor.l d3,d1
    move.w d1,d0
    swap d1
    or.w d0,d1
    bne.w Return

    ; The address lines A1 to A16: ones written 2 bytes from the start, 4, 8 and so on must be read back there, and
    ; leave the first word 0. What failed is taken from the first word in both cases, so that a line that doesn't hold
    ; its ones counts as passed.
    addq.w #1,a4
    clr.w [a3]
    moveq #-1,d0
    moveq #2,d1
    moveq #16 - 1,d3
    NextLine:
    movea.l a3,a2
    adda.l d1,a2
    add.l d1,d1
    move.w d0,[a2]
    tst.w [a3]
    bne LineFailed
    clr.w [a3]
    eor.w d0,[a2]
    dbne d3,NextLine
    beq FindSize
    LineFailed:
    move.w [a3],d1
    bra Return

    ; How much memory there is. If the first 128K repeat after it, that is all.
    FindSize:
    movea.l a3,a2
    adda.l d1,a2
    clr.w [a3]
    move.w d0,[a2]
    tst.w [a3]
    bne TestPatterns

    ; Otherwise looks at the start of each 512K, up to eight: it must hold what is written, and then 1 to 8, each still
    ; there after the next is written. A2 stops at the end of memory.
    movea.l a3,a2
    asl.l #2,d1
    moveq #1,d2
    NextBank:
    moveq #6 - 1,d3
    NextTry:
    not.w d2
    move.w d2,[a2]
    cmp.w [a2],d2
    dbne d3,NextTry
    bne TestPatterns
    movea.l a3,a1
    moveq #0,d3
    CheckBank:
    addq.w #1,d3
    cmp.w [a1],d3
    bne TestPatterns
    adda.l d1,a1
    cmp.w d3,d2
    bgt CheckBank
    adda.l d1,a2
    addq.w #1,d2
    cmpi.w #8,d2
    ble NextBank

    ; Fills memory and reads it back, three times, with patterns a bit apart. A computer that was already running, whose
    ; <ROMBase> is still there, skips this, as does one with the mouse's button held down.
    TestPatterns:
    addq.w #1,a4
    moveq #0,d0
    cmpi.l #RomStart,[ROMBase,a3]
    beq PatternsDone
    tst.b d6
    bpl PatternsDone
    lea [PatternA,pc],a0
    lea [FirstDone,pc],a5
    bra TestPattern
    FirstDone:
    lea [PatternB,pc],a0
    lea [SecondDone,pc],a5
    bra TestPattern
    SecondDone:
    lea [PatternC,pc],a0
    lea [PatternsDone,pc],a5
    bra TestPattern

    ; D0 has a bit set for each that was wrong, in either half of a long.
    PatternsDone:
    movea.l a2,a5
    moveq #0,d1
    move.w d0,d1
    swap d0
    or.w d0,d1
    Return:
    move.l a5,d0
    tst.w d1
    jmp [a6]
.endproc

;; Fills memory with a pattern of three longs that repeats, from both ends to the middle, and reads it back.
;; In: a0 = the pattern, five longs, so that the last three are the pattern as it ends, a2 = the end of memory, a3 = its
;; start, d0 = the bits wrong so far, a5 = where to return to
;; Out: d0 = with the bits found wrong here
;; Keeps: a2-a7
.proc TestPattern
    ; The end is moved down to where the pattern filled from there agrees with the one from the start: by 4 bytes, 2 or
    ; none for a size that leaves 0, 1 or 2 when divided by 3. The remainder is that of the size's two halves added, as
    ; 65,536 leaves 1.
    move.l a2,d1
    sub.l a3,d1
    move.l d1,d2
    clr.w d2
    swap d2
    moveq #0,d3
    move.w d1,d3
    add.l d3,d2
    divu #3,d2
    clr.w d2
    swap d2
    move.l a2,d3
    subq.l #2,d2
    add.l d2,d2
    add.l d2,d3
    add.l d2,d1

    ; Divides what is left into groups of 12 bytes, in two steps as the 68000's division gives only a word.
    move.w d1,d7
    clr.w d1
    swap d1
    divu #12,d1
    swap d1
    swap d7
    move.w d1,d7
    swap d7
    divu #12,d7
    move.w d7,d1
    move.l d1,d7
    lsr.l #1,d1
    movea.l d3,a1
    movem.l [a0],d2-d6
    movea.l a3,a0
    Fill:
    movem.l d2-d4,[a0]
    adda.w #12,a0
    movem.l d4-d6,-[a1]
    subq.l #1,d1
    bpl Fill

    ; The third long's differences go in D7 with the others', and all in D0.
    movea.l a3,a0
    move.l d7,d1
    Check:
    movem.l [a0]+,d5-d7
    eor.l d2,d5
    eor.l d3,d6
    eor.l d4,d7
    or.l d5,d6
    or.l d6,d7
    or.l d7,d0
    subq.l #1,d1
    bgt Check
    jmp [a5]
.endproc

;; The first pattern for <TestPattern>: two ones of every three bits. The other two start in it, further on.
PatternA:
    .dbyt $DB6D

;; The third pattern.
PatternC:
    .dbyt $B6DB

;; The second pattern, and the rest of all three.
PatternB:
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6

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
;; In: a5 = where to return to
.proc DrawSadMac
    lea [SadFace,pc],a0

    ;; Draws a Macintosh with a face.
    ;; In: a0 = the face, a5 = where to return to
    DrawMac:
    lea [MacIcon,pc],a4
    move.l a0,d7
    movea.l #TopScreen + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [MacDrawn,pc],a6
    bra DrawIcon
    MacDrawn:
    movea.l #TopScreen + (ICON_LINE + 6) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d7,a4
    lea [FaceDrawn,pc],a6
    bra.w DrawFace
    FaceDrawn:
    jmp [a5]
.endproc

;; Draws the happy Macintosh.
;; In: a5 = where to return to
.proc DrawHappyMac
    lea [HappyFace,pc],a0
    bra DrawSadMac::DrawMac
.endproc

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

;; Points the 68000's vectors at the system error handler, and <Debugger> at <SerialDebugger>.
;; In: a6 = where to return to
;; Keeps: d1-d7, a3-a7
.proc SetErrorVectors
    ; From the bus error's vector on, address 8.
    suba.l a0,a0
    addq.l #8,a0
    lea [Exceptions,pc],a1
    moveq #OWN_EXCEPTIONS - 1,d0
    NextOwn:
    move.l a1,[a0]+
    addq.l #2,a1
    dbf d0,NextOwn
    moveq #SHARED_EXCEPTIONS - 1,d0
    NextShared:
    move.l a1,[a0]+
    dbf d0,NextShared
    lea [UnexpectedInterrupt,pc],a2
    moveq #INTERRUPT_LEVELS - 1,d0
    NextLevel:
    move.l a2,[a0]+
    dbf d0,NextLevel
    moveq #TRAP_EXCEPTIONS - 1,d0
    NextTrap:
    move.l a1,[a0]+
    dbf d0,NextTrap

    ; Clears the registers that an error saves.
    lea [ErrorRegisters],a0
    moveq #32 - 1,d0
    Clear:
    clr.l [a0]+
    dbf d0,Clear
    lea [SerialDebugger,pc],a0
    move.l a0,[Debugger].w
    bset #DebuggerFlag::ROM_DEBUGGER_BIT,[Debugger].w
    jmp [a6]
.endproc
