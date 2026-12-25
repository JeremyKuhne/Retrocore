; retrocore: style=strict
;
; TI-99/4A: the P-Code card's interpreter, 12K of ROM and what it copies to the memory expansion
;
;; The interpreter of TI's P-Code card (PHP1270), which starts the UCSD p-System IV.0 instead of the console's title
;; screen: the p-machine emulator (PME), its operations with units, and the start. The operating system that runs on it
;; is p-code, in `Ti99PcodeSystem.asm`.
;;
;; The card has a ROM of 4K at $4000, a second one with two pages of 4K at $5000, and eight GROMs of 6K. The CRU output
;; <PAGE_CRU> picks the page. The first page has p-codes, and the second one the units, so a unit's operation goes
;; through code in the memory expansion, from <UnitRead> on. At $5BFC to $5BFF and
;; $5FFC to $5FFF the GROMs' ports are over the ROM.
;;
;; The image that this source makes has the first ROM, the two pages, and the two parts that <StartCard::LoadCode>
;; copies from the last GROM to the memory expansion: the start, and the tables, variables and routines that stay there.
;;
;; The p-machine's registers are in the workspace <PmeWs>:
;;
;; - R8: IPC, the address of the next p-code.
;; - R9: MP, the running procedure's activation record, a <Mscw>.
;; - R10: SP, the stack, which grows down.
;; - R14: BASE, the current segment's global data, a <Mscw> too.
;; - R12: the address of <NEXT_OPCODE>, where a handler ends with `b *R12`. After an operation that changed the port's
;;   address, it ends with <GoOnReading::Next>.
;; - R13 and R15: the port that the p-code is read from, and where it is: 1 for a GROM, $FFFF for VDP RAM, and 0 for the
;;   memory expansion.
;;
;; A handler starts with the address of the routine that gets the p-code's operands, or of its own code. Those routines
;; are in the scratchpad with the loop. A p-code that needs a segment or more stack than there is makes a fault,
;; <ExecutionError>, and runs again when the operating system has made room: so it changes nothing that counts before
;; that.
;;
;; The names of the p-machine's registers and records, the p-codes, the KERNEL's procedures and the units are those of
;; SofTech's manual of the internal architecture (PSYSIA83) and TI's manual of the card (TIPCODE82). The others are our
;; own, from what the code does.
;;
;; Maintained by hand. Ti99PcodeSourceTests check that it assembles byte-identically to the ROMs.

.cpu tms9900
.org $4000

;; A jump to the next instruction, which gives a port time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; Goes on in the second ROM's second page: what follows runs $1000 lower than its place in the image.
.macro secondPage
    .logicalorg
    .logicalorg * - $1000
.endmacro

;; What follows is copied from the last GROM to the memory expansion.
;; Parameters: address = where it goes
.macro copiedTo address
    .logicalorg
    .logicalorg address
.endmacro

;; Reads from VDP RAM.
;; Parameters: place = the address of a word that has the address in VDP RAM; buffer = where the bytes go; count =
;; how many
.macro vdpRead place, buffer, count
    blwp @VdpReadVector
    .dbyt place, buffer, count
.endmacro

;; Writes to VDP RAM.
;; Parameters: buffer = the bytes; place = the address of a word that has the address in VDP RAM; count = how many
.macro vdpWrite buffer, place, count
    blwp @VdpWriteVector
    .dbyt buffer, place, count
.endmacro

;; Writes to VDP RAM from an address in memory.
;; Parameters: pointer = the address of a word that has the bytes' address; place = the address of a word that has the
;; address in VDP RAM; count = how many
.macro vdpWriteFrom pointer, place, count
    blwp @VdpWriteFromVector
    .dbyt pointer, place, count
.endmacro

;; Writes to VDP RAM as many bytes as a word says.
;; Parameters: pointer = the address of a word that has the bytes' address; place = the address of a word that has the
;; address in VDP RAM; size = the address of a word that has their number
.macro vdpWriteWith pointer, place, size
    blwp @VdpWriteWithVector
    .dbyt pointer, place, size
.endmacro

;; Runs a unit's operation.
;; Parameters: parameters = a <Unit>
.macro callUnit parameters
    blwp @CallUnitVector
    .dbyt parameters
.endmacro

;; A segment information block, SIB: what the system knows about a segment.
.struct Sib
    ;; The segment's address in the memory expansion, or NIL when it isn't there.
    BASE .word
    ;; Its address in the pool in VDP RAM, or 0 when it isn't there.
    VIDEO_BASE .word
    ;; How much it was used lately, more for each call.
    ACTIVITY .word
    ;; Link_Count: how many E_Recs use the SIB.
    LINKS .word
    ;; Residency: 0 for a segment that may leave the memory, -1 for one that stays in its place, and otherwise how often
    ;; it was locked.
    RESIDENCY .word
    ;; Seg_Name: eight characters.
    NAME .res 8
    ;; Seg_Leng: its length in words.
    LENGTH .word
    ;; Seg_Addr: its first block on the volume.
    BLOCK .word
    ;; Vol_Info: the address of the volume's unit and name. The start puts the unit's number here, and the operating
    ;; system the address later.
    VOLUME .word
    ;; Data_Size: the words of its global data.
    DATA_SIZE .word
    ;; Res_SIBs.Prev_SIB: the segment before it in the pool.
    PREVIOUS .word
    ;; Res_SIBs.Next_SIB: the segment after it.
    NEXT .word
    ;; Res_SIBs.Next_Sort: for the operating system.
    SORT .word
    ;; M_Type: not 0 for a segment with machine code.
    MACHINE .word
.endstruct

;; An environment record, E_Rec: a segment as part of a program.
.struct Erec
    ;; Env_Data: the address of its global data.
    DATA .word
    ;; Env_Vect: the address of its environment vector, E_Vect: the number of segments it uses, and an E_Rec for each.
    VECTOR .word
    ;; Env_SIB: its <Sib>.
    SIB .word
    ;; Link_Count: how many use the record.
    LINKS .word
    ;; Next_Rec: the next one.
    NEXT .word
.endstruct

;; A task information block, TIB. The registers are there while another task runs.
.struct Tib
    ;; Wait_Q: the next task in the queue.
    NEXT .word
    ;; Not used.
    FLAGS .byte
    ;; Prior: the priority, 0 to 255.
    PRIORITY .byte
    ;; SP_Low: the lowest address of its stack.
    STACK_LOW .word
    ;; SP_Upr: the highest address of its stack.
    STACK_HIGH .word
    ;; SP: the register.
    STACK .word
    ;; MP: the register.
    MARK .word
    ;; Not used.
    RESERVED .word
    ;; IPC: the register, from the segment's start.
    IPC .word
    ;; Env: the E_Rec of the segment.
    REC .word
    ;; TIBIO_Result: an IORESULT for the task.
    RESULT .byte
    ;; Proc_Num: the number of the procedure.
    PROCEDURE .byte
    ;; Hang_Ptr: the semaphore that it waits for, or NIL.
    SEMAPHORE .word
    ;; M_Depend: not used.
    MACHINE .word
    ;; Main_Task: true for a program's own task.
    IS_MAIN .word
    ;; Start_MSCW: the activation record of the procedure that started it.
    STARTER .word
.endstruct

;; An activation record, MSCW: what is on the stack under a procedure's variables.
.struct Mscw
    ;; Static_Link: the record of the procedure that this one is in.
    STATIC_LINK .word
    ;; Dynamic_Link: the record of the procedure that called it.
    DYNAMIC_LINK .word
    ;; Msip: the address to return to, from the segment's start.
    IPC .word
    ;; Msenv: the E_Rec of the segment to return to.
    REC .word
    ;; Msproc: the number of the procedure that called it, negative to end that one too.
    PROCEDURE .word
.endstruct

;; The start of a segment.
.struct Segment
    ;; The procedure dictionary's place, in words.
    DICTIONARY .word
    ;; The place of the lists of addresses in machine code, in words, or 0.
    RELOCATION .word
    ;; Its name.
    NAME .res 8
    ;; 1 in the order of its bytes.
    BYTE_SEX .word
    ;; The place of its constants, in words. They start with the place of the reals.
    CONSTANTS .word
.endstruct

;; What a parameter by value is copied from.
.struct SourcePointer
    ;; The segment's E_Rec, or NIL for a variable.
    REC .word
    ;; The offset in the segment, or the address.
    PLACE .word
.endstruct

;; A semaphore.
.struct Semaphore
    ;; How many may go on.
    COUNT .word
    ;; The first task that waits.
    TASK .word
.endstruct

;; The parameters of a unit's operation.
.struct Unit
    ;; The operation, from <READ_OPERATION> to <STATUS_OPERATION>.
    OPERATION .word
    ;; The block, or for a character unit the character, in the high byte.
    BLOCK .word
    ;; The number of bytes.
    LENGTH .word
    ;; The address of the bytes, or for the status of its record.
    BUFFER .word
    ;; The unit's number.
    NUMBER .word
    ;; The control word.
    CONTROL .word
    ;; The result, 0 for no error.
    RESULT .word
    ;; The device: see <UnitDevices>.
    DEVICE .word
.endstruct

;; A step in the motion of a sprite, for <MoveSprites>. Each value is a word.
.struct SpriteStep
    ;; Which values it sets, from bit 0 on: the pattern, the color, the early clock, the row, the column and
    ;; the two speeds.
    FLAGS .word
    ;; The pattern.
    PATTERN .word
    ;; The color.
    COLOR .word
    ;; Not 0 for 32 dots to the left.
    EARLY_CLOCK .word
    ;; The row.
    ROW .word
    ;; The column.
    COLUMN .word
    ;; The speed down, in 16ths of a dot per interrupt.
    ROW_SPEED .word
    ;; The speed to the right.
    COLUMN_SPEED .word
    ;; The interrupts until the next step, or 0 for none.
    TICKS .word
    ;; The address of the next step, or 0 to stop then.
    NEXT .word
    ;; Read, but not used.
    UNUSED .word
.endstruct

;; A node of the compiler's tree of names, for <FindInTree>.
.struct Node
    ;; The name.
    NAME .res 8
    ;; The node for the names after it.
    AFTER .word
    ;; The node for the names before it.
    BEFORE .word
.endstruct

;; The card's CRU address.
CARD = $1F00

;; The CRU address of the output that picks the second ROM's page.
PAGE_CRU = $1F80

;; The output for the card, and that for the page, at their CRU addresses.
CARD_BIT = 0

;; The bit of the console's TMS 9901 that gives its timer in place of the interrupts, at the CRU address 0.
TIMER_BIT = 0

;; The first CRU address for cards.
FIRST_CARD = $1000

;; The distance between two cards' CRU addresses.
CARD_STEP = $100

;; The console's input for the VDP's interrupt.
VDP_INTERRUPT = 2

;; The console's input for the other cards' interrupt.
PERIPHERAL_INTERRUPT = 1

;; The CRU address of the outputs that pick a column of the keyboard.
KEY_COLUMN = $24

;; The CRU address of the inputs for the keyboard's rows.
KEY_ROWS = 6

;; The CRU output for the tape's motor.
TAPE_MOTOR = 22

;; The timer's interval while the tape is written, with the bit that sets it.
TAPE_WRITE_TIMER = $23

;; The timer's interval while the tape is read.
TAPE_READ_TIMER = $2B

;; The loop's address, where a handler goes for the next p-code. <PortLoop> or <MemoryLoop> is there.
NEXT_OPCODE = $8300

;; The number of words that are copied for the loop, one more than the longest one has.
LOOP_WORDS = 37

;; The fetch routine for two operands of a byte, in R4 and R3.
TAKE_TWO_BYTES = $830E

;; The fetch routine for an operand of a byte, in R3.
TAKE_BYTE = $8316

;; The fetch routine for two operands of a byte in R5 and R4, and in R3 one of a byte up to 127, or of two bytes.
TAKE_TWO_BYTES_BIG = $8320

;; The fetch routine for an operand of a byte in R4, and in R3 one of a byte up to 127, or of two bytes.
TAKE_BYTE_BIG = $8328

;; The fetch routine for an operand of a byte up to 127, or of two bytes, in R3.
TAKE_BIG = $8330

;; The number of an execution error for a segment that isn't in the memory.
SEGMENT_FAULT = $80

;; The number of an execution error for a stack without room.
STACK_FAULT = $81

;; The bytes that always stay free on the stack.
STACK_RESERVE = 80

;; The KERNEL's procedure for execution errors.
EXECUTION_ERROR_PROCEDURE = 2

;; The highest number of a KERNEL's procedure in <IntrinsicTable>.
LAST_INTRINSIC = 38

;; The number of segments in the operating system's environment.
SYSTEM_SEGMENTS = 25

;; The bytes of a real.
REAL_SIZE = 8

;; What <FindSymbol> gives as the operator of a name that is no operator.
IDENTIFIER = 15

;; The number that reads from a unit.
READ_OPERATION = 0

;; The number that writes to a unit.
WRITE_OPERATION = 2

;; The number that clears a unit.
CLEAR_OPERATION = 4

;; The number that gets a unit's status.
STATUS_OPERATION = 6

;; The control word's bit for text as it is, without the meaning of a DLE character, or of the end when reading.
NO_SPECIAL = 4

;; The control word's bit for no line feed after a carriage return.
NO_LINE_FEED = 8

;; The control word for reading a segment to the code pool in VDP RAM.
BUFFER_IN_POOL = $4000

;; The control word's bits for where the buffer is.
BUFFER_KIND = $C000

;; The unit CONSOLE.
CONSOLE_UNIT = 1

;; The unit of the cassette by characters.
TAPE_UNIT = 31

;; The first unit whose volume is in VDP RAM or a GROM: VDP RAM.
FIRST_GROM_UNIT = 13

;; The last unit whose volume is in a GROM.
LAST_GROM_UNIT = 30

;; The highest number of the system's units.
LAST_UNIT = 36

;; The first of the user's units, which stands for the cassette by blocks.
USER_UNIT = 128

;; The device of the unit <FIRST_GROM_UNIT>.
FIRST_GROM_DEVICE = 16

;; The characters of a line in memory.
SCREEN_WIDTH = 80

;; The characters of a line on the screen.
WINDOW_WIDTH = 40

;; The lines of the screen.
SCREEN_LINES = 24

;; The address of the 80 columns in memory.
SCREEN_IMAGE = $2000

;; The address of the screen's table in VDP RAM.
SCREEN_TABLE = $0800

;; The address of the colors in VDP RAM.
COLOR_TABLE = $0BC0

;; The address in VDP RAM of the characters typed ahead.
TYPE_AHEAD = $0BE0

;; The address of the sprites in VDP RAM.
SPRITE_TABLE = $0C00

;; The address of the sprites' motions in VDP RAM.
SPRITE_MOTIONS = $0C80

;; The address in VDP RAM of the keyboard's tables.
KEY_TABLES = $0D80

;; The address in VDP RAM where the code pool starts.
POOL_START = $0DF8

;; The address in VDP RAM where the code pool ends, before there are PABs.
POOL_END = $3EDF

;; The bit of the VDP's status for two sprites that touch.
SPRITES_TOUCH = $2000

;; The number of characters that fit in the queue of those typed ahead.
QUEUE_SIZE = 32

;; The flag of the empty queue.
QUEUE_EMPTY = $40

;; The flag of the full queue.
QUEUE_FULL = $80

;; The bytes before the PAB in a device's block, for <FindDevice>.
PAB_START = 8

;; The key that moves the window to the left: FCTN with 7.
WINDOW_LEFT = $81

;; The key that moves the window to the right: FCTN with 8.
WINDOW_RIGHT = $86

;; The console's character for the bell.
BELL = 7

;; The console's character for one place back.
CONSOLE_BACKSPACE = 8

;; The console's character for the next line.
LINE_FEED = 10

;; The console's character that clears the screen.
CONSOLE_CLEAR_SCREEN = 12

;; The console's character for the start of the line.
CONSOLE_RETURN = 13

;; The console's character for a new place of the cursor: the column and the row follow, 32 more than they are.
MOVE_CURSOR = 30

;; The console's character for the first row and column.
CONSOLE_HOME = $82

;; The console's character for one place to the right.
CURSOR_RIGHT = $89

;; The console's character for one line up.
LINE_UP = $8B

;; The console's character that clears the rest of the line.
CONSOLE_CLEAR_LINE = $8D

;; The console's character that clears the rest of the screen.
CLEAR_TO_END = $8E

;; The noise generator's number.
NOISE = 3

;; The port that reads VDP RAM.
VdpReadData = $8800

;; The VDP's status.
VdpStatusPort = $8802

;; The VDP's port for addresses.
VdpWriteAddress = $8C02

;; The sound chip.
SoundPort = $8400

;; The port of the card's GROMs.
CardGromPort = $5BFC

;; From the VDP's port for addresses, that for writing data.
VDP_WRITE_DATA = -2

;; From the VDP's port for addresses, that for reading data.
VDP_READ_DATA = -$402

;; From a GROM's port for data, or <VdpReadData>, that for writing an address.
ADDRESS_WRITE = $402

;; From a GROM's port for writing an address, that for reading data.
GROM_READ = -$402

;; From a GRAM's port for writing an address, that for writing data.
GRAM_WRITE = -2

;; What gives the GRAM's port for writing addresses, in a register with 0.
GRAM_PORT = $9C26

;; From a workspace, the caller's R2 in the tape's routines: the length.
CALLER_LENGTH = 4

;; From a workspace, the caller's R3 in the tape's routines: the address.
CALLER_PLACE = 6

;; From a workspace, the caller's R10 in the tape's routines: the <Unit>.
CALLER_CALL = 20

;; The start of the interpreter's first part in the last GROM.
START_CODE = $E804

;; Another card's ROM.
CardRom = $4000

;; The console's routine that adds two reals.
ConsoleAdd = $0D80

;; The console's routine that subtracts a real.
ConsoleSubtract = $0D7C

;; The console's routine that multiplies two reals.
ConsoleMultiply = $0E88

;; The console's routine that divides a real.
ConsoleDivide = $0FF4

;; The console's routine that compares two reals. It returns to the address in R3.
ConsoleCompare = $0D50

;; The console's routine that makes an integer of a real.
ConsoleToInteger = $12B8

;; The console's routine that scans the keyboard.
ConsoleKeyScan = $000E

;; The workspace of the interpreter.
PmeWs = $8380

;; The low byte of <PmeWs>'s R0.
R0Low = PmeWs + 1

;; The low byte of <PmeWs>'s R1.
R1Low = PmeWs + 3

;; The low byte of <PmeWs>'s R2.
R2Low = PmeWs + 5

;; The low byte of <PmeWs>'s R3.
R3Low = PmeWs + 7

;; The low byte of <PmeWs>'s R4.
R4Low = PmeWs + 9

;; The low byte of <PmeWs>'s R5.
R5Low = PmeWs + 11

;; The low byte of <PmeWs>'s R6.
R6Low = PmeWs + 13

;; The low byte of <PmeWs>'s R7.
R7Low = PmeWs + 15

;; The low byte of <PmeWs>'s R8.
R8Low = PmeWs + 17

;; The workspace of <VdpRead> and <VdpWrite>, whose R10 has the VDP's port for addresses.
VdpWs = $83A0

;; That port.
VdpPort = VdpWs + 20

;; The workspace of <CallUnit> and the handlers of units.
UnitWs = $83C0

;; Its R13 to R15, with what <CallUnit> returns to.
CallReturn = UnitWs + 26

;; The words that the console's keyboard scan keeps between two calls.
ScanWords = $83C6

;; The console's copy of the VDP's register 1.
VdpRegister1 = $83D4

;; The console's workspace.
GplWs = $83E0

;; The console's first floating point accumulator.
FloatAccumulator = $834A

;; For the disk controller: the drive.
DiskUnit = $834C

;; For the disk controller: not 0 to read.
DiskReading = $834D

;; For the disk controller: the buffer in VDP RAM.
DiskBuffer = $834E

;; For the disk controller: the sector, and then the error.
DiskSector = $8350

;; For another card's routine: the length of the device's name. The console's arithmetic leaves its error here.
NameLength = $8354

;; For another card's routine: the address after the device's name.
AfterName = $8356

;; The console's second floating point accumulator.
FloatArgument = $835C

;; The last free address of VDP RAM.
VdpTop = $8370

;; The console's stack of GROM addresses.
SubroutineStack = $8373

;; The part of the keyboard to scan. The console's scan makes it 0.
KeyUnit = $8374

;; The key's character, or $FF for none.
KeyCode = $8375

;; The console's status, with $20 for a new key.
GplStatus = $837C

;; A word that keeps the card off, when a program has put the first letters of <StartCard::NoGo> there.
CardSwitch = $38FA

;; Cleared at the start. Nothing else uses it.
ErrorNumber = $3900

;; The code pool's first address in VDP RAM.
PoolBottom = $2780

;; The address after the code pool's last byte in VDP RAM.
PoolTop = $2782

;; A word for each of the four sound generators: the ticks in a 64th note.
VoiceTempo = $2784

;; A word for each generator: the ticks that are left of a unit of its tempo, for <VoiceUnits>.
VoiceTicks = $278C

;; A word for each generator: the ticks that the note sounds on.
VoiceSounding = $2794

;; A word for each generator: the ticks of silence after the note, and one more.
VoiceSilence = $279C

;; A word for each generator: the address of the music's next byte.
VoicePointer = $27A4

;; A word for each generator: counts the units of its tempo that went by, up to $7FFF.
VoiceUnits = $27AC

;; A byte for each generator: the music that it has to come back to, in bytes of <VoiceReturns>.
VoiceDepth = $27B4

;; The music to come back to: four words for each generator.
VoiceReturns = $27B8

;; A byte for each generator, that the music sets with $90 to $9F. Nothing reads it.
VoiceArticulation = $27D8

;; A byte for each generator: the command for its loudness.
VoiceAttenuation = $27DC

;; A word for each generator: the start of its music, from which the music's jumps count.
VoiceBase = $27E0

;; The values of <VoiceBase> to come back to: four words for each generator.
VoiceBases = $27E8

;; Counts the interrupts since two sprites touched, up to $7FFF. The program can wait for it.
SpriteTicks = $2808

;; A word whose bits are the sprites 0 to 15 with a motion, the lowest bit for sprite 0; the next one's are sprites
;; 16 to 31. <MoveSprites> takes the next one's for 0 to 15 if this one is 0.
SpritesMoving = $280A

;; The return address of <MoveSprites>.
SpriteReturn = $280E

;; The values that the VDP's registers have, with the commands that set them, from register 1 on.
VdpRegisters = $2810

;; The VDP's status at the last interrupt.
VdpStatus = $281E

;; Not 0 when the tape's motor has not run yet, so a block waits for ten seconds of leader.
TapeFlag = $2820

;; The characters in the tape's buffer that were written or read.
TapePosition = $2822

;; The workspace of the tape's routines: R0 is the result.
TapeWs = $2824

;; The last character written to the tape, in the low byte.
TapeLast = $2844

;; A block of the tape: 64 characters.
TapeBuffer = $2846

;; 2 after the console's character 30, which two characters follow for the column and the row, 1 after the first of
;; them, and otherwise 0.
CursorCommand = $2886

;; The first character after character 30, less 32.
CursorColumn = $2888

;; The address in VDP RAM of the characters typed ahead.
TypeAhead = $288A

;; The address in VDP RAM of the keyboard's tables.
KeyTables = $288C

;; Counts up from 0 to turn the screen off after minutes without a key: the VDP's interrupts, two at a time.
BlankTicks = $288E

;; Not 0 while the user holds the output.
Stopped = $2890

;; Not 0 when the keyboard makes small letters capitals.
CapsOnly = $2892

;; Not 0 while the user has the console's output thrown away.
Flushing = $2894

;; The keyboard's workspace. R6 has flags, R7 is where the next key goes in <TypeAhead>, R8 where the next one comes
;; from, and R10 the VDP's address port.
KeyboardWs = $2896

;; The workspace of the interrupt routine.
ClockWs = $28B6

;; The characters of the printer's line, from its device.
PrinterWidth = $28D6

;; The line for the printer.
PrinterLine = $28D8

;; Not 0 after a carriage return to the printer, to drop a line feed that follows.
AfterReturn = $295C

;; The characters in <PrinterLine>.
LineLength = $295E

;; The address in VDP RAM of the device's block, which has the peripheral access block after <PAB_START> bytes.
Pab = $2960

;; The operation for the device's PAB, in the high byte.
DeviceOperation = $2962

;; The workspace for calls of the other cards' routines: R0 is the error.
DeviceWs = $2964

;; The interrupt routine's place in <Cards>.
CardIndex = $2984

;; The CRU addresses of the cards with an interrupt routine, and 0 after the last.
Cards = $2986

;; R12 while the second bank is on.
SavedLoop = $29A4

;; 1 for a unit's routine that machine code calls: it returns by `rt`.
FromInterpreter = $29A6

;; The parameters of a unit's operation: a <Unit>.
UnitCall = $29A8

;; A byte for each unit: the last character that UNITWRITE took, for the DLE character that a number of blanks follows.
LastCharacters = $29B8

;; A word for each unit: its block's address in VDP RAM, as in <Pab>.
UnitPabs = $29DC

;; The registers R0 to R7 while the pool gets room, and the segment's SIB in the second word.
SavedRegisters = $2A24

;; The return address of <PlaceSegment>.
SavedReturn = $2A34

;; Four digits of a constant that becomes a real.
RealDigits = $2A36

;; The exponent of a constant that becomes a real.
RealExponent = $2A38

;; R13 while a segment is read.
SavedPort = $2A3A

;; R15 while a segment is read.
SavedPlace = $2A3C

;; R12 while a segment is read.
SavedLoopToo = $2A3E

;; <NativeOrder> while a segment is read.
SavedOrder = $2A40

;; The words of a real constant that are left.
RealWords = $2A42

;; The address in the segment of a real constant.
RealAddress = $2A44

;; The environment vector (E_Vect) of the operating system: the number of its segments, and an E_Rec for each.
SystemVector = $2A46

;; The words at $83C6 that the console's keyboard scan keeps between two calls.
KeyScanWords = $2AA0

;; The header by which the console finds the card: the mark $AA, the version, and the lists.
Header:
    .byte $AA, 1
    .dbyt 0                             ; not used
    .dbyt PowerUpItem                   ; the routines at power-up
    .dbyt 0, 0, 0, 0, 0                 ; no programs, devices, subprograms or interrupt routines

PowerUpItem:
    .dbyt 0, StartCard

UnusedWord:
    .dbyt $0000

;; The top of the p-machine's stack, in the memory expansion.
RamStackTop:
    .dbyt $FFE0

;; The block where the operating system's file starts on the card's volume.
SystemBlock:
    .dbyt $0006

;; Addresses that programs for this ROM's version can use. Nothing here reads them.
RoutineTable:
    .dbyt ExecutionError
    .dbyt VolumePlaces + 2
    .dbyt Syscom
    .dbyt ClockVector
    .dbyt OpcodeTable
    .dbyt UnitClear
    .dbyt UnitWrite
    .dbyt UnitRead
    .dbyt UnitStatusCall
    .dbyt LastUserUnit
    .dbyt UnitHandlers
    .dbyt UnitPabs
    .dbyt UnitDevices
    .dbyt ShowWindowVector
    .dbyt PoolBottom

;; At power-up: loads the first part of the RAM's code from the GROMs and starts the p-System with it. It returns to the
;; console, which then starts as without the card, when <CardSwitch> has the first letters of `NOGO`.
;;
;; Entry: LoadCode = loads a part of the RAM's code: R4 = the GROMs' port for addresses
.proc StartCard
    li   R1, MainPartEnd
    c    @NoGo, @CardSwitch - MainPartEnd(R1) ; $4E4F
    jeq  Return
    lwpi PmeWs
    li   R4, CardGromPort + ADDRESS_WRITE

    ; The read makes the GROM ready for an address.
    movb @GROM_READ(R4), R2
    clr  @ErrorNumber
    li   R2, START_CODE
    movb R2, *R4
    swpb R2
    movb R2, *R4

    ; Two parts: this one runs, and loads the other.
    bl   @LoadCode
    bl   @StartSystem
    li   R12, NEXT_OPCODE
    b    *R12

    NoGo:
    .byte "NOGO"

    LoadCode:
    ; A part's header has where it goes and the address after it. The first word stays, and the second becomes the
    ; length without it. R4 has the GROM's port for addresses.
    li   R3, 4
    li   R1, PmeWs + 10

    NextHeaderByte:
    movb @GROM_READ(R4), *R1+
    dec  R3
    jne  NextHeaderByte
    s    R5, R6
    mov  R5, *R5+
    dect R6
    mov  R6, *R5+
    dect R6

    NextByte:
    movb @GROM_READ(R4), *R5+
    dec  R6
    jne  NextByte

    Return:
    bl   *R11
.endproc

;; Characters, the ends of the letters' and the digits' ranges first.
CapitalA:
    .byte 'A'

CapitalZ:
    .byte 'Z'

DigitZero:
    .byte '0'

DigitNine:
    .byte '9'

SmallA:
    .byte 'a'

SmallZ:
    .byte 'z'

Underscore:
    .byte '_'

Dollar:
    .byte '$'

;; The difference of a small and a capital letter.
CaseBit:
    .byte $20

CarriageReturn:
    .byte $0D

LineFeed:
    .byte $0A

DleCharacter:
    .byte $10

FormFeed:
    .byte $0C, 0

Blanks:
    .byte "  "

;; The bytes from one reserved word's name to the next one's, for <FindSymbol>.
WordEntrySize:
    .dbyt 10

UnusedBit:
    .dbyt $0800

;; False, and 0.
False:
    .dbyt 0

;; The pointer to nothing.
Nil:
    .dbyt 0

NoError:
    .dbyt 0

MinusOne:
    .dbyt $FFFF

OneWord:
    .dbyt 1

;; The bytes of a disk's block.
BlockSize:
    .dbyt 512

;; What a segment's activity gets for each call.
ActivityStep:
    .dbyt 6

;; True, and 1.
True:
    .dbyt 1

NoKey:
    .dbyt $FFFF

;; The bits of a word.
Sixteen:
    .dbyt 16

Zero:
    .dbyt 0

;; The words with their lowest 0 to 16 bits set.
LowBits:
    .dbyt $0000, $0001, $0003, $0007, $000F, $001F, $003F, $007F
    .dbyt $00FF, $01FF, $03FF, $07FF, $0FFF, $1FFF, $3FFF, $7FFF
    .dbyt $FFFF

;; `sla R1` by 0 to 15 bits: an `x` runs the instruction at twice the count.
.proc ShiftsLeft
    nop
    sla  R1, 1
    sla  R1, 2
    sla  R1, 3
    sla  R1, 4
    sla  R1, 5
    sla  R1, 6
    sla  R1, 7
    sla  R1, 8
    sla  R1, 9
    sla  R1, 10
    sla  R1, 11
    sla  R1, 12
    sla  R1, 13
    sla  R1, 14
    sla  R1, 15
.endproc

;; `srl R3` by 0 to 15 bits, for `x`.
.proc ShiftsRight
    nop
    srl  R3, 1
    srl  R3, 2
    srl  R3, 3
    srl  R3, 4
    srl  R3, 5
    srl  R3, 6
    srl  R3, 7
    srl  R3, 8
    srl  R3, 9
    srl  R3, 10
    srl  R3, 11
    srl  R3, 12
    srl  R3, 13
    srl  R3, 14
    srl  R3, 15
.endproc

;; `src R0`, which turns R0 0 to 15 bits to the left, for `x`.
.proc Rotations
    nop
    src  R0, 15
    src  R0, 14
    src  R0, 13
    src  R0, 12
    src  R0, 11
    src  R0, 10
    src  R0, 9
    src  R0, 8
    src  R0, 7
    src  R0, 6
    src  R0, 5
    src  R0, 4
    src  R0, 3
    src  R0, 2
    src  R0, 1
.endproc

;; Sets the GROM's or the video chip's address to the p-code at R8, and goes on with it.
;;
;; In: R8 = the next p-code's address; R12 = <NEXT_OPCODE>; R13 = the port that the code is read from; R15 = where the
;;   code is: 1 in the GROMs, $FFFF in VDP RAM, and 0 in the memory expansion
;; Entry: Next = the p-codes that need the address set come here; SetAddress = only sets the address
.proc GoOnReading
    nop

    Next:
    mov  R12, R11

    SetAddress:
    mov  R15, R15
    jgt  InGrom
    jeq  Return
    movb @R8Low, @ADDRESS_WRITE(R13)
    nop
    movb R8, @ADDRESS_WRITE(R13)

    Return:
    b    *R11

    InGrom:
    movb R8, @ADDRESS_WRITE(R13)
    nop
    movb @R8Low, @ADDRESS_WRITE(R13)
    b    *R11
.endproc

;; Reads a word of a segment, whose bytes are in the segment's own order.
;;
;; In: R1 = the address; R13 = the port; R15 = where the segment is; NativeOrder = not 0 when the segment has its high
;;   bytes first
;; Out: R1 = the address after it; R2 = the word
;; Uses: R2
;; Entry: ReadHeaderWord = the same, but in the memory expansion always with the high byte first
.proc ReadSegmentWord
    mov  R15, R15
    jne  FromPort
    mov  *R1+, R2
    mov  @NativeOrder, @NativeOrder
    jne  Return
    swpb R2

    Return:
    b    *R11

    ReadHeaderWord:
    mov  R15, R15
    jne  FromPort
    mov  *R1+, R2
    b    *R11

    FromPort:
    jgt  InGrom
    movb @R1Low, @ADDRESS_WRITE(R13)
    nop
    movb R1, @ADDRESS_WRITE(R13)
    jmp  Read

    InGrom:
    movb R1, @ADDRESS_WRITE(R13)
    nop
    movb @R1Low, @ADDRESS_WRITE(R13)

    Read:
    mov  @NativeOrder, R2
    jne  HighFirst
    movb *R13, @R2Low
    inct R1
    movb *R13, R2
    b    *R11

    HighFirst:
    movb *R13, R2
    inct R1
    movb *R13, @R2Low
    b    *R11
.endproc

;; The workspace and the address of <ReadKeyboard>, for `blwp`.
KeyboardVector:
    .dbyt KeyboardWs
    .dbyt ReadKeyboard

;; Scans the keyboard and stores a new key's character in the queue of characters typed ahead. The characters that the
;; system watches for act at once: they stop the console's output, throw it away, end the program, move the window over
;; the screen's 80 columns, and choose capital letters. While the output is stopped, it waits here for the next key.
;;
;; Out: Stopped, Flushing, CapsOnly, WindowNumber = changed by their keys; R6 = the queue's flags; R7 = the place for
;;   the next key; R12 of PmeWs = <UserBreak>, after the character that ends the program
.proc ReadKeyboard
    bl   @ScanKeys
    clr  R0
    movb @KeyCode, R0
    cb   R0, @NoKey                     ; $FF
    jeq  Leave
    movb @GplStatus, R1
    jeq  SameKey
    mov  @Bits + 18, @RepeatTicks       ; $0200
    jmp  NewKey

    SameKey:
    dec  @RepeatTicks
    jne  Leave
    mov  @Bits + 12, @RepeatTicks       ; $0040

    NewKey:
    ; A key turns the screen on.
    clr  @BlankTicks
    soc  @Bits + 12, @VdpRegisters      ; $0040
    mov  @VdpRegisters, R9
    bl   @SetVdpWrite

    ; FCTN with 7 or 8: the window to the left or right.
    ci   R0, WINDOW_LEFT * 256
    jeq  WindowLeft
    ci   R0, WINDOW_RIGHT * 256
    jeq  WindowRight

    ; The characters of SYSCOM: throw the output away, stop it, end the program, and capitals only.
    cb   @FlushKey, R0
    jne  NotFlush
    inv  @Flushing
    clr  @Stopped
    jmp  Leave

    NotFlush:
    cb   @StopKey, R0
    jne  NotStop
    inv  @Stopped
    jmp  Leave

    NotStop:
    cb   @BreakKey, R0
    jne  NotBreak
    clr  @Flushing
    clr  @Stopped

    ; The interpreter goes on with this error instead of its next p-code.
    mov  @Bits + 6, @ExecutionErrorNumber ; $0008
    li   R1, UserBreak
    mov  R1, @PmeWs + 24
    jmp  Leave

    NotBreak:
    cb   @CapsKey, R0
    jne  NotCapitals
    inv  @CapsOnly
    jmp  Leave

    NotCapitals:
    ; No room for another character.
    coc  @Bits + 14, R6                 ; $0080
    jne  HasRoom
    bl   @Beep
    jmp  Leave

    HasRoom:
    ; A small letter becomes a capital.
    mov  @CapsOnly, R9
    jeq  Store
    cb   R0, @SmallA                    ; $61
    jl   Store
    cb   R0, @SmallZ                    ; $7A
    jh   Store
    sb   @CaseBit, R0                   ; $20

    Store:
    mov  R7, R9
    a    @TypeAhead, R9
    bl   @SetVdpWrite
    movb R0, @VDP_WRITE_DATA(R10)
    inc  R7
    andi R7, $1F
    c    R7, R8
    jne  NotFull
    soc  @Bits + 14, R6                 ; $0080

    NotFull:
    szc  @Bits + 12, R6                 ; $0040

    Leave:
    ; The output stops as long as this has the machine.
    mov  @Stopped, R0
    jne  ReadKeyboard
    rtwp

    WindowRight:
    ; The number of the last window: half a window's width for each, up to column 80.
    li   R2, SCREEN_WIDTH
    s    @WindowWidth, R2
    clr  R1
    mov  @WindowWidth, R0
    srl  R0, 1
    div  R0, R1
    c    R1, @WindowNumber
    jeq  Show
    inc  @WindowNumber
    jmp  Show

    WindowLeft:
    mov  @WindowNumber, R0
    jeq  Show
    dec  @WindowNumber

    Show:
    bl   @ShowWindow
    b    @ReadKeyboard
.endproc

;; Scans the keyboard for one key.
;;
;; Out: KeyCode = the key's character, or $FF for none; GplStatus = $20 for a new key, 0 for one that is still down
;; Uses: R0, R1, R2, R3, R4, R5, R6, R9, R12
;; Entry: ConsoleScan = uses the console's routine, whatever <KeyUnit> is
.proc ScanKeys
    ; The console's own scan, unless a program has put another number than 0 here.
    movb @Blanks, @GplStatus            ; $20
    movb @KeyUnit, R9
    jne  TableScan

    ConsoleScan:
    ; It keeps words where the interpreter has a register: swaps them in, and out again after.
    li   R0, ScanWords
    li   R12, KeyScanWords
    mov  *R0, R1
    mov  *R12+, *R0+
    mov  *R0, R2
    mov  *R12+, *R0+
    mov  *R0, R3
    mov  *R12+, *R0+
    li   R0, VdpRegister1
    mov  *R0+, R4
    mov  *R0+, R5
    mov  *R0+, R9
    movb @VdpRegisters+1, @VdpRegister1
    lwpi GplWs
    bl   @ConsoleKeyScan
    lwpi KeyboardWs
    li   R0, ScanWords
    li   R12, KeyScanWords
    mov  *R0, *R12+
    mov  R1, *R0+
    mov  *R0, *R12+
    mov  R2, *R0+
    mov  *R0, *R12+
    mov  R3, *R0+
    li   R0, VdpRegister1
    mov  R4, *R0+
    mov  R5, *R0+
    mov  R9, *R0+

    Done:
    b    *R11

    TableScan:
    ; A scan with the tables at <KeyTables>: 40 characters each for the keys alone, with FCTN and with SHIFT. It takes
    ; the keys that are down in the columns 0 to 4, so it doesn't see the last column's: `/`, `;`, `P`, `0`, `1`, `A`,
    ; `Q` and `Z`.
    clr  R9
    clr  R0

    Column:
    seto R1
    li   R12, KEY_COLUMN
    swpb R9
    ldcr R9, 3
    swpb R9
    li   R12, KEY_ROWS
    stcr R1, 8
    swpb R1
    inv  R1
    jeq  NextColumn

    ; SHIFT and FCTN, in column 0, pick the table.
    mov  R9, R9
    jne  Found
    coc  @Bits + 10, R1                 ; $0020
    jne  NotShift
    inct R0
    szc  @Bits + 10, R1                 ; $0020
    jmp  NotAlone

    NotShift:
    coc  @Bits + 8, R1                  ; $0010
    jne  Found
    inc  R0

    NotAlone:
    szc  @Bits + 8, R1                  ; $0010
    jne  Found

    NextColumn:
    inc  R9
    ci   R9, 5
    jlt  Column

    ; No key but these. SHIFT pressed and let go without another key gives a blank.
    movb @NoKey, R6                     ; $FF
    movb R6, @KeyCode
    dect R0
    jne  NoShift
    czc  @Bits + 8, R6                  ; $0010
    jne  ShiftDown
    szc  @Bits + 10, R6                 ; $0020

    ShiftDown:
    soc  @Bits + 8, R6                  ; $0010
    jmp  Done

    NoShift:
    coc  @Bits + 8, R6                  ; $0010
    jne  Done
    szc  @Bits + 8, R6                  ; $0010
    czc  @Bits + 10, R6                 ; $0020
    jne  Done
    movb @Blanks, @KeyCode              ; $20
    b    *R11

    Found:
    ; The row, from the highest bit that is set.
    swpb R1
    seto R12

    Row:
    inc  R12
    sla  R1, 1
    jnc  Row
    ci   R12, 4
    jlt  InTable
    neg  R9
    ai   R9, 9
    ai   R12, -4

    InTable:
    ; The key's place in a table of rows of ten.
    li   R1, $0A
    mpy  R12, R1
    a    R2, R9
    swpb R9
    cb   R9, R6
    jne  NewKey
    movb @Zero, @GplStatus              ; $00
    mov  R6, R0
    andi R0, 3
    jmp  Character

    NewKey:
    andi R6, $FFFC
    soc  R0, R6
    movb R9, R6

    Character:
    swpb R9
    li   R1, $28
    mpy  R0, R1
    a    R2, R9
    a    @KeyTables, R9
    swpb R9
    movb R9, *R10
    swpb R9
    movb R9, *R10
    dect R0
    jne  Read
    ori  R6, $30

    Read:
    movb @VDP_READ_DATA(R10), @KeyCode
    b    *R11
.endproc

;; Moves the sprites that a program has set in motion, at each interrupt. A sprite has eight bytes in VDP RAM from $0C80
;; on:
;;
;; - +0: the fractions of its row and column, in 16ths, a byte each.
;; - +2: its speeds down and to the right, a byte each, in 16ths of a dot per interrupt.
;; - +4: the interrupts until its next step, or 0 to go on for ever.
;; - +6: the address of the next step, a <SpriteStep>, or 0 to end there.
;;
;; In: SpritesMoving = the sprites that move
;; Out: SpriteTicks = counted
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
.proc MoveSprites
    ; Counts from the first interrupt that finds two sprites touching.
    mov  @SpriteTicks, R0
    jeq  NotTouched
    ci   R0, $7FFF
    jeq  Start
    jmp  Count

    NotTouched:
    mov  @VdpStatus, R0
    andi R0, SPRITES_TOUCH
    jeq  Start

    Count:
    inc  @SpriteTicks

    Start:
    mov  R11, @SpriteReturn
    clr  R12
    li   R1, 1
    li   R10, SpritesMoving
    mov  *R10, *R10
    jeq  NextWord
    jmp  Test

    NextSprite:
    ; R12 is the sprite's number, and R1 its bit. When the first word is 0, the second one's bits come here with the
    ; numbers 0 to 15, and the return address's as sprites 16 to 31.
    inc  R12
    sla  R1, 1
    jnc  Test
    andi R12, $1F
    jne  NextWord

    Done:
    mov  @SpriteReturn, R11
    b    *R11

    NextWord:
    inct R10
    mov  *R10, *R10
    jeq  Done
    li   R1, 1

    Test:
    mov  *R10, R2
    coc  R1, R2
    jne  NextSprite
    mov  R12, R0
    sla  R0, 3
    ai   R0, SPRITE_MOTIONS
    vdpRead ClockWs, ClockWs + 4, 8
    mov  R12, R0
    sla  R0, 2
    ai   R0, SPRITE_TABLE
    vdpRead ClockWs, ClockWs + 12, 4

    ; Down: over the rows where no sprite shows, 193 to 223.
    bl   @MoveOneWay
    ci   R6, $C0FF
    jle  Down
    ci   R6, $E000
    jh   Down
    movb R3, R3
    jeq  Down
    jgt  Moving
    ai   R6, -$4000

    Moving:
    ai   R6, $2000

    Down:
    ; The same routine for the column, in the low bytes.
    swpb R2
    swpb R3
    swpb R6
    bl   @MoveOneWay
    swpb R2
    swpb R3
    swpb R6

    ; The next step.
    mov  R4, R4
    jeq  Write
    dec  R4
    jne  Write
    mov  R5, R5
    jne  Step

    ; The last one ends the motion and hides the sprite's pattern at the top.
    szc  R1, *R10
    clr  R6
    clr  R7
    jmp  Write

    Step:
    ; A bit of the flags for each value that it sets.
    mov  *R5, R8
    src  R8, 1
    jnc  NoPattern
    movb @SpriteStep::PATTERN + 1(R5), R7

    NoPattern:
    src  R8, 1
    jnc  NoColor
    mov  R7, R9
    andi R9, $80
    swpb R7
    movb @SpriteStep::COLOR + 1(R5), R7
    swpb R7
    soc  R9, R7

    NoColor:
    src  R8, 1
    jnc  NoEarly
    mov  @SpriteStep::EARLY_CLOCK(R5), R9
    jeq  NotEarly
    soc  @EarlyClock, R7
    jmp  NoEarly

    NotEarly:
    szc  @EarlyClock, R7

    NoEarly:
    src  R8, 1
    jnc  NoRow
    movb @SpriteStep::ROW + 1(R5), R6

    NoRow:
    src  R8, 1
    jnc  NoColumn
    swpb R6
    movb @SpriteStep::COLUMN + 1(R5), R6
    swpb R6

    NoColumn:
    src  R8, 1
    jnc  NoRowSpeed
    movb @SpriteStep::ROW_SPEED + 1(R5), R3

    NoRowSpeed:
    src  R8, 1
    jnc  NoColumnSpeed
    swpb R3
    movb @SpriteStep::COLUMN_SPEED + 1(R5), R3
    swpb R3

    NoColumnSpeed:
    mov  @SpriteStep::TICKS(R5), R4
    mov  @SpriteStep::UNUSED(R5), R9

    ; The address of the step after it. The word that R9 gets is not used.
    mov  @SpriteStep::NEXT(R5), R5

    Write:
    vdpWrite ClockWs + 12, ClockWs, 4
    mov  R12, R0
    sla  R0, 3
    ai   R0, SPRITE_MOTIONS
    vdpWrite ClockWs + 4, ClockWs, 8
    b    @NextSprite
.endproc

;; Moves a sprite for one interrupt, down or to the right.
;;
;; In: R2 = the fraction in 16ths, in the high byte; R3 = the speed, in the high byte; R6 = the row or column, in the
;;   high byte
;; Out: R2, R6 = after the move, in the high bytes
;; Uses: R8, R9
.proc MoveOneWay
    clr  R9
    clr  R8
    movb R2, R9
    sra  R9, 4
    movb R3, R8
    sra  R8, 4
    a    R8, R9
    clr  R8
    movb R6, R8
    a    R9, R8
    movb R8, R6
    swpb R8
    srl  R8, 4
    movb R8, R2
    b    *R11
.endproc

;; Plays the music of one sound generator for one interrupt. Music is bytes:
;;
;; - $00 to $3F, and the byte after it: a tone's pitch in Hz, or for the noise generator its kind, 0 to 7.
;; - $40 to $5F: a note of 1 to 32 times the tempo, 0 for 32, held to its end.
;; - $60 to $7F: a note that is silent for its last eighth.
;; - $80: the end. $81: back to the music that called this one, or the end.
;; - $90 to $9F: a number that nothing uses.
;; - $A0 and a byte: the loudness, 0 to 15.
;; - $C0 and a word: a jump. $C1 and a word: a call. Both count from the music's start and its four-byte header.
;; - $C2 and an address: goes to other music. $C3 and an address: calls it.
;; - All others are skipped with their operands: a byte for $B0, a word from $C4 on, and three bytes from $E0 on.
;;
;; In: R1 = the generator, 0 to 3, 3 for noise
;; Keeps: R1
;; Uses: R0, R2, R3, R4, R5
.proc PlayVoice
    mov  R1, R2
    sla  R2, 1
    dec  @VoiceTicks(R2)
    jne  Note
    mov  @VoiceUnits(R2), R0
    ci   R0, $7FFF
    jeq  NextUnit
    inc  @VoiceUnits(R2)

    NextUnit:
    mov  @VoiceTempo(R2), @VoiceTicks(R2)

    Note:
    mov  @VoiceSounding(R2), R0
    jeq  Silent
    dec  @VoiceSounding(R2)
    jne  Done
    mov  @VoiceSilence(R2), R0
    ci   R0, 1
    jeq  Silence
    movb @SilenceCommands(R1), @SoundPort
    jmp  Silence

    Silent:
    mov  @VoiceSilence(R2), R0
    jne  Silence

    Done:
    b    *R11

    Loudness:
    movb @VoiceAttenuation(R1), @SoundPort
    b    *R11

    Silence:
    dec  @VoiceSilence(R2)
    jne  Done

    NextNote:
    mov  @VoicePointer(R2), R3

    NextByte:
    movb *R3+, R0
    coc  @MusicJump, R0
    jne  NotJump
    b    @LongCommand

    NotJump:
    coc  @Bits + 30, R0                 ; $8000
    jeq  Command
    coc  @Bits + 28, R0                 ; $4000
    jeq  Length

    ; A pitch.
    swpb R0
    movb *R3+, R0
    swpb R0
    ci   R1, NOISE
    jeq  Noise

    ; The generators count 111,861 Hz down.
    li   R4, 1
    mov  R0, R5
    srl  R5, 1
    ai   R5, 111875 & $FFFF
    jnc  Divide
    inc  R4

    Divide:
    div  R0, R4
    mov  R4, R5
    andi R4, $03FF
    sla  R4, 4
    swpb R5
    andi R5, $0F00
    ab   @ToneCommands(R1), R5
    movb R5, @SoundPort
    movb R4, @SoundPort
    jmp  NextByte

    Noise:
    ci   R0, 7
    jh   NextByte
    swpb R0
    ab   @ToneCommands(R1), R0
    movb R0, @SoundPort
    jmp  NextByte

    Length:
    mov  R3, @VoicePointer(R2)
    mov  R0, R4
    swpb R4
    andi R4, $1F
    jne  Multiply
    li   R4, $20

    Multiply:
    mpy  @VoiceTempo(R2), R4
    mov  R5, R4
    coc  @Bits + 26, R0                 ; $2000
    jne  Whole

    ; The silent eighth, rounded.
    ai   R5, 4
    srl  R5, 3
    s    R5, R4

    Start:
    mov  R4, @VoiceSounding(R2)
    inc  R5
    mov  R5, @VoiceSilence(R2)
    jmp  Loudness

    Whole:
    clr  R5
    jmp  Start

    Command:
    cb   @MusicReturn, R0
    jeq  GoBack
    coc  @Bits + 26, R0                 ; $2000
    jeq  SetLoudness
    coc  @Bits + 24, R0                 ; $1000
    jeq  Articulation
    cb   @MusicEnd, R0
    jeq  End
    jmp  NextByte

    SetLoudness:
    movb *R3+, R4
    cb   @MusicLoudness, R0
    jne  NextByte
    inv  R4
    andi R4, $0F00
    ab   @LoudnessCommands(R1), R4
    movb R4, @VoiceAttenuation(R1)
    jmp  NextByte

    GoBack:
    movb @VoiceDepth(R1), R3
    jne  Pop

    End:
    movb @SilenceCommands(R1), @VoiceAttenuation(R1)
    clr  @VoiceBase(R2)
    movb @VoiceBase(R2), @VoiceDepth(R1)
    jmp  Loudness

    Pop:
    ; A generator has four levels, of a word each in two tables.
    srl  R3, 8
    mov  R3, R4
    sla  R2, 2
    a    R2, R3
    srl  R2, 2
    mov  @VoiceReturns - 2(R3), @VoicePointer(R2)
    mov  @VoiceBases - 2(R3), @VoiceBase(R2)
    dect R4
    swpb R4
    movb R4, @VoiceDepth(R1)
    b    @NextNote

    Articulation:
    andi R0, $0F00
    movb R0, @VoiceArticulation(R1)
    b    @NextByte

    LongCommand:
    coc  @Bits + 26, R0                 ; $2000
    jeq  SkipThree

    ; A jump, from the music's start.
    cb   @MusicJump, R0
    jne  NotJumpBy
    movb *R3+, R0
    swpb R0
    movb *R3+, R0
    swpb R0
    mov  @VoiceBase(R2), @VoicePointer(R2)
    a    @MusicHeader, @VoicePointer(R2) ; $0004
    a    R0, @VoicePointer(R2)
    jmp  Go

    NotJumpBy:
    cb   @MusicCallBy, R0
    jne  NotCallBy
    movb *R3+, R0
    swpb R0
    movb *R3+, R0
    swpb R0
    mov  @VoiceBase(R2), @VoicePointer(R2)
    a    @MusicHeader, @VoicePointer(R2) ; $0004
    a    R0, @VoicePointer(R2)
    mov  @VoiceBase(R2), R0
    jmp  Push

    NotCallBy:
    cb   @MusicGoto, R0
    jne  NotGoto
    movb *R3+, @VoicePointer(R2)
    movb *R3+, @VoicePointer+1(R2)
    mov  @VoicePointer(R2), @VoiceBase(R2)
    a    @MusicHeader, @VoicePointer(R2) ; $0004
    jmp  Go

    NotGoto:
    cb   @MusicCall, R0
    jne  SkipTwo
    movb *R3+, @VoicePointer(R2)
    movb *R3+, @VoicePointer+1(R2)
    mov  @VoiceBase(R2), R0
    mov  @VoicePointer(R2), @VoiceBase(R2)
    a    @MusicHeader, @VoicePointer(R2) ; $0004

    Push:
    ; The fifth call takes the fourth's place.
    movb @VoiceDepth(R1), R4
    srl  R4, 8
    ci   R4, 8
    jeq  Save
    inct R4

    Save:
    sla  R2, 2
    mov  R4, R5
    a    R2, R4
    srl  R2, 2
    mov  R3, @VoiceReturns - 2(R4)
    mov  R0, @VoiceBases - 2(R4)
    swpb R5
    movb R5, @VoiceDepth(R1)

    Go:
    b    @NextNote

    SkipThree:
    inc  R3

    SkipTwo:
    inct R3
    b    @NextByte
.endproc

;; The bytes at the start of music, before its first note.
MusicHeader:
    .dbyt 4

;; The workspace and address of <VdpRead>, for <vdpRead>.
VdpReadVector:
    .dbyt VdpWs
    .dbyt VdpRead

;; Reads from VDP RAM, for <vdpRead>: three words after the `blwp` say from where, to where and how many bytes.
;;
;; In: VdpWs = has the VDP's address port in R10
;; Uses: R1, R2, R3, R9
.proc VdpRead
    mov  *R14+, R1
    mov  *R14+, R2
    mov  *R14+, R3
    mov  *R1, R9
    bl   @SetVdpWrite::ForRead

    Next:
    movb @VDP_READ_DATA(R10), *R2+
    dec  R3
    jne  Next
    rtwp
.endproc

;; The workspace and address of <VdpWrite>, for <vdpWrite>.
VdpWriteVector:
    .dbyt VdpWs
    .dbyt VdpWrite

;; Writes to VDP RAM: the words after the `blwp` say where the bytes are, where they go, and how many.
;;
;; In: VdpWs = has the VDP's address port in R10
;; Uses: R1, R2, R3, R9
;; Entry: TakeTwo = the first word is in R1 already; Start = all three are
.proc VdpWrite
    mov  *R14+, R1

    TakeTwo:
    mov  *R14+, R2
    mov  *R14+, R3

    Start:
    mov  *R2, R9
    bl   @SetVdpWrite

    Next:
    movb *R1+, @VDP_WRITE_DATA(R10)
    dec  R3
    jne  Next

    Done:
    rtwp
.endproc

VdpWriteFromVector:
    .dbyt VdpWs
    .dbyt VdpWriteFrom

;; As <VdpWrite>, for <vdpWriteFrom>: the first word says where the buffer's address is.
.proc VdpWriteFrom
    mov  *R14+, R1
    mov  *R1, R1
    jmp  VdpWrite::TakeTwo
.endproc

VdpWriteWithVector:
    .dbyt VdpWs
    .dbyt VdpWriteWith

;; As <VdpWrite>, for <vdpWriteWith>: all three words are addresses of the values. It writes nothing for a length of 0.
.proc VdpWriteWith
    mov  *R14+, R1
    mov  *R14+, R2
    mov  *R14+, R3
    mov  *R1, R1
    mov  *R3, R3
    jeq  VdpWrite::Done
    jmp  VdpWrite::Start
.endproc

;; Sets the VDP's address for writing.
;;
;; In: R9 = the address, or a register's value and command; R10 = the VDP's address port
;; Out: R9 = the address with the bit for writing
;; Entry: ForRead = sets it for reading, or as R9 has it
.proc SetVdpWrite
    ori  R9, $4000

    ForRead:
    swpb R9
    movb R9, *R10
    swpb R9
    movb R9, *R10
    b    *R11
.endproc

;; Copies the window of the 80 columns that <WindowNumber> says to the screen.
;;
;; In: VdpWs = has the VDP's address port in R10
.proc ShowWindow
    blwp @ShowWindowVector
    b    *R11
.endproc

ShowWindowVector:
    .dbyt VdpWs
    .dbyt CopyWindow

.proc CopyWindow
    ; The windows are half their width apart.
    mov  @WindowWidth, R3
    srl  R3, 1
    mpy  @WindowNumber, R3
    a    @ScreenImage, R4
    li   R9, SCREEN_TABLE
    bl   @SetVdpWrite
    mov  @ScreenLines, R0

    NextRow:
    mov  R4, R2
    mov  @WindowWidth, R3

    NextCharacter:
    movb *R2+, @VDP_WRITE_DATA(R10)
    dec  R3
    jne  NextCharacter
    ai   R4, SCREEN_WIDTH
    dec  R0
    jne  NextRow
    rtwp
.endproc

;; The console's bell: plays <BellSound>.
;;
;; Uses: R1, R2, R3, R4
.proc Beep
    li   R3, BellSound

    NextStep:
    movb *R3+, R4
    srl  R4, 8

    NextByte:
    movb *R3+, @SoundPort
    dec  R4
    jne  NextByte
    movb *R3+, R2
    jeq  Done
    srl  R2, 8

    Wait:
    ; About a third of a second for each unit.
    li   R1, $8000

    Count:
    dec  R1
    jne  Count
    dec  R2
    jne  Wait
    jmp  NextStep

    Done:
    b    *R11
.endproc

;; The bell: how many bytes for the sound chip and the bytes, then how long to wait, or 0 for the end.
BellSound:
    .byte 6, $BF, $DF, $FF, $80, 5, $92, 1
    .byte 1, $9F, 0, 0

;; Goes on here after the character that ends a program: an execution error with the number in <ExecutionErrorNumber>.
.proc UserBreak
    li   R12, NEXT_OPCODE
    mov  @ExecutionErrorNumber, R1
    jmp  ExecutionError::WithNumber
.endproc

;; Reports a fault or an error that a p-code found. For a fault, the operating system's Faulthandler gets the segment or
;; the stack ready, and the p-code runs again. For an error it calls the KERNEL's procedure for execution errors.
;;
;; In: R5 = the segment's E_Rec for <SEGMENT_FAULT>; the word after the call = <SEGMENT_FAULT>, <STACK_FAULT> or the
;;   error's number
;; Entry: WithNumber = the number is in R1
.proc ExecutionError
    mov  *R11, R1
    clr  @OnlyLook

    WithNumber:
    ci   R1, SEGMENT_FAULT
    jne  NotSegment
    mov  R5, @FaultMessage + 2
    clr  @FaultMessage + 4
    jmp  Fault

    NotSegment:
    ci   R1, STACK_FAULT
    jne  Error
    mov  @FaultRec, @FaultMessage + 2
    mov  @StackNeeded, R2
    srl  R2, 1
    mov  R2, @FaultMessage + 4

    Fault:
    ; The task goes with the message, and the signal starts Faulthandler.
    mov  @CurrentTask, @FaultMessage
    mov  R1, @FaultMessage + 6
    li   R1, FaultSemaphore
    dect R10
    mov  R1, *R10
    li   R1, Signal::Go
    b    *R1

    Error:
    ; The parameters of the error procedure, which must not need more stack.
    dect R10
    clr  *R10
    dect R10
    clr  *R10
    inc  @NoStackCheck
    dect R10
    mov  R1, *R10
    mov  R14, @CallStaticLink
    li   R1, SystemVector
    mov  @2(R1), R5
    li   R3, EXECUTION_ERROR_PROCEDURE
    li   R11, CallExternalGlobal::Enter
    b    @FindSegment::Known
.endproc

;; <NAT> (168): runs the machine code that follows, from the next even address. The code returns by `bl *R11` right
;; before the next p-code.
.proc EnterNative
    .dbyt * + 2
    inc  R8
    andi R8, $FFFE
    bl   *R8
    mov  R11, R8
    b    *R12
.endproc

;; <NAT>-INFO (169): skips the information on machine code: as many bytes as its operand says.
.proc SkipNativeInformation
    .dbyt TAKE_BYTE
    a    R3, R8
    b    @GoOnReading::Next
.endproc

;; No p-code (64 to 95, 170, 175, 247 to 254): an execution error, "unimplemented instruction".
.proc NoOpcode
    .dbyt * + 2
    bl   @ExecutionError
    .dbyt 11
.endproc

;; <BPT> (158): the execution error for a breakpoint.
.proc BreakPoint
    .dbyt * + 2
    bl   @ExecutionError
    .dbyt 16
.endproc

;; <TJP> (241): jumps if the word on the stack is odd, which is true.
.proc JumpIfTrue
    .dbyt TAKE_BYTE
    mov  *R10+, R1
    srl  R1, 1
    joc  JumpIfFalse::Short
    b    *R12
.endproc

;; <FJP> (212): jumps if the word on the stack is even, which is false.
;; Entry: Short = jumps by the signed byte in R3
.proc JumpIfFalse
    .dbyt TAKE_BYTE
    mov  *R10+, R1
    srl  R1, 1
    jnc  Short
    b    *R12

    Short:
    ci   R3, $80
    jlt  Forward

    Negative:
    ori  R3, $FF00

    Forward:
    a    R3, R8
    jmp  JumpLong::Interrupts
.endproc

;; <UJP> (138): jumps by a signed byte.
.proc Jump
    .dbyt TAKE_BYTE
    jlt  JumpIfFalse::Negative
    jmp  JumpIfFalse::Forward
.endproc

;; <EFJ> (210): jumps if the two words on the stack differ.
.proc JumpIfNotEqual
    .dbyt TAKE_BYTE
    s    *R10+, *R10+
    jne  JumpIfFalse::Short
    b    *R12
.endproc

;; <NFJ> (211): jumps if the two words on the stack are the same.
.proc JumpIfEqual
    .dbyt TAKE_BYTE
    s    *R10+, *R10+
    jeq  JumpIfFalse::Short
    b    *R12
.endproc

;; <UJPL> (139): jumps by a word, low byte first. After a jump, the interpreter lets the interrupts in.
;; Entry: Go = jumps by the bytes in R3 and R4; Interrupts = goes on after a jump, once an interrupt that waits is
;; served
.proc JumpLong
    .dbyt TAKE_TWO_BYTES

    Go:
    movb @R3Low, R4
    a    R4, R8

    Interrupts:
    ; R12 is also the CRU's base, so it is out of the way for a moment. After the user's break it has another value.
    mov  R12, R6
    clr  R12
    tb   VDP_INTERRUPT
    jeq  None
    blwp @ClockVector
    mov  R12, R12
    jne  Done

    None:
    mov  R6, R12

    Done:
    b    @GoOnReading::Next
.endproc

;; <FJPL> (213): jumps by a word if the word on the stack is even.
.proc JumpLongIfFalse
    .dbyt TAKE_TWO_BYTES
    mov  *R10+, R1
    srl  R1, 1
    jnc  JumpLong::Go
    b    *R12
.endproc

;; <XJP> (214): jumps by the entry of a table for the value on the stack: the table has the lowest value, the highest
;; one and a distance for each, and its operand is its place in the segment's constants.
.proc CaseJump
    ; The range, then the value's distance.
    .dbyt TAKE_BIG
    sla  R3, 1
    a    @ConstantPool, R3
    mov  R3, R1
    bl   @ReadSegmentWord
    mov  R2, R0
    bl   @ReadSegmentWord
    mov  *R10+, R3
    c    R3, R2
    jgt  Done
    s    R0, R3
    jlt  Done
    sla  R3, 1
    a    R3, R1
    bl   @ReadSegmentWord
    a    R2, R8

    Done:
    b    @GoOnReading::Next
.endproc

;; SLDC (0 to 31): pushes the constant that the opcode is, 0 to 31.
.proc LoadShortConstant
    .dbyt * + 2

    ; The opcode is in R1, twice.
    srl  R1, 1
    dect R10
    mov  R1, *R10
    b    *R12
.endproc

;; SLDL (32 to 47): pushes the local variable 1 to 16.
.proc LoadShortLocal
    .dbyt * + 2

    ; From the opcode, twice, to the place in the procedure's data: the first variable is at the end of a <Mscw>.
    a    R9, R1
    dect R10
    mov  @-54(R1), *R10
    b    *R12
.endproc

;; SLDO (48 to 63): pushes the global variable 1 to 16.
.proc LoadShortGlobal
    .dbyt * + 2

    ; As <LoadShortLocal>, from the segment's global data.
    a    R14, R1
    dect R10
    mov  @-86(R1), *R10
    b    *R12
.endproc

;; SIND (120 to 127): pushes the word 0 to 7 words after the address on the stack.
.proc LoadShortIndexed
    .dbyt * + 2
    ai   R1, -2 * $78
    a    *R10, R1
    mov  *R1, *R10
    b    *R12
.endproc

;; NOP (156, 255): does nothing.
.proc NoOperation
    .dbyt NEXT_OPCODE
.endproc

;; LDB (167): pushes the byte at an index from an address.
.proc LoadByte
    .dbyt * + 2
    mov  *R10+, R1
    a    *R10, R1
    clr  *R10
    movb *R1, @1(R10)
    b    *R12
.endproc

;; STB (200): stores a byte at an index from an address.
.proc StoreByte
    .dbyt * + 2

    ; The stack: the byte, the index, and the address.
    mov  @2(R10), R1
    a    @4(R10), R1
    movb @1(R10), *R1
    ai   R10, 6
    b    *R12
.endproc

;; IND (230): pushes the word at an offset in words from the address on the stack.
.proc LoadIndexed
    .dbyt TAKE_BIG
    sla  R3, 1
    a    *R10, R3

    ; The stack keeps the place.
    mov  *R3, *R10
    b    *R12
.endproc

;; INC (231): adds an offset in words to the address on the stack.
.proc Increment
    .dbyt TAKE_BIG
    sla  R3, 1
    a    R3, *R10
    b    *R12
.endproc

;; <IXA> (215): adds an index, times the element's size in words, to the address on the stack.
.proc IndexArray
    .dbyt TAKE_BIG
    mov  *R10+, R0
    jeq  Done
    mpy  R3, R0
    sla  R1, 1
    a    R1, *R10

    Done:
    b    *R12
.endproc

;; <LDCN> (152): pushes the pointer NIL.
.proc LoadNil
    .dbyt * + 2
    dect R10
    clr  *R10
    b    *R12
.endproc

;; <LDCI> (129): pushes a word, low byte first.
.proc LoadConstantWord
    .dbyt TAKE_TWO_BYTES
    movb @R3Low, R4
    dect R10
    mov  R4, *R10
    b    *R12
.endproc

;; <LDL> (135): pushes a local variable.
.proc LoadLocal
    .dbyt TAKE_BIG
    sla  R3, 1
    a    R9, R3
    dect R10
    mov  @Mscw::PROCEDURE(R3), *R10
    b    *R12
.endproc

;; <LLA> (132): pushes a local variable's address.
.proc LocalAddress
    .dbyt TAKE_BIG
    sla  R3, 1
    ai   R3, Mscw::PROCEDURE
    mov  R3, R1
    jmp  ShortLocalAddress::FromMark
.endproc

;; SLLA (96 to 103): pushes the address of the local variable 1 to 8.
.proc ShortLocalAddress
    .dbyt * + 2

    ; From the opcode, twice, to the variable's offset.
    ai   R1, .sizeof(Mscw) - 2 * $60
    andi R1, $FFFE

    FromMark:
    a    R9, R1
    dect R10
    mov  R1, *R10
    b    *R12
.endproc

;; <STL> (164): stores in a local variable.
.proc StoreLocal
    .dbyt TAKE_BIG
    sla  R3, 1
    mov  R3, R1
    jmp  StoreShortLocal+6
.endproc

;; SSTL (104 to 111): stores in the local variable 1 to 8.
.proc StoreShortLocal
    .dbyt * + 2
    ai   R1, -206
    a    R9, R1
    mov  *R10+, @Mscw::PROCEDURE(R1)
    b    *R12
.endproc

;; <LDO> (133): pushes a global variable.
.proc LoadGlobal
    .dbyt TAKE_BIG
    sla  R3, 1
    a    R14, R3
    dect R10
    mov  @Mscw::PROCEDURE(R3), *R10
    b    *R12
.endproc

;; <LAO> (134): pushes a global variable's address.
.proc GlobalAddress
    .dbyt TAKE_BIG
    sla  R3, 1
    a    R14, R3
    ai   R3, Mscw::PROCEDURE
    dect R10
    mov  R3, *R10
    b    *R12
.endproc

;; <SRO> (165): stores in a global variable.
.proc StoreGlobal
    .dbyt TAKE_BIG
    sla  R3, 1
    a    R14, R3
    mov  *R10+, @Mscw::PROCEDURE(R3)
    b    *R12
.endproc

;; SLOD1 (173): pushes a variable of the procedure that has this one in it.
.proc LoadOneOut
    .dbyt TAKE_BIG
    li   R4, 1
    jmp  LoadIntermediate::Outwards
.endproc

;; SLOD2 (174): pushes a variable of the procedure two levels out.
.proc LoadTwoOut
    .dbyt TAKE_BIG
    li   R4, 2
    jmp  LoadIntermediate::Outwards
.endproc

;; <LOD> (137): pushes a variable of a procedure some levels out.
.proc LoadIntermediate
    .dbyt TAKE_BYTE_BIG

    Outwards:
    mov  R9, R2

    NextLevel:
    mov  *R2, R2
    dec  R4
    jgt  NextLevel
    sla  R3, 1
    a    R2, R3
    dect R10
    mov  @Mscw::PROCEDURE(R3), *R10
    b    *R12
.endproc

;; LDA (136): pushes the address of a variable some levels out.
.proc IntermediateAddress
    .dbyt TAKE_BYTE_BIG
    mov  R9, R2

    NextLevel:
    mov  *R2, R2
    dec  R4
    jgt  NextLevel
    sla  R3, 1
    ai   R3, Mscw::PROCEDURE
    a    R2, R3
    dect R10
    mov  R3, *R10
    b    *R12
.endproc

;; STR (166): stores in a variable some levels out.
.proc StoreIntermediate
    .dbyt TAKE_BYTE_BIG
    mov  R9, R2

    NextLevel:
    mov  *R2, R2
    dec  R4
    jgt  NextLevel
    sla  R3, 1
    a    R2, R3
    mov  *R10+, @Mscw::PROCEDURE(R3)
    b    *R12
.endproc

;; <STO> (196): stores a word at an address.
.proc StoreIndirect
    .dbyt * + 2
    mov  @2(R10), R1
    mov  *R10+, *R1
    inct R10
    b    *R12
.endproc

;; Finds a global variable of another segment.
;;
;; In: R3 = the variable's number; R4 = the segment's number in the environment
;; Out: R4 = the address of the word <Mscw::PROCEDURE> bytes before it
.proc FindExternal
    sla  R4, 1
    a    @CurrentVector, R4
    mov  *R4, R4
    mov  @0(R4), R4
    sla  R3, 1
    a    R3, R4
    b    *R11
.endproc

;; <LDE> (154): pushes a global variable of another segment.
.proc LoadExternal
    .dbyt TAKE_BYTE_BIG
    bl   @FindExternal
    dect R10
    mov  @Mscw::PROCEDURE(R4), *R10
    b    *R12
.endproc

;; <LAE> (155): pushes the address of another segment's global variable.
.proc ExternalAddress
    .dbyt TAKE_BYTE_BIG
    bl   @FindExternal
    ai   R4, Mscw::PROCEDURE
    dect R10
    mov  R4, *R10
    b    *R12
.endproc

;; <STE> (217): stores in another segment's global variable.
.proc StoreExternal
    .dbyt TAKE_BYTE_BIG
    bl   @FindExternal
    mov  *R10+, @Mscw::PROCEDURE(R4)
    b    *R12
.endproc

;; LDM (208): pushes words from an address, up to 255.
.proc LoadMultiple
    .dbyt TAKE_BYTE

    ; It runs again after a stack fault, from here.
    mov  R8, @PcodeStart
    dect @PcodeStart
    sla  R3, 1
    mov  R3, @StackNeeded
    mov  @CurrentRec, @FaultRec
    bl   @NeedStack
    mov  *R10+, R2
    a    @StackNeeded, R2
    dect R2
    ci   R3, 0
    jeq  Done

    Next:
    dect R10
    mov  *R2, *R10
    dect R2
    dect R3
    jgt  Next

    Done:
    b    *R12
.endproc

;; <STM> (142): stores the words on the stack at the address under them.
.proc StoreMultiple
    .dbyt TAKE_BYTE
    jeq  Done

    ; The address is under the words.
    mov  R10, R1
    a    R3, R1
    a    R3, R1
    mov  *R1, R1

    Next:
    mov  *R10+, *R1+
    dec  R3
    jgt  Next

    Done:
    inct R10
    b    *R12
.endproc

;; LSL (153): pushes the static link some levels out, for the call of a procedure that is a parameter.
.proc LoadStaticLink
    .dbyt TAKE_BYTE
    mov  R9, R2
    mov  R3, R3
    jeq  Push

    NextLevel:
    mov  *R2, R2
    dec  R3
    jgt  NextLevel

    Push:
    dect R10
    mov  R2, *R10
    b    *R12
.endproc

;; LDCB (128): pushes a constant from 0 to 255.
.proc LoadConstantByte
    .dbyt TAKE_BYTE
    dect R10
    mov  R3, *R10
    b    *R12
.endproc

;; MOV (197): copies words to an address from another one, or from the segment's constants, turning the bytes of words
;; around if the segment has them so.
.proc Move
    .dbyt TAKE_BYTE_BIG
    mov  R3, R1
    jeq  Done

    ; The mode: 0 between variables, 1 for a constant as it is, and 2 for one in the segment's byte order.
    mov  *R10+, R3
    mov  *R10+, R2
    mov  R4, R5
    jeq  InMemory
    a    @SegmentBase, R3
    jmp  FromSegment

    InMemory:
    c    @NativeOrder, @True            ; $0001
    jeq  Next
    ci   R5, 2
    jne  Next

    NextTurned:
    mov  *R3+, *R2+
    swpb @-2(R2)
    dec  R1
    jgt  NextTurned
    b    *R12

    Next:
    mov  *R3+, *R2+
    dec  R1
    jgt  Next

    Done:
    b    *R12

    FromSegment:
    mov  R15, R15
    jeq  InMemory

    ; In the GROMs or in VDP RAM.
    mov  R8, R4
    mov  R3, R8
    bl   @GoOnReading::SetAddress
    mov  @NativeOrder, R0
    jne  NextHighFirst
    ci   R5, 2
    jne  NextHighFirst

    NextLowFirst:
    movb *R13, R0
    swpb R0
    movb *R13, R0
    mov  R0, *R2+
    dec  R1
    jgt  NextLowFirst

    Restore:
    mov  R4, R8
    b    @GoOnReading::Next

    NextHighFirst:
    movb *R13, R0
    nop
    movb *R13, @R0Low
    mov  R0, *R2+
    dec  R1
    jgt  NextHighFirst
    jmp  Restore
.endproc

;; The bytes of a real.
RealSize:
    .dbyt REAL_SIZE

;; <LDCRL> (242): pushes a real of the segment's constants.
.proc LoadRealConstant
    .dbyt * + 2
    mov  R8, @PcodeStart
    dec  @PcodeStart
    li   R2, Offset
    b    @TAKE_BIG

    Offset:
    li   R1, REAL_SIZE / 2
    clr  R5
    mov  @RealSize, @StackNeeded        ; $0008
    jmp  LoadConstants::Go
.endproc

;; <LDC> (131): pushes words of the segment's constants.
.proc LoadConstants
    .dbyt * + 2

    ; The mode, the offset and the number of words, whose bytes the interpreter's routines take in two calls.
    mov  R8, @PcodeStart
    dec  @PcodeStart
    li   R2, Address
    b    @TAKE_BYTE_BIG

    Address:
    mov  R4, R5
    mov  R3, R4
    li   R2, Length
    b    @TAKE_BYTE

    Length:
    mov  R3, R1
    jne  NotNone
    b    *R12

    NotNone:
    sla  R3, 1
    mov  R3, @StackNeeded
    mov  R4, R3

    Go:
    mov  @CurrentRec, @FaultRec
    bl   @NeedStack

    ; Room on the stack, and then as a copy to there.
    s    R1, R10
    s    R1, R10
    mov  R10, R2
    sla  R3, 1
    a    @ConstantPool, R3
    jmp  Move::FromSegment
.endproc

;; <LCO> (130): pushes the offset in the segment of a constant.
.proc ConstantOffset
    .dbyt TAKE_BIG
    sla  R3, 1
    a    @ConstantPoolOffset, R3
    dect R10
    mov  R3, *R10
    b    *R12
.endproc

;; <SWAP> (189): exchanges the two words on the stack.
.proc Swap
    .dbyt * + 2
    mov  *R10, R1
    mov  @2(R10), *R10
    mov  R1, @2(R10)
    b    *R12
.endproc

;; <DUP1> (226): pushes the word on the stack again.
.proc Duplicate
    .dbyt * + 2
    dect R10
    mov  @2(R10), *R10
    b    *R12
.endproc

;; <DUPR> (198): pushes the real on the stack again.
.proc DuplicateReal
    .dbyt * + 2
    mov  R10, R1

    ; Four words.
    ai   R10, -8
    mov  R10, R2
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    mov  *R1, *R2
    b    *R12
.endproc

;; <LPR> (157): pushes a register of the p-machine. Its number is a word's in the running task's TIB, once the registers
;; are stored there, or negative: -1 for the running task, -2 for the environment vector, -3 for the first task that is
;; ready.
.proc LoadRegister
    .dbyt * + 2
    mov  *R10+, R1

    ; Registers of the task: stored first.
    sla  R1, 1
    jlt  Global
    a    @CurrentTask, R1
    bl   @SaveTask
    dect R10
    mov  *R1, *R10
    b    *R12

    Global:
    dect R10
    mov  @MachineCode(R1), *R10
    b    *R12
.endproc

;; <SPR> (209): stores in a register of the p-machine, numbered as for <LoadRegister>.
.proc StoreRegister
    .dbyt * + 2
    mov  *R10+, R0
    mov  *R10+, R1
    sla  R1, 1
    jlt  Global
    bl   @SaveTask
    a    @CurrentTask, R1
    mov  R0, *R1

    ; The task goes on with the registers as they are now.
    li   R11, GoOnReading::Next
    b    @GoOn

    Global:
    mov  R0, @MachineCode(R1)
    b    *R12
.endproc

;; SCPI1 (239): calls a procedure of the segment that is one level out.
.proc CallOneOut
    .dbyt TAKE_BYTE
    li   R4, 1
    jmp  CallTwoOut::Go
.endproc

;; SCPI2 (240): calls a procedure of the segment that is two levels out.
.proc CallTwoOut
    .dbyt TAKE_BYTE
    li   R4, 2

    Go:
    mov  R8, @PcodeStart
    dect @PcodeStart
    li   R11, CallGlobal::Known
    b    @FindLevel
.endproc

;; <CIP> (146): calls a procedure of the segment that is some levels out.
.proc CallIntermediate
    .dbyt TAKE_TWO_BYTES
    mov  R8, R2
    ai   R2, -3
    mov  R2, @PcodeStart
    li   R11, CallGlobal::Known
    b    @FindLevel
.endproc

;; <CLP> (144): calls a procedure that is in this one.
.proc CallLocal
    .dbyt TAKE_BYTE
    mov  R9, @CallStaticLink
    jmp  CallGlobal::Go
.endproc

;; <CGP> (145): calls a procedure of the segment's outer level.
.proc CallGlobal
    .dbyt TAKE_BYTE
    mov  R14, @CallStaticLink

    Go:
    ; A call in the same segment.
    mov  R8, @PcodeStart
    dect @PcodeStart

    Known:
    mov  @ProcedureDictionary, R4
    mov  @CurrentRec, R5
    mov  @SegmentBase, R6
    bl   @EnterProcedure
    b    @GoOnReading::Next
.endproc

;; <CXI> (149): calls a procedure some levels out in another segment.
.proc CallExternalIntermediate
    .dbyt TAKE_BYTE
    mov  R8, @PcodeStart
    dect @PcodeStart

    ; The number of levels comes after the segment's.
    mov  R3, R5
    li   R2, Level
    b    @TAKE_TWO_BYTES

    Level:
    li   R11, CallExternalGlobal::Find
    b    @FindLevel
.endproc

;; <CXL> (147): calls a procedure in this one, in another segment.
.proc CallExternalLocal
    .dbyt TAKE_TWO_BYTES
    mov  R9, @CallStaticLink
    jmp  CallExternalGlobal::External
.endproc

;; SCXG1 (112): calls a procedure of the KERNEL, or the interpreter's own routine for it.
.proc CallKernel
    .dbyt TAKE_BYTE

    ; The interpreter may have the procedure: it doesn't come back then.
    bl   @FindIntrinsic
    mov  @OneWord, R5                   ; $0001
    jmp  CallSegment::Go
.endproc

;; SCXG (113 to 119): calls a procedure of the segment 2 to 8.
.proc CallSegment
    .dbyt TAKE_BYTE

    ; The segment's number, from the opcode, twice.
    srl  R1, 1
    ai   R1, 2 - $71
    mov  R1, R5

    Go:
    mov  R8, @PcodeStart
    dect @PcodeStart
    mov  R14, @CallStaticLink
    jmp  CallExternalGlobal::Find
.endproc

;; <CXG> (148): calls a procedure of another segment's outer level.
;; Entry: Find = calls it, with its number in R3 and the segment's in R5; Enter = calls it, with the segment's E_Rec in
;; R5 and its address in R4
.proc CallExternalGlobal
    .dbyt TAKE_TWO_BYTES

    ; The KERNEL again.
    ci   R4, 1
    jne  NotKernel
    bl   @FindIntrinsic

    NotKernel:
    mov  R14, @CallStaticLink

    External:
    mov  R8, R2
    ai   R2, -3
    mov  R2, @PcodeStart
    mov  R4, R5

    Find:
    bl   @FindSegment

    Enter:
    mov  R4, R6
    bl   @SetSegmentTables
    bl   @EnterProcedure
    bl   @EnterSegment
    b    @GoOnReading::Next
.endproc

;; <CFP> (151): calls a procedure that is a parameter: the stack has its number, its segment's E_Rec and its static
;; link.
.proc CallFormal
    .dbyt * + 2

    ; The three words of the parameter come off the stack in <EnterProcedure>.
    mov  R8, @PcodeStart
    dec  @PcodeStart
    inc  @Formal
    mov  @2(R10), R5
    bl   @FindSegment::Known
    mov  *R10, R3
    mov  @4(R10), @CallStaticLink
    jmp  CallExternalGlobal::Enter
.endproc

;; Goes to the interpreter's own routine for a procedure of the KERNEL, if there is one.
;;
;; In: R3 = the procedure's number
;; Keeps: R3
;; Uses: R2
.proc FindIntrinsic
    ci   R3, LAST_INTRINSIC
    jgt  Done
    sla  R3, 1
    mov  @IntrinsicTable - 2(R3), R2
    jeq  NotHere
    b    *R2

    NotHere:
    sra  R3, 1

    Done:
    b    *R11
.endproc

;; Finds the activation record of a procedure some levels out, for a call's static link.
;;
;; In: R4 = the levels
;; Out: CallStaticLink = the record's address
;; Uses: R2, R4
.proc FindLevel
    mov  R9, R2
    mov  R4, R4
    jeq  Found

    NextLevel:
    mov  *R2, R2
    dec  R4
    jgt  NextLevel

    Found:
    mov  R2, @CallStaticLink
    b    *R11
.endproc

;; Calls a procedure: makes room for its variables on the stack and puts an activation record, a <Mscw>, under them. The
;; word before a procedure's code is the number of its variables' words, and negative for a procedure of machine code.
;;
;; In: R3 = the procedure's number; R4 = the address of its segment's procedure dictionary; R5 = the segment's E_Rec;
;;   R6 = the segment's address; CallStaticLink = the static link; PcodeStart = the p-code's address, to run it again
;; Out: R8, R9, R10, CurrentProcedure = the procedure's
.proc EnterProcedure
    mov  R11, @EnterReturn

    ; The dictionary goes down from its address: the procedure's place in words.
    mov  R3, R1
    sla  R1, 1
    neg  R1
    a    R4, R1
    bl   @ReadSegmentWord::ReadHeaderWord
    sla  R2, 1
    a    R6, R2
    mov  R2, R1
    bl   @ReadSegmentWord::ReadHeaderWord

    ; The procedure's first p-code, and the size of its variables.
    mov  R1, @Work
    clr  @MachineCode
    sla  R2, 1
    jgt  Size
    jeq  Size
    neg  R2
    inc  @MachineCode

    Size:
    ai   R2, .sizeof(Mscw)

    ; No check for the error procedure.
    mov  @NoStackCheck, R0
    jne  Enough
    mov  R2, @StackNeeded
    mov  R5, @FaultRec
    bl   @NeedStack

    Enough:
    clr  @NoStackCheck

    ; The words of a formal procedure.
    mov  @Formal, R0
    jeq  NoFormal
    ai   R10, 6
    clr  @Formal

    NoFormal:
    mov  @MachineCode, R0
    jeq  Pcode

    ; Machine code: it may have called another segment, so the port and the loop are set for this one again.
    clr  @MachineCode
    bl   *R1
    mov  @CurrentRec, R5
    bl   @FindSegment::Known

    ; The segment's constants and procedures again.
    bl   @SetSegmentTables
    b    @GoOnReading::Next

    Pcode:
    s    R2, R10
    s    @SegmentBase, R8
    mov  @CurrentProcedure, @Mscw::PROCEDURE(R10)
    mov  @CurrentRec, @Mscw::REC(R10)
    mov  R8, @Mscw::IPC(R10)
    mov  R9, @Mscw::DYNAMIC_LINK(R10)
    mov  @CallStaticLink, @Mscw::STATIC_LINK(R10)
    mov  R1, R8
    mov  R3, @CurrentProcedure

    ; The address of the procedure's first p-code, for the system's message of an error.
    mov  R10, R9
    dect R10
    mov  @Work, *R10
    mov  @EnterReturn, R11
    b    *R11
.endproc

;; Makes a segment the current one.
;;
;; In: R5 = its E_Rec; R6 = its address
;; Out: R14, CurrentRec, CurrentVector, CurrentSib, SegmentBase = the segment's
;; Uses: R2, R5
;; Entry: Count = only makes the segment more active, so that it stays in the pool
.proc EnterSegment
    mov  R5, @CurrentRec
    mov  @Erec::VECTOR(R5), @CurrentVector
    mov  @Erec::DATA(R5), R14
    mov  @Erec::SIB(R5), R5
    mov  R5, @CurrentSib
    mov  R6, @SegmentBase

    Count:
    mov  @CurrentSib, R2

    ; When the count gets too large, all segments' are halved.
    a    @ActivityStep, @Sib::ACTIVITY(R2) ; $0006
    jno  Done
    b    @HalveActivity

    Done:
    b    *R11
.endproc

;; Checks that the stack has room, and leaves 80 bytes. Without it, there is a fault and the p-code runs again.
;;
;; In: StackNeeded = the bytes
;; Uses: R4
.proc NeedStack
    mov  @CurrentTask, R4
    mov  @Tib::STACK_LOW(R4), R4
    ai   R4, STACK_RESERVE
    joc  TooSmall
    a    @StackNeeded, R4
    joc  TooSmall
    c    R4, R10
    jl   Done

    TooSmall:
    li   R4, STACK_RESERVE
    a    R4, @StackNeeded
    mov  @PcodeStart, R8
    bl   @ExecutionError
    .dbyt 129

    Done:
    b    *R11
.endproc

;; Finds a segment and sets the interpreter for the memory that it is in. A segment on a disk comes to the pool, by
;; a fault if there is no room for it, after which the p-code runs again. One in a GROM runs from there.
;;
;; In: R5 = the segment's number in the environment
;; Out: R4 = the segment's address; R5 = its E_Rec; R13 = the port for its code; R15 = where it is
;; Uses: R0, R1, R2
;; Entry: Known = R5 is the E_Rec
.proc FindSegment
    sla  R5, 1
    a    @CurrentVector, R5
    mov  *R5, R5

    Known:
    mov  R15, R0

    ; In the memory expansion.
    mov  @Erec::SIB(R5), R1
    mov  *R1, R4
    jeq  NotInMemory
    clr  R2
    jmp  Kind

    NotInMemory:
    ; A segment with machine code runs from the memory expansion only.
    mov  @Sib::MACHINE(R1), R2
    jeq  PcodeOnly

    Fault:
    mov  @PcodeStart, R8
    bl   @ExecutionError
    .dbyt 128

    PcodeOnly:
    ; The segment's unit: 13 to 30 are VDP RAM and the GROMs.
    mov  @Sib::VOLUME(R1), R4
    mov  *R4, R4
    ci   R4, FIRST_GROM_UNIT
    jlt  FromDisk
    ci   R4, LAST_GROM_UNIT + 1
    jlt  FromGrom

    FromDisk:
    mov  @Sib::VIDEO_BASE(R1), R4
    jne  InPool

    ; It is not in the pool. The current segment and the locked ones have to stay there: if there is room beside them,
    ; the interpreter reads the segment itself, and otherwise there is a fault.
    mov  @CurrentSib, R2
    mov  R3, @Work
    clr  R4
    mov  @Sib::VIDEO_BASE(R2), R3
    jeq  Pool
    mov  @Sib::LENGTH(R2), R4

    Pool:
    mov  @FirstSib, R2
    jeq  Counted

    NextSegment:
    mov  @Sib::RESIDENCY(R2), R3
    jeq  NotLocked
    a    @Sib::LENGTH(R2), R4

    NotLocked:
    mov  @Sib::NEXT(R2), R2
    jne  NextSegment

    Counted:
    mov  @Work, R3
    a    @Sib::LENGTH(R1), R4
    mov  @PoolTop, R2
    s    @PoolBottom, R2
    srl  R2, 1
    c    R4, R2
    jgt  Fault
    mov  R11, R2
    bl   @PlaceSegment
    mov  R2, R11

    InPool:
    ; The kind of memory: VDP RAM.
    li   R2, 2
    jmp  Kind

    FromGrom:
    ; Twice the kind, from the unit's number. Its block's entry in the volume's table of blocks is the
    ; segment's address.
    ai   R4, -(FIRST_GROM_UNIT - 1)
    sla  R4, 1
    mov  R4, R2
    mov  @Sib::BLOCK(R1), R4
    inct R4
    sla  R4, 1
    a    @VolumePlaces(R2), R4
    mov  @CodePorts(R2), R1
    mov  @CodePlaces(R2), @Work
    jlt  FromVideo
    movb R4, @ADDRESS_WRITE(R1)
    nop
    movb @R4Low, @ADDRESS_WRITE(R1)
    jmp  ReadAddress

    FromVideo:
    movb @R4Low, @ADDRESS_WRITE(R1)
    nop
    movb R4, @ADDRESS_WRITE(R1)
    nop

    ReadAddress:
    movb *R1, R4
    nop
    movb *R1, @R4Low

    Kind:
    ; For a copy, only the port.
    mov  @OnlyLook, R1
    jeq  Set
    mov  @CodePorts(R2), R1
    mov  @CodePlaces(R2), R0
    clr  @OnlyLook
    b    *R11

    Set:
    mov  @CodePorts(R2), R13
    mov  @CodePlaces(R2), R15

    ; The loop in the scratchpad reads p-code its way, so a segment in other memory needs another one.
    xor  R15, R0
    srl  R0, 1
    jnc  Done
    mov  @FetchLoops(R2), R1
    li   R2, NEXT_OPCODE
    li   R0, LOOP_WORDS

    NextWord:
    mov  *R1+, *R2+
    dec  R0
    jgt  NextWord

    Done:
    b    *R11
.endproc

;; Finds the current segment's constants and procedures, and its byte order, from its first words: a <Segment>.
;;
;; In: R4 = the segment's address
;; Out: R4, ProcedureDictionary = its procedure dictionary's address; ConstantPool = its constants' address;
;;   ConstantPoolOffset = their offset; NativeOrder = not 0 for its high bytes first
;; Uses: R0, R1, R2
.proc SetSegmentTables
    mov  R4, R1

    ; The word that tells the order is 1 in the right one.
    ai   R1, Segment::BYTE_SEX
    inc  @NativeOrder
    mov  R11, R0
    bl   @ReadSegmentWord::ReadHeaderWord
    clr  @NativeOrder
    ci   R2, 1
    jne  Known
    inc  @NativeOrder

    Known:
    bl   @ReadSegmentWord::ReadHeaderWord
    sla  R2, 1
    mov  R2, @ConstantPoolOffset
    a    R4, R2
    mov  R2, @ConstantPool
    mov  R4, R1
    jmp  SetProcedures
.endproc

UnusedWords:
    .dbyt $0000, $AE03

    ; The first page of the second ROM.

;; The end of <SetSegmentTables>: the procedure dictionary, whose place in words is the segment's first word.
.proc SetProcedures
    bl   @ReadSegmentWord::ReadHeaderWord
    sla  R2, 1
    a    R2, R4
    mov  R4, @ProcedureDictionary
    b    *R0
.endproc

;; <RPU> (150): returns from a procedure and takes its variables and parameters off the stack.
.proc ReturnFromProcedure
    .dbyt * + 2
    mov  R8, @PcodeStart
    dec  @PcodeStart
    li   R2, Go
    b    @TAKE_BIG

    Go:
    ; Into another segment: it has to be in memory first, as the p-code runs again after a fault.
    c    @Mscw::REC(R9), @CurrentRec
    jeq  SameSegment
    mov  @Mscw::REC(R9), R5
    bl   @FindSegment::Known
    mov  R4, R6
    bl   @SetSegmentTables
    bl   @EnterSegment

    SameSegment:
    mov  R9, R10
    mov  @Mscw::PROCEDURE(R10), @CurrentProcedure

    ; The return address, or the caller's end, if EXIT made its procedure's number negative.
    jlt  PastEnd
    mov  @Mscw::IPC(R10), R8
    jmp  Leave

    PastEnd:
    ; To the caller's end: the word before its size is the place of its end in the segment.
    mov  @CurrentProcedure, R1
    neg  @CurrentProcedure
    sla  R1, 1
    a    @ProcedureDictionary, R1
    bl   @ReadSegmentWord::ReadHeaderWord
    sla  R2, 1
    a    @SegmentBase, R2
    mov  R2, R1
    dect R1
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R2, R8

    Leave:
    mov  @Mscw::DYNAMIC_LINK(R10), R9
    a    @SegmentBase, R8
    ai   R10, $0A
    sla  R3, 1

    ; The parameters.
    a    R3, R10
    b    @GoOnReading::Next
.endproc

;; Finds what a parameter by value is copied from: the stack has the address of a <SourcePointer>, and the address to
;; copy to under that.
;;
;; Out: R0 = 0 for the memory expansion; R1 = the address, or the port that is ready to read it; R2 = where it goes
;; Uses: R4, R5, R6, R7
.proc FindSource
    ; In no segment: a variable.
    mov  *R10, R7
    mov  @SourcePointer::PLACE(R7), R1
    c    *R7, @Nil
    jne  InSegment
    inct R10
    mov  *R10+, R2
    clr  R0
    b    *R11

    InSegment:
    mov  *R7, R5
    mov  R1, R7
    mov  R11, R6

    ; Only for its address and port: the interpreter goes on reading this segment's p-code.
    inc  @OnlyLook
    bl   @FindSegment::Known
    a    R7, R4
    inct R10
    mov  *R10+, R2
    mov  R0, R0
    jgt  FromGrom
    jlt  FromVideo

    ; The memory expansion.
    mov  R4, R1
    b    *R6

    FromGrom:
    movb R4, @ADDRESS_WRITE(R1)
    nop
    movb @R4Low, @ADDRESS_WRITE(R1)
    b    *R6

    FromVideo:
    movb @R4Low, @ADDRESS_WRITE(R1)
    nop
    movb R4, @ADDRESS_WRITE(R1)
    b    *R6
.endproc

;; <CAP> (171): copies an array that is a parameter by value to the procedure's own memory.
.proc CopyArrayParameter
    .dbyt * + 2
    mov  R8, @PcodeStart
    dec  @PcodeStart
    li   R2, Size
    b    @TAKE_BIG

    Size:
    ; The words, or 0 for nothing.
    mov  R3, R3
    jne  Copy
    ai   R10, 4
    b    *R12

    Copy:
    bl   @FindSource
    mov  R0, R0
    jeq  FromMemory

    NextWord:
    movb *R1, *R2+
    nop
    movb *R1, *R2+
    dec  R3
    jgt  NextWord
    b    @GoOnReading::Next

    FromMemory:
    mov  *R1+, *R2+
    dec  R3
    jgt  FromMemory
    b    @GoOnReading::Next
.endproc

;; <CSP> (172): copies a string that is a parameter by value, if the procedure has room for it.
.proc CopyStringParameter
    .dbyt TAKE_BYTE

    ; The operand is the room in the string.
    mov  R8, @PcodeStart
    dect @PcodeStart
    bl   @FindSource
    mov  R0, R0
    jeq  FromMemory

    ; The length byte goes too.
    movb *R1, R0
    cb   R0, @R3Low
    jh   TooLong
    movb R0, *R2+
    jeq  Done
    srl  R0, 8

    NextByte:
    movb *R1, *R2+
    dec  R0
    jgt  NextByte

    Done:
    b    @GoOnReading::Next

    TooLong:
    bl   @ExecutionError
    .dbyt 13

    FromMemory:
    movb *R1, R0
    cb   R0, @R3Low
    jh   TooLong
    srl  R0, 9
    inc  R0

    NextWord:
    mov  *R1+, *R2+
    dec  R0
    jgt  NextWord
    b    @GoOnReading::Next
.endproc

;; <LDP> (201): pushes a field of a packed record. The stack has the word's address, the field's width in bits and its
;; lowest bit.
.proc LoadPacked
    .dbyt * + 2
    mov  *R10+, R1
    sla  R1, 1
    mov  *R10+, R2
    sla  R2, 1
    mov  *R10+, R3
    mov  *R3, R3

    ; The word, moved down as far as the field's lowest bit.
    x    @ShiftsRight(R1)

    ; And without the bits over it.
    mov  @LowBits(R2), R4
    inv  R4
    szc  R4, R3
    dect R10
    mov  R3, *R10
    b    *R12
.endproc

;; STP (202): stores in a field of a packed record.
.proc StorePacked
    .dbyt * + 2

    ; The value, the lowest bit and the width.
    mov  *R10+, R1
    mov  *R10+, R2
    sla  R2, 1
    mov  *R10+, R3
    sla  R3, 1
    mov  @LowBits(R3), R4
    inv  R4
    szc  R4, R1
    mov  R1, R0

    ; In R0, the bits that aren't the field's.
    x    @ShiftsLeft(R2)
    mov  R1, @Work
    mov  @LowBits(R3), R1
    inv  R1
    soc  R1, R0
    inv  R1
    szc  R1, R0
    x    @Rotations(R2)
    mov  *R10+, R1
    inv  R0
    szc  R0, *R1
    soc  @Work, *R1
    b    *R12
.endproc

;; <IXP> (216): gives a packed array's element as <LoadPacked> takes it.
.proc IndexPacked
    .dbyt TAKE_TWO_BYTES

    ; The operands are how many elements a word has, and their width.
    clr  R0
    mov  *R10+, R1
    div  R4, R0
    sla  R0, 1
    a    R0, *R10
    dect R10
    mov  R3, *R10
    mov  R1, R0

    ; The lowest bit is the remainder times the width.
    mpy  R3, R0
    dect R10
    mov  R1, *R10
    b    *R12
.endproc

;; <LAND> (161): the bits that two words have both.
.proc LogicalAnd
    .dbyt * + 2
    inv  *R10
    szc  *R10+, *R10
    b    *R12
.endproc

;; <LOR> (160): the bits that one of two words has.
.proc LogicalOr
    .dbyt * + 2
    soc  *R10+, *R10
    b    *R12
.endproc

;; <LNOT> (229): a word's bits inverted.
.proc LogicalNot
    .dbyt * + 2
    inv  *R10
    b    *R12
.endproc

;; <BNOT> (159): true for false, and false for true.
.proc BooleanNot
    .dbyt * + 2
    mov  *R10, R1
    inv  R1
    andi R1, 1
    mov  R1, *R10
    b    *R12
.endproc

;; <INCI> (237): adds 1.
.proc IncrementInteger
    .dbyt * + 2
    inc  *R10
    b    *R12
.endproc

;; <DECI> (238): subtracts 1.
.proc DecrementInteger
    .dbyt * + 2
    dec  *R10
    b    *R12
.endproc

;; <ABI> (224): the absolute value of an integer.
.proc AbsoluteInteger
    .dbyt * + 2
    abs  *R10
    b    *R12
.endproc

;; ADI (162): adds two integers.
.proc AddIntegers
    .dbyt * + 2
    a    *R10+, *R10
    b    *R12
.endproc

;; <NGI> (225): an integer's opposite.
.proc NegateInteger
    .dbyt * + 2
    neg  *R10
    b    *R12
.endproc

;; SBI (163): subtracts an integer from the one under it.
.proc SubtractIntegers
    .dbyt * + 2
    s    *R10+, *R10
    b    *R12
.endproc

;; <MODI> (143): the remainder of the absolute values of two integers.
.proc ModuloIntegers
    .dbyt * + 2
    mov  *R10+, R3
    jeq  DivideIntegers::ByZero
    abs  R3
    mov  *R10, R2
    abs  R2
    clr  R1
    div  R3, R1
    mov  R2, *R10
    b    *R12
.endproc

;; <DVI> (141): divides an integer by the one above it.
.proc DivideIntegers
    .dbyt * + 2
    clr  R0
    clr  R4
    mov  *R10+, R3
    jeq  ByZero
    jgt  Positive

    ; The quotient is negative if one of the two is.
    seto R4
    abs  R3

    Positive:
    mov  *R10, R2
    jeq  Done
    jgt  Divide
    seto R0
    abs  R2

    Divide:
    clr  R1
    div  R3, R1
    xor  R0, R4
    jeq  Store
    neg  R1

    Store:
    mov  R1, *R10

    Done:
    b    *R12

    ByZero:
    bl   @ExecutionError
    .dbyt 6
.endproc

;; <MPI> (140): multiplies two integers.
.proc MultiplyIntegers
    .dbyt * + 2
    mov  *R10+, R1
    mpy  *R10, R1
    mov  R2, *R10
    b    *R12
.endproc

;; <CHK> (203): an execution error if the integer under two limits isn't in their range.
.proc CheckRange
    .dbyt * + 2
    mov  *R10+, R1
    mov  *R10+, R2
    c    *R10, R1
    jgt  OutOfRange
    c    *R10, R2
    jlt  OutOfRange
    b    *R12

    OutOfRange:
    bl   @ExecutionError
    .dbyt 1
.endproc

;; Compares two rows of characters, and pushes whether the comparison holds.
;;
;; In: R0 = the address of the one that was on top of the stack; R1 = the instruction from <Conditions> for the
;;   comparison; R2 = the address of the other one; R4 = the first one's length; R5 = 2 if the first one is in the
;;   segment, plus 4 if the second is, for memory other than the expansion; R6 = the second one's length
.proc CompareText
    ; To the end of the shorter one.
    c    R6, R4
    jgt  FirstShorter
    mov  R6, R3
    jmp  Compare

    FirstShorter:
    mov  R4, R3

    Compare:
    jeq  CompareMemory::Result
    mov  @CompareRoutines(R5), R5
    b    *R5
.endproc

;; Where <CompareText> goes on for each pair of places.
CompareRoutines:
    .dbyt CompareMemory
    .dbyt CompareMemory::FirstInSegment
    .dbyt CompareMemory::SecondInSegment
    .dbyt CompareMemory::BothInSegment

;; The loops of <CompareText>: both texts in the memory expansion.
;; Entry: Result = pushes the result for the lengths in R4 and R6; Flags = pushes the result for the flags;
;; False = pushes false
.proc CompareMemory
    cb   *R2+, *R0+
    jne  Flags
    dec  R3
    jgt  CompareMemory
    jmp  Result

    FirstInSegment:
    cb   *R2+, *R13
    jne  Flags
    dec  R3
    jgt  FirstInSegment
    jmp  Result

    SecondInSegment:
    cb   *R13, *R0+
    jne  Flags
    dec  R3
    jgt  SecondInSegment
    jmp  Result

    BothInSegment:
    ; Both are read through the same port.
    mov  R8, R5
    mov  R2, R8
    bl   @GoOnReading::SetAddress
    inc  R2
    movb *R13, R7
    mov  R0, R8
    bl   @GoOnReading::SetAddress
    inc  R0
    mov  R5, R8
    cb   R7, *R13
    jne  Flags
    dec  R3
    jgt  BothInSegment

    Result:
    c    R6, R4

    Flags:
    ; A jump from <Conditions>, which counts from here: past the two instructions that push true.
    x    *R1
    mov  @True, *R10
    b    @GoOnReading::Next

    False:
    clr  *R10
    b    @GoOnReading::Next
.endproc

;; The jump to <CompareMemory::False> for each comparison, which <CompareMemory::Flags> runs. Characters compare as
;; signed bytes, so those from 128 on come before the others.
Conditions:
    jne  * + 10                         ; =
    jeq  * + 10                         ; <>
    jgt  * + 10                         ; <=
    jlt  * + 10                         ; >=
    jh   * + 10                         ; <= without a sign
    jl   * + 10                         ; >= without a sign
    jne  * + 10                         ; bytes, strings and reals: =
    jgt  * + 10                         ; <=
    jlt  * + 10                         ; >=

;; <EQUI>, <NEQI>, <LEQI>, <GEQI>, <LEUSW> and <GEUSW> (176 to 181): compares two words, as integers or without a sign.
.proc CompareWords
    .dbyt * + 2

    ; The opcode is in R1, twice.
    ai   R1, Conditions - 2 * $B0
    c    @2(R10), *R10+
    b    @CompareMemory::Flags
.endproc

;; <EQBYT>, <LEBYT> and <GEBYT> (185 to 187): compares two arrays of bytes. The operands say for each whether it is a
;; constant of the segment, and how many bytes.
.proc CompareBytes
    .dbyt TAKE_TWO_BYTES_BIG

    ; The operands: whether the text on top of the stack is in the segment, whether the other one is, and the length.
    ai   R1, Conditions + 12 - 2 * $B9
    mov  R3, R6
    clr  R3
    mov  *R10+, R0
    mov  *R10, R2
    mov  R5, R5
    jeq  Second
    a    @SegmentBase, R0
    mov  R15, R15
    jeq  Second
    inct R3
    mov  R8, R7
    mov  R0, R8
    bl   @GoOnReading::SetAddress
    mov  R7, R8

    Second:
    mov  R4, R4
    jeq  Compare
    a    @SegmentBase, R2
    mov  R15, R15
    jeq  Compare
    ai   R3, 4
    mov  R8, R7
    mov  R2, R8
    bl   @GoOnReading::SetAddress
    mov  R7, R8

    Compare:
    mov  R3, R5
    mov  R6, R4
    b    @CompareText
.endproc

;; <EQSTR>, <LESTR> and <GESTR> (232 to 234): compares two strings. The operands say for each whether it is a constant
;; of the segment.
.proc CompareStrings
    .dbyt TAKE_TWO_BYTES
    ai   R1, Conditions + 12 - 2 * $E8

    ; The text on top: its length.
    clr  R5
    mov  *R10+, R0
    mov  *R10, R2
    mov  R4, R4
    jeq  FirstInMemory
    a    @SegmentBase, R0
    mov  R15, R15
    jeq  FirstInMemory
    inct R5
    mov  R8, R7
    mov  R0, R8
    bl   @GoOnReading::SetAddress
    clr  R4
    movb *R13, @R4Low
    inc  R0
    mov  R7, R8
    jmp  Second

    FirstInMemory:
    clr  R4
    movb *R0+, @R4Low

    Second:
    mov  R3, R3
    jeq  SecondInMemory
    a    @SegmentBase, R2
    mov  R15, R15
    jeq  SecondInMemory

    ; The other one, and its length.
    ai   R5, 4
    mov  R8, R7
    mov  R2, R8
    bl   @GoOnReading::SetAddress
    clr  R6
    movb *R13, @R6Low
    inc  R2
    mov  R7, R8
    b    @CompareText

    SecondInMemory:
    clr  R6
    movb *R2+, @R6Low
    b    @CompareText
.endproc

;; <ASTR> (235): copies a string to a variable, if it has room for it.
.proc AssignString
    .dbyt TAKE_TWO_BYTES

    ; The operands: whether the string is in the segment, and the room of the variable.
    mov  *R10+, R1
    mov  *R10+, R2
    clr  R5
    mov  R4, R4
    jeq  InMemory
    a    @SegmentBase, R1
    mov  R15, R15
    jeq  InMemory
    mov  R8, R4
    mov  R1, R8
    bl   @GoOnReading::SetAddress
    mov  R4, R8
    movb *R13, @R5Low
    c    R5, R3
    jgt  TooLong
    movb @R5Low, *R2+

    NextByte:
    movb *R13, *R2+
    dec  R5
    jgt  NextByte
    b    @GoOnReading::Next

    InMemory:
    movb *R1, @R5Low
    c    R5, R3
    jgt  TooLong
    inc  R5

    NextWord:
    mov  *R1+, *R2+
    dect R5
    jgt  NextWord
    b    *R12

    TooLong:
    bl   @ExecutionError
    .dbyt 13
.endproc

;; <CSTR> (236): an execution error if an index is not in the string.
.proc CheckStringIndex
    .dbyt * + 2

    ; The index is above the string's address.
    mov  *R10, R2
    mov  @2(R10), R1
    clr  R3
    movb *R1, @R3Low
    ci   R2, 1
    jlt  OutOfRange
    c    R2, R3
    jgt  OutOfRange
    b    *R12

    OutOfRange:
    bl   @ExecutionError
    .dbyt 1
.endproc

;; <ADJ> (199): makes a set as long as its operand says, and drops its length.
.proc AdjustSet
    .dbyt TAKE_BYTE
    mov  *R10, R1
    c    R1, R3
    jlt  Longer
    jgt  Shorter
    inct R10
    b    *R12

    Longer:
    ; Moves the set down and puts zeros over it.
    s    R1, R3
    mov  R3, R0
    sla  R3, 1
    mov  R8, @PcodeStart
    dect @PcodeStart
    mov  @CurrentRec, @FaultRec
    mov  R3, @StackNeeded
    bl   @NeedStack
    inct R10
    mov  R10, R2
    s    R3, R10
    mov  R10, R3
    mov  R1, R1
    jeq  NextZero

    NextWord:
    mov  *R2+, *R3+
    dec  R1
    jgt  NextWord

    NextZero:
    clr  *R3+
    dec  R0
    jgt  NextZero
    b    *R12

    Shorter:
    ; Moves the words that stay up over the others.
    inct R10
    mov  R3, R2
    sla  R3, 1
    a    R10, R3
    dect R3
    sla  R1, 1
    a    R10, R1
    dect R1

    Up:
    mov  *R3, *R1
    dect R3
    dect R1
    dec  R2
    jgt  Up
    mov  R1, R10
    inct R10
    b    *R12
.endproc

;; <SRS> (188): makes the set of the integers in a range.
.proc BuildSubrange
    .dbyt * + 2

    ; The first element is under the last one. For no elements, a set of no words.
    mov  *R10, R1
    mov  @2(R10), R3
    jlt  Empty
    c    R3, R1
    jgt  Empty

    ; The word of the first element, and in it the bits from the element on.
    clr  R2
    div  @Sixteen, R2
    mov  R2, @WorkToo
    sla  R3, 1
    li   R4, $FFFF
    xor  @LowBits(R3), R4
    mov  R4, @FirstBits
    mov  @False, @InOneWord

    ; Whether the last element is in the same word.
    inc  R2
    sla  R2, 4
    c    R1, R2
    jgt  LastWord
    jeq  LastWord
    mov  @True, @InOneWord

    ; It is.
    ai   R2, -16

    LastWord:
    ; The last element's word, counted from the one after the first one's, and its bits up to the element.
    s    R2, R1
    clr  R0
    div  @Sixteen, R0
    mov  R0, @FullWords
    inc  R1
    sla  R1, 1
    clr  R3
    xor  @LowBits(R1), R3
    mov  R3, @LastBits

    ; The set's length: all words from element 0 on.
    mov  @FullWords, R2
    a    @WorkToo, R2
    c    @InOneWord, @True
    jeq  OneWord
    inc  R2

    OneWord:
    inc  R2
    mov  R2, R5
    sla  R2, 1
    mov  R2, @StackNeeded
    mov  R8, @PcodeStart
    dec  @PcodeStart
    mov  @CurrentRec, @FaultRec
    bl   @NeedStack
    ai   R10, 4
    c    @InOneWord, @False
    jeq  Words

    ; The bits that both have.
    mov  @FirstBits, R2
    xor  @LastBits, R2
    inv  R2
    dect R10
    mov  R2, *R10
    jmp  WordsBefore

    Words:
    dect R10
    mov  @LastBits, *R10
    mov  @FullWords, R1
    jeq  FirstWord
    li   R3, $FFFF

    NextFull:
    dect R10
    mov  R3, *R10
    dec  R1
    jgt  NextFull

    FirstWord:
    dect R10
    mov  @FirstBits, *R10

    WordsBefore:
    clr  R2
    mov  @WorkToo, R1
    jeq  Length

    NextEmpty:
    dect R10
    mov  R2, *R10
    dec  R1
    jgt  NextEmpty

    Length:
    dect R10
    mov  R5, *R10
    b    *R12

    Empty:
    inct R10
    clr  *R10
    b    *R12
.endproc

;; <INN> (218): whether an integer is in a set.
.proc InSet
    .dbyt * + 2

    ; The element is under the set. A negative one, or one past the set's words, is not in it.
    mov  *R10+, R0
    mov  R10, R1
    a    R0, R1
    a    R0, R1
    mov  *R1, R3
    jlt  NotIn
    clr  R2
    div  @Sixteen, R2
    c    R0, R2
    jle  NotIn
    sla  R2, 1
    a    R10, R2
    mov  *R2, @Work
    mov  *R1, R3
    clr  R2
    div  @Sixteen, R2
    sla  R3, 1
    mov  @Bits(R3), R4
    inv  R4
    mov  @Work, R2
    szc  R4, R2
    jeq  NotIn
    mov  R1, R10
    inct R10
    dect R10
    mov  @True, *R10
    b    *R12

    NotIn:
    mov  R1, R10
    inct R10
    dect R10
    mov  @False, *R10
    b    *R12
.endproc

;; Takes the length off the set on the stack, for a p-code with two sets. The set under it gets words of 0, if it is
;; shorter.
;;
;; Out: R1 = the length; R2 = the address of the first word of the set under it; R10 = the first word of the set on top;
;;   zero = set for a length of 0
;; Uses: R3
.proc MatchSets
    mov  *R10+, R1
    mov  R10, R2
    a    R1, R2
    a    R1, R2
    c    *R2+, R1
    jeq  Enough
    jgt  Enough

    ; Moves both sets down by the words that are missing.
    dect R10
    mov  *R10, R1
    dect R2
    mov  *R2, @Work
    mov  R1, *R2
    mov  R1, R2
    s    @Work, R2
    mov  R2, @WorkToo
    a    @Work, R1
    inct R1
    mov  R10, @Work
    sla  R2, 1
    s    R2, R10
    mov  R10, R2
    mov  @Work, R3

    NextWord:
    mov  *R3+, *R2+
    dec  R1
    jgt  NextWord
    mov  @WorkToo, R1

    NextZero:
    clr  *R2+
    dec  R1
    jgt  NextZero
    b    @MatchSets

    Enough:
    mov  R1, R1
    b    *R11
.endproc

;; <UNI> (219): the elements that one of two sets has.
.proc Union
    .dbyt * + 2
    bl   @MatchSets
    jeq  Done

    NextWord:
    soc  *R10+, *R2+
    dec  R1
    jgt  NextWord

    Done:
    b    *R12
.endproc

;; INT (220): the elements that two sets have both.
.proc Intersection
    .dbyt * + 2
    bl   @MatchSets
    mov  R1, @Work
    jeq  Rest

    NextWord:
    inv  *R10
    szc  *R10+, *R2+
    dec  R1
    jgt  NextWord

    Rest:
    ; The words of the other set that have no partner.
    mov  *R10, R1
    s    @Work, R1
    jeq  Done

    NextZero:
    clr  *R2+
    dec  R1
    jgt  NextZero

    Done:
    b    *R12
.endproc

;; <DIF> (221): the elements of a set that the one above it doesn't have.
.proc Difference
    .dbyt * + 2
    bl   @MatchSets
    jeq  Done

    NextWord:
    szc  *R10+, *R2+
    dec  R1
    jgt  NextWord

    Done:
    b    *R12
.endproc

;; Where <CompareSets> goes on, for =, <= and >=.
SetComparisons:
    .dbyt CompareSets::Equal
    .dbyt CompareSets::Within
    .dbyt CompareSets::Contains

;; <EQPWR>, <LEPWR> and <GEPWR> (182 to 184): whether two sets are the same, or one is in the other.
.proc CompareSets
    .dbyt * + 2
    mov  R1, R5
    bl   @MatchSets
    dect R2
    mov  *R2+, R4

    ; The place after the set under it, to take both off.
    sla  R4, 1
    a    R2, R4
    mov  R4, @SetsEnd

    ; By the opcode, twice.
    ai   R5, -2 * $B6
    mov  @SetComparisons(R5), R4
    dect R2
    mov  *R2+, R3
    b    *R4

    Equal:
    ; The same: words that only one set has must be 0.
    mov  R1, R1
    jeq  RestZero

    NextSame:
    c    *R10+, *R2+
    jne  Fails
    dec  R3
    dec  R1
    jgt  NextSame

    RestZero:
    mov  R3, R3
    jeq  Holds

    NextZero:
    mov  *R2+, R1
    jne  Fails
    dec  R3
    jgt  NextZero
    jmp  Holds

    Fails:
    mov  @SetsEnd, R10
    dect R10
    mov  @False, *R10
    b    *R12

    Holds:
    mov  @SetsEnd, R10
    dect R10
    mov  @True, *R10
    b    *R12

    Within:
    ; The set under is in the one on top: no bits are left without the other's.
    mov  R1, R1
    jeq  ToRest

    NextWithin:
    szc  *R10+, *R2+
    jne  Fails
    dec  R3
    dec  R1
    jgt  NextWithin

    ToRest:
    b    @RestZero

    Contains:
    ; The set on top is in the one under it.
    mov  R1, R1
    jeq  Holds

    NextContained:
    szc  *R2+, *R10+
    jne  Fails
    dec  R1
    jgt  NextContained
    jmp  Holds
.endproc

;; ATTACH, the KERNEL's procedure 29: does nothing. The card has no events for a semaphore.
.proc Attach
    ai   R10, 4
    b    *R12
.endproc

;; <SIGNAL> (222): signals a semaphore: counts it up, or makes the first task that waits for it ready.
;; Entry: Go = the machine code's entry
.proc Signal
    .dbyt * + 2

    Go:
    mov  *R10+, R1
    c    @Semaphore::TASK(R1), @Nil
    jne  Waiting
    inc  @Semaphore::COUNT(R1)
    jmp  Done

    Waiting:
    ; The task that waits first goes to the tasks that are ready.
    mov  @Semaphore::TASK(R1), R4
    bl   @TakeTask
    mov  R4, @Semaphore::TASK(R1)
    mov  @Nil, @Tib::SEMAPHORE(R5)
    mov  @ReadyQueue, R4
    bl   @QueueTask
    mov  R4, @ReadyQueue

    ; It runs at once if its priority is as high as the running task's.
    mov  @CurrentTask, R1
    cb   @Tib::PRIORITY(R5), @Tib::PRIORITY(R1)
    jl   Done
    mov  @CurrentSib, R1
    a    @ActivityStep, @Sib::ACTIVITY(R1)
    jno  Switch
    bl   @HalveActivity

    Switch:
    bl   @SaveTask
    mov  @ReadyQueue, R4
    bl   @QueueTask
    bl   @TakeTask
    mov  R4, @ReadyQueue
    mov  R5, @CurrentTask
    bl   @GoOn

    Done:
    b    @GoOnReading::Next
.endproc

;; WAIT (223): waits for a semaphore: counts it down, or lets another task run until a signal.
.proc Wait
    .dbyt * + 2
    mov  *R10+, R1
    mov  @Semaphore::COUNT(R1), R2
    jeq  MustWait
    dec  @Semaphore::COUNT(R1)
    b    *R12

    MustWait:
    ; The task goes to those that wait, and the first one that is ready runs.
    bl   @SaveTask
    mov  @Semaphore::TASK(R1), R4
    bl   @QueueTask
    mov  R4, @Semaphore::TASK(R1)
    mov  R1, @Tib::SEMAPHORE(R5)
    mov  @ReadyQueue, R4
    bl   @TakeTask
    mov  R4, @ReadyQueue
    mov  R5, @CurrentTask
    bl   @GoOn
    b    @GoOnReading::Next
.endproc

;; Puts a task in a queue, after those of the same or a higher priority and before the others.
;;
;; In: R4 = the first task of the queue; R5 = the task, a <Tib>
;; Out: R4 = the first task
;; Uses: R6, R7
.proc QueueTask
    mov  R4, R6
    mov  @Nil, R7

    NextTask:
    c    R6, @Nil
    jeq  Place
    cb   @Tib::PRIORITY(R6), @Tib::PRIORITY(R5)
    jl   Place
    mov  R6, R7
    mov  @Tib::NEXT(R6), R6
    jmp  NextTask

    Place:
    mov  R6, @Tib::NEXT(R5)
    c    R7, @Nil
    jeq  First
    mov  R5, @Tib::NEXT(R7)
    b    *R11

    First:
    mov  R5, R4
    b    *R11
.endproc

;; Takes the first task from a queue.
;;
;; In: R4 = the queue's first task
;; Out: R4 = the queue's next task; R5 = the task
.proc TakeTask
    mov  R4, R5
    mov  @Tib::NEXT(R5), R4
    mov  @Nil, @Tib::NEXT(R5)
    b    *R11
.endproc

;; Saves the p-machine's registers in the running task's <Tib>.
;;
;; Out: R5 = the task
.proc SaveTask
    mov  @CurrentTask, R5
    mov  R9, @Tib::MARK(R5)
    mov  R8, @Tib::IPC(R5)
    s    @SegmentBase, @Tib::IPC(R5)
    mov  @CurrentRec, @Tib::REC(R5)
    mov  R10, @Tib::STACK(R5)
    movb @CurrentProcedure+1, @Tib::PROCEDURE(R5)
    b    *R11
.endproc

;; Goes on with the task in <CurrentTask>, from the registers in its <Tib>.
;;
.proc GoOn
    mov  R11, @EnterReturn
    mov  @CurrentTask, R5
    mov  @Tib::MARK(R5), R9
    mov  @Tib::IPC(R5), R8
    mov  @Tib::STACK(R5), R10
    clr  @CurrentProcedure
    movb @Tib::PROCEDURE(R5), @CurrentProcedure+1
    mov  @Tib::REC(R5), R5
    mov  R5, @CurrentRec
    mov  @Erec::VECTOR(R5), @CurrentVector
    mov  @Erec::SIB(R5), @CurrentSib
    mov  @Erec::DATA(R5), R14
    clr  @SegmentBase
    mov  R8, @PcodeStart
    bl   @FindSegment::Known
    mov  R4, @SegmentBase
    a    R4, R8
    mov  @EnterReturn, R11
    b    @SetSegmentTables
.endproc

;; IOCHECK, the KERNEL's procedure 23: an execution error if the last operation with a unit had one.
.proc CheckResult
    mov  @Syscom, R1
    jne  Error
    b    *R12

    Error:
    bl   @ExecutionError
    .dbyt 10
.endproc

;; The KERNEL's procedure 24: has a segment read into the memory, if it isn't there. The stack has its E_Rec.
.proc LoadSegment
    mov  *R10+, R5
    mov  R8, @PcodeStart
    inc  @OnlyLook
    bl   @FindSegment::Known
    b    @GoOnReading::Next
.endproc

;; The KERNEL's function 25: the words of the code pool that locked segments don't take.
.proc PoolRoom
    clr  R4
    mov  @FirstSib, R2
    jeq  Counted

    NextSegment:
    mov  @Sib::RESIDENCY(R2), R3
    jeq  NotLocked
    a    @Sib::LENGTH(R2), R4

    NotLocked:
    mov  @Sib::NEXT(R2), R2
    jne  NextSegment

    Counted:
    mov  @PoolTop, R2
    s    @PoolBottom, R2
    srl  R2, 1
    s    R4, R2
    mov  R2, *R10
    b    *R12
.endproc

;; MOVELEFT, the KERNEL's procedure 15: copies bytes from the first to the last. The stack has their number, and for
;; each of the two places an index and an address, the one to copy to first.
.proc MoveLeft
    mov  *R10+, R3
    jlt  Nothing
    jeq  Nothing
    mov  *R10+, R1
    a    *R10+, R1
    mov  *R10+, R2
    a    *R10+, R2
    mov  R1, R4
    soc  R2, R4
    soc  R3, R4

    ; Words, if all is even.
    srl  R4, 1
    joc  NextByte

    NextWord:
    mov  *R2+, *R1+
    dect R3
    jgt  NextWord
    b    *R12

    NextByte:
    movb *R2+, *R1+
    dec  R3
    jgt  NextByte
    b    *R12

    Nothing:
    ai   R10, 8
    b    *R12
.endproc

;; MOVERIGHT, the KERNEL's procedure 16: copies bytes from the last to the first, with the stack as for <MoveLeft>.
.proc MoveRight
    mov  *R10+, R3
    jlt  MoveLeft::Nothing
    jeq  MoveLeft::Nothing
    mov  *R10+, R1
    a    *R10+, R1
    mov  *R10+, R2
    a    *R10+, R2
    mov  R3, R4
    dec  R4
    a    R4, R1
    a    R4, R2

    NextByte:
    movb *R2, *R1
    dec  R2
    dec  R1
    dec  R3
    jgt  NextByte
    b    *R12
.endproc

;; FILLCHAR, the KERNEL's procedure 21: fills memory with a character. The stack has the character, the number of bytes,
;; an index and an address.
.proc FillBytes
    mov  *R10+, R3
    swpb R3
    mov  *R10+, R4
    jlt  Nothing
    jeq  Nothing
    mov  *R10+, R1
    a    *R10+, R1

    ; Words, if the address and the number are even.
    mov  R1, R0
    soc  R4, R0
    srl  R0, 1
    joc  NextByte
    movb R3, @R3Low

    NextWord:
    mov  R3, *R1+
    dect R4
    jgt  NextWord
    b    *R12

    NextByte:
    movb R3, *R1+
    dec  R4
    jgt  NextByte
    b    *R12

    Nothing:
    ai   R10, 4
    b    *R12
.endproc

;; TIME, the KERNEL's procedure 20: stores the clock's two words, the low one first, which count the interrupts since
;; the start.
.proc ReadTime
    mov  *R10+, R1
    mov  @ClockLow, *R1
    mov  *R10+, R1
    mov  @ClockHigh, *R1
    b    *R12
.endproc

;; SCAN, the KERNEL's function 22: how far it is to a character, or to another one than that. The stack has a word that
;; isn't used, an index and an address, the character, 1 for another one, and the limit, negative to go to lower
;; addresses.
.proc Scan
    clr  R0
    inct R10
    mov  *R10+, R1
    a    *R10+, R1
    mov  *R10+, R2
    swpb R2
    mov  *R10+, R3
    mov  *R10+, R4
    jeq  Found
    jlt  Down

    NextUp:
    cb   *R1+, R2
    jeq  SameUp
    mov  R3, R3
    jne  Found

    GoUp:
    inc  R0
    dec  R4
    jgt  NextUp
    jmp  Found

    SameUp:
    mov  R3, R3
    jeq  Found
    jmp  GoUp

    Down:
    clr  R0

    NextDown:
    cb   *R1, R2
    jeq  SameDown
    mov  R3, R3
    jne  Found

    GoDown:
    dec  R0
    dec  R1
    inc  R4
    jlt  NextDown
    jmp  Found

    SameDown:
    mov  R3, R3
    jne  GoDown

    Found:
    mov  R0, *R10
    b    *R12
.endproc

;; IORESULT, the KERNEL's function 30: the result of the last operation with a unit.
.proc ReadResult
    mov  @Syscom, *R10
    b    *R12
.endproc

;; The KERNEL's HALT, 35: the execution error of a program's HALT.
.proc HaltProgram
    bl   @ExecutionError
    .dbyt 14                            ; HALT
.endproc

;; The execution error for an instruction that there isn't. Nothing comes here.
.proc NotImplemented
    bl   @ExecutionError
    .dbyt 11
.endproc

;; IDSEARCH, the KERNEL's procedure 37, for the compiler: takes the name at an index in the text, and looks for it in
;; the reserved words. The stack has the text's address and that of a record: the index, which becomes that of the
;; name's last character, the symbol, the operator, and the first eight characters of the name in capitals.
.proc FindSymbol
    mov  *R10+, R1
    mov  R1, @TextAddress
    mov  *R10+, R2
    a    *R2, R1

    ; The name starts with blanks.
    mov  R2, @SymbolRecord
    mov  R2, R4
    inct R2
    ai   R4, 6
    li   R3, 4
    mov  R4, R5

    NextBlank:
    mov  @Blanks, *R4+
    dec  R3
    jgt  NextBlank
    mov  R5, R4
    li   R3, 8

    NextCharacter:
    movb *R1+, R6
    cb   R6, @Underscore
    jeq  NextCharacter
    cb   R6, @DigitNine
    jle  NotLetter

    ; Bit 5 makes small letters capitals.
    andi R6, $DF00
    cb   R6, @CapitalA
    jl   End
    cb   R6, @CapitalZ
    jh   End

    Take:
    ; Eight characters count.
    dec  R3
    jlt  NextCharacter
    movb R6, *R4+
    jmp  NextCharacter

    NotLetter:
    cb   R6, @DigitZero
    jhe  Take
    cb   R6, @Dollar
    jeq  Take

    End:
    ; The words that start with the letter: where they are and how many.
    dect R1
    s    @TextAddress, R1
    mov  R1, @NameEnd
    mov  R5, R4
    clr  R1
    movb *R4, R1
    swpb R1
    ai   R1, -'A'
    sla  R1, 2
    mov  @WordTable(R1), R3
    mov  @WordTable + 2(R1), R1
    b    @NextWord

    NextWord:
    li   R0, 4
    mov  R3, @Work

    Compare:
    c    *R4+, *R3+
    jne  NotThis
    dec  R0
    jgt  Compare

    ; The word's symbol and operator, and no name.
    mov  @SymbolRecord, R1
    mov  @NameEnd, *R1
    clr  *R2
    movb *R3+, @1(R2)
    inct R2
    clr  *R2
    movb *R3+, @1(R2)
    inct R2
    li   R4, 4

    Clear:
    mov  @Blanks, *R2+
    dec  R4
    jgt  Clear
    b    *R12

    NotThis:
    dec  R1
    jeq  NotReserved
    mov  @Work, R3
    a    @WordEntrySize, R3
    mov  R5, R4
    jmp  NextWord

    NotReserved:
    mov  @SymbolRecord, R2
    mov  @NameEnd, *R2
    inct R2
    clr  *R2+
    li   R1, IDENTIFIER
    mov  R1, *R2
    b    *R12
.endproc

;; TREESEARCH, the KERNEL's function 38, for the compiler: looks for a name of eight characters in a tree. The stack has
;; the name's address, that of a pointer to set to the last node, and the tree's root. A node has the name, and then the
;; nodes after and before it.
;;
;; It gives 0 for the name's node, 1 if the name is to come after the node and -1 if before it.
.proc FindInTree
    mov  *R10+, R1
    mov  @2(R10), R2

    NextNode:
    c    *R1, *R2
    jne  NotThis
    c    @2(R1), @2(R2)
    jne  NotThis
    c    @4(R1), @4(R2)
    jne  NotThis
    c    @6(R1), @6(R2)
    jne  NotThis

    ; Here it is.
    clr  R1
    jmp  Done

    NotThis:
    jh   After
    mov  @Node::BEFORE(R2), R4
    jne  Go
    li   R1, $FFFF
    jmp  Done

    After:
    mov  @Node::AFTER(R2), R4
    jne  Go
    li   R1, 1

    Done:
    mov  *R10+, R4
    mov  R2, *R4
    mov  R1, *R10
    b    *R12

    Go:
    mov  R4, R2
    jmp  NextNode
.endproc

;; Halves the activity of all segments in the pool.
;;
;; Keeps: R0, R1
.proc HalveActivity
    mov  R1, @SavedRegisters + 2
    mov  R0, @SavedRegisters
    mov  @FirstSib, R1
    jeq  Done

    NextSegment:
    mov  @Sib::ACTIVITY(R1), R0
    srl  R0, 1
    mov  R0, @Sib::ACTIVITY(R1)
    mov  @Sib::NEXT(R1), R1
    jne  NextSegment

    Done:
    mov  @SavedRegisters + 2, R1
    mov  @SavedRegisters, R0
    b    *R11
.endproc

;; The start of the real 10,000: the exponent 2 and the digit 1, for the base 100.
TenThousand:
    .dbyt $4201

;; Pushes the real 10,000.
.proc PushTenThousand
    dect R10
    clr  *R10
    dect R10
    clr  *R10
    dect R10
    clr  *R10
    dect R10
    mov  @TenThousand, *R10             ; $4201
    b    *R11
.endproc

;; Reads a segment into the code pool in VDP RAM. If no gap is large enough, it moves the segments together, or before
;; that takes those out that were used least.
;;
;; In: R1 = the segment's <Sib>
;; Out: R4 = the segment's address
;; Keeps: R0, R1, R2, R3, R5, R6, R7
.proc PlaceSegment
    mov  R11, @SavedReturn
    li   R11, SavedRegisters
    mov  R0, *R11+
    mov  R1, *R11+
    mov  R2, *R11+
    mov  R3, *R11+
    mov  R4, *R11+
    mov  R5, *R11+
    mov  R6, *R11+
    mov  R7, *R11+
    mov  @Sib::LENGTH(R1), R4

    Search:
    ; R0 is where the segment before ends, R1 the segment before, R2 the words of all gaps, and R3 the segment to take
    ; out.
    mov  @PoolBottom, R0
    clr  R1

    ; A dummy whose activity, <NoKey>, is more than any segment's.
    clr  R2
    li   R3, NoKey - Sib::ACTIVITY
    mov  @FirstSib, R6
    jeq  LastGap

    NextSegment:
    ; The current segment and the locked ones stay.
    c    @Sib::ACTIVITY(R6), @Sib::ACTIVITY(R3)
    jh   NotLeast
    c    R6, @CurrentSib
    jeq  NotLeast
    mov  @Sib::RESIDENCY(R6), R5
    jne  NotLeast
    mov  R6, R3

    NotLeast:
    mov  @Sib::VIDEO_BASE(R6), R5
    s    R0, R5
    srl  R5, 1
    c    R5, R4
    jgt  Place
    a    R5, R2
    mov  R6, R1
    mov  @Sib::VIDEO_BASE(R1), R0
    a    @Sib::LENGTH(R1), R0
    a    @Sib::LENGTH(R1), R0
    mov  @Sib::NEXT(R1), R6
    jne  NextSegment

    LastGap:
    mov  @PoolTop, R5
    s    R0, R5
    srl  R5, 1
    c    R5, R4
    jgt  Place

    ; The gaps together have the room: moves the segments. Otherwise, one goes out.
    a    R5, R2
    c    R2, R4
    jgt  Compact
    clr  @Sib::VIDEO_BASE(R3)
    mov  @Sib::NEXT(R3), R2
    mov  @Sib::PREVIOUS(R3), R1
    jeq  TakeFirst
    mov  R2, @Sib::NEXT(R1)
    jmp  Next

    TakeFirst:
    mov  R2, @FirstSib

    Next:
    mov  R2, R2
    jeq  Search
    mov  R1, @Sib::PREVIOUS(R2)
    jmp  Search

    Compact:
    mov  @FirstSib, R6
    mov  @PoolBottom, R0

    NextToMove:
    mov  @Sib::LENGTH(R6), R5
    sla  R5, 1
    mov  @Sib::VIDEO_BASE(R6), R2
    c    R2, R0
    jne  Move

    ; It is in its place.
    a    R5, R0
    jmp  Moved

    Move:
    mov  R0, @Sib::VIDEO_BASE(R6)

    NextBlock:
    ; By 35 bytes in the scratchpad.
    li   R4, VdpReadData
    movb @R2Low, @ADDRESS_WRITE(R4)
    li   R3, FloatAccumulator
    movb R2, @ADDRESS_WRITE(R4)
    li   R7, 35
    c    R5, R7
    jl   LastBlock
    s    R7, R5
    jmp  Read

    LastBlock:
    mov  R5, R7
    clr  R5

    Read:
    mov  R7, R1

    NextRead:
    movb *R4, *R3+
    dec  R7
    jgt  NextRead
    li   R4, VdpWriteAddress
    mov  R0, R7
    ori  R7, $4000
    movb @R7Low, *R4
    li   R3, FloatAccumulator
    movb R7, *R4
    mov  R1, R7
    a    R7, R2
    a    R7, R0
    dect R4

    NextWrite:
    movb *R3+, *R4
    dec  R7
    jgt  NextWrite
    mov  R5, R5
    jne  NextBlock

    Moved:
    mov  R6, R1
    mov  @Sib::NEXT(R1), R6
    jne  NextToMove

    Place:
    ; After the segment in R1, or as the first.
    mov  @SavedRegisters + 2, R2
    mov  R1, R1
    jeq  AsFirst
    mov  @Sib::LENGTH(R1), R0
    sla  R0, 1
    a    @Sib::VIDEO_BASE(R1), R0
    mov  @Sib::NEXT(R1), R3
    mov  R2, @Sib::NEXT(R1)
    jmp  Link

    AsFirst:
    mov  @PoolBottom, R0
    mov  @FirstSib, R3
    mov  R2, @FirstSib

    Link:
    mov  R0, @Sib::VIDEO_BASE(R2)
    clr  @Sib::ACTIVITY(R2)
    mov  R1, @Sib::PREVIOUS(R2)
    mov  R3, @Sib::NEXT(R2)
    jeq  ReadIt
    mov  R2, @Sib::PREVIOUS(R3)

    ReadIt:
    ; The parameters for the unit: its number, the address, an index of 0, the length, the block, and the control word
    ; for the pool as the buffer.
    mov  @Sib::VOLUME(R2), R4
    dect R10
    mov  *R4, *R10
    dect R10
    mov  R0, *R10
    jmp  ReadSegment
.endproc

;; The console never reads these words from the ROM: the last two are where the card's GROMs are read.
GromPorts:
    .dbyt 0, $F4F4, $F8F8

;; The rest of <PlaceSegment>: reads the segment, checks its name, and makes the interpreter's reals of its real
;; constants. Until the right disk is there, it asks for it.
.proc ReadSegment
    dect R10
    mov  @Zero, *R10
    mov  @Sib::LENGTH(R2), R4
    sla  R4, 1
    dect R10
    mov  R4, *R10
    dect R10
    mov  @Sib::BLOCK(R2), *R10
    li   R4, BUFFER_IN_POOL
    dect R10
    mov  R4, *R10
    bl   @UnitRead

    ; Reads the pool, whose segment has its high bytes first here.
    mov  R12, @SavedLoopToo
    mov  R13, @SavedPort
    mov  R15, @SavedPlace
    mov  @NativeOrder, @SavedOrder
    inc  @NativeOrder
    li   R15, $FFFF
    li   R13, VdpReadData
    mov  @SavedRegisters + 2, R5
    mov  @Syscom, R0
    jne  NotFound
    mov  R5, R3
    mov  @Sib::VIDEO_BASE(R3), R0
    mov  R0, R1
    ai   R1, Segment::NAME
    ai   R3, Sib::NAME
    li   R4, 4

    NextName:
    bl   @ReadSegmentWord::ReadHeaderWord
    c    R2, *R3+
    jne  NotFound
    dec  R4
    jgt  NextName
    mov  R0, R1
    jmp  Reals

    NotFound:
    ; The names of the segment and its volume, and the unit's number.
    mov  R5, R2
    ai   R2, Sib::NAME
    li   R3, SegmentName
    mov  *R2+, *R3+
    mov  *R2+, *R3+
    mov  *R2+, *R3+
    mov  *R2, *R3
    mov  @Sib::VOLUME(R5), R1
    mov  *R1+, R3
    clr  R2
    div  @Ten, R2
    swpb R2
    movb R2, R3
    ai   R3, '0' * 257
    mov  R3, @UnitDigits
    li   R4, VolumeName
    li   R3, 7
    movb *R1+, R2
    jeq  Blanks
    srl  R2, 8
    s    R2, R3

    NextLetter:
    movb *R1+, *R4+
    dec  R2
    jgt  NextLetter

    Blanks:
    li   R1, ' ' * 256
    mov  R3, R3
    jeq  Ask

    NextBlank:
    movb R1, *R4+
    dec  R3
    jgt  NextBlank

    Ask:
    ; The parameters for clearing the console, showing the message and waiting for a key.
    li   R1, MessageCalls
    mov  @MessageCallsSize, R3
    s    R3, R10
    mov  R10, R2

    NextParameter:
    mov  *R1+, *R2+
    dect R3
    jgt  NextParameter
    clr  R15
    bl   @UnitClear
    bl   @UnitWrite
    bl   @UnitRead

    ; And reads again.
    mov  @SavedLoopToo, R12
    mov  @SavedPort, R13
    mov  @SavedPlace, R15
    mov  @SavedOrder, @NativeOrder
    mov  @SavedRegisters + 2, R2
    mov  @Sib::VIDEO_BASE(R2), R0
    b    @PlaceSegment::ReadIt

    Reals:
    ; The segment's byte order, and the constants.
    mov  R1, R7
    ai   R1, Segment::BYTE_SEX
    bl   @ReadSegmentWord::ReadHeaderWord
    clr  @NativeOrder
    ci   R2, 1
    jne  Known
    inc  @NativeOrder

    Known:
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R2, R2
    jeq  Leave
    sla  R2, 1
    a    R7, R2
    mov  R2, R1
    bl   @ReadSegmentWord::ReadHeaderWord

    ; The constants' first word is the place of the reals, in words: their number, and for each an exponent and up to
    ; five words of four digits, or with a negative word as the end.
    mov  R2, R2
    jeq  Leave
    dect R1
    sla  R2, 1
    a    R2, R1
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R2, R6
    jeq  Leave

    ; R6 counts the reals.
    mov  R1, R7

    NextReal:
    mov  R7, R1
    mov  R1, @RealAddress
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R2, @RealExponent
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R1, R7
    dect R10
    mov  R2, *R10
    mov  @Bits + 4, @RealWords          ; $0004
    li   R12, Digits
    b    @FloatInteger::Go

    Digits:
    mov  R7, R1
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R1, R7

    ; A negative number has its first digits so.
    mov  R2, R2
    jlt  Scale
    mov  *R10, R3
    jgt  Add
    jeq  Add
    neg  R2

    Add:
    ; Times 10,000, plus the next digits.
    mov  R2, @RealDigits
    bl   @PushTenThousand
    li   R12, Multiplied
    b    @MultiplyReals::Go

    Multiplied:
    dect R10
    mov  @RealDigits, *R10
    li   R12, Floated
    b    @FloatInteger::Go

    Floated:
    li   R12, Added
    b    @AddReals::Go

    Added:
    dec  @RealWords
    jgt  Digits

    Scale:
    ; The exponent, over the eight bytes that the power of ten gets.
    ai   R10, -10
    mov  @RealExponent, *R10
    jlt  Down
    li   R12, PowerUp
    b    @PowerOfTen

    PowerUp:
    li   R12, Scaled
    b    @MultiplyReals::Go

    Scaled:
    jmp  Store

    Down:
    neg  *R10
    li   R12, PowerDown
    b    @PowerOfTen

    PowerDown:
    li   R12, Store
    b    @DivideReals::Go

    Store:
    ; The real goes where its exponent and digits were.
    li   R3, VdpWriteAddress
    mov  @RealAddress, R0
    ori  R0, $4000
    movb @R0Low, *R3
    li   R2, 8
    movb R0, *R3
    dect R3
    c    @Bits + 4, @RealWords          ; $0004
    jne  NextByte
    inct R7

    NextByte:
    movb *R10+, *R3
    dec  R2
    jgt  NextByte
    dec  R6
    jgt  NextReal

    Leave:
    mov  @SavedPort, R13
    mov  @SavedPlace, R15
    mov  @SavedLoopToo, R12
    mov  @SavedOrder, @NativeOrder
    li   R11, SavedRegisters
    mov  *R11+, R0
    mov  *R11+, R1
    mov  *R11+, R2
    mov  *R11+, R3
    mov  *R11+, R4
    mov  *R11+, R5
    mov  *R11+, R6
    mov  *R11+, R7
    mov  @SavedReturn, R11
    mov  @Sib::VIDEO_BASE(R1), R4
    b    *R11
.endproc

;; Takes a real off the stack into <FloatArgument>.
;;
;; Uses: R2
;; Entry: ToAccumulator = into <FloatAccumulator>
.proc PopArgument
    li   R2, FloatArgument
    jmp  Pop

    ToAccumulator:
    li   R2, FloatAccumulator

    Pop:
    mov  *R10+, *R2+
    mov  *R10+, *R2+
    mov  *R10+, *R2+
    mov  *R10+, *R2
    b    *R11
.endproc

;; Pushes the real in <FloatAccumulator>.
;;
;; Uses: R1, R2
.proc PushAccumulator
    li   R1, FloatAccumulator
    ai   R10, -8
    mov  R10, R2
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    mov  *R1, *R2
    b    *R11
.endproc

;; Runs a routine of the console's ROM with the two reals on the stack, and goes to the next p-code.
;;
;; In: R12 = where to go on; the word after the call = the routine
;; Entry: Check = goes on if the console found no error
.proc Calculate
    ; R11 isn't kept, as this doesn't come back.
    clr  @NameLength
    mov  *R11, @GplWs + 4
    bl   @PopArgument::ToAccumulator
    bl   @PopArgument
    lwpi GplWs
    bl   *R2
    lwpi PmeWs
    bl   @PushAccumulator

    Check:
    movb @NameLength, R0
    jne  Failed
    b    *R12

    Failed:
    ci   R0, 2
    jne  NotByZero
    bl   @ExecutionError
    .dbyt 6

    NotByZero:
    bl   @ExecutionError
    .dbyt 12
.endproc

;; No p-code (245 and 246): do nothing. The numbers are not used in this version.
.proc NoRealOperation
    .dbyt NEXT_OPCODE
.endproc

;; <LDRL> (243): pushes the real at an address.
.proc LoadReal
    .dbyt * + 2
    mov  *R10+, R1
    ai   R10, -8
    mov  R10, R2
    mov  *R1+, *R2+
    mov  *R1+, *R2+

    ; The words of the real.
    mov  *R1+, *R2+
    mov  *R1, *R2
    b    *R12
.endproc

;; <STRL> (244): stores a real at an address.
.proc StoreReal
    .dbyt * + 2
    mov  @8(R10), R1
    mov  *R10+, *R1+
    mov  *R10+, *R1+
    mov  *R10+, *R1+
    mov  *R10+, *R1
    inct R10
    b    *R12
.endproc

;; <ADR> (192): adds two reals.
;; Entry: Go = the entry for machine code, with the address to return to in R12
.proc AddReals
    .dbyt * + 2

    Go:
    bl   @Calculate
    .dbyt ConsoleAdd
.endproc

;; <SBR> (193): subtracts a real from the one under it.
.proc SubtractReals
    .dbyt * + 2
    bl   @Calculate
    .dbyt ConsoleSubtract
.endproc

;; <DVR> (195): divides a real by the one above it.
;; Entry: Go = the entry for machine code, with the address to return to in R12
.proc DivideReals
    .dbyt * + 2

    Go:
    bl   @Calculate
    .dbyt ConsoleDivide
.endproc

;; <MPR> (194): multiplies two reals.
;; Entry: Go = the entry for machine code, with the address to return to in R12
.proc MultiplyReals
    .dbyt * + 2

    Go:
    bl   @Calculate
    .dbyt ConsoleMultiply
.endproc

;; <ABR> (227): a real's absolute value.
.proc AbsoluteReal
    .dbyt * + 2
    abs  *R10
    b    *R12
.endproc

;; <NGR> (228): a real's opposite.
.proc NegateReal
    .dbyt * + 2
    neg  *R10
    b    *R12
.endproc

;; <EQREAL>, <LEREAL> and <GEREAL> (205 to 207): compares two reals.
.proc CompareReals
    .dbyt * + 2

    ; The opcode is in R1, twice. The console's routine leaves the flags of the comparison.
    ai   R1, Conditions + 12 - 2 * $CD
    clr  @NameLength
    bl   @PopArgument::ToAccumulator
    bl   @PopArgument
    dect R10
    lwpi GplWs
    li   R3, Compared
    b    @ConsoleCompare

    Compared:
    lwpi PmeWs
    b    @CompareMemory::Flags
.endproc

;; <ROUND>, RND (191): makes a real the nearest integer.
;; Entry: Go = the entry after <TruncateReal>
.proc RoundReal
    .dbyt * + 2

    Go:
    clr  @NameLength
    bl   @PopArgument::ToAccumulator
    lwpi GplWs
    bl   @ConsoleToInteger
    lwpi PmeWs
    dect R10
    mov  @FloatAccumulator, *R10
    b    @Calculate::Check
.endproc

;; <FLT> (204): makes an integer a real.
.proc FloatInteger
    .dbyt * + 2

    Go:
    mov  *R10+, @FloatAccumulator
    bl   @MakeReal
    bl   @PushAccumulator
    b    *R12
.endproc

;; <TNC> (190): makes a real an integer, without its fraction.
.proc TruncateReal
    .dbyt * + 2

    ; The first digit after the point becomes 0, so that the rounding takes the fraction off.
    mov  *R10, R0
    abs  *R10
    clr  R1
    movb *R10, @R1Low
    ai   R1, -63
    jlt  Round
    ci   R1, 6
    jgt  Round
    mov  R10, R2
    a    R1, R2
    inc  R2
    movb R1, *R2

    Round:
    inv  R0
    jlt  RoundReal::Go
    neg  *R10
    jmp  RoundReal::Go
.endproc

;; POWEROFTEN, the KERNEL's function 32: gives a power of ten as a real. The stack has the exponent, -127 to 127, over
;; the real's place.
;;
;; In: R12 = where to go on
;; Uses: R0, R1, R2
.proc PowerOfTen
    mov  *R10+, R0
    ci   R0, $FF81
    jlt  OutOfRange

    ; Two powers for each step of the real's exponent, which is for the base 100.
    ci   R0, $7F
    jgt  OutOfRange
    srl  R0, 1
    joc  Odd
    li   R1, 1
    jmp  Store

    Odd:
    li   R1, $0A

    Store:
    ; The exponent has 64 added.
    ai   R0, $40
    movb @R0Low, R1
    mov  R10, R2
    mov  R1, *R2+
    clr  *R2+
    clr  *R2+
    clr  *R2
    b    *R12

    OutOfRange:
    bl   @ExecutionError
    .dbyt 12
.endproc

Hundred:
    .dbyt 100

;; Makes a real of an integer.
;;
;; In: FloatAccumulator = the integer
;; Out: FloatAccumulator = the real
;; Uses: R0, R1, R2, R3, R4, R5
.proc MakeReal
    ; The digits for the base 100, up to three.
    li   R4, $834A
    mov  *R4, R0
    mov  R4, R2
    clr  *R2+
    clr  *R2+
    clr  *R2+
    clr  *R2
    mov  R0, R5
    jeq  Done
    abs  R0
    li   R3, $40
    ci   R0, $64
    jl   OneDigit
    ci   R0, $2710
    jl   TwoDigits
    inc  R3
    mov  R0, R1
    clr  R0
    div  @Hundred, R0                   ; $0064
    movb @R1Low, @3(R4)

    TwoDigits:
    inc  R3
    mov  R0, R1
    clr  R0
    div  @Hundred, R0                   ; $0064
    movb @R1Low, @2(R4)

    OneDigit:
    movb @R0Low, @1(R4)
    movb @R3Low, *R4

    ; The first word's sign is the real's.
    inv  R5
    jlt  Done
    neg  *R4

    Done:
    b    *R11
.endproc

UnusedEnd:
    .res 20

    ; The second page.
    secondPage

;; Writes the characters for UNITWRITE. After a DLE character comes a number of blanks, plus 32, and a carriage return
;; gets a line feed, unless the control word says otherwise.
;;
;; In: R0 = the control word; R2 = the length; R3 = the text; R4 = the unit
.proc WriteText
    mov  R0, R6
    andi R6, NO_LINE_FEED
    andi R0, NO_SPECIAL

    NextOne:
    jne  Plain
    cb   @LastCharacters(R4), @DleCharacter
    jne  NotDle

    AfterDle:
    ; The number of blanks.
    movb *R3+, @LastCharacters(R4)
    clr  R7
    movb @LastCharacters(R4), @R7Low
    ai   R7, -' '
    jlt  Counted
    jeq  Counted
    movb @Blanks, @UnitCall + Unit::BLOCK

    NextBlank:
    callUnit UnitCall
    dec  R7
    jne  NextBlank

    Counted:
    dec  R2
    jeq  Done

    NotDle:
    movb *R3+, @LastCharacters(R4)
    cb   @LastCharacters(R4), @DleCharacter
    jne  Write
    dec  R2
    jeq  Done
    jmp  AfterDle

    Write:
    movb @LastCharacters(R4), @UnitCall + Unit::BLOCK
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  Done
    cb   @UnitCall + Unit::BLOCK, @CarriageReturn
    jne  Written
    mov  R6, R6
    jne  Written
    movb @LineFeed, @UnitCall + Unit::BLOCK
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  Done

    Written:
    mov  R0, R0
    jeq  Next
    clr  @LastCharacters(R4)

    Next:
    dec  R2
    jeq  Done
    mov  R0, R0
    jmp  NextOne

    Plain:
    movb *R3+, @LastCharacters(R4)
    jmp  Write

    Done:
    b    @EndUnit
.endproc

;; UNITREAD and UNITWRITE, the KERNEL's procedures 18 and 19. The stack has the control word, the block, the length, the
;; buffer's index and address, and the unit.
;;
;; In: UnitCall = the operation
.proc TransferUnit
    mov  *R10+, R0
    mov  R0, @UnitCall + Unit::CONTROL
    mov  *R10+, R1
    mov  R1, @UnitCall + Unit::BLOCK
    mov  *R10+, R2
    mov  R2, @UnitCall + Unit::LENGTH
    mov  *R10+, R3
    a    *R10+, R3
    mov  R3, @UnitCall + Unit::BUFFER
    mov  *R10+, R4
    mov  R4, @UnitCall + Unit::NUMBER
    jlt  BadUnit
    clr  @UnitCall + Unit::RESULT

    ; Nothing to do.
    mov  R2, R2
    jne  HasLength
    b    @EndUnit

    HasLength:
    ci   R4, $7F
    jh   Whole

    ; The units of the operating system are 0 to 36.
    ci   R4, LAST_UNIT
    jgt  BadUnit

    ; Units with blocks take the call as it is, and so do those of the user's, from 128 on.
    movb @UnitDevices(R4), R5
    jne  Whole
    c    @UnitCall, @WriteOperation
    jeq  WriteText
    andi R0, NO_SPECIAL
    jne  NextPlain

    NextCharacter:
    ; Reads character by character. The unit 1, CONSOLE, shows them.
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  Done
    ci   R4, CONSOLE_UNIT
    jne  Shown
    mov  @WriteOperation, @UnitCall
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  Done
    cb   @UnitCall + Unit::BLOCK, @CarriageReturn
    jne  Shown
    movb @LineFeed, @UnitCall + Unit::BLOCK
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  Done
    movb @CarriageReturn, @UnitCall + Unit::BLOCK

    Shown:
    mov  @ReadOperation, @UnitCall
    ci   R4, CONSOLE_UNIT
    jne  Store
    cb   @UnitCall + Unit::BLOCK, @EndKey
    jeq  AtEnd

    Store:
    movb @UnitCall + Unit::BLOCK, *R3+
    cb   @UnitCall + Unit::BLOCK, @EndKey
    jeq  Done
    dec  R2
    jne  NextCharacter

    Done:
    b    @EndUnit

    NextPlain:
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom
    jne  NextPlain+22
    movb @UnitCall + Unit::BLOCK, *R3+
    dec  R2
    jne  NextPlain
    jmp  ToDone

    AtEnd:
    ; After the character for the end, CONSOLE gives zeros.
    movb @NoError, *R3+
    dec  R2
    jne  AtEnd
    jmp  ToDone

    BadUnit:
    mov  @Bits + 2, @Syscom             ; $0002
    jmp  ToDone

    Whole:
    callUnit UnitCall
    mov  @UnitCall + Unit::RESULT, @Syscom

    ToDone:
    b    @EndUnit
.endproc

;; UNITCLEAR, the KERNEL's procedure 34. The stack has the unit.
.proc ClearUnit
    mov  @ClearOperation, @UnitCall
    clr  @UnitCall + Unit::RESULT
    mov  *R10+, R1
    mov  R1, @UnitCall + Unit::NUMBER
    jlt  TransferUnit::BadUnit
    ci   R1, $7F
    jh   TransferUnit::Whole
    ci   R1, LAST_UNIT
    jgt  TransferUnit::BadUnit
    movb @UnitCall + Unit::RESULT, @LastCharacters(R1)
    jmp  TransferUnit::Whole
.endproc

;; UNITSTATUS, the KERNEL's procedure 36. The stack has the control word, the address for the status, and the unit.
.proc UnitStatus
    mov  @StatusOperation, @UnitCall
    clr  @UnitCall + Unit::RESULT
    mov  *R10+, R1
    mov  R1, @UnitCall + Unit::CONTROL
    mov  *R10+, R2
    mov  R2, @UnitCall + Unit::BUFFER
    mov  *R10+, R3
    mov  R3, @UnitCall + Unit::NUMBER
    jlt  TransferUnit::BadUnit
    ci   R3, $7F
    jh   TransferUnit::Whole
    ci   R3, LAST_UNIT
    jgt  TransferUnit::BadUnit
    jmp  TransferUnit::Whole
.endproc

;; The workspace and address of <CallUnit>, for <callUnit>.
CallUnitVector:
    .dbyt UnitWs
    .dbyt CallUnit

;; Runs a unit's operation, for <callUnit>: the word after the `blwp` is the address of its parameters, a <Unit>. A
;; handler ends with `rtwp`, and has the parameters' address in R10.
.proc CallUnit
    clr  R12
    tb   VDP_INTERRUPT
    jeq  Quiet
    blwp @ClockVector

    Quiet:
    mov  *R14+, R10
    clr  @Unit::RESULT(R10)
    mov  @Unit::NUMBER(R10), R1
    ci   R1, USER_UNIT
    jh   User
    jl   System

    ; The unit 128 is the tape too, by blocks.
    li   R1, TAPE_UNIT

    System:
    ; The device's number, its block, and the unit's four handlers.
    movb @UnitDevices(R1), R0
    srl  R0, 8
    mov  R0, @Unit::DEVICE(R10)
    sla  R1, 1
    mov  @UnitPabs(R1), @Pab
    mov  @UnitHandlers(R1), R1
    jeq  NoUnit

    Dispatch:
    mov  @Unit::OPERATION(R10), R2
    ci   R2, STATUS_OPERATION
    jh   NoUnit
    a    R2, R1
    mov  *R1, R2
    jeq  NoUnit
    b    *R2

    User:
    ; Units over 128, in tables that a program can add.
    c    R1, @LastUserUnit
    jh   NoUnit
    ai   R1, -USER_UNIT
    sla  R1, 1
    mov  @UserPabs, R2
    jeq  NoPabs
    a    R1, R2
    mov  *R2, @Pab

    NoPabs:
    mov  @UserDevices, R2
    jeq  NoDevices
    a    R1, R2
    mov  *R2, @Unit::DEVICE(R10)

    NoDevices:
    mov  @UserHandlers, R2
    jeq  NoUnit
    a    R1, R2
    mov  *R2, R1
    jeq  NoUnit
    jmp  Dispatch

    NoUnit:
    mov  @NoUnitError, @Unit::RESULT(R10)
    rtwp
.endproc

;; Clears CONSOLE and SYSTERM: rings the bell, throws away the characters typed ahead, and for CONSOLE puts the sound
;; chip and the video chip as they were at the start.
.proc ClearConsole
    bl   @Beep
    lwpi KeyboardWs

    ; No keys: the queue is empty.
    li   R6, $FF00 | QUEUE_EMPTY
    clr  R7
    clr  R8
    li   R10, VdpWriteAddress
    lwpi UnitWs

    ; The unit 2, SYSTERM, leaves the picture and the sound.
    c    @Unit::NUMBER(R10), @Bits + 2  ; $0002
    jeq  Reset
    bl   @ResetPicture

    Reset:
    clr  @CursorCommand
    li   R0, TYPE_AHEAD
    mov  R0, @TypeAhead
    li   R0, KEY_TABLES
    mov  R0, @KeyTables
    clr  @Flushing
    clr  @Stopped
    rtwp
.endproc

;; Makes the sound generators silent, sets the video chip's registers, and takes the sprites off the screen.
;;
;; Uses: R0, R1, R2, R3, R4, R5
.proc ResetPicture
    mov  R11, R5
    li   R0, 4

    NextVoice:
    mov  R0, R1
    movb @HiddenSprite+3(R1), @SoundPort
    movb @HiddenSprite+3(R1), @VoiceAttenuation - 1(R1)
    clr  R2
    movb R2, @VoiceDepth - 1(R1)
    sla  R1, 1
    mov  @Bits, @PoolTop(R1)
    clr  @VoiceSounding - 2(R1)
    clr  @VoiceSilence - 2(R1)
    clr  @VoiceBase - 2(R1)
    dec  R0
    jne  NextVoice
    li   R3, VdpWriteAddress
    li   R1, WINDOW_WIDTH
    mov  R1, @WindowWidth
    li   R0, RegisterValues
    li   R1, VdpRegisters
    li   R4, 7

    NextRegister:
    mov  *R0, R2
    bl   @WriteVdpAddress
    mov  *R0+, *R1+
    dec  R4
    jne  NextRegister
    bl   @ShowWindow
    li   R2, $4000 | COLOR_TABLE
    bl   @WriteVdpAddress
    li   R2, 32
    li   R1, $1700

    NextColor:
    movb R1, @VDP_WRITE_DATA(R3)
    dec  R2
    jne  NextColor
    li   R2, $4000 | SPRITE_TABLE
    bl   @WriteVdpAddress
    li   R2, 32

    NextSprite:
    li   R1, HiddenSprite
    li   R0, 4

    NextByte:
    movb *R1+, @VDP_WRITE_DATA(R3)
    dec  R0
    jne  NextByte
    dec  R2
    jne  NextSprite
    clr  @SpritesMoving
    clr  @SpritesMoving + 2
    b    *R5
.endproc

;; Writes a word to the VDP's address port.
;;
;; In: R2 = the word; R3 = the port
.proc WriteVdpAddress
    swpb R2
    movb R2, *R3
    swpb R2
    movb R2, *R3
    b    *R11
.endproc

;; A sprite's entry below the screen's last line.
HiddenSprite:
    .byte $C0, 0, 0, 0

;; The commands that make the four sound generators silent.
SilentVoices:
    .byte $9F, $BF, $DF, $FF

;; Gives the number of characters typed ahead, or 0 for the status of the output.
.proc ConsoleStatus
    clr  R4
    mov  @Unit::CONTROL(R10), R0
    coc  @Bits, R0
    jne  Store

    ; The next key's place less the next character's: 0 is an empty or a full queue.
    mov  @KeyboardWs + 14, R4
    s    @KeyboardWs + 16, R4
    jgt  Store
    jlt  Wrapped
    mov  @KeyboardWs + 12, R0
    coc  @Bits + 12, R0                 ; $0040
    jeq  Store

    Wrapped:
    ai   R4, QUEUE_SIZE

    Store:
    mov  @Unit::BUFFER(R10), R0
    mov  R4, *R0
    rtwp
.endproc

;; Reads a character from the keyboard. While there is none, the cursor blinks.
.proc ConsoleRead
    ; The program wants to talk again.
    clr  @Flushing
    clr  R2
    mov  @CursorAddress, R4
    movb *R4, R2
    mov  @KeyboardWs + 12, R4
    sla  R4, 10
    jnc  HasKey

    ; Moves the window until it has the cursor. R3 is the second time round the way to show it.
    li   R3, Blink

    CheckWindow:
    mov  @WindowWidth, R0
    srl  R0, 1
    mpy  @WindowNumber, R0
    c    @Column, R1
    jlt  TooFarRight
    a    @WindowWidth, R1
    c    @Column, R1
    jhe  TooFarLeft
    bl   *R3
    jmp  Blink

    TooFarRight:
    clr  @WindowNumber
    jmp  Moved

    TooFarLeft:
    inc  @WindowNumber

    Moved:
    li   R3, ShowWindow
    jmp  CheckWindow

    Blink:
    ; Between the character and character 0.
    swpb R2
    bl   @ShowAtCursor
    li   R3, 500

    Wait:
    dec  R3
    jeq  Blink
    clr  R12
    tb   VDP_INTERRUPT
    jeq  NoInterrupt
    sbo  2
    blwp @ClockVector

    NoInterrupt:
    blwp @KeyboardVector
    mov  @KeyboardWs + 12, R4
    sla  R4, 10
    joc  Wait

    HasKey:
    clr  R1
    lwpi KeyboardWs
    mov  R8, R0
    a    @TypeAhead, R0
    vdpRead KeyboardWs, UnitWs + 2, 1
    inc  R8
    andi R8, QUEUE_SIZE - 1
    c    R8, R7
    jne  NotEmpty
    ori  R6, QUEUE_EMPTY

    NotEmpty:
    andi R6, ~QUEUE_FULL & $FFFF
    lwpi UnitWs
    mov  R1, @Unit::BLOCK(R10)

    ; Shows the character again that the cursor was on.
    movb R2, R2
    jne  Done
    swpb R2
    bl   @ShowAtCursor

    Done:
    rtwp
.endproc

;; Puts a character at the cursor, in the 80 columns and on the screen.
;;
;; In: R2 = the character, in the high byte
;; Keeps: R1, R2
;; Uses: R3, R4, R5
.proc ShowAtCursor
    mov  @CursorAddress, R3
    movb R2, *R3
    mov  @WindowWidth, R3
    srl  R3, 1
    mpy  @WindowNumber, R3
    c    @Column, R4
    jlt  NotSeen
    a    @WindowWidth, R4
    c    @Column, R4
    jhe  NotSeen
    mov  @CursorRow, R4
    mpy  @WindowWidth, R4
    mov  @WindowWidth, R3
    srl  R3, 1
    mpy  @WindowNumber, R3
    s    R4, R5
    a    @Column, R5
    ai   R5, SCREEN_TABLE
    vdpWrite UnitWs + 4, UnitWs + 10, 1

    NotSeen:
    b    *R11
.endproc

;; Writes a character to the console, or does what a control character says.
.proc ConsoleWrite
    mov  @Flushing, R1
    jeq  Write
    rtwp

    Write:
    movb @Unit::BLOCK(R10), R1
    srl  R1, 8
    mov  @CursorCommand, R3
    jeq  NoCommand

    ; The column and the row after character 30.
    ai   R1, -' '
    dec  @CursorCommand
    jeq  Row

    CheckColumn:
    ci   R1, SCREEN_WIDTH
    jlt  SetColumn
    li   R1, SCREEN_WIDTH - 1

    SetColumn:
    mov  R1, @CursorColumn
    rtwp

    Row:
    mov  @CursorColumn, R4
    c    R1, @ScreenLines
    jlt  GoTo
    mov  @ScreenLines, R1
    dec  R1

    GoTo:
    mov  R1, @CursorRow
    mov  R4, @Column
    mpy  @CheckColumn + 2, R1           ; $0050
    a    R2, R4
    a    @ScreenImage, R4
    mov  R4, @CursorAddress
    rtwp

    NoCommand:
    ci   R1, ' '
    jlt  Control
    ci   R1, $7E
    jgt  Control

    ; A character that shows.
    b    @Show

    Control:
    ci   R1, MOVE_CURSOR
    jne  NotMove
    mov  @Bits + 2, @CursorCommand      ; $0002
    rtwp

    NotMove:
    ci   R1, BELL
    jne  NotBell
    bl   @Beep
    rtwp

    NotBell:
    ci   R1, 0
    jeq  Done
    ci   R1, CONSOLE_RETURN
    jne  NotReturn
    s    @Column, @CursorAddress
    clr  @Column

    Done:
    rtwp

    NotReturn:
    ci   R1, LINE_FEED
    jeq  LineDown
    ci   R1, LINE_FEED | $80
    jne  NotLineFeed

    LineDown:
    inc  @CursorRow
    a    @CheckColumn+2, @CursorAddress ; $0050
    c    @CursorRow, @ScreenLines
    jlt  DoneThree

    ; At the last line, the others go up.
    s    @CheckColumn+2, @CursorAddress ; $0050
    dec  @CursorRow
    mov  @ScrollSize, R4
    mov  @ScreenImage, R2
    mov  R2, R3
    ai   R2, SCREEN_WIDTH
    srl  R4, 1

    NextWordUp:
    mov  *R2+, *R3+
    dec  R4
    jne  NextWordUp
    mov  @ScreenImage, R2
    a    @ScrollSize, R2
    jmp  ClearLine

    NotLineFeed:
    ci   R1, CONSOLE_BACKSPACE | $80
    jeq  Left
    ci   R1, CONSOLE_BACKSPACE
    jne  NotBackspace

    Left:
    mov  @Column, R0
    jeq  DoneToo
    dec  @Column
    dec  @CursorAddress

    DoneToo:
    rtwp

    NotBackspace:
    ci   R1, LINE_UP
    jne  NotUp
    mov  @CursorRow, R0
    jeq  ScrollDown
    dec  @CursorRow
    s    @CheckColumn+2, @CursorAddress ; $0050
    rtwp

    ScrollDown:
    ; At the first line, the others go down.
    mov  @ScrollSize, R4
    mov  @ScreenImage, R3
    mov  R3, R2
    ai   R2, SCREEN_WIDTH
    a    R4, R2
    dect R2
    a    R4, R3
    dect R3
    srl  R4, 1

    NextWordDown:
    mov  *R3, *R2
    dect R3
    dect R2
    dec  R4
    jne  NextWordDown
    mov  @ScreenImage, R2

    ClearLine:
    li   R3, SCREEN_WIDTH

    Clear:
    mov  @Blanks, R1

    NextBlank:
    movb R1, *R2+
    dec  R3
    jne  NextBlank
    bl   @ShowWindow

    DoneThree:
    rtwp

    NotUp:
    ci   R1, CONSOLE_HOME
    jne  NotHome
    bl   @Home
    rtwp

    Home:
    ; To the first row and column, with the window there.
    clr  @CursorRow
    clr  @Column
    mov  @ScreenImage, @CursorAddress
    clr  @WindowNumber
    b    *R11

    NotHome:
    ci   R1, CURSOR_RIGHT
    jeq  Right
    ci   R1, CLEAR_TO_END
    jne  NotClearToEnd
    mov  @ScreenLines, R2
    mpy  @CheckColumn+2, R2             ; $0050
    s    @CursorAddress, R3
    a    @ScreenImage, R3

    ClearFrom:
    mov  @CursorAddress, R2
    jmp  Clear

    NotClearToEnd:
    ci   R1, CONSOLE_CLEAR_LINE
    jne  NotClearLine
    li   R3, SCREEN_WIDTH
    s    @Column, R3
    jmp  ClearFrom

    NotClearLine:
    ci   R1, CONSOLE_CLEAR_SCREEN
    jne  Show
    bl   @Home
    mov  @ScreenLines, R2
    mpy  @CheckColumn+2, R2             ; $0050
    jmp  ClearFrom

    Show:
    swpb R1
    mov  R1, R2
    bl   @ShowAtCursor
    swpb R1

    Right:
    ; The cursor stays at the last column.
    mov  @Column, R3
    inc  R3
    ci   R3, SCREEN_WIDTH
    jeq  DoneFour
    mov  R3, @Column
    inc  @CursorAddress

    DoneFour:
    rtwp
.endproc

;; Gives the status of a unit with blocks: no characters, and the disk's sectors and tracks. A volume in VDP RAM or a
;; GROM has one track, whose sectors are its blocks.
.proc DiskStatus
    mov  @Unit::BUFFER(R10), R1
    clr  *R1+
    mov  @Unit::DEVICE(R10), R9
    ci   R9, $10
    jeq  Video
    jh   Grom
    mov  @SectorSize, R3
    li   R0, 9
    li   R2, 40
    jmp  Store

    Video:
    bl   @FindVideoVolume
    jmp  OneTrack

    Grom:
    bl   @FindGromVolume

    OneTrack:
    li   R2, 1
    mov  @VideoPartSize, R3

    Store:
    mov  R3, *R1+
    mov  R0, *R1+
    mov  R2, *R1+
    rtwp
.endproc

;; Checks that there is a volume in a unit with blocks: it reads a disk's sector 4, or compares the first byte in VDP
;; RAM or a GROM with <VolumeMark>.
;;
;; Out: LastCharacters = 0 for the unit, or $FF for no volume
.proc DiskClear
    mov  @Unit::NUMBER(R10), R1
    mov  @Unit::DEVICE(R10), R2
    ci   R2, $10
    jeq  Video
    jh   Grom

    ; The drive, and 1 for reading.
    swpb R2
    inc  R2
    mov  R2, @DiskUnit
    mov  @SectorBuffer, @DiskBuffer
    mov  @Bits + 4, @DiskSector         ; $0004
    blwp @CallDeviceVector
    movb @DiskSector, R0
    jne  Absent

    Present:
    movb @NoError, @LastCharacters(R1)
    rtwp

    Absent:
    movb @NoKey, @LastCharacters(R1)
    jmp  GetBlockCall::NoVolume

    Video:
    vdpRead VolumePlaces + 2, UnitWs, 1

    Compare:
    cb   R0, @VolumeMark
    jeq  Present
    jmp  Absent

    Grom:
    ai   R2, -(FIRST_GROM_DEVICE - 1)
    sla  R2, 1
    mov  @CodePorts(R2), R5
    ai   R5, ADDRESS_WRITE
    mov  @VolumePlaces(R2), R6
    bl   @ReadGromWord
    jmp  Compare
.endproc

;; Gets the parameters for <DiskRead> and <DiskWrite>, and ends the operation if the unit has no volume.
;;
;; Out: R1 = the buffer; R2 = the length; R3 = the block, or for a disk its sector; R4 = the control word; R8 = the
;;   VDP's address port; R9 = the device; DiskUnit = the drive; DiskBuffer = <SectorBuffer>
;; Entry: NoVolume = the error for no volume
.proc GetBlockCall
    mov  @Unit::BLOCK(R10), R3
    mov  @Unit::LENGTH(R10), R2
    mov  @Unit::BUFFER(R10), R1
    mov  @Unit::DEVICE(R10), R9
    mov  @Unit::CONTROL(R10), R4
    clr  @Unit::RESULT(R10)
    mov  @Unit::NUMBER(R10), R8
    movb @LastCharacters(R8), R0
    jne  NoVolume
    mov  @GplWs + 30, R8
    movb @UnitWs + 19, @DiskUnit
    mov  @SectorBuffer, @DiskBuffer
    ci   R9, FIRST_GROM_DEVICE - 1
    jh   Done

    ; Two sectors for each block, unless the program counts sectors.
    coc  @Bits + 2, R4                  ; $0002
    jeq  Done
    sla  R3, 1

    Done:
    b    *R11

    NoVolume:
    movb @DiskErrors + 1, @Unit::RESULT + 1(R10)
    rtwp
.endproc

;; The result for writing to a volume that isn't a disk.
BadMode:
    .dbyt 3

;; Writes blocks to a disk, by the sector. The first two bits of the control word say where they come from: 0 for the
;; memory expansion, 1 for the code pool in VDP RAM, and 2 or 3 for a code pool in GRAMs.
.proc DiskWrite
    clr  @DiskReading
    bl   @GetBlockCall
    ci   R9, $10
    jl   NextSector
    mov  @BadMode, @Unit::RESULT(R10)   ; $0003
    rtwp

    NextSector:
    mov  @SectorSize, R7
    li   R0, $4000
    bl   @SetBufferAddress
    clr  R5
    andi R4, BUFFER_KIND
    jeq  FromMemory
    jlt  FromGram
    mov  R1, R6
    mov  R0, R1
    mov  R6, R0
    bl   @CopyVideo
    mov  R0, R1
    jmp  Write

    FromGram:
    mov  R1, R6
    bl   @GramToVideo
    mov  R6, R1
    jmp  Write

    FromMemory:
    movb *R1+, @VDP_WRITE_DATA(R8)
    dec  R7
    jne  FromMemory

    Write:
    bl   @MoveSector
    mov  R2, R2
    jgt  NextSector
    rtwp
.endproc

;; Reads blocks from a disk, from VDP RAM or from a GROM. The first two bits of the control word say where they go: 0
;; for the memory expansion, 1 for the code pool in VDP RAM, and 2 or 3 for a code pool in GRAMs.
.proc DiskRead
    seto @DiskReading
    clr  @GromPlace
    bl   @GetBlockCall

    NextPart:
    ci   R9, $10
    jeq  Video
    jh   Grom
    bl   @MoveSector

    HasPart:
    ; A sector, or less at the end.
    mov  @SectorSize, R7
    mov  R2, R2
    jgt  Whole
    jeq  Whole
    a    R2, R7

    Whole:
    clr  R0
    bl   @SetBufferAddress

    Store:
    clr  R5
    andi R4, BUFFER_KIND
    jeq  ToMemory
    jlt  ToGram
    bl   @CopyVideo
    jmp  Next

    ToGram:
    mov  R1, R6
    bl   @VideoToGram
    mov  R6, R1
    jmp  Next

    ToMemory:
    movb @VDP_READ_DATA(R8), *R1+
    dec  R7
    jne  ToMemory

    Next:
    mov  R2, R2
    jgt  NextPart
    rtwp

    Video:
    bl   @FindVideoVolume
    c    R0, R3
    jl   TooFar

    ; The volume starts with its last block's number and a word for each block with its address, after its mark.
    mov  R3, R0
    inct R0
    sla  R0, 1
    a    @VolumePlaces + 2, R0
    vdpRead UnitWs, UnitWs, 2
    mov  @VideoPartSize, R7
    c    R7, R2
    jle  PartSize
    mov  R2, R7

    PartSize:
    s    R7, R2
    bl   @SetBufferAddress::Whole
    inc  R3
    jmp  Store

    Grom:
    ; Two parts for each block, and between them <GromPlace> has the address.
    bl   @FindGromVolume
    mov  @GromPlace, R6
    jne  Copy
    c    R0, R3
    jl   TooFar
    mov  R3, R6
    inct R6
    sla  R6, 1
    a    R12, R6
    bl   @ReadGromWord
    mov  R0, R6

    Copy:
    mov  @SectorSize, R7
    li   R0, $4000
    bl   @SetBufferAddress
    coc  @GromEnd, R6
    jne  NoHole
    a    @GromHole, R6

    NoHole:
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6

    NextByte:
    ; Through the buffer, over the hole at the end of each GROM.
    movb @GROM_READ(R5), @VDP_WRITE_DATA(R8)
    inc  R6
    coc  @GromEnd, R6
    jne  InGrom
    a    @GromHole, R6
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6

    InGrom:
    dec  R7
    jne  NextByte
    s    @SectorSize, R2
    mov  @GromPlace, R7
    jeq  FirstPart
    clr  @GromPlace
    inc  R3
    jmp  ToStore

    FirstPart:
    mov  R6, @GromPlace

    ToStore:
    b    @HasPart

    TooFar:
    movb @DiskErrors + 3, @Unit::RESULT + 1(R10)
    rtwp
.endproc

;; Reads or writes a disk's sector by the disk controller's subprogram.
;;
;; In: R3 = the sector; R11 = where it goes on if there was no error; DiskReading = the direction
;; Out: R2 = the length less a sector; R3 = the next sector
;; Uses: R0, R6, R12
.proc MoveSector
    clr  R12
    tb   VDP_INTERRUPT
    jeq  Quiet
    blwp @ClockVector

    Quiet:
    mov  R11, R0
    mov  R3, @DiskSector
    blwp @CallDeviceVector
    movb @DiskSector, R12
    jne  Failed
    inc  R3
    s    @SectorSize, R2
    b    *R0

    Failed:
    ; The controller's error becomes the p-System's.
    srl  R12, 8
    li   R6, 4

    NextError:
    cb   @DiskSector, @DiskErrors(R6)
    jeq  Known
    dect R6
    joc  NextError
    movb @DiskSector, @Unit::RESULT + 1(R10)
    jmp  Done

    Known:
    movb @DiskErrors + 1(R6), @Unit::RESULT + 1(R10)

    Done:
    rtwp
.endproc

;; Reads the number of the last block of the volume in VDP RAM, or ends the operation if there is none.
;;
;; Out: R0 = the number
;; Uses: R6
.proc FindVideoVolume
    vdpRead VolumePlaces + 2, UnitWs, 1
    cb   R0, @VolumeMark
    jeq  Present
    b    @CallUnit::NoUnit

    Present:
    mov  @VolumePlaces + 2, R6
    inct R6
    vdpRead UnitWs + 12, UnitWs, 2
    b    *R11
.endproc

;; Reads the number of the last block of the volume in a GROM, or ends the operation if there is none.
;;
;; In: R9 = the device
;; Out: R0 = the number; R5 = the GROM's port for addresses; R12 = the volume's address
;; Uses: R6, R7
.proc FindGromVolume
    mov  R9, R12
    ai   R12, -(FIRST_GROM_DEVICE - 1)
    sla  R12, 1
    mov  @CodePorts(R12), R5
    jeq  Absent
    ai   R5, ADDRESS_WRITE
    mov  @VolumePlaces(R12), R12
    mov  R12, R6
    mov  R11, R7
    bl   @ReadGromWord
    cb   R0, @VolumeMark
    jeq  Present

    Absent:
    b    @CallUnit::NoUnit

    Present:
    inct R6
    bl   @ReadGromWord
    b    *R7
.endproc

;; Copies bytes in VDP RAM.
;;
;; In: R0 = from where; R1 = to where; R7 = how many; R8 = the VDP's address port
;; Out: R0, R1 = the addresses after them
;; Uses: R5, R7
.proc CopyVideo
    ori  R1, $4000

    Next:
    swpb R0
    movb R0, *R8
    swpb R0
    movb R0, *R8
    inc  R0
    movb @VDP_READ_DATA(R8), R5
    swpb R1
    movb R1, *R8
    swpb R1
    movb R1, *R8
    inc  R1
    movb R5, @VDP_WRITE_DATA(R8)
    dec  R7
    jgt  Next
    b    *R11
.endproc

;; Copies bytes from VDP RAM to a GRAM. Its address goes out for each byte.
;;
;; In: R5 = 0; R6 = the GRAM's address; R7 = how many; R8 = the VDP's address port, set for reading
;; Out: R6 = the address after them
;; Uses: R5, R7
.proc VideoToGram
    ai   R5, GRAM_PORT
    dec  R6

    Next:
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6
    inc  R6
    movb @VDP_READ_DATA(R8), @GRAM_WRITE(R5)
    dec  R7
    jne  Next
    inc  R6
    b    *R11
.endproc

;; Copies bytes from a GRAM to VDP RAM.
;;
;; In: R5 = 0; R6 = the GRAM's address; R7 = how many; R8 = the VDP's address port, set for writing
;; Out: R6 = the address after them
;; Uses: R5, R7
.proc GramToVideo
    ai   R5, GRAM_PORT
    coc  @GromEnd, R6
    jne  NoHole
    a    @GromHole, R6

    NoHole:
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6

    Next:
    movb @GROM_READ(R5), @VDP_WRITE_DATA(R8)
    inc  R6
    coc  @GromEnd, R6
    jne  InGrom
    a    @GromHole, R6
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6

    InGrom:
    dec  R7
    jne  Next
    b    *R11
.endproc

;; Sets the VDP's address to <SectorBuffer>.
;;
;; In: R0 = $4000 for writing, 0 for reading; R8 = the VDP's address port
;; Entry: Whole = R0 is the address
.proc SetBufferAddress
    soc  @SectorBuffer, R0

    Whole:
    swpb R0
    movb R0, *R8
    swpb R0
    movb R0, *R8
    b    *R11
.endproc

;; Reads a word from a GROM.
;;
;; In: R5 = the GROM's port for addresses; R6 = the address
;; Out: R0 = the word
.proc ReadGromWord
    movb R6, *R5
    swpb R6
    movb R6, *R5
    swpb R6
    movb @GROM_READ(R5), R0
    swpb R0
    movb @GROM_READ(R5), R0
    swpb R0
    b    *R11
.endproc

;; Opens the printer's file, and gets the length of its line from the PAB.
.proc PrinterClear
    clr  @AfterReturn
    clr  @LineLength
    clr  @DeviceOperation
    blwp @CallDeviceVector
    mov  @DeviceWs, @Unit::RESULT(R10)
    mov  @Pab, R1
    ai   R1, $0C
    vdpRead UnitWs + 2, UnitWs + 4, 1
    srl  R2, 8
    mov  R2, @PrinterWidth
    rtwp
.endproc

;; Puts a character in the printer's line. A carriage return, or a full line, sends it. A line feed after a carriage
;; return does nothing, and another one sends the line and keeps the place in it. A form feed sends the line and five
;; empty ones.
.proc PrinterWrite
    mov  @PabWrite, @DeviceOperation
    movb @Unit::BLOCK(R10), R0
    jeq  Done
    cb   R0, @CarriageReturn
    jne  NotReturn
    seto @AfterReturn
    bl   @WritePrinterLine
    clr  @LineLength
    jmp  Done

    NotReturn:
    cb   R0, @LineFeed
    jne  NotLineFeed
    mov  @AfterReturn, R0
    jeq  NewLine
    clr  @AfterReturn
    jmp  Done

    NewLine:
    ; The next line starts with as many blanks.
    bl   @WritePrinterLine
    li   R1, PrinterLine
    mov  @LineLength, R2
    jeq  Done

    NextBlank:
    movb @Blanks, *R1+
    dec  R2
    jne  NextBlank
    jmp  Done

    NotLineFeed:
    clr  @AfterReturn
    cb   R0, @FormFeed
    jne  Store
    bl   @WritePrinterLine
    clr  @LineLength
    li   R0, 5

    NextLine:
    bl   @WritePrinterLine
    dec  R0
    jne  NextLine
    jmp  Done

    Store:
    inc  @LineLength
    li   R1, PrinterLine - 1
    a    @LineLength, R1
    movb R0, *R1
    c    @LineLength, @PrinterWidth
    jne  Done

    ; A full line. The next one starts with two blanks.
    bl   @WritePrinterLine
    mov  @Blanks, @PrinterLine
    mov  @Bits + 2, @LineLength         ; $0002

    Done:
    rtwp
.endproc

;; Writes the printer's line, as a record of its file.
;;
;; Out: R10 = has the device's result in <Unit::RESULT>
;; Uses: R3
.proc WritePrinterLine
    mov  @Pab, R3

    ; The PAB's number of characters.
    ai   R3, PAB_START + 5
    vdpWrite LineLength+1, UnitWs + 6, 1
    vdpWriteWith PrinterLineAddress, SectorBuffer, LineLength
    blwp @CallDeviceVector
    mov  @DeviceWs, @Unit::RESULT(R10)
    b    *R11
.endproc

;; Opens the file for the printer, the remote line's input or its output.
.proc RemoteClear
    clr  @DeviceOperation
    bl   @CallFile
    rtwp
.endproc

;; Reads a character from the remote line.
.proc RemoteRead
    mov  @PabRead, @DeviceOperation
    bl   @CallFile
    vdpRead SectorBuffer, UnitWs + 2, 1
    mov  R1, @Unit::BLOCK(R10)
    rtwp
.endproc

;; Writes a character to the printer or the remote line.
.proc RemoteWrite
    mov  @Unit::BLOCK(R10), R1
    vdpWrite UnitWs + 2, SectorBuffer, 1
    mov  @Pab, R0
    ai   R0, PAB_START + 5
    vdpWrite OneByte, UnitWs, 1
    mov  @PabWrite, @DeviceOperation
    bl   @CallFile
    rtwp
.endproc

;; Has the device do the operation in <DeviceOperation>.
;;
;; Out: R10 = has the device's result in <Unit::RESULT>
.proc CallFile
    blwp @CallDeviceVector
    mov  @DeviceWs, @Unit::RESULT(R10)
    b    *R11
.endproc

;; Starts the tape again: with no characters in its buffer, and its motor off.
.proc TapeClear
    seto @TapeFlag
    clr  @TapePosition
    clr  @TapeLast
    clr  R12
    sbz  TAPE_MOTOR
    rtwp
.endproc

;; Writes to the tape. The unit 31 takes a character: it goes to the buffer, which is written when it is full and after
;; the character for the end. The unit 128 takes a block of memory.
.proc TapeWrite
    li   R4, TapeSaveVector
    bl   @MoveTapeBlock
    movb @Unit::BLOCK(R10), R2

    ; A line feed after a carriage return stays out.
    cb   R2, @LineFeed
    jne  Store
    cb   @TapeLast+1, @CarriageReturn
    jeq  Done

    Store:
    movb R2, @TapeLast+1
    mov  @TapePosition, R1
    movb R2, @TapeBuffer(R1)
    inc  R1
    cb   R2, @EndKey
    jne  NotEnd
    bl   @MoveTapeBuffer
    jmp  TapeClear

    NotEnd:
    c    R1, @TapeBufferSize
    jl   Next
    bl   @MoveTapeBuffer
    clr  R1

    Next:
    mov  R1, @TapePosition

    Done:
    rtwp
.endproc

;; Reads from the tape: a character from the buffer for the unit 31, a block of memory for the unit 128.
.proc TapeRead
    li   R4, TapeLoadVector
    bl   @MoveTapeBlock
    mov  @TapePosition, R1
    jne  HasCharacters
    bl   @MoveTapeBuffer

    HasCharacters:
    movb @TapeBuffer(R1), R2
    movb R2, @Unit::BLOCK(R10)
    cb   R2, @EndKey
    jeq  TapeClear
    inc  R1
    c    R1, @TapeBufferSize
    jl   Next
    clr  R1

    Next:
    mov  R1, @TapePosition
    rtwp
.endproc

;; Writes or reads the tape's buffer.
;;
;; In: R4 = <TapeSaveVector> or <TapeLoadVector>
;; Uses: R2, R3
.proc MoveTapeBuffer
    mov  @TapeBufferSize, R2
    li   R3, TapeBuffer
    blwp *R4
    mov  @TapeWs, @Unit::RESULT(R10)
    b    *R11
.endproc

;; Writes or reads the block of the unit 128, and ends the operation. For the unit 31 it does nothing.
;;
;; In: R4 = <TapeSaveVector> or <TapeLoadVector>
.proc MoveTapeBlock
    mov  @Unit::NUMBER(R10), R1
    ci   R1, TAPE_UNIT
    jeq  ByCharacter
    mov  @Unit::LENGTH(R10), R2
    mov  @Unit::BUFFER(R10), R3
    blwp *R4
    mov  @TapeWs, @Unit::RESULT(R10)
    rtwp

    ByCharacter:
    b    *R11
.endproc

TapePromptVector:
    .dbyt KeyboardWs
    .dbyt TapePrompt

;; Shows what to do with the recorder, in a box of asterisks at the top of the screen, and waits for a key.
;;
;; In: TapeWs = has the message's address in R0
;; Uses: R0, R1, R2, R3, R4, R5, R6, R9, R12
.proc TapePrompt
    li   R4, SCREEN_TABLE
    vdpWrite Asterisks, KeyboardWs + 8, 30
    a    @WindowWidth, R4
    vdpWriteFrom TapeWs, KeyboardWs + 8, 14
    ai   R4, $0E
    vdpWrite KeyPrompt, KeyboardWs + 8, 16
    a    @WindowWidth, R4
    jmp  WaitForKey
.endproc

;; Here are the card's GROMs, as at <GromPorts>.
GromPortsToo:
    .dbyt $FAFA, $0303

;; The end of <TapePrompt>: waits until no key is down, for a key, and until it is let go.
.proc WaitForKey
    ai   R4, -14
    vdpWrite Asterisks, KeyboardWs + 8, 30

    StillDown:
    bl   @ScanKeys
    cb   @KeyCode, @NoKey
    jne  StillDown

    NoKeyYet:
    bl   @ScanKeys
    cb   @KeyCode, @NoKey
    jeq  NoKeyYet

    NotLetGo:
    bl   @ScanKeys
    cb   @KeyCode, @NoKey
    jne  NotLetGo
    bl   @ShowWindow
    rtwp
.endproc

;; The workspace and address of <SaveTape>.
TapeSaveVector:
    .dbyt TapeWs
    .dbyt SaveTape

;; Writes a block of memory to the cassette, in the console's format: 768 zero bytes, a byte $FF, the number of records
;; twice, then each record twice. A record is eight zero bytes, a byte $FF, 64 bytes of data and their sum.
;;
;; In: R13 = the caller's workspace, with the length in R2 and the address in R3
;; Out: R0 = the result
.proc SaveTape
    li   R2, RecordPrompt
    li   R3, TAPE_WRITE_TIMER
    bl   @SetUpTape

    ; The instruction for the tape's output, which the XOR turns from `sbz` into `sbo` and back.
    li   R8, $1E19
    li   R9, WriteTapeByte
    li   R2, 768

    WriteLeader:
    clr  R4
    bl   *R9
    dec  R2
    jne  WriteLeader

    ; The mark, and the number of records twice.
    seto R4
    bl   *R9
    mov  R5, R4
    swpb R4
    bl   *R9
    mov  R5, R4
    swpb R4
    bl   *R9

    ; A record, whose first copy R3 has 0 for.
    clr  R3

    WriteRecord:
    li   R2, 8

    WriteZeros:
    clr  R4
    bl   *R9
    dec  R2
    jne  WriteZeros
    seto R4
    bl   *R9
    li   R2, 64
    clr  R7

    WriteData:
    mov  *R0+, R4
    ab   R4, R7
    bl   *R9
    ab   R4, R7
    bl   *R9
    dect R2
    jne  WriteData
    mov  R7, R4
    bl   *R9
    ai   R0, -64
    inv  R3
    jne  WriteRecord
    ai   R0, 64
    dec  R5
    jne  WriteRecord
    bl   @WaitForTimer
    b    @EndTape
.endproc

;; Prepares for the cassette. At the start of a tape it shows what to do with the recorder, and leaves ten seconds with
;; the motor on.
;;
;; In: R2 = the message for the recorder's keys; R3 = the timer's value, and 1 to set it
;; Out: R0 = the address; R5 = the number of 64-byte records
;; Uses: R4, R10, R12
.proc SetUpTape
    mov  R11, R10
    clr  R12
    mov  @TapeFlag, R5
    jeq  Ready
    sbo  TAPE_MOTOR
    li   R0, RewindPrompt
    blwp @TapePromptVector
    sbz  TAPE_MOTOR
    mov  R2, R0
    blwp @TapePromptVector
    sbo  TAPE_MOTOR
    mov  @ClockLow, R4

    WaitForTick:
    ; The clock has 60 ticks a second.
    tb   VDP_INTERRUPT
    jeq  WaitForTick
    sbo  2
    blwp @ClockVector
    mov  @ClockLow, R5
    s    R4, R5
    ci   R5, 600
    jne  WaitForTick
    sbz  TAPE_MOTOR

    Ready:
    ; No interrupts but the timer's.
    mov  @CALLER_LENGTH(R13), R5
    ai   R5, 63
    srl  R5, 6
    mov  @CALLER_PLACE(R13), R0
    clr  @TapeFlag
    sbz  TIMER_BIT
    sbz  1
    sbz  2
    sbz  12
    sbo  TAPE_MOTOR
    sbo  3
    ldcr R3, 15
    b    *R10
.endproc

;; Writes a byte to the cassette. The level changes where each bit starts, and once more in the middle of a 1.
;;
;; In: R4 = the byte, in the high half; R8 = the instruction that sets the output's level
;; Uses: R4, R6, R8, R10
.proc WriteTapeByte
    li   R6, 8
    mov  R11, R10

    NextBit:
    bl   @WaitForTimer
    x    R8
    xor  @OutputSwitch, R8              ; $0300
    bl   @WaitForTimer
    sla  R4, 1
    jnc  Zero
    x    R8
    xor  @OutputSwitch, R8              ; $0300

    Zero:
    dec  R6
    jne  NextBit
    b    *R10
.endproc

;; The bits that make `sbo` of `sbz`.
OutputSwitch:
    .dbyt $0300

;; Waits for the timer, and lets it run again.
.proc WaitForTimer
    tb   15
    jne  WaitForTimer
    sbz  TIMER_BIT
    sbo  3
    sbo  TIMER_BIT
    b    *R11
.endproc

;; The workspace and address of <LoadTape>.
TapeLoadVector:
    .dbyt TapeWs
    .dbyt LoadTape

;; Reads a block of memory from the cassette.
;;
;; In: R13 = the caller's workspace, with the length in R2 and the address in R3
;; Out: R0 = the result, 0 for a good block
.proc LoadTape
    clr  R1
    li   R2, PlayPrompt
    li   R3, TAPE_READ_TIMER
    bl   @SetUpTape

    ; R0 is 0 until the tape's start is found.
    clr  R0

    FindRecord:
    li   R8, 30000

    Tries:
    li   R6, Again
    movb @Tries+1, R1                   ; $06

    AgainWithTimer:
    li   R3, TAPE_READ_TIMER

    Again:
    ; A run of zeros: 48 of them for a record, and 96 for the tape's start.
    dec  R8
    jne  Zeros
    b    @EndTape

    Zeros:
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

    ; The time of eight bits gives the timer five eighths of a bit.
    li   R9, $7FFF

    Bits:
    li   R2, 8
    ldcr R9, 15
    sbz  TIMER_BIT
    sbo  3

    WaitForChange:
    bl   @TestTapeLevel
    jmp  CountChange
    jmp  WaitForChange

    CountChange:
    dec  R2
    jne  WaitForChange
    sbo  TIMER_BIT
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
    ; The mark is eight ones.
    bl   @ReadTapeBit
    jmp  FindMark
    li   R2, 7

    NextOne:
    bl   @ReadTapeBit
    jmp  AgainWithTimer
    dec  R2
    jne  NextOne
    li   R6, BadRecord

    ; The number of records comes twice, and can't be more than the block has room for.
    mov  R0, R0
    jne  ReadRecord
    inc  R0
    movb @Bits+3, R1                    ; $08
    clr  R7
    bl   @ReadTapeByte
    c    R5, R4
    jl   EndTape
    mov  R4, R5
    neg  R7
    bl   @ReadTapeByte
    jne  EndTape
    jmp  FindRecord

    ReadRecord:
    ; A record, to the tape's buffer.
    li   R0, TapeBuffer
    li   R2, 64
    clr  R7
    movb @ReadFailed, R1                ; $0E

    NextByte:
    bl   @ReadTapeByte
    swpb R4
    movb R4, *R0+
    dec  R2
    jne  NextByte

    ; The data's sum, then its check byte.
    andi R7, $FF
    neg  R7
    bl   @ReadTapeByte
    jeq  GoodRecord

    BadRecord:
    ; The second copy, which a negative R5 says it reads, is the last chance.
    mov  R5, R5
    jlt  EndTape
    neg  R5
    a    R2, R0
    ai   R0, -64
    jmp  FindRecord

    GoodRecord:
    ; The second copy of a good record goes by.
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
    ; To its place, but no more than the program asked for: 64 bytes or what is left.
    abs  R5
    li   R0, TapeBuffer
    mov  @CALLER_LENGTH(R13), R7
    jeq  Whole
    ci   R7, 64
    jlt  Copy

    Whole:
    li   R7, 64

    Copy:
    s    R7, @CALLER_LENGTH(R13)
    mov  @CALLER_PLACE(R13), R8

    ; The place may be in VDP RAM: bit 14 of the control word of the unit's operation.
    a    R7, @CALLER_PLACE(R13)
    mov  @CALLER_CALL(R13), R6
    mov  @Unit::CONTROL(R6), R6
    sla  R6, 1
    jlt  ToVideo

    NextCopy:
    movb *R0+, *R8+
    dec  R7
    jne  NextCopy
    jmp  Count

    ToVideo:
    vdpWriteWith TapeWs, TapeWs + 16, TapeWs + 14

    Count:
    dec  R5
    jeq  Good
    b    @FindRecord

    Good:
    sb   R1, R1
.endproc

;; Ends the cassette's routines: the motor and the timer off, and the other interrupts on again.
;;
;; In: R1 = the result, in the high byte
;; Out: R0 = the result
.proc EndTape
    swpb R1
    sb   R1, R1
    mov  R1, R0
    sbz  3
    sbz  TAPE_MOTOR
    sbo  12
    sbo  1
    sbo  2
    sbz  TIMER_BIT
    rtwp
.endproc

;; The bit of R1 for the level of the tape's input.
TapeLevel:
    .dbyt 2

;; The result of a block that can't be read.
ReadFailed:
    .byte $0E, 0

;; Reads a bit from the cassette, and sets the timer for the next one. When none comes in time, it goes on at the
;; address in R6.
;;
;; In: R3 = the timer's value; R6 = where to go on without a bit
;; Out: R1 = the level, in <TapeLevel>; R10 = the return address, one instruction further for a 1
;; Uses: R11
;; Entry: WaitForLevel = waits for the change of the level that ends the bit; R10 is the return address
.proc ReadTapeBit
    mov  R11, R10
    bl   @WaitForTimer
    bl   @TestTapeLevel
    inct R10

    WaitForLevel:
    czc  @TapeLevel, R1                 ; $0002
    jeq  WaitForHigh

    WaitForLow:
    tb   15
    jeq  TimedOut
    tb   27
    jeq  WaitForLow
    jmp  Changed

    WaitForHigh:
    tb   15
    jeq  TimedOut
    tb   27
    jne  WaitForHigh

    Changed:
    ldcr R3, 15
    sbz  TIMER_BIT
    sbo  3
    sbo  TIMER_BIT
    xor  @TapeLevel, R1                 ; $0002
    b    *R10

    TimedOut:
    sbz  TIMER_BIT
    sbo  3
    b    *R6
.endproc

;; Reads a byte from the cassette.
;;
;; In: R3 = the timer's value; R6 = where to go on without a bit; R7 = the sum of the bytes
;; Out: R4 = the byte; R7 = the sum with it; zero = set for a sum of 0
;; Uses: R8, R9, R10
.proc ReadTapeByte
    li   R8, 8
    clr  R4
    mov  R11, R9

    NextBit:
    sla  R4, 1
    bl   @ReadTapeBit
    jmp  Zero
    inc  R4

    Zero:
    dec  R8
    jne  NextBit
    a    R4, R7
    b    *R9
.endproc

;; Tests whether the tape's level changed.
;;
;; In: R1 = the last level, in <TapeLevel>
;; Out: R1 = the level; R11 = one instruction further if it is the same
.proc TestTapeLevel
    tb   27
    jeq  High
    czc  @TapeLevel, R1                 ; $0002
    jeq  Same

    IsNew:
    xor  @TapeLevel, R1                 ; $0002
    b    *R11

    High:
    czc  @TapeLevel, R1                 ; $0002
    jeq  IsNew

    Same:
    inct R11
    b    *R11
.endproc

;; What <TapePrompt> shows.
RewindPrompt:
    .byte "* REWIND TAPE "

PlayPrompt:
    .byte "* SET TO PLAY "

RecordPrompt:
    .byte "*SET TO RECORD"

KeyPrompt:
    .byte "-> PRESS A KEY *"

Asterisks:
    .byte "******************************"

;; RELOCSEG, the KERNEL's procedure 4: puts the addresses in a segment's machine code right. A segment has lists of the
;; words to change, from the end of its code down. A list has its kind, for kind 2 a segment's number, how many words it
;; has, and their offsets. The kinds are:
;;
;; - 1: relative to the segment.
;; - 2: relative to the global data of a segment.
;; - 3: relative to the interpreter, which is <RamStackTop>.
;; - 0: the end.
;;
;; The stack has whether to change the addresses in lists 2 and 3, the segment's E_Rec, the distance for list 1, and the
;; segment's address.
.proc Relocate
    mov  *R10+, R5

    ; The flag goes to the sign.
    src  R5, 1
    mov  *R10+, R1
    mov  @2(R1), R6
    mov  *R10+, R7
    mov  *R10+, R1
    mov  @2(R1), R3
    jeq  End
    sla  R3, 1
    a    R1, R3

    NextList:
    clr  R4
    movb *R3, @R4Low
    dect R3
    ci   R4, 3
    jgt  Bad
    sla  R4, 1
    mov  @ListKinds(R4), R4
    b    *R4

    ListKinds:
    .dbyt End, InThis, InData, InInterpreter

    End:
    b    *R12

    InThis:
    mov  R7, R2
    jmp  List

    InData:
    movb @3(R3), R4
    srl  R4, 7
    a    R6, R4
    mov  *R4, R4
    mov  *R4, R2
    jmp  IfAll

    InInterpreter:
    li   R2, RamStackTop

    IfAll:
    mov  R5, R5
    jlt  List
    mov  *R3, R0
    dect R3
    sla  R0, 1
    s    R0, R3
    jmp  NextList

    List:
    mov  *R3, R0
    jmp  Check

    NextPlace:
    dect R3
    mov  *R3, R4
    a    R1, R4
    a    R2, *R4
    dec  R0

    Check:
    jgt  NextPlace
    dect R3
    jmp  NextList

    Bad:
    ; Another kind.
    b    @BadRelocation
.endproc

LastZeros:
    .res 46

    ; What the start copies to the memory expansion.
    copiedTo $2000

;; The code of the start, in the memory that later has the 80 columns of the console: its header, for
;; <StartCard::LoadCode>, is its address and the one after its end.
StartPart:
    .dbyt StartPart, StartPartEnd

;; Starts the p-System: loads the part that stays in the memory, sets the console and the units up, and builds what the
;; p-machine needs to run the operating system from the GROMs.
;;
;; In: R4 = the GROMs' port for addresses
.proc StartSystem
    mov  R11, @StartReturn
    bl   @StartCard::LoadCode
    mov  @RamStackTop, R10
    clr  R15
    li   R1, PoolBottom

    NextVariable:
    clr  *R1+
    ci   R1, MainPart
    jne  NextVariable

    ; The code pool in VDP RAM, up to the top that the others leave.
    li   R1, POOL_START
    mov  R1, @PoolBottom
    li   R1, POOL_END
    mov  R1, @PoolTop

    ; The operating system's segments, and the console's keyboard scan for the characters of Pascal.
    li   R1, SYSTEM_SEGMENTS
    mov  R1, @SystemVector
    li   R0, ScanWords
    li   R1, KeyScanWords
    mov  *R0+, *R1+
    mov  *R0+, *R1+
    mov  *R0+, *R1+
    li   R0, $7C00
    movb R0, @SubroutineStack
    li   R0, $04FF
    mov  R0, @KeyUnit
    lwpi KeyboardWs
    bl   @ScanKeys::ConsoleScan
    lwpi PmeWs

    ; The other cards that have interrupt routines.
    clr  R1
    li   R12, CARD

    NextCard:
    sbz  CARD_BIT
    ai   R12, -CARD_STEP
    ci   R12, FIRST_CARD - CARD_STEP
    jeq  CardsDone
    sbo  CARD_BIT
    cb   @CardMark, @CardRom
    jne  NextCard
    mov  @CardRom + 12, R0
    jeq  NextCard
    mov  R12, @Cards(R1)
    inct R1
    jmp  NextCard

    CardsDone:
    li   R12, CARD
    sbo  CARD_BIT
    li   R1, VdpWriteAddress
    mov  R1, @VdpPort
    dect R10
    mov  @Bits, *R10
    bl   @UnitClear

    ; The next <ResetPicture> has the screen on. The characters' patterns are cleared, and the screen gets blanks.
    mov  @ScreenOnValue, @RegisterValues
    lwpi VdpWs
    clr  R9
    bl   @SetVdpWrite
    li   R2, ' '
    li   R1, $0800

    NextPattern:
    movb R2, @VDP_WRITE_DATA(R10)
    dec  R1
    jgt  NextPattern
    swpb R2
    li   R1, SCREEN_LINES * WINDOW_WIDTH

    NextBlank:
    movb R2, @VDP_WRITE_DATA(R10)
    dec  R1
    jgt  NextBlank
    lwpi PmeWs

    ; The keyboard's tables, and the first PAB, which is for the disks. Clearing the first drive's unit makes
    ; <FindDevice> leave the disk controller's CRU address in the third word of its block, which is at address 0 for
    ; now.
    vdpWrite ScanTables, KeyTablesPlace, KeyTablesPlace - ScanTables
    vdpWrite DiskPab, UnitPabs + 8, DiskPabEnd - DiskPab
    dect R10
    mov  @Bits + 4, *R10                ; $0004
    bl   @UnitClear
    vdpRead ControllerPlace, PmeWs, 2
    mov  @VdpTop, R1
    mov  R0, R0
    jne  NextHeader

    ; Without a disk controller: takes 256 bytes for a sector, and four for a header, from the top of VDP RAM.
    mov  R1, @HeaderTop
    ai   R1, -$FF
    mov  R1, @SectorBuffer
    ai   R1, -4
    vdpWrite HeaderStart+1, PmeWs + 2, 4
    dec  R1
    mov  R1, @VdpTop
    jmp  Pabs

    NextHeader:
    ; The cards that took memory each left a header at its start: $AA, the top before, and the card's CRU address in one
    ; byte. Looks for the disk controller's.
    ci   R1, $3FFF
    jeq  Pabs
    inc  R1
    clr  R4
    vdpRead PmeWs + 2, R2Low, 4
    swpb R2
    cb   R2, @CardMark
    jne  Pabs
    c    R0, R4
    jeq  Found
    mov  R3, R1
    jmp  NextHeader

    Found:
    ; Makes the controller's memory as small as it gets, without buffers for files: moves up what is under it, by a
    ; byte less than R4, and puts the tops in the other cards' headers right.
    mov  R3, R5
    ai   R5, -$011B
    mov  R1, R2
    ai   R2, 3
    mov  R5, R4
    s    R2, R4
    mov  @VdpTop, R7

    NextByte:
    inc  R7
    c    R7, R1
    jeq  Move
    vdpRead PmeWs + 14, R8Low, 3
    mov  R9, R10
    a    R4, R9
    dec  R9
    vdpWrite R8Low, PmeWs + 14, 3
    mov  R10, R7
    jmp  NextByte

    Move:
    mov  R2, R6
    s    @VdpTop, R6
    inc  R6
    mov  @VdpTop, R7
    mov  R7, R1
    a    R4, R7
    mov  R7, R2
    a    R6, R1
    a    R6, R2
    dec  R2
    li   R10, VdpWriteAddress

    NextMove:
    mov  R1, R9
    dec  R1
    bl   @SetVdpWrite::ForRead
    movb @VDP_READ_DATA(R10), R4
    mov  R2, R9
    dec  R2
    bl   @SetVdpWrite
    movb R4, @VDP_WRITE_DATA(R10)
    dec  R6
    jne  NextMove
    dec  R7
    mov  R7, @VdpTop

    Pabs:
    ; The blocks with the PABs under that: the one for the disks, for the units 4, 5 and 9 to 30 at first.
    mov  @VdpTop, R7
    ai   R7, -18
    li   R1, UnitPabs + 8
    mov  R7, *R1+
    mov  R7, *R1
    ai   R1, 8

    NextUnit:
    mov  R7, *R1+
    ci   R1, UnitPabs + 62
    jne  NextUnit
    vdpWrite DiskPab, UnitPabs + 8, DiskPabEnd - DiskPab

    ; The printer's, the remote line's and the thermal printer's. The first two copies have 15 bytes more than the
    ; blocks.
    li   R1, UnitPabs + 12
    ai   R7, -61
    mov  R7, *R1+
    vdpWrite PrinterPab, UnitPabs + 12, 61
    ai   R7, -61
    mov  R7, *R1+
    mov  R7, *R1+
    vdpWrite RemotePab, UnitPabs + 16, 61
    ai   R7, -22
    mov  R7, @UnitPabs + 64
    vdpWrite ThermalPab, UnitPabs + 64, DiskPab - ThermalPab

    ; The code pool ends under the PABs.
    dec  R7
    mov  R7, @PoolTop

    ; If the cartridges' first two volumes start with the same bytes, a GROM answers at all bases, and only the first
    ; base counts.
    li   R10, FirstVolumeCall
    bl   @UnitRead
    mov  @Syscom, R0
    jne  System
    bl   @UnitRead
    mov  @Syscom, R0
    jne  System
    li   R1, TapeBuffer
    li   R2, PrinterLine
    li   R3, 64

    NextPair:
    c    *R1+, *R2+
    jne  System
    dect R3
    jne  NextPair
    li   R1, CodePorts + 8
    li   R2, 15

    NextPort:
    clr  *R1+
    dec  R2
    jne  NextPort

    System:
    ; Reads the segment dictionary of the operating system: the unit, the buffer, the index, the length, the block and
    ; the control word.
    mov  @RamStackTop, R10
    dect R10
    mov  @SystemUnit, *R10
    dect R10
    mov  @DictionaryAddress, *R10
    dect R10
    mov  @Zero, *R10
    dect R10
    mov  @BlockSize, *R10
    dect R10
    mov  @SystemBlock, *R10
    dect R10
    mov  @Zero, *R10
    bl   @UnitRead

    ; For each segment a <Sib> and an <Erec>, from the top of the stack down.
    mov  @DictionaryAddress, R5
    li   R14, MainPartEnd
    li   R4, 2
    mov  @SystemVector, R1

    NextSegment:
    ; The segment's block and its length in words.
    c    @0(R5), @Zero
    jeq  Empty
    ai   R10, -.sizeof(Sib)
    clr  @Sib::BASE(R10)
    clr  @Sib::VIDEO_BASE(R10)
    clr  @Sib::ACTIVITY(R10)
    mov  @Bits, @Sib::LINKS(R10)
    clr  @Sib::RESIDENCY(R10)
    clr  @Sib::NAME(R10)
    clr  @12(R10)
    clr  @14(R10)
    clr  @16(R10)
    mov  @2(R5), @Sib::LENGTH(R10)
    mov  @0(R5), @Sib::BLOCK(R10)
    a    @SystemBlock, @Sib::BLOCK(R10)
    mov  @SystemUnit, @Sib::VOLUME(R10)
    clr  @Sib::DATA_SIZE(R10)
    clr  @Sib::NEXT(R10)
    clr  @Sib::PREVIOUS(R10)
    clr  @Sib::SORT(R10)
    ai   R10, -.sizeof(Erec)
    mov  R14, @Erec::DATA(R10)
    li   R2, SystemVector
    mov  R2, @Erec::VECTOR(R10)
    mov  R10, @Erec::SIB(R10)
    li   R3, .sizeof(Erec)
    a    R3, @Erec::SIB(R10)
    mov  @Bits, @Erec::LINKS(R10)
    clr  @Erec::NEXT(R10)
    mov  R10, @SystemVector(R4)

    Empty:
    inct R5
    inct R5
    inct R4
    dec  R1
    jgt  NextSegment

    ; The KERNEL stays where it is.
    li   R1, SystemVector
    mov  @2(R1), R1                     ; its first segment's E_Rec
    mov  @Erec::SIB(R1), R1
    mov  @MinusOne, @8(R1)

    ; An activation record as the first one, linked to itself.
    ai   R10, -.sizeof(Mscw)
    mov  R10, R9
    mov  R9, @Mscw::STATIC_LINK(R10)
    mov  R9, @Mscw::DYNAMIC_LINK(R10)
    clr  @Mscw::IPC(R10)
    clr  @Mscw::REC(R10)
    clr  @8(R10)
    mov  @Bits + 4, R4                  ; $0004
    mov  R4, @SystemUnit

    ; The interpreter's loop for the GROMs.
    mov  @CodePorts(R4), R13
    mov  @CodePlaces(R4), R15
    mov  @FetchLoops(R4), R1
    li   R2, NEXT_OPCODE
    li   R0, LOOP_WORDS

    NextWord:
    mov  *R1+, *R2+
    dec  R0
    jgt  NextWord

    ; The current segment is the sixteenth, USERPROG, whose program starts the operating system: its address, tables and
    ; first procedure.
    li   R1, SystemVector
    mov  @32(R1), R1
    mov  R1, @CurrentRec
    mov  @Erec::SIB(R1), R3
    mov  R3, @CurrentSib
    mov  @Bits, @NativeOrder
    mov  @Sib::BLOCK(R3), R1
    inct R1
    sla  R1, 1
    a    @VolumePlaces(R4), R1
    bl   @ReadSegmentWord::ReadHeaderWord
    mov  R2, @SegmentBase
    mov  R2, R4
    bl   @SetSegmentTables
    mov  R4, R1
    dect R1
    bl   @ReadSegmentWord::ReadHeaderWord
    sla  R2, 1
    a    @SegmentBase, R2
    inct R2
    mov  R2, R8
    bl   @GoOnReading::SetAddress

    ; The global data of the segment, and in it the address of SYSCOM as the first variable.
    mov  @DictionaryAddress, R1
    mov  @288(R1), R1
    sla  R1, 1
    mov  R14, R3
    mov  R3, @0(R3)
    ai   R3, .sizeof(Mscw)
    li   R4, Syscom
    mov  R4, *R3

    ; The heap starts where the memory expansion's upper part does.
    li   R3, $A000
    li   R1, MainTask
    mov  R3, @4(R1)
    clr  @SystemVector + 52
    clr  @SystemVector + 54
    mov  @Bits, @CurrentProcedure
    b    @ClearScreenImage
.endproc

;; The return address of <StartSystem>.
StartReturn:
    .dbyt $0000

;; The command for the VDP's register 1 with the screen on.
ScreenOnValue:
    .dbyt $81F0

;; Where <FindDevice> has left the disk controller's CRU address in VDP RAM.
ControllerPlace:
    .dbyt 4

;; The header for the memory that the start takes from the top of VDP RAM: $AA, the top before, and 0 for the card.
HeaderStart:
    .byte 0, $AA

HeaderTop:
    .dbyt 0, 0

;; The blocks for the units with files: eight bytes for <FindDevice>, where only the name's length and the list of names
;; are set, 8 for devices and 10 for subprograms. Then the PAB: the operation and the file's type, the buffer, the
;; record's length and the number of its characters, the record's number, the offset, and the device's name after its
;; length.
RemotePab:
    .byte 0, 0, 7, 0, 0, 0, 0, 8
    .byte 0, 0, $3F, 0, 1, 0, 0, 0, 0, PrinterPab - RemotePab - 18
    .byte "RS232/1.BA=300.DA=7.PA=O.EC", 0

PrinterPab:
    .byte 0, 0, 7, 0, 0, 0, 0, 8
    .byte 0, 0, $3F, 0, 1, 0, 0, 0, 0, ThermalPab - PrinterPab - 18
    .byte "RS232/2.BA=9600.DA=7.PA=O.EC"

ThermalPab:
    .byte 0, 0, 2, 0, 0, 0, 0, 8
    .byte 0, 6, $3F, 0, 0, 0, 0, 0, 0, DiskPab - ThermalPab - 18
    .byte "TP.E"

;; The one for the disks calls the controller's subprogram $10, which moves a sector.
DiskPab:
    .byte 0, 0, 1, 0, 0, 0, 0, 10
    .byte 0, 0, $3F, 0, 0, 0, 0, 0, 0, 1, $10

DiskPabEnd:
    .byte 0

;; The parameters for reading 64 bytes of block 2 from the units 15 and 16: the control word, the block, the length, the
;; buffer's index and address, and the unit.
FirstVolumeCall:
    .dbyt 0, 2, 64, 0, TapeBuffer, FIRST_GROM_UNIT + 2
    .dbyt 0, 2, 64, 0, PrinterLine, FIRST_GROM_UNIT + 3

;; The characters for the keys alone, with FCTN and with SHIFT, in rows of ten, for <KeyTables>. The places are those of
;; another keyboard than the TI-99/4A's: where that has SHIFT and FCTN are a blank and a key without a character.
ScanTables:
    .byte "1234567890qwertyuiop"
    .byte " asdfghjkl", $FF, "zxcvbnm.", $0D
    .byte "!@#$%'&*()", $B1, $B2, $8B, $B3, $B4, ">_-+", $22
    .byte " ", 9, 8, $89, $83, $84, "<^/=", $FF, $8F, $8A, 3, $B5, "?:;,", $0D
    .byte "{}", $87, $82, $8E, $8C, $81, $86, "[]QWERTYUIOP"
    .byte " ASDFGHJKL", $FF, "ZXCVBNM", $1B, $0D

;; The address of <KeyTables> in VDP RAM.
KeyTablesPlace:
    .dbyt KEY_TABLES

;; The address of the operating system's segment dictionary in memory: after this part.
DictionaryAddress:
    .dbyt StartPartEnd

;; The address after the start.
StartPartEnd:

    copiedTo $2AA6

;; The part of the memory expansion that stays while the p-System runs: its header, for <StartCard::LoadCode>, is its
;; address and the one after it.
MainPart:
    .dbyt MainPart, MainPartEnd

;; The workspace and the address of <Clock>, for `blwp`.
ClockVector:
    .dbyt ClockWs, Clock

;; <KeyboardVector> again, for <Clock>.
KeyboardVectorToo:
    .dbyt KeyboardWs, ReadKeyboard

;; The current segment's <Sib>.
CurrentSib:
    .dbyt $0000

;; The current segment's <Erec>: the p-machine's register EREC.
CurrentRec:
    .dbyt $0000

;; The first of the tasks that are ready to run: the p-machine's register READYQ.
ReadyQueue:
    .dbyt $0000

;; The current segment's environment vector: the p-machine's register EVEC.
CurrentVector:
    .dbyt SystemVector

;; The running task's <Tib>: the p-machine's register CURTASK.
CurrentTask:
    .dbyt MainTask

;; 1 while <EnterProcedure> gets ready to call machine code.
MachineCode:
    .dbyt $0000

;; The address of the current segment's constants.
ConstantPool:
    .dbyt $0000

;; Their offset in the segment.
ConstantPoolOffset:
    .dbyt $0000

;; The number of the running procedure: the p-machine's register CURPROC.
CurrentProcedure:
    .dbyt $0000

;; The bits from the first element on, for <BuildSubrange>.
FirstBits:
    .dbyt $0000

UnusedTwo:
    .dbyt $0002

;; The index of a name's last character, for <FindSymbol>.
NameEnd:
    .dbyt $0000

UnusedNine:
    .dbyt $0009

;; The address of a p-code that may have a fault, to run it again.
PcodeStart:
    .dbyt $0000

;; 1 for the call of a formal procedure, whose three words come off the stack.
Formal:
    .dbyt $0000

;; The bits up to the last element, for <BuildSubrange>.
LastBits:
    .dbyt $0000

;; The place on the stack after both sets, for <CompareSets>.
SetsEnd:
    .dbyt $0000

;; How many full words there are between the first element's and the last one's, for <BuildSubrange>.
FullWords:
    .dbyt $0000

;; Not 0 when <FindSegment> is only to find a segment, not to set the interpreter for it.
OnlyLook:
    .dbyt $0000

;; 1 if the first and the last element are in one word, for <BuildSubrange>.
InOneWord:
    .dbyt $0000

;; The return address of a unit's routine that machine code calls.
UnitReturn:
    .dbyt $0000

;; The return address of <EnterProcedure>.
EnterReturn:
    .dbyt $0000

;; The address of the record for <FindSymbol>.
SymbolRecord:
    .dbyt $0000

;; The E_Rec for a stack fault's message.
FaultRec:
    .dbyt $0000

;; The current segment's address.
SegmentBase:
    .dbyt $0000

;; The address of the current segment's procedure dictionary.
ProcedureDictionary:
    .dbyt $0000

UnusedZero:
    .dbyt $0000

;; Not 0 for a segment whose words have their high bytes first, as the 9900's.
NativeOrder:
    .dbyt $0000

;; Not 0 when a call goes without a check of the stack: that of the error procedure.
NoStackCheck:
    .dbyt $0000

;; The static link for the call of a procedure.
CallStaticLink:
    .dbyt $0000

;; The address of the text for <FindSymbol>.
TextAddress:
    .dbyt $0000

;; The bytes that a p-code needs on the stack.
StackNeeded:
    .dbyt $0000

;; A word that several p-codes keep something in.
Work:
    .dbyt $0000

;; Another word like <Work>.
WorkToo:
    .dbyt $0000

;; What <ReadSegment> shows when a segment isn't where it should be. It puts the names and the unit's number in.
NotFoundMessage:
    .byte $0D, $0D, "Segment "

SegmentName:
    .byte "________"
    .byte " not found:"
    .byte $0D, "Put volume "

VolumeName:
    .byte "_______"
    .byte " in unit #"

UnitDigits:
    .byte "--"
    .byte $0D, "Press spacebar to continue..."

;; The parameters for clearing the console, writing the message and reading a key, for the stack.
MessageCalls:
    .dbyt CONSOLE_UNIT
    .dbyt 0, 0, MessageCalls - NotFoundMessage, 0, NotFoundMessage, 2
    .dbyt 0, 0, 1, 0, SegmentName, CONSOLE_UNIT

;; The bytes of <MessageCalls>.
MessageCallsSize:
    .dbyt MessageCallsSize - MessageCalls

Ten:
    .dbyt 10

;; SYSCOM, the record that the interpreter shares with the operating system. Its first word is IORESULT, the result of
;; the last operation with a unit.
Syscom:
    .dbyt $0000

;; The number of an execution error that the interpreter found on its own.
ExecutionErrorNumber:
    .dbyt $0000

;; The unit of the system's volume: 14, the card's GROMs, and 4 once <StartSystem> has made the segments' records.
SystemUnit:
    .dbyt FIRST_GROM_UNIT + 1

; SYSCOM's unused word, the last directory, and Fault_Sem.Real_Sem.
BeforeMessage:
    .dbyt 0, 0, 0, 0

;; Fault_Sem.Message_Sem, the semaphore that Faulthandler waits for: its count, and its first task.
FaultSemaphore:
    .dbyt 0, 0

;; Fault_Sem.Message: the task, the segment's E_Rec, the words it needs, and <SEGMENT_FAULT> or <STACK_FAULT>.
FaultMessage:
    .dbyt $0000, $0000, $0000, $0000

;; The first segment in the code pool.
FirstSib:
    .dbyt $0000

;; Whether there is a pool in VDP RAM, 1 here, and words up to the clock.
SyscomRest:
    .dbyt $0001, $0000, $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $0000

;; The low word of the clock, which counts the interrupts since the start.
ClockLow:
    .dbyt $0000

;; The high word of the clock.
ClockHigh:
    .dbyt $0000

;; SYSCOM's CRTCTRL and CRTINFO: the console's control characters, its size, and its keys, until the operating
;; system sets those of the file SYSTEM.MISCINFO.
ScreenControl:
    .byte $00, $00, $00, $00, $82, $00, $99, $98
    .byte $89, $8A, $00, $88, $00, $00, $00, $00
    .byte $00, $18, $00, $50, $8B, $89, $8A, $88

;; The key that throws the output away, until the file sets FCTN with 3.
FlushKey:
    .byte $94

;; The key for the end of a file: CTRL with C.
EndKey:
    .byte $03

;; The key that stops the output, and lets it go on, until the file sets FCTN with 5.
StopKey:
    .byte $93

;; The key that ends the program, until the file sets FCTN with 4.
BreakKey:
    .byte $9B

OtherKeys:
    .byte $3F, $88, $1B, $81, $A0, $00

;; The key for capital letters, until the file sets FCTN with 6.
CapsKey:
    .byte $92

UnusedKeys:
    .byte $00, $00, $00, $00, $50

;; The main task's <Tib>.
MainTask:
    .dbyt 0, $80, 0, 0, 0, 0, 0         ; its priority is 128
    .dbyt $FFFF, 0, 0, 0, 0, 1, 0

;; The numbers of a unit's operations: twice the place of the handler in the unit's table.
ReadOperation:
    .dbyt READ_OPERATION

WriteOperation:
    .dbyt WRITE_OPERATION

ClearOperation:
    .dbyt CLEAR_OPERATION

StatusOperation:
    .dbyt STATUS_OPERATION

;; The last of the user's units, from 128 on: none.
LastUserUnit:
    .dbyt $7F

;; The address of a table with the user's units' handlers, or 0.
UserHandlers:
    .dbyt $0000

;; The address of a table with their blocks, as in <Pab>, or 0.
UserPabs:
    .dbyt $0000

;; The address of a table with their devices, or 0.
UserDevices:
    .dbyt $0000

;; The device of each unit, or 0 for a unit without blocks: 1 to 6 for disk drives, 16 for a volume in VDP RAM, 17 for
;; the card's GROMs, and from 18 on for the GROMs of cartridges.
UnitDevices:
    .byte 0, 0, 0, 0
    .byte 1, 2                          ; units 4 and 5: the first two drives
    .byte 0, 0, 0
    .byte 3, 4, 5, 6                    ; units 9 to 12
    ; Units 13 to 30.
    .repeat 18, Kind
    .byte FIRST_GROM_DEVICE + Kind
.endrepeat
    .byte 0, 0, 0, 0, 0

;; For each unit, the table of its handlers, or 0.
UnitHandlers:
    .dbyt 0, ConsoleHandlers, ConsoleHandlers, 0 ; 1 CONSOLE, 2 SYSTERM
    .dbyt DiskHandlers, DiskHandlers    ; 4 and 5: disks
    .dbyt RemoteHandlers, RemoteHandlers, RemoteHandlers ; 6 PRINTER, 7 REMIN, 8 REMOUT
    .dbyt DiskHandlers, 0, 0, 0, DiskHandlers ; 9 to 13
    .repeat 17
    .dbyt DiskHandlers
.endrepeat
    .dbyt TapeHandlers, PrinterHandlers, 0, 0, 0 ; 31 and 32

;; The handlers for reading, writing, clearing and the status, each address or 0.
ConsoleHandlers:
    .dbyt ConsoleRead, ConsoleWrite, ClearConsole, ConsoleStatus

DiskHandlers:
    .dbyt DiskRead, DiskWrite, DiskClear, DiskStatus

PrinterHandlers:
    .dbyt 0, PrinterWrite, PrinterClear, 0

RemoteHandlers:
    .dbyt RemoteRead, RemoteWrite, RemoteClear, 0

TapeHandlers:
    .dbyt TapeRead, TapeWrite, TapeClear, 0

;; The sound chip's commands for a generator's pitch, for its loudness, and for silence.
ToneCommands:
    .byte $80, $A0, $C0, $E0

LoudnessCommands:
    .byte $90, $B0, $D0, $F0

SilenceCommands:
    .byte $9F, $BF, $DF, $FF

;; The 1 is the number of characters in a PAB, too.
OneByte:
    .byte 1

;; The commands of music, for <PlayVoice>.
MusicCall:
    .byte $C3

UnusedConstants:
    .dbyt $0006, $0064

MusicJump:
    .byte $C0, 0

MusicEnd:
    .byte $80

MusicReturn:
    .byte $81

MusicGoto:
    .byte $C2, 0

MusicCallBy:
    .byte $C1, 0

MusicLoudness:
    .byte $A0, 0

;; The first byte of a card's ROM.
CardMark:
    .byte $AA, 0

;; The bit of a sprite's color that puts it 32 dots to the left.
EarlyClock:
    .dbyt $80

;; The commands for the VDP's registers 1 to 7: the screen's table at $0800, the colors at $0BC0, the characters at
;; $0000, and the sprites at $0C00 with patterns at $0000.
RegisterValues:
    .dbyt $81B0, $8202, $832F, $8400, $8518, $8600, $8717

;; The address of the 24 lines of 80 characters, of which the screen shows a window.
ScreenImage:
    .dbyt SCREEN_IMAGE

CursorRow:
    .dbyt $0000

Column:
    .dbyt $0000

;; The cursor's address in the 80 columns.
CursorAddress:
    .dbyt SCREEN_IMAGE

;; The characters in a line of the window.
WindowWidth:
    .dbyt WINDOW_WIDTH

ScreenLines:
    .dbyt 24

;; The window: 0 for the one at the first column, and one more for each half of its width.
WindowNumber:
    .dbyt $0000

;; The bytes that move when the screen scrolls.
ScrollSize:
    .dbyt 23 * SCREEN_WIDTH

TapeBufferSize:
    .dbyt 64

;; The scans until a key that is down repeats.
RepeatTicks:
    .dbyt 8

;; The interrupts between two scans of the keyboard.
KeyInterval:
    .dbyt 6

;; The interrupts until the next scan.
KeyTicks:
    .dbyt 6

UnusedNumber:
    .dbyt $0002

;; The result for an error that a device's routine reports.
DeviceError:
    .dbyt 4

;; The result for a unit or device that isn't there.
NoUnitError:
    .dbyt 9

UnusedEight:
    .dbyt $0008

;; Where the data of a GROM ends: its last two bytes are a checksum.
GromEnd:
    .dbyt $17FE

;; The bytes from there to the next GROM.
GromHole:
    .dbyt $0802

;; The address of the second part of a block from a GROM, or 0 for the first part.
GromPlace:
    .dbyt $0000

;; The first byte of a volume in VDP RAM or a GROM.
VolumeMark:
    .byte $FA, 0

;; The bytes of a disk's sector.
SectorSize:
    .dbyt $100

;; The bytes of a block in VDP RAM.
VideoPartSize:
    .dbyt $200

;; The address in VDP RAM of the buffer for a sector or a record.
SectorBuffer:
    .dbyt $3F00

UnusedBuffer:
    .dbyt $1100

;; The disk controller's errors, and the results for them.
DiskErrors:
    .byte 6, 9, 7, $11, $34, $10

PrinterLineAddress:
    .dbyt PrinterLine

;; The PAB's operations to write and to read a record.
PabWrite:
    .dbyt $0300

PabRead:
    .dbyt $0200

;; For each kind of memory with p-code, the port it is read from: 0 for the memory expansion, then VDP RAM, the card's
;; GROMs, and the GROMs of cartridges, each of their bases at its own ports, but for the last one, which is base 4
;; again.
CodePorts:
    .dbyt 0, VdpReadData, CardGromPort
    .repeat 15, Base
    .dbyt $9800 + 4 * Base
.endrepeat
    .dbyt $9810

;; For each kind of memory, what R15 has for it.
CodePlaces:
    .dbyt 0, $FFFF
    .repeat 17
    .dbyt 1
.endrepeat

;; For each kind of memory, the loop that runs p-code from there.
FetchLoops:
    .dbyt MemoryLoop
    .repeat 18
    .dbyt PortLoop
.endrepeat

;; For each kind of memory, the address of its volume.
VolumePlaces:
    .dbyt 0, 0, 0
    .repeat 16
    .dbyt $6000
.endrepeat

;; The words with only the bit 0 to 15 set.
Bits:
    .repeat 16, Bit
    .dbyt 1 << Bit
.endrepeat

;; The handler of each p-code.
OpcodeTable:
    ; 0 to 31
    .repeat 32
    .dbyt LoadShortConstant
.endrepeat
    ; 32 to 47
    .repeat 16
    .dbyt LoadShortLocal
.endrepeat
    ; 48 to 63
    .repeat 16
    .dbyt LoadShortGlobal
.endrepeat
    ; 64 to 95
    .repeat 32
    .dbyt NoOpcode
.endrepeat
    ; 96 to 103
    .repeat 8
    .dbyt ShortLocalAddress
.endrepeat
    ; 104 to 111
    .repeat 8
    .dbyt StoreShortLocal
.endrepeat
    .dbyt CallKernel                    ; 112
    ; 113 to 119
    .repeat 7
    .dbyt CallSegment
.endrepeat
    ; 120 to 127
    .repeat 8
    .dbyt LoadShortIndexed
.endrepeat
    .dbyt LoadConstantByte              ; 128
    .dbyt LoadConstantWord              ; 129
    .dbyt ConstantOffset                ; 130
    .dbyt LoadConstants                 ; 131
    .dbyt LocalAddress                  ; 132
    .dbyt LoadGlobal                    ; 133
    .dbyt GlobalAddress                 ; 134
    .dbyt LoadLocal                     ; 135
    .dbyt IntermediateAddress           ; 136
    .dbyt LoadIntermediate              ; 137
    .dbyt Jump                          ; 138
    .dbyt JumpLong                      ; 139
    .dbyt MultiplyIntegers              ; 140
    .dbyt DivideIntegers                ; 141
    .dbyt StoreMultiple                 ; 142
    .dbyt ModuloIntegers                ; 143
    .dbyt CallLocal                     ; 144
    .dbyt CallGlobal                    ; 145
    .dbyt CallIntermediate              ; 146
    .dbyt CallExternalLocal             ; 147
    .dbyt CallExternalGlobal            ; 148
    .dbyt CallExternalIntermediate      ; 149
    .dbyt ReturnFromProcedure           ; 150
    .dbyt CallFormal                    ; 151
    .dbyt LoadNil                       ; 152
    .dbyt LoadStaticLink                ; 153
    .dbyt LoadExternal                  ; 154
    .dbyt ExternalAddress               ; 155
    .dbyt NoOperation                   ; 156
    .dbyt LoadRegister                  ; 157
    .dbyt BreakPoint                    ; 158
    .dbyt BooleanNot                    ; 159
    .dbyt LogicalOr                     ; 160
    .dbyt LogicalAnd                    ; 161
    .dbyt AddIntegers                   ; 162
    .dbyt SubtractIntegers              ; 163
    .dbyt StoreLocal                    ; 164
    .dbyt StoreGlobal                   ; 165
    .dbyt StoreIntermediate             ; 166
    .dbyt LoadByte                      ; 167
    .dbyt EnterNative                   ; 168
    .dbyt SkipNativeInformation         ; 169
    .dbyt NoOpcode                      ; 170
    .dbyt CopyArrayParameter            ; 171
    .dbyt CopyStringParameter           ; 172
    .dbyt LoadOneOut                    ; 173
    .dbyt LoadTwoOut                    ; 174
    .dbyt NoOpcode                      ; 175
    ; 176 to 181
    .repeat 6
    .dbyt CompareWords
.endrepeat
    .dbyt CompareSets, CompareSets, CompareSets ; 182 to 184
    .dbyt CompareBytes, CompareBytes, CompareBytes ; 185 to 187
    .dbyt BuildSubrange                 ; 188
    .dbyt Swap                          ; 189
    .dbyt TruncateReal                  ; 190
    .dbyt RoundReal                     ; 191
    .dbyt AddReals                      ; 192
    .dbyt SubtractReals                 ; 193
    .dbyt MultiplyReals                 ; 194
    .dbyt DivideReals                   ; 195
    .dbyt StoreIndirect                 ; 196
    .dbyt Move                          ; 197
    .dbyt DuplicateReal                 ; 198
    .dbyt AdjustSet                     ; 199
    .dbyt StoreByte                     ; 200
    .dbyt LoadPacked                    ; 201
    .dbyt StorePacked                   ; 202
    .dbyt CheckRange                    ; 203
    .dbyt FloatInteger                  ; 204
    .dbyt CompareReals, CompareReals, CompareReals ; 205 to 207
    .dbyt LoadMultiple                  ; 208
    .dbyt StoreRegister                 ; 209
    .dbyt JumpIfNotEqual                ; 210
    .dbyt JumpIfEqual                   ; 211
    .dbyt JumpIfFalse                   ; 212
    .dbyt JumpLongIfFalse               ; 213
    .dbyt CaseJump                      ; 214
    .dbyt IndexArray                    ; 215
    .dbyt IndexPacked                   ; 216
    .dbyt StoreExternal                 ; 217
    .dbyt InSet                         ; 218
    .dbyt Union                         ; 219
    .dbyt Intersection                  ; 220
    .dbyt Difference                    ; 221
    .dbyt Signal                        ; 222
    .dbyt Wait                          ; 223
    .dbyt AbsoluteInteger               ; 224
    .dbyt NegateInteger                 ; 225
    .dbyt Duplicate                     ; 226
    .dbyt AbsoluteReal                  ; 227
    .dbyt NegateReal                    ; 228
    .dbyt LogicalNot                    ; 229
    .dbyt LoadIndexed                   ; 230
    .dbyt Increment                     ; 231
    .dbyt CompareStrings, CompareStrings, CompareStrings ; 232 to 234
    .dbyt AssignString                  ; 235
    .dbyt CheckStringIndex              ; 236
    .dbyt IncrementInteger              ; 237
    .dbyt DecrementInteger              ; 238
    .dbyt CallOneOut                    ; 239
    .dbyt CallTwoOut                    ; 240
    .dbyt JumpIfTrue                    ; 241
    .dbyt LoadRealConstant              ; 242
    .dbyt LoadReal                      ; 243
    .dbyt StoreReal                     ; 244
    .dbyt NoRealOperation, NoRealOperation ; 245 to 246
    ; 247 to 254
    .repeat 8
    .dbyt NoOpcode
.endrepeat
    .dbyt NoOperation                   ; 255

;; The interpreter's own routines for procedures of the KERNEL, by number, or 0 for the procedure in the operating
;; system.
IntrinsicTable:
    .dbyt 0, 0, 0                       ; 1 to 3
    .dbyt RelocateIntrinsic             ; 4 RELOCSEG
    .dbyt 0, 0, 0, 0, 0, 0, 0, 0, 0, 0  ; 5 to 14
    .dbyt MoveLeft                      ; 15 MOVELEFT
    .dbyt MoveRight                     ; 16 MOVERIGHT
    .dbyt 0                             ; 17
    .dbyt ReadIntrinsic                 ; 18 UNITREAD
    .dbyt WriteIntrinsic                ; 19 UNITWRITE
    .dbyt ReadTime                      ; 20 TIME
    .dbyt FillBytes                     ; 21 FILLCHAR
    .dbyt Scan                          ; 22 SCAN
    .dbyt CheckResult                   ; 23 IOCHECK
    .dbyt LoadSegment                   ; 24
    .dbyt PoolRoom                      ; 25
    .dbyt LeaveSystem                   ; 26
    .dbyt ResetIntrinsic                ; 27
    .dbyt 0                             ; 28
    .dbyt Attach                        ; 29 ATTACH
    .dbyt ReadResult                    ; 30 IORESULT
    .dbyt UnitBusy                      ; 31 UNITBUSY
    .dbyt PowerOfTen                    ; 32 POWEROFTEN
    .dbyt UnitWait                      ; 33 UNITWAIT
    .dbyt ClearIntrinsic                ; 34 UNITCLEAR
    .dbyt HaltProgram                   ; 35
    .dbyt StatusIntrinsic               ; 36 UNITSTATUS
    .dbyt FindSymbol                    ; 37 IDSEARCH
    .dbyt FindInTree                    ; 38 TREESEARCH

;; The KERNEL's procedure 26: turns the card off, and the console starts anew.
.proc LeaveSystem
    li   R12, CARD
    sbz  CARD_BIT
    clr  R12

    ; The console's interrupts stay off until it has set its vectors.
    sbo  TIMER_BIT
    sbz  15
    sbz  TIMER_BIT
    clr  @UnitWs + 2
    clr  @UnitWs + 4
    blwp @0
.endproc

;; The KERNEL's procedure 27: puts the sound chip and the video chip as they were at the start, by <ResetPicture>.
.proc ResetIntrinsic
    bl   @SecondBank
    bl   @ResetPicture
    bl   @FirstBank
    b    *R12
.endproc

;; For each letter, the first of the reserved words that start with it, and how many there are.
WordTable:
    .dbyt WordAnd, 2                    ; A
    .dbyt WordBegin, 1                  ; B
    .dbyt WordCase, 2                   ; C
    .dbyt WordDefiniti, 4               ; D
    .dbyt WordElse, 3                   ; E
    .dbyt WordFor, 4                    ; F
    .dbyt GotoWord, 1                   ; G
    .dbyt NoWord, 1                     ; H
    .dbyt WordIf, 4                     ; I
    .dbyt NoWord, 1                     ; J
    .dbyt NoWord, 1                     ; K
    .dbyt WordLabel, 1                  ; L
    .dbyt WordMod, 1                    ; M
    .dbyt WordNot, 1                    ; N
    .dbyt WordOf, 2                     ; O
    .dbyt WordPacked, 4                 ; P
    .dbyt NoWord, 1                     ; Q
    .dbyt WordRecord, 2                 ; R
    .dbyt WordSeparate, 3               ; S
    .dbyt WordThen, 3                   ; T
    .dbyt WordUnit, 3                   ; U
    .dbyt WordVar, 1                    ; V
    .dbyt WordWhile, 2                  ; W
    .dbyt NoWord, 1                     ; X
    .dbyt NoWord, 1                     ; Y
    .dbyt NoWord, 1                     ; Z

;; The word for the letters that have none.
NoWord:
    .byte "@@@@@@@@", 0, 15

;; The reserved words: eight characters, the number of the symbol for the compiler, and its number as an operator, 15
;; for none.
WordAnd:
    .byte "AND     ", 39, 2
    .byte "ARRAY   ", 44, 15

WordBegin:
    .byte "BEGIN   ", 19, 15

WordCase:
    .byte "CASE    ", 21, 15
    .byte "CONST   ", 28, 15

WordDefiniti:
    .byte "DEFINITI", 0, 15
    .byte "DIV     ", 39, 3
    .byte "DO      ", 6, 15
    .byte "DOWNTO  ", 8, 15

WordElse:
    .byte "ELSE    ", 13, 15
    .byte "END     ", 9, 15
    .byte "EXTERNAL", 53, 15

WordFor:
    .byte "FOR     ", 24, 15
    .byte "FILE    ", 46, 15
    .byte "FORWARD ", 34, 15
    .byte "FUNCTION", 32, 15

GotoWord:
    .byte "GOTO    ", 26, 15

WordIf:
    .byte "IF      ", 20, 15
    .byte "IMPLEMEN", 52, 15
    .byte "IN      ", 41, 14
    .byte "INTERFAC", 51, 15

WordLabel:
    .byte "LABEL   ", 27, 15

WordMod:
    .byte "MOD     ", 39, 4

WordNot:
    .byte "NOT     ", 38, 15

WordOf:
    .byte "OF      ", 11, 15
    .byte "OR      ", 40, 7

WordPacked:
    .byte "PACKED  ", 43, 15
    .byte "PROCEDUR", 31, 15
    .byte "PROCESS ", 56, 15
    .byte "PROGRAM ", 33, 15

WordRecord:
    .byte "RECORD  ", 45, 15
    .byte "REPEAT  ", 22, 15

WordSeparate:
    .byte "SEPARATE", 54, 15
    .byte "SET     ", 42, 15
    .byte "SEGMENT ", 33, 15

WordThen:
    .byte "THEN    ", 12, 15
    .byte "TO      ", 7, 15
    .byte "TYPE    ", 29, 15

WordUnit:
    .byte "UNIT    ", 50, 15
    .byte "UNTIL   ", 10, 15
    .byte "USES    ", 49, 15

WordVar:
    .byte "VAR     ", 30, 15

WordWhile:
    .byte "WHILE   ", 23, 15
    .byte "WITH    ", 25, 15

;; The heart of the interpreter for p-code in VDP RAM or a GROM, which <FindSegment> puts in the scratchpad at
;; <NEXT_OPCODE>: it takes the next p-code and goes to its handler's fetch routine, which gets the operands and goes to
;; the handler.
;;
;; In: R8 = the p-code's address; R13 = the port that has the next byte
;; Out: R1 = the p-code, twice; R2 = the handler; R3, R4, R5 = the operands, the last one in R3
;; Entry: TwoBytes = <TAKE_TWO_BYTES>; OneByte = <TAKE_BYTE>; TwoBytesBig = <TAKE_TWO_BYTES_BIG>;
;; ByteBig = <TAKE_BYTE_BIG>; Big = <TAKE_BIG>, for an operand of one byte up to 127, or two bytes
.proc PortLoop
    inc  R8
    movb *R13, R1
    srl  R1, 7
    mov  @OpcodeTable(R1), R2
    mov  *R2+, R0
    b    *R0

    TwoBytes:
    inc  R8
    clr  R4
    movb *R13, @R4Low

    OneByte:
    inc  R8
    clr  R3
    movb *R13, @R3Low

    Run:
    b    *R2

    TwoBytesBig:
    inc  R8
    clr  R5
    movb *R13, @R5Low

    ByteBig:
    inc  R8
    clr  R4
    movb *R13, @R4Low

    Big:
    clr  R3
    movb *R13, R3
    jlt  Long
    swpb R3
    inc  R8
    b    *R2

    Long:
    andi R3, $7F00
    movb *R13, @R3Low
    inct R8
    b    *R2
.endproc

;; As <PortLoop>, for p-code in the memory expansion. The `nop` keep the routines where they are in the other loop.
.proc MemoryLoop
    movb *R8+, R1
    srl  R1, 7
    mov  @OpcodeTable(R1), R2
    mov  *R2+, R0
    b    *R0
    nop

    TwoBytes:
    clr  R4
    movb *R8+, @R4Low
    nop

    OneByte:
    clr  R3
    movb *R8+, @R3Low
    b    *R2
    nop

    TwoBytesBig:
    clr  R5
    movb *R8+, @R5Low
    nop

    ByteBig:
    clr  R4
    movb *R8+, @R4Low
    nop

    Big:
    clr  R3
    movb *R8+, R3
    jlt  Long
    swpb R3
    b    *R2

    Long:
    andi R3, $7F00
    movb *R8+, @R3Low
    b    *R2
.endproc

;; The interrupt routine, for the VDP's 60 interrupts a second: it counts the time, turns the screen off after a long
;; time without a key, runs the other cards' interrupt routines, moves the sprites, plays the music and scans the
;; keyboard.
.proc Clock
    sbo  2
    movb @VdpStatusPort, @VdpStatus
    inc  @ClockLow
    jnc  Counted
    inc  @ClockHigh

    Counted:
    ; The screen goes off after 32,768 interrupts, about nine minutes.
    inct @BlankTicks
    jne  StillOn
    szc  @Bits + 12, @VdpRegisters      ; $0040
    mov  @VdpRegisters, R9
    mov  @VdpPort, R10
    bl   @SetVdpWrite::ForRead

    StillOn:
    ; The other cards' routines, for an interrupt of theirs.
    clr  R12
    tb   PERIPHERAL_INTERRUPT
    jeq  NoCard
    sbo  1

    ; This card is off while another one is on.
    li   R12, CARD
    sbz  CARD_BIT
    clr  @CardIndex

    NextCard:
    li   R2, Cards
    a    @CardIndex, R2
    mov  *R2, R12
    jeq  CardsDone
    inct @CardIndex
    sbo  CARD_BIT
    mov  @CardRom + 12, R2

    NextRoutine:
    mov  R2, R0
    mov  @2(R2), R2
    bl   *R2
    mov  *R0, R2
    jne  NextRoutine
    sbz  CARD_BIT
    jmp  NextCard

    CardsDone:
    li   R12, CARD
    sbo  CARD_BIT

    NoCard:
    bl   @MoveSprites
    clr  R1

    NextVoice:
    bl   @PlayVoice
    inc  R1
    ci   R1, 4
    jne  NextVoice
    dec  @KeyTicks
    jeq  Keyboard
    jmp  Leave

    Keyboard:
    mov  @KeyInterval, @KeyTicks
    blwp @KeyboardVectorToo

    Leave:
    ; The interpreter may have been reading p-code: sets the address again.
    mov  @PmeWs + 22, R11
    lwpi PmeWs
    bl   @GoOnReading::SetAddress
    lwpi ClockWs
    mov  R11, @PmeWs + 22
    rtwp
.endproc

;; Looks for a device's routine, or a subprogram, in the other cards. A list in a card's ROM has for each the next one's
;; address, the routine, and the name after its length.
;;
;; In: R6 = the PAB's address; R8 = the name's length, in the high byte; R10 = where a card's ROM has the list's
;;   address, in the low byte: 8 for devices, 10 for subprograms
;; Out: R7 = the routine, or 0 if there is none; R9 = the card's CRU address; R10 = the same, and in the high byte 1
;;   more for each routine found; the block at Pab = the same, to find it faster the next time
;; Uses: R3, R4, R5, R12
;; Entry: NextCard = goes on with the card after the one in R12
.proc FindDevice
    swpb R10
    srl  R10, 8
    li   R12, FIRST_CARD

    TestCard:
    sbo  CARD_BIT
    li   R3, CardRom
    cb   *R3, @CardMark
    jeq  HasRom

    NextCard:
    sbz  CARD_BIT
    ai   R12, CARD_STEP
    ci   R12, CARD + CARD_STEP
    jne  TestCard
    clr  R7
    clr  R9
    jmp  Store

    HasRom:
    mov  R10, R4
    swpb R4
    srl  R4, 8
    a    R4, R3

    NextName:
    mov  *R3, R3
    jeq  NextCard
    mov  R3, R4
    inct R4
    mov  *R4+, R7
    cb   R8, *R4+
    jne  NextName
    mov  R6, R5
    ai   R5, 10
    li   R9, VdpWriteAddress
    swpb R5
    movb R5, *R9
    swpb R5
    movb R5, *R9
    mov  R8, R5
    srl  R5, 8

    NextCharacter:
    cb   @VDP_READ_DATA(R9), *R4+
    jne  NextName
    dec  R5
    jne  NextCharacter
    sbz  CARD_BIT
    mov  R12, R9
    ai   R10, $0100

    Store:
    li   R12, CARD
    sbo  CARD_BIT
    vdpWrite DeviceWs + 14, Pab, 8
    sbz  CARD_BIT
    b    *R11
.endproc

;; The workspace and address of <CallDevice>.
CallDeviceVector:
    .dbyt DeviceWs, CallDevice

;; Runs another card's device routine or subprogram with the PAB of <Pab>. Its block in VDP RAM starts with the eight
;; bytes of R7 to R10 for <FindDevice>, and then has the PAB.
;;
;; In: DeviceOperation = the operation, in the high byte
;; Out: R0 = the result, 0 for no error
.proc CallDevice
    mov  @Pab, R6
    ai   R6, PAB_START
    vdpRead Pab, DeviceWs + 14, 10

    ; The operation, and the file's type without the last error.
    andi R11, $1F
    a    @DeviceOperation, R11
    vdpWrite DeviceWs + 22, DeviceWs + 12, 2
    li   R12, $1F00
    sbz  CARD_BIT
    mov  R7, R7
    jne  Found
    bl   @FindDevice

    Found:
    mov  R9, R9
    jne  Save
    li   R9, CARD

    Save:
    ; The registers that <CallUnit> returns with are where the other cards have their workspace.
    li   R5, CallReturn
    mov  *R5+, R0
    mov  *R5+, R1
    mov  *R5+, R2

    Run:
    ; What a device's routine expects: the name's length, the address after the name, and the registers of the console's
    ; workspace.
    mov  R8, R5
    srl  R5, 8
    mov  R5, @NameLength
    a    R6, R5
    ai   R5, 10
    mov  R5, @AfterName
    mov  R10, R11
    srl  R11, 8
    mov  R11, @GplWs + 2
    mov  R7, @GplWs + 4
    jeq  NoDevice
    mov  R9, @GplWs + 24
    lwpi GplWs
    sbo  CARD_BIT
    bl   *R2

    ; A routine that isn't the right one after all returns here, and one that did the work after the jump.
    jmp  NotThis
    sbz  CARD_BIT
    lwpi DeviceWs
    li   R5, CallReturn
    mov  R0, *R5+
    mov  R1, *R5+
    mov  R2, *R5+
    clr  R0

    Result:
    li   R12, CARD
    sbo  CARD_BIT
    vdpRead DeviceWs + 12, DeviceWs + 22, 2
    andi R11, $E0
    jeq  Done
    mov  @DeviceError, R0

    Done:
    rtwp

    NoDevice:
    mov  @NoUnitError, R0
    jmp  Result

    NotThis:
    lwpi DeviceWs
    mov  R9, R12
    bl   @FindDevice::NextCard
    jmp  Run
.endproc

;; Reads from a unit, for machine code, by `bl`: the stack has the parameters as for <TransferUnit>.
.proc UnitRead
    mov  @True, @FromInterpreter
    mov  R11, @UnitReturn
.endproc

;; UNITREAD, the KERNEL's procedure 18.
.proc ReadIntrinsic
    mov  @ReadOperation, @UnitCall
    bl   @SecondBank
    b    @TransferUnit
.endproc

;; Writes to a unit, for machine code: the stack has the parameters as for <TransferUnit>.
.proc UnitWrite
    mov  @True, @FromInterpreter
    mov  R11, @UnitReturn
.endproc

;; UNITWRITE, the KERNEL's procedure 19.
.proc WriteIntrinsic
    mov  @WriteOperation, @UnitCall
    bl   @SecondBank
    b    @TransferUnit
.endproc

;; Clears a unit, for machine code: the stack has its number.
.proc UnitClear
    mov  @True, @FromInterpreter
    mov  R11, @UnitReturn
.endproc

;; UNITCLEAR, the KERNEL's procedure 34.
.proc ClearIntrinsic
    bl   @SecondBank
    b    @ClearUnit
.endproc

;; Gets a unit's status, for machine code: the stack has the parameters as for <UnitStatus>.
.proc UnitStatusCall
    mov  @True, @FromInterpreter
    mov  R11, @UnitReturn
.endproc

;; UNITSTATUS, the KERNEL's procedure 36.
.proc StatusIntrinsic
    bl   @SecondBank
    b    @UnitStatus
.endproc

;; UNITBUSY, the KERNEL's function 31: always false, as all operations end before the program goes on.
.proc UnitBusy
    inct R10
    mov  @False, *R10
    b    @GoOnReading::Next
.endproc

;; UNITWAIT, the KERNEL's procedure 33: takes the unit's number off the stack.
.proc UnitWait
    inct R10
    b    @GoOnReading::Next
.endproc

;; Ends a unit's operation: turns the first bank on, and goes to the next p-code or back to the machine code.
.proc EndUnit
    bl   @FirstBank
    bl   @GoOnReading::SetAddress
    c    @FromInterpreter, @True
    jeq  ToMachineCode
    b    *R12

    ToMachineCode:
    clr  @FromInterpreter
    mov  @UnitReturn, R11
    b    *R11
.endproc

;; Turns the ROM's second bank on.
.proc SecondBank
    mov  R12, @SavedLoop
    li   R12, $1F80
    sbo  CARD_BIT
    mov  @SavedLoop, R12
    b    *R11
.endproc

;; Turns the ROM's first bank on.
;; Entry: Restore = <SavedLoop> has R12
.proc FirstBank
    mov  R12, @SavedLoop

    Restore:
    li   R12, $1F80
    sbz  CARD_BIT
    mov  @SavedLoop, R12
    b    *R11
.endproc

;; RELOCSEG, the KERNEL's procedure 4: <Relocate> in the second bank.
.proc RelocateIntrinsic
    bl   @SecondBank
    li   R12, Relocated
    b    @Relocate

    Relocated:
    bl   @FirstBank::Restore
    b    *R12
.endproc

;; The execution error for a list that <Relocate> doesn't know.
.proc BadRelocation
    bl   @FirstBank::Restore
    bl   @ExecutionError
    .dbyt 11
.endproc

;; The end of the start: clears the 80 columns, whose memory the start's code was in, and starts the p-machine.
.proc ClearScreenImage
    mov  @StartReturn, R11
    mov  @ScreenImage, R1
    li   R2, SCREEN_LINES * SCREEN_WIDTH

    NextWord:
    mov  @Blanks, *R1+
    dect R2
    jne  NextWord
    b    *R11
.endproc

;; Only returns.
.proc MainPartReturn
    b    *R11
.endproc

;; The address after the part that stays.
MainPartEnd:
