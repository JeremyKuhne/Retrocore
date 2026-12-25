; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: strings and commands.

;; STRINGOP: CONCAT, INSERT, COPY, DELETE and POS.
.scope StringOpsCode

.using StringOpsSegments

;; Where <StringOpsCode> starts.
SegmentStart:
    SegmentHeader "STRINGOP", SegmentStart, 0, 0

;; CONCAT: puts a text at another one's end, unless it gets too long.
.proc Concatenate
    ; PROCEDURE Concatenate(Text: ^STRING[255]; AddedPlace: WORD; Length: INTEGER)
    Text = 132        ; ^STRING[255]: the text that gets longer
    AddedPlace = 131  ; WORD: the other text
    AddedRec = 130    ; WORD: its segment
    Length = 129      ; INTEGER: the most characters
    Added = 1         ; STRING[255]: the other text

    ProcedureHeader Exit, 128

    ; Added := the parameter
    LLA   Added
    LLA   AddedRec
    CSP   255

    ; IF (LENGTH(Added) + LENGTH(Text^)) <= Length THEN
    LLA   Added
    LDCI  0
    LDB
    LDL   Text
    LDCI  0
    LDB
    ADI
    LDL   Length
    LEQI
    FJPL  Exit

    ; MOVELEFT(Added, 1, Text, LENGTH(Text^) + 1, LENGTH(Added))
    LLA   Added
    LDCI  1
    LDL   Text
    LDL   Text
    LDCI  0
    LDB
    INCI
    LLA   Added
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Text^) := LENGTH(Added) + LENGTH(Text^)
    LDL   Text
    LDCI  0
    LLA   Added
    LDCI  0
    LDB
    LDL   Text
    LDCI  0
    LDB
    ADI
    STB

    Exit:
    RPU   132
.endproc

    .byte $00                  ; not used

;; INSERT: puts a text into another one, unless it gets too long.
.proc Insert
    ; PROCEDURE Insert(AddedPlace: WORD; Text: ^STRING[255]; Length: INTEGER; Place: INTEGER)
    AddedPlace = 134  ; WORD: the text
    AddedRec = 133    ; WORD: its segment
    Text = 132        ; ^STRING[255]: the text that gets longer
    Length = 131      ; INTEGER: the most characters
    Place = 130       ; INTEGER: where it goes
    Rest = 1          ; INTEGER: the characters after it
    Added = 2         ; STRING[255]: the text

    ProcedureHeader Exit, 129

    ; Added := the parameter
    LLA   Added
    LLA   AddedRec
    CSP   255

    ; IF ((Place > 0) AND (LENGTH(Added) > 0)) AND ((LENGTH(Added) + LENGTH(Text^)) <= Length) THEN
    LDL   Place
    LDCI  0
    LEQI
    BNOT
    LLA   Added
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    LAND
    LLA   Added
    LDCI  0
    LDB
    LDL   Text
    LDCI  0
    LDB
    ADI
    LDL   Length
    LEQI
    LAND
    FJPL  Exit

    ; Rest := (LENGTH(Text^) - Place) + 1
    LDL   Text
    LDCI  0
    LDB
    LDL   Place
    SBI
    INCI
    STL   Rest

    ; IF Rest > 0 THEN
    LDL   Rest
    LDCI  0
    LEQI
    FJP   ThenRest
    UJPL  EndRest

    ThenRest:
    ; MOVERIGHT(Text, Place, Text, Place + LENGTH(Added), Rest)
    LDL   Text
    LDL   Place
    LDL   Text
    LDL   Place
    LLA   Added
    LDCI  0
    LDB
    ADI
    LDL   Rest
    CXG   KERNEL, Kernel::MOVERIGHT

    ; Rest := 0
    LDCI  0
    STL   Rest

    EndRest:
    ; IF Rest = 0 THEN
    LDL   Rest
    LDCI  0
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; MOVELEFT(Added, 1, Text, Place, LENGTH(Added))
    LLA   Added
    LDCI  1
    LDL   Text
    LDL   Place
    LLA   Added
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Text^) := LENGTH(Text^) + LENGTH(Added)
    LDL   Text
    LDCI  0
    LDL   Text
    LDCI  0
    LDB
    LLA   Added
    LDCI  0
    LDB
    ADI
    STB

    Exit:
    RPU   134
.endproc

    .byte $01                  ; not used

;; COPY: takes a part of a text.
.proc Copy
    ; PROCEDURE Copy(FromPlace: WORD; Text: ^STRING[255]; Place: INTEGER; Length: INTEGER)
    FromPlace = 133  ; WORD: the text
    FromRec = 132    ; WORD: its segment
    Text = 131       ; ^STRING[255]: gets the part, or '' if it isn't all there
    Place = 130      ; INTEGER: its start
    Length = 129     ; INTEGER: its length
    From = 1         ; STRING[255]: the text

    ProcedureHeader Exit, 128

    ; From := the parameter
    LLA   From
    LLA   FromRec
    CSP   255

    ; Text^ := ''
    LDL   Text
    LCO   CopyText
    ASTR  1, 255

    ; IF ((Place > 0) AND (Length > 0)) AND (((Place + Length) - 1) <= LENGTH(From)) THEN
    LDL   Place
    LDCI  0
    LEQI
    BNOT
    LDL   Length
    LDCI  0
    LEQI
    BNOT
    LAND
    LDL   Place
    LDL   Length
    ADI
    DECI
    LLA   From
    LDCI  0
    LDB
    LEQI
    LAND
    FJPL  Exit

    ; MOVELEFT(From, Place, Text, 1, Length)
    LLA   From
    LDL   Place
    LDL   Text
    LDCI  1
    LDL   Length
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Text^) := Length
    LDL   Text
    LDCI  0
    LDL   Length
    STB

    Exit:
    RPU   133
.endproc

    .byte $00, $01             ; not used

;; DELETE: takes a part out of a text, if it is all there.
.proc Delete
    ; PROCEDURE Delete(Text: ^STRING[255]; Place: INTEGER; Length: INTEGER)
    Text = 4    ; ^STRING[255]: the text
    Place = 3   ; INTEGER: the part's start
    Length = 2  ; INTEGER: its length
    Rest = 1    ; INTEGER: the characters after it

    ProcedureHeader Exit, 1

    ; IF (Place > 0) AND (Length > 0) THEN
    LDL   Place
    LDCI  0
    LEQI
    BNOT
    LDL   Length
    LDCI  0
    LEQI
    BNOT
    LAND
    FJPL  Exit

    ; Rest := ((LENGTH(Text^) - Place) - Length) + 1
    LDL   Text
    LDCI  0
    LDB
    LDL   Place
    SBI
    LDL   Length
    SBI
    INCI
    STL   Rest

    ; IF Rest = 0 THEN
    LDL   Rest
    LDCI  0
    NFJ   ThenRest
    UJPL  ElseRest

    ThenRest:
    ; LENGTH(Text^) := Place - 1
    LDL   Text
    LDCI  0
    LDL   Place
    DECI
    STB
    UJPL  Exit

    ElseRest:
    ; IF Rest > 0 THEN
    LDL   Rest
    LDCI  0
    LEQI
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; MOVELEFT(Text, Place + Length, Text, Place, Rest)
    LDL   Text
    LDL   Place
    LDL   Length
    ADI
    LDL   Text
    LDL   Place
    LDL   Rest
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Text^) := LENGTH(Text^) - Length
    LDL   Text
    LDCI  0
    LDL   Text
    LDCI  0
    LDB
    LDL   Length
    SBI
    STB

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; POS: looks for a text in another one.
.proc Find
    ; FUNCTION Find(PartPlace: WORD; TextPlace: WORD): INTEGER
    PartPlace = 304  ; WORD: the text to look for
    PartRec = 303    ; WORD: its segment
    TextPlace = 302  ; WORD: the other one
    TextRec = 301    ; WORD: its segment
    Result = 305     ; INTEGER: its place, or 0
    Last = 1         ; INTEGER: the last place where it can be
    Place = 2        ; INTEGER: the place
    First = 3        ; CHAR: its first character
    Found = 4        ; STRING[80]: what is there
    Text = 45        ; STRING[255]: the other text
    Part = 173       ; STRING[255]: the text to look for

    ProcedureHeader Exit, 300

    ; Part := the parameter
    LLA   Part
    LLA   PartRec
    CSP   255

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   255

    ; Result := 0
    LDCI  0
    STL   Result

    ; IF LENGTH(Part) > 0 THEN
    LLA   Part
    LDCI  0
    LDB
    LDCI  0
    LEQI
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; First := Part[1]
    LLA   Part
    LDCI  1
    LDB
    STL   First

    ; Place := 1
    LDCI  1
    STL   Place

    ; Last := (LENGTH(Text) - LENGTH(Part)) + 1
    LLA   Text
    LDCI  0
    LDB
    LLA   Part
    LDCI  0
    LDB
    SBI
    INCI
    STL   Last

    ; LENGTH(Found) := LENGTH(Part)
    LLA   Found
    LDCI  0
    LLA   Part
    LDCI  0
    LDB
    STB

    WhilePlace:
    ; WHILE Place <= Last DO
    LDL   Place
    LDL   Last
    LEQI
    FJPL  Exit

    ; Place := Place + SCAN(Last - Place, 0, First, Text, Place, 0)
    LDL   Place
    LDCI  0
    LDL   Last
    LDL   Place
    SBI
    LDCI  0
    LDL   First
    LLA   Text
    LDL   Place
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    ADI
    STL   Place

    ; IF Place > Last THEN
    LDL   Place
    LDL   Last
    LEQI
    FJP   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; EXIT
    UJPL  Exit

    EndPlace:
    ; MOVELEFT(Text, Place, Found, 1, LENGTH(Part))
    LLA   Text
    LDL   Place
    LLA   Found
    LDCI  1
    LLA   Part
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVELEFT

    ; IF Found = Part THEN
    LLA   Found
    LLA   Part
    EQSTR 0, 0
    FJPL  EndFound

    ; Result := Place
    LDL   Place
    STL   Result

    ; EXIT
    UJPL  Exit

    EndFound:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  WhilePlace

    Exit:
    RPU   304
.endproc

    .byte $01                  ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <StringOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <Copy>.
CopyText:
    String ""

;; The procedure dictionary of <StringOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (Find + 2 - SegmentStart) / 2      ; 6
    .dbyt (Delete + 2 - SegmentStart) / 2    ; 5
    .dbyt (Copy + 2 - SegmentStart) / 2      ; 4
    .dbyt (Insert + 2 - SegmentStart) / 2    ; 3
    .dbyt (Concatenate + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 6

;; Where <StringOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <StringOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "        ", 0, 0

.endscope

;; GOTOXY: moves the cursor. It has a segment of its own because a user may put another in its place.
.scope GotoXyCode

.using GotoXySegments

;; Where <GotoXyCode> starts.
SegmentStart:
    SegmentHeader "GOTOXY  ", SegmentStart, 0, 0

;; Puts the cursor at a column and row.
.proc GoTo
    ; PROCEDURE GoTo(Column: INTEGER; Row: INTEGER)
    Column = 4   ; INTEGER: the column, from 0
    Row = 3      ; INTEGER: the row, from 0
    Letters = 1  ; ARRAY[4] OF CHAR: the command

    ProcedureHeader Exit, 2

    ; Letters[0] := GOTO_XY
    LLA   Letters
    LDCI  0
    LDCI  Character::GOTO_XY
    STB

    ; Letters[1] := Column + 32
    LLA   Letters
    LDCI  1
    LDL   Column
    LDCI  32
    ADI
    STB

    ; Letters[2] := Row + 32
    LLA   Letters
    LDCI  2
    LDL   Row
    LDCI  32
    ADI
    STB

    ; UNITWRITE(2, Letters, 0, 3, 0, 0)
    LDCI  2
    LLA   Letters
    LDCI  0
    LDCI  3
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    Exit:
    RPU   4
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <GotoXyCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <GotoXyCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (GoTo + 2 - SegmentStart) / 2      ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 2

;; Where <GotoXyCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <GotoXyCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "        ", 0, 0

.endscope

;; SMALLCOM: small calls for programs.
.scope SmallCommandCode

.using SmallCommandSegments

;; Where <SmallCommandCode> starts.
SegmentStart:
    SegmentHeader "SMALLCOM", SegmentStart, 0, 0

;; The variables of <TakeCharacter>, which procedures inside it use too.
.scope TakeCharacterFrame

;; CHAR: the character
Result = 1

.endscope

;; Sets the flags of <CommandIo> for what is redirected.
.proc SetFlags
    ; PROCEDURE SetFlags

    ProcedureHeader Exit, 0

    ; IsInputChanged := (((ProgramText <> NIL) OR (SystemText <> NIL)) OR (ProgramInput <> NIL)) OR (SystemInput <> NIL)
    LDO   SmallCommandData::ProgramText
    LDCN
    NEQI
    LDO   SmallCommandData::SystemText
    LDCN
    NEQI
    LOR
    LDO   SmallCommandData::ProgramInput
    LDCN
    NEQI
    LOR
    LDO   SmallCommandData::SystemInput
    LDCN
    NEQI
    LOR
    STE   COMMANDI, CommandIoData::IsInputChanged

    ; IsOutputChanged := (Files[1] <> UsualOutput) OR (OutputFile <> UsualOutput)
    LAE   KERNEL, KernelData::Files
    LDCI  1
    IXA   1
    IND   0
    LDO   SmallCommandData::UsualOutput
    NEQI
    LDE   KERNEL, KernelData::OutputFile
    LDO   SmallCommandData::UsualOutput
    NEQI
    LOR
    STE   COMMANDI, CommandIoData::IsOutputChanged

    ; HasChained := ChainedTexts <> NIL
    LDO   SmallCommandData::ChainedTexts
    LDCN
    NEQI
    STE   COMMANDI, CommandIoData::HasChained

    Exit:
    RPU   0
.endproc

;; Takes the first text out of a chain.
.proc DropText
    ; PROCEDURE DropText(Chain: ^^TextLink)
    Chain = 2  ; ^^TextLink: the chain
    First = 1  ; ^TextLink: the text

    ProcedureHeader Exit, 1

    ; First := Chain^
    LDL   Chain
    IND   0
    STL   First

    ; Chain^ := Chain^^.NEXT
    LDL   Chain
    LDL   Chain
    IND   0
    IND   TextLink::NEXT
    STO

    ; Dispose(First)
    LLA   First
    CXG   PERMHEAP, PermHeap::DISPOSE

    ; SetFlags
    CGP   SmallCommand::SET_FLAGS

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; Takes the first character of a chain as the result of <TakeCharacter>.
.proc TakeFrom
    ; PROCEDURE TakeFrom(Chain: ^^TextLink)
    Chain = 2  ; ^^TextLink: the chain
    First = 1  ; ^TextLink: the first text

    ProcedureHeader Exit, 1

    ; First := Chain^
    LDL   Chain
    IND   0
    STL   First

    ; Result := First^.TEXT[1]
    LDL   First
    INC   TextLink::TEXT
    LDCI  1
    LDB
    STR   1, TakeCharacterFrame::Result

    ; LENGTH(First^.TEXT) := LENGTH(First^.TEXT) - 1
    LDL   First
    INC   TextLink::TEXT
    LDCI  0
    LDL   First
    INC   TextLink::TEXT
    LDCI  0
    LDB
    DECI
    STB

    ; IF LENGTH(First^.TEXT) <> 0 THEN
    LDL   First
    INC   TextLink::TEXT
    LDCI  0
    LDB
    LDCI  0
    EFJ   ThenLength
    UJPL  ElseLength

    ThenLength:
    ; MOVELEFT(First^.TEXT, 2, First^.TEXT, 1, LENGTH(First^.TEXT))
    LDL   First
    INC   TextLink::TEXT
    LDCI  2
    LDL   First
    INC   TextLink::TEXT
    LDCI  1
    LDL   First
    INC   TextLink::TEXT
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVELEFT
    UJPL  Exit

    ElseLength:
    ; DropText(Chain)
    LDL   Chain
    CGP   SmallCommand::DROP_TEXT

    Exit:
    RPU   2
.endproc

;; Takes the next character from the texts.
.proc TakeCharacter
    ; FUNCTION TakeCharacter: CHAR
    .using TakeCharacterFrame

    ProcedureHeader Exit, 0

    ; IF ProgramText <> NIL THEN
    LDO   SmallCommandData::ProgramText
    LDCN
    EFJ   ThenProgramText
    UJPL  ElseProgramText

    ThenProgramText:
    ; TakeFrom(ProgramText)
    LAO   SmallCommandData::ProgramText
    CLP   SmallCommand::TAKE_FROM
    UJPL  EndProgramText

    ElseProgramText:
    ; TakeFrom(SystemText)
    LAO   SmallCommandData::SystemText
    CLP   SmallCommand::TAKE_FROM

    EndProgramText:
    ; SetFlags
    CGP   SmallCommand::SET_FLAGS

    Exit:
    RPU   0
.endproc

;; Reads a character from a redirected input: first from the texts, then from the file.
.proc ReadRedirected
    ; FUNCTION ReadRedirected: CHAR
    Result = 3  ; CHAR: the character
    Letter = 1  ; CHAR: the character
    Buffer = 2  ; ARRAY[2] OF CHAR: the same

    ProcedureHeader Exit, 2

    ; IF (ProgramText <> NIL) OR (((ProgramInput = NIL) OR (ProgramInput = SystemInput)) AND (SystemText <> NIL)) THEN
    LDO   SmallCommandData::ProgramText
    LDCN
    NEQI
    LDO   SmallCommandData::ProgramInput
    LDCN
    EQUI
    LDO   SmallCommandData::ProgramInput
    LDO   SmallCommandData::SystemInput
    EQUI
    LOR
    LDO   SmallCommandData::SystemText
    LDCN
    NEQI
    LAND
    LOR
    FJPL  ElseProgramText

    ; Result := TakeCharacter
    LDCI  0
    CGP   SmallCommand::TAKE_CHARACTER
    STL   Result
    UJPL  Exit

    ElseProgramText:
    ; IF ProgramInput^.IS_BUFFERED THEN
    LDO   SmallCommandData::ProgramInput
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; ReadCharacter(ProgramInput, Letter)
    LDO   SmallCommandData::ProgramInput
    LLA   Letter
    CXG   PASCALIO, PascalIo::READ_CHARACTER

    ; IF ProgramInput^.AT_LINE_END AND (Letter = ' ') THEN
    LDO   SmallCommandData::ProgramInput
    IND   FileInformation::AT_LINE_END
    LDL   Letter
    LDCI  ' '
    EQUI
    LAND
    FJPL  EndAtLineEnd

    ; Letter := RETURN
    LDCI  Character::RETURN
    STL   Letter

    EndAtLineEnd:
    ; IF ProgramInput^.AT_END THEN
    LDO   SmallCommandData::ProgramInput
    IND   FileInformation::AT_END
    FJPL  EndAtEnd

    ; IF ProgramInput = SystemInput THEN
    LDO   SmallCommandData::ProgramInput
    LDO   SmallCommandData::SystemInput
    NFJ   ThenProgramInput
    UJPL  ElseProgramInput

    ThenProgramInput:
    ; IF Redirect('i=') THEN
    LDCI  0
    LCO   IText
    LDCI  Register::REC
    LPR
    CXG   COMMANDI, CommandIo::REDIRECT
    FJPL  EndRedirect

    EndRedirect:
    UJPL  EndAtEnd

    ElseProgramInput:
    ; IF Redirect('pi=') THEN
    LDCI  0
    LCO   PiText
    LDCI  Register::REC
    LPR
    CXG   COMMANDI, CommandIo::REDIRECT
    FJPL  EndAtEnd

    EndAtEnd:
    UJPL  EndIsBuffered

    ElseIsBuffered:
    ; IF ProgramInput^.UNIT = 1 THEN
    LDO   SmallCommandData::ProgramInput
    IND   FileInformation::UNIT
    LDCI  1
    NFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; UNITREAD(2, Buffer, 0, 1, 0, 0)
    LDCI  2
    LLA   Buffer
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD
    UJPL  EndUnit

    ElseUnit:
    ; UNITREAD(ProgramInput^.UNIT, Buffer, 0, 1, 0, 0)
    LDO   SmallCommandData::ProgramInput
    IND   FileInformation::UNIT
    LLA   Buffer
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    EndUnit:
    ; Letter := Buffer[0]
    LLA   Buffer
    LDCI  0
    LDB
    STL   Letter

    EndIsBuffered:
    ; SetFlags
    CGP   SmallCommand::SET_FLAGS

    ; Result := Letter
    LDL   Letter
    STL   Result

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; Writes a character that was typed to the monitor's file.
.proc MonitorCharacter
    ; PROCEDURE MonitorCharacter(Letter: CHAR)
    Letter = 1  ; CHAR: the character

    ProcedureHeader Exit, 0

    ; WriteCharacter(MonitorFile, Letter, 1)
    LDO   SmallCommandData::MonitorFile
    LDL   Letter
    LDCI  1
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <SmallCommandCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <ReadRedirected>.
IText:
    String "i=", $3D

;; A text of <ReadRedirected>.
PiText:
    String "pi="

;; The procedure dictionary of <SmallCommandCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (TakeFrom + 2 - SegmentStart) / 2  ; 7
    .dbyt (TakeCharacter + 2 - SegmentStart) / 2 ; 6
    .dbyt (DropText + 2 - SegmentStart) / 2  ; 5
    .dbyt (SetFlags + 2 - SegmentStart) / 2  ; 4
    .dbyt (ReadRedirected + 2 - SegmentStart) / 2 ; 3
    .dbyt (MonitorCharacter + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 7

;; Where <SmallCommandCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <SmallCommandCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "PERMHEAP", 6, 0
    SegmentReference "PASCALIO", 5, 0
    SegmentReference "EXTRAIO ", 4, 0
    SegmentReference "COMMANDI", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; COMMANDI: redirected input and output, and chained programs.
.scope CommandIoCode

.using CommandIoSegments

;; Where <CommandIoCode> starts.
SegmentStart:
    SegmentHeader "COMMANDI", SegmentStart, 0, 0

;; The variables of <Redirect>, which procedures inside it use too.
.scope RedirectFrame

;; WORD: the options
CommandPlace = 476

;; source: their segment
CommandRec = 475

;; BOOLEAN: whether they were right
Result = 477

;; INTEGER: the place in the options
Place = 1

;; INTEGER: the end of a word
End = 2

;; INTEGER: a character
Index = 3

;; CHAR: the character
Letter = 4

;; INTEGER: the last one
Last = 5

;; BOOLEAN: the option has no value yet
IsEmpty = 6

;; BOOLEAN: the word is the option's name
IsOption = 7

;; INTEGER: the option
Option = 8

;; WORD: not used
Unused = 9

;; STRING[23]: the library before
OldLibrary = 10

;; STRING[7]: the prefix before
OldPrefix = 22

;; ARRAY[8] OF STRING[5]: the options' names
Names = 26

;; ARRAY[8] OF STRING[40]: their values, or a blank
Values = 50

;; STRING[255]: a text or a value
Text = 218

;; WORD: not used
Unused2 = 346

;; STRING[255]: the options
Command = 347

.endscope

;; B(egin of the monitor: opens a file.
.proc OpenMonitor
    ; PROCEDURE OpenMonitor
    Window = 1  ; WORD: its window
    File = 2    ; ^FileInformation: the file
    Name = 3    ; STRING[80]: its name

    ProcedureHeader Exit, 43

    ; IF IsMonitorOpen THEN
    LDO   CommandIoData::IsMonitorOpen
    FJPL  ElseIsMonitorOpen

    ; WriteString(Files.1, 'file already open', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   FileAlreadyOpenText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING
    UJPL  Exit

    ElseIsMonitorOpen:
    ; WriteString(Files.1, 'Write to? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   WriteToText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; ReadString(Files, Name, 80)
    LDE   KERNEL, KernelData::Files
    LLA   Name
    LDCI  80
    CXG   PASCALIO, PascalIo::READ_STRING

    ; ReadLine(Files)
    LDE   KERNEL, KernelData::Files
    CXG   PASCALIO, PascalIo::READ_LINE

    ; IF LENGTH(Name) <> 0 THEN
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    EFJ   GoOn
    UJPL  Exit

    GoOn:
    ; New(File, 301)
    LLA   File
    LDCI  301
    CXG   PERMHEAP, PermHeap::NEW

    ; Window := Above(File, 301 - 1)
    LLA   Window
    LDCI  0
    LLA   File
    LDCI  301
    DECI
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; Prepare(File, Window, 0)
    LDL   File
    LDL   Window
    LDCI  0
    CXG   FILEOPS, FileOps::PREPARE

    ; Open(File, Name, FALSE, NIL)
    LDL   File
    LLA   Name
    LDCN
    LDCI  0
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  ElseIoresult

    ThenIoresult:
    ; WriteString(Files.1, 'can't open file', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CanTOpenFileText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; Dispose(File)
    LLA   File
    CXG   PERMHEAP, PermHeap::DISPOSE
    UJPL  Exit

    ElseIoresult:
    ; MonitorFile := File
    LDL   File
    STE   SMALLCOM, SmallCommandData::MonitorFile

    ; IsMonitorOpen := TRUE
    LDCI  1
    SRO   CommandIoData::IsMonitorOpen

    Exit:
    RPU   43
.endproc

    .byte $00, $00             ; not used

;; E(nd and A(bort of the monitor: closes its file.
.proc CloseMonitor
    ; PROCEDURE CloseMonitor(IsKept: BOOLEAN)
    IsKept = 2  ; BOOLEAN: whether to keep it
    File = 1    ; ^FileInformation: the file

    ProcedureHeader Exit, 1

    ; IF IsMonitorOpen THEN
    LDO   CommandIoData::IsMonitorOpen
    FJPL  Exit

    ; File := MonitorFile
    LDE   SMALLCOM, SmallCommandData::MonitorFile
    STL   File

    ; IF IsKept THEN
    LDL   IsKept
    FJPL  ElseIsKept

    ; Close(MonitorFile, LOCK)
    LDE   SMALLCOM, SmallCommandData::MonitorFile
    LDCI  Closing::LOCK
    CXG   FILEOPS, FileOps::CLOSE
    UJPL  EndIsKept

    ElseIsKept:
    ; Close(MonitorFile, NORMAL)
    LDE   SMALLCOM, SmallCommandData::MonitorFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    EndIsKept:
    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; WriteString(Files.1, 'can't close file', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CanTCloseFileText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndIoresult:
    ; IsMonitorOpen := FALSE
    LDCI  0
    SRO   CommandIoData::IsMonitorOpen

    ; Dispose(File)
    LLA   File
    CXG   PERMHEAP, PermHeap::DISPOSE

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; Prepares the variables: nothing is redirected.
.proc SetUp
    ; PROCEDURE SetUp

    ProcedureHeader Exit, 0

    ; Lock.COUNT := 1
    ; Lock.TASKS := NIL
    LAO   CommandIoData::Lock
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; Places[2][0] := @ProgramInput
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDCI  0
    IXA   1
    LAE   SMALLCOM, SmallCommandData::ProgramInput
    STO

    ; Places[2][1] := @Files[1]
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDCI  1
    IXA   1
    LAE   KERNEL, KernelData::Files
    LDCI  1
    IXA   1
    STO

    ; Places[1][0] := @SystemInput
    LAO   CommandIoData::Places
    LDCI  1
    IXA   2
    LDCI  0
    IXA   1
    LAE   SMALLCOM, SmallCommandData::SystemInput
    STO

    ; Places[1][1] := @OutputFile
    LAO   CommandIoData::Places
    LDCI  1
    IXA   2
    LDCI  1
    IXA   1
    LAE   KERNEL, KernelData::OutputFile
    STO

    ; Places[0][0] := @UsualInput
    LAO   CommandIoData::Places
    LDCI  0
    IXA   2
    LDCI  0
    IXA   1
    LAE   SMALLCOM, SmallCommandData::UsualInput
    STO

    ; Places[0][1] := @UsualOutput
    LAO   CommandIoData::Places
    LDCI  0
    IXA   2
    LDCI  1
    IXA   1
    LAE   SMALLCOM, SmallCommandData::UsualOutput
    STO

    ; ProgramInput := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::ProgramInput

    ; SystemInput := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::SystemInput

    ; UsualInput := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::UsualInput

    ; UsualOutput := OutputFile
    LDE   KERNEL, KernelData::OutputFile
    STE   SMALLCOM, SmallCommandData::UsualOutput

    ; ProgramText := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::ProgramText

    ; SystemText := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::SystemText

    ; MonitorFile := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::MonitorFile

    ; ChainedTexts := NIL
    LDCN
    STE   SMALLCOM, SmallCommandData::ChainedTexts

    ; IsMonitorOpen := FALSE
    LDCI  0
    SRO   CommandIoData::IsMonitorOpen

    ; IsMonitoring := FALSE
    LDCI  0
    SRO   CommandIoData::IsMonitoring

    ; SetFlags
    CXG   SMALLCOM, SmallCommand::SET_FLAGS

    Exit:
    RPU   0
.endproc

;; Adds a text to a chain's end, or drops the whole chain.
.proc AddText
    ; PROCEDURE AddText(Chain: ^^TextLink; Text: ^STRING[255])
    Chain = 5  ; ^^TextLink: the chain
    Text = 4   ; ^STRING[255]: the text, or '' to drop the chain
    New = 1    ; ^TextLink: the new one
    Last = 2   ; ^TextLink: the last one
    Words = 3  ; INTEGER: its words

    ProcedureHeader Exit, 3

    ; WAIT(Lock)
    LAO   CommandIoData::Lock
    WAIT

    ; IF LENGTH(Text^) = 0 THEN
    LDL   Text
    LDCI  0
    LDB
    LDCI  0
    NFJ   WhileChain
    UJPL  ElseLength

    WhileChain:
    ; WHILE Chain^ <> NIL DO
    LDL   Chain
    IND   0
    LDCN
    EFJ   ThenChain
    UJPL  EndChain

    ThenChain:
    ; DropText(Chain)
    LDL   Chain
    CXG   SMALLCOM, SmallCommand::DROP_TEXT
    UJPL  WhileChain

    EndChain:
    UJPL  EndLength

    ElseLength:
    ; Words := (2 + (LENGTH(Text^) DIV 2)) + 1
    LDCI  2
    LDL   Text
    LDCI  0
    LDB
    LDCI  2
    DVI
    ADI
    INCI
    STL   Words

    ; New(New, Words)
    LLA   New
    LDL   Words
    CXG   PERMHEAP, PermHeap::NEW

    ; New^.WORDS := Words
    LDL   New
    INC   TextLink::WORDS
    LDL   Words
    STO

    ; New^.NEXT := NIL
    LDL   New
    LDCN
    STO

    ; MOVELEFT(Text, 0, New^.TEXT, 0, LENGTH(Text^) + 1)
    LDL   Text
    LDCI  0
    LDL   New
    INC   TextLink::TEXT
    LDCI  0
    LDL   Text
    LDCI  0
    LDB
    INCI
    CXG   KERNEL, Kernel::MOVELEFT

    ; Last := Chain^
    LDL   Chain
    IND   0
    STL   Last

    ; IF Last = NIL THEN
    LDL   Last
    LDCN
    NFJ   ThenLast
    UJPL  ElseLast

    ThenLast:
    ; Chain^ := New
    LDL   Chain
    LDL   New
    STO
    UJPL  EndLength

    ElseLast:
    ; WHILE Last^.NEXT <> NIL DO
    LDL   Last
    IND   TextLink::NEXT
    LDCN
    EFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; Last := Last^.NEXT
    LDL   Last
    IND   TextLink::NEXT
    STL   Last
    UJPL  ElseLast

    EndNext:
    ; Last^.NEXT := New
    LDL   Last
    LDL   New
    STO

    EndLength:
    ; SetFlags
    CXG   SMALLCOM, SmallCommand::SET_FLAGS

    ; SIGNAL(Lock)
    LAO   CommandIoData::Lock
    SIGNAL

    Exit:
    RPU   5
.endproc

;; Takes the next command to execute.
.proc NextChained
    ; PROCEDURE NextChained(Text: ^STRING[255])
    Text = 1  ; ^STRING[255]: gets it

    ProcedureHeader Exit, 0

    ; MOVELEFT(ChainedTexts^.TEXT, 0, Text, 0, LENGTH(ChainedTexts^.TEXT) + 1)
    LDE   SMALLCOM, SmallCommandData::ChainedTexts
    INC   TextLink::TEXT
    LDCI  0
    LDL   Text
    LDCI  0
    LDE   SMALLCOM, SmallCommandData::ChainedTexts
    INC   TextLink::TEXT
    LDCI  0
    LDB
    INCI
    CXG   KERNEL, Kernel::MOVELEFT

    ; DropText(ChainedTexts)
    LAE   SMALLCOM, SmallCommandData::ChainedTexts
    CXG   SMALLCOM, SmallCommand::DROP_TEXT

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; CHAIN: adds a command to execute when the program ends, or forgets them all.
.proc Chain
    ; PROCEDURE Chain(TextPlace: WORD)
    TextPlace = 130  ; WORD: the command, or ''
    TextRec = 129    ; WORD: its segment
    Text = 1         ; STRING[255]: the command

    ProcedureHeader Exit, 128

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   255

    ; AddText(ChainedTexts, Text)
    LAE   SMALLCOM, SmallCommandData::ChainedTexts
    LLA   Text
    CGP   CommandIo::ADD_TEXT

    Exit:
    RPU   130
.endproc

    .byte $00                  ; not used

;; Ends a redirection to a file: the file of the level before takes its place.
.proc ResetFile
    ; PROCEDURE ResetFile(Level: Redirection; IsOutput: BOOLEAN)
    Level = 3     ; Redirection: which one
    IsOutput = 2  ; BOOLEAN: whether it is the output
    Place = 1     ; ^^FileInformation: the variable

    ProcedureHeader Exit, 1

    ; Place := Places[Level][IsOutput]
    LAO   CommandIoData::Places
    LDL   Level
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    STL   Place

    ; IF Place^ <> Places[Level - 1][IsOutput]^ THEN
    LDL   Place
    IND   0
    LAO   CommandIoData::Places
    LDL   Level
    DECI
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    IND   0
    EFJ   GoOn
    UJPL  Exit

    GoOn:
    ; IF IsOutput = TRUE THEN
    LDL   IsOutput
    LDCI  1
    NFJ   ThenIsOutput
    UJPL  EndIsOutput

    ThenIsOutput:
    ; Close(Place^, LOCK)
    LDL   Place
    IND   0
    LDCI  Closing::LOCK
    CXG   FILEOPS, FileOps::CLOSE

    EndIsOutput:
    ; IF (Level = SYSTEM) AND (Place^ = Places[2][IsOutput]^) THEN
    LDL   Level
    LDCI  Redirection::SYSTEM
    EQUI
    LDL   Place
    IND   0
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    IND   0
    EQUI
    LAND
    FJPL  EndLevel

    ; Places[2][IsOutput]^ := Places[0][IsOutput]^
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    LAO   CommandIoData::Places
    LDCI  0
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    MOV   0, 1

    EndLevel:
    ; Dispose(Place)
    LDL   Place
    CXG   PERMHEAP, PermHeap::DISPOSE

    ; Place^ := Places[Level - 1][IsOutput]^
    LDL   Place
    LAO   CommandIoData::Places
    LDL   Level
    DECI
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    IND   0
    STO

    Exit:
    RPU   3
.endproc

    .byte $02                  ; not used

;; Redirects an input or output to a file, or ends that.
.proc SetFile
    ; FUNCTION SetFile(NamePlace: WORD; Level: Redirection; IsOutput: BOOLEAN): BOOLEAN
    NamePlace = 92  ; WORD: the file's name, or ''
    NameRec = 91    ; WORD: its segment
    Level = 90      ; Redirection: which one
    IsOutput = 89   ; BOOLEAN: whether it is the output
    Result = 93     ; BOOLEAN: whether the file could be opened
    Unused = 1      ; WORD: not used
    Window = 2      ; WORD: its window
    File = 3        ; ^FileInformation: the file
    Place = 4       ; ^^FileInformation: the variable
    Temp = 5        ; STRING[85]: a text in work
    Name = 48       ; STRING[80]: the file's name

    ProcedureHeader Exit, 88

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   80

    ; WAIT(Lock)
    LAO   CommandIoData::Lock
    WAIT

    ; Result := TRUE
    LDCI  1
    STL   Result

    ; Place := Places[Level][IsOutput]
    LAO   CommandIoData::Places
    LDL   Level
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    STL   Place

    ; IF LENGTH(Name) > 0 THEN
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    LEQI
    FJP   ThenLength
    UJPL  ElseLength

    ThenLength:
    ; New(File, 301)
    LLA   File
    LDCI  301
    CXG   PERMHEAP, PermHeap::NEW

    ; Window := Above(File, 301 - 1)
    LLA   Window
    LDCI  0
    LLA   File
    LDCI  301
    DECI
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; Prepare(File, Window, 0)
    LDL   File
    LDL   Window
    LDCI  0
    CXG   FILEOPS, FileOps::PREPARE

    ; Open(File, Name, IsOutput = FALSE, NIL)
    LDL   File
    LLA   Name
    LDCN
    LDL   IsOutput
    LDCI  0
    EQUI
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; Temp := ''
    ; Concatenate(Temp, Name, 80)
    ; Concatenate(Temp, '.text', 85)
    ; Open(File, Temp, IsOutput = FALSE, NIL)
    LDL   File
    LDCI  0
    STL   Temp
    LLA   Temp
    LLA   Name
    LDCN
    LDCI  80
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   TextText
    LDCI  Register::REC
    LPR
    LDCI  85
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDCN
    LDL   IsOutput
    LDCI  0
    EQUI
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    EndIoresult:
    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   ThenIoresult2
    UJPL  ElseIoresult

    ThenIoresult2:
    ; ResetFile(Level, IsOutput)
    LDL   Level
    LDL   IsOutput
    CLP   CommandIo::RESET_FILE

    ; IF Level = SYSTEM THEN
    LDL   Level
    LDCI  Redirection::SYSTEM
    NFJ   ThenLevel
    UJPL  EndLevel

    ThenLevel:
    ; IF Place^ = Places[2][IsOutput]^ THEN
    LDL   Place
    IND   0
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    IND   0
    NFJ   ThenLevel2
    UJPL  EndLevel

    ThenLevel2:
    ; Places[2][IsOutput]^ := File
    LAO   CommandIoData::Places
    LDCI  2
    IXA   2
    LDL   IsOutput
    IXA   1
    IND   0
    LDL   File
    STO

    EndLevel:
    ; Place^ := File
    LDL   Place
    LDL   File
    STO
    UJPL  EndIoresult2

    ElseIoresult:
    ; Dispose(File)
    LLA   File
    CXG   PERMHEAP, PermHeap::DISPOSE

    ; Result := FALSE
    LDCI  0
    STL   Result

    EndIoresult2:
    UJPL  EndLength

    ElseLength:
    ; ResetFile(Level, IsOutput)
    LDL   Level
    LDL   IsOutput
    CLP   CommandIo::RESET_FILE

    EndLength:
    ; SIGNAL(Lock)
    LAO   CommandIoData::Lock
    SIGNAL

    ; SetFlags
    CXG   SMALLCOM, SmallCommand::SET_FLAGS

    Exit:
    RPU   92
.endproc

    .byte $02                  ; not used

;; Ends <Redirect> after an error.
.proc Fail
    ; PROCEDURE Fail

    ProcedureHeader Exit, 0

    ; PrefixVolume := OldPrefix
    LAE   KERNEL, KernelData::PrefixVolume
    LDA   1, RedirectFrame::OldPrefix
    ASTR  0, 7

    ; UserLibrary := OldLibrary
    LAE   KERNEL, KernelData::UserLibrary
    LDA   1, RedirectFrame::OldLibrary
    ASTR  0, 23

    ; Exit(CommandIo::Redirect)
    LDCI  COMMANDI
    LDCI  CommandIo::REDIRECT
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    Exit:
    RPU   0
.endproc

;; A character of the options.
.proc CharacterAt
    ; FUNCTION CharacterAt(Index: INTEGER): CHAR
    Index = 1   ; INTEGER: its place
    Result = 2  ; CHAR: the character, or NUL after the end

    ProcedureHeader Exit, 0

    ; IF (Index >= 1) AND (Index <= LENGTH(Command)) THEN
    LDL   Index
    LDCI  1
    GEQI
    LDL   Index
    LDA   1, RedirectFrame::Command
    LDCI  0
    LDB
    LEQI
    LAND
    FJPL  ElseIndex

    ; Result := Command[Index]
    LDA   1, RedirectFrame::Command
    LDL   Index
    LDB
    STL   Result
    UJPL  Exit

    ElseIndex:
    ; Result := NUL
    LDCI  Character::NUL
    STL   Result

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Whether the options go on.
.proc HasMore
    ; FUNCTION HasMore: BOOLEAN
    Result = 1  ; BOOLEAN: whether they do

    ProcedureHeader Exit, 0

    ; Result := Place <= LENGTH(Command)
    LOD   1, RedirectFrame::Place
    LDA   1, RedirectFrame::Command
    LDCI  0
    LDB
    LEQI
    STL   Result

    Exit:
    RPU   0
.endproc

;; The next character of the options.
.proc CharacterNow
    ; FUNCTION CharacterNow: CHAR
    Result = 1  ; CHAR: the character

    ProcedureHeader Exit, 0

    ; Result := CharacterAt(Place)
    LDCI  0
    LOD   1, RedirectFrame::Place
    CIP   1, CommandIo::CHARACTER_AT
    STL   Result

    Exit:
    RPU   0
.endproc

;; Takes a text in quotation marks. Two of them stand for one.
.proc TakeText
    ; PROCEDURE TakeText
    Letter = 1  ; CHAR: the last character
    Count = 2   ; INTEGER: the place in the text

    ProcedureHeader Exit, 2

    ; Count := 1
    LDCI  1
    STL   Count

    ; Letter := '?'
    LDCI  '?'
    STL   Letter

    ; Place := Place + 1
    LOD   1, RedirectFrame::Place
    INCI
    STR   1, RedirectFrame::Place

    RepeatLetter:
    ; IF (Letter = '"') AND (CharacterNow = '"') THEN
    LDL   Letter
    LDCI  '"'
    EQUI
    LDCI  0
    CIP   1, CommandIo::CHARACTER_NOW
    LDCI  '"'
    EQUI
    LAND
    FJPL  EndLetter

    ; Place := Place + 1
    LOD   1, RedirectFrame::Place
    INCI
    STR   1, RedirectFrame::Place

    EndLetter:
    ; IF NOT HasMore THEN
    LDCI  0
    CIP   1, CommandIo::HAS_MORE
    FJP   ThenHasMore
    UJPL  EndHasMore

    ThenHasMore:
    ; Fail
    CIP   1, CommandIo::FAIL

    EndHasMore:
    ; Letter := CharacterNow
    LDCI  0
    CIP   1, CommandIo::CHARACTER_NOW
    STL   Letter

    ; IF CharacterNow = ',' THEN
    LDCI  0
    CIP   1, CommandIo::CHARACTER_NOW
    LDCI  ','
    NFJ   ThenCharacterNow
    UJPL  ElseCharacterNow

    ThenCharacterNow:
    ; Text[Count] := RETURN
    LDA   1, RedirectFrame::Text
    LDL   Count
    LDCI  Character::RETURN
    STB
    UJPL  EndCharacterNow

    ElseCharacterNow:
    ; Text[Count] := CharacterNow
    LDA   1, RedirectFrame::Text
    LDL   Count
    LDCI  0
    CIP   1, CommandIo::CHARACTER_NOW
    STB

    EndCharacterNow:
    ; Count := Count + 1
    LDL   Count
    INCI
    STL   Count

    ; Place := Place + 1
    LOD   1, RedirectFrame::Place
    INCI
    STR   1, RedirectFrame::Place

    ; UNTIL (Letter = '"') AND (CharacterNow <> '"')
    LDL   Letter
    LDCI  '"'
    EQUI
    LDCI  0
    CIP   1, CommandIo::CHARACTER_NOW
    LDCI  '"'
    NEQI
    LAND
    FJPL  RepeatLetter

    ; LENGTH(Text) := Count - 2
    LDA   1, RedirectFrame::Text
    LDCI  0
    LDL   Count
    LDCI  2
    SBI
    STB

    ; End := Place
    LOD   1, RedirectFrame::Place
    STR   1, RedirectFrame::End

    ; IF Option = 3 THEN
    LOD   1, RedirectFrame::Option
    LDCI  3
    NFJ   ThenOption
    UJPL  ElseOption

    ThenOption:
    ; AddText(SystemText, Text)
    LAE   SMALLCOM, SmallCommandData::SystemText
    LDA   1, RedirectFrame::Text
    CGP   CommandIo::ADD_TEXT
    UJPL  Exit

    ElseOption:
    ; AddText(ProgramText, Text)
    LAE   SMALLCOM, SmallCommandData::ProgramText
    LDA   1, RedirectFrame::Text
    CGP   CommandIo::ADD_TEXT

    Exit:
    RPU   2
.endproc

    .byte $00, $03             ; not used

;; Redirects an input or output, if there was an option for it.
.proc ApplyFile
    ; PROCEDURE ApplyFile(Number: INTEGER; Level: Redirection; IsOutput: BOOLEAN)
    Number = 3    ; INTEGER: the option
    Level = 2     ; Redirection: which redirection
    IsOutput = 1  ; BOOLEAN: whether it is the output

    ProcedureHeader Exit, 0

    ; IF Values[Number] <> ' ' THEN
    LDA   1, RedirectFrame::Values
    LDL   Number
    IXA   21
    LCO   ApplyFileText
    EQSTR 1, 0
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; IF NOT SetFile(Values[Number], Level, IsOutput) THEN
    LDCI  0
    LDA   1, RedirectFrame::Values
    LDL   Number
    IXA   21
    LDCN
    LDL   Level
    LDL   IsOutput
    CGP   CommandIo::SET_FILE
    FJP   GoOn2
    UJPL  Exit

    GoOn2:
    ; Fail
    CIP   1, CommandIo::FAIL

    Exit:
    RPU   3
.endproc

;; Sets the prefix or the library, if there was an option for it.
.proc ApplyName
    ; PROCEDURE ApplyName(Number: INTEGER; Variable: ^STRING[255]; UsualPlace: WORD; Length: INTEGER)
    Number = 46      ; INTEGER: the option
    Variable = 45    ; ^STRING[255]: the variable
    UsualPlace = 44  ; WORD: its usual value
    UsualRec = 43    ; WORD: that one's segment
    Length = 42      ; INTEGER: the most characters
    Usual = 1        ; STRING[80]: the usual value

    ProcedureHeader Exit, 41

    ; Usual := the parameter
    LLA   Usual
    LLA   UsualRec
    CSP   80

    ; Text := Values[Number]
    LDA   1, RedirectFrame::Text
    LDA   1, RedirectFrame::Values
    LDL   Number
    IXA   21
    ASTR  0, 255

    ; IF Text <> ' ' THEN
    LDA   1, RedirectFrame::Text
    LCO   ApplyNameText
    EQSTR 1, 0
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; IF Text = '' THEN
    LDA   1, RedirectFrame::Text
    LCO   ApplyNameText2
    EQSTR 1, 0
    FJPL  ElseText

    ; Variable^ := Usual
    LDL   Variable
    LLA   Usual
    ASTR  0, 80
    UJPL  Exit

    ElseText:
    ; IF LENGTH(Text) > Length THEN
    LDA   1, RedirectFrame::Text
    LDCI  0
    LDB
    LDL   Length
    LEQI
    FJP   ThenLength
    UJPL  ElseLength

    ThenLength:
    ; Fail
    CIP   1, CommandIo::FAIL
    UJPL  Exit

    ElseLength:
    ; Variable^ := Text
    LDL   Variable
    LDA   1, RedirectFrame::Text
    ASTR  0, 80

    Exit:
    RPU   46
.endproc

    .byte $00, $05             ; not used

;; REDIRECT: changes the input and output, the prefix and the library, by options such as PI=DATA. PI and PO are a
;; program's input and output, I and O the system's, P the prefix and L the library. After PI= and I= can be a text in
;; quotation marks, with commas for carriage returns.
.proc Redirect
    ; FUNCTION Redirect(CommandPlace: WORD): BOOLEAN
    .using RedirectFrame

    ProcedureHeader Exit, 474

    ; Command := the parameter
    LLA   Command
    LLA   CommandRec
    CSP   255

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; OldPrefix := PrefixVolume
    LLA   OldPrefix
    LAE   KERNEL, KernelData::PrefixVolume
    ASTR  0, 7

    ; OldLibrary := UserLibrary
    LLA   OldLibrary
    LAE   KERNEL, KernelData::UserLibrary
    ASTR  0, 23

    ; FOR Option := 0 TO 7 DO
    LDCI  0
    LDCI  7
    STL   Unused2
    STL   Option

    WhileOption:
    LDL   Option
    LDL   Unused2
    LEQI
    FJPL  EndOption

    ; Values[Option] := ' '
    LLA   Values
    LDL   Option
    IXA   21
    LCO   RedirectText
    ASTR  1, 40

    ; The next one.
    LDL   Option
    INCI
    STL   Option
    UJPL  WhileOption

    EndOption:
    ; Names[1] := 'PI'
    LLA   Names
    LDCI  1
    IXA   3
    LCO   PiText
    ASTR  1, 4

    ; Names[2] := 'PO'
    LLA   Names
    LDCI  2
    IXA   3
    LCO   PoText
    ASTR  1, 4

    ; Names[3] := 'I'
    LLA   Names
    LDCI  3
    IXA   3
    LCO   IText
    ASTR  1, 4

    ; Names[4] := 'O'
    LLA   Names
    LDCI  4
    IXA   3
    LCO   OText
    ASTR  1, 4

    ; Names[5] := 'P'
    LLA   Names
    LDCI  5
    IXA   3
    LCO   PText
    ASTR  1, 4

    ; Names[6] := 'L'
    LLA   Names
    LDCI  6
    IXA   3
    LCO   LText
    ASTR  1, 4

    ; IsEmpty := FALSE
    LDCI  0
    STL   IsEmpty

    ; Option := 0
    LDCI  0
    STL   Option

    ; Place := 1
    LDCI  1
    STL   Place

    WhileHasMore:
    ; WHILE HasMore DO
    LDCI  0
    CLP   CommandIo::HAS_MORE
    FJPL  EndHasMore

    WhileCharacterNow:
    ; WHILE CharacterNow = ' ' DO
    LDCI  0
    CLP   CommandIo::CHARACTER_NOW
    LDCI  ' '
    NFJ   ThenCharacterNow
    UJPL  EndCharacterNow

    ThenCharacterNow:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  WhileCharacterNow

    EndCharacterNow:
    ; End := Place
    LDL   Place
    STL   End

    WhileCharacterAt:
    ; WHILE NOT (CharacterAt(End) IN [0, ' ', '"', '=']) DO
    LDCI  0
    LDL   End
    CLP   CommandIo::CHARACTER_AT
    LDCI  0
    DUP1
    SRS
    LDC   RedirectSet, 4
    LDCI  4
    UNI
    INN
    FJP   ThenCharacterAt
    UJPL  EndCharacterAt

    ThenCharacterAt:
    ; End := End + 1
    LDL   End
    INCI
    STL   End
    UJPL  WhileCharacterAt

    EndCharacterAt:
    ; IF CharacterAt(End) = '=' THEN
    LDCI  0
    LDL   End
    CLP   CommandIo::CHARACTER_AT
    LDCI  '='
    NFJ   ThenCharacterAt2
    UJPL  ElseCharacterAt

    ThenCharacterAt2:
    ; IF IsEmpty THEN
    LDL   IsEmpty
    FJPL  EndIsEmpty

    ; Values[Option] := ''
    LLA   Values
    LDL   Option
    IXA   21
    LCO   RedirectText2
    ASTR  1, 40

    EndIsEmpty:
    ; Option := 0
    LDCI  0
    STL   Option

    RepeatIsOption:
    ; Option := Option + 1
    LDL   Option
    INCI
    STL   Option

    ; IF Option = 7 THEN
    LDL   Option
    LDCI  7
    NFJ   ThenOption
    UJPL  EndOption2

    ThenOption:
    ; Fail
    CLP   CommandIo::FAIL

    EndOption2:
    ; IsOption := FALSE
    LDCI  0
    STL   IsOption

    ; IF (End - Place) = LENGTH(Names[Option]) THEN
    LDL   End
    LDL   Place
    SBI
    LLA   Names
    LDL   Option
    IXA   3
    LDCI  0
    LDB
    NFJ   ThenEnd
    UJPL  EndEnd

    ThenEnd:
    ; IsOption := TRUE
    LDCI  1
    STL   IsOption

    ; FOR Index := Place TO End - 1 DO
    LDL   Place
    LDL   End
    DECI
    STL   Unused2
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Unused2
    LEQI
    FJPL  EndEnd

    ; Letter := CharacterAt(Index)
    LDCI  0
    LDL   Index
    CLP   CommandIo::CHARACTER_AT
    STL   Letter

    ; IF Letter IN ['a'..'z'] THEN
    LDL   Letter
    LDC   RedirectSet2, 8
    LDCI  8
    INN
    FJPL  EndLetter

    ; Letter := (Letter - 'a') + 65
    LDL   Letter
    LDCI  'a'
    SBI
    LDCI  65
    ADI
    STL   Letter

    EndLetter:
    ; IF Letter <> Names[Option][(Index - Place) + 1] THEN
    LDL   Letter
    LLA   Names
    LDL   Option
    IXA   3
    LDL   Index
    LDL   Place
    SBI
    INCI
    LDB
    EFJ   ThenLetter
    UJPL  EndLetter2

    ThenLetter:
    ; IsOption := FALSE
    LDCI  0
    STL   IsOption

    EndLetter2:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndEnd:
    ; UNTIL IsOption
    LDL   IsOption
    FJPL  RepeatIsOption

    ; End := End + 1
    LDL   End
    INCI
    STL   End

    ; IsEmpty := TRUE
    LDCI  1
    STL   IsEmpty
    UJPL  EndCharacterAt2

    ElseCharacterAt:
    ; IF HasMore THEN
    LDCI  0
    CLP   CommandIo::HAS_MORE
    FJPL  EndCharacterAt2

    ; IsEmpty := FALSE
    LDCI  0
    STL   IsEmpty

    ; IF Option = 0 THEN
    LDL   Option
    LDCI  0
    NFJ   ThenOption2
    UJPL  EndOption3

    ThenOption2:
    ; Fail
    CLP   CommandIo::FAIL

    EndOption3:
    ; IF CharacterNow = '"' THEN
    LDCI  0
    CLP   CommandIo::CHARACTER_NOW
    LDCI  '"'
    NFJ   ThenCharacterNow2
    UJPL  ElseCharacterNow

    ThenCharacterNow2:
    ; IF Option IN [1, 3] THEN
    LDL   Option
    LDCI  10
    LDCI  1
    INN
    FJPL  ElseOption

    ; TakeText
    CLP   CommandIo::TAKE_TEXT
    UJPL  EndOption4

    ElseOption:
    ; Fail
    CLP   CommandIo::FAIL

    EndOption4:
    UJPL  EndCharacterAt2

    ElseCharacterNow:
    ; LENGTH(Values[Option]) := End - Place
    LLA   Values
    LDL   Option
    IXA   21
    LDCI  0
    LDL   End
    LDL   Place
    SBI
    STB

    ; FOR Index := 1 TO LENGTH(Values[Option]) DO
    LDCI  1
    LLA   Values
    LDL   Option
    IXA   21
    LDCI  0
    LDB
    STL   Unused2
    STL   Index

    WhileIndex2:
    LDL   Index
    LDL   Unused2
    LEQI
    FJPL  EndCharacterAt2

    ; Letter := Command[(Place - 1) + Index]
    LLA   Command
    LDL   Place
    DECI
    LDL   Index
    ADI
    LDB
    STL   Letter

    ; IF Letter IN ['a'..'z'] THEN
    LDL   Letter
    LDC   RedirectSet3, 8
    LDCI  8
    INN
    FJPL  EndLetter3

    ; Letter := (Letter - 'a') + 65
    LDL   Letter
    LDCI  'a'
    SBI
    LDCI  65
    ADI
    STL   Letter

    EndLetter3:
    ; Values[Option][Index] := Letter
    LLA   Values
    LDL   Option
    IXA   21
    LDL   Index
    LDL   Letter
    STB

    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex2

    EndCharacterAt2:
    ; Place := End
    LDL   End
    STL   Place
    UJPL  WhileHasMore

    EndHasMore:
    ; IF IsEmpty THEN
    LDL   IsEmpty
    FJPL  EndIsEmpty2

    ; Values[Option] := ''
    LLA   Values
    LDL   Option
    IXA   21
    LCO   RedirectText3
    ASTR  1, 40

    EndIsEmpty2:
    ; ApplyName(5, PrefixVolume, SystemVolume, 7)
    LDCI  5
    LAE   KERNEL, KernelData::PrefixVolume
    LAE   KERNEL, KernelData::SystemVolume
    LDCN
    LDCI  7
    CLP   CommandIo::APPLY_NAME

    ; ApplyFile(1, PROGRAM, FALSE)
    LDCI  1
    LDCI  Redirection::PROGRAM
    LDCI  0
    CLP   CommandIo::APPLY_FILE

    ; ApplyFile(2, PROGRAM, TRUE)
    LDCI  2
    LDCI  Redirection::PROGRAM
    LDCI  1
    CLP   CommandIo::APPLY_FILE

    ; ApplyFile(3, SYSTEM, FALSE)
    LDCI  3
    LDCI  Redirection::SYSTEM
    LDCI  0
    CLP   CommandIo::APPLY_FILE

    ; ApplyFile(4, SYSTEM, TRUE)
    LDCI  4
    LDCI  Redirection::SYSTEM
    LDCI  1
    CLP   CommandIo::APPLY_FILE

    ; ApplyName(6, UserLibrary, '*USERLIB.TEXT', 23)
    LDCI  6
    LAE   KERNEL, KernelData::UserLibrary
    LCO   UserlibTextText
    LDCI  Register::REC
    LPR
    LDCI  23
    CLP   CommandIo::APPLY_NAME

    ; Result := TRUE
    LDCI  1
    STL   Result

    Exit:
    RPU   476
.endproc

    .byte $00                  ; not used

;; Ends all redirections.
.proc EndRedirections
    ; PROCEDURE EndRedirections(IsChainEnded: BOOLEAN)
    IsChainEnded = 1  ; BOOLEAN: whether to forget the commands to execute as well

    ProcedureHeader Exit, 0

    ; IF Redirect('i=o=pi=po=i=""pi=""') THEN
    LDCI  0
    LCO   IOPiPoText
    LDCI  Register::REC
    LPR
    CGP   CommandIo::REDIRECT
    FJPL  EndRedirect

    EndRedirect:
    ; IF IsChainEnded THEN
    LDL   IsChainEnded
    FJPL  Exit

    ; Chain('')
    LCO   EndRedirectionsText
    LDCI  Register::REC
    LPR
    CGP   CommandIo::CHAIN

    Exit:
    RPU   1
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <CommandIoCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <OpenMonitor>.
FileAlreadyOpenText:
    String "file already open"

;; A text of <OpenMonitor>.
WriteToText:
    String "Write to? ", $20

;; A text of <OpenMonitor>.
CanTOpenFileText:
    String "can't open file"

;; A text of <CloseMonitor>.
CanTCloseFileText:
    String "can't close file", $65

;; A text of <SetFile>.
TextText:
    String ".text"

;; A text of <ApplyFile>.
ApplyFileText:
    String " "

;; A text of <ApplyName>.
ApplyNameText:
    String " "

;; A text of <ApplyName>.
ApplyNameText2:
    String ""

;; A text of <Redirect>.
RedirectText:
    String " "

;; A text of <Redirect>.
PiText:
    String "PI", $49

;; A text of <Redirect>.
PoText:
    String "PO", $4F

;; A text of <Redirect>.
IText:
    String "I"

;; A text of <Redirect>.
OText:
    String "O"

;; A text of <Redirect>.
PText:
    String "P"

;; A text of <Redirect>.
LText:
    String "L"

;; A set of <Redirect>.
RedirectSet:
    .dbyt $0000, $0000, $0005, $2000

;; A text of <Redirect>.
RedirectText2:
    String ""

;; A set of <Redirect>.
RedirectSet2:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A set of <Redirect>.
RedirectSet3:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A text of <Redirect>.
RedirectText3:
    String ""

;; A text of <Redirect>.
UserlibTextText:
    String "*USERLIB.TEXT"

;; A text of <EndRedirections>.
IOPiPoText:
    .byte 19, "i=o=pi=po=i=", $22, $22, "pi=", $22, $22

;; A text of <EndRedirections>.
EndRedirectionsText:
    String ""

;; The procedure dictionary of <CommandIoCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (ApplyName + 2 - SegmentStart) / 2 ; 18
    .dbyt (ApplyFile + 2 - SegmentStart) / 2 ; 17
    .dbyt (TakeText + 2 - SegmentStart) / 2  ; 16
    .dbyt (CharacterNow + 2 - SegmentStart) / 2 ; 15
    .dbyt (HasMore + 2 - SegmentStart) / 2   ; 14
    .dbyt (CharacterAt + 2 - SegmentStart) / 2 ; 13
    .dbyt (Fail + 2 - SegmentStart) / 2      ; 12
    .dbyt (ResetFile + 2 - SegmentStart) / 2 ; 11
    .dbyt (SetFile + 2 - SegmentStart) / 2   ; 10
    .dbyt (AddText + 2 - SegmentStart) / 2   ; 9
    .dbyt (NextChained + 2 - SegmentStart) / 2 ; 8
    .dbyt (CloseMonitor + 2 - SegmentStart) / 2 ; 7
    .dbyt (OpenMonitor + 2 - SegmentStart) / 2 ; 6
    .dbyt (SetUp + 2 - SegmentStart) / 2     ; 5
    .dbyt (Chain + 2 - SegmentStart) / 2     ; 4
    .dbyt (EndRedirections + 2 - SegmentStart) / 2 ; 3
    .dbyt (Redirect + 2 - SegmentStart) / 2  ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 18

;; Where <CommandIoCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <CommandIoCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "STRINGOP", 8, 0
    SegmentReference "SMALLCOM", 7, 0
    SegmentReference "PASCALIO", 6, 0
    SegmentReference "EXTRAIO ", 5, 0
    SegmentReference "FILEOPS ", 4, 0
    SegmentReference "PERMHEAP", 3, 0
    SegmentReference "        ", 0, 0

.endscope
