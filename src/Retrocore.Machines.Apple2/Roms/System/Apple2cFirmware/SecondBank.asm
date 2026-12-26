; retrocore: style=strict
;; Where the first ROM bank's firmware goes in the second bank, by ROM_VERSION where the places differ.
;;
;; From the second ROM on the IIc has two banks of 16K, and any access to <RomBankToggle> swaps them for the whole of
;; $C100-$FFFF. The addresses here are the second bank's: only code that has just swapped the banks can jump to them.
.scope SecondBank

;; Handles an interrupt of the mouse, then of the serial ports: the first ROM's `Mouse::HandleInterrupt` and
;; `Serial::HandleInterrupt`.
HandleInterrupt = $C100

;; Sends a character to a port's chip once it can take it, and a line feed after a Return.
SendToChip = $C24F

;; Reads the status of a port's chip.
ReadStatus = $C2AC

;; Takes a character that came from a port.
Receive = $C2C3

;; Takes the next character out of a buffer.
TakeFromBuffer = $C2F7

;; Copies memory between main and auxiliary RAM.
CopyMainAux = $C34E

;; Jumps to an address in main or auxiliary memory.
JumpMainAux = $C397
.if ROM_VERSION = 5

;; The accelerator's calls.
CallAccelerator = $FD00
.else

;; The calls to the AppleTalk network, in the second ROM ($00). The third and the fourth have the memory card's code
;; there.
CallAppleTalk = $C580
.endif

;; Turns a port's terminal mode on or off.
SetTerminalMode = $C7F1

;; Takes a character that may belong to a serial port's command.
TakeCommand = $C806

;; Returns to the first bank from a call that has pushed X and then the language card's switch, and brings that switch
;; back.
ReturnWithLanguageCard = $C80E

;; Reads the ROM in place of the language card's RAM, and returns in Y the switch that brings the RAM back.
SwitchRomIn = $C816
.if ROM_VERSION != 5

;; The calls to the disk drives on the disk port, SmartPort's and ProDOS's.
SmartPortCall = $C880
.endif

;; Puts the mouse's position into <InputBuffer> for `BASIC`.
ReadMouseLine = $D400
.if ROM_VERSION = 0

;; The self-test.
SelfTest = $D4A9

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4E0
.elseif ROM_VERSION = 5

;; The self-test.
SelfTest = $D48E

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4CB
.else

;; The self-test.
SelfTest = $D48E

;; Types the names of the people who made the machine into <InputBuffer>.
TypeNames = $D4C5
.endif
.if ROM_VERSION != 0
.if ROM_VERSION = 5

;; How far the IIc Plus's ROM moves the mouse's calls.
MOVED_UP = $0D
.else

;; How far the IIc Plus's ROM moves the mouse's calls: this ROM doesn't.
MOVED_UP = 0
.endif

;; Starts the program on the memory card.
.if ROM_VERSION = 5
StartMemoryCard = $C6C2
.else
StartMemoryCard = $C6B4
.endif

;; The mouse's SETMOUSE.
SetMouse = $C6C2 + MOVED_UP

;; The mouse's SERVEMOUSE.
ServeMouse = $C6CD + MOVED_UP

;; The mouse's READMOUSE.
ReadMouse = $C6D8 + MOVED_UP

;; The mouse's CLEARMOUSE.
ClearMouse = $C6E3 + MOVED_UP

;; The mouse's CLAMPMOUSE.
SetBounds = $C6EE + MOVED_UP

;; The mouse's HOMEMOUSE.
HomeMouse = $C6F9 + MOVED_UP

;; The mouse's INITMOUSE.
ResetMouse = $C704 + MOVED_UP

;; Performs a call to the memory card.
CallMemoryCard = $D800
.endif

.endscope
