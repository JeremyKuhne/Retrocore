; rom: $E800-$E8FF sha256=4862af1e011a02a970945cf2ad35ad4df2056a0c7f3030d97559eee66ef3ebac
; data: $E8D4-$E8FF
;; The names of the North Star double density controller's boot PROM, $E800-$E8FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; <StatusB>: the selected drive's head is at track 0.
TRACK_ZERO = 1

;; The sector starts to wait after each step (~60 ms, past the 50 ms step and settle time).
STEP_SECTORS = 3

;; The sector on track 0 that holds the bootstrap record.
BOOT_SECTOR = 4

;; <StatusA>: the phase-locked loop is enabled, 480 microseconds after the sector pulse.
READ_ENABLE = 4

;; The offset into the loaded bootstrap page where execution enters DOS or CP/M.
BOOT_ENTRY_OFFSET = 10

;; How many times <ReadBootSector> tries to read sector 4 before stopping.
TRIES = 10

;; <StatusC>: the 4-bit sector position counter, 0 to 9.
SECTOR_MASK = 15

;; <StatusA>: the drive motors are running.
MOTORS_ON = 16

;; <StatusA>: the sector under the head is recorded in double density (512 data bytes).
DOUBLE_DENSITY = 32

;; The most outward steps <RestoreTrackZero> takes to reach track 0 on a 35-track drive.
MAX_STEPS = 40

;; Bit 7 of C during <ReadBootSector>: set when the sector is double density.
DENSITY_FLAG = 128

;; <StatusA>: a sector hole has been detected since <ClearSectorFlag>.
SECTOR_FLAG = 128

;; Starts the drive motors, selects drive 1, waits for the drive and head to settle, and falls into
;; <RestoreTrackZero>. The first opcode byte is $0E (`mvi c`), matching the MDS-A-D manual's check-out step I3.D.
Boot = $E800

;; Steps drive 1 outward until <StatusB> reports <TRACK_ZERO> (or <MAX_STEPS> steps have been issued), then falls into
;; <ReadBootSector>.
;; In: C = <TRIES>
RestoreTrackZero = $E822

;; Reads track 0's <BOOT_SECTOR> into the RAM page named by its first byte, checks its rotated-XOR check character, and
;; enters offset <BOOT_ENTRY_OFFSET> in that page with DE = <DiskData>. Retries up to C times before stopping in
;; <ReadBootSector::GiveUp>.
;; In: C = the tries remaining
ReadBootSector = $E84F

.scope ReadBootSector

;; Stops in the PROM so DI-GATE/ pulses while the controller's revolution counter turns the motors off.
GiveUp = $E8D1

.endscope


;; The page whose low address bits load the controller's 8-bit order register.
CardOrders = $EA00

;; Selects drive 1 on side 0 with the step line low and the step direction outward.
SelectDrive1 = $EA01

;; Raises the step pulse line for drive 1 with the step direction outward.
StepOutOn = $EA11

;; The page whose low address bits run a command and select a status byte or read data.
CardCommands = $EB00

;; Gives A-status (<SECTOR_FLAG>, <DOUBLE_DENSITY>, <MOTORS_ON>, <READ_ENABLE> and `BODY`) with no command.
StatusA = $EB10

;; Gives A-status and clears <SECTOR_FLAG>.
ClearSectorFlag = $EB11

;; Gives A-status and starts the drive motors, resetting the automatic motor-off counter.
MotorStatus = $EB15

;; Gives B-status (<TRACK_ZERO>) and keeps the drive motors on.
StatusB = $EB25

;; Gives C-status (<SECTOR_MASK>) and keeps the drive motors on.
StatusC = $EB35

;; Gives the next byte from the read shift register, holding READY low until 8 bits arrive.
DiskData = $EB40

