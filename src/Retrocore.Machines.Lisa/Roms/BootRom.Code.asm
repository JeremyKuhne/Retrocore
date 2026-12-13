;; LISA BOOT ROM: THE VECTORS, THE JUMP TABLE AND THE CODE
;;
;; The ROM from its vectors on. Most of its labels are still the addresses the disassembler gave them; the routines
;; the jump table reaches are named after the manual's descriptions of them (LBRM84, section 5.0 and appendix C).

; The ROM's variables above its save areas and its stack at $0480, which are not named yet.

D_000300 = $000300
D_000302 = $000302
D_000480 = $000480
D_000481 = $000481
D_000486 = $000486
D_000488 = $000488
D_00048A = $00048A
D_00048B = $00048B
D_00048E = $00048E
D_000490 = $000490
D_000492 = $000492
D_000494 = $000494
D_000496 = $000496
D_000498 = $000498
D_0004A2 = $0004A2
D_000522 = $000522
D_000524 = $000524
D_000526 = $000526
D_000528 = $000528
D_00052C = $00052C
D_00052E = $00052E
D_000530 = $000530
D_000532 = $000532
D_000535 = $000535
D_00053A = $00053A

;; A long word in the 68000's big-endian order.
;; Parameters:
;;   value = the long word
.macro Long value
    .dbyt (value) >> 16, (value) & $FFFF
.endmacro

;; The exception vectors the 68000 reads at reset, when setup mode puts the ROM at address 0: the supervisor stack
;; and the reset entry, then vectors 2 to 11 (bus error to line F), which restart the tests.
Vectors:
    Long $000480
    Long Reset
    .repeat 10
        Long UnexpectedException
    .endrepeat

;; An exception before the ROM has set its own handlers: restarts the tests from the ROM checksum, with no errors
;; noted.
UnexpectedException:
    movea.w #$0480,a7
    clr.l d7
    bra.w L_FE0194

;; Saves the registers in low memory: D0-D7 and A0-A5 at <SavedRegisters>, A6 at <SavedA6>, the user stack pointer at
;; <SavedUserStack> and, from the start, the supervisor stack pointer at <SavedSupervisorStack>.
;; Entry:
;;   KeepStack = saves all but the supervisor stack pointer
.proc SaveRegisters
    move.l a7,[SavedSupervisorStack].w
    KeepStack:
    move.l a6,[SavedA6].w
    move usp,a6
    move.l a6,[SavedUserStack].w
    movea.w #SavedA6,a6
    movem.l d0-d7/a0-a5,-[a6]
    rts
.endproc

;; The title of the service mode's screen.
ServiceModeText:
    .byte "SERVICE MODE", 0
    .byte 0

;; The spurious interrupt's vector and the autovectors, which an interrupt in setup mode reads from the ROM, as reset
;; reads <Vectors>: all restart the tests but level 7's, the nonmaskable interrupt.
Autovectors:
    .repeat 7
        Long UnexpectedException
    .endrepeat
    Long NonMaskableInterrupt

;; The routines other software calls, at fixed addresses: each entry is four bytes, a jump or, where reserved, NOP and
;; RTS. The manual's table
;; (LBRM84, section 5.0) starts at the second entry, $FE0084; the first, which restarts the tests, it doesn't list.
JumpTable:
    jmp [Restart,pc]
    jmp [Monitor,pc]
    jmp [DisplayMessage,pc]
    jmp [WriteMmuRegisters,pc]
    jmp [ReadHardDiskBlock,pc]
    jmp [ReadFloppySector,pc]
    jmp [TestMemory,pc]

    ; Two reserved entries.
    nop
    rts
    nop
    rts

    jmp [ReadMmuRegisters,pc]
    jmp [SendCopsCommand,pc]
    jmp [ReadClock,pc]
    jmp [DisplayErrorCode,pc]
    jmp [SetContrast,pc]
    jmp [Beep,pc]
    jmp [VerifyChecksum,pc]
    jmp [WriteChecksum,pc]
    jmp [ReadSerialNumber,pc]
.assert * - JumpTable = 18 * 4, "The jump table has 18 entries of four bytes."

;; Where the tests stop when the ROM's checksum is wrong: a loop the manual gives at this address (LBRM84, section
;; 2.2).
ChecksumFailed:
    bra ChecksumFailed
.assert ChecksumFailed = $FE00C8, "The manual gives the checksum loop at $FE00C8."

;; The nonmaskable interrupt's handler: on a hard memory error, saves the error latch at <MemoryErrorLatch> and clears
;; the error. It leaves setup mode meanwhile, since in setup mode low memory's addresses reach special I/O, not memory,
;; and enters it again before it returns.
NonMaskableInterrupt:
    clr.b [SetupOff]
    btst #$01,[Status + 1]
    bne L_FE00EE
    move.w [ErrorLatch],[MemoryErrorLatch].w
    tst.b [HardErrorDetectOff]
    tst.b [HardErrorDetectOn]
L_FE00EE:
    tst.b [SetupOn]
    rte

;; The reset entry, from <Vectors>.
Reset:
    move.w [IoSegmentLimit],d0
    andi.w #$0FFF,d0
    cmpi.w #$0901,d0
    bne L_FE0152
    andi.w #$0FFF,[IoSegmentOrigin]
    bne L_FE0152
    move.w #$0700,[Segment0Limit]
    move.w #$0901,[IoSegmentLimit]
    move.w #$0F00,[SpecialSegmentLimit]
    clr.w [SpecialSegmentOrigin]
    clr.b [SetupOff]
    move.l a7,[SavedSupervisorStack].w
    movea.w #$0480,a7
    bsr.w SaveRegisters::KeepStack
    lea [D_FE0148,pc],a4
    bra.w L_FE07FA
D_FE0148:
    suba.l a2,a2
    clr.l d0
    suba.l a3,a3
    bra.w L_FE2544
L_FE0152:
    clr.l d7
    move.w [SpecialSegmentLimit],d0
    andi.w #$0FFF,d0
    cmpi.w #$0F00,d0
    bne L_FE0194
    andi.w #$0FFF,[SpecialSegmentOrigin]
    bne L_FE0194
    bset #$1E,d7
    moveq #$00,d0
    move.w #$0900,[IoSegmentLimit]
    move.w d0,[IoSegmentOrigin]
    move.w #$0F00,[SpecialSegmentLimit]
L_FE018A:
    reset
    lea [L_FE0194,pc],a4
    bra.w L_FE0800
L_FE0194:
    clr.l d0
    lea [Vectors,pc],a0
    lea [Checksum,pc],a1
L_FE019E:
    add.w [a0]+,d0
    rol.w #1,d0
    cmpa.l a0,a1
    bne L_FE019E
    add.w [a0]+,d0
    bne.w ChecksumFailed
    tst.l d7
    bmi L_FE0194
L_FE01B0:
    lea [D_FE01B8,pc],a4
    bra.w L_FE0216
D_FE01B8:
    lea [D_FE01C0,pc],a6
    bra.w L_FE022A
D_FE01C0:
    bne L_FE01D8
    lea [D_FE01C8,pc],a4
    bra L_FE0216
D_FE01C8:
    lea [D_FE01D0,pc],a6
    bra.w L_FE0270
D_FE01D0:
    bne L_FE01D6
    bra.w L_FE02C6
L_FE01D6:
    not.w d7
L_FE01D8:
    tst.w d7
    beq L_FE01DE
    reset
L_FE01DE:
    reset
    movea.l #Segment0Limit + $20000,a0
    moveq #$01,d1
    moveq #$07,d2
    lea [D_FE01F0,pc],a4
    bra L_FE0200
D_FE01F0:
    movea.l #Segment0Origin + $20000,a0
    moveq #$05,d2
    lea [D_FE01FE,pc],a4
    bra L_FE0200
D_FE01FE:
    bra L_FE01D8
L_FE0200:
    move.l a0,d0
L_FE0202:
    move.w d1,[a0]
    move.w [a0],d3
    lsl.w #1,d1
    swap d0
    lsl.w #1,d0
    swap d0
    movea.l d0,a0
    subq.w #1,d2
    bne L_FE0202
    jmp [a4]
L_FE0216:
    move.w #$A55A,d0
    moveq #$00,d1
    moveq #$00,d2
    movea.l #$00020000,a2
    ori #$0710,sr
    jmp [a4]
L_FE022A:
    movea.l #Segment0Limit,a0
    movea.l #SpecialSegmentLimit,a1
    movea.l #SpecialSegmentOrigin,a3
L_FE023C:
    lea [D_FE0244,pc],a4
    bra.w L_FE02B4
D_FE0244:
    not.w d0
    lea [D_FE024C,pc],a4
    bra L_FE02B4
D_FE024C:
    not.w d0
    lea [D_FE0254,pc],a4
    bra L_FE02B4
D_FE0254:
    roxl.w #1,d0
    cmpa.l a0,a1
    beq L_FE025E
    adda.l a2,a0
    bra L_FE023C
L_FE025E:
    cmpa.l a0,a3
    beq L_FE026C
    movea.l #Segment0Origin,a0
    movea.l a3,a1
    bra L_FE023C
L_FE026C:
    tst.w d2
    jmp [a6]
L_FE0270:
    movea.l #Segment0Limit,a0
    movea.l #SpecialSegmentLimit,a1
    movea.l #SpecialSegmentOrigin,a3
    move.w #$0C00,d4
L_FE0286:
    move.w [a0],d1
    eor.w d0,d1
    andi.w #$0FFF,d1
    bne L_FE02B0
L_FE0290:
    move.w d4,[a0]
    roxl.w #1,d0
    cmpa.l a0,a1
    beq L_FE029C
    adda.l a2,a0
    bra L_FE0286
L_FE029C:
    cmpa.l a0,a3
    beq L_FE02AC
    movea.l #Segment0Origin,a0
    movea.l a3,a1
    moveq #$00,d4
    bra L_FE0286
L_FE02AC:
    tst.w d2
    jmp [a6]
L_FE02B0:
    or.w d1,d2
    bra L_FE0290
L_FE02B4:
    move.w d0,[a0]
    move.w [a0],d1
    eor.w d0,d1
    andi.w #$0FFF,d1
    bne L_FE02C2
    jmp [a4]
L_FE02C2:
    or.w d1,d2
    jmp [a4]
L_FE02C6:
    movea.l #Segment0Origin,a0
    moveq #$00,d0
    moveq #$00,d1
    move.w d2,d4
    moveq #$00,d2
    moveq #$00,d6
    movea.l #$00020000,a2
    movea.l #$00000100,a3
    moveq #$10,d6
L_FE02E4:
    lea [D_FE02EA,pc],a4
    bra L_FE02B4
D_FE02EA:
    add.l a3,d0
    adda.l a2,a0
    subq.w #1,d6
    bne L_FE02E4
    movea.l #IoSegmentOrigin,a0
    moveq #$00,d0
    lea [D_FE0300,pc],a4
    bra L_FE02B4
D_FE0300:
    adda.l a2,a0
    lea [D_FE0308,pc],a4
    bra L_FE02B4
D_FE0308:
    movea.l #Segment0Limit,a0
    move.w #$0700,d0
    moveq #$00,d1
    moveq #$10,d6
L_FE0316:
    lea [D_FE031C,pc],a4
    bra L_FE02B4
D_FE031C:
    adda.l a2,a0
    subq.w #1,d6
    bne L_FE0316
    movea.l #IoSegmentLimit,a0
    move.w #$0900,d0
    lea [D_FE0332,pc],a4
    bra L_FE02B4
D_FE0332:
    adda.l a2,a0
    move.w #$0F00,d0
    lea [D_FE0340,pc],a4
    bra.w L_FE02B4
D_FE0340:
    tst.w d2
    bne.w L_FE01D8
    move.w d4,d2
    moveq #$00,d6
    lea [D_FE0352,pc],a4
    bra.w L_FE0216
D_FE0352:
    tst.b [SegmentOneOn]
    moveq #$01,d6
    lea [D_FE0362,pc],a4
    bra.w L_FE0410
D_FE0362:
    beq.w L_FE03F4
    lea [D_FE036E,pc],a6
    bra.w L_FE022A
D_FE036E:
    bne.w L_FE03F4
    tst.b [SegmentTwoOn]
    moveq #$03,d6
    lea [D_FE0382,pc],a4
    bra.w L_FE0410
D_FE0382:
    beq L_FE03F4
    lea [D_FE038C,pc],a6
    bra.w L_FE022A
D_FE038C:
    bne L_FE03F4
    tst.b [SegmentOneOff]
    moveq #$02,d6
    lea [D_FE039C,pc],a4
    bra L_FE0410
D_FE039C:
    beq L_FE03FA
    lea [D_FE03A6,pc],a6
    bra.w L_FE022A
D_FE03A6:
    bne L_FE03FA
    tst.b [SegmentTwoOff]
    lea [D_FE03B6,pc],a4
    bra.w L_FE0216
D_FE03B6:
    tst.b [SegmentOneOn]
    moveq #$01,d6
    lea [D_FE03C6,pc],a6
    bra.w L_FE0270
D_FE03C6:
    bne L_FE03F4
    tst.b [SegmentTwoOn]
    moveq #$03,d6
    lea [D_FE03D8,pc],a6
    bra.w L_FE0270
D_FE03D8:
    bne L_FE03F4
    tst.b [SegmentOneOff]
    moveq #$02,d6
    lea [D_FE03EA,pc],a6
    bra.w L_FE0270
D_FE03EA:
    bne L_FE03FA
    tst.b [SegmentTwoOff]
    bra L_FE0408
L_FE03F4:
    tst.b [SegmentOneOff]
L_FE03FA:
    tst.b [SegmentTwoOff]
    ror.w #4,d6
    or.w d6,d2
    bset #$00,d7
L_FE0408:
    tst.l d7
    bmi.w L_FE01B0
    bra L_FE0440
L_FE0410:
    move.w [IoSegmentLimit],d4
    andi.w #$0FFF,d4
    cmpi.w #$0900,d4
    bne L_FE043E
    move.w [SpecialSegmentLimit],d4
    andi.w #$0FFF,d4
    cmpi.w #$0F00,d4
    bne L_FE043E
    move.w [Segment0Limit],d4
    andi.w #$0FFF,d4
    cmpi.w #$0700,d4
L_FE043E:
    jmp [a4]
L_FE0440:
    clr.b [SetupOff]
    clr.l d0
    movea.l d0,a0
    movea.l d0,a1
    movea.l d0,a3
    movea.l d0,a6
    moveq #$02,d1
    swap d1
    move.l #$AA55A55A,d4
    move.w d4,d3
    not.w d3
L_FE045E:
    lea [D_FE0466,pc],a4
    bra.w L_FE0508
D_FE0466:
    tst.w d6
    beq L_FE04BC
    not.w d6
    tst.w d6
    bne L_FE04B8
    adda.l d1,a3
    movea.l a3,a1
    cmpa.l #$00200000,a1
    bne L_FE045E
    move.b #$AF,[VideoLatch]
    move.w #$61A8,d0
L_FE0488:
    subq.w #1,d0
    bne L_FE0488
    move.b #$2F,[VideoLatch]
    movea.l #$00FCDD81,a0
    tst.b [a0]
    lea [D_FE04A4,pc],a2
    bra.w L_FE0554
D_FE04A4:
    lea [D_FE04AC,pc],a4
    bra.w L_FE07FA
D_FE04AC:
    movea.l #$000FFFFE,a0
L_FE04B2:
    move.l d4,[a0]
    move.l [a0],d3
    bra L_FE04B2
L_FE04B8:
    not.w d6
    movea.w d6,a6
L_FE04BC:
    movea.l a3,a0
    cmpa.l #$00100000,a0
    ble L_FE04CC
    movea.l #$00100000,a0
L_FE04CC:
    movea.l a3,a2
L_FE04CE:
    adda.l d1,a3
    movea.l a3,a1
    cmpa.l #$00200000,a1
    beq L_FE0502
    move.l a0,d0
    bne L_FE04E2
    cmp.w [a1],d3
    beq L_FE0500
L_FE04E2:
    lea [D_FE04E8,pc],a4
    bra L_FE0508
D_FE04E8:
    tst.w d6
    beq L_FE04FA
    not.w d6
    tst.w d6
    beq L_FE04CE
    move.w a6,d0
    not.w d6
    or.w d6,d0
    movea.w d0,a6
L_FE04FA:
    movea.l a3,a2
    clr.w [a3]
    bra L_FE04CE
L_FE0500:
    clr.w [a1]
L_FE0502:
    adda.l d1,a2
    movea.l a2,a1
    bra L_FE0566
L_FE0508:
    moveq #$20,d5
    clr.w d6
L_FE050C:
    move.w d4,[a1]
    move.w d3,[$0002,a1]
    cmp.w [a1],d4
    beq L_FE051C
    move.w [a1],d0
    eor.w d4,d0
    or.w d0,d6
L_FE051C:
    cmp.w [$0002,a1],d3
    beq L_FE052A
    move.w [$0002,a1],d0
    eor.w d3,d0
    or.w d0,d6
L_FE052A:
    move.w d4,[$0002,a1]
    move.w d3,[a1]
    cmp.w [$0002,a1],d4
    beq L_FE053E
    move.w [$0002,a1],d0
    eor.w d4,d0
    or.w d0,d6
L_FE053E:
    cmp.w [a1],d3
    beq L_FE0548
    move.w [a1],d0
    eor.w d3,d0
    or.w d0,d6
L_FE0548:
    tst.w d6
    beq L_FE0552
    tst.l [a1]+
    subq.w #1,d5
    bne L_FE050C
L_FE0552:
    jmp [a4]
L_FE0554:
    moveq #$60,d0
    move.w #$00FA,d1
    moveq #$04,d2
    lea [D_FE0564,pc],a4
    bra.w L_FE0B06
D_FE0564:
    jmp [a2]
L_FE0566:
    move.l a0,d5
    move.l a1,d6
    moveq #$09,d0
    lsr.l d0,d5
    lsr.l d0,d6
    movea.l #Segment0Origin,a2
    movea.l #Segment0Limit,a3
    movea.l #$00020000,a5
    move.l #$00000100,d3
    moveq #$7E,d4
    move.w d5,d0
    move.w #$0700,d1
L_FE0590:
    lea [D_FE0596,pc],a4
    bra WriteMmuRegisters
D_FE0596:
    subq.w #1,d4
    add.l d3,d0
    cmp.l d0,d6
    bne L_FE0590
    clr.w d0
    move.w #$0C00,d1
L_FE05A4:
    lea [D_FE05AA,pc],a4
    bra WriteMmuRegisters
D_FE05AA:
    subq.l #1,d4
    bne L_FE05A4
    lsr.l #6,d6
    subq.w #1,d6
    move.b d6,[VideoLatch]
    bra L_FE0620
WriteMmuRegisters:
    tst.b [SetupOn]
    move.w d0,[a2]
    move.w d1,[a3]
    adda.l a5,a2
    adda.l a5,a3
    clr.b [SetupOff]
    jmp [a4]
ReadMmuRegisters:
    move.w #$0FFF,d3
    tst.b [SetupOn]
    tst.w d2
    beq L_FE0600
    cmpi.b #$01,d2
    beq L_FE05FA
    cmpi.b #$02,d2
    beq L_FE05F2
    tst.b [SegmentTwoOn]
    bra L_FE05FA
L_FE05F2:
    tst.b [SegmentTwoOn]
    bra L_FE0600
L_FE05FA:
    tst.b [SegmentOneOn]
L_FE0600:
    move.w [a2],d0
    and.w d3,d0
    move.w [a3],d1
    and.w d3,d1
    adda.l a5,a2
    adda.l a5,a3
    tst.b [SegmentOneOff]
    tst.b [SegmentTwoOff]
    clr.b [SetupOff]
    jmp [a4]
L_FE0620:
    movea.l a0,a2
    movea.l a1,a3
    suba.l a0,a0
    movea.w #$0800,a1
    lea [D_FE0632,pc],a4
    bra.w TestMemory
D_FE0632:
    beq L_FE066C
    move.l a2,d0
    lsr.l #8,d0
    lsr.l #7,d0
    move.b d0,[VideoLatch]
    lea [D_FE0648,pc],a4
    bra.w L_FE07FA
D_FE0648:
    lea [D_FE0650,pc],a2
    bra.w L_FE0554
D_FE0650:
    move.w #$61A8,d0
L_FE0654:
    subq.w #1,d0
    bne L_FE0654
    lea [D_FE0660,pc],a2
    bra.w L_FE0554
D_FE0660:
    suba.l a0,a0
    move.w #$A55A,d0
L_FE0666:
    move.w d0,[a0]
    move.w [a0],d1
    bra L_FE0666
L_FE066C:
    movea.w #PowerUpStatus,a0
    moveq #$7F,d0
L_FE0672:
    clr.l [a0]+
    dbf d0,L_FE0672
    move.w d3,[MemoryTestResults].w
    move.w a6,[MemorySizingErrors].w
    move.l a2,[MemoryBottom].w
    move.l a3,[MemoryTop].w
    suba.l a2,a3
    move.l a3,[MemorySize].w
    movea.l #$00008000,a0
    suba.l a0,a3
    move.l a3,[ScreenBase].w
    move.w d2,[MmuTestResults].w
    move.l #$000002B0,[Scratch].w
    bsr L_FE06AC
    bra.w L_FE0774
L_FE06AC:
    lea [D_FE06EC,pc],a0
    suba.l a1,a1
    moveq #$40,d0
L_FE06B4:
    move.l a0,[a1]+
    subq.w #1,d0
    bgt L_FE06B4
    bsr L_FE06E2
    lea [D_FE074E,pc],a0
    move.l a0,[AddressErrorVector].w
    lea [D_FE06F8,pc],a0
    move.l a0,[IllegalInstructionVector].w
    lea [D_FE0704,pc],a0
    move.l a0,[NmiVector].w
    lea [D_FE0736,pc],a0
    move.l a0,[LineAVector].w
    move.l a0,[LineFVector].w
    rts
L_FE06E2:
    lea [D_FE0742,pc],a3
    move.l a3,[BusErrorVector].w
    rts
D_FE06EC:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #$07,d7
    bra L_FE0764
D_FE06F8:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #$08,d7
    bra L_FE0764
D_FE0704:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bsr.w L_FE0F68
    bne L_FE0730
    bset #$16,d7
    bsr.w L_FE0FF0
    tst.b [HardErrorDetectOff]
    btst #$05,d1
    beq L_FE072A
    andi.l #$FFFF8000,d1
L_FE072A:
    move.l d1,[ParityErrorAddress].w
    bra L_FE0764
L_FE0730:
    bset #$04,d7
    bra L_FE0764
D_FE0736:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #$09,d7
    bra L_FE0764
D_FE0742:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #$05,d7
    bra L_FE0758
D_FE074E:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #$06,d7
L_FE0758:
    move.w [a7]+,[ExceptionFunctionCode].w
    move.l [a7]+,[ExceptionAddress].w
    move.w [a7]+,[ExceptionInstruction].w
L_FE0764:
    move.w [a7]+,[ExceptionStatus].w
    move.l [a7]+,[ExceptionPc].w
    move.w d0,[ExceptionD0].w
    bra.w L_FE139A
L_FE0774:
    lea [D_FE0B5A,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w L_FE10D0
L_FE0780:
    lea [D_FE07AE,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCD931,a0
    moveq #$08,d0
    lea [D_FE0796,pc],a6
    bra L_FE07B8
D_FE0796:
    beq L_FE07A2
    bset #$0B,d7
    tst.l d7
    bmi L_FE0780
    bra L_FE07AC
L_FE07A2:
    tst.l d7
    bmi L_FE0780
    lea [L_FE07AC,pc],a4
    bra L_FE0800
L_FE07AC:
    bra L_FE0822
D_FE07AE:
    moveq #$33,d0
    bset #$0B,d7
    bra.w L_FE0918
L_FE07B8:
    movea.l a0,a1
    adda.l d0,a1
    moveq #$00,d0
    clr.b d2
    clr.b [a0]
    clr.b [a1]
    move.w #$00FF,d3
    lea [D_FE07CE,pc],a4
    bra L_FE07D0
D_FE07CE:
    jmp [a6]
L_FE07D0:
    cmp.b [a0],d2
    bne L_FE07F4
    cmp.b [a1],d2
    bne L_FE07F4
    move.b d3,[a0]
    cmp.b [a1],d2
    bne L_FE07F4
    cmp.b [a0],d3
    bne L_FE07F4
    move.b d3,[a1]
    cmp.b [a0],d3
    bne L_FE07F4
    cmp.b [a1],d3
    bne L_FE07F4
    move.b d3,d2
    dbf d3,L_FE07D0
    bra L_FE07F6
L_FE07F4:
    addq.w #1,d0
L_FE07F6:
    tst.w d0
    jmp [a4]
L_FE07FA:
    move.b #$80,d0
    bra SetContrast
L_FE0800:
    moveq #-$01,d0
SetContrast:
    movea.l #$00FCD901,a0
    move.b #$84,[$0010,a0]
    move.b #$04,[a0]
    move.b #$FF,[$0018,a0]
    move.b d0,[$0008,a0]
    bset #$07,[a0]
    jmp [a4]
L_FE0822:
    movea.l [ScreenBase].w,a0
    movea.l [MemorySize].w,a1
    lea [D_FE0832,pc],a4
    bra.w TestMemory
D_FE0832:
    beq L_FE08A2
    bset #$15,d7
    bsr.w L_FE0E84
    bsr L_FE0874
    movea.l [ScreenBase].w,a1
    movea.l a1,a0
    movea.l #$00008000,a2
    suba.l a2,a0
L_FE084C:
    movem.l a0-a2,-[a7]
    lea [D_FE0858,pc],a4
    bra.w TestMemory
D_FE0858:
    movem.l [a7]+,a0-a2
    beq L_FE086C
    move.l a0,d4
    bsr L_FE0874
    movea.l a0,a1
    suba.l a2,a0
    move.l a0,d0
    bgt L_FE084C
    bra L_FE08A2
L_FE086C:
    move.l a0,[ScreenBase].w
    bsr L_FE0886
    bra L_FE08A2
L_FE0874:
    moveq #$11,d1
    lsr.l d1,d4
    add.w d4,d4
    move.l d3,d1
    swap d3
    or.w d1,d3
    or.w d3,[$00,a3,d4.w]
    rts
L_FE0886:
    move.l [ScreenBase].w,d2
    move.l [MemorySize].w,d1
    sub.l d2,d1
    move.l [MemoryTop].w,d0
    sub.l d1,d0
    lsr.l #8,d0
    lsr.l #7,d0
    move.b d0,[VideoLatch]
    rts
L_FE08A2:
    bsr.w L_FE30D6
    bsr L_FE08DC
    lea [D_FE08B0,pc],a4
    bra.w L_FE07FA
D_FE08B0:
    lea [D_FE0DF8,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCDD8D,a0
    moveq #$02,d0
    lea [D_FE08C8,pc],a6
    bra.w L_FE07B8
D_FE08C8:
    beq L_FE08D6
    bset #$0A,d7
    tst.l d7
    bmi D_FE08B0
    bra.w L_FE139A
L_FE08D6:
    tst.l d7
    bmi D_FE08B0
    bra L_FE08EA
L_FE08DC:
    move.b [RomRevision,pc],d0
    moveq #$03,d5
    moveq #$50,d6
    bsr.w L_FE373A
    rts
L_FE08EA:
    lea [D_FE0916,pc],a3
    move.l a3,[BusErrorVector].w
    bsr L_FE0920
    bcs L_FE090A
    tst.l d7
    bmi L_FE08EA
    move.l d7,d0
    andi.l #$001FFFFF,d0
    beq.w L_FE09C2
    bra.w L_FE139A
L_FE090A:
    bset #$0C,d7
    tst.l d7
    bmi L_FE08EA
    bra.w L_FE139A
D_FE0916:
    moveq #$34,d0
L_FE0918:
    bset #$12,d7
    bra.w L_FE0758
L_FE0920:
    movea.l #$00FCDD81,a0
    move.b #$01,[$0016,a0]
    ori.b #$09,[$0018,a0]
    move.b #$7F,[$001C,a0]
    move.b #$7F,[$001A,a0]
    clr.w d0
    bsr SendCopsCommand
    bcs L_FE0954
    moveq #$70,d0
    bsr SendCopsCommand
    bcs L_FE0954
    moveq #$50,d0
    bsr SendCopsCommand
    bcs L_FE0954
    moveq #$60,d0
    bsr SendCopsCommand
L_FE0954:
    rts
SendCopsCommand:
    movem.l d0-d4/a0-a2,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    movea.l #$00FCDD81,a0
    movea.l a0,a1
    movea.l a0,a2
    adda.w #$0006,a2
    moveq #$40,d2
    moveq #-$01,d3
    moveq #$06,d4
    move.b d0,[$001E,a0]
    move.w #$061A,d1
L_FE097C:
    subq.w #1,d1
    beq L_FE09B2
    btst d4,[a1]
    bne L_FE097C
    mulu #$0001,d0
    move.w #$061A,d1
L_FE098C:
    subq.w #1,d1
    beq L_FE09B2
    btst d4,[a1]
    bne L_FE098C
    move.b d3,[a2]
    move.w #$061A,d1
L_FE099A:
    subq.w #1,d1
    beq L_FE09B2
    btst d4,[a1]
    beq L_FE099A
    moveq #$0A,d0
L_FE09A4:
    subq.w #1,d0
    bgt L_FE09A4
    clr.b [a2]
    move.b #$82,[$001C,a0]
    bra L_FE09BA
L_FE09B2:
    move [a7]+,sr
    ori #$01,ccr
    bra L_FE09BC
L_FE09BA:
    move [a7]+,sr
L_FE09BC:
    movem.l [a7]+,d0-d4/a0-a2
    rts
L_FE09C2:
    movea.l [Scratch].w,a1
    movea.w #$02C0,a2
L_FE09CA:
    bsr L_FE0A38
    bcc L_FE09CA
    bsr.w L_FE0AAA
    clr.l d1
    clr.l d3
    clr.l d4
    bsr L_FE0A38
    bcs L_FE0A3C
L_FE09DC:
    cmpi.b #$80,d0
    beq L_FE0A06
    cmpi.b #$87,d0
    beq L_FE09F6
    cmpi.b #$07,d0
    bne L_FE09F0
    moveq #$02,d4
L_FE09F0:
    bsr L_FE0A38
    bcs L_FE0A3C
    bra L_FE09DC
L_FE09F6:
    moveq #$01,d4
    bsr L_FE0A38
    bcs L_FE0A3C
    cmpi.b #$07,d0
    bne L_FE09DC
    moveq #$02,d4
    bra L_FE09F0
L_FE0A06:
    bsr L_FE0A38
    bcs L_FE0A3C
    cmpi.b #$FD,d0
    bne L_FE0A14
    moveq #$01,d3
    bra L_FE09F0
L_FE0A14:
    cmpi.b #$DF,d0
    bhi L_FE0A22
    move.b d0,[KeyboardId].w
    moveq #$02,d3
    bra L_FE09F0
L_FE0A22:
    cmpi.b #$FF,d0
    bne L_FE0A2C
    bset #$0D,d7
L_FE0A2C:
    cmpi.b #$FE,d0
    bne L_FE0A36
    bset #$0C,d7
L_FE0A36:
    bra L_FE09F0
L_FE0A38:
    bsr L_FE0A7E
    rts
L_FE0A3C:
    tst.b d1
    bne L_FE0A4A
    bsr.w L_FE0AC4
    moveq #$01,d1
    bsr L_FE0A7E
    bcc L_FE09DC
L_FE0A4A:
    tst.b d3
    bne L_FE0A52
    bset #$17,d7
L_FE0A52:
    tst.b d4
    beq L_FE0A6A
    subq.w #1,d4
    beq L_FE0A6A
    bset #$18,d7
    bra L_FE0A6A
    bset #$14,d7
    bra L_FE0A6A
    bset #$0C,d7
L_FE0A6A:
    move.l a1,[Scratch].w
    move.l d7,d0
    andi.l #$00183000,d0
    tst.l d0
    bne.w L_FE139A
    bra L_FE0AE8
L_FE0A7E:
    cmpa.l a1,a2
    beq L_FE0A9C
    move.l #$000001FF,d2
    movea.l #$00FCDD81,a0
L_FE0A8E:
    move.b [$001A,a0],d0
    btst #$01,d0
    bne L_FE0AA2
    subq.w #1,d2
    bne L_FE0A8E
L_FE0A9C:
    ori #$01,ccr
    rts
L_FE0AA2:
    move.b [$0002,a0],d0
    move.b d0,[a1]+
    rts
L_FE0AAA:
    movea.l #$00FCDD81,a0
    bclr #$00,[a0]
    ori.b #$01,[$0004,a0]
    move.l #$00000BB8,d0
    bsr L_FE0AE2
    rts
L_FE0AC4:
    bset #$00,[a0]
    bsr L_FE0ADC
    rts
L_FE0ACC:
    move.l #$000061A8,d0
    bra L_FE0AE2
L_FE0AD4:
    move.l #$001312D0,d0
    bra L_FE0AE2
L_FE0ADC:
    move.l #$00067C28,d0
L_FE0AE2:
    subq.l #1,d0
    bne L_FE0AE2
    rts
L_FE0AE8:
    bsr L_FE0AEE
    bra.w L_FE0B96
L_FE0AEE:
    move.b #$a0,d0
    moveq #$00,d1
    moveq #$08,d2
Beep:
    movem.l d3/a0/a4,-[a7]
    lea [D_FE0B00,pc],a4
    bra L_FE0B06
D_FE0B00:
    movem.l [a7]+,d3/a0/a4
    rts
L_FE0B06:
    movea.l #$00FCDD81,a0
    ori.b #$0E,[$0004,a0]
    andi.b #$F1,[a0]
    or.b d2,[a0]
    andi.b #$E3,[$0016,a0]
    ori.b #$10,[$0016,a0]
    tst.b [FloppyRomId]
    bpl L_FE0B3C
    btst #$05,[FloppyRomId]
    bne L_FE0B3C
    move.b d0,d3
    lsr.b #2,d3
    add.b d3,d0
L_FE0B3C:
    move.b d0,[$0010,a0]
    move.b #$0F,[$0014,a0]
L_FE0B46:
    move.w #$00D0,d3
L_FE0B4A:
    dbf d3,L_FE0B4A
    dbf d1,L_FE0B46
    andi.b #$E3,[$0016,a0]
    jmp [a4]
D_FE0B5A:
    bset #$10,d7
    movea.w #$0480,a7
    lea [D_FE0B76,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCD901,a0
    tst.b [a0]
    bra.w L_FE0780
D_FE0B76:
    bset #$0B,d7
    lea [D_FE0B8E,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCDD81,a0
    tst.b [a0]
    bra.w L_FE0822
D_FE0B8E:
    bset #$01,d7
    bra.w L_FE139A
L_FE0B96:
    bsr.w L_FE3180
    movea.w #$1DF6,a1
    bsr.w L_FE3574
L_FE0BA2:
    movea.l #RetraceInterruptOff,a3
    movea.l #RetraceInterruptOn,a4
    movea.l #Status + 1,a5
    move.w #$0DF4,d0
    moveq #$02,d2
    tst.w [a3]
    tst.w [a4]
L_FE0BBE:
    btst d2,[a5]
    beq L_FE0BC8
    dbf d0,L_FE0BBE
    bra L_FE0BD4
L_FE0BC8:
    tst.w [a3]
    tst.w [a4]
    btst d2,[a5]
    beq L_FE0BD4
    tst.w [a3]
    bra L_FE0BE0
L_FE0BD4:
    bset #$02,d7
    tst.l d7
    bmi L_FE0BA2
    bra.w L_FE139A
L_FE0BE0:
    movea.w #SerialNumber,a0
    bsr ReadSerialNumber
    bcc L_FE0BD4
    tst.w [RetraceInterruptOff]
    tst.l d7
    bmi L_FE0BA2
    bra.w L_FE0D5C
ReadSerialNumber:
    movem.l d7/a0,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    movea.l #$00FE8000,a1
    movea.l #Status + 1,a2
    link a6,#-$00E8
    lea [-$00E8,a6],a3
    lea [D_FE0D58,pc],a4
    move.l a0,[-$0008,a6]
    moveq #$02,d1
    move.l #$00000007,[-$0004,a6]
    clr.w [RetraceInterruptOff]
    clr.w [RetraceInterruptOn]
L_FE0C32:
    btst d1,[a2]
    bne L_FE0C32
L_FE0C36:
    movem.w [a1],d0-d7
    movem.w d0-d7,[a3]
    addq.l #8,a3
    addq.l #8,a3
    nop
    moveq #$08,d0
    subq.l #1,[-$0004,a6]
L_FE0C4A:
    dble d0,L_FE0C4A
    bgt L_FE0C36
    move.l #$00000007,[-$0004,a6]
    move.w #$00AB,d0
L_FE0C5C:
    dbf d0,L_FE0C5C
L_FE0C60:
    movem.w [a1],d0-d7
    movem.w d0-d7,[a3]
    addq.l #8,a3
    addq.l #8,a3
    nop
    moveq #$08,d0
    subq.l #1,[-$0004,a6]
L_FE0C74:
    dble d0,L_FE0C74
    bgt L_FE0C60
    clr.w [RetraceInterruptOff]
    moveq #$01,d4
    lea [-$00E8,a6],a3
    movea.l a3,a4
    adda.w #$0070,a4
    bsr.w L_FE0D0A
    tst.w d4
    beq L_FE0CF8
    bsr.w L_FE0D34
    lea [-$00E8,a6],a3
    adda.w #$0070,a3
    movea.l a3,a4
    adda.w #$0070,a4
    bsr.w L_FE0D0A
    tst.w d4
    beq L_FE0CF8
    bsr.w L_FE0D34
    movea.l [-$0008,a6],a0
    clr.w d0
    move.b [$0018,a0],d0
    move.w #$0064,d2
    mulu d2,d0
    move.b [$0019,a0],d1
    move.w #$000A,d2
    mulu d2,d1
    add.w d1,d0
    move.b [$001A,a0],d1
    add.w d1,d0
    clr.w d1
    clr.w d2
    clr.w d3
L_FE0CDA:
    move.b [$00,a0,d1.w],d3
    add.w d3,d2
    addq.w #1,d1
    cmpi.w #$0018,d1
    bne L_FE0CDA
    move.b [$001B,a0],d3
    add.w d3,d2
    subi.w #$003C,d2
    cmp.w d0,d2
    beq L_FE0CF8
    clr.w d4
L_FE0CF8:
    unlk a6
    move [a7]+,sr
    movem.l [a7]+,d7/a0
    clr.w [RetraceInterruptOn]
    lsr.w #1,d4
    rts
L_FE0D0A:
    clr.l d0
    moveq #$02,d1
L_FE0D0E:
    move.w [a3]+,d2
    lsl.w #1,d2
    roxl.b #1,d0
    cmpa.l a3,a4
    bne L_FE0D22
    adda.l #$FFFFFF90,a3
    subq.w #1,d1
    beq L_FE0D30
L_FE0D22:
    cmpi.b #$FF,d0
    bne L_FE0D0E
    lsl.w #4,d0
    lsr.b #4,d0
    move.w d0,[a0]+
    rts
L_FE0D30:
    clr.w d4
    rts
L_FE0D34:
    moveq #$06,d2
L_FE0D36:
    moveq #$08,d1
    clr.l d0
L_FE0D3A:
    lsl [a3]+
    roxl.b #1,d0
    cmpa.l a3,a4
    bne L_FE0D48
    adda.l #$FFFFFF90,a3
L_FE0D48:
    subq.w #1,d1
    bne L_FE0D3A
    lsl.w #4,d0
    lsr.b #4,d0
    move.w d0,[a0]+
    subq.w #1,d2
    bne L_FE0D36
    rts
D_FE0D58:
    .byte $4B, $41, $53, $00
L_FE0D5C:
    movea.l [NmiVector].w,a2
    lea [D_FE0DF4,pc],a3
    move.l a3,[NmiVector].w
    movea.l #Status + 1,a5
    tst.b [HardErrorDetectOff]
    clr.l d2
    clr.l d4
    move.w #$01FF,d0
    movea.w #$0300,a0
    move.w [a0],d3
    movea.l a0,a1
    adda.l [MemoryBottom].w,a1
    tst.b [DiagnosticTwoOn]
    move.w d0,[a0]
    tst.b [DiagnosticTwoOff]
    tst.b [HardErrorDetectOn]
    tst.w d2
    bne L_FE0DD2
    move.w [a0],d1
    nop
    tst.w d2
    beq L_FE0DD2
    btst #$01,[a5]
    bne L_FE0DD2
    move.w [ErrorLatch],d4
    tst.b [HardErrorDetectOff]
    lsl.l #5,d4
    cmpa.l d4,a1
    bne L_FE0DD2
    move.l a2,[NmiVector].w
    clr.w d0
    not.w d0
    move.w d0,[a0]
    tst.b [HardErrorDetectOn]
    bra L_FE0DE8
L_FE0DD2:
    bset #$03,d7
    tst.l d7
    bmi L_FE0D5C
    tst.b [HardErrorDetectOff]
    move.l a2,[NmiVector].w
    bra.w L_FE139A
L_FE0DE8:
    tst.l d7
    bmi.w L_FE0D5C
    bsr.w L_FE35B6
    bra L_FE0E02
D_FE0DF4:
    moveq #$01,d2
    rte
D_FE0DF8:
    moveq #$32,d0
    bset #$0A,d7
    bra.w L_FE0918
L_FE0E02:
    movea.w #$1E04,a1
    bsr.w L_FE3574
    bsr.w L_FE06E2
L_FE0E0E:
    lea [D_FE0F14,pc],a1
    move.l a1,[NmiVector].w
    btst #$1E,d7
    beq L_FE0E20
    moveq #$01,d5
    bra L_FE0E40
L_FE0E20:
    bsr.w L_FE1836
    bcs L_FE0E34
    btst #$06,[ParameterOptions]
    beq L_FE0E34
    moveq #$02,d5
    bra L_FE0E36
L_FE0E34:
    moveq #$01,d5
L_FE0E36:
    tst.b [HardErrorDetectOff]
    bsr L_FE0E6A
    bne L_FE0E4E
L_FE0E40:
    tst.b [HardErrorDetectOn]
    bsr L_FE0E6A
    bne L_FE0E4E
    subq.w #1,d5
    bne L_FE0E36
L_FE0E4E:
    tst.l d7
    bmi L_FE0E0E
    btst #$15,d7
    bne.w L_FE139A
    bsr.w L_FE35BE
    lea [D_FE0704,pc],a3
    move.l a3,[NmiVector].w
    bra.w L_FE1000
L_FE0E6A:
    bsr L_FE0E84
L_FE0E6C:
    lea [D_FE0E74,pc],a4
    bra.w TestMemory
D_FE0E74:
    beq L_FE0E7A
    bset #$15,d7
L_FE0E7A:
    bsr L_FE0E98
    bne L_FE0E6C
    btst #$15,d7
    rts
L_FE0E84:
    moveq #$02,d2
    swap d2
    move.l [ScreenBase].w,d4
    movea.w #$0800,a0
    movea.l d2,a1
    movea.w #MemoryTestResults,a3
    rts
L_FE0E98:
    move.w d3,d0
    swap d3
    or.w d0,d3
    or.w d3,[a3]+
    cmp.l a1,d4
    beq L_FE0EAE
    movea.l a1,a0
    adda.l d2,a1
    cmp.l a1,d4
    bge L_FE0EAE
    movea.l d4,a1
L_FE0EAE:
    rts
TestMemory:
    movea.l a0,a5
    move.l #$AA55A55A,d0
    not.l d0
    moveq #$00,d3
    ori #$0010,sr
L_FE0EC0:
    move.l d0,[a0]
    cmp.l [a0],d0
    beq L_FE0ECC
    lea [L_FE0ECC,pc],a6
    bra L_FE0F0C
L_FE0ECC:
    not.l d0
    move.l d0,[a0]
    cmp.l [a0]+,d0
    beq L_FE0EDE
    subq.l #4,a0
    lea [D_FE0EDC,pc],a6
    bra L_FE0F0C
D_FE0EDC:
    addq.l #4,a0
L_FE0EDE:
    roxl.l #1,d0
    not.l d0
    cmpa.l a0,a1
    bne L_FE0EC0
    move.l #$AA55A55A,d0
    movea.l a5,a0
    moveq #$00,d1
    not.l d1
    ori #$0010,sr
L_FE0EF6:
    cmp.l [a0],d0
    beq L_FE0F00
    lea [L_FE0F00,pc],a6
    bra L_FE0F0C
L_FE0F00:
    move.l d1,[a0]+
    roxl.l #1,d0
    cmpa.l a0,a1
    bne L_FE0EF6
    tst.l d3
    jmp [a4]
L_FE0F0C:
    move.l [a0],d1
    eor.l d0,d1
    or.l d1,d3
    jmp [a6]
D_FE0F14:
    bsr L_FE0F68
    bne.w D_FE0704
    bset #$16,d7
    move.l d0,[ParityWrittenData].w
    move.l a0,[ParitySuspectAddress].w
    move.l [MemoryBottom].w,d3
    bsr.w L_FE0FF0
    btst #$05,d1
    bne L_FE0F38
    moveq #$3F,d2
    bra L_FE0F42
L_FE0F38:
    move.w #$7FFF,d2
    andi.l #$FFFF8000,d1
L_FE0F42:
    move.l d1,[ParityErrorAddress].w
    lea [D_FE0F72,pc],a1
    move.l a1,[NmiVector].w
    sub.l d3,d1
    movea.l d1,a1
    tst.b [HardErrorDetectOff]
    tst.b [HardErrorDetectOn]
    clr.l d4
L_FE0F60:
    move.b [a1]+,d4
    dbf d2,L_FE0F60
    bra L_FE0FC6
L_FE0F68:
    btst #$01,[Status + 1]
    rts
D_FE0F72:
    bsr L_FE0F68
    bne.w D_FE0704
    bsr.w L_FE0FF0
    move.l d1,[ParityLatchAddress].w
    suba.l #$00000001,a1
    move.l a1,[ParityFoundAddress].w
    move.l d4,[ParityReadData].w
    btst #$05,d1
    bne L_FE0FC6
    move.l a1,d1
    andi.l #$00000003,d1
    move.l d1,d2
    beq L_FE0FA6
L_FE0FA0:
    lsl.l #8,d0
    subq.w #1,d1
    bne L_FE0FA0
L_FE0FA6:
    rol.l #8,d0
    andi.l #$000000FF,d0
    eor.b d4,d0
    beq L_FE0FD0
    btst #$00,d2
    bne L_FE0FBA
    lsl.w #8,d0
L_FE0FBA:
    movea.w #MemoryTestResults,a3
    move.l a1,d4
    move.l d0,d3
    bsr.w L_FE0874
L_FE0FC6:
    tst.b [HardErrorDetectOff]
    bra.w L_FE0764
L_FE0FD0:
    move.l a1,d1
    btst #$00,d1
    beq L_FE0FE0
    move.b #$14,[ParityErrorColumn].w
    bra L_FE0FE6
L_FE0FE0:
    move.b #$09,[ParityErrorColumn].w
L_FE0FE6:
    moveq #$11,d2
    lsr.l d2,d1
    move.b d1,[ParityErrorRow].w
    bra L_FE0FC6
L_FE0FF0:
    clr.l d1
    move.w [ErrorLatch],d1
    move.w d1,[MemoryErrorLatch].w
    lsl.l #5,d1
    rts
L_FE1000:
    movea.w #$1E12,a1
    bsr.w L_FE3574
L_FE1008:
    lea [D_FE10EE,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w L_FE10D0
    addq.l #2,a0
    moveq #$00,d1
    moveq #$00,d0
L_FE101A:
    move.b #$02,[a0]
    move.w [a7],[a7]
    move.b [a0],d2
    cmp.b d1,d2
    beq L_FE102A
    moveq #$01,d0
    bra L_FE108E
L_FE102A:
    move.w [a7],[a7]
    move.b #$02,[a0]
    addq.l #1,d1
    move.b d1,[a0]
    bne L_FE101A
    bra L_FE1048
D_FE1038:
    .byte $09, $00, $04, $4D, $0B, $50, $0C, $00, $0D, $00, $0E, $13, $03, $C1, $05, $EA
L_FE1048:
    lea [D_FE1038,pc],a2
    move.w #$0010,d1
    subq.l #2,a0
    bsr L_FE10BE
    moveq #$00,d1
    moveq #-$01,d3
L_FE1058:
    btst #$02,[a0]
    bne L_FE1066
    dbf d3,L_FE1058
    addq.w #2,d0
    bra L_FE108A
L_FE1066:
    move.w [a7],[a7]
    move.b d1,[$0004,a0]
L_FE106C:
    btst #$00,[a0]
    bne L_FE107A
    dbf d3,L_FE106C
    addq.w #4,d0
    bra L_FE108A
L_FE107A:
    move.w [a7],[a7]
    move.b [$0004,a0],d2
    cmp.b d1,d2
    bne L_FE108C
    moveq #-$01,d3
    addq.b #1,d1
    bne L_FE1058
L_FE108A:
    bra L_FE108E
L_FE108C:
    addq.w #8,d0
L_FE108E:
    move.b d0,[SccTestResult].w
    beq L_FE10B4
    btst #$00,d0
    beq L_FE109E
    bset #$0F,d7
L_FE109E:
    lsr.w #1,d0
    tst.b d0
    beq L_FE10A8
    bset #$10,d7
L_FE10A8:
    bsr L_FE10D0
    tst.l d7
    bmi.w L_FE1008
    bra.w L_FE139A
L_FE10B4:
    bsr L_FE10D0
    tst.l d7
    bmi.w L_FE1008
    bra L_FE110C
L_FE10BE:
    move.b [a0],d2
    bra L_FE10C4
L_FE10C2:
    move.b [a2]+,[a0]
L_FE10C4:
    dbf d1,L_FE10C2
    rts
D_FE10CA:
    .byte $02, $00, $09, $C0
D_FE10CE:
    .byte $05, $82
L_FE10D0:
    movea.l #$00FCD241,a0
    lea [D_FE10CA,pc],a2
    moveq #$04,d1
    bsr L_FE10BE
    moveq #$0C,d0
    bsr.w L_FE0AE2
    lea [D_FE10CE,pc],a2
    moveq #$02,d1
    bsr L_FE10BE
    rts
D_FE10EE:
    cmpa.l #$00FCD241,a0
    bne L_FE10FA
    moveq #$38,d0
    bra L_FE10FC
L_FE10FA:
    moveq #$37,d0
L_FE10FC:
    tst.l d7
    bpl L_FE1108
    movea.w #$0480,a7
    bra.w L_FE1008
L_FE1108:
    bra.w L_FE0918
L_FE110C:
    lea [D_FE1186,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCC001,a0
    moveq #$03,d5
    move.w #$0051,d6
    moveq #$2F,d0
    bsr.w L_FE373A
    move.b [$0030,a0],d0
    move.b d0,[DiskRomId].w
    moveq #$02,d1
    bsr.w L_FE1678
    bsr L_FE1198
    clr.l d2
    movea.l #$00FCD901,a1
    andi.b #$BF,[$0010,a1]
    move.l #$001C8000,d0
L_FE114A:
    btst #$06,[a1]
    bne L_FE1156
    subq.l #1,d0
    bne L_FE114A
    moveq #$39,d2
L_FE1156:
    move.b [$0016,a0],[DiskSelfTestResult].w
    bne L_FE1174
    tst.b d2
    bne L_FE1174
    moveq #$55,d0
    move.b d0,[$0002,a0]
    cmp.b [$0002,a0],d0
    bne L_FE1174
    bsr.w L_FE1D46
    bcc L_FE1180
L_FE1174:
    bset #$11,d7
    tst.l d7
    bmi L_FE110C
    bra.w L_FE139A
L_FE1180:
    tst.l d7
    bmi L_FE110C
    bra L_FE11C0
D_FE1186:
    moveq #$39,d0
    tst.l d7
    bpl L_FE1194
    movea.w #$0480,a7
    bra.w L_FE110C
L_FE1194:
    bra.w L_FE0918
L_FE1198:
    clr.l d0
    move.b [FloppyRomId],d1
    tst.b d1
    bpl L_FE11BA
    btst #$05,d1
    beq L_FE11AE
    moveq #$01,d0
    bra L_FE11BA
L_FE11AE:
    btst #$06,d1
    beq L_FE11B8
    moveq #$02,d0
    bra L_FE11BA
L_FE11B8:
    moveq #$03,d0
L_FE11BA:
    move.b d0,[SystemType].w
    rts
L_FE11C0:
    lea [D_FE0916,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w L_FE0AEE
    bsr.w L_FE0ACC
    movea.l #$00FCDD81,a0
    move.b #$C9,[$0018,a0]
    bsr L_FE11E2
    bra.w L_FE128C
L_FE11E2:
    movea.l [Scratch].w,a1
    movea.w #$02C0,a2
L_FE11EA:
    bsr.w L_FE0A7E
    bcs L_FE1258
    cmpi.b #$FF,d0
    bne L_FE121A
    bsr.w L_FE0A7E
    bcs L_FE1258
    cmpi.b #$FE,d0
    bne L_FE1238
    bsr.w L_FE0A7E
    bcs L_FE1258
    cmpi.b #$C4,d0
    bne L_FE121A
    move.b #$0F,[BootDevice].w
    bset #$1C,d7
    bra L_FE11EA
L_FE121A:
    tst.b d0
    bpl L_FE123C
    cmpi.b #$FD,d0
    beq L_FE11EA
    cmpi.b #$86,d0
    bne L_FE1232
    bset #$02,[RomFlags].w
    bra L_FE11EA
L_FE1232:
    bset #$1D,d7
    bra L_FE11EA
L_FE1238:
    bsr L_FE125E
    bra L_FE11EA
L_FE123C:
    cmpi.b #$06,d0
    bne L_FE124A
    bclr #$04,[RomFlags].w
    bra L_FE11EA
L_FE124A:
    cmpi.b #$7F,d0
    bne L_FE1256
    bclr #$03,[RomFlags].w
L_FE1256:
    bra L_FE11EA
L_FE1258:
    move.l a1,[Scratch].w
    rts
L_FE125E:
    lea [D_FE127A,pc],a3
    clr.l d2
L_FE1264:
    cmp.b [a3]+,d0
    beq L_FE1270
    addq.w #1,d2
    tst.b [a3]
    bne L_FE1264
    moveq #$7F,d2
L_FE1270:
    move.b d2,[BootDevice].w
    bset #$1C,d7
    rts
D_FE127A:
    .byte $F4, $F1, $F2, $F3, $E4, $01, $E1, $E2, $01, $E3, $D0, $01, $01, $01, $01, $01
    .byte $AF
D_FE128B:
    .byte $00
L_FE128C:
    bsr ReadClock
    tst.l d7
    bmi L_FE128C
    btst #$0E,d7
    bne.w L_FE139A
    bsr.w L_FE35C6
    bra L_FE12EE
ReadClock:
    move sr,-[a7]
    ori #$0700,sr
    moveq #$02,d0
    bsr.w SendCopsCommand
    bcs L_FE12E2
    movea.w #ClockSetting + 6,a2
L_FE12B2:
    movea.w #ClockSetting - 1,a1
    bsr.w L_FE0A7E
    bcs L_FE12E2
    cmpi.b #$80,d0
    bne L_FE12B2
    bsr.w L_FE0A7E
    bcs L_FE12E2
    andi.b #$F0,d0
    cmpi.b #$E0,d0
    bne L_FE12B2
    moveq #$05,d1
L_FE12D4:
    bsr.w L_FE0A7E
    bcs L_FE12E2
    subq.w #1,d1
    bne L_FE12D4
    move [a7]+,sr
    rts
L_FE12E2:
    bset #$0E,d7
    move [a7]+,sr
    ori #$01,ccr
    rts
L_FE12EE:
    movea.w #$1E20,a1
    bsr.w L_FE3574
L_FE12F6:
    moveq #$01,d4
    bsr L_FE1306
    tst.l d7
    bmi L_FE12F6
    bsr.w L_FE35CE
    bra.w L_FE139A
L_FE1306:
    movem.l d1/a1-a3,-[a7]
    movea.l a7,a6
    clr.l d1
    movea.w #SlotCardIds,a1
    movea.l #$00FC0001,a2
    movea.l [BusErrorVector].w,a5
    lea [D_FE1332,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr L_FE1380
    bcc L_FE1334
    bset #$19,d7
    bra L_FE1334
D_FE1332:
    clr.w [a1]+
L_FE1334:
    movea.l #$00FC4001,a2
    lea [D_FE1350,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr L_FE1380
    bcc L_FE1352
    bset #$1A,d7
    bra L_FE1352
D_FE1350:
    clr.w [a1]+
L_FE1352:
    movea.l #$00FC8001,a2
    lea [D_FE136E,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr L_FE1380
    bcc L_FE1370
    bset #$1B,d7
    bra L_FE1370
D_FE136E:
    clr.w [a1]+
L_FE1370:
    ori #$0700,sr
    move.l a5,[BusErrorVector].w
    movea.l a6,a7
    movem.l [a7]+,d1/a1-a3
    rts
L_FE1380:
    cmpi.w #$FFFF,d1
    beq L_FE1396
    move.w d1,[a1]+
    bmi L_FE1390
    btst #$0E,d1
    beq L_FE1394
L_FE1390:
    bsr.w L_FE21CC
L_FE1394:
    rts
L_FE1396:
    clr.w [a1]+
    rts
L_FE139A:
    bsr.w SaveRegisters
    lea [D_FE13AA,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w L_FE1198
D_FE13AA:
    bsr.w L_FE06E2
    movea.w #$0480,a7
    bsr.w L_FE0886
    bsr.w L_FE30DA
    move.l d7,d0
    andi.l #$0E7FFFFF,d0
    tst.l d0
    beq.w L_FE15E6
    move.l d7,d0
    andi.l #$0000000F,d0
    tst.l d0
    beq L_FE140E
    lea [D_FE398B,pc],a2
    btst #$01,d7
    beq L_FE13E8
    moveq #$29,d0
    bsr.w L_FE14EA
    bra.w L_FE0780
L_FE13E8:
    bsr.w L_FE16CC
    bsr.w L_FE16CC
    bsr.w L_FE16C8
    btst #$00,d7
    beq L_FE13FE
    moveq #$28,d0
    bra L_FE140A
L_FE13FE:
    btst #$02,d7
    beq L_FE1408
    moveq #$2A,d0
    bra L_FE140A
L_FE1408:
    moveq #$2B,d0
L_FE140A:
    bra.w L_FE15C0
L_FE140E:
    move.l d7,d0
    andi.l #$000003F0,d0
    tst.l d0
    beq L_FE145E
    bsr.w L_FE16CC
    bsr.w L_FE16C8
    lea [D_FE3D54,pc],a2
    btst #$04,d7
    beq L_FE1430
    moveq #$2C,d0
    bra L_FE145A
L_FE1430:
    btst #$05,d7
    beq L_FE143A
    moveq #$2D,d0
    bra L_FE145A
L_FE143A:
    btst #$06,d7
    beq L_FE1444
    moveq #$2E,d0
    bra L_FE145A
L_FE1444:
    btst #$07,d7
    beq L_FE144E
    moveq #$2F,d0
    bra L_FE145A
L_FE144E:
    btst #$08,d7
    beq L_FE1458
    moveq #$30,d0
    bra L_FE145A
L_FE1458:
    moveq #$31,d0
L_FE145A:
    bra.w L_FE15C0
L_FE145E:
    move.l d7,d0
    andi.l #$001FDC00,d0
    tst.l d0
    beq.w L_FE14F8
    lea [D_FE394B,pc],a2
    btst #$0A,d7
    beq L_FE147E
    moveq #$32,d0
    bsr L_FE14EA
    bra.w D_FE08B0
L_FE147E:
    bsr.w L_FE16CC
    bsr.w L_FE16C8
    bsr.w L_FE16CC
    btst #$0B,d7
    beq L_FE1494
    moveq #$33,d0
    bra L_FE14E6
L_FE1494:
    btst #$0C,d7
    beq L_FE14A2
    moveq #$34,d0
    bsr L_FE14EA
    bra.w L_FE08EA
L_FE14A2:
    btst #$0E,d7
    beq L_FE14AC
    moveq #$36,d0
    bra L_FE14E6
L_FE14AC:
    btst #$0F,d7
    beq L_FE14B6
    moveq #$37,d0
    bra L_FE14E6
L_FE14B6:
    btst #$10,d7
    beq L_FE14C0
    moveq #$38,d0
    bra L_FE14E6
L_FE14C0:
    btst #$11,d7
    beq L_FE14CA
    moveq #$39,d0
    bra L_FE14E6
L_FE14CA:
    btst #$12,d7
    beq L_FE14D4
    moveq #$3A,d0
    bra L_FE14E6
L_FE14D4:
    btst #$13,d7
    beq L_FE14DE
    moveq #$3B,d0
    bra L_FE14E6
L_FE14DE:
    btst #$14,d7
    beq L_FE14E6
    moveq #$3C,d0
L_FE14E6:
    bra.w L_FE15C0
L_FE14EA:
    bsr.w L_FE34DA
    bsr.w L_FE1622
    bset #$1F,d7
    rts
L_FE14F8:
    btst #$0D,d7
    beq L_FE1514
    bsr.w L_FE16C8
    bsr.w L_FE16CC
    bsr.w L_FE16C8
    lea [D_FE3BA5,pc],a2
    moveq #$35,d0
    bra.w L_FE15C0
L_FE1514:
    move.l d7,d0
    andi.l #$00600000,d0
    tst.l d0
    beq.w L_FE1590
    bsr.w L_FE16CC
    bsr.w L_FE16C8
    bsr.w L_FE16C8
    cmpi.l #$00080000,[MemorySize].w
    bgt L_FE154C
    move.l [MemoryBottom].w,d0
L_FE153C:
    cmpi.l #$00100000,d0
    blt L_FE1548
    moveq #$01,d1
    bra L_FE154A
L_FE1548:
    moveq #$02,d1
L_FE154A:
    bra L_FE1572
L_FE154C:
    btst #$16,d7
    beq L_FE1558
    move.l [ParityErrorAddress].w,d0
    bra L_FE153C
L_FE1558:
    movea.w #MemoryTestResults,a0
    moveq #$08,d0
L_FE155E:
    tst.w [a0]+
    bne L_FE1566
    subq.w #1,d0
    bne L_FE155E
L_FE1566:
    cmpi.b #$04,d0
    bgt L_FE1570
    moveq #$01,d1
    bra L_FE1572
L_FE1570:
    moveq #$02,d1
L_FE1572:
    btst #$15,d7
    beq L_FE1580
    moveq #$46,d0
    move.b d1,[MemoryBoardInError].w
    bra L_FE1582
L_FE1580:
    moveq #$47,d0
L_FE1582:
    move.l d7,[PowerUpStatus].w
    lea [D_FE39CE,pc],a2
    bsr.w L_FE3450
    bra L_FE15C4
L_FE1590:
    bsr.w L_FE16C8
    bsr.w L_FE16CC
    bsr.w L_FE16CC
    lea [D_FE3A14,pc],a2
    btst #$1B,d7
    beq L_FE15AA
    moveq #$03,d1
    bra L_FE15B6
L_FE15AA:
    btst #$1A,d7
    beq L_FE15B4
    moveq #$02,d1
    bra L_FE15B6
L_FE15B4:
    moveq #$01,d1
L_FE15B6:
    move.b [DeviceError].w,d0
    bsr.w L_FE3450
    bra L_FE15C4
L_FE15C0:
    bsr.w L_FE34DA
L_FE15C4:
    move.l d7,[PowerUpStatus].w
    bsr.w L_FE1622
L_FE15CC:
    bsr.w L_FE11E2
    bsr.w L_FE0920
    bsr.w L_FE2FCC
    bra.w L_FE259C
    movea.w #$0480,a7
    bsr.w L_FE06E2
    bra L_FE15CC
L_FE15E6:
    move.l d7,d0
    andi.l #$01800000,d0
    tst.l d0
    beq L_FE161E
    btst #$17,d7
    beq L_FE15FE
    lea [D_FE3BA5,pc],a2
    bra L_FE1612
L_FE15FE:
    bsr.w L_FE1836
    bcs L_FE161A
    btst #$07,[ParameterOptions]
    beq L_FE161A
    lea [D_FE3C2B,pc],a2
L_FE1612:
    bsr.w L_FE3556
    bra.w L_FE16B8
L_FE161A:
    bclr #$18,d7
L_FE161E:
    bra.w L_FE16DE
L_FE1622:
    movem.l d0-d3,-[a7]
    move.w #$0097,d5
    move.w #$0012,d6
    bra L_FE1634
DisplayErrorCode:
    movem.l d0-d3,-[a7]
L_FE1634:
    andi.l #$0000FFFF,d0
    moveq #$01,d1
    tst.w d0
    beq L_FE1666
    clr.l d2
    clr.l d3
L_FE1644:
    divu #$000A,d0
    swap d0
    move.b d0,d2
    ror.l #4,d2
    addq.w #1,d3
    clr.w d0
    swap d0
    tst.w d0
    beq L_FE165A
    bra L_FE1644
L_FE165A:
    rol.l #4,d2
    move.b d2,d0
    subq.w #1,d3
    beq L_FE1666
    bsr L_FE1678
    bra L_FE165A
L_FE1666:
    bsr L_FE166E
    movem.l [a7]+,d0-d3
    rts
L_FE166E:
    bsr L_FE1678
    addi.w #$000A,d5
    moveq #$01,d6
    rts
L_FE1678:
    movem.l d0-d2,-[a7]
    moveq #$08,d2
L_FE167E:
    cmp.b d1,d2
    beq L_FE1688
    rol.l #4,d0
    subq.w #1,d2
    bra L_FE167E
L_FE1688:
    rol.l #4,d0
    bsr L_FE1696
    subq.w #1,d1
    bne L_FE1688
    movem.l [a7]+,d0-d2
    rts
L_FE1696:
    move.l d0,-[a7]
    andi.w #$000F,d0
    cmpi.b #$09,d0
    bhi L_FE16A8
    ori.b #$30,d0
    bra L_FE16B0
L_FE16A8:
    subi.b #$09,d0
    ori.b #$40,d0
L_FE16B0:
    bsr.w L_FE373A
    move.l [a7]+,d0
    rts
L_FE16B8:
    bsr L_FE16C8
    bsr L_FE16C8
    bsr L_FE16CC
    bsr.w L_FE0AD4
    bsr.w L_FE30DA
    bra L_FE16E2
L_FE16C8:
    moveq #$20,d0
    bra L_FE16CE
L_FE16CC:
    moveq #$60,d0
L_FE16CE:
    move.w #$00FA,d1
    moveq #$04,d2
    bsr.w Beep
    bsr.w L_FE0ACC
    rts
L_FE16DE:
    clr.l [PowerUpStatus].w
L_FE16E2:
    bsr.w L_FE2FCC
L_FE16E6:
    clr.l d0
    btst #$1C,d7
    beq L_FE16FE
    move.b [BootDevice].w,d0
    cmpi.b #$0F,d0
    bne L_FE1754
    bsr.w L_FE184E
    bra L_FE1754
L_FE16FE:
    btst #$1D,d7
    bne.w L_FE18F8
    bsr.w L_FE1836
    bcc L_FE1722
    tst.b [SystemType].w
    beq L_FE171E
    moveq #$01,d2
    bsr.w L_FE1A36
    beq L_FE171E
    moveq #$01,d0
    bra L_FE172C
L_FE171E:
    moveq #$02,d0
    bra L_FE172C
L_FE1722:
    move.b [ParameterBootDevice],d0
    lsr.b #4,d0
    bra L_FE1754
L_FE172C:
    move.w #$1000,d1
    move.w #$1800,d4
    bsr.w L_FE18D6
    bne L_FE1754
    move.w d2,d3
    move.w #$8001,d1
    move.w #$9FFF,d4
    bsr.w L_FE18D6
    beq L_FE174E
    move.w d3,d2
    bpl L_FE1754
L_FE174E:
    mulu #$0003,d2
    move.w d2,d0
L_FE1754:
    move.b d0,[BootDevice].w
    tst.b d0
    bne L_FE176A
    tst.b [SystemType].w
    beq L_FE1766
L_FE1762:
    bra.w L_FE1ECE
L_FE1766:
    clr.b d0
    bra L_FE1774
L_FE176A:
    cmpi.b #$01,d0
    bne L_FE1778
    move.b #$80,d0
L_FE1774:
    bra.w L_FE1BCC
L_FE1778:
    cmpi.b #$02,d0
    beq L_FE1762
    cmpi.b #$04,d0
    bgt L_FE178C
    movea.l #$00FC0001,a1
    bra L_FE17A6
L_FE178C:
    cmpi.b #$07,d0
    bgt L_FE179A
    movea.l #$00FC4001,a1
    bra L_FE17A6
L_FE179A:
    cmpi.b #$0A,d0
    bgt L_FE17AA
    movea.l #$00FC8001,a1
L_FE17A6:
    bra.w L_FE215E
L_FE17AA:
    cmpi.b #$0F,d0
    beq.w L_FE223A
    cmpi.b #$10,d0
    bne L_FE182E
    bclr #$00,[RomFlags].w
    bset #$01,[RomFlags].w
    bsr.w L_FE3114
    bsr.w L_FE3164
    lea [D_FE1820,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w L_FE1836
    bcs L_FE1818
    move.b [ParameterBootDevice],d0
    lsr.b #4,d0
    cmpi.b #$0F,d0
    bne L_FE1818
    clr.b [ParameterBootDevice]
    bclr #$06,[ParameterOptions]
    lea [LoopCountText,pc],a3
    bsr.w L_FE3700
    movea.l #ParameterLoopCount,a0
    movep.w [$0000,a0],d0
    moveq #$04,d1
    bsr.w L_FE166E
    moveq #$0C,d6
    bsr.w L_FE24CA
    bsr.w L_FE2510
L_FE1818:
    bsr.w L_FE06E2
    bra.w L_FE259C
D_FE1820:
    lea [ParameterMemoryErrorText,pc],a3
    lea [D_FE394B,pc],a2
    clr.l d0
    bra.w Monitor
L_FE182E:
    bsr.w L_FE270C
    bra.w L_FE18F8
L_FE1836:
    movem.l d0-d1/a0,-[a7]
    movea.l #$00FCC181,a0
    move.w #$001F,d0
    move.w d0,d1
    bsr VerifyChecksum
    movem.l [a7]+,d0-d1/a0
    rts
L_FE184E:
    movem.l d0-d1/a0,-[a7]
    lsl.b #4,d0
    move.b [ParameterBootDevice],d1
    andi.b #$0F,d1
    or.b d1,d0
    move.b d0,[ParameterBootDevice]
    bset #$06,[ParameterOptions]
    movea.l #$00FCC181,a0
    moveq #$1E,d0
    bsr WriteChecksum
    movem.l [a7]+,d0-d1/a0
    rts
WriteChecksum:
    move.w d0,d1
    bsr VerifyChecksum
    not.w d3
    addq.w #1,d3
    movep.w d3,[$0000,a0]
    rts
VerifyChecksum:
    clr.l d2
    clr.l d3
L_FE1890:
    tst.w d1
    beq L_FE189C
    movep.w [$0000,a0],d2
    addq.l #4,a0
    bra L_FE189E
L_FE189C:
    move.w [a0]+,d2
L_FE189E:
    add.w d2,d3
    rol.w #1,d3
    dbf d0,L_FE1890
    tst.w d3
    beq L_FE18AE
    ori #$01,ccr
L_FE18AE:
    rts
L_FE18B0:
    movem.l d2/a2-a3,-[a7]
    lea [D_FE127A,pc],a2
    lea [D_FE128B,pc],a3
    clr.l d2
L_FE18BE:
    cmp.b d2,d0
    beq L_FE18CE
    addq.w #1,d2
    addq.l #1,a2
    cmpa.l a2,a3
    bne L_FE18BE
    moveq #$02,d0
    bra L_FE18D0
L_FE18CE:
    move.b [a2],d0
L_FE18D0:
    movem.l [a7]+,d2/a2-a3
    rts
L_FE18D6:
    movem.l d0/d3,-[a7]
    moveq #$00,d2
    moveq #$02,d3
    lea [SlotCardIds].w,a0
L_FE18E2:
    addq.w #1,d2
    move.w [a0]+,d0
    and.w d4,d0
    cmp.w d1,d0
    beq L_FE18F2
    dbf d3,L_FE18E2
    tst.w d2
L_FE18F2:
    movem.l [a7]+,d0/d3
    rts
L_FE18F8:
    andi.b #$0F,[RomFlags].w
    clr.w [D_00053A].w
    moveq #$01,d6
    tst.b [SystemType].w
    bne L_FE190C
    addq.w #1,d6
L_FE190C:
    moveq #$01,d2
    bsr.w L_FE1A36
    bne L_FE1916
    addq.w #1,d6
L_FE1916:
    clr.l d4
    bsr.w L_FE1306
    lea [SlotCardIds].w,a0
    move.w [a0]+,d0
    bpl L_FE1936
    movea.l #$00FC0001,a2
    bsr.w L_FE1B9A
    bcs L_FE1936
    andi.w #$0003,d3
    add.w d3,d6
L_FE1936:
    move.w [a0]+,d0
    bpl L_FE194C
    movea.l #$00FC4001,a2
    bsr.w L_FE1B9A
    bcs L_FE194C
    andi.w #$0003,d3
    add.w d3,d6
L_FE194C:
    move.w [a0]+,d0
    bpl L_FE1962
    movea.l #$00FC8001,a2
    bsr.w L_FE1B9A
    bcs L_FE1962
    andi.w #$0003,d3
    add.w d3,d6
L_FE1962:
    cmpi.b #$0A,d6
    ble L_FE196A
    moveq #$0A,d6
L_FE196A:
    moveq #$12,d0
    move.l d6,d1
    mulu #$0022,d1
    lea [StartupFromText,pc],a3
    bsr.w L_FE27D0
    move.w #$05A2,[D_000530].w
    move.w #$0658,[D_000532].w
    move.b [SystemType].w,d0
    beq L_FE19A0
    cmpi.b #$03,d0
    bne L_FE19AE
    clr.l d2
    bsr.w L_FE1A36
    bne L_FE19AE
    lea [D_FE3ADA,pc],a2
    bra L_FE19A6
L_FE19A0:
    lea [D_FE3B1E,pc],a2
    moveq #$01,d1
L_FE19A6:
    moveq #$00,d2
    moveq #-$01,d3
    bsr.w L_FE1A94
L_FE19AE:
    lea [D_FE3B1E,pc],a2
    moveq #$02,d1
    moveq #$01,d2
    moveq #-$01,d3
    bsr.w L_FE1A94
    clr.l d2
    cmpi.b #$03,d0
    beq L_FE19D6
    bsr.w L_FE1A36
    bne L_FE19D6
    lea [D_FE3A9F,pc],a2
    moveq #$02,d2
    moveq #-$01,d3
    bsr.w L_FE1A94
L_FE19D6:
    clr.l d0
    lea [SlotCardIds].w,a0
    move.w [a0]+,d0
    bpl L_FE19EE
    movea.l #$00FC0001,a2
    moveq #$01,d1
    moveq #$03,d2
    bsr.w L_FE1B44
L_FE19EE:
    move.w [a0]+,d0
    bpl L_FE1A00
    movea.l #$00FC4001,a2
    moveq #$02,d1
    moveq #$06,d2
    bsr.w L_FE1B44
L_FE1A00:
    move.w [a0]+,d0
    bpl L_FE1A14
    movea.l #$00FC8001,a2
    moveq #$03,d1
    move.w #$0009,d2
    bsr.w L_FE1B44
L_FE1A14:
    bsr.w L_FE300E
    bset #$05,[RomFlags].w
    bsr.w L_FE2C46
    bcs.w L_FE26E6
    bsr.w L_FE125E
    bsr.w L_FE2FEA
    bsr.w L_FE30DA
    bra.w L_FE16E6
L_FE1A36:
    movem.l d0/d2/d4/d6/a0,-[a7]
    bsr.w L_FE1FF0
    bne L_FE1A8E
    bsr.w L_FE2132
    tst.b d0
    beq L_FE1A66
    tst.b d2
    beq L_FE1A8C
    clr.l d0
    bsr.w L_FE1EA6
    bsr.w L_FE212A
    movem.l d0/a0,-[a7]
    bsr.w L_FE30DA
    movem.l [a7]+,d0/a0
    tst.b d0
    bne L_FE1A84
L_FE1A66:
    andi.b #$EF,[a0]
    bsr.w L_FE20FC
    bne L_FE1A7A
    cmpi.b #$01,[$0078,a0]
    beq L_FE1A7A
    moveq #$52,d0
L_FE1A7A:
    moveq #$00,d3
    bsr.w L_FE210E
    bsr.w L_FE2122
L_FE1A84:
    clr.b [$0018,a0]
    ori.b #$18,[a0]
L_FE1A8C:
    tst.w d0
L_FE1A8E:
    movem.l [a7]+,d0/d2/d4/d6/a0
    rts
L_FE1A94:
    movem.l d0/a1,-[a7]
    move.w d2,d0
    bsr.w L_FE18B0
    movea.w [D_000530].w,a1
    bsr L_FE1AAA
    movem.l [a7]+,d0/a1
    rts
L_FE1AAA:
    movem.l d0-d4/a0/a2/a5,-[a7]
    lea [D_00053A].w,a0
    move.w [a0],d2
    mulu #$0005,d2
    add.w d2,d2
    addq.w #1,[a0]+
    move.w d0,[$00,a0,d2.w]
    bsr.w L_FE271A
    move.w d0,d4
    bsr.w L_FE3406
    mulu #$0008,d6
    move.w d6,[$02,a0,d2.w]
    move.w d5,[$04,a0,d2.w]
    move.w #$0090,d0
    add.w d0,d6
    move.w d6,[$06,a0,d2.w]
    addi.w #$0022,d5
    move.w d5,[$08,a0,d2.w]
    suba.l a6,a6
    movea.w [D_000532].w,a6
    movea.l a6,a1
    adda.l [ScreenBase].w,a6
    tst.b d3
    bpl L_FE1B0C
    bsr.w L_FE35E2
    lea [D_FE3B1E,pc],a0
    cmpa.l a0,a2
    bne L_FE1B10
    movea.l a1,a5
    bsr.w L_FE3464
    bra L_FE1B10
L_FE1B0C:
    bsr.w L_FE3424
L_FE1B10:
    adda.w #$0445,a1
    bsr.w L_FE3406
    clr.w d0
    bsr.w L_FE373A
    move.w d4,d0
    bsr.w L_FE373A
    movea.w [D_000530].w,a1
    adda.w #$0BF4,a1
    move.w a1,[D_000530].w
    movea.w [D_000532].w,a1
    adda.w #$0BF4,a1
    move.w a1,[D_000532].w
    nop
    movem.l [a7]+,d0-d4/a0/a2/a5
    rts
L_FE1B44:
    movem.l d0-d4/a0-a2,-[a7]
    btst #$0D,d0
    bne L_FE1B68
    lea [D_FE3A14,pc],a2
    moveq #-$01,d3
    movea.w [D_000532].w,a1
    bsr.w L_FE1A94
    lea [D_FE3A14,pc],a2
    movea.l a1,a5
    bsr.w L_FE3464
    bra L_FE1B94
L_FE1B68:
    bsr L_FE1B9A
    bcs L_FE1B94
    movea.l #$0001FFFC,a1
    move.l d3,d4
    andi.w #$0003,d4
    movea.l a2,a0
    move.w [a0]+,d1
    movea.l a1,a2
    adda.w d1,a2
    bsr.w L_FE1A94
    subq.w #1,d4
    beq L_FE1B94
    move.w [a0]+,d1
    addq.w #1,d2
    movea.l a1,a2
    adda.w d1,a2
    bsr.w L_FE1A94
L_FE1B94:
    movem.l [a7]+,d0-d4/a0-a2
    rts
L_FE1B9A:
    movem.l d0/d2,-[a7]
    btst #$0D,d0
    beq L_FE1BC4
    clr.l d4
    bsr.w L_FE21CC
    bcs L_FE1BC6
    clr.l d3
    move.w [BootLoad + 4],d3
    bset #$00,d3
    movea.l #BootLoad - 4,a2
    adda.l d3,a2
    move.b [a2]+,d3
    bra L_FE1BC6
L_FE1BC4:
    moveq #$01,d3
L_FE1BC6:
    movem.l [a7]+,d0/d2
    rts
L_FE1BCC:
    lea [D_FE1186,pc],a3
    move.l a3,[BusErrorVector].w
    move.b d0,[D_000535].w
    bsr.w L_FE1EA6
    movea.l #$00FCC001,a0
    movea.l #BootLoad - 12,a1
    movea.l #BootLoad,a2
    clr.l d1
    andi.l #$000000FF,d0
    tst.w d0
    bne L_FE1C02
    move.b #$08,[$0002,a0]
    bra L_FE1C08
L_FE1C02:
    move.b #$80,[$0002,a0]
L_FE1C08:
    ror.l #8,d0
    or.l d0,d1
    move.b #$86,[a0]
    bsr.w L_FE1E04
    bcs.w L_FE1C98
    movea.l #$00FCDD81,a3
    bclr #$04,[$0004,a3]
    bsr.w L_FE1E72
    bcs.w L_FE1C98
    clr.w d0
    bsr.w L_FE1D70
    bcc L_FE1C3E
    cmpi.b #$27,d0
    beq.w L_FE1C9A
    bra L_FE1C48
L_FE1C3E:
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq L_FE1C6C
L_FE1C48:
    move.b #$01,d1
    clr.w d0
    bsr.w L_FE1D70
    bcs L_FE1C9A
    clr.b d1
    clr.w d0
    bsr.w L_FE1D70
    bcs L_FE1C9A
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq L_FE1C6C
    moveq #$26,d0
    bra L_FE1C9A
L_FE1C6C:
    clr.l [DeviceError].w
    lea [D_FE1D0E,pc],a3
    lea [D_FE1D14,pc],a4
    bsr.w L_FE1EB0
    movea.l #BootLoad,a2
L_FE1C82:
    movem.l d0/a0,-[a7]
    bsr.w L_FE0AAA
    bsr.w L_FE0AC4
    clr.b [CopsResetCodes].w
    movem.l [a7]+,d0/a0
    jmp [a2]
L_FE1C98:
    moveq #$27,d0
L_FE1C9A:
    move.b d0,[DeviceError].w
    cmpi.b #$27,d0
    beq L_FE1CC4
    bsr.w L_FE1E72
    bcs L_FE1CBC
    move.b [$00BA,a0],[DeviceErrorData + 1].w
    move.b [$00C4,a0],[DeviceErrorData].w
    move.b [$0058,a0],[DeviceErrorData + 2].w
L_FE1CBC:
    bsr.w L_FE1E56
    bsr.w L_FE1D46
L_FE1CC4:
    bsr.w L_FE06E2
    bsr.w L_FE1D5C
    move.b [DeviceError].w,d0
    cmpi.b #$07,d0
    bne L_FE1CEA
    lea [D_FE3B56,pc],a2
    bsr.w L_FE352C
    movea.w #$287E,a5
    bsr.w L_FE3464
    bra.w L_FE1F3E
L_FE1CEA:
    cmpi.b #$17,d0
    beq L_FE1CFC
    cmpi.b #$26,d0
    beq L_FE1CFC
    cmpi.b #$4B,d0
    bne L_FE1D02
L_FE1CFC:
    bsr.w L_FE3450
    bra L_FE1D0A
L_FE1D02:
    lea [D_FE394B,pc],a2
    bsr.w L_FE34DA
L_FE1D0A:
    bra.w L_FE1F3A
D_FE1D0E:
    lea [D_FE1D14,pc],a4
    bra L_FE1D1C
D_FE1D14:
    lea [D_FE1D1A,pc],a4
    bra L_FE1D2A
D_FE1D1A:
    bra L_FE1CBC
L_FE1D1C:
    move.w [a7]+,[ExceptionFunctionCode].w
    move.l [a7]+,[ExceptionAddress].w
    move.w [a7]+,[ExceptionInstruction].w
    jmp [a4]
L_FE1D2A:
    move.w [a7]+,[ExceptionStatus].w
    move.l [a7]+,[ExceptionPc].w
    bsr.w SaveRegisters
    movea.w #$0480,a7
    bsr.w L_FE06AC
    moveq #$4B,d0
    move.b d0,[DeviceError].w
    jmp [a4]
L_FE1D46:
    movea.l #$00FCC001,a0
    move.b #$88,[$0002,a0]
    move.b #$87,[a0]
    bsr.w L_FE1E04
    rts
L_FE1D5C:
    lea [D_FE3D1E,pc],a2
    move.b [D_000535].w,d1
    tst.b d1
    bne L_FE1D6C
    moveq #$01,d1
    bra L_FE1D6E
L_FE1D6C:
    moveq #$02,d1
L_FE1D6E:
    rts
L_FE1D70:
    move.l #$00C00000,d2
ReadFloppySector:
    movem.l d3/a1-a4,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    bsr.w L_FE1E96
    movep.l d1,[$0004,a0]
    move.b d0,[$000C,a0]
    clr.b [$0002,a0]
    move.b #$81,[a0]
    bsr.w L_FE1E3E
    bcs L_FE1DF0
    move.b [$0010,a0],d0
    move.b #$CC,[$0002,a0]
    move.b #$85,[a0]
    bsr L_FE1E04
    bcs L_FE1DF0
    tst.b d0
    bne L_FE1DF2
    lea [$03E8,a0],a4
    movep.l [$0000,a4],d3
    move.l d3,[a1]+
    movep.l [$0008,a4],d3
    move.l d3,[a1]+
    movep.l [$0010,a4],d3
    move.l d3,[a1]+
    lea [$0400,a0],a4
    move.w #$001F,d0
L_FE1DCE:
    movep.l [$0000,a4],d3
    move.l d3,[a2]+
    movep.l [$0008,a4],d3
    move.l d3,[a2]+
    movep.l [$0010,a4],d3
    move.l d3,[a2]+
    movep.l [$0018,a4],d3
    move.l d3,[a2]+
    adda.w #$0020,a4
    dbf d0,L_FE1DCE
    bra L_FE1DFA
L_FE1DF0:
    moveq #$27,d0
L_FE1DF2:
    move [a7]+,sr
    ori #$01,ccr
    bra L_FE1DFE
L_FE1DFA:
    move [a7]+,sr
    clr.l d0
L_FE1DFE:
    movem.l [a7]+,d3/a1-a4
    rts
L_FE1E04:
    movem.l d3/a3,-[a7]
    move.l #$00120000,d3
    movea.l #$00FCC001,a0
    movea.l #$00FCD901,a3
    andi.b #$BF,[$0010,a3]
L_FE1E20:
    tst.b [a0]
    beq L_FE1E38
L_FE1E24:
    btst #$06,[a3]
    bne L_FE1E30
    subq.l #1,d3
    bne L_FE1E24
    bra L_FE1E34
L_FE1E30:
    subq.l #1,d3
    bne L_FE1E20
L_FE1E34:
    ori #$01,ccr
L_FE1E38:
    movem.l [a7]+,d3/a3
    rts
L_FE1E3E:
    move.l d2,d3
    movea.l #$00FCDD81,a3
L_FE1E46:
    btst #$04,[a3]
    bne L_FE1E54
    subq.l #1,d3
    bne L_FE1E46
    ori #$01,ccr
L_FE1E54:
    rts
L_FE1E56:
    bsr L_FE1E72
    bcs L_FE1E70
    move.l #$00180000,d2
    move.b #$02,[$0002,a0]
    move.b #$81,[a0]
    bsr L_FE1E3E
    bcs L_FE1E70
    bsr L_FE1E72
L_FE1E70:
    rts
L_FE1E72:
    move.b #$FF,[$0002,a0]
    move.b #$85,[a0]
    bsr L_FE1E04
    movea.l #$00FCDD81,a3
    moveq #$19,d3
L_FE1E86:
    btst #$04,[a3]
    beq L_FE1E94
    subq.w #1,d3
    bne L_FE1E86
    ori #$01,ccr
L_FE1E94:
    rts
L_FE1E96:
    movea.l #$00FCDD81,a3
    btst #$04,[a3]
    beq L_FE1EA4
    bsr L_FE1E72
L_FE1EA4:
    rts
L_FE1EA6:
    lea [D_FE3A3D,pc],a2
    bsr.w L_FE352C
    rts
L_FE1EB0:
    movea.w #$0008,a0
    move.l a3,[a0]+
    move.l a3,[a0]+
    moveq #$14,d1
L_FE1EBA:
    move.l a4,[a0]+
    subq.w #1,d1
    bne L_FE1EBA
    movea.w #$0080,a0
    moveq #$20,d1
L_FE1EC6:
    move.l a4,[a0]+
    subq.w #1,d1
    bne L_FE1EC6
    rts
L_FE1ECE:
    bsr L_FE1EA6
    movea.l #BootLoad - 20,a1
    movea.l #BootLoad,a2
    clr.l d1
    move.l #$01200000,d2
    moveq #$0A,d3
    moveq #$03,d4
    bsr.w ReadHardDiskBlock
    bcs L_FE1F10
    move.w [$0004,a1],d0
    cmpi.w #$AAAA,d0
    beq L_FE1EFC
    moveq #$54,d0
    bra L_FE1F10
L_FE1EFC:
    lea [D_FE1F5E,pc],a3
    lea [D_FE1F66,pc],a4
    bsr L_FE1EB0
    movea.l #BootLoad,a2
    bra.w L_FE1C82
L_FE1F10:
    cmpi.b #$03,[SystemType].w
    beq L_FE1F1E
    lea [D_FE3A9F,pc],a2
    bra L_FE1F22
L_FE1F1E:
    lea [D_FE3ADA,pc],a2
L_FE1F22:
    cmpi.b #$50,d0
    bne L_FE1F36
    btst #$1C,d7
    bne L_FE1F36
    bsr.w L_FE30DA
    bra.w L_FE182E
L_FE1F36:
    bsr.w L_FE34DA
L_FE1F3A:
    bsr.w L_FE1622
L_FE1F3E:
    bsr.w L_FE16C8
    bsr.w L_FE16C8
    bsr.w L_FE16C8
    bsr.w L_FE3114
    andi.b #$FC,[RomFlags].w
    bset #$00,[RomFlags].w
    bra.w L_FE259C
D_FE1F5E:
    lea [D_FE1F66,pc],a4
    bra.w L_FE1D1C
D_FE1F66:
    lea [D_FE1F6E,pc],a4
    bra.w L_FE1D2A
D_FE1F6E:
    bra L_FE1F10
ReadHardDiskBlock:
    movem.l d2-d7/a1-a6,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    bsr L_FE1FF0
    beq L_FE1F82
    moveq #$50,d0
    bra L_FE1FDE
L_FE1F82:
    btst #$01,[a0]
    bne L_FE1F90
    subq.l #1,d2
    bne L_FE1F82
    moveq #$51,d0
    bra L_FE1FDE
L_FE1F90:
    bsr.w L_FE2048
    bcc L_FE1FAE
    bsr.w L_FE2122
    bsr.w L_FE2048
    bcc L_FE1FAE
    bsr.w L_FE2146
    bsr.w L_FE2122
    bsr.w L_FE2048
    bcs L_FE1FDE
L_FE1FAE:
    tst.w [DeviceErrorData + 1].w
    bpl L_FE1FBA
    bsr.w L_FE2048
    bcs L_FE1FDE
L_FE1FBA:
    tst.l [DeviceError].w
    beq L_FE1FD2
    move.l [DeviceError].w,d1
    move.l d1,d0
    andi.l #$C140C000,d0
    beq L_FE1FD2
    moveq #$53,d0
    bra L_FE1FDE
L_FE1FD2:
    moveq #$04,d0
    bsr L_FE2032
    moveq #$7F,d0
    movea.l a2,a1
    bsr L_FE2032
    bra L_FE1FE6
L_FE1FDE:
    move [a7]+,sr
    ori #$01,ccr
    bra L_FE1FEA
L_FE1FE6:
    move [a7]+,sr
    clr.l d0
L_FE1FEA:
    movem.l [a7]+,d2-d7/a1-a6
    rts
L_FE1FF0:
    clr.l d0
    movea.l #$00FCDD81,a3
    ori.b #$a0,[a3]
    ori.b #$a0,[$0004,a3]
    movea.l #$00FCD901,a0
    andi.b #$7B,[$0060,a0]
    ori.b #$6B,[$0060,a0]
    clr.b [$0018,a0]
    ori.b #$18,[a0]
    andi.b #$FB,[a0]
    andi.b #$FC,[$0010,a0]
    ori.b #$1C,[$0010,a0]
    btst #$00,[a0]
    rts
L_FE2032:
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    move.b [$0008,a0],[a1]+
    dbf d0,L_FE2032
    rts
L_FE2048:
    movea.w #$0304,a3
    move.l d1,[a3]
    move.b d3,[$0004,a3]
    move.b d4,[$0005,a3]
    bsr L_FE2076
    bcs L_FE2074
    moveq #$02,d2
    bsr L_FE20BC
    bcs L_FE2074
    movea.w #DeviceError,a3
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
    move.b [$0008,a0],[a3]+
L_FE2074:
    rts
L_FE2076:
    movem.l d2/d4,-[a7]
    moveq #$01,d2
    bsr L_FE20BC
    bcc L_FE2092
    cmpi.b #$55,d0
    beq L_FE20B2
    bsr.w L_FE2132
    tst.b d0
    bne L_FE20B2
    bsr L_FE20BC
    bcs L_FE20B6
L_FE2092:
    andi.b #$F7,[a0]
    move.b #$FF,[$0018,a0]
    move.w #$0005,d0
L_FE20A0:
    move.b [a3]+,[$0008,a0]
    dbf d0,L_FE20A0
    ori.b #$08,[a0]
    clr.b [$0018,a0]
    bra L_FE20B6
L_FE20B2:
    ori #$01,ccr
L_FE20B6:
    movem.l [a7]+,d2/d4
    rts
L_FE20BC:
    movem.l d1-d4,-[a7]
    andi.b #$EF,[a0]
    clr.b [$0018,a0]
    clr.l d0
    bsr L_FE20FC
    bne L_FE20E6
    move.b [$0078,a0],d1
    clr.b d3
    cmp.b d2,d1
    beq L_FE20DC
    moveq #$52,d0
    bra L_FE20DE
L_FE20DC:
    moveq #$55,d3
L_FE20DE:
    bsr L_FE210E
    tst.b d0
    bne L_FE20E6
    bsr L_FE2122
L_FE20E6:
    clr.b [$0018,a0]
    ori.b #$18,[a0]
    tst.b d0
    beq L_FE20F6
    ori #$01,ccr
L_FE20F6:
    movem.l [a7]+,d1-d4
    rts
L_FE20FC:
    move.w #$FFFF,d4
L_FE2100:
    btst #$01,[a0]
    beq L_FE210C
    subq.w #1,d4
    bne L_FE2100
    moveq #$55,d0
L_FE210C:
    rts
L_FE210E:
    andi.b #$E7,[a0]
    move.b #$FF,[$0018,a0]
    move.b d3,[$0078,a0]
    ori.b #$10,[a0]
    rts
L_FE2122:
    move.l #$00180000,d4
    bra L_FE2138
L_FE212A:
    move.l #$01200000,d4
    bra L_FE2138
L_FE2132:
    move.l #$00000500,d4
L_FE2138:
    btst #$01,[a0]
    bne L_FE2144
    subq.l #1,d4
    bne L_FE2138
    moveq #$55,d0
L_FE2144:
    rts
L_FE2146:
    movea.l #$00FCDD81,a3
    andi.b #$7F,[a3]
    bsr.w L_FE0ACC
    ori.b #$80,[a3]
    bsr.w L_FE0ACC
    rts
L_FE215E:
    move.b d0,d4
    movea.l [BusErrorVector].w,a5
    movea.l a7,a6
    lea [D_FE2194,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a1],d1
    tst.w d1
    bpl L_FE219E
    cmpi.w #$FFFF,d1
    beq L_FE219E
    bsr.w L_FE1EA6
    movea.l a1,a2
    bsr L_FE21CC
    bcs L_FE21A2
    move.b [BootDevice].w,d0
    movea.l #$00020002,a2
    bra.w L_FE1C82
D_FE2194:
    moveq #$5A,d0
    move.l a5,[BusErrorVector].w
    movea.l a6,a7
    bra L_FE21A6
L_FE219E:
    moveq #$5B,d0
    bra L_FE21A6
L_FE21A2:
    move.b [BootDevice].w,d4
L_FE21A6:
    move.b d0,[DeviceError].w
    lea [D_FE3A14,pc],a2
    cmpi.b #$04,d4
    bgt L_FE21B8
    moveq #$01,d1
    bra L_FE21C4
L_FE21B8:
    cmpi.b #$07,d4
    bgt L_FE21C2
    moveq #$02,d1
    bra L_FE21C4
L_FE21C2:
    moveq #$03,d1
L_FE21C4:
    bsr.w L_FE3450
    bra.w L_FE1F3A
L_FE21CC:
    movem.l d1-d3/a0-a1,-[a7]
    movea.l #$0001FFFC,a0
    movea.l a2,a1
    clr.l d0
    movep.w [$0004,a2],d0
    addq.w #2,d0
    cmpi.w #$0FFF,d0
    bhi L_FE222A
    clr.l d2
    clr.l d3
L_FE21EA:
    movep.w [$0000,a2],d2
    move.w d2,[a0]
    move.w [a0]+,d2
    add.w d2,d3
    rol.w #1,d3
    addq.l #4,a2
    subq.w #1,d0
    bne L_FE21EA
    movep.w [$0000,a2],d2
    add.w d2,d3
    tst.w d3
    bne L_FE222A
    tst.w d4
    beq L_FE2234
    btst #$0E,d1
    beq L_FE2234
    movem.l d4-d7/a2-a6,-[a7]
    jsr [BootLoad]
    movem.l [a7]+,d4-d7/a2-a6
    tst.w d0
    beq L_FE2234
    move.b d0,[DeviceErrorData].w
    moveq #$5D,d0
    bra L_FE222C
L_FE222A:
    moveq #$5C,d0
L_FE222C:
    move.b d0,[DeviceError].w
    ori #$01,ccr
L_FE2234:
    movem.l [a7]+,d1-d3/a0-a1
    rts
L_FE223A:
    cmpi.b #$01,[ParameterFirstPass]
    beq L_FE229A
L_FE2244:
    movea.l #ParameterFirstPass,a0
    movea.l #$00FCC1FF,a1
L_FE2250:
    clr.b [a0]
    addq.l #2,a0
    cmpa.l a0,a1
    bne L_FE2250
    moveq #$01,d0
    move.b d0,[ParameterFirstPass]
    move.b #$3C,[ParameterCycleInterval]
    clr.l [ClockSetting].w
    clr.w [ClockSetting + 4].w
    moveq #$2C,d0
    bsr.w SendCopsCommand
    bcs L_FE2296
    clr.l d1
    moveq #$08,d2
    bsr.w L_FE2466
    bcs L_FE2296
    move.l #$10000000,d1
    moveq #$08,d2
    bsr.w L_FE2466
    bcs L_FE2296
    moveq #$25,d0
    bsr.w SendCopsCommand
L_FE2296:
    bcs.w L_FE2448
L_FE229A:
    bsr.w L_FE3164
    btst #$02,[RomFlags].w
    beq L_FE22BE
    move.b [ParameterCycleInterval],d0
    cmpi.b #$3C,d0
    bne L_FE22B6
    moveq #$03,d0
    bra L_FE22B8
L_FE22B6:
    moveq #$3C,d0
L_FE22B8:
    move.b d0,[ParameterCycleInterval]
L_FE22BE:
    cmpi.b #$01,[ParameterHourSaveNeeded]
    beq L_FE22EA
    move.l [ClockSetting + 2].w,d0
    rol.l #4,d0
    swap d0
    move.b d0,[ParameterLastMinute]
    clr.b [ParameterFloppyMinutes]
    clr.b [ParameterCycleMinutes]
    move.b #$01,[ParameterHourSaveNeeded]
L_FE22EA:
    cmpi.b #$02,[ParameterFloppyMinutes]
    bne.w L_FE2376
    clr.b [ParameterFloppyMinutes]
    lea [DriveTestText,pc],a3
    bsr.w L_FE36F6
    moveq #$0C,d6
    lea [D_FE1186,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #$00FCC001,a0
    movea.l #$00FCDD81,a3
    tst.b [SystemType].w
    beq L_FE2324
    moveq #$50,d4
    bra L_FE2336
L_FE2324:
    clr.l d1
    moveq #$2D,d4
    bsr.w L_FE1E72
    bcs L_FE2344
    bsr.w L_FE247E
    bcs L_FE2344
    moveq #$2D,d4
L_FE2336:
    clr.l d1
    move.b #$08,d1
    ror.l #4,d1
    bsr.w L_FE247E
    bcc L_FE2364
L_FE2344:
    lea [FloppyTestFailedText,pc],a3
    bsr.w L_FE36F6
    moveq #$0C,d6
    cmpi.b #$27,d0
    beq.w L_FE245E
    addq.b #1,[ParameterFloppyErrorsLow]
    bcc L_FE2364
    addq.b #1,[ParameterFloppyErrors]
L_FE2364:
    bsr.w L_FE2510
    move.b #$88,[$0002,a0]
    move.b #$87,[a0]
    bsr.w L_FE1E04
L_FE2376:
    lea [PowerCyclingText,pc],a3
    bsr.w L_FE3700
    move.b [ParameterCycleInterval],d0
    bsr.w DisplayErrorCode
    moveq #$0C,d6
    addq.b #1,[ParameterLoopCountLow]
    bcc L_FE2398
    addq.b #1,[ParameterLoopCount]
L_FE2398:
    bsr.w L_FE24CA
    move.l [ClockSetting + 2].w,d0
    rol.l #4,d0
    swap d0
    cmp.b [ParameterLastMinute],d0
    beq L_FE23BE
    addq.b #1,[ParameterFloppyMinutes]
    addq.b #1,[ParameterCycleMinutes]
    move.b d0,[ParameterLastMinute]
L_FE23BE:
    bsr.w L_FE0AD4
    move.b [ParameterCycleMinutes],d0
    move.b [ParameterCycleInterval],d1
    cmp.b d1,d0
    bge L_FE23E8
    move.b #$0F,d0
    bsr.w L_FE184E
    bsr.w L_FE1FF0
    bne L_FE23E4
    bsr.w L_FE212A
L_FE23E4:
    bra.w Restart
L_FE23E8:
    clr.b [ParameterHourSaveNeeded]
    move.l [ClockSetting + 2].w,d0
    movea.l #ParameterLastClock,a1
    movep.l d0,[$0000,a1]
    movea.l #$00FCC001,a0
    move.b #$89,[a0]
    bsr.w L_FE1E04
    bcs L_FE245E
    moveq #$2D,d0
    bsr.w SendCopsCommand
    bcs L_FE244C
    clr.l d1
    move.b [ParameterCycleInterval],d1
    moveq #$3C,d0
    mulu d0,d1
    moveq #$0C,d0
    rol.l d0,d1
    movea.l #ParameterLastAlarm,a1
    movep.l d1,[$0000,a1]
    moveq #$05,d2
    bsr L_FE2466
    bcs L_FE244C
    move.b #$0F,d0
    bsr.w L_FE184E
    moveq #$23,d0
    bsr.w SendCopsCommand
    bcs L_FE244C
L_FE2444:
    nop
    bra L_FE2444
L_FE2448:
    moveq #$3D,d0
    bra L_FE244E
L_FE244C:
    moveq #$3E,d0
L_FE244E:
    lea [D_FE394B,pc],a2
    bsr.w L_FE34DA
    bsr.w L_FE1622
    bra.w L_FE259C
L_FE245E:
    bset #$11,d7
    bra.w L_FE139A
L_FE2466:
    rol.l #4,d1
    move.b d1,d0
    andi.b #$0F,d0
    ori.b #$10,d0
    bsr.w SendCopsCommand
    bcs L_FE247C
    subq.w #1,d2
    bne L_FE2466
L_FE247C:
    rts
L_FE247E:
    move.b #$88,[$0002,a0]
    move.b #$86,[a0]
    bsr.w L_FE1E04
    bcs L_FE24C4
    bclr #$04,[$0004,a3]
    move.l #$00C00000,d2
L_FE249A:
    movep.l d1,[$0004,a0]
    clr.b [$0002,a0]
    move.b #$81,[a0]
    bsr.w L_FE1E3E
    bcs L_FE24C2
    move.b [$0010,a0],d0
    bsr.w L_FE1E72
    bcs L_FE24C2
    tst.b d0
    bne L_FE24C4
    addq.w #1,d1
    subq.w #1,d4
    bne L_FE249A
    rts
L_FE24C2:
    moveq #$27,d0
L_FE24C4:
    ori #$01,ccr
    rts
L_FE24CA:
    lea [TimeText,pc],a3
    bsr.w L_FE3700
    addq.w #1,d6
    bsr.w ReadClock
    move.l [ClockSetting + 2].w,d0
    movea.l #ParameterLastClock,a1
    movep.l d0,[$0000,a1]
    rol.l #4,d0
    moveq #$01,d1
    bsr.w L_FE1678
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w L_FE1678
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w L_FE1678
    addq.w #1,d6
    rol.l #8,d0
    moveq #$02,d1
    bsr.w L_FE166E
    moveq #$0C,d6
    rts
L_FE2510:
    movem.l d0-d1/a3,-[a7]
    lea [FloppyErrorCountText,pc],a3
    bsr.w L_FE3700
    movea.l #ParameterFloppyErrors,a3
    movep.w [$0000,a3],d0
    moveq #$04,d1
    bsr.w L_FE166E
    moveq #$0C,d6
    movem.l [a7]+,d0-d1/a3
    rts
Monitor:
    bsr.w SaveRegisters
    clr.l d7
    clr.b [RomFlags].w
    bset #$01,[RomFlags].w
L_FE2544:
    movem.l d0/a2-a3,-[a7]
    bsr.w L_FE1D46
    bsr.w L_FE0AAA
    bsr.w L_FE0AC4
    bsr.w L_FE2FCC
    movem.l [a7]+,d0/a2-a3
L_FE255C:
    movea.w #$0480,a7
    movem.l d0/a2-a3,-[a7]
    bsr.w L_FE0886
    bsr.w L_FE30D6
    bsr.w L_FE3168
    movem.l [a7]+,d0/a2
    move.l a2,d1
    beq L_FE257C
    bsr.w L_FE352C
L_FE257C:
    tst.w d0
    beq L_FE2592
    move.l a2,d1
    bne L_FE258E
    moveq #$7E,d5
    moveq #$12,d6
    bsr.w DisplayErrorCode
    bra L_FE2592
L_FE258E:
    bsr.w L_FE1622
L_FE2592:
    movea.l [a7]+,a3
    move.l a3,d0
    beq L_FE259C
    bsr.w L_FE36DA
L_FE259C:
    ori #$0700,sr
    bsr.w L_FE06AC
    clr.w [D_00053A].w
    andi.b #$0F,[RomFlags].w
    bset #$06,[RomFlags].w
    btst #$01,[RomFlags].w
    bne L_FE25EC
    move.l [PowerUpStatus].w,d0
    andi.l #$001E3FFA,d0
    bne L_FE25E6
    tst.w [MemoryTestResults + 2].w
    bne L_FE25E6
    movea.w #$2956,a1
    move.b #$F1,d0
    lea [ContinueText,pc],a3
    movea.w #$2CE8,a2
    clr.l d1
    bsr.w L_FE327A
    bra L_FE25EC
L_FE25E6:
    bset #$01,[RomFlags].w
L_FE25EC:
    btst #$00,[RomFlags].w
    bne L_FE260A
    movea.w #$1876,a1
    move.b #$F4,d0
    lea [RestartText,pc],a3
    movea.w #$1C08,a2
    clr.l d1
    bsr.w L_FE327A
L_FE260A:
    movea.w #$3A36,a1
    move.w #$00F2,d0
    lea [StartupFromText,pc],a3
    movea.w #$3DC8,a2
    moveq #-$01,d1
    bsr.w L_FE327A
    bsr.w L_FE300E
    bset #$05,[RomFlags].w
L_FE262A:
    bsr.w L_FE2C46
    bcs.w L_FE26E6
    bsr.w L_FE2FEA
    cmpi.b #$F2,d0
    bne L_FE2644
    bsr.w L_FE30DA
    bra.w L_FE18F8
L_FE2644:
    btst #$00,[RomFlags].w
    bne L_FE265E
    cmpi.b #$F4,d0
    bne L_FE265E
Restart:
    clr.l d7
    tst.b [SetupOn]
    bra.w L_FE018A
L_FE265E:
    btst #$01,[RomFlags].w
    bne L_FE26D2
    cmpi.b #$F1,d0
    bne L_FE26D2
    bsr.w L_FE30DA
    andi.l #$70000000,d7
    move.l [PowerUpStatus].w,d0
    btst #$00,d0
    bne.w L_FE0780
    andi.l #$008FFFFF,d0
    beq.w L_FE16E6
    move.l d0,-[a7]
    bsr.w L_FE3180
    move.b #$70,d0
    bsr.w SendCopsCommand
    move.l [a7]+,d0
    btst #$02,d0
    beq L_FE26AE
    movea.w #$1DF6,a1
    bsr.w L_FE3574
    bra.w L_FE0D5C
L_FE26AE:
    lsr.l #7,d0
    tst.b d0
    bne.w L_FE12EE
    lsr.l #2,d0
    tst.b d0
    beq L_FE26C8
    movea.w #$1E12,a1
    bsr.w L_FE3574
    bra.w L_FE110C
L_FE26C8:
    tst.b [HardErrorDetectOn]
    bra.w L_FE1000
L_FE26D2:
    cmpi.b #$F6,d0
    beq.w L_FE273C
    bsr.w L_FE270C
    bsr.w L_FE300E
    bra.w L_FE262A
L_FE26E6:
    lea [D_FE394B,pc],a2
    suba.l a3,a3
    bra.w L_FE255C
    clr.l d0
L_FE26F2:
    movea.l [ScreenBase].w,a0
    move.w #$1FFD,d1
L_FE26FA:
    move.l d0,[a0]+
    dbf d1,L_FE26FA
    rts
L_FE2702:
    bsr.w L_FE2D38
    tst.b d0
    bpl L_FE2702
    rts
L_FE270C:
    moveq #$20,d0
    move.w #$00FA,d1
    moveq #$04,d2
    bsr.w Beep
    rts
L_FE271A:
    movem.l d1/a0,-[a7]
    lea [KeyCharacters,pc],a0
    move.w d0,d1
    andi.w #$007F,d1
    subi.w #$0020,d1
    bpl L_FE2732
    moveq #$02,d0
    bra L_FE2736
L_FE2732:
    move.b [$00,a0,d1.w],d0
L_FE2736:
    movem.l [a7]+,d1/a0
    rts
L_FE273C:
    bsr.w L_FE30DA
    bsr.w L_FE2814
    bsr.w L_FE27A0
    bsr.w L_FE300E
L_FE274C:
    bsr.w L_FE2C46
    bcs L_FE26E6
    bsr.w L_FE2FEA
    cmpi.b #$F4,d0
    beq.w L_FE2836
    cmpi.b #$F1,d0
    beq.w L_FE28A2
    cmpi.b #$F2,d0
    beq.w L_FE2908
    cmpi.b #$F3,d0
    beq.w L_FE2934
    cmpi.b #$E4,d0
    beq.w L_FE29F4
    cmpi.b #$E1,d0
    beq.w L_FE2A6C
    cmpi.b #$E2,d0
    bne L_FE279C
    bclr #$00,[RomFlags].w
    clr.l d0
    suba.l a2,a2
    suba.l a3,a3
    bra.w L_FE255C
L_FE279C:
    bra.w L_FE2A74
L_FE27A0:
    clr.w [D_00053A].w
    andi.b #$0F,[RomFlags].w
    moveq #$12,d0
    moveq #$07,d1
    mulu #$000B,d1
    lea [OptionsText,pc],a3
    bsr L_FE27D0
    moveq #$07,d4
    movea.w #$05A2,a1
    movea.w #$0658,a2
    lea [OptionTexts,pc],a3
    lea [OptionKeys,pc],a4
    bsr.w L_FE336A
    rts
L_FE27D0:
    movem.l d0-d1,-[a7]
    bset #$07,[RomFlags].w
    bsr.w L_FE3114
    addq.w #2,d1
    movea.w #$05A2,a1
    bsr.w L_FE31E6
    movea.w #$0111,a1
    bsr.w L_FE3406
    clr.l d1
    bsr.w L_FE3634
    suba.l a2,a3
    move.l a3,d2
    addq.w #2,d2
    andi.b #$FE,d2
    move.w d2,d0
    moveq #$0E,d1
    moveq #-$01,d2
    suba.w #$005B,a1
    bsr.w L_FE312E
    movem.l [a7]+,d0-d1
    rts
L_FE2814:
    movea.w #$0EDA,a1
    moveq #$42,d0
    move.l #$00000140,d1
    lea [ServiceModeText,pc],a3
    bsr.w L_FE31C6
    move.w #$003E,[D_000300].w
    move.w #$0018,[D_000302].w
    rts
L_FE2836:
    bsr.w L_FE2BA4
    bcs.w L_FE2A74
    tst.w d3
    beq.w L_FE2A82
    bclr #$00,d2
    movea.l d2,a2
    bsr.w L_FE2B96
    bcs L_FE2856
    cmpi.b #$20,d0
    beq L_FE285E
L_FE2856:
    lea [CountPrompt,pc],a3
    bsr.w L_FE2A92
L_FE285E:
    moveq #$04,d1
    bsr.w L_FE2BB2
    bcs.w L_FE2A74
    bsr.w L_FE2B50
    tst.w d3
    beq L_FE2872
    bra L_FE2874
L_FE2872:
    moveq #$10,d2
L_FE2874:
    move.l a2,d0
    moveq #$08,d1
    bsr.w L_FE1678
    addq.w #4,d6
    moveq #$08,d4
L_FE2880:
    move.w [a2]+,d0
    moveq #$04,d1
    bsr.w L_FE1678
    addq.w #1,d6
    subq.w #1,d4
    bne L_FE2880
    subq.l #8,d2
    subq.l #8,d2
    ble L_FE289A
    bsr.w L_FE2B50
    bra L_FE2874
L_FE289A:
    bsr.w L_FE2B50
    bra.w L_FE2A82
L_FE28A2:
    bsr.w L_FE2BA4
    bcs.w L_FE2A74
    tst.w d3
    beq.w L_FE2A82
    movea.l d2,a2
    bsr.w L_FE2B96
    bcs L_FE28BE
    cmpi.b #$20,d0
    beq L_FE28C6
L_FE28BE:
    lea [DataPrompt,pc],a3
    bsr.w L_FE2A92
L_FE28C6:
    moveq #$08,d1
    bsr.w L_FE2BB2
    bcs.w L_FE2A74
    tst.w d3
    beq.w L_FE2A82
    cmpi.b #$02,d3
    bgt L_FE28E0
    move.b d2,[a2]+
    bra L_FE28F4
L_FE28E0:
    move.l a2,d0
    bclr #$00,d0
    movea.l d0,a2
    cmpi.b #$04,d3
    bgt L_FE28F2
    move.w d2,[a2]+
    bra L_FE28F4
L_FE28F2:
    move.l d2,[a2]+
L_FE28F4:
    bsr.w L_FE2B96
    bcs L_FE2904
    cmpi.b #$20,d0
    bne.w L_FE2A74
    bra L_FE28C6
L_FE2904:
    bra.w L_FE2A82
L_FE2908:
    bsr.w L_FE2BA4
    bcs.w L_FE2A74
    tst.w d3
    beq.w L_FE2A82
    bclr #$00,d2
    move.l d2,[SavedA6].w
    lea [SavedRegisters].w,a6
    movem.l [a6]+,d0-d7/a0-a5
    movea.l [SavedA6].w,a6
    jsr [a6]
    bsr.w SaveRegisters
    bra.w L_FE2A82
L_FE2934:
    bsr.w L_FE2814
    bsr.w L_FE2B50
    lea [TestMenuText,pc],a3
    moveq #$18,d4
    bsr.w L_FE3700
    lea [TestPrompt,pc],a3
    bsr.w L_FE2A92
    bcs.w L_FE2A74
    tst.w d3
    bne L_FE295E
    bsr.w L_FE2814
    bra.w L_FE2A82
L_FE295E:
    subq.w #1,d3
    bne.w L_FE2A74
    moveq #$01,d1
    bsr.w L_FE2BB2
    cmpi.b #$0C,d2
    bhi.w L_FE2A74
    subq.w #1,d2
    bmi.w L_FE2A74
    move.l d2,-[a7]
    bsr.w L_FE30DA
    bsr.w L_FE3180
    move.l [a7]+,d2
    cmpi.b #$04,d2
    bge L_FE2990
    movea.w #$1DF6,a1
    bra L_FE29AC
L_FE2990:
    cmpi.b #$0A,d2
    bge L_FE299C
    movea.w #$1E12,a1
    bra L_FE29AC
L_FE299C:
    cmpi.b #$0B,d2
    bge L_FE29A8
    movea.w #$1E04,a1
    bra L_FE29AC
L_FE29A8:
    movea.w #$1E20,a1
L_FE29AC:
    bsr.w L_FE3574
    add.w d2,d2
    bset #$1F,d7
    lea [LoopTests,pc],a0
    adda.w [$00,a0,d2.w],a0
    jmp [a0]

;; Loops on the MMU test, from the service mode's loop-on-test option: enters setup mode for it.
LoopMmuTest:
    tst.b [SetupOn]
    bra.w L_FE01B0

;; Loops on the memory test, from the service mode's loop-on-test option: sets parameter memory's option to test all of
;; memory first.
LoopMemoryTest:
    bset #$06,[ParameterOptions]
    moveq #$02,d0
    bsr.w L_FE184E
    bra.w L_FE0E0E

;; One entry of <LoopTests>: where a test starts, as a signed word offset from the table.
;; Parameters:
;;   test = where the test starts
.macro LoopTest test
    .dbyt ((test) - LoopTests) & $FFFF
.endmacro

;; The tests the service mode's loop-on-test option runs, in the order <TestMenuText> numbers them, 1 to C.
LoopTests:
    LoopTest L_FE0194
    LoopTest LoopMmuTest
    LoopTest L_FE0BA2
    LoopTest L_FE0D5C
    LoopTest L_FE0780
    LoopTest D_FE08B0
    LoopTest L_FE08EA
    LoopTest L_FE1008
    LoopTest L_FE110C
    LoopTest L_FE128C
    LoopTest LoopMemoryTest
    LoopTest L_FE12F6
.assert * - LoopTests = 12 * 2, "Twelve tests, a word each."
L_FE29F4:
    moveq #-$01,d0
    bsr.w L_FE26F2
    clr.l d0
    bsr L_FE2A26
    moveq #$1B,d0
    moveq #$1C,d1
    moveq #$0C,d2
L_FE2A04:
    bsr L_FE2A26
    add.w d1,d0
    dbf d2,L_FE2A04
    clr.l d0
    bsr L_FE2A40
    moveq #$2C,d0
    moveq #$2D,d1
    moveq #$0F,d2
L_FE2A16:
    bsr L_FE2A40
    add.w d1,d0
    dbf d2,L_FE2A16
    bsr.w L_FE2702
    bra.w L_FE273C
L_FE2A26:
    movem.l d0-d1/a0,-[a7]
    moveq #$5A,d1
    mulu d1,d0
    movea.l [ScreenBase].w,a0
    adda.l d0,a0
L_FE2A34:
    clr.b [a0]+
    subq.w #1,d1
    bne L_FE2A34
    movem.l [a7]+,d0-d1/a0
    rts
L_FE2A40:
    movem.l d0-d3/a0,-[a7]
    moveq #$08,d1
    divu d1,d0
    clr.l d2
    move.w d0,d2
    movea.l [ScreenBase].w,a0
    adda.l d2,a0
    swap d0
    sub.w d0,d1
    subq.w #1,d1
    moveq #$5A,d2
    move.w #$016C,d3
L_FE2A5E:
    bclr d1,[a0]
    adda.l d2,a0
    subq.w #1,d3
    bne L_FE2A5E
    movem.l [a7]+,d0-d3/a0
    rts
L_FE2A6C:
    bsr.w L_FE30DA
    bra.w L_FE2244
L_FE2A74:
    bsr.w L_FE270C
    lea [WhatPrompt,pc],a3
    bsr.w L_FE2C0A
    bra L_FE2A86
L_FE2A82:
    bsr.w L_FE2C28
L_FE2A86:
    bsr.w L_FE27A0
    bsr.w L_FE300E
    bra.w L_FE274C
L_FE2A92:
    movem.l d5-d6/a2,-[a7]
    bsr.w L_FE31B2
    move.w #$0018,d5
    move.w #$0018,d6
    bsr.w L_FE3418
    addq.w #2,d2
    move.w d2,[D_00052E].w
    bsr.w L_FE3700
    bsr.w L_FE2ABA
    movem.l [a7]+,d5-d6/a2
    rts
L_FE2ABA:
    movea.l #$000002C0,a0
    movea.l a0,a1
    clr.l d3
L_FE2AC4:
    bsr.w L_FE2702
    bsr.w L_FE271A
    tst.b d0
    beq L_FE2AC4
    cmpi.b #$08,d0
    bne L_FE2AE8
    tst.w d3
    beq L_FE2AC4
    subq.w #1,d3
    tst.b -[a1]
    bsr.w L_FE2B6C
    bsr.w L_FE2B7A
    bra L_FE2AC4
L_FE2AE8:
    cmpi.b #$0D,d0
    beq L_FE2B06
    cmpi.b #$30,d3
    blt L_FE2AFA
    bsr.w L_FE270C
    bra L_FE2AC4
L_FE2AFA:
    addq.w #1,d3
    bsr.w L_FE2B86
    bsr.w L_FE373A
    bra L_FE2AC4
L_FE2B06:
    rts
L_FE2B08:
    movem.l d0-d2/a0,-[a7]
    moveq #$48,d5
    moveq #$18,d6
    bsr.w L_FE371A
    movea.l a6,a0
    adda.w #$0384,a0
    move.w #$001B,d2
L_FE2B1E:
    move.w #$000A,d1
L_FE2B22:
    move.w #$0042,d0
L_FE2B26:
    move.w [a0]+,[a6]+
    subq.w #2,d0
    bgt L_FE2B26
    addq.w #1,d5
    moveq #$18,d6
    bsr.w L_FE371A
    movea.l a6,a0
    adda.w #$0384,a0
    subq.w #1,d1
    bne L_FE2B22
    subq.w #1,d2
    bne L_FE2B1E
    move.w #$014C,d5
    move.w #$0018,d6
    movem.l [a7]+,d0-d2/a0
    rts
L_FE2B50:
    move.w [D_000300].w,d5
    moveq #$18,d6
    addi.w #$000A,d5
    cmpi.w #$014C,d5
    ble L_FE2B62
    bsr L_FE2B08
L_FE2B62:
    move.w d5,[D_000300].w
    move.w d6,[D_000302].w
    rts
L_FE2B6C:
    subq.w #1,d6
    cmp.w [D_00052E].w,d6
    bge L_FE2B78
    move.w [D_00052E].w,d6
L_FE2B78:
    rts
L_FE2B7A:
    move.w #$0020,d0
    bsr.w L_FE373A
    subq.w #1,d6
    rts
L_FE2B86:
    move.l a2,-[a7]
    movea.w #$0300,a2
    cmpa.l a1,a2
    beq L_FE2B92
    move.b d0,[a1]+
L_FE2B92:
    movea.l [a7]+,a2
    rts
L_FE2B96:
    cmpa.l a0,a1
    beq L_FE2B9E
    move.b [a0]+,d0
    bra L_FE2BA2
L_FE2B9E:
    ori #$01,ccr
L_FE2BA2:
    rts
L_FE2BA4:
    lea [AddressPrompt,pc],a3
    bsr.w L_FE2A92
    moveq #$08,d1
    bsr L_FE2BB2
    rts
L_FE2BB2:
    clr.l d3
    clr.l d2
L_FE2BB6:
    bsr L_FE2B96
    bcs L_FE2BE8
    cmpi.b #$20,d0
    bne L_FE2BC4
    tst.b -[a0]
    bra L_FE2BE8
L_FE2BC4:
    cmpi.b #$30,d0
    blt L_FE2BEE
    cmpi.b #$39,d0
    bls L_FE2BDC
    cmpi.b #$41,d0
    blt L_FE2BEE
    cmpi.b #$46,d0
    bgt L_FE2BEE
L_FE2BDC:
    bsr L_FE2BF4
    lsl.l #4,d2
    or.b d0,d2
    addq.w #1,d3
    cmp.b d3,d1
    bne L_FE2BB6
L_FE2BE8:
    andi #$FE,ccr
    bra L_FE2BF2
L_FE2BEE:
    ori #$01,ccr
L_FE2BF2:
    rts
L_FE2BF4:
    cmpi.b #$40,d0
    bgt L_FE2C00
    subi.b #$30,d0
    bra L_FE2C08
L_FE2C00:
    subi.b #$41,d0
    addi.b #$0A,d0
L_FE2C08:
    rts
L_FE2C0A:
    movem.l d0/d5-d6,-[a7]
    bsr.w L_FE31B2
    move.w #$0018,d5
    move.w #$0018,d6
    bsr.w L_FE371A
    bsr.w L_FE3700
    movem.l [a7]+,d0/d5-d6
    rts
L_FE2C28:
    moveq #$5A,d0
    movea.w #$05FA,a6
    clr.l d1
    movea.l a6,a5
    move.l #$00000708,d1
    addi.l #$00000168,d1
    adda.l d1,a5
    bsr.w L_FE30EE
    rts
L_FE2C46:
    btst #$03,[RomFlags].w
    bne L_FE2CBA
L_FE2C4E:
    bsr.w L_FE2D38
    cmpi.b #$06,d0
    bne L_FE2C60
    bclr #$04,[RomFlags].w
    bra L_FE2C4E
L_FE2C60:
    cmpi.b #$86,d0
    bne L_FE2C6E
    bset #$04,[RomFlags].w
    bra L_FE2C82
L_FE2C6E:
    tst.b d0
    bne L_FE2C8C
    bsr.w L_FE2FEA
    bsr.w L_FE300E
    btst #$04,[RomFlags].w
    beq L_FE2C4E
L_FE2C82:
    bsr.w L_FE2E46
    beq L_FE2C4E
    bra.w L_FE2D0C
L_FE2C8C:
    cmpi.b #$FF,d0
    bne L_FE2C9A
    bset #$03,[RomFlags].w
    bra L_FE2CBA
L_FE2C9A:
    cmpi.b #$7F,d0
    bne L_FE2CA8
    bclr #$03,[RomFlags].w
    bra L_FE2C4E
L_FE2CA8:
    btst #$05,[RomFlags].w
    bne L_FE2C4E
    tst.b d0
    bpl L_FE2C46
    bsr.w L_FE2EA2
    rts
L_FE2CBA:
    bsr.w L_FE2D38
    cmpi.b #$7F,d0
    bne L_FE2CCC
    bclr #$03,[RomFlags].w
    bra L_FE2C4E
L_FE2CCC:
    cmpi.b #$06,d0
    bne L_FE2CDA
    bclr #$04,[RomFlags].w
    bra L_FE2CBA
L_FE2CDA:
    cmpi.b #$86,d0
    bne L_FE2CE8
    bset #$04,[RomFlags].w
    bra L_FE2CFC
L_FE2CE8:
    tst.b d0
    bne L_FE2D04
    bsr.w L_FE2FEA
    bsr.w L_FE300E
    btst #$04,[RomFlags].w
    beq L_FE2CBA
L_FE2CFC:
    bsr.w L_FE2E46
    beq L_FE2CBA
    bra L_FE2D0C
L_FE2D04:
    bpl L_FE2CBA
    bsr.w L_FE2EA2
    rts
L_FE2D0C:
    move.w d0,d1
L_FE2D0E:
    bsr.w L_FE2D38
    cmpi.b #$06,d0
    bne L_FE2D22
    bclr #$04,[RomFlags].w
    move.w d1,d0
    rts
L_FE2D22:
    tst.b d0
    bne L_FE2D0E
    bsr.w L_FE2FEA
    bsr.w L_FE300E
    bsr.w L_FE2E46
    bne L_FE2D0C
    bra.w L_FE2C46
L_FE2D38:
    bsr.w L_FE2DBE
    tst.b d0
    beq L_FE2D48
    cmpi.b #$80,d0
    beq L_FE2D5C
    rts
L_FE2D48:
    bsr L_FE2DBE
    move.b d0,[D_00048A].w
    bsr L_FE2DBE
    move.b d0,[D_00048B].w
    bsr.w L_FE2F2A
    clr.w d0
    rts
L_FE2D5C:
    bsr L_FE2DBE
    cmpi.b #$DF,d0
    bls L_FE2D7C
    cmpi.b #$EF,d0
    bls L_FE2D82
    cmpi.b #$FB,d0
    bcs.w L_FE2D88
    beq L_FE2D8A
    cmpi.b #$FD,d0
    bls L_FE2D88
    bra L_FE2D8C
L_FE2D7C:
    move.b d0,[KeyboardId].w
    bra L_FE2D38
L_FE2D82:
    move.b d0,[D_000480].w
    bra L_FE2D9E
L_FE2D88:
    bra L_FE2D38
L_FE2D8A:
    bra L_FE2DD8
L_FE2D8C:
    cmpi.b #$FE,d0
    bne L_FE2D96
    moveq #$34,d0
    bra L_FE2D98
L_FE2D96:
    moveq #$35,d0
L_FE2D98:
    ori #$01,ccr
    rts
L_FE2D9E:
    movem.l d1-d2/a0-a2,-[a7]
    lea [D_000481].w,a1
    lea [D_000486].w,a2
    moveq #$05,d1
L_FE2DAC:
    bsr.w L_FE0A7E
    bcs L_FE2DB6
    subq.w #1,d1
    bne L_FE2DAC
L_FE2DB6:
    movem.l [a7]+,d1-d2/a0-a2
    bra.w L_FE2D38
L_FE2DBE:
    move.l a0,-[a7]
    movea.l #$00FCDD81,a0
L_FE2DC6:
    move.b [$001A,a0],d0
    btst #$01,d0
    beq L_FE2DC6
    move.b [$0002,a0],d0
    movea.l [a7]+,a0
    rts
L_FE2DD8:
    btst #$11,d7
    bne L_FE2E00
    movea.l #$00FCC001,a0
    bsr L_FE2E2A
    clr.b [$0004,a0]
    bsr.w L_FE1E56
    move.b #$80,[$0004,a0]
    bsr.w L_FE1E56
    move.b #$89,[a0]
    bsr.w L_FE1E04
L_FE2E00:
    lea [D_FE2E08,pc],a4
    bra.w L_FE0800
D_FE2E08:
    move.l #$0003D090,d0
    bsr.w L_FE0AE2
    moveq #$21,d0
    bsr.w SendCopsCommand
    bsr.w L_FE0ADC
    bsr.w L_FE270C
    lea [D_FE394B,pc],a2
    moveq #$34,d0
    bra.w L_FE15C0
L_FE2E2A:
    move.b #$88,[$0002,a0]
    move.b #$86,[a0]
    bsr.w L_FE1E04
    movea.l #$00FCDD81,a3
    bclr #$04,[$0004,a3]
    rts
L_FE2E46:
    movem.l d1-d7/a0,-[a7]
    move.w [D_000496].w,d6
    move.w [D_000498].w,d7
    lea [D_00053A].w,a0
    move.w [a0]+,d0
    beq L_FE2E9C
L_FE2E5A:
    movem.w [a0]+,d1-d5
    cmp.w d2,d6
    blt L_FE2E70
    cmp.w d4,d6
    bgt L_FE2E70
    cmp.w d3,d7
    blt L_FE2E70
    cmp.w d5,d7
    bgt L_FE2E70
    bra L_FE2E7E
L_FE2E70:
    tst.w d1
    bpl L_FE2E78
    bsr.w L_FE2EC2
L_FE2E78:
    subq.w #1,d0
    bne L_FE2E5A
    bra L_FE2E9C
L_FE2E7E:
    tst.w d1
    bmi L_FE2E9A
    bsr.w L_FE2EC2
L_FE2E86:
    subq.w #1,d0
    beq L_FE2E9A
    tst.w [a0]+
    bmi L_FE2E92
    addq.w #8,a0
    bra L_FE2E86
L_FE2E92:
    movem.w [a0]+,d2-d5
    bsr.w L_FE2EC2
L_FE2E9A:
    move.w d1,d0
L_FE2E9C:
    movem.l [a7]+,d1-d7/a0
    rts
L_FE2EA2:
    movem.l d1-d6/a0,-[a7]
    lea [D_00053A].w,a0
    move.w [a0]+,d6
L_FE2EAC:
    movem.w [a0]+,d1-d5
    cmp.b d0,d1
    beq L_FE2EBA
    subq.w #1,d6
    bne L_FE2EAC
    bra L_FE2EBC
L_FE2EBA:
    bsr L_FE2EC2
L_FE2EBC:
    movem.l [a7]+,d1-d6/a0
    rts
L_FE2EC2:
    movem.l d0-d4/a1,-[a7]
    bsr.w L_FE2FEA
    bchg #$07,[-$000A,a0]
    move.w d4,d0
    sub.w d2,d0
    divu #$0008,d0
    move.w d5,d1
    sub.w d3,d1
    addq.w #1,d1
    suba.l a1,a1
    lsr.w #3,d2
    adda.w d2,a1
    moveq #$5A,d4
    mulu d4,d3
    adda.w d3,a1
    btst #$07,[RomFlags].w
    beq L_FE2EF8
    adda.w #$005A,a1
    subq.w #1,d1
L_FE2EF8:
    moveq #-$01,d2
    movem.l d0-d2/a1,-[a7]
    bsr.w L_FE312E
    movem.l [a7]+,d0-d2/a1
    btst #$06,[RomFlags].w
    beq L_FE2F14
    bsr.w L_FE32F8
    bra L_FE2F20
L_FE2F14:
    btst #$07,[RomFlags].w
    beq L_FE2F20
    bsr.w L_FE3342
L_FE2F20:
    bsr.w L_FE300E
    movem.l [a7]+,d0-d4/a1
    rts
L_FE2F2A:
    movem.l d1-d5,-[a7]
    move.w [D_000486].w,d0
    move.w [D_000488].w,d1
    move.b [D_00048A].w,d2
    ext.w d2
    move.b [D_00048B].w,d3
    ext.w d3
    move.w d2,d4
    bge L_FE2F48
    neg.w d4
L_FE2F48:
    move.w d3,d5
    bge L_FE2F4E
    neg.w d5
L_FE2F4E:
    add.w d5,d4
    sub.w [D_00048E].w,d4
    bgt L_FE2F6C
    add.w d2,d0
    move.w d3,d2
    add.w d3,d3
    add.w d3,d3
    add.w d2,d3
    addq.w #2,d3
    blt L_FE2F66
    addq.w #3,d3
L_FE2F66:
    asr.w #3,d3
    add.w d3,d1
    bra L_FE2F7C
L_FE2F6C:
    add.w d3,d1
    move.w d2,d3
    add.w d3,d2
    add.w d3,d2
    blt L_FE2F78
    addq.w #1,d2
L_FE2F78:
    asr.w #1,d2
    add.w d2,d0
L_FE2F7C:
    tst.w d0
    bge L_FE2F82
    clr.w d0
L_FE2F82:
    cmpi.w #$02D0,d0
    ble L_FE2F8C
    move.w #$02D0,d0
L_FE2F8C:
    tst.w d1
    bge L_FE2F92
    clr.w d1
L_FE2F92:
    cmpi.w #$016C,d1
    ble L_FE2F9C
    move.w #$016C,d1
L_FE2F9C:
    move.w d0,[D_000486].w
    move.w d1,[D_000488].w
    move.w d0,[D_000496].w
    move.w d1,[D_000498].w
    movem.l [a7]+,d1-d5
    rts
L_FE2FB2:
    move.w #$0168,[D_000486].w
    move.w #$00B6,[D_000488].w
    move.w #$0008,[D_00048E].w
    moveq #$7C,d0
    bsr.w SendCopsCommand
    rts
L_FE2FCC:
    clr.w [D_000490].w
    clr.w [D_000492].w
    move.w #$0010,[D_000494].w
    move.w #$0168,[D_000496].w
    move.w #$00B6,[D_000498].w
    bsr L_FE2FB2
    rts
L_FE2FEA:
    movem.l d0-d1/a0-a1,-[a7]
    lea [D_0004A2].w,a0
    movea.l [D_000528].w,a1
    move.w [D_000526].w,d0
    move.w #$005A,d1
    bra L_FE3004
L_FE3000:
    move.l [a0]+,[a1]
    adda.w d1,a1
L_FE3004:
    dbf d0,L_FE3000
    movem.l [a7]+,d0-d1/a0-a1
    rts
L_FE300E:
    movem.l d0-d5/a0-a3,-[a7]
    lea [D_0004A2].w,a0
    movea.l [ScreenBase].w,a1
    lea [Pointer,pc],a2
    lea [Pointer,pc],a3
    move.w [D_000490].w,d0
    move.w [D_000492].w,d1
    move.w [D_000494].w,d4
    sub.w [D_000496].w,d0
    neg.w d0
    move.w d0,d2
    andi.w #$000F,d2
    neg.w d2
    addi.w #$0010,d2
    clr.l d3
    not.w d3
    lsl.l d2,d3
    andi.w #$FFF0,d0
    bge L_FE3056
    clr.w d0
    lsl.l #8,d3
    lsl.l #8,d3
    addi.w #$0010,d2
L_FE3056:
    cmpi.w #$02B0,d0
    ble L_FE3070
    cmpi.w #$02D0,d0
    bne L_FE3064
    moveq #$00,d3
L_FE3064:
    move.w #$02B0,d0
    lsr.l #8,d3
    lsr.l #8,d3
    addi.w #$0010,d2
L_FE3070:
    sub.w [D_000498].w,d1
    neg.w d1
    bge L_FE3084
    add.w d1,d4
    add.w d1,d1
    suba.w d1,a2
    suba.w d1,a3
    clr.w d1
    bra L_FE3094
L_FE3084:
    move.w #$016C,d5
    sub.w d4,d5
    cmp.w d5,d1
    ble L_FE309A
    move.w #$016C,d4
    sub.w d1,d4
L_FE3094:
    tst.w d4
    bge L_FE309A
    clr.w d4
L_FE309A:
    move.w d0,[D_000522].w
    move.w d1,[D_000524].w
    move.w d4,[D_000526].w
    lsr.w #3,d0
    adda.w d0,a1
    moveq #$5A,d5
    mulu d5,d1
    adda.l d1,a1
    move.l a1,[D_000528].w
    bra L_FE30CC
L_FE30B6:
    move.w [a2]+,d0
    rol.l d2,d0
    and.l d3,d0
    move.w [a3]+,d1
    rol.l d2,d1
    and.l d3,d1
    not.l d1
    move.l [a1],[a0]+
    and.l d1,[a1]
    eor.l d0,[a1]
    adda.w d5,a1
L_FE30CC:
    dbf d4,L_FE30B6
    movem.l [a7]+,d0-d5/a0-a3
    rts
L_FE30D6:
    clr.l d2
    bsr L_FE3108
L_FE30DA:
    moveq #$5A,d0
    moveq #-$01,d2
    movea.w #$05A0,a1
    moveq #$01,d1
    bsr L_FE3128
    movea.w #$05FA,a6
    movea.w #$7FF8,a5
L_FE30EE:
    move.l #$AAAA5555,d2
L_FE30F4:
    swap d2
    moveq #$01,d1
    movea.l a6,a1
    bsr.w L_FE3128
    adda.w d0,a6
    cmpa.w a5,a6
    blt L_FE30F4
    rts
    moveq #-$01,d2
L_FE3108:
    move.w #$016B,d1
    moveq #$5A,d0
    suba.l a1,a1
    bsr L_FE3128
    rts
L_FE3114:
    movem.l d0-d2/a1,-[a7]
    moveq #$5A,d0
    moveq #$10,d1
    moveq #$00,d2
    suba.l a1,a1
    bsr L_FE3128
    movem.l [a7]+,d0-d2/a1
    rts
L_FE3128:
    lea [D_FE314A,pc],a4
    bra L_FE3132
L_FE312E:
    lea [D_FE314E,pc],a4
L_FE3132:
    adda.l [ScreenBase].w,a1
L_FE3136:
    move.l a2,-[a7]
    clr.l d3
    move.w d0,d3
    neg.l d3
    addi.l #$0000005A,d3
    movea.l a1,a2
    adda.l d0,a2
L_FE3148:
    jmp [a4]
D_FE314A:
    move.w d2,[a1]+
    bra L_FE3150
D_FE314E:
    eor.w d2,[a1]+
L_FE3150:
    cmpa.l a1,a2
    beq L_FE3156
    bra L_FE3148
L_FE3156:
    adda.l d3,a1
    adda.w #$005A,a2
    subq.w #1,d1
    bne L_FE3148
    movea.l [a7]+,a2
    rts
L_FE3164:
    moveq #$59,d5
    moveq #$0C,d6
L_FE3168:
    movem.l d0-d1/a1,-[a7]
    moveq #$4E,d0
    move.l #$000000A4,d1
    movea.w #$1140,a1
    bsr L_FE31E6
    movem.l [a7]+,d0-d1/a1
    rts
L_FE3180:
    movem.l d0-d1/a1,-[a7]
    moveq #$46,d0
    moveq #$54,d1
    movea.w #$1144,a1
    bsr L_FE31E6
    moveq #$40,d5
    moveq #$0E,d6
    lea [TestingText,pc],a3
    moveq #-$01,d1
    bsr.w L_FE3634
    bsr.w L_FE3588
    bsr.w L_FE359C
    bsr.w L_FE3592
    bsr.w L_FE35A6
    movem.l [a7]+,d0-d1/a1
    rts
L_FE31B2:
    movem.l d0-d1/a1,-[a7]
    moveq #$42,d0
    moveq #$14,d1
    movea.w #$071E,a1
    bsr L_FE31E6
    movem.l [a7]+,d0-d1/a1
    rts
L_FE31C6:
    movem.l d0-d1/a1,-[a7]
    bsr L_FE31E6
    move.l a1,-[a7]
    adda.w #$05A0,a1
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w L_FE3128
    movea.l [a7]+,a1
    bsr.w L_FE33B8
    movem.l [a7]+,d0-d1/a1
    rts
L_FE31E6:
    movem.l d0-d4/a1-a4,-[a7]
    movem.l d0-d1/a1,-[a7]
    clr.l d2
    bsr.w L_FE3128
    suba.l d3,a1
    suba.l d0,a1
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w L_FE3136
    addq.w #2,a1
    moveq #$01,d1
    subq.w #2,d0
    bsr.w L_FE3136
    movem.l [a7]+,d0-d1/a1
    movem.l d1/a1,-[a7]
    moveq #$01,d1
    bsr.w L_FE3128
    movem.l [a7]+,d4/a2
    moveq #$01,d2
    subq.w #2,d4
    subq.w #2,d0
    adda.l d0,a1
    move.l d4,d1
    clr.l d0
    bsr L_FE325A
    move.w #$00B6,d0
    moveq #$07,d2
    move.l d4,d1
    bsr L_FE326A
    move.w #$0110,d0
    moveq #$06,d2
    move.l d4,d1
    subq.w #1,d1
    bsr L_FE326A
    movea.l a2,a1
    adda.l [ScreenBase].w,a1
    moveq #$5A,d0
    adda.l d0,a1
    move.w #$8000,d2
    move.l d4,d1
    clr.l d0
    bsr L_FE325A
    movem.l [a7]+,d0-d4/a1-a4
    rts
L_FE325A:
    move.w d2,[$00,a1,d0.w]
    subq.w #1,d1
    beq L_FE3268
    addi.w #$005A,d0
    bra L_FE325A
L_FE3268:
    rts
L_FE326A:
    bset d2,[$00,a1,d0.w]
    subq.w #1,d1
    beq L_FE3278
    addi.w #$005A,d0
    bra L_FE326A
L_FE3278:
    rts
L_FE327A:
    movem.l d1/a2,-[a7]
    lea [D_00053A].w,a2
    move.w [a2],d2
    mulu #$0005,d2
    add.w d2,d2
    addq.w #1,[a2]+
    move.w d0,[$00,a2,d2.w]
    bsr.w L_FE271A
    move.w d0,d4
    bsr.w L_FE3406
    mulu #$0008,d6
    move.w d6,[$02,a2,d2.w]
    move.w d5,[$04,a2,d2.w]
    moveq #$0A,d0
    moveq #$1C,d1
    bsr L_FE32F8
    move.l a1,-[a7]
    movea.w [D_00052C].w,a1
    bsr.w L_FE3406
    mulu #$0008,d6
    move.w d6,[$06,a2,d2.w]
    move.w d5,[$08,a2,d2.w]
    movea.l [a7]+,a1
    movem.l d0-d4/a1-a3,-[a7]
    lsr.l #1,d0
    bsr.w L_FE3406
    add.l d0,d6
    lsr.l #1,d1
    subq.l #4,d1
    add.l d1,d5
    subq.w #1,d6
    clr.w d0
    bsr.w L_FE373A
    move.l d4,d0
    bsr.w L_FE373A
    movem.l [a7]+,d0-d4/a1-a3
    movem.l [a7]+,d1/a2
    movea.l a2,a1
    bsr.w L_FE3406
    bsr.w L_FE3634
    rts
L_FE32F8:
    movem.l d0-d4/a1-a3,-[a7]
    moveq #-$01,d2
    moveq #$01,d1
    bsr.w L_FE3128
    suba.l d3,a1
    move.l [$0004,a7],d1
    clr.l d0
    moveq #$07,d2
    bsr.w L_FE326A
    movea.l [$0014,a7],a1
    adda.l [ScreenBase].w,a1
    move.l [$0004,a7],d1
    clr.l d0
    moveq #$07,d2
    bsr.w L_FE326A
    adda.l d0,a1
    move.l [a7],d0
    moveq #$01,d1
    moveq #-$01,d2
    bsr.w L_FE3136
    suba.l d3,a1
    suba.l [ScreenBase].w,a1
    move.w a1,[D_00052C].w
    movem.l [a7]+,d0-d4/a1-a3
    rts
L_FE3342:
    movem.l d0-d1/a1,-[a7]
    adda.l [ScreenBase].w,a1
    moveq #$07,d2
    clr.l d0
    jsr [L_FE326A,pc]
    move.l [a7],d0
    move.l [$0004,a7],d1
    adda.l d0,a1
    subq.w #1,a1
    clr.l d0
    clr.l d2
    jsr [L_FE326A,pc]
    movem.l [a7]+,d0-d1/a1
    rts
L_FE336A:
    movem.l d0-d3/a0,-[a7]
    mulu #$0008,d0
    lea [D_00053A].w,a0
    move.w [a0]+,d1
    clr.l d2
    move.l #$000003DE,d3
L_FE3380:
    addq.w #1,d1
    move.b [a4]+,d2
    move.w d2,[a0]+
    bsr L_FE3406
    mulu #$0008,d6
    move.w d6,[a0]+
    move.w d5,[a0]+
    add.w d0,d6
    move.w d6,[a0]+
    addi.w #$000B,d5
    move.w d5,[a0]+
    move.l a1,-[a7]
    movea.l a2,a1
    bsr L_FE3406
    bsr.w L_FE3700
    movea.l [a7]+,a1
    adda.l d3,a1
    adda.l d3,a2
    subq.w #1,d4
    bne L_FE3380
    move.w d1,[D_00053A].w
    movem.l [a7]+,d0-d3/a0
    rts
L_FE33B8:
    movem.l d0-d6/a0-a6,-[a7]
    bsr L_FE3418
    lsr.l #1,d0
    lsr.l #1,d2
    sub.l d2,d0
    bsr L_FE3406
    addq.w #4,d5
    add.l d0,d6
    movem.l d5-d6,-[a7]
    bsr.w L_FE3700
    movem.l [a7]+,d5-d6
    subq.w #4,d5
    subq.w #2,d6
    andi.w #$FFFE,d6
    suba.l a6,a6
    bsr.w L_FE371E
    movea.l a6,a1
    movea.l [$0028,a7],a3
    bsr.w L_FE3418
    addq.w #1,d2
    andi.w #$FFFE,d2
    move.l d2,d0
    addq.w #4,d0
    moveq #$0F,d1
    moveq #-$01,d2
    bsr.w L_FE312E
    movem.l [a7]+,d0-d6/a0-a6
    rts
L_FE3406:
    move.l d2,-[a7]
    move.l a1,d2
    divu #$005A,d2
    move.w d2,d5
    swap d2
    move.w d2,d6
    move.l [a7]+,d2
    rts
L_FE3418:
    movea.l a3,a2
L_FE341A:
    move.b [a2]+,d2
    bne L_FE341A
    suba.l a3,a2
    move.l a2,d2
    rts
L_FE3424:
    moveq #$05,d0
    moveq #$1F,d1
    bsr L_FE342C
    rts
L_FE342C:
    movem.l d2-d4/a6,-[a7]
    moveq #$5A,d3
L_FE3432:
    clr.l d4
    move.w d0,d2
    bra L_FE343A
L_FE3438:
    addq.w #1,d4
L_FE343A:
    move.b [a2]+,[$00,a6,d4.w]
    dbf d2,L_FE3438
    adda.l d3,a6
    dbf d1,L_FE3432
    addq.w #1,d6
    movem.l [a7]+,d2-d4/a6
    rts
L_FE3450:
    bsr.w L_FE352C
    movea.w #$287E,a5
    bsr L_FE3464
    adda.l [ScreenBase].w,a5
    bsr.w L_FE34EC
    rts
L_FE3464:
    move.l d0,-[a7]
    movea.l a5,a1
    bsr L_FE3406
    lea [D_FE3A14,pc],a3
    cmpa.l a2,a3
    bne L_FE347A
    addi.w #$0016,d5
    addq.w #3,d6
    bra L_FE34B2
L_FE347A:
    lea [D_FE39CE,pc],a3
    cmpa.l a2,a3
    bne L_FE348A
    addi.w #$0010,d5
    addq.w #4,d6
    bra L_FE34B2
L_FE348A:
    tst.b [SystemType].w
    bne L_FE34D6
    lea [D_FE3D1E,pc],a3
    cmpa.l a2,a3
    bne L_FE34A0
    addi.w #$0012,d5
    addq.w #4,d6
    bra L_FE34B2
L_FE34A0:
    lea [D_FE3B1E,pc],a3
    cmpa.l a2,a3
    bne L_FE34AE
    addq.w #6,d5
    addq.w #3,d6
    bra L_FE34B2
L_FE34AE:
    subq.w #5,d5
    addq.w #4,d6
L_FE34B2:
    bsr.w L_FE371A
    subq.w #1,d1
    bne L_FE34C0
    lea [SmallOne,pc],a2
    bra L_FE34CE
L_FE34C0:
    subq.w #1,d1
    bne L_FE34CA
    lea [SmallTwo,pc],a2
    bra L_FE34CE
L_FE34CA:
    lea [SmallThree,pc],a2
L_FE34CE:
    moveq #$00,d0
    moveq #$04,d1
    bsr.w L_FE342C
L_FE34D6:
    move.l [a7]+,d0
    rts
L_FE34DA:
    bsr.w L_FE3168
    moveq #$73,d5
    moveq #$10,d6
    bsr.w L_FE371A
    movea.l a6,a5
    bsr.w L_FE35E2
L_FE34EC:
    lea [D_FE3C88,pc],a2
    bsr L_FE34FA
    lea [D_FE3CD6,pc],a2
    bsr L_FE34FA
    rts
L_FE34FA:
    movem.l d0-d3/a5-a6,-[a7]
    movea.l a5,a6
    addq.w #6,a6
    movem.l a5-a6,-[a7]
    bsr.w L_FE35E2
    movem.l [a7]+,a5-a6
    moveq #$54,d3
    moveq #$1F,d2
L_FE3512:
    moveq #$02,d1
L_FE3514:
    move.w [a6],d0
    or.w d0,[a5]+
    clr.w [a6]+
    dbf d1,L_FE3514
    adda.l d3,a5
    adda.l d3,a6
    dbf d2,L_FE3512
    movem.l [a7]+,d0-d3/a5-a6
    rts
L_FE352C:
    movem.l d0-d1/a2,-[a7]
    bsr.w L_FE3168
    moveq #$73,d5
    moveq #$10,d6
    bsr.w L_FE371A
    move.l a2,d1
    bpl L_FE354C
    bclr #$1F,d1
    movea.l d1,a2
    bsr.w L_FE3424
    bra L_FE3550
L_FE354C:
    bsr.w L_FE35E2
L_FE3550:
    movem.l [a7]+,d0-d1/a2
    rts
L_FE3556:
    bsr.w L_FE3168
    moveq #$73,d5
    moveq #$10,d6
    bsr.w L_FE371A
    movea.l a6,a5
    bsr L_FE35E2
    lea [D_FE3C65,pc],a2
    movea.l a5,a6
    adda.w #$0006,a6
    bsr L_FE35E2
    rts
L_FE3574:
    movem.l d0-d2,-[a7]
    moveq #$06,d0
    moveq #$20,d1
    moveq #-$01,d2
    bsr.w L_FE312E
    movem.l [a7]+,d0-d2
    rts
L_FE3588:
    lea [D_FE398B,pc],a2
    movea.w #$1DF6,a6
    bra L_FE35AE
L_FE3592:
    lea [D_FE39CE,pc],a2
    movea.w #$1E04,a6
    bra L_FE35AE
L_FE359C:
    lea [D_FE394B,pc],a2
    movea.w #$1E12,a6
    bra L_FE35AE
L_FE35A6:
    lea [D_FE3A14,pc],a2
    movea.w #$1E20,a6
L_FE35AE:
    adda.l [ScreenBase].w,a6
    bsr L_FE35E2
    rts
L_FE35B6:
    bsr L_FE3588
    movea.w #$1DF6,a5
    bra L_FE35D4
L_FE35BE:
    bsr L_FE3592
    movea.w #$1E04,a5
    bra L_FE35D4
L_FE35C6:
    bsr L_FE359C
    movea.w #$1E12,a5
    bra L_FE35D4
L_FE35CE:
    bsr L_FE35A6
    movea.w #$1E20,a5
L_FE35D4:
    lea [D_FE3C88,pc],a2
    adda.l [ScreenBase].w,a5
    bsr.w L_FE34FA
    rts
L_FE35E2:
    movem.l d0-d2/a0/a2,-[a7]
    movea.l a6,a0
    moveq #$17,d1
    moveq #$05,d2
L_FE35EC:
    move.w #$0100,d0
    move.b [a2]+,d0
L_FE35F2:
    lsr.w #1,d0
    beq L_FE360A
    bcc L_FE35FC
    clr.b [a6]+
    bra L_FE35FE
L_FE35FC:
    move.b [a2]+,[a6]+
L_FE35FE:
    dbf d2,L_FE35F2
    adda.w #$0054,a6
    moveq #$05,d2
    bra L_FE35F2
L_FE360A:
    dbf d1,L_FE35EC
    movea.l a0,a6
    movea.l a6,a2
    adda.w #$005A,a2
    move.w #$001E,d1
L_FE361A:
    move.l [a6]+,d0
    eor.l d0,[a2]+
    move.w [a6]+,d0
    eor.w d0,[a2]+
    adda.w #$0054,a2
    adda.w #$0054,a6
    dbf d1,L_FE361A
    movem.l [a7]+,d0-d2/a0/a2
    rts
L_FE3634:
    movem.l d0/d2,-[a7]
    lea [OptionsText,pc],a2
    cmpa.l a2,a3
    beq L_FE36B0
    movea.l a3,a2
    move.b [KeyboardId].w,d0
    beq L_FE36B0
    andi.b #$3F,d0
    move.b d0,d2
    andi.b #$F0,d2
    beq L_FE36B0
    cmpi.b #$30,d2
    bne L_FE3662
    cmpi.b #$3D,d0
    beq L_FE3686
    bra L_FE36B0
L_FE3662:
    cmpi.b #$20,d2
    bne L_FE3686
    cmpi.b #$2F,d0
    beq L_FE36B0
    cmpi.b #$2E,d0
    beq L_FE36A6
    cmpi.b #$26,d0
    beq L_FE36A6
    cmpi.b #$2D,d0
    beq L_FE36AA
    cmpi.b #$27,d0
    beq L_FE36AA
L_FE3686:
    btst #$07,[RomFlags].w
    bne L_FE36A0
    subi.w #$000A,d5
    bsr L_FE36B8
    addi.w #$000A,d5
    bsr L_FE36B8
    addi.w #$000A,d5
    bra L_FE36B0
L_FE36A0:
    bsr L_FE36D2
    bsr L_FE36D2
    bra L_FE36B0
L_FE36A6:
    tst.b [a3]+
    bne L_FE36A6
L_FE36AA:
    tst.b [a3]+
    bne L_FE36AA
    movea.l a3,a2
L_FE36B0:
    bsr L_FE36B8
    movem.l [a7]+,d0/d2
    rts
L_FE36B8:
    movem.l d5-d6,-[a7]
    bsr L_FE3700
    move.l a3,-[a7]
    tst.w d1
    beq L_FE36CA
    lea [Ellipsis,pc],a3
    bsr L_FE3700
L_FE36CA:
    movea.l [a7]+,a3
    movem.l [a7]+,d5-d6
    rts
L_FE36D2:
    bsr L_FE3700
    moveq #$2F,d0
    bsr L_FE373A
    rts
L_FE36DA:
    movem.l d4-d6,-[a7]
    move.w #$007E,d5
    moveq #$18,d6
    move.w d5,d4
    bsr L_FE3700
    movem.l [a7]+,d4-d6
    rts
DisplayMessage:
    mulu #$000A,d5
    bsr L_FE3700
    rts
L_FE36F6:
    bsr L_FE3700
    addi.w #$000A,d5
    moveq #$01,d6
    rts
L_FE3700:
    move.l d0,-[a7]
L_FE3702:
    cmpi.w #$014C,d5
    ble L_FE370C
    bsr.w L_FE2B08
L_FE370C:
    clr.l d0
    move.b [a3]+,d0
    beq L_FE3716
    bsr L_FE373A
    bra L_FE3702
L_FE3716:
    move.l [a7]+,d0
    rts
L_FE371A:
    movea.l [ScreenBase].w,a6
L_FE371E:
    move.l d0,-[a7]
    clr.l d0
    move.w d5,d0
    mulu #$005A,d0
    addi.w #$005A,d0
    add.l a6,d0
    movea.l d0,a6
    clr.l d0
    move.w d6,d0
    adda.l d0,a6
    move.l [a7]+,d0
    rts
L_FE373A:
    movem.l d0-d1/a2/a6,-[a7]
    bsr L_FE371A
    andi.w #$007F,d0
    tst.b d0
    beq L_FE3780
    cmpi.b #$20,d0
    beq L_FE377A
    cmpi.b #$0D,d0
    beq L_FE3786
    cmpi.b #$3F,d0
    beq L_FE378E
    subi.b #$2D,d0
    blt L_FE3774
    cmpi.b #$0C,d0
    ble L_FE3794
    subq.b #7,d0
    cmpi.b #$0D,d0
    blt L_FE3774
    cmpi.b #$26,d0
    ble L_FE3794
L_FE3774:
    lea [InvertedQuestionMark,pc],a2
    bra L_FE37A0
L_FE377A:
    lea [Font,pc],a2
    bra L_FE37A0
L_FE3780:
    lea [AppleGlyph,pc],a2
    bra L_FE37A0
L_FE3786:
    addi.w #$000A,d5
    move.w d4,d6
    bra L_FE37B4
L_FE378E:
    lea [QuestionMark,pc],a2
    bra L_FE37A0
L_FE3794:
    move.w d0,d1
    lsl.w #3,d0
    sub.w d1,d0
    sub.w d1,d0
    lea [Font + 6,pc,d0.w],a2
L_FE37A0:
    clr.l d0
    moveq #$05,d1
    clr.b [a6]
    adda.l #$0000005A,a6
    bsr.w L_FE342C
    clr.b [$0276,a6]
L_FE37B4:
    movem.l [a7]+,d0-d1/a2/a6
    rts

;; The font the ROM draws text with: space, minus, period, slash, the digits and the capital letters, each six
;; rows of eight pixels, the leftmost pixel in bit 7.
Font:
    ; Space
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    ; '-'
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %01111100
    .byte %00000000
    .byte %00000000
    ; '.'
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00000000
    .byte %00110000
    ; '/'
    .byte %00000100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01000000
    .byte %10000000
    ; '0'
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '1'
    .byte %00001000
    .byte %00111000
    .byte %00001000
    .byte %00001000
    .byte %00001000
    .byte %00001000
    ; '2'
    .byte %00111000
    .byte %01000100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01111100
    ; '3'
    .byte %00111000
    .byte %01000100
    .byte %00011000
    .byte %00000100
    .byte %01000100
    .byte %00111000
    ; '4'
    .byte %00001000
    .byte %00011000
    .byte %00101000
    .byte %01001000
    .byte %01111100
    .byte %00001000
    ; '5'
    .byte %01111100
    .byte %01000000
    .byte %01111000
    .byte %00000100
    .byte %01000100
    .byte %00111000
    ; '6'
    .byte %00111000
    .byte %01000000
    .byte %01111000
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '7'
    .byte %01111100
    .byte %00001000
    .byte %00010000
    .byte %00010000
    .byte %00100000
    .byte %00100000
    ; '8'
    .byte %00111000
    .byte %01000100
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %00111000
    ; '9'
    .byte %00111000
    .byte %01000100
    .byte %01000100
    .byte %00111100
    .byte %00000100
    .byte %00111000
    ; 'A'
    .byte %00110000
    .byte %01001000
    .byte %10000100
    .byte %11111100
    .byte %10000100
    .byte %10000100
    ; 'B'
    .byte %11111000
    .byte %10000100
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    ; 'C'
    .byte %01111000
    .byte %10000100
    .byte %10000000
    .byte %10000000
    .byte %10000100
    .byte %01111000
    ; 'D'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %11111000
    ; 'E'
    .byte %11111100
    .byte %10000000
    .byte %11111000
    .byte %10000000
    .byte %10000000
    .byte %11111100
    ; 'F'
    .byte %11111100
    .byte %10000000
    .byte %11111000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    ; 'G'
    .byte %01111000
    .byte %10000100
    .byte %10000000
    .byte %10011100
    .byte %10000100
    .byte %01111100
    ; 'H'
    .byte %10000100
    .byte %10000100
    .byte %11111100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    ; 'I'
    .byte %00111000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00111000
    ; 'J'
    .byte %00011100
    .byte %00001000
    .byte %00001000
    .byte %00001000
    .byte %10001000
    .byte %01110000
    ; 'K'
    .byte %10001000
    .byte %10010000
    .byte %10100000
    .byte %11010000
    .byte %10001000
    .byte %10000100
    ; 'L'
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %11111100
    ; 'M'
    .byte %10000100
    .byte %11001100
    .byte %10110100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    ; 'N'
    .byte %10000100
    .byte %11000100
    .byte %10100100
    .byte %10010100
    .byte %10001100
    .byte %10000100
    ; 'O'
    .byte %01111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %01111000
    ; 'P'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    .byte %10000000
    .byte %10000000
    ; 'Q'
    .byte %01111000
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10010100
    .byte %01111000
    ; 'R'
    .byte %11111000
    .byte %10000100
    .byte %10000100
    .byte %11111000
    .byte %10001000
    .byte %10000100
    ; 'S'
    .byte %01111000
    .byte %10000100
    .byte %01100000
    .byte %00011000
    .byte %10000100
    .byte %01111000
    ; 'T'
    .byte %11111110
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    ; 'U'
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %10000100
    .byte %01111000
    ; 'V'
    .byte %01000100
    .byte %01000100
    .byte %00101000
    .byte %00101000
    .byte %00010000
    .byte %00010000
    ; 'W'
    .byte %10000010
    .byte %10000010
    .byte %10010010
    .byte %10101010
    .byte %01000100
    .byte %01000100
    ; 'X'
    .byte %01000100
    .byte %00101000
    .byte %00010000
    .byte %00101000
    .byte %01000100
    .byte %10000010
    ; 'Y'
    .byte %10000010
    .byte %01000100
    .byte %00101000
    .byte %00010000
    .byte %00010000
    .byte %00010000
    ; 'Z'
    .byte %11111100
    .byte %00001000
    .byte %00010000
    .byte %00100000
    .byte %01000000
    .byte %11111100
.assert * - Font = 40 * 6, "The font has 40 glyphs of six rows."

;; A question mark, in the font's shape, for the monitor's prompts.
QuestionMark:
    .byte %00111000
    .byte %01000100
    .byte %00001000
    .byte %00010000
    .byte %00000000
    .byte %00010000

;; The question mark, inverted, which the ROM draws for a character the font doesn't have.
InvertedQuestionMark:
    .byte %11000111
    .byte %10111011
    .byte %11110111
    .byte %11101111
    .byte %11111111
    .byte %11101111

;; An Apple.
AppleGlyph:
    .byte %00001000
    .byte %01110111
    .byte %11111110
    .byte %11111110
    .byte %01111111
    .byte %00111110

;; The character each key gives, by the key's code less $20.
KeyCharacters:
    .byte $1B, $2D, $11, $12, $37, $38, $39, $14, $34, $35, $36, $13, $2E, $32, $33, $03
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $2D, $3D, $00, $00, $50, $08, $00, $00, $0D, $30, $00, $00, $2F, $31, $00, $00
    .byte $39, $30, $55, $49, $4A, $4B, $5B, $5D, $4D, $4C, $3B, $27, $20, $2C, $2E, $4F
    .byte $45, $36, $37, $38, $35, $52, $54, $59, $00, $46, $47, $48, $56, $43, $42, $4E
    .byte $41, $32, $33, $34, $31, $51, $53, $57, $00, $5A, $58, $44, $00, $00, $00, $00

;; The mouse pointer: sixteen rows of sixteen pixels. The ROM draws it as its own mask, so it is solid.
Pointer:
    .dbyt %1000000000000000
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111100000000000
    .dbyt %1111100000000000
    .dbyt %1100110000000000
    .dbyt %1000110000000000
    .dbyt %0000011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000

;; A small one, five rows of four pixels.
SmallOne:
    .byte %11100000
    .byte %01100000
    .byte %01100000
    .byte %01100000
    .byte %11110000

;; A small two, five rows of four pixels.
SmallTwo:
    .byte %11100000
    .byte %00110000
    .byte %01100000
    .byte %11000000
    .byte %11110000

;; A small three, five rows of four pixels.
SmallThree:
    .byte %11100000
    .byte %00110000
    .byte %01100000
    .byte %00110000
    .byte %11100000

;; The icons, in the ROM's compressed form; each label is where an icon starts. They are not named yet.
D_FE394B:
    .byte $FF, $FF, $FF, $3F, $03, $FF, $00, $FF, $FF, $FF, $E0, $01, $FF, $FF, $FF, $E4
    .byte $FF, $C0, $70, $2F, $F9, $50, $66, $9E, $C0, $01, $80, $F7, $03, $79, $56, $06
    .byte $74, $FE, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $3F, $01, $AA, $60, $AA, $AF
    .byte $FF, $C0, $03, $07, $C4, $FF, $E0, $55, $55, $50, $F1, $FF, $FF, $F8, $FF, $FF
D_FE398B:
    .byte $FF, $FF, $FF, $3F, $03, $FF, $00, $FF, $FF, $FF, $E0, $01, $FF, $FF, $FF, $C4
    .byte $FF, $C0, $79, $F2, $40, $F9, $38, $E0, $BF, $E0, $EF, $F0, $71, $38, $01, $80
    .byte $79, $FC, $03, $C0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $3F, $01, $FE, $C0, $AA
    .byte $AA, $BF, $C0, $03, $FC, $84, $1F, $E0, $01, $55, $55, $40, $E1, $03, $FF, $FF
    .byte $E0, $FF, $FF
D_FE39CE:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $C3, $1F, $FF, $FF, $C0, $80, $0F, $FF, $FF, $80
    .byte $07, $FF, $E0, $E3, $03, $FF, $F0, $FF, $FF, $FF, $71, $04, $5E, $88, $02, $1C
    .byte $8E, $50, $03, $8C, $70, $C7, $01, $0C, $20, $7B, $0E, $04, $0C, $5E, $88, $03
    .byte $FF, $D5, $57, $00, $FF, $80, $07, $FF, $80, $03, $FF, $C0, $F3, $2A, $A8, $FC
    .byte $7F, $FC, $FF, $FF, $FF, $FF
D_FE3A14:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $E1, $01, $FF, $FF, $80, $FC, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $DF, $03, $63, $EA, $AD, $80
    .byte $01, $3C, $C0, $06, $15, $50, $CF, $3F, $F8
D_FE3A3D:
    .byte $FF, $FF, $FF, $61, $1F, $FF, $FF, $F8, $0F, $18, $FF, $FF, $F0, $0F, $FF, $FF
    .byte $86, $F0, $11, $FF, $FF, $88, $6D, $05, $A0, $02, $18, $80, $01, $40, $01, $4F
    .byte $F2, $CE, $80, $A8, $15, $F3, $54, $2A, $3C, $2A, $54, $14, $28, $CF, $08, $10
    .byte $FF, $3C, $08, $10, $14, $28, $CF, $28, $14, $F3, $50, $0A, $1C, $A0, $05, $01
    .byte $46, $62, $86, $80, $02, $88, $11, $40, $61, $05, $10, $08, $A0, $11, $18, $E0
    .byte $07, $88, $0F, $FF, $FF, $86, $F0, $0F, $FF, $FF, $F0, $E1, $1F, $FF, $FF, $F8
    .byte $FF, $FF
D_FE3A9F:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $1F, $FF, $FF, $FF, $FF, $F8
    .byte $3F, $FF, $F0, $FF, $FF, $FF, $FC, $FF, $CC, $03, $7F, $01, $80, $CF, $03, $7F
    .byte $FC, $01, $80, $00, $3F, $FF, $FF, $FF, $FF, $FC, $1C, $FF, $60, $FF, $F3, $FF
    .byte $38, $03, $0C, $FD, $C0, $FF, $FF, $FF, $FF, $FF, $FF
D_FE3ADA:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $2F, $08, $1F, $FF, $08, $FF, $FC
    .byte $10, $1F, $FF, $FF, $FC, $02, $20, $1F, $FF, $FF, $FC, $47, $F8, $20, $1F, $FF
    .byte $FF, $FC, $80, $1F, $FF, $08, $FF, $FC, $80, $1F, $FF, $FF, $FC, $80, $47, $F8
    .byte $1F, $FF, $FF, $FC, $20, $E0, $1F, $FF, $FF, $FC, $10, $FB, $08, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF
D_FE3B1E:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $EF, $02, $38, $03, $FF, $04, $07
    .byte $FF, $22, $88, $3F, $FF, $F8, $11, $FE, $E8, $7F, $FF, $FC, $20, $8B, $20, $7F
    .byte $FF, $FC, $A0, $11, $FE, $3F, $FF, $F8, $08, $E3, $07, $FF, $84, $F8, $03, $FF
    .byte $02, $FF, $FF, $FF, $FF, $FF, $FF, $FF
D_FE3B56:
    .byte $FF, $79, $07, $FE, $0F, $C6, $FF, $7F, $FF, $F0, $71, $FF, $FF, $F8, $0A, $18
    .byte $AA, $AA, $A8, $FA, $AA, $AA, $F6, $A0, $60, $E3, $03, $C0, $07, $38, $04, $20
    .byte $06, $08, $10, $FF, $F3, $08, $10, $3C, $04, $20, $03, $C0, $FF, $FF, $FF, $FF
    .byte $61, $1F, $FF, $FF, $F8, $0F, $38, $FF, $FF, $F0, $01, $80, $CF, $02, $40, $F3
    .byte $04, $20, $3C, $08, $10, $10, $08, $CF, $1C, $38, $FF, $FF, $CF, $03, $C0
D_FE3BA5:
    .byte $CF, $01, $C0, $FF, $3F, $0E, $38, $CF, $08, $08, $F3, $04, $10, $3C, $02, $20
    .byte $01, $40, $DF, $80, $F3, $01, $C0, $3F, $01, $40, $20, $1B, $6D, $B6, $DB, $60
    .byte $16, $DB, $08, $6D, $B6, $DF, $3B, $6D, $B6, $DB, $80, $67, $80, $06, $DB, $6D
    .byte $B6, $D8, $FF, $0F, $4F, $FF, $FF, $FF, $00, $FF, $F0, $FF, $FF, $FF, $FF, $FF
    .byte $F8, $00, $1B, $6D, $B6, $D8, $36, $C0, $1B, $6D, $00, $B6, $D8, $36, $C0, $1B
    .byte $6D, $B6, $D8, $00, $36, $C0, $1B, $6D, $B6, $D8, $36, $C0, $00, $1B, $6D, $B6
    .byte $D8, $36, $C0, $1B, $6D, $00, $B6, $D8, $36, $C0, $1B, $FF, $FF, $D8, $00, $36
    .byte $C0, $1B, $FF, $FF, $D8, $36, $C0, $00, $FF, $FF, $FF, $FF, $FF, $F8, $7F, $FF
    .byte $F0, $FF, $FF, $FF, $F0, $FF
D_FE3C2B:
    .byte $FD, $E0, $FF, $F3, $07, $1C, $3C, $04, $04, $02, $08, $CF, $01, $10, $F7, $A0
    .byte $3D, $40, $01, $E0, $FF, $F3, $01, $20, $7F, $3F, $9C, $FF, $80, $FF, $FE, $FF
    .byte $FF, $3C, $7E, $7C, $FF, $FE, $CF, $1F, $F0, $F3, $0F, $E0, $3C, $0F, $E0, $1F
    .byte $F0, $FF, $FF, $FF, $FF, $FF, $FF, $CF, $FF, $FE
D_FE3C65:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $CF, $0F, $E0, $F3, $03, $80, $FE, $0C
    .byte $CF, $03, $80, $F7, $E0, $BF, $03, $EF, $03, $FF, $FE, $03, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF
D_FE3C88:
    .byte $CF, $07, $80, $F3, $0E, $80, $BE, $1B, $36, $EF, $6C, $7B, $D8, $01, $9E, $B0
    .byte $03, $60, $E7, $06, $C0, $79, $0D, $80, $1B, $DF, $36, $F7, $6C, $3D, $D8, $01
    .byte $B0, $CF, $03, $60, $F3, $06, $C0, $BC, $0D, $80, $1B, $EF, $36, $FB, $6C, $9E
    .byte $D8, $01, $B0, $E7, $03, $60, $38, $F8, $06, $C0, $DC, $0D, $CE, $80, $36, $1B
    .byte $F3, $1B, $36, $3C, $0D, $EC, $06, $D8, $CF, $03, $30, $F3, $01, $E0
D_FE3CD6:
    .byte $3C, $03, $C0, $02, $E0, $CF, $01, $B0, $F7, $D8, $7D, $6C, $36, $DF, $1B, $E7
    .byte $0D, $80, $79, $06, $C0, $03, $9E, $60, $01, $B0, $EF, $D8, $FB, $6C, $BE, $36
    .byte $1B, $CF, $0D, $80, $F3, $06, $C0, $3C, $03, $60, $01, $B0, $DF, $D8, $F7, $6C
    .byte $7D, $36, $1B, $9F, $0D, $80, $E7, $06, $C0, $79, $03, $60, $01, $BE, $B0, $D8
    .byte $EF, $6C, $FB, $36, $3E, $1B, $0E, $80
D_FE3D1E:
    .byte $FF, $FF, $FF, $FF, $1F, $03, $FF, $FF, $86, $F8, $07, $FF, $FF, $F4, $EF, $0A
    .byte $FB, $05, $BC, $02, $80, $01, $FF, $7D, $78, $84, $CF, $01, $02, $FF, $7C, $01
    .byte $02, $84, $DF, $78, $FF, $FF, $FF, $7F, $07, $10, $FF, $FF, $FF, $80, $03, $FF
    .byte $FF, $FE, $FF, $FF, $FF, $FF
D_FE3D54:
    .byte $FF, $0F, $03, $FF, $FF, $FF, $00, $FF, $C0, $07, $FF, $FF, $FF, $FF, $E0, $10
    .byte $0C, $FF, $FF, $F0, $30, $01, $FF, $70, $FF, $F8, $07, $80, $01, $9E, $FF, $01
    .byte $FF, $CF, $07, $80, $FF, $3F, $07, $80, $E7, $01, $FF, $09, $01, $FF, $01, $FF
    .byte $FF, $F8, $40, $07, $80, $0C, $FF, $FF, $F0, $30, $00, $07, $FF, $FF, $FF, $FF
    .byte $E0, $03, $FF, $00, $FF, $FF, $FF, $C0, $03, $FF, $FF, $FF, $00, $FF, $E0, $07
    .byte $FF, $FF, $FF, $FF, $F0, $61, $AA, $AA, $AA, $95, $FF, $18, $FF, $FF, $9F, $5F
    .byte $FF, $FD, $86, $1F, $0A, $AA, $A8, $15, $3F, $07, $FF, $00, $FF, $FF, $FF, $F0
    .byte $03, $FF, $FF, $FF, $FC, $FF, $E0, $FF, $FF, $FF

;; The power cycling alert's first line, before the interval.
PowerCyclingText:
    .byte "POWER CYCLING AT ", 0

;; Before the run time, in power cycling.
TimeText:
    .byte "TIME IS ", 0

;; The floppy drive test's title.
DriveTestText:
    .byte "DRIVE TEST", 0

;; Before the count of power cycling's passes.
LoopCountText:
    .byte "LOOP COUNT IS ", 0

;; The parameter memory bus error's message.
ParameterMemoryErrorText:
    .byte "PM BUS ERROR", 0

;; The floppy drive test's failure.
FloppyTestFailedText:
    .byte "FLOPPY TEST FAILED", 0

;; Before the floppy drive test's count of errors.
FloppyErrorCountText:
    .byte "FLOPPY ERROR COUNT IS ", 0

;; The word for testing in English, French and German.
TestingText:
    .byte "TESTING", 0
    .byte "TEST", 0
    .byte "ES WIRD GETESTET", 0

;; The restart button's label in English, French and German.
RestartText:
    .byte "RESTART", 0
    .byte "RECOMMENCER", 0
    .byte "NEU STARTEN", 0

;; The continue button's label in English, French and German.
ContinueText:
    .byte "CONTINUE", 0
    .byte "CONTINUER", 0
    .byte "WEITERMACHEN", 0

;; The startup menu's title in English, French and German.
StartupFromText:
    .byte "STARTUP FROM", 0
    .byte "DEMARRER DE", 0
    .byte "STARTEN VON", 0

;; Three periods.
Ellipsis:
    .byte "...", 0

;; The service mode menu's title.
OptionsText:
    .byte "OPTIONS", 0

;; The service mode menu: each option and its key.
OptionTexts:
    .byte "DISPLAY MEM   1", 0
    .byte "SET MEMORY    2", 0
    .byte "CALL PROGRAM  3", 0
    .byte "LOOP ON TEST  4", 0
    .byte "ADJUST VIDEO  5", 0
    .byte "POWER CYCLE   6", 0
    .byte "QUIT          7", 0

;; The codes of the keys 1 to 7, which pick <OptionTexts>.
OptionKeys:
    .byte $F4, $F1, $F2, $F3, $E4, $E1, $E2

;; The tests the service mode's loop-on-test option offers, a line each.
TestMenuText:
    .byte "1 - ROM", RETURN
    .byte "2 - MMU", RETURN
    .byte "3 - VIDEO", RETURN
    .byte "4 - PARITY", RETURN
    .byte "5 - PARA VIA", RETURN
    .byte "6 - KYBD VIA", RETURN
    .byte "7 - COPS", RETURN
    .byte "8 - SCC", RETURN
    .byte "9 - DISK", RETURN
    .byte "A - CLOCK", RETURN
    .byte "B - MEMORY", RETURN
    .byte "C - IO SLOTS", 0

;; The monitor's prompt for address.
AddressPrompt:
    .byte "ADDRESS ?", 0

;; The monitor's prompt for data.
DataPrompt:
    .byte "DATA ?", 0

;; The monitor's prompt for count.
CountPrompt:
    .byte "COUNT ?", 0

;; The monitor's prompt for test.
TestPrompt:
    .byte "TEST ?", 0

;; The monitor's prompt for what.
WhatPrompt:
    .byte "WHAT ?", 0

; Unused.
    .res $12

;; The ROM's ID: the copyright year and owner, the version and the revision.
RomId:
    .byte "C84APPLE"
    .byte $02

;; The ROM's revision letter, which the screen shows.
RomRevision:
    .byte "H"

;; The word that makes the ROM's checksum 0.
Checksum:
    .dbyt $3F7B
