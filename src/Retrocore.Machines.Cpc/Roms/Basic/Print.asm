; retrocore: style=strict

;; PRINT, WRITE and ZONE.

.scope Print continued

;; Makes the zones of PRINT 13 columns wide.
;; Keeps: BC, DE, HL, IX, IY
.proc ResetZone
    LD A,DEFAULT_ZONE
    JR ZoneStatement::Set
.endproc

;; ZONE: sets how wide the zones are that a comma in PRINT goes by.
;; Keeps: BC
.proc ZoneStatement
    CALL Arguments::GetByteAboveZero
    Set:
    LD [ZoneWidth],A
    RET
.endproc

.if MODEL = 464

;; PRINT: writes values to a stream.
.proc PrintStatement
    CALL Streams::SelectGivenOutput
    PUSH AF
    CALL PrintValues
    POP AF
    JP Streams::SelectOutput
.endproc

.else

;; PRINT: writes values to a stream.
.proc PrintStatement
    CALL Streams::WithOutput
    CALL Statements::TestEnd
    JP C,Streams::NewLine
    Next:
    CP Token::USING
    JP Z,Using
    EX DE,HL
    LD HL,Items
    CALL Helpers::Find
    EX DE,HL
    CALL Helpers::JumpToDe
    CALL Statements::TestEnd
    JR NC,Next
    RET
.endproc

.endif

.if MODEL = 464

;; Writes what follows PRINT.
.proc PrintValues
    CALL Statements::TestEnd
    JP C,Streams::NewLine
    Next:
    CP Token::USING
    JP Z,Using
    EX DE,HL
    LD HL,Items
    CALL Helpers::Find
    EX DE,HL
    CALL Helpers::JumpToDe
    CALL Statements::TestEnd
    JR NC,Next
    RET
.endproc

.endif

;; What PRINT can have besides values and USING.
Items:
.if MODEL = 464
    ; There are only four, so the first bytes of <PrintItem> are a fifth one, for the token $CD.
    .byte 5
.else
    .byte 4
.endif
    .word PrintItem
    .byte ','
    .word NextZone
    .byte Token::SPC
    .word Spaces
    .byte Token::TAB
    .word Tabulate
    .byte ';'
    .word Statements::GetNext

;; Writes a value. A number has a space after it, and a value that doesn't fit into the line starts a new one.
.proc PrintItem
    CALL Expressions::Evaluate
    PUSH AF
    PUSH HL
    CALL Values::IsString
    JR Z,String
    CALL Formatting::ValueForPrint      ; HL = the text of a number
    CALL Strings::FromText              ; makes a string of it
.if MODEL = 464
    LD [HL],' '
    LD HL,[Values::Value]
    INC [HL]
    String:
    LD HL,[Values::Value]
    LD A,[HL]
.else
    LD [HL],' '                         ; over the 0
    LD HL,[Values::Value]
    INC [HL]
    LD A,[HL]
    JR Print
    String:
    LD HL,[Values::Value]
    LD B,[HL]
    LD C,0
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    INC B
    JR Test
    NextCharacter:
    LD A,[HL]
    CP ' '
    INC HL
    JR NC,HasColumn
    DEC A                               ; a control code takes no column, but what follows <SOH> does
    JR NZ,HasLength                     ; other codes end the count
    DEC B
    JR Z,HasLength
    INC HL
    HasColumn:
    INC C
    Test:
    DJNZ NextCharacter
    HasLength:
    LD A,C
    Print:
.endif
    CALL Streams::TestFit
    CALL NC,Streams::NewLine
    CALL Strings::Show
    POP HL
    POP AF
    CALL Z,Streams::NewLine             ; the end of the statement ends the line
    RET
.endproc

;; A comma in PRINT: goes to the next zone.
.proc NextZone
    CALL Statements::GetNext
    LD A,[ZoneWidth]
    LD C,A
    CALL Streams::GetPosition
    DEC A
    Subtract:
    SUB C
    JR NC,Subtract
    CPL
    INC A                               ; A = the spaces up to the next zone
    LD B,A
    ADD A,C
    CALL Streams::TestFit
    JP NC,Streams::NewLine
    LD A,B
    JR WriteSpaces
.endproc

;; SPC in PRINT: writes spaces.
.proc Spaces
    CALL GetArgument
    CALL LimitToWidth
    LD A,E
    JR WriteSpaces
.endproc

;; TAB in PRINT: goes to a column, in the next line if the column is passed.
.proc Tabulate
    CALL GetArgument
    DEC DE
    CALL LimitToWidth
    CALL Streams::GetPosition
    CPL
    INC A
    INC E
    ADD A,E                             ; A = the column less the position
    JR C,WriteSpaces
    CALL Streams::NewLine
    DEC E
    LD A,E
    ; Falls into WriteSpaces.
.endproc

;; Writes spaces.
;; In: A = how many
.proc WriteSpaces
    LD B,A
    INC B
    Next:
    DEC B
    RET Z
    LD A,' '
    CALL Streams::WriteCharacter
    JR Next
.endproc

.if MODEL = 464

;; Reads the number in brackets after SPC or TAB.
;; Out: DE = the number
.proc GetArgument
    CALL Statements::GetNext
    CALL Statements::Expect
    .byte '('
    CALL Arguments::GetInteger
    CALL Statements::Expect
    .byte ')'
    RET
.endproc

.else

;; Reads the number in brackets after SPC or TAB.
;; Out: DE = the number
;; Keeps: BC
.proc GetArgument
    CALL Statements::GetNext
    CALL Statements::ExpectOpen
    CALL Arguments::GetInteger
    JP Statements::ExpectClose
.endproc

.endif

;; Makes a number less than the stream's width; a negative one becomes 0.
;; In: DE = the number
;; Out: E = the number modulo the width, or the number if there is no limit
;; Keeps: BC, HL, IX, IY
.proc LimitToWidth
    LD A,D
    RLA
    JR NC,IsPositive
    LD DE,0
    IsPositive:
    CALL Streams::GetWidth
    RET NC
    PUSH HL
    EX DE,HL
    LD E,A
    LD D,0
.if MODEL = 464
    CALL Math::DivideUnsigned
.else
    CALL Integers::DivideUnsigned
.endif
    POP HL
    RET
.endproc

;; USING: writes values as a format says.
.proc Using
    CALL Statements::GetNext
    CALL Arguments::GetStringValue
    CALL Statements::Expect
    .byte ';'
    PUSH HL
    LD HL,[Values::Value]
.if MODEL = 464
    LD A,[HL]
    OR A
    JR Z,UseFormat::RaiseImproperArgument
.endif
    EX [SP],HL                          ; on the stack: the format
    CALL Expressions::Evaluate
    XOR A                               ; 0: there are values
    LD [Print::IsDone],A
    Again:
    POP DE
    PUSH DE
    EX DE,HL
    LD B,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    CALL UseFormat                      ; writes up to the first field and the value
.if MODEL = 464
    JR NC,UseFormat::RaiseImproperArgument
.else
    JP NC,ReadNumberField::RaiseImproperArgument ; the format has no field
.endif
    NextValue:
    CALL Statements::TestEnd
    JR C,IsDone
.if MODEL = 464
    CP ';'
    JR Z,HasSeparator
    CP ','
    JR NZ,UseFormat::RaiseSyntaxError
    HasSeparator:
    CALL Statements::GetNext
.else
    CALL SkipSeparator
.endif
    JR Z,IsDone
    PUSH DE
    CALL Expressions::Evaluate
    POP DE
.if MODEL = 464
    LD A,B
    OR A
    JR Z,Again
.endif
    CALL UseFormat
    JR NC,Again                         ; no more fields: the format starts again
    JR NextValue
    IsDone:
    PUSH AF
    LD A,$FF                            ; the format's text up to the next field is written too
    LD [Print::IsDone],A
.if MODEL = 464
    LD A,B
    OR A
    CALL NZ,UseFormat
.else
    CALL UseFormat
.endif
    POP AF
    CALL C,Streams::NewLine
    EX [SP],HL                          ; the format's string isn't needed any more
    CALL Strings::Release
    POP HL
    RET
.endproc

;; Writes the format's text up to the next field, and the value in the field.
;; In: DE = the format; B = its length; the value, unless <IsDone> is set
;; Out: carry = set if there was a field; DE, B = the rest
;; Keeps: HL
.proc UseFormat
.if MODEL != 464
    LD A,B
    OR A
    RET Z
.endif
    PUSH HL
    Next:
    LD A,[DE]
    CP '_'                              ; the character after it is written as it is
    JR NZ,Test
.if MODEL = 464
    LD A,B
    CP 2
    JR C,Write
    INC DE
    DEC B
.else
    INC DE
    DJNZ Write
    INC B
    DEC DE
.endif
    JR Write
    Test:
    CALL StringField
    CALL NC,NumberField
    JR C,Return
    Write:
    LD A,[DE]
    CALL Streams::WriteCharacter
    INC DE
.if MODEL = 464
    DEC B
    JR NZ,Next
.else
    DJNZ Next
.endif
    OR A
    Return:
    POP HL
    RET
.if MODEL = 464
    RaiseSyntaxError:
    LD E,Error::SYNTAX
    JP Errors::Raise
    RaiseImproperArgument:
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.endif
.endproc

.if MODEL != 464

;; Skips a comma or a semicolon, or raises an error.
;; Out: zero = set at the end of the statement
;; Keeps: BC, DE, IX, IY
.proc SkipSeparator
    CP ';'
    JP Z,Statements::GetNext
    JP Statements::ExpectComma
.endproc

.endif

;; Writes the value in a field for a string, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
.proc StringField
    LD A,[DE]
.if MODEL = 464
    CP '!'                              ; only the first character
    LD C,1
    JR Z,HasField
    CP '&'
    LD C,0
.else
    LD C,0                              ; the whole string
    CP '&'
    JR Z,HasField
    INC C
    CP '!'                              ; only the first character
.endif
    JR Z,HasField
    XOR $5C                             ; as many as from one `\` to the other
    RET NZ
    PUSH BC
    PUSH DE
.if MODEL = 464
    LD C,2
.endif
    Next:
    INC DE
    DEC B
    JR Z,IsNone
.if MODEL != 464
    INC C
.endif
    LD A,[DE]
    CP $5C
    JR Z,IsClosed
.if MODEL = 464
    INC C
.endif
    CP ' '
    JR Z,Next
    IsNone:
    POP DE
    POP BC
    OR A
    RET
    IsClosed:
    POP AF
    POP AF
    HasField:
    INC DE
    DEC B
    PUSH BC
    PUSH DE
    LD A,[IsDone]
    OR A
    JR NZ,IsWritten
.if MODEL = 464
    CALL Values::ExpectString
    LD A,C                              ; the field's length, 0 for `&`
    OR A
    PUSH AF
    LD B,C
    LD C,0
    LD HL,[Values::Value]
    EX DE,HL
    CALL NZ,Strings::GetPart::GetPart
    CALL Strings::Show
    POP AF
    JR Z,IsWritten
    LD HL,[Values::Value]
    SUB [HL]
.else
    CALL Strings::ShowPart
    LD A,C                              ; the spaces that are missing
.endif
    CALL WriteSpaces
    IsWritten:
    POP DE
    POP BC
    SCF
    RET
.endproc

;; Writes the value in a field for a number, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
.proc NumberField
    CALL ReadNumberField
    RET NC
    LD A,[IsDone]
    OR A
    JR NZ,IsWritten
    PUSH BC
    PUSH DE
    LD A,C
    CALL Formatting::FormatValue
    CALL Streams::ShowText
    POP DE
    POP BC
    IsWritten:
    SCF
    RET
.endproc

;; Reads a field for a number.
;; In: DE = the format; B = its length
;; Out: carry set, C = <Format>, H = the places before the point and L = those after it with the point, and DE and B =
;;   the rest; or clear if there is no field
;; Keeps: IX, IY
.proc ReadNumberField
    PUSH BC
    PUSH DE
    LD C,Format::FIXED
    LD H,0
    LD A,[DE]
    CP '+'
    JR NZ,HasSign
    INC DE
    DEC B
    JR Z,IsNone
    INC H
    LD C,Format::FIXED|Format::SIGN
    HasSign:
    LD A,[DE]
    CP '.'
    JR Z,Point
    CP '#'
    JR Z,HasField
    INC DE
    DEC B
    JR Z,IsNone
    EX DE,HL
    CP [HL]                             ; `**`, `$$` and two currency signs have to be double
    EX DE,HL
    JR NZ,IsNone
    INC H
    INC H
    LD L,Format::CURRENCY
.if MODEL = 464
    CP '$'
.else
    CALL Print::IsCurrency
.endif
    JR Z,IsCurrency
    LD L,Format::ASTERISKS
    CP '*'
    JR Z,IsAsterisk
    IsNone:
    POP DE
    POP BC
    OR A
    RET
    Point:
    INC DE
    DEC B
    JR Z,IsNone
    LD A,[DE]
    CP '#'
    JR NZ,IsNone
    DEC DE
    INC B
    JR HasField
    IsAsterisk:
    INC DE
    DEC B
    JR Z,SetFlags
    LD A,[DE]
.if MODEL = 464
    CP '$'
.else
    CALL Print::IsCurrency
.endif
    JR NZ,SetFlags
    INC H
    LD L,Format::ASTERISKS|Format::CURRENCY
    IsCurrency:
.if MODEL != 464
    LD [Formatting::Currency],A
.endif
    INC DE
    DEC B
    SetFlags:
    LD A,C
    OR L
    LD C,A
    HasField:
    POP AF
    POP AF
    CALL CountPlaces
    LD A,H
    ADD A,L
    CP 21
.if MODEL = 464
    JP NC,UseFormat::RaiseImproperArgument
    RET
.else
    RET C
    RaiseImproperArgument:
    JP Errors::RaiseImproperArgument
.endif
.endproc

;; Counts a field's places, and reads what follows them.
;; In: DE = the format; B = its length; C = <Format>; H = the places so far
;; Out: H, L = the places; C = the format; DE, B = the rest
;; Keeps: IX, IY
.proc CountPlaces
.if MODEL = 464
    LD L,0
    INC B
    DEC B
.else
    XOR A
    LD L,A
    OR B
.endif
    RET Z
    Next:
    LD A,[DE]
    CP '.'
    JR Z,AfterPoint
.if MODEL = 464
    CP ','
    JR Z,IsComma
    CP '#'
    JR NZ,HasPlaces
.else
    CP '#'
    JR Z,HasPlace
    CP ','
    JR NZ,HasPlaces
    SET Format::COMMAS_BIT,C
.endif
    HasPlace:
    INC H
    INC DE
.if MODEL = 464
    DEC B
    JR NZ,Next
    RET
    IsComma:
    LD A,C
    OR Format::COMMAS
    LD C,A
    JR HasPlace
.else
    DJNZ Next
    RET
.endif
    AfterPoint:
    INC L
    INC DE
    DEC B
    RET Z
    LD A,[DE]
    CP '#'
    JR Z,AfterPoint
    HasPlaces:
    EX DE,HL
    PUSH HL
    CP '^'                              ; `^^^^` for an exponent
    JR NZ,SignAfter
    INC HL
    CP [HL]
    JR NZ,SignAfter
    INC HL
    CP [HL]
    JR NZ,SignAfter
    INC HL
    CP [HL]
    JR NZ,SignAfter
    INC HL
    LD A,B
    SUB 4
    JR C,SignAfter
    LD B,A
    EX [SP],HL
.if MODEL = 464
    LD A,C
    OR Format::EXPONENT
    LD C,A
.else
    SET Format::EXPONENT_BIT,C
.endif
    SignAfter:
    POP HL
    EX DE,HL
.if MODEL = 464
    LD A,B
    OR A
    RET Z
    LD A,C
    AND Format::SIGN
.else
    INC B
    DEC B
    RET Z
    BIT Format::SIGN_BIT,C              ; the sign is before the number already
.endif
    RET NZ
    LD A,[DE]
    CP '-'
.if MODEL = 464
    LD A,Format::SIGN_AFTER
    JR Z,HasSign
    LD A,[DE]
    CP '+'
    RET NZ
    LD A,Format::SIGN_AFTER|Format::SIGN
    HasSign:
    OR C
    LD C,A
.else
    JR Z,IsMinus
    CP '+'
    RET NZ
    SET Format::SIGN_BIT,C
    IsMinus:
    SET Format::SIGN_AFTER_BIT,C
.endif
    INC DE
    DEC B
    RET
.endproc

.if MODEL != 464

;; Finds if a character is the sign of a currency.
;; Out: zero = set for `$` and the pound sign
;; Keeps: A, BC, DE, HL, IX, IY
.proc IsCurrency
    CP '$'
    RET Z
    CP POUND
    RET
.endproc

.endif

;; WRITE: writes values to a stream, with commas between them and quotes around the strings.
.proc WriteStatement
.if MODEL = 464
    CALL Streams::SelectGivenOutput
    PUSH AF
    CALL Statements::TestEnd
    JR C,IsDone
.else
    CALL Streams::WithOutput
    CALL Statements::TestEnd
    JP C,Streams::NewLine
.endif
    Next:
    CALL Expressions::Evaluate
    PUSH AF
    PUSH HL
    CALL Values::IsString
    JR Z,String
    CALL Formatting::ValueToText
.if MODEL = 464
    CALL Strings::FromText
    CALL Strings::Show
.else
    CALL Streams::ShowText
.endif
    JR IsWritten
    String:
    LD A,'"'
    CALL Streams::WriteCharacter
    CALL Strings::Show
    LD A,'"'
    CALL Streams::WriteCharacter
    IsWritten:
    POP HL
    POP AF
.if MODEL = 464
    JR Z,IsDone
    CP ';'
    JR Z,HasSeparator
    CP ','
    JP NZ,UseFormat::RaiseSyntaxError
    HasSeparator:
    CALL Statements::GetNext
.else
    JP Z,Streams::NewLine
    CALL SkipSeparator
.endif
    LD A,','
    CALL Streams::WriteCharacter
    JR Next
.if MODEL = 464
    IsDone:
    CALL Streams::NewLine
    POP AF
    JP Streams::SelectOutput
.endif
.endproc

.endscope
