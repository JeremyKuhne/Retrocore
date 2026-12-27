; retrocore: style=strict

;; Disk BASIC's files of records ($6BDA-$6E6F): `GET`, `PUT` and `FIELD`, and the statements and functions that move
;; values to and from the strings of a record.

;; Runs `GET` and `PUT`, for <HookGetStatement>.
;; In: HL = the file's block, BASIC's stack = the text and the statement: 0 for `GET`
;; Errors: Bad file mode, Illegal function call for record 0, Input past end, Disk full
.proc GetPutHook
    LD IX,ReturnInRam
    LD IY,4 * $100
    CALL TakeBasicStack
    LD A,[HL]
    CP FILE_RANDOM
    JP NZ,BadFileModeError
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD BC,FILE_BUFFER-2
    ADD HL,BC
    EX [SP],HL

    ; Is a record's number given?
    CALL GetCharacter
    JR Z,Transfer
    PUSH DE
    CALL ExpectCharacter
    .byte $2C
    LD IX,Basic::EvaluateExpression
    CALL CallBasicIx

    ; The control block counts records from 0.
    PUSH HL
    CALL ConvertRecordNumber
    LD A,C
    OR B
    OR L
    OR H
    JP Z,IllegalFunctionCallError
    LD A,C
    OR B
    DEC BC
    JR NZ,SetRecord
    DEC HL
    SetRecord:
    EX DE,HL
    POP HL
    EX [SP],HL
    PUSH HL
    PUSH DE
    LD DE,ControlBlock::RANDOM
    ADD HL,DE
    POP DE
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    POP HL
    Transfer:
    EX [SP],HL
    LD [TransferAddress],HL
    POP HL
    POP AF
    PUSH HL
    AND A
    LD HL,InputPastEndError
    LD BC,ReadRecordBlock
    JR Z,Run
    LD HL,DiskFullError
    LD BC,WriteRecordBlock
    Run:
    PUSH HL
    CALL TransferOne
    AND A
    RET NZ                              ; report the error on the stack
    POP HL
    JP FinishStatement
.endproc

;; Runs `FIELD`, for <HookFieldStatement>: sets variables to parts of a file's buffer.
;; Errors: Bad file mode, Bad file number, Field overflow, File not open, Syntax error, Type mismatch
.proc FieldHook
    CALL SkipBasic
    CP '#'
    CALL Z,GetCharacter::GetNext
    LD IX,Basic::EvaluateByte
    CALL CallBasicIx
    JP Z,SyntaxError
    PUSH HL
    LD IX,Basic::FindFile
    CALL CallBasicIx
    LD E,L
    LD D,H
    JP Z,FileNotOpenError
    JP C,IllegalFunctionCallError
    LD A,[HL]
    CP FILE_RANDOM
    JP NZ,BadFileModeError
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD BC,ControlBlock::RECORD_SIZE
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]

    ; Keep the record's size, and count the bytes given to variables.
    LD [FieldLimit],BC
    LD HL,0
    LD [FieldCount],HL
    LD BC,FILE_BUFFER
    POP HL
    NextVariable:
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    LD A,[HL]
    CP ','
    RET NZ
    PUSH DE
    LD IX,Basic::SkipAndEvaluateByte
    CALL CallBasicIx
    PUSH AF
    CALL ExpectCharacter
    .byte $41
    CALL ExpectCharacter
    .byte $53
    LD IX,Basic::FindVariable
    CALL CallBasicIx
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    JP NZ,TypeMismatchError
    POP AF
    EX [SP],HL
    PUSH DE
    PUSH HL
    LD HL,[FieldCount]
    LD C,A
    LD B,0
    ADD HL,BC
    LD [FieldCount],HL
    EX DE,HL
    LD HL,[FieldLimit]
    RST $20
    JP C,FieldOverflowError

    ; The variable's string is there now.
    POP DE
    POP HL
    LD [HL],C
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD B,0
    POP HL
    JR NextVariable
.endproc

;; Runs `RSET`, for <HookRsetStatement>: puts a string at the right of a variable's string.
.proc RightSetHook
    .byte $F6                           ; OR n, which clears carry: skips the next byte
.endproc

;; Runs `LSET`, for <HookLsetStatement>: puts a string at the left of a variable's string, and spaces after it.
;; Errors: Syntax error, Type mismatch
.proc LeftSetHook
    SCF                                 ; carry = at the left
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::FindVariable
    CALL CallBasicIx
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    JP NZ,TypeMismatchError
    PUSH DE
    LD IX,Basic::EvaluateAfterEqual
    CALL CallBasicIx
    POP BC
    EX [SP],HL
    PUSH HL
    PUSH BC
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    LD B,[HL]
    EX [SP],HL
    LD A,[HL]
    LD C,A
    PUSH BC
    PUSH HL
    PUSH AF
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    OR A
    JR Z,Empty                          ; the variable is empty

    ; A string in a file's buffer or in the strings' space is written where it is. One in the program gets a copy first.
    LD HL,[File0Buffer]
    DEC HL
    RST $20
    JR C,HasPlace
    LD HL,[VariablesStart]
    RST $20
    JR C,HasPlace

    ; Is there room for the copy?
    LD E,C
    LD D,0
    LD HL,[StackTop]
    ADD HL,DE
    EX DE,HL
    LD HL,[StringsBottom]
    RST $20
    JR C,MakeRoom
    POP AF
    Reserve:
    LD A,C
    LD IX,Basic::ReserveSpace
    CALL CallBasicIx
    POP HL
    POP BC
    EX [SP],HL
    PUSH DE
    PUSH BC
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    POP BC
    POP DE
    EX [SP],HL
    PUSH BC
    PUSH HL
    INC HL
    PUSH AF
    LD [HL],E
    INC HL
    LD [HL],D
    HasPlace:
    POP AF
    POP HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP BC
    POP HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,C
    CP B
    JR NC,Sizes
    LD B,A

    ; C is the number of spaces.
    Sizes:
    SUB B
    LD C,A
    POP AF
    CALL NC,FillSpaces
    INC B
    CopyNext:
    DEC B
    JR Z,Finish
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    JR CopyNext
    Empty:
    POP BC
    POP BC
    POP BC
    POP BC
    POP BC
    Finish:
    CALL C,FillSpaces
    POP HL
    RET
    ;; Writes C spaces at DE.
    ;; Out: DE = past them, C = 0
    FillSpaces:
    LD A,' '
    INC C
    NextSpace:
    DEC C
    RET Z
    LD [DE],A
    INC DE
    JR NextSpace

    ; BASIC may collect the strings now. If the other string has no variable, it needs a descriptor that BASIC knows.
    MakeRoom:
    POP AF
    POP HL
    POP BC
    EX [SP],HL
    EX DE,HL
    JR NZ,GoOn
    PUSH BC
    LD A,B
    LD IX,Basic::ReserveString
    CALL CallBasicIx
    LD DE,NewDescriptor
    LD HL,[TemporaryPointer]
    LD [$F7F8],HL
    LD A,TYPE_STRING
    LD [ValueType],A
    CALL Basic::CopyNumber
    LD DE,StringsBottom
    RST $20
    LD [TemporaryPointer],HL
    JP Z,StringFormulaError
    POP BC
    GoOn:
    EX [SP],HL
    PUSH BC
    PUSH HL
    JP Reserve
.endproc

;; Gives `MKI$`, for <HookMkiFunction>: the 2 bytes of an integer as a string.
.proc IntegerToStringHook
    LD A,TYPE_INTEGER
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Gives `MKS$`, for <HookMksFunction>: the 4 bytes of a single-precision number.
.proc SingleToStringHook
    LD A,TYPE_SINGLE
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Gives `MKD$`, for <HookMkdFunction>: the 8 bytes of a double-precision number.
.proc DoubleToStringHook
    LD A,TYPE_DOUBLE
    Convert:
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::ConvertToType
    CALL CallBasicIx
    POP AF
    LD IX,Basic::ReserveString
    CALL CallBasicIx
    LD HL,[NewDescriptor+1]
    CALL Basic::StoreNumberAtHl
    JP ReturnString
    .res 4, $00                         ; never run
.endproc

;; Gives `CVI`, for <HookCviFunction>: the integer whose bytes are in a string.
.proc StringToIntegerHook
    LD A,TYPE_INTEGER-1
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Gives `CVS`, for <HookCvsFunction>.
.proc StringToSingleHook
    LD A,TYPE_SINGLE-1
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Gives `CVD`, for <HookCvdFunction>.
;; Errors: Illegal function call if the string is too short
.proc StringToDoubleHook
    LD A,TYPE_DOUBLE-1
    Convert:
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    POP AF
    CP [HL]
    JP NC,IllegalFunctionCallError
    INC A
    INC HL
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    LD [ValueType],A
    JP Basic::LoadNumber
.endproc

;; Converts BASIC's value to a number of 32 bits.
;; In: Accumulator = the value
;; Out: BC = the low word, HL = the high word
;; Errors: Overflow, Type mismatch
.proc ConvertRecordNumber
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    LD BC,[$F7F8]
    LD HL,0
    RET M                               ; an integer
    JP Z,TypeMismatchError

    ; Divide by 65536 for the high word.
    LD HL,Accumulator
    LD DE,RecordArgument
    LD BC,TYPE_DOUBLE
    LDIR
    LD HL,BytesInWord
    LD DE,Argument
    LD C,TYPE_DOUBLE
    LDIR
    CALL Basic::DivideDouble
    AND A
    CALL Basic::RoundDown
    LD IX,Basic::ConvertToAddress
    CALL CallBasicIx
    PUSH DE

    ; The number less 65536 times that is the low word.
    EX DE,HL
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    CALL Basic::SingleToDouble
    LD BC,$6545                         ; BC and DE have 65536
    LD DE,$6053
    CALL Basic::MultiplySingle
    LD HL,Accumulator
    LD DE,Argument
    LD BC,TYPE_DOUBLE
    LDIR
    LD HL,RecordArgument
    LD DE,Accumulator
    LD C,TYPE_DOUBLE
    LDIR
    CALL Basic::SubtractDouble
    LD IX,Basic::ConvertToAddress
    CALL CallBasicIx
    LD C,E
    LD B,D
    POP HL
    RET
.endproc

;; 65536 as a double-precision number.
BytesInWord:
    .byte $45, $65, $53, $60, 0, 0, 0, 0
