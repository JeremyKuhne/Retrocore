; retrocore: style=strict

; The entries of the extension ROM of an MSX2 and later (its sub ROM), for the BIOS and the other ROMs that call it
; through <Bios::CallExtension>.

;; The extension ROM's entries, all in the ROM whose slot <ExtensionSlot> has. Each is an EI and a jump. Those with a
;; <Bios> entry's work have its old name too: CHGMOD, INITXT, INIT32, INIGRP, INIMLT, SETTXT, SETT32, SETGRP, SETMLT,
;; CLRSPR, DSPFNK, WRTVDP and BEEP.
.scope Extension

;; `PAINT` on the screens from 5 up: <PaintStatement>'s work there.
PaintStatement = $0069

;; `PSET` and `PRESET` on the screens from 5 up.
PsetStatement = $006D

;; `LINE` on the screens from 5 up.
LineStatement = $0075

;; Draws a line, on the screens from 5 up: <::DrawLine>'s work there. One end is at <GraphicX> and <GraphicY>.
;; In: BC, DE = the X and Y of the other end
;; Keeps: BC, DE, HL
DrawLine = $0085

;; Draws a character on the screens from 5 up.
;; In: A = the character
;; Also: GRPRT (MSX2TH)
GraphicCharacterOut = $0089

;; Makes a pixel the current one.
;; In: BC = X; DE = Y
SelectPixel = $0091

;; Reads the current pixel's color.
;; Out: A = the color
ReadPixel = $0095

;; Draws the current pixel in <DrawColor>.
SetPixel = $009D

;; Moves the current pixel right, on screen 3, unless it is at the edge.
;; Out: carry = set at the edge
MoveRightInside = $00A1

;; Moves the current pixel right, on screen 3.
MoveRight = $00A5

;; Moves the current pixel left unless it is at the edge.
;; Out: carry = set at the edge
MoveLeftInside = $00A9

;; Moves the current pixel left, on screen 3.
MoveLeft = $00AD

;; Moves the current pixel down unless it is at the bottom.
;; Out: carry = set at the bottom
MoveDownInside = $00B1

;; Moves the current pixel down, on screen 3.
MoveDown = $00B5

;; Moves the current pixel up unless it is at the top.
;; Out: carry = set at the top
MoveUpInside = $00B9

;; Moves the current pixel up, on screen 3.
MoveUp = $00BD

;; Paints to the right of the current pixel.
PaintRight = $00C1

;; Paints to the left of the current pixel.
PaintLeft = $00C5

;; Changes the screen's mode.
;; In: A = the mode, 0 to 8
SetScreenMode = $00D1

;; Sets screen 0 up.
StartScreen0 = $00D5

;; Sets screen 1 up.
StartScreen1 = $00D9

;; Sets screen 2 up.
StartScreen2 = $00DD

;; Sets screen 3 up.
StartScreen3 = $00E1

;; Sets only the video chip to screen 0.
SetScreen0 = $00E5

;; Sets only the video chip to screen 1.
SetScreen1 = $00E9

;; Sets only the video chip to screen 2.
SetScreen2 = $00ED

;; Sets only the video chip to screen 3.
SetScreen3 = $00F1

;; Clears all sprites.
ClearSprites = $00F5

;; Clears the screen in any mode.
;; Also: CLSSUB (MSX2TH)
ClearScreen = $0115

;; Clears a text screen.
ClearTextScreen = $0119

;; Shows the function keys' texts on the bottom line.
ShowFunctionKeys = $011D

;; Deletes a line of a text screen.
;; In: L = the row
DeleteLine = $0121

;; Inserts a line in a text screen.
;; In: L = the row
InsertLine = $0125

;; Writes a register of the video chip.
;; In: B = the value; C = the register
WriteVdp = $012D

;; Takes a key typed while kana are written in Roman letters, in the Japanese ROMs.
TypeKana = $0139

;; The PUT SPRITE statement, for the screens from 4 up.
PutSpriteStatement = $0151

;; The COLOR statement.
ColorStatement = $0155

;; The SCREEN statement.
ScreenStatement = $0159

;; The WIDTH statement.
WidthStatement = $015D

;; Sets VDP(n)=.
VdpStatement = $0161

;; The VDP function.
VdpFunction = $0165

;; Sets BASE(n)=.
BaseStatement = $0169

;; The BASE function.
BaseFunction = $016D

;; The VPOKE statement.
VpokeStatement = $0171

;; The VPEEK function.
VpeekFunction = $0175

;; The SET statements.
SetStatement = $0179

;; Beeps, with the sound `SET BEEP` chose.
Beep = $017D

;; Shows BASIC's prompt, `Ok` or the one `SET PROMPT` chose.
;; Also: PROMPT (MSX2TH)
ShowPrompt = $0181

;; Sets the screen up at the start, with what the clock chip kept.
StartScreen = $0185

;; Sets the screen up with what the clock chip kept, and shows the title.
ShowTitle = $0189

;; The COPY statements for the screen.
;; Out: carry = set if it is not one of them
CopyStatement = $018D

;; Reads a mouse or the light pen.
;; In: A = 8 to 19: what to read
;; Out: A = the answer
;; Also: NEWPAD (MSX2TH)
ReadPointer = $01AD

;; GET DATE, GET TIME and PUT KANJI.
;; Out: carry = set if it is not one of them
GetOrPutStatement = $01B1

;; Changes the screen's mode, with the first palette.
;; In: A = the mode, 0 to 8
;; Also: CHGMDP (MSX2TH)
ChangeScreenMode = $01B5

.endscope
