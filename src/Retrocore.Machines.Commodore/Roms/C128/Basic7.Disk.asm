; COMMODORE 128 BASIC 7.0: DISK, INTERRUPTS AND THE JUMP TABLE ($A07E-$AFFF)

; The disk statements and their parser, BASIC's interrupt handler (sprite movement, collisions, the light pen and
; music), STASH, FETCH and SWAP, -04's patch at $AA6E, the designers' encoded message and the jump table.

;; Runs the CATALOG and DIRECTORY statements (both keywords dispatch here). It accepts only a file pattern, a drive
;; and a unit, opens the directory as a program file (logical file DOSLFN, secondary address $60, name "$", "$d" or
;; "$d:pattern") and prints each entry as its block count followed by the rest of the line, until the drive reports an
;; end or STOP is pressed.
CATALOG:
    JSR DOSPAR
    LDA PARSTS
    AND #$E6
    BEQ CATALOG_PARMS_OK
    JMP SNERR

;; Picks the length of the "$" template: 1 item with no drive or pattern, 2 with a drive only, 4 with a pattern.
CATALOG_PARMS_OK:
    LDY #FCAT
    LDX #1
    LDA PARSTS
    AND #$11
    BEQ DCAT2
    LSR
    BCC DCAT1
    INX
    INX
DCAT1:
    INX
DCAT2:
    TXA
    JSR SENDP
    LDA #0
    TAX
    JSR K_SETBANK
    LDY #$60
    LDX DOSFA
    LDA #DOSLFN
    JSR K_SETLFS
    SEC
    JSR K_OPEN
    BCC DCAT_OPENED
    PHA
    JSR DCAT10
    PLA
    TAX
    JMP ERROR

;; The directory file is open: makes it the input channel and starts reading.
DCAT_OPENED:
    LDX #DOSLFN
    JSR PUT_IO_IN_MAP
    JSR _CHKIN
    LDY #3

;; Reads Y little-endian words and keeps the last in T4: 3 for the first entry (load address, link, and the line
;; number, the drive number in the disk header), 2 for each later one (link, block count).
DCAT3:
    STY T3
DCAT_READ_WORD:
    JSR K_BASIN
    STA T4
    JSR K_READST
    BNE DCAT10
    JSR K_BASIN
    STA T4+1
    JSR K_READST
    BNE DCAT10
    DEC T3
    BNE DCAT_READ_WORD
    LDX T4
    LDA T4+1
    JSR LINPRT
    LDA #' '
    JSR K_BSOUT

;; Copies the entry's text to the screen up to its zero terminator.
DCAT4:
    JSR K_BASIN
    PHA
    JSR K_READST
    BNE DCAT9
    PLA
    BEQ DCAT5
    JSR K_BSOUT
    JMP DCAT4

;; Ends a printed entry with a carriage return and goes on to the next one unless STOP is pressed.
DCAT5:
    LDA #CR
    JSR K_BSOUT
    JSR K_STOP
    BEQ DCAT10
    LDY #2
    BNE DCAT3
DCAT9:
    PLA

;; Restores the default channels and closes the directory file.
DCAT10:
    JSR K_CLRCH
    LDA #DOSLFN
    CLC
    JMP K_CLOSE

;; Runs DOPEN #lfn,"name"[,Ddrive][,Uunit][,Lreclen or W]. The file number and name are required; it takes a free
;; secondary address from FNDSCA and sends "[@]d:name" (sequential read), or with W or L the longer form "d:name,W,S"
;; or "d:name,L,"+length.
DOPEN:
    LDA #$22
    JSR DOSPRS
    JSR CHK6
    JSR FNDSCA
    LDY #FOPN
    LDX #4
    BIT PARSTS
    BVC DOP2
    LDX #8
    BNE DOP2

;; Runs APPEND #lfn,"name"[,Ddrive][,Uunit]: like DOPEN without the record or replace options, it opens the file with
;; the "d:name,A" template so that writes go to its end.
APPEND:
    LDA #$E2
    JSR DOSPRS
    JSR CHK6
    JSR FNDSCA
    LDY #FAPN
    LDX #5

;; Shared tail of DOPEN and APPEND: builds the name and file parameters with SENDP and opens the file. In -04 an error
;; from the open is reported through DOPEN_PATCH. In -02 the code was SEC and JMP K_CLOSE, which never reported an
;; open error such as FILE OPEN for a file number already in use, and called CLOSE with whatever OPEN left in A
;; (release note 16).
;; In: X = number of template items, Y = template offset (FOPN or FAPN)
DOP2:
    TXA
    JSR SENDP
    JSR K_CLRCH
    LDA #0
    TAX
    JSR K_SETBANK
    JSR K_OPEN
.if REVISION = 2
    SEC
    JMP K_CLOSE
.else
    NOP
    JMP DOPEN_PATCH
.endif

;; Finds the lowest secondary address from $62 to $6E that no open file uses, through the Kernal LKUPSA call, and
;; stores it in DOSSA. Raises TOO MANY FILES when all are in use.
;; Out: Y = DOSSA = the free secondary address
FNDSCA:
    LDY #$61
FSCA10:
    INY
    CPY #$6F
    BEQ FSCA20
    JSR PUT_IO_IN_MAP
    JSR _LKUPSA
    BCC FSCA10
    STY DOSSA
    RTS
FSCA20:
    LDX #ERRTMF
    JMP ERROR

;; Runs DCLOSE [#lfn][,Uunit]: clears the cached disk status, then closes the one logical file given, or every file
;; open on the unit (default 8). If both are given the file number wins and the unit is ignored.
DCLOSE:
    LDA #$F3
    JSR DOSPRS
    JSR OLDCLR
    LDA PARSTS
    AND #$04
    BEQ DCLALL
    LDA DOSLA
    JMP K_CLOSE

;; Closes every file open on the device in DOSFA with the Kernal CLOSE_ALL call. Also used by DCLEAR and BACKUP.
;; In: DOSFA = device number
DCLALL:
    LDA DOSFA
    JSR PUT_IO_IN_MAP
    JMP _CLOSE_ALL

;; Runs DSAVE "[@]name"[,Ddrive][,Uunit]: saves the BASIC program text from bank 0 to disk, through SAVE's code.
DSAVE:
    LDA #$66
    JSR DOSPRS
    JSR CHK2
    LDY #FOPN
    LDA #4
    JSR SENDP
    LDA #0
    TAX
    JSR K_SETBANK
    JMP SAVENP

;; Runs DVERIFY: sets the verify flag and shares DLOAD's code.
DVERIFY:
    LDA #1
    .byte $2C

;; Runs DLOAD "name"[,Ddrive][,Uunit]: loads a program to the start of BASIC text with secondary address 0, through
;; LOAD's code (CLD10). DVERIFY enters here with VERCK = 1.
DLOAD:
    LDA #0
    STA VERCK
    LDA #$E6
    JSR DOSPRS
    JSR CHK2
    LDA #0
    STA DOSSA
    LDY #FOPN
    LDA #4
    JSR SENDP
    LDA #0
    TAX
    JSR K_SETBANK
    JMP CLD10

;; Runs BSAVE "[@]name"[,Ddrive][,Uunit][,Bbank],Pstart TO Pend: saves memory from start up to but not including end
;; in the given bank (default the BANK setting). Both addresses are required (SYNTAX ERROR without them), and end must
;; be above start (ILLEGAL QUANTITY).
BSAVE:
    LDA #$66
    LDX #$F8
    JSR DOSPRX
    JSR CHK2
    LDA PARSTX
    AND #6
    CMP #6
    BEQ BSAVE_CHECK_RANGE
    JMP SNERR

;; Both addresses were given: compares end with start.
BSAVE_CHECK_RANGE:
    LDA DOSOFH+1
    CMP DOSOFL+1
    BCC BSAVE_BAD_RANGE
    BNE BSAVE_RANGE_OK
    LDA DOSOFH
    CMP DOSOFL
    BCC BSAVE_BAD_RANGE
    BEQ BSAVE_BAD_RANGE

;; Sets up the save name, the bank and the start pointer in HIGHDS, then saves through SAVENB.
BSAVE_RANGE_OK:
    LDY #FOPN
    LDA #4
    JSR SENDP
    LDA DOSBNK
    LDX #0
    JSR K_SETBANK
    LDX DOSOFL
    LDY DOSOFL+1
    LDA #HIGHDS
    STX HIGHDS
    STY HIGHDS+1
    LDX DOSOFH
    LDY DOSOFH+1
    JMP SAVENB

;; End is not above start: ILLEGAL QUANTITY.
BSAVE_BAD_RANGE:
    JMP FCERR

;; Runs BLOAD "name"[,Ddrive][,Uunit][,Bbank][,Pstart]: loads a file into the given bank, at its own load address or
;; at start when P is given.
BLOAD:
    LDA #$E6
    LDX #$FC
    JSR DOSPRX

;; The load part of BLOAD, also called by BOOT with a filename. Uses secondary address 0 (load at DOSOFL) when a start
;; address was given, else $FF (load where the file says). Kernal and I/O errors are reported as BASIC errors.
;; In: DOSOFL = start address or $FFFF, DOSBNK = bank, file parameters from DOSPRX
;; Out: carry = clear (on error it does not return)
BLOAD_1:
    JSR CHK2
    LDX DOSOFL
    LDY DOSOFL+1
    LDA #0
    CPX #$FF
    BNE BLOAD_SET_SA
    CPY #$FF
    BNE BLOAD_SET_SA
    LDA #$FF

;; Stores the secondary address chosen for the load (0 relocates, $FF uses the file's own address).
BLOAD_SET_SA:
    STA DOSSA
    LDY #FOPN
    LDA #4
    JSR SENDP
    LDA DOSBNK
    LDX #0
    JSR K_SETBANK
    LDA #0
    LDX DOSOFL
    LDY DOSOFL+1
    JSR _LOADSP
    PHP
    JSR DSCHK
    PLP
    BCC BLOAD_CHECK_STATUS
    JMP EREXIT

;; The load did not fail outright: any status bit other than end of file gives LOAD ERROR.
BLOAD_CHECK_STATUS:
    JSR K_READST
    AND #$FF-$40
    BEQ BLOAD_OK
    JMP LOAD_ERROR
BLOAD_OK:
    CLC
    RTS

;; Runs HEADER "name"[,Iid][,Ddrive][,Uunit]: closes all files, asks ARE YOU SURE? in direct mode, and sends "Nd:name"
;; (a quick clear of a formatted disk) or "Nd:name,id" (a full format). It then reads the drive's status, and in
;; direct mode a status of 20 or more gives BAD DISK.
HEADER:
    JSR DOSPAR
    JSR CHK1
    AND #$01
    CMP #$01
    BNE REC5
    JSR K_CLALL
    JSR ARE_YOU_SURE
    BNE HEADER_DONE
    LDY #FHED
    LDA #4
    LDX DOSDID
    BEQ HEADER_SEND
    LDA #6

;; Sends the format command and reads the status back.
HEADER_SEND:
    JSR TRANS
    JSR ERRCHL
    BIT RUNMOD
    BMI HEADER_DONE
    LDY #0
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    CMP #'2'
    BCC HEADER_DONE
    LDX #ERRBDK
    JMP ERROR

;; Common exit: the user answered no, a program is running, or the status was fine.
HEADER_DONE:
    RTS

;; Runs SCRATCH "pattern"[,Ddrive][,Uunit]: asks ARE YOU SURE? in direct mode, sends "Sd:pattern", reads the status
;; back and, in direct mode, prints it (for example 01, FILES SCRATCHED,01,00).
;; Also: SCRATCH (M128)
SCRATC:
    JSR DOSPAR
    JSR CHK1
    JSR ARE_YOU_SURE
    BNE SCRATC_DONE
    LDY #FSCR
    LDA #4
    JSR TRANS
    JSR ERRCHL
    BIT RUNMOD
    BMI SCRATC_DONE
    LDA #CR
    JSR K_BSOUT
    LDY #0

;; Prints the status string from bank 1 up to its zero terminator.
SCRATC_PRINT_STATUS:
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    BEQ SCRATC_STATUS_END
    JSR K_BSOUT
    INY
    BNE SCRATC_PRINT_STATUS
SCRATC_STATUS_END:
    LDA #CR
    JSR OUTCH

;; Exit of SCRATCH.
SCRATC_DONE:
    RTS

;; Shared SYNTAX ERROR exit (used by HEADER).
REC5:
    JMP SNERR

;; Runs RECORD #lfn,record[,byte]: positions a relative file opened as lfn. It looks the file up to find its secondary
;; address and device, then sends "P"+chr(sa)+record low+record high+byte over the command channel (secondary address
;; 15) with TRANS. The byte position defaults to 1 and must be 1 to 254. The file number and position must not be 0,
;; and a file number that is not open gives FILE NOT FOUND (not FILE NOT OPEN).
RECORD:
    LDA #'#'
    JSR SYNCHR
    JSR GETBYT
    CPX #0
    BEQ REC4
    STX DOSLA
    JSR COMWRD
    LDX #1
    JSR OPTBYT
    CPX #0
    BEQ REC4
    CPX #$FF
    BEQ REC4
    STX DOSRCL
    LDA DOSLA
    JSR PUT_IO_IN_MAP
    JSR _LKUPLA
    BCS REC6
    STY DOSSA_TEMP
    STX DOSFA
    LDA #0
    STA DOSLA
    LDA #$6F
    STA DOSSA
    LDY #FREC
    LDA #4
    BNE TRANS

;; ILLEGAL QUANTITY exit of RECORD.
REC4:
    JMP FCERR

;; FILE NOT FOUND exit of RECORD, taken when the file number is not open.
REC6:
    LDX #ERRFNF
    JMP ERROR

;; Runs DCLEAR [Ddrive][,Uunit]: sends the initialize command "Id" to the drive and then closes every file open on
;; that unit. It accepts the other parameters without checking them; bank and address parameters give SYNTAX ERROR
;; (DOSPAR forbids them).
DCLEAR:
    JSR DOSPAR
    LDY #FCLR
    LDA #2
    JSR TRANS
    JMP DCLALL

;; Runs COLLECT [Ddrive][,Uunit]: closes all files and sends the validate command "V" or "Vd".
COLLECT:
    JSR DOSPAR
    JSR CHK3
    JSR K_CLALL
    LDY #FCOLL
    LDX #1
    LDA PARSTS
    AND #$10
    BEQ COLLECT_SEND
    INX

;; Sends the validate command.
COLLECT_SEND:
    TXA
    BNE TRANS

;; Runs COPY [Dsrc,]"src" TO [Ddst,]"dst" and COPY Dsrc TO Ddst: copies one file, or with two drives and no names
;; every file, using "Cd2:dst=d1:src". With empty names SENDP drops the colons, giving "Cd2=d1".
DCOPY:
    JSR DOSPAR
    AND #$30
    CMP #$30
    BNE DCOPY_FILES
    LDA PARSTS
    AND #$C7
    BEQ DCOPY_SEND

;; Names were given: both names are required.
DCOPY_FILES:
    LDA PARSTS
    JSR CHK4
    LDA PARSTS

;; Sends the copy command.
DCOPY_SEND:
    LDY #FCOPY
    LDA #8
    BNE TRANS

;; Runs CONCAT "src" TO "dst": appends the first file to the second with "Cd2:dst=d2:dst,d1:src".
CONCAT:
    JSR DOSPAR
    JSR CHK4
    LDY #FCONC
    LDA #12
    BNE TRANS

;; Runs RENAME "old" TO "new"[,Ddrive][,Uunit]: sends "Rd:new=d:old".
RENAME:
    LDA #$E4
    JSR DOSPRS
    JSR CHK5
    LDY #FREN
    LDA #8
    BNE TRANS

;; Runs BACKUP Dsrc TO Ddst[,Uunit]: both drives are required. After ARE YOU SURE? in direct mode it closes the unit's
;; files and sends the duplicate command "Ddst=src" (for dual drives).
BACKUP:
    LDA #$C7
    JSR DOSPRS
    AND #$30
    CMP #$30
    BEQ BACKUP_CONFIRM
    JMP SNERR

;; Both drives given: asks for confirmation.
BACKUP_CONFIRM:
    JSR ARE_YOU_SURE
    BEQ BACKUP_SEND
    RTS

;; Confirmed: closes the unit's files and builds the duplicate command.
BACKUP_SEND:
    JSR DCLALL
    LDY #FBAK
    LDA #4

;; Builds a disk command with SENDP and sends it as the name of an OPEN to the command channel (logical file DOSLA,
;; secondary address DOSSA, normally 15). The file is then closed with carry set, the C128 Kernal's special close that
;; drops it from the tables without sending a close to the drive. An error from the open is reported as a BASIC error.
;; In: A = number of template items, Y = template offset
TRANS:
    JSR SENDP
    JSR K_CLRCH
    LDA #0
    TAX
    JSR K_SETBANK
    SEC
    JSR K_OPEN
    PHP
    PHA
    LDA DOSLA
    SEC
    JSR K_CLOSE
    PLA
    PLP

;; The -04 fix for DOPEN and APPEND (release note 16), also the tail of TRANS: returns if the open worked, else
;; reports the Kernal error.
;; In: carry = set if OPEN failed, A = Kernal error number
DOPEN_PATCH:
    BCS DOPEN_PATCH_ERROR
    RTS

;; Reports the Kernal error in A through EREXIT.
DOPEN_PATCH_ERROR:
    JMP EREXIT

;; Default values copied to DOSOFL..DOSSA before each parse: start and end addresses $FFFF (not given), logical file
;; DOSLFN, unit 8 and secondary address $6F (the command channel).
DOSTBL:
    .byte $FF,$FF,$FF,$FF,DOSLFN,8,$6F

;; Disk parameter parser entry that forbids the bank, start and end address parameters (it goes on into DOSPRS's LDX
;; #$FF); callers check the rest with the CHK routines.
DOSPAR:
    LDA #0

;; Disk parameter parser entry that forbids every extended parameter (bank, start and end address).
;; In: A = PARSTS bits to forbid
DOSPRS:
    LDX #$FF

;; The disk command parser. It clears the DOS work area, loads the defaults from DOSTBL and the bank from
;; CURRENT_BANK, then parses the statement's parameters: #lfn, W, L reclen, R (ignored), D drive, U unit, ON U/ON B, B
;; bank, P start, I id, a filename in quotes or parentheses, and after TO a second drive, unit and filename or the end
;; address P. Each parameter sets a bit in PARSTS (1 name 1, 2 name 2, 4 lfn, 8 unit, $10 drive 1, $20 drive 2, $40
;; record length, $80 "@" replace) or PARSTX (1 bank, 2 start, 4 end). A repeated parameter (other than U, where the
;; last one wins) or one in the forbidden masks gives SYNTAX ERROR.
;; In: A = PARSTS bits to forbid, X = PARSTX bits to forbid
;; Out: A = PARSTS, X = PARSTX
DOSPRX:
    PHA
    TXA
    PHA
    LDA #0
    STA PARSTS
    STA PARSTX
    LDX #DOSSPC-1
DOS01:
    STA FBUFFR,X
    DEX
    BNE DOS01
    LDX #DOSSA-DOSOFL
DOS02:
    LDA DOSTBL,X
    STA DOSOFL,X
    DEX
    BPL DOS02
    LDX CURRENT_BANK
    STX DOSBNK
    JSR CHRGOT
    BNE PARSE1

;; End of the parameter list: checks the two forbidden masks pushed on entry against PARSTX and PARSTS.
;; Out: A = PARSTS, X = PARSTX
DONE:
    PLA
    AND PARSTX
    BNE DN20
    PLA
    JSR PRMRPT
    LDA PARSTS
    LDX PARSTX
    RTS

;; Dispatches on the first character of a parameter in the first part of the list (before TO).
;; In: A = current character
PARSE1:
    CMP #'#'
    BEQ LOGADR
    CMP #'W'
    BEQ RECLEN
    CMP #'L'
    BEQ RECLEN
    CMP #'R'
    BEQ GO_DELIM1
    CMP #'D'
    BEQ DRV1
    CMP #ONTK
    BEQ ON1
    CMP #'B'
    BEQ DBANK1
    CMP #'U'
    BEQ UNIT1
    CMP #'P'
    BNE PARSE1_NOT_START
    JMP DOFFL
PARSE1_NOT_START:
    CMP #'I'
    BEQ IDENT
    CMP #'"'
    BEQ PARSE1_NAME
    CMP #'('
    BEQ PARSE1_NAME
    JMP SNERR

;; A quote or parenthesis starts the first filename.
PARSE1_NAME:
    JMP NAME1

;; "R" is accepted and skipped (reading is the default anyway).
GO_DELIM1:
    JSR CHRGET
    JMP DELIM1
ON1:
    JSR ON
SAV60:
    JMP DEL1
UNIT1:
    JSR UNIT
    BNE SAV60
DBANK1:
    JSR DBANK
    BEQ SAV60

;; Handles #lfn: a file number from 1 to 255 into DOSLA.
LOGADR:
    LDA #4
    JSR PRMRPT
    JSR GETVAL
    CPX #0
    BEQ QTYER2
    STX DOSLA
    LDA #4
    BNE SAV60
DN20:
    JMP SNERR

;; Handles W (write a sequential file) and L reclen (relative file, length 1 to 254 into DOSRCL). Both set PARSTS bit
;; $40.
;; In: A = "W" or "L"
RECLEN:
    TAX
    LDA #$40
    JSR PRMRPT
    CPX #'W'
    BNE RECLEN_GET_LENGTH
    JSR CHRGET
    JMP RECON
RECLEN_GET_LENGTH:
    JSR GETVAL
    CPX #0
    BEQ QTYER2
    CPX #255
    BEQ QTYER2
    STX DOSRCL
RECON:
    LDA #$40
    BNE TACKY1

;; Handles D drive: drive 0 or 1 into both DOSDS1 and DOSDS2.
DRV1:
    LDA #$10
    JSR PRMRPT
    JSR GETVAL
    CPX #2
    BCS QTYER2
    STX DOSDS1
    STX DOSDS2
    LDA #$10
TACKY1:
    BNE DEL1
QTYER2:
    JMP FCERR

;; Handles I followed by two characters taken raw from the program text as the disk ID for HEADER. It may appear only
;; once.
IDENT:
    LDA DIDCHK
    BNE DN20
    JSR CHRGET
    STA DOSDID
    JSR CHRGET
    STA DOSDID+1
    LDA #$FF
    STA DIDCHK
    JSR CHRGET
    JMP DELIM1

;; Handles P start: a 16-bit start address into DOSOFL.
DOFFL:
    LDA #$02
    JSR PRXRPT
    JSR GETOFF
    STY DOSOFL
    STA DOSOFL+1
    LDA #$02
DLIMX1:
    ORA PARSTX
    STA PARSTX
    BNE DELIM1

;; Handles P end after TO: a 16-bit end address into DOSOFH.
DOFFH:
    LDA #$04
    JSR PRXRPT
    JSR GETOFF
    STY DOSOFH
    STA DOSOFH+1
    LDA #$04
    BNE DLIMX1

;; Handles the first filename: stores its length in DOSF1L and copies the text from bank 1 into SAVRAM, where RSFN
;; reads it.
NAME1:
    LDA #1
    JSR NEWNAM
    STA DOSF1L
    LDY #0
NAME1_COPY:
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    STA SAVRAM,Y
    INY
    CPY DOSF1L
    BCC NAME1_COPY
    LDA #1

;; Records a parsed first-part parameter in PARSTS and looks for what follows.
;; In: A = PARSTS bit to set
DEL1:
    ORA PARSTS
    STA PARSTS

;; After a first-part parameter: end of statement finishes, a comma starts another first-part parameter, ON starts ON
;; U/ON B, TO starts the second part.
DELIM1:
    JSR CHRGOT
    BNE NXXX
DONE1:
    JMP DONE
NEXT6:
    CMP #ONTK
    BNE NEXT6A
    JMP ON1
NEXT6A:
    CMP #TOTK
    BEQ NEXT6B
    BNE SAV61

;; After TO: P starts the end address, anything else is parsed by PARS22.
NEXT6B:
    JSR CHRGET
    CMP #'P'
    BNE PARS22
    BEQ DOFFH
NXXX:
    CMP #','
    BNE NEXT6
    JSR CHRGET
    JMP PARSE1

;; Parses the next parameter of the second part (after TO).
PARSE2:
    JSR CHRGET

;; Second-part dispatch: D drive, ON, U unit, a quoted or parenthesized second filename. Any other character falls
;; into DRV2, so it is skipped and treated as if it were D.
;; In: A = current character
PARS22:
    CMP #'D'
    BEQ DRV2
    CMP #ONTK
    BEQ ON2
    CMP #'U'
    BEQ UNIT2
    CMP #'"'
    BEQ NAME2
    CMP #'('
    BEQ NAME2

;; Handles a second drive number (0 or 1) into DOSDS2.
DRV2:
    LDA #$20
    JSR PRMRPT
    JSR GETVAL
    CPX #2
    BCS QTYERR
    STX DOSDS2
    LDA #$20
    BNE DEL2
ON2:
    JSR ON
    JMP DEL2
UNIT2:
    JSR UNIT
    BNE DEL2

;; Handles the second filename: length in DOSF2L and address in DOSF2A (in bank 1, read later by RDFN).
NAME2:
    LDA #2
    JSR NEWNAM
    STA DOSF2L
    STX DOSF2A
    STY DOSF2A+1
    LDA #2

;; Records a second-part parameter in PARSTS and looks for a comma, ON or U, or the end of the statement.
;; In: A = PARSTS bit to set
DEL2:
    ORA PARSTS
    STA PARSTS
    JSR CHRGOT
    BEQ DONE1
    CMP #','
    BEQ PARSE2
    CMP #ONTK
    BEQ ON2
    CMP #'U'
    BEQ UNIT2
SAV61:
    BNE SNER
QTYERR:
    JMP FCERR

;; Handles the ON keyword in a disk statement: ON B bank or ON U unit.
;; Out: A = PARSTS bit to set (8 for a unit, 0 for a bank)
ON:
    JSR CHRGET
    CMP #'B'
    BEQ DBANK
    CMP #'U'
    BNE SNER

;; Reads a unit number from 4 to 30 into DOSFA, else ILLEGAL DEVICE NUMBER.
;; Out: A = 8 (the unit bit for PARSTS), zero = clear
UNIT:
    JSR GETVAL
    CPX #31
    BCS ERR_ILD
    CPX #4
    BCC ERR_ILD
    STX DOSFA
    LDA #8
    RTS

;; Reads a bank number from 0 to 15 into DOSBNK and sets PARSTX bit 0 ($01).
;; Out: A = 0, zero = set
DBANK:
    LDA #$01
    JSR PRXRPT
    JSR GETVAL
    CPX #16
    BCS QTYERR
    STX DOSBNK
    LDA #$01
    ORA PARSTX
    STA PARSTX
    LDA #0
    RTS

;; SYNTAX ERROR exit for the parser.
SNER:
    JMP SNERR

;; Evaluates a filename string expression. An empty string gives MISSING FILE NAME. A leading "@" is removed and sets
;; PARSTS bit $80. A name longer than 16 characters gives STRING TOO LONG, even when the extra characters are a file
;; type suffix such as ",P" that the drive would accept.
;; In: A = PARSTS bit for this name (1 or 2), for the repeat check
;; Out: A = length, X = address low, Y = address high (the string is in bank 1)
NEWNAM:
    JSR PRMRPT
    JSR FRMSTR
    TAX
    BEQ ERR_MFN
    LDY #0
    JSR INDIN1_RAM1
    CMP #'@'
    BNE LENCHK
    LDA #$80
    JSR PRMRPT
    LDA PARSTS
    ORA #$80
    STA PARSTS
    DEX
    INC INDEX1
    BNE LENCHK
    INC INDEX1+1

;; Checks the name length and returns its address.
;; In: X = length
LENCHK:
    TXA
    CMP #17
    BCS ERRLEN
    LDX INDEX1
    LDY INDEX1+1
    RTS

;; MISSING FILE NAME error.
ERR_MFN:
    LDX #ERR_MISSING_FNAME
    .byte $2C

;; ILLEGAL DEVICE NUMBER error.
ERR_ILD:
    LDX #ERR_ILLEGAL_DEVICE
    .byte $2C

;; STRING TOO LONG error for a filename over 16 characters.
ERRLEN:
    LDX #ERRLS
    JMP ERROR

;; Skips the parameter's letter and reads a byte value, either a plain number or a parenthesized expression.
;; Out: X = value
GETVAL:
    JSR CHRGET

;; GETVAL without the skip: the value starts at the current character.
;; In: A = current character, flags as CHRGOT left them
;; Out: X = value
GTVL2:
    BEQ SNER
    BCC GTVL2_NUMBER
    JSR CHKOPN
    JSR GETBYT
    JMP CHKCLS
GTVL2_NUMBER:
    JMP GETBYT

;; Skips the parameter's letter and reads a 16-bit address, either a plain number or a parenthesized expression.
;; Out: Y = low byte, A = high byte, POKER = value
GETOFF:
    JSR CHRGET
    BEQ SNER
    BCC GETOFF_NUMBER
    JSR CHKOPN
    JSR GETWRD
    JSR CHKCLS
    LDY POKER
    LDA POKER+1
    RTS
GETOFF_NUMBER:
    JMP GETWRD

;; Gives SYNTAX ERROR if any of the given bits is already set in PARSTS, which catches a parameter given twice.
;; In: A = bits to test
PRMRPT:
    AND PARSTS
    BNE SNER
    RTS

;; Like PRMRPT for the extended parameters in PARSTX.
;; In: A = bits to test
PRXRPT:
    AND PARSTX
    BNE SNER
    RTS

;; Templates for the disk command strings. Plain bytes are copied; the X codes stand for the drive numbers, filenames,
;; "@", the ID, the record type and length, and the RECORD bytes. Each command's F constant is the offset of the byte
;; before its first item, and some commands share items (APPEND ends CONCAT's template).
TABLD:
    .byte "I",XD1
    .byte "$",XD1,":",XFN1
    .byte XFAT,XD1,":",XFN1,",",XWRT,",",XREC
    .byte "C",XD2,":",XFN2,"=",XD2,":",XFN2,","
    .byte XD1,":",XFN1,",","A"
    .byte "N",XD1,":",XFN1,",",XID
    .byte "V",XD1
    .byte "D",XD2,"=",XD1
    .byte "C",XD2,":",XFN2,"=",XD1,":",XFN1
    .byte "R",XD1,":",XFN2,"=",XD1,":",XFN1
    .byte "S",XD1,":",XFN1
    .byte "P",XSCA,XRCL,XREC

;; Builds a disk command or filename from a TABLD template into DOSSTR, then sets it as the Kernal file name and sets
;; the logical file, unit and secondary address from DOSLA, DOSFA and DOSSA. It first clears the cached disk status.
;; In: A = number of template items, Y = template offset (one before the first item)
;; Out: A = length of the built string
SENDP:
    STA XCNT
    TYA
    PHA
    JSR OLDCLR
    LDX #0

;; Gets the next template item and expands it.
SDP1:
    PLA
    DEC XCNT
    BMI TRANR
    TAY
    INY
    TYA
    PHA
    LDA TABLD,Y
    BPL SDP5
    CMP #XSCA
    BEQ RSCA
    CMP #XID
    BEQ RID
    CMP #XRCL
    BEQ RDCN
    CMP #XWRT
    BEQ RWRT
    CMP #XFAT
    BEQ RFAT
    CMP #XFN1
    BEQ RSFN
    CMP #XFN2
    BEQ GORDFN
    CMP #XREC
    BNE SDP2
    LDA DOSRCL
    BNE SDP5
SDP2:
    CMP #XD1
    BNE SDP3
    LDA DOSDS1
    BPL SDP4
SDP3:
    CMP #XD2
    BNE SDP1
    LDA DOSDS2

;; Turns a drive number into its digit.
SDP4:
    ORA #'0'

;; Stores one byte of the built string.
SDP5:
    STA DOSSTR,X
    INX
    BNE SDP1

;; Branch-range step to RDFN.
GORDFN:
    BEQ RDFN

;; All items done: passes the string to SETNAM and the file parameters to SETLFS.
TRANR:
    TXA
    PHA
    LDX #<DOSSTR
    LDY #>DOSSTR
    JSR K_SETNAM
    LDA DOSLA
    LDX DOSFA
    LDY DOSSA
    JSR K_SETLFS
    PLA
    RTS

;; Template item: the secondary address of the RECORD file. A secondary address of 0 is not sent; the code then falls
;; into RFAT.
RSCA:
    LDA DOSSA_TEMP
    BNE SDP5

;; Template item: "@" when the name had the replace prefix, else nothing.
RFAT:
    BIT PARSTS
    BMI RFATA
    BPL SDP1
RFATA:
    LDA #'@'
    BNE SDP5

;; Template item: the two disk ID characters.
RID:
    LDA DOSDID
    STA DOSSTR,X
    INX
    LDA DOSDID+1
    BNE SDP5

;; Template item for DOPEN's mode: "L" for a relative file, else "W" with DOSRCL set to "S" so that the next item
;; gives the sequential type.
RWRT:
    LDA DOSRCL
    BEQ RWRT_SEQUENTIAL
    LDA #'L'
    BNE SDP5
RWRT_SEQUENTIAL:
    LDA #'S'
    STA DOSRCL
    LDA #'W'
    BNE SDP5

;; Template item: the RECORD record number, low byte then high byte.
RDCN:
    LDA POKER
    STA DOSSTR,X
    LDA POKER+1
    INX
    BNE SDP5

;; Template item: the first filename from SAVRAM. An empty name also removes the character before it (the colon).
RSFN:
    LDY DOSF1L
    BEQ RDRT0
    LDY #0
RSFN_COPY:
    LDA SAVRAM,Y
    STA DOSSTR,X
    INX
    INY
    CPY DOSF1L
    BNE RSFN_COPY
    BEQ RDRT1

;; Template item: the second filename, read from bank 1. An empty name also removes the colon before it.
RDFN:
    LDA DOSF2A
    STA INDEX1
    LDA DOSF2A+1
    STA INDEX1+1
    LDY DOSF2L
    BEQ RDRT0
    LDY #0
RDFN_COPY:
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    STA DOSSTR,X
    INX
    INY
    CPY DOSF2L
    BNE RDFN_COPY
    .byte $24

;; Removes the last stored byte (the colon before an empty name).
RDRT0:
    DEX
RDRT1:
    JMP SDP1

;; Checks that only name 1, unit and drive 1 were given and that name 1 is present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK1:
    AND #$E6
    BEQ CHK2

;; SYNTAX ERROR exit of the CHK routines.
CHKER1:
    JMP SNERR

;; Checks that name 1 is present.
;; Out: A = PARSTS
CHK2:
    LDA PARSTS
    AND #1
    CMP #1
    BNE CHKER1
    LDA PARSTS
    RTS

;; Checks that only a unit and drive 1 were given.
;; In: A = PARSTS
;; Out: A = 0
CHK3:
    AND #$E7
    BNE CHKER1
    RTS

;; Checks that no "@", record length or file number was given, then that both names are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK4:
    AND #$C4
    BNE CHKER1
    LDA PARSTS

;; Checks that both names are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK5:
    AND #3
    CMP #3
    BNE CHKER1
    LDA PARSTS
    RTS

;; Checks that name 1 and a file number are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK6:
    AND #5
    CMP #5
    BNE CHKER1
    LDA PARSTS
    RTS

;; Reads the drive's status into the DS$ buffer. If DS$ has no string yet it takes 40 bytes of string space in bank 1
;; and marks them as owned by DSDESC. It then opens the command channel of DOSFA (unit 8 if none), reads characters up
;; to the carriage return and ends them with a zero. The zero terminator goes after the last character, so a status of
;; 40 or more characters would overwrite the low byte of the string's back pointer (then set to the zero terminator);
;; real drive messages are shorter. Called by DS and DS$ through CHKDS, and by HEADER and SCRATCH.
;; In: DOSFA = unit
ERRCHL:
    LDA DSDESC
    BNE ECHKS
    LDA #40
    STA DSDESC
    JSR GETSPA
    STX DSDESC+1
    STY DSDESC+2
    LDY #40
    STA SW_ROM_RAM1
    LDA #<DSDESC
    STA (DSDESC+1),Y
    INY
    LDA #>DSDESC
    STA (DSDESC+1),Y
ECHKS:
    LDX DOSFA
    BNE EREAD
    LDX #8
    STX DOSFA
EREAD:
    LDA #DOSLFN
    LDY #$6F
    JSR K_SETLFS
    LDA #0
    JSR K_SETNAM
    JSR K_OPEN
    LDX #DOSLFN
    JSR _CHKIN
    BCS ERRBAD
    LDY #$FF
LOOP1:
    INY
    JSR K_BASIN
    STA SW_ROM_RAM1
    CMP #CR
    BEQ ERREND
    STA (DSDESC+1),Y
    CPY #40
    BCC LOOP1

;; Ends the status string with a zero, restores the default channels and closes the command channel with carry set
;; (dropped from the tables without a close sent to the drive).
ERREND:
    LDA #0
    STA (DSDESC+1),Y
    JSR K_CLRCH
    LDA #DOSLFN
    SEC
    JMP K_CLOSE

;; CHKIN to the command channel failed: closes it, clears DS$ and reports the Kernal error.
;; In: A = Kernal error number
ERRBAD:
    PHA
    JSR ERREND
    JSR OLDCLR
    PLA
    TAX
    JMP ERROR

;; In direct mode prints ARE YOU SURE?, reads the typed line and tests its first character. In a running program it
;; does not ask.
;; Out: zero = set to go ahead (answer starting with Y, or a program is running)
ARE_YOU_SURE:
    BIT RUNMOD
    BMI ANS3
    JSR K_PRIMM
    .byte "ARE YOU SURE?",0
    JSR K_CLRCH
    JSR K_BASIN
    PHA
ANS1:
    CMP #CR
    BEQ ANS2
    JSR K_BASIN
    BNE ANS1
ANS2:
    PLA
    CMP #'Y'
    RTS
ANS3:
    LDA #0
    RTS

;; Forgets the cached disk status: if DS$ holds a string, marks its 40-byte area in bank 1 as garbage for the
;; collector, then sets the DS$ length to 0 so that the next DS or DS$ reads the drive again.
;; Keeps: X, Y
OLDCLR:
    TYA
    PHA
    LDA DSDESC
    BEQ OLDCLR_RESET
    LDY #40
    TYA
    STA SW_ROM_RAM1
    STA (DSDESC+1),Y
    INY
    LDA #$FF
    STA (DSDESC+1),Y
OLDCLR_RESET:
    LDA #0
    STA SW_ROM_RAM0
    STA DSDESC
    PLA
    TAY
    RTS

;; The text "KEY n," stored backwards, printed by the KEY listing with the key digit put in.
PREAMB:
    .byte ",0 YEK"

;; Prints A as a decimal number; used by the KEY listing.
;; In: A = value
;; Keeps: Y
PRTDEC:
    TAX
    TYA
    PHA
    LDA #0
    JSR LINPRT
    PLA
    TAY
    RTS

;; Patch used by RETURN and LOOP when they restore the line number from the stack: stores the high byte and, when it
;; is $FF (the GOSUB or DO was in direct mode), also clears RUNMOD so that BASIC is back in direct mode.
;; In: A = saved CURLIN high byte, Y = stack index
;; Out: Y = Y - 1
RETPAT:
    STA CURLIN+1
    DEY
    TAX
    INX
    BNE RETPA1
    STX RUNMOD
RETPA1:
    RTS

;; Selects the BASIC system configuration (bank 15: RAM 0, BASIC and Kernal ROMs, I/O) in the MMU before calls to the
;; Kernal or I/O accesses.
;; Keeps: A, X, Y
PUT_IO_IN_MAP:
    PHA
    LDA #%0000000
    STA MMU_CONFIG_REG
    PLA
    RTS

;; BASIC's part of the IRQ, reached from the Kernal through the jump at the start of BASIC. A nested call returns at
;; once. It copies the saved sprite positions into the VIC, moves the sprites set moving by MOVSPR, then handles
;; collisions and the light pen, PLAY note durations and SOUND sweeps.
BASIC_IRQ:
    LDA IRQ_WRAP_FLAG
    BEQ BASIC_IRQ_ENTER
    RTS
BASIC_IRQ_ENTER:
    INC IRQ_WRAP_FLAG
    LDX #16

;; Copies the 17 sprite position bytes from VIC_SAVE into the VIC.
BASIC_IRQ_COPY_VIC:
    LDA VIC_SAVE,X
    STA VIC,X
    DEX
    BPL BASIC_IRQ_COPY_VIC
    LDY #7

;; Checks whether sprite Y is enabled and moving; its speed is the number of steps taken in this interrupt.
BASIC_IRQ_NEXT_SPRITE:
    LDA VIC+21
    AND SBITS,Y
    BEQ BASIC_IRQ_SPRITE_DONE
    LDX SPROFF,Y
    LDA SPRITE_DATA,X
    BEQ BASIC_IRQ_SPRITE_DONE
    STA SPRITE_DATA+1,X

;; One step of a moving sprite: updates the Y and then the X position, and flips the sprite's X high bit when X wraps.
BASIC_IRQ_MOVE_STEP:
    TYA
    ASL
    TAY
    LDA SPRITE_DATA+2,X
    SEC
    SBC #1
    INX
    INX
    INY
    JSR SPRSUB
    DEX
    DEX
    DEY
    LDA SPRITE_DATA+2,X
    JSR SPRSUB
    PHP
    TYA
    LSR
    TAY
    PLP
    BCC BASIC_IRQ_STEP_DONE
    LDA VIC_SAVE+16
    EOR SBITS,Y
    STA VIC_SAVE+16
BASIC_IRQ_STEP_DONE:
    DEC SPRITE_DATA+1,X
    BNE BASIC_IRQ_MOVE_STEP
BASIC_IRQ_SPRITE_DONE:
    DEY
    BPL BASIC_IRQ_NEXT_SPRITE

;; Acknowledges the VIC interrupt and, for sprite-background and sprite-sprite collisions, adds the VIC collision bits
;; to VIC_SAVE+18 and +17 and sets the trip flag for COLLISION 2 or 1 when BASIC has a handler for it. For a light pen
;; interrupt it latches the pen position into VIC_SAVE+19 and +20 and sets the COLLISION 3 trip flag when enabled.
COLLISION_IRQ:
    LDA VIC+25
    STA VIC+25
    AND #$0E
    BEQ MUSIC_IRQ
    LSR
    LDY #1
COLLISION_IRQ_NEXT_TYPE:
    LSR
    BCC COLLISION_IRQ_SKIP_TYPE
    PHA
    LDA VIC+30,Y
    ORA VIC_SAVE+17,Y
    STA VIC_SAVE+17,Y
    LDA #0
    STA VIC+30,Y
    LDA INTVAL
    CPY #0
    BEQ COLLISION_IRQ_TEST_ENABLE
    LSR

;; Tests the INTVAL bit for this collision type (bit 0 sprite-sprite, bit 1 sprite-background).
COLLISION_IRQ_TEST_ENABLE:
    LSR
    BCC COLLISION_IRQ_TYPE_DONE
    LDA #$FF
    STA INT_TRIP_FLAG,Y
COLLISION_IRQ_TYPE_DONE:
    PLA
COLLISION_IRQ_SKIP_TYPE:
    DEY
    BPL COLLISION_IRQ_NEXT_TYPE
    LSR
    BCC MUSIC_IRQ
    LDA VIC+19
    STA VIC_SAVE+19
    LDA VIC+20
    STA VIC_SAVE+20
    LDA INTVAL
    AND #4
    BEQ MUSIC_IRQ
    LDA #$FF
    STA INT_TRIP_FLAG+2

;; Counts down the duration of the note on each of the three PLAY voices by TEMPO_RATE, and when a count runs out
;; turns the voice's gate off.
MUSIC_IRQ:
    LDX #0
MUSIC_IRQ_NEXT_VOICE:
    LDA VOICES+1,X
    BMI MUSIC_IRQ_VOICE_DONE
    LDA VOICES,X
    SEC
    SBC TEMPO_RATE
    STA VOICES,X
    BCS MUSIC_IRQ_VOICE_DONE
    LDA VOICES+1,X
    SBC #0
    STA VOICES+1,X
    BCS MUSIC_IRQ_VOICE_DONE
    TXA
    LSR
    TAY
    LDA WAVE0,Y
    AND #$FE
    PHA
    LDA OFFTAB,Y
    TAY
    PLA
    STA SID+4,Y
MUSIC_IRQ_VOICE_DONE:
    INX
    INX
    CPX #6
    BNE MUSIC_IRQ_NEXT_VOICE

;; Runs the SOUND statement's sweeps on the three voices: adds the step to the frequency, and when it passes the
;; maximum or minimum either restarts from the other end or, in oscillate mode, reverses the step. It writes the
;; frequency to the SID and turns the voice off when its duration runs out.
SOUND_IRQ:
    LDY #2
SOUND_IRQ_NEXT_VOICE:
    LDA SOUND_TIME_HI,Y
    BPL SOUND_IRQ_STEP
SOUND_IRQ_VOICE_DONE:
    DEY
    BPL SOUND_IRQ_NEXT_VOICE
    JMP BASIC_IRQ_END
SOUND_IRQ_STEP:
    CLC
    LDA SOUND_FREQ_LO,Y
    ADC SOUND_STEP_LO,Y
    STA SOUND_FREQ_LO,Y
    LDA SOUND_FREQ_HI,Y
    ADC SOUND_STEP_HI,Y
    STA SOUND_FREQ_HI,Y
    LDA SOUND_DIRECTION,Y
    TAX
    AND #1
    BEQ SOUND_IRQ_GOING_UP
    BCC SOUND_IRQ_BELOW_MIN
    SEC
    LDA SOUND_FREQ_LO,Y
    SBC SOUND_MIN_LO,Y
    LDA SOUND_FREQ_HI,Y
    SBC SOUND_MIN_HI,Y
    BCS SOUND_IRQ_SET_FREQ

;; A downward sweep went below its minimum: reverses in oscillate mode, else restarts at the maximum.
SOUND_IRQ_BELOW_MIN:
    CPX #2
    BCC SOUND_IRQ_SET_MAX
    JSR NEGATE_STEP
    LDA #%10
    STA SOUND_DIRECTION,Y
    BNE SOUND_IRQ_SET_MIN
SOUND_IRQ_SET_MAX:
    LDA SOUND_MAX_LO,Y
    STA SOUND_FREQ_LO,Y
    LDA SOUND_MAX_HI,Y
    STA SOUND_FREQ_HI,Y
    JMP SOUND_IRQ_SET_FREQ

;; An upward sweep: checks the frequency against the maximum.
SOUND_IRQ_GOING_UP:
    BCS SOUND_IRQ_ABOVE_MAX
    LDA SOUND_FREQ_HI,Y
    CMP SOUND_MAX_HI,Y
    BCC SOUND_IRQ_SET_FREQ
    BNE SOUND_IRQ_ABOVE_MAX
    LDA SOUND_FREQ_LO,Y
    CMP SOUND_MAX_LO,Y
    BCC SOUND_IRQ_SET_FREQ
    BEQ SOUND_IRQ_SET_FREQ

;; An upward sweep passed its maximum: reverses in oscillate mode, else restarts at the minimum.
SOUND_IRQ_ABOVE_MAX:
    CPX #2
    BCC SOUND_IRQ_SET_MIN
    JSR NEGATE_STEP
    LDA #%11
    STA SOUND_DIRECTION,Y
    BNE SOUND_IRQ_SET_MAX
SOUND_IRQ_SET_MIN:
    LDA SOUND_MIN_LO,Y
    STA SOUND_FREQ_LO,Y
    LDA SOUND_MIN_HI,Y
    STA SOUND_FREQ_HI,Y

;; Writes the frequency to the voice's SID registers and counts down its duration.
SOUND_IRQ_SET_FREQ:
    LDX OFFTAB,Y
    LDA SOUND_FREQ_LO,Y
    STA SID,X
    LDA SOUND_FREQ_HI,Y
    STA SID+1,X
    TYA
    TAX
    LDA SOUND_TIME_LO,X
    BNE SOUND_IRQ_TIME_LO
    DEC SOUND_TIME_HI,X
SOUND_IRQ_TIME_LO:
    DEC SOUND_TIME_LO,X
    LDA SOUND_TIME_HI,X
    BPL SOUND_IRQ_TIME_LEFT
    LDA #$08
    LDX OFFTAB,Y
    STA SID+4,X
SOUND_IRQ_TIME_LEFT:
    JMP SOUND_IRQ_VOICE_DONE

;; Negates the 16-bit sweep step of SOUND voice Y.
;; In: Y = voice
;; Keeps: X, Y
NEGATE_STEP:
    LDA SOUND_STEP_LO,Y
    EOR #$FF
    CLC
    ADC #1
    STA SOUND_STEP_LO,Y
    LDA SOUND_STEP_HI,Y
    EOR #$FF
    ADC #0
    STA SOUND_STEP_HI,Y
    RTS

;; Common exit of the BASIC IRQ: allows the next BASIC IRQ in.
BASIC_IRQ_END:
    DEC IRQ_WRAP_FLAG
    RTS

;; Advances one axis of a moving sprite: adds the axis rate to its accumulator in SPRITE_DATA, and on a carry moves
;; the position in VIC_SAVE up or down by one.
;; In: A = direction (bit 1 set to decrease), X = offset into SPRITE_DATA of the sprite (plus 2 for the Y axis), Y =
;; VIC_SAVE position index
;; Out: carry = set when the position wrapped past 0 or 255
;; Keeps: X, Y
SPRSUB:
    PHA
    CLC
    LDA SPRITE_DATA+3,X
    ADC SPRITE_DATA+7,X
    STA SPRITE_DATA+7,X
    LDA SPRITE_DATA+4,X
    ADC SPRITE_DATA+8,X
    STA SPRITE_DATA+8,X
    PLA
    BCC SPRSUB_DONE
    LSR
    LSR
    LDA VIC_SAVE,Y
    BCS SPRSUB_DECREMENT
    ADC #1
    JMP SPRSUB_STORE
SPRSUB_DECREMENT:
    SBC #1
    CMP #$FF
SPRSUB_STORE:
    STA VIC_SAVE,Y
SPRSUB_DONE:
    RTS

;; Runs STASH bytes,intsa,expsa,expb: copies bytes from the BANK bank to RAM expansion bank expb, through the Kernal
;; DMA call.
STASH:
    LDA #$84
    JMP SWAP_01

;; Runs FETCH bytes,intsa,expsa,expb: copies from the RAM expansion to memory.
FETCH:
    LDA #$85
    JMP SWAP_01

;; Runs SWAP bytes,intsa,expsa,expb: exchanges memory with the RAM expansion.
SWAP:
    LDA #$86

;; Shared code of STASH, FETCH and SWAP: writes the length, computer address, expansion address and expansion bank (0
;; to 15, else ILLEGAL QUANTITY) to the DMA controller and calls the Kernal DO_DMA routine with the command and the
;; current BANK.
;; In: A = DMA command ($84 stash, $85 fetch, $86 swap)
SWAP_01:
    PHA
    JSR GETWRD
    JSR PUT_IO_IN_MAP
    STY _DMA+7
    STA _DMA+8
    JSR COMWRD
    JSR PUT_IO_IN_MAP
    STY _DMA+2
    STA _DMA+3
    JSR COMWRD
    JSR PUT_IO_IN_MAP
    STY _DMA+4
    STA _DMA+5
    JSR COMBYT
    CPX #16
    BCS SWAP_01_BAD_BANK
    JSR PUT_IO_IN_MAP
    STX _DMA+6
    PLA
    TAY
    LDX CURRENT_BANK
    JMP _DO_DMA
SWAP_01_BAD_BANK:
    JMP FCERR

;; Patch for INT: rounds FAC1 by its rounding byte before taking the integer part, so INT(.9+.1) gives 1. Present in
;; both revisions.
ROUND_QINT:
    JSR ROUND
    JMP QINT
.if REVISION = 4

;; -04 patch for PRINT USING (release note 14): when a floating "$" is followed by a comma in the format, prints the
;; fill character instead and skips the comma, so "#,##$.##" no longer prints "$,". Then sets DOLR bit 7 to mark the
;; dollar as handled. In -02 the call site only set DOLR, and this area was all $FF.
;; In: Y = format string index
;; Out: Y = index past the comma when there was one
USING_PATCH:
    JSR INDFRM
    CMP #','
    BNE USING_PATCH_RESUME
    LDA BLFD
    JSR CDOUT
    INY
USING_PATCH_RESUME:
    SEC
    ROR DOLR
    RTS
.endif
    .res $AE63-*,$FF

;; An encrypted credits text from the C128's designers. SYS 32800,123,45,6 enters a hidden loop inside FRE at $8020
;; with A = 123 as the key, X = 45 and Y = 6: each byte from $AE37+X ($AE64) on is printed after XOR with the key and
;; with a count that starts at Y - 5 and goes up by one per byte, until one decodes to 0 (the last byte, $AEFF). The
;; first byte, $AE63, holds the key 123 and is not decoded. The text credits the BASIC and Kernal software (Fred
;; Bowen, Terry Ryan, Von Ertwine) and the hardware (Bil Herd, Dave Haynie, Frank Palaia) and ends with "Link arms,
;; don't make them."
ENCODED_MESSAGE:
    .byte $7B,$E9,$77,$6A,$5F,$5E,$5D,$BE,$21,$3D,$24,$37,$3F,$22,$55,$20
    .byte $24,$4A,$30,$27,$3A,$4E,$2F,$35,$4D,$4C,$4F,$40,$47,$46,$68,$69
    .byte $88,$15,$1F,$0C,$08,$1F,$0F,$19,$69,$5F,$71,$96,$05,$13,$11,$74
    .byte $89,$05,$1E,$0D,$01,$43,$6D,$98,$06,$10,$13,$19,$67,$94,$1C,$05
    .byte $75,$37,$19,$EE,$70,$70,$1D,$F9,$61,$66,$66,$79,$79,$73,$38,$39
    .byte $E3,$6F,$7B,$6C,$78,$6F,$7F,$69,$19,$2F,$01,$E2,$6E,$6A,$05,$EC
    .byte $5E,$48,$5D,$15,$3F,$DA,$5C,$4A,$56,$32,$D9,$51,$4E,$58,$5C,$51
    .byte $06,$2A,$CF,$5A,$4E,$40,$46,$2C,$D3,$43,$4D,$41,$4E,$47,$08,$09
    .byte $E9,$36,$B0,$B6,$B4,$DE,$BC,$AE,$BE,$A1,$DD,$B4,$B8,$B8,$D2,$A0
    .byte $CB,$A7,$A8,$A3,$AA,$CE,$B9,$A4,$A6,$AF,$CF,$ED,$E7

;; Jump table entry for AYINT: converts FAC1 to a signed 16-bit integer in FACMO (high) and FACLO, with ILLEGAL
;; QUANTITY outside -32768 to 32767.
JAYINT:
    JMP AYINT

;; Jump table entry for GIVAYF: converts the signed integer in A (high) and Y (low) to a float in FAC1.
JGIVAYF:
    JMP GIVAYF

;; Jump table entry for FOUT: converts FAC1 to a zero-terminated string at FBUFFR ($0100).
JFOUT:
    JMP FOUT

;; Jump table entry for VAL_1: converts a string in bank 1 to a float in FAC1.
JVAL_1:
    JMP VAL_1

;; Jump table entry for GETADR: converts FAC1 to an unsigned 16-bit value in POKER, with ILLEGAL QUANTITY outside 0 to
;; 65535.
JGETADR:
    JMP GETADR

;; Jump table entry for FLOATC: makes a float in FAC1 from the integer in FACHO (high) and FACMOH (low).
;; In: X = exponent ($90 for a 16-bit integer), carry = set for a positive value
JFLOATC:
    JMP FLOATC

;; Jump table entry for FSUB: FAC1 = the bank 1 value at A (low), Y (high) minus FAC1.
JFSUB:
    JMP FSUB

;; Jump table entry for FSUBT: FAC1 = ARG - FAC1.
JFSUBT:
    JMP FSUBT

;; Jump table entry for FADD: FAC1 = the bank 1 value at A (low), Y (high) plus FAC1.
JFADD:
    JMP FADD

;; Jump table entry for FADDT: FAC1 = ARG + FAC1.
JFADDT:
    JMP FADDT

;; Jump table entry for FMULT: FAC1 = the bank 1 value at A (low), Y (high) times FAC1.
JFMULT:
    JMP FMULT

;; Jump table entry for FMULTT: FAC1 = ARG * FAC1.
JFMULTT:
    JMP FMULTT

;; Jump table entry for FDIV: FAC1 = the bank 1 value at A (low), Y (high) divided by FAC1.
JFDIV:
    JMP FDIV

;; Jump table entry for FDIVT: FAC1 = ARG / FAC1.
JFDIVT:
    JMP FDIVT

;; Jump table entry for LOG: natural logarithm of FAC1.
JLOG:
    JMP LOG

;; Jump table entry for INT: FAC1 = INT(FAC1), still a float.
JINT:
    JMP INT

;; Jump table entry for SQR: square root of FAC1.
JSQR:
    JMP SQR

;; Jump table entry for NEGOP: negates FAC1.
JNEGOP:
    JMP NEGOP

;; Jump table entry for FPWR: loads FAC1 from A (low), Y (high) in the memory currently mapped in, then FAC1 = ARG
;; raised to FAC1.
JFPWR:
    JMP FPWR

;; Jump table entry for FPWRT: FAC1 = ARG raised to FAC1.
JFPWRT:
    JMP FPWRT

;; Jump table entry for EXP: e raised to FAC1.
JEXP:
    JMP EXP

;; Jump table entry for COS: cosine of FAC1 in radians.
JCOS:
    JMP COS

;; Jump table entry for SIN: sine of FAC1 in radians.
JSIN:
    JMP SIN

;; Jump table entry for TAN: tangent of FAC1 in radians.
JTAN:
    JMP TAN

;; Jump table entry for ATN: arctangent of FAC1.
JATN:
    JMP ATN

;; Jump table entry for ROUND: rounds FAC1 using its rounding byte FACOV.
JROUND:
    JMP ROUND

;; Jump table entry for ABS: clears the sign of FAC1.
JABS:
    JMP ABS

;; Jump table entry for SIGN: A = 0, 1 or $FF for FAC1 zero, positive or negative.
JSIGN:
    JMP SIGN

;; Jump table entry for FCOMP: compares FAC1 with the value at A (low), Y (high), read from the memory currently
;; mapped in (not bank 1); A = 0, 1 or $FF for equal, FAC1 greater or FAC1 smaller.
JFCOMP:
    JMP FCOMP

;; Jump table entry for RND_0: a new random number in FAC1. The negative and zero flags on entry choose the seed:
;; negative uses FAC1, zero uses the CIA 1 timers, otherwise the last random number.
JRND_0:
    JMP RND_0

;; Jump table entry for CONUPK: loads ARG from the bank 1 address in A (low), Y (high).
JCONUPK:
    JMP CONUPK

;; Jump table entry for ROMUPK: loads ARG from the address in A (low), Y (high) in the memory currently mapped in.
JROMUPK:
    JMP ROMUPK

;; Jump table entry for MOVFRM: loads FAC1 from the bank 1 address in A (low), Y (high).
JMOVFRM:
    JMP MOVFRM

;; Jump table entry for MOVFM: loads FAC1 from the address in A (low), Y (high) in the memory currently mapped in.
JMOVFM:
    JMP MOVFM

;; Jump table entry for MOVMF: rounds FAC1 and stores it at the address in X (low), Y (high).
JMOVMF:
    JMP MOVMF

;; Jump table entry for MOVFA: copies ARG to FAC1.
JMOVFA:
    JMP MOVFA

;; Jump table entry for MOVAF: copies FAC1 (rounded) to ARG.
JMOVAF:
    JMP MOVAF

;; Not a callable entry: its operand gives programs the address of OPTAB, the operator priority and dispatch table.
JOPTAB:
    JMP OPTAB

;; Jump table entry for DRAWLN: draws a bitmap line.
JDRAWLN:
    JMP DRAWLN

;; Jump table entry for GPLOT: plots a bitmap point.
JGPLOT:
    JMP GPLOT

;; Jump table entry for CIRSUB: the circle drawing helper.
JCIRSUB:
    JMP CIRSUB

;; Jump table entry for RUN, the statement handler.
JRUN:
    JMP RUN

;; Jump table entry for RUNC: resets the text pointer to the start of the program and does CLR.
JRUNC:
    JMP RUNC

;; Jump table entry for CLEAR, the CLR statement handler.
;; Also: JCLR (M128)
JCLEAR:
    JMP CLEAR

;; Jump table entry for NEW, the statement handler.
JNEW:
    JMP NEW

;; Jump table entry for LNKPRG: rebuilds the line links of the program.
JLNKPRG:
    JMP LNKPRG

;; Jump table entry for CRUNCH: tokenizes the line in the input buffer.
JCRUNCH:
    JMP CRUNCH

;; Jump table entry for FNDLIN: finds the program line numbered LINNUM.
;; Out: carry = set if the line exists
;; Also: JFNDLN (M128)
JFNDLIN:
    JMP FNDLIN

;; Jump table entry for NEWSTT: goes on to the next statement.
JNEWSTT:
    JMP NEWSTT

;; Jump table entry for EVAL: evaluates one term of an expression.
JEVAL:
    JMP EVAL

;; Jump table entry for FRMEVL: evaluates an expression.
JFRMEVL:
    JMP FRMEVL

;; Jump table entry for RUN_A_PROGRAM: the part of RUN that relinks and starts a freshly loaded program.
JRUN_A_PROGRAM:
    JMP RUN_A_PROGRAM

;; Jump table entry for SETEXC: marks BASIC as running a program.
JSETEXC:
    JMP SETEXC

;; Jump table entry for LINGET: reads a line number from the text into LINNUM.
JLINGET:
    JMP LINGET

;; Jump table entry for GARBA2: string garbage collection.
JGARBA2:
    JMP GARBA2

;; Jump table entry for EXECUTE_A_LINE: BASIC's direct mode main loop.
JEXECUTE_A_LINE:
    JMP EXECUTE_A_LINE
    .res $B000-*,$FF
