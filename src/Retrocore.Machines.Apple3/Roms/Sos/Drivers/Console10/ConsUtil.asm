; ---------------------------------------------------------------------------------------------------------------------
; The zero page between requests
; ---------------------------------------------------------------------------------------------------------------------

;; Brings back BASE1 and BASE2 from <ZPSAVE>, and clears the extended-addressing bytes of the driver's zero page from
;; <ZPDATA> on, so its pointers address the current bank. A routine that moves BASE1 and BASE2 must call <ZPOUT> before
;; it returns.
;; Uses: A, X
ZPIN:
    ldx #<(ZPLENGTH-$01)
@L010:
    lda a:ZPSAVE,x
    sta ZPDATA,x
    dex
    bpl @L010
    ldx #<($FF-ZPDATA)
    lda #$00
@L020:
    sta $1400+ZPDATA,x
    dex
    bpl @L020
    rts

;; Saves BASE1 and BASE2 in <ZPSAVE> for the next request.
;; Uses: A, X
ZPOUT:
    ldx #<(ZPLENGTH-$01)
@L010:
    lda ZPDATA,x
    sta a:ZPSAVE,x
    dex
    bpl @L010
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Screen routines
; ---------------------------------------------------------------------------------------------------------------------

;; Makes the screen state consistent and puts it into effect.
;;
;; It keeps the hardware mode, the viewport and the cursor within the screen, and sets <COLUMN80>, <SMFLAGS>, <SCRHMAX>,
;; <SCRVMAX>, <VPHMAX>, <VPVMAX> and <TCOLOR> from them. Unless graphics are showing, it turns the video on or off as
;; <SCRNMODE> says and, with it on, sets the video switches for the first text page in the mode's columns and color.
;; Last it points BASE1 and BASE2 at the cursor's line.
;;
;; The video's bit is set in the environment register that SOS saved, <E_SAVE>, so it takes effect when SOS returns to
;; the program.
;; Uses: A, X, Y
VERIFY:
    lda a:HMODE
    and #$03
    cmp #$03
    bcc @L010
    lda #$02
@L010:
    sta a:HMODE
    lsr a
    lsr a
    ror a                           ; bit 7 set for 80 columns
    sta a:COLUMN80
    ldy a:SMODE
    lda #$00
    ldx #$05
@L020:
    sta a:SMFLAGS,x
    lsr a:SMODE
    ror a:SMFLAGS,x
    dex
    bpl @L020
    sty a:SMODE
    lda #79
    bit a:COLUMN80
    bmi @L030
    lda #39
@L030:
    sta a:SCRHMAX
    cmp a:VPR
    bcs @L040
    sta a:VPR
@L040:
    lda a:VPR
    cmp a:VPL
    bcs @L050
    sta a:VPL
@L050:
    sec
    lda a:VPR
    sbc a:VPL
    sta a:VPHMAX
    cmp a:TPX
    bcs @L060
    sta a:TPX
@L060:
    lda #23
    sta a:SCRVMAX
    cmp a:VPB
    bcs @L070
    sta a:VPB
@L070:
    lda a:VPB
    cmp a:VPT
    bcs @L080
    sta a:VPT
@L080:
    sec
    lda a:VPB
    sbc a:VPT
    sta a:VPVMAX
    cmp a:TPY
    bcs @L090
    sta a:TPY
@L090:
    lda a:TCB
    and #$0F
    sta a:TCB
    lda a:TCF
    and #$0F
    sta a:TCF
    asl a
    asl a
    asl a
    asl a
    ora a:TCB
    sta a:TCOLOR
    bit SCRNMODE
    bvs @L150                       ; graphics: leave the switches alone
    bmi @L100
    lda E_SAVE
    and #<BITOFF5
    sta E_SAVE                      ; the video off
    jmp @L150
@L100:
    lda E_SAVE
    ora #<BITON5
    sta E_SAVE                      ; the video on
    lda a:HMODE
    ora #<BITON7
    sta SCRNMODE
    lsr a
    bcs @L110
    bit VMODE0
    bcc @L120
@L110:
    bit VMODE0+$01
@L120:
    lsr a
    bcs @L130
    bit VMODE1
    bcc @L140
@L130:
    bit VMODE1+$01
@L140:
    bit VMODE2
    bit VMODE3
@L150:
    jsr TBASCAL
    rts

;; Shows the cursor, or takes it off, by inverting the character under it, when the cursor is on.
;; Uses: A, Y
;; Keeps: X
CURSOR:
    bit a:SMCURSOR
    bpl @L020
    lda a:TPX
    bit a:COLUMN80
    bpl @L010
    lsr a
    bcc @L010
    tay
    lda (BASE2),y
    eor #$80
    sta (BASE2),y
    rts
@L010:
    tay
    lda (BASE1),y
    eor #$80
    sta (BASE1),y
@L020:
    rts

;; Reads the character under the cursor from the screen.
;; Out: A = the screen's byte, with bit 7 clear
;; Uses: Y
;; Keeps: X
SCRNPICK:
    lda a:TPX
    bit a:COLUMN80
    bpl @L010
    lsr a
    bcc @L010
    tay
    lda (BASE2),y
    and #<BITOFF7
    rts
@L010:
    tay
    lda (BASE1),y
    and #<BITOFF7
    rts

;; Scrolls the viewport's text up or down a line and clears the line that comes in.
;; In: A = $00 to scroll up, $80 to scroll down, X = the viewport's first screen line to scroll up, its last to scroll
;;   down
;; Uses: A, X, Y, FLAGS, WORK1, WORK2, BLANK, TEMPY
SCROLL:
    sta FLAGS
    jsr TBASCAL1
@L010:
    bit FLAGS
    bpl @L020
    cpx a:VPT
    beq @L060
    dex
    bpl @L030
@L020:
    cpx a:VPB
    beq @L060
    inx
@L030:
    lda BASE1
    ldy BASE1+$01
    sta WORK1
    sty WORK1+$01
    lda BASE2
    ldy BASE2+$01
    sta WORK2
    sty WORK2+$01
    jsr TBASCAL1
    ldy a:VPHMAX
    bit a:COLUMN80
    bpl @L040
    tya
    lsr a
    tay
    bcc @L050
@L040:
    lda (BASE2),y
    sta (WORK2),y
@L050:
    lda (BASE1),y
    sta (WORK1),y
    dey
    bpl @L040
    bmi @L010
@L060:
    ldy #$00
    jmp CLREOL1

;; Shifts the viewport's text left or right, clearing the columns that come in; a shift of the viewport's width or more
;; clears it.
;; In: CTLPARMS = how many columns, FLAGS = bit 7 set to shift left and clear to shift right
;; Uses: A, X, Y, BLANK, SHFTCOL, SHFTLAST, SHFTIDX, TEMPY, WORK1, WORK2
SHIFT:
    clc
    lda a:VPL
    adc a:CTLPARMS
    sta SHFTCOL
    sec
    lda a:VPHMAX
    sbc a:CTLPARMS
    sta SHFTLAST
    bcs @L010
    ldx a:VPT
    ldy #$00
    jmp CLREOS1
    rts                             ; never reached
@L010:
    lda #$A0
    eor a:SMINV
    sta BLANK
    ldx a:VPT

;; Shifts the line in X, with WORK1 and WORK2 pointing as many columns past BASE1 and BASE2 as the shift.
SHIFT1:
    jsr TBASCAL1
    clc
    lda SHFTCOL
    bit a:COLUMN80
    bpl @L010
    lsr a
@L010:
    php
    adc a:BASL,x
    sta WORK1
    sta WORK2
    lda a:BASH,x
    plp
    bcc @L020
    dec WORK1
    eor #$0C
@L020:
    sta WORK1+$01
    eor #$0C
    sta WORK2+$01
    bit FLAGS
    bmi SHFTLF
    ldy SHFTLAST
    bit a:COLUMN80
    bpl @L030
    tya
    lsr a
    tay
    bcc @L040
@L030:
    lda (BASE2),y
    sta (WORK2),y
@L040:
    lda (BASE1),y
    sta (WORK1),y
    dey
    bpl @L030
    ldy a:CTLPARMS
    dey
    bit a:COLUMN80
    bpl @L070
    tya
    lsr a
    tay
    lda BLANK
    bcc @L060
@L050:
    sta (BASE2),y
@L060:
    sta (BASE1),y
    dey
    bpl @L050
    bmi SHIFT2
@L070:
    lda BLANK
    sta (BASE1),y
    lda a:TCOLOR
    sta (BASE2),y
    dey
    bpl @L070

;; Goes on to the next line, or ends the shift after the last.
SHIFT2:
    inx
    cpx a:VPB
    bcc SHIFT1
    beq SHIFT1
    jmp TBASCAL

;; Shifts a line left, for <SHIFT1>, and clears its last columns.
SHFTLF:
    lda SHFTLAST
    bit a:COLUMN80
    bpl @L010
    lsr a
@L010:
    sta SHFTIDX
    ldy #$FF
@L020:
    iny
    lda (WORK1),y
    sta (BASE1),y
    lda (WORK2),y
    sta (BASE2),y
    cpy SHFTIDX
    bcc @L020
    ldy SHFTLAST
    bit a:COLUMN80
    bpl @L060
@L030:
    iny
    sty TEMPY
    tya
    lsr a
    tay
    lda BLANK
    bcs @L040
    sta (BASE1),y
    bcc @L050
@L040:
    sta (BASE2),y
@L050:
    ldy TEMPY
    cpy a:VPHMAX
    bcc @L030
    bcs SHIFT2
@L060:
    iny
    lda BLANK
    sta (BASE1),y
    lda a:TCOLOR
    sta (BASE2),y
    cpy a:VPHMAX
    bcc @L060
    bcs SHIFT2

;; Clears from the cursor to the end of the viewport.
;; Entry: CLREOS1 = from the screen line in X and the column in Y
;; Uses: A, X, Y, BLANK, TEMPY
CLREOS:
    ldy a:TPX
    clc
    lda a:TPY
    adc a:VPT
    tax
CLREOS1:
    jsr CLREOL1
    ldy #$00
    inx
    cpx a:VPB
    bcc CLREOS1
    beq CLREOS1
    jmp TBASCAL

;; Clears from the cursor to the end of its line in the viewport, with spaces in the current video and, in 40 columns,
;; the current colors, and points BASE1 and BASE2 at the line.
;; Entry: CLREOL1 = for the screen line in X, from the column in Y
;; Out: X = the screen line
;; Uses: A, Y, BLANK, TEMPY
CLREOL:
    clc
    lda a:TPY
    adc a:VPT
    tax
    ldy a:TPX
CLREOL1:
    jsr TBASCAL1
    lda #<($80+ASC_SP)
    eor a:SMINV
    sta BLANK
    bit a:COLUMN80
    bmi @L020
@L010:
    lda BLANK
    sta (BASE1),y
    lda a:TCOLOR
    sta (BASE2),y
    iny
    cpy a:VPHMAX
    bcc @L010
    beq @L010
    rts
@L020:
    cpy #$01
    bcs @L050
    lda a:VPHMAX
    lsr a
    tay
    lda BLANK
    bcc @L040
@L030:
    sta (BASE2),y
@L040:
    sta (BASE1),y
    dey
    bpl @L030
    rts
@L050:
    sty TEMPY
    tya
    lsr a
    tay
    lda BLANK
    bcs @L060
    sta (BASE1),y
    bcc @L070
@L060:
    sta (BASE2),y
@L070:
    ldy TEMPY
    iny
    cpy a:VPHMAX
    bcc @L050
    beq @L050
    rts

;; Points BASE1 and BASE2 at the cursor's line, from the viewport's left edge.
;;
;; In 40 columns BASE1 addresses the characters and BASE2 their colors. In 80 columns BASE1 addresses the viewport's
;; columns 0, 2, 4 and on and BASE2 its columns 1, 3, 5 and on, so that half the column indexes both.
;; Entry: TBASCAL1 = for the screen line in X
;; Out: X = the screen line
;; Uses: A
;; Keeps: Y
TBASCAL:
    clc
    lda a:TPY
    adc a:VPT
    tax
TBASCAL1:
    clc
    lda a:VPL
    bit a:COLUMN80
    bpl @L010
    lsr a
@L010:
    php
    adc a:BASL,x
    sta BASE1
    sta BASE2
    lda a:BASH,x
    plp
    bcc @L020
    dec BASE1
    eor #$0C
@L020:
    sta BASE1+$01
    eor #$0C
    sta BASE2+$01
    rts

;; The end of the driver.
CNSLEND:
    .byte $00                       ; the driver's last byte, which nothing uses
