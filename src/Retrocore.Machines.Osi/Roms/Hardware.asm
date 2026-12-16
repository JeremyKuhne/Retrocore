; retrocore: style=strict
;; Hardware: the Ohio Scientific addresses the PROM sources share
;;
;; Ohio Scientific's serial systems, with a 6502 or a 6800, talk to the terminal through a Motorola 6850 ACIA at
;; $FC00. The 6502 systems reach a floppy drive through a 6821 PIA at $C000 and a second 6850 at $C010, and a video
;; system has its screen memory at $D000 instead of the terminal.

; ---------------------------------------------------------------------------------------------------------------------
; The terminal's ACIA (6850)

;; The terminal ACIA's control register when written, and its status register when read.
;; See: <AciaData>
AciaControl = $FC00

;; The terminal ACIA's data register: reading it takes the character received, writing it sends one.
;; See: <AciaControl>
AciaData = $FC01

;; The control value that resets an ACIA: counter-divide bits 1-0 both set.
ACIA_MASTER_RESET = %00000011

;; The terminal's format: the clock divided by 16; 8 data bits, no parity and 2 stop bits; transmit interrupt on
;; and RTS low; receive interrupt on. The PROMs run with interrupts masked, so the interrupts never reach the CPU;
;; a program G runs with them unmasked would see them.
ACIA_TERMINAL_FORMAT = %10110001

; ---------------------------------------------------------------------------------------------------------------------
; The floppy drive's PIA (6821) and ACIA (6850)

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

;; A PIA control register's bit 2: set to reach the port, clear to reach its direction register.
PIA_PORT_SELECTED = %00000100

;; The bit of <DiskPiaPortA> that is low while the head is at track 0.
DISK_TRACK_ZERO = %00000010

;; The value in <DiskPiaPortB> that steps with the direction bit (2) low, before the step bit (3) is pulsed.
DISK_STEP_IN = %11111011

;; The bit of <DiskPiaPortB> that steps the head when pulsed low.
DISK_STEP = %00001000

;; The value in <DiskPiaPortB> with every line to the drive inactive: the head unloaded and, for a step, the
;; direction bit (2) high, toward track 0.
DISK_IDLE = %11111111

;; The value in <DiskPiaPortB> that loads the head: bit 7 low, the others high.
DISK_LOAD_HEAD = %01111111

;; The disk ACIA's control register when written, and its status register when read.
;; See: <DiskAciaData>
DiskAciaControl = $C010

;; The disk ACIA's data register: reading it takes the byte read from the disk.
;; See: <DiskAciaControl>
DiskAciaData = $C011

;; The disk's format: the clock divided by 1; 8 data bits, even parity and 1 stop bit; transmit interrupt off and RTS
;; high; receive interrupt off.
ACIA_DISK_FORMAT = %01011000

; ---------------------------------------------------------------------------------------------------------------------
; Either ACIA's status bits

;; Set when a received character is waiting in the data register. A `lsr` of the status puts it in carry.
ACIA_RECEIVE_FULL = %00000001

;; Set when the data register can take another character to send. Two `lsr`s of the status put it in carry.
ACIA_TRANSMIT_EMPTY = %00000010

; ---------------------------------------------------------------------------------------------------------------------
; Memory

;; A video system's screen, from $D000, one byte for each character cell. The PROMs clear 2 KB from here; the 440
;; board's text is the first 1 KB.
Screen = $D000

;; The page after the last that the PROMs clear.
SCREEN_END_PAGE = $D8
