; retrocore: style=strict

;; The calculator: does operations on numbers and strings on its own stack, which has five bytes for each.
;;
;; `RST` <Restart28> starts it. The bytes after it, until <CalcOp::END>, say what to do. The operations are the ones of
;; BASIC's operators and functions, and others; numbers from $80 have a parameter in their bits 4 to 0. A jump's
;; distance counts from its own byte.
;;
;; Its registers are HL = the last number on its stack, DE = the byte after it, and HL' = the next operation.

;; The numbers 0, 1, 1/2, pi/2 and 10, in the short form of <PushLiteral>.
;; Also: STK_ZERO (SPECROM)
Constants:
    .byte $00, $B0, $00                 ; 0
    .byte $40, $B0, $00, $01            ; 1
    .byte $30, $00                      ; 0.5
    .byte $F1, $49, $0F, $DA, $A2       ; 1.570796327
    .byte $40, $B0, $00, $0A            ; 10

;; The operations' routines, in the order of <CalcOp>. Those before <CalcOp::VAL_STRING> get HL = the last number but
;; one and DE = the last one, and the others HL = the last one and DE = the byte after it.
OperationRoutines:
    .word JumpIfTrue                         ; JUMP_TRUE
    .word Exchange                         ; EXCHANGE
    .word RunCalculator::Drop                         ; DELETE
    .word Subtract                         ; SUBTRACT
    .word Multiply                         ; MULTIPLY
    .word Divide                         ; DIVIDE
    .word Power                         ; POWER
    .word Or                         ; OR
    .word AndNumber                         ; AND
    .word Compare                         ; NUMBER_LESS_EQUAL
    .word Compare                         ; NUMBER_GREATER_EQUAL
    .word Compare                         ; NUMBER_NOT_EQUAL
    .word Compare                         ; NUMBER_GREATER
    .word Compare                         ; NUMBER_LESS
    .word Compare                         ; NUMBER_EQUAL
    .word Add                         ; ADD
    .word AndString                         ; STRING_AND
    .word Compare                         ; STRING_LESS_EQUAL
    .word Compare                         ; STRING_GREATER_EQUAL
    .word Compare                         ; STRING_NOT_EQUAL
    .word Compare                         ; STRING_GREATER
    .word Compare                         ; STRING_LESS
    .word Compare                         ; STRING_EQUAL
    .word Join                         ; JOIN
    .word EvaluateString                         ; VAL_STRING
    .word GetUserGraphic                         ; USR_STRING
    .word ReadChannel                         ; READ_CHANNEL
    .word Negate                         ; NEGATE
    .word GetCode                         ; CODE
    .word EvaluateString                         ; VAL
    .word GetLength                         ; LEN
    .word Sine                         ; SIN
    .word Cosine                         ; COS
    .word Tangent                         ; TAN
    .word ArcSine                         ; ASN
    .word ArcCosine                         ; ACS
    .word ArcTangent                         ; ATN
    .word Logarithm                         ; LN
    .word Exponential                         ; EXP
    .word WholePart                         ; INT
    .word SquareRoot                         ; SQR
    .word Sign                         ; SGN
    .word Absolute                         ; ABS
    .word Peek                         ; PEEK
    .word ReadPort                         ; IN
    .word CallMachineCode                         ; USR
    .word NumberToString                         ; STR
    .word GetCharacter                         ; CHR
    .word Not                         ; NOT
    .word CopyNumber                         ; DUPLICATE
    .word Modulus                         ; MODULUS
    .word Jump                         ; JUMP
    .word PushLiteral                         ; NUMBER
    .word Loop                         ; LOOP
    .word LessThanZero                         ; LESS_ZERO
    .word GreaterThanZero                         ; GREATER_ZERO
    .word EndCalculation                         ; END
    .word GetArgument                         ; GET_ARGUMENT
    .word Truncate                         ; TRUNCATE
    .word RunOperationB                         ; DO_B
    .word ScaleByTen                         ; SCALE
    .word MakeFull                         ; FULL_FORM
    .word Series                         ; SERIES
    .word PushConstant                         ; ZERO to TEN
    .word Store                         ; STORE
    .word Recall                         ; RECALL

;; Does the operations after the call. `RST` <Restart28> goes here.
;; In: B = an operation for <CalcOp::DO_B>, or a count for <CalcOp::LOOP>
;; Out: HL = the last number on the calculator's stack; DE = the byte after it
;; Also: CALCULATE (SPECROM)
.proc RunCalculator
    CALL Join::SetPointers
    ;; Does it with HL and DE as they are.
    ;; Also: GEN_ENT_1 (SPECROM)
    WithoutStack:
    LD A,B
    LD [LoopCounter],A
    ;; Does it with the count as it is, too.
    ;; Also: GEN_ENT_2_ (SPECROM)
    WithoutCount:
    EXX
    EX [SP],HL
    EXX
    ;; Where each operation's routine returns to.
    ;; Also: RE_ENTRY (SPECROM)
    NextOperation:
    LD [CalculatorTop],DE
    EXX
    LD A,[HL]
    INC HL
    ;; Does the operation in A.
    ;; Also: SCAN_ENT (SPECROM)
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
    ;; Also: FIRST_3D (SPECROM)
    Plain:
    CP CalcOp::VAL_STRING
    JR NC,GetIndex

    ; HL = the first operand, DE = the second.
    EXX
    LD BC,-NUMBER_SIZE & $FFFF
    LD D,H
    LD E,L
    ADD HL,BC
    EXX
    ;; Also: DOUBLE_A (SPECROM)
    GetIndex:
    RLCA
    LD L,A
    ;; Also: ENT_TABLE (SPECROM)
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
    ;; The calculator's `DELETE`: the routines' DE, where the stack is to end, is the number to delete.
    ;; Also: DELETE (SPECROM)
    Drop:
    RET
.endproc

;; The calculator's `DO_B`: does the operation that was in B at the start.
;; Also: FP_CALC_2 (SPECROM)
.proc RunOperationB
    POP AF                              ; NextOperation
    LD A,[LoopCounter]
    EXX
    JR RunCalculator::Run
.endproc

;; Tests whether there is room for five more bytes.
;; Out: BC = 5
;; Errors: Out of memory
;; Also: TEST_5_SP (SPECROM)
.proc TestRoomForFive
    PUSH DE
    PUSH HL
    LD BC,NUMBER_SIZE
    CALL TestRoom
    POP HL
    POP DE
    RET
.endproc

;; Puts a number on the calculator's stack.
;; In: HL = the number
;; Out: HL = the byte after it
;; Also: STACK_NUM (SPECROM)
.proc PushNumber
    LD DE,[CalculatorTop]
    CALL CopyNumber
    LD [CalculatorTop],DE
    RET
.endproc

;; Copies a number. It is the calculator's `DUPLICATE`, too.
;; In: HL = the number; DE = where to
;; Out: HL, DE = the bytes after the two
;; Also: MOVE_FP (SPECROM)
.proc CopyNumber
    CALL TestRoomForFive
    LDIR
    RET
.endproc

;; The calculator's `NUMBER`: puts the number that follows on the calculator's stack.
;;
;; In its short form the first byte has the number of mantissa bytes, less 1, in bits 7 and 6, and the exponent less $50
;; in the others. If those are 0, the exponent less $50 is in the next byte. The mantissa's other bytes are 0.
;; Also: STK_DATA (SPECROM)
.proc PushLiteral
    LD H,D
    LD L,E
    ;; Does it for the number at HL', to DE.
    ;; Also: STK_CONST (SPECROM)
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
    ;; Also: FORM_EXP (SPECROM)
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
    ;; Also: STK_ZEROS (SPECROM)
    NextZero:
    DEC B
    RET Z
    LD [DE],A
    INC DE
    JR NextZero
.endproc

;; Skips numbers in the short form at HL'. They are written to the ROM, which does nothing.
;; In: A = the numbers to skip
;; Also: SKIP_CONS (SPECROM)
.proc SkipConstants
    AND A
    ;; Also: SKIP_NEXT (SPECROM)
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
;; Also: LOC_MEM (SPECROM)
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
;; Also: GET_MEM_0 (SPECROM)
.proc Recall
    PUSH DE
    LD HL,[CalculatorMemory]
    CALL GetCell
    CALL CopyNumber
    POP HL
    RET
.endproc

;; The calculator's constants: puts one of <Constants> on its stack.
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
;; Also: ST_MEM_0 (SPECROM)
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
;; Also: EXCHANGE (SPECROM)
.proc Exchange
    LD B,NUMBER_SIZE
    ;; Also: SWAP_BYTE (SPECROM)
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
.proc Series
    LD B,A
    CALL RunCalculator::WithoutStack    ; x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::STORE+0               ; memory 0 = 2x
    .byte CalcOp::DELETE
    .byte CalcOp::ZERO                  ; b = 0
    .byte CalcOp::STORE+2               ; memory 2 = 0, the b before
    ;; Also: G_LOOP (SPECROM)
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

;; The calculator's `ABS`.
;; Also: ABS (SPECROM)
.proc Absolute
    LD B,$FF
    JR Negate::SetSign
.endproc

;; The calculator's `NEGATE`.
;; Also: NEGATE (SPECROM)
.proc Negate
    CALL IsZero
    RET C
    LD B,0
    ;; Changes the sign of the number at HL, or with B = $FF makes it positive.
    ;; Also: NEG_TEST (SPECROM)
    SetSign:
    LD A,[HL]
    AND A
    JR Z,Whole
    INC HL
    LD A,B
    AND $80                             ; for ABS, it is negative first
    OR [HL]
    RLA
    CCF
    RRA
    LD [HL],A
    DEC HL
    RET
    ;; Also: INT_CASE (SPECROM)
    Whole:
    PUSH DE
    PUSH HL
    CALL GetWholeNumber
    POP HL
    LD A,B
    OR C
    CPL
    LD C,A
    CALL StorePositive::Store
    POP DE
    RET
.endproc

;; The calculator's `SGN`.
;; Also: SGN (SPECROM)
.proc Sign
    CALL IsZero
    RET C
    PUSH DE
    LD DE,1
    INC HL
    RL [HL]
    DEC HL
    SBC A,A
    LD C,A
    CALL StorePositive::Store
    POP DE
    RET
.endproc

;; The calculator's `IN`.
;; Errors: Integer out of range
;; Also: IN (SPECROM)
.proc ReadPort
    CALL GetWord
    IN A,[C]
    JR Peek::Push
.endproc

;; The calculator's `PEEK`.
;; Errors: Integer out of range
;; Also: PEEK (SPECROM)
.proc Peek
    CALL GetWord
    LD A,[BC]
    ;; Also: IN_PK_STK (SPECROM)
    Push:
    JP PushDigit::PushA
.endproc

;; The calculator's `USR`: calls a routine in machine code. Its value is what the routine leaves in BC.
;; Errors: Integer out of range
;; Also: USR_NO (SPECROM)
.proc CallMachineCode
    CALL GetWord
    LD HL,PushDigit::PushBc
    PUSH HL
    PUSH BC                             ; the routine
    RET
.endproc

;; The calculator's `USR_STRING`: the address of a user-defined graphic.
;; Errors: Invalid argument
;; Also: USR__S (SPECROM)
.proc GetUserGraphic
    CALL PopFive
    DEC BC
    LD A,B
    OR C
    JR NZ,BadArgument
    LD A,[DE]                           ; a letter, or the graphic itself
    CALL IsLetter
    JR C,Letter
    SUB FIRST_USER_GRAPHIC
    JR C,BadArgument
    CP 21
    JR NC,BadArgument
    INC A
    ;; Also: USR_RANGE (SPECROM)
    Letter:
    DEC A
    ADD A,A
    ADD A,A
    ADD A,A
    CP 21*8                             ; only from A to U
    JR NC,BadArgument
    LD BC,[UserGraphics]
    ADD A,C
    LD C,A
    JR NC,Push
    INC B
    ;; Also: USR_STACK (SPECROM)
    Push:
    JP PushDigit::PushBc
    ;; Also: REPORT_A (SPECROM)
    BadArgument:
    RST $08
    .byte ErrorCode::INVALID_ARGUMENT
.endproc

;; Tests whether a number is 0.
;; In: HL = the number
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: TEST_ZERO (SPECROM)
.proc IsZero
    PUSH HL
    PUSH BC
    LD B,A
    LD A,[HL]
    INC HL
    OR [HL]
    INC HL
    OR [HL]
    INC HL
    OR [HL]
    LD A,B
    POP BC
    POP HL
    RET NZ
    SCF
    RET
.endproc

;; The calculator's `GREATER_ZERO`: 1 if a number is above 0, or 0.
;; Also: GREATER_0 (SPECROM)
.proc GreaterThanZero
    CALL IsZero
    RET C
    LD A,$FF
    JR LessThanZero::TestSign
.endproc

;; The calculator's `NOT`: 1 if a number is 0, or 0.
;; Also: NOT (SPECROM)
.proc Not
    CALL IsZero
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `LESS_ZERO`: 1 if a number is below 0, or 0.
;; Also: LESS_0 (SPECROM)
.proc LessThanZero
    XOR A
    ;; Also: SIGN_TO_C (SPECROM)
    TestSign:
    INC HL
    XOR [HL]
    DEC HL
    RLCA
    ;; Stores the number 1 at HL if carry is set, or 0.
    ;; Keeps: HL
    ;; Also: FP_0_1 (SPECROM)
    StoreTruth:
    PUSH HL
    LD A,0
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    RLA
    LD [HL],A
    RRA
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    POP HL
    RET
.endproc

;; The calculator's `OR`: 1 if the second number isn't 0, or else the first number.
;; Also: OR (SPECROM)
.proc Or
    EX DE,HL
    CALL IsZero
    EX DE,HL
    RET C
    SCF
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `AND`: 0 if the second number is 0, or else the first number.
;; Also: NO___NO (SPECROM)
.proc AndNumber
    EX DE,HL
    CALL IsZero
    EX DE,HL
    RET NC
    AND A
    JR LessThanZero::StoreTruth
.endproc

;; The calculator's `STRING_AND`: an empty string if the number is 0, or else the string.
;; Also: STR___NO (SPECROM)
.proc AndString
    EX DE,HL
    CALL IsZero
    EX DE,HL
    RET NC
    PUSH DE                             ; its length, before the number
    DEC DE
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
    ;; Also: EX_OR_NOT (SPECROM)
    TestExchange:
    RRCA
    JR NC,TestStrings                   ; >= and < exchange the operands
    PUSH AF
    PUSH HL
    CALL Exchange
    POP DE
    EX DE,HL
    POP AF
    ;; Also: NU_OR_STR (SPECROM)
    TestStrings:
    BIT 2,A
    JR NZ,Strings
    RRCA                                ; carry = set for <> and =
    PUSH AF
    CALL Subtract
    JR TestResult
    ;; Also: STRINGS (SPECROM)
    Strings:
    RRCA
    PUSH AF                             ; carry = set for <> and =
    CALL PopFive
    PUSH DE                             ; DE and BC = the second one
    PUSH BC
    CALL PopFive                        ; DE and BC = the first one
    POP HL
    ;; Also: BYTE_COMP (SPECROM)
    NextCharacter:
    LD A,H
    OR L
    EX [SP],HL                          ; HL = the second one's text
    LD A,B
    JR NZ,CompareCharacter              ; the second one has more
    OR C
    ;; Also: SECND_LOW (SPECROM)
    TestLonger:
    POP BC
    JR Z,Same
    POP AF
    CCF
    JR PushZero
    ;; Also: BOTH_NULL (SPECROM)
    Same:
    POP AF                              ; a 0 with carry set is a 1 below
    JR PushZero
    ;; Also: SEC_PLUS (SPECROM)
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
    ;; Also: FRST_LESS (SPECROM)
    FirstIsLess:
    POP BC
    POP AF
    AND A
    ;; Also: STR_TEST (SPECROM)
    PushZero:
    PUSH AF
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    ;; Also: END_TESTS (SPECROM)
    TestResult:
    POP AF
    PUSH AF
    CALL C,Not                          ; is it 0?
    POP AF
    PUSH AF
    CALL NC,GreaterThanZero             ; is it above 0?
    POP AF
    RRCA                                ; carry = clear for <=, >= and <>
    CALL NC,Not
    RET
.endproc

;; The calculator's `JOIN`: makes a string of two.
;; Errors: Out of memory
;; Also: STRS_ADD (SPECROM)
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
    ;; Also: OTHER_STR (SPECROM)
    Second:
    POP BC
    POP HL
    LD A,B
    OR C
    JR Z,SetPointers
    LDIR
    ;; Gets the calculator's HL and DE.
    ;; Also: STK_PNTRS (SPECROM)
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
;; Also: CHR_S (SPECROM)
.proc GetCharacter
    CALL GetDigitsOfPower::PopByte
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
    OutOfRange:
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc

;; The calculator's `VAL` and `VAL_STRING`: the value of the expression in a string.
;; In: B = which of the two
;; Errors: Nonsense in BASIC, and those of the expression
;; Also: VAL (SPECROM)
.proc EvaluateString
    LD HL,[TextPointer]
    PUSH HL
    LD A,B
    ADD A,$100-CalcOp::VAL
    SBC A,A                             ; $FF for VAL, 0 for VAL$
    PUSH AF
    CALL PopFive
    PUSH DE
    INC BC                              ; room for an ENTER
    RST $30
    POP HL
    LD [TextPointer],DE
    PUSH DE
    LDIR
    EX DE,HL
    DEC HL
    LD [HL],Control::ENTER
    RES RUNNING,[IY+Flags-ErrorNumber]  ; checks it first
    CALL Evaluate
    RST $18
    CP Control::ENTER
    JR NZ,Error
    POP HL
    POP AF
    XOR [IY+Flags-ErrorNumber]          ; its type has to be the right one
    AND 1<<IS_NUMBER
    ;; Also: V_RPORT_C (SPECROM)
    Error:
    JP NZ,GetNumber::Nonsense
    LD [TextPointer],HL
    SET RUNNING,[IY+Flags-ErrorNumber]
    CALL Evaluate
    POP HL
    LD [TextPointer],HL
    JR Join::SetPointers
.endproc

;; The calculator's `STR`: prints the number to a string.
;;
;; The workspace's channel puts what is printed at the cursor.
;; Also: STR_S (SPECROM)
.proc NumberToString
    LD BC,1
    RST $30
    LD [Cursor],HL
    PUSH HL
    LD HL,[CurrentChannel]
    PUSH HL
    LD A,WORKSPACE_STREAM
    CALL OpenChannel
    CALL PrintNumber
    POP HL
    CALL OpenChannel::SetChannel
    POP DE
    LD HL,[Cursor]                      ; it is after the text now
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    CALL PushPart::PushString
    EX DE,HL
    RET
.endproc

;; The calculator's `READ_CHANNEL`: a character from a stream, or an empty string if there is none.
;; Errors: Integer out of range, Invalid stream
;; Also: READ_IN (SPECROM)
.proc ReadChannel
    CALL GetByte
    CP STREAMS
    JP NC,GetWord::OutOfRange
    LD HL,[CurrentChannel]
    PUSH HL
    CALL OpenChannel
    CALL ReadCharacter
    LD BC,0
    JR NC,Push
    INC C
    RST $30
    LD [DE],A
    ;; Also: RISTORE (SPECROM)
    Push:
    CALL PushPart::PushString
    POP HL
    CALL OpenChannel::SetChannel
    JP Join::SetPointers
.endproc

;; The calculator's `CODE`: a string's first character, or 0.
;; Also: CODE (SPECROM)
.proc GetCode
    CALL PopFive
    LD A,B
    OR C
    JR Z,Push
    LD A,[DE]
    ;; Also: STK_CODE (SPECROM)
    Push:
    JP PushDigit::PushA
.endproc

;; The calculator's `LEN`.
;; Also: LEN (SPECROM)
.proc GetLength
    CALL PopFive
    JP PushDigit::PushBc
.endproc

;; The calculator's `LOOP`: jumps unless the count comes to 0.
;; Also: DEC_JR_NZ (SPECROM)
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
;; Also: JUMP (SPECROM)
.proc Jump
    EXX
    ;; Also: JUMP_2 (SPECROM)
    Add:
    LD E,[HL]
    LD A,E
    RLA
    SBC A,A
    LD D,A
    ADD HL,DE
    EXX
    RET
.endproc

;; The calculator's `JUMP_TRUE`: jumps if a number isn't 0. It has to be a whole number.
;; Also: JUMP_TRUE (SPECROM)
.proc JumpIfTrue
    INC DE
    INC DE
    LD A,[DE]                           ; its low byte
    DEC DE
    DEC DE
    AND A
    JR NZ,Jump
    EXX
    INC HL                              ; past the distance
    EXX
    RET
.endproc

;; The calculator's `END`: goes on after the operations.
;; Also: END_CALC (SPECROM)
.proc EndCalculation
    POP AF                              ; NextOperation
    EXX
    EX [SP],HL
    EXX
    RET
.endproc
