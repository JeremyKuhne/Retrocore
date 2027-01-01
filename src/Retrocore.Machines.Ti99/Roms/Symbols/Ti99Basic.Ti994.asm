; rom: $2000-$57FF sha256=9a12f7cfae4c7363e2534d7a7f5804e1ffb7ce6bac267fd07feccdad0e3e6075
; data: $2000-$200F
; data: $2022-$214C
; data: $214F-$218F
; data: $22A7-$22A8
; data: $22E5-$22E6
; data: $236D-$236E
; data: $2383-$2384
; data: $23B4-$23B5
; data: $2475-$2475
; data: $2511-$2512
; data: $25F9-$2602
; data: $269E-$269F
; data: $283F-$283F
; data: $2874-$2A59
; data: $2C88-$2C89
; data: $2F4B-$2F4C
; data: $2FB0-$2FB3
; data: $3072-$3073
; data: $308D-$308E
; data: $30A2-$30A2
; data: $30A6-$30A6
; data: $30AA-$30AA
; data: $30D1-$30D2
; data: $30F8-$30F8
; data: $30FC-$30FC
; data: $3188-$3188
; data: $31E7-$31E8
; data: $3292-$3292
; data: $32A4-$32A5
; data: $32FB-$32FC
; data: $3464-$3465
; data: $350B-$350F
; data: $3527-$3537
; data: $3611-$3613
; data: $362D-$3630
; data: $37F2-$3FFF
; data: $40F8-$40F9
; data: $4172-$4172
; data: $41F7-$41F7
; data: $4563-$4564
; data: $4730-$4730
; data: $4803-$4803
; data: $480A-$4816
; data: $486C-$4873
; data: $4C0C-$4C0C
; data: $4CB8-$4CB8
; data: $4CD7-$4CD8
; data: $4CE0-$4CE1
; data: $4CE8-$4CE9
; data: $4CED-$4CEE
; data: $4CF2-$4CFF
; data: $4D1A-$4D7B
; data: $4D7F-$4D80
; data: $4D84-$4D85
; data: $4E66-$4E75
; data: $4F7A-$4F7B
; data: $50C3-$50CA
; data: $5109-$5109
; data: $5114-$5115
; data: $54C2-$54C3
; data: $55C5-$55C7
; data: $568B-$568C
; data: $5690-$5691
; data: $5697-$5698
; data: $569C-$569D
; data: $56A1-$56A2
; data: $56AD-$56AE
; data: $56D4-$56D5
; data: $56FF-$5709
; data: $5716-$5717
; data: $57C4-$57D0
; data: $57D7-$57FF
;; The names of the TI-99/4's TI BASIC, $2000-$57FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu GPL

FILE_OFFSET = 12

FIND_VALUE = 20

;; What the screen's characters have more than their codes.
SCREEN_OFFSET = 96

;; In <ValueType>, a string. A FOR's place on the value stack has <LOOP_MARK>, and a function's parameter
;; <PARAMETER_MARK>.
TYPE_STRING = 101

LOOP_MARK = 103

PARAMETER_MARK = 104

CURSOR = 126

;; The character at the ends of the screen's rows, which isn't part of a line.
EDGE = 127

;; A string in quotes: the length and the characters follow.
TOKEN_QUOTED = 199

;; A number, or a string without quotes, in the same way.
TOKEN_UNQUOTED = 200

.scope CallChar

MoveFrom = $00

.endscope

.scope CallHchar

Character = $00

.endscope

.scope CallJoyst

Direction = $00

.endscope

.scope CallSound

ToneBytes = $00

.endscope

.scope CallVchar

Character = $00

.endscope

.scope CrunchData

SavedStack = $00

.endscope

.scope CrunchLine

WordSize = $00

.endscope

.scope DeleteText

MoveFrom = $00

.endscope

.scope EnterSymbol

CopiedLength = $00

Depth = $00

OldCount = $00

SubscriptCount = $00

.endscope

.scope IncorrectStatement

SavedStack = $00

.endscope

.scope MoveUpwards

MoveFrom = $00

.endscope

.scope PutDirection

Direction = $00

.endscope

.scope ReadCharacters

Character = $00

.endscope

.scope ReadInteger

;; The digit, in a word.
Digit = $00

.endscope

.scope ReadLineNumber

Digit = $00

.endscope

.scope ReadNumberItem

ItemLength = $00

.endscope

.scope ReadOption

OtherFollows = $00

.endscope

.scope ReadOptions

OtherFollows = $00

.endscope

.scope ScanKeyboard

Keyboard = $00

.endscope

.scope ScanProgram

ParameterName = $00

.endscope


Scratchpad = $00

.scope StatementBreak

SetsBreaks = $00

.endscope

.scope StatementFor

Loops = $00

VariableValue = $00

.endscope

.scope StatementUnbreak

SetsBreaks = $00

.endscope

.scope StoreLine

MoveFrom = $00

.endscope

.scope CheckItems

DataToken = $01

.endscope

.scope GetDataToken

DataToken = $01

.endscope

.scope ReadLine

HiddenCharacter = $01

.endscope

.scope ReadNumberItem continued

DataToken = $01

.endscope

.scope ReadStringItem

DataToken = $01

.endscope

.scope StatementRead

DataToken = $01

.endscope

.scope CheckItems continued

VariablePlace = $02

.endscope

.scope CopyCharacters

Count = $02

.endscope

.scope CrunchLine continued

WordStart = $02

.endscope

.scope CrunchUnquoted

WordStart = $02

.endscope

.scope DropFileBlock

BlockSize = $02

.endscope

.scope EndCrunch

CrunchLength = $02

.endscope

.scope EnterSymbol continued

Product = $02

.endscope

.scope MakeFileBlock

BlockSize = $02

.endscope

.scope MakeRoom

TextSize = $02

.endscope

.scope OldProgram

Distance = $02

.endscope

.scope OpenFile

BlockSize = $02

.endscope

.scope PutCharacter

WordStart = $02

.endscope

.scope PutSpaces

Character = $02

.endscope

.scope PutString

Count = $02

.endscope

.scope ReadPosition

PrintColumn = $02

.endscope

.scope RemoveFile

MovedCount = $02

PreviousFile = $02

.endscope

.scope RestoreColumn

PrintColumn = $02

.endscope

.scope StartToken

WordStart = $02

.endscope

.scope StatementDelete

BlockSize = $02

.endscope

.scope StatementDisplay

Zones = $02

.endscope

.scope StatementFor continued

LoopLine = $02

.endscope

.scope StoreLine continued

TextSize = $02

.endscope

.scope EndRecord

ToColumn = $03

.endscope

.scope PutSpaces continued

ToColumn = $03

.endscope

.scope StatementDisplay continued

ToColumn = $03

.endscope

.scope AttributeInternal

FileBlock = $04

.endscope

.scope AttributeOutput

FileBlock = $04

.endscope

.scope AttributeVariable

FileBlock = $04

.endscope

.scope CallChar continued

PatternPlace = $04

.endscope

.scope CheckDisplayType

FileBlock = $04

.endscope

.scope CloseAll

FileBlock = $04

.endscope

.scope CrunchLine continued

WordPlace = $04

.endscope

.scope DoFileOperation

FileBlock = $04

.endscope

.scope DropFileBlock continued

FileBlock = $04

.endscope

.scope EndRecord continued

FileBlock = $04

.endscope

.scope EnterSymbol continued

ProductLow = $04

.endscope

.scope FindFile

FileBlock = $04

.endscope

.scope FindRecordPlace

FileBlock = $04

.endscope

.scope FinishRecord

FileBlock = $04

.endscope

.scope FunctionEof

FileBlock = $04

.endscope

.scope InputFromDisplay

FileBlock = $04

.endscope

.scope ListProgram

FileBlock = $04

.endscope

.scope MakeFileBlock continued

FileBlock = $04

.endscope

.scope OldProgram continued

FileBlock = $04

LoadedPlace = $04

.endscope

.scope OpenFile continued

FileBlock = $04

.endscope

.scope ReadRecordNumber

FileBlock = $04

.endscope

.scope RemoveFile continued

FileBlock = $04

Symbol = $04

.endscope

.scope SaveProgram

FileBlock = $04

.endscope

.scope ShowWarning

FileBlock = $04

.endscope

.scope StartProgramFile

FileBlock = $04

.endscope

.scope StartRecord

FileBlock = $04

.endscope

.scope StartScreen

FileBlock = $04

.endscope

.scope StatementClose

FileBlock = $04

.endscope

.scope StatementDelete continued

FileBlock = $04

.endscope

.scope StatementDisplay continued

FileBlock = $04

.endscope

.scope StatementFor continued

LastEntry = $04

.endscope

.scope StatementInput

FileBlock = $04

.endscope

.scope StatementOpen

FileBlock = $04

.endscope

.scope StatementPrint

FileBlock = $04

.endscope

.scope StatementRestore

FileBlock = $04

.endscope

.scope StoreLine continued

TableEntry = $04

.endscope

.scope TryFileOperation

FileBlock = $04

.endscope

.scope CallChar continued

MoveTo = $06

.endscope

.scope CheckItems continued

VariableSymbol = $06

.endscope

.scope CrunchLine continued

ComparedPlace = $06

.endscope

.scope DeleteText continued

MoveTo = $06

.endscope

.scope EditLine

OutputColumn = $06

.endscope

.scope EndRecord continued

OutputColumn = $06

.endscope

.scope EnterSymbol continued

DefaultSubscript = $06

.endscope

.scope ListProgram continued

OutputColumn = $06

.endscope

.scope MoveUpwards continued

MoveTo = $06

.endscope

.scope PutListed

OutputColumn = $06

.endscope

.scope PutSpaces continued

OutputColumn = $06

.endscope

.scope PutString continued

OutputColumn = $06

.endscope

.scope RemoveFile continued

BlockEnd = $06

.endscope

.scope ScanProgram continued

DefaultSubscript = $06

.endscope

.scope StartRecord continued

OutputColumn = $06

.endscope

.scope StartScreen continued

OutputColumn = $06

.endscope

.scope StatementDisplay continued

OutputColumn = $06

.endscope

.scope StoreLine continued

MoveTo = $06

TextPlace = $06

.endscope

.scope EditLine continued

LastColumn = $07

.endscope

.scope EndRecord continued

LastColumn = $07

.endscope

.scope InputFromDisplay continued

ItemsRead = $07

.endscope

.scope ListProgram continued

LastColumn = $07

.endscope

.scope PutListed continued

LastColumn = $07

.endscope

.scope PutString continued

LastColumn = $07

.endscope

.scope StartRecord continued

LastColumn = $07

.endscope

.scope StartScreen continued

LastColumn = $07

.endscope

.scope StatementDisplay continued

LastColumn = $07

.endscope

.scope CheckItems continued

PromptPlace = $08

.endscope

.scope CopyCharacters continued

OutputPlace = $08

.endscope

.scope DeleteText continued

TextSize = $08

.endscope

.scope EditLine continued

OutputPlace = $08

.endscope

.scope EndRecord continued

OutputPlace = $08

.endscope

.scope EnterSymbol continued

Base = $08

.endscope

.scope InputFromKeyboard

PromptPlace = $08

.endscope

.scope ListLine

OutputPlace = $08

.endscope

.scope ListProgram continued

OutputPlace = $08

Separator = $08

.endscope

.scope MakeFileBlock continued

OutputPlace = $08

.endscope

.scope PutListed continued

OutputPlace = $08

.endscope

.scope PutSpaces continued

OutputPlace = $08

.endscope

.scope ReadOption continued

Separator = $08

.endscope

.scope ReadOptions continued

Separator = $08

.endscope

.scope RemoveFile continued

MoveDistance = $08

.endscope

.scope SkipText

SkippedSize = $08

.endscope

.scope StartPrompt

PromptPlace = $08

.endscope

.scope StartRecord continued

OutputPlace = $08

.endscope

.scope StartScreen continued

OutputPlace = $08

.endscope

.scope StatementDisplay continued

OutputPlace = $08

.endscope

.scope StoreLine continued

OldSize = $08

.endscope

.scope CallSound continued

NoiseControl = $09

.endscope

.scope CheckItems continued

ProgramPlace = $0A

.endscope

.scope InputFromKeyboard continued

ProgramPlace = $0A

.endscope

.scope OldProgram continued

ImagePlace = $0A

.endscope

.scope OpenFile continued

LastFile = $0A

.endscope

.scope PushVariables

ProgramPlace = $0A

.endscope

.scope RemoveFile continued

BufferEnd = $0A

.endscope

.scope SaveProgram continued

ImagePlace = $0A

.endscope

.scope StartProgramFile continued

NameSize = $0A

.endscope

.scope CallSound continued

VolumePlace = $0B

.endscope

.scope CallChar continued

PatternByte = $0C

.endscope

.scope CallSound continued

TonePlace = $0C

.endscope

.scope CommandEdit

DigitCount = $0C

.endscope

.scope CrunchLine continued

WordLength = $0C

.endscope

.scope EnterSymbol continued

NameStart = $0C

.endscope

.scope FunctionPos

Offset = $0C

.endscope

.scope FunctionVal

TextEnd = $0C

.endscope

.scope PutString continued

CharactersLeft = $0C

.endscope

.scope ReadLineNumber continued

DigitCount = $0C

.endscope

.scope ReadOption continued

DigitCount = $0C

.endscope

.scope ReadOptions continued

DigitCount = $0C

.endscope


;; How many bytes a string needs, in a word.
StringSize = $0C

.scope FunctionPos continued

Position = $0D

.endscope

.scope ReadLine continued

RepeatDelay = $0D

.endscope

.scope CallColor

Colors = $0E

.endscope

.scope CheckItems continued

OldValueStack = $0E

.endscope

.scope EnterSymbol continued

AfterName = $0E

.endscope

.scope InputFromKeyboard continued

OldValueStack = $0E

.endscope

.scope PushVariables continued

OldValueStack = $0E

.endscope

.scope CallChar continued

ByteNumber = $10

LargestArgument = $10

.endscope


CallDevice = $10

.scope CallJoyst continued

LargestArgument = $10

.endscope

.scope CallKey

LargestArgument = $10

.endscope

.scope CallSound continued

LargestArgument = $10

SentByte = $10

.endscope

.scope EnterSymbol continued

SubscriptEnd = $10

.endscope

.scope FunctionRnd

DigitPlace = $10

.endscope

.scope InputFromDisplay continued

VariableCount = $10

.endscope

.scope InputFromKeyboard continued

VariableCount = $10

.endscope

.scope PushVariables continued

VariableCount = $10

.endscope

.scope ReadPosition continued

LargestArgument = $10

.endscope

.scope ReadVolume

LargestArgument = $10

.endscope

.scope TakeLimited

LargestArgument = $10

.endscope

.scope TakeToSixteen

LargestArgument = $10

.endscope

.scope CallChar continued

DigitPlace = $11

.endscope

.scope CheckItems continued

ItemCount = $11

.endscope

.scope CrunchData continued

ItemCount = $11

.endscope

.scope InputFromDisplay continued

ItemCount = $11

.endscope

.scope InputFromKeyboard continued

ItemCount = $11

.endscope

.scope PushVariables continued

Parentheses = $11

.endscope


EndSubprogram = $12

.scope ScanProgram continued

LastEntry = $12

.endscope

.scope StatementUnbreak continued

LineEntry = $12

.endscope

.scope CrunchCall

Terminator = $13

.endscope

.scope CrunchData continued

Terminator = $13

.endscope

.scope CrunchUnquoted continued

Terminator = $13

.endscope

.scope CommandNumber

NewFirst = $14

.endscope

.scope CommandResequence

NewFirst = $14

.endscope


ConvertNumber = $14

.scope EditLine continued

EditedLine = $14

.endscope

.scope EnterSymbol continued

SymbolSize = $14

.endscope

.scope ListLine continued

EditedLine = $14

.endscope

.scope ListProgram continued

ListedLine = $14

.endscope

.scope ReadOptions continued

FirstOption = $14

.endscope

.scope EnterSymbol continued

ScanFlags = $16

.endscope

.scope FunctionService

ScanFlags = $16

.endscope

.scope ScanProgram continued

ScanFlags = $16

.endscope

.scope StoreLine continued

MovedFrom = $16

.endscope

.scope AttributeInternal continued

Given = $17

.endscope

.scope AttributeOutput continued

Given = $17

.endscope

.scope AttributeVariable continued

Given = $17

.endscope

.scope CheckDisplayType continued

CharacterOffset = $17

.endscope

.scope CheckItems continued

CharacterOffset = $17

.endscope

.scope CopyCharacters continued

CharacterOffset = $17

.endscope

.scope EditLine continued

CharacterOffset = $17

.endscope

.scope EndRecord continued

CharacterOffset = $17

.endscope

.scope FindFile continued

FileNumber = $17

.endscope

.scope FinishRecord continued

CharacterOffset = $17

.endscope

.scope ListProgram continued

CharacterOffset = $17

.endscope

.scope MakeFileBlock continued

CharacterOffset = $17

FileNumber = $17

.endscope

.scope OpenFile continued

Given = $17

.endscope

.scope PushVariables continued

CharacterOffset = $17

.endscope

.scope PutListed continued

CharacterOffset = $17

.endscope

.scope PutSpaces continued

CharacterOffset = $17

.endscope

.scope ScanProgram continued

LoopDepth = $17

.endscope

.scope StartRecord continued

CharacterOffset = $17

.endscope

.scope StartScreen continued

CharacterOffset = $17

.endscope

.scope StatementDelete continued

CharacterOffset = $17

.endscope

.scope StatementDisplay continued

CharacterOffset = $17

.endscope

.scope StatementInput continued

CharacterOffset = $17

.endscope

.scope StatementOpen continued

Given = $17

.endscope


LoadSmallCapitals = $18

;; The strings' first address, the highest: they grow down.
StringTop = $18

;; The strings' next free address, where the value stack has to end.
ValueStackLimit = $1A

;; The last string that was made.
NewString = $1C

.scope CheckItems continued

OldDataPointer = $1E

.endscope

.scope CommandNumber continued

NewStep = $1E

.endscope

.scope CommandResequence continued

NewStep = $1E

.endscope

.scope EditLine continued

NextEdited = $1E

.endscope

.scope ListProgram continued

LastListedLine = $1E

.endscope

.scope ReadOptions continued

SecondOption = $1E

.endscope


;; The place on the screen that is read or written.
ScreenPlace = $20

;; What the console ROM wants of <DoService>: an ERROR_ or a REQUEST_ value.
BasicError = $22

GreatestInteger = $22

BasicRequest = $23

Involution = $24

;; <ValueStack> when it is empty.
ValueStackBase = $24

;; The address of <DoService> for the console ROM.
BasicServices = $26

SquareRoot = $26

Exponential = $28

;; The address of <GplTable> for the console ROM.
GplRoutines = $28

;; The line's end on the screen, or in a file's record for <CrunchData>.
InputEnd = $2A

.scope InputFromDisplay continued

CharactersLeft = $2A

.endscope


Logarithm = $2A

.scope MakeRoom continued

TableRoom = $2A

.endscope


;; The place in a file's record, in the second byte.
RecordPlace = $2A

.scope StoreLine continued

TableRoom = $2A

.endscope


Cosine = $2C

;; The program's next byte.
ProgramPointer = $2C

;; The line's address in the line number table.
LinePointer = $2E

Sine = $2E

;; The line number table's start, whose last entry is the program's first line.
FirstLine = $30

Tangent = $30

Arctangent = $32

;; The line number table's last byte. The two are the same without a program.
LastLine = $32

AcceptTone = $34

;; The next DATA item, or $FF in the first byte when there are no more.
DataPointer = $34

.scope ReadRunLine

RunLine = $34

.endscope

.scope StartProgram

RunLine = $34

.endscope


BadTone = $36

;; The DATA line's address in the line number table.
DataLine = $36

;; The place in <CrunchBuffer> of the last token.
CrunchPlace = $38

;; The first of the open files, or 0.
FirstFile = $3C

;; The first of the symbols, or 0.
SymbolTable = $3E

;; The address below the last symbol or file.
FreeEnd = $40

;; The program's token, or the character that is crunched.
CurrentToken = $42

;; The arrays' first subscript, 0 or 1.
OptionBase = $43

;; 0 for a statement that was typed, otherwise a program runs. Also a line's number, in a word, while it is edited.
ProgramRuns = $44

NextNumber = $46

NumberStep = $48

.scope CommandResequence continued

RenumberedToken = $4A

.endscope


;; The floating-point accumulator, where values are.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $4A

.scope ListLine continued

CharactersLeft = $4A

WordList = $4A

.endscope

.scope RemoveFile continued

StringPlace = $4A

SubscriptsLeft = $4A

.endscope

.scope CommandResequence continued

ProductLow = $4C

SearchedLine = $4C

.endscope

.scope FunctionService continued

FunctionFlags = $4C

.endscope

.scope GetMemory

Available = $4C

MovedBytes = $4C

StringEnd = $4C

.endscope

.scope ListLine continued

AfterWord = $4C

.endscope

.scope ListProgram continued

BytesLeft = $4C

.endscope

.scope ReadInteger continued

ProductLow = $4C

.endscope

.scope RemoveFile continued

ElementPlace = $4C

SubscriptPlace = $4C

.endscope


;; <TYPE_STRING> for a string. A number has its second digit in base 100 here, which is less.
ValueType = $4C

.scope GetDataToken continued

FromGrom = $4D

.endscope

.scope ListLine continued

SpaceBefore = $4D

.endscope

.scope CommandResequence continued

NewNumber = $4E

.endscope

.scope CrunchLine continued

HeldNumber = $4E

.endscope

.scope GetMemory continued

Needed = $4E

OldLimit = $4E

StringBytes = $4E

.endscope

.scope ListLine continued

WordSize = $4E

.endscope

.scope RemoveFile continued

Elements = $4E

.endscope


;; A string's address in VDP RAM, and its length, in a word.
StringAddress = $4E

.scope CommandResequence continued

SkippedLength = $50

.endscope

.scope ListLine continued

ListedToken = $50

.endscope

.scope RemoveFile continued

ElementCount = $50

.endscope


StringLength = $50

.scope CollectStrings

OldString = $52

.endscope

.scope ConcatenateService

SourceInGrom = $52

.endscope

.scope CopyFromRam

SourceInGrom = $52

.endscope

.scope CopyString

SourceInGrom = $52

.endscope

.scope FunctionSeg

SourceInGrom = $52

.endscope

.scope FunctionVal continued

SourceInGrom = $52

.endscope

.scope ListLine continued

WordPlace = $52

.endscope

.scope MakeString

SavedFrom = $52

.endscope

.scope MoveStringUp

OldString = $52

.endscope

.scope CollectStrings continued

NewPlace = $54

.endscope


;; An error's number in floating point.
FloatError = $54

.scope ListLine continued

LastListed = $54

.endscope

.scope MoveStringUp continued

NewPlace = $54

.endscope

.scope PutListed continued

LastListed = $54

.endscope


;; Where <ConvertNumber> leaves its text in the scratchpad, and the text's length.
TextAddress = $55

.scope CollectStrings continued

StringBytes = $56

.endscope

.scope DoFileOperation continued

Operation = $56

.endscope

.scope DropParameter

VariableOfString = $56

.endscope

.scope FreeTemporary

VariableOfString = $56

.endscope

.scope FunctionSeg continued

Excess = $56

.endscope

.scope GetStringSpace

NewLimit = $56

.endscope

.scope MoveStringUp continued

StringBytes = $56

.endscope


;; The name of a device or a subprogram, for <CallDevice>.
NamePointer = $56

TextLength = $56

.scope CollectStrings continued

StringVariable = $58

.endscope

.scope GetStringSpace continued

LeastLimit = $58

.endscope

.scope MoveStringUp continued

PartSize = $58

.endscope


;; A name's length for the console ROM's search.
NameLength = $59

.scope MoveStringUp continued

PartPlace = $5A

.endscope


;; The other floating-point number.
;;
;; Also: ARG (TIEA81, TIGPL)
Arg = $5C

.scope CallChar continued

Digit = $5C

MoveCount = $5C

.endscope

.scope CrunchLine continued

AfterName = $5C

LineNumberWord = $5C

.endscope

.scope DeleteText continued

MoveCount = $5C

.endscope

.scope DoFunction

FunctionAddress = $5C

.endscope

.scope FunctionAtn

FunctionAddress = $5C

.endscope

.scope FunctionCos

FunctionAddress = $5C

.endscope

.scope FunctionEof continued

SearchedFile = $5C

.endscope

.scope FunctionExp

FunctionAddress = $5C

.endscope

.scope FunctionLog

FunctionAddress = $5C

.endscope

.scope FunctionPos continued

ComparedPlace = $5C

.endscope

.scope FunctionSeg continued

PartLength = $5C

.endscope

.scope FunctionSin

FunctionAddress = $5C

.endscope

.scope FunctionSqr

FunctionAddress = $5C

.endscope

.scope FunctionTan

FunctionAddress = $5C

.endscope

.scope MoveUpwards continued

MoveCount = $5C

.endscope

.scope NumberToDigits

Dividend = $5C

.endscope

.scope ReadLine continued

ShiftedPlace = $5C

.endscope

.scope StatementFor continued

StackItem = $5C

.endscope

.scope StoreLine continued

MoveCount = $5C

MovedCount = $5C

.endscope

.scope CallChar continued

DigitText = $5E

MoveDistance = $5E

.endscope

.scope CheckStacks

StackEnd = $5E

.endscope

.scope EditLine continued

InputLimit = $5E

.endscope

.scope FunctionEof continued

FileStatus = $5E

OldOperation = $5E

.endscope

.scope FunctionSeg continued

PartStart = $5E

.endscope

.scope FunctionService continued

ArgumentType = $5E

.endscope

.scope ListLine continued

ListedNumber = $5E

.endscope

.scope NumberToDigits continued

Quotient = $5E

.endscope

.scope ReadLine continued

InputLimit = $5E

.endscope

.scope ShowLineNumber

ShownNumber = $5E

.endscope

.scope ShowWarning continued

ErrorDigits = $5E

.endscope

.scope StatementFor continued

ItemsSize = $5E

.endscope

.scope CallChar continued

DigitCount = $60

.endscope

.scope ConcatenateService continued

SecondString = $60

.endscope

.scope EditLine continued

LineUnchanged = $60

.endscope

.scope FunctionPos continued

SearchedString = $60

.endscope

.scope ReadLine continued

LineUnchanged = $60

.endscope

.scope ListNumber

DigitsLeft = $61

.endscope

.scope NumberToDigits continued

DigitsLeft = $61

.endscope

.scope PutLineNumber

DigitsLeft = $61

.endscope

.scope ReadLine continued

CursorPlace = $61

.endscope

.scope ConcatenateService continued

SecondLength = $62

.endscope

.scope FunctionPos continued

SearchedLength = $63

.endscope

.scope ReadLine continued

Inserts = $63

.endscope

.scope ConcatenateService continued

CopyPlace = $64

.endscope

.scope FunctionPos continued

CharactersLeft = $64

.endscope

.scope FunctionService continued

FunctionSymbol = $64

.endscope

.scope DropParameter continued

ParameterSymbol = $66

.endscope

.scope FunctionService continued

ArgumentCount = $66

.endscope

.scope MakeItemString

ItemPlace = $66

.endscope

.scope ReadStringItem continued

ItemPlace = $66

.endscope

.scope StatementInput continued

ItemPlace = $66

.endscope


;; Where <CopyString> finds the string.
StringSource = $66

.scope ListNumber continued

DigitPlace = $67

.endscope

.scope NumberToDigits continued

DigitPlace = $67

.endscope

.scope PutLineNumber continued

DigitPlace = $67

.endscope

.scope ConcatenateService continued

LengthLeft = $68

.endscope

.scope EnterSymbol continued

FunctionPlace = $6C

.endscope


;; The value stack's top, in VDP RAM.
;;
;; Also: VSPTR (TIEA81, TIGPL)
ValueStack = $6E

;; The last address of VDP RAM.
MemoryTop = $70

DataStack = $72

SubroutineStack = $73

KeyboardNumber = $74

KeyCode = $75

JoystickY = $76

;; The address of a message in GROM.
MessageAddress = $76

.scope ShowWarning continued

SavedToken = $76

.endscope


JoystickX = $77

RandomByte = $78

VdpTimer = $79

;; Also: STATUS (TIEA81, TIGPL)
GplStatus = $7C

CharacterBuffer = $7D

;; Also: YPT (TIGPL)
ScreenRow = $7E

;; Also: XPT (TIGPL)
ScreenColumn = $7F

;; Not 0 while the [Equation Calculator](Ti994Calculator.asm) runs: its work area is the screen's last six rows.
CalculatorRuns = $82

;; The FLAG_ bits.
BasicFlags = $88

;; Not 0 when the program is in GROM.
GromFlag = $89

RandomSeed = $C0

SoundTimer = $CE

;; The sound chip's port.
SoundPort = $0100

;; The screen's last row, where lines are typed.
InputRow = $02E0

InputRowEnd = $02FE

;; The patterns of the characters as the screen has them, from code 0. Those before the space aren't there.
CharacterPatterns = $0300

ColorTable = $0300

;; A line as tokens.
CrunchBuffer = $0320

CrunchBufferEnd = $03BE

;; Where a part of the scratchpad is kept.
SavedScratchpad = $03C0

;; The string of CHR$, of one character.
OneCharacter = $03DD

;; The first of the symbols, without that of a function's parameter.
ProgramSymbols = $03E0

;; The list of the tones that SOUND plays.
SoundList = $03E2

;; For CONTINUE, the line's address in the line number table, or 0.
ContinuePlace = $03EC

CursorPattern = $03F0

;; The first address of the value stack, until CALL CHAR needs patterns there.
ValueStackStart = $05F8

;; A file for the commands on programs.
ProgramFile = $0600

ListFile = $0608

EquationCalculator = $1158

;; The mark, and the version. Then come the addresses of a header's lists: for this one the programs, and the
;; subprograms.
Grom1Header = $2000

;; The routines' entries, at fixed addresses.
BasicEntries = $2010

TextWarning = $2022

MessageIncorrectStatement = $202C

MessageBadName = $2040

MessageMemoryFull = $2049

MessageCantContinue = $2055

MessageBadValue = $2064

MessageNumberTooBig = $206E

MessageStringNumberMismatch = $207D

MessageBadArgument = $2094

MessageBadSubscript = $20A1

MessageNameConflict = $20AF

MessageCantDoThat = $20BD

TextReady = $20CB

MessageBadLineNumber = $20D9

TextBreakpoint = $20E9

MessageForNextError = $20F9

TextTryAgain = $2108

MessageIoError = $2113

MessageFileError = $211D

MessageInputError = $2128

MessageDataError = $2134

MessageLineTooLong = $213F

;; <CrunchLine>, for the Equation Calculator.
CrunchCalculatorLine = $214D

;; The items for the console's menu.
ProgramItem = $214F

BasicItem = $2167

;; The patterns of <CURSOR> and <EDGE>.
CursorPatterns = $217D

;; The VDP's registers 2 to 4: the screen is at 0, the colors at <ColorTable>, and the patterns at 0.
ScreenRegisters = $218D

;; NEW, and the start of TI BASIC: forgets the program, and shows TI BASIC READY.
CommandNew = $2190

.scope CommandNew

Clear = $21B3

.endscope


;; The loop of the commands: reads a line, and does it or puts it in the program.
ReadCommands = $21B6

.scope ReadCommands

ReadLine = $21C1

.endscope


;; Forgets the symbols, the strings, OPTION BASE and where CONTINUE goes on.
ClearVariables = $2248

;; LIST: <ListProgram>, if there is a program.
CommandList = $2262

;; RUN, from the first line or the one whose number follows.
CommandRun = $226A

.scope CommandRun

Start = $227A

.endscope


;; CONTINUE, without a number after it: goes on where the program stopped.
CommandContinue = $2286

;; NUMBER: the number to start with, and the step, otherwise 100 and 10.
CommandNumber = $22AB

CommandSave = $22BE

CommandOld = $22C6

;; RESEQUENCE: gives the lines new numbers, from 100 by 10 or as the command says.
CommandResequence = $22C9

.scope CommandResequence continued

FindLine = $2320

.endscope


;; BYE: closes the files, and starts the console again.
CommandBye = $2361

;; CAN'T DO THAT: the statement or the command needs a program, or can't be in one.
CantDoThat = $2365

;; Moves the line number table's start down, or shows MEMORY FULL.
;;
;; In: MakeRoom::TextSize = a line's length; MakeRoom::TableRoom = how many bytes more.
;; Out: MakeRoom::TableRoom = the bytes in all.
MakeRoom = $2371

;; Moves bytes of VDP RAM to higher addresses, the last first. The routine starts at <MoveUpwards::Move>.
;;
;; In: MoveUpwards::MoveFrom = the last byte's address; MoveUpwards::MoveTo = the address for it; MoveUpwards::MoveCount
;; = how many bytes.
MoveUpwards = $2388

.scope MoveUpwards continued

Move = $238C

.endscope


;; EDIT and a line's number: shows the line to change it.
CommandEdit = $2396

;; A line's number alone, with the key up or down: the same as EDIT.
EditAfterNumber = $23A7

;; Shows a line of the program on the screen's last rows, and changes the program as it is edited. The keys up and down
;; go on with the line before and after.
;;
;; In: ProgramRuns = the line's number.
EditLine = $23AC

;; Starts a program that is in a cartridge's GROM. The first and the last address of its line number table follow the
;; call.
StartGromProgram = $2436

;; The VDP's register 1.
DisplayRegister = $2475

;; Changes the line at <ScreenPlace> on the screen to tokens in <CrunchBuffer>, with its number in <ProgramRuns>, or
;; there 0 without one.
CrunchLine = $2476

;; The words after which <CrunchLine> takes a number for a line's.
LineNumberWords = $25F9

;; REM: the line's rest as it is.
CrunchRemark = $2603

;; LIST: a device's name in quotes, and a colon.
CrunchList = $260D

;; DATA, OLD and SAVE: strings without quotes, or in quotes, with commas between them.
CrunchItems = $2628

;; The items of INPUT, as <CrunchItems>, from the line at <ScreenPlace>. It returns with the condition for an error.
;;
;; Out: CrunchData::ItemCount = how many commas there are.
CrunchData = $262F

;; CALL: the subprogram's name.
CrunchCall = $265F

;; The line's end: a 0, and after it the length of the tokens with the 0, which <CurrentToken> has too.
EndCrunch = $2678

;; INCORRECT STATEMENT, or for <CrunchData> a return with the condition.
IncorrectStatement = $2689

;; After an error: goes on with the next line, for which NUMBER gives the same number again.
LineError = $26A0

;; Crunches a string in quotes. Two quotes are one in the string.
CrunchQuoted = $26A6

;; Leaves a byte for the length of the text that follows, and points <StartToken::WordStart> at it.
StartToken = $26CD

;; Puts the crunched line in the program, in the place of one with its number, or deletes that one if there is only the
;; number. While NUMBER gives the numbers, a number alone ends that instead, and deletes nothing. It returns with the
;; condition then, and if the line that was to be deleted isn't there.
StoreLine = $26D6

;; Crunches a number's characters after <TOKEN_UNQUOTED> and their count. <CrunchNumber::Digits> are what it takes, with
;; a point and an exponent.
CrunchNumber = $27D3

.scope CrunchNumber

Digits = $27FC

.endscope


;; Clears the screen, and loads TI BASIC's characters, colors and registers.
LoadScreen = $2807

.scope LoadScreen

LoadPatterns = $2818

.endscope


Unused283F = $283F

;; More of this GROM's routines for the other one, at fixed addresses.
EditorEntries = $2840

;; TI BASIC's words by their length, from one character to ten. A word is before its token.
WordLists = $2874

Words1 = $2888

Words2 = $28A7

Words3 = $28B4

Words4 = $2935

Words5 = $298B

Words6 = $29B6

Words7 = $29E8

Words8 = $2A09

Words9 = $2A2E

Words10 = $2A43

;; Reads a line on the screen's last row, with the keys that edit it, until ENTER, up or down. The screen moves up when
;; the row is full.
;;
;; Out: InputEnd = the line's end; KeyCode = the last key.
ReadLine = $2A5A

.scope ReadLine continued

;; Edits a line that is shown already, from <ScreenPlace> to <InputEnd>.
;;
;; In: InputLimit = the last place that it may fill.
EditUnchanged = $2A61

.endscope


;; Takes a line's text out of the program: the texts below it, and the table, move up.
;;
;; In: LinePointer = the line's address in the table.
;; Out: LinePointer = the new place of its text's address.
DeleteText = $2BC5

;; Reads a command's two numbers: 100 and 10 without them, and a comma between them. <ReadOptions::FromHere> has other
;; values and another separator.
;;
;; In: ReadOptions::Separator = the character between them.
;; Out: ReadOptions::FirstOption = the first number; ReadOptions::SecondOption = the second.
ReadOptions = $2C17

.scope ReadOptions continued

FromHere = $2C22

.endscope


;; Gets the line's next character that isn't a space. <SkipSpaces::Check> starts with the one that there is.
;;
;; Out: CurrentToken = the character; GplStatus = the condition, set at the line's end.
SkipSpaces = $2C61

.scope SkipSpaces

Check = $2C66

.endscope


;; Puts <CurrentToken> in <CrunchBuffer>, or shows LINE TOO LONG.
PutToken = $2C70

;; Puts a character of a text in <CrunchBuffer>, and gets the next.
;;
;; In: PutCharacter::WordStart = the address of the text's length.
PutCharacter = $2C8C

;; Gets the line's next character, over the screen's edges.
;;
;; Out: CurrentToken = the character; GplStatus = the condition, set at the line's end.
GetCharacter = $2C92

;; Crunches a string without quotes, up to a character or the line's end, without the spaces after it. The TI-99/4A's
;; makes small letters capitals when `MakesCapitals` isn't 0.
;;
;; In: CrunchUnquoted::Terminator = the character.
CrunchUnquoted = $2CAC

;; Reads digits of the program.
;;
;; Out: Fac = the number, in a word; GplStatus = the condition, set if it is more than 32767. A mistake
;; of the TI-99/4's: it takes 65536 to 65539 for 0 to 3, as it misses the last digit's carry.
ReadInteger = $2CE0

;; Shows * WARNING: and a message, whose address follows the call. In a program, the line's number is with it.
ShowWarning = $2D0A

;; Shows an error's message, whose address follows the call. For a command that is all. A statement also ends, and
;; the functions' items leave the value stack. A program's files are closed, and its loops leave the stack too. In the
;; TI-99/4's Equation Calculator it returns to the caller of what failed, with <BasicError> set.
ShowError = $2D84

;; Shows a line of the program, or puts it in a file's records.
;;
;; In: ListLine::EditedLine = the line's address in the table; OutputColumn, LastColumn, ListLine::OutputPlace = as for
;; <PutListed>.
ListLine = $2DFD

;; Reads a line number if there is one.
;;
;; In: CurrentToken = a character; ReadOption::Separator = what may follow the number.
;; Out: ProgramRuns = the number; ReadOption::DigitCount = 0 if there is none; ReadOption::OtherFollows = 0 if
;; <ReadOption::Separator> follows.
ReadOption = $2EF9

;; Reads a line's number, or shows BAD LINE NUMBER for 0 or more than 32767. A mistake: it takes 65537 to 65539 for 1 to
;; 3, as it misses the last digit's carry.
;;
;; In: CurrentToken = the first digit.
;; Out: ProgramRuns = the number; Fac = the same.
ReadLineNumber = $2F12

BadLineNumber = $2F43

;; Checks that a command has nothing more.
EndOptions = $2F4F

;; <PutListed>, and then <GetProgramToken>.
PutAndGetToken = $2F55

;; Gets the program's next token.
;;
;; Out: CurrentToken = the byte; GplStatus = the condition, set at the line's end.
GetProgramToken = $2F58

;; Finds a line in the line number table.
;;
;; In: ProgramRuns = the number.
;; Out: LinePointer = the line, or else the first after it, or without one the last line; GplStatus = the condition, set
;; if it is the line.
FindLine = $2F62

;; Changes a number to digits.
;;
;; In: NumberToDigits::Quotient = the number, in a word.
;; Out: NumberToDigits::DigitPlace = the scratchpad's address of its digits; NumberToDigits::DigitsLeft = how many there
;; are.
NumberToDigits = $2F81

;; Shows a number with <PutListed>.
;;
;; In: Arg = the number, in its second word.
ListNumber = $2F9F

Unused2FAB = $2FB0

;; Shows a number at <ScreenPlace>.
;;
;; In: Arg = the number, in its second word.
PutLineNumber = $2FB4

;; Goes to the program's next line.
;;
;; In: LinePointer = the place of the line's text's address in the table.
;; Out: LinePointer = the place of the next line's text's address; ProgramPointer = the byte after its first token;
;; CurrentToken = that token.
NextProgramLine = $2FC9

PutListedQuote = $2FE5

;; Shows a character of a listed line, or writes it to a file. A full row or record is written before it.
;;
;; In: CurrentToken = the character.
;; Out: PutListed::LastListed = the character.
PutListed = $2FE8

;; Scans the program before it runs, or the statement that was typed: makes the symbols of its variables, arrays and
;; functions, and checks FOR and NEXT, OPTION BASE and the parentheses of arrays. Then it starts the program.
;;
;; The place of an array's subscripts on the data stack is used to find their count.
ScanProgram = $3004

.scope ScanProgram continued

LoopIsOpen = $306D

ReadLine = $3075

Statement = $307B

;; The rest of a statement: its names, and the statements in it.
NextToken = $3189

.endscope


;; Makes the symbol of the name in the program, if there isn't one, and checks that it is used as before.
;;
;; <EnterSymbol::Enter> makes one of the length in <NameLength>, 0 for a function without a parameter, and
;; <EnterSymbol::FromName> has the name's first character
;; already.
;;
;; In: EnterSymbol::ScanFlags = the SCAN_ flags.
;; Out: SymbolTable = the symbol, if it is new; CurrentToken = the token after the name, for DIM
;; after its subscripts, and for the use of a new array or function the one after the left parenthesis. For the use of a
;; known one it is the right parenthesis, and <ProgramPointer> is after the left one.
EnterSymbol = $31F3

.scope EnterSymbol continued

FromName = $31FB

Enter = $323D

.endscope


MemoryFull = $3461

;; Checks whether a character may be in a name: a digit, a capital, @, [, \, ] or _. The TI-99/4A's takes a small letter
;; too, and makes it a capital.
;;
;; In: CurrentToken = the character.
;; Out: CurrentToken = the character, on the TI-99/4A a capital for a small letter; GplStatus = the condition,
;; set if it may.
CheckNameCharacter = $3466

;; Gets the program's next token, or shows INCORRECT STATEMENT at the statement's end.
GetNeededToken = $3480

;; Skips a <TOKEN_QUOTED>'s or a <TOKEN_UNQUOTED>'s text.
SkipText = $3487

;; Makes room for a symbol or a file: moves the strings down if there is no room above them.
;;
;; In: Fac = how many bytes.
GetMemory = $3492

Unused350B = $350B

ToIncorrectStatement = $3510

;; CALL CLEAR: clears the screen.
CallClear = $351C

;; 111,834 in floating point. Divided by a tone's frequency, it gives the sound chip's count.
SoundClock = $3527

;; The sound list for a note: a table with the noise's volume, off unless there is one, for the note's time, and then
;; one that turns all off.
SilentList = $352F

;; CALL SOUND: a duration, and up to three tones and a noise, each with its volume. It waits for the note before, unless
;; the duration is negative.
CallSound = $3538

;; CALL HCHAR: a character repeated to the right.
CallHchar = $3609

;; The end of HCHAR and VCHAR, and of the subprograms with <EndCall>.
RestoreColumn = $3618

;; Checks for the right parenthesis, and goes on with the program.
EndCall = $361B

;; CALL VCHAR: a character repeated down the screen, and then in the next column.
CallVchar = $3625

;; CALL CHAR: a character's pattern, as text of hexadecimal digits. The characters from 128 on (the TI-99/4's from 96
;; on) have their patterns where the value stack is, which moves up for them.
CallChar = $363E

;; CALL KEY: scans a part of the keyboard, for a key's code and a status: 1 for a new key, -1 for the one before, and 0
;; for none.
CallKey = $370C

;; CALL JOYST: a joystick's place to the right and up, each -4, 0 or 4.
CallJoyst = $3744

;; Gets the parenthesis after a subprogram's name, and then <ReadArgument>.
StartArguments = $3763

;; Evaluates an argument with a comma after it.
ReadArgument = $376B

;; <TakePositive> to 16.
TakeToSixteen = $3775

;; Changes <Fac> to an integer from 1 to <TakeLimited::LargestArgument>, or shows BAD VALUE.
TakePositive = $3779

;; Changes <Fac> to an integer from 0 to <TakeLimited::LargestArgument>, or shows BAD VALUE.
TakeLimited = $3781

;; Reads a row and a column.
;;
;; Out: ScreenRow = the row, from 0; ScreenColumn = the column, from 0; ReadPosition::PrintColumn = <ScreenColumn>
;; before, PRINT's.
ReadPosition = $378A

;; Gets the token after a subprogram's name.
GetCallToken = $37AC

;; CALL SCREEN: the screen's color.
CallScreen = $37B7

;; Reads a row, a column, a character and how often, which is 1 without it.
ReadCharacters = $37CE

Unused37F2 = $37F2

;; The routines' entries, at fixed addresses.
FileEntries = $4000

;; OPEN: a number, the file's name, and its attributes in any order.
StatementOpen = $401E

;; Reads the number after an attribute of OPEN, which has to be more than 0.
ReadAttributeNumber = $408D

AttributeOutput = $4095

AttributeVariable = $40AB

AttributeInternal = $40D1

;; Gives back the memory of a file that wasn't opened.
DropFileBlock = $40E7

BadOpen = $40F2

;; Shows INCORRECT STATEMENT, and goes back to the commands.
IncorrectFileStatement = $40F5

OpenFile = $40FD

;; DELETE: a file's name.
StatementDelete = $4160

;; CLOSE: a file's number, and :DELETE to delete the file.
StatementClose = $4174

;; Closes all the files, the last first. The routine starts at <CloseAll::Start>.
;;
;; An I/O error in writing the last record is only a warning here, and one in closing shows nothing.
CloseAll = $41B8

.scope CloseAll continued

Start = $41CF

.endscope


;; RESTORE, for a file or for DATA.
StatementRestore = $41D7

.scope StatementRestore continued

FindDataLine = $420E

.endscope


;; PRINT, to a file or to the screen.
;;
;; The code after an item is reached by <SeparatorReturn>, which changes the address that it returns to.
StatementPrint = $4227

;; DISPLAY, which is PRINT to the screen.
StatementDisplay = $426C

;; Checks where PRINT writes text.
;;
;; Out: GplStatus = the condition, set for the screen, or a file of the type DISPLAY.
CheckDisplayType = $433A

;; INPUT, from a file or from the keyboard.
StatementInput = $4344

;; INPUT from a file of the type DISPLAY: the records are crunched as a line from the keyboard is.
InputFromDisplay = $4411

;; INPUT from the keyboard, with a prompt if there is a colon after a string.
InputFromKeyboard = $44B4

;; Checks that INPUT's items are right for the variables, before any variable changes.
CheckItems = $452E

;; Finds where a file's record goes on.
;;
;; Out: ScreenPlace = the next item's address.
FindRecordPlace = $45C8

;; Scrolls if the prompt has filled the row.
;;
;; Out: StartPrompt::PromptPlace = where to go on.
StartPrompt = $45D5

;; READ. It starts at <StatementRead::Start>.
StatementRead = $45E3

.scope StatementRead continued

Start = $45E5

.endscope


;; OLD: loads a program. Its first bytes are the header that <SaveProgram> writes.
OldProgram = $4644

;; SAVE: writes the line number table and the lines' texts, after a header: the exclusive or of the next two words, the
;; table's end, its start, and the memory's end.
SaveProgram = $46E8

EndProgramFile = $4731

;; LIST: the lines from one number to another, on the screen or to a device.
ListProgram = $4738

;; <ListFile>'s first bytes: a file of the type DISPLAY with variable records, for OUTPUT.
ListFileBlock = $480A

;; EOF: 0, 1 at a file's end, or -1 when the device is full as well.
FunctionEof = $4817

FloatOneForEof = $486C

;; Makes <ProgramFile> with a device's name for OLD and SAVE.
StartProgramFile = $4874

;; Checks an INPUT's variables to the statement's end, and pushes the symbol of each.
;;
;; Out: PushVariables::VariableCount = how many; PushVariables::OldValueStack = <ValueStack> before;
;; PushVariables::ProgramPlace = the byte after the first variable's first character in the
;; program.
PushVariables = $48B8

;; Makes a temporary string in <Fac>, without its characters.
;;
;; In: StringSize = the length.
MakeString = $48F6

;; Makes a temporary string of an item in VDP RAM.
;;
;; In: StringSize = its length; MakeItemString::ItemPlace = its address.
MakeItemString = $4914

;; Reads a number of <CrunchItems>' tokens.
;;
;; In: ReadNumberItem::DataToken = the item's token; DataPointer = the address of the text's length.
;; Out: Fac = the number; DataPointer = the address after the text; GplStatus = the condition, set if the item is a
;; number.
ReadNumberItem = $4922

;; Gets a byte of a DATA line. <GetDataToken::ByFlag> gets it from GROM if `$4D` isn't 0, and <GetDataToken::FromRam>
;; from VDP RAM.
;;
;; Out: GetDataToken::DataToken = the byte.
GetDataToken = $4939

.scope GetDataToken continued

ByFlag = $493D

FromRam = $4941

.endscope


;; Reads a string's item, which may be empty.
;;
;; In: ReadStringItem::DataToken = its token.
;; Out: ReadStringItem::ItemPlace = the text's address; StringLength = its length; GplStatus = the condition, set if it
;; isn't an item.
ReadStringItem = $4953

;; Reads # and a file's number, up to a colon.
;;
;; Out: Fac = the number; GplStatus = the condition, set for 0 or less.
ReadFileNumber = $497A

;; Changes <Fac> to an integer.
;;
;; Out: GplStatus = the condition, set if it is 0 or less.
TakeInteger = $4983

;; Finds an open file.
;;
;; In: Fac = its number.
;; Out: FindFile::FileBlock = its block; GplStatus = the condition, set if there is one.
FindFile = $4998

;; Writes the record that a PRINT has left open.
FinishRecord = $49B7

;; Takes a file's block and its buffer out of memory: what is below them, files and symbols, moves up.
RemoveFile = $49CD

;; Changes TAB's number to an integer, of at least 1.
ReadTabStop = $4AE0

;; Reads ,REC and a record's number, if a comma follows.
ReadRecordNumber = $4AEA

;; Skips a token, with its text or line number.
;;
;; Out: GplStatus = the condition, set at the statement's end.
SkipProgramToken = $4B16

;; Makes a temporary string of a text in the scratchpad.
;;
;; In: TextAddress = the text's address; TextLength = its length.
MakeTextString = $4B3A

;; Puts a column that is past the line's end in the line.
;;
;; In: Fac = a column, in a word; ValueType = the length of a line.
;; Out: Fac = the column in its line, from 1, in a word.
TakeColumn = $4B49

;; At a separator or the end of a PRINT, changes the return address, so that the caller goes on in <StatementDisplay>
;; with what the separator does.
SeparatorReturn = $4B56

;; Reads a file's name, and makes its block.
;;
;; In: MakeFileBlock::FileNumber = the file's number.
;; Out: MakeFileBlock::FileBlock = the block.
MakeFileBlock = $4B88

;; Copies a string's characters to the screen or a record.
;;
;; In: CopyCharacters::Count = how many; StringAddress = the first; CopyCharacters::OutputPlace = where to;
;; CopyCharacters::CharacterOffset = what to add to each.
CopyCharacters = $4BCD

;; Ends the line: scrolls the screen, or writes the record, and starts the next.
;;
;; Out: EndRecord::OutputPlace = the new line's start; EndRecord::OutputColumn = 1.
EndRecord = $4BE3

;; Goes on with a file's record.
StartRecord = $4C11

;; Puts spaces up to a column, or zeros in an INTERNAL file.
;;
;; In: PutSpaces::ToColumn = the column.
PutSpaces = $4C2A

;; Puts a string on the screen or in records, with a new line where one is full.
;;
;; In: StringAddress = the first character; StringLength = how many.
PutString = $4C4B

;; Goes on with the screen's last row, where the last PRINT stopped.
StartScreen = $4C78

;; Does the operation whose number follows the call, or shows I/O ERROR.
;;
;; In: DoFileOperation::FileBlock = the file's block.
DoFileOperation = $4C96

;; Calls the file's device.
;;
;; Out: GplStatus = the condition, set if there was no error.
TryFileOperation = $4CA3

;; I/O ERROR for an OPEN.
OpenError = $4CC7

;; Shows I/O ERROR, or the warning for a file that <CloseAll> closes.
IoError = $4CCA

FileError = $4CE5

Unused4CF4 = $4CF4

;; More of this GROM's routines, at fixed addresses.
ProgramEntries = $4D00

;; The subprograms of CALL: the next item, the routine, and the name after its length.
SubprogramItems = $4D1A

ItemClear = $4D24

ItemColor = $4D2E

ItemGchar = $4D38

ItemHchar = $4D42

ItemVchar = $4D4C

ItemChar = $4D56

ItemKey = $4D5F

ItemJoyst = $4D67

ItemScreen = $4D71

BadValue = $4D7C

StringNumberMismatch = $4D81

;; <ScrollScreen::ClearRow>, for the other GROM.
ToClearRow = $4D86

;; Reads the number after RUN.
;;
;; Out: ReadRunLine::RunLine = the line's address in the line number table, by default the first line's; ProgramRuns =
;; its number.
ReadRunLine = $4D88

;; Starts the program that was scanned, or the statement that was typed: gives the console ROM its entries of GPL, and
;; goes to it.
StartProgram = $4DAE

.scope StartProgram continued

GoOn = $4DBD

.endscope


;; What the console ROM can't do itself.
;;
;; In: BasicRequest = 0 at the program's end, or a REQUEST_ value as in [the console ROM](Ti99Console.asm), or 3 for the
;; error in
;; <BasicError>.
DoService = $4DE9

.scope DoService

Stop = $4E36

ShowBreak = $4E3A

ToCommands = $4E53

;; The program's end: ** DONE **, and the files are closed. A program in GROM goes back to what started it.
;; The TI-99/4's Equation Calculator only goes on.
End = $4E59

.endscope


;; The GPL routines of the statements and functions, for the console ROM's tables `StatementTable` and `ValueTable`.
GplTable = $4E87

;; EOF, the table's last entry.
ToFunctionEof = $4ED1

FunctionAbs = $4ED4

FunctionAtn = $4EDF

FunctionCos = $4EE5

FunctionExp = $4EEB

FunctionInt = $4EF1

FunctionLog = $4EFD

;; RND: random digits in base 100 after the point.
FunctionRnd = $4F03

FunctionSgn = $4F29

FunctionSin = $4F43

FunctionSqr = $4F49

FunctionTan = $4F4F

;; Evaluates a function's argument, and goes to the monitor's routine, which returns to <DoFunction::Return>: both
;; addresses are pushed for that.
;;
;; In: DoFunction::FunctionAddress = the routine.
DoFunction = $4F53

.scope DoFunction continued

Return = $4F6E

.endscope


BadArgument = $4F77

;; Shows STRING-NUMBER MISMATCH if <Fac> isn't a number.
CheckNumber = $4F7C

;; Shows MEMORY FULL if there isn't room for another expression.
CheckStacks = $4F82

;; A value in parentheses.
ValueParentheses = $4F9C

;; The sign -.
ValueMinus = $4FAB

;; The sign +.
ValuePlus = $4FB5

;; FOR. Its place on the value stack is three items: the limit, the step, and the variable with <LOOP_MARK> and the
;; line, for `StatementNext` in the console ROM.
StatementFor = $4FB9

.scope StatementFor continued

ReadLine = $5097

.endscope


;; 1 in floating point.
FloatOne = $50C3

;; RANDOMIZE: a new start for RND, by the time or a number.
StatementRandomize = $50CB

;; CALL: finds the subprogram's name in the cards and the GROMs.
StatementCall = $50DE

;; A string in quotes: a temporary copy.
ValueString = $5116

;; Makes a string of the program's text.
;;
;; In: CurrentToken = its length; StringSource = its address.
CopyProgramText = $5122

;; Makes a string of a text in the program.
;;
;; In: StringLength = its length, in the second byte; StringSource = its address.
;; Out: Fac = the string.
CopyString = $5125

;; Makes a string of a text in VDP RAM.
;;
;; In: StringSize = its length; StringSource = its address.
CopyFromRam = $5154

;; Space for a string, for the console ROM.
StringService = $515B

;; Finds the space for a string at the end of the others. In front of its characters are the address of the variable
;; or the value stack's entry that has it, 0 for now, and its length, and the length again is after them.
;;
;; In: StringSize = its length.
;; Out: NewString = its first character's address.
GetStringSpace = $5161

;; Room for the value stack, for the console ROM.
CollectService = $51A8

;; Moves the strings that a variable or an entry of the value stack has up, over those that nothing has any more.
;;
;; Out: StringTop = <FreeEnd>, from where the strings go down again; ValueStackLimit = the end below them.
CollectStrings = $51AE

;; Pushes a string, or shows STRING-NUMBER MISMATCH, and gets the next token.
PushString = $51ED

;; The operator &, for the console ROM: at most 255 characters.
ConcatenateService = $51F7

;; SEG$: a string, the first character's number, and how many.
FunctionSeg = $5255

FunctionLen = $52CC

;; Ends a function with a byte's value in floating point.
;;
;; In: Arg = the byte.
ByteToNumber = $52D9

FunctionChr = $52F8

FunctionAsc = $5314

;; STR$: the number's text without the space before it.
FunctionStr = $5328

;; VAL: the text without the spaces at its ends has to be a number.
FunctionVal = $5357

.scope FunctionVal continued

SkipSpaces = $5370

.endscope


;; POS: a string, the one to find in it, and where to start.
FunctionPos = $53B7

;; Moves a string with its lengths and address up, in parts so that a part doesn't overlap its new place.
MoveStringUp = $5431

StatementTrace = $5461

StatementUntrace = $5466

;; BREAK: stops the program, or marks lines to stop before them, with the first bit of their texts' addresses in the
;; table.
StatementBreak = $546B

;; UNBREAK: takes the marks away, from all the lines or those given.
StatementUnbreak = $5481

.scope StatementUnbreak continued

FindLine = $5491

.endscope


;; A function of the program, for the console ROM: the parameter gets a symbol before all others, while the function's
;; expression is evaluated.
FunctionService = $54D9

Unused55C5 = $55C5

;; Takes a function's parameter out of the symbols again.
DropParameter = $55C8

;; Reads a volume of SOUND.
;;
;; Out: Fac = the sound chip's attenuation, 0 to 15, with $F0 added, in the second byte.
ReadVolume = $5607

;; Frees a string that belongs to no variable.
;;
;; In: StringSource = the string's address, or 0 for an empty one.
FreeTemporary = $561A

;; Finds the next line with DATA.
;;
;; In: DataLine = the end of a line's entry in the table.
;; Out: DataLine = the place of the DATA line's text's address in the table; DataPointer = the first item, or $FF in its
;; first byte.
FindDataLine = $562F

;; Shows the number of the program's line at <ScreenPlace>.
ShowLineNumber = $5661

;; Shows an error of the console ROM.
ReportError = $5678

.scope ReportError

BadLineNumber = $569E

.endscope


;; A number that is too big, for the console ROM.
WarningService = $56A5

;; The operator ^, for the console ROM: raises the number on the value stack to that in <Fac>.
PowerService = $56B2

NumberTooBig = $56D1

;; Gets a line's number from the program.
;;
;; Out: Fac = the number.
GetLineNumber = $56D7

;; Moves the screen up by a row, and clears the last one between its edges. In the TI-99/4's Equation Calculator only
;; the last six rows move.
ScrollScreen = $56E9

.scope ScrollScreen

ClearRow = $56FE

.endscope


;; Changes a text in VDP RAM to a number.
;;
;; In: TextLength = its address.
;; Out: Fac = the number; TextLength = the address of the first character that isn't the number's.
TextToNumber = $570B

;; CALL GCHAR: the character on the screen, by its row and column.
CallGchar = $5719

;; CALL COLOR: a character set's two colors.
CallColor = $573D

;; Changes <Fac> to an integer from 0 to 32767, or shows BAD VALUE.
TakeWord = $576A

;; Gives JOYST's variable a value of -4, 0 or 4.
;;
;; In: Fac = 1; PutDirection::Direction = -4, 0 or 4.
PutDirection = $577F

;; Reads the two variables of KEY and JOYST, and scans the keyboard.
;;
;; In: Fac = the keyboard's number, in the second byte.
;; Out: Fac = 1; GplStatus = the condition, set for a new key.
ScanKeyboard = $579A

;; Reads a numeric variable, and pushes it for its new value.
PushVariable = $57B7

;; <CallSound>'s first values: the three tones' bytes, their volumes, a byte for no noise yet, and the places of the
;; first tone and volume. The TI-99/4's have a byte more, and the volume's place first.
SoundBytes = $57C4

;; Checks for a left parenthesis.
CheckParenthesis = $57D1

;; The patterns of the Equation Calculator's lines, from the middle of the first character: across, down, and the
;; corners at the top's left and right and the bottom's right and left.
FramePatterns = $57D7

