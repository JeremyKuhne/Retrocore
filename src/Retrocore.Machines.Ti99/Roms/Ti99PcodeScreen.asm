; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: the screen and tasks.

;; SCREENOP: the screen, the keys and prompts, by what SYSTEM.MISCINFO says.
.scope ScreenOpsCode

.using ScreenOpsSegments

;; Where <ScreenOpsCode> starts.
SegmentStart:
    SegmentHeader "SCREENOP", SegmentStart, 0, 0

;; The variables of <Ask>, which procedures inside it use too.
.scope AskFrame

;; WORD: the line
TextPlace = 291

;; WORD: its segment
TextRec = 290

;; INTEGER: the cursor's column while it waits, or below 0 for the line's end
Column = 289

;; INTEGER: its row
Row = 288

;; INTEGER: the line's column, or -32767 for the cursor's place
LineColumn = 287

;; INTEGER: its row
LineRow = 286

;; SET OF CHAR: the keys, in this word and the 15 after it
Wanted = 270

;; BOOLEAN: whether not to wait
IsShownOnly = 269

;; CHAR: the character after each command
Separator = 268

;; CHAR: the key
Result = 292

;; BOOLEAN: there isn't room for all commands
IsCut = 1

;; INTEGER: where the search for the commands to show started
Start = 2

;; INTEGER: the version's length
VersionLength = 3

;; INTEGER: the columns for the commands
Room = 4

;; INTEGER: the version's place
VersionPlace = 5

;; INTEGER: the colon's place
Colon = 6

;; INTEGER: the length of the commands that are shown
Length = 7

;; INTEGER: the place of the next command
Place = 8

;; INTEGER: the blanks before it
Skip = 9

;; CHAR: the key
Letter = 10

;; ^<ScreenFeatures>: what the screen has
Features = 11

;; STRING[255]: the version, or a text in work
Version = 12

;; STRING[255]: the line
Text = 140

.endscope

;; Sets the unit's variables from <Syscom>.
.proc SetUp
    ; PROCEDURE SetUp

    ProcedureHeader Exit, 0

    ; Main
    CXG   SEGSCINI, ScreenStart::MAIN

    Exit:
    RPU   0
.endproc

;; Keeps a number between two others.
.proc Limit
    ; PROCEDURE Limit(Value: ^INTEGER; Low: INTEGER; High: INTEGER)
    Value = 3  ; ^INTEGER: the number
    Low = 2    ; INTEGER: the lowest one
    High = 1   ; INTEGER: the highest one

    ProcedureHeader Exit, 0

    ; IF Value^ < Low THEN
    LDL   Value
    IND   0
    LDL   Low
    GEQI
    FJP   ThenValue
    UJPL  ElseValue

    ThenValue:
    ; Value^ := Low
    LDL   Value
    LDL   Low
    STO
    UJPL  Exit

    ElseValue:
    ; IF Value^ > High THEN
    LDL   Value
    IND   0
    LDL   High
    LEQI
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Value^ := High
    LDL   Value
    LDL   High
    STO

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Writes the character for a command.
.proc SendCommand
    ; PROCEDURE SendCommand(Command: ScreenCommand)
    Command = 2  ; ScreenCommand: the command
    Table = 1    ; ^ScreenTable: <ScreenOpsData::Commands>

    ProcedureHeader Exit, 1

    ; Table := @Commands
    LAO   ScreenOpsData::Commands
    STL   Table

    ; IF Table^.PREFIXED[Command] THEN
    LDL   Table
    INC   ScreenTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDP
    FJPL  EndPrefixed

    ; WriteCharacter(Files.1, Table^.LEAD_IN, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Table
    IND   ScreenTable::LEAD_IN
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    EndPrefixed:
    ; WriteCharacter(Files.1, Table^.CHARACTERS[Command], 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Table
    INC   ScreenTable::CHARACTERS
    LDL   Command
    LDB
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteString(Files.1, Fill, 0)
    LDE   KERNEL, KernelData::Files + 1
    LAO   ScreenOpsData::Fill
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   2
.endproc

    .byte $00, $00             ; not used

;; Sends a command that works on the whole screen, if the window is the whole screen.
.proc HasToWrite
    ; FUNCTION HasToWrite(Command: ScreenCommand): BOOLEAN
    Command = 2  ; ScreenCommand: the command
    Result = 3   ; BOOLEAN: whether there is no such command here
    IsSent = 1   ; BOOLEAN: it was sent

    ProcedureHeader Exit, 1

    ; IsSent := (Whole = Now) AND HasCommand(Command)
    LAO   ScreenOpsData::Whole
    LAO   ScreenOpsData::Now
    EQBYT 0, 0, 12
    LDCI  0
    LDL   Command
    CGP   ScreenOps::HAS_COMMAND
    LAND
    STL   IsSent

    ; IF IsSent THEN
    LDL   IsSent
    FJPL  EndIsSent

    ; SendCommand(Command)
    LDL   Command
    CGP   ScreenOps::SEND_COMMAND

    EndIsSent:
    ; Result := NOT IsSent
    LDL   IsSent
    LNOT
    STL   Result

    Exit:
    RPU   2
.endproc

    .byte $00, $00             ; not used

;; Sends a command that moves the cursor, unless it is at the edge of a window that isn't the whole screen.
.proc CanMove
    ; FUNCTION CanMove(Command: ScreenCommand; Place: INTEGER; Edge: INTEGER): BOOLEAN
    Command = 4   ; ScreenCommand: the command
    Place = 3     ; INTEGER: the cursor's row or column
    Edge = 2      ; INTEGER: the one at the edge
    Result = 5    ; BOOLEAN: whether it could move
    IsInside = 1  ; BOOLEAN: the result

    ProcedureHeader Exit, 1

    ; IsInside := Edge <> Place
    LDL   Edge
    LDL   Place
    NEQI
    STL   IsInside

    ; IF (Whole = Now) OR IsInside THEN
    LAO   ScreenOpsData::Whole
    LAO   ScreenOpsData::Now
    EQBYT 0, 0, 12
    LDL   IsInside
    LOR
    FJPL  EndWhole

    ; SendCommand(Command)
    LDL   Command
    CGP   ScreenOps::SEND_COMMAND

    EndWhole:
    ; Result := IsInside
    LDL   IsInside
    STL   Result

    Exit:
    RPU   4
.endproc

    .byte $00, $00             ; not used

;; Gives a program the <ScreenInformation>, or takes a new one from it.
.proc ExchangeInformation
    ; PROCEDURE ExchangeInformation(How: INTEGER; Other: ^ScreenInformation)
    How = 3     ; INTEGER: 0 to give it
    Other = 2   ; ^ScreenInformation: the program's
    Unused = 1  ; WORD: the address of the unit's, not used

    ProcedureHeader Exit, 1

    ; Unused := @Information
    LAO   ScreenOpsData::Information
    STL   Unused

    ; IF How = 0 THEN
    LDL   How
    LDCI  0
    NFJ   ThenHow
    UJPL  ElseHow

    ThenHow:
    ; Other^ := Information
    LDL   Other
    LAO   ScreenOpsData::Information
    MOV   0, .sizeof(ScreenInformation)
    UJPL  Exit

    ElseHow:
    ; Information := Other^
    LAO   ScreenOpsData::Information
    LDL   Other
    MOV   0, .sizeof(ScreenInformation)

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Gives a program the <Window> in use, or takes a new one from it.
.proc ExchangeWindow
    ; PROCEDURE ExchangeWindow(How: INTEGER; Other: ^Window)
    How = 2    ; INTEGER: 0 to give it
    Other = 1  ; ^Window: the program's

    ProcedureHeader Exit, 0

    ; IF How = 0 THEN
    LDL   How
    LDCI  0
    NFJ   ThenHow
    UJPL  ElseHow

    ThenHow:
    ; Other^ := Now
    LDL   Other
    LAO   ScreenOpsData::Now
    MOV   0, .sizeof(Window)
    UJPL  Exit

    ElseHow:
    ; Now := Other^
    LAO   ScreenOpsData::Now
    LDL   Other
    MOV   0, .sizeof(Window)

    Exit:
    RPU   2
.endproc

;; The cursor's column.
.proc ColumnNow
    ; FUNCTION ColumnNow: INTEGER
    Result = 1  ; INTEGER: the column

    ProcedureHeader Exit, 0

    ; Result := Now.COLUMN
    LAO   ScreenOpsData::Now
    IND   Window::COLUMN
    STL   Result

    Exit:
    RPU   0
.endproc

;; The cursor's row.
.proc RowNow
    ; FUNCTION RowNow: INTEGER
    Result = 1  ; INTEGER: the row

    ProcedureHeader Exit, 0

    ; Result := Now.ROW
    LAO   ScreenOpsData::Now
    IND   Window::ROW
    STL   Result

    Exit:
    RPU   0
.endproc

;; Moves the cursor to a place in the window.
.proc MoveTo
    ; PROCEDURE MoveTo(Column: INTEGER; Row: INTEGER)
    Column = 3  ; INTEGER: the column
    Row = 2     ; INTEGER: the row
    Place = 1   ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; Limit(Column, 0, Place^.LAST_COLUMN)
    LLA   Column
    LDCI  0
    LDL   Place
    IND   Window::LAST_COLUMN
    CGP   ScreenOps::LIMIT

    ; Limit(Row, 0, Place^.LAST_ROW)
    LLA   Row
    LDCI  0
    LDL   Place
    IND   Window::LAST_ROW
    CGP   ScreenOps::LIMIT

    ; IF Information.FEATURES.FLAGS.HAS_CURSOR THEN
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES + ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_CURSOR_WIDTH
    LDCI  FeatureFlagsBits::HAS_CURSOR_BIT
    LDP
    FJPL  ElseHasCursor

    ; GoTo(Place^.LEFT + Column, Place^.TOP + Row)
    LDL   Place
    IND   Window::LEFT
    LDL   Column
    ADI
    LDL   Place
    IND   Window::TOP
    LDL   Row
    ADI
    CXG   GOTOXY, GotoXy::GO_TO
    UJPL  EndHasCursor

    ElseHasCursor:
    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    EndHasCursor:
    ; Place^.COLUMN := Column
    LDL   Place
    INC   Window::COLUMN
    LDL   Column
    STO

    ; Place^.ROW := Row
    LDL   Place
    LDL   Row
    STO

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Clears a row from a column on. The cursor goes there. For the row -32767 it clears the rest of the cursor's row.
.proc EraseLine
    ; PROCEDURE EraseLine(Column: INTEGER; Row: INTEGER)
    Column = 5  ; INTEGER: the column
    Row = 4     ; INTEGER: the row, or -32767 for the cursor's place
    Unused = 1  ; WORD: not used
    IsHere = 2  ; BOOLEAN: from the cursor's place
    Place = 3   ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 3

    ; IsHere := Row = -32767
    LDL   Row
    LDCI  32767
    NGI
    EQUI
    STL   IsHere

    ; IF Information.FEATURES.FLAGS.HAS_CURSOR THEN
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES + ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_CURSOR_WIDTH
    LDCI  FeatureFlagsBits::HAS_CURSOR_BIT
    LDP
    FJPL  Exit

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; IF NOT IsHere THEN
    LDL   IsHere
    FJP   ThenIsHere
    UJPL  EndIsHere

    ThenIsHere:
    ; MoveTo(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::MOVE_TO

    EndIsHere:
    ; IF ((Place^.LAST_COLUMN + Place^.LEFT) = Information.FEATURES.SIZE.LAST_COLUMN) AND HasCommand(ERASE_LINE) THEN
    LDL   Place
    IND   Window::LAST_COLUMN
    LDL   Place
    IND   Window::LEFT
    ADI
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    LDCI  ScreenSizeBits::LAST_COLUMN_WIDTH
    LDCI  ScreenSizeBits::LAST_COLUMN_BIT
    LDP
    EQUI
    LDCI  0
    LDCI  ScreenCommand::ERASE_LINE
    CGP   ScreenOps::HAS_COMMAND
    LAND
    FJPL  ElseLastColumn

    ; SendCommand(ERASE_LINE)
    LDCI  ScreenCommand::ERASE_LINE
    CGP   ScreenOps::SEND_COMMAND
    UJPL  Exit

    ElseLastColumn:
    ; Limit(Column, 0, Place^.LAST_COLUMN)
    LLA   Column
    LDCI  0
    LDL   Place
    IND   Window::LAST_COLUMN
    CGP   ScreenOps::LIMIT

    ; Limit(Row, 0, Place^.LAST_ROW)
    LLA   Row
    LDCI  0
    LDL   Place
    IND   Window::LAST_ROW
    CGP   ScreenOps::LIMIT

    ; Blanks[1] := ((Place^.LAST_COLUMN - Column) + 1) + 32
    LAO   ScreenOpsData::Blanks
    LDCI  1
    LDL   Place
    IND   Window::LAST_COLUMN
    LDL   Column
    SBI
    INCI
    LDCI  32
    ADI
    STB

    ; IF ((Row + Place^.TOP) = Information.FEATURES.SIZE.LAST_ROW) OR IsHere THEN
    LDL   Row
    LDL   Place
    IND   Window::TOP
    ADI
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    LDCI  ScreenSizeBits::LAST_ROW_WIDTH
    LDCI  ScreenSizeBits::LAST_ROW_BIT
    LDP
    EQUI
    LDL   IsHere
    LOR
    FJPL  EndRow

    ; Blanks[1] := (Place^.LAST_COLUMN - Column) + 32
    LAO   ScreenOpsData::Blanks
    LDCI  1
    LDL   Place
    IND   Window::LAST_COLUMN
    LDL   Column
    SBI
    LDCI  32
    ADI
    STB

    EndRow:
    ; WriteCharacters(Files.1, Blanks, 2, 2)
    LDE   KERNEL, KernelData::Files + 1
    LAO   ScreenOpsData::Blanks
    LDCI  2
    LDCI  2
    CXG   PASCALIO, PascalIo::WRITE_CHARACTERS

    ; IF IsHere THEN
    LDL   IsHere
    FJPL  ElseIsHere

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE
    UJPL  Exit

    ElseIsHere:
    ; MoveTo(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::MOVE_TO

    Exit:
    RPU   5
.endproc

    .byte $00, $01             ; not used

;; Moves the cursor a column to the left.
.proc GoLeft
    ; PROCEDURE GoLeft
    Place = 1  ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; IF CanMove(LEFT, Place^.COLUMN, 0) THEN
    LDCI  0
    LDCI  ScreenCommand::LEFT
    LDL   Place
    IND   Window::COLUMN
    LDCI  0
    CGP   ScreenOps::CAN_MOVE
    FJPL  Exit

    ; Place^.COLUMN := Place^.COLUMN - 1
    LDL   Place
    INC   Window::COLUMN
    LDL   Place
    IND   Window::COLUMN
    DECI
    STO

    Exit:
    RPU   1
.endproc

    .byte $00, $01             ; not used

;; Moves the cursor a column to the right.
.proc GoRight
    ; PROCEDURE GoRight
    Place = 1  ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; IF CanMove(RIGHT, Place^.COLUMN, Place^.LAST_COLUMN) THEN
    LDCI  0
    LDCI  ScreenCommand::RIGHT
    LDL   Place
    IND   Window::COLUMN
    LDL   Place
    IND   Window::LAST_COLUMN
    CGP   ScreenOps::CAN_MOVE
    FJPL  Exit

    ; Place^.COLUMN := Place^.COLUMN + 1
    LDL   Place
    INC   Window::COLUMN
    LDL   Place
    IND   Window::COLUMN
    INCI
    STO

    Exit:
    RPU   1
.endproc

    .byte $01                  ; not used

;; Moves the cursor a row up.
.proc GoUp
    ; PROCEDURE GoUp
    Place = 1  ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; IF CanMove(UP, Place^.ROW, 0) THEN
    LDCI  0
    LDCI  ScreenCommand::UP
    LDL   Place
    IND   Window::ROW
    LDCI  0
    CGP   ScreenOps::CAN_MOVE
    FJPL  Exit

    ; Place^.ROW := Place^.ROW - 1
    LDL   Place
    LDL   Place
    IND   Window::ROW
    DECI
    STO

    Exit:
    RPU   1
.endproc

    .byte $00, $02             ; not used

;; Moves the cursor a row down.
.proc GoDown
    ; PROCEDURE GoDown
    Place = 1  ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; IF CanMove(DOWN, Place^.ROW, Place^.LAST_ROW) THEN
    LDCI  0
    LDCI  ScreenCommand::DOWN
    LDL   Place
    IND   Window::ROW
    LDL   Place
    IND   Window::LAST_ROW
    CGP   ScreenOps::CAN_MOVE
    FJPL  Exit

    ; Place^.ROW := Place^.ROW + 1
    LDL   Place
    LDL   Place
    IND   Window::ROW
    INCI
    STO

    Exit:
    RPU   1
.endproc

    .byte $02                  ; not used

;; Whether the screen has a command.
.proc HasCommand
    ; FUNCTION HasCommand(Command: ScreenCommand): BOOLEAN
    Command = 1  ; ScreenCommand: the command
    Result = 2   ; BOOLEAN: whether it is there

    ProcedureHeader Exit, 0

    ; Result := Commands.CHARACTERS[Command] <> NUL
    LAO   ScreenOpsData::Commands
    INC   ScreenTable::CHARACTERS
    LDL   Command
    LDB
    LDCI  Character::NUL
    NEQI
    STL   Result

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Whether there is a key for a command.
.proc HasKey
    ; FUNCTION HasKey(Command: Key): BOOLEAN
    Command = 1  ; Key: the command
    Result = 2   ; BOOLEAN: whether it is there

    ProcedureHeader Exit, 0

    ; Result := Keys.CHARACTERS[Command] <> NUL
    LAO   ScreenOpsData::Keys
    INC   KeyTable::CHARACTERS
    LDL   Command
    LDB
    LDCI  Character::NUL
    NEQI
    STL   Result

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; The command of a character that was typed. After the lead-in it reads the next character.
.proc KeyOf
    ; FUNCTION KeyOf(Letter: ^CHAR): Key
    Letter = 4      ; ^CHAR: the character
    Result = 5      ; Key: the command, or Key::NONE
    Command = 1     ; Key: the command
    IsPrefixed = 2  ; BOOLEAN: it came after the lead-in
    Table = 3       ; ^KeyTable: <ScreenOpsData::Keys>

    ProcedureHeader Exit, 3

    ; Table := @Keys
    LAO   ScreenOpsData::Keys
    STL   Table

    ; IF (Letter^ = Table^.LEAD_IN) AND (Table^.LEAD_IN <> NUL) THEN
    LDL   Letter
    IND   0
    LDL   Table
    IND   KeyTable::LEAD_IN
    EQUI
    LDL   Table
    IND   KeyTable::LEAD_IN
    LDCI  Character::NUL
    NEQI
    LAND
    FJPL  ElseLetter

    ; IsPrefixed := TRUE
    LDCI  1
    STL   IsPrefixed

    ; ReadCharacter(Files.2, Letter)
    LDE   KERNEL, KernelData::Files + 2
    LDL   Letter
    CXG   PASCALIO, PascalIo::READ_CHARACTER
    UJPL  EndLetter

    ElseLetter:
    ; IsPrefixed := FALSE
    LDCI  0
    STL   IsPrefixed

    EndLetter:
    ; Command := KeysOf[Letter^]
    LAO   ScreenOpsData::KeysOf
    LDL   Letter
    IND   0
    IXP   4, 4
    LDP
    STL   Command

    ; IF Command <> NONE THEN
    LDL   Command
    LDCI  Key::NONE
    EFJ   ThenCommand
    UJPL  EndCommand

    ThenCommand:
    ; IF ((NOT IsPrefixed) AND Table^.PREFIXED[Command]) OR (IsPrefixed AND (NOT Table^.PREFIXED[Command])) THEN
    LDL   IsPrefixed
    LNOT
    LDL   Table
    INC   KeyTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDP
    LAND
    LDL   IsPrefixed
    LDL   Table
    INC   KeyTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDP
    LNOT
    LAND
    LOR
    FJPL  EndCommand

    ; Command := NONE
    LDCI  Key::NONE
    STL   Command

    EndCommand:
    ; Result := Command
    LDL   Command
    STL   Result

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; Clears the window.
.proc ClearScreen
    ; PROCEDURE ClearScreen
    Unused = 1  ; WORD: not used

    ProcedureHeader Exit, 1

    ; GoHome
    CGP   ScreenOps::GO_HOME

    ; IF HasToWrite(CLEAR_SCREEN) THEN
    LDCI  0
    LDCI  ScreenCommand::CLEAR_SCREEN
    CGP   ScreenOps::HAS_TO_WRITE
    FJPL  ElseHasToWrite

    ; EraseScreen(0, 0)
    LDCI  0
    LDCI  0
    CGP   ScreenOps::ERASE_SCREEN
    UJPL  Exit

    ElseHasToWrite:
    ; UNITCLEAR(3)
    LDCI  3
    CXG   KERNEL, Kernel::UNITCLEAR

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Clears a row, or the cursor's if the screen has a command for that.
.proc ClearLine
    ; PROCEDURE ClearLine(Row: INTEGER)
    Row = 2     ; INTEGER: the row
    Unused = 1  ; WORD: not used

    ProcedureHeader Exit, 1

    ; IF HasToWrite(CLEAR_LINE) THEN
    LDCI  0
    LDCI  ScreenCommand::CLEAR_LINE
    CGP   ScreenOps::HAS_TO_WRITE
    FJPL  Exit

    ; EraseLine(0, Row)
    LDCI  0
    LDL   Row
    CGP   ScreenOps::ERASE_LINE

    Exit:
    RPU   2
.endproc

    .byte $02                  ; not used

;; Clears the cursor's row, or its rest, and goes up if there is a command for that but none for clearing.
.proc DeleteLine
    ; PROCEDURE DeleteLine

    ProcedureHeader Exit, 0

    ; IF HasCommand(CLEAR_LINE) OR HasCommand(ERASE_LINE) THEN
    LDCI  0
    LDCI  ScreenCommand::CLEAR_LINE
    CGP   ScreenOps::HAS_COMMAND
    LDCI  0
    LDCI  ScreenCommand::ERASE_LINE
    CGP   ScreenOps::HAS_COMMAND
    LOR
    FJPL  ElseHasCommand

    ; ClearLine(-32767)
    LDCI  32767
    NGI
    CGP   ScreenOps::CLEAR_LINE
    UJPL  Exit

    ElseHasCommand:
    ; IF HasCommand(UP) THEN
    LDCI  0
    LDCI  ScreenCommand::UP
    CGP   ScreenOps::HAS_COMMAND
    FJPL  Exit

    ; ClearLine(-32767)
    LDCI  32767
    NGI
    CGP   ScreenOps::CLEAR_LINE

    ; GoUp
    CGP   ScreenOps::GO_UP

    Exit:
    RPU   0
.endproc

    .byte $00, $02             ; not used

;; Moves the cursor to the upper left.
.proc GoHome
    ; PROCEDURE GoHome
    Place = 1  ; ^Window: <ScreenOpsData::Now>

    ProcedureHeader Exit, 1

    ; IF HasToWrite(HOME) THEN
    LDCI  0
    LDCI  ScreenCommand::HOME
    CGP   ScreenOps::HAS_TO_WRITE
    FJPL  ElseHasToWrite

    ; MoveTo(0, 0)
    LDCI  0
    LDCI  0
    CGP   ScreenOps::MOVE_TO
    UJPL  Exit

    ElseHasToWrite:
    ; Place := @Now
    LAO   ScreenOpsData::Now
    STL   Place

    ; Place^.COLUMN := 0
    LDL   Place
    INC   Window::COLUMN
    LDCI  0
    STO

    ; Place^.ROW := 0
    LDL   Place
    LDCI  0
    STO

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Clears the window from a place on.
.proc EraseScreen
    ; PROCEDURE EraseScreen(Column: INTEGER; Row: INTEGER)
    Column = 4  ; INTEGER: the column
    Row = 3     ; INTEGER: the row
    Next = 1    ; INTEGER: a row after it
    Last = 2    ; INTEGER: the last row

    ProcedureHeader Exit, 2

    ; MoveTo(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::MOVE_TO

    ; IF HasToWrite(ERASE_SCREEN) THEN
    LDCI  0
    LDCI  ScreenCommand::ERASE_SCREEN
    CGP   ScreenOps::HAS_TO_WRITE
    FJPL  Exit

    ; IF Information.FEATURES.FLAGS.HAS_CURSOR THEN
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES + ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_CURSOR_WIDTH
    LDCI  FeatureFlagsBits::HAS_CURSOR_BIT
    LDP
    FJPL  Exit

    ; EraseLine(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::ERASE_LINE

    ; FOR Next := Row + 1 TO Now.LAST_ROW DO
    LDL   Row
    INCI
    LAO   ScreenOpsData::Now
    IND   Window::LAST_ROW
    STL   Last
    STL   Next

    WhileNext:
    LDL   Next
    LDL   Last
    LEQI
    FJPL  EndNext

    ; ClearLine(Next)
    LDL   Next
    CGP   ScreenOps::CLEAR_LINE

    ; The next one.
    LDL   Next
    INCI
    STL   Next
    UJPL  WhileNext

    EndNext:
    ; MoveTo(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::MOVE_TO

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; Waits for one of some keys. A small letter counts as a capital.
.proc GetCharacter
    ; PROCEDURE GetCharacter(Letter: ^CHAR; Wanted: SET OF CHAR)
    Letter = 17  ; ^CHAR: gets its character
    Wanted = 1   ; SET OF CHAR: the characters, in this word and the 15 after it

    ProcedureHeader Exit, 0

    RepeatLetter:
    ; ReadCharacter(Files.2, Letter)
    LDE   KERNEL, KernelData::Files + 2
    LDL   Letter
    CXG   PASCALIO, PascalIo::READ_CHARACTER

    ; IF IsAtLineEnd(Files.2) THEN
    LDCI  0
    LDE   KERNEL, KernelData::Files + 2
    CXG   PASCALIO, PascalIo::IS_AT_LINE_END
    FJPL  EndIsAtLineEnd

    ; Letter^ := RETURN
    LDL   Letter
    LDCI  Character::RETURN
    STO

    EndIsAtLineEnd:
    ; IF Letter^ IN ['a'..'z'] THEN
    LDL   Letter
    IND   0
    LDC   GetCharacterSet, 8
    LDCI  8
    INN
    FJPL  EndLetter

    ; Letter^ := Letter^ - 32
    LDL   Letter
    LDL   Letter
    IND   0
    LDCI  32
    SBI
    STO

    EndLetter:
    ; UNTIL Letter^ IN Wanted
    LDL   Letter
    IND   0
    LLA   Wanted
    LDM   16
    LDCI  16
    INN
    FJPL  RepeatLetter

    Exit:
    RPU   17
.endproc

    .byte $03                  ; not used

;; Writes a part of a text.
.proc WritePart
    ; PROCEDURE WritePart(Text: ^STRING[255]; Place: INTEGER; Length: INTEGER)
    Text = 131    ; ^STRING[255]: the text
    Place = 130   ; INTEGER: the part's start
    Length = 129  ; INTEGER: its length
    Part = 1      ; STRING[255]: the part

    ProcedureHeader Exit, 128

    ; MOVELEFT(Text, Place, Part, 1, Length)
    LDL   Text
    LDL   Place
    LLA   Part
    LDCI  1
    LDL   Length
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Part) := Length
    LLA   Part
    LDCI  0
    LDL   Length
    STB

    ; WriteString(Files.1, Part, 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   Part
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   131
.endproc

;; The place some characters on, or the first command after the last one.
.proc NextPlace
    ; FUNCTION NextPlace(From: INTEGER; Step: INTEGER): INTEGER
    From = 2    ; INTEGER: the place
    Step = 1    ; INTEGER: the characters
    Result = 3  ; INTEGER: the new place

    ProcedureHeader Exit, 0

    ; From := From + Step
    LDL   From
    LDL   Step
    ADI
    STL   From

    ; IF From >= VersionPlace THEN
    LDL   From
    LOD   1, AskFrame::VersionPlace
    GEQI
    FJPL  EndFrom

    ; From := Colon + 1
    LOD   1, AskFrame::Colon
    INCI
    STL   From

    EndFrom:
    ; Result := From
    LDL   From
    STL   Result

    Exit:
    RPU   2
.endproc

    .byte $04                  ; not used

;; Shows a line with commands, and waits for the key of one. The key ? shows the commands for which there was no room.
;; The line has a title up to a colon, the commands, and a version in brackets at the end.
.proc Ask
    ; FUNCTION Ask(TextPlace: WORD; Column: INTEGER; Row: INTEGER; LineColumn: INTEGER; LineRow: INTEGER; Wanted: SET OF
    ;     CHAR; IsShownOnly: BOOLEAN; Separator: CHAR): CHAR
    .using AskFrame

    ProcedureHeader Exit, 267

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   255

    ; Features := @Information.FEATURES
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    STL   Features

    ; Letter := NUL
    LDCI  Character::NUL
    STL   Letter

    ; Colon := Find(':', Text)
    LDCI  0
    LCO   AskText
    LDCI  Register::REC
    LPR
    LLA   Text
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   Colon

    ; VersionPlace := Colon + SCAN((LENGTH(Text) + 1) - Colon, 0, 91, Text, Colon, 0)
    LDL   Colon
    LDCI  0
    LLA   Text
    LDCI  0
    LDB
    INCI
    LDL   Colon
    SBI
    LDCI  0
    LDCI  91
    LLA   Text
    LDL   Colon
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    ADI
    STL   VersionPlace

    ; Copy(Text, Version, VersionPlace, (LENGTH(Text) - VersionPlace) + 1)
    ; VersionLength := Find(']', Version)
    LDCI  0
    LCO   AskText2
    LDCI  Register::REC
    LPR
    LLA   Text
    LDCN
    LLA   Version
    LDL   VersionPlace
    LLA   Text
    LDCI  0
    LDB
    LDL   VersionPlace
    SBI
    INCI
    CXG   STRINGOP, StringOps::COPY
    LLA   Version
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   VersionLength

    ; Place := Colon + 1
    LDL   Colon
    INCI
    STL   Place

    ; IF Features^.FLAGS.IS_SLOW THEN
    LDL   Features
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::IS_SLOW_WIDTH
    LDCI  FeatureFlagsBits::IS_SLOW_BIT
    LDP
    FJPL  ElseIsSlow

    ; Room := 0
    LDCI  0
    STL   Room
    UJPL  EndIsSlow

    ElseIsSlow:
    ; Room := (Now.LAST_COLUMN - 1) - (Colon + VersionLength)
    LAO   ScreenOpsData::Now
    IND   Window::LAST_COLUMN
    DECI
    LDL   Colon
    LDL   VersionLength
    ADI
    SBI
    STL   Room

    EndIsSlow:
    ; IF LineColumn <> -32767 THEN
    LDL   LineColumn
    LDCI  32767
    NGI
    EFJ   ThenLineColumn
    UJPL  EndLineColumn

    ThenLineColumn:
    ; EraseLine(LineColumn, LineRow)
    LDL   LineColumn
    LDL   LineRow
    CGP   ScreenOps::ERASE_LINE

    ; IF NOT Features^.FLAGS.HAS_CURSOR THEN
    LDL   Features
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_CURSOR_WIDTH
    LDCI  FeatureFlagsBits::HAS_CURSOR_BIT
    LDP
    FJP   ThenLineColumn2
    UJPL  EndLineColumn

    ThenLineColumn2:
    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    EndLineColumn:
    ; Start := Place
    LDL   Place
    STL   Start

    ; IF Room <= 0 THEN
    LDL   Room
    LDCI  0
    LEQI
    FJPL  ElseRoom

    ; Length := 0
    LDCI  0
    STL   Length
    UJPL  EndRoom

    ElseRoom:
    ; Length := VersionPlace - Place
    LDL   VersionPlace
    LDL   Place
    SBI
    STL   Length

    ; Skip := SCAN(Length, 1, 32, Text, Place, 0)
    LDCI  0
    LDL   Length
    LDCI  1
    LDCI  32
    LLA   Text
    LDL   Place
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    STL   Skip

    ; Length := Length - Skip
    LDL   Length
    LDL   Skip
    SBI
    STL   Length

    ; Place := Place + Skip
    LDL   Place
    LDL   Skip
    ADI
    STL   Place

    ; IsCut := Length > Room
    LDL   Length
    LDL   Room
    LEQI
    BNOT
    STL   IsCut

    ; IF IsCut THEN
    LDL   IsCut
    FJPL  EndIsCut

    ; Length := (Room - 2) + SCAN(-Room, 0, Separator, Text, (Place + Room) - 3, 0)
    LDL   Room
    LDCI  2
    SBI
    LDCI  0
    LDL   Room
    NGI
    LDCI  0
    LDL   Separator
    LLA   Text
    LDL   Place
    LDL   Room
    ADI
    LDCI  3
    SBI
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    ADI
    STL   Length

    EndIsCut:
    ; IF Length <= 0 THEN
    LDL   Length
    LDCI  0
    LEQI
    FJPL  EndLength

    ; Place := NextPlace(Place, SCAN(VersionPlace - Place, 0, Separator, Text, Place, 0) + 1)
    LDCI  0
    LDL   Place
    LDCI  0
    LDL   VersionPlace
    LDL   Place
    SBI
    LDCI  0
    LDL   Separator
    LLA   Text
    LDL   Place
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    INCI
    CLP   ScreenOps::NEXT_PLACE
    STL   Place

    ; IF Start = Place THEN
    LDL   Start
    LDL   Place
    NFJ   ThenStart
    UJPL  ElseStart

    ThenStart:
    ; Length := 0
    LDCI  0
    STL   Length
    UJPL  EndLength

    ElseStart:
    ; Length := -1
    LDCI  1
    NGI
    STL   Length

    EndLength:
    ; UNTIL Length >= 0
    LDL   Length
    LDCI  0
    GEQI
    FJPL  ElseRoom

    EndRoom:
    ; WritePart(Text, 1, Colon)
    LLA   Text
    LDCI  1
    LDL   Colon
    CGP   ScreenOps::WRITE_PART

    ; IF Colon <> 0 THEN
    LDL   Colon
    LDCI  0
    EFJ   ThenColon
    UJPL  EndColon

    ThenColon:
    ; WriteCharacter(Files.1, ' ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  ' '
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    EndColon:
    ; WritePart(Text, Place, Length)
    LLA   Text
    LDL   Place
    LDL   Length
    CGP   ScreenOps::WRITE_PART

    ; IF (Place + Length) < VersionPlace THEN
    LDL   Place
    LDL   Length
    ADI
    LDL   VersionPlace
    GEQI
    FJP   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; WriteString(Files.1, '? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   AskText3
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndPlace:
    ; WritePart(Text, VersionPlace, VersionLength)
    LLA   Text
    LDL   VersionPlace
    LDL   VersionLength
    CGP   ScreenOps::WRITE_PART

    ; Place := NextPlace(Place, Length)
    LDCI  0
    LDL   Place
    LDL   Length
    CLP   ScreenOps::NEXT_PLACE
    STL   Place

    ; IF Column >= 0 THEN
    LDL   Column
    LDCI  0
    GEQI
    FJPL  EndColumn

    ; MoveTo(Column, Row)
    LDL   Column
    LDL   Row
    CGP   ScreenOps::MOVE_TO

    EndColumn:
    ; IF NOT IsShownOnly THEN
    LDL   IsShownOnly
    FJP   ThenIsShownOnly
    UJPL  EndIsShownOnly

    ThenIsShownOnly:
    ; GetCharacter(Letter, Wanted + ['?'])
    LLA   Letter
    LLA   Wanted
    LDM   16
    LDCI  16
    LDC   AskSet, 4
    LDCI  4
    UNI
    ADJ   16
    CGP   ScreenOps::GET_CHARACTER

    EndIsShownOnly:
    ; UNTIL Letter <> '?'
    LDL   Letter
    LDCI  '?'
    NEQI
    FJPL  EndIsSlow

    ; Result := Letter
    LDL   Letter
    STL   Result

    Exit:
    RPU   291
.endproc

    .byte $00, $05             ; not used

;; Does what a key that rubs out does while the user types a text. The other keys only go on.
.proc CheckCharacter
    ; FUNCTION CheckCharacter(Text: ^STRING[255]; Place: ^INTEGER; Left: ^INTEGER): BOOLEAN
    Text = 8    ; ^STRING[255]: the text. The character is there already
    Place = 7   ; ^INTEGER: its place, which moves
    Left = 6    ; ^INTEGER: how many characters may still come, which changes the other way
    Result = 9  ; BOOLEAN: whether it was such a key
    Letter = 1  ; CHAR: the character
    Index = 2   ; INTEGER: a character to rub out
    Step = 3    ; INTEGER: how far the place moves
    Table = 4   ; ^ScreenTable: the commands, not used
    Last = 5    ; INTEGER: the last character to rub out

    ProcedureHeader Exit, 5

    ; Letter := Text^[Place^]
    LDL   Text
    LDL   Place
    IND   0
    LDB
    STL   Letter

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; Step := 1
    LDCI  1
    STL   Step

    ; Table := @Commands
    LAO   ScreenOpsData::Commands
    STL   Table

    ; IF KeyOf(Letter) = DELETE THEN
    LDCI  0
    LLA   Letter
    CGP   ScreenOps::KEY_OF
    LDCI  Key::DELETE
    NFJ   ThenKeyOf
    UJPL  ElseKeyOf

    ThenKeyOf:
    ; IF (NOT HasCommand(LEFT)) OR Information.FEATURES.FLAGS.IS_SLOW THEN
    LDCI  0
    LDCI  ScreenCommand::LEFT
    CGP   ScreenOps::HAS_COMMAND
    LNOT
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES + ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::IS_SLOW_WIDTH
    LDCI  FeatureFlagsBits::IS_SLOW_BIT
    LDP
    LOR
    FJPL  ElseHasCommand

    ; WriteString(Files.1, '<DEL', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   DelText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE
    UJPL  EndHasCommand

    ElseHasCommand:
    ; FOR Index := Place^ - 1 DOWNTO 1 DO
    LDL   Place
    IND   0
    DECI
    LDCI  1
    STL   Last
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Last
    GEQI
    FJPL  EndIndex

    ; IF Text^[Index] >= ' ' THEN
    LDL   Text
    LDL   Index
    LDB
    LDCI  ' '
    GEQI
    FJPL  EndText

    ; WriteString(Files.1, BackAndErase, 0)
    LDE   KERNEL, KernelData::Files + 1
    LAO   ScreenOpsData::BackAndErase
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndText:
    ; The next one.
    LDL   Index
    DECI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; IF HasCommand(ERASE_LINE) THEN
    LDCI  0
    LDCI  ScreenCommand::ERASE_LINE
    CGP   ScreenOps::HAS_COMMAND
    FJPL  EndHasCommand

    ; EraseLine(-32767, -32767)
    LDCI  32767
    NGI
    LDCI  32767
    NGI
    CGP   ScreenOps::ERASE_LINE

    EndHasCommand:
    ; Step := 1 - Place^
    LDCI  1
    LDL   Place
    IND   0
    SBI
    STL   Step

    ; Result := TRUE
    LDCI  1
    STL   Result
    UJPL  EndKeyOf

    ElseKeyOf:
    ; IF KeyOf(Letter) IN [BACKSPACE, LEFT] THEN
    LDCI  0
    LLA   Letter
    CGP   ScreenOps::KEY_OF
    LDCI  257
    LDCI  1
    INN
    FJPL  EndKeyOf

    ; Result := TRUE
    LDCI  1
    STL   Result

    ; IF Place^ > 1 THEN
    LDL   Place
    IND   0
    LDCI  1
    LEQI
    FJP   ThenPlace
    UJPL  ElsePlace

    ThenPlace:
    ; Step := -1
    LDCI  1
    NGI
    STL   Step

    ; IF NOT HasCommand(LEFT) THEN
    LDCI  0
    LDCI  ScreenCommand::LEFT
    CGP   ScreenOps::HAS_COMMAND
    FJP   ThenHasCommand
    UJPL  ElseHasCommand2

    ThenHasCommand:
    ; IF Letter < ' ' THEN
    LDL   Letter
    LDCI  ' '
    GEQI
    FJP   ThenLetter
    UJPL  ElseLetter

    ThenLetter:
    ; WriteCharacter(Files.1, '_', 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  '_'
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER
    UJPL  EndLetter

    ElseLetter:
    ; WriteCharacter(Files.1, Letter, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Letter
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    EndLetter:
    UJPL  EndHasCommand2

    ElseHasCommand2:
    ; IF Text^[Place^ - 1] >= ' ' THEN
    LDL   Text
    LDL   Place
    IND   0
    DECI
    LDB
    LDCI  ' '
    GEQI
    FJPL  EndHasCommand2

    ; GoLeft
    CGP   ScreenOps::GO_LEFT

    ; WriteCharacter(Files.1, ' ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  ' '
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; GoLeft
    CGP   ScreenOps::GO_LEFT

    EndHasCommand2:
    UJPL  EndKeyOf

    ElsePlace:
    ; Step := 0
    LDCI  0
    STL   Step

    EndKeyOf:
    ; Place^ := Place^ + Step
    LDL   Place
    LDL   Place
    IND   0
    LDL   Step
    ADI
    STO

    ; Left^ := Left^ - Step
    LDL   Left
    LDL   Left
    IND   0
    LDL   Step
    SBI
    STO

    Exit:
    RPU   8
.endproc

;; Asks for a blank, and waits for it.
.proc WaitForSpace
    ; FUNCTION WaitForSpace(Clear: BOOLEAN): BOOLEAN
    Clear = 2   ; BOOLEAN: whether to forget the keys that were typed before
    Result = 3  ; BOOLEAN: whether the user typed the escape key instead
    Letter = 1  ; CHAR: the key

    ProcedureHeader Exit, 1

    ; IF Clear THEN
    LDL   Clear
    FJPL  EndClear

    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    EndClear:
    ; KeyboardFile^.STATE := NEEDS_CHARACTER
    LDE   KERNEL, KernelData::KeyboardFile
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    ; WriteString(Files.1, 'Type <space>', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   TypeSpaceText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; IF NOT Shared^.MISCELLANEOUS.IS_SLOW THEN
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::IS_SLOW_WIDTH
    LDCI  MiscellaneousFlagsBits::IS_SLOW_BIT
    LDP
    FJP   ThenIsSlow
    UJPL  EndIsSlow

    ThenIsSlow:
    ; WriteString(Files.1, ' to continue', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   ToContinueText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndIsSlow:
    ; ReadCharacter(Files.2, Letter)
    LDE   KERNEL, KernelData::Files + 2
    LLA   Letter
    CXG   PASCALIO, PascalIo::READ_CHARACTER

    ; UNTIL Letter IN [Shared^.KEYS.WORD7.ESCAPE, ' ']
    LDL   Letter
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD7
    LDCI  KeyWord7Bits::ESCAPE_WIDTH
    LDCI  KeyWord7Bits::ESCAPE_BIT
    LDP
    DUP1
    SRS
    LDC   WaitForSpaceSet, 3
    LDCI  3
    UNI
    INN
    FJPL  EndIsSlow

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; Result := Letter <> ' '
    LDL   Letter
    LDCI  ' '
    NEQI
    STL   Result

    Exit:
    RPU   2
.endproc

    .byte $06                  ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <ScreenOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A set of <GetCharacter>.
GetCharacterSet:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A text of <Ask>.
AskText:
    String ":"

;; A text of <Ask>.
AskText2:
    String "]"

;; A text of <Ask>.
AskText3:
    String "? ", $20

;; A set of <Ask>.
AskSet:
    .dbyt $0000, $0000, $0000, $8000

;; A text of <CheckCharacter>.
DelText:
    String "<DEL", $4C

;; A text of <WaitForSpace>.
TypeSpaceText:
    String "Type <space>", $3E

;; A text of <WaitForSpace>.
ToContinueText:
    String " to continue", $65

;; A set of <WaitForSpace>.
WaitForSpaceSet:
    .dbyt $0000, $0000, $0001

;; The procedure dictionary of <ScreenOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (NextPlace + 2 - SegmentStart) / 2 ; 30
    .dbyt (WritePart + 2 - SegmentStart) / 2 ; 29
    .dbyt (CanMove + 2 - SegmentStart) / 2   ; 28
    .dbyt (HasToWrite + 2 - SegmentStart) / 2 ; 27
    .dbyt (SendCommand + 2 - SegmentStart) / 2 ; 26
    .dbyt (Limit + 2 - SegmentStart) / 2     ; 25
    .dbyt (SetUp + 2 - SegmentStart) / 2     ; 24
    .dbyt (WaitForSpace + 2 - SegmentStart) / 2 ; 23
    .dbyt (CheckCharacter + 2 - SegmentStart) / 2 ; 22
    .dbyt (Ask + 2 - SegmentStart) / 2       ; 21
    .dbyt (KeyOf + 2 - SegmentStart) / 2     ; 20
    .dbyt (HasKey + 2 - SegmentStart) / 2    ; 19
    .dbyt (HasCommand + 2 - SegmentStart) / 2 ; 18
    .dbyt (RowNow + 2 - SegmentStart) / 2    ; 17
    .dbyt (ColumnNow + 2 - SegmentStart) / 2 ; 16
    .dbyt (DeleteLine + 2 - SegmentStart) / 2 ; 15
    .dbyt (MoveTo + 2 - SegmentStart) / 2    ; 14
    .dbyt (EraseScreen + 2 - SegmentStart) / 2 ; 13
    .dbyt (GoHome + 2 - SegmentStart) / 2    ; 12
    .dbyt (ClearLine + 2 - SegmentStart) / 2 ; 11
    .dbyt (ClearScreen + 2 - SegmentStart) / 2 ; 10
    .dbyt (GetCharacter + 2 - SegmentStart) / 2 ; 9
    .dbyt (GoDown + 2 - SegmentStart) / 2    ; 8
    .dbyt (GoUp + 2 - SegmentStart) / 2      ; 7
    .dbyt (GoRight + 2 - SegmentStart) / 2   ; 6
    .dbyt (GoLeft + 2 - SegmentStart) / 2    ; 5
    .dbyt (EraseLine + 2 - SegmentStart) / 2 ; 4
    .dbyt (ExchangeWindow + 2 - SegmentStart) / 2 ; 3
    .dbyt (ExchangeInformation + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 30

;; Where <ScreenOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <ScreenOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "GOTOXY  ", 7, 0
    SegmentReference "PASCALIO", 6, 0
    SegmentReference "EXTRAIO ", 5, 0
    SegmentReference "STRINGOP", 4, 0
    SegmentReference "        ", 0, 0

.endscope

;; SEGSCINI: the start of <ScreenOpsCode>.
.scope ScreenStartCode

.using ScreenOpsSegments

;; Where <ScreenStartCode> starts.
SegmentStart:
    SegmentHeader "SEGSCINI", SegmentStart, 0, 0

;; The variables of <Main>, which procedures inside it use too.
.scope MainFrame

;; CHAR: the character
Letter = 1

;; ^<Syscom>: <KernelData::Shared>
Shared = 2

;; WORD: not used
Unused = 3

;; WORD: a record in use
Temp1 = 4

;; WORD: a record in use, or the last value of a loop
Temp2 = 5

;; WORD: a record in use, or a text in work
Temp3 = 6

;; WORD: the end of <Temp3>, which no text gets to
Unused2 = 11

.endscope

;; Puts a screen command's character among the special ones, if it needs no lead-in.
.proc NoteCommand
    ; PROCEDURE NoteCommand(Command: ScreenCommand)
    Command = 1  ; ScreenCommand: the command

    ProcedureHeader Exit, 0

    ; IF NOT Commands.PREFIXED[Command] THEN
    LAO   ScreenOpsData::Commands
    INC   ScreenTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDP
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Information.SPECIAL := Information.SPECIAL + [Commands.CHARACTERS[Command]]
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LDM   16
    LDCI  16
    LAO   ScreenOpsData::Commands
    INC   ScreenTable::CHARACTERS
    LDL   Command
    LDB
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    Exit:
    RPU   1
.endproc

    .byte $00, $00             ; not used

;; Sets a screen command's character.
.proc SetCommand
    ; PROCEDURE SetCommand(Letter: CHAR; IsPrefixed: BOOLEAN; Command: ScreenCommand)
    Letter = 3      ; CHAR: the character
    IsPrefixed = 2  ; BOOLEAN: whether it comes after the lead-in
    Command = 1     ; ScreenCommand: the command

    ProcedureHeader Exit, 0

    ; Commands.CHARACTERS[Command] := Letter
    LAO   ScreenOpsData::Commands
    INC   ScreenTable::CHARACTERS
    LDL   Command
    LDL   Letter
    STB

    ; Commands.PREFIXED[Command] := IsPrefixed
    LAO   ScreenOpsData::Commands
    INC   ScreenTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDL   IsPrefixed
    STP

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Sets a screen command from <ScreenControl>.
.proc TakeCommand
    ; PROCEDURE TakeCommand(Letter: CHAR; Bit: INTEGER; Command: ScreenCommand)
    Letter = 3   ; CHAR: the character
    Bit = 2      ; INTEGER: its place in ScreenControl::PREFIXED
    Command = 1  ; ScreenCommand: the command

    ProcedureHeader Exit, 0

    ; SetCommand(Letter, Shared^.SCREEN.PREFIXED[Bit], Command)
    LDL   Letter
    LOD   1, MainFrame::Shared
    INC   Syscom::SCREEN + ScreenControl::PREFIXED
    LDL   Bit
    IXP   16, 1
    LDP
    LDL   Command
    CIP   1, ScreenStart::SET_COMMAND

    ; NoteCommand(Command)
    LDL   Command
    CIP   1, ScreenStart::NOTE_COMMAND

    Exit:
    RPU   3
.endproc

;; Puts a key's character among the special ones, if it needs no lead-in.
.proc NoteKey
    ; PROCEDURE NoteKey(Command: Key)
    Command = 1  ; Key: its command

    ProcedureHeader Exit, 0

    ; IF NOT Keys.PREFIXED[Command] THEN
    LAO   ScreenOpsData::Keys
    INC   KeyTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDP
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Information.SPECIAL := Information.SPECIAL + [Keys.CHARACTERS[Command]]
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LDM   16
    LDCI  16
    LAO   ScreenOpsData::Keys
    INC   KeyTable::CHARACTERS
    LDL   Command
    LDB
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    Exit:
    RPU   1
.endproc

    .byte $00, $00             ; not used

;; Sets a key's command.
.proc SetKey
    ; PROCEDURE SetKey(Letter: CHAR; IsPrefixed: BOOLEAN; Command: Key)
    Letter = 3      ; CHAR: its character
    IsPrefixed = 2  ; BOOLEAN: whether it comes after the lead-in
    Command = 1     ; Key: its command

    ProcedureHeader Exit, 0

    ; KeysOf[Letter] := Command
    LAO   ScreenOpsData::KeysOf
    LDL   Letter
    IXP   4, 4
    LDL   Command
    STP

    ; Keys.CHARACTERS[Command] := Letter
    LAO   ScreenOpsData::Keys
    INC   KeyTable::CHARACTERS
    LDL   Command
    LDL   Letter
    STB

    ; Keys.PREFIXED[Command] := IsPrefixed
    LAO   ScreenOpsData::Keys
    INC   KeyTable::PREFIXED
    LDL   Command
    IXP   16, 1
    LDL   IsPrefixed
    STP

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Sets a key from <KeyControl>.
.proc TakeKey
    ; PROCEDURE TakeKey(Letter: CHAR; Bit: INTEGER; Command: Key)
    Letter = 3   ; CHAR: its character
    Bit = 2      ; INTEGER: its place in KeyControl::PREFIXED
    Command = 1  ; Key: its command

    ProcedureHeader Exit, 0

    ; SetKey(Letter, Shared^.KEYS.PREFIXED[Bit], Command)
    LDL   Letter
    LOD   1, MainFrame::Shared
    INC   Syscom::KEYS + KeyControl::PREFIXED
    LDL   Bit
    IXP   16, 1
    LDP
    LDL   Command
    CIP   1, ScreenStart::SET_KEY

    ; NoteKey(Command)
    LDL   Command
    CIP   1, ScreenStart::NOTE_KEY

    Exit:
    RPU   3
.endproc

;; Sets the variables of <ScreenOpsCode> from <Syscom>.
.proc Main
    ; PROCEDURE Main
    .using MainFrame

    ProcedureHeader Exit, 11

    ; MOVELEFT(Shared, 0, Shared, 0, 2)
    LAE   KERNEL, KernelData::Shared
    LDCI  0
    LLA   Shared
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT

    ; Temp1 := Shared
    LDL   Shared
    STL   Temp1

    ; FOR Letter := NUL TO 255 DO
    LDCI  Character::NUL
    LDCI  255
    STL   Temp2
    STL   Letter

    WhileLetter:
    LDL   Letter
    LDL   Temp2
    LEQI
    FJPL  EndLetter

    ; KeysOf[Letter] := NONE
    LAO   ScreenOpsData::KeysOf
    LDL   Letter
    IXP   4, 4
    LDCI  Key::NONE
    STP

    ; The next one.
    LDL   Letter
    INCI
    STL   Letter
    UJPL  WhileLetter

    EndLetter:
    ; Keys.LEAD_IN := Temp1^.KEYS.WORD8.LEAD_IN
    LAO   ScreenOpsData::Keys
    LDL   Temp1
    INC   Syscom::KEYS + KeyControl::WORD8
    LDCI  KeyWord8Bits::LEAD_IN_WIDTH
    LDCI  KeyWord8Bits::LEAD_IN_BIT
    LDP
    STO

    ; Commands.LEAD_IN := Temp1^.SCREEN.WORD0.LEAD_IN
    LAO   ScreenOpsData::Commands
    LDL   Temp1
    INC   Syscom::SCREEN
    LDCI  ScreenWord0Bits::LEAD_IN_WIDTH
    LDCI  ScreenWord0Bits::LEAD_IN_BIT
    LDP
    STO

    ; Information.DATE := Today
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::DATE
    LAE   KERNEL, KernelData::Today
    MOV   0, .sizeof(Date)

    ; Temp2 := @Temp1^.MISCELLANEOUS
    LDL   Temp1
    INC   Syscom::MISCELLANEOUS
    STL   Temp2

    ; Temp3 := @Information.FEATURES
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    STL   Temp3

    ; Temp3^.SIZE.LAST_ROW := Temp1^.KEYS.HEIGHT - 1
    LDL   Temp3
    LDCI  ScreenSizeBits::LAST_ROW_WIDTH
    LDCI  ScreenSizeBits::LAST_ROW_BIT
    LDL   Temp1
    IND   Syscom::KEYS
    DECI
    STP

    ; Temp3^.SIZE.LAST_COLUMN := Temp1^.KEYS.WIDTH - 1
    LDL   Temp3
    LDCI  ScreenSizeBits::LAST_COLUMN_WIDTH
    LDCI  ScreenSizeBits::LAST_COLUMN_BIT
    LDL   Temp1
    IND   Syscom::KEYS + KeyControl::WIDTH
    DECI
    STP

    ; Temp3^.FLAGS.FLAG1 := TRUE
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::FLAG1_WIDTH
    LDCI  FeatureFlagsBits::FLAG1_BIT
    LDCI  1
    STP

    ; Temp3^.FLAGS.FLAG0 := FALSE
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::FLAG0_WIDTH
    LDCI  FeatureFlagsBits::FLAG0_BIT
    LDCI  0
    STP

    ; Temp3^.FLAGS.IS_SLOW := Temp2^.IS_SLOW
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::IS_SLOW_WIDTH
    LDCI  FeatureFlagsBits::IS_SLOW_BIT
    LDL   Temp2
    LDCI  MiscellaneousFlagsBits::IS_SLOW_WIDTH
    LDCI  MiscellaneousFlagsBits::IS_SLOW_BIT
    LDP
    STP

    ; Temp3^.FLAGS.HAS_CURSOR := Temp2^.HAS_CURSOR
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_CURSOR_WIDTH
    LDCI  FeatureFlagsBits::HAS_CURSOR_BIT
    LDL   Temp2
    LDCI  MiscellaneousFlagsBits::HAS_CURSOR_WIDTH
    LDCI  MiscellaneousFlagsBits::HAS_CURSOR_BIT
    LDP
    STP

    ; Temp3^.FLAGS.HAS_LOWER_CASE := Temp2^.HAS_LOWER_CASE
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::HAS_LOWER_CASE_WIDTH
    LDCI  FeatureFlagsBits::HAS_LOWER_CASE_BIT
    LDL   Temp2
    LDCI  MiscellaneousFlagsBits::HAS_LOWER_CASE_WIDTH
    LDCI  MiscellaneousFlagsBits::HAS_LOWER_CASE_BIT
    LDP
    STP

    ; Temp3^.FLAGS.FLAG5 := TRUE
    LDL   Temp3
    INC   ScreenFeatures::FLAGS
    LDCI  FeatureFlagsBits::FLAG5_WIDTH
    LDCI  FeatureFlagsBits::FLAG5_BIT
    LDCI  1
    STP

    ; Information.SPECIAL := [16, Temp1^.KEYS.WORD8.LEAD_IN, Temp1^.SCREEN.WORD0.LEAD_IN, 10, 17]
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LDCI  16
    DUP1
    SRS
    LDL   Temp1
    INC   Syscom::KEYS + KeyControl::WORD8
    LDCI  KeyWord8Bits::LEAD_IN_WIDTH
    LDCI  KeyWord8Bits::LEAD_IN_BIT
    LDP
    DUP1
    SRS
    UNI
    LDL   Temp1
    INC   Syscom::SCREEN
    LDCI  ScreenWord0Bits::LEAD_IN_WIDTH
    LDCI  ScreenWord0Bits::LEAD_IN_BIT
    LDP
    DUP1
    SRS
    UNI
    LDCI  10
    DUP1
    SRS
    UNI
    LDCI  17
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    ; Temp2 := @Temp1^.SCREEN
    LDL   Temp1
    INC   Syscom::SCREEN
    STL   Temp2

    ; TakeCommand(Temp2^.WORD0.HOME, 4, HOME)
    LDL   Temp2
    LDCI  ScreenWord0Bits::HOME_WIDTH
    LDCI  ScreenWord0Bits::HOME_BIT
    LDP
    LDCI  4
    LDCI  ScreenCommand::HOME
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD1.ERASE_SCREEN, 3, ERASE_SCREEN)
    LDL   Temp2
    INC   ScreenControl::WORD1
    LDCI  ScreenWord1Bits::ERASE_SCREEN_WIDTH
    LDCI  ScreenWord1Bits::ERASE_SCREEN_BIT
    LDP
    LDCI  3
    LDCI  ScreenCommand::ERASE_SCREEN
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD1.ERASE_LINE, 2, ERASE_LINE)
    LDL   Temp2
    INC   ScreenControl::WORD1
    LDCI  ScreenWord1Bits::ERASE_LINE_WIDTH
    LDCI  ScreenWord1Bits::ERASE_LINE_BIT
    LDP
    LDCI  2
    LDCI  ScreenCommand::ERASE_LINE
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD4.CLEAR_LINE, 7, CLEAR_LINE)
    LDL   Temp2
    INC   ScreenControl::WORD4
    LDCI  ScreenWord4Bits::CLEAR_LINE_WIDTH
    LDCI  ScreenWord4Bits::CLEAR_LINE_BIT
    LDP
    LDCI  7
    LDCI  ScreenCommand::CLEAR_LINE
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD4.CLEAR_SCREEN, 6, CLEAR_SCREEN)
    LDL   Temp2
    INC   ScreenControl::WORD4
    LDCI  ScreenWord4Bits::CLEAR_SCREEN_WIDTH
    LDCI  ScreenWord4Bits::CLEAR_SCREEN_BIT
    LDP
    LDCI  6
    LDCI  ScreenCommand::CLEAR_SCREEN
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD2.UP, 0, UP)
    LDL   Temp2
    INC   ScreenControl::WORD2
    LDCI  ScreenWord2Bits::UP_WIDTH
    LDCI  ScreenWord2Bits::UP_BIT
    LDP
    LDCI  0
    LDCI  ScreenCommand::UP
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD3.LEFT, 5, LEFT)
    LDL   Temp2
    INC   ScreenControl::WORD3
    LDCI  ScreenWord3Bits::LEFT_WIDTH
    LDCI  ScreenWord3Bits::LEFT_BIT
    LDP
    LDCI  5
    LDCI  ScreenCommand::LEFT
    CLP   ScreenStart::TAKE_COMMAND

    ; TakeCommand(Temp2^.WORD2.RIGHT, 1, RIGHT)
    LDL   Temp2
    INC   ScreenControl::WORD2
    LDCI  ScreenWord2Bits::RIGHT_WIDTH
    LDCI  ScreenWord2Bits::RIGHT_BIT
    LDP
    LDCI  1
    LDCI  ScreenCommand::RIGHT
    CLP   ScreenStart::TAKE_COMMAND

    ; SetCommand(LINE_FEED, FALSE, DOWN)
    LDCI  Character::LINE_FEED
    LDCI  0
    LDCI  ScreenCommand::DOWN
    CLP   ScreenStart::SET_COMMAND

    ; Temp2 := @Temp1^.KEYS
    LDL   Temp1
    INC   Syscom::KEYS
    STL   Temp2

    ; TakeKey(Temp2^.WORD6.BACKSPACE, 11, BACKSPACE)
    LDL   Temp2
    INC   KeyControl::WORD6
    LDCI  KeyWord6Bits::BACKSPACE_WIDTH
    LDCI  KeyWord6Bits::BACKSPACE_BIT
    LDP
    LDCI  11
    LDCI  Key::BACKSPACE
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD4.END_OF_FILE, 8, EOF)
    LDL   Temp2
    INC   KeyControl::WORD4
    LDCI  KeyWord4Bits::END_OF_FILE_WIDTH
    LDCI  KeyWord4Bits::END_OF_FILE_BIT
    LDP
    LDCI  8
    LDCI  Key::EOF
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD8.ETX, 12, ETX)
    LDL   Temp2
    INC   KeyControl::WORD8
    LDCI  KeyWord8Bits::ETX_WIDTH
    LDCI  KeyWord8Bits::ETX_BIT
    LDP
    LDCI  12
    LDCI  Key::ETX
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD7.ESCAPE, 9, ESCAPE)
    LDL   Temp2
    INC   KeyControl::WORD7
    LDCI  KeyWord7Bits::ESCAPE_WIDTH
    LDCI  KeyWord7Bits::ESCAPE_BIT
    LDP
    LDCI  9
    LDCI  Key::ESCAPE
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD7.DELETE, 10, DELETE)
    LDL   Temp2
    INC   KeyControl::WORD7
    LDCI  KeyWord7Bits::DELETE_WIDTH
    LDCI  KeyWord7Bits::DELETE_BIT
    LDP
    LDCI  10
    LDCI  Key::DELETE
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD2.UP, 2, UP)
    LDL   Temp2
    INC   KeyControl::WORD2
    LDCI  KeyWord2Bits::UP_WIDTH
    LDCI  KeyWord2Bits::UP_BIT
    LDP
    LDCI  2
    LDCI  Key::UP
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD2.DOWN, 3, DOWN)
    LDL   Temp2
    INC   KeyControl::WORD2
    LDCI  KeyWord2Bits::DOWN_WIDTH
    LDCI  KeyWord2Bits::DOWN_BIT
    LDP
    LDCI  3
    LDCI  Key::DOWN
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD3.LEFT, 1, LEFT)
    LDL   Temp2
    INC   KeyControl::WORD3
    LDCI  KeyWord3Bits::LEFT_WIDTH
    LDCI  KeyWord3Bits::LEFT_BIT
    LDP
    LDCI  1
    LDCI  Key::LEFT
    CLP   ScreenStart::TAKE_KEY

    ; TakeKey(Temp2^.WORD3.RIGHT, 0, RIGHT)
    LDL   Temp2
    INC   KeyControl::WORD3
    LDCI  KeyWord3Bits::RIGHT_WIDTH
    LDCI  KeyWord3Bits::RIGHT_BIT
    LDP
    LDCI  0
    LDCI  Key::RIGHT
    CLP   ScreenStart::TAKE_KEY

    ; SetKey(17, FALSE, DC1)
    LDCI  17
    LDCI  0
    LDCI  Key::DC1
    CLP   ScreenStart::SET_KEY

    ; IF Keys.CHARACTERS[3] = NUL THEN
    LAO   ScreenOpsData::Keys
    INC   KeyTable::CHARACTERS
    LDCI  3
    LDB
    LDCI  Character::NUL
    NFJ   ThenCharacters
    UJPL  EndCharacters

    ThenCharacters:
    ; SetKey(3, FALSE, ETX)
    LDCI  3
    LDCI  0
    LDCI  Key::ETX
    CLP   ScreenStart::SET_KEY

    EndCharacters:
    ; Temp2 := @Commands
    LAO   ScreenOpsData::Commands
    STL   Temp2

    ; BackAndErase := '  '
    LAO   ScreenOpsData::BackAndErase
    LCO   MainText
    ASTR  1, 5

    ; IF Temp2^.PREFIXED[7] THEN
    LDL   Temp2
    INC   ScreenTable::PREFIXED
    LDCI  7
    IXP   16, 1
    LDP
    FJPL  ElsePrefixed

    ; BackAndErase[1] := Temp2^.LEAD_IN
    LAO   ScreenOpsData::BackAndErase
    LDCI  1
    LDL   Temp2
    IND   ScreenTable::LEAD_IN
    STB
    UJPL  EndPrefixed

    ElsePrefixed:
    ; BackAndErase[1] := NUL
    LAO   ScreenOpsData::BackAndErase
    LDCI  1
    LDCI  Character::NUL
    STB

    EndPrefixed:
    ; BackAndErase[2] := Temp2^.CHARACTERS[7]
    LAO   ScreenOpsData::BackAndErase
    LDCI  2
    LDL   Temp2
    INC   ScreenTable::CHARACTERS
    LDCI  7
    LDB
    STB

    ; IF Temp2^.CHARACTERS[2] = NUL THEN
    LDL   Temp2
    INC   ScreenTable::CHARACTERS
    LDCI  2
    LDB
    LDCI  Character::NUL
    NFJ   ThenCharacters2
    UJPL  EndCharacters2

    ThenCharacters2:
    ; Temp3 := 0
    ; Concatenate(Temp3, BackAndErase, 5)
    ; Concatenate(Temp3, ' ', 6)
    ; Concatenate(Temp3, BackAndErase, 11)
    ; BackAndErase := Temp3
    LAO   ScreenOpsData::BackAndErase
    LDCI  0
    STL   Temp3
    LLA   Temp3
    LAO   ScreenOpsData::BackAndErase
    LDCN
    LDCI  5
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp3
    LCO   MainText2
    LDCI  Register::REC
    LPR
    LDCI  6
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp3
    LAO   ScreenOpsData::BackAndErase
    LDCN
    LDCI  11
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp3
    ASTR  0, 5

    EndCharacters2:
    ; Information.SPECIAL := Information.SPECIAL - [13]
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::SPECIAL
    LDM   16
    LDCI  16
    LDCI  13
    DUP1
    SRS
    DIF
    ADJ   16
    STM   16

    ; Blanks[0] := BLANKS
    LAO   ScreenOpsData::Blanks
    LDCI  0
    LDCI  Character::BLANKS
    STB

    ; FILLCHAR(Fill, 0, 12, 0)
    LAO   ScreenOpsData::Fill
    LDCI  0
    LDCI  12
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    ; LENGTH(Fill) := Temp1^.SCREEN.WORD3.FILL_COUNT
    LAO   ScreenOpsData::Fill
    LDCI  0
    LDL   Temp1
    INC   Syscom::SCREEN + ScreenControl::WORD3
    LDCI  ScreenWord3Bits::FILL_COUNT_WIDTH
    LDCI  ScreenWord3Bits::FILL_COUNT_BIT
    LDP
    STB

    ; IF LENGTH(Fill) > 11 THEN
    LAO   ScreenOpsData::Fill
    LDCI  0
    LDB
    LDCI  11
    LEQI
    FJP   ThenLength
    UJPL  EndLength

    ThenLength:
    ; LENGTH(Fill) := 11
    LAO   ScreenOpsData::Fill
    LDCI  0
    LDCI  11
    STB

    EndLength:
    ; Temp1 := @Whole
    LAO   ScreenOpsData::Whole
    STL   Temp1

    ; Temp1^.TOP := 0
    LDL   Temp1
    INC   Window::TOP
    LDCI  0
    STO

    ; Temp1^.LEFT := 0
    LDL   Temp1
    INC   Window::LEFT
    LDCI  0
    STO

    ; Temp1^.LAST_ROW := Information.FEATURES.SIZE.LAST_ROW
    LDL   Temp1
    INC   Window::LAST_ROW
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    LDCI  ScreenSizeBits::LAST_ROW_WIDTH
    LDCI  ScreenSizeBits::LAST_ROW_BIT
    LDP
    STO

    ; Temp1^.LAST_COLUMN := Information.FEATURES.SIZE.LAST_COLUMN
    LDL   Temp1
    INC   Window::LAST_COLUMN
    LAO   ScreenOpsData::Information
    INC   ScreenInformation::FEATURES
    LDCI  ScreenSizeBits::LAST_COLUMN_WIDTH
    LDCI  ScreenSizeBits::LAST_COLUMN_BIT
    LDP
    STO

    ; Temp1^.COLUMN := 0
    LDL   Temp1
    INC   Window::COLUMN
    LDCI  0
    STO

    ; Temp1^.ROW := 0
    LDL   Temp1
    LDCI  0
    STO

    ; Now := Whole
    LAO   ScreenOpsData::Now
    LAO   ScreenOpsData::Whole
    MOV   0, .sizeof(Window)

    ; MoveTo(0, 0)
    LDCI  0
    LDCI  0
    CXG   SCREENOP, ScreenOps::MOVE_TO

    Exit:
    RPU   11
.endproc

    .byte $00, $00             ; not used

;; The constants of <ScreenStartCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <Main>.
MainText:
    String "  ", $20

;; A text of <Main>.
MainText2:
    String " "

;; The procedure dictionary of <ScreenStartCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (TakeKey + 2 - SegmentStart) / 2   ; 7
    .dbyt (SetKey + 2 - SegmentStart) / 2    ; 6
    .dbyt (NoteKey + 2 - SegmentStart) / 2   ; 5
    .dbyt (TakeCommand + 2 - SegmentStart) / 2 ; 4
    .dbyt (SetCommand + 2 - SegmentStart) / 2 ; 3
    .dbyt (NoteCommand + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 7

;; Where <ScreenStartCode> ends, without the list of the segments that it uses.
SegmentEnd:

.endscope

;; CONCURRE: starts and ends tasks.
.scope ConcurrencyCode

.using ConcurrencySegments

;; Where <ConcurrencyCode> starts.
SegmentStart:
    SegmentHeader "CONCURRE", SegmentStart, 0, 0

;; START: starts a process as a task. The caller goes on where the call returns, and the task three bytes later.
.proc StartProcess
    ; PROCEDURE StartProcess(Process: ^^Tib; StackWords: INTEGER; Priority: INTEGER; Ready: ^Semaphore)
    Process = 13     ; ^^Tib: gets the task, unless it is NIL
    StackWords = 12  ; INTEGER: the words of its stack
    Priority = 11    ; INTEGER: its priority
    Ready = 10       ; ^Semaphore: the task signals it when it has its parameters
    Caller = 1       ; ^Tib: the current task
    New = 2          ; ^Tib: the new one
    Own = 3          ; ^Mscw: this procedure's record
    Start = 4        ; Semaphore: the semaphore that starts the task
    Pointer = 6      ; ^^Tib: the same as Process
    Task = 7         ; ^Tib: the new task
    Info = 8         ; ^Tib: the new task
    Record = 9       ; ^Mscw: this procedure's record

    ProcedureHeader Exit, 9

    ; Caller := REGISTER(TASK)
    LLA   Caller
    LDCI  1
    NGI
    LPR
    STO

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; IF NOT Caller^.IS_MAIN THEN
    LDL   Caller
    IND   Tib::IS_MAIN
    FJP   ThenIsMain
    UJPL  EndIsMain

    ThenIsMain:
    ; ExecError(NIL, 0, SYSTEM_ERROR)
    LDCN
    LDCI  0
    LDCI  ExecutionError::SYSTEM_ERROR
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndIsMain:
    ; New(New, 14)
    LLA   New
    LDCI  14
    CXG   HEAPOPS, HeapOps::NEW

    ; New^ := Caller^
    LDL   New
    LDL   Caller
    MOV   0, .sizeof(Tib)

    ; Task := New
    LDL   New
    STL   Task

    ; Info := Task
    LDL   Task
    STL   Info

    ; Record := Own
    LDL   Own
    STL   Record

    ; Info^.MARK := Record^.DYNAMIC_LINK
    LDL   Info
    INC   Tib::MARK
    LDL   Record
    IND   Mscw::DYNAMIC_LINK
    STO

    ; Info^.IPC := Record^.IPC + 3
    LDL   Info
    INC   Tib::IPC
    LDL   Record
    IND   Mscw::IPC
    LDCI  3
    ADI
    STO

    ; Info^.REC := Record^.REC
    LDL   Info
    INC   Tib::REC
    LDL   Record
    IND   Mscw::REC
    STO

    ; IF NewWords(Info^.STACK_LOW, StackWords) <> StackWords THEN
    LDCI  0
    LDL   Info
    INC   Tib::STACK_LOW
    LDL   StackWords
    CXG   EXTRAHEA, ExtraHeap::NEW_WORDS
    LDL   StackWords
    EFJ   ThenNewWords
    UJPL  EndNewWords

    ThenNewWords:
    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndNewWords:
    ; Info^.STACK_HIGH := Above(Info^.STACK_LOW, StackWords)
    LDL   Info
    INC   Tib::STACK_HIGH
    LDCI  0
    LDL   Info
    INC   Tib::STACK_LOW
    LDL   StackWords
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; Info^.STACK := Info^.STACK_HIGH
    LDL   Info
    INC   Tib::STACK
    LDL   Info
    INC   Tib::STACK_HIGH
    MOV   0, 1

    ; IF (Priority >= 0) AND (Priority <= 255) THEN
    LDL   Priority
    LDCI  0
    GEQI
    LDL   Priority
    LDCI  255
    LEQI
    LAND
    FJPL  EndPriority

    ; Info^.PRIORITY.LEVEL := Priority
    LDL   Info
    INC   Tib::PRIORITY
    LDCI  PriorityWordBits::LEVEL_WIDTH
    LDCI  PriorityWordBits::LEVEL_BIT
    LDL   Priority
    STP

    EndPriority:
    ; Task^.IS_MAIN := FALSE
    LDL   Task
    INC   Tib::IS_MAIN
    LDCI  0
    STO

    ; Task^.STARTER := Info^.MARK
    LDL   Task
    INC   Tib::STARTER
    LDL   Info
    IND   Tib::MARK
    STO

    ; Info^.MACHINE := 0
    LDL   Info
    INC   Tib::MACHINE
    LDCI  0
    STO

    ; Start.COUNT := 0
    ; Start.TASKS := NIL
    LLA   Start
    DUP1
    LDCI  0
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; Start.TASKS := New
    LDL   New
    STL   Start + Semaphore::TASKS

    ; Ready^.COUNT := 0
    ; Ready^.TASKS := NIL
    LDL   Ready
    DUP1
    LDCI  0
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; WAIT(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    WAIT

    ; SIGNAL(Start)
    LLA   Start
    SIGNAL

    ; WAIT(Ready^)
    LDL   Ready
    WAIT

    ; Pointer := Process
    LLA   Pointer
    LDL   Process
    STO

    ; IF Pointer <> NIL THEN
    LDL   Pointer
    LDCN
    EFJ   ThenPointer
    UJPL  EndPointer

    ThenPointer:
    ; Process^ := New
    LDL   Process
    LDL   New
    STO

    EndPointer:
    ; Tasks.COUNT := Tasks.COUNT + 1
    LDE   KERNEL, KernelData::Tasks + TaskState::COUNT
    INCI
    STE   KERNEL, KernelData::Tasks + TaskState::COUNT

    ; SIGNAL(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    SIGNAL

    Exit:
    RPU   13
.endproc

;; STOP: the end of a process. It waits for ever.
.proc EndProcess
    ; PROCEDURE EndProcess
    Never = 1  ; Semaphore: nobody signals it

    ProcedureHeader Exit, 2

    ; WAIT(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    WAIT

    ; REGISTER(PRIORITY) := 254
    LDCI  Register::PRIORITY
    LDCI  254
    SPR

    ; Tasks.COUNT := Tasks.COUNT - 1
    LDE   KERNEL, KernelData::Tasks + TaskState::COUNT
    DECI
    STE   KERNEL, KernelData::Tasks + TaskState::COUNT

    ; SIGNAL(Tasks.DONE)
    LAE   KERNEL, KernelData::Tasks + TaskState::DONE
    SIGNAL

    ; SIGNAL(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    SIGNAL

    ; Never.COUNT := 0
    ; Never.TASKS := NIL
    LLA   Never
    DUP1
    LDCI  0
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; WAIT(Never)
    LLA   Never
    WAIT

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; BLK_EXIT: waits for the end of all tasks that a program started.
.proc WaitForTasks
    ; PROCEDURE WaitForTasks

    ProcedureHeader Exit, 0

    ; WAIT(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    WAIT

    WhileCount:
    ; WHILE Tasks.COUNT <> 0 DO
    LDE   KERNEL, KernelData::Tasks + TaskState::COUNT
    LDCI  0
    EFJ   ThenCount
    UJPL  EndCount

    ThenCount:
    ; SIGNAL(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    SIGNAL

    ; WAIT(Tasks.DONE)
    LAE   KERNEL, KernelData::Tasks + TaskState::DONE
    WAIT

    ; WAIT(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    WAIT
    UJPL  WhileCount

    EndCount:
    ; SIGNAL(Tasks.LOCK)
    LAE   KERNEL, KernelData::Tasks + TaskState::LOCK
    SIGNAL

    Exit:
    RPU   0
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <ConcurrencyCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <ConcurrencyCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (EndProcess + 2 - SegmentStart) / 2 ; 4
    .dbyt (StartProcess + 2 - SegmentStart) / 2 ; 3
    .dbyt (WaitForTasks + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where <ConcurrencyCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <ConcurrencyCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "EXTRAHEA", 4, 0
    SegmentReference "HEAPOPS ", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; OSUTIL: small things for the system's programs.
.scope OsUtilitiesCode

.using OsUtilitiesSegments

;; Where <OsUtilitiesCode> starts.
SegmentStart:
    SegmentHeader "OSUTIL  ", SegmentStart, 0, 0

;; The integer that a text stands for. Its characters aren't checked.
.proc ToInteger
    ; FUNCTION ToInteger(TextPlace: WORD): INTEGER
    TextPlace = 46  ; WORD: the text
    TextRec = 45    ; WORD: its segment
    Result = 47     ; INTEGER: the integer
    Place = 1       ; INTEGER: the place in the text
    Number = 2      ; INTEGER: the number without its sign
    Sign = 3        ; CHAR: the first character
    Text = 4        ; STRING[80]: the text

    ProcedureHeader Exit, 44

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   80

    ; IF LENGTH(Text) = 0 THEN
    LLA   Text
    LDCI  0
    LDB
    LDCI  0
    NFJ   ThenLength
    UJPL  ElseLength

    ThenLength:
    ; Result := 0
    LDCI  0
    STL   Result
    UJPL  Exit

    ElseLength:
    ; Place := 2
    LDCI  2
    STL   Place

    ; Sign := Text[1]
    LLA   Text
    LDCI  1
    LDB
    STL   Sign

    ; IF Text[1] IN ['+', '-'] THEN
    LLA   Text
    LDCI  1
    LDB
    LDC   ToIntegerSet, 3
    LDCI  3
    INN
    FJPL  ElseText

    ; Number := 0
    LDCI  0
    STL   Number
    UJPL  EndText

    ElseText:
    ; Number := Text[1] - '0'
    LLA   Text
    LDCI  1
    LDB
    LDCI  '0'
    SBI
    STL   Number

    EndText:
    ; WHILE Place <= LENGTH(Text) DO
    LDL   Place
    LLA   Text
    LDCI  0
    LDB
    LEQI
    FJPL  EndPlace

    ; Number := ((Number * 10) + Text[Place]) - 48
    LDL   Number
    LDCI  10
    MPI
    LLA   Text
    LDL   Place
    LDB
    ADI
    LDCI  48
    SBI
    STL   Number

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndText

    EndPlace:
    ; IF Sign = '-' THEN
    LDL   Sign
    LDCI  '-'
    NFJ   ThenSign
    UJPL  ElseSign

    ThenSign:
    ; Result := -Number
    LDL   Number
    NGI
    STL   Result
    UJPL  Exit

    ElseSign:
    ; Result := Number
    LDL   Number
    STL   Result

    Exit:
    RPU   46
.endproc

;; Makes an integer's text.
.proc FromInteger
    ; PROCEDURE FromInteger(Number: INTEGER; Text: ^STRING[10])
    Number = 7    ; INTEGER: the integer
    Text = 6      ; ^STRING[10]: gets the text
    Length = 1    ; INTEGER: its length
    Power = 2     ; INTEGER: the power of ten
    Digit = 3     ; INTEGER: the digit
    HasDigit = 4  ; BOOLEAN: there was a digit that isn't 0
    Last = 5      ; INTEGER: the last power

    ProcedureHeader Exit, 5

    ; IF Number >= 0 THEN
    LDL   Number
    LDCI  0
    GEQI
    FJPL  ElseNumber

    ; Text^ := '      '
    LDL   Text
    LCO   FromIntegerText
    ASTR  1, 80

    ; Length := 0
    LDCI  0
    STL   Length
    UJPL  EndNumber2

    ElseNumber:
    ; Number := ABS(Number)
    LDL   Number
    ABI
    STL   Number

    ; IF Number <= 0 THEN
    LDL   Number
    LDCI  0
    LEQI
    FJPL  EndNumber

    ; Text^ := '-32768'
    LDL   Text
    LCO   Text32768
    ASTR  1, 80

    ; EXIT
    UJPL  Exit

    EndNumber:
    ; Text^ := '-      '
    LDL   Text
    LCO   FromIntegerText2
    ASTR  1, 80

    ; Length := 1
    LDCI  1
    STL   Length

    EndNumber2:
    ; HasDigit := FALSE
    LDCI  0
    STL   HasDigit

    ; FOR Power := 4 DOWNTO 0 DO
    LDCI  4
    LDCI  0
    STL   Last
    STL   Power

    WhilePower:
    LDL   Power
    LDL   Last
    GEQI
    FJPL  EndPower

    ; Digit := Number DIV PowersOfTen[Power]
    LDL   Number
    LAE   KERNEL, KernelData::PowersOfTen
    LDL   Power
    IXA   1
    IND   0
    DVI
    STL   Digit

    ; HasDigit := HasDigit OR (Digit <> 0)
    LDL   HasDigit
    LDL   Digit
    LDCI  0
    NEQI
    LOR
    STL   HasDigit

    ; IF HasDigit THEN
    LDL   HasDigit
    FJPL  EndHasDigit

    ; Length := Length + 1
    LDL   Length
    INCI
    STL   Length

    ; Text^[Length] := Digit + 48
    LDL   Text
    LDL   Length
    LDL   Digit
    LDCI  48
    ADI
    STB

    EndHasDigit:
    ; Number := Number MOD PowersOfTen[Power]
    LDL   Number
    LAE   KERNEL, KernelData::PowersOfTen
    LDL   Power
    IXA   1
    IND   0
    MODI
    STL   Number

    ; The next one.
    LDL   Power
    DECI
    STL   Power
    UJPL  WhilePower

    EndPower:
    ; IF NOT HasDigit THEN
    LDL   HasDigit
    FJP   ThenHasDigit
    UJPL  ElseHasDigit

    ThenHasDigit:
    ; Text^ := '0'
    LDL   Text
    LCO   Text0
    ASTR  1, 80
    UJPL  Exit

    ElseHasDigit:
    ; LENGTH(Text^) := Length
    LDL   Text
    LDCI  0
    LDL   Length
    STB

    Exit:
    RPU   7
.endproc

    .byte $00, $01             ; not used

;; Reads an integer's characters.
.proc ReadInteger
    ; FUNCTION ReadInteger(File: ^FileInformation; Text: ^STRING[80]): BOOLEAN
    File = 47    ; ^FileInformation: the file
    Text = 46    ; ^STRING[80]: gets them
    Result = 48  ; BOOLEAN: whether there is an integer
    Place = 1    ; INTEGER: the place in the text
    Room = 2     ; INTEGER: for <ScreenOpsCode::CheckCharacter>, not set here
    IsGood = 3   ; BOOLEAN: the character belongs to it
    Letter = 4   ; CHAR: the character
    Letters = 5  ; STRING[80]: the text

    ProcedureHeader Exit, 45

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.STATE = NEEDS_CHARACTER THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    NFJ   ThenState
    UJPL  EndState

    ThenState:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT

    EndState:
    ; WHILE File^.WINDOW^[0] = ' ' DO
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    LDCI  ' '
    NFJ   ThenWindow
    UJPL  EndWindow

    ThenWindow:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT
    UJPL  EndState

    EndWindow:
    ; Place := 1
    LDCI  1
    STL   Place

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    RepeatIsGood:
    ; Letters[Place] := File^.WINDOW^[0]
    LLA   Letters
    LDL   Place
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    STB

    ; Letter := Letters[Place]
    LLA   Letters
    LDL   Place
    LDB
    STL   Letter

    ; IF File^.UNIT <> 1 THEN
    LDL   File
    IND   FileInformation::UNIT
    LDCI  1
    EFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndUnit

    ElseUnit:
    ; IF CheckCharacter(Letters, Place, Room) THEN
    LDCI  0
    LLA   Letters
    LLA   Place
    LLA   Room
    CXG   SCREENOP, ScreenOps::CHECK_CHARACTER
    FJPL  EndUnit

    ; Letter := '0'
    LDCI  '0'
    STL   Letter

    EndUnit:
    ; IF Place = 2 THEN
    LDL   Place
    LDCI  2
    NFJ   ThenPlace
    UJPL  ElsePlace

    ThenPlace:
    ; IsGood := Letter IN ['+', '-', '0'..'9']
    LDL   Letter
    LDC   ReadIntegerSet, 4
    LDCI  4
    INN
    STL   IsGood
    UJPL  EndPlace

    ElsePlace:
    ; IsGood := Letter IN Digits
    LDL   Letter
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    STL   IsGood

    EndPlace:
    ; IF IsGood THEN
    LDL   IsGood
    FJPL  EndIsGood

    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT

    EndIsGood:
    ; UNTIL NOT IsGood
    LDL   IsGood
    FJP   ThenIsGood
    UJPL  RepeatIsGood

    ThenIsGood:
    ; IF File^.STATE = NEEDS_CHARACTER THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    NFJ   ThenState2
    UJPL  EndState2

    ThenState2:
    ; File^.STATE := HAS_CHARACTER
    LDL   File
    INC   FileInformation::STATE
    LDCI  FileState::HAS_CHARACTER
    STO

    EndState2:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    ; IF ((Place = 3) AND (Letters[1] IN Digits)) OR (Place > 3) THEN
    LDL   Place
    LDCI  3
    EQUI
    LLA   Letters
    LDCI  1
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    LAND
    LDL   Place
    LDCI  3
    LEQI
    BNOT
    LOR
    FJPL  ElsePlace2

    ; LENGTH(Letters) := Place - 2
    LLA   Letters
    LDCI  0
    LDL   Place
    LDCI  2
    SBI
    STB

    ; Text^ := Letters
    LDL   Text
    LLA   Letters
    ASTR  0, 80

    ; Result := TRUE
    LDCI  1
    STL   Result
    UJPL  Exit

    ElsePlace2:
    ; IF Shared^.IO_RESULT = NO_ERROR THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; Shared^.IO_RESULT := BAD_FORMAT
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_FORMAT
    STO

    Exit:
    RPU   47
.endproc

    .byte $00                  ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <OsUtilitiesCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A set of <ToInteger>.
ToIntegerSet:
    .dbyt $0000, $0000, $2800

;; A text of <FromInteger>.
FromIntegerText:
    String "      ", $20

;; A text of <FromInteger>.
Text32768:
    String "-32768", $38

;; A text of <FromInteger>.
FromIntegerText2:
    String "-      "

;; A text of <FromInteger>.
Text0:
    String "0"

;; A set of <ReadInteger>.
ReadIntegerSet:
    .dbyt $0000, $0000, $2800, $03FF

;; The procedure dictionary of <OsUtilitiesCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (ReadInteger + 2 - SegmentStart) / 2 ; 4
    .dbyt (FromInteger + 2 - SegmentStart) / 2 ; 3
    .dbyt (ToInteger + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where <OsUtilitiesCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <OsUtilitiesCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "PASCALIO", 5, 0
    SegmentReference "EXTRAIO ", 4, 0
    SegmentReference "SCREENOP", 3, 0
    SegmentReference "        ", 0, 0

.endscope
