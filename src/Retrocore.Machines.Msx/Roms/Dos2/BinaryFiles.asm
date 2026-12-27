; retrocore: style=strict

;; `BSAVE` and `BLOAD` for a disk, and the bytes and addresses that they read and write. The second bank repeats the ROM
;; from here on, but for the first two bytes.

;; Runs `BSAVE` for a disk, called through <SaveBinaryJump>.
;; In: HL = the text after the name, D = the drive, FileName = the name
;; Errors: Illegal function call if the end is below the start, or for memory below $8000
.proc SaveBinaryFile
    .if BANK = 1

    ; The end of an instruction that the first bank has whole.
    .byte $7E, $5E

    .else

    PUSH DE
    CALL CommaThenAddress

    .endif
    LD [SaveEntry],DE                   ; the start, until there is an entry address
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
    .byte ','
    CP 'S'
    JR NZ,GetEntry
    CALL GetCharacter::Next
    AND A
    JR HasEntry
    GetEntry:
    CALL CommaThenAddress::Address
    LD [SaveEntry],DE
    SCF                                 ; carry for memory, and not for the screen's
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
    CALL WriteByte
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
    LD HL,[SaveEnd]
    AND A
    SBC HL,BC
    INC HL
    POP AF
    JR NC,SaveScreen
    LD E,C
    LD D,B
    CALL WriteFile0

    ; Close the file without a control Z at its end.
    Close:
    LD A,$FF                            ; the last byte isn't to be followed by a control Z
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
    PUSH BC
    LD C,L
    LD B,H
    LD HL,[SaveEnd]
    PUSH HL
    ADD HL,BC
    LD [SaveEnd],HL
    POP HL
    POP DE
    PUSH DE
    CALL Bios::CopyFromVram
    POP BC
    POP AF
    JR NC,LastBuffer
    POP HL
    PUSH HL
    PUSH BC
    LD E,C
    LD D,B
    CALL WriteFile0
    POP BC
    POP DE
    LD HL,[SaveEntry]
    AND A
    SBC HL,DE
    LD [SaveEntry],HL
    EX DE,HL
    JR NextBuffer
    LastBuffer:
    POP HL
    LD HL,[SaveEntry]
    LD E,C
    LD D,B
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
    .byte ','
    CP 'R'
    JR Z,SetOption
    CP 'S'
    JR NZ,GetOffset
    SetOption:
    LD [BinaryRun],A
    CALL GetCharacter::Next
    JR Z,Open
    CALL ExpectCharacter
    .byte ','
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
    CALL ReadByte
    CP PROGRAM_BINARY
    JP NZ,BadFileModeError

    ; Add the offset to the three addresses.
    POP BC                              ; the offset
    CALL ReadAddress
    PUSH HL                             ; the start
    CALL ReadAddress
    PUSH HL                             ; the end
    CALL ReadAddress
    LD [SaveEntry],HL                   ; the entry address
    POP HL
    POP BC
    AND A
    SBC HL,BC
    INC HL                              ; the number of bytes
    LD A,[BinaryRun]
    CP 'S'
    JR Z,LoadScreen
    LD E,C
    LD D,B
    CALL GetFile0
    LD C,DOS_READ
    CALL CallOrReport

    ; BASIC runs the program then, if <BinaryRun> says so.
    Finish:
    LD IX,Basic::EndPrint
    CALL CallBasicIx
    POP HL
    RET
    LoadScreen:
    CALL StartScreenTransfer
    NextBuffer:
    PUSH HL
    PUSH BC
    LD DE,[SaveEntry]
    RST $20
    PUSH AF
    LD E,C
    LD D,B
    CALL GetFile0
    LD C,DOS_READ
    CALL FunctionsJump
    POP AF
    POP HL
    POP BC
    PUSH BC
    PUSH HL
    PUSH AF
    LD HL,[SaveEnd]
    PUSH HL
    ADD HL,BC
    LD [SaveEnd],HL
    POP DE
    POP AF
    POP HL
    JR NC,LastBuffer
    PUSH HL
    CALL Bios::CopyToVram
    POP BC
    POP DE
    LD HL,[SaveEntry]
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
;; In: BC = the offset
;; Out: HL = the address
;; Keeps: BC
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
    .byte ','
    ;; Takes an address.
    Address:
    LD IX,Basic::EvaluateBinaryAddress
    JP CallBasicIx
.endproc

;; Writes a word to file 0.
;; In: HL = the word
.proc WriteWord
    PUSH HL
    LD A,L
    CALL WriteByte
    POP AF                              ; H is in A now
.endproc

;; Writes a byte to file 0.
;; In: A = the byte
;; Keeps: AF
.proc WriteByte
    LD C,DOS_WRITE
    .byte $21                           ; `LD HL,nn`: it takes the next instruction with it
.endproc

;; Reads a byte from file 0.
;; Out: A = the byte, F = as before
.proc ReadByte
    LD C,DOS_READ
    CALL GetFile0
    PUSH AF                             ; the byte is on the stack, or will be there
    LD HL,1
    ADD HL,SP
    EX DE,HL
    LD HL,1
    PUSH BC
    CALL CallOrReport
    POP BC
    POP AF
    RET
.endproc

;; Writes bytes to file 0.
;; In: DE = their address, HL = their number
.proc WriteFile0
    CALL GetFile0
    LD C,DOS_WRITE
    JP CallOrReport
.endproc

;; Gives file 0's handle.
;; Out: B = the handle
;; Keeps: DE, HL
.proc GetFile0
    PUSH HL
    LD HL,[FileTable]
    LD B,[HL]
    INC HL
    LD H,[HL]
    LD L,B
    INC HL
    LD B,[HL]
    POP HL
    RET
.endproc

;; Gives `DSKI$(drive,sector)`, for <HookDskiFunction>: reads a sector to <DirectoryBuffer>, and gives an empty string.
;; Errors: Bad drive name, Syntax error
.proc ReadSectorHook
    CALL SkipBasic
    CALL GetCharacter::Next
    CALL ExpectCharacter
    .byte '('
    CALL DriveAndSector
    CALL ExpectCharacter
    .byte ')'
    PUSH HL
    LD HL,Basic::EmptyText
    LD [Accumulator+2],HL
    LD A,TYPE_STRING
    LD [ValueType],A
    LD L,DOS_RDABS
    JR WriteSectorHook::Transfer
.endproc

;; Runs `DSKO$ drive,sector`, for <HookDskoStatement>: writes a sector from <DirectoryBuffer>.
;; Errors: Bad drive name, Syntax error
.proc WriteSectorHook
    CALL SkipBasic
    CALL DriveAndSector
    CALL GetCharacter
    RET NZ
    PUSH HL
    LD L,DOS_WRABS

    ; The function <DOS_DPARM> reports a drive that isn't there.
    Transfer:
    PUSH HL
    PUSH DE
    PUSH BC
    LD DE,FoundFile                     ; the parameters go here
    LD L,C
    LD C,DOS_DPARM
    CALL CallOrReport
    LD DE,[DirectoryBuffer]
    LD C,DOS_SETDTA
    CALL FunctionsJump
    POP HL
    DEC L                               ; the drives from 0
    LD H,1
    POP DE
    POP BC                              ; the function
    CALL CallOrReport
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
    .byte ','
    LD IX,Basic::EvaluateAddress
    CALL CallBasicIx
    POP BC
    RET
.endproc

;; Runs `GET` and `PUT`, for <HookGetStatement>.
;; In: HL = the file's block, BASIC's stack = the text and the statement: 0 for `GET`
;; Errors: Bad file mode, Illegal function call for record 0, Input past end, Disk full
.proc GetPutHook
    LD IX,ReturnInRam
    LD IY,4 * $100
    CALL TakeBasicStack                 ; HL is the file's block now
    LD A,[HL]
    CP FILE_RANDOM
    JP NZ,BadFileModeError
    EX [SP],HL                          ; HL is the text
    CALL GetCharacter
    JR Z,HaveRecord
    CALL ExpectCharacter
    .byte ','
    LD IX,Basic::EvaluateExpression
    CALL CallBasicIx

    ; Records count from 1, but the place in the file from 0.
    PUSH HL
    CALL ConvertRecordNumber            ; HL and BC are its number
    LD A,C
    OR B
    OR L
    OR H
    JP Z,IllegalFunctionCallError
    LD A,C
    OR B
    DEC BC
    JR NZ,SetRecord
    DEC HL
    SetRecord:
    EX DE,HL
    POP HL
    EX [SP],HL
    PUSH HL
    PUSH DE
    INC HL
    INC HL
    LD E,[HL]
    LD D,0
    INC DE
    CALL Multiply                       ; the low word times the record's size
    POP IX
    PUSH BC
    PUSH IX
    POP BC
    CALL Multiply::WithAddend           ; the high word times that, and the low product's high word
    LD A,L
    OR H
    JP NZ,IllegalFunctionCallError
    LD E,C
    LD D,B
    POP HL
    POP BC
    PUSH BC
    INC BC
    LD A,[BC]
    LD B,A
    XOR A
    LD C,DOS_SEEK
    CALL FunctionsJump
    POP HL
    EX [SP],HL
    HaveRecord:
    EX [SP],HL
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    LD D,0
    INC DE
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    EX DE,HL
    POP IX
    POP AF
    PUSH IX
    AND A                               ; the statement: 0 for `GET`
    LD C,DOS_READ
    JR Z,Transfer
    LD C,DOS_WRITE
    Transfer:
    CALL CallOrReport
    JP FinishStatement
.endproc

;; Runs `FIELD`, for <HookFieldStatement>: sets variables to parts of a file's buffer.
;; Errors: Bad file mode, Bad file number, Field overflow, File not open, Syntax error, Type mismatch
.proc FieldHook
    CALL SkipBasic
    CP '#'
    CALL Z,GetCharacter::Next
    LD IX,Basic::EvaluateByte
    CALL CallBasicIx
    JP Z,SyntaxError
    PUSH HL
    LD IX,Basic::FindFile
    CALL CallBasicIx
    LD E,L
    LD D,H
    JP Z,FileNotOpenError
    JP C,IllegalFunctionCallError
    LD A,[HL]
    CP FILE_RANDOM
    JP NZ,BadFileModeError
    INC HL
    INC HL
    LD L,[HL]
    LD H,0
    INC HL
    LD [FieldLimit],HL
    LD HL,0
    LD [FieldCount],HL
    LD BC,FILE_BUFFER
    POP HL

    ; Go past the last variable's bytes in the buffer.
    NextVariable:
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    LD A,[HL]
    CP ','
    RET NZ
    PUSH DE
    LD IX,Basic::SkipAndEvaluateByte
    CALL CallBasicIx
    PUSH AF
    CALL ExpectCharacter
    .byte 'A'
    CALL ExpectCharacter
    .byte 'S'
    LD IX,Basic::FindVariable
    CALL CallBasicIx
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    JP NZ,TypeMismatchError
    POP AF
    EX [SP],HL
    PUSH DE
    PUSH HL
    LD HL,[FieldCount]
    LD C,A
    LD B,0
    ADD HL,BC
    LD [FieldCount],HL
    EX DE,HL
    LD HL,[FieldLimit]
    RST $20
    JP C,FieldOverflowError

    ; Its descriptor gets the length and the place in the buffer.
    POP DE
    POP HL
    LD [HL],C
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD B,0
    POP HL
    JR NextVariable
.endproc

;; Runs `RSET`, for <HookRsetStatement>: puts a string at the right of a variable's string.
.proc RightSetHook
    .byte $F6                           ; `OR n`: it takes the next instruction with it, and clears carry
.endproc

;; Runs `LSET`, for <HookLsetStatement>: puts a string at the left of a variable's string, and spaces after it.
;; Errors: Syntax error, Type mismatch
.proc LeftSetHook
    SCF                                 ; carry = at the left
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::FindVariable
    CALL CallBasicIx
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    JP NZ,TypeMismatchError
    PUSH DE
    LD IX,Basic::EvaluateAfterEqual
    CALL CallBasicIx
    POP BC                              ; BC is the variable's descriptor
    EX [SP],HL
    PUSH HL
    PUSH BC
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    LD B,[HL]                           ; B is the string's length
    EX [SP],HL                          ; HL is the variable's descriptor
    LD A,[HL]
    LD C,A                              ; C is its length
    PUSH BC
    PUSH HL
    PUSH AF
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    OR A
    JR Z,Empty                          ; the variable is empty

    ; A string in a file's buffer or in the strings' space is written where it is. The variable of one in the
    ; program gets a new place first.
    LD HL,[File0Buffer]
    DEC HL
    RST $20
    JR C,HasPlace
    LD HL,[VariablesStart]
    RST $20
    JR C,HasPlace

    ; Is there room for the new place?
    LD E,C
    LD D,0
    LD HL,[StackTop]
    ADD HL,DE
    EX DE,HL
    LD HL,[StringsBottom]
    RST $20
    JR C,MakeRoom
    POP AF

    ; Make room, and have BASIC give the other string's descriptor again. The variable's gets the new place.
    Reserve:
    LD A,C
    LD IX,Basic::ReserveSpace
    CALL CallBasicIx
    POP HL
    POP BC
    EX [SP],HL
    PUSH DE
    PUSH BC
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    POP BC
    POP DE
    EX [SP],HL
    PUSH BC
    PUSH HL
    INC HL
    PUSH AF
    LD [HL],E
    INC HL
    LD [HL],D
    HasPlace:
    POP AF
    POP HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP BC
    POP HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,C
    CP B
    JR NC,Sizes
    LD B,A

    ; C is the number of spaces.
    Sizes:
    SUB B
    LD C,A
    POP AF
    CALL NC,FillSpaces
    INC B
    CopyNext:
    DEC B
    JR Z,Finish
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    JR CopyNext
    Empty:
    POP BC
    POP BC
    POP BC
    POP BC
    POP BC
    Finish:
    CALL C,FillSpaces
    POP HL
    RET
    ;; Writes C spaces at DE.
    ;; Out: DE = past them, C = 0
    FillSpaces:
    LD A,' '
    INC C
    NextSpace:
    DEC C
    RET Z
    LD [DE],A
    INC DE
    JR NextSpace

    ; BASIC may collect the strings now. If the other string has no variable, it needs a descriptor that BASIC
    ; knows.
    MakeRoom:
    POP AF
    POP HL
    POP BC
    EX [SP],HL
    EX DE,HL
    JR NZ,GoOn
    PUSH BC
    LD A,B
    LD IX,Basic::ReserveString
    CALL CallBasicIx
    CALL DoubleToStringHook::KeepString
    POP BC
    GoOn:
    EX [SP],HL
    PUSH BC
    PUSH HL
    JP Reserve
.endproc

;; Gives `MKI$`, for <HookMkiFunction>: the 2 bytes of an integer as a string.
.proc IntegerToStringHook
    LD A,TYPE_INTEGER
    .byte $01                           ; `LD BC,nn`: it takes the next instruction with it
.endproc

;; Gives `MKS$`, for <HookMksFunction>: the 4 bytes of a single-precision number.
.proc SingleToStringHook
    LD A,TYPE_SINGLE
    .byte $01                           ; the same
.endproc

;; Gives `MKD$`, for <HookMkdFunction>: the 8 bytes of a double-precision number.
.proc DoubleToStringHook
    LD A,TYPE_DOUBLE
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::ConvertToType
    CALL CallBasicIx
    POP AF
    LD IX,Basic::ReserveString
    CALL CallBasicIx
    LD HL,[NewDescriptor+1]
    CALL Basic::StoreNumberAtHl
    ;; Makes the string whose descriptor is in <NewDescriptor> BASIC's value.
    KeepString:
    LD DE,NewDescriptor
    LD HL,[TemporaryPointer]
    LD [$F7F8],HL
    LD A,TYPE_STRING
    LD [ValueType],A
    CALL Basic::CopyNumber
    LD DE,NewDescriptor+3               ; past <NewDescriptor>, which follows the temporary ones: none was free
    RST $20
    LD [TemporaryPointer],HL
    JP Z,StringFormulaError
    RET
.endproc

;; Gives `CVI`, for <HookCviFunction>: the integer whose bytes are in a string.
.proc StringToIntegerHook
    LD A,TYPE_INTEGER-1
    .byte $01                           ; `LD BC,nn`: it takes the next instruction with it
.endproc

;; Gives `CVS`, for <HookCvsFunction>.
.proc StringToSingleHook
    LD A,TYPE_SINGLE-1
    .byte $01                           ; the same
.endproc

;; Gives `CVD`, for <HookCvdFunction>.
;; Errors: Illegal function call if the string is too short
.proc StringToDoubleHook
    LD A,TYPE_DOUBLE-1
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    POP AF
    CP [HL]
    JP NC,IllegalFunctionCallError
    INC A
    INC HL
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    LD [ValueType],A
    JP Basic::LoadNumber
.endproc

;; Converts BASIC's value to a number of 32 bits.
;; In: Accumulator = the value
;; Out: BC = the low word, HL = the high word
;; Errors: Overflow, Type mismatch
.proc ConvertRecordNumber
    LD IX,Basic::TestValueType
    CALL CallBasicIx
    JP M,Integer
    JP Z,TypeMismatchError
    LD HL,Accumulator
    LD A,[HL]
    AND A
    JP M,IllegalFunctionCallError
    LD DE,StartReturn
    LD BC,TYPE_DOUBLE
    LDIR
    LD HL,Double65536
    LD DE,Argument
    LD C,TYPE_DOUBLE
    LDIR
    CALL Basic::DivideDouble
    AND A
    CALL Basic::RoundDown
    LD IX,Basic::ConvertToAddress
    CALL CallBasicIx
    PUSH DE

    ; The number less 65536 times that is the low word.
    EX DE,HL
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    CALL Basic::SingleToDouble
    LD BC,$6545                         ; BC and DE have 65536
    LD DE,$6053
    CALL Basic::MultiplySingle
    LD HL,Accumulator
    PUSH HL
    LD DE,Argument
    LD BC,8
    LDIR
    LD HL,StartReturn
    POP DE
    LD C,TYPE_DOUBLE
    LDIR
    CALL Basic::SubtractDouble
    LD IX,Basic::ConvertToAddress
    CALL CallBasicIx
    LD C,E
    LD B,D
    POP HL
    RET
    Integer:
    LD BC,[Accumulator+2]
    INC B
    DEC B
    JP M,IllegalFunctionCallError
    LD HL,0
    RET
.endproc

;; 65536 as a double-precision number.
Double65536:
    .byte $45, $65, $53, $60, 0, 0, 0, 0
