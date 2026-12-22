;; THE SECOND HALF'S IDENTITY AND THE 6502'S VECTORS ($FFEE-$FFFF)
;;
;; The bytes at the end of the ROM: the second half's identity, its checksum, and the 6502's vectors.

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
