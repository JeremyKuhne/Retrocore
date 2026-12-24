; retrocore: style=strict
;
; TI-99/4A and TI-99/4 console GROM 0: the title screen, the menu, the functions of floating point, and the cassette's
; routines
;
;; The first of the console's three GROMs, G$0000-$17FF, in GPL. The console ROM's interpreter starts it at <PowerUp>
;; with a reset, and it has what every program can use: the table of entries at <MonitorEntries>, the character sets,
;; the tones, the numbers' conversion to text, the functions of floating point and the devices CS1 and CS2. TI BASIC is
;; in the other two.
;;
;; GPL addresses the CPU's memory from $8300, the scratchpad's start, and VDP RAM as `RAM(...)`. Most of the names of
;; the scratchpad's bytes are those of [the console ROM](Ti99Console.asm), whose <OpFormat> and others run this code.
;;
;; A comparison sets the condition, on which `BS` and `BR` branch; both clear it, so that a second `BR` always goes.
;; Additions, subtractions, `AND`, `OR` and `XOR` set it for a result of 0; `ABS`, `NEG`, `MUL` and the shifts leave it.
;; `RTN` clears it, and `RTNC` returns with it.
;;
;; The functions of floating point take their argument and leave their result in <Fac>, with <FloatError> for an error,
;; and push numbers of eight bytes on the value stack in VDP RAM. They are computed with polynomials, some with
;; the quotient of two, whose coefficients follow <TakeArctangent>, from the highest power, with $8000 at the end.
;;
;; The names are TI's where its documents give one (the GPL Programmer's Guide, and the Editor/Assembler manual,
;; section 16.2.2), as `Also:` lines, and otherwise our own, from what the code does.
;;
;; <TI99_4> 1 gives the GROM of the TI-99/4 of 1979. It has no lower case and no list of the character sets, its menu
;; takes programs only from GROM, and it has the Equation Calculator. <QI> 1 gives the 99/4QI's.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to each console's GROM.

.cpu GPL

.ifndef TI99_4
;; 1 assembles the TI-99/4's GROM 0, 0 (the default) the TI-99/4A's.
TI99_4 = 0
.endif
.assert (TI99_4 = 0) | (TI99_4 = 1), "TI99_4 is 0 or 1."

.ifndef QI
;; 1 assembles the 99/4QI's GROM 0, 0 (the default) the 99/4A's.
QI = 0
.endif
.assert (QI = 0) | (QI = 1), "QI is 0 or 1."
.assert (QI = 0) | (TI99_4 = 0), "The 99/4QI is a TI-99/4A."

.org $0000

; FMT's instructions, which the interpreter reads after the opcode until fend. A count is 1 to 32, for hstr 1 to 27.
;; Characters to the right.
.macro htex text
    .byte .strlen(text) - 1, text
.endmacro

;; Three characters to the right, by their codes.
.macro htex3 first, second, third
    .byte 3 - 1, first, second, third
.endmacro

;; A character repeated to the right.
.macro hcha count, character
    .byte $40 + (count) - 1, character
.endmacro

;; Moves to the right, and at the end of a row to the next.
.macro hmov count
    .byte $80 + (count) - 1
.endmacro

;; Moves down.
.macro vmov count
    .byte $A0 + (count) - 1
.endmacro

;; Starts a loop.
.macro rptb count
    .byte $C0 + (count) - 1
.endmacro

;; Characters from the scratchpad, to the right.
.macro hstr count, address
    .byte $E0 + (count) - 1, address
.endmacro

;; Ends a loop, which goes back to its first instruction, or without one the FMT.
.macro fend start
    .byte $FB
    .ifnblank start
        .dbyt start
    .endif
.endmacro

;; Sets what is added to each character, from the scratchpad.
.macro bias address
    .byte $FD, address
.endmacro

.macro row number
    .byte $FE, number
.endmacro

.macro col number
    .byte $FF, number
.endmacro

; The scratchpad, from $8300.
Scratchpad = $00

;; What <PowerUp> gives I/O for the CRU: the address of a bit, in a word, then how many bits and where their values are.
CruBase = $02

;; Numbers for <ConvertNumber>, and other variables of the functions, whose first values <SaveVariables> keeps.
DigitPointer = $10
DigitCount = $12
PowerOfTen = $14
PointCount = $15
TextPointer = $16
PointPointer = $17
KeepsPoint = $18

; The functions' own: the place in a polynomial's coefficients, the square root's steps that are left, the
; address of the constant that the arctangent adds, or 0, and the first byte of a power.
Coefficients = $12
NewtonSteps = $12
AddedConstant = $16
PowerFirstByte = $56

; <TakeInteger>'s: minus how many digits are left, the digits after the point together, and the place of the
; next.
DigitsLeft = $55
FractionDigits = $56
FractionPlace = $57

;; The number's first byte before it is rounded.
FirstExponent = $18
SineQuadrant = $16
SavedNumber = $1A

;; The first two bytes of the cartridge's GROM.
CartridgeHeader = $28
CartridgeEntry = $42

;; The floating-point accumulator, and arguments of many routines.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $4A

;; An error's number, 1 for an overflow to 7 for a trigonometric function's argument.
FloatError = Fac + 10

;; The length of a device's name, in a word.
DeviceNameLength = Fac + 10

;; The word's low byte. For <ConvertNumber>, the form of the text, and then its address.
NameLength = Fac + 11

;; The address in VDP RAM of the length of a device's name in a peripheral access block (PAB), and for the device's
;; routine, the address after the name.
NamePointer = Fac + 12

;; The other floating-point number.
;;
;; Also: ARG (TIEA81, TIGPL)
Arg = $5C

; The menu's variables.
MenuPlace = $52
MenuDigit = $58
MenuKind = $5C
MenuName = $6A

;; The tone that <MonitorEntries::Accept> and <MonitorEntries::Reject> play.
ToneAddress = $58

; The title screen's: the characters of a color bar, and the keyboard scanned.
BarCharacter = $75
ScannedKeyboard = $7E

; The menu's search: the place of the byte compared in two sets of GROMs, a program's item in ROM, and a header's
; first byte.
ComparedByte = $58
RomItem = $58
HeaderByte = $59

;; For the TI-99/4's menu, how many keyboards have a key down.
KeysFound = $59

; The menu's: the stack's first item, for which the search starts again, and on the TI-99/4A the chosen program's kind,
; 0 for GROM.
.if TI99_4
FirstMenuItem = $00
.else
FirstMenuItem = $02
.endif
ProgramKind = $78

; The character sets' loaders' place in GROM, and how many characters are left.
CharacterSource = $D0
CharactersLeft = $D2

; <CallDevice>'s place in a name, and its count of characters.
NameScan = $52
NameCount = $58

; The cassette's variables. Its PAB's first ten bytes are at Fac.
MessageAddress = $58
TapeOperation = Fac
TapeFlags = Fac + 1
TapeBuffer = Fac + 2
TapeRecordLength = Fac + 4
TapeBytes = Fac + 6
CharacterOffset = Fac + 8
AsksForCheck = Fac + 9
SavedStack = $58
StackAtStart = $5A
TapeLength = $5C
TapeAddress = $5E
MessageNumber = $62
MessagePlace = $64

;; I/O's operation for a record.
TapeTransfer = $62
LeaderSeconds = $62
MotorBit = $66
MotorCru = $68
MotorValue = $6C

;; How many items the searches have found.
DsrMatches = $6C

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
KeyCode = $75

;; The first byte of a number, for its sign.
FloatSign = KeyCode

;; A number's power of ten, in a word.
DecimalExponent = $76
DecimalExponentLow = $77
VdpTimer = $79

;; Also: STATUS (TIEA81, TIGPL)
GplStatus = $7C
CharacterBuffer = $7D

;; Also: YPT (TIGPL)
ScreenRow = $7E

;; Also: XPT (TIGPL)
ScreenColumn = $7F

;; Where the subroutine stack starts: its first word is the address of the program that the menu starts.
ProgramStart = $80
.if TI99_4
;; The four handsets' keys and joysticks, a word each.
HandsetStates = $C2
.else
InterruptFlags = $C2
.endif
SoundTimer = $CE

;; The peripheral or the GROM base where a search goes on, 0 to start.
SearchPlace = $D0

; The interpreter's registers.
;; R13, the port that GROM is read from, and its low byte, which chooses one of 16 sets of GROMs.
GromPort = $FA
GromBase = $FB

;; R14's low byte.
InterpreterFlags = $FD

;; R15, the VDP's port that takes an address.
VdpPort = $FE

;; The sound chip's port.
SoundPort = $100

;; The Speech Synthesizer's port, for a command.
SpeechPort = $1100

;; The cartridge's ROM, at $6000, and address 0.
CartridgeRom = $DD00
CpuMemory = $7D00

; VDP RAM.
SCREEN_COLUMNS = 32
ColorTable = $0380

;; Where <SaveVariables> keeps 26 bytes, from <DigitPointer>.
SavedVariables = $03C0

;; Variables of the functions: a sign, an exponent, or how many powers are left.
FloatVariable = $03DA
PowersLeft = $03DB
Patterns = $0800

; A PAB's bytes, from the address after its name's length.
PAB_OPERATION = -10
PAB_FLAGS = -9
PAB_RECORD_LENGTH = -6
PAB_COUNT = -5
PAB_RECORD = -4

; I/O's operations.
SOUND_FROM_GROM = 0
WRITE_CRU = 3
WRITE_TAPE = 4
READ_TAPE = 5
VERIFY_TAPE = 6

; XML's routines in the console ROM.
ROUND_TO_DIGIT = $02
GET_STATUS = $03
CHECK_RANGE = $04
SET_OVERFLOW = $05
FLOAT_ADD = $06
FLOAT_SUBTRACT = $07
FLOAT_MULTIPLY = $08
FLOAT_DIVIDE = $09
FLOAT_COMPARE = $0A
STACK_ADD = $0B
STACK_SUBTRACT = $0C
STACK_MULTIPLY = $0D
STACK_DIVIDE = $0E
STACK_COMPARE = $0F
TO_INTEGER = $12
SEARCH_CARDS = $19
SEARCH_GROMS = $1A

;; Runs machine code whose address is at the scratchpad's start.
RUN_CODE = $F0

; The lists in a header.
LIST_POWER_UP = 4
LIST_PROGRAMS = 6
LIST_DEVICES = 8
LIST_SUBPROGRAMS = 10

;; The subprogram that shows the cassette's messages, by its name of one byte.
TAPE_MESSAGE = 3

; The cassette's messages, by their addresses' places in <TapeMessages>.
READING = 0
DATA_ERROR = 2
PRESS_STOP = 4
RECORDING = 6
CHECKING = 8
REWIND = 10
PRESS_RECORD = 12
PRESS_PLAY = 14
CHECK_TAPE = 16
PRESS_ENTER = 18
PRESS_R_TO_READ = 20
PRESS_E = 22
DATA_OK = 24
NO_DATA = 26
PRESS_C = 28
PRESS_R_TO_RECORD = 30

; What follows a message: the unit's name, and then the request for ENTER or not.
THEN_ENTER = $FF
THEN_NOTHING = $FE

; The entries of TI BASIC's GROMs which this one uses.
BasicStart = $2010
.if TI99_4
BasicWarning = $2864
BasicError = $2866
BasicPabSpace = $285C
BasicToken = $37AC
.else
BasicWarning = $284C
BasicError = $284E
BasicPabSpace = $2844
BasicToken = $37B4
.endif
BasicStringSpace = $4D12

;; The header that every GROM can start with: $AA, a version, and the lists of what it has.
GromHeader:
.if TI99_4
    .byte $AA, 1, 0, 0
.else
    .byte $AA, 2, 0, 0
.endif
    .dbyt 0, 0                              ; power-up routines and programs, none
    .dbyt Cassette1, MessageItem            ; devices and subprograms
    .dbyt 0, 0

;; The routines' entries, which stay in place while the routines move.
;;
;; Calls a device or a subprogram by the name in a PAB, from a card or a GROM: <CallDevice>.
;;
;; Also: DSR (TIGPL)
.proc MonitorEntries
    BR CallDevice

    ;; Ends a device's or a subprogram's routine: <EndDevice>.
    Return:
    BR EndDevice

    ;; <ConvertNumber>.
    ;;
    ;; Also: STR (TIEA81)
    ToText:
    BR ConvertNumber

    ;; <LoadTitleSet>.
    LoadTitleCharacters:
    BR LoadTitleSet

    ;; <LoadCapitalSet>.
    LoadCapitals:
    BR LoadCapitalSet

    Warning:
    BR ShowWarning

    Error:
    BR ShowError

    RunBasic:
    BR StartBasic

    ;; <PowerUp>. The interpreter starts here.
    Start:
    BR PowerUp

    ;; Also: INT (TIEA81)
    GreatestInteger:
    BR TakeInteger

    Involution:
    BR RaiseToPower

    ;; Also: SQR (TIEA81)
    SquareRoot:
    BR TakeSquareRoot

    ;; Also: EXP (TIEA81)
    Exponential:
    BR TakeExponential

    ;; Also: LOG (TIEA81)
    Logarithm:
    BR TakeLogarithm

    ;; Also: COS (TIEA81)
    Cosine:
    BR TakeCosine

    ;; Also: SIN (TIEA81)
    Sine:
    BR TakeSine

    ;; Also: TAN (TIEA81)
    Tangent:
    BR TakeTangent

    ;; Also: ATN (TIEA81)
    Arctangent:
    BR TakeArctangent

    ;; <PlayAcceptTone>.
    Accept:
    BR PlayAcceptTone

    ;; <PlayBadTone>.
    Reject:
    BR PlayBadTone

    GetStringSpace:
    B BasicStringSpace

    ;; <ReverseBits>.
    Reverse:
    BR ReverseBits

    ;; <CallDevice::SearchGroms>: as the first entry, for a name at <Fac>, and only in GROM.
    CallGromDevice:
    BR CallDevice::SearchGroms

    GetPabSpace:
    B BasicPabSpace

    GetToken:
    B BasicToken
.endproc

Unused0045:
    .byte $60, $0D, $00, $11, $00

.if TI99_4 = 0
;; <LoadLowerCase>.
.proc LowerCaseEntry
    BR LoadLowerCase
.endproc

;; The addresses of the three character sets.
CharacterSets:
    .dbyt TitleSet
    .dbyt SmallCapitals
    .dbyt LowerCase
.endif

;; The console's reset: turns off the sound, sets the CRU, the VDP and memory, and shows the title screen until a key.
.proc PowerUp
.if TI99_4
    ; The interpreter's registers: R15, the VDP's port for addresses, and R14, its flags
    DST $8C02,@VdpPort
    DST $0100,@InterpreterFlags-1
.endif
    DCLR @SoundTimer

    ; The Speech Synthesizer is reset
    ST $70,@SpeechPort

    ; No sound: each generator's volume off
    ST $9F,@SoundPort
    ST $BF,@SoundPort
    ST $DF,@SoundPort
    ST $FF,@SoundPort

    ; The stacks are empty, and the scratchpad 0
    DST $FF7E,@DataStack
.if TI99_4
    MOVE 7,ROM(DefaultRegisters),VDP(1)
.else
    MOVE 8,ROM(DefaultRegisters),VDP(0)
.endif
    CLR @Scratchpad
    MOVE 113,@Scratchpad,@Scratchpad+1
    MOVE 62,@Scratchpad,@ProgramStart+2
    MOVE 11,@Scratchpad,@KeyboardNumber
.if QI
    MOVE 22,@Scratchpad,@InterruptFlags
.elseif TI99_4
    MOVE 8,@Scratchpad,@HandsetStates
.else
    MOVE 8,@Scratchpad,@InterruptFlags
.endif

.if TI99_4
    ; The TMS 9901's output 16, the answer to the remote handsets, is 0
    DST $1001,@CruBase+1
    IO @CruBase,WRITE_CRU
.else
    ; The TMS 9901's outputs and masks 3 to 10 are 0, as is the reserved output 16
    DST $308,@CruBase+1
    IO @CruBase,WRITE_CRU
    DST $1001,@CruBase+1
    IO @CruBase,WRITE_CRU
.endif

    ; The cassette's sound off, by output 24
    ST 24,@CruBase+1
    IO @CruBase,WRITE_CRU

.if TI99_4
    ; Interrupts 12, the remote handsets', 2, the VDP's, and 1, the peripherals'
    INV @Scratchpad
    ST 12,@CruBase+1
    IO @CruBase,WRITE_CRU
.else
    ; Interrupts 2, the VDP's, and 1, the peripherals'
    INV @Scratchpad
.endif
    ST 2,@CruBase+1
    IO @CruBase,WRITE_CRU
    ST 1,@CruBase+1
    IO @CruBase,WRITE_CRU

    ; Both cassette motors on, by outputs 22 and 23
    DST $1602,@CruBase+1
    IO @CruBase,WRITE_CRU
    CALL PlayAcceptTone

    ; The size of VDP RAM: a byte past its end is the one at its start
    CLR RAM(0)
    ST $10,@MemoryTop

    TrySize:
    ST $A0,RAM(@MemoryTop)
    CZ RAM(0)
    BR SizeFound

    ; Not there: the VDP takes 16K chips, and tries twice the size
    MOVE 1,ROM(Use16K),VDP(1)
    CLR RAM(@MemoryTop)
    ADD @MemoryTop,@MemoryTop
    CEQ $40,@MemoryTop
    BR TrySize
    ST 8,@InterpreterFlags                  ; 16K, for the interpreter

    SizeFound:
    DDEC @MemoryTop

    ; The screen off, by a byte 0 in an instruction
    MOVE 1,ROM(NextPowerUp::DrawMenu+1),VDP(1)

    ; The first 4K of VDP RAM 0
    CLR RAM(0)
    MOVE $0FFF,RAM(0),RAM(1)
    MOVE 32,ROM(TitleColors),RAM(ColorTable)
    MOVE 512,ROM(TitleSet),RAM(Patterns+32*8)
    MOVE 80,ROM(SignPatterns),RAM(Patterns+1*8)
.endproc

;; The title screen.
.proc ShowTitle
    ALL ' '

.if TI99_4
    NextKeyboard:
    ; Forgets each keyboard's last key
    SCAN
    INC @KeyboardNumber
    CEQ 6,@KeyboardNumber
    BR NextKeyboard
.else
    ; Forgets each keyboard's last key
    ST 5,@ScannedKeyboard

    NextKeyboard:
    ST @ScannedKeyboard,@KeyboardNumber
    SCAN
    DEC @ScannedKeyboard
    BR NextKeyboard
.endif
    DCLR @ScreenRow

    NextBarRow:
    ; Sixteen color bars, two characters wide, in rows 0 to 2 and 18 to 20
    ST $60,@BarCharacter

    NextBar:
    FMT
    rptb 2
    TopBar:
    hstr 1, BarCharacter
    fend TopBar
    vmov 17
    hmov 30
    rptb 2
    BottomBar:
    hstr 1, BarCharacter
    fend BottomBar
    fend
    SUB $12,@ScreenRow
    ADD 8,@BarCharacter
    CEQ $E0,@BarCharacter
    BR NextBar
    CEQ 3,@ScreenRow
    BR NextBarRow

    ; TI's sign, and the text
    DCLR @ScreenRow
    FMT
    vmov 5
    hmov 15
    htex3 1, 2, 3
    hmov 29
    htex3 4, 5, 6
    hmov 29
    htex3 7, 8, 9
    vmov 8
    hmov 16
    htex "READY-PRESS ANY KEY TO BEGIN"
    fend
    MOVE 17,ROM(CompanyName),RAM(9*SCREEN_COLUMNS+8)
.if QI
    MOVE 28,ROM(CopyrightText),RAM(22*SCREEN_COLUMNS+2)
.else
    MOVE 24,ROM(CopyrightText),RAM(22*SCREEN_COLUMNS+4)
.endif
    MOVE 13,ROM(ComputerName),RAM(11*SCREEN_COLUMNS+10)

    ; A cartridge can go on from here, at G$6010
    ST $10,@CartridgeEntry+1
    CALL RunCartridge

    ; The cards' power-up routines, which return for the next
    DCLR @SearchPlace
    CLR @NameLength
    ST LIST_POWER_UP,@DsrListOffset

    NextCard:
    XML SEARCH_CARDS
    BS NextCard
.endproc

;; Runs the GROMs' power-up routines, one at a time, by a return to what the search finds, or to <NextPowerUp>.
.proc RunPowerUps
    DST $80,@DataStack
    DST NextPowerUp,*DataStack
    XML SEARCH_GROMS
    DST *DataStack,*SubroutineStack
    DECT @DataStack
    RTN
.endproc

;; After the title screen: goes on with the power-up routines, then waits for a key and shows the menu.
.proc NextPowerUp
    DCZ @SearchPlace
    BR RunPowerUps

    ; The screen on
    MOVE 1,ROM(ScreenOn),VDP(1)
    CLR @KeyboardNumber

    WaitForKey:
    RAND $FF
    SCAN
    BR WaitForKey

    ;; Lists the programs in the cartridge's ROM and the GROMs, or on the 99/4 and the 99/4QI only the GROMs' (so what
    ;; follows for a program in ROM never runs on the latter). This is also the program REVIEW MODULE LIBRARY, which
    ;; shows those of the next set of GROMs.
    ShowMenu:
    CALL PlayAcceptTone
    ALL ' '

    FindPrograms:
    ST $FE,@DataStack
    ST LIST_PROGRAMS,@DsrListOffset
    CLR @DsrMatches

    ; The cartridge's first 30 bytes, from two sets of GROMs, to VDP RAM below the patterns
    CLR @GromBase
    MOVE 30,ROM($6000),RAM($400)
    ST 4,@GromBase
    MOVE 30,ROM($6000),RAM($420)
    CLR @ComparedByte
    CLR @ComparedByte+1
    B CompareSets

    NextByte:
    INC @ComparedByte+1

    CompareSets:
    CGT 30-1,@ComparedByte+1
    BS SameSets
    CEQ RAM($420(ComparedByte)),RAM($400(ComparedByte))
    BR HasMoreSets
    B NextByte

    SameSets:
    BR FindInRom

    HasMoreSets:
    ; They differ, so there is more than one: REVIEW MODULE LIBRARY is the first on the stack, and the menu's last item
.if TI99_4 = 0
    INCT @DataStack
    DCLR *DataStack
.endif
    INCT @DataStack
    DST ReviewItem,*DataStack
    INC @DsrMatches

    FindInRom:
.if (QI = 0) & (TI99_4 = 0)
    ; The programs in the cartridge's ROM, each with $FFFF before it
    CEQ $AA,@CartridgeRom
    BR NextGromProgram
    DST @CartridgeRom+LIST_PROGRAMS,@RomItem

    NextRomProgram:
    DCZ @RomItem
    BS NextGromProgram
    INCT @DataStack
    DST $FFFF,*DataStack
    INCT @DataStack
    DST @RomItem,*DataStack
    INC @DsrMatches
    DST @CpuMemory(RomItem),@RomItem
    BR NextRomProgram
.endif

    NextGromProgram:
.if TI99_4
    ; The programs in GROM: the search puts each one's item on the stack, and counts it
    XML SEARCH_GROMS
    BS NextGromProgram
.else
    ; Those in GROM, each with 0
    INCT @DataStack
    DCLR *DataStack
    XML SEARCH_GROMS
    BS NextGromProgram
    DECT @DataStack
.endif

    ; Sets of GROMs without a header at G$6000 are passed over
    DCEQ ReviewItem,@FirstMenuItem
    BR DrawMenu
    MOVE 1,ROM($6000),@HeaderByte
    CEQ $AA,@HeaderByte
    BR FindPrograms

    DrawMenu:
    MOVE 1,ROM(DefaultRegisters),VDP(1)
    FMT
    vmov 1
    hmov 2
    htex3 1, 2, 3
    hmov 29
    htex3 4, 5, 6
    hmov 29
    htex3 7, 8, 9
    vmov 1
    hmov 31
    htex "PRESS"
    fend
    MOVE 17,ROM(CompanyName),RAM(1*SCREEN_COLUMNS+8)
    MOVE 13,ROM(ComputerName),RAM(3*SCREEN_COLUMNS+8)
    DST 7*SCREEN_COLUMNS+4,@MenuPlace
    ST '0',@MenuDigit
    CZ @DsrMatches
    BR NextItem
    FMT
    col 2
    htex "INSERT CARTRIDGE"
    fend
    BR WaitForChoice

    NextItem:
    ; 1 FOR and a name, from the last program found
    INC @MenuDigit
    ST @MenuDigit,RAM(@MenuPlace)
    DINCT @MenuPlace
    MOVE 3,ROM(ForText),RAM(@MenuPlace)
    DADD 4,@MenuPlace
    DST *DataStack,@MenuName
.if TI99_4
    DADD 4,@MenuName
    MOVE 1,ROM(0(MenuName)),@KeyCode
    DINC @MenuName
    CLR @KeyboardNumber                     ; with <KeyCode> the name's length, in a word
    MOVE @KeyboardNumber,ROM(0(MenuName)),RAM(@MenuPlace)
    DADD 2*SCREEN_COLUMNS-6,@MenuPlace
    DECT @DataStack
.else
    DECT @DataStack
    DST *DataStack,@MenuKind
    DECT @DataStack
    DADD 4,@MenuName
    CLR @MenuKind+2
    CZ @MenuKind
    BS NameInGrom
    MOVE 1,@CpuMemory(MenuName),@MenuKind+3
    DINC @MenuName
    MOVE @MenuKind+2,@CpuMemory(MenuName),RAM(@MenuPlace)
    BR NextRow

    NameInGrom:
    MOVE 1,ROM(0(MenuName)),@MenuKind+3
    DINC @MenuName
    MOVE @MenuKind+2,ROM(0(MenuName)),RAM(@MenuPlace)

    NextRow:
    DADD 2*SCREEN_COLUMNS-6,@MenuPlace
.endif
    CGE 0,@DataStack
    BS NextItem

    ; A cartridge can go on from here, at G$6013
    ST $13,@CartridgeEntry+1
    CALL RunCartridge

    WaitForChoice:
    MOVE 1,ROM(ScreenOn),VDP(1)

    FirstKeyboard:
    CLR @KeyboardNumber

.if TI99_4
    ScanChoice:
    RAND $FF
    SCAN
    BS NewKey
    INC @KeyboardNumber
    CEQ 4,@KeyboardNumber
    BR ScanChoice
    BR FirstKeyboard

    NewKey:
    ; A new key somewhere: takes the digit from the keyboard or any of the handsets
    CLR @KeyboardNumber
    CLR @KeysFound

    NextHandset:
    SCAN
    CEQ $FF,@KeyCode
    BS NoKey
    INC @KeysFound
    CGE '1',@KeyCode
    BR HandsetKey
    SUB '1',@KeyCode
    B TestChoice

    HandsetKey:
    ; A handset's code for a digit is its number
    DEC @KeyCode

    TestChoice:
    CHE @DsrMatches,@KeyCode
    BR Chosen

    NoKey:
    INC @KeyboardNumber
    CGT 5,@KeyboardNumber
    BR NextHandset
    CZ @KeysFound
    BS NewKey
    CALL PlayBadTone
    B NewKey
.else
    ScanChoice:
    RAND $FF
    SCAN
    BR ScanChoice
    SUB '1',@KeyCode
    CHE @DsrMatches,@KeyCode
    BR Chosen
    CALL PlayBadTone
    B ScanChoice
.endif

    Chosen:
    CALL PlayAcceptTone

.if TI99_4
    ; The program's word on the data stack, whose last is the menu's first
    SUB @KeyCode,@DsrMatches
    DEC @DsrMatches
    ADD @DsrMatches,@DsrMatches
    DST *DsrMatches,@DsrMatches
    DINCT @DsrMatches
    MOVE 2,ROM(0(DsrMatches)),@MenuPlace
.else
    ; The program's two words on the data stack, whose last is the menu's first
    SUB @KeyCode,@DsrMatches
    DEC @DsrMatches
    SLL @DsrMatches,2
    ST *DsrMatches,@ProgramKind
    INCT @DsrMatches
    DST *DsrMatches,@MenuKind
    DINCT @MenuKind
.endif

    ; The stacks are empty, but for the program's address
    DST $9E80,@DataStack
.if TI99_4
    DST @MenuPlace,@ProgramStart
.else
    CZ @ProgramKind
    BS StartInGrom
    DST @CpuMemory(MenuKind),@ProgramStart
    BR ClearMemory

    StartInGrom:
    MOVE 2,ROM(0(MenuKind)),@ProgramStart
.endif

    ClearMemory:
    ALL ' '

    WaitForSound:
    DCZ @SoundTimer
    BR WaitForSound

    ; All of VDP RAM from $1000 is 0, and the scratchpad but for what the interpreter needs
    DCGT $1000,@MemoryTop
    BR ClearPad
    DST @MemoryTop,@Scratchpad
    DSUB $FFF,@Scratchpad
    MOVE @Scratchpad,RAM($0FFF),RAM($1000)

    ClearPad:
    CLR @Scratchpad
    MOVE 111,@Scratchpad,@Scratchpad+1
    MOVE 60,@Scratchpad,@ProgramStart+4
    CLR @KeyboardNumber
    MOVE 31,RAM(ColorTable),RAM(ColorTable+1)
    DCLR @ProgramStart+2

.if TI99_4 = 0
    ; A program in ROM is machine code
    CZ @ProgramKind
    BS StartProgram
    DECT @SubroutineStack
    DST @ProgramStart,@Scratchpad
    XML RUN_CODE
.endif

    StartProgram:
    RTN
.endproc

;; Goes to a routine in the cartridge's GROM, when its header's second byte is negative, by a return to it.
;;
;; In: CartridgeEntry = the address, whose low byte alone is set by the caller.
.proc RunCartridge
    ST $60,@CartridgeEntry
    MOVE 2,ROM($6000),@CartridgeHeader
    CEQ $AA,@CartridgeHeader
    BR Done
    CGE 0,@CartridgeHeader+1
    BS Done
    INCT @SubroutineStack
    DST @CartridgeEntry,*SubroutineStack

    Done:
    RTN
.endproc

;; Loads the characters 32 to 95 as the title screen has them, eight bytes each.
;;
;; In: Fac = the address in VDP RAM.
.proc LoadTitleSet
    MOVE 512,ROM(TitleSet),RAM(@Fac)
    RTN
.endproc

;; Loads the characters 32 to 95, the small capitals. <SmallCapitals> leaves out the rows that are empty in all of them:
;; the first, and the TI-99/4's last.
;;
;; In: Fac = the address in VDP RAM.
.proc LoadCapitalSet
    DST SmallCapitals,@CharacterSource
    ST 64,@CharactersLeft

    NextCharacter:
    CLR RAM(@Fac)
.if TI99_4
    MOVE 6,ROM(0(CharacterSource)),RAM(1(Fac))
    CLR RAM(7(Fac))
    DADD 8,@Fac
    DADD 6,@CharacterSource
.else
    MOVE 7,ROM(0(CharacterSource)),RAM(1(Fac))
    DADD 8,@Fac
    DADD 7,@CharacterSource
.endif
    DEC @CharactersLeft
    BR NextCharacter
    RTN
.endproc

.if TI99_4 = 0
;; Loads the characters 96 to 126, the lower case, as <LoadCapitalSet> does.
;;
;; In: Fac = the address in VDP RAM.
.proc LoadLowerCase
    DST LowerCase,@CharacterSource
    ST 31,@CharactersLeft
    B LoadCapitalSet::NextCharacter
.endproc
.endif

;; Starts the tone for correct input.
.proc PlayAcceptTone
    DST AcceptTone,@ToneAddress

    Play:
    IO @ToneAddress,SOUND_FROM_GROM
    RTN
.endproc

;; Starts the tone for incorrect input.
.proc PlayBadTone
    DST BadTone,@ToneAddress
    BR PlayAcceptTone::Play
.endproc

;; Calls a device or a subprogram by the name in a PAB, up to a period. A byte after the CALL is the list to search, a
;; LIST_ value. The cards are searched first, then the GROMs, from the highest.
;;
;; In: NamePointer = the address of the name's length, in VDP RAM.
;; Out: NamePointer = the address after the name, for the routine; GplStatus = the condition when there's no such name.
.proc CallDevice
    FETCH @DsrListOffset
    CLR @DeviceNameLength
    ST RAM(@NamePointer),@NameLength
    CLR @NameCount
    DST @NamePointer,@NameScan

    NextCharacter:
    DINC @NameScan
    CEQ @NameLength,@NameCount
    BS NameEnds
    CEQ '.',RAM(@NameScan)
    BS NameEnds
    INC @NameCount
    BR NextCharacter

    NameEnds:
    CZ @NameCount
    BS NotFound
    ST @NameCount,@NameLength
    CGE 8,@NameLength
    BS NotFound
    CLR @DeviceNameLength
    DCLR @SearchPlace

    ; A name of 1 to 7 characters
    DINC @NamePointer
    MOVE @DeviceNameLength,RAM(@NamePointer),@Fac
    DADD @DeviceNameLength,@NamePointer
    XML SEARCH_CARDS

    ;; Calls a GROM's routine for the name at <Fac>, of <NameLength> characters.
    ;;
    ;; In: DsrListOffset = the list; SearchPlace = 0.
    SearchGroms:
    ; The set of GROMs is kept for <EndDevice>
    INCT @SubroutineStack
    DST @GromPort,*SubroutineStack

    NextGrom:
    XML SEARCH_GROMS
    BR NotInSet
    INCT @SubroutineStack
    DST *DataStack,*SubroutineStack
    DECT @DataStack
    RTN

    NotInSet:
    DCZ @SearchPlace
    BR NextGrom
    DST *SubroutineStack,@GromPort
    DECT @SubroutineStack

    NotFound:
    ; With the condition set
    CEQ @0,@0
    RTNC
.endproc

;; Returns from a GROM's device routine or subprogram to the caller of <CallDevice>, in the caller's set of GROMs.
;;
;; It drops its own return address, then takes the set from the stack.
.proc EndDevice
    DECT @SubroutineStack
    DST *SubroutineStack,@GromPort
    DECT @SubroutineStack
    RTN
.endproc

;; TI BASIC's warning.
.proc ShowWarning
    B BasicWarning
.endproc

;; TI BASIC's error.
.proc ShowError
    B BasicError
.endproc

;; TI BASIC's start for a program.
.proc StartBasic
    B BasicStart
.endproc

;; Values for the VDP's register 1.
Use16K:
    .byte $80                               ; 16K of RAM

ScreenOn:
    .byte $60                               ; the screen and its interrupt on

.if TI99_4
;; The VDP's registers from 1: the screen at $0000, the colors at $0380, the patterns at $0800, the sprites at $0300
;; and their patterns at $0000. Nothing sets register 0, which the VDP's own reset has made 0.
DefaultRegisters:
    .byte $20, $F0, $0E, $F9, $86, $F8, $F7
.else
;; The VDP's registers: the screen at $0000, the colors at $0380, the patterns at $0800, the sprites at $0300 and
;; their patterns at $0000.
DefaultRegisters:
    .byte $00, $20, $F0, $0E, $F9, $86, $F8, $F7
.endif

;; The color table's first 32 bytes on the title screen.
TitleColors:
    .byte $17, $17, $17, $17, $17, $17, $17, $17
    .byte $17, $17, $17, $17, $06, $03, $01, $0B
    .byte $0C, $0D, $0F, $04, $02, $0D, $08, $0E
    .byte $05, $09, $0A, $06, $27, $27, $22, $22

;; The tones: how many bytes to send to the sound chip, the bytes, and how many of the VDP's interrupts they last,
;; 60 a second or a PAL console's 50.
AcceptTone:
    .byte 6, $BF, $DF, $FF, $80, $05, $92, 10
    .byte 1, $9F, 0

BadTone:
    .byte 6, $BF, $DF, $FF, $80, $20, $90, 10
    .byte 1, $9F, 0

CopyrightText:
.if TI99_4
    .byte 10, "1979  "                      ; with the copyright sign
.elseif QI
    .byte 10, "1983 "                       ; with the copyright sign
.else
    .byte 10, "1981  "                      ; with the copyright sign
.endif

CompanyName:
    .byte "TEXAS INSTRUMENTS"
.if QI
    .byte " V2.2"
.endif

ComputerName:
    .byte "HOME COMPUTER"

;; The characters 32 to 95 for the title screen.
TitleSet:
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $20, $20, $20, $20, $20, $20, $00, $20
    .byte $48, $48, $48, $00, $00, $00, $00, $00
    .byte $00, $48, $FC, $48, $48, $FC, $48, $00
    .byte $10, $3C, $50, $38, $14, $78, $10, $00
    .byte $C0, $C4, $08, $10, $20, $40, $8C, $0C
    .byte $60, $90, $90, $60, $60, $94, $88, $74
    .byte $08, $10, $20, $00, $00, $00, $00, $00
    .byte $08, $10, $20, $20, $20, $20, $10, $08
    .byte $40, $20, $10, $10, $10, $10, $20, $40
    .byte $00, $00, $48, $30, $CC, $30, $48, $00
    .byte $00, $00, $10, $10, $7C, $10, $10, $00
    .byte $00, $00, $00, $00, $00, $30, $10, $20
    .byte $00, $00, $00, $00, $7C, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $30, $30
    .byte $00, $04, $08, $10, $20, $40, $80, $00
    .byte $38, $44, $44, $44, $44, $44, $44, $38
    .byte $10, $30, $50, $10, $10, $10, $10, $7C
    .byte $78, $84, $04, $08, $10, $20, $40, $FC
    .byte $78, $84, $04, $38, $04, $04, $84, $78
    .byte $0C, $14, $24, $44, $84, $FC, $04, $04
    .byte $F8, $80, $80, $F8, $04, $04, $84, $78
    .byte $78, $80, $80, $F8, $84, $84, $84, $78
    .byte $FC, $04, $04, $08, $10, $20, $40, $40
    .byte $78, $84, $84, $78, $84, $84, $84, $78
    .byte $78, $84, $84, $84, $7C, $04, $04, $78
    .byte $00, $30, $30, $00, $00, $30, $30, $00
    .byte $00, $30, $30, $00, $00, $30, $10, $20
    .byte $00, $08, $10, $20, $40, $20, $10, $08
    .byte $00, $00, $00, $7C, $00, $7C, $00, $00
    .byte $00, $40, $20, $10, $08, $10, $20, $40
    .byte $38, $44, $04, $08, $10, $10, $00, $10
    .byte $00, $78, $84, $9C, $A4, $98, $80, $7C
    .byte $78, $84, $84, $84, $FC, $84, $84, $84
    .byte $F8, $44, $44, $78, $44, $44, $44, $F8
    .byte $78, $84, $80, $80, $80, $80, $84, $78
    .byte $F8, $44, $44, $44, $44, $44, $44, $F8
    .byte $FC, $80, $80, $F0, $80, $80, $80, $FC
    .byte $FC, $80, $80, $F0, $80, $80, $80, $80
    .byte $78, $84, $80, $80, $9C, $84, $84, $78
    .byte $84, $84, $84, $FC, $84, $84, $84, $84
    .byte $7C, $10, $10, $10, $10, $10, $10, $7C
    .byte $04, $04, $04, $04, $04, $84, $84, $78
    .byte $88, $90, $A0, $C0, $A0, $90, $88, $84
    .byte $40, $40, $40, $40, $40, $40, $40, $7C
    .byte $84, $CC, $B4, $84, $84, $84, $84, $84
    .byte $84, $C4, $A4, $94, $8C, $84, $84, $84
    .byte $FC, $84, $84, $84, $84, $84, $84, $FC
    .byte $F8, $84, $84, $84, $F8, $80, $80, $80
    .byte $78, $84, $84, $84, $84, $94, $88, $74
    .byte $F8, $84, $84, $84, $F8, $90, $88, $84
    .byte $78, $84, $80, $78, $04, $04, $84, $78
    .byte $7C, $10, $10, $10, $10, $10, $10, $10
    .byte $84, $84, $84, $84, $84, $84, $84, $78
    .byte $44, $44, $44, $44, $28, $28, $10, $10
    .byte $84, $84, $84, $84, $84, $B4, $CC, $84
    .byte $84, $84, $48, $30, $30, $48, $84, $84
    .byte $44, $44, $44, $28, $10, $10, $10, $10
    .byte $FC, $04, $08, $10, $20, $40, $80, $FC
    .byte $38, $20, $20, $20, $20, $20, $20, $38
    .byte $00, $80, $40, $20, $10, $08, $04, $00
    .byte $70, $10, $10, $10, $10, $10, $10, $70
    .byte $10, $28, $44, $82, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $FC

.if TI99_4
;; The characters 32 to 95, from their second row to their seventh.
SmallCapitals:
    .byte $00, $00, $00, $00, $00, $00
    .byte $10, $10, $10, $10, $00, $10
    .byte $28, $28, $00, $00, $00, $00
    .byte $28, $7C, $28, $28, $7C, $28
    .byte $38, $54, $30, $18, $54, $38
    .byte $44, $4C, $18, $30, $64, $44
    .byte $20, $50, $20, $54, $48, $34
    .byte $08, $10, $20, $00, $00, $00
    .byte $08, $10, $10, $10, $10, $08
    .byte $20, $10, $10, $10, $10, $20
    .byte $44, $28, $7C, $28, $44, $00
    .byte $10, $10, $7C, $10, $10, $00
    .byte $00, $00, $00, $30, $10, $20
    .byte $00, $00, $7C, $00, $00, $00
    .byte $00, $00, $00, $00, $30, $30
    .byte $04, $08, $10, $20, $40, $80
    .byte $38, $44, $44, $44, $44, $38
    .byte $10, $30, $10, $10, $10, $38
    .byte $38, $44, $08, $10, $20, $7C
    .byte $38, $44, $18, $04, $44, $38
    .byte $08, $18, $28, $48, $7C, $08
    .byte $78, $40, $78, $04, $44, $38
    .byte $38, $40, $78, $44, $44, $38
    .byte $7C, $04, $08, $10, $20, $20
    .byte $38, $44, $38, $44, $44, $38
    .byte $38, $44, $44, $3C, $04, $78
    .byte $30, $30, $00, $30, $30, $00
    .byte $30, $30, $00, $30, $10, $20
    .byte $00, $04, $08, $10, $08, $04
    .byte $00, $00, $7C, $00, $7C, $00
    .byte $00, $40, $20, $10, $20, $40
    .byte $38, $44, $08, $10, $00, $10
    .byte $38, $44, $54, $58, $40, $3C
    .byte $38, $44, $44, $7C, $44, $44
    .byte $78, $44, $78, $44, $44, $78
    .byte $38, $44, $40, $40, $44, $38
    .byte $78, $44, $44, $44, $44, $78
    .byte $7C, $40, $78, $40, $40, $7C
    .byte $7C, $40, $78, $40, $40, $40
    .byte $38, $44, $40, $4C, $44, $38
    .byte $44, $44, $7C, $44, $44, $44
    .byte $38, $10, $10, $10, $10, $38
    .byte $04, $04, $04, $04, $44, $38
    .byte $48, $50, $60, $50, $48, $44
    .byte $40, $40, $40, $40, $40, $7C
    .byte $44, $6C, $54, $44, $44, $44
    .byte $44, $64, $54, $54, $4C, $44
    .byte $7C, $44, $44, $44, $44, $7C
    .byte $78, $44, $44, $78, $40, $40
    .byte $38, $44, $44, $54, $4C, $3C
    .byte $78, $44, $44, $78, $48, $44
    .byte $38, $44, $30, $08, $44, $38
    .byte $7C, $10, $10, $10, $10, $10
    .byte $44, $44, $44, $44, $44, $38
    .byte $44, $44, $44, $44, $28, $10
    .byte $44, $44, $44, $54, $54, $28
    .byte $44, $28, $10, $10, $28, $44
    .byte $44, $44, $28, $10, $10, $10
    .byte $7C, $08, $10, $20, $40, $7C
    .byte $1C, $10, $10, $10, $10, $1C
    .byte $80, $40, $20, $10, $08, $04
    .byte $70, $10, $10, $10, $10, $70
    .byte $10, $28, $44, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $7C
.else
;; The characters 32 to 95, from their second row.
SmallCapitals:
    .byte $00, $00, $00, $00, $00, $00, $00
    .byte $10, $10, $10, $10, $10, $00, $10
    .byte $28, $28, $28, $00, $00, $00, $00
    .byte $28, $28, $7C, $28, $7C, $28, $28
    .byte $38, $54, $50, $38, $14, $54, $38
    .byte $60, $64, $08, $10, $20, $4C, $0C
    .byte $20, $50, $50, $20, $54, $48, $34
    .byte $08, $08, $10, $00, $00, $00, $00
    .byte $08, $10, $20, $20, $20, $10, $08
    .byte $20, $10, $08, $08, $08, $10, $20
    .byte $00, $28, $10, $7C, $10, $28, $00
    .byte $00, $10, $10, $7C, $10, $10, $00
    .byte $00, $00, $00, $00, $30, $10, $20
    .byte $00, $00, $00, $7C, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $30, $30
    .byte $00, $04, $08, $10, $20, $40, $00
    .byte $38, $44, $44, $44, $44, $44, $38
    .byte $10, $30, $10, $10, $10, $10, $38
    .byte $38, $44, $04, $08, $10, $20, $7C
    .byte $38, $44, $04, $18, $04, $44, $38
    .byte $08, $18, $28, $48, $7C, $08, $08
    .byte $7C, $40, $78, $04, $04, $44, $38
    .byte $18, $20, $40, $78, $44, $44, $38
    .byte $7C, $04, $08, $10, $20, $20, $20
    .byte $38, $44, $44, $38, $44, $44, $38
    .byte $38, $44, $44, $3C, $04, $08, $30
    .byte $00, $30, $30, $00, $30, $30, $00
    .byte $00, $30, $30, $00, $30, $10, $20
    .byte $08, $10, $20, $40, $20, $10, $08
    .byte $00, $00, $7C, $00, $7C, $00, $00
    .byte $20, $10, $08, $04, $08, $10, $20
    .byte $38, $44, $04, $08, $10, $00, $10
    .byte $38, $44, $5C, $54, $5C, $40, $38
    .byte $38, $44, $44, $7C, $44, $44, $44
    .byte $78, $24, $24, $38, $24, $24, $78
    .byte $38, $44, $40, $40, $40, $44, $38
    .byte $78, $24, $24, $24, $24, $24, $78
    .byte $7C, $40, $40, $78, $40, $40, $7C
    .byte $7C, $40, $40, $78, $40, $40, $40
    .byte $3C, $40, $40, $5C, $44, $44, $38
    .byte $44, $44, $44, $7C, $44, $44, $44
    .byte $38, $10, $10, $10, $10, $10, $38
    .byte $04, $04, $04, $04, $04, $44, $38
    .byte $44, $48, $50, $60, $50, $48, $44
    .byte $40, $40, $40, $40, $40, $40, $7C
    .byte $44, $6C, $54, $54, $44, $44, $44
    .byte $44, $64, $64, $54, $4C, $4C, $44
    .byte $7C, $44, $44, $44, $44, $44, $7C
    .byte $78, $44, $44, $78, $40, $40, $40
    .byte $38, $44, $44, $44, $54, $48, $34
    .byte $78, $44, $44, $78, $50, $48, $44
    .byte $38, $44, $40, $38, $04, $44, $38
    .byte $7C, $10, $10, $10, $10, $10, $10
    .byte $44, $44, $44, $44, $44, $44, $38
    .byte $44, $44, $44, $28, $28, $10, $10
    .byte $44, $44, $44, $54, $54, $54, $28
    .byte $44, $44, $28, $10, $28, $44, $44
    .byte $44, $44, $28, $10, $10, $10, $10
    .byte $7C, $04, $08, $10, $20, $40, $7C
    .byte $38, $20, $20, $20, $20, $20, $38
    .byte $00, $40, $20, $10, $08, $04, $00
    .byte $38, $08, $08, $08, $08, $08, $38
    .byte $00, $10, $28, $44, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $7C

;; The characters 96 to 126, from their second row: the letters are smaller capitals.
LowerCase:
    .byte $00, $20, $10, $08, $00, $00, $00
    .byte $00, $00, $38, $44, $7C, $44, $44
    .byte $00, $00, $78, $24, $38, $24, $78
    .byte $00, $00, $3C, $40, $40, $40, $3C
    .byte $00, $00, $78, $24, $24, $24, $78
    .byte $00, $00, $7C, $40, $78, $40, $7C
    .byte $00, $00, $7C, $40, $78, $40, $40
    .byte $00, $00, $3C, $40, $5C, $44, $38
    .byte $00, $00, $44, $44, $7C, $44, $44
    .byte $00, $00, $38, $10, $10, $10, $38
    .byte $00, $00, $08, $08, $08, $48, $30
    .byte $00, $00, $24, $28, $30, $28, $24
    .byte $00, $00, $40, $40, $40, $40, $7C
    .byte $00, $00, $44, $6C, $54, $44, $44
    .byte $00, $00, $44, $64, $54, $4C, $44
    .byte $00, $00, $7C, $44, $44, $44, $7C
    .byte $00, $00, $78, $44, $78, $40, $40
    .byte $00, $00, $38, $44, $54, $48, $34
    .byte $00, $00, $78, $44, $78, $48, $44
    .byte $00, $00, $3C, $40, $38, $04, $78
    .byte $00, $00, $7C, $10, $10, $10, $10
    .byte $00, $00, $44, $44, $44, $44, $38
    .byte $00, $00, $44, $44, $28, $28, $10
    .byte $00, $00, $44, $44, $54, $54, $28
    .byte $00, $00, $44, $28, $10, $28, $44
    .byte $00, $00, $44, $28, $10, $10, $10
    .byte $00, $00, $7C, $08, $10, $20, $7C
    .byte $18, $20, $20, $40, $20, $20, $18
    .byte $10, $10, $10, $00, $10, $10, $10
    .byte $30, $08, $08, $04, $08, $08, $30
    .byte $00, $20, $54, $08, $00, $00, $00
.endif

ForText:
    .byte "FOR"

;; The characters 1 to 9, TI's sign, and 10, the copyright sign.
SignPatterns:
    .byte $01, $03, $03, $03, $03, $03, $03, $03
    .byte $FC, $04, $05, $05, $04, $06, $02, $0C
    .byte $00, $80, $40, $40, $80, $00, $0C, $12
    .byte $FF, $80, $C0, $40, $60, $38, $1C, $0E
    .byte $19, $21, $21, $3D, $05, $05, $05, $C4
    .byte $BA, $8A, $8A, $BA, $A1, $A1, $A1, $22
    .byte $03, $01, $00, $00, $00, $00, $00, $00
    .byte $E2, $31, $10, $18, $0C, $07, $03, $00
    .byte $4C, $90, $20, $40, $40, $20, $E0, $00
    .byte $3C, $42, $99, $A1, $A1, $99, $42, $3C

;; Keeps the scratchpad's 26 bytes from <DigitPointer> in VDP RAM.
;;
;; Out: Fac = the number, with 0 in the two bytes after it.
.proc SaveVariables
    MOVE 26,@DigitPointer,RAM(SavedVariables)
    DCLR @Fac+8
    RTN
.endproc

;; Converts <Fac> to text.
;;
;; In: Fac = the number; NameLength = 0 for TI BASIC's form, else a fixed form's most digits.
;;
;; For the fixed form, the byte after <NamePointer>'s first is the digits after the decimal point, or negative for as
;; many as there are. <NamePointer>'s first byte is for a number that doesn't fit: how many digits it has in the form
;; with an exponent, or 0 for a text of Es when it is too large and 0 when it is too small.
;;
;; Out: NameLength = the text's address; NamePointer = its length.
.proc ConvertNumber
    CALL SaveVariables

    ; The text starts at Fac+16, with a space or a sign before it
    MOVE 10,@Fac,@SavedNumber
    DST $2020,@Fac+14
    CGE 0,@Fac
    BS Positive
    DNEG @Fac
    ST '-',@Fac+15

    Positive:
    ST Fac+16,@TextPointer
    DCZ @Fac
    BR NotZero

    Zero:
    DST $3000,*TextPointer
    INC @TextPointer
    CGT 0,@NameLength
    BR Trim
    ST 1,@DigitPointer
    CGE 0,@NamePointer+1
    BR ZeroPoint
    ADD @NamePointer+1,@DigitPointer

    ZeroPoint:
    CALL WriteZeros
    BR Trim

    NotZero:
    CALL GetPower
    CZ @NameLength
    BR FixedForm

    ; TI BASIC's form. An integer of up to ten digits is written whole
    CHE 10,@DecimalExponentLow
    BS NotInteger
    ST @Fac,@DigitPointer
    ADD 12,@DigitPointer

    NextFraction:
    CZ *DigitPointer
    BR NotInteger
    INC @DigitPointer
    CGE Fac+8,@DigitPointer
    BR NextFraction
    CLR @KeepsPoint
    BR ChooseForm

    NotInteger:
    ; Six digits for a power above 9 or below -4, and otherwise ten, or less for each zero after the point
    ST 5,@DigitCount
    CGT 9,@DecimalExponentLow
    BS Round
    CGE -4,@DecimalExponentLow
    BR Round
    ST 9,@DigitCount
    CGT -2,@DecimalExponentLow
    BS Round
    INC @DigitCount
    ADD @DecimalExponentLow,@DigitCount

    Round:
    CALL RoundNumber
    ST $FF,@KeepsPoint

    ChooseForm:
    CGT 9,@DecimalExponentLow
    BS WithExponent
    CGT -6,@DecimalExponentLow
    BS PlainForm
    CGE -10,@DecimalExponentLow
    BR WithExponent

    ; A small number is written without an exponent when its digits fit
    ST Fac+8,@DigitPointer
    ST @PowerOfTen,@DigitCount
    ADD 4,@DigitCount

    NextZero:
    DECT @DigitCount
    DEC @DigitPointer
    CZ *DigitPointer
    BS NextZero
    ST *DigitPointer,@DigitPointer+1
    CLR @DigitPointer
    DIV 10,@DigitPointer
    CZ @DigitPointer+1
    BR LastDigit
    DEC @DigitCount

    LastDigit:
    CGT @DecimalExponentLow,@DigitCount
    BS WithExponent

    PlainForm:
    ST 12,@DigitCount
    CALL WritePlain

    Finish:
    CALL DropZeros
    BR Trim

    WithExponent:
    ; One digit before the point, and an exponent of two digits, or ** for more
    ST 8,@DigitCount

    WriteExponent:
    ST 3,@PointCount
    SUB @PowerOfTen,@PointCount
    CALL WriteDigits
    CALL DropZeros
    DST $452B,*TextPointer                  ; "E+"
    CZ @DecimalExponent
    BS TwoDigits
    DST $452D,*TextPointer                  ; "E-"
    DABS @DecimalExponent

    TwoDigits:
    INCT @TextPointer
    DST $2A2A,*TextPointer
    CHE 100,@DecimalExponentLow
    BS ExponentWritten
    DIV 10,@DecimalExponent
    DADD $3030,@DecimalExponent
    DST @DecimalExponent,*TextPointer

    ExponentWritten:
    INCT @TextPointer
    CLR *TextPointer

    Trim:
    ; Zeros before the number go, and the sign moves to its first digit
    ST Fac+15,@NamePointer
    ST @Fac+15,@DigitCount

    NextLeadingZero:
    ST ' ',*NamePointer
    INC @NamePointer
    CEQ '0',*NamePointer
    BS NextLeadingZero
    CZ *NamePointer
    BS KeepZero
    CEQ 'E',*NamePointer
    BS KeepZero
    DCEQ $2E00,*NamePointer                 ; "." and the end
    BS KeepZero
    DCEQ $2E45,*NamePointer                 ; ".E"
    BR PutSign

    KeepZero:
    DECT @NamePointer
    DST $2030,*NamePointer                  ; " 0"
    BR Measure

    PutSign:
    DEC @NamePointer
    ST @DigitCount,*NamePointer

    Measure:
    ST @NamePointer,@NameLength

    NextLength:
    INC @NamePointer
    CZ *NamePointer
    BR NextLength
    SUB @NameLength,@NamePointer

    ;; Ends a function: puts the scratchpad's 26 bytes back, and returns with the condition as it is.
    RestoreVariables:
    MOVE 26,RAM(SavedVariables),@DigitPointer
    DCLR @Fac+8
    RTNC

    FixedForm:
    ; The fixed form
    CGE @NameLength,@DecimalExponentLow
    BS TooLong
    CALL CountDigits
    CGE $FF,@DigitCount
    BR TooSmall
    CGE @NameLength,@DigitCount
    BR RoundFixed
    ST @NameLength,@DigitCount
    DEC @DigitCount

    RoundFixed:
    CALL RoundNumber
.if TI99_4
    CGT @NameLength,@DecimalExponentLow
.else
    CGE @NameLength,@DecimalExponentLow
.endif
    BS TooLong
    CALL CountDigits
    ADD 3,@DigitCount
    CGE 3,@DigitCount
    BR TooSmall
    ST @NameLength,@DigitPointer
    INCT @DigitPointer
    CGT @DigitPointer,@DigitCount
    BR WriteFixed
    ST @DigitPointer,@DigitCount

    WriteFixed:
    ; <DropZeros>, if it goes on to that, keeps the point: KeepsPoint's byte has the number's first byte
    ; from <RoundNumber>
    SUB @PowerOfTen,@DigitCount
    CALL WritePlain
    CGE 0,@NamePointer+1
    BR Finish
    BR Trim

    CountDigits:
    ST @NameLength,@DigitCount
    CGE 0,@NamePointer+1
    BR AddPower
    ST @NamePointer+1,@DigitCount

    AddPower:
    ADD @DecimalExponentLow,@DigitCount
    RTN

    TooLong:
    CZ @NamePointer
    BR FixedWithExponent

    NextExtra:
    ST 'E',*TextPointer
    INC @TextPointer
    DEC @NameLength
    BR NextExtra
    CLR *TextPointer
    ST Fac+15,@NamePointer
    BR Measure

    TooSmall:
    CZ @NamePointer
    BS Zero

    FixedWithExponent:
    MOVE 10,@SavedNumber,@Fac
    ST @NamePointer,@DigitCount
    DEC @DigitCount
    CALL RoundNumber
    ST @NamePointer,@DigitCount
    INCT @DigitCount
    SUB @PowerOfTen,@DigitCount
    BR WriteExponent
.endproc

;; Rounds <Fac> to a number of decimal digits, and clears those after them.
;;
;; In: DigitCount = the digits to keep, less one; DecimalExponentLow, PowerOfTen = <GetPower>'s.
.proc RoundNumber
    SUB @DigitCount,@DecimalExponentLow
    SUB @PowerOfTen,@DigitCount
    SRL @DigitCount,1
    INCT @DigitCount
    AND $7F,@DigitCount
    CGT 7,@DigitCount
    BS GetPower
    ST 49,@DigitPointer
    CLOG 1,@DecimalExponentLow
    BS AddHalf
    ST 4,@DigitPointer

    AddHalf:
    ST Fac,@PowerOfTen
    DCLR @FloatSign
    ST @Fac,@DecimalExponentLow
    ST @Fac,@FirstExponent
    ADD @DigitCount,@PowerOfTen
    ADD @DigitPointer,*PowerOfTen
    ST @DigitCount,@FloatError
    XML ROUND_TO_DIGIT
    CLR @DigitCount
    CEQ Fac+1,@PowerOfTen
    BR ClearRest
    CEQ @Fac,@FirstExponent
    BR NextDigit

    ClearRest:
    CEQ 4,@DigitPointer
    BR ClearDigit
    ST *PowerOfTen,@DigitCount+1
    DIV 10,@DigitCount
    MUL 10,@DigitCount
    ST @DigitCount+1,*PowerOfTen

    NextDigit:
    INC @PowerOfTen

    ClearDigit:
    CLR *PowerOfTen
    INC @PowerOfTen
    CGE Fac+8,@PowerOfTen
    BR ClearDigit
.endproc

;; Finds the power of ten of a number's first digit.
;;
;; In: Fac = the number, positive.
;; Out: DecimalExponent = the power, in a word; PowerOfTen = 1 when the first of its digits in base 100 is 10 or more,
;; else 0.
.proc GetPower
    ; An exponent of 100, with $40 added
    ST @Fac,@DecimalExponent
    SUB $40,@DecimalExponent
    SLL @DecimalExponent,1
    DSRA @DecimalExponent,8
    CLR @PowerOfTen
    CGE 10,@Fac+1
    BR Done
    INC @DecimalExponentLow
    INC @PowerOfTen

    Done:
    RTN
.endproc

;; Writes <Fac>'s digits with a decimal point and without an exponent, with zeros after the point for a small number.
;;
;; In: DigitCount = as for <WriteDigits>; DecimalExponentLow = the power of ten; PowerOfTen = <GetPower>'s.
.proc WritePlain
    SUB @PowerOfTen,@DecimalExponentLow
    ST @DecimalExponentLow,@PointCount
    ADD 3,@PointCount
    CGE 0,@DecimalExponentLow
    BS WriteDigits

    ; A fraction starts with the point and zeros
    ST -1,@DigitPointer
    SUB @DecimalExponentLow,@DigitPointer
    CALL WriteZeros
    CLR @PointCount
.endproc

;; Writes <Fac>'s digits, two for each byte, with the point where <PointCount> counts down to 0.
;;
;; In: DigitCount = how many, and one more; PointCount = how many before the point, and one more. A 0 before the first
;; digit, when its pair is less than 10, counts in both.
.proc WriteDigits
    DCLR @Fac+8
    ST Fac+1,@DigitCount+1
    CALL WriteDigit::Count

    NextPair:
    CLR @DigitPointer
    ST *DigitCount+1,@DigitPointer+1
    INC @DigitCount+1
    DIV 10,@DigitPointer
    DADD $3030,@DigitPointer
    CALL WriteDigit
    ST @DigitPointer+1,@DigitPointer
    CALL WriteDigit
    BR NextPair
.endproc

;; Writes a decimal point, and keeps its place.
.proc WritePoint
    ST '.',@DigitPointer
    ST @TextPointer,@PointPointer
.endproc

;; Writes a character, then the point when its place is there. At the last digit, it returns to its caller's caller.
.proc WriteDigit
    ST @DigitPointer,*TextPointer
    INC @TextPointer

    Count:
    DEC @PointCount
    BS WritePoint
    CEQ Fac+31,@TextPointer
    BS EndNumber
    DEC @DigitCount
    BR Done

    EndNumber:
    DECT @SubroutineStack

    EndText:
    CLR *TextPointer

    Done:
    RTN
.endproc

;; Writes a decimal point and zeros.
;;
;; In: DigitPointer = how many zeros, and one more.
.proc WriteZeros
    ST '.',*TextPointer

    NextZero:
    INC @TextPointer
    DEC @DigitPointer
    CGT 0,@DigitPointer
    BR WriteDigit::EndText
    ST '0',*TextPointer
    BR NextZero
.endproc

;; Takes the zeros off the end of the text, and for an integer the point too.
.proc DropZeros
    DEC @TextPointer
    CEQ '0',*TextPointer
    BS DropZeros
    INC @TextPointer
    CZ @KeepsPoint
    BR WriteDigit::EndText
    ST @PointPointer,@TextPointer
    BR WriteDigit::EndText
.endproc

;; Pushes <Fac> on the value stack.
.proc PushNumber
    DADD 8,@ValueStack
    MOVE 8,@Fac,RAM(@ValueStack)
    RTN
.endproc

;; Pops <Fac> from the value stack.
.proc PopNumber
    MOVE 8,RAM(@ValueStack),@Fac
    DADD -8,@ValueStack
    RTN
.endproc

;; Raises a number to a power.
;;
;; In: Fac = the power; the number on the value stack.
;; Out: Fac = the result; FloatError = 1 for an overflow or 5 for a negative number to a power that isn't an integer.
.proc RaiseToPower
    CALL PopArgument
    DCZ @Fac
    BS ReturnOne
    DCZ @Arg
    BS ZeroBase
    DADD 8,@ValueStack
    CLR @FloatSign
    CALL PushNumber
    CALL TakeInteger
    CLR @FloatSign
    CALL ExchangeNumber
    XML STACK_COMPARE
    BR FractionalPower

    ; A power that is an integer of up to 32767: by products of the number's squares
    CALL PushNumber
    CLR @FloatError
    XML TO_INTEGER
    DABS @Fac
    DST @Fac,RAM(PowersLeft)
    CALL PopNumber
    CZ @FloatError
    BR LargePower
    CALL ExchangeNumber
    CALL PushNumber
    DDEC RAM(PowersLeft)
    BS AllBits

    NextBit:
    ; Fac = the product, and the square is on the stack
    CLOG 1,RAM(PowersLeft+1)
    BS NextSquare
    XML STACK_MULTIPLY
    DADD 8,@ValueStack

    NextSquare:
    DSRL RAM(PowersLeft),1
    DCZ RAM(PowersLeft)
    BS AllBits
    CALL ExchangeNumber
    CALL PushNumber
    XML STACK_MULTIPLY
    CALL ExchangeNumber
    BR NextBit

    AllBits:
    DADD -16,@ValueStack
    CGE 0,RAM(8(ValueStack))
    BS Done

    ; A negative power: one divided by it, and 0 after an overflow
    CZ @FloatError
    BR ReturnZero
    MOVE 8,ROM(ExpDenominator),@Arg
    XML FLOAT_DIVIDE
    BR Done

    ReturnZero:
    DCLR @Fac
    CLR @FloatError

    Done:
    RTN

    LargePower:
    ; By the logarithm. The sign of a negative number stays for an odd power, by its last digit in base 100
    CGE 0,RAM(@ValueStack)
    BS ByLogarithm
    ST @Fac,@PowerFirstByte
    ABS @PowerFirstByte
    CGT $46,@PowerFirstByte
    BS ByLogarithm
    ST @PowerFirstByte,@FloatSign
    ADD Fac+1-$40,@FloatSign
    ST *FloatSign,@FloatSign
    SRC @FloatSign,1

    ByLogarithm:
    ST @FloatSign,RAM(PowersLeft+1)
    CALL ExchangeNumber
    DABS @Fac
    CALL TakeLogarithm
    XML STACK_MULTIPLY
    CALL TakeExponential
    CGE 0,RAM(PowersLeft+1)
    BS SignSet
    DNEG @Fac

    SignSet:
    RTN

    ZeroBase:
    CGE 0,@Fac
    BR Overflow
    DCLR @Fac
    RTN

    ReturnOne:
    MOVE 8,ROM(FloatOne),@Fac
    RTN

    Overflow:
    XML SET_OVERFLOW
    RTN

    FractionalPower:
    CGE 0,RAM(@ValueStack)
    BS ByLogarithm
    DADD -8,@ValueStack
    ST 5,@FloatError
    RTN
.endproc

;; The square root of <Fac>, by a rational function and three steps of Newton's method.
;;
;; Out: FloatError = 4 for a negative number.
.proc TakeSquareRoot
    CALL SaveVariables
    XML GET_STATUS
    BS ConvertNumber::RestoreVariables
    GT
    BR NegativeRoot

    ; The exponent of 100 becomes a power of ten for the result, and the number is from .01 to 1
    ST @Fac,@PowerOfTen
    ST $3F,@Fac
    ADD -$3F,@PowerOfTen
    DSRA @PowerOfTen,8
    DSLL @PowerOfTen,1
    CALL PushNumber
    CALL PushNumber
    DST SqrNumerator,@Coefficients
    CALL EvaluatePolynomial
    CALL ExchangeNumber
    DST SqrDenominator,@Coefficients
    CALL EvaluatePolynomial
    XML STACK_DIVIDE
    ST 3,@NewtonSteps

    NextStep:
    ; Half the sum of the root and the number divided by it
    MOVE 8,RAM(@ValueStack),@Arg
    CALL PushNumber
    XML FLOAT_DIVIDE
    XML STACK_ADD
    MOVE 8,ROM(FloatHalf),@Arg
    XML FLOAT_MULTIPLY
    DEC @NewtonSteps
    BR NextStep
    DADD -8,@ValueStack
    BR TakeExponential::ScaleResult

    NegativeRoot:
    ST 4,@FloatError
    BR ConvertNumber::RestoreVariables
.endproc

;; The exponential of <Fac>, as ten to the power of the argument divided by the logarithm of 10.
;;
;; Out: FloatError = 1 for an overflow.
.proc TakeExponential
    CALL SaveVariables
    MOVE 8,ROM(LogOfE),@Arg
    XML FLOAT_MULTIPLY
    CALL PushNumber
    CALL TakeInteger
    MOVE 8,ROM(LargestPower),@Arg
    XML FLOAT_COMPARE
    BS InRange
    GT
    BR OutOfRange
    DNEG @Arg
    XML FLOAT_COMPARE
    GT
    BR InRange

    OutOfRange:
    ; An overflow, or 0 for a negative argument
    DADD -8,@ValueStack
    DST @Fac,@DecimalExponent
    CLR @FloatSign
    XML CHECK_RANGE
    B ConvertNumber::RestoreVariables

    InRange:
    ; Twice the integer, and what is left, from 0 to a half
    CALL PushNumber
    XML TO_INTEGER
    DST @Fac,@PowerOfTen
    CALL PopNumber
    DSLL @PowerOfTen,1
    XML STACK_SUBTRACT
    MOVE 8,ROM(FloatHalf),@Arg
    XML FLOAT_COMPARE
    GT
    BS BelowHalf
    DNEG @Arg
    XML FLOAT_ADD
    DINC @PowerOfTen

    BelowHalf:
    ; (Q + P) / (Q - P), with P the odd polynomial and Q the even one
    CALL PushNumber
    DST ExpNumerator,@Coefficients
    CALL EvaluateOdd
    CALL ExchangeNumber
    DST ExpDenominator,@Coefficients
    CALL EvaluateEven
    CALL PopArgument
    DADD 8,@ValueStack
    CALL PushNumber
    XML FLOAT_ADD
    MOVE 8,@Fac,@SavedNumber
    CALL PopNumber
    CALL ExchangeNumber
    XML STACK_SUBTRACT
    MOVE 8,@SavedNumber,@Arg
    XML FLOAT_DIVIDE

    ;; Multiplies <Fac> by a power of ten, half of <PowerOfTen>, and returns.
    ScaleResult:
    CLOG 1,@PowerOfTen+1
    BS WholePower
    MOVE 8,ROM(RootOfTen),@Arg
    XML FLOAT_MULTIPLY

    WholePower:
    MOVE 8,ROM(FloatOne),@Arg
    CLOG 2,@PowerOfTen+1
    BS SetExponent
    ST 10,@Arg+1

    SetExponent:
    DSRA @PowerOfTen,2
    ADD @PowerOfTen+1,@Arg
    XML FLOAT_MULTIPLY
    B ConvertNumber::RestoreVariables
.endproc

;; The natural logarithm of <Fac>.
;;
;; Out: FloatError = 6 for a number that isn't positive.
.proc TakeLogarithm
    XML GET_STATUS
    BS NotPositive
    GT
    BR NotPositive
    CALL SaveVariables
    CALL GetPower
    CZ @PowerOfTen
    BR GetFraction

    ; The first digit in base 100 becomes 10 or more
    MOVE 8,ROM(FloatOne),@Arg
    ST 10,@Arg+1
    XML FLOAT_MULTIPLY
    CALL GetPower
    DDEC @DecimalExponent

    GetFraction:
    ; The number is from .1 to 1, times the square root of 10
    DINC @DecimalExponent
    ST $3F,@Fac
    DST @DecimalExponent,RAM(FloatVariable)
    MOVE 8,ROM(RootOfTen),@Arg
    XML FLOAT_MULTIPLY
    CALL MinusOneOverPlusOne
    CALL PushNumber
    DST LogNumerator,@Coefficients
    CALL EvaluateOdd
    CALL ExchangeNumber
    DST LogDenominator,@Coefficients
    CALL EvaluateEven
    XML STACK_DIVIDE
    CALL PushNumber

    ; The power of ten less a half, times the logarithm of 10
    DST RAM(FloatVariable),@Arg
    MOVE 6,ROM(ZeroDigits),@Arg+2
    DCZ @Arg
    BS AddPower
    DABS @Arg
    DCGT 99,@Arg
    BS Hundreds
    ST $40,@Arg

    SetPowerSign:
    CZ RAM(FloatVariable)
    BS AddPower
    DNEG @Arg

    AddPower:
    MOVE 8,ROM(FloatHalf),@Fac
    XML FLOAT_SUBTRACT
    MOVE 8,ROM(LnOfTen),@Arg
    XML FLOAT_MULTIPLY
    XML STACK_ADD
    B ConvertNumber::RestoreVariables

    Hundreds:
    DSUB 100,@Arg
    ST @Arg+1,@Arg+2
    DST $4101,@Arg
    B SetPowerSign

    NotPositive:
    ST 6,@FloatError
    RTN
.endproc

;; The cosine of <Fac>: the sine of the argument with half of pi added.
.proc TakeCosine
    MOVE 8,ROM(HalfPi),@Arg
    XML FLOAT_ADD
.endproc

;; The sine of <Fac>.
;;
;; Out: FloatError = 7 for an argument too large to have a quadrant.
.proc TakeSine
    CALL SaveVariables
    MOVE 8,ROM(TwoOverPi),@Arg
    XML FLOAT_MULTIPLY
    ST @Fac,RAM(FloatVariable)
    DABS @Fac
    CGT $44,@Fac
    BR GetQuadrant
    ST 7,@FloatError
    BR ConvertNumber::RestoreVariables

    GetQuadrant:
    ; The integer of the argument divided by half of pi, whose last digit in base 100 gives the quadrant
    CALL PushNumber
    CALL TakeInteger
    CLR @SineQuadrant
    DCZ @Fac
    BS QuadrantFound
    ST @Fac,@DecimalExponentLow
    SUB $46,@DecimalExponentLow
    CGT 0,@DecimalExponentLow
    BS LastTwoBits
    ADD Fac+1+6,@DecimalExponentLow
    ST *DecimalExponentLow,@SineQuadrant

    LastTwoBits:
    AND 3,@SineQuadrant

    QuadrantFound:
    XML STACK_SUBTRACT
    CLOG 1,@SineQuadrant
    BS EvenQuadrant
    MOVE 8,ROM(FloatOne),@Arg
    XML FLOAT_SUBTRACT

    EvenQuadrant:
    SRL @SineQuadrant,1
    CZ @SineQuadrant
    BS FirstHalf
    INV RAM(FloatVariable)

    FirstHalf:
    DST SinCoefficients,@Coefficients
    CALL EvaluateOdd
    BR TakeArctangent::SetSign
.endproc

;; The tangent of <Fac>: its sine divided by its cosine.
;;
;; Out: FloatError = 7 as for <TakeSine>, or 1 when the cosine is 0.
.proc TakeTangent
    CALL PushNumber
    CALL TakeSine
    CALL ExchangeNumber
    CALL TakeCosine
    CALL PopArgument
    CEQ 7,@FloatError
    BS Done
    XML GET_STATUS
    BS CosineIsZero
    XML FLOAT_DIVIDE

    Done:
    RTN

    CosineIsZero:
    ST @Arg,@FloatSign
    XML SET_OVERFLOW
    RTN
.endproc

;; The arctangent of <Fac>.
.proc TakeArctangent
    CALL SaveVariables
    ST @Fac,RAM(FloatVariable)
    DABS @Fac
    DCLR @AddedConstant

    ; Up to the tangent of an eighth of pi, as it is
    MOVE 8,ROM(TanOfEighth),@Arg
    XML FLOAT_COMPARE
    BS Evaluate
    H
    BS Evaluate

    ; Up to that of three eighths, (x - 1) / (x + 1), and a quarter of pi to add
    MOVE 8,ROM(TanOfThreeEighths),@Arg
    XML FLOAT_COMPARE
    H
    BS MiddleRange

    ; Else -1 / x, and half of pi to add
    MOVE 8,ROM(FloatOne),@Arg
    DST $BFFF,@Arg
    XML FLOAT_DIVIDE
    DST HalfPi,@AddedConstant
    B Evaluate

    MiddleRange:
    CALL MinusOneOverPlusOne
    DST QuarterPi,@AddedConstant

    Evaluate:
    DST AtnCoefficients,@Coefficients
    CALL EvaluateOdd
    DCZ @AddedConstant
    BS SetSign
    MOVE 8,ROM(0(AddedConstant)),@Arg
    XML FLOAT_ADD

    SetSign:
    CGE 0,RAM(FloatVariable)
    BS ConvertNumber::RestoreVariables
    DNEG @Fac
    BR ConvertNumber::RestoreVariables
.endproc

;; Numbers in floating point: the exponent of 100 with $40 added, then seven digits in base 100. This is 127.
LargestPower:
    .byte $41, $01, $1B, $00, $00, $00, $00, $00

FloatHalf:
    .byte $3F, 50

ZeroDigits:
    .byte $00, $00, $00, $00, $00, $00

RootOfTen:
    .byte $40, $03, $10, $16, $4D, $42, $01, $45

;; The common logarithm of e.
LogOfE:
    .byte $3F, $2B, $2A, $5E, $30, $13, $03, $19

LnOfTen:
    .byte $40, $02, $1E, $19, $55, $09, $1D, $5E

HalfPi:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F

TwoOverPi:
    .byte $3F, $3F, $42, $13, $4D, $17, $43, $3A

QuarterPi:
    .byte $3F, $4E, $35, $62, $10, $21, $61, $2D

TanOfEighth:
    .byte $3F, $29, $2A, $0D, $38, $17, $49, $0A

TanOfThreeEighths:
    .byte $40, $02, $29, $2A, $0D, $38, $17, $49

SqrNumerator:
    .byte $3F, $3A, $51, $16, $5A, $00, $00, $00
    .byte $3F, $34, $43, $57, $32, $00, $00, $00
    .byte $3E, $3A, $51, $14, $00, $00, $00, $00
    .dbyt $8000

FloatOne:

SqrDenominator:
    .byte $40, $01, $00, $00, $00, $00, $00, $00
    .byte $3F, $09, $63, $63, $50, $00, $00, $00
    .dbyt $8000

ExpNumerator:
    .byte $40, $12, $1F, $17, $3C, $0F, $5C, $4B
    .byte $41, $08, $1F, $28, $43, $15, $1D, $25
    .byte $41, $33, $4E, $09, $13, $5B, $33, $3E
    .dbyt $8000

ExpDenominator:
    .byte $40, $01, $00, $00, $00, $00, $00, $00
    .byte $41, $01, $3B, $25, $29, $34, $24, $03
    .byte $41, $1B, $09, $1F, $45, $28, $55, $10
    .byte $41, $2C, $61, $3F, $23, $39, $28, $3A
    .dbyt $8000

LogNumerator:
    .byte $3F, $23, $43, $05, $0A, $1E, $58, $2C
    .byte $BF, $F5, $62, $1E, $21, $1F, $24, $58
    .byte $40, $3F, $4D, $36, $52, $1C, $56, $11
    .byte $BE, $FF, $08, $53, $47, $16, $23, $3A
    .byte $40, $39, $5E, $49, $51, $26, $2C, $2C
    .dbyt $8000

LogDenominator:
    .byte $40, $01, $00, $00, $00, $00, $00, $00
    .byte $BF, $F3, $0D, $19, $61, $48, $58, $2E
    .byte $40, $2F, $2D, $12, $16, $24, $02, $3D
    .byte $BF, $C0, $07, $40, $3A, $07, $34, $38
    .byte $40, $1C, $61, $24, $5A, $45, $16, $16
    .dbyt $8000

SinCoefficients:
    .byte $C4, $FA, $2C, $49, $10, $00, $00, $00
    .byte $3C, $05, $44, $52, $03, $21, $1A, $58
    .byte $C2, $FD, $3B, $58, $09, $0B, $46, $1F
    .byte $3E, $01, $3C, $2C, $0B, $44, $2E, $62
    .byte $C1, $D2, $51, $4B, $29, $1F, $06, $02
    .byte $3F, $07, $60, $5C, $3E, $3E, $2D, $3E
    .byte $C0, $C0, $3B, $40, $09, $4B, $06, $16
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $8000

AtnCoefficients:
    .byte $C0, $FE, $35, $39, $12, $4F, $58, $14
    .byte $3F, $05, $02, $4F, $0D, $54, $26, $55
    .byte $C0, $FA, $32, $45, $63, $5E, $01, $28
    .byte $3F, $07, $43, $25, $0C, $2B, $5B, $40
    .byte $C0, $F7, $08, $5F, $2F, $5B, $60, $48
    .byte $3F, $0B, $0B, $0A, $31, $5C, $32, $35
    .byte $C0, $F2, $1C, $39, $0C, $45, $4B, $60
    .byte $3F, $13, $63, $63, $63, $61, $59, $60
    .byte $C0, $DF, $21, $21, $21, $21, $20, $19
    .byte $40, $01, $00, $00, $00, $00, $00, $00
    .dbyt $8000

;; Changes <Fac>, x, to (x - 1) / (x + 1).
.proc MinusOneOverPlusOne
    CALL PushNumber
    CALL SubtractHalf
    CALL SubtractHalf
    CALL ExchangeNumber
    MOVE 8,ROM(FloatOne),@Arg
    XML FLOAT_ADD
    XML STACK_DIVIDE
    RTN
.endproc

;; Takes a half from <Fac>.
.proc SubtractHalf
    MOVE 8,ROM(FloatHalf),@Arg
    DNEG @Arg
    XML FLOAT_ADD
    RTN
.endproc

;; Changes <Fac>, x, to x P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
.proc EvaluateOdd
    CALL PushNumber
    CALL EvaluateEven
    XML STACK_MULTIPLY
    RTN
.endproc

;; Changes <Fac>, x, to P(x x), for a polynomial P.
;;
;; In: Coefficients = their address, in a word.
.proc EvaluateEven
    MOVE 8,@Fac,@Arg
    XML FLOAT_MULTIPLY
.endproc

;; Changes <Fac>, x, to P(x), for a polynomial P, from its highest power.
;;
;; In: Coefficients = their address, in a word.
.proc EvaluatePolynomial
    CALL PushNumber
    MOVE 8,ROM(0(Coefficients)),@Fac
    BR MoreTerms

    NextTerm:
    MOVE 8,RAM(@ValueStack),@Arg
    XML FLOAT_MULTIPLY
    MOVE 8,ROM(0(Coefficients)),@Arg
    XML FLOAT_ADD

    MoreTerms:
    DADD 8,@Coefficients
    MOVE 2,ROM(0(Coefficients)),@Arg
    DCEQ $8000,@Arg
    BR NextTerm

    ;; Takes a number off the value stack.
    DropNumber:
    DADD -8,@ValueStack
    RTN
.endproc

;; Exchanges <Fac> with the number on the value stack.
.proc ExchangeNumber
    CALL PushNumber
    DADD -8,@ValueStack
    MOVE 8,RAM(@ValueStack),@Fac
    MOVE 8,RAM(8(ValueStack)),RAM(@ValueStack)
    RTN
.endproc

;; Pops <Arg> from the value stack.
.proc PopArgument
    MOVE 8,RAM(@ValueStack),@Arg
    BR EvaluatePolynomial::DropNumber
.endproc

;; The greatest integer that isn't greater than <Fac>.
;;
;; Out: Fac = the integer; FloatError = 0; FloatSign = the number's first byte.
.proc TakeInteger
    ST @Fac,@FloatSign
    DABS @Fac
    ST @Fac,@DecimalExponentLow
    CLR @DecimalExponent
    CGE $40,@DecimalExponentLow
    BR Fraction

    ; Digits in base 100 after the point become 0
    CGT $45,@DecimalExponentLow
    BS RestoreSign
    ST @DecimalExponentLow,@DigitsLeft
    SUB $46,@DigitsLeft
    ST @DigitsLeft,@FloatError
    CLR @FractionDigits
    ST Fac+8,@FractionPlace
    ADD @DigitsLeft,@FractionPlace

    NextDigit:
    OR *FractionPlace,@FractionDigits
    CLR *FractionPlace
    INC @FractionPlace
    INC @DigitsLeft
    BR NextDigit

    ; A negative number with any but 0 there is one less
    CGE 0,@FloatSign
    BS RestoreSign
    CZ @FractionDigits
    BS RestoreSign
    ADD 7,@FloatError
    XML ROUND_TO_DIGIT
    B Done

    RestoreSign:
    CGE 0,@FloatSign
    BS Done
    DNEG @Fac

    Done:
    CLR @FloatError
    RTN

    Fraction:
    ; Less than 1: 0, or -1 for a negative number
    DCLR @Fac
    CGE 0,@FloatSign
    BS ClearDigits
    DST $BFFF,@Fac

    ClearDigits:
    DCLR @Fac+2
    DCLR @Fac+4
    DCLR @Fac+6
    BR Done
.endproc

;; Turns around the bits of bytes in VDP RAM, for the mirror image of characters. It runs machine code in the
;; scratchpad.
;;
;; In: Fac = the address in VDP RAM; its next word = how many bytes.
.proc ReverseBits
    MOVE ReviewItem+2-ReverseCode,ROM(ReverseCode),@Scratchpad
    XML RUN_CODE
    RTN
.endproc

;; The machine code for the scratchpad: its address, then its instructions.
ReverseCode:
    .dbyt $8302
    .dbyt $C060, $834A                      ; mov  @$834A, R1: the address
    .dbyt $C0A0, $834C                      ; mov  @$834C, R2: how many
    .dbyt $D7E0, $83E3                      ; movb @$83E3, *R15
    .dbyt $D7C1                             ; movb R1, *R15
    .dbyt $0261, $4000                      ; ori  R1, $4000
    .dbyt $D0EF, $FBFE                      ; movb @-$0402(R15), R3
    .dbyt $0205, $0008                      ; li   R5, 8
    .dbyt $0914                             ; srl  R4, 1: the next lines put R3's left bit into R4
    .dbyt $0A13                             ; sla  R3, 1
    .dbyt $1702                             ; jnc  over the ai
    .dbyt $0224, $8000                      ; ai   R4, $8000
    .dbyt $0605                             ; dec  R5
    .dbyt $16F9                             ; jne  to the srl
    .dbyt $D7E0, $83E3                      ; movb @$83E3, *R15
    .dbyt $D7C1                             ; movb R1, *R15
    .dbyt $0241, $3FFF                      ; andi R1, $3FFF
    .dbyt $DBC4, $FFFE                      ; movb R4, @-2(R15)
    .dbyt $0581                             ; inc  R1
    .dbyt $0602                             ; dec  R2
    .dbyt $16E6                             ; jne  to the first movb

;; The menu's item for the programs in the next set of GROMs. Nothing reads its link, which is the machine code's last
;; instruction.
ReviewItem:
    .dbyt $045B                             ; b    *R11
    .dbyt NextPowerUp::ShowMenu
    .byte 21, "REVIEW MODULE LIBRARY"

.if TI99_4
.include "Ti994Calculator.asm"

Unused138E:
    .res 2, 0
.else
Unused12BF:
.if QI
    .res 81 + 35, 0
.else
    .res 81, 0
.endif
.endif

;; The devices CS1 and CS2: the next item, the routine, and the name with its length.
Cassette1:
    .dbyt Cassette2, CassetteDevice
    .byte 3, "CS1"

Cassette2:
    .dbyt 0, CassetteDevice::Unit2
    .byte 3, "CS2"

;; The subprogram for the cassette's messages. A cartridge's GROM can have its own by this name, as for another
;; language, since the search starts with the highest GROM.
MessageItem:
    .dbyt 0, ShowTapeMessage
    .byte 1, TAPE_MESSAGE

;; The routine for CS1 and CS2, which asks for the cassette recorder's keys and does what the PAB says.
;;
;; In: NamePointer = the address after the name, in VDP RAM; <DeviceNameLength>.
.proc CassetteDevice
    DST 22,@MotorBit                        ; CS1's motor, output 22
    BR Prepare

    Unit2:
    DST 23,@MotorBit

    Prepare:
    ST @SubroutineStack,@StackAtStart

    ; Back to the PAB, whose error is cleared
    DSUB @DeviceNameLength,@NamePointer
    AND $1F,RAM(PAB_FLAGS(NamePointer))

    Again:
    MOVE 10,RAM(PAB_OPERATION(NamePointer)),@TapeOperation
    DST @TapeBuffer,@TapeAddress
    CASE @TapeOperation
    BR OpenTape                             ; OPEN
    BR CloseTape                            ; CLOSE
    BR ReadRecord                           ; READ
    BR WriteRecord                          ; WRITE
    BR OpenTape                             ; RESTORE
    BR LoadProgram                          ; LOAD
    BR SaveProgram                          ; SAVE
    BR CloseTape                            ; DELETE, which only stops the recorder
    BR IllegalOperation                     ; SCRATCH RECORD
    BR GetTapeStatus                        ; STATUS

    ;; Ends with error 3, an illegal operation.
    IllegalOperation:
    OR $60,RAM(PAB_FLAGS(NamePointer))

    MotorOnAndReturn:
    CALL MotorOn

    ClearLineAndReturn:
    CALL ScrollScreen
    CLR @ScreenColumn

    ReturnToCaller:
    ST @StackAtStart,@SubroutineStack

    End:
    CALL MonitorEntries::Return

    ;; Ends with error 6, a device error, after the recorder's STOP key.
    DeviceError:
    OR $C0,RAM(PAB_FLAGS(NamePointer))
    CALL ShowMessage
    .byte PRESS_STOP
    CALL WaitForEnter
    BR MotorOnAndReturn

    GetTapeStatus:
    CLR RAM(PAB_RECORD(NamePointer))
    BR MotorOnAndReturn

    OpenTape:
    ; The record's length: 64, or as given and rounded up to a multiple of 64
    CZ @TapeRecordLength
    BR RoundLength
    ST 64,RAM(PAB_RECORD_LENGTH(NamePointer))

    RoundLength:
    ADD 63,RAM(PAB_RECORD_LENGTH(NamePointer))
    AND -64,RAM(PAB_RECORD_LENGTH(NamePointer))

    ; The mode: OUTPUT, or INPUT from CS1, sequential and of fixed length
    CLOG $15,@TapeFlags
    BS OpenOutput
    CEQ 23,@MotorBit+1
    BS IllegalOperation
    CLOG $13,@TapeFlags
    BR IllegalOperation
    CALL AskForRewind
    CALL ShowMessage
    .byte PRESS_PLAY
    BR StartTape

    OpenOutput:
    CLOG 2,@TapeFlags
    BS IllegalOperation
    CALL AskForRewind
    CALL ShowMessage
    .byte PRESS_RECORD

    StartTape:
    CALL WaitForEnter

    ; The tape's start passes
    CALL MotorOn
    CALL PassLeader
    CALL MotorOff
    BR ClearLineAndReturn

    ReadRecord:
    ST READ_TAPE,@TapeTransfer
    ST @TapeRecordLength,RAM(PAB_COUNT(NamePointer))
    BR Transfer

    WriteRecord:
    ST WRITE_TAPE,@TapeTransfer

    Transfer:
    CLR @TapeLength
    ST RAM(PAB_RECORD_LENGTH(NamePointer)),@TapeLength+1
    CALL MotorOn
    IO @TapeLength,@TapeTransfer
    BS DeviceError
    CALL MotorOff
    BR End

    LoadProgram:
    CEQ 23,@MotorBit+1
    BS IllegalOperation
    CALL AskForRewind
    CALL AskForPlay
    .byte READING

    WaitForTone:
    CZ @SoundTimer
    BR WaitForTone
    IO @TapeLength,READ_TAPE
    BS TapeFailed

    DataIsGood:
    CALL ShowMessage
    .byte DATA_OK
    CLR @AsksForCheck

    CloseTape:
    CALL MotorOff
    CALL ShowMessage
    .byte PRESS_STOP
    CALL WaitForEnter
    CZ @AsksForCheck
    BS MotorOnAndReturn

    ; After SAVE to CS1, the tape can be checked
    CEQ 6,RAM(PAB_OPERATION(NamePointer))
    BR MotorOnAndReturn
    CEQ 23,@MotorBit+1
    BS MotorOnAndReturn
    CALL ShowMessage
    .byte CHECK_TAPE

    AskAgain:
    SCAN
    BR AskAgain
    DST 23*256+27,@ScreenRow
    ST @KeyCode,@CharacterBuffer
    ADD @CharacterOffset,@CharacterBuffer
    CEQ 'N',@KeyCode
    BS MotorOnAndReturn
    CEQ 'Y',@KeyCode
    BR AskAgain

    CheckTape:
    CALL AskForRewind
    CALL AskForPlay
    .byte CHECKING

    WaitForCheckTone:
    CZ @SoundTimer
    BR WaitForCheckTone
    IO @TapeLength,VERIFY_TAPE
    BR DataIsGood

    TapeFailed:
    ; The status says if there was anything on the tape
    CLOG 1,@GplStatus
    BS NoData
    CALL MotorOff
    CALL ShowMessage
    .byte DATA_ERROR
    BR OfferKeys

    NoData:
    CALL MotorOff
    CALL ShowMessage
    .byte NO_DATA

    OfferKeys:
    CEQ 6,RAM(PAB_OPERATION(NamePointer))
    BS OfferRecord
    CALL ShowNextMessage
    .byte PRESS_R_TO_READ
    BR OfferCheck

    OfferRecord:
    CALL ShowNextMessage
    .byte PRESS_R_TO_RECORD

    OfferCheck:
    CALL ShowNextMessage
    .byte PRESS_C
    CALL ShowNextMessage
    .byte PRESS_E
    CALL WaitForEnter
    BR Again

    SaveProgram:
    CALL AskForRewind
    CALL AskForRecord
    .byte RECORDING
    CALL PassLeader
    IO @TapeLength,WRITE_TAPE
    B CloseTape
.endproc

;; Asks for the recorder's RECORD key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
.proc AskForRecord
    CALL ShowMessage
    .byte PRESS_RECORD
    BR AskForPlay::StartMotor
.endproc

;; Asks for the recorder's PLAY key, starts the motor, and goes on into <ShowMessage>, for the message whose number
;; follows this CALL.
.proc AskForPlay
    CALL ShowMessage
    .byte PRESS_PLAY

    StartMotor:
    CALL WaitForEnter
    CALL MotorOn
.endproc

;; Scrolls the screen up two rows, and shows a * and the message whose number follows the CALL on its last row, by the
;; subprogram <MessageItem>. One about the recorder's keys ends with the unit's name, and most then ask for ENTER on a
;; further row.
.proc ShowMessage
    MOVE 22*SCREEN_COLUMNS,RAM(2*SCREEN_COLUMNS),RAM(0)
    FMT
    row 22
    col 0
    bias CharacterOffset
    hcha 32, ' '
    htex "  *"
    hcha 29, ' '
    fend

    GetNumber:
    CLR @MessageNumber
    FETCH @MessageNumber+1

    ShowNumber:
    DST 23*SCREEN_COLUMNS+4,@MessagePlace
    ST TAPE_MESSAGE,@TapeOperation
    DST 1,@DeviceNameLength
    ST LIST_SUBPROGRAMS,@DsrListOffset
    DCLR @SearchPlace
    CALL MonitorEntries::CallGromDevice

    ; The unit's name, at the row's end
    CZ @KeyCode
    BS AskForRewind::Beep
    DST 23*256+27,@ScreenRow
    FMT
    bias CharacterOffset
    htex "CS1"
    fend
    CEQ 22,@MotorBit+1
    BS UnitShown
    INC RAM(23*SCREEN_COLUMNS+29)

    UnitShown:
    CEQ THEN_NOTHING,@KeyCode
    BS AskForRewind::Beep
    DST PRESS_ENTER,@MessageNumber
    CALL ScrollScreen
    BR ShowNumber
.endproc

;; Scrolls the screen up a row, and shows the message whose number follows the CALL.
.proc ShowNextMessage
    CALL ScrollScreen
    BR ShowMessage::GetNumber
.endproc

;; Asks for the tape to be rewound, with the motor on until ENTER.
;;
;; Out: TapeLength = the PAB's number of bytes, for LOAD and SAVE.
.proc AskForRewind
    CALL MotorOn
    CALL ShowMessage
    .byte REWIND
    CALL WaitForEnter
    CALL MotorOff
    DST @TapeBytes,@TapeLength

    Beep:
    B MonitorEntries::Accept
.endproc

;; Scrolls the screen up a row.
.proc ScrollScreen
    MOVE 23*SCREEN_COLUMNS,RAM(SCREEN_COLUMNS),RAM(0)
    FMT
    row 23
    col 0
    bias CharacterOffset
    hcha 32, ' '
    fend
    RTN
.endproc

;; Waits for ENTER. E, C and R leave for the end, the check of the tape and the operation's start.
.proc WaitForEnter
    SCAN
    BR WaitForEnter
    ST @SubroutineStack,@SavedStack
    ST @StackAtStart,@SubroutineStack
    CEQ 'E',@KeyCode
    BS CassetteDevice::DeviceError
    CEQ 'C',@KeyCode
    BS CassetteDevice::CheckTape
    CEQ 'R',@KeyCode
    BS CassetteDevice::Again
    ST @SavedStack,@SubroutineStack
    CEQ 13,@KeyCode
    BR WaitForEnter
    RTN
.endproc

;; Turns the unit's motor on, and waits 31 of the VDP's interrupts, half a second (0.6 on a PAL console).
.proc MotorOn
    ST $FF,@MotorValue

    SetMotor:
    DST @MotorBit,@MotorCru
    DST $0100+MotorValue,@MotorCru+2
    IO @MotorCru,WRITE_CRU
    CLR @VdpTimer

    HalfSecond:
    CGT 30,@VdpTimer
    BR HalfSecond
    RTN
.endproc

;; Turns the unit's motor off, and waits as <MotorOn> does.
.proc MotorOff
    CLR @MotorValue
    BR MotorOn::SetMotor
.endproc

;; Waits eleven seconds (thirteen on a PAL console), for the start of the tape to pass.
.proc PassLeader
    CLR @LeaderSeconds

    NextSecond:
    CLR @VdpTimer

    Second:
    CGT 60,@VdpTimer
    BR Second
    INC @LeaderSeconds
    CGT 10,@LeaderSeconds
    BR NextSecond
    RTN
.endproc

;; The subprogram that shows one of the cassette's messages.
;;
;; In: MessageNumber = the message, a word, 0 to 30; MessagePlace = its address on the screen; CharacterOffset = what is
;; added to each character.
;; Out: KeyCode = 0 for a message with nothing after it, <THEN_ENTER> or <THEN_NOTHING>.
.proc ShowTapeMessage
    MOVE 2,ROM(TapeMessages(MessageNumber)),@MessageAddress
    MOVE 2,ROM(0(MessageAddress)),@MessageNumber
    ST @MessageNumber+1,@KeyCode
    DSRL @MessageNumber,8
    MOVE @MessageNumber,ROM(2(MessageAddress)),RAM(@MessagePlace)
    DADD @MessagePlace,@MessageNumber

    NextCharacter:
    ADD @CharacterOffset,RAM(@MessagePlace)
    DINC @MessagePlace
    DCGE @MessageNumber,@MessagePlace
    BR NextCharacter
    CALL MonitorEntries::Return
.endproc

;; The cassette's messages, each with its length and what follows it. A message's number is its address' place here.
TapeMessages:
    .dbyt ReadingText
    .dbyt DataErrorText
    .dbyt PressStopText
    .dbyt RecordingText
    .dbyt CheckingText
    .dbyt RewindText
    .dbyt PressRecordText
    .dbyt PressPlayText
    .dbyt CheckTapeText
    .dbyt PressEnterText
    .dbyt PressRToReadText
    .dbyt PressEText
    .dbyt DataOkText
    .dbyt NoDataText
    .dbyt PressCText
    .dbyt PressRToRecordText

ReadingText:
    .byte 7, 0, "READING"

DataErrorText:
    .byte 22, 0, "ERROR DETECTED IN DATA"

PressStopText:
    .byte 19, THEN_ENTER, "PRESS CASSETTE STOP"

RecordingText:
    .byte 9, 0, "RECORDING"

CheckingText:
    .byte 8, 0, "CHECKING"

RewindText:
    .byte 20, THEN_ENTER, "REWIND CASSETTE TAPE"

PressRecordText:
    .byte 21, THEN_ENTER, "PRESS CASSETTE RECORD"

PressPlayText:
    .byte 19, THEN_ENTER, "PRESS CASSETTE PLAY"

CheckTapeText:
    .byte 20, 0, "CHECK TAPE (Y OR N)?"

PressEnterText:
    .byte 16, 0, "THEN PRESS ENTER"

PressRToReadText:
    .byte 15, THEN_NOTHING, "PRESS R TO READ"

PressEText:
    .byte 15, 0, "PRESS E TO EXIT"

DataOkText:
    .byte 7, 0, "DATA OK"

NoDataText:
    .byte 21, 0, "ERROR - NO DATA FOUND"

PressCText:
    .byte 16, 0, "PRESS C TO CHECK"

PressRToRecordText:
    .byte 17, 0, "PRESS R TO RECORD"

.if TI99_4
;; The console ROM's scan reads these tables. A key's place in its half of the keyboard, with $40 for
;; the right half, by the keyboard's rows and columns.
KeyPlaces:
    .byte $01, $02, $03, $04, $51, $52, $53, $54
    .byte $05, $06, $07, $08, $4D, $4E, $4F, $50
    .byte $09, $0A, $0B, $0C, $49, $4A, $4B, $4C
    .byte $0D, $0E, $0F, $10, $45, $46, $47, $48
    .byte $11, $12, $13, $14, $41, $42, $43, $44

Unused1784:
    .byte $FF

;; The keys' codes by their places, for the keyboard's left half and its right half. Place 0 is no key, and
;; no key has the places after 20.
LeftKeys:
    .byte $FF, $31, $51, $20, $10, $32, $57, $41
    .byte $5A, $33, $45, $53, $58, $34, $52, $44
    .byte $43, $35, $54, $46, $56, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00

ShiftedLeftKeys:
    .byte $00, $21, $05, $20, $10, $40, $0E, $01
    .byte $0F, $23, $0B, $08, $0A, $24, $06, $09
    .byte $02, $25, $07, $03, $0C, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00

RightKeys:
    .byte $FF, $36, $59, $47, $42, $37, $55, $48
    .byte $4E, $38, $49, $4A, $4D, $39, $4F, $4B
    .byte $2E, $30, $50, $4C, $0D, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00

ShiftedRightKeys:
    .byte $FF, $27, $3E, $04, $3F, $26, $5F, $3C
    .byte $3A, $2A, $2D, $5E, $3B, $28, $2B, $2F
    .byte $2C, $29, $22, $3D, $0D, $00, $00, $00
    .byte $00, $00, $00
.else
Unused16DC:
    .byte $00, $00, $00, $00

;; The console ROM's scan reads these tables. The joysticks' directions.
JoystickCodes:
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $04, $04, $04, $FC, $04, $00
    .byte $00, $00, $FC, $04, $FC, $FC, $FC, $00
    .byte $00, $00, $00, $04, $00, $FC, $00, $00

;; The keys' codes, by the keyboard's columns, from the one of =, SPACE and ENTER.
PlainKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $0D, $20, $3D
    .byte $78, $77, $73, $32, $39, $6F, $6C, $2E
    .byte $63, $65, $64, $33, $38, $69, $6B, $2C
    .byte $76, $72, $66, $34, $37, $75, $6A, $6D
    .byte $62, $74, $67, $35, $36, $79, $68, $6E
    .byte $7A, $71, $61, $31, $30, $70, $3B, $2F

;; With SHIFT.
ShiftedKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $0D, $20, $2B
    .byte $58, $57, $53, $40, $28, $4F, $4C, $3E
    .byte $43, $45, $44, $23, $2A, $49, $4B, $3C
    .byte $56, $52, $46, $24, $26, $55, $4A, $4D
    .byte $42, $54, $47, $25, $5E, $59, $48, $4E
    .byte $5A, $51, $41, $21, $29, $50, $3A, $2D

;; With FCTN.
FunctionKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $0D, $20, $05
    .byte $0A, $7E, $08, $04, $0F, $27, $C2, $B9
    .byte $60, $0B, $09, $07, $06, $3F, $C1, $B8
    .byte $7F, $5B, $7B, $02, $01, $5F, $C0, $C3
    .byte $BE, $5D, $7D, $0E, $0C, $C6, $BF, $C4
    .byte $5C, $C5, $7C, $03, $BC, $22, $BD, $BA

;; With CTRL.
ControlKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $0D, $20, $9D
    .byte $98, $97, $93, $B2, $9F, $8F, $8C, $9B
    .byte $83, $85, $84, $B3, $9E, $89, $8B, $80
    .byte $96, $92, $86, $B4, $B7, $95, $8A, $8D
    .byte $82, $94, $87, $B5, $B6, $99, $88, $8E
    .byte $9A, $91, $81, $B1, $B0, $90, $9C, $BB

;; For the two halves of a split keyboard.
HalfKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $00, $04, $02, $07, $09, $06, $0C, $0D
    .byte $0E, $05, $03, $08, $08, $05, $03, $0E
    .byte $0D, $06, $0C, $09, $07, $04, $02, $00
    .byte $10, $0B, $11, $0A, $13, $12, $01, $0F
    .byte $0F, $12, $01, $13, $0A, $0B, $11, $10
    .byte $00, $00, $00, $00, $00, $00, $00, $00

Unused17F8:
.if QI
    .byte $00, $00, $00, $00, $00, $00, $52, $42
.else
    .byte $00, $00, $00, $00, $00, $00, $9D, $09
.endif
.endif
