; retrocore: style=strict

;; The calls of the BIOS and BASIC in the main ROM: IX gets the routine, and <CallSlot> puts slot 0 in the pages.

;; Raises the error, in BASIC.
;; Errors: Bad file name
.proc BadFileNameError
    LD IX,Basic::BadFileNameError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Sequential I/O only
.proc SequentialOnlyError
    LD IX,Basic::SequentialOnlyError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: File already open
.proc FileAlreadyOpenError
    LD IX,Basic::FileAlreadyOpenError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Syntax error
.proc SyntaxError
    LD IX,Basic::SyntaxError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Illegal function call
.proc IllegalFunctionCall
    LD IX,Basic::IllegalFunctionCall
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Missing operand
.proc MissingOperandError
    LD IX,Basic::MissingOperandError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Type mismatch
.proc TypeMismatchError
    LD IX,Basic::TypeMismatchError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: Out of memory
.proc OutOfMemoryError
    LD IX,Basic::OutOfMemoryError
    JR FileNotFoundError::Go
.endproc

;; Raises the error, in BASIC.
;; Errors: File not found
.proc FileNotFoundError
    LD IX,Basic::FileNotFoundError
    Go:
    JP CallMain
.endproc

.if MODEL >= MODEL_FSA1WX
;; Calls <Bios::ReadResetStatus>.
.proc ReadResetStatus
    LD IX,Bios::ReadResetStatus
    JR CheckBreakRunning::Go
.endproc

;; Calls <Bios::WriteResetStatus>.
.proc WriteResetStatus
    LD IX,Bios::WriteResetStatus
    JR CheckBreakRunning::Go
.endproc
.endif

;; Waits for a key, with the cursor shown.
;; Out: A = the character
.proc CharacterIn
    LD IX,Bios::CharacterIn
    JR CheckBreakRunning::Go
.endproc

;; Silences the sound chip, and clears what `PLAY` has left to play.
.proc InitializeSound
    LD IX,Bios::InitializeSound
    JR CheckBreakRunning::Go
.endproc

;; Shows the function keys if they are on.
.proc RefreshFunctionKeys
    LD IX,Bios::RefreshFunctionKeys
    JR CheckBreakRunning::Go
.endproc

; retrocore: ignore=keeps:AF,keeps:BC,keeps:DE,keeps:HL -- the call to slot 0 works in the other registers
;; Outputs a character to the screen, the printer or a file.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
.proc OutputCharacter
    LD IX,Bios::OutputCharacter
    JR CheckBreakRunning::Go
.endproc

;; Reads a byte in any slot, with the main ROM in page 0, not this one.
;; In: A = the slot, HL = the address
;; Out: A = the byte
.proc ReadAnySlot
    LD IX,Bios::ReadSlot
    JR CheckBreakRunning::Go
.endproc

;; Writes a byte in any slot, with the main ROM in page 0, not this one.
;; In: A = the slot, HL = the address, E = the byte
.proc WriteAnySlot
    LD IX,Bios::WriteSlot
    JR CheckBreakRunning::Go
.endproc

;; Stops the program if CTRL+STOP was pressed.
.proc CheckBreakRunning
    LD IX,Bios::CheckBreakRunning
    Go:
    JP CallSlotInline::CallPage0Slot
.endproc

;; Reads a row of the keyboard.
;; In: A = the row
;; Out: A = its keys, 0 for each that is down
.proc ReadKeyRow
    LD IX,Bios::ReadKeyRow
    JR CheckBreakRunning::Go
.endproc

;; Erases a line of the screen from a column on.
;; In: H = the column, L = the row
.proc EraseToLineEnd
    LD IX,Bios::EraseToLineEnd
    JR CheckBreakRunning::Go
.endproc

.if MODEL >= MODEL_FSA1WX
;; Calls the extended BIOS, <HookExtended>.
.proc CallExtended
    LD IX,Basic::CallExtended
    JR FloatToInteger::Go
.endproc
.endif

;; Reads the first point of a statement, which may start with `@`, or be left out before a minus.
;; In: HL = the text
;; Out: BC = X, DE = Y, HL = the text after it
.proc ReadFirstPoint
    LD IX,Basic::ReadFirstPoint
    JR CallMain
.endproc

;; Reads a point, `(x,y)` or `STEP(x,y)`.
;; In: HL = the text
;; Out: BC = X, DE = Y, HL = the text after it
.proc ReadPoint
    LD IX,Basic::ReadPoint
    JR CallMain
.endproc

;; Prints the end of a line.
.proc PrintNewLine
    LD IX,Basic::PrintNewLine
    JR FloatToInteger::Go
.endproc

;; Starts a new line, unless the output is at a line's start.
.proc StartNewLine
    LD IX,Basic::StartNewLine
    JR FloatToInteger::Go
.endproc

;; Converts a number to an address.
;; In: Accumulator = the number
;; Out: HL = the address
.proc NumberToAddress
    LD IX,Basic::ConvertToAddress
    JR FloatToInteger::Go
.endproc

;; Reads a file's name and device.
;; In: HL = the text
;; Out: D = the device, FileName = the name, HL = the text after it
.proc ParseFileName
    LD IX,Basic::ParseFileName
    JR FloatToInteger::Go
.endproc

;; Closes a file.
;; In: A = the file's number
.proc CloseFile
    LD IX,Basic::CloseFile
    JR FloatToInteger::Go
.endproc

;; Raises an error.
;; In: E = its number
.proc ReportError
    LD IX,Basic::ReportError
    JR FloatToInteger::Go
.endproc

;; Prints a number.
;; In: HL = the number
.proc PrintInteger
    LD IX,Basic::PrintInteger
    JR FloatToInteger::Go
.endproc

;; Checks that a value is a string.
;; Errors: Type mismatch
.proc CheckString
    LD IX,Basic::CheckString
    JR FloatToInteger::Go
.endproc

;; Finds a variable, or makes it.
;; In: HL = the text
;; Out: DE = its value's address, HL = the text after it
.proc FindVariable
    LD IX,Basic::FindVariable
    JR FloatToInteger::Go
.endproc

;; Converts an integer without a sign to single precision.
;; In: HL = the integer
;; Out: Accumulator = the number
.proc UnsignedToSingle
    LD IX,Basic::UnsignedToSingle
    JR FloatToInteger::Go
.endproc

;; Makes a byte a function's value.
;; In: A = the byte
.proc ReturnByte
    LD IX,Basic::ReturnByte
    JR FloatToInteger::Go
.endproc

;; Gives a new string its place.
;; In: A = its length
;; Out: NewDescriptor = its length and address
.proc ReserveString
    LD IX,Basic::ReserveString
    JR FloatToInteger::Go
.endproc

;; Converts a number that isn't an integer to one, past <Basic::CintFunction>'s look at its type.
;; In: Accumulator = the number, single or double precision
;; Out: HL = the integer
.proc FloatToInteger
    LD IX,Basic::CintOfFloat
    Go:
    JR CallMain
.endproc

;; Prints a text of the main ROM.
;; In: HL = the text, which ends with a 0
.proc PrintText
    LD IX,Basic::PrintText
    JR FloatToInteger::Go
.endproc

;; Evaluates an expression.
;; In: HL = the text
;; Out: Accumulator = the value, HL = the text after it
.proc EvaluateExpression
    LD IX,Basic::EvaluateExpression
    JR CallMain
.endproc

;; Evaluates an expression as an address.
;; In: HL = the text
;; Out: DE = the address, HL = the text after it
.proc EvaluateAddress
    LD IX,Basic::EvaluateAddress
    JR CallMain
.endproc

;; Evaluates an expression as an integer.
;; In: HL = the text
;; Out: DE = the integer, A = D, HL = the text after it, zero = set for 0 to 255, negative = set for a negative one
.proc EvaluateInteger
    LD IX,Basic::EvaluateInteger
    JR CallMain
.endproc

;; Evaluates an expression as a byte.
;; In: HL = the text
;; Out: A = E = the byte, HL = the text after it
.proc EvaluateByte
    LD IX,Basic::EvaluateByte
    JR CallMain
.endproc

;; Gives back the space of the string just evaluated, if it is a temporary one.
;; Out: HL = its descriptor
.proc FreeStringOperand
    LD IX,Basic::FreeStringOperand
.endproc

;; Calls a routine of the main ROM. Interrupts are on when it returns.
;; In: IX = the routine, AF, BC, DE, HL = for the routine
.proc CallMain
    CALL CallSlot
    EI
    RET
.endproc
