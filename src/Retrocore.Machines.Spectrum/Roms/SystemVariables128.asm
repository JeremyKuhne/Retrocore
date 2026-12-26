; retrocore: style=strict

;; The routines and variables of 128 BASIC and +3 BASIC from $5B00 to $5BFF, where 48 BASIC has the printer's buffer.
;;
;; The routines go from one ROM to another, so they have to be in RAM. The editor's ROM copies them there at the start.

;; Exchanges the ROM with 48 BASIC in it and the one that called it: ROM 1 and ROM 0 of the 128 and +2, and ROM 3 and
;; ROM 0 or 1 of the +3. It returns in the new one.
;; Keeps: AF, BC, DE, HL
;; Also: SWAP (SPECP2, SPECP3)
SwapRom = $5B00

.if MODEL != MODEL_PLUS3

;; Comes back to the editor's ROM from a routine of this ROM, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: YOUNGER (SPECP2)
ReturnFromBasicRom = $5B14
;; Puts the editor's ROM in place after an error, and goes to <ErrorRoutine>.
;; Also: ONERR (SPECP2)
HandleError = $5B1D
;; Reads a byte from the RS232 port, for the printer's channel, with any ROM in place.
;; Out: carry = set if there is a character in A
;; Also: PIN (SPECP2)
SerialInput = $5B2F
;; Sends a character through the RS232 port, or a token's word, for the printer's channel, with any ROM in place.
;; In: A = the character
;; Also: POUT (SPECP2)
SerialOutput = $5B34
;; Comes back from the editor's ROM to the ROM that called <SerialInput> or <SerialOutput>, with its bank register on
;; the stack.
;; Keeps: DE, HL
;; Also: POUT2 (SPECP2)
SerialDone = $5B4A

.else

;; The second half of <SwapRom>, with interrupts off, and AF and BC on the stack.
;; Also: STOO (SPECP3)
SwapRomHere = $5B10
;; Comes back to ROM 0 or 1 from a routine of ROM 3, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: YOUNGER (SPECP3)
ReturnFromBasicRom = $5B21
;; Does the same with interrupts off already.
;; Keeps: AF, BC, DE, HL
;; Also: REGNUOY (SPECP3)
ReturnWithoutInterrupts = $5B2A
;; Puts ROM 1 in place after an error, and goes to its error routine.
;; Also: ONERR (SPECP3)
HandleError = $5B3A
;; HL while the ROMs are exchanged.
;; Also: OLDHL (SPECP3)
SavedHL = $5B52
;; BC while the ROMs are exchanged.
;; Also: OLDBC (SPECP3)
SavedBC = $5B54
;; AF while the ROMs are exchanged.
;; Also: OLDAF (SPECP3)
SavedAF = $5B56

.endif

;; The address of the routine in this ROM that another ROM calls.
;; Also: TARGET (SPECP2, SPECP3)
CallTarget = $5B58

;; Where the call goes back to.
;; Also: RETADDR (SPECP2, SPECP3)
ReturnAddress = $5B5A

;; What was last written to <BankPort>.
;; Also: BANKM (SPECP2, SPECP3)
BankSwitch = $5B5C

;; An `RST $08`, with <PassedError> after it. The other ROMs make an error of this one's by calling it.
;; Also: RAMRST (SPECP2, SPECP3)
ErrorRestart = $5B5D

;; The error's code.
;; Also: RAMERR (SPECP2, SPECP3)
PassedError = $5B5E

;; How long a bit takes on the RS232 port, in 26 T-states.
;; Also: BAUD (SPECP2, SPECP3)
BitTime = $5B5F

;; Whether a second byte came through the RS232 port while the first one was read, and then the byte.
;; Also: SERFL (SPECP2, SPECP3)
SecondByte = $5B61

;; The column that the printer is in.
;; Also: COL (SPECP2, SPECP3)
PrintPosition = $5B63

;; The printer's columns, 80 to start with.
;; Also: WIDTH (SPECP2, SPECP3)
PrintWidth = $5B64

;; How many operands of a control character the printer's channel still waits for.
;; Also: TVPARS (SPECP2, SPECP3)
OperandsLeft = $5B65

;; More flags of 128 BASIC.
;; Also: FLAGS3 (SPECP2, SPECP3)
MachineFlags = $5B66

.if MODEL != MODEL_PLUS3

;; Bit 0 of <MachineFlags>. The keypad gives digits and signs, not the editor's keys.
KEYPAD_DIGITS = 0

;; The keypad's 24 bits, a bit for each key; in the first byte, while it is started, 0 or 1 for whether it has begun,
;; and then <KEYPAD_READY>. The second byte counts the scans until it is ready.
;; Also: ROW01 (SPECP2)
KeypadState = $5B88

.else

;; What was last written to <PlusPort>.
;; Also: BANK678 (SPECP3)
PlusSwitch = $5B67

;; The time until the disk drives' motor stops, in two interrupts, or 0 while it is off or on for longer. It is in page 7.
MotorTimer = $E600

.endif
