; retrocore: style=strict

; The BIOS's entries, for the other ROMs. `Bios/Entries.asm` is the table itself, and `Msx.asm` has the routines.

; The entries, all in the ROM in slot 0.
.scope Bios

;; Starts the computer. The Z80 begins here at a reset.
;; Also: CHKRAM (MSX2TH)
CheckRam = $0000

;; The port a program reads video RAM at.
VdpReadPort = $0006

;; The port a program writes video RAM at.
VdpWritePort = $0007

;; Checks that the character at HL is the one after the `RST`, and goes on as <Bios::NextCharacter>.
;; Also: SYNCHR (MSX2TH)
CheckCharacter = $0008

;; Reads a byte in any slot.
;; Also: RDSLT (MSX2TH)
ReadSlot = $000C

;; Reads the next character of BASIC's text.
;; Also: CHRGTR (MSX2TH)
NextCharacter = $0010

;; Writes a byte in any slot.
;; Also: WRSLT (MSX2TH)
WriteSlot = $0014

;; Outputs a character to the screen, the printer or a file.
;; Also: OUTDO (MSX2TH)
OutputCharacter = $0018

;; Calls a routine in any slot.
;; Also: CALSLT (MSX2TH)
CallSlot = $001C

;; Compares HL and DE.
;; Also: DCOMPR (MSX2TH)
CompareWords = $0020

;; Puts a slot in one of the four pages.
;; Also: ENASLT (MSX2TH)
SelectSlot = $0024

;; Sets the flags for the type of the value in <Accumulator>.
;; Also: GETYPR (MSX2TH)
GetValueType = $0028

;; What kind of MSX this is. The first byte has the character set in bits 0 to 3 (1 is the international one), the order
;; of a date in bits 4 to 6 (1 is month, day, year, and 2 day, month, year), and bit 7 set for a frame of 50 Hz. The
;; second has the keyboard in bits 0 to 3 (1 is the international one, and 3 the British) and BASIC's version in the
;; rest. The third is the MSX's generation, 0 for the first.
Version = $002B

;; Calls a routine in any slot, both named after the `RST`.
;; Also: CALLF (MSX2TH)
CallSlotInline = $0030

;; Every interrupt comes here.
;; Also: KEYINT (MSX2TH)
Interrupt = $0038

;; Sets the sound chip and the printer up.
;; Also: INITIO (MSX2TH)
InitializeIo = $003B

;; Gives the function keys their first texts.
;; Also: INIFNK (MSX2TH)
InitializeFunctionKeys = $003E

;; Turns the picture off.
;; Also: DISSCR (MSX2TH)
ScreenOff = $0041

;; Turns the picture on.
;; Also: ENASCR (MSX2TH)
ScreenOn = $0044

;; Writes a register of the video chip.
;; Also: WRTVDP (MSX2TH)
WriteVdp = $0047

;; Reads a byte of video RAM.
;; Also: RDVRM (MSX2TH)
ReadVram = $004A

;; Writes a byte of video RAM.
;; Also: WRTVRM (MSX2TH)
WriteVram = $004D

;; Readies the video chip for reading.
;; Also: SETRD (MSX2TH)
SetVramRead = $0050

;; Readies the video chip for writing.
;; Also: SETWRT (MSX2TH)
SetVramWrite = $0053

;; Fills video RAM with a byte.
;; Also: FILVRM (MSX2TH)
FillVram = $0056

;; Copies video RAM to memory.
;; Also: LDIRMV (MSX2TH)
CopyFromVram = $0059

;; Copies memory to video RAM.
;; Also: LDIRVM (MSX2TH)
CopyToVram = $005C

;; Changes the screen's mode.
;; Also: CHGMOD (MSX2TH)
SetScreenMode = $005F

;; Puts the colors on the screen.
;; Also: CHGCLR (MSX2TH)
SetColors = $0062

;; The non-maskable interrupt.
;; Also: NMI (MSX2TH)
Nmi = $0066

;; Clears all the sprites.
;; Also: CLRSPR (MSX2TH)
ClearSprites = $0069

;; Sets screen 0 up, 40 characters to a line.
;; Also: INITXT (MSX2TH)
StartScreen0 = $006C

;; Sets screen 1 up, 32 characters to a line.
;; Also: INIT32 (MSX2TH)
StartScreen1 = $006F

;; Sets screen 2 up, 256 by 192 pixels.
;; Also: INIGRP (MSX2TH)
StartScreen2 = $0072

;; Sets screen 3 up, 64 by 48 blocks.
;; Also: INIMLT (MSX2TH)
StartScreen3 = $0075

;; Sets only the video chip to screen 0.
;; Also: SETTXT (MSX2TH)
SetScreen0 = $0078

;; Sets only the video chip to screen 1.
;; Also: SETT32 (MSX2TH)
SetScreen1 = $007B

;; Sets only the video chip to screen 2.
;; Also: SETGRP (MSX2TH)
SetScreen2 = $007E

;; Sets only the video chip to screen 3.
;; Also: SETMLT (MSX2TH)
SetScreen3 = $0081

;; Finds a sprite's pattern.
;; Also: CALPAT (MSX2TH)
SpritePatternAddress = $0084

;; Finds a sprite's entry in the sprite table.
;; Also: CALATR (MSX2TH)
SpriteAddress = $0087

;; Gets the bytes in a sprite's pattern.
;; Also: GSPSIZ (MSX2TH)
SpriteSize = $008A

;; Draws a character on a graphic screen.
;; Also: GRPPRT (MSX2TH)
GraphicCharacterOut = $008D

;; Silences the sound chip and empties the queues of `PLAY`.
;; Also: GICINI (MSX2TH)
InitializeSound = $0090

;; Writes a register of the sound chip.
;; Also: WRTPSG (MSX2TH)
WritePsg = $0093

;; Reads a register of the sound chip.
;; Also: RDPSG (MSX2TH)
ReadPsg = $0096

;; Starts the music that waits in the queues.
;; Also: STRTMS (MSX2TH)
StartMusic = $0099

;; Asks whether a key waits to be read.
;; Also: CHSNS (MSX2TH)
KeyWaiting = $009C

;; Waits for a key.
;; Also: CHGET (MSX2TH)
CharacterIn = $009F

;; Puts a character on the screen.
;; Also: CHPUT (MSX2TH)
CharacterOut = $00A2

;; Prints a character.
;; Also: LPTOUT (MSX2TH)
PrinterOut = $00A5

;; Asks whether the printer is ready.
;; Also: LPTSTT (MSX2TH)
PrinterReady = $00A8

;; Follows the two bytes of a graphic character.
;; Also: CNVCHR (MSX2TH)
ConvertCharacter = $00AB

;; Has a line of a program typed.
;; Also: PINLIN (MSX2TH)
ReadProgramLine = $00AE

;; Has a line typed.
;; Also: INLIN (MSX2TH)
ReadLine = $00B1

;; Shows a question mark and has a line typed.
;; Also: QINLIN (MSX2TH)
ReadLineAfterQuestion = $00B4

;; Asks whether CTRL and STOP are down.
;; Also: BREAKX (MSX2TH)
BreakPressed = $00B7

;; Acts on STOP and CTRL+STOP.
;; Also: ISCNTC (MSXTDB)
CheckBreak = $00BA

;; Acts on STOP and CTRL+STOP while BASIC is in a statement.
;; Also: CKCNTC (MSXTDB)
CheckBreakRunning = $00BD

;; Beeps.
;; Also: BEEP (MSX2TH)
Beep = $00C0

;; Clears the screen.
;; Also: CLS (MSX2TH)
ClearScreen = $00C3

;; Moves the cursor.
;; Also: POSIT (MSX2TH)
MoveCursor = $00C6

;; Shows the function keys again if they were shown.
;; Also: FNKSB (MSX2TH)
RefreshFunctionKeys = $00C9

;; Takes the function keys off the bottom line.
;; Also: ERAFNK (MSX2TH)
HideFunctionKeys = $00CC

;; Shows the function keys on the bottom line.
;; Also: DSPFNK (MSX2TH)
ShowFunctionKeys = $00CF

;; Goes back to the last text screen.
;; Also: TOTEXT (MSX2TH)
TextScreen = $00D2

;; Reads a joystick or the cursor keys.
;; Also: GTSTCK (MSX2TH)
JoystickDirection = $00D5

;; Reads a joystick's button or the space bar.
;; Also: GTTRIG (MSX2TH)
JoystickButton = $00D8

;; Reads a touch pad.
;; Also: GTPAD (MSX2TH)
TouchPad = $00DB

;; Reads a paddle.
;; Also: GTPDL (MSX2TH)
Paddle = $00DE

;; Starts the cassette and finds a header.
;; Also: TAPION (MSX2TH)
StartTapeRead = $00E1

;; Reads a byte from tape.
;; Also: TAPIN (MSX2TH)
ReadTape = $00E4

;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $00E7

;; Starts the cassette and writes a header.
;; Also: TAPOON (MSX2TH)
StartTapeWrite = $00EA

;; Writes a byte to tape.
;; Also: TAPOUT (MSX2TH)
WriteTape = $00ED

;; Stops the cassette after writing.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite = $00F0

;; Starts or stops the cassette's motor.
;; Also: STMOTR (MSX2TH)
SetMotor = $00F3

;; Gets the room in a queue.
;; Also: LFTQ (MSXTDB)
QueueRoom = $00F6

;; Puts a byte in a queue.
;; Also: PUTQ (MSXTDB)
PutInQueue = $00F9

;; Moves the current pixel right.
;; Also: RIGHTC (MSXTDB)
MoveRight = $00FC

;; Moves the current pixel left.
;; Also: LEFTC (MSXTDB)
MoveLeft = $00FF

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

; The MSX turbo R's own.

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
