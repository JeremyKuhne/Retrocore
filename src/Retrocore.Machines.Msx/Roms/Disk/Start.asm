; retrocore: style=strict

;; The start of the disk ROM, of MSX-DOS and of Disk BASIC ($576F-$5F94).
;;
;; Each disk interface's ROM runs <StartInterface> as the computer starts. The first one keeps the work area from $F1C9
;; to $F37F, and notes each one's drives in <Interfaces>. Once all cartridges have started, <StartSystem> takes over in
;; the first one's ROM: with a boot sector that says so, and 64K of RAM, it starts MSX-DOS, and otherwise Disk BASIC.
;;
;; Holding SHIFT at the start keeps the disk ROMs out. Holding CTRL leaves a single drive at that, for which the ROM
;; otherwise acts as two.

;; Starts a disk interface, called through <DiskHeader>.
;; Out: carry = set if there is no memory for its work area
.proc StartInterface
    CALL DriverStart
    DI
    LD A,[DeviceId]
    AND A
    RET M                               ; the disk ROMs are kept out
    JP NZ,StartNextInterface

    ; This is the first interface. There is an extended BIOS now, whose hooks do nothing yet.
    LD HL,HooksReady
    BIT 0,[HL]
    JR NZ,CheckMemory
    SET 0,[HL]
    LD HL,HookExtended
    LD B,$0F
    ClearExtended:
    LD [HL],$C9
    INC HL
    DJNZ ClearExtended

    ; It needs 16K of RAM, and SHIFT not held.
    CheckMemory:
    LD HL,[RamStart]
    LD DE,$C001
    RST $20
    JR NC,KeepOut
    LD A,MODIFIER_ROW
    CALL Bios::ReadKeyRow
    DI
    RRCA
    JR C,TakeWorkArea
    LD A,CHAR_BELL
    RST $18
    ;; Keeps all disk ROMs out.
    KeepOut:
    LD A,$FF
    LD [DeviceId],A
    RET

    ; Take the memory from <PrintTextInRam> up to the BIOS's variables, with the driver's below it, and clear it.
    TakeWorkArea:
    LD HL,ReadPrimary + DRIVER_WORK_BYTES
    LD DE,PrintTextInRam
    AND A
    SBC HL,DE
    CALL NC,TakeMemory
    RET C
    PUSH HL
    LD HL,$10000 + PrintTextInRam - ReadPrimary
    LD BC,PrintTextInRam
    ClearWorkArea:
    XOR A
    LD [BC],A
    INC BC
    INC HL
    LD A,L
    OR H
    JR NZ,ClearWorkArea
    LD [AutoLine],HL                    ; for now the largest sector's size: see <PutDrives>
    LD B,4 * 2 + 4 * 3
    LD HL,Interfaces
    ClearInterfaces:
    LD [HL],A
    INC HL
    DJNZ ClearInterfaces

    ; MSX-DOS's hooks do nothing yet.
    LD HL,HookChangeDisk
    LD B,EntryNumber-HookChangeDisk
    ClearHook:
    LD [HL],$C9
    INC HL
    DJNZ ClearHook

    ; Make <ReadPrimarySlots>.
    LD A,$DB
    LD HL,$C9A8
    LD [ReadPrimarySlots],A
    LD [$F366],HL

    ; Is CTRL held? <DriverDrive> is 0 for now if it is.
    LD A,MODIFIER_ROW
    CALL Bios::ReadKeyRow
    AND 2
    LD [DriverDrive],A
    LD A,CHAR_BELL
    RST $18

    ; The hook for the end of the start is to call <StartSystem>.
    LD HL,StartHook
    LD DE,HookClearForRun
    LD BC,START_HOOK_BYTES
    LDIR
    CALL GetPageSlot
    LD [HookClearForRun+1],A
    POP DE
    JR StartNextInterface::PutDrives
.endproc

;; What <HookClearForRun> becomes: a call to <StartSystem>, with the ROM's slot to be filled in.
StartHook:
    RST $30
    .byte 0
    .word StartSystem
    RET

;; The bytes of the <StartHook>.
START_HOOK_BYTES = * - StartHook

;; Starts an interface after the first one.
.proc StartNextInterface
    LD HL,Interfaces
    LD B,4
    XOR A
    AddDrives:
    ADD A,[HL]
    JP C,TakeMemoryOrStop::OutOfMemory
    INC HL
    INC HL
    DJNZ AddDrives

    ; Without room for eight drives in all there is nothing to do.
    CP 8
    RET NC
    LD HL,DRIVER_WORK_BYTES
    CALL TakeMemory
    RET C
    EX DE,HL

    ; Note the driver's work area, and make room for the largest sector.
    PutDrives:
    CALL FindSlotWork
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[AutoLine]
    LD DE,SECTOR_SIZE
    RST $20
    JR NC,FindFree
    LD [AutoLine],DE
    FindFree:
    LD DE,Interfaces
    LD BC,$0400
    NextInterface:
    LD A,[DE]
    AND A
    JR Z,CountDrives
    ADD A,C
    LD C,A
    INC DE
    INC DE
    DJNZ NextInterface
    JP TakeMemoryOrStop::OutOfMemory

    ; The driver tells how many drives there are. Beyond eight in all they aren't used.
    CountDrives:
    LD A,[DriverDrive]
    AND A
    LD A,C
    CALL DriverCountDrives
    ADD A,L
    CP 9
    LD A,L
    JR C,PutCount
    LD A,MAXIMUM_DRIVES
    SUB C
    PutCount:
    PUSH BC
    LD [DE],A
    INC DE
    CALL GetPageSlot
    LD [DE],A
    POP BC
    LD B,0

    ; Make a <DriveTable> for each.
    LD HL,DriveTables
    ADD HL,BC
    ADD HL,BC
    PUSH HL
    DEC DE
    LD A,[DE]
    PUSH AF
    LD C,A
    LD DE,.sizeof(DriveTable)
    CALL Multiply
    LD L,C
    LD H,B
    CALL TakeMemoryOrStop
    EX DE,HL
    POP AF
    POP HL
    NextTable:
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    LD HL,DriverDefaultTable
    LD BC,.sizeof(DriveTable)
    LDIR
    POP HL
    DEC A
    JR NZ,NextTable
    CALL DriverInitialize
    LD HL,DeviceId
    INC [HL]
    RET
.endproc

;; Starts MSX-DOS or Disk BASIC, once BASIC would start.
.proc StartSystem
    ; Only once, and only if there is an interface that works.
    LD HL,HookClearForRun
    LD B,5                              ; the hook's bytes
    ClearHook:
    LD [HL],$C9
    INC HL
    DJNZ ClearHook
    LD HL,DeviceId
    XOR A
    CP [HL]
    LD [HL],A
    RET P

    ; Copy the routines and tables for RAM.
    CALL SetTypeHook
    LD [DiskRomSlot],A
    LD HL,RamPrintText
    LD DE,PrintTextInRam
    LD BC,RamRoutinesEnd-RamPrintText
    LDIR

    ; Take the first bytes of two-byte characters, and the date's form, from the BIOS.
    LD HL,MainRomWideCharacters
    LD DE,WideCharacters
    LD BC,4
    LDIR
    LD A,[Bios::Version]
    RRCA
    RRCA
    RRCA
    RRCA
    AND 7
    LD [DateForm],A

    ; Nothing is in the buffers, and the date isn't known.
    LD A,$FF
    LD [BufferDrive],A
    LD [DirectoryDrive],A
    LD [DayCount+1],A
    LD A,CHAR_RETURN
    LD [ConsoleLine+$82],A
    LD A,DEFAULT_FILES
    LD [FileLimit],A
    LD HL,FIRST_STORED_DATE
    LD [StoredDate],HL

    ; The entries in high memory are jumps.
    LD B,8
    LD HL,SelectDiskRom
    NextJump:
    LD [HL],$C3
    INC HL
    INC HL
    INC HL
    DJNZ NextJump

    ; Take three buffers for sectors.
    LD HL,[AutoLine]
    PUSH HL
    CALL TakeMemoryOrStop
    LD [SectorBuffer],HL
    POP HL
    PUSH HL
    CALL TakeMemoryOrStop
    LD [DataBuffer],HL
    POP HL
    CALL TakeMemoryOrStop
    LD [DirectoryBuffer],HL
    LD HL,Interfaces
    LD B,4
    XOR A
    AddDrives:
    ADD A,[HL]
    JP C,TakeMemoryOrStop::OutOfMemory
    INC HL
    INC HL
    DJNZ AddDrives
    CP 9
    JP NC,TakeMemoryOrStop::OutOfMemory
    LD [DriveCount],A                   ; the number of all drives
    LD B,A
    LD C,0

    ; Take memory for each drive's FAT, with a byte for its state before it.
    LD HL,DriveTables
    NextDrive:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    PUSH DE
    POP IX
    LD [IX+DriveTable::DRIVE],C
    INC C
    PUSH BC
    LD C,[IX+DriveTable::SECTOR_SIZE]
    LD B,[IX+DriveTable::SECTOR_SIZE+1]
    LD E,[IX+DriveTable::FAT_SECTORS]
    LD D,0
    CALL Multiply
    INC BC
    LD L,C
    LD H,B
    CALL TakeMemoryOrStop
    LD [WorkBottom],HL
    LD [HL],FAT_UNKNOWN
    INC HL
    LD [IX+DriveTable::FAT],L
    LD [IX+DriveTable::FAT+1],H
    POP BC
    POP HL
    DJNZ NextDrive

    ; The auxiliary device gives an end of file, and takes anything.
    LD HL,HookAuxiliaryIn
    LD [HL],$3E
    INC HL
    LD [HL],CHAR_END_OF_FILE
    LD B,8
    ClearAuxiliary:
    INC HL
    LD [HL],$C9
    DJNZ ClearAuxiliary
    LD HL,HookAuxiliaryIn
    LD [AuxiliaryIn+1],HL
    LD HL,HookAuxiliaryOut
    LD [AuxiliaryOut+1],HL
    LD HL,HookFunctions
    LD [FunctionsJump+1],HL

    ; Clear the screen as BASIC does at its start: take the address from the call there.
    LD HL,Basic::ScreenCall+1
    LD A,[ExpandedSlots]
    CALL Bios::ReadSlot
    PUSH AF
    INC HL
    LD A,[ExpandedSlots]
    CALL Bios::ReadSlot
    POP DE
    LD H,A
    LD L,D
    PUSH HL
    POP IX
    LD IY,[ExpandedSlots-1]
    CALL Bios::CallSlot
    CALL FindClock
    CALL SetHooks

    ; Find the slots of the RAM. Pages 2 and 3 have what is there now. Pages 0 and 1 are the main ROM's without any.
    LD A,[ExpandedSlots]
    LD [RamSlot0],A
    LD [RamSlot1],A
    CALL FindSlotOfPage3::FindSlotOfPage2 ; with B = 4, for page 2
    LD [RamSlot2],A
    CALL FindSlotOfPage3                ; page 3
    LD [RamSlot3],A
    LD C,0
    CALL FindRam
    JR C,FindPage1
    LD [RamSlot0],A
    FindPage1:
    LD C,$40
    CALL FindRam
    JR C,CheckHooks
    LD [RamSlot1],A

    ; A cartridge may want BASIC, or have a program for it.
    CheckHooks:
    LD SP,START_STACK
    LD A,[HookResetStack]
    CP $C9
    JR Z,CheckPrograms
    LD IX,Basic::AfterCartridges
    JR EnterBasic
    CheckPrograms:
    LD HL,SlotAttributes
    LD B,$40
    NextPage:
    LD A,[HL]
    ADD A,A
    JR C,RunCartridge
    INC HL
    DJNZ NextPage
    JR CheckBoot
    RunCartridge:
    LD IX,Basic::RunRomProgram
    EnterBasic:
    CALL PrepareBasic
    JP Bios::CallBasic

    ; Without a disk to boot it is Disk BASIC. The boot sector runs first as for a disk without MSX-DOS.
    CheckBoot:
    LD HL,StartDiskBasic
    PUSH HL
    CALL ReadBootSector
    RET C
    CALL RunBootSector

    ; MSX-DOS needs RAM in all four pages.
    LD HL,[RamStart]
    LD DE,$8000
    RST $20
    RET NZ
    LD HL,RamSlot0
    LD A,[ExpandedSlots]
    CP [HL]
    RET Z
    INC HL
    CP [HL]
    RET Z
    ;; Starts MSX-DOS.
    StartDos:
    XOR A
    CALL ForgetFat
    LD HL,[WorkBottom]
    LD [DosBottom],HL
    CALL ReadBootSector
    JP C,StartDiskBasic

    ; Put RAM in page 0, and clear its first 256 bytes.
    LD [DosPresent],A
    LD A,[RamSlot0]
    LD H,0
    CALL RamFindSlotBits
    SCF
    CALL P,RamSelectSlot::SelectPrimary
    CALL C,RamSelectSlot::SelectExpanded
    XOR A
    LD L,A
    LD H,A
    ClearPage:
    LD [HL],A
    INC L
    JR NZ,ClearPage

    ; Copy the routines that MSX-DOS adds to high memory, which work without the ROMs.
    LD BC,RamPageSwitches-RamTransfer
    CALL TakeDosMemory
    LD [CopyWithRam+1],HL
    EX DE,HL
    LD HL,RamTransfer
    LDIR
    LD BC,RamSlotsAddresses-RamPageSwitches
    CALL TakeDosMemory
    LD E,L
    LD D,H
    LD [SelectDiskRom+1],HL
    INC HL
    INC HL
    LD [SelectRam+1],HL
    LD HL,RamPageSwitches
    LDIR
    LD BC,RamSecondary-RamReadSlot
    CALL TakeDosMemory
    PUSH HL
    EX DE,HL
    LD HL,RamReadSlot
    PUSH HL
    LDIR
    POP BC
    POP DE
    PUSH DE

    ; One of them goes below $0100: change the call to it.
    LD HL,RamSelectSecondary::SecondaryCall+1-RamReadSlot
    ADD HL,DE
    LD [HL],<SecondaryInPage0
    INC HL
    LD [HL],>SecondaryInPage0
    LD HL,RamSlotsAddresses
    CALL Relocate

    ; Put jumps to them where the BIOS has its entries.
    LD HL,PageEntries
    XOR A
    LD B,A
    LD D,A
    NextEntry:
    LD E,[HL]
    CP E
    JR Z,PutSecondary
    INC HL
    LD C,[HL]
    INC HL
    EX [SP],HL
    ADD HL,BC
    EX DE,HL
    LD [HL],$C3
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    EX [SP],HL
    JR NextEntry
    PutSecondary:
    POP HL
    LD HL,RamSecondary
    LD DE,SecondaryInPage0
    LD BC,HandleStatement-RamSecondary
    LDIR

    ; The interrupt's routine calls the main ROM's, on a stack of its own.
    LD BC,RamTransfer-RamInterrupt
    CALL TakeDosMemory
    PUSH HL
    EX DE,HL
    LD HL,RamInterrupt
    PUSH HL
    LDIR
    POP BC
    POP DE
    PUSH DE
    LD HL,RamInterruptAddresses
    CALL Relocate
    POP HL
    LD A,$C3
    LD [Bios::Interrupt],A
    LD [Bios::Interrupt+1],HL
    LD DE,RamInterrupt::Stack+1-RamInterrupt
    ADD HL,DE
    LD DE,[DosBottom]
    LD [HL],E
    INC HL
    LD [HL],D
    LD BC,INTERRUPT_STACK_BYTES
    CALL TakeDosMemory

    ; The switches between the ROM and RAM work now. Run the boot sector, with carry set.
    LD A,$C3
    CALL PrepareBasic::PutSwitches
    SCF
.endproc

;; Runs the boot sector.
;; In: carry = clear for the first of its two calls, before MSX-DOS is there
.proc RunBootSector
    LD HL,DiskErrorEntry
    LD DE,SelectDiskRom
    LD A,[StartedBefore]
    JP BOOT_ENTRY
.endproc

;; Reads the first drive's boot sector to <BOOT_SECTOR>.
;; Out: carry = set for an error, or if it doesn't start with a jump of the 8086
.proc ReadBootSector
    .if DRIVER = DRIVER_FSA1ST
    CALL GetFirstMedia
    .else
    LD A,[DriverDefaultTable+DriveTable::MEDIA]
    .endif
    LD C,A
    LD B,1
    LD HL,[DirectoryBuffer]
    PUSH HL
    XOR A
    LD E,A
    LD D,A
    CALL Bios::DiskSectors
    LD A,$FF
    LD [DirectoryDrive],A
    POP HL
    RET C
    LD A,[HL]
    LD DE,BOOT_SECTOR
    LD BC,$0100
    LDIR
    CP $EB
    RET Z
    CP $E9
    RET Z
    SCF
    RET
.endproc

;; The BIOS's entries that MSX-DOS has in RAM: each one's address, and how far its routine is after the last one's. Then
;; 0.
PageEntries:
    .byte $0C, 0                        ; <RamReadSlot>
    .byte $14, RamWriteSlot-RamReadSlot
    .byte $30, RamCallInline-RamWriteSlot
    .byte $1C, RamCallSlot-RamCallInline
    .byte $24, RamSelectSlot-RamCallSlot
    .byte 0

;; The start of the control block for a file that BASIC runs at first. Its other bytes, those that follow here, don't
;; matter.
StartFile:
    .byte $00
    .byte "AUTOEXECBAS"
    .byte $00

;; BASIC's command to run that file.
StartCommand:
    .byte "RUN", $22, "AUTOEXEC.BAS", 0

;; The bytes of the <StartCommand>.
START_COMMAND_BYTES = * - StartCommand

;; The routine for disk errors while that file is looked for.
StartErrorEntry:
    .word StartDiskBasic::NoFile

;; Starts Disk BASIC, at the computer's start or for MSX-DOS's `BASIC` command.
.proc StartDiskBasic
    CALL PrepareBasic::NoSwitches

    ; Make the command that runs the start's file.
    LD HL,StartCommand
    LD DE,StartLine
    LD BC,START_COMMAND_BYTES
    LDIR

    ; At the computer's start, look for the file.
    LD HL,StartedBefore
    LD A,[HL]
    AND A
    LD [HL],H                           ; not 0 from now on
    JR NZ,FromDos
    LD [DosPresent],A
    LD HL,StartErrorEntry
    LD [DiskErrorEntry],HL
    LD HL,StartFile
    LD DE,StartBlock
    LD BC,.sizeof(ControlBlock)
    PUSH DE
    LDIR
    POP DE
    CALL OpenFile
    INC A
    JR Z,NoFile
    JR EnterBasic

    ; From MSX-DOS, run the file that the command names, if any.
    FromDos:
    LD A,[Bios::CheckRam]
    CP $C3
    JR NZ,NoCommand
    LD HL,COMMAND_TAIL
    LD B,[HL]
    INC B
    DEC B
    JR Z,NoCommand
    SkipSpaces:
    INC HL
    LD A,[HL]
    CP ' '
    JR NZ,CopyName
    DJNZ SkipSpaces
    JR NoCommand
    CopyName:
    XOR A
    LD C,B
    LD B,A
    LD DE,StartLine+4
    LDIR
    LD [DE],A
    JR EnterBasic

    ; No file to run. Ask for the date, if there is no clock.
    NoFile:
    LD SP,START_STACK
    LD A,[HasClock]
    AND A
    CALL Z,AskForDate
    NoCommand:
    XOR A
    LD [StartLine+3],A

    ; Put the main ROM in page 0 again, and set up BASIC without a program.
    EnterBasic:
    LD SP,START_STACK
    LD A,[RamSlot2]
    LD H,$80
    CALL Bios::SelectSlot
    LD A,[ExpandedSlots]
    LD H,0
    CALL Bios::SelectSlot
    LD HL,[RamStart]
    XOR A
    LD [HL],A
    INC HL
    LD [ProgramStart],HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [VariablesStart],HL
    LD HL,$FFFF
    LD [CurrentLine],HL
    CALL PrepareBasic
    LD SP,[StackTop]
    LD A,$FF
    LD [FunctionKeysShown],A
    LD A,CHAR_CLEAR_SCREEN
    RST $18

    ; Show the title.
    LD IX,Basic::Title
    CALL Bios::CallBasic
    CALL PrintInline
    .byte $0D, $0A
    .byte "Disk BASIC version 1.0", $0D, $0A
    .byte 0

    ; Go to BASIC with the command as if it was typed. The main ROM must be back in page 1 for that, so the last steps
    ; are on the stack: <Bios::SelectSlot> returns to two instructions in RAM, which take HL and go on in BASIC.
    LD HL,Basic::HaveLine
    PUSH HL
    LD HL,StartLine-1
    PUSH HL
    LD HL,StartReturn
    PUSH HL
    LD [HL],$E1
    INC HL
    LD [HL],$C9
    LD A,[ExpandedSlots]
    LD H,$40
    JP Bios::SelectSlot
.endproc

;; Sets up what Disk BASIC needs: its control blocks and its memory.
.proc PrepareBasic
    LD HL,BasicErrorEntry
    LD [DiskErrorEntry],HL
    LD HL,BasicBreakEntry
    LD [BreakEntry],HL
    LD HL,[WorkBottom]
    LD [HighMemory],HL

    ; A control block for each file, with file 0.
    LD A,[FileLimit]
    LD C,A
    LD B,0
    LD DE,.sizeof(ControlBlock)
    CALL Multiply
    CALL TakeBasicMemory
    LD [ControlBlocks],HL

    ; Copy the routines for `BLOAD` and `BSAVE`, and put the ROM's slot in them.
    LD BC,Relocate-RamLoadBinary
    CALL TakeBasicMemory
    LD [LoadBinaryJump+1],HL
    EX DE,HL
    LD HL,RamLoadBinary
    LDIR
    LD HL,$10000 + RamSaveBinary - Relocate
    ADD HL,DE
    LD [SaveBinaryJump+1],HL
    LD A,[DiskRomSlot]
    LD DE,$10000 + RamLoadBinary::Slot - RamSaveBinary
    ADD HL,DE
    LD [HL],A
    LD DE,RamSaveBinary::Slot-RamLoadBinary::Slot
    ADD HL,DE
    LD [HL],A
    CALL SetBasicMemory
    ;; Makes the switches between the ROM and RAM returns, since BASIC needs none.
    NoSwitches:
    LD A,$C9
    ;; Makes them start with the code in A.
    PutSwitches:
    LD [SelectDiskRom],A
    LD [SelectRam],A
    LD [CopyWithRam],A
    RET
.endproc

;; Control C ends the function and goes back to BASIC.
BasicBreakEntry:
    .word EndProgram

;; Sets BASIC's hooks to call the ROM's routines.
.proc SetHooks
    LD HL,PossibleDiskHook
    LD DE,HookPossibleDisk
    LD BC,5
    LDIR
    LD HL,HookTable
    NextHook:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    RET Z
    EX DE,HL
    LD [HL],$F7
    INC HL
    LD A,[DiskRomSlot]
    LD [HL],A
    INC HL
    EX DE,HL
    LDI
    LDI
    LD A,$C9
    LD [DE],A
    JR NextHook
.endproc

;; The hooks and the ROM's routines for them, and then 0.
HookTable:
    .word HookDskoStatement, WriteSectorHook
    .word HookDskiFunction, ReadSectorHook
    .word HookNameStatement, NameHook
    .word HookKillStatement, KillHook
    .word HookCopyStatement, CopyHook
    .word HookDskfFunction, FreeSpaceHook
    .word HookLsetStatement, LeftSetHook
    .word HookRsetStatement, RightSetHook
    .word HookFieldStatement, FieldHook
    .word HookMkiFunction, IntegerToStringHook
    .word HookMksFunction, SingleToStringHook
    .word HookMkdFunction, DoubleToStringHook
    .word HookCviFunction, StringToIntegerHook
    .word HookCvsFunction, StringToSingleHook
    .word HookCvdFunction, StringToDoubleHook
    .word HookFileBlock, FileBlockHook
    .word HookOpenNumber, OpenNumberHook
    .word HookOpenFile, OpenFileHook
    .word HookCloseFile, CloseFileHook
    .word HookSaveTokens, SaveTokensHook
    .word HookLoadTokens, LoadTokensHook
    .word HookFilesStatement, FilesHook
    .word HookGetStatement, GetPutHook
    .word HookFileOut, FileOutHook
    .word HookFileIn, FileInHook
    .word HookLocFunction, PositionHook
    .word HookLofFunction, LengthHook
    .word HookEofFunction, EndOfFileHook
    .word HookReturnFileByte, ReturnByteHook
    .word HookDeviceName, DeviceNameHook
    .word HookNoDevice, NoDeviceHook
    .word HookShowError, ShowErrorHook
    .word HookDiskSectors, CallRead::Transfer
    .word HookFormatDisk, FormatForBasic
    .word HookFunctions, CallFunction
    .word Bios::CheckRam

;; The question for the date, for each <DateForm>: year, month and day with Japan's characters for them.
DatePrompts:
    .byte CHAR_GRAPHIC_HEADER, "H-", CHAR_GRAPHIC_HEADER, "A-", CHAR_GRAPHIC_HEADER, "G):", 0

;; Month, day and year.
MonthFirstPrompt:
    .byte "M-D-Y):", 0

;; Day, month and year.
DayFirstPrompt:
    .if DRIVER = DRIVER_FSA1ST

;; Gives the media byte of the first drive's table. It takes the place of the text above, which this computer never
;; shows.
;; Out: A = the byte
.proc GetFirstMedia
    LD HL,[DriveTables]
    INC HL
    LD A,[HL]                           ; <DriveTable::MEDIA>
    RET
.endproc

    .res 2, $00
    .else
    .byte "D-M-Y):", 0
    .endif

;; Asks for the date at the start, until it is right or left out.
.proc AskForDate
    LD [DateStack],SP
    LD A,20
    LD [DateLine],A
    AskAgain:
    CALL PrintInline
    .byte $0D, $0A
    .byte "Enter date (", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    LD A,[DateForm]
    CP 1
    LD HL,DatePrompts
    JR C,Show
    LD HL,MonthFirstPrompt
    JR Z,Show
    LD HL,DayFirstPrompt

    ; Control C is as good as no date.
    Show:
    CALL PrintText
    LD HL,DateBreakEntry
    LD [BreakEntry],HL
    LD DE,DateLine
    CALL ReadConsoleLine
    LD HL,DateLine+2
    LD A,[HL]
    CP CHAR_RETURN
    RET Z

    ; Take the three numbers in the form's order. The same character must be between them.
    LD A,[DateForm]
    AND A
    JR NZ,OtherForms
    CALL TakeYear
    CALL TakeSeparator
    LD D,C
    LD A,[HL]
    INC HL
    CP B
    JR NZ,WrongDate
    CALL TakeNumber
    LD E,C
    JR InOrder
    OtherForms:
    CALL TakeNumber
    LD D,C
    CALL TakeSeparator
    LD E,C
    LD A,[HL]
    INC HL
    CP B
    JR NZ,YearLeftOut
    CALL TakeYear
    JR InOrder
    ;; The year may be left out: it is this one.
    YearLeftOut:
    PUSH DE
    CALL GetDate
    PUSH HL
    POP IX
    POP DE

    ; D and E are the month and the day now, but for the form with the day first.
    InOrder:
    LD A,[DateForm]
    CP 2
    JR C,PutDate
    LD A,E
    LD E,D
    LD D,A
    PutDate:
    PUSH IX
    POP HL
    CALL SetDate
    OR A
    RET Z
    WrongDate:
    LD SP,[DateStack]
    CALL PrintInline
    .byte $0D, $0A
    .byte "Invalid date", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    JP AskAgain
.endproc

;; Takes the character between two numbers, and the number after it.
;; In: HL = the text
;; Out: B = the character, and as <TakeNumber>
.proc TakeSeparator
    LD A,[HL]
    INC HL
    LD B,A
    CP '/'
    JR Z,TakeNumber
    CP '.'
    JR Z,TakeNumber
    CP '-'
    JR NZ,AskForDate::WrongDate
.endproc

;; Takes a number of one or two digits.
;; In: HL = the text
;; Out: C = the number, HL = the text after it
.proc TakeNumber
    CALL TakeDigit
    JR C,AskForDate::WrongDate
    LD C,A
    CALL TakeDigit
    RET C
    PUSH AF
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,C
    ADD A,A
    LD C,A
    POP AF
    ADD A,C
    LD C,A
    RET
.endproc

;; Takes a year of two or four digits.
;; In: HL = the text
;; Out: IX = the year, HL = the text after it
.proc TakeYear
    CALL TakeNumber
    LD B,C
    CALL TakeDigit
    JR C,TwoDigits
    DEC HL
    CALL TakeNumber
    PUSH HL
    PUSH BC
    LD C,B
    LD B,0
    PUSH DE
    LD DE,100
    CALL Multiply
    POP DE
    POP HL
    LD H,0
    JR PutYear

    ; 80 to 99 are in the 20th century, and those before in the 21st.
    TwoDigits:
    PUSH HL
    LD C,B
    LD B,0
    LD HL,1900
    LD A,C
    CP 80
    JR NC,PutYear
    LD HL,2000
    PutYear:
    ADD HL,BC
    PUSH HL
    POP IX
    POP HL
    RET
.endproc

;; Takes a digit.
;; In: HL = the text
;; Out: carry = set if there is none; A = the digit, HL = the text after it
.proc TakeDigit
    LD A,[HL]
    SUB '0'
    RET C
    CP $0A
    CCF
    RET C
    INC HL
    RET
.endproc

;; Where control C goes while the date is typed.
DateBreakEntry:
    .word StopDate

;; Goes on without a date.
.proc StopDate
    LD SP,[DateStack]
    RET
.endproc

;; Finds the slot of the RAM for a page.
;;
;; It checks 16 bytes in each 1K of the page, whose contents stay.
;; In: C = the high byte of the page's address: 0 or $40
;; Out: carry = set if there is none, A = the slot
.proc FindRam
    LD HL,ExpandedSlots
    LD B,4
    XOR A
    NextPrimary:
    AND 3
    OR [HL]
    NextSecondary:
    PUSH BC
    PUSH HL
    LD H,C
    NextPart:
    LD L,$10

    ; Write its complement, and see if it is there. Then put it back.
    NextByte:
    PUSH AF
    CALL Bios::ReadSlot
    CPL
    LD E,A
    POP AF
    PUSH DE
    PUSH AF
    CALL Bios::WriteSlot
    POP AF
    POP DE
    PUSH AF
    PUSH DE
    CALL Bios::ReadSlot
    POP BC
    LD B,A
    LD A,C
    CPL
    LD E,A
    POP AF
    PUSH AF
    PUSH BC
    CALL Bios::WriteSlot
    POP BC
    LD A,C
    CP B
    JR NZ,NoRam
    POP AF
    DEC L
    JR NZ,NextByte
    INC H
    INC H
    INC H
    INC H
    LD C,A
    LD A,H
    CP $40
    JR Z,Found
    CP $80
    LD A,C
    JR NZ,NextPart
    Found:
    LD A,C
    POP HL
    POP HL
    RET
    NoRam:
    POP AF
    POP HL
    POP BC
    AND A
    JP P,PrimaryDone                    ; not expanded
    ADD A,4
    CP $90
    JR C,NextSecondary
    PrimaryDone:
    INC HL
    INC A
    DJNZ NextPrimary
    SCF
    RET
.endproc

;; Takes memory below <DosBottom>.
;; In: BC = the number of bytes
;; Out: HL = its address, also in <DosBottom>
.proc TakeDosMemory
    LD HL,[DosBottom]
    AND A
    SBC HL,BC
    LD [DosBottom],HL
    JR TakeBasicMemory::CheckRoom
.endproc

;; Takes memory below <HighMemory>.
;; In: BC = the number of bytes
;; Out: HL = its address, also in <HighMemory>
.proc TakeBasicMemory
    LD HL,[HighMemory]
    AND A
    SBC HL,BC
    LD [HighMemory],HL
    CheckRoom:
    JR C,TakeMemoryOrStop::OutOfMemory
    LD A,H
    CP >START_STACK
    JR TakeMemoryOrStop::StopWithout
.endproc

;; Takes memory while the start's stack and tables are there, or stops the computer for want of it.
;; In: HL = the number of bytes
;; Out: HL = its address
.proc TakeMemoryOrStop
    CALL TakeMemory
    StopWithout:
    RET NC
    OutOfMemory:
    CALL PrintInline
    .byte CHAR_CLEAR_SCREEN
    MemoryText:
    .byte "No enough memory", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    DI
    HALT
.endproc

;; Takes memory below <HighMemory> while BASIC runs: it moves the stack, and the file table and buffers with it.
;; In: HL = the number of bytes
;; Out: carry = set if there is too little. Otherwise HL = its address
.proc TakeMemory
    LD A,L
    OR H
    RET Z

    ; Is there enough, and 512 bytes more?
    XOR A
    SUB L
    LD L,A
    LD A,0
    SBC A,H
    LD H,A
    LD C,L
    LD B,H
    ADD HL,SP
    CCF
    RET C
    LD DE,[RamStart]
    SBC HL,DE
    RET C
    LD A,H
    CP 2
    RET C

    ; Move the stack down, from here up to its top.
    PUSH BC
    LD HL,0
    ADD HL,SP
    LD E,L
    LD D,H
    ADD HL,BC
    PUSH HL
    LD HL,[StackTop]
    AND A
    SBC HL,DE
    LD C,L
    LD B,H
    INC BC
    POP HL
    LD SP,HL
    EX DE,HL
    LDIR
    POP BC

    ; Move the pointers.
    LD HL,[HighMemory]
    ADD HL,BC
    LD [HighMemory],HL
    LD DE,$10000 - 2 * FILE_SPACE
    ADD HL,DE
    LD [FileTable],HL
    EX DE,HL
    LD HL,[MemoryTop]
    ADD HL,BC
    LD [MemoryTop],HL
    LD HL,[File0Buffer]
    ADD HL,BC
    LD [File0Buffer],HL
    LD HL,[StackTop]
    ADD HL,BC

    ; Make two files' blocks at the file table, with no device and nothing in them.
    MakeFiles:
    LD [StackTop],HL
    DEC HL
    DEC HL
    LD [SavedStack],HL
    LD L,E
    LD H,D
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,2
    NextFile:
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD BC,FILE_FLAGS
    LD [HL],B
    ADD HL,BC
    LD [HL],B
    LD BC,FILE_SPACE - 2 - FILE_FLAGS
    ADD HL,BC
    DEC A
    JR NZ,NextFile
    RET
.endproc

;; Sets up BASIC's memory below <HighMemory>: one file, and 200 bytes for strings.
.proc SetBasicMemory
    LD A,1
    LD [LastFile],A
    LD HL,[HighMemory]
    LD DE,$10000 - 2 * FILE_SPACE
    ADD HL,DE
    LD [FileTable],HL
    LD E,L
    LD D,H
    DEC HL
    DEC HL
    LD [MemoryTop],HL
    LD BC,200
    AND A
    SBC HL,BC
    PUSH HL
    LD HL,2 * 2 + FILE_BUFFER
    ADD HL,DE
    LD [File0Buffer],HL
    POP HL
    JR TakeMemory::MakeFiles
.endproc

;; Shows the text after the call, up to a 0, and goes on after it.
;; Keeps: BC, DE
.proc PrintInline
    EX [SP],HL
    CALL PrintText
    EX [SP],HL
    RET
.endproc

;; Shows a text.
;; In: HL = the text, with a 0 at its end
;; Out: HL = past the 0, A = 0
.proc PrintText
    LD A,[HL]
    INC HL
    AND A
    RET Z
    CALL ShowCharacter
    JR PrintText
.endproc
