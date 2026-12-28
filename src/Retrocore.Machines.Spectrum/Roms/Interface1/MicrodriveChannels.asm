; retrocore: style=strict

;; The channels of the Microdrives, <MicrodriveChannel>s, and the records that a file has on the tape.
;;
;; A cartridge's tape is a loop of up to 254 sectors, each a header and a record. A file's records may be in any order;
;; each has its number, and the last one says so. For each drive in use the memory has a map of 256 bits, one for each
;; sector, which is 1 for one that is taken, or hasn't been seen yet. The channels of a drive share it.
;;
;; The channel has the last header and the last record that the ROM has read, or the ones that it writes.

;; Makes a channel for a file, marked as one of a single statement, and a map for its drive if it has none.
;; In: Drive = the drive; NameLength, NameStart = the file's name
;; Out: IX = the channel; HL = its distance from <ChannelsStart> and 1, as a stream has it
;; Errors: Reading a 'write' file, Out of memory
.proc MakeMicrodriveChannel
    EXX
    LD HL,0                             ; HL' = the drive's map, if there is one
    EXX
    LD IX,[ChannelsStart]
    LD DE,STANDARD_CHANNELS_SIZE
    ADD IX,DE
    NextChannel:
    LD A,[IX+Channel::OUTPUT]
    CP CHANNELS_END
    JR Z,MakeRoom
    LD A,[IX+Channel::LETTER]
    AND ~TEMPORARY & $FF
    CP 'M'
    JR NZ,GoOn
    LD A,[Drive]
    CP [IX+MicrodriveChannel::DRIVE]
    JR NZ,GoOn
    EXX
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    EXX
    LD BC,[NameLength]
    LD HL,[NameStart]
    CALL CompareNames
    JR NZ,GoOn                          ; another file
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR Z,GoOn                           ; it is open for reading, and may be so twice
    RST $20
    .byte Interface1Error::READING_WRITE_FILE
    GoOn:
    LD E,[IX+Channel::LENGTH]
    LD D,[IX+Channel::LENGTH+1]
    ADD IX,DE
    JR NextChannel
    MakeRoom:
    LD HL,[ProgramStart]
    DEC HL
    PUSH HL                             ; where the channel is going to be
    LD BC,MICRODRIVE_CHANNEL_SIZE
    .if VERSION = VERSION_2

    ; There has to be room for 80 bytes more.
    PUSH HL
    PUSH BC
    LD HL,[CalculatorTop]
    ADD HL,BC
    JP C,OutOfMemory
    LD BC,80
    ADD HL,BC
    JP C,OutOfMemory
    SBC HL,SP
    JP NC,OutOfMemory
    POP BC
    POP HL
    .endif
    CallMain MainRom::MakeRoom
    POP DE
    PUSH DE
    LD HL,MicrodriveChannelStart
    LD BC,MicrodriveChannelEnd-MicrodriveChannelStart
    LDIR
    LD A,[Drive]
    LD [IX+MicrodriveChannel::DRIVE],A
    LD BC,MICRODRIVE_CHANNEL_SIZE
    PUSH IX
    POP HL
    CALL MoveNames                      ; the name may have moved
    EX DE,HL                            ; HL = the name
    LD BC,[NameLength]
    BIT 7,B
    JR NZ,HasName                       ; there is none
    NextOfName:
    LD A,B
    OR C
    JR Z,HasName
    LD A,[HL]
    LD [IX+MicrodriveChannel::NAME],A
    INC HL
    INC IX
    DEC BC
    JR NextOfName
    HasName:
    POP IX
    EXX
    LD A,H
    OR L
    JR NZ,HasMap                        ; the drive has a map

    ; The maps are before the channels.
    LD HL,[ChannelsStart]
    PUSH HL
    DEC HL
    LD BC,MAP_SIZE
    CallMain MainRom::MakeRoom
    POP HL
    LD BC,MAP_SIZE
    ADD IX,BC
    CALL MoveNames
    .if VERSION = VERSION_1
    ; The map is cleared also when another channel of the drive uses it.
    HasMap:
    LD [IX+MicrodriveChannel::MAP],L
    LD [IX+MicrodriveChannel::MAP+1],H
    LD A,$FF                            ; no sector is known to be free
    LD B,MAP_SIZE
    ClearMap:
    LD [HL],A
    INC HL
    DJNZ ClearMap
    .else
    LD A,$FF                            ; no sector is known to be free
    LD B,MAP_SIZE
    PUSH HL
    ClearMap:
    LD [HL],A
    INC HL
    DJNZ ClearMap
    POP HL
    HasMap:
    LD [IX+MicrodriveChannel::MAP],L
    LD [IX+MicrodriveChannel::MAP+1],H
    .endif

    ; Both blocks start with a preamble.
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::HEADER_PREAMBLE
    ADD HL,DE
    EX DE,HL
    LD HL,Preamble
    LD BC,PREAMBLE_SIZE
    LDIR
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_PREAMBLE
    LD BC,PREAMBLE_SIZE
    ADD HL,DE
    EX DE,HL
    LD HL,Preamble
    LDIR
    PUSH IX
    POP HL
    LD DE,[ChannelsStart]
    OR A
    SBC HL,DE
    INC HL
    RET
    .if VERSION = VERSION_2
    OutOfMemory:
    LD [IY],ErrorCode::OUT_OF_MEMORY
    RST $28
    .endif
.endproc

;; Removes a channel without writing what it still has, and the drive's map if no other channel uses it.
;; In: IX = the channel
.proc RemoveMicrodriveChannel
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    PUSH HL
    LD A,[IX+MicrodriveChannel::DRIVE]
    PUSH AF
    PUSH IX
    POP HL
    LD BC,MICRODRIVE_CHANNEL_SIZE
    CallMain MainRom::Reclaim
    PUSH IX
    POP HL
    LD DE,[ChannelsStart]
    OR A
    SBC HL,DE
    INC HL
    LD BC,MICRODRIVE_CHANNEL_SIZE
    CALL CloseStreams
    POP AF
    POP HL                              ; HL = the map
    LD B,A                              ; B = the drive
    LD IX,[ChannelsStart]
    LD DE,STANDARD_CHANNELS_SIZE
    ADD IX,DE
    NextChannel:
    LD A,[IX+Channel::OUTPUT]
    CP CHANNELS_END
    JR Z,RemoveMap
    LD A,[IX+Channel::LETTER]
    AND ~TEMPORARY & $FF
    CP 'M'
    JR NZ,GoOn
    LD A,[IX+MicrodriveChannel::DRIVE]
    CP B
    RET Z                               ; it still needs the map
    GoOn:
    LD E,[IX+Channel::LENGTH]
    LD D,[IX+Channel::LENGTH+1]
    ADD IX,DE
    JR NextChannel
    RemoveMap:
    LD BC,MAP_SIZE
    PUSH HL
    PUSH BC
    CallMain MainRom::Reclaim
    POP BC
    POP HL
    CALL MoveMaps
    RET
.endproc

;; The input of a Microdrive channel.
;; Also: MRDCH (SPECMD)
.proc ReadMicrodrive
    LD IX,[CurrentChannel]
    LD HL,ReadFileByte
    JP ReadFromChannel
.endproc

;; Gets a file's next byte. The next record comes from the tape when it's needed.
;; In: IX = the channel
;; Out: A = the byte; carry = set if there is one, and clear with zero clear at the end of the file
;; Errors: Reading a 'write' file, File not found, Microdrive not present, BREAK into program
.proc ReadFileByte
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR Z,TestBuffer
    RST $20
    .byte Interface1Error::READING_WRITE_FILE
    TestBuffer:
    LD E,[IX+MicrodriveChannel::POSITION]
    LD D,[IX+MicrodriveChannel::POSITION+1]
    LD L,[IX+MicrodriveChannel::RECORD_LENGTH]
    LD H,[IX+MicrodriveChannel::RECORD_LENGTH+1]
    SCF
    SBC HL,DE
    JR C,EndOfRecord                    ; all of the record has been read
    INC DE
    LD [IX+MicrodriveChannel::POSITION],E
    LD [IX+MicrodriveChannel::POSITION+1],D
    DEC DE
    PUSH IX
    ADD IX,DE
    LD A,[IX+MicrodriveChannel::DATA]   ; from the buffer
    POP IX
    SCF
    RET
    EndOfRecord:
    BIT LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    JR Z,NextRecord
    XOR A
    ADD A,Control::ENTER                ; zero and carry are clear
    RET
    NextRecord:
    LD DE,0
    LD [IX+MicrodriveChannel::POSITION],E
    LD [IX+MicrodriveChannel::POSITION+1],D
    INC [IX+MicrodriveChannel::RECORD]
    CALL ReadRecord
    XOR A
    CALL SetMotor
    JR TestBuffer
.endproc

;; Starts the motor and reads the file's record of the number in MicrodriveChannel::RECORD.
;; In: IX = the channel
;; Errors: File not found, Microdrive not present, BREAK into program
.proc ReadRecord
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
.endproc

;; Reads the file's record of the number in MicrodriveChannel::RECORD, with the motor on.
;; In: IX = the channel
;; Errors: File not found, BREAK into program
.proc FindRecord
    LD BC,5 * 255
    LD [SectorCount],BC
    Next:
    CALL ReadSector
    JR C,Another                        ; it's another file's, or broken
    JR Z,Another                        ; the sector is free
    LD A,[IX+MicrodriveChannel::RECORD_NUMBER]
    CP [IX+MicrodriveChannel::RECORD]
    JR NZ,Another
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    CALL SumData
    RET Z
    Another:
    CALL CountSector
    JR NZ,Next
    RST $20
    .byte Interface1Error::FILE_NOT_FOUND
.endproc

;; Reads the next sector: its header and its record.
;; In: IX = the channel
;; Out: carry = set if the record is broken or another file's; zero = set if the sector is free
;; Errors: BREAK into program
.proc ReadSector
    CALL ReadHeader
    LD DE,MicrodriveChannel::RECORD_FLAG-MicrodriveChannel::HEADER_FLAG
    ADD HL,DE
    CALL ReadRecordBlock
    CALL SumDescriptor
    JR NZ,NotOurs
    BIT IS_HEADER,[IX+MicrodriveChannel::RECORD_FLAG]
    JR NZ,NotOurs                       ; it's a header
    LD A,[IX+MicrodriveChannel::RECORD_FLAG]
    OR [IX+MicrodriveChannel::RECORD_LENGTH+1] ; bit 1 of the length's high byte is set for a full record
    AND 1 << LAST_RECORD
    RET Z                               ; not full and not the last one: there is no file
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_NAME
    ADD HL,DE
    LD BC,FILE_NAME_LENGTH
    CALL CompareNames
    JR NZ,NotOurs
    LD A,$FF                            ; with carry and zero clear
    OR A
    RET
    NotOurs:
    SCF
    RET
.endproc

;; The output of a Microdrive channel: puts a byte in the buffer, and writes it as a record when it's full.
;; In: A = the byte; DE = the address of the high byte of MicrodriveChannel::OWN_OUTPUT, from <HandleEntry>
;; Errors: Writing to a 'read' file, Microdrive full, Drive 'write' protected, Microdrive not present,
;; BREAK into program
;; Also: MWRCH (SPECMD)
.proc WriteMicrodrive
    LD IX,-(MicrodriveChannel::OWN_OUTPUT+1) & $FFFF
    ADD IX,DE
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR NZ,Store
    RST $20
    .byte Interface1Error::WRITING_READ_FILE
    Store:
    LD E,[IX+MicrodriveChannel::POSITION]
    LD D,[IX+MicrodriveChannel::POSITION+1]
    PUSH IX
    ADD IX,DE
    LD [IX+MicrodriveChannel::DATA],A
    POP IX
    INC DE
    LD [IX+MicrodriveChannel::POSITION],E
    LD [IX+MicrodriveChannel::POSITION+1],D
    BIT 1,D                             ; set in 512
    RET Z                               ; there is room for more
.endproc

;; Writes the buffer as the file's next record.
;; In: IX = the channel
;; Errors: Microdrive full, Drive 'write' protected, Microdrive not present, BREAK into program
.proc WriteBuffer
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
    .if VERSION = VERSION_2
    LD BC,13000                         ; so that the tape runs evenly
    CALL Wait
    .endif
    CALL WriteRecord
    XOR A
    CALL SetMotor
    RET
.endproc

;; Writes the buffer as the file's next record, with the motor on, and makes the buffer empty.
;; In: IX = the channel
;; Errors: Microdrive full, Drive 'write' protected, BREAK into program
.proc WriteRecord
    CALL FindFreeSector
    JR NZ,HasRoom
    CALL RemoveMicrodriveChannel        ; the file stays without its last record
    XOR A
    CALL SetMotor
    RST $20
    .byte Interface1Error::MICRODRIVE_FULL
    HasRoom:
    PUSH IX
    LD B,FILE_NAME_LENGTH
    CopyName:
    LD A,[IX+MicrodriveChannel::NAME]
    LD [IX+MicrodriveChannel::RECORD_NAME],A
    INC IX
    DJNZ CopyName
    POP IX
    LD C,[IX+MicrodriveChannel::POSITION]
    LD [IX+MicrodriveChannel::RECORD_LENGTH],C
    LD A,[IX+MicrodriveChannel::POSITION+1]
    LD [IX+MicrodriveChannel::RECORD_LENGTH+1],A
    LD A,[IX+MicrodriveChannel::RECORD]
    LD [IX+MicrodriveChannel::RECORD_NUMBER],A
    .if VERSION = VERSION_2
    RES IS_HEADER,[IX+MicrodriveChannel::RECORD_FLAG] ; it's a record, not a header
    .endif
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumDescriptor
    LD DE,MicrodriveChannel::DATA-MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumData
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_NAME ; <WriteToFreeSector> doesn't need it
    CALL WriteToFreeSector
    LD DE,0
    LD [IX+MicrodriveChannel::POSITION],E
    LD [IX+MicrodriveChannel::POSITION+1],D
    INC [IX+MicrodriveChannel::RECORD]
    RET
.endproc

;; Tells whether the drive's map has a free sector.
;; In: IX = the channel
;; Out: zero = there is none
.proc FindFreeSector
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    LD B,MAP_SIZE
    Next:
    LD A,[HL]
    CP $FF
    RET NZ
    INC HL
    DJNZ Next
    XOR A
    RET
.endproc

;; Writes the channel's record to the next sector that is free, and marks it as taken.
;; In: IX = the channel
;; Errors: Drive 'write' protected, BREAK into program
.proc WriteToFreeSector
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_PREAMBLE
    ADD HL,DE
    PUSH HL
    Next:
    CALL ReadHeader
    CALL TestSectorBit
    JR NZ,Next
    EX [SP],HL                          ; HL = the record, and the map's byte is on the stack
    PUSH BC
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Write
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Write:
    LD A,CONTROL_ERASE
    OUT [ControlPort],A
    LD BC,360                           ; the gap after the header
    CALL Wait
    CALL WriteBlock
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    POP BC
    POP HL
    LD A,B
    OR [HL]
    LD [HL],A
    RET

    ; Nothing comes here: it would close a channel whose address is in HL.
    PUSH HL
    POP IX
.endproc

;; Closes a file: writes what it still has as its last record, removes the channel and stops the motor.
;; In: IX = the channel
;; Errors: Microdrive full, Drive 'write' protected, Microdrive not present, BREAK into program
.proc CloseFile
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR Z,Remove
    SET LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    CALL WriteBuffer
    Remove:
    XOR A
    CALL SetMotor
    CALL RemoveMicrodriveChannel
    RET
.endproc

;; Has the Spectrum's ROM report the error whose code follows the call. Nothing calls it.
.proc ReportCodeStale
    POP HL
    LD A,[HL]
    LD [ErrorNumber],A
    RST $28
.endproc

;; Reads the next sector's header.
;; In: IX = the channel
;; Out: HL = MicrodriveChannel::HEADER_FLAG's address
;; Errors: BREAK into program
.proc ReadHeader
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::HEADER_FLAG
    ADD HL,DE
    CALL ReadShortBlock
    CALL SumDescriptor
    JR NZ,ReadHeader                    ; it's broken
    BIT IS_HEADER,[IX+MicrodriveChannel::HEADER_FLAG]
    JR Z,ReadHeader
    RET
.endproc

;; Finds the map's bit for the record's number, which <LoadFile> uses the map for.
;; In: IX = the channel
;; Out: HL = the byte; B = the bit; zero = it's 0
.proc TestRecordBit
    LD E,[IX+MicrodriveChannel::RECORD_NUMBER]
    JR TestSectorBit::InMap
.endproc

;; Finds the map's bit for the sector in the header.
;; In: IX = the channel
;; Out: HL = the byte; B = the bit; zero = it's 0, and the sector is free
.proc TestSectorBit
    LD E,[IX+MicrodriveChannel::SECTOR]
    InMap:
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
.endproc

;; Finds a bit in a map.
;; In: HL = the map; E = the bit's number
;; Out: HL = the byte; B = the bit; zero = it's 0
.proc FindBit
    XOR A
    LD D,A
    LD A,E
    AND 7
    SRL E
    SRL E
    SRL E
    ADD HL,DE
    LD B,A
    INC B                               ; the 1 goes in by the first step
    XOR A
    SCF
    Shift:
    RLA
    DJNZ Shift
    LD B,A
    AND [HL]
    RET
.endproc

;; Marks the sector in the header as free.
;; In: IX = the channel
.proc FreeSector
    CALL TestSectorBit
    LD A,B
    CPL
    AND [HL]
    LD [HL],A
    RET
.endproc

;; Finds the bit for the sector in the header in the map of sectors to erase, which <EraseFile> has in the buffer.
;; In: IX = the channel
;; Out: HL = the byte; B = the bit; zero = it's 0
.proc TestEraseBit
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD E,[IX+MicrodriveChannel::SECTOR]
    JR FindBit
.endproc

;; Counts a sector down.
;; Out: zero = there are no more to look at; BC = the count
.proc CountSector
    LD BC,[SectorCount]
    DEC BC
    LD [SectorCount],BC
    LD A,B
    OR C
    RET
.endproc

;; Compares a name with the channel's, which has spaces after it.
;; In: HL = the name; C = its length; IX = the channel
;; Out: zero = they are the same
.proc CompareNames
    PUSH IX
    LD B,FILE_NAME_LENGTH
    Next:
    LD A,[HL]
    CP [IX+MicrodriveChannel::NAME]
    JR NZ,Done
    INC HL
    INC IX
    DEC B
    DEC C
    JR NZ,Next
    LD A,B
    OR A
    JR Z,Done
    TestSpaces:
    LD A,[IX+MicrodriveChannel::NAME]
    CP ' '
    JR NZ,Done
    INC IX
    DJNZ TestSpaces
    Done:
    POP IX
    RET
.endproc

;; Makes the checksum of a header, or of a record's first bytes.
;; In: HL = the bytes, with the old checksum after them
;; Out: zero = the old one was right; the new one is in its place
;; Keeps: HL
.proc SumDescriptor
    LD BC,DESCRIPTOR_SIZE
    JR SumBytes
.endproc

;; Makes the checksum of a record's data.
;; In: HL = the bytes, with the old checksum after them
;; Out: zero = the old one was right; the new one is in its place
;; Keeps: HL
.proc SumData
    LD BC,RECORD_SIZE
.endproc

;; Makes a checksum: the sum with each carry added to it, and 0 for $FF.
;; In: HL = the bytes, with the old checksum after them; BC = their count
;; Out: zero = the old one was right; the new one is in its place
;; Keeps: HL
.proc SumBytes
    PUSH HL
    LD E,0
    Next:
    LD A,E
    ADD A,[HL]
    INC HL
    ADC A,1                             ; the carry, and 1 more
    JR Z,Store
    DEC A
    Store:
    LD E,A
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    LD A,E
    CP [HL]
    LD [HL],A
    POP HL
    RET
.endproc

;; Closes the streams of a channel that is gone, and moves those of the ones after it down.
;; In: HL = the channel's distance from <ChannelsStart> and 1; BC = its size
;; Keeps: BC, HL
.proc CloseStreams
    PUSH HL
    LD A,STREAMS
    LD HL,Streams+6
    Next:
    LD [ErrorPosition],HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    PUSH HL
    OR A
    SBC HL,DE
    JR NZ,Another
    LD DE,0                             ; it's this channel's
    JR Store
    Another:
    JR NC,GoOn                          ; it's before that channel
    EX DE,HL
    OR A
    SBC HL,BC
    EX DE,HL
    Store:
    LD HL,[ErrorPosition]
    LD [HL],E
    INC HL
    LD [HL],D
    GoOn:
    LD HL,[ErrorPosition]
    INC HL
    INC HL
    DEC A
    JR NZ,Next
    LD [ErrorPosition],A                ; a value of 0 here is as good as any
    POP HL
    RET
.endproc

;; Changes where the channels have their maps, once one is gone.
;; In: HL = where the map was
.proc MoveMaps
    LD BC,MAP_SIZE
    LD IX,[ChannelsStart]
    LD DE,STANDARD_CHANNELS_SIZE
    ADD IX,DE
    NextChannel:
    LD A,[IX+Channel::OUTPUT]
    CP CHANNELS_END
    RET Z
    PUSH HL
    LD A,[IX+Channel::LETTER]
    AND ~TEMPORARY & $FF
    CP 'M'
    JR NZ,GoOn
    LD E,[IX+MicrodriveChannel::MAP]
    LD D,[IX+MicrodriveChannel::MAP+1]
    SBC HL,DE
    JR NC,GoOn                          ; it's before the one that is gone
    EX DE,HL
    OR A
    SBC HL,BC
    LD [IX+MicrodriveChannel::MAP],L
    LD [IX+MicrodriveChannel::MAP+1],H
    GoOn:
    POP HL
    LD E,[IX+Channel::LENGTH]
    LD D,[IX+Channel::LENGTH+1]
    ADD IX,DE
    JR NextChannel
.endproc

;; The start of a <MicrodriveChannel>.
MicrodriveChannelStart:
    .word Entry08, Entry08
    .byte 'M' | TEMPORARY
    .word WriteMicrodrive, ReadMicrodrive
    .word MICRODRIVE_CHANNEL_SIZE
    .word 0                             ; the place in the buffer
    .byte 0                             ; the record
    .byte "          "
    .byte $FF                           ; open for writing, until a file is found
;; The end of <MicrodriveChannelStart>.
MicrodriveChannelEnd:

;; The 12 bytes before a header and a record. The interface looks for the two at the end.
Preamble:
    .res 10,0
    .byte $FF, $FF
