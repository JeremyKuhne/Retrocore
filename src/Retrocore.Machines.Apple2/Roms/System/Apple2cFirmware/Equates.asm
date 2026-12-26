; retrocore: style=strict
;; The Apple IIc firmware's equates: the Monitor's entries it calls, the IIc's own switches, the bytes it keeps in the
;; screen holes, the serial chips' registers and bits, and the values several of its files use.

; Two page-zero locations that are not in IIeEquates.asm, because DOS has names of its own spelled the same.

;; Inherit: <Monitor:LOC1>
LOC1 = $01

;; Inherit: <Monitor:CV>
CV = $25

; The Monitor's entries, each at the address it has in every IIc ROM.

;; Inherit: <Monitor:BreakFromFirmware>
BreakFromFirmware = $FA47

;; The Monitor's paddle routine, after the timers have started.
.scope ReadPaddle

;; Measures the paddle's time, once its timers run.
;; In: X = the paddle
;; Out: Y = the position
Timed = $FB21

.endscope

;; Moves the cursor right, to the next line's start at the window's right edge.
AdvanceColumns = $FBA0

;; Inherit: <Monitor:ModelId>
ModelId = $FBB3

;; Inherit: <Monitor:BaseAddress>
BaseAddress = $FBC1

;; Performing one of the control characters the oldest Apple IIs have.
.scope ScreenOutDirect

;; Performs Return, line feed, backspace and the bell; any other character it returns as it is.
;; In: A = the character, with bit 7 set
;; Out: A = the character when it is none of the four
Control = $FC04

.endscope

;; Inherit: <Monitor:CursorUp>
CursorUp = $FC1A

;; Inherit: <Monitor:VerticalTab>
VerticalTab = $FC22

;; Inherit: <Monitor:SetLineBase>
SetLineBase = $FC24

;; Inherit: <Monitor:ClearToEndOfWindow>
ClearToEndOfWindow = $FC42

;; Inherit: <Monitor:Home>
Home = $FC58

;; Inherit: <Monitor:LineFeed>
LineFeed = $FC66

;; Setting the text base address for the cursor's line.
.scope SetCursorLine

;; Sets <TextBase>/<TextBaseHigh> for line A, and <EightyColumns::CursorLine> to it.
;; In: A = the line
ToA = $FC88

.endscope

;; Inherit: <Monitor:ClearToEndOfLine>
ClearToEndOfLine = $FC9C

;; Clearing a line.
.scope ClearLineFrom

;; Clears the whole of the line at <TextBase>.
Whole = $FCA0

.endscope

;; Jumps to a routine of `ControlRoutines`. The Monitor has it for want of room here.
;; In: X = twice the routine's index
RunControl = $FCA4

;; Inherit: <Monitor:Delay>
Delay = $FCA8

;; Inherit: <Monitor:ReadKey>
ReadKey = $FD0C

;; Inherit: <Monitor:KeyboardIn>
KeyboardIn = $FD1B

;; Turns escape sequences off again (<MODE_NO_ESCAPES>), until the Monitor next reads or echoes a line.
;; Keeps: A, X, Y
EndEscapes = $FD44

;; Inherit: <Monitor:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Monitor:ScreenOut>
ScreenOut = $FDF0

;; Inherit: <Monitor:ScreenOutNoInverse>
ScreenOutNoInverse = $FDF6

;; Inherit: <Monitor:SetInverse>
SetInverse = $FE80

;; Inherit: <Monitor:SetNormal>
SetNormal = $FE84

;; Inherit: <Monitor:SetKeyboard>
SetKeyboard = $FE89

;; Inherit: <Monitor:SetScreen>
SetScreen = $FE93

;; The Monitor's routines that move the cursor along its line, in 40 or 80 columns.
.scope CursorPosition

;; Moves the cursor to column 0.
;; Out: A = 0
;; Keeps: X, Y
Start = $FEE9

;; Moves the cursor to column A.
;; In: A = the column
;; Out: A = the column again
;; Keeps: X, Y
SetToA = $FEEC

.endscope

;; Saving the registers.
.scope SaveRegisters

;; Inherit: <Monitor:SaveRegisters::Return>
Return = $FF58

.endscope

;; Inherit: <Monitor:IrqVector>
IrqVector = $FFFE

; The IIc's own switches.

;; Bit 7 is set while the mouse's horizontal movement interrupts.
;; Also: MOUXINT (IICREF84)
MouseXInterrupt = $C015

;; Bit 7 is set while the mouse's vertical movement interrupts.
;; Also: MOUYINT (IICREF84)
MouseYInterrupt = $C017

;; Bit 7 is set while the start of vertical blanking interrupts.
;; Also: VBLINT (IICREF84)
VerticalBlankInterrupt = $C019

;; Ends the mouse's movement interrupts, on any access.
;; Also: MOUCLR (IICREF84)
ClearMouseInterrupts = $C048

;; The first of the eight interrupt switches at $C058-$C05F, which answer in place of the annunciators only between
;; <InterruptSwitchesOn> and <InterruptSwitchesOff>.
;;
;; In order they turn the mouse's interrupts off and on, turn vertical blanking's off and on, and make X0, then Y0,
;; interrupt as it rises and as it falls: the signals whose edges are the mouse's steps, where <MouseX1> and <MouseY1>
;; give the direction.
;; Also: IOU (IICREF84), MOUDSBL (IICREF84)
InterruptSwitches = $C058

;; Turns vertical blanking's interrupts off, among <InterruptSwitches>.
VerticalBlankOff = $C05A

;; Turns vertical blanking's interrupts on, among <InterruptSwitches>.
VerticalBlankOn = $C05B

;; The mouse's button: bit 7 is clear while it is down.
;; Also: MOUBUT (IICREF84)
MouseButton = $C063

;; The direction of the mouse's horizontal movement, in bit 7.
;; Also: MOUX1 (IICREF84)
MouseX1 = $C066

;; The direction of the mouse's vertical movement, in bit 7.
;; Also: MOUY1 (IICREF84)
MouseY1 = $C067

;; Takes <InterruptSwitches> out again, on a write.
;; Also: IOUDSBL (IICREF84)
InterruptSwitchesOff = $C078

;; Brings <InterruptSwitches> in, on a write. Like every address from $C070 to $C07F it also ends vertical blanking's
;; interrupt and starts the paddles' timers.
;; Also: IOUENBL (IICREF84)
InterruptSwitchesOn = $C079

; <EightyColumns::Mode>'s other bits.

;; <EightyColumns::Mode>'s bit 7: `BASIC` uses the video firmware, not Pascal.
;; Also: M_PASCAL (IICREF84)
MODE_BASIC = %10000000

;; <EightyColumns::Mode>'s bit 5: an escape sequence turned the control characters off.
;; Also: M_CTL2 (IICREF84)
MODE_CONTROLS_OFF = %00100000

;; <EightyColumns::Mode>'s bit 4: Pascal's cursor is hidden.
;; Also: M_CURSOR (IICREF84)
MODE_CURSOR_OFF = %00010000

;; <EightyColumns::Mode>'s bit 3 in Pascal: a GOTOXY has started, and its column and line come next.
;; Also: M_GOXY (IICREF84)
MODE_GOTOXY = %00001000

;; <EightyColumns::Mode>'s bit 2: text is inverse, for Pascal.
;; Also: M_VMODE (IICREF84)
MODE_INVERSE = %00000100

;; <EightyColumns::Mode>'s bit 0: no MouseText, so inverse capitals written as $40-$5F show as such.
;; Also: M_MOUSE (IICREF84)
MODE_MOUSETEXT_OFF = %00000001

; The screen holes that belong to no port, each used for a moment.

;; The language card's state, which <SwitchRomIn> saves for <RestoreLanguageCard>: what to add to
;; <LanguageCardRomWriteBank2>'s address for the switch that brings it back. <Mouse::SetMouse> uses it as scratch.
;; Also: ROMSTATE (IICREF84), MOUTEMP (IICREF84)
LanguageCardState = $0478

;; The control character <PerformControl> looks up.
;; Also: TEMP1 (IICREF84)
ControlCharacter = $04F8

;; The line a scroll is at.
;; Also: TEMPA (IICREF84)
ScrollLine = $0578

;; The bytes a scroll copies of a line, or of half a line in 80 columns, less one or not by the window's edges.
;; Also: TEMPY (IICREF84)
ScrollWidth = $05F8

;; The bits of the serial chip's register that a command keeps.
;; Also: TEMP (IICREF84)
KeptBits = $06F8

; More of the video firmware's bytes, in port 3's screen holes.
.scope EightyColumns continued

;; The column of Pascal's GOTOXY, once it came, or $FF while the firmware waits for it.
;; Also: XCOORD (IICREF84)
GotoXYColumn = $06FB

;; What the next blink puts at the cursor: the cursor's character, or the one it covers.
;; Also: NXTCUR (IICREF84)
NextCursorCharacter = $077B

.endscope

;; The serial ports' bytes in the screen holes, their buffers and the serial chips.
;;
;; The firmware keeps the high byte of the port's ROM page in X, $C1 for port 1 and $C2 for port 2, so the addresses
;; indexed by it are $C0 below the ports' screen holes.
.scope Serial

;; X for port 1, the printer's.
PORT1 = $C1

;; X for port 2, the modem's.
PORT2 = $C2

;; The port's mode: <MODE_COMMAND> and <MODE_TERMINAL>.
;; Also: SERMODE (IICREF84)
Mode = $0478 - $C0

;; The serial chip's status when the interrupt handler last looked at the port.
;; Also: ASTAT (IICREF84)
InterruptStatus = $04F8 - $C0

;; The characters of a printer's line, or 0 for a port that sends no Return or blanks of its own.
;; Also: PWDTH (IICREF84)
LineWidth = $0578 - $C0

;; What the port's external interrupt does: <EXTERNAL_BUFFERED> and <EXTERNAL_TO_USER>. Port 1's is a line of the
;; external drive's connector, and port 2's comes from the keyboard (<KeyInterruptMode>).
;; Also: EXTINT (IICREF84)
ExternalInterruptMode = $05F8 - $C0

;; <ExternalInterruptMode> of port 1.
;; Also: EXTINT2 (IICREF84)
Port1InterruptMode = ExternalInterruptMode + PORT1

;; <ExternalInterruptMode> of port 2, for the keyboard's interrupt: with <EXTERNAL_BUFFERED> the keys typed ahead go
;; into the keyboard's buffer.
;; Also: TYPHED (IICREF84)
KeyInterruptMode = ExternalInterruptMode + PORT2

;; The cursor's character before a command started.
;; Also: OLDCUR (IICREF84)
CursorBeforeCommand = $0679

;; The cursor's character for the end of terminal mode: <Serial::CursorBeforeCommand> as the mode started.
;; Also: OLDCUR2 (IICREF84)
CursorBeforeTerminal = $067A

;; The character that starts a command, or 0 for none.
;; Also: ESCHAR (IICREF84)
CommandCharacter = $06F8 - $C0

;; What the port does with characters: <FLAG_ECHO>, <FLAG_LINE_FEED> and <FLAG_COMMUNICATIONS>.
;; Also: FLAGS (IICREF84)
Flags = $0778 - $C0

;; The characters printed on this line.
;; Also: COL (IICREF84)
LineColumn = $07F8 - $C0

;; The number typed in a command. The later ROMs have it in port 6's screen holes, as `AppleTalk::DriverPage` and then
;; the mouse are in port 7's.
;; Also: NUMBER (IICREF84)
.if ROM_VERSION = $FF
CommandNumber = $047F
.elseif ROM_VERSION = 0
CommandNumber = $047E
.else
CommandNumber = $077E
.endif

;; Where the next character goes in <Buffer>. The keyboard's part of the buffer has its own, $80 bytes further
;; (<KeyWritePosition>).
;; Also: TWSER (IICREF84)
WritePosition = SerialBufferOwner + $80

;; Where the next key goes in <Buffer>, $80-$FF.
;; Also: TWKEY (IICREF84)
KeyWritePosition = WritePosition + KEY_BUFFER

;; Where the next character comes from in <Buffer>; the buffer is empty when it is the same as <WritePosition>. The
;; keyboard's is $80 bytes further (<KeyReadPosition>).
;; Also: TRSER (IICREF84)
ReadPosition = WritePosition + $0100

;; Where the next key comes from in <Buffer>, $80-$FF.
;; Also: TRKEY (IICREF84)
KeyReadPosition = ReadPosition + KEY_BUFFER

;; What emptying the keyboard's buffer sets besides <KeyWritePosition>: <KeyReadPosition>, but for the third ROM ($03),
;; where it is still the first two ROMs' address of that. So <KeyReadPosition> stays as it was, and the buffer isn't
;; empty but has what lies between the two. The fourth ROM has it right.
.if ROM_VERSION = 3
FlushedReadPosition = $06FF
.else
FlushedReadPosition = KeyReadPosition
.endif

;; The buffers, in auxiliary memory: 128 characters from the serial port, then 128 from the keyboard.
;; Also: THBUF (IICREF84)
Buffer = $0800

;; Y for the serial port's part of the buffer.
SERIAL_BUFFER = $00

;; Y for the keyboard's part of the buffer.
KEY_BUFFER = $80

;; The bits of a position in half the buffer: at 0, it has reached the half's end.
BUFFER_POSITION_BITS = $7F

; <Serial::Mode>'s bits.

;; A command has started, and the next characters belong to it.
MODE_COMMAND = %10000000

;; Terminal mode: the keyboard goes to the port and the port to the screen.
MODE_TERMINAL = %01000000

; <Serial::Flags>' bits.

;; What is sent shows on the screen too.
FLAG_ECHO = %10000000

;; A line feed follows each Return.
FLAG_LINE_FEED = %01000000

;; The port is for communications: it can be read, and has terminal mode.
FLAG_COMMUNICATIONS = %00000001
.if ROM_VERSION != $FF

;; The keyboard is not read while the port is waited on, from the second ROM on: the F command turns it on and off.
FLAG_NO_KEYBOARD = %00010000

; The second bank's flags.

;; XON and XOFF from the other end say when to send: the X command turns it on and off.
FLAG_XON_XOFF = %00100000

;; Line feeds that come go to the program: the M command turns them off and on.
FLAG_KEEP_LINE_FEEDS = %00001000

;; A character came while the port looked for XON, and is held at <HeldCharacter>.
FLAG_CHARACTER_HELD = %00000100

;; The other end has sent XOFF, and not yet XON.
FLAG_STOPPED = %00000010

;; The character of port 1 that <FLAG_CHARACTER_HELD> is about. Port 2's is $80 bytes further.
HeldCharacter = $05FE
.endif

; <Serial::ExternalInterruptMode>'s bits.

;; The firmware buffers what interrupts: keys only, as port 1's interrupt has nothing to buffer.
EXTERNAL_BUFFERED = %10000000

;; The interrupt goes on to the program's handler.
EXTERNAL_TO_USER = %01000000

; The serial chips, 6551s. The firmware reaches a chip's registers with Y = the port's byte in <ChipIndex>, $A0 or $B0,
; so the addresses here are that much below $C098 and $C0A8.

;; What the registers' addresses are below port 1's chip, for Y = the port's byte in <ChipIndex>.
CHIP_BASE = $A0

;; The chip's data register.
;; Also: SDATA (IICREF84)
ChipData = $C098 - CHIP_BASE

;; The chip's status register. Reading it ends the chip's interrupt, and writing it resets the chip.
;; Also: SSTAT (IICREF84)
ChipStatus = $C099 - CHIP_BASE

;; The chip's command register: parity, echo, the transmitter, the receiver's interrupt and DTR.
;; Also: SCOMD (IICREF84)
ChipCommand = $C09A - CHIP_BASE

;; The chip's control register: stop bits, bits of a character, clock and speed.
;; Also: SCNTL (IICREF84)
ChipControl = $C09B - CHIP_BASE

;; <Serial::ChipStatus>'s bit 6, the DSR input: set for port 2 while the keyboard has a key.
STATUS_DSR = %01000000

;; <Serial::ChipStatus>'s bit 5, the DCD input: set while the other end is not ready.
STATUS_NOT_READY = %00100000

;; <Serial::ChipStatus>'s bit 4: the chip can take a character to send.
STATUS_CAN_SEND = %00010000

;; <Serial::ChipStatus>'s bit 3: a character came.
STATUS_RECEIVED = %00001000

;; <Serial::ChipCommand>'s bits 2 and 3: the transmitter.
COMMAND_TRANSMITTER = %00001100

;; <Serial::ChipCommand>'s transmitter with its interrupt on.
COMMAND_TRANSMIT_INTERRUPT = %00000100

;; <Serial::ChipCommand>'s transmitter sending a break.
COMMAND_BREAK = %00001100

;; <Serial::ChipCommand>'s bit 1: the receiver's interrupt is off.
COMMAND_NO_RECEIVE_INTERRUPT = %00000010

;; <Serial::ChipCommand>'s bit 0: DTR, with the receiver and the interrupts on.
COMMAND_DTR = %00000001

.endscope

; The memory state that HandleInterrupt pushes, a bit for each switch it changes. For a BRK it goes to
; SavedMachineState.

;; The auxiliary zero page and stack were in.
STATE_AUX_ZERO_PAGE = %10000000

;; 80STORE and PAGE2 were both on, so auxiliary memory's text page was in.
STATE_PAGE2 = %01000000

;; Reads came from auxiliary memory.
STATE_AUX_READ = %00100000

;; Writes went to auxiliary memory.
STATE_AUX_WRITE = %00010000

;; The language card's RAM was read, in bank 1: two writes to <LanguageCardBank1ReadWrite> bring it back.
STATE_BANK1 = %00001100

;; The language card's RAM was read, in bank 2: a write to each bank's switch brings it back, bank 2's last.
STATE_BANK2 = %00001010

;; The status register's bit that an interrupt pushes as 1 for a BRK.
BREAK_FLAG = %00010000

;; The 6502's stack page. While the auxiliary one is in, its first byte has main's stack pointer, by the IIe's
;; convention.
MainStackPointer = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack's pointer, in that page, while it runs on main's.
AuxStackPointer = $0101

;; The status register with only its interrupt mask set.
INTERRUPTS_OFF = %00000100

; Characters and opcodes.

;; A character's bits without bit 7.
ASCII_BITS = %01111111

;; Bit 7 of a character on the screen: set for normal, clear for inverse.
NORMAL_BIT = %10000000

;; The bits that make a letter's capital, without bit 7.
CAPITAL_BITS = %01011111

;; Control-Q, XON.
KEY_XON = Ascii::DC1 | $80
.if ROM_VERSION != $FF

;; Control-S, XOFF.
KEY_XOFF = Ascii::DC3 | $80
.endif

;; The opcode of bcc: with the carry set it is not taken, so that it skips the next byte, its operand.
OPCODE_BCC = $90

;; The opcode of bcs: with the carry clear it is not taken, so that it skips the next byte.
OPCODE_BCS = $B0

.if ROM_VERSION != $FF
;; The opcode of bne: with a result of 0 it is not taken, so that it skips the next byte.
OPCODE_BNE = $D0

.endif
;; The opcode of beq: with a result other than 0 it is not taken, so that it skips the next byte.
OPCODE_BEQ = $F0

;; The opcode of ldy with an absolute address, which skips the next two bytes.
OPCODE_LDY_ABSOLUTE = $AC

; Pascal's firmware protocol: a port's page has <PASCAL_SIGNATURE> at $Cn0B, its kind of device at $Cn0C, and its
; entries' offsets in the page from $Cn0D.

;; The protocol's signature, at $Cn0B.
PASCAL_SIGNATURE = $01

;; The error a Pascal entry returns in X for a request it doesn't know.
PASCAL_BAD_REQUEST = 3

;; The serial ports' error for a status request other than 0 and 1.
PASCAL_BAD_STATUS = $40
