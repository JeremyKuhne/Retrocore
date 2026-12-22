;; REVISION 3'S TEST OF THE RAM
;;
;; The self-test's test of the RAM in revision 3, which tests the 130XE's extra memory too, in the row of marks that the
;; other revisions leave empty. It fills a page with rising bytes and then with their complements, reading each back
;; after a wait of a quarter of a second, where the others use 256 patterns and no wait. It doesn't use the 1200XL's
;; lights, whose bits choose the extra memory's bank here.
;;
;; The test of a bad block stops at its bad page and leaves SELF_TEST_POINTER there, so each block after it tests that
;; page again and gets a bad mark too. The pointer then never reaches RAMSIZ, so the pass doesn't end, and only HELP or
;; RESET leaves the test.

PORTB_MAIN_RAM = %00010000          ;; PORTB's bit that is 0 with one of the 130XE's extra banks at $4000 for the 6502
SELF_TEST_BANK_WINDOW = $4000       ;; where the bank shows
SELF_TEST_BANK_BLOCKS = 16          ;; the 1K blocks in a bank
SELF_TEST_BANKS = 4                 ;; the banks it means to test
SELF_TEST_BANK_MARKS = $18          ;; the first bank's mark, in <SELF_TEST_RAM_BAR>; the others are two bytes apart
SELF_TEST_SETTLE = 15               ;; <SELF_TEST_WAIT>'s count between writing a page and reading it

SELF_TEST_MEMORY_RAM:
    lda PORTB
    ora #PORTB_MAIN_RAM
    sta PORTB
    lda #$C0                        ; the left half of the first byte
    sta SELF_TEST_NIBBLE
    lda #$00
    sta SELF_TEST_MARK
    sta SELF_TEST_POINTER
    sta SELF_TEST_POINTER+1
    sta SELF_TEST_BLOCK
SELF_TEST_MEMORY_BLOCK:
    ldx SELF_TEST_MARK
    lda SELF_TEST_RAM_BAR,x
    and SELF_TEST_NIBBLE
    cmp #SELF_TEST_BLOCK_BAD & $F0
    beq SELF_TEST_MEMORY_NEXT
    cmp #SELF_TEST_BLOCK_BAD & $0F
    beq SELF_TEST_MEMORY_NEXT
    lda #SELF_TEST_BLOCK_TESTING
    jsr SELF_TEST_SET_MARK
    lda #1
    jsr SELF_TEST_TEST_BLOCKS
    beq SELF_TEST_MEMORY_GOOD
    jsr SELF_TEST_WAIT_SECOND
    lda #SELF_TEST_BLOCK_BAD
    jsr SELF_TEST_SET_MARK
    jmp SELF_TEST_MEMORY_NEXT
SELF_TEST_MEMORY_GOOD:
    lda #SELF_TEST_BLOCK_GOOD
    jsr SELF_TEST_SET_MARK
SELF_TEST_MEMORY_NEXT:
    lda SELF_TEST_NIBBLE
    bpl SELF_TEST_MEMORY_LEFT
    lda #$0C
    sta SELF_TEST_NIBBLE
    bne SELF_TEST_MEMORY_ADVANCE    ; always
SELF_TEST_MEMORY_LEFT:
    lda #$C0
    sta SELF_TEST_NIBBLE
    inc SELF_TEST_MARK
SELF_TEST_MEMORY_ADVANCE:
    lda SELF_TEST_POINTER+1
    cmp RAMSIZ
    bne SELF_TEST_MEMORY_BLOCK

; The extra memory. It is there when a byte written to a bank leaves the main RAM's as it was.
    lda PORTB
    sta SELF_TEST_BANK_WINDOW
    and #~PORTB_MAIN_RAM & $FF
    sta PORTB
    sta SELF_TEST_BANK_WINDOW
    ora #PORTB_MAIN_RAM
    sta PORTB
    lda SELF_TEST_BANK_WINDOW
    cmp PORTB
    bne SELF_TEST_MEMORY_PASSED     ; none
    lda #SELF_TEST_BANK_MARKS
    sta SELF_TEST_MARK
    lda #$FF                        ; a whole byte to a mark
    sta SELF_TEST_NIBBLE
    lda #0
    sta SELF_TEST_BANK
SELF_TEST_MEMORY_BANK:
    lda PORTB
    and #~(PORTB_MAIN_RAM | PORTB_LED_1 | PORTB_LED_2) & $FF
    ldx SELF_TEST_BANK
    ora SELF_TEST_BANK_BITS,x
    sta PORTB
    lda #>SELF_TEST_BANK_WINDOW
    sta SELF_TEST_POINTER+1
    sta SELF_TEST_BLOCK
    ldx SELF_TEST_MARK
    lda SELF_TEST_RAM_BAR,x
    cmp #SELF_TEST_BAD
    beq SELF_TEST_MEMORY_SHOW_BANK  ; bad already
    lda #SELF_TEST_TESTING
    jsr SELF_TEST_SET_MARK
    lda #SELF_TEST_BANK_BLOCKS
    jsr SELF_TEST_TEST_BLOCKS
    beq SELF_TEST_MEMORY_BANK_GOOD
    lda #SELF_TEST_BAD
    bne SELF_TEST_MEMORY_SHOW_BANK  ; always
SELF_TEST_MEMORY_BANK_GOOD:
    lda #SELF_TEST_GOOD
SELF_TEST_MEMORY_SHOW_BANK:
    jsr SELF_TEST_SET_MARK
    inc SELF_TEST_MARK
    inc SELF_TEST_MARK
    inc SELF_TEST_BANK
    lda SELF_TEST_BANK
    cmp #SELF_TEST_BANKS
    bne SELF_TEST_MEMORY_BANK
SELF_TEST_MEMORY_PASSED:
    lda SELF_TEST_ALL
    bne SELF_TEST_MEMORY_DONE
    jmp SELF_TEST_MEMORY_PASS
SELF_TEST_MEMORY_DONE:
    jsr SELF_TEST_WAIT_LONG
    jmp SELF_TEST_AUDIO

;; What <SELF_TEST_MEMORY_RAM> puts in PORTB for each bank. The bank's number is in bits 2 and 3, but these are one bit
;; too low, so it tests banks 0 and 1 twice each and never 2 or 3.
SELF_TEST_BANK_BITS:
    .byte 0 << 1, 1 << 1, 2 << 1, 3 << 1

;; A byte with bit 6 set, for a BIT to set the overflow flag, which no instruction does by itself.
SELF_TEST_OVERFLOW:
    .byte $FF

;; Tests blocks of 1K of the RAM: fills each page with rising bytes and reads it back, then with their complements. The
;; blocks that hold zero page and the stack, the screen and the self-test's own ROM only wait and pass.
;; In: A = the blocks to test, SELF_TEST_POINTER = the first
;; Out: zero = set when they are good, SELF_TEST_POINTER = after them, or at the first bad page
;; Uses: A, X, Y, SELF_TEST_BLOCK, SELF_TEST_PAGES
SELF_TEST_TEST_BLOCKS:
    sta SELF_TEST_BLOCK             ; the blocks left
SELF_TEST_TEST_BLOCK:
    ldx #SELF_TEST_SKIPPED_COUNT-1
SELF_TEST_TEST_SKIPPED:
    lda SELF_TEST_SKIPPED_BLOCKS,x
    cmp SELF_TEST_POINTER+1
    beq SELF_TEST_TEST_SKIP
    dex
    bpl SELF_TEST_TEST_SKIPPED
    lda #4
    sta SELF_TEST_PAGES
SELF_TEST_TEST_PAGE:
    bit SELF_TEST_OVERFLOW          ; overflow = set for rising bytes, clear for their complements
SELF_TEST_TEST_PATTERN:
    ldy #0
SELF_TEST_TEST_WRITE:
    tya
    bvs SELF_TEST_TEST_STORE
    eor #$FF
SELF_TEST_TEST_STORE:
    sta (SELF_TEST_POINTER),y
    iny
    bne SELF_TEST_TEST_WRITE
    ldx #SELF_TEST_SETTLE
    jsr SELF_TEST_WAIT
SELF_TEST_TEST_READ:
    tya
    bvs SELF_TEST_TEST_COMPARE
    eor #$FF
SELF_TEST_TEST_COMPARE:
    cmp (SELF_TEST_POINTER),y
    bne SELF_TEST_TEST_DONE
    iny
    bne SELF_TEST_TEST_READ
    bvc SELF_TEST_TEST_NEXT_PAGE
    clv
    bvc SELF_TEST_TEST_PATTERN      ; always
SELF_TEST_TEST_SKIP:
    jsr SELF_TEST_WAIT_LONG
    lda SELF_TEST_POINTER+1
    clc
    adc #4
    sta SELF_TEST_POINTER+1
    bne SELF_TEST_TEST_NEXT         ; always
SELF_TEST_TEST_NEXT_PAGE:
    inc SELF_TEST_POINTER+1
    dec SELF_TEST_PAGES
    bne SELF_TEST_TEST_PAGE
SELF_TEST_TEST_NEXT:
    dec SELF_TEST_BLOCK
    bne SELF_TEST_TEST_BLOCK
SELF_TEST_TEST_DONE:
    rts

;; The first pages of the blocks the memory test leaves alone: zero page and the stack's, the self-test's ROM's two, and
;; the screen's.
SELF_TEST_SKIPPED_BLOCKS:
    .byte $00
    .byte $50, $54
    .byte >SELF_TEST_SCREEN
SELF_TEST_SKIPPED_COUNT = * - SELF_TEST_SKIPPED_BLOCKS ;; the entries in <SELF_TEST_SKIPPED_BLOCKS>
