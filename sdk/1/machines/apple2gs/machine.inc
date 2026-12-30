; retrocore: style=strict
;; The Apple IIgs's locations, registers and its Monitor's entry points
;;
;; A project includes it as <machine.inc> on the Apple IIgs. It includes the SDK's IIeEquates.asm, the page-zero
;; locations, vectors, buffers, soft switches and characters the machine shares with the IIe, then adds the IIgs's own
;; registers, its Super Hi-Res memory, the Toolbox's dispatcher and the Monitor's routines a program most often calls,
;; with the names they have on the other Apple IIs.
;;
;; Three of the IIe's switches differ. The IIgs has no cassette: <CassetteOut> does nothing, and <CassetteIn> reads the
;; game port's fourth switch. <DrawingState> has bit 7 set during vertical blanking, where the IIe has it clear.
;;
;; The Monitor's routines are 6502 code. A program calls them from bank $00 in emulation mode, as a bare program
;; starts, with the direct page at $0000 and the data bank $00. The Toolbox is called in native mode, with 16-bit
;; registers.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_APPLE2GS), "machine.inc for the Apple IIgs is for targets whose machine is an Apple IIgs."

.include <Roms/Apple2/System/IIeEquates.asm>

; The IIgs's registers.

;; Bit 7 makes the composite video output gray, and clearing it gives it color. A read's value means nothing.
;; Also: MONOCOLOR (IIGSFR87)
CompositeMonochrome = $C021

;; The text's color in bits 7-4 and its background's in bits 3-0, from the sixteen lo-res colors.
;; Also: TBCOLOR (IIGSFR87)
TextColor = $C022

;; The video chip's interrupts: $80 one of them is waiting, $40 the clock's one-second interrupt and $20 the scan
;; line's, with $04 and $02 to enable them. <VideoInterruptClear> clears them.
;; Also: VGCINT (IIGSFR87)
VideoInterrupts = $C023

;; The mouse's movement, in two reads: bits 5-0 the distance, bit 6 its sign and bit 7 clear while the button is down.
;; Also: MOUSEDATA (IIGSFR87)
MouseData = $C024

;; The modifier keys down now, and with the last key: $80 Open Apple, $40 Option, $20 another modifier changed, $10 the
;; keypad, $08 repeating, $04 Caps Lock, $02 Control and $01 Shift.
;; Also: KEYMODREG (IIGSFR87)
KeyModifiers = $C025

;; The keyboard microcontroller's commands, written, and its answers, read.
;; Also: DATAREG (IIGSFR87)
KeyboardMicroData = $C026

;; What waits in the keyboard's and mouse's registers, and which of it interrupts.
;; Also: KMSTATUS (IIGSFR87)
KeyboardMouseStatus = $C027

;; The video mode: $80 shows Super Hi-Res, $40 lays its memory out in line and $20 shows double hi-res in black and
;; white. Bit 0 stays 1.
;; Also: NEWVIDEO (IIGSFR87)
NewVideo = $C029

;; The character set's language in bits 7-5, and bit 4 for the 50 Hz display.
;; Also: LANGSEL (IIGSFR87)
LanguageSelect = $C02B

;; Which slots have their card's ROM rather than the built-in port's: a bit for each of slots
;; 1, 2 and 4-7, 1 for the card.
;; Also: SLTROMSEL (IIGSFR87)
SlotRomSelect = $C02D

;; The video's line counter, but for its low bit.
;; Also: VERTCNT (IIGSFR87)
VerticalCounter = $C02E

;; The line counter's low bit, in bit 7, and the video's column counter.
;; Also: HORIZCNT (IIGSFR87)
HorizontalCounter = $C02F

;; The disk port: $80 the 3.5-inch drives' head, and $40 the 3.5-inch drives rather than the 5.25-inch ones.
;; Also: DISKREG (IIGSFR87)
DiskSelect = $C031

;; Writing 0 to bit 6 clears the one-second interrupt, and to bit 5 the scan line's.
;; Also: SCANINT (IIGSFR87)
VideoInterruptClear = $C032

;; The byte to or from the clock chip, which <ClockControl> moves.
;; Also: CLOCKDATA (IIGSFR87)
ClockData = $C033

;; The border's color in bits 3-0, and the clock chip's transfers in bits 7-5.
;; Also: CLOCKCTL (IIGSFR87)
ClockControl = $C034

;; Which writes to bank $00's and $01's display pages go to the display's memory too, a bit set to stop each: $01 text
;; page 1, $02 and $04 hi-res pages 1 and 2, $08 Super Hi-Res and $10 the hi-res pages in bank $01. $40 takes the I/O
;; and the language card out of both banks.
;; Also: SHADOW (IIGSFR87)
Shadow = $C035

;; The machine's speed: bit 7 is 1 for 2.8 MHz and 0 for 1 MHz. Bits 3-0 drop it to 1 MHz while a drive in slots 7-4
;; turns.
;; Also: CYAREG (IIGSFR87)
Speed = $C036

;; The serial chip's command register for port B, the modem's.
;; Also: SCCBREG (IIGSFR87)
SerialBCommand = $C038

;; The serial chip's command register for port A, the printer's.
;; Also: SCCAREG (IIGSFR87)
SerialACommand = $C039

;; The serial chip's data register for port B, the modem's.
;; Also: SCCBDATA (IIGSFR87)
SerialBData = $C03A

;; The serial chip's data register for port A, the printer's.
;; Also: SCCADATA (IIGSFR87)
SerialAData = $C03B

;; The sound chip's access: $80 it is busy, $40 its RAM rather than its registers, $20 the address counts up by itself,
;; and the volume in bits 3-0.
;; Also: SOUNDCTL (IIGSFR87)
SoundControl = $C03C

;; The byte to or from the sound chip, at <SoundAddress>. A read gives the byte of the read before it.
;; Also: SOUNDDATA (IIGSFR87)
SoundData = $C03D

;; The low byte of the sound chip's address: a register's number, or a place in its RAM.
;; Also: SOUNDADRL (IIGSFR87)
SoundAddress = $C03E

;; The high byte of <SoundAddress>.
;; Also: SOUNDADRH (IIGSFR87)
SoundAddressHigh = $C03F

;; The memory switches in one register: $80 the alternate zero page, $40 PAGE2, $20 reads and $10 writes of auxiliary
;; memory, $08 the ROM, $04 the language card's bank 2 and $01 the slots' internal ROM.
;; Also: STATEREG (IIGSFR87)
MemoryState = $C068

; Super Hi-Res, in bank $E1.

;; Super Hi-Res's picture: 200 lines of 160 bytes, four or two pixels to a byte.
SuperHiResPicture = $E12000

;; Super Hi-Res's control bytes, one for each of the 200 lines: $80 for 640 pixels rather than 320, $40 an interrupt
;; on the line, $20 fill mode, and the palette in bits 3-0.
SuperHiResLineControl = $E19D00

;; Super Hi-Res's sixteen palettes, of sixteen colors of two bytes, $0RGB with the low byte first.
SuperHiResPalettes = $E19E00

; The Toolbox.

;; Calls a tool in the ROM or in RAM: `jsl` it in native mode with the tool's number in X, its function's in the high
;; byte and its set's in the low, and its space for results and its inputs pushed on the stack. It returns with the
;; carry set, and A the error, if the tool failed.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

; The Monitor's routines.

;; Sets the text screen up: text page 1 and a window of the whole screen.
;; Also: INIT (IIGSFR87)
InitDisplay = $FB2F

;; Moves the cursor to the line in A, from 0.
;; Also: TABV (IIGSFR87)
VerticalTabTo = $FB5B

;; Moves the cursor up a line, unless it is at the window's top.
;; Also: UP (IIGSFR87)
CursorUp = $FC1A

;; Clears the text window and puts the cursor at its top left.
;; Also: HOME (IIGSFR87)
Home = $FC58

;; Clears from the cursor to the end of its line.
;; Also: CLREOL (IIGSFR87)
ClearToEndOfLine = $FC9C

;; Waits for at least a time that A gives, and returns with A 0.
;; Also: WAIT (IIGSFR87)
Delay = $FCA8

;; Shows a cursor and reads a key, through the input hook. The key is in A, with bit 7 set.
;; Also: RDKEY (IIGSFR87)
ReadKey = $FD0C

;; Reads a key from the keyboard, as the input hook does unless a program has changed it.
;; Also: KEYIN (IIGSFR87)
KeyboardIn = $FD1B

;; Prints a return, then <GetLine>.
;; Also: GETLNZ (IIGSFR87)
GetLineAfterReturn = $FD67

;; Prints <PromptCharacter> and reads a line into <InputBuffer>. X is its length, and a return ends it.
;; Also: GETLN (IIGSFR87)
GetLine = $FD6A

;; <GetLine> without the prompt.
;; Also: GETLN1 (IIGSFR87)
GetLineNoPrompt = $FD6F

;; Prints a return.
;; Also: CROUT (IIGSFR87)
PrintReturn = $FD8E

;; Prints A as two hexadecimal digits.
;; Also: PRBYTE (IIGSFR87)
PrintHexByte = $FDDA

;; Prints the low four bits of A as a hexadecimal digit.
;; Also: PRHEX (IIGSFR87)
PrintHexDigit = $FDE3

;; Prints the character in A, whose bit 7 is set, through the output hook.
;; Also: COUT (IIGSFR87)
CharacterOut = $FDED

;; Prints the character in A on the screen, as the output hook does unless a program has changed it.
;; Also: COUT1 (IIGSFR87)
ScreenOut = $FDF0

;; Identifies the machine: called with the carry set, it returns with the carry clear on an Apple IIgs, and set on an
;; earlier Apple II.
;; Also: IDROUTINE (IIGSFR87)
IdentifyMachine = $FE1F

;; Prints in inverse from now on.
;; Also: SETINV (IIGSFR87)
SetInverse = $FE80

;; Prints in normal characters from now on.
;; Also: SETNORM (IIGSFR87)
SetNormal = $FE84

;; Makes the keyboard the input.
;; Also: SETKBD (IIGSFR87)
SetKeyboard = $FE89

;; Makes the screen the output.
;; Also: SETVID (IIGSFR87)
SetScreen = $FE93

;; Sounds the bell.
;; Also: BELL (IIGSFR87)
Beep = $FF3A

.endif
