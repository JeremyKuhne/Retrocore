; retrocore: style=strict
;; The boot PROM of North Star's single density disk controller, the MDS-A: 256 bytes at $E900, which an operator starts
;; at to boot the disk in drive 1. It assembles byte-identically to the PROM (NorthStarBootSourceTests).
;;
;; <Boot> reads one sector, track 0's sector 4, to <DosArea>, and goes on at <DosStart> in it: the first sector of
;; North Star's DOS, or of what a disk has in its place, which reads the rest. It does so through <Transfer>, which the
;; DOS and CP/M call too.
;;
;; <Transfer> is what the MDS-A's manual (MDSA77, "Software") calls the controller's low level function. The PROM holds
;; what all its uses share, and the reading of sectors. Writing them, and comparing them with memory, are in the DOS, at
;; <DosWrite> and <DosVerify>.
;;
;; The card has no ports. A program works it by reading memory: the address says what to do, and the byte read is the
;; card's status or a byte from the disk. Reading a byte from the disk stops the CPU until the card has one.
;;
;; The PROM times its waits for the drives by counting the starts of sectors. The drives turn 5 times a second and a
;; disk has 10 sectors to a track, so one comes every 20 milliseconds. With no drive selected, or no disk in it, the
;; card makes a start of its own about every 33.
;;
;; No listing of the PROM is known, so the names are the SDK's.

.cpu I8080

; What the PROM and the DOS share in RAM.

;; Where the DOS goes. Its first 4 bytes are the variables below, so reading the DOS's first sector sets them: track 0
;; for drive 1, <UNKNOWN_TRACK> for the others, and drive 1 selected.
DosArea = $2000

;; The track each drive's head is on, drive 1's first, or <UNKNOWN_TRACK>.
DriveTracks = DosArea

;; The drive selected, 1 to 3.
SelectedDrive = DosArea + 3

;; Where the DOS starts once its first sector is read.
DosStart = DosArea + 4

;; Where the DOS has <Transfer>'s code for comparing sectors with memory.
DosVerify = DosArea + 7

;; Where the DOS has <Transfer>'s code for writing sectors.
DosWrite = DosArea + 10

;; The top of the PROM's stack, after the DOS's first sector.
StackTop = DosArea + $0114

;; A track that no disk has, for a drive whose head may be anywhere.
UNKNOWN_TRACK = $59

; What the card does when a program reads these addresses.

;; The page of the card's commands. A read of <CardCommands> + 1, 2 or 3 selects that drive, and lowers its head.
CardCommands = $EB00

;; Ends a step's pulse, on which the head moves.
StepOff = CardCommands + $08

;; Starts a step's pulse.
StepOn = CardCommands + $09

;; Gives the first status byte: <SECTOR_FLAG>, <MOTORS_ON>, <BODY> and <TRACK_ZERO>.
Status = CardCommands + $10

;; Clears <SECTOR_FLAG>.
ClearSectorFlag = CardCommands + $14

;; Makes the next steps go out, towards track 0.
DirectionOut = CardCommands + $1C

;; Makes the next steps go in.
DirectionIn = CardCommands + $1D

;; Gives the second status byte, with the sector under the head in <SECTOR_MASK>.
SectorStatus = CardCommands + $30

;; Gives the next byte from the disk, and stops the CPU until there is one.
DiskData = CardCommands + $50

;; Gives the first status byte as <Status> does, and keeps the motors on for another 16 turns or so, starting them if
;; they are off. The status is from before that.
MotorStatus = CardCommands + $90

;; <Status>: a sector has begun since <ClearSectorFlag>.
SECTOR_FLAG = $80

;; <Status>: the motors are on.
MOTORS_ON = $10

;; <Status>: the card has found the sector's sync character, and its bytes follow.
BODY = $04

;; <Status>: the head is on track 0.
TRACK_ZERO = $01

;; <SectorStatus>: the sector's number, 0 to 9.
SECTOR_MASK = $0F

; What Transfer is asked for, and its errors.

;; <Transfer> writes sectors.
COMMAND_WRITE = 0

;; <Transfer> reads sectors. The next command, 2, compares them with memory.
COMMAND_READ = 1

;; <Transfer>: the sector's sync character did not come.
ERROR_NO_SYNC = 1

;; <Transfer>: the sector's check character is wrong.
ERROR_CHECK = 2

;; The drive the PROM boots.
BOOT_DRIVE = 1

;; The sector of track 0 that the DOS starts in.
BOOT_SECTOR = 4

;; How many times <Boot> tries.
TRIES = 10

;; How many times <Transfer> looks for a sector's sync character: for about 3 milliseconds at 2 MHz.
SYNC_TRIES = 140

;; The starts of sectors to wait for as the motors come up to speed, which the manual says takes a second. No drive is
;; selected yet, so these are the card's own, and take about 1.6 seconds.
MOTOR_SECTORS = 50

;; The starts of sectors to wait for after a drive is selected: up to 260 milliseconds.
SELECT_SECTORS = 13

;; The starts of sectors to wait for after a step: up to 40 milliseconds.
STEP_SECTORS = 2

.org $E900

;; Boots the disk in drive 1. After <TRIES> failures it stops in a loop.
.proc Boot
    lxi sp,StackTop
    mvi b,TRIES

    ;; Tries to read the sector, with B tries left.
    TryAgain:
    push b
    mvi a,UNKNOWN_TRACK
    sta DriveTracks + BOOT_DRIVE - 1
    sta SelectedDrive
    lxi b,BOOT_DRIVE
    mov a,c
    mvi d,BOOT_SECTOR
    .assert BOOT_DRIVE = COMMAND_READ, "C is both the drive and, for E, the command."
    mov e,c
    lxi h,DosArea
    call Transfer
    jmp Finish
.endproc

;; Reads, writes or compares sectors of 256 bytes, all on one track.
;;
;; The DOS and CP/M for this controller call it here, at $E91E. A command of 0 goes to <DosWrite> and one of 2 to
;; <DosVerify>, with B the first sector's number, HL the address and the count of sectors on the stack.
;; In: A = how many sectors, B = the track, C = the drive, D = the first sector, E = <COMMAND_WRITE>, <COMMAND_READ> or
;;     2 to compare, HL = the address in memory
;; Out: zero = set if all went well, A = <ERROR_NO_SYNC> or <ERROR_CHECK> when reading didn't, HL = the address after
;;      the last byte read
.proc Transfer
    push psw
    push h
    push d
    push b
    mvi b,>CardCommands
    call StartDrive

    ; HL = the drive's entry in DriveTracks: DAD adds the B that StartDrive needs, so the base leaves it out.
    lxi h,(DriveTracks - 1 - CardCommands) & $FFFF
    dad b

    ; A drive whose track isn't known goes to track 0 first; A is 0 when it isn't.
    mov a,m
    xri UNKNOWN_TRACK
    push h
    cz Seek
    pop h

    ; The track, which was in B.
    pop psw
    call Seek

    ; B = the first sector, C = the command.
    pop b

    ;; Waits for the first sector.
    NextSector:
    call WaitForSector
    lda SectorStatus
    ani SECTOR_MASK
    cmp b
    jnz NextSector

    pop h
    dcr c
    jm DosWrite
    jnz DosVerify

    ;; Reads a sector to HL, after looking for its sync character.
    ReadSector:
    mvi b,SYNC_TRIES
    lxi d,DiskData
    mvi c,0

    ;; Looks for the sync character once more.
    WaitForSync:
    lda Status
    ani BODY
    jnz ReadBody
    dcr b
    jnz WaitForSync
    mvi a,ERROR_NO_SYNC
    jmp TransferFailed
.endproc

;; Moves a drive's head to a track.
;;
;; A step that ends on track 0 is the last, however many were left. That is how a head that may be anywhere is brought
;; there: from <UNKNOWN_TRACK> to 0 is more steps than a disk has tracks.
;; In: A = the track, HL = the drive's entry in <DriveTracks>
.proc Seek
    ; A = how far in the track is, and the entry has the track from here on.
    mov d,a
    sub m
    mov m,d
    rz
    lxi h,DirectionIn
    mov c,a
    jp SetDirection

    ; Out, unless the head is on track 0 already.
    cma
    inr a
    mov c,a
    lda Status
    ani TRACK_ZERO
    rnz
    lxi h,DirectionOut

    ;; Sets the direction, which reading HL does.
    SetDirection:
    mov a,m

    ;; Moves a track, with C left. The two XTHLs only make the pulse longer: the manual asks for 10 microseconds.
    Step:
    lda StepOn
    xthl
    xthl
    lda StepOff
    mvi d,STEP_SECTORS
    call WaitForSectors

    ; On track 0 this step was the last.
    lda Status
    ani TRACK_ZERO
    jz NotTrackZero
    mvi c,1

    ;; Counts the step.
    NotTrackZero:
    dcr c
    jnz Step
    ret
.endproc

;; Ends a try of <Boot>'s: starts the DOS if zero is set, and tries again if it isn't.
.proc Finish
    pop b
    jz DosStart
    dcr b
    jnz Boot::TryAgain

    ;; Stops, for the operator to see that the disk doesn't boot.
    GiveUp:
    jmp GiveUp
.endproc

    ; Not used.
    .res 8

;; Ends <Transfer> with an error: drops the count of sectors, and clears zero.
;; In: A = the error, not 0
;; Out: zero = clear
;; Keeps: A, D, E, H, L
.proc TransferFailed
    pop b
    ora a
    ret
.endproc

;; Reads a sector's 256 bytes and its check character, once the sync character is found. It is the rest of
;; <Transfer::ReadSector>.
;; In: C = 0, for 256 bytes, DE = <DiskData>, HL = the address in memory
.proc ReadBody
    ; B = the check character so far: each byte is exclusive ORed with it, and the result rotated left.
    mov b,c

    ;; Reads a byte.
    NextByte:
    ldax d
    mov m,a
    xra b
    rlc
    mov b,a
    inx h
    dcr c
    jnz NextByte

    ldax d
    xra b
    jz SectorRead

    ; The first of these has no use.
    mov a,b
    mvi a,ERROR_CHECK
    jmp TransferFailed

    ;; Returns after the last sector, with zero set, or goes on with the next, which follows on the disk.
    SectorRead:
    pop psw
    dcr a
    rz
    push psw
    call WaitForSector
    jmp Transfer::ReadSector
.endproc

;; Waits for the start of the next sector.
;; Out: D = 0
;; Keeps: B, C, E, H, L
.proc WaitForSector
    mvi d,1
    ; Falls into WaitForSectors.
.endproc

;; Waits for the starts of D sectors, keeping the motors on.
;; In: D = how many
;; Out: D = 0
;; Keeps: B, C, E, H, L
.proc WaitForSectors
    lda ClearSectorFlag

    ;; Waits for one.
    Wait:
    lda MotorStatus
    ani SECTOR_FLAG
    jz Wait
    dcr d
    rz
    jmp WaitForSectors
.endproc

;; Turns the motors on if they are off, and selects a drive if it isn't the one selected or the motors were off, as the
;; card drops the drive when it stops them.
;; In: B = the high byte of <CardCommands>, C = the drive
;; Keeps: B, C, E, H, L
.proc StartDrive
    lda MotorStatus
    ani MOTORS_ON
    jnz MotorsOn
    mvi d,MOTOR_SECTORS
    call WaitForSectors
    jmp SelectDrive

    ;; Goes on with the motors turning.
    MotorsOn:
    lda SelectedDrive
    cmp c
    rz

    ;; Selects the drive, by reading the command that BC is the address of, and waits for its head to be down.
    SelectDrive:
    ldax b
    mov a,c
    sta SelectedDrive
    mvi d,SELECT_SECTORS
    jmp WaitForSectors
.endproc

    ; Not used.
    .res 1
.assert * = $EA00, "The PROM is 256 bytes."
