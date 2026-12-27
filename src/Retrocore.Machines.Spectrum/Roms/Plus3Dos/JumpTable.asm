; retrocore: style=strict

;; +3DOS's jump table, which is how programs call it. `Plus3/Dos.asm` has the addresses and the names in the +3's
;; manual.

    .res $0100 - *                      ; not used

;; A jump for each routine, from <InitializeDos> on.
DosJumps:
    JP InitializeDos
    JP GetVersion
    JP OpenFile
    JP CloseFile
    JP AbandonFile
    JP GetHeader
    JP ReadFile
    JP WriteFile
    JP ReadByte
    JP WriteByte
    JP ReadCatalog
    JP GetFreeSpace
    JP DeleteFiles
    JP RenameFile
    JP StartDisk
    JP SetDrive
    JP SetUser
    JP GetPosition
    JP SetPosition
    JP GetEnd
    JP GetMemoryUse
    JP SetMemoryUse
    JP FlushDrive
    JP SetAccess
    JP SetAttributes
    JP OpenDrive
    JP SetMessage
    JP GetDriveBlock
    JP MapDriveB
    JP TestInterface
    JP InitializeDriver
    JP SetTimes
    JP SetRetries
    JP ReadSector
    JP WriteSector
    JP CheckSector
    JP FormatTrack
    JP ReadSectorId
    JP TestUnsuitable
    JP LogIn
    JP SelectFormat
    JP TestDriveB
    JP GetDriveStatus
    JP GetEquipment
    JP SetEncoder
    JP MakeDriveBlock
    JP MakeShortDriveBlock
    JP SeekTrack
    JP ReadController
    JP WriteController
    JP MotorOn
    JP StartMotorTimer
    JP MotorOff
