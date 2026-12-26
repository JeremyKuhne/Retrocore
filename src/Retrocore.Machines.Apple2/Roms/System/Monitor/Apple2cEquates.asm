; retrocore: style=strict
;; The Apple IIc Monitor's locations outside the Monitor: the video firmware's and the serial ports' bytes in the screen
;; holes, the switches only the IIc has, and the entries it calls in its firmware at $C100-$CFFF, by ROM_VERSION where
;; they moved.
;;
;; The IIc has no slots, so its firmware is always at $C100-$CFFF and the Monitor calls it directly. From the second ROM
;; on there is a second 16K bank, which the firmware switches in over the whole ROM, the Monitor included. Only the IIc
;; Plus's Monitor does so itself, with `RomBankToggle`; the code on both sides of a swap is laid out so that the next
;; instruction in the other bank goes on with the work.

; Page zero.

;; The machine's memory state when a program stopped at a BRK, as the firmware's interrupt handler saves it:
;; <Address5>'s byte.
;;
;; Bit 7 is set for auxiliary page zero, 6 for page two under 80STORE, 5 for reading auxiliary memory, 4 for writing it,
;; and 3 for reading language card RAM, when bit 2 is set for its bank 1 or bit 1 for its bank 2. From the second ROM
;; on, bit 0 is set for the second ROM bank.
;; See: <Address5>
SavedMachineState = Address5

;; The IIc video firmware's state, in port 3's screen holes: bytes of the text screen's first page that the display does
;; not show.
.scope EightyColumns

;; The <CursorColumn at ::CursorColumn> the firmware last stored, so that it can tell when a program has changed
;; <CursorColumn at ::CursorColumn> itself.
;; Also: OLDCH (IICREF84)
LastCursorColumn = $047B

;; The video firmware's mode: bit 7 set for `BASIC` and clear for Pascal, 5 set when an escape sequence turned the
;; control characters off, 3 set (<MODE_NO_ESCAPES>) while escapes are not taken and control characters are, and 0 set
;; for no MouseText.
;; Also: VMODE (IICREF84)
Mode = $04FB

;; The column of the cursor, 0-79, which the firmware copies to <::CursorColumn> in 40 columns.
;; Also: OURCH (IICREF84)
CursorColumn = $057B

;; The line of the cursor, 0-23: the firmware's copy of <CV>.
;; Also: OURCV (IICREF84)
CursorLine = $05FB

;; Bit 7 is set while the video firmware is off, so that <ScreenOut> prints as the older Apple IIs do.
;; Also: VFACTV (IICREF84)
FirmwareOff = $067B

;; The character that shows the cursor, or 0 for the character under it in inverse, as the firmware shows it.
;; Also: CURSOR (IICREF84)
CursorCharacter = $07FB

.endscope

;; <EightyColumns::Mode>'s bit 3: the character being read or printed is a program's, so an escape is read as any other
;; key, and the firmware performs its control characters when they are printed.
;;
;; It is clear while the Monitor reads or echoes a line: an escape sequence is then taken, and a control character typed
;; into the line only echoes. Those of the oldest Apple IIs (Return, line feed, backspace and the bell) are performed
;; either way.
;; Also: M_CTL (IICREF84)
MODE_NO_ESCAPES = %00001000

;; Which serial port owns the serial buffer in auxiliary memory. The IIc has it in port 7's screen holes until its
;; third ROM ($03), where it is in port 4's.
;; Also: ACIABUF (IICREF84)
.if ROM_VERSION >= 3 && ROM_VERSION <= 5
SerialBufferOwner = $04FC
.else
SerialBufferOwner = $04FF
.endif
.if ROM_VERSION = 5

;; Swaps the two ROM banks: any access to $C028.
;; Also: ROMBANK (IICTRM89)
RomBankToggle = $C028
.endif

; The firmware's entries that every ROM has where the first one does.

;; Makes the character in A normal and a lowercase letter a capital.
;; Also: UPSHIFT0 (IICREF84)
MakeUppercase = $C399

;; Prints the character in A as one typed, then turns escapes off again (<EndEscapes>): of its control
;; characters only Return, line feed, backspace and the bell are performed (<MODE_NO_ESCAPES>).
;; Also: GETCOUT (IICREF84)
EchoCharacter = $C3A6

;; Stores the character in A at the cursor, in inverse when <InverseMask> has bit 7 clear.
;; Also: STORCH (IICREF84)
StoreAtCursor = $C3B8

;; The first byte of the firmware's interrupt handler, for a BRK or an interrupt, which <IrqVector> points at.
;; Also: NEWIRQ (IICREF84)
HandleInterrupt = $C803
.if ROM_VERSION = $FF

;; Inside <HandleInterrupt>, after the first ROM's handler has pulled the status into A and left the caller's A in the
;; byte below the stack pointer.
;; Also: IRQ1 (IICREF84)
HandleInterruptWithStatus = $C806
.endif

;; Scrolls the text window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IICREF84)
ScrollWindowUp = $CB35

;; Clears the cursor's line with the character in A, from column Y to the window's right edge, in 40 or 80 columns.
;; Also: DOCLR (IICREF84)
ClearLineWith = $CBC2

;; Clears the flags of the keyboard and serial interrupts (EXTINT2 and TYPHED in Apple's listing).
;; Also: CLRPORT (IICREF84)
ClearPortFlags = $CC04

;; Reads the character under the cursor, in 40 or 80 columns.
;; Out: A = the character
;; Keeps: Y
;; Also: PICKY (IICREF84)
ReadUnderCursor = $CC1D

;; Shows the cursor, which <EightyColumns::CursorCharacter> picks.
;; Also: SHOWCUR (IICREF84)
ShowCursor = $CC4C

;; Blinks the cursor, and looks for a key: with one it takes the cursor off the screen.
;; Out: negative = set when there is a key, A = the key
;; Also: UPDATE (IICREF84)
UpdateCursor = $CC70

;; Loads the cursor's column into Y, for 40 or 80 columns, after a program may have changed it.
;; Out: Y = the column
;; Keeps: A, X
;; Also: GETCUR (IICREF84)
GetCursorColumn = $CC9D

;; Sets the cursor's column to Y, for 40 or 80 columns.
;; Keeps: A, X
;; Also: GETCUR2 (IICREF84)
SetCursorColumnToY = $CCAD

;; Escape mode: shows a "+" for the cursor and performs the escape sequences typed, then reads the next key.
;; Also: NEWESC (IICREF84)
EscapeMode = $CCCC

;; Reads a key through <ReadKey>, taking escape sequences.
;; Also: ESCRDKEY (IICREF84)
ReadKeyWithEscapes = $CCED

;; The addresses of the routines for the control characters and escape sequences, which <RunControl> indexes.
;; Also: CTLADR (IICREF84)
ControlRoutines = $CD2A

;; Performs the control character in A if it is one the firmware knows.
;; Also: CTLCHAR0 (IICREF84)
PerformControl = $CD54

;; Puts the cursor at the window's top left.
;; Also: HOMECUR (IICREF84)
HomeCursor = $CDA5

;; Goes back to 40 columns if the screen shows 80, for a program that turns the video firmware off.
;; Also: CHK80 (IICREF84)
LeaveEightyColumns = $CDCD

;; Sets the window's left edge, width and bottom to the whole screen's, 40 or 80 columns.
;; Also: WNDREST (IICREF84)
ResetWindow = $CE0A
.if ROM_VERSION = $FF

; The first ROM's entries that moved in the later ones.

;; Clears the mouse's state and turns its interrupts off.
;; Also: INITMOUSE (IICREF84)
ResetMouse = $C41C

;; The built-in self-test, which a reset with both Apple keys held starts.
;; Also: BANGER (IICREF84)
SelfTest = $C77C

;; Starts the paddles' timers for <ReadPaddle>, or with the mouse on returns its position in their place.
;; Also: MPADDLE (IICREF84)
StartPaddleOrReadMouse = $C7DE

;; The table <Startup::ClearMemory> copies to $0478 up in auxiliary memory: first the serial ports' settings.
;; Also: COMTBL (IICREF84)
PortDefaults = $CB28
.else

; The later ROMs' entries, which Apple's listing does not have.

;; Takes the next character of the input line, made uppercase.
;; In: Y = its position in <InputBuffer>
;; Out: A = the character, Y = the next position
NextInputCharacter = $C5B4

;; The computer's name, which <Startup::ShowTitle> shows.
TitleText = $C5BB
.if ROM_VERSION = 5

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and moves them past it.
ListInstruction = $C5C6
.else

;; Disassembles the instruction at <ProgramCounter>/<ProgramCounterHigh> and moves them past it.
ListInstruction = $C5C4
.endif

;; Resets the built-in SmartPort, for the disk drives on the disk port.
ResetSmartPort = $C5F8
.if ROM_VERSION = 0

;; Clears the mouse's state and turns its interrupts off.
ResetMouse = $C41A
.else

;; Clears the mouse's state and turns its interrupts off, in the second ROM bank.
ResetMouse = $C740
.endif

;; The built-in self-test in the second ROM bank, which a reset with both Apple keys held starts.
SelfTest = $C7C1

;; Starts the paddles' timers for <ReadPaddle>, or with the mouse on returns its position in their place.
StartPaddleOrReadMouse = $C900

;; The mini-assembler, which the "!" command starts.
MiniAssembler = $C986

;; Runs one instruction of the program at <ProgramCounter>/<ProgramCounterHigh> for the S and T commands.
StepInstruction = $CA43

;; Sets the input hook to the keyboard and the output hook to the screen.
;; Also: ZZQUIT (IICREF84)
ResetHooks = $CE4D

;; The table <Startup::ClearMemory> copies to $0478 up in auxiliary memory: first the serial ports' settings.
PortDefaults = $CF8C

;; The names of the registers <ShowRegisters> shows, "MAXYPS": M is <SavedMachineState>.
RegisterNames = $CF94
.if ROM_VERSION = 0

;; Ends a hexadecimal number at a character that is not a decimal digit: A to F are digits, and an apostrophe makes the
;; character after it the number's next 8 bits.
LetterOrQuote = $CFC5
.else

;; Ends a hexadecimal number at a character that is not a decimal digit: A to F are digits, and an apostrophe makes the
;; character after it the number's next 8 bits.
LetterOrQuote = $CFCB
.endif
.endif
.if ROM_VERSION = 5

;; <Delay>'s work on the IIc Plus: switches the language card's RAM out and has the second ROM bank count, through
;; <Delay::RomBank>, reading $C09A as it does to keep the accelerator at 1 MHz.
;; Keeps: X, Y
DelayAtNormalSpeed = $C2EE

;; The accelerator's firmware, in the second ROM bank. The caller pushes the number of the call.
CallAccelerator = $C7C7
.endif
