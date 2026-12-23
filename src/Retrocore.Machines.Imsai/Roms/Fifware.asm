; retrocore: style=strict
;; The firmware of the FIF, IMSAI's floppy disk system for the IMSAI 8080: the program of the 8080 on its IFM board, in
;; two 1K EPROMs. It assembles byte-identically to Rev. 3, of October 26, 1976 (ImsaiFirmwareSourceTests).
;;
;; The computer sends the firmware a byte through a port, and most of the time that byte names one of 16 pointers to a
;; command string in the computer's memory. The firmware fetches the string, moves the head, reads, writes or formats,
;; and puts a status in the string: 1, or an error's code. It reaches the computer's memory through a window, the upper
;; half of its own addresses.
;;
;; There is no disk controller chip. The FIB board turns a byte into pulses and back, and the CPU does the rest: it
;; writes and reads every byte of the gaps, marks and CRCs, a byte every 32 us, which is 64 of its cycles. Reading or
;; writing <DiskData> or <WriteData> holds the CPU until the byte is done. So the loops that move bytes have no waits,
;; and the instructions between them have their length counted.
;;
;; A disk has 77 tracks of 26 sectors of 128 bytes, in IBM's 3740 format but for its gaps, which are zeros here.
;;
;; The names IMSAI's listing uses are kept as historical names. BRH wrote it, by its heading, which also says that the
;; bootstrap was added on October 26 and the program merged into one file on October 21. The listing's name RAM, the
;; first address after the RAM's first half, for debugging, is not used.

.cpu I8080

.include "FifwareEquates.asm"

.org $0000

;; Starts at power-on and at the computer's RESET.
;;
;; When drive 0 is ready, puts <BootCode> in the computer's memory and a jump to it at 0, where the computer starts. The
;; jump goes first to 0, so a computer that is running stays there while the code is copied. A stopped computer lets
;; through at most a byte in each machine cycle the front panel gives it.
.proc Start
    lxi sp,StackTop
    sub a
    sta Drive0Track
    sta CurrentDrive
    mvi b,1
    call Drives::Next
    call Drives::Test
    jnz ScanStart

    sub a
    sta DiskControl
    mov h,a
    mov l,a
    mvi a,JUMP
    sta ComputerMemory
    shld ComputerMemory + 1

    lxi h,ComputerMemory + BOOT_ADDRESS
    lxi d,BootCode
    mvi c,BootCodeEnd - BootCode
    call Copy

    ; Points the jump at the code.
    mvi a,<BOOT_START
    sta ComputerMemory + 1
    jmp ScanStart
.endproc

    .res $0038 - *, $FF

;; Runs when the selected drive isn't ready: the FIB interrupts, and the bus with nothing on it reads as RST 7.
;;
;; While <Drives::Test> looks for that, returns with A not 0 to say so. In the middle of a command, it is an error,
;; but not once another track's number has had <FindSector> test the drive: the command then goes on.
;; Also: INTR (FDS77)
.proc Interrupt
    lda TestingDrive
    ora a
    rnz
    mvi c,DRIVE_FAILED
    jmp Fail
.endproc

;; The code that <Start> puts in the computer's memory at <BOOT_ADDRESS>: a command string that reads track 0, sector 1
;; to address 0, and the program that runs it.
;; Also: SYSCM (FDS77)
BootCode:
    .byte READ_SECTOR | 1

;; The string's status.
;; Also: STATS (FDS77)
BootStatus:
    .byte 0                         ; the status
    .byte 0, 0, 1                   ; track 0, sector 1
    .word 0                         ; the buffer

;; Reads the sector and jumps to it. On an error, shows the code in the front panel's PROGRAMMED OUTPUT lights, which
;; light for a 0 bit, and tries again.
;; Also: START (FDS77)
BootProgram:
    sub a
    sta BOOT_STATUS
    out FIF_PORT

;; Waits for the status.
;; Also: STAR0 (FDS77)
BootWait:
    lda BOOT_STATUS
    ora a
    jz BOOT_WAIT
    cpi SUCCESS
    jz 0
    cma
    out LIGHTS_PORT
    jmp BOOT_START

;; The end of the code.
BootCodeEnd:

;; Where the status is in the computer's memory.
;; Also: SYSTA (FDS77)
BOOT_STATUS = BootStatus - BootCode + BOOT_ADDRESS

;; Where the program is in the computer's memory.
;; Also: SYSTR (FDS77)
BOOT_START = BootProgram - BootCode + BOOT_ADDRESS

;; Where the program waits, in the computer's memory.
;; Also: SYST0 (FDS77)
BOOT_WAIT = BootWait - BootCode + BOOT_ADDRESS

;; The length of the code.
;; Also: SYSLN (FDS77)
BOOT_LENGTH = BootCodeEnd - BootCode

;; What <Pointers> start as: the boot's command string, then the start of each of the computer's 4K blocks but the
;; first.
;; Also: DEFP (FDS77)
DefaultPointers:
    .word BOOT_ADDRESS
.repeat POINTERS - 1, Block
    .word (Block + 1) * $1000
.endrepeat

;; Sets the pointers and variables, and marks every drive to be restored, before the first scan.
;; Also: SCLPH (FDS77)
.proc ScanStart
    lxi h,Pointers
    lxi d,DefaultPointers
    mvi c,POINTERS * 2
    call Copy

    sub a
    sta HeadState
    sta ControlLatch
    sta CurrentDrive

    mvi a,TRACK_UNKNOWN
    lxi h,Drive0Track
    mov m,a
    inx h
    mov m,a
    inx h
    mov m,a
    inx h
    mov m,a
    ; Falls into Scan.
.endproc

;; Waits for a command, forever.
;;
;; While the head is down, counts the index pulses and raises it at the second, the first of which
;; may have come during the last command, so that a command that comes soon after
;; another finds it down. While it is up, tests the drives in turn, so that a disk put in is ready when a command comes.
;; Also: SCLP (FDS77)
.proc Scan
    lda HeadState
    ora a
    jz HeadUp

    ;; Waits for a command or an index pulse, with the head down.
    ;; Also: SCL2 (FDS77)
    HeadDown:
    lda CommandStatus
    rar
    jc TakeCommand
    lda DriveStatus
    ani AT_INDEX
    jz HeadDown

    ; Clears the pulse, and keeps asking for the interrupt if it was asked for.
    lda ControlLatch
    ori CLEAR_INDEX
    sta DiskControl
    lda HeadState
    inr a
    sta HeadState
    cpi HEAD_DOWN + 2
    jnz HeadDown
    sub a
    sta DriveControl
    sta HeadState

    ;; Starts on the drives.
    ;; Also: SCL1 (FDS77)
    HeadUp:
    mvi b,ALL_DRIVES

    ; Tests the drives still in B.
    NextDrive:
    lda CommandStatus
    rar
    jc TakeCommand
    call Drives::Next
    jz HeadUp
    call Drives::Test
    jmp NextDrive
.endproc

;; Takes the byte the computer sent, which lets it go on, and does what the high 4 bits say: 0 runs a command string,
;; 1 sets a pointer, 2 restores drives, 3 protects them, 4 lets them be written, and the others do nothing but withdraw
;; the interrupt, as every command does.
;; Also: ACTN (FDS77)
.proc TakeCommand
    sub a
    sta DiskControl
    sta ControlLatch
    lda CommandPort
    mov b,a
    ani $F0
    jz RunString
    adi $F0
    jz SetPointer
    adi $F0
    jz RestoreDrives
    adi $F0
    jz ProtectDrives
    adi $F0
    jz UnprotectDrives
    jmp Scan
.endproc

;; Sets a pointer from the next two bytes the computer sends, the low one first.
;; In: B = the command, with the pointer's number in the low 4 bits
;; Also: ACT2 (FDS77)
.proc SetPointer
    call PointerAddress
    call TakeByte
    inx h
    call TakeByte
    jmp Scan
.endproc

;; Waits for a byte from the computer and stores it.
;; In: HL = where to
;; Keeps: B, C, D, E, H, L
;; Also: RBYT (FDS77)
.proc TakeByte
    lda CommandStatus
    rar
    jnc TakeByte
    lda CommandPort
    mov m,a
    ret
.endproc

;; Gets the address of a pointer.
;; In: B = a byte with the pointer's number in the low 4 bits
;; Out: HL = the address in <Pointers>, B = 0
;; Keeps: D, E
;; Also: PADD (FDS77)
.proc PointerAddress
    lxi h,Pointers
    mov a,b
    ani $0F
    rlc
    mov c,a
    mvi b,0
    dad b
    ret
.endproc

;; Marks drives to be restored: <Drives::Test> moves the head to track 0 the next time it tests them.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT3 (FDS77)
.proc RestoreDrives
    mvi c,TRACK_UNKNOWN

    ; Sets the bits in C in each drive's byte.
    NextDrive:
    call Drives::Next
    jz Scan
    mov a,m
    ora c
    mov m,a
    jmp NextDrive
.endproc

;; Protects drives from writing.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT4 (FDS77)
.proc ProtectDrives
    mvi c,PROTECTED
    jmp RestoreDrives::NextDrive
.endproc

;; Lets drives be written.
;; In: B = the command, with a bit for each drive in the low 4
;; Also: ACT5 (FDS77)
.proc UnprotectDrives
    call Drives::Next
    jz Scan
    mov a,m
    ani ~PROTECTED & $FF
    mov m,a
    jmp UnprotectDrives
.endproc

.include "FifwareString.asm"
.include "FifwareDrives.asm"
.include "FifwareTrack.asm"
.include "FifwareSector.asm"
.include "FifwareFormat.asm"

.assert * <= FIRMWARE_SIZE, "The firmware fits its two EPROMs."
    .res FIRMWARE_SIZE - *, $FF
