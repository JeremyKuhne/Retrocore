; rom: $0000-$3FFF sha256=edca8a0beddc281f2c72d74d783356fa670833cbdedda167c544264f1876c85d
; data: $001F-$001F
; data: $0026-$0027
; data: $002B-$002B
; data: $003C-$003F
; data: $0096-$0097
; data: $057A-$057F
; data: $05B4-$05D3
; data: $066D-$06E7
; data: $06F4-$0711
; data: $0727-$0774
; data: $07EC-$07EE
; data: $0880-$0887
; data: $08AC-$0A89
; data: $0A95-$0A9F
; data: $0ABE-$0AC0
; data: $0B2E-$0B3B
; data: $0D93-$0DB2
; data: $104D-$1077
; data: $1091-$1093
; data: $146B-$14CA
; data: $14CF-$14D7
; data: $15A1-$15AF
; data: $15E5-$15E7
; data: $19DF-$19DF
; data: $1A36-$1A38
; data: $1AB3-$1ABC
; data: $1CE5-$1CEC
; data: $1D69-$1E67
; data: $21B2-$21B5
; data: $2364-$236F
; data: $27C5-$2835
; data: $2A92-$2A97
; data: $2AE0-$2B2A
; data: $2B61-$2B68
; data: $2E0D-$2E17
; data: $2F13-$2F1C
; data: $2F53-$2F93
; data: $304F-$3063
; data: $3081-$308F
; data: $30C1-$30D0
; data: $30D5-$30DF
; data: $30FB-$3109
; data: $31A9-$31AD
; data: $31EB-$3209
; data: $321D-$3230
; data: $3257-$328E
; data: $3332-$3336
; data: $3703-$3707
; data: $37FC-$3FFF
; runs: $0391-$0579 at $B900
; label: $0391 Kernel::EnableUpperRomEntry
; label: $0394 Kernel::DisableUpperRomEntry
; label: $0397 Kernel::EnableLowerRomEntry
; label: $039A Kernel::DisableLowerRomEntry
; label: $039D Kernel::RestoreRomsEntry
; label: $03A0 Kernel::SelectRomEntry
; label: $03A3 Kernel::GetRomEntry
; label: $03A6 Kernel::ProbeRomEntry
; label: $03A9 Kernel::DeselectRomEntry
; label: $03AC Kernel::CopyUpEntry
; label: $03AF Kernel::CopyDownEntry
; label: $03B2 Kernel::PollSynchronous
; label: $03CA Kernel::Interrupt
; label: $0401 Kernel::DeviceInterrupt
; label: $040D Kernel::LowJumpHl
; label: $0413 Kernel::LowJump
; label: $0430 Kernel::LowJump::RestoreRoms
; label: $0442 Kernel::FarJumpHl
; label: $044A Kernel::FarCallIndirect
; label: $0450 Kernel::FarCall
; label: $0463 Kernel::FarCall::SelectRom
; label: $04A1 Kernel::SideJumpHl
; label: $04A7 Kernel::SideCall
; label: $04BF Kernel::FirmJump
; label: $04DB Kernel::EnableLowerRom
; label: $04E5 Kernel::DisableLowerRom
; label: $04EF Kernel::EnableUpperRom
; label: $04F9 Kernel::DisableUpperRom
; label: $0503 Kernel::RestoreRoms
; label: $050F Kernel::SelectRom
; label: $0514 Kernel::ProbeRom
; label: $051D Kernel::DeselectRom
; label: $0533 Kernel::GetRom
; label: $0537 Kernel::CopyUp
; label: $053D Kernel::CopyDown
; label: $0543 Kernel::WithRomsOff
; label: $055C Kernel::LoadFromRam
; label: $056D Kernel::LoadFromRamIx
;; The names of the CPC 464's firmware, $0000-$3FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The bit of <Kernel::InterruptFlags> that says that the tickers are to be counted.
TICKER_DUE = 0

;; An event's class: its routine is in the lower ROM or the RAM in the middle.
CLASS_NEAR = 1

;; The bit of a stream's flags for a cursor that the program has switched off.
CURSOR_DISABLED = 1

;; The state of a file that is open and wasn't used yet.
FILE_OPENED = 1

;; An error: a bit came too late to be read, or was to be written too late.
LATE_ERROR = 1

;; The file for reading uses the recorder.
USES_INPUT = 1

;; An error: the checksum is wrong.
CHECKSUM_ERROR = 2

;; The bit of a stream's flags for a cursor that is off while the firmware doesn't wait for a key.
CURSOR_OFF = 2

;; The state of a file that is read or written by characters.
FILE_CHARACTERS = 2

;; The row of the shift and the control key.
SHIFT_ROW = 2

;; The file for writing uses the recorder.
USES_OUTPUT = 2

;; An error: the tape has something else than the memory.
DIFFERENT_ERROR = 3

;; The state of a file that is read or written as a whole.
FILE_DIRECT = 3

;; The bit of a channel's status for a sound that is held.
HELD_BIT = 3

;; The bit of <Kernel::CurrentPriority> that keeps the normal synchronous events waiting.
EVENTS_DISABLED = 5

;; The bit of <Kernel::InterruptFlags> that says that asynchronous events wait.
EVENTS_PENDING = 6

;; The bit of the flags in the scan for a new key in the escape key's row, except TAB: it may be a break.
MAY_BREAK = 6

;; The bit of <Kernel::InterruptFlags> that says that asynchronous events run.
EVENTS_RUNNING = 7

;; The upper ROMs that are looked for: numbers 0 to 7.
ROM_COUNT = 8

;; An error: the file isn't open, or is used in another way.
NOT_OPEN_ERROR = 14

;; A channel's status while it sounds.
SOUNDING = 16

;; The byte before data.
DATA_SYNC = 22

;; The bit for the shift key in an entry of <Keyboard::KeyBuffer>, and in <SHIFT_ROW>.
SHIFT_DOWN = 32

;; The byte before a header.
HEADER_SYNC = 44

;; The entries after them, which leave the upper ROM as it is.
FIRM_JUMP_COUNT = 48

;; The bytes of a channel's variables.
CHANNEL_SIZE = 63

;; An event's class: it goes before all that have only a priority.
CLASS_EXPRESS = 64

;; The bytes of a block's header.
HEADER_SIZE = 64

;; An event's class: it runs from the interrupt, and not when the program looks for it.
CLASS_ASYNCHRONOUS = 128

;; The bit for the control key in an entry of <Keyboard::KeyBuffer>, and in <SHIFT_ROW>.
CONTROL_DOWN = 128

;; The bit of a stream's flags for a display that is off.
DISPLAY_OFF = 128

;; The first of the characters that stand for expansion strings.
FIRST_TOKEN = 128

;; The bit of a control code's byte for one that does nothing while the display is off.
NEEDS_DISPLAY = 128

;; What is added to the exponent of a real number.
REAL_BIAS = 128

;; A character with all dots set, which is recognized as an inverted space.
SOLID_BLOCK = 143

;; The last of the characters that stand for expansion strings.
LAST_TOKEN = 159

;; The entries of the firmware jump block that turn the upper ROM off.
LOW_JUMP_COUNT = 191

;; The count of an event that is disarmed.
DISARMED = 192

;; What the keyboard gives for the escape key after a break.
BREAK_CHARACTER = 239

;; The numbers from this on choose the state of the ROMs instead of an upper ROM: both on, only the upper, only the
;; lower, and none.
ROMS_UPPER_LOWER = 252

;; What <Keyboard::ReturnedCharacter> is without a character.
NO_CHARACTER = 255

;; What a volume envelope's routine gives when the sound is over.
SOUND_IS_OVER = 255

;; The most bytes of a block.
BLOCK_SIZE = 2048

;; What the random numbers are multiplied with, and what is added to them then.
RANDOM_FACTOR = 1812433253

.scope Channel

;; Its bit, which is its tone's in the mixer too.
BIT = 1

;; Its noise's bit in the mixer.
NOISE = 2

.endscope

.scope Event

;; The kicks that wait. A negative number disarms the event: <DISARMED>.
COUNT = 2

.endscope

;; The font.
.scope Font

;; The rows of dots in a character.
ROWS = 8

.endscope

;; The commands of the gate array, at <Port::GATE_ARRAY>.
.scope GateArray

;; Chooses the color register for the border, instead of an ink's.
BORDER = 16

;; Sets the color of the chosen register, in bits 0 to 4.
COLOR = 64

;; Sets the screen's mode in bits 0 and 1, and the ROMs.
MODE_AND_ROMS = 128

.endscope

;; The addresses of the ports. A device answers when one bit of the high byte is 0.
.scope Port

;; The gate array, which gets a command in the high bits of the byte: `GateArray`.
GATE_ARRAY = 32512

;; The 8255's port B: the tape, the printer's state, the links on the board and the frame flyback.
PPI_B = 62720

.endscope

;; The bits of the 8255 and its control words.
.scope Ppi

;; The recorder's motor in port C.
MOTOR = 16

.endscope

;; The printer's port.
.scope Printer

;; Tells the printer that a character is there. The hardware inverts it.
STROBE = 128

.endscope

;; The text pack: eight streams, each with its window, cursor and inks.
.scope Text

;; The control code that prints the shape of the next character, whatever its code is.
CONTROL_GRAPHIC = 1

;; The control code that moves the cursor to a column and a row.
CONTROL_LOCATE = 31

.endscope

;; The kernel: the start, the interrupts and the events, the memory, and the changes of ROM.
.scope Kernel

;; Starts the computer afresh: turns the upper ROM off, chooses mode 1, and goes on with <Machine::Restart>.
;; Also: RESET_ENTRY (SOFT968)
Reset = $00

;; Jumps to a routine in the lower 16K, in the ROM or the RAM: `RST $08` and a word stand in for `JP`.
;;
;; Bits 0 to 13 of the word are the address, a set bit 14 turns the lower ROM off, and a set bit 15 the upper ROM. When
;; the routine returns, the ROMs are as they were.
;;
;; <LowJump> does it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: LOW_JUMP (SOFT968)
Restart08 = $08

;; Jumps to the routine in the lower 16K whose word, as after <Restart08>, is in HL.
;; In: HL = the word
;; Also: KL_LOW_PCHL (SOFT968)
LowJumpHlEntry = $0B

;; Jumps to the address in BC.
;; In: BC = the address
;; Also: PCBC_INSTRUCTION (SOFT968)
JumpBc = $0E

;; Calls a routine in another ROM of the program's own: `RST $10` and a word stand in for `CALL`.
;;
;; Bits 0 to 13 of the word are the address, less $C000, and bits 14 and 15 are added to the foreground ROM's number.
;; <SideCall> does it.
;; Also: SIDE_CALL (SOFT968)
Restart10 = $10

;; Calls the routine whose word, as after <Restart10>, is in HL.
;; In: HL = the word
;; Keeps: IY
;; Also: KL_SIDE_PCHL (SOFT968)
SideJumpHlEntry = $13

;; Jumps to the address in DE.
;; In: DE = the address
;; Also: PCDE_INSTRUCTION (SOFT968)
JumpDe = $16

;; Calls a routine in any ROM or in the RAM: `RST $18` and a word stand in for `CALL`.
;;
;; The word is the address of three bytes: the routine's address, and its ROM's number or how the ROMs are to be, from
;; <ROMS_UPPER_LOWER> on. <FarCall> does it.
;; Also: FAR_CALL (SOFT968)
Restart18 = $18

;; Calls a routine in any ROM or in the RAM.
;; In: HL = the routine; C = its ROM's number, or how the ROMs are to be, from <ROMS_UPPER_LOWER> on
;; Also: KL_FAR_PCHL (SOFT968)
FarJumpHlEntry = $1B

;; Jumps to the address in HL.
;; In: HL = the address
;; Also: PCHL_INSTRUCTION (SOFT968)
JumpHl = $1E

;; Loads A from the RAM at HL, whether the ROMs are on or off: `RST $20` stands in for `LD A,[HL]`. <LoadFromRam> does
;; it.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL, IX, IY
;; Also: RAM_LAM (SOFT968)
Restart20 = $20

;; Calls the routine whose three bytes, as after <Restart18>, are at HL.
;; In: HL = the address of the three bytes
;; Also: KL_FAR_ICALL (SOFT968)
FarCallIndirectEntry = $23

;; Jumps to a routine with the lower ROM on: `RST $28` and a word, the address, stand in for `JP`. <FirmJump> does it.
;; Also: FIRM_JUMP (SOFT968)
Restart28 = $28

;; The end of <Restart30> in the ROM: turns the lower ROM off, by C, and goes on at the next address, $0030, which is in
;; the RAM then.
LeaveRom = $2C

;; The user's restart. In the RAM a program can put a jump here.
;;
;; In the ROM this notes in the RAM how the ROMs were, turns the lower ROM off and goes on in the RAM, at the same
;; address. Until a program puts something there, that is an `RST 0`.
;; Also: USER_RESTART (SOFT968)
Restart30 = $30

;; Where the interrupts come. <Interrupt> takes them.
;; Also: INTERRUPT_ENTRY (SOFT968)
Restart38 = $38

;; Where an interrupt that isn't the gate array's goes, in the RAM: a program that has a device which makes them puts a
;; jump in these five bytes. It is called with the lower ROM off.
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: EXT_INTERRUPT (SOFT968)
ExternalInterrupt = $3B

;; The rest of <Restart30>, past what is copied to the RAM: C gets the bit that turns the lower ROM off.
TurnRomOff = $40

;; Copies the restarts to the RAM at the same addresses, but with an `RST 0` at $0030, and the high kernel to its place
;; at <HIGH_KERNEL>. Then it goes on as <ChokeOff>.
;; Keeps: IX, IY
InitializeHighKernel = $44

;; Clears the kernel's variables: the events, the clock, the external commands and the background ROMs.
;; Out: B = the foreground ROM's number; DE = its entry; C = $FF; zero = set if the number was $FF, for a program in
;;   the RAM with both ROMs off, and then DE = 0, and B = 0, or on a 464 C = 0 and B = $FF
;; Keeps: IX, IY
;; Also: KL_CHOKE_OFF (SOFT968)
ChokeOff = $5C

;; Enters the foreground program, with nearly all of the memory for it, and starts the computer afresh when it returns.
;;
;; The program gets the first and last bytes of the memory that it can use in DE and HL, and in BC the last byte below
;; the stack and the firmware's variables.
;; In: HL = the program's entry, or 0 for the ROM 0; C = its ROM's number
StartForeground = $77

;; Gets the time since the computer was started or the time was set.
;; Out: DE, HL = the time, in 300ths of a second, with the high half in DE
;; Keeps: A, F, BC, IX, IY
;; Also: KL_TIME_PLEASE (SOFT968)
GetTime = $99

;; Sets the time.
;; In: DE, HL = the time, in 300ths of a second, with the high half in DE
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_TIME_SET (SOFT968)
SetTime = $A3

;; The interrupt's work, 300 times a second: counts the time, kicks the events that are due, keeps the sound going, and
;; at every sixth interrupt reads the keyboard.
ScanTimers = $B1

;; Puts an asynchronous event at the end of the queue that <RunPendingEvents> goes through, and says that it is there.
;; In: HL = the block's count, <Event::COUNT>
;; Keeps: BC, IX, IY
AddPendingEvent = $E8

;; Runs the asynchronous events that the interrupt has put in the queue, and counts the tickers, on a stack of its own.
;;
;; Interrupts are on while an event's routine runs, and one that comes in then only adds to the queue: <EVENTS_RUNNING>
;; says so.
;; Keeps: BC, DE, HL, IX, IY
RunPendingEvents = $010A

;; Kicks all the events of a chain of frame flyback or fast ticker blocks.
;; In: HL = the first block
;; Keeps: IX, IY
KickChain = $0153

;; Sets up a frame flyback block and puts it in the chain.
;; In: HL = the block; B = the event's class; C = the routine's ROM; DE = the routine
;; Keeps: BC, IX, IY
;; Also: KL_NEW_FRAME_FLY (SOFT968)
NewFrameFly = $0163

;; Puts a frame flyback block in the chain, unless it is there.
;; In: HL = the block, its event set up
;; Keeps: BC, IX, IY
;; Also: KL_ADD_FRAME_FLY (SOFT968)
AddFrameFly = $016A

;; Takes a frame flyback block out of the chain.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_FRAME_FLY (SOFT968)
DeleteFrameFly = $0170

;; Sets up a fast ticker block and puts it in the chain.
;; In: HL = the block; B = the event's class; C = the routine's ROM; DE = the routine
;; Keeps: BC, IX, IY
;; Also: KL_NEW_FAST_TICKER (SOFT968)
NewFastTicker = $0176

;; Puts a fast ticker block in the chain, unless it is there.
;; In: HL = the block, its event set up
;; Keeps: BC, IX, IY
;; Also: KL_ADD_FAST_TICKER (SOFT968)
AddFastTicker = $017D

;; Takes a fast ticker block out of the chain.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_FAST_TICKER (SOFT968)
DeleteFastTicker = $0183

;; Counts all the tickers down, and kicks the events of those that come to 0. A count of 0 stands still.
;; Keeps: IX, IY
CountTickers = $0189

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; In: HL = the `Ticker`, its event set up; DE = the count, in fiftieths of a second; BC = the count after that one, or
;;   0 for none
;; Keeps: BC, IX, IY
;; Also: KL_ADD_TICKER (SOFT968)
AddTicker = $01B3

;; Takes a ticker out of the chain.
;; In: HL = the `Ticker`
;; Out: carry = set if it was there; DE = the count that was left then
;; Keeps: BC, IX, IY
;; Also: KL_DEL_TICKER (SOFT968)
DeleteTicker = $01C5

;; Sets up an `Event` block, with a count of 0.
;; In: HL = the block; B = the class; C = the routine's ROM; DE = the routine
;; Out: HL = the byte after the block
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_INIT_EVENT (SOFT968)
InitializeEvent = $01D2

;; Kicks an event: runs its routine, or puts it in a queue for later.
;;
;; An asynchronous event's routine is called at once, when this isn't done in an interrupt. In one, an express
;; asynchronous event's routine is called at once too, always as a near one, so it can't be in a ROM, and another waits
;; for the interrupt's end. The 464 doesn't take an express event's kick in an interrupt off the
;; count, so later ones only add to it.
;; A synchronous event waits for <DoSync>. If the event was kicked before and still waits, only its count goes up.
;; In: HL = the block; carry of AF' = set in an interrupt
;; Also: KL_EVENT (SOFT968)
KickEvent = $01E2

;; Runs an asynchronous event's routine once for each kick, with interrupts on.
;; In: HL = the block's count
;; Keeps: HL
RunAsynchronous = $0209

;; Calls an event's routine.
;; In: HL = the block
;; Keeps: IX, IY
;; Also: KL_DO_SYNC (SOFT968)
DoSync = $021A

;; Empties the queue of synchronous events, and lets events of any priority run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_SYNC_RESET (SOFT968)
ResetSync = $0228

;; Puts a synchronous event in the queue, after those of its priority or a higher one.
;; In: HL = the block's count; A = its class, or from <DoneSync> the priority before
;; Keeps: C, IX, IY
AddSync = $022F

;; Takes the first synchronous event out of the queue, if its priority is higher than that of the one that runs.
;; Out: carry = set if there is one; HL = its block; A = the priority before, for <DoneSync>
;; Keeps: BC, IX, IY
;; Also: KL_NEXT_SYNC (SOFT968)
NextSync = $0256

;; Ends a synchronous event after its routine: takes one from its count, and puts it in the queue again if it has more.
;;
;; There it goes by the priority before, not by its own: to the end if that is 0.
;; In: HL = the block; A = the priority before, from <NextSync>
;; Keeps: C, IX, IY
;; Also: KL_DONE_SYNC (SOFT968)
DoneSync = $0277

;; Disarms a synchronous event and takes it out of the queue.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_SYNCHRONOUS (SOFT968)
DeleteSync = $0285

;; Disarms an event: kicks do nothing to it until its count is set to 0.
;; In: HL = the block
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: KL_DISARM_EVENT (SOFT968)
DisarmEvent = $028E

;; Keeps normal synchronous events waiting. Express ones still run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_DISABLE (SOFT968)
DisableEvents = $0295

;; Lets normal synchronous events run again.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_ENABLE (SOFT968)
EnableEvents = $029B

;; Adds external commands, which BASIC has after a `|`, in front of those that are there.
;; In: BC = the table: the address of the names, and a jump for each; HL = four bytes for the kernel's use, not below a
;;   ROM
;; Keeps: A, F, BC, HL, IX, IY
;; Also: KL_LOG_EXT (SOFT968)
LogExtension = $02A1

;; Finds an external command: in the tables of <LogExtension>, and then in the foreground ROMs,
;; from ROM 0 on.
;;
;; A command that is in a foreground ROM starts that program at once.
;; In: HL = the name in the RAM, with bit 7 set in its last character
;; Out: carry = set if it is found; HL = its routine; C = the routine's ROM
;; Keeps: IX, IY
;; Also: KL_FIND_COMMAND (SOFT968)
FindCommand = $02B2

;; Looks for <CommandName> in a table of external commands.
;; In: BC = the table, or for one in a ROM B = 0 and C = the ROM
;; Out: carry = set if it is there; HL = the jump of the command; C = the ROM, or $FF
;; Keeps: IX, IY
SearchTable = $02F4

;; Lets all the background ROMs set themselves up, from the highest number down.
;; In: DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROMs took
;; Keeps: IX
;; Also: KL_ROM_WALK (SOFT968)
WalkRoms = $0329

;; Lets a background ROM set itself up, and adds its commands. Nothing happens if it is another kind of ROM.
;; In: C = the ROM's number, below <ROM_COUNT>; DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROM took
;; Keeps: IX
;; Also: KL_INIT_BACK (SOFT968)
InitializeRom = $0332

;; Looks for a block in a chain.
;; In: HL = the chain's address; DE = the block
;; Out: carry = set if it is there; HL = the address of the address of the block, or of the 0 at the end
;; Keeps: BC, DE, IX, IY
FindInChain = $0363

;; Puts a block at the end of a chain, unless it is there.
;; In: HL = the block; DE = the chain's address
;; Keeps: BC, IX, IY
AddToChain = $0373

;; Takes a block out of a chain.
;; In: HL = the block; DE = the chain's address
;; Out: carry = set if it was there, and then DE = the block + 1; clear if not, and DE = the block
;; Keeps: BC, IX, IY
RemoveFromChain = $0382

;; The high kernel as it is in the ROM.
HighKernelImage = $0391

.endscope

;; The machine pack: the gate array, the video chip, the printer, the sound chip, and the starting of programs.
.scope Machine

;; Starts the computer afresh, from <Kernel::Reset>: sets up the 8255 and the 6845, and then BASIC, or the program in
;; ROM 0.
Restart = $0580

;; The 6845's registers 0 to 15 for the firmware's screen, 40 characters by 25, at 50 frames a second.
Crtc50Hz = $05B4

;; The same at 60 frames a second.
Crtc60Hz = $05C4

;; Starts the program in ROM 0, which is BASIC unless another ROM has that number, after the start-up message.
StartBasic = $05D4

;; Loads a program and starts it. If it can't be loaded, says so and starts the program from before, or the ROM 0
;; if that program was in the RAM with both ROMs off.
;; In: HL = the routine that loads it, which returns with carry = set if it is loaded and HL = its entry
;; Also: MC_BOOT_PROGRAM (SOFT968)
BootProgram = $05DC

;; Starts a program, with the firmware set up afresh.
;; In: HL = the program's entry; C = its ROM's number
;; Also: MC_START_PROGRAM (SOFT968)
StartProgram = $060B

;; Prints the start-up message, with the maker's name that the links on the board choose.
;; Keeps: C, DE, IX, IY
ShowStartMessage = $065C

;; The start-up message, after the maker's name.
StartText = $066D

;; The rest of the start-up message.
CopyrightText = $0693

;; Prints that the program couldn't be loaded.
;; Keeps: BC, DE, IX, IY
ShowLoadFailed = $06E8

;; Prints a text.
;; In: HL = the text, which ends with a 0
;; Out: HL = the byte after the 0; A = 0
;; Keeps: BC, DE, IX, IY
PrintText = $06EB

;; What <ShowLoadFailed> prints.
LoadFailedText = $06F4

;; Gets the name that the computer is sold under, by the three links on the board.
;; Out: HL = the name
;; Keeps: C, DE, IX, IY
GetMakerName = $0712

;; Returns, in place of a message.
;; Keeps: A, BC, DE, HL, IX, IY
ShowNothing = $0726

;; The names for <GetMakerName>. The first one is never used.
MakerNames = $0727

;; Jumps to the address in HL.
;; In: HL = the address
JumpHl = $0775

;; Tells the gate array the screen's mode. It changes nothing else.
;; In: A = the mode, 0 to 2; nothing happens for a higher number
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SET_MODE (SOFT968)
SetMode = $0776

;; Tells the gate array the border's color and one color for all the inks.
;; In: DE = two bytes: the border's color and the inks', by the gate array's numbers
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_CLEAR_INKS (SOFT968)
ClearInks = $0786

;; Tells the gate array the border's color and those of the 16 inks.
;; In: DE = 17 bytes: the border's color and the inks', by the gate array's numbers
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SET_INKS (SOFT968)
SetInks = $0799

;; Tells the gate array the color of one ink, or the border's.
;; In: C = the ink, or <GateArray::BORDER>; DE = the color's address; B = the gate array's port
;; Out: DE = the next color's address; A, C = the next ink; zero = set after the last ink
;; Keeps: B, HL, IX, IY
SetInk = $07AB

;; Waits for the frame flyback, or returns at once in it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: MC_WAIT_FLYBACK (SOFT968)
WaitFlyback = $07BA

;; Tells the 6845 where the screen is in the memory.
;; In: A = the high byte of its address, of which bits 6 and 7 count; HL = the offset, of which bits 1 to 10 count
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SCREEN_OFFSET (SOFT968)
SetScreenOffset = $07C6

;; Puts <PrintWaiting> in its place, and from the 664 on, the standard printer translations.
;; Keeps: A, IX, IY
;; Also: MC_RESET_PRINTER (SOFT968)
ResetPrinter = $07E6

;; The indirection of this pack, for <CopyJumps>.
PrinterCodes = $07EC

;; Prints a character.
;; In: A = the character
;; Out: carry = clear if the printer was busy for too long
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $07F2

;; Sends a character to the printer when it is ready, or gives up after about 0.4 seconds. The indirection
;; `MC WAIT PRINTER` comes here.
;; In: A = the character
;; Out: carry = set if it was sent
;; Keeps: DE, HL, IX, IY
PrintWaiting = $07F8

;; Sends a character to the printer, which has to be ready.
;; In: A = the character, of which the printer gets seven bits
;; Out: carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SEND_PRINTER (SOFT968)
SendPrinter = $0807

;; Tests whether the printer is busy.
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: MC_BUSY_PRINTER (SOFT968)
TestPrinterBusy = $081B

;; Sets a register of the sound chip.
;; In: A = the register; C = the value
;; Keeps: DE, HL, IX, IY
;; Also: MC_SOUND_REGISTER (SOFT968)
SetSoundRegister = $0826

;; Reads all ten rows of keys through the sound chip.
;; In: HL = ten bytes for the rows as they are read, with those of the time before; DE = ten bytes for the keys
;; Out: HL, DE = the bytes after; the ten bytes that DE pointed to have a 1 for each key that was down this time or the
;;   time before
;; Keeps: IX, IY
ScanKeyboard = $0846

;; Writes the firmware jump block afresh.
;; Keeps: IX, IY
;; Also: JUMP_RESTORE (SOFT968)
RestoreJumps = $0888

;; The routines of the firmware jump block, in its order.
JumpBlockRoutines = $08AC

;; Copies a pack's indirections to their place in the RAM.
;; In: HL = how many bytes, where they go, and the bytes
;; Keeps: A, IX, IY
CopyJumps = $0A8A

.endscope

;; The screen pack: addresses, inks and colors, and the moving and filling of parts of the screen.
.scope Screen

;; Sets the screen up: the first colors, the screen at $C000, and mode 1, empty.
;; Keeps: IX, IY
;; Also: SCR_INITIALISE (SOFT968)
Initialize = $0AA0

;; Sets the indirections, the write mode and the colors to their start. The mode and what is on the screen stay.
;; Keeps: IX, IY
;; Also: SCR_RESET (SOFT968)
Reset = $0AB1

;; The screen pack's indirections, for <Machine::CopyJumps>.
ScreenJumps = $0ABE

;; Sets the mode, and clears the screen. The text streams and the graphics get their first windows, and keep their inks
;; as far as the new mode has them.
;; In: A = the mode, 0 to 2; with 3 nothing happens
;; Keeps: IX, IY
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $0ACA

;; Gets the mode.
;; Out: A = the mode; carry = set in mode 0; zero = set in mode 1
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_GET_MODE (SOFT968)
GetMode = $0AEC

;; Sets mode 1, and clears the screen.
;; Keeps: IX, IY
InitializeMode = $0AF2

;; Fills the screen with ink 0, and puts its start at offset 0. This is what <ClearJump> has at the start.
;; Keeps: IX, IY
;; Also: SCR_CLEAR (SOFT968)
Clear = $0AF7

;; Sets the mode in the variables and in the gate array, and the masks of its pixels.
;; In: A = the mode
;; Keeps: IX, IY
StoreMode = $0B11

;; The masks of a byte's pixels in mode 2, the leftmost first.
ModeTwoMasks = $0B2E

;; The masks in mode 1. <StoreMode> copies four bytes too many.
ModeOneMasks = $0B36

;; The masks in mode 0.
ModeZeroMasks = $0B3A

;; Sets how far into its blocks the screen starts.
;; In: HL = the offset, of which bits 0 to 10 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_OFFSET (SOFT968)
SetOffset = $0B3C

;; Sets which 16K of the memory the screen is in.
;; In: A = the base address's high byte, of which bits 6 and 7 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_BASE (SOFT968)
SetBase = $0B45

;; Tells the 6845 where the screen is.
;; Keeps: BC, DE, IX, IY
ShowPosition = $0B4A

;; Gets where the screen is.
;; Out: A = the base address's high byte; HL = the offset
;; Keeps: F, BC, DE, IX, IY
;; Also: SCR_GET_LOCATION (SOFT968)
GetLocation = $0B50

;; Gets the last column and the last row of the screen, counted from 0.
;; Out: B = the column; C = the row
;; Keeps: DE, HL, IX, IY
;; Also: SCR_CHAR_LIMITS (SOFT968)
GetCharacterLimits = $0B57

;; Gets the address of a character's top left byte.
;; In: H = the column, from 0; L = the row, from 0
;; Out: HL = the address; B = the character's width in bytes, which is 4, 2 or 1 in modes 0, 1 and 2
;; Keeps: C, DE, IX, IY
;; Also: SCR_CHAR_POSITION (SOFT968)
GetCharacterPosition = $0B64

;; Gets the address and the size of a box of characters.
;; In: H = its left column; D = its right column; L = its top row; E = its bottom row
;; Out: HL = the address of its top left byte; D = its width in bytes; E = its height in lines
;; Keeps: C, IX, IY
GetBoxPosition = $0B95

;; Gets the address and the mask of a pixel.
;; In: DE = its x, in pixels from the left; HL = its y, in lines from the bottom
;; Out: HL = the address; C = the mask; B = the number of pixels in a byte, less 1; DE = where the mask is in
;;   <PixelMasks>
;; Keeps: IX, IY
;; Also: SCR_DOT_POSITION (SOFT968)
GetDotPosition = $0BA9

;; Goes to the byte to the right.
;; In: HL = an address on the screen
;; Out: HL = the address of the next byte
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_BYTE (SOFT968)
NextByte = $0BF9

;; Goes to the byte to the left.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte before
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_BYTE (SOFT968)
PreviousByte = $0C05

;; Goes to the byte below.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further down
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_LINE (SOFT968)
NextLine = $0C13

;; Goes to the byte above.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further up
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_LINE (SOFT968)
PreviousLine = $0C2D

;; Sets how <WritePixels> puts an ink on the screen.
;; In: A = the write mode: 0 the ink replaces what is there, 1 exclusive or, 2 and, 3 or
;; Keeps: BC, DE, IX, IY
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $0C49

;; Writes pixels in the write mode that <SetAccess> set. This is what <WriteJump> has at the start.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
WritePixels = $0C68

;; Writes pixels in an ink, whatever the write mode is.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_PIXELS (SOFT968)
FillPixels = $0C6B

;; Writes pixels with an exclusive or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
XorPixels = $0C72

;; Writes pixels with an and.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
AndPixels = $0C77

;; Writes pixels with an or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
OrPixels = $0C7D

;; Gets a pixel's ink. This is what <ReadJump> has at the start.
;; In: HL = the address; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
ReadPixel = $0C82

;; Encodes an ink.
;; In: A = the ink
;; Out: A = the byte that has all pixels in the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_ENCODE (SOFT968)
EncodeInk = $0C86

;; Finds an encoded ink's number.
;; In: A = the encoded ink
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_DECODE (SOFT968)
DecodeInk = $0CA0

;; Takes a pixel's ink out of a byte.
;; In: A = the byte; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
GetPixelInk = $0CAC

;; In mode 0 swaps bits 1 and 2 of an ink, as they are the other way around in a byte.
;; In: A = the ink
;; Out: A = the ink with the bits swapped, or as it was in modes 1 and 2
;; Keeps: BC, E, HL, IX, IY
SwapInkBits = $0CC2

;; Sets the inks' first colors and the times that they flash with.
;; Keeps: IX, IY
ResetColors = $0CD2

;; Sets how long the flashing inks show their colors.
;; In: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: SCR_SET_FLASHING (SOFT968)
SetFlashing = $0CE4

;; Gets how long the flashing inks show their colors.
;; Out: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, IX, IY
;; Also: SCR_GET_FLASHING (SOFT968)
GetFlashing = $0CE8

;; Sets an ink's colors.
;; In: A = the ink; B = the first color; C = the second color, the same if the ink isn't to flash
;; Keeps: IX, IY
;; Also: SCR_SET_INK (SOFT968)
SetInk = $0CEC

;; Sets the border's colors.
;; In: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_SET_BORDER (SOFT968)
SetBorder = $0CF1

;; Sets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border; B = the first color; C = the second color
;; Keeps: IX, IY
SetColor = $0CF2

;; Finds a color in <ColorNumbers>.
;; In: A = the color
;; Out: HL = the address of its number
;; Keeps: BC, DE, IX, IY
GetColorEntry = $0D0A

;; Gets an ink's colors.
;; In: A = the ink
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_INK (SOFT968)
GetInk = $0D14

;; Gets the border's colors.
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_BORDER (SOFT968)
GetBorder = $0D19

;; Gets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
GetColor = $0D1A

;; Finds which color a number of the gate array is.
;; In: A = the number, which must be in <ColorNumbers>
;; Out: C = the color
;; Keeps: A, B, DE, IX, IY
FindColor = $0D24

;; Gets where the colors of an ink or of the border are.
;; In: A = the ink plus 1, or 0 for the border
;; Out: DE = the address of the first color; HL = the address of the second color
;; Keeps: A, BC, IX, IY
GetColorAddresses = $0D2F

;; Shows the inks' colors, and starts the event that flashes them at each frame flyback.
;; Keeps: C, IX, IY
StartFlashing = $0D3C

;; Stops the flashing, and gives all inks the color of ink 0, so that nothing can be seen on the screen. The border
;; keeps its own.
;; Keeps: BC, IX, IY
StopFlashing = $0D4F

;; The frame flyback's event: changes the flashing inks when their time is up, and shows colors that have been set.
;;
;; Colors that have been set are shown with those whose turn is next, though their time isn't there yet.
;; Keeps: BC, IX, IY
FlashInks = $0D5B

;; Shows the colors whose turn it is, and starts their time.
;; Keeps: BC, IX, IY
ShowNextColors = $0D6D

;; Gets the colors whose turn is next.
;; Out: DE = the address of the 17 colors; A = the frames for them
;; Keeps: BC, HL, IX, IY
GetNextColors = $0D81

;; The gate array's numbers of the firmware's 27 colors, from dark to bright. The 5 after them are the ones that no
;; color has.
ColorNumbers = $0D93

;; Fills a box of characters with an ink.
;; In: A = the encoded ink; H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_FILL_BOX (SOFT968)
FillBox = $0DB3

;; Fills a box with an ink.
;; In: HL = the address of its top left byte; D = its width in bytes; E = its height in lines; C = the encoded ink
;; Keeps: C, D, IX, IY
;; Also: SCR_FLOOD_BOX (SOFT968)
FloodBox = $0DB7

;; Swaps two inks in a character. Done twice, the character is as before.
;; In: B, C = the encoded inks; H = the column; L = the row
;; Keeps: E, IX, IY
;; Also: SCR_CHAR_INVERT (SOFT968)
InvertCharacter = $0DDF

;; Rolls the whole screen by a row of characters, by where the 6845 starts it.
;;
;; 48 of the new row's 80 bytes come from those that weren't shown. They are cleared before, so that they are never seen
;; with something in them, and the other 32 after.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row
;; Keeps: IX, IY
;; Also: SCR_HW_ROLL (SOFT968)
HardwareRoll = $0DFA

;; Fills a part of a row of characters.
;; In: DE = where it starts, from the screen's start; B = its width in bytes; C = the encoded ink
;; Keeps: C, IX, IY
FillRowPart = $0E24

;; Moves the screen's start.
;; In: DE = by how many bytes
;; Keeps: BC, DE, IX, IY
MoveOffset = $0E37

;; Rolls a part of the screen by a row of characters, by copying it.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row; H = the left column; D = the
;;   right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_SW_ROLL (SOFT968)
SoftwareRoll = $0E3E

;; Copies a line of a box, where any of the two can go over the end of its 2K block.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: IX, IY
CopyLine = $0EA4

;; Copies a line byte by byte.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: C, IX, IY
CopyBytes = $0ED8

;; Swaps DE and HL, and does <CrossesBlock> for the new HL.
;; In: DE = the address; C = the width in bytes
;; Out: carry = set if the line goes over the end of the block; HL, DE = swapped
;; Keeps: BC, IX, IY
CrossesBlockSwapped = $0EE6

;; Tells if a line on the screen goes over the end of its 2K block.
;; In: HL = the address; A = the width in bytes
;; Out: carry = set if it does
;; Keeps: BC, DE, HL, IX, IY
CrossesBlock = $0EE8

;; Turns a character's matrix into masks of its pixels for the mode.
;; In: HL = the 8 bytes of the matrix; DE = where the masks go, 32, 16 or 8 bytes in modes 0, 1 and 2
;; Keeps: IX, IY
;; Also: SCR_UNPACK (SOFT968)
ExpandCharacter = $0EF3

;; Makes a matrix from a character on the screen: a bit is 1 where the pixel has a certain ink.
;; In: A = the encoded ink; H = the column; L = the row; DE = where the 8 bytes go
;; Keeps: IX, IY
;; Also: SCR_REPACK (SOFT968)
CompressCharacter = $0F49

;; Draws a horizontal line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
;; Also: SCR_HORIZONTAL (SOFT968)
HorizontalLine = $0FC4

;; Draws a vertical line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
;; Also: SCR_VERTICAL (SOFT968)
VerticalLine = $102F

;; The colors that the border and the inks have at the start: first the second colors, and then the first ones.
DefaultColors = $104D

.endscope

.scope Text continued

;; Sets the text pack up: all streams in the whole screen with pen 1 and paper 0, and the characters of the ROM.
;; Keeps: IX, IY
;; Also: TXT_INITIALISE (SOFT968)
Initialize = $1078

;; Sets the indirections and the control codes to their start.
;; Keeps: IX, IY
;; Also: TXT_RESET (SOFT968)
Reset = $1088

;; The text pack's indirections, for <Machine::CopyJumps>.
TextJumps = $1091

;; Gives all streams the state in the variables, and selects stream 0.
;; Keeps: IX, IY
CopyToStreams = $10A3

;; Replaces the encoded pens and papers of all streams by the inks' numbers, before the mode changes.
;; Out: A = the stream that was selected; stream 0 is now
;; Keeps: DE, IX, IY
SaveInks = $10B7

;; Sets all streams up after the mode has changed, with the inks from <SaveInks>.
;; In: A = the stream to select then
;; Out: A = 0, the stream that was selected before; with 0 selected, the same
;; Keeps: IX, IY
RestoreStreams = $10D5

;; Selects a stream.
;; In: A = the stream, 0 to 7
;; Out: A = the stream that was selected
;; Keeps: BC, DE, IX, IY
;; Also: TXT_STR_SELECT (SOFT968)
SelectStream = $10E8

;; Swaps the states of two streams.
;; In: B, C = the streams
;; Keeps: BC, IX, IY
;; Also: TXT_SWAP_STREAMS (SOFT968)
SwapStreams = $1107

;; Copies a stream's state.
;; In: HL = from where; DE = to where
;; Keeps: A, BC, IX, IY
CopyState = $1122

;; Gets where a stream's state is kept.
;; In: A = the stream
;; Out: DE = the address of its state; HL = <CursorPosition>, the address of the selected stream's
;; Keeps: BC, IX, IY
GetStreamState = $112A

;; Sets the selected stream up, in the whole screen.
;; In: H = the paper; L = the pen
;; Keeps: IX, IY
SetUpStream = $113D

;; Moves the cursor to a column.
;; In: A = the column in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_COLUMN (SOFT968)
SetColumn = $115E

;; Moves the cursor to a row.
;; In: A = the row in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_ROW (SOFT968)
SetRow = $1169

;; Moves the cursor.
;; In: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_CURSOR (SOFT968)
SetCursor = $1174

;; Moves the cursor to a place on the screen.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
MoveCursor = $1177

;; Sets the cursor's place and draws it. It isn't on the screen before.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
StoreCursor = $117A

;; Gets the cursor's place.
;; Out: H = the column and L = the row, in the window; A = the <RollCount>
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_CURSOR (SOFT968)
GetCursor = $1180

;; Turns a place in the window into one on the screen.
;; In: H = the column and L = the row, in the window
;; Out: H = the column; L = the row
;; Keeps: BC, DE, IX, IY
ToScreen = $118A

;; Turns a place on the screen into one in the window.
;; In: H = the column; L = the row
;; Out: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
ToWindow = $1197

;; Takes the cursor off the screen, and moves it to where the next character can go.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
PrepareToPrint = $11A8

;; Brings the cursor into the window, which rolls if it is above or below.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
ForceIntoWindow = $11AB

;; Tells where a character would go with the cursor at some place.
;; In: H = the column and L = the row, in the window
;; Out: H = the column and L = the row, in the window; carry = clear if the window would roll; then B = 0 for down and
;;   $FF for up
;; Keeps: C, DE, IX, IY
;; Also: TXT_VALIDATE (SOFT968)
ValidateCursor = $11CE

;; Tells where a character would go with the cursor at some place of the screen.
;; In: H = the column; L = the row
;; Out: H = the column; L = the row; carry = clear if the window would roll; then B = 0 for down and $FF for up
;; Keeps: C, DE, IX, IY
ValidatePlace = $11DA

;; Sets the window, and moves the cursor to its top left corner.
;; In: H, D = the left and right columns, from 0 and in any order; L, E = the top and bottom rows
;; Keeps: IX, IY
;; Also: TXT_WIN_ENABLE (SOFT968)
SetWindow = $120C

;; Cuts a column to the screen.
;; In: A = the column, below 0 if bit 7 is set; B = the last column
;; Out: A = the column
;; Keeps: BC, DE, HL, IX, IY
LimitColumn = $1244

;; Cuts a row to the screen.
;; In: A = the row, below 0 if bit 7 is set; C = the last row
;; Out: A = the row
;; Keeps: BC, DE, HL, IX, IY
LimitRow = $124D

;; Gets the window.
;; Out: H = the left column; L = the top row; D = the right column; E = the bottom row; carry = set if it isn't the
;;   whole screen
;; Keeps: BC, IX, IY
;; Also: TXT_GET_WINDOW (SOFT968)
GetWindow = $1256

;; Draws the cursor, or takes it away, if it is on. This is what <DrawCursorJump> and <UndrawCursorJump> have at the
;; start.
;; Keeps: BC, DE, HL, IX, IY
DrawCursor = $1263

;; Swaps the pen and the paper of the character under the cursor, whether the cursor is on or not. This draws a cursor
;; and takes it away.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_PLACE_CURSOR (SOFT968), TXT_REMOVE_CURSOR (SOFT968)
PlaceCursor = $1268

;; Turns the cursor on, for the system. It is drawn if the program hasn't disabled it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_ON (SOFT968)
TurnCursorOn = $1279

;; Turns the cursor off, for the system.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_OFF (SOFT968)
TurnCursorOff = $1281

;; Enables the cursor, for the program. It is drawn if the system hasn't turned it off.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_ENABLE (SOFT968)
EnableCursor = $1289

;; Clears bits of <Flags>, and draws the cursor if it is on now.
;; In: A = the bits to keep
;; Keeps: BC, DE, HL, IX, IY
ClearFlags = $128B

;; Disables the cursor, for the program.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_DISABLE (SOFT968)
DisableCursor = $129A

;; Takes the cursor away, and sets bits of <Flags>.
;; In: A = the bits
;; Keeps: BC, DE, HL, IX, IY
SetFlags = $129C

;; Sets the ink that characters are printed with.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PEN (SOFT968)
SetPen = $12A9

;; Sets the ink that is behind the characters.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PAPER (SOFT968)
SetPaper = $12AE

;; Encodes an ink for the pen or the paper.
;; In: A = the ink; HL = <Pen> or <Paper>
;; Keeps: BC, DE, HL, IX, IY
StoreInk = $12B1

;; Draws the cursor if it is on.
;; Keeps: BC, DE, HL, IX, IY
RedrawCursor = $12BA

;; Gets the ink that characters are printed with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PEN (SOFT968)
GetPen = $12BD

;; Gets the ink that is behind the characters.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PAPER (SOFT968)
GetPaper = $12C3

;; Swaps the pen and the paper.
;; Keeps: BC, DE, IX, IY
;; Also: TXT_INVERSE (SOFT968)
SwapInks = $12C9

;; Gets the address of a character's matrix.
;; In: A = the character
;; Out: HL = the address of its 8 bytes; carry = set if they are in the program's own table, and clear if in the ROM
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_MATRIX (SOFT968)
GetMatrix = $12D3

;; Changes the matrix of a character in the program's own table.
;; In: A = the character; HL = the new 8 bytes
;; Out: carry = set if the character is in the table
;; Keeps: IX, IY
;; Also: TXT_SET_MATRIX (SOFT968)
SetMatrix = $12F1

;; Copies a matrix.
;; In: HL = from where; DE = to where
;; Keeps: A, IX, IY
CopyMatrix = $12F7

;; Gives the program's own table of matrices a new place, and copies the present matrices there.
;; In: DE = the first character in it, or 256 or more for no table; HL = the table's address
;; Out: A = the old table's first character; HL = its address; carry = clear if there wasn't one
;; Keeps: B, IX, IY
;; Also: TXT_SET_M_TABLE (SOFT968)
SetMatrixTable = $12FD

;; Gets the program's own table of matrices.
;; Out: A = the first character in it; HL = its address; carry = clear if there is none
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_M_TABLE (SOFT968)
GetMatrixTable = $132A

;; Prints a character at the cursor. Control codes are printed as characters too.
;; In: A = the character
;; Keeps: IX, IY
;; Also: TXT_WR_CHAR (SOFT968)
WriteCharacter = $1334

;; Puts a character on the screen. This is what <WriteCharacterJump> has at the start.
;; In: A = the character; H = the column; L = the row
;; Keeps: IX, IY
DrawCharacter = $134A

;; Puts a byte of a character on the screen, as the background's mode has it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
DrawByte = $1376

;; Sets if the paper is drawn behind the characters.
;; In: A = 0 to draw it, another number to leave what is there
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_BACK (SOFT968)
SetBackground = $137A

;; Tells if the paper is drawn behind the characters.
;; Out: A = 0 if it is, another number if not
;; Keeps: BC, IX, IY
;; Also: TXT_GET_BACK (SOFT968)
GetBackground = $1387

;; Puts a byte of a character on the screen with the paper.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
DrawOpaque = $1391

;; Puts a byte of a character on the screen, and leaves the pixels around it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: C, IX, IY
DrawTransparent = $139F

;; Puts a byte on the screen, whatever the write mode is.
;; In: A = the byte; C = the mask of its pixels to change; DE = the address
;; Out: HL = the address
;; Keeps: C, IX, IY
PutByte = $13A2

;; Sets if characters go to the graphics cursor.
;; In: A = 0 for no, another number for yes; then control codes are drawn there as characters too
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_SET_GRAPHIC (SOFT968)
SetGraphicCharacters = $13A7

;; Reads the character at the cursor from the screen.
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_RD_CHAR (SOFT968)
ReadCharacter = $13AB

;; Finds which character is at a place on the screen. This is what <ReadCharacterJump> has at the start.
;;
;; First it takes the pixels in the pen's ink as the character's, and then all that are not in the paper's.
;; In: H = the column; L = the row
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: IX, IY
RecognizeCharacter = $13C0

;; Finds the character that has the matrix in <PixelBuffer>.
;; Out: carry = set if there is one, and A = the character, with zero = set if it is a space; otherwise A = 0
;; Keeps: IX, IY
FindMatrix = $13E3

;; Prints a character or obeys a control code, by <OutputJump>.
;; In: A = the character or code
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_OUTPUT (SOFT968)
Output = $1400

;; Prints a character or obeys a control code. This is what <OutputJump> has at the start.
;;
;; A code with parameters, and these, wait in <ControlBuffer> until the last one is there. The code's routine gets the
;; buffer's address in HL and the last parameter in A and C.
;; In: A = the character or code
;; Keeps: IX, IY
OutputNow = $140C

;; Turns the stream's display off: characters are not printed. The cursor is disabled too.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_DISABLE (SOFT968)
DisableDisplay = $144B

;; Turns the stream's display on, and enables the cursor.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_ENABLE (SOFT968)
EnableDisplay = $1451

;; Sets if the stream's display is on, and drops the control code that waits.
;; In: A = 0 for off, another number for on
;; Keeps: BC, DE, HL, IX, IY
StoreDisplay = $1456

;; Sets the control codes to their start, and drops the one that waits.
;; Keeps: IX, IY
ResetControls = $145B

;; What the 32 control codes do at the start: the number of parameters, and the routine.
FirstControls = $146B

;; Gets the table of the control codes, for a program to change.
;; Out: HL = <Controls>
;; Keeps: A, F, BC, DE, IX, IY
;; Also: TXT_GET_CONTROLS (SOFT968)
GetControls = $14CB

;; The sound block of <RingBell>: 694 Hz for a fifth of a second, on all three channels, at once.
BellSound = $14CF

;; Control code 7: rings the bell.
;; Keeps: IX, IY
RingBell = $14D8

;; Control code $16: sets if the paper is drawn behind the characters.
;; In: A = the parameter, of which bit 0 is 0 to draw it
;; Keeps: BC, DE, IX, IY
ControlBackground = $14E3

;; Control code $1C: sets the colors of an ink.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlInk = $14E8

;; Control code $1D: sets the colors of the border.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlBorder = $14F1

;; Control code $1A: sets the window. The parameters are the left and right columns, and the top and bottom rows.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlWindow = $14F8

;; Control code $19: changes the matrix of a character.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlMatrix = $1504

;; Control code 8: moves the cursor to the left.
;; Keeps: IX, IY
CursorLeft = $150A

;; Control code 9: moves the cursor to the right.
;; Keeps: IX, IY
CursorRight = $150F

;; Control code $0A: moves the cursor down.
;; Keeps: IX, IY
CursorDown = $1514

;; Control code $0B: moves the cursor up.
;; Keeps: IX, IY
CursorUp = $1519

;; Brings the cursor into the window, and then moves it.
;; In: D = what is added to the column; E = what is added to the row
;; Keeps: DE, IX, IY
StepCursor = $151C

;; Moves the cursor, which isn't on the screen, to a column and a row, and draws it.
;; In: A = the column; L = the row
;; Keeps: BC, DE, L, IX, IY
PutCursor = $1526

;; Control code $1E: moves the cursor to the window's top left corner.
;; Keeps: BC, DE, IX, IY
CursorHome = $152A

;; Control code $0D: moves the cursor to the start of its row.
;; Keeps: IX, IY
CarriageReturn = $1530

;; Control code $1F: moves the cursor to a column and row of the window.
;; In: HL = <ControlBuffer>
;; Keeps: BC, IX, IY
Locate = $1538

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Keeps: IX, IY
;; Also: TXT_CLEAR_WINDOW (SOFT968)
ClearWindow = $1540

;; Control code $10: fills the character at the cursor with the paper.
;; Keeps: IX, IY
ClearCharacter = $154F

;; Control code $14: fills the window with the paper from the cursor on.
;; Keeps: IX, IY
ClearToEnd = $1556

;; Control code $13: fills the window with the paper from its start to the cursor.
;;
;; With the cursor in the screen's top row there are no rows above it, but a box with the last row -1 has 256 lines:
;; the window's columns are filled over the whole screen.
;; Keeps: IX, IY
ClearFromStart = $156D

;; Fills a box with the paper.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row; carry = set to fill nothing
;; Keeps: IX, IY
FillWithPaper = $157D

;; Control code $12: fills the cursor's row with the paper from the cursor on.
;; Keeps: IX, IY
ClearToRowEnd = $1584

;; Control code $11: fills the cursor's row with the paper up to the cursor.
;; Keeps: IX, IY
ClearFromRowStart = $158E

;; Fills a box with the paper, and draws the cursor.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
ClearAndDrawCursor = $1597

.endscope

;; The graphics pack: points, lines, fills and the characters at the graphics cursor.
.scope Graphics

;; Sets the graphics up: pen 1, paper 0, and the origin and the position in the bottom left corner of the whole screen.
;; Keeps: IX, IY
;; Also: GRA_INITIALISE (SOFT968)
Initialize = $15B0

;; Sets the inks, and the origin, the position and the window to their start. The screen's mode calls it.
;; In: H = the paper; L = the pen
;; Keeps: BC, IX, IY
SetInks = $15B6

;; Gets the inks, before the mode changes.
;; Out: H = the paper; L = the pen
;; Keeps: BC, DE, IX, IY
GetInks = $15D6

;; Sets the indirections to their start.
;; Keeps: A, IX, IY
;; Also: GRA_RESET (SOFT968)
Reset = $15DF

;; The graphics pack's indirections, for <Machine::CopyJumps>.
GraphicsJumps = $15E5

;; Moves the graphics position by a distance.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: A, BC, IX, IY
;; Also: GRA_MOVE_RELATIVE (SOFT968)
MoveRelative = $15F1

;; Moves the graphics position.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $15F4

;; Gets the graphics position.
;; Out: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_ASK_CURSOR (SOFT968)
GetPosition = $15FC

;; Sets the origin, and moves the position there.
;; In: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $1604

;; Moves the graphics position to the origin.
;; Out: DE = 0; HL = 0
;; Keeps: A, F, BC, IX, IY
MoveToOrigin = $160B

;; Gets the origin.
;; Out: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_GET_ORIGIN (SOFT968)
GetOrigin = $1612

;; Gets the graphics position in pixels.
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
GetPixelPosition = $161A

;; Moves the graphics position, and turns it into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
MoveToPixels = $161D

;; Turns a point as the program counts into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
FromUser = $1620

;; Adds the graphics position to a distance.
;; In: DE = how far to the right; HL = how far up
;; Out: DE = the x; HL = the y
;; Keeps: A, BC, IX, IY
AddPosition = $1657

;; Cuts a vertical line to the window.
;; In: DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Out: carry = set if a part of it is in the window, and HL, BC = that part's ends
;; Keeps: DE, IX, IY
ClipVertical = $1664

;; Cuts a horizontal line to the window.
;; In: DE = the x of the left end; BC = the x of the right end; HL = the y
;; Out: carry = set if a part of it is in the window, and DE, BC = that part's ends
;; Keeps: HL, IX, IY
ClipHorizontal = $16B0

;; Moves the graphics position, turns it into pixels and tells if it is in the window.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels; carry = set if the point is in the window
;; Keeps: BC, IX, IY
MoveAndTest = $16FC

;; Tells if a point is in the window.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it is
;; Keeps: BC, DE, HL, IX, IY
IsInWindow = $16FF

;; Sets the left and right sides of the window.
;; In: DE, HL = the x of the two sides, in points from the screen's left, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_WIDTH (SOFT968)
SetWindowWidth = $1734

;; Cuts an x to the screen.
;; In: DE = the x, in points from the screen's left
;; Out: HL = the x, 0 to 639
;; Keeps: BC, IX, IY
LimitX = $1760

;; Halves DE and HL.
;; In: DE, HL = the numbers, with signs
;; Out: DE, HL = the halves
;; Keeps: A, BC, IX, IY
HalveBoth = $1770

;; Halves HL.
;; In: HL = the number, with a sign
;; Out: HL = the half
;; Keeps: A, BC, DE, IX, IY
HalveHl = $1774

;; Sets the top and bottom of the window.
;; In: DE, HL = the y of the two sides, in points from the screen's bottom, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $1779

;; Cuts a y to the screen, and turns it into lines.
;; In: DE = the y, in points from the screen's bottom
;; Out: HL = the line, 0 to 199
;; Keeps: BC, IX, IY
LimitY = $1792

;; Gets the left and right sides of the window.
;; Out: DE = the left side's x; HL = the right side's x, in points from the screen's left
;; Keeps: BC, IX, IY
;; Also: GRA_GET_W_WIDTH (SOFT968)
GetWindowWidth = $17A6

;; Turns a window's sides into points.
;; In: DE, HL = the pixels or lines
;; Out: DE = twice the number; HL = twice the number, plus 1
;; Keeps: A, BC, IX, IY
DoubleBoth = $17B6

;; Gets the top and bottom of the window.
;; Out: DE = the top's y; HL = the bottom's y, plus 1, in points from the screen's bottom
;; Keeps: A, BC, IX, IY
;; Also: GRA_GET_W_HEIGHT (SOFT968)
GetWindowHeight = $17BC

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Keeps: IX, IY
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $17C5

;; Sets the ink to draw with.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $17F6

;; Sets the ink of the background, which a point outside the window has too.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PAPER (SOFT968)
SetPaper = $17FD

;; Gets the ink to draw with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PEN (SOFT968)
GetPen = $1804

;; Gets the ink of the background.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PAPER (SOFT968)
GetPaper = $180A

;; Draws a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_RELATIVE (SOFT968)
PlotRelative = $1810

;; Draws a point, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $1813

;; Draws a point in the write mode, and moves the graphics position there. This is what <PlotJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
Plot = $1816

;; Gets the ink of a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_RELATIVE (SOFT968)
TestRelative = $1824

;; Gets a point's ink, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_ABSOLUTE (SOFT968)
TestAbsolute = $1827

;; Gets a point's ink, and moves the graphics position there. This is what <TestJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink, which is the paper outside the window
;; Keeps: IX, IY
Test = $182A

;; Draws a line from the graphics position to a point at a distance from it, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_RELATIVE (SOFT968)
LineRelative = $1836

;; Draws a line from the graphics position to a point, and moves the position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $1839

;; Draws a line from the graphics position to a point in the write mode, and moves the position there. This is what
;; <LineJump> has at the start.
;;
;; The line consists of runs, which are all horizontal if it is wider than high, and otherwise all vertical. It is drawn
;; from its left end in the first case, and from its lower end in the second.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
Line = $183C

;; Draws a character with its top left corner at the graphics position, in the write mode, and moves the position to the
;; right of it.
;; In: A = the character
;; Keeps: IX, IY
;; Also: GRA_WR_CHAR (SOFT968)
WriteCharacter = $1945

;; Draws a point of a character.
;; In: IX = the address of a byte, with bit 7 set for the pen and clear for the paper; HL = the address on the screen; C
;;   = the pixel's mask
;; Keeps: C, DE, HL, IX, IY
WritePoint = $19CF

.endscope

;; The keyboard: its scan, the joysticks, the tables of what the keys give, and the expansion strings.
.scope Keyboard

;; Sets the keyboard up: the characters of the keys, their repeating, the strings, and no key pressed.
;; Keeps: IX, IY
;; Also: KM_INITIALISE (SOFT968)
Initialize = $19E0

;; Empties the buffer of keys, sets the strings and the indirections to their start, and disables the break event.
;; Keeps: IX, IY
;; Also: KM_RESET (SOFT968)
Reset = $1A1E

;; The keyboard pack's indirections, for <Machine::CopyJumps>.
KeyboardJumps = $1A36

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_CHAR (SOFT968)
WaitCharacter = $1A3C

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_CHAR (SOFT968)
ReadCharacter = $1A42

;; Forgets the character that was put back.
;; Keeps: F, BC, DE, HL, IX, IY
DropReturned = $1A75

;; Puts a character back, for <ReadCharacter> to give it again.
;; In: A = the character, or <NO_CHARACTER> for none
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_CHAR_RETURN (SOFT968)
ReturnCharacter = $1A77

;; Gives the strings a new place, and sets them to their start.
;; In: DE = the address; HL = the size, at least 49 bytes
;; Out: carry = set if the size is enough
;; Keeps: IX, IY
;; Also: KM_EXP_BUFFER (SOFT968)
SetExpansionBuffer = $1A7B

;; Does <SetExpansionBuffer>, but with the interrupts off after.
;; In: DE = the address; HL = the size
;; Out: carry = clear if the size is enough
;; Keeps: IX, IY
SetUpExpansion = $1A81

;; The strings of the tokens after those of the digits, each after its length.
FirstStrings = $1AB3

;; Gives a token a new string.
;; In: B = the token; C = the string's length; HL = its address
;; Out: carry = set if there is such a token and space for the string
;; Keeps: B, IX, IY
;; Also: KM_SET_EXPAND (SOFT968)
SetExpansion = $1ABD

;; Makes the space for a token's string longer or shorter.
;; In: A = the length; DE = the string's address; C = the new length
;; Out: carry = set if there is no space
;; Keeps: IX, IY
ResizeString = $1AE5

;; Gets how many bytes the strings have after an address.
;; In: HL = the address
;; Out: BC = the number of bytes; zero = set for none
;; Keeps: DE, HL, IX, IY
GetSizeAfter = $1B22

;; Gets a character of a token's string.
;; In: A = the token; L = the character's number, from 0
;; Out: carry = set if there is such a character, and A = the character
;; Keeps: BC, HL, IX, IY
;; Also: KM_GET_EXPAND (SOFT968)
GetExpansion = $1B2E

;; Finds a token's string.
;; In: A = the token
;; Out: carry = set if there is such a token; DE = the string's address; A = its length
;; Keeps: BC, HL, IX, IY
FindString = $1B3E

;; Waits for a key's character. A token is given as it is.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_KEY (SOFT968)
WaitKey = $1B56

;; Gets a key's character from the buffer, if there is one. A token is given as it is, and the codes for the locks are
;; obeyed.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_KEY (SOFT968)
ReadKey = $1B5C

;; Gets a key's character, by the shift and control keys and the shift lock.
;; In: A = the key; C = <CONTROL_DOWN> and <SHIFT_DOWN>
;; Out: A = the character
;; Keeps: DE, IX, IY
TranslateKey = $1BA0

;; Gets the state of the locks.
;; Out: L = the shift lock; H = the caps lock, each $FF for on and 0 for off
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_STATE (SOFT968)
GetLocks = $1BB3

;; Reads the keyboard, puts the keys that have been pressed into the buffer, repeats the last one, and tests for a
;; break. On the 664 and the 6128 this is what `ScanKeysJump` has at the start.
;; Keeps: IX, IY
ScanKeys = $1BB7

;; Puts a key into the buffer, to be the one that repeats.
;; In: A = the scans until it repeats; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: C = the same, with <MAY_BREAK> for a key in the escape key's row, other than TAB
;; Keeps: B, DE, IX, IY
AddKey = $1C18

;; Kicks the break event if the escape key is down, and restarts the computer if only it and the shift and control keys
;; are. This is what <TestBreakJump> has at the start.
;; In: C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: BC, DE, IX, IY
TestBreak = $1C2F

;; Puts the new keys of a row into the buffer.
;; In: A = their bits, at least one; C = the row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: B = the bit of the last one; C = as after <AddKey>
;; Keeps: DE, HL, IX, IY
AddKeys = $1C48

;; Gets the state of the joysticks.
;; Out: H, A = joystick 0; L = joystick 1, with bits 0 to 6 for up, down, left, right, fire 2, fire 1 and a spare
;;   button
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $1C5C

;; Gets the times for repeating keys.
;; Out: H = the scans before a key repeats; L = the scans between repeats
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_DELAY (SOFT968)
GetDelay = $1C69

;; Sets the times for repeating keys.
;; In: H = the scans before a key repeats; L = the scans between repeats, both in fiftieths of a second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_SET_DELAY (SOFT968)
SetDelay = $1C6D

;; Enables the break event.
;; In: DE = its routine; C = the routine's ROM
;; Keeps: C, DE, IX, IY
;; Also: KM_ARM_BREAK (SOFT968)
ArmBreak = $1C71

;; Disables the break event.
;; Keeps: BC, DE, IX, IY
;; Also: KM_DISARM_BREAK (SOFT968)
DisarmBreak = $1C82

;; If the break event is enabled, kicks it, disables it, and puts <BREAK_CHARACTER> into the buffer.
;; Keeps: BC, DE, IX, IY
;; Also: KM_BREAK_EVENT (SOFT968)
KickBreak = $1C90

;; Tells if a key repeats.
;; In: A = the key
;; Out: zero = clear if it does; carry = clear
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_REPEAT (SOFT968)
GetRepeat = $1CA6

;; Sets if a key repeats.
;; In: A = the key; B = $FF for yes and 0 for no
;; Keeps: B, DE, IX, IY
;; Also: KM_SET_REPEAT (SOFT968)
SetRepeat = $1CAB

;; Tells if a key is down.
;; In: A = the key
;; Out: zero = clear if it is; carry = clear; C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: B, DE, IX, IY
;; Also: KM_TEST_KEY (SOFT968)
TestKey = $1CBD

;; Finds a key's bit in a table of rows.
;; In: A = the key; HL = the table
;; Out: HL = the address of its row; A = its bit's mask
;; Keeps: BC, DE, IX, IY
FindKeyBit = $1CCD

;; The masks of bits 0 to 7.
BitMasks = $1CE5

;; Empties the buffer of keys, and leaves the interrupts off.
;; Keeps: BC, DE, IX, IY
ResetBuffer = $1CED

;; Puts a key into the buffer.
;; In: B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: carry = set if there was space
;; Keeps: BC, DE, IX, IY
PutKey = $1CFE

;; Gets the oldest key from the buffer.
;; Out: carry = set if there is one; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Keeps: DE, IX, IY
GetKey = $1D15

;; Goes to the buffer's next entry.
;; In: HL = the address before the entry's number
;; Out: HL = the entry's address
;; Keeps: BC, DE, IX, IY
NextEntry = $1D2C

;; Gets a key's character without shift and control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_TRANSLATE (SOFT968)
GetNormalKey = $1D3E

;; Gets a key's character with shift.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_SHIFT (SOFT968)
GetShiftedKey = $1D43

;; Gets a key's character with control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_CONTROL (SOFT968)
GetControlKey = $1D48

;; Sets a key's character without shift and control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_TRANSLATE (SOFT968)
SetNormalKey = $1D52

;; Sets a key's character with shift.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_SHIFT (SOFT968)
SetShiftedKey = $1D57

;; Sets a key's character with control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_CONTROL (SOFT968)
SetControlKey = $1D5C

;; The characters of the 80 keys at the start, eight to a row, and which keys repeat. The rows from 0: the cursor keys,
;; the number pad, the letters and digits from right to left, and the joystick with DEL. Joystick 1 has the bits of row
;; 6 too.
FirstKeys = $1D69

.endscope

;; The sound pack: the channels' queues and the envelopes.
.scope Sound

;; Sets the sound up: no channel sounds and all queues are empty.
;; Keeps: IX, IY
;; Also: SOUND_RESET (SOFT968)
Initialize = $1E68

;; Stops channels and empties their queues.
;; In: C = the channels
;; Keeps: C, HL, IX, IY
StopChannels = $1E9A

;; Stops all sounds where they are.
;; Out: carry = set if there were some
;; Keeps: DE, IX, IY
;; Also: SOUND_HOLD (SOFT968)
Hold = $1ECB

;; Lets the sounds that <Hold> has stopped go on.
;; Keeps: HL, IY
;; Also: SOUND_CONTINUE (SOFT968)
Continue = $1EE6

;; The sound's event: does the next step of all envelopes whose pause is up, and starts the next sound of a channel when
;; its sound is over.
;; Keeps: IX, IY
ContinueSounds = $1F03

;; Counts the pauses of the envelopes, for the interrupt: at every third one, 100 times a second. If one is up it kicks
;; <SoundEvent>.
;; Keeps: IX, IY
CountPauses = $1F61

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; In: HL = the sound block
;; Out: carry = set if it is in the queues, or if it has no channels
;; Keeps: IY
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $1F9F

;; Makes the channels of <HeldChannels> active.
;; Out: carry = set
;; Keeps: C, DE, HL, IX, IY
StartHeld = $201E

;; Gets the address of a sound in a channel's queue.
;; In: A = its number, of which bits 0 and 1 count; IX = the `Channel`
;; Out: HL = the address
;; Keeps: BC, DE, IX, IY
GetQueueEntry = $203A

;; Lets the sounds that wait with the hold bit go on.
;; In: A = the channels
;; Keeps: IY
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $204A

;; Gets the state of a channel, and turns its event off.
;; In: A = the channel's bit
;; Out: A = the free places in the queue in bits 0 to 2; the channels that it waits for in bits 3 to 5; bit 6 = 1 if it
;;   is held, and bit 7 = 1 if it sounds
;; Keeps: BC, IX, IY
;; Also: SOUND_CHECK (SOFT968)
GetStatus = $206C

;; Sets the event that is kicked when a channel's queue has space, or kicks it now if it has.
;; In: A = the channel's bit; HL = the event block
;; Keeps: IX, IY
;; Also: SOUND_ARM_EVENT (SOFT968)
ArmEvent = $2089

;; Starts the next sound in a channel's queue, or stops the channel if there is none.
;; In: IX = the `Channel`
;; Keeps: IX, IY
StartNextSound = $20A8

;; Starts the next sound in a channel's queue, unless it has to wait.
;; In: IX = the `Channel`
;; Keeps: IX, IY
StartQueuedSound = $20B7

;; Starts a sound, unless it has to wait.
;; In: IX = the `Channel`; HL = the sound in its queue
;; Keeps: IX, IY
StartSound = $20BD

.endscope

.scope Sound continued
.scope StartSound

Hold = $2118

.endscope
.endscope

.scope Sound continued

;; Sees if the channels that a sound waits for are there, and starts their sounds if so. Otherwise the channel waits.
;; In: A = the channels to wait for, one or both of the others; IX = the `Channel`
;; Out: carry = set if they were all there
;; Keeps: IX, IY
MeetChannels = $211F

;; Starts a sound's volume, noise and length.
;; In: IX = the `Channel`; A = 16 times the volume envelope's number; C = the noise's period, or 0; D = the channel's
;;   bit for a tone, or 0; E = the volume; HL = the length
;; Keeps: IX, IY
StartVolume = $2175

;; The volume envelope of a sound that has none, and of one whose envelope is over: the volume stays, and goes on
;; staying. But at a sound's start the 464 doubles it.
FlatEnvelope = $21B2

;; Does the next step of a channel's volume envelope.
;; In: IX = the `Channel`
;; Out: carry = set if the sound is over
;; Keeps: IX, IY
ContinueVolume = $21B6

;; Goes on in a volume envelope, to the next section when the steps of one are done.
;; In: IX = the `Channel`; HL = the last byte of the section
;; Out: E = the section's number of steps, or <SOUND_IS_OVER>
;; Keeps: BC, D, IX, IY
NextVolumeSection = $2246

;; Starts a volume envelope.
;; In: IX = the `Channel`; HL = the envelope
;; Out: E = the first section's number of steps
;; Keeps: BC, D, IX, IY
StartVolumeSections = $2265

;; Sets a channel's volume.
;; In: IX = the `Channel`; A = the volume
;; Keeps: DE, HL, IX, IY
SetVolume = $2273

;; Gives a volume to the sound chip.
;; In: IX = the `Channel`; A = the volume
;; Keeps: DE, HL, IX, IY
WriteVolume = $2276

;; Takes a channel out of the active ones, and turns its tone and noise off.
;; In: IX = the `Channel`
;; Keeps: DE, IX, IY
StopAndSilenceChannel = $227F

;; Sets if a channel has its tone and its noise.
;; In: IX = the `Channel`; A = <Channel::BIT> for the tone and <Channel::NOISE> for the noise, or both, or 0
;; Keeps: DE, IX, IY
SetMixer = $228B

;; Starts a sound's tone.
;; In: IX = the `Channel`; DE = the period's high byte and the tone envelope's number; C = the period's low byte
;; Keeps: IX, IY
StartTone = $22AB

;; Does the next step of a channel's tone envelope.
;; In: IX = the `Channel`
;; Keeps: IX, IY
ContinueTone = $22C2

;; Goes to a tone envelope's next section.
;; In: IX = the `Channel`; A = the sections that are left; HL = the byte before the section
;; Out: E = its number of steps, at least 1; HL = the address of the size
;; Keeps: BC, D, IX, IY
NextToneSection = $2313

;; Sets the period of a channel's tone.
;; In: IX = the `Channel`; D = the high byte; C = the low byte
;; Keeps: DE, HL, IX, IY
SetPeriod = $2324

;; Sets a volume envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $2338

;; Sets a tone envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $233D

;; Sets an envelope.
;; In: A = its number; HL = its 16 bytes; DE = the table, less one envelope
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
CopyEnvelope = $2340

;; Gets the address of a volume envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_A_ADDRESS (SOFT968)
GetVolumeEnvelope = $2349

;; Gets the address of a tone envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_T_ADDRESS (SOFT968)
GetToneEnvelope = $234E

;; Gets the address of an envelope.
;; In: A = its number; HL = the table, less one envelope
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
GetEnvelope = $2351

.endscope

;; The cassette pack: files, records and bits on tape.
.scope Cassette

;; Sets the cassette up: no files are open, messages are on, and the speed is 1000 bits a second. The
;; 664 and 6128 turn the motor off too.
;; Keeps: IX, IY
;; Also: CAS_INITIALISE (SOFT968)
Initialize = $2370

;; Sets the speed for writing.
;; In: HL = the length of half a zero bit; A = the precompensation, both in microseconds
;; Keeps: BC, DE, IX, IY
;; Also: CAS_SET_SPEED (SOFT968)
SetSpeed = $237F

;; Turns the messages on or off.
;; In: A = 0 for on, another number for off
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_NOISY (SOFT968)
SetMessages = $238E

;; Opens a file for reading, and reads its first block.
;; In: HL = the name; B = its length, 0 for any file; DE = a buffer of 2K
;; Out: carry = set if the file is open; then HL = the address of its header; DE = where the data was; BC = the length
;;   of the whole file; A = its type
;; Keeps: IY
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $2392

;; Opens a file for writing.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set if the file is open, and HL = the address of its header
;; Keeps: IY
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $23AB

;; Opens a file: sets its variables.
;; In: IX = the variables; HL = the name; B = its length; DE = the buffer
;; Out: carry = set if the file is open now, and HL = the address of its header; otherwise A = <NOT_OPEN_ERROR>,
;;   but on a 464 the file's state
;; Keeps: IX, IY
OpenFile = $23AF

;; Closes the file for reading.
;; Out: carry = set; clear if none is open, and then A = <NOT_OPEN_ERROR>, but on a 464 0
;; Keeps: IX, IY
;; Also: CAS_IN_CLOSE (SOFT968)
CloseInput = $23FC

;; Closes the file for reading, whatever its state is.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_IN_ABANDON (SOFT968)
AbandonInput = $2401

;; Closes a file.
;; In: HL = its variables; A = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not; DE = the
;;   buffer's address
;; Keeps: BC, IX, IY
Abandon = $2406

;; Writes the last block of the file for writing, and closes it.
;; Out: carry = set if it is written, and also if the file had failed, with nothing written; otherwise zero = set if the
;;   escape key was pressed, and the file stays open
;; Keeps: IY
;; Also: CAS_OUT_CLOSE (SOFT968)
CloseOutput = $2415

;; Closes the file for writing, without writing what is still in the buffer.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_OUT_ABANDON (SOFT968)
AbandonOutput = $242E

;; Reads the next character of a file.
;; Out: carry = set if there is one, and A = the character; otherwise zero = set if the escape key was pressed, and
;;   clear at the file's end and with an error
;; Keeps: BC, DE, HL, IY
;; Also: CAS_IN_CHAR (SOFT968)
ReadCharacter = $2435

;; Writes a character to a file.
;; In: A = the character
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_OUT_CHAR (SOFT968)
WriteCharacter = $245B

;; Sees that the file for reading is used in one way only.
;; In: B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, IX, IY
UseInput = $248B

;; Sees that a file is used in one way only.
;; In: HL = its variables; B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, HL, IX, IY
UseFile = $248E

;; Tells if the file for reading has another character.
;; Out: carry = set if it has; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_TEST_EOF (SOFT968)
TestEndOfFile = $2496

;; Puts the last character back, for <ReadCharacter> to give it again.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_RETURN (SOFT968)
ReturnCharacter = $249A

;; Reads a whole file into the memory.
;; In: HL = where it goes
;; Out: carry = set if it is there, and HL = the program's entry; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_IN_DIRECT (SOFT968)
ReadFile = $24AB

;; Copies the block in the buffer to <InputLocation>, in the direction that is right if the two overlap.
;; Keeps: IX, IY
CopyBuffer = $24CF

;; Writes a whole file from the memory. The last block is written by <CloseOutput>.
;; In: HL = the address; DE = the length; BC = the program's entry; A = the file's type
;; Out: carry = set if all but the last block are written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_OUT_DIRECT (SOFT968)
WriteFile = $24EA

;; Shows the names of all files on the tape, until the escape key is pressed.
;; In: DE = a buffer of 2K
;; Out: carry = clear if a file is open for reading
;; Keeps: IY
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $2528

;; Reads the next block of the file, if there is one.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed, and clear after the last block
;; Keeps: IY
ReadNextBlock = $253F

;; Reads the next block of the file.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed
;; Keeps: IY
ReadBlock = $2544

;; Tells if the block whose header was read is the next one of the file.
;; Out: zero = set if it is, and carry = set for the catalog; otherwise carry = set if it is a later block of the file
;; Keeps: IX, IY
IsWantedBlock = $25C5

;; Compares the name that was read with the file's. Small and capital letters are the same.
;; Out: zero = set if they are the same; carry = clear; then HL = <InputBlock> and DE = <BlockRead>
;; Keeps: IX, IY
CompareNames = $25F3

;; Ends reading or writing for the escape key, and spoils the file.
;; In: HL = its variables; carry = clear
;; Out: carry = clear; zero = set
;; Keeps: BC, DE, HL, IX, IY
FailFile = $260B

;; Stops the motor, at the end of reading or writing.
;; In: carry = set if all went well
;; Out: carry = the same; zero = set if it is clear
;; Keeps: BC, DE, HL, IX, IY
EndTape = $260D

;; Writes a block of the file.
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
WriteBlock = $2614

;; Asks for the recorder's keys, unless the same file used it last, and starts the motor.
;; In: B = the message; C = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = clear if the escape key was pressed; zero = set then
;; Keeps: BC, DE, IX, IY
StartTape = $2673

;; Waits for three seconds, if a byte is not 0.
;; In: HL = its address
;; Out: carry = clear if the escape key was pressed
;; Keeps: DE, HL, IX, IY
PauseIfSet = $2688

;; Shows a message and the header that was read.
;; In: B = the message
;; Keeps: IX, IY
ShowReadFile = $2692

;; Shows a message and a file's name, block number and, in the catalog, type. With the messages off it does nothing.
;; In: B = the message; DE = the header
;; Keeps: IX, IY
ShowFile = $2695

;; Shows a message and starts a new line.
;; In: A = the message
;; Keeps: C, DE, IX, IY
ShowLine = $270C

;; Shows a message on a line of its own.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowMessageLine = $2711

;; Shows an error's message, with its letter.
;; In: B = the message; A = the error, 1 to 4 for a to d, or $FF for no letter
;; Keeps: C, DE, IX, IY
ShowError = $2713

;; Shows a message at the start of a line.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowOnNewLine = $271F

;; Shows a message.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowMessageB = $2726

;; Shows a message, with a space after each word. A word that doesn't fit goes to the next line.
;; In: A = the message, of which bit 7 doesn't count
;; Out: HL = HL plus 1
;; Keeps: C, DE, IX, IY
ShowMessage = $2727

;; Shows a word of a message, or another message in its place.
;; In: HL = the address; A = the byte there; sign = set for a message
;; Out: HL = the address after it
;; Keeps: C, DE, IX, IY
ShowPart = $2743

;; Prints a space.
;; Keeps: F, BC, DE, HL, IX, IY
PrintSpace = $275C

;; Shows a message and waits for a key, unless the messages are off.
;; In: B = the message
;; Out: carry = clear if it was the escape key, but on a 464 control and [ instead, with zero = set
;; Keeps: C, DE, IX, IY
AskForRecorder = $2760

;; Starts a new line.
;; Keeps: F, BC, DE, HL, IX, IY
StartLine = $277B

;; Prints a character.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL, IX, IY
Print = $2780

;; Moves the cursor to the first column.
;; Keeps: A, F, BC, DE, HL, IX, IY
GoToLineStart = $2783

;; Starts a new line if a word and a space after it don't fit in the rest of this one.
;; In: B = its length
;; Keeps: BC, DE, IX, IY
MakeSpace = $278D

;; Prints a number.
;; In: A = the number
;; Keeps: C, DE, HL, IX, IY
PrintNumber = $27A4

;; Makes a small letter a capital.
;; In: A = the character
;; Out: A = the capital, or the character
;; Keeps: BC, DE, HL, IX, IY
ToUpper = $27B6

;; Tells if the catalog is being shown.
;; Out: zero = set if so
;; Keeps: BC, DE, HL, IX, IY
IsCatalog = $27BF

;; The messages, each ended by a 0. A word's last letter has bit 7 = 1, and a byte from $80 on stands for another
;; message.
Messages = $27C5

;; Reads a record.
;; In: HL = where it goes; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is read; otherwise A = <LATE_ERROR> or <CHECKSUM_ERROR>, or 0 with zero = set for the escape
;;   key
;; Keeps: IY
;; Also: CAS_READ (SOFT968)
Read = $2836

;; Writes a record.
;; In: HL = where it is; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: IY
;; Also: CAS_WRITE (SOFT968)
Write = $283F

;; Compares a record with the memory.
;; In: HL = where it should be; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is the same; otherwise A = <LATE_ERROR>, <CHECKSUM_ERROR> or <DIFFERENT_ERROR>, or 0 with zero
;;   = set for the escape key
;; Keeps: IY
;; Also: CAS_CHECK (SOFT968)
Check = $2851

;; Reads a record's leader and then its pieces by a routine.
ReadWith = $2858

;; Ends a record: the sound chip and the interrupts are back, and the motor as it was before.
EndRecord = $2860

;; Gets ready for a record: the motor runs, the interrupts are off, and port A of the 8255 has the row of the escape
;; key, so that a look at it takes no time.
;; In: A = the byte after the leader; HL = the memory's address; DE = the length
;; Out: A = the motor's state before, for <SetMotor>; IX = the memory's address; D = the number of whole pieces before
;;   the last; E = the length of the last piece, or 0 for 256
;; Keeps: IY
StartRecord = $2873

;; Reads or writes all pieces of a record.
;; In: HL = the routine for a piece; D, E = the pieces, as after <StartRecord>; IX = the memory's address
;; Out: carry = set if all went well; otherwise A = the error
DoPieces = $289D

;; Reads a piece of a record.
;; In: IX = where it goes; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is read; otherwise A = the error
;; Keeps: IY
ReadPiece = $28B8

;; Compares a piece of a record with the memory.
;; In: IX = where it should be; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is the same; otherwise A = the error
;; Keeps: IY
CheckPiece = $28C7

;; Reads the zeros after the last piece, and the checksum.
;; In: D = 1 less the number of bytes that were read, so that D = 1 for 256
;; Out: carry = set if it is right; otherwise A = the error
;; Keeps: IX, IY
ReadPieceEnd = $28D9

;; Writes a piece of a record.
;; In: IX = where it is; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: IY
WritePiece = $28F7

;; Waits for a leader with the right byte after it.
;; Out: carry = set if it is there; otherwise the escape key was pressed, and A = 0 with zero = set
;; Keeps: DE, IX, IY
ReadLeader = $2919

;; Waits for 256 pulses, takes their average length, and waits for the zero bit and the byte after it.
;; Out: carry = set if it is the right byte; otherwise A = 0 for the escape key
;; Keeps: IX, IY
TryLeader = $2923

;; Writes the leader and the byte after it.
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: DE, IX, IY
WriteLeader = $2964

;; Writes the one bits after the last piece.
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
WriteTrailer = $2979

;; Writes one bits.
;; In: HL = their number
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
WriteOnes = $297C

;; Adds a bit to the checksum, with the polynomial $1021.
;; In: A = the bit, in bit 7
;; Keeps: BC, DE, IX, IY
AddToChecksum = $2990

;; Gets the checksum as it is on the tape, with its bits turned.
;; Out: D = the first byte; E = the second byte
;; Keeps: BC, IX, IY
GetChecksum = $29A6

;; Reads a byte.
;; Out: carry = set if it is read, and A = the byte; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
ReadByte = $29B0

;; Measures a pulse, and looks for the escape key.
;; In: L = the level to wait for, in bit 7
;; Out: carry = set if it is there; C = its length; L = the next level; otherwise A = <LATE_ERROR>, or 0 for the escape
;;   key
;; Keeps: DE, H, IX, IY
MeasureLeaderPulse = $29CD

;; Measures the time from the last change of the signal to the next one.
;; In: L = the level to wait for, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
MeasurePulse = $29D4

;; Goes on measuring, until the signal changes.
;; In: C = the time so far; L = the level to wait for, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
WaitForChange = $29DD

;; Writes a byte.
;; In: A = the byte
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
WriteByte = $29F8

;; Writes the bit that the call before was given, and keeps this one's length for the next call.
;;
;; In this way the length can depend on the bit that follows: before a one a bit is written shorter, and a one's own is
;; longer than twice a zero's, by <WritePrecompensation>.
;; In: carry = the bit
;; Out: carry = set if it is written in time, and A is not 0
;; Keeps: DE, IX, IY
WriteBit = $2A08

;; Waits until a time has gone since the last change of the signal, and changes it.
;; In: C = the time; L = what to write to the 8255's control port
;; Out: carry = set if it is in time; otherwise A = by how much it is too late, with carry = clear
;; Keeps: C, DE, HL, IX, IY
WriteLevel = $2A37

;; Starts the recorder's motor, and waits for it to get to its speed.
;; Out: carry = set, or clear if the escape key was pressed; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_START_MOTOR (SOFT968)
StartMotor = $2A4B

;; Stops the recorder's motor.
;; Out: carry = set; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_STOP_MOTOR (SOFT968)
StopMotor = $2A4F

;; Starts the recorder's motor, with a wait of two seconds if it was off, or stops it.
;; In: A = the state, with <Ppi::MOTOR> for on
;; Out: carry = set, or clear if the escape key was pressed; A = the state before
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_RESTORE_MOTOR (SOFT968)
SetMotor = $2A51

;; Waits, unless the escape key is pressed.
;; In: BC = the time in hundredths of a second
;; Out: carry = clear if the escape key was pressed, with A = 0 and zero = set
;; Keeps: DE, HL, IX, IY
WaitOrEscape = $2A72

;; Waits for a little more than a hundredth of a second.
;; Keeps: DE, HL, IX, IY
WaitHundredth = $2A89

.endscope

;; The line editor.
.scope Editor

;; Edits a line.
;; In: HL = the text, with a 0 after it, in a buffer of 256 bytes
;; Out: zero = set and carry = clear if the escape key was pressed; otherwise carry = set; A = the last key. If the
;;   insert key ended it (<ToggleInsert>), A = the new <Overwriting>, with zero = clear, and carry = clear for $FF
;; Keeps: BC, DE, HL
Edit = $2A98

;; Does what a key says.
;; In: A = the key; B, C, HL = the state of the text
;; Out: carry = set if the editing is over; B, C, HL = the new state
Obey = $2AC6

;; The number of keys, the routine for all other keys, and each key with its routine.
EditKeys = $2AE0

;; The same for the cursor keys while the text is empty: they move the cursor over the screen.
EmptyLineKeys = $2B1C

;; Rings the bell, as nothing else can be done.
;; Out: carry = clear; zero = clear
;; Keeps: BC, DE, HL, IX, IY
Beep = $2B2B

;; Moves the cursor up.
;; Keeps: BC, DE, HL, IX, IY
CursorUp = $2B2F

;; Moves the cursor down.
;; Keeps: BC, DE, HL, IX, IY
CursorDown = $2B33

;; Moves the cursor to the right.
;; Keeps: BC, DE, HL, IX, IY
CursorRight = $2B37

;; Moves the cursor to the left.
;; Keeps: BC, DE, HL, IX, IY
CursorLeft = $2B3B

;; Prints a control code.
;; In: A = the code
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
PrintCode = $2B3D

;; Does nothing: the break event's mark in the key buffer isn't a key.
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
Ignore = $2B40

;; Ends the editing at the escape key: prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: A = the key; HL = the text from the cursor on
;; Out: carry = set
;; Keeps: A, BC, DE
Escape = $2B42

;; Prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: HL = the text from the cursor on
;; Keeps: BC, DE
PrintBreak = $2B49

;; What the escape key prints, with a 0 after it.
BreakMessage = $2B61

;; Prints a text up to the 0 after it.
;; In: HL = the text
;; Out: carry = set; HL = the address after the 0
;; Keeps: A, BC, DE
PrintText = $2B69

;; Moves the cursor in the text a character to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
GoRight = $2B75

;; Moves the cursor in the text a row down, if the text is long enough.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoDown = $2B7E

;; Moves the cursor in the text to the right end of its row, or to the end of the text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToRowEnd = $2B89

;; Moves the cursor to the end of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
GoToEnd = $2B92

;; Moves the cursor in the text to the right.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's end came before that; carry = clear
;; Keeps: E
MoveRight = $2B93

;; Moves the cursor in the text a character to the left.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoLeft = $2BAA

;; Moves the cursor in the text a row up, if there is so much text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoUp = $2BB3

;; Moves the cursor in the text to the left end of its row, or to the start of the text after it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToRowStart = $2BBD

;; Moves the cursor to the start of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToStart = $2BC7

;; Moves the cursor in the text to the left.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's start came before that, unless
;;   the text was printed again from the window's corner; carry = clear
MoveLeft = $2BC8

;; Gives the window's width and the cursor's place in it.
;; Out: D = the width in characters; E = the cursor's column, from 1
;; Keeps: BC, HL, IX, IY
GetWindowPlace = $2BEB

;; Changes between inserting characters and writing over the old ones.
;;
;; Only the 6128 clears the carry. On a 664 it is set here, from a bit of the address that <Obey> takes from the
;; stack, and on a 464 if the text is empty, from the comparison there: then this key ends the editing.
;; Out: carry = clear on a 6128
;; Keeps: BC, DE, HL, IX, IY
ToggleInsert = $2BF9

;; Puts a character into the text at the cursor.
;; In: A = the character, 0 for none; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
PutCharacter = $2C01

;; Puts a character into the text at the cursor, and moves the rest of the text up.
;; In: E = the character; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Insert = $2C17

;; Removes the character to the left of the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
DeleteLeft = $2C3D

;; Removes the character at the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Delete = $2C4A

;; Sees that there is no copy cursor.
;; Keeps: A, F, BC, DE, IX, IY
ForgetCopyCursor = $2C6F

;; Tests whether a place is the copy cursor's.
;; In: H = the column; L = the row
;; Out: carry = set if it is
;; Keeps: BC, HL, IX, IY
IsCopyCursor = $2C76

;; Moves the copy cursor with the window's contents.
;; In: A = the number of rows, positive for down
;; Keeps: DE, IX, IY
RollCopyCursor = $2C82

;; Puts the copy cursor to a place, or forgets it if the place isn't in the window.
;; In: H = the column; L = the row
;; Keeps: C, DE, IX, IY
ValidateCopyCursor = $2C8C

;; Moves the copy cursor to the right.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyRight = $2C98

;; Moves the copy cursor to the left.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyLeft = $2C9D

;; Moves the copy cursor up.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyUp = $2CA2

;; Moves the copy cursor down.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyDown = $2CA7

;; Moves the copy cursor, if it stays in the window. If there is none, it starts at the cursor.
;; In: D = the columns to the right; E = the rows down
;; Keeps: BC, HL
MoveCopyCursor = $2CAA

;; Draws the copy cursor, if there is one.
;; Keeps: BC
DrawCopyCursor = $2CCD

;; Removes the copy cursor from the screen, if there is one. It stays where it is.
;; Keeps: BC
RemoveCopyCursor = $2CD2

;; Calls a routine with the text cursor at the copy cursor's place, if there is a copy cursor.
;; In: DE = the routine
;; Keeps: BC
CallAtCopyCursor = $2CD5

;; Puts the character at the copy cursor into the text, and moves the copy cursor to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Copy = $2CEA

;; Moves the copy cursor to the right with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
CopyCursorRight = $2D29

;; Moves the copy cursor to the left with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
CopyCursorLeft = $2D2D

;; Moves the copy cursor to the side.
;; In: D = 1 for right, -1 for left
;; Out: carry = clear
;; Keeps: BC, HL
ShiftCopyCursor = $2D2F

;; Moves the text cursor to the left, or to the end of the row above.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
StepLeft = $2D4A

;; Moves the text cursor to the right, or to the start of the row below.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
StepRight = $2D50

;; Moves the text cursor to the side, if the window doesn't have to roll. The caller has pushed DE.
;; In: D = 1 or -1 for the columns; E = the control code
;; Out: carry = set if it moved
;; Keeps: BC, HL
Step = $2D54

;; Prints the text from the cursor on, and puts the cursor back to its start.
;; In: HL = the text
;; Out: carry = clear
;; Keeps: BC, HL
PrintRest = $2D67

;; Prints a character of a text, unless that would roll the start of the text out of the window.
;; In: A = the character; DE = the cursor's place at the text's start; C = the roll count then
;; Keeps: A, F, BC, DE, HL
PrintInPlace = $2D85

;; Prints a character with the copy cursor out of the way.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL
PrintCharacter = $2DA8

;; Shows the cursor and waits for a key.
;; Out: carry = set; A = the character
;; Keeps: IX, IY
WaitForKey = $2DD9

;; Finds the routine for a key.
;; In: A = the key; HL = a table: the number of keys, the routine for the others, and each key with its routine
;; Out: HL = the routine
;; Keeps: A, F, BC, DE, IX, IY
FindCommand = $2DF6

.endscope

;; The arithmetic, for BASIC.
.scope Math

;; Copies a real number.
;; In: DE = the number; HL = the copy's address
;; Out: carry = set; A = the exponent byte
;; Keeps: BC, DE, HL, IX, IY
Copy = $2E18

;; Makes a real number of an integer.
;; In: HL = the integer without a sign; A = the sign in bit 7; DE = the result's address
;; Out: HL = the result
;; Keeps: BC, IX, IY
FromInteger = $2E29

;; Makes a real number of an integer of four bytes, in its place.
;; In: HL = the integer without a sign, low byte first; A = the sign in bit 7
;; Out: carry = set
;; Keeps: BC, DE, HL, IY
FromLong = $2E55

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
;; In: HL = the higher four bytes of the integer without a sign; C = its lowest byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL, IY
FromFiveBytes = $2E5E

;; <FromMantissa>, which keeps DE.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL (but not always on a 464 when the result is too large), IY
FromMantissaKeepingDe = $2E60

;; Makes an integer of a real number, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it is less than 65536; then HL = the integer without a sign, and A = the sign in bit 7
;; Keeps: BC, DE, IY
ToInteger = $2E66

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
Round = $2E8E

;; Adds 1 to an integer.
;; In: HL = the integer; C = how many bytes it needs
;; Out: carry = set; C = how many bytes it needs now
;; Keeps: B, DE, HL, IX, IY
AddOne = $2E93

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: DE, HL, IY
Truncate = $2EA1

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is negative.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
Floor = $2EAC

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
;; In: HL = the number
;; Out: HL = the address of the integer's highest byte; C = how many bytes it needs; B = the sign in bit 7; E = the
;;   exponent of 10 that the integer is to be multiplied with
ToDecimal = $2EB6

;; Numbers below this are multiplied by 10 before they are printed: 3125000 less a little.
LeastForPrinting = $2F13

;; Numbers from this on are divided by 10 before they are printed: they would be rounded to ten digits.
MostForPrinting = $2F18

;; Multiplies a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is over 13
MultiplyByPowerOfTen = $2F1D

;; Divides a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is below -13
DivideByPowerOfTen = $2F1F

;; Finds a power of ten.
;; In: A = the exponent, 1 or more
;; Out: DE = the power's address, 10 to the power 13 if the exponent is more than that; A = the exponent that is left;
;;   zero = set if none is
;; Keeps: BC, HL, IX, IY
FindPowerOfTen = $2F3E

;; The powers of ten, from the first one on.
PowersOfTen = $2F53

;; The last of the powers of ten.
TenTo13 = $2F8F

;; Starts the random numbers from their first one again.
;; Keeps: A, F, BC, DE, IX, IY
ResetRandom = $2F94

;; Starts the random numbers from a given number.
;; In: HL = the number; 0 is the same as <ResetRandom>
;; Keeps: C, IY
SeedRandom = $2FA1

;; Gives the next random number, from 0 up to 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
Random = $2FB7

;; Gives the last random number again.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
LastRandom = $2FE6

;; Multiplies two numbers of 16 bits.
;; In: HL = one; BC = the other
;; Out: DE, HL = the product, with the high half in DE; A = 0
;; Keeps: BC, IX, IY
MultiplyWords = $2FFA

;; Gives the logarithm to the base 10.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
Log10 = $300F

;; Gives the natural logarithm.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
Log = $3014

;; The square root of 0.5.
RootOfHalf = $3081

;; The natural logarithm of 2.
LogOf2 = $3086

;; The logarithm of 2 to the base 10.
Log10Of2 = $308B

;; Gives e to the power of a number.
;; In: HL = the number
;; Out: carry = set; clear if the result is too large, and then it is the largest number
;; Keeps: HL
Exp = $3090

;; The logarithm of e to the base 2: 1 divided by the natural logarithm of 2.
LogOfEToBase2 = $30FB

;; The natural logarithm of the largest number, 2^127.
LargestForExp = $3100

;; The natural logarithm of 2^-128.
LeastForExp = $3105

;; Gives the square root of a number, as its power of 0.5.
;; In: HL = the number
;; Out: carry = set; clear if the number is negative
;; Keeps: HL
SquareRoot = $310A

;; Raises a number to a power.
;; In: HL = the number; DE = the exponent
;; Out: carry = set if it could be done; otherwise zero = set if 0 was to be raised to a negative power, or a number
;;   so small that its power without the exponent's sign is 0; negative = set if the result is too large otherwise; and
;;   neither if the number is negative and the exponent isn't an integer of up to four bytes; on a 464 a negative
;;   number to the power 1 loses its sign
;; Keeps: HL (but not always on a 464 when the result is too large)
Power = $310D

;; Finds out how to raise a number to a power.
;; In: DE = the exponent; B = the sign of the number, 1 or -1
;; Out: carry = set if the exponent is an integer below 39, without its sign; then A = that integer; otherwise negative
;;   = set if the exponent isn't an integer, or is one of more than four bytes, and the number is negative; B = the sign
;;   of the result if the exponent is an integer
;; Keeps: DE, IY
ExamineExponent = $3182

;; Gives the number pi.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: BC, HL, IX, IY
SetPi = $31A3

;; The number pi.
Pi = $31A9

;; Sets the unit for the angles.
;; In: A = 0 for radians, another number for degrees
;; Keeps: A, F, BC, DE, HL, IX, IY
SetAngleUnit = $31AE

;; Gives the cosine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
Cosine = $31B2

;; Gives the sine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
Sine = $31BC

;; 1 divided by pi.
OneByPi = $321D

;; 1 divided by 180.
OneBy180 = $3222

;; A degree in radians.
Degree = $3227

;; A radian in degrees.
Radian = $322C

;; Gives the tangent of an angle, as the sine divided by the cosine.
;; In: HL = the angle
;; Out: carry = set; clear if the angle or the result is too large
Tangent = $3231

;; Gives the angle for a tangent.
;; In: HL = the tangent
;; Out: carry = set
Arctangent = $3241

;; Adds up a series in the odd powers of a number x, but for the last factor x. The series follows the call as for
;; <SumSeries>.
;; In: HL = the number x
;; Out: HL = the sum's address, the same; DE = <Argument>, which is x
SumOddSeries = $32A9

;; Adds up a series in the powers of a number: a, times the number, plus b, times the number, plus c, and so on. The
;; count of a, b, c and so on is in the byte after the call, and they follow it. The routine returns to what is after
;; them.
;; In: HL = the number
;; Out: HL = the sum's address, the same; DE = <Argument>
SumSeries = $32AC

;; Multiplies a number, and takes the nearest integer from the product.
;; In: HL = the number; DE = the factor
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
Reduce = $32D4

;; The same as <Reduce>, but adds 0.5 to the product first if zero is clear.
;; In: HL = the number; DE = the factor; zero = clear to add 0.5
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
ReduceAndShift = $32D5

;; Divides 1 by a number.
;; In: HL = the number
;; Out: carry = set if the result fits
;; Keeps: HL (but not always on a 464 when the result is too large)
Reciprocal = $32FD

;; Tests whether a number is so close to 0 that a function's result is simple.
;; In: HL = the number; B = an exponent of 2, less than 0
;; Out: carry = set if the number is 2^B or more, without regard to the sign; then A = its exponent
;; Keeps: BC, DE, HL, IY
TestSize = $3307

;; Copies a number to <SavedNumber>.
;; In: HL = the number
;; Out: HL = <SavedNumber>; DE = the number
;; Keeps: BC, IX, IY
SaveNumber = $330F

;; Copies a number to <Factor>.
;; In: HL = the number
;; Out: HL = <Factor>; DE = the number
;; Keeps: BC, IX, IY
CopyToFactor = $3316

;; Copies a number to <Factor>.
;; In: DE = the number
;; Out: HL = <Factor>
;; Keeps: BC, DE, IX, IY
CopyDeToFactor = $3317

;; Squares a number, and keeps what it was.
;; In: HL = the number
;; Out: carry = set if the result fits; <Argument> = the number as it was
;; Keeps: HL (but not always when the result is too large)
Square = $331D

;; Gives the number 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: BC, DE, HL, IX, IY
SetOne = $3328

;; The number 1.
One = $3332

;; Subtracts a real number from another.
;; In: HL = the number; DE = what is subtracted
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
Subtract = $3337

;; Subtracts the other way round.
;; In: HL = what is subtracted, and the result's place; DE = the number to subtract from
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
SubtractFrom = $333B

;; Adds two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
Add = $333F

;; Adds two real numbers, one of them with the other sign if wanted.
;; In: HL = one, and the result's place; DE = the other; A = 0 for no change, 1 to change the sign of the one at DE, and
;;   $80 to change that of the one at HL
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
AddWithSigns = $3340

;; Multiplies a real number by ten.
;; In: HL = the number
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
MultiplyByTen = $3412

;; Multiplies two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
Multiply = $3415

;; Multiplies two mantissas.
;; In: IX, IY = the numbers, with the highest bit of the one at IX set
;; Out: DE, HL = the higher 32 bits of the product; C = the next eight
;; Keeps: IX, IY
MultiplyMantissas = $3450

;; Multiplies the mantissa at IX by a byte, and adds the product so far, shifted to the right.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product; C = the eight bits below it
;; Keeps: IX, IY
MultiplyByte = $346C

;; The same as <MultiplyByte>, and faster if the byte is 0.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product
;; Keeps: IX, IY
MultiplyByteOrZero = $3493

;; Divides a real number by ten.
;; In: HL = the number
;; Out: carry = set
;; Keeps: HL
DivideByTen = $349B

;; Divides a real number by another.
;; In: HL = the number, and the result's place; DE = what to divide it by
;; Out: carry = set if it could be done; otherwise the result is the largest number, and zero = set if the divisor is 0
;; Keeps: HL (but not always on a 464 when the result is too large)
Divide = $349E

;; Gives eight bits of a quotient of mantissas.
;; In: DE, HL = the dividend; carry = the bit above it; B = the highest byte of the divisor, with its highest bit
;;   set; IY = the divisor
;; Out: C = the bits; DE, HL = what is left of the dividend, shifted; carry = the bit above it
;; Keeps: B, IX, IY
DivideForByte = $3507

;; Compares two mantissas.
;; In: DE, HL = one; B = the highest byte of the other, with its highest bit set; IY = the other
;; Out: carry = clear if the first one is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareMantissas = $3532

;; Adds the exponents for a product or a quotient, and sets the highest bit of the mantissa at IX.
;; In: IX, IY = the numbers; A = the second exponent byte: less 1 for a product, and negated for a quotient
;; Out: carry = set if the sum fits; then A = the result's exponent byte plus 1 for a quotient, with 0 for 256;
;;   otherwise zero = set if the result is 0; B = the result's sign in bit 7
;; Keeps: DE, HL, IX, IY
AddExponents = $3548

;; Gives a number's exponent of 2.
;; In: HL = the number
;; Out: A = the exponent, and carry = set; for the number 0, A = 0, carry = clear and zero = set; IX = the number
;; Keeps: BC, DE, HL, IY
GetExponent = $356C

;; Multiplies a real number other than 0 by a power of two.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits; clear if not, and then it is the largest number, but
;;   <LargestWithSign> can leave the carry set for a negative one
;; Keeps: C, DE, HL
ScaleByPowerOfTwo = $3578

;; Multiplies a real number other than 0 by a power of two.
;; In: IX = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits; clear if not, and then it is the largest number, but
;;   <LargestWithSign> can leave the carry set for a negative one
;; Keeps: C, DE, HL
ScaleAtIx = $357B

;; Makes a number the largest one, with the same sign.
;;
;; It has no `RET`, so it goes on into <Compare>. The carry is clear then for a positive number, but a negative one is
;; less than most at DE, and leaves it set.
;; In: IX = the number; HL = the same; DE = any number
;; Out: A, carry, zero = what <Compare> gives; IX = HL; IY = DE
;; Keeps: C, DE, HL
LargestWithSign = $3594

;; Compares two real numbers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL
Compare = $359A

;; Compares two real numbers.
;; In: IX = one; IY = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
CompareAtIx = $35A0

;; Gives -1 or 1 for a sign.
;; In: A = the sign in bit 7
;; Out: A = -1 and carry = set if bit 7 is 1, and A = 1 if it is 0
;; Keeps: BC, DE, HL, IX, IY
SignOfBit7 = $35D8

;; Gives -1 or 1 for the sign of a real number.
;; In: IX = the number
;; Out: A = -1 and carry = set if it is negative, and A = 1 if not
;; Keeps: BC, DE, HL, IX, IY
SignAtIx = $35DD

;; Gives the sign of a real number.
;; In: HL = the number
;; Out: A = 1, 0 or -1, with negative and carry = set for -1, and zero = set for 0; IX = the number
;; Keeps: BC, DE, HL, IY
GetSign = $35E8

;; Changes the sign of a real number.
;; In: HL = the number
;; Out: IX = the number
;; Keeps: BC, DE, HL, IY
Negate = $35F8

;; Changes the sign of a real number.
;; In: IX = the number
;; Keeps: BC, DE, HL, IX, IY
NegateAtIx = $35FB

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL, IX = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: IX, IY
TruncateAtIx = $3604

;; Loads a mantissa, shifted to the right by up to 33 places.
;; In: HL = the number; A = the number of places, more than 33 for 33
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
LoadShifted = $363D

;; The same as <LoadShifted> for up to 33 places.
;; In: HL = the number; A = the number of places
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
LoadShiftedAtMost33 = $3643

;; Shifts a mantissa to the left until its highest bit is 1.
;; In: DE, HL = the mantissa; C = the eight bits below it; A = the exponent byte
;; Out: DE, HL, C = the shifted one; A = the new exponent byte, 0 if the number is 0 or too small
;; Keeps: B, IX, IY
Normalize = $3673

;; Makes a real number of a mantissa in its place.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: HL (but not always on a 464 when the result is too large), IY
FromMantissa = $36A1

;; Normalizes, rounds and stores a result.
;; In: DE, HL = the mantissa; C = the eight bits below it; B = the sign in bit 7; IX = the result, with its exponent
;;   byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
NormalizeAndStore = $36B1

;; Rounds and stores a result.
;; In: DE, HL = the mantissa, with its highest bit set; C = the eight bits below it; B = the sign in bit 7; IX = the
;;   result, with its exponent byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
RoundAndStore = $36BA

;; Makes the result 0.
;; In: IX = the result
;; Out: carry = set; HL = the result
;; Keeps: BC, DE, IX, IY
StoreZero = $36E6

;; Makes the result the largest number.
;; In: IX = the result
;; Out: carry = clear; zero = clear; negative = set
;; Keeps: C, DE, HL, IX, IY
StoreLargestPositive = $36EC

;; Makes the result the largest number, with a sign.
;; In: IX = the result; B = the sign in bit 7
;; Out: carry = clear; zero = clear; negative = set
;; Keeps: BC, DE, HL, IX, IY
StoreLargest = $36EE

;; Splits an integer for printing it, as <ToDecimal> does it for a real number.
;; In: HL = the integer
;; Out: HL = the integer without its sign; B = the sign in bit 7; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: D, IX, IY
SplitInteger = $3708

;; The same for an integer without a sign.
;; In: HL = the integer
;; Out: B = 0, the sign; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: A, F, D, HL, IX, IY
SplitUnsigned = $370E

;; Sets the number of bytes and the exponent for <SplitInteger>.
;; Out: C = 2; E = 0
;; Keeps: A, F, B, D, HL, IX, IY
SetTwoBytes = $3710

;; Gives an integer its sign.
;; In: HL = the integer without a sign; B = the sign in bit 7
;; Out: carry = set if it is from -32768 to 32767; HL = the integer
;; Keeps: BC, DE, IX, IY
JoinInteger = $3715

;; Adds two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the sum fits; HL = the sum
;; Keeps: BC, DE, IX, IY
AddIntegers = $3728

;; Subtracts an integer the other way round.
;; In: HL = what is subtracted; DE = the integer to subtract from
;; Out: carry = set if the result fits; HL = the result; DE = what is subtracted
;; Keeps: BC, IX, IY
SubtractIntegerFrom = $3730

;; Subtracts an integer from another.
;; In: HL = the integer; DE = what is subtracted
;; Out: carry = set if the result fits; HL = the result
;; Keeps: BC, DE, IX, IY
SubtractIntegers = $3731

;; Multiplies two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the product fits; HL = the product
;; Keeps: C, IX, IY
MultiplyIntegers = $3739

;; Drops the signs of two integers.
;; In: HL = one; DE = the other
;; Out: HL, DE = the integers without signs; B = the sign of their product in bit 7
;; Keeps: C, IX, IY
DropSigns = $3745

;; Multiplies two integers without signs.
;; In: HL = one; DE = the other
;; Out: carry = clear if the product is less than 65536; HL = the product
;; Keeps: BC, IX, IY
MultiplyUnsigned = $3750

;; Divides an integer by another, and drops the fraction.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the result fits; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: C, IX, IY
DivideIntegers = $377A

;; Gives what is left of an integer divided by another. It has the sign of the first one.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: IX, IY
Modulo = $3781

;; Divides two integers without regard to their signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the divisor isn't 0; HL = the result; DE = what is left; B = the result's sign in bit 7
;; Keeps: C, IX, IY
DivideWithoutSigns = $3789

;; Divides two integers without signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set, HL = the result, DE = what is left; for a divisor of 0, carry = clear and zero = set
;; Keeps: BC, IX, IY
DivideUnsigned = $378C

;; Drops the sign of an integer.
;; In: HL = the integer
;; Out: HL = the integer without its sign
;; Keeps: BC, DE, IX, IY
DropSign = $37D1

;; Changes the sign of an integer.
;; In: HL = the integer
;; Out: carry = set; clear for -32768, which has no opposite; HL = the result
;; Keeps: BC, DE, IX, IY
NegateInteger = $37D4

;; Gives the sign of an integer.
;; In: HL = the integer
;; Out: A = -1 with negative and carry = set if it is negative; A = 0 and zero = set if its low byte is 0, which is so
;;   for 0 but also for 256, 512 and so on; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
SignOfInteger = $37E0

;; Compares two integers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
CompareIntegers = $37E9

.endscope

.scope Font continued

;; The 256 characters, with <ROWS> bytes each, a row each from the top. The codes below the space are the ones that
;; print only after <Text::CONTROL_GRAPHIC>. From the space to $7E they are those of ASCII, with an arrow for the caret;
;; above them come graphics.
Characters = $3800

.endscope


;; The last byte for programs, before the ROMs take some for themselves.
MEMORY_TOP = $ABFF

;; The firmware's variables, all of which are cleared at the start of a program.
FIRMWARE_VARIABLES = $B100

;; Where <Kernel::PendingEvents> and the variables after it are.
KERNEL_VARIABLES = $B100

.scope Kernel continued

;; The queue of asynchronous events that wait for the end of an interrupt: the first one's block, whose high byte is 0
;; for none.
PendingEvents = $B100

;; The last one of <PendingEvents>.
LastPendingEvent = $B102

;; What the interrupt's end has to do: <TICKER_DUE>, <EVENTS_PENDING> and <EVENTS_RUNNING>.
InterruptFlags = $B104

;; The program's stack while events run.
SavedStack = $B105

;; The stack of <RunPendingEvents>.
EventStack = $B107

;; The end of <EventStack>: its first use is below it.
EventStackTop = $B187

;; The time, low half first, in 300ths of a second.
TimeLow = $B187

;; The time's high half.
TimeHigh = $B189

;; The carry of the time, about every 166 days.
TimeOverflow = $B18B

;; The first frame flyback block, or 0.
FrameFlyChain = $B18C

;; The first fast ticker block, or 0.
FastTickerChain = $B18E

;; The first `Ticker`, or 0.
TickerChain = $B190

;; The interrupts until the next fiftieth of a second.
InterruptsToTick = $B192

;; The queue of synchronous events: the first one's block, whose high byte is 0 for none.
SynchronousEvents = $B193

;; The class of the synchronous event that runs, with its priority, or 0; and <EVENTS_DISABLED>.
CurrentPriority = $B195

;; The external command that <FindCommand> looks for.
CommandName = $B196

;; The first four bytes that <LogExtension> was given, or 0.
ExtensionChain = $B1A6

;; The upper ROM's number.
UpperRom = $B1A8

.endscope


;; Where <Kernel::UpperRom> and the variables after it are.
ROM_VARIABLES = $B1A8

.scope Kernel continued

;; The foreground program's entry. The byte after it is <ForegroundRom>, so the two are what <Restart18> needs.
ForegroundEntry = $B1A9

;; The foreground program's ROM.
ForegroundRom = $B1AB

;; Where the memory of each background ROM starts, by the ROM's number: from 0 on, or on the 464 from 1 on.
BackgroundMemory = $B1AC

.endscope


;; Where <Screen::Mode> and the variables after it are.
SCREEN_VARIABLES = $B1C8

.scope Screen continued

;; The screen mode, 0 to 2.
Mode = $B1C8

;; How far into each of its 2K blocks the screen starts.
ScreenOffset = $B1C9

;; The high byte of the screen's address, $C0 or another multiple of $40.
ScreenBase = $B1CB

;; A jump to the routine for the write mode: <FillPixels>, <XorPixels>, <AndPixels> or <OrPixels>.
PixelWriter = $B1CC

;; The masks of a byte's pixels in the mode, the leftmost first.
PixelMasks = $B1CF

;; The frames that the second colors are shown for.
SecondColorTime = $B1D7

;; The frames that the first colors are shown for.
FirstColorTime = $B1D8

;; The gate array's numbers of the second colors, the border's first.
SecondColors = $B1D9

;; The gate array's numbers of the first colors, the border's first.
FirstColors = $B1EA

;; 0 if the first colors are shown next, and $FF if the second are.
SecondAreNext = $B1FB

;; Not 0 if a color has been set and isn't shown yet.
ColorsChanged = $B1FC

;; The frames until the colors change.
FlashCount = $B1FD

;; The frame flyback block of <FlashInks>.
FlashEvent = $B1FE

;; Minus the number of pixels in a byte, while <HorizontalLine> draws.
MinusPixels = $B207

.endscope


;; Where <Text::CurrentStream> and the variables after it are.
STREAM_VARIABLES = $B20C

.scope Text continued

;; The stream that is selected.
CurrentStream = $B20C

;; The states of the eight streams, each a copy of the variables from <CursorPosition> to <GraphicCharacters>. The
;; selected stream's is out of date.
StreamStates = $B20D

;; The cursor's row and column on the screen. A selected stream's state starts here.
CursorPosition = $B285

.endscope


;; Where <Text::CursorPosition> and the variables after it are.
WINDOW_VARIABLES = $B285

.scope Text continued

;; 0 if the window is the whole screen.
PartialWindow = $B287

;; The window's top row and left column.
WindowStart = $B288

;; The window's bottom row and right column.
WindowEnd = $B28A

;; How many rows the window has rolled down, less those that it has rolled up.
RollCount = $B28C

;; The cursor: <CURSOR_DISABLED> and <CURSOR_OFF>.
Flags = $B28D

;; 0 if the display is off.
DisplayOn = $B28E

.endscope


;; Where <Text::Pen> and the variables after it are.
TEXT_VARIABLES = $B28F

.scope Text continued

;; The encoded ink of the characters.
Pen = $B28F

;; The encoded ink behind them. It must follow <Pen>.
Paper = $B290

;; <DrawOpaque> or <DrawTransparent>.
BackgroundRoutine = $B291

;; Not 0 if characters go to the graphics cursor.
GraphicCharacters = $B293

;; The first character of the program's own table, and $FF; or, without a table, a high byte of 0.
UserMatrixFirst = $B294

;; The address of the program's own table of matrices.
UserMatrixTable = $B296

;; A character's masks while it is drawn, or its matrix while it is read.
PixelBuffer = $B298

;; How many characters are in <ControlBuffer>. It must come before it.
ControlCount = $B2B8

;; A control code and the parameters that have come.
ControlBuffer = $B2B9

;; What the 32 control codes do, as <FirstControls>.
Controls = $B2C3

.endscope


;; Where <Graphics::OriginX> and the variables after it are.
GRAPHICS_VARIABLES = $B328

.scope Graphics continued

;; The origin's x, in points from the screen's left.
OriginX = $B328

;; The origin's y, in points from the screen's bottom.
OriginY = $B32A

;; The graphics position's x, from the origin.
PositionX = $B32C

;; The graphics position's y, from the origin.
PositionY = $B32E

;; The window's left column, in pixels.
WindowLeft = $B330

;; The window's right column, in pixels.
WindowRight = $B332

;; The window's top line, counted from the screen's bottom.
WindowTop = $B334

;; The window's bottom line, counted from the screen's bottom.
WindowBottom = $B336

;; The encoded ink to draw with.
Pen = $B338

;; The encoded ink of the background.
Paper = $B339

;; The matrix of the character that <WriteCharacter> draws.
CharacterMatrix = $B33A

;; What the other coordinate changes by from run to run, 1 or -1.
LineStep = $B33A

;; The points in each run of a line, or one less than that.
LineRunPoints = $B33C

;; How many of the runs have a point more.
LineRemainder = $B33E

;; The number of runs.
LineRuns = $B340

;; The x where the next run of a line starts.
LineX = $B342

.endscope


;; Where <Graphics::LineX> and the variables after it are.
LINE_VARIABLES = $B342

.scope Graphics continued

;; The y where the next run of a line starts.
LineY = $B344

;; $FF if the runs are horizontal, 0 if they are vertical.
LineIsWide = $B346

.endscope


;; Where <Keyboard::NormalKeys> and the variables after it are.
KEYBOARD_VARIABLES = $B34C

.scope Keyboard continued

;; The characters of the keys without shift and control. The four tables must follow each other.
NormalKeys = $B34C

;; The characters of the keys with shift.
ShiftedKeys = $B39C

;; The characters of the keys with control.
ControlKeys = $B3EC

;; Which keys repeat: a byte for each row.
RepeatingKeys = $B43C

;; The strings of the tokens, each after its length, unless a program gives them another place.
ExpansionBuffer = $B446

;; The number of the next character of a token's string that is being read, and then the token, or 0 for none.
ExpansionPosition = $B4DE

;; The character that was put back, or <NO_CHARACTER>.
ReturnedCharacter = $B4E0

;; Where the strings are.
ExpansionStart = $B4E1

;; The end of the space for them.
ExpansionLimit = $B4E3

;; The end of the last string.
ExpansionEnd = $B4E5

;; $FF if the shift lock is on, or 0.
ShiftLock = $B4E7

;; $FF if the caps lock is on, or 0. It must follow <ShiftLock>.
CapsLock = $B4E8

;; The scans between a key's repeats.
RepeatSpeed = $B4E9

;; The scans before a key repeats.
RepeatDelay = $B4EA

;; The keys that are down, a byte for each row with a 1 for each. In <SHIFT_ROW>, <ScanKeys> sets the
;; shift and control keys that are down before it compares the rows, so that they are never new.
KeyRows = $B4EB

;; The rows as they were last read, with a 0 for a key that is down.
RowsRead = $B4F5

;; The keys that are down in the scan that is being done.
RowsNow = $B4FF

;; The scans until the last key repeats.
RepeatCount = $B509

;; The row and the bit of the last key.
RepeatKey = $B50A

;; Not 0 if the break event is enabled.
BreakIsArmed = $B50C

;; The break event's block.
BreakEvent = $B50D

;; The keys that have been pressed: the row, with <SHIFT_DOWN> and <CONTROL_DOWN>, and the bit of each.
KeyBuffer = $B514

;; The free entries of <KeyBuffer>, plus 1.
FreeKeysPlus1 = $B53C

;; The entry of the last key that was put into the buffer. It must follow <FreeKeysPlus1>.
PutEntry = $B53D

;; The keys in the buffer, plus 1.
KeysPlus1 = $B53E

;; The entry of the last key that was taken out. It must follow <KeysPlus1>.
GetEntry = $B53F

;; The keys in the buffer.
KeysWaiting = $B540

;; The address of the characters without shift and control.
NormalTable = $B541

;; The address of the characters with shift.
ShiftedTable = $B543

;; The address of the characters with control.
ControlTable = $B545

;; The address of the table of repeating keys.
RepeatTable = $B547

.endscope

.scope Sound continued

;; The channels whose sound has ended while <ContinueSounds> runs, and that have another one waiting.
EndedChannels = $B550

;; The channels that <Hold> has stopped, and those that have just started a sound.
HeldChannels = $B551

.endscope


;; Where <Sound::ActiveChannels> and the variables after it are.
SOUND_VARIABLES = $B552

.scope Sound continued

;; The channels that sound.
ActiveChannels = $B552

;; The interrupts until the pauses are counted.
TickCount = $B553

;; Not 0 while <SoundEvent> is waiting or running, or on the 664 and 6128 something else changes the channels.
EventIsBusy = $B554

;; The event block of <ContinueSounds>.
SoundEvent = $B555

;; The three `Channel`s, with their queues.
Channels = $B55C

;; What the sound chip's mixer register has.
MixerBits = $B619

;; The 15 volume envelopes.
VolumeEnvelopes = $B61A

;; The 15 tone envelopes.
ToneEnvelopes = $B70A

.endscope


;; Where <Cassette::MessagesOff> and the variables after it are.
CASSETTE_VARIABLES = $B800

.scope Cassette continued

;; 0 if the messages are on.
MessagesOff = $B800

;; Not 0 if a file's line on the screen has gone on in the next one.
LineIsOver = $B801

;; The file for reading: its state: 0 for closed, or <FILE_OPENED> and so on.
InputState = $B802

;; The file for reading: its buffer.
InputBuffer = $B803

;; The file for reading: its position in the buffer.
InputPosition = $B805

;; The file for reading: its name. The header starts here.
InputName = $B807

;; The file for reading: its block number, from 1.
InputBlock = $B817

;; The file for reading: its mark of the last block: not 0 for it.
InputLast = $B818

;; The file for reading: its type.
InputType = $B819

;; The file for reading: its length of the data in the block.
InputLength = $B81A

;; The file for reading: its address of the data.
InputLocation = $B81C

;; The file for reading: its mark of the first block: not 0 for it.
InputFirst = $B81E

;; The file for reading: its length of the whole file.
InputTotal = $B81F

;; The file for reading: its address where the program starts.
InputEntry = $B821

;; The file for reading: its bytes of the header that a program can use.
InputSpare = $B823

;; The file for writing: its state: 0 for closed, or <FILE_OPENED> and so on.
OutputState = $B847

;; The file for writing: its buffer.
OutputBuffer = $B848

;; The file for writing: its position in the buffer.
OutputPosition = $B84A

;; The file for writing: its name. The header starts here.
OutputName = $B84C

;; The file for writing: its block number, from 1.
OutputBlock = $B85C

;; The file for writing: its mark of the last block: not 0 for it.
OutputLast = $B85D

;; The file for writing: its type.
OutputType = $B85E

;; The file for writing: its length of the data in the block.
OutputLength = $B85F

;; The file for writing: its address of the data.
OutputLocation = $B861

;; The file for writing: its mark of the first block: not 0 for it.
OutputFirst = $B863

;; The file for writing: its length of the whole file.
OutputTotal = $B864

;; The file for writing: its address where the program starts.
OutputEntry = $B866

;; The file for writing: its bytes of the header that a program can use.
OutputSpare = $B868

;; The header that was read last: its name. The header starts here.
HeaderRead = $B88C

;; The header that was read last: its block number, from 1.
BlockRead = $B89C

;; The header that was read last: its mark of the last block: not 0 for it.
LastRead = $B89D

;; The header that was read last: its type.
TypeRead = $B89E

;; The header that was read last: its length of the data in the block.
LengthRead = $B89F

;; The header that was read last: its address of the data.
LocationRead = $B8A1

;; The header that was read last: its mark of the first block: not 0 for it.
FirstRead = $B8A3

;; The header that was read last: its length of the whole file.
TotalRead = $B8A4

;; The header that was read last: its address where the program starts.
EntryRead = $B8A6

;; The header that was read last: its bytes of the header that a program can use.
SpareRead = $B8A8

;; Which file has used the recorder last: <USES_INPUT>, <USES_OUTPUT> or 0.
TapeUser = $B8CC

;; The byte after the leader of the present record.
SyncByte = $B8CD

;; The level that a bit's first pulse waits for, in bit 7 of the low byte, and in the high byte the time that parts zero
;; bits from one bits.
ReadLevel = $B8CE

;; The length of half of the bit that <WriteBit> writes next, in units of four microseconds.
WriteLength = $B8D0

;; The precompensation, in units of four microseconds.
WritePrecompensation = $B8D1

;; The length of half a zero bit, in units of four microseconds.
WriteZeroLength = $B8D2

;; The checksum of the present piece.
Checksum = $B8D3

.endscope


;; Where <Editor::CopyCursorHit> and the variables after it are.
EDITOR_VARIABLES = $B8DC

.scope Editor continued

;; $FF if a character was printed at the copy cursor's place since it was last set to 0.
CopyCursorHit = $B8DC

;; Not 0 if characters are written over the old ones, and 0 if they are inserted.
Overwriting = $B8DD

;; The copy cursor's row and column, both 0 if there is none.
CopyCursor = $B8DE

.endscope


;; Where <Math::Seed> and the variables after it are.
MATH_VARIABLES = $B8E4

.scope Math continued

;; The low half of the last random number.
Seed = $B8E4

;; The high half of the last random number.
SeedHigh = $B8E6

;; A number that a function needs again.
SavedNumber = $B8E8

;; What a series gets as its argument, from <SumOddSeries>, and other passing results.
Argument = $B8ED

;; What <SumSeries> multiplies with, and other passing results.
Factor = $B8F2

;; 0 if angles are in radians, and another number if they are in degrees.
AngleUnit = $B8F7

.endscope


;; Where the high kernel is in the RAM. Its jump block starts it.
HIGH_KERNEL = $B900

.scope Kernel continued

;; Inherit: <EnableUpperRom>
;; Also: KL_U_ROM_ENABLE (SOFT968)
EnableUpperRomEntry = $B900

;; Inherit: <DisableUpperRom>
;; Also: KL_U_ROM_DISABLE (SOFT968)
DisableUpperRomEntry = $B903

;; Inherit: <EnableLowerRom>
;; Also: KL_L_ROM_ENABLE (SOFT968)
EnableLowerRomEntry = $B906

;; Inherit: <DisableLowerRom>
;; Also: KL_L_ROM_DISABLE (SOFT968)
DisableLowerRomEntry = $B909

;; Inherit: <RestoreRoms>
;; Also: KL_ROM_RESTORE (SOFT968)
RestoreRomsEntry = $B90C

;; Inherit: <SelectRom>
;; Also: KL_ROM_SELECT (SOFT968)
SelectRomEntry = $B90F

;; Inherit: <GetRom>
;; Also: KL_CURR_SELECTION (SOFT968)
GetRomEntry = $B912

;; Inherit: <ProbeRom>
;; Also: KL_PROBE_ROM (SOFT968)
ProbeRomEntry = $B915

;; Inherit: <DeselectRom>
;; Also: KL_ROM_DESELECT (SOFT968)
DeselectRomEntry = $B918

;; Inherit: <CopyUp>
;; Also: KL_LDIR (SOFT968)
CopyUpEntry = $B91B

;; Inherit: <CopyDown>
;; Also: KL_LDDR (SOFT968)
CopyDownEntry = $B91E

;; Tests whether a synchronous event waits that has a higher priority than the one that runs.
;; Out: carry = set if there is one
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_POLL_SYNCHRONOUS (SOFT968)
PollSynchronous = $B921

;; Takes an interrupt, 300 times a second or from a device.
;;
;; The gate array ends its interrupt when it is taken. A device goes on with its own, so when interrupts are let in for
;; a moment here, with the carry of AF' set, one that comes at once is a device's, and goes to <ExternalInterrupt>.
;; Keeps: A, F, BC, DE, HL, IX, IY
Interrupt = $B939

;; Goes on with an interrupt that came from a device: calls <ExternalInterrupt>, with the lower ROM off.
DeviceInterrupt = $B970

;; Jumps to the routine in the lower 16K whose word is in HL.
;; In: HL = the address, bit 14 set to turn the lower ROM off, and bit 15 the upper ROM
LowJumpHl = $B97C

;; Goes on with <Restart08>: jumps to a routine by the word after the restart.
LowJump = $B982

.endscope

.scope Kernel continued
.scope LowJump

RestoreRoms = $B99F

.endscope
.endscope

.scope Kernel continued

;; Calls a routine in any ROM or in the RAM.
;; In: HL = the routine; C = its ROM's number, or how the ROMs are to be
FarJumpHl = $B9B1

;; Calls the routine whose address and ROM are at HL.
;; In: HL = the address of the three bytes
FarCallIndirect = $B9B9

;; Goes on with <Restart18>: calls the routine whose address and ROM are at the word after the restart.
FarCall = $B9BF

.endscope

.scope Kernel continued
.scope FarCall

SelectRom = $B9D2

.endscope
.endscope

.scope Kernel continued

;; Calls a routine in another ROM of the program's own.
;; In: HL = the word, as after <Restart10>
;; Keeps: IY
SideJumpHl = $BA10

;; Goes on with <Restart10>: calls the routine in the upper ROM that the word after the restart says.
SideCall = $BA16

;; Goes on with <Restart28>: calls the routine at the word after the restart, with the lower ROM on, and turns it off
;; after that.
;;
;; It writes the address in its own `CALL`.
FirmJump = $BA2E

;; Turns the lower ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
EnableLowerRom = $BA4A

;; Turns the lower ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
DisableLowerRom = $BA54

;; Turns the upper ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
EnableUpperRom = $BA5E

;; Turns the upper ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
DisableUpperRom = $BA68

;; Turns the ROMs on or off as they were.
;; In: A = how they were, from the four routines before
;; Keeps: BC, DE, HL, IX, IY
RestoreRoms = $BA72

;; Chooses an upper ROM and turns it on.
;; In: C = its number
;; Out: C = the number of the one before, B = how the ROMs were: both for <DeselectRom>
;; Keeps: DE, HL, IX, IY
SelectRom = $BA7E

;; Gets what a ROM says of itself.
;; In: C = its number
;; Out: A = its kind, <ROM_KIND>; L = its mark; H = its version
;; Keeps: DE, IX, IY
ProbeRom = $BA83

;; Goes back to the upper ROM before, and turns the ROMs on or off as they were.
;; In: B, C = what <SelectRom> gave
;; Out: C = the number of the ROM that was selected
;; Keeps: A, F, DE, HL, IX, IY
DeselectRom = $BA8C

;; Gets the number of the upper ROM.
;; Out: A = its number
;; Keeps: F, BC, DE, HL, IX, IY
GetRom = $BAA2

;; Copies in the RAM with `LDIR`, with both ROMs off.
;; In: HL = from; DE = to; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDIR` leaves them
;; Keeps: A, IX, IY
CopyUp = $BAA6

;; Copies in the RAM with `LDDR`, with both ROMs off.
;; In: HL = the last byte to copy; DE = where it goes; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDDR` leaves them
;; Keeps: A, IX, IY
CopyDown = $BAAC

;; Runs the rest of the routine that calls this with both ROMs off, and then turns them back.
WithRomsOff = $BAB2

;; Goes on with <Restart20>: loads A from the RAM.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: F, BC, DE, HL, IX, IY
LoadFromRam = $BACB

;; Loads A from the RAM at IX, for the cassette's routines, with interrupts off.
;; In: IX = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL, IX, IY
LoadFromRamIx = $BADC

.endscope


;; The firmware jump block, with three bytes for each entry.
JUMP_BLOCK = $BB00

.scope Text continued

;; The indirection to <DrawCursor>, for drawing the cursor.
;; Also: TXT_DRAW_CURSOR (SOFT968)
DrawCursorJump = $BDCD

;; The indirection to <DrawCursor>, for taking the cursor away.
;; Also: TXT_UNDRAW_CURSOR (SOFT968)
UndrawCursorJump = $BDD0

;; The indirection to <DrawCharacter>, which puts a character on the screen.
;; Also: TXT_WRITE_CHAR (SOFT968)
WriteCharacterJump = $BDD3

;; The indirection to <RecognizeCharacter>, which finds the character at a place on the screen.
;; Also: TXT_UNWRITE (SOFT968)
ReadCharacterJump = $BDD6

;; The indirection to <OutputNow>, which prints a character or obeys a control code.
;; Also: TXT_OUT_ACTION (SOFT968)
OutputJump = $BDD9

.endscope

.scope Graphics continued

;; The indirection to <Plot>, which draws a point.
;; Also: GRA_PLOT (SOFT968)
PlotJump = $BDDC

;; The indirection to <Test>, which gets a point's ink.
;; Also: GRA_TEST (SOFT968)
TestJump = $BDDF

;; The indirection to <Line>, which draws a line.
;; Also: GRA_LINE (SOFT968)
LineJump = $BDE2

.endscope

.scope Screen continued

;; The indirection to <ReadPixel>, which gets a pixel's ink.
;; Also: SCR_READ (SOFT968)
ReadJump = $BDE5

;; The indirection to <WritePixels>, which writes pixels in the write mode.
;; Also: SCR_WRITE (SOFT968)
WriteJump = $BDE8

;; The indirection to <Clear>, which clears the screen when the mode is set.
;; Also: SCR_MODE_CLEAR (SOFT968)
ClearJump = $BDEB

.endscope

.scope Keyboard continued

;; The indirection to <TestBreak>, which looks for a break.
;; Also: KM_TEST_BREAK (SOFT968)
TestBreakJump = $BDEE

.endscope

.scope Machine continued

;; The indirection to <PrintWaiting>, which prints a character. A program can put another jump here.
;; Also: MC_WAIT_PRINTER (SOFT968)
PrintWaitingJump = $BDF1

.endscope


;; An upper ROM's first byte: 0 for one that a program starts in, 1 for one that adds commands, 2 for a further part of
;; the one before; $80 for the one on the board.
ROM_KIND = $C000

;; An upper ROM's first entry: its jump block follows the names' address.
ROM_ENTRY = $C006

