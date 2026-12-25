; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: files and directories.

;; FILEOPS: opens and closes files, and changes the entries in directories.
.scope FileOpsCode

.using FileOpsSegments

;; Where <FileOpsCode> starts.
SegmentStart:
    SegmentHeader "FILEOPS ", SegmentStart, 0, 0

;; The variables of <MakeFile>, which procedures inside it use too.
.scope MakeFileFrame

;; ^STRING[15]: its name
Title = 24

;; INTEGER: see <Open>
Length = 23

;; <FileKind>: its kind
Kind = 22

;; ^<Directory>: the directory
Directory = 21

;; INTEGER: its place, or 0 when there is no room
Result = 25

;; INTEGER: the entry after the second largest room
SecondIndex = 1

;; INTEGER: the entry after the room for the file
Place = 2

;; INTEGER: the files
Count = 3

;; INTEGER: the entry
Index = 4

;; BOOLEAN: half of the largest room, or the second largest
IsHalf = 5

;; INTEGER: the blocks of the second largest
SecondSize = 6

;; <DirectoryEntry>: the new entry
New = 7

;; INTEGER: the last entry
Last = 20

.endscope

;; Takes a file's name apart: *, volume:, title and [length].
.proc ScanName
    ; FUNCTION ScanName(NamePlace: WORD; Volume: ^STRING[7]; Title: ^STRING[15]; Length: ^INTEGER; Kind: ^FileKind):
    ;     BOOLEAN
    NamePlace = 92  ; WORD: the name
    NameRec = 91    ; WORD: its segment
    Volume = 90     ; ^STRING[7]: gets the volume
    Title = 89      ; ^STRING[15]: gets the name in the directory
    Length = 88     ; ^INTEGER: gets the length: 0 without one, -1 for *
    Kind = 87       ; ^FileKind: gets the kind
    Result = 93     ; BOOLEAN: whether it is a name
    End = 1         ; INTEGER: the place of ]
    Place = 2       ; INTEGER: a place in the name
    Letter = 3      ; CHAR: the character there
    IsGood = 4      ; BOOLEAN: the length is right
    Temp = 5        ; STRING[80]: a text in work
    Name = 46       ; STRING[80]: the rest of the name

    ProcedureHeader Exit, 86

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   80

    ; Volume^ := ''
    LDL   Volume
    LCO   ScanNameText
    ASTR  1, 7

    ; Title^ := ''
    LDL   Title
    LCO   ScanNameText2
    ASTR  1, 15

    ; Length^ := 0
    LDL   Length
    LDCI  0
    STO

    ; Kind^ := UNTYPED
    LDL   Kind
    LDCI  FileKind::UNTYPED
    STO

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; Place := 1
    LDCI  1
    STL   Place

    WhilePlace:
    ; WHILE Place <= LENGTH(Name) DO
    LDL   Place
    LLA   Name
    LDCI  0
    LDB
    LEQI
    FJPL  EndPlace

    ; Letter := Name[Place]
    LLA   Name
    LDL   Place
    LDB
    STL   Letter

    ; IF Letter <= ' ' THEN
    LDL   Letter
    LDCI  ' '
    LEQI
    FJPL  ElseLetter

    ; Delete(Name, Place, 1)
    LLA   Name
    LDL   Place
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE
    UJPL  EndLetter2

    ElseLetter:
    ; IF Letter IN ['a'..'z'] THEN
    LDL   Letter
    LDC   ScanNameSet, 8
    LDCI  8
    INN
    FJPL  EndLetter

    ; Name[Place] := (Letter - 'a') + 65
    LLA   Name
    LDL   Place
    LDL   Letter
    LDCI  'a'
    SBI
    LDCI  65
    ADI
    STB

    EndLetter:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    EndLetter2:
    UJPL  WhilePlace

    EndPlace:
    ; IF LENGTH(Name) > 0 THEN
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    FJPL  Exit

    ; IF Name[1] = '*' THEN
    LLA   Name
    LDCI  1
    LDB
    LDCI  '*'
    NFJ   ThenName
    UJPL  EndName

    ThenName:
    ; Volume^ := SystemVolume
    LDL   Volume
    LAE   KERNEL, KernelData::SystemVolume
    ASTR  0, 7

    ; Delete(Name, 1, 1)
    LLA   Name
    LDCI  1
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE

    EndName:
    ; Place := Find(':', Name)
    LDCI  0
    LCO   ScanNameText3
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   Place

    ; IF Place <= 1 THEN
    LDL   Place
    LDCI  1
    LEQI
    FJPL  ElsePlace

    ; IF LENGTH(Volume^) = 0 THEN
    LDL   Volume
    LDCI  0
    LDB
    LDCI  0
    NFJ   ThenLength
    UJPL  EndLength

    ThenLength:
    ; Volume^ := PrefixVolume
    LDL   Volume
    LAE   KERNEL, KernelData::PrefixVolume
    ASTR  0, 7

    EndLength:
    ; IF Place = 1 THEN
    LDL   Place
    LDCI  1
    NFJ   ThenPlace
    UJPL  EndPlace2

    ThenPlace:
    ; Delete(Name, 1, 1)
    LLA   Name
    LDCI  1
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE

    EndPlace2:
    UJPL  EndPlace3

    ElsePlace:
    ; IF (Place - 1) <= 7 THEN
    LDL   Place
    DECI
    LDCI  7
    LEQI
    FJPL  EndPlace3

    ; Copy(Name, Temp, 1, Place - 1)
    ; Volume^ := Temp
    LDL   Volume
    LLA   Name
    LDCN
    LLA   Temp
    LDCI  1
    LDL   Place
    DECI
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 7

    ; Delete(Name, 1, Place)
    LLA   Name
    LDCI  1
    LDL   Place
    CXG   STRINGOP, StringOps::DELETE

    EndPlace3:
    ; IF LENGTH(Volume^) > 0 THEN
    LDL   Volume
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    FJPL  Exit

    ; Place := Find('[', Name)
    LDCI  0
    LCO   ScanNameText4
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   Place

    ; IF Place > 0 THEN
    LDL   Place
    LDCI  0
    LEQI
    FJP   ThenPlace2
    UJPL  ElsePlace2

    ThenPlace2:
    ; Place := Place - 1
    LDL   Place
    DECI
    STL   Place
    UJPL  EndPlace4

    ElsePlace2:
    ; Place := LENGTH(Name)
    LLA   Name
    LDCI  0
    LDB
    STL   Place

    EndPlace4:
    ; IF Place <= 15 THEN
    LDL   Place
    LDCI  15
    LEQI
    FJPL  Exit

    ; IF Place > 0 THEN
    LDL   Place
    LDCI  0
    LEQI
    FJP   ThenPlace3
    UJPL  EndPlace5

    ThenPlace3:
    ; Copy(Name, Temp, 1, Place)
    ; Title^ := Temp
    LDL   Title
    LLA   Name
    LDCN
    LLA   Temp
    LDCI  1
    LDL   Place
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 15

    ; Delete(Name, 1, Place)
    LLA   Name
    LDCI  1
    LDL   Place
    CXG   STRINGOP, StringOps::DELETE

    EndPlace5:
    ; IsGood := LENGTH(Name) = 0
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    EQUI
    STL   IsGood

    ; IF NOT IsGood THEN
    LDL   IsGood
    FJP   ThenIsGood
    UJPL  EndIsGood2

    ThenIsGood:
    ; End := Find(']', Name)
    LDCI  0
    LCO   ScanNameText5
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   End

    ; IsGood := End = 2
    LDL   End
    LDCI  2
    EQUI
    STL   IsGood

    ; IF (NOT IsGood) AND (End > 2) THEN
    LDL   IsGood
    LNOT
    LDL   End
    LDCI  2
    LEQI
    BNOT
    LAND
    FJPL  EndIsGood2

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    ; Place := 2
    LDCI  2
    STL   Place

    RepeatPlace:
    ; Letter := Name[Place]
    LLA   Name
    LDL   Place
    LDB
    STL   Letter

    ; IsGood := Letter IN Digits
    LDL   Letter
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    STL   IsGood

    ; IF IsGood THEN
    LDL   IsGood
    FJPL  EndIsGood

    ; Length^ := (Length^ * 10) + (Letter - '0')
    LDL   Length
    LDL   Length
    IND   0
    LDCI  10
    MPI
    LDL   Letter
    LDCI  '0'
    SBI
    ADI
    STO

    EndIsGood:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; UNTIL (Place = End) OR (NOT IsGood)
    LDL   Place
    LDL   End
    EQUI
    LDL   IsGood
    LNOT
    LOR
    FJPL  RepeatPlace

    ; IF (Place = 3) AND (End = 3) THEN
    LDL   Place
    LDCI  3
    EQUI
    LDL   End
    LDCI  3
    EQUI
    LAND
    FJPL  EndIsGood2

    ; IF Name[Place - 1] = '*' THEN
    LLA   Name
    LDL   Place
    DECI
    LDB
    LDCI  '*'
    NFJ   ThenIsGood2
    UJPL  EndIsGood2

    ThenIsGood2:
    ; Length^ := -1
    LDL   Length
    LDCI  1
    NGI
    STO

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    EndIsGood2:
    ; Result := IsGood
    LDL   IsGood
    STL   Result

    ; IF IsGood AND (LENGTH(Title^) > 5) THEN
    LDL   IsGood
    LDL   Title
    LDCI  0
    LDB
    LDCI  5
    LEQI
    BNOT
    LAND
    FJPL  Exit

    ; Copy(Title, Temp, LENGTH(Title^) - 4, 5)
    ; Name := Temp
    LLA   Name
    LDL   Title
    LDCN
    LLA   Temp
    LDL   Title
    LDCI  0
    LDB
    LDCI  4
    SBI
    LDCI  5
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 80

    ; IF Name = '.TEXT' THEN
    LLA   Name
    LCO   TextText
    EQSTR 1, 0
    FJPL  ElseName

    ; Kind^ := TEXT
    LDL   Kind
    LDCI  FileKind::TEXT
    STO
    UJPL  Exit

    ElseName:
    ; IF Name = '.CODE' THEN
    LLA   Name
    LCO   CodeText
    EQSTR 1, 0
    FJPL  ElseName2

    ; Kind^ := CODE
    LDL   Kind
    LDCI  FileKind::CODE
    STO
    UJPL  Exit

    ElseName2:
    ; IF Name = '.BACK' THEN
    LLA   Name
    LCO   BackText
    EQSTR 1, 0
    FJPL  ElseName3

    ; Kind^ := TEXT
    LDL   Kind
    LDCI  FileKind::TEXT
    STO
    UJPL  Exit

    ElseName3:
    ; IF Name = '.INFO' THEN
    LLA   Name
    LCO   InfoText
    EQSTR 1, 0
    FJPL  ElseName4

    ; Kind^ := INFORMATION
    LDL   Kind
    LDCI  FileKind::INFORMATION
    STO
    UJPL  Exit

    ElseName4:
    ; IF Name = '.GRAF' THEN
    LLA   Name
    LCO   GrafText
    EQSTR 1, 0
    FJPL  ElseName5

    ; Kind^ := GRAPHICS
    LDL   Kind
    LDCI  FileKind::GRAPHICS
    STO
    UJPL  Exit

    ElseName5:
    ; IF Name = '.FOTO' THEN
    LLA   Name
    LCO   FotoText
    EQSTR 1, 0
    FJPL  Exit

    ; Kind^ := PHOTO
    LDL   Kind
    LDCI  FileKind::PHOTO
    STO

    Exit:
    RPU   92
.endproc

    .byte $00                  ; not used

;; Exchanges the bytes of a word.
.proc SwapWord
    ; PROCEDURE SwapWord(Word: ^ARRAY[2] OF CHAR)
    Word = 2   ; ^ARRAY[2] OF CHAR: the word
    First = 1  ; ARRAY[2] OF CHAR: its first byte

    ProcedureHeader Exit, 1

    ; First[0] := Word^[0]
    LLA   First
    LDCI  0
    LDL   Word
    LDCI  0
    LDB
    STB

    ; Word^[0] := Word^[1]
    LDL   Word
    LDCI  0
    LDL   Word
    LDCI  1
    LDB
    STB

    ; Word^[1] := First[0]
    LDL   Word
    LDCI  1
    LLA   First
    LDCI  0
    LDB
    STB

    Exit:
    RPU   2
.endproc

;; Changes a directory to the other order of bytes.
.proc SwapDirectory
    ; PROCEDURE SwapDirectory(DirectoryPlace: ^^Directory)
    DirectoryPlace = 6  ; ^^Directory: the directory's address
    Index = 1           ; INTEGER: the entry
    Directory = 2       ; ^Directory: the directory
    Last = 3            ; INTEGER: the last entry
    Words = 4           ; ^ARRAY[13] OF INTEGER: the entry's words
    Rest = 5            ; ^ARRAY[10] OF INTEGER: its words from the name on

    ProcedureHeader Exit, 5

    ; Directory := DirectoryPlace^
    LLA   Directory
    LDL   DirectoryPlace
    IND   0
    STO

    ; FOR Index := 0 TO 77 DO
    LDCI  0
    LDCI  77
    STL   Last
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Last
    LEQI
    FJPL  Exit

    ; Words := @Directory^.ENTRIES[Index]
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    STL   Words

    ; SwapWord(Words)
    LDL   Words
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Words^.1)
    LDL   Words
    INC   1
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Words^.2)
    LDL   Words
    INC   2
    CLP   FileOps::SWAP_WORD

    ; Rest := @Words^.3
    LDL   Words
    INC   3
    STL   Rest

    ; IF Index = 0 THEN
    LDL   Index
    LDCI  0
    NFJ   ThenIndex
    UJPL  ElseIndex

    ThenIndex:
    ; SwapWord(Rest^.4)
    LDL   Rest
    INC   4
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Rest^.5)
    LDL   Rest
    INC   5
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Rest^.6)
    LDL   Rest
    INC   6
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Rest^.7)
    LDL   Rest
    INC   7
    CLP   FileOps::SWAP_WORD
    UJPL  EndIndex

    ElseIndex:
    ; SwapWord(Rest^.8)
    LDL   Rest
    INC   8
    CLP   FileOps::SWAP_WORD

    ; SwapWord(Rest^.9)
    LDL   Rest
    INC   9
    CLP   FileOps::SWAP_WORD

    EndIndex:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    Exit:
    RPU   6
.endproc

    .byte $00                  ; not used

;; Writes a directory on its disk, after a check that it is still the same disk.
.proc WriteDirectory
    ; PROCEDURE WriteDirectory(Unit: INTEGER; Directory: ^Directory)
    Unit = 22       ; INTEGER: the unit
    Directory = 21  ; ^Directory: the directory
    Low = 1         ; INTEGER: the clock's lower word
    High = 2        ; INTEGER: its upper word
    Count = 3       ; INTEGER: the entries
    EndBlock = 4    ; INTEGER: the block after the directory
    IsRight = 5     ; BOOLEAN: it is the disk
    OnDisk = 6      ; VolumeEntry: the disk's own entry
    Entry = 19      ; ^UnitEntry: the unit
    Own = 20        ; ^VolumeEntry: the directory's own entry

    ProcedureHeader Exit, 20

    ; Entry := @Units[Unit]
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Entry

    ; Own := @Directory^.ENTRIES[0]
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    STL   Own

    ; IsRight := (Entry^ = Own^.VOLUME) AND (Own^.KIND_WORD.KIND IN [UNTYPED, SECURE])
    LDL   Entry
    LDL   Own
    INC   VolumeEntry::VOLUME
    EQSTR 0, 0
    LDL   Own
    INC   VolumeEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  257
    LDCI  1
    INN
    LAND
    STL   IsRight

    ; IF NOT IsRight THEN
    LDL   IsRight
    FJP   ThenIsRight
    UJPL  EndIsRight

    ThenIsRight:
    ; CheckVolume(Own^.VOLUME, Unit)
    LDL   Own
    INC   VolumeEntry::VOLUME
    LDCN
    LDL   Unit
    CXG   KERNEL, Kernel::CHECK_VOLUME

    ; IsRight := (Entry^ = Own^.VOLUME) AND (Own^.KIND_WORD.KIND IN [UNTYPED, SECURE])
    LDL   Entry
    LDL   Own
    INC   VolumeEntry::VOLUME
    EQSTR 0, 0
    LDL   Own
    INC   VolumeEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  257
    LDCI  1
    INN
    LAND
    STL   IsRight

    EndIsRight:
    ; IF IsRight THEN
    LDL   IsRight
    FJPL  EndIsRight3

    ; TIME(High, Low)
    LLA   High
    LLA   Low
    CXG   KERNEL, Kernel::TIME

    ; IsRight := (((Low - Own^.LOAD_TIME) <= 300) AND ((Low - Own^.LOAD_TIME) >= 0)) AND Shared^.MISCELLANEOUS.HAS_CLOCK
    LDL   Low
    LDL   Own
    IND   VolumeEntry::LOAD_TIME
    SBI
    LDCI  300
    LEQI
    LDL   Low
    LDL   Own
    IND   VolumeEntry::LOAD_TIME
    SBI
    LDCI  0
    GEQI
    LAND
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::HAS_CLOCK_WIDTH
    LDCI  MiscellaneousFlagsBits::HAS_CLOCK_BIT
    LDP
    LAND
    STL   IsRight

    ; IF NOT IsRight THEN
    LDL   IsRight
    FJP   ThenIsRight2
    UJPL  EndIsRight2

    ThenIsRight2:
    ; UNITREAD(Unit, OnDisk, 0, 26, 2, 0)
    LDL   Unit
    LLA   OnDisk
    LDCI  0
    LDCI  26
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   ThenIsRight3
    UJPL  EndIsRight2

    ThenIsRight3:
    ; IsRight := Own^.VOLUME = OnDisk.VOLUME
    LDL   Own
    INC   VolumeEntry::VOLUME
    LLA   OnDisk + VolumeEntry::VOLUME
    EQSTR 0, 0
    STL   IsRight

    EndIsRight2:
    ; IF IsRight THEN
    LDL   IsRight
    FJPL  EndIsRight3

    ; Own^.FIRST_BLOCK := 0
    LDL   Own
    LDCI  0
    STO

    ; EndBlock := Own^.END_BLOCK
    LDL   Own
    IND   VolumeEntry::END_BLOCK
    STL   EndBlock

    ; Count := Own^.FILES + 1
    LDL   Own
    IND   VolumeEntry::FILES
    INCI
    STL   Count

    ; IF IsSwapped THEN
    LDE   KERNEL, KernelData::IsSwapped
    FJPL  EndIsSwapped

    ; SwapDirectory(Directory)
    LLA   Directory
    CGP   FileOps::SWAP_DIRECTORY

    EndIsSwapped:
    ; UNITWRITE(Unit, Directory, 0, Count * 26, 2, 0)
    LDL   Unit
    LDL   Directory
    LDCI  0
    LDL   Count
    LDCI  26
    MPI
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; IsRight := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsRight

    ; IF EndBlock = 10 THEN
    LDL   EndBlock
    LDCI  10
    NFJ   ThenEndBlock
    UJPL  EndEndBlock

    ThenEndBlock:
    ; UNITWRITE(Unit, Directory, 0, Count * 26, 6, 0)
    LDL   Unit
    LDL   Directory
    LDCI  0
    LDL   Count
    LDCI  26
    MPI
    LDCI  6
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndEndBlock:
    ; IF IsSwapped THEN
    LDE   KERNEL, KernelData::IsSwapped
    FJPL  EndIsSwapped2

    ; SwapDirectory(Directory)
    LLA   Directory
    CGP   FileOps::SWAP_DIRECTORY

    EndIsSwapped2:
    ; IF IsRight THEN
    LDL   IsRight
    FJPL  EndIsRight3

    ; TIME(High, Own^.LOAD_TIME)
    LLA   High
    LDL   Own
    INC   VolumeEntry::LOAD_TIME
    CXG   KERNEL, Kernel::TIME

    EndIsRight3:
    ; IF NOT IsRight THEN
    LDL   IsRight
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Entry^ := ''
    LDL   Entry
    LCO   WriteDirectoryText
    ASTR  1, 7

    ; Entry^.BLOCKS := 32767
    LDL   Entry
    INC   UnitEntry::BLOCKS
    LDCI  32767
    STO

    Exit:
    RPU   22
.endproc

    .byte $04                  ; not used

;; Reads a unit's directory into <Syscom::DIRECTORY>. If it is another volume than before, checks it: a wrong entry is
;; taken out, also on the disk.
.proc ReadDirectory
    ; FUNCTION ReadDirectory(Unit: INTEGER): BOOLEAN
    Unit = 10    ; INTEGER: the unit
    Result = 11  ; BOOLEAN: whether there is one
    Index = 1    ; INTEGER: the entry
    IsGood = 2   ; BOOLEAN: the result
    High = 3     ; INTEGER: the clock's upper word
    Count = 4    ; INTEGER: the entries
    Common = 5   ; ^Syscom: <KernelData::Shared>
    Flags = 6    ; ^MiscellaneousFlags: its flags
    Place = 7    ; ^UnitEntry: the unit
    Own = 8      ; ^VolumeEntry: the directory's own entry
    Entry = 9    ; ^DirectoryEntry: the entry

    ProcedureHeader Exit, 9

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; Common := Shared
    LDE   KERNEL, KernelData::Shared
    STL   Common

    ; Flags := @Common^.MISCELLANEOUS
    LDL   Common
    INC   Syscom::MISCELLANEOUS
    STL   Flags

    ; Place := @Units[Unit]
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Place

    ; IF Common^.DIRECTORY = NIL THEN
    LDL   Common
    IND   Syscom::DIRECTORY
    LDCN
    NFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; New(Common^.DIRECTORY, 1014)
    LDL   Common
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   HEAPOPS, HeapOps::NEW

    EndDirectory:
    ; UNITREAD(Unit, Common^.DIRECTORY, 0, 2028, 2, 0)
    LDL   Unit
    LDL   Common
    IND   Syscom::DIRECTORY
    LDCI  0
    LDCI  2028
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IsGood := Common^.IO_RESULT = NO_ERROR
    LDL   Common
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsGood

    ; IF IsGood THEN
    LDL   IsGood
    FJPL  EndIsGood

    ; Own := @Common^.DIRECTORY^.ENTRIES[0]
    LDL   Common
    IND   Syscom::DIRECTORY
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    STL   Own

    ; IF (Own^.END_BLOCK <> 6) AND (Own^.END_BLOCK <> 10) THEN
    LDL   Own
    IND   VolumeEntry::END_BLOCK
    LDCI  6
    NEQI
    LDL   Own
    IND   VolumeEntry::END_BLOCK
    LDCI  10
    NEQI
    LAND
    FJPL  ElseEndBlock

    ; SwapDirectory(Common^.DIRECTORY)
    LDL   Common
    INC   Syscom::DIRECTORY
    CGP   FileOps::SWAP_DIRECTORY

    ; IsSwapped := TRUE
    LDCI  1
    STE   KERNEL, KernelData::IsSwapped
    UJPL  EndEndBlock

    ElseEndBlock:
    ; IsSwapped := FALSE
    LDCI  0
    STE   KERNEL, KernelData::IsSwapped

    EndEndBlock:
    ; IsGood := FALSE
    LDCI  0
    STL   IsGood

    ; IF (Own^.FIRST_BLOCK = 0) AND (((Flags^.USER_KIND = BOOKER) OR ((Flags^.USER_KIND IN [QUIZ, PSYSTEM_QUIZ]) AND
    ;   (Own^.KIND_WORD.KIND = SECURE))) OR ((Flags^.USER_KIND = NORMAL) AND (Own^.KIND_WORD.KIND = UNTYPED))) THEN
    LDL   Own
    IND   VolumeEntry::FIRST_BLOCK
    LDCI  0
    EQUI
    LDL   Flags
    LDCI  MiscellaneousFlagsBits::USER_KIND_WIDTH
    LDCI  MiscellaneousFlagsBits::USER_KIND_BIT
    LDP
    LDCI  UserKind::BOOKER
    EQUI
    LDL   Flags
    LDCI  MiscellaneousFlagsBits::USER_KIND_WIDTH
    LDCI  MiscellaneousFlagsBits::USER_KIND_BIT
    LDP
    LDCI  10
    LDCI  1
    INN
    LDL   Own
    INC   VolumeEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::SECURE
    EQUI
    LAND
    LOR
    LDL   Flags
    LDCI  MiscellaneousFlagsBits::USER_KIND_WIDTH
    LDCI  MiscellaneousFlagsBits::USER_KIND_BIT
    LDP
    LDCI  UserKind::NORMAL
    EQUI
    LDL   Own
    INC   VolumeEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::UNTYPED
    EQUI
    LAND
    LOR
    LAND
    FJPL  EndFirstBlock

    ; IF (((LENGTH(Own^.VOLUME) > 0) AND (LENGTH(Own^.VOLUME) <= 7)) AND (Own^.FILES >= 0)) AND (Own^.FILES <= 77) THEN
    LDL   Own
    INC   VolumeEntry::VOLUME
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    LDL   Own
    INC   VolumeEntry::VOLUME
    LDCI  0
    LDB
    LDCI  7
    LEQI
    LAND
    LDL   Own
    IND   VolumeEntry::FILES
    LDCI  0
    GEQI
    LAND
    LDL   Own
    IND   VolumeEntry::FILES
    LDCI  77
    LEQI
    LAND
    FJPL  EndFirstBlock

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    ; IF Own^.VOLUME <> Place^ THEN
    LDL   Own
    INC   VolumeEntry::VOLUME
    LDL   Place
    EQSTR 0, 0
    FJP   ThenFirstBlock
    UJPL  EndFirstBlock

    ThenFirstBlock:
    ; Index := 1
    LDCI  1
    STL   Index

    WhileIndex:
    ; WHILE Index <= Own^.FILES DO
    LDL   Index
    LDL   Own
    IND   VolumeEntry::FILES
    LEQI
    FJPL  EndIndex

    ; Entry := @Common^.DIRECTORY^.ENTRIES[Index]
    LDL   Common
    IND   Syscom::DIRECTORY
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    STL   Entry

    ; IF (((((LENGTH(Entry^.TITLE) <= 0) OR (LENGTH(Entry^.TITLE) > 15)) OR (Entry^.END_BLOCK < Entry^.FIRST_BLOCK)) OR
    ;   (Entry^.LAST_BYTE > 512)) OR (Entry^.LAST_BYTE <= 0)) OR (Entry^.DATE.YEAR >= 100) THEN
    LDL   Entry
    INC   DirectoryEntry::TITLE
    LDCI  0
    LDB
    LDCI  0
    LEQI
    LDL   Entry
    INC   DirectoryEntry::TITLE
    LDCI  0
    LDB
    LDCI  15
    LEQI
    BNOT
    LOR
    LDL   Entry
    IND   DirectoryEntry::END_BLOCK
    LDL   Entry
    IND   DirectoryEntry::FIRST_BLOCK
    GEQI
    BNOT
    LOR
    LDL   Entry
    IND   DirectoryEntry::LAST_BYTE
    LDCI  512
    LEQI
    BNOT
    LOR
    LDL   Entry
    IND   DirectoryEntry::LAST_BYTE
    LDCI  0
    LEQI
    LOR
    LDL   Entry
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    GEQI
    LOR
    FJPL  ElseLength

    ; IsGood := FALSE
    LDCI  0
    STL   IsGood

    ; RemoveEntry(Index, Common^.DIRECTORY)
    LDL   Index
    LDL   Common
    IND   Syscom::DIRECTORY
    CGP   FileOps::REMOVE_ENTRY
    UJPL  EndLength

    ElseLength:
    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    EndLength:
    UJPL  WhileIndex

    EndIndex:
    ; IF NOT IsGood THEN
    LDL   IsGood
    FJP   ThenFirstBlock2
    UJPL  EndFirstBlock

    ThenFirstBlock2:
    ; Count := Own^.FILES + 1
    LDL   Own
    IND   VolumeEntry::FILES
    INCI
    STL   Count

    ; IF IsSwapped THEN
    LDE   KERNEL, KernelData::IsSwapped
    FJPL  EndIsSwapped

    ; SwapDirectory(Common^.DIRECTORY)
    LDL   Common
    INC   Syscom::DIRECTORY
    CGP   FileOps::SWAP_DIRECTORY

    EndIsSwapped:
    ; UNITWRITE(Unit, Common^.DIRECTORY, 0, Count * 26, 2, 0)
    LDL   Unit
    LDL   Common
    IND   Syscom::DIRECTORY
    LDCI  0
    LDL   Count
    LDCI  26
    MPI
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; IsGood := Common^.IO_RESULT = NO_ERROR
    LDL   Common
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsGood

    ; IF IsSwapped THEN
    LDE   KERNEL, KernelData::IsSwapped
    FJPL  EndFirstBlock

    ; SwapDirectory(Common^.DIRECTORY)
    LDL   Common
    INC   Syscom::DIRECTORY
    CGP   FileOps::SWAP_DIRECTORY

    EndFirstBlock:
    ; IF IsGood THEN
    LDL   IsGood
    FJPL  EndIsGood

    ; Place^ := Own^.VOLUME
    LDL   Place
    LDL   Own
    INC   VolumeEntry::VOLUME
    ASTR  0, 7

    ; Place^.BLOCKS := Own^.BLOCKS
    LDL   Place
    INC   UnitEntry::BLOCKS
    LDL   Own
    IND   VolumeEntry::BLOCKS
    STO

    ; TIME(High, Own^.LOAD_TIME)
    LLA   High
    LDL   Own
    INC   VolumeEntry::LOAD_TIME
    CXG   KERNEL, Kernel::TIME

    EndIsGood:
    ; Result := IsGood
    LDL   IsGood
    STL   Result

    ; IF NOT IsGood THEN
    LDL   IsGood
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Place^ := ''
    LDL   Place
    LCO   ReadDirectoryText
    ASTR  1, 7

    ; Place^.BLOCKS := 32767
    LDL   Place
    INC   UnitEntry::BLOCKS
    LDCI  32767
    STO

    ; Dispose(Common^.DIRECTORY, 1014)
    LDL   Common
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Common^.DIRECTORY := NIL
    LDL   Common
    INC   Syscom::DIRECTORY
    LDCN
    STO

    ; IsSwapped := FALSE
    LDCI  0
    STE   KERNEL, KernelData::IsSwapped

    Exit:
    RPU   10
.endproc

    .byte $00, $06             ; not used

;; Finds the unit that has a volume, and reads its directory, unless it gets the volume's name and the
;; directory was read in the last five seconds.
.proc FindVolume
    ; FUNCTION FindVolume(Volume: ^STRING[7]; ReadsAll: BOOLEAN; Directory: ^^Directory): INTEGER
    Volume = 10    ; ^STRING[7]: the name, or # with the unit's number. It gets the name
    ReadsAll = 9   ; BOOLEAN: whether to read the directories of all units if the volume isn't where it was
    Directory = 8  ; ^^Directory: gets the directory, or NIL
    Result = 11    ; INTEGER: the unit, or 0
    Unit = 1       ; INTEGER: the unit
    IsNumber = 2   ; BOOLEAN: the name is a unit's number
    IsFound = 3    ; BOOLEAN: the volume was found
    Low = 4        ; INTEGER: the clock's lower word
    High = 5       ; INTEGER: its upper word
    Index = 6      ; INTEGER: the place in the number
    Temp = 7       ; WORD: a record in use

    ProcedureHeader Exit, 7

    ; Result := 0
    LDCI  0
    STL   Result

    ; Directory^ := NIL
    LDL   Directory
    LDCN
    STO

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; IsNumber := FALSE
    LDCI  0
    STL   IsNumber

    ; IF LENGTH(Volume^) > 0 THEN
    LDL   Volume
    LDCI  0
    LDB
    LDCI  0
    LEQI
    FJP   ThenLength
    UJPL  EndLength

    ThenLength:
    ; IF (Volume^[1] = '#') AND (LENGTH(Volume^) > 1) THEN
    LDL   Volume
    LDCI  1
    LDB
    LDCI  '#'
    EQUI
    LDL   Volume
    LDCI  0
    LDB
    LDCI  1
    LEQI
    BNOT
    LAND
    FJPL  EndVolume

    ; IsFound := TRUE
    LDCI  1
    STL   IsFound

    ; Unit := 0
    LDCI  0
    STL   Unit

    ; Index := 2
    LDCI  2
    STL   Index

    RepeatIndex:
    ; IsFound := Volume^[Index] IN Digits
    LDL   Volume
    LDL   Index
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    STL   IsFound

    ; IF IsFound THEN
    LDL   IsFound
    FJPL  EndIsFound

    ; Unit := ((Unit * 10) + Volume^[Index]) - 48
    LDL   Unit
    LDCI  10
    MPI
    LDL   Volume
    LDL   Index
    LDB
    ADI
    LDCI  48
    SBI
    STL   Unit

    EndIsFound:
    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    ; UNTIL (Index > LENGTH(Volume^)) OR (NOT IsFound)
    LDL   Index
    LDL   Volume
    LDCI  0
    LDB
    LEQI
    BNOT
    LDL   IsFound
    LNOT
    LOR
    FJPL  RepeatIndex

    ; IsNumber := IsFound AND (Unit IN [1..32])
    LDL   IsFound
    LDL   Unit
    LDC   FindVolumeSet, 3
    LDCI  3
    INN
    LAND
    STL   IsNumber

    ; ReadsAll := ReadsAll AND (NOT IsNumber)
    LDL   ReadsAll
    LDL   IsNumber
    LNOT
    LAND
    STL   ReadsAll

    EndVolume:
    ; IF NOT IsNumber THEN
    LDL   IsNumber
    FJP   ThenLength2
    UJPL  EndLength

    ThenLength2:
    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; Unit := 32
    LDCI  32
    STL   Unit

    RepeatIsFound:
    ; IsFound := Volume^ = Units[Unit]
    LDL   Volume
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    EQSTR 0, 0
    STL   IsFound

    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  EndIsFound2

    ThenIsFound:
    ; Unit := Unit - 1
    LDL   Unit
    DECI
    STL   Unit

    EndIsFound2:
    ; UNTIL IsFound OR (Unit = 0)
    LDL   IsFound
    LDL   Unit
    LDCI  0
    EQUI
    LOR
    FJPL  RepeatIsFound

    EndLength:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  EndIsFound3

    ; IF Units[Unit].IS_BLOCKED THEN
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    IND   UnitEntry::IS_BLOCKED
    FJPL  EndIsFound3

    ; Temp := Shared
    LDE   KERNEL, KernelData::Shared
    STL   Temp

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; IF Temp^.DIRECTORY <> NIL THEN
    LDL   Temp
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; IF Volume^ = Temp^.DIRECTORY^.ENTRIES[0].VOLUME THEN
    LDL   Volume
    LDL   Temp
    IND   Syscom::DIRECTORY
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::VOLUME
    EQSTR 0, 0
    FJPL  EndDirectory

    ; TIME(High, Low)
    LLA   High
    LLA   Low
    CXG   KERNEL, Kernel::TIME

    ; IsFound := (Low - Temp^.DIRECTORY^.ENTRIES[0].LOAD_TIME) <= 300
    LDL   Low
    LDL   Temp
    IND   Syscom::DIRECTORY
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::LOAD_TIME
    SBI
    LDCI  300
    LEQI
    STL   IsFound

    EndDirectory:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound2
    UJPL  EndIsFound3

    ThenIsFound2:
    ; IsFound := IsNumber
    LDL   IsNumber
    STL   IsFound

    ; IF ReadDirectory(Unit) THEN
    LDCI  0
    LDL   Unit
    CGP   FileOps::READ_DIRECTORY
    FJPL  ElseReadDirectory

    ; IF NOT IsNumber THEN
    LDL   IsNumber
    FJP   ThenIsNumber
    UJPL  EndIsNumber

    ThenIsNumber:
    ; IsFound := Volume^ = Temp^.DIRECTORY^.ENTRIES[0].VOLUME
    LDL   Volume
    LDL   Temp
    IND   Syscom::DIRECTORY
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::VOLUME
    EQSTR 0, 0
    STL   IsFound

    ; GOTO EndIsNumber
    UJPL  EndIsNumber

    EndIsNumber:
    UJPL  EndIsFound3

    ElseReadDirectory:
    ; IsFound := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsFound

    EndIsFound3:
    ; IF (NOT IsFound) AND ReadsAll THEN
    LDL   IsFound
    LNOT
    LDL   ReadsAll
    LAND
    FJPL  EndIsFound5

    ; Unit := 32
    LDCI  32
    STL   Unit

    RepeatIsFound2:
    ; Temp := @Units[Unit]
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Temp

    ; IF Temp^.IS_BLOCKED THEN
    LDL   Temp
    IND   UnitEntry::IS_BLOCKED
    FJPL  EndIsBlocked

    ; IF ReadDirectory(Unit) THEN
    LDCI  0
    LDL   Unit
    CGP   FileOps::READ_DIRECTORY
    FJPL  EndIsBlocked

    ; IsFound := Volume^ = Temp^
    LDL   Volume
    LDL   Temp
    EQSTR 0, 0
    STL   IsFound

    EndIsBlocked:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound3
    UJPL  EndIsFound4

    ThenIsFound3:
    ; Unit := Unit - 1
    LDL   Unit
    DECI
    STL   Unit

    EndIsFound4:
    ; UNTIL IsFound OR (Unit = 0)
    LDL   IsFound
    LDL   Unit
    LDCI  0
    EQUI
    LOR
    FJPL  RepeatIsFound2

    EndIsFound5:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  Exit

    ; Temp := @Units[Unit]
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Temp

    ; Result := Unit
    LDL   Unit
    STL   Result

    ; IF Temp^[0] > NUL THEN
    LDL   Temp
    LDCI  0
    LDB
    LDCI  Character::NUL
    LEQI
    FJP   ThenTemp
    UJPL  EndTemp

    ThenTemp:
    ; Volume^ := Temp^
    LDL   Volume
    LDL   Temp
    ASTR  0, 7

    EndTemp:
    ; IF Temp^.IS_BLOCKED AND (Shared^.DIRECTORY <> NIL) THEN
    LDL   Temp
    IND   UnitEntry::IS_BLOCKED
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    NEQI
    LAND
    FJPL  Exit

    ; Directory^ := Shared^.DIRECTORY
    LDL   Directory
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    STO

    ; TIME(High, Directory^^.ENTRIES[0].LOAD_TIME)
    LLA   High
    LDL   Directory
    IND   0
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::LOAD_TIME
    CXG   KERNEL, Kernel::TIME

    Exit:
    RPU   10
.endproc

    .byte $00                  ; not used

;; Looks for a file in a directory.
.proc FindFile
    ; FUNCTION FindFile(Title: ^STRING[15]; IsFinished: BOOLEAN; Directory: ^Directory): INTEGER
    Title = 6       ; ^STRING[15]: its name
    IsFinished = 5  ; BOOLEAN: whether to look for one that was closed, or for one that is new
    Directory = 4   ; ^Directory: the directory
    Result = 7      ; INTEGER: its place, or 0
    Index = 1       ; INTEGER: the place
    IsFound = 2     ; BOOLEAN: it was found
    Entry = 3       ; ^DirectoryEntry: the entry

    ProcedureHeader Exit, 3

    ; Result := 0
    LDCI  0
    STL   Result

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; Index := 0
    LDCI  0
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
    FJPL  Exit

    ; Entry := @Directory^.ENTRIES[Index]
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    STL   Entry

    ; IF Entry^.TITLE = Title^ THEN
    LDL   Entry
    INC   DirectoryEntry::TITLE
    LDL   Title
    EQSTR 0, 0
    FJPL  EndTitle

    ; IF IsFinished = (Entry^.DATE.YEAR <> 100) THEN
    LDL   IsFinished
    LDL   Entry
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    NEQI
    NFJ   ThenTitle
    UJPL  EndTitle

    ThenTitle:
    ; IsFound := TRUE
    LDCI  1
    STL   IsFound

    ; Result := Index
    LDL   Index
    STL   Result

    EndTitle:
    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    Exit:
    RPU   6
.endproc

;; Takes an entry out of a directory in the memory.
.proc RemoveEntry
    ; PROCEDURE RemoveEntry(Index: INTEGER; Directory: ^Directory)
    Index = 5      ; INTEGER: its place
    Directory = 4  ; ^Directory: the directory
    Next = 1       ; INTEGER: an entry from it on
    Own = 2        ; ^VolumeEntry: the directory's own entry
    Last = 3       ; INTEGER: the last Next, the entry before the last

    ProcedureHeader Exit, 3

    ; Own := @Directory^.ENTRIES[0]
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    STL   Own

    ; FOR Next := Index TO Own^.FILES - 1 DO
    LDL   Index
    LDL   Own
    IND   VolumeEntry::FILES
    DECI
    STL   Last
    STL   Next

    WhileNext:
    LDL   Next
    LDL   Last
    LEQI
    FJPL  EndNext

    ; Directory^.ENTRIES[Next] := Directory^.ENTRIES[Next + 1]
    LDL   Directory
    LDL   Next
    IXA   .sizeof(DirectoryEntry)
    LDL   Directory
    LDL   Next
    INCI
    IXA   .sizeof(DirectoryEntry)
    MOV   0, .sizeof(DirectoryEntry)

    ; The next one.
    LDL   Next
    INCI
    STL   Next
    UJPL  WhileNext

    EndNext:
    ; Directory^.ENTRIES[Own^.FILES].TITLE := ''
    LDL   Directory
    LDL   Own
    IND   VolumeEntry::FILES
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::TITLE
    LCO   RemoveEntryText
    ASTR  1, 15

    ; Own^.FILES := Own^.FILES - 1
    LDL   Own
    INC   VolumeEntry::FILES
    LDL   Own
    IND   VolumeEntry::FILES
    DECI
    STO

    Exit:
    RPU   5
.endproc

;; Puts an entry into a directory in the memory.
.proc InsertEntry
    ; PROCEDURE InsertEntry(Entry: ^DirectoryEntry; Index: INTEGER; Directory: ^Directory)
    Entry = 6      ; ^DirectoryEntry: the entry
    Index = 5      ; INTEGER: its place
    Directory = 4  ; ^Directory: the directory
    Next = 1       ; INTEGER: an entry from it on
    Own = 2        ; ^VolumeEntry: the directory's own entry
    Last = 3       ; INTEGER: the last Next, the new entry's place

    ProcedureHeader Exit, 3

    ; Own := @Directory^.ENTRIES[0]
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    STL   Own

    ; FOR Next := Own^.FILES DOWNTO Index DO
    LDL   Own
    IND   VolumeEntry::FILES
    LDL   Index
    STL   Last
    STL   Next

    WhileNext:
    LDL   Next
    LDL   Last
    GEQI
    FJPL  EndNext

    ; Directory^.ENTRIES[Next + 1] := Directory^.ENTRIES[Next]
    LDL   Directory
    LDL   Next
    INCI
    IXA   .sizeof(DirectoryEntry)
    LDL   Directory
    LDL   Next
    IXA   .sizeof(DirectoryEntry)
    MOV   0, .sizeof(DirectoryEntry)

    ; The next one.
    LDL   Next
    DECI
    STL   Next
    UJPL  WhileNext

    EndNext:
    ; Directory^.ENTRIES[Index] := Entry^
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    LDL   Entry
    MOV   0, .sizeof(DirectoryEntry)

    ; Own^.FILES := Own^.FILES + 1
    LDL   Own
    INC   VolumeEntry::FILES
    LDL   Own
    IND   VolumeEntry::FILES
    INCI
    STO

    Exit:
    RPU   6
.endproc

    .byte $00                  ; not used

;; Keeps the two largest free places of <MakeFile>.
.proc CompareRoom
    ; PROCEDURE CompareRoom(Index: INTEGER; Start: INTEGER; End: INTEGER)
    Index = 4  ; INTEGER: the entry after the place
    Start = 3  ; INTEGER: its first block
    End = 2    ; INTEGER: the block after it
    Size = 1   ; INTEGER: its blocks

    ProcedureHeader Exit, 1

    ; Size := End - Start
    LDL   End
    LDL   Start
    SBI
    STL   Size

    ; IF Size > Length THEN
    LDL   Size
    LOD   1, MakeFileFrame::Length
    LEQI
    FJP   ThenSize
    UJPL  ElseSize

    ThenSize:
    ; SecondIndex := Place
    LOD   1, MakeFileFrame::Place
    STR   1, MakeFileFrame::SecondIndex

    ; SecondSize := Length
    LOD   1, MakeFileFrame::Length
    STR   1, MakeFileFrame::SecondSize

    ; Place := Index
    LDL   Index
    STR   1, MakeFileFrame::Place

    ; Length := Size
    LDL   Size
    STR   1, MakeFileFrame::Length
    UJPL  Exit

    ElseSize:
    ; IF Size > SecondSize THEN
    LDL   Size
    LOD   1, MakeFileFrame::SecondSize
    LEQI
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; SecondSize := Size
    LDL   Size
    STR   1, MakeFileFrame::SecondSize

    ; SecondIndex := Index
    LDL   Index
    STR   1, MakeFileFrame::SecondIndex

    Exit:
    RPU   4
.endproc

    .byte $07                  ; not used

;; Finds room for a new file, and puts it into the directory in the memory.
.proc MakeFile
    ; FUNCTION MakeFile(Title: ^STRING[15]; Length: INTEGER; Kind: FileKind; Directory: ^Directory): INTEGER
    .using MakeFileFrame

    ProcedureHeader Exit, 20

    ; Place := 0
    LDCI  0
    STL   Place

    ; Count := Directory^.ENTRIES[0].FILES
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::FILES
    STL   Count

    ; SecondIndex := 0
    LDCI  0
    STL   SecondIndex

    ; SecondSize := 0
    LDCI  0
    STL   SecondSize

    ; IF Length <= 0 THEN
    LDL   Length
    LDCI  0
    LEQI
    FJPL  ElseLength2

    ; IsHalf := Length < 0
    LDL   Length
    LDCI  0
    GEQI
    BNOT
    STL   IsHalf

    ; Length := 0
    LDCI  0
    STL   Length

    ; FOR Index := 1 TO Count DO
    LDCI  1
    LDL   Count
    STL   Last
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Last
    LEQI
    FJPL  EndIndex

    ; CompareRoom(Index, Directory^.ENTRIES[Index - 1].END_BLOCK, Directory^.ENTRIES[Index].FIRST_BLOCK)
    LDL   Index
    LDL   Directory
    LDL   Index
    DECI
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    CLP   FileOps::COMPARE_ROOM

    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; CompareRoom(Count + 1, Directory^.ENTRIES[Count].END_BLOCK, Directory^.ENTRIES[0].BLOCKS)
    LDL   Count
    INCI
    LDL   Directory
    LDL   Count
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::BLOCKS
    CLP   FileOps::COMPARE_ROOM

    ; IF IsHalf THEN
    LDL   IsHalf
    FJPL  EndIsHalf

    ; IF (Length DIV 2) < SecondSize THEN
    LDL   Length
    LDCI  2
    DVI
    LDL   SecondSize
    GEQI
    FJP   ThenLength
    UJPL  ElseLength

    ThenLength:
    ; Length := SecondSize
    LDL   SecondSize
    STL   Length

    ; Place := SecondIndex
    LDL   SecondIndex
    STL   Place
    UJPL  EndIsHalf

    ElseLength:
    ; Length := (Length + 1) DIV 2
    LDL   Length
    INCI
    LDCI  2
    DVI
    STL   Length

    EndIsHalf:
    UJPL  EndLength

    ElseLength2:
    ; Index := 1
    LDCI  1
    STL   Index

    WhileIndex2:
    ; WHILE Index <= Count DO
    LDL   Index
    LDL   Count
    LEQI
    FJPL  EndIndex2

    ; IF (Directory^.ENTRIES[Index].FIRST_BLOCK - Directory^.ENTRIES[Index - 1].END_BLOCK) >= Length THEN
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Directory
    LDL   Index
    DECI
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    SBI
    LDL   Length
    GEQI
    FJPL  EndEntries

    ; Place := Index
    LDL   Index
    STL   Place

    ; Index := Count
    LDL   Count
    STL   Index

    EndEntries:
    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex2

    EndIndex2:
    ; IF Place = 0 THEN
    LDL   Place
    LDCI  0
    NFJ   ThenLength2
    UJPL  EndLength

    ThenLength2:
    ; IF (Directory^.ENTRIES[0].BLOCKS - Directory^.ENTRIES[Count].END_BLOCK) >= Length THEN
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::BLOCKS
    LDL   Directory
    LDL   Count
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    SBI
    LDL   Length
    GEQI
    FJPL  EndLength

    ; Place := Count + 1
    LDL   Count
    INCI
    STL   Place

    EndLength:
    ; IF Count = 77 THEN
    LDL   Count
    LDCI  77
    NFJ   ThenCount
    UJPL  EndCount

    ThenCount:
    ; Place := 0
    LDCI  0
    STL   Place

    EndCount:
    ; IF Place > 0 THEN
    LDL   Place
    LDCI  0
    LEQI
    FJP   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; New.FIRST_BLOCK := Directory^.ENTRIES[Place - 1].END_BLOCK
    LDL   Directory
    LDL   Place
    DECI
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::END_BLOCK
    STL   New

    ; New.END_BLOCK := New.FIRST_BLOCK + Length
    LDL   New
    LDL   Length
    ADI
    STL   New + DirectoryEntry::END_BLOCK

    ; New.KIND_WORD.KIND := Kind
    LLA   New + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDL   Kind
    STP

    ; New.TITLE := Title^
    LLA   New + DirectoryEntry::TITLE
    LDL   Title
    ASTR  0, 15

    ; New.LAST_BYTE := 512
    LDCI  512
    STL   New + DirectoryEntry::LAST_BYTE

    ; New.DATE.MONTH := 0
    LLA   New + DirectoryEntry::DATE
    LDCI  DateBits::MONTH_WIDTH
    LDCI  DateBits::MONTH_BIT
    LDCI  0
    STP

    ; New.DATE.DAY := 0
    LLA   New + DirectoryEntry::DATE
    LDCI  DateBits::DAY_WIDTH
    LDCI  DateBits::DAY_BIT
    LDCI  0
    STP

    ; New.DATE.YEAR := 100
    LLA   New + DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDCI  100
    STP

    ; InsertEntry(New, Place, Directory)
    LLA   New
    LDL   Place
    LDL   Directory
    CGP   FileOps::INSERT_ENTRY

    EndPlace:
    ; Result := Place
    LDL   Place
    STL   Result

    Exit:
    RPU   24
.endproc

;; FINIT: makes a file's record ready, closed.
.proc Prepare
    ; PROCEDURE Prepare(File: ^FileInformation; Window: ^ARRAY[1] OF CHAR; Size: INTEGER)
    File = 4    ; ^FileInformation: the file
    Window = 3  ; ^ARRAY[1] OF CHAR: its window

    ; INTEGER: the words of an element, 0 for a text or interactive file, -2 for a file of characters, or -1 for blocks
    Size = 2

    Info = 1    ; ^FileInformation: the file

    ProcedureHeader Exit, 1

    ; Info := File
    LDL   File
    STL   Info

    ; Info^.LOCK.COUNT := 1
    ; Info^.LOCK.TASKS := NIL
    LDL   Info
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; Info^.STATE := STANDARD
    LDL   Info
    INC   FileInformation::STATE
    LDCI  FileState::STANDARD
    STO

    ; Info^.IS_OPEN := FALSE
    LDL   Info
    INC   FileInformation::IS_OPEN
    LDCI  0
    STO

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

    ; Info^.WINDOW := Window
    LDL   Info
    LDL   Window
    STO

    ; IF (Size = 0) OR (Size = -2) THEN
    LDL   Size
    LDCI  0
    EQUI
    LDL   Size
    LDCI  2
    NGI
    EQUI
    LOR
    FJPL  ElseSize

    ; Info^.WINDOW^[1] := NUL
    LDL   Info
    IND   FileInformation::WINDOW
    LDCI  1
    LDCI  Character::NUL
    STB

    ; Info^.RECORD_SIZE := 1
    LDL   Info
    INC   FileInformation::RECORD_SIZE
    LDCI  1
    STO

    ; IF Size = 0 THEN
    LDL   Size
    LDCI  0
    NFJ   ThenSize
    UJPL  EndSize

    ThenSize:
    ; Info^.STATE := NEEDS_CHARACTER
    LDL   Info
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    EndSize:
    UJPL  Exit

    ElseSize:
    ; IF Size < 0 THEN
    LDL   Size
    LDCI  0
    GEQI
    FJP   ThenSize2
    UJPL  ElseSize2

    ThenSize2:
    ; Info^.WINDOW := NIL
    LDL   Info
    LDCN
    STO

    ; Info^.RECORD_SIZE := 0
    LDL   Info
    INC   FileInformation::RECORD_SIZE
    LDCI  0
    STO
    UJPL  Exit

    ElseSize2:
    ; Info^.RECORD_SIZE := Size + Size
    LDL   Info
    INC   FileInformation::RECORD_SIZE
    LDL   Size
    LDL   Size
    ADI
    STO

    Exit:
    RPU   4
.endproc

    .byte $09                  ; not used

;; Writes a file's buffer if it was changed, and goes back to the start.
.proc Restart
    ; PROCEDURE Restart(File: ^FileInformation)
    File = 3      ; ^FileInformation: the file
    IsLonger = 1  ; BOOLEAN: the file has new data at its end
    Info = 2      ; ^FileInformation: the file

    ProcedureHeader Exit, 2

    ; Info := File
    LDL   File
    STL   Info

    ; Info^.REPEAT_COUNT := 0
    LDL   Info
    INC   FileInformation::REPEAT_COUNT
    LDCI  0
    STO

    ; Info^.AT_LINE_END := FALSE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO

    ; Info^.AT_END := FALSE
    LDL   Info
    INC   FileInformation::AT_END
    LDCI  0
    STO

    ; IF Info^.IS_BLOCKED THEN
    LDL   Info
    IND   FileInformation::IS_BLOCKED
    FJPL  Exit

    ; IsLonger := Info^.NEXT_BLOCK > Info^.LAST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    LEQI
    BNOT
    STL   IsLonger

    ; IF IsLonger THEN
    LDL   IsLonger
    FJPL  EndIsLonger

    ; Info^.LAST_BLOCK := Info^.NEXT_BLOCK
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STO

    EndIsLonger:
    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  EndIsBuffered

    ; IF IsLonger THEN
    LDL   IsLonger
    FJPL  ElseIsLonger

    ; Info^.LAST_BYTE := Info^.NEXT_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STO
    UJPL  EndIsLonger2

    ElseIsLonger:
    ; IF Info^.NEXT_BLOCK = Info^.LAST_BLOCK THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    NFJ   ThenIsLonger
    UJPL  EndIsLonger2

    ThenIsLonger:
    ; IF Info^.NEXT_BYTE > Info^.LAST_BYTE THEN
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::LAST_BYTE
    LEQI
    FJP   ThenIsLonger2
    UJPL  EndIsLonger2

    ThenIsLonger2:
    ; IsLonger := TRUE
    LDCI  1
    STL   IsLonger

    ; Info^.LAST_BYTE := Info^.NEXT_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STO

    EndIsLonger2:
    ; IF Info^.BUFFER_CHANGED THEN
    LDL   Info
    IND   FileInformation::BUFFER_CHANGED
    FJPL  EndBufferChanged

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

    ; IF IsLonger THEN
    LDL   IsLonger
    FJPL  EndIsLonger3

    ; FILLCHAR(Info^.BUFFER, Info^.NEXT_BYTE, 512 - Info^.NEXT_BYTE, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndIsLonger3:
    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, (Info^.HEADER.FIRST_BLOCK + Info^.NEXT_BLOCK) - 1, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Info
    IND   FileInformation::HEADER
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; IF (IsLonger AND (Info^.HEADER.KIND_WORD.KIND = TEXT)) AND ODD(Info^.NEXT_BLOCK) THEN
    LDL   IsLonger
    LDL   Info
    INC   FileInformation::HEADER + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EQUI
    LAND
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LAND
    FJPL  EndBufferChanged

    ; Info^.LAST_BLOCK := Info^.LAST_BLOCK + 1
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    INCI
    STO

    ; FILLCHAR(Info^.BUFFER, 0, 512, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, Info^.HEADER.FIRST_BLOCK + Info^.NEXT_BLOCK, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Info
    IND   FileInformation::HEADER
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndBufferChanged:
    ; Info^.NEXT_BYTE := 512
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDCI  512
    STO

    EndIsBuffered:
    ; IF Info^.IS_BUFFERED AND (Info^.HEADER.KIND_WORD.KIND = TEXT) THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    LDL   Info
    INC   FileInformation::HEADER + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EQUI
    LAND
    FJPL  ElseIsBuffered

    ; Info^.NEXT_BLOCK := 2
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDCI  2
    STO
    UJPL  Exit

    ElseIsBuffered:
    ; Info^.NEXT_BLOCK := 0
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDCI  0
    STO

    Exit:
    RPU   3
.endproc

    .byte $0B                  ; not used

;; FOPEN: opens a file by its name, or makes a new one. <Syscom::IO_RESULT> gets the result.
.proc Open
    ; PROCEDURE Open(File: ^FileInformation; NamePlace: WORD; IsOld: BOOLEAN; Unused: WORD)
    File = 68       ; ^FileInformation: the file
    NamePlace = 67  ; WORD: the name, with a volume, a length and all
    NameRec = 66    ; WORD: the name's segment
    IsOld = 65      ; BOOLEAN: whether the file is there already
    Unused = 64     ; WORD: not used
    Directory = 1   ; ^Directory: the volume's directory, or NIL
    Unit = 2        ; INTEGER: the unit
    Index = 3       ; INTEGER: the file's place in the directory
    Unused2 = 4     ; WORD: not used

    ; INTEGER: the blocks for a new file: 0 for the largest place, -1 for half of it or the second largest
    Length = 5

    Kind = 6        ; FileKind: its kind, by the name's end
    Volume = 7      ; STRING[7]: the volume
    Title = 11      ; STRING[15]: the name in the directory
    Info = 19       ; ^FileInformation: the file
    Entry = 20      ; ^UnitEntry: the unit
    Header = 21     ; ^DirectoryEntry: the file's entry
    Day = 22        ; ^Date: its date
    Name = 23       ; STRING[80]: the name

    ProcedureHeader Exit, 63

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   80

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; WAIT(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    WAIT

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

    ; Shared^.IO_RESULT := ALREADY_OPEN
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::ALREADY_OPEN
    STO
    UJPL  EndIsOpen

    ElseIsOpen:
    ; IF ScanName(Name, Volume, Title, Length, Kind) THEN
    LDCI  0
    LLA   Name
    LDCN
    LLA   Volume
    LLA   Title
    LLA   Length
    LLA   Kind
    CGP   FileOps::SCAN_NAME
    FJPL  ElseScanName

    ; Unit := FindVolume(Volume, TRUE, Directory)
    LDCI  0
    LLA   Volume
    LDCI  1
    LLA   Directory
    CGP   FileOps::FIND_VOLUME
    STL   Unit

    ; IF Unit = 0 THEN
    LDL   Unit
    LDCI  0
    NFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; Shared^.IO_RESULT := NO_VOLUME
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_VOLUME
    STO
    UJPL  EndUnit2

    ElseUnit:
    ; Entry := @Units[Unit]
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Entry

    ; Info^.IS_OPEN := TRUE
    LDL   Info
    INC   FileInformation::IS_OPEN
    LDCI  1
    STO

    ; Info^.IS_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  0
    STO

    ; Info^.UNIT := Unit
    LDL   Info
    INC   FileInformation::UNIT
    LDL   Unit
    STO

    ; Info^.VOLUME := Volume
    LDL   Info
    INC   FileInformation::VOLUME
    LLA   Volume
    ASTR  0, 7

    ; Info^.NEXT_BLOCK := 0
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDCI  0
    STO

    ; Info^.IS_BLOCKED := Entry^.IS_BLOCKED
    LDL   Info
    INC   FileInformation::IS_BLOCKED
    LDL   Entry
    IND   UnitEntry::IS_BLOCKED
    STO

    ; Info^.IS_BUFFERED := Entry^.IS_BLOCKED AND (Info^.RECORD_SIZE <> 0)
    LDL   Info
    INC   FileInformation::IS_BUFFERED
    LDL   Entry
    IND   UnitEntry::IS_BLOCKED
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  0
    NEQI
    LAND
    STO

    ; IF (Directory <> NIL) AND (LENGTH(Title) > 0) THEN
    LDL   Directory
    LDCN
    NEQI
    LLA   Title
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    LAND
    FJPL  ElseDirectory

    ; Index := FindFile(Title, IsOld, Directory)
    LDCI  0
    LLA   Title
    LDL   IsOld
    LDL   Directory
    CGP   FileOps::FIND_FILE
    STL   Index

    ; IF IsOld THEN
    LDL   IsOld
    FJPL  ElseIsOld

    ; IF Index = 0 THEN
    LDL   Index
    LDCI  0
    NFJ   ThenIndex
    UJPL  EndIndex

    ThenIndex:
    ; Shared^.IO_RESULT := NO_FILE
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_FILE
    STO

    ; GOTO EndUnit2
    UJPL  EndUnit2
    .byte $8B, $0B, $00                ; a jump that nothing reaches

    EndIndex:
    ; Info^.HEADER := Directory^.ENTRIES[Index]
    LDL   Info
    INC   FileInformation::HEADER
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    MOV   0, .sizeof(DirectoryEntry)
    UJPL  EndIsOld

    ElseIsOld:
    ; IF Index > 0 THEN
    LDL   Index
    LDCI  0
    LEQI
    FJP   ThenIndex2
    UJPL  EndIndex2

    ThenIndex2:
    ; Shared^.IO_RESULT := DUPLICATE_FILE
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::DUPLICATE_FILE
    STO

    ; GOTO EndUnit2
    UJPL  EndUnit2
    .byte $8B, $6E, $00                ; a jump that nothing reaches

    EndIndex2:
    ; IF Kind = UNTYPED THEN
    LDL   Kind
    LDCI  FileKind::UNTYPED
    NFJ   ThenKind
    UJPL  EndKind

    ThenKind:
    ; Kind := DATA
    LDCI  FileKind::DATA
    STL   Kind

    EndKind:
    ; Index := MakeFile(Title, Length, Kind, Directory)
    LDCI  0
    LLA   Title
    LDL   Length
    LDL   Kind
    LDL   Directory
    CGP   FileOps::MAKE_FILE
    STL   Index

    ; IF (Index > 0) AND (Kind = TEXT) THEN
    LDL   Index
    LDCI  0
    LEQI
    BNOT
    LDL   Kind
    LDCI  FileKind::TEXT
    EQUI
    LAND
    FJPL  EndIndex3

    ; Header := @Directory^.ENTRIES[Index]
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    STL   Header

    ; IF ODD(Header^.END_BLOCK - Header^.FIRST_BLOCK) THEN
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    SBI
    FJPL  EndEndBlock

    ; Header^.END_BLOCK := Header^.END_BLOCK - 1
    LDL   Header
    INC   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    DECI
    STO

    EndEndBlock:
    ; IF (Header^.END_BLOCK - Header^.FIRST_BLOCK) < 4 THEN
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    SBI
    LDCI  4
    GEQI
    FJP   ThenIndex3
    UJPL  EndIndex3

    ThenIndex3:
    ; RemoveEntry(Index, Directory)
    LDL   Index
    LDL   Directory
    CGP   FileOps::REMOVE_ENTRY

    ; Index := 0
    LDCI  0
    STL   Index

    EndIndex3:
    ; IF Index = 0 THEN
    LDL   Index
    LDCI  0
    NFJ   ThenIndex4
    UJPL  EndIndex4

    ThenIndex4:
    ; Shared^.IO_RESULT := NO_ROOM
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ROOM
    STO

    ; GOTO EndUnit2
    UJPL  EndUnit2

    EndIndex4:
    ; Info^.HEADER := Directory^.ENTRIES[Index]
    LDL   Info
    INC   FileInformation::HEADER
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    MOV   0, .sizeof(DirectoryEntry)

    ; Info^.IS_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  1
    STO

    ; WriteDirectory(Unit, Directory)
    LDL   Unit
    LDL   Directory
    CGP   FileOps::WRITE_DIRECTORY

    EndIsOld:
    UJPL  EndDirectory

    ElseDirectory:
    ; IF (LENGTH(Title) <> 0) AND Entry^.IS_BLOCKED THEN
    LLA   Title
    LDCI  0
    LDB
    LDCI  0
    NEQI
    LDL   Entry
    IND   UnitEntry::IS_BLOCKED
    LAND
    FJPL  EndLength

    ; Shared^.IO_RESULT := NO_FILE
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_FILE
    STO

    ; GOTO EndUnit2
    UJPL  EndUnit2

    EndLength:
    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; Day := @Header^.DATE
    LDL   Header
    INC   DirectoryEntry::DATE
    STL   Day

    ; Header^.FIRST_BLOCK := 0
    LDL   Header
    LDCI  0
    STO

    ; Header^.END_BLOCK := Units[Unit].BLOCKS
    LDL   Header
    INC   DirectoryEntry::END_BLOCK
    LAE   KERNEL, KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    IND   UnitEntry::BLOCKS
    STO

    ; Header^.KIND_WORD.KIND := Kind
    LDL   Header
    INC   DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDL   Kind
    STP

    ; Header^.TITLE := ''
    LDL   Header
    INC   DirectoryEntry::TITLE
    LCO   OpenText
    ASTR  1, 15

    ; Header^.LAST_BYTE := 512
    LDL   Header
    INC   DirectoryEntry::LAST_BYTE
    LDCI  512
    STO

    ; Day^.MONTH := 0
    LDL   Day
    LDCI  DateBits::MONTH_WIDTH
    LDCI  DateBits::MONTH_BIT
    LDCI  0
    STP

    ; Day^.DAY := 0
    LDL   Day
    LDCI  DateBits::DAY_WIDTH
    LDCI  DateBits::DAY_BIT
    LDCI  0
    STP

    ; Day^.YEAR := 0
    LDL   Day
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDCI  0
    STP

    EndDirectory:
    ; IF IsOld THEN
    LDL   IsOld
    FJPL  ElseIsOld2

    ; Info^.LAST_BLOCK := Info^.HEADER.END_BLOCK - Info^.HEADER.FIRST_BLOCK
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::HEADER + DirectoryEntry::END_BLOCK
    LDL   Info
    IND   FileInformation::HEADER
    SBI
    STO
    UJPL  EndIsOld2

    ElseIsOld2:
    ; Info^.LAST_BLOCK := 0
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDCI  0
    STO

    EndIsOld2:
    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  EndIsBuffered

    ; Info^.NEXT_BYTE := 512
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDCI  512
    STO

    ; Info^.BUFFER_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  0
    STO

    ; IF IsOld THEN
    LDL   IsOld
    FJPL  ElseIsOld3

    ; Info^.LAST_BYTE := Info^.HEADER.LAST_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::HEADER + DirectoryEntry::LAST_BYTE
    STO
    UJPL  EndIsOld3

    ElseIsOld3:
    ; Info^.LAST_BYTE := 512
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDCI  512
    STO

    EndIsOld3:
    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; IF Header^.KIND_WORD.KIND = TEXT THEN
    LDL   Header
    INC   DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    NFJ   ThenIsBuffered
    UJPL  EndIsBuffered

    ThenIsBuffered:
    ; Info^.NEXT_BLOCK := 2
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDCI  2
    STO

    ; IF NOT IsOld THEN
    LDL   IsOld
    FJP   ThenIsBuffered2
    UJPL  EndIsBuffered

    ThenIsBuffered2:
    ; FILLCHAR(Info^.BUFFER, 0, 514, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  514
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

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
    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, Header^.FIRST_BLOCK, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; UNITWRITE(Info^.UNIT, Info^.BUFFER, 0, 512, Header^.FIRST_BLOCK + 1, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    INCI
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    EndIsBuffered:
    ; Restart(File)
    LDL   File
    CGP   FileOps::RESTART

    ; IF NOT IsOld THEN
    LDL   IsOld
    FJP   ThenIsOld
    UJPL  ElseIsOld4

    ThenIsOld:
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
    UJPL  EndUnit2

    ElseIsOld4:
    ; IF Info^.RECORD_SIZE > 0 THEN
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  0
    LEQI
    FJP   ThenUnit2
    UJPL  EndUnit2

    ThenUnit2:
    ; IF Info^.STATE = STANDARD THEN
    LDL   Info
    IND   FileInformation::STATE
    LDCI  FileState::STANDARD
    NFJ   ThenState
    UJPL  ElseState

    ThenState:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT
    UJPL  EndUnit2

    ElseState:
    ; Info^.STATE := NEEDS_CHARACTER
    LDL   Info
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    EndUnit2:
    ; File^.IS_OPEN := Shared^.IO_RESULT = NO_ERROR
    LDL   File
    INC   FileInformation::IS_OPEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STO
    UJPL  EndIsOpen

    ElseScanName:
    ; Shared^.IO_RESULT := BAD_NAME
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_NAME
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    ; SIGNAL(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    SIGNAL

    Exit:
    RPU   68
.endproc

    .byte $00                  ; not used

;; FCLOSE: closes a file.
.proc Close
    ; PROCEDURE Close(File: ^FileInformation; How: Closing)
    File = 8       ; ^FileInformation: the file
    How = 7        ; Closing: what to do with it
    Other = 1      ; INTEGER: the place of a file with the same name
    Index = 2      ; INTEGER: the file's place in the directory
    Directory = 3  ; ^Directory: the directory
    IsFound = 4    ; BOOLEAN: the file is still in the directory
    Info = 5       ; ^FileInformation: the file
    Header = 6     ; ^DirectoryEntry: its entry

    ProcedureHeader Exit, 6

    ; IF NOT IsStopping THEN
    LDE   KERNEL, KernelData::IsStopping
    FJP   ThenIsStopping
    UJPL  EndIsStopping

    ThenIsStopping:
    ; WAIT(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    WAIT

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    EndIsStopping:
    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Info := File
    LDL   File
    STL   Info

    ; IF Info^.IS_OPEN AND (Info^.WINDOW <> KeyboardFile^.WINDOW) THEN
    LDL   Info
    IND   FileInformation::IS_OPEN
    LDL   Info
    IND   FileInformation::WINDOW
    LDE   KERNEL, KernelData::KeyboardFile
    IND   FileInformation::WINDOW
    NEQI
    LAND
    FJPL  EndIsOpen

    ; IF Info^.IS_BLOCKED THEN
    LDL   Info
    IND   FileInformation::IS_BLOCKED
    FJPL  EndIsBlocked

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
    FJPL  EndIsBlocked

    ; IF How = CRUNCH THEN
    LDL   How
    LDCI  Closing::CRUNCH
    NFJ   ThenHow
    UJPL  EndHow

    ThenHow:
    ; Info^.LAST_BLOCK := Info^.NEXT_BLOCK
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STO

    ; Header^.DATE.YEAR := 100
    LDL   Header
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDCI  100
    STP

    ; How := LOCK
    LDCI  Closing::LOCK
    STL   How

    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  EndHow

    ; Info^.LAST_BYTE := Info^.NEXT_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STO

    ; Info^.BUFFER_CHANGED := TRUE
    LDL   Info
    INC   FileInformation::BUFFER_CHANGED
    LDCI  1
    STO

    ; FILLCHAR(Info^.BUFFER, Info^.NEXT_BYTE, 512 - Info^.NEXT_BYTE, 0)
    LDL   Info
    INC   FileInformation::BUFFER
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDCI  512
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    SBI
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndHow:
    ; Restart(File)
    LDL   File
    CGP   FileOps::RESTART

    ; IF (Info^.IS_CHANGED OR (Header^.DATE.YEAR = 100)) OR (How = PURGE) THEN
    LDL   Info
    IND   FileInformation::IS_CHANGED
    LDL   Header
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    EQUI
    LOR
    LDL   How
    LDCI  Closing::PURGE
    EQUI
    LOR
    FJPL  EndIsBlocked

    ; IF FindVolume(Info^.VOLUME, NOT TRUE, Directory) <> Info^.UNIT THEN
    LDCI  0
    LDL   Info
    INC   FileInformation::VOLUME
    LDCI  1
    LNOT
    LLA   Directory
    CGP   FileOps::FIND_VOLUME
    LDL   Info
    IND   FileInformation::UNIT
    EFJ   ThenFindVolume
    UJPL  EndFindVolume

    ThenFindVolume:
    ; Shared^.IO_RESULT := LOST_VOLUME
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::LOST_VOLUME
    STO

    ; GOTO EndHow3
    UJPL  EndHow3

    EndFindVolume:
    ; Index := 1
    LDCI  1
    STL   Index

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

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
    UJPL  EndIsFound

    ThenIsFound:
    ; Shared^.IO_RESULT := LOST_FILE
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::LOST_FILE
    STO

    ; GOTO EndHow3
    UJPL  EndHow3

    EndIsFound:
    ; Index := Index - 1
    LDL   Index
    DECI
    STL   Index

    ; IF (How = PURGE) OR ((How = NORMAL) AND (Directory^.ENTRIES[Index].DATE.YEAR = 100)) THEN
    LDL   How
    LDCI  Closing::PURGE
    EQUI
    LDL   How
    LDCI  Closing::NORMAL
    EQUI
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    EQUI
    LAND
    LOR
    FJPL  ElseHow

    ; RemoveEntry(Index, Directory)
    LDL   Index
    LDL   Directory
    CGP   FileOps::REMOVE_ENTRY
    UJPL  EndHow2

    ElseHow:
    ; Other := FindFile(Header^.TITLE, TRUE, Directory)
    LDCI  0
    LDL   Header
    INC   DirectoryEntry::TITLE
    LDCI  1
    LDL   Directory
    CGP   FileOps::FIND_FILE
    STL   Other

    ; IF (Other <> 0) AND (Other <> Index) THEN
    LDL   Other
    LDCI  0
    NEQI
    LDL   Other
    LDL   Index
    NEQI
    LAND
    FJPL  EndOther

    ; RemoveEntry(Other, Directory)
    LDL   Other
    LDL   Directory
    CGP   FileOps::REMOVE_ENTRY

    ; IF Other < Index THEN
    LDL   Other
    LDL   Index
    GEQI
    FJP   ThenOther
    UJPL  EndOther

    ThenOther:
    ; Index := Index - 1
    LDL   Index
    DECI
    STL   Index

    EndOther:
    ; IF Directory^.ENTRIES[Index].DATE.YEAR = 100 THEN
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    NFJ   ThenEntries
    UJPL  ElseEntries

    ThenEntries:
    ; IF Header^.DATE.YEAR = 100 THEN
    LDL   Header
    INC   DirectoryEntry::DATE
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  100
    NFJ   ThenYear
    UJPL  EndYear

    ThenYear:
    ; Header^.DATE := Today
    LDL   Header
    INC   DirectoryEntry::DATE
    LAE   KERNEL, KernelData::Today
    MOV   0, .sizeof(Date)

    ; GOTO EndYear
    UJPL  EndYear

    EndYear:
    UJPL  EndEntries

    ElseEntries:
    ; IF Info^.IS_CHANGED AND (Today.MONTH <> 0) THEN
    LDL   Info
    IND   FileInformation::IS_CHANGED
    LAE   KERNEL, KernelData::Today
    LDCI  DateBits::MONTH_WIDTH
    LDCI  DateBits::MONTH_BIT
    LDP
    LDCI  0
    NEQI
    LAND
    FJPL  ElseIsChanged

    ; Header^.DATE := Today
    LDL   Header
    INC   DirectoryEntry::DATE
    LAE   KERNEL, KernelData::Today
    MOV   0, .sizeof(Date)
    UJPL  EndEntries

    ElseIsChanged:
    ; Header^.DATE := Directory^.ENTRIES[Index].DATE
    LDL   Header
    INC   DirectoryEntry::DATE
    LDL   Directory
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::DATE
    MOV   0, .sizeof(Date)

    EndEntries:
    ; Header^.END_BLOCK := Header^.FIRST_BLOCK + Info^.LAST_BLOCK
    LDL   Header
    INC   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    ADI
    STO

    ; IF Info^.IS_BUFFERED THEN
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    FJPL  EndIsBuffered

    ; Header^.LAST_BYTE := Info^.LAST_BYTE
    LDL   Header
    INC   DirectoryEntry::LAST_BYTE
    LDL   Info
    IND   FileInformation::LAST_BYTE
    STO

    EndIsBuffered:
    ; Info^.HEADER.KIND_WORD.FILLER := 0
    LDL   Info
    INC   FileInformation::HEADER + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::FILLER_WIDTH
    LDCI  KindWordBits::FILLER_BIT
    LDCI  0
    STP

    ; Info^.IS_CHANGED := FALSE
    LDL   Info
    INC   FileInformation::IS_CHANGED
    LDCI  0
    STO

    ; GOTO UpdateEntry
    LDL   Directory
    UJPL  UpdateEntry

    NextGrom $FB44

    UpdateEntry:
    ; Directory^.ENTRIES[Index] := Info^.HEADER
    LDL   Index
    IXA   .sizeof(DirectoryEntry)
    LDL   Info
    INC   FileInformation::HEADER
    MOV   0, .sizeof(DirectoryEntry)

    EndHow2:
    ; WriteDirectory(Info^.UNIT, Directory)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Directory
    CGP   FileOps::WRITE_DIRECTORY

    EndIsBlocked:
    ; IF How = PURGE THEN
    LDL   How
    LDCI  Closing::PURGE
    NFJ   ThenHow2
    UJPL  EndHow3

    ThenHow2:
    ; IF LENGTH(Info^.HEADER.TITLE) = 0 THEN
    LDL   Info
    INC   FileInformation::HEADER + DirectoryEntry::TITLE
    LDCI  0
    LDB
    LDCI  0
    NFJ   ThenHow3
    UJPL  EndHow3

    ThenHow3:
    ; Units[Info^.UNIT] := ''
    LAE   KERNEL, KernelData::Units
    LDL   Info
    IND   FileInformation::UNIT
    IXA   .sizeof(UnitEntry)
    LCO   CloseText
    ASTR  1, 7

    EndHow3:
    ; Info^.IS_OPEN := FALSE
    LDL   Info
    INC   FileInformation::IS_OPEN
    LDCI  0
    STO

    EndIsOpen:
    ; IF NOT IsStopping THEN
    LDE   KERNEL, KernelData::IsStopping
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    ; SIGNAL(DirectoryLock)
    LAE   KERNEL, KernelData::DirectoryLock
    SIGNAL

    Exit:
    RPU   8
.endproc

    .byte $13                  ; not used

;; FRESET: goes back to a file's start.
.proc Rewind
    ; PROCEDURE Rewind(File: ^FileInformation)
    File = 2  ; ^FileInformation: the file
    Info = 1  ; ^FileInformation: the file

    ProcedureHeader Exit, 1

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Info := File
    LDL   File
    STL   Info

    ; IF Info^.IS_OPEN THEN
    LDL   Info
    IND   FileInformation::IS_OPEN
    FJPL  EndIsOpen

    ; Restart(File)
    LDL   File
    CGP   FileOps::RESTART

    ; IF Info^.RECORD_SIZE > 0 THEN
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  0
    LEQI
    FJP   ThenIsOpen
    UJPL  EndIsOpen

    ThenIsOpen:
    ; IF Info^.STATE = STANDARD THEN
    LDL   Info
    IND   FileInformation::STATE
    LDCI  FileState::STANDARD
    NFJ   ThenState
    UJPL  ElseState

    ThenState:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT
    UJPL  EndIsOpen

    ElseState:
    ; Info^.STATE := NEEDS_CHARACTER
    LDL   Info
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    EndIsOpen:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    Exit:
    RPU   2
.endproc

    .byte $00                  ; not used

;; FSEEK: goes to an element of a file. An element after the end of the file's room goes there.
.proc Seek
    ; PROCEDURE Seek(File: ^FileInformation; Element: INTEGER)
    File = 7       ; ^FileInformation: the file
    Element = 6    ; INTEGER: the element, from 0
    LastBlock = 1  ; INTEGER: the last block of the file's room, from 1
    Block = 2      ; INTEGER: the element's block
    Byte = 3       ; INTEGER: its place there
    Info = 4       ; ^FileInformation: the file
    Header = 5     ; ^DirectoryEntry: its entry

    ProcedureHeader Exit, 5

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; Shared^.IO_RESULT := NO_ERROR
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; IF File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJPL  ElseIsOpen

    ; Info := File
    LDL   File
    STL   Info

    ; Header := @Info^.HEADER
    LDL   Info
    INC   FileInformation::HEADER
    STL   Header

    ; IF ((Element < 0) OR (NOT Info^.IS_BUFFERED)) OR ((Header^.KIND_WORD.KIND = TEXT) AND (Info^.RECORD_SIZE = 1))
    ;   THEN GOTO EndIsOpen
    LDL   Element
    LDCI  0
    GEQI
    BNOT
    LDL   Info
    IND   FileInformation::IS_BUFFERED
    LNOT
    LOR
    LDL   Header
    INC   DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EQUI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  1
    EQUI
    LAND
    LOR
    FJP   ThenIsOpen
    UJPL  EndIsOpen

    ThenIsOpen:
    ; Block := (((Element * (Info^.RECORD_SIZE DIV 512)) + ((Element DIV 512) * (Info^.RECORD_SIZE MOD 512))) +
    ;   ((((Element MOD 512) * ((Info^.RECORD_SIZE MOD 512) DIV 64)) + (((Element MOD 512) * (Info^.RECORD_SIZE MOD 64))
    ;   DIV 64)) DIV 8)) + 1
    LDL   Element
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  512
    DVI
    MPI
    LDL   Element
    LDCI  512
    DVI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  512
    MODI
    MPI
    ADI
    LDL   Element
    LDCI  512
    MODI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  512
    MODI
    LDCI  64
    DVI
    MPI
    LDL   Element
    LDCI  512
    MODI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  64
    MODI
    MPI
    LDCI  64
    DVI
    ADI
    LDCI  8
    DVI
    ADI
    INCI
    STL   Block

    ; Byte := (((Element MOD 512) * (Info^.RECORD_SIZE MOD 32)) + (((Element MOD 16) * 32) * ((Info^.RECORD_SIZE MOD
    ;   512) DIV 32))) MOD 512
    LDL   Element
    LDCI  512
    MODI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  32
    MODI
    MPI
    LDL   Element
    LDCI  16
    MODI
    LDCI  32
    MPI
    LDL   Info
    IND   FileInformation::RECORD_SIZE
    LDCI  512
    MODI
    LDCI  32
    DVI
    MPI
    ADI
    LDCI  512
    MODI
    STL   Byte

    ; IF Byte = 0 THEN
    LDL   Byte
    LDCI  0
    NFJ   ThenByte
    UJPL  EndByte

    ThenByte:
    ; Byte := 512
    LDCI  512
    STL   Byte

    ; Block := Block - 1
    LDL   Block
    DECI
    STL   Block

    EndByte:
    ; LastBlock := Header^.END_BLOCK - Header^.FIRST_BLOCK
    LDL   Header
    IND   DirectoryEntry::END_BLOCK
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    SBI
    STL   LastBlock

    ; IF (Block > LastBlock) OR ((Block = LastBlock) AND (Byte >= Header^.LAST_BYTE)) THEN
    LDL   Block
    LDL   LastBlock
    LEQI
    BNOT
    LDL   Block
    LDL   LastBlock
    EQUI
    LDL   Byte
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    GEQI
    LAND
    LOR
    FJPL  EndBlock

    ; Block := LastBlock
    LDL   LastBlock
    STL   Block

    ; Byte := Header^.LAST_BYTE
    LDL   Header
    IND   DirectoryEntry::LAST_BYTE
    STL   Byte

    EndBlock:
    ; IF Info^.NEXT_BLOCK > Info^.LAST_BLOCK THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    LEQI
    FJP   ThenNextBlock
    UJPL  ElseNextBlock

    ThenNextBlock:
    ; Info^.LAST_BLOCK := Info^.NEXT_BLOCK
    LDL   Info
    INC   FileInformation::LAST_BLOCK
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    STO

    ; Info^.LAST_BYTE := Info^.NEXT_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STO
    UJPL  EndNextBlock

    ElseNextBlock:
    ; IF (Info^.NEXT_BLOCK = Info^.LAST_BLOCK) AND (Info^.NEXT_BYTE > Info^.LAST_BYTE) THEN
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    EQUI
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    LDL   Info
    IND   FileInformation::LAST_BYTE
    LEQI
    BNOT
    LAND
    FJPL  EndNextBlock

    ; Info^.LAST_BYTE := Info^.NEXT_BYTE
    LDL   Info
    INC   FileInformation::LAST_BYTE
    LDL   Info
    IND   FileInformation::NEXT_BYTE
    STO

    EndNextBlock:
    ; IF Block <> Info^.NEXT_BLOCK THEN
    LDL   Block
    LDL   Info
    IND   FileInformation::NEXT_BLOCK
    EFJ   ThenBlock
    UJPL  EndBlock2

    ThenBlock:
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
    ; GOTO EndIsOpen
    UJPL  EndIsOpen

    EndBufferChanged:
    ; IF (Block <= Info^.LAST_BLOCK) AND (Byte <> 512) THEN
    LDL   Block
    LDL   Info
    IND   FileInformation::LAST_BLOCK
    LEQI
    LDL   Byte
    LDCI  512
    NEQI
    LAND
    FJPL  EndBlock2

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
    ; UNITREAD(Info^.UNIT, Info^.BUFFER, 0, 512, (Header^.FIRST_BLOCK + Block) - 1, 0)
    LDL   Info
    IND   FileInformation::UNIT
    LDL   Info
    INC   FileInformation::BUFFER
    LDCI  0
    LDCI  512
    LDL   Header
    IND   DirectoryEntry::FIRST_BLOCK
    LDL   Block
    ADI
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenBlock2
    UJPL  EndBlock2

    ThenBlock2:
    ; GOTO EndIsOpen
    UJPL  EndIsOpen

    EndBlock2:
    ; Info^.AT_END := FALSE
    LDL   Info
    INC   FileInformation::AT_END
    LDCI  0
    STO

    ; Info^.AT_LINE_END := FALSE
    LDL   Info
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO

    ; Info^.REPEAT_COUNT := 0
    LDL   Info
    INC   FileInformation::REPEAT_COUNT
    LDCI  0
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
    ; Info^.NEXT_BLOCK := Block
    LDL   Info
    INC   FileInformation::NEXT_BLOCK
    LDL   Block
    STO

    ; Info^.NEXT_BYTE := Byte
    LDL   Info
    INC   FileInformation::NEXT_BYTE
    LDL   Byte
    STO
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
    RPU   7
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <FileOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <ScanName>.
ScanNameText:
    String ""

;; A text of <ScanName>.
ScanNameText2:
    String ""

;; A set of <ScanName>.
ScanNameSet:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A text of <ScanName>.
ScanNameText3:
    String ":"

;; A text of <ScanName>.
ScanNameText4:
    String "["

;; A text of <ScanName>.
ScanNameText5:
    String "]"

;; A text of <ScanName>.
TextText:
    String ".TEXT"

;; A text of <ScanName>.
CodeText:
    String ".CODE"

;; A text of <ScanName>.
BackText:
    String ".BACK"

;; A text of <ScanName>.
InfoText:
    String ".INFO"

;; A text of <ScanName>.
GrafText:
    String ".GRAF"

;; A text of <ScanName>.
FotoText:
    String ".FOTO"

;; A text of <WriteDirectory>.
WriteDirectoryText:
    String ""

;; A text of <ReadDirectory>.
ReadDirectoryText:
    String ""

;; A set of <FindVolume>.
FindVolumeSet:
    .dbyt $FFFE, $FFFF, $0001

;; A text of <RemoveEntry>.
RemoveEntryText:
    String ""

;; A text of <Open>.
OpenText:
    String ""

;; A text of <Close>.
CloseText:
    String ""

;; The procedure dictionary of <FileOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (CompareRoom + 2 - SegmentStart) / 2 ; 18
    .dbyt (SwapWord + 2 - SegmentStart) / 2  ; 17
    .dbyt (SwapDirectory + 2 - SegmentStart) / 2 ; 16
    .dbyt (ReadDirectory + 2 - SegmentStart) / 2 ; 15
    .dbyt (MakeFile + 2 - SegmentStart) / 2  ; 14
    .dbyt (InsertEntry + 2 - SegmentStart) / 2 ; 13
    .dbyt (RemoveEntry + 2 - SegmentStart) / 2 ; 12
    .dbyt (FindFile + 2 - SegmentStart) / 2  ; 11
    .dbyt (WriteDirectory + 2 - SegmentStart) / 2 ; 10
    .dbyt (ScanName + 2 - SegmentStart) / 2  ; 9
    .dbyt (FindVolume + 2 - SegmentStart) / 2 ; 8
    .dbyt (Restart + 2 - SegmentStart) / 2   ; 7
    .dbyt (Rewind + 2 - SegmentStart) / 2    ; 6
    .dbyt (Seek + 2 - SegmentStart) / 2      ; 5
    .dbyt (Prepare + 2 - SegmentStart) / 2   ; 4
    .dbyt (Close + 2 - SegmentStart) / 2     ; 3
    .dbyt (Open + 2 - SegmentStart) / 2      ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 18

;; Where <FileOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <FileOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "EXTRAHEA", 9, 0
    SegmentReference "HEAPOPS ", 8, 0
    SegmentReference "STRINGOP", 7, 0
    SegmentReference "PASCALIO", 6, 0
    SegmentReference "EXTRAIO ", 5, 0
    SegmentReference "SCREENOP", 4, 0
    SegmentReference "OSUTIL  ", 3, 0
    SegmentReference "        ", 0, 0

.endscope
