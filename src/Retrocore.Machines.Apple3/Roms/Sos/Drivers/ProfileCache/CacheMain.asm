;; The first part of the cached .PROFILE driver: its comment record and device information block, its variables, the
;; main entry point and the initialize, status and control requests.

;; The driver's comment record, which SOS.DRIVER keeps apart from the code: $FFFF, the text's length and the text.
DRIVER_COMMENT:
    .word $FFFF
    .word DRIVER_COMMENT_END - DRIVER_COMMENT - 4
    .byte "Profile Driver -- "
    .byte "Copyright (C) 1983 by MicroMagic Inc. and Quark Inc."
DRIVER_COMMENT_END:
    .logicalorg * - (DRIVER_COMMENT_END - DRIVER_COMMENT)

; ---------------------------------------------------------------------------------------------------------------------
; Device information block
; ---------------------------------------------------------------------------------------------------------------------

;; The device information block of .PROFILE, the driver's one device: no next block, the entry point, the name,
;; the flag byte, slot and unit, the type and subtype, the block count, the manufacturer, the release and the
;; size of the configuration block that follows.
DIB_LINK1:
    .word $00
DIB_ENTRY1:
    .word MAIN
DIB_NAME1:
    .byte $08
    .byte ".PROFILE"
    .res $07, $00
;; The flag byte, which Apple's listing calls the device number: $80, active, with no need to start on a page.
DIB_DNUM1:
    .byte $80
;; The slot of the ProFile interface card, which the System Configuration Program sets: 4 on the disk.
DIB_SLOT1:
    .byte $04
DIB_UNIT1:
    .byte $00
DIB_TYPE1:
    .byte DEVTYPE
DIB_SUBTYPE1:
    .byte SUBTYPE
    .byte $00
;; The number of blocks the device has; reads and writes past it fail.
DIB_BLOCK1:
    .word MAXBLOCK
DIB_MID1:
    .word MANUF
DIB_RLS1:
    .word RELEASE
DIB_DCBCNT1:
    .word $01
;; The configuration block's one byte: nonzero to verify each write (command 2), zero for plain writes (command 1).
WRTVER:
    .byte $FF

; ---------------------------------------------------------------------------------------------------------------------
; Variables
; ---------------------------------------------------------------------------------------------------------------------

;; The address of <SIRTABLE>, for <ALLOCSIR> and <DEALCSIR>.
SIRADDR:
    .word SIRTABLE
;; The interrupt resource the driver claims: number $10 plus the slot (put in by <DINIT>), with no handler.
SIRTABLE:
    .byte $10, $00
    .word $00
SIRBANK:
    .byte $00
;; The length of <SIRTABLE>.
SIRCOUNT = *-SIRTABLE
;; The slot times 16, for indexing the card's $C08x locations.
SLOTX:
    .byte $00
;; The error the initialize request ran into, reported by every later request; 0 for none.
IERROR:
    .byte $00
;; The last read or write request code, for <DREPEAT>.
PREVCMD:
    .byte $00
;; Not used; 1.30 has the unit of the last read or write here.
PREVUNIT:
    .byte $00
;; The number of blocks left in the request.
LENGTH:
    .byte $00
;; The buffer address of the block in progress, for a retry (<RSTORADR>).
ORGADR:
    .word $00
;; The buffer's extension byte for the block in progress.
ORGBNK:
    .byte $00
;; The card's page, $CN, once initialized; 0 before.
SLOTCN:
    .byte $00
;; The buffer's page as the pseudo-DMA loop sees it, with its bank in <BANKDMA>.
ADDRDMA:
    .byte $00
;; The bank to switch in for the pseudo-DMA loop.
BANKDMA:
    .byte $00
;; Not used; 1.30 keeps a byte of the buffer here.
TEMP00:
    .byte $00
;; Not used either.
TEMPFE:
    .byte $00
;; The number of bytes to move, minus one.
MVCNT:
    .byte $00
;; The bytes of the block left to move, low byte.
CNTLO:
    .byte $00
;; The bytes of the block left to move, high byte.
CNTHI:
    .byte $00
;; Bit 7 set when the buffer is in extended (banked) memory.
ADMODE:
    .byte $00
;; The direction of the transfer: 0 to read, $FF to write.
DATDIR:
    .byte $00
;; The command to send the ProFile.
Z8CMD:
    .byte $00
;; Counts up from $FF: status with bit 7 set is retried once a call.
COUNTR:
    .byte $00
;; The block number's high byte for the ProFile: $FF for SOS blocks $FFFE and $FFFF, otherwise 0.
MSBLOCK:
    .byte $00
;; Nonzero once the driver has seen BSY low, the ProFile ready.
BSYLO:
    .byte $00
;; Nonzero to wait 16 times longer for BSY low, while the ProFile reads or writes.
LONGWAIT:
    .byte $00
WAITTIME:
    .byte $00
;; Counts up from $FF; a read's first failed handshake resets the ProFile, and a later one is an I/O error. A write's
;; first calls this byte as if it were the routine <RESET_PIPPIN> (<DW_ERR1>).
PIPPIN_RESET:
    .byte $00
;; The ProFile's four status bytes from the last transfer, which status request 1 returns; the driver ORs its own
;; flags into the third: bit 0 a parity error, bit 1 a refused response, bit 2 a reset.
STATUS1:
    .byte $00
STATUS2:
    .byte $00
STATUS3:
    .byte $00
STATUS4:
    .byte $00
PARITY_ERR:
    .byte $00
RESET_FLAG:
    .byte $00
BAD_RESPONSE:
    .byte $00
;; The environment register as the caller had it, with the screen bit clear.
SVENV:
    .byte $00
;; The six check bytes sent after the data of a write: 0 and the block number, then their complements.
CHEKBYTS:
    .word $00
    .word $00
    .word $00
;; The count passed to the pseudo-DMA loop, in its steps of 4 bytes; $FF runs it to the end of its 64 steps, a page.
DMA_CNT:
    .byte $00
;; The number of blocks in the cache (control and status $34): 0-32, unless control $33 let in too many.
CACHE_COUNT:
    .byte $00
;; The address of the cache's memory, low and high byte (control $32). A high byte of 0 turns adding to it off.
CACHE_ADDR:
    .word $00
;; The cache memory's X-byte.
CACHE_XBYTE:
    .byte $00
;; The size of the cache's memory in blocks, 32 at most (control $32).
CACHE_SIZE:
    .byte $00
;; How many more of the blocks that are read go into the cache (control $33).
CACHE_ADD:
    .byte $00
;; Not used: the address of <CACHE_BLOCKLO>.
CACHE_TABLE:
    .word CACHE_BLOCKLO
;; The number of the block in each of the cache's slots, low bytes.
CACHE_BLOCKLO:
    .res $20, $00
;; The number of the block in each of the cache's slots, high bytes.
CACHE_BLOCKHI:
    .res $20, $00

; The driver's zero-page locations.
ADRLO = $CA                         ;; The buffer pointer.
ADRHI = ADRLO+$01
SISADR = SOS_XPAGE+ADRHI            ;; The buffer pointer's extension byte.
INDRCN = $CC                        ;; A pointer to the card's $CN00 locations.
SISCN = SOS_XPAGE+INDRCN+$01        ;; Its extension byte, 0.
CMD_RTRYCNT = $CE                   ;; The refused handshakes so far.
BLK_RTRYCNT = $CF                   ;; The parity-error retries left for the block.
RSPNS = $D0                         ;; The response the next handshake expects.
TIMOUT = $D1                        ;; The timeout's high count.
RTRYTHRESH = $D2                    ;; The sparing threshold sent with a command.
RTRYCNT = $D3                       ;; The retry count sent with a command.
BLOCKLO = $D4                       ;; The block in progress, low byte.
BLOCKHI = $D5                       ;; The block in progress, high byte.
COPYFROM = $D6                      ;; <COPY_BLOCK>: a pointer to the block to copy.
XCOPYFROM = SOS_XPAGE+COPYFROM+$01  ;; Its extension byte.
COPYTO = $D8                        ;; <COPY_BLOCK>: a pointer to where to copy it.
XCOPYTO = SOS_XPAGE+COPYTO+$01      ;; Its extension byte.
CACHEPTR = $DC                      ;; A pointer to a slot in the cache's memory (<SLOT_ADDRESS>).
XCACHEPTR = SOS_XPAGE+CACHEPTR+$01  ;; Its extension byte.
CACHE_SLOT = $E0                    ;; The slot <FIND_CACHED> found; nothing reads it.

XCTLPARM = $22                      ;; Error: a bad parameter in the control list.

; ---------------------------------------------------------------------------------------------------------------------
; Main entry point
; ---------------------------------------------------------------------------------------------------------------------

;; Calls the ROM's pseudo-DMA loop with another bank switched in; <MAIN> copies it to <DO_DMA>.
;; In: X = the bank, others as the loop takes them
;; Uses: A, Y
RELCODE:
    ldy BANK_REG
    stx BANK_REG
    jsr PSUEDO_DMA
    sty BANK_REG
    rts
;; The length of <RELCODE>.
CDELEN = *-RELCODE

;; The driver's entry point: does the request in SOS's driver parameters and returns to SOS.
;;
;; It selects the card's $C800 space, reports an earlier initialize error and copies <RELCODE> into place. Once the
;; initialize request has set <SLOTCN>, it also checks that a ProFile answers, and slows the machine to 1 MHz for that.
;; In: SOS_REQCODE = the request, its parameters at $C1-$C9
;; Uses: A, X, Y
;; See: <DISPATCH>
MAIN:
    lda E_REG
    and #$DF
    sta a:SVENV
    lda a:DIB_SLOT1
    jsr SELC800
    bcs NODRV
    lda a:IERROR
    beq ONEMEG
    jsr SYSERR
;; Restores the environment and reports that no ProFile answered.
NODRV:
    jsr RSTORENV
    lda #<XNODRIVE
    jsr SYSERR
ONEMEG:
    lda #$FF
    sta a:PIPPIN_RESET
    sta a:COUNTR
    ldx #<CDELEN
MOVCODE:
    lda a:RELCODE-$01,x
    sta INDDMA-$01,x
    dex
    bne MOVCODE
    stx a:PARITY_ERR
    stx a:BAD_RESPONSE
    stx a:RESET_FLAG
    stx INDRCN
    stx SISCN
    lda SOS_BLOCK
    sta BLOCKLO
    lda SOS_BLOCK+$01
    sta BLOCKHI
    lda a:SLOTCN
    bpl GO_INIT
    sta INDRCN+$01
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    ldx a:SLOTX
    sta CLR_PARITY,x
    ldy BUSY,x
    jsr S2M
    tya
    and #$01
    bne NODRV
    tya
    bpl @L40
    lda #$FF
    sta a:BSYLO
    bne GO_INIT
@L40:
    lda a:BSYLO
    bne GO_INIT
    jsr RSTORENV
    lda #<XIOERROR
    jsr SYSERR
GO_INIT:
    jsr DISPATCH
    jsr SETUPWRITE
    lda #$00
    jsr SELC800
    ; Falls into RSTORENV.

;; Puts the environment register back as the caller had it, but for the screen bit, which it leaves.
;; Uses: A
;; Keeps: X, Y
RSTORENV:
    php
    sei
    lda E_REG
    and #$20
    ora a:SVENV
    sta E_REG
    plp
    rts

;; Returns the machine to 2 MHz.
;; Uses: A
;; Keeps: X, Y
S2M:
    php
    sei
    lda E_REG
    and #$7F
    sta E_REG
    plp
    rts

;; Jumps to the request's routine in <SW_TABLE>, or reports a bad request code.
;; In: SOS_REQCODE = the request
DISPATCH:
    SWITCH SOS_REQCODE, $0A, SW_TABLE
;; Reports a bad request code.
BADREQ:
    lda #<XREQCODE
    jsr SYSERR
;; Reports a bad operation.
BADOP:
    lda #<XBADOP
    jsr SYSERR
;; The requests' routines, minus one, by request code.
SW_TABLE:
    .word DREAD-$01
    .word DWRITE-$01
    .word DSTATUS-$01
    .word FDCONTROL-$01
    .word BADREQ-$01
    .word BADREQ-$01
    .word BADOP-$01
    .word BADOP-$01
    .word DINIT-$01
    .word DREPEAT-$01
    .word DRELEASE-$01

; ---------------------------------------------------------------------------------------------------------------------
; Initialize, release, status and control requests
; ---------------------------------------------------------------------------------------------------------------------

;; The initialize request: sets up the slot's addresses, claims its interrupt resource and turns off the card's
;; interrupts.
;; In: DIB_SLOT1 = the slot
;; Out: IERROR = the error, if any, which is reported
;; Uses: A, X, Y
DINIT:
    lda a:DIB_SLOT1
    bmi DI_ERR1
    ora #$C0
    sta a:SLOTCN
    sta INDRCN+$01
    asl a
    asl a
    asl a
    asl a
    sta a:SLOTX
    lda #$00
    sta INDRCN
    sta SISCN
    lda a:DIB_SLOT1
    ora #$10
    sta a:SIRTABLE
    lda #<SIRCOUNT
    ldx a:SIRADDR
    ldy a:SIRADDR+$01
    jsr ALLOCSIR
    bcs DI_ERR2
    lda a:DIB_SLOT1
    jsr SELC800
    bcs DI_ERR1
    jsr SETUPREAD
    ldy #<INTDSABL
    lda (INDRCN),y
    jsr SETUPWRITE
    jsr SETUPREAD
    rts
DI_ERR1:
    lda #<XNODRIVE
    bne DI_ERR3
DI_ERR2:
    lda #<XNORESRC
DI_ERR3:
    sta a:IERROR
    jsr SYSERR

;; Request 10: gives back the slot's interrupt resource that <DINIT> claimed. SOS has no such request, so nothing sends
;; it through SOS.
;; Out: carry = set when the resource isn't the driver's
;; Uses: A, X, Y
DRELEASE:
    lda #<SIRCOUNT
    ldx a:SIRADDR
    ldy a:SIRADDR+$01
    jmp DEALCSIR

;; The status request: code 0 gives a byte with bit 7 = busy and bit 4 = no drive, code 1 the four status bytes
;; from the last transfer, code $FE gives $FFFF, and code $34 the number of blocks in the cache.
;; In: SOS_STCODE = the code, SOS_STLIST = where to put the answer
;; Uses: A, X, Y
DSTATUS:
    ldy #$00
    ldx SOS_STCODE
    bne @L10
    ldx a:SLOTX
    php
    sei
    lda E_REG
    ora #$80
    sta E_REG
    plp
    lda BUSY,x
    eor #$80
    asl a
    php
    asl a
    asl a
    asl a
    asl a
    and #$20
    plp
    ror a
    sta (SOS_STLIST),y
    rts
@L10:
    cpx #$01
    bne FORMATUS
    ldy #$03
@L15:
    lda a:STATUS1,y
    sta (SOS_STLIST),y
    dey
    bpl @L15
    rts
FORMATUS:
    cpx #$FE
    bne CACHESTAT
    lda #$FF
    sta (SOS_STLIST),y
    iny
    sta (SOS_STLIST),y
    rts
CACHESTAT:
    cpx #$34
    bne FCODE
    lda a:CACHE_COUNT
    sta (SOS_STLIST),y
    rts
;; Reports a bad control or status code.
FCODE:
    lda #<XCTLCODE
    jsr SYSERR

;; The control request: codes 0 (reset) and $FE (format) have nothing to do, and three codes run the cache.
;;
;; - $32 sets the cache's memory: its address (low, high, X-byte) and its size in blocks, 32 at most. The address is
;;   already set when the size is refused. The driver goes on counting the blocks it has as cached, though their data
;;   isn't at the new address, and goes on adding what $33 allowed. $33 and $34 with 0 first avoid both.
;; - $33 sets how many of the blocks that are read next go into the cache. With those in it they must fit its memory,
;;   but a sum past 255 is taken less 256, and so passes.
;; - $34 sets the number of blocks in the cache, no more than are in it.
;; In: SOS_STCODE = the code, SOS_STLIST = the control list
;; Uses: A, Y
;; Errors: XCTLCODE = a bad code, XCTLPARM = a number too high
FDCONTROL:
    lda SOS_STCODE
    beq @L010
    cmp #$FE
    bne SETCACHE
@L010:
    rts
SETCACHE:
    ldy #$00
    cmp #$32
    bne ADDCACHE
    lda (SOS_STLIST),y
    sta a:CACHE_ADDR
    iny
    lda (SOS_STLIST),y
    sta a:CACHE_ADDR+$01
    iny
    lda (SOS_STLIST),y
    sta a:CACHE_XBYTE
    iny
    lda (SOS_STLIST),y
    cmp #$21
    bcs BADPARM
    sta a:CACHE_SIZE
    rts
;; Reports a bad control parameter.
BADPARM:
    lda #<XCTLPARM
    jsr SYSERR
ADDCACHE:
    cmp #$33
    bne CUTCACHE
    clc
    lda (SOS_STLIST),y
    adc a:CACHE_COUNT
    cmp a:CACHE_SIZE
    beq @L010
    bcs BADPARM
@L010:
    lda (SOS_STLIST),y
    sta a:CACHE_ADD
    rts
CUTCACHE:
    cmp #$34
    bne FCODE
    lda (SOS_STLIST),y
    cmp a:CACHE_COUNT
    beq @L010
    bcs BADPARM
@L010:
    sta a:CACHE_COUNT
    rts
