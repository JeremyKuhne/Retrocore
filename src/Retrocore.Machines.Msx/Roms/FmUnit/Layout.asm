; retrocore: style=strict

;; The programs that draw the screens: lists of <Drawing> operations, which <RunDrawing> runs.

;; The screen: its frames, the panel with the function keys and the music keyboard.
MonitorLayout:
    ScreenColor 1, 8, $78, $FF, $BE
    ScreenColor 4, $18, $7E, $F0, $7F

;; The box of INS. <SetModes> takes the corners from its first operation, as from the other boxes', and gives it another
;; color.
PlayBox:
    ScreenColor 3, $20, $84, $3F, $8C
    ScreenSmallText $E0, $0D, $85, "INS"
    ScreenSmallText $10, $24, $85, "play"

;; The box of DEL.
RecordBox:
    ScreenColor 3, $20, $90, $3F, $98
    ScreenSmallText $E0, $0D, $91, "DEL"
    ScreenSmallText $10, $27, $91, "rec"

;; The box of STOP.
StopBox:
    ScreenColor $0A, $50, $90, $68, $98
    ScreenSmallText $E0, $51, $85, "STOP"
    ScreenSmallText $10, $51, $91, "stop"
    ScreenLine $30, $40, $88, $47
    ScreenLine $30, $40, $94, $4F
    ScreenUpright $30, $47, $88, $94
    .byte Drawing::WIDE_TEXT, $1E, $70, $8B, 1, 0

;; The box of F1.
SoloBox:
    ScreenColor 3, $90, $84, $B0, $8C
    ScreenSmallText $E0, $81, $85, "F1"
    ScreenSmallText $10, $95, $85, "solo"

;; The box of F2.
PolyBox:
    ScreenColor 3, $90, $90, $B0, $98
    ScreenSmallText $E0, $81, $91, "F2"
    ScreenSmallText $10, $95, $91, "poly"

;; The box of F3.
VoiceBox:
    ScreenColor 3, $C0, $84, $F7, $8C
    ScreenSmallText $E0, $B3, $85, "F3"
    ScreenSmallText $10, $C7, $85, "s.voice"

;; The box of F4.
FileBox:
    ScreenColor 3, $C0, $90, $F7, $98
    ScreenSmallText $E0, $B3, $91, "F4"
    ScreenSmallText $10, $D0, $91, "file"
    ScreenBlackKeys $10, $15, $1F, $2D, $36, $3F
    ScreenUprights $10, $10, $A0, $BE, $1D, 8

;; The keys of the music keyboard, each at one place of the picture.
KeyboardLayout:
    ScreenColor $0F, $10, $A0, $F7, $BE
    ScreenLine $E0, $10, $9F, $F7
    ScreenEnd

;; A box for the bit of <Modes> without one: its bytes make a place below the screen, which isn't drawn.
NoBox:
    ScreenEnd

;; The label of F3 for the user's voices.
UserVoiceLabel:
    ScreenClear 3, $C0, $84, $F7, $8C
    ScreenSmallText $10, $C7, $85, "u.voice"
    ScreenEnd

;; The label of F3 for the ROM's voices.
SystemVoiceLabel:
    ScreenClear 3, $C0, $84, $F7, $8C
    ScreenSmallText $10, $C7, $85, "s.voice"
    ScreenEnd

;; The keys that choose the chord, in another color.
ChordKeysLayout:
    ScreenColor 7, $28, $A0, $68, $BE
    ScreenEnd

;; Makes the list's last line black, over a blue edge.
ListLayout:
    ScreenLines $10, $18, $78, $EF, 7, 1
    ScreenColor 4, $18, $7E, $F0, $7F
    ScreenEnd

;; Fills the list's last line with light blue.
PanelLayout:
    ScreenLinesUp $50, $18, $7F, $EF, 8, 1
    ScreenEnd

;; The label of F4 for the file screen.
FileLabel:
    ScreenClear 3, $C0, $90, $F7, $98
    ScreenSmallText $10, $D0, $91, "file"
    ScreenEnd

;; The clear box of F4 for the printer's name or the ROM's version.
PrinterBox:
    ScreenClear 5, $C0, $90, $F7, $98

;; The label of F4 for an Epson printer and the large picture.
EpsonDoubleLabel:
    ScreenSmallText $10, $C4, $91, "eps-pr/D"

;; The label for an Epson printer and the small picture.
EpsonSingleLabel:
    ScreenSmallText $10, $C4, $91, "eps-pr/S"

;; The label for an MSX printer and the large picture.
MsxDoubleLabel:
    ScreenSmallText $10, $C4, $91, "msx-pr/D"

;; The label for an MSX printer and the small picture.
MsxSingleLabel:
    ScreenSmallText $10, $C4, $91, "msx-pr/S"

;; The label of F4 after an error of MIDI.
MidiErrorLabel:
    ScreenClear 9, $C0, $90, $F7, $98
    ScreenSmallText $10, $C4, $91, "MIDI err"
    ScreenEnd
