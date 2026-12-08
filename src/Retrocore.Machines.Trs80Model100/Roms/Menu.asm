;; MODEL 100 ROM: THE MAIN MENU, THE FUNCTION KEYS AND THE DIRECTORY SEARCH, ADDRSS AND SCHEDL
;;
;; Runs at $5797-$5DED. Model100.asm describes the ROM as a whole and how it is named.

MENU:
    LHLD MEMSIZ
    SHLD STKTOP
    CALL CLEARC
    CALL CLSCOM
    CALL L_6370
    CALL LNKFIL
    CALL EXTREV
    CALL CUROFF
    CALL ERAFNK
    CALL LOCK
    LDA SCRNUM
    STA MNUSCR
    MVI A,$FF
    STA D_FAC8
    INR A
    STA D_F650
    STA D_FAAD
    CALL SETSCR
    CALL PRGRST
    LXI H,MENU
    SHLD ERRVEC
    CALL CLRFLK
    CALL MNUTOP
    LXI H,$1C01
    CALL POSIT
    LXI H,CPYMSG
    CALL PRTTXT
    LXI H,MNUTBL
    SHLD MNUPTR
    MVI B,$36

MENU_1:
    MVI M,$FF
    INX H
    DCR B
    JNZ MENU_1
    MOV L,B
    LXI D,MNUTYP

MENU_2:
    LDAX D
    ORA A
    JZ MENU_3
    MOV C,A
    PUSH D
    CALL MNUFIL
    POP D
    INX D
    JMP MENU_2

MENU_3:
    MOV A,L
    DCR A
    STA MNULST
    CPI $17
    JZ MENU_5

MENU_4:
    CALL MNUPOS
    PUSH H
    LXI H,NOFMSG
    CALL PRTTXT
    POP H
    INR L
    MOV A,L
    CPI $18
    JNZ MENU_4

MENU_5:
    SUB A
    STA MNUNAM
    STA MNUCUR
    MOV L,A
    CALL MNUREV
    LXI H,$1808
    CALL POSIT
    CALL PRTFRE

MNUSEL:
    CALL PRGRST
    LXI H,MNUERR
    SHLD ERRVEC
    LXI H,$0108
    CALL POSIT
    LXI H,SELMSG
    CALL PRTTXT
    LXI H,$0908
    CALL POSIT
    SUB A
    STA MNUCNT
    LXI H,MNUNAM
    INR A

MNUSEL_1:
    CZ ST_BEEP

MNUSEL_2:
    CALL MNUKEY
    CALL GETKUP
    CPI Ascii::CR
    JZ MNUENT
    CPI $08
    JZ MNUSEL_3
    CPI $7F
    JZ MNUSEL_3
    CPI $15
    JZ MNUSEL
    CPI $20
    JC MNUARW
    MOV C,A
    LDA MNUCNT
    CZ MNUSPC
    CPI $09
    JZ MNUSEL_1
    CALL MNUCHR
    JMP MNUSEL_2

MNUSEL_3:
    CALL MNUBS
    JZ MNUSEL_1
    JMP MNUSEL_2

MNUSPC:
    ORA A
    RNZ
    POP PSW
    MVI A,$1C

MNUARW:
    PUSH PSW
    LDA MNUCUR
    MOV E,A
    POP PSW
    SUI $1C
    LXI B,MNUSEL_2
    PUSH B
    RM
    LXI B,MNUMOV
    PUSH B
    JZ MNURIT
    DCR A
    JZ MNULFT
    DCR A
    POP B
    JZ MNUUP
    MOV A,E
    ADI $04
    MOV D,A
    LDA MNULST
    CMP D
    RM
    MOV A,D

MNUMOV:
    STA MNUCUR
    PUSH H
    LHLD CSRY
    PUSH H
    MOV L,E
    PUSH D
    CALL MNUREV
    POP D
    MOV L,D
    CALL MNUREV
    POP H
    CALL POSIT
    POP H
    RET

MNUUP:
    MOV A,E
    SUI $04
    MOV D,A
    RM
    PUSH B
    RET

MNULFT:
    MOV A,E
    DCR A
    MOV D,A
    RP
    LDA MNULST
    MOV D,A
    RET

MNURIT:
    MOV A,E
    INR A
    MOV D,A
    LDA MNULST
    CMP D
    MOV A,D
    RP
    SUB A
    MOV D,A
    RET

MNUENT:
    LDA MNUCNT
    ORA A
    JZ MNUSLT
    MVI M,$00
    CALL DIRSRC
    JNZ MNURUN

MNUERR:
    CALL ST_BEEP
    JMP MNUSEL

MNUSLT:
    LDA MNUCUR
    LXI H,MNUTBL
    LXI D,$0002

MNUSLT_1:
    ORA A
    JZ MNUSLT_2
    DAD D
    DCR A
    JMP MNUSLT_1

MNUSLT_2:
    CALL GETWRD

MNURUN:
    PUSH H
    CALL CLS
    CALL UNLOCK
    LDA MNUSCR
    CALL SETSCR
    MVI A,$0C
    RST 4
    SUB A
    STA D_FAC8
    MOV L,A
    MOV H,L
    SHLD ERRVEC
    DCR A
    STA D_FAAD
    POP H
    MOV A,M
    CALL GTXTTB
    CPI $A0
    JZ RUNCO
    CPI $B0
    JZ JMPHL
    CPI $F0
    JZ D_F624
    CPI $C0
    JZ L_5F65
    SHLD TXTTAB
    DCX D
    DCX D
    XCHG
    SHLD PRGDIR
    CALL LINKER
    CALL FNKRST
    CALL SETSTK
    CALL RUNC
    JMP NEWSTT

JMPHL:
    PCHL

MNUFIL:
    MVI B,$1B
    LXI D,DIRTBL

MNUFIL_1:
    LDAX D
    INR A
    RZ
    DCR A
    CMP C
    JNZ MNUFIL_2
    PUSH B
    PUSH D
    PUSH H
    LHLD MNUPTR
    MOV M,E
    INX H
    MOV M,D
    INX H
    INX D
    INX D
    INX D
    SHLD MNUPTR
    POP H
    CALL MNUPOS
    PUSH H
    LXI H,MNUNAM
    PUSH H
    CALL FMTNAM
    POP H
    CALL PRTTXT
    POP H
    INR L
    POP D
    POP B

MNUFIL_2:
    PUSH H
    LXI H,$000B
    DAD D
    XCHG
    POP H
    DCR B
    JNZ MNUFIL_1
    RET

FMTNAM:
    MVI A,$06
    CALL COPYN
    MVI A,$20

FMTNAM_1:
    DCX H
    CMP M
    JZ FMTNAM_1
    INX H
    MVI M,$00
    LDAX D
    CPI $20
    RZ
    MVI M,$2E
    INX H
    CALL COPY2
    MVI M,$00
    RET

MNUPOS:
    PUSH D
    PUSH H
    MOV A,L
    RAR
    RAR
    ANI $3F
    MOV E,A
    INR E
    INR E
    MOV A,L
    ANI $03
    ADD A
    MOV D,A
    ADD A
    ADD A
    ADD D
    MOV D,A
    INR D
    INR D
    XCHG
    CALL POSIT
    POP H
    POP D
    RET

MNUREV:
    CALL HIDCSR
    CALL MNUPOS
    MVI B,$0A
    PUSH H
    LXI H,CSRX
    DCR M

MNUREV_1:
    PUSH B
    PUSH D
    LHLD CSRY
    CALL REVFLP
    XCHG
    CALL SETCEL
    DI
    CALL CSRINV
    EI
    POP D
    LXI H,CSRX
    INR M
    POP B
    DCR B
    JNZ MNUREV_1
    CALL HIDCSR
    POP H
    RET

MNUTOP:
    CALL CLS

MNUCLK:
    CALL HOME1
    LXI H,CLKTXT+3
    CALL DATE
    MVI M,$20
    INX H
    CALL DAY
    XCHG
    MVI M,$20
    INX H
    CALL TIME
    MVI M,$00
    LDA D_F92C
    LXI H,MONTHS-3
    LXI B,$0003

MNUCLK_1:
    DAD B
    DCR A
    JNZ MNUCLK_1
    LXI D,CLKTXT
    XCHG
    PUSH H
    MOV A,C
    CALL COPYN
    MOV D,H
    MOV E,L
    MVI M,$20
    INX D
    INX D
    INX D
    INX H
    CALL COPY2
    MVI M,$2C
    INX H
    MVI M,$31
    INX H
    MVI M,$39
    POP H

PRTTXT:
    MOV A,M
    ORA A
    RZ
    RST 4
    INX H
    JMP PRTTXT

COPY2:
    MVI A,$02

COPYN:
    PUSH PSW
    LDAX D
    MOV M,A
    INX D
    INX H
    POP PSW
    DCR A
    JNZ COPYN
    RET

CMPSTR:
    LDAX D
    CMP M
    RNZ
    ORA A
    RZ
    INX H
    INX D
    DCR C
    JNZ CMPSTR
    RET

CLRFLK:
    LXI H,NOFNK

STFNK:
    LXI D,FNKTXT
    MVI B,$08

STFNK_1:
    MVI C,$10

STFNK_2:
    MOV A,M
    INX H
    ORA A
    PUSH PSW
    ANI $7F
    STAX D
    POP PSW
    JM STFNK_3
    INX D
    DCR C
    JNZ STFNK_2

STFNK_3:
    SUB A

STFNK_4:
    INX D
    DCR C
    STAX D
    JNZ STFNK_4
    DCR B
    JNZ STFNK_1

FNKSB:
    LDA SYSLIN
    ORA A
    CNZ DSPFNK
    RET

FNDADR:
    LXI D,ADRNAM

CHKDC:
    MVI A,$08
    LXI H,MNUNAM
    CALL COPYN

DIRSRC:
    MVI B,$1B
    LXI D,DIRTBL

DIRSRC_1:
    LXI H,FMTBUF
    LDAX D
    INR A
    RZ
    ANI $80
    JZ DIRSRC_3
    PUSH D
    INX D
    INX D
    INX D
    PUSH H
    CALL FMTNAM
    POP H
    MVI C,$09
    LXI D,MNUNAM
    CALL CMPSTR
    JNZ DIRSRC_2
    POP H
    INR C
    RET

DIRSRC_2:
    POP D

DIRSRC_3:
    LXI H,$000B
    DAD D
    XCHG
    DCR B
    JNZ DIRSRC_1
    RET

GTXTTB:
    INX H

GETWRD:
    MOV E,M
    INX H
    MOV D,M
    XCHG
    RET

MONTHS:
    .byte "JanFebMarAprMayJ"
    .byte $75, $6E, $4A

.if MODEL = 100
    .byte $6C, $79
.else
    .byte $75, $6C
.endif

    .byte "AugSepOctNovDec"

CPYMSG:
    .byte "(C)Microsoft", $00

NOFMSG:
    .byte $2D, $2E, $2D, $00

MNUTYP:
    .byte $B0, $F0, $C0, $80, $A0, $00

SELMSG:
    .byte "Select: _       "
    .byte $20, $20, $00

BSMSG:
    .byte $20, $08, $08

UNDMSG:
    .byte $5F, $08

EMPTXT:
    .byte $00, $00

NOFNK:
    .byte $80, $80, $80, $80, $80, $80, $80, $80

BASKEY:
    .byte "Files", $8D, "Load ", $A2, "Save"
    .byte $20, $A2, $52, $75, $6E, $8D, "List", $8D, $80, $80, $4D, $65, $6E
    .byte $75, $8D

ADDRSS:
    LXI D,ADRNAM
    SUB A
    JMP ADRSTR

SCHEDL:
    LXI D,SCHNAM
    MVI A,$FF

ADRSTR:
    STA MNUCNT
    CALL PRGRST
    PUSH D
    CALL CHKDC
    CALL GTXTTB
    JNZ ADRRUN
    POP H
    SHLD MNUCUR

ADRNF:
    LXI H,ADRNF
    SHLD ERRVEC
    CALL CLS
    CALL ST_BEEP
    LHLD MNUCUR
    CALL PRTTXT
    LXI H,NFMSG
    CALL PRTTXT
    LXI H,$0003
    CALL L_5F24
    JMP MENU

ADRRUN:
    SHLD MNUPTR
    CALL CLS
    LXI H,ADRFNK
    CALL STDSPF
    LXI H,ADRERR
    SHLD ERRVEC

ADRPRM:
    CALL STKRST
    SUB A
    STA PRTFLG
    LXI H,ADRPMT
    LDA MNUCNT
    ORA A
    JZ ADRPRM_1
    LXI H,SCHPMT

ADRPRM_1:
    CALL PRTTXT
    CALL INLIN
    INX H
    MOV A,M
    ORA A
    JZ ADRPRM
    LXI D,ADRCMD
    CALL CMDSRC
    RNZ

ADRERR:
    SUB A
    STA PRTFLG
    CALL CRDONZ
    CALL ST_BEEP
    LXI H,ADRFNK
    CALL STFNK
    JMP ADRPRM

FIND:
    SUB A
    .byte $01                           ; LXI B,$FF3E: skips the next two bytes

LFND:
    MVI A,$FF
    CALL FNDSET

ADRFND:
    CALL STRSRC
    JNC ADRPRM
    PUSH H
    PUSH D
    CALL FMTSET

ADRFND_1:
    CALL L_67DF
    LDA MNUCUR
    STA PRTFLG
    CALL L_6A10
    SUB A
    STA PRTFLG
    LDA MNUCUR
    ORA A
    JNZ ADRFND_2
    CALL PAGCNT
    JZ ADRPRM

ADRFND_2:
    DCX D
    LDAX D
    INX D
    CPI $0A
    JZ ADRFND_3
    PUSH D
    INX D
    MOV A,E
    ORA D
    POP D
    JNZ ADRFND_1
    JMP ADRPRM

ADRFND_3:
    POP D
    CALL SKPLIN
    POP H
    JMP ADRFND

STRSRC:
    PUSH D

STRSRC_1:
    PUSH H
    PUSH D

STRSRC_2:
    LDAX D
    CALL MAKUPS
    MOV C,A
    CALL MAKUPL
    CMP C
    JNZ STRSRC_3
    INX D
    INX H
    JMP STRSRC_2

STRSRC_3:
    CPI $00
    MOV A,C
    POP B
    POP H
    JZ STRSRC_4
    CPI $1A
    JZ POPDRT
    CALL NEXTCH
    JNZ STRSRC_1
    POP PSW
    JMP STRSRC

STRSRC_4:
    POP D
    STC
    RET

SKPLIN:
    CALL NEXTCH
    JNZ SKPLIN
    RET

NEXTCH:
    LDAX D
    CPI Ascii::CR
    INX D
    RNZ
    LDAX D
    CPI $0A
    RNZ
    INX D
    RET

CALPMT:
    PUSH D
    LXI H,CALFNK
    CALL STFNK
    CALL GETMQ
    PUSH PSW
    LXI H,D_51A4

CALPMT_1:
    CALL STFNK
    CALL PAGSET
    POP PSW
    CPI $51

POPDRT:
    POP D
    RET

MORPMT:
    PUSH D
    LXI H,MORFNK
    CALL STFNK

MORPMT_1:
    CALL GETMQ
    CPI $43
    JZ MORPMT_1
    PUSH PSW
    LXI H,ADRFNK
    JMP CALPMT_1

GETMQ:
    CALL CHGET
    PUSH PSW
    SUB A
    STA FNKPTR+1
    POP PSW
    CALL MAKUPS
    CPI $51
    RZ
    CPI $20
    RZ
    CPI $4D
    RZ
    CPI $43
    RZ
    CPI Ascii::CR
    JNZ GETMQ
    ADI $36
    RET

ADRNAM:
    .byte "ADRS.DO", $00

NFMSG:
    .byte " not found", $00

ADRPMT:
    .byte "Adrs: ", $00

SCHPMT:
    .byte "Schd: ", $00

ADRCMD:
    .byte "FIND"
    .word FIND
    .byte "LFND"
    .word LFND
    .byte "MENU"
    .word MENU
    .byte $FF                           ; the end

SCHNAM:
    .byte "NOTE.DO", $00

ADRFNK:
    .byte "Find", $A0, $80, $80, $80, "Lfnd", $A0, $80, $80, $4D
    .byte $65, $6E, $75, $8D

MORFNK:
    .byte $80, $80, $4D, $6F, $72, $E5, $51, $75, $69, $F4, $80, $80, $80

CALFNK:
    .byte $80, "Call", $A0, $4D, $6F, $72, $E5, $51, $75, $69, $F4, $80, $80
    .byte $80, $80, $C3, $97, $57, $11, $10, $00, $19, $0D, $C9

SKPSPC:
    MOV A,M
    INX H
    CPI $20
    RZ
    DCX H
    RET

PRGRST:
    LXI H,EMPTXT
    SHLD D_F88A

DIRRST:
    LXI H,$FFFF
    SHLD CURLIN
    INX H
    SHLD D_FAC2

STKRST:
    POP B
    LHLD SAVSTK
    SPHL
    PUSH B
    RET

GETKUP:
    CALL CHGET
    JMP MAKUPS

HOME1:
    LXI H,$0101
    JMP POSIT

MNUKEY:
    PUSH H
    LHLD CSRY
    PUSH H
    CALL CHSNS
    PUSH PSW
    CZ MNUCLK
    POP PSW
    POP H
    PUSH PSW
    CALL POSIT
    POP PSW
    POP H
    JZ MNUKEY
    RET

MNUCHR:
    MOV M,C
    INX H
    PUSH H
    LXI H,MNUCNT
    INR M
    MOV A,C
    RST 4
    LXI H,UNDMSG
    CALL PRTTXT
    POP H
    RET

TYPCNT:
    LDA MNUCNT
    ORA A
    RET

MNUBS:
    CALL TYPCNT
    RZ
    DCR A
    STA MNUCNT
    DCX H
    PUSH H
    LXI H,BSMSG
    CALL PRTTXT
    POP H
    INR A
    RET

FNDSET:
    STA MNUCUR
    CALL SKPSPC
    XCHG
    LHLD MNUPTR
    XCHG

PAGSET:
    LDA SCRLIN
    DCR A
    DCR A
    STA MNULST
    RET

FMTSET:
    LXI H,LINLEN
    MVI A,$FF
    STA D_F921
    STA D_F920
    LDA MNUCUR
    ORA A
    JZ FMTSET_1
    MVI A,$01
    STA D_F920
    LXI H,D_F649

FMTSET_1:
    MOV A,M
    STA D_F922
    RET

PAGCNT:
    LXI H,MNULST
    DCR M
    CZ MORPMT
    CPI $51
    RET
