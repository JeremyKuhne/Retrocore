; rom: $0000-$3FFF sha256=ce133ea170940147f6c73d6c9f9e7a05be81fc8ff9aae8386011c47e593852bf
; data: $001F-$001F
; data: $0026-$0027
; data: $002B-$002B
; data: $003C-$003F
; data: $0096-$0097
; data: $058A-$0590
; data: $05C5-$05E4
; data: $0688-$06F8
; data: $0705-$0722
; data: $0738-$0775
; data: $07F1-$07F3
; data: $07F7-$080B
; data: $08DE-$0AB3
; data: $0ADD-$0ADF
; data: $0D99-$0DB8
; data: $1052-$1073
; data: $108D-$108F
; data: $1474-$14D3
; data: $14D8-$14E0
; data: $15E0-$15E2
; data: $1BB3-$1BB5
; data: $1BB9-$1BBB
; data: $1C3C-$1C45
; data: $1E6D-$1E74
; data: $1EEF-$1FE8
; data: $231B-$231E
; data: $2935-$29A5
; data: $2C72-$2CBC
; data: $2CEA-$2CF1
; data: $2F78-$2F7C
; data: $2F82-$2F86
; data: $30BC-$30C5
; data: $30F5-$3135
; data: $31EE-$3202
; data: $3220-$322E
; data: $3260-$326F
; data: $3274-$327E
; data: $329D-$32AB
; data: $3382-$33A0
; data: $33B4-$33C7
; data: $33EE-$3425
; data: $3800-$3FFF
; runs: $03A6-$0589 at $B900
; label: $03A6 Kernel::EnableUpperRomEntry
; label: $03A9 Kernel::DisableUpperRomEntry
; label: $03AC Kernel::EnableLowerRomEntry
; label: $03AF Kernel::DisableLowerRomEntry
; label: $03B2 Kernel::RestoreRomsEntry
; label: $03B5 Kernel::SelectRomEntry
; label: $03B8 Kernel::GetRomEntry
; label: $03BB Kernel::ProbeRomEntry
; label: $03BE Kernel::DeselectRomEntry
; label: $03C1 Kernel::CopyUpEntry
; label: $03C4 Kernel::CopyDownEntry
; label: $03C7 Kernel::PollSynchronous
; label: $03E7 Kernel::Interrupt
; label: $041E Kernel::DeviceInterrupt
; label: $042A Kernel::LowJumpHl
; label: $0430 Kernel::LowJump
; label: $044D Kernel::LowJump::RestoreRoms
; label: $045F Kernel::FarJumpHl
; label: $0467 Kernel::FarCallIndirect
; label: $046D Kernel::FarCall
; label: $0480 Kernel::FarCall::SelectRom
; label: $04BD Kernel::SideJumpHl
; label: $04C3 Kernel::SideCall
; label: $04DB Kernel::FirmJump
; label: $04F7 Kernel::EnableLowerRom
; label: $04FE Kernel::DisableLowerRom
; label: $0505 Kernel::EnableUpperRom
; label: $050C Kernel::DisableUpperRom
; label: $0516 Kernel::RestoreRoms
; label: $051F Kernel::SelectRom
; label: $0524 Kernel::ProbeRom
; label: $052D Kernel::DeselectRom
; label: $0543 Kernel::GetRom
; label: $0547 Kernel::CopyUp
; label: $054D Kernel::CopyDown
; label: $0553 Kernel::WithRomsOff
; label: $056C Kernel::LoadFromRam
; label: $057D Kernel::LoadFromRamIx
;; The names of the CPC 6128's firmware, $0000-$3FFF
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

;; The state of a file that is read or written as a whole.
FILE_DIRECT = 2

;; The row of the shift and the control key.
SHIFT_ROW = 2

;; The file for writing uses the recorder.
USES_OUTPUT = 2

;; An error: the tape has something else than the memory.
DIFFERENT_ERROR = 3

;; The bit of a channel's status for a sound that is held.
HELD_BIT = 3

;; The bit of <Kernel::CurrentPriority> that keeps the normal synchronous events waiting.
EVENTS_DISABLED = 5

;; The state of a file that is read or written by characters.
FILE_CHARACTERS = 5

;; The bit of <Kernel::InterruptFlags> that says that asynchronous events wait.
EVENTS_PENDING = 6

;; The bit of the flags in the scan for a new key in the escape key's row, except TAB: it may be a break.
MAY_BREAK = 6

;; The bit of <Kernel::InterruptFlags> that says that asynchronous events run.
EVENTS_RUNNING = 7

;; An error: the file isn't open, or is used in another way.
NOT_OPEN_ERROR = 14

;; The upper ROMs that are looked for: numbers 0 to 15.
ROM_COUNT = 16

;; A channel's status while it sounds.
SOUNDING = 16

;; The byte before data.
DATA_SYNC = 22

;; The entries after <LOW_JUMP_COUNT>, which leave the upper ROM as it is.
FIRM_JUMP_COUNT = 32

;; The bit for the shift key in an entry of <Keyboard::KeyBuffer>, and in <SHIFT_ROW>.
SHIFT_DOWN = 32

;; The byte before a header.
HEADER_SYNC = 44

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

;; The count of an event that is disarmed.
DISARMED = 192

;; The entries of the firmware jump block that turn the upper ROM off.
LOW_JUMP_COUNT = 203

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
RunAsynchronous = $0208

;; Calls an event's routine.
;; In: HL = the block
;; Keeps: IX, IY
;; Also: KL_DO_SYNC (SOFT968)
DoSync = $0219

;; Empties the queue of synchronous events, and lets events of any priority run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_SYNC_RESET (SOFT968)
ResetSync = $0227

;; Puts a synchronous event in the queue, after those of its priority or a higher one.
;; In: HL = the block's count; A = its class, or from <DoneSync> the priority before
;; Keeps: C, IX, IY
AddSync = $022E

;; Takes the first synchronous event out of the queue, if its priority is higher than that of the one that runs.
;; Out: carry = set if there is one; HL = its block; A = the priority before, for <DoneSync>
;; Keeps: BC, IX, IY
;; Also: KL_NEXT_SYNC (SOFT968)
NextSync = $0255

;; Ends a synchronous event after its routine: takes one from its count, and puts it in the queue again if it has more.
;;
;; There it goes by the priority before, not by its own: to the end if that is 0.
;; In: HL = the block; A = the priority before, from <NextSync>
;; Keeps: C, IX, IY
;; Also: KL_DONE_SYNC (SOFT968)
DoneSync = $0276

;; Disarms a synchronous event and takes it out of the queue.
;; In: HL = the block
;; Keeps: BC, IX, IY
;; Also: KL_DEL_SYNCHRONOUS (SOFT968)
DeleteSync = $0284

;; Disarms an event: kicks do nothing to it until its count is set to 0.
;; In: HL = the block
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: KL_DISARM_EVENT (SOFT968)
DisarmEvent = $028D

;; Keeps normal synchronous events waiting. Express ones still run.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_DISABLE (SOFT968)
DisableEvents = $0294

;; Lets normal synchronous events run again.
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KL_EVENT_ENABLE (SOFT968)
EnableEvents = $029A

;; Adds external commands, which BASIC has after a `|`, in front of those that are there.
;; In: BC = the table: the address of the names, and a jump for each; HL = four bytes for the kernel's use, not below a
;;   ROM
;; Keeps: A, F, BC, HL, IX, IY
;; Also: KL_LOG_EXT (SOFT968)
LogExtension = $02A0

;; Finds an external command: in the tables of <LogExtension>, and then in the foreground ROMs,
;; from ROM 0 on.
;;
;; A command that is in a foreground ROM starts that program at once.
;; In: HL = the name in the RAM, with bit 7 set in its last character
;; Out: carry = set if it is found; HL = its routine; C = the routine's ROM
;; Keeps: IX, IY
;; Also: KL_FIND_COMMAND (SOFT968)
FindCommand = $02B1

;; Looks for <CommandName> in a table of external commands.
;; In: BC = the table, or for one in a ROM B = 0 and C = the ROM
;; Out: carry = set if it is there; HL = the jump of the command; C = the ROM, or $FF
;; Keeps: IX, IY
SearchTable = $02F1

;; Lets all the background ROMs set themselves up, from the highest number down.
;; In: DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROMs took
;; Keeps: IX
;; Also: KL_ROM_WALK (SOFT968)
WalkRoms = $0326

;; Lets a background ROM set itself up, and adds its commands. Nothing happens if it is another kind of ROM.
;; In: C = the ROM's number, below <ROM_COUNT>; DE = the first byte that can be used; HL = the last
;; Out: DE, HL = the same, less what the ROM took
;; Keeps: IX
;; Also: KL_INIT_BACK (SOFT968)
InitializeRom = $0330

;; Looks for a block in a chain.
;; In: HL = the chain's address; DE = the block
;; Out: carry = set if it is there; HL = the address of the address of the block, or of the 0 at the end
;; Keeps: BC, DE, IX, IY
FindInChain = $0369

;; Puts a block at the end of a chain, unless it is there.
;; In: HL = the block; DE = the chain's address
;; Keeps: BC, IX, IY
AddToChain = $0379

;; Takes a block out of a chain.
;; In: HL = the block; DE = the chain's address
;; Out: carry = set if it was there, and then DE = the block + 1; clear if not, and DE = the block
;; Keeps: BC, IX, IY
RemoveFromChain = $0388

;; Chooses which of the 6128's 16K blocks of RAM are where.
;; In: A = one of the eight arrangements, 0 to 7
;; Out: A = the one before
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_BANK_SWITCH (SOFT968)
SetBanks = $0397

;; The high kernel as it is in the ROM.
HighKernelImage = $03A6

.endscope

;; The machine pack: the gate array, the video chip, the printer, the sound chip, and the starting of programs.
.scope Machine

;; Starts the computer afresh, from <Kernel::Reset>: sets up the 8255 and the 6845, and then BASIC, or the program in
;; ROM 0.
Restart = $0591

;; The 6845's registers 0 to 15 for the firmware's screen, 40 characters by 25, at 50 frames a second.
Crtc50Hz = $05C5

;; The same at 60 frames a second.
Crtc60Hz = $05D5

;; Starts the program in ROM 0, which is BASIC unless another ROM has that number, after the start-up message.
StartBasic = $05E5

;; Loads a program and starts it. If it can't be loaded, says so and starts the program from before, or the ROM 0
;; if that program was in the RAM with both ROMs off.
;; In: HL = the routine that loads it, which returns with carry = set if it is loaded and HL = its entry
;; Also: MC_BOOT_PROGRAM (SOFT968)
BootProgram = $05ED

;; Starts a program, with the firmware set up afresh.
;; In: HL = the program's entry; C = its ROM's number
;; Also: MC_START_PROGRAM (SOFT968)
StartProgram = $061C

;; Prints the start-up message, with the maker's name that the links on the board choose.
;; Keeps: C, DE, IX, IY
ShowStartMessage = $0677

;; The start-up message, after the maker's name. <Text::CONTROL_LOCATE> has the column and the row after it.
StartText = $0688

;; Prints that the program couldn't be loaded.
;; Keeps: BC, DE, IX, IY
ShowLoadFailed = $06F9

;; Prints a text.
;; In: HL = the text, which ends with a 0
;; Out: HL = the byte after the 0; A = 0
;; Keeps: BC, DE, IX, IY
PrintText = $06FC

;; What <ShowLoadFailed> prints.
LoadFailedText = $0705

;; Gets the name that the computer is sold under, by the three links on the board.
;; Out: HL = the name
;; Keeps: C, DE, IX, IY
GetMakerName = $0723

;; Returns, in place of a message.
;; Keeps: A, BC, DE, HL, IX, IY
ShowNothing = $0737

;; The names for <GetMakerName>. The first one is never used.
MakerNames = $0738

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
SetInks = $078C

;; Tells the gate array the color of one ink, or the border's.
;; In: C = the ink, or <GateArray::BORDER>; HL = the color's address; B = the gate array's port
;; Out: A = what the gate array was told
;; Keeps: BC, DE, HL, IX, IY
SetInk = $07AA

;; Waits for the frame flyback, or returns at once in it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: MC_WAIT_FLYBACK (SOFT968)
WaitFlyback = $07B4

;; Tells the 6845 where the screen is in the memory.
;; In: A = the high byte of its address, of which bits 6 and 7 count; HL = the offset, of which bits 1 to 10 count
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SCREEN_OFFSET (SOFT968)
SetScreenOffset = $07C0

;; Puts <PrintWaiting> in its place, and from the 664 on, the standard printer translations.
;; Keeps: A, IX, IY
;; Also: MC_RESET_PRINTER (SOFT968)
ResetPrinter = $07E0

;; The indirection of this pack, for <CopyJumps>.
PrinterJumps = $07F1

;; The standard translations for <SetPrintTranslation>: how many there are, and then pairs of a character of the
;; computer and what goes to the printer for it, which are the national characters of ISO 646.
PrinterCodes = $07F7

;; Sets which other codes go to the printer for some characters.
;; In: HL = the table in the RAM: how many pairs, up to 20, and then the pairs, a character and its code, or $FF for
;;   none
;; Out: carry = set if the table isn't too long
;; Keeps: IX, IY
;; Also: MC_PRINT_TRANSLATION (SOFT968)
SetPrintTranslation = $080C

;; Prints a character, or what <PrinterTranslations> has for it.
;; In: A = the character
;; Out: carry = set if it was sent; clear if the printer was busy for too long, or if the character isn't printed
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $081B

;; Sends a character to the printer when it is ready, or gives up after about 0.4 seconds. The indirection
;; `MC WAIT PRINTER` comes here.
;; In: A = the character
;; Out: carry = set if it was sent
;; Keeps: DE, HL, IX, IY
PrintWaiting = $0835

;; Sends a character to the printer, which has to be ready.
;; In: A = the character, of which the printer gets seven bits
;; Out: carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: MC_SEND_PRINTER (SOFT968)
SendPrinter = $0844

;; Tests whether the printer is busy.
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: MC_BUSY_PRINTER (SOFT968)
TestPrinterBusy = $0858

;; Sets a register of the sound chip.
;; In: A = the register; C = the value
;; Keeps: DE, HL, IX, IY
;; Also: MC_SOUND_REGISTER (SOFT968)
SetSoundRegister = $0863

;; Reads all ten rows of keys through the sound chip.
;; In: HL = ten bytes for the rows as they are read, with those of the time before; DE = ten bytes for the keys
;; Out: HL, DE = the bytes after; the ten bytes that DE pointed to have a 1 for each key that was down this time or the
;;   time before
;; Keeps: IX, IY
ScanKeyboard = $0883

;; Writes the firmware jump block afresh.
;; Keeps: IX, IY
;; Also: JUMP_RESTORE (SOFT968)
RestoreJumps = $08BD

;; The routines of the firmware jump block, in its order.
JumpBlockRoutines = $08DE

;; Copies a pack's indirections to their place in the RAM.
;; In: HL = how many bytes, where they go, and the bytes
;; Keeps: A, IX, IY
CopyJumps = $0AB4

.endscope

;; The screen pack: addresses, inks and colors, and the moving and filling of parts of the screen.
.scope Screen

;; Sets the screen up: the first colors, the screen at $C000, and mode 1, empty.
;; Keeps: IX, IY
;; Also: SCR_INITIALISE (SOFT968)
Initialize = $0ABF

;; Sets the indirections, the write mode and the colors to their start. The mode and what is on the screen stay.
;; Keeps: IX, IY
;; Also: SCR_RESET (SOFT968)
Reset = $0AD0

;; The screen pack's indirections, for <Machine::CopyJumps>.
ScreenJumps = $0ADD

;; Sets the mode, and clears the screen. The text streams and the graphics get their first windows, and keep their inks
;; as far as the new mode has them.
;; In: A = the mode, 0 to 2; with 3 nothing happens
;; Keeps: IX, IY
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $0AE9

;; Gets the mode.
;; Out: A = the mode; carry = set in mode 0; zero = set in mode 1
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_GET_MODE (SOFT968)
GetMode = $0B0C

;; Sets mode 1, and clears the screen.
;; Keeps: IX, IY
InitializeMode = $0B12

;; Fills the screen with ink 0, and puts its start at offset 0. This is what <ClearJump> has at the start.
;; Keeps: IX, IY
;; Also: SCR_CLEAR (SOFT968)
Clear = $0B17

;; Sets the mode in the variables and in the gate array.
;; In: A = the mode
;; Keeps: BC, DE, HL, IX, IY
StoreMode = $0B31

;; Sets how far into its blocks the screen starts.
;; In: HL = the offset, of which bits 1 to 10 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_OFFSET (SOFT968)
SetOffset = $0B37

;; Sets which 16K of the memory the screen is in.
;; In: A = the base address's high byte, of which bits 6 and 7 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_BASE (SOFT968)
SetBase = $0B3C

;; Sets where the screen is, in the variables only.
;; In: A = the base address's high byte; HL = the offset
;; Out: A, HL = the same, without the bits that don't count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_POSITION (SOFT968)
SetPosition = $0B45

;; Gets where the screen is.
;; Out: A = the base address's high byte; HL = the offset
;; Keeps: F, BC, DE, IX, IY
;; Also: SCR_GET_LOCATION (SOFT968)
GetLocation = $0B56

;; Gets the last column and the last row of the screen, counted from 0.
;; Out: B = the column; C = the row
;; Keeps: DE, HL, IX, IY
;; Also: SCR_CHAR_LIMITS (SOFT968)
GetCharacterLimits = $0B5D

;; Gets the address of a character's top left byte.
;; In: H = the column, from 0; L = the row, from 0
;; Out: HL = the address; B = the character's width in bytes, which is 4, 2 or 1 in modes 0, 1 and 2
;; Keeps: C, DE, IX, IY
;; Also: SCR_CHAR_POSITION (SOFT968)
GetCharacterPosition = $0B6A

;; Gets the address and the size of a box of characters.
;; In: H = its left column; D = its right column; L = its top row; E = its bottom row
;; Out: HL = the address of its top left byte; D = its width in bytes; E = its height in lines
;; Keeps: C, IX, IY
GetBoxPosition = $0B9B

;; Gets the address and the mask of a pixel.
;; In: DE = its x, in pixels from the left; HL = its y, in lines from the bottom
;; Out: HL = the address; C = the mask; B = the number of pixels in a byte, less 1
;; Keeps: IX, IY
;; Also: SCR_DOT_POSITION (SOFT968)
GetDotPosition = $0BAF

;; Gets how the mode has its pixels.
;; Out: C = the mask of a byte's leftmost pixel; B = the number of pixels in a byte, less 1; carry = set in mode 0;
;;   zero = set in mode 1
;; Keeps: DE, HL, IX, IY
GetPixelMask = $0BF6

;; Goes to the byte to the right.
;; In: HL = an address on the screen
;; Out: HL = the address of the next byte
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_BYTE (SOFT968)
NextByte = $0C05

;; Goes to the byte to the left.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte before
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_BYTE (SOFT968)
PreviousByte = $0C11

;; Goes to the byte below.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further down
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_LINE (SOFT968)
NextLine = $0C1F

;; Goes to the byte above.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further up
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_LINE (SOFT968)
PreviousLine = $0C39

;; Sets how <WritePixels> puts an ink on the screen.
;; In: A = the write mode: 0 the ink replaces what is there, 1 exclusive or, 2 and, 3 or
;; Keeps: BC, DE, IX, IY
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $0C55

;; Writes pixels in the write mode that <SetAccess> set. This is what <WriteJump> has at the start.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
WritePixels = $0C71

;; Writes pixels in an ink, whatever the write mode is.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_PIXELS (SOFT968)
FillPixels = $0C74

;; Writes pixels with an exclusive or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
XorPixels = $0C7A

;; Writes pixels with an and.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
AndPixels = $0C7F

;; Writes pixels with an or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
OrPixels = $0C85

;; Gets a pixel's ink. This is what <ReadJump> has at the start.
;; In: HL = the address; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
ReadPixel = $0C8A

;; Encodes an ink.
;; In: A = the ink
;; Out: A = the byte that has all pixels in the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_ENCODE (SOFT968)
EncodeInk = $0C8E

;; Finds an encoded ink's number.
;; In: A = the encoded ink
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_DECODE (SOFT968)
DecodeInk = $0CA7

;; Takes a pixel's ink out of a byte.
;; In: A = the byte; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
GetPixelInk = $0CB2

;; In mode 0 swaps bits 1 and 2 of an ink, as they are the other way around in a byte.
;; In: A = the ink
;; Out: A = the ink with the bits swapped, or as it was in modes 1 and 2
;; Keeps: BC, E, HL, IX, IY
SwapInkBits = $0CC8

;; Sets the inks' first colors and the times that they flash with.
;; Keeps: IX, IY
ResetColors = $0CD8

;; Sets how long the flashing inks show their colors.
;; In: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: SCR_SET_FLASHING (SOFT968)
SetFlashing = $0CEA

;; Gets how long the flashing inks show their colors.
;; Out: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, IX, IY
;; Also: SCR_GET_FLASHING (SOFT968)
GetFlashing = $0CEE

;; Sets an ink's colors.
;; In: A = the ink; B = the first color; C = the second color, the same if the ink isn't to flash
;; Keeps: IX, IY
;; Also: SCR_SET_INK (SOFT968)
SetInk = $0CF2

;; Sets the border's colors.
;; In: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_SET_BORDER (SOFT968)
SetBorder = $0CF7

;; Sets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border; B = the first color; C = the second color
;; Keeps: IX, IY
SetColor = $0CF8

;; Finds a color in <ColorNumbers>.
;; In: A = the color
;; Out: HL = the address of its number
;; Keeps: BC, DE, IX, IY
GetColorEntry = $0D10

;; Gets an ink's colors.
;; In: A = the ink
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_INK (SOFT968)
GetInk = $0D1A

;; Gets the border's colors.
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_BORDER (SOFT968)
GetBorder = $0D1F

;; Gets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
GetColor = $0D20

;; Finds which color a number of the gate array is.
;; In: A = the number, which must be in <ColorNumbers>
;; Out: C = the color
;; Keeps: A, B, DE, IX, IY
FindColor = $0D2A

;; Gets where the colors of an ink or of the border are.
;; In: A = the ink plus 1, or 0 for the border
;; Out: DE = the address of the first color; HL = the address of the second color
;; Keeps: A, BC, IX, IY
GetColorAddresses = $0D35

;; Shows the inks' colors, and starts the event that flashes them at each frame flyback.
;; Keeps: C, IX, IY
StartFlashing = $0D42

;; Stops the flashing, and gives all inks the color of ink 0, so that nothing can be seen on the screen. The border
;; keeps its own.
;; Keeps: BC, IX, IY
StopFlashing = $0D55

;; The frame flyback's event: changes the flashing inks when their time is up, and shows colors that have been set.
;;
;; Colors that have been set are shown with those whose turn is next, though their time isn't there yet.
;; Keeps: BC, IX, IY
FlashInks = $0D61

;; Shows the colors whose turn it is, and starts their time.
;; Keeps: BC, IX, IY
ShowNextColors = $0D73

;; Gets the colors whose turn is next.
;; Out: DE = the address of the 17 colors; A = the frames for them
;; Keeps: BC, HL, IX, IY
GetNextColors = $0D87

;; The gate array's numbers of the firmware's 27 colors, from dark to bright. The 5 after them are the ones that no
;; color has.
ColorNumbers = $0D99

;; Fills a box of characters with an ink.
;; In: A = the encoded ink; H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_FILL_BOX (SOFT968)
FillBox = $0DB9

;; Fills a box with an ink.
;; In: HL = the address of its top left byte; D = its width in bytes; E = its height in lines; C = the encoded ink
;; Keeps: C, D, IX, IY
;; Also: SCR_FLOOD_BOX (SOFT968)
FloodBox = $0DBD

;; Swaps two inks in a character. Done twice, the character is as before.
;; In: B, C = the encoded inks; H = the column; L = the row
;; Keeps: E, IX, IY
;; Also: SCR_CHAR_INVERT (SOFT968)
InvertCharacter = $0DE5

;; Rolls the whole screen by a row of characters, by where the 6845 starts it.
;;
;; 48 of the new row's 80 bytes come from those that weren't shown. They are cleared before, so that they are never seen
;; with something in them, and the other 32 after.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row
;; Keeps: IX, IY
;; Also: SCR_HW_ROLL (SOFT968)
HardwareRoll = $0E00

;; Fills a part of a row of characters.
;; In: DE = where it starts, from the screen's start; B = its width in bytes; C = the encoded ink
;; Keeps: C, IX, IY
FillRowPart = $0E2A

;; Moves the screen's start.
;; In: DE = by how many bytes
;; Keeps: BC, DE, IX, IY
MoveOffset = $0E3D

;; Rolls a part of the screen by a row of characters, by copying it.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row; H = the left column; D = the
;;   right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_SW_ROLL (SOFT968)
SoftwareRoll = $0E44

;; Copies a line of a box, where any of the two can go over the end of its 2K block.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: IX, IY
CopyLine = $0EAA

;; Copies a line byte by byte.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: C, IX, IY
CopyBytes = $0EDE

;; Swaps DE and HL, and does <CrossesBlock> for the new HL.
;; In: DE = the address; C = the width in bytes
;; Out: carry = set if the line goes over the end of the block; HL, DE = swapped
;; Keeps: BC, IX, IY
CrossesBlockSwapped = $0EEC

;; Tells if a line on the screen goes over the end of its 2K block.
;; In: HL = the address; A = the width in bytes
;; Out: carry = set if it does
;; Keeps: BC, DE, HL, IX, IY
CrossesBlock = $0EEE

;; Turns a character's matrix into masks of its pixels for the mode.
;; In: HL = the 8 bytes of the matrix; DE = where the masks go, 32, 16 or 8 bytes in modes 0, 1 and 2
;; Keeps: IX, IY
;; Also: SCR_UNPACK (SOFT968)
ExpandCharacter = $0EF9

;; Makes a matrix from a character on the screen: a bit is 1 where the pixel has a certain ink.
;; In: A = the encoded ink; H = the column; L = the row; DE = where the 8 bytes go
;; Keeps: IX, IY
;; Also: SCR_REPACK (SOFT968)
CompressCharacter = $0F2A

;; Puts the four pixels of a byte in mode 1 into a matrix's line.
;; In: HL = the byte's address; C = the encoded ink; E = the line so far
;; Out: E = the line, with 1 in bits 0 to 3 for a pixel in the ink; B = 0
;; Keeps: C, HL, IX, IY
CompressByte = $0F5A

;; Does the lines of <CompressCharacter> in mode 0, and returns for it.
;; In: HL = the address of the character's first byte; C = the encoded ink; DE = where the bytes go; B = the lines
;; Keeps: C, IX, IY
CompressModeZero = $0F6B

;; Draws a horizontal line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
;; Also: SCR_HORIZONTAL (SOFT968)
HorizontalLine = $0F93

;; Draws a vertical line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
;; Also: SCR_VERTICAL (SOFT968)
VerticalLine = $0F9B

;; Sets the graphics pen and the line mask back to what <SetSolidLine> saved.
;; Keeps: F, BC, DE, IX, IY
RestoreLineStyle = $0FA1

;; Sets the graphics pen and a line mask without gaps, and saves the ones that were set.
;; In: A = the encoded ink
;; Keeps: F, BC, DE, HL, IX, IY
SetSolidLine = $0FAD

;; Draws a horizontal line with the graphics pen, the paper and the line mask.
;; In: DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
DrawHorizontal = $0FC2

;; Draws a vertical line with the graphics pen, the paper and the line mask.
;; In: DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
DrawVertical = $1016

;; Gets a line's length and where it starts.
;; In: DE = the x; HL = the y; BC = the other end's x if carry = set, or its y; carry = set for a horizontal line
;; Out: HL = the first pixel's address; C = its mask; B = the line mask; D, E = the number of pixels less 1, with 1
;;   added to each byte, for counting down with E first; A = B
;; Keeps: IX, IY
GetLineStart = $103B

;; The colors that the border and the inks have at the start: first the second colors, and then the first ones.
DefaultColors = $1052

.endscope

.scope Text continued

;; Sets the text pack up: all streams in the whole screen with pen 1 and paper 0, and the characters of the ROM.
;; Keeps: IX, IY
;; Also: TXT_INITIALISE (SOFT968)
Initialize = $1074

;; Sets the indirections and the control codes to their start.
;; Keeps: IX, IY
;; Also: TXT_RESET (SOFT968)
Reset = $1084

;; The text pack's indirections, for <Machine::CopyJumps>.
TextJumps = $108D

;; Gives all streams the state in the variables, and selects stream 0.
;; Keeps: IX, IY
CopyToStreams = $109F

;; Replaces the encoded pens and papers of all streams by the inks' numbers, before the mode changes.
;; Out: A = the stream that was selected; stream 0 is now
;; Keeps: DE, IX, IY
SaveInks = $10B3

;; Sets all streams up after the mode has changed, with the inks from <SaveInks>.
;; In: A = the stream to select then
;; Out: A = 0, the stream that was selected before; with 0 selected, the same
;; Keeps: IX, IY
RestoreStreams = $10D1

;; Selects a stream.
;; In: A = the stream, 0 to 7
;; Out: A = the stream that was selected
;; Keeps: BC, DE, IX, IY
;; Also: TXT_STR_SELECT (SOFT968)
SelectStream = $10E4

;; Swaps the states of two streams.
;; In: B, C = the streams
;; Keeps: BC, IX, IY
;; Also: TXT_SWAP_STREAMS (SOFT968)
SwapStreams = $1103

;; Copies a stream's state.
;; In: HL = from where; DE = to where
;; Keeps: A, BC, IX, IY
CopyState = $111E

;; Gets where a stream's state is kept.
;; In: A = the stream
;; Out: DE = the address of its state; HL = <CursorPosition>, the address of the selected stream's
;; Keeps: BC, IX, IY
GetStreamState = $1126

;; Sets the selected stream up, in the whole screen.
;; In: H = the paper; L = the pen
;; Keeps: IX, IY
SetUpStream = $1139

;; Moves the cursor to a column.
;; In: A = the column in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_COLUMN (SOFT968)
SetColumn = $115A

;; Moves the cursor to a row.
;; In: A = the row in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_ROW (SOFT968)
SetRow = $1165

;; Moves the cursor.
;; In: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_CURSOR (SOFT968)
SetCursor = $1170

;; Moves the cursor to a place on the screen.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
MoveCursor = $1173

;; Sets the cursor's place and draws it. It isn't on the screen before.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
StoreCursor = $1176

;; Gets the cursor's place.
;; Out: H = the column and L = the row, in the window; A = the <RollCount>
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_CURSOR (SOFT968)
GetCursor = $117C

;; Turns a place in the window into one on the screen.
;; In: H = the column and L = the row, in the window
;; Out: H = the column; L = the row
;; Keeps: BC, DE, IX, IY
ToScreen = $1186

;; Turns a place on the screen into one in the window.
;; In: H = the column; L = the row
;; Out: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
ToWindow = $1193

;; Takes the cursor off the screen, and moves it to where the next character can go.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
PrepareToPrint = $11A4

;; Brings the cursor into the window, which rolls if it is above or below.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
ForceIntoWindow = $11A7

;; Tells where a character would go with the cursor at some place.
;; In: H = the column and L = the row, in the window
;; Out: H = the column and L = the row, in the window; carry = clear if the window would roll; then B = 0 for down and
;;   $FF for up
;; Keeps: C, DE, IX, IY
;; Also: TXT_VALIDATE (SOFT968)
ValidateCursor = $11CA

;; Tells where a character would go with the cursor at some place of the screen.
;; In: H = the column; L = the row
;; Out: H = the column; L = the row; carry = clear if the window would roll; then B = 0 for down and $FF for up
;; Keeps: C, DE, IX, IY
ValidatePlace = $11D6

;; Sets the window, and moves the cursor to its top left corner.
;; In: H, D = the left and right columns, from 0 and in any order; L, E = the top and bottom rows
;; Keeps: IX, IY
;; Also: TXT_WIN_ENABLE (SOFT968)
SetWindow = $1208

;; Cuts a column to the screen.
;; In: A = the column, below 0 if bit 7 is set; B = the last column
;; Out: A = the column
;; Keeps: BC, DE, HL, IX, IY
LimitColumn = $1240

;; Cuts a row to the screen.
;; In: A = the row, below 0 if bit 7 is set; C = the last row
;; Out: A = the row
;; Keeps: BC, DE, HL, IX, IY
LimitRow = $1249

;; Gets the window.
;; Out: H = the left column; L = the top row; D = the right column; E = the bottom row; carry = set if it isn't the
;;   whole screen
;; Keeps: BC, IX, IY
;; Also: TXT_GET_WINDOW (SOFT968)
GetWindow = $1252

;; Draws the cursor, or takes it away, if it is on. This is what <DrawCursorJump> and <UndrawCursorJump> have at the
;; start.
;; Keeps: BC, DE, HL, IX, IY
DrawCursor = $125F

;; Swaps the pen and the paper of the character under the cursor, whether the cursor is on or not. This draws a cursor
;; and takes it away.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_PLACE_CURSOR (SOFT968), TXT_REMOVE_CURSOR (SOFT968)
PlaceCursor = $1265

;; Turns the cursor on, for the system. It is drawn if the program hasn't disabled it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_ON (SOFT968)
TurnCursorOn = $1276

;; Turns the cursor off, for the system.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_OFF (SOFT968)
TurnCursorOff = $127E

;; Enables the cursor, for the program. It is drawn if the system hasn't turned it off.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_ENABLE (SOFT968)
EnableCursor = $1286

;; Clears bits of <Flags>, and draws the cursor if it is on now.
;; In: A = the bits to keep
;; Keeps: BC, DE, HL, IX, IY
ClearFlags = $1288

;; Disables the cursor, for the program.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_DISABLE (SOFT968)
DisableCursor = $1297

;; Takes the cursor away, and sets bits of <Flags>.
;; In: A = the bits
;; Keeps: BC, DE, HL, IX, IY
SetFlags = $1299

;; Sets the ink that characters are printed with.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PEN (SOFT968)
SetPen = $12A6

;; Sets the ink that is behind the characters.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PAPER (SOFT968)
SetPaper = $12AB

;; Encodes an ink for the pen or the paper.
;; In: A = the ink; HL = <Pen> or <Paper>
;; Keeps: BC, DE, HL, IX, IY
StoreInk = $12AE

;; Draws the cursor if it is on.
;; Keeps: BC, DE, HL, IX, IY
RedrawCursor = $12B7

;; Gets the ink that characters are printed with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PEN (SOFT968)
GetPen = $12BA

;; Gets the ink that is behind the characters.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PAPER (SOFT968)
GetPaper = $12C0

;; Swaps the pen and the paper.
;; Keeps: BC, DE, IX, IY
;; Also: TXT_INVERSE (SOFT968)
SwapInks = $12C6

;; Gets the address of a character's matrix.
;; In: A = the character
;; Out: HL = the address of its 8 bytes; carry = set if they are in the program's own table, and clear if in the ROM
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_MATRIX (SOFT968)
GetMatrix = $12D4

;; Changes the matrix of a character in the program's own table.
;; In: A = the character; HL = the new 8 bytes
;; Out: carry = set if the character is in the table
;; Keeps: IX, IY
;; Also: TXT_SET_MATRIX (SOFT968)
SetMatrix = $12F2

;; Copies a matrix.
;; In: HL = from where; DE = to where
;; Keeps: A, IX, IY
CopyMatrix = $12F8

;; Gives the program's own table of matrices a new place, and copies the present matrices there.
;; In: DE = the first character in it, or 256 or more for no table; HL = the table's address
;; Out: A = the old table's first character; HL = its address; carry = clear if there wasn't one
;; Keeps: B, IX, IY
;; Also: TXT_SET_M_TABLE (SOFT968)
SetMatrixTable = $12FE

;; Gets the program's own table of matrices.
;; Out: A = the first character in it; HL = its address; carry = clear if there is none
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_M_TABLE (SOFT968)
GetMatrixTable = $132B

;; Prints a character at the cursor. Control codes are printed as characters too.
;; In: A = the character
;; Keeps: IX, IY
;; Also: TXT_WR_CHAR (SOFT968)
WriteCharacter = $1335

;; Puts a character on the screen. This is what <WriteCharacterJump> has at the start.
;; In: A = the character; H = the column; L = the row
;; Keeps: IX, IY
DrawCharacter = $134B

;; Puts a byte of a character on the screen, as the background's mode has it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
DrawByte = $1377

;; Sets if the paper is drawn behind the characters.
;; In: A = 0 to draw it, another number to leave what is there
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_BACK (SOFT968)
SetBackground = $137B

;; Tells if the paper is drawn behind the characters.
;; Out: A = 0 if it is, another number if not
;; Keeps: BC, IX, IY
;; Also: TXT_GET_BACK (SOFT968)
GetBackground = $1388

;; Puts a byte of a character on the screen with the paper.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
DrawOpaque = $1392

;; Puts a byte of a character on the screen, and leaves the pixels around it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: C, IX, IY
DrawTransparent = $13A0

;; Puts a byte on the screen, whatever the write mode is.
;; In: A = the byte; C = the mask of its pixels to change; DE = the address
;; Out: HL = the address
;; Keeps: C, IX, IY
PutByte = $13A3

;; Sets if characters go to the graphics cursor.
;; In: A = 0 for no, another number for yes; then control codes are drawn there as characters too
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_SET_GRAPHIC (SOFT968)
SetGraphicCharacters = $13A8

;; Reads the character at the cursor from the screen.
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_RD_CHAR (SOFT968)
ReadCharacter = $13AC

;; Finds which character is at a place on the screen. This is what <ReadCharacterJump> has at the start.
;;
;; First it takes every pixel that isn't in the paper's ink as the character's, and then only those in the pen's.
;; In: H = the column; L = the row
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: IX, IY
RecognizeCharacter = $13BE

;; Finds the character that has the matrix in <PixelBuffer>.
;; Out: carry = set if there is one, and A = the character, with zero = set if it is <SOLID_BLOCK>; otherwise A = 0
;; Keeps: IX, IY
FindMatrix = $13E1

;; Prints a character or obeys a control code, by <OutputJump>.
;; In: A = the character or code
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_OUTPUT (SOFT968)
Output = $13FE

;; Prints a character or obeys a control code. This is what <OutputJump> has at the start.
;;
;; A code with parameters, and these, wait in <ControlBuffer> until the last one is there. The code's routine gets the
;; buffer's address in HL and the last parameter in A and C.
;; In: A = the character or code
;; Keeps: IX, IY
OutputNow = $140A

;; Turns the stream's display off: characters are not printed, and the control codes with <NEEDS_DISPLAY> do nothing.
;; The cursor is disabled too.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_DISABLE (SOFT968)
DisableDisplay = $1452

;; Turns the stream's display on, and enables the cursor.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_ENABLE (SOFT968)
EnableDisplay = $1459

;; Gets the state of the stream's cursor and display.
;; Out: A = the <Flags>
;; Keeps: F, BC, DE, HL, IX, IY
;; Also: TXT_ASK_STATE (SOFT968)
GetFlags = $1460

;; Sets the control codes to their start, and drops the one that waits.
;; Keeps: IX, IY
ResetControls = $1464

;; What the 32 control codes do at the start: the number of parameters, with <NEEDS_DISPLAY> for a code that does
;; nothing while the display is off, and the routine.
FirstControls = $1474

;; Gets the table of the control codes, for a program to change.
;; Out: HL = <Controls>
;; Keeps: A, F, BC, DE, IX, IY
;; Also: TXT_GET_CONTROLS (SOFT968)
GetControls = $14D4

;; The sound block of <RingBell>: 694 Hz for a fifth of a second, on all three channels, at once.
BellSound = $14D8

;; Control code 7: rings the bell.
;; Keeps: IX, IY
RingBell = $14E1

;; Control code $16: sets if the paper is drawn behind the characters.
;; In: A = the parameter, of which bit 0 is 0 to draw it
;; Keeps: BC, DE, IX, IY
ControlBackground = $14EC

;; Control code $1C: sets the colors of an ink.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlInk = $14F1

;; Control code $1D: sets the colors of the border.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlBorder = $14FA

;; Control code $1A: sets the window. The parameters are the left and right columns, and the top and bottom rows.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlWindow = $1501

;; Control code $19: changes the matrix of a character.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
ControlMatrix = $150D

;; Control code 0: brings the cursor into the window, which rolls if it is above or below.
;; Keeps: IX, IY
Settle = $1513

;; Control code 8: moves the cursor to the left.
;; Keeps: IX, IY
CursorLeft = $1519

;; Control code 9: moves the cursor to the right.
;; Keeps: IX, IY
CursorRight = $151E

;; Control code $0A: moves the cursor down.
;; Keeps: IX, IY
CursorDown = $1523

;; Control code $0B: moves the cursor up.
;; Keeps: IX, IY
CursorUp = $1528

;; Brings the cursor into the window, and then moves it.
;; In: D = what is added to the column; E = what is added to the row
;; Keeps: DE, IX, IY
StepCursor = $152B

;; Moves the cursor, which isn't on the screen, to a column and a row, and draws it.
;; In: A = the column; L = the row
;; Keeps: BC, DE, L, IX, IY
PutCursor = $1535

;; Control code $1E: moves the cursor to the window's top left corner.
;; Keeps: BC, DE, IX, IY
CursorHome = $1539

;; Control code $0D: moves the cursor to the start of its row.
;; Keeps: IX, IY
CarriageReturn = $153F

;; Control code $1F: moves the cursor to a column and row of the window.
;; In: HL = <ControlBuffer>
;; Keeps: BC, IX, IY
Locate = $1547

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Keeps: IX, IY
;; Also: TXT_CLEAR_WINDOW (SOFT968)
ClearWindow = $154F

;; Control code $10: fills the character at the cursor with the paper.
;; Keeps: IX, IY
ClearCharacter = $155E

;; Control code $14: fills the window with the paper from the cursor on.
;; Keeps: IX, IY
ClearToEnd = $1565

;; Control code $13: fills the window with the paper from its start to the cursor.
;;
;; With the cursor in the screen's top row there are no rows above it, but a box with the last row -1 has 256 lines:
;; the window's columns are filled over the whole screen.
;; Keeps: IX, IY
ClearFromStart = $1578

;; Fills a box with the paper.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
FillWithPaper = $1589

;; Control code $12: fills the cursor's row with the paper from the cursor on.
;; Keeps: IX, IY
ClearToRowEnd = $158F

;; Control code $11: fills the cursor's row with the paper up to the cursor.
;; Keeps: IX, IY
ClearFromRowStart = $1599

;; Fills a box with the paper, and draws the cursor.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
ClearAndDrawCursor = $15A2

.endscope

;; The graphics pack: points, lines, fills and the characters at the graphics cursor.
.scope Graphics

;; Sets the graphics up: pen 1, paper 0, and the origin and the position in the bottom left corner of the whole screen.
;; Keeps: IX, IY
;; Also: GRA_INITIALISE (SOFT968)
Initialize = $15A8

;; Sets the inks, and the origin, the position and the window to their start. The screen's mode calls it.
;; In: H = the paper; L = the pen
;; Keeps: BC, IX, IY
SetInks = $15AE

;; Gets the inks, before the mode changes.
;; Out: H = the paper; L = the pen
;; Keeps: BC, DE, IX, IY
GetInks = $15CE

;; Sets the indirections to their start, and the ways to draw.
;; Keeps: IX, IY
;; Also: GRA_RESET (SOFT968)
Reset = $15D7

;; The graphics pack's indirections, for <Machine::CopyJumps>.
GraphicsJumps = $15E0

;; Sets the ways to draw to their start: the ink replaces what is there, the paper is drawn, lines have no gaps and
;; their first points are drawn.
;; Keeps: BC, DE, IX, IY
;; Also: GRA_DEFAULT (SOFT968)
SetDefaults = $15EC

;; Does the part of <SetDefaults> that isn't the write mode.
;; Keeps: BC, DE, HL, IX, IY
SetLineDefaults = $15F0

;; Moves the graphics position by a distance.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: A, BC, IX, IY
;; Also: GRA_MOVE_RELATIVE (SOFT968)
MoveRelative = $15FB

;; Moves the graphics position.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $15FE

;; Gets the graphics position.
;; Out: DE = the x; HL = the y, both as the program counts
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_ASK_CURSOR (SOFT968)
GetPosition = $1606

;; Sets the origin, and moves the position there.
;; In: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $160E

;; Moves the graphics position to the origin.
;; Out: DE = 0; HL = 0
;; Keeps: A, F, BC, IX, IY
MoveToOrigin = $1615

;; Gets the origin.
;; Out: DE = the x; HL = the y, both from the screen's bottom left corner
;; Keeps: A, F, BC, IX, IY
;; Also: GRA_GET_ORIGIN (SOFT968)
GetOrigin = $161C

;; Gets the graphics position in pixels.
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
GetPixelPosition = $1624

;; Moves the graphics position, and turns it into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
MoveToPixels = $1627

;; Turns a point as the program counts into pixels.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels
;; Keeps: BC, IX, IY
;; Also: GRA_FROM_USER (SOFT968)
FromUser = $162A

;; Adds the graphics position to a distance.
;; In: DE = how far to the right; HL = how far up
;; Out: DE = the x; HL = the y
;; Keeps: A, BC, IX, IY
AddPosition = $165D

;; Tells if an x is in the window.
;; In: DE = the x, in pixels
;; Out: carry = set if it is; otherwise A = 0 to the left of it and $FF to the right, with zero = set for 0
;; Keeps: BC, DE, IX, IY
TestColumn = $166A

;; Ends <TestColumn> and <TestRow> for a place past the window's right or top.
;; Out: A = $FF; carry = clear; zero = clear
;; Keeps: BC, DE, HL, IX, IY
AboveWindow = $167B

;; Ends <TestColumn> and <TestRow> for a place before the window's left or bottom.
;; Out: A = 0; carry = clear; zero = set
;; Keeps: BC, DE, HL, IX, IY
BelowWindow = $167E

;; Tells if a y is in the window.
;; In: DE = the y, in pixels
;; Out: carry = set if it is; otherwise A = 0 below it and $FF above, with zero = set for 0
;; Keeps: BC, DE, IX, IY
TestRow = $1680

;; Moves the graphics position, turns it into pixels and tells if it is in the window.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: DE = the x; HL = the y, in pixels; carry = set if the point is in the window
;; Keeps: BC, IX, IY
MoveAndTest = $1694

;; Tells if a point is in the window.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it is
;; Keeps: BC, DE, HL, IX, IY
IsInWindow = $1697

;; Sets the left and right sides of the window.
;; In: DE, HL = the x of the two sides, in points from the screen's left, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_WIDTH (SOFT968)
SetWindowWidth = $16A5

;; Cuts an x to the screen.
;; In: DE = the x, in points from the screen's left
;; Out: HL = the x, 0 to 639
;; Keeps: BC, IX, IY
LimitX = $16D1

;; Halves DE and HL.
;; In: DE, HL = the numbers, with signs
;; Out: DE, HL = the halves
;; Keeps: A, BC, IX, IY
HalveBoth = $16E1

;; Halves HL.
;; In: HL = the number, with a sign
;; Out: HL = the half
;; Keeps: A, BC, DE, IX, IY
HalveHl = $16E5

;; Sets the top and bottom of the window.
;; In: DE, HL = the y of the two sides, in points from the screen's bottom, in any order
;; Keeps: BC, IX, IY
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $16EA

;; Cuts a y to the screen, and turns it into lines.
;; In: DE = the y, in points from the screen's bottom
;; Out: HL = the line, 0 to 199
;; Keeps: BC, IX, IY
LimitY = $1703

;; Gets the left and right sides of the window.
;; Out: DE = the left side's x; HL = the right side's x, in points from the screen's left
;; Keeps: BC, IX, IY
;; Also: GRA_GET_W_WIDTH (SOFT968)
GetWindowWidth = $1717

;; Turns a window's sides into points.
;; In: DE, HL = the pixels or lines
;; Out: DE = twice the number; HL = twice the number, plus 1
;; Keeps: A, BC, IX, IY
DoubleBoth = $1727

;; Gets the top and bottom of the window.
;; Out: DE = the top's y; HL = the bottom's y, plus 1, in points from the screen's bottom
;; Keeps: A, BC, IX, IY
;; Also: GRA_GET_W_HEIGHT (SOFT968)
GetWindowHeight = $172D

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Keeps: IX, IY
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $1736

;; Sets the ink to draw with.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $1767

;; Sets the ink of the background, which a point outside the window has too.
;; In: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_SET_PAPER (SOFT968)
SetPaper = $176E

;; Gets the ink to draw with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PEN (SOFT968)
GetPen = $1775

;; Gets the ink of the background.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: GRA_GET_PAPER (SOFT968)
GetPaper = $177A

;; Draws a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_RELATIVE (SOFT968)
PlotRelative = $1780

;; Draws a point, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $1783

;; Draws a point in the write mode, and moves the graphics position there. This is what <PlotJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
Plot = $1786

;; Gets the ink of a point at a distance from the graphics position, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_RELATIVE (SOFT968)
TestRelative = $1794

;; Gets a point's ink, and moves the graphics position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink
;; Keeps: IX, IY
;; Also: GRA_TEST_ABSOLUTE (SOFT968)
TestAbsolute = $1797

;; Gets a point's ink, and moves the graphics position there. This is what <TestJump> has at the start.
;; In: DE = the x; HL = the y, both as the program counts
;; Out: A = the ink, which is the paper outside the window
;; Keeps: IX, IY
Test = $179A

;; Draws a line from the graphics position to a point at a distance from it, and moves the position there.
;; In: DE = how far to the right; HL = how far up, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_RELATIVE (SOFT968)
LineRelative = $17A6

;; Draws a line from the graphics position to a point, and moves the position there.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $17A9

;; Sets which pixels of a line are drawn with the pen.
;; In: A = the mask: a bit for each of eight pixels, the first one in bit 7, that is 1 for the pen and 0 for the paper
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_LINE_MASK (SOFT968)
SetLineMask = $17AC

;; Sets if the first point of a line is drawn.
;; In: A = 0 for no, another number for yes
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_FIRST (SOFT968)
SetFirstPoint = $17B0

;; Draws a line from the graphics position to a point in the write mode, and moves the position there. This is what
;; <LineJump> has at the start.
;;
;; The line consists of runs, which are all horizontal if it is wider than high, and otherwise all vertical. It is drawn
;; from its left end in the first case, and from its lower end in the second.
;; In: DE = the x; HL = the y, both as the program counts
;; Keeps: IX, IY
Line = $17B4

;; Sets where the next run of a line starts to the graphics position.
;; Keeps: DE, BC, IX, IY
StoreLineStart = $188B

;; Draws a run of a line, as far as it is in the window, and moves on to the start of the next one.
;; In: BC = the number of points, which can be 0
;; Out: carry = clear if neither the run nor any that follows is in the window
;; Keeps: IX, IY
DrawRun = $1898

;; Moves the start of the next vertical run by a pixel to the side.
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
StepX = $18DA

;; Does <DrawRun> for a horizontal run.
;; In: BC = the number of points, which can be 0
;; Out: carry = clear if neither the run nor any that follows is in the window
;; Keeps: IX, IY
DrawHorizontalRun = $18EB

;; Moves the start of the next horizontal run by a line up or down.
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
StepY = $1928

;; Negates HL.
;; In: HL = the number
;; Out: HL = minus the number
;; Keeps: BC, DE, IX, IY
NegateHl = $1939

;; Draws a character with its top left corner at the graphics position, in the write mode, and moves the position to the
;; right of it.
;; In: A = the character
;; Keeps: IX, IY
;; Also: GRA_WR_CHAR (SOFT968)
WriteCharacter = $1940

;; Draws a point of a character.
;; In: carry = set for the pen and clear for the paper; HL = the address on the screen; C = the pixel's mask
;; Keeps: C, DE, HL, IX, IY
WritePoint = $19C4

;; Sets if the paper is drawn, in lines and behind characters.
;; In: A = 0 for yes, another number for no
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: GRA_SET_BACK (SOFT968)
SetBackground = $19D5

;; Fills an area, from the graphics position to a border of the pen's or the new ink.
;;
;; It goes from column to column, to the right and then to the left, and fills in each what is connected to the column
;; before. Regions that this passes by go to the program's buffer, 7 bytes each: the lower end's y, the column's x, the
;; y of the upper end that it is connected to, and the direction. They are done when there is no way on.
;; In: A = the ink; HL = the buffer; DE = its size in bytes, at least 1
;; Out: carry = set if the area is full, and clear if the buffer was too small or the position was not in the window or
;;   on the border
;; Keeps: IX, IY
;; Also: GRA_FILL (SOFT968)
Fill = $19D9

;; Fills the area on one side of a column.
;; In: A = $FF for the right and 0 for the left; DE = the column's x; HL = the y of its lower end; BC = the y of its
;;   upper end
;; Out: carry = set if no region was lost for want of space
;; Keeps: IX, IY
FillDirection = $1A0B

;; Fills the part of a column that is connected to the one before.
;; In: DE = the x; HL = the lower end of the column before; BC = its upper end
;; Out: carry = set if something was filled, with HL = its lower end and BC = its upper end
;; Keeps: DE, IX, IY
FillColumn = $1A50

;; Puts a region into the buffer, or notes that there was no space for it.
;; In: DE = the column's x; HL = the y of the lower end; BC = the y of the upper end that it is connected to
;; Keeps: BC, DE, IX, IY
AddFillRegion = $1A9D

;; Looks for something to fill in the column that the fill came from, and puts it into the buffer, to be done in the
;; other direction.
;; In: DE = the present column's x; HL = the y to look from; BC = the y to look up to
;; Keeps: BC, DE, IX, IY
TestBehindColumn = $1ACB

;; Turns the direction of the fill, and goes a column that way.
;; In: DE = the x
;; Out: DE = the new x
;; Keeps: BC, HL, IX, IY
TurnFill = $1AD7

;; Goes to the next column in the direction of the fill.
;; In: DE = the x
;; Out: DE = the new x
;; Keeps: BC, HL, IX, IY
StepFill = $1ADE

;; Fills a column from a point upwards.
;; In: DE = the x; HL = the y, in pixels
;; Out: HL = the y of the last point that was filled, or a line below the first one if there was none
;; Keeps: DE, IX, IY
FillUp = $1AE7

;; Looks upwards in a column for a point that can be filled.
;; In: DE = the x; HL = the y to look from; BC = the y to look up to, in pixels
;; Out: carry = set if there is one, and HL = its y
;; Keeps: BC, DE, IX, IY
FindFillable = $1AF1

;; Does <FillUp> or <FindFillable>.
;; In: A = 0 to fill up to the first point that can't be filled, or $FF to look for the first one that can; DE = the x;
;;   HL = the first y; BC = the last y, in pixels
;; Out: HL = the y where it stopped, or a line above the last one; carry = set if it looked for a point
;;   that can be filled and found one
;; Keeps: BC, DE, IX, IY
ScanUp = $1AF3

;; Fills a column downwards from the point below a point.
;; In: DE = the x; HL = the y of the point, in pixels
;; Out: HL = the y of the last point that was filled, or the same y if there was none
;; Keeps: BC, DE, IX, IY
FillDown = $1B15

;; Tells if a point can be filled: if it has neither the pen's nor the new ink.
;; In: HL = its address; C = its mask
;; Out: carry = set if it can be, and clear with zero = set if not; A = the bits in which it differs from the new ink,
;;   if it can be
;; Keeps: BC, DE, HL, IX, IY
IsFillable = $1B34

;; Tells if a point can be filled.
;; In: DE = the x; HL = the y, in pixels
;; Out: carry = set if it can be
;; Keeps: BC, DE, HL, IX, IY
IsFillableAt = $1B42

;; Gets the addresses of two points in a column.
;; In: DE = the x; HL = the first y; BC = the second y, in pixels
;; Out: HL = the address of the first point; DE = the address of the second; C = the mask
;; Keeps: IX, IY
GetColumn = $1B4F

.endscope

;; The keyboard: its scan, the joysticks, the tables of what the keys give, and the expansion strings.
.scope Keyboard

;; Sets the keyboard up: the characters of the keys, their repeating, the strings, and no key pressed.
;; Keeps: IX, IY
;; Also: KM_INITIALISE (SOFT968)
Initialize = $1B5C

;; Empties the buffer of keys, sets the strings and the indirections to their start, and disables the break event.
;; Keeps: IX, IY
;; Also: KM_RESET (SOFT968)
Reset = $1B98

;; The keyboard pack's indirections, for <Machine::CopyJumps>.
KeyboardJumps = $1BB3

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_CHAR (SOFT968)
WaitCharacter = $1BBF

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_CHAR (SOFT968)
ReadCharacter = $1BC5

;; Forgets the character that was put back.
;; Keeps: F, BC, DE, HL, IX, IY
DropReturned = $1BF8

;; Puts a character back, for <ReadCharacter> to give it again.
;; In: A = the character, or <NO_CHARACTER> for none
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_CHAR_RETURN (SOFT968)
ReturnCharacter = $1BFA

;; Reads all characters that there are, and forgets them.
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_FLUSH (SOFT968)
Flush = $1BFE

;; Gives the strings a new place, and sets them to their start.
;; In: DE = the address; HL = the size, at least 49 bytes
;; Out: carry = set if the size is enough
;; Keeps: IX, IY
;; Also: KM_EXP_BUFFER (SOFT968)
SetExpansionBuffer = $1C04

;; Does <SetExpansionBuffer>, but with the interrupts off after.
;; In: DE = the address; HL = the size
;; Out: carry = clear if the size is enough
;; Keeps: IX, IY
SetUpExpansion = $1C0A

;; The strings of the tokens after those of the digits, each after its length.
FirstStrings = $1C3C

;; Gives a token a new string.
;; In: B = the token; C = the string's length; HL = its address
;; Out: carry = set if there is such a token and space for the string
;; Keeps: B, IX, IY
;; Also: KM_SET_EXPAND (SOFT968)
SetExpansion = $1C46

;; Makes the space for a token's string longer or shorter.
;; In: A = the length; DE = the string's address; C = the new length
;; Out: carry = set if there is no space
;; Keeps: IX, IY
ResizeString = $1C6A

;; Gets how many bytes the strings have after an address.
;; In: HL = the address
;; Out: BC = the number of bytes; zero = set for none
;; Keeps: DE, HL, IX, IY
GetSizeAfter = $1CA7

;; Gets a character of a token's string.
;; In: A = the token; L = the character's number, from 0
;; Out: carry = set if there is such a character, and A = the character
;; Keeps: BC, HL, IX, IY
;; Also: KM_GET_EXPAND (SOFT968)
GetExpansion = $1CB3

;; Finds a token's string.
;; In: A = the token
;; Out: carry = set if there is such a token; DE = the string's address; A = its length
;; Keeps: BC, HL, IX, IY
FindString = $1CC3

;; Waits for a key's character. A token is given as it is.
;; Out: A = the character; carry = set
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_WAIT_KEY (SOFT968)
WaitKey = $1CDB

;; Gets a key's character from the buffer, if there is one. A token is given as it is, and the codes for the locks are
;; obeyed.
;; Out: carry = set if there is one, and A = the character
;; Keeps: BC, DE, HL, IX, IY
;; Also: KM_READ_KEY (SOFT968)
ReadKey = $1CE1

;; Gets a key's character, by the shift and control keys and the shift lock.
;; In: A = the key; C = <CONTROL_DOWN> and <SHIFT_DOWN>
;; Out: A = the character
;; Keeps: DE, IX, IY
TranslateKey = $1D25

;; Gets the state of the locks.
;; Out: L = the shift lock; H = the caps lock, each $FF for on and 0 for off
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_STATE (SOFT968)
GetLocks = $1D38

;; Sets the locks.
;; In: L = the shift lock; H = the caps lock, each $FF for on and 0 for off
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_SET_LOCKS (SOFT968)
SetLocks = $1D3C

;; Reads the keyboard, puts the keys that have been pressed into the buffer, repeats the last one, and tests for a
;; break. On the 664 and the 6128 this is what `ScanKeysJump` has at the start.
;; Keeps: IX, IY
ScanKeys = $1D40

;; Puts a key into the buffer, to be the one that repeats.
;; In: A = the scans until it repeats; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: C = the same, with <MAY_BREAK> for a key in the escape key's row, other than TAB
;; Keeps: B, DE, IX, IY
AddKey = $1DA1

;; Kicks the break event if the escape key is down, and restarts the computer if only it and the shift and control keys
;; are. This is what <TestBreakJump> has at the start.
;; In: C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: BC, DE, IX, IY
TestBreak = $1DB8

;; Puts the new keys of a row into the buffer.
;; In: A = their bits, at least one; C = the row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: B = the bit of the last one; C = as after <AddKey>
;; Keeps: DE, HL, IX, IY
AddKeys = $1DD1

;; Gets the state of the joysticks.
;; Out: H, A = joystick 0; L = joystick 1, with bits 0 to 6 for up, down, left, right, fire 2, fire 1 and a spare
;;   button
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $1DE5

;; Gets the times for repeating keys.
;; Out: H = the scans before a key repeats; L = the scans between repeats
;; Keeps: A, F, BC, DE, IX, IY
;; Also: KM_GET_DELAY (SOFT968)
GetDelay = $1DF2

;; Sets the times for repeating keys.
;; In: H = the scans before a key repeats; L = the scans between repeats, both in fiftieths of a second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: KM_SET_DELAY (SOFT968)
SetDelay = $1DF6

;; Enables the break event.
;; In: DE = its routine; C = the routine's ROM
;; Keeps: C, DE, IX, IY
;; Also: KM_ARM_BREAK (SOFT968)
ArmBreak = $1DFA

;; Disables the break event.
;; Keeps: BC, DE, IX, IY
;; Also: KM_DISARM_BREAK (SOFT968)
DisarmBreak = $1E0B

;; If the break event is enabled, kicks it, disables it, and puts <BREAK_CHARACTER> into the buffer.
;; Keeps: BC, DE, IX, IY
;; Also: KM_BREAK_EVENT (SOFT968)
KickBreak = $1E19

;; Tells if a key repeats.
;; In: A = the key
;; Out: zero = clear if it does; carry = clear
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_REPEAT (SOFT968)
GetRepeat = $1E2F

;; Sets if a key repeats.
;; In: A = the key; B = $FF for yes and 0 for no
;; Keeps: B, DE, IX, IY
;; Also: KM_SET_REPEAT (SOFT968)
SetRepeat = $1E34

;; Tells if a key is down.
;; In: A = the key
;; Out: zero = clear if it is; carry = clear; C = <SHIFT_DOWN> and <CONTROL_DOWN> for the keys that are down
;; Keeps: B, DE, IX, IY
;; Also: KM_TEST_KEY (SOFT968)
TestKey = $1E45

;; Finds a key's bit in a table of rows.
;; In: A = the key; HL = the table
;; Out: HL = the address of its row; A = its bit's mask
;; Keeps: BC, DE, IX, IY
FindKeyBit = $1E55

;; The masks of bits 0 to 7.
BitMasks = $1E6D

;; Empties the buffer of keys, and leaves the interrupts off.
;; Keeps: BC, DE, IX, IY
ResetBuffer = $1E75

;; Puts a key into the buffer.
;; In: B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Out: carry = set if there was space
;; Keeps: BC, DE, IX, IY
PutKey = $1E86

;; Gets the oldest key from the buffer.
;; Out: carry = set if there is one; B = the bit in its row; C = its row, with <SHIFT_DOWN> and <CONTROL_DOWN>
;; Keeps: DE, IX, IY
GetKey = $1E9D

;; Goes to the buffer's next entry.
;; In: HL = the address before the entry's number
;; Out: HL = the entry's address
;; Keeps: BC, DE, IX, IY
NextEntry = $1EB4

;; Gets a key's character without shift and control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_TRANSLATE (SOFT968)
GetNormalKey = $1EC4

;; Gets a key's character with shift.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_SHIFT (SOFT968)
GetShiftedKey = $1EC9

;; Gets a key's character with control.
;; In: A = the key
;; Out: A = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_GET_CONTROL (SOFT968)
GetControlKey = $1ECE

;; Sets a key's character without shift and control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_TRANSLATE (SOFT968)
SetNormalKey = $1ED8

;; Sets a key's character with shift.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_SHIFT (SOFT968)
SetShiftedKey = $1EDD

;; Sets a key's character with control.
;; In: A = the key; B = the character
;; Keeps: BC, DE, IX, IY
;; Also: KM_SET_CONTROL (SOFT968)
SetControlKey = $1EE2

;; The characters of the 80 keys at the start, eight to a row, and which keys repeat. The rows from 0: the cursor keys,
;; the number pad, the letters and digits from right to left, and the joystick with DEL. Joystick 1 has the bits of row
;; 6 too.
FirstKeys = $1EEF

.endscope

;; The sound pack: the channels' queues and the envelopes.
.scope Sound

;; Sets the sound up: no channel sounds and all queues are empty.
;; Keeps: IX, IY
;; Also: SOUND_RESET (SOFT968)
Initialize = $1FE9

;; Stops channels and empties their queues.
;; In: C = the channels
;; Keeps: C, HL, IX, IY
StopChannels = $201A

;; Stops all sounds where they are.
;; Out: carry = set if there were some
;; Keeps: DE, IX, IY
;; Also: SOUND_HOLD (SOFT968)
Hold = $2050

;; Lets the sounds that <Hold> has stopped go on.
;; Keeps: HL, IY
;; Also: SOUND_CONTINUE (SOFT968)
Continue = $206B

;; The sound's event: does the next step of all envelopes whose pause is up, and starts the next sound of a channel when
;; its sound is over.
;; Keeps: IX, IY
ContinueSounds = $208B

;; Counts the pauses of the envelopes, for the interrupt: at every third one, 100 times a second. If one is up it kicks
;; <SoundEvent>.
;; Keeps: IX, IY
CountPauses = $20D7

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; In: HL = the sound block
;; Out: carry = set if it is in the queues, or if it has no channels
;; Keeps: IY
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $2114

;; Gets the address of a sound in a channel's queue.
;; In: A = its number, of which bits 0 and 1 count; IX = the `Channel`
;; Out: HL = the address
;; Keeps: BC, DE, IX, IY
GetQueueEntry = $219C

;; Lets the sounds that wait with the hold bit go on.
;; In: A = the channels
;; Keeps: IY
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $21AC

;; Gets the state of a channel, and turns its event off.
;; In: A = the channel's bit
;; Out: A = the free places in the queue in bits 0 to 2; the channels that it waits for in bits 3 to 5; bit 6 = 1 if it
;;   is held, and bit 7 = 1 if it sounds
;; Keeps: BC, IX, IY
;; Also: SOUND_CHECK (SOFT968)
GetStatus = $21CE

;; Sets the event that is kicked when a channel's queue has space, or kicks it now if it has.
;; In: A = the channel's bit; HL = the event block
;; Keeps: IX, IY
;; Also: SOUND_ARM_EVENT (SOFT968)
ArmEvent = $21EB

;; Goes to the next one of some channels.
;; In: IX = the `Channel` of the last one, or the address <CHANNEL_SIZE> before the first; A = the channels that are
;;   left, with the one after IX's in bit 0
;; Out: IX = the next one's `Channel`; A = the channels after it; carry = set; zero = set if there are none after it
;; Keeps: BC, HL, IY
NextChannel = $2209

;; Starts the next sound in a channel's queue, or stops the channel if there is none.
;; In: IX = the `Channel`
;; Keeps: IX, IY
StartNextSound = $2213

;; Starts the next sound in a channel's queue, unless it has to wait.
;; In: IX = the `Channel`
;; Keeps: IX, IY
StartQueuedSound = $2219

;; Starts a sound, unless it has to wait.
;; In: IX = the `Channel`; HL = the sound in its queue
;; Keeps: IX, IY
StartSound = $221F

.endscope

.scope Sound continued
.scope StartSound

Hold = $2280

.endscope
.endscope

.scope Sound continued

;; Takes a channel out of the active ones.
;; In: IX = the `Channel`
;; Keeps: BC, DE, IX, IY
StopChannel = $2286

;; Sees if the channels that a sound waits for are there, and starts their sounds if so. Otherwise the channel waits.
;; In: A = the channels to wait for, one or both of the others; IX = the `Channel`
;; Out: carry = set if they were all there
;; Keeps: IX, IY
MeetChannels = $2290

;; Starts a sound's volume, noise and length.
;; In: IX = the `Channel`; A = 16 times the volume envelope's number; C = the noise's period, or 0; D = the channel's
;;   bit for a tone, or 0; E = the volume; HL = the length
;; Keeps: IX, IY
StartVolume = $22DE

;; The volume envelope of a sound that has none, and of one whose envelope is over: the volume stays, and goes on
;; staying. But at a sound's start the 464 doubles it.
FlatEnvelope = $231B

;; Does the next step of a channel's volume envelope.
;; In: IX = the `Channel`
;; Out: carry = set if the sound is over
;; Keeps: IX, IY
ContinueVolume = $231F

;; Goes on in a volume envelope, to the next section when the steps of one are done.
;; In: IX = the `Channel`; HL = the last byte of the section
;; Out: E = the section's number of steps, or <SOUND_IS_OVER>
;; Keeps: BC, D, IX, IY
NextVolumeSection = $23AE

;; Starts a volume envelope.
;; In: IX = the `Channel`; HL = the envelope
;; Out: E = the first section's number of steps
;; Keeps: BC, D, IX, IY
StartVolumeSections = $23CD

;; Sets a channel's volume.
;; In: IX = the `Channel`; A = the volume
;; Keeps: DE, HL, IX, IY
SetVolume = $23DB

;; Gives a volume to the sound chip.
;; In: IX = the `Channel`; A = the volume
;; Keeps: DE, HL, IX, IY
WriteVolume = $23DE

;; Turns a channel's tone and noise off.
;; In: IX = the `Channel`
;; Keeps: DE, IX, IY
SilenceChannel = $23E7

;; Sets if a channel has its tone and its noise.
;; In: IX = the `Channel`; A = <Channel::BIT> for the tone and <Channel::NOISE> for the noise, or both, or 0
;; Keeps: DE, IX, IY
SetMixer = $23E8

;; Starts a sound's tone.
;; In: IX = the `Channel`; DE = the period's high byte and the tone envelope's number; C = the period's low byte
;; Keeps: IX, IY
StartTone = $2408

;; Does the next step of a channel's tone envelope.
;; In: IX = the `Channel`
;; Keeps: IX, IY
ContinueTone = $241F

;; Goes to a tone envelope's next section.
;; In: IX = the `Channel`; A = the sections that are left; HL = the byte before the section
;; Out: E = its number of steps, at least 1; HL = the address of the size
;; Keeps: BC, D, IX, IY
NextToneSection = $2470

;; Sets the period of a channel's tone.
;; In: IX = the `Channel`; D = the high byte; C = the low byte
;; Keeps: DE, HL, IX, IY
SetPeriod = $2481

;; Sets a volume envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $2495

;; Sets a tone envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $249A

;; Sets an envelope.
;; In: A = its number; HL = its 16 bytes; DE = the table, less one envelope
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
CopyEnvelope = $249D

;; Gets the address of a volume envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_A_ADDRESS (SOFT968)
GetVolumeEnvelope = $24A6

;; Gets the address of a tone envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_T_ADDRESS (SOFT968)
GetToneEnvelope = $24AB

;; Gets the address of an envelope.
;; In: A = its number; HL = the table, less one envelope
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
GetEnvelope = $24AE

.endscope

;; The cassette pack: files, records and bits on tape.
.scope Cassette

;; Sets the cassette up: no files are open, messages are on, and the speed is 1000 bits a second. The
;; 664 and 6128 turn the motor off too.
;; Keeps: IX, IY
;; Also: CAS_INITIALISE (SOFT968)
Initialize = $24BC

;; Sets the speed for writing.
;; In: HL = the length of half a zero bit; A = the precompensation, both in microseconds
;; Out: carry = set
;; Keeps: BC, DE, IX, IY
;; Also: CAS_SET_SPEED (SOFT968)
SetSpeed = $24CE

;; Turns the messages on or off.
;; In: A = 0 for on, another number for off
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_NOISY (SOFT968)
SetMessages = $24E1

;; Opens a file for reading, and reads its first block.
;; In: HL = the name; B = its length, 0 for any file; DE = a buffer of 2K
;; Out: carry = set if the file is open; then HL = the address of its header; DE = where the data was; BC = the length
;;   of the whole file; A = its type
;; Keeps: IY
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $24E5

;; Opens a file for writing.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set if the file is open, and HL = the address of its header
;; Keeps: IY
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $24FE

;; Opens a file: sets its variables.
;; In: IX = the variables; HL = the name; B = its length; DE = the buffer
;; Out: carry = set if the file is open now, and HL = the address of its header; otherwise A = <NOT_OPEN_ERROR>,
;;   but on a 464 the file's state
;; Keeps: IX, IY
OpenFile = $2502

;; Closes the file for reading.
;; Out: carry = set; clear if none is open, and then A = <NOT_OPEN_ERROR>, but on a 464 0
;; Keeps: IX, IY
;; Also: CAS_IN_CLOSE (SOFT968)
CloseInput = $2550

;; Closes the file for reading, whatever its state is.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_IN_ABANDON (SOFT968)
AbandonInput = $2557

;; Closes a file.
;; In: HL = its variables; B = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
Abandon = $255C

;; Fills a file's buffer with zeros, if it was used for characters or for the catalog.
;; In: A = the file's state; HL = its variables
;; Keeps: A, IX, IY
ClearBuffer = $256D

;; Writes the last block of the file for writing, and closes it.
;; Out: carry = set if it is written, and also if the file had failed, with nothing written; otherwise zero = set if the
;;   escape key was pressed, and the file stays open
;; Keeps: IY
;; Also: CAS_OUT_CLOSE (SOFT968)
CloseOutput = $257F

;; Closes the file for writing, without writing what is still in the buffer.
;; Out: carry = set; A = $FF if it was the last one that used the recorder, and another number but 0 if not
;; Keeps: IX, IY
;; Also: CAS_OUT_ABANDON (SOFT968)
AbandonOutput = $2599

;; Reads the next character of a file.
;; Out: carry = set if there is one, and A = the character; otherwise zero = set if the escape key was pressed, and
;;   clear at the file's end and with an error
;; Keeps: BC, DE, HL, IY
;; Also: CAS_IN_CHAR (SOFT968)
ReadCharacter = $25A0

;; Writes a character to a file.
;; In: A = the character
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_OUT_CHAR (SOFT968)
WriteCharacter = $25C6

;; Sees that the file for reading is used in one way only.
;; In: B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, IX, IY
UseInput = $25F6

;; Sees that a file is used in one way only.
;; In: HL = its variables; B = the way, <FILE_CHARACTERS> or <FILE_DIRECT>
;; Out: zero = set if it is used in this way or wasn't used yet; otherwise carry = clear
;; Keeps: BC, DE, HL, IX, IY
UseFile = $25F9

;; Tells if the file for reading has another character.
;; Out: carry = set if it has; otherwise zero = set if the escape key was pressed
;; Keeps: BC, DE, HL, IY
;; Also: CAS_TEST_EOF (SOFT968)
TestEndOfFile = $2603

;; Puts the last character back, for <ReadCharacter> to give it again.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: CAS_RETURN (SOFT968)
ReturnCharacter = $2607

;; Reads a whole file into the memory.
;; In: HL = where it goes
;; Out: carry = set if it is there, and HL = the program's entry; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_IN_DIRECT (SOFT968)
ReadFile = $2618

;; Copies the block in the buffer to <InputLocation>, in the direction that is right if the two overlap.
;; Keeps: IX, IY
CopyBuffer = $263C

;; Writes a whole file from the memory. The last block is written by <CloseOutput>.
;; In: HL = the address; DE = the length; BC = the program's entry; A = the file's type
;; Out: carry = set if all but the last block are written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
;; Also: CAS_OUT_DIRECT (SOFT968)
WriteFile = $2653

;; Shows the names of all files on the tape, until the escape key is pressed.
;; In: DE = a buffer of 2K
;; Out: carry = clear if a file is open for reading
;; Keeps: IY
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $2692

;; Reads the next block of the file, if there is one.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed, and clear after the last block
;; Keeps: IY
ReadNextBlock = $26AC

;; Reads the next block of the file.
;; Out: carry = set if it is read; otherwise zero = set if the escape key was pressed
;; Keeps: IY
ReadBlock = $26B3

;; Tells if the block whose header was read is the next one of the file.
;; Out: zero = set if it is; carry = set if it is a later block of the file
;; Keeps: IX, IY
IsWantedBlock = $2737

;; Compares the name that was read with the file's. Small and capital letters are the same.
;; Out: zero = set if they are the same; carry = clear; then HL = <InputBlock> and DE = <BlockRead>
;; Keeps: IX, IY
CompareNames = $2760

;; Ends reading or writing for the escape key, and spoils the file.
;; In: HL = its variables
;; Out: carry = clear; zero = set
;; Keeps: IX, IY
FailFile = $2778

;; Stops the motor, at the end of reading or writing.
;; In: carry = set if all went well
;; Out: carry = the same; zero = set if it is clear
;; Keeps: BC, DE, HL, IX, IY
EndTape = $277F

;; Writes a block of the file.
;; Out: carry = set if it is written; otherwise zero = set if the escape key was pressed
;; Keeps: IY
WriteBlock = $2786

;; Asks for the recorder's keys, unless the same file used it last, and starts the motor.
;; In: B = the message; C = <USES_INPUT> or <USES_OUTPUT>
;; Out: carry = clear if the escape key was pressed; zero = set then
;; Keeps: BC, DE, IX, IY
StartTape = $27E5

;; Waits for three seconds, if a byte is not 0.
;; In: HL = its address
;; Out: carry = clear if the escape key was pressed
;; Keeps: DE, HL, IX, IY
PauseIfSet = $27FA

;; Shows a message and the header that was read.
;; In: B = the message
;; Keeps: IX, IY
ShowReadFile = $2804

;; Shows a message and a file's name, block number and, in the catalog, type. With the messages off it does nothing.
;; In: B = the message; DE = the header
;; Keeps: IX, IY
ShowFile = $2807

;; Shows a message and starts a new line.
;; In: A = the message
;; Keeps: C, DE, IX, IY
ShowLine = $287E

;; Shows a message on a line of its own.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowMessageLine = $2883

;; Shows an error's message, with its letter.
;; In: B = the message; A = the error, 1 to 4 for a to d, or $FF for no letter
;; Keeps: C, DE, IX, IY
ShowError = $2885

;; Shows a message at the start of a line.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowOnNewLine = $2891

;; Shows a message.
;; In: B = the message
;; Keeps: C, DE, IX, IY
ShowMessageB = $2898

;; Shows a message, with a space after each word. A word that doesn't fit goes to the next line.
;; In: A = the message, of which bit 7 doesn't count
;; Out: HL = HL plus 1
;; Keeps: C, DE, IX, IY
ShowMessage = $2899

;; Shows a word of a message, or another message in its place.
;; In: HL = the address; A = the byte there; sign = set for a message
;; Out: HL = the address after it
;; Keeps: C, DE, IX, IY
ShowPart = $28B5

;; Prints a space.
;; Keeps: F, BC, DE, HL, IX, IY
PrintSpace = $28CE

;; Shows a message and waits for a key, unless the messages are off.
;; In: B = the message
;; Out: carry = clear if it was the escape key, but on a 464 control and [ instead, with zero = set
;; Keeps: C, DE, IX, IY
AskForRecorder = $28D2

;; Starts a new line.
;; Keeps: F, BC, DE, HL, IX, IY
StartLine = $28EB

;; Prints a character.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL, IX, IY
Print = $28F0

;; Moves the cursor to the first column.
;; Keeps: A, F, BC, DE, HL, IX, IY
GoToLineStart = $28F3

;; Starts a new line if a word and a space after it don't fit in the rest of this one.
;; In: B = its length
;; Keeps: BC, DE, IX, IY
MakeSpace = $28FD

;; Prints a number.
;; In: A = the number
;; Keeps: C, DE, HL, IX, IY
PrintNumber = $2914

;; Makes a small letter a capital.
;; In: A = the character
;; Out: A = the capital, or the character
;; Keeps: BC, DE, HL, IX, IY
ToUpper = $2926

;; Tells if the catalog is being shown.
;; Out: zero = set if so
;; Keeps: BC, DE, HL, IX, IY
IsCatalog = $292F

;; The messages, each ended by a 0. A word's last letter has bit 7 = 1, and a byte from $80 on stands for another
;; message.
Messages = $2935

;; Reads a record.
;; In: HL = where it goes; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is read; otherwise A = <LATE_ERROR> or <CHECKSUM_ERROR>, or 0 with zero = set for the escape
;;   key
;; Keeps: IY
;; Also: CAS_READ (SOFT968)
Read = $29A6

;; Writes a record.
;; In: HL = where it is; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: IY
;; Also: CAS_WRITE (SOFT968)
Write = $29AF

;; Compares a record with the memory.
;; In: HL = where it should be; DE = its length; A = its <HEADER_SYNC> or <DATA_SYNC>
;; Out: carry = set if it is the same; otherwise A = <LATE_ERROR>, <CHECKSUM_ERROR> or <DIFFERENT_ERROR>, or 0 with zero
;;   = set for the escape key
;; Keeps: IY
;; Also: CAS_CHECK (SOFT968)
Check = $29C1

;; Reads a record's leader and then its pieces by a routine.
ReadWith = $29C8

;; Ends a record: the sound chip and the interrupts are back, and the motor as it was before.
EndRecord = $29D0

;; Gets ready for a record: the motor runs, the interrupts are off, and port A of the 8255 has the row of the escape
;; key, so that a look at it takes no time.
;; In: A = the byte after the leader; HL = the memory's address; DE = the length
;; Out: A = the motor's state before, for <SetMotor>; IX = the memory's address; D = the number of whole pieces before
;;   the last; E = the length of the last piece, or 0 for 256
;; Keeps: IY
StartRecord = $29E3

;; Reads or writes all pieces of a record.
;; In: HL = the routine for a piece; D, E = the pieces, as after <StartRecord>; IX = the memory's address
;; Out: carry = set if all went well; otherwise A = the error
DoPieces = $2A0D

;; Reads a piece of a record.
;; In: IX = where it goes; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is read; otherwise A = the error
;; Keeps: IY
ReadPiece = $2A28

;; Compares a piece of a record with the memory.
;; In: IX = where it should be; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is the same; otherwise A = the error
;; Keeps: IY
CheckPiece = $2A37

;; Reads the zeros after the last piece, and the checksum.
;; In: D = 1 less the number of bytes that were read, so that D = 1 for 256
;; Out: carry = set if it is right; otherwise A = the error
;; Keeps: IX, IY
ReadPieceEnd = $2A49

;; Writes a piece of a record.
;; In: IX = where it is; D = 1; E = its length, or 0 for 256
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: IY
WritePiece = $2A67

;; Waits for a leader with the right byte after it.
;; Out: carry = set if it is there; otherwise the escape key was pressed, and A = 0 with zero = set
;; Keeps: DE, IX, IY
ReadLeader = $2A89

;; Waits for 256 pulses, takes their average length, and waits for the zero bit and the byte after it.
;; Out: carry = set if it is the right byte; otherwise A = 0 for the escape key
;; Keeps: IX, IY
TryLeader = $2A93

;; Writes the leader and the byte after it.
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>, or 0 with zero = set for the escape key
;; Keeps: DE, IX, IY
WriteLeader = $2AD4

;; Writes the one bits after the last piece.
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
WriteTrailer = $2AE9

;; Writes one bits.
;; In: HL = their number
;; Out: carry = set if they are written, even if one was late; otherwise A = 0 and zero = set, for the escape key
;; Keeps: DE, IX, IY
WriteOnes = $2AEC

;; Adds a bit to the checksum, with the polynomial $1021.
;; In: A = the bit, in bit 7
;; Keeps: BC, DE, IX, IY
AddToChecksum = $2B00

;; Gets the checksum as it is on the tape, with its bits turned.
;; Out: D = the first byte; E = the second byte
;; Keeps: BC, IX, IY
GetChecksum = $2B16

;; Reads a byte.
;; Out: carry = set if it is read, and A = the byte; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
ReadByte = $2B20

;; Measures a pulse, and looks for the escape key.
;; In: L = the level to wait for, in bit 7
;; Out: carry = set if it is there; C = its length; L = the next level; otherwise A = <LATE_ERROR>, or 0 for the escape
;;   key
;; Keeps: DE, H, IX, IY
MeasureLeaderPulse = $2B3D

;; Measures the time from the last change of the signal to the next one.
;; In: L = the level to wait for, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
MeasurePulse = $2B44

;; Goes on measuring, until the signal changes.
;; In: C = the time so far; L = the level to wait for, in bit 7
;; Out: carry = set if the change comes in time; C = the time; L = the next level; otherwise A = <LATE_ERROR>
;; Keeps: DE, H, IX, IY
WaitForChange = $2B4D

;; Writes a byte.
;; In: A = the byte
;; Out: carry = set if it is written; otherwise A = <LATE_ERROR>
;; Keeps: DE, IX, IY
WriteByte = $2B68

;; Writes the bit that the call before was given, and keeps this one's length for the next call.
;;
;; In this way the length can depend on the bit that follows: before a one a bit is written shorter, and a one's own is
;; longer than twice a zero's, by <WritePrecompensation>.
;; In: carry = the bit
;; Out: carry = set if it is written in time, and A is not 0
;; Keeps: DE, IX, IY
WriteBit = $2B78

;; Waits until a time has gone since the last change of the signal, and changes it.
;; In: C = the time; L = what to write to the 8255's control port
;; Out: carry = set if it is in time; otherwise A = by how much it is too late, with carry = clear
;; Keeps: C, DE, HL, IX, IY
WriteLevel = $2BA7

;; Starts the recorder's motor, and waits for it to get to its speed.
;; Out: carry = set, or clear if the escape key was pressed; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_START_MOTOR (SOFT968)
StartMotor = $2BBB

;; Stops the recorder's motor.
;; Out: carry = set; A = the state before, for <SetMotor>
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_STOP_MOTOR (SOFT968)
StopMotor = $2BBF

;; Starts the recorder's motor, with a wait of two seconds if it was off, or stops it.
;; In: A = the state, with <Ppi::MOTOR> for on
;; Out: carry = set, or clear if the escape key was pressed; A = the state before
;; Keeps: BC, DE, HL, IX, IY
;; Also: CAS_RESTORE_MOTOR (SOFT968)
SetMotor = $2BC1

;; Waits, unless the escape key is pressed.
;; In: BC = the time in hundredths of a second
;; Out: carry = clear if the escape key was pressed, with A = 0 and zero = set
;; Keeps: DE, HL, IX, IY
WaitOrEscape = $2BE2

;; Waits for a little more than a hundredth of a second.
;; Keeps: DE, HL, IX, IY
WaitHundredth = $2BF9

.endscope

;; The line editor.
.scope Editor

;; Edits a line.
;; In: HL = the text, with a 0 after it, in a buffer of 256 bytes
;; Out: zero = set and carry = clear if the escape key was pressed; otherwise carry = set; A = the last key
;; Keeps: BC, DE, HL
Edit = $2C02

;; Prints a character of the text, and goes on to the next one.
;; In: A = the character; B = the position; C = the length; HL = the address
;; Out: B, C, HL = one more
;; Keeps: A, carry, DE
PrintNext = $2C42

;; Does what a key says.
;; In: A = the key; B, C, HL = the state of the text
;; Out: carry = set if the editing is over; B, C, HL = the new state
Obey = $2C48

;; The number of keys, the routine for all other keys, and each key with its routine.
EditKeys = $2C72

;; The same for the cursor keys while the text is empty: they move the cursor over the screen.
EmptyLineKeys = $2CAE

;; Moves the cursor up.
;; Keeps: BC, DE, HL, IX, IY
CursorUp = $2CBD

;; Moves the cursor down.
;; Keeps: BC, DE, HL, IX, IY
CursorDown = $2CC1

;; Moves the cursor to the right.
;; Keeps: BC, DE, HL, IX, IY
CursorRight = $2CC5

;; Moves the cursor to the left.
;; Keeps: BC, DE, HL, IX, IY
CursorLeft = $2CC9

;; Prints a control code.
;; In: A = the code
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
PrintCode = $2CCB

;; Does nothing: the break event's mark in the key buffer isn't a key.
;; Out: carry = clear
;; Keeps: A, BC, DE, HL, IX, IY
Ignore = $2CCE

;; Ends the editing at the escape key: prints the rest of the text and `*Break*`, and goes to the start of a row.
;; In: A = the key; HL = the text from the cursor on
;; Out: carry = set
;; Keeps: A, BC, DE
Escape = $2CD0

;; What the escape key prints, with a 0 after it.
BreakMessage = $2CEA

;; Prints a text up to the 0 after it.
;; In: HL = the text
;; Out: carry = set; HL = the address after the 0
;; Keeps: A, BC, DE
PrintText = $2CF2

;; Rings the bell, as nothing else can be done.
;; Out: carry = clear; zero = clear
;; Keeps: BC, DE, HL, IX, IY
Beep = $2CFE

;; Moves the cursor in the text a character to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
GoRight = $2D02

;; Moves the cursor in the text a row down, if the text is long enough.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoDown = $2D0A

;; Moves the cursor in the text to the right end of its row, or to the end of the text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToRowEnd = $2D14

;; Moves the cursor to the end of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
;; Keeps: E
GoToEnd = $2D1D

;; Moves the cursor in the text to the right.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's end came before that; carry = clear
;; Keeps: E
MoveRight = $2D1E

;; Moves the cursor in the text a character to the left.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoLeft = $2D34

;; Moves the cursor in the text a row up, if there is so much text before it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoUp = $2D3C

;; Moves the cursor in the text to the left end of its row, or to the start of the text after it.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToRowStart = $2D45

;; Moves the cursor to the start of the text.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
GoToStart = $2D4F

;; Moves the cursor in the text to the left.
;; In: D = the number of characters; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; zero = set if the text's start came before that, unless
;;   the text was printed again from the window's corner; carry = clear
MoveLeft = $2D50

;; Gives the window's width and the cursor's place in it.
;; Out: D = the width in characters; E = the cursor's column, from 1
;; Keeps: BC, HL, IX, IY
GetWindowPlace = $2D73

;; Changes between inserting characters and writing over the old ones.
;;
;; Only the 6128 clears the carry. On a 664 it is set here, from a bit of the address that <Obey> takes from the
;; stack, and on a 464 if the text is empty, from the comparison there: then this key ends the editing.
;; Out: carry = clear on a 6128
;; Keeps: BC, DE, HL, IX, IY
ToggleInsert = $2D81

;; Puts a character into the text at the cursor.
;; In: A = the character, 0 for none; B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
PutCharacter = $2D8A

;; Prints a character, and sees to the copy cursor.
;; In: E = the character
;; Out: A = the character
;; Keeps: F, BC, DE, HL
PrintE = $2D9B

;; Puts a character into the text at the cursor, and moves the rest of the text up.
;; In: E = the character; A = C = the length; B, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Insert = $2D9F

;; Removes the character to the left of the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
DeleteLeft = $2DC3

;; Removes the character at the cursor.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Delete = $2DCD

;; Sees that there is no copy cursor.
;; Out: A = 0
;; Keeps: BC, DE, HL, IX, IY
ForgetCopyCursor = $2DF2

;; Tests whether a place is the copy cursor's.
;; In: H = the column; L = the row
;; Out: carry = set if it is
;; Keeps: BC, HL, IX, IY
IsCopyCursor = $2DFA

;; Moves the copy cursor with the window's contents.
;; In: A = the number of rows, positive for down
;; Keeps: DE, IX, IY
RollCopyCursor = $2E06

;; Puts the copy cursor to a place, or forgets it if the place isn't in the window.
;; In: H = the column; L = the row
;; Keeps: C, DE, IX, IY
ValidateCopyCursor = $2E0E

;; Moves the copy cursor to the right.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyRight = $2E17

;; Moves the copy cursor to the left.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyLeft = $2E1C

;; Moves the copy cursor up.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyUp = $2E21

;; Moves the copy cursor down.
;; In: B, C, HL = the state of the text, which stays
;; Keeps: BC, HL
CopyDown = $2E26

;; Moves the copy cursor, if it stays in the window. If there is none, it starts at the cursor.
;; In: D = the columns to the right; E = the rows down
;; Keeps: BC, HL
MoveCopyCursor = $2E29

;; Draws the copy cursor, if there is one.
;; Keeps: BC
DrawCopyCursor = $2E4A

;; Removes the copy cursor from the screen, if there is one. It stays where it is.
;; Keeps: BC
RemoveCopyCursor = $2E4F

;; Calls a routine with the text cursor at the copy cursor's place, if there is a copy cursor.
;; In: DE = the routine
;; Keeps: BC
CallAtCopyCursor = $2E52

;; Puts the character at the copy cursor into the text, and moves the copy cursor to the right.
;; In: B, C, HL = the state of the text
;; Out: B, C, HL = the new state; carry = clear
Copy = $2E65

;; Moves the copy cursor to the right with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
CopyCursorRight = $2EA2

;; Moves the copy cursor to the left with the text that it is in.
;; Out: carry = clear
;; Keeps: BC, HL
CopyCursorLeft = $2EA6

;; Moves the copy cursor to the side.
;; In: D = 1 for right, -1 for left
;; Out: carry = clear
;; Keeps: BC, HL
ShiftCopyCursor = $2EA8

;; Gives the copy cursor's place.
;; Out: H = the column; L = the row; zero = set if there is no copy cursor
;; Keeps: BC, DE, IX, IY
GetCopyCursor = $2EC1

;; Moves the text cursor to the left, or to the end of the row above.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
StepLeft = $2EC7

;; Moves the text cursor to the right, or to the start of the row below.
;; Out: carry = set if it moved; clear if the window would have to roll
;; Keeps: BC, DE, HL
StepRight = $2ECD

;; Moves the text cursor to the side, if the window doesn't have to roll. The caller has pushed DE.
;; In: D = 1 or -1 for the columns; E = the control code
;; Out: carry = set if it moved
;; Keeps: BC, HL
Step = $2ED1

;; Prints the text from the cursor on, and puts the cursor back to its start.
;; In: HL = the text
;; Out: carry = clear
;; Keeps: BC, HL
PrintRest = $2EE4

;; Prints a character of a text, unless that would roll the start of the text out of the window.
;; In: A = the character; DE = the cursor's place at the text's start; C = the roll count then
;; Keeps: A, F, BC, DE, HL
PrintInPlace = $2F02

;; Prints a character with the copy cursor out of the way.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL
PrintCharacter = $2F25

;; Shows the cursor and waits for a key.
;; Out: carry = set; A = the character
;; Keeps: IX, IY
WaitForKey = $2F56

.endscope

;; The arithmetic, for BASIC.
.scope Math

;; Gives the number pi.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: A, BC, HL, IX, IY
SetPi = $2F73

;; The number pi.
Pi = $2F78

;; Gives the number 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: A, BC, HL, IX, IY
SetOne = $2F7D

;; The number 1.
One = $2F82

;; Copies a number to <Factor>.
;; In: HL = the number
;; Out: HL = <Factor>; DE = the number
;; Keeps: A, BC, IX, IY
CopyToFactor = $2F87

;; Copies a number to <Factor>.
;; In: DE = the number
;; Out: HL = <Factor>
;; Keeps: A, BC, DE, IX, IY
CopyDeToFactor = $2F88

;; Copies a number to <SavedNumber>.
;; In: HL = the number
;; Out: HL = <SavedNumber>; DE = the number
;; Keeps: A, BC, IX, IY
SaveNumber = $2F8D

;; Copies a number the other way round than <Copy>.
;; In: HL = the number; DE = the copy's address
;; Out: HL = the copy; DE = the number
;; Keeps: A, BC, IX, IY
CopyFromHl = $2F90

;; Copies a real number.
;; In: DE = the number; HL = the copy's address
;; Out: carry = set
;; Keeps: A, BC, DE, HL, IX, IY
Copy = $2F91

;; Makes a real number of an integer.
;; In: HL = the integer without a sign; A = the sign in bit 7; DE = the result's address
;; Out: HL = the result
;; Keeps: BC, IX, IY
FromInteger = $2F9F

;; Makes a real number of an integer of four bytes, in its place.
;; In: HL = the integer without a sign, low byte first; A = the sign in bit 7
;; Out: carry = set
;; Keeps: BC, DE, HL, IY
FromLong = $2FC8

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
;; In: HL = the higher four bytes of the integer without a sign; C = its lowest byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL, IY
FromFiveBytes = $2FD1

;; <FromMantissa>, which keeps DE.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL (but not always on a 464 when the result is too large), IY
FromMantissaKeepingDe = $2FD3

;; Makes an integer of a real number, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it is less than 65536; then HL = the integer without a sign, and A = the sign in bit 7
;; Keeps: BC, DE, IY
ToInteger = $2FD9

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
Round = $3001

;; Adds 1 to an integer.
;; In: HL = the integer; C = how many bytes it needs
;; Out: carry = set; C = how many bytes it needs now
;; Keeps: B, DE, HL, IX, IY
AddOne = $3006

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: DE, HL, IY
Truncate = $3014

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is negative.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
Floor = $3055

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
;; In: HL = the number
;; Out: HL = the address of the integer's highest byte; C = how many bytes it needs; B = the sign in bit 7; E = the
;;   exponent of 10 that the integer is to be multiplied with
ToDecimal = $305F

;; Numbers below this are multiplied by 10 before they are printed: 3125000 less a little.
LeastForPrinting = $30BC

;; Numbers from this on are divided by 10 before they are printed: they would be rounded to ten digits.
MostForPrinting = $30C1

;; Multiplies a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is over 13
MultiplyByPowerOfTen = $30C6

;; Divides a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is below -13
DivideByPowerOfTen = $30C8

;; The powers of ten, from the first one on.
PowersOfTen = $30F5

;; The last of the powers of ten.
TenTo13 = $3131

;; Starts the random numbers from their first one again.
;; Keeps: A, F, BC, DE, IX, IY
ResetRandom = $3136

;; Starts the random numbers from a given number.
;; In: HL = the number; 0 is the same as <ResetRandom>
;; Keeps: C, IY
SeedRandom = $3143

;; Gives the next random number, from 0 up to 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
Random = $3159

;; Gives the last random number again.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
LastRandom = $3188

;; Multiplies two numbers of 16 bits.
;; In: HL = one; BC = the other
;; Out: DE, HL = the product, with the high half in DE; A = 0
;; Keeps: BC, IX, IY
MultiplyWords = $319C

;; Gives the logarithm to the base 10.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
Log10 = $31B1

;; Gives the natural logarithm.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
Log = $31B6

;; The square root of 0.5.
RootOfHalf = $3220

;; The natural logarithm of 2.
LogOf2 = $3225

;; The logarithm of 2 to the base 10.
Log10Of2 = $322A

;; Gives e to the power of a number.
;; In: HL = the number
;; Out: carry = set; clear if the result is too large, and then it is the largest number
;; Keeps: HL
Exp = $322F

;; The logarithm of e to the base 2: 1 divided by the natural logarithm of 2.
LogOfEToBase2 = $329D

;; The natural logarithm of the largest number, 2^127.
LargestForExp = $32A2

;; The natural logarithm of 2^-128.
LeastForExp = $32A7

;; Gives the square root of a number, as its power of 0.5.
;; In: HL = the number
;; Out: carry = set; clear if the number is negative
;; Keeps: HL
SquareRoot = $32AC

;; Raises a number to a power.
;; In: HL = the number; DE = the exponent
;; Out: carry = set if it could be done; otherwise zero = set if 0 was to be raised to a negative power, or a number
;;   so small that its power without the exponent's sign is 0; negative = set if the result is too large otherwise; and
;;   neither if the number is negative and the exponent isn't an integer of up to four bytes; on a 464 a negative
;;   number to the power 1 loses its sign
;; Keeps: HL (but not always on a 464 when the result is too large)
Power = $32AF

;; Finds out how to raise a number to a power.
;; In: DE = the exponent; B = the sign of the number, 1 or -1
;; Out: carry = set if the exponent is an integer below 39, without its sign; then A = that integer; otherwise negative
;;   = set if the exponent isn't an integer, or is one of more than four bytes, and the number is negative; B = the sign
;;   of the result if the exponent is an integer
;; Keeps: DE, IY
ExamineExponent = $3324

;; Sets the unit for the angles.
;; In: A = 0 for radians, another number for degrees
;; Keeps: A, F, BC, DE, HL, IX, IY
SetAngleUnit = $3345

;; Gives the cosine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
Cosine = $3349

;; Gives the sine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
Sine = $3353

;; 1 divided by pi.
OneByPi = $33B4

;; 1 divided by 180.
OneBy180 = $33B9

;; A degree in radians.
Degree = $33BE

;; A radian in degrees.
Radian = $33C3

;; Gives the tangent of an angle, as the sine divided by the cosine.
;; In: HL = the angle
;; Out: carry = set; clear if the angle or the result is too large
Tangent = $33C8

;; Gives the angle for a tangent.
;; In: HL = the tangent
;; Out: carry = set
Arctangent = $33D8

;; Adds up a series in the odd powers of a number x, but for the last factor x. The series follows the call as for
;; <SumSeries>.
;; In: HL = the number x
;; Out: HL = the sum's address, the same; DE = <Argument>, which is x
SumOddSeries = $3440

;; Adds up a series in the powers of a number: a, times the number, plus b, times the number, plus c, and so on. The
;; count of a, b, c and so on is in the byte after the call, and they follow it. The routine returns to what is after
;; them.
;; In: HL = the number
;; Out: HL = the sum's address, the same; DE = <Argument>
SumSeries = $3443

;; Multiplies a number, and takes the nearest integer from the product.
;; In: HL = the number; DE = the factor
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
Reduce = $3469

;; The same as <Reduce>, but adds 0.5 to the product first if zero is clear.
;; In: HL = the number; DE = the factor; zero = clear to add 0.5
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
ReduceAndShift = $346A

;; Tests whether a number is so close to 0 that a function's result is simple.
;; In: HL = the number; B = an exponent of 2, less than 0
;; Out: carry = set if the number is 2^B or more, without regard to the sign; then A = its exponent
;; Keeps: BC, DE, HL, IY
TestSize = $3492

;; Subtracts a real number from another.
;; In: HL = the number; DE = what is subtracted
;; Out: carry = set if the result fits
;; Keeps: HL
Subtract = $349A

;; Subtracts the other way round.
;; In: HL = what is subtracted, and the result's place; DE = the number to subtract from
;; Out: carry = set if the result fits
;; Keeps: HL
SubtractFrom = $349E

;; Adds two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
Add = $34A2

;; Adds two real numbers, one of them with the other sign if wanted.
;; In: HL = one, and the result's place; DE = the other; A = 0 for no change, 1 to change the sign of the one at DE, and
;;   $80 to change that of the one at HL
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
AddWithSigns = $34A3

;; Squares a number, and keeps what it was.
;; In: HL = the number
;; Out: carry = set if the result fits; <Argument> = the number as it was
;; Keeps: HL
Square = $3570

;; Multiplies two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
Multiply = $3577

;; Multiplies two mantissas.
;; In: IX, IY = the numbers, with the highest bit of the one at IX set
;; Out: DE, HL = the higher 32 bits of the product; C = the next eight
;; Keeps: IX, IY
MultiplyMantissas = $35B0

;; Multiplies the mantissa at IX by a byte, and adds the product so far, shifted to the right.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product; C = the eight bits below it
;; Keeps: IX, IY
MultiplyByte = $35CC

;; The same as <MultiplyByte>, and faster if the byte is 0.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product
;; Keeps: IX, IY
MultiplyByteOrZero = $35F3

;; Divides 1 by a number.
;; In: HL = the number
;; Out: carry = set if the result fits
;; Keeps: HL (but not always on a 464 when the result is too large)
Reciprocal = $35FB

;; Divides a real number by another.
;; In: HL = the number, and the result's place; DE = what to divide it by
;; Out: carry = set if it could be done; otherwise the result is the largest number, and zero = set if the divisor is 0
;; Keeps: HL (but not always on a 464 when the result is too large)
Divide = $3604

;; Gives eight bits of a quotient of mantissas.
;; In: DE, HL = the dividend; carry = the bit above it; B = the highest byte of the divisor, with its highest bit
;;   set; IY = the divisor
;; Out: C = the bits; DE, HL = what is left of the dividend, shifted; carry = the bit above it
;; Keeps: B, IX, IY
DivideForByte = $3672

;; Compares two mantissas.
;; In: DE, HL = one; B = the highest byte of the other, with its highest bit set; IY = the other
;; Out: carry = set if the first one is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareMantissas = $369D

;; Adds the exponents for a product or a quotient, and sets the highest bit of the mantissa at IX.
;; In: IX, IY = the numbers; A = the second exponent byte: less 1 for a product, and negated for a quotient
;; Out: carry = set if the sum fits; then A = the result's exponent byte plus 1 for a quotient, with 0 for 256;
;;   otherwise zero = set if the result is 0; B = the result's sign in bit 7
;; Keeps: DE, HL, IX, IY
AddExponents = $36AF

;; Gives a number's exponent of 2.
;; In: HL = the number
;; Out: A = the exponent, and carry = set; for the number 0, A = 0, carry = clear and zero = set; IX = the number
;; Keeps: BC, DE, HL, IY
GetExponent = $36D3

;; Compares two real numbers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL
Compare = $36DF

;; Compares two real numbers.
;; In: IX = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX
CompareAtIx = $36E2

;; Gives -1 or 1 for a sign.
;; In: A = the sign in bit 7
;; Out: A = -1 and carry = set if bit 7 is 1, and A = 1 if it is 0
;; Keeps: BC, DE, HL, IX, IY
SignOfBit7 = $371D

;; Gives -1 or 1 for the sign of a real number.
;; In: IX = the number
;; Out: A = -1 and carry = set if it is negative, and A = 1 if not
;; Keeps: BC, DE, HL, IX, IY
SignAtIx = $3722

;; Gives the sign of a real number.
;; In: HL = the number
;; Out: A = 1, 0 or -1, with negative and carry = set for -1, and zero = set for 0; IX = the number
;; Keeps: BC, DE, HL, IY
GetSign = $3727

;; Changes the sign of a real number.
;; In: HL = the number
;; Out: IX = the number
;; Keeps: BC, DE, HL, IY
Negate = $3731

;; Changes the sign of a real number.
;; In: IX = the number
;; Keeps: BC, DE, HL, IX, IY
NegateAtIx = $3734

;; Loads a mantissa, shifted to the right by up to 33 places.
;; In: HL = the number; A = the number of places, more than 33 for 33
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
LoadShifted = $373D

;; The same as <LoadShifted> for up to 33 places.
;; In: HL = the number; A = the number of places
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
LoadShiftedAtMost33 = $3743

;; Shifts a mantissa to the left until its highest bit is 1. The caller has tested D.
;; In: DE, HL = the mantissa; C = the eight bits below it; A = the exponent byte; zero = set if D = 0
;; Out: DE, HL, C = the shifted one; A = the new exponent byte, 0 if the number is 0 or too small
;; Keeps: B, IX, IY
Normalize = $3773

;; Makes a real number of a mantissa in its place.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: HL (but not always on a 464 when the result is too large), IY
FromMantissa = $379C

;; Normalizes, rounds and stores a result.
;; In: DE, HL = the mantissa; C = the eight bits below it; B = the sign in bit 7; IX = the result, with its exponent
;;   byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
NormalizeAndStore = $37AC

;; Rounds and stores a result.
;; In: DE, HL = the mantissa, with its highest bit set; C = the eight bits below it; B = the sign in bit 7; IX = the
;;   result, with its exponent byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
RoundAndStore = $37B7

;; Makes the result 0.
;; In: IX = the result
;; Out: carry = set; HL = the result
;; Keeps: BC, DE, IX, IY
StoreZero = $37E2

;; Makes the result the largest number.
;; In: IX = the result
;; Out: carry = clear; zero = clear; negative = set; HL = the result
;; Keeps: C, DE, IX, IY
StoreLargestPositive = $37E8

;; Makes the result the largest number, with a sign.
;; In: IX = the result; B = the sign in bit 7
;; Out: carry = clear; zero = clear; negative = set; HL = the result
;; Keeps: BC, DE, IX, IY
StoreLargest = $37EA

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

;; Where <Math::Seed> and the variables after it are.
MATH_VARIABLES = $B100

.scope Math continued

;; The low half of the last random number.
Seed = $B100

;; The high half of the last random number.
SeedHigh = $B102

;; A number that a function needs again.
SavedNumber = $B104

;; What a series gets as its argument, from <SumOddSeries>, and other passing results.
Argument = $B109

;; What <SumSeries> multiplies with, and other passing results.
Factor = $B10E

;; 0 if angles are in radians, and another number if they are in degrees.
AngleUnit = $B113

.endscope


;; Where <Editor::CopyCursorHit> and the variables after it are.
EDITOR_VARIABLES = $B114

.scope Editor continued

;; $FF if a character was printed at the copy cursor's place since it was last set to 0.
CopyCursorHit = $B114

;; Not 0 if characters are written over the old ones, and 0 if they are inserted.
Overwriting = $B115

;; The copy cursor's row and column, both 0 if there is none.
CopyCursor = $B116

.endscope


;; Where <Cassette::MessagesOff> and the variables after it are.
CASSETTE_VARIABLES = $B118

.scope Cassette continued

;; 0 if the messages are on.
MessagesOff = $B118

;; Not 0 if a file's line on the screen has gone on in the next one.
LineIsOver = $B119

;; The file for reading: its state: 0 for closed, or <FILE_OPENED> and so on.
InputState = $B11A

;; The file for reading: its buffer.
InputBuffer = $B11B

;; The file for reading: its position in the buffer.
InputPosition = $B11D

;; The file for reading: its name. The header starts here.
InputName = $B11F

;; The file for reading: its block number, from 1.
InputBlock = $B12F

;; The file for reading: its mark of the last block: not 0 for it.
InputLast = $B130

;; The file for reading: its type.
InputType = $B131

;; The file for reading: its length of the data in the block.
InputLength = $B132

;; The file for reading: its address of the data.
InputLocation = $B134

;; The file for reading: its mark of the first block: not 0 for it.
InputFirst = $B136

;; The file for reading: its length of the whole file.
InputTotal = $B137

;; The file for reading: its address where the program starts.
InputEntry = $B139

;; The file for reading: its bytes of the header that a program can use.
InputSpare = $B13B

;; The file for writing: its state: 0 for closed, or <FILE_OPENED> and so on.
OutputState = $B15F

;; The file for writing: its buffer.
OutputBuffer = $B160

;; The file for writing: its position in the buffer.
OutputPosition = $B162

;; The file for writing: its name. The header starts here.
OutputName = $B164

;; The file for writing: its block number, from 1.
OutputBlock = $B174

;; The file for writing: its mark of the last block: not 0 for it.
OutputLast = $B175

;; The file for writing: its type.
OutputType = $B176

;; The file for writing: its length of the data in the block.
OutputLength = $B177

;; The file for writing: its address of the data.
OutputLocation = $B179

;; The file for writing: its mark of the first block: not 0 for it.
OutputFirst = $B17B

;; The file for writing: its length of the whole file.
OutputTotal = $B17C

;; The file for writing: its address where the program starts.
OutputEntry = $B17E

;; The file for writing: its bytes of the header that a program can use.
OutputSpare = $B180

;; The header that was read last: its name. The header starts here.
HeaderRead = $B1A4

;; The header that was read last: its block number, from 1.
BlockRead = $B1B4

;; The header that was read last: its mark of the last block: not 0 for it.
LastRead = $B1B5

;; The header that was read last: its type.
TypeRead = $B1B6

;; The header that was read last: its length of the data in the block.
LengthRead = $B1B7

;; The header that was read last: its address of the data.
LocationRead = $B1B9

;; The header that was read last: its mark of the first block: not 0 for it.
FirstRead = $B1BB

;; The header that was read last: its length of the whole file.
TotalRead = $B1BC

;; The header that was read last: its address where the program starts.
EntryRead = $B1BE

;; The header that was read last: its bytes of the header that a program can use.
SpareRead = $B1C0

;; Which file has used the recorder last: <USES_INPUT>, <USES_OUTPUT> or 0.
TapeUser = $B1E4

;; The byte after the leader of the present record.
SyncByte = $B1E5

;; The level that a bit's first pulse waits for, in bit 7 of the low byte, and in the high byte the time that parts zero
;; bits from one bits.
ReadLevel = $B1E6

;; The length of half of the bit that <WriteBit> writes next, in units of four microseconds.
WriteLength = $B1E8

;; The precompensation, in units of four microseconds.
WritePrecompensation = $B1E9

;; The length of half a zero bit, in units of four microseconds.
WriteZeroLength = $B1EA

;; The checksum of the present piece.
Checksum = $B1EB

.endscope

.scope Sound continued

;; The channels that <Hold> has stopped.
HeldChannels = $B1ED

.endscope


;; Where <Sound::ActiveChannels> and the variables after it are.
SOUND_VARIABLES = $B1EE

.scope Sound continued

;; The channels that sound.
ActiveChannels = $B1EE

;; The interrupts until the pauses are counted.
TickCount = $B1EF

;; Not 0 while <SoundEvent> is waiting or running, or on the 664 and 6128 something else changes the channels.
EventIsBusy = $B1F0

;; The event block of <ContinueSounds>.
SoundEvent = $B1F1

;; The three `Channel`s, with their queues.
Channels = $B1F8

;; What the sound chip's mixer register has.
MixerBits = $B2B5

;; The 15 volume envelopes.
VolumeEnvelopes = $B2B6

;; The 15 tone envelopes.
ToneEnvelopes = $B3A6

.endscope


;; Where <Keyboard::NormalKeys> and the variables after it are.
KEYBOARD_VARIABLES = $B496

.scope Keyboard continued

;; The characters of the keys without shift and control. The four tables must follow each other.
NormalKeys = $B496

;; The characters of the keys with shift.
ShiftedKeys = $B4E6

;; The characters of the keys with control.
ControlKeys = $B536

;; Which keys repeat: a byte for each row.
RepeatingKeys = $B586

;; The strings of the tokens, each after its length, unless a program gives them another place.
ExpansionBuffer = $B590

;; The number of the next character of a token's string that is being read, and then the token, or 0 for none.
ExpansionPosition = $B628

;; The character that was put back, or <NO_CHARACTER>.
ReturnedCharacter = $B62A

;; Where the strings are.
ExpansionStart = $B62B

;; The end of the space for them.
ExpansionLimit = $B62D

;; The end of the last string.
ExpansionEnd = $B62F

;; $FF if the shift lock is on, or 0.
ShiftLock = $B631

;; $FF if the caps lock is on, or 0. It must follow <ShiftLock>.
CapsLock = $B632

;; The scans between a key's repeats.
RepeatSpeed = $B633

;; The scans before a key repeats.
RepeatDelay = $B634

;; The keys that are down, a byte for each row with a 1 for each. In <SHIFT_ROW>, <ScanKeys> sets the
;; shift and control keys that are down before it compares the rows, so that they are never new.
KeyRows = $B635

;; The rows as they were last read, with a 0 for a key that is down.
RowsRead = $B63F

;; The keys that are down in the scan that is being done.
RowsNow = $B649

;; The scans until the last key repeats.
RepeatCount = $B653

;; The row and the bit of the last key.
RepeatKey = $B654

;; Not 0 if the break event is enabled.
BreakIsArmed = $B656

;; The break event's block.
BreakEvent = $B657

;; The keys that have been pressed: the row, with <SHIFT_DOWN> and <CONTROL_DOWN>, and the bit of each.
KeyBuffer = $B65E

;; The free entries of <KeyBuffer>, plus 1.
FreeKeysPlus1 = $B686

;; The entry of the last key that was put into the buffer. It must follow <FreeKeysPlus1>.
PutEntry = $B687

;; The keys in the buffer, plus 1.
KeysPlus1 = $B688

;; The entry of the last key that was taken out. It must follow <KeysPlus1>.
GetEntry = $B689

;; The keys in the buffer.
KeysWaiting = $B68A

;; The address of the characters without shift and control.
NormalTable = $B68B

;; The address of the characters with shift.
ShiftedTable = $B68D

;; The address of the characters with control.
ControlTable = $B68F

;; The address of the table of repeating keys.
RepeatTable = $B691

.endscope


;; Where <Graphics::OriginX> and the variables after it are.
GRAPHICS_VARIABLES = $B693

.scope Graphics continued

;; The origin's x, in points from the screen's left.
OriginX = $B693

;; The origin's y, in points from the screen's bottom.
OriginY = $B695

;; The graphics position's x, from the origin.
PositionX = $B697

;; The graphics position's y, from the origin.
PositionY = $B699

;; The window's left column, in pixels.
WindowLeft = $B69B

;; The window's right column, in pixels.
WindowRight = $B69D

;; The window's top line, counted from the screen's bottom.
WindowTop = $B69F

;; The window's bottom line, counted from the screen's bottom.
WindowBottom = $B6A1

;; The encoded ink to draw with.
Pen = $B6A3

;; The encoded ink of the background.
Paper = $B6A4

;; Where the last region in the buffer of <Fill> ends.
FillEntry = $B6A5

;; The x where the next run of a line starts.
LineX = $B6A5

.endscope


;; Where <Graphics::LineX> and the variables after it are.
LINE_VARIABLES = $B6A5

.scope Graphics continued

;; The bytes that are free in the buffer of <Fill>.
FillSpace = $B6A7

;; The y where the next run of a line starts.
LineY = $B6A7

;; $FF, or 0 if the buffer of <Fill> had no space for a region.
FillComplete = $B6A9

;; The shorter side less the longer one: what a run's first point adds to the error.
LineErrorStep = $B6A9

;; The encoded ink that <Fill> fills with.
FillInk = $B6AA

;; The direction of <Fill>: $FF for the right and 0 for the left.
FillGoesRight = $B6AB

;; The shorter one of a line's width and height.
LineShortSide = $B6AB

;; The upper end of the column before.
FillUpperEnd = $B6AC

;; Bit 7 is 1 if x gets larger from run to run.
LineXSign = $B6AD

;; The lower end of what <FillColumn> has filled.
FillRunStart = $B6AE

;; Bit 7 is 1 if y gets larger from run to run.
LineYSign = $B6AE

;; $FF if the runs are horizontal, 0 if they are vertical.
LineIsWide = $B6AF

;; The upper end of what <FillColumn> has filled.
FillRunEnd = $B6B0

;; The points of a line that are still to be drawn.
LinePoints = $B6B0

;; 0 if the first point of a line is not drawn.
DrawFirstPoint = $B6B2

;; Which pixels of a line are drawn with the pen, the next one's in bit 7.
LineMask = $B6B3

;; Not 0 if the paper isn't drawn.
KeepBackground = $B6B4

.endscope


;; Where <Text::CurrentStream> and the variables after it are.
STREAM_VARIABLES = $B6B5

.scope Text continued

;; The stream that is selected.
CurrentStream = $B6B5

;; The states of the eight streams, each a copy of the variables from <CursorPosition> to <GraphicCharacters>. The
;; selected stream's is out of date.
StreamStates = $B6B6

;; The cursor's row and column on the screen. A selected stream's state starts here.
CursorPosition = $B726

.endscope


;; Where <Text::CursorPosition> and the variables after it are.
WINDOW_VARIABLES = $B726

.scope Text continued

;; 0 if the window is the whole screen.
PartialWindow = $B728

;; The window's top row and left column.
WindowStart = $B729

;; The window's bottom row and right column.
WindowEnd = $B72B

;; How many rows the window has rolled down, less those that it has rolled up.
RollCount = $B72D

;; The cursor and the display: <CURSOR_DISABLED>, <CURSOR_OFF> and <DISPLAY_OFF>.
Flags = $B72E

.endscope


;; Where <Text::Pen> and the variables after it are.
TEXT_VARIABLES = $B72F

.scope Text continued

;; The encoded ink of the characters.
Pen = $B72F

;; The encoded ink behind them. It must follow <Pen>.
Paper = $B730

;; <DrawOpaque> or <DrawTransparent>.
BackgroundRoutine = $B731

;; Not 0 if characters go to the graphics cursor.
GraphicCharacters = $B733

;; The first character of the program's own table, and $FF; or, without a table, a high byte of 0.
UserMatrixFirst = $B734

;; The address of the program's own table of matrices.
UserMatrixTable = $B736

;; A character's masks while it is drawn, or its matrix while it is read.
PixelBuffer = $B738

;; How many characters are in <ControlBuffer>. It must come before it.
ControlCount = $B758

;; A control code and the parameters that have come.
ControlBuffer = $B759

;; What the 32 control codes do, as <FirstControls>.
Controls = $B763

.endscope


;; Where <Screen::Mode> and the variables after it are.
SCREEN_VARIABLES = $B7C3

.scope Screen continued

;; The screen mode, 0 to 2.
Mode = $B7C3

;; How far into each of its 2K blocks the screen starts.
ScreenOffset = $B7C4

;; The high byte of the screen's address, $C0 or another multiple of $40.
ScreenBase = $B7C6

;; A jump to the routine for the write mode: <FillPixels>, <XorPixels>, <AndPixels> or <OrPixels>.
PixelWriter = $B7C7

;; The frames that the second colors are shown for.
SecondColorTime = $B7D2

;; The frames that the first colors are shown for.
FirstColorTime = $B7D3

;; The gate array's numbers of the second colors, the border's first.
SecondColors = $B7D4

;; The gate array's numbers of the first colors, the border's first.
FirstColors = $B7E5

;; 0 if the first colors are shown next, and $FF if the second are.
SecondAreNext = $B7F6

;; Not 0 if a color has been set and isn't shown yet.
ColorsChanged = $B7F7

;; The frames until the colors change.
FlashCount = $B7F8

;; The frame flyback block of <FlashInks>.
FlashEvent = $B7F9

;; The graphics pen and the line mask that <SetSolidLine> replaced.
SavedLineStyle = $B802

.endscope

.scope Machine continued

;; How many <PrinterTranslations> there are.
PrinterTranslationCount = $B804

;; Pairs of a character and what goes to the printer for it.
PrinterTranslations = $B805

.endscope


;; Where <Kernel::PendingEvents> and the variables after it are.
KERNEL_VARIABLES = $B82D

.scope Kernel continued

;; The queue of asynchronous events that wait for the end of an interrupt: the first one's block, whose high byte is 0
;; for none.
PendingEvents = $B82D

;; The last one of <PendingEvents>.
LastPendingEvent = $B82F

;; What the interrupt's end has to do: <TICKER_DUE>, <EVENTS_PENDING> and <EVENTS_RUNNING>.
InterruptFlags = $B831

;; The program's stack while events run.
SavedStack = $B832

;; The stack of <RunPendingEvents>.
EventStack = $B834

;; The end of <EventStack>: its first use is below it.
EventStackTop = $B8B4

;; The time, low half first, in 300ths of a second.
TimeLow = $B8B4

;; The time's high half.
TimeHigh = $B8B6

;; The carry of the time, about every 166 days.
TimeOverflow = $B8B8

;; The first frame flyback block, or 0.
FrameFlyChain = $B8B9

;; The first fast ticker block, or 0.
FastTickerChain = $B8BB

;; The first `Ticker`, or 0.
TickerChain = $B8BD

;; The interrupts until the next fiftieth of a second.
InterruptsToTick = $B8BF

;; The queue of synchronous events: the first one's block, whose high byte is 0 for none.
SynchronousEvents = $B8C0

;; The class of the synchronous event that runs, with its priority, or 0; and <EVENTS_DISABLED>.
CurrentPriority = $B8C2

;; The external command that <FindCommand> looks for.
CommandName = $B8C3

;; The first four bytes that <LogExtension> was given, or 0.
ExtensionChain = $B8D3

;; The arrangement of the blocks of RAM, 0 to 7.
RamBanks = $B8D5

;; The upper ROM's number.
UpperRom = $B8D6

.endscope


;; Where <Kernel::UpperRom> and the variables after it are.
ROM_VARIABLES = $B8D6

.scope Kernel continued

;; The foreground program's entry. The byte after it is <ForegroundRom>, so the two are what <Restart18> needs.
ForegroundEntry = $B8D7

;; The foreground program's ROM.
ForegroundRom = $B8D9

;; Where the memory of each background ROM starts, by the ROM's number: from 0 on, or on the 464 from 1 on.
BackgroundMemory = $B8DA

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
Interrupt = $B941

;; Goes on with an interrupt that came from a device: calls <ExternalInterrupt>, with the lower ROM off.
DeviceInterrupt = $B978

;; Jumps to the routine in the lower 16K whose word is in HL.
;; In: HL = the address, bit 14 set to turn the lower ROM off, and bit 15 the upper ROM
LowJumpHl = $B984

;; Goes on with <Restart08>: jumps to a routine by the word after the restart.
LowJump = $B98A

.endscope

.scope Kernel continued
.scope LowJump

RestoreRoms = $B9A7

.endscope
.endscope

.scope Kernel continued

;; Calls a routine in any ROM or in the RAM.
;; In: HL = the routine; C = its ROM's number, or how the ROMs are to be
FarJumpHl = $B9B9

;; Calls the routine whose address and ROM are at HL.
;; In: HL = the address of the three bytes
FarCallIndirect = $B9C1

;; Goes on with <Restart18>: calls the routine whose address and ROM are at the word after the restart.
FarCall = $B9C7

.endscope

.scope Kernel continued
.scope FarCall

SelectRom = $B9DA

.endscope
.endscope

.scope Kernel continued

;; Calls a routine in another ROM of the program's own.
;; In: HL = the word, as after <Restart10>
;; Keeps: IY
SideJumpHl = $BA17

;; Goes on with <Restart10>: calls the routine in the upper ROM that the word after the restart says.
SideCall = $BA1D

;; Goes on with <Restart28>: calls the routine at the word after the restart, with the lower ROM on, and turns it off
;; after that.
;;
;; It writes the address in its own `CALL`.
FirmJump = $BA35

;; Turns the lower ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
EnableLowerRom = $BA51

;; Turns the lower ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
DisableLowerRom = $BA58

;; Turns the upper ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
EnableUpperRom = $BA5F

;; Turns the upper ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
DisableUpperRom = $BA66

;; Turns the ROMs on or off as they were.
;; In: A = how they were, from the four routines before
;; Keeps: BC, DE, HL, IX, IY
RestoreRoms = $BA70

;; Chooses an upper ROM and turns it on.
;; In: C = its number
;; Out: C = the number of the one before, B = how the ROMs were: both for <DeselectRom>
;; Keeps: DE, HL, IX, IY
SelectRom = $BA79

;; Gets what a ROM says of itself.
;; In: C = its number
;; Out: A = its kind, <ROM_KIND>; L = its mark; H = its version
;; Keeps: DE, IX, IY
ProbeRom = $BA7E

;; Goes back to the upper ROM before, and turns the ROMs on or off as they were.
;; In: B, C = what <SelectRom> gave
;; Out: C = the number of the ROM that was selected
;; Keeps: A, F, DE, HL, IX, IY
DeselectRom = $BA87

;; Gets the number of the upper ROM.
;; Out: A = its number
;; Keeps: F, BC, DE, HL, IX, IY
GetRom = $BA9D

;; Copies in the RAM with `LDIR`, with both ROMs off.
;; In: HL = from; DE = to; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDIR` leaves them
;; Keeps: A, IX, IY
CopyUp = $BAA1

;; Copies in the RAM with `LDDR`, with both ROMs off.
;; In: HL = the last byte to copy; DE = where it goes; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDDR` leaves them
;; Keeps: A, IX, IY
CopyDown = $BAA7

;; Runs the rest of the routine that calls this with both ROMs off, and then turns them back.
WithRomsOff = $BAAD

;; Goes on with <Restart20>: loads A from the RAM.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: F, BC, DE, HL, IX, IY
LoadFromRam = $BAC6

;; Loads A from the RAM at IX, for the cassette's routines, with interrupts off.
;; In: IX = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL, IX, IY
LoadFromRamIx = $BAD7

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

.scope Keyboard continued

;; The indirection to <ScanKeys>, which reads the keyboard.
;; Also: KM_SCAN_KEYS (SOFT968)
ScanKeysJump = $BDF4

.endscope


;; An upper ROM's first byte: 0 for one that a program starts in, 1 for one that adds commands, 2 for a further part of
;; the one before; $80 for the one on the board.
ROM_KIND = $C000

;; An upper ROM's first entry: its jump block follows the names' address.
ROM_ENTRY = $C006

