; Writing and verifying a track. Included by Fmtd1.asm.

;; Writes a track's sixteen sectors and verifies them, rewriting it up to <DCB_TRKRETRY> times.
;;
;; The first write leaves 128 self-sync nibbles before sector 0, more than any gap, so that the whole track is
;; erased; the other gaps get NSYNC. The verify waits out the gap after sector 15, then expects sector 0's address
;; field: when another sector comes first, the gaps were too large for the drive's speed, so NSYNC shrinks by one and
;; the track is written again. It then reads every sector's data field, each once. A rewrite starts just after sector
;; 15, to put sector 0 back where it was. Capping the rewrites keeps the track from creeping round the disk, which
;; could move a bad spot out of a gap and into a sector.
;;
;; Releases before 1.30 don't cap the rewrites. NSYNC shrinks by two while it is over <GOODSYNC> and by one from there,
;; and once more by two after track 0 is good, unless it is under GOODSYNC by then.
;; In: TRK = the track, NSYNC = the gap's self-sync nibbles, the head on the track, the sector image encoded
;; Out: carry = set if the disk is write-protected, the track won't verify, or NSYNC fell below the least there can be,
;;   NSYNC = the gap that fit
;; Uses: A, X, Y, NSECT, RETRYCNT, TRKRETRY (1.30), FOUND
WT16:
    .if VERSION >= 130
    lda a:DCB_TRKRETRY
    sta TRKRETRY

;; Writes the track from sector 0, with a 128-nibble gap before it.
WTRETRY:
    ldy #128
    lda #$00
    sta NSECT
    jmp WSECT0
    .else
    lda #$00
    sta NSECT
    ldy #128
    bne WSECT0
    .endif

;; Writes the next sector, with a gap of NSYNC self-sync nibbles.
WSECT:
    ldy NSYNC
WSECT0:
    ldx #$60
    jsr WADR16
    bcc WSECT0_010
    jmp WEXIT2                          ; write-protected
WSECT0_010:
    ldx #$60
    jsr WRITE16
    bcc WSECT0_020
    jmp WEXIT2                          ; write-protected
WSECT0_020:
    inc NSECT
    lda NSECT
    cmp #16
    bcc WSECT
    ldy #16-$01                         ; verify: sixteen sectors to find
    sty NSECT
    .if VERSION >= 130
    lda a:DCB_SECTRETRY
    .else
    lda #MAXSECTRETRY
    .endif
    sta RETRYCNT

;; Marks every sector not found yet: <FOUND> gets the retry count, which is positive.
CLRFOUND:
    sta a:FOUND,y
    dey
    bpl CLRFOUND
    .if VERSION >= 130
    lda NSYNC
    sec
    sbc #$05                            ; two nibbles have passed, and five are left for the read to sync
    tay
    .else
    ldy NSYNC
    .endif

;; Waits 40 cycles, or 50 before 1.30, for each self-sync nibble of the gap after sector 15, so that a gap too small to
;; be found shows.
S0DELAY:
    jsr WEXIT2
    jsr WEXIT2
    .if VERSION >= 130
    pha
    pla
    nop
    nop
    .else
    jsr WEXIT2
    pha
    pla
    nop
    .endif
    dey
    bne S0DELAY
    ldx #$60
    jsr RDADR16
    bcs REWRITE
    lda SECT
    beq VDATA                           ; sector 0 came first
    .if VERSION >= 130
    dec NSYNC                           ; the gaps are too large: shrink them
    lda NSYNC
    cmp a:DCB_MINSYNC
    .else
    lda #GOODSYNC                       ; the gaps are too large: shrink them, by 2 while over GOODSYNC
    cmp NSYNC
    lda NSYNC
    sbc #$01
    sta NSYNC
    cmp #MINSYNC
    .endif
    bcs REWRITE
    sec                                 ; too small: the drive is too fast (before 1.30, a failure like any other)
    rts

;; Reads the next address field, to verify its sector.
VSECT:
    ldx #$60
    jsr RDADR16
    bcs VERR1

;; Reads a sector's data field and marks the sector found, until all sixteen are.
VDATA:
    ldx #$60
    jsr READ16
.if VERSION >= 130
    bcs VERR1
    ldy SECT
    lda a:FOUND,y
    bmi VERR1                           ; found already
    lda #$FF
    sta a:FOUND,y
    dec NSECT
    bpl VSECT

;; Returns: the track is good.
;; Out: carry = clear
WEXIT1:
    clc
    rts

;; Counts a failed read: retries while reads are left, then rewrites the track while rewrites are left.
VERR1:
    dec RETRYCNT
    bne VSECT
    dec TRKRETRY
    bne REWRITE
    sec                                 ; the track won't verify
    rts

;; Finds sector 15, to rewrite the track starting just after it.
REWRITE:
    lda a:DCB_SECTRETRY
    asl a
    sta RETRYCNT

;; Reads address fields until sector 15's.
S15LOC:
    ldx #$60
    jsr RDADR16
    bcs NOTS15
    lda SECT
    cmp #15
    beq PASS15
NOTS15:
    dec RETRYCNT
    bne S15LOC
    sec                                 ; sector 15 wasn't found

;; Returns; also 12 cycles of delay when called.
WEXIT2:
    rts

;; Waits while most of sector 15's data field passes, then writes the track again.
PASS15:
    ldx #<(342-128)

;; Waits 32 cycles a pass.
VFYDELAY:
    jsr WEXIT2
    jsr WEXIT2
    bit $00
    dex
    bne VFYDELAY
    jmp WTRETRY
.else
    bcc VFOUND

;; Counts a failed read: retries while reads are left, then rewrites the track.
VERR1:
    dec RETRYCNT
    bne VSECT

;; Finds sector 15 and reads it, to rewrite the track starting just after it.
REWRITE:
    ldx #$60
    jsr RDADR16
    bcs NOTS15
    lda SECT
    cmp #15
    bne NOTS15
    ldx #$60
    jsr READ16
    bcs NOTS15
    jmp WT16
NOTS15:
    dec RETRYCNT
    bne REWRITE
    sec                                 ; sector 15 wasn't found

;; Returns; also 12 cycles of delay when called.
WEXIT2:
    rts

;; Marks the sector found, and reads on until all sixteen are. After track 0 it shrinks the gap by two, unless it is
;; under <GOODSYNC>.
;; Out: carry = clear when all sixteen are found
VFOUND:
    ldy SECT
    lda a:FOUND,y
    bmi VERR1                           ; found already
    lda #$FF
    sta a:FOUND,y
    dec NSECT
    bpl VSECT
    lda TRK
    bne WEXIT1
    lda NSYNC
    cmp #GOODSYNC
    bcc WEXIT2
    dec NSYNC
    dec NSYNC

;; Returns: the track is good.
;; Out: carry = clear
WEXIT1:
    clc
    rts
.endif
