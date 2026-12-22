;; THE RELOCATING LOADER ($C745-$C8FB)
;;
;; Loads a peripheral's handler, or any object file in the same format, at an address chosen as it loads. The file is
;; records of a type, a length and that many bytes, which the loader gets one at a time through GBYTEA. A text record
;; starts with its address, relative to the program's start (LOADAD) or to its zero-page variables (ZLOADA), and the
;; records after it name the bytes and words in it to relocate. The 400 and 800 had no such loader in the OS.
;;
;; - $00: text outside zero page; $01: text in zero page; $0A: text at a fixed address.
;; - $02, $03: offsets of bytes to add LOADAD's low byte to; $04, $05: of bytes to add ZLOADA's low byte to.
;; - $06, $07: offsets of words to add LOADAD to.
;; - $08, $09: pairs of an offset and a low byte, for a high byte to relocate with the carry from its low byte.
;; - $0B: the end, with where the program runs.
;;
;; Offsets count from the last text record's start.
;; See: <HANDLER_LOAD>

LOAD_ENDED_EARLY = $9C              ;; the status when the file ends before its end record
LOAD_NO_ROOM = $9D                  ;; the status when the address after the program would reach MEMTOP
LOAD_ZERO_PAGE_TEXT = $01           ;; the type of a text record in zero page
LOAD_ZERO_PAGE_LOW = $04            ;; the first type of low byte fixups that add ZLOADA
LOAD_ABSOLUTE_TEXT = $0A            ;; the type of a text record at a fixed address
LOAD_END = $0B                      ;; the type of the end record
LOAD_ZERO_PAGE = ZLOADA - LOADAD    ;; the offset of zero page's address and highest use from the program's
LOAD_ADDRESS_SIZE = 2               ;; the bytes of the address that starts a text record

;; Loads a relocatable file through GBYTEA, a routine that returns the next byte in A, or carry set at the end.
;; In: LOADAD = where to load it, ZLOADA = where its zero-page variables go, GBYTEA = the byte routine
;; Out: Y = SUCCES, RUNADR = where it runs, or 0 for nowhere; HIUSED = the address after its highest byte,
;;   ZHIUSE = the one after its highest in zero page
;; Uses: A, X, LCOUNT, RECLEN, HIBYTE, RELADR, NEWADR, LTEMP
;; Errors: Y = LOAD_ENDED_EARLY, Y = LOAD_NO_ROOM
LOAD_RELOCATABLE:
    ldx #ZHIUSE + 1 - RUNADR        ; RUNADR, HIUSED and ZHIUSE = 0
LOAD_RELOCATABLE_CLEAR:
    lda #$00
    sta RUNADR,x
    dex
    bpl LOAD_RELOCATABLE_CLEAR
LOAD_RELOCATABLE_RECORD:
    lda #$00
    sta LCOUNT                      ; the bytes of the record so far
    jsr LOAD_GET_BYTE
    ldy #LOAD_ENDED_EARLY
    bcs LOAD_RELOCATABLE_DONE
    sta HIBYTE                      ; the type
    jsr LOAD_GET_BYTE
    ldy #LOAD_ENDED_EARLY
    bcs LOAD_RELOCATABLE_DONE
    sta RECLEN                      ; the length
    lda HIBYTE
    cmp #LOAD_END
    beq LOAD_END_RECORD
    rol A                           ; carry is clear: the type times 2
    tax
    lda LOAD_ROUTINES,x
    sta RUNADR                      ; the routine for this type's bytes
    lda LOAD_ROUTINES+1,x
    sta RUNADR+1
LOAD_RELOCATABLE_BYTE:
    lda RECLEN
    cmp LCOUNT
    beq LOAD_RELOCATABLE_RECORD
    jsr LOAD_GET_BYTE
    ldy #LOAD_ENDED_EARLY
    bcs LOAD_RELOCATABLE_DONE
    jsr LOAD_CALL_ROUTINE
    inc LCOUNT
    bne LOAD_RELOCATABLE_BYTE       ; always: a record has at most 255 bytes
LOAD_RELOCATABLE_DONE:
    rts

; The end record: its length tells what its two bytes are, 0 for no run address, 1 for a fixed one, and more for one
; relative to the program's start.
LOAD_END_RECORD:
    jsr LOAD_GET_BYTE
    ldy #LOAD_ENDED_EARLY
    bcs LOAD_END_DONE
    sta RUNADR
    jsr LOAD_GET_BYTE
    ldy #LOAD_ENDED_EARLY
    bcs LOAD_END_DONE
    sta RUNADR+1
    lda RECLEN
    cmp #1
    beq LOAD_END_SUCCESS
    bcc LOAD_END_NO_RUN
    clc
    lda RUNADR
    adc LOADAD
    tay
    lda RUNADR+1
    adc LOADAD+1
LOAD_END_RUN:
    sty RUNADR
    sta RUNADR+1
LOAD_END_SUCCESS:
    ldy #SUCCES
LOAD_END_DONE:
    rts
LOAD_END_NO_RUN:
    ldy #$00
    lda #$00
    beq LOAD_END_RUN                ; always

;; Gets the file's next byte, through GBYTEA.
;; Out: A = the byte, carry = set at the end of the file
LOAD_GET_BYTE:
    jmp (GBYTEA)

;; Runs the record type's routine for the byte in A, through RUNADR, which holds the run address only at the end.
LOAD_CALL_ROUTINE:
    jmp (RUNADR)

;; Takes a byte of a text record: its address first, low byte then high, then the bytes to store.
;;
;; With the address in, it relocates it into NEWADR, notes the address after the record's last byte in HIUSED or ZHIUSE
;; when it is the highest yet, and gives up when that address, outside zero page, reaches
;; MEMTOP.
;; In: A = the byte, LCOUNT = its number in the record, HIBYTE = the record's type
;; Uses: A, X, Y, LTEMP
;; Errors: Y = LOAD_NO_ROOM, returning to <LOAD_RELOCATABLE>'s caller
LOAD_TEXT:
    ldy LCOUNT
    cpy #1
    beq LOAD_TEXT_HIGH
    bcs LOAD_TEXT_STORE
    sta RELADR
    sta NEWADR
    bcc LOAD_TEXT_DONE              ; always
LOAD_TEXT_HIGH:
    sta RELADR+1
    sta NEWADR+1
    ldx #0
    lda HIBYTE
    beq LOAD_TEXT_RELOCATE          ; outside zero page: add LOADAD
    cmp #LOAD_ABSOLUTE_TEXT
    beq LOAD_TEXT_END               ; at a fixed address: X = 0, counted in HIUSED
    ldx #LOAD_ZERO_PAGE
LOAD_TEXT_RELOCATE:
    clc
    lda RELADR
    adc LOADAD,x
    sta NEWADR
    lda RELADR+1
    adc LOADAD+1,x
    sta NEWADR+1
LOAD_TEXT_END:
    clc                             ; Y, A = the address after the record's last byte
    lda NEWADR
    adc RECLEN
    pha
    lda #$00
    adc NEWADR+1
    tay
    pla
    sec
    sbc #LOAD_ADDRESS_SIZE
    bcs LOAD_TEXT_HIGHEST
    dey
LOAD_TEXT_HIGHEST:
    pha
    tya
    cmp HIUSED+1,x
    pla
    bcc LOAD_TEXT_CHECK_ROOM
    bne LOAD_TEXT_NEW_HIGHEST
    cmp HIUSED,x
    bcc LOAD_TEXT_CHECK_ROOM
LOAD_TEXT_NEW_HIGHEST:
    sta HIUSED,x
    pha
    tya
    sta HIUSED+1,x
    pla
LOAD_TEXT_CHECK_ROOM:
    ldx HIBYTE
    cpx #LOAD_ZERO_PAGE_TEXT
    beq LOAD_TEXT_DONE
    cpy MEMTOP+1
    bcc LOAD_TEXT_DONE
    bne LOAD_TEXT_NO_ROOM
    cmp MEMTOP
    bcc LOAD_TEXT_DONE
LOAD_TEXT_NO_ROOM:
    pla                             ; drop the return to the loader, to return to its caller
    pla
    ldy #LOAD_NO_ROOM
LOAD_TEXT_DONE:
    rts
LOAD_TEXT_STORE:
    sec
    pha
    lda LCOUNT
    sbc #LOAD_ADDRESS_SIZE
    clc
    adc NEWADR
    sta LTEMP
    lda #$00
    adc NEWADR+1
    sta LTEMP+1
    pla
    ldy #0
    sta (LTEMP),y
    jmp LOAD_TEXT_DONE

;; Relocates a word: adds LOADAD to the word at an offset in the last text record.
;; In: A = the offset
;; Uses: A, Y, LTEMP
LOAD_WORD_FIXUP:
    clc
    adc NEWADR
    sta LTEMP
    lda #$00
    adc NEWADR+1
    sta LTEMP+1
    ldy #0
    lda (LTEMP),y
    clc
    adc LOADAD
    sta (LTEMP),y
    inc LTEMP                       ; INC keeps the carry
    bne LOAD_WORD_FIXUP_HIGH
    inc LTEMP+1
LOAD_WORD_FIXUP_HIGH:
    lda (LTEMP),y
    adc LOADAD+1
    sta (LTEMP),y
    rts

;; Relocates a low byte: adds the low byte of LOADAD, or of ZLOADA for types $04 and $05, to the byte at an offset in
;; the last text record.
;; In: A = the offset, HIBYTE = the record's type
;; Uses: A, X, Y, LTEMP
LOAD_LOW_FIXUP:
    ldx #0
    ldy HIBYTE
    cpy #LOAD_ZERO_PAGE_LOW
    bcc LOAD_LOW_FIXUP_ADD
    ldx #LOAD_ZERO_PAGE
LOAD_LOW_FIXUP_ADD:
    clc
    adc NEWADR
    sta LTEMP
    lda #$00
    adc NEWADR+1
    sta LTEMP+1
    ldy #0
    lda (LTEMP),y
    clc
    adc LOADAD,x
    sta (LTEMP),y
    rts

;; Relocates a high byte, from a pair of bytes: the high byte's offset in the last text record, then the low byte that
;; goes with it, which may carry when LOADAD is added.
;; In: A = the byte, LCOUNT = its number in the record, HIBYTE = the high byte, between the pair's two
;; Uses: A, Y, LTEMP, HIBYTE
LOAD_HIGH_FIXUP:
    pha
    lda LCOUNT
    ror A
    pla
    bcs LOAD_HIGH_FIXUP_LOW         ; the pair's second byte
    clc
    adc NEWADR
    sta LTEMP
    lda #$00
    adc NEWADR+1
    sta LTEMP+1
    ldy #0
    lda (LTEMP),y
    sta HIBYTE
LOAD_HIGH_FIXUP_DONE:
    rts
LOAD_HIGH_FIXUP_LOW:
    clc
    adc LOADAD
    lda #$00
    adc LOADAD+1
    adc HIBYTE
    ldy #0
    sta (LTEMP),y
    beq LOAD_HIGH_FIXUP_DONE        ; always: LDY cleared it

;; The routines for the bytes of each type of record, $00 to $0B; the loader handles $0B itself before it looks here.
;; See: <LOAD_RELOCATABLE>
LOAD_ROUTINES:
    .word LOAD_TEXT                 ; $00: text outside zero page
    .word LOAD_TEXT                 ; $01: text in zero page
    .word LOAD_LOW_FIXUP            ; $02: low bytes
    .word LOAD_LOW_FIXUP            ; $03: low bytes
    .word LOAD_LOW_FIXUP            ; $04: zero-page addresses
    .word LOAD_LOW_FIXUP            ; $05: zero-page addresses
    .word LOAD_WORD_FIXUP           ; $06: words
    .word LOAD_WORD_FIXUP           ; $07: words
    .word LOAD_HIGH_FIXUP           ; $08: high bytes
    .word LOAD_HIGH_FIXUP           ; $09: high bytes
    .word LOAD_TEXT                 ; $0A: text at a fixed address
    .word LOAD_END_RECORD           ; $0B: the end
