;; A LOADED HANDLER'S CHECKSUM ($CBF1-$CBFF)
;;
;; The check of the header of a peripheral's handler, which PeripheralHandlers.asm loads. It follows the self-test's
;; texts; in the 1200XL's revision 10 it is among the peripheral handlers' routines.

;; Adds up a handler's header, its first 18 bytes, for the checksum that the header keeps at $0F.
;; In: ZCHAIN = the handler
;; Out: A = the ones' complement of the sum with its last carry, 0 when the header is good; the zero flag as A
;; Uses: Y
;; Keeps: X
;; See: <HANDLER_FIND>, <HANDLER_RESERVE>
HANDLER_CHECKSUM:
    ldy #HANDLER_LINK-1
    lda #$00
    clc
HANDLER_CHECKSUM_LOOP:
    adc (ZCHAIN),y
    dey
    bpl HANDLER_CHECKSUM_LOOP
    adc #$00
    eor #$FF
    rts
