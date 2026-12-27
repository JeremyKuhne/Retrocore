; retrocore: style=strict

;; The first 256 bytes of each of MSX-DOS2's three banks: the header of a disk ROM, its entries at fixed addresses, and
;; the change to another bank, which works because it is in all of them. The routines are the first bank's, but
;; <SelectBank> is in all. The last byte is the bank's number.

;; The header by which the computer's start finds the ROM: "AB", the addresses of its start and of its BASIC statements,
;; and none for a device or a program.
DiskHeader:
    .byte "AB"
    .word StartDisk
    .word HandleStatement
    .res 10, $00

;; Reads or writes sectors, an entry that every disk interface has. See <DriverTransfer>.
.proc TransferEntry
    JP DriverTransfer
.endproc

;; Tells if a drive's disk was changed. See <DriverCheckChange>.
.proc CheckChangeEntry
    JP DriverCheckChange
.endproc

;; Fills in a drive's <DriveTable>. See <DriverMakeTable>.
.proc MakeTableEntry
    JP DriverMakeTable
.endproc

;; Gives the text of the choices for formatting. See <DriverMenu>.
.proc MenuEntry
    JP DriverMenu
.endproc

;; Formats a disk. See <DriverFormat>.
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

;; Formats a disk with memory that the caller gives. See <AskAndFormat>.
;; In: HL = the memory's address, BC = its length
.proc FormatDiskEntry
    SCF
    JP AskAndFormat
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

;; Tells whether a key is waiting. See <KeyWaitingFunction>.
.proc KeyWaitingEntry
    JP KeyWaitingFunction
    .byte 0
    .word KernelTitle
    .byte 0, 0
.endproc

;; Starts the disk interface, with the first bank. See <StartInterface>.
.proc StartDisk
    XOR A
    CALL SelectBank
    JP StartInterface
.endproc

;; Answers a call of the extended BIOS, and then does what was in the hook before.
.proc ExtendedEntry
    CALL CallExtendedBios
    JP ExtendedBiosHook
.endproc

;; Runs <TimerHook> in the first bank, with every interrupt of the timer.
.proc TimerEntry
    PUSH AF
    LD A,[BankNumber]
    PUSH AF
    XOR A
    CALL SelectBank
    CALL TimerHook
    POP AF
    CALL SelectBank
    POP AF
    RET
.endproc

;; Calls a routine in another bank from the first one.
;; The results are the routine's.
;; In: IX = the routine, A = its bank, A' and F' = A and F for the routine, and the other registers for it
.proc CallBank
    CALL SelectBank
    EX AF,AF'
    CALL JumpToIx
    EX AF,AF'
    XOR A
    CALL SelectBank
    EX AF,AF'
    RET
    JumpToIx:
    JP [IX]
.endproc

    .res 13, $FF

;; Reads a character. See <CharacterInFunction>.
.proc CharacterInEntry
    JP CharacterInFunction
    .res 5, $FF
.endproc

;; Reads or writes sectors of the RAM disk. This entry and the next four are a driver's, for the RAM disk. See
;; <RamDiskTransfer>.
.proc RamDiskTransferEntry
    JP RamDiskTransfer
.endproc

;; Tells whether the RAM disk was changed. See <RamDiskCheckChange>.
.proc RamDiskCheckEntry
    JP RamDiskCheckChange
.endproc

;; Would fill in the RAM disk's <DriveTable>. See <RamDiskMakeTable>.
.proc RamDiskTableEntry
    JP RamDiskMakeTable
.endproc

;; Would give the choices for formatting the RAM disk. See <RamDiskMenu>.
.proc RamDiskMenuEntry
    JP RamDiskMenu
.endproc

;; Would format the RAM disk. See <RamDiskFormat>.
.proc RamDiskFormatEntry
    JP RamDiskFormat
.endproc

;; Writes a character. See <CharacterOutFunction>.
.proc CharacterOutEntry
    JP CharacterOutFunction
.endproc

    .res 109, $00

;; The number of the bank, which <SelectBank> puts into page 1.
BankNumber:
    .byte BANK
