; rom: $FE00-$FEFF sha256=a582c2b17cf0ca915f6f048551fa881273b37816db92373d6c2ee34a12f75f1f
; data: $FEF8-$FEFF
;; The names of the OSI Model 400's 65A serial monitor, $FE00-$FEFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The address a load or dump is at, low byte first.
;; See: <AddressHigh>
Address = $FC

;; The high byte of <Address>.
AddressHigh = $FD

;; The byte a load has just read, which <ReadHexByte> leaves 3 past <Address>.
Value = $FF

;; The Y a program run by G starts with.
ProgramY = $0129

;; The X a program run by G starts with.
ProgramX = $012A

;; The A a program run by G starts with.
ProgramA = $012B

;; The status register a program run by G starts with.
ProgramStatus = $012C

;; The stack pointer a program run by G starts with.
ProgramStack = $012D

;; The high byte of the address G runs: high before low, unlike the 6502's own addresses.
;; See: <ProgramCounterLow>
ProgramCounterHigh = $012E

;; The low byte of the address G runs.
;; See: <ProgramCounterHigh>
ProgramCounterLow = $012F

;; Where NMI goes: RAM in page 1, for a program to fill.
NmiHandler = $0130

;; Where IRQ and BRK go: RAM in page 1, for a program to fill.
IrqHandler = $01C0

;; The disk PIA's port A, inputs from the drive: bit 1 is low at track 0, and bit 7 is low during the index pulse.
;; Writing it while <DiskPiaControlA>'s bit 2 is clear sets the port's directions instead.
DiskPiaPortA = $C000

;; The disk PIA's port A control register. Bit 2 chooses whether <DiskPiaPortA> is the port (set) or its
;; direction register (clear).
DiskPiaControlA = $C001

;; The disk PIA's port B, outputs to the drive: bit 2 chooses a step's direction, bit 3 steps the head when pulsed
;; low and bit 7 loads the head while low. Writing it while <DiskPiaControlB>'s bit 2 is clear sets the port's
;; directions instead.
DiskPiaPortB = $C002

;; The disk PIA's port B control register. Bit 2 chooses whether <DiskPiaPortB> is the port (set) or its
;; direction register (clear).
DiskPiaControlB = $C003

;; The disk ACIA's control register when written, and its status register when read.
;; See: <DiskAciaData>
DiskAciaControl = $C010

;; The disk ACIA's data register: reading it takes the byte read from the disk.
;; See: <DiskAciaControl>
DiskAciaData = $C011

;; A video system's screen, from $D000, one byte for each character cell. The PROMs clear 2 KB from here; the 440
;; board's text is the first 1 KB.
Screen = $D000

;; The terminal ACIA's control register when written, and its status register when read.
;; See: <AciaData>
AciaControl = $FC00

;; The terminal ACIA's data register: reading it takes the character received, writing it sends one.
;; See: <AciaControl>
AciaData = $FC01

;; Waits for a character from the terminal and echoes it.
;; Out: A = the character, with bit 7 clear, carry = set
;; Keeps: X, Y
;; Also: INCH (OSIPM)
ReadCharacter = $FE00

;; Waits for the terminal's ACIA to be ready, then sends a character.
;; In: A = the character
;; Out: carry = set
;; Keeps: A, X, Y
;; Also: OUTCH (OSIPM)
WriteCharacter = $FE0B

;; Reads keys until a hex digit comes, starting the monitor again for an R.
;; Out: A = the digit's value, 0 to 15
;; Keeps: X, Y
ReadHexDigit = $FE18

;; Starts the monitor: sets up the terminal's ACIA and the stack, starts a line and takes a command.
;; Entry:
;;   Restart = starts the monitor again without setting up the ACIA; <Print> comes here when a key ends a dump
;; Also: CONTROL (OSIPM)
Reset = $FE35

.scope Reset

;; Starts the monitor again after a dump, which leaves decimal mode clear.
Restart = $FE40

.endscope


;; The L command: reads an address, then stores each hex byte that follows, until an R.
;; Also: LOAD (OSIPM)
Load = $FE77

;; The P command: reads an address, then prints the bytes from there on until a key is pressed.
;; Also: PRINT (OSIPM)
Print = $FE8D

;; Reads two hex digits into a byte from <Address> on.
;; In: X = the byte's offset from <Address>
;; Out: A = the byte, which is also stored at <Address> plus X
;; Keeps: X, Y
ReadHexByte = $FEB5

;; Reads four hex digits into <Address>, high byte first. OSIPM calls it BUILD ADDRESS.
;; Out: X = 0
;; Keeps: Y
ReadAddress = $FEC7

;; Sends a hex digit to the terminal.
;; In: A = the digit's value, 0 to 15
;; Keeps: X, Y
PrintDigit = $FED1

;; Sends a byte from memory to the terminal as two hex digits and a space.
;; In: Y = the byte's offset from <Address>
;; Keeps: X, Y
PrintByte = $FEE0

;; The 6502's vectors, as the top page would have them.
Vectors = $FEFA

