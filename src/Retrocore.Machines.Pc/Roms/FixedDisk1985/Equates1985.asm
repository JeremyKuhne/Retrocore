; retrocore: style=strict

;; What this ROM has besides the one of 1982.

; The command for the controller, six bytes on the stack. Each is from BP, and <COMMAND_SPACE> is what they take.

;; The command, and later the first of the four bytes that say what went wrong.
;; Also: CMD_BLOCK (XTTR83)
Command = -8

;; Bit 5, the drive; bits 0 to 4, the head.
DriveAndHead = -7

;; Bits 0 to 5, the sector, from 0; bits 6 and 7, the cylinder's bits 8 and 9.
SectorNumber = -6

;; The cylinder's low eight bits.
CylinderNumber = -5

;; How many sectors, or for a format the interleave.
SectorCount = -4

;; The drive's <DriveControl>.
ControlNow = -3

;; The bytes of the stack below BP for a command.
COMMAND_SPACE = 8

; Bits 0 to 3 of <DiskStatus> for <WaitForState>, as <WANTS_COMMAND> is too.

;; The four bits.
STATE = %00001111

;; The controller wants a byte of data.
WANTS_DATA = %00001001

;; It gives a byte of data.
GIVES_DATA = %00001011

;; It gives the byte that ends a command.
GIVES_END = %00001111

;; In <DiskStatus>: the bits that there are. All are 0 after a reset.
STATUS_ALL = %00111111

; What ended an operation, in <DiskResult>.

;; The drive had a fault when it wrote.
;; Also: WRITE_FAULT (FDATR86)
ERROR_WRITE_FAULT = $CC

; Interrupt $15, the system's services.

;; In AX: a program waits for the fixed disk.
WAIT_FOR_DISK = $9000

;; In AX: the fixed disk is done.
DISK_DONE = $9100
