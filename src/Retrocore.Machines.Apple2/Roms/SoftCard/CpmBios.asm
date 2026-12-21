; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the BIOS proper, the Z80's half ($AA00-$AFFF)
;;
;; The part of CP/M that Microsoft wrote for the Apple II: the 17 routines the BDOS calls for the console, the printer,
;; the reader and punch, and the disks, at the addresses CP/M 2.2 expects. The Z80 can reach the Apple's memory and I/O
;; but doesn't time the disk, so for a sector, or for the Monitor's screen routines, it calls the 6502's half
;; (CpmLoader.asm) through <Bios::Call6502>. CpmLayout.asm has the addresses the two halves share.
;;
;; The files, in memory order:
;;
;; - This one: the jump table, the disk parameter tables and the warm boot.
;; - CpmBiosDevices.asm: the console, printer, reader and punch, with the terminal codes' translation, and the drivers
;;   for the keyboard, the 40-column screen and Apple's three interface cards.
;; - CpmBiosDisk.asm: the disks, Digital Research's sector blocking and deblocking with 256-byte sectors.
;; - CpmBiosColdBoot.asm: the cold boot, whose memory the disk routines' variables and buffers take over afterwards.
;;
;; <CpmLoader:LoadSystem> reads the BIOS from track 2 (the disk driver's sectors 1 to 6) into the Apple's $BA00, the
;; Z80's $AA00. Microsoft's source is not published; the code is worked out from the disks, with names from the manual
;; (SOFTCARD80), and from Digital Research's sources (DRICPM22) for the jump table and the deblocking.
;; docs/conversions/SoftCard.md has the decisions.
;;
;; <VERSION_220B> chooses the version. Maintained by hand; SoftCardSourceTests pin each build by digest.

.cpu Z80

;; The Apple's address 0, as the Z80 sees it.
LOW_MEMORY = $F000

.include "CpmLayout.asm"

; CP/M's page zero.

;; The warm boot's jump at address 0.
WarmBootJump = $0000

;; The IOBYTE: two bits each, from bit 0 up, for the console, the reader, the punch and the printer (SOFTCARD80, page
;; 2-19).
IoByte = $0003

;; The drive the CCP is on, with the user number in bits 4-7.
CurrentDisk = $0004

;; The BDOS's jump at address 5.
BdosJump = $0005

;; The DMA buffer a program starts with.
DEFAULT_DMA = $0080

; The CCP and the BDOS.

;; The length of the command in the CCP's buffer; 0 leaves the CCP without a command left from before.
;; Also: comlen (DRICPM22)
CcpCommandLength = CCP_BASE + 7

;; The operand of the AND in the CCP's DIR that says when a line is full: the entries on a line less 1.
CcpDirMask = $98B2

;; The BDOS's entry.
BDOS_ENTRY = CCP_BASE + $0806

;; The BDOS's vector for a write to a read-only disk (2 bytes): `Bdos Err On A: R/O`.
;; Also: roderr (DRICPM22)
BdosReadOnlyError = CCP_BASE + $080D

; The Apple's switches and the Monitor's variables, at the Z80's addresses.

;; The keyboard: bit 7 set when a key is waiting.
;; Also: KBD (A2RM78, A2RM79)
Keyboard = $E000

;; Any access takes the key waiting.
;; Also: KBDSTRB (A2RM78, A2RM79)
KeyboardStrobe = $E010

;; Any access turns on the text screen.
;; Also: TXTSET (A2RM78, A2RM79)
TextOn = $E051

;; Any access turns off every card's expansion ROM, so that the next access to a card's $Cn00 page turns on its own.
ExpansionRomOff = $EFFF

;; The Monitor's cursor column; the row, <Monitor:CV>, is the byte after.
;; Also: CH (A2RM78, A2RM79)
CursorColumn = $F024

;; The Monitor's address of the cursor's line, at the 6502's address (2 bytes).
;; Also: BASL (A2RM78, A2RM79)
TextBase = $F028

;; The mask the Monitor puts on characters: $FF for normal, $3F for inverse.
;; Also: INVFLG (A2RM78, A2RM79)
InverseMask = $F032

;; The 6502's A for a subroutine, and after it.
;; Also: ACC (A2RM78, A2RM79)
SavedA = $F045

;; The 6502's X for a subroutine, and after it.
;; Also: XREG (A2RM78, A2RM79)
SavedX = $F046

;; The 6502's Y for a subroutine, and after it. The manual's table (SOFTCARD80, page 2-24) swaps X and Y.
;; Also: YREG (A2RM78, A2RM79)
SavedY = $F047

;; The Apple's page zero, as the high byte of the Z80's address.
APPLE_PAGE_ZERO = $F0

;; The mask <InverseMask> holds for normal characters.
NORMAL_MASK = $FF

;; The mask <InverseMask> holds for inverse characters.
INVERSE_MASK = $3F

; The Monitor's routines the BIOS has the 6502 call, at the 6502's addresses.

;; <Monitor:BaseAddress>: sets the line's address for row A.
;; Also: BASCALC (A2RM78, A2RM79)
BaseAddress = $FBC1

;; <Monitor:AdvanceCursor>: moves the cursor right.
;; Also: ADVANCE (A2RM78, A2RM79)
AdvanceCursor = $FBF4

;; <Monitor:CursorUp>: moves the cursor up.
;; Also: UP (A2RM78, A2RM79)
CursorUp = $FC1A

;; <Monitor:ClearToEndOfWindow>: clears to the end of the page.
;; Also: CLREOP (A2RM78, A2RM79)
ClearToEndOfWindow = $FC42

;; <Monitor:Home>: clears the screen and moves the cursor to the top left.
Home = $FC58

;; <Monitor:ClearToEndOfLine>: clears to the end of the line.
;; Also: CLREOL (A2RM78, A2RM79)
ClearToEndOfLine = $FC9C

;; <Monitor:ScreenOut>: prints the character in A on the screen.
;; Also: COUT1 (A2RM78, A2RM79)
ScreenOut = $FDF0

; Control characters.

;; Carriage return.
CR = $0D

;; Line feed.
LF = $0A

;; CP/M's end of file, Control-Z.
END_OF_FILE = $1A

; Opcodes written as bytes: two whose operand is the instruction after, which so is skipped, and three the BIOS stores
; to make or change an instruction.

;; `LD BC,nn`: skips the two-byte instruction after it.
LD_BC_WORD = $01

;; `LD HL,nn`: skips the two-byte instruction after it.
LD_HL_WORD = $21

;; `LD A,n`.
LD_A_BYTE = $3E

;; `JP nn`.
JP_WORD = $C3

;; `RET`.
RET_OPCODE = $C9

; The disks.

;; The drives the BIOS has room for: three controllers' two.
DRIVE_COUNT = 6

;; The 128-byte records on a track.
TRACK_RECORDS = 32

;; The records in a 1K block.
BLOCK_RECORDS = 8

;; The last 1K block of a disk, from 0: 128 blocks on tracks 3 to 34.
LAST_BLOCK = 127

;; The last directory entry, from 0: 48 entries, though the directory's two blocks could hold 64.
LAST_DIRECTORY_ENTRY = 47

;; The bytes of a drive's checksum vector: one for every four directory entries.
CHECKSUM_SIZE = (LAST_DIRECTORY_ENTRY + 1) / 4

;; The bytes of a drive's allocation vector: a bit for each block.
ALLOCATION_SIZE = (LAST_BLOCK + 1) / 8

;; The bytes of a record, CP/M's unit of reading and writing; it holds four directory entries.
RECORD_SIZE = 128

.org BIOS_BASE

;; The BIOS: the Z80's half of what CP/M needs of the Apple.
.scope Bios

;; The jump table the BDOS and programs call the BIOS through, three bytes to an entry, in the order CP/M 2.2 sets. The
;; names after each are the CP/M manual's (CPM22OSM); Digital Research's source's are in the routines' `Also:`
;; sections. LISTST and SECTRAN are in the table itself.
;;
;; The cold boot's entry becomes a RET once it has run, and the last two entries are the routines themselves.
JumpTable:
    jp ColdBoot                     ; BOOT

;; The warm boot's entry, where the jump at address 0 goes.
;; Also: wboote (DRICPM22)
WarmBootEntry:
    jp WarmBoot                     ; WBOOT
    jp ConsoleStatus                ; CONST
    .if VERSION_220B
    jp RedefinedInput               ; CONIN
    .else
    jp ConsoleInput                 ; CONIN
    .endif
    jp ConsoleOutput                ; CONOUT
    jp ListOutput                   ; LIST
    jp Punch                        ; PUNCH
    jp Reader                       ; READER
    jp Home                         ; HOME
    jp SelectDisk                   ; SELDSK
    jp SetTrack                     ; SETTRK
    jp SetSector                    ; SETSEC
    jp SetDma                       ; SETDMA
    jp ReadRecord                   ; READ
    jp WriteRecord                  ; WRITE
    xor a                           ; LISTST: 0, never known to be ready
    ret
    nop
    ld h,b                          ; SECTRAN: the same number, as the interleave is the BIOS's own
    ld l,c
    ret
.assert * - JumpTable = 17 * 3, "The jump table has 17 entries."

;; A drive's disk parameter header, 16 bytes: no sector translation, the BDOS's six work bytes, the directory buffer all
;; drives share, the parameter block, and the drive's own checksum and allocation vectors.
;; Parameters: drive = the drive, 0 for A:
.macro DiskHeader drive
    .word 0, 0, 0, 0
    .word DirectoryBuffer, DiskParameters
    .word ChecksumVectors + (drive) * CHECKSUM_SIZE
    .word AllocationVectors + (drive) * ALLOCATION_SIZE
.endmacro

;; The disk parameter headers, one for each drive, A: to F:. <SelectDisk> returns one's address.
;; Also: dpbase (DRICPM22)
DiskHeaders:
    .repeat DRIVE_COUNT, Drive
    DiskHeader Drive
    .endrepeat

;; The disk parameter block, the same for all drives: a 16-sector disk with its first three tracks for the system.
;; Also: dpblk (DRICPM22)
DiskParameters:
    .word TRACK_RECORDS             ; SPT, the records on a track
    .byte 3, BLOCK_RECORDS - 1      ; BSH and BLM, for 1K blocks
    .byte 0                         ; EXM, one extent to a directory entry
    .word LAST_BLOCK                ; DSM
    .word LAST_DIRECTORY_ENTRY      ; DRM
    .byte %11000000, 0              ; AL0 and AL1, the directory's two blocks
    .word CHECKSUM_SIZE             ; CKS
    .word SYSTEM_TRACKS             ; OFF

;; Resets the interface cards the cold start found: the communications cards' ACIAs, and the serial cards through their
;; own firmware.
;;
;; It runs at each boot, warm ones too.
;; Uses: AF, DE, HL
.proc InitializeCards

    ;; The ACIA's command to reset itself.
    ACIA_RESET = $03

    ;; The ACIA's command for eight bits, one stop bit, no parity, the clock over 16 and no interrupts.
    ACIA_MODE = $15

    ;; The serial card's firmware's entry that sets the card up, at the 6502's address.
    SERIAL_INITIALIZE = $C800

    ld de,7                         ; the slots, from 7 down

    ;; Looks at slot E's card.
    NextSlot:
    ld hl,DiskCount                 ; the byte before slot 1's type
    add hl,de
    ld a,[hl]
    sub CARD_COMMUNICATIONS
    jr nz,NotCommunications
    call AciaAddress
    ld [hl],ACIA_RESET
    ld [hl],ACIA_MODE

    ;; Is it a serial card?
    NotCommunications:
    dec a
    jr nz,NotSerial
    call SelectSerialCard
    ld hl,SERIAL_INITIALIZE
    call Call6502

    ;; Goes on to the next slot down.
    NotSerial:
    dec e
    jr nz,NextSlot
    ret
.endproc

;; Gives the address of a slot's ROM, $En00 to the Z80.
;; In: E = the slot
;; Out: HL = the address, A = its high byte
;; Keeps: BC, DE
.proc SlotRomAddress
    ld hl,$E000
    ld a,e
    or h
    ld h,a
    ret
.endproc

;; The warm boot, which ends a program: reads the CCP and the BDOS again and starts the CCP.
;; Also: wboot (DRICPM22)
.proc WarmBoot
    ld sp,DEFAULT_DMA
    ld a,[TextOn]
    ld hl,LOAD_SYSTEM_6502
    .if VERSION_220B
    call ReloadSystem
    .else
    call Call6502
    .endif
    call InitializeCards
    ; Falls into StartCcp.
.endproc

;; Sets up page zero and the disk routines and enters the CCP on the current disk. Both boots end here.
;; Also: gocpm (DRICPM22)
.proc StartCcp
    xor a
    ld [UnallocatedCount],a
    ld [HostActive],a
    ld a,JP_WORD
    ld [WarmBootJump],a
    ld hl,WarmBootEntry
    ld [WarmBootJump + 1],hl
    ld [BdosJump],a
    ld hl,BDOS_ENTRY
    ld [BdosJump + 1],hl
    ld bc,DEFAULT_DMA
    call SetDma

    ;; Has DIR print two entries to a line for the 40-column screen; the cold boot makes the operand 3, four entries,
    ;; when slot 3 has a terminal.
    LoadDirMask:
    ld a,1
    ld [CcpDirMask],a
    ld a,[CurrentDisk]
    ld c,a
    jp CCP_BASE
.endproc

.endscope

.include "CpmBiosDevices.asm"
.include "CpmBiosDisk.asm"
.include "CpmBiosColdBoot.asm"
