; retrocore: style=strict

;; The disk driver of Philips's NMS 8250: a floppy disk controller of Western Digital's FD179X family, and 3.5-inch
;; drives of 80 tracks.
;;
;; The rest of the disk ROM calls the ten entries that every driver has, <DriverStart>, <DriverCountDrives>,
;; <DriverInitialize>, <DriverTransfer>, <DriverCheckChange>, <DriverMakeTable>, <DriverMenu>, <DriverFormat>,
;; <DriverStopMotors> and <DriverStatement>, and the driver calls <GetDriverWork> and a few more of the ROM's. The MSX
;; Technical Data Book describes them, but for <DriverStopMotors>, and gives the errors: an error comes back as carry
;; set and a code in A.
;;
;; The program moves each byte of a sector itself, in time: the controller asks for one every 32 microseconds. For
;; memory below $8000, where the ROM is in the way, the driver puts a copy of its own routine together in RAM.

; The controller's registers, at the end of page 1. They are at the end of page 2 too while the ROM is there.

;; The controller's status when read, and its commands when written.
DiskStatus = $7FF8

;; The controller's track: where the head is.
DiskTrack = $7FF9

;; The controller's sector, from 1.
DiskSector = $7FFA

;; The controller's data: the disk's bytes, and the track to go to.
DiskData = $7FFB

;; The side, in bit 0.
DiskSide = $7FFC

;; The drive in bits 0 and 1, and the motors in bit 7.
DiskDrives = $7FFD

;; When read, bit 7 is 0 while the controller asks for a byte, and bit 6 is 0 once a command has ended.
DiskRequest = $7FFF

; Values for <DiskDrives>. Bits 2 and 6 are set for a drive, but the documents at hand don't say what they do.

;; Drive A, with the motors on.
DRIVES_A_ON = %11000100

;; Drive B, with the motors on.
DRIVES_B_ON = %11000101

;; No drive, and the motors off.
DRIVES_OFF = %00000011

; The controller's commands.

;; Goes to track 0.
COMMAND_RESTORE = $00

;; Goes to the track in <DiskData>.
COMMAND_SEEK = $10

;; Goes a track further in, and counts <DiskTrack>.
COMMAND_STEP_IN = $50

;; Reads a sector.
COMMAND_READ = $80

;; Writes a sector.
COMMAND_WRITE = $A0

;; In those two, the controller checks the side against the one that the disk says, which is in <COMMAND_SIDE>.
COMMAND_CHECK_SIDE = $02

;; In those two, the side to expect.
COMMAND_SIDE = $08

;; Writes a whole track.
COMMAND_WRITE_TRACK = $F0

;; Ends the command at hand.
COMMAND_STOP = $D0

; Bits of <DiskStatus>. Bit 0 is that a command is going on.

;; After a read: not ready, record not found, wrong checksum, and data lost.
STATUS_READ_ERRORS = %10011100

;; After a write: also write protected, and a fault.
STATUS_WRITE_ERRORS = %11111100

;; After a command for the head: the head is on track 0.
STATUS_TRACK_0 = %00000100

;; The drive isn't ready.
STATUS_NOT_READY = %10000000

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

; The disk's form, and the image of a track that <DriverFormat> makes in memory.

;; The sectors of a track, on the disks this driver formats.
TRACK_SECTORS = 9

;; The tracks of a side, on them.
TRACKS = 80

;; The media descriptor of a disk with 80 tracks of 9 sectors on one side.
MEDIA_ONE_SIDE = $F8

;; The same on two sides.
MEDIA_TWO_SIDES = $F9

;; The bytes of a track before its first sector: see <TrackStart>.
TRACK_START_BYTES = 122

;; The bytes of a sector with its mark and gaps: see <SectorImage>.
SECTOR_IMAGE_BYTES = 628

;; Where the first sector's mark has its track, side and sector.
FIRST_MARK = TRACK_START_BYTES + 16

;; The bytes of the gap after the last sector. The controller stops when the track is full.
TRACK_END_BYTES = $400

;; The bytes of memory that <DriverFormat> needs.
FORMAT_BYTES = 7000

;; How often a command is tried again, plus 1.
TRIES = 11

;; In place of the tries for <ReadSector>, to compare the disk with memory, once.
COMPARE = $80

;; How often a loop looks for the first byte of a sector: 93 times 256, counted in D and E.
FIRST_BYTE_LOOKS = 93 << 8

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
    ;; The number of real drives, 1 or 2.
    DRIVES .byte
.endstruct

.assert .sizeof(DriverWork) = DRIVER_WORK_BYTES, "The driver's memory is as large as it asks for."

.include "DriveTables.asm"

;; Reads or writes sectors. After a write, it reads them again to compare them if <VerifyWrites> isn't 0.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set to write
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left, but the whole number if a write
;;   that is to be checked fails
.proc DriverTransfer
    EI
    PUSH AF
    JP NC,TransferIn
    PUSH AF
    LD A,[VerifyWrites]
    OR A
    JR Z,WriteOnly
    POP AF
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    CALL WriteSectors
    POP HL
    POP DE
    POP BC
    JR C,Failed
    CALL EndCommand
    POP AF
    CALL VerifySectors
    JR Finish
    Failed:
    POP IY
    JR Finish
    WriteOnly:
    POP AF
    CALL WriteSectors
    Finish:
    EI
    CALL HookStartInterrupts
    POP DE
    ;; Finishes a transfer, with the drive in D and the outcome in A and the flags.
    Stop:
    PUSH AF

    ; For a second after a good transfer, MSX-DOS trusts that the disk is still the same.
    LD C,50                             ; ticks of the interrupt
    JR NC,Trusted
    LD C,0
    Trusted:
    CALL EndCommand
    LD [IX+DriverWork::MOTOR_TICKS],150 ; three seconds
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
.endproc

;; Writes sectors. It takes what <DriverTransfer> takes.
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc WriteSectors
    CALL Prepare
    RET C
    CALL HookStopInterrupts
    DI
    NextSector:
    BIT 7,H
    JR NZ,High

    ; The ROM is in the way of memory below $8000, so a copy of the routine in RAM writes those sectors.
    CALL MakeRamWrite
    CALL RunInRam
    RET C
    INC B
    DEC B
    RET Z
    CALL HookStopInterrupts
    DI

    ; One sector may cross $8000. It goes through the buffer.
    BIT 7,H
    JR NZ,High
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
    High:
    CALL WriteSector
    Written:
    RET C
    DEC B
    RET Z
    CALL GoToNextSector
    JR NextSector
.endproc

;; Writes one sector, with a few tries. The copy in RAM goes on with the next sectors, as long as they end below $8000.
;;
;; In the ROM, which writes one sector at a time, BC, D and HL stay, but for D and HL on a protected disk. The copy
;; counts them on.
;; In: HL = the address, C = the track, D = the side in bit 0 and the media descriptor's lowest two bits in bits 6 and
;;   7, B = the number of sectors left
;; Out: carry = set on an error, A = the error's code
.proc WriteSector
    LD E,TRIES
    Try:
    CALL WaitForController
    LD A,COMMAND_WRITE
    BIT 6,D                             ; two sides?
    JR Z,Start
    OR COMMAND_CHECK_SIDE
    BIT 0,D
    JR Z,Start
    OR COMMAND_SIDE
    Start:
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the command ends, a return in the loop goes to <WriteSector::Ended>.
    Moved1:
    LD DE,Ended
    PUSH DE
    Moved2:
    LD BC,DiskRequest
    Moved3:
    LD [DiskStatus],A
    NextByte:
    LD A,[BC]
    ADD A,A
    RET P                               ; the command has ended
    JR C,NextByte                       ; no byte is asked for yet
    LD A,[HL]
    Moved4:
    LD [DiskData],A
    INC HL
    JR NextByte
    Ended:
    POP BC
    POP DE
    POP HL
    Moved5:
    LD A,[DiskStatus]
    AND STATUS_WRITE_ERRORS
    Moved6:
    CALL WaitAfterWrite
    JR NZ,Failed
    BIT 7,H                             ; always so in the ROM
    JR NZ,Done
    DEC B
    JR Z,Done
    Moved7:
    CALL GoToNextSector
    Moved8:
    JP Bios::CheckRam
    Failed:
    BIT 6,A                             ; write protected?
    JR NZ,Protected
    PUSH AF
    Moved9:
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,Try
    SCF
    LD E,A
    BIT 7,E
    LD A,ERROR_NOT_READY
    JR NZ,Done
    ;; Makes an error's code from the controller's status in E.
    JudgeWrite:
    BIT 5,E                             ; a fault
    LD A,ERROR_WRITE
    JR NZ,Done
    BIT 4,E                             ; record not found
    LD A,ERROR_NO_SECTOR
    JR NZ,Done
    BIT 3,E                             ; a wrong checksum
    LD A,ERROR_DATA
    JR NZ,Done
    LD A,ERROR_OTHER
    JR Done

    ; Read a sector, perhaps to tell a protected disk from none. But the jump on bit 7 is taken while the controller
    ; doesn't ask for a byte yet, so the answer comes at once.
    Protected:
    LD A,COMMAND_READ
    Moved10:
    LD [DiskStatus],A
    Moved11:
    LD HL,DiskRequest
    LD DE,0
    Look:
    LD A,[HL]
    RLCA
    JR C,IsProtected
    RLCA
    JR NC,IsProtected
    DEC DE
    LD A,E
    OR D
    JR NZ,Look
    LD A,ERROR_NOT_READY
    SCF
    JR Done
    IsProtected:
    XOR A                               ; <ERROR_PROTECTED>
    SCF
    Done:
    RET

    ; In RAM a jump to <TransferInRam::Done> takes the place of the return and these two bytes.
    .res 2, $00
.endproc

;; Compares sectors with memory. It takes what <DriverTransfer> takes.
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc VerifySectors
    CALL Prepare
    RET C
    CALL HookStopInterrupts
    DI
    NextSector:
    BIT 7,H
    JR NZ,High

    ; A copy of the routine in RAM does the sectors below $8000.
    CALL MakeRamCompare
    LD E,COMPARE
    CALL RunInRam
    RET C
    INC B
    DEC B
    RET Z
    CALL HookStopInterrupts
    DI

    ; One sector may cross $8000. It is compared in the buffer.
    BIT 7,H
    JR NZ,High
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,[SectorBuffer]
    LD BC,SECTOR_SIZE
    CALL CopyWithRam
    POP BC
    POP DE
    LD HL,[SectorBuffer]
    LD E,COMPARE
    CALL ReadSector
    POP HL
    RET C
    JR Compared
    High:
    LD E,COMPARE
    CALL ReadSector
    RET C
    Compared:
    DEC B
    RET Z
    CALL GoToNextSector
    JR NextSector
.endproc

;; Reads sectors for <DriverTransfer>.
.proc TransferIn
    CALL ReadSectors
    JP DriverTransfer::Finish
.endproc

;; Reads sectors. It takes what <DriverTransfer> takes.
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
.proc ReadSectors
    CALL Prepare
    RET C
    ;; Reads them once the drive is ready, with C and D as from <Prepare>.
    Prepared:
    CALL HookStopInterrupts
    DI
    NextSector:
    BIT 7,H
    JR NZ,High

    ; A copy of the routine in RAM reads the sectors below $8000.
    CALL MakeRamRead
    LD E,TRIES
    CALL RunInRam
    RET C
    INC B
    DEC B
    RET Z
    CALL HookStopInterrupts
    DI

    ; One sector may cross $8000. It goes through the buffer.
    BIT 7,H
    JR NZ,High
    PUSH HL
    LD HL,[SectorBuffer]
    LD E,TRIES
    CALL ReadSector
    POP HL
    RET C
    PUSH HL
    PUSH DE
    PUSH BC
    EX DE,HL
    LD HL,[SectorBuffer]
    LD BC,SECTOR_SIZE
    CALL CopyWithRam
    POP BC
    POP DE
    POP HL
    AND A
    JR HaveSector
    High:
    LD E,TRIES
    CALL ReadSector
    RET C
    HaveSector:
    DEC B
    RET Z
    CALL GoToNextSector
    JR NextSector
.endproc

;; Reads one sector with a few tries, or compares it once. The copy in RAM goes on with the next sectors, as long as
;; they end below $8000.
;;
;; In the ROM, which reads one sector at a time, BC, D and HL stay. The copy counts them on.
;; In: HL = the address, C = the track, D = the side in bit 0 and the media descriptor's lowest two bits in bits 6 and
;;   7, B = the number of sectors left, E = <TRIES> to read or <COMPARE> to compare
;; Out: carry = set on an error, A = the error's code
.proc ReadSector
    CALL WaitForController
    LD A,COMMAND_READ
    BIT 6,D                             ; two sides?
    JR Z,Start
    OR COMMAND_CHECK_SIDE
    BIT 0,D
    JR Z,Start
    OR COMMAND_SIDE
    Start:
    PUSH HL
    PUSH DE
    PUSH BC

    ; When the command ends, a return in the loops goes to <ReadSector::Ended>.
    Moved1:
    LD BC,Ended
    PUSH BC
    Moved2:
    LD BC,DiskRequest
    BIT 7,E
    ;; In RAM, to compare, this jump goes to the next instruction, and what <ReadSector::StoreByte> does is replaced.
    Choose:
    JR NZ,Compare
    Moved3:
    LD [DiskStatus],A
    LD DE,FIRST_BYTE_LOOKS
    WaitFirst:
    LD A,[BC]
    ADD A,A
    JR NC,TakeByte
    RET P
    DEC E
    JR NZ,WaitFirst
    LD A,[BC]
    ADD A,A
    JR NC,TakeByte
    RET P
    DEC D
    JR NZ,WaitFirst
    LD A,ERROR_NOT_READY
    POP BC
    POP BC
    POP DE
    POP HL
    SCF
    Moved4:
    JP Done
    NextByte:
    LD A,[BC]
    ADD A,A
    RET P                               ; the command has ended
    JR C,NextByte
    TakeByte:
    LD A,[DiskData]
    StoreByte:
    LD [HL],A
    INC HL
    JR NextByte

    ; Room for the longer <ReadSector::CompareByte>.
    .res 4, $00
    Ended:
    POP BC
    POP DE
    POP HL
    Moved5:
    LD A,[DiskStatus]
    AND STATUS_READ_ERRORS
    JR NZ,Failed
    BIT 7,H                             ; always so in the ROM
    JR NZ,Done
    DEC B
    JR Z,Done
    Moved6:
    CALL GoToNextSector
    Moved7:
    JP Bios::CheckRam
    Failed:
    BIT 7,E                             ; no second try to compare
    JR NZ,GiveUp
    PUSH AF
    Moved8:
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,ReadSector
    GiveUp:
    SCF
    LD E,A
    BIT 7,E                             ; not ready
    LD A,ERROR_NOT_READY
    JR NZ,Done
    BIT 4,E                             ; record not found
    LD A,ERROR_NO_SECTOR
    JR NZ,Done
    BIT 3,E                             ; a wrong checksum
    LD A,ERROR_DATA
    JR NZ,Done
    LD A,ERROR_OTHER
    Done:
    RET

    ; In RAM a jump to <TransferInRam::Done> takes the place of the return and these two bytes.
    .res 2, $00
    Compare:
    LD [DiskStatus],A
    LD DE,FIRST_BYTE_LOOKS
    WaitToCompare:
    LD A,[BC]
    ADD A,A
    JR NC,FirstToCompare
    RET P
    DEC E
    JR NZ,WaitToCompare
    LD A,[BC]
    ADD A,A
    JR NC,FirstToCompare
    RET P
    DEC D
    JR NZ,WaitToCompare
    LD A,ERROR_NOT_READY
    DropCompare:
    POP BC
    POP BC
    POP DE
    POP HL
    SCF
    JP Done
    NextToCompare:
    LD A,[BC]
    ADD A,A
    RET P
    JR C,NextToCompare
    FirstToCompare:
    LD A,[DiskData]
    CompareByte:
    CP [HL]
    INC HL
    JR Z,NextToCompare
    LD A,ERROR_WRITE
    JR DropCompare
.endproc

;; Gets a drive ready for a transfer: the disk, the motor, the side, and the head on the track.
;; In: A = the drive, C = the media descriptor, DE = the first sector
;; Out: IX = the <DriverWork>, C = the track, D = the side in bit 0 and the media descriptor's lowest two bits in bits 6
;;   and 7, carry = set on an error, A = the error's code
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
    CP MEDIA_ONE_SIDE
    JR C,BadMedia
    CP MEDIA_ONE_SIDE + 4
    JR C,GoodMedia
    BadMedia:
    POP AF
    JR Bad
    GoodMedia:
    EX [SP],HL
    PUSH HL
    PUSH BC
    CALL WaitForController

    ; The sector's number over the sectors in a track gives the track, and leaves the sector.
    BIT 1,C                             ; 8 sectors in a track?
    LD C,E
    LD B,D
    LD DE,TRACK_SECTORS - 1
    JR NZ,Split
    INC E
    Split:
    CALL Divide
    LD A,L
    INC A
    LD [DiskSector],A
    LD L,C
    POP BC
    POP AF
    LD H,A
    XOR A

    ; With two sides, an odd track is on the second one.
    BIT 0,C
    JR Z,HaveSide
    SRL L
    JR NC,HaveSide
    INC A
    HaveSide:
    LD [DiskSide],A
    LD D,A

    ; One real drive is always drive A.
    LD A,[IX+DriverWork::DRIVES]
    DEC A
    JR Z,HaveDrive
    LD A,H
    HaveDrive:
    OR DRIVES_A_ON
    PUSH AF
    LD A,C
    RRCA
    RRCA
    AND $C0
    OR D
    LD D,A
    LD C,L
    LD A,[IX+DriverWork::DRIVES]
    DEC A
    JR Z,OneDrive

    ; The controller has one track register: change it with the drive.
    LD A,[IX+DriverWork::DRIVE]
    CP H
    JR Z,Start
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
    JR Start

    ; One drive for two: is its disk in?
    OneDrive:
    LD A,[IX+DriverWork::DISK]
    CP H
    LD [IX+DriverWork::DISK],H
    JR Z,Start
    PUSH IX
    PUSH DE
    PUSH BC
    CALL DriverStopMotors::AtOnce
    CALL AskForDisk
    POP BC
    POP DE
    POP IX
    Start:
    POP AF
    PUSH BC
    PUSH AF
    DI

    ; Remember in B whether the drive wasn't ready, in bit 7, and whether the motors ran, in bit 0.
    LD A,[DiskStatus]
    AND STATUS_NOT_READY
    LD B,A
    XOR A
    CP [IX+DriverWork::MOTOR_TICKS]
    RLA
    OR B
    LD B,A
    POP AF
    LD [DiskDrives],A
    LD [IX+DriverWork::MOTOR_TICKS],$FF
    EI
    LD A,[DiskTrack]
    CP C
    CALL NZ,SeekAgain::Seek

    ; If the motors had stopped, wait a second for the drive to be ready, or a whole second if it said so all along.
    BIT 0,B
    JR NZ,WasRunning
    BIT 7,B
    JR Z,WaitSecond
    LD B,100
    JR LookReady
    WasRunning:
    LD B,1
    JR LookReady
    Again:
    CALL WaitTenMilliseconds
    LookReady:
    LD A,[DiskStatus]
    RLA
    JR NC,Finish
    DJNZ Again
    LD A,ERROR_NOT_READY
    JR Finish
    WaitSecond:
    LD B,100
    Pause:
    CALL WaitTenMilliseconds
    DJNZ Pause
    Finish:
    POP BC
    POP HL
    RET
.endproc

;; Waits for about 10 ms.
;; Keeps: BC, DE, HL
.proc WaitTenMilliseconds
    PUSH HL
    LD HL,1190
    Loop:
    DEC HL
    LD A,H
    OR L
    JR NZ,Loop
    POP HL
    RET
.endproc

;; Goes on to the next sector: its place on the disk and in memory.
;;
;; The copy of the driver in RAM has everything from here to <StepFive>.
;; In: HL = the address, C = the track, D = as from <Prepare>
;; Out: HL = the next address, C and D = its track and side
;; Keeps: B, E
.proc GoToNextSector
    CALL WaitForController
    INC H
    INC H
    Moved1:
    LD A,[DiskSector]
    INC A
    Moved2:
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
    Moved3:
    LD [DiskSector],A
    BIT 6,D                             ; two sides?
    JR Z,NextCylinder
    BIT 0,D
    JR NZ,NextCylinder
    SET 0,D
    Moved4:
    LD [DiskSide],A
    JR Settle
    NextCylinder:
    RES 0,D
    XOR A
    Moved5:
    LD [DiskSide],A
    INC C
    ;; Goes a track further in.
    StepIn:
    CALL WaitForController
    LD A,COMMAND_STEP_IN
    Moved6:
    LD [DiskStatus],A
    Settle:
    JR WaitAfterStep
.endproc

;; Goes to track 0 and back before every second try.
;; In: E = the tries left and the one that failed, C = the track
;; Keeps: BC, DE, HL
.proc SeekAgain
    BIT 0,E
    RET NZ
    Moved1:
    CALL Recalibrate
    ;; Goes to the track C.
    Seek:
    CALL WaitForController
    LD A,C
    OR A
    JR Z,Recalibrate::Restore
    Moved2:
    LD [DiskData],A
    EX [SP],HL
    EX [SP],HL
    LD A,COMMAND_SEEK
    Moved3:
    LD [DiskStatus],A
    JR Recalibrate::WaitEnd
.endproc

;; Waits until the controller has ended its command.
;; Keeps: BC, DE, HL
.proc WaitForController
    LD A,[DiskStatus]
    RRA
    JR C,WaitForController
    RET
.endproc

;; Waits for a little more than a millisecond, until the disk has passed the end of the sector.
;; Keeps: AF, BC, DE, HL
.proc WaitAfterWrite
    PUSH HL
    LD HL,143
    JR Recalibrate::Wait
.endproc

;; Waits for about 18 ms, until the head is still.
;; Keeps: AF, BC, DE, HL
.proc WaitAfterStep
    PUSH HL
    LD HL,2142
    JR Recalibrate::Wait
.endproc

;; Goes to track 0. If the head should be there already it goes five tracks in first.
;; Keeps: BC, DE, HL
.proc Recalibrate
    LD A,[DiskTrack]
    OR A
    Moved1:
    CALL Z,StepFive
    ;; Goes to track 0.
    Restore:
    CALL WaitForController
    LD A,COMMAND_RESTORE
    Moved2:
    LD [DiskStatus],A
    WaitEnd:
    EX [SP],HL
    EX [SP],HL
    Moved3:
    CALL WaitForController
    PUSH HL
    LD HL,1666                          ; about 14 ms
    ;; Waits, for HL times 30 cycles, and takes HL from the stack.
    Wait:
    PUSH AF
    Loop:
    DEC HL
    LD A,H
    OR L
    JR NZ,Loop
    POP AF
    POP HL
    RET
.endproc

;; Goes five tracks in.
;; Keeps: BC, DE, HL
.proc StepFive
    PUSH BC
    LD B,5
    Loop:
    CALL GoToNextSector::StepIn
    DJNZ Loop
    POP BC
    RET
.endproc

;; Starts the controller, with the motors off.
;; Keeps: BC, DE, HL
;; Also: INIHRD (MSXTDB)
.proc DriverStart
    CALL EndCommand
    JR DriverStopMotors::Off
.endproc

;; Stops the drives' motors.
.proc DriverStopMotors
    CALL GetDriverWork
    ;; Stops them, with IX = the <DriverWork>.
    AtOnce:
    LD [IX+DriverWork::MOTOR_TICKS],0
    Off:
    LD A,DRIVES_OFF
    LD [DiskDrives],A
    RET
.endproc

;; Ends the controller's command, and clears what it asks for.
;; Keeps: BC, DE, HL
.proc EndCommand
    LD A,COMMAND_STOP
    LD [DiskStatus],A
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    LD A,[DiskData]
    LD A,[DiskStatus]
    RET
.endproc

;; Counts the drives, and moves their heads to track 0.
;; In: zero = set to count only one, clear to let a single drive take the place of two
;; Out: L = the number of drives
;; Keeps: AF, BC, DE
;; Also: DRIVES (MSXTDB)
.proc DriverCountDrives
    PUSH BC
    PUSH DE
    PUSH AF
    CALL GetDriverWork
    POP AF
    PUSH AF
    JR Z,OneDrive

    ; Is there a drive B that finds track 0?
    LD A,DRIVES_B_ON
    LD [DiskDrives],A
    RES 5,D                             ; nothing uses this bit
    CALL StepFive
    CALL Recalibrate::Restore
    LD HL,30410
    LookTrack:
    LD A,[DiskStatus]
    AND STATUS_TRACK_0
    JR NZ,TwoDrives
    DEC HL
    LD A,H
    OR L
    JR NZ,LookTrack
    OneDrive:
    LD L,1
    JR HomeDriveA
    TwoDrives:
    LD L,2
    CALL HomeDrive
    CALL WaitAfterStep
    HomeDriveA:
    LD A,DRIVES_A_ON
    LD [DiskDrives],A
    RES 5,D
    CALL StepFive
    CALL Recalibrate::Restore
    CALL HomeDrive
    LD [IX+DriverWork::DRIVES],L
    CALL WaitAfterStep
    CALL DriverStopMotors::Off
    POP AF
    JR Z,Finish
    LD L,2
    Finish:
    POP DE
    POP BC
    RET
.endproc

;; Moves the head to track 0, twice.
;; Keeps: BC, DE, HL
.proc HomeDrive
    PUSH DE
    RES 5,D
    CALL Recalibrate
    CALL Recalibrate
    POP DE
    RET
.endproc

;; Sets the driver's memory up, and the interrupt that counts its ticks.
;; Also: INIENV (MSXTDB)
.proc DriverInitialize
    CALL GetDriverWork
    LD B,DriverWork::DRIVES
    XOR A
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
    JR Z,Off
    CP $FF                              ; a transfer is going on
    JR Z,DriveA
    DEC A
    LD [HL],A
    JR NZ,DriveA
    Off:
    CALL DriverStopMotors::Off
    DriveA:
    INC HL
    LD A,[HL]
    AND A
    JR Z,DriveB
    DEC [HL]
    DriveB:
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
    PUSH AF
    CALL DriverTransfer
    JR C,DropDrive
    POP AF
    LD HL,[SectorBuffer]
    LD B,[HL]
    POP HL
    PUSH BC
    CALL DriverMakeTable
    LD A,ERROR_WRITE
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
    DropDrive:
    POP DE
    Failed:
    POP DE
    POP DE
    RET
.endproc

;; Fills in the parameters of a disk from its media descriptor.
;; In: B = the media descriptor, HL = the <DriveTable>
;; Out: carry = set for a descriptor that the driver doesn't have, or else the 18 bytes from HL+1 are set
.proc DriverMakeTable
    EX DE,HL
    INC DE                              ; leaves the drive
    LD A,B
    SUB MEDIA_ONE_SIDE
    RET C
    CP 4
    JR NC,Unknown

    ; Each kind has 18 bytes in <DriverTables>.
    RLCA
    LD C,A
    LD B,0
    LD L,A
    LD H,B
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    LD BC,DriverTables
    ADD HL,BC
    LD BC,$0012
    LDIR
    RET
    Unknown:
    LD A,ERROR_WRITE
    SCF
    RET
.endproc

;; The formats that <DriverFormat> knows, ending with a 0.
FormatKinds:
    .byte 13, 10, "1 - Single sided, 80 tracks"
    .byte 13, 10, "2 - Double sided, 80 tracks"
    .byte 13, 10, 0

;; Gives the text of the formats to choose from.
;; Out: HL = <FormatKinds>
.proc DriverMenu
    LD HL,FormatKinds
    RET
.endproc

;; Formats a disk, and writes a boot sector, two empty FATs and an empty directory.
;; In: A = the format, 1 or 2, D = the drive, BC = the bytes of memory, HL = its address
;; Out: carry = set on an error, A = the error's code
.proc DriverFormat
    PUSH HL
    LD HL,$10000 - FORMAT_BYTES
    ADD HL,BC
    POP HL
    JR C,EnoughMemory
    SCF
    LD A,ERROR_MEMORY
    RET
    DropBad:
    POP HL
    Bad:
    SCF
    LD A,ERROR_PARAMETER
    RET
    DropThree:
    POP DE
    POP BC
    POP HL
    JP DriverTransfer::Stop
    DropOne:
    POP BC
    Failed:
    JP DriverTransfer::Stop
    EnoughMemory:
    PUSH AF
    PUSH HL
    CALL GetDriverWork
    POP HL
    POP AF
    OR A
    JR Z,Bad
    CP 3
    JR NC,Bad

    ; From here on B counts the tracks and C is the media descriptor, but with the side in bit 7.
    DEC A
    JR Z,OneSide
    LD BC,TRACKS << 8 | MEDIA_TWO_SIDES
    JR HaveFormat
    OneSide:
    LD BC,TRACKS << 8 | MEDIA_ONE_SIDE
    HaveFormat:
    PUSH HL
    BIT 0,C
    JR Z,FormatTracks

    ; For two sides, format both sides of track 0 first and read its first sector. A drive with one head has the second
    ; side's sectors there, and can't do this format.
    PUSH BC
    PUSH DE
    LD A,D
    LD DE,0
    PUSH BC
    CALL Prepare
    POP BC
    JR C,DropThree
    RES 7,C
    CALL MakeTrack
    CALL WriteTrack
    JR C,DropThree
    POP DE
    PUSH DE
    SET 7,C
    LD A,D
    LD DE,TRACK_SECTORS
    PUSH BC
    CALL Prepare
    POP BC
    JR C,DropThree
    CALL MakeTrack
    CALL WriteTrack
    JR C,DropThree
    CALL EndCommand
    LD HL,[SectorBuffer]
    LD BC,1 << 8 | MEDIA_TWO_SIDES
    POP DE
    LD A,D
    PUSH DE
    LD DE,0
    OR A                                ; carry clear, to read
    CALL DriverTransfer
    POP DE
    POP BC
    JP C,DropBad
    FormatTracks:
    POP HL
    PUSH BC
    LD A,D
    PUSH DE
    LD DE,0
    CALL Prepare
    POP DE
    POP BC
    JP C,Failed
    LD A,D
    CALL MakeTrackEnd
    PUSH AF
    LD D,A
    NextTrack:
    RES 7,C
    CALL MakeTrack
    CALL WriteTrack
    JP C,DropOne
    BIT 0,C
    JR Z,StepIn
    CALL MakeTrack
    SET 7,C
    CALL MakeTrack::SetSide
    CALL WriteTrack
    JP C,DropOne
    StepIn:
    RES 5,D                             ; nothing uses this bit
    CALL GoToNextSector::StepIn
    DJNZ NextTrack
    CALL Recalibrate
    SET 7,C                             ; the media descriptor again
    POP AF
    JP WriteSystem
.endproc

;; Selects a side.
;; In: C = the side in bit 7
;; Keeps: BC, DE, HL
.proc SelectSide
    LD A,C
    RLCA
    AND 1
    LD [DiskSide],A
    RET
.endproc

;; Makes the image of a track in memory, all but the gap at its end, as the controller wants it.
;; In: HL = the memory, C = the side in bit 7, with the head on the track
;; Keeps: BC, DE, HL
.proc MakeTrack
    PUSH BC
    PUSH DE
    PUSH HL
    EX DE,HL
    LD HL,TrackStart
    CALL PutRuns
    LD B,TRACK_SECTORS
    NextSector:
    PUSH BC
    LD HL,SectorImage
    CALL PutRuns
    POP BC
    DJNZ NextSector

    ; Put the track in each sector's mark.
    POP HL
    PUSH HL
    LD BC,FIRST_MARK
    ADD HL,BC
    LD DE,SECTOR_IMAGE_BYTES
    LD B,TRACK_SECTORS
    LD A,[DiskTrack]
    PutTrack:
    LD [HL],A
    ADD HL,DE
    DJNZ PutTrack

    ; Put the sectors' numbers there.
    LD BC,FIRST_MARK + 2
    POP HL
    PUSH HL
    ADD HL,BC
    PUSH HL
    POP IY
    LD HL,SectorOrder
    LD B,TRACK_SECTORS
    PutSector:
    LD A,[HL]
    LD [IY],A
    ADD IY,DE
    INC HL
    DJNZ PutSector

    ; Put the side there.
    POP HL
    POP DE
    POP BC
    ;; Changes only the side in the image.
    SetSide:
    PUSH BC
    PUSH DE
    PUSH HL
    LD DE,FIRST_MARK + 1
    ADD HL,DE
    LD DE,SECTOR_IMAGE_BYTES
    LD B,TRACK_SECTORS
    LD A,C
    RLCA
    AND 1
    PutSide:
    LD [HL],A
    ADD HL,DE
    DJNZ PutSide
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; The sectors' numbers, in the order they have on a track.
SectorOrder:
    .byte 1, 2, 3, 4, 5, 6, 7, 8, 9

;; Makes the end of the track's image: a long gap.
;; In: HL = the memory
;; Keeps: A, BC, HL
.proc MakeTrackEnd
    PUSH HL
    PUSH BC
    LD DE,TRACK_START_BYTES + TRACK_SECTORS * SECTOR_IMAGE_BYTES
    ADD HL,DE
    LD D,H
    LD E,L
    INC DE
    LD [HL],$4E
    LD BC,TRACK_END_BYTES - 1
    LDIR
    POP BC
    POP HL
    RET
.endproc

;; Writes the boot sector, the FATs and the directory.
;; In: A = the drive, C = the media descriptor
;; Out: carry = set on an error, A = the error's code
.proc WriteSystem
    CALL ClearSector
    PUSH BC
    LD HL,BootSectorStart
    LD DE,[SectorBuffer]
    LD BC,BOOT_SECTOR_BYTES
    LDIR
    POP BC
    CALL SetTwoSides

    ; Write the boot sector. H is the drive from here on.
    PUSH BC
    LD B,1
    LD DE,0
    LD H,A
    PUSH HL
    LD HL,[SectorBuffer]
    SCF
    CALL DriverTransfer
    POP HL
    POP BC
    RET C

    ; Then the FATs, and the rest of the first track, which is the directory's start.
    CALL WriteFats
    RET C
    LD A,TRACK_SECTORS
    SUB E
    LD B,A
    NextSector:
    PUSH BC
    PUSH DE
    LD B,1
    LD A,H
    PUSH HL
    LD HL,[SectorBuffer]
    SCF
    CALL DriverTransfer
    POP HL
    POP DE
    INC DE
    POP BC
    RET C
    DJNZ NextSector

    ; With two sides, clear the rest of the directory too. With one side its last three sectors keep the bytes $E5 from
    ; formatting, which mark an unused entry.
    BIT 0,C
    RET Z
    LD B,5
    NextOnSide2:
    PUSH BC
    PUSH DE
    LD A,H
    PUSH HL
    LD HL,[SectorBuffer]
    LD B,1
    SCF
    CALL DriverTransfer
    POP HL
    POP DE
    INC DE
    POP BC
    RET C
    DJNZ NextOnSide2
    RET
.endproc

;; Writes two empty FATs.
;; In: H = the drive, C = the media descriptor
;; Out: carry = set on an error, A = the error's code, DE = the sector after them
;; Keeps: C, H
.proc WriteFats
    LD B,2
    LD DE,1
    CALL ClearSector
    NextFat:
    PUSH BC
    PUSH DE
    LD A,H
    PUSH HL
    LD HL,[SectorBuffer]

    ; A FAT starts with the media descriptor and two bytes of $FF.
    LD [HL],C
    INC HL
    LD [HL],$FF
    INC HL
    LD [HL],$FF
    LD B,1
    DEC HL
    DEC HL
    SCF
    CALL DriverTransfer
    POP HL
    CALL ClearSector
    POP DE
    INC DE
    POP BC
    RET C

    ; The rest is zeros: one more sector, or two with two sides.
    PUSH BC
    LD B,1
    BIT 0,C
    JR Z,NextSector
    INC B
    NextSector:
    PUSH BC
    LD B,1
    PUSH DE
    LD A,H
    PUSH HL
    LD HL,[SectorBuffer]
    SCF
    CALL DriverTransfer
    POP HL
    POP DE
    INC DE
    POP BC
    JR C,Failed
    DJNZ NextSector
    POP BC
    DJNZ NextFat
    RET
    Failed:
    POP BC
    RET
.endproc

;; Fills the <SectorBuffer> with zeros.
;; Keeps: A, carry, BC, DE, HL
.proc ClearSector
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[SectorBuffer]
    LD D,H
    LD E,L
    INC DE
    LD BC,SECTOR_SIZE - 1
    LD [HL],0
    LDIR
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Writes runs of bytes from a table.
;; In: HL = the table, pairs of a byte and its count, where 0 is 256, ending with $FF, DE = the memory
;; Out: DE = past the bytes
.proc PutRuns
    LD A,[HL]
    INC HL
    CP $FF
    RET Z
    LD B,[HL]
    INC HL
    Put:
    LD [DE],A
    INC DE
    DJNZ Put
    JR PutRuns
.endproc

;; Changes the boot sector's parameters in the <SectorBuffer> for two sides.
;; In: C = the media descriptor
;; Keeps: A, BC
.proc SetTwoSides
    BIT 0,C
    RET Z
    PUSH BC
    LD DE,TwoSidesParameters
    LD HL,[SectorBuffer]
    LD BC,$000D                         ; where they start
    ADD HL,BC
    EX DE,HL
    LD BC,TWO_SIDES_BYTES
    LDIR
    POP BC
    RET
.endproc

;; The boot sector's parameters for two sides: sectors in a cluster, sectors before the first FAT, number of FATs,
;; directory entries, sectors, media descriptor, sectors of a FAT, sectors in a track, sides, and hidden sectors.
TwoSidesParameters:
    .byte 2
    .word 1
    .byte 2
    .word 112, 1440
    .byte MEDIA_TWO_SIDES
    .word 3, 9, 2
    .byte 0

;; The bytes of the <TwoSidesParameters>.
TWO_SIDES_BYTES = * - TwoSidesParameters

;; A track's start for <PutRuns>: gap, and the index mark.
;;
;; The controller turns $F5 into a mark of the format, $F6 into the mark before the index, and $F7 into a checksum.
TrackStart:
    .byte $4E, 80, $00, 12, $F6, 3, $FC, 1, $4E, 26, $FF

;; A sector for <PutRuns>: the sector's mark with track, side, sector and size, the gap, the data, and the gap after it.
SectorImage:
    .byte $00, 12, $F5, 3, $FE, 1
    .byte 0, 1, 0, 1, 1, 1, 2, 1, $F7, 1
    .byte $4E, 24, $00, 12, $F5, 3, $FB, 1
    .byte $E5, 0, $E5, 0, $F7, 1
    .byte $4E, 54, $FF

;; Writes a track from its image, with a few tries, and reads its sectors back if <VerifyWrites> isn't 0.
;;
;; The sectors go to the image's memory, which is lost.
;; In: HL = the image, C = the media descriptor with the side in bit 7, with the head on the track
;; Out: carry = set on an error, A = the error's code
.proc WriteTrack
    CALL SelectSide
    LD E,TRIES
    Try:
    PUSH BC
    PUSH DE
    PUSH HL
    CALL WaitForController
    CALL HookStopInterrupts
    DI

    ; When the command ends, a return in the loops goes to <WriteTrack::Ended>.
    LD DE,Ended
    PUSH DE
    LD BC,DiskRequest
    LD DE,FIRST_BYTE_LOOKS
    LD A,COMMAND_WRITE_TRACK
    LD [DiskStatus],A
    WaitFirst:
    LD A,[BC]
    ADD A,A
    JR NC,GiveByte
    RET P
    DEC E
    JR NZ,WaitFirst
    LD A,[BC]
    ADD A,A
    JR NC,GiveByte
    RET P
    DEC D
    JR NZ,WaitFirst
    POP BC
    LD A,ERROR_FORMAT
    SCF
    POP HL
    POP DE
    POP BC
    RET
    NextByte:
    LD A,[BC]
    ADD A,A
    RET P
    JR C,NextByte
    GiveByte:
    LD A,[HL]
    LD [DiskData],A
    INC HL
    JR NextByte
    Ended:
    POP HL
    POP DE
    POP BC
    LD A,[DiskStatus]
    AND STATUS_WRITE_ERRORS
    JR Z,Written
    BIT 6,A                             ; write protected?
    JP NZ,WriteSector::Protected

    ; The next try has the track in C, no longer the media descriptor, and so has the caller.
    PUSH AF
    LD A,[DiskTrack]
    LD C,A
    CALL SeekAgain
    POP AF
    DEC E
    JR NZ,Try
    SCF
    LD E,A
    BIT 7,E
    LD A,ERROR_FORMAT
    RET NZ
    JP WriteSector::JudgeWrite
    Written:
    LD A,[VerifyWrites]
    OR A
    RET Z
    PUSH HL
    PUSH DE
    PUSH BC

    ; Make C and D as <Prepare> does, for the track's sectors.
    LD D,0
    LD A,C
    AND 1
    RRCA
    RRCA
    OR D
    LD D,A
    CALL SelectSide
    OR D
    LD D,A
    LD B,TRACK_SECTORS
    LD A,[DiskTrack]
    LD C,A
    LD A,1
    LD [DiskSector],A
    CALL ReadSectors::Prepared
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Has the driver's own statements for `CALL`: there are none.
;; Out: carry = set, not the driver's
;; Keeps: HL
;; Also: OEMSTATEMENT (MSXTDB)
.proc DriverStatement
    SCF
    RET
.endproc

;; The bytes of <TransferInRam>.
TRANSFER_START_BYTES = MakeRamWrite - TransferInRam

;; The bytes of <WriteSector>, with the two after its last return.
WRITE_SECTOR_BYTES = VerifySectors - WriteSector

;; The bytes of <ReadSector> up to <ReadSector::Compare>.
READ_SECTOR_BYTES = ReadSector::Compare - ReadSector

;; The bytes from <GoToNextSector> to the end of <StepFive>.
SHARED_BYTES = DriverStart - GoToNextSector

; What to subtract from an address in the ROM for its place in a copy.

;; For <WriteSector>.
WRITE_IN_RAM = WriteSector - TRANSFER_START_BYTES

;; For <ReadSector>.
READ_IN_RAM = ReadSector - TRANSFER_START_BYTES

;; For the shared routines, in the copy that writes.
SHARED_BY_WRITE = GoToNextSector - TRANSFER_START_BYTES - WRITE_SECTOR_BYTES

;; For the shared routines, in the copy that reads.
SHARED_BY_READ = GoToNextSector - TRANSFER_START_BYTES - READ_SECTOR_BYTES

;; Where the copy that writes has addresses of its own: pairs of a place and the address that goes there, counted from
;; the copy's start, ending with a 0. Then the places of the controller's registers, ending with a 0.
WriteAddresses:
    .word WriteSector::Try - WRITE_IN_RAM, WaitForController - SHARED_BY_WRITE
    .word WriteSector::Moved1 - WRITE_IN_RAM, WriteSector::Ended - WRITE_IN_RAM
    .word WriteSector::Moved9 - WRITE_IN_RAM, SeekAgain - SHARED_BY_WRITE
    .word WriteSector::Moved7 - WRITE_IN_RAM, GoToNextSector - SHARED_BY_WRITE
    .word WriteSector::Moved8 - WRITE_IN_RAM, TransferInRam::NextSector - TransferInRam
    .word WriteSector::Done - WRITE_IN_RAM, TransferInRam::Done - TransferInRam
    .word WriteSector::Moved6 - WRITE_IN_RAM, WaitAfterWrite - SHARED_BY_WRITE
    .word GoToNextSector - SHARED_BY_WRITE, WaitForController - SHARED_BY_WRITE
    .word GoToNextSector::StepIn - SHARED_BY_WRITE, WaitForController - SHARED_BY_WRITE
    .word SeekAgain::Moved1 - SHARED_BY_WRITE, Recalibrate - SHARED_BY_WRITE
    .word SeekAgain::Seek - SHARED_BY_WRITE, WaitForController - SHARED_BY_WRITE
    .word Recalibrate::Restore - SHARED_BY_WRITE, WaitForController - SHARED_BY_WRITE
    .word Recalibrate::Moved1 - SHARED_BY_WRITE, StepFive - SHARED_BY_WRITE
    .word StepFive::Loop - SHARED_BY_WRITE, GoToNextSector::StepIn - SHARED_BY_WRITE
    .word Recalibrate::Moved3 - SHARED_BY_WRITE, WaitForController - SHARED_BY_WRITE
    .word 0
    .word WriteSector::Moved3 - WRITE_IN_RAM, WriteSector::Moved2 - WRITE_IN_RAM
    .word WriteSector::Moved4 - WRITE_IN_RAM, WriteSector::Moved5 - WRITE_IN_RAM
    .word WriteSector::Moved10 - WRITE_IN_RAM, WriteSector::Moved11 - WRITE_IN_RAM
    .word GoToNextSector::Moved1 - SHARED_BY_WRITE, GoToNextSector::Moved2 - SHARED_BY_WRITE
    .word GoToNextSector::Moved3 - SHARED_BY_WRITE, GoToNextSector::Moved4 - SHARED_BY_WRITE
    .word GoToNextSector::Moved5 - SHARED_BY_WRITE, GoToNextSector::Moved6 - SHARED_BY_WRITE
    .word SeekAgain::Moved2 - SHARED_BY_WRITE, SeekAgain::Moved3 - SHARED_BY_WRITE
    .word WaitForController - SHARED_BY_WRITE, Recalibrate::Moved2 - SHARED_BY_WRITE
    .word Recalibrate - SHARED_BY_WRITE, 0

;; The same for the copy that reads or compares.
ReadAddresses:
    .word ReadSector - READ_IN_RAM, WaitForController - SHARED_BY_READ
    .word ReadSector::Moved1 - READ_IN_RAM, ReadSector::Ended - READ_IN_RAM
    .word ReadSector::Moved8 - READ_IN_RAM, SeekAgain - SHARED_BY_READ
    .word ReadSector::Moved6 - READ_IN_RAM, GoToNextSector - SHARED_BY_READ
    .word ReadSector::Moved7 - READ_IN_RAM, TransferInRam::NextSector - TransferInRam
    .word ReadSector::Done - READ_IN_RAM, TransferInRam::Done - TransferInRam
    .word ReadSector::Moved4 - READ_IN_RAM, ReadSector::Done - READ_IN_RAM
    .word GoToNextSector - SHARED_BY_READ, WaitForController - SHARED_BY_READ
    .word GoToNextSector::StepIn - SHARED_BY_READ, WaitForController - SHARED_BY_READ
    .word SeekAgain::Moved1 - SHARED_BY_READ, Recalibrate - SHARED_BY_READ
    .word SeekAgain::Seek - SHARED_BY_READ, WaitForController - SHARED_BY_READ
    .word Recalibrate::Restore - SHARED_BY_READ, WaitForController - SHARED_BY_READ
    .word Recalibrate::Moved1 - SHARED_BY_READ, StepFive - SHARED_BY_READ
    .word StepFive::Loop - SHARED_BY_READ, GoToNextSector::StepIn - SHARED_BY_READ
    .word Recalibrate::Moved3 - SHARED_BY_READ, WaitForController - SHARED_BY_READ
    .word 0
    .word ReadSector::Moved2 - READ_IN_RAM, ReadSector::Moved3 - READ_IN_RAM
    .word ReadSector::TakeByte - READ_IN_RAM, ReadSector::Moved5 - READ_IN_RAM
    .word GoToNextSector::Moved1 - SHARED_BY_READ, GoToNextSector::Moved2 - SHARED_BY_READ
    .word GoToNextSector::Moved3 - SHARED_BY_READ, GoToNextSector::Moved4 - SHARED_BY_READ
    .word GoToNextSector::Moved5 - SHARED_BY_READ, GoToNextSector::Moved6 - SHARED_BY_READ
    .word SeekAgain::Moved2 - SHARED_BY_READ, SeekAgain::Moved3 - SHARED_BY_READ
    .word WaitForController - SHARED_BY_READ, Recalibrate::Moved2 - SHARED_BY_READ
    .word Recalibrate - SHARED_BY_READ, 0

;; Copies <TransferInRam> to the <SectorBuffer>.
;; Out: DE = past it
.proc CopyTransferStart
    LD DE,[SectorBuffer]
    LD HL,TransferInRam
    LD BC,TRANSFER_START_BYTES
    LDIR
    RET
.endproc

;; Goes to the copy in the <SectorBuffer>. It takes and gives what <TransferInRam> does.
.proc RunInRam
    PUSH HL
    LD HL,[SectorBuffer]
    EX [SP],HL
    RET
.endproc

;; The start of both copies in RAM: it gets the program's RAM into page 1 and the disk ROM into page 2, calls for the
;; sectors, and puts everything back.
;;
;; It ends before a sector that reaches $8000. It takes what <WriteSector> or <ReadSector> takes.
;; Out: B = the number of sectors left, HL = the address they go on from unless the disk is protected, carry = set on an
;;   error, A = the error's code
.proc TransferInRam
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPageSlot
    LD HL,[SectorBuffer]
    LD DE,TransferInRam::RomSlot + 1 - TransferInRam
    ADD HL,DE
    LD [HL],A
    LD H,$80
    CALL Bios::SelectSlot
    EI
    CALL HookStartInterrupts
    LD A,[RamSlot1]
    LD H,$40
    CALL Bios::SelectSlot
    POP BC
    POP DE
    POP HL
    CALL HookStopInterrupts
    DI

    ; Is the next sector below $8000 as a whole?
    NextSector:
    DEC HL
    LD A,H
    ADD A,2
    INC HL
    RLCA
    CCF
    JR NC,Done

    ; The routine follows. It comes back to <TransferInRam::NextSector> or <TransferInRam::Done> by its own jumps.
    LD IY,[SectorBuffer]
    PUSH DE
    LD DE,TRANSFER_START_BYTES
    ADD IY,DE
    POP DE
    JP [IY]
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
    CALL HookStartInterrupts
    RomSlot:
    LD A,0                              ; the disk ROM's slot, which the start sets
    LD H,$40
    CALL Bios::SelectSlot
    EI
    CALL HookStartInterrupts
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Puts the copy that writes sectors together in the <SectorBuffer>.
;; Keeps: BC, DE, HL
.proc MakeRamWrite
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CopyTransferStart
    LD IY,WriteAddresses
    LD HL,WriteSector
    LD BC,WRITE_SECTOR_BYTES
    LDIR
    PUSH DE
    LD DE,WriteSector::Done - WRITE_IN_RAM
    JR MakeRamRead::Relocate
.endproc

;; Puts the copy that compares sectors together in the <SectorBuffer>: the one that reads, with two changes.
;; Keeps: BC, DE, HL
.proc MakeRamCompare
    PUSH HL
    PUSH DE
    PUSH BC
    CALL MakeRamRead
    LD HL,[SectorBuffer]
    LD BC,ReadSector::StoreByte - READ_IN_RAM
    ADD HL,BC
    LD DE,ReadSector::CompareByte
    EX DE,HL
    LD BC,Prepare - ReadSector::CompareByte
    LDIR

    ; The jump for <COMPARE> goes nowhere.
    LD HL,[SectorBuffer]
    LD BC,ReadSector::Choose + 1 - READ_IN_RAM
    ADD HL,BC
    LD [HL],0
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Puts the copy that reads sectors together in the <SectorBuffer>.
;; Keeps: BC, DE, HL
.proc MakeRamRead
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CopyTransferStart
    LD IY,ReadAddresses
    LD HL,ReadSector
    LD BC,READ_SECTOR_BYTES
    LDIR
    PUSH DE
    LD DE,ReadSector::Done - READ_IN_RAM
    ;; Finishes a copy, with DE = the place of its last return, IY = its table, and the copy's end on the stack.
    Relocate:
    LD HL,[SectorBuffer]
    ADD HL,DE
    LD [HL],$C3                         ; JP nn, whose address is in the table
    POP DE

    ; The routines that both share come next.
    LD HL,GoToNextSector
    LD BC,SHARED_BYTES
    LDIR

    ; Change the addresses.
    NextAddress:
    LD E,[IY]
    LD D,[IY+1]
    LD A,D
    OR E
    JR Z,SkipWord
    LD HL,[SectorBuffer]
    ADD HL,DE
    INC HL
    PUSH HL
    LD E,[IY+2]
    LD D,[IY+3]
    LD HL,[SectorBuffer]
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC IY
    INC IY
    INC IY
    INC IY
    JR NextAddress

    ; Move the controller's registers from page 1 to page 2, by the address's high byte.
    NextRegister:
    LD E,[IY]
    LD D,[IY+1]
    LD A,D
    OR E
    JR Z,Finish
    LD HL,[SectorBuffer]
    ADD HL,DE
    INC HL
    INC HL
    LD [HL],$BF
    SkipWord:
    INC IY
    INC IY
    JR NextRegister
    Finish:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; The boot sector for one side: a jump, the maker's name, and the disk's parameters: sector size, sectors in a cluster,
;; sectors before the first FAT, number of FATs, directory entries, sectors, media descriptor, sectors of a FAT, sectors
;; in a track, sides, and hidden sectors. <SetTwoSides> changes them for two sides. The boot sector's program follows.
BootSectorStart:
    .byte $EB, $FE, $90, "NMS 8250"
    .word SECTOR_SIZE
    .byte 2
    .word 1
    .byte 2
    .word 112, 720
    .byte MEDIA_ONE_SIDE
    .word 2, 9, 1, 0

.include "BootCode.asm"

;; The bytes of the boot sector up to the end of its program.
BOOT_SECTOR_BYTES = * - BootSectorStart

    ; The version of the ROM. Nothing uses it.
    .byte 0, "v 1.08"
