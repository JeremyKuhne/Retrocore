; retrocore: style=strict

;; Strings, their functions, and the collection of the ones that aren't used any more. A string's value is its length
;; and its address, in three bytes. On the 664 and 6128 each string below HIMEM has its length once more in the two
;; bytes before it.

.scope Strings continued

;; Makes a string of the text between quotes. It stays in the program.
;; In: HL = the `"`
;; Out: HL = the text after the string
.proc GetLiteral
    INC HL
    CALL Begin
    Next:
    LD A,[HL]
    CP '"'
    JP Z,Statements::GetNext
    OR A
    JR Z,RemoveSpaces
    INC B
    INC HL
    JR Next
.endproc

;; Makes a string of a text that a 0 ends.
;; In: HL = the text
;; Out: HL = the 0
.proc FromText
    CALL Begin
    Next:
    LD A,[HL]
    OR A
    RET Z
    INC HL
    INC B
    JR Next
.endproc

;; Makes a string of a text for INPUT and READ. It ends at a comma, a certain character or the line's end.
;; In: HL = the text; A = the character
;; Out: HL = the end
.proc GetItem
    CALL Begin
    LD C,A
    Next:
    LD A,[HL]
    OR A
    JR Z,RemoveSpaces
    CP C
    JR Z,RemoveSpaces
    CP ','
    JR Z,RemoveSpaces
    INC HL
    INC B
    JR Next
.endproc

.if MODEL = 464

;; Begins a string at HL. The rest of the caller runs from here, and counts the characters in B.
;; In: HL = the text
.proc Begin
    POP DE                              ; the rest of the caller
    PUSH HL
    LD B,0
    CALL Helpers::JumpToDe
    POP DE
    PUSH HL
    LD HL,NewLength
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    CALL PushTemporary
    POP HL
    RET
.endproc

.else

;; Begins a string at HL. The rest of the caller runs from here, and counts the characters in B.
;; In: HL = the text
.proc Begin
    LD [NewAddress],HL
    POP DE                              ; the rest of the caller
    LD B,0
    CALL Helpers::JumpToDe
    LD A,B
    LD [NewLength],A
    JP PushTemporary
.endproc

.endif

;; Takes spaces and the like off the end of a string.
;; In: HL = the end; B = the length
;; Out: B = the length without them
;; Keeps: C, DE, HL, IX, IY
.proc RemoveSpaces
    PUSH HL
    INC B
    Next:
    DEC B
    JR Z,IsDone
    DEC HL
    LD A,[HL]
    CP ' '
    JR Z,Next
    CP Ascii::HT
    JR Z,Next
    CP Ascii::CR
    JR Z,Next
    CP Ascii::LF
    JR Z,Next
    IsDone:
    POP HL
    RET
.endproc

;; Writes the string value to the stream for output.
;; Keeps: C
.proc Show
    CALL Take
    RET Z
    Next:
    LD A,[DE]
    INC DE
    CALL Streams::WriteNotLineFeed
    DJNZ Next
    RET
.endproc

.if MODEL != 464

;; Writes the start of the string value.
;; In: C = the most characters, or 0 for all of them
;; Out: C = the characters that are missing to that number, 0 if none are
.proc ShowPart
    CALL Take
    RET Z
    LD A,C
    SUB B                               ; A = the characters that are missing, unless the string is longer
    JR NC,HasLength
    ADD A,B                             ; A = the most characters again; 0 for all
    JR Z,HasLength
    LD B,A
    XOR A
    HasLength:
    LD C,A
    JR Show::Next
.endproc

.endif

;; LOWER$: gives the string with small letters.
.proc Lower
    LD BC,ToLower
    JR ChangeCharacters
.endproc

;; Out: A = the small letter of a capital
;; Keeps: BC, DE, HL, IX, IY
.proc ToLower
    CP 'A'
    RET C
    CP 'Z'+1
    RET NC
    ADD A,'a'-'A'
    RET
.endproc

;; UPPER$: gives the string with capitals.
.proc Upper
    LD BC,Helpers::ToUpper
    ; Falls into ChangeCharacters.
.endproc

;; Gives the string with each character changed.
;; In: BC = the routine that changes A
.proc ChangeCharacters
    PUSH BC
    LD HL,[Values::Value]
.if MODEL = 464
    LD A,[HL]
    CALL Allocate
    PUSH DE
    CALL Take
    POP HL                              ; HL = the new string
.else
    CALL Take
    CALL AllocateNew                    ; DE = the new string
    INC HL
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C                              ; HL = the old one
.endif
    POP BC
    INC A
    Next:
    DEC A
    JP Z,PushTemporary
    PUSH AF
.if MODEL = 464
    LD A,[DE]
    INC DE
    CALL Helpers::JumpToBc
    LD [HL],A
    INC HL
.else
    LD A,[HL]
    INC HL
    CALL Helpers::JumpToBc
    LD [DE],A
    INC DE
.endif
    POP AF
    JR Next
.endproc

.if MODEL = 464

;; `+` for strings: joins two.
;; In: HL = the left one's length and address; the right one is the value
.proc Join
    PUSH HL
    LD A,[HL]
    LD HL,[Values::Value]
    ADD A,[HL]
    LD E,Error::STRING_TOO_LONG
    JP C,Errors::Raise
    CALL Allocate
    POP HL
    PUSH DE
    PUSH HL
    CALL Take
    LD C,B
    EX DE,HL
    EX [SP],HL                          ; the right one's address waits on the stack
    CALL Release
    POP HL
    EX [SP],HL
    LD A,B
    CALL CopyPart
    POP DE
    LD A,C
    CALL CopyPart
    JP PushTemporary
.endproc

.else

;; `+` for strings: joins two.
;; In: HL = the left one's length and address; the right one is the value
;; Keeps: IX, IY
.proc Join
    LD DE,[Values::Value]
    LD A,[DE]
    ADD A,[HL]
    JR NC,Fits
    CALL Errors::RaiseInline
    .byte Error::STRING_TOO_LONG
    Fits:
    CALL AllocateNew
    CALL TakeTwo
    PUSH DE
    PUSH BC
    LD C,B
    CALL PushTemporary
    LD A,C
    CALL Helpers::CopyShort
    POP BC
    POP HL
    LD A,C
    JP Helpers::CopyShort
.endproc

.endif

.if MODEL = 464

;; Copies a string to another place.
;; In: DE = the string; HL = the place; A = the length
;; Out: HL = the byte after the copy; DE = the byte after the string
;; Keeps: A, BC, IX, IY
.proc CopyPart
    PUSH BC
    EX DE,HL
    LD C,A
    LD B,0
    OR A
    CALL NZ,Helpers::CopyUp
    EX DE,HL
    POP BC
    RET
.endproc

;; Compares two strings.
;; In: HL = the left one's length and address; the right one is the value
;; Out: A = 1 if the left one is less, 0 if they are the same, and -1 if it is greater
;; Keeps: IX, IY
.proc Compare
    PUSH HL
    CALL Take
    LD C,B
    POP HL
    PUSH DE
    CALL Release
    POP HL
    Next:
    LD A,B
    OR C
    RET Z
    LD A,C
    OR A
    JR Z,IsDifferent                    ; the right one's end
    LD A,B
    OR A
    JR Z,LeftIsDone                     ; the left one's end
    DEC B
    DEC C
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JR Z,Next
    IsDifferent:
    CCF
    LeftIsDone:
    SBC A,A
    RET NZ
    INC A
    RET
.endproc

.else

;; Compares two strings.
;; In: HL = the left one's length and address; the right one is the value
;; Out: A = 1 if the left one is less, 0 if they are the same, and -1 if it is greater
;; Keeps: IX, IY
.proc Compare
    CALL TakeTwo
    XOR A
    Next:
    CP C
    JR Z,RightIsDone                    ; the right one's end
    CP B
    JR Z,IsLess                         ; the left one's end
    DEC B
    DEC C
    LD A,[DE]
    INC DE
    SUB [HL]
    INC HL
    JR Z,Next
    SBC A,A
    RET NZ
    IsLess:
    INC A
    RET
    RightIsDone:
    CP B
    RET Z
    SBC A,A
    RET
.endproc

.endif

.if MODEL != 464

;; Takes the two strings of an operator.
;; In: HL = the left one's length and address; the right one is the value
;; Out: HL, B = the left one's address and length; DE, C = the right one's
;; Keeps: IX, IY
.proc TakeTwo
    CALL Take
    LD C,B
    PUSH DE
    CALL Release
    EX DE,HL
    POP DE
    RET
.endproc

.endif

.if MODEL = 464

;; BIN$: gives the binary digits of an integer.
.proc Bin
    CALL GetTwo
    PUSH DE
    CALL Formatting::ToBinary
    EX DE,HL
    JR CopyText
.endproc

.else

;; BIN$: gives the binary digits of an integer.
.proc Bin
    LD BC,1<<8|1
    JR BinOrHex
.endproc

.endif

.if MODEL = 464

;; HEX$: gives the hexadecimal digits of an integer.
.proc Hex
    CALL GetTwo
    PUSH DE
    CALL Formatting::ToHexadecimal
    EX DE,HL
    JR CopyText
.endproc

.else

;; HEX$: gives the hexadecimal digits of an integer.
.proc Hex
    LD BC,4<<8|$0F
    ; Falls into BinOrHex.
.endproc

.endif

.if MODEL = 464

;; Reads the number and the least number of digits for BIN$ and HEX$.
;; Out: DE = the text; HL = the number's place on <Memory::Stack>; C = its type; B = the digits
.proc GetTwo
    CALL Expressions::Evaluate
    CALL Values::Push
    CALL Statements::SkipComma
    SBC A,A
    CALL C,Arguments::GetByte
    CP 17                               ; not more than 16 digits
    JP NC,RaiseImproperArgument
    LD B,A
    CALL Statements::Expect
    .byte ')'
    EX DE,HL
    LD A,C
    JP Memory::Release
.endproc

.endif

.if MODEL != 464

;; In: B = the bits of a digit; C = a digit's mask
.proc BinOrHex
    PUSH BC
    CALL Expressions::Evaluate
    PUSH HL
    CALL Values::GetAddress
    EX [SP],HL
    CALL Statements::SkipComma
    SBC A,A
    CALL C,Arguments::GetByte
    CP 17                               ; not more than 16 digits
    JP NC,Errors::RaiseImproperArgument
    LD B,A
    CALL Statements::ExpectClose
    LD A,B
    EX DE,HL
    POP HL
    POP BC
    PUSH DE
    CALL Formatting::ToBase
    JR CopyText
.endproc

.endif

;; DEC$: gives a number as a format like those of PRINT USING says.
.proc Dec
.if MODEL = 464
    CALL Statements::Expect
    .byte '('
    CALL Expressions::Evaluate
    CALL Statements::Expect
    .byte ','
    CALL Values::Push
    CALL Arguments::GetString
    CALL Statements::Expect
    .byte ')'
.else
    CALL Expressions::Evaluate
    CALL Statements::ExpectComma
    CALL Values::Push
    CALL Arguments::GetString
    CALL Statements::ExpectClose
.endif
    PUSH HL
    LD A,C
    CALL Memory::Release
    PUSH DE
    LD A,C
    CALL Values::Load
    POP DE
    LD A,B
    OR A
    CALL NZ,Print::ReadNumberField      ; BC, HL: the field's format
.if MODEL = 464
    JR NC,RaiseImproperArgument
    LD A,B                              ; nothing can follow the field
    OR A
    JR NZ,RaiseImproperArgument
.else
    JP NC,Errors::RaiseImproperArgument
    LD A,B                              ; nothing can follow the field
    OR A
    JP NZ,Errors::RaiseImproperArgument
.endif
    LD A,C
    CALL Formatting::FormatValue
    JR CopyText
.if MODEL = 464
    RaiseImproperArgument:
    JP Strings::RaiseImproperArgument
.endif
.endproc

;; STR$: gives a number's text.
.proc Str
    PUSH HL
    CALL Formatting::ValueForPrint
    ; Falls into CopyText.
.endproc

;; Makes a string of a text that a 0 ends, with a copy of it.
;; In: HL = the text; on the stack: HL for the caller
.proc CopyText
    PUSH HL
.if MODEL = 464
    LD BC,-1 & $FFFF
    Next:
    INC BC
    LD A,[HL]
    INC HL
    OR A
    JR NZ,Next
    LD A,C
    CALL Allocate
    POP HL
    OR A
    PUSH DE
    CALL NZ,Helpers::CopyUp
    POP DE
    CALL PushTemporary
.else
    LD C,$FF
    XOR A
    Next:
    INC C
    CP [HL]
    INC HL
    JR NZ,Next
    POP HL
    LD A,C
    CALL Allocate
    CALL Helpers::CopyShort
.endif
    POP HL
    RET
.endproc

;; LEFT$: gives the first characters of a string.
.proc Left
    CALL GetStringAndNumber
.if MODEL = 464
    LD C,0
.endif
    JR GetPart
.endproc

;; RIGHT$: gives the last characters of a string.
.proc Right
    CALL GetStringAndNumber
    LD A,[DE]
    SUB B                               ; where they start; the whole string if it is too short
.if MODEL != 464
    JR C,GetPart
.endif
    LD C,A
    JR GetPart
.endproc

.if MODEL = 464

;; MID$: gives a part of a string.
.proc Mid
    CALL Statements::Expect
    .byte '('
    CALL GetStringAndNumber
    LD A,B
    OR A
    JP Z,RaiseImproperArgument
    DEC B
    LD C,B                              ; C = the characters before it
    PUSH DE
    PUSH BC
    CALL GetOptionalNumber
    POP BC
    EX [SP],HL
    LD A,[HL]
    SUB C
    LD B,0
    JR C,HasLength
    CP E
    LD B,A
    JR C,HasLength
    LD B,E
    HasLength:
    EX DE,HL
    POP HL
    ; Falls into GetPart.
.endproc

.else

;; MID$: gives a part of a string.
.proc Mid
    CALL Statements::ExpectOpen
    CALL GetStringAndNumber
    JP Z,Errors::RaiseImproperArgument
    DEC B
    LD C,B                              ; C = the characters before it
    CALL GetOptionalNumber
    ; Falls into GetPart.
.endproc

.endif

.if MODEL = 464

;; Makes a string of a part of one.
;; In: DE = the string's length and address; B = the part's length; C = the characters before it
.proc GetPart
    CALL Statements::Expect
    .byte ')'
    GetPart:
    PUSH HL
    EX DE,HL
    LD A,[HL]
    CP B
    LD A,B
    JR NC,Fits
    LD A,[HL]
    LD C,0
    Fits:
    PUSH AF
    CALL Allocate
    PUSH DE
    CALL Release
    EX DE,HL
    POP DE
    LD B,0
    ADD HL,BC
    POP AF
    LD C,A
    OR A
    CALL NZ,Helpers::CopyUp
    CALL PushTemporary
    POP HL
    RET
.endproc

.else

;; Makes a string of a part of one.
;; In: DE = the string's length and address; B = the part's length; C = the characters before it
;; Keeps: IX, IY
.proc GetPart
    CALL Statements::ExpectClose
    PUSH HL
    EX DE,HL
    CALL LimitLength
    CALL AllocateNew                    ; a new string for it
    CALL Release
    EX DE,HL
    CALL PushTemporary
    LD B,0
    ADD HL,BC
    JR MidStatement::Copy               ; HL = the part
.endproc

.endif

.if MODEL = 464

;; MID$ as a statement: overwrites a part of a variable's string.
.proc MidStatement
    CALL Statements::Expect
    .byte '('
    CALL Variables::GetOrMake
    CALL Values::ExpectString
    PUSH HL
    EX DE,HL
    CALL GetOwn                         ; the string has to be the variable's own
    EX [SP],HL
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetByteAboveZero
    LD B,A
    CALL GetOptionalNumber
    LD C,E
    CALL Statements::Expect
    .byte ')'
    CALL Statements::Expect
    .byte Token::EQUAL
    PUSH BC
    CALL Arguments::GetString
    LD A,B
    POP BC
    EX [SP],HL
    INC C
    DEC C
    JR Z,IsDone
    PUSH AF
    LD A,[HL]
    SUB B
    JP C,RaiseImproperArgument
    INC A
    CP C
    JR C,HasLength
    LD A,C
    HasLength:
    LD C,A
    LD A,B
    DEC A
    INC HL
    ADD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    POP AF
    LD B,A
    EX DE,HL
    LD A,C
    CP B
    JR C,Copy
    LD A,B
    Copy:
    LD C,A
    LD B,0
    OR A
    CALL NZ,Helpers::CopyUp
    IsDone:
    POP HL
    RET
.endproc

.else

;; MID$ as a statement: overwrites a part of a variable's string.
.proc MidStatement
    CALL Statements::ExpectOpen
    CALL Variables::GetOrMake
    CALL Values::ExpectString
    PUSH HL
    EX DE,HL
    CALL GetOwn                         ; the string has to be the variable's own
    EX [SP],HL
    CALL GetOptionalNumber::GetNumber
    JP Z,Errors::RaiseImproperArgument
    DEC A                               ; C = the characters before it
    LD C,A
    CALL GetOptionalNumber
    CALL Statements::ExpectClose
    CALL Statements::ExpectEqual
    PUSH BC
    CALL Arguments::GetString
    LD A,B
    POP BC
    EX [SP],HL
    CP B                                ; not more than there are new ones
    JR NC,HasLength
    LD B,A
    HasLength:
    CALL LimitLength
    INC HL
    LD B,[HL]
    INC HL
    LD H,[HL]
    LD L,B
    LD B,0
    ADD HL,BC
    EX DE,HL
    Copy:
    CALL Helpers::CopyShort
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; Reads a string, a comma and a number.
;; Out: DE = the string's length and address; B = the number
.proc GetStringAndNumber
    CALL Arguments::GetStringValue
    CALL Statements::Expect
    .byte ','
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL
    CALL Arguments::GetByte
    LD B,A
    POP DE
    RET
.endproc

.else

;; Reads a string, a comma and a number.
;; Out: DE = the string's length and address; B = the number; C = 0
.proc GetStringAndNumber
    CALL Arguments::GetStringValue
    EX DE,HL
    LD HL,[Values::Value]
    EX DE,HL
    LD C,0
    JR GetOptionalNumber::GetNumber
.endproc

.endif

.if MODEL = 464

;; Reads a comma and a number.
;; Out: E = the number, or 255 if a bracket follows
.proc GetOptionalNumber
    LD E,$FF
    LD A,[HL]
    CP ')'
    RET Z
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetByte
    LD E,A
    RET
.endproc

.else

;; Reads a comma and a number.
;; Out: B = the number, or 255 if a bracket follows; zero set for 0, or with the bracket
;; Keeps: C, DE
.proc GetOptionalNumber
    LD B,$FF
    LD A,[HL]
    CP ')'
    RET Z
    GetNumber:
    PUSH DE
    CALL Statements::ExpectComma
    CALL Arguments::GetByte
    LD B,A
    POP DE
    OR A
    RET
.endproc

.endif

.if MODEL != 464

;; Makes the length of a part fit the string.
;; In: HL = the string's length and address; C = the characters before the part; B = the part's length
;; Out: A = the length
;; Keeps: BC, DE, HL, IX, IY
.proc LimitLength
    LD A,[HL]
    SUB C
    JR NC,HasRest
    XOR A
    HasRest:
    CP B
    RET C
    LD A,B
    RET
.endproc

.endif

;; LEN: gives a string's length.
;; Keeps: C, IX, IY
.proc Len
    CALL Take
.if MODEL = 464
    JP Values::SetByte
.else
    JR Asc::SetByte
.endif
.endproc

;; ASC: gives the code of a string's first character.
;; Keeps: C, IX, IY
.proc Asc
    CALL GetFirstCharacter
.if MODEL != 464
    SetByte:
.endif
    JP Values::SetByte
.endproc

;; CHR$: gives a string of one character.
.proc Chr
    CALL ToByte
    ; Falls into MakeFromCharacter.
.endproc

.if MODEL = 464

;; Makes a string of one character.
;; In: A = the character
;; Keeps: BC
.proc MakeFromCharacter
    PUSH AF
    LD A,1
    CALL Allocate
    POP AF
    LD [DE],A
    JP PushTemporary
.endproc

.else

;; Makes a string of one character.
;; In: A = the character
;; Keeps: A, HL, IX, IY
.proc MakeFromCharacter
    SCF
    ; Falls into MakeFromCharacterOrEmpty.
.endproc

.endif

.if MODEL != 464

;; Makes a string of one character, or an empty one.
;; In: A = the character; carry set if there is one
;; Keeps: A, HL, IX, IY
.proc MakeFromCharacterOrEmpty
    LD C,A
    SBC A,A
    AND 1
    JR Fill
.endproc

.endif

.if MODEL = 464

;; INKEY$: gives a key's character, or an empty string.
;; Keeps: BC, HL
.proc Inkey
    PUSH HL
    CALL MakeFromKey
    POP HL
    RET
.endproc

.else

;; INKEY$: gives a key's character, or an empty string.
;; Keeps: HL, IX, IY
.proc Inkey
    CALL Streams::PollKey
    JR NC,MakeFromCharacterOrEmpty
    CP KEY_ESCAPE
    JR Z,MakeFromCharacterOrEmpty
    CP BREAK_MARK
    JR Z,MakeFromCharacterOrEmpty
    JR MakeFromCharacter
.endproc

.endif

.if MODEL = 464

.proc MakeFromKey
    CALL Streams::PollKey
    JR C,MakeFromCharacter
    XOR A
    LD [NewLength],A
    JP PushTemporary
.endproc

;; STRING$: gives a string of one character again and again.
.proc StringFunction
    CALL Arguments::GetByte
    LD C,A
    CALL Statements::Expect
    .byte ','
    CALL Expressions::Evaluate
    CALL Statements::Expect
    .byte ')'
    PUSH HL
    CALL Values::IsString
    JR Z,IsString
    CALL ToByte
    JR HasCharacter
    IsString:
    CALL GetFirstCharacter
    HasCharacter:
    LD B,C
    ; Falls into MakeOfCharacter.
.endproc

.else

;; STRING$: gives a string of one character again and again.
.proc StringFunction
    CALL Arguments::GetByte
    PUSH AF
    CALL Statements::ExpectComma
    CALL Expressions::Evaluate
    CALL Statements::ExpectClose
    CALL GetCharacterArgument
    LD C,A
    POP AF
    JR Fill
.endproc

.endif

.if MODEL = 464

;; Makes a string of the same character again and again.
;; In: A = the character; B = how often; on the stack: HL for the caller
.proc MakeOfCharacter
    LD C,A
    JR Space::Fill
.endproc

.endif

.if MODEL != 464

;; Out: A = the value as a character: a number, or a string's first character
;; Keeps: C, HL, IY
.proc GetCharacterArgument
    CALL Values::IsString
    JR NZ,ToByte
    ; Falls into GetFirstCharacter.
.endproc

;; Out: A = the first character of the string value
;; Keeps: C, HL, IX, IY
.proc GetFirstCharacter
    CALL Take
    JR Z,RaiseImproperArgument
    LD A,[DE]
    RET
.endproc

.endif

.if MODEL = 464

;; SPACE$: gives a string of spaces.
;; Keeps: HL
.proc Space
    CALL ToByte
    LD B,A
    LD C,' '
    PUSH HL
    Fill:
    LD A,B
    CALL Allocate
    INC B
    Next:
    DEC B
    JR Z,IsDone
    LD A,C
    LD [DE],A
    INC DE
    JR Next
    IsDone:
    CALL PushTemporary
    POP HL
    RET
.endproc

.else

;; SPACE$: gives a string of spaces.
;; Keeps: HL, IY
.proc Space
    CALL ToByte
    LD C,' '
    ; Falls into Fill.
.endproc

.endif

.if MODEL = 464

;; Out: A = the first character of the string value
;; Keeps: C, HL, IX, IY
.proc GetFirstCharacter
    CALL Take
    JR Z,RaiseImproperArgument
    LD A,[DE]
    RET
.endproc

.endif

.if MODEL != 464

;; Makes a string of one character again and again.
;; In: A = how often; C = the character
;; Keeps: C, HL, IX, IY
.proc Fill
    LD B,A
    CALL Allocate
    LD A,C
    INC B
    Next:
    DEC B
    RET Z
    LD [DE],A
    INC DE
    JR Next
.endproc

.endif

;; VAL: gives the number at the start of a string.
.proc Val
    CALL Take
    JP Z,Values::SetByte
    EX DE,HL
    PUSH HL
    LD E,A
    LD D,0
    ADD HL,DE
    LD E,[HL]                           ; a 0 has to end the text while the number is read
    LD [HL],D
    EX [SP],HL
    PUSH DE
    CALL Reading::ReadNumber
    POP DE
    POP HL
    LD [HL],E
    RET C
.if MODEL = 464
    LD E,$0D
    JR RaiseImproperArgument::RaiseError
.else
    CALL Errors::RaiseInline
    .byte Error::TYPE_MISMATCH
.endif
.endproc

.if MODEL = 464

;; Out: A = the value as a number from 0 to 255
;; Keeps: BC, HL, IY
.proc ToByte
    PUSH HL
    CALL Values::GetInteger
    EX DE,HL
    POP HL
    LD A,D
    OR A
    LD A,E
    RET Z
    ; Falls into RaiseImproperArgument.
.endproc

.else

;; Out: A = the value as a number from 0 to 255; zero set
;; Keeps: BC, DE, HL, IY
.proc ToByte
    PUSH HL
    CALL Values::GetInteger
    LD A,H
    OR A
    LD A,L
    POP HL
    RET Z
    ; Falls into RaiseImproperArgument.
.endproc

.endif

.if MODEL = 464

.proc RaiseImproperArgument
    LD E,Error::IMPROPER_ARGUMENT
    RaiseError:
    JP Errors::Raise
.endproc

.else

.proc RaiseImproperArgument
    JP Errors::RaiseImproperArgument
.endproc

.endif

.if MODEL = 464

;; INSTR: finds a string in another one.
.proc Instr
    CALL Expressions::Evaluate
    CALL Values::IsString
    LD C,1                              ; from the first character
    JR Z,HasStart
    CALL ToByte
    OR A
    JP Z,RaiseImproperArgument
    LD C,A
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetStringValue
    HasStart:
    CALL Statements::Expect
    .byte ','
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL
    CALL Arguments::GetString
    CALL Statements::Expect
    .byte ')'
    EX [SP],HL
    LD A,C
    CALL FindString
    CALL Values::SetByte
    POP HL
    RET
.endproc

.else

;; INSTR: finds a string in another one.
.proc Instr
    CALL Expressions::Evaluate
    CALL Values::IsString
    LD C,1                              ; from the first character
    JR Z,HasStart
    CALL ToByte
    OR A
    JP Z,Errors::RaiseImproperArgument
    LD C,A
    CALL Statements::ExpectComma
    CALL Arguments::GetStringValue
    HasStart:
    CALL Statements::ExpectComma
    PUSH HL
    LD HL,[Values::Value]
    EX [SP],HL
    CALL Arguments::GetString
    CALL Statements::ExpectClose
    EX [SP],HL
    LD A,C
    LD C,B
    PUSH DE
    PUSH AF
    CALL Release
    ; DE and B = the string to search; C = the length of the one to look for; on the stack: where to start, and the
    ; address of the one to look for.
    EX DE,HL
    POP AF
    LD E,A
    LD D,0
    ADD HL,DE
    DEC HL
    LD A,B
    SUB E
    INC A                               ; B = the characters from there on
    LD B,A
    LD A,E
    POP DE
    JR C,SetZero
    INC C                               ; an empty string is there at once
    DEC C
    JR Z,SetPlace
    NextPlace:
    PUSH AF
    LD A,B
    CP C
    JR C,IsNotThere
    PUSH HL
    PUSH DE
    PUSH BC
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,IsDifferent
    INC HL
    INC DE
    DEC C
    JR NZ,NextCharacter
    POP BC
    POP DE
    POP HL
    POP AF
    JR SetPlace
    IsDifferent:
    POP BC
    POP DE
    POP HL
    POP AF
    INC A
    INC HL
    DEC B
    JR NextPlace
    IsNotThere:
    POP AF
    SetZero:
    XOR A
    SetPlace:
    CALL Values::SetByte
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; Finds a string in another one.
;; In: DE, B = the string to look for; HL = the length and address of the string to search; A = where to start
;; Keeps: IX, IY
.proc FindString
    PUSH AF
    LD C,B
    PUSH DE
    CALL Release
    POP HL
    POP AF
    PUSH HL
    LD L,A
    LD H,B
    LD A,B
    CP L
    JR C,IsNotThere
    DEC L
    LD A,L
    ADD A,E
    LD E,A
    ADC A,D
    SUB E
    LD D,A
    LD A,B
    SUB L
    LD B,A
    LD A,C
    SUB 1
    LD A,L
    INC A
    JR C,Return
    EX [SP],HL
    NextPlace:
    PUSH BC
    PUSH DE
    PUSH HL
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,IsDifferent
    INC HL
    DEC C
    JR Z,IsFound
    INC DE
    DEC B
    JR NZ,NextCharacter
    POP HL
    POP DE
    POP BC
    JR IsNotThere
    IsDifferent:
    POP HL
    POP DE
    POP BC
    INC DE
    DEC B
    JR NZ,NextPlace
    IsNotThere:
    XOR A
    Return:
    POP DE
    RET
    IsFound:
    POP HL
    POP DE
    POP BC
    POP HL
    LD A,H
    SUB B
    INC A
    RET
.endproc

;; Copies the variables' strings that are in the program, before it changes.
.proc CopyFromProgram
    LD DE,MakeOwn
    JP Variables::ForEachString
.endproc

.else

;; Copies the variables' strings that are in the program, before it changes.
;; Keeps: DE, HL, IX, IY
.proc CopyFromProgram
    PUSH DE
    PUSH HL
    LD DE,MakeOwn
    CALL Variables::ForEachString
    POP HL
    POP DE
    RET
.endproc

.endif

.if MODEL = 464

;; Copies a variable's string if it is in the program, as it is going to be changed.
;; In: HL = the string's length and address
;; Keeps: HL
.proc GetOwn
    PUSH HL
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    OR A
    CALL NZ,MakeOwn
    POP HL
    RET
.endproc

.else

;; Copies a variable's string if it is in the program, as it is going to be changed.
;; In: HL = the string's length and address
;; Keeps: HL, IX, IY
.proc GetOwn
    PUSH HL
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    OR A
    CALL NZ,MakeOwn
    POP HL
    RET
.endproc

.endif

;; Copies a string that is not between HIMEM and the free memory. <Variables::ForEachString> calls it.
;; In: BC = the string's address; DE = where the high byte of it is
.proc MakeOwn
    LD HL,[Memory::Strings]
    CALL Helpers::CompareBc
    JR NC,Copy
    LD HL,[Memory::StringsTop]
    CALL Helpers::CompareBc
    RET NC
    Copy:
    EX DE,HL
    DEC HL
    DEC HL
    PUSH HL
    CALL Strings::Copy
.if MODEL = 464
    EX DE,HL
    POP HL
    JP CopyDescriptor
.else
    POP HL
    ; Falls into StoreNew.
.endif
.endproc

.if MODEL != 464

;; Stores the length and the address of the new string.
;; In: HL = the place
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
.proc StoreNew
    LD A,[NewLength]
    LD [HL],A
    INC HL
    LD DE,[NewAddress]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    RET
.endproc

.endif

;; Gives a string for DEF FN: a copy, unless it is a temporary one. The 464 doesn't copy a variable's either.
.proc CopyUnlessTemporary
.if MODEL = 464
    LD HL,[Values::Value]
    LD DE,NewLength
    CALL Helpers::CompareDe
.else
    CALL IsTemporary
.endif
    RET C
    CALL Copy
    JP PushTemporary
.endproc

.if MODEL = 464

;; Gives the string value to a variable. It is copied if it is another variable's.
;; Out: HL = the string's length and address
.proc GetForVariable
    LD HL,[Values::Value]
    PUSH HL
    LD A,[HL]
    OR A
    JR Z,Release
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[Memory::BeforeProgram]       ; a string in the program can stay there
    CALL Helpers::CompareDe
    JR NC,Copy
    LD HL,[Memory::StringsTop]
    CALL Helpers::CompareDe
    JR C,Copy
    LD HL,[Memory::ProgramEnd]
    CALL Helpers::CompareDe
    JR NC,Release
    POP HL
    PUSH HL
    LD DE,Temporaries
    CALL Helpers::CompareDe
    JR NZ,Copy
    Release:
    POP HL
    JP PopTemporary
    Copy:
    POP HL
    CALL PopTemporary
    ; Falls into Copy.
.endproc

.else

;; Gives the string value to a variable. It is copied if it is another variable's.
;; Out: HL = the string's length and address
;; Keeps: IX, IY
.proc GetForVariable
    LD HL,[Values::Value]
    CALL PopTemporary
    LD A,B
    OR A
    RET Z
    PUSH HL
    LD HL,[Memory::BeforeProgram]       ; a string in the program can stay there
    CALL Helpers::CompareDe
    LD HL,[Memory::StringsTop]
    EX DE,HL
    CALL C,Helpers::CompareDe
    JR NC,Test
    LD DE,[Memory::ProgramEnd]
    CALL Helpers::CompareDe
    CALL NC,IsTemporary                 ; a temporary one needs no copy
    Test:
    POP HL
    RET C
    ; Falls into Copy.
.endproc

.endif

;; Makes a copy of a string.
;; In: HL = its length and address
;; Out: HL = <NewLength>
.proc Copy
    LD A,[HL]
.if MODEL = 464
    CALL Allocate
    PUSH DE
    LD C,[HL]
    LD B,0
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,B
    OR C
    CALL NZ,Helpers::CopyUp
.else
    CALL AllocateNew
    PUSH DE
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    CALL Helpers::CopyShort
.endif
    POP DE
    LD HL,NewLength
    RET
.endproc

.if MODEL = 464

;; Copies a string's length and address.
;; In: DE = from where; HL = to where
;; Out: DE, HL = the bytes after them
;; Keeps: BC, IX, IY
.proc CopyDescriptor
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
    RET
.endproc

.endif

;; Forgets the strings of expressions.
;; Keeps: A, F, BC, DE, IX, IY
.proc ForgetTemporaries
    LD HL,Temporaries
    LD [NextTemporary],HL
    RET
.endproc

.if MODEL != 464

;; Makes room for a string, and makes it the value.
;; In: A = the length
;; Out: DE = the place
;; Keeps: BC, HL, IX, IY
.proc Allocate
    CALL AllocateNew
    ; Falls into PushTemporary.
.endproc

.endif

;; Makes the new string the value, in <Temporaries>.
;; Keeps: BC, IX, IY
.proc PushTemporary
.if MODEL != 464
    PUSH HL
.endif
    LD A,Type::STRING
    LD [Values::Type],A
    LD HL,[NextTemporary]
    LD [Values::Value],HL
    LD DE,NewLength                     ; the ten places are full
    CALL Helpers::CompareDe
.if MODEL = 464
    LD E,Error::STRING_TOO_COMPLEX
    JP Z,Errors::Raise
    LD DE,NewLength
    CALL CopyDescriptor
    LD [NextTemporary],HL
.else
    LD A,Error::STRING_TOO_COMPLEX
    JP Z,Errors::Raise
    CALL StoreNew
    LD [NextTemporary],HL
    POP HL
.endif
    RET
.endproc

;; Takes the string value.
;; Out: B, A = its length; DE = its address; zero = set if it is empty
;; Keeps: C, HL, IX, IY
.proc Take
    PUSH HL
    CALL Values::ExpectString
    LD HL,[Values::Value]
    CALL Release
    POP HL
    LD A,B
    OR A
    RET
.endproc

.if MODEL = 464

;; Takes a string, and gives its memory back if it was the last temporary one and is the lowest string.
;; In: HL = its length and address
;; Out: B = its length; DE = its address
;; Keeps: C, IX, IY
.proc Release
    CALL PopTemporary
    RET NZ
    PUSH DE
    DEC DE
    LD HL,[Memory::Strings]
    CALL Helpers::CompareDe
    JR NZ,Return
    LD E,B
    LD D,0
    ADD HL,DE
    LD [Memory::Strings],HL
    Return:
    POP DE
    RET
.endproc

.else

;; Takes a string, and gives its memory back if it was the last temporary one and is the lowest string.
;; In: HL = its length and address
;; Out: B = its length; DE = its address
;; Keeps: C, IX, IY
.proc Release
    CALL PopTemporary
    RET NZ
    LD A,B
    OR A
    RET Z
    LD HL,[Memory::Strings]             ; the lowest string starts 3 bytes above, after its length
    INC HL
    INC HL
    INC HL
    CALL Helpers::CompareDe
    RET NZ
    DEC HL
    DEC HL
    LD L,[HL]
    LD H,0
    ADD HL,DE
    DEC HL
    LD [Memory::Strings],HL
    RET
.endproc

.endif

.if MODEL != 464

;; Takes a string, and takes it out of <Temporaries> if it is the last one.
;; In: HL = its length and address
;; Out: B = its length; DE = its address; zero set if it was the last temporary one
;; Keeps: C, HL, IX, IY
.proc PopTemporary
    PUSH HL
    LD DE,[NextTemporary]
    DEC DE
    DEC DE
    DEC DE
    CALL Helpers::CompareDe
    JR NZ,Load
    LD [NextTemporary],DE
    Load:
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    RET
.endproc

;; Finds if the string value is a temporary one.
;; Out: carry = set if it is
;; Keeps: BC, DE, IX, IY
.proc IsTemporary
    LD HL,[Values::Value]
    LD A,<(Temporaries-1)
    SUB L
    LD A,>(Temporaries-1)
    SBC A,H
    RET
.endproc

.endif

.if MODEL = 464

;; Takes a string off <Temporaries> if it is the last one there.
;; In: HL = its length and address
;; Out: B = its length; DE = its address; zero set if it was the last one
;; Keeps: C, HL, IX, IY
.proc PopTemporary
    PUSH HL
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    EX DE,HL
    LD HL,[NextTemporary]
    DEC HL
    DEC HL
    DEC HL
    CALL Helpers::CompareDe
    JR NZ,Return
    LD [NextTemporary],HL
    Return:
    EX DE,HL
    POP DE
    RET
.endproc

.else

;; Makes room for a new string.
;; In: A = its length
;; Out: DE = its place, also in <NewAddress>, and the length in <NewLength>
;; Keeps: A, BC, HL, IX, IY
.proc AllocateNew
    PUSH HL
    PUSH BC
    LD C,A
    OR A
    CALL NZ,Memory::AllocateString
    LD A,C
    LD [NewLength],A
    LD [NewAddress],HL
    EX DE,HL
    POP BC
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; Makes room for a string, and puts its length and address in <NewLength> and <NewAddress>.
;; In: A = the length
;; Out: DE = the place
;; Keeps: A, BC, HL
.proc Allocate
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH AF
    CALL Memory::AllocateString
    POP AF
    LD HL,NewLength
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    POP BC
    POP AF
    RET
.endproc

.endif

;; FRE: gives the size of the free memory. With a string it collects the garbage first.
;; Keeps: C
.proc Fre
    CALL Values::IsString
    JR NZ,GetSize
    CALL Take
    CALL CollectGarbage
    GetSize:
    CALL Memory::GetFree
    JP Values::SetUnsigned
.endproc

.if MODEL = 464

;; Moves the strings that are in use together, up to HIMEM: again and again the highest one that hasn't moved.
;; Keeps: BC, DE, HL
.proc CollectGarbage
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[Memory::StringsTop]
    Next:
    LD [Memory::Strings],HL
    LD HL,0
    LD [LastFound],HL
    LD HL,[Memory::ArraysEnd]
    LD [LastAddress],HL
    CALL FindHighest
    LD HL,[LastFound]
    LD A,H
    OR L
    JR Z,IsDone
    LD D,[HL]                           ; where its address is
    DEC HL
    LD E,[HL]
    PUSH HL
    DEC HL
    LD C,[HL]                           ; its length
    LD B,0
    LD HL,[Memory::Strings]
    EX DE,HL
    ADD HL,BC
    DEC HL
    CALL Helpers::CopyDown
    INC DE
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    DEC DE
    EX DE,HL
    JR Next
    IsDone:
    POP HL
    POP DE
    POP BC
    RET
.endproc

.else

;; Moves the strings that are in use together, up to HIMEM. Each string's length before it is swapped for a moment with
;; the address of its variable, so that one way through the memory finds them all.
;; Keeps: BC, DE, HL, IX, IY
.proc CollectGarbage
    PUSH HL
    PUSH DE
    PUSH BC
    LD HL,Temporaries                   ; first the temporary strings
    JR Test
    NextTemporary:
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    OR A
    CALL NZ,MarkString
    EX DE,HL
    INC HL
    Test:
    LD DE,[Strings::NextTemporary]
    CALL Helpers::CompareDe
    JR NZ,NextTemporary
    LD DE,MarkString                    ; then the variables'
    CALL Variables::ForEachString
    LD HL,[Memory::StringsTop]
    PUSH HL
    LD HL,[Memory::Strings]
    INC HL                              ; HL = the two bytes before the lowest string
    LD E,L
    LD D,H                              ; DE = where they go
    JR TestString
    NextString:
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC B                               ; no string has its address here: it isn't used
    DEC B
    JR Z,IsUnused
    DEC HL
    LD A,[BC]
    LD C,A
    LD B,0
    INC BC
    INC BC
    LDIR
    JR TestString
    IsUnused:
    INC HL
    ADD HL,BC
    TestString:
    POP BC
    PUSH BC                             ; the top of the strings
    CALL Helpers::CompareBc
    JR C,NextString
    DEC DE
    LD HL,[Memory::Strings]
    EX DE,HL
    CALL Helpers::GetDistance           ; then all of them move up to the top
    POP DE
    CALL Helpers::CompareDe
    PUSH AF
    PUSH DE
    CALL Helpers::CopyDown
    EX DE,HL
    LD [Memory::Strings],HL
    POP BC
    INC HL
    JR TestLength
    NextLength:
    ; the address in front of the string is swapped with its length again, and the variable gets the new address
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD A,[DE]
    LD [HL],A
    INC HL
    LD [HL],0
    INC HL
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    LD L,A
    LD H,0
    ADD HL,DE
    TestLength:
    CALL Helpers::CompareBc
    JR C,NextLength
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

;; Finds the string with the highest address below those that have moved.
.proc FindHighest
    LD HL,Temporaries
    NextTemporary:
    LD DE,[Strings::NextTemporary]
    CALL Helpers::CompareDe
    JR Z,TestVariables
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH HL
    EX DE,HL
    OR A
    CALL NZ,TestString
    POP HL
    INC HL
    JR NextTemporary
    TestVariables:
    LD DE,TestString
    JP Variables::ForEachString
.endproc

;; The routine for <Variables::ForEachString> of <FindHighest>.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: BC, IX, IY
.proc TestString
    LD HL,[Memory::Strings]
    CALL Helpers::CompareBc             ; it has moved
    RET C
    ; Falls into MarkString.
.endproc

;; Keeps a string as the last one found if none so far was higher.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: BC, IX, IY
.proc MarkString
    LD HL,[LastAddress]
    CALL Helpers::CompareBc             ; a higher one was found, or it is in the program
    RET NC
    EX DE,HL
    LD [LastFound],HL
    LD [LastAddress],BC
    RET
.endproc

.else

;; The routine for <Variables::ForEachString> of <CollectGarbage>.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: DE, IX, IY
.proc MarkString
    LD HL,[Memory::ArraysEnd]
    CALL Helpers::CompareBc             ; a string in the program doesn't move
    RET NC
    ; the length before the string goes to the variable, and the variable's place comes in front of the string
    DEC BC
    LD A,D
    LD [BC],A
    DEC BC
    LD A,[BC]
    LD [DE],A
    LD A,E
    LD [BC],A
    RET
.endproc

.endif

.endscope
