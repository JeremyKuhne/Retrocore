; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Operating System's utilities ($40F72C-$40FEE3 and $409B76-$40A3C9)
;;
;; The clock chip has the date and time, as the seconds since the start of 1904, and 20 bytes of settings, the parameter
;; RAM, which a battery keeps. The ROM keeps a copy of both, at <Time> and <SPValid>. These computers' chip has 256
;; bytes, of which the 20 are a part. The chip takes a byte at a time, by <ClockCommand>.
;;
;; The rest compares strings, waits, and makes the application's heap zone. *Inside Macintosh*, Volumes II (INSIDEMAC2)
;; and III (INSIDEMAC3), describes the calls.

;; The bytes of the settings that the older clock chip has too.
SETTINGS_BYTES = 20

;; What <SPValid> is when the settings are good.
SETTINGS_GOOD = $A8

;; Commands of the clock chip: the first of 16 settings, and of 4 more, to write, and the first byte of the time. Each
;; next one is 4 higher.
.enum ClockWrite
    TIME = $01
    MORE_SETTINGS = $21
    SETTINGS = $41
.endenum

;; Of a command of the clock chip, set to read.
CLOCK_READ = $80

;; The bits of a command that tell a two-byte one.
CLOCK_LONG_MASK = $78

;; What those bits are in a two-byte command.
CLOCK_LONG = $38

;; The command of the clock chip that tests it: a byte to write that has no effect.
CLOCK_TEST = $31

;; The command of the clock chip that sets whether it can be written.
CLOCK_PROTECT = $35

;; What <CLOCK_PROTECT> has to let the clock chip be written.
CLOCK_OPEN = $55

;; What <CLOCK_PROTECT> has to keep it from being written.
CLOCK_CLOSED = $D5

;; Of <HardwareFlags>, set for a clock chip with 256 bytes of settings.
MORE_SETTINGS_BIT = 6

;; Of <HardwareFlags>, set after a start that found the settings good, and the 256 bytes if the chip has them.
SETTINGS_GOOD_BIT = 5

;; What is at <MORE_SETTINGS_MARK_AT> of the 256 bytes once they have been set up, 'Bugs'.
MORE_SETTINGS_MARK = 'B' << 24 | 'u' << 16 | 'g' << 8 | 's'

;; Where <MORE_SETTINGS_MARK> is.
MORE_SETTINGS_MARK_AT = $0C

;; The first of the 256 bytes that <InitUtilRoutine> clears.
MORE_SETTINGS_START = $20

;; The first after the last of them, counting on from 0 after $FF.
MORE_SETTINGS_END = $08

;; The start of a two-byte command that reads one of the 256 bytes, before 8 bits of address among others.
MORE_SETTINGS_READ = $17

;; The start of one that writes one.
MORE_SETTINGS_WRITE = $07

;; The bits that are set in the first byte of any command for the 256 bytes, in the high byte of a word.
MORE_SETTINGS_BITS = $3800

;; The result when two readings of the clock differ, twice.
;; Also: clkRdErr (INSIDEMAC3)
ERROR_CLOCK_READ = -85

;; The result when the time written doesn't read back.
;; Also: clkWrErr (INSIDEMAC3)
ERROR_CLOCK_WRITE = -86

;; The result when the settings written don't read back.
;; Also: prWrErr (INSIDEMAC3)
ERROR_SETTINGS_WRITE = -87

;; The result when the settings weren't good at the start and are now what <DefaultSettings> has, or when the chip's
;; other bytes weren't set up yet.
;; Also: prInitErr (INSIDEMAC2)
ERROR_SETTINGS_BAD = -88

;; The room that the application's heap zone gets at first, with its <Zone>.
APPLICATION_HEAP_BYTES = $1800

;; How many master pointers the application's heap zone gets at a time.
APPLICATION_MASTER_POINTERS = 64

;; Mends the entries of the drivers whose <DeviceEntry::DRIVER> is a handle after the application's heap was emptied:
;; the RDrvrInstall trap, which only the system uses. A driver in that heap has gone, so its entry is cleared, but for
;; its number and its storage, in the Macintosh SE the latter only if it isn't in that heap. The others lose their
;; window, and their storage if it is in that heap.
;; Out: a7 = as it was
;; Keeps: d0-d7, a0-a6
.proc RDrvrInstallRoutine
    movem.l d0-d4/a0-a3,-[a7]
    movea.l [UTableBase].w,a3
    move.w [UnitCount].w,d3
    moveq #-1,d4 ; the number of the first driver
    Next:
    move.l [a3]+,d0
    beq Skip
    movea.l d0,a1
    move.l [a1],d0
    beq Skip
    movea.l d0,a1
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq Skip
    move.l [a1],d0
    beq Skip
    move.l [DeviceEntry::STORAGE,a1],d1
    .if SE_ROM
    bsr.w IsProgramRoutine
    bne InSystemHeap
    .else
    cmp.l [ApplZone].w,d0
    blt InSystemHeap
    .endif
    moveq #DEVICE_ENTRY_BYTES - 1,d0
    movea.l a1,a0
    Clear:
    clr.b [a0]+
    dbf d0,Clear
    bset #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    move.w d4,[DeviceEntry::REFERENCE,a1]

    ; The windows have gone, and so has a driver's memory in the application's heap. In the Macintosh Plus an
    ; entry just cleared gets the old handle back all the same, as it holds 0 here, which is below the heap.
    InSystemHeap:
    clr.l [DeviceEntry::WINDOW,a1]
    .if SE_ROM
    move.l d1,d0
    bsr.w IsProgramRoutine
    bne SetStorage
    .else
    move.l [DeviceEntry::STORAGE,a1],d0
    cmp.l [ApplZone].w,d0
    blt SetStorage
    .endif
    moveq #0,d1
    SetStorage:
    move.l d1,[DeviceEntry::STORAGE,a1]
    Skip:
    subq.w #1,d4
    subq.w #1,d3
    bne Next
    movem.l [a7]+,d0-d4/a0-a3
    rts
    .if SE_ROM

    ;; Does nothing: the routine of trap $A0BE, which isn't documented.
    ;; Keeps: d0-d7, a0-a7
    DoNothing:
    rts
    .endif
.endproc

;; Copies bytes of the settings' copy: the routine of trap $A037, which isn't documented.
;; In: d0 = which of the <SETTINGS_BYTES>, a bit each, from bit 0 for the first, a0 = where to write them, one after the
;;   other
;; Out: a0 = after the last, d0 = 0
;; Keeps: d1, d3-d7, a2-a6
.proc CopySettings
    lea [SPValid].w,a1
    bsr CopyMarkedBytes
    moveq #0,d0
    rts
.endproc

;; Copies the bytes that a mask marks.
;; In: d0 = the mask, a bit each for <SETTINGS_BYTES> bytes, a0 = where to write them, a1 = the bytes
;; Out: a0 = after the last, a1 = after the <SETTINGS_BYTES>, d0 = the mask's higher bits
;; Keeps: d1, d3-d7, a2-a6
.proc CopyMarkedBytes
    moveq #SETTINGS_BYTES - 1,d2
    Next:
    lsr.l #1,d0
    bcc Skip
    move.b [a1],[a0]+
    Skip:
    addq.l #1,a1
    dbf d2,Next
    rts
.endproc

;; Writes the settings at <SPValid> to the clock chip, and reads them back: the WriteParam trap.
;; Out: d0 = <ERROR_SETTINGS_WRITE> if they differ, or 0, a word
;; Keeps: d1, d3-d7, a2-a6
.proc WriteParam
    bsr.w WriteSettings
    lea [Scratch20].w,a1
    bsr.w ReadSettings
    lea [SPValid].w,a0
    moveq #ERROR_SETTINGS_WRITE,d0
    moveq #SETTINGS_BYTES / 4 - 1,d2
    Next:
    cmpm.l [a0]+,[a1]+
    bne Return
    dbf d2,Next
    moveq #0,d0
    Return:
    rts
.endproc

;; Reads the clock: the ReadDateTime trap.
;; In: a0 = where to write the time, a long
;; Out: d0 = <ERROR_CLOCK_READ>, or 0
;; Keeps: d1-d7, a0-a6
.proc ReadDateTime
    bsr.w ReadClock
    move.l [Time].w,[a0]
    rts
.endproc

;; Sets the clock: the SetDateTime trap.
;; In: d0 = the time
;; Out: d0 = <ERROR_CLOCK_WRITE>, <ERROR_CLOCK_READ> or 0
;; Keeps: d1-d7, a0-a6
SetDateTime:
    move.l d0,[Time].w
    bra.w WriteClock

;; Waits: the Delay trap. Lets all interrupts through.
;; In: a0 = how long, in ticks, a long
;; Out: d0 = what <Ticks> had to reach: its value at the start plus a0
;; Keeps: d1-d7, a0-a6
.proc DelayRoutine
    move #INTERRUPTS_ON,sr
    move.l [Ticks].w,d0
    add.l a0,d0
    Wait:
    cmp.l [Ticks].w,d0
    bgt Wait
    rts
.endproc

;; Finds if two strings are equal: the CmpString trap.
;; In: d0 = the first string's length in the high word and the second's in the low word, a0 = the first string, a1 = the
;;   second, d1 = the trap word, with <MATCH_CASE> and <IGNORE_MARKS>
;; Out: d0 = 0 if they are equal, or 1
;; Keeps: d3-d7, a2-a6
.proc CmpStringRoutine
    move.w d0,d2
    swap d0
    cmp.w d0,d2
    bne Differ
    swap d0
    bsr RelStringRoutine
    bpl Return
    neg.l d0
    Return:
    rts
    Differ:
    moveq #1,d0
    rts
.endproc

;; Finds which of two strings comes first: the RelString trap. The characters go by <CharacterOrder>. Where one string
;; is the start of the other, the shorter comes first.
;; In: d0 = the first string's length in the high word and the second's in the low word, a0 = the first string, a1 = the
;;   second, d1 = the trap word, with <MATCH_CASE> and <IGNORE_MARKS>
;; Out: d0 = -1 if the first string comes first, 0 if they are equal, 1 if the second comes first
;; Keeps: d3-d7, a2-a6
.proc RelStringRoutine
    bsr SetUpFolding

    ; What to answer if the shorter's characters are all in the other: D4. Every way to the loop sets the zero flag.
    moveq #0,d4
    move.w d0,d2
    swap d0
    cmp.w d0,d2
    beq Loop
    bhi SecondLonger
    moveq #1,d4
    move.w d2,d0
    cmp.w d4,d4
    bra Loop
    SecondLonger:
    moveq #-1,d4
    cmp.w d4,d4
    bra Loop
    Next:
    moveq #0,d2
    move.b [a0]+,d2
    bsr FoldCharacter
    add.w d2,d2
    move.w [0,a3,d2.w],d3
    moveq #0,d2
    move.b [a1]+,d2
    bsr FoldCharacter
    add.w d2,d2
    cmp.w [0,a3,d2.w],d3
    Loop:
    dbne d0,Next
    beq SetResult
    bhi SecondFirst
    moveq #-1,d0
    bra Done
    SecondFirst:
    moveq #1,d4
    SetResult:
    move.l d4,d0
    Done:
    bra EndFolding
.endproc

;; Changes a character for a comparison, as <SetUpFolding> set it up.
;; In: d2 = the character, a word, d1 = bit 15 to take off its mark, bit 7 to leave its case, a2 = <UpperCase>
;; Out: d2 = the character
;; Keeps: d0-d1, d3-d7, a0-a6
.proc FoldCharacter
    tst.w d1
    bpl Case
    move.b [WithoutMarks,pc,d2.w],d2
    Case:
    tst.b d1
    bmi Return
    move.b [0,a2,d2.w],d2
    Return:
    rts
.endproc

;; Sets up to compare or change characters. It leaves d3, d4, a2 and a3 on the stack, for <EndFolding>.
;; In: d1 = the trap word
;; Out: d1 = <IGNORE_MARKS> in bit 15 and <MATCH_CASE> in bit 7, d2 = 0, a2 = <UpperCase>, a3 = <CharacterOrder>
;; Keeps: d0, d3-d7, a0-a1, a4-a6
.proc SetUpFolding
    ; The return address goes on top of the registers.
    move.l [a7]+,d2
    movem.l d2-d4/a2-a3,-[a7]
    lea [UpperCase,pc],a2
    lea [CharacterOrder,pc],a3

    ; <IGNORE_MARKS> goes to bit 15, and <MATCH_CASE> to bit 0 and on to bit 7.
    rol.w #6,d1
    ror.b #1,d1
    moveq #0,d2
    rts
.endproc

;; Restores the registers that <SetUpFolding> left on the stack, and returns to its caller's caller.
;; In: (a7) = d3, d4, a2 and a3, the return address
;; Out: a7 = after them
EndFolding:
    movem.l [a7]+,d3-d4/a2-a3
    rts

;; Changes a string's letters to capitals: the UprString trap.
;; In: a0 = the string, d0 = its length, a word, d1 = the trap word, with <MATCH_CASE> to leave the case and
;;   <IGNORE_MARKS> to take off marks
;; Out: a0 = after the string, d0 = 0
;; Keeps: d3-d7, a1-a6
.proc UprString
    bsr SetUpFolding
    bra Loop
    Next:
    move.b [a0],d2
    bsr FoldCharacter
    move.b d2,[a0]+
    Loop:
    dbf d0,Next
    moveq #0,d0
    bra EndFolding
.endproc

;; Each character without its accent or other mark.
WithoutMarks:
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0A, $0B, $0C, $0D, $0E, $0F
    .byte $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $1A, $1B, $1C, $1D, $1E, $1F
    .byte $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $2A, $2B, $2C, $2D, $2E, $2F
    .byte $30, $31, $32, $33, $34, $35, $36, $37, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $40, $41, $42, $43, $44, $45, $46, $47, $48, $49, $4A, $4B, $4C, $4D, $4E, $4F
    .byte $50, $51, $52, $53, $54, $55, $56, $57, $58, $59, $5A, $5B, $5C, $5D, $5E, $5F
    .byte $60, $61, $62, $63, $64, $65, $66, $67, $68, $69, $6A, $6B, $6C, $6D, $6E, $6F
    .byte $70, $71, $72, $73, $74, $75, $76, $77, $78, $79, $7A, $7B, $7C, $7D, $7E, $7F
    .byte $41, $41, $43, $45, $4E, $4F, $55, $61, $61, $61, $61, $61, $61, $63, $65, $65
    .byte $65, $65, $69, $69, $69, $69, $6E, $6F, $6F, $6F, $6F, $6F, $75, $75, $75, $75
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $4F
    .byte $B0, $B1, $B2, $B3, $B4, $B5, $B6, $B7, $B8, $B9, $BA, $61, $6F, $BD, $BE, $6F
    .byte $C0, $C1, $C2, $C3, $C4, $C5, $C6, $C7, $C8, $C9, $CA, $41, $41, $4F, $CE, $CF
    .byte $D0, $D1, $D2, $D3, $D4, $D5, $D6, $D7, $79, $D9, $DA, $DB, $DC, $DD, $DE, $DF
    .byte $E0, $E1, $E2, $E3, $E4, $E5, $E6, $E7, $E8, $E9, $EA, $EB, $EC, $ED, $EE, $EF
    .byte $F0, $F1, $F2, $F3, $F4, $F5, $F6, $F7, $F8, $F9, $FA, $FB, $FC, $FD, $FE, $FF

;; Each character's capital. The plain letters have one, and those with a mark and the ligatures whose capital the
;; Macintosh's first character set has. Character $60, a grave accent, gives $61.
UpperCase:
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0A, $0B, $0C, $0D, $0E, $0F
    .byte $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $1A, $1B, $1C, $1D, $1E, $1F
    .byte $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $2A, $2B, $2C, $2D, $2E, $2F
    .byte $30, $31, $32, $33, $34, $35, $36, $37, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $40, $41, $42, $43, $44, $45, $46, $47, $48, $49, $4A, $4B, $4C, $4D, $4E, $4F
    .byte $50, $51, $52, $53, $54, $55, $56, $57, $58, $59, $5A, $5B, $5C, $5D, $5E, $5F
    .byte $61, $41, $42, $43, $44, $45, $46, $47, $48, $49, $4A, $4B, $4C, $4D, $4E, $4F
    .byte $50, $51, $52, $53, $54, $55, $56, $57, $58, $59, $5A, $7B, $7C, $7D, $7E, $7F
    .byte $80, $81, $82, $83, $84, $85, $86, $87, $CB, $89, $80, $CC, $81, $82, $83, $8F
    .byte $90, $91, $92, $93, $94, $95, $84, $97, $98, $99, $85, $CD, $9C, $9D, $9E, $86
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF
    .byte $B0, $B1, $B2, $B3, $B4, $B5, $B6, $B7, $B8, $B9, $BA, $BB, $BC, $BD, $AE, $AF
    .byte $C0, $C1, $C2, $C3, $C4, $C5, $C6, $C7, $C8, $C9, $CA, $CB, $CC, $CD, $CE, $CE
    .byte $D0, $D1, $D2, $D3, $D4, $D5, $D6, $D7, $D8, $D9, $DA, $DB, $DC, $DD, $DE, $DF
    .byte $E0, $E1, $E2, $E3, $E4, $E5, $E6, $E7, $E8, $E9, $EA, $EB, $EC, $ED, $EE, $EF
    .byte $F0, $F1, $F2, $F3, $F4, $F5, $F6, $F7, $F8, $F9, $FA, $FB, $FC, $FD, $FE, $FF

;; Each character's place in the alphabet, a word: the high byte is that of the letter without marks, and the low byte
;; tells its forms apart.
CharacterOrder:
    .dbyt $0000, $0100, $0200, $0300, $0400, $0500, $0600, $0700
    .dbyt $0800, $0900, $0A00, $0B00, $0C00, $0D00, $0E00, $0F00
    .dbyt $1000, $1100, $1200, $1300, $1400, $1500, $1600, $1700
    .dbyt $1800, $1900, $1A00, $1B00, $1C00, $1D00, $1E00, $1F00
    .dbyt $2000, $2100, $2200, $2300, $2400, $2500, $2600, $2700
    .dbyt $2800, $2900, $2A00, $2B00, $2C00, $2D00, $2E00, $2F00
    .dbyt $3000, $3100, $3200, $3300, $3400, $3500, $3600, $3700
    .dbyt $3800, $3900, $3A00, $3B00, $3C00, $3D00, $3E00, $3F00
    .dbyt $4000, $4100, $4200, $4300, $4400, $4500, $4600, $4700
    .dbyt $4800, $4900, $4A00, $4B00, $4C00, $4D00, $4E00, $4F00
    .dbyt $5000, $5100, $5200, $5300, $5400, $5500, $5600, $5700
    .dbyt $5800, $5900, $5A00, $5B00, $5C00, $5D00, $5E00, $5F00
    .dbyt $6100, $4180, $4280, $4380, $4480, $4580, $4680, $4780
    .dbyt $4880, $4980, $4A80, $4B80, $4C80, $4D80, $4E80, $4F80
    .dbyt $5080, $5180, $5280, $5380, $5480, $5580, $5680, $5780
    .dbyt $5880, $5980, $5A80, $7B00, $7C00, $7D00, $7E00, $7F00
    .dbyt $4108, $410C, $4310, $4502, $4E0A, $4F08, $5508, $4182
    .dbyt $4184, $4186, $4188, $418A, $418C, $4390, $4582, $4584
    .dbyt $4586, $4588, $4982, $4984, $4986, $4988, $4E8A, $4F82
    .dbyt $4F84, $4F86, $4F88, $4F8A, $5582, $5584, $5586, $5588
    .dbyt $A000, $A100, $A200, $A300, $A400, $A500, $A600, $5382
    .dbyt $A800, $A900, $AA00, $AB00, $AC00, $AD00, $4114, $4F0E
    .dbyt $B000, $B100, $B200, $B300, $B400, $B500, $B600, $B700
    .dbyt $B800, $B900, $BA00, $4192, $4F92, $BD00, $4194, $4F8E
    .dbyt $C000, $C100, $C200, $C300, $C400, $C500, $C600, $2206
    .dbyt $2208, $C900, $2000, $4104, $410A, $4F0A, $4F14, $4F94
    .dbyt $D000, $D100, $2202, $2204, $2702, $2704, $D600, $D700
    .dbyt $5988, $D900, $DA00, $DB00, $DC00, $DD00, $DE00, $DF00
    .dbyt $E000, $E100, $E200, $E300, $E400, $E500, $E600, $E700
    .dbyt $E800, $E900, $EA00, $EB00, $EC00, $ED00, $EE00, $EF00
    .dbyt $F000, $F100, $F200, $F300, $F400, $F500, $F600, $F700
    .dbyt $F800, $F900, $FA00, $FB00, $FC00, $FD00, $FE00, $FF00

;; Reads the clock chip's settings.
;; In: a1 = where to write them, <SETTINGS_BYTES>
;; Keeps: d0-d7, a0-a6
.proc ReadSettings
    movem.l d1-d2/d5/a1,-[a7]
    moveq #ClockWrite::SETTINGS | CLOCK_READ - $100,d1
    moveq #$0F,d5
    bsr ReadClockBytes
    moveq #ClockWrite::MORE_SETTINGS | CLOCK_READ - $100,d1
    moveq #3,d5
    bsr ReadClockBytes
    movem.l [a7]+,d1-d2/d5/a1
    rts
.endproc

;; Reads bytes from the clock chip.
;; In: d1 = the first command, d5 = how many bytes, less 1, a word, a1 = where to write them
;; Out: a1 = after them, d1 = after the last command, d2 = the last byte, d5 = -1, a word
;; Keeps: d0, d3-d4, d6-d7, a0, a2-a6
.proc ReadClockBytes
    jsr [SendToClock,pc]
    move.b d2,[a1]+
    addq.b #4,d1
    dbf d5,ReadClockBytes
    rts
.endproc

;; The settings that a computer without good ones gets, in the order of <SPValid> on.
DefaultSettings:
    .byte $A8, $00, $00, $00, $CC, $0A, $CC, $0A, $00, $00
    .byte $00, $00, $00, $02, $63, $00, $03, $88, $00, $4C

;; Reads the settings and the time from the clock chip, at the start: the InitUtil trap. Sets the settings to
;; <DefaultSettings> if they aren't good, and the rest of the 256 bytes to 0 if they weren't set up yet.
;; Out: d0 = <ERROR_SETTINGS_BAD>, or 0
;; Keeps: d3-d7, a2-a6
.proc InitUtilRoutine
    clr.w -[a7] ; the result
    bsr.w OpenClock
    moveq #CLOCK_TEST,d1
    clr.b d2
    jsr [SendToClock,pc]
    bsr.w CloseClock
    lea [SPValid].w,a1
    bsr ReadSettings
    bsr ReadClock
    moveq #0,d0
    cmpi.b #SETTINGS_GOOD,[a1]
    beq HasSettings
    move.w #ERROR_SETTINGS_BAD,[a7]
    moveq #SETTINGS_BYTES / 4 - 1,d1
    lea [DefaultSettings,pc],a0
    NextLong:
    move.l [a0]+,[a1]+
    dbf d1,NextLong
    bsr.w WriteSettings

    ; The 256 bytes, if the chip has them.
    HasSettings:
    btst #MORE_SETTINGS_BIT,[HardwareFlags].w
    beq Done
    lea [Scratch20].w,a0
    move.l #4 << 16 | MORE_SETTINGS_MARK_AT,d0
    Trap ReadMoreSettings
    move.l #MORE_SETTINGS_MARK,d1
    cmp.l [a0],d1
    beq Done
    move.w #ERROR_SETTINGS_BAD,[a7]
    move.l d1,[a0]
    move.l #4 << 16 | MORE_SETTINGS_MARK_AT,d0
    Trap WriteMoreSettings
    moveq #MORE_SETTINGS_START,d1
    NextFour:
    moveq #4,d0
    swap d0
    move.w d1,d0
    clr.l [a0]
    Trap WriteMoreSettings
    addq.b #4,d1
    cmpi.b #MORE_SETTINGS_END,d1
    bne NextFour
    Done:
    move.w [a7]+,d0
    bne Return
    bset #SETTINGS_GOOD_BIT,[HardwareFlags].w
    Return:
    ext.l d0
    rts
.endproc

;; Reads the clock to <Time>. The chip has the time twice, in the eight commands from <ClockWrite::TIME> on, four for
;; each, and the two must be the same, as it may change in between. If they differ twice, <Time> is set to the first all
;; the same.
;; Out: d0 = <ERROR_CLOCK_READ>, or 0, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc ReadClock
    movem.l d1-d2/d4-d5/a2-a3,-[a7]
    moveq #2 - 1,d4 ; how often to try
    moveq #0,d0
    Try:
    moveq #ClockWrite::TIME + 7 * 4 | CLOCK_READ - $100,d1 ; the last byte, the highest
    moveq #8 - 1,d5
    lea [Scratch20].w,a2
    movea.l a2,a3
    NextByte:
    jsr [SendToClock,pc]
    move.b d2,[a2]+
    subq.b #4,d1
    dbf d5,NextByte
    cmpm.l [a3]+,[a3]+
    beq SetTime
    dbf d4,Try
    moveq #ERROR_CLOCK_READ,d0
    SetTime:
    move.l [Scratch20].w,[Time].w
    movem.l [a7]+,d1-d2/d4-d5/a2-a3
    tst.l d0
    rts
.endproc

;; Sets the clock to <Time>, and reads it back.
;; Out: d0 = <ERROR_CLOCK_WRITE>, <ERROR_CLOCK_READ> or 0
;; Keeps: d1-d7, a0-a6
.proc WriteClock
    movem.l d1-d5,-[a7]
    bsr OpenClock
    move.l [Time].w,d3
    moveq #2 - 1,d5 ; how often to try
    Try:
    move.l d3,d2
    moveq #ClockWrite::TIME,d1 ; the lowest byte first
    moveq #3,d4
    NextByte:
    jsr [SendToClock,pc]
    addq.b #4,d1
    lsr.l #8,d2
    dbf d4,NextByte
    bsr ReadClock
    bne Close
    cmp.l [Time].w,d3
    beq Close
    dbf d5,Try
    moveq #ERROR_CLOCK_WRITE,d0
    Close:
    bsr CloseClock
    movem.l [a7]+,d1-d5
    rts
.endproc

;; Keeps the clock chip from being written.
;; Out: d1 = <CLOCK_PROTECT>
;; Keeps: d0, d3-d7, a0-a6
CloseClock:
    moveq #CLOCK_PROTECT,d1
    moveq #CLOCK_CLOSED - $100,d2
    jmp [SendToClock,pc]

;; Lets the clock chip be written.
;; Out: d1 = <CLOCK_PROTECT>
;; Keeps: d0, d3-d7, a0-a6
OpenClock:
    moveq #CLOCK_PROTECT,d1
    moveq #CLOCK_OPEN,d2
    jmp [SendToClock,pc]

;; Writes the settings at <SPValid> to the clock chip.
;; Keeps: d0-d7, a0-a6
.proc WriteSettings
    movem.l d1-d3/a2,-[a7]
    bsr OpenClock
    lea [SPValid].w,a2
    move.b #ClockWrite::SETTINGS,d1
    moveq #$0F,d3
    bsr WriteClockBytes
    move.b #ClockWrite::MORE_SETTINGS,d1
    moveq #3,d3
    bsr WriteClockBytes
    bsr CloseClock
    movem.l [a7]+,d1-d3/a2
    rts
.endproc

;; Writes bytes to the clock chip.
;; In: d1 = the first command, d3 = how many bytes, less 1, a word, a2 = the bytes
;; Out: a2 = after them, d1 = after the last command, d3 = -1, a word
;; Keeps: d0, d4-d7, a0-a1, a3-a6
.proc WriteClockBytes
    move.b [a2]+,d2
    jsr [SendToClock,pc]
    addq.b #4,d1
    dbf d3,WriteClockBytes
    rts
.endproc

;; Runs <ClockCommand> through the trap table, with all registers but d2 kept, and the interrupts as they were after it.
;; In: d1 = the command, d2 = the data to write
;; Out: d2 = the data read
;; Keeps: d0-d1, d3-d7, a0-a6
.proc SendToClock
    move sr,-[a7]
    movem.l d1/d3-d6/a0-a1/a5-a6,-[a7]
    lea [Done,pc],a5
    movea.l [ClockCommandVector].w,a0
    jmp [a0]
    Done:
    movem.l [a7]+,d1/d3-d6/a0-a1/a5-a6
    move [a7]+,sr
    rts
.endproc

;; Takes apart what <ReadMoreSettings> and <ReadMoreSettings::WriteMoreSettings> are given.
;; In: d0 = the number of bytes in the high word and the first one's address in the low word, a0 = where they are
;; Out: a1 = a0, d3 = 3 bits of address, less 1, d4 = the address, a word, d5 = the number, less 1, a word
;; Keeps: d1-d2, d6-d7, a0, a2-a6
.proc SetUpMoreSettings
    movea.l a0,a1
    moveq #2,d3
    move.w d0,d4
    swap d0
    move.w d0,d5
    subq.w #1,d5
    rts
.endproc

;; Reads some of the clock chip's 256 bytes: the routine of trap $A051.
;; In: d0 = the number of bytes in the high word and the first one's address in the low word, a0 = where to write them
;; Out: d0 = <ERROR_SETTINGS_WRITE> for a chip that doesn't have them, or 0
;; Keeps: d1-d7, a0-a6
.proc ReadMoreSettings
    movem.l d1-d5/a1,-[a7]
    bsr SetUpMoreSettings
    moveq #MORE_SETTINGS_READ,d0
    bra Start

    ;; Writes some of the clock chip's 256 bytes: the routine of trap $A052.
    ;; In: d0 = the number of bytes in the high word and the first one's address in the low word, a0 = the bytes
    ;; Out: d0 = <ERROR_SETTINGS_WRITE> for a chip that doesn't have them, or 0
    ;; Keeps: d1-d7, a0-a6
    WriteMoreSettings:
    movem.l d1-d5/a1,-[a7]
    bsr SetUpMoreSettings
    jsr [OpenClock,pc]
    moveq #MORE_SETTINGS_WRITE,d0
    Start:
    btst #MORE_SETTINGS_BIT,[HardwareFlags].w
    beq NoChip

    ; Makes the command's two bytes: the address's first 3 bits go after the command's 5, and its other 5 a bit further
    ; on.
    NextBit:
    lsl.b #1,d4
    roxl.w #1,d0
    dbf d3,NextBit
    lsl.w #1,d0
    moveq #6,d3
    NextLowBit:
    lsl.b #1,d4
    roxl.w #1,d0
    dbf d3,NextLowBit
    NextByte:
    move.w d0,d1
    ror.w #8,d1
    move.b [a1],d2
    bsr SendToClock
    move.b d2,[a1]+

    ; The next address. The bit between the address's two parts, which the clock has no use for, is set for the carry to
    ; get across. Bit 14 is where the carry after the last address ends up; the command's own bits are put back.
    ori.b #$80,d0
    addq.w #4,d0
    andi.w #$BFFF,d0
    ori.w #MORE_SETTINGS_BITS,d0
    dbf d5,NextByte
    jsr [CloseClock,pc]
    moveq #0,d0
    Return:
    movem.l [a7]+,d1-d5/a1
    rts
    NoChip:
    moveq #ERROR_SETTINGS_WRITE,d0
    bra Return
.endproc

.if SE_ROM
;; Sends the clock chip a command, and its data or reads its answer. A command with $38 in its bits 3 to 6 is two
;; bytes long, for the newer chip's further memory. Leaves the interrupts of levels 1 to 3 held off.
;; In: d1 = the command, whose bit 7 says to read, d2 = the data to write, a5 = where to return to
;; Out: d2 = the data read
;; Keeps: d0, d7, a0, a2-a5, a7
.proc ClockCommand
    ori #INTERRUPTS_HELD,sr
    movea.l #ViaBase,a1
    move.b [a1],d3
    moveq #PortB::CLOCK_SHIFT_BIT,d4
    andi.b #~(1 << PortB::CLOCK_SHIFT_BIT | 1 << PortB::CLOCK_ENABLE_BIT),d3
    move.w d1,d6

    ; A two-byte command's low byte goes first.
    andi.w #CLOCK_LONG_MASK,d6
    cmpi.w #CLOCK_LONG,d6
    bne OneByte
    move.w d1,d6
    lea [FirstByteSent,pc],a6
    jmp [SendClockByte,pc]
    FirstByteSent:
    lsr.w #8,d1
    tst.b d6
    bra Direction
    OneByte:
    tst.b d1
    Direction:
    bmi Read
    lea [CommandSent,pc],a6
    jmp [SendClockByte,pc]
    CommandSent:
    move.w d2,d1
    lea [DataSent,pc],a6
    jmp [SendClockByte,pc]
    DataSent:
    bra Done
    Read:
    lea [ReadCommandSent,pc],a6
    jmp [SendClockByte,pc]
    ReadCommandSent:
    lea [Done,pc],a6
    jmp [ReceiveClockByte,pc]
    Done:
    bset #PortB::CLOCK_ENABLE_BIT,[a1]
    jmp [a5]
.endproc

;; Shifts a byte out to the clock chip, high bit first.
;; In: d1 = the byte, d3 = port B with the chip selected, d4 = <PortB::CLOCK_SHIFT_BIT>, a1 = <ViaBase>, a6 = where to
;; return to
;; Keeps: d0, d2, d4, d6, d7, a0-a7
.proc SendClockByte
    moveq #8 - 1,d5
    NextBit:
    ror.b #1,d3
    roxl.b #1,d1
    roxl.b #1,d3
    move.b d3,[a1]
    bset d4,[a1]
    dbf d5,NextBit
    jmp [a6]
.endproc

;; Shifts a byte in from the clock chip, high bit first.
;; In: d3 = port B with the chip selected, a1 = <ViaBase>, a6 = where to return to
;; Out: d2 = the byte
;; Keeps: d0, d3, d6, d7, a0-a7
.proc ReceiveClockByte
    moveq #8 - 1,d5
    bclr #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a1]
    move.b d3,d4
    bset #PortB::CLOCK_SHIFT_BIT,d4
    NextBit:
    move.b d3,[a1]
    move.b d4,[a1]
    move.b [a1],d1
    lsr.b #1,d1
    roxl.b #1,d2
    dbf d5,NextBit
    bset #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a1]
    jmp [a6]
.endproc
.endif

;; Moves the start of the application's heap zone, and makes the zone anew: the SetAppBase trap. The system's zone gets
;; the memory before it.
;; In: a0 = the start. If it isn't above where the application's zone starts, that stays.
;; Keeps: d3-d7, a2-a6
.proc SetAppBaseRoutine
    movem.l d3/a2-a6,-[a7]
    movea.l [SysZone].w,a6
    .if SE_ROM
    move.l a0,d0
    addq.l #3,d0
    andi.w #$FFFC,d0
    movea.l d0,a0
    .endif
    suba.w #HEAP_END_BYTES,a0
    cmpa.l [a6],a0
    bls MakeZone
    jsr [MoveZoneEnd,pc]
    MakeZone:
    bsr MakeApplicationZone
    movem.l [a7]+,d3/a2-a6
    rts
.endproc

;; Makes the application's heap zone, empty, after the system's. It has <APPLICATION_HEAP_BYTES>, if there is room, and
;; grows as it is used.
;; Out: d0 = 0
;; Keeps: a2-a6
.proc MakeApplicationZone
    move.l a6,-[a7]
    Trap RsrcZoneInit
    clr.l [ApplZone].w
    jsr [FindHeapLimit,pc]

    ; It may grow up to where the stack has its room.
    move.l d2,[ApplLimit].w
    move.l d2,[HeapCeiling].w
    movea.l [SysZone].w,a6
    movea.l [a6],a0 ; <Zone::END>
    lea [HEAP_END_BYTES,a0],a0
    movea.l a0,a1
    adda.w #APPLICATION_HEAP_BYTES,a1
    cmpa.l d1,a1
    bcs HasEnd
    movea.l d1,a1
    HasEnd:
    clr.l -[a7] ; <ZoneRequest::GROW>
    move.w #APPLICATION_MASTER_POINTERS,-[a7] ; <ZoneRequest::MASTER_POINTERS>
    move.l a1,-[a7] ; <ZoneRequest::END>
    move.l a0,-[a7] ; <ZoneRequest::START>
    move.l a0,[ApplZone].w
    movea.l a7,a0
    Trap InitZone
    adda.w #ZONE_REQUEST_BYTES,a7
    movea.l [TheZone].w,a6
    move.l [a6],[HeapEnd].w
    moveq #0,d0
    move.w d0,[MemErr].w
    movea.l [a7]+,a6
    rts
.endproc
