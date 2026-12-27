; retrocore: style=strict

;; The disk driver of two of Panasonic's computers, the FS-A1WX and the FS-A1ST: a TC8566AF, which is a uPD765 floppy
;; disk controller with registers around it, and a 3.5-inch drive of 80 cylinders and two sides.
;;
;; `DRIVER` is <DRIVER_FSA1WX> or <DRIVER_FSA1ST>. The FS-A1WX has the registers at other addresses, and remembers for a
;; few seconds which motors ran.
;;
;; The FS-A1ST's disk ROM has the driver three times: in the bank of MSX-DOS1, and in two of the three banks of
;; MSX-DOS2. They differ in <DriverCheckChange>, since MSX-DOS2 asks the drive itself whether the disk was changed, and
;; in the interrupt, which MSX-DOS2 first brings to its own bank. `MSXDOS2` is 1 for the copies of MSX-DOS2.
;;
;; The rest of the disk ROM calls the ten entries that every driver has, <DriverStart>, <DriverCountDrives>,
;; <DriverInitialize>, <DriverTransfer>, <DriverCheckChange>, <DriverMakeTable>, <DriverMenu>, <DriverFormat>,
;; <DriverStopMotors> and <DriverStatement>, and the driver calls <GetDriverWork> and a few more of the ROM's. The MSX
;; Technical Data Book describes them, but for <DriverStopMotors>, and gives the errors: an error comes back as carry
;; set and a code in A.

; The controller's registers, at the end of page 1, and again at the end of page 2.

;; How far the registers in page 2 are from those in page 1. Code that has RAM in page 1 uses them.
PAGE_2 = $4000

;; The first of the registers.
.if DRIVER = DRIVER_FSA1WX
DISK_REGISTERS = $7FF8
.else
DISK_REGISTERS = $7FF2
.endif

;; The drive and its motor, when written: <DRIVES_A_ON>, <DRIVES_B_ON> or <DRIVES_OFF>.
DiskDrives = DISK_REGISTERS

;; Two outputs, when written, each with a bit that says that it changes: the line that ends a command, and one that
;; holds the controller's ready input active.
DiskControl = DISK_REGISTERS + 1

;; The controller's main status, when read.
DiskStatus = DISK_REGISTERS + 2

;; The controller's data: commands, results and the disk's bytes.
DiskData = DISK_REGISTERS + 3

.if MSXDOS2

;; Bit 4 is 0 once drive A's disk was changed, and bit 5 the same for drive B, which this computer lacks.
DiskChange = $7FF1

.endif

; Values for <DiskDrives>.

;; The controller runs, and no drive.
DRIVES_OFF = %00000100
;; Drive A, its motor on.
DRIVES_A_ON = %00010100
;; Drive B, its motor on.
DRIVES_B_ON = %00100101

; Values for <DiskControl>.

;; Takes back <CONTROL_END>.
CONTROL_END_OFF = %00000010
;; Ends the command at hand: the controller's terminal count.
CONTROL_END = %00000011
;; The controller sees the drive's own ready line.
CONTROL_READY_LINE = %00100000
;; The controller takes the drive for ready.
CONTROL_READY = %00110000
;; At the start: the drive is taken for ready, and the terminal count is off.
CONTROL_SETUP = %11111010

; Bits of <DiskStatus>.

;; A command is going on.
STATUS_BUSY = %00010000
;; <DiskData> is ready, in bit 7, and the direction in bit 6: 1 to read it.
STATUS_DIRECTION = %11000000

; The controller's commands. Bit 6 is for the recording of double density.

;; Gives the controller the drive's times.
COMMAND_SPECIFY = $03
;; Asks for a drive's lines, which come as status 3.
COMMAND_SENSE_DRIVE = $04
;; Goes to cylinder 0.
COMMAND_RECALIBRATE = $07
;; Asks how a seek ended.
COMMAND_SENSE_INTERRUPT = $08
;; Goes to a cylinder.
COMMAND_SEEK = $0F
;; Writes sectors.
COMMAND_WRITE = $45
;; Reads sectors.
COMMAND_READ = $46
;; Formats a track.
COMMAND_FORMAT = $4D

;; The bits of status 0 that say that a command went wrong: its two bits of the outcome, and that the drive isn't ready.
RESULT_ERRORS = %11001000

; The errors of <DriverTransfer>, by the data book, and of <DriverFormat>, whose codes 12 to 16 are its own.

;; The disk is write protected.
ERROR_PROTECTED = 0
;; There is no disk, or the drive isn't ready.
ERROR_NOT_READY = 2
;; The data are damaged.
ERROR_DATA = 4
;; A track wasn't found.
ERROR_SEEK = 6
;; The sector wasn't found.
ERROR_NO_SECTOR = 8
;; A write failed.
ERROR_WRITE = 10
;; Any other error of a transfer.
ERROR_OTHER = 12
;; There is no such format, or no such drive.
ERROR_PARAMETER = 12
;; The program's memory is too small to format in.
ERROR_MEMORY = 14
;; Any other error of formatting.
ERROR_FORMAT = 16

; The disk's form.

;; The bytes of a sector.
SECTOR_BYTES = 512
;; The cylinders.
CYLINDERS = 80
;; The sectors of a track, on the disks this driver formats.
TRACK_SECTORS = 9
;; The first of the eight media descriptors: 3.5-inch, one side, 9 sectors. Bit 0 is for two sides, bit 1 for 8 sectors
;; in a track, and bit 2 for 40 cylinders.
MEDIA_FIRST = $F8
;; How often a command is tried again, plus 1.
TRIES = 11

;; How many ticks of the interrupt after a transfer the FS-A1WX's driver forgets which motors ran: 4 seconds.
MOTOR_TICKS = 240

;; The driver's own memory, whose address <GetDriverWork> gives.
.struct DriverWork
    ;; In the FS-A1WX, the ticks left until <DriverWork::MOTORS> is reset, or $FF during a transfer. The FS-A1ST doesn't
    ;; use it.
    MOTOR_TICKS_LEFT .byte
    ;; Ticks of the interrupt left of the second after drive A's last transfer. MSX-DOS1 takes the disk for unchanged in
    ;; that time.
    TICKS_A .byte
    ;; The same for drive B.
    TICKS_B .byte
    ;; The drive whose disk is in, 0 or 1, where one drive takes the place of two.
    DISK .byte
    ;; Nothing uses it.
    UNUSED2 .byte
    ;; <WORK_WRITES> and <WORK_VERIFIES>.
    FLAGS .byte
    ;; In the FS-A1WX, the bits of <DiskDrives> for the motors that ran in the last seconds, which run again with the
    ;; next transfer's. The FS-A1ST doesn't use it.
    MOTORS .byte
    ;; The number of real drives, 1 or 2.
    DRIVES .byte
    ;; Nothing uses it.
    UNUSED4 .res 2
    ;; The command for the controller, of up to nine bytes. This is its first, the command itself.
    COMMAND .byte
    ;; The drive, and the side in bit 2. In <COMMAND_SPECIFY> the step's time and the head's off time.
    UNIT .byte
    ;; The cylinder. In <COMMAND_SPECIFY> the head's on time, and in bit 0 that the program moves the bytes itself.
    CYLINDER .byte
    ;; The side.
    SIDE .byte
    ;; The sector, from 1.
    SECTOR .byte
    ;; The sector's size, 2 for 512 bytes.
    SIZE .byte
    ;; The last sector of the track.
    LAST .byte
    ;; The gap after a sector.
    GAP .byte
    ;; Not used with sectors of 512 bytes.
    LENGTH .byte
    ;; The controller's answer, of up to seven bytes: status 0 or status 3 comes first.
    RESULT .byte
    ;; Status 1.
    RESULT1 .byte
    ;; The rest of the answer.
    RESULT2 .res 5
.endstruct

; Bits of <DriverWork::FLAGS>.

;; The transfer is a write.
WORK_WRITES = 0
;; The transfer reads what was just written, and drops it.
WORK_VERIFIES = 1

;; The driver's place in the program's memory while a disk is formatted.
.struct FormatWork
    ;; The start of the boot sector's data.
    BOOT .word
    ;; The media descriptor.
    MEDIA .byte
    ;; The number of sectors. Nothing uses it.
    SECTORS .word
    ;; The address of <CYLINDER>. Nothing uses it.
    CYLINDER_ADDRESS .word
    ;; The real drive.
    UNIT .byte
    ;; The drive as MSX-DOS sees it.
    DRIVE .byte
    ;; The format: 0 for one side, 1 for two.
    FORMAT .byte
    ;; The cylinder to format.
    CYLINDER .byte
    ;; What the controller writes before each sector of the track: cylinder, side, sector and size.
    IDS .res 4 * TRACK_SECTORS
    ;; A <DriverWork>, for the controller's commands.
    WORK .res .sizeof(DriverWork)
.endstruct

.include "DriveTables.asm"

;; Reads or writes sectors. After a write it reads them again, to check them, and drops the bytes.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set to write
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left, but the whole number if a write
;;   fails
.proc DriverTransfer
    EI
    PUSH AF
    JP NC,TransferIn
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    CALL WriteSectors
    POP HL
    POP DE
    POP BC
    JR C,WriteFailed
    LD [IX+DriverWork::FLAGS],1 << WORK_VERIFIES
    POP AF
    AND A
    CALL ReadSectors
    RES WORK_VERIFIES,[IX+DriverWork::FLAGS]
    PUSH DE                             ; for the instruction that an error comes to
    WriteFailed:
    POP DE
    Finish:
    EI
    POP DE                              ; the drive
    PUSH AF

    ; For a second after a good transfer, MSX-DOS1 trusts that the disk is still the same.
    LD C,60                             ; ticks of the interrupt
    JR NC,StopMotor
    LD C,0
    StopMotor:
    .if DRIVER = DRIVER_FSA1WX
    LD [IX+DriverWork::MOTOR_TICKS_LEFT],MOTOR_TICKS
    .endif
    LD A,D
    AND A
    CALL StopMotors                     ; keeps the flags
    JR NZ,DriveB
    LD [IX+DriverWork::TICKS_A],C
    POP AF
    RET
    DriveB:
    LD [IX+DriverWork::TICKS_B],C
    POP AF
    RET
.endproc

;; Writes sectors.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc WriteSectors
    CALL Prepare
    RET C

    ; The return goes through the hook that lets the interrupts go on.
    CALL HookStopInterrupts
    DI
    PUSH HL
    LD HL,HookStartInterrupts
    EX [SP],HL
    LD A,H
    AND A
    JP M,WriteHighSectors

    ; The ROM is in the way of memory below $8000, so a copy of the routine in RAM writes those sectors.
    SCF                                 ; to write
    CALL RunTransferInRam
    RET C
    INC B
    DEC B
    RET Z

    ; One sector crosses $8000. It goes through the buffer.
    LD A,H
    AND A
    JP M,WriteHighSectors
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,[SectorBuffer]
    PUSH DE
    LD BC,SECTOR_BYTES
    CALL CopyWithRam
    POP HL
    POP BC
    POP DE
    CALL WriteOneSector
    POP HL
    JR WriteHighSectors::Next
.endproc

;; Writes one sector with the controller seeing the drive's own ready line, and then has it take the drive for ready.
;; In: C = the cylinder, HL = the address, IX = the <DriverWork> with the sector's place
;; Out: carry = set on an error, A = the error's code
.proc WriteOneSector
    CALL SelectReadyLine
    CALL WriteSector
    JP EndOneSector
.endproc

;; Writes the sectors left, which lie at $8000 or above.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   <DriverWork> with the first sector's place
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc WriteHighSectors
    CALL WriteOneSector
    Next:
    RET C
    DEC B
    RET Z
    CALL NextSector
    JR WriteHighSectors
.endproc

;; Writes one sector, with up to ten more tries.
;; In: C = the cylinder, HL = the address, IX = the <DriverWork> with the sector's place
;; Out: carry = set on an error, A = the error's code
;; Keeps: HL, BC
.proc WriteSector
    LD E,TRIES
    Try:
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the controller ends the command early, a return in the loops below goes to <Wait>, and that to Ended.
    LD DE,Ended
    PUSH DE
    LD DE,Wait
    PUSH DE
    LD [IX+DriverWork::COMMAND],COMMAND_WRITE
    LD B,9                              ; the command's bytes
    CALL SendCommand
    LD DE,DiskStatus
    LD B,0
    WaitFirst:
    LD A,[DE]                           ; status: bit 7 is ready for a byte
    ADD A,A
    JP NC,WaitFirst
    ADD A,A                             ; bit 5: the command still wants bytes
    RET P                               ; returns to <Wait> when it ended early
    LD A,[HL]
    LD [DiskData],A
    INC HL
    DJNZ WaitFirst
    WaitSecond:
    LD A,[DE]
    ADD A,A
    JP NC,WaitSecond
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    LD A,[HL]
    LD [DiskData],A
    INC HL
    DJNZ WaitSecond
    POP BC                              ; drops the two addresses
    POP BC
    Ended:
    CALL EndCommand
    CALL ReadResults
    POP BC
    POP DE
    POP HL
    LD A,[IX+DriverWork::RESULT]
    AND RESULT_ERRORS
    RET Z
    AND %00001000                       ; the drive wasn't ready
    JP NZ,NotReady
    BIT 1,[IX+DriverWork::RESULT1]      ; status 1: the disk is write protected
    JR NZ,Protected
    CALL Recalibrate
    DEC E
    JR NZ,Try
    SCF
    BIT 4,[IX+DriverWork::RESULT]       ; status 0: the drive reported a fault
    LD A,ERROR_WRITE
    RET NZ
    JP ErrorFromResult
    Protected:
    XOR A                               ; <ERROR_PROTECTED>
    SCF
    RET
    NotReady:
    LD A,ERROR_NOT_READY
    SCF
    RET
.endproc

;; The part of <DriverTransfer> that reads.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = clear, on the stack the drive in A
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc TransferIn
    CALL ReadSectors
    JP DriverTransfer::Finish
.endproc

;; Reads sectors, or reads them to check them, with <WORK_VERIFIES> set.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = clear
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc ReadSectors
    CALL Prepare
    RET C

    ; The return goes through the hook that lets the interrupts go on.
    CALL HookStopInterrupts
    DI
    PUSH HL
    LD HL,HookStartInterrupts
    EX [SP],HL
    LD A,H
    AND A
    JP M,ReadHighSectors

    ; As in <WriteSectors>, a copy of the routine in RAM reads what goes below $8000.
    CALL RunTransferInRam
    RET C
    INC B
    DEC B
    RET Z

    ; One sector crosses $8000. It goes through the buffer.
    LD A,H
    AND A
    JP M,ReadHighSectors
    BIT WORK_VERIFIES,[IX+DriverWork::FLAGS]
    JR NZ,Verify
    PUSH HL
    LD HL,[SectorBuffer]
    CALL ReadOneSector
    POP HL
    RET C
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,[SectorBuffer]
    EX DE,HL
    LD BC,SECTOR_BYTES
    CALL CopyWithRam
    POP BC
    POP DE
    POP HL
    JR ReadHighSectors::Next
    Verify:
    CALL VerifyOneSector
    RET C
    JR ReadHighSectors::Next
.endproc

;; Reads one sector with the controller seeing the drive's own ready line, and drops its bytes.
;; In: C = the cylinder, IX = the <DriverWork> with the sector's place
;; Out: carry = set on an error, A = the error's code
.proc VerifyOneSector
    CALL SelectReadyLine
    CALL ReadWithRetries
    JR EndOneSector
.endproc

;; Reads one sector with the controller seeing the drive's own ready line.
;; In: C = the cylinder, HL = the address, IX = the <DriverWork> with the sector's place
;; Out: carry = set on an error, A = the error's code
.proc ReadOneSector
    CALL SelectReadyLine
    CALL ReadWithRetries
.endproc

;; Lets the controller take the drive for ready, for what comes after a sector.
;; Keeps: AF, BC, DE, HL
.proc EndOneSector
    PUSH AF
    CALL SelectReady
    POP AF
    RET
.endproc

;; Reads the sectors left, which go to $8000 or above, or checks them.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   <DriverWork> with the first sector's place
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc ReadHighSectors
    BIT WORK_VERIFIES,[IX+DriverWork::FLAGS]
    JR Z,Read
    CALL VerifyOneSector
    JR Done
    Read:
    CALL ReadOneSector
    Done:
    RET C
    Next:
    DEC B
    RET Z
    CALL NextSector
    JR ReadHighSectors
.endproc

;; Reads one sector, or checks it, with up to ten more tries.
;; In: C = the cylinder, HL = the address, IX = the <DriverWork> with the sector's place
;; Out: carry = set on an error, A = the error's code
.proc ReadWithRetries
    LD E,TRIES
    Try:
    BIT WORK_VERIFIES,[IX+DriverWork::FLAGS]
    JR Z,Read
    CALL VerifySector
    JR Ended
    Read:
    CALL ReadSector
    Ended:
    LD A,[IX+DriverWork::RESULT]
    AND RESULT_ERRORS
    RET Z
    AND %00001000                       ; the drive wasn't ready
    JP NZ,WriteSector::NotReady
    CALL Recalibrate
    DEC E
    JR NZ,Try
    SCF
    JP ErrorFromResult
.endproc

;; Gets the drive ready for a transfer: starts its motor, asks for the disk where one drive takes the place of two,
;; works out where the first sector is, and goes to its cylinder.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, carry = set to write
;; Out: IX = the <DriverWork>, C = the cylinder, D = the bits for <NextSector>, carry = set on an error, A = the error's
;;   code
;; Keeps: B, HL
.proc Prepare
    PUSH AF
    PUSH BC
    PUSH HL
    CALL GetDriverWork
    POP HL
    POP BC
    POP AF
    RES WORK_WRITES,[IX+DriverWork::FLAGS]
    JR NC,CheckDrive
    SET WORK_WRITES,[IX+DriverWork::FLAGS]
    CheckDrive:
    CP 2
    JR C,CheckMedia
    Bad:
    LD A,ERROR_OTHER
    SCF
    RET
    CheckMedia:
    PUSH AF
    LD A,C
    CP MEDIA_FIRST
    JR NC,CheckDisk
    POP AF
    JR Bad
    CheckDisk:
    POP AF
    PUSH IX
    PUSH BC
    PUSH DE
    PUSH AF

    ; With one real drive for two, the one that counts is the disk that is in.
    LD A,[IX+DriverWork::DRIVES]
    DEC A
    JR NZ,SetPlace
    POP AF
    LD B,0                              ; the real drive
    PUSH BC
    CP [IX+DriverWork::DISK]
    JR Z,SetPlace
    LD [IX+DriverWork::DISK],A
    .if DRIVER = DRIVER_FSA1WX
    XOR A
    LD [IX+DriverWork::MOTOR_TICKS_LEFT],A
    .endif
    CALL StopMotors
    PUSH HL
    CALL AskForDisk
    POP HL
    SetPlace:
    POP AF
    POP DE
    POP BC
    POP IX
    LD [IX+DriverWork::SIZE],2          ; 512 bytes
    LD [IX+DriverWork::LAST],TRACK_SECTORS
    LD [IX+DriverWork::GAP],$50
    LD [IX+DriverWork::LENGTH],$FF

    ; The sector's number over the sectors in a track gives the track, and leaves the sector.
    PUSH HL
    PUSH AF
    PUSH BC
    BIT 1,C                             ; 8 sectors in a track?
    LD C,E
    LD B,D
    LD DE,TRACK_SECTORS - 1
    JR NZ,HaveSectors
    INC DE                              ; 9
    HaveSectors:
    CALL Divide
    INC L
    LD [IX+DriverWork::SECTOR],L
    LD L,C
    POP BC
    POP AF
    LD [IX+DriverWork::UNIT],A
    AND A
    LD A,DRIVES_A_ON
    JR Z,HaveDrive
    LD A,DRIVES_B_ON
    HaveDrive:
    LD H,A
    LD D,A
    BIT 0,C                             ; two sides?
    JR Z,FirstSide

    ; With two sides, an odd track is on the second one.
    SRL L
    JR NC,FirstSide
    SET 2,[IX+DriverWork::UNIT]         ; the side, in the command's second byte
    LD [IX+DriverWork::SIDE],1
    JR StartMotor
    FirstSide:
    RES 2,[IX+DriverWork::UNIT]
    LD [IX+DriverWork::SIDE],0
    StartMotor:
    LD A,C
    RRCA
    RRCA
    AND $C0                             ; the bits for two sides and 8 sectors, for <NextSector>
    OR D
    LD D,A
    DI
    .if DRIVER = DRIVER_FSA1WX
    LD A,[IX+DriverWork::MOTORS]
    OR H
    LD [DiskDrives],A
    AND %00110000                       ; the motors
    LD [IX+DriverWork::MOTORS],A
    LD [IX+DriverWork::MOTOR_TICKS_LEFT],$FF
    .else
    LD A,H
    LD [DiskDrives],A
    .endif
    EI
    LD C,L                              ; the cylinder
    CALL SelectReadyLine
    CALL WaitForDrive
    PUSH AF
    CALL SelectReady
    POP AF
    JR C,NotReady
    BIT 6,A                             ; status 3: write protected
    JR Z,Seek
    BIT WORK_WRITES,[IX+DriverWork::FLAGS]
    JR Z,Seek
    POP HL
    XOR A                               ; <ERROR_PROTECTED>
    SCF
    RET

    ; The head comes from the cylinder after the one it goes to, or from the one before the last.
    Seek:
    PUSH BC
    INC C
    LD A,CYLINDERS - 1
    CP C
    JR NC,FromNext
    DEC C
    DEC C
    FromNext:
    CALL SeekCylinder
    POP BC
    CALL SeekCylinder
    POP HL
    RET
    NotReady:
    POP HL
    LD A,ERROR_NOT_READY
    RET
.endproc

;; Waits about a second on the Z80, for the motor.
;; Keeps: BC, DE, HL
.proc WaitForMotor
    PUSH BC
    LD BC,$CDE5
    Loop:
    EX [SP],HL
    EX [SP],HL
    DEC BC
    LD A,B
    OR C
    JP NZ,Loop
    POP BC
    RET
.endproc

;; Waits until the drive is ready.
;; In: IX = the <DriverWork> with the drive
;; Out: carry = set if it isn't in time, or else A = status 3
;; Keeps: BC, DE
.proc WaitForDrive
    LD [IX+DriverWork::COMMAND],COMMAND_SENSE_DRIVE
    PUSH BC
    LD HL,5000                          ; times
    Loop:
    DEC HL
    LD A,L
    OR H
    JR Z,Late
    LD B,2
    CALL SendCommand
    CALL ReadResults
    LD A,[IX+DriverWork::RESULT]
    BIT 5,A                             ; status 3: ready
    JR Z,Loop
    POP BC
    AND A
    RET
    Late:
    POP BC
    SCF
    RET
.endproc

;; Starts the controller, and moves drive A's head to cylinder 0.
;;
;; The driver has no memory of its own yet, so it makes a <DriverWork> on the stack.
;; Out: carry = set if there is no drive A
;; Also: INIHRD (MSXTDB)
.proc DriverStart
    ; The stack goes 16 bytes down, and the work area starts 9 bytes below it: its last bytes, from
    ; <DriverWork::COMMAND> on, are used. The FS-A1WX's `MOTORS`, which <DriverStopMotors> clears, is below the stack.
    LD HL,0
    ADD HL,SP
    PUSH HL
    POP IY
    LD DE,$0010
    XOR A
    SBC HL,DE
    LD SP,HL
    INC HL
    LD DE,$000A
    XOR A
    SBC HL,DE
    PUSH HL
    POP IX
    CALL StartController
    LD A,DRIVES_A_ON
    CALL HomeDrive
    LD SP,IY
.endproc

;; Stops the motors.
;;
;; The FS-A1WX also notes it at `IX+DriverWork::MOTORS`, but a call through <StopMotorsEntry> has the entry's address in
;; IX, so the note goes to the ROM and is lost.
;; Keeps: F, BC, DE, HL
.proc DriverStopMotors
    .if DRIVER = DRIVER_FSA1WX
    CALL StopMotors
    LD [IX+DriverWork::MOTORS],A
    RET
    .else
    JP StopMotors
    .endif
.endproc

;; Resets the controller and gives it the drive's times: 3 ms for a step.
;; In: A = 0, IX = the <DriverWork>
.proc StartController
    LD [DiskDrives],A
    LD A,CONTROL_SETUP
    LD [DiskControl],A
    CALL StopMotors
    LD [IX+DriverWork::COMMAND],COMMAND_SPECIFY
    LD [IX+DriverWork::UNIT],$DF        ; 3 ms for a step, 240 ms until the head goes off
    LD [IX+DriverWork::CYLINDER],%00000011 ; the shortest time until the head is on, and the program moves the bytes
    LD B,3
    JP SendCommand
.endproc

;; Starts a drive's motor and moves the head to cylinder 0.
;; In: A = the drive's value for <DiskDrives>, whose lowest bit is the drive, IX = the <DriverWork>
;; Out: carry = set if there is no such drive
.proc HomeDrive
    LD [DiskDrives],A
    LD [IX+DriverWork::UNIT],A
    CALL WaitForMotor
    LD [IX+DriverWork::COMMAND],COMMAND_RECALIBRATE
    LD B,2
    CALL SendCommand
    JP WaitForSeek
.endproc

;; Counts the drives.
;; In: zero = set to count only one, clear to let a single drive take the place of two
;; Out: L = the number of drives
;; Keeps: A, BC
;; Also: DRIVES (MSXTDB)
.proc DriverCountDrives
    PUSH BC
    PUSH AF
    CALL GetDriverWork
    LD A,DRIVES_B_ON
    CALL HomeDrive
    LD L,1

    ; One drive, which counts as two unless the caller says otherwise.
    JR NC,Two
    LD [IX+DriverWork::DRIVES],L
    CALL StopMotors
    POP AF
    JR Z,Done
    INC L
    Done:
    POP BC
    RET

    ; Two drives, of which the second is left out when the caller says so.
    Two:
    INC L
    LD [IX+DriverWork::DRIVES],L
    CALL StopMotors
    POP AF
    JR NZ,Done
    DEC L
    JR Done
.endproc

;; Sets the driver's memory up, and the interrupt that counts its ticks.
;; Also: INIENV (MSXTDB)
.proc DriverInitialize
    LD A,1
    LD [VerifyWrites],A
    CALL GetDriverWork
    XOR A
    LD B,DriverWork::DRIVES
    Clear:
    LD [HL],A
    INC HL
    DJNZ Clear
    .if MSXDOS2
    LD HL,DriverInterruptEntry
    .else
    LD HL,DriverInterrupt
    .endif
    JP SetInterruptHook
.endproc

;; Counts the drives' ticks down, at each interrupt.
;; Keeps: A
.proc DriverInterrupt
    PUSH AF
    CALL GetDriverWork
    .if DRIVER = DRIVER_FSA1WX
    LD A,[HL]                           ; <DriverWork::MOTOR_TICKS_LEFT>
    AND A
    JR Z,DriveA
    CP $FF
    JR Z,DriveA
    DEC A
    LD [HL],A
    JR NZ,DriveA
    LD A,DRIVES_OFF
    LD [IX+DriverWork::MOTORS],A
    DriveA:
    .endif
    INC HL                              ; <DriverWork::TICKS_A>
    LD A,[HL]
    AND A
    JR Z,SecondDrive
    DEC [HL]
    SecondDrive:
    INC HL
    LD A,[HL]
    AND A
    JR Z,Done
    DEC [HL]
    Done:
    POP AF
    JP CallOldInterrupt
.endproc

;; Tells whether the disk was changed.
;;
;; MSX-DOS2 reads the drive's change line. MSX-DOS1 takes the disk for unchanged within a second of the last transfer;
;; after that it reads the first sector of the FAT, and if the disk has another media descriptor it says that it was
;; changed, or else that it may have been.
;; In: A = the drive, C = the media descriptor, HL = the <DriveTable>
;; Out: B = 1 if the disk is the same, $FF if it was changed, 0 if that isn't known, carry = set on an error, A = the
;;   error's code
.proc DriverCheckChange
    EI
    PUSH HL
    PUSH BC
    PUSH AF
    CALL GetDriverWork
    POP AF
    POP BC
    POP HL
    .if MSXDOS2
    ; Of two drives that are one, only the one whose disk is in can be asked.
    LD B,[IX+DriverWork::DRIVES]
    DEC B
    JR NZ,AskDrive
    CP [IX+DriverWork::DISK]
    JR Z,DriveA
    LD B,0
    AND A
    RET
    DriveA:
    XOR A

    AskDrive:
    AND A
    LD B,%00010000                 ; drive A's bit in DiskChange
    JR Z,HaveBit
    LD B,%00100000
    HaveBit:
    LD [IX+DriverWork::UNIT],A
    LD [IX+DriverWork::COMMAND],COMMAND_SENSE_DRIVE
    CALL SelectReadyLine
    PUSH BC
    LD B,2
    CALL SendCommand
    POP BC
    JR C,Unknown

    ; The command selects the drive, whose line can be read once the controller has its answer ready.
    WaitAnswer:
    LD A,[DiskStatus]
    ADD A,A
    JR NC,WaitAnswer
    LD A,[DiskChange]
    AND B
    LD B,A
    CALL ReadResults
    LD A,B
    AND A
    LD B,$FF
    JR Z,Known
    LD B,1
    Known:
    XOR A
    JR Done
    Unknown:
    LD B,0
    AND A
    Done:
    PUSH AF
    CALL SelectReady
    POP AF
    RET
    .else
    AND A
    LD B,[IX+DriverWork::TICKS_B]
    JR NZ,HaveTicks
    LD B,[IX+DriverWork::TICKS_A]
    HaveTicks:
    INC B
    DEC B
    LD B,1
    RET NZ

    ; Read the first sector of the FAT, whose first byte is the media descriptor.
    PUSH BC
    PUSH HL
    LD DE,1
    LD HL,[SectorBuffer]
    AND A
    CALL DriverTransfer
    JR C,Failed
    LD HL,[SectorBuffer]
    LD B,[HL]
    POP HL
    PUSH BC
    CALL DriverMakeTable
    LD A,ERROR_OTHER
    JR C,Failed
    POP AF                         ; the descriptor on the disk
    POP BC                         ; C is the one it had
    CP C
    SCF
    CCF
    LD B,$FF
    RET NZ
    INC B
    RET

    Failed:
    POP DE
    POP DE
    RET
    .endif
.endproc

;; Fills in the parameters of a disk from its media descriptor.
;; In: B = the media descriptor, HL = the <DriveTable>
;; Out: carry = set for a descriptor below <MEDIA_FIRST>, or else the 18 bytes from HL+1 are set
.proc DriverMakeTable
    EI
    EX DE,HL
    INC DE                              ; leaves the drive
    LD A,B
    SUB MEDIA_FIRST
    RET C

    ; Each kind has 18 bytes in DriverTables.
    LD L,A
    LD H,0
    ADD HL,HL
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    LD BC,DriverTables
    ADD HL,BC
    LD BC,$0012
    LDIR
    RET
.endproc

;; Gives the text of the formats to choose from.
;; Out: HL = <FormatKinds>
.proc DriverMenu
    LD HL,FormatKinds
    RET
.endproc

;; The formats that <DriverFormat> knows, ending with a 0.
FormatKinds:
    .byte 13, 10, "1 - 1 side, double track"
    .byte 13, 10, "2 - 2 sides,double track"
    .byte 13, 10, 13, 10, 0

;; Has the driver's own statements for `CALL`, of which there are none.
;; Out: carry = set
;; Also: OEMSTATEMENT (MSXTDB)
.proc DriverStatement
    SCF
    RET
.endproc

;; Lets the controller see the drive's own ready line.
;; Keeps: F, BC, DE, HL
.proc SelectReadyLine
    LD A,CONTROL_READY_LINE
    JR SetControl
.endproc

;; Makes the controller take the drive for ready.
;; Keeps: F, BC, DE, HL
.proc SelectReady
    LD A,CONTROL_READY
    JR SetControl
.endproc

;; Stops the motors.
;; Keeps: F, BC, DE, HL
.proc StopMotors
    LD A,DRIVES_OFF
    LD [DiskDrives],A
    RET
.endproc

;; Writes a value to <DiskControl>.
;; In: A = the value
;; Keeps: AF, BC, DE, HL
.proc SetControl
    LD [DiskControl],A
    RET
.endproc

;; Reads a sector and drops its bytes.
;;
;; <DriverWork::RESULT> gets the outcome.
;; In: IX = the <DriverWork> with the sector's place
;; Keeps: BC, DE, HL
.proc VerifySector
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the controller ends the command early, a return in the loops below goes to <Wait>, and that to Ended.
    LD DE,Ended
    PUSH DE
    LD DE,Wait
    PUSH DE
    LD [IX+DriverWork::COMMAND],COMMAND_READ
    LD B,9                              ; the command's bytes
    CALL SendCommand
    LD DE,DiskStatus
    LD B,0
    WaitFirst:
    LD A,[DE]
    ADD A,A
    JP NC,WaitFirst
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    LD A,[DiskData]
    DJNZ WaitFirst
    WaitSecond:
    LD A,[DE]
    ADD A,A
    JP NC,WaitSecond
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    LD A,[DiskData]
    DJNZ WaitSecond
    POP BC                              ; drops the two addresses
    POP BC
    Ended:
    CALL EndCommand
    CALL ReadResults
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Goes on to the next sector: 512 bytes further in memory, and one further on the disk, with a seek when a cylinder
;; ends.
;;
;; <RunTransferInRam> copies this routine and the ones after it, up to <ReadSector>, to RAM.
;; In: C = the cylinder, D = bit 6 set for two sides and bit 7 for 8 sectors in a track, HL = the address, IX = the
;;   <DriverWork>
;; Out: C = the cylinder, HL = the address
.proc NextSector
    INC H
    INC H
    LD A,[IX+DriverWork::SECTOR]
    INC A
    LD [IX+DriverWork::SECTOR],A
    BIT 7,D                             ; 8 sectors in a track?
    JR NZ,EightSectors
    CP TRACK_SECTORS + 1
    RET C
    EightSectors:
    CP TRACK_SECTORS
    RET C
    LD [IX+DriverWork::SECTOR],1
    BIT 6,D                             ; two sides?
    JR Z,NextCylinder
    LD A,[IX+DriverWork::SIDE]
    XOR 1
    LD [IX+DriverWork::SIDE],A
    JR Z,FirstSide
    SET 2,[IX+DriverWork::UNIT]
    RET
    FirstSide:
    RES 2,[IX+DriverWork::UNIT]
    NextCylinder:
    INC C
    JR SeekCylinder
.endproc

;; Before every second new try, moves the head to cylinder 5, to cylinder 0 and back.
;; In: E = the number of tries left and the one that failed, C = the cylinder, IX = the <DriverWork>
;; Keeps: BC, DE, HL
.proc Recalibrate
    BIT 0,E
    RET NZ
    PUSH BC
    LD [IX+DriverWork::COMMAND],COMMAND_SEEK
    LD [IX+DriverWork::CYLINDER],5
    LD B,3
    Shared1:
    CALL SendCommand
    Shared2:
    CALL WaitForSeek
    LD [IX+DriverWork::COMMAND],COMMAND_RECALIBRATE
    LD B,2
    Shared3:
    CALL SendCommand
    Shared4:
    CALL WaitForSeek
    POP BC
.endproc

;; Moves the head to a cylinder and waits until it rests.
;; In: C = the cylinder, IX = the <DriverWork> with the drive
;; Out: A = 0, carry = clear
;; Keeps: BC, DE, HL
.proc SeekCylinder
    PUSH BC
    LD B,$77
    WaitStart:
    EX [SP],HL
    EX [SP],HL
    DJNZ WaitStart
    LD [IX+DriverWork::COMMAND],COMMAND_SEEK
    LD [IX+DriverWork::CYLINDER],C
    LD B,3
    Shared1:
    CALL SendCommand
    Shared2:
    CALL WaitForSeek
    LD BC,$0773
    WaitRest:
    DEC BC
    LD A,B
    OR C
    JR NZ,WaitRest
    POP BC
    XOR A
    RET
.endproc

;; Sends a command to the controller.
;; In: B = the number of its bytes, IX = the <DriverWork> with the command
;; Out: carry = set if the controller stays busy
;; Keeps: C, DE, HL
.proc SendCommand
    PUSH HL
    LD HL,2000                          ; times
    WaitIdle:
    LD A,[DiskStatus]
    AND STATUS_BUSY
    JR Z,Send
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitIdle
    POP HL
    SCF
    RET
    Send:
    PUSH DE
    PUSH IX
    LD DE,DriverWork::COMMAND
    ADD IX,DE
    PUSH IX
    POP HL
    POP IX
    POP DE
    NextByte:
    LD A,[DiskStatus]
    AND STATUS_DIRECTION
    CP %10000000                        ; ready to take a byte
    JR NZ,NextByte
    LD A,[HL]
    Register:
    LD [DiskData],A
    INC HL
    DJNZ NextByte
    POP HL
    XOR A
    RET
.endproc

;; Waits until a movement of the head ends.
;; In: IX = the <DriverWork>
;; Out: carry = set if it went wrong
;; Keeps: BC, DE, HL
.proc WaitForSeek
    LD A,[DiskStatus]
    AND STATUS_BUSY
    JR NZ,WaitForSeek
    Ask:
    CALL SenseInterrupt
    LD A,[IX+DriverWork::RESULT]
    BIT 5,A                             ; status 0: the movement ended
    JR Z,Ask
    AND %11000000
    RET Z
    SCF
    RET
.endproc

;; Asks the controller how a movement of the head ended.
;;
;; <DriverWork::RESULT> gets status 0.
;; In: IX = the <DriverWork>
;; Keeps: BC, DE, HL
.proc SenseInterrupt
    PUSH BC
    LD [IX+DriverWork::COMMAND],COMMAND_SENSE_INTERRUPT
    LD B,1
    Shared1:
    CALL SendCommand
    Shared2:
    CALL ReadResults
    XOR A
    POP BC
    RET
.endproc

;; Reads the controller's answer to a command, up to its end.
;;
;; <DriverWork::RESULT> gets the answer.
;; In: IX = the <DriverWork>
;; Keeps: BC, DE, HL
.proc ReadResults
    PUSH IX
    Loop:
    LD A,[DiskStatus]
    ADD A,A
    JR NC,Loop
    Shared1:
    JP P,Done                           ; bit 6 is 0: no more
    Register:
    LD A,[DiskData]
    LD [IX+DriverWork::RESULT],A
    INC IX
    JR Loop
    Done:
    POP IX
    RET
.endproc

;; Waits about 16 ms on the Z80.
;; Keeps: DE, HL
.proc Wait
    LD BC,$07A8
    Loop:
    DEC BC
    LD A,B
    OR C
    JR NZ,Loop
    RET
.endproc

;; Tells the controller that no more bytes follow, which ends the command.
;; Keeps: BC, DE, HL
.proc EndCommand
    LD A,CONTROL_END_OFF
    Register1:
    LD [DiskControl],A
    INC A                               ; <CONTROL_END>
    Register2:
    LD [DiskControl],A
    NOP
    DEC A
    Register3:
    LD [DiskControl],A
    RET
.endproc

;; Makes an error's code from status 1.
;; In: IX = the <DriverWork>
;; Out: A = the error's code
;; Keeps: BC, D, HL
.proc ErrorFromResult
    LD E,[IX+DriverWork::RESULT1]
    BIT 2,E                             ; the sector wasn't found
    LD A,ERROR_NO_SECTOR
    RET NZ
    BIT 5,E                             ; the data are damaged
    LD A,ERROR_DATA
    RET NZ
    LD A,ERROR_OTHER
    RET
.endproc

;; Reads a sector.
;;
;; <DriverWork::RESULT> gets the outcome.
;; In: HL = the address, IX = the <DriverWork> with the sector's place
;; Keeps: BC, DE, HL
.proc ReadSector
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the controller ends the command early, a return in the loops below goes to <Wait>, and that to Ended.
    Shared1:
    LD DE,Ended
    PUSH DE
    Shared2:
    LD DE,Wait
    PUSH DE
    LD [IX+DriverWork::COMMAND],COMMAND_READ
    LD B,9                              ; the command's bytes
    Shared3:
    CALL SendCommand
    Register1:
    LD DE,DiskStatus
    LD B,0
    WaitFirst:
    LD A,[DE]
    ADD A,A
    Shared4:
    JP NC,WaitFirst
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    Register2:
    LD A,[DiskData]
    Store1:
    LD [HL],A                           ; left out in a copy that only checks
    INC HL
    DJNZ WaitFirst
    WaitSecond:
    LD A,[DE]
    ADD A,A
    Shared5:
    JP NC,WaitSecond
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    Register3:
    LD A,[DiskData]
    Store2:
    LD [HL],A                           ; left out in a copy that only checks
    INC HL
    DJNZ WaitSecond
    POP BC                              ; drops the two addresses
    POP BC
    Ended:
    CALL EndCommand
    Shared7:
    CALL ReadResults
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Transfers sectors to or from memory below $8000, where the ROM itself is in the way: copies a routine to the
;; <SectorBuffer> and runs it there.
;;
;; The copy is <RamReadSectors> or <RamWriteSectors>, and after it the routines from <NextSector> to <ErrorFromResult>,
;; to read also <ReadSector>. Tables say where the copy holds addresses, which are changed to fit its place. The copy
;; uses the controller's registers in page 2.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   <DriverWork> with the first sector's place, carry = set to write
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
.proc RunTransferInRam
    PUSH HL
    PUSH IY
    PUSH DE
    PUSH BC
    PUSH AF
    LD DE,OwnToRead
    LD HL,ReadTemplate
    LD BC,READ_TEMPLATE_BYTES
    JR NC,CopyOwn
    LD DE,OwnToWrite
    LD HL,WriteTemplate
    LD BC,WRITE_TEMPLATE_BYTES
    CopyOwn:
    PUSH DE
    LD DE,[SectorBuffer]
    LDIR
    POP HL
    PUSH DE

    ; The routine's own addresses count from its start.
    NextOwn:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,CopyShared
    PUSH HL
    LD HL,[SectorBuffer]
    ADD HL,DE
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    LD HL,[SectorBuffer]
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    POP HL
    JR NextOwn
    CopyShared:
    POP DE
    POP AF
    PUSH AF
    PUSH DE
    LD HL,NextSector
    LD BC,RunTransferInRam - NextSector
    JR NC,CopyIt
    LD BC,ReadSector - NextSector
    CopyIt:
    LDIR

    ; The shared routines' addresses change by how far they moved. IY is where they are now.
    POP IY
    PUSH AF
    POP AF
    LD HL,SharedAddresses
    LD B,(SharedAddressesEnd - SharedAddresses) / 2
    JR NC,NextShared
    LD B,(SharedAddressesToRead - SharedAddresses) / 2
    NextShared:
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    PUSH IY
    POP HL
    ADD HL,DE
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH HL
    PUSH IY
    POP HL
    LD DE,NextSector
    XOR A
    SBC HL,DE
    POP DE
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    POP HL
    POP BC
    DJNZ NextShared

    ; The registers in page 2 differ from those in page 1 by the high byte.
    POP AF
    PUSH AF
    LD HL,SharedRegisters
    LD B,(SharedRegistersEnd - SharedRegisters) / 2
    JR NC,NextRegister
    LD B,(SharedRegistersToRead - SharedRegisters) / 2
    NextRegister:
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    PUSH IY
    POP HL
    ADD HL,DE
    INC HL
    INC HL
    LD [HL],>(DiskData + PAGE_2)
    POP HL
    POP BC
    DJNZ NextRegister
    POP AF
    JR C,Run
    BIT WORK_VERIFIES,[IX+DriverWork::FLAGS]
    JR Z,Run

    ; To check only, the instructions that store the bytes and count the address become `nop`.
    LD HL,SharedStores
    NextStore:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    OR E
    JR Z,Run
    PUSH HL
    PUSH IY
    POP HL
    ADD HL,DE
    LD [HL],0
    POP HL
    JR NextStore
    Run:
    POP BC
    POP DE
    POP IY
    LD HL,[SectorBuffer]
    EX [SP],HL                          ; HL again; the return goes to the copy
    RET
.endproc

;; Where <RamReadSectors> has its own addresses, ending with a 0.
OwnToRead:
    .word RamReadSectors::Own1, RamReadSectors::Own2, RamReadSectors::Own3
    .word RamReadSectors::Own4, RamReadSectors::Own5, RamReadSectors::Own6, 0

;; Where <RamWriteSectors> has its own addresses, ending with a 0.
OwnToWrite:
    .word RamWriteSectors::Own1, RamWriteSectors::Own2, RamWriteSectors::Own3
    .word RamWriteSectors::Own6, RamWriteSectors::Own7, RamWriteSectors::Own4
    .word RamWriteSectors::Own5, RamWriteSectors::Ended, RamWriteSectors::Own8
    .word RamWriteSectors::Own9, RamWriteSectors::Own10, RamWriteSectors::Own11, 0

;; Where the shared routines have addresses of their own, counted from <NextSector>.
SharedAddresses:
    .word Recalibrate::Shared1 - NextSector, Recalibrate::Shared2 - NextSector
    .word Recalibrate::Shared3 - NextSector
    .word Recalibrate::Shared4 - NextSector, SeekCylinder::Shared1 - NextSector
    .word SeekCylinder::Shared2 - NextSector
    .word WaitForSeek::Ask - NextSector, SenseInterrupt::Shared1 - NextSector
    .word SenseInterrupt::Shared2 - NextSector
    .word ReadResults::Shared1 - NextSector
SharedAddressesToRead:
    .word ReadSector::Shared1 - NextSector, ReadSector::Shared2 - NextSector
    .word ReadSector::Shared3 - NextSector
    .word ReadSector::Shared4 - NextSector, ReadSector::Shared5 - NextSector
    .word ReadSector::Ended - NextSector
    .word ReadSector::Shared7 - NextSector
SharedAddressesEnd:

;; Where the shared routines use the controller's registers, counted from <NextSector>.
SharedRegisters:
    .word SendCommand::WaitIdle - NextSector, SendCommand::NextByte - NextSector
    .word SendCommand::Register - NextSector
    .word WaitForSeek - NextSector, ReadResults::Loop - NextSector
    .word ReadResults::Register - NextSector
    .word EndCommand::Register1 - NextSector, EndCommand::Register2 - NextSector
    .word EndCommand::Register3 - NextSector
SharedRegistersToRead:
    .word ReadSector::Register1 - NextSector, ReadSector::Register2 - NextSector
    .word ReadSector::Register3 - NextSector
SharedRegistersEnd:

;; Where <ReadSector> stores the bytes and counts the address, counted from <NextSector>, ending with a 0.
SharedStores:
    .word ReadSector::Store1 - NextSector, ReadSector::Store1 + 1 - NextSector
    .word ReadSector::Store2 - NextSector, ReadSector::Store2 + 1 - NextSector
    .word 0

;; What <RunTransferInRam> copies to read.
ReadTemplate:
.logicalorg 0

;; Reads sectors to memory below $8000. It runs in RAM, with the program's RAM in page 1 and the disk ROM in page 2.
;;
;; It ends before a sector that reaches $8000.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   <DriverWork> with the first sector's place
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
.proc RamReadSectors
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    Own1:
    LD [RomSlot + 1],A
    LD H,$80
    CALL Bios::SelectSlot
    LD A,[RamSlot1]
    LD H,$40
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    Next:
    DEC HL
    LD A,H
    ADD A,2
    INC HL
    Own2:
    JP M,Done
    LD E,TRIES
    Try:
    LD A,CONTROL_READY_LINE
    LD [DiskControl + PAGE_2],A
    Own3:
    CALL ReadSector - NextSector + READ_TEMPLATE_BYTES ; <ReadSector>
    LD A,CONTROL_READY
    LD [DiskControl + PAGE_2],A
    LD A,[IX+DriverWork::RESULT]
    AND RESULT_ERRORS
    JR NZ,Failed
    DEC B
    JR Z,Done
    Own4:
    CALL READ_TEMPLATE_BYTES            ; <NextSector>
    JR Next
    Failed:
    AND %00001000                       ; the drive wasn't ready
    JR NZ,NotReady
    Own5:
    CALL Recalibrate - NextSector + READ_TEMPLATE_BYTES ; <Recalibrate>
    DEC E
    JR NZ,Try
    Own6:
    CALL ErrorFromResult - NextSector + READ_TEMPLATE_BYTES ; <ErrorFromResult>
    JR Bad
    NotReady:
    LD A,ERROR_NOT_READY
    Bad:
    SCF
    Done:
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,[RamSlot2]
    LD H,$80
    CALL Bios::SelectSlot
    CALL SelectDiskRom
    RomSlot:
    LD A,0                              ; the disk ROM's slot, which the start sets
    LD H,$40
    CALL Bios::SelectSlot
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

.logicalorg ReadTemplate + *

;; The bytes of <RamReadSectors>. <NextSector> follows it in the copy.
READ_TEMPLATE_BYTES = * - ReadTemplate

;; What <RunTransferInRam> copies to write.
WriteTemplate:
.logicalorg 0

;; Writes sectors from memory below $8000. It runs in RAM, with the program's RAM in page 1 and the disk ROM in page 2.
;;
;; It ends before a sector that reaches $8000.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   <DriverWork> with the first sector's place
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
.proc RamWriteSectors
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    Own1:
    LD [RomSlot + 1],A
    LD H,$80
    CALL Bios::SelectSlot
    LD A,[RamSlot1]
    LD H,$40
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    Next:
    DEC HL
    LD A,H
    ADD A,2
    INC HL
    Own2:
    JP M,Done
    LD E,TRIES
    Try:
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,CONTROL_READY_LINE
    LD [DiskControl + PAGE_2],A

    ; When the controller ends the command early, a return in the loops below goes to <Wait>, and that to Ended.
    Own3:
    LD DE,Ended
    PUSH DE
    Own4:
    LD DE,Wait - NextSector + WRITE_TEMPLATE_BYTES
    PUSH DE
    LD [IX+DriverWork::COMMAND],COMMAND_WRITE
    LD B,9                              ; the command's bytes
    Own5:
    CALL SendCommand - NextSector + WRITE_TEMPLATE_BYTES ; <SendCommand>
    LD DE,DiskStatus + PAGE_2
    LD B,0
    WaitFirst:
    LD A,[DE]
    ADD A,A
    Own6:
    JP NC,WaitFirst
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    LD A,[HL]
    LD [DiskData + PAGE_2],A
    INC HL
    DJNZ WaitFirst
    WaitSecond:
    LD A,[DE]
    ADD A,A
    Own7:
    JP NC,WaitSecond
    ADD A,A
    RET P                               ; returns to <Wait> when it ended early
    LD A,[HL]
    LD [DiskData + PAGE_2],A
    INC HL
    DJNZ WaitSecond
    POP BC                              ; drops the two addresses
    POP BC
    Ended:
    CALL EndCommand - NextSector + WRITE_TEMPLATE_BYTES ; <EndCommand>
    LD A,CONTROL_READY
    LD [DiskControl + PAGE_2],A
    Own8:
    CALL ReadResults - NextSector + WRITE_TEMPLATE_BYTES ; <ReadResults>
    POP BC
    POP DE
    POP HL
    LD A,[IX+DriverWork::RESULT]
    AND RESULT_ERRORS
    JR NZ,Failed
    DEC B
    JR Z,Done
    Own9:
    CALL WRITE_TEMPLATE_BYTES           ; <NextSector>
    JR Next
    Failed:
    AND %00001000                       ; the drive wasn't ready
    JR NZ,NotReady
    BIT 1,[IX+DriverWork::RESULT1]      ; status 1: the disk is write protected
    JR NZ,Protected
    Own10:
    CALL Recalibrate - NextSector + WRITE_TEMPLATE_BYTES ; <Recalibrate>
    DEC E
    JR NZ,Try
    BIT 4,[IX+DriverWork::RESULT]       ; status 0: the drive reported a fault
    LD A,ERROR_WRITE
    JR NZ,Bad
    Own11:
    CALL ErrorFromResult - NextSector + WRITE_TEMPLATE_BYTES ; <ErrorFromResult>
    JR Bad
    Protected:
    XOR A                               ; <ERROR_PROTECTED>
    JR Bad
    NotReady:
    LD A,ERROR_NOT_READY
    Bad:
    SCF
    Done:
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,[RamSlot2]
    LD H,$80
    CALL Bios::SelectSlot
    CALL SelectDiskRom
    RomSlot:
    LD A,0                              ; the disk ROM's slot, which the start sets
    LD H,$40
    CALL Bios::SelectSlot
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

.logicalorg WriteTemplate + *

;; The bytes of <RamWriteSectors>. <NextSector> follows it in the copy.
WRITE_TEMPLATE_BYTES = * - WriteTemplate

;; Formats a disk, checks all of its sectors, and writes a boot sector, two empty FATs and an empty directory.
;; In: A = the format, 1 or 2, D = the drive, BC = the bytes of memory, HL = its address
;; Out: carry = set on an error, A = the error's code
.proc DriverFormat
    PUSH HL
    POP IY
    DEC A
    LD [IY+FormatWork::FORMAT],A
    LD E,A
    LD A,1
    CP E
    LD A,ERROR_PARAMETER
    RET C
    LD A,B
    CP 20                               ; pages, 5K
    LD A,ERROR_MEMORY
    RET C
    LD A,D
    AND 1
    LD [IY+FormatWork::DRIVE],A
    LD D,A
    PUSH HL
    PUSH DE
    CALL GetDriverWork
    POP DE

    ; With one real drive for two, ask for the disk if the other one is in.
    LD A,[IX+DriverWork::DRIVES]
    DEC A
    JR NZ,HaveDrive
    LD A,D
    CP [IX+DriverWork::DISK]
    JR Z,DriveA
    LD [IX+DriverWork::DISK],A
    CALL AskForDisk
    DriveA:
    LD D,0
    HaveDrive:
    POP HL
    LD [IY+FormatWork::UNIT],D
    PUSH HL
    LD BC,FormatWork::CYLINDER
    ADD HL,BC
    LD [IY+FormatWork::CYLINDER_ADDRESS],L
    LD [IY+FormatWork::CYLINDER_ADDRESS+1],H
    LD D,0
    LD B,5                              ; bytes for a format
    LD HL,Formats
    FindFormat:
    ADD HL,DE
    DJNZ FindFormat
    POP DE
    LD C,5
    LDIR
    BIT 0,[IY+FormatWork::UNIT]
    LD A,DRIVES_A_ON
    JR Z,StartMotor
    LD A,DRIVES_B_ON
    StartMotor:
    LD [DiskDrives],A
    CALL WaitForMotor
    PUSH IY
    POP HL
    LD DE,FormatWork::CYLINDER
    ADD HL,DE

    ; Cylinder 0, and the sectors' numbers from 1 for its first side.
    LD [HL],0
    INC HL
    LD D,1
    LD BC,TRACK_SECTORS << 8 | 2        ; 2 for 512 bytes
    NextId:
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],D
    INC D
    INC HL
    LD [HL],C
    INC HL
    DJNZ NextId
    PUSH IY
    POP HL
    LD DE,FormatWork::WORK
    ADD HL,DE
    PUSH HL
    POP IX
    CALL HookStopInterrupts
    DI
    NextCylinder:
    LD C,[IY+FormatWork::CYLINDER]
    LD A,[IY+FormatWork::UNIT]
    LD [IX+DriverWork::UNIT],A
    CALL SeekCylinder
    LD A,ERROR_SEEK
    JR C,Failed
    LD B,0                              ; the first side
    CALL FormatTrack
    JR C,Failed
    BIT 0,[IY+FormatWork::MEDIA]        ; two sides?
    JR Z,SidesDone
    CALL Wait
    CALL SetSecondSide
    LD B,%00000100                      ; the second side
    CALL FormatTrack
    JR C,Failed
    SidesDone:
    LD A,[IY+FormatWork::CYLINDER]
    INC A
    CP CYLINDERS
    JR NC,Check
    LD [IY+FormatWork::CYLINDER],A
    PUSH IY
    POP HL
    LD BC,FormatWork::IDS
    ADD HL,BC
    LD B,TRACK_SECTORS
    NextIdCylinder:
    LD [HL],A
    INC HL
    LD [HL],0                           ; the first side again
    INC HL
    INC HL
    INC HL
    DJNZ NextIdCylinder
    JR NextCylinder
    CheckFailed:
    POP BC
    POP HL
    Failed:
    PUSH AF
    EI
    CALL HookStartInterrupts
    CALL StopMotors
    POP AF
    JP Bad

    ; Read every sector, a track at a time.
    Check:
    PUSH IY
    POP HL
    INC H                               ; 512 bytes on
    INC H
    LD DE,0
    LD BC,CYLINDERS << 8 | $F8          ; with the media descriptor
    BIT 0,[IY+FormatWork::FORMAT]
    JR Z,NextTrack
    LD B,CYLINDERS * 2
    INC C
    NextTrack:
    PUSH HL
    PUSH BC
    PUSH DE
    LD B,TRACK_SECTORS
    LD A,[IY+FormatWork::DRIVE]
    AND A
    CALL DriverTransfer
    POP DE
    JR C,CheckFailed
    LD HL,TRACK_SECTORS
    ADD HL,DE
    EX DE,HL
    POP BC
    POP HL
    DJNZ NextTrack

    ; Make the first nine sectors: the boot sector, and the FATs, each of which starts with the media descriptor and two
    ; bytes $FF.
    CALL ClearTrack
    PUSH HL
    EX DE,HL
    LD L,[IY+FormatWork::BOOT]
    LD H,[IY+FormatWork::BOOT+1]
    LD BC,BootTwoSides - BootOneSide
    LDIR
    LD HL,BootSectorCode
    LD BC,BOOT_SECTOR_CODE_BYTES
    LDIR
    POP HL
    PUSH HL
    INC H
    INC H
    LD A,[IY+FormatWork::MEDIA]
    LD [HL],A
    INC HL
    DEC [HL]                            ; from 0 to $FF
    INC HL
    DEC [HL]
    INC H                               ; the second FAT is two sectors on
    INC H
    INC H
    INC H
    CP $F9
    JR NZ,SecondFat
    INC H                               ; or three with two sides
    INC H
    SecondFat:
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    LD [HL],A
    POP HL

    ; Write them and read them back, and then the five that follow.
    LD C,A
    LD B,TRACK_SECTORS
    LD DE,0
    LD A,[IY+FormatWork::DRIVE]
    PUSH DE
    PUSH AF
    PUSH BC
    PUSH HL
    SCF
    CALL DriverTransfer
    JR C,WriteFailed
    POP HL
    POP BC
    POP AF
    POP DE
    PUSH DE
    PUSH AF
    PUSH BC
    PUSH HL
    AND A
    CALL DriverTransfer
    JR C,WriteFailed
    POP HL
    CALL ClearTrack
    POP BC
    POP AF
    POP DE
    LD B,5
    LD DE,TRACK_SECTORS
    PUSH DE
    PUSH AF
    PUSH BC
    PUSH HL
    SCF
    CALL DriverTransfer
    JR C,WriteFailed
    POP HL
    POP BC
    POP AF
    POP DE
    AND A
    CALL DriverTransfer
    JR C,Bad
    RET
    WriteFailed:
    POP HL
    POP BC
    POP DE
    POP DE
    Bad:
    CP ERROR_OTHER
    JR NZ,Done
    LD A,ERROR_FORMAT
    Done:
    SCF
    RET
.endproc

;; Clears the memory of nine sectors.
;; In: HL = its address
;; Keeps: DE, HL
.proc ClearTrack
    PUSH HL
    LD BC,TRACK_SECTORS * SECTOR_BYTES
    Loop:
    LD [HL],0
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,Loop
    POP HL
    RET
.endproc

;; For each format the start of its boot sector, its media descriptor and its number of sectors.
Formats:
    .word BootOneSide
    .byte $F8
    .word 720
    .word BootTwoSides
    .byte $F9
    .word 1440

;; The first 30 bytes of the boot sector for one side: a jump, the maker's name, and the disk's parameters: sector size,
;; sectors in a cluster, sectors before the first FAT, number of FATs, directory entries, sectors, media descriptor,
;; sectors of a FAT, sectors in a track, sides, and hidden sectors.
BootOneSide:
    .byte $EB, $FE, $90, "MSX_03  "
    .word 512
    .byte 2
    .word 1
    .byte 2
    .word 112, 720
    .byte $F8
    .word 2, 9, 1, 0

;; The same for two sides.
BootTwoSides:
    .byte $EB, $FE, $90, "MSX_04  "
    .word 512
    .byte 2
    .word 1
    .byte 2
    .word 112, 1440
    .byte $F9
    .word 3, 9, 2, 0

;; The controller's command to format a track: the drive, 512 bytes, 9 sectors, the gap, and the byte to fill them with.
;; A command to read follows, which nothing uses.
FormatCommand:
    .byte COMMAND_FORMAT, 0, 2, TRACK_SECTORS, $50, $40
    .byte COMMAND_READ, 0, 0, 0, 1, 2, TRACK_SECTORS, $50, $FF

;; Formats a track.
;; In: B = 0 for the first side, 4 for the second, IX = the <DriverWork>, IY = the <FormatWork>
;; Out: carry = set on an error, A = the error's code
.proc FormatTrack
    CALL SelectReadyLine
    LD A,[IY+FormatWork::UNIT]
    LD [IX+DriverWork::UNIT],A
    CALL WaitForDrive
    JP C,NotReady
    BIT 6,A                             ; status 3: write protected
    JP NZ,Protected
    PUSH BC
    PUSH IX
    POP HL
    LD DE,DriverWork::COMMAND
    ADD HL,DE
    EX DE,HL
    LD HL,FormatCommand
    LD BC,6
    LDIR
    POP BC
    LD A,[IY+FormatWork::UNIT]
    OR B
    LD [IX+DriverWork::UNIT],A
    LD B,6
    CALL SendCommand
    PUSH IY
    POP HL
    LD BC,FormatWork::IDS
    ADD HL,BC
    LD C,TRACK_SECTORS
    LD DE,DiskStatus
    NextSector:
    PUSH BC
    LD BC,0
    WaitCylinder:
    DEC BC
    LD A,B
    OR C
    JR Z,LateInTrack
    LD A,[DE]
    ADD A,A
    JP NC,WaitCylinder
    LD A,[HL]
    LD [DiskData],A
    INC HL
    POP BC
    LD B,3
    NextByte:
    LD A,[DE]
    ADD A,A
    JP NC,NextByte
    LD A,[HL]
    LD [DiskData],A
    INC HL
    DJNZ NextByte
    DEC C
    JR NZ,NextSector
    CALL EndCommand
    LD BC,0                             ; 65,536 times
    WaitEnd:
    DEC BC
    LD A,B
    OR C
    JR Z,Late
    LD A,[DE]
    AND STATUS_DIRECTION
    CP STATUS_DIRECTION                 ; an answer to read
    JR NZ,WaitEnd
    CALL ReadResults
    Judge:
    CALL SelectReady
    LD A,[IX+DriverWork::RESULT]
    LD B,A
    AND %11000000
    RET Z
    SCF
    BIT 3,B                             ; the drive wasn't ready
    LD A,ERROR_NOT_READY
    RET NZ
    BIT 4,B                             ; the drive reported a fault
    LD A,ERROR_WRITE
    RET NZ
    BIT 1,[IX+DriverWork::RESULT1]      ; status 1: write protected
    LD A,ERROR_PROTECTED
    RET NZ
    LD A,ERROR_FORMAT
    RET
    LateInTrack:
    POP BC
    Late:
    XOR A
    CALL StartController
    LD A,DRIVES_OFF
    CALL HomeDrive
    LD [IX+DriverWork::RESULT],RESULT_ERRORS ; makes this <ERROR_NOT_READY>
    JR Judge
    NotReady:
    CALL SelectReady
    LD A,ERROR_NOT_READY
    RET
    Protected:
    CALL SelectReady
    XOR A                               ; <ERROR_PROTECTED>
    SCF
    RET
.endproc

;; Sets the second side in the sectors' marks.
;; In: IY = the <FormatWork>
.proc SetSecondSide
    PUSH IY
    POP HL
    LD DE,FormatWork::IDS + 1
    ADD HL,DE
    LD B,TRACK_SECTORS
    Loop:
    LD [HL],1
    INC HL
    INC HL
    INC HL
    INC HL
    DJNZ Loop
    RET
.endproc

.include "BootCode.asm"
