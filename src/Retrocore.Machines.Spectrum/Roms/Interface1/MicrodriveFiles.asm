; retrocore: style=strict

;; SAVE * to a cartridge, and LOAD *, VERIFY * and MERGE * from one.
;;
;; A program or a part of memory is a file whose first record starts with the 9 bytes from <FileType> to
;; <AutoStartLine>. <SAVED_FILE> tells it from a file that PRINT has made.

;; Saves a file, as often as <Copies> says.
;; In: FileType = the header, of <FILE_HEADER_SIZE> bytes
;; Errors: Reading a 'write' file, Writing to a 'read' file, Microdrive full, Drive 'write' protected,
;; File not found, Microdrive not present, Out of memory, BREAK into program
.proc SaveFile
    LD A,[Drive]
    CALL SetMotor
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Open
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Open:
    LD HL,[FileStart]
    LD [MovedStart],HL                  ; the channel may move what is saved
    CALL OpenFile
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR NZ,NextCopy                      ; it's a new file
    CALL CloseFile
    RST $20
    .byte Interface1Error::WRITING_READ_FILE
    NextCopy:
    SET SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    EX DE,HL
    LD HL,FileType
    LD BC,FILE_HEADER_SIZE
    LD [IX+MicrodriveChannel::POSITION],C
    LDIR
    PUSH DE

    ; H = the records that it needs, or one more if they are full.
    LD HL,FILE_HEADER_SIZE
    LD BC,[FileLength]
    ADD HL,BC
    SRL H
    INC H
    PUSH HL
    CALL CountFreeSectors
    POP HL
    LD A,E
    CP H
    JR NC,HasRoom
    RST $20
    .byte Interface1Error::MICRODRIVE_FULL
    HasRoom:
    POP DE
    LD HL,[MovedStart]
    LD BC,[FileLength]
    NextByte:
    LD A,B
    OR C
    JR Z,LastRecord
    LD A,[IX+MicrodriveChannel::POSITION+1]
    CP RECORD_SIZE >> 8
    JR NZ,Store
    PUSH HL
    PUSH BC
    CALL WriteRecord
    POP BC
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    EX DE,HL
    POP HL
    Store:
    LDI
    INC [IX+MicrodriveChannel::POSITION]
    JR NZ,NextByte
    INC [IX+MicrodriveChannel::POSITION+1]
    JR NextByte
    LastRecord:
    SET LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    CALL WriteRecord
    LD A,[Copies]
    DEC A
    JR Z,Done
    LD [Copies],A
    RES LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    LD A,0                              ; the first record again
    LD [IX+MicrodriveChannel::RECORD],A
    JR NextCopy
    Done:
    XOR A
    CALL SetMotor
    JP RemoveMicrodriveChannel
.endproc

;; Opens a file that SAVE has made, and gets its header.
;; Out: FileType = the header, of <FILE_HEADER_SIZE> bytes; IX = the channel
;; Errors: Reading a 'write' file, File not found, Wrong file type, Microdrive not present, Out of memory,
;; BREAK into program
.proc OpenSavedFile
    LD HL,[WantedStart]
    LD [MovedStart],HL                  ; the channel may move it
    CALL OpenFile
    BIT FOR_WRITING,[IX+MicrodriveChannel::FLAGS]
    JR Z,Found
    RST $20
    .byte Interface1Error::FILE_NOT_FOUND
    Found:
    BIT SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    JR NZ,IsSaved
    RST $20
    .byte Interface1Error::WRONG_FILE_TYPE
    IsSaved:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD DE,FileType
    LD BC,FILE_HEADER_SIZE
    LDIR
    RET
.endproc

;; Loads or compares a file's bytes. The records may come in any order: each one goes to its place, and the drive's map
;; has a bit for each that's there.
;; In: HL = the address; IX = the channel, with the first record
;; Errors: File not found, Verification has failed, BREAK into program
.proc LoadFile
    LD [FileStart],HL
    LD E,[IX+MicrodriveChannel::DATA+1] ; the length in the header
    LD D,[IX+MicrodriveChannel::DATA+2]
    LD HL,FILE_HEADER_SIZE-1
    ADD HL,DE
    SRL H
    INC H
    LD A,H
    LD [RecordsToLoad],A
    CALL PushMap
    LD DE,FILE_HEADER_SIZE
    LD L,[IX+MicrodriveChannel::RECORD_LENGTH]
    LD H,[IX+MicrodriveChannel::RECORD_LENGTH+1]
    OR A
    SBC HL,DE
    LD [IX+MicrodriveChannel::RECORD_LENGTH],L
    LD [IX+MicrodriveChannel::RECORD_LENGTH+1],H
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA+FILE_HEADER_SIZE
    ADD HL,DE
    LD DE,[FileStart]
    JR Take
    NextRecord:
    CALL ReadNewRecord
    LD A,[IX+MicrodriveChannel::RECORD_NUMBER]
    OR A
    JR Z,NextRecord                     ; the first one is there

    ; It starts at 512 times its number, less the header's 9 bytes.
    RLA
    DEC A
    LD D,A
    LD E,(-FILE_HEADER_SIZE) & $FF
    LD HL,[FileStart]
    ADD HL,DE
    EX DE,HL
    PUSH IX
    POP HL
    LD BC,MicrodriveChannel::DATA
    ADD HL,BC
    Take:
    EXX
    CALL TestRecordBit
    JR NZ,NextRecord                    ; it's there
    LD A,[HL]
    OR B
    LD [HL],A
    EXX
    CALL MoveRecord
    LD A,[RecordsToLoad]
    DEC A
    LD [RecordsToLoad],A
    JR NZ,NextRecord
    CALL PopMap
    RET
.endproc

;; Puts the drive's map on the stack, and clears it.
;; In: IX = the channel
.proc PushMap
    POP HL
    LD [SavedReturn],HL                 ; the return address
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    LD BC,(MAP_SIZE / 2) << 8           ; C = 0
    Next:
    LD E,[HL]
    LD [HL],C
    INC HL
    LD D,[HL]
    LD [HL],C
    INC HL
    PUSH DE
    DJNZ Next
    LD HL,[SavedReturn]
    JP [HL]
.endproc

;; Gets the drive's map from the stack.
;; In: IX = the channel
.proc PopMap
    POP HL
    LD [SavedReturn],HL                 ; the return address
    LD L,[IX+MicrodriveChannel::MAP]
    LD H,[IX+MicrodriveChannel::MAP+1]
    LD DE,MAP_SIZE-1
    ADD HL,DE
    LD B,MAP_SIZE/2
    Next:
    POP DE
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    DJNZ Next
    LD HL,[SavedReturn]
    JP [HL]
.endproc

;; Copies a record's data to memory, or compares them for VERIFY.
;; In: HL = the data; DE = the place; IX = the channel
;; Errors: Verification has failed
.proc MoveRecord
    LD C,[IX+MicrodriveChannel::RECORD_LENGTH]
    LD B,[IX+MicrodriveChannel::RECORD_LENGTH+1]
    LD A,[InterfaceFlags]
    BIT VERIFYING,A
    JR NZ,Compare
    LDIR
    RET
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,Differs
    INC HL
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,Compare
    RET
    Differs:
    RST $20
    .byte Interface1Error::VERIFICATION

    ; Nothing comes here: it would start the motor first.
    LD A,[IX+MicrodriveChannel::DRIVE]
    CALL SetMotor
.endproc

;; Reads a record of the file that isn't there yet.
;; In: IX = the channel
;; Errors: File not found, BREAK into program
.proc ReadNewRecord
    LD BC,5 * 255
    LD [SectorCount],BC
    Next:
    CALL ReadSector
    JR C,Another                        ; it's another file's, or broken
    JR Z,Another                        ; the sector is free
    CALL TestRecordBit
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

;; Changes the addresses of the names of the two sets of operands, when room has been made.
;; In: HL = where it is; BC = the count of bytes
;; Keeps: BC, HL
.proc MoveNames
    PUSH HL
    PUSH HL
    LD DE,[NameStart2]
    CALL MoveAddress
    LD [NameStart2],DE
    POP HL
    LD DE,[NameStart]
    CALL MoveAddress
    LD [NameStart],DE
    POP HL
    RET
.endproc

;; Changes an address when room has been made, if it is one that moves.
;; In: DE = the address; HL = where the room is; BC = the count of bytes
;; Out: DE = the address now
.proc MoveAddress
    SCF
    SBC HL,DE
    RET NC                              ; it's before the room
    LD HL,[CalculatorTop]
    SBC HL,DE
    RET C                               ; it's after all that moves
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    RET
.endproc
