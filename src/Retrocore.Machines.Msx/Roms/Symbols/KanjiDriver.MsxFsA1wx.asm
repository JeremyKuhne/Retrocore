; rom: $4000-$BFFF sha256=01f43988d825d48a46915199b6cd42ae1505bdf83d642511204c50ecdf95c741
; data: $4000-$402F
; data: $4067-$4098
; data: $41D4-$425F
; data: $4261-$4261
; data: $4264-$4264
; data: $4267-$4267
; data: $43DB-$43FD
; data: $46DC-$471B
; data: $47CF-$481F
; data: $4822-$4822
; data: $4825-$4825
; data: $4828-$4828
; data: $4943-$4943
; data: $4C65-$4C65
; data: $4DF6-$4DF7
; data: $4E04-$4E2D
; data: $5496-$552B
; data: $56B0-$576F
; data: $5A34-$5A34
; data: $5CB0-$5CB0
; data: $6D01-$6D01
; data: $6E2A-$6E2A
; data: $6E80-$6E80
; data: $6E8F-$6E8F
; data: $6ED9-$6ED9
; data: $6EE8-$6EE8
; data: $6F49-$6F49
; data: $6F80-$6F80
; data: $6FAA-$6FAA
; data: $6FB9-$6FB9
; data: $7078-$7078
; data: $70B1-$70B1
; data: $710C-$710C
; data: $710F-$710F
; data: $7112-$7112
; data: $711F-$711F
; data: $712B-$712B
; data: $71D8-$71D8
; data: $71F6-$71F6
; data: $7206-$7206
; data: $7234-$7453
; data: $78E2-$78E2
; data: $79FF-$79FF
; data: $7AB2-$7AD9
; data: $7C94-$7FFF
; data: $805E-$80F8
; data: $8622-$86C3
; data: $89B0-$8AC9
; data: $8C6E-$BFEF
; data: $BFF3-$BFFF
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
;; The names of the FS-A1WX's Kanji driver, $4000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The number of kanji found, at the start of the result.
SEARCH_FOUND = -128

;; Open the file.
CALL_OPEN = 0

;; A call of the converter: `LD HL,nn`, `RST $30`, the slot, the address and `RET`.
CONVERTER_CALL = 0

;; The mode: bits 0 to 2 are the screen's number less 1. Bit 3 is set with a kanji ROM, bit 4 with a ROM of characters
;; 12 dots wide, bit 5 on a screen for text, bit 6 for characters 12 dots wide, and bit 7 if the lines are interlaced.
DRIVER_MODE = 0

;; The Spectravideo SVI-728, for NTSC.
MODEL_SVI728 = 0

;; The address of the letters that are tried.
ROMAJI_PLACE = 0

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

;; The number of letters that are tried, and then of the kana made.
ROMAJI_COUNT = 2

;; `STOP`: it is only noted for now.
TRAP_STOPPED = 2

;; The characters left in its string.
VOICE_STRING = 2

;; The first byte of a character for the printer that waits for the second, or 0.
DRIVER_PRINTER_LEAD = 3

;; The Philips NMS 8250, an MSX2, for PAL.
MODEL_NMS8250 = 3

;; The address of the converter's work. Bit 15 is clear if the converter is the driver's own.
DRIVER_CONVERTER = 4

;; The Panasonic FS-A1WX, an MSX2+, for Japan.
MODEL_FSA1WX = 4

;; The bit of <KeyboardRow> that stops the cassette's motor.
MOTOR_BIT = 4

;; 5 times the number of the second consonant.
ROMAJI_SECOND = 4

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

;; The converter's state: bit 0 is set while it is on, bit 1 while an MSX-JE has something to do, and bit 2 if the
;; function keys were shown when it was turned on, or if it has a line of its own.
CONVERTER_STATE = 8

;; The address of the text to hand out next, or 0.
JE_RESULT = 9

;; The number of candidates in the first row, with the reading.
KANJI_IN_FIRST_ROW = 9

;; The address of the text.
ROMAJI_TEXT = 9

;; The column in the converter's line.
JE_COLUMN = 11

;; The length of a note, 1 to 64.
VOICE_LENGTH = 16

;; The kanji driver. Its function 0, in E, asks for the kanji mode with 0 in A, and 0 for the answer means characters of
;; one byte.
EXTENDED_KANJI = 17

;; The tempo, 32 to 255.
VOICE_TEMPO = 17

;; The readings until a key held down first comes again.
KEY_REPEAT_START = 20

;; The candidates: their number, a byte that isn't used, and their JIS codes.
KANJI_LIST = 34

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

;; The number of kana after the first.
SEARCH_LENGTH = 92

;; Where the kanji or the part of the dictionary to look in start.
SEARCH_START = 93

;; Where the part of the dictionary ends.
SEARCH_END = 95

;; The places of the kana after the first.
SEARCH_KEY = 97

;; 1 at the end of the part of the dictionary.
SEARCH_AT_END = 105

;; 0 if the entry has the right kana.
SEARCH_DIFFERS = 106

;; The places of an entry's kana.
SEARCH_ENTRY = 107

;; The number of an entry's kana.
SEARCH_ENTRY_LENGTH = 113

;; A program, from `CSAVE`.
TAPE_PROGRAM = 211

;; The device `CAS:`, the cassette recorder.
DEVICE_CASSETTE = 255

;; The end of the stack for calls, and the start of the MSX-JE's own memory.
JE_WORK = 351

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

.endscope


;; The BIOS's pointer to its font.
FONT_ADDRESS = $04

.scope Bios continued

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

.endscope


;; Chooses the device that ports $41 to $4F belong to, when written. When read, it gives the complement of that.
DeviceSelect = $40

.scope Bios continued

;; Turns the picture off.
;; Also: DISSCR (MSX2TH)
ScreenOff = $41

.endscope


;; A port of the device chosen.
DevicePort1 = $41

;; Chooses a block of the ROM with characters 12 dots wide.
NarrowFontBlock = $42

.scope Bios continued

;; Turns the picture on.
;; Also: ENASCR (MSX2TH)
ScreenOn = $44

;; Writes a register of the video chip.
;; Also: WRTVDP (MSX2TH)
WriteVdp = $47

.endscope


;; The high byte of the number of a character 12 dots wide.
NarrowFontHigh = $47

;; The low byte of the number of a character 12 dots wide.
NarrowFontLow = $48

;; The dots of the character 12 dots wide, one byte after the other.
NarrowFontData = $49

.scope Bios continued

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

.endscope


;; The low 6 bits of the number of a kanji of level 1, when written.
KanjiLevel1Low = $D8

;; The high 6 bits of the number of a kanji of level 1, when written, and its 32 bytes of dots, when read.
KanjiLevel1High = $D9

;; The low 6 bits of the number of a kanji of level 2, when written.
KanjiLevel2Low = $DA

.scope Bios continued

;; Reads a touch pad.
;; Also: GTPAD (MSX2TH)
TouchPad = $DB

.endscope


;; The high 6 bits of the number of a kanji of level 2, when written, and its 32 bytes of dots, when read.
KanjiLevel2High = $DB

.scope Bios continued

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

.scope Bios continued

;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $E7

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

.endscope


;; The sub-ROM's entry that changes Roman letters typed into kana, for a key.
SUB_ROM_KANA_KEY = $0139

.scope Bios continued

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

.endscope


;; Calls the MSX2's second ROM, the sub-ROM, at the address in IX.
;; Also: EXTROM (MSX2TH)
CallSubRom = $015F

.scope Bios continued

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


;; The header that the BIOS finds a ROM by, with a routine for `CALL` statements only.
CartridgeHeader = $4000

;; A mark that says there is a converter of single kanji in the ROM, with its version.
ConverterMark = $4020

;; Makes hooks call this ROM: `RST $30`, the slot, the address and `RET`, five bytes each.
;; In:    HL = a table of the hooks, each followed by its routine's address, that ends with a 0 word
;; Out:   HL = the address after the table
InstallHooks = $4030

;; Fills hooks with `RET`, so that the BIOS does its own work again. What was in a hook before <InstallHooks> is lost.
;; In:    HL = a table as for <InstallHooks>
;; Out:   HL = the address after the table
RemoveHooks = $4051

;; The hooks of the BIOS and BASIC that the driver takes over, and its routine for each.
HookTable = $4067

.scope Basic continued

;; Reports the error whose number is in E.
ReportError = $406F

.endscope


;; Finds the eight bytes of <SlotWork> that belong to the slot this ROM is in, which the driver keeps its state in
;; (<DRIVER_MODE> and what follows it).
;; Out:   IX = the first of them
;; Keeps: AF, BC, DE, HL
GetDriverWork = $4099

.scope Basic continued

;; Starts BASIC again, with `Ok`.
WarmStart = $409B

.endscope


;; Makes <HookExtended> call this ROM, and saves what was there in <SavedExtendedBios>. If there was no extended BIOS
;; yet, <HooksReady> is set, and <HookExtended> and the 14 bytes after it are filled with `RET` first.
HookExtendedBios = $40CB

;; What <HookExtended> calls. It does the driver's functions, and goes on to the extended BIOS that was there before.
;; In:    D = the device, <EXTENDED_KANJI> for the driver, E = the function, A = its parameter
;; Out:   A = as <RunDriverFunction> leaves it, or what the extended BIOS that was there before gives
ExtendedBiosHandler = $4100

;; Does a function of the kanji driver, if the call is for it. Function 0 gives the mode of the screen: 0 for ANK, and 1
;; to 4 for `KANJI0` to `KANJI3`. Function 1 sets it, once a `CALL KANJI` has been done.
;; In:    D = the device, <EXTENDED_KANJI> for the driver, E = the function, A = the mode to set, for function 1
;; Out:   A = the mode, after function 0; otherwise A is unchanged
RunDriverFunction = $4118

;; Sets the mode of the screen, as `CALL ANK` and `CALL KANJI0` to `CALL KANJI3` do.
;; In:    A = 0 for ANK, or 1 to 4 for `KANJI0` to `KANJI3`
SetModeByNumber = $4150

;; Makes <HookTimer> call <TimerHandler>, and saves what was there in <SavedTimerHook>, unless that is done already.
HookTimerInterrupt = $4159

;; Puts back what <HookTimer> had before <HookTimerInterrupt>, if the hook still calls <TimerHandler>.
UnhookTimerInterrupt = $417C

;; Runs a `CALL` statement of the driver. BASIC calls it with the statement's name in <StatementName>.
;; In:    HL = the text after the name
;; Out:   carry = clear if it was one of the driver's, HL = the text after the statement, or as it was if carry is set
StatementHandler = $41AB

;; Goes to a routine.
;; In:    DE = the routine's address
JumpToDe = $41C5

;; The statements: each one's name, a 0, and its routine's address.
StatementTable = $41D4

;; `CALL KANJI` and `CALL KANJI0` to `CALL KANJI3`: starts the kanji driver, or changes its mode. `KANJI0` has
;; characters 16 dots wide and `KANJI1` 12, and `KANJI2` and `KANJI3` are the same with an interlaced picture, which
;; shows twice as many lines.
;;
;; The first time, memory is taken for the converter of kana to kanji, the MSX-JE of a cartridge if there is one and
;; otherwise the one of this ROM. BASIC's memory gets smaller for that, so its variables are cleared, and the statement
;; ends with a line of tokens that goes on with the program.
;;
;; Entry: `KanjiStatement` for `KANJI0`; two bytes on for `KANJI1`, five for `KANJI2` and eight for `KANJI3`. Each
;;   `LD A` is the operand of an `LD BC`, which passes over it.
;; In:    HL = the text after the statement
;; Out:   HL = the same
KanjiStatement = $4260

;; Sets a kanji mode, with the driver's hooks put in place.
;; In:    A = the mode in bits 6 and 7: bit 6 for characters 12 dots wide, and bit 7 for an interlaced picture; HL =
;;   BASIC's text, for a first time
;; Out:   HL = as it was, except after a first time, which goes on with the program as `CONT` would
SetKanjiMode = $426A

;; Sets the kanji screen up: it prints a character 0, which shows nothing, so that <HookCharacterOut> comes to
;; <CharacterOutHandler>.
StartKanjiScreen = $4398

;; <SetLineLength>, except under MSX-DOS, where the line keeps its length.
SetLineLengthOutsideDos = $43A0

;; Sets <LineLength> for a kanji mode from the length of the ANK screen's line. In mode 0 it is 4/5 of <LineLength40>
;; with characters 16 dots wide and the same with 12, and in mode 1 it is <LineLength32> with 16 and 5/4 of it with 12.
;; In:    IX = the driver's work
;; Keeps: HL
SetLineLength = $43AD

;; BASIC in tokens: `:MAXFILES=0: POKE &HF6C0,0: POKE &HF6C1,0: CONT`. <SetKanjiMode> puts the number of files in it and
;; the address of the program's text, which goes where `CONT` finds it. `MAXFILES` sets BASIC's memory from the new
;; <HighMemory>, and clears the variables.
RestartLine = $43DB

;; The upper left quarter of the kanji ROM's character 128, which tells that there is one.
KanjiRomMark = $43F6

;; `CALL ANK`: turns the kanji driver off. The memory of the converter stays taken.
;; In:    HL = the text after the statement
;; Out:   HL = the same
AnkStatement = $43FE

;; Gets the length of the line that BASIC has for the current text mode.
;; Out:   A = the length, and carry = clear with zero = set in mode 0, carry = set in mode 1
GetAnkLineLength = $4453

;; What <HookWidthStatement> calls: does `WIDTH` for the kanji screen, which takes 26 characters or more, up to 32 with
;; 16 dots and 40 with 12 on an MSX, and up to 64 and 80 on an MSX2.
;; In:    A = the width, and E = the same
;; Out:   A/E = 0 if it can't be, which BASIC gives an error for; otherwise it returns past BASIC's own work
WidthHandler = $4460

;; What <HookScreenStatement> calls. If `SCREEN` has a mode, sprites come on and the picture isn't interlaced, as the
;; bits of the video chip for them are made 0.
;; In:    A = the character after `SCREEN`, and zero set if there is none
ScreenHandler = $44BC

;; Makes the bits for interlace and for two pages in turn 0 in the video chip's register 9, and the one that turns
;; sprites off in register 8. A TMS9918A has neither.
;; Keeps: AF
ResetVdpModes = $44C0

;; Writes a register of the video chip, if the computer is an MSX2 or later.
;; In:    A = the value, C = the register
WriteVdpOfMsx2 = $44D7

;; Calls a routine of the BIOS in the main ROM's slot. It gives what the routine does, with interrupts on.
;; In:    IX = the routine, and what it takes
CallMainRom = $44E1

;; Gets the slot this ROM is in, the one in page 1.
;; Out:   A = the slot, with bit 7 set and the secondary one in bits 2 and 3 if it is expanded; zero flag set if it is
;;   slot 0, not expanded
GetThisSlot = $44EA

;; Makes the routine that called a hook of the BIOS end when its hook returns. The address it goes on at becomes that of
;; a `RET`, the last instruction of <WritePrimary>.
;;
;; It must be called from the hook's routine itself, before that puts anything on the stack.
;; Keeps: AF, BC, DE, HL
ReturnPastBios = $4503

;; As <ReturnPastBios>, but goes on somewhere in the BIOS.
;; In:    DE = the address
;; Keeps: AF, BC, DE, HL
ReturnTo = $4519

;; What <HookCharacterIn> calls: waits for a key, with kana and kanji typed through a converter.
;; Out:   A = the character
CharacterInHandler = $452D

;; <ConvertKeys>, with <HookCharacterIn> closed so that it can call the BIOS's <Bios::CharacterIn>.
;; Out:   A = the character, IX = the driver's work
ReadKey = $453B

;; What <HookTextScreen> calls: goes back to the kanji text screen, unless bit 7 of <KanjiFlags> says to stay.
TextScreenHandler = $454C

;; <SetScreen>, with the mode set even if it is the same, and no character about to be printed.
;; In:    IX = the driver's work
SetScreenAgain = $4565

;; Sets the screen of the kanji driver, if the one that is set isn't that for <ScreenMode>. Text goes on SCREEN 2 on an
;; MSX; on an MSX2 it is SCREEN 5, or for a longer line SCREEN 7 with 128K of video RAM and SCREEN 6 with less. Graphics
;; keep their own mode, and get as many lines and columns of text as fit.
;;
;; The BIOS and other programs can have changed the mode, too: if the video chip has a mode of text or SCREEN 1, the
;; mode is set, with a line whose length comes from BASIC's.
;; In:    A = the character that is about to be printed, or 0, IX = the driver's work
;; Keeps: AF, BC, HL
SetScreen = $456A

.scope Basic continued

;; Goes on with the next statement of the program.
NextStatement = $4601

;; Reads the next character of a statement, without spaces.
GetNextCharacter = $4666

.endscope


;; The most characters in a line and the lines of text, for SCREEN 1 to 8 (1 isn't used) in `KANJI0` to `KANJI3`.
ScreenSizes = $46DC

.scope Basic continued

;; Puts the number from 0 to 65535 in HL in the <Accumulator>, in single precision.
FloatUnsigned = $46FF

.endscope


;; `CALL CLS`: clears the screen, as `CLS` does, but also with a kanji text screen.
;; In:    HL = the text after the statement
;; Out:   HL = the same, with a kanji text screen; the BIOS's <Bios::ClearScreen> can change it
ClsStatement = $471C

;; Prints a character on the kanji screen.
;; In:    A = the character, IX = the driver's work
;; Keeps: AF, BC, DE, HL
PrintCharacter = $4737

;; What <HookCharacterOut> calls: prints a character on the kanji screen, after setting that if need be.
;; In:    A = the character
CharacterOutHandler = $4743

;; Prints a character with the cursor taken away meanwhile, and sets <ScreenColumn>.
;; In:    A = the character, IX = the driver's work
PrintWithCursor = $4752

;; Puts a character on the screen, or does what a control character or an escape sequence says. The first byte of a
;; kanji waits in the driver's work for the second.
;; In:    A = the character, IX = the driver's work
PutCharacter = $4765

;; Looks a character up in a table and runs its routine, with HL = the cursor's row and column.
;; In:    A = the character, C = the number of entries, HL = the table less 2. An entry is a character and its routine's
;;   address.
;; Out:   A = 0 if it was found or as it was if not, zero = set if it was found, carry = clear
RunKeyed = $47B9

;; Goes to a routine.
;; In:    BC = the routine's address
JumpToBc = $47CD

;; The control characters, and what they do.
ControlTable = $47CF

;; The letters after an escape character, and what they do.
EscapeTable = $47F3

;; Says in <EscapeState> what the next character is.
;;
;; Entry: `StartEscape` after ESC x; three bytes on after ESC y, six after ESC Y and nine after ESC. Each `LD A` but the
;;   first is the operand of an `LD BC`, which passes over it.
StartEscape = $4820

;; Goes on with an escape sequence.
;; In:    A = <EscapeState>, with the sign flag set for it, C = the character, HL = the address of <EscapeState>
ContinueEscape = $482F

;; Shows the cursor while a key is waited for, if it isn't shown all the time.
;; In:    IX = the driver's work
ShowForInput = $487A

;; Shows the cursor, if it is to be shown all the time (<CursorShown>).
;; In:    IX = the driver's work
ShowCursor = $4881

;; What <HookShowCursor> calls.
ShowCursorHandler = $4888

;; Takes away the cursor that <ShowForInput> showed.
;; In:    IX = the driver's work
HideAfterInput = $4891

;; Takes the cursor away, if <ShowCursor> showed it.
;; In:    IX = the driver's work
HideCursor = $4898

;; What <HookHideCursor> calls.
HideCursorHandler = $489F

;; Inverts the dots of the cursor's place, so that the cursor comes or goes: all of the character, or the bottom of it
;; if <CursorStyle> isn't 0, and both columns of a kanji. It does nothing on a screen without a cursor (<HasCursor>).
;; In:    IX = the driver's work
ToggleCursor = $48A6

;; Asks whether the screen has a cursor: a text screen does, and one of graphics if bit 7 of <KanjiFlags> is set.
;; Out:   carry = set if it does
HasCursor = $48C6

;; <GetHalf> of the character at the cursor.
GetHalfAtCursor = $48D4

;; Finds out if a place on the screen has half of a kanji. It reads the line from its start, as the bytes of a kanji
;; can't be told apart on their own.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   A = 0 for a character of one byte, 1 for the second half of a kanji, 2 for the first
;; Keeps: DE
GetHalf = $48D7

;; Asks whether a byte is a character of its own, or the first byte of a kanji in shift JIS: $81 to $9F, or $E0 to $FC.
;; In:    A = the byte
;; Out:   carry = set if it isn't the first byte of a kanji
;; Keeps: A, BC, DE, HL
IsSingleByte = $4902

;; Asks whether a byte can't be the second byte of a kanji: that is $40 to $7E, or $80 to $FC.
;; In:    A = the byte
;; Out:   carry = set if it can't be
;; Keeps: A, BC, DE, HL
IsNotSecondByte = $4910

;; Moves the cursor one column right, unless it is in the last.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it didn't move
MoveRight = $491D

;; Moves the cursor one column left, or to the end of the line above.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   HL = the new place, zero = set if it was at the top left, and didn't move, and HL is changed
MoveLeft = $4925

;; <MoveLeft>, without a look at what is at the end of the line above.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it was at the top left, and didn't move, and HL is changed
MoveLeftOnly = $4938

;; Moves the cursor one column left, unless it is in the first.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, with H = 0 if it didn't move, and then zero = set
MoveLeftInLine = $4942

;; Moves the cursor one row up, unless it is in the first.
;; In:    H = the column, L = the row
MoveUp = $4944

;; Moves the cursor one column right, or to the start of the next line.
;; In:    H = the column, L = the row
MoveRightOrNext = $4948

;; Moves the cursor one row down, unless it is in the last. From below that, where the keys' texts are, it goes up.
;; In:    H = the column, L = the row
;; Out:   HL = the new place, zero = set if it didn't go down
MoveDown = $494E

;; Sets the cursor's place.
;; In:    H = the column, L = the row
;; Keeps: AF, BC, DE, HL
SetCursor = $4956

;; Prints spaces up to the next column where one of 8 columns starts.
;; In:    IX = the driver's work
Tab = $495E

;; Moves the cursor to the top left.
Home = $496C

;; Moves the cursor to the start of a line.
;; In:    L = the row
MoveToStart = $496E

;; Moves the cursor to the start of a line, and takes that line away.
;; In:    L = the row, IX = the driver's work
DeleteLine = $4972

;; Takes a line away: those below it move up, and the last is empty.
;; In:    L = the row, IX = the driver's work
CloseLine = $4975

;; Moves the cursor to the start of a line, and puts an empty line there.
;; In:    L = the row, IX = the driver's work
InsertLine = $49AC

;; Puts an empty line in: this one and those below it move down.
;; In:    L = the row, IX = the driver's work
OpenLine = $49AF

;; Prints $7F: moves the cursor left, and puts a space there.
;; In:    IX = the driver's work, HL = the cursor's place
Rubout = $49E6

;; Erases a line.
;; In:    L = the row, IX = the driver's work
EraseLine = $49F3

;; Erases a line from a column on.
;; In:    H = the column, L = the row, IX = the driver's work
;; Keeps: HL
EraseToEnd = $49F5

;; Puts spaces in the characters kept for a line, from a column on, and makes the line end there.
;; In:    H = the column, L = the row, IX = the driver's work
;; Keeps: HL
EraseCharacters = $49FE

;; Fills video RAM with a byte, for <EraseCharacters>, in two parts if it goes over a boundary of 256.
;; In:    HL = the address in video RAM, A = the byte, C = how many, not 0, IX = the driver's work
FillText = $4A1F

;; Fills video RAM with a byte.
;; In:    HL = the address in video RAM, E = the byte, C = how many
FillPart = $4A33

;; Goes on at the next 256 bytes of video RAM. The characters kept go around at the end of the page, as the picture
;; does.
;; In:    HL = the address in video RAM of the first part, C = the bytes in all, IX = the driver's work
;; Out:   HL = the address, C = the bytes left
NextTextPart = $4A3E

;; Erases the screen from the cursor on.
;; In:    H = the column, L = the row, IX = the driver's work
EraseBelow = $4A4F

;; Moves the cursor to the top left, and puts spaces in the characters kept of all lines.
;; In:    IX = the driver's work
HomeAndEraseCharacters = $4A5F

;; What <HookHideFunctionKeys> calls: takes the texts of the function keys off the last line.
;; Keeps: HL
HideKeysHandler = $4A73

;; Clears the kanji screen, and shows the line of the converter and the function keys' texts again.
;; In:    IX = the driver's work
ClearKanjiScreen = $4A87

;; Shows the texts of the function keys, if they are to be shown.
ShowKeysAgain = $4A90

;; What <HookShowFunctionKeys> calls.
ShowKeysHandler = $4A97

;; Shows the texts of five function keys on the last line, unless the converter's line is there. Kanji in them are shown
;; as such.
;; Out:   IX = the driver's work
ShowKeys = $4A9B

;; Draws a space, and moves on.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   H = the next column
;; Keeps: BC, DE, L
DrawSpace = $4B44

;; Draws a character or half of a kanji, without keeping it, and moves on.
;; In:    A = the character, H = the column, L = the row, IX = the driver's work
;; Out:   H = the next column
;; Keeps: BC, DE, L
DrawAndMove = $4B46

;; Copies the first 40 characters kept for a line, or fewer if it is shorter, to <LineWork>.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
ReadFirstHalf = $4B4E

;; Copies the rest of the characters kept for a line to <LineWork>, if it is longer than 40.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
ReadSecondHalf = $4B5C

;; Copies characters kept for the screen to <LineWork>.
;; In:    H = the column, L = the row, A = how many, IX = the driver's work
ReadText = $4B6C

;; Copies video RAM to memory.
;; In:    HL = the address in video RAM, DE = the memory, C = how many
;; Out:   DE = the memory after it
ReadPart = $4B8F

;; Puts what <ReadFirstHalf> read in a line.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
WriteFirstHalf = $4B9D

;; Puts what <ReadSecondHalf> read in a line.
;; In:    L = the row, IX = the driver's work
;; Keeps: HL
WriteSecondHalf = $4BAB

;; Copies <LineWork> to the characters kept for the screen.
;; In:    H = the column, L = the row, A = how many, IX = the driver's work
WriteText = $4BBB

;; Copies memory to video RAM.
;; In:    HL = the address in video RAM, DE = the memory, C = how many
;; Out:   DE = the memory after it
WritePart = $4BE0

;; Gets the address in video RAM where a character of the screen is kept, in lines of 40, or of 80 in SCREEN 6 and 7 and
;; 16 in SCREEN 3. They are after the picture: at $1E20 in SCREEN 2, $0B00 in SCREEN 3, $6A00 in SCREEN 5 and 6, and
;; $D400 in SCREEN 7 and 8. In SCREEN 4 the first three lines are at $1B00, and the others in their place after $1E08.
;;
;; From SCREEN 5 on the picture moves by the video chip's register 23, so they move along.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   HL = the address, DE = the column from 0
;; Keeps: BC
GetTextAddress = $4BEE

;; Gets what <LineEnds> says of a line.
;; In:    L = the row
;; Out:   zero = set if the line goes on in the next, DE = the address of its byte
;; Keeps: BC, HL
GetLineEnd = $4C59

.scope Basic continued

;; Works out an expression.
EvaluateExpression = $4C64

.endscope


;; Marks in <LineEnds> that a line ends there.
;; In:    L = the row
;; Keeps: BC, HL
MarkLineEnd = $4C65

;; Marks in <LineEnds> that a line goes on in the next.
;; In:    L = the row
;; Keeps: BC, HL
MarkLineGoesOn = $4C66

;; Puts a line's byte in <LineEnds>.
;; In:    A = the byte, L = the row
;; Keeps: AF, BC, HL
PutLineEnd = $4C67

;; Gets the number of lines, without the one of the function keys' texts.
;; Out:   A = the lines
;; Keeps: BC, DE, HL
GetRows = $4C6E

;; Reads a character kept for the screen. After it, the video chip is ready to read the next.
;; In:    H = the column, L = the row, IX = the driver's work
;; Out:   A/C = the character
;; Keeps: DE, HL
ReadCharacter = $4C78

;; Keeps a character for the screen, and draws it. A kanji is drawn with its second half.
;; In:    C = the character, H = the column, L = the row, IX = the driver's work
;; Keeps: DE, HL
DrawCharacter = $4C93

;; Gets the video chip of an MSX2 ready to read video RAM.
;; In:    HL = the address, in the first 64K
;; Out:   C = the port to read at
;; Keeps: B, DE, L
StartVramRead = $4CB1

;; Gets the video chip of an MSX2 ready to write to video RAM.
;; In:    HL = the address, in the first 64K
;; Out:   C = the port to write at
;; Keeps: B, DE, L
StartVramWrite = $4CBA

;; What <HookProgramLine> calls: reads a line that BASIC's program or its command is typed in. It gives what <EditLine>
;; does.
ProgramLineHandler = $4CD6

;; What <HookInputLine> calls: reads a line that starts at the cursor. It gives what <EditLine> does.
InputLineHandler = $4CEC

;; Lets a line be edited until RETURN, CTRL+STOP or CTRL+C.
;; In:    IX = the driver's work
;; Out:   HL = <LineBufferComma>, one before the line, which ends with a 0, carry = set if it was stopped and no program
;;   takes care of that
EditLine = $4D02

;; <ReadKey>, with <ScreenMode> 0 for it.
;; Out:   A = the character
ReadKeyInEditor = $4D1E

;; Puts a character that was typed on the screen, at the cursor or in between, and reads the rest if it begins a kanji.
;; What is left of a kanji that was there becomes a space.
;; In:    A = the character, IX = the driver's work
TypeCharacter = $4D31

;; Puts a kanji on the screen. If the cursor is at the second half of another, its first half becomes a space.
;; In:    D/E = the bytes of the kanji, IX = the driver's work
OverwriteWithTwo = $4DB9

;; Makes the cursor a block, as it is when characters aren't inserted.
;;
;; Entry: one byte before it, for a cursor that is a line at the bottom
;; In:    IX = the driver's work
SetCursorStyle = $4DF8

;; The keys that the editor does something for, and its routine for each.
EditorKeys = $4E04

;; RETURN: copies the line from the screen to <LineBuffer>, without the spaces at its end, and ends <EditLine>. A
;; character below a space is taken as $40 more.
;; In:    HL = the cursor's place, IX = the driver's work
ReturnKey = $4E2E

;; Moves the cursor with an escape sequence.
;; In:    H = the column, L = the row, IX = the driver's work
MoveByEscape = $4E93

.scope Basic continued

;; Gets the value of the variable whose name is at HL into the <Accumulator>.
LoadVariable = $4E9B

.endscope


;; CTRL+C, which CTRL+STOP gives as well: ends <EditLine> with an empty line.
;; In:    HL = the cursor's place, IX = the driver's work
BreakKey = $4EAA

;; Asks whether a program runs that has `ON STOP GOSUB`.
;; Out:   carry = set if so
IsStopTrapped = $4ECA

;; INS: starts or ends inserting. The cursor is a line at the bottom meanwhile.
;; In:    IX = the driver's work
InsertKey = $4EDE

;; Makes room for a kanji at the cursor. In the last column that takes three spaces, as the kanji goes to the next line.
;; In:    IX = the driver's work
InsertTwo = $4EEB

;; Makes room for a character at the cursor. What follows moves on, to more lines if need be.
;;
;; Characters go through a queue of 32 bytes at <InsertQueue>: each is put in, and the one that comes out goes in its
;; place.
;; In:    IX = the driver's work
InsertOne = $4F04

;; Empties the queue of <InsertOne>. Its two places are in <LineBuffer>.
ClearInsertQueue = $4F8B

;; Puts a character in the queue of <InsertOne>, unless it is $FF.
;; In:    C = the character
;; Keeps: BC, DE, HL
PutInInsertQueue = $4F95

;; Takes a character from the queue of <InsertOne>.
;; Out:   C = the character
;; Keeps: AF, B, DE, HL
TakeFromInsertQueue = $4FA7

;; Reads the next character of the queue of <InsertOne>, and leaves it there.
;; Out:   C = the character
;; Keeps: AF, B, DE, HL
PeekInsertQueue = $4FB8

;; BS: takes the character before the cursor away. In the first column that is the last one of the line above, if that
;; goes on in this one, and otherwise the one at the cursor.
;; In:    IX = the driver's work
BackspaceKey = $4FBF

;; DEL: takes the character at the cursor away.
;;
;; The rest of the line moves left, and then as many characters from the next line that this one goes on in come up as
;; there is room for, and so on.
;; In:    IX = the driver's work
DeleteKey = $4FEC

;; CTRL+U: erases the line.
;; In:    HL = the cursor's place, IX = the driver's work
EraseLineKey = $50BB

;; CTRL+E: erases the line from the cursor on.
;; In:    IX = the driver's work
EraseToEndKey = $50C6

;; CTRL+N: moves the cursor after the last character of the line.
;; In:    IX = the driver's work
LineEndKey = $50EF

;; CTRL+F: moves the cursor to the next word.
;; In:    IX = the driver's work
NextWordKey = $5110

;; CTRL+B: moves the cursor to the word before.
;; In:    IX = the driver's work
LastWordKey = $5126

;; Moves the cursor right by a character, and looks at what is there. It gives what <StepLeft> does, with zero set at
;; the bottom right.
;; In:    IX = the driver's work
StepRight = $513C

;; Moves the cursor left by a character, and looks at what is there.
;; In:    IX = the driver's work
;; Out:   zero = set if the cursor is at the top left; otherwise carry = set if it is at a letter, a digit, a kana or a
;;   kanji
StepLeft = $5156

.scope Basic continued

;; Converts the <Accumulator> to a type.
ConvertToType = $517A

.endscope


;; Finds where the line that the cursor is in starts.
;; In:    L = the row
;; Out:   HL = the column and row of the start: <InputStart> if that is in the line's first row
FindLineStart = $5198

;; Cursor left.
;; In:    HL = the cursor's place, IX = the driver's work
LeftKey = $51AC

;; Cursor down.
;; In:    HL = the cursor's place, IX = the driver's work
DownKey = $51B5

;; Moves the cursor down. With SHIFT, on the last line, it lists the program's next line instead (<CanList>).
;; In:    HL = the cursor's place, IX = the driver's work
MoveDownOrList = $51BE

.scope Basic continued

;; Works out an expression from 0 to 255.
EvaluateByte = $521C

.endscope


;; Prints the line that <ListLine> made.
;; In:    IX = the driver's work
PrintListedLine = $522C

;; Prints characters up to a 0.
;; In:    HL = the text, IX = the driver's work
PrintText = $5235

;; Cursor up.
;; In:    HL = the cursor's place, IX = the driver's work
UpKey = $5240

;; Moves the cursor up. With SHIFT, on the first line, it lists the line of the program before instead (<CanList>).
;; In:    HL = the cursor's place, IX = the driver's work
MoveUpOrList = $5249

.scope Basic continued

;; Makes a program line into text in <LineBuffer>.
ExpandLine = $5284

.endscope


;; Makes a line of BASIC's program text: its number and a space in <SwapValue>, and the rest in <LineBuffer>.
;; In:    HL = the line's number in the program
;; Out:   B = the rows that it takes on the screen
;; Keeps: IX
ListLine = $52BC

;; Reads the line number at the start of a line on the screen.
;; In:    L = the row, IX = the driver's work
;; Out:   carry = set if there is one, and DE = the number
ReadLineNumber = $52EF

;; Writes a number in decimal in <SwapValue>, with a space and a 0 after it.
;; In:    HL = the number
MakeLineNumber = $532A

;; Writes a digit of a number, unless it is a 0 at the start.
;; In:    A = 0 if there was no digit yet, HL = the number, or what is left of it, BC = -10000, -1000, -100 or -10; DE =
;;   where the digit goes
;; Out:   A = 0 if there is still none, HL = what is left, DE = the next place
MakeDigit = $5352

;; Asks whether the cursor keys list the program: bit 6 of <KanjiFlags> must be set, BASIC's own line be typed, and
;; SHIFT be down.
;; Out:   carry = set if so
CanList = $5366

;; What <HookTimer> calls at each interrupt of the video chip: scans the keyboard, if the driver is on, and goes on with
;; the handler that was there before, if there was one. AF stays if there was none.
;; In:    A = the video chip's status
TimerHandler = $5377

;; Reads the joystick's buttons, the space bar and the keyboard at every second interrupt, and types what is pressed.
ScanKeys = $539B

;; Reads the keyboard, and types the keys that went down.
;; Out:   zero = set if <KeyBuffer> is empty
ScanMatrix = $5421

.scope Basic continued

;; Works out an expression for an address, -32768 to 65535.
EvaluateAddress = $542F

;; Converts the <Accumulator> to an address in DE, -32768 to 65535.
AccumulatorToAddress = $5432

.endscope


;; Types the keys of a row that went down.
;; In:    A = a bit for each key that did, B = the rows left, with this one
;; Keeps: BC, DE, HL
TypeRow = $5479

;; How the keys are typed: each entry is the key's number that it ends before, and a routine.
KeyRoutines = $5496

;; What 0 to 9 type with SHIFT. $FF is nothing.
ShiftedDigits = $54BA

;; What makes the letters with CTRL and SHIFT, CTRL, SHIFT and neither.
LetterRoutines = $54C4

;; The tables of the signs with CTRL and SHIFT, CTRL, SHIFT and neither. They start at key number 10.
SignTables = $54CC

;; What the twelve keys for signs type, from number 10 on: alone, with SHIFT, with CTRL, and with both. $FF is nothing.
;;
;; Then come the keys from number $30 on, for which this counts as a table from number 0.
PlainSigns = $54D4

;; What the keys from number $30 on type; 0 is nothing.
OtherKeys = $5504

;; Types a key.
;; In:    C = its number, from 0: 8 times its row in the matrix, and its column
TypeKey = $552C

;; 0 to 9.
;; In:    A/C = the key's number
TypeDigit = $5556

;; A to Z.
;; In:    C = the key's number
TypeLetter = $556D

;; The keys for signs.
;; In:    C = the key's number
TypeSign = $5590

;; F1 to F10: types the key's text, or does what `ON KEY GOSUB` says.
;; In:    C = the key's number
TypeFunctionKey = $55AA

;; <PutKey>, which knows by its return address that the character comes from a function key.
;; In:    A = the character
PutOfFunctionKey = $55EF

;; Notes that an event happened, for a trap that is on, as the BIOS does.
;; In:    HL = the trap
RaiseEvent = $5601

;; HOME, or CLS with SHIFT.
TypeHome = $5616

;; The keys that type the same with SHIFT.
;; In:    A = the key's number
TypeOther = $5620

;; CAPS: turns capitals on or off, and the key's light.
CapsKey = $562F

;; STOP, or CTRL+STOP, which is typed as CTRL+C as well.
StopKey = $563F

;; Puts a character that was typed in the buffer.
;; In:    A = the character
;; Keeps: DE
PutKey = $564E

;; Makes a key's click, once for each scan.
ClickKey = $565C

;; Types a kana. With CAPS on it is katakana, and otherwise hiragana.
;; In:    C = the key's number, below $30
TypeKana = $567B

;; The kana that the keys type, from number 0 on, with the keyboard in the order of the syllables, a, i, u, e, o.
KanaKeys = $56B0

;; The same with SHIFT.
KanaKeysShifted = $56E0

;; The kana that the keys type, from number 0 on, in the order of Japan's standard for keyboards, JIS.
JisKanaKeys = $5710

;; The same with SHIFT.
JisKanaKeysShifted = $5740

;; Reads the keys' row that has the space bar.
;; Out:   A = the row, with bit 0 clear if the space bar is down; interrupts are on
ReadSpaceBar = $5770

;; The kana key: turns kana on or off, and its light. With SHIFT, on an MSX2, the letters make kana from Roman letters.
KanaKey = $577D

;; Reads a joystick.
;; In:    A = 0 for the first, 1 for the second
;; Out:   A = its lines, 0 for those that are on; interrupts are on
ReadJoystick = $57BE

;; Puts a character in the buffer, or what it makes of it: with Roman letters for kana on, the sub-ROM turns letters
;; into kana, and half-width hiragana become the full characters.
;; In:    A = the character; zero set for one of a function key's text
AddKey = $57DC

;; Puts a character in the buffer, a half-width hiragana as shift JIS, unless a converter reads the keys.
;; In:    A = the character
AddConverted = $582B

;; Puts a character in the buffer, a half-width hiragana as shift JIS.
;; In:    A = the character
AddFullWidth = $5832

;; Puts a byte in the buffer, unless it is full.
;; In:    A = the byte
;; Keeps: BC, DE
AddByte = $5841

;; Goes to the next byte of <KeyBuffer>, or from its end to its start.
;; In:    HL = the address
;; Out:   HL = the next
;; Keeps: BC, DE
NextKeyPlace = $5851

;; Draws a character of one byte. The first byte of a kanji is kept, and the kanji is drawn when its second byte comes,
;; from the column before on.
;; In:    C = the byte, H = the column, L = the row, IX = the driver's work
;; Keeps: AF, BC, DE, HL
DrawHalf = $585A

;; <DrawHalf>, without saving registers.
;; In:    C = the byte, H = the column, L = the row, IX = the driver's work
DrawByte = $5866

;; Asks whether the screen is SCREEN 10, where the high four bits of a byte are a color, if bit 3 is set.
;; Out:   zero = set if so
IsScreen10 = $5881

;; Lets the rest of the routine that calls this draw. In SCREEN 10 it calls that rest itself, with the colors in the
;; high bits: twice for a plain drawing, first to keep only the low bits of what is there and then to add the color. In
;; another screen it just returns.
;;
;; It may be called only when nothing else is on the stack.
;; In:    BC/HL = what the rest takes
DrawInColors = $5895

;; Goes to a routine.
;; In:    IY = the routine
JumpToIy = $58F0

;; Draws a character of one byte.
;; In:    C = the character, or $FF for an empty place, H = the column of the screen's 8 or 6 dots, L = the row; IX =
;;   the driver's work
DrawSingle = $58F2

;; Draws the block of a character of one byte, from <BlockX> and the other variables.
;; In:    DE = the dots of its first line
SendSingle = $59FF

;; Sends the dots of half of the lines of a character of one byte.
;; In:    HL = the dots, B = how many are left of the first line, C = the port, D/E = the colors behind the character
;;   and of it
;; Out:   HL = the address after them
SendHalf = $5A5D

;; Draws a kanji.
;; In:    B/C = its bytes, in shift JIS, H = the column of its second half, L = the row, IX = the driver's work
DrawKanji = $5A7F

;; Draws the block of a kanji, from <BlockX> and the other variables.
;; In:    DE = the dots of its first line
SendKanji = $5C7B

;; Sends the dots of half of the lines of a kanji.
;; In:    HL = the dots, B = how many are left of the first byte, C = the port, D/E = the colors behind the character
;;   and of it
;; Out:   HL = 8 bytes further, which is 8 before the lower half
SendKanjiHalf = $5CD9

;; Inverts the place of the cursor.
;; In:    H = the column, L = the row, E = 0 for a character, with bit 0 set for the bottom of it and bit 1 for two
;;   columns, IX = the driver's work
;; Keeps: HL
InvertCursor = $5D13

;; <InvertCursor>, without saving HL. It takes what <InvertCursor> does.
InvertPlace = $5D19

;; Inverts the block of <BlockX> and what follows it: a command (LMMV) that does an exclusive or with a color.
;; In:    BlockX/BlockY/BlockWidth/BlockHeight = the block
InvertBlock = $5DCD

;; Moves lines of text up by one, in the picture, over the line above them.
;; In:    L = the line that goes away, A = the lines below it to move, IX = the driver's work
;; Keeps: AF, HL
ScrollUp = $5E13

;; <ScrollUp>, without saving registers.
;; In:    L = the line that goes away, A = the lines below it to move, IX = the driver's work
MoveLinesUp = $5E1B

;; <MoveLinesUp> for SCREEN 5 to 8. If the top line of a text screen goes away, register 23 does it.
;; In:    L = the line that goes away, D = the lines below it to move, IX = the driver's work
MoveUpBitmap = $5E2C

;; Clears the line of text that comes into view, and what is below it, and moves the picture up by 16 lines.
;; In:    IX = the driver's work
AdvancePicture = $5E76

;; Changes the line that the picture starts at, in register 23, after the last command has ended.
;; In:    C = what to add, modulo 256
MovePicture = $5E7B

.scope Basic continued

;; Finds a variable, and makes it if it is new.
FindVariable = $5EA4

.endscope


;; Copies lines of text up by one.
;; In:    L = the number of the line they start at, less 1, D = how many, not 0, IX = the driver's work
CopyTextUp = $5EB4

;; <CopyLines> in the first page and in the next.
;; In:    HL = the line, E = how far to copy, A = how many
CopyLinesInBothPages = $5ECB

;; Copies lines of dots from the first to the last, in parts where a page ends.
;; In:    HL = the line, with the page in H, E = how far to copy, modulo 256, A = how many lines, not 0
CopyLines = $5ED6

;; Has the video chip copy whole lines of dots (YMMM), the first one first.
;; In:    HL = the line in the page, with register 23 added and the page in H, DE = the line to copy to, likewise, A =
;;   how many
SendCopy = $5EFD

;; Clears the 16 lines after the text and 4 more after a screen of 13 lines, where the picture will end.
;; In:    IX = the driver's work
ClearNextLine = $5F2D

;; Clears the 16 lines before the picture, which are the last of the page.
;; In:    IX = the driver's work
ClearLastLine = $5F42

;; <ClearLines> in the first page and in the next.
;; In:    HL = the line, A = how many, IX = the driver's work
ClearLinesInBothPages = $5F49

;; Clears whole lines of dots.
;; In:    HL = the line, with the page in H, A = how many, IX = the driver's work
ClearLines = $5F52

;; Counts the lines at the bottom that don't scroll: the function keys' texts and the converter's line.
;; Out:   L = the lines of text that scroll, D = the lines that stay
GetLinesThatStay = $5F68

;; Moves lines of text down by one, in the picture, over the line below them.
;; In:    L = the last line, which goes away, A = the lines above it to move, IX = the driver's work
;; Keeps: AF, HL
ScrollDown = $5F78

;; <ScrollDown>, without saving registers.
;; In:    L = the last line, which goes away, A = the lines above it to move, IX = the driver's work
MoveDownLines = $5F80

;; <MoveDownLines> for SCREEN 5 to 8. If all lines of a text screen move, register 23 does it.
;; In:    L = the last line, which goes away, D = the lines above it to move, IX = the driver's work
MoveDownBitmap = $5F91

;; Copies lines of text down by one.
;; In:    L = the number of the last line, D = how many, that end with the line before it, IX = the driver's work
CopyTextDown = $6004

;; Copies lines of dots from the last to the first, in parts where a page ends.
;; In:    HL = the last line, with the page in H, E = how far to copy, modulo 256, A = how many lines, not 0
CopyLinesBackward = $6029

;; Has the video chip copy whole lines of dots (YMMM), the last one first.
;; In:    HL = the last line in the page, with register 23 added and the page in H, DE = the line to copy to, likewise,
;;   A = how many
SendCopyBackward = $604F

;; Erases the picture of a line of text, from a column to the right edge.
;; In:    H = the column, L = the row, IX = the driver's work
EraseToEdge = $6081

;; <EraseToEdge> for SCREEN 5 to 8.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
EraseToEdgeOfBitmap = $6096

;; Erases columns of a line of text.
;; In:    H = the column of the screen, L = the row, A = 1 or 2 columns, or carry set for all to the right edge; IX =
;;   the driver's work
EraseColumns = $609A

;; <FillBlock>, for 8 lines. It takes what <FillBlock> does, but for the number of lines.
Fill8Lines = $60F0

;; Fills a block of dots with the color behind the characters, in two parts if it goes over the end of the page.
;; In:    HL = the line, with the page in H, DE = the first dot, BC = the width, A = how many lines, not 0, IX = the
;;   driver's work
FillBlock = $60F2

;; Has the video chip fill a block of dots, by bytes (HMMV) if it consists of whole ones, and otherwise by dots (LMMV).
;; In:    HL = the line in the page, with the page in H, DE = the first dot, BC = the width, A = the lines, as a
;;   negative number, IX = the driver's work
SendFill = $610B

;; Gets a byte of dots in the color behind the characters.
;; In:    IX = the driver's work
;; Out:   A = the byte
;; Keeps: C, DE, HL
GetBackgroundByte = $6173

;; Fills the screen with the color behind the characters.
;; In:    IX = the driver's work
ClearPicture = $618C

;; <ClearPicture> for a page of SCREEN 5 to 8: 256 lines for text, and 212 for graphics.
;; In:    H = 0 for the active page, 1 for the next, IX = the driver's work
ClearPage = $61A2

;; <SendCommand> with register 36, which is followed by those of a block's place and size.
;; Out:   C = the video chip's port for registers, <VdpControl>
StartBlockCommand = $61DF

;; Has the video chip take its registers from one on in turn, at the port two after <VdpControl>, and waits until the
;; last command has ended.
;; In:    A = the register
;; Out:   C = the port <VdpControl>
SendCommand = $61E1

;; Waits until the video chip's command has ended.
;; Out:   C = the port <VdpControl>
;; Keeps: B, DE, HL
WaitForCommand = $61F0

;; Turns a kanji in shift JIS into its row and place in JIS.
;; In:    B/C = the first and second byte
;; Out:   A = the row, from 1, C = the place in it, 1 to 94
;; Keeps: DE, HL
GetRowAndPlace = $620D

;; <Squeeze> for all of a kanji.
SqueezeKanji = $622C

;; Makes dots of a character 8 wide fit in 6, in <GlyphBuffer>.
;; In:    B = the bytes
Squeeze = $622E

;; Reads a character from the ROM of characters 12 dots wide. <GlyphBuffer> gets it.
;; In:    HL = its number: a character of a single byte's code; for a kanji the first byte in shift JIS less $80 or $C0,
;;   plus $0D, in H, and the second byte less $40 in L
ReadNarrowCharacter = $6240

;; Reads the 18 bytes of a character: 12 lines of 12 dots. Two empty lines go above them, and two below. <GlyphBuffer>
;; gets it.
;; In:    HL = the character's number
ReadNarrowDots = $6265

;; Reads 6 lines of 12 dots, two lines in three bytes.
;; In:    IY = where the left halves go; the right ones go 8 bytes on
ReadSixLines = $6285

;; Makes the dots of two hexadecimal digits, side by side, for half of a kanji that there is no ROM for.
;; In:    A = the byte, less $20, DE = where the 16 bytes go
;; Out:   DE = the address after them
MakeCodeDigits = $62BC

;; Makes the dots of a hexadecimal digit.
;; In:    A = the digit in bits 0 to 3, DE = where the 8 bytes go
;; Out:   DE = the address after them
DrawDigit = $62C7

;; Makes the left half of <GlyphBuffer> of a character of the BIOS's font, each line of it twice.
;; In:    C = the character
;; Keeps: HL
MakeCharacter = $62D8

;; <MakeCharacter> for either half.
;; In:    C = the character, DE = <GlyphBuffer>, or 8 after it for the right half
;; Keeps: HL
MakeCharacterAt = $62DB

;; Gets where a character of the BIOS's font is.
;; In:    L = the character
;; Out:   HL = the address
;; Keeps: A, DE
GetFontAddress = $62F5

;; Makes the left half of <GlyphBuffer> twice as wide, over both halves.
;; In:    IX = the driver's work
Widen = $6300

;; Makes 8 lines of dots twice as wide, two equal lines at a time.
;; In:    IY = the left half of the lines; the right one is 8 bytes on, IX = the driver's work
WidenQuarter = $630B

;; Puts a character 8 dots wide in the middle of 12.
Center = $6349

;; Puts 8 lines of 8 dots in the middle of 12, two equal lines at a time.
;; In:    IY = the left half of the lines; the right one is 8 bytes on
CenterQuarter = $6354

;; Gets how many columns of the screen are left free, so that a line shorter than the screen is in the middle.
;; In:    IX = the driver's work
;; Out:   A = the columns
;; Keeps: BC, DE, HL
GetLeftColumns = $6376

;; Gets the columns that fit in the screen's width.
;; In:    IX = the driver's work
;; Out:   B = the columns
;; Keeps: DE, HL
GetScreenColumns = $6385

;; Draws the kanji in <GlyphBuffer>.
;; In:    A = the driver's mode, 1 to 3 for SCREEN 2 to 4, H = the column of the screen, L = the row, IX = the driver's
;;   work
DrawKanjiPattern = $63A6

;; Draws the character of one byte in <GlyphBuffer>.
;; In:    A = the driver's mode, 1 to 3 for SCREEN 2 to 4, H = the column of the screen, L = the row, IX = the driver's
;;   work
DrawSinglePattern = $63AF

;; Draws one column of a character, 6 dots wide, in one or two bytes of a line.
;; In:    H = the row of patterns, L = the first dot, IY = the lines' dots, C = the port <VdpControl>
DrawSixDots = $6416

;; Puts dots in a place of the two rows of a line of text, and their colors.
;; In:    HL = the address in video RAM, IY = the dots, D = a mask of the dots to leave as they are, C = the port
;;   <VdpControl>
MixTwoRows = $6466

;; Puts dots in the 8 bytes of a place.
;; In:    HL = the address in video RAM, IY = the dots, D = a mask of the dots to leave as they are, C = the port
;;   <VdpControl>
;; Out:   IY = the address after them
MixPattern = $647C

;; Rotates the 8 lines of a character's upper and lower quarter.
;; In:    IY = the dots, with the lower quarter 16 bytes after the upper one, D = how many dots to the left, or a
;;   negative number for the right
RotateBothQuarters = $649D

;; Rotates 8 bytes.
;; In:    HL = the bytes; D as for <RotateBothQuarters>
;; Out:   HL = the address after them
RotateQuarter = $64A7

;; Draws the kanji in <GlyphBuffer> in SCREEN 3.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
DrawKanjiBlocks = $64C4

;; Draws the character of one byte in <GlyphBuffer> in SCREEN 3.
;; In:    H = the column of the screen, L = the row, IX = the driver's work
DrawSingleBlocks = $64C8

;; Draws one column of a character in SCREEN 3: all of one of a single byte, or half of a kanji.
;; In:    HL = the address in video RAM, DE = the dots, with the lower ones 16 bytes on, C = the port <VdpData>; IX =
;;   the driver's work
DrawBlocks = $64F4

;; Draws 8 lines of 8 dots, or 6, in SCREEN 3.
;; In:    HL = the address in video RAM, DE = the dots, C = the port <VdpData>, IX = the driver's work
;; Out:   HL = the dots, whose bits aren't what they were
DrawBlockQuarter = $64FF

;; Gets a byte with the color behind the characters in both halves.
;; Out:   A = the byte
;; Keeps: BC, DE, HL
GetErasedColors = $653A

;; Gets a byte with the characters' color in the high half, and the one behind them in the low one.
;; Out:   A = the byte
;; Keeps: BC, DE, HL
GetTextColors = $653F

;; Inverts the place of the cursor in SCREEN 2 to 4.
;; In:    A = the driver's mode, 1 to 3, H = the column of the screen, L = the row; E as for <InvertCursor>, IX = the
;;   driver's work
InvertPattern = $654D

;; Inverts bytes of video RAM.
;; In:    HL = the address in video RAM, B = how many, C = the port <VdpControl>
;; Out:   HL = the address after them
InvertBytes = $657C

;; Inverts 6 bytes of video RAM, after passing over two.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Out:   HL = the address after them
InvertBottom = $6598

;; Inverts a column of 6 dots.
;; In:    H = the row of patterns, L = the first dot; bit 0 of E set for the bottom only, C = the port <VdpControl>
;; Keeps: E
InvertSixDots = $65B5

;; Inverts dots of a place, in the lower row of a line of text and, unless only its bottom is to change, the upper one.
;; In:    HL = the address in video RAM, D = a mask of the dots; bit 0 of E set for the bottom only, C = the port
;;   <VdpControl>
;; Out:   H = the lower row
InvertMasked = $65E8

;; Inverts dots of a place's 8 lines, or of the last 6.
;; In:    HL = the address in video RAM, D = a mask of the dots; bit 0 of E set for 6 lines, C = the port <VdpControl>
;; Keeps: HL
InvertMaskedRow = $65EE

;; Inverts the place of the cursor in SCREEN 3.
;; In:    H = the column of the screen, L = the row; E as for <InvertCursor>, IX = the driver's work
InvertBlocks = $661D

.scope Basic continued

;; Makes room for a string.
ReserveString = $6627

.endscope


;; Changes bytes of video RAM by an exclusive or.
;; In:    HL = the address in video RAM, B = how many, C = the port <VdpControl>, D = the byte
;; Out:   HL = the address after them
XorBytes = $665B

;; Changes the last 6 lines of a character's column in SCREEN 3.
;; In:    HL = the address in video RAM, C = the port <VdpControl>, D = the byte, IX = the driver's work
;; Out:   HL = the address after them
XorBottom = $6677

;; Moves lines of text up by one in SCREEN 2 to 4, 32 bytes at a time.
;; In:    A = the driver's mode, 1 to 3, L = the line that goes away, D = the lines below it to move
MoveUpPattern = $668B

;; Copies video RAM up by two rows of patterns.
;; In:    HL = the address in video RAM of the first 32 bytes, E = how many times 32 bytes, C = the port <VdpControl>
CopyUp = $66AA

;; Moves lines of text down by one in SCREEN 2 to 4, 32 bytes at a time.
;; In:    A = the driver's mode, 1 to 3, L = the last line, which goes away, D = the lines above it to move
MoveDownPattern = $66BF

;; Copies video RAM down by two rows of patterns, from the end.
;; In:    HL = the address in video RAM of the last 32 bytes, E = how many times 32 bytes, C = the port <VdpControl>
CopyDown = $66E0

;; Erases the picture of a line of text in SCREEN 2 to 4, from a column to the right edge.
;; In:    A = the driver's mode, 1 to 3, H = the column of the screen, L = the row, IX = the driver's work
EraseToEdgeOfPattern = $66F5

;; Fills video RAM in the two rows of a line of text.
;; In:    HL = the address in video RAM, A = the byte, B = how many in each, 0 for 256, C = the port <VdpControl>
;; Out:   H = the lower row
;; Keeps: L
FillTwoRows = $674D

;; Fills video RAM with a byte.
;; In:    HL = the address in video RAM, A = the byte, B = how many, 0 for 256, C = the port <VdpControl>
;; Out:   C = the port <VdpData>
;; Keeps: HL
FillRow = $6753

;; Erases the dots from the middle of a byte on, in the two rows of a line of text, and puts their colors.
;; In:    A = the first dot in the byte, 2, 4 or 6, HL = the address in video RAM, C = the port <VdpControl>
EraseRightDots = $675C

;; Erases dots in the 8 bytes of a place.
;; In:    HL = the address in video RAM, D = a mask of the dots to leave, C = the port <VdpControl>
;; Keeps: HL
MaskPattern = $6777

;; Gets the address of a column in a row of SCREEN 3: 32 bytes for each, or 24 for characters 6 dots wide.
;; In:    A = the column from 0, IX = the driver's work
;; Out:   A = the address, carry = set if it is out of the screen
GetBlockColumn = $678F

;; Clears the screen in SCREEN 2 to 4.
;; In:    A = the driver's mode, 1 to 3
ClearPatternPicture = $679D

;; Fills the patterns of all three parts of the screen, or their colors.
;; In:    HL = the address in video RAM, A = the byte
FillPatterns = $67AD

;; Tells the video chip where in video RAM the next bytes go.
;; In:    HL = the address, below $4000, C = the port <VdpControl>
;; Keeps: AF, BC, DE, HL
SetWriteAddress = $67BF

;; Tells the video chip where in video RAM the next bytes come from.
;; In:    HL = the address, below $4000, C = the port <VdpControl>
;; Keeps: AF, BC, DE, HL
SetReadAddress = $67C1

;; Reads 32 bytes of video RAM to <GlyphBuffer>.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Keeps: C, DE, HL
Read32 = $67CC

.scope Basic continued

;; Takes the string that an expression gave.
FreeStringOperand = $67D0

.endscope


;; Writes 32 bytes of <GlyphBuffer> to video RAM.
;; In:    HL = the address in video RAM, C = the port <VdpControl>
;; Keeps: C, DE, HL
Write32 = $67DE

;; Sends bytes to the video chip, for a routine that has HL on the stack.
;; In:    HL = the bytes, B = how many, C = the port <VdpControl>; on the stack, what HL becomes
;; Keeps: C, DE
SendBytes = $67E7

;; Looks for an MSX-JE through the extended BIOS, and takes memory for it from the top of BASIC's. The FS-A1WX starts it
;; here as well; the FS-A1ST does that when it is turned on.
;; Out:   carry = set if there is none, or no room on the stack to look for one
FindJe = $67F0

;; Puts the function keys' texts back as <SaveFunctionKeys> saved them.
;; In:    IY = the converter's work
RestoreFunctionKeys = $68C4

;; Saves the function keys' texts, while the MSX-JE has its own there.
;; In:    IY = the converter's work
SaveFunctionKeys = $68CC

;; Gets what copies the function keys' texts back.
;; In:    IY = the converter's work
;; Out:   HL = the place they are saved in, DE = <FunctionKeys>, BC = the size of all 5 that the first line shows
;; Keeps: A
GetFunctionKeyPlaces = $68D3

;; Waits for a character with the cursor shown, and puts what is typed through the converter if that is on.
;; In:    IX = the driver's work
;; Out:   A = the character, or a byte of one
ConvertKeys = $68E1

;; Gets the next character for <ConvertKeys>.
;; In:    IX = the driver's work
;; Out:   A = the character, or a byte of one
ConvertNext = $68ED

;; Waits for a key, and turns the converter on or off if it is CTRL+SPACE or GRAPH+SELECT.
;; In:    IY = the converter's work
;; Out:   carry = set for another key, with the key in A, which stays in the buffer, carry = clear if bit 0 of
;;   <CONVERTER_STATE> was changed
WaitForKey = $698F

;; Ends <GiveRawKeys>: the driver types full-width characters again, also for the keys that still wait.
;; In:    IY = the converter's work
;; Keeps: AF, HL
TakeKeysBack = $69CB

;; Puts the function keys back in the line of the converter, or hides the line, as it was before <ShowConverterLine>.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   carry = set if the function keys were shown again, or clear if the line is still to be cleared, which it also
;;   is when it is the converter's own
HideConverterLine = $6A08

.scope Basic continued

;; Reads a file's name.
ParseFileName = $6A0E

.endscope


;; Draws the line of the function keys again, if they are to be shown and the converter's line isn't in its place.
;; Out:   carry = set
;; Keeps: IX, IY
RedrawFunctionKeys = $6A17

;; Makes room for the converter's line in place of the function keys', unless it has a line of its own. Bit 2 of
;; <CONVERTER_STATE> remembers whether the keys were shown; it is always set for a line of its own.
;; In:    IX = the driver's work, IY = the converter's work
ShowConverterLine = $6A24

;; Calls a function of the MSX-JE. It gives what the function does.
;; In:    A = the function; other registers as it needs them, IY = the converter's work
;; Keeps: IX, IY
CallJe = $6A55

;; Calls the MSX-JE through <CONVERTER_CALL>. If the stack is near the start of page 3, below $C100, it is in the
;; converter's work for the call. It gives what the function does.
;; In:    IY = the converter's work; the other registers for the function
CallOnSafeStack = $6A62

;; Calls the MSX-JE with the registers that <CallOnSafeStack> put aside.
;; In:    IY = the converter's work
CallNow = $6A7F

;; Shows the MSX-JE's text in the converter's line.
;; In:    HL = the text, with control codes, up to a 0, IX = the driver's work, IY = the converter's work
ShowJeText = $6A83

;; Shows the converter's line again after the line was cleared for something else. Its text is lost, so the line is
;; empty. If the converter is off this does nothing.
;; In:    IX = the driver's work
RedrawConverterLine = $6A90

;; Clears the MSX-JE's line, and shows its cursor.
;; In:    IX = the driver's work, IY = the converter's work
ClearJeLine = $6A9E

;; Shows or hides the cursor in the MSX-JE's line.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
InvertJeCursor = $6AA1

;; Shows a character in the MSX-JE's line, or does a control code.
;; In:    A = the character, HL = the text after it, IX = the driver's work, IY = the converter's work
;; Out:   HL = the text after the parameter of a control code, if it has one
PutJeCharacter = $6AB0

;; Goes to the start of the MSX-JE's line, and clears it.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
HomeAndClearJeLine = $6AF2

;; Goes back one column in the MSX-JE's line, and clears it. The driver mustn't take the space for the second byte of a
;; kanji that BASIC is printing.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: HL, IY
BackOneColumn = $6B03

;; Skips the parameter of a control code.
;; In:    HL = the parameter
;; Out:   HL = the address after it
SkipParameter = $6B21

;; Goes to the column in the parameter.
;; In:    HL = the parameter, IY = the converter's work
;; Out:   HL = the address after it
SetJeColumn = $6B24

;; Sets the colors: that of the characters in the high four bits of the parameter, and of what is behind them in the low
;; ones. SCREEN 8 takes the byte for what is behind, and the opposite color for the characters.
;; In:    HL = the parameter, IX = the driver's work, IY = the converter's work
;; Out:   HL = the address after it
SetJeColors = $6B2A

;; Gets the place in the converter's line that is next.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   H = <JE_COLUMN>, L = the line, which is 25 if it has one of its own
;; Keeps: BC, DE
GetConverterPlace = $6B4E

;; Asks whether the converter is on, and has a line of its own under those that BASIC knows.
;; In:    IX = the driver's work
;; Out:   carry = set if not
;; Keeps: BC, DE, HL
HasOwnLine = $6B5B

;; Asks whether the screen has room for a line of the converter's own: from SCREEN 5 on, if it is interlaced.
;; In:    IX = the driver's work
;; Out:   carry = set if not
;; Keeps: BC, DE, HL
HasRoomForLine = $6B64

;; Has the keys typed as the BIOS does it, as the MSX-JE wants them, and changes back those that wait: a hiragana of two
;; bytes becomes the half-wide katakana of one. Other characters of two bytes are lost.
;; In:    IY = the converter's work
GiveRawKeys = $6B74

;; What <HookPrinterOut> calls: prints a character. The first byte of a kanji waits in <DRIVER_PRINTER_LEAD> for the
;; second. While <RawPrinter> isn't 0, the BIOS prints everything as it is.
;; In:    A = the character
;; Out:   carry = set if the printing was stopped with CTRL+STOP, A = as it was
PrinterHandler = $6BCF

.scope Basic continued

;; Closes all files.
CloseAllFiles = $6C1C

.endscope


;; Sends `ESC K`, if the printer isn't in kanji mode.
;; In:    IX = the driver's work
;; Out:   carry = set if the printing was stopped
;; Keeps: A, BC
StartKanjiMode = $6C2B

;; Sends `ESC H`, if the printer is in kanji mode.
;; In:    IX = the driver's work
;; Out:   carry = set if the printing was stopped
;; Keeps: A, BC
EndKanjiMode = $6C45

;; Prints a byte with the BIOS, with <HookPrinterOut> closed meanwhile. If CTRL+STOP was pressed, the printer goes back
;; to its normal mode.
;; In:    A = the byte, IX = the driver's work
;; Out:   carry = set if the printing was stopped, A = the code of `RST $30`
SendByte = $6C5F

;; Ends the printer's line and its kanji mode, if it is in it and is ready.
;; In:    IX = the driver's work
;; Out:   carry = set
ResetPrinter = $6C72

;; Prints a byte with the BIOS alone.
;; In:    A = the byte
;; Out:   carry = set if CTRL+STOP was pressed
PrintWithBios = $6CA6

;; `CALL AKCNV(variable,string)`: makes characters of one byte into those of two. What has none of two bytes stays.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
AkcnvStatement = $6CAD

;; Finds the JIS code of a character of one byte: katakana for the half-wide ones, together with a sound mark that
;; follows. A stays if there is no code.
;; In:    A = the character, B = the characters left, with this one, IX = the address after it
;; Out:   HL = the JIS code, carry = set if there is none, IX = one further on and B = one less if a sound
;;   mark was used
;; Keeps: C, DE
SingleToJis = $6D03

;; Finds the JIS code of a sign, a digit or a letter of one byte.
;; In:    A = the character
;; Out:   HL = the JIS code, carry = set if there is none
;; Keeps: A, BC, DE
SignToJis = $6D5F

;; `CALL KACNV(variable,string)`: makes characters of two bytes into those of one, hiragana also into half-wide
;; katakana. What has none of one byte stays.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KacnvStatement = $6D94

;; `CALL SJIS(variable,string)`: gives the shift JIS code of the string's first character in hexadecimal digits: 4 of
;; them, or 2 if it has one byte.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
SjisStatement = $6E2C

;; `CALL JIS(variable,string)`: gives the JIS code of the string's first character, as <SjisStatement> does.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
JisStatement = $6E43

;; `CALL KEXT(variable,string,type)`: takes the characters of one byte out of a string for type 0, or those of two for
;; 1.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KextStatement = $6E82

;; `CALL KMID(variable,string,start[,length])`: takes characters out of a string as `MID$` does, but by whole
;; characters.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KmidStatement = $6EDB

;; `CALL KNJ(variable,string)`: makes the character with the code that the string has in 4 hexadecimal digits: shift JIS
;; if it is $8000 or more, or else JIS.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KnjStatement = $6F4B

;; `CALL KINSTR(variable,[start,]string,wanted)`: finds a string in another as `INSTR` does, but counts whole
;; characters.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KinstrStatement = $6F82

;; `CALL KLEN(variable,string[,type])`: counts the characters of a string: all for type 0 or none, those of one byte for
;; type 1, and those of two for type 2.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KlenStatement = $7024

;; `CALL KTYPE(variable,string,number)`: tells whether a character of a string has one byte, 0, or two, 1.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
KtypeStatement = $7066

;; Puts the result in a variable for numbers, and ends the statement.
;; In:    A = the result; on the stack, the text, the variable's type in A of AF, and its address
;; Out:   HL = the text after the statement
StoreResult = $709D

;; Stores the integer of <Accumulator> in a variable, as the variable's type.
;; In:    HL = the variable's address, ValueType = its type
;; Errors: "Type mismatch" if it isn't a number's
StoreInteger = $70B3

;; Changes a code from shift JIS to JIS.
;; In:    BC = the code, with its first byte in B
;; Out:   BC = the JIS code
SjisToJis = $70D9

;; Changes a code from JIS to shift JIS.
;; In:    BC = the code, with its first byte in B
;; Out:   BC = the shift JIS code
;; Keeps: DE, HL
JisToSjis = $70E4

;; Takes `(`, a variable for a number, and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address, A = its type
;; Errors: "Type mismatch" for a string
GetNumberVariable = $7100

;; Takes `(`, a string variable, and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address
;; Errors: "Type mismatch" for a number
GetStringVariable = $7106

;; Reports a type mismatch, or with the entries after it another error.
;; Entry: StringTooLong = reports that a string is too long; IllegalCall = reports an illegal function call; Syntax =
;;   reports a syntax error
TypeMismatch = $710A

.scope TypeMismatch

StringTooLong = $710D

IllegalCall = $7110

.endscope


;; Takes `(`, a variable and a comma.
;; In:    HL = the text
;; Out:   HL = the text after them, DE = the variable's address, A = its type, zero = set for a string
GetVariable = $711C

;; Checks that a character is next, and goes on to the one after it.
;; In:    HL = the text; the character wanted is in the code after the call
;; Out:   HL = the next character, A = that, carry = set for a digit, zero = set at the end of the statement
RequireCharacter = $7132

;; Goes to the next character of a statement.
;; In:    HL = the text
;; Out:   HL = the next character, A = that, carry = set for a digit, zero = set at the end of the statement
NextTextCharacter = $7139

;; Converts <Accumulator> to a type.
;; In:    A = the type
ConvertNumber = $713F

;; Works out an expression.
;; In:    HL = the text
;; Out:   HL = the text after it; its value is in <Accumulator>
GetExpression = $7145

;; Works out an expression that must be 0 to 255.
;; In:    HL = the text
;; Out:   HL = the text after it, A/E = the value
GetByte = $714B

;; Calls a routine of BASIC, in the main ROM, and lets interrupts through again. It gives what the routine does.
;; In:    IX = its address
CallBasic = $714F

;; Works out an expression that must be a string.
;; In:    HL = the text
;; Out:   HL = the address of the string, B = its length, DE = the text after it
GetString = $7154

;; Takes the string that was just worked out.
;; In:    HL = the text
;; Out:   HL = the address of the string, B = its length, DE = the text
TakeString = $7157

;; Makes a string from <LineBuffer>, and puts it in a variable.
;; In:    HL = the variable's address, A = the string's length
StoreString = $7168

;; Makes a byte into two hexadecimal digits.
;; In:    A = the byte
;; Out:   L/H = the characters, the high digit in L, so that they are in order in memory
;; Keeps: BC, DE
ToHex = $718C

;; Makes four bits into a hexadecimal digit.
;; In:    A = the digit in its low half
;; Out:   A/H = the character
;; Keeps: BC, DE, L
DigitToHex = $7196

;; Makes two hexadecimal digits into a byte.
;; In:    D/E = the characters
;; Out:   A = the byte
;; Keeps: BC, E, HL
FromHex = $719F

;; Gets the value of a hexadecimal digit, in capitals or not.
;; In:    A = the character
;; Out:   A = the value
;; Keeps: BC, DE, HL
;; Errors: "Illegal function call" for any other character
HexDigit = $71AE

;; `CALL PALETTE(color,red,green,blue)`: sets a color of the palette, with 0 to 7 of each. Without arguments, all 16 get
;; the usual colors.
;; In:    HL = the text after the name
;; Out:   HL = the text after the statement
;; Errors: "Illegal function call" on an MSX1, which has no palette
PaletteStatement = $71C9

;; Takes a comma and a number up to 7.
;; In:    HL = the text
;; Out:   HL = the text after it, A = the number
GetLevel = $7203

;; Works out a number, and checks that it isn't too large.
;; In:    HL = the text, A = the largest allowed
;; Out:   HL = the text after it, A = the number
;; Errors: "Illegal function call" if it is larger
GetUpTo = $7209

;; Sets the usual 16 colors.
;; Keeps: HL
ResetPalette = $7214

;; Tells the video chip which color of the palette is written next, in its register 16.
;; In:    B = the color
;; Out:   C = the port of the palette
;; Keeps: DE, HL
SetPaletteColor = $7228

;; The colors that `CALL PALETTE` sets without arguments: for each a byte with red in the high half and blue in the low
;; one, and one with green.
UsualPalette = $7234

;; Makes 6 dots out of 8, for a byte of a character that is shown 12 dots wide instead of 16. Dots that stand next to
;; each other in the middle of each half are joined: bits 7, 6 or 5, 4, 3, 2 or 1, and 0 of the index make bits 7 to 2.
SqueezeTable = $7254

;; The half-wide katakana for each place in the rows of kana in JIS, from $21 on: the character and the sound mark after
;; it, or 0 for none. The rows of hiragana, $24, and katakana, $25, share the table. Those at the end that have no
;; half-wide form get the nearest one. Vu is wrong: it has be, $CD and $DE, for u with the sound mark.
HalfKana = $7354

;; The place in row $21 of JIS for each sign of <SingleSigns>.
WideSigns = $7400

;; The signs of one byte: those of ASCII, and the Japanese ones from $A1 on.
SingleSigns = $742A

;; Gets the next character with the driver's own converter.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   A = the character, or a byte of one
ConvertKanji = $7454

;; Goes to the next JIS code that has a character: from $287E to $3021, and from $747E to $2121.
;; In:    DE = the code
;; Out:   DE = the next
;; Keeps: BC, HL
NextJisCode = $7607

;; Finds a hiragana of one byte in the rows of JIS.
;; In:    A = the character
;; Out:   C = its place, from $21 on, carry = set if it is none, except for $90, which gives $9F
;; Keeps: B, DE
HiraganaToPlace = $761E

;; Makes a hiragana of one byte into the half-wide katakana.
;; In:    A = the character
;; Out:   A = the katakana, carry = set if it isn't a hiragana
;; Keeps: BC, DE, HL
HiraganaToKatakana = $7633

;; Gets the hexadecimal digit that a key pressed with CTRL stands for. The letters A to F come as codes 1 to 6, and the
;; digits as themselves.
;; In:    A = the key
;; Out:   A = the digit, carry = set if it is none, and A is as it was
;; Keeps: BC, DE
GetControlDigit = $7644

;; Has a reading typed, and shows it with its kanji after each key.
;; In:    A = the first key, D/E = the gap between two candidates and the number in a row, from <FitCandidates>; IX =
;;   the driver's work, IY = the converter's work
;; Out:   A = the key that ended it, a control code or a space; or `ESC` if the last character was deleted, HL = the
;;   list
EditReading = $7674

;; Reads a key, and makes a hiragana of two bytes back into one byte.
;; Out:   A = the character
;; Keeps: BC, DE, HL
ReadOneByte = $76C3

;; Makes a hiragana of two bytes into one byte.
;; In:    B/C = the character
;; Out:   A = the character of one byte, carry = set if it isn't a hiragana
;; Keeps: DE, HL
ToOneByte = $76E4

;; Makes a hiragana of two bytes into one byte, from <HalfKana>.
;; In:    C = its second byte
;; Out:   A = the character of one byte, B = 0, carry = clear
;; Keeps: C, DE, HL
ByteOfHiragana = $76F1

;; Waits for a key, and reads it.
;; Out:   A = the character
;; Keeps: IX, IY
WaitAndRead = $76FE

;; Changes the choice for a cursor key, space or backspace.
;; In:    A = the key, C = the choice, E = the candidates in a row after the first, HL = the list, IY = the converter's
;;   work
;; Out:   C = the new choice, A = 0 if it stays, 1 if it is in the same row, or 2 if it is in another row or all are to
;;   be shown again
;; Keeps: B, DE, HL
MoveChoice = $770F

;; Works out how many candidates fit in a row, 3 columns for each: up to 15, with wider gaps between them.
;; In:    LineLength = the length of a line
;; Out:   E = the number in a row, D = the gap between two, in columns
;; Keeps: BC, HL
FitCandidates = $7760

;; Works out how many candidates fit after the reading, with a gap before the first as well.
;; In:    A = the length of the rest of the line
;; Out:   E = the number, D = the gap between two, in columns
;; Keeps: BC, HL
FitInRest = $776F

;; Works out how many candidates of 3 columns fit.
;; In:    A = the columns
;; Out:   carry = set if they are less than 16, E = their number, D = 1 if they are less than 16 and $FF if not, A = the
;;   columns, or for 16 or more those above 30
;; Keeps: BC, HL
DivideBy3 = $777B

;; Inverts the place where a choice is shown, or changes it back.
;; In:    C = the choice, D/E = the gap and the number in a row, for the rows after the first, IX = the driver's work,
;;   IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
InvertChoice = $7790

;; Finds where a choice is in its row.
;; In:    C = the choice, E = the candidates in a row after the first, IY = the converter's work
;; Out:   A = its place from 0, zero = set for the first place in a row after the first one
;; Keeps: BC, DE, HL
PlaceInRow = $77E7

;; Shows the row that a choice is in.
;; In:    C = the choice, D/E = the gap and the number in a row, for the rows after the first, HL = the list, IX = the
;;   driver's work, IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
ShowRow = $77F4

;; Clears the converter's line, in the color of the characters.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: AF, BC, DE, HL, IX, IY
ClearLine = $7893

;; Clears the converter's line. What is left of the screen to the right of BASIC's lines gets the usual color.
;; In:    A = the color, IX = the driver's work, IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
ClearLineWith = $789C

;; Calls <KanjiConverter> for the kanji of a reading. Those of level 2 are only wanted if a kanji ROM has them, for the
;; size of character in use.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   HL = the list, whose first byte is 0 if there is none
;; Keeps: BC, DE, IX, IY
LookUp = $78CB

;; Calls the converter through <CONVERTER_CALL>. If the stack is near the start of page 3, below $C100, it is in the
;; converter's work for the call. It gives what the function does.
;; In:    IY = the converter's work; the other registers for the function
CallOnOwnStack = $7901

;; Calls the converter with the registers that <CallOnOwnStack> put aside.
;; In:    IY = the converter's work
CallItNow = $791E

;; Makes the reading that was typed into JIS codes, also at the start of the list for the converter, and works out how
;; many candidates fit after it.
;; In:    IY = the converter's work
;; Keeps: BC, DE, IX, IY
PrepareReading = $7922

;; Makes the reading that was typed into JIS codes.
;; In:    IX = the text, which a 0 ends, HL = the place for it
;; Out:   HL = as it was, with the number of characters there, a 0 and their codes, C = the number
KanaToJis = $7959

;; Takes memory for the driver's own converter from the top of BASIC's, and starts it.
;; Out:   carry = clear
InstallOwnConverter = $7987

;; Gets the converter's work.
;; In:    IX = the driver's work
;; Out:   IY = the converter's work, zero = set if the converter is the driver's own
;; Keeps: A, BC, DE, HL
GetConverterWork = $79EF

;; Not used.
UnusedByte = $79FF

;; Draws the logo and slides it in.
ShowLogo = $7A00

;; Slides the logo in, with the even lines from one side and the odd ones from the other: 45 moves that get
;; smaller, from 9 steps to 1, and five more in place. A step is two dots of SCREEN 6. Interrupts stay off.
SlideIn = $7A09

;; Shows the logo for a step, some way off its place, from the next picture on.
;; In:    HL = the steps still to go
;; Keeps: HL
ShowStep = $7A48

;; Waits until the next picture starts.
;; Out:   A = $8F
;; Keeps: BC, DE, HL
WaitForPicture = $7A83

;; Works out the video chip's registers to scroll some way.
;; In:    HL = the steps, from 0 to 512
;; Out:   H = register 26, which counts 8 steps each, L = register 27, the steps to go back from there
;; Keeps: BC, DE
GetScroll = $7A9F

;; Sprites in the color of the border, three below each other at either edge of the screen, that hide the letters until
;; they have come past: Y, X, the pattern and a 0. Those at the right are there twice, so that they overlap, which
;; <ShowStep> waits for in each line. Y = 216 ends them.
LogoSprites = $7AB2

;; Sets the video chip up, and draws the logo in page 0 of SCREEN 6, with nothing in page 1.
DrawLogo = $7ADA

;; Writes a register of the video chip.
;; In:    D = the register, E = the value
;; Keeps: AF, BC, DE, HL
WriteVdpRegister = $7BA9

;; Waits until the video chip has done a drawing command.
;; Out:   carry = clear
;; Keeps: BC, DE, HL
WaitForDrawing = $7BB4

;; Reads a status register of the video chip.
;; In:    A = the register
;; Out:   A = its value
;; Keeps: BC, DE, HL
ReadVdpStatus = $7BBE

;; Fills video RAM.
;; In:    A = the byte, HL = the address, in the first 64K, BC = the length, or 0 for 64K
;; Keeps: A, DE, HL
FillVram = $7BD2

;; Copies to video RAM.
;; In:    HL = the address of the bytes, DE = the address in video RAM, in the first 64K, BC = the length
CopyToVram = $7BE5

;; Gets the video chip ready for writing to video RAM.
;; In:    HL = the address, in the first 64K
;; Keeps: BC, DE, HL
SetVramAddress = $7BFA

;; Sets the length for a drawing command, registers 40 and 41.
;; In:    BC = the length
;; Out:   D = $28
;; Keeps: A, BC, E, HL
SetLength = $7C14

;; Sets the first dot for a drawing command, registers 36 and 37.
;; In:    BC = the dot
;; Out:   D = $24
;; Keeps: A, BC, E, HL
SetColumn = $7C18

;; Sets the color for a drawing command, register 44.
;; In:    A = the color
;; Keeps: AF, BC, DE, HL
SetDrawingColor = $7C23

;; Draws a line to the right, and waits until it is done.
;; Keeps: BC, DE, HL
DrawRun = $7C2C

;; Draws a dot, and waits until it is done.
;; Keeps: BC, DE, HL
DrawDot = $7C39

;; Sets colors 0 to 3, the first two for the color of the title in the clock chip's memory.
SetLogoPalette = $7C3E

;; Writes the next color of the palette.
;; In:    L = red in the high half, and blue in the low one, H = green
;; Keeps: AF, BC, DE, HL
WritePaletteColor = $7C7A

;; Sets the video chip up for SCREEN 6 and sprites.
SetLogoRegisters = $7C85

;; Registers of the video chip and their values.
LogoRegisters = $7C94

;; Color 1, behind all, and color 0, behind the letters, for each color of the title, as <WritePaletteColor> takes them.
TitleColors = $7CA4

;; For each row, a byte, and one more after every 8 runs of <LogoRuns>. A bit is set for each run, from bit 7 on, that
;; ends in a grey dot.
LogoEdges = $7CB4

;; The rows of the logo, 422 dots each: how many dots have color 0, how many color 3 and so on, with $FE at the end of
;; the row. $FF is a row without letters. Another $FE ends them all.
LogoRuns = $7D3B

;; Not used.
AfterLogo = $7FFE

;; Does a function of the converter.
;; In:    A = the function: 1 finds the kanji of level 1 for a reading, and 4 those of both levels; $0A makes JIS into
;;   shift JIS, and $0B the other way; $0C makes a character of one byte into JIS, and $0D the other way; $14 makes
;;   Roman letters into kana, HL = what the function works on
;; Out:   HL = what $0A to $0D give, and as it was for the others, A/carry = what the function gives, or $FF and set for
;;   a number without a function, such as 2 and 3
RunConverter = $8000

;; The vowels, in the order that kana have.
Vowels = $805E

;; The consonants. X isn't one of them.
Consonants = $8063

;; The kana for <Vowels>, as their places in the rows of kana in JIS.
VowelKana = $8077

;; The kana for each consonant and vowel, 5 for each of <Consonants>, as places in the rows of kana in JIS; 0 is for
;; none. Then come the second ones, small kana mostly, for those that take two, 5 for each group of sounds.
SyllableKana = $807C

;; Function $14: makes Roman letters into kana, in place. It works for up to 255 letters that give up to 128 characters:
;; those after that overwrite the start of the text. A text of 256 letters or more isn't done, and the low byte of its
;; length becomes 0.
;; In:    HL = the parameters: the address of a work area, <ROMAJI_PLACE> and on; the address of the text, which is its
;;   length as a word and then the JIS code of each letter, low byte first; and a byte, which is 0 for katakana or
;;   anything else for hiragana
;; Out:   A = 0 if everything became kana or 1 if not, carry = set if not. The text's length is the new one.
;; Keeps: BC, DE, IX, IY
RomajiToKana = $80F9

;; Saves letters before they are tried.
;; In:    DE = the letters, B = their number, up to 3, IX = the work area
;; Keeps: DE, IX
SaveLetters = $8223

;; Puts back the letters that <SaveLetters> saved.
;; In:    DE = the letters, B = their number, IX = the work area
;; Keeps: DE, IX
RestoreLetters = $823A

;; Tries to make some letters into kana, and stores those.
;; In:    DE = the letters, B = their number, 1 to 3, IX = the work area
;; Out:   carry = clear and B = the number of kana; or carry = set and B = 0
;; Keeps: DE, IX, IY
TrySyllable = $8251

;; Finds the kana for some letters, and stores their places in the rows.
;; In:    HL = the letters, as capitals, IX = the work area, with their number in <ROMAJI_COUNT>
;; Out:   carry = clear and A/B = the number of kana; or carry = set if there are none
FindSyllable = $830B

;; Two instructions that nothing calls.
NeverRun = $832D

;; Finds the kana for two or three letters that start with a consonant. It gives what <FindSyllable> does.
;; In:    HL = the letters, IX = the work area
TwoOrThree = $832F

;; Says that a syllable has one kana.
;; In:    IX = the work area
;; Out:   A/B = 1, carry = clear
MadeOne = $848A

;; Says that a syllable has two kana.
;; In:    IX = the work area
;; Out:   A/B = 2, carry = clear
MadeTwo = $8495

;; Says that there are no kana for the letters.
;; Out:   carry = set
NoSyllable = $84A0

;; Finds the kana for two consonants and a vowel: TS, CH, SH, KW, GW, QW, and any but Y, W, F, V and Q with Y.
;; It gives what <FindSyllable> does.
;; In:    E = 5 times the first consonant's number, C = the vowel's, ROMAJI_SECOND = 5 times the second consonant's,
;;   IX = the work area
ThreeLetters = $84A2

;; Says that there are no kana for the letters.
;; Out:   carry = set
NoThree = $85CF

;; Gets the address of the letters that are tried.
;; In:    IX = the work area
;; Out:   HL = the address
;; Keeps: AF, BC, DE
GetPlace = $85D1

;; Gets the address for the next kana.
;; In:    IX = the work area
;; Out:   HL = the address
;; Keeps: A, BC, DE
GetOutput = $85DA

;; Looks for a letter in <Vowels>.
;; In:    A = the letter
;; Out:   carry = set if it is one, with its number in C and B = 0, carry = clear and BC = 0 if not
;; Keeps: A, DE, HL
FindVowel = $85EB

;; Looks for a letter in <Consonants>.
;; In:    A = the letter
;; Out:   carry = clear if it is one, DE = 5 times its number then
;; Keeps: A, HL
FindConsonant = $8602

;; Where the entries for each first kana start, counted from <DictionaryA>, for the places in the rows of kana from $20
;; on; 0 is for none, but for a. The last word is the dictionary's end.
DictionaryIndex = $8622

;; Functions 1 and 4: finds the kanji for a reading in the dictionary.
;; In:    HL = the parameters: the address for the result, whose first bytes are <SEARCH_FOUND> and which needs a work
;;   area from byte $DC on; and the address of the reading, which is its length as a word and then the JIS code of each
;;   kana, low byte first
;; Out:   carry = clear with A = 0 and HL = the result, which is the number of kanji as a word and then the JIS code of
;;   each; or carry = set with A = 1 if there are none
;; Keeps: BC, DE, IX, IY
FindKanji = $86C4

;; Looks a reading up.
;; In:    IX = the result and $80, IY = the reading
;; Out:   SEARCH_FOUND = the number of kanji
SearchDictionary = $870C

;; Finds the part of the dictionary for the first kana, and gets the others ready to be compared.
;; In:    IX = the result and $80, IY = the reading
;; Out:   SEARCH_START/SEARCH_END = the part, SEARCH_LENGTH/SEARCH_KEY = the kana after the first;
;;   <SEARCH_FOUND> = 0 if the reading can't be in the dictionary
PrepareSearch = $872D

;; Copies the kanji of an entry to the result.
;; In:    SEARCH_START = the first, SEARCH_END = where the part of the dictionary ends, IX = the result and $80
;; Out:   SEARCH_FOUND = their number
;; Keeps: IX
CopyKanji = $8808

;; Looks for the entry with the right kana in a part of the dictionary, and copies its kanji.
;; In:    IX = the result and $80
;; Out:   SEARCH_FOUND = the number of kanji, or 0
SearchPart = $8856

;; Goes to the next entry in the dictionary, and reads its kana.
;; In:    DE = the address in the dictionary, BC = the end of the part, IX = the result and $80
;; Out:   DE/SEARCH_START = the entry's kanji, SEARCH_ENTRY/SEARCH_ENTRY_LENGTH = its kana; or
;;   <SEARCH_AT_END> = 1 if there is none
;; Keeps: BC, IX
ReadEntry = $8892

;; Compares an entry's kana with those wanted.
;; In:    IX = the result and $80
;; Out:   SEARCH_DIFFERS = 0 if they are the same, or else 1
;; Keeps: IX, IY
CompareEntry = $890F

;; Takes the kanji of level 2, from $5000 on, out of a result.
;; In:    HL = the parameters, as for <FindKanji>; AF as that returned it
;; Out:   AF = as it was, or carry = set and A = 1 if there are none left
;; Keeps: BC, DE
DropLevel2 = $8959

;; The signs of one byte, and a 0.
AsciiSigns = $89B0

;; The digits and letters, and a 0. In JIS they have the same codes in row $23.
DigitsAndLetters = $89DA

;; The half-wide katakana, and a 0, without the sign for a long vowel, which is a sign.
KanaOfOneByte = $8A19

;; The places of <AsciiSigns> in row $21 of JIS. Some differ from <WideSigns>.
SignPlaces = $8A51

;; The places of <KanaOfOneByte> in row $25 of JIS.
KanaPlaces = $8A7A

;; The places of katakana that are written with the first sound mark.
WithFirstMark = $8AB1

;; The places of katakana that are written with the second sound mark.
WithSecondMark = $8AC5

;; Function $0C: finds the JIS code of a character of one byte.
;; In:    H = the character
;; Out:   carry = clear with A = 0 and HL = the JIS code; or carry = set with A = 1 and HL = 0 if there is none
;; Keeps: BC, DE, IX, IY
SingleCodeToJis = $8ACA

;; Function $0D: finds the character of one byte for a JIS code. Hiragana aren't done, and neither are small wa, wi, we
;; and the last two katakana.
;; In:    HL = the JIS code
;; Out:   A = 0 if there is one or 1 if not, carry = set if not, H = the character, L = its sound mark, or 0 for none,
;;   and HL = 0 if there is no character
;; Keeps: BC, DE, IX, IY
JisToSingleCode = $8B2F

;; Function $0A: makes a JIS code into shift JIS. The wide space becomes two spaces of one byte.
;; In:    HL = the JIS code
;; Out:   HL = the code in shift JIS, carry = clear and A = 0
;; Keeps: BC, DE, IX, IY
JisCodeToSjis = $8BDD

;; Function $0B: makes a code in shift JIS into JIS, and two spaces of one byte into the wide one. If the first byte is
;; $80, or $F0 or more, the code stays.
;; In:    HL = the code
;; Out:   HL = the JIS code, carry = clear and A = 0
;; Keeps: BC, DE, IX, IY
SjisToJisCode = $8C1F

;; Not used.
BeforeDictionary = $8C6E

;; Where the dictionary starts, with the kanji whose reading starts with a.
DictionaryA = $8C80

;; The kanji whose reading starts with i.
DictionaryI = $8E41

;; The kanji whose reading starts with u.
DictionaryU = $8FA6

;; The kanji whose reading starts with e.
DictionaryE = $90B5

;; The kanji whose reading starts with o.
DictionaryO = $915C

;; The kanji whose reading starts with ka.
DictionaryKa = $92D0

;; The kanji whose reading starts with ga.
DictionaryGa = $95F4

;; The kanji whose reading starts with ki.
DictionaryKi = $9667

;; The kanji whose reading starts with gi.
DictionaryGi = $9837

;; The kanji whose reading starts with ku.
DictionaryKu = $9883

;; The kanji whose reading starts with gu.
DictionaryGu = $9995

;; The kanji whose reading starts with ke.
DictionaryKe = $99B3

;; The kanji whose reading starts with ge.
DictionaryGe = $9A8C

;; The kanji whose reading starts with ko.
DictionaryKo = $9AC6

;; The kanji whose reading starts with go.
DictionaryGo = $9CBE

;; The kanji whose reading starts with sa.
DictionarySa = $9D09

;; The kanji whose reading starts with za.
DictionaryZa = $9EA7

;; The kanji whose reading starts with si.
DictionarySi = $9EC8

;; The kanji whose reading starts with zi.
DictionaryZi = $A218

;; The kanji whose reading starts with su.
DictionarySu = $A33B

;; The kanji whose reading starts with zu.
DictionaryZu = $A42A

;; The kanji whose reading starts with se.
DictionarySe = $A439

;; The kanji whose reading starts with ze.
DictionaryZe = $A539

;; The kanji whose reading starts with so.
DictionarySo = $A563

;; The kanji whose reading starts with zo.
DictionaryZo = $A663

;; The kanji whose reading starts with ta.
DictionaryTa = $A684

;; The kanji whose reading starts with da.
DictionaryDa = $A867

;; The kanji whose reading starts with ti.
DictionaryTi = $A8B4

;; The kanji whose reading starts with tu.
DictionaryTu = $A99B

;; The kanji whose reading starts with te.
DictionaryTe = $AAB6

;; The kanji whose reading starts with de.
DictionaryDe = $AB40

;; The kanji whose reading starts with to.
DictionaryTo = $AB58

;; The kanji whose reading starts with do.
DictionaryDo = $ACE7

;; The kanji whose reading starts with na.
DictionaryNa = $AD34

;; The kanji whose reading starts with ni.
DictionaryNi = $AE0D

;; The kanji whose reading starts with nu.
DictionaryNu = $AE96

;; The kanji whose reading starts with ne.
DictionaryNe = $AEB9

;; The kanji whose reading starts with no.
DictionaryNo = $AEFB

;; The kanji whose reading starts with ha.
DictionaryHa = $AF68

;; The kanji whose reading starts with ba.
DictionaryBa = $B123

;; The kanji whose reading starts with hi.
DictionaryHi = $B179

;; The kanji whose reading starts with bi.
DictionaryBi = $B2E0

;; The kanji whose reading starts with hu.
DictionaryHu = $B311

;; The kanji whose reading starts with bu.
DictionaryBu = $B3FD

;; The kanji whose reading starts with pu.
DictionaryPu = $B41A

;; The kanji whose reading starts with he.
DictionaryHe = $B41D

;; The kanji whose reading starts with be.
DictionaryBe = $B461

;; The kanji whose reading starts with pe.
DictionaryPe = $B47D

;; The kanji whose reading starts with ho.
DictionaryHo = $B485

;; The kanji whose reading starts with bo.
DictionaryBo = $B577

;; The kanji whose reading starts with ma.
DictionaryMa = $B5E3

;; The kanji whose reading starts with mi.
DictionaryMi = $B6EA

;; The kanji whose reading starts with mu.
DictionaryMu = $B7A9

;; The kanji whose reading starts with me.
DictionaryMe = $B808

;; The kanji whose reading starts with mo.
DictionaryMo = $B84E

;; The kanji whose reading starts with ya.
DictionaryYa = $B8FC

;; The kanji whose reading starts with yu.
DictionaryYu = $B985

;; The kanji whose reading starts with yo.
DictionaryYo = $BA04

;; The kanji whose reading starts with ra.
DictionaryRa = $BAB1

;; The kanji whose reading starts with ri.
DictionaryRi = $BAEE

;; The kanji whose reading starts with ru.
DictionaryRu = $BB9D

;; The kanji whose reading starts with re.
DictionaryRe = $BBAC

;; The kanji whose reading starts with ro.
DictionaryRo = $BBF8

;; The kanji whose reading starts with wa.
DictionaryWa = $BC37

;; Not used.
AfterDictionary = $BCDE

;; Does a function of the converter of single kanji, as <RunConverter> describes. This is the entry for the calls from
;; elsewhere.
KanjiConverter = $BFF0

;; Not used.
LastBytes = $BFF3

;; The lower first bytes of characters of two bytes that the disk system knows: the first one, and the one after the
;; last. The driver sets $80 and $A0, of which $80 is one too low.
DiskKanjiRange1 = $F30F

;; The same for the higher ones: $E0 and $FD.
DiskKanjiRange2 = $F311

;; The top of the memory that the disk system leaves free.
;; Also: HIMSAV (MSX2TH)
DiskMemoryTop = $F349

;; A routine of the disk system, which is a jump while MSX-DOS runs.
DiskSwitchRoutine = $F36B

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

;; The queue for the characters that move on when something is inserted, in <LineBuffer>.
InsertQueue = $F600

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

;; The dots of a character, 8 bytes each for its upper left, upper right, lower left and lower right quarter, over
;; BASIC's work area for numbers.
GlyphBuffer = $F806

;; The multiplicand times 80, 40, 20, 10, 8, 4, 2 and 1.
;; Also: HOLD8 (MSXTDB)
Multiples = $F806

;; The dot where a block for the video chip's commands starts.
BlockX = $F82A

;; The line where a block for the video chip's commands starts.
BlockY = $F82C

;; The width of a block for the video chip's commands, in dots.
BlockWidth = $F82E

;; The height of a block for the video chip's commands, in lines.
BlockHeight = $F830

;; How many dots of each byte of a character are drawn.
BlockDotsPerByte = $F833

;; How many lines of a character are sent at a time.
BlockLines = $F834

;; From the last byte of a line of a character to the next line that is drawn: 1, or 2 when the lines are interlaced.
;; For a kanji it is 8 less, as its right half is 8 bytes on.
BlockLineStep = $F835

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

;; Voice A's queue of sounds.
;; Also: VOICAQ (MSXTDB)
VoiceQueueA = $F975

;; Voice B's queue of sounds.
;; Also: VOICBQ (MSXTDB)
VoiceQueueB = $F9F5

;; Voice C's queue of sounds.
;; Also: VOICCQ (MSXTDB)
VoiceQueueC = $FA75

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

;; The kanji driver's flags. Bits 0 to 3 are the logical operation characters are drawn with. Bit 5 is set while a
;; converter takes the keys as they come, bit 6 lets the cursor keys with SHIFT list the program, and bit 7 gives
;; graphics screens the text cursor and the interlaced picture, and keeps the BIOS from going back to text. In an MSX2
;; it is <Unused2>.
KanjiFlags = $FAFD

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

;; What was in <HookExtended> before the kanji driver took it: a byte, and two more after it.
SavedExtendedBios = $FD0A

;; What was in <HookTimer> before the kanji driver took it: a byte, and two more after it.
SavedTimerHook = $FD0D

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

;; Register 9 of the video chip as last written.
;; Also: RG9SAV (MSX2TH)
VdpRegister9 = $FFE8

;; Register 23 of the video chip as last written.
;; Also: RG23SA (MSX2TH)
VdpRegister23 = $FFF6

;; What the V9958's register 25 holds.
;; Also: RG25SA (MSXTRH)
VdpRegister25 = $FFFA

;; Where the turbo R's change of the processor keeps the stack pointer.
SavedProcessorStack = $FFFD

;; An expanded slot's secondary slot register, which reads back inverted.
SecondarySlotRegister = $FFFF

