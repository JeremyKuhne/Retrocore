; retrocore: style=strict
;; Macintosh 64K ROM: the Operating System's utilities ($404D4C-$405099)
;;
;; The clock chip has the date and time, as the seconds since the start of 1904, and 20 bytes of settings, the parameter
;; RAM, which a battery keeps. The ROM keeps a copy of both, at <Time> and <SPValid>. The chip takes a byte at a time,
;; by <ClockCommand>.
;;
;; The rest compares strings and waits. *Inside Macintosh*, Volume II (INSIDEMAC2), describes the calls.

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

;; The command of the clock chip that tests it: a byte to write that has no effect.
CLOCK_TEST = $31

;; The command of the clock chip that sets whether it can be written.
CLOCK_PROTECT = $35

;; What <CLOCK_PROTECT> has to let the clock chip be written.
CLOCK_OPEN = $55

;; What <CLOCK_PROTECT> has to keep it from being written.
CLOCK_CLOSED = $D5

;; The result when two readings of the clock differ, twice.
;; Also: clkRdErr (INSIDEMAC3)
ERROR_CLOCK_READ = -85

;; The result when the time written doesn't read back.
;; Also: clkWrErr (INSIDEMAC3)
ERROR_CLOCK_WRITE = -86

;; The result when the settings written don't read back.
;; Also: prWrErr (INSIDEMAC3)
ERROR_SETTINGS_WRITE = -87

;; The result when the settings weren't good at the start and are now what <DefaultSettings> has.
;; Also: prInitErr (INSIDEMAC2)
ERROR_SETTINGS_BAD = -88

;; The first character that <WithoutMarks> has.
FIRST_MARKED = $80

;; The last one, with a mark, that <WithoutMarks> has. Every one after it stays as it is.
LAST_MARKED = $CD

;; The last character that <UpperCase> has.
LAST_IN_UPPER_CASE = $9F

;; Mends the entries of the drivers whose <DeviceEntry::DRIVER> is a handle after the application's heap was emptied:
;; the RDrvrInstall trap, which only the system uses. A driver in that heap has gone, so its entry is cleared, but for
;; its number and <IN_HEAP_BIT>. The others lose their window, and their storage if it is in that heap.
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
    movea.l [a1],a1
    btst #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    beq Skip
    move.l [a1],d0
    beq Skip
    cmp.l [ApplZone].w,d0
    blt InSystemHeap
    moveq #DEVICE_ENTRY_BYTES - 1,d0
    movea.l a1,a0
    Clear:
    clr.b [a0]+
    dbf d0,Clear
    bset #IN_HEAP_BIT,[DeviceEntry::STATE,a1]
    move.w d4,[DeviceEntry::REFERENCE,a1]
    Skip:
    subq.w #1,d4
    subq.w #1,d3
    bne Next
    movem.l [a7]+,d0-d4/a0-a3
    rts

    ; The windows have gone, and so has a driver's memory in the application's heap.
    InSystemHeap:
    clr.l [DeviceEntry::WINDOW,a1]
    move.l [DeviceEntry::STORAGE,a1],d0
    cmp.l [ApplZone].w,d0
    blt Skip
    clr.l [DeviceEntry::STORAGE,a1]
    bra Skip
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

;; Changes the settings, and writes them to the clock chip and reads them back: the WriteParam trap.
;; In: d0 = which of the <SETTINGS_BYTES> to change, a bit each, from bit 0 for the first, a0 = a record of
;;   all of them. Those taken go one after the other to <SPValid> on, so that only a mask of all puts each in its place
;; Out: d0 = <ERROR_SETTINGS_WRITE> if what reads back differs, or 0, a word
;; Keeps: d1, d3-d7, a2-a6
.proc WriteParam
    lea [SPValid].w,a1
    exg a0,a1
    bsr CopyMarkedBytes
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
;; Keeps: d1, d3-d7, a2-a6
.proc CmpStringRoutine
    move.l d3,-[a7]
    move.w d0,d2
    swap d0
    cmp.w d0,d2
    bne Differ
    moveq #0,d2
    bra Loop
    Next:
    move.b [a1]+,d2
    bsr FoldCharacter
    move.b d2,d3
    move.b [a0]+,d2
    bsr FoldCharacter
    cmp.b d2,d3
    bne Differ
    Loop:
    dbf d0,Next
    moveq #0,d0
    bra Return
    Differ:
    moveq #1,d0
    Return:
    move.l [a7]+,d3
    rts
.endproc

;; Changes a character for a comparison.
;; In: d2 = the character, a word, d1 = the trap word, with <IGNORE_MARKS> to take off its mark and <MATCH_CASE> to
;;   leave its case
;; Out: d2 = the character
;; Keeps: d0-d1, d3-d7, a0-a6
.proc FoldCharacter
    btst #9,d1 ; <IGNORE_MARKS>
    beq Case
    cmpi.b #FIRST_MARKED,d2
    bcs Case
    cmpi.b #LAST_MARKED,d2
    bhi Case
    move.b [WithoutMarks - FIRST_MARKED,pc,d2.w],d2
    Case:
    btst #10,d1 ; <MATCH_CASE>
    bne Return
    cmpi.b #'a',d2
    bcs Return
    cmpi.b #LAST_IN_UPPER_CASE,d2
    bhi Ligatures
    move.b [UpperCase - 'a',pc,d2.w],d2
    bra Return

    ; The small ligature of a and e, the small o with a stroke, and the small ligature of o and e.
    Ligatures:
    cmpi.b #$BE,d2
    bcs Return
    cmpi.b #$BF,d2
    bhi CheckLast
    subi.b #$10,d2
    bra Return
    CheckLast:
    cmpi.b #$CF,d2
    bne Return
    subq.b #1,d2
    Return:
    rts
.endproc

;; Changes a string's letters to capitals: the UprString trap.
;; In: a0 = the string, d0 = its length, a word, d1 = the trap word, with <MATCH_CASE> to leave the case and
;;   <IGNORE_MARKS> to take off marks
;; Out: a0 = after the string, d0 = 0
;; Keeps: d3-d7, a1-a6
.proc UprString
    moveq #0,d2
    bra Loop
    Next:
    move.b [a0],d2
    bsr FoldCharacter
    move.b d2,[a0]+
    Loop:
    dbf d0,Next
    moveq #0,d0
    rts
.endproc

;; Each character from <FIRST_MARKED> to <LAST_MARKED> without its accent or other mark.
WithoutMarks:
    .byte $41, $41, $43, $45, $4E, $4F, $55, $61, $61, $61
    .byte $61, $61, $61, $63, $65, $65, $65, $65, $69, $69
    .byte $69, $69, $6E, $6F, $6F, $6F, $6F, $6F, $75, $75
    .byte $75, $75, $A0, $A1, $A2, $A3, $A4, $A5, $A6, $A7
    .byte $A8, $A9, $AA, $AB, $AC, $AD, $AE, $4F, $B0, $B1
    .byte $B2, $B3, $B4, $B5, $B6, $B7, $B8, $B9, $BA, $61
    .byte $6F, $BD, $BE, $6F, $C0, $C1, $C2, $C3, $C4, $C5
    .byte $C6, $C7, $C8, $C9, $CA, $41, $41, $4F

;; Each character's capital, from the letter a to <LAST_IN_UPPER_CASE>. A letter with a mark has the capital
;; with that mark if the first Macintoshes' character set has one, and otherwise stays as it is.
UpperCase:
    .byte $41, $42, $43, $44, $45, $46, $47, $48, $49, $4A
    .byte $4B, $4C, $4D, $4E, $4F, $50, $51, $52, $53, $54
    .byte $55, $56, $57, $58, $59, $5A, $7B, $7C, $7D, $7E
    .byte $7F, $80, $81, $82, $83, $84, $85, $86, $87, $CB
    .byte $89, $80, $CC, $81, $82, $83, $8F, $90, $91, $92
    .byte $93, $94, $95, $84, $97, $98, $99, $85, $CD, $9C
    .byte $9D, $9E, $86, $00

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
    bsr.w ClockCommand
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
;; <DefaultSettings> if they aren't good.
;; Out: d0 = <ERROR_SETTINGS_BAD>, or 0
;; Keeps: d3-d7, a2-a6
.proc InitUtilRoutine
    moveq #0,d0
    bsr.w OpenClock
    moveq #CLOCK_TEST,d1
    clr.b d2
    bsr.w ClockCommand
    bsr.w CloseClock
    lea [SPValid].w,a1
    bsr ReadSettings
    bsr ReadClock
    moveq #0,d0
    cmpi.b #SETTINGS_GOOD,[a1]
    beq Return
    moveq #ERROR_SETTINGS_BAD,d0
    moveq #SETTINGS_BYTES / 4 - 1,d1
    lea [DefaultSettings,pc],a0
    NextLong:
    move.l [a0]+,[a1]+
    dbf d1,NextLong
    bsr WriteSettings
    Return:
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
    bsr.w ClockCommand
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
    tst.w d0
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
    bsr ClockCommand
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
    bra ClockCommand

;; Lets the clock chip be written.
;; Out: d1 = <CLOCK_PROTECT>
;; Keeps: d0, d3-d7, a0-a6
OpenClock:
    moveq #CLOCK_PROTECT,d1
    moveq #CLOCK_OPEN,d2
    bra ClockCommand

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
    bsr ClockCommand
    addq.b #4,d1
    dbf d3,WriteClockBytes
    rts
.endproc

;; Gives the clock chip a command: to write a byte, or to read one. The interrupts of level 1 are held meanwhile,
;; and but for the 128K's ROM the serial chip's too.
;; In: d1 = the command, a byte with <CLOCK_READ> to read, d2 = the byte to write
;; Out: d2 = the byte read
;; Keeps: d0-d1, d3-d7, a0-a6
.proc ClockCommand
    move sr,-[a7]
    movem.l d1/d3-d5/a1,-[a7]
    movea.l #ViaBase,a1
    ; The 128K's ROM lets the serial chip interrupt it.
    .if MODEL = 128
    ori #LEVEL_1_HELD,sr
    .else
    ori #INTERRUPTS_HELD,sr
    .endif
    move.b [a1],d3
    moveq #PortB::CLOCK_SHIFT_BIT,d4
    andi.b #$F9,d3 ; the chip selected, and the shift line 0
    tst.b d1
    bmi Read
    bsr SendClockByte
    move.w d2,d1
    bsr SendClockByte
    bra Done
    Read:
    bsr SendClockByte
    bsr ReceiveClockByte
    Done:
    bset #PortB::CLOCK_ENABLE_BIT,[a1]
    movem.l [a7]+,d1/d3-d5/a1
    rte
.endproc

;; Shifts a byte out to the clock chip, high bit first.
;; In: d1 = the byte, d3 = port B with the chip selected, d4 = <PortB::CLOCK_SHIFT_BIT>, a1 = <ViaBase>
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
    rts
.endproc

;; Shifts a byte in from the clock chip, high bit first.
;; In: d3 = port B with the chip selected, a1 = <ViaBase>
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
    rts
.endproc
