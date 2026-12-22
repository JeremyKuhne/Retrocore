; CFMGR of SOS 1.0, the character file manager. A character device, such as .CONSOLE or .PRINTER, can be opened as a
; file; CFMGR turns the file calls made on it into device requests to its driver, through DMGR. Only OPEN, NEWLINE,
; READ, WRITE and CLOSE can be made on a character file.
;
; Unlike later releases' (CfMgr.asm), it has no file levels, a device opened several times has one control block with a
; count, and it checks the form of a device name itself.
;
; Names follow Apple's SOS 1.3 listing for what both have; the rest are our own.

ZZORG:

; ---------------------------------------------------------------------------------------------------------------------
; Parameters
; ---------------------------------------------------------------------------------------------------------------------

F_TPARMX = $A0                      ;; where SCMGR put the file call's parameters
REQCODE = F_TPARMX                  ;; the file call's request number
REFNUM = F_TPARMX+1                 ;; every call but OPEN: the reference number
O_PATH = F_TPARMX+1                 ;; OPEN: the pointer to the pathname, here a device name
O_REFNUM = F_TPARMX+3               ;; OPEN: the pointer to where the reference number goes
NL_ISNL = F_TPARMX+2                ;; NEWLINE: non-zero to turn newline mode on
NL_NLCHR = F_TPARMX+3               ;; NEWLINE: the newline character
RW_BUF = F_TPARMX+2                 ;; READ and WRITE: the pointer to the buffer
RW_BYTES = F_TPARMX+4               ;; READ and WRITE: the byte count
RD_BYTESRD = F_TPARMX+6             ;; READ: the pointer to where the count of bytes read goes
OPEN = 8                            ;; OPEN's request number ($C8)
NEWLINE = 9                         ;; NEWLINE's request number ($C9)
READ = 10                           ;; READ's request number ($CA)
WRITE = 11                          ;; WRITE's request number ($CB)
CLOSE = 12                          ;; CLOSE's request number ($CC)

D_TPARMX = $C0                      ;; where the device request's parameters go, for DMGR
D_SCNUM = D_TPARMX                  ;; the device request number
D_DNUM = D_TPARMX+1                 ;; the device number
GDN_DNAME = D_TPARMX+1              ;; GET_DEV_NUM: the pointer to the device name
GDN_DNUM = D_TPARMX+3               ;; GET_DEV_NUM: the pointer to where the device number goes
DRW_BUF = D_TPARMX+2                ;; D_READ and D_WRITE: the pointer to the buffer
DRW_BYTES = D_TPARMX+4              ;; D_READ and D_WRITE: the byte count
DRD_BYTESRD = D_TPARMX+8            ;; D_READ: the pointer to where the count of bytes read goes
DC_CCODE = D_TPARMX+2               ;; D_CONTROL: the control code
DC_CLIST = D_TPARMX+3               ;; D_CONTROL: the pointer to the control list
DREAD = 0                           ;; D_READ's request number
DWRITE = 1                          ;; D_WRITE's request number
DCTRL = 3                           ;; D_CONTROL's request number
GETDEVNUM = 4                       ;; GET_DEV_NUM's request number
DOPEN = 6                           ;; the request that opens a device
DCLOSE = 7                          ;; the request that closes a device
NEWLINECC = 2                       ;; the control code that sets a character device's newline mode
PERIOD = $2E                        ;; '.', which a device name starts with

; ---------------------------------------------------------------------------------------------------------------------
; Storage. The initial contents are whatever was in memory when Apple built SOS.KERNEL.
; ---------------------------------------------------------------------------------------------------------------------

    .byte $00                       ; between the modules of SOS 1.0

;; The control list of the D_CONTROL request NEWLINE makes: the newline flag and character.
CTRL_LIST:
    .byte $A5, $E9

;; The size of <CFBLKD>: a count and 8 device numbers.
CFBLKD_SIZE = 9

;; The block devices, which can't be opened as character files: their number, then their device numbers.
;; See: <BLKDLIST>, <GETDNUM>
CFBLKD:
    .byte $A0, $A0, $A0, $8A, $85, $93, $A0, $A0, $A0

;; The device name <CHKNAME> copied from the pathname: a length byte, then up to 15 characters in upper case.
DNAME:
    .byte $A0, $89, $CD, $D2, $E0, $A0, $A0, $A0, $A0, $C7, $CC, $89, $92, $A0, $A0, $A0

;; Where GET_DEV_NUM returns the device number for <GETDNUM>.
DNUM_TEMP:
    .res 1, $A0

; ---------------------------------------------------------------------------------------------------------------------
; The character file control blocks (CFCBs)
;
; Each device open as a character file has an entry, 1-16; entry 0 is not used. Its reference number is the entry
; number with bit 7 set, which FMGR uses to tell character files from block files. Opening an open device again only
; counts, and returns the same reference number.
; ---------------------------------------------------------------------------------------------------------------------

;; The number of entries in the CFCB table, entry 0 included.
CFCB_MAX = 17

;; Each entry's device number; bit 7 is set for a free entry.
CFCB_DEV:
    .byte $A0, $A0, $F0, $89, $B9, $A0, $A0, $A0, $A0, $A0, $90, $E7, $98, $A0, $A0, $C5
    .byte $A0

;; How many times each entry's device is open.
CFCB_CNT:
    .byte $A0, $8C, $A0, $A0, $89, $A0, $A0, $A0, $A0, $E0, $A9, $A9, $A0, $C9, $A0, $A0
    .byte $A0

; ---------------------------------------------------------------------------------------------------------------------
; The character file manager
; ---------------------------------------------------------------------------------------------------------------------

;; Marks every character file control block free, and gets the list of block devices.
;; Out: carry = set when there are more than 8 block devices
;; Uses:  A, X, Y
;; See:   <CFCB_DEV>, <BLKDLIST>
CFMGR_INIT:
    lda #$80
    ldx #CFCB_MAX
CFINIT010:
    sta CFCB_DEV-1,x
    dex
    bne CFINIT010
    lda #CFBLKD_SIZE
    ldx #<CFBLKD
    ldy #>CFBLKD
    jsr BLKDLIST
    rts

;; Carries out a file call on a character file: OPEN, NEWLINE, READ, WRITE or CLOSE.
;; In: REQCODE = the request number, with the call's parameters after it
;; Out: SERR = 0 or the error code, carry = set for an error, except for OPEN (see <CFOPEN>)
;; Errors: BADSCNUM for any other call (returned through <SYSERR>)
;; See: <FMGR>, <DMGR>
CFMGR:
    lda F_TPARMX
    cmp #OPEN
    beq CFOPEN
    cmp #NEWLINE
    beq CFNEWLINE
    cmp #READ
    beq CFREAD
    cmp #WRITE
    bne CFM010
    jmp CFWRITE
CFM010:
    cmp #CLOSE
    bne CFM020
    jmp CFCLOSE
CFM020:
    lda #BADSCNUM
    jsr SYSERR

;; OPEN of a character device: checks the name, finds the device, gives it a CFCB and returns the reference number, and
;; opens the device if it was not open already.
;;
;; If the driver reports an error opening the device, the CFCB is released again. Only SERR tells how it went: that
;; error comes back with carry clear, and opening a device that is open already with carry set.
;; In: O_PATH = the device name, O_REFNUM = where the reference number goes
;; Out: SERR = 0 or the error code
;; Errors: BADPATH, FNFERR when no character device has the name, CFCBFULL (returned through <SYSERR>), or the driver's
;; See: <CHKNAME>, <GETDNUM>, <REQ_CFCB>, <CFMGR>
CFOPEN:
    jsr CHKNAME
    bcs CFOP_ERR1
    jsr GETDNUM
    bcs CFOP_ERR1
    sta D_DNUM
    jsr REQ_CFCB
    bcs CFOP_ERR1
    ldx #$00
    sta (O_REFNUM,x)
    cpy #$01
    bne CFOP_EXIT                   ; the device is already open
    lda #DOPEN
    sta D_TPARMX
    jsr DMGR
    bcs CFOP_ERR
CFOP_EXIT:
    rts
CFOP_ERR:
    lda SERR
    beq CFOP_EXIT
    ldx #$00                        ; release the CFCB
    lda (O_REFNUM,x)
    jsr REL_CFCB
CFOP_ERR1:
    rts

;; NEWLINE on a character file: sets the device's newline mode with a D_CONTROL request.
;; In: REFNUM = the reference number, NL_ISNL = the newline flag, NL_NLCHR = the newline character
;; Out: carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>), or the driver's
;; See: <GET_CFCB>, <CTRL_LIST>, <CFMGR>
CFNEWLINE:
    lda #DCTRL
    sta D_TPARMX
    lda REFNUM
    jsr GET_CFCB
    bcs CFNL_ERR
    sta D_DNUM
    lda #NEWLINECC
    sta DC_CCODE
    lda #<CTRL_LIST
    sta DC_CLIST
    lda #>CTRL_LIST
    sta DC_CLIST+1
    lda #$00
    sta SXPAGE+DC_CLIST+1
    lda NL_ISNL
    sta CTRL_LIST
    lda NL_NLCHR
    sta CTRL_LIST+1
    jsr DMGR
    rts
CFNL_ERR:
    rts

;; READ on a character file: passes the buffer, the count and the bytes-read pointer to a D_READ request.
;; In: REFNUM = the reference number, RW_BUF = the buffer, RW_BYTES = the count, RD_BYTESRD = where the count read goes
;; Out: carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>), or the driver's
;; See: <GET_CFCB>, <CFMGR>
CFREAD:
    lda #DREAD
    sta D_TPARMX
    lda REFNUM
    jsr GET_CFCB
    bcs CFRD_ERR
    sta D_DNUM
    ldx #$03                        ; the buffer pointer and the count
CFRD010:
    lda RW_BUF,x
    sta DRW_BUF,x
    dex
    bpl CFRD010
    lda RD_BYTESRD
    sta DRD_BYTESRD
    lda RD_BYTESRD+1
    sta DRD_BYTESRD+1
    lda SXPAGE+RW_BUF+1             ; and the pointers' X bytes
    sta SXPAGE+DRW_BUF+1
    lda SXPAGE+RW_BYTES+1
    sta SXPAGE+DRW_BYTES+1
    lda SXPAGE+RD_BYTESRD+1
    sta SXPAGE+DRD_BYTESRD+1
    jsr DMGR
    rts
CFRD_ERR:
    rts

;; WRITE on a character file: passes the buffer and the count to a D_WRITE request.
;; In: REFNUM = the reference number, RW_BUF = the buffer, RW_BYTES = the count
;; Out: carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>), or the driver's
;; See: <GET_CFCB>, <CFMGR>
CFWRITE:
    lda #DWRITE
    sta D_TPARMX
    lda REFNUM
    jsr GET_CFCB
    bcs CFWR_ERR
    sta D_DNUM
    ldx #$03                        ; the buffer pointer and the count
CFWR010:
    lda RW_BUF,x
    sta DRW_BUF,x
    dex
    bpl CFWR010
    lda SXPAGE+RW_BUF+1             ; and the pointers' X bytes
    sta SXPAGE+DRW_BUF+1
    lda SXPAGE+RW_BYTES+1
    sta SXPAGE+DRW_BYTES+1
    jsr DMGR
    rts
CFWR_ERR:
    rts

;; CLOSE of a character file: takes one off its count, and closes the device when none is left. A reference number of 0
;; closes all character files (<CLOSEALL>).
;; In: REFNUM = the reference number, or 0
;; Out: carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>), or the driver's
;; See: <REL_CFCB>, <CLOSEALL>, <CFMGR>
CFCLOSE:
    lda #DCLOSE
    sta D_TPARMX
    lda REFNUM
    beq CLOSEALL
    jsr REL_CFCB
    bcs CFCL_ERR
    sta D_DNUM
    tya                             ; still open elsewhere?
    bne CFCL010
    jsr DMGR
CFCL010:
    rts

;; Closes every device open as a character file, the last CFCB's first, however many times it is open.
;;
;; An error from a driver stops it, with the devices not yet closed left open.
;; Out: carry = set for an error, or, with SERR 0, when there are more than 8 block devices (<CFMGR_INIT>)
;; Errors: the driver's
;; Uses: A, X, Y, REFNUM
;; See: <CFCLOSE>
CLOSEALL:
    lda #CFCB_MAX-1
    sta REFNUM
CFCL020:
    lda REFNUM
    jsr REL_CFCB
    bcs CFCL030                     ; not in use
    sta D_DNUM
    jsr DMGR
    bcc CFCL030
    lda SERR
    bne CFCL_ERR
CFCL030:
    dec REFNUM
    bne CFCL020
    lda #$00
    sta SERR
    jsr CFMGR_INIT                  ; every CFCB free, whatever its count
    rts
CFCL_ERR:
    rts

;; Checks the form of a device name, and copies it to <DNAME> in upper case.
;;
;; A name is 1 to 15 characters: periods, letters and digits, the second one a letter. (For a name of
;; one character, the second is the last name's.)
;; In: O_PATH = the name (a length byte, then the name)
;; Out: DNAME = the name, carry = set for an error
;; Errors: BADPATH (returned through <SYSERR>)
;; Uses: A, Y
;; Keeps: X
;; See: <CFOPEN>
CHKNAME:
    ldy #$00
    lda (O_PATH),y
    beq CHKN_ERR
    cmp #$10
    bcs CHKN_ERR
    sta DNAME
    tay
CHKN010:
    lda (O_PATH),y
    cmp #PERIOD
    beq CHKN030
    cmp #$60
    bcc CHKN020
    and #$DF                        ; lower case to upper
CHKN020:
    cmp #$5B                        ; past 'Z'
    bcs CHKN_ERR
    cmp #$30                        ; before '0'
    bcc CHKN_ERR
    cmp #$41                        ; 'A' or above
    bcs CHKN030
    cmp #$3A                        ; past '9'
    bcs CHKN_ERR
CHKN030:
    sta DNAME,y
    dey
    bne CHKN010
    lda DNAME+2,y                   ; the character after the period
    cmp #$41
    bcc CHKN_ERR
    clc
    rts
CHKN_ERR:
    lda #BADPATH
    jsr SYSERR

;; Finds the character device that <DNAME> names, with a GET_DEV_NUM request.
;; In: DNAME = the device name
;; Out: A = the device number, carry = set for an error
;; Errors: FNFERR when no device has the name or it is a block device (returned through <SYSERR>)
;; Uses: A, X, Y, DNUM_TEMP
;; See: <CFOPEN>, <DMGR>, <CFBLKD>
GETDNUM:
    lda #GETDEVNUM
    sta D_TPARMX
    lda #<DNAME
    sta GDN_DNAME
    lda #>DNAME
    sta GDN_DNAME+1
    lda #<DNUM_TEMP
    sta GDN_DNUM
    lda #>DNUM_TEMP
    sta GDN_DNUM+1
    lda #$00
    sta SXPAGE+GDN_DNAME+1
    sta SXPAGE+GDN_DNUM+1
    jsr DMGR
    bcs GETD_ERR
    lda DNUM_TEMP
    ldx CFBLKD
GETD010:
    cmp CFBLKD,x                    ; a block device?
    beq GETD_ERR
    dex
    bne GETD010
    clc
    rts
GETD_ERR:
    lda #FNFERR
    jsr SYSERR

;; Finds the CFCB of a device already open and counts it once more, or takes a free one for it.
;; In: A = the device number
;; Out: A = the reference number, Y = how many times the device is now open, carry = set for an error
;; Errors: CFCBFULL (returned through <SYSERR>)
;; Uses: X
;; See: <REL_CFCB>
REQ_CFCB:
    ldx #CFCB_MAX-1
REQ005:
    cmp CFCB_DEV,x
    beq REQ007
    dex
    bne REQ005
    beq REQ008
REQ007:
    inc CFCB_CNT,x
    jmp REQ030
REQ008:
    inx                             ; from entry 1 up
REQ010:
    ldy CFCB_DEV,x
    bmi REQ020
    inx
    cpx #CFCB_MAX
    bcc REQ010
    lda #CFCBFULL
    jsr SYSERR
REQ020:
    sta CFCB_DEV,x
    lda #$01
    sta CFCB_CNT,x
REQ030:
    ldy CFCB_CNT,x
    txa
    ora #$80
    clc
    rts

;; Takes one off the count of the CFCB a reference number names, and frees it when none is left.
;; In: A = the reference number
;; Out: A = the device number, Y = how many times the device is still open, carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>)
;; Uses: X
;; See: <REQ_CFCB>
REL_CFCB:
    and #$7F
    beq REL_ERR
    cmp #CFCB_MAX
    bcs REL_ERR
    tax
    lda CFCB_DEV,x
    bmi REL_ERR
    dec CFCB_CNT,x
    bne REL010
    sec                             ; bit 7 set: free
    ror CFCB_DEV,x
REL010:
    ldy CFCB_CNT,x
    clc
    rts
REL_ERR:
    lda #BADREFNUM
    jsr SYSERR

;; Finds the device of the open character file a reference number names.
;; In: A = the reference number
;; Out: A = the device number, X = the CFCB, carry = set for an error
;; Errors: BADREFNUM (returned through <SYSERR>)
;; See: <CFNEWLINE>, <CFREAD>, <CFWRITE>
GET_CFCB:
    and #$7F
    beq GET_ERR
    cmp #CFCB_MAX
    bcs GET_ERR
    tax
    lda CFCB_DEV,x
    bmi GET_ERR
    clc
    rts
GET_ERR:
    lda #BADREFNUM
    jsr SYSERR
ZZEND:
ZZLEN = ZZEND-ZZORG
    .assert ZZLEN == LENCFM, "SOSORG gives the module another length"
