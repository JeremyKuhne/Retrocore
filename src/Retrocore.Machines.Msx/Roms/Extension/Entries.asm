; retrocore: style=strict

;; The entries of the extension ROM (the sub ROM) of an MSX2 and later: the restarts, and a jump table that all of these
;; computers have at the same addresses.
;;
;; The BIOS and BASIC in the main ROM call them, and so may programs, by <Bios::CallSlot> with the slot in
;; <ExtensionSlot>. The ROM is then in page 0 in place of the main one, whose routines <CallMain> reaches.

;; The entries. Those with a <Bios> entry's work have its old name in MSX2TH too: CHGMOD, INITXT, INIT32, INIGRP,
;; INIMLT, SETTXT, SETT32, SETGRP, SETMLT, CLRSPR, CALPAT, CALATR, GSPSIZ, WRTVRM, RDVRM, CHGCLR, DSPFNK, WRTVDP and
;; BEEP.
.scope Extension

;; Marks an extension ROM.
Mark:
    .byte "CD"

;; The addresses of the routines that a cartridge's ROM has: what runs at the start, its `CALL` statements, and its
;; device. The restarts are in the place of the rest.
Header:
    .word Initialize
    .word CallStatement
    .word MemoryDevice

;; Checks a character of BASIC's text, and fetches the next one: <::CheckNextCharacter>.
CheckNextCharacter:
    JP ::CheckNextCharacter
    .res 5

;; Fetches the next character of BASIC's text: <::GetNextCharacter>.
GetNextCharacter:
    JP ::GetNextCharacter
    .res 1

;; Writes a byte in any slot: <::WriteSlot>.
WriteSlot:
    JP ::WriteSlot
    .res 1

;; Outputs a character to the screen, the printer or a file: <::OutputCharacter>.
OutputCharacter:
    JP ::OutputCharacter
    .res 1

;; Calls a routine in the main ROM: <::CallSlot>.
CallSlot:
    JP ::CallSlot
    .res 1

;; Compares HL and DE.
;; In: HL, DE = the numbers
;; Out: zero = set if they are equal, carry = set if HL is the smaller; A is changed
;; Keeps: BC, DE, HL
CompareWords:
    LD A,H
    SUB D
    RET NZ
    LD A,L
    SUB E
    RET
    .res 2

;; Evaluates a number up to 255 in BASIC's text: <::EvaluateByte>.
EvaluateByte:
    JP ::EvaluateByte
    .res 3

;; Unused.
Unused2E:

    .if MODEL != MODEL_FSA1WX
    .res 2
    .else
    .byte $00
    POP AF
    .endif

;; Calls a routine in the main ROM, named after the `RST`: <::CallSlotInline>.
CallSlotInline:
    JP ::CallSlotInline

;; Unused.
Unused33:
    .if MODEL != MODEL_FSA1WX
    .res 5
    .else
    .byte $01,$1E,$80,$01,$1E
    .endif

; retrocore: ignore=keeps:AF,keeps:BC,keeps:DE,keeps:HL -- the POPs load the other registers
;; An interrupt while this ROM is in page 0: the main ROM's <Bios::Interrupt> handles it.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc Interrupt
    EX AF,AF'
    EXX
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    EX AF,AF'
    EXX
    PUSH IX
    PUSH IY
    LD IX,Bios::Interrupt
    LD IY,[ExpandedSlots - 1]
    CALL CheckBreakRunning::Go
    POP IY
    POP IX
    EX AF,AF'
    EXX
    POP HL
    POP DE
    POP BC
    POP AF
    EX AF,AF'
    EXX
    EI
    RETI
.endproc

;; Unused.
Unused5E:
    .if MODEL != MODEL_FSA1WX
    .res 8
    .else
    .byte $91,$1B,$B9,$20,$06,$CD,$34,$0E
    .endif

;; The non-maskable interrupt: programs may hook it.
Nmi:
    JP HookNmi

;; Runs `PAINT` on the bitmap screens: <::PaintStatement>.
PaintStatement:
    EI
    JP ::PaintStatement

;; Runs `PSET` and `PRESET` on the bitmap screens: <::PsetStatement>.
PsetStatement:
    EI
    JP ::PsetStatement

;; Evaluates a color to draw in: <::EvaluateDrawColor>.
EvaluateDrawColor:
    EI
    JP ::EvaluateDrawColor

;; Runs `LINE` on the bitmap screens: <::LineStatement>.
LineStatement:
    EI
    JP ::LineStatement

;; Runs `LINE` with `BF` after its points: <::LineStatement::FilledBox>.
LineFilledBox:
    EI
    JP ::LineStatement::FilledBox

;; Runs `LINE` with nothing after its points: <::LineStatement::Line>.
LineLine:
    EI
    JP ::LineStatement::Line

;; Runs `LINE` with `B` after its points: <::LineStatement::Box>.
LineBox:
    EI
    JP ::LineStatement::Box

;; Draws a line on a bitmap screen: <::DrawBox::DrawLine>.
DrawLine:
    EI
    JP ::DrawBox::DrawLine

;; Draws a character on a bitmap screen: <::GraphicCharacterOut>.
;; Also: GRPRT (MSX2TH)
GraphicCharacterOut:
    EI
    JP ::GraphicCharacterOut

;; Brings a point onto the screen: <::ClipPoint>.
ClipPoint:
    EI
    JP ::ClipPoint

;; Makes a point the current pixel: <::SelectPixel>.
SelectPixel:
    EI
    JP ::SelectPixel

;; Reads the current pixel: <::ReadPixel>.
ReadPixel:
    EI
    JP ::ReadPixel

;; Sets the color to draw in: <::SetDrawColor>.
SetDrawColor:
    EI
    JP ::SetDrawColor

;; Draws the current pixel: <::SetPixel>.
SetPixel:
    EI
    JP ::SetPixel

;; Moves the current pixel right unless it is at the edge: <::MoveRightInside>.
MoveRightInside:
    EI
    JP ::MoveRightInside

;; Moves the current pixel right: <::MoveRight>.
MoveRight:
    EI
    JP ::MoveRight

;; Moves the current pixel left unless it is at the edge: <::MoveLeftInside>.
MoveLeftInside:
    EI
    JP ::MoveLeftInside

;; Moves the current pixel left: <::MoveLeft>.
MoveLeft:
    EI
    JP ::MoveLeft

;; Moves the current pixel down unless it is at the bottom: <::MoveDownInside>.
MoveDownInside:
    EI
    JP ::MoveDownInside

;; Moves the current pixel down: <::MoveDown>.
MoveDown:
    EI
    JP ::MoveDown

;; Moves the current pixel up unless it is at the top: <::MoveUpInside>.
MoveUpInside:
    EI
    JP ::MoveUpInside

;; Moves the current pixel up: <::MoveUp>.
MoveUp:
    EI
    JP ::MoveUp

;; Paints to the right of the current pixel: <::PaintRight>.
PaintRight:
    EI
    JP ::PaintRight

;; Paints to the left of the current pixel: <::PaintLeft>.
PaintLeft:
    EI
    JP ::PaintLeft

;; Draws a box on a bitmap screen: <::DrawBox>.
;; Also: NVBXLN (MSX2TH)
DrawBox:
    EI
    JP ::DrawBox

;; Draws a filled box on a bitmap screen: <::FillBox>.
;; Also: NVBXFL (MSX2TH)
FillBox:
    EI
    JP ::FillBox

;; Sets the screen's mode: <::SetScreenMode>.
SetScreenMode:
    EI
    JP ::SetScreenMode

;; Starts screen 0: <::StartScreen0>.
StartScreen0:
    EI
    JP ::StartScreen0

;; Starts screen 1: <::StartScreen1>.
StartScreen1:
    EI
    JP ::StartScreen1

;; Starts screen 2: <::StartScreen2>.
StartScreen2:
    EI
    JP ::StartScreen2

;; Starts screen 3: <::StartScreen3>.
StartScreen3:
    EI
    JP ::StartScreen3

;; Sets the video chip's registers for screen 0: <::SetScreen0>.
SetScreen0:
    EI
    JP ::SetScreen0

;; Sets the video chip's registers for screen 1: <::SetScreen1>.
SetScreen1:
    EI
    JP ::SetScreen1

;; Sets the video chip's registers for screen 2: <::SetScreen2>.
SetScreen2:
    EI
    JP ::SetScreen2

;; Sets the video chip's registers for screen 3: <::SetScreen3>.
SetScreen3:
    EI
    JP ::SetScreen3

;; Clears the sprites: <::ClearSprites>.
ClearSprites:
    EI
    JP ::ClearSprites

;; Gets the address of a sprite's pattern: <::SpritePatternAddress>.
SpritePatternAddress:
    EI
    JP ::SpritePatternAddress

;; Gets the address of a sprite's attributes: <::SpriteAddress>.
SpriteAddress:
    EI
    JP ::SpriteAddress

;; Gets the size of the sprites' patterns: <::SpriteSize>.
SpriteSize:
    EI
    JP ::SpriteSize

;; Gets a character's pattern: <::GetCharacterPattern>.
;; Also: GETPAT (MSX2TH)
GetCharacterPattern:
    EI
    JP ::GetCharacterPattern

;; Writes a byte of video RAM: <::WriteVram>.
WriteVram:
    EI
    JP ::WriteVram

;; Reads a byte of video RAM: <::ReadVram>.
ReadVram:
    EI
    JP ::ReadVram

;; Sets the screen's colors: <::SetColors>.
SetColors:
    EI
    JP ::SetColors

;; Clears the screen: <::ClearScreen>.
;; Also: CLSSUB (MSX2TH)
ClearScreen:
    EI
    JP ::ClearScreen

;; Clears a text screen: <::ClearTextScreen>.
ClearTextScreen:
    EI
    JP ::ClearTextScreen

;; Shows the function keys: <::ShowFunctionKeys>.
ShowFunctionKeys:
    EI
    JP ::ShowFunctionKeys

;; Deletes a line of a text screen: <::DeleteLine>.
DeleteLine:
    EI
    JP ::DeleteLine

;; Inserts a line on a text screen: <::InsertLine>.
InsertLine:
    EI
    JP ::InsertLine

;; Writes a character to a text screen: <::WriteCharacter>.
WriteCharacter:
    EI
    JP ::WriteCharacter

;; Writes a register of the video chip: <::WriteVdp>.
WriteVdp:
    EI
    JP ::WriteVdp

;; Reads a status register of the video chip: <::ReadVdpStatus>.
;; Also: VDPSTA (MSX2TH)
ReadVdpStatus:
    EI
    JP ::ReadVdpStatus

;; Changes to the next alphabet of the keyboard, for the kana key: `::StartKana`. The Philips has none, and returns.
StartKana:
    .if MODEL < MODEL_FSA1WX
    RET
    RET
    RET
    RET
    .else
    EI
    JP ::StartKana
    .endif

;; Types a key as a letter of kana, spelled in Latin letters: `::TypeKana`.
TypeKana:
    .if MODEL < MODEL_FSA1WX
    RET
    RET
    RET
    RET
    .else
    EI
    JP ::TypeKana
    .endif

;; Switches the pages shown and drawn on: <::SetPage>.
;; Also: SETPAG (MSX2TH)
SetPage:
    EI
    JP ::SetPage

;; Sets the palette to the machine's own colors: <::InitializePalette>.
;; Also: INIPLT (MSX2TH)
InitializePalette:
    EI
    JP ::InitializePalette

;; Takes the palette from the video RAM's copy: <::RestorePalette>.
;; Also: RSTPLT (MSX2TH)
RestorePalette:
    EI
    JP ::RestorePalette

;; Reads a color of the palette: <::ReadPalette>.
;; Also: GETPLT (MSX2TH)
ReadPalette:
    EI
    JP ::ReadPalette

;; Sets a color of the palette: <::SetPalette>.
;; Also: SETPLT (MSX2TH)
SetPalette:
    EI
    JP ::SetPalette

;; Runs `PUT SPRITE` for the new kind of sprites: <::PutSpriteStatement>.
PutSpriteStatement:
    EI
    JP ::PutSpriteStatement

;; Runs `COLOR`: <::ColorStatement>.
ColorStatement:
    EI
    JP ::ColorStatement

;; Runs `SCREEN`: <::ScreenStatement>.
ScreenStatement:
    EI
    JP ::ScreenStatement

;; Runs `WIDTH`: <::WidthStatement>.
WidthStatement:
    EI
    JP ::WidthStatement

;; Runs `VDP()=`: <::VdpStatement>.
VdpStatement:
    EI
    JP ::VdpStatement

;; Gets `VDP()`: <::VdpFunction>.
VdpFunction:
    EI
    JP ::VdpFunction

;; Runs `BASE()=`: <::BaseStatement>.
BaseStatement:
    EI
    JP ::BaseStatement

;; Gets `BASE()`: <::BaseFunction>.
BaseFunction:
    EI
    JP ::BaseFunction

;; Runs `VPOKE`: <::VpokeStatement>.
VpokeStatement:
    EI
    JP ::VpokeStatement

;; Gets `VPEEK`: <::VpeekFunction>.
VpeekFunction:
    EI
    JP ::VpeekFunction

;; Runs `SET`: <::SetStatement>.
SetStatement:
    EI
    JP ::SetStatement

;; Makes the sound of `BEEP`: <::Beep>.
Beep:
    EI
    JP ::Beep

;; Shows BASIC's prompt: <::ShowPrompt>.
;; Also: PROMPT (MSX2TH)
ShowPrompt:
    EI
    JP ::ShowPrompt

;; Starts the screen that the clock's memory has the settings of: <::StartScreen>.
StartScreen:
    EI
    JP ::StartScreen

;; Shows BASIC's title: <::ShowTitle>.
ShowTitle:
    EI
    JP ::ShowTitle

;; Runs `COPY` for the screen: <::CopyStatement>.
CopyStatement:
    EI
    JP ::CopyStatement

;; Copies a rectangle of the screen to another place: <::CopyScreenToScreen>.
;; Also: BLTVV (MSX2TH)
CopyScreenToScreen:
    EI
    JP ::CopyScreenToScreen

;; Copies a rectangle from memory to the screen: <::CopyArrayToScreen>.
;; Also: BLTVM (MSX2TH)
CopyArrayToScreen:
    EI
    JP ::CopyArrayToScreen

;; Copies a rectangle of the screen to memory: <::CopyScreenToArray>.
;; Also: BLTMV (MSX2TH)
CopyScreenToArray:
    EI
    JP ::CopyScreenToArray

;; Copies a rectangle from a disk file to the screen: <::CopyFileToScreen>.
;; Also: BLTVD (MSX2TH)
CopyFileToScreen:
    EI
    JP ::CopyFileToScreen

;; Copies a rectangle of the screen to a disk file: <::CopyScreenToFile>.
;; Also: BLTDV (MSX2TH)
CopyScreenToFile:
    EI
    JP ::CopyScreenToFile

;; Copies a disk file to memory: <::CopyFileToArray>.
;; Also: BLTMD (MSX2TH)
CopyFileToArray:
    EI
    JP ::CopyFileToArray

;; Copies memory to a disk file: <::CopyArrayToFile>.
;; Also: BLTDM (MSX2TH)
CopyArrayToFile:
    EI
    JP ::CopyArrayToFile

;; Reads the light pen, a mouse or a trackball: <::ReadPointer>.
;; Also: NEWPAD (MSX2TH)
ReadPointer:
    EI
    JP ::ReadPointer

;; Runs `GET` and `PUT` for the clock and kanji: <::GetOrPutStatement>.
GetOrPutStatement:
    EI
    JP ::GetOrPutStatement

;; Sets the screen's mode, and the palette to the machine's own colors: <::ChangeScreenMode>.
;; Also: CHGMDP (MSX2TH)
ChangeScreenMode:
    EI
    JP ::ChangeScreenMode

;; Unused.
Unused1B9:
    EI
    JP $0000

;; Draws a character of the kanji character ROM on a bitmap screen: <::PutKanji>.
;; Also: KNJPRT (MSX2TH)
PutKanji:
    EI
    JP ::PutKanji

.assert * = $01C1, "The table's length is fixed."
.endscope
