; ---------------------------------------------------------------------------------------------------------------------
; The write request
; ---------------------------------------------------------------------------------------------------------------------

;; The write request: writes the caller's bytes through <PRINT>, with the cursor off while it does.
;;
;; It waits while output is suspended. While output is being thrown away it goes through the bytes without writing them.
;; In: BUFFPTR = the bytes, REQCNT = how many
;; Errors: XNOTOPEN (through <SYSERR>)
;; Uses: A, X, Y, WRITCNT
CNSLWRIT:
    bit a:OPENFLG
    bmi @L010
    jmp CNOTOPEN
@L010:
    jsr ZPIN
    jsr CURSOR
    lda #$00
    sta WRITCNT
    sta WRITCNT+$01
@L020:
    lda WRITCNT+$01
    cmp REQCNT+$01
    bcc @L030
    lda WRITCNT
    cmp REQCNT
    bcs @L060
@L030:
    ldy #$00
    lda (BUFFPTR),y
    inc BUFFPTR
    bne @L040
    inc BUFFPTR+$01
    bne @L040
    ldx #$80
    stx BUFFPTR+$01
    inc $1400+BUFFPTR+$01           ; the next bank
@L040:
    inc WRITCNT
    bne @L050
    inc WRITCNT+$01
@L050:
    bit SUSPFLSH
    bmi @L050                       ; suspended: wait
    bvs @L020                       ; thrown away: on to the next byte
    jsr PRINT
    jmp @L020
@L060:
    jsr CURSOR
    jmp ZPOUT

;; Writes one byte to the screen: shows a character (<DISPLAY>), or carries out a control code.
;;
;; A control code waits in <CTLCODE> while the parameter bytes that <QUOTATBL> says it takes come in to <CTLPARMS>; then
;; <CTLJUMP> carries it out. While control characters are being shown (<DSPLYCTL>), every byte is shown as a character,
;; and a control code half collected is forgotten.
;; In: A = the byte
;; Uses: A, X, Y
PRINT:
    bit a:DSPLYCTL
    bpl @L010
    ldy #$00
    sty a:CTLCODE
    sty a:CTLINDX
    jmp DISPLAY
@L010:
    ldx a:CTLCODE
    beq @L030
    ldy a:CTLINDX
    sta a:CTLPARMS-$01,y
    iny
    tya
    cmp QUOTATBL,x
    bcs @L020
    sty a:CTLINDX
    rts
@L020:
    lda a:CTLCODE                   ; the code has all its parameters
    ldy #$00
    sty a:CTLCODE
    sty a:CTLINDX
    jmp CTLJUMP
@L030:
    cmp #$20
    bcc @L040
    jmp DISPLAY
@L040:
    tax
    lda QUOTATBL,x
    beq @L050
    stx a:CTLCODE
    cmp #$01
    beq @L020
    lda #$01
    sta a:CTLINDX
@L050:
    rts

;; Shows a character at the cursor, in normal or inverse video and, in 40 columns, in the text colors, then advances the
;; cursor if automatic advance is on.
;; In: A = the character
;; Uses: A, X, Y
DISPLAY:
    ora #$80
    eor a:SMINV
    pha
    bit a:COLUMN80
    bpl @L010                       ; 40 columns
    lda a:TPX
    lsr a
    tay
    bcc @L020                       ; an even column
    pla
    sta (BASE2),y
    jmp @L030
@L010:
    ldy a:TPX
    lda a:TCOLOR
    sta (BASE2),y
@L020:
    pla
    sta (BASE1),y
@L030:
    bit a:SMAUTOADV
    bpl @L040
    jmp CF_HT
@L040:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Control code tables
; ---------------------------------------------------------------------------------------------------------------------

;; How many bytes each control code $00-$1F takes, the code included; 0 for the codes that do nothing, $00 and $1B.
QUOTATBL:
    .res $01, $00
    .res 15, $01
    .res $01, $02
    .res $02, $01
    .res $02, $02
    .res $01, $02
    .res $01, $01
    .res $03, $02
    .res $01, $03
    .res $01, $00
    .res $04, $01

;; Goes to a control code's routine, with carry clear.
;; In: A = the control code
CTLJUMP:
    SWITCH , , CTLSWTBL

;; The control codes' routines, less one, for <SWITCH>.
CTLSWTBL:
    .word CF_NUL-$01
    .word CF_SOH-$01
    .word CF_STX-$01
    .word CF_ETX-$01
    .word CF_EOT-$01
    .word CF_ENQ-$01
    .word CF_ACK-$01
    .word CF_BEL-$01
    .word CF_BS-$01
    .word CF_HT-$01
    .word CF_LF-$01
    .word CF_VT-$01
    .word CF_FF-$01
    .word CF_CR-$01
    .word CF_SO-$01
    .word CF_SI-$01
    .word CF_DLE-$01
    .word CF_DC1-$01
    .word CF_DC2-$01
    .word CF_DC3-$01
    .word CF_DC4-$01
    .word CF_NAK-$01
    .word CF_SYN-$01
    .word CF_ETB-$01
    .word CF_CAN-$01
    .word CF_EM-$01
    .word CF_SUB-$01
    .word CF_ESC-$01
    .word CF_FS-$01
    .word CF_GS-$01
    .word CF_RS-$01
    .word CF_US-$01
