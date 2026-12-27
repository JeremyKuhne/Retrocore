; retrocore: style=strict

;; A file's header, its first 128 bytes: the file's length and what BASIC keeps there.

;; How a header starts: the name, the end of a text, and the issue of +3DOS.
HeaderStart:
    .byte "PLUS3DOS",SOFT_END,DOS_ISSUE

;; Writes a file's header with its length, if it has one. The place in the file stays.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc WriteHeader
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT HAS_HEADER,[HL]
    SCF
    RET Z
    CALL ReadPosition
    PUSH HL
    PUSH DE
    CALL WriteHeaderData
    POP DE
    POP HL
    PUSH AF
    CALL MovePosition
    POP AF
    RET
.endproc

;; Writes what changes in a header: the length, BASIC's bytes, and the sum.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc WriteHeaderData
    LD HL,HEADER_LENGTH_PLACE
    LD E,H
    CALL MovePosition
    LD HL,FileBlock::END
    ADD HL,BC
    LD E,3
    CALL WriteBytesHere
    RET NC
    XOR A
    CALL WriteNextByte
    RET NC
    LD HL,FileBlock::HEADER
    ADD HL,BC
    LD E,8
    CALL WriteBytesHere
    RET NC
    JP WriteHeaderSum
.endproc

;; Writes some bytes of page 7 to a file.
;; In: BC = the <FileBlock>, HL = the bytes, E = how many
;; Out: carry = set if it worked, with HL = the place after them; or else A = the error
;; Keeps: BC, IX
.proc WriteBytesHere
    LD A,[HL]
    INC HL
    CALL WriteNextByte
    RET NC
    DEC E
    JR NZ,WriteBytesHere
    RET
.endproc

;; Writes a new header, with 0 for its data.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc MakeHeader
    LD E,HEADER_START_SIZE
    LD HL,HeaderStart
    CALL WriteBytesHere
    RET NC
    LD A,HEADER_VERSION                 ; the version
    CALL WriteNextByte
    RET NC
    LD E,RECORD_SIZE-HEADER_START_SIZE-2
    Clear:
    XOR A
    CALL WriteNextByte
    RET NC
    DEC E
    JR NZ,Clear
    CALL WriteHeaderSum
    RET NC
    HasHeader:
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET HAS_HEADER,[HL]
    SCF
    RET
.endproc

;; Reads a file's header, if it has one. If not, the file's end comes from the directory.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc ReadHeader
    CALL TestHeaderSum
    JR NC,TestShort
    JR NZ,NoHeader                      ; the sum is wrong
    LD E,HEADER_START_SIZE
    LD HL,HeaderStart
    NextByte:
    CALL ReadNextByte
    JR NC,TestShort
    CP [HL]
    INC HL
    JR NZ,NoHeader
    DEC E
    JR NZ,NextByte
    CALL ReadNextByte
    JR NC,TestShort
    CP HEADER_VERSION+1                 ; a header of a later version doesn't count
    JR NC,NoHeader
    LD HL,FileBlock::END
    ADD HL,BC
    LD E,3
    NextLengthByte:
    CALL ReadNextByte
    RET NC
    LD [HL],A
    INC HL
    DEC E
    JR NZ,NextLengthByte
    CALL ReadNextByte                   ; the length's highest byte is always 0
    RET NC
    LD HL,FileBlock::HEADER
    ADD HL,BC
    LD E,8
    NextDataByte:
    CALL ReadNextByte
    RET NC
    LD [HL],A
    INC HL
    DEC E
    JR NZ,NextDataByte
    LD HL,RECORD_SIZE
    LD E,H
    CALL MovePosition
    JR MakeHeader::HasHeader
    TestShort:
    CP DosError::END_OF_FILE            ; too short for a header
    SCF
    CCF
    RET NZ
    NoHeader:
    LD HL,0
    LD E,L
    CALL MovePosition
.endproc

;; Works out a file's end from its entries in the directory: the end of its last record.
;;
;; The low byte of <HighestRecord> isn't cleared, though, but the highest one twice. So a file of fewer than 256
;; records can get too great a length: the low byte of the number from before counts as records.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked, with <FileBlock::END> = the end; or else A = the error
;; Errors: <DosError::FILE_TOO_BIG>, or a disk's error
.proc FindFileEnd
    LD HL,0
    LD [HighestRecord+1],HL
    XOR A
    LD [HighestRecord+2],A
    LD HL,NoteFileEnd
    CALL ScanDirectory
    RET NC

    ; The record's number times 128.
    LD DE,[HighestRecord+1]
    LD HL,[HighestRecord-1]
    LD L,0
    SRL D
    RR E
    RR H
    RR L
    LD A,D
    OR A
    LD A,DosError::FILE_TOO_BIG
    RET NZ
    PUSH HL
    LD HL,FileBlock::END+2
    ADD HL,BC
    LD [HL],E
    POP DE
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    SCF
    RET
.endproc

;; Notes the end of an entry's records if it is the highest, for <ScanDirectory>.
;; In: BC = the <FileBlock>, HL = the entry
;; Out: carry = set, zero = clear, to go on
.proc NoteFileEnd
    CALL IsSameFile
    RET NZ
    PUSH BC
    LD B,H
    LD C,L
    CALL GetEntryEnd                    ; A and HL = the record after the entry's last one
    LD B,A
    EX DE,HL
    LD HL,[HighestRecord]
    OR A
    SBC HL,DE
    LD A,[HighestRecord+2]
    SBC A,B
    JR NC,Skip
    LD [HighestRecord],DE
    LD A,B
    LD [HighestRecord+2],A
    Skip:
    POP BC
    SCF
    SBC A,A
    RET
.endproc

;; Gives where a file's header has what BASIC keeps in it.
;; In: B = the file's number
;; Out: carry = set if it worked, with IX = the 8 bytes in page 7, and zero = set if the file has no header; or else A =
;; the error
.proc GetHeader
    CALL GetOpenFile
    RET NC
    LD IX,FileBlock::HEADER
    ADD IX,BC
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT HAS_HEADER,[HL]
    SCF
    RET
.endproc
