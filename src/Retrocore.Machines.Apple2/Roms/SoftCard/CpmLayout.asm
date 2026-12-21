; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the addresses the 6502's and the Z80's halves of the BIOS share
;;
;; Microsoft's CP/M for the Z-80 SoftCard runs on two processors that take turns with one memory: the Z80 runs CP/M and
;; its BIOS (CpmBios.asm), and the 6502 the disk driver and the Monitor's routines (CpmLoader.asm). They see the memory
;; at different addresses, which the card's address lines make: the Z80's $0000-$AFFF is the Apple's $1000-$BFFF, its
;; $B000-$DFFF the language card at $D000-$FFFF, its $E000-$EFFF the I/O at $C000, and its $F000-$FFFF the Apple's first
;; 4K (SOFTCARD80, pages 2-5 and 2-6). So CP/M has memory from its address 0, and the 6502's page zero, stack and text
;; screen are out of the way at the top.
;;
;; This file is included by both halves. <LOW_MEMORY> says where the one including it sees the Apple's address 0; the
;; names below are then right for it.
;;
;; The I/O Configuration Block, the Apple's $0200-$03FF, is where the two halves and the user's programs meet: vectors
;; for the console, reader, punch and printer, the tables that translate terminal codes and keys, the types of the
;; cards, and the entry that switches processors. The manual documents it for programs to read and change (SOFTCARD80,
;; pages 2-11 to 2-27), and CONFIGIO saves it to the disk. CpmConfiguration.asm has its contents as the disk holds them.

.ifndef VERSION_220B
;; 1 for version 2.20B, 0 for 2.20, both of 1980.
;;
;; 2.20B redefines the keys of every console device, where 2.20 does only those its own keyboard routine reads, clears
;; the CCP's command on a warm boot, and no longer sends the terminal's code for normal characters before the sign-on.
VERSION_220B = 0
.endif
.assert VERSION_220B = 0 || VERSION_220B = 1, "VERSION_220B is 0 for CP/M 2.20 or 1 for 2.20B."

; CP/M's parts, at the Z80's addresses: the 44K system, whose BIOS ends at $AFFF, the last of the Apple's 48K.

;; Where the CCP, CP/M's command processor, starts; the BDOS follows it.
CCP_BASE = $9400

;; Where the BIOS starts, after the BDOS.
BIOS_BASE = $AA00

;; What the 6502 adds to the Z80's address to reach the same byte, for the Z80's $0000-$AFFF.
APPLE_OFFSET = $1000

; The 6502's routines the Z80 calls, at the 6502's addresses.

;; Reads the CCP and the BDOS again, for a warm boot: <LoadSystemJump>.
LOAD_SYSTEM_6502 = $0E00

;; Reads or writes a sector as <Request> says: <TransferSector>.
TRANSFER_SECTOR_6502 = $0E03

; The sectors on the disk.

;; The system's tracks, 0 to 2, before the directory.
SYSTEM_TRACKS = 3

;; The 256-byte sectors on a track.
TRACK_SECTORS = 16

; The buffer.

;; The 256-byte buffer <TRANSFER_SECTOR_6502> uses, at the Apple's $0800.
SectorBufferPage = LOW_MEMORY + $0800

; The I/O Configuration Block's vectors: each holds the Z80's address of the routine for a device. The IOBYTE, the
; Z80's byte 3, picks between them.

;; The console's status: returns A = $FF when a key is waiting, 0 when not.
ConsoleStatusVector = LOW_MEMORY + $0380

;; Console input #1, for TTY: and CRT:. Returns the character in A.
ConsoleInput1Vector = LOW_MEMORY + $0382

;; Console input #2, for UC1:.
ConsoleInput2Vector = LOW_MEMORY + $0384

;; Console output #1, for TTY: and CRT:. Takes the character in C, and B = what it is for (the BIOS's ScreenOutput).
ConsoleOutput1Vector = LOW_MEMORY + $0386

;; Console output #2, for UC1:.
ConsoleOutput2Vector = LOW_MEMORY + $0388

;; Reader input #1, for PTR:. Returns the character in A.
ReaderInput1Vector = LOW_MEMORY + $038A

;; Reader input #2, for UR1: and UR2:.
ReaderInput2Vector = LOW_MEMORY + $038C

;; Punch output #1. Takes the character in C.
;;
;; The manual gives this one to PTP: and the next to UP1: and UP2:, where it misprints the next as reader input #2
;; (SOFTCARD80, page 2-20). The BIOS, <Bios::Punch>, has them the other way round, which shows only when a program
;; changes one: they start the same.
PunchOutput1Vector = LOW_MEMORY + $038E

;; Punch output #2; see <PunchOutput1Vector>.
PunchOutput2Vector = LOW_MEMORY + $0390

;; List output #1, for LPT:. Takes the character in C.
ListOutput1Vector = LOW_MEMORY + $0392

;; List output #2, for UL1:.
ListOutput2Vector = LOW_MEMORY + $0394

; The screen function tables. Each is 11 bytes: the offset added to cursor coordinates (bit 7 set when the column comes
; first), the lead-in character or 0, and the character of each of nine functions, with bit 7 set when the lead-in comes
; before it, or 0 when there is none.

;; What programs send: the software screen function table, SOROC IQ 120 codes as Microsoft sets it.
SoftwareScreenTable = LOW_MEMORY + $0396

;; What the terminal takes: the hardware screen function table, Datamedia codes as Microsoft sets it.
HardwareScreenTable = LOW_MEMORY + $03A1

;; The coordinate offset's place in a screen function table.
SCREEN_OFFSET = 0

;; The lead-in character's place in a screen function table.
SCREEN_LEAD_IN = 1

;; The functions' place in a screen function table, less 1: function n is at this plus n.
SCREEN_FUNCTIONS = 1

;; The length of a screen function table.
SCREEN_TABLE_SIZE = 11

;; Screen function 1: clear the screen.
SCREEN_CLEAR = 1

;; Screen function 2: clear from the cursor to the end of the page.
SCREEN_CLEAR_TO_END = 2

;; Screen function 3: clear from the cursor to the end of the line.
SCREEN_CLEAR_LINE = 3

;; Screen function 4: normal text.
SCREEN_NORMAL = 4

;; Screen function 5: inverse text.
SCREEN_INVERSE = 5

;; Screen function 6: move the cursor to the top left.
SCREEN_HOME = 6

;; Screen function 7: the start of a cursor address; the two coordinates follow as characters.
SCREEN_ADDRESS = 7

;; Screen function 8: move the cursor up.
SCREEN_UP = 8

;; Screen function 9: move the cursor right without changing the character.
SCREEN_FORWARD = 9

;; The screen functions a table has.
SCREEN_FUNCTION_COUNT = 9

; The rest of the block.

;; The keyboard redefinition table: up to <KEY_PAIRS> pairs of a key's code and the code it becomes, ended early by a
;; byte with bit 7 set.
KeyTable = LOW_MEMORY + $03AC

;; The pairs in <KeyTable>.
KEY_PAIRS = 6

;; The disk count byte: two for each Disk II controller found.
DiskCount = LOW_MEMORY + $03B8

;; The card type table: the CARD_ value for slot n is at this plus n - 1, for slots 1 to 7.
;;
;; It follows <DiskCount>, so the count's address plus the slot reaches it.
CardTypes = LOW_MEMORY + $03B9

;; Card type: no ROM in the slot.
CARD_NONE = 0

;; Card type: a card with a ROM that is not one of those below.
CARD_UNKNOWN = 1

;; Card type: a Disk II controller.
CARD_DISK = 2

;; Card type: Apple's Communications Interface, or CCS's 7710A.
CARD_COMMUNICATIONS = 3

;; Card type: Apple's High-Speed Serial Interface, or a card that looks like it, as Videx's Videoterm does.
CARD_SERIAL = 4

;; Card type: Apple's Parallel Printer Interface.
CARD_PARALLEL = 5

;; The slot of the printer, LPT:.
PRINTER_SLOT = 1

;; The slot of the reader and the punch, PTR: and PTP:.
READER_SLOT = 2

;; The slot of an external terminal.
CONSOLE_SLOT = 3

;; Where the 6502 gives the Z80 the bus: the code in CpmConfiguration.asm.
SwitchProcessor = LOW_MEMORY + $03C0

;; The 6502's address of the subroutine the Z80 calls (2 bytes), the operand of a JSR in the code at <SwitchProcessor>.
SubroutineAddress = LOW_MEMORY + $03D0

;; $20 when lowercase letters are to show as uppercase on the 40-column screen, which has none on the Apple II and II
;; Plus; 0 to show them. The BIOS exclusive-ors it into them.
LowercaseMask = LOW_MEMORY + $03DD

;; The Z80's address of the SoftCard's switch, $En00 for slot n (2 bytes): a write there gives the 6502 the bus.
CardAddress = LOW_MEMORY + $03DE

;; The request block the disk driver, <CpmLoader:Rwts>, reads, laid out as <DiskRequest>.
Request = LOW_MEMORY + $03E0

;; The layout of <Request>: DOS's IOB with fewer bytes, in another order.
.struct DiskRequest
    TRACK .byte                     ;; the track, 0 to 34
    SECTOR .byte                    ;; the sector, 0 to 15, as <CpmLoader:PhysicalSectors> numbers them
    VOLUME .byte                    ;; the volume expected, or 0 for any
    VOLUME_FOUND .byte              ;; the volume found
    DRIVE .byte                     ;; the drive, 1 or 2
    PREVIOUS_DRIVE .byte            ;; the drive used last
    SLOT_TIMES_16 .byte             ;; the controller's slot times 16
    PREVIOUS_SLOT .byte             ;; the slot used last, times 16
    BUFFER .addr                    ;; the 256-byte buffer, at the 6502's address
    RETURN_CODE .byte               ;; 0, or the error
    COMMAND .byte                   ;; <DISK_READ> or <DISK_WRITE>
.endstruct

;; The disk driver's command: read a sector.
DISK_READ = 1

;; The disk driver's command: write a sector.
DISK_WRITE = 2

;; The disk driver's error: the disk is write-protected.
DISK_WRITE_PROTECTED = $10

;; The disk driver's error: the disk's volume is not the one asked for.
DISK_VOLUME_MISMATCH = $20

;; The disk driver's error: the sector cannot be read.
DISK_DRIVE_ERROR = $40

; The driver for an external terminal in slot 3 on a communications card, which the block has room for: the vectors'
; routines there, at the Z80's addresses.

;; The console's status: <Configuration::TerminalStatus>.
TERMINAL_STATUS = $F34A

;; Console input #1: <Configuration::TerminalInput>.
TERMINAL_INPUT = $F358

;; Console output #1: <Configuration::TerminalOutput>.
TERMINAL_OUTPUT = $F35E

; The BIOS's routines the block names, at the Z80's addresses; CpmBios.asm checks them.

;; The built-in keyboard's status: <Bios::KeyboardStatus>.
BIOS_KEYBOARD_STATUS = $AB0C

;; Reads a key and redefines it: <Bios::RedefinedInput>.
BIOS_REDEFINED_INPUT = $AB12

;; Reads the console's device, unredefined: <Bios::KeyboardInput>.
BIOS_KEYBOARD_INPUT = $AB29

;; The 40-column screen, or an external terminal: <Bios::ScreenOutput>.
BIOS_SCREEN_OUTPUT = $AC3E

;; The printer: <Bios::PrinterOutput>.
BIOS_PRINTER_OUTPUT = $AD2B

;; The punch: <Bios::PunchOutput>.
BIOS_PUNCH_OUTPUT = $AD3F

;; The reader: <Bios::ReaderInput>.
BIOS_READER_INPUT = $AD45
