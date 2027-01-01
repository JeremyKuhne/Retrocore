; rom: $FC000-$FFFFF sha256=9e42f08b35590b7d7832fc3578e87f382c08d82cace405d8dc20d10e987aa528
; data: $FC000-$FC4A2
; data: $FC6B2-$FC6FA
; data: $FC73F-$FC753
; data: $FC7EF-$FC7FE
; data: $FC909-$FC936
; data: $FC955-$FC96E
; data: $FC9C0-$FC9CF
; data: $FCB06-$FCB35
; data: $FCC04-$FCC1B
; data: $FD32C-$FD333
; data: $FD390-$FD391
; data: $FDE1A-$FE05A
; data: $FE44F-$FE488
; data: $FE508-$FE55D
; data: $FE6B1-$FE6F1
; data: $FE722-$FE738
; data: $FE761-$FE768
; data: $FE82D-$FE82D
; data: $FE843-$FE848
; data: $FE89C-$FE986
; data: $FEC03-$FEC58
; data: $FEE2F-$FEFD1
; data: $FEFF5-$FEFFA
; data: $FF04C-$FF064
; data: $FF077-$FF098
; data: $FF09C-$FF11F
; data: $FFA6B-$FFE6D
; data: $FFE71-$FFEA4
; data: $FFEA8-$FFF52
; data: $FFFD2-$FFFEF
; data: $FFFF5-$FFFFF
; port: BoardControl
; port: BoardStatus
; port: ColorMode
; port: ColorPort
; port: DisketteControl
; port: DisketteData
; port: DisketteState
; port: DmaAddress2
; port: DmaAllMasks
; port: DmaByteOrder
; port: DmaCommand
; port: DmaCount0
; port: DmaCount2
; port: DmaMask
; port: DmaMode
; port: DmaPage1
; port: DmaPage2
; port: DmaPage3
; port: DmaReset
; port: DriveSwap
; port: ExpansionEnable
; port: HighPageRegister
; port: InterruptControl
; port: InterruptMask
; port: KeyboardData
; port: LightPenReset
; port: MemoryControl
; port: MonochromeMode
; port: PageRegister
; port: SoundChip
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
; port: VideoArray
; port: VideoArrayData
; number: DmaClearMask
; number: PrintScreenState
;; The names of the Tandy 1000 SX's BIOS, $FC000-$FFFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; In <BoardFlags>: the first diskette drive has 80 tracks.
DRIVE_A_80_TRACKS = 1

;; There is no such function.
ERROR_COMMAND = 1

;; In <VideoArray>: the color of the border.
BORDER_COLOR = 2

;; In <BoardFlags>: the keyboard sends the codes of a PC's, so <PcKeyboardInterrupt> reads it. The BIOS never sets this.
PC_KEYBOARD = 4

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; In <ShiftKeysDown>: Hold, or Ctrl and Num Lock on a PC's keyboard, has stopped the machine.
PAUSED = 8

;; The data would cross a boundary of 64K, which the DMA controller can't.
ERROR_64K = 9

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; The segment of the BIOS's variables.
BIOS_DATA = 64

;; For <DmaMode>: channel 2 writes the diskette's bytes to memory.
DMA_DISKETTE_READ = 70

;; The segment of <PrintScreenState>.
PRINT_SCREEN_DATA = 80

;; In <DrivesAtHome>: the diskette controller has interrupted.
DISKETTE_INTERRUPT = 128

;; The adapter or the drive didn't answer.
ERROR_TIME_OUT = 128

;; In <ShiftState>: Ins has turned inserting on.
INSERT_ON = 128

;; In <RestartFlag>: start again with the same locks, and in version 2 without testing the memory.
WARM_START = 4660

;; The segment of the monochrome adapter's memory.
MONOCHROME_MEMORY = 45056

;; The segment of the display's memory, as the processor sees it.
COLOR_MEMORY = 47104

;; Their segment.
TEST_DATA = 48104

;; The segment that the ROMs are in.
BIOS_SEGMENT = 61440

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = 983040

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
PrintScreenState = $00

;; The first port of each of up to four serial adapters, a word each, or 0.
SerialPorts = $00

;; The segment after the memory that the sizing found, where the display's memory goes.
TestMemoryEnd = $00

;; Channel 0's count, less 1, of the refresh of the memory.
DmaCount0 = $01

;; How many of the memory's errors show, up to 15.
TestErrors = $02

;; Channel 2's address, of the diskette.
DmaAddress2 = $04

;; 1 while the memory has no error, and what was written where it has one.
TestWritten = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; <ShiftState>'s locks before the machine started again.
TestShiftState = $06

;; The command register, and the status when it is read.
DmaCommand = $08

;; The first port of each of up to four printers, a word each, or 0.
PrinterPorts = $08

;; <RestartFlag> before the tests of the memory.
TestRestartFlag = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; The segment of the display's memory that the tests write to.
TestDisplay = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Any write resets the controller.
DmaReset = $0D

;; Any write turns all channels on.
DmaClearMask = $0E

;; How many times 64K the sizing found.
TestMemoryBlocks = $0E

;; Which channels are off, a bit each.
DmaAllMasks = $0F

;; The display adapters on the bus: bit 0, a color one, and bit 1, a monochrome one.
TestCards = $0F

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 8087; 2 and 3, always 1; 4 and 5, the
;; display; 6 and 7, the number of drives, less 1; 8, no DMA controller; 9 to 11, serial ports; 12, the joysticks; 14
;; and 15, printers.
Equipment = $10

;; The memory's size in kilobytes, without the 16 that the display keeps.
MemorySize = $13

;; The memory's size in kilobytes, with the display's.
TotalMemory = $15

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
ShiftState = $17

;; The lock keys that are down now, and <PAUSED>.
ShiftKeysDown = $18

;; The character code typed so far with the Alt key and the keypad's digits.
KeypadCode = $19

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
KeyBufferHead = $1A

;; Where the next key's code goes into <KeyBuffer>.
KeyBufferTail = $1C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
KeyBuffer = $1E

;; The controller's commands.
InterruptControl = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 2, the hard disk; 3 and
;; 4, the serial ports; 5, the vertical retrace; 6, the diskette; 7, the printer.
InterruptMask = $21

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
DrivesAtHome = $3E

;; Bits 0 to 3 are 1 for a drive whose motor is on.
MotorsOn = $3F

;; The timer's ticks until the motors go off.
MotorCount = $40

;; The counter whose end is the timer's interrupt.
Timer0 = $40

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
DisketteStatus = $41

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; Up to seven bytes of status from the diskette controller.
ControllerStatus = $42

;; The counter for the speaker.
Timer2 = $42

;; The counters' modes.
TimerControl = $43

;; The mode, 0 to 10.
DisplayMode = $49

;; The characters in a line, a word.
Columns = $4A

;; The bytes of display memory that a page takes.
PageLength = $4C

;; The offset of the shown page in display memory.
PageStart = $4E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
CursorPositions = $50

;; The cursor's last and first scan lines, in that order.
CursorShape = $60

;; The keyboard's scan code.
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 4, the speaker inside is off, on the SX; 5 and 6, what sounds: 0,
;; the timer; 2, the expansion bus; 3, the sound chip; 7, clear the keyboard.
BoardControl = $61

;; Written: bits 1 and 2, the keyboard's data and clock; 3, the processor runs at 7.16 MHz, on the SX. Read: bit 4,
;; the display has memory of its own, 256K, and 6, the monitor is a monochrome one, both on the SX; 5, counter 2's
;; output.
BoardStatus = $62

;; The page that shows.
DisplayPage = $62

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
CrtcPort = $63

;; What was last written to the adapter's mode register.
ModeRegister = $65

;; What was last written to <ColorPort>.
ColorRegister = $66

;; Where a far call goes: the offset of the start of an adapter's ROM, and then its segment.
RomEntry = $67

;; The segment of <RomEntry>.
RomEntrySegment = $69

;; The unexpected interrupt that came last: its bit in the interrupt controller, or $FF for a program's.
LastInterrupt = $6B

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
Ticks = $6C

;; The high word of <Ticks>.
TicksHigh = $6E

;; Not 0 when midnight has passed since the time was last read or set: how many times it did.
MidnightPassed = $70

;; Bit 7 is 1 after Ctrl and Break.
BreakPressed = $71

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
RestartFlag = $72

;; Where the values of the 6845's registers are, like <ModeTable>.
ModeTableVector = $74

;; Where the diskette drives' table is, like <DisketteTable>.
DisketteTableVector = $78

;; How long to wait for each of four printers, a byte each.
PrinterTimeouts = $78

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
FontVector = $7C

;; How long to wait for each of four serial adapters, a byte each.
SerialTimeouts = $7C

;; The offset of the keyboard buffer's start.
KeyBufferStart = $80

;; Bits 16 to 19 of channel 2's addresses.
DmaPage2 = $81

;; Bits 16 to 19 of channel 3's addresses.
DmaPage3 = $82

;; The offset of the keyboard buffer's end.
KeyBufferEnd = $82

;; Bits 16 to 19 of channel 1's addresses.
DmaPage1 = $83

;; What was last written to <PageRegister>.
ShownPages = $8A

;; Bits 1 to 3, where the board's memory with the display's is, as the number of a 128K; 7, the interrupt that can't be
;; masked may come. On the SX also bit 0, the board's display is off, and 4, the display has 256K.
MemoryControl = $A0

;; A far routine that gets each key of Tandy's keyboard but Break's 0, in AX, before <KeyBuffer> does, or 0. With carry
;; set the key goes no further.
KeyRoutine = $B0

;; $FF when F1 was down at the start: the palette is grays, for a monochrome monitor.
GrayPalette = $B4

;; What the startup found on the board and its bus: <DRIVE_A_80_TRACKS> and those after it.
BoardFlags = $B5

;; What was last written to <HighPageRegister>.
HighPages = $B7

;; The sound chip, an SN76496.
SoundChip = $C0

;; Where the shapes of characters 0 to 127 are for the graphics modes, like <Font>. An IBM PC has no vector for them.
LowFontVector = $0110

;; Bit 0 turns an expansion unit on.
ExpansionEnable = $0213

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The display's mode register: bit 0, 80 columns, or the graphics modes that take 32K; 1, graphics; 2, no color; 3,
;; the picture shows; 4, 640 dots; 5, characters blink.
ColorMode = $03D8

;; The display's color register: bits 0 to 3, the background; 4, the bright palette, and 5, the other one, of 4 colors.
ColorPort = $03D9

;; Written: the number of a register of the video array, whose value then goes to <VideoArrayData>. While it is $10 or
;; more, the picture is wrong. Read: the display's status: bit 0, the memory may be used without snow; 1, the light
;; pen's trigger; 2, the light pen's switch; 3, the vertical retrace.
VideoArray = $03DA

;; Any write forgets the light pen's trigger.
LightPenReset = $03DB

;; Bit 0, modes of 64K; 3 and 4, address bits 17 and 18 of the shown memory; 5 and 6, those of the memory that the
;; processor sees; 7, the display has 256K.
HighPageRegister = $03DD

;; The value of the video array's register that <VideoArray> named last.
VideoArrayData = $03DE

;; Bits 0 to 2, which 16K of the memory the display shows; 3 to 5, which the processor sees at <COLOR_MEMORY>; 6 and
;; 7, how the 6845's lines go through the memory.
PageRegister = $03DF

;; Bit 1 makes the two drives change places, on the SX.
DriveSwap = $03F1

;; Bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 and 5, the two drives' motors; 6, the terminal count,
;; which ends a transfer without DMA.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 5, it moves bytes; 6, it has a byte to give; 7, it is ready for a
;; byte.
DisketteState = $03F4

;; The diskette controller's data.
DisketteData = $03F5

;; What the machine shows at the start, from the second character to the $.
Message = $FC000

;; Characters 128 to 255, with 8 bytes each, a row each from the top. <FontVector> has it at first.
HighFont = $FC0A3

;; The tests at the start, from <Restart>. First the ports are set up, with the display in 40 columns, before its memory
;; is used.
;; In: SI = <RestartFlag>, DI = the locks of <ShiftState>
TestMachine = $FC4A3

;; Turns the sound off, and looks for adapters on the bus, with the board's display off.
;; Out: SS = the cards: bit 0, a color one, and bit 1, a monochrome one
FindCards = $FC563

;; Tests the first 384 bytes of <TEST_DATA> with $0000, $5555, $AAAA and $FFFF.
;; In: ES = the segment of the display that shows texts
TestDisplayMemory = $FC622

;; Shows where the display's memory fails, and stops. SS, SP and DS hold what the registers have no room for.
;; In: AX = what was written, DX = what was read, DI = the offset
ShowDisplayError = $FC667

;; What <ShowDisplayError> shows, with room for the numbers.
DisplayErrorTexts = $FC6B2

DataErrorText = $FC6D6

;; Sets a stack up in the display's memory, and tests the printer's port.
;; In: SS = the cards, ES = the segment of the display that shows texts
TestPrinterPort = $FC6FB

PrinterPortError = $FC73F

;; Resets the DMA controller, tests channel 0's address, and starts the refresh.
TestDma = $FC754

;; Tests counter 2 with each bit. After an error it goes round forever, so that the signals can be measured.
TestTimer = $FC7AC

TimerError = $FC7EF

;; Starts the refresh and the clock, and finds out how much memory there is, 64K at a time.
FindMemorySize = $FC7FF

;; Moves the display to the memory's end, and shows how much memory there is.
;; In: BH = the value for <MemoryControl>
ShowMemorySize = $FC8CB

MemorySizeText = $FC909

;; The sizes with 128K for the display and what else is there, for no block of 64K before it and more. They go on with
;; those of <OwnMemorySizes>.
MemorySizes = $FC91C

;; The same with 256K for the display.
OwnMemorySizes = $FC922

;; Tests the port that clears the keyboard with each bit, until it works.
TestKeyboardPort = $FC937

KeyboardPortError = $FC955

;; Sets the interrupt controller up, and tests its mask with each bit.
TestInterruptController = $FC96F

InterruptControllerError = $FC9C0

;; Never gets here.
StopHere = $FC9D0

;; Fills the memory with a pattern that is different at each address, and compares it. <WARM_START> leaves that out.
TestMemory = $FC9D2

;; Fills the memory with 0.
ClearMemory = $FCABC

;; Goes on with <StartMachine>, or stops after an error in the memory.
EndTests = $FCAF9

MemoryErrorText = $FCB06

MemoryErrorTitles = $FCB17

;; Shows an error of the memory in a line of its own, and after 15 of them in the last one.
;; In: SI = what was written, DI = what was read, BP = the segment, BX = the offset
;; Keeps: BX, CX, BP
ShowMemoryError = $FCB36

;; Shows a number in hexadecimal, and returns by SI, as it can run without a stack.
;; In: AX = the number, ES:DI = the place on the display, SI = where to go on
;; Out: DI = the place after it, CX = 0
;; Keeps: SI
ShowWord = $FCB9A

;; Shows a text that ends with a 0.
;; In: SI = the text's offset in the BIOS's segment, ES:DI = the place on the display
;; Out: DI = the place after it
;; Keeps: AH, BX, CX, DX
ShowText = $FCBB7

;; Fills the display with blanks and sets its 6845 up. It returns by DI, as it runs without a stack.
;; In: ES = the display's segment, DX = the 6845's port, SI = the 16 values for its registers, DI = where to go on
;; Out: DI = the same, CX = 0
ClearDisplay = $FCBC2

;; Interrupt $13: the diskette drives' services. A 1000 without a DMA controller has no memory that moves bytes by
;; itself, so interrupts wait there until all sectors have moved. After a time out while they move, and after function 5
;; has given its command, they are still off when it returns.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;;     format a track; for functions 2 to 5: DL = the drive, 0 to 3, DH = the head, CH = the track, CL = the first
;;     sector, AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and
;;     its size for each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, but function 5 leaves it clear for a drive above 3, AL =
;;     0, or the status for function 1; function 5 leaves no number there, and a function above 5 leaves AL as it was,
;;     and in version 1 AH too
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
DisketteServices = $FCBE2

;; The six functions of <DisketteServices> with a DMA controller.
DmaFunctions = $FCC04

;; The six functions of <DisketteServices> without a DMA controller.
PolledFunctions = $FCC10

;; Answers a function that <DisketteServices> doesn't have.
;; Out: AH = <ERROR_COMMAND> in the 1000 SX, and the function in the 1000
BadDisketteFunction = $FCC1C

;; Resets the diskette controller, and gives it the step rate and the head's times of <DisketteTable>.
ResetController = $FCC26

;; Function 1 of <DisketteServices>.
;; Out: AL = <DisketteStatus>, AH = the same, carry = set when it is not 0
ReadDisketteStatus = $FCCAB

;; Function 2 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, ES:BX = where they go, DX and CX as <DisketteServices> has them
ReadSectors = $FCCBE

;; Function 3 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, ES:BX = the sectors, DX and CX as <DisketteServices> has them
WriteSectors = $FCCC7

;; Function 4 of <DisketteServices>, with a DMA controller, which counts the bytes and moves none.
;; In: AL = the number of sectors, ES:BX = any memory that doesn't cross a boundary of 64K, DX and CX as
;;     <DisketteServices> has them
VerifySectors = $FCCD0

;; Moves the head, gives the controller its command, and waits for the end.
;; In: AL = the command, DX and CX as <DisketteServices> has them, carry = set when <SetUpDma> failed
StartOperation = $FCCD7

;; Function 2 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = where they go, DX and CX as <DisketteServices> has them
ReadPolled = $FCD59

;; Function 3 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = the sectors, DX and CX as <DisketteServices> has them
WritePolled = $FCD64

;; Function 4 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = any memory, DX and CX as <DisketteServices> has them
VerifyPolled = $FCD6F

;; Moves the head, gives the controller its command, and moves the bytes, or for a verify drops them. Interrupts wait
;; from the command's last byte to the end. After a time out they stay off.
;; In: AL = the command, carry = set when <CheckMemory> failed, on the stack the number of bytes, then AX and CX as
;;     <DisketteServices> got them
StartPolled = $FCD77

;; Checks that a transfer of the processor's own stays in a segment, and turns ES:BX into the segment that starts
;; nearest to it if it doesn't. The second check of the offset never fails, as the bytes are a multiple of 128, but the
;; new segment can be past the megabyte's end.
;; In: AL = the number of sectors, ES:BX = the memory
;; Out: AX = the number of bytes, ES:BX = the memory, carry = set when it doesn't fit, with <DisketteStatus> <ERROR_64K>
;; Keeps: CX, DX
CheckMemory = $FCECE

;; Function 5 of <DisketteServices>, without a DMA controller.
;; In: AL = the number of sectors, ES:BX = four bytes for each, DX as <DisketteServices> has it
FormatPolled = $FCF33

;; Function 5 of <DisketteServices>, with a DMA controller.
;; In: AL = the number of sectors, whose size says how many bytes the DMA may move, ES:BX = four bytes for each sector
;;     on the track, DX as <DisketteServices> has it
FormatTrack = $FCFDB

;; Ends <DisketteServices> with carry clear.
;; Out: AH = <DisketteStatus>
AnswerWithoutError = $FD03F

;; Ends <DisketteServices> with carry set.
;; Out: AH = <DisketteStatus>
AnswerWithError = $FD046

;; Ends <DisketteServices>: the motor stays on for as long as the table says.
;; In: AX = the answer, carry = set when it failed
EndDisketteServices = $FD04B

;; Interrupt $0E: the diskette controller is done.
;; Keeps: AX, DX, DS
DisketteInterrupt = $FD06B

;; Waits a second or two for the diskette's interrupt.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
WaitForInterrupt = $FD082

;; Waits until the diskette controller has results after a transfer without a DMA controller, and drops the bytes that
;; it gives until then.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
WaitForResults = $FD0A7

;; Sets channel 2 of the DMA controller up.
;; In: AH = <DMA_DISKETTE_READ> or one of those after it, AL = the number of sectors, ES:BX = the memory
;; Out: carry = set when the memory crosses a boundary of 64K, which sets <DisketteStatus> to <ERROR_64K>
;; Keeps: CX, DX, ES
SetUpDma = $FD0DB

;; Gives the diskette controller a byte, after at most 65,536 looks.
;; In: AL = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
SendByte = $FD16A

;; Waits until the diskette controller takes a byte.
;; Out: carry = clear when it does, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
WaitToGive = $FD19A

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; In: CX = how many bytes at most, DS = the BIOS's segment
;; Out: AH = the first byte, carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: DX, ES
ReadResults = $FD1C2

;; Starts a drive's motor when it is off, and moves its head to a track, after a move to track 0 if there was none since
;; the last reset.
;; In: DL = the drive, DH = the head, CH = the track, ES:SI = the diskette table, DS = the BIOS's segment
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: AX, CX, DX
MoveToTrack = $FD216

;; Asks the diskette controller how a reset or a move of the head went.
;; Out: AH = its status, AL = the track, carry = set when it doesn't answer, DisketteStatus = the errors so far
;; Keeps: CX, DX, SI
ReadInterruptStatus = $FD2DF

;; Turns the diskette controller's results into <DisketteStatus>.
;; In: DS = the BIOS's segment
SetError = $FD306

;; The errors of <DisketteStatus> for the bits of the controller's results, from bit 0: no mark, protected against
;; writing, no sector, nothing, late data, a wrong check, nothing, past the last sector.
DisketteErrors = $FD32C

;; Out: ES:SI = the diskette table that <DisketteTableVector> has
;; Keeps: AX, BX, CX, DX
FindDisketteTable = $FD334

;; Gives the diskette controller bytes of the diskette table.
;; In: BX = the first byte's place, CX = how many
;; Out: BX = the place after the last, carry = set when it failed
;; Keeps: CX, DX
SendTableBytes = $FD349

;; Gives the diskette controller bytes of the diskette table, and waits until it takes the last one.
;; In: BX = the first byte's place, CX = how many
;; Out: DH = the last byte, for the caller to send, BX = its place, carry = set when it failed
;; Keeps: CX
SendAllButLast = $FD35B

;; Gives the diskette controller the diskette table's first two bytes, with bit 0 of the second set: no DMA.
;; In: BX = 0
;; Out: carry = set when it failed
;; Keeps: CX, DX
SendTimesWithoutDma = $FD376

;; The segment for the addresses of the graphics modes.
DisplaySegment = $FD390

;; Scrolls a window in a graphics mode, for <ScrollWindow>.
;; In: AH = the window's columns, AL = how many rows to scroll, or 0 to clear the window, DH = the window's last row, or
;;     anything when it scrolls down, DL = its last column, CH = its first row, on the stack the direction, 0 up or 1
;;     down, and then what <SaveRegisters> put there
ScrollGraphics = $FD392

;; Finds which character is at the cursor's place in a graphics mode: gathers the dots that aren't of color 0, and looks
;; for that shape in <Font> and then in <HighFont>, or where the program put them.
;; In: DH = the row, DL = the column
;; Out: AL = the character, or 0 when there is none like it, AH = the bits of all colors in it, or 0 then
ReadGraphicsCharacter = $FD546

;; Writes a character from the cursor's place on in a graphics mode, as often as wanted, over the ends of lines, but not
;; past the screen's end.
;; In: AL = the character, AH = its color, with bit 7 set to turn the bits over that it has, CX = how often, DH = the
;;     row, DL = the column
WriteGraphicsCharacter = $FD6D4

;; Turns four dots into 16 bits: the color for each dot of 1.
;; In: AL = the dots, in its high half, AH = the color, in its low half
;; Out: BX = the bits, AL = the next four dots, in its high half, CX = 0
;; Keeps: DX
ExpandColor = $FD880

;; A step on the way to mode 10 in <WriteGraphicsCharacter>.
DrawWideFar = $FD89B

;; Interrupt $11: what the machine has.
;; Out: AX = <Equipment>
;; Keeps: BX, DS
ReadEquipment = $FD89E

;; Interrupt $12: how much memory there is.
;; Out: AX = <MemorySize>, in kilobytes
;; Keeps: BX, DS
ReadMemorySize = $FD8AE

;; Saves an interrupt's registers for <RestoreRegisters>. From the stack's top they are ES, DS, BP, DI, SI, DX, CX and
;; BX, a word each, so a service that gives CX back puts it at [BP+12].
;; Out: BP = where they are on the stack, interrupts on
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
SaveRegisters = $FD8BE

;; Ends an interrupt that began with <SaveRegisters>.
RestoreRegisters = $FD8CF

;; Checks the number of a service's function.
;; In: AH = the function, DI = twice the number of functions
;; Out: DI = twice the function, for a table of words, DS = the BIOS's segment, carry = set when there is no such
;;     function
;; Keeps: AX, BX, CX, DX, SI, BP, ES
CheckFunction = $FD8D8

;; In: BL = 0 for the place in DX, or 1 for the cursor's, DH = the row, DL = the column, BH = the page, which counts
;;     only in the text modes
;; Out: ES:BX = the character's place in the display's memory
;; Keeps: AX, CX, DX, SI, DI, BP, DS
FindTextPlace = $FD8EF

;; The place of a character's first line in a graphics mode.
;; In: DH = the row, DL = the column
;; Out: BX = its offset in <DisplaySegment>
;; Keeps: AX
FindGraphicsPlace = $FD951

;; The place of a dot in a graphics mode.
;; In: CX = the column, DX = the line
;; Out: BX = its byte's offset in <DisplaySegment>, CL = how many bits are to the right of the dot in its byte
;; Keeps: AX
FindDotPlace = $FD954

;; Out: CX = the column of a character's first dot, DX = its line
;; In: DH = the row, DL = the column
;; Keeps: AX, BX
FindDotOfCharacter = $FDA72

;; In: BL = the page
;; Out: DH = the cursor's row, DL = its column
;; Keeps: AX, BX, CX
GetCursorPlace = $FDA87

;; Moves two places by a row of text: down when the window scrolls up, or up.
;; In: SI = a place, DI = another, BP = the stack of <ScrollWindow>
;; Out: SI = its new place, DI = the other's
;; Keeps: AX, BX, CX, DX
NextTextRow = $FDA92

;; Moves two places by a row of characters in a graphics mode: down when the window scrolls up, or up.
;; In: SI = a place, DI = another, BP = the stack of <ScrollGraphics>
;; Out: SI = its new place, DI = the other's
;; Keeps: AX, BX, CX, DX
NextGraphicsRow = $FDAAC

;; Turns a color adapter's picture off in modes 2 and 3, at the next vertical retrace, so that a scroll makes no snow.
;; Keeps: AX, BX, CX, DX
HidePicture = $FDABE

;; Turns the picture on again after <HidePicture>.
;; Keeps: BX, CX
ShowPicture = $FDADB

;; Sounds the speaker for a short time.
;; Keeps: AX, BX, CX, DX
Beep = $FDAE8

;; Out: carry = set in modes 2 and 3, in which a color adapter makes snow
;; Keeps: AX, BX, CX, DX
CheckSnow = $FDB0B

;; Interrupt $1A: the clock's services, and which sound the machine gives out.
;; In: AH = 0 to read the time, 1 to set it, $80 to choose the sound, CX = the time's high word, DX = its low word, in
;;     ticks since midnight, AL = the sound: 0, the timer; 2, the expansion bus; 3, the sound chip
;; Out: for function 0, CX = the time's high word, DX = its low word, AL = not 0 when midnight passed since the last
;;     call
;; Keeps: DS
TimeServices = $FDB1D

;; Interrupt 8, 18.2 times a second: counts the ticks, stops the diskette's motor in time, and calls interrupt $1C for
;; the programs.
;; Keeps: AX, DX, DS
TimerInterrupt = $FDB6A

;; Out: zero = set when the keyboard's buffer has no room, SI = where <KeyBufferTail> would go next
;; Keeps: AX, BX, CX, DX, DI
CheckRoom = $FDBB4

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: SI = the pointer
;; Out: SI = the next one
;; Keeps: AX, BX, CX, DX, DI
AdvanceKeyPointer = $FDBC0

;; In: SI = one of the tables below, AL = the key's place in it, from 1
;; Out: AL = the table's byte
;; Keeps: BX, CX, DX, SI, DI, DS
FindInTable = $FDBCD

;; Interrupt 9 for a PC's keyboard: a key went down, or up, which bit 7 of its scan code says. Puts what it means into
;; the keyboard's buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
PcKeyboardInterrupt = $FDBDB

;; The scan codes of Ctrl, the left Shift, the right Shift, Alt, Caps Lock, Num Lock and Scroll Lock.
PcShiftKeys = $FDE1A

;; For each of <PcShiftKeys> a bit of <ShiftState>, and what else counts: for the first four, which bits stay when the
;; key goes down; for Caps Lock, the bit of <ShiftKeysDown> that it has while it is down; and for the other two, the key
;; that makes them mean something else.
PcShiftBits = $FDE21

;; The characters of the keys 1 to 70, and for the function keys the scan codes. $FE is a key that is dealt with
;; elsewhere, and $FF one that means nothing.
PcPlainKeys = $FDE2F

;; The same with Shift.
PcShiftedKeys = $FDE75

;; The same with Ctrl.
PcCtrlKeys = $FDEBB

;; The scan codes of the keys 1 to 70 with Alt.
PcAltKeys = $FDF01

;; The characters of the keypad's keys, 71 to 83.
PcKeypadDigits = $FDF47

;; The scan codes of the keypad's keys as cursor keys.
PcKeypadCursor = $FDF54

;; The same with Ctrl.
PcKeypadCtrl = $FDF61

;; The values of the 6845's registers 0 to 15 for each kind of mode, which <ModeTableVector> has at first. In text modes
;; 0 to 3 a character has nine lines, for Tandy's monitors, and on the monochrome display 14. F12 at the start chooses
;; <TelevisionModeTable>, and in version 2 also F2.
ModeTable = $FE000

;; Where the machine starts, and starts again. The tests must not lose the locks of the shift state when it starts
;; again.
;; In: RestartFlag = <WARM_START> to keep the locks, and in version 2 to leave the tests of the memory out
Restart = $FE05B

;; Goes on after the tests that have no memory to use: sets the vectors up, looks for what the machine has, and starts
;; the system.
;; In: TestMemoryEnd = where the memory ends, TestRestartFlag = <RestartFlag>, TestShiftState = the locks of
;;     <ShiftState>
StartMachine = $FE079

;; Copies offsets into vectors, with the BIOS's segment.
;; In: DS:SI = the offsets, ES:DI = the vectors, CX = how many, AX = the segment
;; Out: CX = 0, SI = the end of the offsets, DI = the end of the vectors
;; Keeps: AX, BX, DX
CopyVectors = $FE43A

;; Interrupt $18: there is no system on the diskette. Where an IBM PC has its BASIC, a Tandy asks for another diskette.
StartWithoutSystem = $FE43F

;; What <StartWithoutSystem> shows, up to the $.
InsertDisketteMessage = $FE44F

;; Shows a text at the cursor's place.
;; In: SI = its offset in the BIOS's segment. It ends with a $.
;; Out: SI = the offset of the $
PrintMessage = $FE489

;; Interrupt $15: a Tandy has no cassette.
;; Out: AH = $86: no such function, carry = set
CassetteServices = $FE49C

;; Any interrupt that the BIOS has no use for. When hardware made it, it is held off from now on.
;; Out: LastInterrupt = its bit in the interrupt controller, or $FF for a program's
;; Keeps: AX, DS
UnexpectedInterrupt = $FE4A2

;; Starts the ROMs of adapters on the bus, which begin with $55 and $AA, and have their length after it, in units of 512
;; bytes. All bytes together make 0.
;; In: DS = the first segment, CX = how many places to look at, 2K apart
;; Out: DS = the segment after the last place, CX = 0
StartRoms = $FE4CA

;; What a programmer left here.
Initials = $FE508

;; The values of the 6845's registers 0 to 15 like <ModeTable>, for a color adapter on the bus, whose characters have
;; eight lines. No mode uses the last 16.
CardModeTable = $FE50E

;; Sets the board's video array up for a mode: the palette, the border and the kind of colors.
;; In: DisplayMode = the mode
;; Keeps: BP, DI
SetUpVideoArray = $FE55E

;; Changes a color of the palette, at the next vertical retrace.
;; In: BL = the color to change, 0 to 15, BH = the color to show instead
;; Out: carry = set when BL is above 15
;; Keeps: BX, CX
SetPaletteRegister = $FE61A

;; Writes a pair of the 6845's registers.
;; In: BH = the first one's number, BL = the other's, CH = the value for the first one, CL = the one for the other
;; Keeps: AH, BX, CX
WriteCrtc = $FE643

;; Finds a dot for <ReadDot> and <WriteDot>.
;; In: CX = the column, DX = the line
;; Out: ES:BX = its byte, CL = how many bits are to the right of the dot in its byte, AH = the bits of a dot, at the
;;     byte's right, but only two of the four in modes 8 and 9, DL = the same, DH = the other bits, carry = set when
;;     there is no such dot
;; Keeps: AL
FindDot = $FE657

;; The palette for a monochrome monitor: 7 for the dark colors from 1 on, and 15 for the bright ones from 9 on.
GrayColors = $FE6B1

;; Interrupt $19: starts the first sector of the first diskette drive, at $07C00. After five tries without one, it is
;; <StartWithoutSystem>'s turn.
BootServices = $FE6F2

;; Where the sector starts.
BootSector = $FE722

;; What an 8250 divides its clock by, 1.8432 MHz over 16, for 110, 150, 300, 600, 1200, 2400, 4800 and 9600 baud.
BaudDivisors = $FE729

;; Interrupt $14: a serial port's services. A port that isn't there gets 0 in AH, and another
;; function no answer.
;; In: AH = 0 to set the port up, 1 to send, 2 to receive, 3 to read the status, AL = the character to send, or how to
;;     set it up: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the port,
;;     0 or 1
;; Out: AH = the line's status, of which function 2 gives only the errors, or 0 after a character was sent; after a time
;;     out, bit 7 is set, with the line's errors for function 1, and with all errors for function 2, AL = the modem's
;;     status, or the character sent or received, or 0 when none came
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
SerialServices = $FE739

;; The four functions of <SerialServices>.
SerialFunctions = $FE761

;; Ends <SerialServices> for a function that it doesn't have.
BadSerialFunction = $FE769

;; Function 0 of <SerialServices>.
;; In: AL = how to set the port up, DX = its first address
SetUpSerial = $FE76C

;; Function 1 of <SerialServices>.
;; In: AL = the character, DX = the port's first address, CX = its time out
SendSerial = $FE7A0

;; Function 2 of <SerialServices>.
;; In: DX = the port's first address, CX = its time out
ReceiveSerial = $FE7DC

;; Function 3 of <SerialServices>.
;; In: DX = the port's first address
ReadSerialStatus = $FE822

;; Ends <SerialServices>.
EndSerialServices = $FE82A

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;;     <ShiftState> for function 2
;; Keeps: BX, CX, SI, DI, DS
KeyboardServices = $FE82E

;; The three functions of <KeyboardServices>.
KeyboardFunctions = $FE843

;; Ends <KeyboardServices> for a function that it doesn't have.
BadKeyboardFunction = $FE849

;; Function 0 of <KeyboardServices>.
TakeKey = $FE84C

;; Function 1 of <KeyboardServices>. It ends with flags of its own, not the caller's.
LookAtKey = $FE874

;; Function 2 of <KeyboardServices>.
ReadShiftState = $FE890

;; Ends <KeyboardServices> with the caller's flags.
EndWithFlags = $FE893

;; Ends <KeyboardServices> with the flags as they are.
EndKeyboardServices = $FE894

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Delete start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
KeyboardInterrupt = $FE987

;; Stores a key without a character, and ends <KeyboardInterrupt>.
;; In: AL = the scan code
StoreScanCode = $FEAF4

;; Stores a key, and ends <KeyboardInterrupt>. <KeyRoutine> gets it first, when there is one, and can keep it from the
;; buffer.
;; In: AH = the scan code, AL = the character, CX = the shift state
StoreKey = $FEAF8

;; Ends <KeyboardInterrupt>: lets the keyboard go on, and stores the shift state.
;; In: CX = the shift state
EndKey = $FEB09

;; Ends <KeyboardInterrupt>.
LeaveKeyboardInterrupt = $FEB14

;; Ctrl went down or up. Down it takes Shift's place.
;; In: AH = the scan code, CX = the shift state
CtrlKey = $FEB18

;; The left Shift went down or up.
;; In: AH = the scan code, CX = the shift state
LeftShiftKey = $FEB2A

;; The right Shift went down or up.
;; In: AH = the scan code, CX = the shift state
RightShiftKey = $FEB39

;; Alt went down or up. Down it takes Shift's place and begins a new character from the keypad, and up it ends that.
;; In: AH = the scan code, CX = the shift state
AltKey = $FEB48

;; Caps Lock locks or unlocks. The keyboard sends the key's code for down when it locks, and the one for up when it is
;; pressed again.
;; In: AH = the scan code, CX = the shift state
CapsLockKey = $FEB6D

;; Num Lock locks or unlocks, like <CapsLockKey>. With Ctrl it doesn't lock.
;; In: AH = the scan code, CX = the shift state
NumLockKey = $FEB92

;; Hold went down or up. In the 1000 SX, bit 1 of <ShiftKeysDown> says that it is down.
;; In: AH = the scan code, CX = the shift state
HoldKey = $FEBBC

;; Insert went up. It was the plus if Num Lock and Shift said so.
;; In: CX = the shift state
InsertUp = $FEBEB

;; Where an IBM PC has its <DisketteServices>.
OldDisketteServices = $FEC59

;; A key of the cursor's, the keypad, F11, F12, Break or Delete went down.
;; In: AL = the scan code, AH = the same, CX = the shift state
PadKey = $FEC5C

;; Ctrl, Alt and Delete: starts the machine again with <WARM_START>.
RestartMachine = $FED9A

;; Ctrl and Break: empties the keyboard's buffer, calls interrupt $1B, and stores a 0.
;; In: CX = the shift state
BreakKey = $FEDA7

;; Shift and Print: prints the screen, if the keyboard's buffer has room.
PrintScreenKey = $FEDC7

;; Puts a key into the keyboard's buffer, or beeps when that is full.
;; In: AX = the key
;; Keeps: BX, CX
PutKey = $FEDD4

;; Out: carry = set when the keyboard's buffer has no room, SI = where <KeyBufferTail> would go next
;; Keeps: AX, BX, CX, DX, DI
CheckBufferRoom = $FEDF6

;; In: BX = one of the tables below, AL = the key's place in it, from 1
;; Out: AL = the table's byte
;; Keeps: BX, CX, DX, SI, DI, DS
TranslateKey = $FEE11

;; Clears the keyboard, so that it can send its next code, and lets the next interrupt come once the caller turns
;; interrupts on again.
;; Keeps: AH, BX, CX, SI, DI
EndKeyboardInterrupt = $FEE1D

;; The characters of the keys 1 to 70, and scan codes for those that have none: the function keys, Up and Left. $FE is a
;; key that is dealt with elsewhere, and $FF one that means nothing.
PlainKeys = $FEE2F

;; The same with Shift.
ShiftedKeys = $FEE75

;; The same with Ctrl. Codes above $83 are Tandy's own.
CtrlKeys = $FEEBB

;; The scan codes of the keys 1 to 70 with Alt.
AltKeys = $FEF01

;; The keys 71 to 95 as characters, or their scan codes: 7, 8, 9, Down, 4, 5, 6, Right, 1, 2, 3, 0, the minus on
;; Delete, Break, the plus on Insert, the point, Enter, Home, F11, F12 and five codes that no key has.
KeypadDigits = $FEF47

;; The same keys as the cursor's, or with Shift. Some are characters.
KeypadCursor = $FEF60

;; The same with Ctrl.
KeypadCtrl = $FEF79

;; The same with Alt.
KeypadAlt = $FEF92

;; How the diskette drives are used, which <DisketteTableVector> has at first. A step takes 8 ms and the head loads in 4
;; ms, the motor stops after 37 ticks, a sector has 512 bytes and a track 9 of them, the gap between two is 42 bytes, or
;; 80 in a format, which fills them with $F6, the head shakes for 25 times about 4 ms at 4.77 MHz, and the motor starts
;; in 4 times 65,536 loops.
DisketteTable = $FEFC7

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DI, BP, DS, ES
PrinterServices = $FEFD2

;; The three functions of <PrinterServices>.
PrinterFunctions = $FEFF5

;; Ends <PrinterServices> for a function that it doesn't have.
BadPrinterFunction = $FEFFB

;; Function 0 of <PrinterServices>.
;; In: AL = the character, DX = the printer's first address, CX = its time out
PrintCharacter = $FEFFD

;; Function 1 of <PrinterServices>.
;; In: DX = the printer's first address
ResetPrinter = $FF025

;; Ends <PrinterServices> without a time out.
;; In: DX = the printer's control register, CL = AL's value for the caller
AnswerWithoutTimeOut = $FF036

;; Function 2 of <PrinterServices>.
;; In: DX = the printer's first address
ReadPrinterStatus = $FF03B

;; Reads the printer's status and ends <PrinterServices>.
;; In: DX = the printer's status register, CH = 1 after a time out, CL = AL's value for the caller
AnswerWithStatus = $FF03E

;; Ends <PrinterServices>.
EndPrinterServices = $FF049

;; Interrupt $10: the display's services. AH chooses one of <DisplayFunctions>, and another number does nothing. BX, CX
;; and DX are kept too, except by functions 3, 4, 15 and, for the memory's pages, 5, which give something back in them.
;; In: AH = the function
;; Keeps: SI, DI, BP, DS, ES
DisplayServices = $FF065

;; The seventeen functions of <DisplayServices>.
DisplayFunctions = $FF077

;; Ends <DisplayServices> for a function that it doesn't have.
BadDisplayFunction = $FF099

;; The values of the 6845's registers 0 to 15 like <ModeTable>, for a television, which F12 at the start chooses, and in
;; version 2 also F2. A character has eight lines, but on the monochrome display.
TelevisionModeTable = $FF0A4

;; For each of the modes 0 to 10: the place of its registers in <ModeTable>, the value for <ColorMode>, the columns, and
;; the high byte of a page's length.
ModeTables = $FF0F4

;; Function 0 of <DisplayServices>: sets a mode, clears the display's memory, and shows page 0. In modes 0 to 3 there
;; are characters, in 4 and 5 320 dots of 4 colors, in 6 640 dots of 2, in 8 160 dots of 16, in 9 320 dots of 16, and in
;; 10 640 dots of 4. Mode 7 is a monochrome adapter's.
;; In: AL = the mode, with bit 7 set to leave the memory as it is
SetMode = $FF120

;; Function 1 of <DisplayServices>.
;; In: CH = the cursor's first line, CL = its last one
SetCursorShape = $FF2EA

;; Function 2 of <DisplayServices>.
;; In: DH = the row, DL = the column, BH = the page
MoveCursor = $FF2F8

;; Moves a page's cursor.
;; In: DH = the row, DL = the column, BH = the page, which counts only in the text modes
;; Keeps: SI, BP
PlaceCursor = $FF2FE

;; Gives the 6845 the cursor's place in the shown page.
;; In: DH = the row, DL = the column
;; Keeps: SI, DI, BP
ShowCursorAt = $FF31F

;; Function 3 of <DisplayServices>.
;; In: BH = the page
;; Out: DH = the cursor's row, DL = its column, CX = <CursorShape>
ReadCursor = $FF339

;; Function 4 of <DisplayServices>.
;; Out: AH = 1 when the light pen has a place, DH = its row, DL = its column, CH = its line, BX = its dot; or AH = 0
ReadPen = $FF356

;; Function 5 of <DisplayServices>: shows a page of a text mode, or for AL above $7F reads or changes which 16K of the
;; memory the display shows, and which one the processor sees.
;; In: AL = the page; or $80 to read the numbers, $81 to set the processor's, $82 to set the display's, $83 to set both,
;;     BL = the processor's 16K, BH = the display's
;; Out: BL = the processor's number now, BH = the display's, both only for AL from $80 to $83
;; A number above $83 does nothing. The carry for it is lost, as the flags of the caller come back.
ShowPage = $FF44A

;; Function 6 of <DisplayServices>.
;; In: AL = how many rows, or 0 to clear the window, CH = the window's first row, CL = its first column, DH = its last
;;     row, DL = its last column, BH = the color of the new rows
ScrollUp = $FF5C4

;; Scrolls a window, or clears it.
;; In: AL = how many rows, or 0 to clear the window, CX = the window's first row and column, DX = its last ones, BP =
;;     where the direction is on the stack, 0 up or 1 down, before what <SaveRegisters> put there
ScrollWindow = $FF5D3

;; Function 7 of <DisplayServices>.
;; In: AL = how many rows, or 0 to clear the window, CH = the window's first row, CL = its first column, DH = its last
;;     row, DL = its last column, BH = the color of the new rows
ScrollDown = $FF6A6

;; Function 8 of <DisplayServices>: reads what is at the cursor.
;; In: BH = the page
;; Out: AL = the character, AH = its color, or in a graphics mode as <ReadGraphicsCharacter> has them
ReadCharacter = $FF6B5

;; Function 9 of <DisplayServices>: writes a character with a color from the cursor on.
;; In: AL = the character, BL = the color, BH = the page, CX = how often
WriteWithAttribute = $FF6EA

;; Function 10 of <DisplayServices>: writes a character from the cursor on, and leaves the colors in the text modes.
;; In: AL = the character, BL = the color for a graphics mode, BH = the page, CX = how often
WriteCharacter = $FF6EE

;; Writes for <WriteWithAttribute> and <WriteCharacter>.
;; In: DL = 0 to write the color as well, AL = the character, BL = the color, BH = the page, CX = how often
WriteRepeated = $FF6F0

;; Function 11 of <DisplayServices>: the background and the border, or which colors modes 4 to 6 and 10 have.
;; In: BH = 0 for the background and the border, or in mode 6 the dots, BL = their color; or BH = 1 for the other
;;     colors, BL = 0 for green, red and brown, or 1 for cyan, magenta and white
SetColors = $FF75E

;; Function 12 of <DisplayServices>.
;; In: CX = the column, DX = the line, AL = the color, with bit 7 set to turn the bits over that it has
WriteDot = $FF802

;; Function 13 of <DisplayServices>.
;; In: CX = the column, DX = the line
;; Out: AL = the dot's color
ReadDot = $FF877

;; Function 14 of <DisplayServices>: writes a character at the cursor and moves that, over the ends of rows and with a
;; scroll at the bottom. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in a graphics mode
;; Out: AL = the character
WriteTerminal = $FF8B7

;; Function 15 of <DisplayServices>.
;; Out: AL = <DisplayMode>, AH = <Columns>, BH = the shown page
ReadMode = $FF951

;; Ends <DisplayServices>.
EndDisplayServices = $FF962

;; Function 16 of <DisplayServices>: changes the board's palette and border. There is no answer when a color or a
;; function isn't there, as the flags of the caller come back.
;; In: AL = 0 to change a color, BL = the color, BH = the one to show instead; or AL = 1 to change the border, BH = its
;;     color; or AL = 2 to change all, ES:DX = 16 colors and the border's, a byte each
SetPalette = $FF965

;; Out: BH = the shown page, or 0 in a graphics mode, BL = the same
;; Keeps: AX, CX, DX, SI, DI, BP
GetShownPage = $FFA49

;; Out: carry = set in a graphics mode
;; Keeps: AX, BX, CX, DX, SI, DI, BP
CheckGraphics = $FFA59

;; Characters 0 to 127, with 8 bytes each, a row each from the top.
Font = $FFA6E

;; Where an IBM PC has its <TimeServices>.
OldTimeServices = $FFE6E

;; Where an IBM PC has its <TimerInterrupt>.
OldTimerInterrupt = $FFEA5

;; The offsets of interrupts 8 to 31: the timer, the keyboard, the hard disk, the two serial ports, the vertical
;; retrace, the diskette and the printer, and then $10 to $1F, of which <ModeTable>, <DisketteTable> and <HighFont> are
;; no code.
Vectors = $FFEF3

;; The offsets of interrupts 0 to 7.
FirstVectors = $FFF23

;; What <LowFontVector> gets.
LowFontOffset = $FFF33

;; The BIOS's segment of variables, for interrupts.
DataSegment = $FFF35

;; An interrupt that does nothing.
DoNothing = $FFF53

;; Interrupt 5: prints the screen's characters on the first printer, and puts the cursor back. That is right only for
;; page 0: from another page the cursor gets page 0's place, and <PrintScreenState> stays 1, so nothing prints any more.
;; Keeps: AX, BX, CX, DX, DS
PrintScreen = $FFF54

;; Prints a character for <PrintScreen>.
;; In: AL = the character
;; Out: zero = clear after an error or a time out, CL = $FF then
;; Keeps: DX
PrintOne = $FFFAD

;; Goes to the printer's next line for <PrintScreen>. After an error it doesn't return, but stops the printing.
PrintNewLine = $FFFC0

;; Where the processor starts.
PowerOn = $FFFF0

;; When Tandy finished this BIOS.
BiosDate = $FFFF5

