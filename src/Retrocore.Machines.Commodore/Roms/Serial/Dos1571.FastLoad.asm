; COMMODORE 1571 DOS 3.0: THE FAST LOADER ($8FA4-$92B9)

; The utility loader, the burst fast load of a file and the ROM signature check.

;; U0>S: sets the DOS's sector interleave for files, SECINC, from the command's fifth byte (CMDBUF+4).
CMDSEC:
    LDA CMDBUF+4
    STA SECINC
    RTS

;; U0>R: sets the number of read retries, REVCNT, from the command's fifth byte (CMDBUF+4).
CMDRET:
    LDA CMDBUF+4
    STA REVCNT
    RTS

; U0>T: goes to SIGNATURE to test the ROM.
SIGN:
    JMP SIGNATURE

; U0>H0 and U0>H1: selects side 0 or side 1 of the disk (POTA1 bit 2), which is allowed only in 1541 mode; at 2 MHz,
; or with a parameter other than '0' or '1', it gives 31 SYNTAX ERROR. The drive is then initialised again (INITDR)
; unless bit 7 of the burst command byte (SWITCH) is set. The User's Guide says this works in 1571 mode only; the code
; refuses it there.
HEADS:
    SEI
    LDA POTA1
    AND #$20
    BNE UTLBAD
    LDA CMDBUF+4
    CMP #'1'
    BEQ HEADS_SIDE1
    CMP #'0'
    BNE UTLBAD
    LDA POTA1
    AND #$FF-$04
    STA POTA1
    CLI
    BIT SWITCH
    BPL HEADS_INIT
    RTS
HEADS_SIDE1:
    LDA POTA1
    ORA #$04
    STA POTA1
    CLI
    BIT SWITCH
    BMI HEADS_RETURN
HEADS_INIT:
    JMP INITDR
HEADS_RETURN:
    RTS

;; The U0> burst command (CMDTBB index 30, the third character '>'), the U0> utility commands, dispatched on the
;; fourth character: S (CMDSEC), R (CMDRET), T (SIGN), M (MODES), H (HEADS), and otherwise a new device number 4-30,
;; which sets TLKADR to $40 plus it and LSNADR to $20 plus it. A command shorter than four characters, or a number out
;; of range, gives 31 SYNTAX ERROR. It is the one burst command taken in 1541 mode too. New in -05 (PTCH61): U0>V0 and
;; U0>V1 set the write-verify switch VERTOG, in 1571 mode only; -03 went straight to the device-number test.
CHGUTL:
    LDX CMDSIZ
    CPX #4
    BCC UTLBAD
    LDA CMDBUF+3
    CMP #'S'
    BEQ CMDSEC
    CMP #'R'
    BEQ CMDRET
    CMP #'T'
    BEQ SIGN
    CMP #'M'
    BEQ MODES
    CMP #'H'
    BEQ HEADS
.if REVISION = 3
    TAY
    CPY #4
.else
    JMP PTCH61
.endif

;; The device-number check, where PTCH61 returns: with the carry from CPY #4, refuses numbers below 4 and from 31 up.
;; In: Y = the new device number, carry = clear when it is below 4
RTCH61:
    BCC UTLBAD
    CPY #31
    BCS UTLBAD
    LDA #$40
    STA TLKADR
    LDA #$20
    STA LSNADR
    TYA
    CLC
    ADC TLKADR
    STA TLKADR
    TYA
    CLC
    ADC LSNADR
    STA LSNADR
    RTS

;; Gives 31 SYNTAX ERROR (BADCMD through CMDERR) for a bad U0> utility command.
UTLBAD:
    LDA #BADCMD
    JMP CMDERR

; U0>M0 and U0>M1: switches the drive between 1541 mode and 1571 mode. M0 sets 1 MHz (POTA1 bit 5 clear), waits, puts
; back the 1541 interrupt handler and settings (PTCH10) and sets LOCK bit 7. M1 sets 2 MHz, sends interrupts to JIRQ,
; sets VIA 2 timer 1 for 2 MHz (TIM2), clears LOCK bit 7 and NXTST. Either way the drive is then initialised (INITDR)
; unless bit 7 of SWITCH is set; any other parameter gives 31 SYNTAX ERROR.
MODES:
    SEI
    LDA CMDBUF+4
    CMP #'1'
    BEQ MODES_1571
    CMP #'0'
    BNE UTLBAD
    LDA POTA1
    AND #$FF-$20
    STA POTA1
    JSR JSLOWD
    JSR PTCH10
    LDA LOCK
    ORA #$80
    STA LOCK
    CLI
    BIT SWITCH
    BPL MODES_INIT
    RTS
MODES_1571:
    LDA POTA1
    ORA #$20
    STA POTA1
    JSR JSLOWD
    LDA #<JIRQ
    STA IRQJMP
    LDA #>JIRQ
    STA IRQJMP+1
    LDA #TIM2
    STA T1HL2
    STA T1HC2
    LDA LOCK
    AND #$FF-$80
    STA LOCK
    LDA #0
    STA NXTST
    CLI
    BIT SWITCH
    BMI MODES_RETURN
MODES_INIT:
    JMP INITDR
MODES_RETURN:
    RTS

;; The U0? burst command (CMDTBB index 31, the third character '?'), the fast load: finds the file named after "U0?"
;; and sends it to the host over the fast bus. Each block goes as a status byte (the job's status, 0 or 1 when good)
;; and then its 254 data bytes; the last block goes as $1F, a byte count and the data. A name of "*" loads the file
;; loaded last again, from PRGTRK and PRGSEC. The file must be a program file unless bit 7 of the command byte
;; (SWITCH) is set. A missing file or drive sends status 2 and gives 62 FILE NOT FOUND or 74 DRIVE NOT READY
;; (SYS_ERR); a disk error sends the job's status and reports it (CTR_ERR). While the file is looked up FASTSR bit 7
;; is set (patches use it to report a directory error to the host), and bit 0 marks the first block: it is cleared
;; before the status byte of a first block that is not the last, and END_OF_FILE tests it to leave out a one-block
;; file's load address. In -03 PATTYP was compared with 2 as it stands, so a locked or unclosed program file, or a
;; name with wildcards, counted as not found unless bit 7 was set; -05 masks the type with TYPMSK in PTCH56.
FSTLOAD:
    JSR SPOUT
    JSR SET_FIL
    BCS FSTLOAD_NO_DRIVE
    JSR AUTOI
    LDA NODRV
    BNE FSTLOAD_NO_DRIVE
    LDA FASTSR
    ORA #$81
    STA FASTSR
    JSR FINDBUF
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
    STA LSTDRV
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
    LDA FASTSR
    AND #$7F
    STA FASTSR
    BIT SWITCH
    BMI FSTLOAD_CHECK_FOUND
.if REVISION = 3
    LDA PATTYP
    CMP #2
.else
    JSR PTCH56
    NOP
.endif
    BNE FSTLOAD_NOT_FOUND
FSTLOAD_CHECK_FOUND:
    LDA FILTRK
    BNE FSTLOAD_START
FSTLOAD_NOT_FOUND:
    LDX #%00000010
    .byte SKIP2
FSTLOAD_NO_DRIVE:
    LDX #%00001111
    JMP SYS_ERR
FSTLOAD_START:
    STA PRGTRK
    PHA
    JSR SET_BUF
    PLA
    LDX CHANNEL
    STA HDRS,X
    LDA FILSEC
    STA PRGSEC
    STA HDRS+1,X
    LDA #READ
    STA CMDBUF+2
    STA CTL_CMD
FSTLOAD_READ_BLOCK:
    CLI
    LDX JOBNUM
    LDA CTL_CMD
    STA JOBS,X
    JSR STBCTR
    CPX #2
    BCC FSTLOAD_SEND_BLOCK
    JMP CTR_ERR
FSTLOAD_SEND_BLOCK:
    SEI
    LDY #0
    LDA (DIRBUF),Y
    BEQ END_OF_FILE
    LDA FASTSR
    AND #$FE
    STA FASTSR
    JSR HANDSK
    LDY #2
FSTLOAD_SEND_DATA:
    LDA (DIRBUF),Y
    TAX
    JSR HANDSK
    INY
    BNE FSTLOAD_SEND_DATA
    LDX CHANNEL
    LDA (DIRBUF),Y
    CMP HDRS,X
    BEQ FSTLOAD_SAME_TRACK
    LDY #READ
    .byte SKIP2
FSTLOAD_SAME_TRACK:
    LDY #FREAD
    STY CTL_CMD
    STA HDRS,X
    LDY #1
    LDA (DIRBUF),Y
    STA HDRS+1,X
    JMP FSTLOAD_READ_BLOCK

;; The fast load's last block (its link track is 0): sends $1F, then the count and the data. When the last block is
;; also the first, the count sent leaves out the two load-address bytes, which follow it, and then the data; otherwise
;; the count is the number of data bytes and the data follow. Then closes the load channel and ends with ENDCMD. A
;; one-block file holding only its load address would send a count of 0 and then 256 bytes, since the loop counts down
;; before testing (not checked on hardware).
END_OF_FILE:
    LDX #$1F
    JSR HANDSK
    LDA #1
    BIT FASTSR
    BEQ END_OF_FILE_COUNT
    TAY
    LDA (DIRBUF),Y
    SEC
    SBC #3
    STA CTL_DAT
    TAX
    JSR HANDSK
    INY
    LDA (DIRBUF),Y
    TAX
    JSR HANDSK
    INY
    LDA (DIRBUF),Y
    TAX
    JSR HANDSK
    LDY #4
    BNE END_OF_FILE_SEND_DATA
END_OF_FILE_COUNT:
    LDY #1
    LDA (DIRBUF),Y
    TAX
    DEX
    STX CTL_DAT
    JSR HANDSK
    LDY #2
END_OF_FILE_SEND_DATA:
    LDA (DIRBUF),Y
    TAX
    JSR HANDSK
    INY
    DEC CTL_DAT
    BNE END_OF_FILE_SEND_DATA
    LDA #0
    STA SA
    JSR CLOSE
    JMP ENDCMD

;; A disk error during the fast load: sends the job's status as the block's status byte, closes the channel on
;; secondary address 0 and reports the error with ERROR. Also reached from PTCH46.
;; In: X = the job's status, JOBNUM = the job
CTR_ERR:
    SEI
    STX CTL_DAT
    JSR HANDSK
    LDA #0
    STA SA
    JSR CLOSE
    LDX JOBNUM
    LDA CTL_DAT
    JMP ERROR

;; The fast load could not start: sends status 2 to the host whatever the cause, closes the channel on secondary
;; address 0, and gives 62 FILE NOT FOUND for status 2 or 74 DRIVE NOT READY for any other.
;; In: X = 2 for file not found, $0F for no drive
SYS_ERR:
    SEI
    STX CTL_DAT
    LDX #2
    JSR HANDSK
    LDA #0
    STA SA
    JSR CLOSE
    LDA CTL_DAT
    CMP #2
    BEQ SYS_ERR_NOT_FOUND
    LDA #NODRIV
    .byte SKIP2
SYS_ERR_NOT_FOUND:
    LDA #FLNTFD
    JMP CMDERR

;; Opens a read channel with one buffer on secondary address 0, as a LOAD does, and points DIRBUF+1 at its buffer's
;; page.
;; Out: DIRBUF+1 = the buffer's page
FINDBUF:
    LDA #0
    STA SA
    LDA #1
    JSR GETRCH
    TAX
    LDA BUFIND,X
    STA DIRBUF+1
    RTS

;; Derives the fast load's job from its buffer: JOBNUM is the buffer page less 3, CHANNEL is twice that (the job's
;; offset in HDRS), and DIRBUF's low byte is 0.
SET_BUF:
    LDA DIRBUF+1
    SEC
    SBC #3
    STA JOBNUM
    ASL
    STA CHANNEL
    LDA #0
    STA DIRBUF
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

;; Sends X to the host over the fast bus with the burst handshake, like HSKRD: waits until the host's CLK differs from
;; the state kept in FASTSR bit 2, writes the byte to SDR, flips FASTSR bit 2 and waits for the 6526 to finish. If ATN
;; is pulled meanwhile it goes to the ATN handler through PTCH30 and does not return.
;; In: X = the byte
HANDSK:
HANDSK_WAIT_CLOCK:
    LDA PB
    CMP PB
    BNE HANDSK_WAIT_CLOCK
    AND #$FF
    BMI HANDSK_ATN
    EOR FASTSR
    AND #4
    BEQ HANDSK_WAIT_CLOCK
    STX SDR
    LDA FASTSR
    EOR #4
    STA FASTSR
    LDA #8
HANDSK_WAIT_SENT:
    BIT ICR
    BEQ HANDSK_WAIT_SENT
    RTS
HANDSK_ATN:
    JMP PTCH30

; U0>T and the $BF00 jump table: the ROM self-test. Runs every byte from $8006 to $FFFF through a 16-bit signature
; register (a shift register fed back from bits 15, 11, 8 and 6, kept in $00 and $01, with $02 and $03 as work bytes)
; and compares the result with the two bytes at SIGNATURE_LO and SIGNATURE_HI. The pointer starts at $8003 with Y = 3,
; so the first byte taken is $8006, not $8003 as the listing's comment intends, and the last three reads wrap round to
; $0000-$0002, the register itself. On a match it clears $00-$03 and returns with the caller's flags; on a mismatch it
; blinks the LED (SIG_ERR) and never returns.
SIGNATURE:
    PHP
    SEI
    LDX #0
    STX $00
    STX $01
    LDA #3
    STA IP
    TAY
    LDA #$80
    STA IP+1
SIGNATURE_NEXT_BYTE:
    LDA (IP),Y
    STA $02
    LDX #8
SIGNATURE_NEXT_BIT:
    LDA $02
    AND #1
    STA $03
    LDA $01
    BPL SIGNATURE_TAP_BIT8
    INC $03
SIGNATURE_TAP_BIT8:
    ROR
    BCC SIGNATURE_TAP_BIT11
    INC $03
SIGNATURE_TAP_BIT11:
    ROR
    ROR
    ROR
    BCC SIGNATURE_TAP_BIT6
    INC $03
SIGNATURE_TAP_BIT6:
    LDA $00
    ROL
    ROL
    BCC SIGNATURE_SHIFT
    INC $03
SIGNATURE_SHIFT:
    ROR $03
    ROL $00
    ROL $01
    ROR $02
    DEX
    BNE SIGNATURE_NEXT_BIT
    INC IP
    BNE SIGNATURE_NEXT_BYTE
    INC IP+1
    BNE SIGNATURE_NEXT_BYTE
    DEY
    DEY
    DEY
    LDA $00
    CMP SIGNATURE_LO
    BNE SIG_ERR
    LDA $01
    CMP SIGNATURE_HI
    BNE SIG_ERR
    STY $00
    STY $01
    STY $02
    STY $03
    PLP
    RTS

;; The ROM signature does not match: blinks the LED four times over and over through PERR (TEMP = 3) until the drive
;; is reset.
SIG_ERR:
    LDX #3
    STX TEMP
    JMP PERR
