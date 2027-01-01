; rom: $FE00-$FEFF sha256=068c3dfe70edd31cee80844066a72b37c0098298fcdcb552ebc19e326b7b4e29
; data: $FE03-$FE05
; data: $FE52-$FE53
; data: $FEA5-$FEA7
; data: $FEE4-$FEE6
; data: $FEFA-$FEFF
;; The names of the OSI Model 400's 68A 8K serial monitor, $FE00-$FEFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6800

;; The monitor's stack, below the register image.
MonitorStack = $1F28

;; The condition codes a program run by G starts with; RTI pulls the image from here up.
ProgramStatus = $1F29

;; The B a program run by G starts with.
ProgramB = $1F2A

;; The A a program run by G starts with.
ProgramA = $1F2B

;; The X a program run by G starts with, high byte first.
ProgramX = $1F2C

;; The address G runs, high byte first.
ProgramCounter = $1F2E

;; The address a load or dump starts at, high byte first.
Address = $1F34

;; Where <InputCharacter> goes while <InputHookOn> is not zero, by a JMP, so the return address is
;; <InputCharacter>'s caller's. The routine gets a character into A, then jumps to <EchoKey::Mask> to have it checked
;; and echoed, or returns it itself. Either way it must keep B and X, as <ReadHexByte> and <Load> rely on
;; <InputCharacter> doing.
InputHook = $1FB0

;; Not zero to send <InputCharacter> to <InputHook>.
InputHookOn = $1FDF

;; Where NMI goes: RAM, for a program to fill.
NmiHandler = $1FE0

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

;; The PIA at $F700's port A (or its direction register), which power-on makes all inputs. The monitor does not
;; read it; OSI's paper tape reader routine for <InputHook> does, with bits 0-6 the character and bit 7 the sprocket
;; hole. On a Model 500 board the same PIA's other port drives address lines A16 and A17.
;; See: <PiaControlA>
PiaPortA = $F700

;; The PIA at $F700's port A control register. Bit 2 chooses whether <PiaPortA> is the port (set) or its direction
;; register (clear).
PiaControlA = $F701

;; The terminal ACIA's control register when written, and its status register when read.
;; See: <AciaData>
AciaControl = $FC00

;; The terminal ACIA's data register: reading it takes the character received, writing it sends one.
;; See: <AciaControl>
AciaData = $FC01

;; Waits for a character from the terminal, or the input hook, and echoes it. B and X are kept as long as the input
;; hook keeps them too.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
;; Also: INCH (OSI68A), INEEE (OSI68A)
InputCharacter = $FE00

;; Takes the character the ACIA has received and echoes it, or waits for another for a rubout.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
EchoKey = $FE06

.scope EchoKey

;; Where an input hook's routine sends the character it has in A, to have bit 7 cleared, rubout skipped and the
;; character echoed.
Mask = $FE09

.endscope


;; Reads keys until a hex digit comes, starting the monitor again for an R.
;; Out: A = the digit, its low four bits the value: '0' to '9', or 'A' to 'F' moved down to follow '9'
;; Keeps: B, X
;; Also: INHEX (OSI68A)
ReadHexDigit = $FE12

;; The L command: reads an address, then stores each hex byte that follows, until an R.
Load = $FE2E

;; Reads four hex digits into <Address> and X.
;; Out: X = the address, A = its low byte
;; Also: BADDR (OSI68A)
ReadAddress = $FE37

;; Reads two hex digits into a byte.
;; Out: A = the byte, B = its high digit times 16
;; Keeps: X
ReadHexByte = $FE45

;; The P command: reads an address, then prints the bytes from there on, a line at a time, until a key is pressed.
Print = $FE54

;; Prints the byte at X as two hex digits and a space, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
PrintNextByte = $FE77

;; Sends the high digit of a byte to the terminal in hex.
;; In: A = the byte
;; Keeps: B, X
;; Also: OUTHL (OSI68A)
PrintHighDigit = $FE7A

;; Sends the low digit of a byte to the terminal in hex.
;; In: A = the byte
;; Keeps: B, X
;; Also: OUTHR (OSI68A)
PrintDigit = $FE7E

;; Waits for the terminal's ACIA to be ready, then sends a character.
;; In: A = the character
;; Keeps: A, B, X
;; Also: OUTCH (OSI68A), OUTEEE (OSI68A)
WriteCharacter = $FE88

;; Prints the byte at X as two hex digits, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
PrintByte = $FE95

;; Prints the byte at X as two hex digits and a space, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
PrintByteAndSpace = $FE9F

;; Sends a space to the terminal.
;; Keeps: B, X
;; Also: OUTS (OSI68A)
PrintSpace = $FEA1

;; Starts the monitor: sets up the terminal's ACIA and the stack, starts a line and takes a command.
;; Also: CONTROL (OSI68A)
Reset = $FEA8

;; Sends input to the hook in RAM while it is on; otherwise waits for a key from the terminal. B and X are kept as
;; long as the input hook keeps them too.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
ChooseInput = $FED3

;; Starts the system: turns the input hook off, makes the PIA's port A inputs, and starts the monitor.
PowerOn = $FEE7

;; The SWI, NMI and RESET vectors, after the IRQ vector, high bytes first as the 6800 reads them. The 68A 8K's reach
;; the 6800 at $FFFA-$FFFF only where its PROM answers at $FF00 too, as on the Model 400.
Vectors = $FEFA

