; retrocore: style=strict
;; Macintosh SCSI disk driver: calls for the C routines, and its globals ($21CC-$24AF)
;;
;; The driver's globals are below A5, as a program's are (<Global>). <MakeGlobals> gets memory for them, and
;; <FillGlobals> clears them, unpacks what they start with, and adds A5 to the addresses among them. These routines are
;; the ones that Apple's linker puts into code that isn't a program.

;; Gets the address of a trap's routine.
;; In: 4(a7) = the trap is the Toolbox's, 1, or the Operating System's, 0: a byte in a word, 6(a7) = the trap's number,
;;   a word
;; Out: a7 = without the parameters, (a7) = the address, a long that the caller has made room for, d0-d2, a0-a1 =
;;   changed
;; Keeps: d3-d7, a2-a6
.proc FindTrap
    movea.l [a7]+,a1
    move.b [a7]+,d1
    move.w [a7]+,d0
    tst.b d1
    beq OfSystem
    Trap GetTrapAddress, OF_TOOLBOX
    bra Give

    OfSystem:
    Trap GetTrapAddress, OF_SYSTEM

    Give:
    move.l a0,[a7]
    jmp [a1]
.endproc

;; Gets what the unit table has for a driver.
;; In: 4(a7) = its reference number, a word
;; Out: a7 = without the parameter, (a7) = the handle, or 0, a long that the caller has made room for, d0, a0-a1 =
;;   changed
;; Keeps: d1-d7, a2-a6
.proc GetUnitEntry
    movea.l [a7]+,a0
    move.w [a7]+,d0
    clr.l [a7]
    not.w d0
    cmp.w [UnitCount].w,d0
    bcc Done
    lsl.w #2,d0
    movea.l [UTableBase].w,a1
    move.l [0,a1,d0.w],[a7]

    Done:
    jmp [a0]
.endproc

;; Puts a drive in the system's queue of drives.
;; In: 4(a7) = its entry in the queue, 8(a7) = the drive's number, and 10(a7) = the driver's reference number, words
;; Out: a7 = without the parameters, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc QueueDrive
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.l [a7]+,d0 ; both words: the drive's number is the high one
    Trap AddDrive
    jmp [a1]
.endproc

;; Tells how much memory the globals take, with the <SHARED_BYTES> from A5 on.
;; Out: d0 = the bytes, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc GetMemoryBytes
    jsr [GetGlobalBytes,pc]
    addi.l #SHARED_BYTES,d0
    rts
.endproc

;; Gives new globals what they start with. The bytes from A5 on are a copy of the caller's, whose first long is where
;; QuickDraw's globals are.
;; In: 4(a7) = the new A5, a5 = the caller's
;; Out: d0 = 0, or -1 if <FirstGlobals> isn't what <FillGlobals> knows, a word, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc StartGlobals
    move.l a5,-[a7]

    ; If A5 is odd, the caller has no globals to copy from.
    move.l a5,d0
    btst #0,d0
    bne Fill
    movea.l [8,a7],a0
    moveq #SHARED_BYTES / 4 - 1,d0

    Copy:
    move.l [a5]+,[a0]+
    dbra d0,Copy

    Fill:
    movea.l [8,a7],a5
    jsr [FillGlobals,pc]
    movea.l [a7]+,a5
    rts
.endproc

;; The same as <SwapGlobals>. Nothing calls it.
;; In: 4(a7) = the new A5
;; Out: a5 = the same, d0 = the old one
;; Keeps: d1-d7, a0-a4, a6-a7
.proc SwapGlobalsToo
    move.l a5,d0
    movea.l [4,a7],a5
    rts
.endproc

;; Makes other globals the ones in use.
;; In: 4(a7) = the new A5
;; Out: a5 = the same
;; Keeps: d0-d7, a0-a4, a6-a7
.proc UseGlobals
    movea.l [4,a7],a5
    rts
.endproc

;; Gets memory for the globals, in the heap zone that is in use.
;; Out: d0 = the new A5, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MakeGlobals
    jsr [GetMemoryBytes,pc]
    Trap NewPtr
    move.l a0,-[a7]

    ; Without memory, A0 is 0, and D0 gets the globals' size: the caller doesn't notice.
    jsr [GetGlobalBytes,pc]
    add.l [a7]+,d0
    rts
.endproc

;; Gives the memory of the globals back.
;; In: 4(a7) = their A5
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc DropGlobals
    jsr [GetGlobalBytes,pc]
    movea.l [4,a7],a0
    suba.l d0,a0
    Trap DisposPtr
    rts
.endproc

;; Tells how many bytes the globals have below A5.
;; Out: d0 = the bytes, a0 = <FirstGlobals>
;; Keeps: d1-d7, a1-a7
.proc GetGlobalBytes
    lea [FirstGlobals,pc],a0
    move.l [a0],d0
    rts
.endproc

;; Clears the globals, unpacks what they start with, and adds A5 to the addresses among them.
;; In: a5 = the globals
;; Out: d0 = 0, or -1 if <PackedGlobals::KIND> isn't 1, a word
;; Keeps: d1-d7, a0-a7
.proc FillGlobals
    movem.l d1-d7/a0-a4,-[a7]
    lea [FirstGlobals,pc],a4
    move.w [PackedGlobals::KIND,a4],d0
    subq.w #1,d0
    beq IsKnown
    moveq #-1,d0
    bra Return

    IsKnown:
    movea.l a5,a3
    suba.l [a4],a3
    move.l a3,-[a7]
    move.l [a4],-[a7]
    bsr.w ClearMemory
    move.l [PackedGlobals::PACKED,a4],d0
    pea [0,a4,d0.l]
    move.l a3,-[a7]
    bsr.w Unpack
    addq.w #8,a7
    move.l [PackedGlobals::ADDRESSES,a4],d0
    pea [0,a4,d0.l]
    move.l a3,-[a7]
    move.l a5,-[a7]
    bsr.w AddBase
    lea [12,a7],a7
    moveq #0,d0

    Return:
    movem.l [a7]+,d1-d7/a0-a4
    rts
.endproc

    ; The routine's name, for a debugger: $80, its length and the letters, and a word that says that no constants
    ; follow.
    .byte $80, 9, "_DATAINIT", 0
    .dbyt 0

;; Unpacks bytes: each item is how far to go on, how many bytes come, and the bytes. The first byte of an item has both
;; numbers, in units of two bytes, the distance in the high half; a half that is 0 has the number after it, as
;; <ReadNumber> takes it, and the distance or the bytes may then be odd. The number may say how many items with the same
;; distance and count there are in all: of the further ones only the bytes are there. An item without bytes is the end.
;; In: 4(a7) = where they go, 8(a7) = the packed bytes
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc Unpack
    movea.l [4,a7],a1
    movea.l [8,a7],a0
    movem.l d3-d4,-[a7]

    NextItem:
    moveq #1,d3
    moveq #0,d1
    move.b [a0]+,d1
    move.l d1,d2
    andi.w #$F,d1
    bne EvenCount
    bsr.w ReadNumber
    move.l d0,d1
    beq Done
    bra GetDistance

    EvenCount:
    add.w d1,d1

    GetDistance:
    andi.w #$F0,d2
    bne EvenDistance
    bsr.w ReadNumber
    move.l d0,d2
    bra Repeat

    EvenDistance:
    lsr.w #3,d2

    Repeat:
    adda.l d2,a1
    move.l d1,d4

    Copy:
    move.b [a0]+,[a1]+
    subq.l #1,d4
    bne Copy
    subq.l #1,d3
    bne Repeat
    bra NextItem

    Done:
    movem.l [a7]+,d3-d4
    rts
.endproc

    .byte $80, 16, "uncompress_world", 0, 0

;; Reads a packed number: one byte up to 127, and otherwise two, three or five bytes, whose first one tells. If the
;; first byte has its four high bits set, two packed numbers follow it: the number, and how often to repeat.
;; In: a0 = where it is
;; Out: d0 = the number, a0 = after it, d3 = how often to repeat, if the packed number has that
;; Keeps: d1-d2, d4-d7, a1-a7
.proc ReadNumber
    moveq #0,d0
    move.b [a0]+,d0
    bpl Done
    btst #6,d0
    beq TwoBytes
    btst #5,d0
    beq ThreeBytes
    btst #4,d0
    beq FourBytes
    bsr ReadNumber
    move.l d0,d3
    bsr ReadNumber
    exg d0,d3
    rts

    FourBytes:
    move.b [a0]+,d0
    asl.l #8,d0
    move.b [a0]+,d0
    asl.l #8,d0
    move.b [a0]+,d0
    asl.l #8,d0
    move.b [a0]+,d0
    rts

    ThreeBytes:
    andi.b #$1F,d0
    asl.l #8,d0
    move.b [a0]+,d0
    asl.l #8,d0
    move.b [a0]+,d0
    rts

    TwoBytes:
    andi.b #$3F,d0
    asl.l #8,d0
    move.b [a0]+,d0

    Done:
    rts
.endproc

    .byte $80, 6, "get_rl", 0, 0

;; Adds an address to longs among the globals. The packed list has how far each is from the one before, in words: a byte
;; up to 127, or two bytes with the top bit of the first set. After a 0 comes a distance of one byte and, as
;; <ReadNumber> takes it, how often it repeats, or, with the top bit set, a distance of four bytes. Two zeros are the
;; end.
;; In: 4(a7) = the address, 8(a7) = the globals' start, 12(a7) = the packed list
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc AddBase
    move.l [4,a7],d1
    movea.l [8,a7],a1
    movea.l [12,a7],a0

    NextLong:
    moveq #1,d2
    moveq #0,d0
    move.b [a0]+,d0
    beq IsSpecial
    bpl Double
    bclr #7,d0
    lsl.l #8,d0
    move.b [a0]+,d0
    bra Double

    IsSpecial:
    move.b [a0]+,d0
    beq Done
    bpl Repeats
    lsl.l #8,d0
    move.b [a0]+,d0
    lsl.l #8,d0
    move.b [a0]+,d0
    lsl.l #8,d0
    move.b [a0]+,d0
    bra Double

    Repeats:
    move.l d0,d2
    bsr.w ReadNumber
    exg d0,d2

    Double:
    add.l d0,d0

    Add:
    adda.l d0,a1
    add.l d1,[a1]
    subq.l #1,d2
    bne Add
    bra NextLong

    Done:
    rts
.endproc

    .byte $80, 14, "relocate_world", 0, 0

;; Clears bytes, a long at a time where it can.
;; In: 4(a7) = how many, 8(a7) = the first one
;; Out: a7 = without the parameters, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc ClearMemory
    moveq #0,d2
    movea.l [a7]+,a0
    move.l [a7]+,d0
    movea.l [a7]+,a1
    beq Done

    AlignAddress:
    move.w a1,d1
    andi.w #3,d1
    beq ClearLongs
    move.b d2,[a1]+
    subq.l #1,d0
    bne AlignAddress
    bra Done

    ClearLongs:
    move.l d0,d1
    lsr.l #2,d1
    beq ClearRest

    NextLong:
    move.l d2,[a1]+
    subq.l #1,d1
    bne NextLong

    ClearRest:
    andi.w #3,d0
    bra CheckByte

    NextByte:
    move.b d2,[a1]+

    CheckByte:
    dbra d0,NextByte

    Done:
    jmp [a0]
.endproc

    .byte $80, 10, "ZEROBUFFER", 0, 0
    .dbyt 0

;; What the globals start with: a <PackedGlobals>, the bytes for <Unpack>, and the addresses for <AddBase>.
FirstGlobals:
    Long GLOBAL_BYTES
    .dbyt 1, 0
    Long PackedBytes - FirstGlobals
    Long PackedAddresses - FirstGlobals
    Long 0

;; The bytes for <Unpack>, from the lowest address on. Each address is an offset from A5 yet.
PackedBytes:
    .byte 12 / 2, 0
    .byte "APPLE_PRODOS"
    .byte 2 / 2 << 4 | 24 / 2
    .byte "APPLE_SCRATCH", 0, "APPLE_FREE"
    .byte 2 / 2 << 4, 44
    .byte "APPLE_PARTITION_MAP", 0, "APPLE_HFS", 0, "APPLE_DRIVER43"
    .byte 2 / 2 << 4, 33
    Long Global::DRIVER_TYPE
    Long Global::HFS_TYPE
    Long Global::MAP_TYPE
    Long Global::FREE_TYPE
    Long Global::SCRATCH_TYPE
    Long Global::PRODOS_TYPE
    .byte "MACINTOSH"
    .byte 2 / 2 << 4, 0

;; The addresses among them, for <AddBase>: the first of <Global::TYPE_NAMES>, and five more, 4 bytes apart.
PackedAddresses:
    .byte (GLOBAL_BYTES + Global::TYPE_NAMES) / 2
    .byte 0, 4 / 2, LAST_TYPE
    .byte 0, 0

    ; Where this is, and a mark: the linker's.
    Long FirstGlobals
    .byte "mpwd"

;; The driver's end.
DriverEnd:
