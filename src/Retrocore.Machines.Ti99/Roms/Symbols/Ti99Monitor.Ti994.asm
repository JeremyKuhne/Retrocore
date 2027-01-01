; rom: $0000-$17FF sha256=690861168a72a105e64a58ef2cb2626991a95ac214f92023d4c632662299ea84
; data: $0000-$000F
; data: $0045-$0049
; data: $0114-$0122
; data: $0136-$0165
; data: $0215-$022D
; data: $0248-$025B
; data: $0402-$0838
; data: $0E74-$1013
; data: $1100-$1157
; data: $1176-$11BB
; data: $129D-$129E
; data: $138E-$13A5
; data: $13FA-$13FA
; data: $1432-$1432
; data: $1440-$1440
; data: $147D-$147D
; data: $148B-$148B
; data: $1494-$1494
; data: $14AC-$14AC
; data: $14CA-$14CA
; data: $14E0-$14E0
; data: $14E9-$14E9
; data: $14F5-$14F5
; data: $14FB-$14FB
; data: $14FF-$14FF
; data: $1503-$1503
; data: $150F-$150F
; data: $151C-$151C
; data: $1522-$1522
; data: $1531-$153F
; data: $1561-$1567
; data: $1589-$1589
; data: $159E-$15A6
; data: $1620-$17FF
; equate: AddedConstant
; equate: Arg
; equate: AsksForCheck
; equate: BarCharacter
; equate: BasicFlags
; equate: CalculatorMemoryTop
; equate: CalculatorRuns
; equate: CalculatorStack
; equate: CartridgeEntry
; equate: CartridgeHeader
; equate: CharacterBuffer
; equate: CharacterOffset
; equate: CharacterSource
; equate: CharactersLeft
; equate: Coefficients
; equate: ColorTable
; equate: ComparedByte
; equate: CruBase
; equate: CrunchBuffer
; equate: CurrentToken
; equate: CursorPattern
; equate: DataStack
; equate: DecimalExponent
; equate: DecimalExponentLow
; equate: DeviceNameLength
; equate: DigitCount
; equate: DigitPointer
; equate: DigitsLeft
; equate: DsrListOffset
; equate: DsrMatches
; equate: Fac
; equate: FirstExponent
; equate: FirstMenuItem
; equate: FloatError
; equate: FloatSign
; equate: FloatVariable
; equate: FractionDigits
; equate: FractionPlace
; equate: FreeEnd
; equate: GplStatus
; equate: GromBase
; equate: GromPort
; equate: HandsetStates
; equate: HeaderByte
; equate: InputEnd
; equate: InputLimit
; equate: InputLine
; equate: InterpreterFlags
; equate: IsAssignment
; equate: KeepsPoint
; equate: KeptLine
; equate: KeyCode
; equate: KeyboardNumber
; equate: KeysFound
; equate: LeaderSeconds
; equate: LineError
; equate: MemoryTop
; equate: MenuDigit
; equate: MenuKind
; equate: MenuName
; equate: MenuPlace
; equate: MessageAddress
; equate: MessageNumber
; equate: MessagePlace
; equate: MotorBit
; equate: MotorCru
; equate: MotorValue
; equate: NameAddress
; equate: NameCount
; equate: NameLength
; equate: NamePlace
; equate: NamePointer
; equate: NameScan
; equate: NewtonSteps
; equate: OpenParentheses
; equate: Patterns
; equate: PointCount
; equate: PointPointer
; equate: PowerFirstByte
; equate: PowerOfTen
; equate: PowersLeft
; equate: ProgramKind
; equate: ProgramPointer
; equate: ProgramStart
; equate: RomItem
; equate: SavedNumber
; equate: SavedStack
; equate: SavedVariables
; equate: ScannedKeyboard
; equate: Scratchpad
; equate: ScreenColumn
; equate: ScreenPlace
; equate: ScreenRow
; equate: SearchPlace
; equate: SineQuadrant
; equate: SoundPort
; equate: SoundTimer
; equate: SpeechPort
; equate: StackAtStart
; equate: StringTop
; equate: SubroutineStack
; equate: SymbolTable
; equate: TableNames
; equate: TablePlace
; equate: TableSymbols
; equate: TapeAddress
; equate: TapeBuffer
; equate: TapeBytes
; equate: TapeFlags
; equate: TapeLength
; equate: TapeOperation
; equate: TapeRecordLength
; equate: TapeTransfer
; equate: TextPointer
; equate: ToneAddress
; equate: ValueAddress
; equate: ValueStack
; equate: ValueStackBase
; equate: ValueStackLimit
; equate: VdpPort
; equate: VdpTimer
;; The names of the TI-99/4's first GROM, the monitor's, $0000-$17FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu GPL

;; 1 assembles the 99/4QI's GROM 0, 0 (the default) the 99/4A's.
QI = 0

GET_STATUS = 3

FIND_VALUE = 20

SCREEN_OFFSET = 96

TOKEN_QUOTED = 199

TOKEN_UNQUOTED = 200

THEN_NOTHING = 254

THEN_ENTER = 255

FirstMenuItem = $00

;; The header that every GROM can start with: $AA, a version, and the lists of what it has.
GromHeader = $00

Scratchpad = $00

;; Where the table's search is, and then where the value goes on the screen.
TablePlace = $00

;; What <PowerUp> gives I/O for the CRU: the address of a bit, in a word, then how many bits and where their values are.
CruBase = $02

;; How many parentheses are open.
OpenParentheses = $02

;; Numbers for <ConvertNumber>, and other variables of the functions, whose first values <SaveVariables> keeps.
DigitPointer = $10

;; The routines' entries, which stay in place while the routines move.
;;
;; Calls a device or a subprogram by the name in a PAB, from a card or a GROM: <CallDevice>.
;;
;; Also: DSR (TIGPL)
MonitorEntries = $10

Coefficients = $12

DigitCount = $12

NewtonSteps = $12

.scope MonitorEntries

;; <ConvertNumber>.
;;
;; Also: STR (TIEA81)
ToText = $14

.endscope


PowerOfTen = $14

PointCount = $15

AddedConstant = $16

SineQuadrant = $16

TextPointer = $16

PointPointer = $17

;; The number's first byte before it is rounded.
FirstExponent = $18

KeepsPoint = $18

StringTop = $18

SavedNumber = $1A

ValueStackLimit = $1A

ScreenPlace = $20

LineError = $22

.scope MonitorEntries continued

;; Also: INT (TIEA81)
GreatestInteger = $22

.endscope


ValueStackBase = $24

.scope MonitorEntries continued

;; Also: SQR (TIEA81)
SquareRoot = $26

.endscope


;; The first two bytes of the cartridge's GROM.
CartridgeHeader = $28

.scope MonitorEntries continued

;; Also: EXP (TIEA81)
Exponential = $28

.endscope


InputEnd = $2A

.scope MonitorEntries continued

;; Also: LOG (TIEA81)
Logarithm = $2A

;; Also: COS (TIEA81)
Cosine = $2C

.endscope


ProgramPointer = $2C

.scope MonitorEntries continued

;; Also: SIN (TIEA81)
Sine = $2E

;; Also: TAN (TIEA81)
Tangent = $30

;; Also: ATN (TIEA81)
Arctangent = $32

;; <PlayAcceptTone>.
Accept = $34

;; <PlayBadTone>.
Reject = $36

.endscope


SymbolTable = $3E

FreeEnd = $40

CartridgeEntry = $42

CurrentToken = $42

Unused0045 = $45

;; The floating-point accumulator, and arguments of many routines.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $4A

;; The console's reset: turns off the sound, sets the CRU, the VDP and memory, and shows the title screen until a key.
PowerUp = $4A

TapeOperation = $4A

TapeFlags = $4B

TapeBuffer = $4C

TapeRecordLength = $4E

;; A symbol's value, from <FIND_VALUE>.
ValueAddress = $4E

NameAddress = $50

TapeBytes = $50

CharacterOffset = $52

MenuPlace = $52

;; Where a character of the name goes.
NamePlace = $52

NameScan = $52

AsksForCheck = $53

;; The length of a device's name, in a word.
DeviceNameLength = $54

;; An error's number, 1 for an overflow to 7 for a trigonometric function's argument.
FloatError = $54

DigitsLeft = $55

;; The word's low byte. For <ConvertNumber>, the form of the text, and then its address.
NameLength = $55

FractionDigits = $56

;; The address in VDP RAM of the length of a device's name in a peripheral access block (PAB), and for the device's
;; routine, the address after the name.
NamePointer = $56

PowerFirstByte = $56

FractionPlace = $57

ComparedByte = $58

MenuDigit = $58

MessageAddress = $58

NameCount = $58

RomItem = $58

SavedStack = $58

;; The tone that <MonitorEntries::Accept> and <MonitorEntries::Reject> play.
ToneAddress = $58

HeaderByte = $59

;; For the TI-99/4's menu, how many keyboards have a key down.
KeysFound = $59

StackAtStart = $5A

;; The other floating-point number.
;;
;; Also: ARG (TIEA81, TIGPL)
Arg = $5C

MenuKind = $5C

TapeLength = $5C

InputLimit = $5E

TapeAddress = $5E

LeaderSeconds = $62

MessageNumber = $62

;; I/O's operation for a record.
TapeTransfer = $62

MessagePlace = $64

MotorBit = $66

MotorCru = $68

MenuName = $6A

;; How many items the searches have found.
DsrMatches = $6C

MotorValue = $6C

;; Which of a header's lists a search reads: a LIST_ value.
DsrListOffset = $6D

;; The value stack's top, in VDP RAM.
;;
;; Also: VSPTR (TIEA81, TIGPL)
ValueStack = $6E

;; The last address of VDP RAM.
MemoryTop = $70

DataStack = $72

SubroutineStack = $73

KeyboardNumber = $74

BarCharacter = $75

;; The first byte of a number, for its sign.
FloatSign = $75

KeyCode = $75

;; A number's power of ten, in a word.
DecimalExponent = $76

DecimalExponentLow = $77

ProgramKind = $78

VdpTimer = $79

;; Also: STATUS (TIEA81, TIGPL)
GplStatus = $7C

CharacterBuffer = $7D

ScannedKeyboard = $7E

;; Also: YPT (TIGPL)
ScreenRow = $7E

;; Also: XPT (TIGPL)
ScreenColumn = $7F

;; Where the subroutine stack starts: its first word is the address of the program that the menu starts.
ProgramStart = $80

;; Not 0 while the Equation Calculator runs.
CalculatorRuns = $82

BasicFlags = $88

;; The column after the names in the table's first row, where its = is.
TableNames = $B1

;; The four handsets' keys and joysticks, a word each.
HandsetStates = $C2

SoundTimer = $CE

CharacterSource = $D0

;; The peripheral or the GROM base where a search goes on, 0 to start.
SearchPlace = $D0

CharactersLeft = $D2

;; R13, the port that GROM is read from, and its low byte, which chooses one of 16 sets of GROMs.
GromPort = $FA

GromBase = $FB

;; R14's low byte.
InterpreterFlags = $FD

;; R15, the VDP's port that takes an address.
VdpPort = $FE

;; The sound chip's port.
SoundPort = $0100

;; The title screen.
ShowTitle = $0104

;; Runs the GROMs' power-up routines, one at a time, by a return to what the search finds, or to <NextPowerUp>.
RunPowerUps = $018D

;; After the title screen: goes on with the power-up routines, then waits for a key and shows the menu.
NextPowerUp = $01A0

;; A line that the arrow keys keep and bring back, in the frame's own part of the screen.
KeptLine = $0202

InputLine = $02E2

CrunchBuffer = $0320

;; Goes to a routine in the cartridge's GROM, when its header's second byte is negative, by a return to it.
;;
;; In: CartridgeEntry = the address, whose low byte alone is set by the caller.
RunCartridge = $0337

;; Loads the characters 32 to 95 as the title screen has them, eight bytes each.
;;
;; In: Fac = the address in VDP RAM.
LoadTitleSet = $0351

;; Loads the characters 32 to 95, the small capitals. <SmallCapitals> leaves out the rows that are empty in all of them:
;; the first, and the TI-99/4's last.
;;
;; In: Fac = the address in VDP RAM.
LoadCapitalSet = $0359

ColorTable = $0380

;; Starts the tone for correct input.
PlayAcceptTone = $0381

;; Starts the tone for incorrect input.
PlayBadTone = $0389

;; Calls a device or a subprogram by the name in a PAB, up to a period. A byte after the CALL is the list to search, a
;; LIST_ value. The cards are searched first, then the GROMs, from the highest.
;;
;; In: NamePointer = the address of the name's length, in VDP RAM.
;; Out: NamePointer = the address after the name, for the routine; GplStatus = the condition when there's no such name.
CallDevice = $038F

;; Where <SaveVariables> keeps 26 bytes, from <DigitPointer>.
SavedVariables = $03C0

.scope CallDevice

;; Calls a GROM's routine for the name at <Fac>, of <NameLength> characters.
;;
;; In: DsrListOffset = the list; SearchPlace = 0.
SearchGroms = $03CA

.endscope


;; Variables of the functions: a sign, an exponent, or how many powers are left.
FloatVariable = $03DA

PowersLeft = $03DB

;; Returns from a GROM's device routine or subprogram to the caller of <CallDevice>, in the caller's set of GROMs.
;;
;; It drops its own return address, then takes the set from the stack.
EndDevice = $03EF

CursorPattern = $03F0

;; TI BASIC's warning.
ShowWarning = $03F9

;; TI BASIC's error.
ShowError = $03FC

;; TI BASIC's start for a program.
StartBasic = $03FF

;; Values for the VDP's register 1.
Use16K = $0402

ScreenOn = $0403

;; The VDP's registers from 1: the screen at $0000, the colors at $0380, the patterns at $0800, the sprites at $0300
;; and their patterns at $0000. Nothing sets register 0, which the VDP's own reset has made 0.
DefaultRegisters = $0404

;; The color table's first 32 bytes on the title screen.
TitleColors = $040B

;; The tones: how many bytes to send to the sound chip, the bytes, and how many of the VDP's interrupts they last,
;; 60 a second or a PAL console's 50.
AcceptTone = $042B

BadTone = $0436

CopyrightText = $0441

CompanyName = $0448

ComputerName = $0459

;; The characters 32 to 95 for the title screen.
TitleSet = $0466

;; The characters 32 to 95, from their second row to their seventh.
SmallCapitals = $0666

CalculatorStack = $0680

ForText = $07E6

;; The characters 1 to 9, TI's sign, and 10, the copyright sign.
SignPatterns = $07E9

Patterns = $0800

;; Keeps the scratchpad's 26 bytes from <DigitPointer> in VDP RAM.
;;
;; Out: Fac = the number, with 0 in the two bytes after it.
SaveVariables = $0839

;; Converts <Fac> to text.
;;
;; In: Fac = the number; NameLength = 0 for TI BASIC's form, else a fixed form's most digits.
;;
;; For the fixed form, the byte after <NamePointer>'s first is the digits after the decimal point, or negative for as
;; many as there are. <NamePointer>'s first byte is for a number that doesn't fit: how many digits it has in the form
;; with an exponent, or 0 for a text of Es when it is too large and 0 when it is too small.
;;
;; Out: NameLength = the text's address; NamePointer = its length.
ConvertNumber = $0842

;; Rounds <Fac> to a number of decimal digits, and clears those after them.
;;
;; In: DigitCount = the digits to keep, less one; DecimalExponentLow, PowerOfTen = <GetPower>'s.
RoundNumber = $0A0C

;; Finds the power of ten of a number's first digit.
;;
;; In: Fac = the number, positive.
;; Out: DecimalExponent = the power, in a word; PowerOfTen = 1 when the first of its digits in base 100 is 10 or more,
;; else 0.
GetPower = $0A6C

;; Writes <Fac>'s digits with a decimal point and without an exponent, with zeros after the point for a small number.
;;
;; In: DigitCount = as for <WriteDigits>; DecimalExponentLow = the power of ten; PowerOfTen = <GetPower>'s.
WritePlain = $0A85

;; Writes <Fac>'s digits, two for each byte, with the point where <PointCount> counts down to 0.
;;
;; In: DigitCount = how many, and one more; PointCount = how many before the point, and one more. A 0 before the first
;; digit, when its pair is less than 10, counts in both.
WriteDigits = $0A9E

;; Writes a decimal point, and keeps its place.
WritePoint = $0AC0

;; Writes a character, then the point when its place is there. At the last digit, it returns to its caller's caller.
WriteDigit = $0AC6

;; Writes a decimal point and zeros.
;;
;; In: DigitPointer = how many zeros, and one more.
WriteZeros = $0ADF

;; Takes the zeros off the end of the text, and for an integer the point too.
DropZeros = $0AF2

;; Pushes <Fac> on the value stack.
PushNumber = $0B05

;; Pops <Fac> from the value stack.
PopNumber = $0B10

;; Raises a number to a power.
;;
;; In: Fac = the power; the number on the value stack.
;; Out: Fac = the result; FloatError = 1 for an overflow or 5 for a negative number to a power that isn't an integer.
RaiseToPower = $0B1B

;; The square root of <Fac>, by a rational function and three steps of Newton's method.
;;
;; Out: FloatError = 4 for a negative number.
TakeSquareRoot = $0BF2

;; The exponential of <Fac>, as ten to the power of the argument divided by the logarithm of 10.
;;
;; Out: FloatError = 1 for an overflow.
TakeExponential = $0C4D

;; The natural logarithm of <Fac>.
;;
;; Out: FloatError = 6 for a number that isn't positive.
TakeLogarithm = $0CFD

;; The cosine of <Fac>: the sine of the argument with half of pi added.
TakeCosine = $0D92

;; The sine of <Fac>.
;;
;; Out: FloatError = 7 for an argument too large to have a quadrant.
TakeSine = $0D9A

;; The tangent of <Fac>: its sine divided by its cosine.
;;
;; Out: FloatError = 7 as for <TakeSine>, or 1 when the cosine is 0.
TakeTangent = $0DF8

;; The arctangent of <Fac>.
TakeArctangent = $0E19

;; Numbers in floating point: the exponent of 100 with $40 added, then seven digits in base 100. This is 127.
LargestPower = $0E74

FloatHalf = $0E7C

ZeroDigits = $0E7E

RootOfTen = $0E84

;; The common logarithm of e.
LogOfE = $0E8C

LnOfTen = $0E94

HalfPi = $0E9C

TwoOverPi = $0EA4

QuarterPi = $0EAC

TanOfEighth = $0EB4

TanOfThreeEighths = $0EBC

SqrNumerator = $0EC4

FloatOne = $0EDE

SqrDenominator = $0EDE

ExpNumerator = $0EF0

ExpDenominator = $0F0A

LogNumerator = $0F2C

LogDenominator = $0F56

SinCoefficients = $0F80

AtnCoefficients = $0FC2

CalculatorMemoryTop = $0FEA

;; $FF for an assignment without LET, else 0. Only then does the variable go into the table.
IsAssignment = $0FEB

;; The addresses of the table's variables' symbols, or 0, by their rows.
TableSymbols = $0FEC

;; Changes <Fac>, x, to (x - 1) / (x + 1).
MinusOneOverPlusOne = $1014

;; Takes a half from <Fac>.
SubtractHalf = $102B

;; Changes <Fac>, x, to x P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
EvaluateOdd = $1036

;; Changes <Fac>, x, to P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
EvaluateEven = $103F

;; Changes <Fac>, x, to P(x), for a polynomial P, from its highest power.
;;
;; In: Coefficients = their address, in a word.
EvaluatePolynomial = $1046

;; Exchanges <Fac> with the number on the value stack.
ExchangeNumber = $1079

;; Pops <Arg> from the value stack.
PopArgument = $108F

;; The greatest integer that isn't greater than <Fac>.
;;
;; Out: Fac = the integer; FloatError = 0; FloatSign = the number's first byte.
TakeInteger = $1097

;; Turns around the bits of bytes in VDP RAM, for the mirror image of characters. It runs machine code in the
;; scratchpad.
;;
;; In: Fac = the address in VDP RAM; its next word = how many bytes.
ReverseBits = $10F7

;; The machine code for the scratchpad: its address, then its instructions.
ReverseCode = $1100

;; The Speech Synthesizer's port, for a command.
SpeechPort = $1100

;; The menu's item for the programs in the next set of GROMs. Nothing reads its link, which is the machine code's last
;; instruction.
ReviewItem = $113E

;; The Equation Calculator.
EquationCalculator = $1158

Unused138E = $138E

;; The devices CS1 and CS2: the next item, the routine, and the name with its length.
Cassette1 = $1390

Cassette2 = $1398

;; The subprogram for the cassette's messages. A cartridge's GROM can have its own by this name, as for another
;; language, since the search starts with the highest GROM.
MessageItem = $13A0

;; The routine for CS1 and CS2, which asks for the cassette recorder's keys and does what the PAB says.
;;
;; In: NamePointer = the address after the name, in VDP RAM; <DeviceNameLength>.
CassetteDevice = $13A6

;; Asks for the recorder's RECORD key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
AskForRecord = $1519

;; Asks for the recorder's PLAY key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
AskForPlay = $151F

;; Scrolls the screen up two rows, and shows a * and the message whose number follows the CALL on its last row, by the
;; subprogram <MessageItem>. One about the recorder's keys ends with the unit's name, and most then ask for ENTER on a
;; further row.
ShowMessage = $1529

;; Scrolls the screen up a row, and shows the message whose number follows the CALL.
ShowNextMessage = $157E

;; Asks for the tape to be rewound, with the motor on until ENTER.
;;
;; Out: TapeLength = the PAB's number of bytes, for LOAD and SAVE.
AskForRewind = $1583

;; Scrolls the screen up a row.
ScrollScreen = $1596

;; Waits for ENTER. E, C and R leave for the end, the check of the tape and the operation's start.
WaitForEnter = $15A8

;; Turns the unit's motor on, and waits 31 of the VDP's interrupts, half a second (0.6 on a PAL console).
MotorOn = $15C9

;; Turns the unit's motor off, and waits as <MotorOn> does.
MotorOff = $15DE

;; Waits eleven seconds (thirteen on a PAL console), for the start of the tape to pass.
PassLeader = $15E2

;; The subprogram that shows one of the cassette's messages.
;;
;; In: MessageNumber = the message, a word, 0 to 30; MessagePlace = its address on the screen; CharacterOffset = what is
;; added to each character.
;; Out: KeyCode = 0 for a message with nothing after it, <THEN_ENTER> or <THEN_NOTHING>.
ShowTapeMessage = $15F3

;; The cassette's messages, each with its length and what follows it. A message's number is its address' place here.
TapeMessages = $1620

ReadingText = $1640

DataErrorText = $1649

PressStopText = $1661

RecordingText = $1676

CheckingText = $1681

RewindText = $168B

PressRecordText = $16A1

PressPlayText = $16B8

CheckTapeText = $16CD

PressEnterText = $16E3

PressRToReadText = $16F5

PressEText = $1706

DataOkText = $1717

NoDataText = $1720

PressCText = $1737

PressRToRecordText = $1749

;; The console ROM's scan reads these tables. A key's place in its half of the keyboard, with $40 for
;; the right half, by the keyboard's rows and columns.
KeyPlaces = $175C

Unused1784 = $1784

;; The keys' codes by their places, for the keyboard's left half and its right half. Place 0 is no key, and
;; no key has the places after 20.
LeftKeys = $1785

ShiftedLeftKeys = $17A5

RightKeys = $17C5

ShiftedRightKeys = $17E5

BasicStart = $2010

BasicPatterns = $201C

CantDoThatText = $20BD

BasicCrunchLine = $214D

BasicCursor = $217D

BasicScan = $2840

BasicPabSpace = $285C

BasicWarning = $2864

BasicError = $2866

BasicEditLine = $2870

BasicToken = $37AC

BasicScroll = $4D00

BasicStringSpace = $4D12

BasicFramePatterns = $57D7

CpuMemory = $7D00

;; The cartridge's ROM, at $6000, and address 0.
CartridgeRom = $DD00

