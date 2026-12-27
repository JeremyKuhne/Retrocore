; retrocore: style=strict

;; The lines of the program: typing, finding, deleting and numbering them, and going through their tokens. A line is its
;; length in two bytes, its number in two bytes, the tokens and a 0. A length of 0 ends the program.

.scope Program continued

;; Makes the program empty.
;; Out: A = 0; HL = <Memory::ProgramEnd>
;; Keeps: BC, DE, IX, IY
.proc Erase
    XOR A
.if MODEL = 464
    LD [HasAddresses],A
.endif
    LD HL,[Memory::BeforeProgram]
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [Memory::ProgramEnd],HL
.if MODEL = 464
    RET
.else
    JR ForgetAddresses::SetNone
.endif
.endproc

;; Turns the addresses that GOTO and others have put into the program back into the numbers of the lines.
;; Keeps: BC, DE, HL, IX, IY
.proc ForgetAddresses
    LD A,[HasAddresses]
    OR A
    RET Z
    PUSH BC
    PUSH DE
    PUSH HL
    LD BC,ForgetInStatement
    CALL ForEachStatement
.if MODEL = 464
    XOR A
    LD [HasAddresses],A
.endif
    POP HL
    POP DE
    POP BC
.if MODEL != 464
    SetNone:
    XOR A
    LD [HasAddresses],A
.endif
    RET
.endproc

;; The routine for <ForEachStatement> of <ForgetAddresses>.
;; Keeps: BC, IX, IY
.proc ForgetInStatement
    CALL SkipToken
    CP Token::END_OF_STATEMENT+1
    RET C
    CP Code::LINE_ADDRESS
    JR NZ,ForgetInStatement
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    PUSH HL
    EX DE,HL                            ; the line's number is 3 bytes on
    INC HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    LD [HL],Code::LINE_NUMBER
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    JR ForgetInStatement
.endproc

.if MODEL = 464

;; Puts a line that was typed into the program, if it starts with a number.
;; In: HL = the text
;; Out: carry = set if there is nothing else to do, with zero = set for an empty line; carry = clear and zero = set if
;;   the line has no number, a direct command; both clear if its number is 0 or too large
.proc PutTypedLine
    CALL Statements::SkipBlanks
    OR A
    SCF
    RET Z
    CALL Reading::ReadLineNumber
    RET NC
    LD A,[HL]
    CP ' '
    JR NZ,HasText
    INC HL
    HasText:
    CALL PutLine
    SCF
    SBC A,A                             ; $FF and zero clear
    RET
.endproc

.endif

;; Puts a line into the program, in place of the one with its number.
;; In: HL = the text after the number; DE = the number
.proc PutLine
.if MODEL != 464
    LD A,[HL]
    CP ' '                              ; one space after the number isn't kept
    JR NZ,HasText
    INC HL
    HasText:
.endif
    CALL ForgetAddresses
    CALL Tokenizer::Tokenize
    PUSH HL
    CALL Statements::SkipBlanks
    OR A
    JR Z,Delete                         ; nothing after the number deletes the line
    PUSH BC
    PUSH DE
    LD HL,4                             ; the length and the number
    ADD HL,BC
    PUSH HL
    PUSH HL
    CALL TryLine                        ; HL = where it goes
    PUSH HL
    CALL C,RemoveLines                  ; the old one goes away
    POP DE
    POP BC
    CALL Memory::MakeRoomInAll
    CALL Memory::GrowProgram
    EX DE,HL
    POP DE
    LD [HL],E                           ; the length
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E                           ; the number
    INC HL
    LD [HL],D
    INC HL
    POP BC
    EX DE,HL
    POP HL
.if MODEL = 464
    JP Helpers::CopyUp
.else
    LDIR
    RET
.endif
    Delete:
    POP HL
    CALL FindLine
    ; Falls into RemoveLines.
.endproc

.if MODEL = 464

;; Removes a part of the program.
;; In: HL = where it is; BC = its size
;; Keeps: IX, IY
.proc RemoveLines
    PUSH BC
    PUSH HL
    ADD HL,BC
    EX DE,HL
    LD HL,[Memory::ArraysEnd]
    CALL Helpers::Subtract
    LD B,H
    LD C,L
    EX DE,HL
    POP DE
    LD A,B
    OR C
    CALL NZ,Helpers::CopyUp
    POP DE
    LD HL,0
    CALL Helpers::GetDistance           ; BC = the size, negative
    JP Memory::GrowProgram
.endproc

.else

;; Removes a part of the program.
;; In: HL = where it is; BC = its size
;; Keeps: IX, IY
.proc RemoveLines
    LD A,B
    OR C
    RET Z
    EX DE,HL
    CALL Memory::RemoveBytes
    JP Memory::GrowProgram
.endproc

.endif

;; DELETE: removes lines from the program.
.proc DeleteStatement
    CALL GetLinesToDelete
    CALL Statements::ExpectEnd
.if MODEL != 464
    CALL Strings::CopyFromProgram
.endif
    CALL DeleteLines
    CALL Prompt::ResetRun
    JP Prompt::ShowReady
.endproc

;; Reads the numbers of the first line and the last one, and finds the lines.
.proc GetLinesToDelete
    CALL Arguments::GetLineRange
    PUSH HL
    PUSH BC
    CALL FindAfter                      ; HL = the address after the last one
    POP DE
    PUSH HL
    CALL TryLine
    LD [LinesToDelete],HL
    EX DE,HL
    POP HL
.if MODEL = 464
    CALL Helpers::Subtract
    LD [SizeToDelete],HL
    JR C,RaiseImproperArgument
    LD A,H
    OR L
    POP HL
    RET NZ
    RaiseImproperArgument:
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.else
    OR A
    SBC HL,DE
    LD [SizeToDelete],HL
    POP HL
    RET
.endif
.endproc

;; Removes the lines that <GetLinesToDelete> has found.
;; Keeps: IX, IY
.proc DeleteLines
    CALL ForgetAddresses
    LD BC,[SizeToDelete]
    LD HL,[LinesToDelete]
    JP RemoveLines
.endproc

;; Reads the number of a line, finds the line, and puts its address into the program in place of the number, so that it
;; is found at once the next time.
;; In: HL = the number's token
;; Out: DE = the 0 before the line; HL = the text after the number, and on the 664 and 6128 after the spaces there
;; Keeps: IX, IY
.proc GetLineAddress
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
.if MODEL = 464
    INC HL
    CP Code::LINE_ADDRESS
    RET Z
    CP Code::LINE_NUMBER
    JP NZ,SkipIndexes::RaiseSyntaxError
.else
    CP Code::LINE_ADDRESS
    JR Z,IsDone
    CP Code::LINE_NUMBER
    JP NZ,Errors::RaiseSyntaxError
.endif
    PUSH HL
    CALL Statements::GetLineNumber
    CALL C,Helpers::CompareDe           ; is the line after this one?
    JR NC,HasLooked
    POP HL
    PUSH HL
.if MODEL != 464
    INC HL
.endif
    CALL SkipLine                       ; then the search goes on from here
    INC HL
    CALL TryLineFrom
    HasLooked:
    CALL NC,FindLine                    ; otherwise from the start
    DEC HL
    EX DE,HL
    POP HL
.if MODEL = 464
    PUSH HL
    LD A,Code::LINE_ADDRESS
    LD [HasAddresses],A
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    LD [HL],A
    POP HL
    RET
.else
    DEC HL
    DEC HL
    LD A,Code::LINE_ADDRESS
    LD [HasAddresses],A
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    IsDone:
    JP Statements::GetNext
.endif
.endproc

;; Finds a line, or raises <Error::NO_SUCH_LINE>.
;; In: DE = its number
;; Out: HL = the line; BC = its length
;; Keeps: DE, IX, IY
.proc FindLine
    CALL TryLine
    RET C
.if MODEL = 464
    LD E,Error::NO_SUCH_LINE
    JP Errors::Raise
.else
    CALL Errors::RaiseInline
    .byte Error::NO_SUCH_LINE
.endif
.endproc

;; Finds a line.
;; In: DE = its number
;; Out: carry set, HL = the line and BC = its length; or clear and HL = where it would be
;; Keeps: DE, IX, IY
.proc TryLine
    LD HL,[Memory::BeforeProgram]
    INC HL
    ; Falls into TryLineFrom.
.endproc

;; Finds a line from a line on.
;; In: DE = its number; HL = the line to start with
;; Out: carry, HL, BC = the same as for <TryLine>
;; Keeps: DE, IX, IY
.proc TryLineFrom
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    LD A,B
    OR C
    RET Z
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    CALL Helpers::CompareDe
    EX DE,HL
    POP HL
    CCF
    RET NC
    RET Z
    ADD HL,BC
    JR TryLineFrom
.endproc

;; Finds the first line with a higher number.
;; In: DE = the number
;; Out: HL = the line, or the program's end
;; Keeps: DE, IX, IY
.proc FindAfter
    LD HL,[Memory::BeforeProgram]
    INC HL
    Next:
    PUSH HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR C
.if MODEL != 464
    SCF
.endif
    JR Z,IsFound
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    CALL Helpers::CompareDe
    EX DE,HL
.if MODEL = 464
    JR C,IsFound
    POP HL
    ADD HL,BC
    JR Next
    IsFound:
    POP HL
    RET
.else
    IsFound:
    POP HL
    RET C
    ADD HL,BC
    JR Next
.endif
.endproc

;; RENUM: gives lines new numbers, and changes them in the statements that use them.
.proc Renumber
    LD DE,10                            ; the first new number
.if MODEL = 464
    JR Z,HasFirst
    CP ','
    CALL NZ,Arguments::GetLineNumber
    HasFirst:
.else
    CALL NZ,GetNumber
.endif
    PUSH DE
    LD DE,0                             ; the old number of the first line that gets one
    CALL Statements::SkipComma
.if MODEL = 464
    JR NC,HasSecond
    CP ','
    CALL NZ,Arguments::GetLineNumber
    HasSecond:
.else
    CALL C,GetNumber
.endif
    PUSH DE
    LD DE,10                            ; the step
    CALL Statements::SkipComma
    CALL C,Arguments::GetLineNumber
    CALL Statements::ExpectEnd
    POP HL
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    PUSH DE
    PUSH HL
    CALL TryLine                        ; HL = where the first new number would be
    POP DE
    PUSH HL
    CALL TryLine                        ; HL = the first line that gets a new one
    EX DE,HL
    POP HL
    CALL Helpers::CompareDe
.if MODEL = 464
    JP C,GetLinesToDelete::RaiseImproperArgument
.else
    JR C,RaiseImproperArgument          ; its place would be before other lines
.endif
    EX DE,HL
    POP DE
    POP BC                              ; HL = the first line; BC = the step; DE = the first number
    PUSH DE
    PUSH HL
    NextLine:
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    OR C
    JR Z,Fits
    DEC HL
    ADD HL,BC
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,Fits                           ; the last line
    DEC HL
    POP BC
    PUSH HL
    EX DE,HL
    ADD HL,BC                           ; the last number has to fit
    EX DE,HL
.if MODEL = 464
    JP C,GetLinesToDelete::RaiseImproperArgument
    POP HL
    JR NextLine
.else
    POP HL
    JR NC,NextLine
    RaiseImproperArgument:
    JP Errors::RaiseImproperArgument
.endif
    Fits:
    LD BC,FindInStatement
    CALL ForEachStatement
    POP BC
    POP HL
    POP DE
    SetNext:
    PUSH BC
    PUSH HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR C
    JR Z,IsDone
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP HL
    ADD HL,BC
    POP BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    JR SetNext
    IsDone:
    POP HL
    POP HL
    LD BC,ShowInStatement
    CALL ForEachStatement
    JP Prompt::ShowReady
.endproc

.if MODEL != 464

;; Reads the number of a line, unless a comma follows.
;; In: A = the character at HL; DE = the number to use without one
;; Out: DE = the number
;; Keeps: BC, IX, IY
.proc GetNumber
    CP ','
    CALL NZ,Arguments::GetLineNumber
    RET
.endproc

.endif

;; The routine for <ForEachStatement> that puts the addresses of lines in place of their numbers.
;; Keeps: IX, IY
.proc FindInStatement
    CALL SkipToken
    CP Token::END_OF_STATEMENT+1
    RET C
    CP Code::LINE_NUMBER
    JR NZ,FindInStatement
    PUSH HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    CALL TryLine
    JR NC,IsMissing                     ; no such line
    DEC HL                              ; the 0 before it
    EX DE,HL
    POP HL
    PUSH HL
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    LD A,Code::LINE_ADDRESS
    LD [HL],A
    LD [HasAddresses],A
    IsMissing:
    POP HL
    JR FindInStatement
.endproc

;; The routine for <ForEachStatement> that shows the numbers that have no line.
.proc ShowInStatement
    CALL SkipToken
    CP Token::END_OF_STATEMENT+1
    RET C
    CP Code::LINE_NUMBER
    JR NZ,ShowInStatement
    PUSH HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    CALL Statements::GetLineNumber      ; HL = the number of the line that it is in
    CALL Errors::ShowUndefinedLine
    POP HL
    JR ShowInStatement
.endproc

;; Goes to the ELSE of an IF.
;; In: HL = the text after THEN
;; Out: zero = clear and HL = the text after ELSE; zero = set and HL = the line's end if there is none
;; Keeps: C, DE, IX, IY
.proc SkipToElse
.if MODEL = 464
    LD B,1
    DEC HL
.else
    LD B,0
    DEC HL
    IsIf:
    INC B
.endif
    Next:
    CALL SkipToken
    Test:
.if MODEL = 464
    OR A
    RET Z
    CP Token::END_OF_STATEMENT
    JR Z,EndOfStatement
    CP Token::IF                        ; another IF needs its own ELSE first
    JR NZ,Next
    INC B
    JR Next
    EndOfStatement:
.else
    CP Token::IF                        ; another IF needs its own ELSE first
    JR Z,IsIf
    CP Token::END_OF_STATEMENT+1
    JR NC,Next
    OR A
    RET Z
.endif
    CALL SkipToken
    CP Token::ELSE
    JR NZ,Test
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    CALL Statements::GetNext
    INC B
    RET
.endproc

;; Skips the indexes of an array, if there are any.
;; In: HL = the character after the name
;; Out: HL = the character after the brackets
;; Keeps: C, DE, IX, IY
.proc SkipIndexes
    LD A,[HL]
    CP '['
    JR Z,HasIndexes
    CP '('
    RET NZ
    HasIndexes:
    LD B,0
    Opens:
    INC B
    Next:
    CALL SkipToken
    CP '['
    JR Z,Opens
    CP '('
    JR Z,Opens
    CP ']'
    JR Z,Closes
    CP ')'
    JR Z,Closes
    CP Token::END_OF_STATEMENT+1
.if MODEL = 464
    JR C,RaiseSyntaxError
    JR Next
    Closes:
    DEC B
    JR NZ,Next
    INC HL
    RET
    RaiseSyntaxError:
    LD E,Error::SYNTAX
    JP Errors::Raise
.else
    JR NC,Next
    JP Errors::RaiseSyntaxError
    Closes:
    DJNZ Next
    INC HL
    RET
.endif
.endproc

;; Goes to the end of the statement.
;; In: HL = its text
;; Out: HL = the colon's token, or the line's end
;; Keeps: C, DE, IX, IY
.proc SkipStatement
    LD B,Token::END_OF_STATEMENT
    JR SkipLine::Skip
.endproc

.if MODEL != 464

;; Goes to the 0 at the end of the line, without a look at the tokens.
;; Keeps: BC, DE, IX, IY
.proc SkipRemark
    LD A,[HL]
    OR A
    RET Z
    INC HL
    JR SkipRemark
.endproc

.endif

;; Goes to the end of the line.
;; In: HL = the text
;; Out: HL = the 0 at its end; A = 0
;; Keeps: C, DE, IX, IY
.proc SkipLine
    LD B,0
    Skip:
    DEC HL
    Next:
    CALL SkipToken
    OR A
    RET Z
    CP B
    JR NZ,Next
    RET
.endproc

;; Calls a routine for each statement of the program. <Statements::GetLine> gives the routine the line.
;; In: BC = the routine; it gets HL = the byte before the statement and returns HL = its end and A = the token there
;; Keeps: BC, IX, IY
.proc ForEachStatement
    CALL Statements::GetLine
    PUSH HL
    LD HL,[Memory::BeforeProgram]
    NextLine:
    INC HL
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,IsDone
    INC HL
    CALL Statements::SetLine
    INC HL
    NextStatement:
    PUSH BC
    CALL Helpers::JumpToBc
    POP BC
    DEC HL
    CALL FindInLine
    OR A
    JR NZ,NextStatement
    JR NextLine
    IsDone:
    POP HL
    JP Statements::SetLine
.endproc

;; Goes to the next statement, also in the next line. NEXT and WEND are looked for in this way.
;; In: HL = the text; C = the error to raise at the program's end; DE = where the line has its number
;; Out: HL = the token before the statement, or the last byte of the line's number; DE for the line
;; Keeps: BC, IX, IY
.proc FindStatement
    CALL FindInLine
    OR A
    RET NZ
    INC HL                              ; the next line's length
    LD A,[HL]
    INC HL
    OR [HL]
.if MODEL = 464
    LD E,C
.else
    LD A,C
.endif
    JP Z,Errors::Raise
    INC HL
    LD D,H
    LD E,L
    INC HL
    RET
.endproc

;; Goes to the next place in the line where a statement can start.
;; In: HL = the text
;; Out: A = <Token::END_OF_STATEMENT>, <Token::THEN> or <Token::ELSE>, or 0 at the line's end; HL = where it is
;; Keeps: BC, DE, IX, IY
.proc FindInLine
    CALL SkipToken
    CP Token::END_OF_STATEMENT+1
    RET C
    CP Token::ELSE
    RET Z
    CP Token::THEN
    JR NZ,FindInLine
    RET
.endproc

;; Goes to the next token.
;; In: HL = the last byte of the one before
;; Out: A = the token, 0 or 1 at the end of the statement; HL = its last byte
;; Keeps: BC, DE, IX, IY
.proc SkipToken
    CALL Statements::GetNext
    RET Z
    CP Code::ZERO
    JR C,Name
    CP ' '
    JR C,Constant
    CP '"'
    JR Z,String
    CP '|'
    JR Z,SkipName
.if MODEL != 464
    CP Token::APOSTROPHE
    JR Z,Remark
    CP Token::REM
    JR Z,Remark
.endif
    CP Token::FUNCTION
    RET NZ
    INC HL
    RET
    String:
    INC HL
    LD A,[HL]
    CP '"'
    RET Z
    OR A
    JR NZ,String
    DEC HL
    LD A,'"'
    RET
    Name:
.if MODEL = 464
    CP 8
    RET Z
    CP 7
    RET Z
.endif
    INC HL                              ; where the variable is
    INC HL
    SkipName:
    PUSH AF
    NextOfName:
    INC HL
    LD A,[HL]
    RLA
    JR NC,NextOfName
    POP AF
    RET
    Constant:
    CP Code::TEN
    RET C
    CP Code::BYTE
    JR Z,One
    CP Code::REAL
    JR C,Two
    INC HL
    INC HL
    INC HL
    Two:
    INC HL
    One:
    INC HL
    RET
.if MODEL != 464
    Remark:
    PUSH AF
    INC HL
    CALL SkipRemark
    POP AF
    DEC HL
    RET
.endif
.endproc

;; Takes the variables' addresses out of the program, before it is saved.
;; Keeps: BC, DE, HL, IX, IY
.proc ForgetVariables
    PUSH BC
    PUSH DE
    PUSH HL
    LD BC,ForgetInNames
    CALL ForEachStatement
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; The routine for <ForEachStatement> of <ForgetVariables>.
;; Keeps: BC, IX, IY
.proc ForgetInNames
    PUSH HL
    CALL SkipToken
    POP DE
    CP Token::END_OF_STATEMENT+1
    RET C
    CP Code::ZERO
    JR NC,ForgetInNames
.if MODEL = 464
    CP 7
    JR Z,ForgetInNames
    CP 8
    JR Z,ForgetInNames
.endif
    EX DE,HL
    CALL Statements::GetNext
    CP Code::NAME
    JR C,HasCode
    LD [HL],Code::NAME                  ; it is this already: $0B and $0C, by DEFINT and DEFSTR, stay
    HasCode:
    INC HL
.if MODEL = 464
    LD [HL],0
    INC HL
    LD [HL],0
.else
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
.endif
    EX DE,HL
    JR ForgetInNames
.endproc

.endscope
