;; MODEL 100 ROM: CHARACTER OUTPUT TO THE SCREEN, THE PRINTER AND FILES, INKEY$, FILE NAMES AND FILE NUMBERS
;;
;; Runs at $4B44-$4CCA. Model100.asm describes the ROM as a whole and how it is named.

LCD:
    PUSH PSW
    PUSH H
    CALL ISFLIO
    JNZ L_4E52
    POP H
    LDA PRTFLG
    ORA A
    JZ LCD_1
    POP PSW

PRTTAB:
    PUSH PSW
    CPI $09
    JNZ PRTTAB_2

PRTTAB_1:
    MVI A,$20
    CALL PRTTAB
    LDA LPTPOS
    ANI $07
    JNZ PRTTAB_1
    POP PSW
    RET

PRTTAB_2:
    SUI Ascii::CR
    JZ PRTTAB_3
    JC PRTTAB_4
    LDA LPTPOS
    INR A

PRTTAB_3:
    STA LPTPOS

PRTTAB_4:
    POP PSW

LPTOUT:
    CPI Ascii::LF
    JNZ LPTOUT_1
    PUSH B
    MOV B,A
    LDA LPTLST
    CPI Ascii::CR
    MOV A,B
    POP B

LPTOUT_1:
    STA LPTLST
    RZ
    CPI $1A
    RZ
    JMP PNOTAB

FINLPT:
    XRA A
    STA PRTFLG
    LDA LPTPOS
    ORA A
    RZ
    LDA LPTOK
    ORA A
    RZ

FINLPT_1:
    MVI A,Ascii::CR
    CALL LPTOUT
    XRA A
    STA LPTPOS
    RET

LCD_1:
    POP PSW
    PUSH PSW
    CALL DSP
    LDA CSRX
    DCR A
    STA TTYPOS
    POP PSW
    RET

CRDONZ:
    LDA CSRX
    DCR A
    RZ
    JMP CRDO

FININL:
    MVI M,$00
    CALL ISFLIO
    LXI H,BUFMIN
    JNZ CRDO_1

CRDO:
    MVI A,Ascii::CR
    RST 4
    MVI A,Ascii::LF
    RST 4

CRDO_1:
    CALL ISFLIO
    JZ CRDO_2
    XRA A
    RET

CRDO_2:
    LDA PRTFLG
    ORA A
    JZ CRDO_3
    XRA A
    STA LPTPOS
    RET

CRDO_3:
    XRA A
    STA TTYPOS
    RET

FN_INKEY:
    RST 2
    PUSH H
    CALL CHSNS
    JZ FN_INKEY_1
    CALL CHGET
    PUSH PSW
    CALL STRIN1
    POP PSW
    MOV E,A
    CALL SETSTR

FN_INKEY_1:
    LXI H,$03F5
    SHLD FACLO
    MVI A,$03
    STA VALTYP
    POP H
    RET

NAMSTR:
    PUSH H
    JMP NAMFIL_1

NAMFIL:
    CALL FRMEVL
    PUSH H
    CALL FRESTR
    MOV A,M
    ORA A
    JZ NAMFIL_4
    INX H
    MOV E,M
    INX H
    MOV H,M
    MOV L,E
    MOV E,A

NAMFIL_1:
    CALL L_5075
    PUSH PSW
    LXI B,FILNAM
    MVI D,$09
    INR E

NAMFIL_2:
    DCR E
    JZ NAMFIL_7
    CALL MAKUPL
    CPI $20
    JC NAMFIL_4
    CPI $7F
    JZ NAMFIL_4
    CPI $2E
    JZ NAMFIL_6
    STAX B
    INX B
    INX H
    DCR D
    JNZ NAMFIL_2

NAMFIL_3:
    POP PSW
    PUSH PSW
    MOV D,A
    LDA FILNAM
    INR A
    JZ NAMFIL_4
    POP PSW
    POP H
    RET

NAMFIL_4:
    JMP NMERR

NAMFIL_5:
    INX H
    JMP NAMFIL_2

NAMFIL_6:
    MOV A,D
    CPI $09
    JZ NAMFIL_4
    CPI $03
    JC NAMFIL_4
    JZ NAMFIL_5
    MVI A,$20
    STAX B
    INX B
    DCR D
    JMP NAMFIL_6

NAMFIL_7:
    MVI A,$20
    STAX B
    INX B
    DCR D
    JNZ NAMFIL_7
    JMP NAMFIL_3

NAMCHR:
    MOV A,M
    INX H
    DCR E
    RET

FILFRM:
    CALL CONINT

FILIDX:
    MOV L,A
    LDA MAXFIL
    CMP L
    JC BNERR
    MVI H,$00
    SHLD D_FAA2
    DAD H
    XCHG
    LHLD D_FC83
    DAD D
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    MOV A,M
    ORA A
    RZ
    PUSH H
    LXI D,$0004
    DAD D
    MOV A,M
    CPI $09
    JNC FILIDX_1
    RST 7
    .byte $1E                           ; the hook's offset in the table at $FADA
    JMP IEERR

FILIDX_1:
    POP H
    MOV A,M
    ORA A
    STC
    RET

FILPTR:
    DCX H
    RST 2
    CPI $23
    CZ CHRGTR
    CALL GETBYT
    XTHL
    PUSH H

FILPTR_1:
    CALL FILIDX
    JZ CFERR
    SHLD PTRFIL
    RST 7
    .byte $0C                           ; the hook's offset in the table at $FADA
    RET
