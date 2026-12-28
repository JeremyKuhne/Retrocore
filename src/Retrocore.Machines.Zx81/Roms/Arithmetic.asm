; retrocore: style=strict

;; Arithmetic: adds, subtracts, multiplies and divides numbers.
;;
;; The calculator's routines get the first number at HL and the second at DE, or a function's number at HL and the byte
;; after it at DE. They leave the result at HL, and the byte after it at DE.
;;
;; While it works, a number's four bytes are in DE' DE or in HL' HL and others, highest first.

;; Makes a number a two's complement of five bytes, with its sign in the exponent's place.
;; In: HL = the number
;; Out: A = its exponent; HL = the same
;; Also: PREP_ADD (ZX81ROM)
.proc PrepareToAdd
    LD A,[HL]
    LD [HL],0
    AND A
    RET Z                               ; it is 0
    INC HL
    BIT 7,[HL]
    SET 7,[HL]
    DEC HL
    RET Z                               ; it is positive
    PUSH BC
    LD BC,NUMBER_SIZE
    ADD HL,BC
    LD B,C
    LD C,A
    SCF
    ;; Also: NEG_BYTE (ZX81ROM)
    NextByte:
    DEC HL
    LD A,[HL]
    CPL
    ADC A,0
    LD [HL],A
    DJNZ NextByte
    LD A,C
    POP BC
    RET
.endproc

;; Gets two numbers from memory. Of each, byte 1 is its exponent's byte and bytes 2 to 5 its mantissa.
;; In: HL = the first; DE = the second; A = what goes into the first one's byte 2, a sign for later
;; Out: H', B', C', C, B = the first one's bytes 1 to 5; L', D', E', D, E = the second one's
;; Keeps: A, HL
;; Also: FETCH_TWO (ZX81ROM)
.proc FetchTwo
    PUSH HL
    PUSH AF
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD [HL],A
    INC HL
    LD A,C
    LD C,[HL]
    PUSH BC
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    LD D,A
    LD E,[HL]
    PUSH DE
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    PUSH DE
    EXX
    POP DE
    POP HL
    POP BC
    EXX
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    POP AF
    POP HL
    RET
.endproc

;; Shifts a number right, and rounds it.
;; In: A = the bits; L' = the byte that comes in; DE'/DE = the number
;; Out: DE'/DE = the result
;; Also: SHIFT_FP (ZX81ROM)
.proc ShiftRight
    AND A
    RET Z
    CP 33
    JR NC,Zero
    PUSH BC
    LD B,A
    ;; Also: ONE_SHIFT (ZX81ROM)
    NextBit:
    EXX
    SRA L
    RR D
    RR E
    EXX
    RR D
    RR E
    DJNZ NextBit
    POP BC
    RET NC                              ; the last bit that went out was 0
    CALL AddOne
    RET NZ
    ;; Also: ADDEND_0 (ZX81ROM)
    Zero:
    EXX
    .if VERSION = VERSION_1
    LD A,H                              ; the first number's sign, less the second's
    SUB L
    LD H,A
    .endif
    XOR A
    ;; Makes the number 0, with A as its high byte.
    ;; Also: ZEROS_4_5 (ZX81ROM)
    ZeroWithA:
    LD L,0
    LD D,A
    LD E,L
    EXX
    LD DE,0
    RET
.endproc

;; Adds 1 to DE' DE.
;; Out: zero = set if it goes over
;; Also: ADD_BACK (ZX81ROM)
.proc AddOne
    INC E
    RET NZ
    INC D
    RET NZ
    EXX
    INC E
    JR NZ,Done
    INC D
    ;; Also: ALL (ZX81ROM)
    Done:
    EXX
    RET
.endproc

;; The calculator's `SUBTRACT`.
;; Errors: Number too big
;; Also: SUBTRACT (ZX81ROM)
.proc Subtract
    LD A,[DE]
    AND A
    RET Z
    INC DE
    LD A,[DE]
    XOR $80
    LD [DE],A
    DEC DE
    ;; The calculator's `ADD`.
    ;; Also: ADDITION (ZX81ROM)
    Add:
    EXX                                 ; the literals' address
    PUSH HL
    EXX
    PUSH DE
    PUSH HL
    CALL PrepareToAdd
    LD B,A
    EX DE,HL
    CALL PrepareToAdd
    LD C,A
    CP B
    JR NC,Align
    LD A,B
    LD B,C
    EX DE,HL
    ;; Also: SHIFT_LEN (ZX81ROM)
    Align:
    PUSH AF                             ; DE = the one with the smaller exponent, or an equal one
    SUB B
    CALL FetchTwo
    CALL ShiftRight
    POP AF
    POP HL
    LD [HL],A                           ; the sum's exponent
    PUSH HL
    LD L,B
    LD H,C
    ADD HL,DE                           ; adds: DE' DE and L'
    EXX
    EX DE,HL
    ADC HL,BC
    EX DE,HL
    LD A,H
    ADC A,L
    LD L,A
    RRA
    XOR L                               ; bit 0 = the sum's bit 32 differs from its sign
    EXX
    EX DE,HL
    POP HL
    RRA
    JR NC,TestSign
    LD A,1
    CALL ShiftRight
    INC [HL]
    JR Z,TestLarge
    ;; Also: TEST_NEG (ZX81ROM)
    TestSign:
    EXX
    LD A,L
    AND $80
    EXX
    INC HL
    LD [HL],A                           ; the sign, for the end
    DEC HL
    JR Z,Finish                         ; it is positive

    ; Makes it positive.
    LD A,E
    NEG
    CCF
    LD E,A
    LD A,D
    CPL
    ADC A,0
    LD D,A
    EXX
    LD A,E
    CPL
    ADC A,0
    LD E,A
    LD A,D
    CPL
    ADC A,0
    JR NC,Complement
    RRA                                 ; it went over: 1/2
    EXX
    INC [HL]
    ;; Also: ADD_REP_6 (ZX81ROM)
    TestLarge:
    JP Z,Multiply::NumberTooBig
    EXX
    ;; Also: END_COMPL (ZX81ROM)
    Complement:
    LD D,A
    EXX
    ;; Also: GO_NC_MLT (ZX81ROM)
    Finish:
    XOR A                               ; carry = clear
    JR Multiply::Normalize
.endproc

;; Prepares a number to be multiplied or divided: takes its sign, and sets its first bit.
;; In: HL = the number; A = the sign so far
;; Out: A = the sign, in bit 7; carry = set if the number is 0
;; Also: PREP_M_D (ZX81ROM)
.proc PrepareToMultiply
    SCF
    DEC [HL]
    INC [HL]
    RET Z
    INC HL
    XOR [HL]
    SET 7,[HL]
    DEC HL
    RET
.endproc

;; The calculator's `MULTIPLY`.
;; Errors: Number too big
;; Also: MULTIPLY (ZX81ROM)
.proc Multiply
    XOR A
    CALL PrepareToMultiply
    RET C
    EXX
    PUSH HL
    EXX
    PUSH DE
    EX DE,HL
    CALL PrepareToMultiply
    EX DE,HL
    JR C,Zero
    PUSH HL
    CALL FetchTwo
    LD A,B                              ; A = the first number's lowest byte; HL' HL = the product so far, 0
    AND A
    SBC HL,HL
    EXX
    PUSH HL
    SBC HL,HL
    EXX
    LD B,33
    JR Start
    ;; Also: MLT_LOOP (ZX81ROM)
    NextBit:
    JR NC,Shift
    ADD HL,DE
    EXX
    ADC HL,DE
    EXX
    ;; Also: NO_ADD (ZX81ROM)
    Shift:
    EXX
    RR H
    RR L
    EXX
    RR H
    RR L

    ; B' C' C A = the first number, whose lowest bit goes to carry. The product's low bits come in.
    ;; Also: STRT_MLT (ZX81ROM)
    Start:
    EXX
    RR B
    RR C
    EXX
    RR C
    RRA
    DJNZ NextBit
    EX DE,HL
    EXX
    EX DE,HL
    EXX
    POP BC                              ; the two exponents
    POP HL
    LD A,B
    ADD A,C
    JR NZ,HaveExponents
    AND A
    ;; Finishes a product: A and carry = the sum of the exponents.
    ;; Also: MAKE_EXPT (ZX81ROM)
    HaveExponents:
    DEC A
    CCF
    ;; Finishes a quotient or a product: A and carry = the exponent less 129, with carry set if that is negative.
    ;; Also: DIVN_EXPT (ZX81ROM)
    SetExponent:
    RLA
    CCF
    RRA
    JP P,TestLargest
    JR NC,NumberTooBig
    AND A
    ;; Also: OFLW1_CLR (ZX81ROM)
    TestLargest:
    INC A
    JR NZ,StoreExponent
    JR C,StoreExponent
    EXX
    BIT 7,D
    EXX
    JR NZ,NumberTooBig                  ; 2^127 or more, and its first bit is 1
    ;; Also: OFLW2_CLR (ZX81ROM)
    StoreExponent:
    LD [HL],A
    EXX
    LD A,B
    EXX
    ;; Shifts the number in DE' DE and A left, until its first bit is 1, and stores it with the sign in the second byte
    ;; at HL.
    ;; Also: TEST (ZX81ROM)
    Normalize:
    JR NC,ShiftLeft
    LD A,[HL]
    AND A
    ;; Also: NEAR_ZERO (ZX81ROM)
    NearZero:
    LD A,$80                            ; 2^-128, if its first bit is 1, or 0
    JR Z,StoreSmall
    ;; Also: ZERO (ZX81ROM)
    Zero:
    XOR A
    ;; Also: SKIP (ZX81ROM)
    StoreSmall:
    EXX
    AND D
    CALL ShiftRight::ZeroWithA
    RLCA
    LD [HL],A
    JR C,Store
    INC HL
    LD [HL],A
    DEC HL
    JR Store
    ;; Also: NORMALIZE (ZX81ROM)
    ShiftLeft:
    LD B,32
    ;; Also: SHIFT_ONE (ZX81ROM)
    NextShift:
    EXX
    BIT 7,D
    EXX
    JR NZ,RoundUp
    RLCA
    RL E
    RL D
    EXX
    RL E
    RL D
    EXX
    DEC [HL]
    JR Z,NearZero
    DJNZ NextShift
    JR Zero
    ;; Also: NORML_NOW (ZX81ROM)
    RoundUp:
    RLA
    JR NC,Store
    CALL AddOne
    JR NZ,Store
    EXX
    LD D,$80                            ; it went over: 1/2
    EXX
    INC [HL]
    JR Z,NumberTooBig
    ;; Also: OFLOW_CLR (ZX81ROM)
    Store:
    PUSH HL
    INC HL
    EXX
    PUSH DE
    EXX
    POP BC
    LD A,B
    RLA
    RL [HL]                             ; the sign
    RRA
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    POP HL
    POP DE                              ; the byte after the result
    EXX
    POP HL                              ; the literals' address
    EXX
    RET
    ;; Also: REPORT_6 (ZX81ROM)
    NumberTooBig:
    RST $08
    .byte ErrorCode::NUMBER_TOO_BIG
.endproc

;; The calculator's `DIVIDE`.
;;
;; After 32 bits, two more are made, to round by. The step for the last one doesn't double the remainder first, so that
;; bit is always 0; the ROM of the Timex Sinclair 1500 has that right.
;; Errors: Number too big
;; Also: DIVISION (ZX81ROM)
.proc Divide
    EX DE,HL
    XOR A
    CALL PrepareToMultiply
    JR C,Multiply::NumberTooBig         ; the divisor is 0
    EX DE,HL
    CALL PrepareToMultiply
    RET C                               ; 0 divided is 0
    EXX
    PUSH HL
    EXX
    PUSH DE
    PUSH HL
    CALL FetchTwo
    EXX
    PUSH HL
    LD H,B
    LD L,C
    EXX
    LD H,C
    LD L,B
    XOR A
    LD B,<-33                           ; counts up
    JR Start
    ;; B' C' C A takes the quotient's bits.
    ;; Also: DIV_LOOP (ZX81ROM)
    NextBit:
    RLA
    RL C
    EXX
    RL C
    RL B
    EXX
    Double:
    ADD HL,HL
    EXX
    ADC HL,HL
    EXX
    JR C,Goes
    ;; Also: DIV_START (ZX81ROM)
    Start:
    SBC HL,DE
    EXX
    SBC HL,DE
    EXX
    JR NC,One                           ; it goes: a 1
    ADD HL,DE
    EXX
    ADC HL,DE
    EXX
    AND A                               ; carry = clear: a 0
    JR Count
    ;; Also: SUBN (ZX81ROM)
    Goes:
    AND A
    SBC HL,DE
    EXX
    SBC HL,DE
    EXX
    One:
    SCF
    ;; Also: COUNT_ONE (ZX81ROM)
    Count:
    INC B
    JP M,NextBit
    PUSH AF                             ; bit 33, and then bit 34
    .if VERSION != VERSION_TS1500
    JR Z,Start                          ; the last step; it ought to go to Double
    .else
    JR Z,Double                         ; the last step
    .endif
    LD E,A
    LD D,C
    EXX
    LD E,C
    LD D,B
    POP AF
    RR B
    POP AF
    RR B
    EXX
    POP BC
    POP HL
    LD A,B                              ; the exponents' difference
    SUB C
    JP Multiply::SetExponent
.endproc

;; The calculator's `TRUNCATE`: leaves out a number's fraction.
;; Also: TRUNCATE (ZX81ROM)
.proc Truncate
    LD A,[HL]
    CP EXPONENT_OF_1
    JR NC,HasWhole
    LD [HL],0
    LD A,32                             ; all of its bits
    JR ClearBits
    HasWhole:
    SUB EXPONENT_OF_1+31
    RET P                               ; it has no bits for a fraction
    NEG
    ;; Clears a number's A lowest bits.
    ;; Also: NIL_BYTES (ZX81ROM)
    ClearBits:
    PUSH DE
    EX DE,HL
    DEC HL
    LD B,A
    SRL B
    SRL B
    SRL B
    JR Z,ClearRest
    ;; Also: BYTE_ZERO (ZX81ROM)
    ClearByte:
    LD [HL],0
    DEC HL
    DJNZ ClearByte
    ;; Also: BITS_ZERO (ZX81ROM)
    ClearRest:
    AND 7
    JR Z,Done
    LD B,A
    LD A,$FF
    ;; Also: LESS_MASK (ZX81ROM)
    NextBit:
    SLA A
    DJNZ NextBit
    AND [HL]
    LD [HL],A
    ;; Also: IX_END (ZX81ROM)
    Done:
    EX DE,HL
    POP DE
    RET
.endproc
