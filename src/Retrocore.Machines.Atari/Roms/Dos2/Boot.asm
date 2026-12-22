;; DOS 2.0S: THE BOOT AND THE SECTORS
;;
;; The boot record the OS reads into memory with the rest of the first three sectors, the loader of DOS.SYS, and the
;; sector I/O that everything after it uses, the file manager too.

;; The boot record's first byte, which the OS copies to DFLAGS and otherwise leaves alone.
BFLG:
    .byte 0

;; How many sectors the OS's boot reads, from sector 1.
BRCNT:
    .byte 3

;; Where the boot reads them to.
BLDADR:
    .word FMSORG

;; What the OS calls once DOS is in, through DOSINI: <DUPINIT>.
BINTADR:
    .word DUPINIT

;; Where the OS goes on with the boot, once the boot sectors are in.
BCONT:
    jmp XBCONT

;; The files that can be open at once with 128-byte sectors: how many of the 128-byte sector buffers <DINIT> makes, up
;; to 16. A program may change it and call <DINIT>.
SABYTE:
    .byte 3

;; The drives there are, a bit each, from bit 0 for D1:. <DINIT> makes each a buffer for its VTOC.
DRVBYT:
    .byte %00000011

;; Unused.
SAFBFW:
    .byte 0

;; Where the buffers start, just past DOS; <WD0> writes DOS.SYS up to here.
SASA:
    .word DOS_END

;; Which drive type DOS.SYS boots from, as in <DRVTBL>, or 0 when the disk has no DOS.SYS. <SETDSO> sets it.
DFSFLG:
    .byte DRIVE_128

;; DOS.SYS's first sector.
DFLINK:
    .word 4

;; The offset of the link in each of DOS.SYS's sectors.
BLDISP:
    .byte DATA_128

;; Where DOS.SYS loads.
DFLADR:
    .word DFMSDH

;; Goes on with the boot, once the OS has the boot sectors in: loads DOS.SYS, following its sectors' links.
;; Out: carry = clear when DOS is in, set when the disk has no DOS.SYS or a sector couldn't be read
;; Uses: A, X, Y, ZBUFP
;; See: <BSIO>, <INCBA>
XBCONT:
    ldy DFSFLG
    beq BFAIL
    lda DFLADR
    sta ZBUFP
    sta DBUFLO
    lda DFLADR+1
    sta ZBUFP+1
    sta DBUFHI
    lda DFLINK+1
    ldy DFLINK
XBC1:
    clc
    ldx DFSFLG
    jsr BSIO
    bmi BFAIL

    ; The link in the sector's last bytes: the next sector's number, 0 after the last.
    ldy BLDISP
    lda (ZBUFP),y
    and #LMASK
    pha
    iny
    ora (ZBUFP),y
    beq BGOOD
    lda (ZBUFP),y
    tay
    jsr INCBA
    pla
    jmp XBC1
BFAIL:
    lda #BOOT_FAILED
    bne XBRTN
BGOOD:
    pla                             ; the link's high part, 0
XBRTN:
    asl a                           ; bit 7 to carry
    tay
    rts

;; Moves the buffer pointer on by a sector's data, in ZBUFP and in the device control block.
;; Out: A = ZBUFP's high byte
;; Keeps: X, Y
;; See: <BLDISP>
INCBA:
    clc
    lda ZBUFP
    adc BLDISP
    sta DBUFLO
    sta ZBUFP
    lda ZBUFP+1
    adc #0
    sta DBUFHI
    sta ZBUFP+1
    rts

;; Reads or writes a sector: <BSIOR> for a given sector.
;; In: A = the sector's high byte, Y = its low byte, X = the drive type (<DRVTBL>), carry = set to write, DUNIT = the
;;   drive, DBUFLO/DBUFHI = the buffer
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y, RETRY
BSIO:
    sta DAUX2
    sty DAUX1

;; Reads or writes the sector the device control block names.
;; In: X = the drive type (<DRVTBL>), carry = set to write, DUNIT = the drive, DAUX1/DAUX2 = the sector, DBUFLO/DBUFHI
;;   = the buffer
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y, RETRY
BSIOR:
    lda #DISK_READ
    ldy #DCB_RECEIVE
    bcc DSIO1
    lda #DISK_WRITE
    ldy #DCB_SEND
DSIO1:
    sta DCOMND
    sty DSTATS
    lda #DISK_ID
    ldy #SECTOR_TIMEOUT

;; Does the device control block's disk command, with 4 tries, through the OS's SIO.
;; In: A = the bus ID, Y = the timeout in seconds, X = the drive type (<DRVTBL>), DCOMND = the command, DSTATS = the
;;   direction
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y, RETRY
;; See: <BSIO>, <XFORMAT>
DSIO2:
    sta DDEVIC
    sty DTIMLO
    lda #RETRIES
    sta RETRY
    lda #>128
    ldy #<128
    dex
    beq DSIO3
    lda #>256
    ldy #<256
DSIO3:
    sta DBYTHI
    sty DBYTLO
DSIO4:
    jsr SIOV
    bpl DSIO5
    dec RETRY
    bmi DSIO5

    ; SIO left the status in DSTATS: put the direction back for the next try.
    ldx #DCB_RECEIVE
    lda #DISK_READ
    cmp DCOMND
    beq STRTYP
    lda #DISK_FORMAT
    cmp DCOMND
    beq STRTYP
    ldx #DCB_SEND
STRTYP:
    stx DSTATS
    jmp DSIO4
DSIO5:
    ldx CURFCB
    lda DSTATS
    rts
