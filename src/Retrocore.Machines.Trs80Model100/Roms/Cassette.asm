;; MODEL 100 ROM: THE CASSETTE'S LEADERS, SYNC, BYTES AND MOTOR
;;
;; Runs at $6F46-$7054. Model100.asm describes the ROM as a whole and how it is named.

;; Writes a leader, 512 bytes of $55, and the sync byte, $7F (CASBYT).
;;
;; Out:   carry = set if SHIFT+BREAK is down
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

;; Writes the byte in A to the cassette: a start bit, a 0's cycle (CASZER), then its 8 bits (CASBYT).
;;
;; In:    A = the byte
;; Out:   carry = set if SHIFT+BREAK is down
DATAW:
    CALL CASZER

;; Writes the 8 bits of A, the highest first (CASBIT).
;;
;; In:    A = the byte
;; Out:   carry = set if SHIFT+BREAK is down (SHFBRK)
CASBYT:
    MVI B,$08

CASBYT_1:
    CALL CASBIT
    DCR B
    JNZ CASBYT_1
    JMP SHFBRK

;; Writes the top bit of A as one cycle on the SOD line, short for a 1 and long for a 0, rotating A left.
;;
;; In:    A = the bits
;; Out:   A = A rotated, D = A
;; Keeps: BC, HL
;; Entry: CASZER = writes a 0's cycle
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

;; Reads a leader and its sync byte: waits for 128 half cycles of the leader's length, works out the signal's polarity
;; from 64 pairs of cycles, repeated until all pairs match or all differ (CASPOL), then reads bits until the sync
;; byte, $7F.
;;
;; Out:   carry = set if SHIFT+BREAK stopped it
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

;; Times a half cycle of the cassette's signal (the SID line): high when CASPOL is nonzero, else low, from its start;
;; each clicks the beeper (BUZZ) unless SOUND is off (SNDOFF).
;;
;; Remarks: A half cycle of 256 counts or more wraps C, so C holds its length modulo 256; SHIFT+BREAK is checked at
;; each wrap.
;;
;; Out:   C = its length, A = 0, carry = set if SHIFT+BREAK stopped it
;; Entry: CASHLF_2 = times a high level from now, adding to C, CASHLF_5 = times a low level from now, adding to C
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

;; Times a whole cycle: lets the low level end, then times the next high and low levels together.
;;
;; Out:   C = the cycle's length, carry = set if SHIFT+BREAK stopped it
CASCYC:
    CALL CASHLF_5
    RC
    MVI C,$00
    CALL CASHLF_2
    RC
    JMP CASHLF_5

;; Shifts a bit into D: 1 for a short half cycle (C below $15), 0 for a long one.
;;
;; In:    C = the half cycle's length, D = the bits so far
;; Out:   D = the bits, A = D
;; Keeps: BC, E, HL
CASSHF:
    MOV A,C
    CPI $15
    MOV A,D
    RAL
    MOV D,A
    RET

;; Reads a byte from the cassette: waits for a long half cycle, the start bit, then shifts in 8 bits (CASSHF).
;;
;; Out:   D = the byte, carry = set if SHIFT+BREAK stopped it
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

;; Turns the cassette's motor on, for E nonzero, or off, by port $E8's bit 3, clearing bits 1 and 2, and keeps the
;; port's value in PORTE8.
;;
;; In:    E = nonzero for on
;; Out:   A = the port's value
;; Keeps: BC, HL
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
