; retrocore: style=strict
;; The table with which the disk drive firmware reads nibbles.

.scope DiskBoot continued

;; Builds <DiskBoot::NibbleValues>, the table that turns a nibble back into its six bits, and sets the buffer's page.
;;
;; It tries each byte from $83 to $FF and gives the next number, from 0, to each that is a valid nibble: one with two
;; adjacent 1 bits and at most one pair of adjacent 0 bits, below bit 7.
;; Out: Y = $7F, one more than the nibbles that the first <DiskBoot::ReadSector> reads before <DiskBoot::Retries> counts
;; down
;; Also: MAKTBL (IICREF84)
.proc MakeReadTranslate
    ldx #$83 - $80
    ldy #0

    ;; Also: TBLLOOP (IICREF84)
    NextNibble:
    stx Scratch
    txa
    asl a
    bit Scratch
    beq NotValid
    ora Scratch
    eor #$FF
    and #$7E

    ;; Shifts out the marks of adjacent 0 bits, and rejects the nibble at a second one.
    ;; Also: TBLLOOP2 (IICREF84)
    CountPairs:
    bcs NotValid
    lsr a
    bne CountPairs
    tya
    sta NibbleValues,x
    iny

    ;; Also: NOPATRN (IICREF84)
    NotValid:
    inx
    bpl NextNibble
    lda #>BootSector
    sta BufferPointer + 1
    ldy #$7F
    rts
.endproc

.endscope
