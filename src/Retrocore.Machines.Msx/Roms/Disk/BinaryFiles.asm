; retrocore: style=strict

;; Disk BASIC's `BSAVE` and `BLOAD`, and `DSKI$` and `DSKO$` ($69E7-$6BD9).

;; Runs `BSAVE` for a disk, called through <SaveBinaryJump>.
;; In: HL = the text after the name, D = the drive, FileName = the name
;; Errors: Illegal function call if the end is below the start, or for memory below $8000
.proc SaveBinaryFile
    PUSH DE
    CALL CommaThenAddress
    LD [SaveEntry],DE
    PUSH DE
    CALL CommaThenAddress
    LD [SaveEnd],DE
    EX [SP],HL
    EX DE,HL

    ; The end can't be below the start.
    RST $20
    JP C,IllegalFunctionCallError
    EX DE,HL
    EX [SP],HL

    ; After them come `,S`, for the screen's memory, or the address where the program runs.
    CALL GetCharacter
    SCF
    JR Z,HasEntry
    CALL ExpectCharacter
    .byte $2C
    CP 'S'
    JR NZ,GetEntry
    CALL GetCharacter::GetNext
    AND A
    JR HasEntry
    GetEntry:
    CALL CommaThenAddress::Address
    LD [SaveEntry],DE
    SCF
    HasEntry:
    POP BC

    ; Only memory from page 2 up can be saved.
    JR NC,CanSave
    INC B
    DEC B
    JP P,IllegalFunctionCallError
    CanSave:
    POP DE
    PUSH HL
    PUSH BC
    PUSH AF
    XOR A
    LD E,FILE_OUTPUT
    LD IX,Basic::OpenFile
    CALL CallBasicIx

    ; The header: $FE, and the start, the end and the entry address.
    LD A,PROGRAM_BINARY
    CALL WriteFirstByte
    POP AF
    POP HL
    PUSH HL
    PUSH AF
    CALL WriteWord
    LD HL,[SaveEnd]
    CALL WriteWord
    LD HL,[SaveEntry]
    CALL WriteWord
    POP AF
    POP BC
    PUSH AF

    ; Write the memory, as records of one byte.
    LD [TransferAddress],BC
    LD HL,[SaveEnd]
    AND A
    SBC HL,BC
    INC HL
    POP AF
    JR NC,SaveScreen
    CALL WriteFile0

    ; Close the file without a control Z at its end.
    Close:
    LD A,$FF
    LD [ProgramLoadFlag],A
    XOR A
    LD IX,Basic::CloseFile
    CALL CallBasicIx
    JP FinishStatement

    ; The screen's memory goes through a buffer.
    SaveScreen:
    CALL StartScreenTransfer
    NextBuffer:
    PUSH HL
    LD DE,[SaveEntry]
    RST $20
    PUSH AF
    LD C,L
    LD B,H
    LD HL,[SaveEnd]
    PUSH HL
    ADD HL,BC
    LD [SaveEnd],HL
    POP HL
    LD DE,[TransferAddress]
    CALL Bios::CopyFromVram
    POP AF
    JR NC,LastBuffer
    POP HL
    PUSH HL
    CALL WriteFile0
    LD HL,[SaveEntry]
    POP DE
    AND A
    SBC HL,DE
    LD [SaveEntry],HL
    EX DE,HL
    JR NextBuffer
    LastBuffer:
    POP HL
    LD HL,[SaveEntry]
    CALL WriteFile0
    JR Close
.endproc

;; Runs `BLOAD` for a disk, called through <LoadBinaryJump>.
;; In: HL = the text after the name, D = the drive, FileName = the name
;; Errors: Bad file mode for a file that isn't a binary one
.proc LoadBinaryFile
    PUSH DE
    XOR A
    LD [BinaryRun],A

    ; The offset is 0 if none is given.
    LD C,A
    LD B,A
    CALL GetCharacter
    JR Z,Open
    CALL ExpectCharacter
    .byte $2C
    CP 'R'
    JR Z,SetOption
    CP 'S'
    JR NZ,GetOffset
    SetOption:
    LD [BinaryRun],A
    CALL GetCharacter::GetNext
    JR Z,Open
    CALL ExpectCharacter
    .byte $2C
    GetOffset:
    CALL CommaThenAddress::Address
    LD B,D
    LD C,E
    Open:
    POP DE
    PUSH HL
    PUSH BC
    LD A,$FF
    LD [ProgramLoadFlag],A
    XOR A
    LD E,FILE_INPUT
    LD IX,Basic::OpenFile               ; BC and HL stay on the stack
    CALL CallBasicIx
    LD DE,[ControlBlocks]
    CALL ReadByte
    CP PROGRAM_BINARY
    JP NZ,BadFileModeError

    ; Add the offset to the three addresses.
    POP BC
    CALL ReadAddress
    PUSH HL
    CALL ReadAddress
    PUSH HL
    CALL ReadAddress
    LD [SaveEntry],HL
    POP HL
    POP BC
    AND A
    SBC HL,BC
    INC HL
    LD [TransferAddress],BC
    LD A,[BinaryRun]
    CP 'S'
    JR Z,LoadScreen
    CALL ReadRecordBlock
    Finish:
    LD IX,Basic::EndPrint
    CALL CallBasicIx
    POP HL
    RET
    LoadScreen:
    CALL StartScreenTransfer
    NextBuffer:
    PUSH HL
    LD DE,[SaveEntry]
    RST $20
    PUSH AF
    LD DE,[ControlBlocks]
    CALL ReadRecordBlock
    POP AF
    POP BC
    PUSH BC
    PUSH AF
    LD HL,[SaveEnd]
    PUSH HL
    ADD HL,BC
    LD [SaveEnd],HL
    POP DE
    LD HL,[TransferAddress]
    POP AF
    JR NC,LastBuffer
    CALL Bios::CopyToVram
    LD HL,[SaveEntry]
    POP DE
    AND A
    SBC HL,DE
    LD [SaveEntry],HL
    EX DE,HL
    JR NextBuffer
    LastBuffer:
    POP BC
    LD BC,[SaveEntry]
    CALL Bios::CopyToVram
    XOR A
    LD [BinaryRun],A
    JR Finish
.endproc

;; Reads an address from file 0 and adds the offset.
;; In: BC = the offset, DE = file 0's control block
;; Out: HL = the address
;; Keeps: BC, DE
.proc ReadAddress
    PUSH BC
    CALL ReadByte
    PUSH AF
    CALL ReadByte
    LD H,A
    POP AF
    LD L,A
    POP BC
    ADD HL,BC
    RET
.endproc

;; Takes a comma and an address.
;; In: HL = the text
;; Out: DE = the address, HL = the text after it
;; Errors: Syntax error
.proc CommaThenAddress
    CALL ExpectCharacter
    .byte $2C
    ;; Takes an address.
    Address:
    LD IX,Basic::EvaluateBinaryAddress
    JP CallBasicIx
.endproc

;; Gives `DSKI$(drive,sector)`, for <HookDskiFunction>: reads a sector to <DirectoryBuffer>, and gives an empty string.
;; Errors: Bad drive name, Syntax error
.proc ReadSectorHook
    CALL SkipBasic
    CALL GetCharacter::GetNext
    CALL ExpectCharacter
    .byte $28
    CALL DriveAndSector
    CALL ExpectCharacter
    .byte $29
    PUSH HL
    LD HL,Basic::EmptyText
    LD [$F7F8],HL
    POP HL
    LD A,TYPE_STRING
    LD [ValueType],A
    AND A
    JR WriteSectorHook::Transfer
.endproc

;; Runs `DSKO$ drive,sector`, for <HookDskoStatement>: writes a sector from <DirectoryBuffer>.
;; Errors: Bad drive name
.proc WriteSectorHook
    CALL SkipBasic
    CALL DriveAndSector
    CALL GetCharacter
    RET NZ
    SCF                                 ; for writing
    ;; Reads or writes the sector.
    ;; In: C = the drive, DE = the sector, carry = set to write
    Transfer:
    PUSH AF
    PUSH HL
    PUSH DE
    LD E,C
    CALL GetDiskSpace
    INC A
    JP Z,BadDriveNameError
    POP DE
    POP HL
    POP AF
    PUSH HL

    ; The buffer no longer has a sector of the directory.
    LD A,NO_DRIVE
    LD [DirectoryDrive],A
    LD A,[IX+DriveTable::DRIVE]
    LD B,1
    LD C,[IX+DriveTable::MEDIA]
    LD HL,[DirectoryBuffer]
    CALL Bios::DiskSectors
    POP HL
    RET
.endproc

;; Takes a drive, a comma and a sector.
;; In: HL = the text
;; Out: C = the drive, DE = the sector, HL = the text after them
;; Errors: Syntax error
.proc DriveAndSector
    LD IX,Basic::EvaluateByte
    CALL CallBasicIx
    PUSH DE
    CALL ExpectCharacter
    .byte $2C
    LD IX,Basic::EvaluateAddress
    CALL CallBasicIx
    POP BC
    RET
.endproc
