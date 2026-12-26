; retrocore: style=strict
;; The Apple IIc Monitor's locations outside the Monitor: those it shares with the firmware, from Apple2cMemory.asm, and
;; the entries it calls in the firmware at $C100-$CFFF (Apple2cFirmware.asm), by ROM_VERSION where they moved.
;;
;; The IIc has no slots, so its firmware is always at $C100-$CFFF and the Monitor calls it directly. From the second ROM
;; on there is a second 16K bank, which the firmware switches in over the whole ROM, the Monitor included. Only the IIc
;; Plus's Monitor does so itself, with `RomBankToggle`; the code on both sides of a swap is laid out so that the next
;; instruction in the other bank goes on with the work.

.include "../Apple2cMemory.asm"

; The firmware's entries that every ROM has where the first one does.

;; Inherit: <Apple2cFirmware:MakeUppercase>
MakeUppercase = $C399

;; Inherit: <Apple2cFirmware:EchoCharacter>
EchoCharacter = $C3A6

;; Inherit: <Apple2cFirmware:StoreAtCursor>
StoreAtCursor = $C3B8

.if ROM_VERSION = $FF

;; Inherit: <Apple2cFirmware:HandleInterrupt>
HandleInterrupt = $C803

;; Inherit: <Apple2cFirmware:HandleInterrupt::WithStatus>
HandleInterruptWithStatus = $C806
.else

;; The first byte of the firmware's interrupt handler, for a BRK or an interrupt, which <IrqVector> points at.
;; Also: NEWIRQ (IICREF84)
HandleInterrupt = $C803
.endif

;; Inherit: <Apple2cFirmware:ScrollWindowUp>
ScrollWindowUp = $CB35

;; Inherit: <Apple2cFirmware:ClearLineWith>
ClearLineWith = $CBC2

;; Inherit: <Apple2cFirmware:ClearPortFlags>
ClearPortFlags = $CC04

;; Inherit: <Apple2cFirmware:ReadUnderCursor>
ReadUnderCursor = $CC1D

;; Inherit: <Apple2cFirmware:ShowCursor>
ShowCursor = $CC4C

;; Inherit: <Apple2cFirmware:UpdateCursor>
UpdateCursor = $CC70

;; Inherit: <Apple2cFirmware:GetCursorColumn>
GetCursorColumn = $CC9D

;; Inherit: <Apple2cFirmware:SetCursorColumnToY>
SetCursorColumnToY = $CCAD

;; Inherit: <Apple2cFirmware:EscapeMode>
EscapeMode = $CCCC

;; Inherit: <Apple2cFirmware:ReadKeyWithEscapes>
ReadKeyWithEscapes = $CCED

;; Inherit: <Apple2cFirmware:ControlRoutines>
ControlRoutines = $CD2A

;; Inherit: <Apple2cFirmware:PerformControl>
PerformControl = $CD54

;; Inherit: <Apple2cFirmware:HomeCursor>
HomeCursor = $CDA5

;; Inherit: <Apple2cFirmware:LeaveEightyColumns>
LeaveEightyColumns = $CDCD

;; Inherit: <Apple2cFirmware:ResetWindow>
ResetWindow = $CE0A
.if ROM_VERSION = $FF

; The first ROM's entries that moved in the later ones.

;; Inherit: <Apple2cFirmware:ResetMouse>
ResetMouse = $C41C

;; Inherit: <Apple2cFirmware:SelfTest>
SelfTest = $C77C

;; Inherit: <Apple2cFirmware:StartPaddleOrReadMouse>
StartPaddleOrReadMouse = $C7DE

;; Inherit: <Apple2cFirmware:PortDefaults>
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
