;; THE FILE MANAGER'S ENTRY POINTS
;;
;; CIO calls the file manager through DFMSDH, the D: handler's vectors, with X the IOCB's offset, which is also its
;; file control block's in <FCBFNO> and the tables after it. Each entry sets up with <SETUP> and leaves through
;; <RETURN>, which puts the stack back as it was, so any routine below can end the call with an error.

;; The D: handler's vectors, for HATABS: each routine's address less 1, as CIO calls them.
DFMSDH:
    .word DFMOPN-1
    .word DFMCLS-1
    .word DFMGET-1
    .word DFMPUT-1
    .word DFMSTA-1
    .word DFMDDC-1

    .byte $07, $85, $44, $AD, $0A, $07, $8D, $D6, $12 ; leftover: unused room before DINIT

;; Sets the file manager up: a VTOC buffer for each drive, the sector buffers, MEMLO above them all, and D: in HATABS.
;;
;; It is at a fixed address, so a program can change <SABYTE> or <DRVBYT> and call it. No file may be open.
;; In: SABYTE = the files that can be open at once, DRVBYT = the drives
;; Uses: A, X, Y, ZBUFP, DUNIT, DCOMND
;; See: <SASA>
DINIT:
    ; The buffers go from SASA on, ZBUFP.
    lda SASA
    sta ZBUFP
    lda SASA+1
    sta ZBUFP+1

    ; The drives, D8: first.
    lda DRVBYT
    sta FMSTEMP1
    ldx #7
DIA:
    stx FMSTEMP2
    asl FMSTEMP1                    ; the drive's bit to carry
    bcs DIHAVE
    lda #DRIVE_NONE
    sta DRVTBL,x
    sta DBUFAL,x
    sta DBUFAH,x
    beq DIDDEC
DIHAVE:
    ; A drive: no VTOC in its buffer. Its status says how long its sectors are.
    ldy #DVDWRQ
    lda #0
    sta (ZBUFP),y
    inx
    stx DUNIT
    lda #DISK_STATUS
    sta DCOMND
    jsr DSKINV
    ldy #DRIVE_256
    lda DVSTAT
    and #STATUS_256
    bne DI256
    dey                             ; DRIVE_128
DI256:
    tya
    ldx FMSTEMP2
    sta DRVTBL,x
    lda ZBUFP
    sta DBUFAL,x
    lda ZBUFP+1
    sta DBUFAH,x
    jsr DINCBP
    dey                             ; a 256-byte sector takes two buffers
    beq DIDDEC
    jsr DINCBP
DIDDEC:
    dex
    bpl DIA

    ; The sector buffers: 0 in SECTBL for a free one, a negative number for one there isn't.
    ldy SABYTE
    ldx #0
DINXTS:
    lda #0
    dey
    bpl DISETS
    tya
DISETS:
    sta SECTBL,x
    tya
    bmi DISNI
    lda ZBUFP
    sta SABUFL,x
    lda ZBUFP+1
    sta SABUFH,x
    jsr DINCBP
DISNI:
    inx
    cpx #SECTOR_BUFFERS
    bne DINXTS

    ; Memory is free from here.
    lda ZBUFP
    sta MEMLO
    lda ZBUFP+1
    sta MEMLO+1
    jmp CLRFCB

;; Moves ZBUFP on by 128 bytes.
;; Uses: A
;; Keeps: X, Y
DINCBP:
    clc
    lda ZBUFP
    adc #$80
    sta ZBUFP
    lda ZBUFP+1
    adc #0
    sta ZBUFP+1
    rts

;; Clears the file control blocks but for the first byte, and puts the D: handler in HATABS, in D:'s place or the first
;; empty one.
;; Uses: A, Y
;; See: <DINIT>, <DFMSDH>
CLRFCB:
    ldy #FCB_AREA-1
    lda #0
CFCBX:
    sta FCBFNO,y
    dey
    bne CFCBX
    ldy #0
ADI1:
    lda HATABS,y
    beq ADI2
    cmp #'D'
    beq ADI2
    iny
    iny
    iny
    cpy #HATABS_USED
    bne ADI1
    brk                             ; no room for D: in the table: it can't go on
ADI2:
    lda #'D'
    sta HATABS,y
    lda #<DFMSDH
    sta HATABS+1,y
    lda #>DFMSDH
    sta HATABS+2,y
    rts

;; Opens a file (CIO's OPEN), or the directory as a file of text.
;;
;; The open mode, ICAX1, is OPIN to read, OPOUT to write a new file, OPIN+OPOUT to update one in place, OPOUT+OPAPND
;; to add to one's end, or OPIN+OPDIR (or anything with OPDIR) for the directory.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the file name, ICAX1 = the mode
;; Errors: a mode there isn't (168), and those of <FNDCODE>, <SFDIR> and the sectors' reads and writes
;; See: <LISTDIR>
DFMOPN:
    jsr SETUP
    jsr FNDCODE
    lda ICAX1,x
    sta FCBOTC,x
    and #OPDIR
    beq OPN1
    jmp LISTDIR
OPN1:
    jsr SFDIR
    php
    lda FCBOTC,x
    cmp #OPIN
    beq DFOIN
    cmp #OPOUT
    beq DFOOUT
    cmp #OPIN+OPOUT
    beq DFOUPD
    cmp #OPOUT+OPAPND
    beq DFOAPN
    jmp ERDVDC
DFOIN:
    ; To read. SFDIR's carry is set when there is no such file.
    plp
    bcs OPNER1
    bcc DFOUI
DFOUPD:
    ; To update.
    plp
    bcs OPNER1
    jsr TSTLOCK
DFOUI:
    jsr DFRDSU
    jmp GREAT
OPNER1:
    jmp ERFNF
DFOAPN:
    ; To append: the new sectors go in a chain of their own, which the close links to the file's.
    plp
    bcs OPNER1
    ldy CDIRD
    lda FILDIR+DFDFL1,y
    and #DFDNLD
    beq APOER
    jsr TSTLOCK
    jsr OPVTOC
    jsr GETSECTOR
    sta FCBSSN+1,x
    lda FCBLSN,x
    sta FCBSSN,x
    jmp DHFOX2
APOER:
    jmp ERAPO
DFOOUT:
    ; To write: over the old file, if there is one, its sectors freed first.
    plp
    bcs DFOX1
    jsr XDEL0
    ldy CDIRD
    jmp OPN1A
DFOX1:
    ; A new file, in the directory's first free entry.
    lda DHOLES
    bmi OPNER2
    sta CDIRS
    jsr RDDIR
    lda DHOLED
    sta CDIRD
    lda DHFNUM
    sta SFNUM
    jsr OPVTOC
    ldy CDIRD
    ldx #NAME_SIZE-1
    lda #' '
OPN1B:
    sta FILDIR+DFDPFN,y
    iny
    dex
    bpl OPN1B
    ldx CURFCB
OPN1A:
    jsr GETSECTOR
    ldy CDIRD
    sta FILDIR+DFDSSN+1,y
    lda FCBLSN,x
    sta FILDIR+DFDSSN,y
    lda #DFDINU|DFDOUT|DFDNLD
    sta FILDIR+DFDFL1,y
    lda #0
    sta FILDIR+DFDCNT+1,y
    sta FILDIR+DFDCNT,y
    ldx #0
OPN2:
    lda FNAME,x
    cmp #'?'                        ; a wild card in a new name leaves the blank, or the old name's character
    beq OPN2A
    sta FILDIR+DFDPFN,y
OPN2A:
    iny
    inx
    cpx #NAME_SIZE
    bcc OPN2
    ldx CURFCB
    jsr WRTDIR
DHFOX2:
    jsr SETFCB
    jsr WRTN6
    lda #FCBFAS
    sta FCBFLG,x

    ; DOS.SYS is DOS itself, from memory, and the boot sectors.
    jsr TSTDOS
    bne DHFOX3
    jmp WRTDOS
DHFOX3:
    jmp GREAT
OPNER2:
    jsr ERDFULL

;; Clears a file's control block and gives it the file's number.
;; In: X = the file's control block, SFNUM = the file's number
;; Uses: A
;; Keeps: X, Y
SETFCB:
    lda #0
    sta FCBFLG,x

    ; The number goes in bits 2-7, as it does in each sector.
    lda SFNUM
    asl a
    asl a
    sta FCBFNO,x
    lda #0
    sta FCBDLN,x
    sta FCBCNT,x
    sta FCBCNT+1,x
    rts

;; Sets a file's control block up to read it from its start, and reads its first sector.
;; In: X = the file's control block, CDIRD = its directory entry
;; Out: carry = set when the file is empty, X = CURFCB
;; Uses: A, Y
;; See: <RDNSO>
DFRDSU:
    jsr SETFCB
    ldy CDIRD
    lda FILDIR+DFDFL1,y
    and #DFDNLD
    sta FCBSLT,x
    lda FILDIR+DFDSSN,y
    sta FCBLSN,x
    lda FILDIR+DFDSSN+1,y
    sta FCBLSN+1,x
    jsr RDNSO
    rts

;; Writes a byte to a file (CIO's PUT BYTE).
;;
;; A CIO command that puts bytes may have its middle written straight from the caller's buffer, whole sectors at a time
;; (<WTBUR>). Then the byte CIO passed has gone with them, and the next is taken from after them.
;; In: A = the byte, X = the IOCB's offset
;; Errors: the file isn't open to write (168), it is being updated and has ended (136)
DFMPUT:
    sta SVDBYT
    lda ICDNO,x
    sta ICDNOZ
    jsr SETUP

    ; BASIC and others call this through the IOCB's put-byte vector, not from CIO: the return address is then below the
    ; OS, and CIO's zero page isn't theirs to use.
    ldy ENTSTK
    lda STAK,y
    cmp #OSBTM
    bcs FRMCIO
    lda #0
    sta ICCOMZ
FRMCIO:
    lda FCBOTC,x
    and #OPOUT
    beq PUTER
    ldy FCBDLN,x
    tya
    cmp FCBMLN,x
    bcc PUT1
    jsr WRTNXS
    bcs PEOF
    jsr WTBUR
    ldy #0
    bcs PUT1
    lda (ICBALZ),y
    sta SVDBYT
PUT1:
    inc FCBDLN,x
    lda SVDBYT
    sta (ZSBA),y
    lda #FCBFSM
    ora FCBFLG,x
    sta FCBFLG,x
    jmp GREAT
PUTER:
    jmp ERDVDC
PEOF:
    jmp ERREOF

;; Writes whole sectors straight from the caller's buffer, when it can: a new file, and a CIO command that puts bytes
;; rather than a record.
;; In: X = the file's control block, its sector buffer empty
;; Out: carry = clear when it wrote some, with ICBALZ/ICBAHZ and ICBLLZ/ICBLHZ moved past them
;; Uses: A, Y
;; Keeps: X
;; See: <RTBUR>
WTBUR:
    lda FCBFLG,x
    bpl NOBURST
    bmi TBURST                      ; always: FCBFAS is bit 7

;; Reads whole sectors straight to the caller's buffer, when it can: a CIO command that gets bytes rather than a
;; record.
;;
;; Each sector goes to the buffer whole, its link too, and the next sector's data goes over the link.
;; In: X = the file's control block, its sector buffer used up
;; Out: carry = clear when it tried, with ICBALZ/ICBAHZ and ICBLLZ/ICBLHZ moved past what it read
;; Uses: A, Y
;; Keeps: X
;; See: <WTBUR>
RTBUR:
    lda #0
TBURST:
    sta BURTYP
    lda ICCOMZ
    and #CIO_BYTES
    beq NOBURST
    jsr TBLEN
    bcs NOBURST

    ; The caller's buffer takes the sector buffer's place.
    lda ICBALZ
    sta ZSBA
    lda ICBAHZ
    sta ZSBA+1
NXTBUR:
    lda BURTYP
    bmi WRBUR
    jsr RDNXTS
    bcc BBINC
    bcs BUREOF
NOBURST:
    sec
    rts
WRBUR:
    ; The sector's link goes over the caller's three bytes after the data, so they are saved around it.
    lda DRVMDL
    sta FCBDLN,x
    tay
    lda (ZSBA),y
    sta SVD1
    iny
    lda (ZSBA),y
    sta SVD2
    iny
    lda (ZSBA),y
    sta SVD3
    jsr WRTNXS
    ldy DRVMDL
    lda SVD1
    sta (ZSBA),y
    iny
    lda SVD2
    sta (ZSBA),y
    iny
    lda SVD3
    sta (ZSBA),y
BBINC:
    clc
    lda ZSBA
    adc FCBMLN,x
    sta ZSBA
    lda ZSBA+1
    adc #0
    sta ZSBA+1
    sec
    lda ICBLLZ
    sbc FCBMLN,x
    sta ICBLLZ
    lda ICBLHZ
    sbc #0
    nop                             ; filler
    sta ICBLHZ
    jsr TBLEN
    bcc NXTBUR
BUREOF:
    lda ZSBA
    sta ICBALZ
    lda ZSBA+1
    sta ICBAHZ
    ldy FCBBUF,x
    dey
    jsr SSBA
BURST:
    clc
    rts

;; Tells whether the caller's buffer has room for a whole sector, link and all.
;; In: DRVTYP = the drive type, ICBLLZ/ICBLHZ = the bytes left
;; Out: carry = clear when it has
;; Uses: A
;; Keeps: X, Y
TBLEN:
    lda DRVTYP
    cmp #DRIVE_128
    bne TBL256
    lda ICBLLZ
    bmi BURST
TBL256:
    lda ICBLHZ
    bne BURST
    sec
    rts

;; Reads a byte of a file (CIO's GET BYTE), or of the directory's text.
;; In: X = the IOCB's offset
;; Out: A = the byte, Y = the status: 3, not an error, with the file's last byte
;; Errors: the end of the file (136)
;; See: <GDCHAR>, <RTBUR>
DFMGET:
    jsr SETUP
    lda FCBOTC,x
    and #OPDIR
    beq GET1
    jmp GDCHAR
GET1:
    lda FCBDLN,x
    cmp FCBMLN,x
    bcc GET2
    jsr RTBUR                       ; any whole sectors first
    jsr RDNXTS
    bcc GET1
GEOF:
    jmp ERREOF
GET2:
    tay
    lda (ZSBA),y
    sta SVDBYT
    iny
    tya
    sta FCBDLN,x
EFLOOK:
    ; The last byte is the one with no next sector and nothing after it in this one.
    ldy FCBLSN,x
    bne GET3
    ldy FCBLSN+1,x
    bne GET3
    cmp FCBMLN,x
    bcc GET3
    lda #LAST_BYTE
    jmp RETURN
GET3:
    jmp GREAT

;; Tells whether a file is there and unlocked (CIO's STATUS).
;; In: X = the IOCB's offset, ICBAL/ICBAH = the file name
;; Errors: there is no such file (170), it is locked (167)
DFMSTA:
    jsr SETUP
    jsr FNDCODE
    jsr SFDIR
    bcs SFNF
    jsr TSTLOCK
    jmp GREAT
SFNF:
    jmp ERFNF

;; Closes a file (CIO's CLOSE): writes what is left of it, its directory entry and the VTOC.
;; In: X = the IOCB's offset
DFMCLS:
    jsr SETUP
    lda FCBOTC,x
    and #OPOUT
    beq CLDONE
    rol FCBFLG,x                    ; FCBFAS to carry
    bcc CLUPDT

    ; A new file or an append: the last sector, then the directory entry's sector count.
    jsr WRTLSEC
    jsr RRDIR
    lda FCBCNT+1,x
    pha
    lda FCBCNT,x
    pha
    lda FCBOTC,x
    and #OPAPND
    beq CLOUT

    ; An append: the old file's last sector gets a link to the new sectors.
    jsr DFRDSU
APP1:
    jsr RDNXTS
    bcc APP1
    lda FCBSSN,x
    sta FCBLSN,x
    lda FCBSSN+1,x
    sta FCBLSN+1,x
    jsr WRTN2
CLOUT:
    ldy CDIRD
    clc
    pla
    adc FILDIR+DFDCNT,y
    sta FILDIR+DFDCNT,y
    pla
    adc FILDIR+DFDCNT+1,y
    sta FILDIR+DFDCNT+1,y
    lda #DFDINU|DFDNLD
    sta FILDIR+DFDFL1,y
    jsr WRTDIR
    jsr WRTVTOC
CLDONE:
    lda #0
    sta FCBOTC,x
    jmp FGREAT
CLUPDT:
    ; An update: write the sector, if it was changed.
    rol FCBFLG,x                    ; FCBFSM to carry
    bcc CLDONE
    jsr WRCSIO
    jmp CLDONE

;; Reads the directory sector of an open file's entry, shifting its FCBFNO away.
;; In: X = the file's control block
;; Out: CDIRS, CDIRD = the entry's sector and offset, SFNUM = the file's number
;; Uses: A, X, Y, FCBFNO
RRDIR:
    lda FCBFNO,x
    lsr a
    lsr a
    sta SFNUM

    ; The number's top three bits are the sector, and the other three the entry.
    jsr FNSHFT
    sta CDIRS
    jsr FNSHFT
    jsr FNSHF1
    asl a                           ; 16 bytes to an entry
    sta CDIRD
    jmp RDDIR

;; Takes the top three bits of FCBFNO.
;; In: X = the file's control block
;; Out: A = the three bits
;; Uses: Y
;; Keeps: X
FNSHFT:
    lda #0

;; Shifts the top three bits of FCBFNO into A.
;; In: X = the file's control block
;; Out: A = A times 8, plus the three bits
;; Uses: Y
;; Keeps: X
FNSHF1:
    ldy #3
FNSHF2:
    asl FCBFNO,x
    rol a
    dey
    bne FNSHF2
    rts

;; Runs a command CIO doesn't know (its SPECIAL entry): rename, delete, lock, unlock, point, note or format.
;; In: X = the IOCB's offset, ICCOM = the command (<RENAME_COMMAND> and those after it)
;; Errors: a command there isn't (168)
;; See: <DVDCVT>
DFMDDC:
    jsr SETUP
    lda ICCOM,x
    cmp #FORMAT_COMMAND
    beq XFV
    cmp #MAXDDC
    bcs DVDCER
    sec
    sbc #RENAME_COMMAND
    bcc DVDCER
    asl a
    tay
    lda DVDCVT,y
    pha
    lda DVDCVT+1,y
    pha
    rts                             ; to the routine

;; The commands' routines, less 1 and high byte first, as <DFMDDC> pushes them.
DVDCVT:
    .dbyt XRENAME-1
    .dbyt XDELETE-1
    .dbyt DVDCER-1                  ; $22, which there isn't
    .dbyt XLOCK-1
    .dbyt XUNLOCK-1
    .dbyt XPOINT-1
    .dbyt XNOTE-1
.assert (*-DVDCVT)/2 = MAXDDC-RENAME_COMMAND, "DVDCVT has an entry for each command."

DVDCER:
    jmp ERDVDC
XFV:
    jmp XFORMAT

;; Renames every file the name matches: "D:OLD,NEW". A wild card in the new name keeps the old one's character.
;;
;; It doesn't look for a file that has the new name already. When either name is DOS.SYS, given in
;; full, it rewrites the boot sectors to match.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the names
;; Errors: there is no such file (170), it is locked (167), a bad name (165)
XRENAME:
    jsr FNDCODE
    sty FMSTEMP2                    ; where the first name ended
    jsr SFDIR
    bcc XRN1
    jmp ERFNF
XRN1:
    jsr TSTLOCK
    jsr TSTDOS
    bne XRN1A
    jsr DELDOS
XRN1A:
    ldy FMSTEMP2
    jsr FNDCNX
    jsr TSTDOS
    bne XRN1B

    ; The new DOS.SYS starts at this file's first sector.
    ldy CDIRD
    lda FILDIR+DFDSSN+1,y
    pha
    lda FILDIR+DFDSSN,y
    tay
    pla
    jsr SETDSO
XRN1B:
    ldx #0
    ldy CDIRD
XRN2:
    lda FNAME,x
    cmp #'?'
    beq XRN3
    sta FILDIR+DFDPFN,y
XRN3:
    iny
    inx
    cpx #NAME_SIZE
    bcc XRN2
    ldx CURFCB
    jsr WRTDIR

    ; The old name again, for the next match.
    jsr FNDCODE
    jsr CSFDIR
    bcc XRN1
    jmp FGREAT

;; Deletes every file the name matches.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the file name
;; Errors: there is no such file (170), it is locked (167)
XDELETE:
    jsr FNDCODE
    jsr SFDIR
    bcs DFNF
XDELX:
    jsr XDEL0
    jsr TSTDOS
    bne XDELY
    jsr DELDOS
XDELY:
    jsr WRTDIR
    jsr CSFDIR
    bcc XDELX
    jsr WRTVTOC
    jmp FGREAT

;; Deletes the file SFDIR found: marks its directory entry, in memory, and frees its sectors, in the VTOC's buffer.
;; In: X = the IOCB's offset, CDIRD = the file's directory entry
;; Uses: A, Y
;; Keeps: X
;; Errors: it is locked (167)
;; See: <WRTDIR>, <WRTVTOC>
XDEL0:
    jsr OPVTOC
    ldy CDIRD
    jsr TSTLOCK
    lda #DFDEDE
    sta FILDIR+DFDFL1,y
    jsr DFRDSU
    jmp XDEL2A
XDEL2:
    jsr RDNXTS
    bcs XDEL4
XDEL2A:
    jsr FRESECT
    jmp XDEL2
XDEL4:
    ldy #DVDWRQ
    lda #$FF
    sta (ZDRVA),y
    rts
DFNF:
    jmp ERFNF

;; Locks every file the name matches, so that it can't be written, renamed or deleted.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the file name
;; Errors: there is no such file (170)
XLOCK:
    lda #DFDLOC
    sta FMSTEMP4
    bne XLCOM

;; Unlocks every file the name matches.
;; In: X = the IOCB's offset, ICBAL/ICBAH = the file name
;; Errors: there is no such file (170)
XUNLOCK:
    lda #0
    sta FMSTEMP4
XLCOM:
    jsr FNDCODE
    jsr SFDIR
    bcc XLC1
    jmp ERFNF
XLC1:
    ldy CDIRD
    lda FILDIR+DFDFL1,y
    and #<(~DFDLOC)
    ora FMSTEMP4
    sta FILDIR+DFDFL1,y
    jsr WRTDIR
    jsr CSFDIR
    bcc XLC1
    jmp FGREAT

;; Checks that a file isn't locked.
;; In: CDIRD = its directory entry
;; Out: Y = CDIRD
;; Uses: A
;; Keeps: X
;; Errors: it is locked (167)
TSTLOCK:
    ldy CDIRD
    lda FILDIR+DFDFL1,y
    and #DFDLOC
    bne TLF
    rts
TLF:
    jmp ERFLOCK

;; Moves an open file to a place that <XNOTE> gave.
;; In: X = the IOCB's offset, ICAX3/ICAX4 = the sector, ICAX5 = the byte in its data
;; Errors: the file is new or being appended to (171), the place isn't in a sector of the file (166; or 164 for another
;;   file's sector)
XPOINT:
    lda FCBFLG,x
    bmi PERR1

    ; In the same sector, only the byte changes.
    lda ICAX4,x
    cmp FCBCSN+1,x
    bne XP1
    lda ICAX3,x
    cmp FCBCSN,x
    beq XP2
XP1:
    lda FCBFLG,x
    beq XP1A
    jsr WRCSIO                      ; the old sector was changed
    lda #0
    sta FCBFLG,x
XP1A:
    lda ICAX4,x
    sta FCBLSN+1,x
    lda ICAX3,x
    sta FCBLSN,x
    jsr RDNSO
    bcs XPERR
XP2:
    lda ICAX5,x
    cmp FCBMLN,x
    bcc XP3
    beq XP3
XPERR:
    jmp ERRPDL
XP3:
    sta FCBDLN,x
    jmp GREAT
PERR1:
    jmp ERRPOT

;; Tells where an open file is.
;; In: X = the IOCB's offset
;; Out: ICAX3/ICAX4 = the sector, ICAX5 = the byte in its data
;; See: <XPOINT>
XNOTE:
    lda FCBDLN,x
    sta ICAX5,x
    lda FCBCSN,x
    sta ICAX3,x
    lda FCBCSN+1,x
    sta ICAX4,x
    jmp GREAT

;; Formats a disk, and writes an empty VTOC and directory and the boot sectors, with no DOS.SYS.
;; In: X = the IOCB's offset
;; Errors: a bad sector (173), and SIO's
XFORMAT:
    lda ZSBA+1
    sta DBUFHI
    lda ZSBA
    sta DBUFLO
    lda #DISK_FORMAT
    sta DCOMND
    lda #DCB_RECEIVE
    sta DSTATS
    ldx DRVTYP
    lda #DISK_ID
    ldy DSKTIM
    jsr DSIO2
    bpl XF0
    cpy #DERROR
    bne XFERR
TSTFMT:
    ; The drive did the format and sent the bad sectors' numbers, which $FFFF ends.
    ldy #0
    lda (ZSBA),y
    cmp #BAD_SECTORS_END
    bne XFBAD
    iny
    lda (ZSBA),y
    cmp #BAD_SECTORS_END
    beq XFERR                       ; A is $FF, so the status is 255
XFBAD:
    jmp ERDBAD
XFERR:
    jmp RETURN
XF0:
    ; An empty VTOC.
    lda #0
    tay
XF1:
    sta (ZDRVA),y
    iny
    bpl XF1
    ldy #0
    lda #VTOC_DOS2
    sta (ZDRVA),y
    iny
    lda #<SECTORS_FREE
    sta (ZDRVA),y
    iny
    iny
    sta (ZDRVA),y
    lda #>SECTORS_FREE
    dey
    sta (ZDRVA),y
    iny
    iny
    sta (ZDRVA),y
    ldy #DVDSMP
    lda #$FF
XF2:
    sta (ZDRVA),y
    iny
    cpy #DVDSMP+MAP_BYTES
    bne XF2
    lda #$0F                        ; sectors 0 to 3: 0 isn't a sector, and the others boot
    ldy #DVDSMP
    sta (ZDRVA),y
    ldy #DVDSMP+VTOC_SECTOR/8       ; the VTOC and the directory's 8 sectors
    lda #0
    sta (ZDRVA),y
    iny
    lda #$7F
    sta (ZDRVA),y
    jsr WRTVTOC

    ; An empty directory.
    lda #0
    tay
XF3:
    sta FILDIR+DFDFL1,y
    iny
    bpl XF3
    lda #DIRECTORY_SECTORS-1
    sta CDIRS
XF4:
    jsr WRTDIR
    dec CDIRS
    bpl XF4
    jsr DELDOS
    jmp FGREAT

;; Opens the directory: finds the first file the name matches, and makes its line of text.
;; In: X = the IOCB's offset, FNAME = the name
;; See: <FDENT>, <LDCNT>, <GDCHAR>
LISTDIR:
    lda #0
    sta FMSTEMP4
LDENT1:
    jsr SFDIR
    bcc LDENT2
    bcs LDCNT

;; Reads the next character of the directory's text, making each line as the last ends.
;;
;; The lines are in the file's sector buffer, and FMSTEMP4, which a lock or unlock uses too, is the next
;; character's place in it.
;; In: X = the IOCB's offset
;; Out: A = the character
;; Errors: the end of the text (136)
GDCHAR:
    bit FMSTEMP4
    bmi LDDONE
    ldy FMSTEMP4
    lda (ZSBA),y
    sta SVDBYT
    inc FMSTEMP4
    cmp #EOL
    bne GDCRTN
    cpy #ENTRY_LINE                 ; a file's line; the count of free sectors, which ends the text, is shorter
    bcs LDENT
    lda #$80
    sta FMSTEMP4
GDCRTN:
    jmp GREAT
LDENT:
    lda #0
    sta FMSTEMP4
    jsr CSFDIR
    bcs LDCNT
LDENT2:
    jsr FDENT
    jmp GREAT
LDCNT:
    ; After the last file: the free sectors, and " FREE SECTORS".
    jsr RDVTOC
    ldy #DVDNSA+1
    lda (ZDRVA),y
    pha
    dey
    lda (ZDRVA),y
    tay
    pla
    jsr CVDX
    ldy #3
    ldx #FSCML-1
MVFSCM:
    lda FSCM,x
    sta (ZSBA),y
    iny
    dex
    bpl MVFSCM
    jsr CVDY
    lda #0
    sta FMSTEMP4
    jmp FGREAT
LDDONE:
    jmp ERREOF

;; The text after the count of free sectors, backwards.
FSCM:
    .byte "SROTCES EERF "

FSCML = *-FSCM                      ;; the characters in <FSCM>

;; Makes a file's line of the directory: a star if it is locked, its name, and its count of sectors.
;; In: CDIRD = its directory entry
;; Out: FMSTEMP4 = 0, the line's start
;; Uses: A, X, Y
;; See: <CVDX>
FDENT:
    ldy #0
    lda #' '
    sta (ZSBA),y
    ldx CDIRD
    lda FILDIR+DFDFL1,x
    and #DFDLOC
    beq LD1
    lda #'*'
    sta (ZSBA),y
LD1:
    iny
    lda #' '
    sta (ZSBA),y
    iny
LD2:
    lda FILDIR+DFDPFN,x
    sta (ZSBA),y
    inx
    iny
    cpy #NAME_SIZE+2
    bcc LD2
    lda #' '
    sta (ZSBA),y
    iny
    sty FMSTEMP4
    ldx CDIRD
    ldy FILDIR+DFDCNT,x
    lda FILDIR+DFDCNT+1,x

;; Puts a number of up to 999 in the line as three digits, and ends the line.
;; In: A = its high byte, Y = its low byte, FMSTEMP4 = where in the line
;; Out: FMSTEMP4 = 0
;; Uses: A, X, Y
CVDX:
    ldx #100
    jsr CVDIGIT
    ldx #10
    jsr CVDIGIT
    tya
    jsr STDIGIT
    ldy #ENTRY_LINE

;; Ends the line, and goes back to its start.
;; In: Y = the end of line's place
;; Out: FMSTEMP4 = 0
;; Uses: A, Y
;; Keeps: X
CVDY:
    lda #EOL
    sta (ZSBA),y
    ldy #0
    sty FMSTEMP4
    rts

;; Puts a number's highest digit in the line.
;; In: A = the number's high byte, Y = its low byte, X = the digit's place value, 100 or 10, FMSTEMP4 = where in the
;;   line
;; Out: A = the rest's high byte, Y = its low byte, FMSTEMP4 = the next place
;; Uses: X
CVDIGIT:
    stx FMSTEMP3
    ldx #$FF
CVD1:
    sta FMSTEMP2
    sty FMSTEMP1
    inx
    sec
    lda FMSTEMP1
    sbc FMSTEMP3
    tay
    lda FMSTEMP2
    sbc #0
    bcs CVD1
    txa

;; Puts a digit in the line.
;; In: A = the digit, FMSTEMP4 = where in the line
;; Out: A = FMSTEMP2, Y = FMSTEMP1, FMSTEMP4 = the next place
;; Keeps: X
STDIGIT:
    ora #'0'
    ldy FMSTEMP4
    sta (ZSBA),y
    inc FMSTEMP4
    lda FMSTEMP2
    ldy FMSTEMP1
    rts
