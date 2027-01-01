; rom: $0000-$1FFF sha256=a830f476fd7c32fb11a31af967311c9a5b6e2bc4837ac27a27a0eeef474db3f4
; data: $0000-$000D
; data: $0306-$0315
; data: $0454-$047F
; data: $0C54-$0D39
; data: $1158-$1159
; data: $12A0-$12B7
; data: $1320-$1321
; data: $1344-$1345
; data: $1424-$1425
; data: $15D4-$15D5
; data: $15DA-$15DB
; data: $1684-$1685
; data: $16E2-$16E3
; data: $1706-$1707
; data: $1748-$1749
; data: $1784-$1785
; data: $1792-$1793
; data: $17C2-$17C3
; data: $1816-$1817
; data: $18C6-$18C7
; data: $19F4-$19F5
; data: $1A96-$1A97
; data: $1B9C-$1B9D
; data: $1BBA-$1BBB
; data: $1BF2-$1BF3
; data: $1C0A-$1C0B
; data: $1C9C-$1D3D
; data: $1D68-$1D69
; data: $1DA8-$1DAD
; data: $1DF0-$1DF1
; data: $1E1C-$1E1D
; data: $1E28-$1E29
; data: $1E34-$1E35
; data: $1E40-$1E41
; data: $1F0E-$1F0F
; data: $1FEA-$1FFF
;; The names of the TI-99/4's ROM, $0000-$1FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

;; R14's flag for a sound list in VDP RAM.
SOUND_IN_VDP = 1

;; To show the number of the program's line.
REQUEST_TRACE = 2

;; The CRU base of the key rows' inputs.
KEY_ROWS = 6

;; From <KEY_ROWS>: changes with each four bits from a remote handset, starting at 1.
HANDSET_READY = 14

;; The GROM address where the console's GPL program starts.
GPL_START = 32

;; SHIFT in the first byte of the <HandsetStates>.
HANDSET_SHIFT = 32

;; <GplStatus>' condition bit.
STATUS_CONDITION = 32

;; The CRU base of the outputs that choose a key column.
KEY_SELECT = 36

;; The 99/4 Debugger's card, where the TI-99/4A's XOP 0 and the opcodes GPL doesn't have go.
DEBUGGER_CARD = 6912

;; The bits of an address inside a GROM.
GROM_ADDRESS = 8191

;; An address to write to.
VDP_WRITE = 16384

;; The RESET vector: the workspace and <PowerUp>.
ResetVector = $00

;; The level 1 interrupt's vector: the 9901's interrupts, the VDP's among them.
VdpInterruptVector = $04

;; The level 2 interrupt's vector. The console's 9901 gives level 1 only, and this address is inside <Interrupt>.
Level2Vector = $08

;; The byte that starts a cartridge's or a peripheral's header, in the word's second half.
HeaderByte = $0C

;; The keyboard scan's fixed address, for programs in machine code: see <Scan>.
;;
;; Also: SCAN (TIEA81)
ScanEntry = $0E

;; Starts the console: the registers GPL keeps (on the TI-99/4 only R13, as GROM 0 sets the others), then the GPL
;; program at <GPL_START> in GROM 0.
;;
;; It is where GPL's EXIT and QUIT go as well.
PowerUp = $12

;; GPL's B: goes to any GROM address.
OpBranch = $1C

;; GPL's SWGR: goes to another GROM base, with the one in use kept on the subroutine stack.
;;
;; In: R0 = the address in the new base; R2 = the new base's GROM read data port.
OpSwitchGrom = $26

;; Starts GPL at an address in GROM.
;;
;; In: R0 = the address; R13 = the GROM read data port.
StartGpl = $34

;; GPL's BS: goes to an address in the same GROM when the condition is set, and clears the condition.
OpBranchOnSet = $3A

;; GPL's BR: goes to an address in the same GROM when the condition is clear, and clears the condition.
OpBranchOnReset = $46

;; The GPL interpreter. It reads a GPL instruction from GROM, whose address counter steps itself, and goes to the
;; routine for its opcode. The routines come back to one of the labels here.
;;
;; The registers through all of it: R13 = the GROM read data port, R14 = a byte 1 and the flags in the low byte,
;; R15 = the VDP write address port. The CPU takes interrupts only between two GPL instructions,
;; but in EXEC, between two of TI BASIC's lines, and in the cassette's routines.
Interpreter = $60

.scope Interpreter

;; Goes on at the GROM address in R6.
GoTo = $60

Fetch = $78

.endscope


;; GPL's CGE: sets the condition when the destination is not less than the source, as signed numbers.
OpCompareGreaterOrEqual = $CC

;; GPL's CH: sets the condition when the destination is higher than the source, as unsigned numbers.
OpCompareHigh = $D6

;; GPL's CHE: sets the condition when the destination is not lower than the source, as unsigned numbers.
OpCompareHighOrEqual = $DA

;; GPL's CGT: sets the condition when the destination is greater than the source, as signed numbers.
OpCompareGreater = $DE

;; GPL's CLOG: sets the condition when the source and destination have no bit in common.
OpCompareLogical = $E2

;; GPL's CZ: sets the status from the destination, and so the condition when it is 0.
OpCompareZero = $EA

;; GPL's H, GT, CARRY and OVF: sets the condition to a bit of the GPL status.
;;
;; In: R9 = twice the opcode, whose low three bits say which bit.
OpTestStatus = $F4

;; GPL's ABS.
OpAbsolute = $0104

;; GPL's NEG.
OpNegate = $0108

;; GPL's CLR.
OpClear = $010C

;; GPL's INV.
OpInvert = $010E

;; GPL's FETCH: reads a byte that follows the CALL of the subroutine it is in, and steps the return address past it.
OpFetch = $0112

;; GPL's CASE: skips as many two-byte branches as the operand says.
OpCase = $0130

;; GPL's PUSH: puts a byte on the data stack.
OpPush = $013A

;; GPL's DECT. This and the entries after it get what they add from the $FFFF that R0 has for one operand.
OpDecrementByTwo = $014C

;; GPL's INCT.
OpIncrementByTwo = $014E

;; GPL's SUB, and its INC.
OpSubtract = $0150

;; GPL's ADD, and its DEC.
OpAdd = $0152

;; GPL's AND.
OpAnd = $015A

;; GPL's OR.
OpOr = $0160

;; GPL's XOR.
OpExclusiveOr = $0164

;; GPL's ST.
OpStore = $0168

;; GPL's EX.
OpExchange = $016C

;; GPL's SRA.
OpShiftRightArithmetic = $017A

;; GPL's SLL.
OpShiftLeft = $017E

;; GPL's SRL.
OpShiftRight = $0182

;; GPL's SRC: a byte turns within itself, as it is copied to both halves first.
OpRotate = $018C

;; GPL's MUL: the product, twice the operands' size, goes to the destination and what follows it.
;;
;; A byte source of $80 or more is taken as negative, though the instruction is unsigned: the product's high byte
;; then has the destination subtracted from it.
OpMultiply = $0198

;; GPL's DIV: divides the destination, twice the operands' size, and stores the quotient, then the remainder.
;;
;; It sets the overflow bit when the quotient doesn't fit a word. A byte's quotient over $FF loses its high byte
;; without setting it. A byte divisor of $80 or more is taken as $FF80 or more, and a
;; byte's dividend of $8000 or more always overflows. The status' other bits are lost.
OpDivide = $01B4

;; The arithmetic instructions' end: the addition of bytes, the status, and the destination.
StoreResult = $01EC

.scope StoreResult

ScreenWritten = $0234

.endscope


;; Chooses the routine for the opcodes $00-$1F, which have operands of their own.
OpFormat0 = $023A

;; GPL's RAND: a random number from 0 to the byte that follows, in <RandomByte>, and the next <RandomSeed>.
OpRandom = $0244

;; GPL's BACK: the backdrop's color, in the VDP's register 7.
OpBackground = $0268

;; GPL's SCAN: reads the keyboard with <Scan>.
OpScan = $0278

;; Reads the keyboard or a handset, and a joystick with a single handset.
;;
;; In: KeyboardNumber = 0 for the whole keyboard and handsets 1 and 2, 1 to 4 for one handset, 1 and 2 for a half of the
;; keyboard and its joystick as well, or 5 for handsets 3 and 4 together.
;; Out: KeyCode = the key or $FF; JoystickY = the joystick, with a single handset; JoystickX = the same; GplStatus = the
;; condition bit for a new key.
;;
;; A mistake: when <ReadKeyboard> has found V, 6, Y, G or B down, it leaves 2 in the register that has the handset's
;; number, and the keyboard's joystick isn't read.
Scan = $027C

;; Shows the screen again, and starts its time over.
ShowScreen = $036A

;; Puts the keyboard's keys in the first two of the <HandsetStates>.
;;
;; A half's state changes only for another key than the last one, so that its flags show whether <TakeKey> has had it.
;; SHIFT alone is a key too, and is written unless its state says that <TakeKey> has had it.
;; With no key down, the states are left alone when they are the remote handsets'.
;;
;; In: R9 = 0 to clear the left half's state when it has no key, or not 0 for the right half's, which goes
;; as well with 0 when <TakeKey> has had SHIFT alone.
ReadKeyboard = $0378

Unused0454 = $0454

;; With the byte after it, <GROM_ADDRESS>, which <SearchGroms> takes as a word.
GromAddressStart = $0456

;; A handset's codes by the key's place, from none to 20.
HandsetKeys = $0457

;; A joystick's way from the middle, by the Gray code of its place.
JoystickAxis = $046C

;; <ReadKeyboard>'s bits for a key in the left half and in the right one.
HalfFound = $047C

;; Takes a handset's key, which is new the first time.
;;
;; In: R9 = twice the handset's number, from 0.
;; Out: R1 = the key's place in the high byte, 0 for none, with <HANDSET_SHIFT> and a $40 for the right one of two
;; handsets, and the joystick's in the low byte; R0 = <STATUS_CONDITION> in the high byte for a new key, or 0; zero =
;; set when it isn't new.
TakeKey = $0480

;; GPL's FMT: writes the screen as the instructions of its own that follow say, until its end.
;;
;; The registers through it: R3 = what is added to each character, R7 = the place on the screen, R8 = the count, as
;; its complement, R9 = how many loops it is in, R12 = <SubroutineStack>.
OpFormat = $04D2

;; GPL's ALL: fills the screen with a character.
OpAll = $0596

;; The end of FMT and ALL: keeps the place in <ScreenRow> and <ScreenColumn>, and goes on.
EndOpFormat = $05A8

;; GPL's I/O: chooses the routine by the source.
;;
;; In: R0 = what to do; R3 = the address of the operand's parameters in the scratchpad.
OpInputOutput = $05BC

;; Gives the interrupt routine a sound list, in GROM or in VDP RAM, to start at the next interrupt.
;;
;; In: R0 = 0 for GROM or <SOUND_IN_VDP>; R3 = the address of the list's address.
StartSound = $05CA

;; Reads CRU bits into the scratchpad. The parameters are the first bit, the count and the address, a word and two
;; bytes.
;;
;; The TI-99/4's has a mistake: the instruction that it makes is an MPY instead of an STCR, so it reads nothing, and
;; changes two registers.
ReadCru = $05DC

;; GPL's XML: calls a routine in machine code, by the byte after the opcode: its first digit chooses a table in
;; <XmlTables>, and its second the routine there.
OpXml = $05FC

;; GPL's MOVE: copies bytes from CPU memory, VDP RAM or GROM to any of them that can be written, or to
;; the VDP's registers.
OpMove = $0612

;; GPL's COINC: looks two objects' distance up in a table of bits, and sets the condition to its bit.
;;
;; In: R0 = an object's place, a byte down and a byte to the right; R2 = the other's.
OpCoincidence = $06C6

;; Reads one of MOVE's addresses, by the opcode's bits, of which it shifts one out of R9. When that is 0, the next
;; says whether the address in GROM is indexed, and is left in R9 as 0.
;;
;; In: R4 = 0; R9 = the opcode's bits at the top.
;; Out: R1 = the address; R4 = 0 for CPU memory, 1 for GROM or 2 for VDP RAM.
MoveOperand = $074C

;; Reads a byte's operand: <ByteOperand::Operand> with R5 = 0.
ByteOperand = $076C

.scope ByteOperand

;; Reads a general operand's address and value.
;;
;; In: R4 = 0; R5 = not 0 for a word.
;; Out: R0 = the value, a byte with its sign extended; R1 = the address; R4 = not 0 when it is in VDP RAM.
Operand = $076E

.endscope


;; GPL's RTGR: returns to the GROM base that <OpSwitchGrom> left, and the address there.
OpReturnGrom = $0820

;; GPL's RTN: returns from a subroutine with the condition clear.
OpReturn = $082C

;; GPL's CALL: calls a subroutine at any GROM address.
OpCall = $084E

;; Sends the VDP the address of <ScreenRow> and <ScreenColumn>, to write there. In multicolor mode the row and column
;; are a block's, and the address is that of the pattern it is in, always to read; for <StoreResult::ScreenWritten> it
;; also writes <CharacterBuffer>'s color to the block, and ends that routine.
;;
;; Out: R7 = the address.
ScreenAddress = $0874

;; The console's interrupt: a peripheral's goes to the interrupt routines in the peripherals' ROMs, and the VDP's,
;; 60 times a second (50 on a PAL console), moves the sprites, plays the sound list and tests for QUIT.
;;
;; The TI-99/4A's calls the program's own routine too. The first bit of its `InterruptFlags` skips the sprites, the
;; sound and QUIT together, and the next three one each; the VDP's status, the screen's timeout, <VdpTimer> and the
;; program's routine always have their turn. The TI-99/4's starts at `Start`, and does the status, the timeout and QUIT
;; before the sprites. It also takes what a remote handset sends.
Interrupt = $08F4

.scope Interrupt

Handset = $0A98

.endscope


;; Searches the peripherals' ROMs for a name in one of their headers' lists, and calls what it finds. A routine that
;; returns to the next address instead of past it goes on with the search.
;;
;; In: SearchPlace = 0 to start or the card to go on from, with its place in the list in <SearchLink>;
;; DsrListOffset = the list's offset in the header; Fac = the name, and its length in <NameLength>.
;; Out: R1 = how many routines were called.
SearchCards = $0AFE

;; Ends <SearchCards> after a routine that did the work, which returned past the jump.
FoundInCard = $0B38

;; Goes on with the next card for <SearchCards>.
NextCard = $0B3C

;; Turns off the ROM of the card that is on, and turns on the next one's.
;;
;; In: R12 = the card's CRU base, or 0 for none.
;; Out: R12 = the next one's; SearchPlace = the same, or 0 after the last, when it ends the search instead of returning.
TurnOnNextCard = $0B46

;; Searches the GROMs' headers for a name, or for any item, and leaves what it finds on the data stack.
;;
;; In: SearchPlace = 0 to start, or the GROM base to go on from; SearchLink = the place in it; DsrListOffset =
;; the list's offset in the header; NameLength = 0 for any name, else <Fac> = the name.
;; Out: GplStatus = the condition bit when it found one, whose address is on the data stack; R13 = its base.
SearchGroms = $0B62

;; Ends <SearchGroms> when it finds nothing, and <SearchCards>.
;;
;; Both take a GROM address off the subroutine stack. <SearchGroms> put its own there, and GPL goes on after the XML.
;; <SearchCards> put none, so after a routine that did the work, GPL goes on after the CALL of the GPL subroutine that
;; has the XML. When <SearchCards> finds none, it leaves the stack alone, and GPL goes on after the XML.
EndGromSearch = $0C26

;; Compares a list item's name with the one looked for.
;;
;; It returns past the next instruction when they are the same, or the name's length is 0.
;;
;; In: R2 = the item's length byte, in memory or GROM's read port; Fac = the name; NameLength = its length.
MatchName = $0C30

;; R14's flag for the timer's interrupt, which the cassette's routines wait for.
TimerFlag = $0C54

;; The bits of key column 0 that SHIFT and Q pull: QUIT's, pressed together.
QuitKeysMask = $0C56

;; The GPL interpreter's routines for the format instructions, by the opcode's second and third bits.
FormatTable = $0C58

;; The routines for the opcodes $00-$1F. The TI-99/4's stops at RTGR.
Format0Table = $0C60

;; The routines for the instructions with one operand, the opcodes $80-$9F, two opcodes each. The TI-99/4's stops at
;; DECT.
OneOperandTable = $0C88

;; The routines for the instructions with two operands, the opcodes $A0-$FF, four opcodes each. The TI-99/4's
;; stops at SWGR.
TwoOperandTable = $0CA0

;; <OpMove>'s routines that read a byte, from CPU memory, GROM and VDP RAM.
MoveReadTable = $0CCE

;; <OpMove>'s routines that write a byte, to CPU memory, GROM, VDP RAM and a VDP register.
MoveWriteTable = $0CD4

;; <OpFormat>'s routines, by its instructions' first three bits.
FormatInstructionTable = $0CDC

;; <OpInputOutput>'s routines.
InputOutputTable = $0CEC

;; <OpXml>'s tables: two in this ROM, then those of the memory expansion, the peripherals' ROMs, cartridges,
;; $8000, the memory expansion again and the scratchpad.
XmlTables = $0CFA

;; <OpXml>'s routines $00-$0F, for floating point.
XmlTable0 = $0D1A

;; Compares <Arg> with <Fac>.
;;
;; A floating-point number is eight bytes: the exponent of 100 with $40 added, then seven digits in base 100. A
;; negative number has its first two bytes negated, and zero has them 0.
;;
;; Out: GplStatus = the comparison's.
;; Also: FCOMP (TIEA81, TIGPL)
CompareNumbers = $0D3A

.scope CompareNumbers

;; Compares the number on the value stack, which it takes off, with <Fac>.
;;
;; Also: SCOMP (TIEA81, TIGPL)
CompareStack = $0D46

.endscope


;; Subtracts <Fac> from the number on the value stack, which it takes off.
;;
;; Out: Fac = the difference; FloatError = 1 for an overflow.
;; Also: SSUB (TIEA81, TIGPL)
SubtractFromStack = $0D74

;; Subtracts <Fac> from <Arg>.
;;
;; Out: Fac = the difference; FloatError = 1 for an overflow.
;; Also: FSUB (TIEA81, TIGPL)
SubtractNumbers = $0D7C

;; Adds <Arg> to <Fac>.
;;
;; Out: Fac = the sum; FloatError = 1 for an overflow.
;; Also: FADD (TIEA81, TIGPL)
AddNumbers = $0D80

.scope AddNumbers

;; Adds the number on the value stack, which it takes off, to <Fac>.
;;
;; Also: SADD (TIEA81, TIGPL)
AddFromStack = $0D84

.endscope


;; Multiplies <Arg> by <Fac>.
;;
;; Out: Fac = the product; FloatError = 1 for an overflow.
;; Also: FMUL (TIEA81, TIGPL)
MultiplyNumbers = $0E88

.scope MultiplyNumbers

;; Multiplies the number on the value stack, which it takes off, by <Fac>.
;;
;; Also: SMUL (TIEA81, TIGPL)
MultiplyFromStack = $0E8C

.endscope


;; Finishes a result: moves its digits up over leading zeros, rounds it and puts its sign and exponent in.
;;
;; In: Fac+1..Fac+9 = the digits; FloatExponent = the exponent; FloatSign = the sign.
NormalizeNumber = $0F18

;; Rounds a result by its two guard digits, <Fac>+8 and +9, and puts its sign and exponent in.
RoundNumber = $0F54

;; Compares <Fac> with 0, and leaves the status in <GplStatus>.
ReturnStatus = $0FA4

;; Rounds a result at a digit.
;;
;; In: FloatError = the digit that gets 1 added, 1 to 7.
RoundToDigit = $0FB2

;; Gives the results that don't fit: a division by 0's here, and an exponent out of range at
;; <FloatFault::OutOfRange>. The largest number stands for the ones that are too large, and 0 for the ones that are too
;; small.
FloatFault = $0FBC

.scope FloatFault

OutOfRange = $0FC4

.endscope


;; Divides <Arg> by <Fac>.
;;
;; Out: Fac = the quotient; FloatError = 1 for an overflow and 2 for a division by 0.
;; Also: FDIV (TIEA81, TIGPL)
DivideNumbers = $0FF4

.scope DivideNumbers

;; Divides the number on the value stack, which it takes off, by <Fac>.
;;
;; Also: SDIV (TIEA81, TIGPL)
DivideFromStack = $0FF8

.endscope


;; The first digit of a fraction that rounds up: 50, half of 100.
RoundingHalf = $1158

;; <ConvertToInteger>'s error code.
IntegerOverflow = $1159

;; Reads the digits of an exponent for <ConvertToNumber>, whose registers it shares.
;;
;; In: R3 = the routine that gets a character.
;; Out: R4 = the exponent; R8 = the character after it, less '0'. With no digits, and for an exponent out of
;; range, it returns to <ConvertToNumber>'s caller.
ReadExponent = $115A

;; Converts a string to a number, from GROM or VDP RAM by <GromFlag>.
ConvertToNumberFrom = $11A2

;; Converts a string in VDP RAM to a number.
;;
;; In: StringPointer = the string's address.
;; Out: Fac = the number; StringPointer = the address after it; FloatError = 1 for an overflow.
;; Also: CSN (TIEA81, TIGPL)
ConvertToNumber = $11AE

;; <OpXml>'s routines $10-$1B, for conversions and BASIC.
XmlTable1 = $12A0

;; Converts <Fac> to an integer, rounded to the nearest one, and up from a half.
;;
;; Out: Fac = the integer; FloatError = 3 when it isn't in the range -32768 to 32767.
;; Also: CFI (TIEA81, TIGPL)
ConvertToInteger = $12B8

;; 100, the base of the numbers.
RadixWord = $1320

;; Rounds up, checks the range and puts the sign in for <ConvertToInteger>.
FinishInteger = $1322

;; The bit of R14's flags that <VerifyTape> sets, for the code it shares with <VerifyTape::ReadTape> to compare.
VerifyFlag = $1344

;; Writes a block of VDP RAM to the cassette, for <OpInputOutput>.
;;
;; A tape has 768 zero bytes, a byte $FF, the number of records twice, then each record twice: eight zero bytes, a byte
;; $FF, 64 bytes of data and their sum. The level changes where each bit starts, and once more in the middle of a 1.
;;
;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
WriteTape = $1346

;; Prepares for the cassette's routines: the interrupts are off but for the timer's.
;;
;; In: R0 = 0 to read VDP RAM and $4000 to write it; R1 = the operands' address;
;; R3 = the timer's value, and 1 to set it.
;; Out: R5 = the number of 64-byte records; R0 and R10 = the VDP RAM address, with R0's $4000; R1 = 0.
SetUpTape = $13BA

;; Writes a byte to the cassette, a bit at each two of the timer's interrupts.
;;
;; In: R4 = the byte, in the high half; R8 = the instruction that sets the output's level.
WriteTapeByte = $13E2

;; The timer's interrupt for the cassette's routines: goes on after a jump that waits for it, or to the address in R6
;; when none waits or a read has run out of time.
TapeInterrupt = $1404

;; <GplStatus> while the tape's records are read, an error found after its start.
TapeFoundStatus = $1424

;; Compares the cassette with a block of VDP RAM, for <OpInputOutput>.
;;
;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
;; Out: GplStatus = the condition bit for a difference or an error, as <TapeFoundStatus> has it once the
;; tape was found; 0 when they match.
VerifyTape = $1426

.scope VerifyTape

;; Reads the cassette to a block of VDP RAM, for <OpInputOutput>.
;;
;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
;; Out: GplStatus = the condition bit for an error.
ReadTape = $142E

.endscope


;; Ends the cassette's routines, with the interrupts back as they were.
EndTape = $155E

;; Reads a bit from the cassette: waits for the timer, looks for a change in the middle of the bit, and starts the timer
;; again at the change that starts the next bit.
;; It returns to the next instruction for a 0, and past it for a 1.
;;
;; In: R1 = the level; R3 = the timer's value, and 1 to set it.
ReadTapeBit = $1572

.scope ReadTapeBit

WaitForLevel = $1580

.endscope


;; Reads a byte from the cassette.
;;
;; Out: R4 = the byte; R7 = the sum with it added.
ReadTapeByte = $15A0

;; Looks for a change of the cassette's level.
;; It returns to the next instruction, with R1 changed, for a change, and past it for none.
;;
;; In: R1 = the level.
TestTapeLevel = $15BA

;; The byte $65 that marks a string's entry on the value stack.
StringMark = $15D4

;; Looks for a name in TI BASIC's symbol table, for a GPL program.
;;
;; In: Fac = the name; Fac+15 = its length.
;; Out: GplStatus = the condition bit when it's there; Fac = its entry's address.
FindSymbolForGpl = $15D6

;; Looks for a name in the symbol table.
;;
;; An entry has a byte of flags, the name's length, the next entry's address, the name's address, and then the value of
;; a number, the address of a string, or an array's sizes and values. The flags are $80 for a string, $40 for a function
;; of the program, and the number of dimensions.
;;
;; The word after the call is where to go when the name isn't there; otherwise it returns past the word.
;;
;; In: Fac = the name; Fac+15 = its length.
;; Out: Fac = the entry's address.
FindSymbol = $15E0

;; <PushValue> for a GPL program.
PushValueForGpl = $163C

;; Finds where a variable's value is, with the array element's subscripts from the program.
;;
;; In: Fac = the symbol's address; R8 = the character after the name.
;; Out: Fac+4 = the value's address, or the string's; Fac+2 = <StringMark> for a string, or 0; Fac = the address of a
;; string's pointer; Fac+6 = a string's length.
FindValue = $1670

;; Stops with the error for a string in place of a number, or the other way around.
Mismatch = $1764

;; Reads a variable's name from the program, and looks for it in the symbol table.
;;
;; In: R8 = the name's first character.
;; Out: Fac = the symbol's address; R8 = the character after the name.
ReadName = $176A

;; Assigns a value to a variable.
;;
;; In: Fac = the value; the value stack = the variable, by <FindValue>, which it takes off.
;;
;; Also: ASSGNV (TIEA81)
AssignValue = $1788

;; <GetCharacter> for a GPL program.
GetCharacterForGpl = $1868

;; Reads a byte of VDP RAM at the address in a variable, which the word after the call names.
;;
;; Out: R1 = the byte, in the high half; R3 = the address; the VDP's address = the next byte's.
ReadVdpIndirect = $187C

;; Reads a number from VDP RAM.
;;
;; In: Fac+4 = its address.
;; Out: Fac = the number.
LoadValue = $1890

;; Writes the address of a string's pointer in front of the string, or 0 for none.
;;
;; In: R1 = the string's address; R6 = the pointer's address.
SetStringOwner = $18AA

;; The return address for <ExecuteProgram>'s statements, less 2.
AfterStatement = $18C6

;; GPL's PARSE. Evaluates an expression, and goes on in GROM after the instruction's operand.
;;
;; In: CurrentToken = the token; the operand = the level, a token: it stops at the ones up to it.
;; Out: Fac = the value.
ParseForGpl = $18C8

;; GPL's CONT. Goes on with an expression after a GPL routine has evaluated a part of it.
ContinueForGpl = $1920

;; GPL's EXEC. Runs a program's statements, or the one that was typed.
;;
;; In: LinePointer = the place in the line number table, which goes down from the first line; ProgramRuns = 0 for
;; a typed statement.
ExecuteProgram = $1968

.scope ExecuteProgram

Statement = $19CE

.endscope


;; Ends a statement, which must have nothing after it.
EndStatement = $1A0C

.scope EndStatement

;; Returns to the address on the subroutine stack, in this ROM or in GROM.
Return = $1A10

.endscope


;; GPL's RTNB. Returns to the parser from a GPL routine.
ReturnForGpl = $1A1A

;; Stops at a line with a breakpoint, or for CLEAR.
LineBreakpoint = $1A20

;; Stops with the error for an incorrect statement.
SyntaxError = $1A2C

;; TI BASIC's STOP and END.
StatementStop = $1A3C

;; Has a warning shown for a number out of range, and goes on.
Warning = $1A40

;; Calls the GPL program at <BasicServices>, which returns past the word after the call.
;;
;; In: BasicError = what it wants.
CallServices = $1A4A

;; Has a line's number shown.
Trace = $1A50

;; Evaluates a number in the program.
ValueNumber = $1A5C

;; TI BASIC's GO, with TO or SUB after it.
StatementGo = $1A8E

;; TI BASIC's ON, with GOTO or GOSUB.
StatementOn = $1A92

.scope StatementOn

BadValue = $1AB0

.endscope


;; TI BASIC's GOSUB.
StatementGosub = $1AE0

;; TI BASIC's GOTO.
StatementGoto = $1AFC

;; TI BASIC's RETURN.
StatementReturn = $1B74

;; Has a function of the program evaluated.
CallFunction = $1B8E

;; Evaluates a variable.
ValueVariable = $1B94

;; TI BASIC's IF.
StatementIf = $1BB6

.scope StatementIf

LoopMark = $1BBA

.endscope


;; TI BASIC's LET, and an assignment without it.
StatementLet = $1BEA

;; TI BASIC's NEXT. A FOR has three entries on the value stack: the limit, the step, and the variable with
;; <StatementIf::LoopMark> and the line.
StatementNext = $1C14

;; The statements' routines, by the token from $80. An entry with the first bit set is a GPL routine's place in the
;; table at <GplRoutines>.
StatementTable = $1C9C

;; The routines that start a value, by the token from (, in the same way.
ValueTable = $1CE2

;; The operators' routines, by the token from =.
OperatorTable = $1D2E

;; TI BASIC's <, <= and <>.
OperatorLess = $1D3E

;; <OperatorLess>'s jumps, for =, <>, <, <=, > and >=.
ComparisonTable = $1DA8

;; Compares two strings for <OperatorLess>.
CompareStrings = $1DAE

;; TI BASIC's +.
OperatorAdd = $1DEC

;; TI BASIC's -.
OperatorSubtract = $1E18

;; TI BASIC's *.
OperatorMultiply = $1E24

;; TI BASIC's /.
OperatorDivide = $1E30

;; TI BASIC's ^, which GPL works out.
OperatorPower = $1E3C

;; Stops with an error unless the value on the value stack and the one in <Fac> are both numbers or both strings.
;;
;; Out: equal = strings.
CheckTypes = $1E4A

;; Gets the parser's registers.
;;
;; Out: R8 = the token, in the high half; R9 = the subroutine stack's address.
LoadParserState = $1E7A

;; Saves the token and the subroutine stack for GPL.
;;
;; In: R8 = the token, in the high half; R9 = the subroutine stack's address.
SaveParserState = $1E8C

;; Puts <Fac> on the value stack and evaluates what comes after an operator.
;;
;; In: R8 = the token; the byte after the call = the level, and it returns past that word.
PushAndParse = $1E9C

;; Puts <Fac> on the value stack.
;;
;; Also: VPUSH (TIEA81)
PushValue = $1EAA

.scope PushValue

MemoryFull = $1F22

.endscope


;; Takes a value off the value stack.
;;
;; Out: Fac = the value.
;;
;; Also: VPOP (TIEA81)
PopValue = $1F2E

.scope PopValue

Return = $1F76

.endscope


;; Gets the next byte of the program, from GROM or VDP RAM by <GromFlag>.
;;
;; Out: R8 = the byte, in the high half; R10 = the port to read; the status = the byte's.
GetCharacter = $1F7E

;; Takes a value off the value stack to <Arg>.
PopArgument = $1FA8

;; Gets a character of a string for <ConvertToNumber>.
;;
;; In: R6 = its address in VDP RAM.
;; Out: R8 = the character; R6 = the next one's address.
GetVdpCharacter = $1FC8

;; Gets a character of a string for <ConvertToNumber>, from GROM.
;;
;; In: R6 = its address in GROM.
;; Out: R8 = the character; R6 = the next one's address.
GetGromCharacter = $1FDA

Unused1FEA = $1FEA

;; The RAM's start, and the base of the addresses kept in a byte.
;;
;; Also: PAD (TIEA81)
Pad = $8300

;; TI BASIC: how much string space <CallServices> is to find.
StringSize = $830C

;; TI BASIC: where the value stack has to end.
ValueStackLimit = $831A

;; TI BASIC: the string space that <CallServices> found.
NewString = $831C

;; TI BASIC: an ERROR_ or REQUEST_ value for <BasicServices>, or 0, as when the program ends.
BasicError = $8322

BasicRequest = $8323

;; TI BASIC: <ValueStack> when it is empty.
ValueStackBase = $8324

;; TI BASIC: the GROM address for errors and what else GPL does for the parser.
BasicServices = $8326

;; TI BASIC: the GROM table of the statements' and functions' GPL routines.
GplRoutines = $8328

;; TI BASIC: the program's next byte.
ProgramPointer = $832C

;; TI BASIC: the line's address in the line number table.
LinePointer = $832E

;; TI BASIC: the line number table's start, whose last entry is the first line.
FirstLine = $8330

;; TI BASIC: the line number table's end.
LastLine = $8332

;; TI BASIC: the first symbol's address, or 0.
SymbolTable = $833E

;; TI BASIC: the parser's token while GPL runs.
CurrentToken = $8342

;; TI BASIC: the arrays' first subscript, 0 or 1.
OptionBase = $8343

;; TI BASIC: 0 for a statement that was typed.
ProgramRuns = $8344

;; The floating-point accumulator, and arguments of many routines.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $834A

FloatError = $8354

;; The length of the name at <Fac> in the searches.
NameLength = $8355

;; The string <ConvertToNumber> reads.
StringPointer = $8356

;; The other floating-point number.
;;
;; Also: ARG (TIEA81, TIGPL)
Arg = $835C

;; How many items <SearchGroms> has found.
DsrMatches = $836C

;; Which of a header's lists a search reads.
DsrListOffset = $836D

;; The value stack's top, in VDP RAM.
;;
;; Also: VSPTR (TIEA81, TIGPL)
ValueStack = $836E

;; The low byte of the data stack's address.
DataStack = $8372

;; The low byte of the subroutine stack's address.
SubroutineStack = $8373

;; The keyboard that <Scan> reads.
KeyboardNumber = $8374

;; A result's sign, in floating point.
FloatSign = $8375

;; The key that <Scan> found, or $FF.
KeyCode = $8375

;; A result's exponent, in floating point.
FloatExponent = $8376

JoystickY = $8376

JoystickX = $8377

;; RAND's number.
RandomByte = $8378

;; Counts the VDP's interrupts.
VdpTimer = $8379

;; How many sprites the interrupt moves.
MovingSprites = $837A

;; The VDP's status at the last interrupt.
VdpStatusCopy = $837B

;; GPL's status byte: the processor's flags and the condition.
;;
;; Also: STATUS (TIEA81, TIGPL)
GplStatus = $837C

;; The character that goes to the screen when it is written.
CharacterBuffer = $837D

ScreenRow = $837E

ScreenColumn = $837F

;; TI BASIC: $10 for TRACE.
BasicFlags = $8388

;; TI BASIC: not 0 when the program is in GROM.
GromFlag = $8389

;; The interrupt's workspace, whose registers are the variables below.
InterruptWs = $83C0

RandomSeed = $83C0

;; The four handsets' keys and joysticks, a word each: the key's place with <HANDSET_SHIFT> and
;; $40 for a key of the keyboard's right half, or $C0 for none, and the joystick's place. <TakeKey> sets the first two
;; bits of a key that it has taken, and tests the first. For SHIFT alone <ReadKeyboard> tests the whole byte.
HandsetStates = $83C2

SearchPage = $83CB

;; The sound list's address.
SoundList = $83CC

;; How many interrupts are left of the sound.
SoundTimer = $83CE

;; The peripheral or the GROM base where a search goes on.
SearchPlace = $83D0

;; The place in its list.
SearchLink = $83D2

;; What the VDP's register 1 has while the interrupt hasn't blanked the screen.
VdpRegister1 = $83D4

;; Counts up to 0, when the screen goes blank.
ScreenTimeout = $83D6

;; <Scan>'s return address.
ScanReturn = $83D8

;; The interpreter's workspace.
;;
;; Also: GPLWS (TIEA81)
GplWs = $83E0

;; Also: SOUND (TIEA81)
SoundPort = $8400

;; Also: VDPRD (TIEA81)
VdpReadData = $8800

;; Also: VDPWD (TIEA81)
VdpWriteData = $8C00

;; Also: VDPWA (TIEA81)
VdpWriteAddress = $8C02

;; Also: GRMRD (TIEA81)
GromReadData = $9800

