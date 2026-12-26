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
;; Also: PREP_ADD (SPECROM)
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
    ;; Also: NEG_BYTE (SPECROM)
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
;; Also: FETCH_TWO (SPECROM)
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
;; Also: SHIFT_FP (SPECROM)
.proc ShiftRight
    AND A
    RET Z
    CP 33
    JR NC,Zero
    PUSH BC
    LD B,A
    ;; Also: ONE_SHIFT (SPECROM)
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
    ;; Also: ADDEND_0_ (SPECROM)
    Zero:
    EXX
    XOR A
    ;; Makes the number 0, with A as its high byte.
    ;; Also: ZEROS_4_5 (SPECROM)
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
;; Also: ADD_BACK (SPECROM)
.proc AddOne
    INC E
    RET NZ
    INC D
    RET NZ
    EXX
    INC E
    JR NZ,Done
    INC D
    ;; Also: ALL_ADDED (SPECROM)
    Done:
    EXX
    RET
.endproc

;; The calculator's subtraction.
;; Errors: Number too big
;; Also: SUBTRACT (SPECROM)
.proc Subtract
    EX DE,HL
    CALL Negate
    EX DE,HL
.endproc

;; The calculator's addition.
;;
;; The sum of two whole numbers is a whole one, if it fits. One of -65536 becomes 0, $FF, 0, 0, 0, which is no number.
;; Errors: Number too big
;; Also: ADDITION (SPECROM)
.proc Add
    LD A,[DE]
    OR [HL]
    JR NZ,Full
    PUSH DE
    INC HL
    PUSH HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    INC HL
    INC HL
    LD A,[HL]                           ; the second one's sign
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP HL
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    ADC A,[HL]
    RRCA                                ; the signs and the carry: 0 if it fits
    ADC A,0
    JR NZ,TooLarge
    SBC A,A
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    DEC HL
    DEC HL
    DEC HL
    POP DE
    RET
    ;; Also: ADDN_OFLW (SPECROM)
    TooLarge:
    DEC HL
    POP DE
    ;; Also: FULL_ADDN (SPECROM)
    Full:
    CALL MakeBothFull
    EXX                                 ; the literals' address
    PUSH HL
    EXX
    PUSH DE
    PUSH HL
    CALL PrepareToAdd
    ;; Also: ADD_RSTOR (SPECROM)
    Align:
    LD B,A
    EX DE,HL
    CALL PrepareToAdd
    LD C,A
    CP B                                ; HL = the one with the larger exponent
    JR NC,Shift
    LD A,B
    LD B,C
    EX DE,HL
    ;; Also: SHIFT_LEN (SPECROM)
    Shift:
    PUSH AF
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
    XOR L
    EXX
    EX DE,HL
    POP HL
    RRA                                 ; carry = the sum's bit 32 differs from its sign
    JR NC,TestSign
    LD A,1
    CALL ShiftRight
    INC [HL]
    JR Z,TestLarge
    ;; Also: TEST_NEG (SPECROM)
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
    ;; Also: ADD_REP_6 (SPECROM)
    TestLarge:
    JP Z,Multiply::NumberTooBig
    EXX
    ;; Also: END_COMPL (SPECROM)
    Complement:
    LD D,A
    EXX
    ;; Also: GO_NC_MLT (SPECROM)
    Finish:
    XOR A                               ; carry = clear
    JP Multiply::Normalize
.endproc

;; Multiplies two words.
;; In: HL, DE = the two
;; Out: HL = the product; carry = set if it is too large
;; Keeps: BC, DE
;; Also: HL_HL_DE (SPECROM)
.proc MultiplyWords
    PUSH BC
    LD B,16
    LD A,H
    LD C,L
    LD HL,0
    ;; Also: HL_LOOP (SPECROM)
    NextBit:
    ADD HL,HL
    JR C,Done
    RL C
    RLA
    JR NC,GoOn
    ADD HL,DE
    JR C,Done
    ;; Also: HL_AGAIN (SPECROM)
    GoOn:
    DJNZ NextBit
    ;; Also: HL_END (SPECROM)
    Done:
    POP BC
    RET
.endproc

;; Prepares a number to be multiplied or divided: takes its sign, and sets its first bit.
;; In: HL = the number; A = the sign so far
;; Out: A = the sign, in bit 7; carry = set if the number is 0
;; Also: PREP_M_D (SPECROM)
.proc PrepareToMultiply
    CALL IsZero
    RET C
    INC HL
    XOR [HL]
    SET 7,[HL]
    DEC HL
    RET
.endproc

;; The calculator's multiplication.
;; Errors: Number too big
;; Also: MULTIPLY (SPECROM)
.proc Multiply
    LD A,[DE]
    OR [HL]
    JR NZ,Full                          ; one isn't a whole number
    PUSH DE
    PUSH HL
    PUSH DE
    CALL GetWholeNumber
    EX DE,HL
    EX [SP],HL
    LD B,C
    CALL GetWholeNumber
    LD A,B
    XOR C                               ; the product's sign
    LD C,A
    POP HL
    CALL MultiplyWords
    EX DE,HL
    POP HL
    JR C,TooLarge                       ; it is too large for two bytes
    LD A,D
    OR E
    JR NZ,StoreWhole
    LD C,A                              ; 0 is positive
    ;; Also: MULT_RSLT (SPECROM)
    StoreWhole:
    CALL StorePositive::Store
    POP DE
    RET
    ;; Also: MULT_OFLW (SPECROM)
    TooLarge:
    POP DE
    ;; Also: MULT_LONG (SPECROM)
    Full:
    CALL MakeBothFull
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
    LD A,B
    AND A                               ; A = the first number's lowest byte; HL' HL = the product, 0
    SBC HL,HL
    EXX
    PUSH HL
    SBC HL,HL
    EXX
    LD B,33
    JR Start
    ;; Also: MLT_LOOP (SPECROM)
    NextBit:
    JR NC,Shift
    ADD HL,DE
    EXX
    ADC HL,DE
    EXX
    ;; Also: NO_ADD (SPECROM)
    Shift:
    EXX
    RR H
    RR L
    EXX
    RR H
    RR L

    ; B' C' C A = the first number, whose lowest bit goes to carry. The product's low bits come in.
    ;; Also: STRT_MLT (SPECROM)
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
    ;; Finishes a product: A and carry = the sum of the exponents, but carry is clear for 256.
    ;; Also: MAKE_EXPT (SPECROM)
    HaveExponents:
    DEC A
    CCF
    ;; Finishes a quotient or a product: A and carry = the exponent less 129.
    ;; Also: DIVN_EXPT (SPECROM)
    SetExponent:
    RLA
    CCF
    RRA
    JP P,TestLargest
    JR NC,NumberTooBig
    AND A
    ;; Also: OFLW1_CLR (SPECROM)
    TestLargest:
    INC A
    JR NZ,StoreExponent
    JR C,StoreExponent
    EXX
    BIT 7,D
    EXX
    JR NZ,NumberTooBig                  ; 2^127 or more, and its first bit is 1
    ;; Also: OFLW2_CLR (SPECROM)
    StoreExponent:
    LD [HL],A
    EXX
    LD A,B
    EXX
    ;; Shifts the number in DE' DE and A left, until its first bit is 1, and stores it with the sign in the second byte
    ;; at HL.
    ;; Also: TEST_NORM (SPECROM)
    Normalize:
    JR NC,ShiftLeft
    LD A,[HL]
    AND A
    ;; Also: NEAR_ZERO (SPECROM)
    NearZero:
    LD A,$80                            ; 2^-128, if its first bit is 1, or 0
    JR Z,StoreSmall
    ;; Also: ZERO_RSLT (SPECROM)
    Zero:
    XOR A
    ;; Also: SKIP_ZERO (SPECROM)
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
    ;; Also: NORMALISE (SPECROM)
    ShiftLeft:
    LD B,32
    ;; Also: SHIFT_ONE (SPECROM)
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
    ;; Also: NORML_NOW (SPECROM)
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
    ;; Also: OFLOW_CLR (SPECROM)
    Store:
    PUSH HL
    INC HL
    EXX
    PUSH DE
    EXX
    POP BC
    LD A,B
    RLA
    RL [HL]
    RRA                                 ; the sign
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    POP HL
    POP DE
    EXX
    POP HL                              ; the literals' address
    EXX
    RET
    ;; Also: REPORT_6 (SPECROM)
    NumberTooBig:
    RST $08
    .byte ErrorCode::NUMBER_TOO_BIG
.endproc

;; The calculator's division.
;;
;; After 32 bits, two more are made, to round by. The step for the last one doesn't double the remainder first, so that
;; bit is always 0.
;; Errors: Number too big
;; Also: DIVISION (SPECROM)
.proc Divide
    CALL MakeBothFull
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
    ;; Also: DIV_LOOP (SPECROM)
    NextBit:
    RLA
    RL C
    EXX
    RL C
    RL B
    EXX
    ;; Also: DIV_34TH (SPECROM)
    Double:
    ADD HL,HL
    EXX
    ADC HL,HL
    EXX
    JR C,Goes
    ;; Also: DIV_START (SPECROM)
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
    ;; Also: SUBN_ONLY (SPECROM)
    Goes:
    AND A
    SBC HL,DE
    EXX
    SBC HL,DE
    EXX
    ;; Also: NO_RSTORE (SPECROM)
    One:
    SCF
    ;; Also: COUNT_ONE (SPECROM)
    Count:
    INC B
    JP M,NextBit
    PUSH AF                             ; bit 33, and then bit 34
    JR Z,Start                          ; the last step; it ought to go to Double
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

;; The calculator's `TRUNCATE`: leaves out a number's fraction. It becomes a whole number, if it is small enough.
;; Also: TRUNCATE (SPECROM)
.proc Truncate
    LD A,[HL]
    AND A
    RET Z                               ; it is whole already
    CP EXPONENT_OF_1
    JR NC,NotSmall
    LD [HL],0
    LD A,32                             ; all of its bits
    JR ClearBits
    ;; Also: T_GR_ZERO (SPECROM)
    NotSmall:
    CP EXPONENT_OF_1+16
    JR NZ,TestSize
    INC HL
    INC HL
    INC HL

    ; -65536 becomes 0, $FF, 0, 0, 0, which is no number.
    LD A,$80
    AND [HL]
    DEC HL
    OR [HL]
    DEC HL
    JR NZ,TestLowest
    LD A,$80
    XOR [HL]
    ;; Also: T_FIRST (SPECROM)
    TestLowest:
    DEC HL
    JR NZ,GetExponent
    LD [HL],A
    INC HL
    LD [HL],$FF
    DEC HL
    LD A,24                             ; bits
    JR ClearBits
    ;; Also: T_SMALL (SPECROM)
    TestSize:
    JR NC,Large
    PUSH DE
    CPL
    ADD A,EXPONENT_OF_1+16              ; the bits to shift out
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    DEC HL
    DEC HL
    LD C,0
    BIT 7,D
    JR Z,HaveSign
    DEC C
    ;; Also: T_NUMERIC (SPECROM)
    HaveSign:
    SET 7,D
    LD B,8
    SUB B
    ADD A,B
    JR C,TestShift
    LD E,D
    LD D,0
    SUB B
    ;; Also: T_TEST (SPECROM)
    TestShift:
    JR Z,Store
    LD B,A
    ;; Also: T_SHIFT (SPECROM)
    NextShift:
    SRL D
    RR E
    DJNZ NextShift
    ;; Also: T_STORE (SPECROM)
    Store:
    CALL StorePositive::Store
    POP DE
    RET
    ;; Also: T_EXPNENT (SPECROM)
    GetExponent:
    LD A,[HL]
    ;; Also: X_LARGE (SPECROM)
    Large:
    SUB $80+32
    RET P                               ; it has no bits for a fraction
    NEG
    ;; Clears a number's A lowest bits.
    ;; Also: NIL_BYTES (SPECROM)
    ClearBits:
    PUSH DE
    EX DE,HL
    DEC HL
    LD B,A
    SRL B
    SRL B
    SRL B
    JR Z,ClearRest
    ;; Also: BYTE_ZERO (SPECROM)
    ClearByte:
    LD [HL],0
    DEC HL
    DJNZ ClearByte
    ;; Also: BITS_ZERO (SPECROM)
    ClearRest:
    AND 7
    JR Z,Done
    LD B,A
    LD A,$FF
    ;; Also: LESS_MASK (SPECROM)
    NextBit:
    SLA A
    DJNZ NextBit
    AND [HL]
    LD [HL],A
    ;; Also: IX_END (SPECROM)
    Done:
    EX DE,HL
    POP DE
    RET
.endproc

;; Gives two numbers exponents, as <MakeFull> does.
;; In: HL, DE = the two
;; Out: HL, DE = the same
;; Also: RE_ST_TWO (SPECROM)
.proc MakeBothFull
    CALL Other
    ;; Also: RESTK_SUB (SPECROM)
    Other:
    EX DE,HL
.endproc

;; The calculator's `FULL_FORM`: makes a whole number one with an exponent.
;; In: HL = the number
;; Out: HL = the same
;; Keeps: DE
;; Also: RE_STACK (SPECROM)
.proc MakeFull
    LD A,[HL]
    AND A
    RET NZ
    PUSH DE
    CALL GetWholeNumber
    XOR A
    INC HL
    LD [HL],A
    DEC HL
    LD [HL],A
    LD B,EXPONENT_OF_1+16
    LD A,D
    AND A
    JR NZ,Normalize
    OR E
    LD B,D
    JR Z,Store                          ; it is 0
    LD D,E
    LD E,B
    LD B,EXPONENT_OF_1+8                ; one byte is enough
    ;; Also: RS_NRMLSE (SPECROM)
    Normalize:
    EX DE,HL
    ;; Also: RSTK_LOOP (SPECROM)
    NextBit:
    DEC B
    ADD HL,HL
    JR NC,NextBit
    RRC C                               ; the sign goes in place of the first 1
    RR H
    RR L
    EX DE,HL
    ;; Also: RS_STORE (SPECROM)
    Store:
    DEC HL
    LD [HL],E
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],B
    POP DE
    RET
.endproc
