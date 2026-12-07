;; MODEL 100 ROM: THE KEYBOARD QUEUE, POWER, THE CASSETTE'S MOTOR AND BYTES, AND THE DEVICES' DRIVERS
;;
;; Runs at $12CB-$19AA. Model100.asm describes the ROM as a whole and how it is named.

CHGET:
    PUSH H
    PUSH D
    PUSH B
    CALL KEYGET
    JMP POPBDH

KEYGET:
    RST 7
    .byte $04                           ; the hook's offset in the table at $FADA
    LHLD FNKPTR
    INR H
    DCR H
    JZ PSTCHR
    MOV B,M
    MOV A,B
    ORA A
    JZ KEYGET_1
    INX H
    MOV A,M
    ORA A
    JNZ KEYGET_2

KEYGET_1:
    MOV H,A

KEYGET_2:
    SHLD FNKPTR
    MOV A,B
    RET

PSTKEY:
    LDA D_F650
    ADD A
    RC
    LXI H,$0000
    SHLD PSTPTR
    MVI A,$0D
    STA PSTLST

PSTCHR:
    LHLD PSTPTR
    MOV A,L
    ANA H
    INR A
    JZ KEYWT
    PUSH H
    LDA PSTLST
    CPI $0D
    CZ LNKFIL
    LHLD D_F9A5
    POP D
    DAD D
    MOV A,M
    STA PSTLST
    MOV B,A
    CPI $1A
    MVI A,$00
    JZ PSTCHR_1
    CALL KEYX
    JC PSTCHR_1
    INX H
    MOV A,M
    XCHG
    INX H
    SHLD PSTPTR
    CPI $1A
    MOV A,B
    STC
    CMC
    RNZ

PSTCHR_1:
    LXI H,$FFFF
    SHLD PSTPTR
    RET

KEYWT:
    CALL CHSNS
    JNZ KEYWT_2
    CALL KEYCON
    MVI A,$FF
    STA D_F656

KEYWT_1:
    CALL CHSNS
    JZ KEYWT_1
    XRA A
    STA D_F656
    CALL KEYCOF

KEYWT_2:
    LXI H,PWRDUE
    MOV A,M
    ANA A
    JNZ PWRREQ
    CALL PWRRLD
    CALL KYREAD
    RNC
    SUI $0B
    JZ PSTKEY
    JNC PWRREQ_1
    INR A
    JZ KEYWT_4
    INR A
    JZ PRTLCD
    INR A
    JZ LBLKEY
    MOV E,A
    LDA D_F650
    ADD A
    ADD A
    MOV A,E
    RC
    MVI D,$FF
    XCHG
    DAD H
    DAD H
    DAD H
    DAD H
    LXI D,$F809
    DAD D
    LDA D_F650
    ANA A
    JP KEYWT_3
    INX H
    INX H
    INX H
    INX H

KEYWT_3:
    SHLD FNKPTR
    JMP KEYGET

KEYWT_4:
    LHLD D_F88A
    JMP KEYWT_3

LBLKEY:
    LDA D_FAAD
    ANA A
    RZ
    LDA SYSLIN
    XRI $FF

LBLSET:
    JZ ERAFNK
    JMP DSPFNK

PWRREQ:
    DI
    MVI M,$00
    LDA PWRSET
    DCX H
    MOV M,A
    CALL PWROFF

PWRREQ_1:
    XRA A
    RET

KEYCON:
    LDA CSRFLG
    STA CSRSAV
    ANA A
    RNZ
    CALL CURSON
    JMP ESCRSM

KEYCOF:
    LDA CSRSAV
    ANA A
    RNZ
    CALL CUROFF
    JMP ESCRSM

CHSNS:
    LDA D_F62D
    ANA A
    RNZ
    LDA PWRDUE
    ANA A
    RNZ
    PUSH H
    LHLD PSTPTR
    MOV A,L
    ANA H
    INR A
    POP H
    RNZ
    RST 7
    .byte $06                           ; the hook's offset in the table at $FADA
    JMP KEYX

ISCNTC:
    CALL BRKCHK
    RZ
    CPI $03
    JZ ISCNTC_2
    CPI $13
    RNZ
    CALL KEYCON

ISCNTC_1:
    CALL BRKCHK
    CPI $13
    JZ KEYCOF
    CPI $03
    JNZ ISCNTC_1
    CALL KEYCOF

ISCNTC_2:
    XRA A
    STA KBCNT
    JMP ST_STOP

ST_POWER:
    SUI $A4
    JZ PWRCON
    CPI $27
    JNZ PWRNUM
    RST 2
    JZ PWRHLT
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte TK_RESUME                     ; SYNCHR
    JNZ SNERR
    JMP PWROFF

PWRFAL:
    PUSH PSW
    LDA D_F656
    ANA A
    MVI A,$01
    STA D_F656
    JNZ PWRHLT
    POP PSW

PWROFF:
    DI
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LXI H,$0000
    DAD SP
    SHLD PWRSP
    LXI H,$9C0B
    SHLD D_F5F2

PWRHLT:
    DI
    IN $BA
    ORI $10
    OUT $BA
    HLT

PWRCON:
    CALL SETPWR
    STA PWRDUE
    RST 2
    RET

PWRNUM:
    CALL GETBYT
    CPI $0A
    JC FCERR

SETPWR:
    STA PWRSET
    STA PWRCNT
    RET

PNOTAB:
    RST 7
    .byte $0A                           ; the hook's offset in the table at $FADA
    CALL PRINTR
    JNC PNOTAB_1
    XRA A
    STA LPTOK
    JMP IOERR

PNOTAB_1:
    PUSH PSW
    MVI A,$FF
    STA LPTOK
    CALL PWRRLD
    POP PSW
    RET

CASRDH:
    CALL CTON
    CALL SYNCR
    RNC

CTOERR:
    CALL CTOFF

IOERR:
    MVI E,ERR_IO
    JMP ERROR

CASWRH:
    CALL CTON
    LXI B,$0000

CASWRH_1:
    DCX B
    MOV A,B
    ORA C
    JNZ CASWRH_1
    JMP SYNCW

CTON:
    DI
    .byte $11                           ; LXI D,$1EFB: skips the next two bytes

CTOFF:
    EI
    MVI E,$00
    JMP CASMTR

CASIN:
    PUSH D
    PUSH H
    PUSH B
    CALL DATAR
    JC CTOERR
    MOV A,D
    POP B
    ADD C
    MOV C,A
    MOV A,D
    POP H
    POP D
    RET

CSOUT:
    PUSH D
    PUSH H
    MOV D,A
    ADD C
    MOV C,A
    PUSH B
    MOV A,D
    CALL DATAW
    JC CTOERR
    POP B
    POP H
    POP D
    RET

LCDDEV:
    .word LCDOPN                        ; the driver's routine 0
    .word L_4D59                        ; the driver's routine 1
    .word LCDOUT                        ; the driver's routine 2

LCDOPN:
    MVI A,$02
    CMP E
    JNZ NMERR

OPNFIN:
    SHLD PTRFIL
    MOV M,E
    POP PSW
    POP H
    RET

LCDOUT:
    POP PSW
    PUSH PSW
    CALL DSP_1

DEVDON:
    CALL PWRRLD

POPALL:
    POP PSW

POPBDH:
    POP B
    POP D
    POP H
    RET

CRTDEV:
    .word CRTOPN                        ; the driver's routine 0
    .word L_4D59                        ; the driver's routine 1
    .word CRTOUT                        ; the driver's routine 2

CRTOPN:
    RST 7
    .byte $40                           ; the hook's offset in the table at $FADA

CRTOUT:
    RST 7
    .byte $44                           ; the hook's offset in the table at $FADA

RAMDEV:
    .word RAMOPN                        ; the driver's routine 0
    .word RAMCLS                        ; the driver's routine 1
    .word RAMOUT                        ; the driver's routine 2
    .word RAMIN                        ; the driver's routine 3
    .word RAMBAK                        ; the driver's routine 4

RAMOPN:
    PUSH H
    PUSH D
    INX H
    INX H
    PUSH H
    MOV A,E
    CPI $01
    JZ RAMOPN_4
    CPI $08
    JZ RAMOPN_5

RAMOPN_1:
    CALL MAKTXT
    JC RAMOPN_7
    PUSH D
    CALL STKINC
    POP D

RAMOPN_2:
    LXI B,$0000

RAMOPN_3:
    POP H
    LDAX D
    ANI $02
    JNZ AOERR
    LDAX D
    ORI $02
    STAX D
    INX D
    MOV M,E
    INX H
    MOV M,D
    INX H
    INX H
    INX H
    MVI M,$00
    INX H
    MOV M,C
    INX H
    MOV M,B
    POP D
    POP H
    JMP OPNFIN

RAMOPN_4:
    LDA D_F651
    ANA A
    LXI H,$F9AF
    CZ FNDDO
    JZ FFERR
    XCHG
    CALL RAMPBK
    XRA A
    MOV M,A
    MOV L,A
    MOV H,A
    SHLD D_FAD8
    JMP RAMOPN_2

RAMOPN_5:
    POP H
    POP D
    MVI E,$02
    PUSH D
    PUSH H
    CALL LNKFIL
    CALL FNDDO
    JZ RAMOPN_1
    MOV E,L
    MOV D,H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    LXI B,$FFFF

RAMOPN_6:
    MOV A,M
    INX H
    INX B
    CPI $1A
    JNZ RAMOPN_6
    JMP RAMOPN_3

RAMOPN_7:
    LDAX D
    ANI $02
    JNZ AOERR
    XCHG
    CALL KILASC_1
    JMP RAMOPN_1

RAMCLS:
    PUSH H
    CALL RAMUNO
    POP H
    CALL BUFCNT
    CNZ RAMWR
    CALL RAMPBK
    MVI M,$00
    JMP L_4D59

RAMUNO:
    INX H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    DCX H
    MOV A,M
    ANI $FD
    MOV M,A
    RET

RAMOUT:
    POP PSW
    PUSH PSW
    LXI B,DEVDON
    PUSH B
    ANA A
    RZ
    CPI $1A
    RZ
    CPI $7F
    RZ
    CALL BUFPUT
    RNZ
    LXI B,$0100
    JMP RAMWR

RAMIN:
    XCHG
    CALL RAMPBK
    CALL GETBAK
    XCHG
    CALL BUFGET
    JNZ RAMIN_2
    XCHG
    LHLD D_FC87
    RST 3
    PUSH PSW
    PUSH D
    CNZ LNKFIL
    POP H
    POP PSW
    LXI B,$FFF9
    DAD B
    MOV E,M
    INX H
    MOV D,M
    XCHG
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    JNZ RAMIN_1
    PUSH D
    XCHG
    LHLD D_FAD8
    XCHG
    DAD D
    POP D

RAMIN_1:
    XCHG
    INX H
    INX H
    INX H
    INX H
    MOV C,M
    INX H
    MOV B,M
    INR M
    INX H
    XCHG
    DAD B
    MVI B,$00
    CALL L_2542
    XCHG
    DCR H
    XRA A

RAMIN_2:
    MOV C,A
    DAD B
    MOV A,M
    CPI $1A
    STC
    CMC
    JNZ L_4E8A
    CALL RAMPBK
    MOV M,A
    STC
    JMP L_4E8A

RAMBAK:
    CALL RAMPBK
    JMP SETBAK

RAMWR:
    PUSH H
    PUSH B
    PUSH H
    XCHG
    LHLD D_FC87
    RST 3
    CNZ LNKFIL
    POP H
    DCX H
    MOV D,M
    DCX H
    MOV E,M
    XCHG
    POP B
    PUSH B
    PUSH H
    DAD B
    XCHG
    MOV M,E
    INX H
    MOV M,D
    LXI B,$FFFA
    DAD B
    MOV E,M
    INX H
    MOV D,M
    LDAX D
    MOV L,A
    INX D
    LDAX D
    MOV H,A
    POP B
    DAD B
    POP B
    PUSH H
    PUSH B
    CALL MAKHOL
    CNC STKADJ
    POP B
    POP D
    POP H
    JC RAMWR_2
    PUSH H

RAMWR_1:
    MOV A,M
    STAX D
    INX D
    INX H
    DCR C
    JNZ RAMWR_1
    POP D
    LHLD D_FC87
    RST 3
    RZ
    JMP LNKFIL

RAMWR_2:
    LXI B,$FFF7
    DAD B
    MVI M,$00
    CALL RAMUNO
    JMP OMERR

RAMPBK:
    PUSH D
    LHLD D_FAA2
    LXI D,$FA91
    DAD D
    POP D
    RET

CASDEV:
    .word CASOPN                        ; the driver's routine 0
    .word CASCLS                        ; the driver's routine 1
    .word CASPUT                        ; the driver's routine 2
    .word CASGET                        ; the driver's routine 3
    .word CASBAK                        ; the driver's routine 4

CASOPN:
    PUSH H
    PUSH D
    LXI B,$0006
    DAD B
    XRA A
    MOV M,A
    STA CASPBK
    MOV A,E
    CPI $08
    JZ NMERR
    CPI $01
    JZ CASOPN_2
    CALL L_260E

CASOPN_1:
    POP D
    POP H
    JMP OPNFIN

CASOPN_2:
    CALL L_2653
    JMP CASOPN_1

CASCLS:
    CALL BUFCNT
    JZ CASCLS_2
    PUSH H
    DAD B

CASCLS_1:
    MVI M,$1A
    INX H
    INR C
    JNZ CASCLS_1
    POP H
    CALL CASBLK

CASCLS_2:
    XRA A
    STA CASPBK
    JMP L_4D59

CASPUT:
    POP PSW
    PUSH PSW
    CALL BUFPUT
    CZ CASBLK
    JMP DEVDON

CASGET:
    XCHG
    LXI H,CASPBK
    CALL GETBAK
    XCHG
    CALL BUFGET
    JNZ CASGET_2
    PUSH H
    CALL L_26D1
    POP H
    LXI B,$0000

CASGET_1:
    CALL CASIN
    MOV M,A
    INX H
    DCR B
    JNZ CASGET_1
    CALL CASIN
    MOV A,C
    ANA A
    JNZ CTOERR
    CALL CTOFF
    DCR H
    XRA A
    MOV B,A

CASGET_2:
    MOV C,A
    DAD B
    MOV A,M
    CPI $1A
    STC
    CMC
    JNZ L_4E8A
    STA CASPBK
    STC
    JMP L_4E8A

CASBAK:
    LXI H,CASPBK
    JMP SETBAK

CASBLK:
    PUSH H
    CALL L_2648
    POP H
    LXI B,$0000

CASBLK_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCR B
    JNZ CASBLK_1
    JMP L_2635

BUFCNT:
    MOV A,M
    CPI $01
    RZ
    LXI B,$0006
    DAD B
    MOV A,M
    MOV C,A
    MVI M,$00
    JMP BUFADR

BUFPUT:
    MOV E,A
    LXI B,$0006
    DAD B
    MOV A,M
    INR M
    INX H
    INX H
    INX H
    PUSH H
    MOV C,A
    DAD B
    MOV M,E
    POP H
    RET

BUFGET:
    LXI B,$0006
    DAD B
    MOV A,M
    INR M

BUFADR:
    INX H
    INX H
    INX H
    ANA A
    RET

LPTDEV:
    .word LCDOPN                        ; the driver's routine 0
    .word L_4D59                        ; the driver's routine 1
    .word LPTPUT                        ; the driver's routine 2

LPTPUT:
    POP PSW
    PUSH PSW
    CALL PRTTAB
    JMP DEVDON

COMDEV:
    .word COMOPN                        ; the driver's routine 0
    .word COMCLS                        ; the driver's routine 1
    .word COMPUT                        ; the driver's routine 2
    .word COMGET                        ; the driver's routine 3
    .word COMBAK                        ; the driver's routine 4

MDMOPN:
    .byte $F6                           ; ORI $37: skips the next byte

COMOPN:
    STC
    PUSH PSW
    CC DISC
    POP PSW
    PUSH PSW
    PUSH H
    PUSH D
    LXI H,FILNAM
    CALL SETSER
    POP D
    MOV A,E
    CPI $08
    JZ NMERR
    SUI $01
    JNZ COMOPN_1
    STA COMPBK

COMOPN_1:
    POP H
    POP PSW
    JC OPNFIN
    CALL L_52E4
    JC IOERR
    MVI A,$02
    CALL L_5316
    JMP OPNFIN

COMCLS:
    CALL CLSCOM
    XRA A
    STA COMPBK
    JMP L_4D59

COMPUT:
    POP PSW
    PUSH PSW
    CALL SD232C
    JMP DEVDON

COMGET:
    LXI H,COMPBK
    CALL GETBAK
    CALL RV232C
    JC IOERR
    CPI $1A
    STC
    CMC
    JNZ L_4E8A
    STA COMPBK
    STC
    JMP L_4E8A

COMBAK:
    LXI H,COMPBK

SETBAK:
    MOV M,C
    JMP NOSKCR

MDMDEV:
    .word MDMOPN                        ; the driver's routine 0
    .word MDMCLS                        ; the driver's routine 1
    .word COMPUT                        ; the driver's routine 2
    .word COMGET                        ; the driver's routine 3
    .word COMBAK                        ; the driver's routine 4

MDMCLS:
    MVI A,$02
    CALL L_5316
    CALL DISC
    JMP COMCLS

SETSER:
    PUSH PSW
    LXI B,NMERR
    PUSH B
    JNC SETSER_1
    MOV A,M
    SUI $31
    CPI $09
    RNC
    INR A
    MOV D,A
    INX H

SETSER_1:
    MOV A,M
    SUI $36
    CPI $03
    RNC
    INR A
    ADD A
    ADD A
    ADD A
    MOV E,A
    INX H
    CALL MAKUPL
    CPI $49
    JNZ SETSER_2
    MOV A,E
    CPI $18
    RZ
    ADI $0C
    MOV E,A
    ANI $08
    ADD A
    ADD A
    ADD A
    ORI $3F
    JMP SETSER_4

SETSER_2:
    CPI $45
    MVI B,$02
    JZ SETSER_3
    SUI $4E
    MVI B,$04
    JZ SETSER_3
    DCR A
    RNZ
    MOV B,A

SETSER_3:
    MOV A,B
    ORA E
    MOV E,A
    MVI A,$FF

SETSER_4:
    STA RCVMSK
    INX H
    MOV A,M
    SUI $31
    CPI $02
    RNC
    ORA E
    MOV E,A
    INX H
    CALL MAKUPL
    CPI $44
    JZ SETSER_5
    CPI $45
    RNZ
    CALL XONON
    STC

SETSER_5:
    CNC XONOFF
    POP B
    POP PSW
    PUSH PSW
    PUSH D
    DCX H
    DCX H
    DCX H
    DCX H
    LXI D,SERSET
    MVI B,$05
    MOV A,M
    JC SETSER_6
    MVI A,$4D

SETSER_6:
    STAX D
    INX H
    INX D
    CALL MAKUPL
    DCR B
    JNZ SETSER_6
    XCHG
    POP H
    POP PSW
    PUSH D
    CALL INZCOM
    POP H
    RET

WNDDEV:
    .word WNDOPN                        ; the driver's routine 0
    .word WNDCLS                        ; the driver's routine 1
    .word FCERR                         ; the driver's routine 2
    .word WNDGET                        ; the driver's routine 3
    .word WNDBAK                        ; the driver's routine 4

WNDOPN:
    RST 7
    .byte $46                           ; the hook's offset in the table at $FADA

WNDCLS:
    RST 7
    .byte $48                           ; the hook's offset in the table at $FADA

WNDGET:
    RST 7
    .byte $4A                           ; the hook's offset in the table at $FADA

WNDBAK:
    RST 7
    .byte $4C                           ; the hook's offset in the table at $FADA

FN_EOF:
    RST 7
    .byte $26                           ; the hook's offset in the table at $FADA
    CALL FILFRM
    JZ CFERR
    CPI $01
    JNZ NMERR
    PUSH H
    CALL DEVGET
    MOV C,A
    SBB A
    CALL CONIA
    POP H
    INX H
    INX H
    INX H
    INX H
    MOV A,M
    LXI H,COMPBK
    CPI $FC
    JZ FN_EOF_1
    CPI $F9
    JZ FN_EOF_1
    CALL RAMPBK
    CPI $F8
    JZ FN_EOF_1
    LXI H,CASPBK

FN_EOF_1:
    MOV M,C
    RET

DEVGET:
    PUSH B
    PUSH H
    PUSH D
    MVI A,$06
    JMP L_5123

GETBAK:
    MOV A,M
    MVI M,$00
    ANA A
    RZ
    INX SP
    INX SP
    CPI $1A
    STC
    CMC
    JNZ L_4E8A
    MOV M,A
    STC
    JMP L_4E8A

STKINC:
    LXI B,$0001

STKADJ:
    LHLD SAVSTK

STKADJ_1:
    MOV A,M
    ANA A
    RZ
    XCHG
    LHLD STKTOP
    XCHG
    RST 3
    RNC
    MOV A,M
    CPI $81
    LXI D,$0007
    JNZ STKADJ_2
    INX H
    MOV E,M
    INX H
    MOV D,M
    XCHG
    DAD B
    XCHG
    MOV M,D
    DCX H
    MOV M,E
    LXI D,$0018

STKADJ_2:
    DAD D
    JMP STKADJ_1

FN_TIME:
    RST 2
    PUSH H
    CALL STRBUF
    CALL TIME
    JMP PUTNEW

TIME:
    CALL GETCLK
    LXI D,$F928
    CALL PUTDG2
    MVI M,$3A
    INX H
    CALL PUTDG2
    MVI M,$3A

TIME_1:
    INX H
    JMP PUTDG2

FN_DATE:
    RST 2
    PUSH H
    CALL STRBUF
    CALL DATE
    JMP PUTNEW

DATE:
    CALL GETCLK
    LXI D,$F92C
    LDAX D
    CPI $0A
    MVI B,$30
    JC DATE_1
    MVI B,$31
    SUI $0A

DATE_1:
    MOV M,B
    INX H
    CALL PUTDGA
    DCX D
    MVI M,$2F
    INX H
    CALL PUTDG2
    MVI M,$2F
    LXI D,$F92E
    JMP TIME_1

FN_DAY:
    RST 2
    PUSH H
    MVI A,$03
    CALL STRBUF_1
    CALL DAY
    JMP PUTNEW

DAY:
    CALL GETCLK
    LDA D_F92B
    MOV C,A
    ADD A
    ADD C
    MOV C,A
    MVI B,$00
    XCHG
    LXI H,DAYNAM
    DAD B
    MVI B,$03
    JMP L_2542

DAYNAM:
    .byte "SunMonTueWedThuF"
    .byte "riSat"

STRBUF:
    MVI A,$08

STRBUF_1:
    CALL STRINI
    LHLD DSCPTR
    RET

PUTDG2:
    CALL PUTDG1

PUTDG1:
    LDAX D

PUTDGA:
    ORI $30
    MOV M,A
    DCX D
    INX H
    RET

;; Reads the clock chip into the clock's buffer at $F923 (CLKRD), with the 4 ms tick masked (INTOFF).
;;
;; Keeps: HL
GETCLK:
    PUSH H
    LXI H,$F923
    DI
    CALL CLKRD
    EI
    POP H
    RET
