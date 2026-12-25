; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: what programs read and write.

;; PASCALIO: GET and PUT, and characters, integers and strings from and to files.
.scope PascalIoCode

.using PascalIoSegments

;; Where <PascalIoCode> starts.
SegmentStart:
    SegmentHeader "PASCALIO", SegmentStart, 0, 0

;; Makes a file on a disk longer, up to the next file, if it can.
.proc CannotExtend
    ; FUNCTION CannotExtend(File: ^FileInformation): BOOLEAN
    File = 9       ; ^FileInformation: the file
    Result = 10    ; BOOLEAN: whether there is no room
    Index = 1      ; INTEGER: the entry
    Unused = 2     ; WORD: not used
    IsFound = 3    ; BOOLEAN: the file is still in the directory
    End = 4        ; INTEGER: the block where the next file starts
    Directory = 5  ; ^Directory: the directory
    Info = 6       ; ^FileInformation: the file
    Header = 7     ; ^DirectoryEntry: its entry
    Entry = 8      ; ^DirectoryEntry: the entry in the directory

    ProcedureHeader Exit, 8

    ; Result := TRUE
    LDCI  1
    STL   Result

    ; Unused := 0
    LDCI  0
    STL   Unused

    ; Info := File
    LDL   File
    STL   Info

    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; IF LENGTH(Header^.TITLE) > 0 THEN
    LDL   Header
    INC   DirectoryEntry::TITLE
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    FJPL  Exit

    ; IF Info^.UNIT <> FindVolume(Info^.VOLUME, NOT TRUE, Directory) THEN
    LDL   Info
    IND   FileInformation::UNIT
    LDCI  0
    LDL   Info
    INC   FileInformation::VOLUME
    LDCI  1
    LNOT
    LLA   Directory
    CXG   FILEOPS, FileOps::FIND_VOLUME
    EFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; Shared^.IO_RESULT := LOST_VOLUME
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::LOST_VOLUME
    STO
    UJPL  Exit

    ElseUnit:
    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; Index := 1
    LDCI  1
    STL   Index

    WhileIndex:
    ; WHILE (Index <= Directory^.ENTRIES[0].FILES) AND (NOT IsFound) DO
    LDL   Index
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::FILES
    LEQI
    LDL   IsFound
    LNOT
    LAND
    FJPL  EndIndex

    ; IsFound := (Directory^.ENTRIES[Index].FIRST_BLOCK = Header^.FIRST_BLOCK) AND (Directory^.ENTRIES[Index].END_BLOCK
    ;   = Header^.END_BLOCK)
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    EQUI
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    EQUI
    LAND
    STL   IsFound

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  ElseIsFound

    ThenIsFound:
    ; Shared^.IO_RESULT := LOST_FILE
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::LOST_FILE
    STO
    UJPL  Exit

    ElseIsFound:
    ; IF Index > Directory^.ENTRIES[0].FILES THEN
    LDL   Index
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::FILES
    LEQI
    FJP   ThenIndex
    UJPL  ElseIndex

    ThenIndex:
    ; End := Directory^.ENTRIES[0].BLOCKS
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::BLOCKS
    STL   End
    UJPL  EndIndex2

    ElseIndex:
    ; End := Directory^.ENTRIES[Index].FIRST_BLOCK
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    STL   End

    EndIndex2:
    ; IF (Header^.END_BLOCK < End) OR (Header^.LAST_BYTE < 512) THEN
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LDL   End
    GEQI
    BNOT
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    LDCI  512
    GEQI
    BNOT
    LOR
    FJPL  EndEndBlock

    ; Entry := @Directory^.ENTRIES[Index - 1]
    LDL   Directory
    LDL   Index
    DECI
    IXA   .sizeof(DirectoryEntry)
    STL   Entry

    ; Entry^.END_BLOCK := End
    LDL   Entry
    INC   DirectoryEntry::END_BLOCK
    LDL   End
    STO

    ; Entry^.LAST_BYTE := 512
    LDL   Entry
    INC   DirectoryEntry::LAST_BYTE
    LDCI  512
    STO

    ; WriteDirectory(Info^.UNIT, Directory)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Directory
    CXG   FILEOPS, FileOps::WRITE_DIRECTORY

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; EXIT
    UJPL  Exit

    EndIoresult:
    ; Info^.AT_END := TRUE
    LDL   Info
    INC   FileInformation::AT_END
    LDCI  1
    STO

    ; Info^.AT_LINE_END := TRUE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  1
    STO

    ; IF Info^.STATE <> STANDARD THEN
    LDL   Info
    IND   FileInformation::STATE
    LDCI  FileState::STANDARD
    EFJ   ThenState
    UJPL  EndState

    ThenState:
    ; Info^.STATE := NEEDS_CHARACTER
    LDL   Info
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    EndState:
    ; Header^.END_BLOCK := End
    LDL   Header
    INC   DirectoryEntry::END_BLOCK
    LDL   End
    STO

    ; Header^.LAST_BYTE := 512
    LDL   Header
    INC   DirectoryEntry::LAST_BYTE
    LDCI  512
    STO

    ; Header^.DATE.YEAR := 100
    LDL   Header
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDCI  100
    STP

    ; Result := FALSE
    LDCI  0
    STL   Result

    EndEndBlock:
    ; Unused := 1
    LDCI  1
    STL   Unused

    Exit:
    RPU   9
.endproc

    .byte $00, $01             ; not used

;; FEOF: EOF.
.proc IsAtEnd
    ; FUNCTION IsAtEnd(File: ^FileInformation): BOOLEAN
    File = 1    ; ^FileInformation: the file
    Result = 2  ; BOOLEAN: whether the file is at its end

    ProcedureHeader Exit, 0

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Result := File^.AT_END
    LDL   File
    IND   FileInformation::AT_END
    STL   Result
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; FEOLN: EOLN.
.proc IsAtLineEnd
    ; FUNCTION IsAtLineEnd(File: ^FileInformation): BOOLEAN
    File = 1    ; ^FileInformation: the file
    Result = 2  ; BOOLEAN: whether the file is at a line's end

    ProcedureHeader Exit, 0

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Result := File^.AT_LINE_END
    LDL   File
    IND   FileInformation::AT_LINE_END
    STL   Result
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Reads characters from a unit without blocks, with their echo.
.proc ReadUnit
    ; FUNCTION ReadUnit(File: ^FileInformation; Letters: ^ARRAY[1] OF CHAR; Place: INTEGER; Count: INTEGER; IsEdited:
    ;     BOOLEAN): INTEGER
    File = 29      ; ^FileInformation: the file
    Letters = 28   ; ^ARRAY[1] OF CHAR: gets them
    Place = 27     ; INTEGER: the first one's place there
    Count = 26     ; INTEGER: the most characters
    IsEdited = 25  ; BOOLEAN: whether the user can rub characters out
    Result = 30    ; INTEGER: how many were read
    IsSpecial = 1  ; BOOLEAN: the character was a command
    Left = 2       ; INTEGER: the characters still to come
    Unit = 3       ; INTEGER: the unit: 2 for the console, whose echo is written here
    EchoUnit = 4   ; INTEGER: the unit for the echo, or 0
    Ends = 5       ; SET OF CHAR: the characters that end a line or the file
    Letter = 21    ; CHAR: the character
    Now = 22       ; ^FileInformation: the file
    Info = 23      ; ^FileInformation: the file
    Unused = 24    ; WORD: not used

    ProcedureHeader Exit, 24

    ; Left := Count
    LDL   Count
    STL   Left

    ; Info := File
    LDL   File
    STL   Info

    ; Unused := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Unused

    ; IF Info^.AT_END THEN
    LDL   Info
    IND   FileInformation::AT_END
    FJPL  ElseAtEnd

    ; Shared^.IO_RESULT := PAST_END
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::PAST_END
    STO

    ; Info^.WINDOW^[0] := NUL
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDCI  Character::NUL
    STB
    UJPL  EndAtEnd

    ElseAtEnd:
    ; Now := File
    LLA   Now
    LDL   File
    STO

    ; EchoUnit := 0
    LDCI  0
    STL   EchoUnit

    ; IF (Now = Files[0]) AND (NOT Files[1]^.IS_BUFFERED) THEN
    LDL   Now
    LAE   KERNEL, KernelData::Files
    LDCI  0
    IXA   1
    IND   0
    EQUI
    LAE   KERNEL, KernelData::Files
    LDCI  1
    IXA   1
    IND   0
    IND   FileInformation::IS_BUFFERED
    LNOT
    LAND
    FJPL  ElseNow

    ; EchoUnit := Files[1]^.UNIT
    LAE   KERNEL, KernelData::Files
    LDCI  1
    IXA   1
    IND   0
    IND   FileInformation::UNIT
    STL   EchoUnit
    UJPL  EndNow

    ElseNow:
    ; IF Info^.UNIT = 1 THEN
    LDL   Info
    IND   FileInformation::UNIT
    LDCI  1
    NFJ   ThenNow
    UJPL  EndNow

    ThenNow:
    ; EchoUnit := 1
    LDCI  1
    STL   EchoUnit

    EndNow:
    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; File^.AT_LINE_END := FALSE
    LDL   File
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO

    ; Ends := [13]
    LLA   Ends
    LDCI  13
    DUP1
    SRS
    ADJ   16
    STM   16

    ; IF Info^.UNIT IN [1, 3, 6..8, 31, 32] THEN
    LDL   Info
    IND   FileInformation::UNIT
    LDC   ReadUnitSet, 3
    LDCI  3
    INN
    FJPL  EndUnit

    ; Ends := Ends + [Shared^.KEYS.WORD4.END_OF_FILE]
    LLA   Ends
    LLA   Ends
    LDM   16
    LDCI  16
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD4
    LDCI  KeyWord4Bits::END_OF_FILE_WIDTH
    LDCI  KeyWord4Bits::END_OF_FILE_BIT
    LDP
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    EndUnit:
    ; IF Info^.UNIT <> 1 THEN
    LDL   Info
    IND   FileInformation::UNIT
    LDCI  1
    EFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; Unit := Info^.UNIT
    LDL   Info
    IND   FileInformation::UNIT
    STL   Unit
    UJPL  EndUnit2

    ElseUnit:
    ; Unit := 2
    LDCI  2
    STL   Unit

    ; Ends := Ends + [Shared^.KEYS.WORD4.END_OF_FILE]
    LLA   Ends
    LLA   Ends
    LDM   16
    LDCI  16
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD4
    LDCI  KeyWord4Bits::END_OF_FILE_WIDTH
    LDCI  KeyWord4Bits::END_OF_FILE_BIT
    LDP
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    EndUnit2:
    ; WHILE (Left > 0) AND (NOT File^.AT_LINE_END) DO
    LDL   Left
    LDCI  0
    LEQI
    BNOT
    LDL   File
    IND   FileInformation::AT_LINE_END
    LNOT
    LAND
    FJPL  EndAtEnd

    ; IF ((Now = Files[0]) OR (Now = Files[2])) AND IsInputChanged THEN
    LDL   Now
    LAE   KERNEL, KernelData::Files
    LDCI  0
    IXA   1
    IND   0
    EQUI
    LDL   Now
    LAE   KERNEL, KernelData::Files
    LDCI  2
    IXA   1
    IND   0
    EQUI
    LOR
    LDE   COMMANDI, CommandIoData::IsInputChanged
    LAND
    FJPL  ElseNow2

    ; Letters^[Place] := ReadRedirected
    LDL   Letters
    LDL   Place
    LDCI  0
    CXG   SMALLCOM, SmallCommand::READ_REDIRECTED
    STB
    UJPL  EndNow2

    ElseNow2:
    ; UNITREAD(Unit, Letters, Place, 1, 0, 0)
    LDL   Unit
    LDL   Letters
    LDL   Place
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IF IsMonitoring AND (NOT (IsPrompting AND (Letters^[Place] IN ['M', 'm']))) THEN
    LDE   COMMANDI, CommandIoData::IsMonitoring
    LDE   KERNEL, KernelData::IsPrompting
    LDL   Letters
    LDL   Place
    LDB
    LDC   ReadUnitSet2, 7
    LDCI  7
    INN
    LAND
    LNOT
    LAND
    FJPL  EndNow2

    ; MonitorCharacter(Letters^[Place])
    LDL   Letters
    LDL   Place
    LDB
    CXG   SMALLCOM, SmallCommand::MONITOR_CHARACTER

    EndNow2:
    ; Letter := Letters^[Place]
    LDL   Letters
    LDL   Place
    LDB
    STL   Letter

    ; IF EchoUnit <> 0 THEN
    LDL   EchoUnit
    LDCI  0
    EFJ   ThenEchoUnit
    UJPL  EndEchoUnit

    ThenEchoUnit:
    ; IF NOT (Letter IN [0..12, 14..31, Shared^.KEYS.WORD7.DELETE, 128..255]) THEN
    LDL   Letter
    LDCI  0
    LDCI  12
    SRS
    LDCI  14
    LDCI  31
    SRS
    UNI
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD7
    LDCI  KeyWord7Bits::DELETE_WIDTH
    LDCI  KeyWord7Bits::DELETE_BIT
    LDP
    DUP1
    SRS
    UNI
    LDCI  128
    LDCI  255
    SRS
    UNI
    INN
    FJP   ThenEchoUnit2
    UJPL  EndEchoUnit

    ThenEchoUnit2:
    ; UNITWRITE(EchoUnit, Letters, Place, 1, 0, 0)
    LDL   EchoUnit
    LDL   Letters
    LDL   Place
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndEchoUnit:
    ; IF Info^.RECORD_SIZE = 1 THEN
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  1
    NFJ   ThenRecordSize
    UJPL  EndRecordSize

    ThenRecordSize:
    ; IF Letter IN Ends THEN
    LDL   Letter
    LLA   Ends
    LDM   16
    LDCI  16
    INN
    FJPL  EndLetter

    ; Info^.AT_LINE_END := TRUE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  1
    STO

    ; Info^.AT_END := Letter <> RETURN
    LDL   Info
    INC   FileInformation::AT_END
    LDL   Letter
    LDCI  Character::RETURN
    NEQI
    STO

    ; Letter := ' '
    LDCI  ' '
    STL   Letter

    EndLetter:
    ; File^.WINDOW^[0] := Letter
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   Letter
    STB

    ; Letters^[Place] := Letter
    LDL   Letters
    LDL   Place
    LDL   Letter
    STB

    EndRecordSize:
    ; IF IsEdited THEN
    LDL   IsEdited
    FJPL  ElseIsEdited

    ; IsSpecial := CheckCharacter(Letters, Place, Left)
    LDCI  0
    LDL   Letters
    LLA   Place
    LLA   Left
    CXG   SCREENOP, ScreenOps::CHECK_CHARACTER
    STL   IsSpecial
    UJPL  EndIsEdited

    ElseIsEdited:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; Left := Left - 1
    LDL   Left
    DECI
    STL   Left

    EndIsEdited:
    UJPL  EndUnit2

    EndAtEnd:
    ; Result := Count - Left
    LDL   Count
    LDL   Left
    SBI
    STL   Result

    Exit:
    RPU   29
.endproc

    .byte $00                  ; not used

;; Reads the next element into a file's window.
.proc GetElement
    ; PROCEDURE GetElement(File: ^FileInformation)
    File = 2   ; ^FileInformation: the file
    Count = 1  ; INTEGER: the bytes, not used

    ProcedureHeader Exit, 1

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; IF File^.IS_BUFFERED THEN
    LDL   File
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; Count := ReadBuffered(File, File^.WINDOW, 0, File^.RECORD_SIZE)
    LDCI  0
    LDL   File
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   File
    IND   FileInformation::RECORD_SIZE
    CXG   SOFTOPS, SoftOps::READ_BUFFERED
    STL   Count
    UJPL  EndIsBuffered

    ElseIsBuffered:
    ; Count := ReadUnit(File, File^.WINDOW, 0, File^.RECORD_SIZE, FALSE)
    LDCI  0
    LDL   File
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   File
    IND   FileInformation::RECORD_SIZE
    LDCI  0
    CGP   PascalIo::READ_UNIT
    STL   Count

    EndIsBuffered:
    UJPL  Exit

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; FGET: GET. Reads the next element into a file's window.
.proc Get
    ; PROCEDURE Get(File: ^FileInformation)
    File = 1  ; ^FileInformation: the file

    ProcedureHeader Exit, 0

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; GetElement(File)
    LDL   File
    CGP   PascalIo::GET_ELEMENT

    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; FREADCHAR: reads a character.
.proc ReadCharacter
    ; PROCEDURE ReadCharacter(File: ^FileInformation; Letter: ^CHAR)
    File = 2    ; ^FileInformation: the file
    Letter = 1  ; ^CHAR: gets it

    ProcedureHeader Exit, 0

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
    CGP   PascalIo::GET_ELEMENT

    EndState:
    ; Letter^ := File^.WINDOW^[0]
    LDL   Letter
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    STO

    ; IF File^.STATE <> STANDARD THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::STANDARD
    EFJ   ThenState2
    UJPL  ElseState

    ThenState2:
    ; File^.STATE := NEEDS_CHARACTER
    LDL   File
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO
    UJPL  EndState2

    ElseState:
    ; GetElement(File)
    LDL   File
    CGP   PascalIo::GET_ELEMENT

    EndState2:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   2
.endproc

    .byte $00, $03             ; not used

;; FREADLN: READLN. Goes to the next line.
.proc ReadLine
    ; PROCEDURE ReadLine(File: ^FileInformation)
    File = 1  ; ^FileInformation: the file

    ProcedureHeader Exit, 0

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    WhileAtLineEnd:
    ; WHILE NOT File^.AT_LINE_END DO
    LDL   File
    IND   FileInformation::AT_LINE_END
    FJP   ThenAtLineEnd
    UJPL  EndAtLineEnd

    ThenAtLineEnd:
    ; GetElement(File)
    LDL   File
    CGP   PascalIo::GET_ELEMENT
    UJPL  WhileAtLineEnd

    EndAtLineEnd:
    ; IF File^.STATE <> STANDARD THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::STANDARD
    EFJ   ThenState
    UJPL  ElseState

    ThenState:
    ; File^.STATE := NEEDS_CHARACTER
    LDL   File
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    ; File^.AT_LINE_END := FALSE
    LDL   File
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO
    UJPL  EndState

    ElseState:
    ; IF NOT File^.AT_END THEN
    LDL   File
    IND   FileInformation::AT_END
    FJP   ThenState2
    UJPL  EndState

    ThenState2:
    ; GetElement(File)
    LDL   File
    CGP   PascalIo::GET_ELEMENT

    EndState:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   1
.endproc

    .byte $00, $03             ; not used

;; FREADSTRING: reads a text up to the line's end.
.proc ReadString
    ; PROCEDURE ReadString(File: ^FileInformation; Text: ^STRING[255]; Length: INTEGER)
    File = 6       ; ^FileInformation: the file
    Text = 5       ; ^STRING[255]: gets it
    Length = 4     ; INTEGER: the most characters
    Place = 1      ; INTEGER: the place of the next character
    Count = 2      ; INTEGER: the characters that were read
    IsConsole = 3  ; BOOLEAN: the file is the console, whose user can rub characters out

    ProcedureHeader Exit, 3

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
    CGP   PascalIo::GET_ELEMENT

    EndState:
    ; IF File^.AT_LINE_END THEN
    LDL   File
    IND   FileInformation::AT_LINE_END
    FJPL  ElseAtLineEnd

    ; LENGTH(Text^) := 0
    LDL   Text
    LDCI  0
    LDCI  0
    STB
    UJPL  EndAtLineEnd

    ElseAtLineEnd:
    ; IsConsole := File^.UNIT = 1
    LDL   File
    IND   FileInformation::UNIT
    LDCI  1
    EQUI
    STL   IsConsole

    ; Text^[1] := File^.WINDOW^[0]
    LDL   Text
    LDCI  1
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    STB

    ; Place := 1
    LDCI  1
    STL   Place

    ; IF NOT IsConsole THEN
    LDL   IsConsole
    FJP   ThenIsConsole
    UJPL  ElseIsConsole

    ThenIsConsole:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; Length := Length - 1
    LDL   Length
    DECI
    STL   Length
    UJPL  EndIsConsole

    ElseIsConsole:
    ; IF CheckCharacter(Text, Place, Length) THEN
    LDCI  0
    LDL   Text
    LLA   Place
    LLA   Length
    CXG   SCREENOP, ScreenOps::CHECK_CHARACTER
    FJPL  EndIsConsole

    EndIsConsole:
    ; IF File^.IS_BUFFERED THEN
    LDL   File
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; Count := ReadBuffered(File, Text, Place, Length)
    LDCI  0
    LDL   File
    LDL   Text
    LDL   Place
    LDL   Length
    CXG   SOFTOPS, SoftOps::READ_BUFFERED
    STL   Count
    UJPL  EndIsBuffered

    ElseIsBuffered:
    ; Count := ReadUnit(File, Text, Place, Length, IsConsole)
    LDCI  0
    LDL   File
    LDL   Text
    LDL   Place
    LDL   Length
    LDL   IsConsole
    CGP   PascalIo::READ_UNIT
    STL   Count

    EndIsBuffered:
    ; LENGTH(Text^) := (Place + Count) - 1
    LDL   Text
    LDCI  0
    LDL   Place
    LDL   Count
    ADI
    DECI
    STB

    ; IF File^.AT_LINE_END THEN
    LDL   File
    IND   FileInformation::AT_LINE_END
    FJPL  ElseAtLineEnd2

    ; LENGTH(Text^) := LENGTH(Text^) - 1
    LDL   Text
    LDCI  0
    LDL   Text
    LDCI  0
    LDB
    DECI
    STB
    UJPL  EndAtLineEnd

    ElseAtLineEnd2:
    ; GetElement(File)
    LDL   File
    CGP   PascalIo::GET_ELEMENT

    ; UNTIL File^.AT_LINE_END
    LDL   File
    IND   FileInformation::AT_LINE_END
    FJPL  ElseAtLineEnd2

    EndAtLineEnd:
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

    Exit:
    RPU   6
.endproc

    .byte $00                  ; not used

;; FREADINT: reads an integer.
.proc ReadInteger
    ; PROCEDURE ReadInteger(File: ^FileInformation; Number: ^INTEGER)
    File = 13    ; ^FileInformation: the file
    Number = 12  ; ^INTEGER: gets it
    Text = 1     ; STRING[20]: its text

    ProcedureHeader Exit, 11

    ; IF ReadInteger(File, Text) THEN
    LDCI  0
    LDL   File
    LLA   Text
    CXG   OSUTIL, OsUtilities::READ_INTEGER
    FJPL  Exit

    ; Number^ := ToInteger(Text)
    LDL   Number
    LDCI  0
    LLA   Text
    LDCN
    CXG   OSUTIL, OsUtilities::TO_INTEGER
    STO

    Exit:
    RPU   13
.endproc

    .byte $04                  ; not used

;; Writes blanks.
.proc WriteBlanks
    ; PROCEDURE WriteBlanks(File: ^FileInformation; Count: INTEGER)
    File = 19   ; ^FileInformation: the file
    Count = 18  ; INTEGER: how many
    Blanks = 1  ; ARRAY[32] OF CHAR: blanks
    Part = 17   ; INTEGER: how many to write at once

    ProcedureHeader Exit, 17

    ; FILLCHAR(Blanks, 0, 32, 32)
    LLA   Blanks
    LDCI  0
    LDCI  32
    LDCI  32
    CXG   KERNEL, Kernel::FILLCHAR

    WhileCount:
    ; WHILE (Count > 0) AND (IORESULT = NO_ERROR) DO
    LDL   Count
    LDCI  0
    LEQI
    BNOT
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    LAND
    FJPL  Exit

    ; IF Count < 32 THEN
    LDL   Count
    LDCI  32
    GEQI
    FJP   ThenCount
    UJPL  ElseCount

    ThenCount:
    ; Part := Count
    LDL   Count
    STL   Part
    UJPL  EndCount

    ElseCount:
    ; Part := 32
    LDCI  32
    STL   Part

    EndCount:
    ; IF File^.IS_BUFFERED THEN
    LDL   File
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; WriteBuffered(File, Blanks, 0, Part)
    LDL   File
    LLA   Blanks
    LDCI  0
    LDL   Part
    CXG   SOFTOPS, SoftOps::WRITE_BUFFERED
    UJPL  EndIsBuffered

    ElseIsBuffered:
    ; IF File^.UNIT IN ChangedUnits THEN
    LDL   File
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(File^.VOLUME, File^.UNIT)
    LDL   File
    INC   FileInformation::VOLUME
    LDCN
    LDL   File
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; UNITWRITE(File^.UNIT, Blanks, 0, Part, 0, 0)
    LDL   File
    IND   FileInformation::UNIT
    LLA   Blanks
    LDCI  0
    LDL   Part
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIsBuffered:
    ; Count := Count - 32
    LDL   Count
    LDCI  32
    SBI
    STL   Count
    UJPL  WhileCount

    Exit:
    RPU   19
.endproc

    .byte $04                  ; not used

;; FPUT: PUT. Writes the element in a file's window.
.proc Put
    ; PROCEDURE Put(File: ^FileInformation)
    File = 2  ; ^FileInformation: the file
    Info = 1  ; ^FileInformation: the file

    ProcedureHeader Exit, 1

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; Info := File
    LDL   File
    STL   Info

    ; IF Info^.IS_OPEN THEN
    LDL   Info
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; WriteBuffered(File, Info^.WINDOW, 0, Info^.RECORD_SIZE)
    LDL   File
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    CXG   SOFTOPS, SoftOps::WRITE_BUFFERED
    UJPL  EndIsBuffered

    ElseIsBuffered:
    ; IF Info^.UNIT IN ChangedUnits THEN
    LDL   Info
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(Info^.VOLUME, Info^.UNIT)
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    LDL   Info
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; UNITWRITE(Info^.UNIT, Info^.WINDOW, 0, Info^.RECORD_SIZE, 0, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIsBuffered:
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   2
.endproc

    .byte $00, $05             ; not used

;; FWRITEBYTES: writes a packed array of characters.
.proc WriteCharacters
    ; PROCEDURE WriteCharacters(File: ^FileInformation; Letters: ^ARRAY[1] OF CHAR; Width: INTEGER; Length: INTEGER)
    File = 4     ; ^FileInformation: the file
    Letters = 3  ; ^ARRAY[1] OF CHAR: the characters
    Width = 2    ; INTEGER: how many to write
    Length = 1   ; INTEGER: how many there are

    ProcedureHeader Exit, 0

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; IF Width >= 0 THEN
    LDL   Width
    LDCI  0
    GEQI
    FJPL  ElseWidth

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; IF Width > Length THEN
    LDL   Width
    LDL   Length
    LEQI
    FJP   ThenWidth
    UJPL  EndWidth

    ThenWidth:
    ; WriteBlanks(File, Width - Length)
    LDL   File
    LDL   Width
    LDL   Length
    SBI
    CGP   PascalIo::WRITE_BLANKS

    ; Width := Length
    LDL   Length
    STL   Width

    EndWidth:
    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; IF File^.IS_BUFFERED THEN
    LDL   File
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; WriteBuffered(File, Letters, 0, Width)
    LDL   File
    LDL   Letters
    LDCI  0
    LDL   Width
    CXG   SOFTOPS, SoftOps::WRITE_BUFFERED
    UJPL  EndIoresult

    ElseIsBuffered:
    ; IF File^.UNIT IN ChangedUnits THEN
    LDL   File
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(File^.VOLUME, File^.UNIT)
    LDL   File
    INC   FileInformation::VOLUME
    LDCN
    LDL   File
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; UNITWRITE(File^.UNIT, Letters, 0, Width, 0, 0)
    LDL   File
    IND   FileInformation::UNIT
    LDL   Letters
    LDCI  0
    LDL   Width
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIoresult:
    UJPL  EndWidth2

    ElseWidth:
    ; Shared^.IO_RESULT := BAD_FORMAT
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_FORMAT
    STO

    EndWidth2:
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   4
.endproc

    .byte $05                  ; not used

;; FWRITESTRING: writes a text.
.proc WriteString
    ; PROCEDURE WriteString(File: ^FileInformation; TextPlace: WORD; Width: INTEGER)
    File = 134       ; ^FileInformation: the file
    TextPlace = 133  ; WORD: the text
    TextRec = 132    ; WORD: its segment
    Width = 131      ; INTEGER: the characters, or 0 for as many as there are
    Length = 1       ; INTEGER: the characters of the text to write
    Address = 2      ; ^STRING[255]: the text's address
    Text = 3         ; STRING[255]: the text

    ProcedureHeader Exit, 130

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   255

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; IF Width >= 0 THEN
    LDL   Width
    LDCI  0
    GEQI
    FJPL  ElseWidth2

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Length := LENGTH(Text)
    LLA   Text
    LDCI  0
    LDB
    STL   Length

    ; IF Width > Length THEN
    LDL   Width
    LDL   Length
    LEQI
    FJP   ThenWidth
    UJPL  ElseWidth

    ThenWidth:
    ; WriteBlanks(File, Width - Length)
    LDL   File
    LDL   Width
    LDL   Length
    SBI
    CGP   PascalIo::WRITE_BLANKS
    UJPL  EndWidth

    ElseWidth:
    ; IF Width > 0 THEN
    LDL   Width
    LDCI  0
    LEQI
    FJP   ThenWidth2
    UJPL  EndWidth

    ThenWidth2:
    ; Length := Width
    LDL   Width
    STL   Length

    EndWidth:
    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; Address := @Text
    LLA   Address
    LLA   Text
    STO

    ; IF File^.IS_BUFFERED THEN
    LDL   File
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; WriteBuffered(File, Address, 1, Length)
    LDL   File
    LDL   Address
    LDCI  1
    LDL   Length
    CXG   SOFTOPS, SoftOps::WRITE_BUFFERED
    UJPL  EndIoresult

    ElseIsBuffered:
    ; IF File^.UNIT IN ChangedUnits THEN
    LDL   File
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(File^.VOLUME, File^.UNIT)
    LDL   File
    INC   FileInformation::VOLUME
    LDCN
    LDL   File
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; UNITWRITE(File^.UNIT, Text, 1, Length, 0, 0)
    LDL   File
    IND   FileInformation::UNIT
    LLA   Text
    LDCI  1
    LDL   Length
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIoresult:
    UJPL  EndWidth2

    ElseWidth2:
    ; Shared^.IO_RESULT := BAD_FORMAT
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_FORMAT
    STO

    EndWidth2:
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   134
.endproc

    .byte $00, $05             ; not used

;; FWRITELN: WRITELN. Ends a line.
.proc WriteLine
    ; PROCEDURE WriteLine(File: ^FileInformation)
    File = 2    ; ^FileInformation: the file
    Letter = 1  ; CHAR: the carriage return

    ProcedureHeader Exit, 1

    ; Letter := RETURN
    LDCI  Character::RETURN
    STL   Letter

    ; WriteCharacter(File, Letter, 1)
    LDL   File
    LDL   Letter
    LDCI  1
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; FWRITEINT: writes an integer.
.proc WriteInteger
    ; PROCEDURE WriteInteger(File: ^FileInformation; Number: INTEGER; Width: INTEGER)
    File = 9    ; ^FileInformation: the file
    Number = 8  ; INTEGER: the integer
    Width = 7   ; INTEGER: the least characters
    Text = 1    ; STRING[10]: its text

    ProcedureHeader Exit, 6

    ; FromInteger(Number, Text)
    LDL   Number
    LLA   Text
    CXG   OSUTIL, OsUtilities::FROM_INTEGER

    ; IF Width < LENGTH(Text) THEN
    LDL   Width
    LLA   Text
    LDCI  0
    LDB
    GEQI
    FJP   ThenWidth
    UJPL  EndWidth

    ThenWidth:
    ; Width := LENGTH(Text)
    LLA   Text
    LDCI  0
    LDB
    STL   Width

    EndWidth:
    ; WriteString(File, Text, Width)
    LDL   File
    LLA   Text
    LDCN
    LDL   Width
    CGP   PascalIo::WRITE_STRING

    Exit:
    RPU   9
.endproc

    .byte $00, $05             ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <PascalIoCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A set of <ReadUnit>.
ReadUnitSet:
    .dbyt $01CA, $8000, $0001

;; A set of <ReadUnit>.
ReadUnitSet2:
    .dbyt $0000, $0000, $0000, $0000, $2000, $0000, $2000

;; The procedure dictionary of <PascalIoCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (ReadUnit + 2 - SegmentStart) / 2  ; 17
    .dbyt (WriteBlanks + 2 - SegmentStart) / 2 ; 16
    .dbyt (CannotExtend + 2 - SegmentStart) / 2 ; 15
    .dbyt (WriteLine + 2 - SegmentStart) / 2 ; 14
    .dbyt (ReadLine + 2 - SegmentStart) / 2  ; 13
    .dbyt (WriteCharacters + 2 - SegmentStart) / 2 ; 12
    .dbyt (WriteString + 2 - SegmentStart) / 2 ; 11
    .dbyt (ReadString + 2 - SegmentStart) / 2 ; 10
    .dbyt (ReadCharacter + 2 - SegmentStart) / 2 ; 9
    .dbyt (WriteInteger + 2 - SegmentStart) / 2 ; 8
    .dbyt (ReadInteger + 2 - SegmentStart) / 2 ; 7
    .dbyt (IsAtLineEnd + 2 - SegmentStart) / 2 ; 6
    .dbyt (IsAtEnd + 2 - SegmentStart) / 2   ; 5
    .dbyt (Put + 2 - SegmentStart) / 2       ; 4
    .dbyt (Get + 2 - SegmentStart) / 2       ; 3
    .dbyt (GetElement + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 17

;; Where <PascalIoCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <PascalIoCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "COMMANDI", 9, 0
    SegmentReference "SMALLCOM", 8, 0
    SegmentReference "EXTRAIO ", 7, 0
    SegmentReference "OSUTIL  ", 6, 0
    SegmentReference "SCREENOP", 5, 0
    SegmentReference "SOFTOPS ", 4, 0
    SegmentReference "FILEOPS ", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; EXTRAIO: blocks, and writing a character.
.scope ExtraIoCode

.using ExtraIoSegments

;; Where <ExtraIoCode> starts.
SegmentStart:
    SegmentHeader "EXTRAIO ", SegmentStart, 0, 0

;; FWRITECHAR: writes a character.
.proc WriteCharacter
    ; PROCEDURE WriteCharacter(File: ^FileInformation; Letter: CHAR; Width: INTEGER)
    File = 4    ; ^FileInformation: the file
    Letter = 3  ; CHAR: the character
    Width = 2   ; INTEGER: the least characters
    Info = 1    ; ^FileInformation: the file

    ProcedureHeader Exit, 1

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; Info := File
    LDL   File
    STL   Info

    ; IF Info^.IS_OPEN THEN
    LDL   Info
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; IF Width >= 0 THEN
    LDL   Width
    LDCI  0
    GEQI
    FJPL  ElseWidth

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; IF Width > 1 THEN
    LDL   Width
    LDCI  1
    LEQI
    FJP   ThenWidth
    UJPL  EndWidth

    ThenWidth:
    ; WriteBlanks(File, Width - 1)
    LDL   File
    LDL   Width
    DECI
    CXG   PASCALIO, PascalIo::WRITE_BLANKS

    EndWidth:
    ; Info^.WINDOW^[0] := Letter
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   Letter
    STB

    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  ElseIsBuffered

    ; WriteBuffered(File, Info^.WINDOW, 0, 1)
    LDL   File
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDCI  1
    CXG   SOFTOPS, SoftOps::WRITE_BUFFERED
    UJPL  EndIoresult

    ElseIsBuffered:
    ; UNITWRITE(Info^.UNIT, Info^.WINDOW, 0, 1, 0, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIoresult:
    UJPL  EndWidth2

    ElseWidth:
    ; Shared^.IO_RESULT := BAD_FORMAT
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_FORMAT
    STO

    EndWidth2:
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   4
.endproc

;; Reads or writes blocks of a unit, up to 63 at once.
.proc Transfer
    ; FUNCTION Transfer(Unit: INTEGER; Buffer: WORD; Offset: INTEGER; Count: INTEGER; Block: INTEGER; IsRead: BOOLEAN;
    ;     VolumePlace: WORD): INTEGER
    Unit = 15        ; INTEGER: the unit
    Buffer = 14      ; WORD: the memory
    Offset = 13      ; INTEGER: the byte there
    Count = 12       ; INTEGER: how many blocks
    Block = 11       ; INTEGER: the first block
    IsRead = 10      ; BOOLEAN: whether to read
    VolumePlace = 9  ; WORD: the volume that the unit should have
    VolumeRec = 8    ; WORD: its segment
    Result = 16      ; INTEGER: the blocks that were done
    Bytes = 1        ; INTEGER: the bytes of the part
    Part = 2         ; INTEGER: its blocks
    Left = 3         ; INTEGER: the blocks still to do
    Volume = 4       ; STRING[7]: the volume

    ProcedureHeader Exit, 7

    ; Volume := the parameter
    LLA   Volume
    LLA   VolumeRec
    CSP   7

    ; Left := Count
    LDL   Count
    STL   Left

    WhileLeft:
    ; WHILE Left <> 0 DO
    LDL   Left
    LDCI  0
    EFJ   ThenLeft
    UJPL  EndLeft2

    ThenLeft:
    ; IF Left > 63 THEN
    LDL   Left
    LDCI  63
    LEQI
    FJP   ThenLeft2
    UJPL  ElseLeft

    ThenLeft2:
    ; Part := 63
    LDCI  63
    STL   Part
    UJPL  EndLeft

    ElseLeft:
    ; Part := Left
    LDL   Left
    STL   Part

    EndLeft:
    ; Bytes := Part * 512
    LDL   Part
    LDCI  512
    MPI
    STL   Bytes

    ; IF Unit IN ChangedUnits THEN
    LDL   Unit
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(Volume, Unit)
    LLA   Volume
    LDCN
    LDL   Unit
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; IF IsRead THEN
    LDL   IsRead
    FJPL  ElseIsRead

    ; UNITREAD(Unit, Buffer, Offset, Bytes, Block, 0)
    LDL   Unit
    LDL   Buffer
    LDL   Offset
    LDL   Bytes
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD
    UJPL  EndIsRead

    ElseIsRead:
    ; UNITWRITE(Unit, Buffer, Offset, Bytes, Block, 0)
    LDL   Unit
    LDL   Buffer
    LDL   Offset
    LDL   Bytes
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIsRead:
    ; IF Shared^.IO_RESULT <> NO_ERROR THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoResult
    UJPL  EndIoResult

    ThenIoResult:
    ; BREAK
    UJPL  EndLeft2

    EndIoResult:
    ; Left := Left - Part
    LDL   Left
    LDL   Part
    SBI
    STL   Left

    ; Offset := Offset + Bytes
    LDL   Offset
    LDL   Bytes
    ADI
    STL   Offset

    ; Block := Block + Part
    LDL   Block
    LDL   Part
    ADI
    STL   Block
    UJPL  WhileLeft

    EndLeft2:
    ; Result := Count - Left
    LDL   Count
    LDL   Left
    SBI
    STL   Result

    Exit:
    RPU   15
.endproc

    .byte $01                  ; not used

;; FBLOCKIO: BLOCKREAD and BLOCKWRITE.
.proc TransferBlocks
    ; FUNCTION TransferBlocks(File: ^FileInformation; Buffer: WORD; Offset: INTEGER; Count: INTEGER; Block: INTEGER;
    ;     IsRead: BOOLEAN): INTEGER
    File = 9     ; ^FileInformation: the file
    Buffer = 8   ; WORD: the memory
    Offset = 7   ; INTEGER: the byte there
    Count = 6    ; INTEGER: how many blocks
    Block = 5    ; INTEGER: the first block in the file, or below 0 for the next one
    IsRead = 4   ; BOOLEAN: whether to read
    Result = 10  ; INTEGER: the blocks that were done
    First = 1    ; INTEGER: the first block on the disk
    Info = 2     ; ^FileInformation: the file
    Header = 3   ; ^DirectoryEntry: its entry

    ProcedureHeader Exit, 3

    ; Result := 0
    LDCI  0
    STL   Result

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; IF ODD(Offset) THEN
    LDL   Offset
    FJPL  ElseOffset

    ; Shared^.IO_RESULT := BAD_BUFFER
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_BUFFER
    STO
    UJPL  EndOffset

    ElseOffset:
    ; Info := File
    LDL   File
    STL   Info

    ; IF Info^.IS_OPEN AND (Count >= 0) THEN
    LDL   Info
    IND   FileInformation::IS_OPEN
    LDL   Count
    LDCI  0
    GEQI
    LAND
    FJPL  ElseIsOpen

    ; IF Info^.IS_BLOCKED THEN
    LDL   Info
    IND   FileInformation::IS_BLOCKED
    FJPL  ElseIsBlocked

    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; IF Block < 0 THEN
    LDL   Block
    LDCI  0
    GEQI
    FJP   ThenBlock
    UJPL  EndBlock

    ThenBlock:
    ; Block := Info^.NEXT_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STL   Block

    EndBlock:
    ; First := Header^.FIRST_BLOCK + Block
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Block
    ADI
    STL   First

    ; IF (Count + First) < Count THEN
    LDL   Count
    LDL   First
    ADI
    LDL   Count
    GEQI
    FJP   ThenCount
    UJPL  EndCount

    ThenCount:
    ; Count := Count - First
    LDL   Count
    LDL   First
    SBI
    STL   Count

    EndCount:
    ; IF (First + Count) > Header^.END_BLOCK THEN
    LDL   First
    LDL   Count
    ADI
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LEQI
    FJP   ThenFirst
    UJPL  EndFirst

    ThenFirst:
    ; IF NOT IsRead THEN
    LDL   IsRead
    FJP   ThenFirst2
    UJPL  EndFirst

    ThenFirst2:
    ; WAIT(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    WAIT

    ; IF CannotExtend(File) THEN
    LDCI  0
    LDL   File
    CXG   PASCALIO, PascalIo::CANNOT_EXTEND
    FJPL  EndCannotExtend

    EndCannotExtend:
    ; SIGNAL(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    SIGNAL

    EndFirst:
    ; Info^.AT_END := (First + Count) >= Header^.END_BLOCK
    LDL   Info
    INC   FileInformation::AT_END
    LDL   First
    LDL   Count
    ADI
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    GEQI
    STO

    ; IF Info^.AT_END THEN
    LDL   Info
    IND   FileInformation::AT_END
    FJPL  EndAtEnd

    ; Count := Header^.END_BLOCK - First
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LDL   First
    SBI
    STL   Count

    EndAtEnd:
    ; IF Count < 0 THEN
    LDL   Count
    LDCI  0
    GEQI
    FJP   ThenCount2
    UJPL  EndCount2

    ThenCount2:
    ; Shared^.IO_RESULT := BAD_BLOCK_NUMBER
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_BLOCK_NUMBER
    STO

    ; GOTO EndOffset
    UJPL  EndOffset

    EndCount2:
    ; Count := Transfer(Info^.UNIT, Buffer, Offset, Count, First, IsRead, Info^.VOLUME)
    LDCI  0
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Buffer
    LDL   Offset
    LDL   Count
    LDL   First
    LDL   IsRead
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    CLP   ExtraIo::TRANSFER
    STL   Count

    ; Result := Count
    LDL   Count
    STL   Result

    ; IF NOT IsRead THEN
    LDL   IsRead
    FJP   ThenIsRead
    UJPL  EndIsRead

    ThenIsRead:
    ; Info^.IS_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  1
    STO

    EndIsRead:
    ; Info^.NEXT_BLOCK := Block + Count
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDL   Block
    LDL   Count
    ADI
    STO

    ; IF Info^.NEXT_BLOCK > Info^.LAST_BLOCK THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    LEQI
    FJP   ThenNextBlock
    UJPL  EndNextBlock

    ThenNextBlock:
    ; Info^.LAST_BLOCK := Info^.NEXT_BLOCK
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STO

    EndNextBlock:
    UJPL  EndIsBlocked

    ElseIsBlocked:
    ; Block := Transfer(Info^.UNIT, Buffer, Offset, Count, Block, IsRead, Info^.VOLUME)
    LDCI  0
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Buffer
    LDL   Offset
    LDL   Count
    LDL   Block
    LDL   IsRead
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    CLP   ExtraIo::TRANSFER
    STL   Block

    ; Result := Block
    LDL   Block
    STL   Result

    ; IF IsRead THEN
    LDL   IsRead
    FJPL  EndIsBlocked

    ; Block := Block * 512
    LDL   Block
    LDCI  512
    MPI
    STL   Block

    ; Block := Block + SCAN(-Block, 1, 0, Buffer, (Offset + Block) - 1, 0)
    LDL   Block
    LDCI  0
    LDL   Block
    NGI
    LDCI  1
    LDCI  0
    LDL   Buffer
    LDL   Offset
    LDL   Block
    ADI
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    ADI
    STL   Block

    ; Block := ((Block + 512) - 1) DIV 512
    LDL   Block
    LDCI  512
    ADI
    DECI
    LDCI  512
    DVI
    STL   Block

    ; Result := Block
    LDL   Block
    STL   Result

    ; Info^.AT_END := Block < Count
    LDL   Info
    INC   FileInformation::AT_END
    LDL   Block
    LDL   Count
    GEQI
    BNOT
    STO

    EndIsBlocked:
    UJPL  EndOffset

    ElseIsOpen:
    ; Shared^.IO_RESULT := NOT_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NOT_OPEN
    STO

    EndOffset:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   9
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <ExtraIoCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <ExtraIoCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (Transfer + 2 - SegmentStart) / 2  ; 4
    .dbyt (WriteCharacter + 2 - SegmentStart) / 2 ; 3
    .dbyt (TransferBlocks + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where <ExtraIoCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <ExtraIoCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "PASCALIO", 4, 0
    SegmentReference "SOFTOPS ", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; SOFTOPS: files that have their buffer for elements of any size.
.scope SoftOpsCode

.using SoftOpsSegments

;; Where <SoftOpsCode> starts.
SegmentStart:
    SegmentHeader "SOFTOPS ", SegmentStart, 0, 0

;; The variables of <ReadBuffered>, which procedures inside it use too.
.scope ReadBufferedFrame

;; ^<FileInformation>: the file
File = 15

;; ^ARRAY[1] OF CHAR: gets the bytes
Letters = 14

;; INTEGER: the first one's place there
Place = 13

;; INTEGER: the most bytes
Count = 12

;; INTEGER: how many were read
Result = 16

;; BOOLEAN: the last character was a DLE
IsAfterMark = 1

;; BOOLEAN: the file is a text, with pages of two blocks
IsText = 2

;; WORD: not used
Unused = 3

;; BOOLEAN: the end was reached
IsDone = 4

;; INTEGER: the bytes to take from the buffer
Part = 5

;; INTEGER: the bytes still to come
Left = 6

;; INTEGER: how many blocks further the next one is, once this one is read
Step = 7

;; WORD: not used
Unused2 = 8

;; CHAR: the character
Letter = 9

;; ^<FileInformation>: the file
Info = 10

;; ^<DirectoryEntry>: its entry
Header = 11

.endscope

;; Gives <ReadBuffered> the blanks that a DLE stands for.
.proc TakeBlanks
    ; PROCEDURE TakeBlanks
    Count = 1  ; INTEGER: how many now

    ProcedureHeader Exit, 1

    ; IF Left < File^.REPEAT_COUNT THEN
    LOD   1, ReadBufferedFrame::Left
    LOD   1, ReadBufferedFrame::File
    IND   FileInformation::REPEAT_COUNT
    GEQI
    FJP   ThenLeft
    UJPL  ElseLeft

    ThenLeft:
    ; Count := Left
    LOD   1, ReadBufferedFrame::Left
    STL   Count
    UJPL  EndLeft

    ElseLeft:
    ; Count := File^.REPEAT_COUNT
    LOD   1, ReadBufferedFrame::File
    IND   FileInformation::REPEAT_COUNT
    STL   Count

    EndLeft:
    ; FILLCHAR(Letters, Place, Count, 32)
    LOD   1, ReadBufferedFrame::Letters
    LOD   1, ReadBufferedFrame::Place
    LDL   Count
    LDCI  32
    CXG   KERNEL, Kernel::FILLCHAR

    ; Place := Place + Count
    LOD   1, ReadBufferedFrame::Place
    LDL   Count
    ADI
    STR   1, ReadBufferedFrame::Place

    ; Left := Left - Count
    LOD   1, ReadBufferedFrame::Left
    LDL   Count
    SBI
    STR   1, ReadBufferedFrame::Left

    ; File^.REPEAT_COUNT := File^.REPEAT_COUNT - Count
    LOD   1, ReadBufferedFrame::File
    INC   FileInformation::REPEAT_COUNT
    LOD   1, ReadBufferedFrame::File
    IND   FileInformation::REPEAT_COUNT
    LDL   Count
    SBI
    STO

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Reads bytes from a file on a disk, through its buffer. In a file of characters the end of a line reads as a blank,
;; and in a text the blanks come that a DLE stands for.
.proc ReadBuffered
    ; FUNCTION ReadBuffered(File: ^FileInformation; Letters: ^ARRAY[1] OF CHAR; Place: INTEGER; Count: INTEGER): INTEGER
    .using ReadBufferedFrame

    ProcedureHeader Exit, 11

    ; Left := Count
    LDL   Count
    STL   Left

    ; Info := File
    LDL   File
    STL   Info

    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; IF Info^.AT_END THEN
    LDL   Info
    IND   FileInformation::AT_END
    FJPL  ElseAtEnd

    ; Shared^.IO_RESULT := PAST_END
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::PAST_END
    STO

    ; Info^.WINDOW^[0] := NUL
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDCI  Character::NUL
    STB
    UJPL  EndAtEnd

    ElseAtEnd:
    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; File^.AT_LINE_END := FALSE
    LDL   File
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO

    ; Step := 1
    LDCI  1
    STL   Step

    ; IsText := Header^.KIND_WORD.KIND = TEXT
    LDL   Header
    INC   DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EQUI
    STL   IsText

    ; IsAfterMark := FALSE
    LDCI  0
    STL   IsAfterMark

    RepeatIsDone:
    ; IF Info^.NEXT_BLOCK >= Info^.LAST_BLOCK THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    GEQI
    FJPL  ElseNextBlock

    ; Part := Header^.LAST_BYTE - Info^.NEXT_BYTE
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Part

    ; IF (Info^.NEXT_BYTE + Left) > Info^.LAST_BYTE THEN
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Left
    ADI
    LDL   Info
    IND   FileInformation::LAST_BYTE
    LEQI
    FJP   ThenNextByte
    UJPL  EndNextByte

    ThenNextByte:
    ; IF (Info^.NEXT_BYTE + Info^.RECORD_SIZE) > Info^.LAST_BYTE THEN
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    ADI
    LDL   Info
    IND   FileInformation::LAST_BYTE
    LEQI
    FJP   ThenNextByte2
    UJPL  EndNextByte

    ThenNextByte2:
    ; Info^.AT_END := TRUE
    LDL   Info
    INC   FileInformation::AT_END
    LDCI  1
    STO

    ; Info^.AT_LINE_END := TRUE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  1
    STO

    ; Info^.WINDOW^[0] := ' '
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  0
    LDCI  ' '
    STB

    ; GOTO EndAtEnd
    UJPL  EndAtEnd

    EndNextByte:
    UJPL  EndNextBlock

    ElseNextBlock:
    ; Part := 512 - Info^.NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Part

    EndNextBlock:
    ; IF Part > Left THEN
    LDL   Part
    LDL   Left
    LEQI
    FJP   ThenPart
    UJPL  EndPart

    ThenPart:
    ; Part := Left
    LDL   Left
    STL   Part

    EndPart:
    ; IF Part > 0 THEN
    LDL   Part
    LDCI  0
    LEQI
    BNOT
    FJPL  EndPart2

    ; IF Info^.RECORD_SIZE = 1 THEN
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  1
    EQUI
    FJPL  ElseRecordSize

    ; IF Info^.REPEAT_COUNT <> 0 THEN
    LDL   Info
    IND   FileInformation::REPEAT_COUNT
    LDCI  0
    EFJ   ThenRepeatCount
    UJPL  EndRepeatCount

    ThenRepeatCount:
    ; TakeBlanks
    CLP   SoftOps::TAKE_BLANKS

    EndRepeatCount:
    ; WHILE ((Left > 0) AND (Part > 0)) AND (NOT Info^.AT_LINE_END) DO
    LDL   Left
    LDCI  0
    LEQI
    BNOT
    LDL   Part
    LDCI  0
    LEQI
    BNOT
    LAND
    LDL   Info
    IND   FileInformation::AT_LINE_END
    LNOT
    LAND
    FJPL  EndLeft

    ; Letter := Info^.BUFFER[Info^.NEXT_BYTE]
    LDL   Info
    INC   FileInformation::BUFFER
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDB
    STL   Letter

    ; IF IsAfterMark THEN
    LDL   IsAfterMark
    FJPL  ElseIsAfterMark

    ; IsAfterMark := FALSE
    LDCI  0
    STL   IsAfterMark

    ; IF Letter > ' ' THEN
    LDL   Letter
    LDCI  ' '
    LEQI
    FJP   ThenLetter
    UJPL  EndLetter

    ThenLetter:
    ; Info^.REPEAT_COUNT := Letter - 32
    LDL   Info
    INC   FileInformation::REPEAT_COUNT
    LDL   Letter
    LDCI  32
    SBI
    STO

    ; TakeBlanks
    CLP   SoftOps::TAKE_BLANKS

    ; Letter := ' '
    LDCI  ' '
    STL   Letter

    EndLetter:
    UJPL  EndIsAfterMark

    ElseIsAfterMark:
    ; IF (Letter = BLANKS) AND IsText THEN
    LDL   Letter
    LDCI  Character::BLANKS
    EQUI
    LDL   IsText
    LAND
    FJPL  ElseLetter

    ; IsAfterMark := TRUE
    LDCI  1
    STL   IsAfterMark
    UJPL  EndIsAfterMark

    ElseLetter:
    ; IF Letter IN [0, 13] THEN
    LDL   Letter
    LDCI  0
    DUP1
    SRS
    LDCI  13
    DUP1
    SRS
    UNI
    INN
    FJPL  EndLetter3

    ; IF Letter = NUL THEN
    LDL   Letter
    LDCI  Character::NUL
    NFJ   ThenLetter2
    UJPL  ElseLetter2

    ThenLetter2:
    ; IF ((Info^.NEXT_BLOCK >= (Info^.LAST_BLOCK - 1)) AND IsText) OR (NOT IsText) THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    DECI
    GEQI
    LDL   IsText
    LAND
    LDL   IsText
    LNOT
    LOR
    FJPL  ElseNextBlock2

    ; Info^.AT_LINE_END := TRUE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  1
    STO

    ; Info^.AT_END := TRUE
    LDL   Info
    INC   FileInformation::AT_END
    LDCI  1
    STO

    ; Info^.NEXT_BYTE := Info^.NEXT_BYTE - 1
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    DECI
    STO
    UJPL  EndNextBlock2

    ElseNextBlock2:
    ; Info^.NEXT_BYTE := 512
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDCI  512
    STO

    ; Step := (Info^.NEXT_BLOCK MOD 2) + 1
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDCI  2
    MODI
    INCI
    STL   Step

    ; GOTO EndPart2
    UJPL  EndPart2

    EndNextBlock2:
    UJPL  EndLetter2

    ElseLetter2:
    ; Info^.AT_LINE_END := TRUE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  1
    STO

    EndLetter2:
    ; Letter := ' '
    LDCI  ' '
    STL   Letter

    EndLetter3:
    ; Left := Left - 1
    LDL   Left
    DECI
    STL   Left

    ; Letters^[Place] := Letter
    LDL   Letters
    LDL   Place
    LDL   Letter
    STB

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    EndIsAfterMark:
    ; Info^.NEXT_BYTE := Info^.NEXT_BYTE + 1
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    INCI
    STO

    ; Part := Part - 1
    LDL   Part
    DECI
    STL   Part

    ; File^.WINDOW^[0] := Letter
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDL   Letter
    STB
    UJPL  EndRepeatCount

    EndLeft:
    UJPL  EndPart2

    ElseRecordSize:
    ; MOVELEFT(Info^.BUFFER, Info^.NEXT_BYTE, Letters, Place, Part)
    LDL   Info
    INC   FileInformation::BUFFER
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Letters
    LDL   Place
    LDL   Part
    CXG   KERNEL, Kernel::MOVELEFT

    ; Info^.NEXT_BYTE := Info^.NEXT_BYTE + Part
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Part
    ADI
    STO

    ; Place := Place + Part
    LDL   Place
    LDL   Part
    ADI
    STL   Place

    ; Left := Left - Part
    LDL   Left
    LDL   Part
    SBI
    STL   Left

    EndPart2:
    ; IsDone := (Left <= 0) OR Info^.AT_LINE_END
    LDL   Left
    LDCI  0
    LEQI
    LDL   Info
    IND   FileInformation::AT_LINE_END
    LOR
    STL   IsDone

    ; IF NOT IsDone THEN
    LDL   IsDone
    FJP   ThenIsDone
    UJPL  EndIsDone

    ThenIsDone:
    ; IF Info^.NEXT_BYTE >= 512 THEN
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDCI  512
    GEQI
    FJPL  EndIsDone

    ; IF Info^.UNIT IN ChangedUnits THEN
    LDL   Info
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(Info^.VOLUME, Info^.UNIT)
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    LDL   Info
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; IF Info^.BUFFER_CHANGED THEN
    LDL   Info
    IND   FileInformation::BUFFER_CHANGED
    FJPL  EndBufferChanged

    ; Info^.BUFFER_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  0
    STO

    ; Info^.IS_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  1
    STO

    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, (Header^.FIRST_BLOCK + Info^.NEXT_BLOCK) - 1, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenBufferChanged
    UJPL  EndBufferChanged

    ThenBufferChanged:
    ; GOTO EndAtEnd
    UJPL  EndAtEnd

    EndBufferChanged:
    ; UNITREAD(Info^.UNIT, Info^.BUFFER, 0, 512, Header^.FIRST_BLOCK + Info^.NEXT_BLOCK, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; GOTO EndAtEnd
    UJPL  EndAtEnd

    EndIoresult:
    ; Info^.NEXT_BLOCK := Info^.NEXT_BLOCK + Step
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Step
    ADI
    STO

    ; Info^.NEXT_BYTE := 0
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDCI  0
    STO

    EndIsDone:
    ; UNTIL IsDone
    LDL   IsDone
    FJPL  RepeatIsDone

    EndAtEnd:
    ; Result := Count - Left
    LDL   Count
    LDL   Left
    SBI
    STL   Result

    Exit:
    RPU   15
.endproc

    .byte $00, $04             ; not used

;; Writes bytes to a file on a disk, through its buffer. In a text a line that would go over the end of a page moves
;; to the next page, and NULs fill the last one, unless the line is as long as the page's second block.
.proc WriteBuffered
    ; PROCEDURE WriteBuffered(File: ^FileInformation; Letters: ^ARRAY[1] OF CHAR; Place: INTEGER; Count: INTEGER)
    File = 272      ; ^FileInformation: the file
    Letters = 271   ; ^ARRAY[1] OF CHAR: the bytes
    Place = 270     ; INTEGER: the first one's place there
    Count = 269     ; INTEGER: how many
    OldBlock = 1    ; INTEGER: the file's next block before
    OldByte = 2     ; INTEGER: the place in the buffer before
    Part = 3        ; INTEGER: the bytes to put into the buffer
    Room = 4        ; INTEGER: the room there
    From = 5        ; INTEGER: the place of the next byte
    Left = 6        ; INTEGER: the bytes still to do
    LineLength = 7  ; INTEGER: the characters of the line that moves
    IsDone = 8      ; BOOLEAN: all were written
    IsText = 9      ; BOOLEAN: the file is a text
    Line = 10       ; ARRAY[514] OF CHAR: the line that moves
    Info = 267      ; ^FileInformation: the file
    Header = 268    ; ^DirectoryEntry: its entry

    ProcedureHeader Exit, 268

    ; Info := File
    LDL   File
    STL   Info

    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; OldBlock := Info^.NEXT_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STL   OldBlock

    ; OldByte := Info^.NEXT_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STL   OldByte

    ; Left := Count
    LDL   Count
    STL   Left

    ; From := Place
    LDL   Place
    STL   From

    ; IsText := (Info^.RECORD_SIZE = 1) AND (Header^.KIND_WORD.KIND = TEXT)
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  1
    EQUI
    LDL   Header
    INC   DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EQUI
    LAND
    STL   IsText

    RepeatIsDone:
    ; IF (Header^.FIRST_BLOCK + Info^.NEXT_BLOCK) = Header^.END_BLOCK THEN
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    NFJ   ThenFirstBlock
    UJPL  ElseFirstBlock

    ThenFirstBlock:
    ; IF (Info^.NEXT_BYTE + Left) > Header^.LAST_BYTE THEN
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Left
    ADI
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    LEQI
    FJP   ThenNextByte
    UJPL  ElseNextByte

    ThenNextByte:
    ; IF CannotExtend(File) THEN
    LDCI  0
    LDL   File
    CXG   PASCALIO, PascalIo::CANNOT_EXTEND
    FJPL  EndCannotExtend

    ; Shared^.IO_RESULT := NO_ROOM
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ROOM
    STO

    ; GOTO UpdateState
    UJPL  UpdateState
    .byte $8B, $0A, $00                ; a jump that nothing reaches

    EndCannotExtend:
    ; Room := 512 - Info^.NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Room
    UJPL  EndNextByte

    ElseNextByte:
    ; Room := Header^.LAST_BYTE - Info^.NEXT_BYTE
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Room

    EndNextByte:
    UJPL  EndFirstBlock

    ElseFirstBlock:
    ; IF (Header^.FIRST_BLOCK + Info^.NEXT_BLOCK) > Header^.END_BLOCK THEN
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LEQI
    FJP   ThenFirstBlock2
    UJPL  ElseFirstBlock2

    ThenFirstBlock2:
    ; IF CannotExtend(File) THEN
    LDCI  0
    LDL   File
    CXG   PASCALIO, PascalIo::CANNOT_EXTEND
    FJPL  EndCannotExtend2

    ; Shared^.IO_RESULT := NO_ROOM
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ROOM
    STO

    ; Info^.BUFFER_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  0
    STO

    ; Info^.NEXT_BLOCK := OldBlock
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDL   OldBlock
    STO

    ; Info^.NEXT_BYTE := OldByte
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   OldByte
    STO

    ; GOTO UpdateState
    UJPL  UpdateState
    .byte $8B, $0A, $00                ; a jump that nothing reaches

    EndCannotExtend2:
    ; Room := 512 - Info^.NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Room
    UJPL  EndFirstBlock

    ElseFirstBlock2:
    ; Room := 512 - Info^.NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    STL   Room

    EndFirstBlock:
    ; Part := Left
    LDL   Left
    STL   Part

    ; IF Part >= Room THEN
    LDL   Part
    LDL   Room
    GEQI
    FJPL  EndPart

    ; Part := Room
    LDL   Room
    STL   Part

    ; IF IsText AND (NOT ODD(Info^.NEXT_BLOCK)) THEN
    LDL   IsText
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LNOT
    LAND
    FJPL  EndPart

    ; Part := Part - 1
    LDL   Part
    DECI
    STL   Part

    EndPart:
    ; IF Part > 0 THEN
    LDL   Part
    LDCI  0
    LEQI
    FJP   ThenPart
    UJPL  EndPart2

    ThenPart:
    ; Info^.BUFFER_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  1
    STO

    ; MOVELEFT(Letters, From, Info^.BUFFER, Info^.NEXT_BYTE, Part)
    LDL   Letters
    LDL   From
    LDL   Info
    INC   FileInformation::BUFFER
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Part
    CXG   KERNEL, Kernel::MOVELEFT

    ; Info^.NEXT_BYTE := Info^.NEXT_BYTE + Part
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Part
    ADI
    STO

    ; From := From + Part
    LDL   From
    LDL   Part
    ADI
    STL   From

    ; Left := Left - Part
    LDL   Left
    LDL   Part
    SBI
    STL   Left

    EndPart2:
    ; IsDone := Left = 0
    LDL   Left
    LDCI  0
    EQUI
    STL   IsDone

    ; IF NOT IsDone THEN
    LDL   IsDone
    LNOT
    FJPL  EndIsDone

    ; LineLength := 0
    LDCI  0
    STL   LineLength

    ; IF Info^.BUFFER_CHANGED THEN
    LDL   Info
    IND   FileInformation::BUFFER_CHANGED
    FJPL  EndBufferChanged

    ; Info^.BUFFER_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  0
    STO

    ; Info^.IS_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  1
    STO

    ; IF IsText AND (NOT ODD(Info^.NEXT_BLOCK)) THEN
    LDL   IsText
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LNOT
    LAND
    FJPL  EndIsText

    ; LineLength := (-SCAN(-511, 0, 13, Info^.BUFFER, 511 - 1, 0)) MOD 511
    LDCI  0
    LDCI  511
    NGI
    LDCI  0
    LDCI  13
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  511
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    NGI
    LDCI  511
    MODI
    STL   LineLength

    ; MOVELEFT(Info^.BUFFER, 511 - LineLength, Line, 0, LineLength)
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  511
    LDL   LineLength
    SBI
    LLA   Line
    LDCI  0
    LDL   LineLength
    CXG   KERNEL, Kernel::MOVELEFT

    ; FILLCHAR(Info^.BUFFER, 511 - LineLength, LineLength + 1, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  511
    LDL   LineLength
    SBI
    LDL   LineLength
    INCI
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndIsText:
    ; IF Info^.UNIT IN ChangedUnits THEN
    LDL   Info
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit

    ; CheckVolume(Info^.VOLUME, Info^.UNIT)
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    LDL   Info
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit:
    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, (Header^.FIRST_BLOCK + Info^.NEXT_BLOCK) - 1, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenBufferChanged
    UJPL  EndBufferChanged

    ThenBufferChanged:
    ; GOTO UpdateState
    UJPL  UpdateState

    EndBufferChanged:
    ; IF Info^.NEXT_BLOCK < Info^.LAST_BLOCK THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    GEQI
    FJP   ThenNextBlock
    UJPL  ElseNextBlock

    ThenNextBlock:
    ; IF Info^.UNIT IN ChangedUnits THEN
    LDL   Info
    IND   FileInformation::UNIT
    LAE   KERNEL, KernelData::ChangedUnits
    LDM   3
    LDCI  3
    INN
    FJPL  EndUnit2

    ; CheckVolume(Info^.VOLUME, Info^.UNIT)
    LDL   Info
    INC   FileInformation::VOLUME
    LDCN
    LDL   Info
    IND   FileInformation::UNIT
    CXG   KERNEL, Kernel::CHECK_VOLUME

    EndUnit2:
    ; UNITREAD(Info^.UNIT, Info^.BUFFER, 0, 512, Header^.FIRST_BLOCK + Info^.NEXT_BLOCK, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD
    UJPL  EndNextBlock

    ElseNextBlock:
    ; FILLCHAR(Info^.BUFFER, 0, 512, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndNextBlock:
    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; GOTO UpdateState
    UJPL  UpdateState

    EndIoresult:
    ; MOVELEFT(Line, 0, Info^.BUFFER, 0, LineLength)
    LLA   Line
    LDCI  0
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDL   LineLength
    CXG   KERNEL, Kernel::MOVELEFT

    ; Info^.NEXT_BLOCK := Info^.NEXT_BLOCK + 1
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    INCI
    STO

    ; Info^.NEXT_BYTE := LineLength
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   LineLength
    STO

    EndIsDone:
    ; UNTIL IsDone
    LDL   IsDone
    FJPL  RepeatIsDone

    UpdateState:
    ; Info^.AT_END := ((Header^.FIRST_BLOCK + Info^.NEXT_BLOCK) >= Header^.END_BLOCK) AND (Info^.NEXT_BYTE >=
    ;   Header^.LAST_BYTE)
    LDL   Info
    INC   FileInformation::AT_END
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    GEQI
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    GEQI
    LAND
    STO

    ; Info^.AT_LINE_END := Info^.AT_END
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDL   Info
    IND   FileInformation::AT_END
    STO

    Exit:
    RPU   272
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <SoftOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <SoftOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (TakeBlanks + 2 - SegmentStart) / 2 ; 4
    .dbyt (WriteBuffered + 2 - SegmentStart) / 2 ; 3
    .dbyt (ReadBuffered + 2 - SegmentStart) / 2 ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where <SoftOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <SoftOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "PASCALIO", 5, 0
    SegmentReference "EXTRAIO ", 4, 0
    SegmentReference "SCREENOP", 3, 0
    SegmentReference "        ", 0, 0

.endscope
