; ---------------------------------------------------------------------------------------------------------------------
; The status request
; ---------------------------------------------------------------------------------------------------------------------

;; The status request: returns what the status code asks for in the caller's list, through <CSTATSW>.
;; In: SCCODE = the status code, SCLIST = the list
;; Errors: XNOTOPEN, XCTLCODE (through <SYSERR>)
CNSLSTAT:
    bit a:OPENFLG
    bmi @L010
    jmp CNOTOPEN
@L010:
    SWITCH SCCODE, 17, CSTATSW

;; Ends the request with the error for a status or control code the driver does not take.
;; Errors: XCTLCODE (through <SYSERR>)
CBADCTL:
    lda #<XCTLCODE
    jsr SYSERR

;; The status codes' routines, less one, for <SWITCH>: codes 0-17, of which 7 and 9 are errors.
CSTATSW:
    .word CSTAT00-$01
    .word CSTAT01-$01
    .word CSTAT02-$01
    .word CSTAT03-$01
    .word CSTAT04-$01
    .word CSTAT05-$01
    .word CSTAT06-$01
    .word CBADCTL-$01
    .word CSTAT08-$01
    .word CBADCTL-$01
    .word CSTAT10-$01
    .word CSTAT11-$01
    .word CSTAT12-$01
    .word CSTAT13-$01
    .word CSTAT14-$01
    .word CSTAT15-$01
    .word CSTAT16-$01
    .word CSTAT17-$01

;; Status 0: nothing.
CSTAT00:
    rts

;; Status 1: the console state table, <CONSTTBL>. The list's first byte gives its room, which must be at least
;; <CONSTLEN>; the table's length goes there and the table after it.
;; Errors: XCTLPARM (through <SYSERR>)
CSTAT01:
    ldy #$00
    lda (SCLIST),y
    cmp #<CONSTLEN
    bcs @L010
    lda #<XCTLPARM
    jsr SYSERR
@L010:
    lda #<CONSTLEN
    sta (SCLIST),y
    tay
@L020:
    lda a:CONSTTBL-$01,y
    sta (SCLIST),y
    dey
    bne @L020
    rts

;; Status 2: the new-line flag, then the new-line character.
CSTAT02:
    ldy #$00
    lda a:NEWLINE
    sta (SCLIST),y
    iny
    lda a:NEWLNCHR
    sta (SCLIST),y
    rts

;; Status 3: the keyboard mode flag.
CSTAT03:
    ldy #$00
    lda a:KYBDMODE
    sta (SCLIST),y
    rts

;; Status 4: the type-ahead buffer's size.
CSTAT04:
    ldy #$00
    lda a:BUFSIZ
    sta (SCLIST),y
    rts

;; Status 5: how many keys are in the type-ahead buffer.
CSTAT05:
    ldy #$00
    lda a:KEYCNT
    sta (SCLIST),y
    rts

;; Status 6: the attention event, then its key.
CSTAT06:
    ldy #$05
@L010:
    lda a:ATTNEVNT,y
    sta (SCLIST),y
    dey
    bpl @L010
    rts

;; Status 8: the any-key event.
CSTAT08:
    ldy #$04
@L010:
    lda a:ANYKYEVNT,y
    sta (SCLIST),y
    dey
    bpl @L010
    rts

;; Status 10: the no-wait flag.
CSTAT10:
    ldy #$00
    lda a:NOWAIT
    sta (SCLIST),y
    rts

;; Status 11: the echo flags.
CSTAT11:
    ldy #$00
    lda a:ECHO
    sta (SCLIST),y
    rts

;; Status 12: the character copy flag, then its key.
CSTAT12:
    ldy #$00
    lda a:CHCPYFLG
    sta (SCLIST),y
    iny
    lda a:CHCPYCHR
    sta (SCLIST),y
    rts

;; Status 13: the character delete flags, then their key.
CSTAT13:
    ldy #$00
    lda a:CHDELFLG
    sta (SCLIST),y
    iny
    lda a:CHDELCHR
    sta (SCLIST),y
    rts

;; Status 14: the line delete flags, then their key.
CSTAT14:
    ldy #$00
    lda a:LNDELFLG
    sta (SCLIST),y
    iny
    lda a:LNDELCHR
    sta (SCLIST),y
    rts

;; Status 15: the escape mode flag.
CSTAT15:
    ldy #$00
    lda a:ESCAPE
    sta (SCLIST),y
    rts

;; Status 16: the cursor's column, then its line.
CSTAT16:
    ldy #$00
    lda a:TPX
    sta (SCLIST),y
    iny
    lda a:TPY
    sta (SCLIST),y
    rts

;; Status 17: the character under the cursor, with bit 7 clear.
CSTAT17:
    jsr ZPIN
    jsr SCRNPICK
    ldy #$00
    sta (SCLIST),y
    rts
