;; DOS 2.0S: NAMES, DIRECTORY, SECTORS AND ERRORS
;;
;; What the file manager's commands are built from. X is the file's offset, for its IOCB and its control block, in
;; nearly every one; those that end with an error don't return to their caller, but through <RETURN>.

;; Reads the file name the IOCB points at into <FNAME>, spread to 8 characters and 3 of extension with blanks.
;;
;; The name comes after a device's letter and number, "D:" or "D1:". A star fills the rest of its part with question
;; marks, which match any character, and any character that isn't a capital letter, a digit or a wild card ends it.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the name
;; Out: FNAME = the name, Y = the offset of the character that ended it, X = CURFCB
;; Uses: A, ZBUFP
;; Errors: no colon in the second or third character, or a name that starts with a digit or anything else but a letter,
;;   a wild card or a period (165)
;; See: <FNDCNX>
FNDCODE:
    lda ICBAL,x
    sta ZBUFP
    lda ICBAH,x
    sta ZBUFP+1
    ldy #2
FD0A:
    lda (ZBUFP),y
    dey
    bmi FNDERR
    cmp #':'
    bne FD0A
    iny

;; Reads a second name, after the character that ended the first.
;; In: Y = that character's offset, ZBUFP = the names
;; Out: FNAME = the name, Y = the offset of the character that ended it, X = CURFCB
;; Uses: A
;; Errors: the name's start, as <FNDCODE>'s (165)
FNDCNX:
    ldx #$0B
    lda #' '
FD0:
    sta FNAME,x
    dex
    bpl FD0
    ldx #0
    stx EXTSW
FD1:
    iny
    lda (ZBUFP),y
    cmp #'*'
    bne FD3
FD2:
    lda #'?'
    jsr FDSCHAR
    bcc FD2
    bpl FD1                         ; always: negative is clear
    bmi FDEND
FD3:
    cmp #'.'
    bne FD4
    bit EXTSW
    bmi FDEND                       ; a second period
    ldx #NAME_MAIN
    ror EXTSW                       ; carry is set by the comparison
    bcc FD1
FD4:
    cmp #'?'
    beq FD6
    cmp #'A'
    bcc FD5
    cmp #'Z'+1
    bcc FD6
FD5:
    cpx #0
    beq FNDERR
    cmp #'0'
    bcc FDEND
    cmp #'9'+1
    bcs FDEND
FD6:
    jsr FDSCHAR
    jmp FD1
FDEND:
    ldx CURFCB
    rts
FNDERR:
    jmp ERRFN

;; Puts a character in <FNAME>, unless its part is full.
;; In: A = the character, X = its place, EXTSW = bit 7 set once a period has come
;; Out: X = the next place, carry = clear when it went in, set when its part is full; negative = clear either way
;; Keeps: A, Y
FDSCHAR:
    cpx #NAME_MAIN
    bcc FDSC2
    beq FDSC1
    cpx #NAME_SIZE+1
    bcc FDSC2
    rts
FDSC1:
    bit EXTSW
    bmi FDSC2
    rts
FDSC2:
    sta FNAME,x
    inx
    clc
    rts

;; Searches the directory for the first file <FNAME> matches.
;;
;; It passes over deleted entries and files being written, and stops at the first entry never used. It notes the first
;; entry a new file can have, in DHOLES, DHOLED and DHFNUM.
;; In: FNAME = the name, with a question mark matching any character
;; Out: carry = clear when it found one, set when not, CDIRS, CDIRD = its sector and offset, Y = the same offset plus
;;   <NAME_SIZE>, SFNUM = its number, DHOLES = the sector of the free entry it passed, or $FF when it passed none, X =
;;   CURFCB
;; Uses: A
;; See: <CSFDIR>
SFDIR:
    lda #$FF
    sta DHOLES
    sta CDIRS
    sta SFNUM
    lda #128-DFDELN
    sta CDIRD

;; Searches on from the last file found, for the next.
;; In: SFNUM, CDIRS, CDIRD = the last file found
;; Out: X, Y = as <SFDIR> leaves them, and the variables too, carry = clear when it found one, set when not
;; Uses: A
;; See: <SFDIR>
CSFDIR:
    inc SFNUM
    clc
    lda CDIRD
    adc #DFDELN
    bpl SFD2
    inc CDIRS
    lda #DIRECTORY_SECTORS
    cmp CDIRS
    bcc SFD1
    beq SDRTN
SFD1:
    jsr RDDIR
    lda #0
SFD2:
    sta CDIRD
    tay
    lda FILDIR+DFDFL1,y
    beq SFDSH                       ; never used: the end
    bmi SFDSH                       ; deleted
    and #DFDOUT
    bne CSFDIR
    ldx #0
SFD3:
    lda FNAME,x
    cmp #'?'
    beq SFD4
    cmp FILDIR+DFDPFN,y
    bne CSFDIR
SFD4:
    inx
    iny
    cpx #NAME_SIZE
    bne SFD3
    clc
    bcc SDRTN                       ; always
SFDSH:
    lda DHOLES
    bpl SFDSH1
    lda CDIRS
    sta DHOLES
    lda CDIRD
    sta DHOLED
    lda SFNUM
    sta DHFNUM
SFDSH1:
    lda FILDIR+DFDFL1,y
    bmi CSFDIR
    sec
SDRTN:
    ldx CURFCB
    rts

;; Finishes with a file's sector and goes on to the next: writes a new file's sector and starts another, or writes a
;; sector that was updated and reads the next.
;; In: X = the file's control block
;; Out: carry = set at the end of a file being updated, X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, after closing the file if it was in writing; the disk is full (162); and <RDNSO>'s
WRTNXS:
    lda FCBFLG,x
    bmi WRTN1
    asl a                           ; FCBFSM to bit 7
    bpl WRU1
    asl a                           ; 0: not changed
    sta FCBFLG,x
    jsr WRCSIO
    bmi WRNERR
WRU1:
    jmp RDNXTS
WRTN1:
    jsr GETSECTOR

;; Writes a new file's sector, linked to the one in FCBLSN, and starts an empty one.
;; In: X = the file's control block, FCBLSN = the next sector, 0 for none
;; Out: carry = clear, X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, after closing the file
WRTLSEC:
    lda FCBDLN,x
    ldy DRVLBT
    sta (ZSBA),y

;; Writes the sector in the buffer with its count of bytes as it is, linked to the one in FCBLSN, and starts an empty
;; one.
;; In: X = the file's control block, FCBLSN = the next sector, 0 for none
;; Out: carry = clear, X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, after closing the file
WRTN2:
    ; The link: the file's number and the sector's high bits, then its low byte.
    lda FCBLSN+1,x
    ora FCBFNO,x
    ldy DRVMDL
    sta (ZSBA),y
    iny
    lda FCBLSN,x
    sta (ZSBA),y
    jsr WRCSIO
    bpl WRTN5
WRNERR:
    lda DSTATS
    sta FMSTEMP4
    lda #0
    sta FCBOTC,x
    lda FMSTEMP4
    jmp RETURN
WRTN5:
    inc FCBCNT,x
    bne WRTN6
    inc FCBCNT+1,x

;; Starts an empty sector: the one in FCBLSN.
;; In: X = the file's control block
;; Out: carry = clear
;; Uses: A
;; Keeps: X, Y
WRTN6:
    jsr MVLSN
    lda #0
    sta FCBLSN,x
    sta FCBLSN+1,x
    sta FCBDLN,x
    lda DRVMDL
    sta FCBMLN,x
    clc
    rts

;; Writes a file's current sector.
;; In: X = the file's control block
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y
WRCSIO:
    sec

;; Reads or writes a file's current sector.
;; In: X = the file's control block, carry = set to write
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y
RWCSIO:
    lda FCBCSN+1,x
    ldy FCBCSN,x
    jmp DSIO

;; Makes the linked sector the current one: FCBLSN to FCBCSN.
;; In: X = the file's control block
;; Uses: A
;; Keeps: X, Y
MVLSN:
    lda FCBLSN,x
    sta FCBCSN,x
    lda FCBLSN+1,x
    sta FCBCSN+1,x
    rts

;; Goes on to a file's next sector to read, first finishing with the one that is there if the file is open to write.
;; In: X = the file's control block
;; Out: carry = set at the end of the file, X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, or the sector is another file's (164)
;; See: <WRTNXS>
RDNXTS:
    lda FCBFLG,x
    beq RDNSO
    jmp WRTNXS

;; Reads the sector in FCBLSN.
;; In: X = the file's control block
;; Out: carry = set at the end of the file, when FCBLSN is 0, X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, or the sector is another file's (164), unless the command is a delete: that ends it there
RDNSO:
    lda FCBLSN,x
    ora FCBLSN+1,x
    bne RDNS1
    sec
    rts
RDNS1:
    ; The link, after the data: the file's number and the next sector's high bits, its low byte, then the count of
    ; bytes.
    jsr MVLSN
    clc
    jsr RWCSIO
    bmi RDIOER
    ldy DRVMDL
    lda (ZSBA),y
    and #<(~LMASK)
    cmp FCBFNO,x
    bne RDFNMM
    lda (ZSBA),y
    and #LMASK
    sta FCBLSN+1,x
    iny
    lda (ZSBA),y
    sta FCBLSN,x
    iny
    lda (ZSBA),y
    pha

    ; In a DOS 1 file only a short sector, with bit 7 set, has a count there.
    lda FCBSLT,x
    bne RDNS3
    pla
    bmi RDNS2
    lda #DATA_128
RDNS2:
    and #SHORT_COUNT
    pha
RDNS3:
    pla
    sta FCBMLN,x
    lda #0
    sta FCBDLN,x
    clc
    rts
RDIOER:
    jsr ERRIO
RDFNMM:
    lda ICCOM,x
    cmp #DELETE_COMMAND
    beq RDDELE
    jsr ERFNMM
RDDELE:
    sec
    rts

;; Reads the directory's sector CDIRS into <FILDIR>.
;; In: CDIRS = the sector, 0 to 7, DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; Errors: SIO's
RDDIR:
    clc
    bcc DIRIO

;; Writes <FILDIR> to the directory's sector CDIRS.
;; In: CDIRS = the sector, 0 to 7, DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; Errors: SIO's
WRTDIR:
    sec
DIRIO:
    php
    lda #>FILDIR
    sta DBUFHI
    lda #<FILDIR
    sta DBUFLO
    clc
    lda CDIRS
    adc #<(VTOC_SECTOR+1)
    tay
    lda #>(VTOC_SECTOR+1)
    adc #0
    jmp DSYSIO

;; Reads the drive's VTOC into its buffer, unless one is there that has yet to be written.
;; In: ZDRVA = the drive's buffer, DUNIT = the drive
;; Uses: A, X, Y
;; Errors: SIO's
RDVTOC:
    ldy #DVDWRQ
    lda (ZDRVA),y
    beq RDVGO
    rts
RDVGO:
    clc
    bcc VTIO

;; Writes the drive's VTOC from its buffer.
;; In: ZDRVA = the drive's buffer, DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; Errors: SIO's
WRTVTOC:
    ldy #DVDWRQ
    lda #0
    sta (ZDRVA),y
    sec
VTIO:
    php
    lda ZDRVA+1
    sta DBUFHI
    lda ZDRVA
    sta DBUFLO
    ldy #<VTOC_SECTOR
    lda #>VTOC_SECTOR

;; Reads or writes a sector of the VTOC or the directory.
;; In: A = the sector's high byte, Y = its low byte, a byte of flags pushed, with carry set to write
;; Out: X = CURFCB
;; Uses: A, Y
;; Errors: SIO's, or 163 for a status of $83, which SIO doesn't give for a disk
DSYSIO:
    plp
    ldx DRVTYP
    jsr BSIO
    bmi DSIOER
    rts
DSIOER:
    cmp #BAD_DATA
    beq DSYSER
    jmp ERRIO
DSYSER:
    jmp ERRSYS

;; Reads the VTOC and writes it back, so that a protected disk stops a write at its start.
;; In: ZDRVA = the drive's buffer, DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; Errors: SIO's
OPVTOC:
    jsr RDVTOC
    jmp WRTVTOC

;; Frees a file's current sector, in the VTOC's buffer.
;; In: X = the file's control block, ZDRVA = the drive's buffer
;; Uses: A, Y, FCBCSN
;; Keeps: X
FRESECT:
    lda FCBCSN,x
    ora FCBCSN+1,x
    beq FSRTS

    ; Divided by 8, the sector's number gives the map's byte, and the rest the bit, from bit 7 down.
    lda #0
    ldy #3
FS1:
    lsr FCBCSN+1,x
    ror FCBCSN,x
    ror a
    dey
    bne FS1
    ldy #5
FS2:
    ror a
    dey
    bne FS2
    tay
    lda #0
    sec
FS3:
    ror a
    dey
    bpl FS3
    pha
    lda FCBCSN,x
    adc #DVDSMP
    tay
    pla
    ora (ZDRVA),y
    sta (ZDRVA),y
    ldy #DVDNSA
    lda (ZDRVA),y
    clc
    adc #1
    sta (ZDRVA),y
    iny
    lda (ZDRVA),y
    adc #0
    sta (ZDRVA),y
FSRTS:
    rts

;; Takes the disk's first free sector for a file, in the VTOC's buffer.
;; In: X = the file's control block, ZDRVA = the drive's buffer
;; Out: FCBLSN = the sector, A = its high byte
;; Uses: Y
;; Keeps: X
;; Errors: the disk is full (162)
GETSECTOR:
    ldy #DVDSMP-1
GS1:
    iny
    cpy #DVDSMP+MAP_BYTES
    bcs GSERR
    lda (ZDRVA),y
    beq GS1
    sty FMSTEMP1
    pha
    sec
    ldy #DVDNSA
    lda (ZDRVA),y
    sbc #1
    sta (ZDRVA),y
    iny
    lda (ZDRVA),y
    sbc #0
    sta (ZDRVA),y
    iny                             ; the VTOC is to be written: Y is DVDWRQ
    lda #$FF
    sta (ZDRVA),y
    pla
    ldy #$FF
GS2:
    iny
    asl a
    bcc GS2
    sty FMSTEMP2
GS3:
    ; Shifted back, the bit is clear.
    lsr a
    dey
    bpl GS3
    ldy FMSTEMP1
    sta (ZDRVA),y

    ; The sector's number is the byte's place times 8, plus the bit's.
    sec
    lda FMSTEMP1
    sbc #DVDSMP
    ldy #0
    sty FMSTEMP1
GS4:
    asl a
    rol FMSTEMP1
    iny
    cpy #3
    bcc GS4
    clc
    adc FMSTEMP2
    sta FCBLSN,x
    lda FMSTEMP1
    adc #0
    sta FCBLSN+1,x
    rts
GSERR:
    jmp ERRNSA

;; Sets a command up: where to return to, and the file's drive and sector buffer.
;; In: X = the IOCB's offset, ICDNOZ = the drive
;; Out: CURFCB = X, ENTSTK = the stack as the command's own return needs it, ZDRVA = the drive's VTOC buffer, ZSBA =
;;   the file's sector buffer, DRVTYP, DRVMDL, DRVLBT = the drive's type and its sectors' offsets, DUNIT = the drive
;; Uses: A, Y
;; Keeps: X
;; Errors: no such drive (160), no buffer free (161)
;; See: <RETURN>
SETUP:
    lda #FIRST_ERROR
    sta ERRNO
    stx CURFCB
    tsx
    inx                             ; past SETUP's return address
    inx
    stx ENTSTK
    ldx CURFCB
    ldy ICDNOZ
    sty DUNIT
    dey
    lda DBUFAL,y
    sta ZDRVA
    lda DBUFAH,y
    sta ZDRVA+1
    lda DRVTBL,y
    beq DERR1
    sta DRVTYP
    tay
    lda DRVMDL,y
    sta DRVMDL
    lda DRVLBT,y
    sta DRVLBT

    ; The file's buffer, or for one just opened the first that is free, or two together for 256-byte sectors.
    ldy FCBBUF,x
    dey
    bpl SSBA
    ldy #0
GSB1:
    lda SECTBL,y
    beq GSB4
GSB2:
    iny
    cpy #SECTOR_BUFFERS
    bcc GSB1
GSB3:
    jmp ERRNSB
GSB4:
    lda DRVTYP
    lsr a
    bcs GSB5
    iny
    cpy #SECTOR_BUFFERS
    bcs GSB3
    lda SECTBL,y
    bne GSB2
    dey
    lda #$80
    sta SECTBL+1,y
GSB5:
    lda #$80
    sta SECTBL,y
    tya
    sta FCBBUF,x
    inc FCBBUF,x                    ; so 0 is no buffer

;; Points ZSBA at a sector buffer.
;; In: Y = the buffer's number, from 0
;; Out: ZSBA = its address
;; Uses: A
;; Keeps: X, Y
SSBA:
    lda SABUFL,y
    sta ZSBA
    lda SABUFH,y
    sta ZSBA+1
    rts
DERR1:
    jmp ERRDNO

;; Gives up a file's sector buffer.
;; In: X = the file's control block, DRVTYP = its drive's type
;; Uses: A, Y
;; Keeps: X
FRESBUF:
    ldy FCBBUF,x
    beq FSBR
    dey
    lda #0
    sta FCBBUF,x
    sta SECTBL,y
    lda DRVTYP
    lsr a
    bcs FSBR
    lsr a
    sta SECTBL+1,y
FSBR:
    rts

;; Reads or writes a sector of a file, in its buffer.
;; In: A = the sector's high byte, Y = its low byte, carry = set to write, ZSBA = the buffer
;; Out: A = the status, negative = set on an error, X = CURFCB
;; Uses: Y
;; See: <BSIO>
DSIO:
    pha
    lda ZSBA
    sta DBUFLO
    lda ZSBA+1
    sta DBUFHI
    pla
    ldx DRVTYP
    jsr BSIO
    rts

;; Writes DOS to a file just opened as DOS.SYS: the boot sectors, and all of the file but its last sector, which stays
;; in the buffer for the close to write.
;; In: X = the file's control block
WRTDOS:
    ldy FCBCSN,x
    lda FCBCSN+1,x
    jsr SETDSO
    jsr WD0
    jmp GREAT

;; Writes the boot sectors with no DOS.SYS to load.
;; In: DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; See: <SETDSO>
DELDOS:
    lda #0
WRTSCO:
    sta DFSFLG
    lda #>FMSORG
    sta DBUFHI
    lda #<FMSORG
    sta DBUFLO
    lda #0
    sta DAUX1
    sta DAUX2
WRNBS:
    inc DAUX1
    ldx #DRIVE_128
    sec
    jsr BSIOR
    clc
    lda DBUFLO
    adc #$80
    sta DBUFLO
    lda DBUFHI
    adc #0
    sta DBUFHI
    lda DAUX1
    cmp BRCNT
    bne WRNBS
    rts

;; Makes the boot sectors load DOS.SYS from a sector, and writes them.
;; In: A = the sector's high byte, Y = its low byte, DRVTYP, DRVMDL = the drive's, DUNIT = the drive
;; Out: X = CURFCB
;; Uses: A, Y
;; See: <DELDOS>
SETDSO:
    sty DFLINK
    sta DFLINK+1
    lda DRVTYP
    sta DFSFLG
    ldy DRVMDL
    sty BLDISP
    bne WRTSCO                      ; always

;; Writes DOS, from <DFLADR> to <SASA>, to a file.
;; In: X = the file's control block
;; Uses: A, Y, ZBUFP
;; Keeps: X
;; See: <WRTDOS>
WD0:
    lda DFLADR
    sta ZBUFP
    lda DFLADR+1
    sta ZBUFP+1
WD1:
    ldy #0
WD2:
    lda (ZBUFP),y
    sta (ZSBA),y
    iny
    cpy DRVMDL
    bcc WD2
    tya
    sta FCBDLN,x
    jsr INCBA
    cmp SASA+1
    bcc WD3
    bne WD4
    lda ZBUFP
    cmp SASA
    bcc WD3
    bne WD4
WD3:
    jsr WRTNXS
    jmp WD1
WD4:
    rts

;; Tells whether a name is DOS.SYS.
;; In: FNAME = the name
;; Out: zero = set when it is
;; Uses: A, Y
;; Keeps: X
TSTDOS:
    ldy #NAME_SIZE
TDF1:
    lda FNAME-1,y
    cmp DFN-1,y
    bne DFN-1
    dey
    bne TDF1
TDFR:
    rts

;; The name <TSTDOS> looks for, as <FNAME> has it.
DFN:
    .byte "DOS     SYS "

;; Ends a command with an error: each entry is a number one higher than the next one's.
;;
;; ERRNO starts at <FIRST_ERROR>, and the entries run on from one to the next, each adding 1. ERDBAD, 173, is a format
;; with a bad sector.
;; In: ERRNO = <FIRST_ERROR>, from <SETUP>
;; See: <RETURN>
ERDBAD:
    inc ERRNO

;; Error 172: the file is a DOS 1 file, which can't be appended to.
ERAPO:
    inc ERRNO

;; Error 171: a point in a file that is open to write or append.
ERRPOT:
    inc ERRNO

;; Error 170: there is no such file.
ERFNF:
    inc ERRNO

;; Error 169: the directory is full, at 64 files.
ERDFULL:
    inc ERRNO

;; Error 168: a command or open mode there isn't.
ERDVDC:
    inc ERRNO

;; Error 167: the file is locked.
ERFLOCK:
    inc ERRNO

;; Error 166: a point past the end of the sector's data, or to sector 0.
ERRPDL:
    inc ERRNO

;; Error 165: a bad file name.
ERRFN:
    inc ERRNO

;; Error 164: a sector that isn't the file's.
ERFNMM:
    inc ERRNO

;; Error 163: a system error in reading or writing the VTOC or the directory.
ERRSYS:
    inc ERRNO

;; Error 162: the disk is full.
ERRNSA:
    inc ERRNO

;; Error 161: too many files are open: no sector buffer is free.
ERRNSB:
    inc ERRNO

;; Error 160: there is no such drive, or DOS has no buffer for it.
ERRDNO:
    inc ERRNO
    lda ERRNO

;; Returns from a command to CIO, from any depth.
;; In: A = the status, ENTSTK, CURFCB = as <SETUP> set them
;; Out: Y = the status, A = SVDBYT, the byte read, X = the IOCB's offset
RETURN:
    ldx CURFCB
    sta ICSTA,x
    ldx ENTSTK
    txs
    ldx CURFCB
    tay
    lda SVDBYT
    rts

;; Ends a command with SIO's error, or, if there was none, as done.
;; In: DSTATS = SIO's status
;; See: <RETURN>, <FGREAT>
ERRIO:
    lda DSTATS
    bmi RETURN

;; Ends a command that has finished with its file: frees the sector buffer.
;; See: <RETURN>
FGREAT:
    ldx CURFCB
    jsr FRESBUF

;; Ends a command that succeeded.
;; See: <RETURN>
GREAT:
    lda #SUCCES
    bne RETURN

;; Ends a read, or a write to a file being updated, at the end of the file, 136.
;; See: <RETURN>
ERREOF:
    lda #EOFERR
    bmi RETURN
