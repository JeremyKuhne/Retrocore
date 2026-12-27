; retrocore: style=strict

;; The hooks of BASIC that Disk BASIC uses.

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
    LD [HL],$F7                         ; `RST $30`
    INC HL
    LD A,[DiskRomSlot]
    LD [HL],A
    INC HL
    EX DE,HL
    LDI
    LDI
    LD A,$C9                            ; `RET`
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
    .word HookDiskSectors, SectorsHook
    .word HookFormatDisk, FormatWithFreeMemory

;; An empty text, and the end of <HookTable>.
EmptyText:
    .word 0
;; What <HookPossibleDisk> gets: BASIC goes on where a name may be that of a device, without the check before that.
.proc PossibleDiskHook
    INC SP
    INC SP
    JP Basic::NameWithoutDevice
.endproc
