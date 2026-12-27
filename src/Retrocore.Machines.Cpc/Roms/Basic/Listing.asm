; retrocore: style=strict

;; LIST: turns the tokens of the program's lines back into text.

.scope Listing

;; LIST: shows the program or some of its lines, or writes them to a stream.
.proc ListStatement
    CALL Arguments::GetLineRange
    PUSH BC
    PUSH DE
    CALL Streams::SelectGivenOutput
    CALL Statements::ExpectEnd
    CALL Statements::SetDirect
    POP DE
    POP BC
    CALL ListLines
    JP Prompt::ShowReady
.endproc

;; Writes lines to the stream for output.
;; In: BC = the first line's number; DE = the last one's
.proc ListLines
    PUSH DE
    LD D,B
    LD E,C
    CALL Program::TryLine
    POP DE
    NextLine:
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    LD A,B                              ; the program's end
    OR C
    RET Z
    CALL Streams::PollEscape
    PUSH HL
    ADD HL,BC
    EX [SP],HL
    PUSH DE
    PUSH HL
    INC HL
    INC HL
    LD E,[HL]                           ; DE = this line's number
    INC HL
    LD D,[HL]
    POP HL
    EX [SP],HL                          ; HL = the last one's; on the stack: this line
    CALL Helpers::CompareDe
    EX [SP],HL
    JR C,IsAfter
    CALL ToText                         ; the text goes to <Console::InputLine>
.if MODEL != 464
    LD HL,Console::InputLine
.endif
    NextCharacter:
    CALL WriteCharacter
    INC HL
    LD A,[HL]
    OR A
    JR NZ,NextCharacter
    CALL Streams::NewLine
.if MODEL = 464
    POP DE
    POP HL
    JR NextLine
    IsAfter:
    POP HL
    POP HL
.else
    OR A
    IsAfter:
    POP DE
    POP HL
    JR NC,NextLine
.endif
    RET
.endproc

;; Writes a character of a line. On the screen a control code appears as its shape.
;; In: HL = where it is
;; Keeps: BC
.proc WriteCharacter
    CALL Streams::TestOutput
.if MODEL = 464
    JR C,ToScreen
    LD A,[HL]
.else
    LD A,[HL]
    JR C,ToScreen
.endif
    CALL Streams::WriteNotLineFeed
    CP Ascii::LF
    RET NZ
.if MODEL = 464
    LD A,Ascii::CR
    JR Write
    ToScreen:
    LD A,[HL]
    CP ' '
    JR NC,Write
    LD A,1                              ; SOH: the code after it is shown
    CALL Streams::WriteNotLineFeed
.else
    LD A,Ascii::CR                      ; a line feed gets one
    JR Write
    ToScreen:
    CP ' '
    LD A,1                              ; SOH: the code after it is shown
    CALL C,Streams::WriteNotLineFeed
.endif
    LD A,[HL]
    Write:
    JP Streams::WriteNotLineFeed
.endproc

.if MODEL != 464

;; Puts a line's text into <Console::InputLine>, or only its number if there is no such line.
;; In: DE = its number
.proc GetLineText
    CALL Program::TryLine
    JR C,ToText
    ; Falls into StartText.
.endproc

;; Starts the text with the line's number and a space.
;; In: DE = the number
;; Out: BC = where the text goes on; D = the bytes that are left; E = 0, for <AddSpace>
;; Keeps: IY
.proc StartText
    EX DE,HL
    CALL Formatting::IntegerToText
    LD DE,256                           ; D = the bytes that are left
    LD BC,Console::InputLine
    NextDigit:
    LD A,[HL]
    INC HL
    LD [BC],A
    INC BC
    DEC D
    OR A
    JR NZ,NextDigit
    LD [BC],A
    DEC BC                              ; the space goes over the 0
    JP AddSpaceAlways
.endproc

.endif

.if MODEL = 464

;; Turns a line into text, at <Console::InputLine>.
;; In: HL = the line
;; Keeps: DE
.proc ToText
    PUSH DE
    LD BC,Console::InputLine
    PUSH BC
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    CALL Values::SetInteger
    CALL Formatting::IntegerToText
    LD DE,0                             ; E = 0: no space is needed yet
    NextDigit:
    LD A,[HL]
    INC HL
    OR A
    JR Z,HasNumber
    CALL Add
    JR NextDigit
    HasNumber:
    LD A,' '
    CALL Add
    POP HL
    NextToken:
    LD A,[HL]
    OR A
    JR Z,IsDone
    CALL TokenToText
    JR NextToken
    IsDone:
    LD [BC],A
    POP HL
    POP DE
    RET
.endproc

.else

;; Turns a line into text, at <Console::InputLine>.
;; In: HL = the line; DE = its number
.proc ToText
    PUSH HL
    CALL StartText
    POP HL
    INC HL
    INC HL
    INC HL
    INC HL
    NextToken:
    LD A,[HL]
    LD [BC],A
    OR A
    RET Z
    CALL TokenToText
    JR NextToken
.endproc

.endif

;; Turns a token into text.
;; In: HL = the token; BC = where the text goes; D = the bytes that are left; E = 1 if a space has to come before a word
;; Out: HL, BC, D, E = the text, the place, the space left and the state after it
.proc TokenToText
.if MODEL = 464
    CALL Hooks::List
    JP M,KeywordOnly
    CP Code::INTEGER_NAME
    JR C,EndOfStatement
    CP Code::REAL_NAME+1
    JR C,Name
    CP Code::INTEGER_NAME_WITHOUT_SUFFIX
    JR C,Character
.else
    JP M,Keyword
    CP Code::INTEGER_NAME
    JR C,EndOfStatement
    CP Code::REAL_NAME+1
    JR C,Name
.endif
    CP Code::ZERO
    JR C,Name
    CP ' '
    JR C,Constant
    CP '|'
    JR Z,BarCommand
    CALL Tokenizer::GetSuffixType       ; a character that could go on with a name needs a space before it
.if MODEL != 464
    CALL NC,Helpers::IsNameCharacter
.endif
    CALL C,AddSpace
    LD A,[HL]
    JR Character
    EndOfStatement:
    INC HL
    LD A,[HL]
    CP Token::APOSTROPHE                ; no colon before these two
.if MODEL = 464
    JR Z,KeywordOnly
.else
    JR Z,Remark
.endif
    CP Token::ELSE
    JR Z,KeywordOnly
    DEC HL
    LD A,':'
    Character:
    LD E,0
    CP '"'
    JR NZ,Single
    NextOfString:
    CALL Add
    INC HL
    LD A,[HL]
    OR A
    RET Z
    CP '"'
    JR NZ,NextOfString
    Single:
    INC HL
    JR Add
    Constant:
    CALL AddSpace
    CALL ConstantToText
    LD E,1
    RET
    Name:
    CALL AddSpace
    LD A,[HL]
    PUSH AF
    INC HL                              ; past the type's byte and the variable's offset
    INC HL
    INC HL
    CALL AddName
    POP AF
    LD E,1
    CP Code::INTEGER_NAME_WITHOUT_SUFFIX ; no suffix in the text
    RET NC
    LD E,0
    XOR $27                             ; `%` for 2, `$` for 3 and `!` for 4
    AND $FD
    ; Falls into Add.
.endproc

;; Adds a character to the text, unless it is full.
;; Keeps: A, E, HL, IX, IY
.proc Add
    LD [BC],A
    INC BC
    DEC D
    RET NZ
    DEC BC
    INC D
    RET
.endproc

.proc BarCommand
    LD E,1
    CALL Add
    INC HL                              ; the 0 after it
    LD A,[HL]
    INC HL
    OR A
    RET NZ
    ; Falls into AddName.
.endproc

;; Adds a name, whose last character has its highest bit set.
;; In: HL = the name
;; Out: HL = the address after it
;; Keeps: E, IX, IY
.proc AddName
    LD A,[HL]
    AND $7F
    CALL Add
    CP [HL]                             ; the last one differs in its highest bit
    INC HL
    JR NC,AddName
    RET
.endproc

;; Adds a space if one is needed.
;; In: E = 1 if it is
;; Keeps: HL, IX, IY
.proc AddSpace
    DEC E
    RET NZ
    ; Falls into AddSpaceAlways.
.endproc

;; Keeps: E, HL, IX, IY
.proc AddSpaceAlways
    LD A,' '
    JR Add
.endproc

.if MODEL != 464

.proc Remark
    CALL KeywordOnly
    NextOfRemark:
    LD A,[HL]
    OR A
    RET Z
    CALL Add
    INC HL
    JR NextOfRemark
.endproc

.proc Keyword
    CP Token::REM
    JR Z,Remark
    ; Falls into KeywordOnly.
.endproc

.endif

.proc KeywordOnly
    INC HL
    CP Token::FUNCTION
    JR NZ,HasToken
    LD A,[HL]
    INC HL
    HasToken:
    PUSH AF
    PUSH HL
    CALL Keywords::GetWord
    OR A                                ; an operator: no space
    JR Z,Next
    PUSH AF
    CALL AddSpace
    POP AF
    CALL Add
    Next:
    LD A,[HL]
    AND $7F
    CP Ascii::HT                        ; it stands for spaces that can be left out
    CALL NZ,Add
    CP [HL]
    INC HL
    JR Z,Next
    CALL Helpers::IsNameCharacter       ; a space is needed after a letter or a digit
    LD E,0
    JR NC,IsDone
    LD E,1
    IsDone:
    POP HL
    POP AF
    SUB Token::FN                       ; but not after FN
    RET NZ
    LD E,A
    RET
.endproc

;; Adds a constant's number to the text.
;; In: HL = the constant's token
;; Out: HL = the address after it
;; Keeps: E
.proc ConstantToText
    PUSH DE
    LD A,[HL]
.if MODEL != 464
    INC HL
    CP Code::REAL
    JR Z,IsReal
    LD E,[HL]
    INC HL
    LD D,[HL]
.endif
    INC HL
    CP Code::BINARY
    JR Z,IsBinary
    CP Code::HEXADECIMAL
    JR Z,IsHexadecimal
    CP Code::LINE_NUMBER
.if MODEL = 464
    JR Z,LineNumber
    CP Code::LINE_ADDRESS
    JR Z,LineNumber
    CP Code::REAL
    JR Z,IsReal
    CP Code::BYTE
    JR Z,IsByte
    CP Code::WORD
    JR Z,IsWord
    SUB Code::ZERO                      ; the digit is the token
    LD E,A
    JR HasLow
    IsByte:
    LD E,[HL]
    INC HL
    HasLow:
    LD D,0
    JR IsInteger
    IsWord:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
.else
    JR Z,IsLineNumber
    CP Code::LINE_ADDRESS
    JR Z,IsAddress
    CP Code::WORD
    JR Z,IsInteger
    DEC HL
    LD D,0                              ; only one byte
    CP Code::BYTE
    JR Z,IsInteger
    DEC HL                              ; the digit is the token
    SUB Code::ZERO
    LD E,A
.endif
    IsInteger:
    EX [SP],HL
    EX DE,HL
    CALL Values::SetInteger
    JR AddNumber
.if MODEL = 464
    LineNumber:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    CP Code::LINE_NUMBER
    JR Z,IsLineNumber
.else
    IsAddress:
.endif
    PUSH HL
    EX DE,HL
    INC HL                              ; the line's number is 3 bytes on
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    IsLineNumber:
    EX [SP],HL
    EX DE,HL
.if MODEL = 464
    CALL Values::SetInteger
.endif
    CALL Formatting::IntegerToText
    JR NextDigit
    IsBinary:
.if MODEL = 464
    PUSH BC
    LD BC,2
    CALL Formatting::ToBinary
    LD A,'X'
    JR HasBase
    IsHexadecimal:
    PUSH BC
    LD BC,2
    CALL Formatting::ToHexadecimal
    LD A,'H'
    HasBase:
    POP BC
    EX [SP],HL
    EX DE,HL
    PUSH AF
.else
    EX [SP],HL
    LD A,'X'
    SCF
    PUSH AF
    PUSH BC
    LD BC,1<<8|1                        ; a digit is one bit
    JR HasBase
    IsHexadecimal:
    EX [SP],HL
    OR A
    PUSH AF
    PUSH BC
    LD BC,4<<8|$0F                      ; a digit is four bits
    HasBase:
    EX DE,HL
    XOR A
    CALL Formatting::ToBase
    POP BC
.endif
    LD A,'&'
    CALL Add
    POP AF
.if MODEL = 464
    CP 'H'                              ; it isn't written
    CALL NZ,Add
.else
    CALL C,Add                          ; only X for binary numbers
.endif
    JR NextDigit
    IsReal:
    LD A,Type::REAL
    CALL Values::Load
    EX [SP],HL
    EX DE,HL
    AddNumber:
    CALL Formatting::ValueToText
    NextDigit:
    LD A,[HL]
    INC HL
    CALL Add
    LD A,[HL]
    OR A
    JR NZ,NextDigit
    POP HL
    RET
.endproc

.endscope
