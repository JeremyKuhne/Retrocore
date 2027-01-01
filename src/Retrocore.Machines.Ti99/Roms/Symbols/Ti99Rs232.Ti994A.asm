; rom: $4000-$4FFF sha256=3305abad8d39f44f02fadd771c08c51b505a526657cd07bc5dd0d1398319e1c7
; data: $4000-$40D1
; data: $4150-$4151
; data: $41B6-$41B7
; data: $4202-$420F
; data: $421A-$421B
; data: $42E2-$42E3
; data: $4340-$4341
; data: $437E-$437F
; data: $438A-$438B
; data: $4398-$4399
; data: $43BE-$43BF
; data: $43C6-$43C7
; data: $4468-$4469
; data: $4474-$4475
; data: $44DA-$44DB
; data: $4548-$4549
; data: $4578-$4579
; data: $45EA-$45EB
; data: $46BE-$46BF
; data: $46FC-$46FD
; data: $4712-$4713
; data: $4728-$4729
; data: $4796-$4797
; data: $48A0-$48A1
; data: $48B0-$4FFF
;; The names of the RS232 card's ROM, $4000-$4FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

;; The bytes after the block.
BYTES_LEFT = -130

;; The block's bytes, up to 256.
BLOCK_SIZE = -128

DEVICE_RETURN = -124

;; Its rate registers.
SERIAL_RATE = -2

BITS_8 = 3

;; The CRU base of the outputs that choose a column of the console's keys.
KEY_SELECT = 36

;; With an OPEN: the bytes come in by interrupts.
INPUT_BY_INTERRUPT = 128

;; The bit of a VDP address that is to write.
VDP_WRITE = 16384

;; The code for the processor's frequency in the console's ROM: $30 for 3.0 MHz and $28 for 2.5 MHz.
ConsoleFrequency = $0C

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and for a device its name after the name's length.
Header = $4000

PowerUpItem = $4010

;; The devices. A name's second form is on another item, and the names of a second card's ports are in both cards.
DeviceItems = $4016

Rs232Slash1 = $4020

Rs232Slash2 = $402C

Pio = $4038

PioSlash1 = $4040

PioSlash2 = $404A

Rs232Slash3 = $4054

Rs232Slash4 = $4060

InterruptItem = $406C

;; The PAB's status bit for a file of INTERNAL data, as a word with the next byte, and the TMS 9902's control bit that
;; divides its clock by 4 and not 3, as a byte.
PabInternal = $4072

;; The two key columns of CLEAR: FCTN's, and 4's. The second is also <BITS_8>.
KeyColumns = $4073

Column3 = $4074

Unused4075 = $4075

;; The options of a name, by their first two letters, and their routines. LOAD and SAVE take the ones from
;; <TransferOptions>.
OpenOptions = $4076

TransferOptions = $408A

;; The tables of rates for each frequency of the console's processor, as in <ConsoleFrequency>.
RateTables = $409C

;; The rates that .BA takes.
Rates = $40A6

;; The TMS 9902's rate register for each of <Rates> at 2.5 MHz, with the first bit for a clock divided by 4 and not 3.
Rates25 = $40B6

;; The same at 3 MHz.
Rates30 = $40C4

;; The card's interrupt routine: puts the byte that came in to a serial port in the input buffer. An interrupt with no
;; byte resets the card.
;;
;; In: R11 = the return address; R12 = the card's CRU address.
Interrupt = $40D2

;; The devices' routines, by the names in <DeviceItems>. The console calls a name's routine on each card that has
;; it, and counts the calls, so a name of the second card's skips the first. The first entry is PIO and PIO/1.
;;
;; In: R1 = the calls so far, with this one; R12 = the card's CRU address.
Device = $415E

;; <Device>'s routines for the PAB's operations.
Operations = $4202

;; OPEN: gives the PAB a record's length when it has none, and refuses a file of RELATIVE records. <GetOptions> has set
;; the port up.
Open = $4210

;; READ: fills the buffer with a record. With DISPLAY data, and without the option .EC, it sends the characters back and
;; lets the sender edit the line: DELETE takes back the last character, and Control-R shows the line again. A record of
;; DISPLAY data and variable length ends with a carriage return, which isn't kept.
Read = $4236

;; WRITE: sends a record: INTERNAL data after its length, and DISPLAY data of variable length with the line's end after
;; it.
Write = $42FA

;; LOAD: takes a program from another computer's SAVE. It sends SYN, again and again until bytes come in (every seven
;; seconds, by TI's specification). They are the program's size and then its blocks, each with its CRC. It answers a
;; good one with ACK, and one that isn't with NAK, to have it sent again.
;;
;; In: R10 = the buffer's address.
Load = $4338

;; SAVE: sends a program to another computer's <Load>, once that has sent SYN: the size and the blocks, each with its
;; CRC, and each again until the answer is ACK.
;;
;; In: R10 = the buffer's address.
Save = $43D2

;; Ends the operation with the error for a wrong attribute or option.
BadAttribute = $444A

;; Ends an operation that the card doesn't have.
IllegalOperation = $4450

;; Ends the operation when what comes in is longer than the buffer.
NoSpace = $4456

;; Ends the operation with the error for the port, or for CLEAR.
DeviceError = $445C

;; Ends the operation: puts the status and the count in the PAB, and has the device's routine return past the word after
;; its call, as the work is done.
Done = $4464

;; Leaves the card, with its parallel port and light as they rest.
;;
;; In: DEVICE_RETURN = the address to return to.
LeaveCard = $4480

;; Takes the options after the device's name, and sets the port up for an OPEN, a LOAD or a SAVE. LOAD and SAVE start
;; with 8 bits and no parity, and the others with 7 bits and odd parity. All have a stop bit and 300 baud.
;;
;; Out: R10 = the buffer's address, for LOAD and SAVE.
GetOptions = $4490

.scope GetOptions

NextOption = $44D2

.endscope


;; The options' routines, which go on with <GetOptions::NextOption>. This one is .EC.
;;
;; In: R0 = the characters left in the name; R3 = not 0 for the parallel port, which ignores the serial ports' options;
;; R4 = the workspace; R6 = the option's two letters, the first in the high half; R9 = the address
;; of the control register's value.
Options = $4512

;; Gets a CRC from the port.
;;
;; Out: R8 = the CRC.
GetCrc = $45A0

;; Sends a CRC.
;;
;; In: R9 = the CRC.
SendCrc = $45B4

;; Gets a byte that counts in the CRC.
;;
;; In: R9 = the CRC so far.
;; Out: R6 = the byte, in the high half; R9 = the CRC with it.
GetWithCrc = $45C6

;; Sends a byte that counts in the CRC.
;;
;; In: R6 = the byte, in the high half; R9 = the CRC so far.
;; Out: R9 = the CRC with it.
SendWithCrc = $45D0

;; Gets .BA's number, and goes on as <SetRate>.
GetRate = $45E2

;; Finds a rate's value for the TMS 9902.
;;
;; In: R5 = the rate, one of <Rates>; R9 = the address of the control register's value.
;; Out: SERIAL_RATE = the rate registers' value; the control register's bit for the clock.
SetRate = $45F4

;; Waits for a byte from the port, or for CLEAR, which ends the operation with an error.
;;
;; Out: R6 = the byte, in the high half.
GetByte = $463A

;; Starts LOAD's or SAVE's next block, or ends the operation after the last, and shows how many whole blocks
;; are left.
;;
;; In: R7 = the bytes left.
;; Out: R7 = the block's bytes, up to 256; BLOCK_SIZE = the same; BYTES_LEFT = the ones after it.
StartBlock = $4686

;; Shows a number in the middle of the screen's first line, whose others but the last become spaces. The first entry
;; shows 255, for a link that isn't there yet.
ShowBlocks = $46B2

;; Sends the end of a line, by the options: a carriage return, six nulls and a line feed.
EndLine = $46EE

;; Tests for LOAD and SAVE.
;;
;; Out: equal = it is one of them.
TestTransfer = $4730

;; Tests for a file of INTERNAL data.
;;
;; Out: equal = it is one.
TestInternal = $4740

;; Tests for a file with records of fixed length.
;;
;; Out: equal = it is one.
TestFixed = $474A

;; Gets a decimal number from the name.
;;
;; In: R0 = the characters left; R6 = the first digit.
;; Out: R5 = the number.
GetNumber = $4754

Ten = $4796

;; Finds a character in the name, and gets the one after it that isn't a space. The word after the call has the
;; character in its high half.
;;
;; In: R0 = the characters left; R6 = one to test first, in the high half.
;; Out: equal = there is none; R0 = the characters left; R6 = the character after it.
FindCharacter = $4798

;; Adds a byte to a CRC of 16 bits, with the polynomial $1021: TI's specification of the card has this routine.
;;
;; In: R6 = the byte, in the high half; R9 = the CRC so far.
;; Out: R9 = the CRC with it.
;;
;; Also: CRCALC (TIRS232D)
AddToCrc = $47C0

;; Sends the next byte of the VDP's RAM.
SendFromVdp = $47DE

;; Sends the byte in the word after the call.
SendNext = $47E4

;; Sends a byte, when the port is ready for it, or stops at CLEAR.
;;
;; In: R6 = the byte, in the high half.
SendByte = $47E6

;; Sets the port up, a serial one by the options.
SetUpPort = $4822

;; Sends the VDP the address of a byte of the PAB. The word after the call is the byte's place, with <VDP_WRITE> to
;; write.
SetPabAddress = $4842

;; Writes 14 spaces to the screen, at the VDP's address.
WriteSpaces = $485A

;; Tests for a byte in a serial port. For the parallel port it tests that the other side's handshake line is at
;; rest, for <GetByte> to ask for a byte.
;;
;; Out: equal = there is one, or the line is at rest.
TestInput = $4870

;; Tests for CLEAR, FCTN and 4, which ends the operation with an error.
TestClear = $4880

Unused48A0 = $48A0

;; Gives the other computer time to turn its parallel port around. Nothing changes, as R0 turns a whole turn three
;; times.
WaitForPort = $48A2

;; Not used.
Unused48B0 = $48B0

;; Nothing reads this.
LastWord = $4FFE

;; The parallel port's data.
ParallelPort = $5000

;; The GPL interpreter's workspace.
GplWs = $83E0

VdpReadData = $8800

VdpWriteData = $8C00

VdpWriteAddress = $8C02

