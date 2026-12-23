; retrocore: style=strict
;; Where IMSAI's CP/M 1.31 is in memory, and the ports, for CpmBoot.asm and CpmBios.asm.

; Memory.

;; The end of memory, 16 KB. CP/M's CPM command moves the system up for more.
;; Also: MEMT (IMSCPM), LSTDMA (IMSCPM)
MemoryEnd = $4000

;; CP/M itself: the command processor, and after it the disk system.
;; Also: SYSBOTTOM (IMSCPM), CPMB (IMSCPM)
CpmSystem = MemoryEnd - $1800

;; Where the disk system takes its calls.
;; Also: ENTRYPOINT (IMSCPM)
SystemCall = MemoryEnd - $1000 + $106

;; The BIOS, which starts with <BiosEntries>.
;; Also: BIOS (IMSCPM)
Bios = MemoryEnd - $300

;; The start of memory, where BOOT runs, and where it leaves a jump to <BiosEntries::WARM_START>.
;; Also: BBASE (IMSCPM), WBOOTJMP (IMSCPM)
Reboot = $0000

;; Says which device each of CP/M's four is: the console's in bits 0 and 1, the reader's in bits 2 and 3, the punch's
;; in bits 4 and 5, and the printer's in bits 6 and 7. At first these are the front panel's switches.
;; Also: IOBYTE (IMSCPM)
Devices = $0003

;; The disk that commands work on, 0 for A. CP/M's command processor stores it.
;; Also: LOGDISK (IMSCPM)
CurrentDisk = $0004

;; A jump to <SystemCall>, for programs.
;; Also: ENTRYJMP (IMSCPM)
SystemJump = $0005

;; Where restart 7 goes, which is what memory that isn't there reads as.
Restart7 = $0038

;; The command for the FIF, a <DiskCommand>.
;; Also: FIFSTRING (IMSCPM), BIOSTOR (IMSCPM)
Command = $0040

;; The end of the stack, below where programs load.
;; Also: STACK (IMSCPM)
StackEnd = $0100

;; What <Bios> starts with: a jump to each of its routines, and the message that BOOT shows. Those up to `WRITE` are
;; where every CP/M 1.3 has them, and IMSAI added the others.
.struct BiosEntries
    COLD_START .res 3 ;; Starts CP/M.
    WARM_START .res 3 ;; Reads the system from the disk again.
    CONSOLE_STATUS .res 3 ;; Looks for a key.
    CONSOLE_INPUT .res 3 ;; Reads a key.
    CONSOLE_OUTPUT .res 3 ;; Shows a character.
    PRINTER_OUTPUT .res 3 ;; Prints a character.
    PUNCH_OUTPUT .res 3 ;; Punches a character.
    READER_INPUT .res 3 ;; Reads a character from the paper tape.
    HOME .res 3 ;; Goes to track 0.
    SELECT_DISK .res 3 ;; Chooses the disk.
    SET_TRACK .res 3 ;; Chooses the track.
    SET_SECTOR .res 3 ;; Chooses the sector.
    SET_BUFFER .res 3 ;; Chooses the memory.
    READ .res 3 ;; Reads the sector.
    WRITE .res 3 ;; Writes the sector.
    CRASH .res 3 ;; Tells of a restart 7.
    WARM_RETURN .res 3 ;; Starts CP/M, once BOOT has read it again.
    MESSAGE .res 1 ;; The message, with a 0 after it.
.endstruct

;; A command for the FIF.
.struct DiskCommand

    ;; What to do, in the high four bits, and the drives to do it on, bit 0 for A.
    ;; Also: CMD (IMSCPM), BCMD (IMSCPM)
    OPERATION .byte

    ;; What came of it: <DISK_DONE>, or an error. It is 0 until then.
    ;; Also: STAT (IMSCPM), BSTAT (IMSCPM)
    STATUS .byte

    ;; The track, high byte first.
    ;; Also: TRK (IMSCPM), BTRK (IMSCPM)
    TRACK .dbyt

    ;; The sector, from 1.
    ;; Also: SECT (IMSCPM), BSECT (IMSCPM)
    SECTOR .byte

    ;; The memory.
    ;; Also: BUFADR (IMSCPM), BBUFAD (IMSCPM)
    BUFFER .word
.endstruct

; The FIF.

;; The FIF's port. It takes the number of a command's address, which runs the command.
;; Also: DISK (IMSCPM)
FLOPPY = $FD

;; Which of the FIF's addresses CP/M's <Command> has.
;; Also: SPTR (IMSCPM)
COMMAND_NUMBER = 0

;; Written to <FLOPPY> with a number: the next two bytes are its command's address, low byte first.
SET_ADDRESS = $10

;; Written to <FLOPPY> with a drive's bit, or several: those go to track 0.
RESTORE_DRIVES = $20

;; Drive A, in a command and with <RESTORE_DRIVES>.
DRIVE_A = $01

;; All four drives.
ALL_DRIVES = $0F

;; <DiskCommand::OPERATION>: write a sector.
WRITE_SECTOR = $10

;; <DiskCommand::OPERATION>: read a sector.
READ_SECTOR = $20

;; <DiskCommand::STATUS> once all went well.
DISK_DONE = $01

; The other ports.

;; The SIO 2's first port.
;; Also: SIOBD (IMSCPM)
SERIAL_BOARD = $00

;; The terminal's characters: the SIO 2's channel A.
;; Also: TTY (IMSCPM)
TERMINAL_DATA = SERIAL_BOARD + 2

;; The status of <TERMINAL_DATA>.
;; Also: TTYS (IMSCPM), SIOS1 (IMSCPM)
TERMINAL_STATUS = SERIAL_BOARD + 3

;; The second terminal's characters: channel B.
;; Also: CRT (IMSCPM)
SCREEN_DATA = SERIAL_BOARD + 4

;; The status of <SCREEN_DATA>.
;; Also: CRTS (IMSCPM), SIOS2 (IMSCPM)
SCREEN_STATUS = SERIAL_BOARD + 5

;; The SIO 2's interrupts and carrier detectors.
;; Also: SIOC (IMSCPM)
SERIAL_CONTROL = SERIAL_BOARD + 8

;; The line printer.
;; Also: PRINTERS (IMSCPM)
PRINTER = $F6

;; Written to <PRINTER> to start it.
;; Also: PINIT (IMSCPM)
START_PRINTER = $80

;; Written to <PRINTER> for a new page, and to stop its motor. Nothing here does.
;; Also: POFF (IMSCPM)
STOP_PRINTER = $82

;; The PIC-8's interrupts.
;; Also: PIC8 (IMSCPM)
INTERRUPTS = $F7

;; The front panel: its switches, and its lights, which a 0 lights.
PANEL = $FF

; Characters.

;; Ends a line.
;; Also: CR (IMSCPM)
CARRIAGE_RETURN = $0D

;; Goes to the next line.
;; Also: LF (IMSCPM)
LINE_FEED = $0A

;; Starts a page. Nothing here uses it, <TAB_CHARACTER> or <CONTROL_C>; they are for the owner's changes.
;; Also: FF (IMSCPM)
FORM_FEED = $0C

;; Goes to the next tab stop.
;; Also: TAB (IMSCPM)
TAB_CHARACTER = $09

;; Stops a program.
;; Also: CTRLC (IMSCPM)
CONTROL_C = $03
