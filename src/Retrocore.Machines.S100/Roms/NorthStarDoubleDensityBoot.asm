; retrocore: style=strict
;; The SDK's clean-room boot PROM for North Star's double density disk controller, the MDS-A-D: 256 bytes at $E800,
;; which an operator starts at to boot the disk in drive 1.
;;
;; <Boot> starts the drive motors, selects drive 1, steps outward to track 0 through <RestoreTrackZero> when the head is
;; not already there, and falls into <ReadBootSector> to read track 0's sector 4 in single density (256 bytes) or double
;; density (512 bytes). Sector 4's first byte names the page in RAM that receives the sector ($20 for standard North
;; Star DOS at $2000, or the stage-two loader's page for CP/M). Once the cyclic check character matches, control passes
;; to offset <BOOT_ENTRY_OFFSET> ($0A) in that page with DE holding <DiskData> ($EB40).
;;
;; Designed from the MICRO-DISK System MDS-A-D Double Density manual, Revision 2 (North Star, 1978, pp. 24-25, 30-34)
;; and the North Star System Software Manual (1979, sections II.C and II.G). The routines use no RAM stack, so no memory
;; outside the pages sector 4 loads into is touched.

.cpu I8080

; Controller order addresses ($EA00-$EAFF).

;; The page whose low address bits load the controller's 8-bit order register.
CardOrders = $EA00

;; Selects drive 1 on side 0 with the step line low and the step direction outward.
SelectDrive1 = CardOrders + $01

;; Raises the step pulse line for drive 1 with the step direction outward.
StepOutOn = CardOrders + $11

; Controller command and status addresses ($EB00-$EBFF).

;; The page whose low address bits run a command and select a status byte or read data.
CardCommands = $EB00

;; Gives A-status (<SECTOR_FLAG>, <DOUBLE_DENSITY>, <MOTORS_ON>, <READ_ENABLE> and <BODY>) with no command.
StatusA = CardCommands + $10

;; Gives A-status and clears <SECTOR_FLAG>.
ClearSectorFlag = CardCommands + $11

;; Gives A-status and starts the drive motors, resetting the automatic motor-off counter.
MotorStatus = CardCommands + $15

;; Gives B-status (<TRACK_ZERO>) and keeps the drive motors on.
StatusB = CardCommands + $25

;; Gives C-status (<SECTOR_MASK>) and keeps the drive motors on.
StatusC = CardCommands + $35

;; Gives the next byte from the read shift register, holding READY low until 8 bits arrive.
DiskData = CardCommands + $40

; Status masks.

;; <StatusA>: a sector hole has been detected since <ClearSectorFlag>.
SECTOR_FLAG = $80

;; <StatusA>: the sector under the head is recorded in double density (512 data bytes).
DOUBLE_DENSITY = $20

;; <StatusA>: the drive motors are running.
MOTORS_ON = $10

;; <StatusA>: the phase-locked loop is enabled, 480 microseconds after the sector pulse.
READ_ENABLE = $04

;; <StatusB>: the selected drive's head is at track 0.
TRACK_ZERO = $01

;; <StatusC>: the 4-bit sector position counter, 0 to 9.
SECTOR_MASK = $0F

; Boot parameters and timing counts.

;; The sector on track 0 that holds the bootstrap record.
BOOT_SECTOR = 4

;; The offset into the loaded bootstrap page where execution enters DOS or CP/M.
BOOT_ENTRY_OFFSET = $0A

;; How many times <ReadBootSector> tries to read sector 4 before stopping.
TRIES = 10

;; Masks the retry count in C, leaving bit 7 (<DENSITY_FLAG>) free for the sector's density.
TRY_MASK = $7F

;; Bit 7 of C during <ReadBootSector>: set when the sector is double density.
DENSITY_FLAG = $80

;; The sector starts to wait when starting cold motors (~640 ms with a disk).
MOTOR_SECTORS = 32

;; The sector starts to wait after selecting drive 1 with motors already running (~100 ms, past the 75 ms head load).
SELECT_SECTORS = 5

;; The most outward steps <RestoreTrackZero> takes to reach track 0 on a 35-track drive.
MAX_STEPS = 40

;; Loop count holding the step pulse high (> 10 microseconds at 2 MHz).
STEP_PULSE_LOOPS = 3

;; The sector starts to wait after each step (~60 ms, past the 50 ms step and settle time).
STEP_SECTORS = 3

;; How many times <ReadBootSector> polls for <READ_ENABLE> before counting a failed try.
READ_ENABLE_TRIES = 200

;; Delay loops after <READ_ENABLE> (480 us) so <DOUBLE_DENSITY> (512 us) has settled (~63 us at 2 MHz).
DENSITY_DELAY = 9

;; How many times <ReadBootSector> polls for <StatusA>'s sync flag (<BODY>, bit 0) before counting a failed try.
SYNC_TRIES = 140

.org $E800

;; Starts the drive motors, selects drive 1, waits for the drive and head to settle, and falls into
;; <RestoreTrackZero>. The first opcode byte is $0E (`mvi c`), matching the MDS-A-D manual's check-out step I3.D.
.proc Boot
    mvi c,TRIES
    lda MotorStatus
    ani MOTORS_ON
    lda SelectDrive1
    mvi d,SELECT_SECTORS
    jnz ClearBeforeWait
    mvi d,MOTOR_SECTORS

    ;; Clears <SECTOR_FLAG> before counting D sector starts.
    ClearBeforeWait:
    lda ClearSectorFlag

    ;; Waits for D sector starts while keeping the motors on.
    WaitDrivePulse:
    lda MotorStatus
    ora a
    jp WaitDrivePulse
    lda ClearSectorFlag
    dcr d
    jnz WaitDrivePulse
    ; Falls into RestoreTrackZero.
.endproc

;; Steps drive 1 outward until <StatusB> reports <TRACK_ZERO> (or <MAX_STEPS> steps have been issued), then falls into
;; <ReadBootSector>.
;; In: C = <TRIES>
.proc RestoreTrackZero
    mvi e,MAX_STEPS

    ;; Checks whether the head has reached track 0.
    CheckTrackZero:
    lda StatusB
    ani TRACK_ZERO
    jnz ReadBootSector

    ; Pulse STEP high for at least 10 microseconds, then clear it to step outward.
    lda StepOutOn
    mvi a,STEP_PULSE_LOOPS

    ;; Holds the step line high.
    HoldStep:
    dcr a
    jnz HoldStep
    lda SelectDrive1
    mvi d,STEP_SECTORS
    lda ClearSectorFlag

    ;; Waits for the head to step and settle across <STEP_SECTORS> sector pulses.
    WaitStepPulse:
    lda MotorStatus
    ora a
    jp WaitStepPulse
    lda ClearSectorFlag
    dcr d
    jnz WaitStepPulse
    dcr e
    jnz CheckTrackZero
    ; Falls into ReadBootSector.
.endproc

;; Reads track 0's <BOOT_SECTOR> into the RAM page named by its first byte, checks its rotated-XOR check character, and
;; enters offset <BOOT_ENTRY_OFFSET> in that page with DE = <DiskData>. Retries up to C times before stopping in
;; <ReadBootSector::GiveUp>.
;; In: C = the tries remaining
.proc ReadBootSector
    lda ClearSectorFlag

    ;; Waits for the next sector pulse and checks C-status for <BOOT_SECTOR>.
    WaitSectorPulse:
    lda MotorStatus
    ora a
    jp WaitSectorPulse
    lda ClearSectorFlag
    lda StatusC
    ani SECTOR_MASK
    cpi BOOT_SECTOR
    jnz WaitSectorPulse

    ; Wait for READ_ENABLE (480 us), then let DOUBLE_DENSITY settle (512 us).
    mvi b,READ_ENABLE_TRIES

    ;; Polls <StatusA> for <READ_ENABLE>.
    WaitReadEnable:
    lda StatusA
    ani READ_ENABLE
    jnz SampleDensity
    dcr b
    jnz WaitReadEnable
    jmp NextTry

    ;; Waits past 512 microseconds and records <DOUBLE_DENSITY> in bit 7 of C.
    SampleDensity:
    mvi a,DENSITY_DELAY

    ;; Counts down the settle delay before reading <DOUBLE_DENSITY>.
    DelayDensity:
    dcr a
    jnz DelayDensity
    mov a,c
    ani TRY_MASK
    mov c,a
    lda StatusA
    ani DOUBLE_DENSITY
    jz HuntSync
    mov a,c
    ori DENSITY_FLAG
    mov c,a

    ;; Polls <StatusA> bit 0 (BODY) for the sector's sync character.
    HuntSync:
    mvi b,SYNC_TRIES

    ;; Checks once more whether the controller has entered body mode.
    WaitForSync:
    lda StatusA
    rrc
    jc ReadPayload
    dcr b
    jnz WaitForSync
    jmp NextTry

    ;; Reads byte 0 to set the destination page H, then reads the rest of the 256- or 512-byte sector.
    ReadPayload:
    lxi d,DiskData
    ldax d
    mov h,a
    mvi l,0
    mov m,a
    rlc
    mov b,a
    inr l

    ;; Reads the remaining 255 bytes of the first page (42 cycles per byte, within double density's 64).
    ReadFirstPage:
    ldax d
    mov m,a
    xra b
    rlc
    mov b,a
    inr l
    jnz ReadFirstPage
    mov a,c
    ora a
    jp CheckSector
    inr h

    ;; Reads the 256 bytes of a double density sector's second page.
    ReadSecondPage:
    ldax d
    mov m,a
    xra b
    rlc
    mov b,a
    inr l
    jnz ReadSecondPage
    dcr h

    ;; Reads the cyclic check character and enters the loaded bootstrap at <BOOT_ENTRY_OFFSET> when it matches.
    CheckSector:
    ldax d
    xra b
    jnz NextTry
    mvi l,BOOT_ENTRY_OFFSET
    pchl

    ;; Counts a failed try and tries again while tries remain.
    NextTry:
    mov a,c
    ani TRY_MASK
    dcr a
    mov c,a
    jnz ReadBootSector

    ;; Stops in the PROM so DI-GATE/ pulses while the controller's revolution counter turns the motors off.
    GiveUp:
    jmp GiveUp
.endproc

    ; Unused PROM bytes.
    .res $E900 - *
.assert * = $E900, "The PROM is 256 bytes."
