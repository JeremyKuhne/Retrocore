; retrocore: style=strict

;; BASIC's start and its prompt, with EDIT, AUTO, NEW and CLEAR.

.scope Prompt continued

;; The start of an upper ROM: its type, mark, version and modification, its name's address and its entries.
Header:
    .byte ROM_FOREGROUND | ROM_ON_BOARD
.if MODEL = 464
    .byte 1, 0, 0
.elseif MODEL = 664
    .byte 1, 1, 0
.else
    .byte 1, 2, 0
.endif
    .word Name

;; Starts BASIC. The firmware comes here after a reset, or after `|BASIC`.
;; In: DE = the first byte that is free; HL = the last one; BC = the end of the memory for ROMs
.proc Start
    LD SP,STACK_TOP
    CALL Kernel::WalkRoms               ; the other ROMs take their memory from both ends
    CALL Memory::Initialize
    JP C,0                              ; there isn't enough
.if MODEL = 464
    LD HL,Hooks::BeforePrompt-1
    LD [HL],0
    LD B,HOOKS*3
    NextHook:
    INC HL
    LD [HL],$C9                         ; `RET`
    DJNZ NextHook
.else
    XOR A
    LD [PackSpaces],A
.endif

    ; The sign-on message, and the start of the memory and the variables.
    LD HL,SignOn
.if MODEL = 464
    CALL Streams::SetDefaultWidth
    XOR A
    LD [PackSpaces],A
.else
    CALL Streams::ShowSignOn
.endif
    CALL Statements::SetDirect
    CALL Errors::Clear
    CALL Math::ResetRandom
    CALL StopAutomatic
    CALL EraseAll
    LD DE,240                           ; all characters after these can have shapes of the program's own
    CALL Memory::MakeCharacters
    JR ShowReady
.endproc

.if MODEL = 464

SignOn:
    .byte " BASIC 1.0", Ascii::LF, Ascii::LF, 0

.else

SignOn:
    .byte " BASIC 1.1", Ascii::LF, Ascii::LF, 0

.endif

;; The ROM's name, for `|BASIC`.
Name:
    .byte "BASI", 'C' | $80
    .byte 0

;; EDIT: puts a line of the program into the line editor.
;; In: HL = the statement's text
.proc Edit
    CALL Arguments::GetLineNumber
    RET NZ
    ;; After a syntax error the line comes here too, in DE.
    EditLine:
    LD SP,STACK_TOP
    CALL Program::FindLine              ; HL = the line
    CALL Listing::ToText
    CALL Console::EditLine
    JR C,ShowReady::UseLine             ; not left with ESC
    ; Falls into ShowReady.
.endproc

.if MODEL = 464

.proc ShowReady
    CALL Hooks::BeforePrompt
    LD SP,STACK_TOP
    CALL ResetExpressions
    CALL Statements::GetLineNumber
    CALL C,Sound::Hold                  ; a program ended: its sounds wait
    CALL Keyboard::DisarmBreak
    CALL Streams::StartLine
    LD A,[Loading::IsProtected]
    OR A
    CALL NZ,EraseAll                    ; a protected program is erased
    LD A,[Errors::Number]
    SUB Error::SYNTAX
    JR NZ,Show
    LD [Errors::Number],A
    CALL Errors::GetLine
    EX DE,HL                            ; DE = the line with the syntax error
    JR C,Edit::EditLine
    Show:
    LD HL,Ready
    CALL Streams::ShowText
    ReadLine:
    CALL Statements::SetDirect
    NextLine:
    LD A,[IsAutomatic]
    OR A
    JR Z,ReadTyped
    CALL ReadAutomaticLine
    JR NC,ShowReady                     ; ESC ended AUTO
    LD A,[HL]
    OR A
    JR Z,NextLine

    ; An empty line is ignored in AUTO, which goes on with the next number.
    CALL Program::PutLine
    CALL ResetRun
    JR NextLine
    ReadTyped:
    CALL Console::ReadLine
    JR NC,ReadTyped
    CALL Streams::NewLine
    ;; Puts a line with a number into the program, and runs one without.
    UseLine:
    CALL Program::PutTypedLine
    JR NC,RunDirectly                   ; no line number
    CALL NZ,ResetRun
    JR ReadLine
    RunDirectly:
    CALL Tokenizer::Tokenize
    CALL Streams::ArmBreak
    DEC HL
    JP Statements::Run
.endproc

.else

;; Goes back to the direct mode, at the end of a program and after an error, and reads lines.
.proc ShowReady
    LD SP,STACK_TOP
    CALL ResetExpressions
    CALL Statements::GetLineNumber
    CALL C,Sound::Hold                  ; a program ended: its sounds wait
    CALL Streams::IgnoreBreak           ; ESC does nothing here
    CALL Streams::StartLine
    LD A,[Loading::IsProtected]
    OR A
    CALL NZ,EraseAll                    ; a protected program is erased
    LD A,[Errors::Number]
    SUB Error::SYNTAX
    JR NZ,Show
    LD [Errors::Number],A
    CALL Errors::GetLine
    EX DE,HL                            ; DE = the line with the syntax error
    JR C,Edit::EditLine
    Show:
    LD HL,Ready
    CALL Streams::ShowText
    ReadLine:
    CALL Statements::SetDirect
    NextLine:
    LD A,[IsAutomatic]
    OR A
    JR Z,ReadTyped
    CALL ReadAutomaticLine
    JR NC,ShowReady                     ; ESC ended AUTO

    ; A line with nothing after its number is ignored in AUTO, unless the program has a line with that number, which it
    ; deletes.
    CALL Statements::SkipBlanks
    CALL Reading::ReadLineNumber
    JR NC,LineIsRead
    CALL Statements::SkipBlanks
    OR A
    SCF
    CALL Z,Program::TryLine
    JR NC,NextLine                      ; the line isn't in the program
    LineIsRead:
    CALL NC,StopAutomatic
    LD HL,Console::InputLine
    JR UseLine
    ReadTyped:
    CALL Console::ReadLine
    JR NC,ReadTyped
    CALL Streams::NewLine
    ;; Puts a line with a number into the program, and runs one without.
    UseLine:
    CALL Statements::SkipBlanks
    OR A
    JR Z,ReadLine
    CALL Reading::ReadLineNumber
    JR NC,RunDirectly                   ; no line number
    CALL Strings::CopyFromProgram       ; the strings in the program's lines move out before the lines do
    CALL Program::PutLine
    CALL ResetRun
    JR ReadLine
    RunDirectly:
    CALL Tokenizer::Tokenize
    CALL Streams::LetBreak
    DEC HL
    JP Statements::Run
.endproc

.endif

Ready:
    .byte "Ready", Ascii::LF, 0

;; Ends AUTO.
;; Keeps: BC, DE, HL, IX, IY
.proc StopAutomatic
    XOR A
    JR SetIsAutomatic
.endproc

;; Starts AUTO.
;; In: HL = the next line number
;; Keeps: BC, DE, HL, IX, IY
.proc SetAutomatic
    LD [AutomaticLine],HL
    LD A,$FF
    ; Falls into SetIsAutomatic.
.endproc

;; In: A = not 0 for AUTO
;; Keeps: A, BC, DE, HL, IX, IY
.proc SetIsAutomatic
    LD [IsAutomatic],A
    RET
.endproc

;; AUTO: gives the numbers of the lines that are typed.
.proc Auto
    LD DE,10
    JR Z,HasStart
    CP ','
    HasStart:
    CALL NZ,Arguments::GetLineNumber
    PUSH DE
    LD DE,10
    CALL Statements::SkipComma
    CALL C,Arguments::GetLineNumber
    CALL Statements::ExpectEnd
    EX DE,HL
    LD [AutomaticStep],HL
    POP HL
    CALL SetAutomatic
    POP BC                              ; the caller's address
    JP ShowReady::ReadLine
.endproc

;; Reads a line for AUTO. Its number is in the line editor, or on the 464 on the screen before it.
;; Out: carry = set and the line is in <Console::InputLine>; carry = clear after ESC, which ends AUTO
.proc ReadAutomaticLine
    LD HL,[AutomaticLine]
.if MODEL = 464
    PUSH HL
    CALL Formatting::ShowInteger
    POP DE
    CALL Program::TryLine
    LD A,'*'                            ; the line is there already
    JR C,ShowMark
    LD A,' '
    ShowMark:
    CALL Streams::WriteCharacter
    CALL StopAutomatic
    CALL Console::ReadLine
    RET NC
    CALL Streams::NewLine
.else
    EX DE,HL
    PUSH DE
    CALL Listing::GetLineText
    CALL StopAutomatic
    CALL Console::EditLine
    POP DE                              ; the line's number
    RET NC
.endif
    PUSH HL
    LD HL,[AutomaticStep]
    ADD HL,DE
    CALL NC,SetAutomatic                ; no more lines after 65535
    POP HL
    SCF
    RET
.endproc

;; NEW: erases the program and the variables.
.proc New
    RET NZ
    CALL EraseAll
    JP ShowReady
.endproc

;; CLEAR: erases the variables. On the 664 and 6128, CLEAR INPUT forgets the keys that were typed.
.proc Clear
.if MODEL != 464
    CP Token::INPUT
    JR Z,Input
.endif
    PUSH HL
    CALL EraseVariables
    CALL ResetPeripherals
    CALL ResetRun
    POP HL
    RET
.if MODEL != 464
    Input:
    CALL Statements::GetNext
    JP Keyboard::Flush
.endif
.endproc

;; Erases the program and everything else in BASIC's memory.
.proc EraseAll
    LD HL,[Memory::Bottom]
    EX DE,HL
    LD HL,[Memory::Top]
    CALL Helpers::GetDistance           ; BC = the size
    LD H,D
    LD L,E
    INC DE
    XOR A
    LD [HL],A
    LDIR
    LD [Loading::IsProtected],A
.if MODEL = 464
    CALL Program::Erase
    CALL EraseVariables
.else
    CALL Variables::Erase
.endif
    CALL ResetProgram
    ; Falls into ResetPeripherals.
.endproc

;; Leaves the files, and goes on with <ResetAngles>.
;; Keeps: BC, DE
.proc ResetPeripherals
    CALL Files::Abandon
    ; Falls into ResetAngles.
.endproc

;; Sets RAD, and goes on with <ResetExpressions>.
;; Keeps: BC, DE, IX, IY
.proc ResetAngles
    XOR A
    CALL Math::SetAngleUnit
    ; Falls into ResetExpressions.
.endproc

;; Forgets the strings of an expression and the DEF FNs that were being worked out, and selects stream 0.
;; Keeps: BC, DE, IX, IY
.proc ResetExpressions
    CALL Strings::ForgetTemporaries
    CALL Variables::ForgetCalls
    JP Streams::SelectScreen
.endproc

;; Ends TRON and AUTO, and erases the program.
.proc ResetProgram
    CALL Statements::Troff
    CALL StopAutomatic
.if MODEL = 464
    CALL Print::ResetZone
    CALL Program::Erase
    CALL Variables::SetNone
    ; Falls into ResetRun.
.else
    CALL EraseProgram
    ; Falls into EraseVariables.
.endif
.endproc

.if MODEL != 464

;; Erases the variables and strings, and sets DEFREAL A-Z.
;; Keeps: BC, D, HL, IX, IY
.proc EraseVariables
    PUSH BC
    PUSH HL
    CALL Memory::EraseStrings
    CALL Variables::Erase
    CALL Variables::SetDefaultTypes
    CALL Program::ForgetVariables
    POP HL
    POP BC
    RET
.endproc

;; Erases the program, and goes on with <ResetRun>.
.proc EraseProgram
    CALL Print::ResetZone
    CALL Program::Erase
    ; Falls into ResetRun.
.endproc

.endif

;; Gets everything ready for a program to run, or after a change of the program: no CONT, no error handler, no events,
;; no FOR, GOSUB or WHILE, and RESTORE.
.proc ResetRun
    CALL Errors::NoHandler
    CALL Errors::NoContinue
    CALL Events::Reset
    CALL Memory::ResetStack
    CALL Variables::ForgetFunctions
    JP Data::Restore
.endproc

.if MODEL = 464

;; Erases the variables and strings, and sets DEFREAL A-Z.
;; Keeps: BC, D, HL, IX, IY
.proc EraseVariables
    PUSH BC
    PUSH HL
    CALL Memory::EraseStrings
    CALL Variables::Erase
    CALL Variables::SetDefaultTypes
    CALL Program::ForgetVariables
    POP HL
    POP BC
    RET
.endproc

.endif

.if MODEL = 664

    .byte $8F, $C7, $C7                 ; not used

.endif

.endscope
