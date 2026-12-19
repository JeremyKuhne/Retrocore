; COMMODORE 1571 DOS 3.0: THE 1541'S CONTROLLER ($F259-$FE84)

; The 1541's drive controller, used in 1541 mode; 1571 mode runs the one in Dos1571.Gcr.asm, which shares some of
; these routines.

;; Sets up the 1541-mode GCR controller at start-up and runs its first pass. VIA 2's port B gets its directions with
;; the motor and LED off, CA2 goes high so that byte-ready sets the V flag, CB2 high (reading), and timer 1 runs free
;; as the job timer, the only VIA 2 interrupt. Then no drive is active, no format is under way, the block IDs are set
;; (HBID $08, DBID $07), the stepper is at rest (INACT), MINSTP is 200 and AS and AF are 4. It has no RTS: it falls
;; into LCC, so start-up runs one pass. The 1571 adds a patch jump at the start (PTCH48, which clears DRVST) and is
;; called from the reset path (PTCH10) and from the table at $BF00. -03 loaded $20 into the timer's high byte, -05
;; loads TIM ($3A).
CNTINT:
    LDA #%01101111
    STA DDRB2
    AND #$FF-$08-$04-$03
    STA DSKCNT
    JMP PTCH48

;; Return point of the PTCH48 patch inside CNTINT: carries on with the port control setup, with A holding PCR2.
RTCH48:
    AND #$FF-$01
    ORA #$0E
    ORA #$E0
    STA PCR2
    LDA #$41
    STA ACR2
    LDA #0
    STA T1LL2
.if REVISION = 3
    LDA #$20
.else
    LDA #TIM
.endif
    STA T1HL2
    STA T1HC2
    LDA #$7F
    STA IER2
    LDA #$80+$40
    STA IFR2
    STA IER2
    LDA #$FF
    STA CDRIVE
    STA FTNUM
    LDA #$08
    STA HBID
    LDA #$07
    STA DBID
    LDA #<INACT
    STA NXTST
    LDA #>INACT
    STA NXTST+1
    LDA #200
    STA MINSTP
    LDA #4
    STA AS
    LDA #$4
    STA AF

;; One pass of the 1541-mode controller, called from the IRQ handler (IRQ, used while IRQJMP points to it, the
;; power-on state and 1541 mode) on VIA 2's timer 1 interrupt, and from a table entry at $BF06. It is bypassed in 1571
;; mode, where JIRQ calls JLCC and the J... routines do the same work. It saves the stack pointer for ERRR, clears the
;; timer's interrupt and lets byte-ready set V. The first pending job from job 5 down decides: a jump job runs its
;; buffer; a job for drive 1, which does not exist, fails with $0F; with the motor off it is turned on; while it spins
;; up or the head steps, nothing. Otherwise the first job for the drive on the head's track (or any while the track is
;; unknown) is served by its type (a bump, an execute job, or SEAK and its handlers), and with none there the head is
;; sent toward the track of the lowest-numbered job. Every path ends in END or in a buffer's code.
;; In: JOBS = the job queue, HDRS = the jobs' track and sector
;; Out: JOBS = the result codes of the jobs served
LCC:
    TSX
    STX SAVSP
    LDA T1LC2
    LDA PCR2
    ORA #$0E
    STA PCR2

; Start of a scan of the job queue, which ERRR comes back to after each job so that one pass can serve several. Same
; as the 1541's code.
TOP:
    LDY #NUMJOB-1
CONT10:
    LDA a:JOBS,Y
    BPL CONT20
    CMP #JUMPC
    BNE CONT30
    TYA
    JMP EX2
CONT30:
    AND #1
    BEQ CONT35
    STY JOBN
    LDA #$0F
    JMP ERRR
CONT35:
    TAX
    STA DRIVE
    CMP CDRIVE
    BEQ CONT40
    JSR TURNON
    LDA DRIVE
    STA CDRIVE
    JMP END
CONT40:
    LDA DRVST
    BMI CONT50
    ASL
    BPL QUE
CONT50:
    JMP END
CONT20:
    DEY
    BPL CONT10
    JMP END

;; Entered when the motor is ready and the head is still: looks at every job's track to find one on the head's track
;; (GOTU) and, failing that, steps toward the track of the last one scanned, the lowest-numbered job. A job on another
;; drive is skipped.
QUE:
    LDA #$20
    STA DRVST
    LDY #NUMJOB-1
    STY JOBN
QUE10:
    JSR SETJB
    BMI QUE20
QUE05:
    DEC JOBN
    BPL QUE10
    LDY NXTJOB
    JSR SETJB1
    LDA NXTRK
    STA STEPS
    ASL STEPS
    LDA #$60
    STA DRVST
    LDA (HDRPNT),Y
    STA DRVTRK
FIN:
    JMP END
QUE20:
    AND #1
    CMP DRIVE
    BNE QUE05
    LDA DRVTRK
    BEQ GOTU
    SEC
    SBC (HDRPNT),Y
    BEQ GOTU
    EOR #$FF
    STA NXTRK
    INC NXTRK
    LDA JOBN
    STA NXTJOB
    JMP QUE05

;; A job is on the head's track: finds the track's zone to set SECTR (sectors on the track) and the density bits in
;; DSKCNT, then dispatches the job: BMP for a bump, EX for an execute job, otherwise SEAK. The zone table is NZONES in
;; -03 (a track of 36 or more is not stopped by the table: X wraps to $FF and the compare with NZONES+$FF, 255 bytes
;; after the table, stops it, so SECTR comes from NUMSEC+$FE) and TRACKN in -05 (41, 31, 25, 18, so that tracks 36 to
;; 40 use the 17-sector zone).
;; Out: SECTR = sectors on the track, TRACC = the track
GOTU:
    LDX #4
    LDA (HDRPNT),Y
    STA TRACC
GOTU10:
.if REVISION = 3
    CMP NZONES,X
.else
    CMP TRACKN-1,X
.endif
    DEX
    BCS GOTU10
    LDA NUMSEC,X
    STA SECTR
    TXA
    ASL
    ASL
    ASL
    ASL
    ASL
    STA WORK
    LDA DSKCNT
    AND #$9F
    ORA WORK
    STA DSKCNT
    LDX DRIVE
    LDA JOB
    CMP #BUMPC
    BEQ BMP
EXE:
    CMP #EXECD
    BEQ EX
    JMP SEAK

;; Runs the buffer of an execute job: jumps to the start of the job's buffer page. EX2 does the same for job A, used
;; for jump jobs.
EX:
    LDA JOBN
EX2:
    CLC
    ADC #>BUFS
    STA BUFPNT+1
    LDA #0
    STA BUFPNT
EX3:
    JMP (BUFPNT)

;; Serves a bump: sets the stepper phase to 0, asks for 92 half-track steps outward, sets DRVTRK to 1 and finishes the
;; job with A = 1.
BMP:
    LDA #$60
    STA DRVST
    LDA DSKCNT
    AND #$FF-$03
    STA DSKCNT
    LDA #256-92
    STA STEPS
    LDA #1
    STA DRVTRK
    JMP ERRR

;; Loads job JOBN: when it is pending, its type into JOB, its header pointer into HDRPNT and its buffer page into
;; BUFPNT+1. Job n's header is at HDRS + 2n and its buffer at BUFS + $100 x n. The jump table at $BF00 has an entry
;; for it; JSETJB is the 1571-mode copy.
;; In: JOBN = the job, 0 to 5
;; Out: A = its queue byte, negative = pending, Y = 0, BUFPNT = 0 in its low byte
;; SETJB1 does the same for job Y.
SETJB:
    LDY JOBN
SETJB1:
    LDA a:JOBS,Y
    PHA
    BPL SETJ10
    AND #$78
    STA JOB
    TYA
    ASL
    ADC #<HDRS
    STA HDRPNT
    TYA
    CLC
    ADC #>BUFS
    STA BUFPNT+1
SETJ10:
    LDY #0
    STY BUFPNT
    PLA
    RTS

;; Serves a job on the head's track that reads the disk: reads headers until one checks, notes the track in DRVTRK,
;; finishes a seek job (job type $30, which also takes the disk ID from the header), and checks the disk's ID for the
;; others, which go on to WSECT. A write comes back here after it is written, turned into a verify, so the sector is
;; checked when it comes round again. It never returns.
;; In: JOB = the job's type, CDRIVE = its drive, DSKID = the disk's ID
;; Errors: the job ends with 2 when 90 syncs bring no header, 3 when no sync comes in time, 9 for a header whose
;; checksum is wrong and 11 for another disk's ID. DONE finishes the job with 1, success, as VRFY and SECTSK do; BADID
;; finishes with 11 and CSERR with 9.
SEAK:
    LDX #90
    STX TMP
    LDX #0
    LDA #$52
    STA STAB
SEEK10:
    JSR SYNC
    BVC *
    CLV
    LDA DATA2
    CMP STAB
    BNE SEEK20
SEEK15:
    BVC *
    CLV
    LDA DATA2
    STA STAB+1,X
    INX
    CPX #7
    BNE SEEK15
    JSR CNVBIN
    LDY #4
    LDA #0
SEEK30:
    EOR a:HEADER,Y
    DEY
    BPL SEEK30
    CMP #0
    BNE CSERR
    LDX CDRIVE
    LDA HEADER+2
    STA DRVTRK,X
    LDA JOB
    CMP #$30
    BEQ ESEEK
    LDA CDRIVE
    ASL
    TAY
    LDA a:DSKID,Y
    CMP HEADER
    BNE BADID
    LDA a:DSKID+1,Y
    CMP HEADER+1
    BNE BADID
    JMP WSECT
SEEK20:
    DEC TMP
    BNE SEEK10
    LDA #2
    JSR ERRR
ESEEK:
    LDA HEADER
    STA DSKID
    LDA HEADER+1
    STA DSKID+1
DONE:
    LDA #1
    .byte SKIP2
BADID:
    LDA #11
    .byte SKIP2
CSERR:
    LDA #9
    JMP ERRR

;; Of the jobs for the drive on this track, picks the one whose sector comes soonest after the header just read (two
;; past it), and serves it through REED and the handlers it chains to. A read is taken when it is under RDMAX sectors
;; away; any other type only inside a window: 9 to 11 away in -03, WRTMIN to WRTMAX - 1 (4 to 7) in -05, which leaves
;; time to encode the buffer. With none in its window, the pass ends and a later pass tries again. It never returns.
;; In: HEADER = the header just read, TRACC = the track, SECTR = its sectors
WSECT:
    LDA #$7F
    STA CSECT
    LDA HEADER+3
    CLC
    ADC #2
    CMP SECTR
    BCC L460
    SBC SECTR
L460:
    STA NEXTS
    LDX #NUMJOB-1
    STX JOBN
    LDX #$FF
L480:
    JSR SETJB
    BPL L470
    STA WORK
    AND #1
    CMP CDRIVE
    BNE L470
    LDY #0
    LDA (HDRPNT),Y
    CMP TRACC
    BNE L470
    LDA JOB
    CMP #EXECD
    BEQ L465
    LDY #1
    SEC
    LDA (HDRPNT),Y
    SBC NEXTS
    BPL L465
    CLC
    ADC SECTR
L465:
    CMP CSECT
    BCS L470
    PHA
    LDA JOB
    BEQ TSTRDJ
    PLA
.if REVISION = 3
    CMP #9
    BCC L470
    CMP #12
.else
    CMP #WRTMIN
    BCC L470
    CMP #WRTMAX
.endif
    BCS L470
DOITT:
    STA CSECT
    LDA JOBN
    TAX
    ADC #>BUFS
    STA BUFPNT+1
    BNE L470
TSTRDJ:
    PLA
    CMP #RDMAX
    BCC DOITT
L470:
    DEC JOBN
    BPL L480
    TXA
    BPL L490
    JMP END
L490:
    STX JOBN
    JSR SETJB
    LDA JOB
    JMP REED

;; Decodes the header read into STAB (the first 8 GCR bytes) into HEADER: the ID, the track, the sector and the
;; checksum.
;; In: STAB = the header's GCR
;; Out: HEADER = the decoded header
CNVBIN:
    LDA BUFPNT
    PHA
    LDA BUFPNT+1
    PHA
    LDA #<STAB
    STA BUFPNT
    LDA #>STAB
    STA BUFPNT+1
    LDA #0
    STA GCRPNT
    JSR GET4GB
    LDA BTAB+3
    STA HEADER+2
    LDA BTAB+2
    STA HEADER+3
    LDA BTAB+1
    STA HEADER+4
    JSR GET4GB
    LDA BTAB
    STA HEADER+1
    LDA BTAB+1
    STA HEADER
    PLA
    STA BUFPNT+1
    PLA
    STA BUFPNT
    RTS

;; Serves a job if it is a read, else passes it on to WRIGHT: reads the sector's data block into the buffer, decodes
;; it and checks it. The block's GCR goes to the buffer and to the overflow buffer OVRBUF from byte 186; GCRBIN makes
;; the 256 bytes of it. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 4 when the block ID is not a data block's, 5 when the checksum is wrong, and with SRCH's
;; and SYNC's errors, 2 and 3.
REED:
    CMP #0
    BEQ READ01
    JMP WRIGHT
READ01:
    JSR DSTRT
READ11:
    BVC *
    CLV
    LDA DATA2
    STA (BUFPNT),Y
    INY
    BNE READ11
    LDY #255-TOPRD
READ20:
    BVC *
    CLV
    LDA DATA2
    STA OVRBUF,Y
    INY
    BNE READ20
    JSR GCRBIN
    LDA BID
    CMP DBID
    BEQ READ28
    LDA #4
    JMP ERRR
READ28:
    JSR CHKBLK
    CMP CHKSUM
    BEQ READ40
    LDA #5
    .byte SKIP2
READ40:
    LDA #1
    JMP ERRR

;; Finds the job's header and then the sync of its data block, ready for the block's first byte.
;; Out: Y = 0, overflow = clear
DSTRT:
    JSR SRCH
    JMP SYNC

;; Finds the job's header: builds the header it should be (the disk's ID, the job's track and sector and the
;; checksum), encodes it with CONHDR, and compares the 8 GCR bytes after each sync with it. Gives up after 90 syncs.
;; In: HDRPNT = the job's header, DRIVE = its drive, DSKID = the disks' IDs
;; Out: HEADER = the header, STAB = the header in GCR, Y = 8
;; Errors: the job ends with 2 when no header matches, and 3 when no sync comes in time. ERR ends the job with the
;; code in A, through ERRR.
SRCH:
    LDA DRIVE
    ASL
    TAX
    LDA DSKID,X
    STA HEADER
    LDA DSKID+1,X
    STA HEADER+1
    LDY #0
    LDA (HDRPNT),Y
    STA HEADER+2
    INY
    LDA (HDRPNT),Y
    STA HEADER+3
    LDA #0
    EOR HEADER
    EOR HEADER+1
    EOR HEADER+2
    EOR HEADER+3
    STA HEADER+4
    JSR CONHDR
    LDX #90
SRCH20:
    JSR SYNC
    LDY #0
SRCH25:
    BVC *
    CLV
    LDA DATA2
    CMP a:STAB,Y
    BNE SRCH30
    INY
    CPY #8
    BNE SRCH25
    RTS
SRCH30:
    DEX
    BNE SRCH20
    LDA #2
ERR:
    JMP ERRR

; Waits for a sync, for up to 20 ms by VIA 1's timer 1; the next byte-ready is then the first byte after it. The table
; at $BF00 has an entry for it; JSYNC is the 1571-mode copy.
; Out: Y = 0, overflow = clear
; Errors: the job ends with 3 when no sync comes in time.
SYNC:
    LDA #$80+80
    STA TIMER1
    LDA #3
SYNC10:
    BIT TIMER1
    BPL ERR
    BIT DSKCNT
    BMI SYNC10
    LDA DATA2
    CLV
    LDY #0
    RTS

;; Serves a job if it is a write, else passes it on to VRFY: takes the buffer's checksum, fails if the disk is
;; write-protected, encodes the buffer with BINGCR, finds the header, writes the data block (SYNC bytes, the overflow
;; buffer's 69 GCR bytes, then the buffer's), switches back to reading, decodes the buffer back with WTOBIN and turns
;; the job from a write into a verify, going back to SEAK. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 8 on a protected disk, and with SRCH's and SYNC's errors.
WRIGHT:
    CMP #$10
    BEQ WRT05
    JMP VRFY
WRT05:
    JSR CHKBLK
    STA CHKSUM
    LDA DSKCNT
    AND #$10
    BNE WRT10
    LDA #8
    JMP ERRR
WRT10:
    JSR BINGCR
    JSR SRCH
    LDX #GAP1-2
WRT20:
    BVC *
    CLV
    DEX
    BNE WRT20
    LDA #$FF
    STA DDRA2
    LDA PCR2
    AND #$FF-$E0
    ORA #$C0
    STA PCR2
    LDA #$FF
    LDX #NUMSYN
    STA DATA2
    CLV
WRTSNC:
    BVC *
    CLV
    DEX
    BNE WRTSNC
    LDY #256-TOPWRT
WRT30:
    LDA OVRBUF,Y
    BVC *
    CLV
    STA DATA2
    INY
    BNE WRT30
WRT40:
    LDA (BUFPNT),Y
    BVC *
    CLV
    STA DATA2
    INY
    BNE WRT40
    BVC *
    LDA PCR2
    ORA #$E0
    STA PCR2
    LDA #0
    STA DDRA2
    JSR WTOBIN
    LDY JOBN
    LDA a:JOBS,Y
    EOR #$30
    STA a:JOBS,Y
    JMP SEAK

;; Computes the checksum of the buffer at BUFPNT: the exclusive OR of its 256 bytes. Shared with the 1571-mode
;; routines, and in the jump table at $BF00.
;; In: BUFPNT = the buffer
;; Out: A = the checksum, Y = 0
CHKBLK:
    LDA #0
    TAY
CHKB10:
    EOR (BUFPNT),Y
    INY
    BNE CHKB10
    RTS

;; Decodes a buffer left as a write image by BINGCR back to its 256 bytes in place: the overflow buffer's 69 GCR bytes
;; and the buffer's, then moves and copies so that the bytes are in order. The checksum and padding are dropped and
;; nothing is checked.
;; In: BUFPNT+1 = the buffer's page
;; Out: BID = the block ID, GCRFLG = 0, BUFPNT = the buffer
WTOBIN:
    LDA #0
    STA SAVPNT
    STA BUFPNT
    STA NXTPNT
    LDA BUFPNT+1
    STA NXTBF
    LDA #>OVRBUF
    STA BUFPNT+1
    STA SAVPNT+1
    LDA #256-TOPWRT
    STA GCRPNT
    STA BYTCNT
    JSR GET4GB
    LDA BTAB
    STA BID
    LDY BYTCNT
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
    STY BYTCNT
WTOB14:
    JSR GET4GB
    LDY BYTCNT
    LDA BTAB
    STA (SAVPNT),Y
    INY
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    BEQ WTOB50
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
    STY BYTCNT
    BNE WTOB14
WTOB50:
    LDA BTAB+2
    STA (BUFPNT),Y
    INY
    LDA BTAB+3
    STA (BUFPNT),Y
    INY
    STY BYTCNT
WTOB53:
    JSR GET4GB
    LDY BYTCNT
    LDA BTAB
    STA (BUFPNT),Y
    INY
    LDA BTAB+1
    STA (BUFPNT),Y
    INY
    LDA BTAB+2
    STA (BUFPNT),Y
    INY
    LDA BTAB+3
    STA (BUFPNT),Y
    INY
    STY BYTCNT
    CPY #187
    BCC WTOB53
WTOB52:
    LDA #69
    STA SAVPNT
    LDA BUFPNT+1
    STA SAVPNT+1
    LDY #256-TOPWRT-1
WTOB55:
    LDA (BUFPNT),Y
    STA (SAVPNT),Y
    DEY
    BNE WTOB55
    LDA (BUFPNT),Y
    STA (SAVPNT),Y
    LDX #256-TOPWRT
WTOB57:
    LDA OVRBUF,X
    STA (BUFPNT),Y
    INY
    INX
    BNE WTOB57
    STX GCRFLG
    RTS

;; Serves a job if it is a verify, else passes it on to SECTSK: compares the sector's data block with the buffer
;; encoded, the overflow buffer's 69 GCR bytes and the first 253 of the buffer's. A write becomes a verify, so this is
;; how a write is checked. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 7 at a difference, and with SRCH's and SYNC's errors.
VRFY:
    CMP #$20
    BEQ VRF10
    JMP SECTSK
VRF10:
    JSR CHKBLK
    STA CHKSUM
    JSR BINGCR
    JSR DSTRT
    LDY #256-TOPWRT
VRF15:
    LDA OVRBUF,Y
    BVC *
    CLV
    EOR DATA2
    BNE VRF20
    INY
    BNE VRF15
VRF30:
    LDA (BUFPNT),Y
    BVC *
    CLV
    EOR DATA2
    BNE VRF20
    INY
    CPY #$FD
    BNE VRF30
    JMP DONE
VRF20:
    LDA #7
    JMP ERRR

;; Serves the job type left, a sector seek: finds the job's header and finishes with 1. It never returns.
SECTSK:
    JSR SRCH
    JMP DONE

;; Encodes the 4 bytes in BTAB as 5 GCR bytes at BUFPNT from index GCRPNT, each nibble as its code from BGTAB. When
;; the index passes the page's end after the fourth byte, the fifth goes to SAVPNT's page. Used by BINGCR, CONHDR and
;; FBTOG, so by the 1571-mode routines too.
;; In: BTAB = the 4 bytes, BUFPNT = the buffer, GCRPNT = the index of the first GCR byte, SAVPNT+1 = the page to go on
;; in
;; Out: GCRPNT = the index after the group
PUT4BG:
    LDA #0
    STA GTAB+1
    STA GTAB+4
    LDY GCRPNT
    LDA BTAB
    AND #$F0
    LSR
    LSR
    LSR
    LSR
    TAX
    LDA BGTAB,X
    ASL
    ASL
    ASL
    STA GTAB
    LDA BTAB
    AND #$0F
    TAX
    LDA BGTAB,X
    ROR
    ROR GTAB+1
    ROR
    ROR GTAB+1
    AND #$07
    ORA GTAB
    STA (BUFPNT),Y
    INY
    LDA BTAB+1
    AND #$F0
    LSR
    LSR
    LSR
    LSR
    TAX
    LDA BGTAB,X
    ASL
    ORA GTAB+1
    STA GTAB+1
    LDA BTAB+1
    AND #$0F
    TAX
    LDA BGTAB,X
    ROL
    ROL
    ROL
    ROL
    STA GTAB+2
    ROL
    AND #1
    ORA GTAB+1
    STA (BUFPNT),Y
    INY
    LDA BTAB+2
    AND #$F0
    LSR
    LSR
    LSR
    LSR
    TAX
    LDA BGTAB,X
    CLC
    ROR
    ORA GTAB+2
    STA (BUFPNT),Y
    INY
    ROR
    AND #$80
    STA GTAB+3
    LDA BTAB+2
    AND #$0F
    TAX
    LDA BGTAB,X
    ASL
    ASL
    AND #$7C
    ORA GTAB+3
    STA GTAB+3
    LDA BTAB+3
    AND #$F0
    LSR
    LSR
    LSR
    LSR
    TAX
    LDA BGTAB,X
    ROR
    ROR GTAB+4
    ROR
    ROR GTAB+4
    ROR
    ROR GTAB+4
    AND #$03
    ORA GTAB+3
    STA (BUFPNT),Y
    INY
    BNE BING35
    LDA SAVPNT+1
    STA BUFPNT+1
BING35:
    LDA BTAB+3
    AND #$0F
    TAX
    LDA BGTAB,X
    ORA GTAB+4
    STA (BUFPNT),Y
    INY
    STY GCRPNT
    RTS

;; The 16 five-bit GCR codes, by the nibble they stand for. No more than two 0 bits come together and no more than
;; eight 1 bits, so no code reads as a sync.
BGTAB:
    .byte $0A
    .byte $0B
    .byte $12
    .byte $13
    .byte $0E
    .byte $0F
    .byte $16
    .byte $17
    .byte $09
    .byte $19
    .byte $1A
    .byte $1B
    .byte $0D
    .byte $1D
    .byte $1E
    .byte $15

;; Encodes the buffer at BUFPNT as a data block's write image: the block ID (DBID), the 256 bytes, CHKSUM and two
;; padding 0s, as 325 GCR bytes, 69 in the overflow buffer OVRBUF from byte 187 and 256 in the buffer. It works in
;; place, and sets GCRFLG so that ERRR decodes the buffer again. Also called by the 1571-mode write routines.
;; In: BUFPNT+1 = the buffer's page, CHKSUM = the checksum
;; Out: GCRFLG = nonzero, BUFPNT = the buffer
BINGCR:
    LDA #0
    STA BUFPNT
    STA SAVPNT
    STA BYTCNT
    LDA #256-TOPWRT
    STA GCRPNT
    STA GCRFLG
    LDA BUFPNT+1
    STA SAVPNT+1
    LDA #>OVRBUF
    STA BUFPNT+1
    LDA DBID
    STA BTAB
    LDY BYTCNT
    LDA (SAVPNT),Y
    STA BTAB+1
    INY
    LDA (SAVPNT),Y
    STA BTAB+2
    INY
    LDA (SAVPNT),Y
    STA BTAB+3
    INY
BING07:
    STY BYTCNT
    JSR PUT4BG
    LDY BYTCNT
    LDA (SAVPNT),Y
    STA BTAB
    INY
    BEQ BING20
    LDA (SAVPNT),Y
    STA BTAB+1
    INY
    LDA (SAVPNT),Y
    STA BTAB+2
    INY
    LDA (SAVPNT),Y
    STA BTAB+3
    INY
    BNE BING07
BING20:
    LDA CHKSUM
    STA BTAB+1
    LDA #0
    STA BTAB+2
    STA BTAB+3
    JMP PUT4BG

;; Decodes 5 GCR bytes in the buffer at BUFPNT from GCRPNT into the 4 bytes in BTAB, by splitting the 40 bits into
;; eight 5-bit codes in GTAB and looking them up in GCRHI and GCRLO. A code that is not GCR gives $FF, ORed in, and is
;; not reported. When the index passes the page's end (after the first byte or the fourth) it goes on in NXTBF from
;; NXTPNT. In the jump table at $BF00; JGET4GB is the 1571-mode copy.
;; In: BUFPNT = the buffer, GCRPNT = the index of the first GCR byte, NXTBF and NXTPNT = where to go on
;; Out: BTAB = the 4 bytes, GCRPNT = the index after the group
GET4GB:
    LDY GCRPNT
    LDA (BUFPNT),Y
    AND #MASK1
    LSR
    LSR
    LSR
    STA GTAB
    LDA (BUFPNT),Y
    AND #MASK2
    ASL
    ASL
    STA GTAB+1
    INY
    BNE XX05
    LDA NXTBF
    STA BUFPNT+1
    LDY NXTPNT
XX05:
    LDA (BUFPNT),Y
    AND #MASK2X
    ROL
    ROL
    ROL
    ORA GTAB+1
    STA GTAB+1
    LDA (BUFPNT),Y
    AND #MASK3
    LSR
    STA GTAB+2
    LDA (BUFPNT),Y
    AND #MASK4
    ASL
    ASL
    ASL
    ASL
    STA GTAB+3
    INY
    LDA (BUFPNT),Y
    AND #MASK4X
    LSR
    LSR
    LSR
    LSR
    ORA GTAB+3
    STA GTAB+3
    LDA (BUFPNT),Y
    AND #MASK5
    ASL
    STA GTAB+4
    INY
    LDA (BUFPNT),Y
    AND #MASK5X
    CLC
    ROL
    ROL
    AND #1
    ORA GTAB+4
    STA GTAB+4
    LDA (BUFPNT),Y
    AND #MASK6
    LSR
    LSR
    STA GTAB+5
    LDA (BUFPNT),Y
    AND #MASK7
    ASL
    ASL
    ASL
    STA GTAB+6
    INY
    BNE XX06
    LDA NXTBF
    STA BUFPNT+1
    LDY NXTPNT
XX06:
    LDA (BUFPNT),Y
    AND #MASK7X
    ROL
    ROL
    ROL
    ROL
    ORA GTAB+6
    STA GTAB+6
    LDA (BUFPNT),Y
    AND #MASK8
    STA GTAB+7
    INY
    STY GCRPNT
    LDX GTAB
    LDA GCRHI,X
    LDX GTAB+1
    ORA GCRLO,X
    STA BTAB
    LDX GTAB+2
    LDA GCRHI,X
    LDX GTAB+3
    ORA GCRLO,X
    STA BTAB+1
    LDX GTAB+4
    LDA GCRHI,X
    LDX GTAB+5
    ORA GCRLO,X
    STA BTAB+2
    LDX GTAB+6
    LDA GCRHI,X
    LDX GTAB+7
    ORA GCRLO,X
    STA BTAB+3
    RTS

;; For each 5-bit code, the nibble it stands for in a byte's high half; $FF for the 16 codes that are not GCR.
GCRHI:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $80
    .byte $00
    .byte $10
    .byte $FF
    .byte $C0
    .byte $40
    .byte $50
    .byte $FF
    .byte $FF
    .byte $20
    .byte $30
    .byte $FF
    .byte $F0
    .byte $60
    .byte $70
    .byte $FF
    .byte $90
    .byte $A0
    .byte $B0
    .byte $FF
    .byte $D0
    .byte $E0
    .byte $FF

;; For each 5-bit code, the nibble it stands for in a byte's low half; $FF for the codes that are not GCR.
GCRLO:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte 8
    .byte $00
    .byte 1
    .byte $FF
    .byte $C
    .byte 4
    .byte 5
    .byte $FF
    .byte $FF
    .byte 2
    .byte 3
    .byte $FF
    .byte $F
    .byte 6
    .byte 7
    .byte $FF
    .byte 9
    .byte $A
    .byte $B
    .byte $FF
    .byte $D
    .byte $E
    .byte $FF

;; Decodes a data block's read image into the buffer: the buffer's 256 GCR bytes and the overflow buffer's from byte
;; 186, back to the block ID, the 256 bytes and the checksum. It works in place and stops at the checksum. Nothing
;; checks the codes; REED checks the block ID and checksum. In the jump table at $BF00; JGCRBIN is the 1571-mode copy.
;; In: BUFPNT+1 = the buffer's page
;; Out: BID = the block ID, CHKSUM = the checksum read, BUFPNT+1 = the buffer's page
GCRBIN:
    LDA #0
    STA GCRPNT
    STA SAVPNT
    STA BYTCNT
    LDA #>OVRBUF
    STA NXTBF
    LDA #255-TOPRD
    STA NXTPNT
    LDA BUFPNT+1
    STA SAVPNT+1
    JSR GET4GB
    LDA BTAB
    STA BID
    LDY BYTCNT
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
GCRB10:
    STY BYTCNT
    JSR GET4GB
    LDY BYTCNT
    LDA BTAB
    STA (SAVPNT),Y
    INY
    BEQ GCRB20
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
    BNE GCRB10
GCRB20:
    LDA BTAB+1
    STA CHKSUM
    LDA SAVPNT+1
    STA BUFPNT+1
    RTS

;; Encodes HEADER as a header's GCR in STAB, for SRCH to compare: the block ID (HBID), the checksum, the sector, the
;; track, the ID's two bytes and two 0s, 8 bytes as 10. Also called by the 1571-mode routines.
;; In: HEADER = the ID, track, sector and checksum
;; Out: STAB = the header in GCR
CONHDR:
    LDA BUFPNT+1
    STA SAVPNT+1
    LDA #>STAB
    STA BUFPNT+1
    LDA #<STAB
    STA GCRPNT
    LDA HBID
    STA BTAB
    LDA HEADER+4
    STA BTAB+1
    LDA HEADER+3
    STA BTAB+2
    LDA HEADER+2
    STA BTAB+3
    JSR PUT4BG
    LDA HEADER+1
    STA BTAB
    LDA HEADER
    STA BTAB+1
    LDA #0
    STA BTAB+2
    STA BTAB+3
    JSR PUT4BG
    LDA SAVPNT+1
    STA BUFPNT+1
    RTS

;; Ends job JOBN with the code in A, then scans the queue again; it never returns. The code replaces the job's queue
;; byte: 1 for success, 2 to 11 and $0F for errors. A buffer left in GCR (GCRFLG) is decoded back first. Then TRNOFF
;; starts the motor's timeout and the stack goes back to SAVSP, which drops whatever the job's handler had pushed,
;; before TOP. The 1571-mode twin is JERRR.
;; In: A = the result code, JOBN = the job, BUFPNT = its buffer
ERRR:
    LDY JOBN
    STA a:JOBS,Y
    LDA GCRFLG
    BEQ ERRR10
    JSR WTOBIN
ERRR10:
    JSR TRNOFF
    LDX SAVSP
    TXS
    JMP TOP

;; Turns the motor on: DRVST = on and spinning up, the motor bit set in DSKCNT, and ACLTIM = 50 interrupts before jobs
;; are served. Also used by JTOP and by the MFM code (STMTR).
;; Keeps: X, Y
TURNON:
    LDA #$A0
    STA DRVST
    LDA DSKCNT
    ORA #$04
    STA DSKCNT
    LDA #50
    STA ACLTIM
    RTS

;; Starts the motor's timeout: sets DRVST's timing-out bit and, through the patch PTCH20, ACLTIM = 255 and ACLTIM2 =
;; 6, so that the motor stops after 6 rounds of 255 interrupts unless a job comes first. The ROM's word at $FFE8
;; points here. Also used by JERRR and the MFM code. The two NOPs after the patch jump are left from the 1541's code.
;; Out: X = CDRIVE
TRNOFF:
    LDX CDRIVE
    LDA DRVST
    ORA #$10
    STA DRVST
    JMP PTCH20
    NOP
    NOP

; Ends each pass of the 1541-mode controller and returns from it. It restarts the timer (from T1HL2), then the 1571
; patch PTCH21 notes a change of the write-protect sense: it sets MTRCNT to 255, turns the motor on with MOTON and
; flags the disk change (WPSW; -05 also SWAPFG, through PTCH72); otherwise it counts MTRCNT down and, at 0 with the
; drive idle, turns the motor off with MOTOFF. After that comes the 1541's code: a half-track step the DOS asks for in
; PHASE, the count down of the spin-up or timeout (the timeout now also counts ACLTIM2, and calls MOTOFF), and the
; stepper state in NXTST. Last it turns byte-ready off. The 1571-mode twin is JEND.
END:
    LDA T1HL2
    STA T1HC2
    LDA DSKCNT
    AND #$10
    CMP LWPT
    STA LWPT
    JMP PTCH21
    NOP
    NOP
    NOP

;; Return point of the PTCH21 patch in END: the 1541's code, which looks at PHASE, the step the DOS asked for.
RTCH21:
END002:
    LDA PHASE
    BEQ END40
    CMP #2
    BNE END003
    LDA #0
    STA PHASE
    BEQ END40
END003:
    STA STEPS
    LDA #2
    STA PHASE
    JMP DOSTEP
END40:
    LDX CDRIVE
    BMI END33X
    LDA DRVST
    TAY
    CMP #$20
    BNE END10
END33X:
    JMP END33
END10:
    DEC ACLTIM
    BNE END30
    TYA
    BPL END20
    AND #$7F
    STA DRVST
END20:
    AND #$10
    BEQ END30
    DEC ACLTIM2
    BNE END30
    NOP
    JSR MOTOFF
    LDA #$FF
    STA CDRIVE
    LDA #0
    STA DRVST
    BEQ END33X
END30:
    TYA
    AND #$40
    BNE END30X
    JMP END33
END30X:
    JMP (NXTST)

;; The stepper's state at rest, which starts a move. A move shorter than MINSTP (200, so every move the ROM makes)
;; takes a step each pass (SHORT); a longer one would be accelerated (SSACL).
INACT:
    LDA STEPS
    BPL INAC10
    EOR #$FF
    CLC
    ADC #1
INAC10:
    CMP MINSTP
    BCS INAC20
    LDA #<SHORT
    STA NXTST
    LDA #>SHORT
    STA NXTST+1
    BNE DOSTEP
INAC20:
    SBC AS
    SBC AS
    STA RSTEPS
    LDA AS
    STA ACLSTP
    LDA #<SSACL
    STA NXTST
    LDA #>SSACL
    STA NXTST+1

;; One half-track step toward STEPS' sign: the phase up, inward, for a positive count (STPIN); a negative count goes
;; through STPOUT.
DOSTEP:
    LDA STEPS
    BPL STPIN

; Takes a step outward through the 1571 patch PATCH9, which samples the track 0 photo sensor (VIA 1 port A) 100 times;
; if the sensor shows track 0, the stepper phase bits in DSKCNT are 0 and ADRSED is clear, the move is cancelled
; (STEPS = 0, end of pass through END33); otherwise STEPS is counted and the step goes ahead (PPPPPP into STP). The
; three NOPs are the 1541's code. The 1541 simply counted the step.
STPOUT:
    JMP PATCH9
    NOP
    NOP
    NOP

;; Takes an outward step: puts the phase in X into DSKCNT (STP). The patch PATCH9 jumps here.
PPPPPP:
    JMP STP

;; A step each pass until STEPS is 0, then the settle: 5 passes (ACLSTP) before the stepper is free.
SHORT:
    LDA STEPS
    BNE DOSTEP
    LDA #<SETLE
    STA NXTST
    LDA #>SETLE
    STA NXTST+1
    LDA #5
    STA ACLSTP
    JMP END33

;; Counts the settle down, then clears DRVST's stepping bit and goes back to INACT.
SETLE:
    DEC ACLSTP
    BNE END33
    LDA DRVST
    AND #$FF-$40
    STA DRVST
    LDA #<INACT
    STA NXTST
    LDA #>INACT
    STA NXTST+1
    JMP END33

;; One step inward: counts STEPS down and moves the phase up.
STPIN:
    DEC STEPS
    LDX DSKCNT
    INX

;; Puts X's low two bits in DSKCNT's stepper phase bits and ends the pass.
;; In: X = the new phase
STP:
    TXA
    AND #3
    STA TMP
    LDA DSKCNT
    AND #$FF-$03
    ORA TMP
    STA DSKCNT
    JMP END33

;; Accelerating: shortens the wait for the next interrupt by AF x 256 cycles and steps, AS times; then SSRUN. Never
;; reached with the ROM's MINSTP.
SSACL:
    SEC
    LDA T1HL2
    SBC AF
    STA T1HC2
    DEC ACLSTP
    BNE SSA10
    LDA AS
    STA ACLSTP
    LDA #<SSRUN
    STA NXTST
    LDA #>SSRUN
    STA NXTST+1
SSA10:
    JMP DOSTEP

;; Steps once a pass, RSTEPS times; then SSDEC.
SSRUN:
    DEC RSTEPS
    BNE SSA10
    LDA #<SSDEC
    STA NXTST
    LDA #>SSDEC
    STA NXTST+1
    BNE SSA10

;; Decelerating: lengthens the wait by AF x 256 cycles and steps, AS times; then the settle.
SSDEC:
    LDA T1HL2
    CLC
    ADC AF
    STA T1HC2
    DEC ACLSTP
    BNE SSA10
    LDA #<SETLE
    STA NXTST
    LDA #>SETLE
    STA NXTST+1
    LDA #5
    STA ACLSTP

;; Turns byte-ready off (CA2 low) and returns from the pass.
END33:
    LDA PCR2
    AND #$FF-$02
    STA PCR2
    RTS

; Marks the start of the format code; no instruction of its own, FORMT follows at the same address.
CODE:

;; The 1541-mode format, run as an execute job on buffer 3 (FORMAT in the command code puts a JMP to it at BUFS +
;; $300). The 1571 reaches it only in 1541 mode: the patch PTCH28 sends FORMAT to JFORMT otherwise. It runs a track a
;; time, on each pass where the job's track is the head's track. The first time (FTNUM negative) it bumps to track 1,
;; allows 10 errors (CNT) and starts the measuring at 4000 bytes (NUM). After that it sends the head to FTNUM, then
;; fails with 8 on a write-protected disk, erases and measures the track by writing equal lengths of sync and $55
;; timed with VIA 1's timer 1 (adjusting NUM until they match), then counts the track's length into TRAL. It falls
;; into DS08.
;; In: JOBN = 3, HDRPNT = the job's header, DRIVE = the drive
;; Errors: through FMTERR, 8 on a protected disk, TOLONG when a segment does not end, TOMANY when the count overflows.
FORMT:
    LDA FTNUM
    BPL L213
    LDX DRIVE
    LDA #$60
    STA DRVST,X
    LDA #1
    STA DRVTRK,X
    STA FTNUM
    LDA #256-92
    STA STEPS
    LDA DSKCNT
    AND #$FF-$03
    STA DSKCNT
    LDA #10
    STA CNT
    LDA #<4000
    STA NUM
    LDA #>4000
    STA NUM+1
    JMP END
L213:
    LDY #0
    CMP (HDRPNT),Y
    BEQ L214
    STA (HDRPNT),Y
    JMP END
L214:
    LDA DSKCNT
    AND #$10
    BNE TOPP
    LDA #8
    JMP FMTERR

;; Erases the track with sync, then writes the two measuring halves ($FF bytes and $55 bytes, NUM bytes each) and
;; times them against each other to adjust NUM, repeating until they differ by under 4.
TOPP:
    JSR SYNCLR
    JSR WRTNUM
    LDA #$55
    STA DATA2
    JSR WRTNUM
    JSR KILL
    JSR SYNC
    LDA #$40
    ORA ACR1
    STA ACR1
    LDA #100-2
    STA T1LL1
    LDA #0
    STA T1HL1
    STA T1HC1
    LDY #0
    LDX #0
FWAIT:
    BIT DSKCNT
    BMI FWAIT
FWAIT2:
    BIT DSKCNT
    BPL FWAIT2
F000:
    LDA T1LC1
F001:
    BIT DSKCNT
    BPL F005
    LDA IFR1
    ASL
    BPL F001
    INX
    BNE F000
    INY
    BNE F000
    LDA #TOLONG
    JMP FMTERR
F005:
    STX T2
    STY T2+1
    LDX #0
    LDY #0
F006:
    LDA T1LC1
F007:
    BIT DSKCNT
    BMI F009
    LDA IFR1
    ASL
    BPL F007
    INX
    BNE F006
    INY
    BNE F006
    LDA #TOLONG
    JMP FMTERR
F009:
    SEC
    TXA
    SBC T2
    TAX
    STA T1
    TYA
    SBC T2+1
    TAY
    STA T1+1
    BPL F013
    EOR #$FF
    TAY
    TXA
    EOR #$FF
    TAX
    INX
    BNE F013
    INY
F013:
    TYA
    BNE F014
    CPX #4
    BCC COUNT
F014:
    ASL T1
    ROL T1+1
    CLC
    LDA T1
    ADC NUM
    STA NUM
    LDA T1+1
    ADC NUM+1
    STA NUM+1
    JMP TOPP

; Counts how many byte-ready ticks the $55 half takes, into TRAL, which is the track's length in bytes.
COUNT:
    LDX #0
    LDY #0
    CLV
CNT10:
    LDA DSKCNT
    BPL CNT20
    BVC CNT10
    CLV
    INX
    BNE CNT10
    INY
    BNE CNT10
    LDA #TOMANY
    JMP FMTERR
CNT20:
    TXA
    ASL
    STA TRAL+1
    TYA
    ROL
    STA TRAL
    LDA #$FF-$40
    AND ACR1
    STA ACR1

;; Writes the track measured: sizes the gap after each sector (about the track's length less the sectors, each counted
;; as 256 + $66 bytes plus syncs and header, shared out, at least GAP2), builds every sector's header in buffer 0
;; (BUFF0), 8 bytes each, and one data block in buffer 2 (BUFF2), both encoded, the headers' GCR gathered at buffer
;; 0's start, 10 bytes each. The track is written as $55 for more than a turn, then straight on, each sector: a sync,
;; the header, the header's gap, a sync, the data block and the gap. It falls into the verify at COMP.
;; In: TRAL = the track's length, SECTR = its sectors, FTNUM = the track, DSKID = the ID
;; Errors: through FMTERR, TOBIG when the sectors do not fit, TOSMAL when the gap is under GAP2.
DS08:
    LDA #$66
    STA DTRCK
    LDX SECTR
    LDY #0
    TYA
DS10:
    CLC
    ADC DTRCK
    BCC DS14
    INY
DS14:
    INY
    DEX
    BNE DS10
    EOR #$FF
    SEC
    ADC #0
    CLC
    ADC TRAL+1
    BCS DS15
    DEC TRAL
DS15:
    TAX
    TYA
    EOR #$FF
    SEC
    ADC #0
    CLC
    ADC TRAL
    BPL DS17
    LDA #TOBIG
    JMP FMTERR
DS17:
    TAY
    TXA
    LDX #0
DS20:
    SEC
    SBC SECTR
    BCS DS22
    DEY
    BMI DS30
DS22:
    INX
    BNE DS20
DS30:
    STX DTRCK
    CPX #GAP2
    BCS DS32
    LDA #TOSMAL
    JMP FMTERR
DS32:
    CLC
    ADC SECTR
    STA REMDR
    LDA #0
    STA SECT
    LDY #0
    LDX DRIVE
MAK10:
    LDA HBID
    STA BUFF0,Y
    INY
    INY
    LDA SECT
    STA BUFF0,Y
    INY
    LDA FTNUM
    STA BUFF0,Y
    INY
    LDA DSKID+1,X
    STA BUFF0,Y
    INY
    LDA DSKID,X
    STA BUFF0,Y
    INY
    LDA #$0F
    STA BUFF0,Y
    INY
    STA BUFF0,Y
    INY
    LDA #0
    EOR BUFF0-6,Y
    EOR BUFF0-5,Y
    EOR BUFF0-4,Y
    EOR BUFF0-3,Y
    STA BUFF0-7,Y
    INC SECT
    LDA SECT
    CMP SECTR
    BCC MAK10
    TYA
    PHA
    INX
    TXA
CRTDAT:
    STA BUFF2,X
    INX
    BNE CRTDAT
    LDA #>BUFF0
    STA BUFPNT+1
    JSR FBTOG
    PLA
    TAY
    DEY
    JSR MOVUP
    JSR MOVOVR
    LDA #>BUFF2
    STA BUFPNT+1
    JSR CHKBLK
    STA CHKSUM
    JSR BINGCR
    LDA #0
    STA HDRPNT
    JSR CLEAR
WRTSYN:
    LDA #$FF
    STA DATA2
    LDX #NUMSYN
WRTS10:
    BVC *
    CLV
    DEX
    BNE WRTS10
    LDX #10
    LDY HDRPNT
WRTS20:
    BVC *
    CLV
    LDA BUFF0,Y
    STA DATA2
    INY
    DEX
    BNE WRTS20
    LDX #GAP1-2
WRTS30:
    BVC *
    CLV
    LDA #$55
    STA DATA2
    DEX
    BNE WRTS30
    LDA #$FF
    LDX #NUMSYN
DBSYNC:
    BVC *
    CLV
    STA DATA2
    DEX
    BNE DBSYNC
    LDX #256-TOPWRT
WRTS40:
    BVC *
    CLV
    LDA OVRBUF,X
    STA DATA2
    INX
    BNE WRTS40
    LDY #0
WRTS50:
    BVC *
    CLV
    LDA (BUFPNT),Y
    STA DATA2
    INY
    BNE WRTS50
    LDA #$55
    LDX DTRCK
WGP2:
    BVC *
    CLV
    STA DATA2
    DEX
    BNE WGP2
    LDA HDRPNT
    CLC
    ADC #10
    STA HDRPNT
    DEC SECT
    BNE WRTSYN
    BVC *
    CLV
    BVC *
    CLV
    JSR KILL
    LDA #200
    STA TRYS

;; Reads the track just written and compares every sector with what was written (header 10 GCR bytes, data block
;; through the overflow bytes and the first 252 bytes of BUFF2), then sends the head to the next track for the next
;; pass or ends the format after track 35 (FMTEND, finishing the job with 1). 200 tries (TRYS), one for each sync that
;; does not match, also cover the wait for sector 0; at a mismatch it starts again from sector 0. Errors: through
;; FMTERR, NOTFND after 200 mismatches.
COMP:
    LDA #0
    STA BUFPNT
    LDA #>BUFF0
    STA BUFPNT+1
    LDA SECTR
    STA SECT
CMPR10:
    JSR SYNC
    LDX #10
    LDY #0
CMPR15:
    BVC *
    CLV
    LDA DATA2
    CMP (BUFPNT),Y
    BNE CMPR20
    INY
    DEX
    BNE CMPR15
    CLC
    LDA BUFPNT
    ADC #10
    STA BUFPNT
    JMP TSTDAT
CMPR20:
    DEC TRYS
    BNE COMP
    LDA #NOTFND
    JMP FMTERR
TSTDAT:
    JSR SYNC
    LDY #256-TOPWRT
TST05:
    BVC *
    CLV
    LDA DATA2
    CMP OVRBUF,Y
    BNE CMPR20
    INY
    BNE TST05
    LDX #255-3
TST10:
    BVC *
    CLV
    LDA DATA2
    CMP BUFF2,Y
    BNE CMPR20
    INY
    DEX
    BNE TST10
    DEC SECT
    BNE CMPR10
    INC FTNUM
    LDA FTNUM
    CMP #36
    BCS FMTEND
    JMP END
FMTEND:
    LDA #$FF
    STA FTNUM
    LDA #$0
    STA GCRFLG
    LDA #1
    JMP ERRR

;; Switches the head to writing and writes $FF sync for 10240 bytes, more than a turn of the disk, leaving it writing.
;; Out: DATA2 = $FF, still being written
SYNCLR:
    LDA PCR2
    AND #$FF-$E0
    ORA #$C0
    STA PCR2
    LDA #$FF
    STA DDRA2
    STA DATA2
    LDX #$28
    LDY #0
SYC10:
    BVC *
    CLV
    DEY
    BNE SYC10
    DEX
    BNE SYC10
    RTS

;; Writes NUM more bytes of what the head is writing (256 more when its low byte is 0).
;; In: NUM = the count, DATA2 = the byte
WRTNUM:
    LDX NUM
    LDY NUM+1
WRTN10:
    BVC *
    CLV
    DEX
    BNE WRTN10
    DEY
    BPL WRTN10
    RTS

;; A format error, code A: while errors are left in CNT (10 for the whole format) ends the pass and the next pass
;; tries the track again; at the last, ends the format and finishes the job with A. It never returns.
;; In: A = the code
FMTERR:
    DEC CNT
    BEQ FMTE10
    JMP END
FMTE10:
    LDY #$FF
    STY FTNUM
    INY
    STY GCRFLG
    JMP ERRR

;; Moves buffer 0's bytes 0 to Y up 69 bytes, from the top down, to make room for the overflow buffer's.
;; In: Y = the last byte to move
;; Keeps: X
MOVUP:
    LDA BUFF0,Y
    STA BUFF0+69,Y
    DEY
    BNE MOVUP
    LDA BUFF0
    STA BUFF0+69
    RTS

;; Copies the overflow buffer's 69 GCR bytes, from its byte 187, to the start of the buffer at BUFPNT.
;; In: BUFPNT = the buffer
;; Keeps: X
MOVOVR:
    LDY #68
MOVO10:
    LDA OVRBUF+256-TOPWRT,Y
    STA (BUFPNT),Y
    DEY
    BPL MOVO10
    RTS

; Switches the head back to reading (CB2 high) and VIA 2's port A to input. Also used by the 1571-mode code and in the
; table at $BF00.
; Keeps: X, Y
KILL:
    LDA PCR2
    ORA #$E0
    STA PCR2
    LDA #$00
    STA DDRA2
    RTS

; Switches the head to writing and writes $55 for 10240 bytes, more than a turn, leaving it writing $55. The 1571 mode
; has JCLEAR.
; Out: DATA2 = $55, still being written
CLEAR:
    LDA PCR2
    AND #$FF-$E0
    ORA #$C0
    STA PCR2
    LDA #$FF
    STA DDRA2
    LDA #$55
    STA DATA2
    LDX #$28
    LDY #0
CLER10:
    BVC *
    CLV
    DEY
    BNE CLER10
    DEX
    BNE CLER10
    RTS

;; Encodes the format's headers, all 256 bytes of the buffer at BUFPNT with no block ID, as 320 GCR bytes: 69 in the
;; overflow buffer from byte 187 and the rest in the buffer from its start. Also called by the 1571-mode format.
;; In: BUFPNT+1 = the buffer's page
;; Out: BUFPNT = the buffer
FBTOG:
    LDA #0
    STA BUFPNT
    STA SAVPNT
    STA BYTCNT
    LDA #256-TOPWRT
    STA GCRPNT
    LDA BUFPNT+1
    STA SAVPNT+1
    LDA #>OVRBUF
    STA BUFPNT+1
FBG10:
    LDY BYTCNT
    LDA (SAVPNT),Y
    STA BTAB
    INY
    LDA (SAVPNT),Y
    STA BTAB+1
    INY
    LDA (SAVPNT),Y
    STA BTAB+2
    INY
    LDA (SAVPNT),Y
    STA BTAB+3
    INY
    BEQ FBG15
    STY BYTCNT
    JSR PUT4BG
    JMP FBG10
FBG15:
    JMP PUT4BG

;; The ROM's IRQ vector at $FFFE points here. In the 1541 this was the interrupt handler; in the 1571 its first
;; instruction is a JMP through IRQJMP, which holds IRQ (1541 mode) or JIRQ (1571 mode), and the rest (it tests ATN on
;; VIA 1 and calls ATNIRQ, tests VIA 2's timer 1 and calls LCC, then restores the registers and returns) is left over
;; and never runs. The first 3 bytes replaced the 1541's pushes of A and X, which IRQ and JIRQ do now.
SYSIRQ:
    JMP (IRQJMP)
    TYA
    PHA
    LDA IFR1
    AND #2
    BEQ SYSIRQ_AFTER_ATN
    JSR ATNIRQ
SYSIRQ_AFTER_ATN:
    LDA IFR2
    ASL
    BPL SYSIRQ_AFTER_TIMER
    JSR LCC
SYSIRQ_AFTER_TIMER:
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
