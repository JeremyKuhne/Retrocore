; retrocore: style=strict

;; The start of the disk ROM, of MSX-DOS2 and of Disk BASIC.
;;
;; Each disk interface's ROM runs <StartInterface> as the computer starts. The first one takes the work area from $F1C9
;; to $F37F and notes the drives in <Interfaces>. An interface with a later version of MSX-DOS takes the system over
;; from one before it. Once all cartridges have started, <StartSystem> starts MSX-DOS2, or Disk BASIC without a disk
;; that has it, or goes back to MSX-DOS1, which the ROM has too, in its fourth bank.
;;
;; Holding SHIFT at the start keeps the disk ROMs out. Holding CTRL leaves a single drive at that, for which the ROM
;; otherwise acts as two. Holding the 1 key starts MSX-DOS1.

;; Starts a disk interface, called through <DiskHeader>.
.proc StartInterface
    CALL DriverStart
    DI
    LD A,[Bios::Version+2]              ; 0 for the first MSX, which MSX-DOS2 doesn't run on
    OR A
    RET Z
    LD A,[DeviceId]
    OR A
    JP M,KeepOut                        ; the disk ROMs are kept out
    JP NZ,NotFirst

    ; This is the first interface. There is an extended BIOS now, whose hooks do nothing yet.
    LD HL,HooksReady
    BIT 0,[HL]
    JR NZ,CheckMemory
    SET 0,[HL]
    LD HL,HookExtended
    LD B,3 * 5
    ClearExtended:
    LD [HL],$C9                         ; `RET`
    INC HL
    DJNZ ClearExtended

    ; It needs 16K of RAM with nothing at its top yet, and SHIFT not held.
    CheckMemory:
    LD HL,[RamStart]
    LD DE,$C001
    RST $20
    JR NC,KeepOut
    LD HL,[HighMemory]
    LD DE,ReadPrimary
    RST $20
    JR NZ,KeepOut
    LD A,MODIFIER_ROW
    CALL Bios::ReadKeyRow
    DI
    RRCA
    JR C,TakeWorkArea
    LD A,CHAR_BELL
    RST $18

    ; Keep all disk ROMs out.
    KeepOut:
    LD A,$FF
    LD [DeviceId],A
    XOR A
    CALL Bios::ReadKeyRow               ; the row of the 1 key
    BIT 1,A
    LD A,CPU_LIGHT | CPU_R800_RAM
    CALL NZ,ChangeCpu                   ; the key isn't down
    RET

    ; Take the memory from <PrintTextInRam> up to the BIOS's variables, and clear it.
    TakeWorkArea:
    CALL FindRam
    RET C
    LD HL,ReadPrimary - PrintTextInRam
    CALL TakeMemory
    RET C
    LD BC,ReadPrimary - PrintTextInRam
    ClearNext:
    XOR A
    LD [HL],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,ClearNext
    LD [AutoLine],BC                    ; for now the largest sector's size: see <PutDrives>
    LD B,4 * 2 + 4 * 3
    LD HL,Interfaces
    ClearInterfaces:
    LD [HL],A
    INC HL
    DJNZ ClearInterfaces

    ; MSX-DOS's hooks do nothing yet.
    LD HL,HookAskForDisk
    LD B,TenthTicks - HookAskForDisk
    ClearHook:
    LD [HL],$C9                         ; `RET`
    INC HL
    DJNZ ClearHook

    ; Make <ReadPrimarySlots>.
    LD HL,ReadPrimarySlots
    LD [HL],$DB                         ; `IN A,[SlotSelect]`
    INC HL
    LD [HL],SlotSelect
    INC HL
    LD [HL],$C9                         ; `RET`

    ; Is CTRL held? <DriverDrive> is 0 for now if it is.
    LD A,MODIFIER_ROW
    CALL Bios::ReadKeyRow
    DI
    AND 2
    LD [DriverDrive],A
    LD A,CHAR_BELL
    RST $18
    JR TakeSystem
    NotFirst:
    LD A,[DosVersion]
    CP DOS_VERSION                      ; is the system of an interface before this one as new?
    JR NC,AddDrives
    CALL FindRam
    RET C

    ; This interface has the system now: the hook for the end of the start is to call <StartSystem>.
    TakeSystem:
    LD A,DOS_VERSION
    LD [DosVersion],A
    CALL GetPageSlot
    LD HL,HookClearForRun
    LD [HL],$F7                         ; `RST $30`
    INC HL
    LD [HL],A
    INC HL
    LD [HL],<StartSystem
    INC HL
    LD [HL],>StartSystem
    INC HL
    LD [HL],$C9                         ; `RET`
    AddDrives:
    CALL CountDrives
    RET Z                               ; there are eight drives already, or four interfaces
    LD HL,DRIVER_WORK_BYTES
    CALL TakeMemory
    JR C,Finish
    EX DE,HL
    CALL FindSlotWork
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[AutoLine]
    LD DE,SECTOR_SIZE
    RST $20
    JR NC,PutDrives
    LD [AutoLine],DE
    PutDrives:
    CALL CountDrives
    LD HL,Interfaces
    LD D,0
    ADD HL,DE
    ADD HL,DE
    EX DE,HL
    LD A,[DriverDrive]                  ; 0 if CTRL was held
    OR A
    LD A,C
    CALL DriverCountDrives
    ADD A,L
    CP 9                                ; the drives of all interfaces so far, and 1
    JR C,PutCount
    LD A,DRIVE_LIMIT - 1
    PutCount:
    SUB C
    JR Z,Finish
    LD [DE],A                           ; the interface's entry in <Interfaces>
    INC DE
    CALL GetPageSlot
    LD [DE],A

    ; Make a <DriveTable> for each drive.
    LD B,0
    LD HL,DriveTables
    ADD HL,BC
    ADD HL,BC
    PUSH HL
    DEC DE
    LD A,[DE]
    PUSH AF
    LD C,A                              ; 21 bytes for each
    ADD A,A
    ADD A,A
    ADD A,C
    ADD A,A
    ADD A,A
    ADD A,C
    LD L,A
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
    Finish:
    LD HL,DeviceId                      ; at least 1
    INC [HL]
    DEC [HL]
    RET NZ
    INC [HL]
    RET
.endproc

;; Counts the drives and the interfaces that have some, or stops the computer if there are more than eight drives.
;; Out: A = the number of drives, E = the number of interfaces, F = Z if there is no room for another, or else C = the
;; number of drives too
.proc CountDrives
    LD HL,Interfaces
    LD B,4
    XOR A
    LD E,A
    NextInterface:
    LD C,A
    ADD A,[HL]
    JR C,Stop
    CP C
    JR Z,CheckRest
    INC E
    INC HL
    INC HL
    DJNZ NextInterface
    CP A
    RET

    ; The other entries must be empty too.
    CheckRest:
    ADD A,[HL]
    CP C
    JR NZ,Stop
    INC HL
    INC HL
    DJNZ CheckRest
    CP DRIVE_LIMIT - 1
    RET Z
    RET C
    Stop:
    JP TakeMemoryOrStop::OutOfMemory
.endproc

;; Has pages 2 and 3 use the RAM of the best memory mapper, and puts it into the bytes on the stack from which the BIOS
;; will write the slots when <StartInterface> returns.
;; Out: F = carry if there is too little memory
.proc FindRam
    CALL GetSlotOfPage2
    CALL FindMappers
    RET C
    LD HL,5                             ; the return, and what the BIOS has pushed
    ADD HL,SP
    IN A,[SlotSelect]
    RRD                                 ; pages 2 and 3 get the new slots, pages 0 and 1 keep theirs
    LD [HL],A
    CALL GetSlot                        ; the ROM's slot
    BIT 7,A
    RET Z                               ; it isn't expanded

    ; Then the primary slots are further up, and if the ROM's slot is that of page 3, the secondary ones too.
    LD HL,12
    ADD HL,SP
    LD C,A
    CALL GetSlotOfPage3
    XOR C
    AND 3
    JR NZ,PutPrimary
    LD A,[SecondarySlotRegister]
    CPL
    RRD
    LD [HL],A
    PutPrimary:
    DEC HL
    IN A,[SlotSelect]
    RRD
    LD [HL],A
    RET
.endproc

;; Starts MSX-DOS2 or Disk BASIC, or goes back to MSX-DOS1, once BASIC would start.
.proc StartSystem
    ; Only once, and only if there is an interface that works.
    LD HL,HookClearForRun
    LD B,5
    ClearHook:
    LD [HL],$C9                         ; `RET`
    INC HL
    DJNZ ClearHook
    LD HL,DeviceId
    LD A,[HL]
    LD [HL],B
    OR A
    RET M                               ; the disk ROMs are kept out
    LD D,A
    CALL CountDrives                    ; D is the number of interfaces that have started
    LD [DriveCount],A
    LD A,D
    SUB E
    JR Z,HaveCount
    DEC A
    JP NZ,TakeMemoryOrStop::OutOfMemory

    ; One of them has no drives: take its entry, the first, out of <TimerCalls>.
    LD DE,TimerCalls
    LD HL,TimerCalls + 3
    LD BC,4 * 3
    LDIR
    HaveCount:
    CALL GetPageSlot
    LD [DiskRomSlot],A

    ; Take the first bytes of two-byte characters, and the date's form, from the BIOS.
    LD HL,MainRomWideCharacters
    LD DE,KanjiRanges
    LD BC,4
    LDIR
    LD A,[Bios::Version]
    RRCA
    RRCA
    RRCA
    RRCA
    AND 7
    LD [DateForm],A

    ; The auxiliary device gives an end of file, and takes anything.
    LD HL,HookAuxiliaryIn
    LD [HL],$3E                         ; `LD A,CHAR_END_OF_FILE`
    INC HL
    LD [HL],CHAR_END_OF_FILE
    INC HL
    LD B,8
    ClearAuxiliary:
    LD [HL],$C9                         ; `RET`
    INC HL
    DJNZ ClearAuxiliary

    ; Make <PrintTextInRam> and the pointers for the kernel.
    LD A,$CD                            ; `CALL`
    LD HL,SelectDiskRom
    LD [PrintTextInRam],A
    LD [PrintTextInRam+1],HL
    LD A,$C3                            ; `JP`
    LD HL,PrintDollarText
    LD [PrintTextJump],A
    LD [PrintTextJump+1],HL
    LD HL,CopyErrorText
    LD [ErrorTextRoutine],HL
    LD HL,AskForDisk
    LD [AskForDiskAddress],HL
    LD HL,FunctionsEntry
    LD [FunctionsAddress],HL
    LD HL,BdosEntry
    LD [OldFunctionsAddress],HL
    LD A,$FF
    LD [HasClock],A

    ; Take memory for the RAM disk's <DriveTable>, and for a sector.
    LD HL,.sizeof(DriveTable)
    CALL TakeMemoryOrStop
    LD [RamDiskTable],HL
    LD HL,[AutoLine]
    LD DE,SECTOR_SIZE
    RST $20
    JR NC,HaveSize
    EX DE,HL
    HaveSize:
    LD [SectorLimit],HL
    INC HL                              ; a byte before the buffer: see <SectorBuffer>
    CALL TakeMemoryOrStop
    LD [HL],0
    INC HL
    LD [SectorBuffer],HL

    ; All drives share the sector's buffer. Each table gets its address, and the number of the drive.
    LD HL,RamDiskTable
    LD BC,9 * 256 + $FF                 ; nine tables, the RAM disk's with the number $FF
    NextTable:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    JR Z,NoDrive
    EX DE,HL
    LD [HL],C
    PUSH BC
    LD BC,DriveTable::FAT
    ADD HL,BC
    LD BC,[SectorBuffer]
    LD [HL],C
    INC HL
    LD [HL],B
    POP BC
    EX DE,HL
    NoDrive:
    INC C
    DJNZ NextTable

    ; Set up the memory mapper, the code in RAM and the kernel.
    CALL GetSlotOfPage2
    CALL SetUpMemory
    JP C,TakeMemoryOrStop::OutOfMemory

    ; Take four buffers for the functions' parameters.
    LD HL,100 + .sizeof(FileInfo) + 100 + 64
    CALL TakeMemoryOrStop
    LD [StringBuffer],HL
    LD DE,100
    ADD HL,DE
    LD [FileInfoBuffer],HL
    LD DE,.sizeof(FileInfo)
    ADD HL,DE
    LD [SecondBuffer],HL
    LD DE,100
    ADD HL,DE
    LD [ErrorTextBuffer],HL
    LD HL,[HighMemory]
    LD [WorkBottom],HL

    ; Take the hooks of the timer and of the extended BIOS.
    LD HL,HookTimer
    PUSH HL
    LD DE,OldTimerHook
    LD BC,5
    LDIR
    POP HL
    LD DE,TimerEntry
    CALL SetHook
    LD HL,HookExtended
    LD DE,ExtendedBiosHook
    LD BC,5
    PUSH HL
    LDIR
    POP HL
    LD DE,ExtendedEntry
    CALL SetHook
    CALL SetHooks

    ; Clear the screen as BASIC does at its start: take the address from the call there.
    LD HL,Basic::ScreenCall+2
    LD A,[ExpandedSlots]
    CALL Bios::ReadSlot
    PUSH AF
    INC SP
    DEC HL
    LD A,[ExpandedSlots]
    CALL Bios::ReadSlot
    PUSH AF
    INC SP
    POP IX                              ; the low byte is on top of the high one
    LD IY,[ExpandedSlots-1]
    CALL Bios::CallSlot
    CALL SetTypeHook
    LD SP,START_STACK
    CALL ChooseSystem

    ; A cartridge may want BASIC, or have a program for it.
    LD A,[HookResetStack]
    CP $C9
    LD IX,Basic::AfterCartridges
    JR NZ,ForBasic
    LD A,[ProgramInRom]
    OR A
    LD IX,Basic::FindRomProgram
    JR NZ,ForBasic
    CALL PrepareBasic::NoSwitches
    LD A,[RamSlot3]
    LD [RamSlot2],A
    JR CheckBoot
    ForBasic:
    CALL ChooseForCartridge
    CALL PrepareBasic
    JP Bios::CallBasic

    ; Without a disk to boot it is Disk BASIC.
    CheckBoot:
    LD HL,StartDiskBasic
    PUSH HL
    CALL ReadBootSector
    RET Z

    ; The boot sector runs first as for a disk without MSX-DOS.
    CALL RunFirstBoot
    LD HL,[RamStart]
    LD DE,$8000                         ; MSX-DOS2 needs RAM in all four pages
    RST $20
    RET NZ
    LD A,[CurrentDrive]
    LD HL,NoCommand
    JR StartDosAgain::HaveDrive
.endproc

;; Starts MSX-DOS2 from Disk BASIC, from the drive it came from.
;; In: HL = the command line for it, with a 0 at the end
.proc StartDosAgain
    LD A,[SystemDrive]
    HaveDrive:
    LD SP,START_STACK
    PUSH HL
    LD HL,StartDiskBasic                ; for a disk without the system
    EX [SP],HL
    PUSH AF
    LD A,$FF
    LD [DosPresent],A
    POP AF
    CALL StartDos2System
    CALL ReadBootSector
    RET Z
    CALL IsNewBoot
    RET NZ
    LD A,$C3                            ; `JP`
    CALL PrepareBasic::PutSwitches
    SCF                                 ; carry tells the boot sector that MSX-DOS can run
.endproc

;; Runs the boot sector.
;; In: F = no carry for the first of its two calls, before MSX-DOS is there
.proc RunBootSector
    LD HL,DiskErrorEntry
    LD DE,SelectDiskRom
    LD A,[StartedBefore]
    JP BOOT_ENTRY
.endproc

;; BASIC's command to run the file that the start looks for.
StartCommand:
    .byte "RUN", $22, "\AUTOEXEC.BAS"

;; The end of <StartCommand>, and an empty command line for MSX-DOS2.
NoCommand:
    .byte 0

;; The routine for disk errors while that file is looked for.
StartErrorEntry:
    .word WithoutFile

;; Starts Disk BASIC, at the computer's start or for MSX-DOS's `BASIC` command.
.proc StartDiskBasic
    LD SP,START_STACK
    CALL PrepareBasic::NoSwitches
    LD HL,StartCommand
    LD DE,StartLine
    LD BC,StartErrorEntry - StartCommand
    LDIR

    ; At the computer's start, look for the file.
    LD HL,StartedBefore
    LD A,[HL]
    OR A
    LD [HL],H                           ; not 0 from now on
    JR NZ,FromDos
    LD [DosPresent],A
    LD HL,StartErrorEntry
    LD [DiskErrorEntry],HL
    LD DE,StartLine+4
    LD A,1 << NO_WRITING_BIT
    LD C,DOS_OPEN
    CALL FunctionsJump
    JR NZ,WithoutFile
    LD C,DOS_CLOSE
    CALL FunctionsJump
    JR EnterBasic

    ; From MSX-DOS, run the file that the command names, if any.
    FromDos:
    LD A,[Bios::CheckRam]
    CP $C3                              ; a jump, as MSX-DOS has there
    JR NZ,WithoutFile
    LD HL,COMMAND_TAIL
    LD B,[HL]
    INC B
    DEC B
    JR Z,WithoutFile
    SkipSpaces:
    INC HL
    LD A,[HL]
    CALL IsSpace
    JR NZ,CopyName
    DJNZ SkipSpaces
    JR WithoutFile
.endproc

;; Tells whether a character is a tab or a space.
;; In: A = the character
;; Out: F = Z for one of them
;; Keeps: A, BC, DE, HL
.proc IsSpace
    CP CHAR_TAB
    RET Z
    CP ' '
    RET
.endproc

;; Copies the name to BASIC's command: a part of <StartDiskBasic>.
;; In: HL = the name, B = its length, with the 0 after it
.proc CopyName
    XOR A
    LD C,B
    LD B,A
    LD DE,StartLine+4
    LDIR
    LD [DE],A
    JR EnterBasic
.endproc

;; Starts Disk BASIC without a file to run: a part of <StartDiskBasic>.
.proc WithoutFile
    XOR A
    LD [StartLine+3],A
.endproc

;; Puts the main ROM into page 0, sets BASIC up without a program and gives it the command: a part of <StartDiskBasic>.
.proc EnterBasic
    LD SP,START_STACK
    LD A,[RamSlot2]
    LD H,$80
    CALL Bios::SelectSlot
    LD A,[ExpandedSlots]
    LD H,0
    CALL Bios::SelectSlot
    CALL PrepareBasic
    EndProcesses:
    LD BC,DOS_JOIN                      ; process 0: until all others have ended
    CALL FunctionsJump
    JR NZ,EndProcesses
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
    LD SP,[StackTop]
    LD A,$FF
    LD [FunctionKeysShown],A
    LD IX,Basic::Title
    CALL Bios::CallBasic
    CALL StartNewLine
    LD DE,BasicTitle
    CALL ShowText
    CALL StartNewLine

    ; Go to BASIC with the command as if it was typed. The main ROM must be back in page 1 for that, so the last
    ; steps are on the stack: <Bios::SelectSlot> returns to two instructions in RAM, which take HL and go on in
    ; BASIC.
    LD HL,Basic::HaveLine
    PUSH HL
    LD HL,StartLine-1
    PUSH HL
    LD HL,StartReturn
    PUSH HL
    LD [HL],$E1                         ; `POP HL`
    INC HL
    LD [HL],$C9                         ; `RET`
    LD A,[ExpandedSlots]
    LD H,$40
    JP Bios::SelectSlot
.endproc

;; Sets up what Disk BASIC needs: its segments, its buffer and its memory.
.proc PrepareBasic
    LD HL,[WorkBottom]
    LD [HighMemory],HL
    CALL RestoreSegments
    LD HL,BasicErrorEntry
    LD [DiskErrorEntry],HL
    LD HL,BasicBreakEntry
    LD [BreakEntry],HL
    LD BC,[SectorLimit]
    CALL TakeBasicMemory
    LD [DirectoryBuffer],HL
    LD [PathBuffer],HL
    LD BC,RAM_BINARY_BYTES
    CALL TakeBasicMemory
    CALL CopyBinaryRoutines
    CALL SetBasicMemory
    ;; Makes the switches between the ROM and RAM returns, since BASIC needs none.
    NoSwitches:
    LD A,$C9                            ; `RET`
    ;; Makes them start with the code in A.
    PutSwitches:
    LD [SelectDiskRom],A
    LD [SelectRam],A
    LD [CopyWithRam],A
    RET
.endproc

;; Copies <RamLoadBinary> and <RamSaveBinary> to RAM, and puts the ROM's slot into them.
;; In: HL = the place, BC = the number of bytes
.proc CopyBinaryRoutines
    LD [LoadBinaryJump],HL
    EX DE,HL
    LD HL,RamLoadBinary
    LDIR
    LD HL,(RamSaveBinary - RamLoadBinary - RAM_BINARY_BYTES) & $FFFF
    ADD HL,DE
    LD [SaveBinaryJump],HL
    LD A,[DiskRomSlot]
    LD HL,(RamLoadBinary::Slot - RamLoadBinary - RAM_BINARY_BYTES) & $FFFF
    ADD HL,DE
    LD [HL],A
    LD HL,(RamSaveBinary::Slot - RamLoadBinary - RAM_BINARY_BYTES) & $FFFF
    ADD HL,DE
    LD [HL],A
    RET
.endproc

;; Takes memory below <HighMemory>.
;; In: BC = the number of bytes
;; Out: HL = its address, also in <HighMemory>
.proc TakeBasicMemory
    LD HL,[HighMemory]
    OR A
    SBC HL,BC
    LD [HighMemory],HL
    JR C,TakeMemoryOrStop::OutOfMemory
    LD A,H
    CP START_STACK / 256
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
    LD A,CHAR_CLEAR_SCREEN
    CALL ShowCharacter
    LD A,MESSAGE_NO_MEMORY
    LD DE,LineBuffer
    CALL CopyMessage
    CALL ShowText
    DI
    HALT
.endproc

;; Sets <HookDefaultTypes> to <SetFileSpace>, if a cartridge uses BASIC's hook for `CLEAR`.
.proc SetTypeHook
    LD HL,HookClearVariables
    LD A,[HL]
    CP $C9
    RET Z
    LD HL,HookDefaultTypes
    LD DE,SetFileSpace
.endproc

;; Has a hook call a routine of this ROM.
;; In: HL = the hook, DE = the routine
;; Out: HL = the hook's last byte
;; Keeps: BC, DE
.proc SetHook
    LD [HL],$F7                         ; `RST $30`
    INC HL
    LD A,[DiskRomSlot]
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],$C9                         ; `RET`
    RET
.endproc

;; Takes the hook out again, and lets the disk ROM's memory end at <HighMemory>, where the cartridge has put it.
.proc SetFileSpace
    LD A,$C9                            ; `RET`
    LD [HookDefaultTypes],A
    LD DE,[HighMemory]
    LD [WorkBottom],DE
    RET
.endproc

;; Runs `BLOAD` for a disk: a copy in RAM, since BASIC jumps to it with its own ROM in page 1.
.proc RamLoadBinary
    RST $30                             ; <Bios::CallSlotInline>
    Slot:
    .byte 0
    .word LoadBinaryFile
    PUSH HL
    JP Basic::FinishBload
.endproc

;; Runs `BSAVE` for a disk, in the same way.
.proc RamSaveBinary
    RST $30                             ; <Bios::CallSlotInline>
    Slot:
    .byte 0
    .word SaveBinaryFile
    RET
.endproc

;; The bytes of both.
RAM_BINARY_BYTES = * - RamLoadBinary
