;; MODEL 100 ROM: THE CASSETTE'S LEADERS, SYNC, BYTES AND MOTOR
;;
;; Runs at $6F46-$7054. Model100.asm describes the ROM as a whole and how it is named.

SYNCW:
    LXI B,$0200

SYNCW_1:
    MVI A,$55
    PUSH B
    CALL CASBYT
    POP B
    DCX B
    MOV A,B
    ORA C
    JNZ SYNCW_1
    MVI A,$7F
    JMP CASBYT

DATAW:
    CALL CASZER

CASBYT:
    MVI B,$08

CASBYT_1:
    CALL CASBIT
    DCR B
    JNZ CASBYT_1
    JMP SHFBRK

CASBIT:
    RLC
    LXI D,$1F24
    JC CASZER_1

CASZER:
    LXI D,$4349

CASZER_1:
    DCR D
    JNZ CASZER_1
    MOV D,A
    MVI A,$D0
    SIM

CASZER_2:
    DCR E
    JNZ CASZER_2
    MVI A,$50
    SIM
    MOV A,D
    RET

SYNCR:
    MVI B,$80

SYNCR_1:
    CALL CASHLF
    RC
    MOV A,C
    CPI $08
    JC SYNCR
    CPI $40
    JNC SYNCR
    DCR B
    JNZ SYNCR_1

SYNCR_2:
    CALL SHFBRK
    RC
    LXI H,$0000
    MVI B,$40

SYNCR_3:
    CALL CASCYC
    RC
    MOV D,C
    CALL CASCYC
    RC
    MOV A,D
    SUB C
    JNC SYNCR_4
    CMA
    INR A

SYNCR_4:
    CPI $0B
    JC SYNCR_5
    INR H
    .byte $3E                           ; MVI A,$2C: skips the next byte

SYNCR_5:
    INR L
    DCR B
    JNZ SYNCR_3
    MVI A,$40
    CMP L
    JZ SYNCR_6
    SUB H
    JNZ SYNCR_2

SYNCR_6:
    STA CASPOL
    MVI D,$00

SYNCR_7:
    CALL CASHLF
    RC
    CALL CASSHF
    CPI $7F
    JNZ SYNCR_7
    RET

CASHLF:
    MVI C,$00
    LDA CASPOL
    ANA A
    JZ CASHLF_4

CASHLF_1:
    CALL SHFBRK
    RC
    RIM
    RLC
    JNC CASHLF_1

CASHLF_2:
    INR C

CASHLF_3:
    INR C
    JZ CASHLF_1
    RIM
    RLC
    JC CASHLF_3
    JMP CASHLF_7

CASHLF_4:
    CALL SHFBRK
    RC
    RIM
    RLC
    JC CASHLF_4

CASHLF_5:
    INR C

CASHLF_6:
    INR C
    JZ CASHLF_4
    RIM
    RLC
    JNC CASHLF_6

CASHLF_7:
    LDA SNDOFF
    ANA A
    CZ BUZZ
    XRA A
    RET

CASCYC:
    CALL CASHLF_5
    RC
    MVI C,$00
    CALL CASHLF_2
    RC
    JMP CASHLF_5

CASSHF:
    MOV A,C
    CPI $15
    MOV A,D
    RAL
    MOV D,A
    RET

DATAR:
    CALL CASHLF
    RC
    MOV A,C
    CPI $15
    JC DATAR
    MVI B,$08

DATAR_1:
    CALL CASHLF
    RC
    CALL CASSHF
    DCR B
    JNZ DATAR_1
    XRA A
    RET

CASMTR:
    LDA PORTE8
    ANI $F1
    INR E
    DCR E
    JZ CASMTR_1
    ORI $08

CASMTR_1:
    OUT $E8
    STA PORTE8
    RET
