;; THE ROM'S CHECKSUMS, THE SECOND HALF'S IDENTITY AND THE 6502'S VECTORS ($FF73-$FFFF)
;;
;; The checks of the ROM against its two checksums, at power-up and in the self-test's memory test, and the bytes at the
;; end of the ROM: the second half's identity, its checksum, and the 6502's vectors.

CHECKSUM_SUM = $8B                  ;; the sum of the bytes so far (2 bytes)
CHECKSUM_POINTER = $9E              ;; the next byte to add (2 bytes)
CHECKSUM_END = $A0                  ;; the address after the range's last byte (2 bytes)
CHECKSUM_RANGE_SIZE = 4             ;; the bytes in one of <CHECKSUM_RANGES>

;; Checks the first half of the ROM: $C002-$CFFF, the self-test, which must be in, and the floating point package.
;; Out: carry = set when the checksum is wrong
;; Uses: A, X, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
;; See: <ROM_1_CHECKSUM>
CHECKSUM_ROM_1:
    ldx #0
    stx CHECKSUM_SUM
    stx CHECKSUM_SUM+1
CHECKSUM_ROM_1_LOOP:
    jsr CHECKSUM_RANGE
    cpx #CHECKSUM_ROM_2_RANGES - CHECKSUM_RANGES
    bne CHECKSUM_ROM_1_LOOP
    lda ROM_1_CHECKSUM
    ldx ROM_1_CHECKSUM+1
CHECKSUM_COMPARE:
    cmp CHECKSUM_SUM
    bne CHECKSUM_BAD
    cpx CHECKSUM_SUM+1
    bne CHECKSUM_BAD
    clc
    rts
CHECKSUM_BAD:
    sec
    rts

;; Checks the second half of the ROM: $E000-$FFFF, but for its checksum.
;; Out: carry = set when the checksum is wrong
;; Uses: A, X, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
;; See: <ROM_2_CHECKSUM>
CHECKSUM_ROM_2:
    ldx #0
    stx CHECKSUM_SUM
    stx CHECKSUM_SUM+1
    ldx #CHECKSUM_ROM_2_RANGES - CHECKSUM_RANGES
    jsr CHECKSUM_RANGE
    jsr CHECKSUM_RANGE
    lda ROM_2_CHECKSUM
    ldx ROM_2_CHECKSUM+1
    jmp CHECKSUM_COMPARE

;; Adds the bytes of a range to the sum.
;; In: X = the range's offset in <CHECKSUM_RANGES>
;; Out: X = the next range's
;; Uses: A, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
CHECKSUM_RANGE:
    ldy #0
CHECKSUM_RANGE_ADDRESSES:
    lda CHECKSUM_RANGES,x
    sta a:CHECKSUM_POINTER,y
    inx
    iny
    cpy #CHECKSUM_RANGE_SIZE
    bne CHECKSUM_RANGE_ADDRESSES
    ldy #0
CHECKSUM_RANGE_LOOP:
    clc
    lda (CHECKSUM_POINTER),y
    adc CHECKSUM_SUM
    sta CHECKSUM_SUM
    bcc CHECKSUM_RANGE_NEXT
    inc CHECKSUM_SUM+1
CHECKSUM_RANGE_NEXT:
    inc CHECKSUM_POINTER
    bne CHECKSUM_RANGE_TEST
    inc CHECKSUM_POINTER+1
CHECKSUM_RANGE_TEST:
    lda CHECKSUM_POINTER
    cmp CHECKSUM_END
    bne CHECKSUM_RANGE_LOOP
    lda CHECKSUM_POINTER+1
    cmp CHECKSUM_END+1
    bne CHECKSUM_RANGE_LOOP
    rts

;; The ranges <CHECKSUM_ROM_1> adds up, each a first byte and the byte after the last.
CHECKSUM_RANGES:
    .word ROM_1_IDENTITY, $D000
    .word $5000, $5800              ; the self-test
    .word $D800, $E000

;; The ranges <CHECKSUM_ROM_2> adds up. The second ends past $FFFF, at 0.
CHECKSUM_ROM_2_RANGES:
    .word $E000, ROM_2_CHECKSUM
    .word CPU_VECTORS, $0000

.if (VERSION = VERSION_600XL) | OS_1200XL
    .res 8, $00                     ; unused
.else
    .res 3, $00                     ; unused
.endif

;; The second half's identity: the date (day, month and year, in BCD), an option byte, the part number (two letters
;; and six BCD digits) and the revision, the build's VERSION.
;; See: <ROM_1_IDENTITY>
ROM_2_IDENTITY:
    .byte ROM_DAY, ROM_MONTH, ROM_YEAR
.if OS_1200XL
    .byte $01                       ; the option byte
.else
    .byte $02                       ; the option byte
.endif
.if OS_1200XL
    .byte "AA", $00, $00, ROM_PART
.else
    .byte "BB", $00, $00, ROM_PART
.endif
    .byte VERSION

;; The checksum of the ROM's second half, which <CHECKSUM_ROM_2> compares: the 16-bit sum of the bytes of $E000-$FFF7
;; and $FFFA-$FFFF.
ROM_2_CHECKSUM:
    .assert ROM_2_CHECKSUM = $FFF8, "The checksum is at $FFF8."
    .word ROM_2_SUM

;; The 6502's vectors: NMI, reset and IRQ.
;; See: <NMI_HANDLER>, <RESET>, <IRQ_ENTRY>
CPU_VECTORS:
    .assert CPU_VECTORS = $FFFA, "The 6502's vectors are at $FFFA."
    .word NMI_HANDLER               ; NMI: the display list interrupt and the vertical blank
    .word RESET                     ; reset: the power and the RESET key
    .word IRQ_ENTRY                 ; IRQ and BRK
