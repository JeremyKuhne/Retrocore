; retrocore: style=strict

;; The start of the +2A's and +3's disk drives.

;; Starts +3DOS, looks for the drives, and prints which there are. The editor's ROM calls it as the machine starts.
.proc StartDrives
    CALL UseEditorStack
    LD HL,MachineFlags
    BIT DOS_STARTED,[HL]
    JR NZ,Started
    CALL UseDosStack
    CallDos Dos::InitializeDos
    CALL LeaveDosStack
    LD HL,MachineFlags
    SET DOS_STARTED,[HL]
    Started:
    LD A,$FF                            ; it can ask
    LD HL,Dos::AskAboutError
    CALL UseDosStack
    CallDos Dos::SetMessage
    CALL LeaveDosStack
    CALL UseBasicStack
    LD HL,DriveText
    CALL PrintDriveText
    LD HL,MachineFlags
    RES HAS_DISK,[HL]
    CALL UseEditorStack

    ; Is there a disk interface?
    CALL UseDosStack
    CallDos Dos::TestInterface
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,HasInterface
    LD HL,OnlyMText
    CALL PrintDriveText
    JR End
    HasInterface:
    LD A,$41
    LD [LoadDrive],A
    LD [SaveDrive],A
    LD HL,MachineFlags
    SET HAS_DISK,[HL]
    RES HAS_DRIVE_B,[HL]
    CALL UseEditorStack

    ; Is there a drive B?
    CALL UseDosStack
    CallDos Dos::TestDriveB
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,HasTwo
    LD C,0                              ; drive B is the first one too, with another disk in it
    LD HL,Dos::AskForDisk
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::MapDriveB
    CALL LeaveDosStack
    CALL UseBasicStack
    LD HL,OneDriveText
    CALL PrintDriveText
    JR End
    HasTwo:
    LD HL,MachineFlags
    SET HAS_DRIVE_B,[HL]
    LD HL,TwoDrivesText
    CALL PrintDriveText
    End:
    LD HL,AvailableText
    CALL PrintDriveText
    RET
.endproc

;; Prints a text up to a 0.
;; In: HL = the text
;; Out: HL = the 0
.proc PrintDriveText
    LD A,[HL]
    OR A
    RET Z
    CallBasic Basic48::Restart10
    INC HL
    JR PrintDriveText
.endproc

;; The message's start.
DriveText:
    .byte "Drive",0

;; For a machine without a disk interface.
OnlyMText:
    .byte " M:",0

;; For a +3 with one drive.
OneDriveText:
    .byte "s A: and M:",0

;; For a +3 with two drives.
TwoDrivesText:
    .byte "s A:, B: and M:",0

;; The message's end.
AvailableText:
    .byte " available.",0
