; retrocore: style=strict
;; The sos environment: an Apple III program as SOS.INTERP on a SOS 1.3 boot disk, which SOS starts at its first byte
;;
;; A project includes it as <environment.inc>. The build writes the program as SOS.INTERP, placed at the top of the
;; interpreter's bank, ending at or below $9FFF, which leaves the memory below it to SOS's drivers. It goes on a boot
;; disk with the SDK's SOS 1.3 kernel, a SOS.DRIVER with the console's driver, and the target's files. SOS
;; starts the program at its first byte, which is its entry or a JMP on to its start, with its own
;; zero page at $1A00, all of it the program's to use, but not clear: SOS leaves bytes there and in the X-bytes of its
;; pointers, <EXTEND_PAGE>, some with bit 7 set, which sends a pointer's (zp),Y to another bank. A program that reads
;; its own memory through a zero-page pointer clears that pointer's X-byte first. The program calls SOS with <SosCall>:
;; BRK, the call's number, then the address of its parameter list, whose first byte is its count of parameters. SOS
;; returns with A the error, 0 when there is none, and Z set to match. A pointer in a parameter list is an address in
;; $2000-$B7FF. A buffer starts and ends on the same side of $A000: SOS takes one from $2000-$9FFF as the interpreter's
;; bank, which the system RAM at $A000 does not follow, so a READ past $9FFF writes another bank. The program's own
;; memory above the bank is <SYSTEM_RAM>.

.ifndef RC_ENVIRONMENT_INC

;; Set once a build has included the target's environment header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_ENVIRONMENT_INC = 1

.assert .defined(RC_ENV_SOS), "environment.inc for sos is for targets whose environment is sos."
.include <ascii.inc>

;; The interpreter's extend page: the X-byte of the pointer in zero page at zp is at EXTEND_PAGE + zp + 1, the page that
;; is its zero page's ($1A00) with $0C00 flipped; SOS's listing calls it `CXPAGE`. With bit 7 of the X-byte clear,
;; (zp),Y and (zp,X) read memory as an absolute address does; with it set, they read the bank it names.
EXTEND_PAGE = $1600

;; The system RAM above the interpreter's bank, $A000 to the kernel at $B800: the program's, as SOS gives the
;; interpreter its memory up to the kernel, for data and buffers by address. The build places the program below it.
SYSTEM_RAM = $A000

;; How many bytes <SYSTEM_RAM> has.
SYSTEM_RAM_SIZE = $1800

;; Makes a SOS call: BRK, then the call's number, its first argument, such as <OPEN_CALL>, then its second, the address
;; of the call's parameter list.
;; Out: A = the error, 0 when there is none; Z = set when there is none
.macro SosCall number, parameters
    brk
    .byte number
    .word parameters
.endmacro

; The calls, and their parameter lists' counts.

;; OPEN: opens a file or a device, such as .CONSOLE, by its pathname. Its list: the count, the pathname's address (a
;; length byte, then the name), the reference number OPEN returns, the option list's address, and its length.
OPEN_CALL = $C8

;; OPEN's count of parameters.
OPEN_COUNT = 4

;; NEWLINE: turns new-line mode on or off for an open file: with it on, a READ ends after the new-line character. Its
;; list: the count, the reference number, the mode (bit 7 on), and the character.
NEWLINE_CALL = $C9

;; NEWLINE's count of parameters.
NEWLINE_COUNT = 3

;; READ: reads up to a count of bytes from an open file into a buffer. Its list: the count, the reference number, the
;; buffer's address, the count asked for, and the count READ returns.
READ_CALL = $CA

;; READ's count of parameters.
READ_COUNT = 4

;; WRITE: writes a count of bytes from a buffer to an open file. Its list: the count, the reference number, the
;; buffer's address, and the count of bytes.
WRITE_CALL = $CB

;; WRITE's count of parameters.
WRITE_COUNT = 3

;; CLOSE: closes an open file, or with reference number 0, every file. Its list: the count, and the reference number.
CLOSE_CALL = $CC

;; CLOSE's count of parameters.
CLOSE_COUNT = 1

;; TERMINATE, as Apple's SOS documentation names it, COLD_START in the kernel's listing: stops the system, blanking
;; memory, and shows INSERT SYSTEM DISKETTE & REBOOT until Control-RESET. Its list: the count, 0.
TERMINATE_CALL = $65

;; TERMINATE's count of parameters.
TERMINATE_COUNT = 0

; The console.

;; The Return that ends a line the console reads, and that new-line mode ends a READ at, the console driver's ASC_CR.
;; Written, it moves the cursor to the start of its line, and down a line only when the console's automatic line feed
;; is on, as it is not at first. The driver does not echo it, as it echoes no control characters.
CONSOLE_RETURN = Ascii::CR

;; The line feed, the driver's ASC_LF, which written moves the cursor down a line, scrolling at the bottom.
CONSOLE_LINE_FEED = Ascii::LF

;; The console's control code that clears its viewport and puts the cursor at its top left corner, the driver's ASC_FS.
CONSOLE_CLEAR = Ascii::FS

.endif
