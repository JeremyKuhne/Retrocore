; retrocore: style=strict

;; What happens to a line that has been typed: it goes into the program, runs, or is worked out as an expression. The
;; reports are here too.

;; Checks <EditLine>, and stores it, runs it, or shows the expression's value. BASIC's stack is in use.
;; Out: ErrorNumber = $FF, or the error in its syntax
.proc RunEditedLine
    LD HL,MachineFlags
    SET 0,[HL]
    LD [IY],$FF
    LD [IY+LowerLines-ErrorNumber],2
    LD HL,HandleError
    PUSH HL
    LD [ErrorStack],SP
    LD HL,LineChecked
    LD [ErrorRoutine],HL

    ; An expression has no word for a statement at its start.
    CALL GoToLineStart
    CALL IsFunction
    JP Z,ShowExpression
    CP '('
    JP Z,ShowExpression
    CP '-'
    JP Z,ShowExpression
    CP '+'
    JP Z,ShowExpression
    CALL IsNumberFirst
    JP Z,ShowExpression
    CALL UseEditorStack                 ; for <EditorMode>
    LD A,[EditorMode]
    CALL UseBasicStack
    CP CALCULATOR_MODE
    JP NZ,CheckSyntax

    ; The calculator takes only expressions and LET.
    CALL IsLetAlone
    JP Z,CheckSyntax
    POP HL                              ; <HandleError>
    RET
.endproc

;; Goes on when the line's syntax has been checked.
.proc LineChecked
    BIT NO_ERROR,[IY]
    JR NZ,NoError
    RET                                 ; there is an error in it
    NoError:
    LD HL,[EditLine]
    LD [TextPointer],HL
    CallBasic Basic48::GetEditedLineNumber
    LD A,B
    OR C
    JP NZ,StoreLine                     ; it has a number
    RST $18
    CP Control::ENTER
    RET Z                               ; it is empty

    ; A statement to run now. It has the screen to itself.
    CALL ClearUsedScreen
    BIT KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    JR NZ,LowerCleared
    CallBasic Basic48::ClearLowerScreen
    LowerCleared:
    RES KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL UseEditorStack                 ; for the editor's variables
    LD HL,EditorFlags
    BIT EDIT_LOWER,[HL]
    JR NZ,BannerCleared
    INC HL
    LD A,[HL]
    CP BASIC_MODE
    CALL Z,ClearBanner
    BannerCleared:
    CALL UseBasicStack
    LD HL,ScreenFlags
    RES MODE_CHANGED,[HL]
    LD A,25
    SUB [IY+PrintColumn+1-ErrorNumber]
    LD [ScrollCount],A
    SET RUNNING,[IY+Flags-ErrorNumber]
    LD [IY+NewStatement-ErrorNumber],1
    LD HL,GOSUB_END<<8
    PUSH HL
    LD HL,HandleError
    PUSH HL
    LD [ErrorStack],SP
    LD HL,Report
    LD [ErrorRoutine],HL
    JP RunLine
.endproc

;; Shows the report for <ErrorNumber>, when a statement or the program is at an end.
.proc Report
    LD SP,[LastRamByte]
    INC SP
    LD HL,EditorStack
    LD [OtherStack],HL
    HALT
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    LD HL,MachineFlags
    BIT WRITING_FILE,[HL]
    JR Z,FileClosed

    ; A file on the RAM disk was being written when the error came: it ends here.
    CALL UseEditorStack
    LD IX,[NextDiskEntry]
    LD BC,.sizeof(DiskEntry)            ; the entry before the free one
    ADD IX,BC
    CALL CloseDiskFile
    CALL UseBasicStack
    FileClosed:
    LD A,[ErrorNumber]
    INC A
    ;; Shows the report A, which is one more than its error's code.
    WithCode:
    PUSH AF
    LD HL,0
    LD [IY+AssignmentFlags-ErrorNumber],H
    LD [IY+ErrorPosition+1-ErrorNumber],H
    LD [FunctionArguments],HL
    LD HL,1                             ; stream 0 is channel K
    LD [Streams+6],HL
    CallBasic Basic48::ClearAfterProgram
    RES INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    CallBasic Basic48::ClearLowerScreen
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    POP AF
    LD B,A
    CP 10
    JR C,ShowCode
    CP EditorError::MERGE+1
    JR C,Capital
    ADD A,'a'-'0'-(EditorError::MERGE+1)
    JR ShowCode
    Capital:
    ADD A,'A'-'0'-10
    ShowCode:
    CallBasic Basic48::PrintDigit
    LD A,' '
    RST $10
    LD A,B
    CP EditorError::MERGE+1
    JR C,ReportOf48
    SUB EditorError::MERGE+1
    LD B,0
    LD C,A
    LD HL,ReportTexts
    ADD HL,BC
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    CALL PrintText
    JR EndReport
    ReportOf48:
    LD DE,BASIC_REPORTS
    CallBasic Basic48::PrintMessage
    ;; Ends a report, after its text. The other ROM comes here too.
    EndReport:
    XOR A
    LD DE,BASIC_REPORT_COMMA
    CallBasic Basic48::PrintMessage
    LD BC,[LineNumber]                  ; the line, 0 for one without a number
    CallBasic Basic48::PrintLineNumber
    LD A,$3A
    RST $10
    LD C,[IY+StatementNumber-ErrorNumber]
    LD B,0
    CallBasic Basic48::PrintLineNumber
    CallBasic Basic48::ClearInput
    LD A,[ErrorNumber]
    INC A
    JR Z,Next                           ; OK: CONTINUE stays as it was
    CP ErrorCode::STOP_STATEMENT+1
    JR Z,AfterStatement
    CP ErrorCode::BREAK_INTO_PROGRAM+1
    JR NZ,KeepPlace
    AfterStatement:
    INC [IY+StatementNumber-ErrorNumber] ; these two go on after the statement

    ; CONTINUE's place is the one to jump to, if there was one, and otherwise this one.
    KeepPlace:
    LD BC,3
    LD DE,ContinueStatement
    LD HL,NewStatement
    BIT 7,[HL]
    JR Z,Copy
    ADD HL,BC
    Copy:
    LDDR
    Next:
    LD [IY+NewStatement-ErrorNumber],$FF
    RES KEY_L_MODE,[IY+Flags-ErrorNumber]
    LD HL,MachineFlags
    RES KEYPAD_DIGITS,[HL]
    JP ContinueEditor
.endproc

;; Reports the error No room for line: the return address while a line goes into the program.
.proc NoRoomForLine
    LD A,ErrorCode::NO_ROOM_FOR_LINE+1
    LD BC,0
    JP Report::WithCode
.endproc

;; Puts the edited line in the program, or in the place of the one with its number. An empty one only takes that out.
;; In: BC = its number; TextPointer = the text after the number
;; Errors: No room for line
.proc StoreLine
    LD [EditedLine],BC
    CALL UseEditorStack
    LD A,B
    OR C
    JR Z,NumberKept                     ; never: the number isn't 0
    LD [EditedLine],BC
    LD [LastEnteredLine],BC
    NumberKept:
    CALL UseBasicStack
    LD HL,[TextPointer]
    EX DE,HL
    LD HL,NoRoomForLine
    PUSH HL
    LD HL,[WorkspaceStart]
    SCF
    SBC HL,DE
    PUSH HL                             ; the text's length, with ENTER
    LD H,B
    LD L,C
    CallBasic Basic48::FindLine
    JR NZ,Insert                        ; there is none with this number
    CallBasic Basic48::FindNext
    CallBasic Basic48::Reclaim
    Insert:
    POP BC
    LD A,C
    DEC A
    OR B
    JR NZ,NotEmpty                      ; there is more than ENTER

    ; The line is only taken out. The editor goes to the one before it.
    CALL UseEditorStack
    PUSH HL
    LD HL,[EditedLine]
    CALL GetLineBefore
    LD [EditedLine],HL
    POP HL
    CALL UseBasicStack
    JR Done
    NotEmpty:
    PUSH BC
    INC BC
    INC BC
    INC BC
    INC BC
    DEC HL
    LD DE,[ProgramStart]                ; it stays where it is, though the new line can go there
    PUSH DE
    CallBasic Basic48::MakeRoom
    POP HL
    LD [ProgramStart],HL
    POP BC
    PUSH BC
    INC DE                              ; DE = the end of the new line, HL that of the text
    LD HL,[WorkspaceStart]
    DEC HL
    DEC HL
    LDDR
    LD HL,[EditedLine]
    EX DE,HL
    POP BC
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC HL
    LD [HL],E
    DEC HL
    LD [HL],D
    Done:
    POP AF                              ; the return to <NoRoomForLine>
    RET
.endproc

;; Where the texts of the <EditorError> reports are.
ReportTexts:
    .word MergeErrorText, WrongFileTypeText, CodeErrorText, TooManyBracketsText, FileExistsText, InvalidNameText
    .word NoFileText, NoFileText, InvalidDeviceText, InvalidBaudRateText, InvalidNoteText, NumberTooBigText
    .word NoteOutOfRangeText, OutOfRangeText, TooManyTiedNotesText
    .word CopyrightText                 ; for the error that PLAY makes with more than eight strings

;; The report a.
MergeErrorText:
    Word "MERGE error"

;; The report b.
WrongFileTypeText:
    Word "Wrong file type"

;; The report c.
CodeErrorText:
    Word "CODE error"

;; The report d.
TooManyBracketsText:
    Word "Too many brackets"

;; The report e.
FileExistsText:
    Word "File already exists"

;; The report f.
InvalidNameText:
    Word "Invalid name"

;; The reports g and h.
NoFileText:
    Word "File does not exist"

;; The report i.
InvalidDeviceText:
    Word "Invalid device"

;; The report j.
InvalidBaudRateText:
    Word "Invalid baud rate"

;; The report k.
InvalidNoteText:
    Word "Invalid note name"

;; The report l.
NumberTooBigText:
    Word "Number too big"

;; The report m.
NoteOutOfRangeText:
    Word "Note out of range"

;; The report n.
OutOfRangeText:
    Word "Out of range"

;; The report o.
TooManyTiedNotesText:
    Word "Too many tied notes"

;; The message at the start.
CopyrightText:
    .if MODEL = MODEL_PLUS2
    .byte $7F, "1986, "                 ; the copyright sign
    .byte $7F, "1982 Amstrad Consumer", Control::ENTER
    Word "              Electronics plc"
    .else
    .byte $7F                           ; the copyright sign
    Word " 1986 Sinclair Research Ltd"
    .endif
