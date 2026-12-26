; retrocore: style=strict

;; The start of the disk ROM ($4000-$40B7): its header, the entries at fixed addresses, and the calls to the BIOS.

;; The header by which the computer's start finds the ROM: "AB", the addresses of its start and of its BASIC statements,
;; and none for a device or a program.
DiskHeader:
    .byte $41, $42
    .word StartInterface
    .word HandleStatement
    .res 10, $00

;; Reads or writes sectors, an entry that every disk interface has: the MSX-DOS of the first interface calls the others'
;; here. See <DriverTransfer>.
;; Also: DSKIO (MSXTDB)
.proc TransferEntry
    JP DriverTransfer
.endproc

;; Tells if a drive's disk was changed. See <DriverCheckChange>.
;; Also: DSKCHG (MSXTDB)
.proc CheckChangeEntry
    JP DriverCheckChange
.endproc

;; Fills in a drive's <DriveTable>. See <DriverMakeTable>.
;; Also: GETDPB (MSXTDB)
.proc MakeTableEntry
    JP DriverMakeTable
.endproc

;; Gives the text of the choices for formatting. See <DriverMenu>.
;; Also: CHOICE (MSXTDB)
.proc MenuEntry
    JP DriverMenu
.endproc

;; Formats a disk. See <DriverFormat>.
;; Also: DSKFMT (MSXTDB)
.proc FormatEntry
    JP DriverFormat
.endproc

;; Stops the drives' motors. See <DriverStopMotors>.
.proc StopMotorsEntry
    JP DriverStopMotors
.endproc

;; Starts Disk BASIC, for MSX-DOS's `BASIC` command. See <StartDiskBasic>.
.proc StartBasic
    JP StartDiskBasic
.endproc

;; Formats a disk with memory that the caller gives, for MSX-DOS's `FORMAT` command. See <FormatDisk>.
;; In: HL = the memory's address, BC = its length
.proc FormatDiskEntry
    SCF
    JP FormatForBasic::FormatDisk
.endproc

;; Stops the motors of all interfaces' drives. See <StopAllMotors>.
.proc StopAllMotorsEntry
    JP StopAllMotors
    NOP
.endproc

;; Finds the ROM's own slot. See <GetSlot>.
.proc GetPageSlot
    JP GetSlot
.endproc

;; Tells where the memory that MSX-DOS uses starts.
;; Out: HL = <DosBottom>
.proc GetDosBottom
    LD HL,[DosBottom]
    RET
.endproc

;; Looks for a key without taking it.
;;
;; Control STOP counts as control C. The key is kept in <KeyAhead> for <TakeKey>.
;; Out: zero = set for no key, A = the key
;; Keeps: BC, DE, HL
.proc CheckKey
    PUSH IX
    LD IX,$00B7
    CALL CallMainRom
    POP IX
    JR NC,NotBroken
    LD A,CHAR_CTRL_C
    LD [HasKeyAhead],A
    LD [KeyAhead],A
    AND A
    RET
    NotBroken:
    LD A,[HasKeyAhead]
    AND A
    LD A,[KeyAhead]
    RET NZ

    ; Take a key only if there is one.
    PUSH IX
    LD IX,$009C
    CALL CallMainRom
    POP IX
    RET Z
    LD A,$FF
    LD [HasKeyAhead],A
    PUSH IX
    LD IX,$009F
    CALL CallMainRom
    POP IX
.endproc

;; Notes a key as read ahead, once the caller has set <HasKeyAhead>.
;; In: A = the key
;; Out: zero = clear, A = the key
;; Keeps: BC, DE, HL
.proc KeepKey
    LD [KeyAhead],A
    PUSH BC
    LD B,0
    INC B
    POP BC
    RET
.endproc

;; Takes the next key, and waits for it if need be.
;; Out: A = the key
;; Keeps: BC, DE, HL
.proc TakeKey
    PUSH HL
    LD HL,HasKeyAhead
    XOR A
    CP [HL]
    LD [HL],A
    INC HL
    LD A,[HL]
    POP HL
    RET NZ                              ; the key read ahead
    PUSH IX
    LD IX,$009F
    CALL CallMainRom
    POP IX
    RET
.endproc

;; Shows a character on the screen.
;; In: A = the character
;; Keeps: A, BC, DE, HL, IX, IY
.proc ShowCharacter
    PUSH IX
    LD IX,$00A2
    CALL CallMainRom
    POP IX
    RET
.endproc

;; Prints a character.
;; In: A = the character
;; Keeps: BC, DE, HL, IX, IY
.proc PrintCharacter
    PUSH IX
    LD IX,Bios::PrinterOut
    CALL CallMainRom
    POP IX
    RET
.endproc

;; Function $00: ends a program. From Disk BASIC, that is a warm start of BASIC.
;;
;; It goes on in <CallMainRom>.
.proc EndProgram
    LD IX,Basic::WarmStart
.endproc

;; Calls a routine of the BIOS or BASIC, in the main ROM's slot.
;; In: IX = the routine
;; Keeps: IY
.proc CallMainRom
    PUSH IY
    LD IY,[ExpandedSlots-1]             ; the main ROM's slot in its high byte
    CALL Bios::CallSlot
    EI
    POP IY
    RET
.endproc
