;; MODEL 100 ROM: RAM FILES: MAKING A TEXT FILE, CSAVE AND CLOAD
;;
;; Runs at $220F-$270B. Model100.asm describes the ROM as a whole and how it is named.

MAKTXT:
    CALL LNKFIL
    CALL FNDDO
    XCHG
    STC
    RNZ
    CALL FREDIR
    PUSH H
    LHLD DOSTRT
    PUSH H
    MVI A,$1A
    CALL INSCHR
    JC OMERR
    POP D
    POP H
    PUSH H
    PUSH D
    MVI A,$C0
    DCX D
    CALL DIRSET
    CALL LNKFIL
    POP H
    POP D
    ANA A
    RET

DIRSET:
    PUSH D
    MOV M,A
    INX H
    MOV M,E
    INX H
    MOV M,D
    INX H
    .byte $3E                           ; MVI A,$D5: skips the next byte

DIRNAM:
    PUSH D
    LXI D,FILNAM
    MVI B,$08
    CALL MOVE1
    POP D
    RET

SWPNAM:
    PUSH H
    MVI B,$09
    LXI D,FILNAM
    LXI H,FILNAM+9

SWPNAM_1:
    MOV C,M
    LDAX D
    MOV M,A
    MOV A,C
    STAX D
    INX D
    INX H
    DCR B
    JNZ SWPNAM_1
    POP H
    RET

PSTCLR:
    CALL LNKFIL
    LXI H,$FFFF
    SHLD PSTPTR
    MOV B,H
    MOV C,L
    LHLD D_F9A5
    PUSH H
    MVI A,$1A

PSTCLR_1:
    CMP M
    INX B
    INX H
    JNZ PSTCLR_1
    POP H
    CALL MASDEL
    JMP LNKFIL

ST_CSAVE:
    CPI $4D
    JZ CSAVEM
    CALL CASNAM_3

CASSAV:
    DCX H
    RST 2
    JZ CASSAV_1
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    MVI E,$02
    ANA A
    PUSH PSW
    JMP SAVLST

CASSAV_1:
    CALL LINKER
    XCHG
    LHLD TXTTAB
    MOV A,E
    SUB L
    MOV L,A
    MOV A,D
    SBB H
    MOV H,A
    DCX H
    MOV A,H
    ORA L
    JZ STPRDY
    SHLD COLEN
    PUSH H
    CALL CASHBA
    CALL CASWMK
    POP D
    LHLD TXTTAB

CASWRB:
    MVI C,$00

CASWRB_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASWRB_1
    CALL CASEND
    JMP STPRDY

SAVEM:
    RST 2
    CALL FILARG
    MOV A,D
    CPI $FD
    JZ CSAVEM_1
    CPI $F8
    JZ SAVCO
    RST 7
    .byte $5C                           ; the hook's offset in the table at $FADA

CSAVEM:
    RST 2
    CALL CASNAM_3

CSAVEM_1:
    CALL MEMARG
    CALL CASHCO
    CALL CASWMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    JMP CASWRB

SAVCO:
    CALL MEMARG
    CALL LNKFIL
    CALL FNDCO
    CNZ KILCO
    CALL FREDIR
    PUSH H
    LHLD COSTRT
    PUSH H
    LHLD COLEN
    MOV A,H
    ORA L
    JZ OMERR
    PUSH H
    LXI B,$0006
    DAD B
    MOV B,H
    MOV C,L
    LHLD VARTAB
    SHLD TEMP
    CNC MAKHOL
    JC OMERR
    XCHG
    LXI H,COTOP
    CALL CPYHDR
    LHLD COTOP
    POP B
    CALL MOVMEM
    POP H
    SHLD COSTRT
    POP H
    MVI A,$A0
    XCHG
    LHLD TEMP
    XCHG
    CALL DIRSET
    CALL LNKFIL
    JMP READY

MEMARG:
    CALL SYNQNT
    PUSH D
    CALL SYNQNT
    PUSH D
    DCX H
    RST 2
    LXI D,$0000
    CNZ SYNQNT
    DCX H
    RST 2
    JNZ SNERR
    XCHG
    SHLD COEXE
    POP D
    POP H
    SHLD COTOP
    MOV A,E
    SUB L
    MOV L,A
    MOV A,D
    SBB H
    MOV H,A
    JC FCERR
    INX H
    SHLD COLEN
    RET

SYNQNT:
    RST 1
    .byte ','                           ; SYNCHR
    JMP FRMQNT

ST_CLOAD:
    CPI $4D
    JZ CLOADM
    CPI $A3
    JZ CLDVFY
    CALL CASNAM
    ORI $FF
    PUSH PSW

CASLOD:
    POP PSW
    PUSH PSW
    JNZ CASLOD_1
    DCX H
    RST 2
    JNZ FCERR

CASLOD_1:
    DCX H
    RST 2
    MVI A,$00
    STC
    CMC
    JZ CASLOD_2
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'R'                           ; SYNCHR
    JNZ SNERR
    POP PSW
    STC
    PUSH PSW
    MVI A,$80

CASLOD_2:
    PUSH PSW
    STA LODFLG

CASLOD_3:
    CALL CASHDR
    CPI $D3
    JZ CASLOD_5
    CPI $9C
    JZ CLDTXT

CASLOD_4:
    CALL PRTSKP
    JMP CASLOD_3

CASLOD_5:
    POP B
    POP PSW
    PUSH PSW
    PUSH B
    JZ CASLOD_4
    POP PSW
    POP PSW
    SBB A
    STA RUNFLG
    CALL PRTFND
    CALL NEWPGM
    LHLD COLEN
    PUSH H
    MOV B,H
    MOV C,L
    LHLD TXTTAB
    PUSH H
    CALL MAKHOL
    JC OMERR
    LXI H,CLDERR
    SHLD ERRVEC
    LHLD DOSTRT
    DAD B
    SHLD DOSTRT
    CALL CASRMK
    POP H
    POP D
    CALL CASRDB
    JNZ CLDERR
    MOV L,A
    MOV H,A
    SHLD ERRVEC
    CALL CTOFF
    CALL CRDONZ
    CALL LINKER
    CALL RUNC
    LDA RUNFLG
    ANA A
    JNZ NEWSTT
    JMP READY

CASRDB:
    MVI C,$00

CASRDB_1:
    CALL CASIN
    MOV M,A
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASRDB_1
    CALL CASIN
    MOV A,C
    ANA A
    RET

CLDERR:
    CALL NEWPGM
    LXI H,$0000
    SHLD ERRVEC
    JMP CTOERR

CLDTXT:
    CALL PRTFND
    CALL CRDONZ
    LHLD FILTAB
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    SHLD PTRFIL
    MVI M,$01
    INX H
    INX H
    INX H
    INX H
    MVI M,$FD
    INX H
    INX H
    XRA A
    MOV M,A
    INX H
    MOV M,A
    STA CASPBK
    JMP LODMAN

CLDVFY:
    CALL CASNAM_1
    PUSH H
    CALL CASFBA
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD TXTTAB
    CALL CASCMP
    JNZ CLDVFY_2
    MOV A,M
    INX H
    ORA M
    JNZ CLDVFY_2

CLDVFY_1:
    CALL CTOFF
    POP H
    RET

CLDVFY_2:
    LXI H,VFYMSG
    CALL L_5791
    JMP CLDVFY_1

VFYMSG:
    .byte "Verify failed", Ascii::CR, Ascii::LF, $00

LOADM:
    RST 2
    POP PSW
    PUSH PSW
    JZ FCERR
    CALL FILARG
    MOV A,D
    CPI $FD
    JZ CLOADM_1
    CPI $F8
    JZ LODCO
    RST 7
    .byte $5E                           ; the hook's offset in the table at $FADA

CLOADM:
    RST 2
    CPI $A3
    JZ CLDVFM
    CALL CASNAM
    ORI $FF
    PUSH PSW

CLOADM_1:
    DCX H
    RST 2
    JNZ SNERR
    PUSH H
    CALL CASFCO
    LHLD COEXE
    MOV A,H
    ORA L
    JNZ CLOADM_2
    POP H
    POP PSW
    PUSH PSW
    PUSH H
    JC FCERR

CLOADM_2:
    CALL COCHK
    JC OMERR
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    CALL CASRDB
    JNZ CTOERR
    CALL CTOFF
    JMP LODCO_2

LODCO:
    PUSH H
    CALL LNKFIL
    CALL FNDCO
    JZ FFERR
    XCHG
    CALL GETHDR
    PUSH H
    LHLD COEXE
    MOV A,H
    ORA L
    JNZ LODCO_1
    POP D
    POP H
    POP PSW
    PUSH PSW
    PUSH H
    PUSH D
    JC FCERR

LODCO_1:
    CALL COCHK
    JC OMERR
    LHLD COLEN
    MOV B,H
    MOV C,L
    LHLD COTOP
    XCHG
    POP H
    CALL MOVMEM

LODCO_2:
    POP H
    POP PSW
    JNC CLEARC
    CALL CLEARC
    LHLD COEXE
    SHLD EXEJMP+1
    CALL EXEJMP
    LHLD TEMP
    JMP NEWSTT

COCHK:
    CALL PRTADR

HIMCHK:
    LHLD HIMEM
    XCHG
    LHLD COTOP
    RST 3
    RET

GETHDR:
    LXI D,COTOP

CPYHDR:
    MVI B,$06

CPYMEM:
    MOV A,M
    STAX D
    INX H
    INX D
    DCR B
    JNZ CPYMEM
    RET

RUNCO:
    CALL GETHDR
    PUSH H
    CALL HIMCHK
    JC RUNCO_1
    XCHG
    LHLD COLEN
    MOV B,H
    MOV C,L
    POP H
    CALL MOVMEM
    LHLD COEXE
    MOV A,H
    ORA L
    SHLD EXEJMP+1
    CNZ EXEJMP
    JMP MENU

RUNCO_1:
    CALL ST_BEEP
    JMP MENU

CLDVFM:
    RST 2
    CALL CASNAM
    PUSH H
    CALL CASFCO
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    CALL CASCMP
    JNZ CLDVFY_2
    CALL CTOFF
    POP H
    RET

CASCMP:
    MVI C,$00

CASCMP_1:
    CALL CASIN
    CMP M
    RNZ
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASCMP_1
    CALL CASIN
    MOV A,C
    ANA A
    RET

PRTADR:
    LHLD CURLIN
    INX H
    MOV A,H
    ORA L
    RNZ
    LHLD COTOP
    PUSH H
    XCHG
    LXI H,TOPMSG
    CALL PRTADR_1
    LHLD COLEN
    DCX H
    POP D
    DAD D
    XCHG
    LXI H,ENDMSG
    CALL PRTADR_1
    LHLD COEXE
    MOV A,H
    ORA L
    RZ
    XCHG
    LXI H,EXEMSG

PRTADR_1:
    PUSH D
    CALL L_5791
    POP H
    JMP LINPRT

TOPMSG:
    .byte "Top: ", $00

ENDMSG:
    .byte "End: ", $00

EXEMSG:
    .byte "Exe: ", $00

CASNAM:
    DCX H

CASNAM_1:
    RST 2
    JNZ CASNAM_3
    MVI B,$06
    LXI D,FILNAM
    MVI A,$20

CASNAM_2:
    STAX D
    INX D
    DCR B
    JNZ CASNAM_2
    JMP CASNAM_4

CASNAM_3:
    CALL NAMFIL
    JNZ CASNAM_5

CASNAM_4:
    MVI D,$FD

CASNAM_5:
    MOV A,D
    CPI $FD
    JNZ FCERR
    RET

CASHBA:
    MVI A,$D3
    .byte $01                           ; LXI B,$9C3E: skips the next two bytes

CASHDO:
    MVI A,$9C
    .byte $01                           ; LXI B,$D03E: skips the next two bytes

CASHCO:
    MVI A,$D0
    PUSH PSW
    CALL CASWRL
    POP PSW
    CALL CSOUT
    MVI C,$00
    LXI H,FILNAM
    LXI D,$0602

CASHCO_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCR D
    JNZ CASHCO_1
    LXI H,COTOP
    MVI D,$0A
    DCR E
    JNZ CASHCO_1

CASEND:
    MOV A,C
    CMA
    INR A
    CALL CSOUT
    MVI B,$14

CASEND_1:
    XRA A
    CALL CSOUT
    DCR B
    JNZ CASEND_1
    JMP CTOFF

CASWMK:
    CALL CASWRL
    MVI A,$8D
    JMP CSOUT

CASFBA:
    MVI B,$D3
    .byte $11                           ; LXI D,$9C06: skips the next two bytes

CASFDO:
    MVI B,$9C
    .byte $11                           ; LXI D,$D006: skips the next two bytes

CASFCO:
    MVI B,$D0

CASFCO_1:
    PUSH B
    CALL CASHDR
    POP B
    CMP B
    JZ PRTFND

.if MODEL = 100
    CALL PRTSKP
.else
    CALL PRTSK2
.endif

    JMP CASFCO_1

CASHDR:
    CALL CASRDL
    CALL CASIN
    CPI $D3
    JZ CASHDR_1
    CPI $9C
    JZ CASHDR_1
    CPI $D0
    JNZ CASHDR

CASHDR_1:
    PUSH PSW
    LXI H,FILNAM+9
    LXI D,$0602
    MVI C,$00

CASHDR_2:
    CALL CASIN
    MOV M,A
    INX H
    DCR D
    JNZ CASHDR_2
    LXI H,COTOP
    MVI D,$0A
    DCR E
    JNZ CASHDR_2
    CALL CASIN
    MOV A,C
    ANA A
    JNZ CASHDR_8
    CALL CTOFF
    LXI H,FILNAM
    MVI B,$06
    MVI A,$20

CASHDR_3:
    CMP M
    JNZ CASHDR_4
    INX H
    DCR B
    JNZ CASHDR_3
    JMP CASHDR_6

CASHDR_4:
    LXI D,FILNAM
    LXI H,FILNAM+9
    MVI B,$06

CASHDR_5:
    LDAX D
    CMP M
    JNZ CASHDR_7
    INX D
    INX H
    DCR B
    JNZ CASHDR_5

CASHDR_6:
    POP PSW
    RET

CASHDR_7:
    CALL PRTSKP

CASHDR_8:
    POP PSW
    JMP CASHDR

CASRMK:
    CALL CASRDL
    CALL CASIN
    CPI $8D
    JNZ CTOERR
    RET

PRTSKP:
    LXI D,SKPMSG
    JMP PRTFNM

PRTFND:
    LXI D,FNDMSG

PRTFNM:
    LHLD CURLIN
    INX H
    MOV A,H
    ORA L
    RNZ
    XCHG
    CALL L_5791
    XRA A
    STA FILNAM+9+6                      ; a zero after the 6-character name
    LXI H,FILNAM+9
    CALL STROUT
    JMP ERAEOL

FNDMSG:
    .byte "Found:", $00

SKPMSG:
    .byte "Skip :", $00
