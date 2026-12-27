; retrocore: style=strict

;; THE STATEMENTS FOR TEXT WITH KANJI, AND CALL PALETTE ($6CAD-$7233)
;;
;; BASIC's own string functions count bytes. These know that a character of shift JIS can have two. They are statements,
;; not functions, so each has the variable for its result first: `CALL KLEN(N,A$)`. A string for a result is made
;; in <LineBuffer>, and a number in <Accumulator>. They work without the kanji mode as well.

;; `CALL AKCNV(variable,string)`: makes characters of one byte into those of two. What has none of two bytes stays.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc AkcnvStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH DE
    LD C,0
    LD A,B
    AND A
    JR Z,Finish
    LD DE,LineBuffer
    PUSH HL
    POP IX
    NextCharacter:
    LD A,[IX]
    INC IX
    CALL IsSingleByte
    JP NC,CopyTwo
    CALL SingleToJis
    JR C,PutLast

    ; The JIS code is made into shift JIS, and its two bytes are stored.
    PUSH BC
    LD B,H
    LD C,L
    CALL JisToSjis
    LD H,B
    LD L,C
    POP BC
    LD A,H
    LD [DE],A
    INC DE
    INC C
    LD A,L
    JR PutLast
    CopyTwo:
    LD [DE],A
    INC DE
    INC C
    JP Z,TypeMismatch::StringTooLong
    DEC B
    JR Z,Finish
    LD A,[IX]
    INC IX
    PutLast:
    LD [DE],A
    INC DE
    INC C
    JP Z,TypeMismatch::StringTooLong
    DJNZ NextCharacter

    ; The variable gets the string, and the text goes on after the bracket.
    Finish:
    POP HL
    EX [SP],HL
    LD A,C
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; Finds the JIS code of a character of one byte: katakana for the half-wide ones, together with a sound mark that
;; follows. A stays if there is no code.
;; In:    A = the character, B = the characters left, with this one, IX = the address after it
;; Out:   HL = the JIS code, carry = set if there is none, IX = one further on and B = one less if a sound
;;   mark was used
;; Keeps: C, DE
.proc SingleToJis
    CP $A6
    JR C,SignToJis
    CP $B0
    JR Z,SignToJis
    CP $DE
    JR NC,SignToJis
    CP $DC                              ; wa has two entries in <HalfKana>, and the first is the small one
    LD HL,$256F
    RET Z
    CP $B3                              ; u, which has no place next to it for its sound mark
    JR NZ,Search
    LD A,B
    DEC A
    LD HL,$2526
    RET Z
    LD A,[IX]
    CP $DE
    SCF
    CCF
    RET NZ
    INC IX
    DEC B
    LD HL,$2574
    RET

    ; The place in <HalfKana> is the second byte of the code.
    Search:
    PUSH DE
    LD E,$20
    LD HL,HalfKana - 2
    NextEntry:
    INC E
    INC HL
    INC HL
    CP [HL]
    JR NZ,NextEntry
    PUSH DE

    ; The entry after a kana has it with the first sound mark, if it can have one, and the one after that with the
    ; second.
    LD A,B
    DEC A
    JR Z,Found
    LD A,[IX]
    CP $DE
    JR Z,TryMark
    CP $DF
    JR NZ,Found
    INC E
    INC HL
    INC HL
    TryMark:
    INC E
    INC HL
    INC HL
    INC HL
    CP [HL]
    JR NZ,Found
    POP AF
    DEC B
    INC IX
    PUSH DE
    Found:
    POP HL
    LD H,$25
    POP DE
    AND A
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Finds the JIS code of a sign, a digit or a letter of one byte.
;; In:    A = the character
;; Out:   HL = the JIS code, carry = set if there is none
;; Keeps: A, BC, DE
.proc SignToJis
    CP $30
    JR C,NotDigit
    CP $3A
    JR C,Plain
    NotDigit:
    CP $41
    JR C,NotCapital
    CP $5B
    JR C,Plain
    NotCapital:
    CP $61
    JR C,Search
    CP $7B
    JR NC,Search
    Plain:
    LD H,$23                            ; digits and letters have their ASCII codes in this row
    LD L,A
    AND A
    RET
    Search:
    PUSH BC
    LD HL,SingleSigns + SIGN_COUNT - 1
    LD BC,SIGN_COUNT
    CPDR
    LD L,C
    LD H,B
    POP BC
    SCF
    RET NZ

    ; HL is now the sign's number, which is its place in <WideSigns> as well.
    PUSH BC
    LD BC,WideSigns
    ADD HL,BC
    POP BC
    LD L,[HL]
    LD H,$21
    RET
.endproc

;; `CALL KACNV(variable,string)`: makes characters of two bytes into those of one, hiragana also into half-wide
;; katakana. What has none of one byte stays.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KacnvStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH DE
    LD C,0
    LD A,B
    AND A
    JP Z,Finish
    LD DE,LineBuffer
    PUSH HL
    POP IX
    NextCharacter:
    LD A,[IX]
    INC IX
    CALL IsSingleByte
    JR C,PutLast                        ; it has one byte already
    LD H,A
    LD A,B
    DEC A
    LD A,H
    JR Z,PutLast                        ; the last byte is copied as it is
    LD L,[IX]
    INC IX
    DEC B
    PUSH BC
    LD B,H
    LD C,L
    CALL SjisToJis
    LD H,B
    LD L,C
    POP BC
    LD A,H
    CP $21
    JR NZ,NotSign
    LD A,L

    ; A sign: its place in <WideSigns> gives the one in <SingleSigns>.
    PUSH HL
    PUSH BC
    LD HL,WideSigns + SIGN_COUNT - 1
    LD BC,SIGN_COUNT
    CPDR
    JR NZ,NoSign
    LD HL,SingleSigns
    ADD HL,BC
    LD A,[HL]
    POP BC
    POP HL
    JR PutSingle
    NoSign:
    POP BC
    POP HL
    JR PutBoth
    NotSign:
    CP $23
    JR NZ,NotLetter
    LD A,L
    PutSingle:
    LD HL,GetEntry                      ; the byte after this address is 0, as if there was no sound mark
    JR PutKana
    NotLetter:
    CP $24
    JR Z,IsKana
    CP $25
    JR NZ,PutBoth

    ; The kana's entry in <HalfKana>. Its places start at $21.
    IsKana:
    PUSH BC
    GetEntry:
    LD H,0
    ADD HL,HL
    LD BC,HalfKana - 2 * $21
    ADD HL,BC
    POP BC
    LD A,[HL]
    PutKana:
    LD [DE],A
    INC DE
    INC C
    INC HL
    LD A,[HL]
    AND A
    JR NZ,PutLast
    JR Next
    PutBoth:
    PUSH BC
    LD B,H
    LD C,L
    CALL JisToSjis
    LD H,B
    LD L,C
    POP BC
    LD A,H
    LD [DE],A
    INC DE
    INC C
    LD A,L
    PutLast:
    LD [DE],A
    INC DE
    INC C
    Next:
    DJNZ NextCharacter
    Finish:
    POP HL
    EX [SP],HL
    LD A,C
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; `CALL SJIS(variable,string)`: gives the shift JIS code of the string's first character in hexadecimal digits: 4 of
;; them, or 2 if it has one byte.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc SjisStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH DE
    LD A,[HL]
    CALL IsSingleByte
    JR C,JisStatement::Single
    LD A,B
    CP 2
    JP C,TypeMismatch::IllegalCall
    SCF                                 ; carry says that the code is right as it is
    JR JisStatement::PutCode
.endproc

;; `CALL JIS(variable,string)`: gives the JIS code of the string's first character, as <SjisStatement> does.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc JisStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH DE
    LD A,[HL]
    CALL IsSingleByte
    JR NC,Double

    ; An empty string is an error.
    Single:
    DEC B
    INC B
    JP Z,TypeMismatch::IllegalCall
    LD C,2
    JR Finish
    Double:
    LD A,B
    CP 2
    JP C,TypeMismatch::IllegalCall
    PutCode:
    LD B,[HL]
    INC HL
    LD C,[HL]
    CALL NC,SjisToJis
    LD A,C
    CALL ToHex
    LD [LineBuffer + 2],HL
    LD C,4
    LD A,B
    Finish:
    CALL ToHex
    LD [LineBuffer],HL
    POP HL
    EX [SP],HL
    LD A,C
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; `CALL KEXT(variable,string,type)`: takes the characters of one byte out of a string for type 0, or those of two for
;; 1.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KextStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH BC
    PUSH HL
    EX DE,HL
    CALL RequireCharacter
    .byte $2C
    CALL GetByte
    CP 2
    JP NC,TypeMismatch::IllegalCall
    POP IX
    POP BC
    PUSH HL
    LD L,A
    LD C,0
    LD A,B
    AND A
    JR Z,Finish
    LD DE,LineBuffer
    NextCharacter:
    LD A,[IX]
    INC IX
    CALL IsSingleByte
    BIT 0,L
    JR Z,WantSingle
    JR C,Next
    LD [DE],A
    INC DE
    INC C
    DEC B
    JR Z,Finish
    LD A,[IX]
    INC IX
    JR PutLast
    WantSingle:
    JR C,PutLast
    DEC B
    JR Z,Finish
    INC IX
    JR Next
    PutLast:
    LD [DE],A
    INC DE
    INC C
    Next:
    DJNZ NextCharacter
    Finish:
    POP HL
    EX [SP],HL
    LD A,C
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; `CALL KMID(variable,string,start[,length])`: takes characters out of a string as `MID$` does, but by whole
;; characters.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KmidStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH HL
    PUSH BC
    EX DE,HL
    CALL RequireCharacter
    .byte $2C
    CALL GetByte
    AND A
    JP Z,TypeMismatch::IllegalCall
    PUSH AF
    LD A,[HL]
    CP $2C
    LD E,$FF                            ; all that follow, if there is no length
    JR NZ,HaveLength
    CALL NextTextCharacter
    CALL GetByte
    HaveLength:
    POP AF
    LD D,A
    POP BC
    EX [SP],HL
    LD C,0
    LD A,B
    AND A
    JR Z,Finish
    LD A,E
    AND A
    JR Z,Finish
    Skip:
    DEC D
    JR Z,Copy
    LD A,[HL]
    INC HL
    CALL IsSingleByte
    JR C,SkipNext
    DEC B
    JR Z,Finish
    INC HL
    SkipNext:
    DJNZ Skip
    JR Finish
    Copy:
    LD IX,LineBuffer
    CopyNext:
    LD A,[HL]
    LD [IX],A
    INC HL
    INC IX
    INC C
    CALL IsSingleByte
    JR C,CopiedOne
    DEC B
    JR Z,Finish
    LD A,[HL]
    LD [IX],A
    INC HL
    INC IX
    INC C
    CopiedOne:
    DEC E
    JR Z,Finish
    DJNZ CopyNext
    Finish:
    POP HL
    EX [SP],HL
    LD A,C
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; `CALL KNJ(variable,string)`: makes the character with the code that the string has in 4 hexadecimal digits: shift JIS
;; if it is $8000 or more, or else JIS.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KnjStatement
    CALL GetStringVariable
    PUSH DE
    CALL GetString
    PUSH DE
    LD A,B
    CP 4
    JP NZ,TypeMismatch::IllegalCall
    LD D,[HL]
    INC HL
    LD E,[HL]
    INC HL
    CALL FromHex
    LD B,A
    LD D,[HL]
    INC HL
    LD E,[HL]
    CALL FromHex
    LD C,A
    BIT 7,B
    CALL P,JisToSjis
    LD A,B
    LD [LineBuffer],A
    LD A,C
    LD [LineBuffer + 1],A
    POP HL
    EX [SP],HL
    LD A,2
    CALL StoreString
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; `CALL KINSTR(variable,[start,]string,wanted)`: finds a string in another as `INSTR` does, but counts whole
;; characters.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KinstrStatement
    CALL GetNumberVariable
    PUSH DE
    PUSH AF
    CALL GetExpression

    ; Without a start, the first argument is the string already.
    LD A,[ValueType]
    CP 3
    LD A,1
    JR Z,HaveStart
    INC A                               ; the type integer
    PUSH HL
    CALL ConvertNumber
    LD HL,[Accumulator + 2]
    LD A,H
    AND A
    JP NZ,TypeMismatch::IllegalCall
    LD A,L
    AND A
    JP Z,TypeMismatch::IllegalCall
    POP HL
    PUSH AF
    CALL RequireCharacter
    .byte $2C
    CALL GetExpression
    POP AF
    HaveStart:
    PUSH AF
    CALL TakeString
    PUSH HL
    PUSH BC
    EX DE,HL
    CALL RequireCharacter
    .byte $2C
    CALL GetString

    ; The string to look in goes back to HL and BC, and D is the start.
    POP IX
    POP IY
    POP AF
    PUSH DE
    PUSH HL
    PUSH BC
    PUSH IX
    POP BC
    PUSH IY
    POP HL
    LD D,A
    LD C,0
    LD A,B
    AND A
    JR Z,NotFound
    Skip:
    INC C
    DEC D
    JR Z,AtStart
    LD A,[HL]
    INC HL
    CALL IsSingleByte
    JR C,SkipNext
    DEC B
    JR Z,NotFound
    INC HL
    SkipNext:
    DJNZ Skip
    JR NotFound

    AtStart:
    POP AF
    POP DE
    PUSH BC
    EX [SP],HL
    LD H,L
    EX [SP],HL
    LD C,A

    ; Here C is the length of the string wanted and DE its address, B what is left of the other. The character's
    ; number waits on the stack.
    TryHere:
    PUSH BC
    PUSH DE
    PUSH HL
    Compare:
    LD A,C
    AND A
    JR Z,Found
    LD A,B
    AND A
    JR Z,TooShort
    LD A,[DE]
    CP [HL]
    JR NZ,Differs
    INC DE
    INC HL
    DEC B
    DEC C
    JR Compare
    Differs:
    POP HL
    POP DE
    POP BC
    POP AF
    INC A
    PUSH AF
    LD A,[HL]
    INC HL
    CALL IsSingleByte
    JR C,Next
    DEC B
    JR Z,NotFoundNow
    INC HL
    Next:
    DJNZ TryHere
    JR NotFoundNow
    TooShort:
    POP AF
    POP AF
    NotFound:
    POP AF
    NotFoundNow:
    POP AF
    XOR A
    JP StoreResult
    Found:
    POP AF
    POP AF
    POP AF
    POP AF
    JR StoreResult
.endproc

;; `CALL KLEN(variable,string[,type])`: counts the characters of a string: all for type 0 or none, those of one byte for
;; type 1, and those of two for type 2.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KlenStatement
    CALL GetNumberVariable
    PUSH DE
    PUSH AF
    CALL GetString
    PUSH HL
    PUSH BC
    EX DE,HL
    LD A,[HL]
    CP $2C
    LD A,0
    JR NZ,HaveType
    CALL NextTextCharacter
    CALL GetByte
    HaveType:
    CP 3
    JR NC,KtypeStatement::Error
    POP BC
    EX [SP],HL
    LD D,A
    LD C,0
    LD E,0
    LD A,B
    AND A
    JR Z,Finish
    NextCharacter:
    LD A,[HL]
    INC HL
    INC C                               ; C counts all, and E those of two bytes
    CALL IsSingleByte
    JR C,Next
    DEC B
    JR Z,Finish
    INC E
    INC HL
    Next:
    DJNZ NextCharacter
    Finish:
    DEC D
    LD A,C
    JP M,StoreResult
    LD A,E
    JR NZ,StoreResult
    LD A,C
    SUB E
    JR StoreResult
.endproc

;; `CALL KTYPE(variable,string,number)`: tells whether a character of a string has one byte, 0, or two, 1.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
.proc KtypeStatement
    CALL GetNumberVariable
    PUSH DE
    PUSH AF
    CALL GetString
    LD A,B
    AND A
    JR Z,Error
    PUSH HL
    PUSH BC
    EX DE,HL
    CALL RequireCharacter
    .byte $2C
    CALL GetByte
    AND A
    JR Z,Error
    POP BC
    EX [SP],HL
    LD C,A
    NextCharacter:
    DEC C
    JR Z,Found
    LD A,[HL]
    INC HL
    CALL IsSingleByte
    JR C,Next
    DEC B
    JR Z,Error
    INC HL
    Next:
    DJNZ NextCharacter
    Error:
    JP TypeMismatch::IllegalCall
    Found:
    LD A,[HL]
    CALL IsSingleByte
    CCF
    LD A,0
    RLA
.endproc

;; Puts the result in a variable for numbers, and ends the statement.
;; In:    A = the result; on the stack, the text, the variable's type in A of AF, and its address
;; Out:   HL = the text after the statement
.proc StoreResult
    LD C,A
    POP HL
    POP AF
    EX [SP],HL
    LD [ValueType],A
    LD B,0
    LD [Accumulator + 2],BC
    CALL StoreInteger
    POP HL
    CALL RequireCharacter
    .byte $29
    RET
.endproc

;; Stores the integer of <Accumulator> in a variable, as the variable's type.
;; In:    HL = the variable's address, ValueType = its type
;; Errors: "Type mismatch" if it isn't a number's
.proc StoreInteger
    PUSH HL
    LD HL,ValueType
    LD A,[HL]
    LD C,A
    LD [HL],2
    LD HL,Accumulator + 2
    CP 2
    JR Z,Copy
    CP 4
    JR Z,Convert
    CP 8
    JP NZ,TypeMismatch
    Convert:
    PUSH BC
    CALL ConvertNumber
    POP BC
    LD HL,Accumulator
    Copy:
    LD B,0
    POP DE
    LDIR
    RET
.endproc

;; Changes a code from shift JIS to JIS.
;; In:    BC = the code, with its first byte in B
;; Out:   BC = the JIS code
.proc SjisToJis
    CALL GetRowAndPlace
    ADD A,$20
    LD B,A
    LD A,C
    ADD A,$20
    LD C,A
    RET
.endproc

;; Changes a code from JIS to shift JIS.
;; In:    BC = the code, with its first byte in B
;; Out:   BC = the shift JIS code
;; Keeps: DE, HL
.proc JisToSjis
    ; Two rows of JIS share a first byte, which are $81 to $9F, and then $E0 and on.
    LD A,B
    DEC A
    SRL A
    ADD A,$71
    CP $A0
    JR C,HaveFirst
    ADD A,$40

    ; The second byte goes on with $9F for the even rows, and leaves out $7F.
    HaveFirst:
    BIT 0,B
    LD B,A
    LD A,C
    JR NZ,AddBase
    ADD A,$5E
    AddBase:
    ADD A,$1F
    LD C,A
    CP $7F
    RET C
    INC C
    RET
.endproc

;; Takes `(`, a variable for a number, and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address, A = its type
;; Errors: "Type mismatch" for a string
.proc GetNumberVariable
    CALL GetVariable
    RET NZ
    JR TypeMismatch
.endproc

;; Takes `(`, a string variable, and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address
;; Errors: "Type mismatch" for a number
.proc GetStringVariable
    CALL GetVariable
    RET Z
.endproc

;; Reports a type mismatch, or with the entries after it another error.
;; Entry: StringTooLong = reports that a string is too long; IllegalCall = reports an illegal function call; Syntax =
;;   reports a syntax error
.proc TypeMismatch
    LD E,ERROR_TYPE_MISMATCH
    .byte $01                           ; LD BC,nn: skips the next two bytes
    StringTooLong:
    LD E,ERROR_STRING_TOO_LONG
    .byte $01                           ; LD BC,nn: skips the next two bytes
    IllegalCall:
    LD E,ERROR_ILLEGAL_FUNCTION_CALL
    .byte $01                           ; LD BC,nn: skips the next two bytes
    Syntax:
    LD E,ERROR_SYNTAX
    LD IX,Basic::ReportError
    JP Bios::CallBasic
.endproc

;; Takes `(`, a variable and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address, A = its type, zero = set for a string
.proc GetVariable
    CALL RequireCharacter
    .byte $28
    LD IX,Basic::FindVariable
    CALL Bios::CallBasic
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL RequireCharacter
    .byte $2C
    LD A,[ValueType]
    CP 3
    RET
.endproc

;; Checks that a character is next, and goes on to the one after it.
;; In:    HL = the text; the character wanted is in the code after the call
;; Out:   HL = the next character, A = that, carry = set for a digit, zero = set at the end of the statement
.proc RequireCharacter
    LD A,[HL]
    EX [SP],HL
    CP [HL]
    INC HL
    EX [SP],HL
    JR NZ,TypeMismatch::Syntax
.endproc

;; Goes to the next character of a statement.
;; In:    HL = the text
;; Out:   HL = the next character, A = that, carry = set for a digit, zero = set at the end of the statement
.proc NextTextCharacter
    LD IX,Basic::GetNextCharacter
    JR CallBasic
.endproc

;; Converts <Accumulator> to a type.
;; In:    A = the type
.proc ConvertNumber
    LD IX,Basic::ConvertToType
    JR CallBasic
.endproc

;; Works out an expression.
;; In:    HL = the text
;; Out:   HL = the text after it; its value is in <Accumulator>
.proc GetExpression
    LD IX,Basic::EvaluateExpression
    JR CallBasic
.endproc

;; Works out an expression that must be 0 to 255.
;; In:    HL = the text
;; Out:   HL = the text after it, A/E = the value
.proc GetByte
    LD IX,Basic::EvaluateByte
.endproc

;; Calls a routine of BASIC, in the main ROM, and lets interrupts through again. It gives what the routine does.
;; In:    IX = its address
.proc CallBasic
    CALL Bios::CallBasic
    EI
    RET
.endproc

;; Works out an expression that must be a string.
;; In:    HL = the text
;; Out:   HL = the address of the string, B = its length, DE = the text after it
.proc GetString
    CALL GetExpression
.endproc

;; Takes the string that was just worked out.
;; In:    HL = the text
;; Out:   HL = the address of the string, B = its length, DE = the text
.proc TakeString
    PUSH HL
    LD IX,Basic::FreeStringOperand
    CALL Bios::CallBasic
    EI
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP DE
    RET
.endproc

;; Makes a string from <LineBuffer>, and puts it in a variable.
;; In:    HL = the variable's address, A = the string's length
.proc StoreString
    PUSH HL
    PUSH AF
    LD IX,Basic::ReserveString
    CALL Bios::CallBasic
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    LD DE,[NewDescriptor + 1]
    LD HL,LineBuffer
    POP AF
    AND A
    JR Z,PutDescriptor
    LD C,A
    LD B,0
    LDIR
    PutDescriptor:
    POP DE
    LD HL,NewDescriptor
    LD BC,3
    LDIR
    RET
.endproc

;; Makes a byte into two hexadecimal digits.
;; In:    A = the byte
;; Out:   L/H = the characters, the high digit in L, so that they are in order in memory
;; Keeps: BC, DE
.proc ToHex
    PUSH AF
    RRCA
    RRCA
    RRCA
    RRCA
    CALL DigitToHex
    LD L,A
    POP AF
.endproc

;; Makes four bits into a hexadecimal digit.
;; In:    A = the digit in its low half
;; Out:   A/H = the character
;; Keeps: BC, DE, L
.proc DigitToHex
    AND $0F
    CP $0A                              ; `DAA` then leaves $30 to $39 or $41 to $46
    SBC A,$69
    DAA
    LD H,A
    RET
.endproc

;; Makes two hexadecimal digits into a byte.
;; In:    D/E = the characters
;; Out:   A = the byte
;; Keeps: BC, E, HL
.proc FromHex
    LD A,D
    CALL HexDigit
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD D,A
    LD A,E
    CALL HexDigit
    OR D
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- the error goes to BASIC and never returns
;; Gets the value of a hexadecimal digit, in capitals or not.
;; In:    A = the character
;; Out:   A = the value
;; Keeps: BC, DE, HL
;; Errors: "Illegal function call" for any other character
.proc HexDigit
    SUB $30
    JR C,GetUpTo::Error
    CP $0A
    RET C
    SUB 7
    CP $0A
    JR C,GetUpTo::Error
    CP $10
    RET C
    SUB $20
    CP $0A
    JR C,GetUpTo::Error
    CP $10
    RET C
    JR GetUpTo::Error
.endproc

;; `CALL PALETTE(color,red,green,blue)`: sets a color of the palette, with 0 to 7 of each. Without arguments, all 16 get
;; the usual colors.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
;; Errors: "Illegal function call" on an MSX1, which has no palette
.proc PaletteStatement
    LD A,[Bios::Version + 2]
    AND A
    JR Z,GetUpTo::Error
    DEC HL
    CALL NextTextCharacter
    JR Z,ResetPalette
    CALL RequireCharacter
    .byte $28
    LD A,$0F
    CALL GetUpTo
    PUSH AF

    ; Red goes in the high half of the first byte with blue in the low half, and green is the second.
    CALL GetLevel
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    PUSH AF
    CALL GetLevel
    POP BC
    LD C,A
    PUSH BC
    CALL GetLevel
    POP DE
    OR D
    LD D,A
    CALL RequireCharacter
    .byte $29

    ; The video chip needs some time between two writes.
    POP BC
    CALL SetPaletteColor
    OUT [C],D
    EX [SP],HL
    EX [SP],HL
    .if MODEL = MODEL_FSA1WX
    EI
    OUT [C],E
    .else
    OUT [C],E
    EI
    .endif
    RET
.endproc

;; Takes a comma and a number up to 7.
;; In:    HL = the text
;; Out:   HL = the text after it, A = the number
.proc GetLevel
    CALL RequireCharacter
    .byte $2C
    LD A,7
.endproc

;; Works out a number, and checks that it isn't too large.
;; In:    HL = the text, A = the largest allowed
;; Out:   HL = the text after it, A = the number
;; Errors: "Illegal function call" if it is larger
.proc GetUpTo
    PUSH AF
    CALL GetByte
    POP AF
    CP E
    LD A,E
    RET NC
    Error:
    JP TypeMismatch::IllegalCall
.endproc

;; Sets the usual 16 colors.
;; Keeps: HL
.proc ResetPalette
    PUSH HL
    LD B,0
    CALL SetPaletteColor
    LD HL,UsualPalette
    LD B,$20

    ; The video chip needs some time between two writes.
    NextByte:
    OUTI
    EX [SP],HL
    EX [SP],HL
    JR NZ,NextByte
    EI
    POP HL
    RET
.endproc

; retrocore: ignore=keeps:DE|HL -- the BIOS's WriteVdp leaves them as they were
;; Tells the video chip which color of the palette is written next, in its register 16.
;; In:    B = the color
;; Out:   C = the port of the palette
;; Keeps: DE, HL
.proc SetPaletteColor
    LD C,$10
    CALL Bios::WriteVdp
    LD A,[Bios::VdpReadPort]
    ADD A,2
    LD C,A
    RET
.endproc
