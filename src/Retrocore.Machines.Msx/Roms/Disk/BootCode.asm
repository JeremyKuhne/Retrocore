; retrocore: style=strict

;; The program in the boot sector of the disks that <DriverFormat> makes, the same for every driver but for the order of
;; its data, and the zeros after the file name: 26, 25 on the NMS 8250, none on the FS-A1ST.

;; Where the boot sector's code runs: the start reads the sector to $C000.
BOOT_CODE = $C01E
;; The program that the boot sector starts, and the stack it has meanwhile.
PROGRAM = $0100
BOOT_STACK = $F51F
;; The bytes read of MSXDOS.SYS, at most.
SYSTEM_BYTES = $3F00
;; The bytes of a file control block.
FCB_BYTES = 37

;; The part of the boot sector after its parameters, as the disk gets it.
BootSectorCode:
.logicalorg BOOT_CODE

;; Starts MSX-DOS from the disk: loads MSXDOS.SYS and jumps to it.
;;
;; The start reads the boot sector to $C000 and calls this twice, the first time with carry clear for programs that take
;; the computer over.
;; In: A = 0 if Disk BASIC can start in place of MSX-DOS, DE = the address of a routine that brings the disk ROM into
;;   page 1, HL = the address of the pointer to the disk error handler, carry = set
.proc BootSector
    RET NC
    LD [DiskError + 1],DE
    LD [BasicAllowed],A
    LD [HL],<ErrorVector
    INC HL
    LD [HL],>ErrorVector
    Again:
    LD SP,BOOT_STACK
    LD DE,SystemFcb
    LD C,DOS_FOPEN
    CALL FunctionsJump
    INC A                               ; $FF if there is no such file
    JP Z,NoSystem
    LD DE,PROGRAM
    LD C,DOS_SETDTA
    CALL FunctionsJump
    LD HL,1
    LD [SystemFcb + 14],HL              ; the record's size, one byte
    LD HL,SYSTEM_BYTES
    LD DE,SystemFcb
    LD C,DOS_RDBLK
    CALL FunctionsJump
    JP PROGRAM
    ErrorVector:
    .word DiskError

    ; A disk error comes here with its code in C.
    DiskError:
    CALL Bios::CheckRam
    LD A,C
    AND %11111110
    CP 2                                ; the drive wasn't ready
    JP NZ,ShowError
    NoSystem:
    LD A,[BasicAllowed]
    AND A
    JP Z,StartBasic
    ShowError:
    LD DE,BootErrorText
    LD C,DOS_STROUT
    CALL FunctionsJump
    LD C,DOS_DIRIN
    CALL FunctionsJump
    JR Again
.endproc

.if DRIVER = DRIVER_NMS8250

;; The file control block for the system: the drive at hand, and the name.
SystemFcb:
    .byte 0, "MSXDOS  SYS"
    .res FCB_BYTES - 12, $00

.endif

;; What <BootSector> shows before it waits for a key.
BootErrorText:
    .byte "Boot error", 13, 10
    .byte "Press any key for retry", 13, 10, "$"

.if DRIVER = DRIVER_NMS8250

;; What <BootSector> gets in A.
BasicAllowed = *

.else

;; The file control block for the system: the drive at hand, and the name.
SystemFcb:
    .byte 0, "MSXDOS  SYS"

    .if DRIVER != DRIVER_FSA1ST
    .res FCB_BYTES + 1 - 12, $00
    .endif

;; What <BootSector> gets in A.
BasicAllowed = SystemFcb + FCB_BYTES

.endif

.logicalorg BootSectorCode + * - BOOT_CODE

;; The bytes of the code after the boot sector's parameters.
BOOT_SECTOR_CODE_BYTES = * - BootSectorCode
