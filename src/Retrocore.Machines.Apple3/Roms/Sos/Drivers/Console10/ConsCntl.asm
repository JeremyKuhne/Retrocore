; ---------------------------------------------------------------------------------------------------------------------
; The control request
; ---------------------------------------------------------------------------------------------------------------------

;; The control request: carries out the control code with the caller's list, through <CCNTLSW>.
;; In: SCCODE = the control code, SCLIST = the list
;; Errors: XNOTOPEN, XCTLCODE (through <SYSERR>)
CNSLCNTL:
    bit a:OPENFLG
    bmi @L010
    jmp CNOTOPEN
@L010:
    SWITCH SCCODE, 17, CCNTLSW
    jmp CBADCTL

;; The control codes' routines, less one, for <SWITCH>: codes 0-17, of which 7 and 9 are errors.
CCNTLSW:
    .word CCNTL00-$01
    .word CCNTL01-$01
    .word CCNTL02-$01
    .word CCNTL03-$01
    .word CCNTL04-$01
    .word CCNTL05-$01
    .word CCNTL06-$01
    .word CBADCTL-$01
    .word CCNTL08-$01
    .word CBADCTL-$01
    .word CCNTL10-$01
    .word CCNTL11-$01
    .word CCNTL12-$01
    .word CCNTL13-$01
    .word CCNTL14-$01
    .word CCNTL15-$01
    .word LOADSET-$01
    .word LOAD8-$01

;; Control 0: resets the console. The type-ahead buffer becomes its full size and empty; the events are disarmed; any
;; read, suspend or flush ends; <DFLTTBL> gets its defaults, <DFLTVAL>; and the screen state is
;; checked and saved. The keyboard interrupt stays masked or unmasked as it was.
;;
;; A control code half collected, and the showing of control characters, stay as they are.
;; Uses: A, X, Y
CCNTL00:
    lda E_IER
    pha
    lda #<KYBDDSBL
    sta E_IER
    lda #<BUFMAX
    sta a:BUFSIZ
    lda #$00
    sta a:KEYCNT
    sta a:BUFHEAD
    sta a:BUFTAIL
    sta SUSPFLSH
    sta a:READING                   ; no read in progress
    sta a:ANYKYEVNT
    sta a:ATTNEVNT
    jsr ZPIN
    jsr CURSOR
    ldx #<DFLTLEN
@L010:
    lda a:DFLTVAL-$01,x
    sta a:DFLTTBL-$01,x
    dex
    bne @L010
    jsr VERIFY
    ldx #<SCRSTLEN
@L020:
    lda a:SCRSTTBL-$01,x
    sta a:SCRSTSAV-$01,x
    dex
    bne @L020
    jsr CURSOR
    jsr ZPOUT
    pla
    and #<KYBDENBL
    ora #<BITON7
    sta E_IER
    rts

;; Control 1: sets the console state table from the list, whose first byte must be <CONSTLEN>, and puts the screen state
;; into effect.
;; Errors: XCTLPARM (through <SYSERR>)
CCNTL01:
    ldy #$00
    lda (SCLIST),y
    cmp #<CONSTLEN
    beq @L010
    lda #<XCTLPARM
    jsr SYSERR
@L010:
    pha
    jsr ZPIN
    jsr CURSOR
    pla
    tay
@L020:
    lda (SCLIST),y
    dey
    sta a:CONSTTBL,y
    bne @L020
    jsr VERIFY
    jsr CURSOR
    jsr ZPOUT
    rts

;; Control 2: sets the new-line flag from the list's first byte and the new-line character from its second.
CCNTL02:
    ldy #$00
    lda (SCLIST),y
    and #<BITON7
    sta a:NEWLINE
    iny
    lda (SCLIST),y
    sta a:NEWLNCHR
    rts

;; Control 3: sets the keyboard mode flag.
CCNTL03:
    ldy #$00
    lda (SCLIST),y
    and #<BITON7
    sta a:KYBDMODE
    rts

;; Control 4: sets the type-ahead buffer's size, 0 to <BUFMAX>, and empties it; 0 turns buffering off.
;; Errors: XCTLPARM (through <SYSERR>)
CCNTL04:
    ldy #$00
    lda (SCLIST),y
    cmp #<(BUFMAX+$01)
    bcc @L010
    lda #<XCTLPARM
    jsr SYSERR
@L010:
    ldx #<KYBDDSBL
    stx E_IER
    sty a:KEYCNT
    sty a:BUFHEAD
    sty a:BUFTAIL
    sta a:BUFSIZ
    ldx #<KYBDENBL
    stx E_IER
    rts

;; Control 5: empties the type-ahead buffer.
CCNTL05:
    lda E_IER
    pha
    lda #<KYBDDSBL
    sta E_IER
    ldy #$00
    sty a:KEYCNT
    sty a:BUFHEAD
    sty a:BUFTAIL
    pla
    and #<KYBDENBL
    ora #<BITON7
    sta E_IER
    rts

;; Control 6: sets the attention event and its key from the list's six bytes. Interrupts stay on.
CCNTL06:
    ldy #$05
@L010:
    lda (SCLIST),y
    sta a:ATTNEVNT,y
    dey
    bpl @L010
    rts

;; Control 8: sets the any-key event from the list's five bytes, with interrupts on.
CCNTL08:
    ldy #$04
@L010:
    lda (SCLIST),y
    sta a:ANYKYEVNT,y
    dey
    bpl @L010
    rts

;; Control 10: sets the no-wait flag.
CCNTL10:
    ldy #$00
    lda (SCLIST),y
    and #<BITON7
    sta a:NOWAIT
    rts

;; Control 11: sets the echo flags.
CCNTL11:
    ldy #$00
    lda (SCLIST),y
    and #<(BITON7+BITON6)
    sta a:ECHO
    rts

;; Control 12: sets the character copy flag. Its key, which status 12 gives, stays as it is.
CCNTL12:
    ldy #$00
    lda (SCLIST),y
    and #<BITON7
    sta a:CHCPYFLG
    rts

;; Control 13: sets the character delete flags, but not their key.
CCNTL13:
    ldy #$00
    lda (SCLIST),y
    and #<(BITON7+BITON6)
    sta a:CHDELFLG
    rts

;; Control 14: sets the line delete flags, but not their key.
CCNTL14:
    ldy #$00
    lda (SCLIST),y
    and #<(BITON7+BITON6)
    sta a:LNDELFLG
    rts

;; Control 15: sets the escape mode flag.
CCNTL15:
    ldy #$00
    lda (SCLIST),y
    and #<BITON7
    sta a:ESCAPE
    rts
