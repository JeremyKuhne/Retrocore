; retrocore: style=strict

;; Variables: finds them, takes parts of arrays and strings, and assigns to them.
;;
;; In memory a variable starts with its name's first letter in bits 4 to 0 and its kind in bits 7 to 5, as
;; <VARIABLE_KIND> says.

;; Looks for a variable by its name in the text, first among the arguments of a function that is being calculated.
;;
;; An argument that is a string goes on the calculator's stack here; for a number, HL = the byte before its value.
;; Out: carry = set if it isn't there; zero = set for an array, for a string among the variables, and for a string's
;; name or one letter with a `(` after it that isn't looked for or isn't there; C = the kind in bits 6 and 5, with the
;; letter, or with bit 7 set if the syntax is checked; HL = its first byte, or the last letter of a long name, or the
;; name in the text if it isn't there; Flags = <IS_NUMBER> has its type
;; Errors: Nonsense in BASIC
;; Also: LOOK_VARS (SPECROM)
.proc LookUpVariable
    SET IS_NUMBER,[IY+Flags-ErrorNumber]
    RST $18
    CALL IsLetter
    JP NC,GetNumber::Nonsense
    PUSH HL
    AND $1F
    LD C,A
    RST $20
    PUSH HL                             ; the second character
    CP '('
    JR Z,Search                         ; kind 0: an array of numbers
    SET 6,C                             ; a string has bit 6 only
    CP '$'
    JR Z,String
    SET 5,C                             ; a number has bits 6 and 5
    CALL IsLetterOrDigit
    JR NC,TestFunction
    ;; Also: V_CHAR (SPECROM)
    NextLetter:
    CALL IsLetterOrDigit
    JR NC,Search
    RES 6,C                             ; a long name has bit 5 only
    RST $20
    JR NextLetter
    ;; Also: V_STR_VAR (SPECROM)
    String:
    RST $20
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    ;; Also: V_TEST_FN (SPECROM)
    TestFunction:
    LD A,[FunctionArguments+1]
    AND A
    JR Z,Search
    CALL IsRunning
    JP NZ,FindArgument
    ;; Also: V_RUN_SYN (SPECROM)
    Search:
    LD B,C
    CALL IsRunning
    JR NZ,Running
    LD A,C
    AND VARIABLE_KIND
    SET 7,A
    LD C,A
    JR AtBracket
    ;; Also: V_RUN (SPECROM)
    Running:
    LD HL,[VariablesStart]
    ;; Also: V_EACH (SPECROM)
    NextVariable:
    LD A,[HL]
    AND $7F
    JR Z,NotFound                       ; the variables' end
    CP C
    JR NZ,GoOn
    RLA                                 ; bit 6 of the name goes to carry, bit 5 to the sign
    ADD A,A
    JP P,FoundVariable                  ; an array or a string
    JR C,FoundVariable                  ; a number with a name of one letter
    POP DE                              ; the second character
    PUSH DE
    PUSH HL
    ;; Also: V_MATCHES (SPECROM)
    NextCharacter:
    INC HL
    ;; Also: V_SPACES (SPECROM)
    SkipSpaces:
    LD A,[DE]
    INC DE
    CP ' '
    JR Z,SkipSpaces
    OR $20                              ; lower case
    CP [HL]
    JR Z,NextCharacter
    OR $80                              ; the last letter in memory has bit 7
    CP [HL]
    JR NZ,NotThisOne
    LD A,[DE]
    CALL IsLetterOrDigit
    JR NC,FoundLongName                 ; it is the text's last, too
    ;; Also: V_GET_PTR (SPECROM)
    NotThisOne:
    POP HL
    ;; Also: V_NEXT (SPECROM)
    GoOn:
    PUSH BC
    CALL FindNext
    EX DE,HL
    POP BC
    JR NextVariable
    ;; Also: V_80_BYTE (SPECROM)
    NotFound:
    SET 7,B                             ; B's bit 7 will be carry
    ;; Also: V_SYNTAX (SPECROM)
    AtBracket:
    POP DE
    RST $18
    CP '('
    JR Z,SkipName
    SET 5,B
    JR Done
    ;; Also: V_FOUND_1 (SPECROM)
    FoundLongName:
    POP DE
    ;; Also: V_FOUND_2 (SPECROM)
    FoundVariable:
    POP DE
    POP DE                              ; the name's start
    PUSH HL
    RST $18
    ;; Also: V_PASS (SPECROM)
    SkipName:
    CALL IsLetterOrDigit
    JR NC,Done
    RST $20
    JR SkipName
    ;; Also: V_END (SPECROM)
    Done:
    POP HL
    RL B                                ; B's bit 7 = not found, bit 5 = a number
    BIT 6,B
    RET
.endproc

;; Looks for a variable among a function's arguments. If it isn't there, goes on with <LookUpVariable::Search>.
;; Also: STK_F_ARG (SPECROM)
.proc FindArgument
    LD HL,[FunctionArguments]
    LD A,[HL]
    CP ')'
    JP Z,LookUpVariable::Search
    ;; Also: SFA_LOOP (SPECROM)
    NextArgument:
    LD A,[HL]
    OR %01100000                        ; as a number
    LD B,A
    INC HL
    LD A,[HL]
    CP Control::NUMBER
    JR Z,Compare
    DEC HL
    CALL NextNonSpace                   ; to the `$`
    INC HL
    RES 5,B
    ;; Also: SFA_CP_VR (SPECROM)
    Compare:
    LD A,B
    CP C
    JR Z,Found
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    CALL NextNonSpace
    CP ')'
    JP Z,LookUpVariable::Search
    CALL NextNonSpace
    JR NextArgument
    ;; Also: SFA_MATCH (SPECROM)
    Found:
    BIT 5,C
    JR NZ,Done                          ; a number: HL = the byte before its value
    INC HL
    LD DE,[CalculatorTop]
    CALL CopyNumber                     ; a string's address and length
    EX DE,HL
    LD [CalculatorTop],HL
    ;; Also: SFA_END (SPECROM)
    Done:
    POP DE                              ; the second character and the first
    POP DE
    XOR A                               ; zero and carry = clear: all is done
    INC A
    RET
.endproc

;; Gets a string, or an element of an array, by the subscripts in the text. When the syntax is checked, reads them only.
;; In: HL, C = what <LookUpVariable> gave
;; Out: HL = the byte before a number's value; CalculatorStack = a string
;; Errors: Subscript wrong, Nonsense in BASIC, Out of memory
;; Also: STK_VAR (SPECROM)
.proc GetElement
    XOR A
    LD B,A
    BIT 7,C                             ; the syntax is checked
    JR NZ,Start
    BIT 7,[HL]
    JR NZ,Array
    INC A                               ; A = 1
    ;; Also: SV_SIMPLE_S (SPECROM)
    WholeString:
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    EX DE,HL
    CALL PushPart::PushString
    RST $18
    JP TestSlice
    ;; Also: SV_ARRAYS (SPECROM)
    Array:
    INC HL
    INC HL
    INC HL
    LD B,[HL]                           ; B = the dimensions
    BIT 6,C
    JR Z,HaveDimensions
    DEC B                               ; the last one of a string array is the strings' length
    JR Z,WholeString                    ; it is a string of a fixed length
    EX DE,HL
    RST $18
    CP '('
    JR NZ,SubscriptWrong
    EX DE,HL
    ;; Also: SV_PTR (SPECROM)
    HaveDimensions:
    EX DE,HL                            ; DE = the byte that counts them
    JR Start
    ;; Also: SV_COMMA (SPECROM)
    AfterSubscript:
    PUSH HL
    RST $18
    POP HL
    CP ','
    JR Z,NextSubscript
    BIT 7,C
    JR Z,SubscriptWrong
    BIT 6,C
    JR NZ,TestStringEnd
    CP ')'
    JR NZ,TestError
    RST $20
    RET
    ;; Also: SV_CLOSE (SPECROM)
    TestStringEnd:
    CP ')'
    JR Z,AfterBracket
    CP Token::TO
    JR NZ,TestError
    ;; Also: SV_CH_ADD (SPECROM)
    SliceNext:
    RST $18
    DEC HL                              ; back before the TO
    LD [TextPointer],HL
    JR Slice
    ;; Also: SV_COUNT (SPECROM)
    Start:
    LD HL,0                             ; the elements passed
    ;; Also: SV_LOOP (SPECROM)
    NextSubscript:
    PUSH HL
    RST $20
    POP HL
    LD A,C
    CP $C0                              ; an array of strings, when the syntax is checked
    JR NZ,TakeOne
    RST $18
    CP ')'
    JR Z,AfterBracket
    CP Token::TO
    JR Z,SliceNext
    ;; Also: SV_MULT (SPECROM)
    TakeOne:
    PUSH BC
    PUSH HL
    CALL GetDimension                   ; DE = the dimension
    EX [SP],HL                          ; the elements go to HL and then DE
    EX DE,HL
    CALL TakeSubscript
    JR C,SubscriptWrong
    DEC BC                              ; from 0
    CALL MultiplySizes                  ; elements * dimension
    ADD HL,BC
    POP DE
    POP BC
    DJNZ AfterSubscript
    BIT 7,C
    ;; Also: SV_RPT_C (SPECROM)
    TestError:
    JR NZ,SliceString::Error
    PUSH HL
    BIT 6,C
    JR NZ,StringElement
    LD B,D                              ; BC = the last dimension's address
    LD C,E
    RST $18
    CP ')'
    JR Z,Number
    ;; Also: REPORT_3 (SPECROM)
    SubscriptWrong:
    RST $08
    .byte ErrorCode::BAD_SUBSCRIPT
    ;; Also: SV_NUMBER (SPECROM)
    Number:
    RST $20
    POP HL
    LD DE,NUMBER_SIZE
    CALL MultiplySizes
    ADD HL,BC
    RET
    ;; Also: SV_ELEM_S (SPECROM)
    StringElement:
    CALL GetDimension                   ; DE = the strings' length
    EX [SP],HL
    CALL MultiplySizes
    POP BC
    ADD HL,BC
    INC HL                              ; HL = the text
    LD B,D
    LD C,E
    EX DE,HL
    CALL PushPart
    RST $18
    CP ')'
    JR Z,AfterBracket
    CP ','
    JR NZ,SubscriptWrong
    ;; Also: SV_SLICE (SPECROM)
    Slice:
    CALL SliceString
    ;; Also: SV_DIM (SPECROM)
    AfterBracket:
    RST $20
    ;; Also: SV_SLICE_ (SPECROM)
    TestSlice:
    CP '('
    JR Z,Slice
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    RET
.endproc

;; Takes a part of a string, at a `(` with TO, one number, or nothing.
;; In: CalculatorStack = the string, if the program runs
;; Out: CalculatorStack = the part; TextPointer = the `)`
;; Errors: Subscript wrong, Nonsense in BASIC
;; Also: SLICING (SPECROM)
.proc SliceString
    CALL IsRunning
    CALL NZ,PopFive
    RST $20
    CP ')'
    JR Z,PushIfRunning                  ; all of it
    PUSH DE
    XOR A                               ; no error so far
    PUSH AF
    PUSH BC
    LD DE,1                             ; the first character, if left out
    RST $18
    POP HL                              ; HL = the length: the last one, if left out
    CP Token::TO
    JR Z,Second
    POP AF
    CALL TakeSubscript::Also
    PUSH AF
    LD D,B
    LD E,C
    PUSH HL
    RST $18
    POP HL
    CP Token::TO
    JR Z,Second
    CP ')'
    ;; Also: SL_RPT_C (SPECROM)
    Error:
    JP NZ,GetNumber::Nonsense
    LD H,D                              ; one number is both
    LD L,E
    JR Cut
    ;; Also: SL_SECOND (SPECROM)
    Second:
    PUSH HL
    RST $20
    POP HL
    CP ')'
    JR Z,Cut
    POP AF
    CALL TakeSubscript::Also
    PUSH AF
    RST $18
    LD H,B
    LD L,C
    CP ')'
    JR NZ,Error
    ;; Also: SL_DEFINE (SPECROM)
    Cut:
    POP AF                              ; A = negative if a number was wrong
    EX [SP],HL
    ADD HL,DE
    DEC HL
    EX [SP],HL                          ; the part's address, for the string's
    AND A
    SBC HL,DE
    LD BC,0
    JR C,Push                           ; the end is before the start: an empty string
    INC HL
    AND A
    JP M,GetElement::SubscriptWrong     ; a number was wrong
    LD B,H
    LD C,L
    ;; Also: SL_OVER (SPECROM)
    Push:
    POP DE
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    ;; Also: SL_STORE (SPECROM)
    PushIfRunning:
    CALL IsRunning
    RET Z
.endproc

;; Puts a string on the calculator's stack that isn't a whole variable.
;; In: DE = the text; BC = the length
;; Errors: Out of memory
;; Also: STK_ST_0 (SPECROM)
.proc PushPart
    XOR A
    ;; Puts a string on the calculator's stack: A = 1 for a whole variable, or 0.
    ;; Also: STK_STO__S (SPECROM)
    PushString:
    RES IS_NUMBER,[IY+Flags-ErrorNumber]
    ;; Puts A, E, D, C, B on the calculator's stack.
    ;; Also: STK_STORE (SPECROM)
    PushFive:
    PUSH BC
    CALL TestRoomForFive
    POP BC
    LD HL,[CalculatorTop]
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [CalculatorTop],HL
    RET
.endproc

;; Takes a number for a subscript or a part of a string, and tests that it is from 1 to a limit.
;; In: HL = the limit
;; Out: BC = the number; carry = set if it is wrong
;; Errors: Integer out of range
;; Also: INT_EXP1 (SPECROM)
.proc TakeSubscript
    XOR A
    ;; Does it with the errors so far in A, 0 if there were none; they come back in A.
    ;; Also: INT_EXP2 (SPECROM)
    Also:
    PUSH DE
    PUSH HL
    PUSH AF
    CALL GetNumber
    POP AF
    CALL IsRunning
    JR Z,Restore
    PUSH AF
    CALL GetWord
    POP DE                              ; D = the errors
    LD A,B
    OR C
    SCF
    JR Z,Collect                        ; 0 is wrong
    POP HL
    PUSH HL
    AND A
    SBC HL,BC
    ;; Also: I_CARRY (SPECROM)
    Collect:
    LD A,D
    SBC A,0                             ; not 0 for an error, now or before
    ;; Also: I_RESTORE (SPECROM)
    Restore:
    POP HL
    POP DE
    RET
.endproc

;; Gets the word after an address.
;; In: DE = the address
;; Out: DE = the word; HL = the address of its high byte
;; Also: DE_DE_1 (SPECROM)
.proc GetDimension
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

;; Multiplies HL by DE, if the program runs.
;; In: HL, DE = the two
;; Out: HL = the product
;; Errors: Out of memory
;; Also: GET_HL_DE (SPECROM)
.proc MultiplySizes
    CALL IsRunning
    RET Z
    CALL MultiplyWords
    JP C,TestRoom::OutOfMemory
    RET
.endproc

;; Assigns the value on the calculator's stack to a variable, for LET, READ, FOR and INPUT.
;; In: AssignedVariable, StringLength, AssignmentFlags = the variable
;; Out: HL = a number's value, there
;; Errors: Out of memory
;; Also: LET (SPECROM)
.proc Assign
    LD HL,[AssignedVariable]
    BIT NEW_VARIABLE,[IY+AssignmentFlags-ErrorNumber]
    JR Z,Exists

    ; A new variable of a number: C = its size.
    LD BC,NUMBER_SIZE
    ;; Also: L_EACH_CH (SPECROM)
    CountLetter:
    INC BC
    ;; Also: L_NO_SP (SPECROM)
    NextCharacter:
    INC HL
    LD A,[HL]
    CP ' '
    JR Z,NextCharacter
    JR NC,TestLetter
    CP Control::INK
    JR C,MakeVariable
    CP Control::AT
    JR NC,MakeVariable
    INC HL                              ; goes past a color's number too
    JR NextCharacter
    ;; Also: L_TEST (SPECROM)
    TestLetter:
    CALL IsLetterOrDigit
    JR C,CountLetter
    CP '$'
    JP Z,NewString
    ;; Also: L_SPACES (SPECROM)
    MakeVariable:
    LD A,C
    LD HL,[EditLine]
    DEC HL                              ; the variables' end mark
    CALL MakeRoom
    INC HL
    INC HL
    EX DE,HL
    PUSH DE
    LD HL,[AssignedVariable]
    DEC DE
    SUB NUMBER_SIZE+1
    LD B,A                              ; B = the letters after the first
    JR Z,StoreName
    ;; Also: L_CHAR (SPECROM)
    CopyLetter:
    INC HL
    LD A,[HL]
    CP '!'
    JR C,CopyLetter
    OR $20                              ; lower case
    INC DE
    LD [DE],A
    DJNZ CopyLetter
    OR $80                              ; on the last one
    LD [DE],A
    LD A,$C0                            ; makes the kind 101 of 011
    ;; Also: L_SINGLE (SPECROM)
    StoreName:
    LD HL,[AssignedVariable]
    XOR [HL]
    OR $20
    POP HL
    CALL StoreFirst
    ;; Also: L_NUMERIC (SPECROM)
    StoreNumber:
    PUSH HL                             ; the byte after the value
    RST $28
    .byte CalcOp::DELETE                ; DE = the value on the stack
    .byte CalcOp::END
    POP HL
    LD BC,NUMBER_SIZE
    AND A
    SBC HL,BC
    JR Copy
    ;; Also: L_EXISTS (SPECROM)
    Exists:
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,ExistingString
    LD DE,NUMBER_SIZE+1
    ADD HL,DE
    JR StoreNumber
    ;; Also: L_DELETE_S (SPECROM)
    ExistingString:
    LD HL,[AssignedVariable]
    LD BC,[StringLength]
    BIT WHOLE_STRING,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,ReplaceString                 ; a whole one

    ; A part of a string, or an element of an array, keeps its length: the new text is cut, or gets spaces.
    LD A,B
    OR C
    RET Z
    PUSH HL
    RST $30
    PUSH DE
    PUSH BC
    LD D,H
    LD E,L
    INC HL
    LD [HL],' '
    LDDR
    PUSH HL
    CALL PopFive
    POP HL
    EX [SP],HL
    AND A
    SBC HL,BC                           ; carry = set if the new text is longer
    ADD HL,BC
    JR NC,Fill
    LD B,H
    LD C,L
    ;; Also: L_LENGTH (SPECROM)
    Fill:
    EX [SP],HL                          ; the length, for the workspace's start
    EX DE,HL
    LD A,B
    OR C
    JR Z,CopyBack
    LDIR
    ;; Also: L_IN_W_S (SPECROM)
    CopyBack:
    POP BC
    POP DE
    POP HL
    ;; Copies BC bytes from DE to HL; HL stays.
    ;; Also: L_ENTER (SPECROM)
    Copy:
    EX DE,HL
    LD A,B
    OR C
    RET Z
    PUSH DE
    LDIR
    POP HL
    RET
    ;; The new one is made first, and then the old one goes.
    ;; Also: L_ADD_S (SPECROM)
    ReplaceString:
    DEC HL                              ; its first byte
    DEC HL
    DEC HL
    LD A,[HL]
    PUSH HL
    PUSH BC
    CALL MakeString
    POP BC
    POP HL
    INC BC                              ; and the name and the length
    INC BC
    INC BC
    JP Reclaim
    ;; Also: L_NEW_S (SPECROM)
    NewString:
    LD A,$DF                            ; makes the kind 010
    LD HL,[AssignedVariable]
    AND [HL]
    ;; Makes a string variable with the name in A from the string on the calculator's stack.
    ;; Also: L_STRING (SPECROM)
    MakeString:
    PUSH AF
    CALL PopFive
    EX DE,HL
    ADD HL,BC
    PUSH BC
    DEC HL
    LD [AssignedVariable],HL            ; the text's end; the move may change it
    INC BC
    INC BC
    INC BC
    LD HL,[EditLine]
    DEC HL
    CALL MakeRoom
    LD HL,[AssignedVariable]
    POP BC
    PUSH BC
    INC BC
    LDDR
    EX DE,HL
    INC HL
    POP BC
    LD [HL],B
    DEC HL
    LD [HL],C
    POP AF
    ;; Stores A before HL.
    ;; Out: HL = the variables' end mark
    ;; Also: L_FIRST (SPECROM)
    StoreFirst:
    DEC HL
    LD [HL],A
    LD HL,[EditLine]
    DEC HL
    RET
.endproc

;; Takes five bytes off the calculator's stack: a string.
;; Out: A = 1 for a whole variable; DE = the text; BC = its length
;; Also: STK_FETCH (SPECROM)
.proc PopFive
    LD HL,[CalculatorTop]
    DEC HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    LD A,[HL]
    LD [CalculatorTop],HL
    RET
.endproc

;; The statement DIM: makes an array, in place of one with the same name.
;;
;; After the name are two bytes with the length of all that follows, the number of dimensions, a word for each, and the
;; elements.
;; Errors: Nonsense in BASIC, Subscript wrong, Out of memory
;; Also: DIM (SPECROM)
.proc DimStatement
    CALL LookUpVariable
    ;; Also: D_RPORT_C (SPECROM)
    Error:
    JP NZ,GetNumber::Nonsense
    CALL IsRunning
    JR NZ,Running
    RES 6,C                             ; checks a string array as one of numbers
    CALL GetElement
    CALL EndOfStatement
    ;; Also: D_RUN (SPECROM)
    Running:
    JR C,SetKind                        ; there is none
    PUSH BC
    CALL FindNext
    CALL Reclaim
    POP BC
    ;; Also: D_LETTER (SPECROM)
    SetKind:
    SET 7,C                             ; the kinds 100 and 110
    LD B,0                              ; B counts the dimensions
    PUSH BC
    LD HL,1                             ; a character
    BIT 6,C
    JR NZ,HaveSize
    LD L,NUMBER_SIZE
    ;; Also: D_SIZE (SPECROM)
    HaveSize:
    EX DE,HL                            ; DE = the bytes so far
    ;; Also: D_NO_LOOP (SPECROM)
    NextDimension:
    RST $20
    LD H,$FF                            ; any size from 1 to 65280 or a little more
    CALL TakeSubscript
    JP C,GetElement::SubscriptWrong
    POP HL                              ; the count and the name
    PUSH BC                             ; the dimension stays on the machine's stack
    INC H
    PUSH HL
    LD H,B
    LD L,C
    CALL MultiplySizes
    EX DE,HL
    RST $18
    CP ','
    JR Z,NextDimension
    CP ')'
    JR NZ,Error
    RST $20
    POP BC                              ; B = the dimensions, C = the name
    LD A,C
    LD L,B
    LD H,0
    INC HL
    INC HL
    ADD HL,HL                           ; HL = 4+2B: the name, the length, the count and the words
    ADD HL,DE
    JP C,TestRoom::OutOfMemory
    PUSH DE                             ; the elements' bytes
    PUSH BC
    PUSH HL
    LD B,H
    LD C,L
    LD HL,[EditLine]
    DEC HL
    CALL MakeRoom
    INC HL
    LD [HL],A
    POP BC
    DEC BC                              ; less the name and the length
    DEC BC
    DEC BC
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP BC
    LD A,B
    INC HL
    LD [HL],A
    LD H,D                              ; HL = the last byte
    LD L,E
    DEC DE
    LD [HL],0
    BIT 6,C
    JR Z,Clear
    LD [HL],' '                         ; for strings
    ;; Also: DIM_CLEAR (SPECROM)
    Clear:
    POP BC
    LDDR
    ;; Also: DIM_SIZES (SPECROM)
    StoreDimension:
    POP BC
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC HL
    DEC A
    JR NZ,StoreDimension
    RET
.endproc

;; Tests whether a character is a letter or a digit.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHANUM (SPECROM)
.proc IsLetterOrDigit
    CALL IsNotDigit
    CCF
    RET C
.endproc

;; Tests whether a character is a letter.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHA (SPECROM)
.proc IsLetter
    CP 'A'
    CCF
    RET NC
    CP 'Z'+1
    RET C
    CP 'a'
    CCF
    RET NC
    CP 'z'+1
    RET
.endproc
