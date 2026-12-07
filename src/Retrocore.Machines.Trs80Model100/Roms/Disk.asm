;; MODEL 100 ROM: OPEN, LOAD, MERGE, SAVE, CLOSE, THE DEVICES (DEVTAB, DEVDSP), THE FILE INPUT ROUTINES, LOF, LOC, LFILES AND DSKO$
;;
;; Runs at $4CCB-$5145. Model100.asm describes the ROM as a whole and how it is named.

ST_OPEN:
    LXI B,FINPRT
    PUSH B
    CALL NAMFIL
    JNZ ST_OPEN_1
    MVI D,$F8

ST_OPEN_1:
    RST 1
    .byte TK_FOR                        ; SYNCHR
    CPI $84
    MVI E,$01
    JZ ST_OPEN_3
    CPI $96
    JZ ST_OPEN_2
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte TK_END                        ; SYNCHR
    MVI E,$08
    JMP ST_OPEN_4

ST_OPEN_2:
    RST 2
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte 'U'                           ; SYNCHR
    RST 1
    .byte 'T'                           ; SYNCHR
    MVI E,$02
    .byte $3E                           ; MVI A,$D7: skips the next byte

ST_OPEN_3:
    RST 2

ST_OPEN_4:
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'S'                           ; SYNCHR
    PUSH D
    MOV A,M
    CPI $23
    CZ CHRGTR
    CALL GETBYT
    ORA A
    JZ BNERR
    RST 7
    .byte $18                           ; the hook's offset in the table at $FADA
    .byte $1E                           ; MVI E,$D5: skips the next byte

PRGFIL:
    PUSH D
    DCX H
    MOV E,A
    RST 2
    JNZ SNERR
    XTHL
    MOV A,E
    PUSH PSW
    PUSH H
    CALL FILIDX
    JNZ AOERR
    POP D
    MOV A,D
    CPI $09
    RST 7
    .byte $1C                           ; the hook's offset in the table at $FADA
    JC IEERR
    PUSH H
    LXI B,$0004
    DAD B
    MOV M,D
    MVI A,$00
    POP H
    JMP DEVCAL

CLSFIL:
    PUSH H
    ORA A
    JNZ CLSFIL_1
    LDA LODFLG
    ANI $01
    JNZ CLRBUF_1

CLSFIL_1:
    CALL FILIDX
    JZ CLSFIN_1
    SHLD PTRFIL
    PUSH H
    MVI A,$02
    JC DEVCAL
    RST 7
    .byte $14                           ; the hook's offset in the table at $FADA
    JMP IEERR

CLSFIN:
    CALL CLRBUF
    POP H

CLSFIN_1:
    PUSH H
    LXI D,$0007
    DAD D
    MOV M,A
    MOV H,A
    MOV L,A
    SHLD PTRFIL
    POP H
    ADD M
    MVI M,$00
    POP H
    RET

LRUN:
    STC
    .byte $11                           ; LXI D,$AFF6: skips the next two bytes

ST_LOAD:
    .byte $F6                           ; ORI $AF: skips the next byte

ST_MERGE:
    XRA A
    PUSH PSW
    DCX H
    RST 2
    CPI $4D
    JZ LOADM
    CALL NAMFIL
    JZ LODRAM
    MOV A,D
    CPI $F8
    JZ LODRAM
    CPI $FD
    JZ CASLOD
    RST 7
    .byte $1A                           ; the hook's offset in the table at $FADA

LODTXT:
    POP PSW
    PUSH PSW
    JZ LODFIL_1
    MOV A,M
    SUI $2C
    ORA A
    JNZ LODFIL_1
    RST 2
    RST 1
    .byte 'R'                           ; SYNCHR
    POP PSW
    STC

LODFIL:
    PUSH PSW

LODFIL_1:
    PUSH PSW
    XRA A
    MVI E,$01
    CALL PRGFIL

LODMAN:
    LHLD PTRFIL
    LXI B,$0007
    DAD B
    POP PSW
    SBB A
    ANI $80
    ORI $01
    STA LODFLG
    POP PSW
    PUSH PSW
    SBB A
    STA RUNFLG
    MOV A,M
    ORA A
    JM BINLOD
    POP PSW
    CNZ NEWPGM
    CALL CLSALL
    XRA A
    CALL FILCUR_1
    JMP MAIN

ST_SAVE:
    CPI $4D
    JZ SAVEM
    CALL CLEARC
    CALL NAMFIL
    JZ SAVRAM
    MOV A,D
    CPI $F8
    JZ SAVRAM
    CPI $FD
    JZ CASSAV
    RST 7
    .byte $16                           ; the hook's offset in the table at $FADA
    DCX H
    RST 2
    MVI E,$80
    STC
    JZ ST_SAVE_1
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    ORA A
    MVI E,$02

ST_SAVE_1:
    PUSH PSW
    MOV A,D
    CPI $09
    JC SAVLST
    MOV A,E
    ANI $80
    JZ SAVLST
    MVI E,$02
    POP PSW
    XRA A
    PUSH PSW

SAVLST:
    XRA A
    CALL PRGFIL
    POP PSW
    JC BINSAV
    DCX H
    RST 2
    JMP ST_LIST

BINSAV:
    RST 7
    .byte $22                           ; the hook's offset in the table at $FADA
    JMP NMERR

BINLOD:
    RST 7
    .byte $24                           ; the hook's offset in the table at $FADA
    JMP NMERR

CLSALL:
    LDA LODFLG
    ORA A
    RM
    XRA A

ST_CLOSE:
    LDA MAXFIL
    JNZ ST_CLOSE_2
    PUSH H

ST_CLOSE_1:
    PUSH PSW
    ORA A
    CALL CLSFIL
    POP PSW
    DCR A
    JP ST_CLOSE_1
    POP H
    RET

ST_CLOSE_2:
    MOV A,M
    CPI $23
    CZ CHRGTR
    CALL GETBYT
    PUSH H
    STC
    CALL CLSFIL
    POP H
    MOV A,M
    CPI $2C
    RNZ
    RST 2
    JMP ST_CLOSE_2

FILOUT:
    POP H
    POP PSW
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LHLD PTRFIL
    MVI A,$04
    CALL FILCAL
    RST 7
    .byte $20                           ; the hook's offset in the table at $FADA
    JMP NMERR

FILCAL:
    PUSH PSW
    PUSH D
    XCHG
    LXI H,$0004
    DAD D
    MOV A,M
    XCHG
    POP D
    CPI $09
    JC PSWRET
    POP PSW
    XTHL
    POP H
    JMP DEVCAL

INDSKC:
    PUSH B
    PUSH H
    PUSH D
    LHLD PTRFIL
    MVI A,$06
    CALL FILCAL
    RST 7
    .byte $0E                           ; the hook's offset in the table at $FADA
    JMP NMERR

INPRET:
    POP D
    POP H
    POP B
    RET

FN_INPUT:
    RST 2
    RST 1
    .byte '$'                           ; SYNCHR
    RST 1
    .byte '('                           ; SYNCHR
    PUSH H
    LHLD PTRFIL
    PUSH H
    LXI H,$0000
    SHLD PTRFIL
    POP H
    XTHL
    CALL GETBYT
    PUSH D
    MOV A,M
    CPI $2C
    JNZ FN_INPUT_2
    RST 2
    CALL FILCUR
    CPI $01
    JZ FN_INPUT_1
    CPI $04
    JNZ EFERR

FN_INPUT_1:
    POP H
    XRA A
    MOV A,M

FN_INPUT_2:
    PUSH PSW
    RST 1
    .byte ')'                           ; SYNCHR
    POP PSW
    XTHL
    PUSH PSW
    MOV A,L
    ORA A
    JZ FCERR
    PUSH H
    CALL STRINI
    XCHG
    POP B

FN_INPUT_3:
    POP PSW
    PUSH PSW
    JZ FN_INPUT_6
    CALL CHGET
    CPI $03
    JZ FN_INPUT_5

FN_INPUT_4:
    MOV M,A
    INX H
    DCR C
    JNZ FN_INPUT_3
    POP PSW
    POP B
    POP H
    RST 7
    .byte $10                           ; the hook's offset in the table at $FADA
    SHLD PTRFIL
    PUSH B
    JMP PUTNEW

FN_INPUT_5:
    POP PSW
    LHLD CURLIN
    SHLD ERRLIN
    POP H
    JMP READYR

FN_INPUT_6:
    CALL INDSKC
    JC EFERR
    JMP FN_INPUT_4

CLRBUF:
    CALL CURBUF
    PUSH H
    MVI B,$00
    CALL CLRMEM

CLRBUF_1:
    POP H
    RET

CLRMEM:
    XRA A

CLRMEM_1:
    MOV M,A
    INX H
    DCR B
    JNZ CLRMEM_1
    RET

CURBUF:
    LHLD PTRFIL
    LXI D,$0009
    DAD D
    RET

PSWRET:
    POP PSW
    RET

DIRDO:
    CALL ISFLIO
    JZ GONE
    XRA A
    CALL CLSFIL
    JMP DSERR

FILINP:
    MVI C,$01

FILGET:
    CPI $23
    RNZ
    PUSH B
    CALL GTBYTC
    RST 1
    .byte ','                           ; SYNCHR
    MOV A,E
    PUSH H
    CALL FILCUR_1
    MOV A,M
    POP H
    POP B
    CMP C
    JZ FILGET_1
    JMP BNERR

FILGET_1:
    MOV A,M
    RET

PRGFIN:
    LXI B,GTMPRT
    PUSH B
    XRA A
    JMP CLSFIL

FILIND:
    RST 5
    LXI B,DOASIG
    LXI D,$2C20
    JNZ INPDOR
    MOV E,D
    JMP INPDOR

DLINE:
    LXI B,FINPRT
    PUSH B
    CALL FILINP
    CALL PTRGET
    CALL CHKSTR
    PUSH D
    LXI B,LETCON
    XRA A
    MOV D,A
    MOV E,A

INPDOR:
    PUSH PSW
    PUSH B
    PUSH H

NOTNWT:
    CALL INDSKC
    JC EFERR
    CPI $20
    JNZ NTSPCI
    INR D
    DCR D
    JNZ NOTNWT

NTSPCI:
    CPI $22
    JNZ NOTQTE
    MOV A,E
    CPI $2C
    MVI A,$22
    JNZ NOTQTE
    MOV D,A
    MOV E,A
    CALL INDSKC
    JC QUITSI

NOTQTE:
    LXI H,BUF
    MVI B,$FF

LOPCRS:
    MOV C,A
    MOV A,D
    CPI $22
    MOV A,C
    JZ NOTQTL
    CPI Ascii::CR
    PUSH H
    JZ ICASLF
    POP H
    CPI $0A
    JNZ NOTQTL

LOPCRS_1:
    MOV C,A
    MOV A,E
    CPI $2C
    MOV A,C
    CNZ STRCHR
    CALL INDSKC
    JC QUITSI
    CPI $0A
    JZ LOPCRS_1
    CPI Ascii::CR
    JNZ NOTQTL
    MOV A,E
    CPI $20
    JZ LPCRGT
    CPI $2C
    MVI A,$0D
    JZ LPCRGT

NOTQTL:
    ORA A
    JZ LPCRGT
    CMP D
    JZ QUITSI
    CMP E
    JZ QUITSI
    CALL STRCHR

LPCRGT:
    CALL INDSKC
    JNC LOPCRS

QUITSI:
    PUSH H
    CPI $22
    JZ MORSPC
    CPI $20
    JNZ NOSKCR

MORSPC:
    CALL INDSKC
    JC NOSKCR
    CPI $20
    JZ MORSPC
    CPI $2C
    JZ NOSKCR
    CPI Ascii::CR
    JNZ BAKUPT

ICASLF:
    CALL INDSKC
    JC NOSKCR
    CPI $0A
    JZ NOSKCR

BAKUPT:
    LHLD PTRFIL
    MOV C,A
    MVI A,$08
    CALL FILCAL
    RST 7
    .byte $12                           ; the hook's offset in the table at $FADA
    JMP NMERR

NOSKCR:
    POP H

QUIT2B:
    MVI M,$00
    LXI H,BUFMIN
    MOV A,E
    SUI $20
    JZ NUMIMK
    MVI B,$00
    CALL STRLT3
    POP H
    RET

NUMIMK:
    RST 5
    PUSH PSW
    RST 2
    POP PSW
    PUSH PSW
    CC FIN
    POP PSW
    CNC FIN
    POP H
    RET

STRCHR:
    ORA A
    RZ
    MOV M,A
    INX H
    DCR B
    RNZ
    POP PSW
    JMP QUIT2B

NMERR:
    MVI E,ERR_NM
    .byte $01                           ; LXI B,$351E: skips the next two bytes

AOERR:
    MVI E,ERR_AO
    .byte $01                           ; LXI B,$381E: skips the next two bytes

DSERR:
    MVI E,ERR_DS
    .byte $01                           ; LXI B,$341E: skips the next two bytes

FFERR:
    MVI E,ERR_FF
    .byte $01                           ; LXI B,$3A1E: skips the next two bytes

CFERR:
    MVI E,ERR_CF
    .byte $01                           ; LXI B,$331E: skips the next two bytes

BNERR:
    MVI E,ERR_BN
    .byte $01                           ; LXI B,$321E: skips the next two bytes

IEERR:
    MVI E,ERR_IE
    .byte $01                           ; LXI B,$361E: skips the next two bytes

EFERR:
    MVI E,ERR_EF
    .byte $01                           ; LXI B,$391E: skips the next two bytes

FLERR:
    MVI E,ERR_FL
    JMP ERROR

FN_LOF:
    RST 7
    .byte $4E                           ; the hook's offset in the table at $FADA

FN_LOC:
    RST 7
    .byte $50                           ; the hook's offset in the table at $FADA

ST_LFILES:
    RST 7
    .byte $52                           ; the hook's offset in the table at $FADA

ST_DSKO:
    RST 7
    .byte $56                           ; the hook's offset in the table at $FADA

FN_DSKI:
    RST 7
    .byte $54                           ; the hook's offset in the table at $FADA

DEVNAM:
    RST 7
    .byte $28                           ; the hook's offset in the table at $FADA
    MOV A,M
    CPI $3A
    JC DEVNAM_3
    PUSH H
    MOV D,E
    CALL NAMCHR
    JZ DEVNAM_2

DEVNAM_1:
    CPI $3A
    JZ DEVNAM_4
    CALL NAMCHR
    JP DEVNAM_1

DEVNAM_2:
    MOV E,D
    POP H
    XRA A
    RST 7
    .byte $2A                           ; the hook's offset in the table at $FADA
    RET

DEVNAM_3:
    RST 7
    .byte $2E                           ; the hook's offset in the table at $FADA
    JMP NMERR

DEVNAM_4:
    MOV A,D
    SUB E
    DCR A
    CPI $02
    JNC DEVNAM_5
    RST 7
    .byte $2C                           ; the hook's offset in the table at $FADA
    JMP NMERR

DEVNAM_5:
    CPI $05
    JNC NMERR
    POP B
    PUSH D
    PUSH B
    MOV C,A
    MOV B,A
    LXI D,DEVTAB
    XTHL
    PUSH H

DEVNAM_6:
    CALL MAKUPL
    PUSH B
    MOV B,A
    LDAX D
    INX H
    INX D
    CMP B
    POP B
    JNZ DEVNAM_9
    DCR C
    JNZ DEVNAM_6

DEVNAM_7:
    LDAX D
    ORA A
    JM DEVNAM_8
    CPI $31
    JNZ DEVNAM_9
    INX D
    LDAX D
    JMP DEVNAM_9

DEVNAM_8:
    POP H
    POP H
    POP D
    ORA A
    RET

DEVNAM_9:
    ORA A
    JM DEVNAM_7

DEVNAM_10:
    LDAX D
    ORA A
    INX D
    JP DEVNAM_10
    MOV C,B
    POP H
    PUSH H
    LDAX D
    ORA A
    JNZ DEVNAM_6
    JMP NMERR

DEVTAB:
    .byte $4C, $43, $44, $FF, $43, $52, $54, $FE, $43, $41, $53, $FD, $43, $4F, $4D, $FC
    .byte "WAND", $FB, $4C, $50, $54, $FA, $4D, $44, $4D, $F9, $52, $41, $4D
    .byte $F8, $00

DEVDSP:
    .word LCDDEV                        ; LCD:
    .word CRTDEV                        ; CRT:
    .word CASDEV                        ; CAS:
    .word COMDEV                        ; COM:
    .word WNDDEV                        ; WAND:
    .word LPTDEV                        ; LPT:
    .word MDMDEV                        ; MDM:
    .word RAMDEV                        ; RAM:

DEVCAL:
    RST 7
    .byte $30                           ; the hook's offset in the table at $FADA
    PUSH H
    PUSH D
    PUSH PSW
    LXI D,$0004
    DAD D
    MVI A,$FF
    SUB M
    ADD A
    MOV E,A
    MVI D,$00
    LXI H,DEVDSP
    DAD D
    MOV E,M
    INX H
    MOV D,M
    POP PSW
    MOV L,A
    MVI H,$00
    DAD D
    MOV E,M
    INX H
    MOV D,M
    XCHG
    POP D
    XTHL
    RET
