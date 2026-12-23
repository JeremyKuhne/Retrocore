; retrocore: style=strict
;; The numbers of the functions the Apple IIgs's Monitor has the firmware run: it loads one into Y and goes to
;; <Apple2gsMonitor:CallFirmware>, whose dispatcher finds the function's address in a table. Numbers below $80 are the
;; text screen's, with one table for the 80-column firmware's variants and one for 40 columns, and $80 and up are the
;; Monitor's commands and the rest.
;;
;; The commands' numbers count down from <FIRMWARE_CALL_TOOL> in the order of the entries at
;; <Commands::CallTool>.

;; The firmware function that prints the character in A in 80 columns, for <Apple2gsMonitor:ScreenOutByWidth>.
FIRMWARE_OUTPUT = $00

;; The firmware function that makes a key read in escape mode a command, for
;; <Apple2gsMonitor:Escape::ReadEscapeKey>: the arrow keys become letters.
FIRMWARE_ESCAPE_KEY = $01

;; The firmware function that waits for a key, for <KeyboardIn>.
FIRMWARE_KEYBOARD_IN = $03

;; The firmware function that sets <TextBase>/<TextBaseHigh> for a line, for <SetLineBase>.
FIRMWARE_LINE_BASE = $04

;; The firmware function that clears the window and homes the cursor, for <Home>.
FIRMWARE_HOME = $05

;; The firmware function that scrolls the window up a line, for <Apple2gsMonitor:Scroll>.
FIRMWARE_SCROLL = $06

;; The firmware function that clears from the cursor to the end of the line, for <Apple2gsMonitor:ClearToEndOfLine>.
FIRMWARE_CLEAR_TO_END_OF_LINE = $07

;; The firmware function that clears from a column to the end of the line, for <Apple2gsMonitor:ClearLineFrom>.
FIRMWARE_CLEAR_LINE_FROM = $08

;; The firmware function that resets its text state, for <Apple2gsMonitor:Startup::Reset>.
FIRMWARE_RESET = $09

;; The firmware function that clears from the cursor to the end of the window, for <Apple2gsMonitor:ClearToEndOfWindow>.
FIRMWARE_CLEAR_TO_END_OF_WINDOW = $0A

;; The firmware function that shows the cursor, before <Apple2gsMonitor:ReadKey> reads a key. In 80 columns it does
;; nothing.
FIRMWARE_READ_KEY = $0B

;; The firmware function that sets the window's width and bottom for 40 or 80 columns and moves the cursor to the
;; bottom line, for <Apple2gsMonitor:SetWindow>.
FIRMWARE_SET_WINDOW = $0C

;; The firmware function that gets the character under the 80-column cursor, for
;; <Apple2gsMonitor:LineInput::PickUnderCursor>.
FIRMWARE_CHARACTER_UNDER_CURSOR = $0D

;; The firmware function that finishes a hook that <Apple2gsMonitor:SetHook> stored.
FIRMWARE_SET_HOOK = $0E

;; The firmware function that shows memory from A1 to A2, a line at a time.
FIRMWARE_EXAMINE = $80

;; The firmware function that runs the P command: finds a pattern in memory.
FIRMWARE_FIND_PATTERN = $81

;; The firmware function that runs the M command: copies memory.
FIRMWARE_MOVE = $82

;; The firmware function that runs the V command: compares two ranges of memory.
FIRMWARE_VERIFY = $83

;; The firmware function that runs the "!" command: the mini-assembler.
FIRMWARE_ASSEMBLE = $84

;; The firmware function that stores the number typed after ":" in memory.
FIRMWARE_STORE = $85

;; The firmware function that runs the T command, through a vector in bank $E1.
FIRMWARE_TRACE = $86

;; The firmware function that runs the S command, through a vector in bank $E1.
FIRMWARE_STEP = $87

;; The firmware function that runs the R command: goes on with a program that a BRK stopped.
FIRMWARE_RESUME = $88

;; The firmware function that runs the "=" command: sets a register, shows or sets the time, or converts a number
;; between hexadecimal and decimal.
FIRMWARE_SET_VALUE = $89

;; The firmware function that runs the L command: disassembles instructions.
FIRMWARE_LIST = $8A

;; The firmware function that runs the "\" command, which begins and ends the pattern for P.
FIRMWARE_START_PATTERN = $8B

;; The firmware function that runs the Z command: fills memory with a byte.
FIRMWARE_FILL = $8C

;; The firmware function that runs the quotation mark command: stores text in memory.
FIRMWARE_STORE_TEXT = $8D

;; The firmware function that runs the G command: calls a program in bank $00 that returns with RTS.
FIRMWARE_GO = $8E

;; The firmware function that runs the X command: calls a program in any bank that returns with RTL.
FIRMWARE_EXECUTE = $8F

;; The firmware function that runs the U command: calls a Toolbox function.
FIRMWARE_CALL_TOOL = $90
.if ROM_VERSION = 0

;; The firmware function that resets the serial ports, the Monitor's modes and the ADB devices, for
;; <Startup::ResetDevices>.
FIRMWARE_RESET_DEVICES = $91

;; The firmware function that shows the saved registers, for <ShowRegisters>.
FIRMWARE_SHOW_REGISTERS = $92
.else

;; The firmware function that runs the Control-N command: sets the saved e, m and x flags to 0, native mode with
;; 16-bit registers.
FIRMWARE_NATIVE_MODE = $91

;; The firmware function that runs the "#" command: adds the Monitor and the Memory Peeker to the classic desk
;; accessories.
FIRMWARE_INSTALL_ACCESSORIES = $92
.endif

;; The firmware function that shows where a BRK stopped a program and its registers, for <ShowBreak>.
FIRMWARE_SHOW_BREAK = $93

;; The firmware function that reads a number or an address, and the character after it, from the input line, for
;; <ReadCommandNumber>.
FIRMWARE_READ_NUMBER = $94

;; The firmware function that reads a game paddle, for <ReadPaddle>.
FIRMWARE_READ_PADDLE = $95

;; The firmware function that gives the Monitor's saved registers and modes their standard values, for the Control-R
;; command and <CommandLine>.
FIRMWARE_RESET_REGISTERS = $96

;; The firmware function that prints the address in PC, then decodes the instruction there.
FIRMWARE_PRINT_PC_AND_DECODE = $97

;; The firmware function that shows "Check startup device!" and waits, for <Apple2gsMonitor:Startup::PowerUp>.
FIRMWARE_NO_STARTUP_DEVICE = $98

;; The firmware function that disassembles the instruction at PC, for <PrintInstruction>.
FIRMWARE_PRINT_INSTRUCTION = $99

;; The firmware function that gets the length of a 65C816 instruction from its opcode, for <GetInstructionLength>.
FIRMWARE_INSTRUCTION_LENGTH = $9A

;; The firmware function that moves the cursor left, for <Apple2gsMonitor:Backspace>: negative when it was in the first
;; column.
FIRMWARE_CURSOR_LEFT = $9B

;; The firmware function that moves the cursor to the window's last column, for <Apple2gsMonitor:Backspace>.
FIRMWARE_CURSOR_TO_LINE_END = $9C

;; The firmware function that starts the hardware and the Toolbox, for <Startup::PrepareMachine>.
FIRMWARE_POWER_UP = $9D

;; The firmware function that rings the Control Panel's bell, for <RingBell>.
FIRMWARE_BELL = $9E

;; The firmware function that gets the length of a 6502 instruction from its opcode, for <GetInstructionLength>.
FIRMWARE_INSTRUCTION_LENGTH_6502 = $9F

;; The firmware function that rings the firmware's own bell tone, without the bell's vector, for <ResetBell>.
FIRMWARE_BELL_TONE = $A0

;; The firmware function that adds, subtracts, multiplies or divides, for the "+", "-", "*" and "_" commands.
FIRMWARE_ARITHMETIC = $A1

;; The firmware function that turns the 80-column firmware on.
FIRMWARE_TURN_ON_80 = $A2
.if ROM_VERSION != 0

;; The firmware function that resets the serial ports, the Monitor's modes and the ADB devices, for
;; <Startup::ResetDevices>.
FIRMWARE_RESET_DEVICES = $A3

;; The firmware function that shows the machine's name, the copyright notices and the ROM version at power-up.
FIRMWARE_SHOW_COPYRIGHT = $A4

;; The firmware function that shows the saved registers, for <ShowRegisters>.
FIRMWARE_SHOW_REGISTERS = $A5
.endif
.if ROM_VERSION = 3

;; The firmware function that turns the copying of text page two on or off, by the hardware or a heartbeat task, for
;; <ToggleTextPage2Copy>.
FIRMWARE_TOGGLE_TEXT_PAGE_2_COPY = $A6

;; The firmware function that turns the hardware's shadowing of text page two on or off, as <ToggleTextPage2Copy> left
;; it.
FIRMWARE_SET_TEXT_PAGE_2_SHADOW = $A7

;; The firmware function that shows the machine's name on the screen's top line, for
;; <Apple2gsMonitor:Startup::ShowTitle>.
FIRMWARE_SHOW_NAME = $A8

;; The firmware function that shows text page one, for <Commands::ShowText>.
FIRMWARE_SHOW_TEXT = $A9

;; The firmware function that runs the Control-T command: shows text page one, or the screen that a program had.
FIRMWARE_TOGGLE_TEXT = $AA
.endif
