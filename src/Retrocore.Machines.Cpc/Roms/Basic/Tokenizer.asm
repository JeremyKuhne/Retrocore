; retrocore: style=strict

;; Turns the text of a line into the tokens that the program is kept in.

.scope Tokenizer continued

;; Turns a line into tokens.
;; In: HL = the text, with a 0 after it
;; Out: HL = the tokens, at <Memory::Bottom>, with three times 0 after them; BC = their length with the first 0
;; Keeps: DE
.proc Tokenize
    PUSH DE
.if MODEL = 464
    EX DE,HL
    LD HL,[Memory::Bottom]
    EX DE,HL
    PUSH DE
    XOR A
    LD [State],A
.else
    LD DE,[Memory::Bottom]
    PUSH DE
    CALL Reset
.endif
    LD BC,TOKENS_SIZE-3                 ; the bytes that are left
    Next:
    CALL MakeToken
    LD A,[HL]
    OR A
    JR NZ,Next
    LD A,<(TOKENS_SIZE-2)               ; BC = TOKENS_SIZE - 2 - BC
    SUB C
    LD C,A
    LD A,>(TOKENS_SIZE-2)
    SBC A,B
    LD B,A
    XOR A
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    LD [DE],A
    POP HL
    POP DE
    RET
.endproc

;; Makes the next token.
;; In: HL = the text; DE = where the token goes; BC = the bytes that are left
;; Out: HL, DE, BC = the same after it
.proc MakeToken
.if MODEL = 464
    CALL Hooks::Tokenize
.endif
    LD A,[HL]
    OR A
    RET Z
    CALL Helpers::IsLetter
    JR C,Word
    CALL Helpers::IsNumberCharacter
    JP C,Number
    CP '&'
    JP Z,BasedNumber
    INC HL
.if MODEL = 464
    CP $80
    RET NC
    CP $20
    JP NZ,Symbol
.else
    OR A                                ; other characters from 128 on are left out
    RET M
    CP $21
    JP NC,Symbol
.endif
    LD A,[Prompt::PackSpaces]           ; a space, or a control code on the 664 and 6128
    OR A
    RET NZ
    LD A,' '
    JR Write
    Word:
    CALL MakeWord
    RET C
    CP Token::REM
    JP Z,CopyLine
    PUSH HL
    LD HL,RawTokens
    CALL Helpers::Contains
    POP HL
    JR C,CopyCharacter                  ; their text stays as it is
    PUSH AF
    CP Token::ELSE
    LD A,Token::END_OF_STATEMENT
    CALL Z,Write
    POP AF
    ; Falls into Write.
.endproc

;; Writes a byte of the tokens.
;; Keeps: HL, IX, IY
.proc Write
    LD [DE],A
    INC DE
    DEC BC
    LD A,C
    OR B
    RET NZ
.if MODEL = 464
    LD E,Error::LINE_TOO_LONG
    JP Errors::Raise
.else
    CALL Errors::RaiseInline
    .byte Error::LINE_TOO_LONG
.endif
.endproc

;; The tokens whose line stays as it is up to the next colon.
RawTokens:
    .byte Token::DATA, Token::DEFINT, Token::DEFSTR, Token::DEFREAL, 0

.proc CopyCharacter
    CALL Write
    ; Falls into CopyStatement.
.endproc

;; Copies the text up to a colon that isn't in quotes, or to the end of the line. The 664 and 6128 leave out characters
;; from 128 on that aren't in quotes.
;; Keeps: IX, IY
.proc CopyStatement
    LD A,[HL]
    OR A
    RET Z
    CP ':'
    JR Z,Reset
    INC HL
.if MODEL != 464
    OR A
    JP M,CopyStatement
    CP ' '
    JR NC,HasCharacter
    LD A,' '                            ; control codes become spaces
    HasCharacter:
.endif
    CP '"'
    JR NZ,CopyCharacter
    CALL CopyString
    JR CopyStatement
.endproc

;; Forgets what came before: digits are numbers.
;; Out: A = 0; zero set
;; Keeps: BC, DE, HL, IX, IY
.proc Reset
    XOR A
    LD [State],A
    RET
.endproc

;; Makes a token of a keyword or of a variable's name.
;; In: HL = the text; DE and BC as for <MakeToken>
;; Out: carry = set if it is written; carry = clear and A = the token if the caller has to
.proc MakeWord
    PUSH BC
    PUSH DE
    PUSH HL
.if MODEL = 464
    CALL Hooks::FindKeyword
.endif
    LD A,[HL]
    INC HL
    CALL Helpers::ToUpper
    CALL Keywords::GetForLetter         ; DE = the keywords with its first letter
    CALL Keywords::FindWord
    JR NC,IsName
    LD A,C
    AND $7F                             ; a keyword that ends in a letter or a digit has to end there
    CALL Helpers::IsNameCharacter
    JR NC,IsKeyword
    LD A,[DE]
    CP Token::FN                        ; only FN can have a name right behind it
.if MODEL = 464
    JR Z,IsKeyword
    LD A,[HL]
    CALL Helpers::IsNameCharacter
.else
    LD A,[HL]
    CALL NZ,Helpers::IsNameCharacter
.endif
    JR C,IsName
    IsKeyword:
    POP AF                              ; drops HL
    LD A,[DE]
    OR A
    JP M,IsStatement                    ; a statement or an operator
    POP DE
    POP BC
    PUSH AF
    LD A,Token::FUNCTION                ; a function
    CALL Write
    POP AF
    CALL Write
    XOR A
    JR SetState
    IsName:
    POP HL
    POP DE
    POP BC
    PUSH HL
    DEC HL
    NextCharacter:
    INC HL
    LD A,[HL]
    CALL Helpers::IsNameCharacter
    JR C,NextCharacter
    CALL GetSuffixType
    JR C,HasSuffix
    LD A,Code::NAME
    JR HasCode
    HasSuffix:
    INC HL
    CP Type::REAL
    JR NZ,HasCode
    DEC A                               ; Code::REAL_NAME
    HasCode:
    CALL Write
    XOR A                               ; two bytes for where the variable is
    CALL Write
    XOR A
    CALL Write
    EX [SP],HL
    NextOfName:
    LD A,[HL]
    CALL Helpers::IsNameCharacter
    JR NC,IsWritten
    LD A,[HL]
    CALL Write
    INC HL
    JR NextOfName
    IsWritten:
    CALL MarkEnd
    POP HL
    LD A,NOT_NUMBERS
    SetState:
    LD [State],A
    SCF
    RET
    IsStatement:
    PUSH HL
    LD C,A
    LD HL,LineNumberTokens
    CALL Helpers::Contains
    SBC A,A
    AND LINE_NUMBERS
    LD [State],A
    LD A,C
    POP HL
    POP DE
    POP BC
    OR A
    RET
.endproc

;; The tokens that line numbers follow.
LineNumberTokens:
    .byte Token::RESTORE, Token::AUTO, Token::RENUM, Token::DELETE, Token::EDIT, Token::RESUME, Token::ERL, Token::ELSE
    .byte Token::RUN, Token::LIST, Token::GO_TO, Token::THEN, Token::GO_SUB, 0

.if MODEL = 464

;; Finds the type that a name's last character gives.
;; In: A = the character
;; Out: carry = set and A = the type for `!`, `$` and `%`; carry = clear for others
;; Keeps: BC, DE, HL, IX, IY
.proc GetSuffixType
    CP '%'+1
    RET NC
    CP '!'
    CCF                                 ; carry set from `!` on
    RET NC
    CP '"'
    RET Z
    CP '#'
    RET Z
    XOR $27
    CP 4
    ADC A,$FF
    SCF
    RET
.endproc

.else

;; Finds the type that a name's last character gives.
;; In: A = the character
;; Out: carry = set and A = the type for `!`, `$` and `%`; carry = clear for others
;; Keeps: BC, DE, HL, IX, IY
.proc GetSuffixType
    CP '!'
    JR Z,IsSuffix
    CP '%'+1
    RET NC
    CP '$'
    CCF                                 ; carry set for `$` and `%`
    RET NC
    IsSuffix:
    SBC A,$1F
    XOR 7
    SCF
    RET
.endproc

.endif

;; Makes a token of a number, or of a line number after such tokens as <Token::GO_TO>.
.proc Number
    LD A,[State]
    OR A
    JR Z,Constant
    LD A,[HL]
    INC HL
.if MODEL = 464
    JP M,Tokenizer::Write               ; digits after a name stay as they are
    CP '.'
    JP Z,Tokenizer::Write
.else
    JP M,Write                          ; digits after a name stay as they are
.endif
    DEC HL
    PUSH DE
    CALL Reading::ReadLineNumber
    JR NC,CopyText
    LD A,Code::LINE_NUMBER
    JR BasedNumber::WriteValue
    Constant:
    PUSH DE
    PUSH BC
    CALL Reading::ReadConstant
    POP BC
    JR NC,CopyText
.if MODEL = 464
    CALL Values::TestString
    LD A,Code::REAL
    JR NC,BasedNumber::WriteValue
    EX DE,HL
    LD HL,[Values::Value]
    EX DE,HL
.else
    CALL Values::IsString
    LD A,Code::REAL
    JR NC,BasedNumber::WriteValue
    LD DE,[Values::Value]
.endif
    LD A,D
    OR A
    LD A,Code::WORD
    JR NZ,BasedNumber::WriteValue
    EX [SP],HL
    EX DE,HL
    LD A,L                              ; L = the number
    CP 10
    JR NC,IsByte
    ADD A,Code::ZERO
.if MODEL = 464
    JR Write
    IsByte:
    LD A,Code::BYTE
    CALL Tokenizer::Write
    LD A,L
    Write:
    CALL Tokenizer::Write
    POP HL
    RET
.else
    JR WriteLast
    IsByte:
    LD A,Code::BYTE
    CALL Write
    LD A,L
    WriteLast:
    POP HL
    JP Write
.endif
.endproc

;; Copies text that isn't a number that BASIC can keep.
;; In: HL = the text; DE = its end; on the stack: where it goes
.proc CopyText
    LD A,[HL]
    INC HL
    EX [SP],HL
    EX DE,HL
    CALL Write
    EX DE,HL
    EX [SP],HL
    CALL Helpers::CompareDe
    JR NZ,CopyText
    POP DE
    RET
.endproc

;; Makes a token of a number after `&`.
.proc BasedNumber
    PUSH DE
    PUSH BC
    CALL Reading::ReadConstant
    POP BC
    JR NC,CopyText
    CP 2
    LD A,Code::BINARY
    JR Z,WriteValue
    INC A
    WriteValue:
    POP DE
    CALL Write
    PUSH HL
    LD HL,Values::Value
    CALL Values::GetType
    NextByte:
    PUSH AF
    LD A,[HL]
    INC HL
    CALL Write
    POP AF
    DEC A
    JR NZ,NextByte
    POP HL
    RET
.endproc

;; Makes a token of an operator, a string and other characters.
;; Keeps: IX, IY
.proc Symbol
    CP '"'
    JR Z,CopyString
    CP '|'
    JR Z,BarCommand
    PUSH BC
    PUSH DE
    XOR '?'                             ; the same as PRINT
    LD B,Token::PRINT
    JR Z,WriteToken
    DEC HL
    LD DE,Keywords::Operators
    CALL Keywords::FindWord
    LD A,[DE]
    JR C,HasToken
    LD A,[HL]
.if MODEL = 464
    CP ' '
    JR NC,Character
    LD A,' '                            ; control codes become spaces
    Character:
.endif
    INC HL
    HasToken:
    LD B,A
    CALL GetNextState
    WriteToken:
    LD [State],A
    LD A,B
    POP DE
    POP BC
    CP Token::APOSTROPHE
    JR Z,Apostrophe
    JP Write
.endproc

;; Finds what digits mean after a character or an operator.
;; In: A = the token
;; Out: A = the new <State>
;; Keeps: BC, DE, HL, IX, IY
.proc GetNextState
    DEC A                               ; a colon: numbers
    RET Z
    XOR $22                             ; `#`: numbers
    RET Z
    LD A,[State]
    INC A                               ; after a name: numbers; otherwise it stays
    RET Z
    DEC A
    RET
.endproc

;; Copies a string with its quotes.
;; Keeps: IX, IY
.proc CopyString
    CALL Write
    LD A,[HL]
    OR A
    RET Z
    INC HL
    CP '"'
    JR NZ,CopyString
    JP Write
.endproc

;; Makes a token of a command after `|`: a 0 and the name follow it.
;; Keeps: IX, IY
.proc BarCommand
    CALL Write
    XOR A
    LD [State],A
    NextCharacter:
    CALL Write
    LD A,[HL]
    INC HL
    CALL Helpers::IsNameCharacter
    JR C,NextCharacter
    DEC HL
    ; Falls into MarkEnd.
.endproc

; retrocore: ignore=keeps:DE -- it is counted down and up again
;; Sets the highest bit of the last byte.
;; Keeps: BC, DE, HL, IX, IY
.proc MarkEnd
    DEC DE
    LD A,[DE]
    OR $80
    LD [DE],A
    INC DE
    RET
.endproc

.proc Apostrophe
    LD A,Token::END_OF_STATEMENT
    CALL Write
    LD A,Token::APOSTROPHE
    ; Falls into CopyLine.
.endproc

;; Writes A and the rest of the line as it is.
;; Keeps: IX, IY
.proc CopyLine
    CALL Write
    LD A,[HL]
    INC HL
    OR A
    JR NZ,CopyLine
    DEC HL
    RET
.endproc

.endscope
