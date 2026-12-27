; retrocore: style=strict

;; How AMSDOS takes the firmware's entries for tapes, and the external commands that need no directory.

.scope Tapes

;; Sets up AMSDOS's variables, and takes the firmware's entries for tapes.
;; In: IY = the <Area>
;; Out: carry = set
.proc Initialize
    XOR A
    LD [IY+Area::DRIVE],A               ; drive A, user 0
    LD [IY+Area::USER],A
    DEC A
    LD [IY+Area::INPUT_FILE+OpenFile::DRIVE],A ; no file is open
    LD [IY+Area::OUTPUT_FILE+OpenFile::DRIVE],A
    LD [Amsdos::AreaAddress],IY
    LD HL,Cassette::OpenInput
    LD DE,Area::CASSETTE_ENTRIES
    CALL Messages::AddDeToArea
    LD BC,CASSETTE_ENTRIES_SIZE
    LDIR
    EX DE,HL
    LD [HL],<HandleCall
    INC HL
    LD [HL],>HandleCall
    INC HL
    CALL Kernel::GetCurrentRom          ; A = this ROM
    LD [HL],A
    LD A,$C9                            ; RET
    LD [Amsdos::Hook],A
    XOR A
    ; Falls into SelectDisc.
.endproc

;; |DISC: files are on disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectDisc
    CALL SelectDiscOutput
    RET NC
    ; Falls into SelectDiscInput.
.endproc

;; |DISC.IN: files are read from disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectDiscInput
    LD HL,Cassette::OpenInput
    LD B,7                              ; the entries up to the test for the end
    CALL TakeEntries
    RET NC
    LD HL,Cassette::ShowCatalog
    INC B                               ; B = 1
    JR TakeEntries
.endproc

;; |DISC.OUT: files are written to disks from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectDiscOutput
    LD HL,Cassette::OpenOutput
    LD B,5
    ; Falls into TakeEntries.
.endproc

;; Lets entries of the firmware's jump block go to <HandleCall>.
;; In: A = the number of parameters; HL = the first entry; B = how many
;; Out: carry = set; or carry = clear after a message about parameters
.proc TakeEntries
    OR A
    JR NZ,ShowBadCommand
    LD DE,Area::FAR_ENTRY
    CALL Messages::AddDeToArea
    Next:
    LD [HL],$DF                         ; `RST $18`, with the address of <Area::FAR_ENTRY>
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    DJNZ Next
    SCF
    RET
.endproc

;; |TAPE: files are on tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectTape
    CALL SelectTapeOutput
    RET NC
    ; Falls into SelectTapeInput.
.endproc

;; |TAPE.IN: files are read from tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectTapeInput
    LD HL,Area::CASSETTE_ENTRIES
    LD DE,Cassette::OpenInput
    LD BC,7*3
    CALL PutEntriesBack
    RET NC
    LD HL,Area::CASSETTE_ENTRIES+Cassette::ShowCatalog-Cassette::OpenInput
    LD DE,Cassette::ShowCatalog
    LD C,3
    JR PutEntriesBack
.endproc

;; |TAPE.OUT: files are written to tapes from now on.
;; In: A = the number of parameters
;; Out: carry = set; or carry = clear after a message about parameters
.proc SelectTapeOutput
    LD HL,Area::CASSETTE_ENTRIES+Cassette::OpenOutput-Cassette::OpenInput
    LD DE,Cassette::OpenOutput
    LD BC,5*3
    ; Falls into PutEntriesBack.
.endproc

;; Puts entries of the firmware's jump block back.
;; In: A = the number of parameters; HL = the place in the <Area> of what they were; DE = the first entry; BC = the
;;   bytes
;; Out: carry = set; or carry = clear after a message about parameters
.proc PutEntriesBack
    OR A
    JR NZ,ShowBadCommand
    CALL Messages::AddHlToArea
    LDIR
    SCF
    RET
.endproc

;; Shows a message about a bad command.
;; Out: carry = clear, as it is before
.proc ShowBadCommand
    LD A,Message::BAD_COMMAND
    JP Messages::Show
.endproc

;; Does the work of the firmware's 13 entries for tapes. Each of them has the same `RST $18`, and the address that this
;; left on the stack tells which one was called.
;; In: A, F, BC, DE, HL = for the entry's routine; SP = the stack as `FarCall` in the firmware leaves it
;; Out: A, F, BC, DE, HL = the routine's
.proc HandleCall
    LD IY,[Amsdos::AreaAddress]
    DI
    EX AF,AF'
    EXX
    LD A,C                              ; A = the ROMs and the mode
    POP DE                              ; back to `FarCall`
    POP BC                              ; IY of the caller
    POP HL                              ; the ROM before
    EX [SP],HL                          ; HL = the address after the `RST $18` and its word
    PUSH BC
    PUSH DE
    LD C,A
    LD B,>Port::GATE_ARRAY              ; BC' as it was
    LD DE,Entries-Cassette::OpenInput-3
    ADD HL,DE
    PUSH HL                             ; where <Amsdos::Hook> returns to
    EXX
    EX AF,AF'
    EI
    JP Amsdos::Hook
.endproc

;; The routines of the 13 entries, in the order and with the distances of the jump block.
.proc Entries
    JP Files::OpenInput
    JP Files::CloseInput
    JP Files::AbandonInput
    JP Files::ReadCharacter
    JP Files::ReadDirect
    JP Files::ReturnCharacter
    JP Files::TestEnd
    JP Files::OpenOutput
    JP Files::CloseOutput
    JP Files::AbandonOutput
    JP Files::WriteCharacter
    JP Files::WriteDirect
    JP Records::ShowCatalog
.endproc

;; Notes the stack of an external command, for errors in it.
;; Out: Area::STACK = the stack pointer
;; Keeps: A, BC, DE, HL, zero
.proc StartCommand
    CALL NoteStack
    RET
.endproc

;; Notes the stack as it was when the caller of the caller began, so that an error can go back from there.
;; Keeps: A, BC, DE, HL, zero
.proc NoteStack
    PUSH HL
    LD HL,3*2                           ; HL and two return addresses
    ADD HL,SP
    LD [IY+Area::STACK],L
    LD [IY+Area::STACK+1],H
    POP HL
    RET
.endproc

;; Begins a routine that needs an open input file: notes the stack, and selects the file's drive.
;; Keeps: A, BC, DE, HL, zero
.proc UseInput
    CALL NoteStack
    PUSH AF
    LD A,[IY+Area::INPUT_FILE+OpenFile::DRIVE]
    JR UseOutput::Use
.endproc

;; Begins a routine that needs an open output file: notes the stack, and selects the file's drive.
;; Keeps: A, BC, DE, HL, zero
.proc UseOutput
    CALL NoteStack
    PUSH AF
    LD A,[IY+Area::OUTPUT_FILE+OpenFile::DRIVE]
    Use:
    CP CLOSED
    JR Z,FailState
    CALL UseDrive
    POP AF
    RET
.endproc

;; Begins a routine that needs the input to be closed.
;; Changes: A, F
.proc NeedNoInput
    LD A,[IY+Area::INPUT_FILE+OpenFile::DRIVE]
    JR NeedNoOutput::Test
.endproc

;; Begins a routine that needs the output to be closed.
;; Changes: A, F
.proc NeedNoOutput
    LD A,[IY+Area::OUTPUT_FILE+OpenFile::DRIVE]
    Test:
    CALL NoteStack
    INC A                               ; <CLOSED>
    RET Z
    ; Falls into FailState.
.endproc

;; Ends a routine: the file isn't open, or is open already, or is used in two ways.
;; Out: A = <WRONG_STATE>, for the caller of the routine; carry = clear; zero = clear
.proc FailState
    LD A,WRONG_STATE
    OR A
    JR Leave
.endproc

;; Ends a routine with a message: a bad command.
;; Out: A, F = as <Fail>
.proc FailBadCommand
    LD A,Message::BAD_COMMAND
    ; Falls into Fail.
.endproc

;; Ends a routine with a message.
;; In: A = the <Message>; DE = the directory entry, if the message has a name
;; Out: A = the error, with <ERROR_SHOWN>, for the caller of the routine; carry = clear; zero = set
.proc Fail
    CALL Names::ShowWithDrive
    ADD A,FIRST_ERROR
    ; Falls into FailShown.
.endproc

;; Ends a routine after an error that the user has seen.
;; In: A = the error
;; Out: A, F = as <Fail>
.proc FailShown
    OR ERROR_SHOWN
    ; Falls into FailWith.
.endproc

;; Ends a routine with an error.
;; In: A = the error
;; Out: carry = clear and zero = set, for the caller of the routine
.proc FailWith
    CP A
    ; Falls into Leave.
.endproc

;; Goes back to the caller of the routine that noted the stack.
;; In: A, F = for the caller
.proc Leave
    LD L,[IY+Area::STACK]
    LD H,[IY+Area::STACK+1]
    LD SP,HL
    RET
.endproc

;; Ends the command unless it has two parameters.
;; In: A = their number
.proc NeedTwoParameters
    DEC A
    ; Falls into NeedOneParameter.
.endproc

;; Ends the command unless it has one parameter.
;; In: A = their number
.proc NeedOneParameter
    DEC A
    RET Z
    JP FailBadCommand
.endproc

;; Gets a parameter that is a string.
;; In: IX = the address of the parameter
;; Out: HL = the characters; B = the length; IX = the address of the parameter before it in the command
.proc GetString
    CALL GetNumber
    LD B,[HL]
    INC HL
    JP Names::GetWord
.endproc

;; Gets a parameter that is a number.
;; In: IX = the address of the parameter
;; Out: HL = the number; IX = the address of the parameter before it in the command
.proc GetNumber
    LD L,[IX]
    LD H,[IX+1]
    INC IX
    INC IX
    RET
.endproc

;; |A: names without a drive are on drive A from now on.
.proc SelectDriveA
    XOR A
    JR SelectDriveB::Set
.endproc

;; |B: names without a drive are on drive B from now on.
.proc SelectDriveB
    LD A,1
    Set:
    CALL StartCommand
    JR SetDrive::Set
.endproc

;; |DRIVE: sets the drive for names without one.
;; In: A = the number of parameters; IX = the parameter: a string with the letter
.proc SetDrive
    CALL StartCommand
    CALL NeedOneParameter
    CALL GetString
    DEC B
    JP NZ,FailBadCommand
    LD A,[HL]
    CALL Messages::ToUpperCase
    SUB 'A'
    Set:
    CALL UseDrive
    LD [IY+Area::DRIVE],A
    RET
.endproc

;; |USER: sets the user for names without one.
;; In: A = the number of parameters; IX = the parameter
.proc SetUser
    CALL StartCommand
    CALL NeedOneParameter
    CALL GetNumber
    LD DE,16
    CALL Names::Compare
    JP NC,FailBadCommand
    LD [IY+Area::USER],L
    RET
.endproc

;; Selects the drive of a name.
;; In: BC = the name, an <OpenFile>
;; Out: BC = the name in it, a <DirectoryEntry>; as <UseDrive>
.proc UseDriveOf
    LD A,[BC]
    INC BC
    ; Falls into UseDrive.
.endproc

;; Selects a drive for AMSDOS. If no file is open on it, its disk may be a new one: then the format is found out again,
;; and the directory will be read.
;; In: A = the drive
;; Out: Area::SELECTED, Area::HEADER = the drive and its header; Area::IS_KNOWN = 0 if no file is open on it
;; Keeps: A, F, BC, DE, HL
.proc UseDrive
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD C,A
    LD E,$FF
    LD A,[IY+Area::INPUT_FILE+OpenFile::DRIVE]
    CP C
    JR Z,Select
    LD A,[IY+Area::OUTPUT_FILE+OpenFile::DRIVE]
    CP C
    JR Z,Select
    LD E,0
    Select:
    PUSH DE
    PUSH BC
    CALL Disk::SelectDrive
    POP BC
    POP DE
    LD A,H
    OR L
    JP Z,FailBadCommand
    LD [IY+Area::HEADER],L
    LD [IY+Area::HEADER+1],H
    LD [IY+Area::IS_KNOWN],E
    LD [IY+Area::SELECTED],C
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

.endscope
