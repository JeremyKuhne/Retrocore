; retrocore: style=strict

;; The +3's statement FORMAT, for a disk, the printer, and the RS232 port's speed.

;; The statement FORMAT: makes a disk ready for +3DOS, sets the printer with LPRINT, or the port's speed with LINE.
;;
;; A disk that has the +3's own format already is made again only if the user wants it, and one with another format
;; that +3DOS knows without a question. One with a format that it doesn't know gives an error. Every track gets nine
;; sectors of 512 bytes, with the numbers 1 to 9.
;; Errors: Nonsense in BASIC, Integer out of range, Invalid drive, Invalid baud rate, Drive B: is not present, +2A does
;; not support format, or an error of +3DOS
.proc DiskFormatStatement
    CallBasic Basic48::Restart18
    CP Token::LPRINT
    JP Z,FormatPrinterStatement
    CP Token::LINE
    JR NZ,Disk
    CallBasic Basic48::Restart20
    JP FormatStatement::GetRate
    Disk:
    CallBasic Basic48::GetString
    CALL EndOfStatement
    CallBasic Basic48::PopFive          ; DE = the name, and BC = its length
    LD A,C
    DEC A
    DEC A
    OR B
    JR Z,TwoLong
    BadDrive:
    CALL RaiseError
    .byte DiskError::BAD_DRIVE
    TwoLong:
    INC DE
    LD A,[DE]
    DEC DE
    CP ':'
    JR Z,HasColon
    CALL RaiseError
    .byte DiskError::BAD_DRIVE
    HasColon:
    LD A,[DE]
    AND $DF
    CP 'A'
    JR Z,GoodLetter
    CP 'B'
    JR Z,GoodLetter
    CALL RaiseError
    .byte DiskError::BAD_DRIVE
    GoodLetter:
    CALL UseEditorStack
    SUB 'A'                             ; the unit: 0 for A and 1 for B
    PUSH AF
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    JR NZ,IsPlus3
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::NO_FORMAT
    IsPlus3:
    POP AF
    OR A
    JR Z,HaveDrive
    PUSH AF
    LD HL,MachineFlags
    BIT HAS_DRIVE_B,[HL]
    JR NZ,HaveUnit
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::NO_DRIVE_B
    HaveUnit:
    POP AF

    ; Has the disk a format?
    HaveDrive:
    PUSH AF
    LD C,A
    PUSH BC
    ADD A,'A'
    CALL UseDosStack
    CallDos Dos::GetDriveBlock
    CALL LeaveDosStack
    JR C,HaveBlock
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    HaveBlock:
    POP BC                              ; C = the unit
    CALL UseDosStack
    CallDos Dos::LogIn
    CALL LeaveDosStack
    JR NC,NotKnown
    OR A
    JR NZ,Format                        ; another format than the +3's own: it goes
    CALL AskAboutFormat
    JR NZ,Format                        ; the user wants it
    CALL UseBasicStack
    RET
    NotKnown:
    CP DOS_NO_ADDRESS_MARK              ; a new disk
    JR Z,Format
    CP DOS_UNSUITABLE
    JR Z,Format
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS

    ; The disk gets a new one, the +3's own.
    Format:
    POP AF
    PUSH AF
    ADD A,'A'
    CALL UseDosStack
    CallDos Dos::GetDriveBlock
    CALL LeaveDosStack
    JR C,HaveNewBlock
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    HaveNewBlock:
    XOR A                               ; the +3's own format
    CALL UseDosStack
    CallDos Dos::SelectFormat
    CALL LeaveDosStack
    JR C,FormatTracks
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    FormatTracks:
    POP AF
    LD C,A                              ; C = the unit
    XOR A                               ; the first track
    NextTrack:
    LD D,A                              ; D = the track
    CALL MakeIdentifiers
    LD E,$E5                            ; what the sectors get
    LD B,7                              ; the page at $C000
    LD HL,DiskBuffer
    PUSH AF
    CALL UseDosStack
    CallDos Dos::FormatTrack
    CALL LeaveDosStack
    JR C,TrackDone
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    TrackDone:
    POP AF
    INC A
    CP 40
    JR NZ,NextTrack
    CALL UseBasicStack
    RET
.endproc

;; Makes the identifiers of a track's nine sectors in <DiskBuffer>, from the last one back.
;; In: D = the track
;; Keeps: C, DE
.proc MakeIdentifiers
    LD B,9
    LD HL,DiskBuffer+9*4-1
    NextSector:
    LD [HL],2                           ; the size: 512 bytes
    DEC HL
    LD [HL],B                           ; the sector's number
    DEC HL
    LD [HL],0                           ; the head
    DEC HL
    LD [HL],D
    DEC HL
    DJNZ NextSector
    RET
.endproc

;; Asks whether a disk that has a format is to lose it.
;; Out: zero = set if not; HL = the 0 at the text's end
.proc AskAboutFormat
    LD HL,AlreadyFormattedText
    NextCharacter:
    LD A,[HL]
    OR A
    JR Z,WaitForKey
    CallBasic Basic48::Restart10
    INC HL
    JR NextCharacter
    WaitForKey:
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    TestKey:
    BIT NEW_KEY,[IY+Flags-ErrorNumber]
    JR Z,TestKey
    LD A,[LastKey]
    AND ~(1<<CASE_BIT) & $FF
    CP 'A'
    PUSH AF
    PUSH HL
    CallBasic Basic48::ClearLowerScreen
    POP HL
    POP AF
    RET
.endproc

;; What <AskAboutFormat> asks, with a 0 after it.
AlreadyFormattedText:
    .byte "Disk is already formatted.",Control::ENTER
    .byte "A to abandon, other key continue",0

;; FORMAT LPRINT: tells where the printer is, and what goes to it, with one or two strings. `R` is for the RS232 port
;; and `C` for the parallel one; `E` has the words of tokens printed, and `U` sends every byte as it is.
;;
;; With two strings the second one is only for `E` or `U`.
;; Errors: Invalid drive
.proc FormatPrinterStatement
    CallBasic Basic48::Restart20
    CallBasic Basic48::GetString
    CallBasic Basic48::Restart18
    CP ';'
    CALL NZ,EndOfStatement              ; without another string
    JR NZ,FirstString
    CallBasic Basic48::Restart20
    CallBasic Basic48::GetString
    CALL EndOfStatement
    CallBasic Basic48::PopFive
    LD A,C                              ; the second string
    DEC A
    OR B
    JR Z,SecondLetter
    JP DiskFormatStatement::BadDrive
    SecondLetter:
    LD A,[DE]
    AND $DF
    LD HL,MachineFlags
    CP 'E'
    JR NZ,NotExpanded
    SET PRINT_WORDS,[HL]
    JR FirstString
    NotExpanded:
    CP 'U'
    JP NZ,DiskFormatStatement::BadDrive
    RES PRINT_WORDS,[HL]
    FirstString:
    CallBasic Basic48::PopFive
    LD A,C
    DEC A
    OR B
    JR Z,FirstLetter
    JP DiskFormatStatement::BadDrive
    FirstLetter:
    LD A,[DE]
    AND $DF
    LD HL,MachineFlags
    CP 'R'
    JR NZ,NotSerial
    SET PRINT_SERIAL,[HL]
    RET
    NotSerial:
    CP 'C'
    JR NZ,NotParallel
    RES PRINT_SERIAL,[HL]
    RET
    NotParallel:
    CP 'E'
    JR NZ,NotExpanded2
    SET PRINT_WORDS,[HL]
    RET
    NotExpanded2:
    CP 'U'
    JP NZ,DiskFormatStatement::BadDrive
    RES PRINT_WORDS,[HL]
    RET
.endproc
