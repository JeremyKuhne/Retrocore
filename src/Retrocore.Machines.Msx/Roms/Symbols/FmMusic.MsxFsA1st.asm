; rom: $4000-$7FFF sha256=62c287c03695832fa0c7105229274c52e90ea25d8f6abc301925de5ca8eaa49d
; data: $4000-$410F
; data: $4126-$413F
; data: $42D5-$42E4
; data: $43DC-$43F0
; data: $4768-$4FFF
; data: $504C-$5053
; data: $50B5-$50B7
; data: $50BA-$50BC
; data: $5143-$528E
; data: $5315-$5320
; data: $5421-$543B
; data: $55CA-$55CA
; data: $55FB-$55FB
; data: $56D6-$56DD
; data: $57EC-$57EC
; data: $57F1-$57F1
; data: $57F6-$57F6
; data: $57FB-$57FB
; data: $5828-$5828
; data: $582E-$582E
; data: $588B-$588B
; data: $589F-$589F
; data: $58BA-$58BA
; data: $59AA-$59AA
; data: $5BEC-$5C46
; data: $5DA0-$5DA0
; data: $5E7A-$5EB3
; data: $61AC-$61D7
; data: $6458-$646D
; data: $646F-$646F
; data: $66EE-$66F7
; data: $6770-$6796
; data: $6970-$6970
; data: $6973-$6973
; data: $6976-$6976
; data: $6979-$6979
; data: $697C-$697C
; data: $697F-$697F
; data: $6982-$6982
; data: $6B3E-$6B4D
; data: $6D42-$6D65
; data: $6D8C-$6DEF
; data: $6EE8-$6F76
; data: $6FB9-$6FCA
; data: $7036-$78FF
; data: $79A2-$79F7
; data: $7A55-$7A7C
; data: $7C37-$7FEC
; data: $7FF0-$7FFF
; equate: BASIC_PLAY_RETURN
; equate: Basic::AccumulatorToAddress
; equate: Basic::CloseAllFiles
; equate: Basic::ConvertToType
; equate: Basic::EvaluateAddress
; equate: Basic::EvaluateByte
; equate: Basic::EvaluateExpression
; equate: Basic::ExpandLine
; equate: Basic::FindVariable
; equate: Basic::FloatUnsigned
; equate: Basic::FreeStringOperand
; equate: Basic::GetNextCharacter
; equate: Basic::LoadVariable
; equate: Basic::NextStatement
; equate: Basic::ParseFileName
; equate: Basic::ReportError
; equate: Basic::ReserveString
; equate: Basic::WarmStart
; equate: FmPacControl
;; The names of the FS-A1ST's FM music, $4000-$7FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Open the file.
CALL_OPEN = 0

;; The Spectravideo SVI-728, for NTSC.
MODEL_SVI728 = 0

;; Starts a graphic character: the next byte is its code, 0 to 31, plus $40.
CHAR_GRAPHIC_HEADER = 1

;; The readings from one time to the next.
KEY_REPEAT = 1

;; The Yamaha CX5MU, for NTSC.
MODEL_CX5MU = 1

;; `ON`: the program traps the event.
TRAP_ON = 1

;; The interrupts from one reading of the keyboard to the next.
KEY_SCAN_PERIOD = 2

;; The Yamaha CX5M, for PAL, with a British keyboard.
MODEL_CX5M = 2

;; `STOP`: it is only noted for now.
TRAP_STOPPED = 2

;; The characters left in its string.
VOICE_STRING = 2

;; The Philips NMS 8250, an MSX2, for PAL.
MODEL_NMS8250 = 3

;; The Panasonic FS-A1WX, an MSX2+, for Japan.
MODEL_FSA1WX = 4

;; The bit of <KeyboardRow> that stops the cassette's motor.
MOTOR_BIT = 4

;; It has happened.
TRAP_HAPPENED = 4

;; The bit of <KeyboardRow> that goes to the tape.
CASSETTE_BIT = 5

;; The Panasonic FS-A1ST, an MSX turbo R, for Japan.
MODEL_FSA1ST = 5

;; The bit of <KeyboardRow> that turns the CAPS LOCK light off.
CAPS_LIGHT_BIT = 6

;; Flags of a file on a disk.
FILE_FLAGS = 7

;; The bit of <KeyboardRow> that is mixed with the sound, for the keys' click.
SOUND_BIT = 7

;; Its transposition.
FM_VOICE_TRANSPOSE = 8

;; How many eighths of a note the key stays on.
PART_GATE = 8

;; Its feedback.
FM_VOICE_FEEDBACK = 10

;; A line's address less one, which a line number becomes when the jump to it runs.
LINE_POINTER = 13

;; The register with the rhythm's bit, <FM_RHYTHM_ON>, and the drums' keys in bits 0 to 4: the hi-hat, the cymbal, the
;; tom-tom, the snare drum and the bass drum.
FM_RHYTHM = 14

;; A line number: two bytes follow.
LINE_NUMBER = 14

;; The size of the block.
CHANNEL_SIZE = 16

;; Not in a line: it follows <CONSTANT_REREAD>, and sends <Msx:GetNextCharacter> on to the text after the constant.
CONSTANT_SCANNED = 16

;; The first of the nine registers with the low 8 bits of a channel's frequency.
FM_FREQUENCY = 16

;; Its first operator.
FM_VOICE_OPERATOR_0 = 16

;; The length of a note, 1 to 64.
VOICE_LENGTH = 16

;; The kanji driver. Its function 0, in E, asks for the kanji mode with 0 in A, and 0 for the answer means characters of
;; one byte.
EXTENDED_KANJI = 17

;; The tempo, 32 to 255.
VOICE_TEMPO = 17

;; The readings until a key held down first comes again.
KEY_REPEAT_START = 20

;; Not in a line: the text pointer stays at it for a constant that <Msx:GetNextCharacter> has read, to give it again.
CONSTANT_REREAD = 30

;; The bit of <FM_RHYTHM> that makes channels 7 to 9 drums.
FM_RHYTHM_ON = 32

;; The last byte of the stack kept.
VOICE_STACK_END = 36

;; PRINT USING's sign at both ends of a string's field, since the yen has the backslash's place.
STRING_FIELD = 38

;; PRINT USING's sign for a whole string.
WHOLE_STRING = 64

;; The lines that slide in.
LOGO_LINES = 85

;; BASIC's sign for money: the yen, which Japanese characters have in the backslash's place.
CURRENCY = 92

;; Sets the volume. It follows.
QUEUE_VOLUME = 129

;; The token of `END`.
TOKEN_END = 129

;; Writes to a register of the FM chip. Its number and the value follow.
QUEUE_REGISTER = 130

;; Waits. The ticks follow.
QUEUE_WAIT = 131

;; Sets the voice. Its number follows.
QUEUE_VOICE = 132

;; Sets a volume that is added to the others. It follows.
QUEUE_FINE_VOLUME = 133

;; The function number of `ABS`.
FUNCTION_ABS = 134

;; Sets the volume of drums with an accent. It follows.
QUEUE_ACCENT_VOLUME = 134

;; Joins the next note to the last.
QUEUE_TIE = 135

;; Chooses the FM chip, or <MusicDriver> with bit 0 set.
QUEUE_MODE = 136

;; Plays the drums in its low 5 bits. Those with an accent follow, and the ticks.
QUEUE_DRUMS = 192

;; A program, from `CSAVE`.
TAPE_PROGRAM = 211

;; The device `CAS:`, the cassette recorder.
DEVICE_CASSETTE = 255

;; Ends the string.
QUEUE_END = 255

;; Any number of spaces in <StatementNames>.
STATEMENT_SPACES = 255

;; Introduces a function: its FUNCTION_ number follows.
TOKEN_FUNCTION = 255

.scope Queue

;; Not 0 if a byte was put back, which then is that byte's place in <QueueReturned>, from 1.
PUT_BACK = 2

.endscope

.scope Voice

;; The characters left of the string.
;; Also: VCXLEN (MSXTDB)
STRING_LENGTH = 2

;; What goes into the voice's queue next.
;; Also: NTICSX (MSXTDB)
PACKET = 8

;; The envelope's period.
;; Also: ENVLPX (MSXTDB)
ENVELOPE_PERIOD = 19

.endscope

.scope Bios

;; Starts the computer. The Z80 begins here at a reset.
;; Also: CHKRAM (MSX2TH)
CheckRam = $00

;; The port a program reads video RAM at.
VdpReadPort = $06

;; The port a program writes video RAM at.
VdpWritePort = $07

;; Checks that the character at HL is the one after the `RST`, and goes on as <Bios::NextCharacter>.
;; Also: SYNCHR (MSX2TH)
CheckCharacter = $08

;; Reads a byte in any slot.
;; Also: RDSLT (MSX2TH)
ReadSlot = $0C

;; Reads the next character of BASIC's text.
;; Also: CHRGTR (MSX2TH)
NextCharacter = $10

;; Writes a byte in any slot.
;; Also: WRSLT (MSX2TH)
WriteSlot = $14

;; Outputs a character to the screen, the printer or a file.
;; Also: OUTDO (MSX2TH)
OutputCharacter = $18

;; Calls a routine in any slot.
;; Also: CALSLT (MSX2TH)
CallSlot = $1C

;; Compares HL and DE.
;; Also: DCOMPR (MSX2TH)
CompareWords = $20

;; Puts a slot in one of the four pages.
;; Also: ENASLT (MSX2TH)
SelectSlot = $24

;; Sets the flags for the type of the value in <Accumulator>.
;; Also: GETYPR (MSX2TH)
GetValueType = $28

;; What kind of MSX this is. The first byte has the character set in bits 0 to 3 (1 is the international one), the order
;; of a date in bits 4 to 6 (1 is month, day, year, and 2 day, month, year), and bit 7 set for a frame of 50 Hz. The
;; second has the keyboard in bits 0 to 3 (1 is the international one, and 3 the British) and BASIC's version in the
;; rest. The third is the MSX's generation, 0 for the first.
Version = $2B

;; Calls a routine in any slot, both named after the `RST`.
;; Also: CALLF (MSX2TH)
CallSlotInline = $30

;; Every interrupt comes here.
;; Also: KEYINT (MSX2TH)
Interrupt = $38

;; Sets the sound chip and the printer up.
;; Also: INITIO (MSX2TH)
InitializeIo = $3B

;; Gives the function keys their first texts.
;; Also: INIFNK (MSX2TH)
InitializeFunctionKeys = $3E

;; Turns the picture off.
;; Also: DISSCR (MSX2TH)
ScreenOff = $41

;; Turns the picture on.
;; Also: ENASCR (MSX2TH)
ScreenOn = $44

;; Writes a register of the video chip.
;; Also: WRTVDP (MSX2TH)
WriteVdp = $47

;; Reads a byte of video RAM.
;; Also: RDVRM (MSX2TH)
ReadVram = $4A

;; Writes a byte of video RAM.
;; Also: WRTVRM (MSX2TH)
WriteVram = $4D

;; Readies the video chip for reading.
;; Also: SETRD (MSX2TH)
SetVramRead = $50

;; Readies the video chip for writing.
;; Also: SETWRT (MSX2TH)
SetVramWrite = $53

;; Fills video RAM with a byte.
;; Also: FILVRM (MSX2TH)
FillVram = $56

;; Copies video RAM to memory.
;; Also: LDIRMV (MSX2TH)
CopyFromVram = $59

;; Copies memory to video RAM.
;; Also: LDIRVM (MSX2TH)
CopyToVram = $5C

;; Changes the screen's mode.
;; Also: CHGMOD (MSX2TH)
SetScreenMode = $5F

;; Puts the colors on the screen.
;; Also: CHGCLR (MSX2TH)
SetColors = $62

;; The non-maskable interrupt.
;; Also: NMI (MSX2TH)
Nmi = $66

;; Clears all the sprites.
;; Also: CLRSPR (MSX2TH)
ClearSprites = $69

;; Sets screen 0 up, 40 characters to a line.
;; Also: INITXT (MSX2TH)
StartScreen0 = $6C

;; Sets screen 1 up, 32 characters to a line.
;; Also: INIT32 (MSX2TH)
StartScreen1 = $6F

;; Sets screen 2 up, 256 by 192 pixels.
;; Also: INIGRP (MSX2TH)
StartScreen2 = $72

;; Sets screen 3 up, 64 by 48 blocks.
;; Also: INIMLT (MSX2TH)
StartScreen3 = $75

;; Sets only the video chip to screen 0.
;; Also: SETTXT (MSX2TH)
SetScreen0 = $78

;; Sets only the video chip to screen 1.
;; Also: SETT32 (MSX2TH)
SetScreen1 = $7B

.endscope


;; Chooses a register of the FM chip.
FmRegister = $7C

;; Writes the register chosen.
FmData = $7D

.scope Bios continued

;; Sets only the video chip to screen 2.
;; Also: SETGRP (MSX2TH)
SetScreen2 = $7E

;; Sets only the video chip to screen 3.
;; Also: SETMLT (MSX2TH)
SetScreen3 = $81

;; Finds a sprite's pattern.
;; Also: CALPAT (MSX2TH)
SpritePatternAddress = $84

;; Finds a sprite's entry in the sprite table.
;; Also: CALATR (MSX2TH)
SpriteAddress = $87

;; Gets the bytes in a sprite's pattern.
;; Also: GSPSIZ (MSX2TH)
SpriteSize = $8A

;; Draws a character on a graphic screen.
;; Also: GRPPRT (MSX2TH)
GraphicCharacterOut = $8D

;; Silences the sound chip and empties the queues of `PLAY`.
;; Also: GICINI (MSX2TH)
InitializeSound = $90

.endscope


;; The printer's strobe in bit 0 when written, and its busy line in bit 1 when read.
PrinterStrobe = $90

;; The character for the printer.
PrinterData = $91

.scope Bios continued

;; Writes a register of the sound chip.
;; Also: WRTPSG (MSX2TH)
WritePsg = $93

;; Reads a register of the sound chip.
;; Also: RDPSG (MSX2TH)
ReadPsg = $96

.endscope


;; Video RAM's bytes, one after the other from the address set.
VdpData = $98

.scope Bios continued

;; Starts the music that waits in the queues.
;; Also: STRTMS (MSX2TH)
StartMusic = $99

.endscope


;; The video chip's registers and the address in video RAM when written, and its status when read.
VdpControl = $99

;; The palette of the MSX2's video chip, two bytes for each color.
VdpPalette = $9A

;; The register of the MSX2's video chip that its register 17 has chosen.
VdpIndirect = $9B

.scope Bios continued

;; Asks whether a key waits to be read.
;; Also: CHSNS (MSX2TH)
KeyWaiting = $9C

;; Waits for a key.
;; Also: CHGET (MSX2TH)
CharacterIn = $9F

.endscope


;; Chooses a register of the sound chip.
PsgSelect = $A0

;; Writes the register chosen.
PsgWrite = $A1

.scope Bios continued

;; Puts a character on the screen.
;; Also: CHPUT (MSX2TH)
CharacterOut = $A2

.endscope


;; Reads the register chosen.
PsgRead = $A2

;; The PCM sound's level, when written. Read, bits 0 and 1 count at 15.75 kHz.
PcmLevel = $A4

.scope Bios continued

;; Prints a character.
;; Also: LPTOUT (MSX2TH)
PrinterOut = $A5

.endscope


;; The PCM sound's control: bit 0 for the buffer, 1 for the sound of the whole machine, 2 for the filter's input, 3 for
;; the microphone, 4 to hold the sample. Bit 7 reads whether the level is below the sample's.
PcmControl = $A5

;; The PAUSE key, 1 in bit 0 while it has the machine paused. Written, bit 0 is its light, bit 1 lets it stop the Z80,
;; and bit 7 is the R800's light.
PauseControl = $A7

.scope Bios continued

;; Asks whether the printer is ready.
;; Also: LPTSTT (MSX2TH)
PrinterReady = $A8

.endscope


;; The primary slot of each 16K page, two bits each, page 0's the lowest.
SlotSelect = $A8

;; The keys of the row chosen, 0 for each that is down.
KeyboardColumns = $A9

;; The keyboard's row in bits 0 to 3, and four outputs, which <PpiControl> sets one by one: <MOTOR_BIT>,
;; <CASSETTE_BIT>, <CAPS_LIGHT_BIT> and <SOUND_BIT>.
KeyboardRow = $AA

.scope Bios continued

;; Follows the two bytes of a graphic character.
;; Also: CNVCHR (MSX2TH)
ConvertCharacter = $AB

.endscope


;; The 8255's control register. A byte with bit 7 clear sets one bit of <KeyboardRow>: the bit's number is in bits 1 to
;; 3 and its new value in bit 0.
PpiControl = $AB

.scope Bios continued

;; Has a line of a program typed.
;; Also: PINLIN (MSX2TH)
ReadProgramLine = $AE

;; Has a line typed.
;; Also: INLIN (MSX2TH)
ReadLine = $B1

;; Shows a question mark and has a line typed.
;; Also: QINLIN (MSX2TH)
ReadLineAfterQuestion = $B4

.endscope


;; Chooses a register of the clock chip.
ClockSelect = $B4

;; Reads or writes the register of the clock chip that <ClockSelect> chose, in the low four bits.
ClockData = $B5

.scope Bios continued

;; Asks whether CTRL and STOP are down.
;; Also: BREAKX (MSX2TH)
BreakPressed = $B7

;; Acts on STOP and CTRL+STOP.
;; Also: ISCNTC (MSXTDB)
CheckBreak = $BA

.endscope


;; The light pen's interface. Bit 4 of what it reads is 0 when the pen asked for the interrupt.
LightPenStatus = $BA

;; Resets the light pen's interrupt: bit 3 is the interface's own reset, and 5 the pen's.
LightPenControl = $BB

.scope Bios continued

;; Acts on STOP and CTRL+STOP while BASIC is in a statement.
;; Also: CKCNTC (MSXTDB)
CheckBreakRunning = $BD

;; Beeps.
;; Also: BEEP (MSX2TH)
Beep = $C0

;; Clears the screen.
;; Also: CLS (MSX2TH)
ClearScreen = $C3

;; Moves the cursor.
;; Also: POSIT (MSX2TH)
MoveCursor = $C6

;; Shows the function keys again if they were shown.
;; Also: FNKSB (MSX2TH)
RefreshFunctionKeys = $C9

;; Takes the function keys off the bottom line.
;; Also: ERAFNK (MSX2TH)
HideFunctionKeys = $CC

;; Shows the function keys on the bottom line.
;; Also: DSPFNK (MSX2TH)
ShowFunctionKeys = $CF

;; Goes back to the last text screen.
;; Also: TOTEXT (MSX2TH)
TextScreen = $D2

;; Reads a joystick or the cursor keys.
;; Also: GTSTCK (MSX2TH)
JoystickDirection = $D5

;; Reads a joystick's button or the space bar.
;; Also: GTTRIG (MSX2TH)
JoystickButton = $D8

;; Reads a touch pad.
;; Also: GTPAD (MSX2TH)
TouchPad = $DB

;; Reads a paddle.
;; Also: GTPDL (MSX2TH)
Paddle = $DE

;; Starts the cassette and finds a header.
;; Also: TAPION (MSX2TH)
StartTapeRead = $E1

;; Reads a byte from tape.
;; Also: TAPIN (MSX2TH)
ReadTape = $E4

.endscope


;; Chooses the register of the system chip, the S1990, that <SystemData> reads and writes.
SystemSelect = $E4

;; The S1990's register.
SystemData = $E5

;; Counts ticks of 3.911 us. A write sets both halves to 0.
SystemTimer = $E6

.scope Bios continued

;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $E7

.endscope


;; Its high half, which counts units of 1.0013 ms.
SystemTimerHigh = $E7

.scope Bios continued

;; Starts the cassette and writes a header.
;; Also: TAPOON (MSX2TH)
StartTapeWrite = $EA

;; Writes a byte to tape.
;; Also: TAPOUT (MSX2TH)
WriteTape = $ED

;; Stops the cassette after writing.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite = $F0

;; Starts or stops the cassette's motor.
;; Also: STMOTR (MSX2TH)
SetMotor = $F3

.endscope


;; The video chip's mode, for a cartridge that shows a picture of its own over the screen's: written along with the
;; chip's registers in an MSX2+.
VdpModeMirror = $F3

;; Whether the computer had started before a reset. The bits read back as they were written, or turned over: an MSX2+'s
;; `Bios::ReadResetStatus` and `Bios::WriteResetStatus` hide which.
ResetStatus = $F4

.scope Bios continued

;; Gets the room in a queue.
;; Also: LFTQ (MSXTDB)
QueueRoom = $F6

;; Puts a byte in a queue.
;; Also: PUTQ (MSXTDB)
PutInQueue = $F9

;; Moves the current pixel right.
;; Also: RIGHTC (MSXTDB)
MoveRight = $FC

.endscope


;; The 16K segment of the memory mapper in page 0. The ports of pages 1 to 3 follow it.
MapperPage0 = $FC

;; The mapper's segment in page 1.
MapperPage1 = $FD

;; The mapper's segment in page 2.
MapperPage2 = $FE

.scope Bios continued

;; Moves the current pixel left.
;; Also: LEFTC (MSXTDB)
MoveLeft = $FF

.endscope


;; The mapper's segment in page 3.
MapperPage3 = $FF

.scope Bios continued

;; Moves the current pixel up.
;; Also: UPC (MSXTDB)
MoveUp = $0102

;; Moves the current pixel up unless it is at the top.
;; Also: TUPC (MSXTDB)
MoveUpInside = $0105

;; Moves the current pixel down.
;; Also: DOWNC (MSXTDB)
MoveDown = $0108

;; Moves the current pixel down unless it is at the bottom.
;; Also: TDOWNC (MSXTDB)
MoveDownInside = $010B

;; Brings a point onto the screen.
;; Also: SCALXY (MSXTDB)
ClipPoint = $010E

;; Makes a point the current pixel.
;; Also: MAPXYC (MSXTDB)
SelectPixel = $0111

;; Gets the current pixel's address and mask.
;; Also: FETCHC (MSXTDB)
GetPixelPlace = $0114

;; Sets the current pixel's address and mask.
;; Also: STOREC (MSXTDB)
SetPixelPlace = $0117

;; Sets the color to draw in.
;; Also: SETATR (MSXTDB)
SetDrawColor = $011A

;; Gets the current pixel's color.
;; Also: READC (MSXTDB)
ReadPixel = $011D

;; Draws the current pixel.
;; Also: SETC (MSXTDB)
SetPixel = $0120

;; Draws a row of pixels.
;; Also: NSETCX (MSXTDB)
SetPixels = $0123

;; Gets the screen's aspect ratio.
;; Also: GTASPC (MSXTDB)
GetAspect = $0126

;; Sets the border's color for `PAINT`.
;; Also: PNTINI (MSXTDB)
StartPaint = $0129

;; Paints to the right up to the border.
;; Also: SCANR (MSXTDB)
PaintRight = $012C

;; Paints to the left up to the border.
;; Also: SCANL (MSXTDB)
PaintLeft = $012F

;; Turns the CAPS LOCK light on or off.
;; Also: CHGCAP (MSX2TH)
SetCapsLight = $0132

;; Turns the one-bit sound output on or off.
;; Also: CHGSND (MSX2TH)
SetSoundBit = $0135

;; Reads the primary slots' register.
;; Also: RSLREG (MSX2TH)
ReadPrimarySlots = $0138

;; Writes the primary slots' register.
;; Also: WSLREG (MSX2TH)
WritePrimarySlots = $013B

;; Reads the video chip's status.
;; Also: RDVDP (MSX2TH)
ReadVdpStatus = $013E

;; Reads a row of the keyboard.
;; Also: SNSMAT (MSX2TH)
ReadKeyRow = $0141

;; Reads or writes disk sectors, with a disk interface.
;; Also: PHYDIO (MSX2TH)
DiskSectors = $0144

;; Formats a disk, with a disk interface.
;; Also: FORMAT (MSXTDB)
FormatDisk = $0147

;; Asks whether output goes to a file.
;; Also: ISFLIO (MSX2TH)
IsFileOutput = $014A

;; Prints a character, with tabs as spaces.
;; Also: OUTDLP (MSX2TH)
PrintFormatted = $014D

;; Finds a voice's control block, past its counter.
;; Also: GETVCP (MSXTDB)
VoiceBuffer = $0150

;; Finds a place in the control block of the voice `PLAY` works on.
;; Also: GETVC2 (MSXTDB)
VoiceField = $0153

;; Forgets the keys typed.
;; Also: KILBUF (MSX2TH)
ClearKeyBuffer = $0156

;; Calls a routine of BASIC from another slot.
;; Also: CALBAS (MSX2TH)
CallBasic = $0159

;; Erases from the cursor to its line's end: EOL in MSX2TH. Only an MSX2 and later has this and what follows.
EraseToLineEnd = $0168

;; Reads whether the computer had started before this reset, in an MSX2+ and after.
;; Also: RDRES (MSXDP)
ReadResetStatus = $017A

;; Notes that the computer has started, in an MSX2+ and after.
;; Also: WRRES (MSXDP)
WriteResetStatus = $017D

;; Turns the Z80 or the R800 on.
;; In:    A = 0 for the Z80, 1 for the R800 with the ROMs, or 2 for the R800 with their copies in RAM, plus bit 7 to
;;   show it on the light
;; Also: CHGCPU (MSXDP, MSXTRH)
ChangeProcessor = $0180

;; Plays samples from memory.
;; Also: PCMPLY (MSXDP, MSXTRH)
PlayPcm = $0186

;; Records samples to memory.
;; Also: PCMREC (MSXDP, MSXTRH)
RecordPcm = $0189

.endscope

.scope Basic

;; Subtracts the double-precision <Argument> from the <Accumulator>.
SubtractDouble = $268C

;; Divides the double-precision <Accumulator> by the <Argument>.
DivideDouble = $289F

;; Converts the <Accumulator> to an integer.
CintFunction = $2F8A

;; Converts the single-precision <Accumulator> to double precision.
SingleToDouble = $3042

;; Rounds the double-precision <Accumulator> down to a whole number, with carry clear: INT past its check of the type.
RoundDown = $30D1

;; Multiplies the single-precision <Accumulator> by the one in C, B, E and D. The product has double precision.
MultiplySingle = $325C

.endscope


;; The header that the BIOS looks for in every slot. It has only a routine for `CALL` statements.
MusicHeader = $4000

;; The mark of a built-in FM chip. A cartridge has other characters in the first four bytes, and `OPLL` after them.
FmMark = $4018

.scope Basic continued

;; Reports the error whose number is in E.
ReportError = $406F

;; Starts BASIC again, with `Ok`.
WarmStart = $409B

.endscope


;; The version of this ROM, and its date.
MusicVersion = $4100

;; The FM BIOS's entries, which programs call through <Bios::CallSlot> or with the ROM in place at $4000.
;;
;; - $4110, WRTOPL (MSXDP): <WriteFm>.
;; - $4113, INIOPL (MSXDP): <InitializeFmBios>.
;; - $4116, MSTART (MSXDP): <StartSong>.
;; - $4119, MSTOP (MSXDP): <StopSong>.
;; - $411C, RDDATA (MSXDP): <CopyRomVoice>.
;; - $411F, OPLDRV (MSXDP): <PlaySongTick>.
;; - $4122, TSTBGM (MSXDP): <TestSong>.
FmBios = $4110

;; Nothing refers to this.
UnusedEntry = $4125

;; The frequency of each note from C, 9 bits, for the chip's registers $10 to $28.
SongNotes = $4128

;; Writes to a register of the FM chip, and waits as long as the chip needs: the FS-A1ST by its timer, as the R800 is
;; faster. The caller has to keep interrupts out.
;; In:    A = the register, E = the value
;; Keeps: AF, BC, DE, HL
;; Also: WRTOPL (MSXDP)
WriteFm = $4140

;; Waits a time that is the same for both CPUs.
;; In:    B = the time in ticks of 3.911 us; up to one less is waited
;; Keeps: B, DE, HL
WaitForTimer = $4154

;; Writes to a register of the FM chip, and to its copy.
;; In:    A = the register, E = the value, IY = the work area
;; Keeps: A, BC, DE, HL, IY
WriteSongFm = $415F

;; Reads the copy of a register of the FM chip.
;; In:    A = the register, IY = the work area
;; Out:   A = its value
;; Keeps: BC, DE, HL, IY
ReadSongFm = $4183

;; Prepares the FM BIOS and the chip. This has to be called before the other entries. It lets interrupts come.
;; In:    HL = the work area, 160 bytes at an even address
;; Also: INIOPL (MSXDP)
InitializeFmBios = $4192

;; Finds the word in <SlotWork> for this ROM's slot.
;; In:    B = the high byte of an address in the page this ROM is in
;; Out:   HL = the word's address
;; Keeps: BC
FindSlotWork = $41F3

;; Finds the slot that is in a page now.
;; In:    B = the high byte of an address in the page
;; Out:   A = the slot, as <Bios::SelectSlot> takes it
;; Keeps: BC, DE, HL
FindSlot = $420D

;; Shifts a slot register right until a page's two bits are in place.
;; In:    A = the register, B = the page
;; Out:   A = the register shifted by twice the page
;; Keeps: BC, DE, HL
ShiftPageDown = $423D

;; Turns on the FM chip of an FM-PAC cartridge if no slot has a built-in one.
;; Built-in ones always answer; a cartridge's answers only after bit 0 of its <FmPacControl> is set, so that two don't
;; play at once.
;;
;; The search changes the slot at $4000, where this ROM is, so <EnableFmCode> is copied to the work area and runs there.
;; In:    IY = the work area
EnableFmChip = $4247

;; Looks for a built-in FM chip, and turns on a cartridge's if there is none. This runs in the work area at IY, so its
;; calls are made by adding to that address.
;; In:    A = this ROM's slot, IY = where this is
EnableFmCode = $425A

;; Looks in all slots for 8 characters at <FmMark>. This runs in the work area, too.
;; In:    HL = the characters
;; Out:   A = the slot, which is left at $4000, or $FF if there is none
FindMark = $4291

;; The marks of a built-in FM chip and of Panasonic's cartridge, the FM-PAC, which <FindMark> looks for.
FmMarks = $42D5

;; Starts a song. It lets interrupts come.
;; In:    HL = the song, A = how many times to play it, 1 to 254, or 0 for without end
;; Also: MSTART (MSXDP)
StartSong = $42E5

;; Puts all parts of the song at their start.
;; In:    IY = the work area
RewindSong = $435B

;; Sets the chip's registers for the rhythm.
;; In:    IY = the work area
SetSongRhythm = $43CC

;; Pairs of a register and its value for the rhythm, until $FF.
SongRhythmRegisters = $43DC

;; Stops the song. It lets interrupts come. <TestSong> goes on saying that it plays, since what is left of the repeats
;; stays.
;; Also: MSTOP (MSXDP)
StopSong = $43F1

;; Copies a voice of <RomVoices> to memory.
;; In:    A = the voice, 0 to 63, HL = where to put its 8 bytes
;; Keeps: BC, DE, HL
;; Also: RDDATA (MSXDP)
CopyRomVoice = $4447

;; Plays one tick of the song. A program calls this from its timer hook.
;; Keeps: AF, BC, DE, HL, IX, IY
;; Also: OPLDRV (MSXDP)
PlaySongTick = $445E

;; Turns the key of a part's channel off, unless legato is on.
;; In:    B = the channel, 1 to 9, IX = the part, IY = the work area
;; Keeps: BC, D, HL
EndSongNote = $44ED

;; Goes on with a voice part's data, up to the next note.
;;
;; A byte below $60 is a note and its length follows, $60 to $6F is a volume and $70 to $7F an instrument. $80 to $86
;; are commands, and $FF is the end.
;; In:    B = the channel, 1 to 9, HL = the data, IX = the part, IY = the work area
;; Out:   DE = the ticks to the next note, or nothing of use when the part has ended
;; Keeps: B
PlaySongData = $4501

;; Ends a part. When the last one ends, the song starts again if it is to be repeated.
;; In:    IX = the part, IY = the work area, and the stack as <PlaySongTick> has it
EndSongPart = $453B

;; Plays a note of a song.
;; In:    A = the note, 1 to 95 from the lowest C, or 0 for a rest; and as for <PlaySongData>
;; Out:   DE = its ticks
;; Keeps: B
PlaySongNote = $456B

;; Divides.
;; In:    HL = the number, A = what to divide it by
;; Out:   L = the quotient, H = the remainder
;; Keeps: BC, DE
DivideWord = $45DB

;; A song's data from $60 on: sets the volume, 0 the loudest.
;; In:    A = the byte; and as for <PlaySongData>
SetSongVolume = $45F4

.scope Basic continued

;; Goes on with the next statement of the program.
NextStatement = $4601

.endscope


;; A song's data from $70 on: sets the instrument, one of the chip's 15, or 0 for the voice last loaded.
;; In:    A = the byte; and as for <PlaySongData>
SetSongInstrument = $460A

;; A song's data $80: lets notes fade slowly. It takes what <PlaySongData> does.
SongSustainOn = $4624

;; A song's data $81: lets notes end at their voice's own rate. It takes what <PlaySongData> does.
SongSustainOff = $4636

;; A song's data $82: makes one of <RomVoices> the user's voice, instrument 0. Its number follows. It takes what
;; <PlaySongData> does.
SetSongRomVoice = $4648

;; Loads one of <RomVoices> into the chip's registers 0 to 7, which define instrument 0.
;; In:    A = the voice, 0 to 63, IY = the work area
;; Keeps: BC, HL
LoadRomVoice = $4652

.scope Basic continued

;; Reads the next character of a statement, without spaces.
GetNextCharacter = $4666

.endscope


;; A song's data $83: loads the user's voice from 8 bytes. Their address follows. It takes what <PlaySongData> does.
SetSongUserVoice = $466B

;; A song's data $86: sets how much of a note's ticks its key stays on, in eighths. The number follows. It takes what
;; <PlaySongData> does.
SetSongGate = $4682

;; A song's data $85: leaves the key on between notes. It takes what <PlaySongData> does.
SongLegatoOn = $468A

;; A song's data $84: turns the key off after each note. It takes what <PlaySongData> does.
SongLegatoOff = $4691

;; Goes on with the rhythm part's data, up to the next beat.
;;
;; A byte with bit 7 is a volume, which follows, for the drums of its bits 0 to 4: the hi-hat, the cymbal, the tom-tom,
;; the snare drum and the bass drum. Other bytes have the drums of a beat in the same bits, with bit 5 set, and the
;; length follows.
;; In:    HL = the data, IX = the part, IY = the work area
;; Out:   DE = the ticks to the next beat, or nothing of use when the part has ended
PlaySongRhythm = $4698

.scope Basic continued

;; Puts the number from 0 to 65535 in HL in the <Accumulator>, in single precision.
FloatUnsigned = $46FF

.endscope


;; Reads a length: bytes of $FF and one other, which are all added up.
;; In:    HL = the data
;; Out:   DE = the length, HL = the data after it
;; Keeps: BC
ReadSongLength = $4729

;; Starts a song from a table of addresses at $8010, as a cartridge would have it there. Nothing refers to this.
;; In:    A = the song from 1 on, or 0 to stop, B = how many times to play it
StartSongByNumber = $473D

;; Tells whether a song plays.
;; Out:   A = how many times it still has to play, $FF for without end, or 0 when it is over
;; Keeps: BC, HL
;; Also: TSTBGM (MSXDP)
TestSong = $4752

;; Each voice's 8 bytes: for the first and the second operator, the tremolo, vibrato, envelope and multiple of the
;; frequency; the level of the first operator; the feedback and wave shapes; and the attack and decay, and the sustain
;; level and release rate, for the two operators again.
RomVoices = $4C00

.scope Basic continued

;; Works out an expression.
EvaluateExpression = $4C64

;; Gets the value of the variable whose name is at HL into the <Accumulator>.
LoadVariable = $4E9B

.endscope


;; Where BASIC goes for a `CALL` statement that it doesn't know: <DoStatement>.
StatementEntry = $5000

;; Where the timer hook comes in: <MusicTick>.
TimerEntry = $5003

;; <ResetIfMusicOn>. Nothing refers to this.
ResetEntry = $5006

;; Clears the player's variables, turns the FM chip on if it is on a cartridge and no slot has a built-in one, and sets
;; it to silence.
PrepareMusic = $5009

;; What a slot with a built-in FM chip has at <FmMark>.
BuiltInMark = $504C

;; Asks whether a slot has a built-in FM chip.
;; In:    A = the slot
;; Out:   zero = set if it has
;; Keeps: BC
HasBuiltInFm = $5054

;; Stops the music if `CALL MUSIC` was given.
ResetIfMusicOn = $5078

;; Has the timer interrupt and `PLAY` come to this ROM, if they don't yet.
InstallHooks = $507F

;; Copies the 5 bytes of a hook.
;; In:    HL = from where, DE = where to
CopyHook = $50AE

;; What goes into <HookPlayStatement>. <InstallHooks> puts the slot after the `RST`.
PlayHookCode = $50B4

;; What goes into <HookTimer>. <InstallHooks> puts the slot after the `RST`.
TimerHookCode = $50B9

;; Notes that `CALL MUSIC` was given.
;; Keeps: AF, BC, DE, HL
SetMusicOn = $50BE

;; Asks whether `CALL MUSIC` was given.
;; Out:   zero = set if not
;; Keeps: A, BC, DE, HL
IsMusicOn = $50C6

;; Finds the byte of <SlotWork> for page 1 of this ROM's slot. Its bit 0 is set once `CALL MUSIC` was given. The other
;; bits belong to the FM BIOS (<FindSlotWork>).
;; Out:   HL = its address
;; Keeps: AF, BC, DE
FindMusicFlag = $50CE

;; Does a `CALL` statement of this ROM.
;;
;; All but `CALL MUSIC`, and on the FS-A1ST `CALL PCMPLAY`, `CALL PCMREC` and `CALL PAUSE`, need that to have been
;; given.
;; In:    HL = the text after the statement's name
;; Out:   HL = the text after the statement, carry = set if this ROM doesn't have it or it needs `CALL MUSIC`
;; Errors: Syntax error, Illegal function call, Type mismatch, Overflow, Out of memory
DoStatement = $50EB

;; Goes to a routine.
;; In:    DE = the routine
JumpToDe = $512B

;; Checks that there are 768 bytes between the variables and the stack.
;; Keeps: A, BC, DE, HL
;; Errors: Out of memory
CheckStack = $512D

;; Where the statements of each letter from A to V start, from <StatementNames> on.
StatementLetters = $5143

;; The names of the statements, by their first letters, without it. The last character has bit 7 set, and the address of
;; the statement follows. <STATEMENT_SPACES> stands for any number of spaces. The same byte is the end of a letter's
;; statements.
;;
;; First those with A.
StatementNames = $5159

;; The end of the statements with A, and all for the letters that have none.
NoStatements = $5176

;; The statements with B.
StatementsB = $5177

.scope Basic continued

;; Converts the <Accumulator> to a type.
ConvertToType = $517A

.endscope


;; The statements with C.
StatementsC = $517C

;; The statements with I.
StatementsI = $519A

;; The statements with K.
StatementsK = $51A0

;; The statements with L.
StatementsL = $51B0

;; The statements with M.
StatementsM = $51BA

;; The statements with R.
StatementsR = $51F0

;; The statements with S.
StatementsS = $5207

.scope Basic continued

;; Works out an expression from 0 to 255.
EvaluateByte = $521C

.endscope


;; The statements with T.
StatementsT = $5226

;; The statements with V.
StatementsV = $5238

;; The statements with P.
StatementsP = $524A

.scope Basic continued

;; Makes a program line into text in <LineBuffer>.
ExpandLine = $5284

.endscope


;; Looks for the statement whose name is in <StatementName>.
;; In:    HL = the name
;; Out:   DE = the statement's address, carry = set if it isn't there
FindStatement = $528F

;; Compares the rest of a name with an entry of <StatementNames>.
;; In:    DE = the entry, HL = the name
;; Out:   zero = set if they are the same, DE = the entry's address of its statement if so, or else the next entry
CompareName = $52BB

;; The statements of the MSX-AUDIO that this ROM refuses.
;; Errors: Illegal function call
NoSuchFeature = $52E6

;; Reads a parenthesis and a number after it.
;; In:    HL = the text
;; Out:   E = the number, HL = the text after it
;; Errors: Syntax error, Illegal function call
ReadFirstByte = $52E9

;; Checks that a statement ends. Nothing refers to this.
;; In:    HL = the text
;; Errors: Syntax error
ExpectEnd = $52EF

;; Reads a number in parentheses.
;; In:    HL = the text
;; Out:   A = the number, HL = the text after it
;; Keeps: BC
;; Errors: Syntax error, Illegal function call
ReadByteArgument = $52F6

;; Reads an address in parentheses. Nothing refers to this.
;; In:    HL = the text
;; Out:   DE = the address, A = its low byte, HL = the text after it
;; Keeps: BC
;; Errors: Syntax error, Overflow
ReadAddressArgument = $52FC

;; Reads two addresses in parentheses. Nothing calls this, but <ReadByteArgument> and <ReadAddressArgument> go on in it.
;; In:    HL = the text
;; Out:   BC = the first, DE = the second, A = its low byte, HL = the text after it. For those two BC is what
;;   they put on the stack
;; Errors: Syntax error, Overflow
ReadTwoAddresses = $5302

;; What `CALL MUSIC` without parameters stands for, in the form of <MusicStatement>: `CALL MUSIC(1,0,1,1,1)`.
DefaultMusic = $5315

;; `CALL MUSIC`, with the mode, a 0 and the channels of each string: takes memory for the player and starts it. All
;; variables are cleared, as by `CLEAR`.
;;
;; The mode is 1 for the rhythm and 0 for none. Each of up to 9 strings of `PLAY` can have several channels, 9 in all,
;; or 6 with the rhythm.
;;
;; The parameters go to <LineBuffer>: the number of strings, the mode, the 0, and the channels.
;; In:    HL = the text after `MUSIC`
;; Errors: Syntax error, Illegal function call
MusicStatement = $5321

;; A line of BASIC, in its codes, that goes into <Multiples>: `:MAXFILES=n:POKE &HF6C0,n:POKE &HF6C1,n:CONT`.
ResumeProgram = $5421

.scope Basic continued

;; Works out an expression for an address, -32768 to 65535.
EvaluateAddress = $542F

;; Converts the <Accumulator> to an address in DE, -32768 to 65535.
AccumulatorToAddress = $5432

.endscope


;; Sets the player and the chip up for the parameters of `CALL MUSIC`. Interrupts are off afterwards.
;; In:    LineBuffer = the parameters, as <MusicStatement> leaves them
SetUpMusic = $543C

;; `CALL BGM`: says whether `PLAY` returns at once and the music goes on by itself, 1, or not, 0.
;; In:    HL = the text after `BGM`
;; Errors: Syntax error, Illegal function call
BgmStatement = $548D

;; Reads one number or two in parentheses.
;; In:    HL = the text
;; Out:   BC = the first, DE = the second, or the first if there is only one, A = the low byte of DE, HL = the text
;;   after it
;; Errors: Syntax error, Overflow
ReadTwoArguments = $549A

;; Checks the number of a voice. Nothing refers to this.
;; In:    DE = the number
;; Out:   carry = set if it is over 63
CheckVoiceNumber = $54B2

;; Adds.
;; In:    A/HL = what to add
;; Out:   HL = the sum
;; Keeps: BC, DE
AddAToHl = $54BB

;; `CALL STOPM`: stops the music.
;; In:    HL = the text after `STOPM`
;; Errors: Syntax error
StopmStatement = $54C0

;; `CALL AUDREG`: writes to a register of the FM chip. A third parameter, the MSX-AUDIO's channel, may only be 0.
;; In:    HL = the text after `AUDREG`
;; Errors: Syntax error, Illegal function call
AudregStatement = $54CD

;; Finds an array.
;; In:    HL = the text, with the array's name
;; Out:   BC = the first byte of its values, DE = the last, HL = the text after the name
;; Errors: Syntax error, Illegal function call for a string or when there is no such array
FindArray = $54FA

;; Asks whether a statement ends here.
;; In:    HL = the text
;; Out:   zero = set if so
;; Keeps: BC, DE
IsStatementEnd = $551C

;; Ends `CALL PLAY`: puts the answer in its variable.
;; In:    HL = the answer, DE = the variable's address; the stack has the text pointer
;; Out:   HL = the text after the parenthesis
;; Errors: Syntax error, Type mismatch
StoreAnswer = $5520

;; Puts an integer in a numeric variable of any type.
;; In:    HL = the integer, DE = the variable's address, ValueType = its type
;; Errors: Type mismatch
StoreInteger = $5528

;; `CALL PITCH`: tunes the FM voices, by the frequency of A in Hz. A second number is read, but does nothing.
;; In:    HL = the text after `PITCH`
;; Errors: Syntax error, Overflow, Illegal function call unless it is 410 to 459
PitchStatement = $555E

;; `CALL TRANSPOSE`: moves the FM voices up or down by hundredths of a semitone. A second number is read, but does
;; nothing.
;; In:    HL = the text after `TRANSPOSE`
;; Errors: Syntax error, Overflow, Illegal function call for 12800 or more either way, but not for -32768,
;;   which counts as 0
TransposeStatement = $556A

;; `CALL PCMPLAY`: plays samples from an array, from memory or from video RAM.
;;
;; The forms are `(array,length,rate)`, where the length may be left out, and `(@start,end,rate)`, with `,S` after the
;; rate for video RAM. The rate is 0 for 15.75 kHz to 3 for 3.9375 kHz.
;; In:    HL = the text after `PCMPLAY`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow, Type mismatch, Illegal function call
PcmplayStatement = $5576

;; `CALL PCMREC`: records samples to an array, to memory or to video RAM.
;;
;; The forms are those of <PcmplayStatement>, with two more numbers that may follow the rate: the level that starts the
;; recording, 0 to 127, and 1 to make silence shorter. The `S` for video RAM comes after them. Without them it needs
;; their commas, `(@start,end,rate,,,S)`, as <ReadRecordOptions> would take it for a variable with the level.
;; In:    HL = the text after `PCMREC`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow, Type mismatch, Illegal function call
PcmrecStatement = $557B

;; Checks the high part of an address for the samples.
;; In:    HL = the high 16 bits of the address
;; Errors: Illegal function call unless it is 0 or 1
CheckHigh = $5672

;; Splits the value of an expression into the halves of an address.
;; In:    Accumulator = the value
;; Out:   HL = the high 16 bits, BC = the low ones
;; Errors: Type mismatch for a string, Overflow
SplitAddress = $5679

;; 65536 as a double-precision number of BASIC.
SizeOf64K = $56D6

;; Reads the options of `CALL PCMREC` after the rate, if there are any: the level and the compression.
;; In:    HL = the text after the rate, the word at <LineBuffer> = the routine of the BIOS
;; Out:   the bits of the options for the BIOS at <LineBuffer> + 4 and + 5, HL = the text after them; for another
;;   statement than `CALL PCMREC` nothing changes
;; Errors: Syntax error, Overflow, Illegal function call
ReadRecordOptions = $56DE

;; `CALL PAUSE`: waits some milliseconds, 0 to 65535. CTRL+STOP ends it.
;; In:    HL = the text after `PAUSE`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow
PauseStatement = $571E

;; Waits by the turbo R's timer, or until CTRL+STOP is pressed.
;; In:    DE = the milliseconds
WaitMilliseconds = $572E

;; `CALL TEMPER`: chooses the temperament of the FM voices, 0 to 21.
;; In:    HL = the text after `TEMPER`
;; Errors: Syntax error, Illegal function call
TemperStatement = $574B

;; Finds the slot that is at $4000: this ROM's.
;; Out:   A = the slot, as <Bios::SelectSlot> takes it
;; Keeps: BC, DE, HL
FindOwnSlot = $5756

;; Finds the slot that is in a page now.
;; In:    B = the page, 0 to 3
;; Out:   A = the slot
FindSlotOfPage = $5762

;; Shifts a slot register right until a page's two bits are in place.
;; In:    A = the register, B = the page
;; Out:   A = the register shifted by twice the page
;; Keeps: BC, DE, HL
ShiftToPage = $5784

;; Silences the chip and sets its channels up: voice 0, no transposition, and equal temperament.
SetUpChannels = $578E

;; Checks for a comma.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
ExpectComma = $57E9

;; Checks for an opening parenthesis.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
ExpectOpen = $57EE

;; Checks for a closing parenthesis.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
ExpectClose = $57F3

;; `CALL VOICE`: sets the voices of the FM channels. Each is `@` and a number, or an array with a voice as <Voices> has
;; them. Those left out stay.
;;
;; They go to <LineBuffer>: for each channel its number, then 0 and the voice's number, or $FF and the array's address.
;; $FF is the end.
;; In:    HL = the text after `VOICE`
;; Errors: Syntax error, Illegal function call
VoiceStatement = $57F8

;; Sets the voices that <VoiceStatement> has read.
;; In:    LineBuffer = the voices
;; Out:   carry = clear; for a voice over 63 it doesn't return, see below
;; Keeps: HL
SetVoices = $583C

;; Goes to the next channel's block. <SetVoices> does this for nothing, as it finds each block by its number.
;; In:    IX = a channel's block
;; Out:   IX = the next one
;; Keeps: A, BC, DE, HL
NextChannelBlock = $586F

;; Finds a channel's block.
;; In:    A = the channel, from 0 on
;; Out:   IX = its block
;; Keeps: BC, DE, HL
FindChannelBlock = $5877

;; `CALL VOICE COPY`: copies a voice, of 32 bytes, from <Voices>, <UserVoice> or an array to <UserVoice>, which is voice
;; 63, or an array.
;;
;; The parameters go to <LineBuffer>, 5 bytes each: $FF for an array and 0 for a voice, its address or number, and an
;; array's length.
;; In:    HL = the text after `VOICE COPY`
;; Errors: Syntax error, Illegal function call
VoiceCopyStatement = $5888

;; Reads `@` and the number of a voice, or the name of an array.
;;
;; A `*` gives 255, which no statement takes.
;; In:    HL = the text, A = its first character
;; Out:   carry = set for a number: DE = the number; or carry = not set for an array: DE = its first byte, BC = its
;;   length, HL = the text after it
;; Errors: Syntax error, Illegal function call for a voice over 63 or an array of less than 32 bytes
ReadVoice = $58CF

;; Finds an array and its length.
;; In:    HL = the text, with the array's name
;; Out:   BC = the first byte of its values, DE = their length, HL = the text after the name
;; Errors: as <FindArray>
FindArrayLength = $58F9

;; Copies a voice.
;; In:    LineBuffer = from where and where to, as <VoiceCopyStatement> has them
;; Out:   carry = set if it can't be
CopyVoice = $5903

;; Finds a voice.
;; In:    L = its number
;; Out:   HL = its 32 bytes, in <Voices> or, for 63, <UserVoice>
FindVoice = $593C

;; `CALL PLAY`: puts -1 in a variable if a string plays, or if any does for the string 0. Otherwise it puts 0 there.
;; In:    HL = the text after `PLAY`
;; Errors: Syntax error, Type mismatch, Illegal function call
PlayingStatement = $5950

;; Asks whether a string plays.
;; In:    A = the string from 1 on, or 0 for any
;; Out:   HL = $FFFF if so, or else 0
IsPlaying = $596A

;; Works out <Basic::CintFunction> with BASIC's ROM at $4000. The number may need the part of BASIC that is there, where
;; this ROM is now, so <PlayFmStatement> copies this to RAM at <CALL_CINT_PLACE>.
;; In:    Accumulator/ValueType = the number
;; Out:   HL = the integer
;; Errors: Type mismatch, Overflow
CallCintCode = $5985

;; The string that takes the place of an empty one, which would be skipped without being counted as ended, so that
;; `PLAY` would never end.
BlankMusic = $59AA

;; Does `PLAY` in BASIC's place: <HookPlayStatement> goes here.
;; In:    HL = the text after `PLAY`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call, Out of memory, Internal error
PlayHook = $59AB

;; `PLAY`: turns strings of commands into notes.
;;
;; `#2,` or `#3,` in front means that the first strings are for the FM channels and the rhythm. Without it, or with
;; `#0,`, there are only the PSG's three, and each of the others gets <BlankMusic>.
;; In:    HL = the text after `PLAY`, A = its first character
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call, Out of memory
PlayFmStatement = $59E3

;; Ends the music of the string in <PlayVoice>, and counts it in <PlayStringCount>.
;; Keeps: BC, HL
EndVoice = $5B9F

;; Puts a byte in the queue of the string in <PlayVoice>, waiting for room.
;; In:    E = the byte
;; Keeps: BC, DE, HL
PutInVoiceQueue = $5BA8

;; Puts <PlayMode> in the queue of the last FM string if it isn't the one that was last put there.
PutMode = $5BB9

;; Puts a byte in the queue as <PutInVoiceQueue> does, but interrupts are off afterwards.
;; In:    E = the byte
;; Keeps: BC, DE, HL
PutInFmQueue = $5BCF

;; Tells whether the queue of the string in <PlayVoice> has room for a packet.
;; Out:   carry = set if not
;; Keeps: BC
HasVoiceRoom = $5BDF

;; The commands of the PSG's strings, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its
;; routine.
PsgCommands = $5BEC

;; Where each note is in <NotePeriods>, from A flat. The index is twice the letter's number for a sharp, one less for
;; the note itself, and two less for a flat, or three for C flat and F flat.
NoteOffsets = $5C20

;; The periods of the tones of octave 1, from C.
NotePeriods = $5C2F

;; The command V: sets the volume, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
PlayVolume = $5C47

;; The command M: sets the envelope's period, 255 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0
PlayEnvelopePeriod = $5C5E

;; The command S: has the volume follow an envelope.
;; In:    DE = its shape, 1 if none is given
;; Errors: Illegal function call for more than 15
PlayEnvelopeShape = $5C80

;; The command L: sets the length of the notes, 4 (a quarter) if none is given.
;; In:    DE = the number, carry = set if one is given
;; Entry: SetByte = sets the string's byte at L to DE
;; Errors: Illegal function call for 0 or more than 64
PlayLength = $5C8A

.scope PlayLength

SetByte = $5C95

.endscope


;; Reports Illegal function call for a command.
FailCommand = $5CA0

;; The command T: sets the tempo, in quarters a minute, 120 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for less than 32 or more than 255
PlayTempo = $5CA3

;; The command O: sets the octave, 4 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 8
PlayOctave = $5CB0

;; Waits for a quarter: <PlayRest> with the length that it takes if none is given.
PlayQuarterRest = $5CBD

;; The command R: a rest, a quarter if no length is given.
;; In:    DE = the length, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 64
PlayRest = $5CBF

;; The command N: plays a note by its number, 1 to 96 from the lowest C sharp, or rests for 0.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
PlayNumberedNote = $5CE4

;; Reads the sharp or flat after a note's letter.
;; In:    C = the letter
;; Out:   C = the note's place in <NoteOffsets>
;; Keeps: DE, HL
ReadNoteName = $5D00

;; The commands A to G: play a note, with an optional sharp or flat, length and dots.
;; In:    C = the letter
;; Entry: WithPitch = with the octave in E and BC = the place in <NotePeriods>; WithLength = for <PlayRest>, with the
;;   length in DE and the stack as here
;; Errors: Illegal function call for a length over 64
PlayNote = $5D27

.scope PlayNote

WithPitch = $5D37

WithLength = $5D62

.endscope


;; Divides.
;; In:    DE = the number, HL = what to divide it by
;; Out:   DE = the quotient, HL = the remainder
DivideTicks = $5DDF

;; Multiplies.
;; In:    A/BC = the numbers
;; Out:   HL = the product, A = what is above it
;; Keeps: BC, D
;; Entry: IgnoreTie = the PSG strings' command &, which does nothing
MultiplyByA = $5DFD

.scope MultiplyByA

IgnoreTie = $5E0D

.endscope


;; The command Y in a PSG string: checks its register and value, and does nothing.
;; In:    DE = the register, carry = set if one is given
;; Errors: Illegal function call
IgnoreRegister = $5E0E

;; The command Q in a PSG string: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 8
IgnoreGate = $5E24

;; The command Z in a PSG string, which is for the MSX-AUDIO: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
IgnoreMidiByte = $5E2F

;; The command @ in a PSG string: checks its number and does nothing, except that `@W` waits as R does.
;; Errors: Illegal function call
IgnoreVoice = $5E33

;; Checks that a number is not over 255.
;; In:    DE = the number
;; Out:   A = 0
;; Keeps: BC, DE, HL
;; Errors: Illegal function call
CheckByte = $5E4B

;; The command @V in a PSG string: checks its number and does nothing.
;; Errors: Illegal function call for more than 127
IgnoreFineVolume = $5E51

;; The command @W in a PSG string: a rest, a quarter if no length is given.
;;
;; Without a length it is always a quarter, while the FM strings' `@W` takes the length of L, or of the tuplet, at the
;; end of a string.
;; Errors: Illegal function call
PsgWait = $5E64

;; The commands of the FM strings, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its routine.
FmCommands = $5E7A

.scope Basic continued

;; Finds a variable, and makes it if it is new.
FindVariable = $5EA4

.endscope


;; The command @: sets the voice, 0 to 63. `@V` is <PlayFineVolume> and `@W` is <PlayWait>.
;; Errors: Illegal function call
PlayVoiceCommand = $5EB4

;; The commands @V of an FM string and of the rhythm: sets a volume from 0 to 127, of which each 16 are 3 dB. For the
;; rhythm it is added to the drums' volumes, see <TickFineVolume>.
;; Errors: Illegal function call
PlayFineVolume = $5EE7

;; The command @W: waits without a change, so that a note goes on.
;; Errors: Illegal function call
PlayWait = $5F07

;; Reads the length of `@W`, or takes that of a note if the string ends there. If anything but a length follows, it is
;; an error.
;; Out:   HL = its ticks
;; Errors: Illegal function call
ReadWait = $5F13

;; Tells whether a character can start a number.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
IsNumberStart = $5F31

;; The command Y: writes to a register of the FM chip, when the music gets there.
;; In:    DE = the register, carry = set if one is given
;; Entry: Fail = the command Z, which is for the MSX-AUDIO
;; Errors: Illegal function call
PlayRegister = $5F41

.scope PlayRegister

Fail = $5F6B

.endscope


;; The command V: sets the volume, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
PlayFmVolume = $5F6E

;; The command V in the rhythm's string: sets the volume of drums without an accent, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
PlayDrumVolume = $5F85

;; The command M in an FM string: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0
IgnoreEnvelopePeriod = $5F98

;; The command S in an FM string: checks its number and does nothing.
;; In:    DE = the number, 1 if none is given
;; Errors: Illegal function call for more than 15
IgnoreEnvelopeShape = $5F9F

;; The command Q: sets how much of a note is heard, in eighths, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 8
PlayGate = $5FA7

;; The command >: goes up an octave.
;; Errors: Illegal function call after the highest
PlayOctaveUp = $5FB5

;; The command <: goes down an octave.
;; Errors: Illegal function call after the lowest
PlayOctaveDown = $5FC2

;; The command R of the FM strings and the rhythm's: a rest, a quarter if no length is given.
;; In:    DE = the length, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 64
PlayFmRest = $5FCD

;; The command N: plays a note by its number, 1 to 96 from the lowest C sharp. 0 is one more note, below that.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
PlayFmNumberedNote = $5FEA

;; The commands A to G: play a note, with an optional sharp or flat, length and dots.
;;
;; The queue gets a pitch, a second byte with 256ths of a semitone if it is not 0, and the ticks. If <PlayGate> cuts the
;; note short a rest follows.
;; In:    C = the letter
;; Entry: HaveNumber = with the note's number in A; HaveTicks = with the ticks in HL and the pitch on the stack
;; Errors: Illegal function call
PlayFmNote = $5FF7

.scope PlayFmNote

HaveNumber = $6011

HaveTicks = $601B

.endscope


;; Puts a command and its ticks in the queue, and goes on with the string.
;; In:    E = the command, HL = the ticks
SendCommand = $6077

;; Puts the last byte of a packet in the queue, and goes on with the string if there is room for another packet, or else
;; with the next string.
;; In:    E = the byte
SendLastByte = $607F

;; Gets the length of a note without one: that of its tuplet, or else the string's.
;; Out:   C = the length, HL = the address of the string's <VOICE_LENGTH>
GetLength = $608C

;; Reads the length of a note and its dots.
;; Out:   HL = the ticks
;; Entry: CheckLength = for <PlayFmRest> and <PlayDrums>, with the length in DE and the address of <VOICE_LENGTH> on the
;;   stack; FromLength = with the length in C and HL = that address; FromTempo = with HL = the address of <VOICE_TEMPO>
;; Errors: Illegal function call
ReadTicks = $609E

.scope ReadTicks

CheckLength = $60AC

FromLength = $60B9

FromTempo = $60BA

.endscope


;; Finds a string's byte of <TickFractions>.
;; Out:   IX = the address of the one of the string in <PlayVoice>
;; Keeps: BC, DE, HL
FindTickFraction = $610C

;; The command &: joins the next note to the last.
PlayTie = $611B

;; The command {: gives the notes up to the } equal parts of one length, the string's or the number after the }.
;;
;; It counts them and works out one length for each, which has to be 64 or less.
;; Errors: Illegal function call
StartTuplet = $6124

;; The command }: ends a tuplet. The number after it was used by <StartTuplet>.
;; Errors: Illegal function call if there is none
EndTuplet = $61A0

;; The commands of the rhythm's string, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its
;; routine.
RhythmCommands = $61AC

;; The letters of the drums, and their bits.
DrumLetters = $61CE

;; Reports Illegal function call.
FailDrums = $61D8

;; The commands B, S, M, C and H: play the bass drum, the snare drum, the tom-tom, the cymbal and the hi-hat together,
;; as far as they follow each other. A ! after one gives it an accent. A length has to follow.
;; Errors: Illegal function call
PlayDrums = $61DB

;; The command @ in the rhythm's string: `@A` sets the volume of drums with an accent, 0 to 15, and `@V` is
;; <PlayFineVolume>.
;; Errors: Illegal function call
PlayAccentVolume = $6234

;; Plays a tick of the music, and goes on with what the timer hook had before. <HookTimer> goes here.
;;
;; When an interrupt comes while this still works on the last one, it is only counted, and its tick is played after.
MusicTick = $6265

;; Plays a tick of all strings. Stops the music for CTRL+STOP, or if something else has stopped BASIC's.
PlayStrings = $6291

;; Plays a tick of a string.
;; In:    A = the string, from 0 on
PlayStringTick = $62D5

;; Does the next command in the queue of an FM string.
;; In:    HL = the address of the high byte of the ticks to wait, in the string's block
;; Entry: Decode = with the first byte in A
NextCommand = $62F8

.scope NextCommand

Decode = $62FC

.endscope


;; Asks whether the music goes to <MusicDriver>.
;; Out:   zero = set if not
;; Keeps: A, BC, DE, HL
IsMidiMode = $6349

;; <QUEUE_TIE>: goes on with the last note for as long as the next, if it has the same pitch. If it hasn't, this is an
;; ordinary note.
;;
;; What follows can be a note, or another command or a rest, before which this does nothing.
;; In:    HL = the address of the high byte of the ticks to wait
TickTie = $6351

;; Does nothing for a note in the rhythm's string, which has only drums.
IgnoreRhythmNote = $637C

;; Turns off the keys of the channels of the string in <TickString>.
ReleaseString = $6381

;; Asks whether the string in <TickString> is an FM string for notes.
;; Out:   A = the string, carry = not set if so; if carry = set, zero = not set for the rhythm. It would be set for a
;;   string that the mode 2 adds, but <MusicStatement> doesn't allow that
;; Keeps: BC, DE
IsRhythmString = $63A6

;; <IsRhythmString>, for any string. It gives what <IsRhythmString> does.
;; In:    A = the string
;; Keeps: BC, DE
IsRhythm = $63A9

;; Sets the voice of the channels of the string in <TickString>.
;; In:    C = the voice
SetStringVoice = $63BC

;; Finds the channels of the string in <TickString>.
;; Out:   IX = the first one's block, B = how many it has
FindChannels = $63E4

;; <QUEUE_END>: ends the string.
;; In:    HL = the address of the high byte of the ticks to wait
TickEnd = $6412

;; Notes that the string in <TickString> doesn't play any more, and starts the next `PLAY` when it was the last.
EndString = $641F

;; Does a command of a queue with bit 7 set.
;; In:    A = the command, HL = the address of the high byte of the ticks to wait
TickCommand = $643F

;; The routines of the commands $80 to $8A.
TickCommands = $6458

;; <QUEUE_MODE>: chooses the FM chip.
;; Entry: Midi = for <QUEUE_MODE> + 1, which chooses <MusicDriver>
TickSetMode = $646E

.scope TickSetMode

Midi = $6470

.endscope


;; The command $80: turns the keys off. `PLAY` doesn't use it.
TickRelease = $6478

;; <QUEUE_VOLUME>: sets the volume. The next byte is that for notes, or the one for drums without an accent.
;; In:    HL = the address of the high byte of the ticks to wait
;; Entry: Done = goes on with the next command, with HL on the stack
TickVolume = $647B

.scope TickVolume

Done = $6491

.endscope


;; <QUEUE_REGISTER>: writes to a register of the chip. Its number and the value follow.
;; In:    HL = the address of the high byte of the ticks to wait
TickRegister = $64A8

;; <QUEUE_WAIT>: waits. The ticks follow.
;; In:    HL = the address of the high byte of the ticks to wait
TickWait = $64B6

;; <QUEUE_VOICE>: sets the voice. Its number follows.
;; In:    HL = the address of the high byte of the ticks to wait
TickVoice = $64C1

;; <QUEUE_FINE_VOLUME>: sets the volume that is added to those of the notes or drums. It follows, from 0, the loudest,
;; to 63.
;; In:    HL = the address of the high byte of the ticks to wait
TickFineVolume = $64CB

;; Puts a byte in BC and DE, for the MSX-AUDIO.
;; In:    A = the byte
;; Out:   BC/DE = the same
AsWords = $6503

;; <QUEUE_VOLUME> in the rhythm's string.
;; In:    HL = the address of the high byte of the ticks to wait
TickDrumVolume = $650A

;; <QUEUE_ACCENT_VOLUME>: sets the volume of the drums with an accent. It follows.
;; In:    HL = the address of the high byte of the ticks to wait
TickAccentVolume = $6522

;; Sets the volume of drums.
;; In:    A = the drums, in the low 5 bits, E = the volume, 0 to 30, 0 the loudest
;; Keeps: BC, DE, HL
SetDrumVolumes = $6539

;; <QUEUE_DRUMS>: plays drums. Those with an accent follow, and the ticks.
;; In:    E = the command, HL = the address of the high byte of the ticks to wait
TickDrums = $654B

;; Takes a byte out of the queue of the string in <TickString>.
;; Out:   A = the byte, zero = set if there is none
;; Keeps: BC, DE, HL
GetByte = $6592

;; Finds a place in the block of the string in <TickString>.
;; In:    L = its offset
;; Out:   HL = its address, interrupts are off
;; Keeps: BC, DE
FindField = $65A0

;; Waits until the music is over, or CTRL+STOP was typed.
;; Out:   carry = set for CTRL+STOP; interrupts are on
WaitForMusic = $65A7

;; Asks whether CTRL+STOP was typed. For a program in a cartridge, whose CTRL+STOP doesn't work, the answer is no.
;; Out:   zero = set if so
;; Keeps: BC, DE, HL
IsStopTyped = $65BB

;; Sends a note to <MusicDriver>.
;; In:    DE = the pitch, C = the volume
SendNote = $65C7

;; Calls <MusicDriver>.
;; In:    B = what it is to do
;; Keeps: HL
CallMusicDriver = $65C9

;; Tells <MusicDriver> to end the notes.
SendRelease = $65D2

;; Sends a voice to <MusicDriver>.
;; In:    C = the voice
SendVoice = $65D6

;; Sends the volume of <QUEUE_FINE_VOLUME> to <MusicDriver>, as 3 for notes and 4 for the rhythm.
SendFineVolume = $65DB

;; Sends the volume of drums to <MusicDriver>.
;; In:    A = the drums, E = the volume
;; Keeps: BC, DE, HL
SendDrumVolumes = $65EE

;; Sends drums to <MusicDriver>.
;; In:    C = the drums
SendDrums = $65F9

;; The command $8A: sends a byte to <MusicDriver>, as 7.
SendByte = $65FE

;; Does the next packet in the queue of a PSG string.
;;
;; It has 2 bytes with the number of bytes that follow in the high 3 bits and the ticks in the rest. The volume is
;; first, with bit 7 set; an envelope's period follows if it has bit 6; and then comes the tone's period.
;; In:    A = the string, HL = the address of the high byte of the ticks to wait
PlayPsgPacket = $6606

.scope Basic continued

;; Makes room for a string.
ReserveString = $6627

.endscope


;; Writes to a register of the sound chip. Interrupts are off afterwards.
;; In:    A = the register, E = the value
;; Keeps: A, BC, DE, HL
WritePsg = $668A

;; Works out from <StringCount> and <MusicMode> how many strings there are, and how large their queues can be.
SetUpStrings = $6693

;; The size of a queue less 1, for 0 to 9 FM strings.
QueueMasks = $66EE

;; Silences the PSG, empties all queues and gives the FM strings their defaults.
ResetStrings = $66F8

;; Sets the volume of all drums to that of a new string.
ResetDrumVolumes = $6760

;; The block of an FM string at the start. The drums' volume here is the one of V8.
StringDefaults = $6770

;; Stops the music, empties the queues and turns the keys of the FM strings off.
StopMusic = $6797

;; Turns off the keys of the FM strings.
;; In:    A = how many there are
ReleaseStrings = $67A4

;; Runs the commands of a string for the command X, and then goes on with the string that has the X.
;; In:    Accumulator = the string's descriptor, the stack has the rest of the string that has the X
RunMacro = $67B0

.scope Basic continued

;; Takes the string that an expression gave.
FreeStringOperand = $67D0

.endscope


;; Runs the next command, and all after it.
NextMacroCommand = $67D0

;; Reads a macro's next character, where there must be one.
;; Out:   A = the character, in capitals
;; Errors: Illegal function call at the end
ReadRequiredCharacter = $681E

;; Reads a macro's next character that isn't a space.
;; Out:   A = the character, in capitals, zero = set at the end
;; Keeps: BC, DE, HL
ReadMacroCharacter = $6824

;; Makes a letter a capital.
;; In:    A = the character
;; Out:   A = the character
;; Keeps: BC, DE, HL
ToCapital = $6841

;; Goes back a character in the macro.
;; Keeps: A, BC, DE, HL
UnreadMacroCharacter = $684A

;; Reads a number, which may have a sign or be `=variable;`.
;; Out:   DE = the number, 0 if there are no digits
;; Entry: FromCharacter = has the first character in A
;; Errors: Illegal function call if it is too large, or the macro ends first
ReadMacroNumber = $6858

.scope ReadMacroNumber

FromCharacter = $685B

.endscope


;; Asks whether a character is a letter.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
IsLetter = $6899

;; Asks whether a character says a variable's type.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
IsTypeMark = $68A0

;; Reads a variable's name, up to a semicolon, and gets the variable.
;; Out:   Accumulator/ValueType = its value
;; Errors: Illegal function call
ReadMacroVariable = $68AE

;; Reads a number from `=variable;`.
;; Out:   DE = the number
;; Errors: Illegal function call, Type mismatch, Overflow
ReadMacroVariableNumber = $68DD

;; The command X: runs the commands in a string variable, and then goes on.
;; Errors: Illegal function call, Type mismatch, Out of memory
RunMacroVariable = $68E5

;; Negates DE, as the end of <ReadMacroNumber>.
;; Keeps: BC, HL
NegateMacroNumber = $68FC

;; Puts a byte in a queue.
;; In:    A = the queue, E = the byte
;; Out:   zero = set if the queue is full
;; Keeps: DE
PutInQueue = $6903

;; Gets a byte from a queue.
;; In:    A = the queue
;; Out:   A = the byte, zero = set if the queue is empty
GetFromQueue = $691E

;; Empties a queue and gives it its place.
;; In:    A = the queue, B = its size minus 1, a power of 2 minus 1, DE = its place
;; Keeps: DE
InitializeQueue = $693A

;; Gets the room in a queue.
;; In:    A = the queue
;; Out:   HL = the bytes that fit, A = the same
;; Keeps: DE
GetQueueRoom = $694B

;; Gets a queue's state.
;; In:    A = the queue
;; Out:   B = where the last byte put is, C = where the last read was, HL = the address of the unused byte after them
;; Keeps: DE
GetQueue = $695A

;; Finds the 6 bytes that describe a queue.
;; In:    A = the queue
;; Out:   HL = their address, B = 0
;; Keeps: DE
FindQueue = $6962

;; Reports Internal error.
;;
;; Each of the entries of this routine skips the others by a `LD BC,nn` that takes the next instruction for its number.
;; `CALL MUSIC`'s music stops at an error.
;; Entry: SyntaxError, IllegalFunctionCall, TypeMismatch, OutOfMemory = report those errors
InternalError = $696E

.scope InternalError

SyntaxError = $6977

IllegalFunctionCall = $697A

TypeMismatch = $697D

OutOfMemory = $6983

.endscope


;; <Basic::ReportError>.
;; In:    E = the error
ReportError = $698D

;; <Bios::InitializeSound>.
InitializeSound = $6993

;; <Basic::LoadVariable>.
LoadVariable = $6999

;; <Basic::ParseFileName>. Nothing refers to this.
ParseFileName = $699F

;; <Basic::FindVariable>.
FindVariable = $69A5

;; <Basic::ConvertToType>.
ConvertToType = $69AB

;; <Basic::FloatUnsigned>.
FloatUnsigned = $69B1

;; Checks that the character at HL is the one after the `CALL`, and goes on as <GetNextTextCharacter>. It gives what
;; <GetNextTextCharacter> does.
;; In:    HL = the text
;; Errors: Syntax error
CheckNextCharacter = $69B7

;; <Basic::GetNextCharacter>.
GetNextTextCharacter = $69BF

;; <Basic::EvaluateExpression>.
EvaluateExpression = $69C5

;; <Basic::EvaluateAddress>.
EvaluateAddress = $69CB

;; <Basic::AccumulatorToAddress>.
AccumulatorToAddress = $69D1

;; <Basic::EvaluateByte>.
EvaluateByte = $69D7

;; <Basic::NextStatement>.
NextStatement = $69DD

;; <Basic::CloseAllFiles>.
CloseAllFiles = $69E3

;; <Basic::FreeStringOperand>.
FreeStringOperand = $69E9

;; Calls a routine of BASIC. It gives what the routine does, with interrupts on.
;; In:    IX = its address; the other registers are for the routine
CallBasic = $69ED

;; Finds a string's block, past its counter.
;; In:    A = the string, from 0 on
;; Out:   HL = the address of its <VOICE_STRING>
;; Keeps: BC, DE
FindString = $69F6

;; Finds a place in the block of the string in <PlayVoice>.
;; In:    L = the place's offset
;; Out:   HL = its address
;; Keeps: BC, DE
FindPlayField = $69FA

;; Finds a place in a string's block.
;;
;; The FM strings' blocks are in the work area. The PSG strings have BASIC's, from <VoiceA> on, except for the first two
;; bytes, the ticks to wait: those are in <PsgWaits>, as BASIC's own player would count them down.
;; In:    A = the string, from 0 on, L = the place's offset
;; Out:   HL = its address
;; Keeps: BC, DE
FindFieldOf = $69FD

.scope Basic continued

;; Reads a file's name.
ParseFileName = $6A0E

.endscope


;; Moves a block of memory, from its last byte down.
;; In:    BC = the last byte, HL = where it goes, DE = the first byte
;; Out:   BC = where the first byte went, HL = DE
MoveBlockUp = $6A3D

;; Loads BC and DE from memory.
;; In:    HL = the address of E, D, C and B
;; Out:   HL = the address after them
;; Keeps: A
LoadBcde = $6A4A

;; Starts the next `PLAY` in the queues, if none plays. Interrupts are off afterwards.
StartNextPlay = $6A53

;; Checks that there is room for words on the stack.
;; In:    C = how many
;; Keeps: DE, HL
;; Errors: Out of memory
CheckStackRoom = $6AAA

;; Tells whether a character after a command can be the start of its number.
;; In:    A = the character
;; Out:   carry = set if so
;; Keeps: A, BC, DE, HL
HasNumber = $6AC4

;; Tells the type of a value, as the BIOS's <Bios::GetValueType>. Only the FS-A1ST uses it.
;; Out:   A = the type less 3; negative for an integer, zero for a string, parity odd for single precision, or carry
;;   clear for double precision
GetValueType = $6ADA

;; Compares HL and DE.
;; Out:   zero = set if they are equal, carry = set if HL is lower
;; Keeps: BC, DE, HL
CompareWords = $6AEA

;; Sets a channel's voice to one in memory.
;; In:    BC = its 32 bytes, as in <Voices>, IX = the channel's block
SetArrayVoice = $6AF0

;; Sets a channel's voice.
;;
;; 15 of the voices are the chip's own instruments. Any other one goes to its registers 0 to 7 as instrument 0, so that
;; all channels with such a voice have the last one.
;; In:    C = the voice, IX = the channel's block
SetVoice = $6AF7

;; Finds the instrument of the chip that is a voice.
;; In:    C = the voice
;; Out:   zero = set if there is one, C = its number; or zero = not set, C = the voice
;; Keeps: B, DE, HL
FindInstrument = $6B25

;; The voice that each instrument of the chip is, from 0 on, which is any other voice.
InstrumentVoices = $6B3E

;; Loads one of <Voices> or <UserVoice> into the chip as instrument 0. It gives what <LoadVoiceData> does.
;; In:    C = the voice, IX = the channel's block
;; Keeps: HL
LoadVoice = $6B4E

;; Loads a voice into the chip as instrument 0.
;;
;; The voice's transposition also goes to all channels that have instrument 0 already. The byte of the voice that says
;; how the two operators are connected is not used beyond its feedback, and neither are the velocities.
;; In:    HL = the voice's 32 bytes, IX = the channel's block
;; Out:   C = 0, the instrument
LoadVoiceData = $6B58

;; Sets the volume that is added to those of a channel's notes. The notes that play keep theirs.
;;
;; It ends by writing the drums' volumes, as the one for channel 7 is the rhythm's. A bug: this is done without the
;; rhythm, too, and then `@V` of any FM string changes the volumes of channels 7 to 9 and the instruments of 8 and 9.
;; In:    E = the volume, 0 to 63, IX = the channel's block
;; Keeps: HL
SetFineVolume = $6BE2

;; Sets the volume of drums.
;; In:    C = the drums, in the low 5 bits, E = the volume, 0 to 63
;; Keeps: BC, HL
SetDrumsVolume = $6BF1

;; Writes the volumes of all drums to the chip, each with that of <SetFineVolume> added.
WriteDrumVolumes = $6C12

.scope Basic continued

;; Closes all files.
CloseAllFiles = $6C1C

.endscope


;; Writes the high half of a register of the FM chip.
;; In:    C = the register, B = the high half
WriteHighHalf = $6C4C

;; Writes the low half of a register of the FM chip.
;; In:    C = the register, B = the low half
WriteLowHalf = $6C56

;; Turns a channel's key off before it gets another voice.
;; In:    IX = the channel's block
ReleaseBeforeVoice = $6C5D

;; Plays a note on a channel.
;; In:    DE = the pitch, C = the volume, 0 to 15, IX = the channel's block
StartNote = $6C60

;; Writes a channel's pitch to the chip, with all transpositions.
;; In:    IX = the channel's block
WritePitch = $6C8E

;; For each semitone of an octave: 8 times the frequency for the chip, and the distance to the next one's. The first
;; gives 256, which is 194.2 Hz in the chip's octave 3, 41/256 of a semitone below G.
SemitoneFrequencies = $6D42

;; Tunes the FM voices, and all that play now.
;; In:    BC = the frequency of A in Hz
;; Out:   carry = set if it isn't 410 to 459
SetPitch = $6D66

;; Finds a tuning.
;; In:    DE = the frequency of A in Hz
;; Out:   DE = its distance from 440 Hz, in 256ths of a semitone, carry = set if it isn't 410 to 459
FindPitch = $6D78

;; The distance of each frequency from 410 to 459 Hz from 440 Hz, in 256ths of a semitone.
PitchDistances = $6D8C

;; Transposes the FM voices, and all that play now.
;; In:    BC = the distance in hundredths of a semitone
;; Out:   carry = set if it is 12800 or more either way, except for -32768, which gives 0
SetTransposition = $6DF0

;; Gives all channels that play notes a new transposition.
;; In:    DE = the transposition, in 256ths of a semitone
TransposeChannels = $6DFF

;; Converts hundredths of a semitone to 256ths.
;; In:    DE = the number, which can be negative
;; Out:   DE = the result, carry = set if it is 12800 or more either way, except for -32768, which gives 0
ConvertCents = $6E25

;; Negates a number.
;; In:    DE = the number
;; Out:   DE = its negative, carry = not set
;; Keeps: BC
NegateDe = $6E48

;; Writes a channel's volume to the chip: that of the note and <SetFineVolume>'s together.
;; In:    IX = the channel's block
WriteVolume = $6E50

;; Turns a channel's key off.
;; In:    IX = the channel's block
ReleaseKey = $6E6E

;; Plays drums: turns their keys off and on again.
;; In:    C = the drums, in the low 5 bits
;; Keeps: HL
StartDrums = $6E7E

;; Finds the pitch of a note in the temperament that <TemperStatement> chose.
;; In:    D = the note, 60 for the middle C
;; Out:   DE = the pitch
;; Keeps: HL
ApplyTemperament = $6E98

;; Chooses a temperament.
;; In:    C = its number, 0 to 21
;; Out:   carry = set if the number is too high
;; Keeps: HL
SetTemperament = $6EB5

;; The temperaments 0 to 9: the distance of each note from C on from that of equal temperament, in 256ths of a semitone.
Temperaments = $6EE8

;; The just temperaments 10 to 21: 12 notes from any of the first 12. The first is for the key of C, the second for that
;; of B, and so on down to C sharp. The MSX-Datapack has them the other way round, from C up to B.
JustTemperament = $6F60

;; Sets all registers of the chip to 0, the test register at $0F, too. Interrupts are on afterwards.
SilenceFm = $6F77

;; Sets registers of the chip that follow each other.
;; In:    C = the first, B = how many, A = the value
;; Out:   C = the register after them; interrupts are on
;; Keeps: DE, HL
ClearRegisters = $6F91

;; Turns the chip's rhythm on.
SetUpRhythm = $6F9C

;; Pairs of a register and its value for the rhythm: the frequencies of the drums, the numbers that Yamaha gives, and
;; the volumes.
RhythmRegisters = $6FB9

;; Writes to a register of the FM chip and to its copy, and waits as long as the chip needs: the FS-A1ST by its timer.
;; In:    C = the register, B = the value
;; Out:   carry = set if there is no such register; or interrupts are off
;; Keeps: A, BC, DE, HL
WriteFmRegister = $6FCB

;; Reads the copy of a register of the FM chip.
;; In:    C = the register
;; Out:   A = the value; or carry = set if there is no such register
;; Keeps: BC, DE, HL
ReadFmRegister = $6FF6

;; Asks whether the FM chip has a register.
;; In:    A = its number
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
IsFmRegister = $7009

;; Waits a time that is the same for both CPUs, as <WaitForTimer> does.
;; In:    L = the time in ticks of 3.911 us; up to one less is waited
;; Keeps: BC, DE, L
WaitForTimerTicks = $7022

;; Starts the timer from 0 and waits.
;; In:    C = the time in units of 256 ticks, 1.0013 ms each
;; Out:   A = the time that went by
;; Keeps: BC, DE, HL
WaitForSlowTimer = $702D

;; The 64 voices of `CALL VOICE` and the command @ of `PLAY`, 32 bytes each. The names are not used here.
;;
;; - 0-7: the name.
;; - 8-9 (<FM_VOICE_TRANSPOSE>): a transposition, in 256ths of a semitone.
;; - 10 (<FM_VOICE_FEEDBACK>): the feedback in bits 1 to 3; the others are for the MSX-AUDIO.
;; - 16-20 (<FM_VOICE_OPERATOR_0>) and 24-28: for each of the two operators, the tremolo, vibrato, envelope and multiple
;;   of the frequency; the key scale and level; the attack and decay; the sustain level and release rate; and how much
;;   the velocity does, for the MSX-AUDIO.
;; - The rest is 0.
Voices = $7036

;; Where BASIC's `PLAY` goes on after <HookPlayStatement>.
BASIC_PLAY_RETURN = $73E8

;; Draws the logo and slides it in, with the R800 so that all of it is fast enough. The Z80 runs again afterwards.
ShowLogo = $7900

;; Turns the R800 on, with its programs in ROM.
UseR800 = $790E

;; Turns the Z80 on.
UseZ80 = $7912

;; Slides the logo in within 21 rounds, with the even lines from one side and the odd ones from the other. Each line
;; has its own speed, from <LineSpeeds>, and stops when it is in place. The slowest ones, with a speed of 12, aren't
;; there yet after the last round, and jump the rest. Interrupts stay off.
SlideIn = $7917

;; How far each line moves at a time, in steps, for <LOGO_LINES> lines and one that isn't shown. A step is two dots of
;; SCREEN 6.
LineSpeeds = $79A2

;; Shows the logo once, line by line as the screen is drawn, each line as far off its place as <LineBuffer> has it.
ShowStep = $79F8

;; Waits until the next picture starts.
;; Out:   A = $8F
;; Keeps: BC, DE, HL
WaitForPicture = $7A38

;; Does nothing: <SlideIn> still calls it, as the FS-A1WX's does, but what it writes then hardly matters, as each
;; line gets its own scrolling before the beam comes to the letters.
;; Keeps: AF, BC, DE, HL
GetScroll = $7A54

;; Sprites in the color of the border, three below each other at either edge of the screen, that hide the letters until
;; they have come past: Y, X, the pattern and a 0. Those at the right are there twice, so that they overlap, which
;; <ShowStep> waits for in each line. Y = 216 ends them.
LogoSprites = $7A55

;; Sets the video chip up, and draws the logo in page 0 of SCREEN 6, with nothing in page 1.
DrawLogo = $7A7D

;; Writes a register of the video chip.
;; In:    D = the register, E = the value
;; Keeps: AF, BC, DE, HL
WriteVdpRegister = $7B4C

;; Waits until the video chip has done a drawing command.
;; Out:   carry = clear
;; Keeps: BC, DE, HL
WaitForDrawing = $7B57

;; Reads a status register of the video chip.
;; In:    A = the register
;; Out:   A = its value
;; Keeps: BC, DE, HL
ReadVdpStatus = $7B61

;; Fills video RAM.
;; In:    A = the byte, HL = the address, in the first 64K, BC = the length, or 0 for 64K
;; Keeps: A, DE, HL
FillVram = $7B75

;; Copies to video RAM.
;; In:    HL = the address of the bytes, DE = the address in video RAM, in the first 64K, BC = the length
CopyToVram = $7B88

;; Gets the video chip ready for writing to video RAM.
;; In:    HL = the address, in the first 64K
;; Keeps: BC, DE, HL
SetVramAddress = $7B9D

;; Sets the length for a drawing command, registers 40 and 41.
;; In:    BC = the length
;; Out:   D = $28
;; Keeps: A, BC, E, HL
SetLength = $7BB7

;; Sets the first dot for a drawing command, registers 36 and 37.
;; In:    BC = the dot
;; Out:   D = $24
;; Keeps: A, BC, E, HL
SetColumn = $7BBB

;; Sets the color for a drawing command, register 44.
;; In:    A = the color
;; Keeps: AF, BC, DE, HL
SetDrawingColor = $7BC6

;; Draws a line to the right, and waits until it is done.
;; Keeps: BC, DE, HL
DrawRun = $7BCF

;; Draws a dot, and waits until it is done.
;; Keeps: BC, DE, HL
DrawDot = $7BDC

;; Sets colors 0 to 3, the first two for the color of the title in the clock chip's memory.
SetLogoPalette = $7BE1

;; Writes the next color of the palette.
;; In:    L = red in the high half, and blue in the low one, H = green
;; Keeps: AF, BC, DE, HL
WritePaletteColor = $7C1D

;; Sets the video chip up for SCREEN 6 and sprites.
SetLogoRegisters = $7C28

;; Registers of the video chip and their values.
LogoRegisters = $7C37

;; Color 1, behind all, and color 0, behind the letters, for each color of the title, as <WritePaletteColor> takes them.
TitleColors = $7C47

;; For each row, a byte, and one more after every 8 runs of <LogoRuns>. A bit is set for each run, from bit 7 on, that
;; ends in a grey dot.
LogoEdges = $7C57

;; The rows of the logo, 422 dots each: how many dots have color 0, how many color 3 and so on, with $FE at the end of
;; the row. $FF is a row without letters. Another $FE ends them all.
LogoRuns = $7CDE

;; Where <HookTimer> goes: <MusicTick>, by <TimerEntry>.
TimerHook = $7FED

;; Bit 0 of this byte, in the slot of an FM-PAC cartridge or one like it, lets its FM chip answer at the ports.
FmPacControl = $7FF6

;; The table of songs of <StartSongByNumber>.
CARTRIDGE_SONGS = $8010

;; The top of the memory that the disk system leaves free.
;; Also: HIMSAV (MSX2TH)
DiskMemoryTop = $F349

;; Calls the function of MSX-DOS whose number is C, from Disk BASIC.
FunctionsJump = $F37D

;; Reads a byte in the slots A selects, a routine the start copies here from `WorkAreaDefaults`, as it switches the
;; ROM out.
;; Also: RDPRIM (MSXTDB)
ReadPrimary = $F380

;; Writes E in the slots A selects, copied here as <ReadPrimary> is.
;; Also: WRPRIM (MSXTDB)
WritePrimary = $F385

;; Calls the routine at IX in the slots A selects, copied here as <ReadPrimary> is.
;; Also: CLPRIM (MSXTDB)
CallPrimary = $F38C

;; The addresses of `USR0` to `USR9`, which start as an error's.
;; Also: USRTAB (MSXTDB)
UserFunctions = $F39A

;; The characters to a line in screen 0.
;; Also: LINL40 (MSXTDB)
LineLength40 = $F3AE

;; The characters to a line in screen 1.
;; Also: LINL32 (MSXTDB)
LineLength32 = $F3AF

;; The characters to a line on the screen now.
;; Also: LINLEN (MSXTDB)
LineLength = $F3B0

;; The lines on the screen, with the function keys' line.
;; Also: CRTCNT (MSXTDB)
ScreenLines = $F3B1

;; The column from which a comma in `PRINT` starts a new line.
;; Also: CLMLST (MSXTDB)
LastCommaColumn = $F3B2

;; Screen 0's tables' addresses in video RAM, five words: the name table's is first.
;; Also: TXTNAM (MSXTDB)
Screen0Names = $F3B3

;; Screen 0's color table, for blinking, which an MSX2 and after has with 80 characters to a line. The first MSX has
;; none.
;; Also: TXTCOL (MSXTDB)
Screen0Colors = $F3B5

;; Screen 0's pattern table.
;; Also: TXTCGP (MSXTDB)
Screen0Patterns = $F3B7

;; Unused: screen 0 has no sprites.
;; Also: TXTATR (MSXTDB)
Screen0Sprites = $F3B9

;; Unused: screen 0 has no sprites.
;; Also: TXTPAT (MSXTDB)
Screen0SpritePatterns = $F3BB

;; Screen 1's tables: its name table.
;; Also: T32NAM (MSXTDB)
Screen1Names = $F3BD

;; Screen 1's color table.
;; Also: T32COL (MSXTDB)
Screen1Colors = $F3BF

;; Screen 1's pattern table.
;; Also: T32CGP (MSXTDB)
Screen1Patterns = $F3C1

;; Screen 1's sprite table.
;; Also: T32ATR (MSXTDB)
Screen1Sprites = $F3C3

;; Screen 1's sprite patterns.
;; Also: T32PAT (MSXTDB)
Screen1SpritePatterns = $F3C5

;; Screen 2's tables: its name table.
;; Also: GRPNAM (MSXTDB)
Screen2Names = $F3C7

;; Screen 2's color table.
;; Also: GRPCOL (MSXTDB)
Screen2Colors = $F3C9

;; Screen 2's pattern table.
;; Also: GRPCGP (MSXTDB)
Screen2Patterns = $F3CB

;; Screen 2's sprite table.
;; Also: GRPATR (MSXTDB)
Screen2Sprites = $F3CD

;; Screen 2's sprite patterns.
;; Also: GRPPAT (MSXTDB)
Screen2SpritePatterns = $F3CF

;; Screen 3's tables: its name table.
;; Also: MLTNAM (MSXTDB)
Screen3Names = $F3D1

;; Unused: screen 3 has no color table.
;; Also: MLTCOL (MSXTDB)
Screen3Colors = $F3D3

;; Screen 3's pattern table, which holds its colors.
;; Also: MLTCGP (MSXTDB)
Screen3Patterns = $F3D5

;; Screen 3's sprite table.
;; Also: MLTATR (MSXTDB)
Screen3Sprites = $F3D7

;; Screen 3's sprite patterns.
;; Also: MLTPAT (MSXTDB)
Screen3SpritePatterns = $F3D9

;; Whether a key clicks, 0 for no.
;; Also: CLIKSW (MSXTDB)
KeyClickEnabled = $F3DB

;; The cursor's line, from 1.
;; Also: CSRY (MSXTDB)
CursorRow = $F3DC

;; The cursor's column, from 1.
;; Also: CSRX (MSXTDB)
CursorColumn = $F3DD

;; $FF while the bottom line shows the function keys, 0 while it does not.
;; Also: CNSDFG (MSXTDB)
FunctionKeysShown = $F3DE

;; What was last written to the video chip's register 0. Registers 1 to 7 follow.
;; Also: RG0SAV (MSXTDB)
VdpRegister0 = $F3DF

;; What was last written to register 1.
;; Also: RG1SAV (MSXTDB)
VdpRegister1 = $F3E0

;; What was last written to register 2.
;; Also: RG2SAV (MSXTDB)
VdpRegister2 = $F3E1

;; What was last written to register 3.
;; Also: RG3SAV (MSXTDB)
VdpRegister3 = $F3E2

;; What was last written to register 4.
;; Also: RG4SAV (MSXTDB)
VdpRegister4 = $F3E3

;; What was last written to register 5.
;; Also: RG5SAV (MSXTDB)
VdpRegister5 = $F3E4

;; What was last written to register 6.
;; Also: RG6SAV (MSXTDB)
VdpRegister6 = $F3E5

;; What was last written to register 7.
;; Also: RG7SAV (MSXTDB)
VdpRegister7 = $F3E6

;; The video chip's status, as the last interrupt read it.
;; Also: STATFL (MSXTDB)
VdpStatus = $F3E7

;; The space bar's and the joysticks' buttons as the last interrupts read them, a 0 bit for one that is down.
;; Also: TRGFLG (MSXTDB)
TriggerState = $F3E8

;; The foreground color.
;; Also: FORCLR (MSXTDB)
ForegroundColor = $F3E9

;; The background color.
;; Also: BAKCLR (MSXTDB)
BackgroundColor = $F3EA

;; The border's color.
;; Also: BDRCLR (MSXTDB)
BorderColor = $F3EB

;; A `JP` that `DrawLine` points at the step along the longer axis.
;; Also: MAXUPD (MSXTDB)
LineMajorStep = $F3EC

;; A `JP` that `DrawLine` points at the step along the shorter axis.
;; Also: MINUPD (MSXTDB)
LineMinorStep = $F3EF

;; The color graphics are drawn in.
;; Also: ATRBYT (MSXTDB)
DrawColor = $F3F2

;; The address of the queues' control blocks, <Queues>.
;; Also: QUEUES (MSXTDB)
QueueTables = $F3F3

;; 0 while `CLOAD` loads a program, $FF while `CLOAD?` checks one.
;; Also: FRCNEW (MSXTDB)
TapeVerify = $F3F5

;; The interrupts until the next look at the keyboard.
;; Also: SCNCNT (MSXTDB)
KeyScanCount = $F3F6

;; The looks at the keyboard until a held key repeats.
;; Also: REPCNT (MSXTDB)
KeyRepeatCount = $F3F7

;; Where the next key goes in <KeyBuffer>.
;; Also: PUTPNT (MSXTDB)
KeyBufferIn = $F3F8

;; Where the next key comes from in <KeyBuffer>.
;; Also: GETPNT (MSXTDB)
KeyBufferOut = $F3FA

;; The lengths of a bit's halves for writing at 1200 baud, then the header's length: <CassetteZero>, <CassetteOne> and
;; <CassetteHeader> for that speed.
;; Also: CS120 (MSXTDB)
Baud1200 = $F3FC

;; The same for 2400 baud.
Baud2400 = $F401

;; The lengths of a 0's low and high halves at the speed in use.
;; Also: LOW (MSXTDB)
CassetteZero = $F406

;; The lengths of a 1's low and high halves at the speed in use.
;; Also: HIGH (MSXTDB)
CassetteOne = $F408

;; The length of a short header at the speed in use, in 256s of cycles.
;; Also: HEADER (MSXTDB)
CassetteHeader = $F40A

;; 256 divided by the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT1 (MSXTDB)
AspectWide = $F40B

;; 256 times the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT2 (MSXTDB)
AspectTall = $F40D

;; The end of a line that is no program's, which `RESUME NEXT` runs into after an error in a direct statement.
;; Also: ENDPRG (MSXTDB)
DirectEnd = $F40F

;; The last error's number, `ERR`.
;; Also: ERRFLG (MSXTDB)
ErrorNumber = $F414

;; The printer's column.
;; Also: LPTPOS (MSXTDB)
PrinterColumn = $F415

;; Not 0 while <Msx:OutputCharacter> prints.
;; Also: PRTFLG (MSXTDB)
PrinterOutput = $F416

;; Not 0 for a printer that is not an MSX one, which lacks the graphic characters.
;; Also: NTMSXP (MSXTDB)
PlainPrinter = $F417

;; Not 0 to print every byte as it is.
;; Also: RAWPRT (MSXTDB)
RawPrinter = $F418

;; Where `VAL` put a 0 after its string.
;; Also: VLZADR (MSXTDB)
ValAddress = $F419

;; The character `VAL` replaced with a 0.
;; Also: VLZDAT (MSXTDB)
ValCharacter = $F41B

;; The number of the line running, or $FFFF for a direct statement.
;; Also: CURLIN (MSXTDB)
CurrentLine = $F41C

;; A colon before <CrunchBuffer>, for a direct statement's start.
CrunchBufferColon = $F41E

;; The line typed, with its words as tokens.
;; Also: KBUF (MSXTDB)
CrunchBuffer = $F41F

;; A comma before <LineBuffer>, for `INPUT`.
;; Also: BUFMIN (MSXTDB)
LineBufferComma = $F55D

;; The line typed, as text.
;; Also: BUF (MSXTDB)
LineBuffer = $F55E

;; Where <PlayFmStatement> puts <CallCintCode>, for <ReadMacroVariableNumber>.
CALL_CINT_PLACE = $F5DE

;; A byte after <LineBuffer>.
;; Also: ENDBUF (MSXTDB)
LineBufferEnd = $F660

;; The column BASIC keeps for `PRINT` and `POS`.
;; Also: TTYPOS (MSXTDB)
ScreenColumn = $F661

;; Not 0 while `DIM` looks an array up.
;; Also: DIMFLG (MSXTDB)
DimFlag = $F662

;; The type of the value in <Accumulator>, as its size in bytes: 2 for an integer, 3 for a string, 4 for a single and
;; 8 for a double.
;; Also: VALTYP (MSXTDB)
ValueType = $F663

;; Not 0 while the tokenizer keeps words as text, as in DATA; also the operator's precedence and the listing's state.
;; Also: DORES (MSXTDB)
KeepText = $F664

;; How the tokenizer takes a number: 1 for a line number, 0 for a constant, $FF inside a name.
;; Also: DONUM (MSXTDB)
NumberKind = $F665

;; The text after a constant `NextCharacter` has read.
;; Also: CONTXT (MSXTDB)
ConstantText = $F666

;; The token of that constant.
;; Also: CONSAV (MSXTDB)
ConstantToken = $F668

;; The type of that constant.
;; Also: CONTYP (MSXTDB)
ConstantType = $F669

;; The value of that constant.
;; Also: CONLO (MSXTDB)
ConstantValue = $F66A

;; The top of BASIC's string space.
;; Also: MEMSIZ (MSXTDB)
MemoryTop = $F672

;; The top of BASIC's stack, the bottom of its string space.
;; Also: STKTOP (MSXTDB)
StackTop = $F674

;; The start of BASIC's program.
;; Also: TXTTAB (MSXTDB)
ProgramStart = $F676

;; The next free descriptor in <TemporaryDescriptors>.
;; Also: TEMPPT (MSXTDB)
TemporaryPointer = $F678

;; Ten descriptors of temporary strings.
;; Also: TEMPST (MSXTDB)
TemporaryDescriptors = $F67A

;; The descriptor of the string just made.
;; Also: DSCTMP (MSXTDB)
NewDescriptor = $F698

;; The next free byte of string space, which is used from the top down.
;; Also: FRETOP (MSXTDB)
StringsBottom = $F69B

;; A working word for expressions, arrays, and numbers' text and functions.
;; Also: TEMP3 (MSXTDB)
Scratch3 = $F69D

;; A working word for garbage collection.
;; Also: TEMP8 (MSXTDB)
Scratch8 = $F69F

;; The text after the FOR statement running.
;; Also: ENDFOR (MSXTDB)
ForEnd = $F6A1

;; The line of the DATA statement being read.
;; Also: DATLIN (MSXTDB)
DataLine = $F6A3

;; How the variable search takes a parenthesis.
;; Also: SUBFLG (MSXTDB)
SubscriptFlag = $F6A5

;; 0 while `INPUT` reads, or not 0 for READ.
;; Also: FLGINP (MSXTDB)
InputFlag = $F6A6

;; A working word.
;; Also: TEMP (MSXTDB)
Scratch = $F6A7

;; Not 0 while the program's line numbers are addresses.
;; Also: PTRFLG (MSXTDB)
LinesArePointers = $F6A9

;; Not 0 while AUTO numbers lines.
;; Also: AUTFLG (MSXTDB)
AutoFlag = $F6AA

;; The line AUTO gives next.
;; Also: AUTLIN (MSXTDB)
AutoLine = $F6AB

;; The step between AUTO's lines.
;; Also: AUTINC (MSXTDB)
AutoStep = $F6AD

;; The text of the statement running.
;; Also: SAVTXT (MSXTDB)
SavedText = $F6AF

;; The stack at the start of the statement running.
;; Also: SAVSTK (MSXTDB)
SavedStack = $F6B1

;; The line of the last error.
;; Also: ERRLIN (MSXTDB)
ErrorLine = $F6B3

;; The line a period stands for.
;; Also: DOT (MSXTDB)
DotLine = $F6B5

;; The text of the statement with the last error.
;; Also: ERRTXT (MSXTDB)
ErrorText = $F6B7

;; The address of ON ERROR GOTO's line, or 0.
;; Also: ONELIN (MSXTDB)
OnErrorLine = $F6B9

;; Not 0 while ON ERROR GOTO's lines run.
;; Also: ONEFLG (MSXTDB)
InErrorHandler = $F6BB

;; A working word for the formula evaluator.
;; Also: TEMP2 (MSXTDB)
Scratch2 = $F6BC

;; The line where the program stopped.
;; Also: OLDLIN (MSXTDB)
OldLine = $F6BE

;; The text where the program stopped, or 0 if it cannot go on.
;; Also: OLDTXT (MSXTDB)
OldText = $F6C0

;; The start of the simple variables, the end of the program.
;; Also: VARTAB (MSXTDB)
VariablesStart = $F6C2

;; The start of the arrays.
;; Also: ARYTAB (MSXTDB)
ArraysStart = $F6C4

;; The end of the arrays, and of the memory in use.
;; Also: STREND (MSXTDB)
ArraysEnd = $F6C6

;; The text READ takes next.
;; Also: DATPTR (MSXTDB)
DataText = $F6C8

;; The type of variables without a suffix, by their first letter.
;; Also: DEFTBL (MSXTDB)
DefaultTypes = $F6CA

;; The last block of a function's parameters saved on the stack.
;; Also: PRMSTK (MSXTDB)
ParameterChain = $F6E4

;; The length of the function's parameters in <Parameters>.
;; Also: PRMLEN (MSXTDB)
ParametersLength = $F6E6

;; The parameters of the function being evaluated.
;; Also: PARM1 (MSXTDB)
Parameters = $F6E8

;; The block before <Parameters>, for garbage collection.
;; Also: PRMPRV (MSXTDB)
ParameterPrevious = $F74C

;; The length of the parameters in <NewParameters>.
;; Also: PRMLN2 (MSXTDB)
NewParametersLength = $F74E

;; The parameters of the function about to be evaluated.
;; Also: PARM2 (MSXTDB)
NewParameters = $F750

;; Not 0 while <Parameters> is searched for a variable, before the program's.
;; Also: PRMFLG (MSXTDB)
SearchingParameters = $F7B4

;; Where the variable search ends.
;; Also: ARYTA2 (MSXTDB)
SearchEnd = $F7B5

;; Not 0 while a function is evaluated.
;; Also: NOFUNS (MSXTDB)
InFunction = $F7B7

;; A working word for garbage collection.
;; Also: TEMP9 (MSXTDB)
Scratch9 = $F7B8

;; How many functions are being evaluated.
;; Also: FUNACT (MSXTDB)
FunctionDepth = $F7BA

;; The first variable's value in SWAP.
;; Also: SWPTMP (MSXTDB)
SwapValue = $F7BC

;; Not 0 after TRON.
;; Also: TRCFLG (MSXTDB)
TraceFlag = $F7C4

;; A number as text.
;; Also: FBUFFR (MSXTDB)
NumberBuffer = $F7C5

;; A working word for conversions.
;; Also: DECTMP (MSXTDB)
DecimalWork = $F7F0

;; A working word for division.
;; Also: DECTM2 (MSXTDB)
DecimalWork2 = $F7F2

;; A count for division.
;; Also: DECCNT (MSXTDB)
DecimalCount = $F7F4

;; The decimal accumulator: the value an operation takes and leaves. An integer or a string's descriptor address is at
;; its third byte.
;; Also: DAC (MSXTDB)
Accumulator = $F7F6

;; The multiplicand times 80, 40, 20, 10, 8, 4, 2 and 1.
;; Also: HOLD8 (MSXTDB)
Multiples = $F806

;; A working number.
;; Also: HOLD2 (MSXTDB)
Hold2 = $F836

;; A working number, the last of <Multiples>.
;; Also: HOLD (MSXTDB)
Hold = $F83E

;; The second operand.
;; Also: ARG (MSXTDB)
Argument = $F847

;; The last random number.
;; Also: RNDX (MSXTDB)
RandomNumber = $F857

;; The highest file number, from `MAXFILES`.
;; Also: MAXFIL (MSXTDB)
LastFile = $F85F

;; The table of the file control blocks' addresses.
;; Also: FILTAB (MSXTDB)
FileTable = $F860

;; The buffer of file 0, which SAVE and LOAD use.
;; Also: NULBUF (MSXTDB)
File0Buffer = $F862

;; The control block of the file output goes to, or 0 for the screen.
;; Also: PTRFIL (MSXTDB)
CurrentFile = $F864

;; A file's name. Its first bytes are also working bytes of the graphics and of the touch pad.
;; Also: FILNAM (MSXTDB)
FileName = $F866

;; A second file's name.
;; Also: FILNM2 (MSXTDB)
FileName2 = $F871

;; Bit 0 while a program loads; bit 7 keeps the files open.
;; Also: NLONLY (MSXTDB)
LoadFlags = $F87C

;; The end of the memory `BSAVE` saves.
;; Also: SAVEND (MSXTDB)
SaveEnd = $F87D

;; The text of the ten function keys, 16 bytes each.
;; Also: FNKSTR (MSXTDB)
FunctionKeys = $F87F

;; The slot of the character font.
;; Also: CGPNT (MSXTDB)
FontSlot = $F91F

;; The address of the character font.
FontAddress = $F920

;; The name table of the screen now.
;; Also: NAMBAS (MSXTDB)
NameTable = $F922

;; The pattern table of the screen now.
;; Also: CGPBAS (MSXTDB)
PatternTable = $F924

;; The sprite patterns of the screen now.
;; Also: PATBAS (MSXTDB)
SpritePatterns = $F926

;; The sprite table of the screen now.
;; Also: ATRBAS (MSXTDB)
SpriteTable = $F928

;; The video RAM address of the current pixel, or on the screens from 5 up its X.
;; Also: CLOC (MSXTDB)
PixelAddress = $F92A

;; The current pixel's bits in its byte, or on the screens from 5 up its Y.
;; Also: CMASK (MSXTDB)
PixelMask = $F92C

;; The shorter of a line's two lengths.
;; Also: MINDEL (MSXTDB)
MinorDelta = $F92D

;; The longer of a line's two lengths, negated.
;; Also: MAXDEL (MSXTDB)
MajorDelta = $F92F

;; A circle's aspect ratio, times 256.
;; Also: ASPECT (MSXTDB)
CircleAspect = $F931

;; The point count of a circle's end angle.
;; Also: CENCNT (MSXTDB)
CircleEndCount = $F933

;; Whether lines join a circle's ends to its center: bit 0 the start's, bit 7 the end's.
;; Also: CLINEF (MSXTDB)
CircleLines = $F935

;; The points in an eighth of a circle.
;; Also: CNPNTS (MSXTDB)
CirclePoints = $F936

;; Whether a circle's arc goes past the 0 angle.
;; Also: CPLOTF (MSXTDB)
CirclePlotOutside = $F938

;; The point of the eighth being drawn.
;; Also: CPCNT (MSXTDB)
CircleCount = $F939

;; The points of the eighths before.
;; Also: CPCNT8 (MSXTDB)
CircleCount8 = $F93B

;; The circle's error term.
;; Also: CRCSUM (MSXTDB)
CircleSum = $F93D

;; The point count of a circle's start angle.
;; Also: CSTCNT (MSXTDB)
CircleStartCount = $F93F

;; Whether the aspect ratio scales a circle's X or its Y.
;; Also: CSCLXY (MSXTDB)
CircleScaleX = $F941

;; A pixel's address, saved.
;; Also: CSAVEA (MSXTDB)
SavedPixelAddress = $F942

;; A pixel's mask, saved.
;; Also: CSAVEM (MSXTDB)
SavedPixelMask = $F944

;; A circle's point's X from the center.
;; Also: CXOFF (MSXTDB)
CircleX = $F945

;; A circle's point's Y from the center.
;; Also: CYOFF (MSXTDB)
CircleY = $F947

;; The mask of the leftmost pixel of a paint's line to come back to.
;; Also: LOHMSK (MSXTDB)
PaintHeldMask = $F949

;; The direction of the paint's line to come back to.
;; Also: LOHDIR (MSXTDB)
PaintHeldDirection = $F94A

;; The address of that pixel.
;; Also: LOHADR (MSXTDB)
PaintHeldAddress = $F94B

;; The pixels of the line to come back to.
;; Also: LOHCNT (MSXTDB)
PaintHeldCount = $F94D

;; One more than the pixels a scan to the right could still have passed over, or 0 if it painted none.
;; Also: SKPCNT (MSXTDB)
PaintSkip = $F94F

;; The pixels a scan to the right painted.
;; Also: MOVCNT (MSXTDB)
PaintMoved = $F951

;; The direction the paint goes: $40 down, $C0 up, 0 at its end.
;; Also: PDIREC (MSXTDB)
PaintDirection = $F953

;; Whether a scan to the left painted.
;; Also: LFPROG (MSXTDB)
PaintedLeft = $F954

;; Whether a scan to the right painted.
;; Also: RTPROG (MSXTDB)
PaintedRight = $F955

;; The table of the commands of `PLAY` or `DRAW`.
;; Also: MCLTAB (MSXTDB)
MacroCommands = $F956

;; Not 0 for `PLAY`, 0 for `DRAW`.
;; Also: MCLFLG (MSXTDB)
MacroIsPlay = $F958

;; The control blocks of the queues, 6 bytes each: the place last put, the place last got, a returned byte's flag, the
;; size less one, and the address.
;; Also: QUETAB (MSXTDB)
Queues = $F959

;; The byte returned to each queue.
;; Also: QUEBAK (MSXTDB)
QueueReturned = $F971

;; The routine that <CallMusicDriver> calls, which nothing here sets.
MusicDriver = $F975

;; Voice A's queue of sounds.
;; Also: VOICAQ (MSXTDB)
VoiceQueueA = $F975

;; The ticks of a whole note at a tempo of 1.
TempoTicks = $F97A

;; This ROM's slot.
MusicSlot = $F97C

;; The address of the work area, below the top of memory.
MusicWork = $F97D

;; The mode of the `PLAY` that is worked on, as in <QUEUE_MODE>. It is always 0.
PlayMode = $F97F

;; The <PlayMode> that was last put in the queue.
PlayModeSent = $F980

;; The mode that the player has got from the queue.
TickMode = $F981

;; The rhythm's last voice. <IgnoreRhythmNote> reads it, but nothing uses it.
UnusedInstrument = $F982

;; $FF while the player works on an interrupt.
MusicBusy = $F983

;; The number of FM strings for notes.
StringCount = $F984

;; The number of channels of each of those strings, 9 bytes.
StringChannels = $F985

;; The mode of `CALL MUSIC`: bit 0 for the rhythm.
MusicMode = $F98E

;; A bit for each string, 2 bytes.
AllStrings = $F98F

;; The number of all strings.
StringTotal = $F991

;; The number of FM strings, with the rhythm's.
FmStringTotal = $F992

;; What <PlayStringCount> is when all strings have ended.
StringsDone = $F993

;; The size of a queue less 1.
QueueMask = $F994

;; A bit for each string that plays, 2 bytes.
StringsPlaying = $F995

;; How many `PLAY` statements wait in the queues.
PlaysReady = $F997

;; Not 0 if `PLAY` waits for its music.
PlayWaits = $F998

;; The interrupts that came while the player was busy.
MissedTicks = $F999

;; The string that the player works on.
TickString = $F99A

;; The address of the queues' states, 6 bytes each: the place last put, the place last got, an unused byte, the size
;; less 1, and the address.
MusicQueues = $F99B

;; The pitch of `CALL PITCH`, in 256ths of a semitone.
MusicPitch = $F99D

;; The transposition of `CALL TRANSPOSE`, in 256ths of a semitone.
MusicTranspose = $F99F

;; The address of <Temperament>.
TemperamentPlace = $F9A1

;; The distance of each note from C on from that of equal temperament, in 256ths of a semitone, 12 bytes.
Temperament = $F9A3

;; The ticks to the next packet of each PSG string, 2 bytes each.
PsgWaits = $F9AF

;; What <HookTimer> had before, 5 bytes.
SavedTimerHook = $F9BB

;; A copy of the FM chip's registers, $39 bytes.
FmRegisters = $F9C0

;; Voice B's queue of sounds.
;; Also: VOICBQ (MSXTDB)
VoiceQueueB = $F9F5

;; The user's voice, number 63, 32 bytes as in <Voices>.
UserVoice = $F9F9

;; For each string, the parts of a tick that its notes' lengths have left over, in 32nds.
TickFractions = $FA19

;; Not 0 if a `PLAY` has just started.
PlayStarted = $FA26

;; The FM channels' blocks, <CHANNEL_SIZE> bytes each.
FmChannels = $FA27

;; Voice C's queue of sounds.
;; Also: VOICCQ (MSXTDB)
VoiceQueueC = $FA75

;; The volumes of the hi-hat, the cymbal, the tom-tom, the snare drum and the bass drum, 0 the loudest and 3 dB a step.
DrumVolumes = $FAB7

;; A number of `CALL PCMPLAY` or `CALL PCMREC` while <SplitAddress> splits it, 8 bytes.
SplitValue = $FABC

;; The end of the player's variables.
PlayerVariablesEnd = $FAC4

;; The page of video RAM on the screen.
;; Also: DPPAGE (MSX2TH)
DisplayPage = $FAF5

;; Room for a serial interface's queue.
;; Also: RS2IQ (MSXTDB)
SerialQueue = $FAF5

;; The page of video RAM that BASIC draws on.
;; Also: ACPAGE (MSX2TH)
ActivePage = $FAF6

;; What the picture's control port holds.
;; Also: AVCSAV (MSX2TH)
PictureControl = $FAF7

;; The slot of the extension ROM, as <Bios::ReadSlot> takes it, or 0 on a computer without one.
;; Also: EXBRSA (MSX2TH)
ExtensionSlot = $FAF8

;; The letters typed so far of a kana written in Roman letters, 0 to 2, in the Japanese ROMs.
;; Also: CHRCNT (MSX2TH)
RomanCount = $FAF9

;; The letters.
;; Also: ROMA (MSX2TH)
RomanLetters = $FAFA

;; Bits 1 and 2 are the size of video RAM: 0 for 16K, 1 for 64K and 2 for 128K. While bit 3 is clear, <Msx:CopyFromVram>
;; and <Msx:CopyToVram> keep to its first 16K on screens 0 to 3; the turbo R's handbook has that the other way around.
;; In an MSX2+ and after, bit 0 is set while letters typed become kana, bit 4 for a screen of 256 lines, bit 5 for
;; screen 11, clear for 10, bit 6 when the rarer kanji are there, and bit 7 for katakana, not hiragana.
;; Also: MODE (MSX2TH)
ScreenFlags = $FAFC

;; Unused in an MSX2.
;; Also: NORUSE (MSX2TH)
Unused2 = $FAFD

;; Where the light pen is across, in the low byte. The high byte has the offset to subtract, and in bit 7 whether the
;; pen asked for the interrupt.
;; Also: XSAVE (MSX2TH)
LightPenX = $FAFE

;; Where the light pen is down, in the low byte. The high byte has the offset to subtract.
;; Also: YSAVE (MSX2TH)
LightPenY = $FB00

;; How the video chip combines the color it draws with what is there.
;; Also: LOGOPR (MSX2TH)
LogicalOperation = $FB02

;; What the extended BIOS has set up: bit 0 is set once its hook, <HookExtended>, can be called.
;; Also: HOKVLD (MSXDP)
HooksReady = $FB20

;; How many of PLAY's strings have ended, and bit 7 after the first pass.
;; Also: PRSCNT (MSXTDB)
PlayStringCount = $FB35

;; `PLAY`'s stack.
;; Also: SAVSP (MSXTDB)
PlaySavedStack = $FB36

;; The voice `PLAY` works on.
;; Also: VOICEN (MSXTDB)
PlayVoice = $FB38

;; A voice's volume during a rest.
;; Also: SAVVOL (MSX2TH)
PlaySavedVolume = $FB39

;; The characters left in a macro string.
;; Also: MCLLEN (MSXTDB)
MacroLength = $FB3B

;; The next character of a macro string.
;; Also: MCLPTR (MSXTDB)
MacroText = $FB3C

;; The queue whose voice the interrupt works on.
;; Also: QUEUEN (MSXTDB)
MusicQueue = $FB3E

;; A bit for each voice the interrupt is playing.
;; Also: MUSICF (MSXTDB)
MusicPlaying = $FB3F

;; How many `PLAY` statements wait in the queues.
;; Also: PLYCNT (MSXTDB)
PlaysWaiting = $FB40

;; Voice A's control block.
;; Also: VCBA (MSXTDB)
VoiceA = $FB41

;; Voice B's control block.
;; Also: VCBB (MSXTDB)
VoiceB = $FB66

;; Voice C's control block.
;; Also: VCBC (MSXTDB)
VoiceC = $FB8B

;; Not 0 to let SHIFT, CTRL, GRAPH and CODE together stop a program.
;; Also: ENSTOP (MSXTDB)
WarmStartEnabled = $FBB0

;; Not 0 while the BASIC program is a cartridge's, which CTRL+STOP must not stop.
;; Also: BASROM (MSXTDB)
ProgramInRom = $FBB1

;; For each screen line, 0 if it goes on in the next one.
;; Also: LINTTB (MSXTDB)
LineEnds = $FBB2

;; Where the line being typed started: its line, then its column.
;; Also: FSTPOS (MSXTDB)
InputStart = $FBCA

;; The character under the cursor.
;; Also: CODSAV (MSXTDB)
CursorCharacter = $FBCC

;; 1 while the bottom line shows keys 1 to 5, 0 for keys 6 to 10.
;; Also: FNKSWI (MSXTDB)
FunctionKeysHalf = $FBCD

;; For each function key, not 0 if ON KEY GOSUB traps it.
;; Also: FNKFLG (MSXTDB)
FunctionKeyTraps = $FBCE

;; How many of <KeyTraps> have an event to handle.
;; Also: ONGSBF (MSXTDB)
EventsWaiting = $FBD8

;; Not 0 once a key has clicked in this interrupt.
;; Also: CLIKFL (MSXTDB)
KeyClicked = $FBD9

;; The keyboard's rows as last acted on, a 0 bit for a key that is down.
;; Also: OLDKEY (MSXTDB)
OldKeys = $FBDA

;; The keyboard's rows as last read.
;; Also: NEWKEY (MSXTDB)
NewKeys = $FBE5

;; The keys typed and not yet read.
;; Also: KEYBUF (MSXTDB)
KeyBuffer = $FBF0

;; A line of the screen on its way.
;; Also: LINWRK (MSXTDB)
LineWork = $FC18

;; A character's pattern.
;; Also: PATWRK (MSXTDB)
PatternWork = $FC40

;; The lowest address of the RAM BASIC uses.
;; Also: BOTTOM (MSXTDB)
RamStart = $FC48

;; The first address above the memory BASIC may use, from CLEAR.
;; Also: HIMEM (MSXTDB)
HighMemory = $FC4A

;; The traps of events, a `Trap` each: the function keys' first, `ON KEY GOSUB`'s.
;; Also: TRPTBL (MSXTDB)
KeyTraps = $FC4C

;; The trap of CTRL+STOP, `ON STOP GOSUB`'s.
StopTrap = $FC6A

;; The trap of sprites that touch, `ON SPRITE GOSUB`'s.
SpriteTrap = $FC6D

;; The traps of the space bar and the joysticks' four buttons, `ON STRIG GOSUB`'s.
TriggerTraps = $FC70

;; The trap of the interval, `ON INTERVAL GOSUB`'s.
IntervalTrap = $FC7F

;; Room for eight more traps, for a cartridge's.
UnusedTraps = $FC82

;; Unused by this ROM.
;; Also: RTYCNT (MSXTDB)
RetryCount = $FC9A

;; 3 after CTRL+STOP, 4 after STOP, else 0.
;; Also: INTFLG (MSXTDB)
BreakFlag = $FC9B

;; The touch pad's Y.
;; Also: PADY (MSXTDB)
PadY = $FC9C

;; The touch pad's X.
;; Also: PADX (MSXTDB)
PadX = $FC9D

;; The count of interrupts, `TIME`.
;; Also: JIFFY (MSXTDB)
TickCount = $FC9E

;; ON INTERVAL's interrupts.
;; Also: INTVAL (MSXTDB)
IntervalLength = $FCA0

;; The interrupts left of ON INTERVAL's.
;; Also: INTCNT (MSXTDB)
IntervalCount = $FCA2

;; The time over which a wave read from tape is a 0's.
;; Also: LOWLIM (MSX2TH)
CassetteThreshold = $FCA4

;; The time in which a bit's half cycles are counted.
;; Also: WINWID (MSXTDB)
CassetteWindow = $FCA5

;; 1 after the byte that starts a graphic character.
;; Also: GRPHED (MSXTDB)
GraphicHeader = $FCA6

;; Where in an escape sequence the screen output is.
;; Also: ESCCNT (MSXTDB)
EscapeState = $FCA7

;; Not 0 while the editor inserts.
;; Also: INSFLG (MSXTDB)
InsertMode = $FCA8

;; Not 0 to show the cursor all the time.
;; Also: CSRSW (MSXTDB)
CursorShown = $FCA9

;; 0 for a block cursor, else an underline.
;; Also: CSTYLE (MSXTDB)
CursorStyle = $FCAA

;; Not 0 while CAPS LOCK is on.
;; Also: CAPST (MSXTDB)
CapsLock = $FCAB

;; The accent typed before a letter, 1 to 4, or 0.
;; Also: KANAST (MSXTDB)
DeadKey = $FCAC

;; Which layout a Japanese keyboard has.
;; Also: KANAMD (MSXTDB)
KeyboardLayout = $FCAD

;; Set to 0 when a file's error ends the loading of a program; this ROM never reads it.
;; Also: FLBMEM (MSXTDB)
ProgramLoadFlag = $FCAE

;; The screen's mode: 0 to 3 in the first MSXs, and 0 to 8 in an MSX2 and after. Screens 10 to 12 of an MSX2+ are 8 here
;; too.
;; Also: SCRMOD (MSXTDB)
ScreenMode = $FCAF

;; The last text mode, 0 or 1.
;; Also: OLDSCR (MSXTDB)
TextMode = $FCB0

;; A character returned to the cassette's file, or 0.
;; Also: CASPRV (MSXTDB)
CassetteReturned = $FCB1

;; What the turbo R keeps of <PauseControl>, in the place of <CassetteReturned>, which a machine without a cassette
;; doesn't need: bit 7 for the R800's light.
PauseSettings = $FCB1

;; The color of the border `PAINT` stops at.
;; Also: BRDATR (MSXTDB)
PaintBorder = $FCB2

;; A position's X.
;; Also: GXPOS (MSXTDB)
GraphicX = $FCB3

;; A position's Y.
;; Also: GYPOS (MSXTDB)
GraphicY = $FCB5

;; The last point's X.
;; Also: GRPACX (MSXTDB)
GraphicCursorX = $FCB7

;; The last point's Y.
;; Also: GRPACY (MSXTDB)
GraphicCursorY = $FCB9

;; DRAW's N in bit 6 and B in bit 7.
;; Also: DRWFLG (MSXTDB)
DrawFlags = $FCBB

;; DRAW's scale, in quarters, or 0 for none.
;; Also: DRWSCL (MSXTDB)
DrawScale = $FCBC

;; DRAW's angle, 0 to 3.
;; Also: DRWANG (MSXTDB)
DrawAngle = $FCBD

;; Whether `BLOAD` runs what it loads.
;; Also: RUNBNF (MSXTDB)
BinaryRun = $FCBE

;; The entry address of `BLOAD` and `BSAVE`.
;; Also: SAVENT (MSXTDB)
SaveEntry = $FCBF

;; For each primary slot, $80 if it is expanded.
;; Also: EXPTBL (MSXTDB)
ExpandedSlots = $FCC1

;; For each expanded slot, what its secondary slot register holds.
;; Also: SLTTBL (MSXTDB)
SecondarySlots = $FCC5

;; For each page of each slot, what a cartridge there has: bit 5 statements, bit 6 a device, bit 7 a BASIC program.
;; Also: SLTATR (MSXTDB)
SlotAttributes = $FCC9

;; Two bytes for each page of each slot, for its cartridge.
;; Also: SLTWRK (MSXTDB)
SlotWork = $FD09

;; The name of a cartridge's statement or device.
;; Also: PROCNM (MSXTDB)
StatementName = $FD89

;; Which of a cartridge's devices is meant.
;; Also: DEVICE (MSXTDB)
DeviceId = $FD99

;; Called at the start of every interrupt.
;; Also: H_KEYI (MSXTDB)
HookInterrupt = $FD9A

;; Called in every interrupt of the video chip.
;; Also: H_TIMI (MSXTDB)
HookTimer = $FD9F

;; Called before a character goes to the screen.
;; Also: H_CHPU (MSXTDB)
HookCharacterOut = $FDA4

;; Called before the cursor is shown.
;; Also: H_DSPC (MSXTDB)
HookShowCursor = $FDA9

;; Called before the cursor is taken away.
;; Also: H_ERAC (MSXTDB)
HookHideCursor = $FDAE

;; Called before the function keys are shown.
;; Also: H_DSPF (MSXTDB)
HookShowFunctionKeys = $FDB3

;; Called before the function keys are taken away.
;; Also: H_ERAF (MSXTDB)
HookHideFunctionKeys = $FDB8

;; Called before the screen goes back to text.
;; Also: H_TOTE (MSXTDB)
HookTextScreen = $FDBD

;; Called before a key is waited for.
;; Also: H_CHGE (MSXTDB)
HookCharacterIn = $FDC2

;; Called before the font goes to video RAM.
;; Also: H_INIP (MSXTDB)
HookLoadFont = $FDC7

;; Called for each key that goes down, with its number in A.
;; Also: H_KEYC (MSXTDB)
HookKeyDown = $FDCC

;; Called for a key that `PlainKey` takes.
;; Also: H_KYEA (MSXTDB)
HookKeyEasy = $FDD1

;; Called by the non-maskable interrupt.
;; Also: H_NMI (MSX2TH)
HookNmi = $FDD6

;; Called before a program line is typed.
;; Also: H_PINL (MSXTDB)
HookProgramLine = $FDDB

;; Called before a line is typed after a question mark.
;; Also: H_QINL (MSXTDB)
HookQuestionLine = $FDE0

;; Called before a line is typed.
;; Also: H_INLI (MSXTDB)
HookInputLine = $FDE5

;; Called for `ON` without ERROR, before the word after it is looked at.
;; Also: H_ONGO (MSXTDB)
HookOnEvent = $FDEA

;; Called by `DSKO$`.
;; Also: H_DSKO (MSXTDB)
HookDskoStatement = $FDEF

;; Called by SET.
;; Also: H_SETS (MSXTDB)
HookSetStatement = $FDF4

;; Called by NAME.
;; Also: H_NAME (MSXTDB)
HookNameStatement = $FDF9

;; Called by KILL.
;; Also: H_KILL (MSXTDB)
HookKillStatement = $FDFE

;; Called by IPL.
;; Also: H_IPL (MSXTDB)
HookIplStatement = $FE03

;; Called by COPY.
;; Also: H_COPY (MSXTDB)
HookCopyStatement = $FE08

;; Called by CMD.
;; Also: H_CMD (MSXTDB)
HookCmdStatement = $FE0D

;; Called by DSKF.
;; Also: H_DSKF (MSXTDB)
HookDskfFunction = $FE12

;; Called by `DSKI$`.
;; Also: H_DSKI (MSXTDB)
HookDskiFunction = $FE17

;; Called by `ATTR$`.
;; Also: H_ATTR (MSXTDB)
HookAttrFunction = $FE1C

;; Called by LSET.
;; Also: H_LSET (MSXTDB)
HookLsetStatement = $FE21

;; Called by RSET.
;; Also: H_RSET (MSXTDB)
HookRsetStatement = $FE26

;; Called by FIELD.
;; Also: H_FIEL (MSXTDB)
HookFieldStatement = $FE2B

;; Called by `MKI$`.
;; Also: H_MKI (MSXTDB)
HookMkiFunction = $FE30

;; Called by `MKS$`.
;; Also: H_MKS (MSXTDB)
HookMksFunction = $FE35

;; Called by `MKD$`.
;; Also: H_MKD (MSXTDB)
HookMkdFunction = $FE3A

;; Called by CVI.
;; Also: H_CVI (MSXTDB)
HookCviFunction = $FE3F

;; Called by CVS.
;; Also: H_CVS (MSXTDB)
HookCvsFunction = $FE44

;; Called by CVD.
;; Also: H_CVD (MSXTDB)
HookCvdFunction = $FE49

;; Called when a disk's file is taken for use.
;; Also: H_GETP (MSXTDB)
HookFileBlock = $FE4E

;; Called when output is sent to a file.
;; Also: H_SETF (MSXTDB)
HookSelectFile = $FE53

;; Called when OPEN has read its file's number.
;; Also: H_NOFO (MSXTDB)
HookOpenNumber = $FE58

;; Called when a file is opened.
;; Also: H_NULO (MSXTDB)
HookOpenFile = $FE5D

;; Called when a disk's file is closed.
;; Also: H_NTFL (MSXTDB)
HookCloseFile = $FE62

;; Called by MERGE and LOAD.
;; Also: H_MERG (MSXTDB)
HookMergeStatement = $FE67

;; Called by SAVE.
;; Also: H_SAVE (MSXTDB)
HookSaveStatement = $FE6C

;; Called when a program is saved as tokens.
;; Also: H_BINS (MSXTDB)
HookSaveTokens = $FE71

;; Called when a program is loaded as tokens.
;; Also: H_BINL (MSXTDB)
HookLoadTokens = $FE76

;; Called by FILES.
;; Also: H_FILE (MSXTDB)
HookFilesStatement = $FE7B

;; Called by GET and PUT for a disk's file.
;; Also: H_DGET (MSXTDB)
HookGetStatement = $FE80

;; Called when a byte goes to a disk's file.
;; Also: H_FILO (MSXTDB)
HookFileOut = $FE85

;; Called when a byte comes from a disk's file.
;; Also: H_INDS (MSXTDB)
HookFileIn = $FE8A

;; Called to go back to the drive in use before.
;; Also: H_RSLF (MSXTDB)
HookSelectOldDrive = $FE8F

;; Called to remember the drive in use, before LOC, LOF, EOF and FPOS.
;; Also: H_SAVD (MSXTDB)
HookSaveDrive = $FE94

;; Called by LOC.
;; Also: H_LOC (MSXTDB)
HookLocFunction = $FE99

;; Called by LOF.
;; Also: H_LOF (MSXTDB)
HookLofFunction = $FE9E

;; Called by EOF.
;; Also: H_EOF (MSXTDB)
HookEofFunction = $FEA3

;; Called by FPOS.
;; Also: H_FPOS (MSXTDB)
HookFposFunction = $FEA8

;; Called when a byte read from a disk's file is given back.
;; Also: H_BAKU (MSXTDB)
HookReturnFileByte = $FEAD

;; Called when a file name is read for its device.
;; Also: H_PARD (MSXTDB)
HookDeviceName = $FEB2

;; Called when a file name has no device.
;; Also: H_NODE (MSXTDB)
HookNoDevice = $FEB7

;; Called when a device's name may be a disk's.
;; Also: H_POSD (MSXTDB)
HookPossibleDisk = $FEBC

;; For a device's name that is not one of the ROM's; nothing in this ROM calls it.
;; Also: H_DEVN (MSXTDB)
HookUnknownDevice = $FEC1

;; Called when a device's routine is called.
;; Also: H_GEND (MSXTDB)
HookDeviceCall = $FEC6

;; Called when RUN and NEW clear the variables.
;; Also: H_RUNC (MSXTDB)
HookClearForRun = $FECB

;; Called when the variables are cleared.
;; Also: H_CLEA (MSXTDB)
HookClearVariables = $FED0

;; Called when the variables' types are set to double.
;; Also: H_LOPD (MSXTDB)
HookDefaultTypes = $FED5

;; Called when the stack is reset.
;; Also: H_STKE (MSXTDB)
HookResetStack = $FEDA

;; Called when output's destination is asked for.
;; Also: H_ISFL (MSXTDB)
HookIsFileOutput = $FEDF

;; Called before a character is output.
;; Also: H_OUTD (MSXTDB)
HookOutputCharacter = $FEE4

;; Called before a new line is output.
;; Also: H_CRDO (MSXTDB)
HookNewLine = $FEE9

;; Called before a program's line is read from a file.
;; Also: H_DSKC (MSXTDB)
HookReadFileLine = $FEEE

;; Called before a line is drawn.
;; Also: H_DOGR (MSXTDB)
HookDrawLine = $FEF3

;; Called when a program ends.
;; Also: H_PRGE (MSXTDB)
HookProgramEnd = $FEF8

;; Called before an error's message.
;; Also: H_ERRP (MSXTDB)
HookShowError = $FEFD

;; Called before an error's message.
;; Also: H_ERRF (MSXTDB)
HookErrorMessage = $FF02

;; Called before the prompt.
;; Also: H_READ (MSXTDB)
HookReady = $FF07

;; Called when a line is about to be typed.
;; Also: H_MAIN (MSXTDB)
HookMainLoop = $FF0C

;; Called for a typed or loaded line made into tokens, before it is stored or runs.
;; Also: H_DIRD (MSXTDB)
HookLineEntered = $FF11

;; Called after a program line changes.
;; Also: H_FINI (MSXTDB)
HookAfterLineChange = $FF16

;; Called after the program is linked again.
;; Also: H_FINE (MSXTDB)
HookLineChanged = $FF1B

;; Called before a line is made tokens.
;; Also: H_CRUN (MSXTDB)
HookCrunch = $FF20

;; Called when the tokenizer looks a word up.
;; Also: H_CRUS (MSXTDB)
HookCrunchWord = $FF25

;; Called when the tokenizer has found a word.
;; Also: H_ISRE (MSXTDB)
HookCrunchToken = $FF2A

;; Called for a word's token, before it is looked up among those that a line number may follow.
;; Also: H_NTFN (MSXTDB)
HookCrunchLineToken = $FF2F

;; Called when no word fits.
;; Also: H_NOTR (MSXTDB)
HookCrunchName = $FF34

;; Called by FOR.
;; Also: H_SNGF (MSXTDB)
HookForStatement = $FF39

;; Called before each statement.
;; Also: H_NEWS (MSXTDB)
HookNewStatement = $FF3E

;; Called when a statement is run.
;; Also: H_GONE (MSXTDB)
HookExecute = $FF43

;; Called when the next character is read.
;; Also: H_CHRG (MSXTDB)
HookNextCharacter = $FF48

;; Called by RETURN.
;; Also: H_RETU (MSXTDB)
HookReturnStatement = $FF4D

;; Called by PRINT.
;; Also: H_PRTF (MSXTDB)
HookPrintStatement = $FF52

;; Called at a comma in `PRINT`.
;; Also: H_COMP (MSXTDB)
HookPrintComma = $FF57

;; Called when PRINT ends.
;; Also: H_FINP (MSXTDB)
HookPrintEnd = $FF5C

;; Called when INPUT's reply is wrong.
;; Also: H_TRMN (MSXTDB)
HookInputError = $FF61

;; Called before each operand of an expression.
;; Also: H_FRME (MSXTDB)
HookFormula = $FF66

;; Called after an operand.
;; Also: H_NTPL (MSXTDB)
HookFormulaOperator = $FF6B

;; Called before an operand.
;; Also: H_EVAL (MSXTDB)
HookFormulaOperand = $FF70

;; Called before a function of one value other than SGN, INT and ABS.
;; Also: H_OKNO (MSXTDB)
HookMathFunction = $FF75

;; Called before a function's routine is found in BASIC's table of them.
;; Also: H_FING (MSXTDB)
HookFunctionCall = $FF7A

;; Called when a statement starts with a function's word other than `MID$`, STRIG and INTERVAL.
;; Also: H_ISMI (MSXTDB)
HookFunctionStatement = $FF7F

;; Called by WIDTH.
;; Also: H_WIDT (MSXTDB)
HookWidthStatement = $FF84

;; Called by LIST.
;; Also: H_LIST (MSXTDB)
HookListStatement = $FF89

;; Called before a word is listed.
;; Also: H_BUFL (MSXTDB)
HookListWord = $FF8E

;; Called before a value becomes an integer.
;; Also: H_FRQI (MSXTDB)
HookToInteger = $FF93

;; Called before line numbers become addresses.
;; Also: H_SCNE (MSXTDB)
HookLinesToPointers = $FF98

;; Called before a temporary string is freed.
;; Also: H_FRET (MSXTDB)
HookFreeTemporary = $FF9D

;; Called before a variable is looked up.
;; Also: H_PTRG (MSXTDB)
HookFindVariable = $FFA2

;; Called by the entry for reading and writing disk sectors.
;; Also: H_PHYD (MSXTDB)
HookDiskSectors = $FFA7

;; Called by the entry for formatting a disk.
;; Also: H_FORM (MSXTDB)
HookFormatDisk = $FFAC

;; Called by every error.
;; Also: H_ERRO (MSXTDB)
HookError = $FFB1

;; Called before a character goes to the printer.
;; Also: H_LPTO (MSXTDB)
HookPrinterOut = $FFB6

;; Called before the printer is asked if it is ready.
;; Also: H_LPTS (MSXTDB)
HookPrinterStatus = $FFBB

;; Called by SCREEN.
;; Also: H_SCRE (MSXTDB)
HookScreenStatement = $FFC0

;; Called by PLAY.
;; Also: H_PLAY (MSXTDB)
HookPlayStatement = $FFC5

;; The entry of the extended BIOS, by which programs reach a cartridge's services, with a device in D and a function in
;; E: five bytes, as for the hooks after it.
;; Also: FCALL (MSX2TH), EXTBIO (MSXDP)
HookExtended = $FFCA

;; What the V9938's registers 8 to 23 hold.
;; Also: RG8SAV (MSX2TH)
VdpRegister8 = $FFE7

;; What the V9958's register 25 holds.
;; Also: RG25SA (MSXTRH)
VdpRegister25 = $FFFA

;; Where the turbo R's change of the processor keeps the stack pointer.
SavedProcessorStack = $FFFD

;; An expanded slot's secondary slot register, which reads back inverted.
SecondarySlotRegister = $FFFF

