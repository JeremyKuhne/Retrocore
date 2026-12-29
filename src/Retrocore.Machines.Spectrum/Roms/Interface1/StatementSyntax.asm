; retrocore: style=strict

;; The syntax of the statements CAT, FORMAT, OPEN #, ERASE, MOVE, CLS # and CLEAR #, and what they are made of. The same
;; code goes over a statement when its line is entered and when it runs; <EndStatement> goes on only when it runs.

;; The statement CAT: `CAT 1` or `CAT #4;1`.
.proc CatStatement
    LD HL,Stream
    LD [HL],SCREEN_STREAM
    CallMain MainRom::Restart20
    CP Control::ENTER
    JR Z,NoDrive
    CP ':'
    NoDrive:
    JP Z,MissingDrive
    CP '#'
    JR NZ,GetDrive
    CALL GetStreamNumber
    CALL TestSeparator
    JR NZ,ReportNonsense
    CallMain MainRom::Restart20
    GetDrive:
    CALL GetNumber
    CALL EndStatement
    CALL TestDrive
    JP RunCat
.endproc

;; Reports `Nonsense in BASIC`.
.proc ReportNonsense
    RST $20
    .byte Interface1Error::NONSENSE
.endproc

;; The statement FORMAT: `FORMAT "m";1;"name"`, `FORMAT "t";9600`, `FORMAT "b";9600` or `FORMAT "n";3`.
.proc FormatStatement
    CALL GetDevice
    CALL TestSeparator
    JR NZ,End
    CALL GetName
    End:
    CALL EndStatement
    LD A,[Device]
    CP 'T'
    JR Z,Serial
    CP 'B'
    JR NZ,NotSerial
    Serial:
    CALL TestBaudRate
    JP SetBaudRate
    NotSerial:
    CP 'N'
    JR NZ,Microdrive

    ; The network: this computer's own station.
    CALL TestStation
    LD A,[Drive]
    AND A
    JP Z,InvalidStation                 ; 0 is for messages to all of them
    LD [OwnStation],A
    JP FinishStatement
    Microdrive:
    CALL TestMicrodriveFile
    JP RunFormat
.endproc

;; The statement OPEN #: `OPEN #4;"m";1;"name"`, `OPEN #4;"t"`, `OPEN #4;"b"` or `OPEN #4;"n";3`.
.proc OpenStatement
    CALL GetStreamNumber
    CALL TestSeparator
    JR NZ,ReportNonsense
    CALL GetDevice
    CALL TestSeparator
    TestName:
    JR NZ,End
    CALL GetName
    End:
    CALL EndStatement
    LD A,[Stream]
    CallMain MainRom::GetStreamGet
    LD HL,17                            ; K, S, R and P are before this, at 1, 6, 11 and 16
    AND A
    SBC HL,BC
    JR C,AlreadyOpen                    ; it has a channel already
    LD A,[Device]
    CP 'T'
    JR Z,Serial
    CP 'B'
    JR NZ,NotSerial
    Serial:
    JP OpenSerial
    NotSerial:
    CP 'N'
    JR NZ,Microdrive
    CALL TestStation
    JP OpenNetwork
    Microdrive:
    CALL TestMicrodriveFile
    JP RunOpen
    AlreadyOpen:
    RST $20
    .byte Interface1Error::STREAM_OPEN
.endproc

;; The statement ERASE: `ERASE "m";1;"name"`.
.proc EraseStatement
    CALL GetDeviceAndName
    CALL EndStatement
    CALL TestMicrodriveFile
    JP RunErase
.endproc

;; The statement MOVE: `MOVE "m";1;"name" TO #2`, between any two channels or streams.
.proc MoveStatement
    CALL GetMoveOperand
    CALL SwapOperands                   ; the source's operands are in the second set for now
    CallMain MainRom::Restart18
    CP Token::TO
    JR NZ,ClearStatement::TestNonsense
    CALL GetMoveOperand
    CALL SwapOperands                   ; the source is in the first set again, and the destination in the second
    CallMain MainRom::Restart18
    CALL EndStatement
    JP RunMove
.endproc

;; The statement CLS #: clears the screen, with black on white and nothing else.
.proc ClsStatement
    CallMain MainRom::Restart20
    CP '#'
    JR NZ,ClearStatement::TestNonsense
    CallMain MainRom::Restart20
    CALL EndStatement
    LD HL,WHITE << 3                    ; white paper, black ink
    LD [PermanentColors],HL
    LD [TemporaryColors],HL
    LD [IY+BorderColor-ErrorNumber],L
    LD [IY+PrintFlags-ErrorNumber],H
    LD A,WHITE
    OUT [UlaPort],A
    CallMain MainRom::ClearScreen
    JP FinishStatement
.endproc

;; The statement CLEAR #: closes all the streams from 0 to 15, and drops what they have not sent.
;; See: <CloseStream>
.proc ClearStatement
    CallMain MainRom::Restart20
    CP '#'
    ;; Reports `Nonsense in BASIC` if zero is clear.
    TestNonsense:
    JP NZ,ReportNonsense
    CallMain MainRom::Restart20
    CALL EndStatement
    XOR A
    NextStream:
    PUSH AF
    SET DISCARD,[IY+InterfaceFlags-ErrorNumber]
    CALL CloseStream
    POP AF
    INC A
    CP STREAMS
    JR C,NextStream
    JP FinishStatement
.endproc

;; Swaps the two sets of operands, from <Drive> and from <Drive2>.
;; Uses: AF, BC, DE, HL
.proc SwapOperands
    LD HL,Drive
    LD DE,Drive2
    LD B,Drive2-Drive
    Next:
    LD A,[DE]
    LD C,[HL]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC HL
    INC DE
    DJNZ Next
    RET
.endproc

;; Tells whether a character is a separator.
;; In: A = the character
;; Out: zero = it is `,` or `;`
;; Keeps: A, BC, DE, HL
.proc TestSeparator
    CP ','
    RET Z
    CP ';'
    RET
.endproc

;; Checks that the statement ends here. It returns only when the statement runs: while the syntax is checked it goes on
;; with the next statement.
;; In: A = the character
;; Errors: Nonsense in BASIC
;; Also: ST_END (SPECMD)
.proc EndStatement
    CP Control::ENTER
    JR Z,AtEnd
    CP ':'
    JR NZ,ClearStatement::TestNonsense
    AtEnd:
    RST $18
    RET NZ
.endproc

;; Ends a statement without an error, and goes on with the next one. The stack is cut back to <ErrorStack>.
;; Errors: BREAK into program
;; Also: END1 (SPECMD)
.proc FinishStatement
    LD SP,[ErrorStack]
    LD [IY],ErrorCode::OK
    LD HL,MainRom::AfterStatement       ; while the syntax is checked
    RST $18
    JR Z,GoOn
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    JR C,NoBreak                        ; SPACE isn't down
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    JR NC,Break                         ; it is, with CAPS SHIFT: BREAK
    NoBreak:
    LD HL,MainRom::StatementDoneTestJump
    GoOn:
    PUSH HL
    RST 0
    Break:
    LD [IY],ErrorCode::BREAK_INTO_PROGRAM
    RST $28
.endproc

;; Reads a string expression.
;; Out: A = the character after it; zero = the syntax is checked; when the statement runs, DE = the string's address,
;; and BC = its length
.proc GetText
    CallMain MainRom::GetString
    RST $18
    RET Z
    PUSH AF
    CallMain MainRom::PopFive
    POP AF
    RET
.endproc

;; Reads a device, its letter as a string, and the number after it if it has one. It starts with the next character.
;; Out: Device = the letter, a capital; Drive = the number; A = the character after it
;; Errors: Nonsense in BASIC, Invalid device expression
;; See: <GetDeviceHere>
.proc GetDevice
    CallMain MainRom::Restart20
.endproc

;; Does what <GetDevice> does, from the character that BASIC is at.
;; Out: Device = the letter, a capital; Drive = the number; A = the character after it
;; Errors: Nonsense in BASIC, Invalid device expression
.proc GetDeviceHere
    CALL GetText
    JR Z,AfterLetter
    PUSH AF
    LD A,C
    DEC A
    OR B
    JR NZ,InvalidDevice                 ; more than a character, or none
    LD A,[DE]
    CallMain MainRom::IsLetter
    JR NC,InvalidDevice
    AND ~$20 & $FF                      ; makes it a capital
    LD [Device],A
    POP AF
    AfterLetter:
    CP Control::ENTER
    RET Z
    CP ':'
    RET Z
    CP Token::RND                       ; a word, such as TO
    RET NC
    CALL TestSeparator
    JP NZ,ReportNonsense
    CallMain MainRom::Restart20
.endproc

;; Reads a number: the drive, the station or the baud rate.
;; Out: Drive = the number, when the statement runs; A = the character after it
;; Errors: Nonsense in BASIC, Integer out of range
.proc GetNumber
    CallMain MainRom::GetNumber
    RST $18
    RET Z
    PUSH AF
    CallMain MainRom::GetWord
    LD [Drive],BC
    POP AF
    RET
.endproc

;; Reports `Invalid device expression`.
.proc InvalidDevice
    RST $20
    .byte Interface1Error::INVALID_DEVICE
.endproc

;; Reads a file's name, from the next character on.
;; Out: NameLength = its length, and NameStart = its address, when the statement runs; A = the character after it
;; Errors: Nonsense in BASIC, Invalid name
.proc GetName
    CallMain MainRom::Restart20
    CALL GetText
    RET Z
    PUSH AF
    LD A,C
    OR B
    JR Z,Invalid                        ; it's empty
    LD HL,FILE_NAME_LENGTH
    SBC HL,BC
    JR C,Invalid
    LD [NameLength],BC
    LD [NameStart],DE
    POP AF
    RET
    Invalid:
    RST $20
    .byte Interface1Error::INVALID_NAME
.endproc

;; Reads a stream's number, from the next character on.
;; Out: Stream = the number, when the statement runs; A = the character after it
;; Errors: Nonsense in BASIC, Invalid stream number
.proc GetStreamNumber
    CallMain MainRom::Restart20
    CallMain MainRom::GetNumber
    RST $18
    RET Z
    PUSH AF
    CallMain MainRom::GetByte
    CP STREAMS
    JR NC,Invalid
    LD [Stream],A
    POP AF
    RET
    Invalid:
    RST $20
    .byte Interface1Error::INVALID_STREAM
.endproc

;; Checks that the device is a Microdrive, and its drive's number.
;; Errors: Invalid device expression, Invalid drive number, Missing drive number
.proc TestMicrodrive
    LD A,[Device]
    CP 'M'
    JP NZ,InvalidDevice
.endproc

;; Checks the drive's number.
;; Errors: Invalid drive number, Missing drive number
.proc TestDrive
    LD DE,[Drive]
    LD A,E
    OR D
    JR Z,InvalidDrive
    INC DE                              ; $FFFF is for none
    LD A,E
    OR D
    JR Z,MissingDrive
    DEC DE
    LD HL,8
    SBC HL,DE
    RET NC
.endproc

;; Reports `Invalid drive number`.
.proc InvalidDrive
    RST $20
    .byte Interface1Error::INVALID_DRIVE
.endproc

;; Reports `Missing drive number`.
.proc MissingDrive
    RST $20
    .byte Interface1Error::MISSING_DRIVE
.endproc

;; Checks that the device is a Microdrive, its drive's number, and that there is a file's name.
;; Errors: Invalid device expression, Invalid drive number, Missing drive number, Missing name
.proc TestMicrodriveFile
    CALL TestMicrodrive
    LD A,[NameLength+1]                 ; $FF if there is no name
    AND A
    RET Z
    RST $20
    .byte Interface1Error::MISSING_NAME
.endproc

;; Checks a station's number, 0 to 64.
;; Errors: Invalid station number, Missing station number
.proc TestStation
    LD DE,[Drive]
    INC DE
    LD A,E
    OR D
    JR Z,MissingStation                 ; $FFFF is for none
    DEC DE
    LD HL,64
    SBC HL,DE
    RET NC
.endproc

;; Reports `Invalid station number`.
.proc InvalidStation
    RST $20
    .byte Interface1Error::INVALID_STATION
.endproc

;; Reports `Missing station number`.
.proc MissingStation
    RST $20
    .byte Interface1Error::MISSING_STATION
.endproc

;; Reads a device, its number and a file's name.
;; Errors: Nonsense in BASIC, Invalid device expression, Invalid name
.proc GetDeviceAndName
    CALL GetDevice
    CALL TestSeparator
    JP NZ,ReportNonsense
    CALL GetName
    RET
.endproc

;; Checks that there is a baud rate.
;; Errors: Missing baud rate
.proc TestBaudRate
    LD HL,[Drive]
    INC HL
    LD A,L                              ; $FFFF is for none
    OR H
    RET NZ
    RST $20
    .byte Interface1Error::MISSING_BAUD_RATE
.endproc

;; Reads one side of MOVE: a stream, or a device with its number and name.
;; Errors: Nonsense in BASIC, Invalid stream number, Invalid device expression, Invalid name, Invalid drive number,
;; Missing drive number, Missing name, Invalid station number, Missing station number
.proc GetMoveOperand
    CallMain MainRom::Restart20
    CP '#'
    JP Z,GetStreamNumber
    CALL GetDeviceHere
    CALL TestSeparator
    JR NZ,TestOperands
    CALL GetName
    TestOperands:
    RST $18
    RET Z
    LD A,[Device]
    CP 'T'
    RET Z
    CP 'B'
    RET Z
    CP 'N'
    JP Z,TestStation
    JP TestMicrodriveFile
    .res $0700 - *,$FF                   ; not used
.endproc
