; retrocore: style=strict ignore=unlinked-name:SELDSK|SETTRK|SETSEC|SETDMA|READ|SECTRAN
;; CP/M 2.2 for the Kaypro II: Kaypro's BIOS ($FA00-$FBFF)
;;
;; The machine's part of CP/M: the 17 routines the BDOS calls through the jump table, at the addresses CP/M 2.2
;; expects. Nearly all of the work is the ROM's (Kaypro2.asm), whose own jump table has CP/M's disk routines too, so
;; most routines here put the low byte of a ROM entry in L and go to <CallRom>, which banks the ROM in for the call.
;; What is left for the BIOS is what each logical device is by the IOBYTE, the arrow and keypad keys' characters, the
;; drive motors' timeout and the two boots.
;;
;; What follows the jump table, from <DefaultIoByte> to <DefaultBaudRate>, is there to be changed on the disk.
;;
;; Kaypro's source is not published; the code is worked out from the disk. The routines' historical names are those of
;; Digital Research's skeletal BIOS (DRICPM22), and the logical devices' are the CP/M manual's (CPM22OSM).
;; docs/conversions/Cpm.md has the decisions. Maintained by hand; KayproCpmTests check that it assembles to the bytes on
;; Kaypro's CP/M 2.2 disk.

.cpu Z80
.include "CpmEquates.asm"

; The hardware.

;; <Kaypro2:SYSTEM_PORT>.
SYSTEM_PORT = $1C

;; <Kaypro2:SYSTEM_MOTORS_OFF>: the system port's bit that turns the drive motors off.
MOTORS_OFF_BIT = 6

;; <Kaypro2:SYSTEM_ROM>: the system port's bit that banks the ROM and the video RAM in.
ROM_BIT = 7

;; The serial port's baud rate generator, <Kaypro2:SERIAL_BAUD_PORT>.
SERIAL_BAUD_PORT = $00

;; The rate <DefaultBaudRate> sets, 300 baud.
BAUD_300 = 5

;; The ROM's address for the next record (<Kaypro2:DMAADR>), which <LoadSystem> steps from record to record itself.
RomDmaAddress = $FC14

;; The ROM's entries, by the low byte of their addresses. The high byte is 0.
.enum Rom
    DISK_RESET = $03 ;; <Kaypro2:DISK_RESET>
    HOME = $0C ;; <Kaypro2:HOME_DISK>
    SELECT_DISK = $0F ;; <Kaypro2:SELDSK>
    SET_TRACK = $12 ;; <Kaypro2:SETTRK>
    SET_SECTOR = $15 ;; <Kaypro2:SETSEC>
    SET_DMA = $18 ;; <Kaypro2:SETDMA>
    READ = $1B ;; <Kaypro2:READ>
    WRITE = $1E ;; <Kaypro2:WRITE>
    TRANSLATE_SECTOR = $21 ;; <Kaypro2:SECTRAN>
    KEYBOARD_STATUS = $2A ;; <Kaypro2:KEYBOARD_STATUS>
    KEYBOARD_INPUT = $2D ;; <Kaypro2:KEYBOARD_IN>
    SERIAL_STATUS = $33 ;; <Kaypro2:SERIAL_STATUS>
    SERIAL_INPUT = $36 ;; <Kaypro2:SERIAL_IN>
    SERIAL_OUTPUT = $39 ;; <Kaypro2:SERIAL_OUT>
    PRINTER_STATUS = $3C ;; <Kaypro2:PRINTER_STATUS>
    PRINTER_OUTPUT = $3F ;; <Kaypro2:PRINTER_OUT>
    SERIAL_OUTPUT_STATUS = $42 ;; <Kaypro2:SERIAL_OUT_STATUS>
    VIDEO_OUTPUT = $45 ;; <Kaypro2:VIDEO_OUT>
.endenum

; The IOBYTE.

;; The console's bits. 0 is TTY:, the serial port; the BIOS takes any other as CRT:, the keyboard and screen.
CONSOLE_MASK = $03

;; The printer's bits. 0 is TTY:, the serial port, and so is <LIST_USER>.
LIST_MASK = $C0

;; The printer's bits for CRT:, the screen.
LIST_SCREEN = $40

;; The printer's bits for LPT:, the Centronics port.
LIST_PRINTER = $80

;; The printer's bits for UL1:, which CP/M leaves to the machine: the serial port.
LIST_USER = $C0

; The boots.

;; `JP nn`, for page zero's two jumps.
JP_WORD = $C3

;; The records of a track.
TRACK_RECORDS = 40

;; The record on track 0 where the system starts, after the boot record.
SYSTEM_FIRST_RECORD = 1

;; The record on track 1 where it goes on: the directory is in the first 16, <Kaypro2:TRACK_1_FIRST_RECORD>.
TRACK_1_FIRST_RECORD = 16

;; The records a warm boot reads: the CCP and the BDOS.
WARM_BOOT_RECORDS = (CCP_SIZE + BDOS_SIZE) / RECORD_SIZE

;; <Kaypro2:CLEAR_SCREEN>: clears the screen.
CLEAR_SCREEN = $1A

;; <Kaypro2:WRITE_DIRECTORY>: a write to go to the disk at once.
WRITE_DIRECTORY = 1

.org BIOS_BASE

;; The jump table. CP/M's manual names the entries `BOOT`, `WBOOT`, `CONST`, `CONIN`, `CONOUT`, `LIST`, `PUNCH`,
;; `READER`, `HOME`, `SELDSK`, `SETTRK`, `SETSEC`, `SETDMA`, `READ`, `WRITE`, `LISTST` and `SECTRAN` (CPM22OSM).
JumpTable:
    jp ColdBoot

;; The jump table's warm boot, which <WarmBootJump> goes to: programs find the table by this address.
;; Also: wboote (DRICPM22)
WarmBootEntry:
    jp WarmBoot
    jp ConsoleStatus
    jp ConsoleInput
    jp ConsoleOutput
    jp ListOutput
    jp PunchOutput
    jp ReaderInput
    jp HomeDrive
    jp SelectDrive
    jp SetTrack
    jp SetSector
    jp SetDma
    jp ReadRecord
    jp WriteRecord
    jp ListStatus
    jp TranslateSector

; What can be changed on the disk.

;; The <IoByte> a cold boot sets: the console is the screen and the keyboard, and the printer the Centronics port.
DefaultIoByte:
    .byte LIST_PRINTER | 1

;; Nonzero to have every write go to the disk at once, rather than wait in the ROM's buffer for the rest of its sector.
WriteAtOnce:
    .byte 0

;; The characters for the arrow keys: up, down, left and right. They are the ones that move the ROM's cursor.
ArrowKeys:
    .byte $0B, Ascii::LF, Ascii::BS, $0C

;; The characters for the keypad's keys.
KeypadKeys:
    .byte "0123456789-,", Ascii::CR, '.'

;; What a cold boot sets the serial port's rate to, as the baud rate generator takes it.
DefaultBaudRate:
    .byte BAUD_300

;; BOOT: starts CP/M, once the ROM has loaded it.
;; Also: boot (DRICPM22)
.proc ColdBoot
    call ResetDisks
    xor a
    ld [CurrentDisk],a              ; drive A:, user 0
    ld a,[DefaultIoByte]
    ld [IoByte],a
    ld a,[DefaultBaudRate]
    out [SERIAL_BAUD_PORT],a
    call PrintInline
    .byte CLEAR_SCREEN, Ascii::CR, Ascii::LF
    .byte "KAYPRO II 64k CP/M vers 2.2", Ascii::CR, Ascii::LF, 0
    ; Falls into StartCcp.
.endproc

;; Sets page zero's two jumps, and starts the CCP on the current drive.
;; Also: gocpm (DRICPM22)
.proc StartCcp
    ld a,JP_WORD
    ld hl,WarmBootEntry
    ld [WarmBootJump],a
    ld [WarmBootJump + 1],hl
    ld hl,BDOS_ENTRY
    ld [BdosJump],a
    ld [BdosJump + 1],hl
    ld a,[CurrentDisk]
    ld c,a
    jp CCP_BASE
.endproc

;; WBOOT: loads the CCP and the BDOS again, as a program may have used their memory, and starts the CCP.
;; Also: wboot (DRICPM22)
.proc WarmBoot
    call ResetDisks
    call PrintInline
    .byte Ascii::CR, Ascii::LF, "Warm Boot", Ascii::CR, Ascii::LF, 0
    ; Falls into LoadSystem.
.endproc

;; Loads the CCP and the BDOS from drive A:'s tracks 0 and 1, and starts the CCP. An error starts it all again, for
;; ever.
;;
;; The address for each record is kept in the ROM's own variable, <RomDmaAddress>, which setting the track and sector
;; leaves alone. The loop clears the CCP's command length each time round, though once would do, so that the CCP doesn't
;; run a command left on the disk.
.proc LoadSystem
    ;; The CCP's command length, <Ccp:CommandLength>.
    CcpCommandLength = CCP_BASE + 7

    ld sp,ProgramBase
    ld c,0
    call SelectDrive
    ld bc,0
    call SetTrack
    ld hl,CCP_BASE
    ld [RomDmaAddress],hl
    ld bc,WARM_BOOT_RECORDS << 8 | SYSTEM_FIRST_RECORD

    ;; B counts the records, and C is the record on the track.
    ;; Also: load1 (DRICPM22)
    NextRecord:
    push bc
    call SetSector
    call ReadRecord
    pop bc
    or a
    jr nz,LoadSystem
    ld hl,[RomDmaAddress]
    ld de,RECORD_SIZE
    add hl,de
    ld [RomDmaAddress],hl
    xor a
    ld [CcpCommandLength],a
    dec b
    jp z,StartCcp
    inc c
    ld a,TRACK_RECORDS
    cp c
    jp nz,NextRecord

    ; Go on in track 1.
    ld c,TRACK_1_FIRST_RECORD
    push bc
    ld c,1                          ; B still counts, but the ROM seeks by the low byte
    call SetTrack
    pop bc
    jr NextRecord
.endproc

;; CONST: tells whether a key is waiting. Every 256th call since the last read or write turns the drive motors off, so
;; that they stop while a program waits for a key.
;; Out: A = $FF when one is, else 0
;; Also: const (DRICPM22)
.proc ConsoleStatus
    ld hl,MotorTimer
    inc [hl]
    call z,TurnMotorsOff
    ld a,[IoByte]
    and CONSOLE_MASK
    ld l,Rom::SERIAL_STATUS
    jp z,CallRom
    ld l,Rom::KEYBOARD_STATUS
    jp CallRom
.endproc

;; CONIN: waits for a key, with the drive motors off. The ROM returns $80 to $91 for the arrows and the keypad, which
;; become the characters in <ArrowKeys> and <KeypadKeys>.
;; Out: A = the character
;; Also: conin (DRICPM22)
.proc ConsoleInput
    ;; What makes the ROM's code for one of those keys its place in the tables.
    KEY_MASK = $1F

    call TurnMotorsOff
    ld a,[IoByte]
    and CONSOLE_MASK
    ld l,Rom::SERIAL_INPUT
    jp z,CallRom
    ld l,Rom::KEYBOARD_INPUT
    call CallRom
    or a
    ret p
    and KEY_MASK
    ld hl,ArrowKeys
    ld c,a
    ld b,0
    add hl,bc
    ld a,[hl]
    ret
.endproc

;; Turns the drive motors off. The ROM turns them on again for the next read or write.
;; Keeps: BC, DE, HL
.proc TurnMotorsOff
    in a,[SYSTEM_PORT]
    set MOTORS_OFF_BIT,a
    out [SYSTEM_PORT],a
    ret
.endproc

;; CONOUT: prints a character on the console.
;; In: C = the character
;; Also: conout (DRICPM22)
.proc ConsoleOutput
    ld a,[IoByte]
    and CONSOLE_MASK
    ld l,Rom::SERIAL_OUTPUT
    jp z,CallRom
    ld l,Rom::VIDEO_OUTPUT
    jp CallRom
.endproc

;; READER: reads a character from the serial port, whatever the IOBYTE has.
;; Out: A = the character
;; Also: reader (DRICPM22)
.proc ReaderInput
    ld l,Rom::SERIAL_INPUT
    jp CallRom
.endproc

;; PUNCH: writes a character to the serial port, whatever the IOBYTE has.
;; In: C = the character
;; Also: punch (DRICPM22)
.proc PunchOutput
    ld l,Rom::SERIAL_OUTPUT
    jp CallRom
.endproc

;; LIST: prints a character on the printer.
;; In: C = the character
;; Also: list (DRICPM22)
.proc ListOutput
    ld a,[IoByte]
    and LIST_MASK
    ld l,Rom::SERIAL_OUTPUT
    jp z,CallRom
    ld l,Rom::PRINTER_OUTPUT
    cp LIST_PRINTER
    jp z,CallRom
    ld l,Rom::VIDEO_OUTPUT
    cp LIST_SCREEN
    jp z,CallRom
    ld l,Rom::SERIAL_OUTPUT
    jp CallRom
.endproc

;; LISTST: tells whether the printer can take a character. For the screen and for UL1: it never can.
;; Out: A = $FF when it can, else 0
;; Also: listst (DRICPM22)
.proc ListStatus
    ld a,[IoByte]
    and LIST_MASK
    ld l,Rom::SERIAL_OUTPUT_STATUS
    jp z,CallRom
    ld l,Rom::PRINTER_STATUS
    cp LIST_PRINTER
    jp z,CallRom
    xor a
    ret
.endproc

;; Resets the ROM's disk routines: puts their tables in RAM, and forgets the buffer and the drives' state.
.proc ResetDisks
    ld l,Rom::DISK_RESET
    jr CallRom
.endproc

;; HOME: moves the drive to track 0.
;; Also: home (DRICPM22)
.proc HomeDrive
    ld l,Rom::HOME
    jr CallRom
.endproc

;; SELDSK: selects a drive.
;; In: C = the drive, 0 for A:
;; Out: HL = its disk parameter header, or 0 when there is no such drive
;; Also: seldsk (DRICPM22)
.proc SelectDrive
    ld l,Rom::SELECT_DISK
    jr CallRom
.endproc

;; SETTRK: sets the track for the next read or write.
;; In: BC = the track
;; Also: settrk (DRICPM22)
.proc SetTrack
    ld l,Rom::SET_TRACK
    jr CallRom
.endproc

;; SETSEC: sets the record on the track for the next read or write.
;; In: C = the record
;; Also: setsec (DRICPM22)
.proc SetSector
    ld l,Rom::SET_SECTOR
    jr CallRom
.endproc

;; SETDMA: sets the address for the next read or write.
;; In: BC = the address
;; Also: setdma (DRICPM22)
.proc SetDma
    ld l,Rom::SET_DMA
    jr CallRom
.endproc

;; READ: reads the record.
;; Out: A = 0 when it was read, else 1
;; Also: read (DRICPM22)
.proc ReadRecord
    xor a
    ld [MotorTimer],a
    ld l,Rom::READ
    jr CallRom
.endproc

;; `WRITE`: writes the record.
;; In: C = 0 for a normal write, 1 for the directory's, 2 for the first in a new block
;; Out: A = 0 when it was written, else nonzero
;; Also: write (DRICPM22)
.proc WriteRecord
    xor a
    ld [MotorTimer],a
    ld l,Rom::WRITE
    ld a,[WriteAtOnce]
    or a
    jr z,CallRom
    ld c,WRITE_DIRECTORY
    jr CallRom
.endproc

;; SECTRAN: translates a record on the track to a sector.
;; In: BC = the record, DE = the drive's table, or 0
;; Out: HL = the sector
;; Also: sectran (DRICPM22)
.proc TranslateSector
    ld l,Rom::TRANSLATE_SECTOR
    jr CallRom                      ; to the next instruction
.endproc

;; Calls a routine in the ROM, with the ROM banked in and the stack above the banked memory.
;;
;; It works in the other register set while it banks, so that BC and DE reach the ROM, and what the ROM returns gets
;; back. A program loses what it kept in the other set's DE and AF.
;; In: L = the entry (<Rom>), BC = its parameter, DE = its parameter
;; Out: A = what the ROM returned, HL = the same
.proc CallRom
    exx
    in a,[SYSTEM_PORT]
    set ROM_BIT,a
    out [SYSTEM_PORT],a
    ld [CallerStack],sp
    ld sp,RomStack
    ld de,Return
    push de
    exx
    ld h,0
    jp [hl]

    ;; The ROM returns here: bank it out.
    Return:
    ex af,af'
    ld sp,[CallerStack]
    in a,[SYSTEM_PORT]
    res ROM_BIT,a
    out [SYSTEM_PORT],a
    ex af,af'
    ret
.endproc

;; Prints the text after the call, up to a 0, and returns to what follows it.
.proc PrintInline
    ex [sp],hl
    ld a,[hl]
    inc hl
    ex [sp],hl
    or a
    ret z
    ld c,a
    call ConsoleOutput
    jr PrintInline
.endproc

;; Counts <ConsoleStatus>'s calls since the last read or write, to turn the drive motors off.
MotorTimer:
    .byte 0

;; The caller's stack pointer during <CallRom>. The disk has 1 here, which means nothing.
CallerStack:
    .word 1

    ; The stack for the ROM's routines.
    .res $22

;; The top of that stack: the ROM's variables follow the BIOS.
RomStack:

.assert * = BIOS_BASE + $0200, "The BIOS ends where the ROM's variables start."
