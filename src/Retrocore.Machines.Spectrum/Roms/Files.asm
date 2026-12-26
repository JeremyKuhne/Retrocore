; retrocore: style=strict

;; SAVE, LOAD, VERIFY and MERGE: a header, of <TapeHeader>'s form, and then the data.

;; The statements SAVE, LOAD, VERIFY and MERGE.
;;
;; <SyntaxPointer>'s low byte says which: from here on it is the statement's number, from <SAVE_STATEMENT> to
;; <MERGE_STATEMENT>.
;;
;; It makes the header that is wanted in the workspace, at IX, with room for the one from the tape after it.
;; Errors: Nonsense in BASIC, Invalid file name, Variable not found
;; Also: SAVE_ETC (SPECROM)
.proc TapeStatement
    POP AF                              ; the return to NextItem: it looks for the statement's end itself
    LD A,[SyntaxPointer]
    SUB <(SaveSyntax+1)
    LD [SyntaxPointer],A
    CALL GetString                      ; the name
    CALL IsRunning
    JR Z,GetKind                        ; only the syntax
    LD BC,.sizeof(TapeHeader)
    LD A,[SyntaxPointer]
    AND A
    JR Z,AddRoom
    LD C,2*.sizeof(TapeHeader)
    ;; Also: SA_SPACE (SPECROM)
    AddRoom:
    RST $30
    PUSH DE
    POP IX
    LD B,TAPE_NAME_LENGTH+1             ; the type too
    LD A,' '
    ;; Also: SA_BLANK (SPECROM)
    ClearName:
    LD [DE],A
    INC DE
    DJNZ ClearName
    LD [IX+TapeHeader::NAME],$FF        ; any name, unless one is given
    CALL PopFive
    LD HL,-TAPE_NAME_LENGTH & $FFFF
    DEC BC
    ADD HL,BC
    INC BC
    JR NC,CopyName                      ; it isn't longer
    LD A,[SyntaxPointer]
    AND A
    JR NZ,LimitName                     ; only to SAVE is that an error
    ;; Also: REPORT_F (SPECROM)
    InvalidName:
    RST $08
    .byte ErrorCode::INVALID_FILE_NAME
    ;; Also: SA_NULL (SPECROM)
    LimitName:
    LD A,B
    OR C
    JR Z,GetKind                        ; no name
    LD BC,TAPE_NAME_LENGTH
    ;; Also: SA_NAME (SPECROM)
    CopyName:
    PUSH IX
    POP HL
    INC HL
    EX DE,HL
    LDIR

    ; DATA: an array.
    ;; Also: SA_DATA (SPECROM)
    GetKind:
    RST $18
    CP Token::DATA
    JR NZ,TryScreen
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,GetNumber::Nonsense
    RST $20
    CALL LookUpVariable                 ; C = the variable's name byte
    SET 7,C                             ; as it is in the variables' area
    JR NC,ArrayFound
    LD HL,0                             ; there is no array to replace
    LD A,[SyntaxPointer]
    DEC A
    JR Z,StoreArray                     ; only to LOAD
    ;; Also: REPORT_2 (SPECROM)
    NoVariable:
    RST $08
    .byte ErrorCode::NO_VARIABLE
    ;; Also: SA_V_OLD (SPECROM)
    ArrayFound:
    JP NZ,GetNumber::Nonsense           ; it isn't an array
    CALL IsRunning
    JR Z,EndArray
    INC HL                              ; its length
    LD A,[HL]
    LD [IX+TapeHeader::LENGTH],A
    INC HL
    LD A,[HL]
    LD [IX+TapeHeader::LENGTH+1],A
    INC HL                              ; HL = the array's data
    ;; Also: SA_V_NEW (SPECROM)
    StoreArray:
    LD [IX+TapeHeader::START+1],C
    LD A,TapeType::NUMBERS
    BIT 6,C                             ; bit 6 is set for characters
    JR Z,StoreType
    INC A
    ;; Also: SA_V_TYPE (SPECROM)
    StoreType:
    LD [IX+TapeHeader::TYPE],A
    ;; Also: SA_DATA_1 (SPECROM)
    EndArray:
    EX DE,HL
    RST $20
    CP ')'
    JR NZ,ArrayFound
    RST $20
    CALL EndOfStatement
    EX DE,HL
    JP HeaderMade

    ; SCREEN$: the screen.
    ;; Also: SA_SCR_S (SPECROM)
    TryScreen:
    CP Token::SCREEN_STRING
    JR NZ,TryCode
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,GetNumber::Nonsense
    RST $20
    CALL EndOfStatement
    LD [IX+TapeHeader::LENGTH],<SCREEN_SIZE
    LD [IX+TapeHeader::LENGTH+1],>SCREEN_SIZE
    LD HL,Screen
    LD [IX+TapeHeader::START],L
    LD [IX+TapeHeader::START+1],H
    JR BytesType

    ; CODE: bytes from any address.
    ;; Also: SA_CODE (SPECROM)
    TryCode:
    CP Token::CODE
    JR NZ,TryLine
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,GetNumber::Nonsense
    RST $20
    CALL TestPrintEnd::OrStatementEnd
    JR NZ,GetStart                      ; an address follows
    LD A,[SyntaxPointer]
    AND A
    JP Z,GetNumber::Nonsense            ; to SAVE both are needed
    CALL GetNumberOrZero::Zero          ; an address of 0
    JR NoLength
    ;; Also: SA_CODE_1 (SPECROM)
    GetStart:
    CALL GetNumber
    RST $18
    CP ','
    JR Z,GetLength
    LD A,[SyntaxPointer]
    AND A
    JP Z,GetNumber::Nonsense
    ;; Also: SA_CODE_2 (SPECROM)
    NoLength:
    CALL GetNumberOrZero::Zero
    JR StoreCode
    ;; Also: SA_CODE_3 (SPECROM)
    GetLength:
    RST $20
    CALL GetNumber
    ;; Also: SA_CODE_4 (SPECROM)
    StoreCode:
    CALL EndOfStatement
    CALL GetWord                        ; the length
    LD [IX+TapeHeader::LENGTH],C
    LD [IX+TapeHeader::LENGTH+1],B
    CALL GetWord                        ; the address
    LD [IX+TapeHeader::START],C
    LD [IX+TapeHeader::START+1],B
    LD H,B
    LD L,C
    ;; Also: SA_TYPE_3 (SPECROM)
    BytesType:
    LD [IX+TapeHeader::TYPE],TapeType::BYTES
    JR HeaderMade

    ; Nothing, or LINE: the program and its variables.
    ;; Also: SA_LINE (SPECROM)
    TryLine:
    CP Token::LINE
    JR Z,GetLine
    CALL EndOfStatement
    LD [IX+TapeHeader::START+1],NO_LINE
    JR StoreProgram
    ;; Also: SA_LINE_1 (SPECROM)
    GetLine:
    LD A,[SyntaxPointer]
    AND A
    JP NZ,GetNumber::Nonsense           ; only to SAVE
    RST $20
    CALL GetNumber
    CALL EndOfStatement
    CALL GetWord
    LD [IX+TapeHeader::START],C
    LD [IX+TapeHeader::START+1],B
    ;; Also: SA_TYPE_0 (SPECROM)
    StoreProgram:
    LD [IX+TapeHeader::TYPE],TapeType::PROGRAM
    LD HL,[EditLine]
    LD DE,[ProgramStart]
    SCF                                 ; without the byte at the end of the variables
    SBC HL,DE
    LD [IX+TapeHeader::LENGTH],L
    LD [IX+TapeHeader::LENGTH+1],H
    LD HL,[VariablesStart]
    SBC HL,DE
    LD [IX+TapeHeader::PROGRAM_LENGTH],L
    LD [IX+TapeHeader::PROGRAM_LENGTH+1],H
    EX DE,HL                            ; HL = the program

    ; The header is made; HL is where the data is, or is to go.
    ;; Also: SA_ALL (SPECROM)
    HeaderMade:
    LD A,[SyntaxPointer]
    AND A
    JP Z,SaveFile
    ;; 128 BASIC, in the other ROM, starts here.
    FromTape:
    PUSH HL
    LD BC,.sizeof(TapeHeader)
    ADD IX,BC                           ; the header from the tape goes after it
    ;; Also: LD_LOOK_H (SPECROM)
    NextHeader:
    PUSH IX
    LD DE,.sizeof(TapeHeader)
    XOR A                               ; HEADER_BLOCK
    SCF
    CALL LoadBlock
    POP IX
    JR NC,NextHeader
    LD A,UPPER_STREAM
    CALL OpenChannel
    LD [IY+ScrollCount-ErrorNumber],3   ; no question while the names scroll
    LD C,$80                            ; minus, unless the header fits
    LD A,[IX+TapeHeader::TYPE]
    CP [IX+TapeHeader::TYPE-.sizeof(TapeHeader)]
    JR NZ,ShowType
    LD C,<-TAPE_NAME_LENGTH             ; comes to 0 with ten characters that match
    ;; Also: LD_TYPE (SPECROM)
    ShowType:
    CP TapeType::BYTES+1
    JR NC,NextHeader
    LD DE,TapeFileTypes
    PUSH BC
    CALL PrintMessage
    POP BC
    PUSH IX
    POP DE
    LD HL,(TapeHeader::NAME-.sizeof(TapeHeader)) & $FFFF
    ADD HL,DE                           ; HL = the name that is wanted; DE = the byte before the tape's
    LD B,TAPE_NAME_LENGTH
    LD A,[HL]
    INC A
    JR NZ,NextCharacter
    LD A,C                              ; any name matches
    ADD A,B
    LD C,A
    ;; Also: LD_NAME (SPECROM)
    NextCharacter:
    INC DE
    LD A,[DE]
    CP [HL]
    INC HL
    JR NZ,ShowCharacter
    INC C
    ;; Also: LD_CH_PR (SPECROM)
    ShowCharacter:
    RST $10
    DJNZ NextCharacter
    BIT 7,C
    JR NZ,NextHeader                    ; it isn't the one
    LD A,Control::ENTER
    RST $10
    POP HL
    LD A,[IX+TapeHeader::TYPE]
    CP TapeType::BYTES
    JR Z,LoadBytes
    LD A,[SyntaxPointer]
    DEC A                               ; LOAD_STATEMENT
    JP Z,LoadProgramOrArray
    CP MERGE_STATEMENT-1
    JP Z,MergeProgram
    ;; Reads the data into the same place, or compares it: VERIFY, and LOAD with CODE or SCREEN$.
    ;; Also: VR_CONTRL (SPECROM)
    LoadBytes:
    PUSH HL
    LD L,[IX+TapeHeader::LENGTH-.sizeof(TapeHeader)] ; HL = the length that is wanted
    LD H,[IX+TapeHeader::LENGTH+1-.sizeof(TapeHeader)]
    LD E,[IX+TapeHeader::LENGTH]        ; DE = the tape's
    LD D,[IX+TapeHeader::LENGTH+1]
    LD A,H
    OR L
    JR Z,GetAddress                     ; any
    SBC HL,DE
    JR C,LoadOrError::Error             ; the tape's is longer
    JR Z,GetAddress
    LD A,[IX+TapeHeader::TYPE]          ; a shorter one is allowed for bytes alone
    CP TapeType::BYTES
    JR NZ,LoadOrError::Error
    ;; Also: VR_CONT_1 (SPECROM)
    GetAddress:
    POP HL
    LD A,H
    OR L
    JR NZ,HaveAddress                   ; an address was given, or it isn't CODE
    LD L,[IX+TapeHeader::START]
    LD H,[IX+TapeHeader::START+1]
    ;; Also: VR_CONT_2 (SPECROM)
    HaveAddress:
    PUSH HL
    POP IX
    LD A,[SyntaxPointer]
    CP VERIFY_STATEMENT
    SCF                                 ; carry = set to read
    JR NZ,LoadData
    AND A
    ;; Also: VR_CONT_3 (SPECROM)
    LoadData:
    LD A,DATA_BLOCK
.endproc

;; Reads or compares a block, as <LoadBlock> does, and reports an error if it isn't right.
;; Errors: Tape loading error
;; Also: LD_BLOCK (SPECROM)
.proc LoadOrError
    CALL LoadBlock
    RET C
    ;; Also: REPORT_R (SPECROM)
    Error:
    RST $08
    .byte ErrorCode::TAPE_LOADING_ERROR
.endproc

;; LOAD of a program or an array: makes room for it, and reads it.
;; In: HL = the old data, or 0 if there is no array; IX = the header from the tape
;; Errors: Out of memory, Tape loading error
;; Also: LD_CONTRL (SPECROM)
.proc LoadProgramOrArray
    LD E,[IX+TapeHeader::LENGTH]
    LD D,[IX+TapeHeader::LENGTH+1]
    PUSH HL
    LD A,H
    OR L
    JR NZ,CompareLengths
    INC DE                              ; its name and its length
    INC DE
    INC DE
    EX DE,HL
    JR CheckRoom
    ;; Also: LD_CONT_1 (SPECROM)
    CompareLengths:
    LD L,[IX+TapeHeader::LENGTH-.sizeof(TapeHeader)] ; the old one's length
    LD H,[IX+TapeHeader::LENGTH+1-.sizeof(TapeHeader)]
    EX DE,HL
    SCF
    SBC HL,DE
    JR C,Load                           ; the new one isn't longer
    ;; Also: LD_CONT_2 (SPECROM)
    CheckRoom:
    LD DE,5
    ADD HL,DE
    LD B,H
    LD C,L
    CALL TestRoom
    ;; Also: LD_DATA (SPECROM)
    Load:
    POP HL
    LD A,[IX+TapeHeader::TYPE]
    AND A
    JR Z,Program

    ; An array: the old one goes, and the new one comes at the variables' end.
    LD A,H
    OR L
    JR Z,MakeArray
    DEC HL                              ; back to its name
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC HL
    INC BC
    INC BC
    INC BC
    LD [ErrorPosition],IX               ; IX is lost if the workspace moves
    CALL Reclaim
    LD IX,[ErrorPosition]
    ;; Also: LD_DATA_1 (SPECROM)
    MakeArray:
    LD HL,[EditLine]
    DEC HL
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    INC BC
    INC BC
    INC BC
    LD A,[IX+TapeHeader::START+1-.sizeof(TapeHeader)] ; its name
    PUSH AF
    CALL MakeRoom
    INC HL
    POP AF
    LD [HL],A
    POP DE
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    POP IX
    SCF
    LD A,DATA_BLOCK
    JP LoadOrError

    ; A program: the old one goes, with the variables.
    ;; Also: LD_PROG (SPECROM)
    Program:
    EX DE,HL
    LD HL,[EditLine]
    DEC HL
    LD [ErrorPosition],IX               ; which Reclaim changes as it moves the areas
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    CALL ReclaimUpTo
    POP BC
    PUSH HL
    PUSH BC
    CALL MakeRoom
    LD IX,[ErrorPosition]
    INC HL
    LD C,[IX+TapeHeader::PROGRAM_LENGTH]
    LD B,[IX+TapeHeader::PROGRAM_LENGTH+1]
    ADD HL,BC
    LD [VariablesStart],HL
    LD H,[IX+TapeHeader::START+1]
    LD A,H
    AND $C0
    JR NZ,ReadProgram                   ; it doesn't run by itself
    LD L,[IX+TapeHeader::START]
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],0
    ;; Also: LD_PROG_1 (SPECROM)
    ReadProgram:
    POP DE
    POP IX
    SCF
    LD A,DATA_BLOCK
    JP LoadOrError
.endproc

;; MERGE: reads a program into the workspace, and puts its lines and variables among those in memory.
;; In: IX = the header from the tape
;; Errors: Out of memory, Tape loading error
;; Also: ME_CONTRL (SPECROM)
.proc MergeProgram
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    INC BC
    RST $30
    LD [HL],VARIABLES_END               ; an end for the variables
    EX DE,HL
    POP DE
    PUSH HL
    PUSH HL
    POP IX
    SCF
    LD A,DATA_BLOCK
    CALL LoadOrError
    POP HL
    ;; 128 BASIC, in the other ROM, starts here.
    Merge:
    LD DE,[ProgramStart]
    ;; Also: ME_NEW_LP (SPECROM)
    NextLine:
    LD A,[HL]
    AND $C0
    JR NZ,NextVariable                  ; the lines are at an end
    ;; Also: ME_OLD_LP (SPECROM)
    FindLine:
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JR NZ,Compared
    LD A,[DE]
    CP [HL]
    ;; Also: ME_OLD_L1 (SPECROM)
    Compared:
    DEC DE
    DEC HL
    JR NC,LineFound                     ; this line is to go before, or in its place
    PUSH HL
    EX DE,HL
    CALL FindNext
    POP HL
    JR FindLine
    ;; Also: ME_NEW_L2 (SPECROM)
    LineFound:
    CALL MergeOne                       ; zero = set if the old line has the same number
    JR NextLine
    ;; Also: ME_VAR_LP (SPECROM)
    NextVariable:
    LD A,[HL]
    LD C,A
    CP VARIABLES_END
    RET Z
    PUSH HL
    LD HL,[VariablesStart]
    ;; Also: ME_OLD_VP (SPECROM)
    FindVariable:
    LD A,[HL]
    CP VARIABLES_END
    JR Z,AddVariable
    CP C
    JR Z,NameFound
    ;; Also: ME_OLD_V1 (SPECROM)
    SkipVariable:
    PUSH BC
    CALL FindNext
    POP BC
    EX DE,HL
    JR FindVariable
    ;; Also: ME_OLD_V2 (SPECROM)
    NameFound:
    AND VARIABLE_KIND
    CP LONG_NAME                        ; only that kind has more letters
    JR NZ,Replace
    POP DE
    PUSH DE
    PUSH HL
    ;; Also: ME_OLD_V3 (SPECROM)
    CompareLetters:
    INC HL
    INC DE
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    RLA                                 ; the last letter has bit 7 set
    JR NC,CompareLetters
    POP HL
    JR Replace
    ;; Also: ME_OLD_V4 (SPECROM)
    Different:
    POP HL
    JR SkipVariable
    ;; Also: ME_VAR_L1 (SPECROM)
    Replace:
    LD A,$FF                            ; 0 with 1 added: zero = set
    ;; Also: ME_VAR_L2 (SPECROM)
    AddVariable:
    POP DE                              ; A = VARIABLES_END, if it is a new one
    EX DE,HL
    INC A
    SCF                                 ; carry = set for a variable
    CALL MergeOne
    JR NextVariable
.endproc

;; Puts a line or a variable of MERGE's in its place, and takes it out of the workspace.
;; In: HL = the new one; DE = where it goes; zero = set if one there is to go; carry = set for a variable
;; Out: HL = the next new one
;; Also: ME_ENTER (SPECROM)
.proc MergeOne
    JR NZ,AddRoom
    EX AF,AF'
    LD [ErrorPosition],HL               ; HL can move with the workspace
    EX DE,HL
    CALL FindNext
    CALL Reclaim
    EX DE,HL
    LD HL,[ErrorPosition]
    EX AF,AF'
    ;; Also: ME_ENT_1 (SPECROM)
    AddRoom:
    EX AF,AF'
    PUSH DE
    CALL FindNext
    LD [ErrorPosition],HL               ; the new one: it moves on with the room that is made
    LD HL,[ProgramStart]
    EX [SP],HL
    PUSH BC
    EX AF,AF'
    JR C,Variable
    DEC HL
    CALL MakeRoom
    INC HL
    JR Copy
    ;; Also: ME_ENT_2 (SPECROM)
    Variable:
    CALL MakeRoom
    ;; Also: ME_ENT_3 (SPECROM)
    Copy:
    INC HL
    POP BC
    POP DE
    LD [ProgramStart],DE                ; it is still where it was
    LD DE,[ErrorPosition]
    PUSH BC
    PUSH DE
    EX DE,HL
    LDIR
    POP HL
    POP BC
    PUSH DE
    CALL Reclaim
    POP DE
    RET
.endproc

;; SAVE: asks for the tape, and writes the header and the data.
;; In: IX = the header; HL = the data
;; Also: SA_CONTRL (SPECROM)
.proc SaveFile
    PUSH HL
    LD A,LOWER_STREAM
    CALL OpenChannel
    XOR A
    LD DE,TapeMessages
    CALL PrintMessage
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL WaitForKey
    PUSH IX
    LD DE,.sizeof(TapeHeader)
    XOR A                               ; HEADER_BLOCK
    CALL SaveBlock
    POP IX
    LD B,50                             ; a second
    ;; Also: SA_1_SEC (SPECROM)
    Wait:
    HALT
    DJNZ Wait
    LD E,[IX+TapeHeader::LENGTH]
    LD D,[IX+TapeHeader::LENGTH+1]
    LD A,DATA_BLOCK
    POP IX
    JP SaveBlock
.endproc

;; SAVE's message.
TapeMessages:
    .byte LAST_CHARACTER                ; a table starts with the end of a message
    .if MODEL >= MODEL_PLUS2
    .byte "Press REC & PLAY, then any key"
    .else
    .byte "Start tape, then press any key"
    .endif

;; The kinds of files, as they show when a header is found. The table starts with the end of the message before.
TapeFileTypes:
    .byte '.' | LAST_CHARACTER
    .byte Control::ENTER
    Word "Program: "
    .byte Control::ENTER
    Word "Number array: "
    .byte Control::ENTER
    Word "Character array: "
    .byte Control::ENTER
    Word "Bytes: "
