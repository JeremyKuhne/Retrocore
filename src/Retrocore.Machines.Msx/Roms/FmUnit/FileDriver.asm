; retrocore: style=strict

;; The file driver, S-call $20: a file on the cassette, in a data cartridge or on a disk is read or written whole.
;; Those on a cassette or a disk are in the format of `BSAVE`.

;; Reads or writes a file: S-call $20.
;; In: DE = the address of a <FileRequest>
;; Out: carry = set for an error, and A = what the driver was doing, as in <FileBlock::ERROR_PLACE>, and C = the
;;   error; otherwise A = 0
.proc UseFile
    LD IX,[FileBlockPointer]
    PUSH DE
    POP IY
    LD [IX+FileBlock::ERROR_PLACE],PLACE_START
    CALL CheckRequest
    JR C,Failed
    LD A,[IY+FileRequest::ACTION]
    ADD A,A
    LD HL,FileActions
    LD E,A
    RST FetchField
    EX DE,HL
    CALL JumpToHl
    JP NC,ReturnOk::Clear
    Failed:
    LD A,[IX+FileBlock::ERROR_PLACE]
    RET
.endproc

;; The routines of the <FileAction> values.
FileActions:
    .word ReadFile
    .word WriteFile
    .word ReadVoiceFile
    .word WriteVoiceFile

;; Checks the action and the device, and fills in a voice file's name.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc CheckRequest
    LD A,[IY+FileRequest::ACTION]
    CP FileAction::COUNT
    JR NC,TransferError::Request
    LD A,[IY+FileRequest::DEVICE]
    CP FileDevice::CASSETTE
    JR Z,CheckCassetteName
    CP FileDevice::CARTRIDGE
    JR Z,CheckCassetteName::Return
    CP FileDevice::DISK+$10
    JR NC,TransferError::Request
    CP FileDevice::DISK
    JR C,TransferError::Request

    ; A disk's file of voices has the extension `VOG` if none is given.
    LD A,[IY+FileRequest::EXTENSION]
    AND A
    JR NZ,Good
    LD A,[IY+FileRequest::ACTION]
    AND VOICE_ACTION_MASK
    CP FileAction::READ_VOICES
    JR NZ,Good
    LD HL,VoiceExtension
    LD A,[HL]
    LD [IY+FileRequest::EXTENSION],A
    INC HL
    LD A,[HL]
    LD [IY+FileRequest::EXTENSION+1],A
    INC HL
    LD A,[HL]
    LD [IY+FileRequest::EXTENSION+2],A
    Good:
    JR CheckCassetteName::Return
.endproc

;; A voice file's extension.
VoiceExtension:
    .byte "VOG"

;; Gives a file of voices on the cassette its name.
;; In: IY = the <FileRequest>
;; Out: A = the action without bit 0; BC = 0 if it gave the name; carry = clear
.proc CheckCassetteName
    LD A,[IY+FileRequest::ACTION]
    AND VOICE_ACTION_MASK
    CP FileAction::READ_VOICES
    JR NZ,Return
    LD DE,VoiceRequestName
    PUSH IY
    POP HL
    LD BC,FileRequest::NAME
    ADD HL,BC
    EX DE,HL
    LDIR
    Return:
    OR A
    RET
.endproc

;; The name.
VoiceRequestName:
    .byte "VOICE "

;; Ends with an error. Each entry's code is the operand of an `LD HL,nn` in those before it, whose first byte is $21.
;; Out: C = the error, carry = set
.proc TransferError
    LD C,ERROR_TRANSFER
    .byte $21
    ;; MSX-DOS has an error.
    Dos:
    LD C,ERROR_DOS
    .byte $21
    ;; The request is wrong.
    Request:
    LD C,ERROR_REQUEST
    .byte $21
    ;; The file is of another type.
    Type:
    LD C,ERROR_TYPE
    .byte $21
    ;; The file is larger than the buffer.
    Size:
    LD C,ERROR_SIZE
    .byte $21
    ;; The disk is busy, or there is none.
    Busy:
    LD C,ERROR_BUSY
    Return:
    SCF
    RET
.endproc

;; Reads a file.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadFile
    CALL OpenFile
    JR C,End
    CALL ReadHeader
    JR C,End
    CALL ReadBody
    End:
    JP StopDrives
.endproc

;; Reads a file of voices into the user's.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadVoiceFile
    LD HL,[MidbPointer]
    LD E,Midb::USER_VOICES
    RST FetchField
    EX DE,HL
    LD A,L
    OR H
    JP Z,TransferError::Request
    LD [IY+FileRequest::BUFFER],L
    LD [IY+FileRequest::BUFFER+1],H
    LD HL,USER_VOICES_SIZE
    LD [IY+FileRequest::SIZE],L
    LD [IY+FileRequest::SIZE+1],H
    CALL ReadFile
    RET C
    CALL ReadFileType
    AND A                               ; its type is 0
    JR Z,CheckCassetteName::Return
    JP TransferError::Type
.endproc

;; Writes a file.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc WriteFile
    CALL CreateFile
    RET C
    CALL OpenFile
    RET C
    CALL WriteHeader
    JR C,Failed
    CALL WriteBody
    JR C,Failed
    JP CloseFile

    ; Close the file after an error, which stays the one that is told.
    Failed:
    PUSH AF
    PUSH BC
    LD A,[IX+FileBlock::ERROR_PLACE]
    PUSH AF
    CALL CloseFile
    POP AF
    LD [IX+FileBlock::ERROR_PLACE],A
    POP BC
    POP AF
    RET
.endproc

;; Writes the user's voices to a file.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc WriteVoiceFile
    LD HL,[MidbPointer]
    LD E,Midb::USER_VOICES
    RST FetchField
    EX DE,HL
    LD A,L
    OR H
    JP Z,TransferError::Request
    LD [IY+FileRequest::BUFFER],L
    LD [IY+FileRequest::BUFFER+1],H
    LD HL,USER_VOICES_SIZE
    LD [IY+FileRequest::SIZE],L
    LD [IY+FileRequest::SIZE+1],H
    JR WriteFile
.endproc

;; Reads the type of the file read.
;; In: IY = the <FileRequest>
;; Out: A = the byte at <FILE_TYPE_OFFSET> in the buffer
.proc ReadFileType
    LD L,[IY+FileRequest::BUFFER]
    LD H,[IY+FileRequest::BUFFER+1]
    LD DE,FILE_TYPE_OFFSET
    ADD HL,DE
    LD A,[HL]
    RET
.endproc

;; Opens the file to read.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc OpenFile
    LD [IX+FileBlock::ERROR_PLACE],PLACE_OPEN
    LD HL,OpenRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
OpenRoutines:
    .word CheckCassetteName::Return, CheckCassetteName::Return, OpenDiskFile

;; Opens a disk's file.
.proc OpenDiskFile
    CALL PrepareFileBlock
    LD C,Dos::OPEN
    JP CallDos
.endproc

;; Reads the 7 bytes before the file and checks that it is of `BSAVE`'s kind.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadHeader
    LD [IX+FileBlock::ERROR_PLACE],PLACE_READ_HEADER
    LD HL,ReadHeaderRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
ReadHeaderRoutines:
    .word CheckCassetteName::Return, CheckCassetteName::Return, ReadDiskHeader

;; Reads a disk's file's header.
.proc ReadDiskHeader
    CALL TransferHeader
    RET C
    LD [IX+FileBlock::RECORD_SIZE],1
    LD [IX+FileBlock::RECORD_SIZE+1],0
    LD HL,BSAVE_HEADER_SIZE
    LD C,Dos::READ_BLOCK
    CALL CallDos
    RET C
    LD A,[IX+FileBlock::HEADER]
    CP BSAVE_FILE
    JP NZ,TransferError::Type
    JP CheckCassetteName::Return
.endproc

;; Reads the file itself.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadBody
    LD [IX+FileBlock::ERROR_PLACE],PLACE_READ_BODY
    LD HL,ReadBodyRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
ReadBodyRoutines:
    .word ReadCassetteBody, ReadCartridge, ReadDiskBody

;; Reads a cassette's file, as the event buffer.
.proc ReadCassetteBody
    CALL BorrowEventBuffer
    LD HL,ReadEvents
    CALL CallKeepingIndexes
    ;; Puts the event buffer back and turns BASIC's error in A into the driver's.
    Finish:
    PUSH AF
    CALL RestoreEventBuffer
    POP AF
    AND A
    JP Z,CheckCassetteName::Return
    CP $FF                              ; larger than the room
    JP Z,TransferError::Size
    JP TransferError
.endproc

;; Reads the data cartridge, from its first byte to its end or the buffer's.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadCartridge
    CALL TestCartridge
    PUSH IX
    LD IX,[MidbPointer]
    LD L,[IX+Midb::CARTRIDGE_SIZE]
    LD H,[IX+Midb::CARTRIDGE_SIZE+1]
    POP IX
    LD A,L
    OR H
    JP Z,TransferError
    LD HL,0
    LD E,[IY+FileRequest::BUFFER]
    LD D,[IY+FileRequest::BUFFER+1]
    LD C,[IY+FileRequest::SIZE]
    LD B,[IY+FileRequest::SIZE+1]
    NextByte:
    CALL ReadCartridgeByte
    JR C,Done
    LD [DE],A
    INC HL
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    Done:
    JP CheckCassetteName::Return
.endproc

;; Reads a disk's file into the buffer, if it has the room.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc ReadDiskBody
    CALL FindFileSize
    LD A,L
    OR H
    JP Z,TransferError::Size
    EX DE,HL
    LD L,[IY+FileRequest::SIZE]
    LD H,[IY+FileRequest::SIZE+1]
    OR A
    SBC HL,DE
    JP C,TransferError::Size
    PUSH DE
    LD E,[IY+FileRequest::BUFFER]
    LD D,[IY+FileRequest::BUFFER+1]
    LD C,Dos::SET_TRANSFER
    CALL CallDosUnchecked
    POP HL
    RET C
    ReadBlock:
    LD [IX+FileBlock::RECORD_SIZE],1
    LD [IX+FileBlock::RECORD_SIZE+1],0
    LD C,Dos::READ_BLOCK
    JP CallDos
.endproc

;; Closes the file written.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc CloseFile
    LD [IX+FileBlock::ERROR_PLACE],PLACE_CLOSE
    LD HL,CloseRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
CloseRoutines:
    .word CheckCassetteName::Return, CheckCassetteName::Return, CloseDiskFile

;; Closes a disk's file.
.proc CloseDiskFile
    LD C,Dos::CLOSE
    CALL CallDos
.endproc

;; Turns the disk drives' motors off after a file.
;;
;; The test of the hook is the wrong way round, so this happens only when there is no disk interface, whose routine it
;; calls. The test of the device takes the first letter of the name in the <FileBlock> for <FileRequest::DEVICE>.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Keeps: A, BC, IX, IY
.proc StopDrives
    DI
    PUSH IX
    PUSH IY
    PUSH AF
    PUSH BC
    LD A,[IX+FileBlock::NAME]
    AND FILE_DEVICE_MASK
    CP FileDevice::DISK
    JR NZ,Done
    LD A,[HookDiskSectors]
    CP OPCODE_RET
    JR NZ,Done
    LD IX,DISK_MOTORS_OFF
    LD IY,[DiskDrives]                  ; the disk interface's slot in its high byte
    CALL CallSlotEntry
    DI

    ; Let the disk's part of the timer interrupt run once. A loop of 512 was probably meant, but nothing counts HL
    ; down.
    LD HL,$0200
    NextTick:
    PUSH HL
    CALL HookTimer
    POP HL
    LD A,L
    OR H
    JR Z,NextTick                       ; retrocore: ignore=never-taken -- never: HL is still $0200
    Done:
    POP BC
    POP AF
    POP IY
    POP IX
    RET
.endproc

;; Creates the file to write.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc CreateFile
    LD [IX+FileBlock::ERROR_PLACE],PLACE_CREATE
    LD HL,CreateRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
CreateRoutines:
    .word CheckCassetteName::Return, CheckCassetteName::Return, CreateDiskFile

;; Creates a disk's file.
.proc CreateDiskFile
    CALL PrepareFileBlock
    LD C,Dos::CREATE
    JP CallDos
.endproc

;; Writes the 7 bytes before the file.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc WriteHeader
    LD [IX+FileBlock::ERROR_PLACE],PLACE_WRITE_HEADER
    LD HL,WriteHeaderRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
WriteHeaderRoutines:
    .word CheckCassetteName::Return, CheckCassetteName::Return, WriteDiskHeader

;; Writes a disk's file's header, whose addresses start at 0.
.proc WriteDiskHeader
    LD [IX+FileBlock::HEADER],BSAVE_FILE
    XOR A
    LD [IX+FileBlock::FIRST],A
    LD [IX+FileBlock::FIRST+1],A
    LD [IX+FileBlock::START],A
    LD [IX+FileBlock::START+1],A
    LD L,[IY+FileRequest::SIZE]
    LD H,[IY+FileRequest::SIZE+1]
    DEC HL
    LD [IX+FileBlock::LAST],L
    LD [IX+FileBlock::LAST+1],H
    CALL TransferHeader
    RET C
    LD [IX+FileBlock::RECORD_SIZE],1
    LD [IX+FileBlock::RECORD_SIZE+1],0
    LD HL,BSAVE_HEADER_SIZE
    LD C,Dos::WRITE_BLOCK
    JP CallDos
.endproc

;; Writes the file itself.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc WriteBody
    LD [IX+FileBlock::ERROR_PLACE],PLACE_WRITE_BODY
    LD HL,WriteBodyRoutines
    JP ChooseByDevice
.endproc

;; How to do it for the cassette, the cartridge and a disk.
WriteBodyRoutines:
    .word WriteCassetteBody, WriteCartridge, WriteDiskBody

;; Writes a cassette's file, as the event buffer.
.proc WriteCassetteBody
    CALL BorrowEventBuffer
    LD HL,WriteEvents
    CALL CallKeepingIndexes
    JP ReadCassetteBody::Finish
.endproc

;; Writes the buffer to the data cartridge.
;; In: IY = the <FileRequest>
;; Out: carry = set if it doesn't fit, and C = the error
.proc WriteCartridge
    CALL TestCartridge
    LD HL,0
    LD E,[IY+FileRequest::BUFFER]
    LD D,[IY+FileRequest::BUFFER+1]
    LD C,[IY+FileRequest::SIZE]
    LD B,[IY+FileRequest::SIZE+1]
    NextByte:
    LD A,[DE]
    CALL WriteCartridgeByte
    JP C,TransferError
    INC HL
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    JP CheckCassetteName::Return
.endproc

;; Writes the buffer to a disk's file.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Out: carry = set for an error, and C = the error
.proc WriteDiskBody
    LD E,[IY+FileRequest::BUFFER]
    LD D,[IY+FileRequest::BUFFER+1]
    LD C,Dos::SET_TRANSFER
    CALL CallDosUnchecked
    RET C
    LD [IX+FileBlock::RECORD_SIZE],1
    LD [IX+FileBlock::RECORD_SIZE+1],0
    LD L,[IY+FileRequest::SIZE]
    LD H,[IY+FileRequest::SIZE+1]
    LD C,Dos::WRITE_BLOCK
    JP CallDos
.endproc

;; Has MSX-DOS read or write <FileBlock::HEADER> next.
;; Out: carry = set for an error, and C = the error
.proc TransferHeader
    LD HL,[FileBlockPointer]
    LD DE,FileBlock::HEADER
    ADD HL,DE
    EX DE,HL
    LD C,Dos::SET_TRANSFER
    JP CallDosUnchecked
.endproc

;; Calls a routine and keeps IX and IY.
;; In: HL = the routine
.proc CallKeepingIndexes
    PUSH IX
    PUSH IY
    CALL JumpToHl
    POP IY
    POP IX
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Works out a file's size from its header.
;; In: IX = the <FileBlock>
;; Out: HL = the size; carry = as the subtraction leaves it
;; Keeps: A, BC
.proc FindFileSize
    LD L,[IX+FileBlock::LAST]
    LD H,[IX+FileBlock::LAST+1]
    LD E,[IX+FileBlock::FIRST]
    LD D,[IX+FileBlock::FIRST+1]
    INC HL
    OR A
    SBC HL,DE
    RET
.endproc

;; Jumps to a routine for the device.
;; In: HL = the address of three routines; IY = the <FileRequest>
.proc ChooseByDevice
    LD A,[IY+FileRequest::DEVICE]
    RRCA
    RRCA
    RRCA
    AND %11110                          ; 0, 2 or 4
    RST AddToPointer
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JP [HL]
.endproc

;; Fills the file control block with the drive and the name.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Keeps: DE, HL, IX, IY
.proc PrepareFileBlock
    PUSH IX
    LD B,FileBlock::HEADER
    NextByte:
    LD [IX+FileBlock::DRIVE],0
    INC IX
    DJNZ NextByte
    POP IX
    LD A,[IY+FileRequest::DEVICE]
    AND $0F
    LD [IX+FileBlock::DRIVE],A
    PUSH IX
    PUSH IY
    LD B,11
    NextCharacter:
    LD A,[IY+FileRequest::NAME]
    LD [IX+FileBlock::NAME],A
    INC IX
    INC IY
    DJNZ NextCharacter
    POP IY
    POP IX
    RET
.endproc

;; Calls MSX-DOS with the file control block.
;; In: C = the <Dos> function; HL = the records to move
;; Out: carry = set for an error, and C = the error
.proc CallDos
    LD DE,[FileBlockPointer]
    CALL CallDosKeepingIndexes
    JP C,TransferError::Busy
    AND A
    JP Z,CheckCassetteName::Return
    CP DOS_DISK_ERROR
    JP NZ,TransferError::Dos

    ; The disk's error in C is twice what the driver's is less 1, and 1 more when it is about writing.
    RRC C
    RES 7,C
    INC C
    JP TransferError::Return
.endproc

;; Calls MSX-DOS and only checks that it can be called.
;; In: C = the <Dos> function; DE, HL = what it takes
;; Out: carry = set for an error, and C = the error
.proc CallDosUnchecked
    CALL CallDosKeepingIndexes
    JP C,TransferError::Busy
    RET
.endproc

;; Calls MSX-DOS and keeps IX and IY.
;; In: C = the <Dos> function; DE, HL = what it takes
;; Out: carry = set if the call wasn't made
.proc CallDosKeepingIndexes
    PUSH IX
    PUSH IY
    CALL CallDisk::ForDriver
    POP IY
    POP IX
    RET
.endproc

;; Makes the buffer and the name of the request the event buffer's, for the cassette's routines.
;; In: IX = the <FileBlock>; IY = the <FileRequest>
;; Keeps: IX, IY
.proc BorrowEventBuffer
    PUSH IY
    LD IY,[MidbPointer]
    LD L,[IY+Midb::EVENT_BUFFER]
    LD H,[IY+Midb::EVENT_BUFFER+1]
    LD [IX+FileBlock::SAVED_BUFFER],L
    LD [IX+FileBlock::SAVED_BUFFER+1],H
    LD L,[IY+Midb::EVENT_SIZE]
    LD H,[IY+Midb::EVENT_SIZE+1]
    LD [IX+FileBlock::SAVED_SIZE],L
    LD [IX+FileBlock::SAVED_SIZE+1],H
    POP IY
    LD E,[IY+FileRequest::BUFFER]
    LD D,[IY+FileRequest::BUFFER+1]
    LD C,[IY+FileRequest::SIZE]
    LD B,[IY+FileRequest::SIZE+1]
    LD HL,DefineEventBuffer
    CALL CallKeepingIndexes
    PUSH IX
    PUSH IY
    LD HL,[MidbPointer]
    LD DE,Midb::EVENT_FILE
    ADD HL,DE
    LD B,6
    NextCharacter:
    LD A,[HL]
    LD [IX+FileBlock::SAVED_NAME],A
    LD A,[IY+FileRequest::NAME]
    LD [HL],A
    INC HL
    INC IX
    INC IY
    DJNZ NextCharacter
    POP IY
    POP IX
    RET
.endproc

;; Puts the event buffer and its file's name back.
;; In: IX = the <FileBlock>
;; Keeps: IX, IY
.proc RestoreEventBuffer
    LD E,[IX+FileBlock::SAVED_BUFFER]
    LD D,[IX+FileBlock::SAVED_BUFFER+1]
    LD C,[IX+FileBlock::SAVED_SIZE]
    LD B,[IX+FileBlock::SAVED_SIZE+1]
    LD HL,DefineEventBuffer
    CALL CallKeepingIndexes
    PUSH IX
    LD HL,[MidbPointer]
    LD DE,Midb::EVENT_FILE
    ADD HL,DE
    LD B,6
    NextCharacter:
    LD A,[IX+FileBlock::SAVED_NAME]
    LD [HL],A
    INC HL
    INC IX
    DJNZ NextCharacter
    POP IX
    RET
.endproc
