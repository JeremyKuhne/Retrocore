; retrocore: style=strict

;; BASIC's memory, from <Memory::Bottom> to <Memory::Top>: the line that was typed as tokens, the program, the
;; variables, the arrays, free bytes, and the strings at the top. The buffers of the files and the shapes of the
;; program's own characters lie above <Memory::Top>. The stack for expressions and loops is elsewhere, at
;; <Memory::Stack>.

.scope Memory continued

;; Sets BASIC's memory up at the start.
;; In: DE = the first free byte; HL = the last one
;; Out: carry = set if there is too little
;; Keeps: IX, IY
.proc Initialize
    LD BC,Prompt::PackSpaces            ; BASIC's variables start there
    CALL Helpers::CompareBc
    RET NC
    LD [Top],HL
    LD [StringsTop],HL
    LD [TopAtStart],HL
    EX DE,HL
    LD [Bottom],HL
    LD BC,TOKENS_SIZE
    ADD HL,BC
    RET C
    LD [BeforeProgram],HL
    EX DE,HL
    INC HL
.if MODEL = 464
    OR A
.endif
    SBC HL,DE
    RET C
    LD A,H
.if MODEL = 464
    CP 4
    RET C
    XOR A
    LD [Buffers::Flags],A
.else
    CP 4                                ; it has to have at least 1K
    RET C
    CALL ForgetBuffers
    LD [IsVariablesAtTop],A
.endif
    RET
.endproc

.if MODEL = 464

;; MEMORY: sets HIMEM.
.proc MemoryStatement
    CALL Strings::CollectGarbage
    CALL Arguments::GetAddress
    PUSH HL
    CALL SetTop
    CALL ReleaseUnusedBuffers
    LD [Top],HL
    POP HL
    RET
.endproc

.else

;; MEMORY: sets HIMEM.
.proc MemoryStatement
    CALL Arguments::GetAddress
    PUSH HL
    LD HL,[TopAtStart]
    CALL Helpers::CompareDe
    JR C,TestRaise::IsFull              ; more than there was at the start
    INC DE
    CALL CompareTop
    CALL C,TestRaise                    ; if HIMEM goes up
    EX DE,HL
    CALL SetTop
    LD HL,[Buffers::Place]
    LD [Buffers::TopWithout],HL
    POP HL
    RET
.endproc

.endif

.if MODEL != 464

;; Raises an error if HIMEM can't go up, because the program's own characters or the buffers are in the way. Buffers
;; that no file uses go away instead.
;; In: DE = the new HIMEM and 1
;; Keeps: DE, IX, IY
.proc TestRaise
    CALL Text::GetMatrixTable
    LD BC,[Top]
    CALL C,CompareFromBc
    JR C,IsFull
    LD HL,[Buffers::Place]
    DEC HL
    CALL CompareFromBc
    RET NC                              ; not in the way
    LD A,[Buffers::Flags]
    OR A
    RET Z
    CP IS_ALLOCATED
    JP Z,ForgetBuffers
    IsFull:
    JP RaiseMemoryFull
.endproc

.endif

.if MODEL = 464

;; Raises an error if a file that LOAD puts somewhere would overwrite BASIC's memory.
;; In: DE = the first byte; BC = the length
;; Keeps: BC, IX, IY
.proc TestLoad
    PUSH DE
    LD HL,[Bottom]
    EX DE,HL
    LD HL,[Top]
    CALL Helpers::Subtract              ; HL = the size of BASIC's memory less 1
    EX [SP],HL                          ; HL = the first byte
    CALL Helpers::Subtract
    POP DE                              ; the size of BASIC's memory less 1
    INC DE
    CALL Helpers::CompareDe
    JR C,IsFull
    DEC HL
    ADD HL,BC
    RET NC
    IsFull:
    JP RaiseMemoryFull
.endproc

.else

;; Raises an error if a file that LOAD puts somewhere would overwrite BASIC's memory. Buffers in its way are forgotten,
;; or, if they are right above HIMEM, HIMEM will be below the file when they go away.
;; In: DE = the first byte; BC = the length
;; Keeps: IX, IY
.proc TestLoad
    PUSH DE
    EX DE,HL
    ADD HL,BC
    DEC HL
    LD BC,[Bottom]
    EX [SP],HL
    EX DE,HL
    LD HL,[Top]
    CALL CompareFromBc                  ; carry set: the first byte is outside BASIC's memory
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    CALL C,CompareFromBc                ; and the last one too
    JR NC,TestRaise::IsFull
    LD BC,[Buffers::Place]
    LD HL,BUFFER_SIZE*2-1
    ADD HL,BC
    CALL CompareFromBc
    POP DE
    CALL C,CompareFromBc
    RET C                               ; both are outside the buffers
    EX DE,HL
    LD D,B
    LD E,C
    CALL CompareTop
    JP NZ,ForgetBuffers                 ; not right above HIMEM: the buffers are forgotten
    LD [Buffers::TopWithout],HL
    RET
.endproc

.endif

.if MODEL != 464

;; Compares HL with DE in a memory that starts at BC and goes around.
;; Out: carry = set if HL comes first
;; Keeps: BC, DE, HL, IX, IY
.proc CompareFromBc
    PUSH DE
    PUSH HL
    OR A
    SBC HL,BC
    EX DE,HL
    OR A
    SBC HL,BC
    EX DE,HL
    JR CompareTop::Compare
.endproc

;; Compares the byte after <Top> with DE.
;; Out: carry = set if it is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
.proc CompareTop
    PUSH DE
    PUSH HL
    LD HL,[Top]
    INC HL
    Compare:
    CALL Helpers::CompareDe
    POP HL
    POP DE
    RET
.endproc

.endif

;; Out: BC = the size of the strings
;; Keeps: A, DE, HL, IX, IY
.proc GetStringsSize
    PUSH DE
    PUSH HL
    LD HL,[Strings]
    EX DE,HL
    LD HL,[StringsTop]
    CALL Helpers::GetDistance
    POP HL
    POP DE
    RET
.endproc

;; Adds BC to <ProgramEnd>, and to what follows it.
;; In: BC = the bytes that the program has grown by, or a negative number
;; Keeps: BC, DE, IX, IY
.proc GrowProgram
    LD HL,[ProgramEnd]
    ADD HL,BC
    LD [ProgramEnd],HL
.if MODEL != 464
    LD A,[IsVariablesAtTop]             ; the variables are elsewhere
    OR A
    RET NZ
.endif
    ; Falls into MoveVariables.
.endproc

;; Adds BC to <Variables> and to what follows it.
;; Keeps: A, BC, DE, IX, IY
.proc MoveVariables
    LD HL,[Variables]
    ADD HL,BC
    LD [Variables],HL
    ; Falls into MoveArrays.
.endproc

;; Adds BC to <Arrays> and to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
.proc MoveArrays
    LD HL,[Arrays]
    ADD HL,BC
    LD [Arrays],HL
    ; Falls into MoveArraysEnd.
.endproc

;; Adds BC to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
.proc MoveArraysEnd
    LD HL,[ArraysEnd]
    ADD HL,BC
    LD [ArraysEnd],HL
    RET
.endproc

.if MODEL = 464

;; Moves the variables and arrays right below the strings, so that the program can grow without moving them.
;; Out: BC = their size; DE = the size of the variables without the arrays
;; Keeps: IX, IY
.proc PutVariablesAtTop
    LD HL,[Variables]
    EX DE,HL
    LD HL,[Arrays]
    CALL Helpers::Subtract
    PUSH HL
    LD HL,[ArraysEnd]
    CALL Helpers::GetDistance
    PUSH BC
    LD HL,[Strings]
    EX DE,HL
    LD HL,[ArraysEnd]
    DEC HL
    LD A,B
    OR C
    CALL NZ,Helpers::CopyDown
    EX DE,HL
    LD [Strings],HL
    POP BC
    POP DE
    JP Variables::SetNone
.endproc

.elseif MODEL = 664

;; Moves the variables and arrays right below the strings, so that the program can grow without moving them each time.
;; Keeps: IX, IY
.proc PutVariablesAtTop
    CALL GetFree
    LD B,H
    LD C,L
    LD HL,[ProgramEnd]
    EX DE,HL
    CALL MakeRoomForVariables
    LD A,$FF
    JR PutVariablesBack::Set
.endproc

.else

;; Moves the variables and arrays right below the strings, so that the program can grow without moving them each time.
;; Keeps: IX, IY
.proc PutVariablesAtTop
    CALL GetFree
    LD B,H
    LD C,L
    LD HL,[ProgramEnd]
    EX DE,HL
    CALL MakeRoomInAll
    LD A,$FF
    LD [IsVariablesAtTop],A
    JR MoveVariables
.endproc

.endif

.if MODEL = 464

;; Moves the variables and arrays back to the program's end.
;; In: BC, DE = what <PutVariablesAtTop> gave
;; Keeps: IX, IY
.proc PutVariablesBack
    LD HL,[ProgramEnd]
    LD [Variables],HL
    EX DE,HL
    ADD HL,DE
    LD [Arrays],HL
    LD HL,[Strings]
    INC HL
    LD A,B
    OR C
    CALL NZ,Helpers::CopyUp
    DEC HL
    LD [Strings],HL
    EX DE,HL
    LD [ArraysEnd],HL
    RET
.endproc

.elseif MODEL = 664

;; Moves the variables and arrays back to the program's end, if they are at the top.
;; Keeps: IX, IY
.proc PutVariablesBack
    LD HL,[ProgramEnd]
    EX DE,HL
    LD HL,[Variables]
    CALL Helpers::GetDistance
    CALL RemoveBytes
    XOR A
    Set:
    LD [IsVariablesAtTop],A
    JP MoveVariables
.endproc

.else

;; Moves the variables and arrays back to the program's end, if they are at the top.
;; Keeps: IX, IY
.proc PutVariablesBack
    XOR A
    LD [IsVariablesAtTop],A
    LD HL,[ProgramEnd]
    EX DE,HL
    LD HL,[Variables]
    CALL Helpers::GetDistance
    CALL RemoveBytes
    JR MoveVariables
.endproc

.endif

;; Empties <Stack>. Its first byte is 0, as the size of no frame.
;; Keeps: BC, DE, IX, IY
.proc ResetStack
.if MODEL = 464
    PUSH AF
    PUSH HL
.endif
    LD HL,Stack
    LD [StackPointer],HL
    LD A,1
    CALL Allocate
    LD [HL],0
.if MODEL = 464
    POP HL
    POP AF
    RET
.else
    INC HL
    ; Falls into SetStack.
.endif
.endproc

.if MODEL != 464

;; Sets the top of <Stack> for the statement, and for an error in it.
;; In: HL = the first free byte
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc SetStack
    LD [Statements::StackAtStart],HL
    JR Release::SetPointer
.endproc

.endif

;; Takes bytes from <Stack>.
;; In: A = how many
;; Out: HL = the first of them, which is the first free byte now
;; Keeps: BC, DE, IX, IY
.proc Release
    LD HL,[StackPointer]
    CPL
    INC A
    RET Z
    ADD A,L
    LD L,A
    LD A,$FF
    ADC A,H
    LD H,A
    SetPointer:
    LD [StackPointer],HL
    RET
.endproc

;; Puts bytes on <Stack>.
;; In: A = how many
;; Out: HL = the first of them; carry clear
;; Keeps: BC, DE, IX, IY
.proc Allocate
    LD HL,[StackPointer]
    PUSH HL
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    LD [StackPointer],HL
    LD A,<-(Stack+STACK_SIZE-3)
    ADD A,L
    LD A,>-(Stack+STACK_SIZE-3)
    ADC A,H
    POP HL
    RET NC
    CALL ResetStack
    JP RaiseMemoryFull
.endproc

.proc EraseStrings
    LD HL,[StringsTop]
    LD [Strings],HL
    RET
.endproc

.if MODEL = 464

;; Makes room for a string below the others. It collects the garbage if there isn't enough.
;; In: A = the length
;; Out: DE = the string's place
.proc AllocateString
    CPL
    LD C,A
    LD B,$FF
    INC BC                              ; BC = the length, negative
    CALL TryString
    RET NC
    CALL Strings::CollectGarbage
    CALL TryString
    RET NC
    LD E,Error::STRING_SPACE_FULL
    JP Errors::Raise
.endproc

.else

;; Makes room for a string below the others, with its length in two bytes before it. It collects the garbage if there
;; isn't enough.
;; In: C = the length
;; Out: HL = the string's place; BC = its length
;; Keeps: IX, IY
.proc AllocateString
    LD B,0
    Again:
    LD HL,[ArraysEnd]
    EX DE,HL
    LD HL,[Strings]
    OR A
    SBC HL,BC
    DEC HL                              ; and two bytes for the length
    DEC HL
    CALL Helpers::CompareDe
    JR NC,Fits
    CALL Strings::CollectGarbage
    JR C,Again                          ; there were bytes to win
    CALL Errors::RaiseInline
    .byte Error::STRING_SPACE_FULL
    Fits:
    LD [Strings],HL
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    RET
.endproc

.endif

.if MODEL = 464

;; In: BC = the length, negative
;; Out: carry = clear and DE = the string's place; carry = set if there isn't enough room
;; Keeps: BC, IX, IY
.proc TryString
    LD HL,[ArraysEnd]
    EX DE,HL
    LD HL,[Strings]
    ADD HL,BC
    CALL Helpers::CompareDe
    RET C
    LD [Strings],HL
    INC HL
    EX DE,HL
    RET
.endproc

.proc MakeRoomInAll
    LD HL,[ArraysEnd]
    ; Falls into MakeRoom.
.endproc

.elseif MODEL = 664

.proc MakeRoomInAll
    LD A,[IsVariablesAtTop]
    OR A
    LD HL,[ProgramEnd]
    JR NZ,MakeRoom
    ; Falls into MakeRoomForVariables.
.endproc

.else

.proc MakeRoomInAll
    CALL GetEnd
    ; Falls into MakeRoom.
.endproc

.endif

.if MODEL = 664

;; Moves a part of the memory up, up to the end of the arrays.
;; In: DE = where the room has to be; BC = how much
;; Out: HL = the new end
;; Keeps: BC, DE, IX, IY
.proc MakeRoomForVariables
    LD HL,[ArraysEnd]
    ; Falls into MakeRoom.
.endproc

.endif

;; Moves a part of the memory up, up to the end of the arrays, or of the program while the variables are at the top.
;; In: DE = where the room has to be; BC = how much; HL = the end of what moves, for <MakeRoom>
;; Out: HL = the new end
;; Keeps: BC, DE
.proc MakeRoom
    PUSH BC
    PUSH DE
    PUSH DE
    PUSH HL
.if MODEL = 464
    CALL TestRoom
    JP C,RaiseMemoryFull
.else
    ADD HL,BC
    JR C,IsFull
    EX DE,HL
    Test:
    CALL GetLimit
    CALL Helpers::CompareDe
    JR NC,Fits
    CALL Strings::CollectGarbage
    JR C,Test
    IsFull:
    JP RaiseMemoryFull
    Fits:
.endif
    POP HL
    POP BC
    PUSH DE
    LD A,L
    SUB C
    LD C,A
    LD A,H
    SBC A,B
    LD B,A
    DEC HL
    DEC DE
.if MODEL = 464
    OR C
    CALL NZ,Helpers::CopyDown
.else
    CALL Helpers::CopyDown
.endif
    POP HL
    POP DE
    POP BC
    RET
.endproc

.if MODEL = 464

;; Finds if a part of the memory can move up below the strings, and collects the garbage if it can't.
;; In: HL = its end; BC = how much
;; Out: carry = clear and DE = its new end; carry = set if it doesn't fit
;; Keeps: BC
.proc TestRoom
    ADD HL,BC
    RET C
    EX DE,HL
    CALL CompareStrings
    RET NC
    CALL Strings::CollectGarbage
    ; Falls into CompareStrings.
.endproc

.proc CompareStrings
    LD HL,[Strings]
    JP Helpers::CompareDe
.endproc

.endif

.if MODEL = 664

;; Removes bytes, and moves what follows down.
;; In: DE = the first of them; BC = how many
;; Out: BC = how many, negative
;; Keeps: IX, IY
.proc RemoveBytes
    PUSH BC
    PUSH DE
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    LD HL,[ArraysEnd]
    CALL Helpers::GetDistance
    EX DE,HL
    POP DE
    CALL Helpers::CopyIfAny
    POP DE
    LD HL,0
    JP Helpers::GetDistance
.endproc

.elseif MODEL = 6128

;; Removes bytes, and moves what follows down.
;; In: DE = the first of them; BC = how many
;; Out: BC = how many, negative
;; Keeps: IX, IY
.proc RemoveBytes
    PUSH BC
    PUSH DE
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL GetEnd
    CALL Helpers::GetDistance
    EX DE,HL
    POP DE
    CALL Helpers::CopyIfAny
    POP DE
    LD HL,0
    JP Helpers::GetDistance
.endproc

.endif

; retrocore: ignore=keeps:A -- <Helpers::Subtract> gives it back on the 464
;; Out: HL = the size of the free memory; DE = <ArraysEnd>
;; Keeps: A, IX, IY
.proc GetFree
    LD HL,[ArraysEnd]
    EX DE,HL
    LD HL,[Strings]
.if MODEL = 464
    JP Helpers::Subtract
.else
    OR A
    SBC HL,DE
    RET
.endif
.endproc

.if MODEL != 464

;; Out: HL = where what grows has to end
;; Keeps: BC, DE, IX, IY
.proc GetLimit
    LD A,[IsVariablesAtTop]
    OR A
    LD HL,[Strings]
    RET Z
    LD HL,[Variables]
    DEC HL
    RET
.endproc

.endif

.if MODEL = 6128

;; Out: HL = the end of what moves when something grows
;; Keeps: BC, DE, IX, IY
.proc GetEnd
    LD A,[IsVariablesAtTop]
    OR A
    LD HL,[ArraysEnd]
    RET Z
    LD HL,[ProgramEnd]
    RET
.endproc

.endif

;; Gives the buffer for the input file, and makes both buffers if there are none.
;; Out: DE = the buffer
;; Keeps: BC, HL
.proc GetInputBuffer
    LD DE,0<<8|USES_INPUT
    JR MakeBuffers::Get
.endproc

.if MODEL != 464

;; Gives the buffer for the output file, and makes both buffers if there are none.
;; Out: DE = the buffer
;; Keeps: BC, HL, IX, IY
.proc GetOutputBuffer
    LD DE,>BUFFER_SIZE<<8|USES_OUTPUT
    JR MakeBuffers::Get
.endproc

.endif

;; Makes the files' buffers if there are none. The 464 also marks the output's as used.
;; Out: DE = the output's buffer
;; Keeps: BC, HL
.proc MakeBuffers
.if MODEL = 464
    LD DE,>BUFFER_SIZE<<8|USES_OUTPUT
.else
    LD DE,>BUFFER_SIZE<<8
.endif
    Get:
    PUSH BC
    PUSH HL
.if MODEL = 464
    LD HL,Buffers::Flags
    LD A,[HL]
.else
    LD A,[Buffers::Flags]
.endif
    OR A
    JR NZ,HasBuffers
    PUSH DE
.if MODEL = 464
    PUSH HL
    LD HL,2*BUFFER_SIZE
    LD BC,0
    CALL AllocateTop
    LD [Buffers::Place],HL
    EX DE,HL
    LD HL,[TopAtStart]
    LD [Buffers::TopWithout],HL
    EX DE,HL
    LD [TopAtStart],HL
    POP HL
.else
    LD HL,[Top]
    INC HL
    LD [Buffers::TopWithout],HL
    LD DE,-2*BUFFER_SIZE & $FFFF
    ADD HL,DE
    JP NC,RaiseMemoryFull
    CALL SetTop
    LD [Buffers::Place],HL
.endif
    POP DE
    LD A,IS_ALLOCATED
    HasBuffers:
    OR E
.if MODEL = 464
    LD [HL],A
    LD HL,[Buffers::Place]
    INC HL
.else
    LD HL,[Buffers::Place]
.endif
    LD E,0
    ADD HL,DE
    EX DE,HL
    POP HL
    POP BC
.if MODEL = 464
    RET
.else
    JR ForgetBuffers::SetFlags
.endif
.endproc

;; The input file doesn't need its buffer any more.
;; Keeps: HL
.proc ReleaseInputBuffer
    LD A,<~USES_INPUT
    JR ReleaseUnusedBuffers::Release
.endproc

;; The output file doesn't need its buffer any more.
;; Keeps: HL
.proc ReleaseOutputBuffer
    LD A,<~USES_OUTPUT
    JR ReleaseUnusedBuffers::Release
.endproc

;; Gives the buffers' memory back if no file uses them and they are right above HIMEM.
;; Keeps: HL
.proc ReleaseUnusedBuffers
    LD A,$FF
    Release:
.if MODEL = 464
    PUSH BC
    PUSH DE
.endif
    PUSH HL
    LD HL,Buffers::Flags
    AND [HL]
    LD [HL],A
    CP IS_ALLOCATED
.if MODEL = 464
    JR NZ,ForgetBuffers::Return
    LD HL,[Buffers::Place]
    EX DE,HL
    LD HL,2*BUFFER_SIZE
    CALL ReleaseTop
    JR NZ,ForgetBuffers::Return
.else
    JR NZ,Return
    LD HL,[Buffers::Place]
    EX DE,HL
    CALL CompareTop
    JR Z,AreAtTop
    Return:
    POP HL
    RET
    AreAtTop:
    LD HL,[Buffers::TopWithout]
    CALL SetTop
    POP HL
.endif
    ; Falls into ForgetBuffers.
.endproc

.proc ForgetBuffers
    XOR A
.if MODEL = 464
    LD [Buffers::Flags],A
    LD HL,[Buffers::TopWithout]
    LD [TopAtStart],HL
    Return:
    POP HL
    POP DE
    POP BC
.else
    SetFlags:
    LD [Buffers::Flags],A
.endif
    RET
.endproc

;; SYMBOL: gives a character another shape; SYMBOL AFTER sets how many can have one.
.proc Symbol
    CP Token::AFTER
    JR Z,SymbolAfter
    CALL Arguments::GetByte
    LD C,A
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
    LD B,ROWS
    Next:
    CALL Arguments::GetByte
    HasRow:
    PUSH AF
    DEC B
    JR Z,HasRows
    CALL Statements::SkipComma
    JR C,Next
    XOR A
    JR HasRow
    HasRows:
.else
    CALL Statements::ExpectComma
    LD B,ROWS
    SCF                                 ; the first row has to be there
    Next:
    CALL NC,Statements::SkipComma
    SBC A,A                             ; the rows that are missing are 0
    CALL C,Arguments::GetByte
    PUSH AF
    OR A
    DJNZ Next
.endif
    EX DE,HL
    LD A,C
    CALL Text::GetMatrix
.if MODEL = 464
    JR NC,MakeCharacters::RaiseImproperArgument
.else
    JP NC,Errors::RaiseImproperArgument
.endif
    LD BC,ROWS
    ADD HL,BC
    StoreNext:
    POP AF
    DEC HL
    LD [HL],A
    DEC C
    JR NZ,StoreNext
    EX DE,HL
    RET
.endproc

;; SYMBOL AFTER: sets the first character whose shape can be changed, and makes room for the shapes.
.proc SymbolAfter
    CALL Statements::GetNext
    CALL Arguments::GetInteger
    PUSH HL
    LD HL,256
    CALL Helpers::CompareDe
.if MODEL = 464
    JR C,MakeCharacters::RaiseImproperArgument
.else
    JP C,Errors::RaiseImproperArgument
.endif
    PUSH DE
    CALL Text::GetMatrixTable
    EX DE,HL
    JR NC,HasNone
    CPL
    LD L,A
    LD H,0
    INC HL                              ; HL = how many characters have shapes in the RAM
    ADD HL,HL                           ; 8 bytes each
    ADD HL,HL
    ADD HL,HL
.if MODEL = 464
    DEC DE
    CALL ReleaseTop
    JR NZ,MakeCharacters::RaiseImproperArgument
    LD HL,[Strings::TopWithoutCharacters]
    LD [TopAtStart],HL
.else
    CALL CompareTop
    JP NZ,Errors::RaiseImproperArgument ; something else is right above HIMEM
    ADD HL,DE
    CALL SetTop
.endif
    CALL ReleaseUnusedBuffers
    LD DE,256
    CALL Text::SetMatrixTable
    HasNone:
    POP DE
    CALL MakeCharacters
    POP HL
    RET
.endproc

.if MODEL = 464

;; Makes room for the shapes of characters below HIMEM, and copies them from the ROM.
;; In: DE = the first character; 256 for none
.proc MakeCharacters
    XOR A
    SUB E
    LD L,A
    LD A,1
    SBC A,D
    LD H,A
    OR L
    RET Z
    PUSH DE
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD BC,LEAST_FOR_CHARACTERS          ; the firmware reads them there while the lower ROM is on
    CALL AllocateTop
    EX DE,HL                            ; DE = the new top
    LD HL,[TopAtStart]
    LD [Strings::TopWithoutCharacters],HL
    EX DE,HL
    LD [TopAtStart],HL
    POP DE
    INC HL
    JP Text::SetMatrixTable
    RaiseImproperArgument:
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.endproc

.else

;; Makes room for the shapes of characters below HIMEM, and copies them from the ROM.
;; In: DE = the first character; 256 for none
;; Keeps: IX, IY
.proc MakeCharacters
    LD HL,256
    OR A
    SBC HL,DE
    RET Z
    PUSH DE
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[Top]
    SBC HL,DE
    LD A,H
    CP >LEAST_FOR_CHARACTERS            ; the firmware reads them there while the lower ROM is on
    JP C,RaiseMemoryFull
    INC HL
    CALL SetTop
    POP DE
    JP Text::SetMatrixTable
.endproc

.endif

.if MODEL = 464

;; Gives memory back if it is right above HIMEM.
;; In: DE = the byte before it; HL = its size
;; Out: zero = set if it was there
.proc ReleaseTop
    PUSH HL
    LD HL,[Top]
    CALL Helpers::CompareDe
    POP HL
    RET NZ
    ADD HL,DE
    LD [TopAtStart],HL
    EX DE,HL
    JR SetTop
.endproc

.endif

.if MODEL != 464

;; Changes <Top>, and moves the strings.
;; In: HL = the byte after the new one
;; Out: HL = the same
;; Keeps: IX, IY
.proc SetTop
    PUSH HL
    CALL Strings::CollectGarbage
    EX DE,HL                            ; DE = the byte after the new top
    CALL GetStringsSize
    LD HL,[ArraysEnd]
    ADD HL,BC
    CCF
    CALL C,Helpers::CompareDe
    JR NC,RaiseMemoryFull               ; no room for the strings
    LD HL,[Top]
    EX DE,HL
    SCF
    SBC HL,DE
    LD [Strings::Distance],HL
    PUSH HL
    LD DE,MoveString
    CALL Variables::ForEachString
    POP BC
    LD A,B
    RLCA                                ; up or down
    JR C,IsLower
    OR C
    JR Z,IsDone
    LD HL,[StringsTop]
    LD D,H
    LD E,L
    ADD HL,BC
    PUSH HL
    CALL GetStringsSize
    EX DE,HL
    CALL Helpers::CopyDown
    POP HL
    JR SetStrings
    IsLower:
    LD HL,[Strings]
    LD D,H
    LD E,L
    ADD HL,BC
    PUSH HL
    CALL GetStringsSize
    EX DE,HL
    INC HL
    INC DE
    CALL Helpers::CopyIfAny
    EX DE,HL
    DEC HL
    POP DE                              ; as pushed: the new end of the strings
    SetStrings:
    LD [StringsTop],HL
    EX DE,HL
    LD [Strings],HL
    IsDone:
    POP HL
    DEC HL
    LD [Top],HL
    INC HL
    RET
.endproc

;; Changes a string's address when the strings move, unless it is in the program.
;; In: BC = the address; DE = where its high byte is
;; Keeps: BC, IX, IY
.proc MoveString
    LD HL,[ProgramEnd]
    CALL Helpers::CompareBc
    RET NC
    LD HL,[Strings::Distance]
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
.endproc

.endif

.if MODEL = 464

.proc RaiseMemoryFull
    LD E,Error::MEMORY_FULL
    JP Errors::Raise
.endproc

.else

.proc RaiseMemoryFull
    CALL Errors::RaiseInline
    .byte Error::MEMORY_FULL
.endproc

.endif

.if MODEL = 464

;; Lowers HIMEM.
;; In: HL = the size; BC = the least that HIMEM can become
;; Out: HL = the new <Top>
.proc AllocateTop
    EX DE,HL
    LD HL,[Top]
    CALL Helpers::Subtract
    CALL Helpers::CompareBc
    JR C,RaiseMemoryFull
    EX DE,HL
    ; Falls into SetTop.
.endproc

;; Changes <Top>, and moves the strings.
;; In: DE = the new one
;; Out: HL = the same
.proc SetTop
    CALL Strings::CollectGarbage
    PUSH DE
    LD HL,[TopAtStart]
    CALL Helpers::CompareDe
    JR C,RaiseMemoryFull
    CALL GetStringsSize
    LD HL,[ArraysEnd]
    ADD HL,BC
    JR C,RaiseMemoryFull
    DEC HL
    CALL Helpers::CompareDe
    JR NC,RaiseMemoryFull               ; no room for the strings
    LD HL,[Top]
    EX DE,HL
    CALL Helpers::Subtract
    LD [Strings::Distance],HL
    LD DE,MoveString
    CALL Variables::ForEachString
    LD BC,[Strings::Distance]
    LD A,B
    RLCA                                ; up or down
    JR C,IsLower
    OR C
    JR Z,IsDone
    LD HL,[StringsTop]
    LD D,H
    LD E,L
    ADD HL,BC
    PUSH HL
    CALL GetStringsSize
    EX DE,HL
    LD A,B
    OR C
    CALL NZ,Helpers::CopyDown
    POP HL
    JR SetStrings
    IsLower:
    LD HL,[Strings]
    LD D,H
    LD E,L
    ADD HL,BC
    PUSH HL
    CALL GetStringsSize
    EX DE,HL
    INC HL
    INC DE
    LD A,B
    OR C
    CALL NZ,Helpers::CopyUp
    EX DE,HL
    DEC HL
    POP DE                              ; as pushed: the new end of the strings
    SetStrings:
    LD [StringsTop],HL
    EX DE,HL
    LD [Strings],HL
    IsDone:
    POP HL
    LD [Top],HL
    XOR A
    RET
.endproc

;; Changes a string's address when the strings move, unless it is in the program.
;; In: BC = the address; DE = where its high byte is
;; Keeps: BC, IX, IY
.proc MoveString
    LD HL,[ProgramEnd]
    CALL Helpers::CompareBc
    RET NC
    LD HL,[Strings::Distance]
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
.endproc

.endif

.endscope
