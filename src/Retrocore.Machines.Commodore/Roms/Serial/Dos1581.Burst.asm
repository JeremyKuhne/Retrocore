; COMMODORE 1581 DOS: THE FAST SERIAL BUS AND THE BURST COMMANDS ($B8D2-$C0BD)

; The burst commands (U0) and the fast load, for a computer with a fast serial bus.

;; The fast load without the fast bus: does nothing.
SLODOWN:
    JMP ENDCMD

;; The fast load burst command: finds the file named after "U0" and the command byte and sends it to the computer over
;; the fast bus. Each block goes as a status byte (the job's status, 0 or 1 when good) and then its 254 data bytes,
;; straight from the track cache; the last block goes as $1F, a byte count and the data. A name of "*" loads the file
;; loaded last again, from PRGTRK and PRGSEC. The file must be a program file unless bit 7 of the command byte
;; (SWITCH) is set. A missing file sends status 2 and gives 62 FILE NOT FOUND, no disk 74 DRIVE NOT READY (SYSERR); a
;; disk error sends 2 and reports it (CTLERR). Bit 7 of TMP+4 marks the first block.
FSTLOAD:
    LDA #BIT3
    BIT FSFLAG
    BEQ SLODOWN
    JSR SPOUT
    JSR SET_FIL
    BCS FSTLOAD_NO_DRIVE
    JSR AUTOI
    LDA NODRV
    BNE FSTLOAD_NO_DRIVE
    LDA #BIT7
    STA TMP+4
    JSR SETVECTORS
    LDA CMDBUF
    CMP #'*'
    BNE FSTLOAD_FIND_FILE
    LDA PRGTRK
    BEQ FSTLOAD_FIND_FILE
    PHA
    LDA PRGSEC
    STA FILSEC
    PLA
    JMP FSTLOAD_START
FSTLOAD_FIND_FILE:
    LDA #0
    TAY
    TAX
    STA FILTBL
    JSR ONEDRV
    LDA F2CNT
    PHA
    LDA #1
    STA F2CNT
    LDA #$FF
    STA R0
    JSR LOOKUP
    PLA
    STA F2CNT
    JSR RESVECTORS
    BIT SWITCH
    BMI FSTLOAD_CHECK_FOUND
    LDA PATTYP
    AND #TYPMSK
    CMP #2
    BNE FSTLOAD_NOT_FOUND
FSTLOAD_CHECK_FOUND:
    LDA FILTRK
    BNE FSTLOAD_START
FSTLOAD_NOT_FOUND:
    LDX #%00000010
    .byte SKIP2
FSTLOAD_NO_DRIVE:
    LDX #%00001111
    JMP SYSERR
FSTLOAD_START:
    STA PRGTRK
    LDX #0
    STA HDRS,X
    LDA FILSEC
    STA PRGSEC
    STA HDRS+1,X
FSTLOAD_READ_BLOCK:
    CLI
    LDX #0
    LDA #TREAD_DV
    JSR STBCTR
    TAX
    CPX #2
    BCC FSTLOAD_SEND_BLOCK
    JMP CTLERR
FSTLOAD_SEND_BLOCK:
    SEI
    LDY #0
    STY BUFPNT
    LDA a:CACHEOFF,Y
    AND #ALL-BIT7
    CLC
    ADC CACHE+1
    STA BUFPNT+1
    LDA (BUFPNT),Y
    BEQ END_OF_FILE
    ASL TMP+4
    JSR JHANDSK
    LDY #2
FSTLOAD_SEND_DATA:
    LDA (BUFPNT),Y
    TAX
    JSR JHANDSK
    INY
    BNE FSTLOAD_SEND_DATA
    LDX #0
    LDA (BUFPNT),Y
    STA HDRS,X
    INY
    LDA (BUFPNT),Y
    STA HDRS+1,X
    JMP FSTLOAD_READ_BLOCK

;; The fast load's last block (its link track is 0): sends $1F, then the count and the data. When the last block is
;; also the first, the count sent leaves out the two load-address bytes, which follow it, and then the data; otherwise
;; the count is the number of data bytes and the data follow. Then ends with ENDCMD. A one-block file holding only its
;; load address would send a count of 0 and then 256 bytes, since the loop counts down before testing (not checked on
;; hardware).
END_OF_FILE:
    LDX #$1F
    JSR JHANDSK
    BIT TMP+4
    BPL END_OF_FILE_COUNT
    LDY #1
    LDA (BUFPNT),Y
    SEC
    SBC #3
    STA TMP
    TAX
    JSR JHANDSK
    INY
    LDA (BUFPNT),Y
    TAX
    JSR JHANDSK
    INY
    LDA (BUFPNT),Y
    TAX
    JSR JHANDSK
    LDY #4
    BNE END_OF_FILE_SEND_DATA
END_OF_FILE_COUNT:
    LDY #1
    LDA (BUFPNT),Y
    TAX
    DEX
    STX TMP
    JSR JHANDSK
    LDY #2
END_OF_FILE_SEND_DATA:
    LDA (BUFPNT),Y
    TAX
    JSR JHANDSK
    INY
    DEC TMP
    BNE END_OF_FILE_SEND_DATA
    JMP ENDCMD

;; VERROR points here while the file is looked up: a job failed.
;; In: A = the job's result code
FLDERROR:
    TAX
    JSR RESVECTORS

;; A disk error: 2 goes to the computer, and the code to the error handler.
;; In: X = the job's result code
CTLERR:
    JSR FINLD
    LDX #0
    JMP ERROR

;; Meant for VCMDER2 while the file is looked up. It sends 2 to the computer, and falls into SYSERR with X = 2, which
;; sends 2 again and always reports 62 FILE NOT FOUND, whatever the error was.
FLDCMDERR:
    PHA
    PHP
    SEI
    LDX #2
    JSR JHANDSK
    PLP
    JSR RESVECTORS
    PLA

;; Ends a fast load that did not start: 62 FILE NOT FOUND, or 74 DRIVE NOT READY.
;; In: X = 2 when the file is not there
SYSERR:
    JSR FINLD
    CMP #2
    BEQ SYSERR_NOT_FOUND
    LDA #NODRIV
    .byte SKIP2
SYSERR_NOT_FOUND:
    LDA #FLNTFD
    JMP CMDERR

;; Sends 2 to the computer, the status of a load that failed.
;; In: X = a code
;; Out: A = the code
FINLD:
    SEI
    STX TMP
    LDX #2
    JSR JHANDSK
    LDA TMP
    RTS

;; Turns the fast load command into a plain file name for LOOKUP: drops the "U0?" (or "U0?:") from the front of CMDBUF
;; and shortens CMDSIZ to match. A name that starts with "1:" asks for drive 1, which is refused.
;; Out: carry = set when drive 1 was named
SET_FIL:
    LDY #3
    LDA CMDSIZ
    SEC
    SBC #3
    STA CMDSIZ
    LDA CMDBUF+4
    CMP #':'
    BNE SET_FIL_CHECK_COLON
    LDA CMDBUF+3
    TAX
    AND #'0'
    CMP #'0'
    BNE SET_FIL_CHECK_COLON
    CPX #'1'
    BEQ SET_FIL_DRIVE1
SET_FIL_CHECK_COLON:
    LDA CMDBUF+3
    CMP #':'
    BNE SET_FIL_COPY
    DEC CMDSIZ
    INY
SET_FIL_COPY:
    LDX #0
SET_FIL_COPY_LOOP:
    LDA CMDBUF,Y
    STA CMDBUF,X
    INY
    INX
    CPX CMDSIZ
    BNE SET_FIL_COPY_LOOP
    CLC
    .byte SKIP1
SET_FIL_DRIVE1:
    SEC
    RTS

;; Sends X to the computer over the fast bus with the burst handshake, like HSKRD: waits until the computer's CLK
;; differs from the state kept in bit 2 of FSFLAG, writes the byte to SDR, flips the bit and waits for the 8520 to
;; finish. If ATN is pulled meanwhile it goes to the ATN server and does not return. It is reached through JHANDSK, a
;; jump in RAM that a program may change.
;; In: X = the byte
HANDSK:
HANDSK_WAIT_CLOCK:
    LDA PB
    CMP PB
    BNE HANDSK_WAIT_CLOCK
    AND #$FF
    BMI HANDSK_ATN
    EOR FSFLAG
    AND #4
    BEQ HANDSK_WAIT_CLOCK
    STX SDR
    EOR FSFLAG
    STA FSFLAG
    LDA #8
HANDSK_WAIT_SENT:
    BIT ICR
    BEQ HANDSK_WAIT_SENT
    RTS
HANDSK_ATN:
    JMP JATNSRV

;; Saves the error vectors, and points VERROR at FLDERROR and VCMDER2 at FLDCMDERR. The last is a slip: the low byte
;; goes into both bytes, so an error in the lookup jumps to $DFDF, where there is no code.
SETVECTORS:
    JSR SAVECTORS
    LDA #<FLDERROR
    STA VERROR
    LDA #>FLDERROR
    STA VERROR+1
    LDA #<FLDCMDERR
    STA VCMDER2
    LDA #<FLDCMDERR
    STA VCMDER2+1
    RTS

;; Saves VERROR and VCMDER2 in SAVECTS.
SAVECTORS:
    LDA VERROR
    STA SAVECTS
    LDA VERROR+1
    STA SAVECTS+1
    LDA VCMDER2
    STA SAVECTS+2
    LDA VCMDER2+1
    STA SAVECTS+3
    RTS

;; Puts them back.
RESVECTORS:
    LDA SAVECTS
    STA VERROR
    LDA SAVECTS+1
    STA VERROR+1
    LDA SAVECTS+2
    STA VCMDER2
    LDA SAVECTS+3
    STA VCMDER2+1
    RTS

;; A logical read of a disk that is not the DOS's: status %10001101.
LOGICAL_ERR:
    LDA #%10001101
    JMP FAIL

;; Burst read of the DOS's own 256-byte sectors, bit 7 of SWITCH set: track CMDBUF+3, from sector CMDBUF+4, CMDBUF+5
;; of them. Each is read, and goes out as a status byte and its data.
LOGICAL_RD:
    LDA DKORAMASK
    BMI LOGICAL_ERR
    LDX #0
    LDA CMDBUF+3
    STA HDRS,X
    LDA CMDBUF+4
    STA HDRS+1,X
    LDA #READ_DV
    JSR STBCTL
    JSR UPINST
    BIT SWITCH
    BVS LERROR_SW
    CMP #2
    BCC LERROR_SW
    JMP FAIL

;; The status and the data. Bit 6 of SWITCH ignores errors.
LERROR_SW:
    JSR HSKSTAT
    LDY #0
    STY BUFPNT
    LDA #>BUFF0
    STA BUFPNT+1
LERROR_SW_SEND:
    LDA (BUFPNT),Y
    JSR HSKRD
    INY
    BNE LERROR_SW_SEND
    DEC CMDBUF+5
    BEQ LERROR_SW_END
    JSR LSECTNX
    JMP LOGICAL_RD
LERROR_SW_END:
    JMP LCHKSEE

;; The disk was changed: status %1011.
NCHNL:
    LDA #%00001011
    .byte SKIP2

;; Drive 1 asked for: status %01001111, no such drive.
NDKRD:
    LDA #%01001111

;; Puts status A into DKMODE with UPINST, sends DKMODE to the computer as a burst status byte (STATQY), then FINAL.
;; In: A = the job's result code
FAIL:
    JSR UPINST
    JSR STATQY

;; Returns when BURST_STAT is 0 or 1 (no error); otherwise goes to EXBAD.
FINAL:
    LDA BURST_STAT
    CMP #2
    BCS EXBAD
    RTS

;; Reports the status on the error channel: ERROR with its low four bits for job 0. It does not return.
;; In: A = the status
EXBAD:
    AND #15
    LDX #0
    JMP ERROR

;; Burst read: sectors of the disk's own size, on track CMDBUF+3, from sector CMDBUF+4, CMDBUF+5 of them, on the side
;; in bit 4 of SWITCH. Each goes out as a status byte and its data, by the clock handshake (HSKRD). Bit 7 of SWITCH
;; reads the DOS's own sectors instead, and bit 6 ignores errors. A changed disk is refused.
FSTRD:
    LDA WPSW
    BNE NCHNL

;; Each sector: read into the track cache.
FSTREAD:
    JSR SPOUT
    LDA SWITCH
    BMI LOGICAL_RD
    LDX #0
    LDA CMDBUF+3
    STA HDRS,X
    LDA CMDBUF+4
    STA HDRS+1,X
    LDA SWITCH
    AND #BIT4
    STA SIDS,X
    LDA #TPREAD_DV
    JSR STBCTL
    JSR UPINST
    BIT SWITCH
    BVS ERROR_SW
    CMP #2
    BCS FAIL

;; The status.
ERROR_SW:
    JSR HSKSTAT

;; The data, from the cache: a sector of size 3, 1024 bytes, is four pages; the smaller sizes are as many pages as
;; their number.
BUFFER_SW:
    LDY #0
    STY BUFPNT
    LDA a:CACHEOFF,Y
    AND #ALL-BIT7
    CLC
    ADC CACHE+1
    STA BUFPNT+1
    LDX PSECTORSIZ
    CPX #3
    BNE BUFFER_SW_SEND
    INX
BUFFER_SW_SEND:
    LDA (BUFPNT),Y
    JSR HSKRD
    INY
    BNE BUFFER_SW_SEND
    DEX
    BEQ TRANS_SW
    INC BUFPNT+1
    BNE BUFFER_SW_SEND

;; The next sector, or the end.
TRANS_SW:
    DEC CMDBUF+5
    BEQ TRANS_SW_END
    JSR SECTNX
    JMP FSTREAD
TRANS_SW_END:
    JMP CHKSEE

;; A logical write to a disk that is not the DOS's: the status is noted, and bit 3 of SWITCH ends the write once the
;; computer's data is in.
LOGICAL_WERR:
    LDA #%10001101
    STA BURST_STAT
    LDA SWITCH
    ORA #%00001000
    STA SWITCH
    BNE LFSTWRITE

;; Burst write of the DOS's own 256-byte sectors, bit 7 of SWITCH set, as LOGICAL_RD reads them.
LOGICAL_WRT:
    LDA DKORAMASK
    BMI LOGICAL_WERR

;; Each byte: the clock line changes to ask for it, and the serial port gets it.
LFSTWRITE:
    LDY #0
    STY BUFPNT
    LDA #>BUFF0
    STA BUFPNT+1
LFSTWRITE_ASK:
    LDA PB
    EOR #CLKOUT
    BIT ICR
    STA PB
    LDA #8
LFSTWRITE_WAIT:
    BIT PB
    BMI LFSTWRITE_ATN
    BIT ICR
    BEQ LFSTWRITE_WAIT
    LDA SDR
    STA (BUFPNT),Y
    INY
    BNE LFSTWRITE_ASK
    BEQ LTRANS_SW1
LFSTWRITE_ATN:
    JSR TSTATN
    JMP LFSTWRITE_WAIT

;; The write fails, with the status noted before.
LABORT_SW:
    LDA BURST_STAT
    JMP FAIL

;; Writes the sector, sends the status, and goes on with the next.
LTRANS_SW1:
    JSR CLKHI
    LDA SWITCH
    AND #%00001000
    BNE LABORT_SW
    LDX #0
    LDA CMDBUF+3
    STA HDRS,X
    LDA CMDBUF+4
    STA HDRS+1,X
    LDA #WRTSD_DV
    JSR STBCTL
    JSR UPINST
    JSR STATQB
    BIT SWITCH
    BVS LTRANS_SW1_NEXT
    LDA BURST_STAT
    CMP #2
    BCC LTRANS_SW1_NEXT
    JMP EXBAD
LTRANS_SW1_NEXT:
    DEC CMDBUF+5
    BEQ LTRANS_SW1_END
    JSR LSECTNX
    JMP LOGICAL_WRT
LTRANS_SW1_END:
    JMP LCHKSEE

;; The disk was changed: status %1011, once the data is in.
WNOCHNL:
    LDA #%00001011
    .byte SKIP2

;; Drive 1 asked for: status %01001111, once the data is in.
NDKWRT:
    LDA #%01001111
    STA BURST_STAT
    JMP FSTWRT1

;; Burst write, by the same bytes as FSTRD: the controller finds the sector's place in the track cache first, the
;; computer's data goes straight there, and then the status goes out. An error, or a changed disk, still takes the
;; data.
FSTWRT:
    LDA WPSW
    BNE WNOCHNL
    LDA SWITCH
    BPL FSTWRT_FIND_PLACE
    JMP LOGICAL_WRT
FSTWRT_FIND_PLACE:
    LDX #0
    LDA SWITCH
    AND #BIT4
    STA SIDS,X
    LDA CMDBUF+3
    STA HDRS,X
    LDA CMDBUF+4
    STA HDRS+1,X
    LDA #TPWRT_DV
    JSR STBCTL
    JSR UPINST
    CMP #2
    BCC FSTWRITE
    LDA #0
    STA DIRTY

;; Bit 3 of SWITCH: the write fails once the data is in.
FSTWRT1:
    LDA SWITCH
    ORA #%00001000
    STA SWITCH

;; Each byte: the clock line changes to ask for it, and the serial port gets it.
FSTWRITE:
    JSR CACHEPOINT
    LDX PSECTORSIZ
    CPX #3
    BNE FSTWRITE_ASK
    INX
FSTWRITE_ASK:
    LDA PB
    EOR #CLKOUT
    BIT ICR
    STA PB
    LDA #8
FSTWRITE_WAIT:
    BIT PB
    BMI FSTWRITE_ATN
    BIT ICR
    BEQ FSTWRITE_WAIT
    LDA SDR
    STA (BUFPNT),Y
    INY
    BNE FSTWRITE_ASK
    INC BUFPNT+1
    DEX
    BNE FSTWRITE_ASK
    BEQ TRANS_SW1
FSTWRITE_ATN:
    JSR TSTATN
    JMP FSTWRITE_WAIT

;; The write fails, with the status noted before.
ABORT_SW:
    LDA BURST_STAT
    JMP FAIL

;; The sector is in: the status goes out.
TRANS_SW1:
    JSR CLKHI
    LDA SWITCH
    AND #%00001000
    BNE ABORT_SW
    JSR STATQB
    BIT SWITCH
    BVS BUFFER_SW1
    LDA BURST_STAT
    CMP #2
    BCC BUFFER_SW1
    JMP EXBAD

;; The next sector, or the end.
BUFFER_SW1:
    DEC CMDBUF+5
    BEQ BUFFER_SW1_END
    JSR SECTNX
    JMP FSTWRT
BUFFER_SW1_END:
    JMP CHKSEE

;; Points BUFPNT to a sector's place in the track cache.
;; In: CMDBUF+4 = the sector's number on the disk
;; Out: Y = 0
CACHEPOINT:
    LDY #0
    STY BUFPNT
    LDA CMDBUF+4
    SEC
    SBC PSTARTSEC
    LDX PSECTORSIZ
CACHEPOINT_SHIFT:
    DEX
    BEQ CACHEPOINT_STORE
    ASL
    JMP CACHEPOINT_SHIFT
CACHEPOINT_STORE:
    CLC
    ADC CACHE+1
    STA BUFPNT+1
    RTS

;; Burst inquire disk: logs a disk in. The head is restored, the disk initialized if it is the DOS's, and a sector's
;; header read on the side in bit 4 of SWITCH. The status goes to the computer. The header's size byte then gives the
;; sectors per track. QUERDK calls it too.
FSTSEK:
    LDA CMDBUF+2
    AND #1
    BNE FSTSEK_NO_DRIVE
    LDX #0
    STX DKMODE
    LDA #RESTORE_DV
    JSR STBCTL
    PHP
    CLI
    LDA #BIT7
    STA XJOBRTN
    JSR FINTDSK
    JSR INITDR
    ASL XJOBRTN
    PLP
    LDA SWITCH
    AND #BIT4
    LSR
    LSR
    LSR
    LSR
    STA SIDS,X
    LDA #SIDE_DV
    JSR STROBE_CONTROLLER
    LDA #SEEKHD_DV
    JSR STBCTL
    .byte SKIP2
FSTSEK_NO_DRIVE:
    LDA #%01001111
FSTSEK_REPORT:
    JSR FAIL
    LDA #1
    STA MINSEK
    STA PSTARTSEC
    LDX HEADER+3
    LDA NSECKS,X
    BEQ FSTSEK_BAD_SIZE
    STA PNUMSEC
    STA PENDSEC
    STA MAXSEK
    RTS
FSTSEK_BAD_SIZE:
    LDA #$0E
    BNE FSTSEK_REPORT

;; The sectors on a track side, by the sector size: none for 128 bytes, 16 for 256, 10 for 512 and 5 for 1024.
NSECKS:
    .byte 0,16,10,5

;; Drive 1 asked for: status %01001111.
NONEDR:
    LDA #%01001111
    JSR UPINST
    JMP FINAL

;; Burst format: with bit 7 of the command byte set, formats with the parameters in the bytes after it, each of which
;; may be left out from the last: the sector size, the last track, the sectors per track, the first track, the fill
;; byte, the first sector's number and the gap. A disk made so is not one of the DOS's.
FSTFMT:
    LDA CMDBUF+2
    AND #1
    BNE NONEDR
    LDA CMDBUF+2
    BPL USENEW
    LDA CMDSIZ
    SEC
    SBC #3
    TAY
    BEQ SZ00
    LDA CMDBUF+3
    STA PSECTORSIZ
    DEY
    BEQ LT00
    DEY
    BEQ NS00
    DEY
    BEQ ST00
    DEY
    BEQ FL00
    DEY
    BEQ SS00
    LDA CMDBUF+8
    STA PSTARTSEC
    DEY
    BEQ GAP00
    LDA CMDBUF+9
    STA GAP3
    JMP STARTFMT

;; The command that a format without parameters is run as.
FMTFIL:
    .byte "N0:COPYRIGHT CBM,86",$0D

;; No parameters: FMTFIL is run, which makes one of the DOS's own disks.
USENEW:
    LDY #FLENF-1
USENEW_COPY:
    LDA FMTFIL,Y
    STA CMDBUF,Y
    DEY
    BPL USENEW_COPY
    LDA #20
    STA CMDSIZ
    LDA #17
    STA FILTBL+1
    LDA #1
    STA FILTBL
    LDX #0
    JMP JNEW

;; Each entry from here on fills in one parameter that was left out, and falls through to the next.
CP00:

;; 512 bytes.
SZ00:
    LDA #SYSIZ
    STA PSECTORSIZ

;; Track 79.
LT00:
    LDA #79
    STA CMDBUF+4

;; As many sectors as NSECKS says.
NS00:
    LDX PSECTORSIZ
    LDA NSECKS,X
    STA CMDBUF+5

;; Track 0.
ST00:
    LDA #0
    STA CMDBUF+6

;; $E5.
FL00:
    LDA #$E5
    STA CMDBUF+7

;; Sectors numbered from 1.
SS00:
    LDA #1
    STA PSTARTSEC

;; The gap for the sector size.
GAP00:
    LDX PSECTORSIZ
    LDA GP3,X
    STA GAP3

;; Formats, and puts PMAXTRK, FILLBYTE and STARTRK back afterwards.
STARTFMT:
    LDA STARTRK
    PHA
    LDA FILLBYTE
    PHA
    LDA PMAXTRK
    PHA
    LDA CMDBUF+4
    STA PMAXTRK
    LDA CMDBUF+5
    STA PNUMSEC
    CLC
    ADC PSTARTSEC
    SEC
    SBC #1
    STA PENDSEC
    STA MAXSEK
    LDY CMDBUF+6
    INY
    STY STARTRK
    LDA CMDBUF+7
    STA FILLBYTE
    LDA STARTRK
    STA TRACK
    LDA #0
    STA SECTOR
    JSR SETH
    LDA #RESTORE_DV
    JSR STROBE_CONTROLLER
    LDA #FORMATDK_DV
    JSR STROBE_CONTROLLER
    CMP #2
    BCS C_801

;; It worked.
C_802:
    LDA #0
    .byte SKIP2

;; It failed, status 6; the status goes into DKMODE, but not to the computer.
C_801:
    LDA #6
    JSR UPINST
    PLA
    STA PMAXTRK
    PLA
    STA FILLBYTE
    PLA
    STA STARTRK
    JMP FINAL

;; The gap after a sector, by the sector size.
GP3:
    .byte 14,22,38,68

;; Burst interleave, which this drive does not have: status %1110 and 31 SYNTAX ERROR.
CPMINT:
    LDA #%00001110
    JSR UPINST
    LDA #BADCMD
    JMP CMDERR

;; Burst query disk format: logs the disk in with FSTSEK, which sends the first status byte. Then, on track CMDBUF+3
;; if bit 7 of SWITCH is set, it reads headers until a sector comes round again, which gives the track's sector
;; numbers. A second status byte follows, and when there was no error the number of sectors, the logical track, the
;; lowest and the highest sector and an interleave of 1. With bit 5 of SWITCH set the sector numbers themselves
;; follow, in the order read.
QUERDK:
    JSR FSTSEK
    LDX #0
    STX TMP+5
    LDA #RESTORE_DV
    JSR QUERY_PATCH
    CMP #2
    BCS QUERDK_STATUS
    LDA HEADER
    STA PSTARTRK
    BIT SWITCH
    BPL QUERDK_FIRST_HEADER
    LDA CMDBUF+3
    STA HDRS2
    LDA #SEEK_DV
    JSR STROBE_CONTROLLER
    CMP #2
    BCS QUERDK_STATUS
QUERDK_FIRST_HEADER:
    LDA SWITCH
    AND #BIT4
    LSR
    LSR
    LSR
    LSR
    STA SIDS,X
    LDA #SIDE_DV
    JSR STROBE_CONTROLLER
    LDA #SEEKHD_DV
    JSR STROBE_CONTROLLER
    CMP #2
    BCS QUERDK_STATUS
    LDA HEADER+2
    STA TMP+6
QUERDK_NEXT_HEADER:
    LDX #0
    LDA #SEEKHD_DV
    JSR STROBE_CONTROLLER
    CMP #2
    BCS QUERDK_STATUS
    LDA HEADER+2
    LDY TMP+5
    STA CMDBUF+11,Y
    INC TMP+5
    CPY #31
    BCS QUERDK_TOO_MANY
    CMP TMP+6
    BNE QUERDK_NEXT_HEADER
    LDA TMP+5
    STA PNUMSEC
    LDA #0
    .byte SKIP2
QUERDK_TOO_MANY:
    LDA #2
QUERDK_STATUS:
    JSR UPINST
    CMP #2
    BCC QUERDK_SEND
    JMP FAIL
QUERDK_SEND:
    JSR MAXMIN
    JSR SPOUT
    LDA MINSEK
    STA PSTARTSEC
    LDA MAXSEK
    STA PENDSEC
    JSR HSKSTAT
    LDA PNUMSEC
    JSR HSKRD
    LDA HEADER
    JSR HSKRD
    LDA MINSEK
    JSR HSKRD
    LDA MAXSEK
    JSR HSKRD
    LDA #1
    JSR HSKRD
    LDA #BIT5
    BIT SWITCH
    BEQ QUERDK_RETURN
    LDY #0
QUERDK_SEND_SECTOR:
    LDA CMDBUF+11,Y
    JSR HSKRD
    INY
    CPY PNUMSEC
    BNE QUERDK_SEND_SECTOR
QUERDK_RETURN:
    RTS

;; Burst inquire status: with bit 7 of SWITCH set DKMODE is sent (STATQY); with it clear it is set (WRSTAT).
INQST:
    BIT SWITCH
    BPL WRSTAT

;; Sends DKMODE to the computer as a burst status byte, and turns the fast bus back to input.
STATQY:
    JSR SPOUT
    JSR HSKSTAT
    JMP SPINP

;; DKMODE = CMDBUF+3; with bit 5 of SWITCH set the masks that UPINST uses are set too, from the two bytes after it.
;; With bit 6 set the disk is logged in again.
WRSTAT:
    LDA CMDBUF+3
    STA DKMODE
    LDA #BIT5
    BIT SWITCH
    BEQ WRSTAT_TEST_LOGIN
    LDA CMDBUF+4
    STA DKORAMASK
    LDA CMDBUF+5
    STA DKANDMASK
WRSTAT_TEST_LOGIN:
    BIT SWITCH
    BVC FINTDSK
    PHP
    CLI
    LDA #BIT7
    STA XJOBRTN
    JSR JINTDSK
    JSR INITDR
    ASL XJOBRTN
    PLP
    RTS

;; Sets the default track and sector sizes, as if the disk had been changed.
FINTDSK:
    LDA #BIT0
    STA WPSW
    JMP JINTDSK

;; Burst backup: not implemented, 31 SYNTAX ERROR. The status meant for DKMODE, %1110, goes into X, where UPINST takes
;; it from A.
DUPLC1:
    LDX #%00001110
    JSR UPINST
    LDA #BADCMD
    JMP CMDERR

;; Burst dump of the track cache: writes the cache to the disk if it was changed. With bit 7 of the command byte set
;; it is written whatever its state, to track CMDBUF+3 on the side in bit 6. The status goes to the computer.
DUMPBUF:
    LDA CMDBUF+2
    TAY
    AND #1
    BNE DUMPBUF_NO_DRIVE
    LDX #0
    TYA
    BPL DUMPBUF_IF_CHANGED
    AND #BIT6
    LSR
    LSR
    LSR
    LSR
    LSR
    LSR
    AND #BIT0
    STA CACHESIDE
    LDA CMDBUF+3
    STA CACHETRK
    LDA #BIT7
    STA DIRTY
DUMPBUF_IF_CHANGED:
    LDA DIRTY
    BPL DUMPBUF_CLEAN
    LDA #DETWP_DV
    JSR STROBE_CONTROLLER
    STA WPSTAT
    BNE DUMPBUF_STATUS
    LDA #BIT7
    STA XJOBRTN
    JSR JDUMPTRK
    ASL XJOBRTN
    .byte SKIP2
DUMPBUF_NO_DRIVE:
    LDA #%01001111
    .byte SKIP2
DUMPBUF_CLEAN:
    LDA #0
DUMPBUF_STATUS:
    JMP FAIL

;; The DOS counts tracks from 1, the controller from 0.
LCHKSEE:
    DEC CMDBUF+6

;; After a burst read or write, moves the head to the next track in CMDBUF+6, if the command has seven bytes, so that
;; the next command finds it already there.
CHKSEE:
    LDA CMDSIZ
    CMP #7
    BCC CHKSEE_RETURN
    LDX #0
    LDA CMDBUF+6
    STA HDRS,X
    LDA #PSEEK_DV
    JMP STROBE_CONTROLLER
CHKSEE_RETURN:
    RTS

;; Sends DKMODE, and waits for the computer's clock answer (BURST), after a sector was written.
STATQB:
    JSR SPOUT
    JSR HSKSTAT
    JSR BURST
    JMP SPINP

;; Notes a job's result: BURST_STAT = the code, and DKMODE = its bit 7, the sector size in bits 4 and 5, and the code.
;; DKANDMASK and DKORAMASK then change it.
;; In: A = the code
;; Out: A = the code
UPINST:
    STA BURST_STAT
    LDX PSECTORSIZ
    LDA DKMODE
    AND #%10000000
    ORA BURST_STAT
    ORA SHFTSIZ,X
    AND DKANDMASK
    ORA DKORAMASK
    STA DKMODE
    LDA BURST_STAT
    RTS

;; The sector sizes 0 to 3 as they are in DKMODE.
SHFTSIZ:
    .byte $00,$10,$20,$30

;; HSKRD's ATN check: goes to TSTATN, which goes on to the ATN server when ATN is pulled and not being served already.
;; It is a jump, not a call: if TSTATN returns, HSKRD's byte is still on the stack, and the return goes to a wrong
;; address.
HSKTST:
    JMP TSTATN

;; Sends A to the computer over the fast bus with the burst handshake: waits (checking ATN) until the computer's CLK
;; differs from the state kept in bit 2 of FSFLAG, then shifts the byte out of the 8520 (HSKSND). The port must
;; already be set to output (SPOUT).
;; In: A = the byte
HSKRD:
    PHA
HSKRD_WAIT_CLOCK:
    LDA PB
    CMP PB
    BNE HSKRD_WAIT_CLOCK
    AND #$FF
    BMI HSKTST
    EOR FSFLAG
    AND #4
    BEQ HSKRD_WAIT_CLOCK

;; Writes the byte to SDR, flips the bit to the new clock state, and waits for the 8520 to finish shifting.
HSKSND:
    PLA
    STA SDR
    LDA FSFLAG
    EOR #CLKIN
    STA FSFLAG
    LDA #8
HSKSND_WAIT_SENT:
    BIT ICR
    BEQ HSKSND_WAIT_SENT
    RTS

;; Sends DKMODE.
HSKSTAT:
    LDA DKMODE
    JMP HSKRD

;; Runs a job whose track and sector are not to be checked: sets bit 6 of JOBRTN, and falls into STBCTR.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STBCTL:
    PHA
    LDA #BIT6
    STA JOBRTN
    PLA

;; Runs a job with interrupts allowed. On an error it is tried again with error recovery (STBRET), and the error comes
;; back instead of being reported.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STBCTR:
    PHP
    CLI
    STA CMD
    JSR STROBE_CONTROLLER
    CMP #2
    BCC STBCTR_RETURN
    JSR STBRET
STBCTR_RETURN:
    LDA #0
    STA JOBRTN
    LDA JOBS,X
    PLP
    RTS

;; Tries a failed job again with error recovery, with bit 7 of JOBRTN set for a return.
;; In: X = the job, CMD = the command
STBRET:
    LDA JOBRTN
    ORA #BIT7
    STA JOBRTN
    STX JOBNUM
    LDA CMD
    STA LSTJOB,X
    JSR STROBE_CONTROLLER
    JMP WATJOB

;; Writes the changed track cache to the disk, with one try and then as many more as bits 0 to 5 of REVCNT say (256
;; for 0). An error is reported unless XJOBRTN or JOBRTN asks for a return. JDUMPTRK is its entry for programs in the
;; drive.
;; In: X = the job
;; Out: A = the job's result code
DUMPTRK:
    LDA #TRKWRT_DV
    STA LSTJOB,X
    LDA CACHETRK
    STA TRACK
    LDA PSTARTSEC
    STA SECTOR
    STX JOBNUM
    TXA
    JSR SETH
    LDX JOBNUM
    LDA REVCNT
    AND #$3F
    STA CMD
    JSR FIRSTDUMP
    BCC DUMPTRK_RETURN
DUMPTRK_RETRY:
    JSR RETRYDUMP
    BCC DUMPTRK_RETURN
    DEC CMD
    BNE DUMPTRK_RETRY
    BIT XJOBRTN
    BMI DUMPTRK_RETURN
    BIT JOBRTN
    BMI DUMPTRK_RETURN
    JMP QUIT2
DUMPTRK_RETURN:
    RTS

;; Marks the cache changed again, since the controller takes the mark off.
RETRYDUMP:
    LDA #BIT7
    STA DIRTY

;; One try.
FIRSTDUMP:
    LDA TRACK
    STA CACHETRK
    LDY #1
    JMP DOREC1

;; BURST's ATN check: calls TSTATN, then waits on.
BURTST:
    JSR TSTATN

; Waits for the computer to change CLK (the burst acknowledge, checked against bit 2 of FSFLAG, with ATN checked),
; then records the new clock state in that bit. STATQB uses it, after a written sector's status byte.
BURST:
BURST_WAIT:
    LDA PB
    CMP PB
    BNE BURST_WAIT
    AND #$FF
    BMI BURTST
    EOR FSFLAG
    AND #4
    BEQ BURST_WAIT
    EOR FSFLAG
    STA FSFLAG
    RTS

;; Moves a burst command on to the disk's next sector: one up in CMDBUF+4 and, after MAXSEK, back to the first. Going
;; past the last sector always changes to the other side (it flips bit 4 of SWITCH) and, if that bit was set, for the
;; second side, goes to the next track (CMDBUF+3).
SECTNX:
    SEC
    LDA MINSEK
    BEQ SECTNX_FROM_0
    SBC #2
    .byte SKIP2
SECTNX_FROM_0:
    SBC #1
    STA TMP+5
    LDA CMDBUF+4
    CMP MAXSEK
    BEQ SECTNX_LAST
    CLC
    ADC #1
    JMP SECTNX_WRAP
SECTNX_LAST:
    LDA SWITCH
    TAY
    EOR #BIT4
    STA SWITCH
    TYA
    AND #BIT4
    BEQ SECTNX_FIRST
    INC CMDBUF+3
SECTNX_FIRST:
    LDA PSTARTSEC
    BCS SECTNX_STORE
SECTNX_WRAP:
    BCC SECTNX_STORE
    SBC MAXSEK
    CLC
    ADC TMP+5
SECTNX_STORE:
    STA CMDBUF+4
    RTS

;; Moves a burst command on to the next logical sector: one up in CMDBUF+4 and, after the last of the NUMSEC of the
;; track, sector 0 of the next track (CMDBUF+3).
LSECTNX:
    LDA NUMSEC
    SEC
    SBC #1
    STA TMP+5
    LDA CMDBUF+4
    CMP TMP+5
    BEQ LSECTNX_NEXT_TRACK
    CLC
    ADC #1
    JMP LSECTNX_STORE
LSECTNX_NEXT_TRACK:
    INC CMDBUF+3
    LDA #0
LSECTNX_STORE:
    STA CMDBUF+4
    RTS

;; Finds the lowest and the highest of the sector numbers that a disk's headers gave (PNUMSEC of them, at CMDBUF+11).
;; Out: MINSEK = the lowest, MAXSEK = the highest
MAXMIN:
    LDY PNUMSEC
    DEY
    LDA #255
MINIM:
    CMP CMDBUF+11,Y
    BCC NO_MIN
    LDA CMDBUF+11,Y
NO_MIN:
    DEY
    BPL MINIM
    STA MINSEK
    LDY PNUMSEC
    DEY
    LDA #0
MAXIM:
    CMP CMDBUF+11,Y
    BCS NO_MAX
    LDA CMDBUF+11,Y
NO_MAX:
    DEY
    BPL MAXIM
    STA MAXSEK
    RTS
