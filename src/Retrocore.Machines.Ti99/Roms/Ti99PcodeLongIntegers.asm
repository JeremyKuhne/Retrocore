; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: long integers.

;; LONGOPS: long integers.
.scope LongOpsCode

.using LongOpsSegments

;; Where <LongOpsCode> starts.
SegmentStart:
    SegmentHeader "LONGOPS ", RelocationListEnd - GROM_HOLE, 0, 0

;; FWRITEDEC: writes a long integer to a file.
.proc WriteLong
    ; PROCEDURE WriteLong(File: ^FileInformation; Number: long; Width: INTEGER)
    File = 33    ; ^FileInformation: the file
    Number = 23  ; long: the integer, in this word and the nine after it
    Width = 22   ; INTEGER: the least characters
    Text = 1     ; STRING[40]: its text

    ProcedureHeader Exit, 21

    ; Text := STR(Number)
    LLA   Number
    LDM   10
    LDCI  10
    LLA   Text
    LDCI  38
    LDCI  12
    CXG   LONGOPS, LongOps::DECOPS

    ; IF Width < LENGTH(Text) THEN
    LDL   Width
    LLA   Text
    LDCI  0
    LDB
    GEQI
    TJP   EndWidth

    ; Width := LENGTH(Text)
    LLA   Text
    LDCI  0
    LDB
    STL   Width

    EndWidth:
    ; WriteString(File, Text, Width)
    LDL   File
    LLA   Text
    LDCN
    LDL   Width
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   33
.endproc

;; FREADDEC: reads a long integer from a file.
.proc ReadLong
    ; PROCEDURE ReadLong(File: ^FileInformation; Number: WORD; Words: INTEGER)
    File = 33       ; ^FileInformation: the file
    Number = 32     ; WORD: gets it
    Words = 31      ; INTEGER: its words, from 2 to 10
    IsNegative = 1  ; BOOLEAN: there was a minus sign
    Digit = 2       ; INTEGER: the digit
    Place = 3       ; INTEGER: the place in the text
    Text = 4        ; STRING[50]: the text
    Value = 30      ; ^long: the same as Number

    ProcedureHeader Exit, 30

    ; IF ReadInteger(File, Text) THEN
    LDCI  0
    LDL   File
    LLA   Text
    CXG   OSUTIL, OsUtilities::READ_INTEGER
    FJPL  Exit

    ; Value := Number
    LDL   Number
    STL   Value
    LDL   Words
    UJP   SelectWords

    Case2:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   2
    UJP   EndSelectWords

    Case3:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  3
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   3
    UJP   EndSelectWords

    Case4:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  4
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   4
    UJP   EndSelectWords

    Case5:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  5
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   5
    UJP   EndSelectWords

    Case6:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  6
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   6
    UJP   EndSelectWords

    Case7:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  7
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   7
    UJP   EndSelectWords

    Case8:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   8
    UJP   EndSelectWords

    Case9:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  9
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   9
    UJP   EndSelectWords

    Case10:
    ; Value^ := LONG(0)
    LDL   Value
    LDCI  0
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  10
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   10
    UJP   EndSelectWords

    SelectWords:
    ; CASE Words OF
    XJP   ReadLongCases

    EndSelectWords:
    ; IsNegative := FALSE
    LDCI  0
    STL   IsNegative

    ; IF Text[1] IN ['+', '-'] THEN
    LLA   Text
    LDCI  1
    LDB
    LDC   ReadLongSet, 3
    LDCI  3
    INN
    FJP   ElseText

    ; IsNegative := Text[1] = '-'
    LLA   Text
    LDCI  1
    LDB
    LDCI  '-'
    EQUI
    STL   IsNegative

    ; Place := 2
    LDCI  2
    STL   Place
    UJP   EndText

    ElseText:
    ; Place := 1
    LDCI  1
    STL   Place

    EndText:
    ; WHILE Place <= LENGTH(Text) DO
    LDL   Place
    LLA   Text
    LDCI  0
    LDB
    LEQI
    FJPL  Exit

    ; Digit := Text[Place] - '0'
    LLA   Text
    LDL   Place
    LDB
    LDCI  '0'
    SBI
    STL   Digit

    ; IF IsNegative THEN
    LDL   IsNegative
    FJP   EndIsNegative

    ; Digit := -Digit
    LDL   Digit
    NGI
    STL   Digit

    EndIsNegative:
    ; Value := Number
    LDL   Number
    STL   Value
    LDL   Words
    UJPL  SelectWords2

    Case2B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   2
    LDCI  2
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   2
    UJPL  EndSelectWords2

    Case3B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   3
    LDCI  3
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  3
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   3
    UJPL  EndSelectWords2

    Case4B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   4
    LDCI  4
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  4
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   4
    UJPL  EndSelectWords2

    Case5B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   5
    LDCI  5
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  5
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   5
    UJPL  EndSelectWords2

    Case6B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   6
    LDCI  6
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  6
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   6
    UJP   EndSelectWords2

    Case7B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   7
    LDCI  7
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  7
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   7
    UJP   EndSelectWords2

    Case8B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   8
    LDCI  8
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   8
    UJP   EndSelectWords2

    Case9B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   9
    LDCI  9
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  9
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   9
    UJP   EndSelectWords2

    Case10B:
    ; Value^ := (LONG(10) * Value^) + LONG(Digit)
    LDL   Value
    LDCI  10
    LDL   Value
    LDM   10
    LDCI  10
    LDCI  14
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  8
    CXG   LONGOPS, LongOps::DECOPS
    LDL   Digit
    LDCI  18
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  2
    CXG   LONGOPS, LongOps::DECOPS
    LDCI  10
    LDCI  0
    CXG   LONGOPS, LongOps::DECOPS
    STM   10
    UJP   EndSelectWords2

    SelectWords2:
    ; CASE Words OF
    XJP   ReadLongCases2

    EndSelectWords2:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndText

    Exit:
    RPU   33
.endproc

    .byte $00                  ; not used

;; The unit's initialization: the next unit's.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    ; ***.1()
    CXG   NEXT_UNIT, 1

    Exit:
    RPU   0
.endproc

;; The constants of <LongOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The parts of a CASE of <ReadLong>, from the first value to the last one.
ReadLongCases:
    .dbyt 2, 10
    CaseEntry ReadLong::Case2, ReadLong::EndSelectWords      ; 2
    CaseEntry ReadLong::Case3, ReadLong::EndSelectWords      ; 3
    CaseEntry ReadLong::Case4, ReadLong::EndSelectWords      ; 4
    CaseEntry ReadLong::Case5, ReadLong::EndSelectWords      ; 5
    CaseEntry ReadLong::Case6, ReadLong::EndSelectWords      ; 6
    CaseEntry ReadLong::Case7, ReadLong::EndSelectWords      ; 7
    CaseEntry ReadLong::Case8, ReadLong::EndSelectWords      ; 8
    CaseEntry ReadLong::Case9, ReadLong::EndSelectWords      ; 9
    CaseEntry ReadLong::Case10, ReadLong::EndSelectWords     ; 10

;; A set of <ReadLong>.
ReadLongSet:
    .dbyt $0000, $0000, $2800

;; The parts of a CASE of <ReadLong>, from the first value to the last one.
ReadLongCases2:
    .dbyt 2, 10
    CaseEntry ReadLong::Case2B, ReadLong::EndSelectWords2    ; 2
    CaseEntry ReadLong::Case3B, ReadLong::EndSelectWords2    ; 3
    CaseEntry ReadLong::Case4B, ReadLong::EndSelectWords2    ; 4
    CaseEntry ReadLong::Case5B, ReadLong::EndSelectWords2    ; 5
    CaseEntry ReadLong::Case6B, ReadLong::EndSelectWords2    ; 6
    CaseEntry ReadLong::Case7B, ReadLong::EndSelectWords2    ; 7
    CaseEntry ReadLong::Case8B, ReadLong::EndSelectWords2    ; 8
    CaseEntry ReadLong::Case9B, ReadLong::EndSelectWords2    ; 9
    CaseEntry ReadLong::Case10B, ReadLong::EndSelectWords2   ; 10
    .dbyt $0000 ; not used

    ; The machine code: -1 for its data size says so.
    .dbyt -1 & $FFFF

.cpu Tms9900
; Its addresses count from the start of the segment.
.logicalorg $262

;; Does an operation on long integers. The p-code calls it with the operation's code on top of the stack, over its
;; operands. A long integer is a word with how many words it has, and under it the words in two's complement, the most
;; significant first.
;;
;; In: R10 = the stack, with a <LongOperation> and what it takes; R11 = the return address
;; Out: R10 = the stack, with the result
;; Uses: R1
.proc DECOPS
    b    @DoOperation
.endproc

;; The routines' workspaces and entries, in <LongOperation>'s order. Each entry is a pair for BLWP.
LongOperations:
    .dbyt AdjustLong
    .dbyt AddLong
    .dbyt SubtractLong
    .dbyt NegateLong
    .dbyt MultiplyDivide
    .dbyt MultiplyDivide
    .dbyt LongToText
    .dbyt LowerToLong
    .dbyt CompareLong
    .dbyt IntegerToLong
    .dbyt LongToInteger

;; Where <CompareLong> goes on, in <LongComparison>'s order.
Comparisons:
    .dbyt LessThan
    .dbyt LessOrEqual
    .dbyt GreaterOrEqual
    .dbyt GreaterThan
    .dbyt NotEqual
    .dbyt AreEqual

;; Each bit's mask, from the least significant one.
BitTable:
    .dbyt $0001, $0002, $0004, $0008, $0010, $0020, $0040, $0080
    .dbyt $0100, $0200, $0400, $0800, $1000, $2000, $4000, $8000

;; What fills up a negative number.
AllOnes:
    .dbyt $FFFF

;; All bits but the sign.
AllButSign:
    .dbyt $7FFF

;; How many words a long integer from an integer has.
One:
    .dbyt 1

;; <MultiplyOrDivide>: what is left of the dividend, without its length.
Remainder:
    .res RESULT_WORDS * 2

;; How many words the dividend and the divisor have, after making them equally long.
DivideLength:
    .dbyt 0

;; The address of the dividend's length on the stack.
DividendPlace:
    .dbyt 0

;; Zeros, for the words that the divisor gets more.
BeforeOperand:
    .res 9 * 2

;; A copy of the operand that was on top of the stack, with its length: the factor or the divisor.
SecondOperand:
    .res 21 * 2

;; The sign of a negative number's text.
MinusSign:
    .byte '-'

;; The digit that a text of more than one doesn't start with.
ZeroDigit:
    .byte '0'

;; The address of the second operand's length, after its leading zeros are gone.
OperandPlace:
    .dbyt 0

;; The product or the quotient, without its length.
Result:
    .res RESULT_WORDS * 2

;; 1 while an operation uses <AdjustLong> or <NegateLong> as a subroutine, which then return with B *R11 instead of
;; RTWP.
Nested:
    .dbyt 0

;; The address of <Remainder>'s last word.
RemainderEnd:
    .dbyt 0

;; The address of the divisor's last word.
DivisorEnd:
    .dbyt 0

;; An address or a number that an operation keeps.
Kept:
    .dbyt 0

;; The operation's code.
Operation:
    .dbyt 0

;; The caller's R11.
ReturnAddress:
    .dbyt 0

;; The caller's R10 for the operations, which have a workspace of their own.
StackPointer:
    .dbyt 0

;; <LongToText>'s decimal digits, one in each word, the least significant one in the last word.
Digits:
    .res DIGITS * 2

;; How many words the first factor has.
FirstLength:
    .dbyt 0

;; Not 0 if the operand on top of the stack is negative.
SecondSign:
    .dbyt 0

;; Not 0 if the operand under it is negative.
FirstSign:
    .dbyt 0

;; The address of the first operand's last word, where a result ends too.
FirstEnd:
    .dbyt 0

;; The operations' workspace.
OperationWs:
    .res 16 * 2

;; A number too large.
OverflowError:
    .dbyt ExecutionError::INTEGER_OVERFLOW

;; A division by zero.
DivideError:
    .dbyt ExecutionError::DIVIDE_BY_ZERO

;; A text too long.
LengthError:
    .dbyt ExecutionError::STRING_OVERFLOW

;; The rest of <DECOPS>.
.proc DoOperation

    ;; The rest of <DECOPS>.
    Start:
    mov  R11, @ReturnAddress
    mov  *R10+, R1
    mov  R1, @Operation
    mov  @LongOperations(R1), R1

    ; No subroutine of another operation, and no error.
    clr  @Nested
    clr  @PendingError
    mov  R10, @StackPointer
    blwp *R1
    mov  @StackPointer, R10
    mov  @ReturnAddress, R11

    ; An error is the interpreter's to report, and it doesn't come back.
    mov  @PendingError, R1
    jeq  EndOperation
    mov  @Interpreter::ExecutionErrorEntry, R1
    bl   *R1
.endproc

;; The execution error, or 0: the word after the call, which the interpreter takes.
PendingError:
    .dbyt 0

;; The end of <DECOPS> without an error.
.proc EndOperation
    b    *R11
.endproc

;; <LongOperation::NEGATE>: a long integer becomes its negative.
NegateLong:
    .dbyt OperationWs
    .dbyt Negate

;; <NegateLong>'s code, which <Nested> 1 makes a subroutine.
;;
;; In: StackPointer = the long integer
;; Uses: R0, R1, R5, R7, R10
.proc Negate
    mov  @StackPointer, R10
    mov  *R10+, R0
    mov  R0, R5

    ; All words inverted.
    mov  R5, R7
    sla  R7, 1

    NextWord:
    inv  *R10+
    dec  R0
    jgt  NextWord

    ; Then 1 more, from the last word up while there is a carry.
    li   R1, 1

    Carry:
    dect R10
    dect R7
    a    R1, *R10
    jnc  Added
    dec  R5
    jeq  Added
    jmp  Carry

    Added:
    ; Back to the length.
    s    R7, R10
    dect R10
    mov  R10, @StackPointer
    dec  @Nested
    jne  Return
    b    *R11

    Return:
    rtwp
.endproc

;; <LongOperation::TO_INTEGER>: a long integer becomes an integer.
LongToInteger:
    .dbyt OperationWs
    .dbyt ToInteger

;; <LongToInteger>'s code: <AdjustLong> to one word.
.proc ToInteger
    mov  @StackPointer, R10
    dect R10
    mov  @One, *R10
    dect @StackPointer
    b    @Adjust
.endproc

;; <LongOperation::FROM_INTEGER>: an integer becomes a long integer of one word.
IntegerToLong:
    .dbyt OperationWs
    .dbyt FromInteger

;; <IntegerToLong>'s code.
.proc FromInteger
    mov  @StackPointer, R10
    dect R10
    mov  @One, *R10
    mov  R10, @StackPointer
    rtwp
.endproc

;; <LongOperation::FROM_LOWER_INTEGER>: an integer under a long integer becomes a long integer of one word.
LowerToLong:
    .dbyt OperationWs
    .dbyt FromLowerInteger

;; <LowerToLong>'s code.
.proc FromLowerInteger
    mov  @StackPointer, R10

    ; The long integer and its length go down by a word, for the integer's length.
    mov  *R10, R1
    inc  R1

    NextWord:
    mov  *R10, @-2(R10)
    inct R10
    dec  R1
    jgt  NextWord
    dect R10
    mov  @One, *R10
    dect @StackPointer
    rtwp
.endproc

;; <LongOperation::COMPARE>: a <LongComparison> of two long integers, the lower one with the upper one.
CompareLong:
    .dbyt OperationWs
    .dbyt Compare

;; <CompareLong>'s code. It makes the shorter one as long as the other.
.proc Compare
    mov  @StackPointer, R10

    ; The comparison, in bytes.
    mov  *R10+, R4
    sla  R4, 1
    mov  R10, @StackPointer

    ; The upper one's length, and the lower one's.
    mov  *R10+, R1
    a    R1, R10
    a    R1, R10
    mov  *R10, R2
    c    R2, R1
    jeq  SameLength
    jlt  LowerShorter
    bl   @ExtendUpper

    SameLength:
    ; The comparisons start at 8, which this address leaves out.
    mov  @StackPointer, R10
    mov  @Comparisons - LongComparison::LESS * 2(R4), R4
    b    *R4

    LowerShorter:
    bl   @ExtendLower
    jmp  SameLength
.endproc

;; The two numbers of the same length on the stack.
;;
;; In: StackPointer = the numbers
;; Out: R0 = how many words each has; R1 = the upper one's first word; R5 = where the result goes: the lower one's last
;;   word; R10 = the lower one's first word
.proc FindOperands
    mov  @StackPointer, R10
    mov  *R10+, R0
    mov  R10, R1
    a    R0, R10
    a    R0, R10
    mov  R10, R5
    a    R0, R5
    a    R0, R5
    inct R10
    b    *R11
.endproc

;; Compares words without a sign, up to the first that differ. The flags are those of comparing these two, or equal.
;;
;; In: R0 = how many; R1 = the upper number's; R10 = the lower number's
.proc CompareRest
    c    *R10+, *R1+
    jne  CompareRest+8
    dec  R0
    jgt  CompareRest
    b    *R11
.endproc

;; The end of a comparison that holds.
;;
;; In: R5 = where the result goes
.proc PushTrue
    mov  @One, *R5
    mov  R5, @StackPointer
    rtwp
.endproc

;; The end of a comparison that doesn't hold.
;;
;; In: R5 = where the result goes
.proc PushFalse
    clr  *R5
    mov  R5, @StackPointer
    rtwp
.endproc

;; <LongComparison::LESS>. The first words are compared with their signs, the others without.
.proc LessThan
    bl   @FindOperands
    c    *R10+, *R1+
    jlt  True
    jgt  False
    dec  R0
    jeq  False
    bl   @CompareRest
    jeq  False
    jh   False

    True:
    b    @PushTrue

    False:
    b    @PushFalse
.endproc

;; <LongComparison::LESS_OR_EQUAL>.
.proc LessOrEqual
    bl   @FindOperands
    c    *R10+, *R1+
    jlt  True
    jgt  False
    dec  R0
    jeq  True
    bl   @CompareRest
    jeq  True
    jh   False

    True:
    b    @PushTrue

    False:
    b    @PushFalse
.endproc

;; <LongComparison::GREATER_OR_EQUAL>.
.proc GreaterOrEqual
    bl   @FindOperands
    c    *R10+, *R1+
    jlt  False
    jgt  True
    dec  R0
    jeq  True
    bl   @CompareRest
    jeq  True
    jl   False

    True:
    b    @PushTrue

    False:
    b    @PushFalse
.endproc

;; <LongComparison::GREATER>.
.proc GreaterThan
    bl   @FindOperands
    c    *R10+, *R1+
    jgt  True
    jlt  False
    dec  R0
    jeq  False
    bl   @CompareRest
    jeq  False
    jl   False

    True:
    b    @PushTrue

    False:
    b    @PushFalse
.endproc

;; <LongComparison::NOT_EQUAL>.
.proc NotEqual
    bl   @FindOperands

    NextWord:
    c    *R10+, *R1+
    jne  True
    dec  R0
    jgt  NextWord
    b    @PushFalse

    True:
    b    @PushTrue
.endproc

;; <LongComparison::EQUAL>.
.proc AreEqual
    bl   @FindOperands

    NextWord:
    c    *R10+, *R1+
    jne  False
    dec  R0
    jgt  NextWord
    b    @PushTrue

    False:
    b    @PushFalse
.endproc

;; <LongOperation::ADJUST>: a long integer gets a number of words, and loses its length.
AdjustLong:
    .dbyt OperationWs
    .dbyt Adjust

;; <AdjustLong>'s code. With <Nested> 1 it is a subroutine, and the long integer has a length again.
;;
;; In: StackPointer = how many words, and the long integer
;; Uses: R0, R1, R2, R3, R10
.proc Adjust
    mov  @StackPointer, R10
    mov  *R10+, R0
    mov  R0, R2
    mov  *R10+, R1

    ; How many words more.
    s    R1, R0
    jeq  Adjusted
    jlt  Shorter

    ; More: with the sign.
    clr  R1
    c    *R10, R1
    jgt  Extend
    jeq  Extend
    li   R1, $FFFF

    Extend:
    dect R10
    mov  R1, *R10
    dec  R0
    jgt  Extend
    jmp  Adjusted

    Shorter:
    neg  R0

    ; Fewer: the words that go have to be the sign. That the next word has the same sign isn't looked at, so 32768 in
    ; two words becomes -32768 in one.
    clr  R1
    c    *R10, R1
    jeq  NextPositive

    NextNegative:
    mov  *R10+, R3
    ci   R3, $FFFF
    jeq  IsNegative
    mov  @OverflowError, @PendingError
    rtwp

    IsNegative:
    dec  R0
    jgt  NextNegative
    jmp  Adjusted

    NextPositive:
    mov  *R10+, R3
    jeq  IsPositive
    mov  @OverflowError, @PendingError
    rtwp

    IsPositive:
    dec  R0
    jgt  NextPositive

    Adjusted:
    mov  R10, @StackPointer
    dec  @Nested
    jne  Return
    dect R10
    mov  R2, *R10
    mov  R10, @StackPointer
    b    *R11

    Return:
    rtwp
.endproc

;; <LongOperation::ADD>: the sum of two long integers. No sum is too large here, not even one of more than 36 digits.
AddLong:
    .dbyt OperationWs
    .dbyt Add

;; <AddLong>'s code.
.proc Add
    bl   @PrepareOperands

    ; The sum replaces the lower number, from the last word up. R7 has the carry of adding a carry.
    clr  R7

    NextWord:
    a    *R1, *R10
    jnc  NoCarry

    Carry:
    dec  R0
    jeq  LastCarry
    dect R10
    inc  *R10
    stst R7
    dect R1
    jmp  NextWord

    NoCarry:
    andi R7, STATUS_CARRY
    jne  Carry
    dect R1
    dect R10
    dec  R0
    jgt  NextWord
    jmp  NoLastCarry

    LastCarry:
    ; A carry out of the first word: one word more, before the number.
    ai   R10, -4
    mov  @2(R10), *R10
    inc  *R10
    c    @SecondSign, R0
    jne  SecondNegative
    c    @SecondSign, @FirstSign
    jne  Zero
    mov  @One, @2(R10)
    jmp  Done

    SecondNegative:
    ; Both negative: the sum is.
    c    @FirstSign, R0
    jeq  Zero
    mov  @AllOnes, @2(R10)
    jmp  Done

    Zero:
    mov  R0, @2(R10)

    Done:
    mov  R10, @StackPointer
    rtwp

    NoLastCarry:
    ; Two positive numbers with a negative sum: one word more, with 0.
    mov  @2(R10), R1
    jlt  Negative
    jmp  Done

    Negative:
    c    @SecondSign, R0
    jne  Done
    c    @FirstSign, @SecondSign
    jne  Done
    dect R10
    mov  @2(R10), *R10
    inc  *R10
    mov  R0, @2(R10)
    jmp  Done
.endproc

;; Makes two long integers equally long, and finds their ends and signs.
;;
;; In: StackPointer = the numbers; R11 = the return address
;; Out: R0 = how many words each has; R1 = the upper one's last word; R10 = the lower one's last word; SecondSign = the
;;   upper one's sign bit; FirstSign = the lower one's
;; Uses: R2, R3, R5, R7, R8, R9
.proc PrepareOperands
    mov  @StackPointer, R10
    mov  R11, R9
    clr  @SecondSign
    clr  @FirstSign
    mov  *R10+, R1
    a    R1, R10
    a    R1, R10
    mov  *R10, R2
    c    R2, R1
    jeq  SameLength
    jgt  UpperShorter
    bl   @ExtendLower
    jmp  SameLength

    UpperShorter:
    bl   @ExtendUpper

    SameLength:
    mov  @StackPointer, R10
    mov  *R10+, R0
    a    R0, R10
    a    R0, R10
    mov  *R10, R1
    mov  @2(R10), @FirstSign
    a    R1, R10
    a    R1, R10
    mov  @StackPointer, R1
    mov  *R1, R2
    mov  @2(R1), @SecondSign
    a    R2, R1
    a    R2, R1
    szc  @AllButSign, @SecondSign
    szc  @AllButSign, @FirstSign
    b    *R9
.endproc

;; Gives the upper long integer as many words as the lower one has.
;;
;; In: R2 = the lower one's length; StackPointer = the numbers
;; Out: StackPointer = the numbers
;; Uses: R0, R1, R3, R8, R10
.proc ExtendUpper
    mov  R11, R8
    mov  @StackPointer, R10
    dect R10
    mov  R2, *R10
    mov  R10, @StackPointer
    inc  @Nested
    bl   @Adjust
    b    *R8
.endproc

;; Gives the lower long integer as many words as the upper one has, which goes down to make room.
;;
;; In: R1 = the upper one's length; R2 = the lower one's; R10 = the lower one; StackPointer = the numbers
;; Out: StackPointer = the numbers
;; Uses: R0, R1, R2, R3, R5, R7, R8, R10
.proc ExtendLower
    mov  R11, R7
    mov  R10, R8
    mov  @StackPointer, R10
    mov  *R10, R0

    ; The length goes along.
    mov  R0, R5
    inc  R0
    s    R2, R1
    sla  R1, 1
    mov  R10, R2
    s    R1, R10
    mov  R10, @Kept

    NextWord:
    mov  *R2+, *R10+
    dec  R0
    jgt  NextWord

    ; The new length on the lower one, for <Adjust>.
    mov  R8, R10
    dect R10
    mov  R5, *R10
    mov  R10, @StackPointer
    inc  @Nested
    bl   @Adjust
    mov  @Kept, @StackPointer
    b    *R7
.endproc

;; <LongOperation::SUBTRACT>: the lower one of two long integers minus the upper one.
SubtractLong:
    .dbyt OperationWs
    .dbyt Subtract

;; <SubtractLong>'s code. A negative number minus a positive one that has no room in the words gets no more words, so
;; -32768 - 1 in one word becomes 32767.
.proc Subtract
    bl   @PrepareOperands

    ; The difference replaces the lower number, from the last word up. R7 is 0 if taking a borrow borrowed.
    li   R7, STATUS_CARRY

    NextWord:
    s    *R1, *R10
    joc  NoBorrow

    Borrow:
    dec  R0
    jeq  LastBorrow
    dect R10
    dec  *R10
    stst R7
    dect R1
    jmp  NextWord

    NoBorrow:
    andi R7, STATUS_CARRY
    jeq  Borrow
    dect R1
    dect R10
    dec  R0
    jgt  NextWord
    jmp  Done

    LastBorrow:
    ; A borrow out of the first word: one word more, before the number.
    ai   R10, -4
    mov  @2(R10), *R10
    inc  *R10
    c    @SecondSign, @FirstSign
    jeq  SameSigns
    mov  R0, @2(R10)
    jmp  Done

    SameSigns:
    ; With the same signs the difference is negative.
    mov  @AllOnes, @2(R10)

    Done:
    mov  R10, @StackPointer
    rtwp
.endproc

;; <LongOperation::TO_STRING>: a long integer becomes a string.
LongToText:
    .dbyt OperationWs
    .dbyt ToText

;; <LongToText>'s code. It takes the greatest length, the string's address and the long integer.
.proc ToText
    mov  @StackPointer, R10
    mov  *R10+, @Kept
    mov  *R10+, R9
    mov  R9, R6

    ; After the length byte.
    inc  R9
    mov  *R10+, R8
    mov  *R10, *R10
    jgt  Positive
    jeq  Positive

    ; Negative: its sign, and the number without one.
    dect R10
    mov  R10, @StackPointer
    inc  @Nested
    bl   @Negate
    movb @MinusSign, *R9+
    inct R10

    Positive:
    ; The digits are doubled for every bit, and the bit added. R1 is the offset of the highest digit so far.
    li   R7, WORD_BITS
    li   R5, (DIGITS - 1) * 2
    li   R1, (DIGITS - 1) * 2
    li   R3, DIGITS
    li   R4, Digits

    ClearDigit:
    clr  *R4+
    dec  R3
    jgt  ClearDigit

    NextWord:
    mov  *R10+, R2

    NextBit:
    sla  R2, 1
    stst R11

    NextDigit:
    ; R11 has the carry from the digit before.
    mov  @Digits(R5), R3
    ci   R3, 4
    jgt  CarryOut
    andi R11, STATUS_CARRY
    jeq  NoCarry
    sla  R3, 1
    ori  R3, 1
    jmp  StoreDigit

    NoCarry:
    sla  R3, 1

    StoreDigit:
    mov  R3, @Digits(R5)
    c    R5, R1
    jeq  BitDone
    dect R5
    clr  R11
    jmp  NextDigit

    CarryOut:
    ; Two times 5 or more: 10 less, and a carry.
    ai   R3, 11
    andi R3, $0F
    andi R11, STATUS_CARRY
    jeq  NoCarryIn
    sla  R3, 1
    ori  R3, 1
    jmp  StoreLess

    NoCarryIn:
    sla  R3, 1

    StoreLess:
    mov  R3, @Digits(R5)

    ; A carry out of the highest digit makes a new one.
    c    R5, R1
    jne  DigitDone
    dect R1
    dect R5
    inc  @Digits(R5)
    jmp  BitDone

    DigitDone:
    dect R5
    li   R11, STATUS_CARRY
    b    @NextDigit

    BitDone:
    li   R5, (DIGITS - 1) * 2
    dec  R7
    jgt  NextBit
    li   R7, WORD_BITS
    dec  R8
    jgt  NextWord

    ; How many digits there are.
    li   R0, DIGITS * 2
    s    R1, R0
    srl  R0, 1
    c    R0, @Kept
    jeq  Fits
    jlt  Fits
    mov  @LengthError, @PendingError
    rtwp

    Fits:
    mov  R1, R3

    NextCharacter:
    mov  @Digits(R3), R4
    ai   R4, '0'
    swpb R4
    movb R4, *R9+
    inct R3
    ci   R3, DIGITS * 2
    jlt  NextCharacter

    ; The length, and 1 more for a sign.
    swpb R0
    movb R0, *R6
    cb   @1(R6), @MinusSign
    jne  NoSign
    li   R1, 1 << 8
    ab   R1, *R6

    NoSign:
    ; Leading zeros would go, but there aren't any: the highest digit came from a carry. The loop would count the first
    ; zero again and again.
    clr  R0
    movb *R6, R1
    srl  R1, 8
    ci   R1, 1
    jeq  Counted
    inc  R6
    mov  R6, R2

    CountZeros:
    cb   *R6, @ZeroDigit
    jne  Counted
    inc  R0
    dec  R1
    jgt  CountZeros

    Counted:
    ci   R0, 0
    jeq  Done
    movb @-1(R2), R3
    srl  R3, 8
    swpb R0
    sb   R0, @-1(R2)
    srl  R0, 8
    s    R0, R3

    MoveCharacter:
    movb *R6+, *R2+
    dec  R3
    jgt  MoveCharacter

    Done:
    mov  R10, @StackPointer
    rtwp
.endproc

;; <LongOperation::MULTIPLY> and <LongOperation::DIVIDE>.
MultiplyDivide:
    .dbyt OperationWs
    .dbyt MultiplyOrDivide

;; <MultiplyDivide>'s code. It works with the numbers without their signs. A sum's carry may
;; not go over ten words.
.proc MultiplyOrDivide
    mov  @StackPointer, R10
    clr  @SecondSign
    clr  @FirstSign
    mov  @2(R10), R0
    jeq  SecondPositive
    jgt  SecondPositive
    inc  @SecondSign
    inc  @Nested
    bl   @Negate

    SecondPositive:
    li   R1, BeforeOperand
    li   R2, (MinusSign - BeforeOperand) / 2

    ClearWord:
    clr  *R1+
    dec  R2
    jgt  ClearWord

    ; A copy of the second number, with its length.
    li   R1, SecondOperand
    mov  *R10, R0
    inc  R0

    CopyWord:
    mov  *R10+, *R1+
    dec  R0
    jgt  CopyWord
    mov  R10, R0
    a    *R10, R0
    a    *R10, R0
    mov  R0, @FirstEnd
    mov  @2(R10), R0
    jgt  FirstPositive
    jeq  FirstPositive
    inc  @FirstSign
    inc  @Nested
    mov  R10, @StackPointer
    bl   @Negate

    FirstPositive:
    ; The leading words that are 0 go: first the second number's.
    clr  R2
    li   R1, SecondOperand
    mov  *R1, R5
    mov  *R1+, R0

    SkipSecond:
    mov  *R1+, R3
    jne  SecondFound
    inc  R2
    dec  R0
    jgt  SkipSecond
    b    @SecondIsZero

    SecondFound:
    ai   R1, -4
    s    R2, R5
    mov  R5, *R1
    mov  R1, @OperandPlace

    ; Then the first number's, whose length moves up on the stack.
    clr  R2
    mov  *R10, R5
    mov  *R10+, R0

    SkipFirst:
    mov  *R10+, R3
    jne  FirstFound
    inc  R2
    dec  R0
    jgt  SkipFirst
    b    @ZeroResult

    FirstFound:
    ai   R10, -4
    s    R2, R5
    mov  R5, *R10
    li   R0, RESULT_WORDS
    li   R1, Result

    ClearResult:
    clr  *R1+
    dec  R0
    jgt  ClearResult
    mov  @Operation, R0
    ci   R0, LongOperation::MULTIPLY
    jeq  Multiply
    b    @Divide

    Multiply:
    ; From the second number's highest bit down: the product doubled, plus the first number for a bit that is 1.
    mov  @OperandPlace, R0
    mov  *R0, R0
    mov  *R10, R1
    a    R1, R10
    a    R1, R10
    mov  R10, @Kept
    mov  R1, @FirstLength
    clr  R7
    li   R4, WORD_BITS
    mov  @OperandPlace, R3
    inct R3

    NextWord:
    mov  *R3+, R2

    NextBit:
    li   R5, (RESULT_WORDS - 1) * 2
    sla  R2, 1
    stst R9

    ShiftWord:
    mov  @Result(R5), R6
    sla  R6, 1
    andi R7, STATUS_CARRY
    jeq  ShiftedIn
    ori  R6, 1

    ShiftedIn:
    stst R7
    mov  R6, @Result(R5)
    dect R5
    jgt  ShiftWord
    jeq  ShiftWord
    andi R7, STATUS_CARRY
    jeq  WasShifted

    TooLarge:
    mov  @OverflowError, @PendingError
    mov  @FirstEnd, @StackPointer
    rtwp

    AddFirst:
    li   R8, Result + (RESULT_WORDS - 1) * 2
    li   R5, Result + (RESULT_WORDS - PRODUCT_WORDS) * 2
    mov  @Kept, R10
    mov  @FirstLength, R1

    AddWord:
    a    *R10, *R8
    jnc  NoCarry

    Carry:
    dec  R1
    jeq  CarryUp
    dect R8
    inc  *R8
    stst R9
    dect R10
    jmp  AddWord

    NoCarry:
    andi R9, STATUS_CARRY
    jne  Carry
    dec  R1
    jeq  BitDone
    dect R8
    dect R10
    jmp  AddWord

    CarryUp:
    dect R8
    c    R8, R5
    jlt  TooLarge
    inc  *R8
    jnc  BitDone
    jmp  CarryUp

    WasShifted:
    andi R9, STATUS_CARRY
    jeq  BitDone
    clr  R9
    jmp  AddFirst

    BitDone:
    dec  R4
    jgt  NextBit
    li   R4, WORD_BITS
    dec  R0
    jgt  NextWord

    ; The product, down from where the first number ends.
    li   R1, RESULT_WORDS
    li   R2, Result + (RESULT_WORDS - 1) * 2
    dect R10
    mov  R10, R0
    a    *R0, R10
    a    *R0, R10

    StoreWord:
    mov  *R2, *R10
    dect R10
    dect R2
    dec  R1
    jgt  StoreWord
    bl   @SetResultLength
    bl   @MakePositive
    b    @SetSign

    Divide:
    ; Both numbers get a 1 in their highest bit. R1 is how many bits the dividend moves up, and R7 the divisor.
    mov  @OperandPlace, R5
    inct R5
    li   R0, $8000
    clr  R1
    inct R10

    DividendBit:
    c    *R10, R0
    jl   DividendZero
    jmp  FindDivisorBit

    DividendZero:
    inc  R1
    srl  R0, 1
    jmp  DividendBit

    FindDivisorBit:
    li   R0, $8000
    clr  R2

    DivisorBit:
    c    *R5, R0
    jl   DivisorZero
    jmp  BitsFound

    DivisorZero:
    inc  R2
    srl  R0, 1
    jmp  DivisorBit

    BitsFound:
    ; R2 is how many bits more the divisor moved: with 16 for each word less, the quotient's bits less one.
    mov  R2, R7
    s    R1, R2
    bl   @CompareSizes
    mov  R10, @DividendPlace
    dect @DividendPlace
    ci   R1, 0
    jne  MoveDividend
    jmp  DividendMoved

    MoveDividend:
    ; The dividend. A bit that goes out of a word goes into the one before.
    mov  @-2(R10), R8
    mov  R1, R3
    mov  R1, R0
    sla  R1, 1
    mov  *R10, R6
    sla  R6, 0
    mov  R6, *R10+
    dec  R8
    jeq  DividendMoved
    sla  R3, 1

    DividendWord:
    mov  *R10, R6

    DividendShift:
    sla  R6, 1
    jnc  DividendNoBit
    mov  @BitTable - 2(R3), R9
    soc  R9, @-2(R10)

    DividendNoBit:
    dect R3
    jgt  DividendShift
    mov  R6, *R10+
    dec  R8
    jeq  DividendMoved
    mov  R1, R3
    jmp  DividendWord

    DividendMoved:
    ci   R7, 0
    jne  MoveDivisor
    jmp  DivisorMoved

    MoveDivisor:
    mov  @-2(R5), R8
    mov  R7, R3
    mov  R7, R0
    sla  R7, 1
    mov  *R5, R6
    sla  R6, 0
    mov  R6, *R5+
    dec  R8
    jeq  DivisorMoved
    sla  R3, 1

    DivisorWord:
    mov  *R5, R6

    DivisorShift:
    sla  R6, 1
    jnc  DivisorNoBit
    mov  @BitTable - 2(R3), R9
    soc  R9, @-2(R5)

    DivisorNoBit:
    dect R3
    jgt  DivisorShift
    mov  R6, *R5+
    dec  R8
    jeq  DivisorMoved
    mov  R7, R3
    jmp  DivisorWord

    DivisorMoved:
    bl   @CopyDividend
    dect R6
    mov  R6, @RemainderEnd
    mov  @OperandPlace, R5
    mov  *R5, R3
    a    R3, R5
    a    R3, R5
    mov  R5, @DivisorEnd

    ; The divisor gets as many words as the dividend: it goes down in the memory, and zeros follow it. But only as
    ; many of its words go down as it gets more, so if it has more, the zeros come between them, and the quotient is
    ; wrong.
    mov  @OperandPlace, R5
    mov  R5, R4
    mov  *R5, R3
    mov  @DividendPlace, R0
    mov  *R0, R0
    s    R3, R0
    jeq  SameLength
    sla  R0, 1
    s    R0, R5
    mov  R5, @OperandPlace
    clr  R3
    inct R0

    MoveDown:
    mov  *R4+, *R5+
    inc  R3
    dect R0
    jgt  MoveDown
    dect R4
    dec  R3
    mov  R3, R5

    CountBits:
    ai   R2, WORD_BITS
    dec  R5
    jgt  CountBits

    ClearRest:
    clr  *R4
    dect R4
    dec  R3
    jgt  ClearRest

    SameLength:
    mov  @DividendPlace, R0
    mov  @OperandPlace, R5
    mov  *R0, *R5
    mov  *R0, @DivideLength

    NextQuotientBit:
    mov  @DivisorEnd, R5
    mov  *R0, R3

    ; The rest minus the divisor.
    li   R4, STATUS_CARRY

    SubtractWord:
    s    *R5, *R6
    joc  NoBorrow

    Borrow:
    dec  R3
    jeq  TooSmall
    dect R6
    dec  *R6
    stst R4
    dect R5
    jmp  SubtractWord

    NoBorrow:
    andi R4, STATUS_CARRY
    jeq  Borrow
    dect R5
    dect R6
    dec  R3
    jgt  SubtractWord
    jmp  DoesGo

    TooSmall:
    ; It didn't go: a 0 in the quotient, and the rest from before.
    clr  R4
    bl   @ShiftQuotient
    bl   @CopyDividend
    b    @ShiftDivisor

    DoesGo:
    ; A 1 in the quotient, and the new rest is the dividend from now on.
    li   R4, STATUS_CARRY
    bl   @ShiftQuotient
    bl   @KeepRemainder

    ShiftDivisor:
    dec  R2
    jlt  LastBitDone

    ; The divisor moves down a bit.
    clr  R4
    mov  @OperandPlace, R5
    mov  *R5+, R8

    ShiftDown:
    mov  *R5+, R9
    srl  R9, 1
    andi R4, STATUS_CARRY
    jeq  NoBitIn
    ori  R9, $8000

    NoBitIn:
    stst R4
    mov  R9, @-2(R5)
    dec  R8
    jgt  ShiftDown
    mov  @RemainderEnd, R6
    mov  @DivisorEnd, R5
    mov  @DivideLength, R3
    li   R4, STATUS_CARRY
    b    @SubtractWord

    LastBitDone:
    ; The quotient, over the dividend.
    mov  @DividendPlace, R10
    mov  R10, R2
    a    *R2, R10
    a    *R2, R10
    ai   R10, -(RESULT_WORDS - 1) * 2
    li   R4, Result
    li   R5, RESULT_WORDS

    StoreQuotient:
    mov  *R4+, *R10+
    dec  R5
    jgt  StoreQuotient
    ai   R10, -(RESULT_WORDS + 1) * 2
    bl   @SetResultLength
    bl   @MakePositive
    b    @SetSign
.endproc

;; Puts a word of 0 before a product or a quotient that looks negative.
;;
;; In: R10 = the number's length on the stack
;; Out: R10 = the same, one word lower if a word came before the number
;; Uses: R1, R2
.proc MakePositive
    mov  @2(R10), R2
    ci   R2, 0
    jlt  AddWord
    jmp  LooksPositive

    AddWord:
    dect R10
    mov  @2(R10), *R10
    clr  @2(R10)
    inc  *R10

    Return:
    b    *R11

    LooksPositive:
    ; A quotient that is to become negative gets one too, which changes nothing.
    mov  @Operation, R1
    ci   R1, LongOperation::MULTIPLY
    jeq  Return
    c    @SecondSign, @FirstSign
    jeq  Return
    jmp  AddWord
.endproc

;; Ends the division with 0 if the divisor is larger by its length, or by its first word's leading zeros.
;;
;; In: R1 = the dividend's leading zeros; R5 = the divisor's first word; R7 = the divisor's leading zeros; R10 = the
;;   dividend's first word
;; Uses: R9, StackPointer
.proc CompareSizes
    mov  R10, @StackPointer
    mov  @-2(R10), R10
    mov  @-2(R5), R9
    c    R9, R10
    jlt  MayGo
    jeq  SameLength
    b    @ZeroResult

    SameLength:
    c    R7, R1
    jgt  MayGo
    jeq  MayGo
    b    @ZeroResult

    MayGo:
    mov  @StackPointer, R10
    b    *R11
.endproc

;; Copies the dividend to <Remainder>.
;;
;; Out: R6 = the address after the copy
;; Uses: R5, StackPointer
.proc CopyDividend
    mov  R10, @StackPointer
    mov  @DividendPlace, R10
    mov  *R10+, R5
    li   R6, Remainder

    NextWord:
    mov  *R10+, *R6+
    dec  R5
    jgt  NextWord
    mov  @StackPointer, R10
    b    *R11
.endproc

;; The end of a multiplication or a division: the result gets its sign.
;;
;; In: R0 = 0; R10 = the result
.proc SetSign
    mov  R10, @StackPointer
    c    @SecondSign, R0
    jne  SecondNegative
    c    @FirstSign, R0
    jne  IsNegative
    jmp  Return

    SecondNegative:
    c    @FirstSign, R0
    jeq  IsNegative

    Return:
    mov  R10, @StackPointer
    rtwp

    IsNegative:
    inc  @Nested
    bl   @Negate
    jmp  Return
.endproc

;; Copies <Remainder> to the dividend.
;;
;; Uses: R5, R6, StackPointer
.proc KeepRemainder
    mov  R10, @StackPointer
    mov  @DividendPlace, R10
    mov  *R10+, R5
    li   R6, Remainder

    NextWord:
    mov  *R6+, *R10+
    dec  R5
    jgt  NextWord
    mov  @StackPointer, R10
    b    *R11
.endproc

;; The end for a second number of 0.
.proc SecondIsZero
    mov  @Operation, R0
    ci   R0, LongOperation::MULTIPLY
    jeq  ZeroResult
    mov  @DivideError, @PendingError
    mov  @FirstEnd, @StackPointer
    dect @StackPointer
    rtwp
.endproc

;; The end with a result of 0, in one word.
.proc ZeroResult
    mov  @FirstEnd, R10
    clr  *R10
    dect R10
    li   R1, 1
    mov  R1, *R10
    mov  R10, @StackPointer
    rtwp
.endproc

;; Moves <Result> up a bit.
;;
;; In: R4 = the bit that comes in, as the carry's place in the status register
;; Uses: R4, R7, R8, R9
.proc ShiftQuotient
    li   R7, Result + (RESULT_WORDS - 1) * 2
    li   R8, RESULT_WORDS

    NextWord:
    mov  *R7, R9
    sla  R9, 1
    andi R4, STATUS_CARRY
    jeq  NoBitIn
    ori  R9, 1

    NoBitIn:
    stst R4
    mov  R9, *R7
    dect R7
    dec  R8
    jgt  NextWord
    b    *R11
.endproc

;; Leaves out the result's leading words of 0, and puts its length before it. With nothing left it goes to <ZeroResult>.
;;
;; In: R10 = the word before the 15 words
;; Out: R0 = 0; R10 = the length
;; Uses: R1
.proc SetResultLength
    clr  R0
    li   R1, RESULT_WORDS
    inct R10

    NextWord:
    c    *R10+, R0
    jne  WordFound
    dec  R1
    jgt  NextWord
    b    @ZeroResult

    WordFound:
    ai   R10, -4
    mov  R1, *R10
    b    *R11
.endproc

.logicalorg
.cpu Pcode

;; The procedure dictionary of <LongOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (WriteLong + 2 - SegmentStart) / 2 ; 4
    .dbyt (ReadLong + 2 - SegmentStart) / 2  ; 3
    .dbyt (DECOPS - 2) / 2                   ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where the machine code has an address in the segment, which the system changes when it loads the segment: from the
;; end down a count with the kind of the list, the places, and a count of 0.
RelocationList:
    .dbyt 0
    .dbyt $0D1E, $0CEC, $0CE6, $0CD8, $0CD2, $0CCE, $0CCC, $0CC8
    .dbyt $0CC6, $0CBC, $0CB6, $0CAC, $0CA6, $0CA2, $0C9C, $0C98
    .dbyt $0C92, $0C8C, $0C84, $0C7E, $0C7A, $0C74, $0C6A, $0C64
    .dbyt $0C60, $0C5A, $0C56, $0C4C, $0C3A, $0C32, $0C30, $0C26
    .dbyt $0C08, $0C04, $0C00, $0BEE, $0BE0, $0BDC, $0BD4, $0BD0
    .dbyt $0BCC, $0BAE, $0BA4, $0BA0, $0B98, $0B94, $0B90, $0B62
    .dbyt $0B5E, $0B58, $0B54, $0B2E, $0B20, $0B18, $0B14, $0B0A
    .dbyt $0B06, $0B00, $0AEA, $0AB0, $0A88, $0A84, $0A80, $0A50
    .dbyt $0A4C, $0A48, $0A44, $0A2E, $09E2, $09DE, $09DA, $09D6
    .dbyt $09D0, $09CE, $09CA, $09C8, $09B8, $09A6, $0996, $098C
    .dbyt $0988, $097C, $0978, $096E, $0964, $0954, $0940, $0934
    .dbyt $0922, $091C, $0918, $0914, $0910, $0904, $08F0, $08E2
    .dbyt $08DE, $08DA, $08D6, $08CA, $08C6, $08C2, $08BE, $08BC
    .dbyt $08B8, $0890, $0874, $085A, $0852, $0850, $0848, $082C
    .dbyt $0820, $0814, $07EE

    NextGrom $1A7E

    .dbyt $07D4, $07C4, $07AE, $07AA, $07A6, $07A2, $078E, $078A
    .dbyt $0786, $0784, $0780, $077A, $076E, $076C, $0738, $0734
    .dbyt $0732, $072E, $072C, $0728, $0724, $0720, $0710, $06FE
    .dbyt $06F4, $06F0, $06EC, $06E4, $06DC, $06DA, $06D6, $06D4
    .dbyt $06CC, $06C4, $06BC, $06AE, $06AA, $06A4, $0692, $068E
    .dbyt $0688, $0674, $0672, $066C, $065E, $0652, $064C, $0644
    .dbyt $063E, $063C, $0636, $0604, $0600, $05FE, $05F8, $05EE
    .dbyt $05EA, $05E0, $05DE, $05CE, $05CC, $0596, $0592, $0590
    .dbyt $058E, $058A, $057E, $057A, $0576, $056A, $0566, $0562
    .dbyt $055A, $054C, $0548, $0544, $053C, $052E, $052A, $0526
    .dbyt $051E, $0510, $050C, $0508, $0500, $04F2, $04EC, $04E4
    .dbyt $04E0, $04C0, $04BA, $04B4, $04B0, $04AC, $049A, $0492
    .dbyt $048E, $048C, $0488, $0484, $0470, $046C, $046A, $0466
    .dbyt $0462, $045C, $0458, $0456, $0454, $0450, $044C, $0446
    .dbyt $0442, $0440, $0438, $0434, $040C, $0408, $0406, $03F8
    .dbyt $03F4, $03F0, $03EA, $03E6, $03E2, $03DE, $03DA, $03D4
    .dbyt $0286, $0284, $0282, $0280, $027E, $027C, $027A, $0278
    .dbyt $0276, $0274, $0272, $0270, $026E, $026C, $026A, $0268
    .dbyt $0266, $0264

    .dbyt 261                           ; how many places

;; The end of <RelocationList>: its kind, places from the start of the segment.
RelocationListEnd:
    .byte 1, 0

;; Where <LongOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <LongOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "***     ", 6, 0
    SegmentReference "OSUTIL  ", 5, 0
    SegmentReference "PASCALIO", 4, 0
    SegmentReference "EXTRAIO ", 3, 0
    SegmentReference "        ", 0, 0

.endscope
