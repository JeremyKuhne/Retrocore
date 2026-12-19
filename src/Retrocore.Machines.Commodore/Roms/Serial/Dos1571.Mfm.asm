; COMMODORE 1571 DOS 3.0: THE MFM CONTROLLER ($86B9-$8FA3)

; The WD1770's jobs and commands for MFM disks: seek, read, write, format, the sector table and the side select.

;; Setup flags for each MFM controller command, indexed by command number 0-14 and read by PRCMD. From bit 7 down:
;; load CMD_TRK from the command's track byte, load SECTR from its sector byte, refuse the job if the disk is write
;; protected, start the motor, seek, wait for the motor to reach speed, seek by reading a header, and (bit 0) let the
;; caller handle errors instead of jumping to EXBAD.
CMDINF:
    .byte $00,$15,$00,$00,$00,$15,$00,$BC
    .byte $34,$DE,$FE,$DC,$15,$15,$00

;; Address table of the 15 MFM controller commands: reset, restore, write-protect status, set track counters,
;; reserved, read address, seek, format track, format disk, read sector, write sector, verify written sector, verify
;; formatted sector, build sector table, and disk-present test.
CMDJMP:
    .word CMDZER
    .word CMDONE
    .word CMDTWO
    .word CMDTHR
    .word CMDFOR
    .word CMDFVE
    .word SEKE
    .word CMDSEV
    .word CMDEIG
    .word CMDNIN
    .word CMDTEN
    .word CMDELE
    .word CMDTWV
    .word CMDTHI
    .word DISKIN

;; Runs MFM controller command A: marks DKMODE as MFM, performs the preparation steps that CMDINF selects for the
;; command (track and sector, write-protect check, motor, seek, spin-up wait, side select, logical seek), calls the
;; command through CMDJMP and then starts the motor turn-off delay. Called by the burst read, write, seek, format and
;; query commands and through the jump table at $BF00. On entry: the command's parameters are in CMDBUF and SWITCH
;; holds its switch byte. If the command's CMDINF bit 0 is clear and it ended with an error, PRCMD does not return but
;; leaves through EXBAD.
;; In: A = command number 0-14
;; Out: X = MFMCMD, carry = clear when MFMCMD is below 2 (no error)
PRCMD:
    SEI
    PHA
    TAX
    LDA CMDINF,X
    STA INFO
    LDA DKMODE
    ORA #$80
    STA DKMODE
    ASL INFO
    BCC PRC00
    LDA CMDBUF+3
    STA CMD_TRK
PRC00:
    ASL INFO
    BCC PRC01
    LDA CMDBUF+4
    STA SECTR
PRC01:
    ASL INFO
    BCC PRC02
    LDA DSKCNT
    AND #$10
    BNE PRC02
    LDA SWITCH
    ORA #%00001000
    STA SWITCH
    LDX #8
    STX CTL_DAT
PRC02:
    ASL INFO
    BCC PRC03
    JSR STMTR
PRC03:
    ASL INFO
    BCC PRC04
    JSR SEKE
PRC04:
    ASL INFO
    BCC PRC05
    JSR WTMTR
PRC05:
    JSR SEL_SID
    ASL INFO
    BCC PRC06
    JSR S_LOG
PRC06:
    LDA #0
    PLA
    ASL
    TAX
    LDA CMDJMP,X
    STA TEMP
    LDA CMDJMP+1,X
    STA TEMP+1
    JSR DO_THE_COMMAND
    JSR TRNOFF
    LDX MFMCMD
    CPX #2
    PHP
    ASL INFO
    BCS PRC07
    PLP
    BCC PRC08
    JMP EXBAD
PRC07:
    PLP
PRC08:
    RTS

;; Jumps through TEMP, so that PRCMD can JSR to the command it has looked up.
DO_THE_COMMAND:
    JMP (TEMP)

;; Turns the spindle motor on by setting bit 2 of DSKCNT, with interrupts masked. Interrupt and other flags are kept.
MOTON:
    PHP
    SEI
    LDA DSKCNT
    ORA #4
    STA DSKCNT
    PLP
    RTS

;; Turns the spindle motor off by clearing bit 2 of DSKCNT, with interrupts masked. Interrupt and other flags are
;; kept.
MOTOFF:
    PHP
    SEI
    LDA DSKCNT
    AND #$FF-$04
    STA DSKCNT
    PLP
    RTS

;; Turns the drive's activity LED on by setting bit 3 of DSKCNT, with interrupts masked.
LED_ON:
    PHP
    SEI
    LDA DSKCNT
    ORA #8
    STA DSKCNT
    PLP
    RTS

;; Turns the drive's activity LED off by clearing bit 3 of DSKCNT, with interrupts masked.
LED_OFF:
    PHP
    SEI
    LDA DSKCNT
    AND #$FF-$08
    STA DSKCNT
    PLP
    RTS

;; Starts the motor for an MFM command. If DRVST says the motor is accelerating it does nothing; if it is running or
;; in its turn-off delay it marks the drive ready again ($20); if it is off it starts it through TURNON with CDRIVE =
;; 0. In -03 the routine instead started the motor itself (CDRIVE from bit 0 of the command's drive byte, DRVST = $A0)
;; whenever DRVST was not exactly $20, so a motor in its turn-off delay had to accelerate again, and it always reset
;; ACLTIM to $32.
STMTR:
    PHP
    SEI
    LDA DRVST
.if REVISION = 3
    CMP #$20
    BEQ STMTR_SET_ACCEL_TIME
    LDA CMDBUF+2
    AND #1
    STA CDRIVE
    JSR MOTON
    LDA #$A0
    STA DRVST
STMTR_SET_ACCEL_TIME:
    LDA #$32
    STA ACLTIM
    PLP
    RTS
.else
    BMI STMTR_EXIT
    AND #BIT5+BIT4
    BEQ STMTR_TURN_ON
    LDA #$20
    STA DRVST
STMTR_EXIT:
    PLP
    RTS
STMTR_TURN_ON:
    PLP
    STA CDRIVE
    JMP TURNON
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
.endif

;; Waits, with interrupts enabled so the motor timer keeps running, until DRVST says the drive is up to speed ($20).
WTMTR:
    PHP
    CLI
WTMTR1:
    LDA DRVST
    CMP #$20
    BNE WTMTR1
    PLP
    RTS

;; Seeks the head to track CMD_TRK by stepping in or out half a track at a time, then lets it settle for 16 ms. Also
;; command 6 of CMDJMP. Runs with interrupts enabled for the motor timing.
;; In: CMD_TRK = wanted track, CUR_TRK = current position in half tracks
;; Out: CUR_TRK = 2 * CMD_TRK
SEKE:
    PHP
    CLI
    LDA CMD_TRK
    ASL
    CMP CUR_TRK
    BEQ SEKRTN
SEKLOP:
    LDA CMD_TRK
    ASL
    CMP CUR_TRK
    BEQ SEKDUN
    BCS SEKUP
SEKDN:
    JSR STOUT
    JMP SEKLOP
SEKUP:
    JSR STIN
    JMP SEKLOP
SEKDUN:
    LDY #$10
    JSR XMS
SEKRTN:
    PLP
    RTS

;; Steps the head one half track inward: adds 1 to CUR_TRK and puts its low two bits on the stepper phases.
STIN:
    LDA CUR_TRK
    CLC
    ADC #1
    JMP STPFIN

;; Steps the head one half track outward. It first reads the track-0 sensor (bit 0 of POTA1) 99 times, two reads at a
;; time; if the sensor reads steadily active and the stepper phases are 0, the head is at track 0 and it sets CUR_TRK
;; to 0 without stepping.
STOUT:
    LDY #99
STOUT_POLL_TRACK0:
    LDA POTA1
    ROR
    PHP
    LDA POTA1
    ROR
    ROR
    PLP
    AND #$80
    BCC STOUT_SENSOR_ON
    BPL STOUT_STEP_OUT
    BMI STOUT_NEXT_POLL
STOUT_SENSOR_ON:
    BMI STOUT_STEP_OUT
STOUT_NEXT_POLL:
    DEY
    BNE STOUT_POLL_TRACK0
    BCS STOUT_STEP_OUT
    LDA DSKCNT
    AND #3
    BNE STOUT_STEP_OUT
    LDA #0
    STA CUR_TRK
    RTS
STOUT_STEP_OUT:
    LDA CUR_TRK
    SEC
    SBC #1

;; Stores A in CUR_TRK, writes its low two bits to the stepper phase bits of DSKCNT and waits 6 ms.
STPFIN:
    STA CUR_TRK
    AND #3
    STA TEMP
    PHP
    SEI
    LDA DSKCNT
    AND #$FC
    ORA TEMP
    STA DSKCNT
    PLP
    LDY #$06

;; Waits about Y milliseconds by calling ONEMS Y times.
;; In: Y = number of milliseconds
XMS:
    JSR ONEMS
    DEY
    BNE XMS
    RTS

;; Busy-waits about 1 ms at 2 MHz. In -03 A started at 0 instead of $6F, which made the wait about a quarter longer.
ONEMS:
    LDX #2
.if REVISION = 3
    LDA #0
.else
    LDA #$6F
.endif
ONEMS1:
    ADC #1
    BNE ONEMS1
    DEX
    BNE ONEMS1
    RTS

;; Turns the WD1770's CRC-error and record-not-found status bits into a controller job code through MFMER.
;; Out: X = job code, MFMCMD = job code
CVSTAT:
    NOP
    LDA WDSTAT
    LSR
    LSR
    LSR
    AND #3
    TAX
    LDA MFMER,X
    STA MFMCMD
    TAX
    RTS

;; Turns the LED on, sends command A to the WD1770 and waits until the chip reports busy, then waits a few more
;; microseconds through JSLOWER (the listing suspects a 1770 timing problem).
;; In: A = WD1770 command
STRTWD:
    PHA
    JSR LED_ON
    PLA
    STA WDSTAT
    LDA #1
    NOP
STRTWD_WAIT_BUSY:
    BIT WDSTAT
    BEQ STRTWD_WAIT_BUSY
    JMP JSLOWER

;; Turns the LED off and waits until the WD1770 is no longer busy.
WAITDN:
    JSR LED_OFF
    LDA #1
WAITDN_WAIT_IDLE:
    BIT WDSTAT
    BNE WAITDN_WAIT_IDLE
    RTS

;; Advances the burst command's sector number to the next sector to transfer: adds CPMIT and wraps back into the range
;; MINSEK..MAXSEK. Used between sectors of a multi-sector MFM read or write.
;; In: CPMIT = sector step, MINSEK = lowest sector, MAXSEK = highest sector
SECTNX:
    LDA MINSEK
    SEC
    SBC #1
    STA CTL_DAT
    LDA CMDBUF+4
    CLC
    ADC CPMIT
    CMP MAXSEK
    BEQ SECTNX_STORE
    BCC SECTNX_STORE
    SBC MAXSEK
    CLC
    ADC CTL_DAT
SECTNX_STORE:
    STA CMDBUF+4
    RTS

;; Builds the format's interleaved sector table at CMDBUF+11 from the format command's parameters: starting sector
;; (low 6 bits of byte 3, also stored in MINSEK), interleave (byte 4) and number of sectors (byte 7). Sets CPMSEK and
;; MAXSEK. It catches only some unusable interleaves: positions of 32 or more or landing on the end slot too early;
;; other interleaves that reuse a slot are not detected.
;; Out: carry = set for an unusable interleave or starting sector
SECTCV:
    LDY #0
    LDX #0
    LDA CMDBUF+3
    AND #$3F
    STA CMDBUF+3
    STA MINSEK
    PHA
    LDA CMDBUF+7
    PHA
    INC CMDBUF+4
SECTOP:
    LDA CMDBUF+3
    STA CMDBUF+11,Y
    INC CMDBUF+3
    INX
    TYA
    CLC
    ADC CMDBUF+4
    TAY
    CPY #32
    BCS BD_INT
    CPY CMDBUF+7
    BCC SECLES
    BNE SECLMO
    CPX CMDBUF+7
    BEQ SECLMO
BD_INT:
    DEC CMDBUF+4
    PLA
    STA CMDBUF+7
    PLA
    STA CMDBUF+3
    SEC
    RTS
SECLMO:
    TYA
    SEC
    SBC CMDBUF+7
    TAY
SECLES:
    CPX CMDBUF+7
    BNE SECTOP
    STX CPMSEK
    DEX
    TXA
    CLC
    ADC MINSEK
    STA MAXSEK
    CMP MINSEK
    BCC BD_INT
    PLA
    STA CMDBUF+7
    PLA
    STA CMDBUF+3
    DEC CMDBUF+4
    CLC
    RTS

;; Verifies a freshly formatted track: reads every sector named in the sector table through CMDTWV and checks it holds
;; only the fill byte. MFMCMD, which holds the logical track number during a format, is saved and restored.
;; Out: carry = set if a sector failed
VERFMT:
    LDA MFMCMD
    PHA
    LDY #0
    STY MFMHDR
VER_FM:
    LDY MFMHDR
    LDA CMDBUF+11,Y
    STA WDSEC
    JSR CMDTWV
    LDX MFMCMD
    CPX #2
    BCS VER_00
    INC MFMHDR
    LDY MFMHDR
    CPY CMDBUF+7
    BNE VER_FM
    CLC
    .byte SKIP1
VER_00:
    SEC
    PLA
    STA MFMCMD
NO_TRK:
    RTS

;; If the burst read or write command gave its optional next-track byte (CMDSIZ at least 7), seeks to that track after
;; the transfer.
CHCSEE:
    LDA CMDSIZ
    CMP #7
    BCC NO_TRK
    LDA CMDBUF+6
    STA CMD_TRK
    JMP SEKE

;; Logical seek: reads a sector header to learn which track the head is on (setting CUR_TRK), restores to track 0 and
;; tries again if that fails, then seeks to CMD_TRK if the head is elsewhere. Keeps MFMCMD.
S_LOG:
    LDA MFMCMD
    PHA
    JSR CMDFIV
    LDX MFMCMD
    CPX #2
    BCC S_LOG_SEEK_TARGET
    JSR CMDONE
    JSR CMDFIV
    LDX MFMCMD
    CPX #2
    BCS S_LOG_EXIT
S_LOG_SEEK_TARGET:
    LDA CMD_TRK
    ASL
    CMP CUR_TRK
    BEQ S_LOG_EXIT
    JSR SEKE
S_LOG_EXIT:
    PLA
    STA MFMCMD
    RTS

;; Selects the head side given by bit 4 of SWITCH through SET_SIDE, with interrupts masked.
SEL_SID:
    PHP
    SEI
    LDA SWITCH
    AND #%00010000
    CMP #%00010000
    JSR SET_SIDE
    PLP
    RTS

;; Finds the lowest and highest sector numbers in the CPMSEK-entry sector table at CMDBUF+11 (as built by CMDTHI) and
;; stores them in MINSEK and MAXSEK. Called by the burst query-disk-format command.
MAXMIN:
    LDY CPMSEK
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
    LDY CPMSEK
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

;; Finds a track's hard interleave from the sector table at CMDBUF+11: counts how many positions after sector MINSEK
;; the sector MINSEK+1 comes, wrapping around. Called by the burst query-disk-format command after MAXMIN. If MINSEK+1
;; is not in the table (a track with one sector, or a missing sector) the search never ends.
;; Out: X = interleave, 0 for consecutive sectors
FN_INT:
    LDX CPMSEK
    LDY #0
FN_000:
    LDA CMDBUF+11,Y
    CMP MINSEK
    BEQ FN_001
    INY
    CPY CPMSEK
    BNE FN_000
FN_001:
    STY CTL_CMD
    LDA MINSEK
    CLC
    ADC #1
    STA CTL_DAT
    LDX #255
FNLOOK:
    LDA CMDBUF+11,Y
    CMP CTL_DAT
    BEQ FN_002
    INX
    INY
    CPY CPMSEK
    BNE FNLOOK
    LDY #0
    BEQ FNLOOK
FN_002:
    RTS

;; Command 14: checks for a disk by watching the index-pulse status bit of the WD1770 for about 1.4 revolutions after
;; a seek-in-place command. Keeps TEMP.
;; Out: carry = clear if the index bit changed (a disk is turning), set if not
DISKIN:
    LDA TEMP
    PHA
    PHP
    SEI
    LDA WDTRK
    STA WDDAT
    LDA #$18
    JSR STRTWD
    JSR WAITDN
    LDX #0
    LDY #128
    LDA WDSTAT
    AND #2
    STA TEMP
DISKIN_WATCH_INDEX:
    LDA WDSTAT
    AND #2
    CMP TEMP
    BEQ DISKIN_COUNT_DOWN
    PLP
    JMP DISKIN_PRESENT
DISKIN_COUNT_DOWN:
    DEX
    BNE DISKIN_WATCH_INDEX
    DEY
    BNE DISKIN_WATCH_INDEX
    PLP
    SEC
    .byte SKIP1
DISKIN_PRESENT:
    CLC
    PLA
    STA TEMP
    RTS

;; Command 0: resets the drive through DSKINT.
CMDZER:
    JMP DSKINT

;; Command 1, restore: sets the WD1770 track register and CMD_TRK to 0 and seeks there from an assumed position of 180
;; half tracks, so that STOUT steps until the track-0 sensor stops it.
CMDONE:
    LDA #180
    STA CUR_TRK
    LDA #0
    STA WDTRK
    STA CMD_TRK
    JMP SEKE

;; Command 2: returns the write-protect sense.
;; Out: A = nonzero if the disk is writable, 0 if it is write protected
CMDTWO:
    LDA DSKCNT
    AND #$10
    RTS

;; Command 3: sets the wanted and current head positions directly.
;; In: Y = new CMD_TRK, X = new CUR_TRK in half tracks
CMDTHR:
    STY CMD_TRK
    STX CUR_TRK
    RTS

;; Command 4: reserved, does nothing.
CMDFOR:
    RTS

;; Command 5, read address: restores the head, checks a disk is present and reads the first sector header that comes
;; by through CMDFIV, then assumes the standard number of sectors for its size (CPMSEK and MAXSEK from NSECTK, MINSEK
;; = 1). With no disk it sets MFMCMD to $0D.
CMDFVE:
    JSR CMDONE
    JSR DISKIN
    BCS CMDFVE_NO_DISK
    JSR CMDFIV
    LDA NSECTK,X
    STA CPMSEK
    STA MAXSEK
    LDA #1
    STA MINSEK
    RTS
CMDFVE_NO_DISK:
    LDA #$0D
    STA MFMCMD
    BNE ABRSK

;; Reads the next sector header with the WD1770's read-address command into MFMHDR (track, side, sector, size code and
;; two CRC bytes), converts the status, sets CUR_TRK from the header's track and falls into CONSEK.
;; Out: MFMCMD = job code, X = size code, CUR_TRK = 2 * header track
CMDFIV:
    LDA #0
    STA MFMSIZ_LO
    STA MFMSIZ_HI
    LDA #$C8
    JSR STRTWD
    LDX #0
    LDY #6
MSEEK1:
    LDA WDSTAT
    AND #3
    LSR
    BCC MRCNF
    BEQ MSEEK1
    LDA WDDAT
    STA MFMHDR,X
    INX
    DEY
    BNE MSEEK1
MRCNF:
    JSR WAITDN
    JSR CVSTAT
MSEEK3:
    LDA MFMHDR
    ASL
    STA CUR_TRK
    LDA MFMHDR+3

;; Sets MFMSIZ_LO and MFMSIZ_HI for sector size code A (MFMSIZ_LO is the last index on the final page, MFMSIZ_HI the
;; page count) and falls into ABRSK.
;; In: A = size code, 0-3 for 128-1024 bytes
;; Out: X = size code
CONSEK:
    AND #3
    TAX
    LDA SECTLO,X
    STA MFMSIZ_LO
    LDA SECTHI,X
    STA MFMSIZ_HI

;; Rebuilds DKMODE from its MFM bit, the status in MFMCMD and the sector size code X shifted to bits 4-5.
ABRSK:
    LDA DKMODE
    AND #%10000000
    ORA MFMCMD
    ORA SECKZZ,X
    STA DKMODE
    RTS

;; For each MFM size code: the index of the last byte on a sector's final page.
SECTLO:
    .byte 127,255,255,255

;; For each MFM size code: how many pages a sector takes (128-byte sectors count as one).
SECTHI:
    .byte 1,1,2,4

;; For each MFM size code: the code shifted into bits 4-5 for DKMODE.
SECKZZ:
    .byte $00,$10,$20,$30

;; For each MFM size code: the standard number of sectors per track (26, 16, 9, 5), assumed by CMDFVE.
NSECTK:
    .byte 26,16,9,5

;; Controller job codes for the WD1770's CRC-error and record-not-found bits: OK (1), checksum error (9), sector not
;; found (2), and both together (3, treated as no address mark).
MFMER:
    .byte 1,9,2,3

;; Command 7, format track: writes one MFM track with the WD1770's write-track command. With bit 6 of SWITCH set it
;; begins with an index mark (gap, sync, $C2 marks, $FC), otherwise with 60 gap bytes. Then for each sector it writes
;; the ID field (track from MFMCMD, side from bit 4 of SWITCH, sector from the table at CMDBUF+11, size code from byte
;; 5), gap 2, and a data field filled with the fill byte from byte 10, followed by a gap 3 from GAPMFM. After the last
;; of CMDBUF+7 sectors it writes gap bytes until the chip ends the track at the index.
;; Out: carry = set if the WD1770 stopped before the track was written
CMDSEV:
    LDA #$F8
    JSR STRTWD
    BIT SWITCH
    BVC NO_IND
    LDX #80
CMDSEV_INDEX_GAP:
    LDA WDSTAT
    AND #3
    LSR
    BCC V6
    BEQ CMDSEV_INDEX_GAP
    LDA #$4E
    STA WDDAT
    DEX
    BNE CMDSEV_INDEX_GAP
    LDX #12
CMDSEV_INDEX_SYNC:
    LDA WDSTAT
    AND #3
    LSR
    BCC V6
    BEQ CMDSEV_INDEX_SYNC
    LDA #0
    STA WDDAT
    DEX
    BNE CMDSEV_INDEX_SYNC
    LDX #3
CMDSEV_INDEX_C2:
    LDA WDSTAT
    AND #3
    LSR
    BCC V6
    BEQ CMDSEV_INDEX_C2
    LDA #$F6
    STA WDDAT
    DEX
    BNE CMDSEV_INDEX_C2
CMDSEV_INDEX_MARK:
    LDA WDSTAT
    AND #3
    LSR
    BCC V6
    BEQ CMDSEV_INDEX_MARK
    LDA #$FC
    STA WDDAT
    LDX #50
    NOP
CMDSEV_GAP1:
    LDA WDSTAT
    AND #3
    LSR
    BCC V6
    BEQ CMDSEV_GAP1
    LDA #$4E
    STA WDDAT
    DEX
    BNE CMDSEV_GAP1
    BEQ INNER

;; Format-track path without an index address mark: 60 gap bytes before the first sector.
NO_IND:
    LDX #60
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

; Start of the per-sector loop of CMDSEV, with Y = 1 for the first sector table entry.
INNER:
    LDY #1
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
CMD7N:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7N
    LDA #$FE
    STA WDDAT
CMD7F:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7F
    LDA MFMCMD
    STA WDDAT
CMD7E:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7E
    LDA SWITCH
    AND #%00010000
    BNE CMD7E_SIDE_ONE
    LDA #0
    .byte SKIP2
CMD7E_SIDE_ONE:
    LDA #1
    STA WDDAT
CMD7D:
    LDA WDSTAT
    AND #3
    LSR
    BCC V2
    BEQ CMD7D
    LDA CMDBUF+10,Y
    STA WDDAT
CMD7C:
    LDA WDSTAT
    AND #3
    LSR
V2:
    BCC V3
    BEQ CMD7C
    LDA CMDBUF+5
    STA WDDAT
CMD7B:
    LDA WDSTAT
    AND #3
    LSR
    BCC V3
    BEQ CMD7B
    LDA #$F7
    STA WDDAT
    LDX #22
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
CMD7A:
    LDA WDSTAT
    AND #3
    LSR
    BCC V4
    BEQ CMD7A
    LDA #$FB
    STA WDDAT
    STY TEMP
    LDY MFMSIZ_HI
    NOP
CMD750:
    LDA WDSTAT
    AND #3
    LSR
V4:
    BCC V5
    BEQ CMD750
    LDA CMDBUF+10
    STA WDDAT
    CPX MFMSIZ_LO
    BEQ CMD75X
    INX
    JMP CMD750
CMD75X:
    INX
    DEY
    BNE CMD750
CMD7FF:
    LDA WDSTAT
    AND #3
    LSR
    BCC V5
    BEQ CMD7FF
    LDA #$F7
    STA WDDAT
    LDY CMDBUF+5
    LDA GAPMFM,Y
    LDY TEMP
    TAX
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
    CPY CMDBUF+7
    BEQ FINMFM
    INY
    JMP MAIN7

;; Pads the rest of the formatted track with gap bytes until the WD1770 stops.
FINMFM:
    LDA WDSTAT
    AND #3
    LSR
    BCC VFIN
    BEQ FINMFM
    CLC
    LDA #$4E
    STA WDDAT
    JMP FINMFM
VFIN:
    JSR WAITDN
    CLC
    .byte SKIP1
V5:
    SEC
    RTS

;; Gap 3 length for each MFM size code (7, 12, 23, 44 bytes); the smallest gaps that still work on a drive turning 2
;; percent fast.
GAPMFM:
    .byte 7,12,23,44

;; Default number of sectors per track for each MFM size code (26, 16, 9, 5), used by CMDEIG.
NUMSEK:
    .byte 26,16,9,5

;; Command 8, format disk (the burst Format MFM command). If PRCMD found the disk write protected it returns the error
;; at once. Otherwise it frees the channels of secondary addresses 1 to 14 and fills in defaults for the parameters
;; the command left out: interleave 0, 256-byte sectors, last track 39, the standard sector count for the size,
;; logical starting track 0, track offset 0 and fill byte $E5. Then it formats side 0 and, if bit 5 of SWITCH asks for
;; a double-sided disk, side 1, and restores the head. On entry: CMDBUF holds the burst command, byte 3 the mode and
;; starting sector, bytes 4-10 the optional interleave, size, last track, sector count, starting track, offset and
;; fill byte, then an optional sector table.
;; Out: carry = set when refused for write protection
CMDEIG:
    LDA SWITCH
    AND #%00001000
    BEQ CMDEIG_PARSE
    LDX CTL_DAT
    STX MFMCMD
    SEC
    RTS
CMDEIG_PARSE:
    JSR CLRCHN
    LDA CMDSIZ
    SEC
    SBC #4
    TAY
    BEQ CP00
    DEY
    BEQ SZ00
    LDA #0
    STA MFMCMD
    LDA CMDBUF+5
    JSR CONSEK
    DEY
    BEQ LT00
    DEY
    BEQ NS00
    DEY
    BEQ ST00
    DEY
    BEQ S00
    DEY
    BEQ FL00
    JMP START8

;; Format default chain: each entry point fills in one omitted parameter and falls through to the next (CP00
;; interleave, SZ00 size, LT00 last track, NS00 sector count, ST00 starting track, S00 offset, FL00 fill byte).
CP00:
    LDA #0
    STA CMDBUF+4
SZ00:
    LDA #0
    STA MFMCMD
    LDA #1
    STA CMDBUF+5
    JSR CONSEK
LT00:
    LDA #39
    STA CMDBUF+6
NS00:
    LDA NUMSEK,X
    STA CMDBUF+7
ST00:
    LDA #0
    STA CMDBUF+8
    STA WDTRK
S00:
    LDA #0
    STA CMDBUF+9
FL00:
    LDA #$E5
    STA CMDBUF+10

;; Formats side 0, then side 1 when bit 5 of SWITCH asks for a double-sided disk and side 0 went well, and finally
;; restores the head. The LDA MFMCMD before the error test has no effect; the test uses X from GO_FMT.
START8:
    JSR GO_FMT
    LDA MFMCMD
    CPX #2
    BCS START8_RESTORE
    LDA SWITCH
    AND #%00100000
    BEQ START8_RESTORE
    LDA SWITCH
    ORA #%00010000
    STA SWITCH
    JSR SEL_SID
    JSR GO_FMT
START8_RESTORE:
    JMP CMDONE

;; Formats every track of one side: checks a disk is present, restores, builds the sector table unless the command
;; supplied one (bit 6 of byte 3), steps the optional track offset, then formats and verifies each track from the
;; starting to the last logical track, stopping if the disk is changed (bit 0 of IFR1). With bit 7 of SWITCH set and
;; fewer than 40 tracks formatted it also steps one track further and erases it with the GCR routine JCLEAR. -03
;; called JCLEAR and KILL directly; -05 calls PTCH0D, which also sets the CA2 control bits of PCR2 around them (for
;; the SO line, by the listing's note).
;; Out: X = MFMCMD = 0 if all went well, 6 for an error
GO_FMT:
    JSR DISKIN
    BCS C_801
    LDA #1
    STA IFR1
    JSR CMDONE
    LDA CMDBUF+8
    STA MFMCMD
    STA WDTRK
    BIT CMDBUF+3
    BVS GO_FMT_OFFSET
    JSR SECTCV
    BCS C_801
GO_FMT_OFFSET:
    LDA CMDBUF+9
    AND #$7F
    BEQ C_800
    CLC
    ADC CMD_TRK
    STA CMD_TRK
    JSR SEKE
C_800:
    SEI
    LDA IFR1
    LSR
    BCS C_801
    JSR CMDSEV
    BCS C_801
    LDA IFR1
    LSR
    BCS C_801
    JSR VERFMT
    BCS C_801
    LDA IFR1
    LSR
    BCS C_801
    LDA MFMCMD
    CMP CMDBUF+6
    BEQ C_802
    INC CMD_TRK
    INC WDTRK
    INC MFMCMD
    JSR SEKE
    JMP C_800
C_802:
    BIT SWITCH
    BPL C_803
    SEC
    LDA CMDBUF+6
    SBC CMDBUF+8
    CMP #39
    BCS C_803
    INC CMD_TRK
    JSR SEKE
    LDX #28
.if REVISION = 3
    JSR JCLEAR
    JSR KILL
.else
    JSR PTCH0D
    NOP
    NOP
    NOP
.endif
C_803:
    LDX #0
    .byte SKIP2
C_801:
    LDX #6
    STX MFMCMD
    JMP UPINST

;; Command 9, read sector (the burst Read command on an MFM disk). For each requested sector it reads the sector into
;; the buffer at $0300 (unless bit 5 of SWITCH asks for the buffer only), stores the status, gives up through FINBAD
;; on an error unless bit 6 of SWITCH says to ignore errors, sends the status byte to the host and, unless bit 7 of
;; SWITCH is set, the sector's bytes with HSKRD. It steps through CMDBUF+5 sectors with SECTNX and finally seeks to
;; the optional next track.
CMDNIN:
    LDA SWITCH
    AND #%00100000
    BNE C_904
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
    LDA CMDBUF+3
    STA WDTRK
    LDA CMDBUF+4
    STA WDSEC
    LDA #$88
    JSR STRTWD
    NOP
C_900:
    LDA WDSTAT
    AND #3
    LSR
    BCC C_902
    AND #1
    BEQ C_900
    LDA WDDAT
    STA (BUFPNT),Y
    CPY MFMSIZ_LO
    BEQ C_901
    INY
    BNE C_900
C_901:
    INY
    DEX
    BEQ C_902
    INC BUFPNT+1
    JMP C_900
C_902:
    JSR WAITDN
    JSR CVSTAT
    JSR UPINST
    BIT SWITCH
    BVS C_905
    CPX #2
    BCC C_905
    JMP FINBAD
C_905:
    JSR HSKRD
    LDA SWITCH
    BMI C_906
C_904:
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
C_907:
    LDA (BUFPNT),Y
    STA CTL_DAT
    JSR HSKRD
    CPY MFMSIZ_LO
    BEQ C_908
    INY
    BNE C_907
C_908:
    INY
    DEX
    BEQ C_906
    INC BUFPNT+1
    JMP C_907
C_906:
    DEC CMDBUF+5
    BEQ CMD9EX
    JSR SECTNX
    JMP CMDNIN
CMD9EX:
    JMP CHCSEE

;; Command 10, write sector (the burst Write command on an MFM disk). For each sector it receives the data from the
;; host over the fast serial bus into $0300 (unless bit 7 of SWITCH is set), then, unless bit 5 of SWITCH asks for the
;; buffer only, writes it to the disk and verifies it. It fails through FAIL if PRCMD found the disk write protected,
;; reports error 7 if the disk was changed or the verify failed, and sends the status to the host after every sector,
;; stopping on an error unless bit 6 of SWITCH says to ignore errors. In -03 the verify through CMDELE was always
;; done; -05 goes through PTCH60, which skips it when VERTOG is nonzero.
CMDTEN:
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
    LDA SWITCH
    BMI C_100
C_101:
    LDA PB
    EOR #CLKOUT
    BIT ICR
    STA PB
C_103:
    LDA PB
    BPL C_102
    JSR TSTATN
C_102:
    LDA ICR
    AND #8
    BEQ C_103
    LDA SDR
    STA (BUFPNT),Y
    CPY MFMSIZ_LO
    BEQ C_104
    INY
    BNE C_101
C_104:
    INY
    DEX
    BEQ C_100
    INC BUFPNT+1
    JMP C_101
C_100:
    LDA SWITCH
    AND #%00100000
    BNE C_105
    LDA SWITCH
    AND #%00001000
    BEQ C_112
    LDX CTL_DAT
    JMP FAIL
C_112:
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
    LDA CMDBUF+3
    STA WDTRK
    LDA CMDBUF+4
    STA WDSEC
    LDA IFR1
    LSR
    BCS C_110
    LDA #$A8
    JSR STRTWD
CMD10:
    LDA WDSTAT
    AND #3
    LSR
    BCC C_110
    AND #1
    BEQ CMD10
    LDA (BUFPNT),Y
    STA WDDAT
    CPY MFMSIZ_LO
    BEQ CMD100
    INY
    BNE CMD10
CMD100:
    INY
    DEX
    BEQ C_108
    INC BUFPNT+1
    JMP CMD10
C_108:
    LDA IFR1
    LSR
    BCS C_110
.if REVISION = 3
    JSR CMDELE
.else
    JSR PTCH60
.endif
    BCC C_109
C_110:
    JSR SPOUT
    LDX #7
    BNE C_111
C_109:
    JSR SPOUT
    JSR CVSTAT
C_111:
    STX MFMCMD
    JSR UPINST
    JSR HSKRD
    JSR BURST
    JSR SPINP
    BIT SWITCH
    BVS C_105
    CPX #2
    BCS C_107
C_105:
    DEC CMDBUF+5
    BEQ C_106
    JSR SECTNX
    JMP CMDTEN
C_106:
    JMP CHCSEE
C_107:
    RTS

;; Command 11: reads back the sector just written and compares it with the buffer at $0300, aborting the WD1770 on the
;; first difference. Track and sector come from CMDBUF+3 and CMDBUF+4. The carry it returns does not reflect the
;; result: as the code reads, a good compare leaves carry set, which CMDTEN treats as a verify error (it looks like a
;; bug in the ROM, but that is not certain).
;; Out: MFMCMD = 0 if equal, 7 for a difference
CMDELE:
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
    LDA CMDBUF+3
    STA WDTRK
    LDA CMDBUF+4
    STA WDSEC
CMD_11:
    LDA #$88
    JSR STRTWD
C_1100:
    LDA WDSTAT
    AND #3
    LSR
    BCC C_1101
    AND #1
    BEQ C_1100
    LDA WDDAT
    CMP (BUFPNT),Y
    BNE C_1101
    CPY MFMSIZ_LO
    BEQ C_1102
    INY
    BNE C_1100
C_1102:
    INY
    DEX
C_1103:
    BEQ C_1104
    INC BUFPNT+1
    JMP C_1100
C_1101:
    LDA #$D0
    STA WDSTAT
    JSR JSLOWD
    LDX #7
    .byte SKIP2
C_1104:
    LDX #0
    STX MFMCMD
    JMP WAITDN

;; Command 12: reads the sector whose number is already in the WD1770's sector register and checks every byte equals
;; the format fill byte in CMDBUF+10. Used by VERFMT. In -03 the byte count ran Y down from MFMSIZ_LO and stopped when
;; it went negative, so for sectors of 256 bytes or more only the first byte of each page was checked.
;; Out: MFMCMD = 0 if the sector holds only fill bytes, 7 otherwise
CMDTWV:
    LDA #3
    STA BUFPNT+1
    LDY #0
    STY BUFPNT
    LDX MFMSIZ_HI
CMD_12:
.if REVISION = 3
    LDY MFMSIZ_LO
    LDA #$88
    JSR STRTWD
C_1200:
    LDA WDSTAT
    AND #3
    LSR
    BCC C_1201
    AND #1
    BEQ C_1200
    LDA WDDAT
    CMP CMDBUF+10
    BNE C_1201
    DEY
    BPL C_1200
    DEX
    BEQ C_1204
    LDY MFMSIZ_LO
    INC BUFPNT+1
    JMP C_1200
.else
    LDA #$88
    JSR STRTWD
C_1200:
    LDA WDSTAT
    AND #3
    LSR
    BCC C_1201
    AND #1
    BEQ C_1200
    LDA WDDAT
    CMP CMDBUF+10
    BNE C_1201
    CPY MFMSIZ_LO
    BEQ C_1202
    INY
    BNE C_1200
C_1202:
    INY
    DEX
C_1203:
    BEQ C_1204
    INC BUFPNT+1
    JMP C_1200
.endif
C_1201:
    LDA #$D0
    STA WDSTAT
    JSR JSLOWD
    LDX #7
    .byte SKIP2
C_1204:
    LDX #0
    STX MFMCMD
    JMP WAITDN

;; Command 13: builds the table of a track's sector numbers for the burst query-disk-format command. It restores,
;; seeks to track CMDBUF+3 if bit 7 of SWITCH is set, reads one header to know where to stop, then reads headers and
;; stores their sector numbers at CMDBUF+11 until that sector comes round again (at most 31). Sets CPMSEK to the count
;; and CMD_TRK to the logical track from the last header.
;; Out: X = MFMCMD = 0 if all went well, 2 if no header could be read or the track has too many sectors
CMDTHI:
    PHP
    SEI
    JSR CMDONE
    BIT SWITCH
    BPL CMDTHI_READ_FIRST
    LDA CMDBUF+3
    STA CMD_TRK
    JSR SEKE
CMDTHI_READ_FIRST:
    LDA #0
    STA CPMSEK
    JSR CMDFIV
    LDX MFMCMD
    CPX #2
    BCS CMDTHI_FAIL
    LDA MFMHDR+2
    STA CMD_SEC
CMDTHI_NEXT_HEADER:
    JSR CMDFIV
    LDA MFMHDR+2
    LDY CPMSEK
    STA CMDBUF+11,Y
    INC CPMSEK
    CPY #31
    BCS CMDTHI_FAIL
    CMP CMD_SEC
    BNE CMDTHI_NEXT_HEADER
    LDA MFMHDR
    STA CMD_TRK
    LDX #0
    .byte SKIP2
CMDTHI_FAIL:
    LDX #2
    STX MFMCMD
    PLP
    RTS
