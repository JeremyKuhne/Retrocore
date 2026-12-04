; retrocore: style=strict
;; Hardware: the Ohio Scientific addresses the 65A monitor and the boot PROM use
;;
;; Ohio Scientific's 6502 systems talk to a serial terminal through a Motorola 6850 ACIA at $FC00, and to a floppy
;; drive through a 6821 PIA at $C000 and a second 6850 at $C010. A video system has 2 KB of screen memory at $D000
;; instead of the terminal. The interrupt vectors at the top of each PROM point into page 1, so a program can put its
;; own handlers there.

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
;; and RTS low; receive interrupt on. The PROMs run with interrupts masked, so the interrupts never reach the 6502.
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

;; A video system's screen, 2 KB from $D000, one byte for each character cell.
Screen = $D000

;; The page after <Screen>'s last.
SCREEN_END_PAGE = $D8

;; Where NMI goes: RAM in page 1, for a program to fill.
NmiHandler = $0130

;; Where IRQ and BRK go: RAM in page 1, for a program to fill.
IrqHandler = $01C0
