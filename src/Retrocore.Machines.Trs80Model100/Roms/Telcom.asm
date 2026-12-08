;; MODEL 100 ROM: TELCOM
;;
;; Runs at $5146-$5796. Model100.asm describes the ROM as a whole and how it is named.

TELCOM:
    CALL UNLOCK
    LXI H,TELFNK
    CALL STDSPF
    JMP STATPR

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

TELFNK:
    .byte "Find", $A0, "Call", $A0, "Stat", $A0, $54
    .byte $65, $72, $6D, $8D, $80, $80, $80, "Menu", $8D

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

PPSMSG:
    .byte "0 pps", $00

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

CALFND:
    LXI H,CALMSG
    CALL PRTTXT
    POP D
    CALL PRTREC
    JZ TELERR
    XCHG
    .byte $F6                           ; ORI $37: skips the next byte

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

CALMSG:
    .byte "Calling ", $00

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

PRTREC:
    CALL RECCHR
    RZ
    RST 4
    CPI $3A
    INX D
    JNZ PRTREC
    JMP RECCHR_1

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

RECCHR:
    CALL NEXTCH
    DCX D
    LDAX D
    RZ

RECCHR_1:
    CPI $1A
    JZ TELERR
    RET

OFFHK:
    IN $BA
    ANI $7F
    OUT $BA
    RET

DISC:
    CALL MDMDIS
    CALL RLYOFF

ONHOOK:
    IN $BA
    ORI $80
    OUT $BA
    RET

RLYON:
    LDA A8IMG
    ORI $01
    JMP OUTA8

CONN:
    CALL OFFHK
    MVI A,$03
    JMP OUTA8

MDMDIS:
    LDA A8IMG
    ANI $01

OUTA8:
    STA A8IMG
    OUT $A8
    STC
    RET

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

PAUSE:
    XRA A
    MVI A,$05

PAUSE_1:
    CNZ DLY400

PAUSEN:
    DCR A
    JNZ PAUSE_1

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

RLYOFF:
    LDA A8IMG
    ANI $02
    JMP OUTA8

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

LOGNXT:
    INX H
    MOV A,M
    ANA A
    RET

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

TRMKEY:
    .byte $50, $72, $65, $F6, $44, $6F, $77, $EE, $20, $55, $F0, $80, $80, $80, $80, $42
    .byte $79, $E5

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
    STA D_F650
    STA D_F67B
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

TRMBRK:
    XRA A
    STA RMTXOF

TRMBRK_1:
    CALL SHFBRK
    JC TRMBRK_1
    JMP TRMLP

TRMERR:
    CALL ST_BEEP
    XRA A
    STA PRTECO
    CALL ECOLBL
    JMP TRMLP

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
    .word TRMF6                        ; F6
    .word TRMF7                        ; F7
    .word BYEKEY                        ; F8

TRMF6:
    RST 7
    .byte $32                           ; the hook's offset in the table at $FADA
    RET

TRMF7:
    RST 7
    .byte $34                           ; the hook's offset in the table at $FADA
    RET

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

DUPTXT:
    .byte "FullHalf"

ECOTXT:
    .byte "Echo    "

WAIMSG:
    .byte $0D, $20

WAITXT:
    .byte "Wait ", $00, $20, $20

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
    LXI H,D_670C
    CALL NEWPRT
    CALL INLIN
    RC
    RST 2
    ANA A
    MVI A,$01
    STA ULFLG
    STA D_F920
    JZ UPLOAD_1
    CALL GETBYT
    CPI $0A
    RC
    CPI $85
    RNC
    LXI H,ULBUF
    SHLD ULPTR
    STA D_F922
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
    LHLD ULPTR
    XCHG
    RST 3
    POP D
    JNZ UPLOAD_4
    CALL L_67DF
    MOV A,D
    ANA E
    INR A
    JNZ UPLOAD_3
    LHLD ULPTR
    MVI M,$1A
    INX H
    SHLD ULPTR

UPLOAD_3:
    LXI H,ULBUF

UPLOAD_4:
    MOV A,M
    CPI $1A
    RST 7
    .byte $36                           ; the hook's offset in the table at $FADA
    JZ UPLEND
    CPI $0A
    JNZ UPLOAD_5
    LDA D_F65A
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

UPLEND:
    XRA A
    STA ULFLG
    JMP FNKSB

RCVSHW:
    CALL RCVX
    RZ
    CALL RV232C
    RST 4
    JMP RCVSHW

DOWNLD:
    CALL LNKFIL
    LDA DLFLG
    XRI $FF
    STA DLFLG
    JZ DLEND
    LXI H,DLFULL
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
    CALL L_6B2D
    POP PSW
    CALL L_634A
    JMP FNKSB

DOWNLD_2:
    XCHG
    CALL KILASC_1
    POP H
    JMP DOWNLD_1

DLEND:
    CALL FNKSB
    JMP L_6383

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
    CALL L_6396
    SHLD DLPTR
    RNC

DLFULL:
    XRA A
    STA DLFLG
    CALL FNKSB
    LXI H,DNLWRD
    JMP ULABRT_1

ULABRT:
    LXI H,UPLWRD

ULABRT_1:
    CALL NEWPRT
    LXI H,ABTMSG
    CALL STROUT
    JMP TRMLP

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

TRMEND:
    XRA A
    STA D_F650
    MOV L,A
    MOV H,A
    SHLD DLFLG
    CALL CLSCOM
    CALL CUROFF
    CALL DISC
    CALL L_6370
    JMP TELCOM

UPLMSG:
    .byte "File to "

UPLWRD:
    .byte "Upload", $00

DNLMSG:
    .byte "File to "

DNLWRD:
    .byte "Download", $00

ABTMSG:
    .byte " aborted", Ascii::CR, Ascii::LF, $00

NOFILE:
    .byte "No file", Ascii::CR, Ascii::LF, $00

DSCMSG:
    .byte "Disconnect", $00

NEWPRT:
    CALL CRDONZ
    JMP STROUT
