; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the BIOS's cold boot, and the variables that take its place ($AEA8-$AFFF)
;;
;; The Z80 comes here through the first entry of the jump table when the 6502 has loaded CP/M. The cold boot fits the
;; drivers to the cards, signs on and starts the CCP. It runs once, so its memory then holds the disk routines'
;; variables, the directory buffer and the drives' vectors, which are laid over it at the end of this file.

; Bios: the cold boot.
.scope Bios continued

;; Starts CP/M: fits the drivers to the cards, signs on and enters the CCP on drive A:.
;;
;; <CardTypes> says what is in each slot, as the 6502's cold start found it.
;; Also: boot (DRICPM22)
.proc ColdBoot

    ;; Where the stack starts.
    STACK = $0100

    ;; The IOBYTE to start with: CRT:, PTR:, PTP: and LPT:.
    FIRST_IO_BYTE = %10010101

    ;; The two bytes that go in <KeyboardStatus>, which has the mistake.
    KEYBOARD_STATUS_PATCH = $1FB0

    ;; The operand of the CCP's AND for four entries of DIR to a line.
    WIDE_DIR_MASK = 3

    ;; The bytes of <DefaultVectors>.
    VECTORS_SIZE = 22

    ld sp,STACK
    ld a,RET_OPCODE
    ld [JumpTable],a                ; the cold boot runs once
    ld a,FIRST_IO_BYTE
    ld [IoByte],a
    ld hl,[CardAddress]
    ld [Call6502::Switch + 1],hl
    xor a
    ld [CurrentDisk],a

    ; Slot 3: a terminal on a communications or a serial card takes the place of the keyboard and screen.
    ld a,[CardTypes + CONSOLE_SLOT - 1]
    cp CARD_SERIAL + 1
    jr nc,Printer
    sub CARD_COMMUNICATIONS
    jr c,Printer
    jr nz,Terminal
    ld hl,KEYBOARD_STATUS_PATCH
    ld [KeyboardStatus::Load + 2],hl

    ;; Sets the terminal's drivers; A = 0 for a communications card and 1 for a serial card.
    Terminal:
    push af
    call FindOutput
    pop af
    ld [ScreenOutput::Driver + 1],hl
    call FindInput
    ld [KeyboardInput::Driver + 1],hl
    ld a,WIDE_DIR_MASK
    ld [StartCcp::LoadDirMask + 1],a

    ;; Slot 1: the printer, on any of the three cards.
    Printer:
    ld a,[CardTypes + PRINTER_SLOT - 1]
    sub CARD_COMMUNICATIONS
    jr c,PunchAndReader
    call FindOutput
    ld [PrinterOutput::Driver + 1],hl
    ld e,$80                        ; nothing uses it

    ;; Slot 2: the punch, on any of the three cards, and the reader, on any but the parallel card.
    PunchAndReader:
    ld a,[CardTypes + READER_SLOT - 1]
    sub CARD_COMMUNICATIONS
    jr c,NoReader
    push af
    call FindOutput
    ld [PunchOutput::Driver + 1],hl
    pop af
    cp CARD_PARALLEL - CARD_COMMUNICATIONS
    jr nc,NoReader
    call FindInput
    ld [ReaderInput::Driver + 1],hl
    jr SetVectors

    ;; No reader: it returns the end of a file.
    NoReader:
    ld hl,END_OF_FILE << 8 | LD_A_BYTE
    ld [ReaderInput::Driver],hl
    ld a,RET_OPCODE
    ld [ReaderInput::Driver + 2],a

    ;; Sets the vectors, if the I/O Configuration Block on the disk had none: a high byte of 0 says so.
    SetVectors:
    ld a,[ConsoleStatusVector + 1]
    or a
    jr nz,SignOn
    ld hl,DefaultVectors
    ld de,ConsoleStatusVector
    ld bc,VECTORS_SIZE
    ldir

    ;; Clears the screen, in 2.20 sets normal characters, and prints <SignOnText>.
    SignOn:
    call InitializeCards
    ld a,[SoftwareScreenTable + SCREEN_FUNCTIONS + SCREEN_CLEAR]
    call PrintCode
    ld a,[SoftwareScreenTable + SCREEN_FUNCTIONS + SCREEN_NORMAL]
    .if VERSION_220B
    ld a,[PrintCode]                ; 2.20B no longer sends it: one byte turns the CALL into this
    .else
    call PrintCode
    .endif
    ld hl,SignOnText

    ;; Prints the next character.
    NextCharacter:
    ld a,[hl]
    or a
    jp z,StartCcp
    push hl
    call PrintA
    pop hl
    inc hl
    jr NextCharacter
.endproc

;; The output drivers for card types 3, 4 and 5.
OutputDrivers:
    .word CommunicationsOutput, SerialOutput, ParallelOutput

;; The input drivers for card types 3 and 4.
InputDrivers:
    .word CommunicationsInput, SerialInput

;; Gives the input driver for a card.
;; In: A = the card's type less <CARD_COMMUNICATIONS>, 0 or 1
;; Out: HL = the driver's address
;; Keeps: BC, DE
.proc FindInput
    ld hl,InputDrivers
    jr FindOutput::Find
.endproc

;; Gives the output driver for a card.
;; In: A = the card's type less <CARD_COMMUNICATIONS>, 0 to 2
;; Out: HL = the driver's address
;; Keeps: BC, DE
;; Entry: Find = takes the entry A of the table at HL
.proc FindOutput
    ld hl,OutputDrivers

    ;; Takes entry A of the table at HL, which lies within a page.
    Find:
    add a,a
    add a,l
    ld l,a
    ld a,[hl]
    inc l
    ld h,[hl]
    ld l,a
    ret
.endproc

;; Prints a code of the software screen function table, after its lead-in when it has one.
;; In: A = the table's byte
.proc PrintCode
    or a
    jp p,Print
    push af
    ld a,[SoftwareScreenTable + SCREEN_LEAD_IN]
    call PrintA
    pop af

    ;; Prints the code; <OutputCharacter> takes no notice of its bit 7.
    Print:
    jp PrintA
.endproc

;; What the cold boot prints, up to a 0.
SignOnText:
    .byte CR, LF, CR, LF, CR, LF
    .byte "Apple ][ CP/M", CR, LF
    .if VERSION_220B
    .byte "44K Ver. 2.20B", CR, LF
    .byte "(C) 1980 Microsoft", CR, LF, LF, 0
    .else
    .byte "44K Ver. 2.20", CR, LF
    .byte "(C) 1980 Microsoft", CR, LF, CR, LF, 0
    .endif

;; The vectors for a disk whose I/O Configuration Block has none.
;;
;; They are the BIOS's own routines, without the terminal driver in the block. 2.20B's are 2.20's, whose console input
;; no longer works there: see <RedefinedInput>.
DefaultVectors:
    .word KeyboardStatus
    .word RedefinedInput, RedefinedInput
    .word ScreenOutput, ScreenOutput
    .word ReaderInput, ReaderInput
    .word PunchOutput, PunchOutput
    .word PrinterOutput, PrinterOutput
.assert * - DefaultVectors = ColdBoot::VECTORS_SIZE, "There are 11 vectors."

    ; Leftover: what was 128 bytes before, from the end of ColdBoot's loop to PrintCode, a second time.
    .byte $42, $AB, $E1, $23, $18, $F3, $DF, $AC, $04, $AD, $31, $AD, $12, $AD, $1C, $AD
    .byte $21, $50, $AF, $18, $03, $21, $4A, $AF, $87, $85, $6F, $7E, $2C, $66, $6F, $C9
    .byte $B7, $F2, $70, $AF, $F5, $3A, $97, $F3, $CD, $42, $AB, $F1

; Past the variables, so these stay: a routine, and in 2.20B a second one.

;; Gives the record chosen, for <TransferRecord>.
;; Out: A = the record, carry = clear
;; Keeps: BC, DE, HL
.proc GetRecord
    ld a,[Record]
    or a
    ret
.endproc

.if VERSION_220B
;; Reads the CCP and the BDOS again and clears the CCP's command, for <WarmBoot>: 2.20B's.
;;
;; The CCP's buffer comes from the disk, and could hold a command there.
;; In: HL = <LOAD_SYSTEM_6502>
;; Uses: AF
.proc ReloadSystem
    call Call6502
    xor a
    ld [CcpCommandLength],a
    ret
.endproc

    ; Leftover, as above.
    .byte $65, $20, $5D
.else
    ; Leftover, as above.
    .byte $0D, $0A, $0D, $0A, $41, $70, $70, $6C, $65, $20, $5D
.endif
.assert * = BIOS_BASE + $0600, "The BIOS is six sectors."

; The variables, over the cold boot. Several are read and written in pairs, a 16-bit register at a time.
.dum ColdBoot

;; The track the BDOS asked for.
;; Also: sektrk (DRICPM22)
Track:
    .res 1

;; The record on the track the BDOS asked for.
;; Also: seksec (DRICPM22)
Record:
    .res 1

;; The coordinates of a cursor address: the column, then the row.
Cursor:
    .res 2

;; The CCP's drive before the last one selected, for <SelectDisk> to go back to.
PreviousDrive:
    .res 1

;; The drive the BDOS asked for.
;; Also: sekdsk (DRICPM22)
SelectedDrive:
    .res 1

;; The drive of the sector in the buffer; <Request> has its track and sector.
;; Also: hstdsk (DRICPM22)
HostDrive:
    .res 1

;; Not 0 when the buffer holds a sector.
;; Also: hstact (DRICPM22)
HostActive:
    .res 1

;; Not 0 when the buffer has a record the disk hasn't.
;; Also: hstwrt (DRICPM22)
HostDirty:
    .res 1

;; Not 0 for a read, 0 for a write.
;; Also: readop (DRICPM22)
ReadOperation:
    .res 1

;; The write's type, from C.
;; Also: wrtype (DRICPM22)
WriteType:
    .res 1

;; Not 0 when the sector must be read before the record is moved.
;; Also: rsflag (DRICPM22)
MustRead:
    .res 1

;; The records of a new block not yet written.
;; Also: unacnt (DRICPM22)
UnallocatedCount:
    .res 1

;; The new block's drive.
;; Also: unadsk (DRICPM22)
UnallocatedDrive:
    .res 1

;; The track of the new block's next record.
;; Also: unatrk (DRICPM22)
UnallocatedTrack:
    .res 1

;; The new block's next record.
;; Also: unasec (DRICPM22)
UnallocatedRecord:
    .res 1

;; The address of the DMA buffer.
;; Also: dmaadr (DRICPM22)
DmaAddress:
    .res 2

;; The BDOS's buffer for a record of the directory.
;; Also: dirbf (DRICPM22)
DirectoryBuffer:
    .res RECORD_SIZE

;; The drives' allocation vectors, a bit for each block.
AllocationVectors:
    .res DRIVE_COUNT * ALLOCATION_SIZE

;; The drives' checksum vectors, a byte for each record of the directory.
ChecksumVectors:
    .res DRIVE_COUNT * CHECKSUM_SIZE
.assert * <= GetRecord, "The variables end before GetRecord."
.dend

.endscope
