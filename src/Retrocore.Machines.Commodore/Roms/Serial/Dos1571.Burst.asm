; COMMODORE 1571 DOS 3.0: THE FAST SERIAL BUS AND THE BURST COMMANDS ($8000-$86B8)

; The signature and its credits, the serial bus's ATN, talk and listen routines with the fast bus, and the burst
; commands (U0) with their utilities.

.if REVISION = 3
    .byte $92,$25
.else
    .byte $F2,$68
.endif
    .byte "S/W - DAVID G SIRACUSA",$0D,"H/W - GREG BERLIN",$0D,"1985",$0D

;; The U0 command, reached by a jump from USER: the burst command dispatcher. With a command of three or more
;; characters, the third (the burst command byte) goes to SWITCH, and its low five bits pick a handler from CMDTBB and
;; a job code or flag byte from CMDCTL, which replaces the command byte in CMDBUF. In 1541 mode (1 MHz) only entry 30,
;; the U0> utility commands, is taken; every other command, and a plain U0, falls to REALUS. FASTSR's bits 2 and 4 are
;; cleared before the handler runs. In -03 the handler was entered by a plain JMP (IP), so it returned straight to the
;; command level without ENDCMD; -05 calls it through PTCH65, which ends with ENDCMD.
BURST_ROUTINES:
    LDA CMDSIZ
    CMP #3
    BCC REALUS
    LDA CMDBUF+2
    STA SWITCH
    AND #$1F
    TAX
    ASL
    TAY
    LDA CMDTBB,Y
    STA IP
    LDA CMDTBB+1,Y
    STA IP+1
    CPX #30
    BEQ BURST_ROUTINES_DISPATCH
    LDA POTA1
    AND #$20
    BEQ REALUS
BURST_ROUTINES_DISPATCH:
    LDA FASTSR
    AND #$EB
    STA FASTSR
    LDA CMDCTL,X
    STA CMDBUF+2
.if REVISION = 3
    JMP (IP)
.else
    JMP PTCH65
.endif

;; Points USRJMP back at UBLOCK, the ROM's table of user command vectors, and returns: what a plain U0 does, as on the
;; 1541, and what any burst command does in 1541 mode.
REALUS:
    LDA #<UBLOCK
    STA USRJMP
    LDA #>UBLOCK
    STA USRJMP+1

; A bare RTS: the handler for the burst command slots that have no function (the interleave and inquire-status codes
; with bit 4 set).
UNUSED:
    RTS

;; One byte per burst command index 0-31 (the command byte's low five bits), stored over CMDBUF+2 before the handler
;; runs and passed to it in A: a job code with bit 0 for the drive (READ $80, WRITE $90, SEEK $B0, $F0 for format),
;; which FSTRD and FSTWRT put in CMD and which STBRET issues again when it retries a failed job. Query disk format has
;; SEEK ($B0) and the fast load READ ($80); the other slots hold just the drive bit.
CMDCTL:
    .byte $80,$81,$90,$91,$B0,$B1,$F0,$F1,$00,$01,$B0,$01,$00,$01,$00,$01
    .byte $80,$81,$90,$91,$B0,$B1,$F0,$F1,$00,$01,$B0,$01,$00,$01,$00,$80

;; The burst command handlers, one word per command index 0-31: read, write, inquire disk, format, interleave, query
;; disk format, inquire status and backup, each for drive 0 and drive 1 (drive 1 of read, write, seek and query gets
;; NDKRD or NDKWRT, the no-drive answer), first with bit 4 clear and then with it set. Index 30 is CHGUTL (the U0>
;; utilities) and 31 is FSTLOAD. The -03 jump table at $BF00 has a JMP CMDTBB, a jump into this data; -05 replaced it
;; with LDA CMDTBB.
CMDTBB:
    .word FSTRD
    .word NDKRD
    .word FSTWRT
    .word NDKWRT
    .word FSTSEK
    .word NDKRD
    .word FSTFMT
    .word FSTFMT
    .word CPMINT
    .word CPMINT
    .word QUERDK
    .word NDKRD
    .word INQST
    .word NDKRD
    .word DUPLC1
    .word DUPLC1
    .word FSTRD
    .word NDKRD
    .word FSTWRT
    .word NDKWRT
    .word FSTSEK
    .word NDKRD
    .word FSTFMT
    .word FSTFMT
    .word UNUSED
    .word UNUSED
    .word QUERDK
    .word NDKRD
    .word UNUSED
    .word UNUSED
    .word CHGUTL
    .word FSTLOAD

;; The 1571-mode ATN handler, reached from PTCH30 when the drive runs at 2 MHz; the 1541-mode one is ATNSRV. It does
;; what the 1541's ATN service does (resets the stack, acknowledges ATN, takes the bus commands with JACPTR, closes a
;; channel on a CLOSE secondary address), with these additions: the fast serial port is set to input, and UNLISTEN and
;; UNTALK clear the fast-host flag (FASTSR bit 6). When ATN ends, a listener whose host has said it is fast first
;; answers with REQFST, then listens with JLISTEN; a talker talks with JTALK, with JSLOWD delays around it for slower
;; hosts. It never returns.
JATNSRV:
    SEI
    LDA #0
    STA ATNPND
    STA LSNACT
    STA TLKACT
    LDX #TOPWRT
    TXS
    JSR SPINP
    LDA #$80
    STA EOIFLG
    STA ATNMOD
    JSR CLKHI
    JSR DATLOW
    LDA PB
    ORA #ATNA
    STA PB
JATNSRV_WAIT_CLK_HIGH:
    LDA PB
    BPL A2
    AND #CLKIN
    BNE JATNSRV_WAIT_CLK_HIGH
A3:
    JSR JACPTR+3
    CMP #UNLSN
    BNE A4
    LDA FASTSR
    AND #$FF-$40
    STA FASTSR
    LDA #0
    STA LSNACT
    BEQ A6
A4:
    CMP #UNTLK
    BNE A5
    LDA FASTSR
    AND #$FF-$40
    STA FASTSR
    LDA #0
    STA TLKACT
A6:
    JMP A9
A5:
    CMP TLKADR
    BNE A7
    LDA #1
    STA TLKACT
    LDA #0
    STA LSNACT
    BEQ A8
A7:
    CMP LSNADR
    BNE A10
    LDA #1
    STA LSNACT
    LDA #0
    STA TLKACT
    BEQ A8
A10:
    TAX
    AND #$60
    CMP #$60
    BNE A11
    TXA
    STA ORGSA
    AND #$0F
    STA SA
    LDA ORGSA
    AND #$F0
    CMP #$E0
    BNE A9
    CLI
    JSR CLOSE
    SEI
A8:
    BIT PB
    BMI A3

;; The point where ATN has ended: clears ATNMOD, releases the ATN acknowledge and goes on as listener, talker, or to
;; JILERR. PTCH45 jumps here in 1571 mode.
A2:
    LDA #0
    STA ATNMOD
    LDA PB
    AND #$FF-ATNA
    STA PB
    LDA LSNACT
    BEQ A12
    BIT FASTSR
    BVC A14
    JSR REQFST
A14:
    JSR JLISTEN
    JMP XIDLE
A12:
    LDA TLKACT
    BEQ A13
    JSR DATHI
    JSR CLKLOW
    JSR JSLOWD
    JSR JTALK
    JSR JSLOWD
A13:
    JMP JILERR

;; A byte under ATN that is none of the drive's addresses nor a secondary address: releases every bus line (PB = $10
;; keeps only the ATN acknowledge) and waits for ATN to end.
A11:
    LDA #$10
    STA PB

;; Waits for ATN to be released, then goes to A2.
A9:
    BIT PB
    BPL A2
    BMI A9

;; Tells a C128 that this drive is fast: waits for the host to release CLK, switches the fast serial port to output
;; and shifts out a $00 byte, then waits for it to be sent and switches back to input (falls into SLOWB and SPINP).
;; Called by JATNSRV before listening when the host has sent a fast byte under ATN.
REQFST:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BNE REQFST
    JSR SPOUT
    LDA #0
    STA SDR

;; Waits for the 6526 to finish shifting out a byte (its serial-port interrupt flag), then falls into SPINP.
SLOWB:
    LDA #8
SLOWB_WAIT_SENT:
    BIT ICR
    BEQ SLOWB_WAIT_SENT

;; Turns the fast serial bus around to input: the 6526's serial port to input (CRA bit 6 clear), the bus driver
;; direction in VIA 1 (POTA1 bit 1 clear), then enables the 6526 serial-port interrupt and clears any pending one.
;; Interrupts are masked inside and the caller's flags are restored. In -03 it wrote $84 to ICR, which enables the
;; time-of-day alarm interrupt rather than the serial-port one ($88, -05).
SPINP:
    PHP
    SEI
    LDA CRA
    AND #%10111111
    STA CRA
    LDA POTA1
    AND #%11111101
    STA POTA1
.if REVISION = 3
    LDA #$84
.else
    LDA #$88
.endif
    STA ICR
    BIT ICR
    PLP
    RTS

;; Turns the fast serial bus around to output: the bus driver direction (POTA1 bit 1 set) and the 6526's serial port
;; to output (CRA bit 6 set), then disables the serial-port interrupt and clears any pending one. Interrupts are
;; masked inside and the caller's flags are restored.
SPOUT:
    PHP
    SEI
    LDA POTA1
    ORA #%00000010
    STA POTA1
    LDA CRA
    ORA #%01000000
    STA CRA
    LDA #8
    STA ICR
    BIT ICR
    PLP
    RTS

;; The drive as talker in 1571 mode, the counterpart of the 1541's TALK: sends the bytes of the channel the secondary
;; address names, getting each next byte with GET, until ATN comes or the channel has nothing ready. For each byte it
;; first does the ready/EOI handshake on DATA as the 1541 does; if the listener has already released DATA when the
;; drive releases CLK, it waits for the EOI-style acknowledge (DATA pulled, then released) before going on, which the
;; listing describes as a fix for verify errors. Then, to a fast host (FASTSR bit 6), the byte is shifted out by the
;; 6526 in one go; to a slow one it is clocked out bit by bit, with JSLOWER delays and, unless the UI- flag DRVTRK+1
;; is set, JSLOWD delays for the host. DATA low before a bit means a frame error (JFRMERR). In -03 the slow loop
;; branched back to the next bit, without clocking the current one and without counting it, whenever DRVTRK+1 was set:
;; it looks as if the drive would hang sending to a slow host after UI-. -05 only skips the JSLOWD delay, as intended.
;; In: SA = the secondary address, as FNDRCH takes it
JTALK:
    SEI
    JSR FNDRCH
    BCS JTALK_RETURN
JTALK_NEXT_BYTE:
    LDX LINDX
    LDA CHNRDY,X
    BMI JTALK_SEND_BYTE
JTALK_RETURN:
    RTS
JTALK_SEND_BYTE:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    PHP
    JSR CLKHI
    PLP
    BEQ JTALK_EOI_WAIT_DATA_HIGH
JTALK_WAIT_LISTENER_READY:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE JTALK_WAIT_LISTENER_READY
    LDX LINDX
    LDA CHNRDY,X
    AND #EOI
    BNE JTALK_START_BYTE
JTALK_EOI_WAIT_DATA_HIGH:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE JTALK_EOI_WAIT_DATA_HIGH
JTALK_EOI_WAIT_ACK:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ JTALK_EOI_WAIT_ACK
JTALK_START_BYTE:
    JSR CLKLOW
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE JTALK_START_BYTE
    BIT FASTSR
    BVC JTALK_SLOW
    LDA POTA1
    ORA #%00000010
    STA POTA1
    LDA CRA
    ORA #%01000000
    STA CRA
    BIT ICR
    LDX LINDX
    LDA CHNDAT,X
    STA SDR
JTALK_FAST_WAIT_SENT:
    LDA ICR
    AND #8
    BEQ JTALK_FAST_WAIT_SENT
    LDA CRA
    AND #%10111111
    STA CRA
    LDA POTA1
    AND #%11111101
    STA POTA1
.if REVISION = 3
    LDA #$84
.else
    LDA #$88
.endif
    STA ICR
    BNE JTALK_WAIT_ACCEPT
JTALK_SLOW:
    LDA #8
    STA CONT
JTALK_SLOW_BIT:
    JSR DEBNC
    AND #DATIN
    BNE JTALK_FRAME_ERROR
JTALK_SLOW_SET_BIT:
    LDX LINDX
    LDA CHNDAT,X
    ROR
    STA CHNDAT,X
    BCS JTALK_SEND_ONE
    JSR DATLOW
    BNE JTALK_BIT_SETTLE
JTALK_SEND_ONE:
    JSR DATHI
JTALK_BIT_SETTLE:
    JSR JSLOWER
    LDA DRVTRK+1
.if REVISION = 3
    BNE JTALK_SLOW_SET_BIT
.else
    BNE JTALK_CLOCK_BIT
.endif
    JSR JSLOWD
JTALK_CLOCK_BIT:
    JSR CLKHI
    JSR JSLOWER
    LDA DRVTRK+1
    BNE JTALK_BIT_DONE
    JSR JSLOWD
JTALK_BIT_DONE:
    JSR CLKDAT
    DEC CONT
    BNE JTALK_SLOW_BIT
JTALK_WAIT_ACCEPT:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ JTALK_WAIT_ACCEPT
    CLI
    JSR GET
    SEI
    JMP JTALK_NEXT_BYTE
JTALK_FRAME_ERROR:
    JMP JFRMERR

;; Receives one byte as listener in 1571 mode, the counterpart of the 1541's ACPTR. It waits for the talker to release
;; CLK, releases DATA, waits for the line, then starts VIA 1 timer 1 for the EOI timeout: a talker that does not pull
;; CLK before it runs out sends EOI, which is acknowledged by a DATA pulse and clears EOIFLG. Bits are then shifted in
;; low first on each CLK release, but if the 6526's serial-port flag shows that a whole byte arrived on the fast bus,
;; that byte is taken from SDR instead. JATNSRV enters at JACPTR+3, skipping the read of ICR that clears a pending
;; fast byte. In -03 the timer's high byte was loaded with 1 (about 128 microseconds at 2 MHz); -05 loads 2 through
;; PTCH59 (about 256 microseconds, as on the 1541).
;; Out: A = the byte, DATA = the byte, EOIFLG = 0 when the byte came with EOI
JACPTR:
    BIT ICR
    LDA #8
    STA CONT
JACPTR_WAIT_CLK_HIGH:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BNE JACPTR_WAIT_CLK_HIGH
    JSR DATHI
    LDA #1
JACPTR_WAIT_DATA_HIGH:
    BIT PB
    BNE JACPTR_WAIT_DATA_HIGH
.if REVISION = 3
    STA TIMER1
.else
    JSR PTCH59
.endif
JACPTR_WAIT_CLK_OR_EOI:
    JSR TSTATN
    LDA IFR1
    AND #$40
    BNE JACPTR_EOI
    JSR DEBNC
    AND #CLKIN
    BEQ JACPTR_WAIT_CLK_OR_EOI
    BNE JACPTR_RECEIVE
JACPTR_EOI:
    JSR DATLOW
    LDX #24
JACPTR_EOI_PULSE:
    DEX
    BNE JACPTR_EOI_PULSE
    JSR DATHI
JACPTR_EOI_WAIT_CLK:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ JACPTR_EOI_WAIT_CLK
    LDA #0
    STA EOIFLG
JACPTR_RECEIVE:
JACPTR_NEXT_BIT:
    LDA PB
    EOR #1
    TAX
    LDA ICR
    AND #8
    BEQ JACPTR_SLOW_BIT
    LDA SDR
    STA DATA
    JMP JACPTR_DONE
JACPTR_SLOW_BIT:
    TXA
    LSR
    AND #$02
    BNE JACPTR_NEXT_BIT
    ROR DATA
JACPTR_WAIT_CLK_LOW:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ JACPTR_WAIT_CLK_LOW
    DEC CONT
    BNE JACPTR_NEXT_BIT
JACPTR_DONE:
    JSR DATLOW
    LDA DATA
    RTS

;; The drive as listener in 1571 mode, the counterpart of the 1541's LISTEN: receives each byte with JACPTR and gives
;; it to PUT for the channel the secondary address names. With no write channel ready and a secondary address that is
;; not an OPEN ($Fx) it goes to JILERR. It never returns; ATN ends it.
;; In: SA = the secondary address, ORGSA = the whole secondary address byte
JLISTEN:
    SEI
    JSR FNDWCH
    BCS JLISTEN_CHECK_OPEN
    LDA CHNRDY,X
    ROR
    BCS JLISTEN_ACCEPT
JLISTEN_CHECK_OPEN:
    LDA ORGSA
    AND #$F0
    CMP #$F0
    BEQ JLISTEN_ACCEPT
    JMP JILERR
JLISTEN_ACCEPT:
    JSR JACPTR
    CLI
    JSR PUT
    JMP JLISTEN

;; Frame error on the bus: clears FASTSR (so the host counts as slow again), then falls into JILERR.
JFRMERR:
    LDA #0
    STA FASTSR

;; Releases every bus line (PB = 0) and falls into XIDLE.
JILERR:
    LDA #0
    STA PB

;; Turns the fast serial port to input with SPINP and goes to the idle loop (IDLE).
XIDLE:
    JSR SPINP
    JMP IDLE

;; Burst command 0, read: reads sectors from track CMDBUF+3 starting at sector CMDBUF+4, CMDBUF+5 of them, and for
;; each sends a status byte and then the 256 bytes over the fast bus with the clock handshake (HSKRD). The switches in
;; SWITCH: bit 7 set sends no data, bit 6 set ignores errors, bit 5 set only sends the buffer at $0300 again without
;; reading. An MFM disk (DKMODE bit 7) goes to MFM command 9 through PRCMD. If the disk has been changed since it was
;; logged in (IFR1 bit 0) the status is $0B. GCR sectors after the first are read with the next sector given by SEKTR,
;; and an optional CMDBUF+6 moves the head to a next track at the end (CHKSEE).
;; In: A = the job code from CMDCTL
FSTRD:
    STA CMD
    STA CTL_CMD
    LDA IFR1
    LSR
    BCC FRD_00
    LDX #%00001011
    .byte SKIP2

;; Drive 1 asked for (the 1571 has none): status %01001111, drive 1 and no drive present, then FAIL. It handles drive
;; 1 of read, seek, query disk format and inquire status; write has NDKWRT, and drive 1 of format, interleave and
;; backup go to the same handlers as drive 0.
NDKRD:
    LDX #%01001111

; Puts the controller status X into DKMODE with UPINST, sends DKMODE to the host as a burst status byte (STATQY), then
; FINAL.
; In: X = controller status
FAIL:
    JSR UPINST

;; Sends the status byte with STATQY, then FINAL.
;; In: X = controller status
FINBAD:
    JSR STATQY

; Returns when the controller status is 0 or 1 (no error); otherwise goes to EXBAD.
; In: X = controller status
FINAL:
    CPX #2
    BCS EXBAD
    RTS

;; Reports a controller error on the error channel: ERROR with the status's low four bits for job 0. It does not
;; return.
;; In: X = controller status
EXBAD:
    TXA
    AND #15
    LDX #0
    JMP ERROR

;; Burst read once the disk-change check has passed: turns the fast port to output, and sends MFM disks to PRCMD.
FRD_00:
    JSR SPOUT
    BIT DKMODE
    BPL RDGCR
    LDA #9
    JMP PRCMD

;; Burst read of a GCR disk: initialises the drive if needed (AUTOI) and runs the sector loop.
RDGCR:
    JSR AUTOI
FRD_01:
    CLI
    LDA SWITCH
    AND #%00100000
    BNE BFONLY
    LDA CMDBUF+3
    STA HDRS
    LDA CMDBUF+4
    STA HDRS+1
    LDX #0
    LDA CTL_CMD
    STA JOBS,X
    JSR STBCTT
    SEI
    JSR UPINST
    BIT SWITCH
    BVS IGERR
    CPX #2
    BCS FAIL
IGERR:
    JSR HSKRD
    LDA SWITCH
    BMI NOTRAN
BFONLY:
    LDY #0
FRD_02:
    LDA $0300,Y
    STA CTL_DAT
    JSR HSKRD
    INY
    BNE FRD_02
NOTRAN:
    DEC CMDBUF+5
    BEQ EXRD
    JSR SEKTR
    JMP FRD_01
EXRD:
    CLI
    JMP CHKSEE

;; Burst command 1, write: takes 256 bytes from the host for each sector (the drive toggles CLK for each byte and the
;; 6526 shifts it in to $0300), writes it to track CMDBUF+3 at the sector CMDBUF+4 with a WRITE job, then sends a
;; status byte and waits for the host's clock answer (BURST). Repeats for CMDBUF+5 sectors with the next sector from
;; SEKTR, then CHKSEE. SWITCH bit 7 set takes no data from the host, bit 6 ignores errors, bit 5 receives the data but
;; does not write it. MFM disks go to MFM command 10 through PRCMD. A changed disk (IFR1 bit 0) still takes the host's
;; data and then fails with status $0B.
;; In: A = the job code from CMDCTL
FSTWRT:
    STA CMD
    LDA IFR1
    LSR
    BCC FWRT_0
    LDX #%00001011
    .byte SKIP2

;; Burst write for drive 1: remembers the no-drive status %01001111 in CTL_DAT and sets SWITCH bit 3, so that the
;; host's data is still received before the write fails with that status.
NDKWRT:
    LDX #%01001111
    STX CTL_DAT
    LDA SWITCH
    ORA #%00001000
    STA SWITCH
FWRT_0:
    BIT DKMODE
    BPL WRTGCR
    LDA #10
    JMP PRCMD
WRTGCR:
    JSR AUTOI
    LDA SWITCH
    BMI NOTRX
FWRT_1:
    SEI
    LDY #0
FWRT_2:
    LDA PB
    EOR #CLKOUT
    BIT ICR
    STA PB
FWRT_4:
    LDA PB
    BPL FWRT_3
    JSR TSTATN
FWRT_3:
    LDA ICR
    AND #8
    BEQ FWRT_4
    LDA SDR
    STA $0300,Y
    INY
    BNE FWRT_2
    JSR CLKHI
NOTRX:
    CLI
    LDA SWITCH
    AND #%00100000
    BNE NOWRT
    LDA SWITCH
    AND #%00001000
    BEQ NOTRX0
    LDX CTL_DAT
    JMP FAIL
NOTRX0:
    LDA CMDBUF+3
    STA HDRS
    LDA CMDBUF+4
    STA HDRS+1
    LDX #0
    LDA #WRITE
    STA JOBS,X
    JSR STBCTT
    SEI
    JSR SPOUT
    JSR UPINST
    JSR HSKRD
    JSR BURST
    JSR SPINP
    CLI
    BIT SWITCH
    BVS NOWRT
    CPX #2
    BCS FWRT_5
NOWRT:
    DEC CMDBUF+5
    BEQ FWRT_6
    JSR SEKTR
    JMP FWRT_1
FWRT_5:
    JMP EXBAD
FWRT_6:
    CLI
    JMP CHKSEE

;; Burst command 2, inquire disk: logs a disk in. It first tries MFM command 5 (read address) through PRCMD; if that
;; succeeds the disk is MFM. Otherwise DKMODE is set to GCR, drive 0, and a SEEK job is run on job 0, which reads a
;; header of the disk. Either way the status goes to the host as a burst status byte (FAIL), and an error ends at
;; EXBAD. Writing 1 to IFR1 clears the disk-change flag. Also called by QUERDK. In -03 the SEEK job's track (HDRS) was
;; left as it was; -05 sets it to 1 in PTCH0C.
FSTSEK:
    LDA CMDBUF+2
    AND #1
    BNE FSTSEK_NO_DRIVE
    LDA #1
    STA IFR1
    LDA #5
    JSR PRCMD
    LDX MFMCMD
    CPX #2
    BCC FSTSEK_REPORT
    LDX #0
    STX DKMODE
    LDA #SEEK
.if REVISION = 3
    STA CMD
.else
    JSR PTCH0C
.endif
    STA JOBS,X
    JSR STBCTT
    .byte SKIP2
FSTSEK_NO_DRIVE:
    LDX #%01001111
FSTSEK_REPORT:
    JMP FAIL

;; Burst command 3, format: with CMDBUF+3 bit 7 set it formats MFM through PRCMD command 8. Otherwise it formats GCR
;; without writing a BAM or directory: the ID from CMDBUF+4 and CMDBUF+5, channels 1 to 14 closed, the format job run
;; from track 1 with JOBRTN set, so its error comes back instead of being reported. The result goes into DKMODE (no
;; status byte is sent) and an error ends at EXBAD. In -03 the format was called through PTCH42 directly; -05 goes
;; through PTCH55, which also sets FTNUM and lights the LED during the format.
FSTFMT:
    LDA CMDBUF+2
    AND #1
    BNE FSTFMT_NO_DRIVE
    LDA CMDBUF+3
    BPL FSTFMT_GCR
    LDA #8
    JMP PRCMD
FSTFMT_GCR:
    LDA #0
    STA DKMODE
    STA NODRV
    LDA CMDBUF+4
    STA DSKID
    LDA CMDBUF+5
    STA DSKID+1
    JSR CLRCHN
    LDA #1
    STA TRACK
    LDA #$FF
    STA JOBRTN
.if REVISION = 3
    JSR PTCH42
.else
    JSR PTCH55
.endif
    TAX
    .byte SKIP2
FSTFMT_NO_DRIVE:
    LDX #%01001111
    JSR UPINST
    JMP FINAL

;; Burst command 4, soft interleave: with SWITCH bit 7 set it sends the current interleave CPMIT to the host as one
;; burst byte; otherwise it sets CPMIT from CMDBUF+3, or with no such byte gives 31 SYNTAX ERROR. CPMIT is the step
;; SEKTR uses between sectors of a multi-sector burst read or write. The listing and the User's Guide put the
;; interleave in byte 04; the code reads byte 03.
CPMINT:
    SEI
    BIT SWITCH
    BPL CPMINT_SET
    JSR SPOUT
    LDA CPMIT
    STA CTL_DAT
    JMP HSKRD
CPMINT_SET:
    LDX CMDSIZ
    CPX #4
    BCS CPMINT_STORE
    LDX #%00001110
    JSR UPINST
    LDA #BADCMD
    JMP CMDERR
CPMINT_STORE:
    LDA CMDBUF+3
    STA CPMIT
    RTS

;; Burst command 5, query disk format: logs the disk in with FSTSEK, which sends the first status byte. For an MFM
;; disk it then builds the track's sector table (PRCMD command 13), finds the lowest and highest sector (MAXMIN) and
;; the hard interleave (FN_INT), and sends a second status byte followed, when there was no error, by the number of
;; sectors, the logical track, the lowest sector, the highest sector and the interleave. A GCR disk gets only the
;; first status byte. New in -05 (PTCH63): with SWITCH bit 5 set the sector table itself (CPMSEK bytes from CMDBUF+11)
;; follows. When the sector table could not be built, the error path pulls a byte that was never pushed; it is
;; harmless, because EXBAD does not return.
QUERDK:
    JSR FSTSEK
    BIT DKMODE
    BPL QUERDK_RETURN
    LDA #13
    JSR PRCMD
    LDX MFMCMD
    CPX #2
    BCS QUERDK_SEND_STATUS
    JSR MAXMIN
    JSR FN_INT
    TXA
    PHA
QUERDK_SEND_STATUS:
    SEI
    JSR SPOUT
    LDA DKMODE
    STA CTL_DAT
    JSR HSKRD
    LDX MFMCMD
    CPX #2
    BCS QUERDK_ERROR
    LDA CPMSEK
    STA CTL_DAT
    JSR HSKRD
    LDA CMD_TRK
    STA CTL_DAT
    JSR HSKRD
    LDA MINSEK
    STA CTL_DAT
    JSR HSKRD
    LDA MAXSEK
    STA CTL_DAT
    JSR HSKRD
    PLA
    STA CTL_DAT
.if REVISION = 3
    JSR HSKRD
.else
    JMP PTCH63
.endif
QUERDK_RETURN:
    RTS
QUERDK_ERROR:
    PLA
    JMP EXBAD

;; Burst command 6, inquire status: with SWITCH bit 7 clear the status is written (WRSTAT); with it set the status
;; byte DKMODE is sent (STATQY), and with bit 6 also set a changed disk (IFR1 bit 0) first turns its low four bits
;; into $0B.
INQST:
    BIT SWITCH
    BPL WRSTAT
    BIT SWITCH
    BVC STATQY
    LDA IFR1
    LSR
    BCC STATQY
    LDA DKMODE
    AND #$F0
    ORA #$0B
    STA DKMODE

;; Sends DKMODE to the host as a burst status byte, clears ERWORD, turns the fast port back to input and enables
;; interrupts. Used by FAIL (through FINBAD) and by the status query INQST; successful reads, writes and queries send
;; their status with HSKRD instead.
STATQY:
    SEI
    JSR SPOUT
    LDA DKMODE
    STA CTL_DAT
    JSR HSKRD
    LDA #0
    STA ERWORD

;; The end of STATQY: turns the fast port to input, enables interrupts and returns.
EXCHNL:
    JSR SPINP

;; Enables interrupts and returns.
EXCHN2:
    CLI
    RTS

;; Inquire status with SWITCH bit 7 clear: sets DKMODE from CMDBUF+3, and with SWITCH bit 6 set also clears the
;; disk-change flag (writes 1 to IFR1), so that the disk counts as logged in.
WRSTAT:
    LDA CMDBUF+3
    STA DKMODE
    BIT SWITCH
    BVC WRSTAT_RETURN
    LDA #1
    STA IFR1
WRSTAT_RETURN:
    RTS

;; Burst command 7, backup: not implemented. Puts the syntax status $0E in DKMODE and gives 31 SYNTAX ERROR.
DUPLC1:
    LDX #%00001110
    JSR UPINST
    LDA #BADCMD
    JMP CMDERR

;; After a multi-sector burst read or write of a GCR disk, moves the head to the optional next track in CMDBUF+6, if
;; the command has seven bytes, so that the next command finds it already there. DRVTRK takes the new track, and
;; CUR_TRK and CMD_TRK are set from the current track (HDRS) and the new one, with 35 added or taken away when the
;; move crosses sides so that the step count is by cylinder; SEKE then steps the head.
CHKSEE:
    LDA CMDSIZ
    CMP #7
    BCC CHKSEE_RETURN
    LDA HDRS
    TAY
    SBC #1
    ASL
    STA CUR_TRK
    CPY #36
    PHP
    LDY CMDBUF+6
    STY DRVTRK
    DEY
    STY CMD_TRK
    CPY #35
    ROR
    PLP
    AND #$80
    BCC CHKSEE_FROM_SIDE0
    BMI CHKSEE_STEP
    CLC
    LDA CMD_TRK
    ADC #35
    STA CMD_TRK
    BMI CHKSEE_STEP
CHKSEE_FROM_SIDE0:
    BPL CHKSEE_STEP
    SEC
    LDA CMD_TRK
    SBC #35
    STA CMD_TRK
CHKSEE_STEP:
    JMP SEKE
CHKSEE_RETURN:
    RTS

;; ORs a controller status into DKMODE with its low four bits cleared (a status of %01001111 also sets bit 6), and
;; leaves the result in CTL_DAT ready to send.
;; In: X = controller status
;; Out: A = DKMODE, CTL_DAT = DKMODE
UPINST:
    STX CTL_DAT
    LDA DKMODE
    AND #%11110000
    ORA CTL_DAT
    STA DKMODE
    STA CTL_DAT
    RTS

;; HSKRD's ATN check: calls TSTATN, which does not return if ATN is pulled, then waits on.
HSKTST:
    JSR TSTATN

;; Sends CTL_DAT to the host over the fast bus with the burst handshake: waits (checking ATN) until the host's CLK
;; differs from the state remembered in FASTSR bit 2, then shifts the byte out of the 6526 (HSKSND). The port must
;; already be set to output (SPOUT).
;; In: CTL_DAT = the byte
HSKRD:
HSKRD_WAIT_CLOCK:
    LDA PB
    CMP PB
    BNE HSKRD_WAIT_CLOCK
    AND #$FF
    BMI HSKTST
    EOR FASTSR
    AND #4
    BEQ HSKRD_WAIT_CLOCK

;; HSKRD's send: writes CTL_DAT to SDR, flips FASTSR bit 2 to the new clock state, and waits for the 6526 to finish
;; shifting. In -05 this goes through PTCH68, which does the same with interrupts masked.
HSKSND:
    LDA CTL_DAT
.if REVISION = 3
    STA SDR
.else
    JMP PTCH68
.endif
    LDA FASTSR
    EOR #4
    STA FASTSR
    LDA #8
HSKSND_WAIT_SENT:
    BIT ICR
    BEQ HSKSND_WAIT_SENT
    RTS

;; Advances the burst command's sector CMDBUF+4 by the soft interleave CPMIT, wrapping round the number of sectors on
;; track CMDBUF+3 (from NUM_SEC; side-1 tracks 36-70 count as 1-35), and sets CTL_CMD to FREAD so the next sector is
;; read without seeking.
;; Out: CTL_CMD = FREAD
SEKTR:
    LDA CMDBUF+3
    CMP #36
    BCC SEKTR_SECTORS
    SBC #35
SEKTR_SECTORS:
    TAX
    LDA NUM_SEC-1,X
    TAX
    DEX
    STX CTL_DAT
    CLC
    LDA CMDBUF+4
    ADC CPMIT
    CMP CTL_DAT
    BCC GTSEC
    SBC CTL_DAT
    BEQ OKSEC
    SEC
    SBC #1
    .byte SKIP2

;; SEKTR when the sum is exactly the highest sector number: keeps it.
OKSEC:
    LDA CTL_DAT

;; SEKTR's end: stores the new sector in CMDBUF+4.
GTSEC:
    STA CMDBUF+4
    LDA #FREAD
    STA CTL_CMD
    RTS

;; Runs the job already in JOBS for job JOBNUM (STBCTL) with interrupts allowed; on an error it retries once with
;; error recovery through STBRET. Used by the fast loader.
;; Out: X = the job's status
STBCTR:
    LDX JOBNUM
    PHP
    CLI
    JSR STBCTL
    CMP #2
    BCC STBCTR_RETURN
    JSR STBRET
    LDA JOBS,X
STBCTR_RETURN:
    TAX
    PLP
    RTS

;; Runs the job already in JOBS for job 0 like STBCTR, with the activity LED on while it runs.
;; Out: X = the job's status
STBCTT:
    LDX #0
    PHP
    SEI
    LDA LEDPRT
    ORA #8
    STA LEDPRT
    CLI
    JSR STBCTL
    CMP #2
    BCC STBCTT_LED_OFF
    JSR STBRET
STBCTT_LED_OFF:
    SEI
    LDA LEDPRT
    AND #$FF-8
    STA LEDPRT
    LDA JOBS,X
    TAX
    PLP
    RTS

;; Retries a failed job with error recovery: JOBRTN = $FF, then the command from CMDBUF+2 again into CTL_CMD, CMD,
;; LSTJOB and the job's queue entry, run with STBCTL and finished with WATJOB.
;; In: X = job number
;; In -03 the retry was always put into job 0's slot (JOBS) rather than job X's, which is wrong for the fast loader's
;; job.
STBRET:
    LDA #$FF
    STA JOBRTN
    STX JOBNUM
    LDA CMDBUF+2
    STA CTL_CMD
    STA CMD
    STA LSTJOB,X
.if REVISION = 3
    STA JOBS
.else
    STA JOBS,X
.endif
    JSR STBCTL
    JMP WATJOB

;; BURST's ATN check: calls TSTATN, then waits on.
BURTST:
    JSR TSTATN

; Waits for the host to toggle CLK (the burst acknowledge, checked against FASTSR bit 2, with ATN checked), then
; records the new clock state in FASTSR bit 2. Used after a burst write's status byte, and by the MFM write code.
BURST:
BURST_WAIT_CLOCK:
    LDA PB
    CMP PB
    BNE BURST_WAIT_CLOCK
    AND #$FF
    BMI BURTST
    EOR FASTSR
    AND #4
    BEQ BURST_WAIT_CLOCK
    LDA FASTSR
    EOR #4
    STA FASTSR
    RTS
