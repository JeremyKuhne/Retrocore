;; MODEL 100 ROM: TELCOM
;;
;; Runs at $5146-$5796. Model100.asm describes the ROM as a whole and how it is named.

;; TELCOM: shows the serial settings (STATPR) with its function keys, then reads commands at Telcom: (TELPRM).
TELCOM:
    CALL UNLOCK
    LXI H,TELFNK
    CALL STDSPF
    JMP STATPR

;; TELCOM's error trap (ERRVEC) and an unknown command: beeps, shows the function keys and asks again.
;;
;; Entry: TELPRM = Telcom:, reads a command (INLIN) and runs it from TELCMD (CMDSRC): STAT, TERM, CALL, FIND or
;;   MENU
TELERR:
    CALL ST_BEEP
    LXI H,TELFNK
    CALL STFNK

TELPRM:
    CALL DIRRST
    LXI H,TELERR
    SHLD ERRVEC
    LXI H,TELMSG
    CALL NEWPRT
    CALL INLIN
    RST 2
    ANA A
    JZ TELPRM
    LXI D,TELCMD
    CALL CMDSRC
    JZ TELERR
    RET

;; TELCOM's prompt.
TELMSG:
    .byte "Telcom: ", $00

TELCMD:
    .byte "STAT"
    .word TSTAT
    .byte "TERM"
    .word TTERM
    .byte "CALL"
    .word TCALL
    .byte "FIND"
    .word TFIND
    .byte "MENU"
    .word MENU
    .byte $FF                           ; the end

;; TELCOM's function keys: Find, Call, Stat, Term and Menu.
TELFNK:
    .byte "Find", $A0, "Call", $A0, "Stat", $A0, $54
    .byte $65, $72, $6D, $8D, $80, $80, $80, "Menu", $8D

;; STAT [setting][,10 or 20]: with nothing, shows the settings (STATPR); otherwise sets the serial port from a
;; setting such as 78E1E, or M7I1E for the modem (SETSER, then CLSCOM), and the dialing's pulses per second
;; (PPSFLG).
;;
;; Entry: STATPR = shows the settings: SERSET's 5 characters and 10 pps or 20 pps
;; Errors: an unknown setting or rate beeps (TELERR)
TSTAT:
    DCX H
    RST 2
    INR A
    DCR A
    JNZ STATST

STATPR:
    LXI H,SERSET
    MVI B,$05

STATPR_1:
    MOV A,M
    RST 4
    INX H
    DCR B
    JNZ STATPR_1
    MVI A,$2C
    RST 4
    LDA PPSFLG
    RRC
    MVI A,$32
    SBB B
    RST 4
    LXI H,PPSMSG
    CALL STROUT
    JMP TELPRM

;; The end of the dialing rate's text.
PPSMSG:
    .byte "0 pps", $00

;; Sets the serial port from the setting at HL (SETSER), turns it off (CLSCOM), and reads a rate after a comma.
;;
;; In:    A = the setting's first character, carry = set for a digit, HL = its address
;; Entry: STATPS = reads ,10 or ,20: PPSFLG = 1 for 10 pps, 20 for 20 pps
STATST:
    JC STATST_1
    CPI $2C
    JZ STATPS
    CALL MAKUPS
    CPI $4D
    JNZ TELERR
    INX H

STATST_1:
    CALL SETSER
    CALL CLSCOM
    DCX H
    RST 2
    ANA A
    JZ TELPRM

STATPS:
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT
    CPI $14
    JZ STATPS_1
    SUI $0A
    JNZ TELERR
    INR A

STATPS_1:
    STA PPSFLG
    JMP TELPRM

;; Calls the number of the record FIND showed: prints Calling and the name (PRTREC), then dials (TCALL).
;;
;; Remarks: The record's start is on the stack.
CALFND:
    LXI H,CALMSG
    CALL PRTTXT
    POP D
    CALL PRTREC
    JZ TELERR
    XCHG
    .byte $F6                           ; ORI $37: skips the next byte

;; CALL number: prints Calling, dials the number (DIAL), and after a login sequence goes to TERM (TRMRUN); a plain
;; number hands the line back and asks for a command.
;;
;; In:    HL = the number
TCALL:
    STC
    PUSH H
    LXI H,CALMSG
    CC PRTTXT
    POP H
    CALL DIAL
    JC TELERR
    JNZ TELPRM
    JMP TRMRUN

;; Calling, which TCALL and CALFND print before dialing.
CALMSG:
    .byte "Calling ", $00

;; FIND text: shows the records of ADRS.DO with the text in them, their names and numbers (PRTREC, PRTPHN), asking
;; Call, More or Quit after each (CALPMT); Call dials it (CALFND).
;;
;; In:    HL = the text after FIND
TFIND:
    SUB A
    CALL FNDSET
    PUSH H
    CALL FNDADR
    JZ TELERR
    CALL GTXTTB
    XCHG
    POP H

TFIND_1:
    CALL STRSRC
    JNC TELPRM
    PUSH H
    PUSH D
    CALL FMTSET
    CALL PRTREC
    CNZ PRTPHN
    CALL CRLF
    CALL CALPMT
    JZ TELPRM
    CPI $43
    JZ CALFND
    POP D
    CALL SKPLIN
    POP H
    JMP TFIND_1

;; Prints a record's name, up to and with its first colon.
;;
;; In:    DE = the record
;; Out:   DE = after the colon, or the line feed's address with zero = set if the line ended first
PRTREC:
    CALL RECCHR
    RZ
    RST 4
    CPI $3A
    INX D
    JNZ PRTREC
    JMP RECCHR_1

;; Prints a record's number, up to a colon or the line's end; at a < it prints <> and stops, leaving the login
;; sequence out.
;;
;; In:    DE = the number
PRTPHN:
    CALL RECCHR
    RZ
    CPI $3C
    JZ PRTPHN_1
    CPI $3A
    RZ
    RST 4
    INX D
    JMP PRTPHN

PRTPHN_1:
    RST 4
    MVI A,$3E
    RST 4
    RET

;; Takes a record's next character, giving a beep and the prompt (TELERR) at the file's ^Z.
;;
;; In:    DE = the character's address
;; Out:   A = the character, DE = its address (the line feed's at the line's end), zero = set at the line's end
RECCHR:
    CALL NEXTCH
    DCX D
    LDAX D
    RZ

RECCHR_1:
    CPI $1A
    JZ TELERR
    RET

;; Clears port $BA's bit 7, PB7, which the Technical Reference gives as RS-232's RTS and which here closes the
;; telephone line's loop, off hook; dialing's pulses open it again (ONHOOK).
OFFHK:
    IN $BA
    ANI $7F
    OUT $BA
    RET

;; Disconnects the phone line: the modem's chip off (MDMDIS), the relay off (RLYOFF), and the line's loop open
;; (ONHOOK).
;;
;; Entry: ONHOOK = only opens the loop, setting port $BA's bit 7
DISC:
    CALL MDMDIS
    CALL RLYOFF

ONHOOK:
    IN $BA
    ORI $80
    OUT $BA
    RET

;; Turns on the relay for the telephone unit's signal selection, port $A8's bit 0, keeping bit 1 (A8IMG).
RLYON:
    LDA A8IMG
    ORI $01
    JMP OUTA8

;; Connects the phone line: off hook (OFFHK), with the relay and the modem's chip on (port $A8 = 3).
CONN:
    CALL OFFHK
    MVI A,$03
    JMP OUTA8

;; Turns the modem's chip off, port $A8's bit 1, keeping the relay (A8IMG).
;;
;; Entry: OUTA8 = writes A to port $A8 and A8IMG, with carry set
MDMDIS:
    LDA A8IMG
    ANI $01

OUTA8:
    STA A8IMG
    OUT $A8
    STC
    RET

;; Connects the modem and waits for a carrier (CARDET): with port $BB's bit 4, the ANS/ORIG switch, set it connects
;; (CONN) and waits; with it clear (MDMORG) the relay goes on and the line off hook, the carrier is awaited, and it
;; connects 2 seconds later.
;;
;; Out:   carry = set if SHIFT+BREAK stopped the wait
;; Entry: CARWT = waits for a carrier
MDMCON:
    IN $BB
    ANI $10
    JZ MDMORG
    CALL CONN

CARWT:
    CALL SHFBRK
    RC
    CALL CARDET
    JNZ CARWT
    RET

MDMORG:
    CALL RLYON
    CALL OFFHK
    NOP
    NOP
    NOP
    CALL CARWT
    RC
    MVI A,$05
    CALL PAUSEN
    CALL CONN
    ANA A
    RET

;; Waits about 2 seconds, 5 times DLY400.
;;
;; Entry: PAUSEN = waits A times about 0.4 seconds, A from 1
PAUSE:
    XRA A
    MVI A,$05

PAUSE_1:
    CNZ DLY400

PAUSEN:
    DCR A
    JNZ PAUSE_1

;; Waits about 0.4 seconds, 401 times DLY1MS.
;;
;; Entry: DLY1MS = waits about 1 millisecond
DLY400:
    MVI C,$C8

DLY400_1:
    CALL DLY1MS
    CALL DLY1MS
    DCR C
    JNZ DLY400_1

DLY1MS:
    MVI B,$AC

DLY1MS_1:
    DCR B
    JNZ DLY1MS_1
    RET

;; Dials the number at HL, with port $BA's bit 3, PB3, which selects the modem, set while it dials (DIALNO); after a
;; SHIFT+BREAK, or a login sequence on the RS-232 port, the line is dropped (DISC) and the relay turned on for 1.2
;; seconds and off again.
;;
;; In:    HL = the number
;; Out:   carry = set if SHIFT+BREAK stopped it or a login sequence came on the RS-232 port; zero = set after a
;;   login sequence
DIAL:
    IN $BA
    PUSH PSW
    ORI $08
    OUT $BA
    CALL DIALNO
    POP B
    PUSH PSW
    MOV A,B
    ANI $08
    MOV B,A
    IN $BA
    ANI $F7
    ORA B
    OUT $BA
    POP PSW
    RNC
    CALL DISC
    CALL RLYON
    MVI A,$03
    CALL PAUSEN

;; Turns the relay off, port $A8's bit 0, keeping the modem's chip (A8IMG).
RLYOFF:
    LDA A8IMG
    ANI $02
    JMP OUTA8

;; Dials the number at HL: off hook, then each digit as pulses (PULSE), = as a 2-second pause, until the line's end, a
;; ^Z, a colon or a <.
;;
;; Remarks: After a <, a login sequence follows on the modem (DIALND); otherwise the line is handed back (DISC).
;;
;; In:    HL = the number
DIALNO:
    XRA A
    STA A8IMG
    CALL ONHOOK
    CALL RLYON
    CALL DLY400
    CALL CONN
    CALL MDMDIS
    CALL PAUSE
    DCX H

DIALNO_1:
    CALL SHFBRK
    RC
    PUSH H
    XCHG
    CALL NEXTCH
    DCX D
    LDAX D
    POP H
    JZ DIALND
    CPI $1A
    JZ DIALND
    RST 2
    JZ DIALND
    PUSH PSW
    CC PULSE
    POP PSW
    JC DIALNO_1
    CPI $3C
    STC
    JZ DIALND
    CPI $3D
    CZ PAUSE
    JMP DIALNO_1

;; Ends the dialing: waits 0.4 seconds more at 20 pps; without a login sequence hands the line back (DISC); with one
;; sets the modem from SERSET (SETSER), waits for its carrier (MDMCON) and sends the sequence (LOGIN).
;;
;; Remarks: A login sequence on the RS-232 port, whose setting is not M, returns carry set.
DIALND:
    PUSH PSW
    LDA PPSFLG
    RRC
    CNC DLY400
    POP PSW
    JNC DISC
    LDA SERSET
    CPI $4D
    STC
    RNZ
    PUSH H
    LXI H,SERSET+1
    ANA A
    CALL SETSER
    MVI A,$04
    CALL PAUSEN
    POP H
    CALL MDMCON
    RC

;; Sends a login sequence, showing what is received (RCVSHW), up to a > or its end: = waits 2 seconds, ^x sends
;; CTRL-x, ?x waits until x is received, !x sends x as it is; any other character is sent.
;;
;; In:    HL = the sequence less 1
;; Out:   zero = set at its end, carry = set if SHIFT+BREAK stopped a wait for a character
LOGIN:
    CALL RCVSHW
    CALL LOGNXT
    RZ
    CPI $3E
    RZ
    CPI $3D
    JZ LOGIN_2
    CPI $5E
    JZ LOGIN_5
    CPI $3F
    JZ LOGIN_3
    CPI $21
    CZ LOGNXT
    RZ

LOGIN_1:
    CALL SD232C
    XRA A
    INR A

LOGIN_2:
    CZ PAUSE
    JMP LOGIN

LOGIN_3:
    CALL LOGNXT
    RZ

LOGIN_4:
    CALL RV232C
    RC
    RST 4
    CMP M
    JNZ LOGIN_4
    JMP LOGIN

LOGIN_5:
    CALL LOGNXT
    RZ
    ANI $1F
    JMP LOGIN_1

;; Takes the next character of the sequence.
;;
;; Out:   A = it, HL = its address, zero = set at the end
LOGNXT:
    INX H
    MOV A,M
    ANA A
    RET

;; Dials the digit in A as pulses, printing it, with interrupts off for the digit: 10 for 0, each a break (ONHOOK) and
;; a make (OFFHK), 64 and 36 milliseconds at 10 pps or 28 and 22 at 20, then a pause between digits.
;;
;; In:    A = the digit's character
PULSE:
    RST 4
    DI
    ANI $0F
    MOV C,A
    JNZ PULSE_1
    MVI C,$0A

PULSE_1:
    LDA PPSFLG
    RRC
    LXI D,$161C
    JNC PULSE_2
    LXI D,$2440

PULSE_2:
    CALL ONHOOK

PULSE_3:
    CALL DLY1MS
    DCR E
    JNZ PULSE_3
    CALL OFFHK

PULSE_4:
    CALL DLY1MS
    DCR D
    JNZ PULSE_4
    DCR C
    JNZ PULSE_1
    EI
    LDA PPSFLG
    ANI $01
    INR A
    JMP PAUSEN

;; TERM's function keys: Prev, Down, Up and Bye, with F4 to F7 empty; DUPLBL, ECOLBL and WAILBL fill F4 to F6.
TRMKEY:
    .byte $50, $72, $65, $F6, $44, $6F, $77, $EE, $20, $55, $F0, $80, $80, $80, $80, $42
    .byte $79, $E5

;; TERM: sets the serial port from SERSET (SETSER), for the modem waits for its carrier (MDMCON), and runs the
;; terminal; a SHIFT+BREAK during the wait ends it.
;;
;; Entry: TRMRUN = runs the terminal, from CALL after a login
TTERM:
    LXI H,SERSET-1
    RST 2
    CNC INXHRT
    PUSH PSW
    CALL SETSER
    POP PSW
    CMC
    CC MDMCON
    JC TRMEND

TRMRUN:
    MVI A,$40
    STA FNKMOD
    STA CURLIN+1                        ; CURLIN's high byte: not direct mode ($FFFF)
    XRA A
    STA DLFLG
    STA ULFLG
    CALL PRVCLR
    LXI H,TRMKEY
    CALL STFNK
    CALL DUPLBL
    CALL ECOLBL
    CALL WAILBL
    CALL DSPFNK
    CALL CURSON

;; The terminal's loop: a key typed is sent (SD232C), and shown at half duplex; a character received is shown, printed
;; when Echo is on (PRTECO) and kept when downloading (DLCHR); the function keys go to TRMFN. On the Tandy 102 a DEL
;; received on the modem is dropped (RCVDEL).
;;
;; Remarks: With XON/XOFF on, F6's label shows Wait while the other end has sent XOFF.
TRMLP:
    CALL STKRST
    LXI H,TRMERR
    SHLD ERRVEC
    LDA XONENA
    ANA A
    JZ TRMLP_1
    LDA RMTXOF
    LXI H,FNKTXT+5*16
    XRA M
    RRC
    CC WAILBL

TRMLP_1:
    CALL CHSNS
    JZ TRMLP_2
    CALL CHGET
    JC TRMFN
    MOV B,A
    LDA DUPLEX
    ANA A
    MOV A,B
    CZ LCD
    ANA A
    CNZ SD232C
    JC TRMBRK

TRMLP_2:
    CALL RCVX
    JZ TRMLP

.if MODEL = 100
    CALL RV232C
.else
    CALL RCVDEL
.endif

    JC TRMLP
    RST 4
    MOV B,A
    LDA PRTECO
    ANA A
    MOV A,B
    CNZ PRTTAB
    CALL DLCHR
    JMP TRMLP

;; SHIFT+BREAK while sending: forgets the other end's XOFF (RMTXOF) and waits for the keys to be let go.
TRMBRK:
    XRA A
    STA RMTXOF

TRMBRK_1:
    CALL SHFBRK
    JC TRMBRK_1
    JMP TRMLP

;; The terminal's error trap (ERRVEC): beeps and turns Echo off.
TRMERR:
    CALL ST_BEEP
    XRA A
    STA PRTECO
    CALL ECOLBL
    JMP TRMLP

;; Runs the routine in TRMFNK for the function key in A, $F8 to $FF for F1 to F8, returning to TRMLP.
;;
;; In:    A = the key
TRMFN:
    MOV E,A
    MVI D,$FF
    LXI H,TRMFNK+16
    DAD D
    DAD D
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    LXI D,TRMLP
    PUSH D
    PCHL

TRMFNK:
    .word PRVKEY                        ; F1
    .word DOWNLD                        ; F2
    .word UPLOAD                        ; F3
    .word DUPKEY                        ; F4
    .word ECOKEY                        ; F5
    .word TRMF6                         ; F6
    .word TRMF7                         ; F7
    .word BYEKEY                        ; F8

;; F6: only through the hook at offset $32 (HOOK).
TRMF6:
    RST 7
    .byte $32                           ; the hook's offset in the table at $FADA
    RET

;; F7: only through the hook at offset $34 (HOOK).
TRMF7:
    RST 7
    .byte $34                           ; the hook's offset in the table at $FADA
    RET

;; F1, Prev: shows the previous screen (PRVSHW) until a key is pressed, then the terminal's again (REDRAW).
PRVKEY:
    CALL DRWCHK
    CALL CUROFF
    CALL PRVSHW

PRVKEY_1:
    CALL CHSNS
    JZ PRVKEY_1
    CALL CHGET
    CALL REDRAW
    CALL CURSON
    JMP ESCRSM

;; F4: switches between full and half duplex (DUPLEX).
;;
;; Entry: DUPLBL = sets F4's label, Full or Half
DUPKEY:
    LXI H,DUPLEX
    MOV A,M
    CMA
    MOV M,A

DUPLBL:
    LDA DUPLEX
    LXI D,FNKTXT+3*16
    LXI H,DUPTXT
    JMP SETLBL

;; F5: turns Echo, printing what is received, on or off (PRTECO).
;;
;; Entry: ECOLBL = sets F5's label, Echo or blank
ECOKEY:
    LXI H,PRTECO
    MOV A,M
    CMA
    MOV M,A

ECOLBL:
    LDA PRTECO
    LXI D,FNKTXT+4*16
    LXI H,ECOTXT
    JMP SETLBL

;; Sets F6's label: Wait while the other end has sent XOFF (RMTXOF), else blank.
;;
;; Entry: SETLBL = copies the first 4 characters at HL, or the next 4 for A = 0, into the key at DE, clears its other
;;   12 and shows the keys' line (FNKSB)
WAILBL:
    LDA RMTXOF
    LXI D,FNKTXT+5*16
    LXI H,WAITXT

SETLBL:
    ANA A
    LXI B,$0004
    JNZ SETLBL_1
    DAD B

SETLBL_1:
    MOV B,C
    CALL CPYMEM
    MVI B,$0C
    XRA A

SETLBL_2:
    STAX D
    INX D
    DCR B
    JNZ SETLBL_2
    JMP FNKSB

;; F4's labels, Full and Half.
DUPTXT:
    .byte "FullHalf"

;; F5's labels, Echo and blank.
ECOTXT:
    .byte "Echo    "

;; A carriage return, a space and Wait, which LOAD prints while it reads a file (LineInput.asm).
WAIMSG:
    .byte $0D, $20

;; F6's labels, Wait and blank.
WAITXT:
    .byte "Wait ", $00, $20, $20

;; F3, Up: sends a DO file, asking for its name and a width; with a width of 10 to 132 each line is formatted to it
;; (FMTLIN, into LINBUF, TEXT's line buffer); with no width the text is sent as it is. CTRL-C stops it and CTRL-S
;; pauses it.
;;
;; Remarks: When a download is on, or for an empty or bad name, a bad width or BREAK at its prompt, it says Upload
;; aborted; a file not found says No file, then Upload aborted. A line feed after a carriage return is not sent unless
;; UPLLF is set. The hook at offset $36 sees each character. ULFLG is set before the width is checked, and an abort
;; there leaves it set, with F3's label reversed.
;;
;; Errors: Upload aborted for an error
UPLOAD:
    LXI H,ULABRT
    SHLD ERRVEC
    PUSH H
    LDA DLFLG
    ANA A
    RNZ
    CALL LNKFIL
    LXI H,UPLMSG
    CALL NEWPRT
    CALL QINLIN
    RST 2
    ANA A
    RZ
    STA LSTCHR
    CALL NAMLEN
    CALL NAMSTR
    RNZ
    CALL FNDDO
    LXI H,NOFILE
    JZ NEWPRT
    XCHG
    XTHL
    PUSH H
    LXI H,WIDPMT
    CALL NEWPRT
    CALL INLIN
    RC
    RST 2
    ANA A
    MVI A,$01
    STA ULFLG
    STA FMTPRT
    JZ UPLOAD_1
    CALL GETBYT
    CPI $0A
    RC
    CPI $85
    RNC
    LXI H,LINBUF
    SHLD LINPTR
    STA FMTWID
    STA ULFLG
    POP PSW
    POP D
    .byte $01                           ; LXI B,$E1F1: skips the next two bytes

UPLOAD_1:
    POP PSW
    POP H
    PUSH D
    PUSH H
    CALL FNKSB
    POP H
    POP D

UPLOAD_2:
    LDA ULFLG
    DCR A
    JZ UPLOAD_4
    PUSH D
    XCHG
    LHLD LINPTR
    XCHG
    RST 3
    POP D
    JNZ UPLOAD_4
    CALL FMTLIN
    MOV A,D
    ANA E
    INR A
    JNZ UPLOAD_3
    LHLD LINPTR
    MVI M,$1A
    INX H
    SHLD LINPTR

UPLOAD_3:
    LXI H,LINBUF

UPLOAD_4:
    MOV A,M
    CPI $1A
    RST 7
    .byte $36                           ; the hook's offset in the table at $FADA
    JZ UPLEND
    CPI $0A
    JNZ UPLOAD_5
    LDA UPLLF
    ANA A
    JNZ UPLOAD_5
    LDA LSTCHR
    CPI Ascii::CR

UPLOAD_5:
    MOV A,M
    STA LSTCHR
    JZ UPLOAD_6
    CALL SD232C
    CALL RCVSHW

UPLOAD_6:
    INX H
    CALL CHSNS
    JZ UPLOAD_2
    CALL CHGET
    CPI $03
    JZ UPLEND
    CPI $13
    CZ CHGET
    CPI $03
    JNZ UPLOAD_2

;; Ends an upload (ULFLG = 0) and shows the keys' line.
UPLEND:
    XRA A
    STA ULFLG
    JMP FNKSB

;; Shows every character received that waits (RCVX, RV232C).
RCVSHW:
    CALL RCVX
    RZ
    CALL RV232C
    RST 4
    JMP RCVSHW

;; F2, Down: turns downloading on, asking for a DO file's name, made empty (NAMTXT, KILASC_1 for an old one), or
;; off (DLEND).
DOWNLD:
    CALL LNKFIL
    LDA DLFLG
    XRI $FF
    STA DLFLG
    JZ DLEND
    LXI H,DLABRT
    SHLD ERRVEC
    PUSH H
    LXI H,DNLMSG
    CALL NEWPRT
    CALL QINLIN
    RST 2
    ANA A
    RZ
    STA LSTCHR
    POP PSW

DOWNLD_1:
    PUSH H
    CALL NAMTXT
    JC DOWNLD_2
    SHLD DLPTR
    CALL EOFSRC
    POP PSW
    CALL OPNGAP
    JMP FNKSB

DOWNLD_2:
    XCHG
    CALL KILASC_1
    POP H
    JMP DOWNLD_1

;; Ends a download: shows the keys' line and goes on at CLSGAP (Text.asm).
DLEND:
    CALL FNKSB
    JMP CLSGAP

;; Keeps a received character in the download's file when downloading (DLFLG), after DLFILT, a carriage return with
;; a line feed after it.
;;
;; In:    A = the character
DLCHR:
    MOV C,A
    LDA DLFLG
    ANA A
    MOV A,C
    RZ
    CALL DLFILT
    RZ
    JNC DLCHR_1
    CALL DLCHR_1
    MVI A,$0A

DLCHR_1:
    LHLD DLPTR
    CALL INSBYT
    SHLD DLPTR
    RNC

;; Stops the download: Download aborted, when memory is full, the name is empty or an error comes while asking for it.
DLABRT:
    XRA A
    STA DLFLG
    CALL FNKSB
    LXI H,DNLWRD
    JMP ULABRT_1

;; The upload's error trap (ERRVEC): Upload aborted.
;;
;; Entry: ULABRT_1 = prints the word at HL and aborted, then goes back to TRMLP
ULABRT:
    LXI H,UPLWRD

ULABRT_1:
    CALL NEWPRT
    LXI H,ABTMSG
    CALL STROUT
    JMP TRMLP

;; Filters a character for the download, and for TEXT's loading too: drops NUL, ^Z, DEL and a line feed after a
;; carriage return, keeping the last character in LSTCHR.
;;
;; In:    A = the character
;; Out:   zero = set to drop it, carry = set for a carriage return
DLFILT:
    MOV C,A
    ANA A
    RZ
    CPI $1A
    RZ
    CPI $7F
    RZ
    CPI $0A
    JNZ DLFILT_1
    LDA LSTCHR
    CPI Ascii::CR

DLFILT_1:
    MOV A,C
    STA LSTCHR
    RZ
    CPI Ascii::CR
    STC
    CMC
    RNZ
    ANA A
    STC
    RET

;; F8, Bye: asks Disconnect and ends the terminal for Y (TRMEND); any other answer prints aborted.
BYEKEY:
    LXI H,DSCMSG
    CALL NEWPRT
    CALL QINLIN
    RST 2
    CALL MAKUPS
    CPI $59
    JZ TRMEND
    LXI H,ABTMSG
    CALL NEWPRT
    JMP TRMLP

;; Ends the terminal: FNKMOD is cleared (its bit 6, TERM's mode: the function keys give codes and the previous screen
;; is kept), the downloads and uploads stop, the port is turned off, the line dropped (DISC), and back to TELCOM.
TRMEND:
    XRA A
    STA FNKMOD
    MOV L,A
    MOV H,A
    SHLD DLFLG
    CALL CLSCOM
    CALL CUROFF
    CALL DISC
    CALL FIXGAP
    JMP TELCOM

;; F3's prompt, File to Upload; UPLWRD is its last word.
UPLMSG:
    .byte "File to "

UPLWRD:
    .byte "Upload", $00

;; F2's prompt, File to Download; DNLWRD is its last word.
DNLMSG:
    .byte "File to "

DNLWRD:
    .byte "Download", $00

;; The end of a stopped transfer's message.
ABTMSG:
    .byte " aborted", Ascii::CR, Ascii::LF, $00

;; F3's message for a file not found.
NOFILE:
    .byte "No file", Ascii::CR, Ascii::LF, $00

;; F8's prompt.
DSCMSG:
    .byte "Disconnect", $00

;; Prints the text at HL on a new line (CRDONZ, STROUT).
NEWPRT:
    CALL CRDONZ
    JMP STROUT
