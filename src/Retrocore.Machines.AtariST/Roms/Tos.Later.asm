; retrocore: style=strict
;; TOS 1.04: WHAT IS STILL TO COME
;;
;; Addresses in the part of the ROM that has no source here yet. Each goes as its part arrives.

;; The AES's block, which `os_magic` leads to: where its memory ends and where it starts.
GemBlock = $FE81FE

;; The disks' parameters that `Protobt` puts into a boot sector, for four formats.
BootSectorPrototypes = $FE820A

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys = $FE8454

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines = $FE8474

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks = $FE8494

;; The long -1, for <FindEntry>.
FromTheStart = $FE84B4

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry = $FE84B8

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry = $FE84CE

;; The pattern `*.*`.
AllNames = $FE84E4

;; What <HaltOutOfMemory> says.
OutOfMemoryText = $FE84E8

;; The address <GemdosStackEnd>, a long.
GemdosStack = $FE854C

;; The days of each month from January's word on, with one before it. February has 28.
MonthDays = $FE8550

;; GEMDOS's calls (<GemdosCall>), by their numbers.
GemdosCalls = $FE856A

;; What a program's six standard handles stand for at first.
StandardHandles = $FE877A

;; The parts of <RunGemdosCall> for the calls 1 to 19 when a standard handle stands for a file: longs.
HandleCalls = $FE8780

;; `CON:`.
ConsoleName = $FE87CC

;; `con:`.
LowerConsoleName = $FE87D1

;; `AUX:`.
SerialName = $FE87D6

;; `aux:`.
LowerSerialName = $FE87DB

;; `PRN:`.
PrinterName = $FE87E0

;; `prn:`.
LowerPrinterName = $FE87E5

;; The smallest of the VDI's three fonts, with characters of 6 by 6 dots: its header (<FontHeader>).
Font6x6 = $FE87EA

;; The header of the font for 200 lines, with characters of 8 by 8 dots.
Font8x8 = $FE8EC6

;; The header of the font for 400 lines, with characters of 8 by 16 dots.
Font8x16 = $FEA922

;; The most points in a call, a word: 512. It is copied to <DeviceMostPoints>.
MostPoints = $FEA97C

;; The lines' first word, solid, and with it the patterns of the six line styles. Words, the first dot in bit 15.
LineStyles = $FEA97E

;; What a workstation has as its own fill pattern until the program sets one: 16 words.
OwnPatternAtFirst = $FEA98C

;; The number of lines less 1 of each of the <LaterPatterns>, a word.
LaterPatternsMask = $FEA9AC

;; The fill patterns from 8 on, of 8 words each.
LaterPatterns = $FEA9AE

;; The number of lines less 1 of each of the <FirstPatterns>, a word.
FirstPatternsMask = $FEAAAE

;; The eight shades that come first among the fill patterns, of 4 words each.
FirstPatterns = $FEAAB0

;; The number of lines less 1 of each of the <FirstHatches>, a word.
FirstHatchesMask = $FEAAF0

;; The first six hatches, of 8 words each.
FirstHatches = $FEAAF2

;; The number of lines less 1 of each of the <LaterHatches>, a word.
LaterHatchesMask = $FEAB52

;; The other six hatches, of 16 words each.
LaterHatches = $FEAB54

;; The pattern of a hollow shape, a word of 0.
HollowPattern = $FEAC14

;; The pattern of a solid one, a word of ones.
SolidPattern = $FEAC16

;; For 1 to 4 planes, the bits of a color's number. Words.
PlaneMasks = $FEAC18

;; What <DeviceTable> starts out with: 45 words, for the low resolution.
DeviceTableAtFirst = $FEAC20

;; What <DeviceSizes> starts out with: 12 words.
DeviceSizesAtFirst = $FEAC7A

;; What <DeviceDetails> starts out with: 45 words.
DeviceDetailsAtFirst = $FEAC92

;; For each color of a program, its number on the screen, whose bits are the planes'. Words.
ColorNumbers = $FEAD74

;; The way back: for each number on the screen, the program's color. Words.
ProgramColors = $FEAD94

;; The routines of the VDI's functions from 1 on: longs.
LowVdiCalls = $FEADB4

;; The routines of the functions from 100 on: longs.
HighVdiCalls = $FEAE50

;; The sine of each degree from 0 to 90 and one more, 32,767 standing for 1: words.
SineTable = $FEAED0

;; The parts of <GetSine> for the quarters of the circle: longs.
AngleParts = $FEAF88

;; The parts of <SetInputMode> for the devices 0 to 4: longs.
InputModeParts = $FEAF9C

;; The parts of <GetInputMode> for them.
InputModeAnswers = $FEAFB0

;; For each kind of marker, the address of its lines: longs. A list starts with the number of lines, and each line with
;; the number of its points.
MarkerLists = $FEAFC4

;; The parts of <DrawShape> for the shapes 1 to 10: longs.
ShapeParts = $FEAFDC

;; The parts of <ChoosePattern> for each <FillKind>: longs.
PatternParts = $FEB004

;; The parts of <DrawTextCall> for the places of the line in the characters, 0 to 5: longs.
LineParts = $FEB018
