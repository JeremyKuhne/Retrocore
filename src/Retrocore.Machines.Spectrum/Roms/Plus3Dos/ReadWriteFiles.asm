; retrocore: style=strict

;; Reading and writing files: bytes, and whole records where the place in the file is the start of one.

;; Reads bytes from a file.
;; In: B = the file's number, C = the page at $C000 for the bytes, DE = how many, with 0 for 65536, HL = where they go
;; Out: carry = set if it worked; or else A = the error, DE = how many are left
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
.proc ReadFile
    LD A,C
    LD [DataPage],A
    LD [DataAddress],HL
    CALL GetFileToRead
    RET NC
    ADD HL,DE                           ; the address after the last one
    PUSH HL
    CALL ReadUpToEnd
    POP HL
    RET C
    PUSH AF
    LD DE,[DataAddress]
    OR A
    SBC HL,DE
    EX DE,HL
    POP AF
    RET
.endproc

;; Reads bytes, but only up to the file's end.
;; In: BC = the <FileBlock>, DE = how many, <DataPage> and <DataAddress> = where they go
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::END_OF_FILE>, or a disk's error
.proc ReadUpToEnd
    PUSH BC
    PUSH DE

    ; A and HL = the bytes up to the end, less 1.
    LD HL,FileBlock::END
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,E
    SCF
    SBC A,[HL]
    LD E,A
    INC HL
    LD A,D
    SBC A,[HL]
    LD D,A
    INC HL
    LD A,B
    SBC A,[HL]
    EX DE,HL
    POP DE
    POP BC
    JR C,AtEnd                          ; there are none
    DEC DE
    SBC HL,DE
    ADD HL,DE
    SBC A,0
    JR NC,ReadBytes                     ; there are enough
    EX DE,HL                            ; only those that there are
    CALL ReadBytes
    RET NC
    AtEnd:
    LD A,DosError::END_OF_FILE
    OR A
    RET
.endproc

;; Reads bytes.
;; In: BC = the <FileBlock>, DE = how many, less 1, <DataPage> and <DataAddress> = where they go
;; Out: carry = set if it worked; or else A = the error
.proc ReadBytes
    LD HL,FileBlock::POSITION
    ADD HL,BC
    LD A,[HL]
    AND RECORD_SIZE-1
    JR Z,NextRecord
    CALL ReadToData
    RET NC
    RET Z
    JR ReadBytes
    NextRecord:
    LD HL,-(RECORD_SIZE-1) & $FFFF
    ADD HL,DE
    JR NC,NextByte
    CALL ReadRecordToData
    RET NC
    RET Z
    JR NextRecord
    NextByte:
    CALL ReadToData
    RET NC
    RET Z
    JR NextByte
.endproc

;; Reads a byte to <DataAddress>.
;; In: BC = the <FileBlock>, DE = how many are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = one less; or else A = the error
;; Keeps: BC
.proc ReadToData
    CALL ReadNextByte
    RET NC
    PUSH DE
    LD E,A
    LD A,[DataPage]
    LD HL,[DataAddress]
    CALL SelectPage
    LD [HL],E
    CALL SelectPage
    INC HL
    LD [DataAddress],HL
    POP DE
    LD A,D
    OR E
    DEC DE
    SCF
    RET
.endproc

;; Reads a record to <DataAddress>.
;; In: BC = the <FileBlock>, DE = how many bytes are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = 128 less; or else A = the error
;; Keeps: BC
.proc ReadRecordToData
    PUSH DE
    CALL GetRecordToRead
    POP DE
    RET NC
    PUSH DE
    CALL AdvanceRecord
    LD HL,FileBlock::ADDRESS
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH BC
    LD C,[HL]
    LD A,[DataPage]
    LD B,A
    LD HL,[DataAddress]
    EX DE,HL
    LD IX,RECORD_SIZE
    CALL CopyBetweenPages
    POP BC
    LD [DataAddress],DE
    POP DE
    LD HL,-(RECORD_SIZE-1) & $FFFF
    ADD HL,DE
    EX DE,HL
    LD A,D
    OR E
    DEC DE
    SCF
    RET
.endproc

;; Reads a byte from a file.
;; In: B = the file's number
;; Out: carry = set if it worked, with C = the byte, zero = set for <SOFT_END>; or else A = the error
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
.proc ReadByte
    CALL GetFileToRead
    RET NC
    LD HL,FileBlock::POSITION
    ADD HL,BC
    EX DE,HL
    LD HL,FileBlock::END
    ADD HL,BC
    PUSH BC
    LD B,3
    OR A
    Compare:
    LD A,[DE]
    SBC A,[HL]
    INC DE
    INC HL
    DJNZ Compare
    POP BC
    LD A,DosError::END_OF_FILE
    CALL C,ReadNextByte
    RET NC
    LD C,A
    CP SOFT_END
    SCF
    RET
.endproc

;; Reads a byte, and goes on in the file.
;; In: BC = the <FileBlock>
;; Out: carry = set if it worked, with A = the byte; or else A = the error
;; Keeps: BC, DE, HL
.proc ReadNextByte
    PUSH HL
    PUSH DE
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT RECORD_IS_THERE,[HL]
    JR NZ,HaveRecord
    CALL GetRecordToRead
    JR NC,Done
    HaveRecord:
    LD HL,FileBlock::POSITION
    ADD HL,BC
    LD A,[HL]
    AND RECORD_SIZE-1
    LD HL,FileBlock::ADDRESS
    ADD HL,BC
    ADD A,[HL]
    LD E,A
    INC HL
    ADC A,[HL]
    SUB E
    LD D,A
    INC HL
    LD A,[HL]
    EX DE,HL
    CALL SelectPage
    LD D,[HL]
    CALL SelectPage
    PUSH DE
    CALL AdvanceByte
    POP AF                              ; A = the byte
    SCF
    Done:
    POP DE
    POP HL
    RET
.endproc

;; Writes bytes to a file.
;; In: B = the file's number, C = the page at $C000 for the bytes, DE = how many, with 0 for 65536, HL = where they are
;; Out: carry = set if it worked; or else A = the error, DE = how many are left
;; Errors: <DosError::DISK_FULL>, <DosError::DIRECTORY_FULL>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>,
;; <DosError::END_OF_FILE> after the end of a drive that is open as one file, <DosError::NOT_OPEN>,
;; <DosError::BAD_PARAMETER>, or a disk's error
.proc WriteFile
    LD A,C
    LD [DataPage],A
    LD [DataAddress],HL
    CALL GetFileToWrite
    RET NC
    ADD HL,DE                           ; the address after the last one
    PUSH HL
    CALL WriteBytes
    CALL ExtendEnd
    POP HL
    RET C
    PUSH AF
    LD DE,[DataAddress]
    OR A
    SBC HL,DE
    EX DE,HL
    POP AF
    RET
.endproc

;; Writes bytes.
;; In: BC = the <FileBlock>, DE = how many, <DataPage> and <DataAddress> = where they are
;; Out: carry = set if it worked; or else A = the error
.proc WriteBytes
    DEC DE
    NextStart:
    LD HL,FileBlock::POSITION
    ADD HL,BC
    LD A,[HL]
    AND RECORD_SIZE-1
    JR Z,NextRecord
    CALL WriteFromData
    RET NC
    RET Z
    JR NextStart
    NextRecord:
    LD HL,-(RECORD_SIZE-1) & $FFFF
    ADD HL,DE
    JR NC,NextByte
    CALL WriteRecordFromData
    RET NC
    RET Z
    JR NextRecord
    NextByte:
    CALL WriteFromData
    RET NC
    RET Z
    JR NextByte
.endproc

;; Writes a byte from <DataAddress>.
;; In: BC = the <FileBlock>, DE = how many are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = one less; or else A = the error
;; Keeps: BC
.proc WriteFromData
    LD A,[DataPage]
    LD HL,[DataAddress]
    CALL SelectPage
    LD L,[HL]
    CALL SelectPage
    LD A,L
    CALL WriteNextByte
    RET NC
    LD HL,[DataAddress]
    INC HL
    LD [DataAddress],HL
    LD A,D
    OR E
    DEC DE
    SCF
    RET
.endproc

;; Writes a record from <DataAddress>.
;; In: BC = the <FileBlock>, DE = how many bytes are left, less 1
;; Out: carry = set if it worked, with zero = set after the last one, DE = 128 less; or else A = the error
;; Keeps: BC
.proc WriteRecordFromData
    PUSH DE
    CALL GetRecordToWrite
    POP DE
    RET NC
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET SECTOR_CHANGED,[HL]
    PUSH DE
    CALL AdvanceRecord
    LD HL,FileBlock::ADDRESS
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH BC
    LD B,[HL]
    LD A,[DataPage]
    LD C,A
    LD HL,[DataAddress]
    LD IX,RECORD_SIZE
    CALL CopyBetweenPages
    POP BC
    LD [DataAddress],HL
    POP DE
    LD HL,-(RECORD_SIZE-1) & $FFFF
    ADD HL,DE
    EX DE,HL
    LD A,D
    OR E
    DEC DE
    SCF
    RET
.endproc

;; Writes a byte to a file.
;; In: B = the file's number, C = the byte
;; Out: carry = set if it worked; or else A = the error
.proc WriteByte
    LD E,C
    CALL GetFileToWrite
    RET NC
    LD A,E
    CALL WriteNextByte
    CALL C,ExtendEnd
    RET
.endproc

;; Writes a byte, and goes on in the file.
;; In: A = the byte, BC = the <FileBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL
.proc WriteNextByte
    PUSH HL
    PUSH DE
    LD E,A
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT RECORD_IS_THERE,[HL]
    JR NZ,HaveRecord
    PUSH HL
    PUSH DE
    CALL GetRecordToWrite
    POP DE
    POP HL
    JR NC,Done
    HaveRecord:
    SET SECTOR_CHANGED,[HL]
    LD HL,FileBlock::POSITION
    ADD HL,BC
    LD A,[HL]
    AND RECORD_SIZE-1
    LD HL,FileBlock::ADDRESS
    ADD HL,BC
    PUSH DE
    ADD A,[HL]
    LD E,A
    INC HL
    ADC A,[HL]
    SUB E
    LD D,A
    INC HL
    LD A,[HL]
    EX DE,HL
    POP DE
    CALL SelectPage
    LD [HL],E
    CALL SelectPage
    CALL AdvanceByte
    Done:
    POP DE
    POP HL
    RET
.endproc

;; Tests a header's sum.
;; In: BC = the <FileBlock>
;; Out: carry = set if the header could be read, with zero = set if the sum is right; or else A = the error
.proc TestHeaderSum
    CALL SumHeader
    RET NC
    LD A,D
    CP E
    SCF
    RET
.endproc

;; Writes a header's sum, and goes to the byte after the header.
;; In: BC = the <FileBlock>
;; Out: carry = set if it worked; or else A = the error
.proc WriteHeaderSum
    CALL SumHeader
    RET NC
    CALL SelectPage
    LD [HL],E
    CALL SelectPage
    CALL AdvanceRecord
    JP ExtendEnd
.endproc

;; Adds up a header.
;; In: BC = the <FileBlock>
;; Out: carry = set if it could be read, with E = the sum of its first 127 bytes, D = its last one, A = the page, HL =
;; that one's address; or else A = the error
;; Keeps: BC
.proc SumHeader
    LD HL,0
    LD E,H
    CALL MovePosition
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT RECORD_IS_THERE,[HL]
    JR NZ,HaveRecord
    CALL GetRecordToRead
    RET NC
    HaveRecord:
    LD HL,FileBlock::ADDRESS
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    EX DE,HL
    PUSH AF
    CALL SelectPage
    PUSH AF
    XOR A
    LD E,RECORD_SIZE-1
    Next:
    ADD A,[HL]
    INC HL
    DEC E
    JR NZ,Next
    LD E,A
    LD D,[HL]
    POP AF
    CALL SelectPage
    POP AF
    SCF
    RET
.endproc
