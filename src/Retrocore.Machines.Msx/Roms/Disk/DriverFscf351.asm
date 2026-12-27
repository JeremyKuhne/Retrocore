; retrocore: style=strict

;; The disk driver of National's FS-CF351: a cartridge with a floppy disk controller of Western Digital's FD179X family,
;; and a 3.5-inch drive. Spectravideo's SVI-707 has its registers at the same places.
;;
;; The rest of the disk ROM calls the ten entries that every driver has, <DriverStart>, <DriverCountDrives>,
;; <DriverInitialize>, <DriverTransfer>, <DriverCheckChange>, <DriverMakeTable>, <DriverMenu>, <DriverFormat>,
;; <DriverStopMotors> and <DriverStatement>, and the driver calls <GetDriverWork> and a few more of the ROM's. The MSX
;; Technical Data Book describes them, but for <DriverStopMotors>, and gives the errors: an error comes back as carry
;; set and a code in A.
;;
;; The program moves each byte of a sector itself, in time: the controller asks for one every 32 microseconds.

; The controller's registers, at the end of page 1, and again at the end of page 2.

;; How far the registers in page 2 are from those in page 1. Code that has RAM in page 1 uses them.
PAGE_2 = $4000

;; The controller's status when read, and its commands when written.
DiskStatus = $7FB8

;; The controller's track: where the head is.
DiskTrack = $7FB9

;; The controller's sector, from 1.
DiskSector = $7FBA

;; The controller's data: the disk's bytes, and the track to go to.
DiskData = $7FBB

;; When written, the drive in bits 0 and 1, the side in bit 2 and the motors in bit 3. When read, bit 7 is 1 once a
;; command has ended, and bit 6 is 0 while the controller asks for a byte.
DiskControl = $7FBC

; Values for <DiskControl>.

;; Drive A.
CONTROL_DRIVE_A = 1

;; Drive B.
CONTROL_DRIVE_B = 2

;; The second side.
CONTROL_SIDE = 4

;; The drives' motors.
CONTROL_MOTORS = 8

; The controller's commands.

;; Goes to track 0, with 12 ms for a step.
COMMAND_RESTORE = $01

;; Goes to the track in <DiskData>.
COMMAND_SEEK = $11

;; Goes a track further in, and counts <DiskTrack>.
COMMAND_STEP_IN = $51

;; Reads a sector.
COMMAND_READ = $80

;; Writes a sector.
COMMAND_WRITE = $A0

;; In those two, the controller checks the side against the one that the disk says, which is in <COMMAND_SIDE>.
COMMAND_CHECK_SIDE = $02

;; In those two, the side to expect.
COMMAND_SIDE = $08

;; Writes a whole track.
COMMAND_WRITE_TRACK = $F4

;; Ends the command at hand.
COMMAND_STOP = $D0

; Bits of <DiskStatus>. Bit 0 is that a command is going on.

;; The checksum was wrong.
STATUS_CHECKSUM = %00001000

;; After a command for a sector: not ready, record not found, wrong checksum, and data lost.
STATUS_READ_ERRORS = %10011100

;; After a write: also write protected, and a fault.
STATUS_WRITE_ERRORS = %11111100

;; After writing a track: write protected, and the rest but for not ready.
STATUS_TRACK_ERRORS = %01111100

;; After a command for the head: the index hole is passing.
STATUS_INDEX = %00000010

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

;; The sectors of a track, on the disks this driver formats.
TRACK_SECTORS = 9

;; The bytes of a track that <DriverFormat> makes in memory, at most.
TRACK_BYTES = $1800

;; How often a command is tried again, plus 1.
TRIES = 11

;; The driver's own memory, whose address <GetDriverWork> gives.
.struct DriverWork
    ;; Ticks of the interrupt left until the motors stop, or $FF during a transfer.
    MOTOR_TICKS .byte
    ;; Ticks left of the second after drive A's last transfer. MSX-DOS takes the disk for unchanged in that time.
    TICKS_A .byte
    ;; The same for drive B.
    TICKS_B .byte
    ;; The drive that was used last, whose track <DiskTrack> has.
    DRIVE .byte
    ;; The track of drive A while drive B is in use.
    TRACK_A .byte
    ;; The track of drive B while drive A is in use.
    TRACK_B .byte
    ;; The drive whose disk is in, 0 or 1, where one drive takes the place of two.
    DISK .byte
    ;; Bit 0: the transfer reads what was just written, to compare it.
    VERIFIES .byte
    ;; Bit 0: the transfer writes, so the head gets time to settle.
    WRITES .byte
    ;; The number of real drives, 1 or 2.
    DRIVES .byte
.endstruct

.assert .sizeof(DriverWork) = DRIVER_WORK_BYTES, "The driver's memory is as large as it asks for."

;; The driver's place in the program's memory while a disk is formatted.
.struct FormatWork
    ;; The start of the boot sector's data.
    BOOT .word
    ;; The media descriptor.
    MEDIA .byte
    ;; The number of sectors.
    SECTORS .word
    ;; The address of the memory where a track is made.
    TRACK .word
    ;; The value of <DiskControl>, whose bit 2 is the side.
    CONTROL .byte
    ;; How often the track is still tried.
    TRIES_LEFT .byte
    ;; The drive.
    DRIVE .byte
.endstruct

.include "DriveTables.asm"

;; Reads or writes sectors. After a write, it reads them again to compare them if <VerifyWrites> isn't 0.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set to write
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left, but the whole number after a
;;   write that fails or isn't checked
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
    JR C,Finish
    LD A,[VerifyWrites]
    AND A
    JR NZ,Verify
    Finish:
    POP DE
    ;; Finishes a transfer, with the drive on the stack and the outcome in A and the flags.
    Stop:
    POP DE
    PUSH AF

    ; For a second after a good transfer, MSX-DOS trusts that the disk is still the same.
    LD C,60                             ; ticks of the interrupt
    JR NC,EndCommand
    LD C,0
    EndCommand:
    LD A,COMMAND_STOP
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    LD A,[DiskData]
    LD A,[DiskStatus]
    LD [IX+DriverWork::MOTOR_TICKS],120 ; two seconds
    LD A,D
    AND A
    JR NZ,DriveB
    LD [IX+DriverWork::TICKS_A],C
    POP AF
    RET
    DriveB:
    LD [IX+DriverWork::TICKS_B],C
    POP AF
    RET
    Verify:
    POP AF
    SET 0,[IX+DriverWork::VERIFIES]
    CALL ReadSectors
    RES 0,[IX+DriverWork::VERIFIES]
    JR Stop
.endproc

;; Writes sectors. It takes what <DriverTransfer> takes.
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc WriteSectors
    CALL Prepare
    RET C
    SET 0,[IX+DriverWork::WRITES]

    ; The ROM is in the way of memory below $8000, so a copy of the routine in RAM writes those sectors.
    LD A,H
    AND A
    JP M,NextHigh
    CALL RunTransferInRam
    RET C
    INC B
    DEC B
    RET Z

    ; One sector may cross $8000. It goes through the buffer.
    LD A,H
    AND A
    JP M,NextHigh
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,[SectorBuffer]
    PUSH DE
    LD BC,SECTOR_SIZE
    CALL CopyWithRam
    POP HL
    POP BC
    POP DE
    CALL WriteSector
    POP HL
    JR Written
    NextHigh:
    CALL WriteSector
    Written:
    RET C
    DEC B
    RET Z
    CALL GoToNextSector
    JR NextHigh
.endproc

;; Writes one sector, with a few tries.
;; In: HL = the address, C = the track, D = the drive's value for <DiskControl> with the media descriptor's lowest two
;;   bits in bits 6 and 7, IX = the <DriverWork>
;; Out: carry = set on an error, A = the error's code
;; Keeps: BC, D, HL
.proc WriteSector
    LD E,TRIES
    Try:
    CALL WaitForController
    LD A,COMMAND_WRITE
    BIT 6,D
    JR Z,Start
    OR COMMAND_CHECK_SIDE
    BIT 2,D                             ; the second side?
    JR Z,Start
    OR COMMAND_SIDE
    Start:
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the command ends, a return in the loop goes to <WriteSector::Ended>.
    LD DE,Ended
    PUSH DE
    CALL HookStopInterrupts
    DI
    LD [DiskStatus],A
    LD BC,DiskControl
    LD DE,DiskData
    NextByte:
    LD A,[BC]
    ADD A,A
    RET C                               ; the command has ended
    JP M,NextByte                       ; no byte is asked for yet
    LD A,[HL]
    LD [DE],A
    INC HL
    JP NextByte

    ; Wait for the disk to pass the end of the sector.
    Ended:
    LD B,$6A
    Settle:
    EX [SP],HL
    EX [SP],HL
    DJNZ Settle
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    LD A,[DiskStatus]
    AND STATUS_WRITE_ERRORS
    RET Z
    JP M,NotReady                       ; not ready
    BIT 6,A                             ; write protected?
    JR NZ,Protected
    PUSH AF
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,Try
    SCF
    LD E,A
    BIT 5,E                             ; a fault
    LD A,ERROR_WRITE
    RET NZ
    BIT 4,E                             ; record not found
    LD A,ERROR_NO_SECTOR
    RET NZ
    BIT 3,E                             ; a wrong checksum
    LD A,ERROR_DATA
    RET NZ
    LD A,ERROR_OTHER
    RET
    Protected:
    XOR A                               ; <ERROR_PROTECTED>
    SCF
    RET
    NotReady:
    LD A,ERROR_NOT_READY
    SCF
    RET
.endproc

;; Reads sectors for <DriverTransfer>.
.proc TransferIn
    CALL ReadSectors
    JP DriverTransfer::Stop
.endproc

;; Reads sectors, or compares them with memory when <DriverWork::VERIFIES> says so. It takes what <DriverTransfer>
;; takes.
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc ReadSectors
    CALL Prepare
    RET C
    RES 0,[IX+DriverWork::WRITES]
    LD A,H
    AND A
    JP M,NextHigh
    CALL RunTransferInRam
    RET C
    INC B
    DEC B
    RET Z

    ; One sector may cross $8000. It goes through the buffer: copied after it was read, or before it is compared.
    LD A,H
    AND A
    JP M,NextHigh
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,CopyBuffer
    ReadBuffer:
    PUSH HL
    LD HL,[SectorBuffer]
    CALL ReadSector
    POP HL
    RET C
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,BufferDone
    CopyBuffer:
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,[SectorBuffer]
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,Copy
    EX DE,HL
    Copy:
    LD BC,SECTOR_SIZE
    CALL CopyWithRam
    POP BC
    POP DE
    POP HL
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,ReadBuffer
    BufferDone:
    AND A
    JR Done
    NextHigh:
    CALL ReadSector
    RET C
    Done:
    DEC B
    RET Z
    CALL GoToNextSector
    JR NextHigh
.endproc

;; Reads or compares one sector, with a few tries. It takes what <WriteSector> takes.
;; Out: carry = set on an error, A = the error's code
;; Keeps: BC, D, HL
.proc ReadSector
    LD E,TRIES
    Try:
    CALL WaitForController
    LD A,COMMAND_READ
    BIT 6,D
    JR Z,Start
    OR COMMAND_CHECK_SIDE
    BIT 2,D                             ; the second side?
    JR Z,Start
    OR COMMAND_SIDE
    Start:
    PUSH HL
    PUSH DE
    PUSH BC
    LD BC,DiskControl

    ; When the command ends, a return in the loops goes to <ReadSector::Ended>.
    LD DE,Ended
    PUSH DE
    CALL HookStopInterrupts
    DI
    LD [DiskStatus],A
    LD DE,0
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,WaitToCompare

    ; Wait for the first byte, 65,536 times at most.
    WaitFirst:
    LD A,[BC]
    ADD A,A
    JP P,FirstByte                      ; the byte is there
    RET C                               ; the command has ended
    DEC E
    JP NZ,WaitFirst
    DEC D
    JP NZ,WaitFirst
    TooLate:
    POP BC
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    JP WriteSector::NotReady
    FirstByte:
    LD DE,DiskData
    JP TakeByte
    NextByte:
    LD A,[BC]
    ADD A,A
    RET C
    JP M,NextByte
    TakeByte:
    LD A,[DE]
    LD [HL],A
    INC HL
    JP NextByte
    Ended:
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    LD A,[DiskStatus]
    AND STATUS_READ_ERRORS
    RET Z
    JP M,WriteSector::NotReady
    TryAgain:
    PUSH AF
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,Try
    SCF
    LD E,A
    BIT 4,E                             ; record not found
    LD A,ERROR_NO_SECTOR
    RET NZ
    BIT 3,E                             ; a wrong checksum
    LD A,ERROR_DATA
    RET NZ
    LD A,ERROR_OTHER
    RET
    WaitToCompare:
    LD A,[BC]
    ADD A,A
    JP P,FirstToCompare
    RET C
    DEC E
    JP NZ,WaitToCompare
    DEC D
    JP NZ,WaitToCompare
    JR TooLate
    FirstToCompare:
    LD DE,DiskData
    JP CompareByte
    NextToCompare:
    LD A,[BC]
    ADD A,A
    RET C
    JP M,NextToCompare
    CompareByte:
    LD A,[DE]
    CP [HL]
    INC HL
    JP Z,NextToCompare

    ; The disk has another byte than memory.
    POP BC
    POP BC
    POP DE
    POP HL
    EI
    EI
    CALL HookStartInterrupts
    LD A,STATUS_CHECKSUM                ; as if the controller had found it wrong
    JR TryAgain
.endproc

;; Gets a drive ready for a transfer: the disk, the motor, the side, and the head on the track.
;; In: A = the drive, C = the media descriptor, DE = the first sector
;; Out: IX = the <DriverWork>, C = the track, D = the drive's value for <DiskControl> with the media descriptor's lowest
;;   two bits in bits 6 and 7, carry = set on an error, A = the error's code
;; Keeps: B, HL
.proc Prepare
    PUSH AF
    PUSH BC
    PUSH HL
    CALL GetDriverWork
    POP HL
    POP BC
    POP AF
    CP 2
    JR C,CheckMedia
    Bad:
    LD A,ERROR_PARAMETER
    SCF
    RET
    CheckMedia:
    PUSH AF
    LD A,C
    CP $F8
    JR NC,CheckDisk
    POP AF
    JR Bad
    CheckDisk:
    POP AF
    PUSH IX
    PUSH BC
    PUSH DE
    PUSH AF
    LD A,[IX+DriverWork::DRIVES]        ; one drive for two?
    DEC A
    JR NZ,SetPlace
    POP AF
    LD B,0
    PUSH BC
    CP [IX+DriverWork::DISK]            ; is its disk in?
    JR Z,SetPlace
    LD [IX+DriverWork::DISK],A
    XOR A
    LD [DiskControl],A
    LD [IX+DriverWork::MOTOR_TICKS],A
    PUSH HL
    CALL AskForDisk
    POP HL
    SetPlace:
    POP AF
    POP DE
    POP BC
    POP IX
    PUSH HL
    PUSH AF
    PUSH BC
    CALL WaitForController

    ; The sector's number over the sectors in a track gives the track, and leaves the sector.
    BIT 1,C                             ; 8 sectors in a track?
    LD C,E
    LD B,D
    LD DE,TRACK_SECTORS - 1
    JR NZ,Split
    INC DE
    Split:
    CALL Divide
    LD A,L
    INC A
    LD [DiskSector],A
    LD L,C
    POP BC
    POP AF
    LD H,A
    ADD A,CONTROL_MOTORS | CONTROL_DRIVE_A

    ; With two sides, an odd track is on the second one.
    BIT 0,C
    JR Z,HaveControl
    SRL L
    JR NC,HaveControl
    OR CONTROL_SIDE
    HaveControl:
    LD D,A
    LD A,C
    RRCA
    RRCA
    AND $C0
    OR D
    LD D,A
    DI
    LD [DiskControl],A
    LD A,[IX+DriverWork::MOTOR_TICKS]

    ; Give the motors time to start, if they had stopped.
    AND A
    LD [IX+DriverWork::MOTOR_TICKS],$FF
    EI
    JR NZ,ChangeDrive
    PUSH HL
    LD HL,0
    WaitMotor:
    DEC HL
    LD A,L
    OR H
    JR NZ,WaitMotor
    POP HL
    ChangeDrive:
    LD C,L

    ; The controller has one track register: change it with the drive.
    LD A,[IX+DriverWork::DRIVE]
    CP H
    JR Z,Seek
    XOR 1
    LD [IX+DriverWork::DRIVE],A
    LD A,[DiskTrack]
    JR Z,FromDriveB
    LD [IX+DriverWork::TRACK_A],A
    LD A,[IX+DriverWork::TRACK_B]
    JR PutTrack
    FromDriveB:
    LD [IX+DriverWork::TRACK_B],A
    LD A,[IX+DriverWork::TRACK_A]
    PutTrack:
    LD [DiskTrack],A
    EX [SP],HL
    EX [SP],HL
    Seek:
    LD A,[DiskTrack]
    CP C
    CALL NZ,SeekAgain::Seek
    POP HL
    RET
.endproc

;; Goes on to the next sector: its place on the disk and in memory.
;; In: HL = the address, C = the track, D = as from <Prepare>, IX = the <DriverWork>
;; Out: HL = the next address, C and D = its track and side
;; Keeps: B, E
.proc GoToNextSector
    CALL WaitForController
    INC H
    INC H
    LD A,[DiskSector]
    INC A
    LD [DiskSector],A
    BIT 7,D                             ; 8 sectors in a track?
    JR NZ,EightSectors
    CP TRACK_SECTORS + 1
    RET C
    EightSectors:
    CP TRACK_SECTORS
    RET C

    ; The next track is the other side of the same cylinder, or the next cylinder.
    LD A,1
    LD [DiskSector],A
    BIT 6,D                             ; two sides?
    JR Z,NextCylinder
    BIT 2,D
    JR NZ,NextCylinder
    SET 2,D
    LD A,D
    LD [DiskControl],A
    RET
    NextCylinder:
    RES 2,D
    LD A,D
    LD [DiskControl],A
    INC C
    CALL WaitForController
    LD A,COMMAND_STEP_IN
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    JR SeekAgain::WaitEnd
.endproc

;; Goes to track 0 and back before every second try.
;; In: E = the tries left and the one that failed, C = the track, IX = the <DriverWork>
;; Keeps: BC, DE, HL
.proc SeekAgain
    BIT 0,E
    RET NZ
    CALL Recalibrate
    ;; Goes to the track C.
    Seek:
    LD A,C
    LD [DiskData],A
    EX [SP],HL
    EX [SP],HL
    LD A,COMMAND_SEEK
    ;; Gives the controller a command for the head and waits for its end.
    GiveCommand:
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    WaitEnd:
    CALL WaitForController
    BIT 0,[IX+DriverWork::WRITES]
    RET Z

    ; Before writing the head gets time to settle.
    PUSH BC
    LD BC,3580
    Settle:
    DEC BC
    LD A,B
    OR C
    JR NZ,Settle
    POP BC
    RET
.endproc

;; Waits until the controller has ended its command.
;; Keeps: BC, DE, HL
.proc WaitForController
    LD A,[DiskStatus]
    RRA
    JR C,WaitForController
    RET
.endproc

;; Goes to track 0.
;; In: IX = the <DriverWork>
;; Keeps: BC, DE, HL
.proc Recalibrate
    CALL WaitForController
    LD A,COMMAND_RESTORE
    JR SeekAgain::GiveCommand
.endproc

;; Starts the controller, and moves the heads of both drives to track 0.
;; Also: INIHRD (MSXTDB)
.proc DriverStart
    LD A,COMMAND_STOP
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    LD A,CONTROL_DRIVE_A
    CALL HomeDrive
    LD A,CONTROL_DRIVE_B
    CALL HomeDrive
.endproc

;; Stops the drives' motors.
;; Keeps: BC, DE, HL
.proc DriverStopMotors
    XOR A
    LD [DiskControl],A
    RET
.endproc

;; Moves a drive's head to track 0.
;; In: A = the drive's value for <DiskControl>
;; Out: carry = set if there is such a drive, HL = 0 if there isn't
.proc HomeDrive
    LD [DiskControl],A
    CALL WaitForController
    LD A,COMMAND_RESTORE
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    LD HL,0
    Wait:
    LD A,[DiskStatus]
    CPL
    RRA
    RET C
    DEC HL
    LD A,L
    OR H
    JR NZ,Wait
    RET
.endproc

;; Counts the drives.
;; In: zero = set to count the real drives, clear to let a single drive take the place of two
;; Out: L = the number of drives
;; Keeps: A, BC
;; Also: DRIVES (MSXTDB)
.proc DriverCountDrives
    PUSH BC
    PUSH AF
    CALL GetDriverWork
    LD A,CONTROL_DRIVE_B
    CALL HomeDrive
    JR C,TwoDrives
    INC L                               ; HL was 0: one drive
    .byte $CA                           ; JP Z,nn, which isn't taken: skips the next instruction
    TwoDrives:
    LD L,2
    LD [IX+DriverWork::DRIVES],L
    XOR A                               ; stop the motors
    LD [DiskControl],A
    POP AF
    JR Z,Finish
    LD L,2
    Finish:
    POP BC
    RET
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
    LD HL,DriverInterrupt
    JP SetInterruptHook
.endproc

;; Counts the driver's ticks down, at each interrupt, and stops the motors.
;; Keeps: A
.proc DriverInterrupt
    PUSH AF
    CALL GetDriverWork
    LD A,[HL]
    AND A
    JR Z,DriveA
    CP $FF                              ; a transfer is going on
    JR Z,DriveA
    DEC A
    LD [HL],A
    JR NZ,DriveA
    LD [DiskControl],A
    DriveA:
    INC HL
    LD A,[HL]
    AND A
    JR Z,SecondDrive
    DEC [HL]
    SecondDrive:
    INC HL
    LD A,[HL]
    AND A
    JR Z,Finish
    DEC [HL]
    Finish:
    POP AF
    JP CallOldInterrupt
.endproc

;; Tells whether the disk was changed.
;;
;; It takes the disk for unchanged within a second of the last transfer. After that it reads the first sector of the
;; FAT, and if the disk has another media descriptor it says that it was changed, or else that it may have been.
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
    POP AF                              ; the descriptor on the disk
    POP BC                              ; C is the one it had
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
.endproc

;; Fills in the parameters of a disk from its media descriptor.
;; In: B = the media descriptor, HL = the <DriveTable>
;; Out: carry = set for a descriptor below $F8, or else the 18 bytes from HL+1 are set
.proc DriverMakeTable
    EI
    EX DE,HL
    INC DE                              ; leaves the drive
    LD A,B
    SUB $F8
    RET C

    ; Each kind has 18 bytes in <DriverTables>.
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
    .byte 13, 10, "1 - 1 side"
    .byte 13, 10, "2 - 2 sides"
    .byte 13, 10, "3 - 1 side, double track"
    .byte 13, 10, "4 - 2 sides,double track"
    .byte 13, 10, 13, 10, 0

;; Has the driver's own statements for `CALL`: `CALL VERIFY ON` and `CALL VERIFY OFF`, which say if writes are checked.
;; In: StatementName = the name, HL = the text after it
;; Out: carry = set if it is neither
;; Keeps: HL
;; Also: OEMSTATEMENT (MSXTDB)
.proc DriverStatement
    PUSH HL
    LD DE,VerifyOn
    CALL IsStatement
    LD E,1                              ; on
    JR Z,SetVerify
    LD DE,VerifyOff
    CALL IsStatement
    LD E,0                              ; off
    JR NZ,NotOurs
    SetVerify:
    LD C,DOS_VERIFY
    CALL FunctionsJump
    XOR A
    POP HL
    RET
    NotOurs:
    POP HL
    SCF
    RET
.endproc

;; Compares a text with the statement.
;; In: DE = the text, ending with a 0
;; Out: zero = set if they are the same but for spaces after it
.proc IsStatement
    LD HL,StatementName
    NextCharacter:
    LD A,[DE]
    AND A
    JR Z,CheckEnd
    CP [HL]
    RET NZ
    INC HL
    INC DE
    JR NextCharacter
    CheckEnd:
    LD A,[HL]
    AND A
    RET Z
    INC HL
    CP ' '
    JR Z,CheckEnd
    RET
.endproc

;; A text for <IsStatement>.
VerifyOn:
    .asciiz "VERIFY ON"

;; The other one.
VerifyOff:
    .asciiz "VERIFY OFF"

;; Copies <TransferInRam> to the <SectorBuffer>, changes the addresses in it, and goes there.
;; In: B = the number of sectors, C = the track, D = as from <Prepare>, HL = the address, IX = the <DriverWork>
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
.proc RunTransferInRam
    PUSH HL
    PUSH DE
    PUSH BC
    LD HL,TransferTemplate
    LD DE,[SectorBuffer]
    LD BC,TRANSFER_TEMPLATE_BYTES
    LDIR
    LD HL,MovedAddresses

    ; The addresses count from the routine's start.
    NextAddress:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    JR Z,Run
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
    JR NextAddress
    Run:
    POP BC
    POP DE
    LD HL,[SectorBuffer]
    EX [SP],HL                          ; HL again; the return goes to the copy
    RET
.endproc

;; Where <TransferInRam> has its own addresses, ending with a 0.
MovedAddresses:
    .word TransferInRam::Moved1, TransferInRam::Moved2, TransferInRam::Moved3, TransferInRam::TryRead
    .word TransferInRam::Moved4, TransferInRam::Moved5, TransferInRam::Moved6, TransferInRam::Moved7
    .word TransferInRam::Moved8, TransferInRam::Moved9, TransferInRam::Moved10, TransferInRam::Moved11
    .word TransferInRam::Moved12, TransferInRam::Moved13, TransferInRam::Moved14, TransferInRam::Moved15
    .word TransferInRam::Moved16, TransferInRam::Moved17, TransferInRam::Moved18, TransferInRam::ReadFailed
    .word TransferInRam::Moved19, TransferInRam::Moved20, TransferInRam::Moved21, TransferInRam::TryWrite
    .word TransferInRam::Moved22, TransferInRam::Moved23, TransferInRam::Moved24, TransferInRam::Moved25
    .word TransferInRam::WriteFailed, TransferInRam::Moved26, TransferInRam::Advance, TransferInRam::Moved27
    .word TransferInRam::Moved28, TransferInRam::Recalibrate, TransferInRam::WaitEnd, 0

;; What <RunTransferInRam> copies.
TransferTemplate:
.logicalorg 0

;; Reads, compares or writes sectors at memory below $8000. It runs in RAM, with the program's RAM in page 1 and the
;; disk ROM in page 2.
;;
;; It ends before a sector that reaches $8000. It takes and gives what <RunTransferInRam> does.
.proc TransferInRam
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    Moved1:
    LD [RomSlot + 1],A
    LD H,$80
    CALL Bios::SelectSlot
    EI
    LD A,[RamSlot1]
    LD H,$40
    CALL Bios::SelectSlot
    EI
    POP BC
    POP DE
    POP HL

    ; Is the next sector below $8000 as a whole?
    NextSector:
    DEC HL
    LD A,H
    ADD A,2
    INC HL
    Moved2:
    JP M,Done
    LD E,TRIES
    BIT 0,[IX+DriverWork::WRITES]
    Moved3:
    JP NZ,TryWrite
    TryRead:
    CALL WaitForController
    LD A,COMMAND_READ
    BIT 6,D
    JR Z,Read
    OR COMMAND_CHECK_SIDE
    BIT 2,D
    JR Z,Read
    OR COMMAND_SIDE
    Read:
    PUSH HL
    PUSH DE
    PUSH BC
    LD BC,DiskControl + PAGE_2
    Moved4:
    LD DE,ReadEnded
    PUSH DE
    CALL HookStopInterrupts
    DI
    LD [DiskStatus + PAGE_2],A
    LD DE,0
    BIT 0,[IX+DriverWork::VERIFIES]
    JR NZ,WaitToCompare
    WaitFirst:
    LD A,[BC]
    ADD A,A
    Moved5:
    JP P,FirstByte
    RET C
    DEC E
    Moved6:
    JP NZ,WaitFirst
    DEC D
    Moved7:
    JP NZ,WaitFirst
    TooLate:
    POP BC
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    Moved8:
    JP NotReady
    FirstByte:
    LD DE,DiskData + PAGE_2
    Moved9:
    JP TakeByte
    NextByte:
    LD A,[BC]
    ADD A,A
    RET C
    Moved10:
    JP M,NextByte
    TakeByte:
    LD A,[DE]
    LD [HL],A
    INC HL
    JR NextByte
    WaitToCompare:
    LD A,[BC]
    ADD A,A
    Moved11:
    JP P,FirstToCompare
    RET C
    DEC E
    Moved12:
    JP NZ,WaitToCompare
    DEC D
    Moved13:
    JP NZ,WaitToCompare
    JR TooLate
    FirstToCompare:
    LD DE,DiskData + PAGE_2
    Moved14:
    JP CompareByte
    NextToCompare:
    LD A,[BC]
    ADD A,A
    RET C
    Moved15:
    JP M,NextToCompare
    CompareByte:
    LD A,[DE]
    CP [HL]
    INC HL
    JR Z,NextToCompare
    POP BC
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    LD A,STATUS_CHECKSUM                ; as if the controller had found it wrong
    JR ReadAgain
    ReadEnded:
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    LD A,[DiskStatus + PAGE_2]
    AND STATUS_READ_ERRORS
    JR NZ,ReadFailed
    DEC B
    Moved16:
    JP Z,Done
    Moved17:
    CALL Advance
    Moved18:
    JP NextSector
    ReadFailed:
    JP M,NotReady
    ReadAgain:
    PUSH AF
    Moved19:
    CALL SeekAgain
    POP AF
    DEC E
    Moved20:
    JP NZ,TryRead
    LD E,A
    BIT 4,E
    LD A,ERROR_NO_SECTOR
    Moved21:
    JP NZ,Bad
    BIT 3,E
    LD A,ERROR_DATA
    JR NZ,Bad
    LD A,ERROR_OTHER
    JR Bad
    TryWrite:
    CALL WaitForController
    LD A,COMMAND_WRITE
    BIT 6,D
    JR Z,Write
    OR COMMAND_CHECK_SIDE
    BIT 2,D
    JR Z,Write
    OR COMMAND_SIDE
    Write:
    PUSH HL
    PUSH DE
    PUSH BC
    Moved22:
    LD DE,WriteEnded
    PUSH DE
    CALL HookStopInterrupts
    DI
    LD [DiskStatus + PAGE_2],A
    LD BC,DiskControl + PAGE_2
    LD DE,DiskData + PAGE_2
    NextToWrite:
    LD A,[BC]
    ADD A,A
    RET C
    Moved23:
    JP M,NextToWrite
    LD A,[HL]
    LD [DE],A
    INC HL
    JR NextToWrite
    WriteEnded:
    LD B,$6A
    Settle:
    EX [SP],HL
    EX [SP],HL
    DJNZ Settle
    POP BC
    POP DE
    POP HL
    EI
    CALL HookStartInterrupts
    LD A,[DiskStatus + PAGE_2]
    AND STATUS_WRITE_ERRORS
    JR NZ,WriteFailed
    DEC B
    JR Z,Done
    Moved24:
    CALL Advance
    Moved25:
    JP NextSector
    WriteFailed:
    JP M,NotReady
    BIT 6,A                             ; write protected?
    JR NZ,Protected
    PUSH AF
    Moved26:
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,TryWrite
    LD E,A
    BIT 5,E
    LD A,ERROR_WRITE
    JR NZ,Bad
    BIT 4,E
    LD A,ERROR_NO_SECTOR
    JR NZ,Bad
    BIT 3,E
    LD A,ERROR_DATA
    JR NZ,Bad
    LD A,ERROR_OTHER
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
    EI
    RomSlot:
    LD A,0                              ; the disk ROM's slot, which the start sets
    LD H,$40
    CALL Bios::SelectSlot
    EI
    POP AF
    POP BC
    POP DE
    POP HL
    RET
    ;; Goes on to the next sector, as <GoToNextSector>.
    Advance:
    CALL WaitForController
    INC H
    INC H
    LD A,[DiskSector + PAGE_2]
    INC A
    LD [DiskSector + PAGE_2],A
    BIT 7,D
    JR NZ,EightSectors
    CP TRACK_SECTORS + 1
    RET C
    EightSectors:
    CP TRACK_SECTORS
    RET C
    LD A,1
    LD [DiskSector + PAGE_2],A
    BIT 6,D
    JR Z,NextCylinder
    BIT 2,D
    JR NZ,NextCylinder
    SET 2,D
    LD A,D
    LD [DiskControl + PAGE_2],A
    RET
    NextCylinder:
    RES 2,D
    LD A,D
    LD [DiskControl + PAGE_2],A
    INC C
    Moved27:
    CALL WaitForController
    LD A,COMMAND_STEP_IN
    LD [DiskStatus + PAGE_2],A
    EX [SP],HL
    EX [SP],HL
    JR WaitEnd
    ;; Goes to track 0 and back before every second try, as <SeekAgain>.
    SeekAgain:
    BIT 0,E
    RET NZ
    Moved28:
    CALL Recalibrate
    LD A,C
    LD [DiskData + PAGE_2],A
    EX [SP],HL
    EX [SP],HL
    LD A,COMMAND_SEEK
    GiveCommand:
    LD [DiskStatus + PAGE_2],A
    EX [SP],HL
    EX [SP],HL
    WaitEnd:
    CALL WaitForController
    BIT 0,[IX+DriverWork::WRITES]
    RET Z
    PUSH BC
    LD BC,3580
    SettleHead:
    DEC BC
    LD A,B
    OR C
    JR NZ,SettleHead
    POP BC
    RET
    WaitForController:
    LD A,[DiskStatus + PAGE_2]
    RRA
    JR C,WaitForController
    RET
    Recalibrate:
    CALL WaitForController
    LD A,COMMAND_RESTORE
    JR GiveCommand
.endproc

.logicalorg

;; The bytes of the routine.
TRANSFER_TEMPLATE_BYTES = * - TransferTemplate

;; Formats a disk, checks all of its sectors, and writes a boot sector, two empty FATs and an empty directory.
;; In: A = the format, 1 to 4, D = the drive, BC = the bytes of memory, HL = its address
;; Out: carry = set on an error, A = the error's code
.proc DriverFormat
    PUSH HL
    POP IY
    DEC A
    LD E,A
    LD A,3
    CP E
    LD A,ERROR_PARAMETER
    RET C
    LD A,B
    CP >TRACK_BYTES
    LD A,ERROR_MEMORY
    RET C
    LD A,D
    AND 1
    LD [IY+FormatWork::DRIVE],A
    PUSH HL
    LD BC,$0020
    ADD HL,BC
    LD [IY+FormatWork::TRACK],L
    LD [IY+FormatWork::TRACK+1],H

    ; Each format has 5 bytes in <Formats>.
    LD D,0
    LD B,5
    LD HL,Formats
    FindFormat:
    ADD HL,DE
    DJNZ FindFormat
    POP DE
    LD BC,5
    LDIR

    ; Both drives go to track 0. Their tracks are to be noted too, but IX isn't the <DriverWork>'s address yet: it is
    ; still that of the ROM's entry, so these writes do nothing.
    CALL DriverStart
    XOR A
    LD [IX+DriverWork::TRACK_A],A
    LD [IX+DriverWork::TRACK_B],A
    LD A,[IY+FormatWork::DRIVE]
    LD DE,0
    LD BC,$00FF
    CALL Prepare
    RET C
    CALL HookStopInterrupts
    DI

    ; Wait for the index hole to pass, so there is a disk.
    LD E,STATUS_INDEX
    CALL WaitForIndex
    RET C
    LD E,0
    CALL WaitForIndex
    RET C

    ; Format a track, starting with sector 0.
    LD C,[IY+FormatWork::MEDIA]
    LD B,9
    LD DE,0
    NextTrack:
    PUSH DE
    PUSH BC
    LD A,[IY+FormatWork::DRIVE]
    CALL Prepare
    LD A,ERROR_SEEK
    JR C,Formatted
    LD [IY+FormatWork::CONTROL],D
    LD L,[IY+FormatWork::TRACK]
    LD H,[IY+FormatWork::TRACK+1]
    PUSH HL
    CALL FormatTrack
    POP HL
    Formatted:
    POP BC
    POP DE
    JR NC,CheckTrack

    ; Finish as a transfer does, with the drive on the stack.
    PUSH AF
    LD A,[IY+FormatWork::DRIVE]
    LD D,A
    POP AF
    PUSH DE
    JP DriverTransfer::Stop

    ; Read the track, the ones that start at sector 9, 18 and 27 with the last sector of the one before, to see that the
    ; head finds it.
    CheckTrack:
    PUSH DE
    PUSH BC
    LD A,D
    OR E
    JR Z,ReadTrack
    PUSH HL
    LD HL,3 * TRACK_SECTORS
    SBC HL,DE
    POP HL
    JR C,ReadTrack
    DEC DE
    INC B
    ReadTrack:
    XOR A
    LD A,[IY+FormatWork::DRIVE]
    CALL DriverTransfer
    LD A,ERROR_DATA
    POP BC
    POP DE
    RET C

    ; Past sector 315, or 630 with two sides, a sector of the cylinder before is read after each track, to see that it
    ; is still there.
    PUSH HL
    LD HL,315
    BIT 0,C                             ; two sides?
    JR Z,CompareHalf
    ADD HL,HL
    CompareHalf:
    AND A
    SBC HL,DE
    POP HL
    JR NC,Next
    PUSH DE
    PUSH BC
    PUSH HL
    LD B,1
    LD HL,7
    BIT 0,C
    JR Z,ReadBack
    LD HL,16
    ReadBack:
    AND A
    EX DE,HL
    SBC HL,DE
    EX DE,HL
    POP HL
    XOR A
    LD A,[IY+FormatWork::DRIVE]
    CALL DriverTransfer
    LD A,ERROR_DATA
    POP BC
    POP DE
    RET C
    Next:
    LD H,0
    LD L,B
    ADD HL,DE
    EX DE,HL
    LD A,[IY+FormatWork::SECTORS+1]
    SUB D
    JR NZ,NextTrack
    LD A,[IY+FormatWork::SECTORS]
    SUB E
    JP NZ,NextTrack

    ; Make the first sectors: zeros, the boot sector, and the start of each FAT.
    LD L,[IY+FormatWork::TRACK]
    LD H,[IY+FormatWork::TRACK+1]
    PUSH HL
    LD BC,TRACK_BYTES
    Clear:
    LD [HL],0
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,Clear
    LD L,[IY+FormatWork::BOOT]
    LD H,[IY+FormatWork::BOOT+1]
    POP DE
    PUSH DE
    LD BC,$001E
    LDIR
    LD HL,BootSectorCode
    LD BC,BOOT_SECTOR_CODE_BYTES
    LDIR
    POP HL
    PUSH HL
    LD A,[IY+FormatWork::MEDIA]
    INC H
    INC H
    LD [HL],A                           ; the media descriptor, and two bytes of $FF
    INC HL
    DEC [HL]                            ; $FF
    INC HL
    DEC [HL]

    ; The second FAT follows two sectors after the first, or three.
    INC H
    INC H
    INC H
    INC H
    CP $F9
    JR NZ,SecondFat
    INC H
    INC H
    SecondFat:
    DEC [HL]
    DEC HL
    DEC [HL]
    DEC HL
    LD [HL],A
    POP HL
    PUSH HL
    LD B,12
    LD C,A
    LD A,[IY+FormatWork::DRIVE]
    LD DE,0
    SCF
    CALL DriverTransfer
    POP HL
    RET C
    LD BC,7 * SECTOR_SIZE
    ADD HL,BC
    LD B,2
    LD C,[IY+FormatWork::MEDIA]
    LD DE,12
    LD A,[IY+FormatWork::DRIVE]
    SCF
    JP DriverTransfer
.endproc

;; For each format the start of its boot sector, its media descriptor and its number of sectors.
Formats:
    .word BootOneSide40
    .byte $FC
    .word 360
    .word BootTwoSides40
    .byte $FD
    .word 720
    .word BootOneSide
    .byte $F8
    .word 720
    .word BootTwoSides
    .byte $F9
    .word 1440

;; The first 30 bytes of the boot sector for 40 tracks and one side: a jump, the maker's name, and the disk's
;; parameters: sector size, sectors in a cluster, sectors before the first FAT, number of FATs, directory entries,
;; sectors, media descriptor, sectors of a FAT, sectors in a track, sides, and hidden sectors.
BootOneSide40:
    .byte $EB, $FE, $90, "MSX_01  "
    .word SECTOR_SIZE
    .byte 1
    .word 1
    .byte 2
    .word 64, 360
    .byte $FC
    .word 2, 9, 1, 0

;; The same for 40 tracks and two sides.
BootTwoSides40:
    .byte $EB, $FE, $90, "MSX_02  "
    .word SECTOR_SIZE
    .byte 2
    .word 1
    .byte 2
    .word 112, 720
    .byte $FD
    .word 2, 9, 2, 0

;; The same for 80 tracks and one side.
BootOneSide:
    .byte $EB, $FE, $90, "MSX_03  "
    .word SECTOR_SIZE
    .byte 2
    .word 1
    .byte 2
    .word 112, 720
    .byte $F8
    .word 2, 9, 1, 0

;; The same for 80 tracks and two sides.
BootTwoSides:
    .byte $EB, $FE, $90, "MSX_04  "
    .word SECTOR_SIZE
    .byte 2
    .word 1
    .byte 2
    .word 112, 1440
    .byte $F9
    .word 3, 9, 2, 0

;; Makes a whole track in memory, as the controller wants it, and writes it.
;;
;; The controller turns $F5 into a mark of the format, $F6 into the mark before the index, and $F7 into a checksum.
;; In: HL = the memory, IY = the <FormatWork>, with the head on the track
;; Out: carry = set on an error, A = the error's code
.proc FormatTrack
    LD D,1                              ; the sector

    ; The gap, and the index mark.
    LD A,$4E
    LD B,$50
    CALL PutZeros::PutBytes
    CALL PutZeros
    LD A,$F6
    LD B,3
    CALL PutZeros::PutBytes
    LD [HL],$FC
    INC HL
    LD A,$4E
    LD B,$32
    CALL PutZeros::PutBytes

    ; The sector's mark: track, side, sector and size, and the checksum.
    NextSector:
    CALL PutZeros
    LD A,$F5
    LD B,3
    CALL PutZeros::PutBytes
    LD [HL],$FE
    INC HL
    CALL WaitForController
    LD A,[DiskTrack]
    LD [HL],A
    INC HL
    LD A,[IY+FormatWork::CONTROL]
    AND CONTROL_SIDE
    RRCA
    RRCA
    LD [HL],A
    INC HL
    LD [HL],D
    INC HL
    LD [HL],2                           ; 512 bytes
    INC HL
    LD [HL],$F7
    INC HL

    ; The sector's data.
    LD A,$4E
    LD B,$16
    CALL PutZeros::PutBytes
    CALL PutZeros
    LD A,$F5
    LD B,3
    CALL PutZeros::PutBytes
    LD [HL],$FB
    INC HL
    LD BC,SECTOR_SIZE
    FillSector:
    LD [HL],$40
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,FillSector
    LD [HL],$F7
    INC HL

    ; The gap after it.
    LD B,$54
    LD A,$4E
    CALL PutZeros::PutBytes
    INC D
    LD A,TRACK_SECTORS
    CP D
    JR NC,NextSector
    LD [HL],$FF                         ; the end, for the loop below
    LD [IY+FormatWork::TRIES_LEFT],5
    Try:
    CALL WaitForController

    ; When the command ends, a return in the loops goes to <FormatTrack::Ended>.
    LD HL,Ended
    PUSH HL
    LD L,[IY+FormatWork::TRACK]
    LD H,[IY+FormatWork::TRACK+1]
    CALL HookStopInterrupts
    DI
    LD BC,DiskControl
    LD DE,DiskData
    LD A,COMMAND_WRITE_TRACK
    LD [DiskStatus],A
    NextByte:
    LD A,[HL]
    INC A
    JP Z,FillTrack
    WaitByte:
    LD A,[BC]
    ADD A,A
    RET C
    JP M,WaitByte
    LD A,[HL]
    LD [DE],A
    INC HL
    JP NextByte

    ; Fill the rest of the track.
    FillTrack:
    LD A,[BC]
    ADD A,A
    RET C
    JP M,FillTrack
    LD A,$4E
    LD [DE],A
    JP FillTrack
    Ended:
    LD A,[DiskStatus]
    AND STATUS_TRACK_ERRORS
    PUSH AF
    JR NZ,Judge
    EI
    CALL HookStartInterrupts
    Judge:
    POP AF
    RET Z
    LD B,A
    BIT 6,B                             ; write protected?
    LD A,ERROR_PROTECTED
    JR NZ,Failed
    LD A,ERROR_FORMAT
    Failed:
    DEC [IY+FormatWork::TRIES_LEFT]
    JR NZ,Try
    ;; Stops the motors, and gives the error A.
    Report:
    PUSH AF
    EI
    CALL HookStartInterrupts
    POP AF
    LD HL,DiskControl
    LD [HL],0
    SCF
    RET
.endproc

;; Waits until the index hole is there, or isn't.
;; In: E = <STATUS_INDEX> or 0
;; Out: carry = set on an error, A = the error's code
.proc WaitForIndex
    LD BC,$FFFF
    Loop:
    LD A,[DiskStatus]
    AND STATUS_INDEX
    CP E
    RET Z
    DEC BC
    LD A,B
    OR C
    JR NZ,Loop
    LD A,ERROR_NOT_READY
    JR FormatTrack::Report
.endproc

;; Writes 12 zeros at HL.
;; Out: HL = past them, A = 0, B = 0
.proc PutZeros
    XOR A
    LD B,$0C
    ;; Writes the byte A at HL, B times.
    PutBytes:
    LD [HL],A
    INC HL
    DJNZ PutBytes
    RET
.endproc

.include "BootCode.asm"
