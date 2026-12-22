; UMGR of SOS 1.0, the utility manager: the utility calls SET_FENCE, GET_FENCE, SET_TIME, GET_TIME, JOYSTICK and
; COLD_START, and DATETIME, which gives the block file manager the date and time for the files it creates and changes.
;
; Unlike later releases' (UMgr.asm), it has no time without a clock chip and saves none, SET_TIME believes the weekday
; it is given, and a joystick's readings are smoothed. JOY_INIT, which SOS runs as it starts, measures the analog
; hardware.
;
; Names follow Apple's SOS 1.3 listing for what both have; the rest are our own.

ZZORG:

; ---------------------------------------------------------------------------------------------------------------------
; Parameters, constants and registers
; ---------------------------------------------------------------------------------------------------------------------

U_TPARMX = $C0                      ;; where SCMGR put the utility call's parameters
U_REQCODE = U_TPARMX                ;; the request number, 0-5 for $60-$65
PRIORITY = U_TPARMX+1               ;; SET_FENCE's new fence, or GET_FENCE's pointer for the result
J_MODE = U_TPARMX+1                 ;; JOYSTICK's mode: which joystick port, and which axes to read
J_VALUE = U_TPARMX+2                ;; JOYSTICK's pointer for the result (four bytes)
TIME = U_TPARMX+1                   ;; SET_TIME's and GET_TIME's pointer to the 18-character time
MEMORY = U_TPARMX+1                 ;; COLDSTRT's pointer as it blanks memory (two bytes)
Z_REG = $FFD0                       ;; the zero-page register, which also selects the clock chip's register
E_REG = $FFDF                       ;; the environment register
B_REG = $FFEF                       ;; the bank register

; ---------------------------------------------------------------------------------------------------------------------
; The utility manager
; ---------------------------------------------------------------------------------------------------------------------

    .byte $00                       ; between the modules of SOS 1.0

;; Carries out a utility call ($60-$65), through <USWTBL>, with the I/O space switched in.
;; In: U_REQCODE = the request number, with the call's parameters after it
;; Out: SERR = 0 or the error code, carry = set for an error
;; Errors: BADSCNUM, BADJMODE, XNORESRC (returned through <SYSERR>)
;; See: <SCMGR>, <USWTBL>
UMGR:
    lda E_REG                       ; I/O space on
    ora #$40
    sta E_REG
    lda U_REQCODE
    cmp #USWCNT
    bcs UMGRERR
    asl a
    tax
    lda USWTBL+1,x                  ; enter the call's routine by RTS
    pha
    lda USWTBL,x
    pha
    rts
UMGRERR:
    lda #<BADSCNUM
    jsr SYSERR

;; The utility calls' routines, by request number, each address less one for the RTS that enters it.
;; See: <UMGR>
USWTBL:
    .word SET_FENCE-1               ; $60
    .word GET_FENCE-1               ; $61
    .word SET_TIME-1                ; $62
    .word GET_TIME-1                ; $63
    .word JOYSTICK-1                ; $64
    .word COLDSTRT-1                ; $65

;; The number of utility calls in <USWTBL>.
USWCNT = (* - USWTBL)/2

;; SET_FENCE: sets the event fence; events of this priority or lower wait until it is lowered.
;; In: PRIORITY = the new fence
;; Out: CEVPRI = the fence
;; See: <GET_FENCE>, <DISPATCH>
SET_FENCE:
    lda PRIORITY
    sta CEVPRI
    rts

;; GET_FENCE: returns the event fence in the caller's parameter list.
;; In: PRIORITY = SCMGR's pointer to the result
;; See: <SET_FENCE>
GET_FENCE:
    lda CEVPRI
    ldy #$00
    sta (PRIORITY),y
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The clock
;
; The time a program sees is 18 ASCII digits, "YYYYMMDDWHHMMSSmmm": year, month, day, weekday (1 for Sunday), hour,
; minute, second and millisecond. The clock chip, when there is one, counts from milliseconds to months, its registers
; selected by the zero-page register while CLOCK is read or written. It has no year; SOS keeps the year's two digits
; in spare bits of its day and month latches, and the century is always taken as 19.
; ---------------------------------------------------------------------------------------------------------------------

;; The time in the clock chip's order: ten BCD bytes.
;;
;; 0: thousandths of a second (high nibble), 1: tenths and hundredths, 2: seconds, 3: minutes, 4: hours, 5: the
;; weekday, 6: the day, 7: the month, 8: the year's two digits, 9: the century. Later releases keep the time here for
;; an Apple III with no clock; this one only uses it as work space. The initial contents, and those of the six bytes
;; after it, which nothing uses, are whatever was in memory when Apple built SOS.KERNEL.
;; See: <SET_TIME>, <GET_TIME>
PCLOCK:
    .byte $85, $80, $FF, $89, $A0, $A0, $A0, $A0, $A0, $AA
    .byte $F0, $A5, $A0, $A0, $A0, $A0

;; GET_TIME's count of tries left at reading the clock. The initial value is whatever was in memory when Apple built
;; SOS.KERNEL.
RETRY:
    .res 1, $89

CLOCK = $C070                       ;; the clock chip's data; the zero-page register selects the chip's register
CSEC = $02                          ;; the clock's seconds counter
CMIN = $03                          ;; the clock's minutes counter
CDAY = $06                          ;; the clock's days counter
CMON = $07                          ;; the clock's months counter, the last counter
LDAY = $0E                          ;; the clock's day latch; the month latch follows. They hold the year.
CRESET = $12                        ;; the clock's register that resets the counters
STATUS = $14                        ;; the clock's status: non-zero after a rollover, and with no clock

;; SET_TIME: sets the clock from an 18-digit time.
;;
;; The time is taken to be valid, its weekday too; the century and the milliseconds are ignored. Nothing checks that
;; there is a clock.
;; In: TIME = the time ("YYYYMMDDWHHMMSSmmm")
;; Uses: A, X, Y, PCLOCK
;; See: <GET_TIME>, <PCLOCK>
SET_TIME:
    ldy #$0E                        ; from the seconds back
    ldx #CSEC-1
STIM010:
    inx
    lda (TIME),y                    ; two ASCII digits into each BCD byte
STIM011:
    and #$0F
    sta PCLOCK,x
    dey
    cpy #$07                        ; the weekday is a single digit
    beq STIM010
    lda (TIME),y
    asl a
    asl a
    asl a
    asl a
    ora PCLOCK,x
    sta PCLOCK,x
    dey
    bpl STIM010
    lda Z_REG
    pha
    php
    sei
    ldx #CRESET
    stx Z_REG
    lda #$FF                        ; reset every counter
    sta CLOCK
    ldx #CSEC-1
STIM030:
    inx                             ; set the counters
    stx Z_REG
    lda PCLOCK,x
    sta CLOCK
    cpx #CMON
    bcc STIM030
    plp
    ldx #LDAY                       ; the year, in the day and month latches
    stx Z_REG
    lda PCLOCK+8
    ora #$CC
    sta CLOCK
    inc Z_REG
    lda PCLOCK+8
    lsr a
    lsr a
    ora #$CC
    sta CLOCK
STIM050:
    pla
    sta Z_REG
    rts

;; GET_TIME: returns the time as 18 digits, from the clock, or all zeros if there is no clock or it can't be read in 16
;; tries.
;;
;; The century is always 19.
;; In: TIME = SCMGR's pointer to the result
;; Uses: A, X, Y, PCLOCK, RETRY
;; See: <SET_TIME>, <PCLOCK>
GET_TIME:
    lda Z_REG
    pha
    lda #$10
    sta RETRY
    bne GTIM020
GTIM010:
    plp                             ; a rollover: try again
    dec RETRY
    bne GTIM020
    pla
    sta Z_REG
    ldy #$11                        ; give up: the time is all zeros
    lda #$30
GTIM015:
    sta (TIME),y
    dey
    bpl GTIM015
    rts
GTIM020:
    php
    sei
    ldy #STATUS
    ldx #CMON
GTIM025:
    stx Z_REG                       ; read the counters, months first
    lda CLOCK
    sta PCLOCK,x
    sty Z_REG
    lda CLOCK
    bne GTIM010
    dex
    bpl GTIM025
GTIM030:
    plp
    ldx #LDAY+1                     ; the year, from the month and day latches
    stx Z_REG
    lda CLOCK
    sec
    rol a
    rol a
    dec Z_REG
    and CLOCK
    sta PCLOCK+8
    lda #$19                        ; the century
    sta PCLOCK+9
    pla
    sta Z_REG
    ldy #$11
    ldx #$00
    beq GTIM060
GTIM070:
    lda PCLOCK,x
    and #$0F
    ora #$30
    sta (TIME),y
    dey
    cpy #$07                        ; the weekday is a single digit
    bne GTIM060
    inx
    bne GTIM070
GTIM060:
    lda PCLOCK,x                    ; each BCD byte into two ASCII digits, from the end
    lsr a
    lsr a
    lsr a
    lsr a
    ora #$30
    sta (TIME),y
    inx
    dey
    bpl GTIM070
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The block file manager's date and time
; ---------------------------------------------------------------------------------------------------------------------

;; The caller's zero-page offset for <DATETIME>'s stamp.
OFFSET:
    .byte $00

;; <DATETIME>'s tries left at reading the clock.
ERRCNT:
    .byte $00

;; <DATETIME>'s copy of the clock's day, in BCD.
DAY:
    .byte $00

;; <DATETIME>'s copy of the clock's month, in BCD, then shifted into place for the stamp.
MON:
    .byte $00

;; <DATETIME>'s year, in binary.
YEAR:
    .byte $00

;; <DATETIME>'s copy of the clock's minutes, in BCD.
MIN:
    .byte $00

;; <DATETIME>'s copy of the clock's hours, in BCD.
HOUR:
    .byte $00

;; Writes the date and time stamp the block file manager keeps for a file, from the clock.
;;
;; The stamp is four bytes in zero page: the day in bits 0-4 and the month's low 3 bits in bits 5-7; the month's top
;; bit in bit 0 and the year (0-99) in bits 1-7; the minute; the hour. When there is no clock, or it can't be read in
;; 8 tries, the stamp is four zeros.
;; In: X = the stamp's zero-page address
;; Out: carry = set when there is no time
;; Uses: A, X, Y, OFFSET, ERRCNT, DAY, MON, YEAR, MIN, HOUR
;; See: <BCDBIN>
DATETIME:
    stx OFFSET
    lda E_REG
    pha
    ora #$40                        ; I/O space on
    sta E_REG
    lda Z_REG
    pha
    lda #$08
    sta ERRCNT
    ldx #CDAY
    ldy #STATUS
    php
    sei
DT010:
    lda #CMIN
    sta Z_REG
    lda CLOCK
    sta MIN
    inc Z_REG
    lda CLOCK
    sta HOUR
    sty Z_REG
    lda CLOCK
    bne DT020
    stx Z_REG
    lda CLOCK
    sta DAY
    inc Z_REG
    lda CLOCK
    sta MON
    sty Z_REG
    lda CLOCK                       ; and still no rollover?
    beq DT050
DT020:
    dec ERRCNT
    bne DT010
    plp
    pla
    sta Z_REG
    pla
    sta E_REG
    lda #$00                        ; no time: four zeros
    ldx OFFSET
    ldy #$04
DT040:
    sta $00,x
    inx
    dey
    bne DT040
    sec
    rts
DT050:
    plp
    lda #LDAY+1                     ; the year, from the month and day latches
    sta Z_REG
    lda CLOCK
    sec
    rol a
    rol a
    dec Z_REG
    and CLOCK
    jsr BCDBIN
    sta YEAR
    pla
    sta Z_REG
    pla
    sta E_REG
    lda MON
    jsr BCDBIN
    asl a
    asl a
    asl a
    asl a
    asl a
    sta MON
    rol YEAR                        ; the month's top bit under the year
    lda DAY
    jsr BCDBIN
    ora MON
    ldx OFFSET
    sta $00,x
    lda YEAR
    sta $01,x
    lda MIN
    jsr BCDBIN
    sta $02,x                       ; the minute
    lda HOUR
    jsr BCDBIN
    sta $03,x                       ; the hour
    clc
    rts

;; Converts a two-digit BCD byte to binary.
;; In: A = the BCD byte
;; Out: A = its value
;; Uses: Y
;; Keeps: X
;; See: <TENS>
BCDBIN:
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    tay
    pla
    and #$0F
    clc
    adc TENS,y
    rts

;; The value of each tens digit, for <BCDBIN>.
TENS:
    .byte 00, 10, 20, 30, 40, 50, 60, 70, 80, 90

; ---------------------------------------------------------------------------------------------------------------------
; The joysticks
; ---------------------------------------------------------------------------------------------------------------------

;; The analog input to read, less one: 0 and 1 for port B's X and Y axes, 2 and 3 for port A's.
;;
;; The initial contents of this and the next three are whatever was in memory when Apple built SOS.KERNEL.
AD_INPUT:
    .res 1, $A0

;; A reading: the timer's count from <AD_READ>, two bytes, or the reading from <AD_VALUE> in the first.
AD_VAL:
    .byte $A0, $A0

;; The timer's start for a reading, which offsets it into range; <JOY_INIT> sets it.
AD_OFFSET:
    .byte $85, $9C

;; The last reading of each of the four axes, for smoothing the next.
AD_LAST:
    .byte $FC, $98, $AC, $9C

;; The resources the joystick needs, in <ALLOCSIR>'s form: ENSIO ($0C), ENSEL ($0D) and the D VIA's timer 2 ($0E),
;; none with an interrupt handler. ALLOCSIR writes the ID bytes into it.
JOYSIRTBL:
    .byte $0C, 0, 0, 0, 0
    .byte $0D, 0, 0, 0, 0
    .byte $0E, 0, 0, 0, 0

;; The size of <JOYSIRTBL>.
JOYSIRSIZ = * - JOYSIRTBL

PA_SW0 = $C061                      ;; port A's switch 0; bit 7 set when pressed
PA_SW1 = $C063                      ;; port A's switch 1
PB_SW0 = $C062                      ;; port B's switch 0
PB_SW1 = $C060                      ;; port B's switch 1
AD_SEL0 = $C058                     ;; the input select switch for bit 0; reading clears it, reading +1 sets it
AD_SEL1 = $C05E                     ;; the input select switch for bit 1
AD_SEL2 = $C05A                     ;; the input select switch for bit 2
AD_CHRG = $C05C                     ;; reading it charges the analog ramp's capacitor
AD_STRT = $C05D                     ;; reading it starts the analog timeout
AD_FLAG = $C066                     ;; bit 7 set while the analog timeout runs
AD_REF = 7                          ;; the analog input <JOY_INIT> measures
ANALOG = $F4A8                      ;; the boot ROM's routine that times an analog input
ANLOG1 = $F4AB                      ;; ANALOG after it starts the timer, to go on after an interrupt
D_T2 = $FFD8                        ;; the D VIA's timer 2
D_ACR = $FFDB                       ;; the D VIA's auxiliary control register
ENSEL = $C0DC                       ;; the ENSEL switch, which reading turns off
ENSIO = $C0DE                       ;; the ENSIO switch, which reading sets for input

;; Measures the analog hardware as SOS starts, and sets the timer's start for joystick readings from it.
;;
;; It times input 7 with the timer started at 0; the start becomes $0418 plus half of that time. The loader calls
;; it where later releases' calls `CLK_INIT`.
;; Out: carry = set for an error
;; Errors: XNORESRC when the analog hardware is in use (returned through <SYSERR>)
;; Uses: A, X, Y, AD_OFFSET, AD_INPUT, AD_VAL
;; See: <AD_READ>, <JOYSTICK>
JOY_INIT:
    jsr AD_SETUP
    bcs JS_ERR
    lda #$00
    sta AD_OFFSET+1
    sta AD_OFFSET
    lda #AD_REF-1
    sta AD_INPUT
    jsr AD_READ
    sec                             ; the time is negative: divide it by 2
    ror AD_VAL+1
    ror AD_VAL
    sec                             ; $0418 less that
    lda #$18
    sbc AD_VAL
    sta AD_OFFSET
    lda #$04
    sbc AD_VAL+1
    sta AD_OFFSET+1
    jmp AD_CLNUP

;; JOYSTICK: reads a joystick's two switches and, as asked, its X and Y axes.
;;
;; The mode's bit 2 picks the port (set for port A, clear for port B), bit 0 asks for the X axis and bit 1 for the
;; Y axis. The result is four bytes: switch 0 and switch 1, each $FF when pressed and 0 when not, then the X and Y
;; axes (0-255), 0 for one not asked for. Port B's switches come in the opposite order to later releases'.
;; In: J_MODE = the mode (0-7), J_VALUE = SCMGR's pointer to the result
;; Out: carry = set for an error
;; Errors: BADJMODE, or XNORESRC when the analog hardware is in use (returned through <SYSERR>)
;; Uses: A, X, Y, AD_INPUT
;; See: <AD_VALUE>, <AD_SETUP>
JOYSTICK:
    lda J_MODE
    cmp #$08
    bcc JS010
    lda #<BADJMODE
JS_ERR:
    jsr SYSERR
JS010:
    jsr AD_SETUP
    bcs JS_ERR
    lda J_MODE
    lsr a
    and #$02                        ; the port's first input; carry = the X axis is wanted
    sta AD_INPUT
    lda #$00
    bcc JS020
    jsr AD_VALUE
    lda AD_VAL
JS020:
    ldy #$02
    sta (J_VALUE),y
    inc AD_INPUT
    lda J_MODE
    and #$02
    beq JS030
    jsr AD_VALUE
    lda AD_VAL
JS030:
    ldy #$03
    sta (J_VALUE),y
    ldy #$01
    lsr AD_INPUT
    beq JS040                       ; port B; otherwise carry is set
    ldx PA_SW0
    lda PA_SW1
    bcs JS050
JS040:
    ldx PB_SW1
    lda PB_SW0
JS050:
    asl a
    lda #$FF
    bcs JS060
    lda #$00
JS060:
    sta (J_VALUE),y
    txa
    dey
    bpl JS050

;; Puts RAM back at $C000 and $F000 and gives back the joystick's resources.
;; Uses: A, X, Y
;; See: <AD_SETUP>, <DEALCSIR>
AD_CLNUP:
    lda E_REG
    and #$BC
    sta E_REG
    lda #JOYSIRSIZ
    ldx #<JOYSIRTBL
    ldy #>JOYSIRTBL
    jmp DEALCSIR

;; Takes the resources the joystick needs and sets up for reading it: the I/O space and the boot ROM, and the D VIA's
;; timer 2 as a one-shot.
;; Out: carry = set when the resources are in use, A = XNORESRC then
;; Uses: A, X, Y, JOYSIRTBL
;; See: <JOYSIRTBL>, <AD_CLNUP>, <ALLOCSIR>
AD_SETUP:
    lda #JOYSIRSIZ
    ldx #<JOYSIRTBL
    ldy #>JOYSIRTBL
    jsr ALLOCSIR
    bcc ADS010
    lda #<XNORESRC
    rts
ADS010:
    lda E_REG
    ora #$43                        ; I/O space on, the boot ROM at $F000
    sta E_REG
    php
    sei
    lda D_ACR
    and #$DF                        ; timer 2 one-shot
    sta D_ACR
    plp
    bit ENSEL
    bit ENSIO
    rts

;; Reads a joystick axis as a number from 0 to 255, steadied by its last reading.
;;
;; The timer's count is divided by 8; a negative one is 0, and one past the range is 255. Then the change since the
;; axis's last reading decides: under 5 the last one stands, 5 or 6 moves it by one, and more gives the new reading.
;; For a new reading of 0 or 255 the last one still moves by one, so that they can be reached, unless the count is only
;; just past the end of the range.
;; In: AD_INPUT = the axis, 0-3
;; Out: AD_VAL = the reading, A = the same, carry = clear
;; Uses: X, Y, AD_LAST
;; See: <AD_READ>, <JOYSTICK>
AD_VALUE:
    jsr AD_READ
    lda AD_VAL+1
    bpl ADV010
    lda AD_VAL
    ora #$0F                        ; below 0: how far, to the nearest 16, by the low byte only
    sta AD_VAL+1
    lda #$00
    sta AD_VAL
    beq ADV040
ADV010:
    cmp #$08
    bcc ADV020
    lda AD_VAL
    and #$F0                        ; above 255: how far, by the low byte only
    sta AD_VAL+1
    lda #$FF
    sta AD_VAL
    bmi ADV040
ADV020:
    ldy #$02
ADV030:
    lsr a
    ror AD_VAL
    dey
    bpl ADV030
ADV040:
    ldx AD_INPUT
    lda AD_LAST,x
    cmp AD_VAL
    bcs ADV060
    sec                             ; higher than the last reading
    lda AD_VAL
    sbc AD_LAST,x
    cmp #$05
    bcs ADV050
    ldy AD_VAL
    iny                             ; under 5: the last reading, unless this is 255 (see above)
    bne ADV090
    ldy AD_VAL+1
    beq ADV090
ADV050:
    inc AD_LAST,x                   ; up one, but not from 255 to 0
    bne ADV080
    beq ADV070
ADV060:
    sbc AD_VAL
    beq ADV090                      ; lower than the last reading, or the same
    cmp #$05
    bcs ADV070
    ldy AD_VAL
    bne ADV090                      ; under 5: the last reading, unless this is 0 (see above)
    ldy AD_VAL+1
    iny
    beq ADV090
ADV070:
    dec AD_LAST,x
ADV080:
    cmp #$07                        ; a change of 7 or more: the new reading
    lda AD_VAL
    bcs ADV100
ADV090:
    lda AD_LAST,x
ADV100:
    sta AD_VAL
    ldx AD_INPUT
    sta AD_LAST,x
    clc
    rts

;; Times an analog input with the boot ROM's <ANALOG> routine.
;;
;; It selects the input, charges the ramp's capacitor for a moment, then times the ramp. An interrupt while timing is
;; let in and the timing goes on, or starts over if the ramp ended meanwhile. <AD_SETUP> must have run first.
;; In: AD_INPUT = the input, less one, AD_OFFSET = the timer's start
;; Out: AD_VAL = the timer's count, A = its high byte, Y = its low byte
;; Uses: X
;; Keeps: interrupt
;; See: <AD_VALUE>, <JOY_INIT>
AD_READ:
    php
    sei
    ldy AD_INPUT
    iny
    tya
    lsr a                           ; set the three select switches
    bit AD_SEL0
    bcc ADR010
    bit AD_SEL0+1
ADR010:
    lsr a
    bit AD_SEL1
    bcc ADR020
    bit AD_SEL1+1
ADR020:
    lsr a
    bit AD_SEL2
    bcc ADR040
    bit AD_SEL2+1
ADR040:
    bit AD_CHRG                     ; charge the capacitor
    ldy #$20
ADR050:
    dey
    bne ADR050
    lda AD_OFFSET
    sta a:D_T2
    lda AD_OFFSET+1
    sec
    bit AD_STRT
    jsr ANALOG                      ; time the ramp
    bcc ADR070
ADR060:
    cli                             ; interrupted: let the interrupt in
    sei
    bit AD_FLAG
    bpl ADR040                      ; the ramp ended meanwhile: start over
    jsr ANLOG1
    bcs ADR060
ADR070:
    plp
    sty AD_VAL
    sta AD_VAL+1
    cmp #$FF                        ; $FFFF is no reading: start over
    bne ADR080
    cpy #$FF
    beq AD_READ
ADR080:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Cold start
; ---------------------------------------------------------------------------------------------------------------------

;; COLD_START: stops the system and asks the user to reboot.
;;
;; With interrupts off, NMIs made to return at once and the Reset key disabled, it fills $0100-$BFFF with blank
;; spaces in every bank from SYSBANK down to 0, which also clears the screen, selects 40-column black-and-white text
;; and shows "INSERT SYSTEM DISKETTE & REBOOT" in the middle of the screen. Then it enables the Reset key and waits
;; for the user to press Control-RESET. SOS also makes it the reset vector, at $FFFC.
;; See: <UMGR>, <INT_INIT>
COLDSTRT:
    sei
    lda #$40                        ; an RTI where the ROM's NMI handler jumps
    sta a:$FFCA
    lda #$67                        ; Reset disabled
    sta E_REG
    lda #$00
    sta Z_REG
    ldx SYSBANK
    lda #$BF
    ldy #$00
    sty MEMORY
CS010:
    sta MEMORY+1                    ; X = the bank
    stx B_REG
    lda #$A0
CS020:
    sta (MEMORY),y
    dey
    bne CS020
    dec MEMORY+1
    bne CS020
    dex
    bpl CS010
    ldy #$06
CS030:
    sta a:$C050,y                   ; 40-column black-and-white text
    dey
    bpl CS030
    ldy #BOOTLEN
CS040:
    lda BOOTMSG-1,y
    sta BOOTADR-1,y
    dey
    bne CS040
    lda #$77                        ; Reset enabled
    sta E_REG
CS050:
    jmp *

;; The message <COLDSTRT> shows.
BOOTMSG:
    .hiascii "INSERT SYSTEM DISKETTE & REBOOT"

;; The length of <BOOTMSG>.
BOOTLEN = * - BOOTMSG

;; Where <BOOTMSG> goes: centered on the screen's thirteenth line.
BOOTADR = (((40-BOOTLEN)/2)+$628)
ZZEND:
ZZLEN = ZZEND-ZZORG
    .assert ZZLEN == LENUMGR, "SOSORG gives the module another length"
