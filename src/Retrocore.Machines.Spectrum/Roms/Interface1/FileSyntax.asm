; retrocore: style=strict

;; The syntax of SAVE *, LOAD *, VERIFY * and MERGE *, which puts the file's header together: what kind of file it is,
;; its length and its place.

;; Leaves this ROM: the Spectrum's is back once this instruction has been fetched. So it returns to an address there, or
;; in RAM.
.proc LeaveRom
    RET
.endproc

;; Reads what follows SAVE, LOAD, VERIFY or MERGE: a `*`, a device with its number and name, and nothing for a program,
;; or LINE, CODE, SCREEN$ or DATA.
;; In: InterfaceFlags = <SAVING>, <LOADING>, <VERIFYING> or <MERGING> set
;; Out: FileType = the kind; FileLength = the length; FileStart = the address; ProgramLength = the program's length
;; without variables, or the array's letter; AutoStartLine = LINE's number
;; Errors: Nonsense in BASIC, Invalid device expression, Invalid name, MERGE error, Variable not found, and those of the
;; operands
.proc GetFileOperands
    CallMain MainRom::Restart20
    CP '*'
    JR NZ,Nonsense
    CallMain MainRom::Restart20
    CALL GetDeviceHere
    CALL TestSeparator
    JR NZ,TestNetwork
    CALL GetName
    TestNetwork:
    PUSH AF
    LD A,[Device]
    CP 'N'
    JR NZ,AfterDevice
    SET USES_NETWORK,[IY+InterfaceFlags-ErrorNumber]
    AfterDevice:
    POP AF
    CP Control::ENTER
    JR Z,ProgramHeader
    CP ':'
    JR Z,ProgramHeader
    CP Token::SCREEN_STRING
    JR Z,ProgramHeader::ScreenBytes
    CP Token::CODE
    JR Z,ProgramHeader::Code
    CP Token::LINE
    JR Z,Line
    CP Token::DATA
    JP Z,ProgramHeader::Array
    Nonsense:
    RST $20
    .byte Interface1Error::NONSENSE
    Line:
    CallMain MainRom::Restart20
    CallMain MainRom::GetNumber
    CALL EndStatement
    CallMain MainRom::GetWord
    LD [AutoStartLine],BC
    JR ProgramHeader::Make
.endproc

;; Ends the syntax of a file that is a program, and makes its header.
.proc ProgramHeader
    CALL EndStatement
    ;; Makes the header of the program in memory.
    Make:
    XOR A
    LD [FileType],A                     ; 0 is a program's
    LD HL,[EditLine]
    LD DE,[ProgramStart]
    LD [FileStart],DE
    SCF
    SBC HL,DE                           ; without the byte before <EditLine>
    LD [FileLength],HL
    LD HL,[VariablesStart]
    SBC HL,DE                           ; carry is clear: the program isn't longer than the memory
    LD [ProgramLength],HL
    RET
    ScreenBytes:
    CallMain MainRom::Restart20
    CALL EndStatement
    LD HL,SCREEN_SIZE
    LD [FileLength],HL
    LD HL,Screen
    LD [FileStart],HL
    LD A,TapeType::BYTES
    LD [FileType],A
    RET
    Code:
    CallMain MainRom::Restart20
    CP Control::ENTER
    JR Z,NoNumbers
    CP ':'
    JR NZ,GetStart
    BIT SAVING,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,GetFileOperands::Nonsense     ; SAVE needs an address and a length
    NoNumbers:
    CallMain MainRom::GetNumberOrZeroZero
    JR NoLength
    GetStart:
    CallMain MainRom::GetNumber
    CALL TestSeparator
    JR Z,GetLength
    NoLength:
    BIT SAVING,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,GetFileOperands::Nonsense     ; SAVE needs a length
    CallMain MainRom::GetNumberOrZeroZero
    JR EndCode
    GetLength:
    CallMain MainRom::Restart20
    CallMain MainRom::GetNumber
    EndCode:
    CallMain MainRom::Restart18
    CALL EndStatement
    CallMain MainRom::GetWord
    LD [FileLength],BC
    CallMain MainRom::GetWord
    LD [FileStart],BC
    LD A,TapeType::BYTES
    LD [FileType],A
    RET
    Array:
    BIT MERGING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,FindArray                      ; MERGE takes none
    RST $20
    .byte Interface1Error::MERGE_ERROR
    FindArray:
    CallMain MainRom::Restart20
    CallMain MainRom::LookUpVariable
    SET 7,C                             ; as in the variables' first bytes: it is an array
    JR NC,Found                         ; it's there
    LD HL,0
    BIT LOADING,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,StoreName                     ; LOAD makes it
    LD [IY],ErrorCode::NO_VARIABLE
    RST $28
    Found:
    JR Z,LookAtArray                    ; the name is an array's, or a string's
    NonsenseInArray:
    RST $20
    .byte Interface1Error::NONSENSE
    LookAtArray:
    RST $18
    JR Z,EndArray
    BIT SAVING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,ArrayLength
    BIT 7,[HL]
    JR Z,NonsenseInArray                ; SAVE of a simple string
    ArrayLength:
    INC HL
    LD A,[HL]
    LD [FileLength],A
    INC HL
    LD A,[HL]
    LD [FileLength+1],A
    INC HL
    StoreName:
    LD A,C
    LD [ProgramLength],A
    LD A,TapeType::NUMBERS
    BIT 6,C
    JR Z,StoreType
    INC A
    StoreType:
    LD [FileType],A
    EndArray:
    EX DE,HL                            ; DE = where the array's data is
    CallMain MainRom::Restart20
    CP ')'
    JR NZ,NonsenseInArray
    CallMain MainRom::Restart20
    CALL EndStatement
    LD [FileStart],DE
    RET
.endproc
