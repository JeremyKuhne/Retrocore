; retrocore: style=strict

;; Formatting a disk, and the messages about drives ($60B0-$62E7).

;; Formats a disk in the free memory of BASIC, whose hook for <Bios::FormatDisk> calls this.
.proc FormatForBasic
    AND A
    ;; Formats a disk in the BC bytes at HL when carry is set.
    ;;
    ;; It asks for the drive and what the driver wants to know, and shows how it went.
    FormatDisk:
    LD [FormatStack],SP
    CALL NC,FindFreeMemory
    PUSH HL
    PUSH BC
    LD A,[DriveCount]
    DEC A
    JR Z,HasDrive                       ; one drive: nothing to ask
    AskDrive:
    CALL PrintInline
    .byte "Drive name? (", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    LD A,[DriveCount]
    LD B,A
    LD A,'A'
    JR ShowDrive
    NextDrive:
    PUSH AF
    LD A,','
    CALL ShowCharacter
    POP AF
    ShowDrive:
    CALL ShowCharacter
    INC A
    DJNZ NextDrive
    CALL PrintInline
    .byte ") ", 0
    CALL AskForReady::ReadFormatKey
    CALL ShowAndEndLine
    AND ~('a' - 'A') & $FF
    SUB 'A'
    LD HL,DriveCount
    CP [HL]
    JR NC,AskDrive

    ; Show the driver's choices, if it has any.
    HasDrive:
    CALL ForgetFat
    CALL FindInterface
    PUSH IY
    PUSH AF
    PUSH IY
    LD IX,MenuEntry
    CALL Bios::CallSlot
    LD A,L
    OR H
    JR Z,Format
    POP AF
    NextCharacter:
    PUSH AF
    CALL Bios::ReadSlot
    AND A
    JR Z,AskChoice
    CALL ShowCharacter
    INC HL
    POP AF
    JR NextCharacter
    AskChoice:
    POP AF
    CALL PrintInline
    .byte "? ", 0
    ReadChoice:
    CALL AskForReady::ReadFormatKey
    SUB '1'
    CP 9
    JR NC,ReadChoice
    ADD A,'1'
    CALL ShowAndEndLine
    SUB '0'
    PUSH AF
    Format:
    CALL AskForReady
    POP AF
    POP DE
    POP IY
    POP BC
    POP HL
    LD IX,FormatEntry
    CALL Bios::CallSlot
    LD HL,FormatDoneText
    JR NC,ShowResult
    LD HL,FormatErrorTable
    CALL FindPrimary::AddIndex
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ShowResult:
    CALL ShowAndEndLine::EndLine
    CALL PrintText
    JP ShowAndEndLine::EndLine
.endproc

;; Waits for a new key.
;; Out: A = the key
.proc WaitForKey
    XOR A
    LD [HasKeyAhead],A
    LD IX,Bios::ClearKeyBuffer
    CALL CallMainRom
    JP TakeKey
.endproc

;; Asks for a key when the disk is ready.
.proc AskForReady
    CALL PrintInline
    .byte "Strike a key when ready ", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    ;; Reads a key, and stops the formatting for control C.
    ReadFormatKey:
    CALL WaitForKey
    CP CHAR_CTRL_C
    RET NZ
    LD SP,[FormatStack]
    CALL PrintInline
    .byte $0D, $0A
    .byte "Aborted", 0
    RET
.endproc

;; What <FormatDisk> shows for the driver's errors: first a disk that can't be written.
FormatErrors:
    .byte "Write protected", 0

;; The drive has no disk.
NotReadyText:
    .byte "Not ready", 0

;; All other errors.
DiskErrorText:
    .byte "Disk error", 0

;; The driver doesn't know the choice.
BadParameterText:
    .byte "Bad parameter", 0

;; All went well.
FormatDoneText:
    .byte "Format complete", 0
    .byte 0

;; Makes the string that a function of BASIC built its result.
.proc ReturnString
    LD DE,NewDescriptor
    LD HL,[TemporaryPointer]
    LD [Accumulator+2],HL
    LD A,3
    LD [ValueType],A
    CALL Basic::CopyNumber
    LD DE,StringsBottom
    RST $20
    LD [TemporaryPointer],HL
    RET NZ
    JP StringFormulaError
.endproc

;; Has all interfaces' drivers stop their motors.
;; Out: B = 0
.proc StopAllMotors
    LD HL,Interfaces
    LD B,4
    NextInterface:
    INC HL
    LD A,[HL]
    PUSH AF
    POP IY
    INC HL
    PUSH HL
    PUSH BC
    LD HL,StopMotorsEntry               ; an interface may have no such entry
    PUSH HL
    POP IX
    AND A
    CALL NZ,Bios::ReadSlot
    AND A
    CALL NZ,Bios::CallSlot
    POP BC
    POP HL
    DJNZ NextInterface
    RET
.endproc

;; Sets <HookDefaultTypes> to call <SetFileSpace>, if a cartridge uses <HookClearVariables>, which BASIC calls just
;; before it.
;; Out: A = the ROM's slot
.proc SetTypeHook
    LD A,[HookClearVariables]
    CP $C9
    JR Z,GiveSlot
    LD HL,DefaultTypesHook
    LD DE,HookDefaultTypes
    LD BC,DEFAULT_TYPES_HOOK_BYTES
    LDIR
    CALL GetPageSlot
    LD [HookDefaultTypes+1],A
    GiveSlot:
    JP GetPageSlot
.endproc

;; The texts for the driver's errors, 0 to 16.
FormatErrorTable:
    .word FormatErrors                  ; 0: write protected
    .word NotReadyText                  ; 2
    .word DiskErrorText                 ; 4: bad data
    .word DiskErrorText                 ; 6: track not found
    .word DiskErrorText                 ; 8: sector not found
    .word DiskErrorText                 ; 10: write fault
    .word BadParameterText              ; 12
    .word TakeMemoryOrStop::MemoryText  ; 14
    .word DiskErrorText                 ; 16

;; Asks for the other drive's disk, when one drive acts as two.
;;
;; The message names the drive in <DriverDrive>.
;; Keeps: DE, IY
;; Also: PROMPT (MSXTDB)
.proc AskForDisk
    LD A,[DriverDrive]
    ADD A,'A'
    CALL HookChangeDisk
    PUSH AF
    CALL PrintInline
    .byte $0D, $0A
    .byte "Insert diskette for drive ", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    POP AF
    CALL ShowCharacter
    CALL PrintInline
    .byte ":", $0D, $0A
    .byte "and strike a key when ready", 0

    ; Room for a longer text.
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    WaitForOther:
    CALL WaitForKey
    CP CHAR_CTRL_C
    JR Z,WaitForOther
    JR ShowAndEndLine::EndLine
.endproc

;; Shows a character, and goes to the next line.
;; In: A = the character
;; Keeps: A, BC, DE, HL
.proc ShowAndEndLine
    CALL ShowCharacter
    ;; Goes to the next line.
    EndLine:
    PUSH AF
    LD A,CHAR_RETURN
    CALL ShowCharacter
    LD A,CHAR_LINE_FEED
    CALL ShowCharacter
    POP AF
    RET
.endproc

;; Finds the free memory between BASIC's arrays and the stack, with 256 bytes left for that.
;; Out: HL = its address, BC = its length, 0 for none
.proc FindFreeMemory
    LD HL,$10000 - 256
    ADD HL,SP
    LD DE,[ArraysEnd]
    XOR A
    SBC HL,DE
    LD C,L
    LD B,H
    EX DE,HL
    RET NC
    LD C,A
    LD B,A
    RET
.endproc
