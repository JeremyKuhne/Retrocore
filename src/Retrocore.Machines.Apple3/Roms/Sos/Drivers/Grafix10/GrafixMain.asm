; ---------------------------------------------------------------------------------------------------------------------
; The requests
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's entry point: carries out the request in REQCODE.
;; In: REQCODE = the request, with its parameters after it
;; Errors: XREQCODE for an unknown request, and each request's own (through <SYSERR>)
;; See: <REQUEST_TABLE>
GRAFIX_MAIN:
    lda REQCODE
    cmp #D_INIT+1
    bcs BADREQ
    asl a
    tay
    lda REQUEST_TABLE+1,y               ; the routine, less 1, for RTS
    pha
    lda REQUEST_TABLE,y
    pha
    rts

;; Returns <XREQCODE>: the request is not one the driver carries out.
BADREQ:
    lda #XREQCODE
    jsr SYSERR

;; Returns <XNOTOPEN>: the device must be open for the request.
NOTOPEN:
    lda #XNOTOPEN
    jsr SYSERR

;; The routine for each request, less 1, for RTS.
REQUEST_TABLE:
    .word GR_READ-1                         ; D_READ
    .word GR_WRITE-1                        ; D_WRITE
    .word GR_STATUS-1                       ; D_STATUS
    .word GR_CONTROL-1                      ; D_CONTROL
    .word BADREQ-1                          ; 4 and 5: SOS answers them itself
    .word BADREQ-1
    .word GR_OPEN-1                         ; D_OPEN
    .word GR_CLOSE-1                        ; D_CLOSE
    .word GR_INIT-1                         ; D_INIT

;; D_INIT: marks the device closed.
;; Out: OPENFLG = 0
GR_INIT:
    lda #$00
    sta a:OPENFLG
    rts

;; D_OPEN: resets the settings to the defaults and marks the device open.
;; Out: OPENFLG = $80
;; Errors: XNOTAVAIL when the device is already open
;; See: <CONTROL_RESET>
GR_OPEN:
    bit a:OPENFLG
    bpl @L010
    lda #XNOTAVAIL
    jsr SYSERR
@L010:
    jsr CONTROL_RESET
    lda #$80
    sta a:OPENFLG
    rts

;; D_CLOSE: marks the device closed.
;; Out: OPENFLG = 0
;; Errors: XNOTOPEN
GR_CLOSE:
    asl a:OPENFLG
    bcs @L010
    jmp NOTOPEN
@L010:
    rts

;; D_STATUS: carries out the status request in CTLSTAT.
;; In: CTLSTAT = the status code, CSLIST = the status list
;; Errors: XNOTOPEN, XCTLCODE for an unknown code
;; See: <STATUS_TABLE>
GR_STATUS:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda CTLSTAT
    cmp #STATUS_TABLE_LEN
    bcs BADCODE
    asl a
    tay
    lda STATUS_TABLE+1,y
    pha
    lda STATUS_TABLE,y
    pha
    rts

;; Returns <XCTLCODE>: the status or control code is not one the driver knows.
BADCODE:
    lda #XCTLCODE
    jsr SYSERR

;; The routine for each status code, less 1, for RTS.
STATUS_TABLE:
    .word STATUS_NONE-1                     ; 0: the device's status
    .word STATUS_PRESERVE-1                 ; 1: Preserve Status Table
    .word STATUS_NEWLINE-1                  ; 2: the newline setting
STATUS_TABLE_LEN = (* - STATUS_TABLE) / 2

;; Status 0: the device's status, of which there is nothing to report.
STATUS_NONE:
    rts

;; Status 1, Preserve Status Table: copies the settings (<STATE>) to the status list.
;;
;; The list's first byte, the room the list has, must be at least <STATE_LEN>; it becomes STATE_LEN, and the table
;; follows it.
;; In: CSLIST = the list
;; Uses: A, Y
;; Errors: XCTLPARM when the room is too small
STATUS_PRESERVE:
    ldy #$00
    lda (CSLIST),y
    cmp #STATE_LEN
    bcs @L010
    lda #XCTLPARM
    jsr SYSERR
@L010:
    lda #STATE_LEN
    sta (CSLIST),y
    tay
@L020:
    lda a:STATE-1,y
    sta (CSLIST),y
    dey
    bne @L020
    rts

;; Status 2: the newline setting, which is always off: the list's first byte becomes 0.
;; In: CSLIST = the list
;; Uses: A, Y
STATUS_NEWLINE:
    ldy #$00
    lda #$00
    sta (CSLIST),y
    rts

;; D_CONTROL: carries out the control request in CTLSTAT.
;; In: CTLSTAT = the control code, CSLIST = the control list
;; Errors: XNOTOPEN, XCTLCODE for an unknown code
;; See: <CONTROL_TABLE>
GR_CONTROL:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda CTLSTAT
    cmp #CONTROL_TABLE_LEN
    bcs @L020
    asl a
    tay
    lda CONTROL_TABLE+1,y
    pha
    lda CONTROL_TABLE,y
    pha
    rts
@L020:
    jmp BADCODE

;; The routine for each control code, less 1, for RTS.
CONTROL_TABLE:
    .word CONTROL_RESET-1                   ; 0: Reset
    .word CONTROL_RESTORE-1                 ; 1: Restore Status Table
    .word CONTROL_NEWLINE-1                 ; 2: the newline setting
CONTROL_TABLE_LEN = (* - CONTROL_TABLE) / 2

;; Control 0 and D_OPEN: resets the settings to the defaults (<DCB>) and the color operator table to its own, and
;; makes them take effect.
;; Uses: A, X, Y, STATE
;; See: <RESET_COLORS>, <APPLY_STATE>
CONTROL_RESET:
    jsr LOAD_ZPAGE
    ldx #DCB_LEN
@L010:
    lda a:DCB-1,x
    sta a:STATE-1,x
    dex
    bne @L010
    jsr RESET_COLORS
    jsr APPLY_STATE
    jsr SAVE_ZPAGE
    rts

;; Control 1, Restore Status Table: takes the settings from the control list and makes them take effect.
;;
;; Which pen colors' rows have changed (<COLORS_LOW>, <COLORS_HIGH>) is not in the table, so it stays as it was.
;; In: CSLIST = the list: <STATE_LEN>, then a table from Preserve Status Table (<STATUS_PRESERVE>)
;; Uses: A, X, Y, STATE
;; Errors: XCTLPARM when the list's first byte is not STATE_LEN
CONTROL_RESTORE:
    ldy #$00
    lda (CSLIST),y
    cmp #STATE_LEN
    beq @L010
    lda #XCTLPARM
    jsr SYSERR
@L010:
    jsr LOAD_ZPAGE
    ldy #STATE_LEN
@L020:
    lda (CSLIST),y
    dey
    sta a:STATE,y
    bne @L020
    jsr APPLY_STATE
    jsr SAVE_ZPAGE
    rts

;; Control 2: the newline setting, which the driver does not have; ignored.
CONTROL_NEWLINE:
    rts

;; D_READ: returns the color of the dot under the pen.
;;
;; The byte is the color, 0-15, plus $40, or $80 when the pen is off the screen. The black and white modes give 0 or
;; 15. The count, 1, is stored in the request block's <RTNCNT> itself, not where it points.
;; In: BUFFER = the buffer, which gets the byte
;; Uses: A, X, Y
;; Errors: XNOTOPEN
;; See: <READ_PIXEL>
GR_READ:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    jsr LOAD_ZPAGE
    ldx SCREENTYPE
    lda XLIMIT_LO,x
    cmp a:PENX
    lda XLIMIT_HI,x
    sbc a:PENX+1
    bcc @L040
    lda a:PENX+1
    bmi @L040
    lda #<191
    cmp a:PENY
    lda #>191
    sbc a:PENY+1
    bcc @L040
    lda a:PENY+1
    bmi @L040
    ldx #$03
@L020:
    lda a:PENX,x
    sta BMX,x
    dex
    bpl @L020
    ldy #BMX-POINTS
    jsr SET_ROW
    tya
    jsr SET_COLUMN
    ldy COLUMN
    jsr READ_PIXEL
    ora #$40
@L030:
    ldy #$00
    sta (BUFFER),y
    sty RTNCNT+1
    iny
    sty RTNCNT
    jmp SAVE_ZPAGE
@L040:
    lda #$80
    bne @L030                           ; always

; ---------------------------------------------------------------------------------------------------------------------
; The zero page and the settings
; ---------------------------------------------------------------------------------------------------------------------

;; Brings the driver's zero page back from <ZPSAVE> and points <ROW> at the graphics pages.
;;
;; The other X-bytes from <SXPAGE>+<ROW> to SXPAGE+$FF are cleared, so the other pointers address memory normally until
;; set.
;; Out: ROW..PHASE, SXPAGE+ROW..SXPAGE+$FF
;; Uses: A, X
LOAD_ZPAGE:
    ldx #ZPSAVE_LEN-1
@L010:
    lda a:ZPSAVE,x
    sta ROW,x
    dex
    bpl @L010
    ldx #$FF-ROW
    lda #$00
@L020:
    sta SXPAGE+ROW,x
    dex
    bpl @L020
    lda #GRAPHICS_XBYTE                 ; the graphics pages, for ROW
    sta SXPAGE+ROW+1
    rts

;; Keeps the driver's zero page in <ZPSAVE> until the next request.
;; Uses: A, X
SAVE_ZPAGE:
    ldx #ZPSAVE_LEN-1
@L010:
    lda ROW,x
    sta a:ZPSAVE,x
    dex
    bpl @L010
    rts

;; Makes the settings in <STATE> take effect.
;;
;; - The graphics mode is cut to 0-7, and gives <SCREENTYPE> and <PAGE>.
;; - The transfer mode gives <OPERATION>, <DRAWFLAGS> and <CHARFLAGS>. Its bit 2, which inverts the color in later
;;   releases, does nothing.
;; - The character cell's width gives <CHARROW>.
;; - A right or top edge off the screen becomes the screen's, a left edge right of the right one becomes the right one,
;;   and a bottom above the top becomes the top. The edges are compared as unsigned, so a negative one counts as past
;;   the limit: a negative left edge becomes the right one, not 0. The tests for a negative edge never find one.
;; - When the graphics driver has the screen (<SCRNMODE> bit 6), the screen is turned on or off as SCRNMODE bit 7
;;   says, in <E_SAVE>, and when on, the display switches are set as SCRNMODE's bits 0-2 say.
;; - The current dot becomes the pen's, when the pen is inside the viewport.
;; Uses: A, X, Y, STATE, ROW..PHASE, DIFF..LINE_END+4
APPLY_STATE:
    lda a:GMODE
    and #$07
    sta a:GMODE
    tax
    and #$03
    sta SCREENTYPE
    tay
    lda PAGE_TABLE,x
    sta PAGE
    lda a:XFERMODE
    ldx #$00
    stx OPERATION
    stx DRAWFLAGS
    stx CHARFLAGS
    rol a                               ; bit 7: the table has changed
    ror DRAWFLAGS
    lsr a
    lsr a
    ror OPERATION
    lsr a
    ror OPERATION
    bit OPERATION                       ; BIC: invert the color, then AND
    bvc @L010
    bpl @L010
    sec
@L010:
    ror DRAWFLAGS
    lsr a                               ; skip bits 2-4
    lsr a
    lsr a
    lsr a
    ror CHARFLAGS                       ; bit 5, then bit 6
    lsr a
    ror CHARFLAGS
    lda a:CHARWIDTH                     ; the bytes in a row of a character
    sec
    sbc #$01
    lsr a
    lsr a
    lsr a
    clc
    adc #$01
    sta a:CHARROW
    lda XLIMIT_LO,y                     ; the right edge is on the screen
    cmp a:VPRIGHT
    lda XLIMIT_HI,y
    sbc a:VPRIGHT+1
    bcs @L020
    lda XLIMIT_LO,y
    sta a:VPRIGHT
    lda XLIMIT_HI,y
    sta a:VPRIGHT+1
@L020:
    ldx #$00
    lda a:VPRIGHT+1                     ; and not negative, which it can no longer be
    bpl @L030
    stx a:VPRIGHT
    stx a:VPRIGHT+1
@L030:
    lda a:VPRIGHT                       ; the left edge is not past it
    cmp a:VPLEFT
    lda a:VPRIGHT+1
    sbc a:VPLEFT+1
    bcs @L040
    lda a:VPRIGHT
    sta a:VPLEFT
    lda a:VPRIGHT+1
    sta a:VPLEFT+1
@L040:
    lda a:VPLEFT+1                      ; nor negative, the same
    bpl @L050
    stx a:VPLEFT
    stx a:VPLEFT+1
@L050:
    lda #<191                           ; the top edge likewise
    cmp a:VPTOP
    lda #>191
    sbc a:VPTOP+1
    bcs @L060
    lda #<191
    sta a:VPTOP
    lda #>191
    sta a:VPTOP+1
@L060:
    lda a:VPTOP+1
    bpl @L070
    stx a:VPTOP
    stx a:VPTOP+1
@L070:
    lda a:VPTOP                         ; and the bottom edge
    cmp a:VPBOTTOM
    lda a:VPTOP+1
    sbc a:VPBOTTOM+1
    bcs @L080
    lda a:VPTOP
    sta a:VPBOTTOM
    lda a:VPTOP+1
    sta a:VPBOTTOM+1
@L080:
    lda a:VPBOTTOM+1
    bpl @L090
    stx a:VPBOTTOM
    stx a:VPBOTTOM+1
@L090:
    bit SCRNMODE                        ; does the graphics driver have the screen?
    bvc @L170
    bmi @L100
    lda E_SAVE
    and #$DF
    sta E_SAVE
    jmp @L170
@L100:
    lda E_SAVE                          ; on: set the switches as SCRNMODE says
    ora #$20
    sta E_SAVE
    lda SCRNMODE
    lsr a
    bcs @L110
    bit VMODE0
    bcc @L120
@L110:
    bit VMODE0+1
@L120:
    lsr a
    bcs @L130
    bit VMODE1
    bcc @L140
@L130:
    bit VMODE1+1
@L140:
    lsr a
    bcs @L150
    bit VMODE2
    bcc @L160
@L150:
    bit VMODE2+1
@L160:
    bit VMODE3+1
@L170:
    ldx #$03                            ; point the current dot at the pen
@L180:
    lda a:PENX,x
    sta LINE_END,x
    sta LINE_START,x
    dex
    bpl @L180
    jmp SET_DOT
