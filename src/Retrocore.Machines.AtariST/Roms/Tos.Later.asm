; retrocore: style=strict
;; TOS 1.04: WHAT IS STILL TO COME
;;
;; Addresses in the part of the ROM that has no source here yet. Each goes as its part arrives.

;; Shows a character on the screen, control characters too.
WriteRawCharacter = $FCA2FE

;; Writes a character to the screen, and acts on control characters.
WriteScreenCharacter = $FCA30A

;; Changes the cursor in its time.
BlinkCursor = $FCA694

;; The XBIOS call `Cursconf`.
SetCursor = $FCA6C6

;; The VDI.
VdiTrap = $FCAAC6

;; The VDI's lowest part, which programs call with the instructions that start with %1010.
LineATrap = $FCAB3C

;; Prepares the screen for text in its resolution.
StartScreenText = $FCB4C8

;; Prepares the VDI's lowest part to draw, at the start always without the blitter.
StartDrawing = $FCB552

;; Has the VDI draw with the blitter or without it.
SetBlitterUse = $FCB5AA

;; Tells which of the two it is.
GetBlitterUse = $FCB5D2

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
