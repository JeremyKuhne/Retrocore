; retrocore: style=strict

;; CP/M's basic input and output system: how a program's registers and the firmware's change places, the starts of CP/M,
;; and the BIOS's jump table.
;;
;; Under CP/M this ROM stays on over the screen's memory and only the lower ROM is off, and a program may use all
;; registers. The firmware needs BC', the carry' and its own interrupt routine, so the BIOS's routines that need
;; the firmware or this ROM's <Area> go through <Bios::FirmwareJump>: the address of the routine follows the CALL.
;; The cold start has no program yet to keep registers for, and calls the firmware itself.

.scope Bios continued

;; Makes <FirmwareJump>, and notes the firmware's interrupt routine.
;; Changes: A, F, HL
.proc PrepareCalls
    LD HL,[INTERRUPT_JUMP]
    LD [FirmwareInterrupt],HL
    LD A,$C3                            ; JP
    LD [FirmwareJump],A
    XOR A                               ; the program's registers are kept
    LD [IsFast],A
    ; Falls into KeepRegisters.
.endproc

;; Makes <FirmwareJump> go to <RunFirmware>, and notes the firmware's BC'.
;; Changes: HL
.proc KeepRegisters
    DI
    EXX
    LD [FirmwareBc],BC
    EXX
    LD HL,RunFirmware
    JR SetJump
.endproc

; retrocore: ignore=keeps:BC|DE -- PUSH and POP, and the two EXX, give them back
;; Sets if the second registers and IY are kept for the program when it calls the BIOS or the firmware.
;; In: A = 0 to keep them; $FF not to, which is a little faster
;; Out: A = the value before
;; Changes: F, HL
;; Keeps: BC, DE
.proc SetRegisterSave
    LD HL,IsFast
    CP [HL]
    RET Z
    PUSH BC
    LD B,[HL]
    LD [HL],A
    OR A
    LD A,B
    POP BC
    JR Z,KeepRegisters
    DI                                  ; the firmware's BC' and carry' stay in the registers from now on
    EX AF,AF'
    EXX
    LD BC,[FirmwareBc]
    OR A                                ; carry' = 0
    EX AF,AF'
    EXX
    LD HL,RunFirmwareFast
    ; Falls into SetJump.
.endproc

;; Sets the address of <FirmwareJump>, and lets interrupts in again.
;; In: HL = the address
;; Keeps: A, F, BC, DE, HL
.proc SetJump
    LD [FirmwareJump+1],HL
    EI
    RET
.endproc

;; Runs a routine whose address follows the CALL of <FirmwareJump>, with the firmware's second registers, interrupts and
;; a stack of its own, and keeps the program's. It returns to the caller of the code with that CALL.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
.proc RunFirmware
    DI
    EX AF,AF'
    EXX                                 ; the program's second registers
    LD [SavedHl],HL
    POP HL                              ; HL = the address of the routine's address
    LD [Stack],SP
    LD SP,BIOS_STACK
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH IY
    LD BC,[FirmwareBc]                  ; BC = the firmware's
    OR A                                ; no carry
    CALL GoToRoutine                    ; the routine runs after it, and returns here
    DI
    EX AF,AF'
    EXX
    LD [FirmwareBc],BC                  ; the routine may have changed the mode or the ROMs
    LD HL,HandleInterrupt
    LD [INTERRUPT_JUMP],HL
    POP IY
    POP AF
    POP BC
    POP DE
    LD HL,[SavedHl]
    EX AF,AF'
    EXX
    LD SP,[Stack]
    EI
    RET
.endproc

;; Does the same as <RunFirmware>, but for a program that leaves the second registers to the firmware.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
.proc RunFirmwareFast
    DI
    EX AF,AF'
    EXX
    POP HL                              ; HL = the address of the routine's address
    LD [Stack],SP
    LD SP,BIOS_STACK
    CALL GoToRoutine
    DI
    EXX
    LD HL,HandleInterrupt
    LD [INTERRUPT_JUMP],HL
    EXX
    LD SP,[Stack]
    EI
    RET
.endproc

;; Goes to a routine for <RunFirmware>, with the firmware's interrupts.
;; In: HL = the address of the routine's address; interrupts off; the second registers are the ones in use
;; Out: IY = <CPM_AREA>; the first registers in use; interrupts on
.proc GoToRoutine
    LD DE,[FirmwareInterrupt]
    LD [INTERRUPT_JUMP],DE
    LD IY,CPM_AREA
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    EX AF,AF'
    EXX
    EI
    RET                                 ; goes to the routine, whose RET goes to the caller
.endproc

;; The interrupt routine while a program runs: runs the firmware's, which returns to the program.
.proc HandleInterrupt
    CALL FirmwareJump
    .word INTERRUPT
.endproc

;; Calls a routine of the firmware or of this ROM, whose address follows the CALL of this routine.
;; In: A, F, BC, DE, HL = for the routine
;; Out: A, F, BC, DE, HL = the routine's
.proc CallFirmware
    LD [CallHl],HL
    POP HL
    PUSH HL
    INC HL                              ; past the address
    INC HL
    EX [SP],HL                          ; HL = the address of the routine's address
    PUSH HL                             ; where <FirmwareJump> looks for it
    LD HL,[CallHl]
    JP FirmwareJump
.endproc

;; Sets the interrupts for programs, and starts one.
;; In: DE = where to go
;; Out: HL = where it goes; DE = <HandleInterrupt>
.proc StartProgram
    LD HL,HandleInterrupt
    LD [INTERRUPT_JUMP],HL
    EX DE,HL
    JP [HL]
.endproc

;; The BIOS's jump table, which <LoadCpm> copies behind the <BDOS>. <StartCpm> gives its address here in the ROM to the
;; program in the boot sector, for the warm start. Most of the routines need <FirmwareJump>.
.proc JumpTable
    JP Boot                             ; cold start
    JP Console::WarmStart               ; warm start
    JP Console::ConsoleReady            ; is there a character from the console?
    JP Console::ReadConsole             ; read from the console
    JP Console::WriteConsole            ; write to the console
    JP Console::WritePrinter            ; write to the printer
    JP Console::WritePunch              ; write to the punch
    JP Console::ReadReader              ; read from the reader
    JP Console::GoHome                  ; move to track 0
    JP Console::SelectDrive             ; select a drive
    JP Disk::SetTrack                   ; set the track
    JP Disk::SetRecord                  ; set the record in the track
    JP Disk::SetAddress                 ; set the record's address
    JP Console::ReadRecord              ; read a record
    JP Console::WriteRecord             ; write a record
    JP Console::PrinterReady            ; is the printer ready?
    JP Disk::TranslateRecord            ; translate a record's number
.endproc

;; |CPM: starts CP/M. The firmware is set up afresh for it.
.proc Boot
    CALL Kernel::GetCurrentRom
    LD C,A                              ; C = this ROM
    LD HL,StartCpm
    JP Machine::StartProgram
.endproc

;; Sets AMSDOS up, when the firmware asks this background ROM to. On a 464 it starts CP/M instead if the
;; ROM has number 0, which the computer starts with.
;; In: DE = the first byte of free memory; HL = the last byte; on the 664 and 6128: carry set
;; Out: HL = the last byte that is left; carry = set
;; Keeps: DE, IY
.proc Initialize
    JR C,Background
    CALL Kernel::GetCurrentRom
    OR A
    JR Z,StartCpm
    Background:
    PUSH IY
    PUSH DE
    LD DE,-AREA_SIZE & $FFFF
    ADD HL,DE
    PUSH HL
    INC HL
    PUSH HL
    POP IY                              ; IY = the first byte of the <Area>
    CALL Disk::Initialize
    CALL Tapes::Initialize
    POP HL
    POP DE
    POP IY
    SCF
    RET
.endproc

;; Starts CP/M: sets the BIOS up, and starts the program in the boot sector of the disk in drive A.
.proc StartCpm
    LD SP,BIOS_STACK
    LD IY,CPM_AREA
    LD DE,FirmwareJump
    LD BC,CPM_WORK_SIZE
    CALL Messages::Clear
    LD HL,Console::CursorDelay
    DEC [HL]                            ; $FF: the cursor will be switched on much later
    LD A,$81                            ; the console is the keyboard and screen, the printer is the printer
    LD [IO_BYTE],A
    XOR A
    LD [CURRENT_DRIVE],A                ; drive A, user 0
    LD HL,Header::ExtendedJumps
    LD DE,Extended::SetMessages
    LD BC,Header::CommandNames-Header::ExtendedJumps
    LDIR
    CALL PrepareCalls
    CALL Disk::Initialize
    Load:
    LD C,SYSTEM_SECTOR
    LD DE,0                             ; drive A, track 0
    LD HL,PROGRAMS
    CALL Disk::ReadSector
    CALL C,TestSector
    JR NC,Failed                        ; it can't be read, or all of its bytes are the same
    EX DE,HL                            ; DE = the program
    LD BC,JumpTable
    LD SP,FirmwareJump
    JP StartProgram
    Failed:
    LD A,Message::BOOT_FAILED
    CALL Messages::AskRetry
    JR Load                             ; again, whatever the answer was
.endproc

;; Loads the command processor and the <BDOS> from the disk in drive A, and starts the command processor: the warm
;; start.
.proc LoadCpm
    CALL Disk::WriteBuffer
    CALL Disk::GetBuffer
    LD BC,1<<8|(SYSTEM_SECTOR+7)        ; B = one sector; C = its number
    LD DE,0                             ; drive A, track 0
    PUSH HL
    CALL ReadSectors
    POP HL
    CALL C,TestSector
    JR NC,Failed
    PUSH HL
    INC HL                              ; HL = the first jump's address
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,-CCP_ENTRY & $FFFF
    ADD HL,DE
    EX DE,HL                            ; DE = the start of the command processor
    POP HL                              ; HL = the buffer
    LD BC,SECTOR_SIZE
    LDIR
    EX DE,HL                            ; HL = the rest of it
    LD BC,10<<8|(SYSTEM_SECTOR+8)       ; the other ten sectors
    LD DE,0
    CALL ReadSectors
    JR NC,Failed

    ; The end of what was loaded gives all addresses.
    EX DE,HL                            ; DE = the end
    LD HL,-CPM_SIZE & $FFFF
    ADD HL,DE
    PUSH HL                             ; the start of the command processor
    LD HL,BDOS_ENTRY-CPM_SIZE & $FFFF
    ADD HL,DE
    LD A,$C3                            ; JP
    LD [BDOS_JUMP],A
    LD [BDOS_JUMP+1],HL
    LD [WARM_START_JUMP],A
    LD HL,3                             ; the second jump of the table
    ADD HL,DE
    LD [WARM_START_JUMP+1],HL
    LD HL,JumpTable
    LD BC,Boot-JumpTable
    LDIR
    LD HL,CURRENT_DRIVE
    LD A,[HL]
    AND $0F
    CP 2                                ; drives C to P aren't there
    JR C,Start
    LD [HL],0
    Start:
    LD C,[HL]                           ; C = the current drive and user, for the command processor
    POP DE
    JP StartProgram
    Failed:
    LD A,Message::CPM_FAILED
    CALL Messages::AskRetry
    JR LoadCpm
.endproc

;; Reads sectors of a system disk one after the other.
;; In: HL = where they go; B = how many; C = the first one; D = its track; E = the drive
;; Out: carry = set if they were read; HL = the byte after them, if they were read
.proc ReadSectors
    CALL Disk::ReadSector
    RET NC
    LD A,C
    INC C
    CP SYSTEM_SECTOR+8                  ; the last one of a track
    JR C,Next
    LD C,SYSTEM_SECTOR
    INC D
    Next:
    INC H                               ; a sector further
    INC H
    DJNZ ReadSectors
    SCF
    RET
.endproc

;; Tests if all bytes of a sector are the same, as on a disk that was only formatted.
;; In: HL = the sector
;; Out: carry = clear if they are the same
;; Changes: A, F, BC
;; Keeps: HL
.proc TestSector
    PUSH HL
    LD BC,2                             ; B = 256 times; C = twice
    LD A,[HL]
    Next:
    CP [HL]
    INC HL
    SCF
    JR NZ,Done
    DJNZ Next
    DEC C
    JR NZ,Next
    OR A
    Done:
    POP HL
    RET
.endproc

.endscope
