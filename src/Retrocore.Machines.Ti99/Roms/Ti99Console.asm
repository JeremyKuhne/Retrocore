; retrocore: style=strict
;; TI-99/4A AND TI-99/4 CONSOLE ROM ($0000-$1FFF)
;;
;; The 8K of machine code that the TMS 9900 starts in. Most of what the console does is in its three GROMs, in GPL
;; (Graphics Programming Language), and in TI BASIC's programs, so this ROM is mostly the GPL interpreter:
;;
;; - $0000 - the vectors, fixed addresses for programs in machine code, and the start.
;; - $0070 - the interpreter's loop and GPL's instructions, the keyboard scan among them.
;; - $0900 - the interrupt: sprites that move, sound lists, QUIT and the screen's timeout.
;; - $0AC0 - the search for a peripheral's or a cartridge's programs, by name, and the interpreter's tables.
;; - $0D3A - floating point, and its conversions to and from strings and integers.
;; - $1346 - the cassette's bits.
;; - $15D6 - the parts of TI BASIC that have to be fast: the symbols, the expressions, and GOTO, GOSUB, IF, LET and
;;   NEXT. The rest of TI BASIC is in GROM.
;;
;; The interpreter's workspace is <GplWs>, and nearly all of the ROM runs in it: only parts of the interrupt, of the
;; cassette's and of the debugger card's routines don't. R13 has the GROM's read data port, R14 a byte 1 and flags, and
;; R15 the VDP's write address port. The byte 1 in R14 and the port addresses make many instructions one word, and many
;; of the constants are the bytes of instructions elsewhere in the ROM, which `Name+2` stands for.
;;
;; The names are TI's where its documents give one (the Editor/Assembler manual, sections 16.2.3 to 16.5 and 24.3 to
;; 24.4.8, and the GPL Programmer's Guide), as `Also:` lines, and otherwise our own, from what the code does.
;;
;; <TI99_4> 1 gives the ROM of the TI-99/4 of 1979, with addresses of its own from the start on. It has
;; [another keyboard scan](Ti994Keyboard.asm), and remote handsets, but no debugger's card and no routine of a program's
;; own at the interrupt.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to each console's ROM.

.cpu tms9900

.ifndef TI99_4
;; 1 assembles the TI-99/4's ROM, 0 (the default) the TI-99/4A's.
TI99_4 = 0
.endif
.assert (TI99_4 = 0) | (TI99_4 = 1), "TI99_4 is 0 or 1."

.org $0000

;; A jump to the next instruction, which gives the VDP or a GROM time between two accesses.
.macro nop
    jmp  *+2
.endmacro

; The scratchpad.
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
BasicRequest = BasicError + 1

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
FloatError = Fac + 10

;; The length of the name at <Fac> in the searches.
NameLength = Fac + 11

;; The string <ConvertToNumber> reads.
StringPointer = Fac + 12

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

;; The key that <Scan> found, or $FF.
KeyCode = $8375
JoystickY = $8376
JoystickX = $8377

;; A result's sign, in floating point.
FloatSign = KeyCode

;; A result's exponent, in floating point.
FloatExponent = JoystickY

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

.if TI99_4
;; The four handsets' keys and joysticks, a word each: the key's place with <HANDSET_SHIFT> and
;; $40 for a key of the keyboard's right half, or $C0 for none, and the joystick's place. <TakeKey> sets the first two
;; bits of a key that it has taken, and tests the first. For SHIFT alone <ReadKeyboard> tests the whole byte.
HandsetStates = $83C2
.else
;; At the VDP's interrupt: $80 for no sprites, sound or QUIT, $40 no sprites, $20 no sound, $10 no QUIT.
InterruptFlags = $83C2

;; A program's own routine for the VDP's interrupt, or 0.
UserInterrupt = $83C4

;; The keyboard that <KeyboardNumber> 0 means.
KeyboardMode = $83C6
ShiftKeys = $83C7

;; The keys the last scan found.
LastKeys = $83C8
.endif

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

; Ports.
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

;; From R15.
VDP_READ_DATA = VdpReadData - VdpWriteAddress

;; From R15.
VDP_READ_STATUS = VDP_READ_DATA + 2

;; From R15.
VDP_WRITE_DATA = VdpWriteData - VdpWriteAddress

;; From R13.
GROM_WRITE_DATA = $0400

;; From R13.
GROM_WRITE_ADDRESS = $0402

;; How many sets of GROM ports a search looks at.
GROM_BASES = 16

;; From one set of ports to the next.
GROM_BASE_STEP = 4

;; GROM 7's first address.
LAST_GROM = $E000

; The TMS 9901's CRU bits: its interrupts and timer, and the cassette, from bit 0.
;; 1 for the timer, 0 for the interrupts and pins.
TIMER_MODE = 0
PERIPHERAL_INTERRUPT = 1
VDP_INTERRUPT = 2
TIMER_INTERRUPT = 3

.if TI99_4
;; 0 when a remote handset has something to send.
HANDSET_INTERRUPT = 26

;; From <KEY_ROWS>: changes with each four bits from a remote handset, starting at 1.
HANDSET_READY = 14

;; From <KEY_ROWS>: the console's answer to <HANDSET_READY>.
HANDSET_TAKEN = 13
.endif

.if TI99_4 = 0
;; From the CRU's base 0: the key row that the ALPHA LOCK key is in.
ALPHA_LOCK_INPUT = 7
.endif

;; From the CRU's base 0: the interrupt mask of an input with nothing on it, or on the TI-99/4 the remote handsets'.
INTERRUPT_12 = 12

.if TI99_4 = 0
;; The output that reads the ALPHA LOCK key.
ALPHA_LOCK = 21
.endif

TAPE_INPUT = 27

;; The CRU base of the outputs that choose a key column.
KEY_SELECT = 18 * 2

;; The CRU base of the key rows' inputs.
KEY_ROWS = 3 * 2

;; Half a bit, in 64 of the console's 3 MHz clocks, and the bit that sets the timer.
TAPE_WRITE_TIMER = (17 << 1) + 1

;; The first guess at five eighths of a bit.
TAPE_READ_TIMER = (21 << 1) + 1

; The peripherals' CRU bases and ROMs.
PERIPHERALS = $1000
PERIPHERALS_END = $2000
PERIPHERAL_ROM = $4000

;; The 99/4 Debugger's card, where the TI-99/4A's XOP 0 and the opcodes GPL doesn't have go.
DEBUGGER_CARD = $1B00

; The VDP's addresses and registers.
;; An address to write to.
VDP_WRITE = $4000

;; A register to write to.
VDP_REGISTER = $8000
VDP_REGISTER_1 = $8100
VDP_REGISTER_7 = $8700

;; Register 1's bit for 16K of RAM, in a high byte.
VDP_16K = $8000

;; Register 1's bit for a screen that isn't blank.
VDP_DISPLAY = $40

;; Register 1's bit for interrupts.
VDP_INTERRUPTS = $20
SCREEN_COLUMNS = 32
SCREEN_SIZE = 24 * SCREEN_COLUMNS
SPRITE_ATTRIBUTES = $0300
SPRITE_MOTION = $0780
MULTICOLOR_PATTERNS = $0800

; GPL.
;; The GROM address where the console's GPL program starts.
GPL_START = $0020

;; The bits of an address inside a GROM.
GROM_ADDRESS = $1FFF

;; The bits that choose the GROM.
GROM_NUMBER = $E000

;; <GplStatus>' condition bit.
STATUS_CONDITION = $20

;; The address in a two-byte operand.
OPERAND_ADDRESS = $0FFF

;; From here on, an operand has another byte of address.
OPERAND_EXTENDED = $0F00

;; FMT's instruction to end it or a loop, without its first bits.
FORMAT_END = $1B

;; FMT's instruction for the characters' offset from memory.
FORMAT_OFFSET_IN_MEMORY = $1D

;; R14's flag for a sound list in VDP RAM.
SOUND_IN_VDP = 1

;; LDCR *R2,0, whose count the routine puts in.
LDCR_INDIRECT_R2 = $3012
RANDOM_FACTOR = $6FE5
RANDOM_STEP = $7AB9

.if TI99_4
; The keyboard scan's tables in GROM 0.
;; A key's place in its half, with $40 for the right one, by eight times its column plus its row, the last row first.
GROM_KEY_PLACES = $175C

;; A key's code, by its place, $20 with SHIFT and $40 for the right half.
GROM_KEYS = $1785

;; The matrix' column for joystick 1; the next one is joystick 2's.
JOYSTICK_COLUMN = 5

;; SHIFT's row, in column 0 as <Scan> reads it.
SHIFT_KEY = $1000

;; The Q key's place in the left half, and Y's in the right one, which a joystick's button stands for.
FIRE_PLACE = 2

;; SHIFT in the first byte of the <HandsetStates>.
HANDSET_SHIFT = $20

;; In the same byte: <TakeKey> sets it with $80 for a key that it has taken. Only <ReadKeyboard>'s test for SHIFT alone
;; depends on it.
HANDSET_REPORTED = $40

;; For the right one of two handsets, in what <TakeKey> gives.
RIGHT_HANDSET = $40

;; SHIFT's own place in the left half, with <HANDSET_SHIFT>: no other key is down there.
SHIFT_ALONE = $24

;; R14's flag for remote handsets, whose keys are in the first two <HandsetStates>.
REMOTE_HANDSETS = 4
.else
;; The Y and X of a joystick, in GROM 0, by twice its four directions' bits.
GROM_JOYSTICKS = $16E0

; The keyboard scan's tables in GROM 0, by eight times the key's column plus its row.
GROM_KEYS = $1700
GROM_KEYS_SHIFT = $1730
GROM_KEYS_FUNCTION = $1760
GROM_KEYS_CONTROL = $1790
GROM_KEYS_SPLIT = $17C0

;; The rows of the first column that aren't shift keys: =, space and ENTER.
UNSHIFTED_KEYS = $0F00

;; The rows to leave out for the left half.
LEFT_KEYS = $0FFF

;; The rows to leave out for the right half.
RIGHT_KEYS = $F0FF

;; The Q key's place, which joystick 1's fire button stands for.
FIRE_KEY_1 = $29

;; The Y key's place, which joystick 2's fire button stands for.
FIRE_KEY_2 = $25
DEBOUNCE_COUNT = 1250
.endif

; TI BASIC's tokens.
TOKEN_ELSE = $81
TOKEN_GO = $85
TOKEN_GOTO = $86
TOKEN_GOSUB = $87
TOKEN_SUB = $A1
TOKEN_DISPLAY = $A2
TOKEN_THEN = $B0
TOKEN_TO = $B1
TOKEN_COMMA = $B3
TOKEN_RIGHT_PARENTHESIS = $B6
TOKEN_LEFT_PARENTHESIS = $B7
TOKEN_CONCATENATE = $B8
TOKEN_EQUAL = $BE
TOKEN_GREATER = $C0
TOKEN_SUBTRACT = $C2
TOKEN_DIVIDE = $C4
TOKEN_POWER = $C5
TOKEN_LINE_NUMBER = $C9

; <BasicError>'s values: what the parser wants from GPL, and the errors that stop a program.
REQUEST_BREAK = 1

;; To show the number of the program's line.
REQUEST_TRACE = 2

;; To show the warning for a number out of range.
REQUEST_WARNING = 4

;; The operator ^.
REQUEST_POWER = 5

;; A function of the program.
REQUEST_FUNCTION = 6

;; <StringSize> bytes for a string.
REQUEST_STRING_SPACE = 7
REQUEST_CONCATENATE = 8

;; Room for the value stack.
REQUEST_VALUE_STACK = 9
ERROR_INCORRECT_STATEMENT = $0003
ERROR_MEMORY_FULL = $0103
ERROR_BAD_VALUE = $0203
ERROR_BAD_LINE_NUMBER = $0303
ERROR_CANT_DO_THAT = $0403
ERROR_BAD_SUBSCRIPT = $0503
ERROR_STRING_NUMBER_MISMATCH = $0603

;; In place of a string variable's address, for a string without one.
TEMPORARY_STRING = $001C

;; As far as the parser fills the subroutine stack.
PARSER_STACK_END = $83BA

;; The RESET vector: the workspace and <PowerUp>.
ResetVector:
    .dbyt GplWs
    .dbyt PowerUp

;; The level 1 interrupt's vector: the 9901's interrupts, the VDP's among them.
VdpInterruptVector:
    .dbyt InterruptWs
.if TI99_4
    .dbyt Interrupt::Start
.else
    .dbyt Interrupt
.endif

;; The level 2 interrupt's vector. The console's 9901 gives level 1 only, and this address is inside <Interrupt>.
Level2Vector:
    .dbyt InterruptWs
    .dbyt Interrupt::SetTimeoutRegister

;; The byte that starts a cartridge's or a peripheral's header, in the word's second half.
HeaderByte:
    .byte $30
    .byte $AA                               ; the mark

;; The keyboard scan's fixed address, for programs in machine code: see <Scan>.
;;
;; Also: SCAN (TIEA81)
.proc ScanEntry
    b    @Scan
.endproc

.if TI99_4 = 0
;; 8, the constant the ROM's other routines read; its first byte is 0 and its second <GplStatus>' overflow bit.
Eight:
    .dbyt 8

;; Turns the last peripheral's DSR ROM off and goes on with the GPL instruction whose opcode is in R9.
.proc EndDsr
    sbz  0
    b    @Interpreter::Decode
.endproc

;; Turns the last peripheral's DSR ROM off and goes on with the next GPL instruction.
.proc NextAfterDsr
    sbz  0
    b    @Interpreter::Fetch
.endproc

;; The CLEAR key test's fixed address: see <TestClear>.
.proc ClearKeyEntry
    b    @TestClear
.endproc
.endif

;; Starts the console: the registers GPL keeps (on the TI-99/4 only R13, as GROM 0 sets the others), then the GPL
;; program at <GPL_START> in GROM 0.
;;
;; It is where GPL's EXIT and QUIT go as well.
.proc PowerUp
    li   R13, GromReadData
.if TI99_4 = 0
    li   R14, $0100                 ; a byte 1, and no flags
    li   R15, VdpWriteAddress
.endif

    LoadStart:
    li   R0, GPL_START
.if TI99_4
    jmp  StartGpl
.else
    jmp  Interpreter
.endif
.endproc

.if TI99_4
;; GPL's B: goes to any GROM address.
.proc OpBranch
    movb *R13, R6
    nop
    movb *R13, @GplWs+13
    jmp  Interpreter::GoTo
.endproc
.else
;; The bit of a key column that FCTN pulls in column 0, and 4 in column 3.
FunctionKeyMask:
    .dbyt $1000

;; Turns off the card at <DEBUGGER_CARD> and returns to what XOP 0 interrupted.
.proc EndDebuggerCard
    sbz  0
    lwpi $280A
    rtwp
.endproc

;; The XOP instruction's vectors, for XOP 0, 1 and 2. The first is a card's at <DEBUGGER_CARD>, the second is in
;; the RAM at $FFD8, and the third's workspace and program are in the scratchpad.
XopVectors:
    .dbyt $280A, EnterDebuggerCard
    .dbyt $FFD8, $FFF8
    .dbyt $83A0, Pad

;; The bits of key column 0 that FCTN and = pull: QUIT's, pressed together.
QuitKeysMask:
    .dbyt $1100
.endif

;; GPL's SWGR: goes to another GROM base, with the one in use kept on the subroutine stack.
;;
;; In: R0 = the address in the new base; R2 = the new base's GROM read data port.
.proc OpSwitchGrom
    bl   @OpCall::PushGromAddress
    bl   @OpCall::PushGromAddress
    mov  R13, @Pad(R4)
    mov  R2, R13
.endproc

.if TI99_4
;; Starts GPL at an address in GROM.
;;
;; In: R0 = the address; R13 = the GROM read data port.
.proc StartGpl
    ; A dummy read, which makes the GROM take its address
    movb *R13, R4
    mov  R0, R6
    jmp  Interpreter::GoTo
.endproc

;; GPL's BS: goes to an address in the same GROM when the condition is set, and clears the condition.
.proc OpBranchOnSet
    movb @GplStatus, R4
    sla  R4, 2
    jlt  OpBranchOnReset::Taken

    NotTaken:
    movb *R13, R4
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's BR: goes to an address in the same GROM when the condition is clear, and clears the condition.
.proc OpBranchOnReset
    movb @GplStatus, R4
    sla  R4, 2
    jlt  OpBranchOnSet::NotTaken

    Taken:
    movb *R13, @GplWs+19

    SplitAddress:
    andi R9, GROM_ADDRESS
    movb @ResetVector+2(R13), R6
    andi R6, GROM_NUMBER
    soc  R9, R6
.endproc
.endif

;; The GPL interpreter. It reads a GPL instruction from GROM, whose address counter steps itself, and goes to the
;; routine for its opcode. The routines come back to one of the labels here.
;;
;; The registers through all of it: R13 = the GROM read data port, R14 = a byte 1 and the flags in the low byte,
;; R15 = the VDP write address port. The CPU takes interrupts only between two GPL instructions,
;; but in EXEC, between two of TI BASIC's lines, and in the cassette's routines.
.proc Interpreter
.if TI99_4 = 0
    ; A dummy read, which makes the GROM take its address
    movb *R13, R4
    mov  R0, R6
.endif

    ;; Goes on at the GROM address in R6.
    GoTo:
    movb R6, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+13, @GROM_WRITE_ADDRESS(R13)

    ;; Clears the condition bit and goes on.
    ClearCondition:
    szcb @OpBranchOnReset+1, @GplStatus; $20

    ;; Goes on with the next GPL instruction, after letting an interrupt in.
    Next:
    limi 2

    InterruptsOff:
    limi 0

    Fetch:
    movb *R13, R9

    ;; Goes on with the opcode in R9, with the status its bits set.
    Decode:
    jlt  General

    ; A format instruction: its top bits choose one of four routines
    movb R9, R4
    srl  R4, 12
    mov  @FormatTable(R4), R5
    b    *R5

    General:
    ; An instruction with operands: R5 is not 0 when they are words
    clr  R4
    mov  R9, R5
    andi R5, $0100
    bl   @ByteOperand::Operand

    ; The destination: R3 its address, R2 its value, R4's first byte not 0 when it is in VDP RAM
    swpb R4
    mov  R1, R3
    mov  R0, R2
    ci   R9, $A000
    jl   OneOperand

    ; The source: an immediate, whose second byte <ByteOperand::GetRest> reads from GROM as well
.if TI99_4
    coc  @HandsetKeys+11, R9        ; $0200
.else
    coc  @PowerUp::LoadStart, R9    ; $0200
.endif
    jne  GeneralSource
    mov  R13, R1
    movb *R1, R0
    dec  R1
    bl   @ByteOperand::GetRest
    jmp  TwoOperands

    OneOperand:
    mov  R9, R8
    srl  R8, 8
    seto R0
    mov  @OneOperandTable - $80(R8), R8
    b    *R8

    GeneralSource:
    bl   @ByteOperand::Operand

    TwoOperands:
    mov  R9, R8
    srl  R8, 9
    mov  @TwoOperandTable - $50(R8), R8
    c    R2, R0
    b    *R8
.endproc

;; GPL's CGE: sets the condition when the destination is not less than the source, as signed numbers.
.proc OpCompareGreaterOrEqual
    jlt  Interpreter::ClearCondition

    ;; Sets the condition bit and goes on.
    SetCondition:
    socb @OpBranchOnReset+1, @GplStatus; $20
    jmp  Interpreter::Next
.endproc

;; GPL's CH: sets the condition when the destination is higher than the source, as unsigned numbers.
.proc OpCompareHigh
    jh   OpCompareGreaterOrEqual::SetCondition
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's CHE: sets the condition when the destination is not lower than the source, as unsigned numbers.
.proc OpCompareHighOrEqual
    jhe  OpCompareGreaterOrEqual::SetCondition
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's CGT: sets the condition when the destination is greater than the source, as signed numbers.
.proc OpCompareGreater
    jgt  OpCompareGreaterOrEqual::SetCondition
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's CLOG: sets the condition when the source and destination have no bit in common.
.proc OpCompareLogical
    inv  R0
    szc  R0, R2
    jeq  OpCompareGreaterOrEqual::SetCondition
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's CZ: sets the status from the destination, and so the condition when it is 0.
.proc OpCompareZero
    mov  R2, R2

    ;; Copies the processor's status to GPL's: the comparison's, for GPL's CEQ.
    SetStatus:
    stst R4
    movb R4, @GplStatus
    jmp  Interpreter::Next
.endproc

;; GPL's H, GT, CARRY and OVF: sets the condition to a bit of the GPL status.
;;
;; In: R9 = twice the opcode, whose low three bits say which bit.
.proc OpTestStatus
    mov  R9, R0
    sla  R0, 12
    srl  R0, 13
    movb @GplStatus, R5
    sla  R5, 0
    joc  OpCompareGreaterOrEqual::SetCondition
    jmp  Interpreter::ClearCondition
.endproc

.if TI99_4 = 0
;; GPL's B: goes to any GROM address.
.proc OpBranch
    movb *R13, R6
    nop
    movb *R13, @GplWs+13
    jmp  Interpreter::GoTo
.endproc

;; GPL's BS: goes to an address in the same GROM when the condition is set, and clears the condition.
.proc OpBranchOnSet
    movb @GplStatus, R4
    sla  R4, 2
    jlt  OpBranchOnReset::Taken

    NotTaken:
    movb *R13, R4
    jmp  Interpreter::ClearCondition
.endproc

;; GPL's BR: goes to an address in the same GROM when the condition is clear, and clears the condition.
.proc OpBranchOnReset
    movb @GplStatus, R4
    sla  R4, 2
    jlt  OpBranchOnSet::NotTaken

    Taken:
    movb *R13, @GplWs+19

    SplitAddress:
    andi R9, GROM_ADDRESS
    movb @ResetVector+2(R13), R6
    andi R6, GROM_NUMBER
    soc  R9, R6
    jmp  Interpreter::GoTo
.endproc
.endif

;; GPL's ABS.
.proc OpAbsolute
    abs  R2
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's NEG.
.proc OpNegate
    neg  R2
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's CLR.
.proc OpClear
    seto R2
.endproc

;; GPL's INV.
.proc OpInvert
    inv  R2
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's FETCH: reads a byte that follows the CALL of the subroutine it is in, and steps the return address past it.
.proc OpFetch
.if TI99_4
    mov  R4, R5
.else
    mov  R4, R6
.endif
    bl   @OpCall::PushGromAddress
    dect R4
    bl   @OpReturn::ReadNext
    movb *R13, R2
    sra  R2, 8
    inc  @Pad(R4)
    inct R4
    bl   @OpReturn::SetGromAddress
.if TI99_4
    mov  R5, R4
.else
    mov  R6, R4
.endif
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's CASE: skips as many two-byte branches as the operand says.
.proc OpCase
    dec  R2
    jnc  Interpreter::ClearCondition
    movb *R13, R5
.if TI99_4 = 0
    nop
.endif
    movb *R13, R5
    jmp  OpCase
.endproc

;; GPL's PUSH: puts a byte on the data stack.
.proc OpPush
    ab   R14, @DataStack
    movb @DataStack, R6
    srl  R6, 8
    movb @GplWs+5, @Pad(R6)
.if TI99_4
    jmp  Interpreter::Next
.else
    b    @Interpreter::Next
.endif
.endproc

;; GPL's DECT. This and the entries after it get what they add from the $FFFF that R0 has for one operand.
.proc OpDecrementByTwo
    srl  R0, 14
.endproc

;; GPL's INCT.
.proc OpIncrementByTwo
    dec  R0
.endproc

;; GPL's SUB, and its INC.
.proc OpSubtract
    neg  R0
.endproc

;; GPL's ADD, and its DEC.
.proc OpAdd
    movb R5, R5
    jeq  StoreResult
    a    R0, R2
    jmp  StoreResult::SaveStatus
.endproc

;; GPL's AND.
.proc OpAnd
    inv  R0
    szc  R0, R2
    jmp  StoreResult::SaveStatus
.endproc

;; GPL's OR.
.proc OpOr
    soc  R0, R2
    jmp  StoreResult::SaveStatus
.endproc

;; GPL's XOR.
.proc OpExclusiveOr
    xor  R0, R2
    jmp  StoreResult::SaveStatus
.endproc

;; GPL's ST.
.proc OpStore
    mov  R0, R2
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's EX.
.proc OpExchange
    mov  R2, R9
    mov  R0, R2
    bl   @StoreResult::Store
    swpb R4
    mov  R1, R3
    jmp  OpMultiply::StoreSecond
.endproc

;; GPL's SRA.
.proc OpShiftRightArithmetic
    sra  R2, 0
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's SLL.
.proc OpShiftLeft
    sla  R2, 0
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's SRL.
.proc OpShiftRight
    movb R5, R5
    jne  Shift
    sb   R2, R2

    Shift:
    srl  R2, 0
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's SRC: a byte turns within itself, as it is copied to both halves first.
.proc OpRotate
    movb R5, R5
    jne  Shift
    movb @GplWs+5, R2

    Shift:
    src  R2, 0
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's MUL: the product, twice the operands' size, goes to the destination and what follows it.
;;
;; A byte source of $80 or more is taken as negative, though the instruction is unsigned: the product's high byte
;; then has the destination subtracted from it.
.proc OpMultiply
    mov  R2, R8
    movb R5, R5
    jne  Multiply
    sb   R8, R8

    Multiply:
    mpy  R0, R8
    movb R5, R5
    jne  StoreTwo
    movb R9, @GplWs+17

    ;; Stores the low bytes or words of R8, then of R9, one after the other.
    StoreTwo:
    mov  R8, R2
    bl   @StoreResult::Store

    StoreSecond:
    mov  R9, R2
    jmp  StoreResult::StoreAndNext
.endproc

;; GPL's DIV: divides the destination, twice the operands' size, and stores the quotient, then the remainder.
;;
;; It sets the overflow bit when the quotient doesn't fit a word. A byte's quotient over $FF loses its high byte
;; without setting it. A byte divisor of $80 or more is taken as $FF80 or more, and a
;; byte's dividend of $8000 or more always overflows. The status' other bits are lost.
.proc OpDivide
    movb R5, @GplStatus
    mov  R2, R8
    mov  R0, R2
    mov  R3, R1

    ; The dividend's second half follows the first
    inc  R1
    movb R5, R5
    jeq  ReadSecond
    inc  R1

    ReadSecond:
    movb R4, R4
    jeq  InPad
    bl   @ByteOperand::GetVdpValue
    jmp  Divide

    InPad:
    bl   @ByteOperand::GetValue

    Divide:
    mov  R0, R9
    movb R5, R5
    jne  DivideWord
    movb @GplWs+17, R9
    sra  R8, 8

    DivideWord:
    div  R2, R8
    jno  OpMultiply::StoreTwo
.if TI99_4
    socb @HandsetKeys+9, @GplStatus ; $08
.else
    socb @Eight+1, @GplStatus       ; $08
.endif
    jmp  OpMultiply::StoreTwo
.endproc

;; The arithmetic instructions' end: the addition of bytes, the status, and the destination.
.proc StoreResult
    ab   @GplWs+1, @GplWs+5

    ;; Copies the processor's status to GPL's, then stores.
    SaveStatus:
    stst R11
    movb R11, @GplStatus

    ;; Stores the destination, then goes on with the next instruction.
    StoreAndNext:
    li   R11, Interpreter::Next

    ;; Stores a byte or a word, and steps R3 past it.
    ;;
    ;; In: R2 = the value; R3 = the address; R4 = not 0 in its first byte for VDP RAM; R5 = the same for a word.
    ;; Out: R3 = the address after it, with <VDP_WRITE> in it for VDP RAM.
    Store:
    movb R4, R4
    jeq  ToPad
    movb @GplWs+7, *R15
    ori  R3, VDP_WRITE
    movb R3, *R15
    movb R5, R5
    jeq  LowByte
    movb R2, @VDP_WRITE_DATA(R15)
    inc  R3

    LowByte:
    movb @GplWs+5, @VDP_WRITE_DATA(R15)
    inc  R3

    Return:
    b    *R11

    ToPad:
    movb R5, R5
    jeq  PadLowByte
    movb R2, *R3+

    PadLowByte:
    swpb R2
    movb R2, *R3+

    ; A byte stored in the character buffer goes to the screen
    ci   R3, ScreenRow
    jne  Return
    mov  R11, R6
    bl   @ScreenAddress

    ScreenWritten:
    movb R2, @VDP_WRITE_DATA(R15)
    b    *R6
.endproc

;; Chooses the routine for the opcodes $00-$1F, which have operands of their own.
.proc OpFormat0
    sla  R9, 3
    srl  R9, 10
    mov  @Format0Table(R9), R4
    b    *R4
.endproc

;; GPL's RAND: a random number from 0 to the byte that follows, in <RandomByte>, and the next <RandomSeed>.
.proc OpRandom
    li   R4, RANDOM_FACTOR
    mpy  @RandomSeed, R4
    ai   R5, RANDOM_STEP
    mov  R5, @RandomSeed
    movb *R13, R6
    srl  R6, 8
    inc  R6
    clr  R4
    swpb R5
    div  R6, R4
    movb @GplWs+11, @RandomByte
    jmp  OpBackground::Done
.endproc

;; GPL's BACK: the backdrop's color, in the VDP's register 7.
.proc OpBackground
    li   R7, VDP_REGISTER_7
    movb *R13, @GplWs+15
    bl   @ScreenAddress::SendAddress

    Done:
    b    @Interpreter::Next
.endproc

;; GPL's SCAN: reads the keyboard with <Scan>.
.proc OpScan
    li   R11, Interpreter::Next
.endproc

.if TI99_4
.include "Ti994Keyboard.asm"
.else
;; Reads the keyboard, and a joystick with a split keyboard.
;;
;; In: KeyboardNumber = 0 for the last keyboard chosen, 1 or 2 for the left or right half and its joystick, 3 for
;; the TI-99/4's keyboard, 4 for Pascal's or 5 for BASIC's; the last three are kept and set the number to 0.
;; Out: KeyCode = the key or $FF; JoystickY = the joystick, with a half keyboard; JoystickX = the same; GplStatus = the
;; condition bit for a new key.
.proc Scan
    mov  R11, @ScanReturn
    bl   @OpCall::PushGromAddress

    ; Alpha Lock's line off, as it shares the joysticks' up
    clr  R12
    sbo  ALPHA_LOCK

    ; Which keys count, by the keyboard
    movb @KeyboardNumber, R5
    srl  R5, 8
    mov  R5, R6
    jeq  WholeKeyboard

    LoadLeftKeys:
    li   R0, LEFT_KEYS
    dec  R6
    jeq  HalfKeyboard
    li   R0, RIGHT_KEYS
    dec  R6
    jeq  HalfKeyboard
    dec  R6
    c    R6, @Interpreter::Next+2   ; $0002
    jh   NoKey
    movb R6, @KeyboardNumber
    swpb R6
    movb R6, @KeyboardMode
    clr  R5

    WholeKeyboard:
    clr  R0
    clr  R6
    jmp  ScanColumns
    .byte FIRE_KEY_1, FIRE_KEY_2

    HalfKeyboard:
    ; A half keyboard: its joystick first, whose fire button stands for a key
    li   R12, KEY_SELECT
    ldcr @JoystickColumns-1(R5), 3  ; columns 6 and 7
    li   R12, KEY_ROWS
    clr  R3
    seto R4
    stcr R4, 5
    srl  R4, 9
    joc  Directions
    movb @WholeKeyboard+5(R5), @GplWs+7

    Directions:
    ; The directions choose the Y and X in GROM
    sla  R4, 1
    ai   R4, GROM_JOYSTICKS
    movb R4, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+9, @GROM_WRITE_ADDRESS(R13)
    nop
    movb *R13, @JoystickY
    movb *R13, @JoystickX
    mov  R3, R3
    jne  KeyFound

    ScanColumns:
    ; The six columns, from the last to the first, which has the shift keys
    li   R1, 5
    clr  R2
    clr  R7

    NextColumn:
    li   R12, KEY_SELECT
    swpb R1
    ldcr R1, 3
    swpb R1
    li   R12, KEY_ROWS
    seto R4
    stcr R4, 8
    inv  R4
    mov  R1, R1
    jne  MaskKeys
    movb R4, R7

    ; the first column's space, ENTER and =, without the shift keys
    andi R4, UNSHIFTED_KEYS

    MaskKeys:
    szc  R0, R4
    jeq  ColumnDone
    mov  R1, R1
    jne  KeyDown
    mov  R5, R5
    jne  ColumnDone

    KeyDown:
    mov  R2, R2
    jne  ColumnDone

    ; The first key found: its number is eight times its column, and its row
    seto R2
    mov  R1, R3
    sla  R3, 3
    dec  R3

    NextRow:
    inc  R3
    sla  R4, 1
    jnc  NextRow

    ; Of the columns left, only the first matters now, for the shift keys
    mov  R1, R1
    jeq  ColumnDone

    LoadOne:
    li   R1, 1

    ColumnDone:
    dec  R1
    joc  NextColumn
    mov  R2, R2
    jne  KeyFound

    NoKey:
    ; Nothing is down: the same for every half that the whole keyboard has
    clr  R6
    movb R6, @ShiftKeys
    seto R0
    cb   R0, @LastKeys(R5)
    jeq  ForgetKeys
    bl   @Debounce

    ForgetKeys:
    movb R0, @LastKeys
    movb R0, @LastKeys(R5)
    mov  R5, R5
    jne  Finish
    movb R0, @LastKeys+1
    movb R0, @LastKeys+2
    jmp  Finish

    KeyFound:
    cb   @GplWs+7, @LastKeys(R5)
    jeq  Translate

    LoadCondition:
    ; A key that wasn't down at the last scan
    li   R6, STATUS_CONDITION << 8
    bl   @Debounce
    movb @GplWs+7, @LastKeys
    movb @GplWs+7, @LastKeys(R5)
    mov  R5, R5
    jne  KeepShift

    ; The whole keyboard's key is its half's last key as well
    mov  R3, R12
    ai   R12, $FFF8
    jlt  KeepShift
    li   R1, 2
    srl  R12, 3
    joc  KeepHalfKey
    dec  R1

    KeepHalfKey:
    movb @GplWs+7, @LastKeys(R1)

    KeepShift:
    movb R7, @ShiftKeys

    Translate:
    ; The table of codes in GROM: split, or by CTRL, FCTN and SHIFT, in that order
    movb @ShiftKeys, R7
    li   R1, GROM_KEYS_SPLIT
    mov  R5, R5
    jne  ReadCode
    li   R1, GROM_KEYS_CONTROL
    sla  R7, 2
    joc  ReadCode
    li   R1, GROM_KEYS_FUNCTION
    srl  R7, 15
    joc  ReadCode
    li   R1, GROM_KEYS_SHIFT

    JoystickColumns:
    dec  R7
    jeq  ReadCode
    li   R1, GROM_KEYS

    ReadCode:
    a    R3, R1
    movb R1, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R13)
    nop
    movb *R13, R0
    mov  R5, R5
    jne  Finish

    ; The keyboard's own rules, for the whole keyboard
    movb @KeyboardMode, @GplWs+7
    bl   @InRange
    .byte "az"
    jne  KeyboardRules

    ; A lowercase letter becomes a capital on the TI-99/4's keyboard, and with Alpha Lock on the others
    clr  R12
    mov  R3, R3
    jeq  Capital
    sbz  ALPHA_LOCK
    src  R12, 14
    tb   ALPHA_LOCK_INPUT
    jeq  AlphaLockOff

    Capital:
    sb   @LoadCondition+2, R0       ; $20

    AlphaLockOff:
    sbo  ALPHA_LOCK

    KeyboardRules:
    mov  R3, R3
    jne  NotTi994

    ; The TI-99/4's keyboard has no control codes but ENTER's and FCTN's, and nothing after _
    bl   @InRange
    .byte $10, $1F
    jeq  NoKey
    cb   R0, @OpFormat::SetRowOrColumn+3; $5F
    jh   NoKey

    NotTi994:
    dec  R3
    jne  Finish

    ; Pascal's: FCTN's codes $01-$0F go up to $81-$8F, but ENTER, and CTRL's $80-$9F down to $00-$1F
    cb   R0, @PowerUp+1             ; $0D
    jeq  Finish
    cb   R0, @LoadLeftKeys+2        ; $0F
    jh   PascalControl
    socb @LowerControl, R0          ; $80
    jmp  Finish

    PascalControl:
    bl   @InRange

    LowerControl:
    .byte $80, $9F
    jne  Finish
    szcb @LowerControl, R0          ; $80

    Finish:
    movb R0, @KeyCode
    bl   @OpReturn::PopGromAddress
    movb R6, @GplStatus
    jeq  Return

    ; A new key shows the screen again, and starts its time over
    movb @VdpRegister1, *R15
    clr  @ScreenTimeout
    movb @SearchGroms::ReadLink+1, *R15; $81

    Return:
    mov  @ScanReturn, R11
    b    *R11
.endproc

;; Waits about 8 ms for a key's contacts to settle.
.proc Debounce
    li   R12, DEBOUNCE_COUNT

    Wait:
    dec  R12
    jne  Wait
    b    *R11
.endproc

;; Tests whether a byte is in a range, which the two bytes after the call give.
;;
;; In: R0 = the byte.
;; Out: equal = set when it is in the range.
.proc InRange
    mov  *R11+, R12
    cb   R0, R12
    jl   Return
    cb   R0, @$83F9
    jh   Return
    cb   R0, R0

    Return:
    b    *R11
.endproc

;; Tests whether FCTN and 4, CLEAR, are down.
;;
;; Out: equal = set when they are.
.proc TestClear
    li   R12, KEY_SELECT
    ldcr @Eight, 3                  ; column 0, which has FCTN
    src  R12, 7
    li   R12, KEY_ROWS
    stcr R12, 8
    czc  @FunctionKeyMask, R12
    jne  Return
    li   R12, KEY_SELECT
    ldcr @Interpreter::InterruptsOff, 3; column 3, which has 4
    src  R12, 7
    li   R12, KEY_ROWS
    stcr R12, 8
    czc  @FunctionKeyMask, R12

    Return:
    b    *R11
.endproc
.endif

;; GPL's FMT: writes the screen as the instructions of its own that follow say, until its end.
;;
;; The registers through it: R3 = what is added to each character, R7 = the place on the screen, R8 = the count, as
;; its complement, R9 = how many loops it is in, R12 = <SubroutineStack>.
.proc OpFormat
    clr  R9
    clr  R3
    bl   @ScreenAddress

    NextFormat:
    movb *R13, R8
    li   R12, SubroutineStack
    mov  R8, R5
    sla  R8, 3
    srl  R8, 11
    inv  R8
    srl  R5, 12
    mov  @FormatInstructionTable(R5), R5
    li   R2, Characters
    seto R4
    b    *R5

    ;; VCHA: a character repeated down.
    VerticalRepeat:
    sla  R4, 5

    ;; HCHA: a character repeated to the right.
    HorizontalRepeat:
    c    *R2+, *R2+                 ; skips reading the next character
    jmp  Characters

    ;; VTEX: characters that follow, down.
    VerticalText:
    sla  R4, 5

    ;; HTEX: characters that follow, to the right.
    Characters:
    movb *R13, R6

    PutCharacter:
    a    R3, R6

    Repeat:
    movb R6, @VDP_WRITE_DATA(R15)

    ; The next place; one off the screen's end goes on at its start
    s    R4, R7
    ci   R7, SCREEN_SIZE + SCREEN_COLUMNS
    jhe  SetPlace

    CheckEnd:
    ci   R7, SCREEN_SIZE
    jl   SetPlace
    ai   R7, -SCREEN_SIZE

    SetPlace:
    bl   @EndOpFormat::SetRowAndColumn
    bl   @ScreenAddress
    inc  R8
    jeq  NextFormat
    b    *R2

    ;; VMOV: rows down.
    MoveDown:
    sla  R8, 5

    ;; HMOV: columns to the right.
    MoveRight:
    s    R8, R7
    seto R8
    jmp  CheckEnd

    ;; RPTB: its count goes on the subroutine stack.
    StartLoop:
    inc  R9
    inct *R12
    movb *R12, R6
    srl  R6, 8
    movb @GplWs+17, @Pad(R6)
    jmp  NextFormat

    LoopDone:
    dect *R12
    dec  R9
    jmp  NextFormat

    ;; FEND: the end of a loop, which goes back to the address that follows while it has turns left; else of FMT.
    EndLoop:
    mov  R9, R9
    jeq  EndOpFormat
    movb *R13, R4
    movb *R12, R6
    movb *R13, R5
    srl  R6, 8
    ab   R14, @Pad(R6)
    jeq  LoopDone
    movb R4, @GROM_WRITE_ADDRESS(R13)
    movb R5, @GROM_WRITE_ADDRESS(R13)
    jmp  NextFormat

    Others:
    ci   R8, ~FORMAT_END
    jeq  EndLoop
    jgt  Text

    ; An offset for the characters, from memory or GROM, or the row or column
    mov  R13, R1
    ci   R8, ~FORMAT_OFFSET_IN_MEMORY
    jeq  OffsetFromMemory
    jgt  OffsetFromGrom
    bl   @EndOpFormat::SetRowAndColumn
    neg  R8

    SetRowOrColumn:
    ; $1F for the row or $20 for the column
    movb *R13, @ScreenRow - $1F(R8)
    bl   @ScreenAddress
    jmp  NextFormat

    OffsetFromMemory:
    bl   @ByteOperand

    OffsetFromGrom:
    movb *R1, R3
    jmp  NextFormat

    ;; HSTR: characters from memory, to the right.
    Text:
    bl   @ByteOperand
    li   R2, TextCharacter

    TextCharacter:
    movb *R1+, R6
    jmp  PutCharacter
.endproc

;; GPL's ALL: fills the screen with a character.
.proc OpAll
    movb *R13, R5
    bl   @ScreenAddress::ScreenStart
    li   R7, SCREEN_SIZE

    Fill:
    movb R5, @VDP_WRITE_DATA(R15)
    dec  R7
    jne  Fill
.endproc

;; The end of FMT and ALL: keeps the place in <ScreenRow> and <ScreenColumn>, and goes on.
.proc EndOpFormat
    li   R11, Interpreter::Next

    ;; In: R7 = a place on the screen.
    ;; Out: ScreenRow = its row; ScreenColumn = its column.
    SetRowAndColumn:
    sla  R7, 3
    movb R7, @ScreenRow
    sla  R7, 8
    srl  R7, 3
    movb R7, @ScreenColumn
    b    *R11
.endproc

;; GPL's I/O: chooses the routine by the source.
;;
;; In: R0 = what to do; R3 = the address of the operand's parameters in the scratchpad.
.proc OpInputOutput
    mov  R0, R2
    mov  R3, R1
    a    R2, R2
    mov  @InputOutputTable(R2), R4
    clr  R9
    b    *R4
.endproc

;; Gives the interrupt routine a sound list, in GROM or in VDP RAM, to start at the next interrupt.
;;
;; In: R0 = 0 for GROM or <SOUND_IN_VDP>; R3 = the address of the list's address.
.proc StartSound
    andi R14, ~SOUND_IN_VDP
    soc  R0, R14
    mov  *R3, @SoundList
    movb R14, @SoundTimer

    Done:
    b    @Interpreter::Next
.endproc

;; Reads CRU bits into the scratchpad. The parameters are the first bit, the count and the address, a word and two
;; bytes.
;;
;; The TI-99/4's has a mistake: the instruction that it makes is an MPY instead of an STCR, so it reads nothing, and
;; changes two registers.
.proc ReadCru
.if TI99_4
    inct R9
.else
    inc  R9
.endif

    ;; Writes CRU bits from the scratchpad, by the same parameters.
    WriteCru:
    mov  *R1+, R12
    a    R12, R12

    ; LDCR or STCR (on the TI-99/4 the MPY) with the count, made in R9
    clr  R2
    movb *R1+, R2
    sla  R2, 4
    soc  R2, R9
    src  R9, 6
    ori  R9, LDCR_INDIRECT_R2
    movb *R1, R2
    swpb R2
    ai   R2, Pad
    x    R9
    jmp  StartSound::Done
.endproc

;; GPL's XML: calls a routine in machine code, by the byte after the opcode: its first digit chooses a table in
;; <XmlTables>, and its second the routine there.
.proc OpXml
    movb *R13, R9
    mov  R9, R4
    srl  R9, 12
    sla  R9, 1
    sla  R4, 4
    srl  R4, 11
    a    @XmlTables(R9), R4
    mov  *R4, R4
    bl   *R4
    jmp  StartSound::Done
.endproc

;; GPL's MOVE: copies bytes from CPU memory, VDP RAM or GROM to any of them that can be written, or to
;; the VDP's registers.
.proc OpMove
    ; The count: an immediate, or an operand's word
    movb R14, R5                    ; not 0 in its first byte, for a word
    srl  R9, 9
    joc  ImmediateCount
    bl   @ByteOperand::Operand
    mov  R0, R8
    jmp  Operands

    ImmediateCount:
    movb *R13, R8
    sla  R4, 15
    movb *R13, @GplWs+17

    Operands:
    ; The destination, then the source, by the opcode's bits
    clr  R4
    sla  R9, 12
    bl   @MoveOperand
    mov  R1, R2
    ab   R9, R9
    jnc  Source
    ai   R4, 3                      ; a VDP register

    Source:
    mov  R4, R7
    clr  R4
    bl   @MoveOperand

    ; The routines that read and write a byte, from the tables
    a    R4, R4
    mov  @MoveReadTable(R4), R6
    a    R7, R7
    mov  @MoveWriteTable(R7), R7
    bl   @OpCall::PushGromAddress

    NextByte:
    b    *R6

    ReadCpu:
    movb *R1+, R11
    b    *R7

    ReadVdp:
    movb @GplWs+3, *R15
    movb R1, *R15
    inc  R1
    movb @VDP_READ_DATA(R15), R11
    b    *R7

    ReadGrom:
    movb R1, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R13)
    inc  R1
    movb *R13, R11
    b    *R7

    WriteCpu:
    movb R11, *R2+
    jmp  ByteDone

    WriteGrom:
    movb R2, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+5, @GROM_WRITE_ADDRESS(R13)
    inc  R2
    movb R11, @GROM_WRITE_DATA(R13)
    jmp  ByteDone

    WriteVdpRegister:
    ; Register 1 takes the 16K bit where the console has 16K of RAM, and a copy for the keyboard scan and the
    ; interrupt
    cb   @GplWs+5, R14
    jne  WriteRegister
.if TI99_4
    coc  @ReadKeyboard::StepColumn+2, R14; $0008
.else
    coc  @Eight, R14
.endif
    jne  KeepRegister1
    ori  R11, VDP_16K

    KeepRegister1:
    movb R11, @VdpRegister1

    WriteRegister:
    movb R11, *R15
    ori  R2, VDP_REGISTER >> 8
    movb @GplWs+5, *R15
    inc  R2
    jmp  ByteDone

    WriteVdp:
    movb @GplWs+5, *R15
    ori  R2, VDP_WRITE
    movb R2, *R15
    inc  R2
    movb R11, @VDP_WRITE_DATA(R15)

    ByteDone:
    dec  R8
    jgt  NextByte

    Done:
    b    @OpReturn::KeepCondition
.endproc

;; GPL's COINC: looks two objects' distance up in a table of bits, and sets the condition to its bit.
;;
;; In: R0 = an object's place, a byte down and a byte to the right; R2 = the other's.
.proc OpCoincidence
    mov  R0, R8
    mov  R8, R3
    sb   R2, R3
    swpb R8
    swpb R2
    sb   R2, R8

    ; The table's scale and address, then its size and its first row and column
    movb *R13, R0
    srl  R0, 8
    movb *R13, R5
    swpb R5
    movb *R13, R5
    swpb R5
    bl   @OpCall::PushGromAddress
    movb R5, @GROM_WRITE_ADDRESS(R13)
    swpb R5
    movb R5, @GROM_WRITE_ADDRESS(R13)
    swpb R5
    movb *R13, R2
    nop
    movb *R13, R1
    nop
    movb *R13, R6
    nop
    movb *R13, R7
    mov  R0, R0
    jeq  Compare
    sra  R3, 0
    sra  R8, 0

    Compare:
    ab   R7, R8
    jlt  Apart
    ab   R6, R3
    jlt  Apart
    cb   R3, R2
    jgt  Apart
    cb   R8, R1
    jgt  Apart

    ; The bit's number is the row times the table's width, and the column
    srl  R1, 8
    inc  R1
    srl  R3, 8
    mpy  R3, R1
    srl  R8, 8
    a    R8, R2
    mov  R2, R0
    andi R2, $FFF8
    s    R2, R0
    sra  R2, 3
    a    R5, R2
    c    *R2+, *R2+                 ; skips the table's size and first place
    movb R2, @GROM_WRITE_ADDRESS(R13)
    inc  R0
    movb @GplWs+5, @GROM_WRITE_ADDRESS(R13)
    li   R2, STATUS_CONDITION << 8
    movb *R13, R3
    sla  R3, 0
    joc  SetStatus

    Apart:
    clr  R2

    SetStatus:
    movb R2, @GplStatus
    jmp  OpMove::Done
.endproc

;; Reads one of MOVE's addresses, by the opcode's bits, of which it shifts one out of R9. When that is 0, the next
;; says whether the address in GROM is indexed, and is left in R9 as 0.
;;
;; In: R4 = 0; R9 = the opcode's bits at the top.
;; Out: R1 = the address; R4 = 0 for CPU memory, 1 for GROM or 2 for VDP RAM.
.proc MoveOperand
    ab   R9, R9
    joc  ByteOperand::Operand
    movb *R13, R3
    inc  R4
    movb *R13, @GplWs+7
    mov  R11, R12
    ab   R9, R9
    jnc  Indexed
    movb *R13, R1
    bl   @ByteOperand::Short
    a    R0, R3

    Indexed:
    mov  R3, R1
    srl  R9, 1
    b    *R12
.endproc

;; Reads a byte's operand: <ByteOperand::Operand> with R5 = 0.
.proc ByteOperand
    clr  R5

    ;; Reads a general operand's address and value.
    ;;
    ;; In: R4 = 0; R5 = not 0 for a word.
    ;; Out: R0 = the value, a byte with its sign extended; R1 = the address; R4 = not 0 when it is in VDP RAM.
    Operand:
    movb *R13, R1
    jlt  Long

    Short:
    srl  R1, 8

    InPad:
    ai   R1, Pad
    ci   R1, CharacterBuffer
    jne  GetValue

    ; The character buffer reads the screen; in multicolor, a block's color
    clr  R10
    mov  R11, R6
    bl   @ScreenAddress::Set
    mov  R6, R11
    movb @VDP_READ_DATA(R15), R0
    coc  @Interpreter::Next+2, R14  ; $0002
    jne  KeepCharacter
    jnc  LeftBlock
    sla  R0, 4

    LeftBlock:
    srl  R0, 4

    KeepCharacter:
    movb R0, @CharacterBuffer

    GetValue:
    movb *R1, R0

    ;; In: R0 = the value, or a word's first byte, in the high half; R1 = its address.
    GetRest:
    movb R5, R5
    jne  SecondByte

    ToWord:
    sra  R0, 8
    b    *R11

    SecondByte:
    movb @ResetVector+1(R1), @GplWs+1
    b    *R11

    Long:
    ; Two bytes: bits for an index, VDP RAM and an indirect address, then 12 bits. For 16, the
    ; address is the second byte and one more
    movb *R13, @GplWs+3
    mov  R1, R10
    andi R1, OPERAND_ADDRESS
    ci   R1, OPERAND_EXTENDED
    jlt  Index
    sla  R1, 8
    movb *R13, @GplWs+3

    Index:
    sla  R10, 2
    jnc  VdpRam
    movb *R13, R6
    srl  R6, 8
    movb @Pad(R6), R0
    movb @Pad+1(R6), @GplWs+1
    a    R0, R1

    VdpRam:
    sla  R10, 1
    jnc  CpuMemory
    inct R4
    sla  R10, 1
    jnc  GetVdpValue
    movb @Pad(R1), R0
    movb @Pad+1(R1), @GplWs+1
    mov  R0, R1

    GetVdpValue:
    movb @GplWs+3, *R15
    movb R1, *R15
    sla  R0, 8
    movb @VDP_READ_DATA(R15), R0
    movb R5, R5
    jeq  ToWord
    movb @VDP_READ_DATA(R15), @GplWs+1
    b    *R11

    CpuMemory:
    sla  R10, 1
    jnc  InPad

    ; Indirect through the GPL status takes a byte off the data stack
    ci   R1, GplStatus - Pad
    jne  Indirect
    movb @DataStack, R1
    sb   R14, @DataStack
    jmp  Short

    Indirect:
    movb @Pad(R1), R1
    jmp  Short
.endproc

;; GPL's RTGR: returns to the GROM base that <OpSwitchGrom> left, and the address there.
.proc OpReturnGrom
    bl   @OpReturn::PopGromAddress
    mov  @Pad(R4), R13
    movb R4, @GROM_WRITE_DATA(R13)
.endproc

;; GPL's RTN: returns from a subroutine with the condition clear.
.proc OpReturn
    szcb @OpBranchOnReset+1, @GplStatus; $20

    ;; GPL's RTNC: returns with the condition as it is.
    KeepCondition:
    li   R11, Interpreter::Next

    ;; Goes back to the GROM address on the subroutine stack.
    PopGromAddress:
    movb @SubroutineStack, R4
    srl  R4, 8

    ReadNext:
    dect @SubroutineStack

    SetGromAddress:
    movb @Pad(R4), @GROM_WRITE_ADDRESS(R13)
    movb @Pad+1(R4), @GROM_WRITE_ADDRESS(R13)
    b    *R11
.endproc

;; GPL's CALL: calls a subroutine at any GROM address.
.proc OpCall
    movb *R13, R6
    li   R11, Interpreter::GoTo
    movb *R13, @GplWs+13

    ;; Puts the GROM address on the subroutine stack. The port reads as one past the next byte's, so the address kept is
    ;; one less.
    PushGromAddress:
    inct @SubroutineStack
    movb @SubroutineStack, R4
    srl  R4, 8
    movb @ResetVector+2(R13), @Pad(R4)
    movb @ResetVector+2(R13), @Pad+1(R4)
    dec  @Pad(R4)
    b    *R11
.endproc

;; Sends the VDP the address of <ScreenRow> and <ScreenColumn>, to write there. In multicolor mode the row and column
;; are a block's, and the address is that of the pattern it is in, always to read; for <StoreResult::ScreenWritten> it
;; also writes <CharacterBuffer>'s color to the block, and ends that routine.
;;
;; Out: R7 = the address.
.proc ScreenAddress
    li   R10, VDP_WRITE

    ;; In: R10 = <VDP_WRITE> to write or 0 to read, but in multicolor mode.
    Set:
    movb @ScreenColumn, R7
    coc  @Interpreter::Next+2, R14  ; $0002
    jeq  Multicolor
    sla  R7, 3
    srl  R7, 8
    movb @ScreenRow, R7
    srl  R7, 3
    a    R10, R7

    ;; In: R7 = the address; R10 = what is in it that the caller doesn't want back.
    SendAddress:
    movb @GplWs+15, *R15
    movb R7, *R15
    s    R10, R7

    Return:
    b    *R11

    ;; Sends the VDP the screen's first address, to write there.
    ScreenStart:
    li   R7, VDP_WRITE
    jmp  SendAddress

    Multicolor:
    movb @ScreenRow, R0
    mov  R0, R8
    sla  R8, 5
    srl  R8, 13
    srl  R0, 11
    sla  R0, 8
    a    R8, R0
    mov  R7, R8
    andi R7, $3E00
    srl  R7, 6
    a    R0, R7
    ai   R7, MULTICOLOR_PATTERNS
    movb @GplWs+15, *R15
    sla  R8, 8
    movb R7, *R15

    ; A write also has to keep the color of the byte's other block
    ci   R11, StoreResult::ScreenWritten
    jne  Return
    movb @VDP_READ_DATA(R15), R0
    movb @CharacterBuffer, R8
    andi R8, $0F00
    joc  RightBlock
    andi R0, $0F00
    sla  R8, 4
    jmp  WriteBlocks

    RightBlock:
    andi R0, $F000

    WriteBlocks:
    ori  R7, VDP_WRITE
    bl   @SendAddress
    a    R8, R0
    movb R0, @VDP_WRITE_DATA(R15)
    b    *R6
.endproc

;; The console's interrupt: a peripheral's goes to the interrupt routines in the peripherals' ROMs, and the VDP's,
;; 60 times a second (50 on a PAL console), moves the sprites, plays the sound list and tests for QUIT.
;;
;; The TI-99/4A's calls the program's own routine too. The first bit of its `InterruptFlags` skips the sprites, the
;; sound and QUIT together, and the next three one each; the VDP's status, the screen's timeout, <VdpTimer> and the
;; program's routine always have their turn. The TI-99/4's starts at `Start`, and does the status, the timeout and QUIT
;; before the sprites. It also takes what a remote handset sends.
.proc Interrupt
.if TI99_4 = 0
    limi 0
    lwpi GplWs
    clr  R12

    ; The cassette routines take the timer's interrupt for themselves
    coc  @PowerUp::LoadStart+2, R14 ; $0020
    jne  VdpOrPeripheral
    b    @TapeInterrupt

    VdpOrPeripheral:
    tb   VDP_INTERRUPT
    jne  Vdp

    ; A peripheral's: each card's interrupt routines, by the list in its ROM's header
    li   R12, PERIPHERALS - $100
    sbo  1                          ; no card is on, so bit 1 of the block before the first

    NextCard:
    sbz  0
    ai   R12, $0100
    ci   R12, PERIPHERALS_END
    jeq  Done
    sbo  0
    cb   @$4000, @HeaderByte+1      ; $AA
    jne  NextCard
    mov  @$400C, R2

    NextRoutine:
    jeq  NextCard
    mov  R2, R0
    mov  @ResetVector+2(R2), R2
    bl   *R2
    mov  *R0, R2
    jmp  NextRoutine

    Done:
    b    @Return

    Vdp:
    sbo  VDP_INTERRUPT              ; enables it

    ; What the program doesn't want
    movb @InterruptFlags, R1
    sla  R1, 1
    jnc  Sprites
    b    @Status

    Sprites:
    sla  R1, 1
    joc  Sound
.endif

    ; The sprites: their places at $0300 and motions at $0780 in VDP RAM
    movb @MovingSprites, R12
    jeq  Sound
    srl  R12, 8
    li   R2, VdpReadData
    li   R3, VdpWriteData
    li   R8, SPRITE_MOTION

    NextSprite:
    movb @GplWs+17, *R15
    movb R8, *R15

    ; The speed down and right in sixteenths, added to the fractions kept behind them
    clr  R4
    movb *R2, R4
    clr  R6
    movb *R2, R6
    sra  R4, 4
    movb *R2, R5
    sra  R5, 4
    a    R4, R5
    movb *R2, R7
    sra  R6, 4
    sra  R7, 4
    a    R6, R7
    ai   R8, SPRITE_ATTRIBUTES - SPRITE_MOTION
    movb @GplWs+17, *R15
    movb R8, *R15

    ; The row skips the ones below the screen
    clr  R4
    movb *R2, R4
    a    R5, R4
    ci   R4, $C0FF
    jle  MoveColumn
    ci   R4, $E000
    jh   MoveColumn
    mov  R5, R5
    jgt  WrapRow
    ai   R4, -$4000

    WrapRow:
    ai   R4, $2000

    MoveColumn:
    clr  R6
    movb *R2, R6
    a    R7, R6
    ori  R8, VDP_WRITE
    movb @GplWs+17, *R15
    movb R8, *R15

    ; The place, then the fractions
    movb R4, *R3
    ai   R8, SPRITE_MOTION + 2 - SPRITE_ATTRIBUTES
    movb R6, *R3
    swpb R5
    movb @GplWs+17, *R15
    movb R8, *R15
    srl  R5, 4
    movb R5, *R3
    swpb R7
    srl  R7, 4
    movb R7, *R3
    ai   R8, 2 - VDP_WRITE
    dec  R12
    jgt  NextSprite

    Sound:
.if TI99_4 = 0
    sla  R1, 1
    joc  Quit
.endif

    ; A sound list plays its next block when the last one's time is over
    movb @SoundTimer, R2
    jeq  Quit
    sb   R14, @SoundTimer
    jne  Quit
    mov  @SoundList, R3

    ; The list's address, for GROM or the VDP by the flag
    mov  R14, R5
    srl  R5, 1
    joc  SoundInVdp
    bl   @OpCall::PushGromAddress
    li   R5, GROM_WRITE_ADDRESS
    a    R13, R5
    movb R3, *R5
    movb @GplWs+7, *R5
    mov  R13, R6
    jmp  SoundBlock

    SoundInVdp:
    li   R5, VdpWriteAddress
    movb @GplWs+7, *R5
    movb R3, *R5
    li   R6, VdpReadData

    SoundBlock:
    ; A block: how many bytes, the bytes for the sound chip, and the time to the next, 0 for the list's end
    movb *R6, R8
    jeq  JumpInList
    cb   @Blank+2, R8               ; $FF
    jeq  SwitchSoundMemory
    srl  R8, 8
    a    R8, R3

    NextSoundByte:
    movb *R6, @SoundPort
    dec  R8
    jne  NextSoundByte
    inct R3
    movb *R6, R2
    jeq  SoundEnds
    jmp  KeepSoundPlace

    SwitchSoundMemory:
    ; $FF: the list goes on at an address in the other memory, and 0 in the same one
.if TI99_4
    xor  @HalfFound, R14            ; $0001
.else
    xor  @Scan::LoadOne+2, R14      ; $0001
.endif

    JumpInList:
    movb *R6, R3
    li   R2, $0100                  ; a time of 1
    movb *R6, @GplWs+7
    jmp  KeepSoundPlace

    SoundEnds:
    sb   R2, R2

    KeepSoundPlace:
    mov  R3, @SoundList
    movb R2, @SoundTimer
    ci   R5, VdpWriteAddress
    jeq  Quit
    bl   @OpReturn::PopGromAddress

    Quit:
.if TI99_4
    ; Only the return: the test for QUIT is after <Timer>
    clr  R8
    lwpi InterruptWs
    rtwp

    Vdp:
    sbo  VDP_INTERRUPT              ; enables it
.else
    sla  R1, 1
    joc  Status

    ; FCTN and = together reset the console
    li   R12, KEY_SELECT
    ldcr @Eight, 3                  ; column 0
    src  R12, 7
    li   R12, KEY_ROWS
    stcr R5, 8
    czc  @QuitKeysMask, R5
    jne  Status
    blwp @ResetVector
.endif

    Status:
    ; The VDP's status, whose reading ends its interrupt
    movb @VDP_READ_STATUS(R15), @VdpStatusCopy
    lwpi InterruptWs

    ; The screen goes blank after nine minutes with no new key
    inct R11
    jne  Timer

    SetTimeoutRegister:
    movb R10, R12
    srl  R12, 8
    ori  R12, VDP_REGISTER_1 | VDP_DISPLAY | VDP_INTERRUPTS

    Blank:
    andi R12, ~VDP_DISPLAY          ; off
    movb @InterruptWs+25, @VdpWriteAddress
    movb R12, @VdpWriteAddress

    Timer:
    lwpi GplWs
    ab   R14, @VdpTimer

.if TI99_4
    ; SHIFT and Q together reset the console
    li   R12, KEY_SELECT
    ldcr @HalfFound, 3              ; column 0
    li   R12, KEY_ROWS
    stcr R5, 8
    czc  @QuitKeysMask, R5
    jne  MoveSprites
    blwp @ResetVector

    MoveSprites:
    b    @Interrupt

    ;; Where the CPU starts it.
    Start:
    limi 0
    lwpi GplWs
    clr  R12

    ; The cassette routines take the timer's interrupt for themselves
    coc  @TimerFlag, R14
    jne  HandsetOrOther
    b    @TapeInterrupt

    HandsetOrOther:
    tb   HANDSET_INTERRUPT
    jne  Handset
    tb   VDP_INTERRUPT
    jne  Vdp

    ; A peripheral's: each card's interrupt routines, by the list in its ROM's header
    li   R12, PERIPHERALS - $100
    sbo  1                          ; no card is on, so bit 1 of the block before the first

    NextCard:
    sbz  0
    ai   R12, $0100
    ci   R12, PERIPHERALS_END
    jeq  Done
    sbo  0
    cb   @$4000, @HeaderByte+1      ; $AA
    jne  NextCard
    mov  @$400C, R2

    NextRoutine:
    jeq  NextCard
    mov  R2, R0
    mov  @ResetVector+2(R2), R2
    bl   *R2
    mov  *R0, R2
    jmp  NextRoutine

    Done:
    jmp  Quit

    Handset:
    ; A remote handset's: twelve bits, the lowest four first, each four at a change of the ready bit
    clr  @ScreenTimeout
    li   R12, KEY_SELECT
    seto R8
    ldcr R8, 3                      ; no key column
    li   R12, KEY_ROWS
    soc  @Scan::RemoteKeyboard+2, R14; <REMOTE_HANDSETS>

    WaitForFirst:
    tb   HANDSET_READY
    jne  WaitForFirst
    stcr R10, 4
    sbo  HANDSET_TAKEN
    srl  R10, 4

    WaitForSecond:
    tb   HANDSET_READY
    jeq  WaitForSecond
    sbz  HANDSET_TAKEN
    stcr R10, 4
    srl  R10, 4

    WaitForThird:
    tb   HANDSET_READY
    jne  WaitForThird
    stcr R10, 4
    inv  R10

    ; The lowest three bits are the byte of <HandsetStates>: the handset, and 1 for its joystick
    mov  R10, R1

    GetHandset:
    andi R1, 7
    ai   R1, HandsetStates
    src  R10, 1
    jnc  HandsetKey

    ; The joystick. <HANDSET_REPORTED> goes from its key's flags, but the one that is tested stays
    sra  R10, 2
    sla  R10, 8
    mov  *R1, R8
    andi R8, ~(HANDSET_REPORTED << 8)
    mov  R8, *R1
    jmp  KeepHandset

    HandsetKey:
    sla  R10, 5
    andi R10, $3F00
    ci   R10, (HANDSET_SHIFT | FIRE_PLACE) << 8; SHIFT and Q: QUIT
    jne  KeepHandset
    b    @PowerUp

    KeepHandset:
    movb R10, *R1
    jne  Quit
    movb @XmlTables+26, *R1         ; $C0
    jmp  Done
.else
    ; The program's own routine, when it has one
    mov  @UserInterrupt, R12
    jeq  Return
    bl   *R12

    Return:
    clr  R8
    lwpi InterruptWs
    rtwp
.endif
.endproc

;; Searches the peripherals' ROMs for a name in one of their headers' lists, and calls what it finds. A routine that
;; returns to the next address instead of past it goes on with the search.
;;
;; In: SearchPlace = 0 to start or the card to go on from, with its place in the list in <SearchLink>;
;; DsrListOffset = the list's offset in the header; Fac = the name, and its length in <NameLength>.
;; Out: R1 = how many routines were called.
.proc SearchCards
    clr  R1
    mov  @SearchPlace, R12
    jne  NextName
    li   R12, PERIPHERALS - $100
.if TI99_4
    jmp  NextCard

    TryCard:
    cb   *R2, @HeaderByte+1         ; $AA
    jne  NextCard
.else
    NextCard:
    mov  R12, R12
    jeq  TryCard
    sbz  0

    TryCard:
    ai   R12, $0100
    clr  @SearchPlace
    ci   R12, PERIPHERALS_END
    jeq  FoundInCard::EndSearch
    mov  R12, @SearchPlace
    sbo  0
    li   R2, PERIPHERAL_ROM
    cb   *R2, @HeaderByte+1         ; $AA
    jne  NextCard
.endif
    ab   @DsrListOffset, @GplWs+5
    jmp  ReadLink

    NextName:
    mov  @SearchLink, R2
    sbo  0

    ReadLink:
    mov  *R2, R2
    jeq  NextCard
    mov  R2, @SearchLink

    ; An item: the next one's address, the routine's, and the name with its length
    inct R2
    mov  *R2+, R9
    bl   @MatchName
    jmp  NextName

    ; Found: the routine returns past the jump when it did the work
    inc  R1
    bl   *R9
    jmp  NextName
.endproc

.if TI99_4
;; Ends <SearchCards> after a routine that did the work, which returned past the jump.
.proc FoundInCard
    sbz  0
    jmp  EndGromSearch::RestoreGrom
.endproc

;; Goes on with the next card for <SearchCards>.
.proc NextCard
    bl   @TurnOnNextCard
    li   R2, PERIPHERAL_ROM
    jmp  SearchCards::TryCard
.endproc

;; Turns off the ROM of the card that is on, and turns on the next one's.
;;
;; In: R12 = the card's CRU base, or 0 for none.
;; Out: R12 = the next one's; SearchPlace = the same, or 0 after the last, when it ends the search instead of returning.
.proc TurnOnNextCard
    mov  R12, R12
    jeq  Step
    sbz  0

    Step:
    ai   R12, $0100
    clr  @SearchPlace
    ci   R12, PERIPHERALS_END
    jeq  EndGromSearch::EndSearch
    mov  R12, @SearchPlace
    sbo  0
    b    *R11
.endproc
.else
;; Ends <SearchCards>, and <SearchGroms> when it finds nothing.
;;
;; Both take a GROM address off the subroutine stack. <SearchGroms> put its own there, and GPL goes on after the XML.
;; <SearchCards> put none, so after a routine that did the work, GPL goes on after the CALL of the GPL subroutine that
;; has the XML. When <SearchCards> finds none, it leaves the stack alone, and GPL goes on after the XML.
.proc FoundInCard
    sbz  0
    jmp  RestoreGrom

    NotFound:
    clr  *R8

    RestoreGrom:
    bl   @OpReturn::PopGromAddress

    EndSearch:
    b    @Interpreter::ClearCondition
.endproc
.endif

;; Searches the GROMs' headers for a name, or for any item, and leaves what it finds on the data stack.
;;
;; In: SearchPlace = 0 to start, or the GROM base to go on from; SearchLink = the place in it; DsrListOffset =
;; the list's offset in the header; NameLength = 0 for any name, else <Fac> = the name.
;; Out: GplStatus = the condition bit when it found one, whose address is on the data stack; R13 = its base.
.proc SearchGroms
    li   R7, SearchLink
    li   R8, SearchPlace
    bl   @OpCall::PushGromAddress

    GoOn:
    mov  *R7, R1
    mov  *R8, R2
    jne  NextPlace
    li   R2, GromReadData

    LastGrom:
    li   R1, LAST_GROM

    NextPlace:
.if TI99_4
    czc  @GromAddressStart, R1      ; $1FFF
.else
    czc  @OpBranchOnReset::SplitAddress+2, R1; $1FFF
.endif
    jne  ReadLink

    ; A GROM's start: its header has the list at the offset
    mov  R2, *R8
    movb R1, @GROM_WRITE_ADDRESS(R2)
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R2)
    ab   @DsrListOffset, @GplWs+3
    movb R1, @SearchPage
    cb   *R2, @HeaderByte+1         ; $AA
    jne  NextGrom

    ReadLink:
    movb R1, @GROM_WRITE_ADDRESS(R2)
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R2)
    sla  R10, 4
    movb *R2, R3
    nop
    movb *R2, @GplWs+7
    mov  R3, *R7
    jeq  NextGrom

    ; An item in the list, whose link is not 0
    inct R3
    movb R3, @GROM_WRITE_ADDRESS(R2)
    movb @GplWs+7, @GROM_WRITE_ADDRESS(R2)
    nop
    movb *R2, R9
    sla  R10, 4
    movb *R2, @GplWs+19
    bl   @MatchName
    jmp  GoOn

    ; Found: its address, or the item's for the programs' list, goes on the data stack
.if TI99_4
    ab   @LastGrom, @DataStack; $02
.else
    ab   @PowerUp::LoadStart, @DataStack; $02
.endif
    ab   R14, @DsrMatches
    movb @DataStack, R4
    srl  R4, 8
    dect R3
    cb   @DsrListOffset, @MatchName::NextLeft; $06
    jne  PushAddress
    mov  R3, R9

    PushAddress:
    movb R9, @Pad(R4)
    movb @GplWs+19, @Pad+1(R4)
    mov  R2, R13
    bl   @OpReturn::PopGromAddress
    b    @OpCompareGreaterOrEqual::SetCondition

    NextGrom:
    ; The next GROM down, then the next base
    clr  R1
    movb @SearchPage, R1
.if TI99_4
    s    @TakeKey::LoadCondition+2, R1; $2000
.else
    ai   R1, -$2000
.endif
    mov  R1, *R7
    ci   R1, LAST_GROM
    jne  NextPlace
    c    *R2+, *R2+
    mov  R2, *R8
    ci   R2, GromReadData + GROM_BASES * GROM_BASE_STEP
.if TI99_4
    jeq  EndGromSearch
.else
    jeq  FoundInCard::NotFound
.endif
    movb @NameLength, R5
    jne  LastGrom
.if TI99_4
    jmp  EndGromSearch::RestoreGrom
.else
    jmp  FoundInCard::RestoreGrom
.endif
.endproc

.if TI99_4
;; Ends <SearchGroms> when it finds nothing, and <SearchCards>.
;;
;; Both take a GROM address off the subroutine stack. <SearchGroms> put its own there, and GPL goes on after the XML.
;; <SearchCards> put none, so after a routine that did the work, GPL goes on after the CALL of the GPL subroutine that
;; has the XML. When <SearchCards> finds none, it leaves the stack alone, and GPL goes on after the XML.
.proc EndGromSearch
    clr  *R8

    RestoreGrom:
    bl   @OpReturn::PopGromAddress

    EndSearch:
    b    @Interpreter::ClearCondition
.endproc
.endif

;; Compares a list item's name with the one looked for.
;;
;; It returns past the next instruction when they are the same, or the name's length is 0.
;;
;; In: R2 = the item's length byte, in memory or GROM's read port; Fac = the name; NameLength = its length.
.proc MatchName
    movb @NameLength, R5
    jeq  Same
    cb   R5, *R2
    jne  Return
    srl  R5, 8
    li   R6, Fac

    NextCharacter:
    ci   R2, GromReadData
    jhe  Compare
    inc  R2                         ; GROM steps its own address

    Compare:
    cb   *R6+, *R2
    jne  Return

    NextLeft:
    dec  R5
    jne  NextCharacter

    Same:
    inct R11

    Return:
    b    *R11
.endproc

.if TI99_4
;; R14's flag for the timer's interrupt, which the cassette's routines wait for.
TimerFlag:
    .dbyt $0020

;; The bits of key column 0 that SHIFT and Q pull: QUIT's, pressed together.
QuitKeysMask:
    .dbyt $5000
.else
;; The opcodes GPL doesn't have go to the card at <DEBUGGER_CARD>.
.proc OpUnused
    bl   @SelectDebuggerCard
    b    @$4020
.endproc

;; The opcode $1F goes to the card as well, at another address.
.proc OpUnused1F
    bl   @SelectDebuggerCard
    b    @$401C
.endproc

;; XOP 0 goes to the card, in a workspace at $2800.
.proc EnterDebuggerCard
    lwpi $2800
    bl   @SelectDebuggerCard
    b    @$4028
.endproc

;; Turns on the ROM of the card at <DEBUGGER_CARD>.
.proc SelectDebuggerCard
    li   R12, DEBUGGER_CARD
    sbo  0
    b    *R11
.endproc

Unused0C30:
    .dbyt $0000, $0000, $0000
.endif

;; The GPL interpreter's routines for the format instructions, by the opcode's second and third bits.
FormatTable:
    .dbyt OpFormat0                         ; $00-$1F
    .dbyt OpMove                            ; $20-$3F: MOVE
    .dbyt OpBranchOnReset                   ; $40-$5F: BR
    .dbyt OpBranchOnSet                     ; $60-$7F: BS

;; The routines for the opcodes $00-$1F. The TI-99/4's stops at RTGR.
Format0Table:
    .dbyt OpReturn                          ; RTN
    .dbyt OpReturn::KeepCondition           ; RTNC
    .dbyt OpRandom                          ; RAND
    .dbyt OpScan                            ; SCAN
    .dbyt OpBackground                      ; BACK
    .dbyt OpBranch                          ; B
    .dbyt OpCall                            ; CALL
    .dbyt OpAll                             ; ALL
    .dbyt OpFormat                          ; FMT
    .dbyt OpTestStatus                      ; H
    .dbyt OpTestStatus                      ; GT
    .dbyt PowerUp                           ; EXIT
    .dbyt OpTestStatus                      ; CARRY
    .dbyt OpTestStatus                      ; OVF
    .dbyt ParseForGpl                       ; PARSE
    .dbyt OpXml                             ; XML
    .dbyt ContinueForGpl                    ; CONT
    .dbyt ExecuteProgram                    ; EXEC
    .dbyt ReturnForGpl                      ; RTNB
    .dbyt OpReturnGrom                      ; RTGR
.if TI99_4 = 0
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused1F
.endif

;; The routines for the instructions with one operand, the opcodes $80-$9F, two opcodes each. The TI-99/4's stops at
;; DECT.
OneOperandTable:
    .dbyt OpAbsolute                        ; ABS
    .dbyt OpNegate                          ; NEG
    .dbyt OpInvert                          ; INV
    .dbyt OpClear                           ; CLR
    .dbyt OpFetch                           ; FETCH
    .dbyt OpCase                            ; CASE
    .dbyt OpPush                            ; PUSH
    .dbyt OpCompareZero                     ; CZ
    .dbyt OpSubtract                        ; INC
    .dbyt OpAdd                             ; DEC
    .dbyt OpIncrementByTwo                  ; INCT
    .dbyt OpDecrementByTwo                  ; DECT
.if TI99_4 = 0
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
    .dbyt OpUnused
.endif

;; The routines for the instructions with two operands, the opcodes $A0-$FF, four opcodes each. The TI-99/4's
;; stops at SWGR.
TwoOperandTable:
    .dbyt OpAdd                             ; ADD
    .dbyt OpSubtract                        ; SUB
    .dbyt OpMultiply                        ; MUL
    .dbyt OpDivide                          ; DIV
    .dbyt OpAnd                             ; AND
    .dbyt OpOr                              ; OR
    .dbyt OpExclusiveOr                     ; XOR
    .dbyt OpStore                           ; ST
    .dbyt OpExchange                        ; EX
    .dbyt OpCompareHigh                     ; CH
    .dbyt OpCompareHighOrEqual              ; CHE
    .dbyt OpCompareGreater                  ; CGT
    .dbyt OpCompareGreaterOrEqual           ; CGE
    .dbyt OpCompareZero::SetStatus          ; CEQ
    .dbyt OpCompareLogical                  ; CLOG
    .dbyt OpShiftRightArithmetic            ; SRA
    .dbyt OpShiftLeft                       ; SLL
    .dbyt OpShiftRight                      ; SRL
    .dbyt OpRotate                          ; SRC
    .dbyt OpCoincidence                     ; COINC
.if TI99_4
    .dbyt MoveOperand                       ; no instruction, and this is no routine for one
.else
    .dbyt OpUnused
.endif
    .dbyt OpInputOutput                     ; I/O
    .dbyt OpSwitchGrom                      ; SWGR
.if TI99_4 = 0
    .dbyt OpUnused
.endif

;; <OpMove>'s routines that read a byte, from CPU memory, GROM and VDP RAM.
MoveReadTable:
    .dbyt OpMove::ReadCpu
    .dbyt OpMove::ReadGrom
    .dbyt OpMove::ReadVdp

;; <OpMove>'s routines that write a byte, to CPU memory, GROM, VDP RAM and a VDP register.
MoveWriteTable:
    .dbyt OpMove::WriteCpu
    .dbyt OpMove::WriteGrom
    .dbyt OpMove::WriteVdp
    .dbyt OpMove::WriteVdpRegister

;; <OpFormat>'s routines, by its instructions' first three bits.
FormatInstructionTable:
    .dbyt OpFormat::Characters
    .dbyt OpFormat::VerticalText
    .dbyt OpFormat::HorizontalRepeat
    .dbyt OpFormat::VerticalRepeat
    .dbyt OpFormat::MoveRight
    .dbyt OpFormat::MoveDown
    .dbyt OpFormat::StartLoop
    .dbyt OpFormat::Others

;; <OpInputOutput>'s routines.
InputOutputTable:
    .dbyt StartSound
    .dbyt StartSound
    .dbyt ReadCru
    .dbyt ReadCru::WriteCru
    .dbyt WriteTape
    .dbyt VerifyTape::ReadTape
    .dbyt VerifyTape

;; <OpXml>'s tables: two in this ROM, then those of the memory expansion, the peripherals' ROMs, cartridges,
;; $8000, the memory expansion again and the scratchpad.
XmlTables:
    .dbyt XmlTable0
    .dbyt XmlTable1
    .dbyt $2000
    .dbyt $3FC0
    .dbyt $3FE0
    .dbyt $4010
    .dbyt $4030
    .dbyt $6010
    .dbyt $6030
    .dbyt $7000
    .dbyt $8000
    .dbyt $A000
    .dbyt $B000
    .dbyt $C000
    .dbyt $D000
    .dbyt $8300

;; <OpXml>'s routines $00-$0F, for floating point.
XmlTable0:
    .dbyt $0000
    .dbyt RoundNumber
    .dbyt RoundToDigit
    .dbyt ReturnStatus
    .dbyt FloatFault::CheckRange
    .dbyt FloatFault::Overflow
    .dbyt AddNumbers
    .dbyt SubtractNumbers
    .dbyt MultiplyNumbers
    .dbyt DivideNumbers
    .dbyt CompareNumbers
    .dbyt AddNumbers::AddFromStack
    .dbyt SubtractFromStack
    .dbyt MultiplyNumbers::MultiplyFromStack
    .dbyt DivideNumbers::DivideFromStack
    .dbyt CompareNumbers::CompareStack

;; Compares <Arg> with <Fac>.
;;
;; A floating-point number is eight bytes: the exponent of 100 with $40 added, then seven digits in base 100. A
;; negative number has its first two bytes negated, and zero has them 0.
;;
;; Out: GplStatus = the comparison's.
;; Also: FCOMP (TIEA81, TIGPL)
.proc CompareNumbers
    mov  R11, R10
    li   R3, ReturnStatus::KeepStatus
    jmp  Compare

    ;; Compares the number on the value stack with <Fac>, and returns with the processor's status.
    CompareStackFor:
    mov  R11, R3
    jmp  PopLeft

    ;; Compares the number on the value stack, which it takes off, with <Fac>.
    ;;
    ;; Also: SCOMP (TIEA81, TIGPL)
    CompareStack:
    li   R3, ReturnStatus::KeepStatus
    mov  R11, R10

    PopLeft:
    bl   @PopArgument

    Compare:
    li   R7, Arg
    li   R5, Fac
    c    *R7, *R5+
    jne  Return

    ; The first words are the same, and end the comparison for two zeros
    mov  *R7+, R6
    jeq  Return
    jgt  CompareRest

    ; Two negative numbers compare the other way around
    mov  R5, R6
    mov  R7, R5
    mov  R6, R7

    CompareRest:
    c    *R7+, *R5+
    jne  Return
    c    *R7+, *R5+
    jne  Return
    c    *R7, *R5

    Return:
    b    *R3
.endproc

;; Subtracts <Fac> from the number on the value stack, which it takes off.
;;
;; Out: Fac = the difference; FloatError = 1 for an overflow.
;; Also: SSUB (TIEA81, TIGPL)
.proc SubtractFromStack
    mov  R11, R10
    bl   @PopArgument
    mov  R10, R11
.endproc

;; Subtracts <Fac> from <Arg>.
;;
;; Out: Fac = the difference; FloatError = 1 for an overflow.
;; Also: FSUB (TIEA81, TIGPL)
.proc SubtractNumbers
    neg  @Fac
.endproc

;; Adds <Arg> to <Fac>.
;;
;; Out: Fac = the sum; FloatError = 1 for an overflow.
;; Also: FADD (TIEA81, TIGPL)
.proc AddNumbers
    mov  R11, R10
    jmp  Add

    ;; Adds the number on the value stack, which it takes off, to <Fac>.
    ;;
    ;; Also: SADD (TIEA81, TIGPL)
    AddFromStack:
    mov  R11, R10
    bl   @PopArgument

    Add:
    mov  @Arg, R7
    jeq  Done
    mov  @Fac, R8
    jne  SumOfTwo

    ; Zero and a number make the number
    li   R1, -8

    CopyArgument:
    mov  @Arg+8(R1), @Fac+8(R1)
    inct R1
    jlt  CopyArgument

    Done:
    b    @ReturnStatus::SetStatus

    SumOfTwo:
    ; R7 is negative when the signs differ, and R8 has the result's sign
    xor  R8, R7
    abs  @Fac
    abs  @Arg

    ; The number with the larger magnitude goes in Fac
    li   R3, -8

    CompareMagnitudes:
    c    @Fac+8(R3), @Arg+8(R3)
    jgt  Align
    jlt  SwapNumbers
    inct R3
    jne  CompareMagnitudes
    jmp  Align

    SwapNumbers:
    mov  @Arg+8(R3), R0
    mov  @Fac+8(R3), @Arg+8(R3)
    mov  R0, @Fac+8(R3)
    inct R3
    jne  SwapNumbers
    xor  R7, R8

    Align:
    ; Both get guard digits, and R6 has how many digits the smaller number is behind
    clr  R5
    clr  @Fac+8
    clr  @Arg+8
    movb R8, @FloatSign
    clr  R6
    movb @Fac, @GplWs+13
    mov  R6, @FloatExponent
    movb R5, @Fac
    sb   @Arg, @GplWs+13
    ci   R6, 7
    jgt  KeepLarger
    mov  R6, R0
    li   R8, $0100
    li   R9, $6400                  ; 100, the base
    li   R5, Fac+9
    li   R6, Arg+9
    s    R0, R6
    mov  R0, R4
    ai   R4, -9
    mov  R7, R1
    jlt  SubtractDigit

    AddDigit:
    ab   *R6, *R5
    cb   *R5, R9
    jl   NextSum
    sb   R9, *R5
    ab   R8, @-1(R5)

    NextSum:
    dec  R5
    dec  R6
    inc  R4
    jlt  AddDigit
    jmp  Carry

    CarryOn:
    dec  R5
    ab   R8, *R5

    Carry:
    sb   R9, *R5
    jgt  CarryOn
    jeq  CarryOn
    ab   R9, *R5

    ; A carry out of the first digit moves the digits down by one
    movb @Fac, R1
    jeq  RoundSum
    inc  @FloatExponent
    li   R1, Fac+8
    li   R2, 9

    MoveDigitDown:
    movb *R1, @ResetVector+1(R1)
    dec  R1
    dec  R2
    jne  MoveDigitDown

    RoundSum:
    jmp  RoundNumber::Round

    SubtractDigit:
    sb   *R6, *R5
    jgt  NextDifference
    jeq  NextDifference
    ab   R9, *R5
    sb   R8, @-1(R5)

    NextDifference:
    dec  R5
    dec  R6
    inc  R4
    jlt  SubtractDigit
    jmp  Borrow

    BorrowOn:
    ab   R9, *R5
    dec  R5
    sb   R8, *R5

    Borrow:
    movb *R5, R4
    jlt  BorrowOn
    jmp  NormalizeNumber::Normalize

    KeepLarger:
    b    @RoundNumber::Finish
.endproc

;; Multiplies <Arg> by <Fac>.
;;
;; Out: Fac = the product; FloatError = 1 for an overflow.
;; Also: FMUL (TIEA81, TIGPL)
.proc MultiplyNumbers
    mov  R11, R10
    jmp  Multiply

    ;; Multiplies the number on the value stack, which it takes off, by <Fac>.
    ;;
    ;; Also: SMUL (TIEA81, TIGPL)
    MultiplyFromStack:
    mov  R11, R10
    bl   @PopArgument

    Multiply:
    li   R3, Fac
    li   R5, Arg
    mov  *R3, R8
    jeq  NormalizeNumber::Zero
    xor  *R5, R8
    abs  *R5
    jeq  NormalizeNumber::Zero
    abs  *R3

    ; The exponents' sum
    clr  R9
    movb *R3, R9
    ab   *R5, R9
    swpb R9
    ai   R9, -$3F
    mov  R9, @FloatExponent
    movb R8, @FloatSign
    li   R5, Fac+8

    ClearProduct:
    clr  *R5+
    ci   R5, Fac+16
    jne  ClearProduct

    ; The zeros at the ends of both numbers need no work
    li   R5, Fac+8

    FindLastDigit:
    dec  R5
    movb *R5, R0
    jeq  FindLastDigit
    li   R7, 8

    FindLastOfArgument:
    dec  R7
    movb @Arg(R7), R0
    jeq  FindLastOfArgument
    clr  R0
    mpy  R0, R2
    mov  R5, R6
    li   R8, GplWs+1
    li   R9, 100

    MultiplyByDigit:
    ; Each of Fac's digits, from the last, times all of Arg's
    mov  R7, R4
    a    R7, R6
    movb *R5, @GplWs+7
    movb R3, *R5

    MultiplyDigits:
    movb @Arg(R4), *R8
    mpy  R3, R0
    movb *R6, @GplWs+5
    a    R2, R1
    div  R9, R0
    movb @GplWs+3, *R6
    dec  R6
    ab   *R8, *R6
    dec  R4
    jgt  MultiplyDigits
    dec  R6
    dec  R5
    ci   R5, Fac
    jgt  MultiplyByDigit
.endproc

;; Finishes a result: moves its digits up over leading zeros, rounds it and puts its sign and exponent in.
;;
;; In: Fac+1..Fac+9 = the digits; FloatExponent = the exponent; FloatSign = the sign.
.proc NormalizeNumber
    clr  @FloatError

    Normalize:
    li   R1, -9

    FindFirstDigit:
    movb @FloatError(R1), R2
    jne  MoveUp
    inc  R1
    jlt  FindFirstDigit

    Zero:
    clr  @Fac
    clr  @Fac+2
    jmp  ReturnStatus::SetStatus

    MoveUp:
    mov  R1, R0
    ai   R0, 9
    jeq  RoundNumber::Round
    s    R0, @FloatExponent
    li   R2, Fac+1

    MoveDigitUp:
    movb @FloatError(R1), *R2+
    inc  R1
    jlt  MoveDigitUp

    ClearDigit:
    movb R1, *R2+
    dec  R0
    jgt  ClearDigit
    jmp  RoundNumber::Round
.endproc

;; Rounds a result by its two guard digits, <Fac>+8 and +9, and puts its sign and exponent in.
.proc RoundNumber
    mov  R11, R10

    Round:
    li   R0, $3200                  ; half of the base
    c    @Fac+8, R0
    jlt  Finish
    li   R1, 7

    RoundAt:
    li   R2, $0100
    li   R0, $6400

    AddOne:
    ab   R2, @Fac(R1)
    cb   @Fac(R1), R0
    jl   Finish
    sb   R0, @Fac(R1)
    dec  R1
    jgt  AddOne

    ; Every digit was 99, so the number is now 1 with the next exponent
    inc  @FloatExponent
    movb R2, @Fac+1

    Finish:
    mov  @FloatExponent, R3
    ci   R3, $80
    jhe  FloatFault::OutOfRange
    movb @GplWs+7, @Fac
    movb @FloatSign, R2
    inv  R2
    jlt  GoReturn
    neg  @Fac

    GoReturn:
    jmp  ReturnStatus::SetStatus
.endproc

;; Compares <Fac> with 0, and leaves the status in <GplStatus>.
.proc ReturnStatus
    mov  R11, R10

    SetStatus:
    mov  @Fac, R1

    ;; Copies the processor's status to <GplStatus>, and returns to R10.
    KeepStatus:
    stst R2
    movb R2, @GplStatus
    b    *R10
.endproc

;; Rounds a result at a digit.
;;
;; In: FloatError = the digit that gets 1 added, 1 to 7.
.proc RoundToDigit
    mov  R11, R10
    movb @FloatError, R1
    srl  R1, 8
    jmp  RoundNumber::RoundAt
.endproc

;; Gives the results that don't fit: a division by 0's here, and an exponent out of range at
;; <FloatFault::OutOfRange>. The largest number stands for the ones that are too large, and 0 for the ones that are too
;; small.
.proc FloatFault
    li   R9, $0200
    jmp  LargestNumber

    CheckRange:
    mov  R11, R10

    OutOfRange:
    movb @FloatExponent, R2
    jlt  NormalizeNumber::Zero
    jmp  SetOverflow

    Overflow:
    mov  R11, R10

    SetOverflow:
    li   R9, $0100

    LargestNumber:
    li   R0, -$7F63                 ; the exponent 63 and the digit 99, negative
    movb @FloatSign, R2
    jlt  StoreLargest
    neg  R0

    StoreLargest:
    li   R2, Fac
    mov  R0, *R2+
    li   R0, $6363
    mov  R0, *R2+
    mov  R0, *R2+
    mov  R0, *R2
    movb R9, @FloatError
    jmp  ReturnStatus::SetStatus
.endproc

;; Divides <Arg> by <Fac>.
;;
;; Out: Fac = the quotient; FloatError = 1 for an overflow and 2 for a division by 0.
;; Also: FDIV (TIEA81, TIGPL)
.proc DivideNumbers
    mov  R11, R10
    jmp  Divide

    ;; Divides the number on the value stack, which it takes off, by <Fac>.
    ;;
    ;; Also: SDIV (TIEA81, TIGPL)
    DivideFromStack:
    mov  R11, R10
    bl   @PopArgument

    Divide:
    li   R3, Fac
    mov  *R3, R8
    li   R0, Arg
    xor  *R0, R8
    movb R8, @FloatSign
    abs  *R3
    jeq  FloatFault
    abs  *R0
    jeq  NormalizeNumber::Zero

    ; The exponents' difference
    movb *R0, R9
    sb   *R3, R9
    sra  R9, 8
    ai   R9, $40
    mov  R9, @FloatExponent
    li   R4, 4
    li   R5, Arg+8

    MoveDivisor:
    ; The divisor moves to Fac+10, which leaves room for the quotient, and the dividend gets eight more digits
    mov  *R3+, @Level2Vector(R3)
    clr  *R5+
    dec  R4
    jgt  MoveDivisor
    movb R4, @Arg
    li   R5, GplWs+1
    li   R6, GplWs+3

    LoadBase:
    li   R7, 100
    clr  R2
    movb @Fac+11, @GplWs+5

    ; Both numbers are multiplied to make the divisor's first digit 50 or more, for a better guess at each digit
    ci   R2, 49
    jgt  DivideScaled
    inc  R2
    clr  R3
    mov  R7, R4
    div  R2, R3
    li   R9, Fac+18

    ScaleNumber:
    li   R4, 8

    FindLastToScale:
    dec  R4
    dec  R9
    movb *R9, R0
    jeq  FindLastToScale
    clr  R0

    ScaleDigit:
    mov  R0, R2
    movb *R9, *R5
    mpy  R3, R0
    a    R2, R1
    div  R7, R0
    movb *R6, *R9
    dec  R9
    dec  R4
    jgt  ScaleDigit
    ci   R9, Fac+10
    jne  KeepScaleCarry
    li   R9, Arg+8
    jmp  ScaleNumber

    KeepScaleCarry:
    movb *R5, @Arg

    DivideScaled:
    li   R6, 8

    FindLastOfDivisor:
    dec  R6
    movb @FloatError(R6), R0
    jeq  FindLastOfDivisor

    ; R7 and R8 have the divisor's first two digits, and R9 both of them as one number
    clr  R7
    movb @Fac+11, @GplWs+15
    mov  R7, R8
    mpy  @LoadBase+2, R8            ; $0064
    movb @Fac+12, @GplWs+17
    a    R8, R9
    li   R5, -9
    li   R11, Arg

    NextQuotientDigit:
    ; A digit is the dividend's next two divided by the divisor's first, lowered until the second digit fits too
    clr  R2
    movb *R11, @GplWs+5
    mpy  @LoadBase+2, R2            ; $0064
    clr  R0
    movb @ResetVector+1(R11), @GplWs+1
    a    R0, R3
    div  R7, R2
    mpy  @LoadBase+2, R3            ; $0064
    movb @ResetVector+2(R11), @GplWs+1
    a    R0, R4
    mov  R2, R0
    mpy  R8, R0
    c    R2, @LoadBase+2            ; $0064
    jeq  GuessWasBase
    s    R4, R1
    jmp  TestGuess

    GuessWasBase:
    s    R4, R1

    LowerGuess:
    dec  R2
    s    R9, R1

    TestGuess:
    jgt  LowerGuess

    ; The divisor times the digit comes off the dividend
    mov  R2, R2
    jeq  StoreQuotientDigit
    clr  R3
    mov  R6, R4
    a    R6, R11

    SubtractProduct:
    mov  R0, R3
    movb @FloatError(R4), @GplWs+1
    mpy  R2, R0
    a    R3, R1
    div  @LoadBase+2, R0            ; $0064
    sb   @GplWs+3, *R11
    jgt  NextProductDigit
    jeq  NextProductDigit
    ab   @LoadBase+3, *R11          ; $64
    inc  R0

    NextProductDigit:
    dec  R11
    dec  R4
    jgt  SubtractProduct
    sb   @GplWs+1, *R11
    jgt  StoreQuotientDigit
    jeq  StoreQuotientDigit

    ; The digit was still 1 too large, so the divisor goes back once
    dec  R2
    mov  R6, R4
    a    R6, R11

    AddDivisorBack:
    ab   @FloatError(R4), *R11
    cb   *R11, @LoadBase+3          ; $64
    jl   NextDivisorDigit
    sb   @LoadBase+3, *R11          ; $64
    ab   @AddNumbers::MoveDigitDown+3, @-1(R11); $01

    NextDivisorDigit:
    dec  R11
    dec  R4
    jgt  AddDivisorBack

    StoreQuotientDigit:
    movb @GplWs+5, @FloatError(R5)
    inc  R11
    inc  R5
    jlt  NextQuotientDigit
    b    @NormalizeNumber
.endproc

;; The first digit of a fraction that rounds up: 50, half of 100.
RoundingHalf:
    .byte $32

;; <ConvertToInteger>'s error code.
IntegerOverflow:
    .byte $03

;; Reads the digits of an exponent for <ConvertToNumber>, whose registers it shares.
;;
;; In: R3 = the routine that gets a character.
;; Out: R4 = the exponent; R8 = the character after it, less '0'. With no digits, and for an exponent out of
;; range, it returns to <ConvertToNumber>'s caller.
.proc ReadExponent
    clr  R4
    clr  R0
    mov  R11, R9
    jmp  ReadDigit

    NextDigit:
    mpy  @LoadTen+2, R4             ; $000A
    mov  R4, R4
    jne  TooLarge
    inc  R0
    a    R8, R5
    mov  R5, R4
    jlt  TooLarge

    ReadDigit:
    bl   *R3
    ai   R8, -'0'

    LoadTen:
    ci   R8, 10
    jl   NextDigit
    mov  R0, R0
    jeq  Return
    b    *R9

    TooLarge:
    ; The exponent is out of range: the rest of its digits go by
    li   R9, PastDigits
    jmp  ReadDigit

    Zero:
    b    @NormalizeNumber::Zero

    Return:
    b    *R10

    PastDigits:
    dec  R6
    mov  R6, @StringPointer
    c    R12, R2
    jeq  Zero
    mov  R1, @FloatExponent
    b    @FloatFault::OutOfRange
.endproc

;; Converts a string to a number, from GROM or VDP RAM by <GromFlag>.
.proc ConvertToNumberFrom
    movb @GromFlag, R3
    jeq  ConvertToNumber
    li   R3, GetGromCharacter
    jmp  ConvertToNumber::Convert
.endproc

;; Converts a string in VDP RAM to a number.
;;
;; In: StringPointer = the string's address.
;; Out: Fac = the number; StringPointer = the address after it; FloatError = 1 for an overflow.
;; Also: CSN (TIEA81, TIGPL)
.proc ConvertToNumber
    li   R3, GetVdpCharacter

    Convert:
    mov  R11, R10
    mov  @StringPointer, R6
    bl   *R3

    ; A sign, which R7 keeps
    clr  R7
    mov  R6, R2
    ci   R8, '+'
    jeq  AfterSign
    ci   R8, '-'
    jne  SkipZeros
    seto R7

    AfterSign:
    inc  R2

    SkipZero:
    bl   *R3

    SkipZeros:
    ci   R8, '0'
    jeq  SkipZero
    movb R7, @FloatSign

    ; The digits before the point: R12 has the first one's place and R7 counts them, less one
    mov  R6, R12
    dec  R12
    seto R7
    jmp  CountDigits

    CountDigit:
    inc  R7
    bl   *R3

    CountDigits:
    ci   R8, '0'
    jl   Point
    ci   R8, '9'
    jle  CountDigit

    Point:
    ci   R8, '.'
    jne  Exponent
    inc  R2
    mov  R7, R7
    jlt  SkipFractionZeros
    jmp  SkipFraction

    SkipFractionZero:
    dec  R7

    SkipFractionZeros:
    bl   *R3
    ci   R8, '0'
    jeq  SkipFractionZero
    dec  R6
    mov  R6, R12

    SkipFraction:
    bl   *R3
    ci   R8, '0'
    jl   FractionEnds
    ci   R8, '9'
    jle  SkipFraction

    FractionEnds:
    c    R6, R2
    jeq  ReadExponent::Zero

    Exponent:
    ; R2 has the end of the digits, and R4 the exponent after an E
    mov  R6, R2
    clr  R4
    dec  R2
    clr  R1
    ci   R8, 'E'
    jne  BuildNumber
    bl   *R3
    ci   R8, '+'
    jeq  GetExponent
    ci   R8, '-'
    jne  NoSign
    dec  R1
    jmp  GetExponent

    NoSign:
    dec  R6

    GetExponent:
    bl   @ReadExponent
    movb R1, R1
    jeq  BuildNumber
    neg  R4

    BuildNumber:
    dec  R6
    mov  R6, @StringPointer
    c    R12, R2
    jeq  ReadExponent::Zero

    ; Half the exponent of ten is the base 100's, and R7's sign bit says whether a digit is the first of its pair
    ai   R4, $80
    clr  R1
    a    R7, R4
    mov  R4, R7
    sra  R4, 1
    mov  R4, @FloatExponent
    src  R7, 1
    li   R5, 8
    li   R0, Fac+1
    mov  R12, R6

    NextCharacter:
    c    R6, R2
    jeq  StorePair
    bl   *R3
    ci   R8, '.'
    jeq  NextCharacter
    ai   R8, -'0'
    inv  R7
    jlt  SecondOfPair
    mpy  @ReadExponent::LoadTen+2, R8; $000A
    movb @GplWs+19, R1
    jmp  NextCharacter

    SecondOfPair:
    ab   @GplWs+17, R1

    StorePair:
    movb R1, *R0+
    clr  R1
    dec  R5
    jne  NextCharacter
    b    @RoundNumber::Round
.endproc

;; <OpXml>'s routines $10-$1B, for conversions and BASIC.
XmlTable1:
    .dbyt ConvertToNumber                   ; CSN
    .dbyt ConvertToNumberFrom               ; CSN from GROM or VDP RAM
    .dbyt ConvertToInteger                  ; CFI
    .dbyt PushValueForGpl::ReadNameForGpl
    .dbyt PushValueForGpl::FindValueForGpl
    .dbyt PushValueForGpl::AssignValueForGpl
    .dbyt FindSymbolForGpl
    .dbyt PushValueForGpl                   ; VPUSH
    .dbyt PopValue                          ; VPOP
    .dbyt SearchCards
    .dbyt SearchGroms
    .dbyt GetCharacterForGpl

;; Converts <Fac> to an integer, rounded to the nearest one, and up from a half.
;;
;; Out: Fac = the integer; FloatError = 3 when it isn't in the range -32768 to 32767.
;; Also: CFI (TIEA81, TIGPL)
.proc ConvertToInteger
    mov  @Fac, R4
    jeq  FinishInteger::Return
    clr  R0
    li   R2, Fac+1
    clr  R3
    abs  @Fac
    clr  R5

    ; The exponent says how many digits come before the point
    movb @Fac, R5
    ci   R5, $3F00
    jlt  FinishInteger::StoreInteger
    jeq  RoundFraction
    ci   R5, $4100
    jlt  LastDigit
    jeq  SecondDigit
    ci   R5, $4200
    jh   FinishInteger::OutOfRange
    movb *R2+, @GplWs+1
    mpy  @RadixWord, R0
    mov  R1, R0

    SecondDigit:
    movb *R2+, @GplWs+7
    a    R3, R0
    mpy  @RadixWord, R0
    mov  R0, R0
    jne  FinishInteger::OutOfRange
    mov  R1, R0
    jlt  FinishInteger::OutOfRange

    LastDigit:
    movb *R2+, @GplWs+7
    a    R3, R0

    RoundFraction:
    cb   *R2+, @RoundingHalf
    jlt  FinishInteger::CheckRange
    jgt  FinishInteger

    ; Just a half, or more by the digits after it, which matters for a negative number
    mov  R4, R4
    jgt  FinishInteger

    NextFraction:
    movb *R2+, R3
    jne  FinishInteger
    ci   R2, Fac+8
    jl   NextFraction
    jmp  FinishInteger::CheckRange
.endproc

;; 100, the base of the numbers.
RadixWord:
    .dbyt $0064

;; Rounds up, checks the range and puts the sign in for <ConvertToInteger>.
.proc FinishInteger
    inc  R0

    CheckRange:
    ci   R0, $8000
    jl   SetSign
    jh   OutOfRange
    mov  R4, R4
    jlt  Negate

    OutOfRange:
    movb @IntegerOverflow, @FloatError
    b    *R11

    SetSign:
    inv  R4
    jlt  StoreInteger

    Negate:
    neg  R0

    StoreInteger:
    mov  R0, @Fac

    Return:
    b    *R11
.endproc

;; The bit of R14's flags that <VerifyTape> sets, for the code it shares with <VerifyTape::ReadTape> to compare.
VerifyFlag:
    .dbyt $0010

;; Writes a block of VDP RAM to the cassette, for <OpInputOutput>.
;;
;; A tape has 768 zero bytes, a byte $FF, the number of records twice, then each record twice: eight zero bytes, a byte
;; $FF, 64 bytes of data and their sum. The level changes where each bit starts, and once more in the middle of a 1.
;;
;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
.proc WriteTape
    clr  R0
    li   R2, 768
    li   R8, $1E19                  ; sbz 25, the tape's output, which the XOR turns into sbo 25 and back
    li   R3, TAPE_WRITE_TIMER
    bl   @SetUpTape
    li   R0, WriteTapeByte

    EnableInterrupts:
    limi 1

    WriteLeader:
    clr  R4
    bl   *R0
    dec  R2
    jne  WriteLeader

    ; The mark, and the number of records twice
    seto R4
    bl   *R0
    mov  R5, R4
    swpb R4
    bl   *R0
    mov  R5, R4
    swpb R4
    bl   *R0

    ; A record, whose first copy R9 has 0 for
    clr  R9

    WriteRecord:
    li   R2, 8

    WriteZeros:
    clr  R4
    bl   *R0
    dec  R2
    jne  WriteZeros
    seto R4
    bl   *R0
    movb @GplWs+21, *R15
    li   R2, 64
    movb R10, *R15
    clr  R7

    WriteData:
    clr  R4
    movb @VDP_READ_DATA(R15), R4
    a    R4, R7
    bl   *R0
    dec  R2
    jne  WriteData
    mov  R7, R4
    bl   *R0
    inv  R9
    jne  WriteRecord
    ai   R10, $0040
    dec  R5
    jne  WriteRecord

    LastBit:
    jmp  LastBit                    ; waits for the timer
    b    @EndTape
.endproc

;; Prepares for the cassette's routines: the interrupts are off but for the timer's.
;;
;; In: R0 = 0 to read VDP RAM and $4000 to write it; R1 = the operands' address;
;; R3 = the timer's value, and 1 to set it.
;; Out: R5 = the number of 64-byte records; R0 and R10 = the VDP RAM address, with R0's $4000; R1 = 0.
.proc SetUpTape
    mov  *R1+, R5
    ai   R5, 63
    srl  R5, 6
    soc  *R1, R0
    mov  R0, R10
    movb @GplWs+1, *R15
    clr  R1
    clr  R12
    movb R0, *R15
.if TI99_4
    soc  @TimerFlag, R14
.else
    soc  @PowerUp::LoadStart+2, R14 ; $0020
.endif
    sbz  VDP_INTERRUPT
    sbz  INTERRUPT_12
    ldcr R3, 15
    sbz  TIMER_MODE
    sbz  PERIPHERAL_INTERRUPT
    sbo  TIMER_INTERRUPT
    b    *R11
.endproc

;; Writes a byte to the cassette, a bit at each two of the timer's interrupts.
;;
;; In: R4 = the byte, in the high half; R8 = the instruction that sets the output's level.
.proc WriteTapeByte
    li   R6, 8
    inv  R4

    WaitForBit:
    jmp  WaitForBit                 ; the interrupt goes on after this
    x    R8
    xor  @WriteTape::EnableInterrupts, R8; $0300

    WaitForMiddle:
    jmp  WaitForMiddle              ; and after this
    mov  R4, R4
    jlt  NextBit
    x    R8
    xor  @WriteTape::EnableInterrupts, R8; $0300

    NextBit:
    sla  R4, 1
    dec  R6
    jne  WaitForBit
    b    *R11
.endproc

;; The timer's interrupt for the cassette's routines: goes on after a jump that waits for it, or to the address in R6
;; when none waits or a read has run out of time.
.proc TapeInterrupt
    sbz  TIMER_MODE
    sbo  TIMER_INTERRUPT
    mov  R1, R1
    jlt  Abandon
    lwpi InterruptWs
    c    *R14, @WriteTapeByte::WaitForMiddle; $10FF
    jne  Abandon
    inct R14

    Return:
    rtwp

    Abandon:
    lwpi InterruptWs
    mov  @GplWs+12, R14
    jmp  Return
.endproc

;; <GplStatus> while the tape's records are read, an error found after its start.
TapeFoundStatus:
    .byte $21
    .byte $00

;; Compares the cassette with a block of VDP RAM, for <OpInputOutput>.
;;
;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
;; Out: GplStatus = the condition bit for a difference or an error, as <TapeFoundStatus> has it once the
;; tape was found; 0 when they match.
.proc VerifyTape
    soc  @VerifyFlag, R14
    clr  R0
    jmp  Read

    ;; Reads the cassette to a block of VDP RAM, for <OpInputOutput>.
    ;;
    ;; In: R1 = the address of the operands, the number of bytes and the VDP RAM address.
    ;; Out: GplStatus = the condition bit for an error.
    ReadTape:
    szc  @VerifyFlag, R14
    li   R0, VDP_WRITE

    Read:
    li   R3, TAPE_READ_TIMER
    bl   @SetUpTape
    mov  R10, R7

    ; R0 is 0 until the tape's start is found
    clr  R0

    SetNotFound:
    movb @SetNotFound+1, @GplStatus ; $20

    FindRecord:
    li   R8, 30000
    limi 1

    LoadAgain:
    li   R6, Again

    AgainWithTimer:
    li   R3, TAPE_READ_TIMER

    Again:
    ; A run of zeros: 48 of them for a record, and 96 for the tape's start
    andi R1, $00FF
    dec  R8
    jeq  EndTape
    li   R2, 48
    mov  R0, R0
    jne  NextZero
    a    R2, R2

    NextZero:
    bl   @ReadTapeBit
    jmp  CountZero
    jmp  Again

    CountZero:
    dec  R2
    jne  NextZero

    ; The time of eight bits gives the timer five eighths of a bit
    li   R9, $7FFF
    li   R8, 8
    ldcr R9, 15
    sbz  TIMER_MODE
    sbo  TIMER_INTERRUPT

    WaitForChange:
    bl   @TestTapeLevel
    jmp  CountChange
    jmp  WaitForChange

    CountChange:
    dec  R8
    jne  WaitForChange
    sbo  TIMER_MODE
    stcr R3, 15
    s    R3, R9
    mov  R9, R3
    sla  R9, 2
    a    R9, R3
    srl  R3, 6
    ori  R3, 1
    li   R10, FindMark
    ci   R3, $1F
    jlt  AgainWithTimer
    b    @ReadTapeBit::WaitForLevel

    FindMark:
    ; The mark is eight ones
    bl   @ReadTapeBit
    jmp  FindMark
    li   R2, 7

    NextOne:
    bl   @ReadTapeBit
    jmp  Again
    dec  R2
    jne  NextOne
    li   R6, BadRecord
    mov  R0, R0
    jne  ReadRecord

    ; The number of records comes twice, and can't be more than the block has room for
    movb @TapeFoundStatus, @GplStatus
    mov  R7, R0
    clr  R7
    bl   @ReadTapeByte
    c    R5, R4
    jl   EndTape
    mov  R4, R5
    inc  R5
    neg  R7
    bl   @ReadTapeByte
    jne  EndTape
    jmp  CountRecord

    CheckSum:
    ; The data's sum, then its check byte
    andi R7, $00FF
    neg  R7
    bl   @ReadTapeByte
    jeq  GoodRecord

    BadRecord:
    ; The second copy, which a negative R5 says it reads, is the last chance
    mov  R5, R5
    jlt  EndTape
    movb @GplWs+1, *R15
    neg  R5
    movb R0, *R15
    jmp  FindRecord

    GoodRecord:
    ; The second copy of a good record goes by
    mov  R5, R5
    jlt  NextRecord
    li   R2, 73

    SkipByte:
    li   R6, SkipNext
    bl   @ReadTapeByte

    SkipNext:
    dec  R2
    jne  SkipByte

    NextRecord:
    ai   R0, 64
    movb @GplWs+1, *R15
    abs  R5
    movb R0, *R15

    CountRecord:
    clr  R7
    dec  R5
    jne  FindRecord
    jmp  Good

    ReadRecord:
    li   R2, 64
    clr  R7

    NextByte:
    bl   @ReadTapeByte
    swpb R4
    coc  @VerifyFlag, R14
    jne  StoreByte

    ; The last record may have bytes from after the block, so a difference in its first copy
    ; doesn't count
    sb   @VDP_READ_DATA(R15), R4
    jeq  CountByte
    ci   R5, 1
    jeq  CountByte
    jmp  BadRecord

    StoreByte:
    movb R4, @VDP_WRITE_DATA(R15)

    CountByte:
    dec  R2
    jne  NextByte
    jmp  CheckSum

    Good:
    movb @Read+2, @GplStatus        ; $00
.endproc

;; Ends the cassette's routines, with the interrupts back as they were.
.proc EndTape
    szc  @VerifyFlag, R14
.if TI99_4
    szc  @TimerFlag, R14
.else
    szc  @PowerUp::LoadStart+2, R14 ; $0020
.endif
    sbz  TIMER_INTERRUPT
    sbo  INTERRUPT_12
    sbo  PERIPHERAL_INTERRUPT
    sbo  VDP_INTERRUPT
    b    @Interpreter::Next
.endproc

;; Reads a bit from the cassette: waits for the timer, looks for a change in the middle of the bit, and starts the timer
;; again at the change that starts the next bit.
;; It returns to the next instruction for a 0, and past it for a 1.
;;
;; In: R1 = the level; R3 = the timer's value, and 1 to set it.
.proc ReadTapeBit
    mov  R11, R10

    WaitForTimer:
    jmp  WaitForTimer
    bl   @TestTapeLevel
    inct R10

    WaitForStart:
    ori  R1, $FF00                  ; the timer now runs out of time

    WaitForLevel:
    czc  @VerifyTape::Again+2, R1   ; $00FF
    jeq  WaitForHigh

    WaitForLow:
    tb   TAPE_INPUT
    jne  StartTimer
    jmp  WaitForLow

    WaitForHigh:
    tb   TAPE_INPUT
    jne  WaitForHigh

    StartTimer:
    ldcr R3, 15
    sbz  TIMER_MODE
    sbo  TIMER_INTERRUPT
    andi R1, $00FF
    xor  @VerifyTape::Again+2, R1   ; $00FF
    b    *R10
.endproc

;; Reads a byte from the cassette.
;;
;; Out: R4 = the byte; R7 = the sum with it added.
.proc ReadTapeByte
    li   R8, 8
    clr  R4
    mov  R11, R9

    NextBit:
    sla  R4, 1
    bl   @ReadTapeBit
    jmp  CountBit

    One:
    inc  R4

    CountBit:
    dec  R8
    jne  NextBit
    a    R4, R7
    b    *R9
.endproc

;; Looks for a change of the cassette's level.
;; It returns to the next instruction, with R1 changed, for a change, and past it for none.
;;
;; In: R1 = the level.
.proc TestTapeLevel
    tb   TAPE_INPUT
    jeq  High
    czc  @VerifyTape::Again+2, R1   ; $00FF
    jeq  Same

    Changed:
    xor  @VerifyTape::Again+2, R1   ; $00FF
    b    *R11

    High:
    czc  @VerifyTape::Again+2, R1   ; $00FF
    jeq  Changed

    Same:
    inct R11
    b    *R11
.endproc

;; The byte $65 that marks a string's entry on the value stack.
StringMark:
    .dbyt $6500

;; Looks for a name in TI BASIC's symbol table, for a GPL program.
;;
;; In: Fac = the name; Fac+15 = its length.
;; Out: GplStatus = the condition bit when it's there; Fac = its entry's address.
.proc FindSymbolForGpl
    bl   @FindSymbol
    .dbyt Interpreter::ClearCondition; where to go when it isn't there
    b    @OpCompareGreaterOrEqual::SetCondition
.endproc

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
.proc FindSymbol
    mov  @SymbolTable, R4
    jeq  NotFound
    movb @Fac+15, R3
    clr  R7

    NextSymbol:
    inc  R4
    movb @GplWs+9, *R15
    nop
    movb R4, *R15
    li   R10, VdpReadData
    cb   *R10, R3
    jeq  SameLength
    movb *R10, R6
    nop
    movb *R10, @GplWs+13

    NextInList:
    mov  R6, R4
    jne  NextSymbol

    NotFound:
    mov  *R11, R11
    b    *R11

    SameLength:
    movb *R10, R6
    nop
    movb *R10, @GplWs+13
    nop
    movb *R10, R5
    movb R3, @GplWs+15
    movb *R10, R2
    movb R2, *R15
    nop
    movb R5, *R15
    li   R2, Fac

    CompareCharacter:
    cb   *R10, *R2+
    jne  NextInList
    dec  R7
    jgt  CompareCharacter
    dec  R4
    mov  R4, @Fac
    b    @ResetVector+2(R11)
.endproc

;; <PushValue> for a GPL program.
.proc PushValueForGpl
    li   R6, PushValue
    jmp  CallForGpl

    ;; <AssignValue> for a GPL program.
    AssignValueForGpl:
    li   R6, AssignValue
    jmp  CallForGpl

    ;; <ReadName> for a GPL program.
    ReadNameForGpl:
    li   R6, ReadName
    jmp  CallForGpl

    ;; <FindValue> for a GPL program.
    FindValueForGpl:
    li   R6, FindValue

    CallForGpl:
    ; The routine at R6 gets the parser's registers, and may read GROM
    mov  R11, R7
    bl   @OpCall::PushGromAddress
    bl   @LoadParserState
    inct R9
    mov  R7, *R9
    bl   *R6
    mov  *R9, R7
    dect R9
    bl   @SaveParserState
    bl   @OpReturn::PopGromAddress
    b    *R7
.endproc

;; Finds where a variable's value is, with the array element's subscripts from the program.
;;
;; In: Fac = the symbol's address; R8 = the character after the name.
;; Out: Fac+4 = the value's address, or the string's; Fac+2 = <StringMark> for a string, or 0; Fac = the address of a
;; string's pointer; Fac+6 = a string's length.
.proc FindValue
    inct R9
    mov  R11, *R9
    mov  @Fac, @Fac+4
    a    @AssignValue::SymbolHeaderSize, @Fac+4; $0006
.if TI99_4
    bl   @ReadVdpIndirect
    .dbyt Fac
.else
    bl   @ReadSymbolFlags
.endif
    jlt  String
    clr  @Fac+2

    TestSubscript:
    ci   R8, TOKEN_LEFT_PARENTHESIS << 8
    jeq  Array

    Return:
    mov  *R9, R11
    dect R9
    b    *R11

    String:
    ci   R8, TOKEN_LEFT_PARENTHESIS << 8
    jeq  Array

    SetString:
    mov  @StringMark, @Fac+2

    ReadString:
    mov  @Fac+4, R3
    mov  R3, @Fac
    bl   @ReadVdpIndirect::ReadVdp
    movb @VdpReadData, @GplWs+3
    mov  R1, @Fac+4

    ; A string's length is the byte before it
    mov  R1, R3
    jeq  SetLength
    dec  R3
    bl   @ReadVdpIndirect::ReadVdp
    srl  R1, 8

    SetLength:
    mov  R1, @Fac+6
    jmp  Return

.if TI99_4 = 0
    StringSpaceRequest:
    .dbyt REQUEST_STRING_SPACE
.endif

    Array:
    ; The number of dimensions, from the flags
    sla  R1, 5
    srl  R1, 13
    mov  R1, @Fac+2
    clr  R2

    NextSubscript:
    mov  R2, @Fac+6
    bl   @GetCharacter
    bl   @PushAndParse
    .dbyt TOKEN_LEFT_PARENTHESIS << 8; the subscript ends at a comma or a parenthesis
    cb   @Fac+2, @StringMark
    jhe  GoSyntaxError
    clr  @FloatError
    bl   @ConvertToInteger
    movb @FloatError, R4
    jne  BadSubscript
    mov  @Fac, R5
    bl   @PopValue
    bl   @ReadVdpIndirect
    .dbyt Fac+4
    movb @VdpReadData, @GplWs+3
    c    R5, R1
    jh   BadSubscript
    movb @OptionBase, R4
    jeq  BaseZero
    dec  R5
    jlt  BadSubscript
    jmp  AddSubscript

    BaseZero:
    inc  R1

    AddSubscript:
    mpy  @Fac+6, R1
    a    R5, R2
    inct @Fac+4
    dec  @Fac+2
    jeq  LastSubscript
    ci   R8, TOKEN_COMMA << 8
    jeq  NextSubscript

    GoSyntaxError:
    b    @SyntaxError

    LastSubscript:
    ci   R8, TOKEN_RIGHT_PARENTHESIS << 8
    jne  GoSyntaxError
    bl   @GetCharacter
    bl   @ReadVdpIndirect
    .dbyt Fac
    jlt  StringElement
    sla  R2, 3
    a    R2, @Fac+4
    jmp  Return

    StringElement:
    sla  R2, 1
    a    R2, @Fac+4
    jmp  SetString

    BadSubscript:
    li   R0, ERROR_BAD_SUBSCRIPT

    GoServices:
    b    @SyntaxError::RequestService
.endproc

;; Stops with the error for a string in place of a number, or the other way around.
.proc Mismatch
    li   R0, ERROR_STRING_NUMBER_MISMATCH
    jmp  FindValue::GoServices
.endproc

;; Reads a variable's name from the program, and looks for it in the symbol table.
;;
;; In: R8 = the name's first character.
;; Out: Fac = the symbol's address; R8 = the character after the name.
.proc ReadName
    clr  @Fac+15
    li   R2, Fac
    mov  R11, R1

    NextCharacter:
    movb R8, *R2+
    inc  @Fac+15
    bl   @GetCharacter
    jgt  NextCharacter
    bl   @FindSymbol
    .dbyt FindValue::GoSyntaxError
    b    *R1
.endproc

;; Assigns a value to a variable.
;;
;; In: Fac = the value; the value stack = the variable, by <FindValue>, which it takes off.
;;
;; Also: ASSGNV (TIEA81)
.proc AssignValue
    mov  R11, R10
    bl   @PopArgument
    bl   @ReadVdpIndirect
    .dbyt Arg
.if TI99_4
    movb R1, R5
.endif
    cb   @Arg+2, @StringMark
    jeq  AssignString
    cb   @Fac+2, @StringMark
    jhe  Mismatch
.if TI99_4
    sla  R5, 2
    joc  FindValue::GoSyntaxError
.endif
    li   R2, 8
    jmp  AssignNumber

    AssignString:
    cb   @Fac+2, @StringMark
    jne  Mismatch

    ; The variable's old string has no owner any more
    mov  @Arg+4, R1
    jeq  OwnString
    bl   @ReadVdpIndirect
    .dbyt Arg
    movb @VdpReadData, @GplWs+3
    mov  R1, @Arg+4
.if TI99_4 = 0
    c    R1, @Fac+4
    jeq  Return
.endif
    clr  R6
    bl   @SetStringOwner

    OwnString:
    mov  @Fac+6, R4
    jeq  SetPointer
    mov  @Fac, R3
    ci   R3, TEMPORARY_STRING       ; no variable has it, so this one can
    jne  CopyString

    TakeString:
    mov  @Fac+4, R4

    SetOwner:
    mov  @Arg, R6
    mov  R4, R1
    bl   @SetStringOwner

    SetPointer:
    mov  @Arg, R1
    mov  R4, R6
    bl   @SetStringOwner::WriteVdpWord

    Return:
    b    *R10

    CopyString:
    ; Another variable's string is copied, to space that <BasicServices> finds
    mov  @Fac+6, @StringSize
.if TI99_4
    mov  @Interrupt::GetHandset+2, @BasicError; $0007
.else
    mov  @FindValue::StringSpaceRequest, @BasicError; $0007
.endif
    bl   @PushValue
    mov  R10, @Fac
    bl   @CallServices

    SymbolHeaderSize:
    .dbyt 6                         ; <CallServices> returns past this
    mov  @Fac, R10
    bl   @PopValue
    mov  @Fac+4, R3
    mov  @NewString, R5
    mov  R5, R4
    mov  @Fac+6, R2
    ori  R5, VDP_WRITE

    CopyCharacter:
    bl   @ReadVdpIndirect::ReadVdp
    movb @GplWs+11, *R15
    nop
    movb R5, *R15
    inc  R5
    movb R1, @VdpWriteData
    inc  R3
    dec  R2
    jgt  CopyCharacter
    jmp  SetOwner

    AssignNumber:
    mov  @Arg+4, R5
    movb @GplWs+11, *R15
    ori  R5, VDP_WRITE
    movb R5, *R15
    li   R4, Fac

    StoreByte:
    movb *R4+, @VdpWriteData
    dec  R2
    jgt  StoreByte
    b    *R10
.endproc

;; <GetCharacter> for a GPL program.
.proc GetCharacterForGpl
    mov  R11, R12
    bl   @OpCall::PushGromAddress
    bl   @GetCharacter
    movb R8, @CurrentToken
    bl   @OpReturn::PopGromAddress
    b    *R12
.endproc

;; Reads a byte of VDP RAM at the address in a variable, which the word after the call names.
;;
;; Out: R1 = the byte, in the high half; R3 = the address; the VDP's address = the next byte's.
.proc ReadVdpIndirect
    mov  *R11+, R3
    mov  *R3, R3

    ;; Reads a byte of VDP RAM.
    ;;
    ;; In: R3 = the address.
    ;; Out: R1 = the byte, in the high half; the VDP's address = the next byte's.
    ReadVdp:
    movb @GplWs+7, *R15
    nop
    movb R3, *R15
    nop
    movb @VdpReadData, R1
    b    *R11
.endproc

;; Reads a number from VDP RAM.
;;
;; In: Fac+4 = its address.
;; Out: Fac = the number.
.proc LoadValue
    movb @Fac+5, *R15
    li   R2, 8
    movb @Fac+4, *R15
    li   R3, Fac

    NextByte:
    movb @VdpReadData, *R3+
    dec  R2
    jgt  NextByte
    b    *R11
.endproc

;; Writes the address of a string's pointer in front of the string, or 0 for none.
;;
;; In: R1 = the string's address; R6 = the pointer's address.
.proc SetStringOwner
    ai   R1, -3

    ;; Writes a word to VDP RAM.
    ;;
    ;; In: R1 = the address; R6 = the word.
    WriteVdpWord:
    movb @GplWs+3, *R15
    ori  R1, VDP_WRITE
    movb R1, *R15
    nop
    movb R6, @VdpWriteData
    movb @GplWs+13, @VdpWriteData
    b    *R11
.endproc

;; The return address for <ExecuteProgram>'s statements, less 2.
AfterStatement:
    .dbyt ExecuteProgram::StringType

;; GPL's PARSE. Evaluates an expression, and goes on in GROM after the instruction's operand.
;;
;; In: CurrentToken = the token; the operand = the level, a token: it stops at the ones up to it.
;; Out: Fac = the value.
.proc ParseForGpl
    bl   @LoadParserState

    ; The GROM address goes on the stack with its first bit set, for a return to GPL
    movb @ResetVector+2(R13), R11
    movb @ResetVector+2(R13), @GplWs+23
    ai   R11, $7FFF

    ;; Evaluates an expression.
    ;;
    ;; In: R8 = the token; the byte after the call = the level, and it returns past that word.
    Parse:
    inct R9
    ci   R9, PARSER_STACK_END
    jh   GoStackFull
    mov  R11, *R9

    ParseToken:
    movb R8, R7
    jlt  Token
    b    @ValueVariable

    Token:
    ; The tokens from ( on have an entry in a table: a routine, or with the first bit set a GPL routine
    bl   @GetCharacter

    RequestMemory:
    srl  R7, 7
    ai   R7, -2 * TOKEN_LEFT_PARENTHESIS
    ci   R7, 2 * ($DD - TOKEN_LEFT_PARENTHESIS)
    jh   ContinueForGpl::Operator
    mov  @ValueTable(R7), R7
    jgt  ContinueForGpl::GoRoutine

    CallGpl:
    andi R7, $7FFF
    a    @GplRoutines, R7

    GoToGpl:
    bl   @SaveParserState
    movb R7, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+15, @GROM_WRITE_ADDRESS(R13)
    b    @Interpreter::ClearCondition

    GoStackFull:
    b    @PushValue::MemoryFull
.endproc

;; GPL's CONT. Goes on with an expression after a GPL routine has evaluated a part of it.
.proc ContinueForGpl
    bl   @LoadParserState

    Continue:
    ; The level, in this ROM or in GROM
    mov  *R9, R6
    jgt  TestLevel
    andi R6, $7FFF
    movb R6, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+13, @GROM_WRITE_ADDRESS(R13)
    mov  R13, R6

    TestLevel:
    cb   *R6, R8
    jhe  EndStatement::Return
    ci   R8, TOKEN_CONCATENATE << 8
    jeq  Concatenate
    srl  R8, 7
    ai   R8, -2 * TOKEN_EQUAL
    ci   R8, 2 * ($C6 - TOKEN_EQUAL)

    Operator:
    jh   SyntaxError
    mov  @OperatorTable(R8), R7
    clr  R8
    bl   @GetCharacter

    GoRoutine:
    b    *R7

    Concatenate:
    li   R0, REQUEST_CONCATENATE
    jmp  SyntaxError::RequestService

    ReturnToGpl:
    dect R9
    ai   R7, $8001                  ; past the level, without the first bit
    jmp  ParseForGpl::GoToGpl
.endproc

;; GPL's EXEC. Runs a program's statements, or the one that was typed.
;;
;; In: LinePointer = the place in the line number table, which goes down from the first line; ProgramRuns = 0 for
;; a typed statement.
.proc ExecuteProgram
    bl   @LoadParserState
    clr  @BasicError
    mov  @ProgramRuns, R0
    jeq  Statement

    NextLine:
    ; An interrupt can come here
    limi 3
    limi 0
    clr  @ScreenTimeout
.if TI99_4
    cb   @HandsetStates, @StatementLet::Level+1; <HANDSET_SHIFT>, and C's place
    jeq  LineBreakpoint::Break

    ; SHIFT and C on the keyboard
    li   R12, KEY_SELECT
    ldcr @ExecuteProgram::NextLine+6, 3; column 0
    li   R12, KEY_ROWS
    stcr R0, 8
    czc  @ReadKeyboard::LoadShiftKey+2, R0; <SHIFT_KEY>
    jne  TestTrace
    li   R12, KEY_SELECT
    ldcr @ExecuteProgram::NextLine+3, 3; column 3
    li   R12, KEY_ROWS
    stcr R0, 8
    czc  @ReadKeyboard::LoadShiftKey+2, R0; C is in the same row
    jeq  LineBreakpoint::Break

    TestTrace:
.else
    bl   @ClearKeyEntry
    jeq  LineBreakpoint::Break
.endif

    ; TRACE
    movb @BasicFlags, R0
    sla  R0, 3
    jlt  Trace

    AfterTrace:
    mov  @LinePointer, @ProgramPointer

    ; The line's address, whose first bit is a breakpoint in VDP RAM
    bl   @GetCharacter
    jlt  LineBreakpoint

    SetPointer:
    movb R8, @ProgramPointer
    movb *R10, @ProgramPointer+1

    Statement:
    inct R9
    mov  @AfterStatement, *R9
    bl   @GetCharacter
    jlt  StatementToken
    b    @StatementLet

    StatementToken:
    mov  R8, R7
    bl   @GetCharacter::NextCharacter
    srl  R7, 7
    ai   R7, -2 * TOKEN_DISPLAY
    jgt  SyntaxError
    mov  @StatementTable+68(R7), R7

    GplStatement:
    jlt  ParseForGpl::CallGpl
    b    *R7

    StringType:
    .dbyt $0065                     ; never runs; $65 marks a string

    StatementEnds:
    mov  @ProgramRuns, R0
    jeq  SyntaxError::GoToServices
    s    @OperatorLess::Greater+2, @LinePointer; $0004
    c    @LinePointer, @FirstLine
    jhe  NextLine
    jmp  SyntaxError::GoToServices
.endproc

;; Ends a statement, which must have nothing after it.
.proc EndStatement
    movb R8, R8
    jne  SyntaxError

    ;; Returns to the address on the subroutine stack, in this ROM or in GROM.
    Return:
    mov  *R9, R7
    jlt  ContinueForGpl::ReturnToGpl
    dect R9
    b    @ResetVector+2(R7)
.endproc

;; GPL's RTNB. Returns to the parser from a GPL routine.
.proc ReturnForGpl
    bl   @LoadParserState
    jmp  EndStatement::Return
.endproc

.if TI99_4 = 0
;; Reads a symbol's flags, and stops with an error for a function of the program.
;;
;; In: Fac = the symbol's address.
;; Out: R1 = the flags, in the high half; R4 = the same; the status is theirs, so JLT finds a string.
.proc ReadSymbolFlags
    mov  R11, R2
    bl   @ReadVdpIndirect
    .dbyt Fac
    mov  R1, R4
    sla  R1, 2
    joc  SyntaxError
    mov  R4, R1
    b    *R2
.endproc

Unused1A08:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000
.endif

;; Stops at a line with a breakpoint, or for CLEAR.
.proc LineBreakpoint
    movb @GromFlag, R0
    jne  ExecuteProgram::SetPointer

    Break:
    li   R0, REQUEST_BREAK
    jmp  SyntaxError::RequestService
.endproc

;; Stops with the error for an incorrect statement.
.proc SyntaxError
    li   R0, ERROR_INCORRECT_STATEMENT

    ;; Goes to the GPL program at <BasicServices>.
    ;;
    ;; In: R0 = what it wants, for <BasicError>.
    RequestService:
    mov  R0, @BasicError

    GoToServices:
    mov  @BasicServices, R7
    b    @ParseForGpl::GoToGpl
.endproc

;; TI BASIC's STOP and END.
.proc StatementStop
    dect R9
    jmp  SyntaxError::GoToServices
.endproc

;; Has a warning shown for a number out of range, and goes on.
.proc Warning
    mov  @OperatorLess::Greater+2, @BasicError; <REQUEST_WARNING>
    li   R11, ContinueForGpl::Continue - 2
.endproc

;; Calls the GPL program at <BasicServices>, which returns past the word after the call.
;;
;; In: BasicError = what it wants.
.proc CallServices
    inct R9
    mov  R11, *R9
    jmp  SyntaxError::GoToServices
.endproc

;; Has a line's number shown.
.proc Trace
.if TI99_4
    mov  @HalfFound+2, @BasicError; <REQUEST_TRACE>
.else
    mov  @Interpreter::Next+2, @BasicError; <REQUEST_TRACE>
.endif
    li   R11, ExecuteProgram::AfterTrace - 2
    jmp  CallServices
.endproc

;; Evaluates a number in the program.
.proc ValueNumber
    mov  @ProgramPointer, @StringPointer
    swpb R8
    a    R8, @ProgramPointer
    clr  @FloatError
    bl   @SaveParserState::SaveStackPointer
    bl   @ConvertToNumberFrom
    bl   @LoadParserState
    c    @StringPointer, @ProgramPointer
    jne  SyntaxError
    bl   @GetCharacter
    movb @FloatError, R0
    jne  Warning
    b    @ContinueForGpl::Continue
.endproc

;; TI BASIC's GO, with TO or SUB after it.
.proc StatementGo
    clr  R3
    jmp  StatementOn::GoToOrSub
.endproc

;; TI BASIC's ON, with GOTO or GOSUB.
.proc StatementOn
    bl   @ParseForGpl::Parse

    GosubMark:
    .dbyt (TOKEN_COMMA << 8) + $66  ; $66 marks a GOSUB on the value stack
    bl   @CheckTypes::CheckNumber
    clr  @FloatError
    bl   @ConvertToInteger
    movb @FloatError, R0
    jne  BadValue
    mov  @Fac, R3
    jgt  TestStatement

    BadValue:
    li   R0, ERROR_BAD_VALUE

    GoServices:
    jmp  SyntaxError::RequestService

    TestStatement:
    ci   R8, TOKEN_GO << 8
    jne  TestGoto
    bl   @GetCharacter

    GoToOrSub:
    ci   R8, TOKEN_TO << 8
    jeq  StatementGoto::NextNumber
    ci   R8, TOKEN_SUB << 8
    jmp  IfGosub

    TestGoto:
    ci   R8, TOKEN_GOTO << 8
    jeq  StatementGoto::NextNumber
    ci   R8, TOKEN_GOSUB << 8

    IfGosub:
    jne  SyntaxError
    bl   @GetCharacter
    jmp  StatementGosub::Gosub

    GoSyntaxError:
    jmp  SyntaxError
.endproc

;; TI BASIC's GOSUB.
.proc StatementGosub
    clr  R3

    Gosub:
    ; The line goes on the value stack, for RETURN
    mov  @LinePointer, @Fac
    movb @StatementOn::GosubMark+1, @Fac+2; $66
    mov  R3, @Fac+6
    bl   @PushValue
    mov  @Fac+6, R3
    jmp  StatementGoto::Goto
.endproc

;; TI BASIC's GOTO.
.proc StatementGoto
    clr  R3

    Goto:
    ; In: R3 = which line of a list, or 0 or 1 for the first
    ci   R8, TOKEN_LINE_NUMBER << 8
    jne  StatementOn::GoSyntaxError
    bl   @GetCharacter
    movb R8, R0
    bl   @GetCharacter::NextCharacter
    dec  R3
    jgt  NextInList
    mov  @FirstLine, R1
    movb @GromFlag, R2
    jeq  InVdp
    movb R1, @GROM_WRITE_ADDRESS(R13)
    mov  R13, R2
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R13)
    jmp  FindLine

    InVdp:
    movb @GplWs+3, *R15
    li   R2, VdpReadData
    movb R1, *R15

    FindLine:
    ; The line number table has four bytes for a line, its number and its address
    c    R1, @LastLine
    jhe  BadLine
    cb   *R2, R0
    jne  SkipLowByte
    cb   *R2, R8
    jeq  Found

    SkipAddress:
    movb *R2, R3
    ai   R1, 4
    movb *R2, R3
    jmp  FindLine

    SkipLowByte:
    movb *R2, R3
    jmp  SkipAddress

    BadLine:
    li   R0, ERROR_BAD_LINE_NUMBER
    jmp  StatementOn::GoServices

    Found:
    inct R1
    mov  R1, @LinePointer
    dect R9
    b    @ExecuteProgram::NextLine

    NextInList:
    bl   @GetCharacter
    ci   R8, TOKEN_COMMA << 8
    jne  StatementOn::BadValue

    NextNumber:
    bl   @GetCharacter
    jmp  Goto

    GoSyntaxError:
    jmp  StatementOn::GoSyntaxError
.endproc

;; TI BASIC's RETURN.
.proc StatementReturn
    bl   @PopValue
    cb   @StatementOn::GosubMark+1, @Fac+2; $66
    jne  StatementReturn
    movb R8, R8
    jne  StatementGoto::GoSyntaxError
    mov  @Fac, @LinePointer
    b    @EndStatement::Return
.endproc

;; Has a function of the program evaluated.
.proc CallFunction
    li   R0, REQUEST_FUNCTION
    jmp  StatementOn::GoServices
.endproc

;; Evaluates a variable.
.proc ValueVariable
    bl   @ReadName
    bl   @ReadVdpIndirect
    .dbyt Fac
    sla  R1, 1
    jlt  CallFunction
    bl   @FindValue
    cb   @Fac+2, @ExecuteProgram::StringType+1; $65
    jeq  Done
    bl   @LoadValue

    Done:
    b    @ContinueForGpl::Continue
.endproc

;; TI BASIC's IF.
.proc StatementIf
    bl   @ParseForGpl::Parse

    LoopMark:
    .dbyt (TOKEN_COMMA << 8) + $67  ; $67 marks a FOR on the value stack
    bl   @CheckTypes::CheckNumber
    clr  R3
    ci   R8, TOKEN_THEN << 8
    jne  StatementGoto::GoSyntaxError
    neg  @Fac
    jne  StatementGoto::NextNumber

    ; False: past the line number, for ELSE
    bl   @GetCharacter
    ci   R8, TOKEN_LINE_NUMBER << 8
    jne  StatementGoto::GoSyntaxError
    inct @ProgramPointer
    bl   @GetCharacter
    ci   R8, TOKEN_ELSE << 8
    jeq  StatementGoto::NextNumber
    b    @EndStatement
.endproc

;; TI BASIC's LET, and an assignment without it.
.proc StatementLet
    bl   @ReadName
.if TI99_4
    bl   @ReadVdpIndirect
    .dbyt Fac
    sla  R1, 1
    jlt  StatementGoto::GoSyntaxError
.endif
    bl   @FindValue
    ci   R8, TOKEN_EQUAL << 8
    jne  StatementGoto::GoSyntaxError
    bl   @GetCharacter
    bl   @PushAndParse

    Level:
    .dbyt $8D30                     ; a level below any operator
    bl   @AssignValue
    b    @ContinueForGpl::Continue
.endproc

.if TI99_4 = 0
Unused1C0A:
    .dbyt $0000, $0000, $0000, $0000, $0000
.endif

;; TI BASIC's NEXT. A FOR has three entries on the value stack: the limit, the step, and the variable with
;; <StatementIf::LoopMark> and the line.
.proc StatementNext
    bl   @ReadName
    mov  @Fac, R4

    NextLoop:
    bl   @PopValue
    cb   @Fac+2, @StatementIf::LoopMark+1; $67
    jeq  TestVariable
    b    @PopValue::CantDoThat

    TestVariable:
    c    R4, @Fac
    jeq  SameVariable
    s    @LoadLoopOffset+2, @ValueStack; $0010
    jmp  NextLoop

    SameVariable:
    ; The variable's value and the step, whose sum it gets
    bl   @LoadValue
    bl   @SaveParserState
    bl   @AddNumbers::AddFromStack
    bl   @LoadParserState
    a    @LoadLoopOffset+2, @ValueStack; $0010
    bl   @AssignValue

    ; The limit against the new value, by the step's sign
    s    @PushValue+2, @ValueStack  ; $0008
    bl   @CompareNumbers::CompareStackFor
    stst R4
    jeq  Again
    mov  @ValueStack, R3

    LoadLoopOffset:
    ai   R3, 16
    bl   @ReadVdpIndirect::ReadVdp
    movb R1, R1
    jlt  StepIsNegative
    sla  R4, 1
    jgt  Done

    Again:
    ; The FOR's entries stay, and the program goes on after its line
    a    @PushValue::LoopSize, @ValueStack; $0018
    mov  @ValueStack, R3
    ai   R3, 6
    bl   @ReadVdpIndirect::ReadVdp
    movb @VdpReadData, @LinePointer+1
    movb R1, @LinePointer

    Done:
    b    @ContinueForGpl::Continue

    StepIsNegative:
    sla  R4, 1
    jgt  Again
    jmp  Done
.endproc

;; The statements' routines, by the token from $80. An entry with the first bit set is a GPL routine's place in the
;; table at <GplRoutines>.
StatementTable:
    .dbyt SyntaxError
    .dbyt SyntaxError                       ; ELSE
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt StatementIf                       ; IF
    .dbyt StatementGo                       ; GO
    .dbyt StatementGoto                     ; GOTO
    .dbyt StatementGosub                    ; GOSUB
    .dbyt StatementReturn                   ; RETURN
    .dbyt EndStatement::Return              ; DEF
    .dbyt EndStatement::Return              ; DIM
    .dbyt StatementStop                     ; END
    .dbyt $8000                             ; FOR
    .dbyt StatementLet                      ; LET
    .dbyt $8002                             ; BREAK
    .dbyt $8004                             ; UNBREAK
    .dbyt $8006                             ; TRACE
    .dbyt $8008                             ; UNTRACE
    .dbyt $8016                             ; INPUT
    .dbyt EndStatement::Return              ; DATA
    .dbyt $8012                             ; RESTORE
    .dbyt $8014                             ; RANDOMIZE
    .dbyt StatementNext                     ; NEXT
    .dbyt $800A                             ; READ
    .dbyt StatementStop                     ; STOP
    .dbyt $803E                             ; DELETE
    .dbyt EndStatement::Return              ; REM
    .dbyt StatementOn                       ; ON
    .dbyt $800C                             ; PRINT
    .dbyt $800E                             ; CALL
    .dbyt EndStatement::Return              ; OPTION
    .dbyt $8018                             ; OPEN
    .dbyt $801A                             ; CLOSE
    .dbyt SyntaxError                       ; SUB
    .dbyt $803C                             ; DISPLAY

;; The routines that start a value, by the token from (, in the same way.
ValueTable:
    .dbyt $801C                             ; (
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt $801E                             ; +
    .dbyt $8020                             ; -
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt SyntaxError
    .dbyt $8010                             ; a string in quotes
    .dbyt ValueNumber                       ; a number, or a string without quotes
    .dbyt SyntaxError                       ; a line number
    .dbyt $804A                             ; EOF
    .dbyt $8022                             ; ABS
    .dbyt $8024                             ; ATN
    .dbyt $8026                             ; COS
    .dbyt $8028                             ; EXP
    .dbyt $802A                             ; INT
    .dbyt $802C                             ; LOG
    .dbyt $802E                             ; SGN
    .dbyt $8030                             ; SIN
    .dbyt $8032                             ; SQR
    .dbyt $8034                             ; TAN
    .dbyt $8036                             ; LEN
    .dbyt $8038                             ; CHR$
    .dbyt $803A                             ; RND
    .dbyt $8040                             ; SEG$
    .dbyt $8046                             ; POS
    .dbyt $8044                             ; VAL
    .dbyt $8042                             ; STR$
    .dbyt $8048                             ; ASC

;; The operators' routines, by the token from =.
OperatorTable:
    .dbyt OperatorLess::Equal               ; =
    .dbyt OperatorLess                      ; <
    .dbyt OperatorLess::Greater             ; >
    .dbyt OperatorAdd                       ; +
    .dbyt OperatorSubtract                  ; -
    .dbyt OperatorMultiply                  ; *
    .dbyt OperatorDivide                    ; /
    .dbyt OperatorPower                     ; ^

;; TI BASIC's <, <= and <>.
.proc OperatorLess
    li   R2, 2
    ci   R8, TOKEN_GREATER << 8
    jne  OrEqual
    dect R2
    jmp  TwoTokens

    ;; TI BASIC's > and >=.
    Greater:
    li   R2, 4

    OrEqual:
    ci   R8, TOKEN_EQUAL << 8
    jne  CompareValues

    TwoTokens:
    bl   @GetCharacter
    jmp  Compare

    ;; TI BASIC's =.
    Equal:
    seto R2

    Compare:
    inc  R2

    CompareValues:
    ; R2 is 0 for =, 1 for <>, 2 for <, 3 for <=, 4 for > and 5 for >=
    inct R9
    mov  R2, *R9
    bl   @PushAndParse
    .dbyt TOKEN_GREATER << 8
    mov  *R9, R4
    dect R9
    movb @ComparisonTable(R4), R12
    sra  R12, 8
    bl   @CheckTypes
    jeq  CompareStrings
    bl   @CompareNumbers::CompareStackFor

    Branch:
    b    @IfGreaterOrEqual(R12)

    IfGreaterOrEqual:
    jgt  True

    IfEqual:
    jeq  True

    False:
    clr  R4
    jmp  SetResult

    IfNotEqual:
    jeq  False

    True:
    li   R4, $BFFF                  ; -1

    SetResult:
    li   R3, Fac
    mov  R4, *R3+
    clr  *R3+
    clr  *R3+
    clr  *R3+
    jmp  OperatorAdd::GoContinue

    IfLessOrEqual:
    jeq  True

    IfLess:
    jlt  True
    jmp  False

    IfGreater:
    jgt  True
    jmp  False
.endproc

;; <OperatorLess>'s jumps, for =, <>, <, <=, > and >=.
ComparisonTable:
    .byte $02
    .byte $08
    .byte $1E
    .byte $1C
    .byte $22
    .byte $00

;; Compares two strings for <OperatorLess>.
.proc CompareStrings
    mov  @Fac+4, R10
    movb @Fac+7, R7
    bl   @PopValue
    mov  @Fac+4, R4
    movb @Fac+7, R6
    movb R6, R5
    cb   R6, R7
    jlt  SetCount
    movb R7, R5

    SetCount:
    srl  R5, 8
    jeq  CompareLengths

    NextCharacter:
    mov  R10, R3
    inc  R10
    bl   @ReadVdpIndirect::ReadVdp
    movb R1, R0
    mov  R4, R3
    inc  R4
    bl   @ReadVdpIndirect::ReadVdp
    cb   R1, R0
    jne  OperatorLess::Branch
    dec  R5
    jgt  NextCharacter

    CompareLengths:
    cb   R6, R7
    jmp  OperatorLess::Branch
.endproc

;; TI BASIC's +.
.proc OperatorAdd
    bl   @PushAndParse
    .dbyt TOKEN_SUBTRACT << 8
    li   R2, AddNumbers::AddFromStack

    Calculate:
    clr  @FloatError
    bl   @CheckTypes
    jeq  CheckTypes::GoMismatch
    bl   @SaveParserState
    bl   *R2
    bl   @LoadParserState
    movb @FloatError, R2
    jne  GoWarning

    GoContinue:
    b    @ContinueForGpl::Continue

    GoWarning:
    b    @Warning
.endproc

;; TI BASIC's -.
.proc OperatorSubtract
    bl   @PushAndParse
    .dbyt TOKEN_SUBTRACT << 8
    li   R2, SubtractFromStack
    jmp  OperatorAdd::Calculate
.endproc

;; TI BASIC's *.
.proc OperatorMultiply
    bl   @PushAndParse
    .dbyt TOKEN_DIVIDE << 8
    li   R2, MultiplyNumbers::MultiplyFromStack
    jmp  OperatorAdd::Calculate
.endproc

;; TI BASIC's /.
.proc OperatorDivide
    bl   @PushAndParse
    .dbyt TOKEN_DIVIDE << 8
    li   R2, DivideNumbers::DivideFromStack
    jmp  OperatorAdd::Calculate
.endproc

;; TI BASIC's ^, which GPL works out.
.proc OperatorPower
    bl   @PushAndParse
    .dbyt TOKEN_POWER << 8
    li   R0, REQUEST_POWER
    b    @SyntaxError::RequestService
.endproc

;; Stops with an error unless the value on the value stack and the one in <Fac> are both numbers or both strings.
;;
;; Out: equal = strings.
.proc CheckTypes
    mov  @ValueStack, R6
    inct R6
    movb @GplWs+13, *R15
    nop
    movb R6, *R15
    nop
    cb   @VdpReadData, @ExecuteProgram::StringType+1; $65
    jl   CheckNumber
    jh   GoMismatch
    cb   @Fac+2, @ExecuteProgram::StringType+1; $65
    jeq  Return

    GoMismatch:
    b    @Mismatch

    ;; Stops with an error for a string in <Fac>.
    CheckNumber:
    cb   @Fac+2, @ExecuteProgram::StringType+1; $65
    jhe  GoMismatch

    Return:
    b    *R11
.endproc

;; Gets the parser's registers.
;;
;; Out: R8 = the token, in the high half; R9 = the subroutine stack's address.
.proc LoadParserState
    clr  R8
    movb @CurrentToken, R8
    movb @SubroutineStack, R9
    srl  R9, 8
    ai   R9, Pad
    b    *R11
.endproc

;; Saves the token and the subroutine stack for GPL.
;;
;; In: R8 = the token, in the high half; R9 = the subroutine stack's address.
.proc SaveParserState
    movb R8, @CurrentToken

    ;; Saves the subroutine stack for GPL.
    ;;
    ;; In: R9 = its address.
    SaveStackPointer:
    ai   R9, $10000 - Pad
    movb @GplWs+19, @SubroutineStack
    b    *R11
.endproc

;; Puts <Fac> on the value stack and evaluates what comes after an operator.
;;
;; In: R8 = the token; the byte after the call = the level, and it returns past that word.
.proc PushAndParse
    inct R9
    ci   R9, PARSER_STACK_END
    jh   PushValue::MemoryFull
    mov  R11, *R9
    li   R11, ParseForGpl::ParseToken
.endproc

;; Puts <Fac> on the value stack.
;;
;; Also: VPUSH (TIEA81)
.proc PushValue
    li   R0, 8
    a    R0, @ValueStack
    mov  @ValueStack, R1
    movb @GplWs+3, *R15
    ori  R1, VDP_WRITE
    movb R1, *R15
    li   R1, Fac

    NextByte:
    movb *R1+, @VdpWriteData
    dec  R0
    jgt  NextByte
    mov  R11, R0
    cb   @Fac+2, @ExecuteProgram::StringType+1; $65
    jne  TestRoom

    ; A string that no variable has belongs to its entry on the stack
    mov  @ValueStack, R6
    ai   R6, 4
    mov  @Fac, R1
    ci   R1, TEMPORARY_STRING
    jne  TestRoom

    SetOwner:
    mov  @Fac+4, R1
    jeq  TestRoom
    bl   @SetStringOwner

    TestRoom:
    mov  @ValueStack, R1
    ai   R1, 16
    c    R1, @ValueStackLimit
    jle  PopValue::Return
    inct R9
    mov  R0, *R9
    movb @ParseForGpl::RequestMemory, @BasicRequest; <REQUEST_VALUE_STACK>
    bl   @CallServices

    LoopSize:
    .dbyt 24                        ; <CallServices> returns past this
    mov  *R9, R0
    dect R9
    mov  @ValueStack, R1
    ai   R1, 16
    c    R1, @ValueStackLimit
    jle  PopValue::Return

    MemoryFull:
    li   R0, ERROR_MEMORY_FULL

    GoServices:
    bl   @LoadParserState
    b    @SyntaxError::RequestService
.endproc

;; Takes a value off the value stack.
;;
;; Out: Fac = the value.
;;
;; Also: VPOP (TIEA81)
.proc PopValue
    li   R2, Fac
    mov  @ValueStack, R1
    c    R1, @ValueStackBase
    jle  CantDoThat
    movb @GplWs+3, *R15
    li   R0, 8
    movb R1, *R15
    s    R0, @ValueStack

    NextByte:
    movb @VdpReadData, *R2+
    dec  R0
    jgt  NextByte
    mov  R11, R0
    cb   @Fac+2, @ExecuteProgram::StringType+1; $65
    jne  Return

    ; A string's address may have changed
    clr  R6
    mov  @Fac, R3
    ci   R3, TEMPORARY_STRING
    jeq  PushValue::SetOwner
    bl   @ReadVdpIndirect::ReadVdp
    movb @VdpReadData, @GplWs+3
    mov  R1, @Fac+4

    Return:
    b    *R0

    CantDoThat:
    li   R0, ERROR_CANT_DO_THAT
    jmp  PushValue::GoServices
.endproc

;; Gets the next byte of the program, from GROM or VDP RAM by <GromFlag>.
;;
;; Out: R8 = the byte, in the high half; R10 = the port to read; the status = the byte's.
.proc GetCharacter
    movb @GromFlag, R8
    jne  InGrom
    movb @ProgramPointer+1, *R15
    li   R10, VdpReadData
    movb @ProgramPointer, *R15
    jmp  NextCharacter

    InGrom:
    movb @ProgramPointer, @GROM_WRITE_ADDRESS(R13)
    movb @ProgramPointer+1, @GROM_WRITE_ADDRESS(R13)
    mov  R13, R10

    ;; Gets the byte after the last one from <GetCharacter>.
    ;;
    ;; In: R10 = the port to read.
    NextCharacter:
    inc  @ProgramPointer
    movb *R10, R8
    b    *R11
.endproc

;; Takes a value off the value stack to <Arg>.
.proc PopArgument
    li   R5, -8
.if TI99_4
    mov  @ValueStack, R7
    movb @GplWs+15, *R15
    li   R6, Arg
    movb R7, *R15
.else
    li   R6, Arg
    movb @ValueStack+1, *R15
    li   R7, VdpReadData
    movb @ValueStack, *R15
.endif
    a    R5, @ValueStack

    NextByte:
.if TI99_4
    movb @VdpReadData, *R6+
.else
    movb *R7, *R6+
.endif
    inc  R5
    jne  NextByte
    b    *R11
.endproc

;; Gets a character of a string for <ConvertToNumber>.
;;
;; In: R6 = its address in VDP RAM.
;; Out: R8 = the character; R6 = the next one's address.
.proc GetVdpCharacter
    movb @GplWs+13, *R15
    nop
    movb R6, *R15
    inc  R6
    movb @VdpReadData, R8

    MoveToLow:
    srl  R8, 8
    b    *R11
.endproc

;; Gets a character of a string for <ConvertToNumber>, from GROM.
;;
;; In: R6 = its address in GROM.
;; Out: R8 = the character; R6 = the next one's address.
.proc GetGromCharacter
    movb R6, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+13, @GROM_WRITE_ADDRESS(R13)
    inc  R6
    movb *R13, R8
    jmp  GetVdpCharacter::MoveToLow
.endproc

.if TI99_4
Unused1FEA:
    .res 22, $FF
.else
Unused1FEA:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $0000, $0000, $0000

;; Two words that nothing in this ROM reads.
LastWords:
    .dbyt $2A61, $A38A
.endif
