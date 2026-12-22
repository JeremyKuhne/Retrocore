;; THE 1200XL'S LOGO AND THE SELF-TEST'S ENTRY ($C8F8-$CAF1 IN REVISION 11)
;;
;; What a 1200XL shows with nothing to run, where the later machines go to the self-test: ATARI in large letters, over
;; which a rainbow moves, in graphics mode 6, or 7 in revision 10. HELP goes on to the self-test. In revision 11 it has
;; the place of the later machines' routines for the parallel bus (ParallelDevices.asm), which the 1200XL hasn't got.

; The drawing.

LOGO_IOCB = $10                     ;; the logo's IOCB, number 1
.if OS_1200XL_FIRST
LOGO_MODE = 7                       ;; the display mode: 160 by 96 dots of three colours, 40 bytes a row
.else
LOGO_MODE = 6                       ;; the display mode: 160 by 96 dots of one colour, 20 bytes a row
LOGO_ROW_BYTES = 20                 ;; the bytes in a row of the screen
LOGO_RAM_TOP = $40                  ;; RAMTOP for the logo, which puts its screen at $37E0
LOGO_MARK_ROWS = 5                  ;; the bytes in each half of the trademark's sign
LOGO_MARK = $3A6F                   ;; where the sign goes on the screen: 32 rows down, 15 bytes across
.endif
LOGO_COLUMN = 45                    ;; the column on the screen of the logo's column 0
LOGO_STROKE = 5                     ;; the dots in a run of <LOGO_RUNS>
LOGO_SHORT = $80                    ;; a run's bit for one of 3 dots, not 5
LOGO_I = $44                        ;; the column of the I, the last letter, which ends each row
LOGO_TOP = 36                       ;; the logo's first row on the screen
LOGO_BOTTOM = 62                    ;; the row after its last

; The rainbow.

LOGO_RAINBOW_LINES = 230            ;; the scan lines the rainbow colours
LOGO_FIRST_COLOUR = $10             ;; the colour after the last, $FE, which passes over the greys
SETVBV_VVBLKD = 7                   ;; SETVBV's number for VVBLKD

; The logo's variables, in the zero page that BASIC and programs use.

LOGO_POINTER = $D0                  ;; the next of <LOGO_RUNS> (2 bytes)
LOGO_ROW = $D2                      ;; the row on the screen
LOGO_COLOUR = $D4                   ;; twice the rainbow's first colour's place, one less for each frame

.if OS_1200XL_FIRST
;; What the machine does with nothing to run, where PUPDIV and DOSVEC lead: the logo.
;; See: <PUPDIV>, <SHOW_LOGO>
POWER_UP_DISPLAY = SHOW_LOGO

.endif
;; Shows the logo until HELP is pressed, then starts the self-test. RESET leaves either by a cold start.
;;
;; The screen is off while DRAWTO draws the letters, a short stroke for each run of dots in each row, in revision 11
;; with only the keyboard's interrupt on. Revision 10 has no trademark's sign, leaves RAMTOP and the interrupts as they
;; are, and draws in mode 7.
;; See: <PUPDIV>, <LOGO_RUNS>, <LOGO_RAINBOW>, <SELF_TEST_START>
SHOW_LOGO:
    lda #$FF
    sta COLDST
    lda #$00
    sta HELPFG
    lda #$01                        ; the colour to draw in
    sta ATACHR
    ldx #LOGO_IOCB
    lda #CCLOSE
    sta ICCOM,x
    jsr CIOV
.if OS_1200XL_FIRST = 0
    lda #LOGO_RAM_TOP
    sta a:RAMTOP
.endif
    ldx #LOGO_IOCB
    lda #COPN
    sta ICCOM,x
    lda #<LOGO_SCREEN_NAME
    sta ICBAL,x
    lda #>LOGO_SCREEN_NAME
    sta ICBAH,x
    lda #OWRIT                      ; no text window
    sta ICAX1,x
    lda #LOGO_MODE
    sta ICAX2,x
    jsr CIOV
.if OS_1200XL_FIRST = 0
    lda #IRQ_KEY
    sta IRQEN
    ldx #LOGO_MARK_ROWS - 1
    ldy #$00
SHOW_LOGO_MARK:
    lda LOGO_MARK_TOP,x
    sta LOGO_MARK,y
    lda LOGO_MARK_BOTTOM,x          ; whose first row the top's last one replaces
    sta LOGO_MARK + (LOGO_MARK_ROWS - 1) * LOGO_ROW_BYTES,y
    tya
    clc
    adc #LOGO_ROW_BYTES
    tay
    dex
    bpl SHOW_LOGO_MARK
.endif
    lda #$00
    sta SDMCTL
    lda #<LOGO_RUNS
    sta LOGO_POINTER
    lda #>LOGO_RUNS
    sta LOGO_POINTER+1
    ldx #LOGO_TOP
SHOW_LOGO_ROW:
    stx LOGO_ROW
SHOW_LOGO_RUN:
    ldy #$00
    sty a:OLDCOL+1
    sty a:COLCRS+1
    lda (LOGO_POINTER),y
    inc LOGO_POINTER
    bne SHOW_LOGO_COLUMNS
    inc LOGO_POINTER+1
SHOW_LOGO_COLUMNS:
    pha
    and #~LOGO_SHORT & $FF
    clc
    adc #LOGO_COLUMN
    sta a:OLDCOL
    dec a:OLDCOL                    ; DRAWTO doesn't draw the dot it starts from
    clc
    adc #LOGO_STROKE - 1
    sta a:COLCRS
    pla
    pha
    bpl SHOW_LOGO_DRAW
    dec a:COLCRS
    dec a:COLCRS
SHOW_LOGO_DRAW:
    lda LOGO_ROW
    sta a:OLDROW
    sta a:ROWCRS
    ldx #LOGO_IOCB
    lda #CDRAW
    sta ICCOM,x
    jsr CIOV
    pla
    cmp #LOGO_I
    bne SHOW_LOGO_RUN
    inc LOGO_ROW
    lda LOGO_ROW
    cmp #LOGO_BOTTOM
    bne SHOW_LOGO_RUN
    ldy #<LOGO_RAINBOW
    ldx #>LOGO_RAINBOW
    lda #SETVBV_VVBLKD
    jsr SETVBV
    lda #DISPLAY_DMA_LIST | DISPLAY_DMA_NORMAL
    sta SDMCTL
SHOW_LOGO_WAIT:
    lda HELPFG
    beq SHOW_LOGO_WAIT
    lda #$00
    sta HELPFG
    ldy #<EXIT_VBLANK
    ldx #>EXIT_VBLANK
    lda #SETVBV_VVBLKD
    jsr SETVBV
    lda PORTB
    and #~PORTB_SELF_TEST_OFF & $FF
    sta PORTB
    jmp SLFTSV

;; The logo's screen, for CIO, which looks at nothing after the colon.
LOGO_SCREEN_NAME:
    .byte "S:"

;; The logo's 26 rows of dots, a byte for each run of dots from left to right: the column it starts in, with LOGO_SHORT
;; for 3 dots, where the others have 5. Neighbours overlap to make longer runs. Each row ends with the I.
;; See: <SHOW_LOGO>
LOGO_RUNS:
    .byte LOGO_SHORT | $0A, $11, $15, $19, $1D, LOGO_SHORT | $26, $36, $39, LOGO_I
    .byte $09, $11, $15, $19, $1D, $25, $34, $38, $3B, LOGO_I
    .byte $08, $0A, $11, $15, $19, $1D, $24, $26, $34, $38, $3C, LOGO_I
    .byte $08, $0A, $11, $15, $19, $1D, $24, $26, $33, $37, $3B, $3D, LOGO_I
    .byte $08, $0A, $17, $24, $26, $33, $34, $3D, $3E, LOGO_I
    .byte $07, $0B, $17, $23, $27, $33, $3E, LOGO_I
    .byte $07, $0B, $17, $23, $27, $33, $3E, LOGO_I
    .byte $07, $0B, $17, $23, $27, $33, $3E, LOGO_I
    .byte $06, $0C, $17, $22, $28, $33, $3E, LOGO_I
    .byte $06, $0C, $17, $22, $28, $33, $3E, LOGO_I
    .byte $06, $0C, $17, $22, $28, $33, $3D, LOGO_I
    .byte $05, $0D, $17, $21, $29, $33, $3C, LOGO_I
    .byte $05, $0D, $17, $21, $29, $33, $3B, LOGO_I
    .byte $05, $0D, $17, $21, $29, $33, $3A, LOGO_I
    .byte $04, $0E, $17, $20, $2A, $33, $39, LOGO_I
    .byte $04, $0E, $17, $20, $2A, $33, $39, LOGO_I
    .byte $04, $0E, $17, $20, $2A, $33, $3A, LOGO_I
    .byte $03, $07, $0B, $0F, $17, $1F, $23, $27, $2B, $33, $3A, LOGO_I
    .byte $03, $07, $0B, $0F, $17, $1F, $23, $27, $2B, $33, $3B, LOGO_I
    .byte $03, $07, $0B, $0F, $17, $1F, $23, $27, $2B, $33, $3B, LOGO_I
    .byte $02, $06, $0A, $0E, $10, $17, $1E, $22, $26, $2A, $2C, $33, $3C, LOGO_I
    .byte $02, $10, $17, $1E, $2C, $33, $3C, LOGO_I
    .byte $02, $10, $17, $1E, $2C, $33, $3D, LOGO_I
    .byte $01, $11, $17, $1D, $2D, $33, $3D, LOGO_I
    .byte $01, $11, $17, $1D, $2D, $33, $3E, LOGO_I
    .byte $01, $11, $17, $1D, $2D, $33, $3E, LOGO_I

;; The logo's VVBLKD: gives each scan line the next colour, by writing COLPF0, whose shadow is COLOR0. It starts a step
;; further back every other frame, so that the rainbow moves down the screen. In revision 11 IRQs wait until it has
;; done.
;; See: <SHOW_LOGO>, <XITVBV>
LOGO_RAINBOW:
.if OS_1200XL_FIRST = 0
    sei
.endif
    dec LOGO_COLOUR
    lda LOGO_COLOUR
    and #$FE
    tax
    ldy #LOGO_RAINBOW_LINES
LOGO_RAINBOW_LINE:
    sta WSYNC
    inx
    inx
    bne LOGO_RAINBOW_COLOUR
    ldx #LOGO_FIRST_COLOUR
LOGO_RAINBOW_COLOUR:
    stx COLPF0
    dey
    bne LOGO_RAINBOW_LINE
.if OS_1200XL_FIRST = 0
    cli
.endif
    jmp XITVBV
.if OS_1200XL_FIRST = 0

;; The top five rows of the registered trademark's sign, an R in a circle, from the last row to the first.
;; See: <LOGO_MARK>
LOGO_MARK_TOP:
    .byte %10111001
    .byte %10100101
    .byte %10111001
    .byte %10000001
    .byte %01111110

;; The sign's bottom rows, likewise; the one here for its fifth row is never seen.
;; See: <LOGO_MARK_TOP>
LOGO_MARK_BOTTOM:
    .byte %00000000
    .byte %01111110
    .byte %10000001
    .byte %10100101
    .byte %10101001
.endif
