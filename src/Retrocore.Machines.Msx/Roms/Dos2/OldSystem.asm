; retrocore: style=strict

;; The way back to MSX-DOS1, and the last of its entries.

;; Starts a new line, by the function <DOS_CONOUT>.
.proc ShowNewLine
    LD E,CHAR_RETURN
    CALL OldWriteCharacter
    LD E,CHAR_LINE_FEED
    JP OldWriteCharacter
.endproc

;; Goes on with the R800, or with MSX-DOS1 if the 1 key is held.
.proc ChooseSystem
    XOR A                               ; the row of the 1 key
    CALL Bios::ReadKeyRow
    BIT 1,A
    JR Z,StartOldSystem
    LD A,CPU_LIGHT | CPU_R800_RAM
    JP ChangeCpu
.endproc

;; Goes on with MSX-DOS1 for a cartridge that uses BASIC, unless the cartridge has changed the address of `USR0`.
.proc ChooseForCartridge
    LD HL,UserFunctions
    LD A,[HL]
    CP Basic::IllegalFunctionCall & $FF
    RET NZ
    INC HL
    LD A,[HL]
    CP Basic::IllegalFunctionCall / 256
    RET NZ
    POP HL                              ; not back to the caller
.endproc

;; Starts MSX-DOS1 in the ROM's fourth bank, with the memory and the hooks as it expects them.
.proc StartOldSystem
    LD A,CPU_LIGHT
    CALL ChangeCpu
    LD A,[RamSlot2]
    LD H,$80
    CALL Bios::SelectSlot
    DI
    LD HL,OldTimerHook
    LD DE,HookTimer
    LD BC,5
    LDIR
    LD HL,ExtendedBiosHook
    LD DE,HookExtended
    LD BC,5
    LDIR
    LD HL,[SectorLimit]
    LD [AutoLine],HL                    ; for MSX-DOS1's own start
    LD HL,[RamDiskTable]
    LD DE,.sizeof(DriveTable)           ; above the RAM disk's table
    ADD HL,DE
    LD [HighMemory],HL
    CALL SetBasicMemory
    LD SP,[StackTop]
    XOR A
    LD [DosVersion],A                   ; this and the next two are for the work area as MSX-DOS1 has it
    LD [FirstSegments],A
    LD [CurrentDrive],A

    ; MSX-DOS1's drivers change the hook of the timer themselves: exchange the routines in <TimerCalls> with what
    ; the hook has.
    LD DE,Interfaces
    LD HL,TimerCalls
    LD B,4
    NextInterface:
    LD A,[DE]
    OR A
    JR Z,Go
    INC DE
    LD A,[DE]
    INC DE
    CP [HL]
    JR NZ,Skip                          ; the interface has no routine
    PUSH HL
    LD HL,HookTimer
    LD A,[HL]
    SUB $C9                             ; `RET`
    JR NZ,Exchange

    ; The hook gets a call of a slot, with its parameters 0 for now.
    LD [HL],$F7                         ; `RST $30`
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],$C9                         ; `RET`
    Exchange:
    POP HL
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,3
    LD DE,HookTimer+1
    NextByte:
    LD A,[DE]
    LD C,[HL]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC DE
    INC HL
    DJNZ NextByte
    POP BC
    POP DE
    POP HL
    Skip:
    INC HL
    INC HL
    INC HL
    DJNZ NextInterface
    Go:
    LD HL,OLD_START
    PUSH HL
    LD A,3                              ; the fourth bank
    JP SelectBank
.endproc

;; What MSX-DOS2 has at <BOOT_NAME> in the boot sectors of its disks.
VolumeName:
    .byte "VOL_ID"

;; Runs a boot sector of MSX-DOS2, or goes back to MSX-DOS1 for any other.
.proc RunFirstBoot
    CALL IsNewBoot
    JP NZ,StartOldSystem
    JP RunBootSector
.endproc

;; Checks whether the boot sector is one of MSX-DOS2.
;; Out: F = Z and no carry if it is
.proc IsNewBoot
    LD HL,BOOT_NAME
    LD DE,VolumeName
    LD B,RunFirstBoot - VolumeName
    NextCharacter:
    LD A,[DE]
    CP [HL]
    RET NZ
    INC HL
    INC DE
    DJNZ NextCharacter
.endproc

    .res $535D - *, $C9

;; Shows the text of an error after "*** ". Nothing in the ROM calls it.
;; In: B' = the error
.proc ShowError
    EXX
    PUSH BC
    EXX
    CALL ShowNewLine
    LD A,MESSAGE_ERROR
    LD DE,[SectorBuffer]
    CALL CopyMessage
    CALL ShowZeroText
    POP BC                              ; the error
    LD DE,[SectorBuffer]
    LD C,DOS_EXPLAIN
    CALL FunctionsJump
.endproc

;; Shows a text by the function <DOS_CONOUT>.
;; In: DE = the text, with a 0 at its end
.proc ShowZeroText
    LD A,[DE]
    OR A
    RET Z
    PUSH DE
    LD E,A
    CALL OldWriteCharacter
    POP DE
    INC DE
    JR ShowZeroText
.endproc

    .res $53A7 - *, $C9

;; MSX-DOS1's place for the function <DOS_CONOUT>.
.proc OldWriteCharacter
    LD C,2
    JP CallFromOldEntry
.endproc

;; Shows a text up to a dollar sign, for <PrintTextInRam>. The text may be under the ROM, so it is read by code on the
;; stack.
;; In: DE = the text
.proc PrintDollarText
    LD HL,$C91A                         ; `LD A,[DE]` and `RET`
    PUSH HL
    CALL ReadUnderRom
    POP HL
    CP '$'
    RET Z
    PUSH DE
    LD E,A
    CALL OldWriteCharacter
    POP DE
    INC DE
    JR PrintDollarText
.endproc

;; Runs the code on the stack before the return address with RAM in page 1, and then puts the ROM there again.
.proc ReadUnderRom
    LD HL,SelectDiskRom
    PUSH HL
    LD HL,4                             ; the code
    ADD HL,SP
    PUSH HL
    JP SelectRam
.endproc

    .res $543C - *, $C9

;; MSX-DOS1's place for the function <DOS_CONST>.
.proc OldCheckKey
    LD C,DOS_CONST
    JP CallFromOldEntry
.endproc

    .res $5445 - *, $C9

;; MSX-DOS1's place for the function <DOS_CONIN>.
.proc OldReadCharacter
    LD C,DOS_CONIN
    JP CallFromOldEntry
.endproc

    .res $544E - *, $C9

;; MSX-DOS1's place for the function <DOS_INNOE>.
.proc OldReadHidden
    LD C,DOS_INNOE
    JP CallFromOldEntry
.endproc

    .res 1, $C9

;; MSX-DOS1's place for the function <DOS_DIRIO>.
.proc OldDirectConsole
    LD C,DOS_DIRIO
    JP CallFromOldEntry
.endproc

    .res $5462 - *, $C9

;; MSX-DOS1's place for the function <DOS_DIRIN>.
.proc OldReadDirect
    LD C,DOS_DIRIN
    .byte $11                           ; `LD DE,nn`: it takes the next instruction with it
.endproc

;; MSX-DOS1's place for the function <DOS_LSTOUT>.
.proc OldWritePrinter
    LD C,DOS_LSTOUT
    JP CallFromOldEntry
.endproc

    .res $546E - *, $C9

;; MSX-DOS1's place for the function <DOS_AUXIN>.
.proc OldReadAuxiliary
    LD C,DOS_AUXIN
    JP CallFromOldEntry
.endproc

    .res 1, $C9

;; MSX-DOS1's place for the function <DOS_AUXOUT>.
.proc OldWriteAuxiliary
    LD C,DOS_AUXOUT
    JP CallFromOldEntry
.endproc

    .res $553C - *, $C9

;; MSX-DOS1's place for the function <DOS_GDATE>.
.proc OldGetDate
    LD C,DOS_GDATE
    JP CallFromOldEntry
.endproc

    .res $5552 - *, $C9

;; MSX-DOS1's place for the function <DOS_SDATE>.
.proc OldSetDate
    LD C,DOS_SDATE
    JP CallFromOldEntry
.endproc

    .res $55DB - *, $C9

;; MSX-DOS1's place for the function <DOS_GTIME>.
.proc OldGetTime
    LD C,DOS_GTIME
    JP CallFromOldEntry
.endproc

    .res $55E6 - *, $C9

;; MSX-DOS1's place for the function <DOS_STIME>.
.proc OldSetTime
    LD C,DOS_STIME
    JP CallFromOldEntry
.endproc

    .res $55FF - *, $C9

;; MSX-DOS1's place for the function <DOS_VERIFY>.
.proc OldSetVerify
    LD C,DOS_VERIFY
    JP CallFromOldEntry
.endproc
