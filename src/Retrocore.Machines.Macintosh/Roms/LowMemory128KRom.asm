; retrocore: style=strict
;; The 128K ROM's own low-memory globals
;;
;; The variables that the 128K ROM (the Macintosh Plus's and the 512K enhanced's) and its system keep, and so does the
;; Macintosh SE's, where the 64K ROM has the start of the system heap or a name that came later, by the names and at the
;; addresses of *Inside Macintosh*, Volume IV's appendix C (INSIDEMAC4) and Volume V's appendix D (INSIDEMAC5). The
;; descriptions are Retrocore's. Where no size is given, the variable is a long, most often the address of what is
;; described or a handle to it. The rest are in `LowMemory.asm`.

.cpu M68000

;; Which processor the computer has, 0 for the 68000: a byte.
CPUFlag = $012F

;; The type of the keyboard that was used last, such as $0B for the Plus's and 1 for the Apple Standard Keyboard: a
;; byte.
KbdType = $021E

;; The ROM's version, $7FFF for this ROM and the Macintosh SE's: a word.
ROM85 = $028E

;; The table of the characters' widths in the font in use.
WidthPtr = $0B10

;; A handle to the table of the characters' widths in the font in use.
WidthTabHandle = $0B2A

;; Whether the next Resource Manager call looks in the ROM's resources first: a byte.
RomMapInsert = $0B9E

;; Whether that call loads the resource it finds, in place of SetResLoad's choice: a byte.
TmpResLoad = $0B9F

;; -1 unless a system for another language is installed.
IntlSpec = $0BA0

;; The font to use as the system font, or 0 for the usual one: a word.
SysFontFam = $0BA6

;; The system font's size, or 0 for the usual one: a word.
SysFontSize = $0BA8

;; The menu bar's height in pixels: a word.
MBarHeight = $0BAA

;; A handle to the font family that was used last.
LastFOND = $0BC2

;; Whether characters' widths may have fractions of a pixel: a byte.
FractEnable = $0BF4
