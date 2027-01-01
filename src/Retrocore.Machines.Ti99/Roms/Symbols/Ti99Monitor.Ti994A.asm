; rom: $0000-$17FF sha256=55a65ebbb33f7f3b41d14c97c807f8706a2bb21470d28cc9c6e00ee2531872b5
; data: $0000-$000F
; data: $0045-$0049
; data: $004C-$0051
; data: $0116-$0124
; data: $0138-$0167
; data: $024A-$0262
; data: $027D-$0290
; data: $044F-$099F
; data: $0FDB-$117A
; data: $1267-$1325
; data: $137A-$137A
; data: $13B2-$13B2
; data: $13C0-$13C0
; data: $13FD-$13FD
; data: $140B-$140B
; data: $1414-$1414
; data: $142C-$142C
; data: $144A-$144A
; data: $1460-$1460
; data: $1469-$1469
; data: $1475-$1475
; data: $147B-$147B
; data: $147F-$147F
; data: $1483-$1483
; data: $148F-$148F
; data: $149C-$149C
; data: $14A2-$14A2
; data: $14B1-$14BF
; data: $14E1-$14E7
; data: $1509-$1509
; data: $151E-$1526
; data: $15A0-$17FF
; equate: AddedConstant
; equate: Arg
; equate: AsksForCheck
; equate: BarCharacter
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
; equate: GplStatus
; equate: GromBase
; equate: GromPort
; equate: HeaderByte
; equate: InterpreterFlags
; equate: InterruptFlags
; equate: KeepsPoint
; equate: KeyCode
; equate: KeyboardNumber
; equate: KeysFound
; equate: LeaderSeconds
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
; equate: NameCount
; equate: NameLength
; equate: NamePointer
; equate: NameScan
; equate: NewtonSteps
; equate: Patterns
; equate: PointCount
; equate: PointPointer
; equate: PowerFirstByte
; equate: PowerOfTen
; equate: PowersLeft
; equate: ProgramKind
; equate: ProgramStart
; equate: RomItem
; equate: SavedNumber
; equate: SavedStack
; equate: SavedVariables
; equate: ScannedKeyboard
; equate: Scratchpad
; equate: ScreenColumn
; equate: ScreenRow
; equate: SearchPlace
; equate: SineQuadrant
; equate: SoundPort
; equate: SoundTimer
; equate: SpeechPort
; equate: StackAtStart
; equate: SubroutineStack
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
; equate: ValueStack
; equate: VdpPort
; equate: VdpTimer
;; The names of the TI-99/4A's first GROM, the monitor's, $0000-$17FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu GPL

;; 1 assembles the 99/4QI's GROM 0, 0 (the default) the 99/4A's.
QI = 0

;; 1 assembles the TI-99/4's GROM 0, 0 (the default) the TI-99/4A's.
TI99_4 = 0

GET_STATUS = 3

THEN_NOTHING = 254

THEN_ENTER = 255

;; The header that every GROM can start with: $AA, a version, and the lists of what it has.
GromHeader = $00

Scratchpad = $00

;; What <PowerUp> gives I/O for the CRU: the address of a bit, in a word, then how many bits and where their values are.
CruBase = $02

FirstMenuItem = $02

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

SavedNumber = $1A

.scope MonitorEntries continued

;; Also: INT (TIEA81)
GreatestInteger = $22

;; Also: SQR (TIEA81)
SquareRoot = $26

.endscope


;; The first two bytes of the cartridge's GROM.
CartridgeHeader = $28

.scope MonitorEntries continued

;; Also: EXP (TIEA81)
Exponential = $28

;; Also: LOG (TIEA81)
Logarithm = $2A

;; Also: COS (TIEA81)
Cosine = $2C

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


CartridgeEntry = $42

Unused0045 = $45

;; The floating-point accumulator, and arguments of many routines.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $4A

;; <LoadLowerCase>.
LowerCaseEntry = $4A

TapeOperation = $4A

TapeFlags = $4B

;; The addresses of the three character sets.
CharacterSets = $4C

TapeBuffer = $4C

TapeRecordLength = $4E

TapeBytes = $50

CharacterOffset = $52

MenuPlace = $52

NameScan = $52

;; The console's reset: turns off the sound, sets the CRU, the VDP and memory, and shows the title screen until a key.
PowerUp = $52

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

InterruptFlags = $C2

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
ShowTitle = $0103

;; Runs the GROMs' power-up routines, one at a time, by a return to what the search finds, or to <NextPowerUp>.
RunPowerUps = $018F

;; After the title screen: goes on with the power-up routines, then waits for a key and shows the menu.
NextPowerUp = $01A2

;; Goes to a routine in the cartridge's GROM, when its header's second byte is negative, by a return to it.
;;
;; In: CartridgeEntry = the address, whose low byte alone is set by the caller.
RunCartridge = $037C

ColorTable = $0380

;; Loads the characters 32 to 95 as the title screen has them, eight bytes each.
;;
;; In: Fac = the address in VDP RAM.
LoadTitleSet = $0396

;; Loads the characters 32 to 95, the small capitals. <SmallCapitals> leaves out the rows that are empty in all of them:
;; the first, and the TI-99/4's last.
;;
;; In: Fac = the address in VDP RAM.
LoadCapitalSet = $039E

;; Where <SaveVariables> keeps 26 bytes, from <DigitPointer>.
SavedVariables = $03C0

;; Loads the characters 96 to 126, the lower case, as <LoadCapitalSet> does.
;;
;; In: Fac = the address in VDP RAM.
LoadLowerCase = $03C2

;; Starts the tone for correct input.
PlayAcceptTone = $03CE

;; Starts the tone for incorrect input.
PlayBadTone = $03D6

;; Variables of the functions: a sign, an exponent, or how many powers are left.
FloatVariable = $03DA

PowersLeft = $03DB

;; Calls a device or a subprogram by the name in a PAB, up to a period. A byte after the CALL is the list to search, a
;; LIST_ value. The cards are searched first, then the GROMs, from the highest.
;;
;; In: NamePointer = the address of the name's length, in VDP RAM.
;; Out: NamePointer = the address after the name, for the routine; GplStatus = the condition when there's no such name.
CallDevice = $03DC

.scope CallDevice

;; Calls a GROM's routine for the name at <Fac>, of <NameLength> characters.
;;
;; In: DsrListOffset = the list; SearchPlace = 0.
SearchGroms = $0417

.endscope


;; Returns from a GROM's device routine or subprogram to the caller of <CallDevice>, in the caller's set of GROMs.
;;
;; It drops its own return address, then takes the set from the stack.
EndDevice = $043C

;; TI BASIC's warning.
ShowWarning = $0446

;; TI BASIC's error.
ShowError = $0449

;; TI BASIC's start for a program.
StartBasic = $044C

;; Values for the VDP's register 1.
Use16K = $044F

ScreenOn = $0450

;; The VDP's registers: the screen at $0000, the colors at $0380, the patterns at $0800, the sprites at $0300 and
;; their patterns at $0000.
DefaultRegisters = $0451

;; The color table's first 32 bytes on the title screen.
TitleColors = $0459

;; The tones: how many bytes to send to the sound chip, the bytes, and how many of the VDP's interrupts they last,
;; 60 a second or a PAL console's 50.
AcceptTone = $0479

BadTone = $0484

CopyrightText = $048F

CompanyName = $0496

ComputerName = $04A7

;; The characters 32 to 95 for the title screen.
TitleSet = $04B4

;; The characters 32 to 95, from their second row.
SmallCapitals = $06B4

Patterns = $0800

;; The characters 96 to 126, from their second row: the letters are smaller capitals.
LowerCase = $0874

ForText = $094D

;; The characters 1 to 9, TI's sign, and 10, the copyright sign.
SignPatterns = $0950

;; Keeps the scratchpad's 26 bytes from <DigitPointer> in VDP RAM.
;;
;; Out: Fac = the number, with 0 in the two bytes after it.
SaveVariables = $09A0

;; Converts <Fac> to text.
;;
;; In: Fac = the number; NameLength = 0 for TI BASIC's form, else a fixed form's most digits.
;;
;; For the fixed form, the byte after <NamePointer>'s first is the digits after the decimal point, or negative for as
;; many as there are. <NamePointer>'s first byte is for a number that doesn't fit: how many digits it has in the form
;; with an exponent, or 0 for a text of Es when it is too large and 0 when it is too small.
;;
;; Out: NameLength = the text's address; NamePointer = its length.
ConvertNumber = $09A9

;; Rounds <Fac> to a number of decimal digits, and clears those after them.
;;
;; In: DigitCount = the digits to keep, less one; DecimalExponentLow, PowerOfTen = <GetPower>'s.
RoundNumber = $0B73

;; Finds the power of ten of a number's first digit.
;;
;; In: Fac = the number, positive.
;; Out: DecimalExponent = the power, in a word; PowerOfTen = 1 when the first of its digits in base 100 is 10 or more,
;; else 0.
GetPower = $0BD3

;; Writes <Fac>'s digits with a decimal point and without an exponent, with zeros after the point for a small number.
;;
;; In: DigitCount = as for <WriteDigits>; DecimalExponentLow = the power of ten; PowerOfTen = <GetPower>'s.
WritePlain = $0BEC

;; Writes <Fac>'s digits, two for each byte, with the point where <PointCount> counts down to 0.
;;
;; In: DigitCount = how many, and one more; PointCount = how many before the point, and one more. A 0 before the first
;; digit, when its pair is less than 10, counts in both.
WriteDigits = $0C05

;; Writes a decimal point, and keeps its place.
WritePoint = $0C27

;; Writes a character, then the point when its place is there. At the last digit, it returns to its caller's caller.
WriteDigit = $0C2D

;; Writes a decimal point and zeros.
;;
;; In: DigitPointer = how many zeros, and one more.
WriteZeros = $0C46

;; Takes the zeros off the end of the text, and for an integer the point too.
DropZeros = $0C59

;; Pushes <Fac> on the value stack.
PushNumber = $0C6C

;; Pops <Fac> from the value stack.
PopNumber = $0C77

;; Raises a number to a power.
;;
;; In: Fac = the power; the number on the value stack.
;; Out: Fac = the result; FloatError = 1 for an overflow or 5 for a negative number to a power that isn't an integer.
RaiseToPower = $0C82

;; The square root of <Fac>, by a rational function and three steps of Newton's method.
;;
;; Out: FloatError = 4 for a negative number.
TakeSquareRoot = $0D59

;; The exponential of <Fac>, as ten to the power of the argument divided by the logarithm of 10.
;;
;; Out: FloatError = 1 for an overflow.
TakeExponential = $0DB4

;; The natural logarithm of <Fac>.
;;
;; Out: FloatError = 6 for a number that isn't positive.
TakeLogarithm = $0E64

;; The cosine of <Fac>: the sine of the argument with half of pi added.
TakeCosine = $0EF9

;; The sine of <Fac>.
;;
;; Out: FloatError = 7 for an argument too large to have a quadrant.
TakeSine = $0F01

;; The tangent of <Fac>: its sine divided by its cosine.
;;
;; Out: FloatError = 7 as for <TakeSine>, or 1 when the cosine is 0.
TakeTangent = $0F5F

;; The arctangent of <Fac>.
TakeArctangent = $0F80

;; Numbers in floating point: the exponent of 100 with $40 added, then seven digits in base 100. This is 127.
LargestPower = $0FDB

FloatHalf = $0FE3

ZeroDigits = $0FE5

RootOfTen = $0FEB

;; The common logarithm of e.
LogOfE = $0FF3

LnOfTen = $0FFB

HalfPi = $1003

TwoOverPi = $100B

QuarterPi = $1013

TanOfEighth = $101B

TanOfThreeEighths = $1023

SqrNumerator = $102B

FloatOne = $1045

SqrDenominator = $1045

ExpNumerator = $1057

ExpDenominator = $1071

LogNumerator = $1093

LogDenominator = $10BD

SinCoefficients = $10E7

;; The Speech Synthesizer's port, for a command.
SpeechPort = $1100

AtnCoefficients = $1129

;; Changes <Fac>, x, to (x - 1) / (x + 1).
MinusOneOverPlusOne = $117B

;; Takes a half from <Fac>.
SubtractHalf = $1192

;; Changes <Fac>, x, to x P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
EvaluateOdd = $119D

;; Changes <Fac>, x, to P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
EvaluateEven = $11A6

;; Changes <Fac>, x, to P(x), for a polynomial P, from its highest power.
;;
;; In: Coefficients = their address, in a word.
EvaluatePolynomial = $11AD

;; Exchanges <Fac> with the number on the value stack.
ExchangeNumber = $11E0

;; Pops <Arg> from the value stack.
PopArgument = $11F6

;; The greatest integer that isn't greater than <Fac>.
;;
;; Out: Fac = the integer; FloatError = 0; FloatSign = the number's first byte.
TakeInteger = $11FE

;; Turns around the bits of bytes in VDP RAM, for the mirror image of characters. It runs machine code in the
;; scratchpad.
;;
;; In: Fac = the address in VDP RAM; its next word = how many bytes.
ReverseBits = $125E

;; The machine code for the scratchpad: its address, then its instructions.
ReverseCode = $1267

;; The menu's item for the programs in the next set of GROMs. Nothing reads its link, which is the machine code's last
;; instruction.
ReviewItem = $12A5

Unused12BF = $12BF

;; The devices CS1 and CS2: the next item, the routine, and the name with its length.
Cassette1 = $1310

Cassette2 = $1318

;; The subprogram for the cassette's messages. A cartridge's GROM can have its own by this name, as for another
;; language, since the search starts with the highest GROM.
MessageItem = $1320

;; The routine for CS1 and CS2, which asks for the cassette recorder's keys and does what the PAB says.
;;
;; In: NamePointer = the address after the name, in VDP RAM; <DeviceNameLength>.
CassetteDevice = $1326

;; Asks for the recorder's RECORD key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
AskForRecord = $1499

;; Asks for the recorder's PLAY key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
AskForPlay = $149F

;; Scrolls the screen up two rows, and shows a * and the message whose number follows the CALL on its last row, by the
;; subprogram <MessageItem>. One about the recorder's keys ends with the unit's name, and most then ask for ENTER on a
;; further row.
ShowMessage = $14A9

;; Scrolls the screen up a row, and shows the message whose number follows the CALL.
ShowNextMessage = $14FE

;; Asks for the tape to be rewound, with the motor on until ENTER.
;;
;; Out: TapeLength = the PAB's number of bytes, for LOAD and SAVE.
AskForRewind = $1503

;; Scrolls the screen up a row.
ScrollScreen = $1516

;; Waits for ENTER. E, C and R leave for the end, the check of the tape and the operation's start.
WaitForEnter = $1528

;; Turns the unit's motor on, and waits 31 of the VDP's interrupts, half a second (0.6 on a PAL console).
MotorOn = $1549

;; Turns the unit's motor off, and waits as <MotorOn> does.
MotorOff = $155E

;; Waits eleven seconds (thirteen on a PAL console), for the start of the tape to pass.
PassLeader = $1562

;; The subprogram that shows one of the cassette's messages.
;;
;; In: MessageNumber = the message, a word, 0 to 30; MessagePlace = its address on the screen; CharacterOffset = what is
;; added to each character.
;; Out: KeyCode = 0 for a message with nothing after it, <THEN_ENTER> or <THEN_NOTHING>.
ShowTapeMessage = $1573

;; The cassette's messages, each with its length and what follows it. A message's number is its address' place here.
TapeMessages = $15A0

ReadingText = $15C0

DataErrorText = $15C9

PressStopText = $15E1

RecordingText = $15F6

CheckingText = $1601

RewindText = $160B

PressRecordText = $1621

PressPlayText = $1638

CheckTapeText = $164D

PressEnterText = $1663

PressRToReadText = $1675

PressEText = $1686

DataOkText = $1697

NoDataText = $16A0

PressCText = $16B7

PressRToRecordText = $16C9

Unused16DC = $16DC

;; The console ROM's scan reads these tables. The joysticks' directions.
JoystickCodes = $16E0

;; The keys' codes, by the keyboard's columns, from the one of =, SPACE and ENTER.
PlainKeys = $1700

;; With SHIFT.
ShiftedKeys = $1730

;; With FCTN.
FunctionKeys = $1760

;; With CTRL.
ControlKeys = $1790

;; For the two halves of a split keyboard.
HalfKeys = $17C0

Unused17F8 = $17F8

BasicStart = $2010

BasicPabSpace = $2844

BasicWarning = $284C

BasicError = $284E

BasicToken = $37B4

BasicStringSpace = $4D12

CpuMemory = $7D00

;; The cartridge's ROM, at $6000, and address 0.
CartridgeRom = $DD00

