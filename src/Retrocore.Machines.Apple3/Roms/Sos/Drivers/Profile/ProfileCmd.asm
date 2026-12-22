;; The rest of the ProFile handshakes (<SNDCMD>), the same in both ProFile drivers' sources: the waits, commands,
;; status and the card's lines.

;; Waits for BSY high, about half a second at most.
;; Out: carry = set on a timeout, X = the slot times 16
;; Uses: A, Y
WAITBSYHI:
    ldy #$00
    sty TIMOUT
    clc
    ldx a:SLOTX
ALOOP:
    lda BUSY,x
    bpl BSYHIRET
    dey
    bne ALOOP
    dec TIMOUT
    bne ALOOP
    sec
BSYHIRET:
    rts

;; Waits for BSY low, the ProFile ready, about half a second at most, or 16 times longer when <LONGWAIT> is set.
;; Out: carry = set on a timeout, X = the slot times 16
;; Uses: A, Y
WAITBSYLO:
    ldy #$01
    lda a:LONGWAIT
    beq @L10
    ldy #$10
@L10:
    sty a:WAITTIME
    ldy #$00
    sty TIMOUT
    clc
    ldx a:SLOTX
BLOOP:
    lda BUSY,x
    bmi BSYLORET
    dey
    bne BLOOP
    dec TIMOUT
    bne BLOOP
    dec a:WAITTIME
    bne BLOOP
    sec
BSYLORET:
    rts

;; Sends the six command bytes: the command, the block number, the retry count and the sparing threshold.
;; In: X = the slot times 16
;; Out: carry = set on a parity error
;; Uses: A, X, Y
SND_CMDBYTES:
    jsr SETUPWRITE
    lda a:Z8CMD
    sta WR_PORT,x
    lda a:MSBLOCK
    sta WR_PORT,x
    lda BLOCKHI
    sta WR_PORT,x
    lda BLOCKLO
    sta WR_PORT,x
    lda RTRYCNT
    sta WR_PORT,x
    lda RTRYTHRESH
    sta WR_PORT,x
    jsr SETUPREAD
    jsr CHKPARITY
    rts

;; Reads the ProFile's four status bytes into <STATUS1>-<STATUS4>, the driver's flags ORed into the third.
;; Out: A = the first status byte, negative = its bit 7, carry = set on a parity error
;; Uses: A, X
;; Keeps: Y
GETSTAT:
    ldx a:SLOTX
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    lda RD_PORT,x
    sta a:STATUS1
    lda RD_PORT,x
    sta a:STATUS2
    lda RD_PORT,x
    pha
    lda RD_PORT,x
    sta a:STATUS4
    jsr CHKPARITY
    pla
    ora a:PARITY_ERR
    ora a:BAD_RESPONSE
    ora a:RESET_FLAG
    sta a:STATUS3
    lda a:STATUS1
    rts

;; Checks for a parity error, records one in <PARITY_ERR> and <STATUS3>, clears it, and returns to 2 MHz.
;; Out: carry = set on a parity error, X = the slot times 16
;; Uses: A
;; Keeps: Y
CHKPARITY:
    ldx a:SLOTX
    lda BUSY,x
    sta CLR_PARITY,x
    asl a
    asl a
    bcc @L10
    lda #$01
    sta a:PARITY_ERR
    ora a:STATUS3
    sta a:STATUS3
@L10:
    jmp S2M

;; Sets the card up to write to the ProFile, at 1 MHz.
;; Uses: A, Y
;; Keeps: X
SETUPWRITE:
    ldy #<SETWRT
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    lda (INDRCN),y

;; Sets the card's port to write.
;; Uses: A, Y
;; Keeps: X
SET_WRITEDIR:
    ldy #<RWLO
    lda (INDRCN),y
    rts

;; Sets the card up to read from the ProFile, at 1 MHz.
;; Uses: A, Y
;; Keeps: X
SETUPREAD:
    ldy #<SETRD
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    lda (INDRCN),y
    ldy #<RWHI
    lda (INDRCN),y
    rts

;; Ends a handshake: sends the answer, drops CMD and waits for BSY low.
;; In: A = $55 to go on or $AA to refuse, X = the slot times 16
;; Out: carry = set on a timeout
;; Uses: A, X, Y
BSYACK:
    sta WR_PORT,x
    jsr SET_WRITEDIR
    jsr NTCMDLN1
    jsr WAITBSYLO
    jsr SETUPREAD
    jmp S2M

;; Sets the card up to read and drops CMD.
;; Uses: A, Y
;; Keeps: X
NOTCMDLN:
    jsr SETUPREAD

;; Drops CMD.
;; Uses: A, Y
;; Keeps: X
NTCMDLN1:
    ldy #<NOTCMD
    lda (INDRCN),y
    rts

;; Sets the card up to read and raises CMD.
;; Uses: A, Y
;; Keeps: X
SETCMDLN:
    jsr SETUPREAD
    ldy #<SETCMD
    lda (INDRCN),y
    rts

;; Resets the ProFile with the card's reset line and records the reset in <STATUS3>.
;; Uses: A, Y
;; Keeps: X
RESET_PIPPIN:
    lda #$04
    sta a:RESET_FLAG
    ora a:STATUS3
    sta a:STATUS3
    ldy #<RST
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    lda (INDRCN),y
    ldy #$25
@L10:
    dey
    bne @L10
    ldy #<CLRRST
    lda (INDRCN),y
    jmp S2M
