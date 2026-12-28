; retrocore: style=strict

;; The calculator: does operations on numbers and strings on its own stack, which has five bytes for each.
;;
;; `RST` <Restart28> starts it. The bytes after it, until <CalcOp::END>, say what to do. The operations are the ones of
;; BASIC's operators and functions, and others; numbers from $80 have a parameter in their bits 4 to 0. A jump's
;; distance counts from its own byte.
;;
;; Its registers are HL = the last number on its stack, DE = the byte after it, and HL' = the next operation.

;; The numbers 0, 1, 1/2, pi/2 and 10, in the short form of <PushLiteral>.
Constants:
    .byte $00, $B0, $00                 ; 0
    .byte $31, $00                      ; 1
    .byte $30, $00                      ; 0.5
    .byte $F1, $49, $0F, $DA, $A2       ; 1.570796327
    .byte $34, $20                      ; 10

;; The operations' routines, in the order of <CalcOp>. Those before <CalcOp::NEGATE> take two operands, the others one.
OperationRoutines:
    .word JumpIfTrue                    ; JUMP_TRUE
    .word Exchange                      ; EXCHANGE
    .word RunCalculator::Drop           ; DELETE
    .word Subtract                      ; SUBTRACT
    .word Multiply                      ; MULTIPLY
    .word Divide                        ; DIVIDE
    .word SquareRoot::Power             ; POWER
    .word Or                            ; OR
    .word AndNumber                     ; AND
    .word Compare                       ; NUMBER_LESS_EQUAL
    .word Compare                       ; NUMBER_GREATER_EQUAL
    .word Compare                       ; NUMBER_NOT_EQUAL
    .word Compare                       ; NUMBER_GREATER
    .word Compare                       ; NUMBER_LESS
    .word Compare                       ; NUMBER_EQUAL
    .word Subtract::Add                 ; ADD
    .word AndString                     ; STRING_AND
    .word Compare                       ; STRING_LESS_EQUAL
    .word Compare                       ; STRING_GREATER_EQUAL
    .word Compare                       ; STRING_NOT_EQUAL
    .word Compare                       ; STRING_GREATER
    .word Compare                       ; STRING_LESS
    .word Compare                       ; STRING_EQUAL
    .word Join                          ; JOIN
    .word Negate                        ; NEGATE
    .word GetCode                       ; CODE
    .word EvaluateString                ; VAL
    .word GetLength                     ; LEN
    .word Cosine::Sine                  ; SIN
    .word Cosine                        ; COS
    .word Tangent                       ; TAN
    .word ArcSine                       ; ASN
    .word ArcCosine                     ; ACS
    .word ArcTangent                    ; ATN
    .word Logarithm                     ; LN
    .word Exponential                   ; EXP
    .word WholePart                     ; INT
    .word SquareRoot                    ; SQR
    .word Sign                          ; SGN
    .word Absolute                      ; ABS
    .word Peek                          ; PEEK
    .word CallMachineCode               ; USR
    .word NumberToString                ; STR
    .word GetCharacter                  ; CHR
    .word Not                           ; NOT
    .word CopyNumber                    ; DUPLICATE
    .word Modulus                       ; MODULUS
    .word Jump                          ; JUMP
    .word PushLiteral                   ; NUMBER
    .word Loop                          ; LOOP
    .word LessThanZero                  ; LESS_ZERO
    .word GreaterThanZero               ; GREATER_ZERO
    .word EndCalculation                ; END
    .word GetArgument                   ; GET_ARGUMENT
    .word Truncate                      ; TRUNCATE
    .word RunOperationB                 ; DO_B
    .word ScaleByTen                    ; SCALE
    .word Series                        ; SERIES
    .word PushConstant                  ; ZERO to TEN
    .word Store                         ; STORE
    .word Recall                        ; RECALL

;; Does the operations after the call. `RST` <Restart28> goes here.
;; In: B = an operation for <CalcOp::DO_B>, or a count for <CalcOp::LOOP>
;; Out: HL = the last number on the calculator's stack; DE = the byte after it
;; Also: CALCULATE (ZX81ROM)
.proc RunCalculator
    CALL Join::SetPointers
    ;; Does it with HL and DE as they are.
    ;; Also: GEN_ENT_1 (ZX81ROM)
    WithoutStack:
    LD A,B
    LD [LoopCounter],A
    ;; Does it with the count as it is, too.
    ;; Also: GEN_ENT_2 (ZX81ROM)
    WithoutCount:
    EXX
    EX [SP],HL
    EXX
    ;; Where each operation's routine returns to.
    ;; Also: RE_ENTRY (ZX81ROM)
    NextOperation:
    LD [CalculatorTop],DE
    EXX
    LD A,[HL]
    INC HL
    ;; Does the operation in A.
    ;; Also: SCAN_ENT (ZX81ROM)
    Run:
    PUSH HL                             ; the literals' address
    AND A
    JP P,Plain
    LD D,A
    AND $60                             ; the kind, for the four after the others
    RRCA
    RRCA
    RRCA
    RRCA
    ADD A,2*CalcOp::LAST
    LD L,A
    LD A,D
    AND $1F                             ; the parameter
    JR GoToRoutine
    ;; Also: FIRST_38 (ZX81ROM)
    Plain:
    CP CalcOp::NEGATE
    JR NC,GetIndex

    ; HL = the first operand, DE = the second.
    EXX
    LD BC,-NUMBER_SIZE & $FFFF
    LD D,H
    LD E,L
    ADD HL,BC
    EXX
    ;; Also: DOUBLE_A (ZX81ROM)
    GetIndex:
    RLCA
    LD L,A
    ;; Also: ENT_TABLE (ZX81ROM)
    GoToRoutine:
    LD DE,OperationRoutines
    LD H,0
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,NextOperation
    EX [SP],HL
    PUSH DE
    EXX
    LD BC,[CalculatorTop+1]             ; B = LoopCounter
    ;; The calculator's `DELETE`: DE is the last operand's address already, and the stack ends there.
    ;; Also: DELETE (ZX81ROM)
    Drop:
    RET
.endproc

;; The calculator's `DO_B`: does the operation that was in B at the start.
;; Also: FP_CALC_2 (ZX81ROM)
.proc RunOperationB
    POP AF                              ; NextOperation
    LD A,[LoopCounter]
    EXX
    JR RunCalculator::Run
.endproc

;; Tests whether there is room for five more bytes.
;; Out: BC = 5
;; Errors: Out of memory
;; Also: TEST_5_SP (ZX81ROM)
.proc TestRoomForFive
    PUSH DE
    PUSH HL
    LD BC,NUMBER_SIZE
    CALL GoSubStatement::TestRoom
    POP HL
    POP DE
    RET
.endproc

;; Copies a number. It is the calculator's `DUPLICATE`, too.
;; In: HL = the number; DE = where to
;; Out: HL, DE = the bytes after the two
;; Also: MOVE_FP (ZX81ROM)
.proc CopyNumber
    CALL TestRoomForFive
    LDIR
    RET
.endproc

;; The calculator's `NUMBER`: puts the number that follows on the calculator's stack.
;;
;; In its short form the first byte has the number of mantissa bytes, less 1, in bits 7 and 6, and the exponent less $50
;; in the others. If those are 0, the exponent less $50 is in the next byte. The mantissa's other bytes are 0.
;; Also: STK_DATA (ZX81ROM)
.proc PushLiteral
    LD H,D
    LD L,E
    ;; Does it for the number at HL', to DE.
    ;; Also: STK_CONST (ZX81ROM)
    Expand:
    CALL TestRoomForFive
    EXX
    PUSH HL
    EXX
    EX [SP],HL
    PUSH BC
    LD A,[HL]
    AND %11000000
    RLCA
    RLCA
    LD C,A
    INC C
    LD A,[HL]
    AND %00111111
    JR NZ,HaveExponent
    INC HL
    LD A,[HL]
    ;; Also: FORM_EXP (ZX81ROM)
    HaveExponent:
    ADD A,$50
    LD [DE],A
    LD A,NUMBER_SIZE
    SUB C
    INC HL
    INC DE
    LD B,0
    LDIR
    POP BC
    EX [SP],HL
    EXX
    POP HL
    EXX
    LD B,A
    XOR A
    ;; Also: STK_ZEROS (ZX81ROM)
    NextZero:
    DEC B
    RET Z
    LD [DE],A
    INC DE
    JR NextZero
.endproc

;; Skips numbers in the short form at HL'. They are written to the ROM, which does nothing.
;; In: A = the numbers to skip
;; Also: SKIP_CONS (ZX81ROM)
.proc SkipConstants
    AND A
    ;; Also: SKIP_NEXT (ZX81ROM)
    Next:
    RET Z
    PUSH AF
    PUSH DE
    LD DE,0
    CALL PushLiteral::Expand
    POP DE
    POP AF
    DEC A
    JR Next
.endproc

;; Gets where a number of the calculator's memory is.
;; In: HL = the memory; A = the number's place
;; Out: HL = its address
;; Also: LOC_MEM (ZX81ROM)
.proc GetCell
    LD C,A
    RLCA
    RLCA
    ADD A,C
    LD C,A
    LD B,0
    ADD HL,BC
    RET
.endproc

;; The calculator's `RECALL`: copies a number from its memory to its stack.
;; Also: GET_MEM (ZX81ROM)
.proc Recall
    PUSH DE
    LD HL,[CalculatorMemory]
    CALL GetCell
    CALL CopyNumber
    POP HL
    RET
.endproc

;; The calculator's constants: puts one of <Constants> on its stack.
;; Also: STK_CON (ZX81ROM)
.proc PushConstant
    LD H,D
    LD L,E
    EXX
    PUSH HL
    LD HL,Constants
    EXX
    CALL SkipConstants
    CALL PushLiteral::Expand
    EXX
    POP HL
    EXX
    RET
.endproc

;; The calculator's `STORE`: copies the last number on its stack to its memory. The number stays.
;; Also: ST_MEM (ZX81ROM)
.proc Store
    PUSH HL
    EX DE,HL
    LD HL,[CalculatorMemory]
    CALL GetCell
    EX DE,HL
    CALL CopyNumber
    EX DE,HL
    POP HL
    RET
.endproc

;; The calculator's `EXCHANGE`: exchanges the two last operands on its stack.
;; Also: EXCHANGE (ZX81ROM)
.proc Exchange
    LD B,NUMBER_SIZE
    ;; Also: SWAP_BYTE (ZX81ROM)
    NextByte:
    LD A,[DE]
    LD C,[HL]
    EX DE,HL
    LD [DE],A
    LD [HL],C
    INC HL
    INC DE
    DJNZ NextByte
    EX DE,HL
    RET
.endproc

;; The calculator's `SERIES`: a sum of Chebyshev polynomials, for the functions.
;;
;; The coefficients follow, the highest first, in the short form of <PushLiteral>.
;; In: CalculatorStack = x, from -1 to 1
;; Out: CalculatorStack = the sum; CalculatorCells = 0, 1 and 2 are used
;; Also: SERIES (ZX81ROM)
.proc Series
    LD B,A
    CALL RunCalculator::WithoutStack    ; x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::STORE+0               ; memory 0 = 2x
    .byte CalcOp::DELETE
    .byte CalcOp::ZERO                  ; b = 0
    .byte CalcOp::STORE+2               ; memory 2 = 0, the b before
    ;; Also: G_LOOP (ZX81ROM)
    NextTerm:
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+0
    .byte CalcOp::MULTIPLY
    .byte CalcOp::RECALL+2
    .byte CalcOp::STORE+1               ; memory 1 = the b before that
    .byte CalcOp::SUBTRACT              ; b, 2xb-memory 1
    .byte CalcOp::END
    CALL PushLiteral                    ; the coefficient
    CALL RunCalculator::WithoutCount
    .byte CalcOp::ADD                   ; b, the next b
    .byte CalcOp::EXCHANGE
    .byte CalcOp::STORE+2
    .byte CalcOp::DELETE
    CalcLoop NextTerm
    .byte CalcOp::RECALL+1
    .byte CalcOp::SUBTRACT              ; less the b before the last but one
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `NEGATE`.
;; Also: NEGATE (ZX81ROM)
.proc Negate
    LD A,[HL]
    AND A
    RET Z                               ; 0 stays 0
    INC HL
    LD A,[HL]
    XOR $80
    LD [HL],A
    DEC HL
    RET
.endproc

;; The calculator's `ABS`.
;; Also: ABS (ZX81ROM)
.proc Absolute
    INC HL
    RES 7,[HL]
    DEC HL
    RET
.endproc

;; The calculator's `SGN`.
;; Also: SGN (ZX81ROM)
.proc Sign
    INC HL
    LD A,[HL]                           ; the sign
    DEC HL
    DEC [HL]
    INC [HL]
    SCF                                 ; 1, but 0 for 0
    CALL NZ,LessThanZero::StoreTruth
    INC HL
    RLCA
    RR [HL]                             ; with the sign
    DEC HL
    RET
.endproc

;; The calculator's `PEEK`.
;; Errors: Integer out of range
;; Also: PEEK (ZX81ROM)
.proc Peek
    CALL GetWord
    LD A,[BC]
    JP PushDigit::PushA
.endproc

;; The calculator's `USR`: calls a routine in machine code. Its value is what the routine leaves in BC.
;; Errors: Integer out of range
;; Also: USR (ZX81ROM)
.proc CallMachineCode
    CALL GetWord
    LD HL,PushDigit::PushBc
    PUSH HL
    PUSH BC                             ; the routine
    RET
.endproc

;; The calculator's `GREATER_ZERO`: 1 if a number is above 0, or 0.
;; Also: GREATER_0 (ZX81ROM)
.proc GreaterThanZero
    LD A,[HL]
    AND A
    RET Z
    LD A,$FF
    JR LessThanZero::TestSign
.endproc

;; The calculator's `NOT`: 1 if a number is 0, or 0.
;; Also: NOT (ZX81ROM)
.proc Not
    LD A,[HL]
    NEG
    CCF
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `LESS_ZERO`: 1 if a number is below 0, or 0.
;; Also: LESS_0 (ZX81ROM)
.proc LessThanZero
    XOR A
    ;; Also: SIGN_TO_C (ZX81ROM)
    TestSign:
    INC HL
    XOR [HL]
    DEC HL
    RLCA
    ;; Stores the number 1 at HL if carry is set, or 0.
    ;; Keeps: HL
    ;; Also: FP_0_1 (ZX81ROM)
    StoreTruth:
    PUSH HL
    LD B,NUMBER_SIZE
    ;; Also: FP_ZERO (ZX81ROM)
    NextByte:
    LD [HL],0
    INC HL
    DJNZ NextByte
    POP HL
    RET NC
    LD [HL],EXPONENT_OF_1
    RET
.endproc

;; The calculator's `OR`: 1 if the second number isn't 0, or else the first number.
;; Also: OR (ZX81ROM)
.proc Or
    LD A,[DE]
    AND A
    RET Z
    SCF
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `AND`: 0 if the second number is 0, or else the first number.
;; Also: AND (ZX81ROM)
.proc AndNumber
    LD A,[DE]
    AND A
    RET NZ
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `STRING_AND`: an empty string if the number is 0, or else the string.
;; Also: STR_AND (ZX81ROM)
.proc AndString
    LD A,[DE]
    AND A
    RET NZ
    PUSH DE
    DEC DE                              ; its length, before the number
    XOR A
    LD [DE],A
    DEC DE
    LD [DE],A
    POP DE
    RET
.endproc

;; The calculator's comparisons: 1 if one is true, or 0.
;;
;; An operation's number less 8 has what it needs. `<=` and `>=` are done as the reverse of `>` and `<`.
;; In: B = the operation
.proc Compare
    LD A,B
    SUB 8                               ; <=, >=, <> are 1, 2, 3; >, <, = are 4, 5, 6; for strings, 8 more
    BIT 2,A
    JR NZ,TestExchange
    DEC A
    ;; Also: EX_OR_NOT (ZX81ROM)
    TestExchange:
    RRCA
    JR NC,TestStrings                   ; >= and < exchange the operands
    PUSH AF
    PUSH HL
    CALL Exchange
    POP DE
    EX DE,HL
    POP AF
    TestStrings:
    BIT 2,A
    JR NZ,Strings
    RRCA                                ; carry = set for <> and =
    PUSH AF
    CALL Subtract
    JR TestResult
    Strings:
    RRCA
    PUSH AF                             ; carry = set for <> and =
    CALL PopFive
    PUSH DE                             ; DE and BC = the second one
    PUSH BC
    CALL PopFive                        ; DE and BC = the first one
    POP HL
    ;; Also: BYTE_COMP (ZX81ROM)
    NextCharacter:
    LD A,H
    OR L
    EX [SP],HL                          ; HL = the second one's text
    LD A,B
    JR NZ,CompareCharacter              ; the second one has more
    OR C
    ;; Also: SECND_LOW (ZX81ROM)
    TestLonger:
    POP BC
    JR Z,Same
    POP AF
    CCF
    JR PushZero
    ;; Also: BOTH_NULL (ZX81ROM)
    Same:
    POP AF                              ; a 0 with carry set is a 1 below
    JR PushZero
    ;; Also: SEC_PLUS (ZX81ROM)
    CompareCharacter:
    OR C
    JR Z,FirstIsLess
    LD A,[DE]
    SUB [HL]
    JR C,FirstIsLess
    JR NZ,TestLonger
    DEC BC
    INC DE
    INC HL
    EX [SP],HL
    DEC HL
    JR NextCharacter
    ;; Also: FRST_LESS (ZX81ROM)
    FirstIsLess:
    POP BC
    POP AF
    AND A
    ;; Also: STR_TEST (ZX81ROM)
    PushZero:
    PUSH AF
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    ;; Also: END_TESTS (ZX81ROM)
    TestResult:
    POP AF
    PUSH AF
    CALL C,Not                          ; is it 0?
    CALL GreaterThanZero                ; is it above 0?
    POP AF
    RRCA                                ; carry = clear for <=, >= and <>
    CALL NC,Not
    RET
.endproc

;; The calculator's `JOIN`: makes a string of two.
;; Errors: Out of memory
;; Also: STRS_ADD (ZX81ROM)
.proc Join
    CALL PopFive
    PUSH DE
    PUSH BC
    CALL PopFive
    POP HL
    PUSH HL                             ; the second one's length; its text is below
    PUSH DE
    PUSH BC
    ADD HL,BC
    LD B,H
    LD C,L
    RST $30
    CALL PushPart::PushString
    POP BC
    POP HL
    LD A,B
    OR C
    JR Z,Second
    LDIR
    Second:
    POP BC
    POP HL
    LD A,B
    OR C
    JR Z,SetPointers
    LDIR
    ;; Gets the calculator's HL and DE.
    ;; Also: STK_PNTRS (ZX81ROM)
    SetPointers:
    LD HL,[CalculatorTop]
    LD DE,-NUMBER_SIZE & $FFFF
    PUSH HL
    ADD HL,DE
    POP DE
    RET
.endproc

;; The calculator's `CHR`.
;; Errors: Integer out of range
;; Also: CHR_S (ZX81ROM)
.proc GetCharacter
    CALL PopByte
    JR C,OutOfRange
    JR NZ,OutOfRange
    PUSH AF
    LD BC,1
    RST $30
    POP AF
    LD [DE],A
    CALL PushPart::PushString
    EX DE,HL
    RET
    ;; Also: REPORT_B2 (ZX81ROM)
    OutOfRange:
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc

;; The calculator's `VAL`: the value of the expression in a string.
;; Errors: Nonsense, and those of the expression
;; Also: VAL (ZX81ROM)
.proc EvaluateString
    LD HL,[TextPointer]
    PUSH HL
    CALL PopFive
    PUSH DE
    INC BC                              ; room for a <NEWLINE>
    RST $30
    POP HL
    LD [TextPointer],DE
    PUSH DE
    LDIR
    EX DE,HL
    DEC HL
    LD [HL],NEWLINE
    RES RUNNING,[IY+Flags-ErrorNumber]  ; checks it first
    CALL GetNumber
    CALL EndOfStatement::TestEnd
    POP HL
    LD [TextPointer],HL
    SET RUNNING,[IY+Flags-ErrorNumber]
    CALL Evaluate
    POP HL
    LD [TextPointer],HL
    JR Join::SetPointers
.endproc

;; The calculator's `STR`: prints the number to a string.
;;
;; The text goes to the workspace, as the screen's place is there for so long.
;; Also: STR_S (ZX81ROM)
.proc NumberToString
    LD BC,1
    RST $30
    LD [HL],NEWLINE
    LD HL,[PrintColumn]
    PUSH HL
    LD L,$FF                            ; no column is as far to the left
    LD [PrintColumn],HL
    LD HL,[PrintAddress]
    PUSH HL
    LD [PrintAddress],DE
    PUSH DE
    CALL PrintNumber
    POP DE
    LD HL,[PrintAddress]                ; it is after the text now
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    POP HL
    LD [PrintAddress],HL
    POP HL
    LD [PrintColumn],HL
    CALL PushPart::PushString
    EX DE,HL
    RET
.endproc

;; The calculator's `CODE`: a string's first character, or 0.
;; Also: CODE (ZX81ROM)
.proc GetCode
    CALL PopFive
    LD A,B
    OR C
    JR Z,Push
    LD A,[DE]
    ;; Also: STK_CODE (ZX81ROM)
    Push:
    JP PushDigit::PushA
.endproc

;; The calculator's `LEN`.
;; Also: LEN (ZX81ROM)
.proc GetLength
    CALL PopFive
    JP PushDigit::PushBc
.endproc

;; The calculator's `LOOP`: jumps unless the count comes to 0.
;; Also: DEC_JR_NZ (ZX81ROM)
.proc Loop
    EXX
    PUSH HL
    LD HL,LoopCounter
    DEC [HL]
    POP HL
    JR NZ,Jump::Add
    INC HL
    EXX
    RET
.endproc

;; The calculator's `JUMP`.
;; Also: JUMP (ZX81ROM)
.proc Jump
    EXX
    ;; Also: JUMP_2 (ZX81ROM)
    Add:
    LD E,[HL]
    XOR A
    BIT 7,E
    JR Z,HaveDistance
    CPL
    ;; Also: NEW_ADDR_ (ZX81ROM)
    HaveDistance:
    LD D,A
    ADD HL,DE
    EXX
    RET
.endproc

;; The calculator's `JUMP_TRUE`: jumps if a number isn't 0.
;; Also: JUMP_TRUE (ZX81ROM)
.proc JumpIfTrue
    LD A,[DE]
    AND A
    JR NZ,Jump
    EXX
    INC HL                              ; past the distance
    EXX
    RET
.endproc
