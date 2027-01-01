; rom: $FF00-$FFFF sha256=4692348893dbe65eab7e17a7a4cc8e37a4dddbd8f8c313a56bb701946221c3b5
; data: $FF9A-$FF9F
; data: $FFFA-$FFFF
;; The names of the OSI Model 400's H/D/M boot PROM, $FF00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; Where the next byte from the disk is stored, low byte first.
;; See: <LoadAddressHigh>
LoadAddress = $FD

.scope Reset

;; The screen address being cleared, in <LoadAddress> before any load.
ScreenPointer = $FD

.endscope


;; The high byte of <LoadAddress>, which is the start's again once the load is done.
LoadAddressHigh = $FE

.scope Reset continued

;; The high byte of <ScreenPointer>.
ScreenPointerHigh = $FE

.endscope


;; The pages of the track still to load.
PagesLeft = $FF

;; Where NMI goes: RAM in page 1, for a program to fill.
NmiHandler = $0130

;; Where IRQ and BRK go: RAM in page 1, for a program to fill.
IrqHandler = $01C0

;; Where D runs what it loaded from track 0.
DiskProgram = $2200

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

;; Where a system with a hard disk has its boot code.
HardDiskBoot = $FD00

;; The serial monitor's routine that waits for a key from the terminal, echoes it, and returns with carry set.
;; Also: INCH (OSIPM)
ReadCharacter = $FE00

;; The PROM monitor's second byte: 0 for the serial monitor, whose first instruction reads <AciaControl>.
MonitorSecondByte = $FE01

;; The serial monitor's routine that sends A to the terminal.
;; Also: OUTCH (OSIPM)
WriteCharacter = $FE0B

;; A video system's monitor's (the 65V's) routine that waits for a key from the keyboard.
;; Also: INPUT (OSIPM)
ReadKeyboard = $FEED

;; The PROM monitor's copy of the reset vector, the address it starts at.
MonitorResetVector = $FEFC

;; Sets up the disk's PIA, steps the head to track 0, loads the track and unloads the head.
;; Out: LoadAddress = the address the track was loaded at, X = its high byte
LoadTrackZero = $FF00

;; Waits for X units of about 1.25 ms at 1 MHz.
;; In: X = the units, 1 to 255, or 0 for 256
;; Out: X = 0, Y = 0, zero = set
Delay = $FF85

;; Waits for a byte from the disk.
;; Out: A = the byte
;; Keeps: X, Y
ReadDiskByte = $FF90

;; Returns at once: the JSR and RTS make a 12-cycle pause, before and during a step pulse.
;; Keeps: A, X, Y
ShortDelay = $FF99

;; The prompt, ending at the first byte with bit 7 set: the CLD that starts <Reset>.
Prompt = $FF9A

;; Clears the screen, sets up the terminal's ACIA, shows the prompt and runs what the key chooses.
Reset = $FFA0

;; The 6502's vectors.
Vectors = $FFFA

