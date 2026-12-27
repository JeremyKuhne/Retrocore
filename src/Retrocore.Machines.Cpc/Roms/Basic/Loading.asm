; retrocore: style=strict

;; RUN, LOAD, CHAIN, MERGE and SAVE.

.scope Loading continued

;; RUN: starts the program, from a line if one is given, or loads a program and starts it.
.proc RunStatement
    CALL Statements::TestEnd
.if MODEL = 464
    EX DE,HL
    LD HL,[Memory::BeforeProgram]
    EX DE,HL
.else
    LD DE,[Memory::BeforeProgram]       ; the first line
.endif
    JR C,HasLine
    CP Code::LINE_NUMBER
    JR Z,FromLine
    CP Code::LINE_ADDRESS
    JR Z,FromLine
    CALL OpenFile
    LD HL,BootFile
    JP NC,Machine::BootProgram
    CALL LoadFile
    LD HL,[Memory::BeforeProgram]
    JR Start                            ; the program starts at the first line
    FromLine:
    CALL Program::GetLineAddress
.if MODEL != 464
    RET NZ
.endif
    HasLine:
    PUSH DE
    CALL Files::Abandon
    CALL Prompt::EraseVariables
    CALL Prompt::ResetRun
    CALL Prompt::ResetAngles
    POP HL
    Start:
.if MODEL = 464
    INC HL
    POP AF
.else
    EX [SP],HL                          ; drops the return address
    CALL Graphics::SetDefaults
    POP HL
    INC HL
.endif
    JP Statements::RunLine
.endproc

;; LOAD: loads a program, or a part of the memory.
.proc LoadStatement
    CALL OpenFile
    JR NC,IsBinary
    CALL LoadFile
    JP Prompt::ShowReady
    IsBinary:
    PUSH HL
    CALL Memory::TestLoad
.if MODEL = 464
    CALL BootFile
    JP Z,Errors::BreakIn
    POP HL
    RET
.else
    LD HL,[Address]
    CALL Cassette::ReadFile
    JP Z,Errors::RaiseFileError
    POP HL
    JP Files::CloseIn
.endif
.endproc

;; Reads the name of a file for RUN or LOAD and opens it. A program clears the memory; of a binary file the address is
;; read or taken from the file.
;; Out: carry = set for a program; clear for a binary file
.proc OpenFile
    CALL OpenForLoad
    AND $0E                             ; the type without the bit for a protected file
    XOR FILE_BINARY
    JR Z,IsBinary
    CALL Statements::ExpectEnd
.if MODEL = 464
    CALL Prompt::EraseVariables
.endif
    CALL Prompt::ResetProgram
    SCF
    RET
    IsBinary:
    CALL Statements::SkipComma
    CALL C,Arguments::GetAddress
    LD [Address],DE
    CALL Statements::ExpectEnd
    OR A
    RET
.endproc

;; Reads the binary file. <Machine::BootProgram> calls it for RUN once the memory is clear.
;; Out: carry = set and HL = where the program starts, if it is read
;; Keeps: IY
.proc BootFile
    LD HL,[Address]
    CALL Cassette::ReadFile
    PUSH HL
    CALL C,Cassette::CloseInput
    POP HL
    RET
.endproc

;; CHAIN: runs another program with the same variables; CHAIN MERGE adds it to the program first.
.proc ChainStatement
    XOR Token::MERGE
.if MODEL = 464
    JR NZ,HasKind
    CALL Statements::GetNext
    SCF
    HasKind:
    SBC A,A
    LD [ChainKind],A
.else
    LD [ChainKind],A
    CALL Z,Statements::GetNext
.endif
    CALL OpenForLoad
    LD DE,0                             ; no line: from the start
    CALL Statements::SkipComma
    JR NC,HasLine
    LD A,[HL]
    CP ','
    CALL NZ,Arguments::GetAddress
    HasLine:
    PUSH DE
    CALL Statements::SkipComma
.if MODEL = 464
    LD A,0
.endif
    JR NC,HasLines
    CALL Statements::Expect
    .byte Token::DELETE
    CALL Program::GetLinesToDelete      ; DELETE and the lines that go first
.if MODEL = 464
    LD A,$FF
.else
    SCF
.endif
    HasLines:
    PUSH AF
    CALL Statements::ExpectEnd
    CALL Strings::CopyFromProgram       ; the variables' strings can't stay in the program
    CALL Strings::CollectGarbage
.if MODEL = 464
    CALL Program::ForgetVariables
    CALL Variables::ForgetFunctions
    CALL Memory::PutVariablesAtTop
    POP AF
    PUSH BC
    PUSH DE
    OR A
    CALL NZ,Program::DeleteLines
    LD A,[ChainKind]
    OR A
    JR NZ,IsMerge
    CALL Prompt::ResetProgram
    CALL LoadFile
    JR IsLoaded
    IsMerge:
    CALL MergeFile
    IsLoaded:
    POP DE
    POP BC
    CALL Memory::PutVariablesBack
.else
    CALL Variables::ForgetFunctions
    POP AF
    CALL C,Program::DeleteLines
    CALL LoadProgram
.endif
    POP DE                              ; the line to start with
    LD HL,[Memory::BeforeProgram]
    LD A,D
    OR E
    RET Z
.if MODEL != 464
    CALL Statements::SetDirect
.endif
    CALL Program::FindLine
    DEC HL                              ; the 0 before it
    RET
.endproc

.if MODEL != 464

;; Loads the program for CHAIN.
.proc LoadProgram
    LD A,[ChainKind]
    OR A
    JP Z,MergeFile
    CALL Prompt::EraseProgram
    JP LoadFile
.endproc

.endif

;; MERGE: adds a program's lines to the program.
.proc MergeStatement
    CALL OpenForLoad
    CALL Statements::ExpectEnd
    CALL Prompt::EraseVariables
    CALL MergeFile
    JP Prompt::ShowReady
.endproc

.if MODEL = 464

;; Merges a program that was saved as tokens. The old one moves up below the variables, and the lines of both come down
;; from there in their order.
.proc MergeTokens
    CALL Prompt::ResetRun
    CALL Program::ForgetAddresses
    LD HL,[Memory::ProgramEnd]
    EX DE,HL
    LD HL,[Memory::BeforeProgram]
    INC HL                              ; DE = the end; HL = the start
    LD [Memory::ProgramEnd],HL
    EX DE,HL
    CALL Helpers::GetDistance           ; BC = the program's size
    EX DE,HL
    LD HL,[Memory::Strings]
    EX DE,HL
    DEC HL
    CALL Helpers::CopyDown
    INC DE
    EX DE,HL                            ; HL = the old program
    NextNew:
    PUSH HL
    LD HL,[Memory::ProgramEnd]
    LD DE,32                            ; some bytes stay free
    ADD HL,DE
    EX DE,HL
    POP HL
    CALL Helpers::CompareDe
    JR C,RaiseMemoryFull
    CALL ReadWord
    OR E
    JR Z,CopyRest                       ; a length of 0: the file's end
    PUSH DE
    CALL ReadWord                       ; DE = its number
    NextOld:
    PUSH HL
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,IsEnd                          ; the old program's end
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL Helpers::CompareDe
    POP HL
    JR Z,IsSame                         ; the new line comes in place of the old one
    JR NC,IsNext                        ; the new one comes first
    CALL CopyLine
    JR NextOld
    IsEnd:
    POP HL
    IsNext:
    EX [SP],HL
    CALL ReadLine
    POP HL
    JR NextNew
    IsSame:
    EX [SP],HL
    CALL ReadLine
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    ADD HL,DE
    JR NextNew
.endproc

.else

;; Merges a program that was saved as tokens. The old one moves up below the variables, and the lines of both come down
;; from there in their order.
.proc MergeTokens
    CALL Prompt::ResetRun
    CALL Program::ForgetAddresses
    CALL Memory::PutVariablesAtTop
    LD HL,[Memory::ProgramEnd]
    EX DE,HL
    LD HL,[Memory::BeforeProgram]
    INC HL                              ; DE = the end; HL = the start
    LD [Memory::ProgramEnd],HL
    EX DE,HL
    CALL Helpers::GetDistance           ; BC = the program's size
    EX DE,HL
    CALL Memory::GetLimit
    EX DE,HL
    DEC HL
    LDDR
    INC DE
    EX DE,HL                            ; HL = the old program
    NextNew:
    CALL ReadWord
    JR NC,IsShort
    OR E
    JR Z,CopyRest                       ; a length of 0: the file's end
    PUSH DE
    CALL ReadWord                       ; DE = its number
    JR NC,IsShort
    NextOld:
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    JR Z,IsNext                         ; the old program's end
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL Helpers::CompareDe
    POP HL
    JR Z,IsSame                         ; the new line comes in place of the old one
    JR NC,IsNext                        ; the new one comes first
    CALL CopyLine
    JR NextOld
    IsSame:
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    ADD HL,DE
    POP DE
    IsNext:
    PUSH HL
    LD HL,[Memory::ProgramEnd]
    INC HL
    INC HL
    LD [HL],E                           ; the number
    INC HL
    LD [HL],D
    LD DE,$1D                           ; some bytes stay free
    ADD HL,DE
    EX DE,HL
    POP HL
    EX [SP],HL
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    EX [SP],HL
    CALL Helpers::CompareDe
    JR C,IsFull                         ; the new line would overwrite the old program
    EX [SP],HL
    CALL ReadLine
    POP HL
    JR C,NextNew
    IsShort:
    CALL CopyRest
    JR RaiseReadError::RaiseEndOfFile
    ;; Copies the lines of the old program that are left.
    CopyRest:
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    JR Z,IsDone
    CALL CopyLine
    JR CopyRest
    IsDone:
    LD HL,[Memory::ProgramEnd]
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [Memory::ProgramEnd],HL
    JP LoadFile::IsLoaded
    IsFull:
    CALL CopyRest
    RaiseMemoryFull:
    CALL Statements::SetDirect
    LD A,Error::MEMORY_FULL
    JR RaiseReadError::RaiseError
.endproc

.endif

.if MODEL = 464

;; Copies the lines of the old program that are left.
;; Keeps: BC, DE, IX, IY
.proc CopyRest
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    JR Z,IsDone
    CALL CopyLine
    JR CopyRest
    IsDone:
    LD HL,[Memory::ProgramEnd]
    LD [HL],0
    INC HL
    LD [HL],0
    INC HL
    LD [Memory::ProgramEnd],HL
    JP Variables::SetNone
.endproc

.proc RaiseMemoryFull
    LD E,7
    JR RaiseEndOfFile::RaiseError
.endproc

.proc RaiseEndOfFile
    LD E,$18
    RaiseError:
    PUSH DE
    CALL Files::Abandon
    CALL Prompt::EraseVariables
    CALL Prompt::ResetProgram
    POP DE
    JP Errors::Raise
.endproc

.endif

.if MODEL != 464

;; Reads a byte of the file. A byte of $1A, which can be a text file's end, is a byte like any other here.
;; Out: carry = set and A = the byte; carry = clear at the end or for an error
;; Keeps: BC, DE, HL, IY
.proc ReadByte
    CALL Cassette::ReadCharacter
    RET C
    CP Ascii::SUB
    SCF
    RET Z
    LD [Errors::FileError],A
    CCF
    RET
.endproc

;; Stops after an error in the file, whose number is A.
.proc RaiseReadError
    LD [Errors::FileError],A
    CALL Prompt::ResetProgram
    RaiseEndOfFile:
    LD A,Error::END_OF_FILE_MET
    RaiseError:
    PUSH AF
    CALL Files::Abandon
    POP AF
    JP Errors::Raise
.endproc

.endif

;; Copies a line of the old program to the end of the merged one.
;; In: HL = the line
;; Out: HL = the address after it
;; Keeps: A, BC, DE, IX, IY
.proc CopyLine
    PUSH BC
    PUSH DE
.if MODEL = 464
    PUSH HL
.endif
    LD C,[HL]
    INC HL
    LD B,[HL]
.if MODEL = 464
    LD HL,[Memory::ProgramEnd]
    EX DE,HL
    POP HL
    CALL Helpers::CopyUp
    EX DE,HL
    LD [Memory::ProgramEnd],HL
    EX DE,HL
.else
    DEC HL
    LD DE,[Memory::ProgramEnd]
    LDIR
    LD [Memory::ProgramEnd],DE
.endif
    POP DE
    POP BC
    RET
.endproc

.if MODEL = 464

;; Reads a line's tokens from the file to the end of the merged program.
;; In: HL = its length; DE = its number
;; Keeps: BC, IY
.proc ReadLine
    PUSH DE
    EX DE,HL
    LD HL,[Memory::ProgramEnd]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL                              ; the number follows
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    DEC DE                              ; the length and the number don't follow
    DEC DE
    DEC DE
    Next:
    DEC DE
    LD A,D
    OR E
    JR Z,IsDone
    CALL Cassette::ReadCharacter
    JR NC,RaiseEndOfFile
    LD [HL],A
    INC HL
    JR Next
    IsDone:
    LD [Memory::ProgramEnd],HL
    RET
.endproc

.else

;; Reads a line's tokens from the file to the end of the merged program.
;; In: HL = its length
;; Out: carry = set, or clear if the file ends too early
;; Keeps: BC, IY
.proc ReadLine
    EX DE,HL
    LD HL,[Memory::ProgramEnd]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL                              ; the number is there already
    INC HL
    INC HL
    DEC DE                              ; the length and the number don't follow
    DEC DE
    DEC DE
    Next:
    DEC DE
    LD A,D
    OR E
    JR Z,IsDone
    CALL ReadByte
    LD [HL],A
    INC HL
    JR C,Next
    RET
    IsDone:
    LD [Memory::ProgramEnd],HL
    SCF
    RET
.endproc

.endif

.if MODEL = 464

;; Reads two bytes of the file.
;; Out: DE = them
;; Keeps: BC, HL, IY
.proc ReadWord
    CALL Cassette::ReadCharacter
    LD E,A
    CALL C,Cassette::ReadCharacter
    JR NC,RaiseEndOfFile
    LD D,A
    RET
.endproc

.else

;; Reads two bytes of the file.
;; Out: carry = set and DE = them; carry = clear at the end or for an error
;; Keeps: BC, HL, IY
.proc ReadWord
    CALL ReadByte
    LD E,A
    CALL C,ReadByte
    LD D,A
    RET
.endproc

.endif

;; Reads the name of a file and opens it.
;; Out: A = its type; BC = its length; DE = its address
.proc OpenForLoad
    CALL Files::Abandon
    CALL Files::OpenInput
    LD [FileType],A
    LD [Length],BC
    RET
.endproc

;; Merges the file that is open.
.proc MergeFile
    LD A,[FileType]
    OR A
    JP Z,MergeTokens
    CP TEXT_FILE
    JR NZ,LoadFile::RaiseWrongFileType
    ; Falls into LoadFile.
.endproc

.if MODEL = 464

;; Loads the file that is open, a program as tokens or as text.
.proc LoadFile
    LD A,[FileType]
    CP TEXT_FILE
    JR Z,LoadText
    AND <~FILE_PROTECTED
    JR Z,LoadTokens
    RaiseWrongFileType:
    LD E,Error::WRONG_FILE_TYPE
    JP Errors::Raise
    LoadTokens:
    CALL Prompt::ResetRun
    LD HL,[Memory::BeforeProgram]
    INC HL
    EX DE,HL
    LD HL,[Memory::Strings]
    LD BC,-128 & $FFFF                  ; some bytes stay free
    ADD HL,BC
    LD BC,[Length]
    CALL Helpers::Subtract
    CALL NC,Helpers::CompareBc          ; is there room for the length?
    JP C,RaiseMemoryFull
    LD H,B
    LD L,C
    ADD HL,DE
    LD [Memory::ProgramEnd],HL
    LD A,[FileType]
    RRA                                 ; a protected program
    SBC A,A
    LD [IsProtected],A
    EX DE,HL
    CALL Cassette::ReadFile
    JP Z,RaiseEndOfFile
    CALL Variables::SetNone
    JP Files::CloseIn
    LoadText:
    CALL Prompt::ResetRun
    CALL Statements::SetDirect
    NextLine:
    CALL Console::ReadLineFromFile
    JP NC,Files::CloseIn
    CALL Program::PutTypedLine
    JR C,NextLine
    LD E,Error::DIRECT_COMMAND_FOUND
    JR Z,RaiseError                     ; no number
    LD E,Error::OVERFLOW
    RaiseError:
    JP Errors::Raise
.endproc

.else

;; Loads the file that is open, a program as tokens or as text.
.proc LoadFile
    LD A,[FileType]
    CP TEXT_FILE
    JR Z,LoadText
    AND <~FILE_PROTECTED
    JR Z,LoadTokens
    RaiseWrongFileType:
    CALL Errors::RaiseInline
    .byte Error::WRONG_FILE_TYPE
    LoadTokens:
    CALL Prompt::ResetRun
    CALL Memory::PutVariablesAtTop
    LD BC,[Memory::BeforeProgram]
    INC BC
    CALL Memory::GetLimit
    LD DE,-128 & $FFFF                  ; some bytes stay free
    ADD HL,DE
    OR A
    SBC HL,BC
    LD DE,[Length]
    CALL NC,Helpers::CompareDe          ; is there room for the length?
    JP C,MergeTokens::RaiseMemoryFull
    EX DE,HL
    ADD HL,BC
    LD [Memory::ProgramEnd],HL
    LD A,[FileType]
    RRA                                 ; a protected program
    SBC A,A
    LD [IsProtected],A
    LD H,B
    LD L,C
    CALL Cassette::ReadFile
    JP Z,RaiseReadError
    IsLoaded:
    CALL Memory::PutVariablesBack
    JP Files::CloseIn
    LoadText:
    CALL Prompt::ResetRun
    CALL Statements::SetDirect
    CALL Memory::PutVariablesAtTop
    NextLine:
    CALL Console::ReadLineFromFile
    JR NC,IsLoaded
    CALL Statements::SkipBlanks
    OR A
    CALL NZ,PutLineFromFile
    JR NextLine
.endproc

.endif

.if MODEL != 464

;; Puts a line of the file into the program.
;; In: HL = its text
.proc PutLineFromFile
    CALL Reading::ReadLineNumber
    JP C,Program::PutLine
    LD A,Error::DIRECT_COMMAND_FOUND
    JR Z,RaiseError                     ; no number
    LD A,Error::OVERFLOW                ; the number is 0 or too large
    RaiseError:
    JP Errors::Raise
.endproc

.endif

;; SAVE: saves the program as tokens, protected (P) or as text (A), or a part of the memory (B).
.proc SaveStatement
    CALL Files::Abandon
    CALL Files::OpenOut
    LD B,FILE_TOKENS
    CALL Statements::SkipComma
    JR NC,SaveTokens
    CALL Statements::Expect
    .byte Code::NAME                    ; a letter looks like a variable's name
    INC HL
    INC HL
    LD A,[HL]
.if MODEL = 464
    INC HL
    AND $DF                             ; only one letter, with the highest bit set as the name's last
    JP P,RaiseSyntaxError
.else
    AND $DF                             ; only one letter, with the highest bit set as the name's last
    JP P,Errors::RaiseSyntaxError
.endif
    PUSH HL
    LD HL,Kinds
    CALL Helpers::Find
    EX [SP],HL
.if MODEL = 464
    RET
.else
    JP Statements::GetNext
.endif
.endproc

;; What SAVE's letters do.
Kinds:
    .byte 3
.if MODEL = 464
    .word RaiseSyntaxError
.else
    .word Errors::RaiseSyntaxError
.endif
    .byte 'A'|$80
    .word SaveText
    .byte 'B'|$80
    .word SaveBinary
    .byte 'P'|$80
    .word SaveProtected

.if MODEL = 464

.proc RaiseSyntaxError
    LD E,Error::SYNTAX
    JP Errors::Raise
.endproc

.endif

.proc SaveProtected
    LD B,FILE_PROTECTED
    ; Falls into SaveTokens.
.endproc

;; Saves the program as tokens.
;; In: B = the file's type
.proc SaveTokens
    CALL Statements::ExpectEnd
    PUSH HL
    PUSH BC
    CALL Program::ForgetAddresses
    CALL Program::ForgetVariables
    LD HL,[Memory::BeforeProgram]
    INC HL
    EX DE,HL
    LD HL,[Memory::ProgramEnd]
.if MODEL = 464
    CALL Helpers::Subtract
.else
    OR A
    SBC HL,DE
.endif
    EX DE,HL                            ; DE = the program's size
    POP AF
    LD BC,0                             ; no address to start at
    JR SaveBinary::Write
.endproc

;; Saves a part of the memory: its address, its length, and where a program there starts.
.proc SaveBinary
.if MODEL = 464
    LD B,FILE_BINARY
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetAddress
    PUSH DE
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
    CALL Arguments::GetAddress
    PUSH DE
    CALL Statements::ExpectComma
.endif
    CALL Arguments::GetAddress
    PUSH DE
    CALL Statements::SkipComma
    LD DE,0
    CALL C,Arguments::GetAddress
    PUSH DE
    CALL Statements::ExpectEnd
.if MODEL = 464
    LD A,B
.else
    LD A,FILE_BINARY
.endif
    POP BC
    POP DE
    EX [SP],HL
    Write:
    CALL Cassette::WriteFile
.if MODEL = 464
    JP NC,Errors::BreakIn
.else
    JP NC,Errors::RaiseFileError
.endif
    JR SaveText::Close
.endproc

;; Saves the program as text.
;; Keeps: HL
.proc SaveText
    CALL Statements::ExpectEnd
    PUSH HL
    LD A,FILE
    CALL Streams::SelectOutput
    PUSH AF
    LD BC,1                             ; all lines
    LD DE,$FFFF
    CALL Listing::ListLines
    POP AF
    CALL Streams::SelectOutput
    Close:
    CALL Files::CloseOut
    POP HL
    RET
.endproc

.endscope
