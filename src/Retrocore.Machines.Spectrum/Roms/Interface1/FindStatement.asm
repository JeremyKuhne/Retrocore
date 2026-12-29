; retrocore: style=strict

;; Finds the statement that the Spectrum's ROM doesn't know, and makes this ROM's system variables.

;; Goes to the start of the statement that had the error, and to this ROM's routine for it. If it has none, the
;; Spectrum's ROM reports its error.
.proc FindStatement
    RST $18
    JR NZ,Find
    LD [IY+LineNumber+1-ErrorNumber],$FF ; a line whose syntax is checked is a command, as far as this goes
    Find:
    LD B,[IY+StatementNumber-ErrorNumber] ; B = the statement's number
    LD C,0                              ; C's bit 0 = in a string
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    JR Z,InProgram
    PUSH BC
    CallMain MainRom::GetEditedLineNumber ; the line that was typed
    POP BC
    CallMain MainRom::Restart18
    JR CountStatement

    ; The line is in the program.
    InProgram:
    LD HL,[ProgramStart]
    NextLine:
    LD A,[LineNumber+1]
    CP [HL]
    JR NC,Compare
    Lost:
    RST $20
    .byte Interface1Error::NONSENSE
    Compare:
    INC HL
    JR NZ,LineLength                    ; the high bytes differ
    LD A,[LineNumber]
    CP [HL]
    JR C,Lost                           ; the program has no such line
    LineLength:
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    JR Z,CountStatement                 ; this is the line
    ADD HL,DE
    JR NextLine

    ; A number's digits have its value after them.
    SkipNumber:
    LD DE,NUMBER_SIZE+1
    ADD HL,DE
    NextCharacter:
    LD A,[HL]
    CP Control::NUMBER
    JR Z,SkipNumber
    INC HL
    CP '"'
    JR NZ,NotQuote
    DEC C
    NotQuote:
    CP ':'
    JR Z,EndOfStatement
    CP Token::THEN
    JR NZ,NotEnd
    EndOfStatement:
    BIT 0,C
    JR Z,CountStatement                 ; not in a string
    NotEnd:
    CP Control::ENTER
    JR NZ,NextCharacter
    JR Lost
    CountStatement:
    DJNZ NextCharacter

    ; The statement is found.
    DEC HL
    LD [TextPointer],HL
    RST $18
    JR NZ,Run
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    JP Z,LeaveStatement                 ; this is never so, as the high byte has been set above

    ; The Spectrum's ROM has put values after the numbers of this line, up to its error. They are taken out again.
    DEC HL
    LD C,0
    NextOfLine:
    INC HL
    LD A,[HL]
    CP Control::NUMBER
    JR NZ,TestEnd
    PUSH BC
    LD BC,NUMBER_SIZE+1
    CallMain MainRom::Reclaim
    PUSH HL
    LD DE,[StatementText]
    AND A
    SBC HL,DE
    JR NC,SamePlace                     ; the error's place is before it
    EX DE,HL
    LD BC,NUMBER_SIZE+1
    AND A
    SBC HL,BC
    LD [StatementText],HL
    SamePlace:
    POP HL
    POP BC
    TestEnd:
    LD A,[HL]
    CP Control::ENTER
    JR NZ,NextOfLine

    ; This ROM's own routine for the statement.
    Run:
    CallMain MainRom::ClearWorkspace
    CALL ClearOperands
    CallMain MainRom::Restart20
    SUB Token::DEF_FN                   ; so that CAT, the first of this ROM's, gives 1
    CP Token::CAT-Token::DEF_FN
    JP Z,CatStatement
    CP Token::FORMAT-Token::DEF_FN
    JP Z,FormatStatement
    CP Token::MOVE-Token::DEF_FN
    JP Z,MoveStatement
    CP Token::ERASE-Token::DEF_FN
    JP Z,EraseStatement
    CP Token::OPEN-Token::DEF_FN
    JP Z,OpenStatement
    CP Token::SAVE-Token::DEF_FN
    JP Z,SaveStatement
    CP Token::LOAD-Token::DEF_FN
    JP Z,LoadStatement
    CP Token::VERIFY-Token::DEF_FN
    JP Z,VerifyStatement
    CP Token::MERGE-Token::DEF_FN
    JP Z,MergeStatement
    CP Token::CLS-Token::DEF_FN
    JP Z,ClsStatement
    CP Token::CLEAR-Token::DEF_FN
    JP Z,ClearStatement
    ;; Also: ERR_Y (SPECMD)
    Unknown:
    LD HL,[UnknownStatement]            ; usually <LeaveStatement>, but a program may have its own statements
    JP [HL]
.endproc

;; Leaves the statement's error to the Spectrum's ROM.
;; Also: ERR_6 (SPECMD)
.proc LeaveStatement
    LD HL,[StatementText]
    LD [TextPointer],HL
    RST $28
.endproc

;; Makes room for the interface's system variables between the Spectrum's and the channels, and gives them their first
;; values. If they are there already, only clears <JUST_CREATED>.
;; Errors: Out of memory
;; Also: INSER__ (SPECMD)
.proc InsertVariables
    LD HL,[ChannelsStart]
    LD DE,-(ChannelData + 1) & $FFFF
    ADD HL,DE
    JR C,HasVariables                   ; the channels are higher up: they are there
    LD HL,SetVariables
    PUSH HL                             ; where <HandleEntry> returns to, in the end
    LD HL,[CalculatorStack]             ; the calculator's stack becomes empty
    LD [CalculatorTop],HL
    LD HL,CalculatorCells
    LD [CalculatorMemory],HL

    ; <CallMain> needs the variables, so this calls <MainRom::MakeRoom> by the stack alone.
    CallMakeRoom:
    LD HL,ChannelData-1
    LD BC,INTERFACE_VARIABLES_SIZE
    LD DE,0
    PUSH DE                             ; it's a return from <CallMain>
    LD E,Entry08
    PUSH DE
    LD DE,MainRom::MakeRoom
    PUSH DE
    JP LeaveRom
.endproc

;; Gives the interface's system variables their first values.
.proc SetVariables
    LD HL,FirstValues
    LD BC,FirstValuesEnd-FirstValues
    LD DE,InterfaceFlags
    LDIR
    LD A,1
    LD [Copies],A
    .if VERSION = VERSION_2
    LD [IY+SerialWidth-ErrorNumber],80  ; a printer's line
    LD [IY+SerialColumn-ErrorNumber],0
    .endif
    RET
.endproc

;; The end of <InsertVariables> if the variables are there.
.proc HasVariables
    RES JUST_CREATED,[IY+InterfaceFlags-ErrorNumber]
    RET
.endproc

;; The first values of the system variables from <InterfaceFlags> to <SerialByte>, with the routine <MainRomCall>.
FirstValues:
    .byte 1 << JUST_CREATED
    .word LeaveStatement
    .logicalorg MainRomCall
    LD HL,0                             ; <CallHl>
    CALL 0                              ; <CallAddress>
    LD [CallHl],HL
    RET
    .logicalorg
    .word BAUD_9600
    .byte 1, 0, 0, 0                    ; <OwnStation>, <TransferBorder>, <SerialWaiting> and <SerialByte>
;; The end of <FirstValues>.
FirstValuesEnd:

;; Fills the variables with a statement's operands with $FF, by which this ROM knows which ones it doesn't have.
.proc ClearOperands
    LD HL,NetworkResponse
    LD B,Copies-NetworkResponse
    Next:
    LD [HL],$FF
    INC HL
    DJNZ Next
    RET
.endproc
