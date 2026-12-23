; retrocore: style=strict
;; Macintosh Plus and SE ROMs: adding a region to the edges of another ($40C856-$40C8CB and $416EFE-$416F7F)

;; Adds a region to the edges of another, as <AddLineEdges> does for a line. Of one that is a rectangle it only adds the
;; top left and the bottom right corner, a mistake, as <PackRegion> needs all four. The Macintosh SE adds all.
;; In: 4(a7) = where the edges' room in bytes is, a word, 8(a7) = where the number of bytes used is, a word, 12(a7) = a
;; handle to the edges, 16(a7) = a handle to the region
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc AddRegionEdges
    link a6,#0
    movem.l d7/a2-a4,-[a7]
    movea.l [RectangleEdgesCall::EDGES,a6],a4
    movea.l [RectangleEdgesCall::SHAPE,a6],a3
    movea.l [RectangleEdgesCall::BYTES,a6],a2
    movea.l [a3],a0
    move.w [a0],d7
    add.w d7,d7
    add.w [a2],d7
    movea.l [RectangleEdgesCall::ROOM,a6],a1
    cmp.w [a1],d7
    ble HasRoom
    addi.w #EDGES_START_BYTES,d7
    move.w d7,[a1]
    move.l a4,-[a7]
    move.w d7,-[a7]
    jsr [SetBlockSize,pc]
    movea.l [a3],a0
    movea.l [RectangleEdgesCall::BYTES,a6],a2
    HasRoom:
    movea.l [a4],a1
    adda.w [a2],a1
    cmpi.w #$000A,[a0]
    bne NotRectangle
    addq.w #2,a0
    .if SE_ROM
    move.l [a0],[a1]+
    move.w [a0]+,[a1]+
    move.w [a0]+,d0
    move.l [a0],d1
    move.w d1,[a1]+
    move.w [a0],[a1]+
    move.w d0,[a1]+
    move.l d1,[a1]+
    .else
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    .endif
    bra SetBytes
    NotRectangle:
    lea [RECTANGLE_REGION_BYTES,a0],a0
    NextLine:
    move.l [a0]+,d7
    NextPair:
    move.l d7,[a1]+
    move.w [a0]+,d7
    move.l d7,[a1]+
    move.w [a0]+,d7
    cmpi.w #REGION_END,d7
    bne NextPair
    cmpi.w #REGION_END,[a0]
    bne NextLine
    SetBytes:
    suba.l [a4],a1
    move.w a1,[a2]
    movem.l [a7]+,d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #$0010,a7
    jmp [a0]
.endproc
