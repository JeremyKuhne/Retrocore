; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE PLACE OF A DOT, AND THE COLORS
;;
;; A calculation for the pointer, and the colors of the color picture, of which 13 change all the time. BootRom.asm
;; describes the program as a whole.

;; Finds the word of the screen that has a dot, as a distance from the screen's start.
;; In: D0 = the column; D1 = the line
;; Out: D0 = the column in the word; D1 = the distance
;; Keeps: D2, D3
.proc FindDot
    movem.w d2-d3,-[a7]
    mulu [LineBytes],d1
    move.w d0,d2
    and.w #WORD_DOTS - 1,d0
    and.w #$10000 - WORD_DOTS,d2
    move.w [Planes],d3
    move.b [PlaneShifts,pc,d3.w],d3
    lsr.w d3,d2
    add.w d2,d1
    movem.w [a7]+,d2-d3
    rts
.endproc

;; How far to shift a column for the bytes to its word, by the planes from 0 to 4: 0 where no screen has that many. The
;; last byte is not used.
PlaneShifts:
    .byte 0, $03, $02, 0, $01, 0

;; Sets the color picture's colors: three that stay, the one behind the signs, and then 12 of the <RainbowColors>.
.proc SetColors
    move.w #3 - 1,d0
    movea.l #Palette & BUS_LINES,a0
    movea.l #FixedColors,a2
    NextFixed:
    move.w [a2]+,[a0]+
    dbf d0,NextFixed
    move.w [BackgroundColors],[a0]+
    move.w #RAINBOW_COLORS - 1,d0
    movea.l #RainbowColors,a1
    NextRainbow:
    move.w [a1]+,[a0]+
    dbf d0,NextRainbow
    movea.l #ColorCountdown,a0
    move.w #COLOR_TICKS,[a0]+
    clr.w [a0]+
    clr.w [a0]+
    rts
.endproc

;; Changes the color picture's colors every <COLOR_TICKS> vertical blankings: the colors of the signs move on by one
;; sign, and the color behind them goes from one of the <BackgroundColors> to the next.
.proc CycleColors
    subq.w #1,[ColorCountdown]
    bne Done
    move.w #COLOR_TICKS,[ColorCountdown]
    movea.l #RainbowColors,a0
    move.w [RainbowPlace],d0
    subq.w #2,d0
    bpl HasPlace
    move.w #COLOR_CHANGES * 2 - 2,d0
    HasPlace:
    move.w d0,[RainbowPlace]
    movea.l #Palette & BUS_LINES,a1
    move.w #2 * RAINBOW_COLORS - 2,d1
    NextColor:
    move.w d0,d2
    add.w d1,d2
    move.w [0,a0,d2.w],[4 * 2,a1,d1.w]
    subq.w #2,d1
    bpl NextColor

    ; Color 3.
    movea.l #BackgroundColors,a0
    move.w [BackgroundPlace],d0
    addq.w #2,d0
    cmpi.w #COLOR_CHANGES * 2,d0
    bne HasBackground
    moveq #2,d0
    HasBackground:
    move.w d0,[BackgroundPlace]
    move.w [0,a0,d0.w],[3 * 2,a1]
    Done:
    rts
.endproc

;; Colors 0 to 2: gray, black and white.
FixedColors:
    .dbyt $0444, 0, $0777

;; Color 3, behind the signs, for each of <COLOR_CHANGES>.
BackgroundColors:
    .dbyt $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077
    .dbyt $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077, $0077
    .dbyt $0076, $0075, $0074, $0073, $0072, $0071, $0070, $0070, $0070, $0070, $0070, $0070
    .dbyt $0070, $0070, $0070, $0070, $0070, $0070, $0070, $0070, $0070, $0070, $0070, $0070
    .dbyt $0070, $0070, $0070, $0070, $0070, $0070, $0170, $0270, $0370, $0470, $0570, $0670
    .dbyt $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770
    .dbyt $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770, $0770
    .dbyt $0770, $0760, $0750, $0740, $0730, $0720, $0710, $0700, $0700, $0700, $0700, $0700
    .dbyt $0700, $0700, $0700, $0700, $0700, $0700, $0700, $0700, $0700, $0700, $0700, $0700
    .dbyt $0700, $0700, $0700, $0700, $0700, $0700, $0701, $0702, $0703, $0704, $0705, $0706
    .dbyt $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707
    .dbyt $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707, $0707
    .dbyt $0607, $0507, $0407, $0307, $0207, $0107, $0007, $0007, $0007, $0007, $0007, $0007
    .dbyt $0007, $0007, $0007, $0007, $0007, $0007, $0007, $0007, $0007, $0007, $0007, $0007
    .dbyt $0007, $0007, $0007, $0007, $0007, $0007, $0017, $0027, $0037, $0047, $0057, $0067

;; The colors of the signs, colors 4 to 15, which are twelve in a row from here. The place of the first moves back by
;; one with each change, and the last twelve are the first again.
RainbowColors:
    .dbyt $0011, $0022, $0033, $0044, $0055, $0066, $0077, $0066, $0055, $0044, $0033, $0022
    .dbyt $0011, $0002, $0003, $0004, $0005, $0006, $0007, $0006, $0005, $0004, $0003, $0002
    .dbyt $0001, $0002, $0003, $0004, $0005, $0006, $0007, $0006, $0005, $0004, $0003, $0002
    .dbyt $0101, $0202, $0303, $0404, $0505, $0606, $0707, $0606, $0505, $0404, $0303, $0202
    .dbyt $0101, $0202, $0303, $0404, $0505, $0606, $0707, $0606, $0505, $0404, $0303, $0202
    .dbyt $0101, $0202, $0303, $0404, $0505, $0606, $0707, $0606, $0505, $0404, $0303, $0202
    .dbyt $0101, $0200, $0300, $0400, $0500, $0600, $0700, $0600, $0500, $0400, $0300, $0200
    .dbyt $0100, $0200, $0300, $0400, $0500, $0600, $0700, $0600, $0500, $0400, $0300, $0200
    .dbyt $0110, $0220, $0330, $0440, $0550, $0660, $0770, $0660, $0550, $0440, $0330, $0220
    .dbyt $0110, $0220, $0330, $0440, $0550, $0660, $0770, $0660, $0550, $0440, $0330, $0220
    .dbyt $0110, $0220, $0330, $0440, $0550, $0660, $0770, $0660, $0550, $0440, $0330, $0220
    .dbyt $0110, $0020, $0030, $0040, $0050, $0060, $0070, $0060, $0050, $0040, $0030, $0020
    .dbyt $0010, $0020, $0030, $0040, $0050, $0060, $0070, $0060, $0050, $0040, $0030, $0020
    .dbyt $0011, $0022, $0033, $0044, $0055, $0066, $0077, $0066, $0055, $0044, $0033, $0022
    .dbyt $0011, $0022, $0033, $0044, $0055, $0066, $0077, $0066, $0055, $0044, $0033, $0022
    .dbyt $0011, $0022, $0033, $0044, $0055, $0066, $0077, $0066, $0055, $0044, $0033, $0022

;; The ROM's end is not used.
FreeSpace:
    .res 820
