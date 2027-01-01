; retrocore: style=strict

;; The command for the controller, in the BIOS's variables.

;; The six bytes of a command for the controller, and later the first of the four bytes that say what went wrong. It is
;; where the diskettes' services have the diskette controller's status. Here the command.
;; Also: CMD_BLOCK (XTTR83), HD_ERROR (XTTR83)
Command = $0042

;; Of <Command>'s block: bit 5, the drive; bits 0 to 4, the head.
DriveAndHead = $0043

;; Of <Command>'s block: bits 0 to 5, the sector, from 0; bits 6 and 7, the cylinder's bits 8 and 9.
SectorNumber = $0044

;; Of <Command>'s block: the cylinder's low eight bits.
CylinderNumber = $0045

;; Of <Command>'s block: how many sectors, or for a format the interleave.
SectorCount = $0046

;; Of <Command>'s block: the drive's <DriveControl>.
ControlNow = $0047
