; retrocore: style=strict

;; The main loop: a line is typed, and goes into the program or is run; and the report that follows.

;; Lists the program, has a line typed, and puts it in the program or runs it, forever.
;; Also: MAIN_EXEC (SPECROM)
.proc MainLoop
    LD [IY+LowerLines-ErrorNumber],2
    CALL ListForEditor
    ;; Also: MAIN_1 (SPECROM)
    WithoutListing:
    CALL ClearAfterProgram
    ;; Also: MAIN_2 (SPECROM)
    EditAgain:
    LD A,KEYBOARD_STREAM
    CALL OpenChannel
    CALL EditText
    CALL CheckLine                      ; checks the line's syntax
    BIT NO_ERROR,[IY]
    JR NZ,LineIsRight
    BIT USING_K_CHANNEL,[IY+MoreFlags-ErrorNumber]
    JR Z,Report                         ; the line came from a channel that isn't the keyboard's
    LD HL,[EditLine]
    CALL RemoveNumbers                  ; as the check put them in
    LD [IY],ErrorCode::OK
    JR EditAgain
    ;; Also: MAIN_3 (SPECROM)
    LineIsRight:
    LD HL,[EditLine]
    LD [TextPointer],HL
    CALL GetEditedLineNumber            ; the line's number
    LD A,B
    OR C
    JP NZ,StoreLine

    ; It has none: it is run now.
    RST $18
    CP Control::ENTER
    JR Z,MainLoop                       ; it is empty
    BIT SCREEN_USED,[IY+MoreFlags-ErrorNumber]
    CALL NZ,ClearAll
    CALL ClearLowerScreen
    LD A,LINE_0+1
    SUB [IY+PrintColumn+1-ErrorNumber]
    LD [ScrollCount],A                  ; scrolls until a new screen is full, before it asks
    SET RUNNING,[IY+Flags-ErrorNumber]
    LD [IY],ErrorCode::OK
    LD [IY+NewStatement-ErrorNumber],1
    CALL RunEditedLine
.endproc

;; Shows a report: comes here when the program ends, or with an error.
;; Also: MAIN_4 (SPECROM)
.proc Report
    HALT                                ; so that the last key has been read
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    BIT PRINTER_USED,[IY+MoreFlags-ErrorNumber]
    CALL NZ,PrintBuffer
    LD A,[ErrorNumber]
    INC A
    ;; Shows the report A, which is one more than its error's code.
    ;; Also: MAIN_G (SPECROM)
    WithCode:
    PUSH AF
    LD HL,0
    LD [IY+AssignmentFlags-ErrorNumber],H
    LD [IY+ErrorPosition+1-ErrorNumber],H
    LD [FunctionArguments],HL
    LD HL,1                             ; stream 0 is channel K
    LD [Streams+6],HL
    CALL ClearAfterProgram
    RES INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    CALL ClearLowerScreen
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    POP AF
    LD B,A
    CP 10
    JR C,ShowCode
    ADD A,'A'-'0'-10
    ;; Also: MAIN_5 (SPECROM)
    ShowCode:
    CALL PrintDigit
    LD A,' '
    RST $10
    LD A,B
    LD DE,ReportMessages
    CALL PrintMessage
    .if MODEL = MODEL_48K
    XOR A
    LD DE,ReportComma
    .else
    CALL FinishReport                   ; in 128 BASIC it doesn't return
    NOP                                 ; only fills the place of the 48K's longer code
    .endif
    CALL PrintMessage
    LD BC,[LineNumber]
    CALL PrintLineNumber                ; the line, 0 for one without a number
    LD A,':'
    RST $10
    LD C,[IY+StatementNumber-ErrorNumber]
    LD B,0
    CALL PrintLineNumber
    CALL ClearInput
    LD A,[ErrorNumber]
    INC A
    JR Z,Next                           ; OK: CONTINUE stays as it was
    CP ErrorCode::STOP_STATEMENT+1
    JR Z,AfterStatement
    CP ErrorCode::BREAK_INTO_PROGRAM+1
    JR NZ,KeepPlace
    ;; Also: MAIN_6 (SPECROM)
    AfterStatement:
    INC [IY+StatementNumber-ErrorNumber] ; these two go on after the statement

    ; CONTINUE's place is the one to jump to, if there was one, and otherwise this one.
    ;; Also: MAIN_7 (SPECROM)
    KeepPlace:
    LD BC,3
    LD DE,ContinueStatement
    LD HL,NewStatement
    BIT 7,[HL]
    JR Z,Copy
    ADD HL,BC
    ;; Also: MAIN_8 (SPECROM)
    Copy:
    LDDR
    ;; Also: MAIN_9 (SPECROM)
    Next:
    LD [IY+NewStatement-ErrorNumber],$FF
    RES KEY_L_MODE,[IY+Flags-ErrorNumber]
    JP MainLoop::EditAgain
.endproc

;; The reports, from <ErrorCode::OK> on, each one after the byte before it.
ReportMessages:
    .byte LAST_CHARACTER
    Word "OK"
    Word "NEXT without FOR"
    Word "Variable not found"
    Word "Subscript wrong"
    Word "Out of memory"
    Word "Out of screen"
    Word "Number too big"
    Word "RETURN without GOSUB"
    Word "End of file"
    Word "STOP statement"
    Word "Invalid argument"
    Word "Integer out of range"
    Word "Nonsense in BASIC"
    Word "BREAK - CONT repeats"
    Word "Out of DATA"
    Word "Invalid file name"
    Word "No room for line"
    Word "STOP in INPUT"
    Word "FOR without NEXT"
    Word "Invalid I/O device"
    Word "Invalid colour"
    Word "BREAK into program"
    Word "RAMTOP no good"
    Word "Statement lost"
    Word "Invalid stream"
    Word "FN without DEF"
    Word "Parameter error"
    .byte "Tape loading erro"

;; What comes between a report and its line, after the last letter of the last report.
ReportComma:
    .byte 'r' | LAST_CHARACTER
    .byte ','

;; The message at the start, after the last character of <ReportComma>.
CopyrightMessage:
    .byte ' ' | LAST_CHARACTER
    .byte $7F                           ; the copyright sign
    .if MODEL >= MODEL_PLUS2
    Word " 1982 Amstrad              "
    .else
    Word " 1982 Sinclair Research Ltd"
    .endif

;; Reports the error No room for line: the return address while a line goes into the program.
;; Also: REPORT_G (SPECROM)
.proc NoRoomForLine
    LD A,ErrorCode::NO_ROOM_FOR_LINE+1
    LD BC,0
    JP Report::WithCode
.endproc

;; Puts the edited line in the program, or in the place of the one with its number. An empty one only takes that out.
;; In: BC = its number; TextPointer = the text after the number
;; Errors: No room for line
;; Also: MAIN_ADD (SPECROM)
.proc StoreLine
    LD [EditedLine],BC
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
    CALL FindLine
    JR NZ,Insert                        ; there is none with this number
    CALL FindNext
    CALL Reclaim
    ;; Also: MAIN_ADD1 (SPECROM)
    Insert:
    POP BC
    LD A,C
    DEC A
    OR B
    JR Z,Done                           ; only ENTER
    PUSH BC
    INC BC
    INC BC
    INC BC
    INC BC
    DEC HL
    LD DE,[ProgramStart]                ; it stays where it is, though the new line can go there
    PUSH DE
    CALL MakeRoom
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
    ;; Also: MAIN_ADD2 (SPECROM)
    Done:
    POP AF                              ; the return to NoRoomForLine
    JP MainLoop
.endproc

;; The four channels, as <ChannelsStart> has them at first: each the output routine, the input routine, and a letter.
InitialChannels:
    .word PrintCharacter, ReadKey
    .byte 'K'                           ; the keyboard and the lower part of the screen
    .word PrintCharacter, InvalidDevice
    .byte 'S'                           ; the upper part of the screen
    .word InsertCharacter, InvalidDevice
    .byte 'R'                           ; the workspace
    .word PrintCharacter, InvalidDevice
    .byte 'P'                           ; the printer
    .byte CHANNELS_END

;; Reports the error Invalid I/O device: the input routine of a channel without one.
;; Also: REPORT_J (SPECROM)
.proc InvalidDevice
    RST $08
    .byte ErrorCode::INVALID_DEVICE
.endproc

;; The streams from -3 to 3, as <Streams> has them at first: each the distance of its channel from <ChannelsStart>, plus
;; 1.
InitialStreams:
    .word 1                             ; LOWER_STREAM: K
    .word 6                             ; UPPER_STREAM: S
    .word 11                            ; WORKSPACE_STREAM: R
    .word 1, 1                          ; 0 and 1: K
    .word 6                             ; 2: S
    .word 16                            ; 3: P
