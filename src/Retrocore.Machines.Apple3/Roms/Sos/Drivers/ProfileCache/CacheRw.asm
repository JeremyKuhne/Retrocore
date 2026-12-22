;; The second part of the cached .PROFILE driver: the cache, the read, write and repeat requests, the data transfer
;; and the ProFile handshake.

; ---------------------------------------------------------------------------------------------------------------------
; A request's blocks
; ---------------------------------------------------------------------------------------------------------------------

;; Checks the block in progress and sets the high byte of its ProFile block number.
;;
;; SOS blocks $FFFE and $FFFF stand for the ProFile's own blocks $FFFFFE and $FFFFFF.
;; In: BLOCKLO/BLOCKHI = the block
;; Out: carry = clear when the block is below <DIB_BLOCK1> or is $FFFE or $FFFF, MSBLOCK = $FF for those two
;; Uses: A
;; Keeps: X, Y
TSTBLKNUM:
    lda #$FF
    sta a:MSBLOCK
    cmp BLOCKHI
    bne @L10
    lda BLOCKLO
    cmp #$FE
    bcc @L10
    clc
    rts
@L10:
    inc a:MSBLOCK
    lda BLOCKLO
    cmp a:DIB_BLOCK1
    lda BLOCKHI
    sbc a:DIB_BLOCK1+$01
    rts

;; Checks a read or write request's blocks, sets the number to move, and makes the first block's check bytes.
;;
;; A zero byte count returns from the caller, the request done. A bad first block reports a bad block number;
;; a byte count that is not a multiple of 512, or that runs past the last block, a bad byte count.
;; In: SOS_BYTES = the byte count, BLOCKLO/BLOCKHI = the first block
;; Out: LENGTH = the number of blocks, CHEKBYTS = the first block's check bytes
;; Uses: A, X, Y
GETBYTES:
    jsr TSTBLKNUM
    bcc @L01
    pla
    pla
    lda #<XBLKNUM
    jsr SYSERR
@L01:
    lda SOS_BYTES
    bne GETB_ERR
    lda SOS_BYTES+$01
    lsr a
    bcs GETB_ERR
    sta a:LENGTH
    bne @L05
    pla
    pla
    rts
@L05:
    ldx BLOCKHI
    ldy BLOCKLO
    sec
    sbc #$01
    clc
    adc BLOCKLO
    sta BLOCKLO
    lda BLOCKHI
    adc #$00
    bcs GETB_ERR
    sta BLOCKHI
    jsr TSTBLKNUM
    stx BLOCKHI
    sty BLOCKLO
    bcs GETB_ERR

;; Makes a block's six check bytes in <CHEKBYTS>.
;; In: X = the block's high byte, Y = its low byte
;; Uses: A
;; Keeps: X, Y
CALCHEK:
    tya
    sta a:CHEKBYTS+$02
    eor #$FF
    sta a:CHEKBYTS+$05
    txa
    sta a:CHEKBYTS+$01
    eor #$FF
    sta a:CHEKBYTS+$04
    lda #$00
    sta a:CHEKBYTS
    lda #$FF
    sta a:CHEKBYTS+$03
    rts
GETB_ERR:
    pla
    pla
    lda #<XBYTECNT
    jsr SYSERR

; ---------------------------------------------------------------------------------------------------------------------
; The cache
; ---------------------------------------------------------------------------------------------------------------------

;; Points <CACHEPTR> at a slot of the cache's memory.
;;
;; The memory must not cross the end of the 64K its X-byte reaches. The address starts again from 0 there, and once a
;; slot starts past the end, the carry this leaves misleads both <FIND_CACHED> and the count of bytes read.
;; In: A = the slot, 0-31
;; Out: CACHEPTR = its address, with the X-byte, carry = clear unless the slot starts past the end
;; Uses: A
SLOT_ADDRESS:
    asl a                               ; 512 bytes to a slot
    adc a:CACHE_ADDR+$01
    sta CACHEPTR+$01
    lda a:CACHE_ADDR
    sta CACHEPTR
    lda a:CACHE_XBYTE
    sta XCACHEPTR
    rts

;; Looks for the block in progress in the cache.
;; In: BLOCKLO/BLOCKHI = the block
;; Out: carry = clear when it is there, CACHEPTR = its slot's address then
;; Uses: A, X, CACHE_SLOT
FIND_CACHED:
    ldx #$FF
@L010:
    inx
    cpx a:CACHE_COUNT
    bcs @L020
    lda a:CACHE_BLOCKLO,x
    cmp BLOCKLO
    bne @L010
    lda a:CACHE_BLOCKHI,x
    cmp BLOCKHI
    bne @L010
    stx CACHE_SLOT
    txa
    jmp SLOT_ADDRESS
@L020:
    rts

;; Copies a block of 512 bytes.
;; In: COPYFROM = the block, COPYTO = where to copy it, each with its X-byte
;; Uses: A, X, Y, COPYFROM+1, COPYTO+1
COPY_BLOCK:
    ldx #$02
@L010:
    ldy #$00
@L020:
    lda (COPYFROM),y
    sta (COPYTO),y
    iny
    bne @L020
    dex
    beq @L030
    inc COPYFROM+$01
    inc COPYTO+$01
    jmp @L010
@L030:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Read request
; ---------------------------------------------------------------------------------------------------------------------

;; Reads the block in progress from the cache: copies it to the buffer and moves the buffer pointer past it.
;;
;; A buffer that starts in the last two pages of its 64K is addressed through the next bank.
;;
;; <ADJ_ADR> can leave the carry set, when it leaves the buffer at page $80 of extended memory. <BLOCK_READ> adds it to
;; the count of bytes read, so that the block counts as 768 bytes.
;; In: CACHEPTR = the block's slot, ADRLO/ADRHI = the buffer
READ_CACHED:
    lda CACHEPTR
    sta COPYFROM
    lda CACHEPTR+$01
    sta COPYFROM+$01
    lda XCACHEPTR
    sta XCOPYFROM
    lda ADRLO
    sta COPYTO
    lda ADRHI
    sta COPYTO+$01
    lda SISADR
    sta XCOPYTO
    lda XCOPYTO                         ; bank 0's own X-byte, $8F, has no next bank
    and #$8F
    cmp #$8F
    beq @L010
    lda COPYTO+$01
    cmp #$FE
    bcc @L010
    sbc #$80
    sta COPYTO+$01
    inc XCOPYTO
@L010:
    jsr COPY_BLOCK
    lda #$FF
    sta a:MVCNT
    jsr ADJ_ADR
    jsr ADJ_ADR
    jmp BLOCK_READ

;; The read request: reads whole blocks from the cache or the ProFile into the caller's buffer.
;;
;; A block that comes from the ProFile goes into the cache too while <CACHE_ADD> says so. It is copied from the buffer.
;; For a buffer that starts past $FE00 in extended memory, the copy runs past the end of the
;; buffer's 64K, so the end of the cached block is wrong. <READ_CACHED> goes through the next bank to avoid that.
;;
;; A parity error retries the block twice. A third, an unanswered handshake, a second refused one, or a second status
;; with bit 7 set resets the ProFile once.
;; In: SOS_BUF = the buffer, SOS_BYTES = the byte count, SOS_BLOCK = the first block, SOS_BYTRD = where to put
;;   the count of bytes read
;; Uses: A, X, Y
;; See: <SNDCMD>, <DATRANS>, <READ_CACHED>
DREAD:
    lda #$00
    tay
    sta (SOS_BYTRD),y
    iny
    sta (SOS_BYTRD),y
    lda SOS_REQCODE
    sta a:PREVCMD
    jsr GETBYTES
    jsr ARBADR
RDBLOCK:
    jsr FIND_CACHED
    bcc READ_CACHED
    lda ADRLO                           ; where the block goes, to copy it from there
    sta COPYFROM
    lda ADRHI
    sta COPYFROM+$01
    lda SISADR
    sta XCOPYFROM
    lda #$02
    sta BLK_RTRYCNT
RPAR_RETRY:
    lda #$00
    sta a:DATDIR
    sta CMD_RTRYCNT
    lda #$0A
    sta RTRYCNT
    lda #$03
    sta RTRYTHRESH
    jsr TSTBLKNUM
    bcc RCOM_RETRY
    lda #<XBLKNUM
    jsr SYSERR
RCOM_RETRY:
    ldx #<WDGTRD
    stx a:LONGWAIT
    stx a:Z8CMD
    inx
    stx RSPNS
    jsr SNDCMD
    bcc @L70
    jmp DR_ERR1
@L70:
    bne RCOM_RETRY
    jsr SND_CMDBYTES
    bcs RDRETRY
    lda #$FF
    sta a:LONGWAIT
    lda #$02
    sta RSPNS
    jsr SNDCMD
    bcs DR_ERR1
    bne RCOM_RETRY
    jsr GETSTAT
    bcs RDRETRY
    bpl @L10
    inc a:COUNTR
    beq RCOM_RETRY
    bne DR_ERR1
@L10:
    jsr DATRANS
    bcs RDRETRY
    lda a:STATUS1
    and #$01
    bne LDAXIO
    lda a:STATUS2
    and #$58
    bne LDAXIO
    lda a:CACHE_ADDR+$01                ; into the cache too?
    beq BLOCK_READ
    lda a:CACHE_ADD
    beq BLOCK_READ
    dec a:CACHE_ADD
    lda a:CACHE_COUNT
    jsr SLOT_ADDRESS
    ldy a:CACHE_COUNT
    lda BLOCKLO
    sta a:CACHE_BLOCKLO,y
    lda BLOCKHI
    sta a:CACHE_BLOCKHI,y
    jsr COPY_TO_CACHE
    inc a:CACHE_COUNT
BLOCK_READ:
    lda #$02
    ldy #$01
    adc (SOS_BYTRD),y
    sta (SOS_BYTRD),y
    jsr TSTMORE
    beq GOODEXIT
    jmp RDBLOCK
RDRETRY:
    jsr RSTORADR
    dec BLK_RTRYCNT
    bmi DR_ERR1
    jmp RPAR_RETRY
DR_ERR1:
    inc a:PIPPIN_RESET
    bne @L10
    lda #$00
    sta CMD_RTRYCNT
    jsr RESET_PIPPIN
    jmp RCOM_RETRY
@L10:
    jsr NOTCMDLN
LDAXIO:
    lda #<XIOERROR
    bne BADEXIT

;; Moves on to the next block: counts it off, makes its check bytes and keeps its buffer address for retries.
;; Out: zero = set when no blocks are left
;; Uses: A, X, Y
TSTMORE:
    inc BLOCKLO
    bne @L010
    inc BLOCKHI
@L010:
    ldy BLOCKLO
    ldx BLOCKHI
    jsr CALCHEK
    lda ADRHI
    sta a:ORGADR+$01
    lda SISADR
    sta a:ORGBNK
    dec a:LENGTH
    rts

;; Ends a read or write: one more handshake and command $FF, so the ProFile finishes any update to its spare
;; table, then raises and drops CMD.
;; Uses: A, X, Y
GOODEXIT:
    lda #$01
    sta RSPNS
    jsr SNDCMD
    lda #$FF
    sta a:Z8CMD
    jsr SND_CMDBYTES
    jsr SETCMDLN
    jsr SETCMDLN
    jsr NTCMDLN1
    rts

;; Ends a read or write as <GOODEXIT> does, then reports an error.
;; In: A = the error code
BADEXIT:
    pha
    jsr GOODEXIT
    pla
    jsr SYSERR

;; Points the buffer back at the start of the block in progress, for a retry.
;; Uses: A
;; See: <ARBADR>
RSTORADR:
    lda a:ORGADR
    sta SOS_BUF
    lda a:ORGADR+$01
    sta SOS_BUF+$01
    lda a:ORGBNK
    sta SOS_XPAGE+SOS_BUF+$01
    jmp ARBADR

;; The repeat request: does the last read or write again, with the new parameters.
;; In: PREVCMD = 0 to read, 1 to write
;; Uses: A, X, Y
DREPEAT:
    lda a:PREVCMD
    sta SOS_REQCODE
    bne @L2
    jmp DREAD
@L2:
    cmp #$02
    bcc DWRITE
    jmp BADOP

; ---------------------------------------------------------------------------------------------------------------------
; Write request
; ---------------------------------------------------------------------------------------------------------------------

;; Copies the block in progress from the buffer to its slot in the cache.
;; In: ADRLO/ADRHI = the buffer, CACHEPTR = the slot
;; Uses: A, X, Y
;; See: <COPY_BLOCK>
UPDATE_CACHE:
    lda ADRLO
    sta COPYFROM
    lda ADRHI
    sta COPYFROM+$01
    lda SISADR
    sta XCOPYFROM
    lda XCOPYFROM                       ; as in READ_CACHED
    and #$8F
    cmp #$8F
    beq COPY_TO_CACHE
    lda COPYFROM+$01
    cmp #$FE
    bcc COPY_TO_CACHE
    sbc #$80
    sta COPYFROM+$01
    inc XCOPYFROM

;; Copies a block to a slot of the cache.
;; In: COPYFROM = the block, CACHEPTR = the slot, each with its X-byte
;; Uses: A, X, Y
COPY_TO_CACHE:
    lda CACHEPTR
    sta COPYTO
    lda CACHEPTR+$01
    sta COPYTO+$01
    lda XCACHEPTR
    sta XCOPYTO
    jsr COPY_BLOCK
    rts

;; The write request: writes whole blocks from the caller's buffer to the ProFile, verifying them when <WRTVER>
;; says so. A block that is in the cache is changed there first, and stays changed when the write then fails.
;;
;; A parity error retries the block twice. After a third, an unanswered handshake, a second refused one, or a second
;; status with bit 7 set, the driver should reset the ProFile once. But it calls the variable <PIPPIN_RESET> instead of
;; the routine, and the CPU runs the zero there, a BRK, which stops SOS with a system failure.
;; In: SOS_BUF = the buffer, SOS_BYTES = the byte count, SOS_BLOCK = the first block
;; Uses: A, X, Y
;; See: <SNDCMD>, <DATRANS>
DWRITE:
    lda SOS_REQCODE
    sta a:PREVCMD
    lda #$FF
    sta a:DATDIR
    jsr GETBYTES
    jsr ARBADR
WRBLOCK:
    jsr FIND_CACHED
    bcs @L010
    jsr UPDATE_CACHE
@L010:
    lda #$02
    sta BLK_RTRYCNT
WPAR_RETRY:
    lda #$00
    sta CMD_RTRYCNT
    sta RTRYCNT
    sta RTRYTHRESH
    jsr TSTBLKNUM
    bcc WCOM_RETRY
    jmp DW_ERR2
WCOM_RETRY:
    lda #<WDGTWRT
    ldy a:WRTVER
    beq @L10
    lda #<WDGTWRTVER
@L10:
    sta a:Z8CMD
    lda #$01
    sta RSPNS
    jsr SNDCMD
    bcs DW_ERR1
    bne WCOM_RETRY
    jsr SND_CMDBYTES
    bcs @L12
    lda a:Z8CMD
    adc #$02
    sta RSPNS
    jsr SNDCMD
    bcs DW_ERR1
    bne WCOM_RETRY
    jsr DATRANS
    bcc @L15
@L12:
    jmp WRRETRY
@L15:
    lda #$06
    sta RSPNS
    lda a:WRTVER
    beq @L20
    lda #$FF
    sta a:LONGWAIT
@L20:
    jsr SNDCMD
    bcs DW_ERR1
    beq WCONT
    jsr RSTORADR
    jmp WCOM_RETRY
DW_ERR1:
    inc a:PIPPIN_RESET
    bne @L10
    jsr PIPPIN_RESET                    ; the variable, not RESET_PIPPIN
    lda #$00
    sta CMD_RTRYCNT
    jmp WCOM_RETRY
@L10:
    jsr NOTCMDLN
LDAXIOERR:
    lda #<XIOERROR
CSYSER1:
    jmp BADEXIT
DW_ERR2:
    lda #<XBLKNUM
    bne CSYSER1
WCONT:
    jsr GETSTAT
    bcs WRRETRY
    bpl @L10
    inc a:COUNTR
    beq WRRETRY
    bne DW_ERR1
@L10:
    and #$41
    bne LDAXIOERR
    lda a:STATUS2
    and #$48
    bne LDAXIOERR
    jsr TSTMORE
    beq DW_EXIT
    jmp WRBLOCK
DW_EXIT:
    jmp GOODEXIT
WRRETRY:
    jsr RSTORADR
    dec BLK_RTRYCNT
    bmi DW_ERR1
    jmp WPAR_RETRY

; ---------------------------------------------------------------------------------------------------------------------
; Data transfer
; ---------------------------------------------------------------------------------------------------------------------

;; Moves a block's 512 bytes between the caller's buffer and the ProFile, and after a write sends the check bytes.
;;
;; The bytes up to the buffer's first page boundary move one at a time (<MOVE>), then a page or two by the ROM's
;; pseudo-DMA loop (<GO_DMA>), and <LAST_PGE> finishes the block a byte at a time.
;; In: DATDIR = 0 to read or $FF to write, the buffer as <ARBADR> sets it
;; Out: carry = set on a parity error, the buffer pointer past the block
;; Uses: A, X, Y
DATRANS:
    lda #$02
    sta a:CNTHI
    lda #$00
    sta a:CNTLO
    php
    sei
    bit a:DATDIR
    bpl @L010
    jsr SETUPWRITE
    jmp @L020
@L010:
    jsr SETUPREAD
@L020:
    lda E_REG
    and #$7F
    sta E_REG
    plp
    ldx ADRLO
    beq DATADMA
    txa
    eor #$FF
    jsr MOVIT
    jmp FASTMOV
DATADMA:
    stx VECTLO
    dex
    stx a:MVCNT
    stx a:DMA_CNT
    jsr GO_DMA
    jsr ADJ_ADR
    lda a:CNTHI
    beq LAST_PGE
FASTMOV:
    ldx #$00
    beq DATADMA                         ; always
TRANSDNE:
    ldy #$00
    ldx a:SLOTX
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    bit a:DATDIR
    bpl @L300
@L100:
    lda a:CHEKBYTS,y
    sta WR_PORT,x
    iny
    cpy #$06
    bne @L100
@L300:
    jsr CHKPARITY
    php
    sei
    jsr SETUPREAD
    jsr S2M
    plp
    rts

;; Moves what is left of the block after its whole pages, a byte at a time.
;; In: CNTLO = the bytes left
;; Uses: A, X, Y
LAST_PGE:
    lda a:CNTLO
    beq TRANSDNE
    sec
    sbc #$01
    jsr MOVIT
    jmp TRANSDNE

;; Moves bytes a byte at a time, then advances the buffer past them.
;; In: A = the number of bytes minus one
;; Uses: A, X, Y
MOVIT:
    sta a:MVCNT
    jsr MOVE

;; Advances the buffer pointer and the count left past the bytes just moved, and works out the pseudo-DMA loop's
;; page and bank for the new address.
;; In: MVCNT = the bytes moved minus one, the buffer as <ARBADR> sets it
;; Out: CNTLO = the count left, ADRLO = the next address, ADDRDMA = its pseudo-DMA address, BANKDMA = its bank, carry =
;;   set when the next address is in page $80 of extended memory, or an ordinary address went past $FFFF
;; Uses: A, X
;; Keeps: Y
ADJ_ADR:
    clc
    lda a:CNTLO
    sbc a:MVCNT
    sta a:CNTLO
    lda a:CNTHI
    sbc #$00
    sta a:CNTHI
    sec
    lda ADRLO
    adc a:MVCNT
    sta ADRLO
    lda ADRHI
    adc #$00
    sta ADRHI
    bit a:ADMODE
    bpl ADJ_DNE
    cmp #$81
    bcc ADJ_BNK
    and #$7F
    sta ADRHI
    inc SISADR
ADJ_BNK:
    ldx SISADR
    stx a:BANKDMA
    clc
    adc #$20
    cmp #$A0
    bcc ADJ_DNE
    and #$7F
    inc a:BANKDMA
ADJ_DNE:
    sta a:ADDRDMA
    rts

;; Moves bytes between the buffer and the ProFile a byte at a time, at 1 MHz with interrupts off.
;; In: MVCNT = the number of bytes minus one, DATDIR = 0 to read or $FF to write, ADRLO/ADRHI = the buffer
;; Uses: A, X, Y
MOVE:
    php
    sei
    ldx a:SLOTX
    ldy #$FF
    lda E_REG
    ora #$80
    sta E_REG
    bit a:DATDIR
    bpl MOVIN
MOVOUT:
    iny
    lda (ADRLO),y
    sta WR_PORT,x
    cpy a:MVCNT
    bne MOVOUT
    beq MVDONE                          ; always
MOVIN:
    iny
    lda RD_PORT,x
    sta (ADRLO),y
    cpy a:MVCNT
    bne MOVIN
MVDONE:
    jsr S2M
    plp
    rts

;; Sets up the buffer pointer from SOS's buffer address and works out the page and bank the pseudo-DMA loop sees.
;;
;; An extension byte with bit 7 clear means the current bank; otherwise its low four bits pick the bank, and $8F
;; counts as an ordinary address in bank 0.
;; In: SOS_BUF = the buffer, its extension byte
;; Out: ADRLO = the buffer's address, ORGADR = the same, ORGBNK = its extension byte, ADDRDMA = its pseudo-DMA address,
;;   BANKDMA = its bank, ADMODE = the addressing mode
;; Uses: A
;; Keeps: X, Y
ARBADR:
    lda SOS_BUF
    sta ADRLO
    sta a:ORGADR
    lda SOS_BUF+$01
    sta ADRHI
    sta a:ORGADR+$01
    sta a:ADDRDMA
    lda SOS_XPAGE+SOS_BUF+$01
    sta SISADR
    sta a:ORGBNK
    sta a:ADMODE
    bpl NOBANK
    and #$0F
    sta a:BANKDMA
    eor #$0F
    beq BANK0
    lda SOS_BUF+$01
    bpl @L010
    and #$7F
    inc a:BANKDMA
@L010:
    clc
    adc #$20
    sta a:ADDRDMA
    rts
NOBANK:
    lda BANK_REG
    and #$0F
BANK0:
    sta a:BANKDMA
    sta a:ADMODE
    rts

;; Runs the ROM's pseudo-DMA loop through the copy of <RELCODE>, with interrupts off and the zero-page register on
;; the buffer's page.
;; In: ADDRDMA = the page, BANKDMA = the bank, DMA_CNT = the count, VECTLO = where to enter the loop
;; Uses: A, X, Y
GO_DMA:
    ldx a:ADDRDMA
    php
    sei
    lda E_REG
    pha
    and #$24
    ora #$8B
    sta E_REG
    lda Z_REG
    pha
    stx Z_REG
    ldx a:BANKDMA
    lda a:DMA_CNT
    sec
    jsr DO_DMA
    pla
    sta Z_REG
    pla
    sta E_REG
    plp
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Handshakes
; ---------------------------------------------------------------------------------------------------------------------

;; Makes a CMD-BSY handshake and checks the ProFile's response, refusing a wrong one.
;; In: RSPNS = the response expected
;; Out: carry = set on a timeout or after a second refusal, zero = clear after a first refusal (to retry), else set
;; Uses: A, X, Y
SNDCMD:
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    jsr WAITBSYLO
    bcs SENDERR
    jsr SETCMDLN
    jsr WAITBSYHI
    bcs SENDERR
    ldy RD_PORT,x
    cpy RSPNS
    beq CONT
    lda #$02
    sta a:BAD_RESPONSE
    ora a:STATUS3
    sta a:STATUS3
    lda #$AA
    jsr BSYACK
    bcs SENDERR
    inc CMD_RTRYCNT
    ldy CMD_RTRYCNT
    cpy #$02
SENDERR:
    rts
CONT:
    lda #$55
    jsr BSYACK
    bcs CONT_1
    lda #$00
CONT_1:
    rts
