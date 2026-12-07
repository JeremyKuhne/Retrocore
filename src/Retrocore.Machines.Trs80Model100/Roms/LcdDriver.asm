;; MODEL 100 ROM: PLOT, UNPLOT, THE LCD'S DRIVERS, THE BUZZER AND THE ROUTINES FOR THE DEVICE ON PORTS $80-$83
;;
;; Runs at $744C-$770A. Model100.asm describes the ROM as a whole and how it is named.

PLOT:
    .byte $F6                           ; ORI $AF: skips the next byte

UNPLOT:
    XRA A
    PUSH PSW
    CALL INTOFF
    PUSH D
    MVI C,$FE
    MOV A,D

UNPLOT_1:
    INR C
    INR C
    MOV D,A
    SUI $32
    JNC UNPLOT_1
    MVI B,$00
    LXI H,PLTTOP
    MOV A,E
    RAL
    RAL
    RAL
    JNC UNPLOT_2
    LXI H,PLTBOT

UNPLOT_2:
    DAD B
    MOV B,A
    CALL LCDSEL
    MOV A,B
    ANI $C0
    ORA D
    MOV B,A
    MVI E,$01
    LXI H,CELBUF
    CALL LCDRD
    POP D
    MOV D,B
    MOV A,E
    ANI $07
    ADD A
    MOV C,A
    MVI B,$00
    LXI H,PLTTOP
    DAD B
    POP PSW
    MOV A,M
    LXI H,CELBUF
    JNZ UNPLOT_3
    CMA
    ANA M
    .byte $06                           ; MVI B,$B6: skips the next byte

UNPLOT_3:
    ORA M
    MOV M,A
    MOV B,D
    MVI E,$01
    CALL LCDWR
    JMP INTON

LCDCEL:
    PUSH H
    MVI E,$06
    LDA CELROW
    CPI $08
    JZ LCDCEL_1
    CPI $10
    JZ LCDCEL_2
    CPI $21
    JNZ LCDCEL_3

LCDCEL_1:
    DCR E
    DCR E

LCDCEL_2:
    DCR E
    DCR E

LCDCEL_3:
    MOV C,A
    ADD C
    ADD C
    MOV C,A
    MVI B,$00
    LDA CELCOL
    RAR
    RAR
    RAR
    LXI H,CELBOT
    JC LCDCEL_4
    LXI H,CELTOP

LCDCEL_4:
    DAD B
    MOV B,A
    CALL LCDSEL
    SHLD CELPTR
    MOV A,B
    ORA M
    MOV B,A
    POP H
    DCR D
    CALL LCDXFR
    INR D
    MVI A,$06
    SUB E
    RZ
    MOV E,A
    PUSH H
    LHLD CELPTR
    INX H
    CALL LCDSEL
    POP H
    MOV A,B
    ANI $C0
    MOV B,A
    DCR D
    .byte $DA                           ; JC $AFF6: skips the next two bytes, unless it jumps

LCDRD:
    .byte $F6                           ; ORI $AF: skips the next byte

LCDWR:
    XRA A

LCDXFR:
    PUSH D
    PUSH PSW
    MOV A,B
    CALL LCDWT
    OUT $FE
    JZ LCDXFR_1
    CALL LCDWT
    IN $FF

LCDXFR_1:
    POP PSW
    JNZ LCDXFR_3

LCDXFR_2:
    IN $FE
    RAL
    JC LCDXFR_2
    MOV A,M
    OUT $FF
    INX H
    DCR E
    JNZ LCDXFR_2
    POP D
    RET

LCDXFR_3:
    IN $FE
    RAL
    JC LCDXFR_3
    IN $FF
    MOV M,A
    INX H
    DCR E
    JNZ LCDXFR_3
    POP D
    RET

LCDSTP:
    CALL LCDALL
    MVI A,$3E
    OUT $FE
    RET

LCDALL:
    MVI C,$03
    CALL DELAY
    LXI H,DRVALL

LCDSEL:
    MOV A,M
    OUT $B9
    INX H
    IN $BA
    ANI $FC
    ORA M
    OUT $BA
    INX H
    RET

LCDWT:
    PUSH PSW

LCDWT_1:
    IN $FE
    RAL
    JC LCDWT_1
    POP PSW
    RET

CELTOP:
    .byte $01, $00, $00, $01, $00, $06, $01, $00, $0C, $01, $00, $12, $01, $00, $18, $01
    .byte $00, $1E, $01, $00, $24, $01, $00, $2A, $01, $00, $30, $02, $00, $04, $02, $00
    .byte $0A, $02, $00, $10, $02, $00, $16, $02, $00, $1C, $02, $00, $22, $02, $00, $28
    .byte $02, $00, $2E, $04, $00, $02, $04, $00, $08, $04, $00, $0E, $04, $00, $14, $04
    .byte $00, $1A, $04, $00, $20, $04, $00, $26, $04, $00, $2C, $08, $00, $00, $08, $00
    .byte $06, $08, $00, $0C, $08, $00, $12, $08, $00, $18, $08, $00, $1E, $08, $00, $24
    .byte $08, $00, $2A, $08, $00, $30, $10, $00, $04, $10, $00, $0A, $10, $00, $10, $10
    .byte $00, $16, $10, $00, $1C, $10, $00, $22

CELBOT:
    .byte $20, $00, $00, $20, $00, $06, $20, $00, $0C, $20, $00, $12, $20, $00, $18, $20
    .byte $00, $1E, $20, $00, $24, $20, $00, $2A, $20, $00, $30, $40, $00, $04, $40, $00
    .byte $0A, $40, $00, $10, $40, $00, $16, $40, $00, $1C, $40, $00, $22, $40, $00, $28
    .byte $40, $00, $2E, $80, $00, $02, $80, $00, $08, $80, $00, $0E, $80, $00, $14, $80
    .byte $00, $1A, $80, $00, $20, $80, $00, $26, $80, $00, $2C, $00, $01, $00, $00, $01
    .byte $06, $00, $01, $0C, $00, $01, $12, $00, $01, $18, $00, $01, $1E, $00, $01, $24
    .byte $00, $01, $2A, $00, $01, $30, $00, $02, $04, $00, $02, $0A, $00, $02, $10, $00
    .byte $02, $16, $00, $02, $1C, $00, $02, $22

DRVALL:
    .byte $FF, $03

PLTTOP:
    .byte $01, $00, $02, $00, $04, $00, $08, $00, $10, $00

PLTBOT:
    .byte $20, $00, $40, $00, $80, $00, $00, $01, $00, $02

DELAY:
    DCR C
    JNZ DELAY
    RET

INTOFF:
    DI
    MVI A,$1D
    SIM
    EI
    RET

BELL:
    CALL INTOFF
    MVI B,$00

BELL_1:
    CALL BUZZ
    MVI C,$50
    CALL DELAY
    DCR B
    JNZ BELL_1
    JMP INTON

BUZZ:
    IN $BA
    XRI $20
    OUT $BA
    RET

IOCTST:
    LDA IOCFLG
    INR A
    RET

IOCPOL:
    LXI H,IOCFLG
    IN $82
    ANI $07
    JZ IOCPOL_1
    MVI M,$00
    RET

IOCPOL_1:
    ORA M
    RNZ
    MVI M,$FF

IOCRST:
    MVI A,$C1
    OUT $83
    IN $80
    MVI A,$04
    OUT $81
    OUT $80
    RET

IOCSTA:
    CALL IOCTST
    STC
    RNZ
    MVI A,$03
    STA IOCCMD
    XRA A
    CALL IOCOUT
    CALL IOCIN
    RLC
    RLC
    ANI $03
    RET

IOCBOT:
    MVI A,$03
    STA IOCCMD
    LXI H,D_770B
    MVI B,$05

IOCBOT_1:
    MOV A,M
    CALL IOCOUT
    INX H
    DCR B
    JNZ IOCBOT_1
    CALL IOCIN
    ORA A
    STC
    RNZ
    LXI H,$E000

IOCBOT_2:
    CALL IOCIN
    MOV M,A
    INX H
    DCR B
    JNZ IOCBOT_2
    JMP D_E000

IOCOUT:
    PUSH PSW

IOCOUT_1:
    CALL SHFBRK
    JC IOCOUT_2
    IN $82
    RLC
    JNC IOCOUT_1
    LDA IOCCMD
    OUT $81
    POP PSW
    OUT $80
    RET

IOCOUT_2:
    POP PSW

IOCOUT_3:
    POP PSW
    CALL IOCRST
    STC
    RET

IOCIN:
    CALL SHFBRK
    JC IOCOUT_3
    IN $82
    ANI $20
    JZ IOCIN
    IN $80
    RET
