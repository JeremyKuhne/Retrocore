; DEVMGR of SOS 1.0, the device manager, and the system device table (SDT) of the drivers SOS has loaded. Device calls
; from SCMGR, and device requests from SOS's own file managers, come to DMGR, which calls the device's driver.
; GET_DEV_NUM and D_INFO only read the table, so DMGR answers them itself.
;
; Unlike later releases' (DevMgr.asm), it builds the table itself, from the chain of DIBs the loader links. All drivers
; are in the system bank, so the table has no banks, and its addresses are tables of words, indexed by twice the
; device number.
;
; Names follow Apple's SOS 1.3 listing for what both have; the rest are our own.

ZZORG:
E_REG = $FFDF                       ;; the environment register
D_TPARMX = $C0                      ;; where SCMGR, or the caller in SOS, put the device request's parameters
REQCODE = D_TPARMX                  ;; the request number: 0-3 and 6-9 for the driver, 4 GET_DEV_NUM, 5 D_INFO
DNUM = D_TPARMX+1                   ;; the request's device number, which DMGR replaces with the unit number
I_DNAME = D_TPARMX+2                ;; D_INFO: the pointer to where the device's name goes
I_DLIST = D_TPARMX+4                ;; D_INFO: the pointer to where the device's information goes
I_LENGTH = D_TPARMX+6               ;; D_INFO: how many bytes of information to return (at most 11)
G_DNAME = D_TPARMX+1                ;; GET_DEV_NUM: the pointer to the device's name
G_DNUM = D_TPARMX+3                 ;; GET_DEV_NUM: the pointer to where the device number goes
SDTP = D_TPARMX+$10                 ;; the pointer to a DIB, or to its name
BLKD_P = D_TPARMX+$12               ;; <BLKDLIST>'s pointer to the list it writes
DIB_ENTRY = $02                     ;; the offset of a DIB's entry address
DIB_DNUM = $14                      ;; the offset of a DIB's flags, where the device number goes
DIB_UNIT = $16                      ;; the offset of a DIB's unit number
DIB_SLOT = $11                      ;; the offset of the slot number from the DIB's name, the first information byte
DIB_DTYPE = $13                     ;; the offset of the device type from the DIB's name; bit 7 set: a block device

;; The number of entries in the system device table: device numbers 1-24, and the unused 0. <DMGR_INIT>
;; allows only 23.
SDT_SIZE = 25
    .byte $00                       ; between the modules of SOS 1.0

;; The highest device number, plus one.
;;
;; The initial contents of all of the device manager's storage are whatever was in memory when Apple built SOS.KERNEL;
;; <DMGR_INIT> sets them.
MAX_DNUM:
    .res 1, $A4

;; Each device's device information block (DIB) address, which points at the device's name: a length byte, then the
;; name, in a 16-byte field.
SDT_DIB:
    .byte $A0, $A0, $85, $8D, $89, $A0, $C5, $A0, $A0, $A0, $E5, $CD, $97, $80, $A0, $A0
    .byte $A0, $A0, $C7, $E0, $C0, $BA, $A0, $A0, $A0, $A0, $A5, $85, $E0, $94, $D8, $C6
    .byte $A0, $A0, $A0, $8A, $CA, $A2, $A0, $A0, $AE, $A0, $A0, $A0, $A2, $A0, $C5, $A0
    .byte $A0, $A0

;; Each device's driver entry address, less one, for the RTS that enters it.
;; See: <DRIVER>
SDT_ADR:
    .byte $A0, $A0, $85, $8D, $89, $A0, $C5, $A0, $A0, $A0, $E5, $C8, $97, $89, $A0, $A0
    .byte $A0, $A0, $94, $E0, $C0, $BA, $A0, $A0, $A0, $A0, $A5, $89, $E0, $A0, $D8, $A0
    .byte $A0, $A0, $A0, $8A, $AE, $A2, $A0, $A0, $AE, $A0, $A0, $B1, $A2, $CC, $C5, $A0
    .byte $A0, $A0

;; Each device's unit number, indexed by the device number itself. Its driver gets it in place of the device number: a
;; driver that runs several devices, such as the four Disk III drives, tells them apart by it.
;; See: <DRIVER>
SDT_UNIT:
    .byte $A0, $E3, $A6, $85, $80, $CC, $A0, $A0, $A0, $A2, $F5, $D0, $A0, $A0, $A0, $A0
    .byte $A0, $A9, $F2, $D2, $D0, $D8, $A0, $A0, $A0

;; The size of the list <BLKDLIST> is writing, its count byte included.
BLKD_ROOM:
    .res 1, $FF

;; The number of block devices <BLKDLIST> has found.
BLKD_CNT:
    .res 1, $A0

;; <DMGR_INIT>'s count of devices left to initialize.
DNUM_TEMP:
    .res 1, $A0

;; Builds the system device table from the chain of DIBs, and initializes every device, the last first, with the D_INIT
;; request (8).
;;
;; The chain starts at the built-in driver's first DIB, <DIB1>, and a link of 0 ends it. Each device's number is
;; written into its DIB, over the flags.
;; Out:   MAX_DNUM = the highest device number, plus one
;; Errors: DEV_OVFLOW = 24 devices or more (through <SYSDEATH>)
;; Uses:  A, X, Y, SDTP, DNUM_TEMP
;; See:   <DMGR>, <LINK>
DMGR_INIT:
    lda #<DIB1
    sta SDTP
    lda #>DIB1
    sta SDTP+1
    ldx #$02                        ; X = twice the device number
DMI010:
    cpx #SDT_SIZE*2
    bcc DMI020
    lda #DEV_OVFLOW
    jsr SYSDEATH
DMI020:
    lda SDTP
    bne DMI030
    lda SDTP+1
    beq DMI100
DMI030:
    clc
    lda SDTP
    adc #$04
    sta SDT_DIB,x
    lda SDTP+1
    adc #$00
    sta SDT_DIB+1,x
    sec
    ldy #DIB_ENTRY
    lda (SDTP),y
    sbc #$01
    sta SDT_ADR,x
    iny
    lda (SDTP),y
    sbc #$00
    sta SDT_ADR+1,x
    ldy #DIB_DNUM
    txa
    lsr a
    sta (SDTP),y
    txa
    pha
    lsr a
    tax
    ldy #DIB_UNIT
    lda (SDTP),y
    sta SDT_UNIT,x
    pla
    tax
    inx
    inx
    ldy #$00                        ; on to the next DIB
    lda (SDTP),y
    pha
    iny
    lda (SDTP),y
    sta SDTP+1
    pla
    sta SDTP
    jmp DMI010
DMI100:
    txa
    lsr a
    sta MAX_DNUM
    tax
    dex
    stx DNUM_TEMP
DMI110:
    lda #$08
    sta D_TPARMX
    lda DNUM_TEMP
    sta DNUM
    jsr DMGR
    dec DNUM_TEMP
    bne DMI110
    rts

;; Carries out a device request: calls the device's driver, or answers GET_DEV_NUM or D_INFO.
;;
;; Requests 0-3 are the device calls D_READ, D_WRITE, D_STATUS and D_CONTROL; 6-9 are requests only SOS makes, such as
;; opening and initializing a device. Both go to the driver (<DRIVER>). A request above 9 can only be a mistake inside
;; SOS, so it stops the machine.
;; In: REQCODE = the request number, with its parameters after it
;; Out: SERR = 0 or the error code, carry = set for an error
;; Errors: BADDNUM, NODNAME, or the driver's error (returned through <SYSERR>); BADSYSCALL (through <SYSDEATH>)
;; See: <SCMGR>, <DRIVER>, <D_INFO>, <GET_DNUM>
DMGR:
    lda D_TPARMX
    cmp #$04
    bcc DRIVER
    bne DM000
    jmp GET_DNUM
DM000:
    cmp #$05
    beq D_INFO
    cmp #$0A
    bcc DRIVER
    lda #BADSYSCALL
    jsr SYSDEATH

;; Calls a device's driver for a request, with the I/O space switched in.
;;
;; The device number in DNUM is replaced by the device's unit number. The driver is entered by an RTS, with the
;; return address of DM_RTN under its entry address; when it returns, the I/O space is switched out again, and carry
;; cleared when SERR is 0. With an error in SERR, carry stays as the driver left it.
;; In: DNUM = the device number, REQCODE = the request
;; Out: SERR = 0 or the error code, carry = set for an error
;; Errors: BADDNUM (returned through <SYSERR>)
;; See: <DMGR>, <SDT_ADR>, <SDT_UNIT>
DRIVER:
    ldx DNUM
    beq DM005
    cpx MAX_DNUM
    bcc DM010
DM005:
    lda #<BADDNUM
    jsr SYSERR
DM010:
    lda SDT_UNIT,x
    sta DNUM
    lda #>(DM_RTN-1)
    pha
    lda #<(DM_RTN-1)
    pha
    txa
    asl a
    tax
    lda SDT_ADR+1,x
    pha
    lda SDT_ADR,x
    pha
    lda E_REG                       ; I/O space on
    ora #$40
    sta E_REG
    rts                             ; into the driver
DM_RTN:
    lda E_REG                       ; I/O space off
    and #$BF
    sta E_REG
    lda SERR
    bne DM017
    clc
DM017:
    rts

;; D_INFO: returns a device's name and up to 11 bytes of its information (slot, unit, type and the rest of its DIB).
;; In: DNUM = the device number, I_DNAME = where the name goes, I_DLIST = where the information goes,
;;   I_LENGTH = how many bytes of information
;; Out: carry = set for an error
;; Errors: BADDNUM (returned through <SYSERR>)
;; Uses: A, X, Y, SDTP
;; See: <DMGR>
D_INFO:
    lda DNUM
    beq DM020
    cmp MAX_DNUM
    bcc DM030
DM020:
    lda #<BADDNUM
    jsr SYSERR
DM030:
    asl a
    tax
    lda SDT_DIB,x
    sta SDTP
    lda SDT_DIB+1,x
    sta SDTP+1
    ldy #$00
    lda (SDTP),y                    ; the name's length, then the name
    tay
DM040:
    lda (SDTP),y
    sta (I_DNAME),y
    dey
    bpl DM040
    lda #DIB_SLOT                   ; move SDTP on to the information
    jsr ADD_SDTP
    ldy I_LENGTH
    beq DM_EXIT
    dey
    cpy #$0B
    bcc DM050
    ldy #$0A                        ; at most 11 bytes
DM050:
    lda (SDTP),y
    sta (I_DLIST),y
    dey
    bpl DM050
DM_EXIT:
    clc
    rts

;; Adds a number to SDTP.
;; In: A = the number
;; Out: SDTP = the sum
;; Uses: A
;; Keeps: X, Y
ADD_SDTP:
    clc
    adc SDTP
    sta SDTP
    bcc ADDS010
    inc SDTP+1
ADDS010:
    rts

;; GET_DEV_NUM: finds the device with a name, ignoring case, and returns its device number.
;; In: G_DNAME = the name (a length byte, then the name), G_DNUM = where the device number goes
;; Out: A = the device's type byte, negative = a block device, carry = set for an error
;; Errors: NODNAME (returned through <SYSERR>)
;; Uses: A, X, Y, SDTP
;; See: <DMGR>
GET_DNUM:
    ldx #$02
DM070:
    lda SDT_DIB,x
    sta SDTP
    lda SDT_DIB+1,x
    sta SDTP+1
    ldy #$00
    lda (SDTP),y                    ; the same length?
    cmp (G_DNAME),y
    bne NXTSDT
    tay
DM080:
    lda (G_DNAME),y
    cmp #$60
    bcc DM090
    and #$DF                        ; lower case to upper
DM090:
    cmp (SDTP),y
    bne NXTSDT
    dey
    bne DM080
    txa
    lsr a
    ldy #$00
    sta (G_DNUM),y
    ldy #DIB_DTYPE
    lda (SDTP),y
    clc
    rts
NXTSDT:
    inx
    inx
    txa
    lsr a
    cmp MAX_DNUM
    bcc DM070
    lda #<NODNAME
    jsr SYSERR

;; Writes a list of the block devices: their number, then their device numbers in order. The character file manager
;; gets one as SOS starts, and the block file manager each time it looks for a volume.
;; In: A = the list's size with its count byte, X/Y = where it goes (low, high)
;; Out: carry = set when there are more block devices than fit, and then the count is not written
;; Uses: A, X, Y, SDTP, BLKD_P, BLKD_ROOM, BLKD_CNT
;; See: <CFMGR_INIT>
BLKDLIST:
    sta BLKD_ROOM
    stx BLKD_P
    sty BLKD_P+1
    lda #$00
    sta SXPAGE+BLKD_P+1
    sta BLKD_CNT
    ldx #$02
BLKL010:
    lda SDT_DIB,x
    sta SDTP
    lda SDT_DIB+1,x
    sta SDTP+1
    ldy #DIB_DTYPE
    lda (SDTP),y
    bpl BLKL020
    inc BLKD_CNT
    ldy BLKD_CNT
    cpy BLKD_ROOM
    bcs BLKL030
    txa
    lsr a
    sta (BLKD_P),y
BLKL020:
    inx
    inx
    txa
    lsr a
    cmp MAX_DNUM
    bcc BLKL010
    ldy #$00
    lda BLKD_CNT
    sta (BLKD_P),y
    clc
    rts
BLKL030:
    sec
    rts
ZZEND:
ZZLEN = ZZEND-ZZORG
    .assert ZZLEN == LENDMGR, "SOSORG gives the module another length"
