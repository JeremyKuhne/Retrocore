; retrocore: style=strict
;; The TI-99/4A's scratchpad, chips and keyboard scan
;;
;; A project includes it as <machine.inc> on the TI-99/4A. The console has 256 bytes of RAM a program can address,
;; the scratchpad, whose top part its ROM uses; the video chip has 16K of its own, reached a byte at a time through
;; the ports from $8800, as the GROMs are through the ports from $9800. The ports are on even addresses, and take and
;; give a byte in the high half of a register, as `MOVB` moves one. Each keeps the name TI's *Editor/Assembler* manual
;; gives it.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_TI99), "machine.inc for the TI-99/4A is for targets whose machine is a TI-99/4A."

; The scratchpad.

;; The scratchpad's first byte: 256 bytes, the console's RAM on the processor's 16-bit bus. The memory map says which
;; of them a program may use.
;; Also: PAD (TIEA81)
Scratchpad = $8300

;; The low byte of the address, in <Scratchpad>, of the top of the console's subroutine stack. <KeyboardScan> pushes two
;; bytes, at two past it: at $8380 with $7E here, which the console starts with, and over a program at $8302 with the 0
;; a bare program finds.
GplStackPointer = $8373

;; The keyboard unit <KeyboardScan> reads: 0 for the whole keyboard, 1 for its left side and joystick 1, 2 for its
;; right side and joystick 2.
KeyboardUnit = $8374

;; The key <KeyboardScan> found, or $FF for none: its ASCII code for the whole keyboard, and a number of its own for half
;; of it.
KeyCode = $8375

;; Joystick up and down, as <KeyboardScan> read it for <KeyboardUnit> 1 or 2: $04 up, $00 centered, $FC down.
JoystickY = $8376

;; Joystick left and right, as <KeyboardScan> read it for <KeyboardUnit> 1 or 2: $04 right, $00 centered, $FC left.
JoystickX = $8377

;; The console's status byte. <KeyboardScan> sets its <NEW_KEY> bit for a key that was not down at the last scan.
GplStatus = $837C

;; The console's copy of VDP register 1, which <KeyboardScan> writes to the register when a key is pressed: a program
;; that calls it keeps the register's value here, as the 0 a bare program finds would blank the screen.
VdpRegister1Copy = $83D4

;; The workspace of the console's own routines, R0 to R15, and the one a bare program starts with.
;; Also: GPLWS (TIEA81)
GplWorkspace = $83E0

;; The bit of <GplStatus> that says <KeyCode> is a new key.
NEW_KEY = $20

; The chips.

;; The sound chip's register: writes set its three tones, its noise and their volumes.
;; Also: SOUND (TIEA81)
SoundData = $8400

;; Reads the byte of video RAM at the address set through <VdpWriteAddress>, which then moves to the next.
;; Also: VDPRD (TIEA81)
VdpReadData = $8800

;; Reads the VDP's status, and clears its interrupt: $80 the interrupt, $40 a fifth sprite on a line, whose number is
;; the low five bits, and $20 two sprites touching.
;; Also: VDPSTA (TIEA81)
VdpStatus = $8802

;; Writes a byte to video RAM at the address set through <VdpWriteAddress>, which then moves to the next.
;; Also: VDPWD (TIEA81)
VdpWriteData = $8C00

;; Sets the VDP's address, in two writes, the low byte first: the high byte has $40 added to write video RAM, and
;; neither high bit set to read it. A high byte of $80 and a register's number puts the low byte in that register.
;; Also: VDPWA (TIEA81)
VdpWriteAddress = $8C02

;; Reads the Speech Synthesizer's status or data. The instruction that reads it, and the 12 microseconds' wait after
;; it, run from <Scratchpad>, as the 8-bit bus is taken until the byte is ready.
;; Also: SPCHRD (TIEA81)
SpeechRead = $9000

;; Writes a command or data to the Speech Synthesizer.
;; Also: SPCHWT (TIEA81)
SpeechWrite = $9400

;; Reads the byte of GROM at the address set through <GromWriteAddress>, which then moves to the next.
;; Also: GRMRD (TIEA81)
GromReadData = $9800

;; Reads the GROMs' address, in two reads, the high byte first: it is one past the address of the next byte
;; <GromReadData> gives, and reading it loses it, so a program sets it again.
;; Also: GRMRA (TIEA81)
GromReadAddress = $9802

;; Writes a byte to GRAM, where a cartridge has it: a GROM takes none.
;; Also: GRMWD (TIEA81)
GromWriteData = $9C00

;; Sets the GROMs' address, in two writes, the high byte first.
;; Also: GRMWA (TIEA81)
GromWriteAddress = $9C02

; The text screen, as the console's ROM starts the VDP.

;; The screen's width in characters.
SCREEN_COLUMNS = 32

;; The screen's height in characters.
SCREEN_ROWS = 24

; The console's ROM.

;; $000E: scans the keyboard, or half of it and a joystick, called with `BL` from <GplWorkspace>, all of whose
;; registers it uses, and returning through R11. The console's GPL interpreter keeps what it needs, but a bare program,
;; which only the console's RESET runs before, sets it all first: R13 = <GromReadData>, R15 = <VdpWriteAddress>,
;; <GplStackPointer> and <VdpRegister1Copy>. It moves the VDP's address, and leaves $83C6 to $83CA for its next call.
;; In: WP = <GplWorkspace>, KeyboardUnit = the unit, GplStackPointer = the stack's place, VdpRegister1Copy = the value
;;     VDP register 1 has
;; Out: KeyCode = the key, or $FF for none, GplStatus = <NEW_KEY> for a new key, 0 for an old one
;; Also: SCAN (TIEA81)
KeyboardScan = $000E

.endif
