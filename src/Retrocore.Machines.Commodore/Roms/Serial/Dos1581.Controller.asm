; COMMODORE 1581 DOS: THE DISK CONTROLLER ($C0BE-$DB35)

; The job queue's service, which runs in the interrupt handler: the commands, the track cache of 20 pages, the
; WD177x's reads, writes and format, the motor and the head.

;; One pass of the disk controller, which the IRQ handler calls through JLCC on each tick of timer B and on the BRK of
;; a routine that waits for a job. It looks through the job queue from job NUMJOB down. A job whose sector is in the
;; track cache is served at once, and the search starts again; of the others the last found, the one with the lowest
;; number, is started (START_CTL). With none left it goes to END_CTL, for the timing work. The stack pointer kept in
;; SAVSP lets any part of a job end at once.
;; In: JOBS = the job queue, HDRS = the jobs' tracks and sectors
;; Out: JOBS = the result codes of the jobs served
LCC:
    TSX
    STX SAVSP
    LDA #BIT7
    STA NEXTJOB
    LDY #NUMJOB

;; Looks at job Y: a command has bit 7 set. For an idle job it clears bit 7 of CACHEOFF, the mark that the job's track
;; and sector have been translated.
LCC0:
    LDA a:JOBS,Y
    BMI PRCMD
    LDA a:CACHEOFF,Y
    AND #ALL-BIT7
    STA a:CACHEOFF,Y

;; Goes on to the next job down.
TOP:
    DEY
    BPL LCC0
    LDY NEXTJOB
    BPL START_CTL
    JMP END_CTL

;; A job to do: finds the command's routine number and its steps, translates its track and sector to the disk's, and
;; looks in the track cache. The top bits of CTL_CMD_INFO say which of these a command needs; each is shifted out in
;; turn.
;; In: A = the command, Y = the job
PRCMD:
    STY NEXTJOB
    TAX
    TYA
    ASL
    STA HDRJOB
    LDA CMDINDEX,X
    STA CINDEX
    TAX
    LDA CTL_CMD_INFO,X
    STA INFO
    LDA CTL_CMD_INFO1,X
    STA INFO+1
    JSR JTRANS_TS
    ASL INFO
    BCC PRCMD_NEXT
    JSR TRK_IN_MEM
PRCMD_NEXT:
    LDY NEXTJOB
    JMP TOP

;; Takes the steps that the command's other bits ask for, in order: starts the motor, waits for its speed, reads a
;; header to find the head's track, writes a changed track cache out, steps to the job's track and selects its side.
;; Then it goes to the command's routine. A step that takes time ends the pass, with the job left in the queue for the
;; next one.
START_CTL:
    ASL INFO
    BCC START_CTL_WAIT
    JSR START_MTR
START_CTL_WAIT:
    ASL INFO
    BCC START_CTL_HEADER
    JSR WAIT_MTR
START_CTL_HEADER:
    ASL INFO
    BCC START_CTL_FLUSH
    JSR SEEK
START_CTL_FLUSH:
    ASL INFO
    BCC START_CTL_TRACK
    LDA DIRTY
    BPL START_CTL_TRACK
    LDA CACHETRK
    STA CMDTRK
    CMP DRVTRK
    BNE START_CTL_STEP
    LDA CACHESIDE
    JSR SID_SELECT
    JMP WRTOLD_CTL
START_CTL_TRACK:
    ASL INFO
    BCC START_CTL_SIDE
    LDY HDRJOB
    LDA HDRS2,Y
    STA CMDTRK
    CMP DRVTRK
    BEQ START_CTL_SIDE
START_CTL_STEP:
    LDA DRVST
    ORA #BIT6
    STA DRVST
    JMP END_CTL
START_CTL_SIDE:
    ASL INFO
    BCC START_CTL_RUN
    LDA TCACHESIDE
    JSR SID_SELECT
START_CTL_RUN:
    LDA CINDEX
    ASL
    TAX
    LDA CTL_CMD,X
    STA IP+2
    LDA CTL_CMD+1,X
    STA IP+3
.if REVISION = 1
    JMP (IP+2)
.else
    JMP RUN_CTL
.endif

;; What each command needs, by its routine number: bit 7, its track and sector translated from the DOS's to the
;; disk's; 6, a look in the track cache; 5, the motor; 4, the motor at speed; 3, a header read; 2, a changed track
;; cache written out first; 1, the head moved to the track; 0, the side selected.
CTL_CMD_INFO:
    .byte ALL
    .byte 0
    .byte BIT5+BIT4
    .byte 0
    .byte BIT5
    .byte 0
    .byte BIT5+BIT4+BIT1
    .byte BIT5+BIT4
    .byte ALL
    .byte BIT5+BIT4
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte BIT7543+BIT1+BIT0
    .byte BIT5+BIT4+BIT3+BIT2
    .byte ALL-BIT7-BIT6-BIT2
    .byte ALL-BIT7-BIT6-BIT2
    .byte ALL-BIT7-BIT6
    .byte BIT5+BIT4
    .byte ALL-BIT6-BIT2
    .byte BIT5+BIT4
    .byte 0
    .byte BIT543+BIT1
    .byte BIT7+BIT5+BIT4+BIT1
    .byte ALL
    .byte ALL
    .byte ALL-BIT7
    .byte ALL-BIT7
    .byte BIT5+BIT4
    .byte 0

;; More of it: bit 7, no translation at all. With a look in the track cache: bit 6, no copy between cache and buffer;
;; 5, a write.
CTL_CMD_INFO1:
    .byte 0
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte 0
    .byte BIT5
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte BIT7
    .byte 0
    .byte 0
    .byte BIT6
    .byte BIT6+BIT5
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte 0
    .byte BIT6
    .byte BIT6+BIT5
    .byte BIT6
    .byte BIT6+BIT5
    .byte BIT7
    .byte BIT7

;; The commands' routines, by number.
CTL_CMD:
    .word READ_CTL
    .word RESET_CTL
    .word MOTON_CTL
    .word MOTOFF_CTL
    .word MOTONI_CTL
    .word MOTOFFI_CTL
    .word SEEK_CTL
    .word FORMAT_CTL
    .word WRTSD_CTL
    .word DISKIN_CTL
    .word LEDACTON_CTL
    .word LEDACTOFF_CTL
    .word ERRLEDON_CTL
    .word ERRLEDOFF_CTL
    .word SIDE_CTL
    .word BUFMOVE_CTL
    .word WRTVER_CTL
    .word TRKWRT_CTL
    .word SPREAD_CTL
    .word SPWRT_CTL
    .word PSEEK_CTL
    .word SEEKHD_CTL
    .word SEEKPHD_CTL
    .word RESTORE_CTL
    .word JUMPC_CTL
    .word EXBUF_CTL
    .word FORMATDK_CTL
    .word READ_CTL
    .word WRTSD_CTL
    .word PREAD_CTL
    .word PWRT_CTL
    .word DETWP_CTL
    .word SYNTAXER

;; The routine number of each command, by its code. $20 is SYNTAXER, for the codes that mean nothing.
CMDINDEX:
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $00,$20,$01,$20,$02,$20,$03,$20,$04,$20,$05,$20,$06,$20,$07,$20
    .byte $08,$20,$09,$20,$0A,$20,$0B,$20,$0C,$20,$0D,$20,$0E,$20,$0F,$20
    .byte $10,$20,$11,$20,$12,$20,$13,$20,$14,$20,$1B,$20,$1C,$20,$20,$20
    .byte $15,$20,$1D,$20,$1E,$20,$1F,$20,$16,$20,$20,$20,$20,$20,$20,$20
    .byte $17,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $18,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $19,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
    .byte $1A,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20

;; Command $82: sets the controller up. After a delay of about half a second it empties the track cache, sets the disk
;; layout (PSETDEF, SETDEF), sets timer B for 10 ms, writes the WD177x's commands to memory, and tests its track,
;; sector and data registers with every value but 0. Then it finds out which chip is fitted: it zeroes the 8520's
;; time-of-day clock, which stands still with jumper J1 open, for a WD1772. If it is still 0 a little later, the
;; stepping commands get that chip's bits for a 12 ms step rate. Error $0D: a register didn't hold its value.
RESET_CTL:
    LDY #ALL
    JSR XMS
    LDY #ALL
    JSR XMS
    LDA #BIT7
    STA CACHETRK
    LDA #0
    STA DIRTY
    JSR PSETDEF
    JSR SETDEF
    LDA #$4E
    STA CTLTIMH
    LDA #$20
    STA CTLTIML
    JSR RESETIM
    LDA #$08
    STA WDRESTORE
    LDA #$18
    STA WDSEEK
    LDA #$28
    STA WDSTEP
    LDA #$48
    STA WDSTEPIN
    LDA #$68
    STA WDSTEPOUT
    LDA #$88
    STA WDREADSECTOR
    LDA #$AA
    STA WDWRITESECTOR
    LDA #$C8
    STA WDREADADDRESS
    LDA #$E8
    STA WDREADTRACK
    LDA #$FA
    STA WDWRITETRACK
    LDA #$D0
    STA WDFORCEIRQ
    LDA #18
    STA SETVAL
    LDY #ALL
RESET_CTL_TEST:
    STY WDTRK
    STY WDSEC
    STY WDDAT
    JSR DELAY16
    CPY WDTRK
    BNE RESET_CTL_BAD
    CPY WDSEC
    BNE RESET_CTL_BAD
    CPY WDDAT
    BNE RESET_CTL_BAD
    DEY
    BNE RESET_CTL_TEST
    JSR WDABORT
    LDA #0
    STA TODLSB
    JSR DELAY40
    LDA TODLSB
    BNE RESET_CTL_OK
    INC WDRESTORE
    INC WDSEEK
    INC WDSTEP
    INC WDSTEPIN
    INC WDSTEPOUT
RESET_CTL_OK:
    BNE OKDONE
RESET_CTL_BAD:
    LDA #$0D
    .byte SKIP2

;; Ends a job without error.
OKDONE:
    LDA #0

;; In: A = the result code
DONE:
    JMP ERRR

;; Command $84: the motor on, with its start. The steps in CTL_CMD_INFO have done it all.
MOTON_CTL:
    JMP OKFIN

;; Command $86: the motor off after its delay. Nothing is done here.
MOTOFF_CTL:
    JMP OKDONE

;; Command $88: the motor on, without waiting.
MOTONI_CTL:
    JSR MOTON

;; Ends a job without error, leaving the motor's timing as it is.
OKFIN:
    LDA #0

;; Stores job NEXTJOB's result code and looks through the queue again.
;; In: A = the result code
FIN:
    LDY NEXTJOB
    STA a:JOBS,Y
    LDA #BIT7
    STA NEXTJOB
    LDY #NUMJOB
    JMP ERRET

;; Command $8A: the motor off at once.
MOTOFFI_CTL:
    JSR MOTOFF
    JMP OKFIN

;; Command $8C: the head to a track of the disk. It ends when the head is there.
SEEK_CTL:
    LDA CMDTRK
    CMP DRVTRK
    BEQ SEEK_CTL_THERE
    JMP END_CTL
SEEK_CTL_THERE:
    JMP OKDONE

;; Command $8E: formats one side of the track where the head is, and verifies it. Error 6: the chip was given a byte
;; too late.
FORMAT_CTL:
    JSR CACHEIP
    JSR FMTRK
    BCS FORMAT_CTL_LATE
    JSR GETWDSTAT
    BNE FORMAT_CTL_ERROR
    JSR CACHEIP
    JSR FMTVER_CTL
    LDA #1
    .byte SKIP2
FORMAT_CTL_LATE:
    LDA #6
FORMAT_CTL_ERROR:
    JMP ERRR

;; Writes a whole track in the MFM format: 32 bytes of gap, then for each sector 12 zeros, the header (three sync
;; marks, $FE, the track, the side, the sector, the size code and the CRC), 22 bytes of gap, 12 zeros, and the data
;; (three sync marks, $FB, the bytes and the CRC), followed by GAP3 bytes of gap. In a track write the WD177x writes a
;; sync mark for $F5 and the two bytes of the CRC for $F7. Each loop waits for the chip to ask for a byte.
;; In: CMDTRK = the track, TCACHESIDE = the side number for the headers, PSECTORSIZ = the size code, PSTARTSEC = the
;; first
;; sector, PNUMSEC = the count, FILLBYTE = the data byte, or $F5 for the bytes at IP+4
;; Out: carry = set when the chip stopped too early
FMTRK:
    LDA CMDTRK
    STA WDTRK
    JSR PRECMP
    LDA PSTARTSEC
    STA TMP+1
    LDA PNUMSEC
    STA TMP+2
    LDA WDWRITETRACK
    JSR WDBUSY
    LDX #32

;; The gap after the index hole.
CMD7:
    LDA WDSTAT
    AND #3
    LSR

V6:
    BCC V1
    BEQ CMD7
    LDA #$4E
    STA WDDAT
    DEX
    BNE CMD7

;; A sector: the zeros before the header.
MAIN7:
    LDX #12

CMD70:
    LDA WDSTAT
    AND #3
    LSR
    BCC V1
    BEQ CMD70
    LDA #0
    STA WDDAT
    DEX
    BNE CMD70
    LDX #3

;; The header's sync marks.
CMD71:
    LDA WDSTAT
    AND #3
    LSR

V1:
    BCC V2
    BEQ CMD71
    LDA #$F5
    STA WDDAT
    DEX
    BNE CMD71
    NOP

;; Its address mark.
CMD7N:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7N
    LDA #$FE
    STA WDDAT
    NOP

;; The track.
CMD7F:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7F
    LDA WDTRK
    STA WDDAT

;; The side.
CMD7E:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7E
    LDA TCACHESIDE
    STA WDDAT
    NOP

;; The sector.
CMD7D:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7D
    LDA TMP+1
    STA WDDAT
    NOP

;; The size code.
CMD7C:
    LDA WDSTAT
    AND #3
    LSR

V2:
    BCC V3
    BEQ CMD7C
    LDA PSECTORSIZ
    STA WDDAT
    NOP

;; The header's CRC.
CMD7B:
    LDA WDSTAT
    AND #3
    LSR
    BCC V3
    BEQ CMD7B
    LDA #$F7
    STA WDDAT
    LDX #22

;; The gap between header and data.
CMD72:
    LDA WDSTAT
    AND #3
    LSR
    BCC V3
    BEQ CMD72
    LDA #$4E
    STA WDDAT
    DEX
    BNE CMD72
    LDX #12

;; The zeros before the data.
CMD73:
    LDA WDSTAT
    AND #3
    LSR

V3:
    BCC V4
    BEQ CMD73
    LDA #0
    STA WDDAT
    DEX
    BNE CMD73
    LDX #3

;; The data's sync marks.
CMD74:
    LDA WDSTAT
    AND #3
    LSR
    BCC V4
    BEQ CMD74
    LDA #$F5
    STA WDDAT
    DEX
    BNE CMD74
    NOP

;; Its address mark. The size code is also the count of 256-byte pages, but for code 3, which is four.
CMD7A:
    LDA WDSTAT
    AND #3
    LSR
    BCC V4
    BEQ CMD7A
    LDA #$FB
    STA WDDAT
    LDY PSECTORSIZ
    CPY #3
    BNE CMD750
    INY

;; The data.
CMD750:
    LDA WDSTAT
    AND #3
    LSR

V4:
    BCC V5
    BEQ CMD750
    LDA FILLBYTE
    CMP #$F5
    BNE V4_WRITE
    STY YREG
    LDY #0
    LDA (IP+4),Y
    LDY YREG
V4_WRITE:
    STA WDDAT
    INC IP+4
    BNE CMD750
    INC IP+5
    DEY
    BNE CMD750

;; The data's CRC.
CMD7FF:
    LDA WDSTAT
    AND #3
    LSR
    BCC V5
    BEQ CMD7FF
    LDA #$F7
    STA WDDAT
    LDX GAP3
    NOP

;; The gap after the sector.
CMD7FE:
    LDA WDSTAT
    AND #3
    LSR
    BCC V5
    BEQ CMD7FE
    LDA #$4E
    STA WDDAT
    DEX
    BNE CMD7FE
    DEC TMP+2
    BEQ FINMFM
    INC TMP+1
    JMP MAIN7
    NOP

;; Fills the rest of the track with gap bytes until the chip stops.
FINMFM:
    LDA WDSTAT
    AND #3
    LSR
    BCC VFIN
    BEQ FINMFM
    CLC
    LDA #$4E
    STA WDDAT
    BNE FINMFM

VFIN:
    JSR WDUNBUSY
    CLC
    .byte $24

V5:
    SEC
    RTS

;; Command $94: the activity LED on.
LEDACTON_CTL:
    LDA LEDPRINT
    ORA #ACT_LED
    STA LEDPRINT
    JMP OKFIN

;; Command $96: the activity LED off.
LEDACTOFF_CTL:
    LDA LEDPRINT
    AND #ALL-ACT_LED
    STA LEDPRINT
    JMP OKFIN

;; Command $98: the power LED blinks for an error.
ERRLEDON_CTL:
    LDA LEDPRINT
    ORA #PWR_LED
    STA LEDPRINT
    JMP OKFIN

;; Command $9A: the end of the blinking.
ERRLEDOFF_CTL:
    LDA LEDPRINT
    AND #ALL-PWR_LED
    STA LEDPRINT
    JMP OKFIN

;; Command $9C: selects the side in SIDS.
SIDE_CTL:
    LDY NEXTJOB
    LDA SIDS,Y
    AND #BIT0
    STA CACHESIDE
    BNE SIDE_CTL_1
    LDA #0
    .byte SKIP2
SIDE_CTL_1:
    LDA #SIDE_SEL
    STA CTMP
    LDA PA
    AND #ALL-SIDE_SEL
    ORA CTMP
    STA PA
    JMP OKFIN

;; Command $9E: copies pages between the job's buffer and the track cache. The first byte of HDRS is the page in the
;; cache. The second holds the direction in bit 7 (set for buffer to cache), "changed" in bit 6 and the page count in
;; bits 4-0. A copy to the cache also takes the cache's track and side from HDRS2 and SIDS.
BUFMOVE_CTL:
    LDY HDRJOB
    LDA a:HDRS+1,Y
    STA TMP+1
    BIT TMP+1
    BPL BUFMOVE_CTL_FROM
    LDA HDRS2,Y
    STA CACHETRK
    LDY NEXTJOB
    LDA SIDS,Y
    STA CACHESIDE
    JSR BUFCACHE
    JMP OKDONE
BUFMOVE_CTL_FROM:
    JSR CACHEBUF
    JMP OKDONE

;; Command $A2: writes a changed track cache out. START_CTL has done it by the time this runs.
TRKWRT_CTL:
    JMP OKDONE
.if REVISION = 2

;; Runs the command's routine with interrupts masked, for START_CTL. Our name: 318045-01 jumps straight there.
RUN_CTL:
    SEI
    JMP (IP+2)
.endif
    .res $C600-*,$FF

;; Writes the whole track cache to the disk, and goes on to verify it. It starts with the sector after the one whose
;; header passed last, so that no turn of the disk is lost. The NOPs probably give the chip time to take the sector
;; number.
WRTOLD_CTL:
    JSR SEEK
    LDA CACHETRK
    CMP HEADER
    BEQ WRTOLD_CTL_ON_TRACK
    JMP WRONGTRK
WRTOLD_CTL_ON_TRACK:
    STA WDTRK
    JSR PRECMP
    JSR CACHEIP
    LDA PNUMSEC
    STA TMP+2
    LDA HEADER+2
    TAX
    CMP PENDSEC
    PHP
    BNE WRTOLD_CTL_PAGE
    LDA PSTARTSEC
    TAX
    SEC
    SBC #1
WRTOLD_CTL_PAGE:
    SEC
    SBC PSTARTSEC
    CLC
    ADC #1
    LDY PSECTORSIZ
WRTOLD_CTL_SCALE:
    DEY
    BEQ WRTOLD_CTL_POINT
    ASL
    BCC WRTOLD_CTL_SCALE
WRTOLD_CTL_POINT:
    JSR CHKCACHE
    TXA
    PLP
    BEQ WRTOLD_CTL_FIRST
    CLC
    ADC #1
    BNE WRTOLD_CTL_START
WRTOLD_CTL_FIRST:
    LDA PSTARTSEC
WRTOLD_CTL_START:
    STA WDSEC
.repeat 20
    NOP
.endrepeat
WRTOLD_CTL_SECTOR:
    LDA WDWRITESECTOR
    JSR WDBUSY
    LDY PSECTORSIZ
    CPY #3
    BNE WRTOLD_CTL_BYTE
    INY
WRTOLD_CTL_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC WRTOLD_CTL_END
    BEQ WRTOLD_CTL_BYTE
    STY YREG
    LDY #0
    LDA (IP+4),Y
    STA WDDAT
    LDY YREG
    INC IP+4
    BNE WRTOLD_CTL_BYTE
    INC IP+5
    DEY
    BNE WRTOLD_CTL_BYTE
    JSR GETWDSTAT
    BNE WRTOLD_CTL_END
    DEC TMP+2
    BEQ WRTOLD_CTL_END
    LDA WDSEC
    INC WDSEC
.repeat 20
    NOP
.endrepeat
    CMP PENDSEC
    BNE WRTOLD_CTL_SECTOR
    LDA CACHE+1
    STA IP+5
    LDA PSTARTSEC
    STA WDSEC
.repeat 20
    NOP
.endrepeat
    JMP WRTOLD_CTL_SECTOR
WRTOLD_CTL_END:
    JSR GETWDSTAT
    BEQ WRTOLD_CTL_VERIFY
    JMP ERRR
WRTOLD_CTL_VERIFY:
    JMP WRTVER_CTL

;; Command $92: whether a disk is in the drive. An error if no header can be read.
DISKIN_CTL:

;; Command $A8: the head to the job's track, as the disk counts it.
PSEEK_CTL:
    JSR SEEK
    JMP OKDONE
    .res $C700-*,$FF

;; Command $A6: writes one sector from the buffer at BUFF0, past the track cache. Track and sector are the disk's.
SPWRT_CTL:
    JSR SEEK
    LDA CMDTRK
    CMP HEADER
    BEQ SPWRT_CTL_ON_TRACK
    JMP WRONGTRK
SPWRT_CTL_ON_TRACK:
    LDX NEXTJOB
    LDA HDRS,X
    STA WDTRK
    LDA HDRS+1,X
    STA WDSEC
    LDA #0
    STA IP+4
    LDA #>BUFF0
    STA IP+5
.repeat 19
    NOP
.endrepeat
    LDA WDWRITESECTOR
    JSR WDBUSY
    LDY PSECTORSIZ
    CPY #3
    BNE SPWRT_CTL_BYTE
    INY
    NOP
SPWRT_CTL_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC SPWRT_CTL_END
    BEQ SPWRT_CTL_BYTE
    STY YREG
    LDY #0
    LDA (IP+4),Y
    STA WDDAT
    LDY YREG
    INC IP+4
    BNE SPWRT_CTL_BYTE
    INC IP+5
    DEY
    BNE SPWRT_CTL_BYTE
SPWRT_CTL_END:
    JSR GETWDSTAT
    JMP ERRR
    .res $C800-*,$FF

;; Command $A4: reads one sector to the buffer at BUFF0, past the track cache. Track and sector are the disk's.
SPREAD_CTL:
    JSR SEEK
    LDA CMDTRK
    CMP HEADER
    BEQ SPREAD_CTL_ON_TRACK
    JMP WRONGTRK
SPREAD_CTL_ON_TRACK:
    LDX NEXTJOB
    LDA HDRS,X
    STA WDTRK
    LDA HDRS+1,X
    STA WDSEC
    LDA #0
    STA IP+4
    LDA #>BUFF0
    STA IP+5
.repeat 19
    NOP
.endrepeat
    LDA WDREADSECTOR
    JSR WDBUSY
    LDY PSECTORSIZ
    CPY #3
    BNE SPREAD_CTL_BYTE
    INY
    NOP
SPREAD_CTL_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC SPREAD_CTL_END
    BEQ SPREAD_CTL_BYTE
    STY YREG
    LDY #0
    LDA WDDAT
    STA (IP+4),Y
    LDY YREG
    INC IP+4
    BNE SPREAD_CTL_BYTE
    INC IP+5
    DEY
    BNE SPREAD_CTL_BYTE
SPREAD_CTL_END:
    JSR GETWDSTAT
    JMP ERRR
    .res $C900-*,$FF

PREAD_CTL:

PWRT_CTL:

WRTSD_CTL:

;; Commands $80, $AA and $B2, and $90, $AC and $B4 to write: reads a whole track side into the cache, from the sector
;; after the one whose header passed last. The job stays in the queue: found in the cache now, it is served by
;; BUFFER_OP.
READ_CTL:
    JSR SEEK
    LDA CMDTRK
    CMP HEADER
    BEQ READ_CTL_ON_TRACK
    JMP WRONGTRK
READ_CTL_ON_TRACK:
    STA WDTRK
    JSR CACHEIP
    LDA TCACHESIDE
    STA TMP+1
    LDA PNUMSEC
    STA TMP+2
    LDA HEADER+2
    TAX
    CMP PENDSEC
    PHP
    BNE READ_CTL_PAGE
    LDA PSTARTSEC
    TAX
    SEC
    SBC #1
READ_CTL_PAGE:
    SEC
    SBC PSTARTSEC
    CLC
    ADC #1
    LDY PSECTORSIZ
READ_CTL_SCALE:
    DEY
    BEQ READ_CTL_POINT
    ASL
    BCC READ_CTL_SCALE
READ_CTL_POINT:
    JSR CHKCACHE
    TXA
    PLP
    BEQ READ_CTL_FIRST
    CLC
    ADC #1
    BNE READ_CTL_START
READ_CTL_FIRST:
    LDA PSTARTSEC
READ_CTL_START:
    STA WDSEC
.repeat 20
    NOP
.endrepeat
READ_CTL_SECTOR:
    LDA WDREADSECTOR
    JSR WDBUSY
    LDY PSECTORSIZ
    CPY #3
    BNE READ_CTL_BYTE
    INY
    NOP
READ_CTL_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC READ_CTL_END
    BEQ READ_CTL_BYTE
    STY YREG
    LDY #0
    LDA WDDAT
    STA (IP+4),Y
    LDY YREG
    INC IP+4
    BNE READ_CTL_BYTE
    INC IP+5
    DEY
    BNE READ_CTL_BYTE
    JSR GETWDSTAT
    BNE READ_CTL_END
    DEC TMP+2
    BEQ READ_CTL_END
    LDA WDSEC
    INC WDSEC
.repeat 20
    NOP
.endrepeat
    CMP PENDSEC
    BNE READ_CTL_SECTOR
    LDA CACHE+1
    STA IP+5
    LDA PSTARTSEC
    STA WDSEC
.repeat 20
    NOP
.endrepeat
    JMP READ_CTL_SECTOR
READ_CTL_END:
    JSR GETWDSTAT
    BNE READ_CTL_ERROR
    LDA TCACHESIDE
    STA CACHESIDE
    LDA CMDTRK
    STA CACHETRK
    JMP BACK
READ_CTL_ERROR:
    JMP ERRR

;; Verifies a track just written, if bit 7 of IOBYTE asks for that, and marks the cache unchanged. It is also command
;; $A0.
WRTVER_CTL:
    BIT IOBYTE
    BPL WRTVER_CTL_SKIP
    JSR ONE_6
    JSR FMTVER_CTL
WRTVER_CTL_CLEAN:
    ASL DIRTY
    JMP BACK
WRTVER_CTL_SKIP:
    JSR ONE_6
    JMP WRTVER_CTL_CLEAN
    .res $CA00-*,$FF

;; Reads a track and compares it with the cache or, with FILLBYTE other than $F5, with that byte. Error 7: they
;; differ. An error that the chip reports before a sector's last byte, such as a sector not found, ends the job with
;; its code. One reported after the last byte, such as a CRC error in the data, only ends the check: its code comes
;; back in A, and the callers don't look at it.
FMTVER_CTL:
    JSR SEEK
    LDA CMDTRK
    CMP HEADER
    BEQ FMTVER_CTL_ON_TRACK
    JMP WRONGTRK
FMTVER_CTL_ON_TRACK:
    STA WDTRK
    JSR CACHEIP
    LDA TCACHESIDE
    STA TMP+1
    LDA PNUMSEC
    STA TMP+2
    LDA HEADER+2
    TAX
    CMP PENDSEC
    PHP
    BNE FMTVER_CTL_PAGE
    LDA PSTARTSEC
    TAX
    SEC
    SBC #1
FMTVER_CTL_PAGE:
    SEC
    SBC PSTARTSEC
    CLC
    ADC #1
    LDY PSECTORSIZ
FMTVER_CTL_SCALE:
    DEY
    BEQ FMTVER_CTL_POINT
    ASL
    BCC FMTVER_CTL_SCALE
FMTVER_CTL_POINT:
    JSR CHKCACHE
    TXA
    PLP
    BEQ FMTVER_CTL_FIRST
    CLC
    ADC #1
    BNE FMTVER_CTL_START
FMTVER_CTL_FIRST:
    LDA PSTARTSEC
FMTVER_CTL_START:
    STA WDSEC
.repeat 20
    NOP
.endrepeat
FMTVER_CTL_SECTOR:
    LDA WDREADSECTOR
    JSR WDBUSY
    LDY PSECTORSIZ
    CPY #3
    BNE FMTVER_CTL_BYTE
    INY
    NOP
FMTVER_CTL_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC FMTVER_CTL_END
    BEQ FMTVER_CTL_BYTE
    LDA FILLBYTE
    CMP #$F5
    BNE FMTVER_CTL_COMPARE
    STY YREG
    LDY #0
    LDA (IP+4),Y
    LDY YREG
FMTVER_CTL_COMPARE:
    CMP WDDAT
    BNE FMTVER_CTL_DIFFERENT
    INC IP+4
    BNE FMTVER_CTL_BYTE
    INC IP+5
    DEY
    BNE FMTVER_CTL_BYTE
    JSR GETWDSTAT
    BNE FMTVER_CTL_RETURN
    DEC TMP+2
    BEQ FMTVER_CTL_END
    LDA WDSEC
    INC WDSEC
.repeat 20
    NOP
.endrepeat
    CMP PENDSEC
    BNE FMTVER_CTL_SECTOR
    LDA CACHE+1
    STA IP+5
    LDA PSTARTSEC
    STA WDSEC
.repeat 20
    NOP
.endrepeat
    JMP FMTVER_CTL_SECTOR
FMTVER_CTL_END:
    JSR GETWDSTAT
    BNE FMTVER_CTL_ERROR
FMTVER_CTL_RETURN:
    RTS
FMTVER_CTL_DIFFERENT:
    JSR WDABORT
    LDA #7
FMTVER_CTL_ERROR:
    JMP ERRR

;; Command $B8: waits for the header of the job's sector to pass, 60 headers at most. Error 2: it didn't come.
SEEKPHD_CTL:
    JSR SEEK
    LDA DRVTRK
    CMP CMDTRK
    BNE SEEKPHD_CTL_STEP
    LDY #60
    STY TMP+1
SEEKPHD_CTL_HEADER:
    JSR SEEK
    LDY HDRJOB
    LDA HDRS2+1,Y
    CMP HEADER+2
    BEQ SEEKHD_CTL
    DEC TMP+1
    BNE SEEKPHD_CTL_HEADER
    LDA #2
    JMP ERRR
SEEKPHD_CTL_STEP:
    JMP END_CTL

;; Command $B0: reads the next header that passes, whichever it is.
SEEKHD_CTL:
    JSR SEEK
    JMP OKDONE

;; Command $C0: moves the head to track 0, the stop.
RESTORE_CTL:
    LDA WDRESTORE
    JSR WDBUSY
    JSR WDUNBUSY
    LDA PSTARTRK
    STA DRVTRK
    STA CMDTRK
    LDY SETVAL
    JSR XMS
    JMP OKDONE

;; Commands $E0 and, without the steps that ready the drive, $D0 (JUMPC_CTL): runs the program in the job's buffer,
;; which gets the job's number in A and X.
EXBUF_CTL:

JUMPC_CTL:
    LDX NEXTJOB
    LDA BUFIND,X
    STA IP+3
    LDY #0
    STY IP+2
    TXA
    JMP (IP+2)

;; Command $F0: formats the disk from the job's track to PMAXTRK, both sides, one track in each pass. A write that the
;; chip ended early gives no error of its own: the carry from FMTRK isn't looked at.
FORMATDK_CTL:
    LDA #0
    STA TCACHESIDE
FORMATDK_CTL_SIDE:
    LDA TCACHESIDE
    JSR SID_SELECT
    JSR CACHEIP
    JSR FMTRK
    JSR GETWDSTAT
    BNE FORMATDK_CTL_ERROR
    JSR ONE_6
    JSR CACHEIP
    JSR FMTVER_CTL
    INC TCACHESIDE
    LDA TCACHESIDE
    CMP #2
    BCC FORMATDK_CTL_SIDE
    LDA CMDTRK
    CMP PMAXTRK
    BNE FORMATDK_CTL_NEXT
    LDA #1
    .byte SKIP2
    LDA #6
FORMATDK_CTL_ERROR:
    JMP ERRR
FORMATDK_CTL_NEXT:
    LDY HDRJOB
    LDA HDRS2,Y
    CLC
    ADC #1
    STA HDRS2,Y
    JMP ERRET

;; Command $B6: whether the disk is write-protected. Error 8: it is.
DETWP_CTL:
    LDA #WPIN
    BIT PB
    BNE DETWP_CTL_OPEN
    LDA #8
    .byte SKIP2
DETWP_CTL_OPEN:
    LDA #0
    JMP ERRR

;; A command code that means nothing: error $0E.
SYNTAXER:
    LDA #$0E
    .byte SKIP2

WRONGFMT:

;; Error 2: the head isn't on the right track.
WRONGTRK:
    LDA #2
    JMP ERRR

;; Sets IP+5 to a page of the track cache. A page past the cache's end, from a disk of another format, gives up the
;; caller and ends the job with error 2.
;; In: A = the page
;; Out: IP+5 = the page's high byte
CHKCACHE:
    CLC
    ADC CACHE+1
    STA IP+5
    CMP #CACHE_HIGH
    BCS CHKCACHE_PAST
    RTS
CHKCACHE_PAST:
    PLA
    PLA
    JSR GETWDSTAT
    JMP WRONGFMT

;; Starts timer B, whose ticks run the controller, with the period in CTLTIML and CTLTIMH.
RESETIM:
    LDA CTLTIMH
    STA TIMB_H
    LDA CTLTIML
    STA TIMB_L
    LDA #BIT4+BIT0
    STA CRB
    RTS

;; Starts the spindle motor.
MOTON:
    LDA PA
    AND #ALL-MTR_ON
    STA PA
    RTS

;; Stops the spindle motor.
MOTOFF:
    LDA PA
    ORA #MTR_ON
    STA PA
    RTS

;; Clears the activity LED's bit. The DOS doesn't use it, and since the bit is 1 for a lit LED, it turns the LED off.
LEDON:
    LDA PA
    AND #ALL-ACT_LED
    STA PA
    RTS

;; Sets the activity LED's bit, which turns the LED on. The DOS doesn't use it.
LEDOFF:
    LDA PA
    ORA #ACT_LED
    STA PA
    RTS

;; Waits Y milliseconds, 256 for 0.
;; In: Y = the count
XMS:
    JSR ONEMS
    DEY
    BNE XMS
    RTS

;; Waits about 1.6 ms.
ONE_6:
    LDX #3
    .byte SKIP2

;; Waits 1 ms.
ONEMS:
    LDX #2
    CLC
    LDA #$6F
ONEMS1:
    ADC #1
    BNE ONEMS1
    DEX
    BNE ONEMS1
    RTS

;; Waits until the WD177x has finished its command.
WDUNBUSY:
    LDA #BIT0
WDUNBUSY_WAIT:
    BIT WDSTAT
    BNE WDUNBUSY_WAIT
    RTS

;; Gives the WD177x a command, and waits until it has begun it.
;; In: A = the command
WDBUSY:
    NOP
    STA WDCMD
    LDA #BIT0
WDBUSY_WAIT:
    BIT WDSTAT
    BEQ WDBUSY_WAIT
    JMP DELAY16
    .res $CD00-*,$FF

;; Reads the next sector header that passes. With bit 6 of IOBYTE set, as it is after a reset, CRCHEADER has the last
;; word: a header whose CRC does not come to 0 ends the job with error 9, and one whose CRC does comes back with carry
;; clear, whatever the chip reported. Only a drive that isn't ready then comes back with carry set, and A = 3.
;; Out: carry = set on an error, A = its code, HEADER = the track, the side, the sector, the size code and the CRC
SEEKHDR:
    LDX #5
SEEKHDR_CLEAR:
    TXA
    STA HEADER,X
    DEX
    BPL SEEKHDR_CLEAR
    JSR TSTFOREADY
    BCS SEEKHDR_NOT_READY
    LDA WDREADADDRESS
    JSR WDBUSY
    LDX #0
    LDY #6
SEEKHDR_BYTE:
    LDA WDSTAT
    AND #3
    LSR
    BCC SEEKHDR_END
    BEQ SEEKHDR_BYTE
    LDA WDDAT
    STA HEADER,X
    INX
    DEY
    BNE SEEKHDR_BYTE
SEEKHDR_END:
    JSR GETWDSTAT
    BEQ SEEKHDR_GOOD
    SEC
    .byte SKIP1
SEEKHDR_GOOD:
    CLC
    BIT IOBYTE
    BVC SEEKHDR_RETURN
    JMP CRCHEADER
SEEKHDR_NOT_READY:
    LDA #$03
    STA CONTROLLER_STAT
    SEC
SEEKHDR_RETURN:
    RTS

;; Waits for the end of the command, then gets its result.
;; Out: A = the result code
GETWDSTAT:
    JSR WDUNBUSY

;; Turns the WD177x's status into a job's result code: 5 for a CRC error, 2 for a sector not found, 8 for a
;; write-protected disk, 9 for a byte lost. With a lost byte the flags saved at the start stay on the stack, so that
;; the return goes to a wrong address.
;; Out: A = the result code, CONTROLLER_STAT = the same
;; Keeps: carry
WDSTATUS:
    PHP
    LDA WDSTAT
    LSR
    LSR
    LSR
    BCS WDSTATUS_LOST
    AND #BIT3+BIT1+BIT0
    TAX
    PLP
    LDA WDTRANS,X
    .byte SKIP2
WDSTATUS_LOST:
    LDA #9
    STA CONTROLLER_STAT
    LDA CONTROLLER_STAT
    RTS

;; The codes by bits 3, 4 and 6 of the status, shifted down three places. Bit 6 along with one of the others would
;; look past the table's end.
WDTRANS:
    .byte 0,5,2,0,0,0,0,0,8

;; Starts the motor, unless it is running. A motor that was about to be stopped stays on.
START_MTR:
    LDA DRVST
    BMI START_MTR_RETURN
    AND #BIT5+BIT4
    BNE START_MTR_ON
    JSR MOTON
    LDA MOTORACC
    STA ACLTIM
    LDA #$A0
    .byte SKIP2
START_MTR_ON:
    LDA #$20
    STA DRVST
START_MTR_RETURN:
    RTS

;; Waits for the motor's speed: ends the pass while ACLTIM still counts. Then it checks the drive. A disk that was
;; changed needs a step before the drive shows it, so the head goes one track in and out again. Result code 3: no
;; disk, or the drive isn't ready.
WAIT_MTR:
    LDA DRVST
    BPL WAIT_MTR_DISK
    LDA ACLTIM
    BNE WAIT_MTR_LATER
WAIT_MTR_DISK:
    LDA PA
    AND #DISK_CHANGE
    BNE WAIT_MTR_READY
    LDA WDSTEPIN
    JSR WDBUSY
    JSR WDUNBUSY
    LDA WDSTEPOUT
    JSR WDBUSY
    JSR WDUNBUSY
    LDY SETVAL
    JSR XMS
    LDA PA
    AND #DISK_CHANGE
    BNE WAIT_MTR_READY
WAIT_MTR_ERROR:
    LDA #$03
    JMP ERRR
WAIT_MTR_READY:
    JSR TSTFOREADY
    BCS WAIT_MTR_ERROR
    LDA #$20
    STA DRVST
    RTS
WAIT_MTR_LATER:
    PLA
    PLA
    JMP END_CTL

;; Looks at the drive's ready line, which is 0 when it is ready, 30 times.
;; Out: carry = set if the line was 1 once
TSTFOREADY:
    LDY #30
TSTFOREADY_READ:
    LDA PA
    AND #_DRV_RDY
    BNE TSTFOREADY_NOT
    DEY
    BNE TSTFOREADY_READ
    CLC
    .byte SKIP1
TSTFOREADY_NOT:
    SEC
    RTS

;; Ends job NEXTJOB, and looks through the queue again. An error also marks the track cache as empty, so that anything
;; changed in it is lost.
;; In: A = the result code
ERRR:
    LDY NEXTJOB
    STA a:JOBS,Y
    LDY #BIT7
    CMP #2
    BCC ERRR_SCAN
    LDA #0
    STA DIRTY
    STY CACHETRK
ERRR_SCAN:
    STY NEXTJOB
    LDY #NUMJOB
    .byte SKIP2

;; Leaves the job in the queue, to be looked at again now, and starts the motor's stop delay of about ten seconds.
BACK:
    LDY NEXTJOB
    LDA DRVST
    BEQ ERRET
    AND #$10
    BNE ERRET
    LDA DRVST
    ORA #$10
    STA DRVST
    LDA #ALL
    STA ACLTIM
    LDA #4
    STA ACLTIM+1

;; Drops what the job left on the stack, and looks through the queue from job Y.
;; In: Y = the job to start with
ERRET:
    LDX SAVSP
    TXS
    JMP LCC0

;; The end of a pass. On a tick of the timer, not after a BRK, it does the timing work: counts SIEEETIM down, blinks
;; the power LED every tenth tick for an error, sets the activity LED, empties the track cache when the disk is taken
;; out, and counts the motor's start and stop delays. Then, in both cases, it moves the head if START_CTL asked for
;; that (bit 6 of DRVST).
END_CTL:
    LDX SAVSP
    INX
    INX
    LDA $104,X
    AND #$10
    BNE END_CTL_BREAK
    LDA SIEEETIM
    BEQ END_CTL_BLINK
    DEC SIEEETIM
END_CTL_BLINK:
    LDA LEDPRINT
    AND #PWR_LED
    BEQ END_CTL_ACTIVITY
    DEC BLINK
    BPL END_CTL_ACTIVITY
    LDA #9
    STA BLINK
    LDA PA
    EOR #PWR_LED
    STA PA
END_CTL_ACTIVITY:
    LDA LEDPRINT
    AND #ACT_LED
    AND LEDPRINT
    STA CTMP
    LDA PA
    AND #ALL-ACT_LED
    ORA CTMP
    STA PA
    LDA PA
    AND #DISK_CHANGE
    BNE END_CTL_MOTOR
    STA DIRTY
    LDA #BIT7
    STA CACHETRK
    LDA #1
    STA WPSW
END_CTL_MOTOR:
    LDA DRVST
    BEQ END_CTL_RETURN
    TAY
    CMP #$20
    BEQ END_CTL_STEP
    DEC ACLTIM
    BNE END_CTL_STEP
    TYA
    BPL END_CTL_STOP
    AND #ALL-BIT7
    STA DRVST
END_CTL_STOP:
    AND #$10
    BEQ END_CTL_STEP
    DEC ACLTIM+1
    BNE END_CTL_STEP
    JSR MOTOFF
    LDA #0
    STA DRVST
END_CTL_RETURN:
    LDX SAVSP
    TXS
    RTS
END_CTL_BREAK:
    LDY DRVST
END_CTL_STEP:
    TYA
    AND #$40
    BEQ END_CTL_RETURN
    LDA CMDTRK
    CMP DRVTRK
    BEQ END_CTL_SETTLE
    STA WDDAT
    LDA DRVTRK
    STA WDTRK
    LDA WDSEEK
    JSR WDBUSY
    JSR WDUNBUSY
    LDA CMDTRK
    STA DRVTRK
    STA WDTRK
END_CTL_SETTLE:
    LDA DRVST
    AND #ALL-BIT6
    STA DRVST
    LDY SETVAL
    JSR XMS
    JMP END_CTL_RETURN

;; Copies from a buffer to the track cache, and marks the cache changed if bit 6 of TMP+1 is set, or else unchanged.
;; In: TMP+1 = the second byte of the job's HDRS
BUFCACHE:
    BIT TMP+1
    BVC BUFCACHE_CLEAN
    LDA #BIT7
    .byte SKIP2
BUFCACHE_CLEAN:
    LDA #ALL-ALL
    STA DIRTY

;; Copies pages between a buffer and the track cache, the way that bit 7 of TMP+1 says. It copies nothing unless bit 5
;; of CTMP+1 is set, a byte that the DOS never writes: bit 5 of TMP+1 was probably meant.
;; In: TMP+1 = the second byte of the job's HDRS
CACHEBUF:
    LDA #BIT5
    BIT CTMP+1
    BNE CACHEBUF_COPY
    RTS
CACHEBUF_COPY:
    LDY HDRJOB
    LDA a:HDRS,Y
    CLC
    ADC CACHE+1
    STA IP+5
    LDY #0
    STY IP+2
    STY IP+4
    LDX NEXTJOB
    LDA BUFIND,X
    STA IP+3
    LDA TMP+1
    AND #ALL-BIT7-BIT6-BIT5
    TAX
    BIT TMP+1
    BPL CACHEBUF_FROM
    JMP DMA_TO
CACHEBUF_FROM:
    JMP DMA_FROM

;; Translates a job's track and sector from the DOS's to the disk's. The DOS's tracks count from 1 and have both
;; sides: the first half of the sectors is on side 0. The disk's sectors are larger, and CACHEOFF keeps the sector's
;; page in the track cache. Its bit 7 stops a second translation while the job waits. A command without bit 7 of
;; CTL_CMD_INFO gives the disk's numbers and the side in SIDS; its page always goes to job 0's CACHEOFF, as the code
;; has counted X down to 0, so such commands work in job 0 only. JTRANS_TS is the entry.
;; In: NEXTJOB = the job, HDRJOB = twice that, INFO = the steps its command needs
;; Out: HDRS2 = the disk's track and sector, TCACHESIDE = the side (left alone for a job already translated), CACHEOFF
;; = the page
TRANS_TS:
    ASL INFO+1
    BCS TRANS_TS_NONE
    LDY HDRJOB
    ASL INFO
    BCC TRANS_TS_PHYSICAL
    LDX NEXTJOB
    LDA CACHEOFF,X
    BPL TRANS_TS_LOGICAL
    RTS
TRANS_TS_LOGICAL:
    LDA a:HDRS,Y
    SEC
    SBC #1
    STA HDRS2,Y
    LDA NUMSEC
    LSR
    TAX
    CMP a:HDRS+1,Y
    BEQ TRANS_TS_SIDE_1
    BCC TRANS_TS_SIDE_1
    LDA #0
    .byte SKIP2
TRANS_TS_SIDE_1:
    LDA #1
    STA TCACHESIDE
    BEQ TRANS_TS_PAGE
    TXA
TRANS_TS_PAGE:
    STA TMP+1
    LDX NEXTJOB
    LDA a:HDRS+1,Y
    SEC
    SBC TMP+1
    ORA #BIT7
    STA CACHEOFF,X
    AND #ALL-BIT7
    LDX PSECTORSIZ
TRANS_TS_HALVE:
    DEX
    BEQ TRANS_TS_SECTOR
    LSR
    JMP TRANS_TS_HALVE
TRANS_TS_SECTOR:
    CLC
    ADC PSTARTSEC
    JMP TRANS_TS_STORE
TRANS_TS_PHYSICAL:
    LDX NEXTJOB
    LDA SIDS,X
    STA TCACHESIDE
    LDA a:HDRS,Y
    STA HDRS2,Y
    LDA a:HDRS+1,Y
    PHA
    SEC
    SBC PSTARTSEC
    LDX PSECTORSIZ
TRANS_TS_DOUBLE:
    DEX
    BEQ TRANS_TS_OFFSET
    ASL
    JMP TRANS_TS_DOUBLE
TRANS_TS_OFFSET:
    STA CACHEOFF,X
    PLA
TRANS_TS_STORE:
    STA HDRS2+1,Y
    .byte SKIP2
TRANS_TS_NONE:
    ASL INFO
    RTS

;; Looks whether the job's track and side are in the track cache. If they are, it doesn't return, but goes on with
;; BUFFER_OP.
TRK_IN_MEM:
    LDY HDRJOB
    LDA HDRS2,Y
    CMP CACHETRK
    BNE TRK_IN_MEM_NOT
    LDA TCACHESIDE
    CMP CACHESIDE
    BNE TRK_IN_MEM_NOT
    JMP BUFFER_OP
TRK_IN_MEM_NOT:
    RTS

;; Serves a read or a write from the track cache, and ends the job. A write only marks the cache changed: the disk is
;; written later. A write to a protected disk ends with WPSTAT's error.
BUFFER_OP:
    LDX NEXTJOB
    LDA BUFIND,X
    STA IP+3
    LDA CACHEOFF,X
    AND #ALL-BIT7
    CLC
    ADC CACHE+1
    STA IP+5
    LDY #0
    STY IP+2
    STY IP+4
    LDX #1
    ASL INFO+1
    BCS BUFFER_OP_NO_COPY
    ASL INFO+1
    BCS BUFFER_OP_WRITE
    JSR DMA_FROM
BUFFER_OP_OK:
    JMP OKFIN
BUFFER_OP_WRITE:
    LDA WPSTAT
    BNE BUFFER_OP_PROTECTED
    JSR DMA_TO
BUFFER_OP_CHANGED:
    LDA #BIT7
    STA DIRTY
    BNE BUFFER_OP_OK
BUFFER_OP_NO_COPY:
    ASL INFO+1
    BCC BUFFER_OP_OK
    LDA WPSTAT
    BNE BUFFER_OP_PROTECTED
    BCS BUFFER_OP_CHANGED
BUFFER_OP_PROTECTED:
    JMP FIN

;; Finds out where the head is: reads a header and takes its track and its sector size. An error ends the job.
SEEK:
    JSR SEEKHDR
    BCS SEEK_ERROR
    LDA HEADER
    STA DRVTRK
    LDA HEADER+3
    STA PSECTORSIZ
    RTS
SEEK_ERROR:
    JMP ERRR

;; Points IP+4 at the track cache.
CACHEIP:
    LDA CACHE
    STA IP+4
    LDA CACHE+1
    STA IP+5
    RTS

;; Selects a side.
;; In: A = the side, zero = set for side 0
SID_SELECT:
    BEQ SID_SELECT_SET
    LDA #SIDE_SEL
SID_SELECT_SET:
    STA CTMP
    LDA PA
    AND #ALL-SIDE_SEL
    ORA CTMP
    STA PA
    RTS

;; Stops the WD177x's command.
WDABORT:
    LDA WDFORCEIRQ
    STA WDCMD
    JSR DELAY40
    JSR DELAY40
    JSR DELAY40
    JMP WDUNBUSY

;; Sets the P bit of the two write commands from a track on, and clears it below. The track is PRECMPTRK, compared
;; after PSTARTSEC has been taken away, though that is a sector number. The bit turns the write precompensation off.
;; In: A = the track
PRECMP:
    SEC
    SBC PSTARTSEC
    CMP #PRECMPTRK
    BCC PRECMP_BELOW
    LDA WDWRITESECTOR
    ORA #BIT1
    STA WDWRITESECTOR
    LDA WDWRITETRACK
    ORA #BIT1
    STA WDWRITETRACK
    BCS PRECMP_RETURN
PRECMP_BELOW:
    LDA WDWRITESECTOR
    AND #ALL-BIT1
    STA WDWRITESECTOR
    LDA WDWRITETRACK
    AND #ALL-BIT1
    STA WDWRITETRACK
PRECMP_RETURN:
    RTS
    .byte "AM I LAZY???...NO JUST WANTED TO SAVE A FEW MS..."

;; Copies X pages from the buffer at IP+2 to the track cache at IP+4. The 256 copies are written out one after
;; another, for speed.
;; In: X = the page count, Y = 0
DMA_TO:
.repeat 256
    LDA (IP+2),Y
    STA (IP+4),Y
    INY
.endrepeat
    DEX
    BEQ DMA_TO_RETURN
    INC IP+3
    INC IP+5
    JMP DMA_TO
DMA_TO_RETURN:
    RTS
    .byte "THIS IS LAZY!!!"

;; Copies X pages from the track cache at IP+4 to the buffer at IP+2, in the same way.
;; In: X = the page count, Y = 0
DMA_FROM:
.repeat 256
    LDA (IP+4),Y
    STA (IP+2),Y
    INY
.endrepeat
    DEX
    BEQ DMA_FROM_RETURN
    INC IP+3
    INC IP+5
    JMP DMA_FROM
DMA_FROM_RETURN:
    RTS

;; Checks the CRC of a header itself, with bit 6 of IOBYTE set: runs the six bytes in HEADER through the CRC, which
;; must come to 0. It starts from $B230, the value after three sync marks and the address mark $FE. Error 9 ends the
;; job.
CRCHEADER:
    LDA TMP
    PHA
    LDA TMP+1
    PHA
    LDA TMP+2
    PHA
    LDA TMP+3
    PHA
    LDA TMP+4
    PHA
    LDA TMP+5
    PHA
    LDA TMP+6
    PHA
    LDA #$30
    STA TMP+5
    LDA #$B2
    STA TMP+6
    LDY #0
CRCHEADER_PAIR:
    LDA a:HEADER,Y
    STA TMP+1
    TAX
    INY
    LDA a:HEADER,Y
    STA TMP
    TXA
    LDX #16
CRCHEADER_BIT:
    STA TMP+2
    CLC
    ROL TMP
    ROL TMP+1
    LDA #0
    STA TMP+3
    STA TMP+4
    BIT TMP+2
    BPL CRCHEADER_CRC_BIT
    LDA #$21
    STA TMP+3
    LDA #$10
    STA TMP+4
CRCHEADER_CRC_BIT:
    BIT TMP+6
    BPL CRCHEADER_SHIFT
    LDA TMP+3
    EOR #$21
    STA TMP+3
    LDA TMP+4
    EOR #$10
    STA TMP+4
CRCHEADER_SHIFT:
    CLC
    ROL TMP+5
    ROL TMP+6
    LDA TMP+5
    EOR TMP+3
    STA TMP+5
    LDA TMP+6
    EOR TMP+4
    STA TMP+6
    LDA TMP+1
    DEX
    BNE CRCHEADER_BIT
    INY
    CPY #5
    BCC CRCHEADER_PAIR
    LDY TMP+5
    LDX TMP+6
    PLA
    STA TMP+6
    PLA
    STA TMP+5
    PLA
    STA TMP+4
    PLA
    STA TMP+3
    PLA
    STA TMP+2
    PLA
    STA TMP+1
    PLA
    STA TMP
    CPY #0
    BNE CRCHEADER_BAD
    CPX #0
    BNE CRCHEADER_BAD
    CLC
    RTS
CRCHEADER_BAD:
    LDA #9
    JMP ERRR

;; The interrupt handler: a byte in from the fast bus sets bit 5 of FSFLAG (if bit 3 allows fast bytes), ATN sets bit
;; 0, a tick of timer B runs a pass of the controller, and so does a BRK.
IRQ:
    PHA
    TXA
    PHA
    TYA
    PHA
    LDA ICR
    TAY
    AND FSFLAG
    AND #BIT3
    BEQ IRQ_ATN
    LDA FSFLAG
    ORA #BIT5
    STA FSFLAG
IRQ_ATN:
    TYA
    AND #BIT4
    BEQ IRQ_TIMER
    LDA FSFLAG
    ORA #BIT0
    STA FSFLAG
IRQ_TIMER:
    TYA
    AND #BIT1
    BEQ IRQ_BREAK
    JSR JLCC
IRQ_BREAK:
    TSX
    LDA $104,X
    AND #$10
    BEQ IRQ_RETURN
    JSR JLCC
IRQ_RETURN:
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
