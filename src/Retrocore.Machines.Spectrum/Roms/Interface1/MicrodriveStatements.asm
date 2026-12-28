; retrocore: style=strict

;; OPEN #, FORMAT, CAT and ERASE of the Microdrives.

;; Opens a stream to a file: for reading if the cartridge has it, and otherwise for writing.
;; Errors: Reading a 'write' file, Drive 'write' protected, File not found, Wrong file type, Microdrive not present,
;; Out of memory, BREAK into program
.proc OpenMicrodrive
    LD A,[Stream]
    ADD A,A
    LD HL,Streams+6
    LD E,A
    LD D,0
    ADD HL,DE
    PUSH HL
    CALL OpenFile
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR Z,Opened
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Opened
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Opened:
    RES TEMPORARY_BIT,[IX+Channel::LETTER]
    XOR A
    CALL SetMotor
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR NZ,StoreStream
    BIT SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    JR Z,StoreStream                    ; it's a file of PRINT
    RST $20
    .byte Interface1Error::WRONG_FILE_TYPE
    StoreStream:
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Makes a channel for a file, and looks for the file: reads its first record if the cartridge has it. If not, it is for
;; writing, and the map has the sectors that are free.
;; In: Drive, NameLength, NameStart = the file
;; Out: IX = the channel; HL = its distance from <ChannelsStart> and 1; the motor is on
;; Errors: Microdrive not present, Reading a 'write' file, File not found, Out of memory, BREAK into program
.proc OpenFile
    CALL MakeMicrodriveChannel
    PUSH HL
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
    .if VERSION = VERSION_1
    LD BC,255                           ; how many sectors to look at
    LD [SectorCount],BC
    NextSector:
    CALL ReadSector
    .else
    LD BC,50                            ; the least count of sectors, with none seen
    LD [SectorCount],BC
    NextSector:
    CALL ReadSector
    PUSH AF
    LD A,[IX+MicrodriveChannel::SECTOR]
    ADD A,3                             ; the highest number, and a few more, is the count to look at
    LD HL,SectorCount
    CP [HL]
    JR C,HasCount
    LD [HL],A
    HasCount:
    POP AF
    .endif
    JR C,CountUp                        ; it's another file's, or broken
    JR Z,Free
    RES FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    LD A,[IX+MicrodriveChannel::RECORD_NUMBER]
    OR A
    JR NZ,FindFirst
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    CALL SumData
    JR Z,Done
    FindFirst:
    CALL FindRecord
    JR Done
    Free:
    CALL FreeSector
    CountUp:
    .if VERSION = VERSION_1
    CALL CountSector
    JR NZ,NextSector
    .else
    LD HL,SectorsSeen
    LD A,[HL]
    INC A
    LD [HL],A
    DEC HL
    CP [HL]
    JR C,NextSector
    .endif
    RES LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    RES SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    Done:
    POP HL
    RET
.endproc

;; Formats a cartridge: writes all sectors and reads them to see which are right.
;; In: Drive = the drive; NameLength, NameStart = the cartridge's name
;; Errors: Reading a 'write' file, Drive 'write' protected, Microdrive not present, Out of memory, BREAK into program
.proc FormatCartridge
    CALL MakeMicrodriveChannel
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL ShiftMotors
    LD BC,13000
    CALL Wait
    DI
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Enabled
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Enabled:
    LD A,CONTROL_ERASE
    OUT [ControlPort],A
    LD BC,255                           ; one more than the first sector's number
    LD [SectorCount],BC
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::CARTRIDGE
    ADD HL,DE
    EX DE,HL
    LD HL,(MicrodriveChannel::NAME-MicrodriveChannel::CARTRIDGE) & $FFFF
    ADD HL,DE
    LD BC,FILE_NAME_LENGTH
    LDIR
    XOR A
    LD [IX+MicrodriveChannel::RECORD_NAME],A ; a name that starts with 0 isn't a file's that CAT shows
    SET IS_HEADER,[IX+MicrodriveChannel::HEADER_FLAG]
    RES IS_HEADER,[IX+MicrodriveChannel::RECORD_FLAG]
    SET LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    PUSH IX
    .if VERSION = VERSION_1
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD B,0
    LD A,FORMAT_BYTE
    FillFirst:
    LD [HL],A
    INC HL
    DJNZ FillFirst
    FillSecond:
    LD [HL],A
    INC HL
    DJNZ FillSecond
    PUSH IX
    POP DE
    LD HL,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumDescriptor
    LD DE,MicrodriveChannel::DATA-MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumData
    .else
    POP DE
    LD HL,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumDescriptor
    .endif

    ; The numbers go from 254 down to 1. A tape has fewer sectors, and its first ones are written over again.
    NextSector:
    CALL CountSector
    JR Z,Written
    LD [IX+MicrodriveChannel::SECTOR],C
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::HEADER_FLAG
    ADD HL,DE
    CALL SumDescriptor
    LD DE,-PREAMBLE_SIZE & $FFFF
    ADD HL,DE
    CALL WriteHeader
    LD BC,434                           ; the gap after the header
    CALL Wait
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_PREAMBLE
    ADD HL,DE
    .if VERSION = VERSION_1
    CALL WriteBlock
    LD BC,831                           ; the gap after the record
    CALL Wait
    CALL TestBreak
    JR NextSector
    Written:
    .else
    CALL WriteFormattedRecord
    LD BC,256                           ; the gap after the record
    CALL Wait
    CALL TestBreak
    JR NextSector
    Written:
    LD BC,135
    CALL Wait
    .endif
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor                       ; waits for the speed again
    .if VERSION = VERSION_1
    LD BC,255                           ; how many sectors to look at
    LD [SectorCount],BC
    NextToTest:
    CALL ReadHeader
    .else

    ; All sectors are read once. Those that are right become free in the map.
    LD BC,50                            ; the least count of sectors, with none seen
    LD [SectorCount],BC
    NextToTest:
    CALL ReadHeader
    LD A,[IX+MicrodriveChannel::SECTOR]
    ADD A,3
    LD HL,SectorCount
    CP [HL]
    JR C,HasCount
    LD [HL],A
    .endif
    HasCount:
    CALL TestSectorBit
    JR Z,CountUp                        ; it has been read already
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    .if VERSION = VERSION_1
    CALL ReadRecordBlock
    CALL SumDescriptor
    JR NZ,CountUp
    LD DE,MicrodriveChannel::DATA-MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumData
    JR NZ,CountUp
    CALL FreeSector
    CountUp:
    CALL CountSector
    JR NZ,NextToTest
    .else
    CALL TestFormattedRecord
    JR NZ,CountUp
    CALL SumDescriptor
    JR NZ,CountUp
    CALL FreeSector
    CountUp:
    LD HL,SectorsSeen
    LD A,[HL]
    INC A
    LD [HL],A
    DEC HL
    CP [HL]
    JR C,NextToTest

    ; The sector after a bad one, whose number is lower by 1, isn't used either. But `OR C` clears the carry that
    ; `RRA` has from the byte above, so a sector after one whose number is a multiple of 8 stays free.
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    LD DE,MAP_SIZE-1
    ADD HL,DE
    LD B,MAP_SIZE
    SCF                                 ; there is no sector 256
    SpreadBad:
    LD A,[HL]
    LD C,A
    RRA                                 ; each bit gets the one above it in the byte
    OR C
    LD [HL],A
    DEC HL
    DJNZ SpreadBad
    .endif

    ; All free sectors get an empty record.
    CALL MakeEmptyRecord
    NextToWrite:
    CALL FindFreeSector
    JR NZ,Write
    XOR A
    CALL SetMotor
    CALL RemoveMicrodriveChannel
    RET
    Write:
    CALL WriteToFreeSector
    JR NextToWrite
.endproc

;; Prints a cartridge's name, the names of the first 50 files that come by, in alphabetical order, and the free
;; kilobytes. A file whose name starts with a 0 isn't shown.
;; In: Drive = the drive; Stream = where to print
;; Errors: Microdrive not present, Out of memory, BREAK into program
.proc PrintCatalog
    LD A,[Stream]
    CallMain MainRom::OpenChannel
    CALL MakeMicrodriveChannel
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
    .if VERSION = VERSION_1
    LD BC,255                           ; how many sectors to look at
    LD [SectorCount],BC
    NextSector:
    CALL ReadHeader
    .else
    LD BC,50                            ; the least count of sectors, with none seen
    LD [SectorCount],BC
    NextSector:
    CALL ReadHeader
    LD A,[IX+MicrodriveChannel::SECTOR]
    ADD A,3
    LD HL,SectorCount
    CP [HL]
    JR C,HasCount
    LD [HL],A
    .endif
    HasCount:
    CALL ReadDescriptor
    JR NZ,NextSector                    ; it's broken
    LD A,[IX+MicrodriveChannel::RECORD_FLAG]
    OR [IX+MicrodriveChannel::RECORD_LENGTH+1] ; bit 1 of the length's high byte is set for a full record
    AND 1 << LAST_RECORD
    JR NZ,HasFile
    CALL FreeSector                     ; not full and not the last one: there is no file
    JR CountUp
    HasFile:
    LD A,[IX+MicrodriveChannel::RECORD_NAME]
    OR A
    JR Z,CountUp                        ; it isn't shown

    ; The buffer has the names, sorted, and MicrodriveChannel::RECORD their count.
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD DE,FILE_NAME_LENGTH
    LD B,0
    LD C,[IX+MicrodriveChannel::RECORD]
    NextName:
    LD A,C
    OR A
    JR Z,StoreName                      ; it goes to the end
    PUSH HL
    PUSH IX
    PUSH BC
    LD B,FILE_NAME_LENGTH
    CompareName:
    LD A,[HL]
    CP [IX+MicrodriveChannel::RECORD_NAME]
    JR NZ,Compared
    INC HL
    INC IX
    DJNZ CompareName
    Compared:
    POP BC
    POP IX
    POP HL
    JR Z,CountUp                        ; the name is there
    JR NC,Insert                        ; it goes before that one
    ADD HL,DE
    DEC C
    JR NextName

    ; The C names from here on make place for it.
    Insert:
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH HL
    SLA C                               ; BC = 10 times the count
    LD H,B
    LD L,C
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    LD B,H
    LD C,L
    POP HL
    DEC HL
    ADD HL,BC
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    LDDR
    POP BC
    POP DE
    POP HL
    StoreName:
    PUSH IX
    LD B,FILE_NAME_LENGTH
    NextOfName:
    LD A,[IX+MicrodriveChannel::RECORD_NAME]
    LD [HL],A
    INC IX
    INC HL
    DJNZ NextOfName
    POP IX
    LD A,[IX+MicrodriveChannel::RECORD]
    INC A
    LD [IX+MicrodriveChannel::RECORD],A
    CP MAXIMUM_NAMES
    JR Z,Print
    CountUp:
    .if VERSION = VERSION_1
    CALL CountSector
    JP NZ,NextSector
    .else
    LD HL,SectorsSeen
    LD A,[HL]
    INC A
    LD [HL],A
    DEC HL
    CP [HL]
    JP C,NextSector
    .endif

    ; All of the tape has been seen, or 50 names.
    Print:
    PUSH IX
    XOR A
    CALL SetMotor
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::CARTRIDGE
    ADD HL,DE
    CALL PrintName
    LD A,Control::ENTER
    CALL PrintKeepingIx
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD B,[IX+MicrodriveChannel::RECORD]
    LD A,B
    OR A
    JR Z,PrintFree                      ; there are none
    PrintNames:
    CALL PrintName
    DJNZ PrintNames
    PrintFree:
    CALL CountFreeSectors
    LD A,E
    SRL A                               ; a sector is half a kilobyte
    CallMain MainRom::PushDigitPushA
    LD A,Control::ENTER
    CALL PrintKeepingIx
    CallMain MainRom::PrintNumber
    LD A,Control::ENTER
    CALL PrintKeepingIx
    POP IX
    CALL RemoveMicrodriveChannel
    RET
.endproc

;; Counts the free sectors in the drive's map.
;; In: IX = the channel
;; Out: E = the count
.proc CountFreeSectors
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    LD E,0
    LD C,MAP_SIZE
    NextByte:
    LD A,[HL]
    INC HL
    LD B,8
    NextBit:
    RRA
    JR C,Taken
    INC E
    Taken:
    DJNZ NextBit
    DEC C
    JR NZ,NextByte
    RET
.endproc

;; Prints a name of 10 characters, and goes to the next line.
;; In: HL = the name
;; Out: HL = the address after it
;; Keeps: BC
.proc PrintName
    PUSH BC
    LD B,FILE_NAME_LENGTH
    Next:
    LD A,[HL]
    CALL PrintKeepingIx
    INC HL
    DJNZ Next
    LD A,Control::ENTER
    CALL PrintKeepingIx
    PUSH HL
    CallMain MainRom::SetTemporaryColors ; the characters in it may have changed them
    POP HL
    POP BC
    RET
.endproc

;; Prints a character.
;; In: A = the character
;; Keeps: IX
.proc PrintKeepingIx
    PUSH IX
    CallMain MainRom::Restart10
    POP IX
    RET
.endproc

;; Erases a file: looks for all of its records, and writes an empty one over each.
;; In: Drive, NameLength, NameStart = the file
;; Errors: Reading a 'write' file, Drive 'write' protected, Microdrive not present, Out of memory, BREAK into program
.proc EraseFile
    CALL MakeMicrodriveChannel
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Enabled
    RST $20
    .byte Interface1Error::WRITE_PROTECTED

    ; The buffer has a map of the sectors to erase, and MicrodriveChannel::RECORD the count of the file's records.
    Enabled:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    PUSH HL
    POP DE
    INC DE
    LD BC,MAP_SIZE-1
    XOR A
    LD [HL],A
    LDIR
    LD A,$FF                            ; it isn't known yet
    LD [IX+MicrodriveChannel::RECORD],A
    LD BC,5 * 255
    LD [SectorCount],BC
    NextSector:
    CALL CountSector
    JR Z,Erase                          ; it hasn't found all of them, and erases what it has
    CALL ReadHeader
    CALL ReadDescriptor
    JR NZ,CountFound
    LD A,[IX+MicrodriveChannel::RECORD_FLAG]
    OR [IX+MicrodriveChannel::RECORD_LENGTH+1] ; bit 1 of the length's high byte is set for a full record
    AND 1 << LAST_RECORD
    JR NZ,HasFile
    CALL FreeSector
    JR CountFound
    HasFile:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_NAME
    ADD HL,DE
    LD BC,FILE_NAME_LENGTH
    CALL CompareNames
    JR NZ,CountFound                    ; it's another file's
    CALL TestEraseBit
    LD A,B
    OR [HL]
    LD [HL],A
    BIT LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    JR Z,CountFound
    LD A,[IX+MicrodriveChannel::RECORD_NUMBER] ; the last record's number says how many there are
    INC A
    LD [IX+MicrodriveChannel::RECORD],A
    CountFound:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD E,0
    LD C,MAP_SIZE
    NextByte:
    LD A,[HL]
    INC HL
    LD B,8
    NextBit:
    RRA
    JR NC,NotFound
    INC E
    NotFound:
    DJNZ NextBit
    DEC C
    JR NZ,NextByte
    LD A,[IX+MicrodriveChannel::RECORD]
    CP E
    JR NZ,NextSector
    Erase:
    CALL MakeEmptyRecord
    NextToErase:
    CALL ReadHeader
    CALL TestEraseBit
    JR Z,TestDone
    PUSH HL
    PUSH BC
    LD A,CONTROL_ERASE
    OUT [ControlPort],A
    LD BC,360                           ; the gap after the header
    CALL Wait
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_PREAMBLE
    ADD HL,DE
    CALL WriteBlock
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    CALL FreeSector
    POP BC
    POP HL
    LD A,B
    CPL
    AND [HL]
    LD [HL],A
    TestDone:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD B,MAP_SIZE
    TestNext:
    LD A,[HL]
    OR A
    JR NZ,NextToErase
    INC HL
    DJNZ TestNext
    XOR A
    CALL SetMotor
    CALL RemoveMicrodriveChannel
    RET
.endproc

;; Makes the channel's record one of no file.
;; In: IX = the channel
.proc MakeEmptyRecord
    XOR A
    LD [IX+MicrodriveChannel::RECORD_FLAG],A
    LD [IX+MicrodriveChannel::RECORD_LENGTH],A
    LD [IX+MicrodriveChannel::RECORD_LENGTH+1],A
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumDescriptor
    RET
.endproc

;; Reads the first bytes of the next record, without its data.
;; In: IX = the channel
;; Out: zero = it's right
;; Errors: BREAK into program
.proc ReadDescriptor
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL ReadShortBlock
    CALL SumDescriptor
    RET NZ
    BIT IS_HEADER,[IX+MicrodriveChannel::RECORD_FLAG] ; a header has this set
    RET
.endproc
