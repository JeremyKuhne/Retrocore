;; MODEL 100 ROM: THE COLD AND WARM RESETS, THE PRINTER, THE RS-232 PORT AND THE MODEM
;;
;; Runs at $6CD6-$6F45. Model100.asm describes the ROM as a whole and how it is named.

;; The I/O's cold start: clears the I/O's RAM, $BD bytes from $FF40 to $FFFC (L_4F0A): the serial port's, the
;; keyboard's, the cursor's and the I/O controller's, and initialises the I/O (IOINIT) with A = 1, so that it may boot
;; from the optional I/O controller.
INITIO:
    DI
    LXI H,$FF40
    MVI B,$BD
    CALL L_4F0A
    INR A

;; The I/O's warm start: initialises the interrupts (RST 7.5 and 6.5 on, 5.5 masked), empties the UART (port $C8),
;; stops the 8155's timer, sets the clock chip (CLKCMD) and the 8155's port B, ports $E8 (PORTE8 = 0, the cassette's
;; motor off) and $A8, the optional I/O controller (IOCPOL; on the Tandy 102, L_6C2C) and the ten LCD drivers (page 0,
;; counting up, the display start and the display on).
;;
;; Remarks: The I/O controller's status (IOCSTA), or 0 if it is not there, is kept in D_FC81. With one there, D_FFFC
;; 0, A nonzero and the BASIC program below $E000 (VARTAB), it boots from it (IOCBOT), and a refused boot leaves
;; D_FC81 0.
;;
;; In:    A = nonzero, with zero clear, to allow a boot
IOINIT:
    PUSH PSW
    DI
    MVI A,$19
    SIM
    IN $C8
    MVI A,$43
    OUT $B8
    MVI A,$05
    CALL CLKCMD
    MVI A,$ED
    OUT $BA
    XRA A
    STA PORTE8
    OUT $E8
    OUT $A8

.if MODEL = 100
    CALL IOCPOL
.else
    CALL L_6C2C
.endif

    CALL LCDALL
    XRA A
    OUT $FE
    CALL LCDALL
    MVI A,$3B
    OUT $FE
    CALL LCDSTP
    CALL LCDALL
    MVI A,$39
    OUT $FE
    EI
    CALL IOCSTA
    JNC IOINIT_2

IOINIT_1:
    XRA A

IOINIT_2:
    STA D_FC81
    ORA A
    JZ IOINIT_3
    LDA D_FFFC
    ORA A
    JNZ IOINIT_3
    POP PSW
    RZ
    LHLD VARTAB
    LXI D,$E000
    RST 3
    RNC
    CALL IOCBOT
    PUSH PSW
    JC IOINIT_1

IOINIT_3:
    POP PSW
    RET

;; Sends the character in A to the printer: waits while it is busy (until port $BB's bits 1 and 2 read 1 and 0), puts
;; it on port $B9 and strobes port $E8's bit 1, with the clock's interrupt masked (INTOFF) until it is done.
;;
;; In:    A = the character
;; Out:   A = the character, carry = set if SHIFT+BREAK stopped the wait
;; Keeps: BC
PRINTR:
    PUSH B
    MOV C,A

PRINTR_1:
    CALL SHFBRK
    JC PRINTR_3
    IN $BB
    ANI $06
    XRI $02
    JNZ PRINTR_1
    CALL INTOFF
    MOV A,C
    OUT $B9
    LDA PORTE8
    MOV B,A
    ORI $02
    OUT $E8
    MOV A,B
    OUT $E8
    MVI B,$24

PRINTR_2:
    DCR B
    JNZ PRINTR_2
    MVI A,$09
    SIM

PRINTR_3:
    MOV A,C
    POP B
    RET

;; Tells how many characters the serial port's queue holds (RCVCNT), reporting none while XON/XOFF is on (XONENA) and
;; the program has sent XOFF (OWNXOF).
;;
;; Out:   A = the count, zero = set for none
RCVX:
    LDA XONENA
    ORA A
    JZ RCVX_1
    LDA OWNXOF
    INR A
    RZ

RCVX_1:
    LDA RCVCNT
    ORA A
    RET

;; Waits for a character from the serial port's queue and takes it, sending XON (SENDCQ) when it held fewer than 3.
;;
;; Out:   A = the character, or $FF with zero = clear in place of one received with a parity, framing or overrun
;;   error, carry = set if SHIFT+BREAK stopped the wait
;; Keeps: BC, DE, HL
RV232C:
    PUSH H
    PUSH D
    PUSH B
    LXI H,INTRET_2
    PUSH H
    LXI H,RCVCNT

RV232C_1:
    CALL SHFBRK
    RC
    CALL RCVX
    JZ RV232C_1
    CPI $03
    CC SENDCQ
    DI
    DCR M
    CALL RCVIDX
    MOV A,M
    XCHG
    INX H
    INX H
    INR M
    DCR M
    RZ
    DCR M
    JZ RV232C_2
    CMP A
    RET

RV232C_2:
    ORI $FF
    RET

;; The serial port's interrupt (RST 6.5, after the RAM hook at D_F5FC): queues the character received.
;;
;; Remarks: The character, from port $C8, is masked by RCVMSK, and port $D8's bits 1 to 3 report its errors. An
;; error-free XOFF or XON sets or clears RMTXOF, and with XON/XOFF on (XONENA) it is not queued. RCVBUF holds 64
;; characters; one more is dropped, and XOFF is sent (SENDCS) when 40 or more were queued. The first error's place is
;; kept in RCVERR for RV232C. It returns through INTRET_1.
RCVINT:
    CALL D_F5FC
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LXI H,INTRET_1
    PUSH H
    IN $C8
    LXI H,RCVMSK
    ANA M
    MOV C,A
    IN $D8
    ANI $0E
    MOV B,A
    JNZ RCVINT_2
    MOV A,C
    CPI $11
    JZ RCVINT_1
    CPI $13
    JNZ RCVINT_2
    .byte $3E                           ; MVI A,$AF: skips the next byte

RCVINT_1:
    XRA A
    STA RMTXOF
    LDA XONENA
    ORA A
    RNZ

RCVINT_2:
    LXI H,RCVCNT
    MOV A,M
    CPI $40
    RZ
    CPI $28
    CNC SENDCS
    PUSH B
    INR M
    INX H
    CALL RCVIDX
    POP B
    MOV M,C
    MOV A,B
    ORA A
    RZ
    XCHG
    INX H
    DCR M
    INR M
    RNZ
    LDA RCVCNT
    MOV M,A
    RET

;; Advances the queue's index at HL+1, wrapping at 64, and gives the old index's place in RCVBUF.
;;
;; In:    HL = the index's address less 1
;; Out:   HL = the place, DE = the index's address, C = the old index, B = 0
RCVIDX:
    INX H
    MOV C,M
    MOV A,C
    INR A
    ANI $3F
    MOV M,A
    XCHG
    LXI H,RCVBUF
    MVI B,$00
    DAD B
    RET

;; Sends XON (CTRL-Q) if XON/XOFF is on (XONENA) and the queue's XOFF was sent (AUTXOF), which it clears.
;;
;; Keeps: BC
SENDCQ:
    LDA XONENA
    ANA A
    RZ
    LDA AUTXOF
    DCR A
    RNZ
    STA AUTXOF
    PUSH B
    MVI C,$11
    JMP SDCHR

;; Sends XOFF (CTRL-S) if XON/XOFF is on (XONENA) and it has not been sent already (AUTXOF), which it sets.
;;
;; Keeps: BC
SENDCS:
    LDA XONENA
    ANA A
    RZ
    LDA AUTXOF
    ORA A
    RNZ
    INR A
    STA AUTXOF
    PUSH B
    MVI C,$13
    JMP SDCHR

;; Sends the character in A on the serial port (port $C8) once the UART can take it (port $D8's bit 4), with
;; XON/XOFF: an XON or XOFF sent is noted (XONCHK), and anything else waits while the other end has sent XOFF
;; (RMTXOF).
;;
;; In:    A = the character
;; Out:   A = the character, carry = set if SHIFT+BREAK stopped it
;; Keeps: BC
;; Entry: SDCHR = sends C without XON/XOFF, with BC on the stack
SD232C:
    PUSH B
    MOV C,A
    CALL XONCHK
    JC SDCHR_1

SDCHR:
    CALL SHFBRK
    JC SDCHR_1
    IN $D8
    ANI $10
    JZ SDCHR
    MOV A,C
    OUT $C8

SDCHR_1:
    MOV A,C
    POP B
    RET

;; Notes the character in C that is being sent, with XON/XOFF on: an XON clears AUTXOF and OWNXOF, an XOFF sets OWNXOF
;; to $FF, and anything else waits while RMTXOF is set.
;;
;; In:    C = the character
;; Out:   carry = set if SHIFT+BREAK stopped the wait
XONCHK:
    LDA XONENA
    ORA A
    RZ
    MOV A,C
    CPI $11
    JNZ XONCHK_1
    XRA A
    STA AUTXOF
    JMP XONCHK_2

XONCHK_1:
    SUI $13
    JNZ XONCHK_3
    DCR A

XONCHK_2:
    STA OWNXOF
    RET

XONCHK_3:
    CALL SHFBRK
    RC
    LDA RMTXOF
    ORA A
    JNZ XONCHK_3
    RET

;; Sets the baud rate in H, 1 to 9 for 75 to 19200, from BAUDTB, and starts the 8155's timer.
;;
;; In:    H = the rate
;; Keeps: BC, HL
;; Entry: BAUDRS = sets the timer again from BAUDPT, after MUSIC used it
BAUDST:
    PUSH H
    MOV A,H
    RLC
    LXI H,BAUDTB-2
    MVI D,$00
    MOV E,A
    DAD D
    SHLD BAUDPT
    POP H

BAUDRS:
    PUSH H
    LHLD BAUDPT
    MOV A,M
    OUT $BC
    INX H
    MOV A,M
    OUT $BD
    MVI A,$C3
    OUT $B8
    POP H
    RET

;; The 8155 timer's count and mode for each baud rate, 75 to 19200, low byte first: the timer runs at 16 times the
;; rate.
BAUDTB:
    .byte $00, $48, $6B, $45, $00, $42, $00, $41, $80, $40, $40, $40, $20, $40, $10, $40
    .byte $08, $40

;; Turns the serial port on: the baud rate (BAUDST; 300 for the modem), port $BA's bits for the RS-232 port or the
;; modem, the UART's settings from L (port $D8), the queue's state cleared (SERCLR) and SEROPN = $FF.
;;
;; In:    H = the baud rate, 1 to 9, L = the UART's settings, carry = set for the RS-232 port, clear for the modem
;; Keeps: A, BC, DE, HL
INZCOM:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MVI B,$25
    JC INZCOM_1
    MVI H,$03
    MVI B,$2D

INZCOM_1:
    DI
    CALL BAUDST
    MOV A,B
    OUT $BA
    IN $D8
    MOV A,L
    ANI $1F
    OUT $D8
    CALL SERCLR
    DCR A
    STA SEROPN
    JMP INTRET_1

;; Turns the serial port off: port $BA's bits 6 and 7 set, SEROPN = 0.
;;
;; Out:   A = 0
CLSCOM:
    IN $BA
    ORI $C0
    OUT $BA
    XRA A
    STA SEROPN
    RET

;; Counts while the modem's received signal (port $D8's bit 0) stays at D, up to 128; a change clicks the beeper
;; (BUZZ) unless SOUND is off (SNDOFF).
;;
;; In:    D = the signal's level
;; Out:   E = the count, negative = set if it did not change
EDGWT:
    MVI E,$00

EDGWT_1:
    IN $D8
    ANI $01
    XRA D
    JNZ EDGWT_2
    INR E
    JP EDGWT_1
    RET

EDGWT_2:
    PUSH PSW
    LDA SNDOFF
    ORA A
    CZ BUZZ
    POP PSW
    RET

;; Tells whether the modem hears a carrier: for $0249 or $0427 passes in a row, by port $BB's bit 4, each lets the
;; received signal's level end and times the next half cycle (EDGWT), which must stay in its range, $0E to $19 or $07
;; to $0B.
;;
;; Out:   A = 0 and zero = set for a carrier, with the queue's state cleared (SERCLR); else A = $FF and zero = clear
;; Keeps: BC, DE, HL
CARDET:
    PUSH H
    PUSH D
    PUSH B
    LXI H,CARDET_3
    PUSH H
    IN $BB
    ANI $10
    LXI H,$0249
    LXI B,$1A0E
    JNZ CARDET_1
    LXI H,$0427
    LXI B,$0C07

CARDET_1:
    DI
    IN $D8
    ANI $01
    MOV D,A
    CALL EDGWT
    JM CARDET_2
    XRA D
    MOV D,A
    CALL EDGWT

CARDET_2:
    EI
    RM
    MOV A,E
    CMP B
    RNC
    CMP C
    RC
    DCX H
    MOV A,H
    ORA L
    JNZ CARDET_1
    CALL SERCLR
    POP H
    .byte $C2                           ; JNZ $FFF6: skips the next two bytes, unless it jumps

CARDET_3:
    ORI $FF
    JMP POPBDH

;; Turns XON/XOFF on (XONENA).
;;
;; Entry: XONOFF = turns it off
XONON:
    .byte $3E                           ; MVI A,$AF: skips the next byte

XONOFF:
    XRA A
    DI
    STA XONENA
    EI
    RET

;; Clears the serial port's state: RMTXOF, OWNXOF, RCVCNT, the queue's indexes and RCVERR.
;;
;; Out:   A = 0, HL = 0
;; Keeps: BC, DE
SERCLR:
    XRA A
    MOV L,A
    MOV H,A
    SHLD RMTXOF
    SHLD RCVCNT
    SHLD RCVIN
    RET
