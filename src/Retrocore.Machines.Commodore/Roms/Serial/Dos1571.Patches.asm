; COMMODORE 1571 DOS 3.0: THE PATCHES ($A40D-$C0FF)

; The second side's BAM, the patches the old code calls, -05's patches, the jump table at $BF00, and at $C000 the
; checksum, the copyright and -05's controller patches.

;; Formats a double-sided GCR disk with the 1571's own controller: sets MAXTRK to 71, then gives buffer 3 the format
;; job $F0 for side 0 (FMTSID = 0), reads back track 1 sector 0 (four tries), formats side 1 (FMTSID = 1) and reads
;; back track 36 sector 0 (four tries). Called by PTCH28 (NEW in 1571 mode) and PTCH42 (the burst format). On a
;; failure it clears JOBRTN and, unless JOBRTN had bit 7 set, reports the error through ERROR with X = 0.
;; Out: A = the last job's result, carry = set for an error
JFORMAT:
    LDA #71
    STA MAXTRK
    LDA #3
    JSR SETH
    LDX #3
    LDA #0
    STA FMTSID
    LDA #$F0
    STA TSTTRK
    STA JOBS,X
    JSR STBCTL
    CMP #2
    BCS JFORMAT_FAILED
    LDY #3
JFORMAT_READ_SIDE0:
    LDA #1
    STA HDRS+6
    LDA #0
    STA HDRS+7
    LDA #$80
    STA JOBS,X
    JSR STBCTL
    CMP #2
    BCC JFORMAT_SIDE1
    DEY
    BPL JFORMAT_READ_SIDE0
    BCS JFORMAT_FAILED
JFORMAT_SIDE1:
    LDA #1
    STA FMTSID
    LDA #$F0
    STA TSTTRK
    STA JOBS,X
    JSR STBCTL
    CMP #2
    BCS JFORMAT_FAILED
    LDY #3
JFORMAT_READ_SIDE1:
    LDA #36
    STA HDRS+6
    LDA #0
    STA HDRS+7
    LDA #$80
    STA JOBS,X
    JSR STBCTL
    CMP #2
    BCS JFORMAT_RETRY_SIDE1
    RTS
JFORMAT_RETRY_SIDE1:
    DEY
    BPL JFORMAT_READ_SIDE1
JFORMAT_FAILED:
    LDX #0
    BIT JOBRTN
    STX JOBRTN
    BPL JFORMAT_REPORT_ERROR
    RTS
JFORMAT_REPORT_ERROR:
    JMP ERROR

;; A shorter delay than JSLOWD, five rounds of its loop, about 22 microseconds at 2 MHz with the call; JTALK calls it
;; after each bit.
;; Out: A = X
JSLOWER:
    TXA
    LDX #5
    BNE JSLOWD+3

;; Waits about 40 microseconds at 2 MHz (thirteen rounds of a DEX loop with the call and return): the 1571-mode
;; counterpart of SLOWD, used for the slow serial bus and after switching clock speeds.
;; Out: A = X
JSLOWD:
    TXA
    LDX #$0D
JSLOWD_WAIT:
    DEX
    BNE JSLOWD_WAIT
    TAX
    RTS

;; Saves BMPNT in SAVBM.
SAV_PNT:
    LDA BMPNT
    STA SAVBM
    LDA BMPNT+1
    STA SAVBM+1
    RTS

;; Restores BMPNT from SAVBM.
RES_PNT:
    LDA SAVBM
    STA BMPNT
    LDA SAVBM+1
    STA BMPNT+1
    RTS

;; Prepares a side 1 track (36-70) for allocation and returns its free count: reports DRIVE NOT READY through CMDER2
;; if NODRV is set for the drive, reads the BAM if it is not in memory, and fetches TRACK's count from the side 1
;; count table at $DD-$FF of the BAM sector. -03 reported the error through CMDER3 and also wrote the BAM at once when
;; WBAM was 0 (or set its pending bit otherwise); -05 skips that, since side 1's map is always in memory. The 17 bytes
;; after it are $FF in -03 and the programmer's name in ASCII in -05.
;; In: TRACK = a track above 35, DRVNUM = the drive
;; Out: A = TRACK's free blocks, zero = set for none
SET_BM:
    LDX DRVNUM
    LDA a:NODRV,X
    BEQ SET_BM_READ_BAM
    LDA #NODRIV
.if REVISION = 3
    JSR CMDER3
SET_BM_READ_BAM:
    JSR BAM2X
    JSR REDBAM
    LDA WBAM
.else
    JSR CMDER2
SET_BM_READ_BAM:
    JSR BAM2X
    JSR REDBAM
    JMP SET_BM_GET_COUNT
.endif
    BEQ SET_BM_WRITE_BAM
    ORA #$80
    STA WBAM
    BNE SET_BM_GET_COUNT
SET_BM_WRITE_BAM:
    JSR WRT_BAM
SET_BM_GET_COUNT:
    JSR SAV_PNT
    JSR WHERE
    LDA TRACK
    SEC
    SBC #36
    TAY
    LDA (BMPNT),Y
    PHA
    JSR RES_PNT
    PLA
    RTS
.if REVISION = 3
    .res 17,$FF
.else
    .byte $44,$41,$56,$49,$44,$20,$47,$2E,$20,$53,$49,$52,$41,$43,$55,$53,$41
.endif

;; Finds TRACK and SECTOR's bit in the side 1 map at BAM_ONE (three bytes a track, located with BMINDX).
;; In: TRACK = a track above 35, SECTOR = the sector
;; Out: A = the map byte, X = the bit's index into BMASK, Y = the byte's offset from BAM_ONE, zero = set if the block
;; is in use
BAM_PT:
    LDA TRACK
    SEC
    SBC #36
    TAY
    LDA SECTOR
    LSR
    LSR
    LSR
    CLC
    ADC BMINDX,Y
    TAY
    LDA SECTOR
    AND #7
    TAX
    LDA OVRBUF+$46,Y
    AND BMASK,X
    PHP
    LDA OVRBUF+$46,Y
    PLP
    RTS

;; Adds one to TRACK's side 1 free count, keeping BMPNT.
;; In: TRACK = a track above 35
DEALL_B:
    JSR SAV_PNT
    JSR WHERE
    LDA TRACK
    SEC
    SBC #36
    TAY
    CLC
    LDA (BMPNT),Y
    ADC #1
    STA (BMPNT),Y
    JMP RES_PNT

;; Subtracts one from TRACK's side 1 free count, keeping BMPNT.
;; In: TRACK = a track above 35
ALLOC_B:
    JSR SAV_PNT
    JSR WHERE
    LDA TRACK
    SEC
    SBC #36
    TAY
    SEC
    LDA (BMPNT),Y
    SBC #1
    STA (BMPNT),Y
    JMP RES_PNT

; Points BMPNT at the side 1 free counts: offset $DD in the BAM's buffer (the BAM channel's entry in BUF1).
; Out: BMPNT = the count table, X = the buffer number
WHERE:
    LDX #BLINDX+7
    LDA BUF0,X
    AND #$0F
    TAX
    LDA BUFIND,X
    STA BMPNT+1
    LDA #$DD
    STA BMPNT
    RTS

;; Checks that TRACK's side 1 free count matches the free bits in its three map bytes, and reports 71 DIR ERROR
;; through CMDER2 if not; keeps TEMP and BMPNT. -05 first rebuilds every side 1 count from the map (PTCH71), so on a
;; double-sided disk the comparison then matches; -03 only saved BMPNT.
;; In: TRACK = a track above 35
;; Out: Y = TRACK minus 36
CHK_BLK:
    LDA TEMP
    PHA
.if REVISION = 3
    LDA TRACK
    SEC
    SBC #36
    TAY
    PHA
    JSR SAV_PNT
.else
    JSR PTCH71
    LDA TRACK
    SEC
    SBC #36
    TAY
    PHA
.endif
    JSR WHERE
    LDA (BMPNT),Y
    PHA
    LDA #0
    STA TEMP
    LDA #>BAM_ONE
    STA BMPNT+1
    LDA BMINDX,Y
    CLC
    ADC #<BAM_ONE
    STA BMPNT
    LDY #2
CHK_BLK_NEXT_BYTE:
    LDX #7
CHK_BLK_NEXT_BIT:
    LDA (BMPNT),Y
    AND BMASK,X
    BEQ CHK_BLK_BIT_DONE
    INC TEMP
CHK_BLK_BIT_DONE:
    DEX
    BPL CHK_BLK_NEXT_BIT
    DEY
    BPL CHK_BLK_NEXT_BYTE
    PLA
    CMP TEMP
    BEQ CHK_BLK_RESTORE
    LDA #DIRERR
    JSR CMDER2
CHK_BLK_RESTORE:
    PLA
    TAY
    PLA
    STA TEMP
    JMP RES_PNT

;; Writes the BAM. In 1541 mode, or with a single-sided disk (MAXTRK below 37), it is DOWRIT of 18/0 alone; otherwise
;; it writes 18/0, then puts the side 1 map from BAM_ONE into the cleared buffer and writes it to track 53 (same
;; sector), then reads 18/0 back, keeping LSTJOB for the buffer.
WRT_BAM:
    LDA POTA1
    AND #$20
    BNE WRT_BAM_CHECK_SIDES
WRT_BAM_SIDE0_ONLY:
    JMP DOWRIT
WRT_BAM_CHECK_SIDES:
    LDA MAXTRK
    CMP #37
    BCC WRT_BAM_SIDE0_ONLY
    LDX JOBNUM
    LDA LSTJOB,X
    PHA
    JSR DOWRIT
    JSR SAV_PNT
    JSR SETBPT
    JSR CLRBAM+3
    LDA JOBNUM
    ASL
    TAX
    LDA #53
    STA HDRS,X
    LDY #104
WRT_BAM_COPY_SIDE1:
    LDA OVRBUF+$46,Y
    STA (BMPNT),Y
    DEY
    BPL WRT_BAM_COPY_SIDE1
    JSR RES_PNT
    JSR DOWRIT
    LDA JOBNUM
    ASL
    TAX
    LDA DIRTRK
    STA HDRS,X
    JSR DOREAD
    PLA
    LDX JOBNUM
    STA LSTJOB,X
    RTS

;; Each side 1 track's offset in BAM_ONE, three bytes a track: 0, 3, ... 102 for tracks 36-70.
BMINDX:
    .byte 0,3,6,9,12,15,18,21,24,27,30,33,36,39,42,45,48,51,54
    .byte 57,60,63,66,69,72,75,78,81,84,87,90,93,96,99,102

;; The & (utility loader) command's start: in 1571 mode it takes the name from position 1 with FILTBL = 1 and sets the
;; drive with ONEDRV; in 1541 mode it parses the command as before (PARSE with $8D). Returns to RTCH18.
PTCH18:
    LDA POTA1
    AND #$20
    BEQ PTCH18_PARSE_1541
    LDY #0
    LDX #0
    LDA #1
    STA FILTBL
    JSR ONEDRV
    JMP RTCH18
PTCH18_PARSE_1541:
    LDA #$8D
    JSR PARSE
    JMP RTCH18

;; The idle loop's command step: runs the waiting command with PARSXQ, turns the fast serial bus back to input with
;; SPINP and clears FASTSR's bit 7 (the fast error report), then returns to RTCH19.
PTCH19:
    JSR PARSXQ
    JSR SPINP
    LDA FASTSR
    AND #$7F
    STA FASTSR
    JMP RTCH19

;; TRNOFF's end: sets ACLTIM to 255 and ACLTIM2 to 6, so the motor runs on for 255 x 6 interrupts before it stops.
PTCH20:
    LDA #255
    STA ACLTIM
    LDA #6
    STA ACLTIM2
    RTS

;; The old (1541) controller's motor handling at END, jumped to with zero clear when the write-protect sense changed:
;; then it sets MTRCNT to 255, starts the motor and sets WPSW (-05 also sets SWAPFG, through PTCH72). Otherwise it
;; counts MTRCNT down and stops the motor when it reaches 0 while DRVST is 0. Returns to RTCH21.
PTCH21:
    BNE PTCH21_DISK_CHANGED
    LDA MTRCNT
    BNE PTCH21_COUNT_DOWN
    BEQ PTCH21_RETURN
PTCH21_DISK_CHANGED:
    LDA #255
    STA MTRCNT
    JSR MOTON
.if REVISION = 3
    LDA #1
    STA WPSW
.else
    JSR PTCH72
    NOP
.endif
    BNE PTCH21_RETURN
PTCH21_COUNT_DOWN:
    DEC MTRCNT
    BNE PTCH21_RETURN
    LDA DRVST
    BNE PTCH21_RETURN
    JSR MOTOFF
PTCH21_RETURN:
    JMP RTCH21

;; The reset's port set-up, reached from PATCH5: VIA 1's port B = $02 and port A = $20 (2 MHz, side 0, fast serial bus
;; in), then PTCH22R.
PTCH22:
    LDA #2
    STA PB
    LDA #$20
    STA PA1
    JMP PTCH22R

;; Reads the BAM for RBM10 (and INITDR). In 1541 mode or with MAXTRK below 37 it reads 18/0 alone. Otherwise, with
;; BMPNT on the job's buffer, it reads the side 1 BAM from track 53 (RTCH70), then 18/0 (RTCH70A), and sets MAXTRK
;; from both. -03 always read track 53; -05 goes through PTCH70, which reads it only when SWAPFG says side 1's map is
;; out of memory.
PTCH23:
    LDA POTA1
    AND #$20
    BNE PTCH23_CHECK_SIDES
PTCH23_READ_SIDE0_ONLY:
    JMP DOREAD
PTCH23_CHECK_SIDES:
    LDA MAXTRK
    CMP #37
    BCC PTCH23_READ_SIDE0_ONLY
    JSR SAV_PNT
    LDA #0
    STA BMPNT
    LDX JOBNUM
    LDA BUFIND,X
    STA BMPNT+1
    LDA #$FF
.if REVISION = 3
    STA JOBRTN
.else
    JMP PTCH70
.endif

;; Reads track 53 (same sector) into the job's buffer, sets DSIDE to $80 if that worked (0 if not) and, if it did,
;; copies its 105 map bytes to BAM_ONE.
RTCH70:
    LDA JOBNUM
    ASL
    TAX
    LDA #53
    STA HDRS,X
    JSR DOREAD
    CMP #2
    ROR
    AND #$80
    EOR #$80
    STA DSIDE
    BPL RTCH70_READ_SIDE0
    LDY #104
RTCH70_COPY_SIDE1:
    LDA (BMPNT),Y
    STA OVRBUF+$46,Y
    DEY
    BPL RTCH70_COPY_SIDE1
RTCH70_READ_SIDE0:
    LDA #$FF
    STA JOBRTN

;; Reads the BAM sector 18/0 with JOBRTN set. On an error it sets MAXTRK to 36 and reports the error through ERROR,
;; ending at REC7. Otherwise MAXTRK becomes 71 when both the BAM's double-sided flag (byte 3, bit 7) and DSIDE are
;; set, else 36. -05 then rebuilds the side 1 counts (PTCH69); -03 only restored BMPNT.
RTCH70A:
    LDA JOBNUM
    ASL
    TAX
    LDA DIRTRK
    STA HDRS,X
    JSR DOREAD
    CMP #2
    BCC RTCH70A_SET_LIMIT
    TAX
    LDA #36
    STA MAXTRK
    JSR RES_PNT
    TXA
    JSR ERROR
    JMP REC7
RTCH70A_SET_LIMIT:
    LDY #3
    LDA (BMPNT),Y
    AND DSIDE
    BMI RTCH70A_DOUBLE_SIDED
    LDA #36
    .byte SKIP2
RTCH70A_DOUBLE_SIDED:
    LDA #71
    STA MAXTRK
.if REVISION = 3
    JMP RES_PNT
.else
    JMP PTCH69
.endif

;; Initialize's seek to the directory track (IT30): runs the seek job with DOJOB, and in 1571 mode, if it worked,
;; seeks track 53 too with MAXTRK at 71 and JOBRTN set; if that works and finds the same disk ID, MAXTRK stays 71,
;; else it is 36. It restores HEADER's ID and the job's track to DIRTRK. -03 ran the second seek with DOJOB; -05 uses
;; PTCH64, a sector seek started directly.
;; Out: A = the first seek's result
PTCH24:
    JSR DOJOB
    PHA
    CMP #2
    BCS PTCH24_RETURN
    LDA POTA1
    AND #$20
    BEQ PTCH24_RETURN
    LDA #71
    STA MAXTRK
    LDA #$FF
    STA JOBRTN
    LDA HEADER
    PHA
    LDA HEADER+1
    PHA
    LDA JOBNUM
    ASL
    TAX
    LDA #53
    STA HDRS,X
    LDA #SEEK
.if REVISION = 3
    JSR DOJOB
.else
    JSR PTCH64
.endif
    CMP #2
    PLA
    TAY
    PLA
    TAX
    BCS PTCH24_SINGLE_SIDED
    CPX HEADER
    BNE PTCH24_SINGLE_SIDED
    CPY HEADER+1
    BNE PTCH24_SINGLE_SIDED
    LDA #71
    .byte SKIP2
PTCH24_SINGLE_SIDED:
    LDA #36
    STA MAXTRK
    STY HEADER+1
    STX HEADER
    LDA JOBNUM
    ASL
    TAX
    LDA DIRTRK
    STA HDRS,X
PTCH24_RETURN:
    PLA
    RTS

;; CLRBAM's start: sets the BAM pointer with SETBPT and, in 1571 mode, clears the 105 bytes of BAM_ONE; returns to
;; RTCH25.
PTCH25:
    JSR SETBPT
    LDA POTA1
    AND #%00100000
    BEQ PTCH25_RETURN
    LDA #0
    LDY #104
PTCH25_CLEAR_SIDE1:
    STA OVRBUF+$46,Y
    DEY
    BPL PTCH25_CLEAR_SIDE1
PTCH25_RETURN:
    JMP RTCH25

;; MAXSEC's start: in 1571 mode a track above 35 is folded to its side 0 equivalent (minus 35) before the zone search.
;; In: A = the track
;; Out: A = the track on side 0, X = NZONES
PTCH26:
    PHA
    LDA POTA1
    AND #%00100000
    BEQ PTCH26_1541_MODE
    PLA
    CMP #36
    BCC PTCH26_GET_ZONES
    SBC #35
    .byte SKIP1
PTCH26_1541_MODE:
    PLA
PTCH26_GET_ZONES:
    LDX NZONES
    RTS

;; NEW's BAM set-up: clears the BAM (CLRBAM) and sets MAXTRK to 36 in 1541 mode or 71 in 1571 mode; returns to RTCH27.
PTCH27:
    JSR CLRBAM
    LDA POTA1
    AND #%00100000
    BNE PTCH27_DOUBLE_SIDED
    LDA #36
    .byte SKIP2
PTCH27_DOUBLE_SIDED:
    LDA #71
    STA MAXTRK
    JMP RTCH27

;; Chooses the format routine: FORMAT (the 1541's, run as an execute job in buffer 3) in 1541 mode, JFORMAT in 1571
;; mode.
PTCH28:
    LDA POTA1
    AND #%00100000
    BNE PTCH28_1571_MODE
    JMP FORMAT
PTCH28_1571_MODE:
    JMP JFORMAT

;; The end of the reset (from SETERR): switches to 1 MHz, waits, stops the CIA's interrupts and timers, loads timer A
;; with 6 (the fast serial bus's clock) and starts it, turns the fast bus to input with SPINP, and ends through
;; TSTATN.
PTCH29:
    LDA PA1
    AND #%11011111
    STA PA1
    JSR JSLOWD
    LDA #$7F
    STA ICR
    LDA #8
    STA CRA
    STA CRA+1
    LDA #0
    STA TIMA_H
    LDA #6
    STA TIMA_L
    LDA #1
    STA CRA
    JSR SPINP
    JMP TSTATN

;; Serves ATN with the routine for the clock speed: JATNSRV at 2 MHz, ATNSRV at 1 MHz. -05 reads the speed through
;; PTCH57, which also clears VIA 1's port A interrupt flag; -03 read POTA1 alone.
PTCH30:
.if REVISION = 3
    LDA POTA1
.else
    JSR PTCH57
.endif
    AND #%00100000
    BEQ PTCH30_1541_MODE
    JMP JATNSRV
PTCH30_1541_MODE:
    JMP ATNSRV

;; DIAGOK's start: disables interrupts and sets the stack pointer to TOPWRT, then RTCH31.
PTCH31:
    SEI
    LDX #TOPWRT
    TXS
    JMP RTCH31

;; Builds a new BAM (NEW, and validate in -03): tests the speed and goes on into PTCH32A.
PTCH32:
    LDA POTA1
    AND #$20

;; Builds the BAM for the disk's sides. In 1541 mode or with a single-sided disk it clears the double-sided flag (BAM
;; byte 3) and goes to NEWMAP. Otherwise it fills BAM_ONE with free bits for tracks 36-70, leaving track 53 allocated,
;; builds side 0 with NEWMAP, sets byte 3 to $80, copies the sectors per track from NUM_SEC into the side 1 counts at
;; $DD-$FF, sets track 53's count to 0 and ends at NFCALC.
;; In: zero = set for 1541 mode
PTCH32A:
    BNE PTCH32A_CHECK_SIDES
PTCH32A_SINGLE_SIDED:
    LDY #3
    LDA #0
    STA (BMPNT),Y
    JMP NEWMAP
PTCH32A_CHECK_SIDES:
    LDA MAXTRK
    CMP #37
    BCC PTCH32A_SINGLE_SIDED
    LDY #1
    LDX #0
PTCH32A_NEXT_TRACK:
    CPY #18
    BEQ PTCH32A_TRACK_DONE
    TXA
    PHA
    LDA #0
    STA T0
    STA T1
    STA T2
    LDA NUM_SEC-1,Y
    TAX
PTCH32A_SET_BIT:
    SEC
    ROL T0
    ROL T1
    ROL T2
    DEX
    BNE PTCH32A_SET_BIT
    PLA
    TAX
    LDA T0
    STA OVRBUF+$46,X
    LDA T1
    STA OVRBUF+$46+1,X
    LDA T2
    STA OVRBUF+$46+2,X
    INX
    INX
    INX
    CPX #$33
    BNE PTCH32A_TRACK_DONE
    INX
    INX
    INX
    INY
PTCH32A_TRACK_DONE:
    INY
    CPY #36
    BCC PTCH32A_NEXT_TRACK
    JSR NEWMAP
    LDY #3
    LDA #$80
    STA (BMPNT),Y
    LDY #$FF
    LDX #34
PTCH32A_COPY_COUNTS:
    LDA NUM_SEC,X
    STA (BMPNT),Y
    DEY
    DEX
    BPL PTCH32A_COPY_COUNTS
    LDY #$EE
    LDA #0
    STA (BMPNT),Y
    JMP NFCALC

;; FRETS for a double-sided disk: in 1541 mode or below track 36 it frees the block as before (FREUSE, FRETS2).
;; Otherwise it sets the block's bit in BAM_ONE, marks the BAM dirty, adds one to the track's count and, except on
;; track 53, adds one to the disk's free total at FRE20.
;; In: TRACK = the track, SECTOR = the sector
;; Out: carry = set when the block was already free (when it frees the block the carry means nothing)
PTCH33:
    LDA POTA1
    AND #$20
    BNE PTCH33_CHECK_TRACK
PTCH33_SIDE0:
    JSR FREUSE
    JMP FRETS2
PTCH33_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH33_SIDE0
    JSR SET_BM
    JSR BAM_PT
    BNE PTCH33_ALREADY_FREE
    ORA BMASK,X
    STA OVRBUF+$46,Y
    JSR DTYBAM
    JSR DEALL_B
    LDA TRACK
    CMP #53
    BEQ PTCH33_RETURN
    LDA DRVNUM
    ASL
    TAX
    JMP FRE20
PTCH33_ALREADY_FREE:
    SEC
PTCH33_RETURN:
    RTS

;; USEDTS for a double-sided disk: in 1541 mode or below track 36 it goes on as before (FREUSE, RTCH34). Otherwise, if
;; the block is free, it clears its bit in BAM_ONE, marks the BAM dirty, subtracts one from the track's count and,
;; except on track 53, from the disk's free total at USE30.
;; In: TRACK = the track, SECTOR = the sector
PTCH34:
    LDA POTA1
    AND #$20
    BNE PTCH34_CHECK_TRACK
PTCH34_SIDE0:
    JSR FREUSE
    JMP RTCH34
PTCH34_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH34_SIDE0
    JSR SET_BM
    JSR BAM_PT
    BEQ PTCH34_RETURN
    EOR BMASK,X
    STA OVRBUF+$46,Y
    JSR DTYBAM
    JSR ALLOC_B
    LDA TRACK
    CMP #53
    BEQ PTCH34_RETURN
    LDA DRVNUM
    ASL
    TAX
    JMP USE30
PTCH34_RETURN:
    RTS

;; GETSEC for side 1: in 1541 mode or below track 36 it goes on as before (SETBAM, RTCH35). Otherwise it checks the
;; track's count (CHK_BLK), sets LSTSEC to the track's sector count and searches up from SECTOR for a free block.
;; In: TRACK = the track, SECTOR = the first sector to try
;; Out: SECTOR = the free sector, zero = set for none found
PTCH35:
    LDA POTA1
    AND #$20
    BNE PTCH35_CHECK_TRACK
PTCH35_SIDE0:
    JSR SETBAM
    JMP RTCH35
PTCH35_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH35_SIDE0
    JSR SET_BM
    JSR CHK_BLK
    LDA NUM_SEC,Y
    STA LSTSEC
PTCH35_NEXT_SECTOR:
    LDA SECTOR
    CMP LSTSEC
    BCS PTCH35_NONE_FREE
    JSR BAM_PT
    BNE PTCH35_RETURN
    INC SECTOR
    BNE PTCH35_NEXT_SECTOR
PTCH35_NONE_FREE:
    LDA #0
PTCH35_RETURN:
    RTS

;; NXTDS for side 1: below track 36 or in 1541 mode it goes on at RTCH36. Otherwise it returns 0 for track 53 and the
;; track's free count (SET_BM) for the others, keeping TEMP, at RTCH36A.
;; Out: A = the track's free blocks
PTCH36:
    LDA POTA1
    AND #$20
    BNE PTCH36_CHECK_TRACK
PTCH36_SIDE0:
    LDA TEMP
    PHA
    JMP RTCH36
PTCH36_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH36_SIDE0
    CMP #53
    BEQ PTCH36_TRACK53_FULL
    LDA TEMP
    PHA
    JSR SET_BM
    TAY
    PLA
    STA TEMP
    TYA
    JMP RTCH36A
PTCH36_TRACK53_FULL:
    LDA #0
    JMP RTCH36A

;; The interleave search's track step (ITS1) for side 1: SETBAM and RTCH37 below track 36 or in 1541 mode, otherwise
;; SET_BM and RTCH37A with the track's free count.
PTCH37:
    LDA POTA1
    AND #$20
    BNE PTCH37_CHECK_TRACK
PTCH37_SIDE0:
    JSR SETBAM
    JMP RTCH37
PTCH37_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH37_SIDE0
    JSR SET_BM
    JMP RTCH37A

;; The same as PTCH37 for ITS3: SETBAM and RTCH38, or SET_BM and RTCH38A.
PTCH38:
    LDA POTA1
    AND #$20
    BNE PTCH38_CHECK_TRACK
PTCH38_SIDE0:
    JSR SETBAM
    JMP RTCH38
PTCH38_CHECK_TRACK:
    LDA TRACK
    CMP #36
    BCC PTCH38_SIDE0
    JSR SET_BM
    JMP RTCH38A

;; The block count check for one track (SB20): AVCK in 1541 mode, on a single-sided disk or below track 36; CHK_BLK
;; for side 1's tracks.
PTCH39:
    LDA POTA1
    AND #$20
    BNE PTCH39_CHECK_TRACK
PTCH39_SIDE0:
    JMP AVCK
PTCH39_CHECK_TRACK:
    LDA MAXTRK
    CMP #37
    BCC PTCH39_SIDE0
    LDA TRACK
    CMP #36
    BCC PTCH39_SIDE0
    JMP CHK_BLK

;; Adds the side 1 counts to the free total: stores the low byte in NDBL,X and, in 1571 mode with a double-sided disk,
;; adds the 35 counts at $DD-$FF to NDBL and NDBH.
;; In: A = the side 0 free blocks' low byte, X = the drive
PTCH40:
    STA NDBL,X
    LDA POTA1
    AND #$20
    BEQ PTCH40_RETURN
    LDA MAXTRK
    CMP #37
    BCC PTCH40_RETURN
    JSR SAV_PNT
    JSR WHERE
    LDY #34
    LDA NDBL
PTCH40_ADD_TRACK:
    CLC
    ADC (BMPNT),Y
    STA NDBL
    BCC PTCH40_NEXT_TRACK
    INC NDBH
PTCH40_NEXT_TRACK:
    DEY
    BPL PTCH40_ADD_TRACK
    JMP RES_PNT
PTCH40_RETURN:
    RTS

;; INITP's end: clears the channel's block count (NBKL and NBKH) and its LSTCHR.
;; In: A = 0, X = the channel
PTCH41:
    STA NBKL,X
    STA NBKH,X
    LDA #0
    STA LSTCHR,X
    RTS

;; Formats with JFORMAT for the burst format command, then clears JOBRTN.
;; Out: A = JFORMAT's result, carry = set for an error
PTCH42:
    JSR JFORMAT
    LDY #0
    STY JOBRTN
    RTS
    .res $A99D-*,$FF

;; SCREN1's NODRV clear for the drive, with absolute indexing because NODRV's second byte is $0100 (zero-page indexing
;; would wrap to $00); then RTCH43.
;; In: X = the drive
PTCH43:
    LDA #0
    STA a:NODRV,X
    JMP RTCH43

;; AUTO1's NODRV store, absolute indexed for the same reason; then RTCH44.
;; In: X = the drive, Y = the value
PTCH44:
    TYA
    STA a:NODRV,X
    JMP RTCH44

;; ATN's end, when ATN has gone: A2 at 2 MHz, ATNS20 at 1 MHz.
PTCH45:
    LDA POTA1
    AND #$20
    BEQ PTCH45_1541_MODE
    JMP A2
PTCH45_1541_MODE:
    JMP ATNS20

;; ERROR's start for the fast serial bus: in 1571 mode with FASTSR's bit 7 set (a fast load or burst transfer under
;; way) it clears the bit and goes to CTR_ERR, which hands the error to the host before reporting it; otherwise
;; RTCH46.
;; In: A = the error, X = the job number
PTCH46:
    PHA
    STX JOBNUM
    LDA POTA1
    AND #$20
    BEQ PTCH46_RETURN
    BIT FASTSR
    BPL PTCH46_RETURN
    LDA FASTSR
    AND #$7F
    STA FASTSR
    PLA
    TAX
    JMP CTR_ERR
PTCH46_RETURN:
    JMP RTCH46

;; CMDERR's fast serial part: in 1571 mode with FASTSR's bit 7 set it clears the bit, hands the host status 2 (HANDSK)
;; and closes secondary address 0; then reports the error through CMDER2.
;; In: A = the error
PTCH47:
    PHA
    LDA POTA1
    AND #$20
    BEQ PTCH47_REPORT
    BIT FASTSR
    BPL PTCH47_REPORT
    LDA FASTSR
    AND #$7F
    STA FASTSR
    SEI
    LDX #2
    JSR HANDSK
    LDA #0
    STA SA
    JSR CLOSE
PTCH47_REPORT:
    PLA
    JMP CMDER2

;; CNTINT's DRVST clear, then the PCR2 read it replaced; returns to RTCH48.
PTCH48:
    LDA #0
    STA DRVST
    LDA PCR2
    JMP RTCH48

;; CMDSET's read of the command buffer, which ignores the end of a burst (U0) command: its binary bytes may hold a
;; carriage return.
;; In: Y = the index
;; Out: A = the character at CMDBUF+Y (0 for a U0 command)
PTCH49:
    LDA CMDBUF
    CMP #'U'
    BNE PTCH49_GET_CHAR
    LDA CMDBUF+1
    CMP #'0'
    BEQ PTCH49_RETURN
PTCH49_GET_CHAR:
    LDA CMDBUF,Y
    .byte SKIP2
PTCH49_RETURN:
    LDA #0
    RTS

;; AUTO2's read of NODRV for the drive, absolute indexed.
;; Out: X = DRVNUM, A = the drive's NODRV byte, zero = set for a ready drive
PTCH50:
    LDX DRVNUM
    LDA a:NODRV,X
    RTS

;; INITDR's clear of WPSW and NODRV for the drive, absolute indexed; then RTCH51.
;; In: A = 0, X = the drive
PTCH51:
    STA WPSW,X
    STA a:NODRV,X
    JMP RTCH51

;; SETBAM's read of NODRV for the drive, absolute indexed; then RTCH52.
;; Out: X = DRVNUM, A = the drive's NODRV byte
PTCH52:
    LDX DRVNUM
    LDA a:NODRV,X
    JMP RTCH52

;; Runs a U command's routine: JMP (IP), except for the vector SYSIRQ (UK or U;), which it calls with BRK so the
;; interrupt routine's RTI comes back to the RTS.
PTCH53:
    LDA IP
    CMP #<SYSIRQ
    BNE PTCH53_JUMP
    LDA IP+1
    CMP #>SYSIRQ
    BNE PTCH53_JUMP
    BRK
    NOP
    RTS
PTCH53_JUMP:
    JMP (IP)
.if REVISION = 5

;; New in -05: the buffer steal's test of the job's result; result 15 (no drive) is accepted like success, so the
;; buffer is taken (STL50), while other errors try another channel (RTCH54). -03 accepted results below 2 only.
;; In: A = the job's result
PTCH54:
    CMP #2
    BCC PTCH54_STEAL
    CMP #15
    BEQ PTCH54_STEAL
    JMP RTCH54
PTCH54_STEAL:
    JMP STL50

;; New in -05: the burst GCR format with the LED: sets FTNUM, lights the LED, formats (PTCH42) and turns it off.
;; In: A = the value for FTNUM
;; Out: A = the format's result
PTCH55:
    STA FTNUM
    JSR LED_ON
    JSR PTCH42
    PHA
    JSR LED_OFF
    PLA
    RTS

;; New in -05: the fast load's file type test, the type bits of PATTYP compared with 2 (PRG). -03 compared the whole
;; PATTYP byte, flags included.
;; Out: zero = set for a program file
PTCH56:
    LDA PATTYP
    AND #TYPMSK
    CMP #2
    RTS

;; New in -05: reads POTA1 and also reads PA1, which clears VIA 1's port A interrupt flag.
;; Out: A = POTA1
PTCH57:
    LDA POTA1
    BIT PA1
    RTS

;; New in -05: validate's BAM rebuild: NEWMAP alone in 1541 mode, leaving the double-sided flag as it is, else
;; PTCH32A.
PTCH58:
    LDA POTA1
    AND #$20
    BNE PTCH58_1571_MODE
    JMP NEWMAP
PTCH58_1571_MODE:
    JMP PTCH32A

;; New in -05: starts the EOI timer in JACPTR with 2 in its high byte, 256 microseconds at 2 MHz; -03 stored 1, half
;; that.
PTCH59:
    LDA #2
    STA T1HC1
    RTS

;; New in -05: the MFM write's verify (CMDELE), skipped when VERTOG is set.
;; Out: carry = clear when VERTOG skips the verify; after CMDELE it does not reflect the result
PTCH60:
    LDA VERTOG
    BNE PTCH60_NO_VERIFY
    JMP CMDELE
PTCH60_NO_VERIFY:
    CLC
    RTS

;; New in -05: the U0>V command, verify on or off: U0>V0 clears VERTOG and U0>V1 sets it (1571 mode only, else
;; UTLBAD); any other byte is taken as a device number (DEVS).
;; In: A = the command's letter
PTCH61:
    TAY
    CMP #'V'
    BNE DEVS
    SEI
    LDA POTA1
    AND #$20
    BNE PTCH61_CHECK_SWITCH
PTCH61_BAD:
    JMP UTLBAD
PTCH61_CHECK_SWITCH:
    LDA CMDBUF+4
    CMP #'1'
    BEQ PTCH61_SET_TOGGLE
    CMP #'0'
    BNE PTCH61_BAD
PTCH61_SET_TOGGLE:
    AND #$FF-$30
    STA VERTOG
    CLI
    RTS

;; The U0> command's device number path, the test of -03: compares Y with 4 and goes on at RTCH61.
DEVS:
    CPY #4
    JMP RTCH61

;; New in -05: the GCR write's verify step in JWRIGHT: with VERTOG clear it turns the write job into its verify job
;; (EOR #$30, $90 to $A0) and goes to JSEAK; with VERTOG set it stores 0 (success) and ends the job at JERRR.
;; In: Y = the job's buffer
PTCH62:
    LDA VERTOG
    BNE PTCH62_VERIFY_OFF
    LDA a:JOBS,Y
    .byte SKIP2
PTCH62_VERIFY_OFF:
    LDA #$30
    EOR #$30
    STA a:JOBS,Y
    BNE PTCH62_VERIFY
    JMP JERRR
PTCH62_VERIFY:
    JMP JSEAK

;; New in -05: the end of the query disk format burst command: after the status it sends the sector table (CPMSEK
;; bytes from CMDBUF+11) when SWITCH's bit 5 is set.
PTCH63:
    JSR HSKRD
    LDA #BIT5
    BIT SWITCH
    BEQ PTCH63_RETURN
    LDY #0
PTCH63_SEND_TABLE:
    LDA CMDBUF+11,Y
    STA CTL_DAT
    JSR HSKRD
    INY
    CPY CPMSEK
    BNE PTCH63_SEND_TABLE
PTCH63_RETURN:
    RTS

;; New in -05: runs a sector seek ($B8) for JOBNUM directly through STBCTL.
;; In: A = SEEK
;; Out: A = the result
PTCH64:
    LDX JOBNUM
    ORA #$08
    STA JOBS,X
    JMP STBCTL

;; New in -05: runs the burst command's routine (BURST_DOIT) and ends at ENDCMD; -03 jumped to the routine alone.
PTCH65:
    JSR BURST_DOIT
    JMP ENDCMD

;; Jumps through IP, the burst routine's address.
BURST_DOIT:
    JMP (IP)

;; New in -05: the disk full test in USE20: reports 72 DISK FULL when fewer than 3 blocks are left, then returns.
;; In: A = the drive's NDBL byte
;; Out: A = 1
PTCH66:
    CMP #3
    BCS PTCH66_RETURN
    LDA #DSKFUL
    JSR ERRMSG
PTCH66_RETURN:
    LDA #1
    RTS

;; New in -05: HEXDEC's decimal count with interrupts disabled, so the interrupt routine never runs in decimal mode;
;; goes on at HEX5 with the value in BCD.
;; In: X = the binary value
PTCH67:
    PHP
    SEI
    LDA #0
    SED
PTCH67_COUNT:
    CPX #0
    BEQ PTCH67_DONE
    CLC
    ADC #1
    DEX
    JMP PTCH67_COUNT
PTCH67_DONE:
    PLP
    JMP HEX5

;; New in -05: sends a byte on the fast serial bus with interrupts disabled: writes it to SDR, flips FASTSR's bit 2
;; and waits for ICR's serial port flag.
;; In: A = the byte
PTCH68:
    PHP
    SEI
    STA SDR
    LDA FASTSR
    EOR #4
    STA FASTSR
    LDA #8
PTCH68_WAIT:
    BIT ICR
    BEQ PTCH68_WAIT
    PLP
    RTS

;; New in -05: rebuilds the side 1 free counts at $DD-$FF from BAM_ONE on a double-sided disk, counting each track's
;; free bits; keeps TEMP and TRACK and restores BMPNT.
PTCH69:
    LDA MAXTRK
    CMP #37
    BCC PTCH69_RETURN
    LDA TEMP
    PHA
    LDA TRACK
    PHA
    LDY #0
    STY TRACK
PTCH69_NEXT_TRACK:
    LDA #0
    STA TEMP
    LDA #>BAM_ONE
    STA BMPNT+1
    LDA BMINDX,Y
    CLC
    ADC #<BAM_ONE
    STA BMPNT
    LDY #2
PTCH69_NEXT_BYTE:
    LDX #7
PTCH69_NEXT_BIT:
    LDA (BMPNT),Y
    AND BMASK,X
    BEQ PTCH69_BIT_DONE
    INC TEMP
PTCH69_BIT_DONE:
    DEX
    BPL PTCH69_NEXT_BIT
    DEY
    BPL PTCH69_NEXT_BYTE
    JSR WHERE
    LDA TEMP
    LDY TRACK
    STA (BMPNT),Y
    INC TRACK
    LDY TRACK
    CPY #35
    BCC PTCH69_NEXT_TRACK
    PLA
    STA TRACK
    PLA
    STA TEMP
PTCH69_RETURN:
    JMP RES_PNT

;; New in -05: sets JOBRTN, then reads track 53 (RTCH70) only when SWAPFG is set, clearing it; otherwise sets DSIDE to
;; $80 and goes on at RTCH70A.
;; In: A = $FF
PTCH70:
    STA JOBRTN
    PHA
    LDA SWAPFG
    BEQ PTCH70_SKIP_SIDE1
    LDA #0
    STA SWAPFG
    PLA
    JMP RTCH70
PTCH70_SKIP_SIDE1:
    LDA #$80
    STA DSIDE
    PLA
    JMP RTCH70A

;; New in -05: saves BMPNT and rebuilds the side 1 counts (PTCH69).
PTCH71:
    JSR SAV_PNT
    JSR PTCH69
    JMP SAV_PNT

;; New in -05: sets WPSW and SWAPFG to 1, so the side 1 BAM is read again.
;; Out: A = 1
PTCH72:
    LDA #1
    STA WPSW
    STA SWAPFG
    RTS

;; New in -05: INITDR's BAM read with SWAPFG set, so track 53 is read too (PTCH23).
PTCH73:
    LDA #1
    STA SWAPFG
    JMP PTCH23

;; New in -05: the I command: sets WPSW and SWAPFG, then INITDR.
PTCH74:
    LDA #1
    STA WPSW
    STA SWAPFG
    JMP INITDR
.endif
    .res $BF00-*,$FF
    JMP IRQ
    JMP JIRQ
    JMP LCC
    JMP JLCC
    JMP SETJB
    JMP JSETJB
    JMP ERRR
    JMP JERRR
    JMP KILL
    JMP CONHDR
    JMP SYNC
    JMP JSYNC
    JMP GCRBIN
    JMP JGCRBIN
    JMP CHKBLK
    JMP GET4GB
    JMP JGET4GB
    JMP JSLOWD
    JMP SLOWD
    JMP JSLOWER
    JMP CLRBAM
    JMP CLNBAM
    JMP PARSXQ
    JMP PARSE
    JMP CMDSET
    JMP CMDRST
    JMP PRCMD
    JMP MOTON
    JMP MOTOFF
.if REVISION = 3
    JMP CMDTBB
.else
    LDA CMDTBB
.endif
    JMP DBLBUF
    JMP OPEN
    JMP CLOSE
    JMP ERROR
    JMP FSTLOAD
    JMP SIGNATURE
    JMP CNTINT
    JMP END
    JMP JEND
.if REVISION = 3
    JMP CJUMPL
.else
    LDA CJUMPL
.endif
    .res $BF96-*,$FF
    .word CMDJMP
    .res $C000-*,$FF
.if REVISION = 3
    .byte $42
.else
    .byte $38
    .byte "(C)1985 COMMODORE ELECTRONICS LTD., ALL RIGHTS RESERVED"

;; New in -05: sets the stepper phase in DSKCNT from TMP, then goes on into PTCH0B.
;; In: A = DSKCNT, TMP = the phase
PTCH0A:
    AND #$FF-3
    ORA TMP
    STA DSKCNT

;; New in -05: turns off byte ready's path to the 6502's SO pin (PCR2's bit 1).
PTCH0B:
    LDA PCR2
    AND #$FF-2
    STA PCR2
    RTS

;; New in -05: the zone limits the old controller searches, 41, 31, 25, 18, so tracks 36-40 fall in the 17-sector
;; zone; -03 used TRKNUM's 36.
TRACKN:
    .byte 41,31,25,18

;; New in -05: each track's density bits for DSKCNT, tracks 1-41: $60, $40, $20 and $00 by zone, with six more $00
;; entries than WORKTBL.
WORKTABLE:
    .byte $60,$60,$60,$60,$60,$60,$60,$60,$60,$60
    .byte $60,$60,$60,$60,$60,$60,$60
    .byte $40,$40,$40,$40,$40,$40,$40
    .byte $20,$20,$20,$20,$20,$20
    .byte $00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00

;; New in -05: the burst seek's job set-up: stores the job code in CMD and track 1 in the job's header.
;; In: A = the job code, X = the job
;; Out: A = the job code
PTCH0C:
    STA CMD
    PHA
    LDA #1
    STA HDRS,X
    PLA
    RTS

;; New in -05: erases the track for the MFM format with byte ready on SO and interrupts disabled: JCLEAR, then KILL,
;; then the PCR2 bits back off. -03 called JCLEAR and KILL without enabling SO.
;; In: X = JCLEAR's count
PTCH0D:
    SEI
    LDA PCR2
    ORA #$0E
    STA PCR2
    JSR JCLEAR
    JSR KILL
    LDA PCR2
    AND #$FF-$0E
    STA PCR2
    CLI
    RTS
.endif
    .res $C100-*,$FF
