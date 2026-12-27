; retrocore: style=strict

;; INPUT and LINE INPUT, from the keyboard and from the file.

.scope Input continued

;; LINE INPUT: gives a string variable a whole line.
.proc LineInput
    CALL Statements::Expect
    .byte Token::INPUT                  ; the word INPUT
.if MODEL = 464
    CALL Streams::SelectGivenInput
    PUSH AF
.else
    CALL Streams::WithInput
.endif
    CALL ShowPrompt
    CALL Variables::GetOrMake
    CALL Values::ExpectString           ; the variable has to be a string's
    PUSH HL
    PUSH DE
    CALL ReadLine
    CALL Strings::FromText
    POP HL
    CALL Variables::AssignSameType
    POP HL
.if MODEL = 464
    POP AF
    JP Streams::SelectOutput::WithStreamInA
.else
    RET
.endif
.endproc

.if MODEL = 464

;; Reads a line for LINE INPUT.
;; Out: HL = the line, with a 0 at its end
.proc ReadLine
    CALL Streams::TestInput
    JP NC,ReadLineFromFile
    CALL Streams::SelectOutput
    PUSH AF
    CALL ReadTypedLine
    POP AF
    JP Streams::SelectOutput
.endproc

.else

;; Reads a line for LINE INPUT.
;; Out: HL = the line, with a 0 at its end
.proc ReadLine
    CALL Streams::TestInput
    JP NC,ReadLineFromFile
    ReadTyped:
    CALL Console::ReadLineForStatement
    LD A,[Separator]
    CP ';'
    CALL NZ,Streams::NewLine
    RET
.endproc

.endif

;; INPUT: gives values to variables.
.proc InputStatement
.if MODEL = 464
    CALL Streams::SelectGivenInput
    PUSH AF
.else
    CALL Streams::WithInput
.endif
    CALL GetLine
    PUSH DE
    Next:
    CALL Variables::GetOrMake
    EX [SP],HL                          ; HL = the item, and the program's text goes on the stack
.if MODEL = 464
    LD A,0                              ; only a comma ends an item
    CALL AssignItem
.else
    XOR A                               ; only a comma ends an item
    CALL AssignItem
    INC HL
.endif
    EX [SP],HL
    CALL Statements::SkipComma
    JR C,Next
    POP DE
.if MODEL = 464
    POP AF
    JP Streams::SelectOutput::WithStreamInA
.else
    RET
.endif
.endproc

;; Shows INPUT's prompt and reads a line, until its items fit the variables. A file's items are read later, one by one.
;; In: HL = the text
;; Out: HL = the text at the first variable; DE = the line that was typed
.proc GetLine
    CALL Streams::TestInput
    JR NC,ShowPrompt
.if MODEL = 464
    CALL Streams::SelectOutput
    PUSH AF
.endif
    Again:
    PUSH HL
    CALL ShowPrompt
.if MODEL = 464
    LD A,'?'
    CALL NC,Streams::WriteCharacter
    LD A,' '
    CALL NC,Streams::WriteCharacter
    PUSH HL
    CALL ReadTypedLine
.else
    PUSH HL
    CALL ReadLine::ReadTyped
.endif
    EX DE,HL
    POP HL
    CALL Test
.if MODEL = 464
    JR C,Return
.else
    POP BC                              ; the text's start
    RET C
    PUSH BC
.endif
    LD HL,Redo
    CALL Streams::ShowText
    POP HL
    JR Again
.if MODEL = 464
    Return:
    POP AF
    POP AF
    JP Streams::SelectOutput
.endif
.endproc

Redo:
    .byte "?Redo from start", Ascii::LF, 0

.if MODEL = 464

;; Shows the text of an INPUT, if it has one, but not for a file.
;; In: HL = the text
;; Out: HL = the text at the first variable; carry = set if a comma follows it, so that no `? ` comes
.proc ShowPrompt
    LD A,[HL]
    CP ';'
    LD [Separator],A
    CALL Z,Statements::GetNext
    XOR '"'
    RET NZ
    CALL Strings::GetLiteral
    CALL Streams::TestInput
    PUSH AF
    CALL C,Strings::Show
    POP AF
    CALL NC,Strings::Take
    CALL Statements::SkipComma
    RET C
    CALL Statements::Expect
    .byte ';'
    OR A
    RET
.endproc

.else

;; Shows the text of an INPUT, if it has one, and `? ` unless a comma follows it. Neither is shown for a file.
;; In: HL = the text
;; Out: HL = the text at the first variable
.proc ShowPrompt
    LD A,[HL]
    CP ';'
    LD [Separator],A
    CALL Z,Statements::GetNext
    CP '"'
    JR NZ,ShowQuestion
    CALL ShowLiteral
    CALL Statements::SkipComma
    RET C
    CALL Statements::Expect
    .byte ';'
    ShowQuestion:
    CALL Streams::TestInput
    RET NC
    LD A,'?'
    CALL Streams::WriteCharacter
    LD A,' '
    JP Streams::WriteCharacter
.endproc

.endif

.if MODEL = 464

;; Reads a line for INPUT and LINE INPUT, and ends the line on the screen unless a `;` follows INPUT.
;; Out: HL = <Console::InputLine>
.proc ReadTypedLine
    CALL Console::ReadLine
    JP NC,Errors::BreakIn               ; ESC
    LD A,[Separator]
    CP ';'
    CALL NZ,Streams::NewLine
    RET
.endproc

.endif

.if MODEL != 464

;; In: HL = the text, at a `"`
;; Out: HL = the text after the string
.proc ShowLiteral
    CALL Strings::GetLiteral
    CALL Streams::TestInput
    JP NC,Strings::Take                 ; the string is dropped
    JP Strings::Show
.endproc

.endif

;; Reads an item and gives it to a variable.
;; In: HL = the line; DE = where the variable's value goes; <Values::Type> = its type; A = another character that ends
;;   the item
;; Out: HL = the line after the item, and on the 464 after the character that ended it
.proc AssignItem
    PUSH DE
    CALL ReadItem
    JR NC,RaiseTypeMismatch
    EX [SP],HL
    CALL Variables::AssignConverted
    POP HL
.if MODEL = 464
    LD A,[HL]
    INC HL
    OR A
    RET Z
    XOR ','
    RET
    RaiseTypeMismatch:
    LD E,Error::TYPE_MISMATCH
    JP Errors::Raise
.else
    RET
    RaiseTypeMismatch:
    CALL Errors::RaiseInline
    .byte Error::TYPE_MISMATCH
.endif
.endproc

;; Finds if the items of a line fit the variables of an INPUT.
;; In: HL = the text at the first variable; DE = the line
;; Out: carry = set if they fit
;; Keeps: DE, HL
.proc Test
    PUSH DE
    PUSH HL
    PUSH DE
    Next:
    CALL Variables::SkipName
    EX [SP],HL
    XOR A
    CALL ReadItem
    JR NC,Return
    CP 3
    CALL Z,Strings::Take                ; the string is dropped
    EX [SP],HL
    CALL Statements::SkipComma
    EX [SP],HL
.if MODEL = 464
    JR NC,IsLast
    CALL Statements::SkipBlanks
.else
    LD A,[HL]
    JR NC,IsLast
.endif
    XOR ','
    JR NZ,Return
    INC HL
    EX [SP],HL
    JR Next
    IsLast:
.if MODEL = 464
    CALL Statements::SkipBlanks
.endif
    OR A
    JR NZ,Return                        ; the line has more
    SCF
    Return:
    POP HL
    POP HL
    POP DE
    RET
.endproc

;; Reads a number or a string.
;; In: HL = the line, unless the input is from a file; <Values::Type> = the type; A = another character that ends the
;;   item
;; Out: carry = set if it has the right type, and its value in <Values::Value>; A = the type; HL = the line after it
.proc ReadItem
    LD E,A
    CALL Values::IsString
.if MODEL = 464
    LD D,A
    PUSH DE
.else
    PUSH AF
.endif
    JR NZ,IsNumber
    CALL ReadString
    SCF
    JR SkipBlanks
    IsNumber:
    CALL Streams::TestInput
    CALL NC,ReadNumberFromFile
    CALL Reading::ReadNumber
    SkipBlanks:
    PUSH AF
    CALL C,Statements::SkipBlanks
    POP AF
    POP DE
    LD A,D
    RET
.endproc

;; In: HL = the line; E = another character that ends the string
.proc ReadString
    CALL Streams::TestInput
    JR C,FromLine
    CALL ReadStringFromFile
    JP Strings::FromText
    FromLine:
    CALL Statements::SkipBlanks
    CP '"'
    JP Z,Strings::GetLiteral
    LD A,E
    JP Strings::GetItem
.endproc

;; Reads the characters of a number from the file.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
.proc ReadNumberFromFile
    CALL SkipBlanksInFile
.if MODEL = 464
    JR NC,RaiseEndOfFile
    LD DE,IsEndOfNumber
    JR ReadUntil
    RaiseEndOfFile:
    LD E,Error::END_OF_FILE_MET
    JP Errors::Raise
.else
    LD DE,IsEndOfNumber
    JR C,ReadUntil
    RaiseEndOfFile:
    CALL Errors::RaiseInline
    .byte Error::END_OF_FILE_MET
.endif
.endproc

;; Reads a string from the file, with or without `"`.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
.proc ReadStringFromFile
    CALL SkipBlanksInFile
    JR NC,ReadNumberFromFile::RaiseEndOfFile
    CP '"'
    JR Z,IsQuoted
    LD DE,IsEndOfItem
    JR ReadUntil
    IsQuoted:
    CALL ReadCharacter
    LD DE,IsQuote
    JR C,ReadUntil
    LD HL,Console::InputLine
    LD [HL],0
    RET
.endproc

.proc IsQuote
    CP '"'
    RET
.endproc

.proc ReadLineFromFile
    CALL ReadCharacter
    JR NC,ReadNumberFromFile::RaiseEndOfFile
    LD DE,IsReturn
    ; Falls into ReadUntil.
.endproc

;; Reads characters from the file, up to 255 of them, until one that ends them.
;; In: A = the first character; DE = a routine that sets zero for the last one
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
.proc ReadUntil
    LD HL,Console::InputLine
    PUSH HL
    LD B,255
    Next:
    CALL Helpers::JumpToDe
    JR Z,IsEnd
    LD [HL],A
    INC HL
    DEC B
    JR Z,IsFull
    CALL ReadCharacter
    JR C,Next
    IsFull:
    OR $FF
    IsEnd:
    LD [HL],0
    POP HL
    RET NZ
    CP Ascii::CR
    RET Z
    CP '"'                              ; the blanks after it go too, and then a comma or the line's end
    CALL NZ,IsBlank
    RET NZ
    CALL SkipBlanksInFile
    RET NC
    CALL IsEndOfItem
.if MODEL = 464
    CALL NZ,Streams::ReturnToFile
.else
    CALL NZ,Cassette::ReturnCharacter   ; it is the next item's
.endif
    RET
.endproc

;; Out: carry = set and A = the first character that isn't a blank; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
.proc SkipBlanksInFile
    CALL ReadCharacter
    RET NC
    CALL IsBlank
    JR Z,SkipBlanksInFile
    SCF
    RET
.endproc

.if MODEL = 464

;; Reads a character from the file, and takes CR and LF, in either order, as one.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
.proc ReadCharacter
    CALL Streams::ReadCharacter
    RET NC
    PUSH BC
    CP Ascii::CR
    LD B,Ascii::LF
    JR Z,GetSecond
    CP B
    JR NZ,Return
    LD B,Ascii::CR
    GetSecond:
    LD C,A
    CALL Streams::ReadCharacter
    JR NC,HasOne
    CP B
    CALL NZ,Streams::ReturnToFile
    HasOne:
    LD A,C
    Return:
    POP BC
    SCF
    RET
.endproc

.else

;; Reads a character from the file, and takes CR and LF, in either order, as one.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
.proc ReadCharacter
    CALL Streams::ReadFromFile
    RET NC
    PUSH AF
    PUSH BC
    LD BC,Ascii::LF<<8|Ascii::CR
    CP C
    JR Z,GetSecond
    CP B
    JR NZ,Return
    LD B,C
    GetSecond:
    CALL Streams::ReadFromFile
    JR NC,Return
    CP B
    CALL NZ,Cassette::ReturnCharacter
    Return:
    POP BC
    POP AF
    RET
.endproc

.endif

;; Out: zero = set for a blank, a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsEndOfNumber
    CALL IsBlank
    RET Z
    ; Falls into IsEndOfItem.
.endproc

;; Out: zero = set for a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsEndOfItem
    CP ','
    RET Z
    ; Falls into IsReturn.
.endproc

.proc IsReturn
    CP Ascii::CR
    RET
.endproc

;; Out: zero = set for a space, a tab or a line feed
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsBlank
    CP ' '
    RET Z
    CP Ascii::HT
    RET Z
    CP Ascii::LF
    RET
.endproc

.endscope
