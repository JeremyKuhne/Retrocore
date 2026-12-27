; retrocore: style=strict

;; The start of the ROM: what the firmware reads to use it, with the external commands, and the jumps that CP/M programs
;; use.

.scope Header

;; The kind of the ROM: a background ROM, which the firmware lets set itself up at the start.
Kind:
    .byte 1
    ; Its mark number, its version and its modification: 0, 5 and 0.
    .byte 0, 5, 0
    .word CommandNames

;; The routines of the external commands, in the order of <CommandNames>. The first one is what the firmware calls to
;; set the ROM up.
.proc Commands
    JP Bios::Initialize
    JP Bios::Boot
    JP Tapes::SelectDisc
    JP Tapes::SelectDiscInput
    JP Tapes::SelectDiscOutput
    JP Tapes::SelectTape
    JP Tapes::SelectTapeInput
    JP Tapes::SelectTapeOutput
    JP Tapes::SelectDriveA
    JP Tapes::SelectDriveB
    JP Tapes::SetDrive
    JP Tapes::SetUser
    JP Records::ShowDirectory
    JP Records::Erase
    JP Records::Rename
.endproc

;; The jumps that <Bios::StartCpm> copies to <Extended::SetMessages> and the addresses after it.
.proc ExtendedJumps
    JP Disk::SetMessages
    JP Disk::SetupDisk
    JP Disk::SelectFormat
    JP Disk::ReadSector
    JP Disk::WriteSector
    JP Disk::FormatTrack
    JP Disk::MoveTrack
    JP Disk::GetDriveState
    JP Disk::SetRetryCount
    JP Bios::CallFirmware
    JP Bios::SetRegisterSave
    JP Console::SetupSerial
    JP Console::SetCommand
    JP Console::Input0Ready
    JP Console::ReadInput0
    JP Console::Output0Ready
    JP Console::WriteOutput0
    JP Console::Input1Ready
    JP Console::ReadInput1
    JP Console::Output1Ready
    JP Console::WriteOutput1
.endproc

;; The names of <Commands>, with bit 7 set in the last character of each. The last nine are control codes, so that only
;; programs use them: they do what the first nine of <ExtendedJumps> do.
CommandNames:
    .byte "CPM RO", 'M'|$80
    .byte "CP", 'M'|$80
    .byte "DIS", 'C'|$80
    .byte "DISC.I", 'N'|$80
    .byte "DISC.OU", 'T'|$80
    .byte "TAP", 'E'|$80
    .byte "TAPE.I", 'N'|$80
    .byte "TAPE.OU", 'T'|$80
    .byte 'A'|$80
    .byte 'B'|$80
    .byte "DRIV", 'E'|$80
    .byte "USE", 'R'|$80
    .byte "DI", 'R'|$80
    .byte "ER", 'A'|$80
    .byte "RE", 'N'|$80
    .byte $01|$80, $02|$80, $03|$80, $04|$80, $05|$80, $06|$80, $07|$80, $08|$80, $09|$80
    .byte 0                             ; the end

.endscope
