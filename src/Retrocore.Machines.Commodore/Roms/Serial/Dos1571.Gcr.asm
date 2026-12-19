; COMMODORE 1571 DOS 3.0: THE GCR CONTROLLER ($92BA-$A40C)

; The 1571's own GCR controller: the job loop, seeks on both sides, reading, writing, verifying, the format and the
; interrupt handlers, and the GCR tables.

;; One pass of the 1571-mode GCR controller, the rewrite of the 1541's LCC that JIRQ calls on VIA 2's timer interrupt
;; (every 8 ms at 2 MHz) and on a BRK from STBCTL. It saves the stack pointer for JERRR, clears the timer's interrupt
;; and sets VIA 2's CA2 high to enable byte-ready, then falls into JTOP.
;; In: JOBS = the job queue, HDRS = the jobs' tracks and sectors
;; Out: JOBS = the result codes of the jobs served
JLCC:
    TSX
    STX SAVSP
    BIT T1LC2
    LDA PCR2
    ORA #$0E
    STA PCR2

;; Scans the queue from job 5 down and serves the first pending job (bit 7 set); JERRR comes back here after each job,
;; so one pass can serve several. A fast-read job (FREAD, $88, from the burst and fast-load code for the next sector
;; on the same track) goes straight to JREAD01, a jump job to EXDO, a job for drive 1 fails with 15. With the motor
;; off, it turns it on; while the motor spins up or the head steps, the pass ends. Otherwise a job on the head's track
;; is served by its type (bump, execute, format or JSEAK); with none there, the head is sent toward the track of the
;; lowest-numbered pending job. On entry: tracks 36 to 70 are side 1's tracks 1 to 35; when the head and the job are
;; on different sides, DRVTRK is moved by 35 before the distance is taken, and on the job's track SET_SIDE selects the
;; side and the zone's density and SECTR come from the physical track. -03 took the density from WORKTBL, which ends
;; at track 35, so a physical track above 35 (logical 71 and up) read its density from NUM_SEC's bytes; -05 reads
;; WORKTABLE in the patch area, which has six more entries. Both take SECTR from NUM_SEC, which has no entries past
;; 35. The fast-read and jump paths do not load the job (no JSETJB): they use the JOBN, HDRPNT and BUFPNT left from
;; the job served before, which looks deliberate for FREAD (the same slot is reused) but makes a jump job run buffer
;; JOBN rather than its own.
;; In: JOBS = the jobs, CDRIVE = the active drive, DRVST = the drive's state, DRVTRK = the head's track
JTOP:
    LDY #NUMJOB-1
JTOP_FIND_JOB:
    LDA a:JOBS,Y
    BMI JTOP_JOB_FOUND
    DEY
    BPL JTOP_FIND_JOB
    JMP JEND
JTOP_JOB_FOUND:
    CMP #FREAD
    BNE JTOP_NOT_FAST_READ
    JMP JREAD01
JTOP_NOT_FAST_READ:
    CMP #JUMPC
    BNE JTOP_CHECK_DRIVE
    JMP EXDO
JTOP_CHECK_DRIVE:
    AND #DRVMSK
    BEQ JTOP_DRIVE_ZERO
    STY JOBN
    LDA #15
    JMP JERRR
JTOP_DRIVE_ZERO:
    TAX
    CMP CDRIVE
    BEQ JTOP_CHECK_READY
    STA CDRIVE
    JSR TURNON
    JMP JEND
JTOP_CHECK_READY:
    LDA DRVST
    BMI JTOP_NOT_READY
    ASL
    BPL JTOP_SCAN_TRACKS
JTOP_NOT_READY:
    JMP JEND
JTOP_SCAN_TRACKS:
    LDA #$20
    STA DRVST
    LDY #NUMJOB-1
    STY JOBN
JTOP_NEXT_JOB:
    JSR JSETJB
    BMI JTOP_PENDING_JOB
JTOP_SKIP_JOB:
    DEC JOBN
    BPL JTOP_NEXT_JOB
    LDY NXTJOB
    JSR JSETJB1
    LDA NXTRK
    STA STEPS
    ASL STEPS
    LDA #$60
    STA DRVST
    LDA (HDRPNT),Y
    STA DRVTRK
    JMP JEND
JTOP_PENDING_JOB:
    AND #DRVMSK
    CMP CDRIVE
    BNE JTOP_SKIP_JOB
    LDA DRVTRK
    BEQ JTOP_ON_TRACK
    LDA DRVTRK
    CMP #36
    PHP
    LDA (HDRPNT),Y
    CMP #36
    ROR
    PLP
    AND #$80
    BCC JTOP_ON_SIDE_0
    BMI JTOP_DISTANCE
    LDA DRVTRK
    SBC #35
    STA DRVTRK
    JMP JTOP_DISTANCE
JTOP_ON_SIDE_0:
    BPL JTOP_DISTANCE
    LDA DRVTRK
    ADC #35
    STA DRVTRK
JTOP_DISTANCE:
    SEC
    LDA (HDRPNT),Y
    SBC DRVTRK
    BEQ JTOP_ON_TRACK
    STA NXTRK
    LDA JOBN
    STA NXTJOB
    JMP JTOP_SKIP_JOB
JTOP_ON_TRACK:
    LDX #4
    LDA (HDRPNT),Y
    STA TRACC
    CMP #36
    TAY
    JSR SET_SIDE
    TYA
    BCC JTOP_SET_ZONE
    SBC #35
JTOP_SET_ZONE:
    TAX
.if REVISION = 3
    LDA WORKTBL-1,X
.else
    LDA WORKTABLE-1,X
.endif
    STA SECTR
    LDA DSKCNT
    AND #$9F
    ORA SECTR
    STA DSKCNT
    LDA NUM_SEC-1,X
    STA SECTR
    LDA JOB
    CMP #BUMP-$80
    BEQ JBMP
    CMP #EXECD
    BEQ EXDO
    CMP #FRMT-$80
    BEQ JFMT
    JMP JSEAK

;; Sends a format job on to JFORMT.
JFMT:
    JMP JFORMT

;; Runs an execute or jump job: jumps to the start of buffer JOBN.
;; In: JOBN = the job
EXDO:
    LDA JOBN
    CLC
    ADC #>BUFS
    STA BUFPNT+1
    LDA #0
    STA BUFPNT
    JMP (BUFPNT)

;; A bump job: steps the head 46 tracks outward (STEPS = -92 half-tracks) from phase 0, sets DRVTRK to 1 or 36 by the
;; side in SIDE, and ends the job with 1. The track-0 sensor check in JEND stops the stepping at track 0.
;; In: SIDE = the side selected
JBMP:
    LDA #$60
    STA DRVST
    LDA DSKCNT
    AND #$FF-$03
    STA DSKCNT
    LDA #256-92
    STA STEPS
    LDA SIDE
    BMI JBMP_SIDE_1
    LDA #$01
    .byte SKIP2
JBMP_SIDE_1:
    LDA #36
    STA DRVTRK
    LDA #1
    JMP JERRR

;; Loads job JOBN: when it is pending, its type into JOB, its header pointer and its buffer page.
;; In: JOBN = the job, 0 to 5
;; Out: A = its queue byte, negative = pending, Y = 0, BUFPNT = 0 in its low byte; when pending, JOB = its type ($00
;; read to $70 format), HDRPNT = its header, BUFPNT = its buffer
JSETJB:
    LDY JOBN

;; The same as JSETJB for job Y, leaving JOBN alone.
;; In: Y = the job
JSETJB1:
    LDA a:JOBS,Y
    PHA
    BPL JSETJB1_DONE
    AND #$78
    STA JOB
    TYA
    ASL
    ADC #<HDRS
    STA HDRPNT
    LDA #>HDRS
    STA HDRPNT+1
    TYA
    CLC
    ADC #>BUFS
    STA BUFPNT+1
JSETJB1_DONE:
    LDY #0
    STY BUFPNT
    PLA
    RTS

;; Selects the head's side: side 1 when carry is set, side 0 when clear, in SIDE ($84 for side 1, 0 for side 0) and
;; VIA 1's port A bit 2.
;; In: carry = set for side 1
;; Out: SIDE = $84 or 0, A = the new port A value
SET_SIDE:
    BCS SET_SIDE_ONE
    LDA #0
    .byte SKIP2
SET_SIDE_ONE:
    LDA #$84
    STA SIDE
    LDA POTA1
    AND #$FF-4
    ORA SIDE
    STA POTA1
    RTS

;; The density bits for DSKCNT (bits 5-6) of physical tracks 1 to 35: $60 for 1-17 down to $00 for 31-35. -03 reads
;; it; -05 reads WORKTABLE instead.
WORKTBL:
    .byte $60,$60,$60,$60,$60,$60,$60,$60,$60,$60
    .byte $60,$60,$60,$60,$60,$60,$60
    .byte $40,$40,$40,$40,$40,$40,$40
    .byte $20,$20,$20,$20,$20,$20
    .byte $00,$00,$00,$00,$00

;; The number of sectors of physical tracks 1 to 35: 21, 19, 18 and 17 by zone.
NUM_SEC:
    .byte 21,21,21,21,21,21,21,21,21,21
    .byte 21,21,21,21,21,21,21
    .byte 19,19,19,19,19,19,19
    .byte 18,18,18,18,18,18
    .byte 17,17,17,17,17

;; Serves a job on the head's track: after each sync looks for a header ($52), trying the next sync when the byte is
;; not one; the first header found must have a good checksum, which sets DRVTRK from it, and finishes a seek job ($30)
;; by taking the disk's ID into DSKID. For the other types it checks the ID and then picks, of the pending jobs for
;; this drive and track, the one whose sector comes soonest after the header's sector + 2, and hands it to JREAD. A
;; read is taken under RDMAX (6) sectors away; a write, verify or sector seek only from WRTMIN to WRTMAX - 1 (4 to 7)
;; away. -03 used 9 to 11, the 1541's window. With nothing in its window the pass ends. It never returns. On exit: the
;; job ends with 1 for a seek job, 2 (message 20) when 90 syncs bring no header, 3 (21) when no sync comes, 9 (27) for
;; a bad header checksum, 11 (29) for another disk's ID.
;; In: JOB = the job's type, CDRIVE = the drive, TRACC = the track, SECTR = its sectors, DSKID = the disk's ID
JSEAK:
    LDA #90
    STA TMP
JSEAK_NEXT_SYNC:
    JSR JSYNC
JSEAK_WAIT_ID:
    BIT POTA1
    BMI JSEAK_WAIT_ID
    LDA DATA2
    CMP #$52
    BNE JSEAK_NOT_HEADER
    STA a:STAB,Y
    INY
JSEAK_READ_HEADER:
    BIT POTA1
    BMI JSEAK_READ_HEADER
    LDA DATA2
    STA a:STAB,Y
    INY
    CPY #8
    BNE JSEAK_READ_HEADER
    JSR JCNVBIN
    LDY #4
    LDA #0
JSEAK_CHECKSUM:
    EOR a:HEADER,Y
    DEY
    BPL JSEAK_CHECKSUM
    CMP #0
    BNE JSEAK_BAD_CHECKSUM
    LDA HEADER+2
    STA DRVTRK
    LDA JOB
    CMP #$30
    BEQ JSEAK_SEEK_DONE
    LDA DSKID
    CMP HEADER
    BNE JSEAK_ID_MISMATCH
    LDA DSKID+1
    CMP HEADER+1
    BNE JSEAK_ID_MISMATCH
    JMP JSEAK_CHOOSE
JSEAK_NOT_HEADER:
    DEC TMP
    BNE JSEAK_NEXT_SYNC
    LDA #2
    JSR JERRR
JSEAK_SEEK_DONE:
    LDA HEADER
    STA DSKID
    LDA HEADER+1
    STA DSKID+1
    LDA #1
    .byte SKIP2
JSEAK_ID_MISMATCH:
    LDA #11
    .byte SKIP2
JSEAK_BAD_CHECKSUM:
    LDA #9
    JMP JERRR
JSEAK_CHOOSE:
    LDA #$7F
    STA CSECT
    LDA HEADER+3
    CLC
    ADC #2
    CMP SECTR
    BCC JSEAK_SET_NEXT
    SBC SECTR
JSEAK_SET_NEXT:
    STA NEXTS
    LDX #NUMJOB-1
    STX JOBN
    LDX #$FF
JSEAK_CHECK_JOB:
    JSR JSETJB
    BPL JSEAK_NEXT_JOB
    AND #DRVMSK
    CMP CDRIVE
    BNE JSEAK_NEXT_JOB
    LDY #0
    LDA (HDRPNT),Y
    CMP TRACC
    BNE JSEAK_NEXT_JOB
    LDA JOB
    CMP #EXECD
    BEQ JSEAK_COMPARE
    LDY #1
    SEC
    LDA (HDRPNT),Y
    SBC NEXTS
    BPL JSEAK_COMPARE
    CLC
    ADC SECTR
JSEAK_COMPARE:
    CMP CSECT
    BCS JSEAK_NEXT_JOB
    PHA
    LDA JOB
    BEQ JSEAK_READ_WINDOW
    PLA
.if REVISION = 3
    CMP #9
    BCC JSEAK_NEXT_JOB
    CMP #12
.else
    CMP #WRTMIN
    BCC JSEAK_NEXT_JOB
    CMP #WRTMAX
.endif
    BCS JSEAK_NEXT_JOB
JSEAK_BEST:
    STA CSECT
    LDA JOBN
    TAX
    CLC
    ADC #>BUFS
    STA BUFPNT+1
    BNE JSEAK_NEXT_JOB
JSEAK_READ_WINDOW:
    PLA
    CMP #RDMAX
    BCC JSEAK_BEST
JSEAK_NEXT_JOB:
    DEC JOBN
    BPL JSEAK_CHECK_JOB
    TXA
    BPL JSEAK_DISPATCH
    JMP JEND
JSEAK_DISPATCH:
    STX JOBN
    JSR JSETJB
    LDA JOB
    JMP JREAD

;; Decodes the 8 GCR bytes of a header in STAB into HEADER: the ID's two bytes, the track, the sector and the
;; checksum.
;; In: STAB = the header's GCR
;; Out: HEADER = the decoded header
JCNVBIN:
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
    JSR JGET4GB
    LDA BTAB+3
    STA HEADER+2
    LDA BTAB+2
    STA HEADER+3
    LDA BTAB+1
    STA HEADER+4
    JSR JGET4GB
    LDA BTAB
    STA HEADER+1
    LDA BTAB+1
    STA HEADER
    PLA
    STA BUFPNT+1
    PLA
    STA BUFPNT
    RTS
    .res $9600-*,$FF

;; Finds the job's header with JSRCH, then the sync of its data block.
;; Out: Y = 0
JDSTRT:
    JSR JSRCH
    JMP JSYNC

;; Serves the job if it is a read (A = 0), else passes it to JWRIGHT.
;; In: A = JOB, the job's type
JREAD:
    CMP #0
    BEQ JREAD01
    JMP JWRIGHT

;; Reads a sector's data block and decodes the GCR on the fly, byte by byte as it comes off the disk, straight into
;; the buffer; the 1541 stored the GCR and decoded it afterwards. The block ID is checked against DBID and the
;; checksum against CHKBLK's. Also the entry for the FREAD job, which skips JSEAK and JSETJB but still searches for
;; the header. It never returns. On exit: the job ends with 1, 4 (message 22) when the block ID is wrong, 5 (23) for a
;; bad checksum, or JSRCH's 2 and JSYNC's 3.
;; In: HDRPNT = the job's header, BUFPNT = its buffer
JREAD01:
    JSR JDSTRT
JREAD01_WAIT_ID_HIGH:
    BIT POTA1
    BMI JREAD01_WAIT_ID_HIGH
    LDA DATA2
    TAX
    LDA GCRTB1,X
    STA BTAB
    TXA
    AND #%00000111
    STA BTAB+1
JREAD01_WAIT_ID_LOW:
    BIT POTA1
    BMI JREAD01_WAIT_ID_LOW
    LDA DATA2
    STA BTAB+2
    AND #%11000000
    ORA BTAB+1
    TAX
    LDA GCRTBA,X
    ORA BTAB
    PHA
    JMP JREAD01_DECODE_THIRD
JREAD01_WAIT_GROUP:
    BIT POTA1
    BMI JREAD01_WAIT_GROUP
    LDA DATA2
    TAX
    LDA GCRTB1,X
    STA BTAB
    TXA
    AND #%00000111
    STA BTAB+1
JREAD01_WAIT_SECOND:
    BIT POTA1
    BMI JREAD01_WAIT_SECOND
    LDA DATA2
    STA BTAB+2
    AND #%11000000
    ORA BTAB+1
    TAX
    LDA GCRTBA,X
    ORA BTAB
    STA (BUFPNT),Y
    INY
    BEQ JREAD01_CHECKSUM
JREAD01_DECODE_THIRD:
    LDA BTAB+2
    TAX
    LDA GCRTB2,X
    STA BTAB
    TXA
    AND #%00000001
    STA BTAB+2
JREAD01_WAIT_THIRD:
    BIT POTA1
    BMI JREAD01_WAIT_THIRD
    LDA DATA2
    STA BTAB+3
    AND #%11110000
    ORA BTAB+2
    TAX
    LDA GCRTBD,X
    ORA BTAB
    STA (BUFPNT),Y
    INY
    LDA BTAB+3
    AND #%00001111
    STA BTAB+3
JREAD01_WAIT_FOURTH:
    BIT POTA1
    BMI JREAD01_WAIT_FOURTH
    LDA DATA2
    STA CHKSUM
    AND #%10000000
    ORA BTAB+3
    TAX
    LDA GCRTBE,X
    STA BTAB
    LDA CHKSUM
    TAX
    LDA GCRTB3,X
    ORA BTAB
    STA (BUFPNT),Y
    INY
    TXA
    AND #%00000011
    STA CHKSUM
JREAD01_WAIT_FIFTH:
    BIT POTA1
    BMI JREAD01_WAIT_FIFTH
    LDA DATA2
    STA BTAB+1
    AND #%11100000
    ORA CHKSUM
    TAX
    LDA GCRTBG,X
    STA BTAB
    LDA BTAB+1
    TAX
    LDA GCRTB4,X
    ORA BTAB
    STA (BUFPNT),Y
    INY
    JMP JREAD01_WAIT_GROUP
JREAD01_CHECKSUM:
    LDA BTAB+2
    TAX
    LDA GCRTB2,X
    STA BTAB
    TXA
    AND #%00000001
    STA BTAB+2
JREAD01_WAIT_CHECKSUM:
    BIT POTA1
    BMI JREAD01_WAIT_CHECKSUM
    LDA DATA2
    AND #%11110000
    ORA BTAB+2
    TAX
    LDA GCRTBD,X
    ORA BTAB
    STA BTAB+1
    PLA
    CMP DBID
    BNE JREAD01_BAD_ID
    JSR CHKBLK
    CMP BTAB+1
    BEQ JREAD01_OK
    LDA #5
    .byte SKIP2
JREAD01_BAD_ID:
    LDA #4
    .byte SKIP2
JREAD01_OK:
    LDA #1
    JMP JERRR

;; Finds the job's header: builds the header it should be from DSKID and the job's track and sector, encodes it with
;; CONHDR, and compares the 8 GCR bytes after each sync with it, for up to 90 syncs. When none matches, the job ends
;; with 2 through JERRR.
;; In: HDRPNT = the job's header, DSKID = the disk's ID
;; Out: Y = 8, HEADER = the header
JSRCH:
    LDA DSKID
    STA HEADER
    LDA DSKID+1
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
    LDA #90
    STA TMP
JSRCH_NEXT_SYNC:
    JSR JSYNC
JSRCH_COMPARE:
    LDA a:STAB,Y
JSRCH_WAIT_BYTE:
    BIT POTA1
    BMI JSRCH_WAIT_BYTE
    CMP DATA2
    BNE JSRCH_MISMATCH
    INY
    CPY #8
    BNE JSRCH_COMPARE
    RTS
JSRCH_MISMATCH:
    DEC TMP
    BNE JSRCH_NEXT_SYNC
    LDA #2
    JMP JERRR

;; Waits for a sync, polling VIA 2's sync bit 15 x 256 times (about 21 ms at 2 MHz) rather than timing it with a VIA
;; timer as the 1541 does; then reads the data port to clear byte-ready. When no sync comes, the job ends with 3
;; through JERRR.
;; Out: Y = 0, A = the byte read
JSYNC:
    LDX #15
    LDY #0
JSYNC_POLL:
    BIT DSKCNT
    BPL JSYNC_FOUND
    DEY
    BNE JSYNC_POLL
    DEX
    BNE JSYNC_POLL
    LDA #3
    JMP JERRR
JSYNC_FOUND:
    LDA DATA2
    LDY #0
    RTS

;; Serves the job if it is a write ($10), else passes it to JVRFY. It takes the buffer's checksum, fails on a
;; write-protected disk, encodes the buffer (BINGCR) and finds the header; after GAP1 - 2 more bytes it switches the
;; head to writing, writes NUMSYN bytes of sync and the 325 GCR bytes (the overflow buffer's 69 first), and switches
;; back to reading. Then it decodes the buffer back with JWTOBIN, turns the job into a verify and goes back to JSEAK.
;; In -05 the last step is PTCH62, which ends the job with 0 instead of verifying when VERTOG is set (U0>V1); -03
;; always verifies. On exit: the job ends with 8 (message 26) on a write-protected disk, or JSRCH's 2 and JSYNC's 3.
;; In: A = JOB, BUFPNT = the buffer
JWRIGHT:
    CMP #$10
    BEQ JWRIGHT_WRITE
    JMP JVRFY
JWRIGHT_WRITE:
    JSR CHKBLK
    STA CHKSUM
    LDA DSKCNT
    AND #$10
    BNE JWRIGHT_WRITABLE
    LDA #8
    JMP JERRR
JWRIGHT_WRITABLE:
    JSR BINGCR
    JSR JSRCH
    LDY #GAP1-2
JWRIGHT_SKIP_GAP:
    BIT POTA1
    BMI JWRIGHT_SKIP_GAP
    BIT BYT_CLR
    DEY
    BNE JWRIGHT_SKIP_GAP
    LDA #$FF
    STA DDRA2
    LDA PCR2
    AND #$FF-$E0
    ORA #$C0
    STA PCR2
    LDA #$FF
    LDY #NUMSYN
    STA DATA2
JWRIGHT_WRITE_SYNC:
    BIT POTA1
    BMI JWRIGHT_WRITE_SYNC
    BIT BYT_CLR
    DEY
    BNE JWRIGHT_WRITE_SYNC
    LDY #256-TOPWRT
JWRIGHT_OVERFLOW:
    LDA OVRBUF,Y
JWRIGHT_WAIT_OVERFLOW:
    BIT POTA1
    BMI JWRIGHT_WAIT_OVERFLOW
    STA DATA2
    INY
    BNE JWRIGHT_OVERFLOW
JWRIGHT_BUFFER:
    LDA (BUFPNT),Y
JWRIGHT_WAIT_BUFFER:
    BIT POTA1
    BMI JWRIGHT_WAIT_BUFFER
    STA DATA2
    INY
    BNE JWRIGHT_BUFFER
JWRIGHT_LAST_BYTE:
    BIT POTA1
    BMI JWRIGHT_LAST_BYTE
    LDA PCR2
    ORA #$E0
    STA PCR2
    LDA #0
    STA DDRA2
    JSR JWTOBIN
    LDY JOBN
.if REVISION = 3
    LDA JOBS,Y
.else
    JMP PTCH62
.endif
    EOR #$30
    STA a:JOBS,Y
    JMP JSEAK

;; Decodes a buffer left as a write image (the overflow buffer's 69 GCR bytes and the buffer's 256) back to its 256
;; bytes in place, as the 1541's WTOBIN does, using JGET4GB.
;; In: BUFPNT = the buffer's page in its high byte
;; Out: BID = the block ID, GCRFLG = 0
JWTOBIN:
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
    JSR JGET4GB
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
JWTOBIN_OVERFLOW_GROUP:
    JSR JGET4GB
    LDY BYTCNT
    LDA BTAB
    STA (SAVPNT),Y
    INY
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    BEQ JWTOBIN_CROSS_PAGE
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
    STY BYTCNT
    BNE JWTOBIN_OVERFLOW_GROUP
JWTOBIN_CROSS_PAGE:
    LDA BTAB+2
    STA (BUFPNT),Y
    INY
    LDA BTAB+3
    STA (BUFPNT),Y
    INY
    STY BYTCNT
JWTOBIN_BUFFER_GROUP:
    JSR JGET4GB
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
    BCC JWTOBIN_BUFFER_GROUP
    LDA #69
    STA SAVPNT
    LDA BUFPNT+1
    STA SAVPNT+1
    LDY #256-TOPWRT-1
JWTOBIN_MOVE_UP:
    LDA (BUFPNT),Y
    STA (SAVPNT),Y
    DEY
    BNE JWTOBIN_MOVE_UP
    LDA (BUFPNT),Y
    STA (SAVPNT),Y
    LDX #256-TOPWRT
JWTOBIN_COPY_OVERFLOW:
    LDA OVRBUF,X
    STA (BUFPNT),Y
    INY
    INX
    BNE JWTOBIN_COPY_OVERFLOW
    STX GCRFLG
    RTS

;; Serves a verify ($20): compares the data block on the disk with the buffer's write image, the overflow buffer's 69
;; GCR bytes and the buffer's first 253. Any other type left (a sector seek) just finds the header and ends with 1. It
;; never returns. On exit: the job ends with 1, 7 (message 25) at a difference, or JSRCH's 2 and JSYNC's 3.
;; In: A = JOB, BUFPNT = the buffer
JVRFY:
    CMP #$20
    BEQ JVRFY_VERIFY
    BNE JVRFY_SECTOR_SEEK
JVRFY_VERIFY:
    JSR CHKBLK
    STA CHKSUM
    JSR BINGCR
    JSR JDSTRT
    LDY #256-TOPWRT
JVRFY_OVERFLOW:
    LDA OVRBUF,Y
JVRFY_WAIT_OVERFLOW:
    BIT POTA1
    BMI JVRFY_WAIT_OVERFLOW
    EOR DATA2
    BNE JVRFY_MISMATCH
    INY
    BNE JVRFY_OVERFLOW
JVRFY_BUFFER:
    LDA (BUFPNT),Y
JVRFY_WAIT_BUFFER:
    BIT POTA1
    BMI JVRFY_WAIT_BUFFER
    EOR DATA2
    BNE JVRFY_MISMATCH
    INY
    CPY #$FD
    BNE JVRFY_BUFFER
    BEQ JVRFY_DONE
JVRFY_SECTOR_SEEK:
    JSR JSRCH
JVRFY_DONE:
    LDA #1
    .byte SKIP2
JVRFY_MISMATCH:
    LDA #7
    JMP JERRR

;; Decodes 5 GCR bytes from the buffer at BUFPNT, from GCRPNT, into 4 bytes in BTAB, by splitting them in GTAB and
;; looking each part up in the tables GCRTB1 to GCRTB4 and GCRTBA to GCRTBG. When the index passes the page's end
;; after the first or the fourth byte, it goes on in page NXTBF from NXTPNT (after the fourth it also sets BUFPNT's
;; low byte to NXTPNT, after the first it does not). Codes that are not GCR are not reported.
;; In: BUFPNT = the buffer, GCRPNT = the first GCR byte's index, NXTBF = the next page, NXTPNT = the index there
;; Out: BTAB = the 4 bytes, GCRPNT = the index after the group
JGET4GB:
    LDY GCRPNT
    LDA (BUFPNT),Y
    STA GTAB
    AND #MASK2
    STA GTAB+1
    INY
    BNE JGET4GB_SECOND_BYTE
    LDA NXTBF
    STA BUFPNT+1
    LDY NXTPNT
JGET4GB_SECOND_BYTE:
    LDA (BUFPNT),Y
    STA GTAB+2
    AND #MASK2X
    ORA GTAB+1
    STA GTAB+1
    LDA GTAB+2
    AND #MASK4
    STA GTAB+3
    INY
    LDA (BUFPNT),Y
    TAX
    AND #MASK4X
    ORA GTAB+3
    STA GTAB+3
    TXA
    AND #MASK5
    STA GTAB+4
    INY
    LDA (BUFPNT),Y
    STA GTAB+5
    AND #MASK5X
    ORA GTAB+4
    STA GTAB+4
    LDA GTAB+5
    AND #MASK7
    STA GTAB+6
    INY
    BNE JGET4GB_FIFTH_BYTE
    LDA NXTBF
    STA BUFPNT+1
    LDY NXTPNT
    STY BUFPNT
JGET4GB_FIFTH_BYTE:
    LDA (BUFPNT),Y
    STA GTAB+7
    AND #MASK7X
    ORA GTAB+6
    STA GTAB+6
    INY
    STY GCRPNT
    LDX GTAB
    LDA GCRTB1,X
    LDX GTAB+1
    ORA GCRTBA,X
    STA BTAB
    LDX GTAB+2
    LDA GCRTB2,X
    LDX GTAB+3
    ORA GCRTBD,X
    STA BTAB+1
    LDX GTAB+4
    LDA GCRTBE,X
    LDX GTAB+5
    ORA GCRTB3,X
    STA BTAB+2
    LDX GTAB+6
    LDA GCRTBG,X
    LDX GTAB+7
    ORA GCRTB4,X
    STA BTAB+3
    RTS

;; Decodes a data block's read image (the buffer's 256 GCR bytes, then the overflow buffer's from byte 186) into the
;; buffer in place: the block ID and the 256 bytes; the checksum is dropped. No code in the ROM calls it; it is
;; reached through the $BF00 jump table.
;; In: BUFPNT = the buffer's page in its high byte
;; Out: BID = the block ID
JGCRBIN:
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
    JSR JGET4GB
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
JGCRBIN_GROUP:
    STY BYTCNT
    JSR JGET4GB
    LDY BYTCNT
    LDA BTAB
    STA (SAVPNT),Y
    INY
    BEQ JGCRBIN_DONE
    LDA BTAB+1
    STA (SAVPNT),Y
    INY
    LDA BTAB+2
    STA (SAVPNT),Y
    INY
    LDA BTAB+3
    STA (SAVPNT),Y
    INY
    BNE JGCRBIN_GROUP
JGCRBIN_DONE:
    LDA SAVPNT+1
    STA BUFPNT+1
    RTS

;; Ends job JOBN with the code in A, then scans the queue again; it never returns. A buffer left in GCR (GCRFLG) is
;; decoded back first, the motor's timeout starts (TRNOFF), and the stack goes back to where JLCC found it.
;; In: A = the result code, JOBN = the job
JERRR:
    LDY JOBN
    STA a:JOBS,Y
    LDA GCRFLG
    BEQ JERRR_STOP_MOTOR
    JSR JWTOBIN
JERRR_STOP_MOTOR:
    JSR TRNOFF
    LDX SAVSP
    TXS
    JMP JTOP

;; Ends each controller pass. It restarts VIA 2's timer, notes a change of the write-protect sense (a disk going in or
;; out) by setting WPSW and running the motor for 255 passes, counts the motor down and stops it when idle, and takes
;; a step request from the DOS in PHASE. For the active drive it counts the spin-up and the timeout (ACLTIM, ACLTIM2)
;; and runs the stepper: one half-track per pass, then 2 passes to settle. Stepping outward it reads the track-0
;; sensor (VIA 1's port A bit 0) in pairs; a pair that disagrees steps on, and when 99 pairs in a row agree, the last
;; reading 0, ADRSED is 0 and the phase is 0, the stepping stops there. -03 then simply returns; -05 sets the phase
;; through PTCH0A and ends every pass through PTCH0B, which also sets CA2 low to turn byte-ready off, and its PTCH72
;; sets SWAPFG with WPSW so the DOS checks the disk's sides again after a change.
;; In: STEPS = half-tracks to step (negative for outward), DRVST = the drive's state, PHASE = a step request
JEND:
    LDA T1HL2
    STA T1HC2
    LDA DSKCNT
    AND #$10
    CMP LWPT
    STA LWPT
    BNE JEND_WP_CHANGED
    LDA MTRCNT
    BNE JEND_MOTOR_COUNT
    BEQ JEND_STEP_REQUEST
JEND_WP_CHANGED:
    LDA #$FF
    STA MTRCNT
    JSR MOTON
.if REVISION = 3
    LDA #1
    STA WPSW
.else
    JSR PTCH72
    NOP
.endif
    BNE JEND_STEP_REQUEST
JEND_MOTOR_COUNT:
    DEC MTRCNT
    BNE JEND_STEP_REQUEST
    LDA DRVST
    CMP #$00
    BNE JEND_STEP_REQUEST
    JSR MOTOFF
JEND_STEP_REQUEST:
    LDA PHASE
    BEQ JEND_ACTIVE_DRIVE
    CMP #2
    BNE JEND_TAKE_REQUEST
    LDA #0
    STA PHASE
    BEQ JEND_ACTIVE_DRIVE
JEND_TAKE_REQUEST:
    STA STEPS
    LDA #2
    STA PHASE
    JMP JEND_STEP
JEND_ACTIVE_DRIVE:
    LDX CDRIVE
    BMI JEND_IDLE
    LDA DRVST
    TAY
    CMP #$20
    BNE JEND_DRIVE_TIMER
JEND_IDLE:
.if REVISION = 3
    JMP JEND_RETURN
.else
    JMP JEND_FINISH
.endif
JEND_DRIVE_TIMER:
    DEC ACLTIM
    BNE JEND_CHECK_STEPPING
    TYA
    BPL JEND_CHECK_TIMEOUT
    AND #$7F
    STA DRVST
JEND_CHECK_TIMEOUT:
    AND #$10
    BEQ JEND_CHECK_STEPPING
    DEC ACLTIM2
    BNE JEND_CHECK_STEPPING
    JSR MOTOFF
    LDA #$FF
    STA CDRIVE
    LDA #0
    STA DRVST
    BEQ JEND_IDLE
JEND_CHECK_STEPPING:
    TYA
    AND #$40
    BNE JEND_STEPPING
.if REVISION = 3
    JMP JEND_RETURN
.else
    JMP JEND_FINISH
.endif
JEND_STEPPING:
    LDA NXTST
    BNE JEND_SETTLING
    LDA STEPS
    BEQ JEND_SETTLE
JEND_STEP:
    LDA STEPS
    BPL JEND_STEP_IN
    TYA
    PHA
    LDY #99
JEND_TRACK0_POLL:
    LDA POTA1
    ROR
    PHP
    LDA POTA1
    ROR
    ROR
    PLP
    AND #$80
    BCC JEND_FIRST_READ_LOW
    BPL JEND_STEP_OUT
    BMI JEND_READS_AGREE
JEND_FIRST_READ_LOW:
    BMI JEND_STEP_OUT
JEND_READS_AGREE:
    DEY
    BNE JEND_TRACK0_POLL
    BCS JEND_STEP_OUT
    LDA ADRSED
    BNE JEND_STEP_OUT
    LDA DSKCNT
    AND #3
    BNE JEND_STEP_OUT
    PLA
    TAY
    LDA #0
    STA STEPS
.if REVISION = 3
    JMP JEND_RETURN
.else
    JMP JEND_FINISH
.endif
JEND_STEP_OUT:
    PLA
    TAY
    INC STEPS
    LDA DSKCNT
    SEC
    SBC #1
    JMP JEND_SET_PHASE
JEND_SETTLE:
    LDA #2
    STA ACLTIM
    STA NXTST
.if REVISION = 3
    JMP JEND_RETURN
JEND_SETTLING:
    DEC ACLTIM
    BNE JEND_RETURN
.else
    JMP JEND_FINISH
JEND_SETTLING:
    DEC ACLTIM
    BNE JEND_FINISH
.endif
    LDA DRVST
    AND #$FF-$40
    STA DRVST
    LDA #0
    STA NXTST
.if REVISION = 3
    JMP JEND_RETURN
.else
    JMP JEND_FINISH
.endif
JEND_STEP_IN:
    DEC STEPS
    LDA DSKCNT
    CLC
    ADC #1
JEND_SET_PHASE:
    AND #3
    STA TMP
    LDA DSKCNT
.if REVISION = 3
    AND #$FC
    ORA TMP
    STA DSKCNT
.else
    JMP PTCH0A
    NOP
JEND_FINISH:
    JMP PTCH0B
.endif
JEND_RETURN:
    RTS

;; The 9 speed counts SPDCHK can accept, $21 to $29 (higher means a slower disk).
GAPTBL:
    .byte $21,$22,$23,$24,$25,$26,$27,$28,$29

;; The gap after each sector, in bytes, for each count in GAPTBL: 2 for the fastest up to 22 for the slowest.
GP2TBL:
    .byte 2,2,4,6,8,8,11,19,22

;; Measures the disk's speed on the first track formatted of each side: writes $55 for 28 x 256 bytes and then sync
;; for 20 x 256, more than a turn, switches to reading and counts the time from the end of the sync to its start
;; again. The count's high byte must be one of GAPTBL's; GP2TBL's matching entry becomes DTRCK, the gap TOPTST writes
;; after each sector. TSTTRK is cleared so the check is not repeated. A missing sync or an unknown count ends the
;; format with 2 through JFMTE10.
;; Out: DTRCK = the gap, TSTTRK = 0
SPDCHK:
    LDY #0
    LDX #28
    JSR JCLEAR
    JSR FIL_SYN
    JSR KILL
    LDY #MSCNT
SPDCHK_WAIT_OUTER:
    LDX #MSCNT
SPDCHK_WAIT_SYNC:
    BIT DSKCNT
    BPL SPDCHK_GOT_SYNC
    DEX
    BNE SPDCHK_WAIT_SYNC
    DEY
    BNE SPDCHK_WAIT_OUTER
SPDCHK_FAIL:
    LDA #2
    JMP JFMTE10
SPDCHK_GOT_SYNC:
    LDY #0
    LDX #0
SPDCHK_SYNC_END:
    BIT DSKCNT
    BPL SPDCHK_SYNC_END
SPDCHK_COUNT:
    LDA DSKCNT
    INY
    BNE SPDCHK_TEST_SYNC
    INX
SPDCHK_TEST_SYNC:
    AND #$80
    BNE SPDCHK_COUNT
    LDA #0
    STA TSTTRK
    TXA
    LDX #GP2CMD-1
SPDCHK_LOOKUP:
    CMP GAPTBL,X
    BEQ SPDCHK_FOUND
    DEX
    BPL SPDCHK_LOOKUP
    BMI SPDCHK_FAIL
SPDCHK_FOUND:
    LDA GP2TBL,X
    STA DTRCK
    RTS

;; The format job (FRMT), one track per pass. The first time (FTNUM negative) it bumps the head toward track 1 or 36
;; by FMTSID, selects the side, allows 10 errors (CNT) and ends the pass. After that it puts FTNUM in the job's header
;; so that JTOP steps there, and once on the track it fails on a write-protected disk and goes on to TOPTST; a
;; write-protected disk is error 8 through JFMTERR.
;; In: FTNUM = the track being formatted, FMTSID = the side, HDRPNT = the job's header
JFORMT:
    LDA FTNUM
    BPL JFORMT_STARTED
    LDA #$60
    STA DRVST
    LDA FMTSID
    BNE JFORMT_SIDE_1
    LDA #1
    .byte SKIP2
JFORMT_SIDE_1:
    LDA #36
    STA DRVTRK
    STA FTNUM
    CMP #36
    JSR SET_SIDE
    LDA #256-92
    STA STEPS
    LDA DSKCNT
    AND #$FF-3
    STA DSKCNT
    LDA #10
    STA CNT
    JMP JEND
JFORMT_STARTED:
    LDY #0
    LDA (HDRPNT),Y
    CMP FTNUM
    BEQ JFORMT_ON_TRACK
    LDA FTNUM
    STA (HDRPNT),Y
    JMP JEND
JFORMT_ON_TRACK:
    LDA DSKCNT
    AND #$10
    BNE TOPTST
    LDA #8
    JMP JFMTERR

;; Writes $FF, 20 x 256 bytes, to a head already writing.
;; In: Y = 0
FIL_SYN:
    LDX #20
    LDA #$FF
FIL_SYN_WRITE:
    BIT POTA1
    BMI FIL_SYN_WRITE
    STA DATA2
    BIT BYT_CLR
    DEY
    BNE FIL_SYN_WRITE
    DEX
    BNE FIL_SYN_WRITE
    RTS

;; Writes track FTNUM. It measures the speed first if TSTTRK asks (SPDCHK), builds the sectors' headers in buffer 0
;; (block ID, checksum, sector, track, ID, $0F, $0F), encodes them with FBTOG and gathers their GCR at the buffer's
;; start, 10 bytes each, and encodes a data block of zeros from buffer 2. Then it writes 6 x 256 bytes of $55 and, for
;; each sector, a sync, the header, GAP1 - 2 bytes of $55, a sync, the data block and DTRCK bytes of $55, and switches
;; back to reading. Unlike the 1541 it does not measure each track to size its gap (SPDCHK sets DTRCK from one speed
;; measurement). Falls into VFMT.
;; In: FTNUM = the track, SECTR = its sectors, DSKID = the ID, DTRCK = the gap
TOPTST:
    LDA TSTTRK
    BPL TOPTST_BUILD
    JSR SPDCHK
TOPTST_BUILD:
    LDA DTRCK
    CLC
    LDA #>BUFS
    STA HDRPNT+1
    LDA #0
    STA HDRPNT
    STA SECT
    LDY #0
TOPTST_HEADER:
    LDA HBID
    STA (HDRPNT),Y
    INY
    LDA #0
    STA (HDRPNT),Y
    INY
    LDA SECT
    STA (HDRPNT),Y
    INY
    LDA FTNUM
    STA (HDRPNT),Y
    INY
    LDA DSKID+1
    STA (HDRPNT),Y
    INY
    LDA DSKID
    STA (HDRPNT),Y
    INY
    LDA #$0F
    STA (HDRPNT),Y
    INY
    STA (HDRPNT),Y
    INY
    TYA
    PHA
    LDX #7
    LDA #0
    STA CHKSUM
TOPTST_HEADER_SUM:
    DEY
    LDA (HDRPNT),Y
    EOR CHKSUM
    STA CHKSUM
    DEX
    BNE TOPTST_HEADER_SUM
    STA (HDRPNT),Y
    PLA
    TAY
    INC SECT
    LDA SECT
    CMP SECTR
    BCC TOPTST_HEADER
    LDA #3
    STA BUFPNT+1
    JSR FBTOG
    LDY #$FF-69
TOPTST_MOVE_UP:
    LDA (HDRPNT),Y
    LDX #69
    STX HDRPNT
    STA (HDRPNT),Y
    LDX #0
    STX HDRPNT
    DEY
    CPY #$FF
    BNE TOPTST_MOVE_UP
    LDY #68
TOPTST_COPY_OVERFLOW:
    LDA OVRBUF+$BB,Y
    STA (HDRPNT),Y
    DEY
    BPL TOPTST_COPY_OVERFLOW
    CLC
    LDA #>BUFS
    ADC #2
    STA BUFPNT+1
    LDA #0
    TAY
TOPTST_ZERO_DATA:
    STA (BUFPNT),Y
    INY
    BNE TOPTST_ZERO_DATA
    JSR CHKBLK
    STA CHKSUM
    JSR BINGCR
    LDA #0
    STA FMHDPT
    LDX #6
    JSR JCLEAR
TOPTST_SECTOR:
    LDY #NUMSYN
TOPTST_HEADER_SYNC:
    BIT POTA1
    BMI TOPTST_HEADER_SYNC
    LDA #$FF
    STA DATA2
    BIT BYT_CLR
    DEY
    BNE TOPTST_HEADER_SYNC
    LDX #10
    LDY FMHDPT
TOPTST_WRITE_HEADER:
    BIT POTA1
    BMI TOPTST_WRITE_HEADER
    LDA (HDRPNT),Y
    STA DATA2
    BIT BYT_CLR
    INY
    DEX
    BNE TOPTST_WRITE_HEADER
    LDY #GAP1-2
TOPTST_HEADER_GAP:
    BIT POTA1
    BMI TOPTST_HEADER_GAP
    LDA #$55
    STA DATA2
    BIT BYT_CLR
    DEY
    BNE TOPTST_HEADER_GAP
    LDA #$FF
    LDY #NUMSYN
TOPTST_DATA_SYNC:
    BIT POTA1
    BMI TOPTST_DATA_SYNC
    STA DATA2
    BIT BYT_CLR
    DEY
    BNE TOPTST_DATA_SYNC
    LDY #$BB
TOPTST_WRITE_OVERFLOW:
    BIT POTA1
    BMI TOPTST_WRITE_OVERFLOW
    LDA OVRBUF,Y
    STA DATA2
    BIT BYT_CLR
    INY
    BNE TOPTST_WRITE_OVERFLOW
TOPTST_WRITE_DATA:
    BIT POTA1
    BMI TOPTST_WRITE_DATA
    LDA (BUFPNT),Y
    STA DATA2
    BIT BYT_CLR
    INY
    BNE TOPTST_WRITE_DATA
    LDA #$55
    LDY DTRCK
TOPTST_TAIL_GAP:
    BIT POTA1
    BMI TOPTST_TAIL_GAP
    STA DATA2
    BIT BYT_CLR
    DEY
    BNE TOPTST_TAIL_GAP
    LDA FMHDPT
    CLC
    ADC #10
    STA FMHDPT
    DEC SECT
    BEQ TOPTST_LAST_BYTE
    JMP TOPTST_SECTOR
TOPTST_LAST_BYTE:
    BIT POTA1
    BMI TOPTST_LAST_BYTE
    BIT BYT_CLR
TOPTST_FLUSH:
    BIT POTA1
    BMI TOPTST_FLUSH
    BIT BYT_CLR
    JSR KILL

;; Verifies the track just written: from the first sync, each sector's 10 header bytes and its data block's 325 GCR
;; bytes are compared; a mismatch starts again from sector 0, up to 200 times, then fails with NOTFND through JFMTERR.
;; A good track sends the format on to the next one; after track 35 (or 70 on side 1) it ends the job with 1. A
;; missing sync ends the job with 3 through JSYNC, leaving FTNUM as it is.
;; In: SECTR = the track's sectors, FTNUM = the track
;; Out: FTNUM = the next track, or $FF when done
VFMT:
    LDA #200
    STA TRYS
VFMT_RESTART:
    LDA #0
    STA FMHDPT
    LDA SECTR
    STA SECT
VFMT_SECTOR:
    JSR JSYNC
    LDX #10
    LDY FMHDPT
VFMT_HEADER_BYTE:
    LDA (HDRPNT),Y
VFMT_WAIT_HEADER:
    BIT POTA1
    BMI VFMT_WAIT_HEADER
    CMP DATA2
    BNE VFMT_MISMATCH
    INY
    DEX
    BNE VFMT_HEADER_BYTE
    CLC
    LDA FMHDPT
    ADC #10
    STA FMHDPT
    JMP VFMT_DATA
VFMT_MISMATCH:
    DEC TRYS
    BNE VFMT_RESTART
    LDA #NOTFND
    JMP JFMTERR
VFMT_DATA:
    JSR JSYNC
    LDY #256-TOPWRT
VFMT_OVERFLOW_BYTE:
    LDA OVRBUF,Y
VFMT_WAIT_OVERFLOW:
    BIT POTA1
    BMI VFMT_WAIT_OVERFLOW
    CMP DATA2
    BNE VFMT_MISMATCH
    INY
    BNE VFMT_OVERFLOW_BYTE
VFMT_DATA_BYTE:
    LDA (BUFPNT),Y
VFMT_WAIT_DATA:
    BIT POTA1
    BMI VFMT_WAIT_DATA
    CMP DATA2
    BNE VFMT_MISMATCH
    INY
    BNE VFMT_DATA_BYTE
    DEC SECT
    BNE VFMT_SECTOR
    INC FTNUM
    LDA FTNUM
    BIT SIDE
    BMI VFMT_SIDE_1_END
    CMP #36
    .byte SKIP2
VFMT_SIDE_1_END:
    CMP #71
    BCS VFMT_DONE
    JMP JEND
VFMT_DONE:
    LDA #$FF
    STA FTNUM
    LDA #$0
    STA GCRFLG
    LDA #1
    JMP JERRR

;; A format error with code A: while CNT allows, ends the pass so the next pass tries the track again; at the last,
;; branches to JFMTE10.
;; In: A = the code
JFMTERR:
    DEC CNT
    BEQ JFMTE10
    JMP JEND

;; Ends the format: FTNUM = $FF, GCRFLG = 0, and the job ends with A.
;; In: A = the code
JFMTE10:
    LDY #$FF
    STY FTNUM
    INY
    STY GCRFLG
    JMP JERRR

;; Switches the head to writing (VIA 2's CB2 low, port A output) and writes $55 for X x 256 bytes, leaving it writing.
;; Also used by the MFM code and a patch.
;; In: X = rounds of 256 bytes
;; Out: Y = 0
JCLEAR:
    LDA PCR2
    AND #$FF-$E0
    ORA #$C0
    STA PCR2
    LDA #$FF
    STA DDRA2
    LDA #$55
    LDY #0
JCLEAR_WRITE:
    BIT POTA1
    BMI JCLEAR_WRITE
    BIT BYT_CLR
    STA DATA2
    DEY
    BNE JCLEAR_WRITE
    DEX
    BNE JCLEAR_WRITE
    RTS

; The IRQ handler in 1541 mode. A byte on the fast serial bus (the CIA's serial-port interrupt), unless LOCK is set,
; switches the drive to 1571 mode: 2 MHz (VIA 1's port A bit 5), IRQJMP to JIRQ, VIA 2's timer to TIM2 for 8 ms
; passes, and the byte flagged in FASTSR through IRQ_0. Otherwise it passes ATN to ATNIRQ, and VIA 2's timer and a BRK
; (STBCTL) to the 1541's own controller, LCC.
IRQ:
    PHA
    TXA
    PHA
    TYA
    PHA
    LDA ICR
    AND #8
    BEQ IRQ_NOT_FAST
    BIT LOCK
    BMI IRQ_NOT_FAST
    LDA POTA1
    ORA #$20
    STA POTA1
    LDA #<JIRQ
    STA IRQJMP
    LDA #>JIRQ
    STA IRQJMP+1
    LDA #TIM2
    STA T1HL2
    STA T1HC2
    LDA #0
    STA NXTST
    JMP IRQ_0
IRQ_NOT_FAST:
    LDA IFR1
    AND #2
    BEQ IRQ_CHECK_TIMER
    JSR ATNIRQ
IRQ_CHECK_TIMER:
    LDA IFR2
    ASL
    BPL IRQ_CHECK_BREAK
    JSR LCC
IRQ_CHECK_BREAK:
    TSX
    LDA $0104,X
    AND #$10
    BEQ IRQ_RETURN
    JSR LCC
IRQ_RETURN:
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI

;; The IRQ handler in 1571 mode. A fast serial byte sets FASTSR's bit 6 and ends the interrupt. Otherwise ATN only
;; sets ATNPND (after reading PA1 to clear it) for the main loop to handle, and a BRK (STBCTL) or VIA 2's timer runs a
;; pass of JLCC.
JIRQ:
    PHA
    TXA
    PHA
    TYA
    PHA
    LDA ICR
    AND #8
    BEQ IRQ_1

;; Flags a fast serial byte in FASTSR's bit 6 and returns from the interrupt; IRQ comes here after switching to 1571
;; mode.
IRQ_0:
    LDA FASTSR
    ORA #$40
    STA FASTSR
    BNE IRQ_2

;; JIRQ with no fast serial byte: checks ATN, BRK and the timer.
IRQ_1:
    LDA IFR1
    AND #2
    BEQ JIRQ_CHECK_BREAK
    BIT PA1
    LDA #1
    STA ATNPND
JIRQ_CHECK_BREAK:
    TSX
    LDA $0104,X
    AND #$10
    BEQ JIRQ_CHECK_TIMER
    JSR JLCC
JIRQ_CHECK_TIMER:
    LDA IFR2
    ASL
    BPL JIRQ_DONE
    JSR JLCC
JIRQ_DONE:

;; Restores Y, X and A and returns from the interrupt.
IRQ_2:
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
    .res $9F00-*,$FF

;; The start of the page of interleaved GCR decoding tables. No code uses this label; no table index reaches the bytes
;; before GCRTBA.
GCRTBH:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF

;; Decoding table for the second 5-bit code of a group (the low nibble of the first byte), indexed by the first GCR
;; byte's low 3 bits and the second's top 2 bits. Its entries are interleaved with the other tables of this page.
GCRTBA:
    .byte $0C

;; A label from the listing inside the interleaved tables; no code uses it.
GCRTBF:
    .byte $04

;; Decoding table for the fourth code (the low nibble of the second byte), indexed by the second GCR byte's bit 0 and
;; the third's top 4 bits.
GCRTBD:
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF

;; Decoding table for the fifth code (the high nibble of the third byte), indexed by the third GCR byte's low 4 bits
;; and the fourth's bit 7.
GCRTBE:
    .byte $0D
    .byte $0E
    .byte $80
    .byte $FF
    .byte $00
    .byte $00
    .byte $10
    .byte $40
    .byte $FF
    .byte $20
    .byte $C0
    .byte $60
    .byte $40

;; Decoding table for the seventh code (the high nibble of the fourth byte), indexed by the fourth GCR byte's low 2
;; bits and the fifth's top 3 bits. Its highest entries run into GCRTB1's page.
GCRTBG:
    .byte $A0
    .byte $50
    .byte $E0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $02
    .byte $20
    .byte $08
    .byte $30
    .byte $FF
    .byte $FF
    .byte $00
    .byte $F0
    .byte $FF
    .byte $60
    .byte $01
    .byte $70
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $90
    .byte $03
    .byte $A0
    .byte $0C
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $04
    .byte $D0
    .byte $FF
    .byte $E0
    .byte $05
    .byte $80
    .byte $FF
    .byte $90
    .byte $FF
    .byte $08
    .byte $0C
    .byte $FF
    .byte $0F
    .byte $09
    .byte $0D
    .byte $80
    .byte $02
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $03
    .byte $FF
    .byte $FF
    .byte $00
    .byte $FF
    .byte $FF
    .byte $0F
    .byte $FF
    .byte $0F
    .byte $FF
    .byte $FF
    .byte $10
    .byte $06
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $07
    .byte $00
    .byte $20
    .byte $A0
    .byte $FF
    .byte $FF
    .byte $06
    .byte $FF
    .byte $09
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $0A
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0B
    .byte $FF
    .byte $FF
    .byte $40
    .byte $FF
    .byte $FF
    .byte $07
    .byte $FF
    .byte $0D
    .byte $FF
    .byte $FF
    .byte $50
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $10
    .byte $30
    .byte $B0
    .byte $FF
    .byte $00
    .byte $04
    .byte $02
    .byte $06
    .byte $0A
    .byte $0E
    .byte $80
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $20
    .byte $FF
    .byte $08
    .byte $09
    .byte $80
    .byte $10
    .byte $C0
    .byte $50
    .byte $30
    .byte $30
    .byte $F0
    .byte $70
    .byte $90
    .byte $B0
    .byte $D0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $00
    .byte $0A
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $F0

;; Runs the controller now and waits for job X: a BRK makes the IRQ handler run a controller pass at once (the NOP
;; after it is the BRK's skipped byte), then STBKNT waits. It sits in an unused gap of the GCR table page. Interrupts
;; must be enabled.
;; In: X = the job
;; Out: A = the job's result code
STBCTL:
    BRK
    NOP

;; Waits until job X's queue byte has bit 7 clear.
;; In: X = the job
;; Out: A = the job's result code
STBKNT:
    LDA $00,X
    BMI STBKNT
    RTS
    .byte $60
    .byte $FF
    .byte $01
    .byte $0B
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $70
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $F0
    .byte $D0
    .byte $FF
    .byte $01
    .byte $05
    .byte $03
    .byte $07
    .byte $0B
    .byte $FF
    .byte $90
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $A0
    .byte $FF
    .byte $0C
    .byte $0D
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $40
    .byte $60
    .byte $E0
    .byte $FF
    .byte $04
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $E0
    .byte $FF
    .byte $05
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $50
    .byte $70

;; Decoding table for the first code of a group, indexed by the whole first GCR byte (its top 5 bits): the nibble in
;; the high half.
GCRTB1:
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $80
    .byte $FF
    .byte $00
    .byte $00
    .byte $10
    .byte $40
    .byte $FF
    .byte $20
    .byte $C0
    .byte $60
    .byte $40
    .byte $A0
    .byte $50
    .byte $E0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $02
    .byte $20
    .byte $08
    .byte $30
    .byte $30
    .byte $30
    .byte $00
    .byte $F0
    .byte $FF
    .byte $60
    .byte $01
    .byte $70
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $90
    .byte $03
    .byte $A0
    .byte $0C
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $04
    .byte $D0
    .byte $FF
    .byte $E0
    .byte $05
    .byte $80
    .byte $FF
    .byte $90
    .byte $FF
    .byte $08
    .byte $0C
    .byte $FF
    .byte $0F
    .byte $09
    .byte $0D
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $10
    .byte $10
    .byte $10
    .byte $10
    .byte $10
    .byte $10
    .byte $10
    .byte $10
    .byte $A0
    .byte $FF
    .byte $FF
    .byte $06
    .byte $FF
    .byte $09
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $C0
    .byte $40
    .byte $40
    .byte $40
    .byte $40
    .byte $40
    .byte $40
    .byte $40
    .byte $40
    .byte $50
    .byte $50
    .byte $50
    .byte $50
    .byte $50
    .byte $50
    .byte $50
    .byte $50
    .byte $B0
    .byte $FF
    .byte $00
    .byte $04
    .byte $02
    .byte $06
    .byte $0A
    .byte $0E
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $80
    .byte $20
    .byte $20
    .byte $20
    .byte $20
    .byte $20
    .byte $20
    .byte $20
    .byte $20
    .byte $30
    .byte $30
    .byte $30
    .byte $30
    .byte $30
    .byte $30
    .byte $30
    .byte $30
    .byte $FF
    .byte $FF
    .byte $00
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $F0
    .byte $60
    .byte $60
    .byte $60
    .byte $60
    .byte $60
    .byte $60
    .byte $60
    .byte $60
    .byte $70
    .byte $70
    .byte $70
    .byte $70
    .byte $70
    .byte $70
    .byte $70
    .byte $70
    .byte $D0
    .byte $FF
    .byte $01
    .byte $05
    .byte $03
    .byte $07
    .byte $0B
    .byte $FF
    .byte $90
    .byte $90
    .byte $90
    .byte $90
    .byte $90
    .byte $90
    .byte $90
    .byte $90
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $A0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $B0
    .byte $E0
    .byte $FF
    .byte $04
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $D0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $E0
    .byte $05
    .byte $05
    .byte $05
    .byte $05
    .byte $05
    .byte $05
    .byte $50
    .byte $70

;; Decoding table for the third code, indexed by the whole second GCR byte (bits 1-5): the nibble in the high half.
GCRTB2:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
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
    .byte $80
    .byte $00
    .byte $00
    .byte $10
    .byte $10
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $C0
    .byte $40
    .byte $40
    .byte $50
    .byte $50
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $20
    .byte $20
    .byte $30
    .byte $30
    .byte $FF
    .byte $FF
    .byte $F0
    .byte $F0
    .byte $60
    .byte $60
    .byte $70
    .byte $70
    .byte $FF
    .byte $FF
    .byte $90
    .byte $90
    .byte $A0
    .byte $A0
    .byte $B0
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $D0
    .byte $E0
    .byte $E0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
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
    .byte $80
    .byte $00
    .byte $00
    .byte $10
    .byte $10
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $C0
    .byte $40
    .byte $40
    .byte $50
    .byte $50
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $20
    .byte $20
    .byte $30
    .byte $30
    .byte $FF
    .byte $FF
    .byte $F0
    .byte $F0
    .byte $60
    .byte $60
    .byte $70
    .byte $70
    .byte $FF
    .byte $FF
    .byte $90
    .byte $90
    .byte $A0
    .byte $A0
    .byte $B0
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $D0
    .byte $E0
    .byte $E0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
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
    .byte $80
    .byte $00
    .byte $00
    .byte $10
    .byte $10
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $C0
    .byte $40
    .byte $40
    .byte $50
    .byte $50
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $20
    .byte $20
    .byte $30
    .byte $30
    .byte $FF
    .byte $FF
    .byte $F0
    .byte $F0
    .byte $60
    .byte $60
    .byte $70
    .byte $70
    .byte $FF
    .byte $FF
    .byte $90
    .byte $90
    .byte $A0
    .byte $A0
    .byte $B0
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $D0
    .byte $E0
    .byte $E0
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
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
    .byte $80
    .byte $00
    .byte $00
    .byte $10
    .byte $10
    .byte $FF
    .byte $FF
    .byte $C0
    .byte $C0
    .byte $40
    .byte $40
    .byte $50
    .byte $50
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $20
    .byte $20
    .byte $30
    .byte $30
    .byte $FF
    .byte $FF
    .byte $F0
    .byte $F0
    .byte $60
    .byte $60
    .byte $70
    .byte $70
    .byte $FF
    .byte $FF
    .byte $90
    .byte $90
    .byte $A0
    .byte $A0
    .byte $B0
    .byte $B0
    .byte $FF
    .byte $FF
    .byte $D0
    .byte $D0
    .byte $E0
    .byte $E0
    .byte $FF
    .byte $FF

;; Decoding table for the sixth code, indexed by the whole fourth GCR byte (bits 2-6): the nibble in the low half.
GCRTB3:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $08
    .byte $08
    .byte $08
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $01
    .byte $01
    .byte $01
    .byte $01
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0C
    .byte $0C
    .byte $0C
    .byte $0C
    .byte $04
    .byte $04
    .byte $04
    .byte $04
    .byte $05
    .byte $05
    .byte $05
    .byte $05
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $02
    .byte $02
    .byte $02
    .byte $02
    .byte $03
    .byte $03
    .byte $03
    .byte $03
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0F
    .byte $0F
    .byte $0F
    .byte $0F
    .byte $06
    .byte $06
    .byte $06
    .byte $06
    .byte $07
    .byte $07
    .byte $07
    .byte $07
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $09
    .byte $09
    .byte $09
    .byte $09
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0B
    .byte $0B
    .byte $0B
    .byte $0B
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0D
    .byte $0D
    .byte $0D
    .byte $0D
    .byte $0E
    .byte $0E
    .byte $0E
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $08
    .byte $08
    .byte $08
    .byte $00
    .byte $00
    .byte $00
    .byte $00
    .byte $01
    .byte $01
    .byte $01
    .byte $01
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0C
    .byte $0C
    .byte $0C
    .byte $0C
    .byte $04
    .byte $04
    .byte $04
    .byte $04
    .byte $05
    .byte $05
    .byte $05
    .byte $05
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $02
    .byte $02
    .byte $02
    .byte $02
    .byte $03
    .byte $03
    .byte $03
    .byte $03
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0F
    .byte $0F
    .byte $0F
    .byte $0F
    .byte $06
    .byte $06
    .byte $06
    .byte $06
    .byte $07
    .byte $07
    .byte $07
    .byte $07
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $09
    .byte $09
    .byte $09
    .byte $09
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0A
    .byte $0B
    .byte $0B
    .byte $0B
    .byte $0B
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $0D
    .byte $0D
    .byte $0D
    .byte $0D
    .byte $0E
    .byte $0E
    .byte $0E
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF

;; Decoding table for the eighth code, indexed by the whole fifth GCR byte (its low 5 bits): the nibble in the low
;; half.
GCRTB4:
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $FF
    .byte $08
    .byte $00
    .byte $01
    .byte $FF
    .byte $0C
    .byte $04
    .byte $05
    .byte $FF
    .byte $FF
    .byte $02
    .byte $03
    .byte $FF
    .byte $0F
    .byte $06
    .byte $07
    .byte $FF
    .byte $09
    .byte $0A
    .byte $0B
    .byte $FF
    .byte $0D
    .byte $0E
    .byte $FF
