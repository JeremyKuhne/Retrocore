; retrocore: style=strict

;; Variables, arrays and the parameters of functions.
;;
;; A variable is the offset of the next one in its list, its name, with bit 7 set in the last character, its
;; type less 1, and its value. In a program's line a name has an offset before it, which is 0 until the variable is
;; found for the first time.
;;
;; An array has the same start, and then the size of the rest, the number of its dimensions, the sizes of the
;; dimensions with the last one first, and the elements.

.scope Variables continued

.if MODEL = 464

;; Erases the variables and arrays.
.proc Erase
    CALL ForgetLists
    ; Falls into SetNone.
.endproc

.else

;; Erases the variables and arrays.
.proc Erase
    CALL ForgetLists
    LD HL,[Memory::ProgramEnd]
    LD [Memory::Variables],HL
    LD [Memory::Arrays],HL
    LD [Memory::ArraysEnd],HL
    RET
.endproc

.endif

.if MODEL = 464

;; Puts the variables and arrays, of which there are none, right after the program.
.proc SetNone
    LD HL,[Memory::ProgramEnd]
    LD [Memory::Variables],HL
    LD [Memory::Arrays],HL
    LD [Memory::ArraysEnd],HL
    RET
.endproc

.endif

;; Empties all lists.
.proc ForgetLists
    LD HL,Lists
    LD A,LETTERS*2+2
    CALL ClearBytes
    ; Falls into ForgetArrays.
.endproc

;; Empties the lists of arrays.
.proc ForgetArrays
    LD HL,ArrayLists
    LD A,3*2
    ; Falls into ClearBytes.
.endproc

;; In: HL = the first byte; A = how many
;; Keeps: BC, DE
.proc ClearBytes
    LD [HL],0
    INC HL
    DEC A
    JR NZ,ClearBytes
    RET
.endproc

;; Empties the list of DEF FNs.
.proc ForgetFunctions
    LD HL,0
    LD [FunctionList],HL
.if MODEL = 464
    RET
.else
    JP Program::ForgetVariables
.endif
.endproc

.proc GetFunctionList
    LD A,'Z'+1                          ; the list after those of the letters
    ; Falls into GetList.
.endproc

;; In: A = the first letter of a name
;; Out: HL = the head of its list; BC = the byte before <Memory::Variables>, which the offsets count from
;; Keeps: DE
.proc GetList
.if MODEL = 464
    LD HL,[Memory::Variables]
    DEC HL
    LD B,H
    LD C,L
.else
    LD BC,[Memory::Variables]
    DEC BC
.endif
    ADD A,A
    ADD A,<(Lists-2*'A')
    LD L,A
    ADC A,>(Lists-2*'A')
    SUB L
    LD H,A
    RET
.endproc

;; In: A = a type
;; Out: HL = the head of its list of arrays; BC = the byte before <Memory::Arrays>, which the offsets count from
;; Keeps: DE
.proc GetArrayList
.if MODEL = 464
    LD HL,[Memory::Arrays]
    DEC HL
    LD B,H
    LD C,L
.else
    LD BC,[Memory::Arrays]
    DEC BC
.endif
    AND 3                               ; real numbers become 1
    DEC A
    ADD A,A
    ADD A,<ArrayLists
    LD L,A
    ADC A,>ArrayLists
    SUB L
    LD H,A
    RET
.endproc

;; Makes all names without a suffix real numbers.
.proc SetDefaultTypes
    LD BC,'A'<<8|'Z'
    LD E,Type::REAL
    ; Falls into SetTypes.
.endproc

;; Sets the types of the names without a suffix.
;; In: B, C = the first and last letter; E = the type
;; Keeps: DE, HL, IX, IY
.proc SetTypes
    LD A,C
    SUB B
    JR C,RaiseSyntaxError
    PUSH HL
    INC A
    LD HL,DefaultTypes-'A'
    LD B,0
    ADD HL,BC
    Next:
    LD [HL],E
    DEC HL
    DEC A
    JR NZ,Next
    POP HL
    RET
.endproc

;; DEFSTR.
.proc DefStr
    LD E,Type::STRING
    JR DefReal::Next
.endproc

;; DEFINT.
.proc DefInt
    LD E,Type::INTEGER
    JR DefReal::Next
.endproc

;; DEFREAL.
.proc DefReal
    LD E,Type::REAL
    Next:
    LD A,[HL]
    CALL Helpers::IsLetter
    JR NC,RaiseSyntaxError
    LD C,A
    LD B,A
    CALL Statements::GetNext
    CP '-'
    JR NZ,HasLast
    CALL Statements::GetNext
    CALL Helpers::IsLetter
    JR NC,RaiseSyntaxError
    LD C,A
    CALL Statements::GetNext
    HasLast:
    CALL SetTypes
    CALL Statements::SkipComma
    JR C,Next
    RET
.endproc

.proc RaiseSyntaxError
.if MODEL = 464
    LD E,2
    JR RaiseE
.else
    JP Errors::RaiseSyntaxError
.endif
.endproc

.if MODEL = 464

.proc RaiseSubscriptOutOfRange
    LD E,9
    JR RaiseE
.endproc

.else

.proc RaiseSubscriptOutOfRange
    CALL Errors::RaiseInline
    .byte Error::SUBSCRIPT_OUT_OF_RANGE
.endproc

.endif

.if MODEL = 464

.proc RaiseArrayAlreadyDimensioned
    LD E,Error::ARRAY_ALREADY_DIMENSIONED
    ; Falls into RaiseE.
.endproc

.else

.proc RaiseArrayAlreadyDimensioned
    CALL Errors::RaiseInline
    .byte Error::ARRAY_ALREADY_DIMENSIONED
.endproc

.endif

.if MODEL = 464

.proc RaiseE
    JP Errors::Raise
.endproc

.endif

;; Runs a statement without a keyword: a command after `|`, or LET without its keyword.
.proc StatementWithoutKeyword
    CP '|'*2 & $FF
    JP Z,Access::BarCommand
    ; Falls into Let.
.endproc

;; LET: gives a variable a value.
.proc Let
    CALL GetOrMake
    PUSH DE
.if MODEL = 464
    CALL Statements::Expect
    .byte Token::EQUAL
.else
    CALL Statements::ExpectEqual
.endif
    CALL Expressions::Evaluate
    LD A,B
    EX [SP],HL
    CALL AssignConverted
    POP HL
    RET
.endproc

;; Gives <Values::Value> to a variable or a parameter.
;; In: HL = where the value goes; A = its type
.proc AssignConverted
    LD B,A
    CALL Values::GetType
    CP B
    LD A,B
    CALL NZ,Values::ConvertTo
    ; Falls into AssignSameType.
.endproc

;; Gives <Values::Value> to a variable or a parameter of the same type.
;; In: HL = where the value goes
.proc AssignSameType
    CALL Values::IsString
    JP NZ,Values::Store
    PUSH HL                             ; where the value goes
    CALL Strings::GetForVariable
    POP DE
    JP Values::Copy
.endproc

;; DIM: makes arrays.
.proc Dim
    CALL DimOne
    CALL Statements::SkipComma
    JR C,Dim
    RET
.endproc

;; Finds a variable or an element of an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
.proc GetOrMake
    CALL GetName
    CALL GetElement
    JR C,GetSimple::GetType
    JR GetSimple::IsNew
.endproc

;; Finds a variable or an element of an array from its name in a program.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type; carry set and DE = where its value is, or clear for a new
;;   variable
.proc GetOrFind
    CALL GetName
    CALL GetElement
    JR C,GetSimple::GetType
    PUSH HL
    LD A,C
    CALL GetList
    CALL FindSimple
    JR GetSimple::Return
.endproc

;; Finds a DEF FN from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where the address of its text is; A, B and C = its type
.proc GetFunction
    CALL GetName
    JR C,GetSimple::IsKnown
    PUSH HL
    CALL GetFunctionList
.if MODEL != 6128
    CALL FindSimple
.else
    CALL FindName
.endif
    CALL NC,MakeFunction
    JR GetSimple::Return
.endproc

;; Finds a variable that isn't in an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
.proc GetSimple
    CALL GetName
    JR C,IsKnown
    IsNew:
    PUSH HL
    LD A,C
    CALL GetList
    CALL FindSimple
    LD A,[Values::Type]
    CALL NC,Make
    JR Return
    IsKnown:
    PUSH HL
    LD HL,[Memory::Variables]
    DEC HL
    ADD HL,DE                           ; the offset gives the address
    EX DE,HL
    Return:
    POP HL
    GetType:
    LD A,[Values::Type]
    LD B,A
    LD C,A
    RET
.endproc

;; Skips a name, with the subscripts if it has them.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type
.proc SkipName
    CALL GetName
    CALL Program::SkipIndexes
    JR GetSimple::GetType
.endproc

;; Finds a variable's name, among the parameters of the function that is worked out and then in the variables.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: carry = set and DE = where the value is; carry = clear and DE = as before if there is none
.proc FindSimple
    PUSH DE
.if MODEL != 6128
    EX DE,HL
.else
    PUSH HL
.endif
    LD HL,[CurrentCall]
    LD A,H
    OR L
    JR Z,IsNoParameter
.if MODEL != 6128
    PUSH DE
.endif
    INC HL                              ; the function's parameters
    INC HL
    PUSH BC
    LD BC,0
    CALL Search
    POP BC
.if MODEL != 6128
    JR C,IsParameter
    POP DE
    IsNoParameter:
    EX DE,HL
    PUSH HL
    CALL Search
    JR C,IsFound
    POP HL
    POP DE
    RET
    IsFound:
    POP AF
    POP HL
    JP StoreOffset
    IsParameter:
.else
    JR NC,IsNoParameter
.endif
    POP AF
    POP AF
    SCF
    RET
.if MODEL = 6128
    IsNoParameter:
    POP HL
    POP DE
    ; Falls into FindName.
.endif
.endproc

.if MODEL = 6128

;; Finds a name in a list, and puts its offset into the program.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: carry = set and DE = where the value is; carry = clear and DE = as before if there is none
.proc FindName
    PUSH DE
    PUSH HL
    CALL Search
    POP HL
    JR C,IsFound
    POP DE
    RET
    IsFound:
    POP HL
    JP StoreOffset
.endproc

.endif

;; Looks for a name in a list.
;; In: HL = the head of the list; BC = what the offsets count from; <Name> and <Values::Type> = the name and the type
;; Out: carry = set and DE = what follows the type; carry = clear if there is none
;; Keeps: BC
.proc Search
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    RET Z                               ; the list's end
    ADD HL,BC
    PUSH HL
    INC HL
    INC HL                              ; HL = its name
.if MODEL = 464
    EX DE,HL
    LD HL,[Name]
.else
    LD DE,[Name]
.endif
    NextCharacter:
    LD A,[DE]
    CP [HL]
.if MODEL = 464
    JR NZ,IsOther
.else
    JR NZ,IsCompared
.endif
    INC HL
    INC DE
    RLA
    JR NC,NextCharacter
.if MODEL = 464
    EX DE,HL
.endif
    LD A,[Values::Type]
    DEC A
    XOR [HL]                            ; only the type counts, not whether it is a function
    AND 7
.if MODEL = 464
    JR NZ,IsOther
    EX DE,HL
    INC DE
    POP HL
    SCF
    RET
    IsOther:
    POP HL
    JR Search
    GetTypeByte:
    PUSH AF
    ; Falls into GetTypeByte.
.else
    EX DE,HL
    IsCompared:
    POP HL
    JR NZ,Search
    INC DE
    SCF
    RET
.endif
.endproc

;; In: HL = a variable
;; Out: HL = its type's byte; DE = the variable
.proc GetTypeByte
    LD D,H
    LD E,L
    INC HL
    INC HL
    Next:
.if MODEL = 464
    LD A,[HL]
    INC HL
    RLA
    JR NC,Next
    POP AF
.else
    BIT 7,[HL]
    INC HL
    JR Z,Next
.endif
    RET
.endproc

;; Makes a DEF FN's variable, which has the address of the text after the name.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: DE = where the address goes
.proc MakeFunction
    LD A,2
    CALL Make
    DEC DE
    LD A,[DE]
    OR FUNCTION_BIT                     ; marks it as a function
    LD [DE],A
    INC DE
    RET
.endproc

;; Makes a variable with the value 0 or an empty string.
;; In: A = the size of its value; HL = the head of the list; BC = what the offsets count from; DE = the name's place in
;;   the program
;; Out: DE = where its value is; carry set
.proc Make
    PUSH DE
    PUSH HL
    PUSH BC
    PUSH AF
    CALL GetSize
    PUSH AF
    LD HL,[Memory::Arrays]
    EX DE,HL
.if MODEL != 664
    CALL Memory::MakeRoomInAll
.else
    CALL Memory::MakeRoomForVariables
.endif
    CALL Memory::MoveArrays
    POP AF
    CALL WriteName
.if MODEL = 464
    POP AF
    Next:
    DEC HL
    LD [HL],0
    DEC A
    JR NZ,Next
.else
    POP BC
    XOR A
    Next:
    DEC HL
    LD [HL],A
    DJNZ Next
.endif
    POP BC
    EX [SP],HL
    CALL Insert
    POP DE
    POP HL
    ; Falls into StoreOffset.
.endproc

;; Puts a variable's offset before its name in the program.
;; In: HL = the name's place in the program; DE = the variable's value; BC = what the offsets count from
;; Out: carry = set
;; Keeps: BC, DE
.proc StoreOffset
    INC HL
    LD A,E
    SUB C
    LD [HL],A
    INC HL
    LD A,D
    SBC A,B
    LD [HL],A
    SCF
    RET
.endproc

.if MODEL = 464

;; Finds how many bytes a variable with the name at <Name> needs.
;; In: A = how many bytes follow its type
;; Out: A = the name's length; BC = the size
.proc GetSize
    ADD A,3                             ; the next one's offset and the type
    LD C,A
    LD HL,[Name]
    LD B,0
    Next:
    INC C
    INC B
    LD A,[HL]
    INC HL
    RLA
    JR NC,Next
    LD A,B
    LD B,0
    RET
.endproc

.else

;; Finds how many bytes a variable with the name at <Name> needs.
;; In: A = how many bytes follow its type
;; Out: A = the name's length; BC = the size
.proc GetSize
    ADD A,3                             ; the next one's offset and the type
    LD C,A
    LD HL,[Name]
    XOR A
    LD B,A
    Next:
    INC BC
    INC A
    BIT 7,[HL]
    INC HL
    JR Z,Next
    RET
.endproc

.endif

;; Writes the name and the type of a new variable.
;; In: DE = the variable; A = the length of its name; BC = its size
;; Out: HL = the byte after the variable; BC = the byte after its type; DE = the variable
.proc WriteName
    LD H,D
    LD L,E
    ADD HL,BC                           ; the end
.if MODEL = 464
    LD C,A
    LD B,0
.endif
    PUSH HL
    PUSH DE
    INC DE
    INC DE
    LD HL,[Name]
.if MODEL = 464
    CALL Helpers::CopyUp                ; copies the name
.else
    CALL Helpers::CopyShort             ; copies the name
.endif
    LD A,[Values::Type]
    DEC A
    LD [DE],A
    INC DE
    LD B,D
    LD C,E
    POP DE
    POP HL
    RET
.endproc

;; Puts a variable at the start of its list.
;; In: DE = the variable; HL = the head of the list; BC = what the offsets count from
;; Out: DE = the byte after the offset
;; Keeps: BC
.proc Insert
    LD A,[HL]
    LD [DE],A
    LD A,E
    SUB C
    LD [HL],A
    INC HL
    LD A,[HL]
    PUSH AF
    LD A,D
    SBC A,B
    LD [HL],A
    POP AF
    INC DE
    LD [DE],A
    INC DE
    RET
.endproc

;; Makes an array for DIM.
;; In: HL = the text
;; Out: HL = the text after it
.proc DimOne
    CALL GetName
    LD A,[HL]
    CP '('
    JR Z,HasSizes
    XOR '['
.if MODEL = 464
    JP NZ,RaiseSyntaxError
.else
    JP NZ,Errors::RaiseSyntaxError
.endif
    HasSizes:
    CALL GetSubscripts
    PUSH HL
    PUSH BC
    LD A,[Values::Type]
    CALL GetArrayList
    CALL Search
    JP C,RaiseArrayAlreadyDimensioned
    POP BC
    LD A,$FF
    CALL MakeArray
    POP HL
    RET
.endproc

;; Goes to an element if a name has subscripts after it.
;; In: HL = the text after the name; DE = the name's place in the program, or with carry set its offset
;; Out: carry = set and DE = where the value is; carry = clear for a new variable that isn't in an array
.proc GetElement
    PUSH AF
    LD A,[HL]
    CP '('
    JR Z,HasSubscripts
    XOR '['
    JR Z,HasSubscripts
    POP AF
    RET NC
    PUSH HL                             ; the offset gives the address
    LD HL,[Memory::Variables]
    DEC HL
    ADD HL,DE
    EX DE,HL
    POP HL
    SCF
    RET
    HasSubscripts:
    CALL GetSubscripts
    POP AF
    PUSH HL
    JR NC,IsNotKnown
    LD HL,[Memory::Arrays]
    DEC HL
    ADD HL,DE
    JR TestDimensions
    IsNotKnown:
    PUSH BC
    PUSH DE
    LD A,[Values::Type]
    CALL GetArrayList
    CALL Search
    JR NC,IsNew
    INC DE                              ; the array's size is passed over
    INC DE
    POP HL
    CALL StoreOffset
    POP BC
    EX DE,HL
    TestDimensions:
    LD A,B
    SUB [HL]
    JP NZ,RaiseSubscriptOutOfRange
    JR GetOffset
    IsNew:
    POP HL
    POP BC
    XOR A                               ; each dimension goes to 10
    CALL MakeArray
    CALL StoreOffset
    EX DE,HL
    GetOffset:
    LD DE,0
    LD B,[HL]
    INC HL
    NextDimension:
    PUSH HL
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
.if MODEL = 464
    LD A,2
    CALL Memory::Release
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
.else
    CALL PopWord
.endif
    CALL Helpers::CompareDe
    JP NC,RaiseSubscriptOutOfRange
    EX [SP],HL
.if MODEL = 464
    CALL Math::MultiplyUnsigned
.else
    CALL Integers::MultiplyUnsigned     ; the index so far, times the size of the dimension
.endif
    POP DE
    ADD HL,DE                           ; and the next subscript
    EX DE,HL
    POP HL
    INC HL
    INC HL
.if MODEL = 464
    DEC B
    JR NZ,NextDimension
    PUSH HL
    LD HL,[Values::Type]
    LD H,0
    CALL Math::MultiplyUnsigned
    POP DE
.else
    DJNZ NextDimension
    EX DE,HL
    LD B,H
    LD C,L
    LD A,[Values::Type]
    SUB 3
    JR C,AddRest                        ; integers have 2 bytes
    ADD HL,HL
    JR Z,AddRest                        ; strings have 3
    ADD HL,HL                           ; real numbers have 5
    AddRest:
    ADD HL,BC
.endif
    ADD HL,DE
    EX DE,HL
    POP HL
    SCF
    RET
.endproc

;; Reads the subscripts of an array and puts them on <Memory::Stack>.
;; In: HL = the text, at `(` or `[`
;; Out: B = how many there are; HL = the text after them
;; Keeps: DE
.proc GetSubscripts
    PUSH DE
    CALL Statements::GetNext
    LD A,[Values::Type]
    PUSH AF
    LD B,0
    Next:
    CALL Arguments::GetPositive
    PUSH HL
    LD A,2
    CALL Memory::Allocate
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    INC B
    CALL Statements::SkipComma
    JR C,Next
    LD A,[HL]
    CP ')'
    JR Z,IsClosed
    CP ']'
.if MODEL = 464
    JP NZ,RaiseSyntaxError
.else
    JP NZ,Errors::RaiseSyntaxError
.endif
    IsClosed:
    CALL Statements::GetNext
    POP AF
    LD [Values::Type],A
    POP DE
    RET
.endproc

;; Makes an array whose elements are all 0 or empty.
;; In: B = how many dimensions it has; A = 0 if each goes to 10, and not 0 if their last subscripts are on
;;   <Memory::Stack>; the name at <Name>
;; Out: DE = the byte after the array's size, which is the number of its dimensions
.proc MakeArray
    PUSH HL
    LD [HasSizes],A
    PUSH BC
    LD A,B
    ADD A,A
    ADD A,3                             ; the size and the number of dimensions
    CALL GetSize
    PUSH AF
    LD HL,[Memory::ArraysEnd]
    EX DE,HL
.if MODEL != 664
    CALL Memory::MakeRoomInAll
.else
    CALL Memory::MakeRoomForVariables
.endif
    POP AF
    CALL WriteName
    LD H,B
    LD L,C
    POP BC
    PUSH DE
    INC HL                              ; the size's place stays free for now
    INC HL
    LD A,[Values::Type]
    LD E,A
    LD D,0
    LD [HL],B
    PUSH HL
    INC HL
    NextDimension:
    PUSH DE
    LD A,[HasSizes]
    OR A
.if MODEL = 464
    LD DE,11
    JR Z,HasSize
    PUSH HL
    LD A,2
    CALL Memory::Release
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC DE
    POP HL
    HasSize:
.else
    LD DE,10
    EX DE,HL
    CALL NZ,PopWord
    EX DE,HL
    INC DE
.endif
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX [SP],HL
.if MODEL = 464
    CALL Math::MultiplyUnsigned
.else
    CALL Integers::MultiplyUnsigned
.endif
    JP C,RaiseSubscriptOutOfRange
    EX DE,HL                            ; DE = the size of all elements so far
    POP HL
    DJNZ NextDimension
    LD B,D
    LD C,E
    LD D,H
    LD E,L
    CALL Memory::MakeRoom               ; makes room for the elements
    LD [Memory::ArraysEnd],HL
    PUSH BC
    Clear:
    DEC HL
    LD [HL],0
    DEC BC
    LD A,B
    OR C
    JR NZ,Clear
    POP BC
    POP HL
    LD E,[HL]
.if MODEL = 464
    LD D,0
.else
    LD D,A
.endif
    EX DE,HL
    ADD HL,HL                           ; 2 bytes for each dimension, and 1 for their number
    INC HL
    ADD HL,BC
    EX DE,HL
    DEC HL
    DEC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX [SP],HL
    EX DE,HL
    LD A,[Values::Type]
    CALL GetArrayList
    CALL Insert
    POP DE
    POP HL
    RET
.endproc

.if MODEL != 464

;; Takes a word from <Memory::Stack>.
;; Out: HL = the word
;; Keeps: BC, DE
.proc PopWord
    LD A,2
    CALL Memory::Release
    LD A,[HL]                           ; HL = the word
    INC HL
    LD H,[HL]
    LD L,A
    RET
.endproc

.endif

;; Reads a name in a program. If its offset isn't known, it puts the name on <Memory::Stack>, sets <Name> to it, and has
;; both put back when the caller returns.
;; In: HL = the text
;; Out: carry = set and DE = the offset; carry = clear and DE = the name's place in the program; HL = the text after the
;;   name; <Values::Type> = its type; C = its first letter if it isn't known
.proc GetName
    CALL SetTypeFromCode
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JR Z,IsNotKnown
    Skip:
    INC HL
    LD A,[HL]
    RLA
    JR NC,Skip
    CALL Statements::GetNext
    SCF
    RET
    IsNotKnown:
    DEC HL
    DEC HL
    EX DE,HL
    POP BC                              ; the caller
    LD HL,[Name]
    PUSH HL
    LD HL,PutBack
    PUSH HL
    PUSH BC
    EX DE,HL
.if MODEL = 464
    JR CopyName
.else
    PUSH HL
    CALL CopyName
    LD [Name],DE
    POP DE
    RET
.endif
.endproc

;; Puts <Name> and <Memory::StackPointer> back when the caller of <GetName> returns.
;; Keeps: AF, BC, DE, HL
.proc PutBack
    PUSH HL
    LD HL,[Name]
    CALL Memory::Release::SetPointer
    POP HL
    EX [SP],HL
    LD [Name],HL
    POP HL
    RET
.endproc

;; Copies a name to <Memory::Stack> in capitals, and finds its type.
;; In: HL = the name's place in the program
;; Out: HL = the text after the name; DE = the copy on the 664 and 6128, and the name's place on the 464
.proc CopyName
    PUSH HL
    LD A,[HL]
    INC HL
    INC HL
    INC HL
    LD C,[HL]
    RES 5,C                             ; to a capital
.if MODEL != 464
    EX [SP],HL
.endif
    CP Code::INTEGER_NAME_WITHOUT_SUFFIX
    JR C,HasType
    LD A,C
    AND $1F
    ADD A,<(DefaultTypes-1)
    LD E,A
    ADC A,>(DefaultTypes-1)
    SUB E
    LD D,A
    LD A,[DE]
    LD [Values::Type],A
.if MODEL = 464
    EX [SP],HL
    LD [HL],Code::NAME
    CP Type::REAL
    JR Z,HasTypeInLine
    ADD A,Code::INTEGER_NAME_WITHOUT_SUFFIX-Type::INTEGER ; the program's line keeps the type
    LD [HL],A
    HasTypeInLine:
    EX [SP],HL
    HasType:
    EX DE,HL
    LD A,40
    CALL Memory::Allocate
    LD [Name],HL
.else
    LD [HL],Code::NAME
    CP Type::REAL
    JR Z,HasType
    ADD A,Code::INTEGER_NAME_WITHOUT_SUFFIX-Type::INTEGER ; the program's line keeps the type
    LD [HL],A
    HasType:
    POP DE
    LD A,40
    CALL Memory::Allocate
    PUSH HL
.endif
    LD B,MOST_IN_NAME+1
    Next:
    DEC B
.if MODEL = 464
    JP Z,RaiseSyntaxError
.else
    JP Z,Errors::RaiseSyntaxError
.endif
    LD A,[DE]
    INC DE
    AND $DF                             ; to a capital
    LD [HL],A
    INC HL
    RLA
    JR NC,Next
    CALL Memory::Release::SetPointer
    EX DE,HL
    DEC HL
    POP DE
    JP Statements::GetNext
.endproc

;; Sets <Values::Type> from the code before a name in a program.
;; In: HL = the text
;; Keeps: BC, DE, HL
.proc SetTypeFromCode
    LD A,[HL]
    CP Code::INTEGER_NAME_WITHOUT_SUFFIX
    JR C,HasSuffix
    ADD A,<(Type::INTEGER-Code::INTEGER_NAME_WITHOUT_SUFFIX)
    HasSuffix:
    CP Code::REAL_NAME
    JR Z,IsReal
    JR NC,RaiseSyntaxError
    CP Type::INTEGER
    JR NC,Set
    RaiseSyntaxError:
.if MODEL = 464
    JP Variables::RaiseSyntaxError
.else
    JP Errors::RaiseSyntaxError
.endif
    IsReal:
    LD A,Type::REAL
    Set:
    LD [Values::Type],A
    RET
.endproc

;; Makes the lists of arrays anew.
.proc RebuildArrayLists
    CALL ForgetArrays
    LD HL,[Memory::ArraysEnd]
    EX DE,HL
    LD HL,[Memory::Arrays]
    Next:
    CALL Helpers::CompareDe
    RET Z
    PUSH DE
.if MODEL = 464
    CALL Search::GetTypeByte
.else
    CALL GetTypeByte
.endif
    LD A,[HL]
    INC HL
    AND 7
    INC A
    PUSH HL
    CALL GetArrayList
    CALL Insert
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    ADD HL,DE
    POP DE
    JR Next
.endproc

;; ERASE: erases arrays.
.proc EraseStatement
    CALL Program::ForgetVariables
    Next:
    CALL EraseArray
    CALL Statements::SkipComma
    JR C,Next
    RET
.endproc

.if MODEL = 464

.proc EraseArray
    CALL GetName
    PUSH HL
    LD A,[Values::Type]
    CALL GetArrayList
    CALL Search
    PUSH HL
    EX DE,HL
    LD E,Error::IMPROPER_ARGUMENT
    JP NC,Errors::Raise
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    ADD HL,DE
    EX DE,HL
    LD HL,[Memory::ArraysEnd]
    CALL Helpers::Subtract              ; HL = the size of what is after it; DE = the byte after it
    EX [SP],HL
    POP BC
    EX DE,HL
    LD A,B
    OR C
    CALL NZ,Helpers::CopyUp
    EX DE,HL
    LD [Memory::ArraysEnd],HL
    CALL RebuildArrayLists
    POP HL
    RET
.endproc

.else

.proc EraseArray
    CALL GetName
    PUSH HL
    LD A,[Values::Type]
    CALL GetArrayList
    CALL Search
    JP NC,Errors::RaiseImproperArgument
    EX DE,HL
    LD C,[HL]                           ; the size of what follows
    INC HL
    LD B,[HL]
    INC HL
    ADD HL,BC
    CALL Helpers::GetDistance           ; HL = the byte after it, and BC = the size with the name
    CALL Memory::RemoveBytes
    CALL Memory::MoveArraysEnd
    CALL RebuildArrayLists
    POP HL
    RET
.endproc

.endif

;; No DEF FN is being worked out.
.proc ForgetCalls
    LD HL,0
    LD [CurrentCall],HL
    LD [NewCall],HL
    RET
.endproc

;; Makes a <FunctionCall> for a function that is going to be worked out.
;; Keeps: HL
.proc BeginCall
.if MODEL = 464
    PUSH HL
    LD HL,[CurrentCall]
.endif
    PUSH HL
    LD HL,[NewCall]
    EX DE,HL
    LD A,FunctionCall::SIZE
    CALL Memory::Allocate
    LD [NewCall],HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
.if MODEL = 464
    POP DE
.else
    LD DE,[CurrentCall]
.endif
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    RET
.endproc

;; Makes the parameters of the new <FunctionCall> known.
;; Keeps: DE, HL
.proc UseParameters
    PUSH HL
    LD HL,[NewCall]
    LD [CurrentCall],HL
    POP HL
    RET
.endproc

;; Takes the last <FunctionCall> away with its parameters.
.proc EndCall
.if MODEL = 464
    PUSH HL
.endif
    LD HL,[NewCall]
    CALL Memory::Release::SetPointer
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
.if MODEL = 464
    EX DE,HL
    LD [NewCall],HL
    EX DE,HL
.else
    LD [NewCall],DE
.endif
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [CurrentCall],HL
.if MODEL = 464
    POP HL
.endif
    RET
.endproc

;; Makes a parameter of a function. Its value goes to <Memory::Stack>.
;; In: HL = the text, at the parameter's name
;; Out: HL = the text after the name; DE = where its value goes; B = its type
.proc AddParameter
    PUSH HL
    LD A,2                              ; the next one's offset
    CALL Memory::Allocate
    EX [SP],HL
    CALL SetTypeFromCode
    CALL CopyName
    EX [SP],HL
    EX DE,HL
    LD HL,[NewCall]
    INC HL
    INC HL
    LD BC,0
    CALL Insert
    LD A,[Values::Type]
    LD B,A
    INC A
    CALL Memory::Allocate
    LD A,B
    DEC A
    LD [HL],A
    INC HL
    EX DE,HL
    POP HL
    RET
.endproc

;; Calls a routine for each string of the variables, arrays and parameters that isn't empty.
;; In: DE = the routine; it gets A = the string's length, BC = its address and DE = where the address's high byte is
;; Keeps: DE
.proc ForEachString
    LD HL,[NewCall]
    NextCall:
    LD A,H
    OR L
    JR Z,NextIsVariables
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    LD BC,0
    CALL CallForList
    POP HL
    JR NextCall
    NextIsVariables:
    LD BC,LETTERS<<8|'A'
    NextList:
    PUSH BC
    LD A,C
    CALL GetList
    CALL CallForList
    POP BC
    INC C
.if MODEL = 464
    DEC B
    JR NZ,NextList
    LD A,Type::STRING
    CALL GetArrayList
    NextArray:
.else
    DJNZ NextList
    LD A,Type::STRING
    CALL GetArrayList
    PUSH HL
    NextArray:
    POP HL
.endif
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    OR C
    RET Z
    LD HL,[Memory::Arrays]
    DEC HL
    ADD HL,BC
    PUSH HL
    PUSH DE
.if MODEL = 464
    CALL Search::GetTypeByte
.else
    CALL GetTypeByte
.endif
    POP DE
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    ADD HL,BC
    EX [SP],HL                          ; on the stack: the byte after the array
    LD C,[HL]
    INC HL
    LD B,0
    ADD HL,BC                           ; past the sizes of the dimensions
    ADD HL,BC
    POP BC
    NextElement:
.if MODEL = 464
    CALL Helpers::CompareBc             ; BC = the byte after the array
    JR Z,ArrayIsDone
    CALL CallForOne
    INC HL
    INC HL
    INC HL
    JR NextElement
    ArrayIsDone:
    POP HL
    JR NextArray
.else
    CALL Helpers::CompareBc
    JR Z,NextArray
    CALL CallForOne
    INC HL
    JR NextElement
.endif
.endproc

;; Does the same for the variables in a list.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the routine
;; Keeps: DE
.proc CallForList
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    OR H
    RET Z
    ADD HL,BC
    PUSH HL
    PUSH DE
.if MODEL = 464
    CALL Search::GetTypeByte
.else
    CALL GetTypeByte
.endif
    POP DE
    LD A,[HL]
    INC HL
    AND 7
    CP Type::STRING-1
    CALL Z,CallForOne
    POP HL
    JR CallForList
.endproc

;; Does the same for a string.
;; In: HL = where its length and address are; DE = the routine
;; Keeps: BC, DE
.proc CallForOne
    PUSH BC
    PUSH DE
.if MODEL = 464
    PUSH HL
.endif
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
.if MODEL != 464
    PUSH HL
.endif
    EX DE,HL
    OR A
    CALL NZ,Helpers::JumpToHl
    POP HL
    POP DE
    POP BC
    RET
.endproc

.if MODEL = 664

    .byte $C7                           ; not used

.endif

.endscope
