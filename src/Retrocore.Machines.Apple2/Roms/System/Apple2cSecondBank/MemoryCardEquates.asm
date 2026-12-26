; retrocore: style=strict
;; The memory expansion card's registers and the firmware's memory for it, in the IIc's second bank.

.include "../Apple2cFirmware/MemoryCardEquates.asm"

.scope MemoryCard continued

; The card. The firmware reaches its registers indexed by <MemoryCard::CARD_SWITCHES>, as a card in a slot's would be.

;; X for the card's registers, which are indexed from page $BF: an access may first read the address without the carry,
;; and that must not be a register, as each access of <MemoryCard::CardData> counts.
CARD_SWITCHES = $C8

;; The low byte of the card's address, at $C0C0. Each access of <MemoryCard::CardData> adds 1 to the address.
CardAddress = $C0C0 - CARD_SWITCHES

;; The middle byte of the card's address, at $C0C1.
CardAddressMiddle = $C0C1 - CARD_SWITCHES

;; The high bits of the card's address, at $C0C2: bits 0 to 3. The others read as ones.
CardAddressHigh = $C0C2 - CARD_SWITCHES

;; The byte at the card's address, at $C0C3.
CardData = $C0C3 - CARD_SWITCHES

;; The bits of <MemoryCard::CardAddressHigh> that are the address's.
HIGH_BITS = %00001111

;; The other bits of <MemoryCard::CardAddressHigh>.
HIGH_ONES = %11110000

; Page zero in a call, as SmartPort's list of parameters gives it. ProDOS's and DOS's calls are made into the same form.
; The first bank puts the caller's bytes back.

;; The list's count of parameters.
ParameterCount = Address4High

;; ProDOS's buffer (2 bytes). SmartPort's list has the unit here.
ProDosBuffer = Address5

;; The caller's buffer (2 bytes).
Buffer = Address5High

;; ProDOS's block (2 bytes).
ProDosBlock = Address5High + 1

;; The code of `Status` and `Control`.
Code = Address5High + 2

;; The block (3 bytes).
Block = Address5High + 2

;; How many bytes to copy (2 bytes).
ByteCount = Address5High + 2

;; The address on the card (3 bytes). Bit 7 of the third is set for a buffer in auxiliary memory.
CardOffset = Address5High + 4

; The port's bytes in the screen holes, indexed by <MemoryCard::PORT_PAGE>.

;; The card's size in banks of 64K, 0 for no card.
CardBanks = $0478 - $C0

;; A byte that the card's test clears: <SerialBufferOwner>, so no port has the serial buffer after it.
ClearedByTest = $04F8 - $C0

;; The other byte that the card's test clears: <Serial::WritePosition>.
AlsoClearedByTest = $0578 - $C0

;; <MemoryCard::PREPARED> once the firmware has found the card's size and made its directory.
CardState = $0778 - $C0

;; <MemoryCard::CardState> for a card that is prepared.
PREPARED = $A5

; The screen holes that belong to no port.

;; Half of <MemoryCard::CardBanks>: the high byte of the card's size in blocks, while it is prepared.
SizeInBlocksHigh = $0478

;; X for a call, <MemoryCard::CARD_SWITCHES>.
SavedSwitches = $0778

; SmartPort's errors.

;; The count of parameters is wrong.
BAD_PARAMETER_COUNT = $04

;; There is no such control or status code.
BAD_CODE = $21

;; There is no such block or address.
BAD_BLOCK = $2D

; SmartPort's status.

;; The code for the device's information block. Code 0 is for its first bytes, the status.
CODE_INFORMATION = 3

;; The bytes that `Status` gives for unit 0.
PORT_STATUS_SIZE = 8

;; The bytes of the status.
STATUS_SIZE = 4

;; The bytes of the device's information block.
INFORMATION_SIZE = 25

; ProDOS and DOS 3.3.

;; ProDOS's entry, a jmp. Pascal has 0 at its address, and anything else is taken for DOS.
SystemEntry = $BF00

;; DOS's sector reader and writer, RWTS.
DosSectorEntry = $BD00

;; The first bank's <MemoryCard::DosEntry>.
DosEntry = $C4D1

;; DOS's address for its `INIT` command, less one.
DosInitCommand = $9D1E

;; DOS's report of a syntax error.
DosSyntaxError = $A6C4

;; The offset of the drive in DOS's parameters.
DOS_DRIVE = 2

;; The offset of the track, before the sector.
DOS_TRACK = 4

;; The offset of the buffer's address.
DOS_BUFFER = 8

;; The offset of the command: 0 to move the arm, 1 to read, 2 to write and 4 to format.
DOS_COMMAND = $0C

;; The bits of the DOS commands to read and to write.
DOS_COMMAND_BITS = %00000011

;; What makes DOS's command to read the number of SmartPort's `Read` for unit 1, 17, and that to write `Write`'s, 19.
DOS_TO_CALL = %00010001

;; bvc's opcode, for a bvc that is not taken: its operand is the next instruction.
OPCODE_BVC = $50

.endscope
