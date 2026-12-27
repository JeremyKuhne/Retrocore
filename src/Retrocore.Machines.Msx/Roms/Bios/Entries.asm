; retrocore: style=strict

;; The MSX BIOS: the restarts and the jump table that every MSX has at the same addresses, so that a program for one
;; runs on all of them.
;;
;; The table also holds what a program needs to know of its MSX: the font's address, the video chip's ports, and
;; at <Bios::Version> its keyboard, character set and frame rate.

;; The entries.
.scope Bios

;; Starts the computer: <::Start>. The Z80 begins here at a reset.
;; Also: CHKRAM (MSX2TH)
CheckRam:
    DI
    .if MODEL < MODEL_FSA1ST
    JP ::Start
    .else
    JP ::StartProcessors
    .endif

;; The address of the character font, <Font>.
FontTable:
    .word Font

;; The port a program reads video RAM at.
VdpReadPort:
    .byte VdpData

;; The port a program writes video RAM at.
VdpWritePort:
    .byte VdpData

;; Checks that the character at HL is the one after the `RST`, and goes on as <Bios::NextCharacter>:
;; <CheckCharacter>.
;; Also: SYNCHR (MSX2TH)
CheckCharacter:
    JP ::CheckCharacter
    .byte $00

;; Reads a byte in any slot: <::ReadSlot>.
;; Also: RDSLT (MSX2TH)
ReadSlot:
    JP ::ReadSlot
    .byte $00

;; Reads the next character of BASIC's text: <::NextCharacter>.
;; Also: CHRGTR (MSX2TH)
NextCharacter:
    JP ::NextCharacter
    .byte $00

;; Writes a byte in any slot: <::WriteSlot>.
;; Also: WRSLT (MSX2TH)
WriteSlot:
    JP ::WriteSlot
    .byte $00

;; Outputs a character to the screen, the printer or a file: <::OutputCharacter>.
;; Also: OUTDO (MSX2TH)
OutputCharacter:
    JP ::OutputCharacter
    .byte $00

;; Calls a routine in any slot: <::CallSlot>.
;; Also: CALSLT (MSX2TH)
CallSlot:
    .if MODEL < MODEL_NMS8250
    JP ::CallSlot
    .else
    JP ::ReadSlot::ToCallSlot
    .endif
    .byte $00

;; Compares HL and DE: <::CompareWords>.
;; Also: DCOMPR (MSX2TH)
CompareWords:
    JP ::CompareWords
    .byte $00

;; Puts a slot in one of the four pages: <::SelectSlot>.
;; Also: ENASLT (MSX2TH)
SelectSlot:
    JP ::SelectSlot
    .byte $00

;; Sets the flags for the type of the value in <Accumulator>: <::GetValueType>.
;; Also: GETYPR (MSX2TH)
GetValueType:
    JP ::GetValueType

;; What kind of MSX this is. The first byte has the character set in bits 0 to 3 (1 is the international one), the order
;; of a date in bits 4 to 6 (1 is month, day, year, and 2 day, month, year), and bit 7 set for a frame of 50 Hz. The
;; second has the keyboard in bits 0 to 3 (1 is the international one, and 3 the British) and BASIC's version in the
;; rest. The third is the MSX's generation: 0 for the first, 1 for the MSX2, 2 for the MSX2+ and 3 for the turbo R.
;; Japan is 0 in all of the first two bytes' fields.
Version:
    .if MODEL = MODEL_CX5M
    .byte $A1, $13, 0
    .elseif MODEL = MODEL_NMS8250
    .byte $91, $11, 1
    .elseif MODEL = MODEL_FSA1WX
    .byte $00, $00, 2
    .elseif MODEL = MODEL_FSA1ST
    .byte $00, $00, 3
    .else
    .byte $11, $11, 0
    .endif
    .byte 0, 0

;; Calls a routine in any slot, both named after the `RST`: <::CallSlotInline>.
;; Also: CALLF (MSX2TH)
CallSlotInline:
    JP ::CallSlotInline

;; Unused.
Unused33:
    .res 5

;; Every interrupt comes here: <::Interrupt>.
;; Also: KEYINT (MSX2TH)
Interrupt:
    JP ::Interrupt

;; Sets the sound chip and the printer up: <::InitializeIo>.
;; Also: INITIO (MSX2TH)
InitializeIo:
    JP ::InitializeIo

;; Gives the function keys their first texts: <::InitializeFunctionKeys>.
;; Also: INIFNK (MSX2TH)
InitializeFunctionKeys:
    JP ::InitializeFunctionKeys

;; Turns the picture off: <::ScreenOff>.
;; Also: DISSCR (MSX2TH)
ScreenOff:
    JP ::ScreenOff

;; Turns the picture on: <::ScreenOn>.
;; Also: ENASCR (MSX2TH)
ScreenOn:
    JP ::ScreenOn

;; Writes a register of the video chip: <::WriteVdp>.
;; Also: WRTVDP (MSX2TH)
WriteVdp:
    JP ::WriteVdp

;; Reads a byte of video RAM: <::ReadVram>.
;; Also: RDVRM (MSX2TH)
ReadVram:
    JP ::ReadVram

;; Writes a byte of video RAM: <::WriteVram>.
;; Also: WRTVRM (MSX2TH)
WriteVram:
    JP ::WriteVram

;; Readies the video chip for reading: <::SetVramRead>.
;; Also: SETRD (MSX2TH)
SetVramRead:
    JP ::SetVramRead

;; Readies the video chip for writing: <::SetVramWrite>.
;; Also: SETWRT (MSX2TH)
SetVramWrite:
    JP ::SetVramWrite

;; Fills video RAM with a byte: <::FillVram>.
;; Also: FILVRM (MSX2TH)
FillVram:
    .if MODEL < MODEL_NMS8250
    JP ::FillVram
    .else
    JP ::FillVram::First16K
    .endif

;; Copies video RAM to memory: <::CopyFromVram>.
;; Also: LDIRMV (MSX2TH)
CopyFromVram:
    JP ::CopyFromVram

;; Copies memory to video RAM: <::CopyToVram>.
;; Also: LDIRVM (MSX2TH)
CopyToVram:
    JP ::CopyToVram

;; Changes the screen's mode: <::SetScreenMode>.
;; Also: CHGMOD (MSX2TH)
SetScreenMode:
    JP ::SetScreenMode

;; Puts the colors on the screen: <::SetColors>.
;; Also: CHGCLR (MSX2TH)
SetColors:
    JP ::SetColors
    .byte $00

;; The non-maskable interrupt: <::NonMaskableInterrupt>.
;; Also: NMI (MSX2TH)
Nmi:
    JP ::NonMaskableInterrupt

;; Clears all the sprites: <::ClearSprites>.
;; Also: CLRSPR (MSX2TH)
ClearSprites:
    JP ::ClearSprites

;; Sets screen 0 up, 40 characters to a line, or 80 in an MSX2 and after: <::StartScreen0>.
;; Also: INITXT (MSX2TH)
StartScreen0:
    JP ::StartScreen0

;; Sets screen 1 up, 32 characters to a line: <::StartScreen1>.
;; Also: INIT32 (MSX2TH)
StartScreen1:
    JP ::StartScreen1

;; Sets screen 2 up, 256 by 192 pixels: <::StartScreen2>.
;; Also: INIGRP (MSX2TH)
StartScreen2:
    JP ::StartScreen2

;; Sets screen 3 up, 64 by 48 blocks: <::StartScreen3>.
;; Also: INIMLT (MSX2TH)
StartScreen3:
    JP ::StartScreen3

;; Sets only the video chip to screen 0: <::SetScreen0>.
;; Also: SETTXT (MSX2TH)
SetScreen0:
    JP ::SetScreen0

;; Sets only the video chip to screen 1: <::SetScreen1>.
;; Also: SETT32 (MSX2TH)
SetScreen1:
    JP ::SetScreen1

;; Sets only the video chip to screen 2: <::SetScreen2>.
;; Also: SETGRP (MSX2TH)
SetScreen2:
    JP ::SetScreen2

;; Sets only the video chip to screen 3: <::SetScreen3>.
;; Also: SETMLT (MSX2TH)
SetScreen3:
    JP ::SetScreen3

;; Finds a sprite's pattern: <::SpritePatternAddress>.
;; Also: CALPAT (MSX2TH)
SpritePatternAddress:
    JP ::SpritePatternAddress

;; Finds a sprite's entry in the sprite table: <::SpriteAddress>.
;; Also: CALATR (MSX2TH)
SpriteAddress:
    JP ::SpriteAddress

;; Gets the bytes in a sprite's pattern: <::SpriteSize>.
;; Also: GSPSIZ (MSX2TH)
SpriteSize:
    JP ::SpriteSize

;; Draws a character on a graphic screen: <::GraphicCharacterOut>.
;; Also: GRPPRT (MSX2TH)
GraphicCharacterOut:
    JP ::GraphicCharacterOut

;; Silences the sound chip and empties the queues of `PLAY`: <::InitializeSound>.
;; Also: GICINI (MSX2TH)
InitializeSound:
    JP ::InitializeSound

;; Writes a register of the sound chip: <::WritePsg>.
;; Also: WRTPSG (MSX2TH)
WritePsg:
    JP ::WritePsg

;; Reads a register of the sound chip: <::ReadPsg>.
;; Also: RDPSG (MSX2TH)
ReadPsg:
    JP ::ReadPsg

;; Starts the music that waits in the queues: <::StartMusic>.
;; Also: STRTMS (MSX2TH)
StartMusic:
    JP ::StartMusic

;; Asks whether a key waits to be read: <::KeyWaiting>.
;; Also: CHSNS (MSX2TH)
KeyWaiting:
    JP ::KeyWaiting

;; Waits for a key: <::CharacterIn>.
;; Also: CHGET (MSX2TH)
CharacterIn:
    JP ::CharacterIn

;; Puts a character on the screen: <::CharacterOut>.
;; Also: CHPUT (MSX2TH)
CharacterOut:
    JP ::CharacterOut

;; Prints a character: <::PrinterOut>.
;; Also: LPTOUT (MSX2TH)
PrinterOut:
    JP ::PrinterOut

;; Asks whether the printer is ready: <::PrinterReady>.
;; Also: LPTSTT (MSX2TH)
PrinterReady:
    JP ::PrinterReady

;; Follows the two bytes of a graphic character: <::ConvertCharacter>.
;; Also: CNVCHR (MSX2TH)
ConvertCharacter:
    JP ::ConvertCharacter

;; Has a line of a program typed: <::ReadProgramLine>.
;; Also: PINLIN (MSX2TH)
ReadProgramLine:
    JP ::ReadProgramLine

;; Has a line typed: <::ReadLine>.
;; Also: INLIN (MSX2TH)
ReadLine:
    JP ::ReadLine

;; Shows a question mark and has a line typed: <::ReadLineAfterQuestion>.
;; Also: QINLIN (MSX2TH)
ReadLineAfterQuestion:
    JP ::ReadLineAfterQuestion

;; Asks whether CTRL and STOP are down: <::BreakPressed>.
;; Also: BREAKX (MSX2TH)
BreakPressed:
    JP ::BreakPressed

;; Acts on STOP and CTRL+STOP: <::CheckBreak>.
;; Also: ISCNTC (MSXTDB)
CheckBreak:
    JP ::CheckBreak

;; Acts on STOP and CTRL+STOP while BASIC is in a statement: <::CheckBreakRunning>.
;; Also: CKCNTC (MSXTDB)
CheckBreakRunning:
    JP ::CheckBreakRunning

;; Beeps: <::Beep>.
;; Also: BEEP (MSX2TH)
Beep:
    JP ::Beep

;; Clears the screen: <::ClearScreen>.
;; Also: CLS (MSX2TH)
ClearScreen:
    JP ::ClearScreen

;; Moves the cursor: <::MoveCursor>.
;; Also: POSIT (MSX2TH)
MoveCursor:
    JP ::MoveCursor

;; Shows the function keys again if they were shown: <::RefreshFunctionKeys>.
;; Also: FNKSB (MSX2TH)
RefreshFunctionKeys:
    JP ::RefreshFunctionKeys

;; Takes the function keys off the bottom line: <::HideFunctionKeys>.
;; Also: ERAFNK (MSX2TH)
HideFunctionKeys:
    JP ::HideFunctionKeys

;; Shows the function keys on the bottom line: <::ShowFunctionKeys>.
;; Also: DSPFNK (MSX2TH)
ShowFunctionKeys:
    JP ::ShowFunctionKeys

;; Goes back to the last text screen: <::TextScreen>.
;; Also: TOTEXT (MSX2TH)
TextScreen:
    JP ::TextScreen

;; Reads a joystick or the cursor keys: <::JoystickDirection>.
;; Also: GTSTCK (MSX2TH)
JoystickDirection:
    JP ::JoystickDirection

;; Reads a joystick's button or the space bar: <::JoystickButton>.
;; Also: GTTRIG (MSX2TH)
JoystickButton:
    JP ::JoystickButton

;; Reads a touch pad: <::TouchPad>.
;; Also: GTPAD (MSX2TH)
TouchPad:
    JP ::TouchPad

;; Reads a paddle: <::Paddle>.
;; Also: GTPDL (MSX2TH)
Paddle:
    JP ::Paddle

;; Starts the cassette and finds a header. A turbo R, without a cassette, fails.
;; Also: TAPION (MSX2TH)
StartTapeRead:
    .if MODEL < MODEL_FSA1ST
    JP ::StartTapeRead
    .else
    JP ::NoCassette
    .endif

;; Reads a byte from tape. A turbo R, without a cassette, fails.
;; Also: TAPIN (MSX2TH)
ReadTape:
    .if MODEL < MODEL_FSA1ST
    JP ::ReadTape
    .else
    JP ::NoCassette
    .endif

;; Stops the cassette after reading. A turbo R, without a cassette, fails.
;; Also: TAPIOF (MSX2TH)
StopTapeRead:
    .if MODEL < MODEL_FSA1ST
    JP ::StopTapeRead
    .else
    JP ::NoCassette
    .endif

;; Starts the cassette and writes a header. A turbo R, without a cassette, fails.
;; Also: TAPOON (MSX2TH)
StartTapeWrite:
    .if MODEL < MODEL_FSA1ST
    JP ::StartTapeWrite
    .else
    JP ::NoCassette
    .endif

;; Writes a byte to tape. A turbo R, without a cassette, fails.
;; Also: TAPOUT (MSX2TH)
WriteTape:
    .if MODEL < MODEL_FSA1ST
    JP ::WriteTape
    .else
    JP ::NoCassette
    .endif

;; Stops the cassette after writing. A turbo R, without a cassette, fails.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite:
    .if MODEL < MODEL_FSA1ST
    JP ::StopTapeWrite
    .else
    JP ::NoCassette
    .endif

;; Starts or stops the cassette's motor, but does nothing in a turbo R: <::SetMotor>.
;; Also: STMOTR (MSX2TH)
SetMotor:
    JP ::SetMotor

;; Gets the room in a queue: <::QueueRoom>.
;; Also: LFTQ (MSXTDB)
QueueRoom:
    JP ::QueueRoom

;; Puts a byte in a queue: <::PutInQueue>.
;; Also: PUTQ (MSXTDB)
PutInQueue:
    JP ::PutInQueue

;; Moves the current pixel right: <::MoveRight>.
;; Also: RIGHTC (MSXTDB)
MoveRight:
    JP ::MoveRight

;; Moves the current pixel left: <::MoveLeft>.
;; Also: LEFTC (MSXTDB)
MoveLeft:
    JP ::MoveLeft

;; Moves the current pixel up: <::MoveUp>.
;; Also: UPC (MSXTDB)
MoveUp:
    JP ::MoveUp

;; Moves the current pixel up unless it is at the top: <::MoveUpInside>.
;; Also: TUPC (MSXTDB)
MoveUpInside:
    JP ::MoveUpInside

;; Moves the current pixel down: <::MoveDown>.
;; Also: DOWNC (MSXTDB)
MoveDown:
    JP ::MoveDown

;; Moves the current pixel down unless it is at the bottom: <::MoveDownInside>.
;; Also: TDOWNC (MSXTDB)
MoveDownInside:
    JP ::MoveDownInside

;; Brings a point onto the screen: <::ClipPoint>.
;; Also: SCALXY (MSXTDB)
ClipPoint:
    JP ::ClipPoint

;; Makes a point the current pixel: <::SelectPixel>.
;; Also: MAPXYC (MSXTDB)
SelectPixel:
    JP ::SelectPixel

;; Gets the current pixel's address and mask: <::GetPixelPlace>.
;; Also: FETCHC (MSXTDB)
GetPixelPlace:
    JP ::GetPixelPlace

;; Sets the current pixel's address and mask: <::SetPixelPlace>.
;; Also: STOREC (MSXTDB)
SetPixelPlace:
    JP ::SetPixelPlace

;; Sets the color to draw in: <::SetDrawColor>.
;; Also: SETATR (MSXTDB)
SetDrawColor:
    JP ::SetDrawColor

;; Gets the current pixel's color: <::ReadPixel>.
;; Also: READC (MSXTDB)
ReadPixel:
    JP ::ReadPixel

;; Draws the current pixel: <::SetPixel>.
;; Also: SETC (MSXTDB)
SetPixel:
    JP ::SetPixel

;; Draws a row of pixels: <::SetPixels>.
;; Also: NSETCX (MSXTDB)
SetPixels:
    JP ::SetPixels

;; Gets the screen's aspect ratio: <::GetAspect>.
;; Also: GTASPC (MSXTDB)
GetAspect:
    JP ::GetAspect

;; Sets the border's color for `PAINT`: <::StartPaint>.
;; Also: PNTINI (MSXTDB)
StartPaint:
    JP ::StartPaint

;; Paints to the right up to the border: <::PaintRight>.
;; Also: SCANR (MSXTDB)
PaintRight:
    JP ::PaintRight

;; Paints to the left up to the border: <::PaintLeft>.
;; Also: SCANL (MSXTDB)
PaintLeft:
    JP ::PaintLeft

;; Turns the CAPS LOCK light on or off: <::SetCapsLight>.
;; Also: CHGCAP (MSX2TH)
SetCapsLight:
    JP ::SetCapsLight

;; Turns the one-bit sound output on or off: <::SetSoundBit>.
;; Also: CHGSND (MSX2TH)
SetSoundBit:
    JP ::SetSoundBit

;; Reads the primary slots' register: <::ReadPrimarySlots>.
;; Also: RSLREG (MSX2TH)
ReadPrimarySlots:
    JP ::ReadPrimarySlots

;; Writes the primary slots' register: <::WritePrimarySlots>.
;; Also: WSLREG (MSX2TH)
WritePrimarySlots:
    JP ::WritePrimarySlots

;; Reads the video chip's status: <::ReadVdpStatus>.
;; Also: RDVDP (MSX2TH)
ReadVdpStatus:
    JP ::ReadVdpStatus

;; Reads a row of the keyboard: <::ReadKeyRow>.
;; Also: SNSMAT (MSX2TH)
ReadKeyRow:
    JP ::ReadKeyRow

;; Reads or writes disk sectors, with a disk interface: <::DiskSectors>.
;; Also: PHYDIO (MSX2TH)
DiskSectors:
    JP ::DiskSectors

;; Formats a disk, with a disk interface: <::FormatDisk>.
;; Also: FORMAT (MSXTDB)
FormatDisk:
    JP ::FormatDisk

;; Asks whether output goes to a file: <::IsFileOutput>.
;; Also: ISFLIO (MSX2TH)
IsFileOutput:
    JP ::IsFileOutput

;; Prints a character, with tabs as spaces: <::PrintFormatted>.
;; Also: OUTDLP (MSX2TH)
PrintFormatted:
    JP ::PrintFormatted

;; Finds a voice's control block, past its counter: <::VoiceBuffer>.
;; Also: GETVCP (MSXTDB)
VoiceBuffer:
    JP ::VoiceBuffer

;; Finds a place in the control block of the voice `PLAY` works on: <::VoiceField>.
;; Also: GETVC2 (MSXTDB)
VoiceField:
    JP ::VoiceField

;; Forgets the keys typed: <::ClearKeyBuffer>.
;; Also: KILBUF (MSX2TH)
ClearKeyBuffer:
    JP ::ClearKeyBuffer

;; Calls a routine of BASIC from another slot: <::CallBasic>.
;; Also: CALBAS (MSX2TH)
CallBasic:
    JP ::CallBasic

.if MODEL < MODEL_NMS8250
;; Unused: later MSXs have more entries here.
UnusedEntries:
    .res 90
.else
;; Calls a routine of the extension ROM, for one that is called with IX on the stack: <::GoToExtension>.
;; Also: SUBROM (MSX2TH)
GoToExtension:
    JP ::GoToExtension

;; Calls a routine of the extension ROM: <::CallExtension>.
;; Also: EXTROM (MSX2TH)
CallExtension:
    JP ::CallExtension

;; Starts the extension ROMs, and then the cartridges: <::StartExtensions>.
StartExtensions:
    JP ::StartExtensions

;; Asks whether the screen's mode is a bitmap one of the MSX2's: <::CheckBitmapScreen>.
CheckBitmapScreen:
    JP ::CheckBitmapScreen

;; Erases from the cursor to its line's end: <::EraseToLineEnd>.
;; Also: EOL (MSX2TH)
EraseToLineEnd:
    JP ::EraseToLineEnd

;; Fills video RAM, all of it: <::FillVram>.
;; Also: BIGFIL (MSX2TH)
FillFullVram:
    JP ::FillVram

;; Readies the video chip for reading from anywhere in video RAM: <::SetFullVramRead>.
;; Also: NSETRD (MSX2TH)
SetFullVramRead:
    JP ::SetFullVramRead

;; Readies the video chip for writing anywhere in video RAM: <::SetFullVramWrite>.
;; Also: NSTWRT (MSX2TH)
SetFullVramWrite:
    JP ::SetFullVramWrite

;; Reads a byte anywhere in video RAM: <::ReadFullVram>.
;; Also: NRDVRM (MSX2TH)
ReadFullVram:
    JP ::ReadFullVram

;; Writes a byte anywhere in video RAM: <::WriteFullVram>.
;; Also: NWRVRM (MSX2TH)
WriteFullVram:
    JP ::WriteFullVram

.if MODEL >= MODEL_FSA1WX
;; Reads whether the computer had started before this reset: <::ReadResetStatus>.
;; Also: RDRES (MSXDP3)
ReadResetStatus:
    JP ::ReadResetStatus

;; Notes that the computer has started: <::WriteResetStatus>.
;; Also: WRRES (MSXDP3)
WriteResetStatus:
    JP ::WriteResetStatus
.endif

.if MODEL >= MODEL_FSA1ST
;; Changes the processor: <::ChangeProcessor>.
;; Also: CHGCPU (MSXTRH)
ChangeProcessor:
    JP ::ChangeProcessor

;; Asks which processor runs: <::GetProcessor>.
;; Also: GETCPU (MSXTRH)
GetProcessor:
    JP ::GetProcessor

;; Plays PCM sound from memory: <::PlayPcm>.
;; Also: PCMPLY (MSXTRH)
PlayPcm:
    JP ::PlayPcm

;; Records PCM sound in memory: <::RecordPcm>.
;; Also: PCMREC (MSXTRH)
RecordPcm:
    JP ::RecordPcm
.endif

;; Unused.
UnusedEntries:
    .if MODEL >= MODEL_FSA1ST
    .res 42, $00
    .elseif MODEL >= MODEL_FSA1WX
    .res 54, $00
    .else
    .res 60, $00
    .endif
.endif

.endscope
