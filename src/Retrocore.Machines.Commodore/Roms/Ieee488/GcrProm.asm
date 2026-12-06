; retrocore: style=strict
;; COMMODORE 2040 AND 4040: THE GCR PROM, 901467
;;
;; The drives' read/write logic looks bytes up in this 2 KB PROM, both ways, so the controller never encodes or decodes
;; GCR itself. Group code recording writes each 4-bit nibble as a 5-bit code with no more than two 0s in a row, since a
;; 0 is the absence of a flux change and too many in a row lose the clock; ten 1s in a row, which no code pair holds,
;; mark a sync. See docs/Pet.md for the drive.
;;
;; The PROM has eleven address lines and eight data lines. Two of the ten GCR bits are routed around it: writing, bits 7
;; and 2 of the address go straight to the shift register as GCR bits 7 and 2, and reading, bits 7 and 2 of the shift
;; register go straight to the byte's bits 6 and 2. So each entry holds only the bits that need the table.
;;
;; - $000-$3FF, encoding (A10 low): the address is the byte the controller writes to the 6530's port A, its high
;;   nibble on A5-A8 and its low on A0-A3, with A4 the mode (`MODE SEL`). In normal mode the entry is the two nibbles'
;;   codes, ten bits less the two routed around: bits 9 and 8 of the pair in D7 and D6, bits 6 to 3 in D5 to D2, bits
;;   1 and 0 in D1 and D0. In sync mode it is $FF whatever the byte, so its eight bits are 1s; the two routed around are
;;   the byte's bits 6 and 2, so ten 1s need those set too (the controller writes $FF for a sync). A9 is never driven,
;;   so $200-$3FF are 0.
;; - $400-$7FF, decoding (A10 high): the address is the ten bits last shifted in, the high nibble's code on A5-A9 and
;;   the low's on A0-A4. Where both codes are valid the entry holds the byte's bits 7, 5, 4, 3, 1 and 0 in D6, D5, D4,
;;   D2, D1 and D0, with D3 set to say the bits are a good code and D7 set too. Anything else is 0: D3 clear is the
;;   read/write logic's ERROR. One entry is not: the ten bits 1111111101 read $20, D5 alone, and no code reaches it.
;;
;; Assembles byte-identically to 901467, which MAME's `c2040` and `c4040` sets both carry; Dos4040SourceTests pins it
;; by digest.

.cpu Mos6502

; The codes.

;; The code of nibble 0.
GCR_0 = %01010
;; The code of nibble 1.
GCR_1 = %01011
;; The code of nibble 2.
GCR_2 = %10010
;; The code of nibble 3.
GCR_3 = %10011
;; The code of nibble 4.
GCR_4 = %01110
;; The code of nibble 5.
GCR_5 = %01111
;; The code of nibble 6.
GCR_6 = %10110
;; The code of nibble 7.
GCR_7 = %10111
;; The code of nibble 8.
GCR_8 = %01001
;; The code of nibble 9.
GCR_9 = %11001
;; The code of nibble 10.
GCR_10 = %11010
;; The code of nibble 11.
GCR_11 = %11011
;; The code of nibble 12.
GCR_12 = %01101
;; The code of nibble 13.
GCR_13 = %11101
;; The code of nibble 14.
GCR_14 = %11110
;; The code of nibble 15.
GCR_15 = %10101

;; The value in the code tables that marks a 5-bit pattern as no code.
NO_CODE = $FF

;; The address bit that selects decoding.
DECODE = $400

;; The encoding address bit that selects sync mode, in which the PROM gives every bit as a 1.
SYNC_MODE = $10

;; The encoding address bit no line drives.
UNUSED_LINE = $200

;; The entry flag that says the bits read are two good codes: the read/write logic's ERROR is its inverse.
GOOD_CODE = %00001000

;; The flag set in every good decoding entry besides <GOOD_CODE>.
DECODED = %10000000

;; The one decoding entry that holds neither a byte nor 0: ten bits read as 1111111101.
ODD_PATTERN = %1111111101

;; What the PROM holds for <ODD_PATTERN>.
ODD_ENTRY = %00100000

; Each pattern's nibble, NIBBLE_OF_0 to NIBBLE_OF_31: the nibble whose code it is, or NO_CODE.
.repeat 32, pattern
    .set .ident(.sprintf("NIBBLE_OF_%d", pattern)), NO_CODE
.endrepeat
.repeat 16, nibble
    .set .ident(.sprintf("NIBBLE_OF_%d", .ident(.sprintf("GCR_%d", nibble)))), nibble
.endrepeat

;; Encoding: an entry for each byte and mode the controller writes.
EncodeTable:
.repeat $400, address
    .if address & UNUSED_LINE
    .byte 0
    .elseif address & SYNC_MODE
    .byte $FF
    .else
Pair .set (.ident(.sprintf("GCR_%d", (address >> 5) & $0F)) << 5) | .ident(.sprintf("GCR_%d", address & $0F))
    .byte ((Pair >> 2) & %11000000) | ((Pair >> 1) & %00111100) | (Pair & %00000011)
    .endif
.endrepeat

;; Decoding: an entry for each ten bits read.
DecodeTable:
.repeat $400, bits
High .set .ident(.sprintf("NIBBLE_OF_%d", bits >> 5))
Low .set .ident(.sprintf("NIBBLE_OF_%d", bits & %11111))
    .if bits = ODD_PATTERN
    .byte ODD_ENTRY
    .elseif High = NO_CODE || Low = NO_CODE
    .byte 0
    .else
Value .set (High << 4) | Low
    .byte DECODED | ((Value >> 1) & %01000000) | (Value & %00110011) | GOOD_CODE | ((Value >> 1) & %00000100)
    .endif
.endrepeat

.assert DecodeTable - EncodeTable = DECODE, "The decoding half starts at A10."
.assert * - EncodeTable = 2 * DECODE, "The PROM is 2 KB."
