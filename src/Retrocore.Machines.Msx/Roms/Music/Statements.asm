; retrocore: style=strict

;; THE STATEMENTS ($5000-$5745)
;;
;; `CALL MUSIC` and the other statements that BASIC gets from this ROM, except for `CALL PLAY`.
;;
;; They are part of a larger set of statements, for the MSX-AUDIO cartridge, that this ROM knows by name but refuses. It
;; also has routines that only those would have needed.

;; Where BASIC goes for a `CALL` statement that it doesn't know: <DoStatement>.
.proc StatementEntry
    JP DoStatement
.endproc

;; Where the timer hook comes in: <MusicTick>.
.proc TimerEntry
    JP MusicTick
.endproc

;; <ResetIfMusicOn>. Nothing refers to this.
.proc ResetEntry
    JP ResetIfMusicOn
.endproc

;; Clears the player's variables, turns the FM chip on if it is on a cartridge and no slot has a built-in one, and sets
;; it to silence.
.proc PrepareMusic
    LD HL,MusicDriver
    LD DE,MusicDriver + 1
    LD BC,PlayerVariablesEnd - MusicDriver - 1
    LD [HL],0
    LDIR

    ; Go through all slots and their secondary slots.
    LD B,4
    NextPrimary:
    PUSH BC
    LD A,4
    SUB B
    LD C,A
    LD HL,ExpandedSlots
    CALL AddAToHl
    LD A,[HL]
    ADD A,A
    JR NC,NotExpanded
    LD B,4
    NextSecondary:
    PUSH BC
    LD A,$24
    SUB B
    RLCA
    RLCA
    OR C                                ; $80, the secondary slot in bits 2 and 3, and the primary one
    CALL HasBuiltInFm
    POP BC
    JR Z,Found
    DJNZ NextSecondary
    PrimaryDone:
    POP BC
    DJNZ NextPrimary

    ; No slot has a built-in chip, so this one is on a cartridge.
    LD HL,FmPacControl
    SET 0,[HL]
    Silent:
    JP SilenceFm
    NotExpanded:
    LD A,C
    CALL HasBuiltInFm
    JR NZ,PrimaryDone
    Found:
    POP BC
    JR Silent
.endproc

;; What a slot with a built-in FM chip has at <FmMark>.
BuiltInMark:
    .byte "APRLOPLL"

;; Asks whether a slot has a built-in FM chip.
;; In:    A = the slot
;; Out:   zero = set if it has
;; Keeps: BC
.proc HasBuiltInFm
    PUSH BC
    LD HL,FmMark
    LD DE,BuiltInMark
    LD B,8
    Next:
    PUSH AF
    PUSH BC
    PUSH DE
    CALL Bios::ReadSlot
    EI
    POP DE
    POP BC
    LD C,A
    LD A,[DE]
    CP C
    JR NZ,Different
    POP AF
    INC DE
    INC HL
    DJNZ Next
    POP BC
    XOR A
    RET
    Different:
    POP AF
    POP BC
    XOR A
    INC A
    RET
.endproc

;; Stops the music if `CALL MUSIC` was given.
.proc ResetIfMusicOn
    CALL IsMusicOn
    RET Z
    JP StopMusic
.endproc

;; Has the timer interrupt and `PLAY` come to this ROM, if they don't yet.
.proc InstallHooks
    DI
    CALL IsMusicOn
    RET NZ
    CALL SetMusicOn

    ; Keep what was in the timer hook.
    LD HL,HookTimer
    LD DE,SavedTimerHook
    PUSH HL
    CALL CopyHook
    LD HL,TimerHookCode
    POP DE
    CALL CopyHook
    CALL FindOwnSlot
    LD [MusicSlot],A
    LD [HookTimer + 1],A
    LD HL,PlayHookCode
    LD DE,HookPlayStatement
    CALL CopyHook
    LD [HookPlayStatement + 1],A
    RET
.endproc

;; Copies the 5 bytes of a hook.
;; In:    HL = from where, DE = where to
.proc CopyHook
    LD BC,5
    LDIR
    RET
.endproc

;; What goes into <HookPlayStatement>. <InstallHooks> puts the slot after the `RST`.
PlayHookCode:
    RST $30                             ; <Bios::CallSlotInline>
    .byte 0
    .word PlayHook
    RET

;; What goes into <HookTimer>. <InstallHooks> puts the slot after the `RST`.
TimerHookCode:
    RST $30                             ; <Bios::CallSlotInline>
    .byte 0
    .word TimerHook
    RET

;; Notes that `CALL MUSIC` was given.
;; Keeps: AF, BC, DE, HL
.proc SetMusicOn
    PUSH HL
    CALL FindMusicFlag
    SET 0,[HL]
    POP HL
    RET
.endproc

;; Asks whether `CALL MUSIC` was given.
;; Out:   zero = set if not
;; Keeps: A, BC, DE, HL
.proc IsMusicOn
    PUSH HL
    CALL FindMusicFlag
    BIT 0,[HL]
    POP HL
    RET
.endproc

;; Finds the byte of <SlotWork> for page 1 of this ROM's slot. Its bit 0 is set once `CALL MUSIC` was given. The other
;; bits belong to the FM BIOS (<FindSlotWork>).
;; Out:   HL = its address
;; Keeps: AF, BC, DE
.proc FindMusicFlag
    PUSH AF
    PUSH DE
    CALL FindOwnSlot
    AND $0F
    LD L,A
    RLCA
    RLCA
    RLCA
    RLCA
    AND $30
    OR L
    AND $3C                             ; page 1
    INC A
    ADD A,A
    LD E,A
    LD D,0
    LD HL,SlotWork
    ADD HL,DE
    POP DE
    POP AF
    RET
.endproc

;; Does a `CALL` statement of this ROM.
;;
;; All but `CALL MUSIC`, and on the FS-A1ST `CALL PCMPLAY`, `CALL PCMREC` and `CALL PAUSE`, need that to have been
;; given.
;; In:    HL = the text after the statement's name
;; Out:   HL = the text after the statement, carry = set if this ROM doesn't have it or it needs `CALL MUSIC`
;; Errors: Syntax error, Illegal function call, Type mismatch, Overflow, Out of memory
.proc DoStatement
    EI
    PUSH HL
    LD HL,StatementName
    CALL FindStatement
    POP HL
    RET C
    PUSH HL
    LD HL,MusicStatement
    OR A
    SBC HL,DE
    POP HL
    JR Z,Allowed
    .if MODEL = MODEL_FSA1ST
    PUSH HL
    LD HL,PcmplayStatement
    OR A
    SBC HL,DE
    POP HL
    JR Z,Allowed
    PUSH HL
    LD HL,PcmrecStatement
    OR A
    SBC HL,DE
    POP HL
    JR Z,Allowed
    PUSH HL
    LD HL,PauseStatement
    OR A
    SBC HL,DE
    POP HL
    JR Z,Allowed
    .endif
    CALL IsMusicOn
    SCF
    RET Z
    Allowed:
    CALL CheckStack
    CALL JumpToDe

    ; The statement returns here.
    EI
    OR A
    RET
.endproc

;; Goes to a routine.
;; In:    DE = the routine
.proc JumpToDe
    PUSH DE
    RET
.endproc

; retrocore: ignore=keeps:A -- `OR A` leaves A as it was
;; Checks that there are 768 bytes between the variables and the stack.
;; Keeps: A, BC, DE, HL
;; Errors: Out of memory
.proc CheckStack
    PUSH HL
    PUSH DE
    LD HL,-768 & $FFFF
    ADD HL,SP
    JP NC,InternalError::OutOfMemory
    LD DE,[ArraysEnd]
    OR A
    SBC HL,DE
    JP C,InternalError::OutOfMemory
    POP DE
    POP HL
    RET
.endproc

;; Where the statements of each letter from A to V start, from <StatementNames> on.
StatementLetters:
    .byte StatementNames - StatementNames ; A
    .byte StatementsB - StatementNames  ; B
    .byte StatementsC - StatementNames  ; C
    .byte NoStatements - StatementNames ; D
    .byte NoStatements - StatementNames ; E
    .byte NoStatements - StatementNames ; F
    .byte NoStatements - StatementNames ; G
    .byte NoStatements - StatementNames ; H
    .byte StatementsI - StatementNames  ; I
    .byte NoStatements - StatementNames ; J
    .byte StatementsK - StatementNames  ; K
    .byte StatementsL - StatementNames  ; L
    .byte StatementsM - StatementNames  ; M
    .byte NoStatements - StatementNames ; N
    .byte NoStatements - StatementNames ; O
    .byte StatementsP - StatementNames  ; P
    .byte NoStatements - StatementNames ; Q
    .byte StatementsR - StatementNames  ; R
    .byte StatementsS - StatementNames  ; S
    .byte StatementsT - StatementNames  ; T
    .byte NoStatements - StatementNames ; U
    .byte StatementsV - StatementNames  ; V

;; The names of the statements, by their first letters, without it. The last character has bit 7 set, and the address of
;; the statement follows. <STATEMENT_SPACES> stands for any number of spaces. The same byte is the end of a letter's
;; statements.
;;
;; First those with A.
StatementNames:
    .byte "UDRE", 'G' | $80
    .word AudregStatement
    .byte "PPEND", STATEMENT_SPACES, "M", 'K' | $80
    .word NoSuchFeature
    .byte "PEE", 'K' | $80
    .word NoSuchFeature
    .byte "POK", 'E' | $80
    .word NoSuchFeature

;; The end of the statements with A, and all for the letters that have none.
NoStatements:
    .byte STATEMENT_SPACES

;; The statements with B.
StatementsB:
    .byte "G", 'M' | $80
    .word BgmStatement
    .byte STATEMENT_SPACES

;; The statements with C.
StatementsC:
    .byte "ONT", STATEMENT_SPACES, "M", 'K' | $80
    .word NoSuchFeature
    .byte "OPY", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte "ONV", 'P' | $80
    .word NoSuchFeature
    .byte "ONV", 'A' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with I.
StatementsI:
    .byte "NM", 'K' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with K.
StatementsK:
    .byte "EY", STATEMENT_SPACES, "O", 'N' | $80
    .word NoSuchFeature
    .byte "EY", STATEMENT_SPACES, "OF", 'F' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with L.
StatementsL:
    .byte "OAD", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with M.
StatementsM:
    .byte "K", STATEMENT_SPACES, "VOIC", 'E' | $80
    .word NoSuchFeature
    .byte "K", STATEMENT_SPACES, "VE", 'L' | $80
    .word NoSuchFeature
    .byte "K", STATEMENT_SPACES, "VO", 'L' | $80
    .word NoSuchFeature
    .byte "K", STATEMENT_SPACES, "TEMP", 'O' | $80
    .word NoSuchFeature
    .byte "K", STATEMENT_SPACES, "STA", 'T' | $80
    .word NoSuchFeature
    .byte "K", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte "USI", 'C' | $80
    .word MusicStatement
    .byte STATEMENT_SPACES

;; The statements with R.
StatementsR:
    .byte "EC", STATEMENT_SPACES, "M", 'K' | $80
    .word NoSuchFeature
    .byte "ECMO", 'D' | $80
    .word NoSuchFeature
    .byte "EC", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with S.
StatementsS:
    .byte "TOP", 'M' | $80
    .word StopmStatement
    .byte "ET", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte "AVE", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .byte "YNTH", 'E' | $80
    .word NoSuchFeature
    .byte STATEMENT_SPACES

;; The statements with T.
StatementsT:
    .byte "RANSPOS", 'E' | $80
    .word TransposeStatement
    .byte "EMPE", 'R' | $80
    .word TemperStatement
    .byte STATEMENT_SPACES

;; The statements with V.
StatementsV:
    .byte "OIC", 'E' | $80
    .word VoiceStatement
    .byte "OICE", STATEMENT_SPACES, "COP", 'Y' | $80
    .word VoiceCopyStatement
    .byte STATEMENT_SPACES

;; The statements with P.
StatementsP:
    .if MODEL = MODEL_FSA1ST
    .byte "AUS", 'E' | $80
    .word PauseStatement
    .endif
    .byte "LA", 'Y' | $80
    .word PlayingStatement
    .byte "LAY", STATEMENT_SPACES, "PC", 'M' | $80
    .word NoSuchFeature
    .if MODEL = MODEL_FSA1ST
    .byte "CM", STATEMENT_SPACES, "PLA", 'Y' | $80
    .word PcmplayStatement
    .byte "CM", STATEMENT_SPACES, "RE", 'C' | $80
    .word PcmrecStatement
    .endif
    .byte "CM", STATEMENT_SPACES, "FRE", 'Q' | $80
    .word NoSuchFeature
    .byte "CM", STATEMENT_SPACES, "VO", 'L' | $80
    .word NoSuchFeature
    .byte "LAY", STATEMENT_SPACES, "M", 'K' | $80
    .word NoSuchFeature
    .byte "ITC", 'H' | $80
    .word PitchStatement
    .byte STATEMENT_SPACES

;; Looks for the statement whose name is in <StatementName>.
;; In:    HL = the name
;; Out:   DE = the statement's address, carry = set if it isn't there
.proc FindStatement
    LD A,[HL]
    SUB 'A'
    RET C
    CP 'V' - 'A' + 1
    CCF
    RET C
    INC HL
    PUSH HL
    LD HL,StatementLetters
    CALL AddAToHl
    LD A,[HL]
    LD HL,StatementNames
    CALL AddAToHl
    EX DE,HL
    POP HL
    Next:
    PUSH HL
    LD A,[DE]
    INC A
    JR Z,NotFound
    CALL CompareName
    POP HL
    JR NZ,Next
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
    NotFound:
    SCF
    POP HL
    RET
.endproc

;; Compares the rest of a name with an entry of <StatementNames>.
;; In:    DE = the entry, HL = the name
;; Out:   zero = set if they are the same, DE = the entry's address of its statement if so, or else the next entry
.proc CompareName
    LD A,[DE]
    LD B,A
    AND $7F
    CP [HL]
    INC DE
    INC HL
    JR NZ,Different
    LD A,B
    OR A
    JP P,CompareName
    LD A,[HL]
    OR A
    RET Z
    Different:
    INC B

    ; Skip the spaces that <STATEMENT_SPACES> stands for.
    JR NZ,NotThis
    DEC HL
    NextSpace:
    LD A,[HL]
    CP $20
    INC HL
    JR Z,NextSpace
    DEC HL
    JR CompareName
    NotThis:
    DEC DE
    FindEnd:
    LD A,[DE]
    INC DE
    INC A
    JR Z,FindEnd
    DEC A
    JP P,FindEnd                        ; bit 7 is in the last character
    INC DE                              ; and the address
    INC DE
    RET
.endproc

;; The statements of the MSX-AUDIO that this ROM refuses.
;; Errors: Illegal function call
.proc NoSuchFeature
    JP InternalError::IllegalFunctionCall
.endproc

;; Reads a parenthesis and a number after it.
;; In:    HL = the text
;; Out:   E = the number, HL = the text after it
;; Errors: Syntax error, Illegal function call
.proc ReadFirstByte
    CALL ExpectOpen
    JP EvaluateByte
.endproc

;; Checks that a statement ends. Nothing refers to this.
;; In:    HL = the text
;; Errors: Syntax error
.proc ExpectEnd
    CALL IsStatementEnd
    JP NZ,InternalError::SyntaxError
    RET
.endproc

;; Reads a number in parentheses.
;; In:    HL = the text
;; Out:   A = the number, HL = the text after it
;; Keeps: BC
;; Errors: Syntax error, Illegal function call
.proc ReadByteArgument
    PUSH BC
    CALL ReadFirstByte
    JR ReadTwoAddresses::End
.endproc

;; Reads an address in parentheses. Nothing refers to this.
;; In:    HL = the text
;; Out:   DE = the address, A = its low byte, HL = the text after it
;; Keeps: BC
;; Errors: Syntax error, Overflow
.proc ReadAddressArgument
    PUSH BC
    CALL ExpectOpen
    JR ReadTwoAddresses::LastAddress
.endproc

;; Reads two addresses in parentheses. Nothing calls this, but <ReadByteArgument> and <ReadAddressArgument> go on in it.
;; In:    HL = the text
;; Out:   BC = the first, DE = the second, A = its low byte, HL = the text after it. For those two BC is what
;;   they put on the stack
;; Errors: Syntax error, Overflow
.proc ReadTwoAddresses
    CALL ExpectOpen
    CALL EvaluateAddress
    PUSH DE
    CALL ExpectComma
    LastAddress:
    CALL EvaluateAddress
    End:
    CALL ExpectClose
    POP BC
    LD A,E
    RET
.endproc

;; What `CALL MUSIC` without parameters stands for, in the form of <MusicStatement>: `CALL MUSIC(1,0,1,1,1)`.
DefaultMusic:
    .byte 3                             ; strings
    .byte 1                             ; with the rhythm
    .byte 0
    .byte 1, 1, 1, 0, 0, 0, 0, 0, 0     ; each string's channels

;; `CALL MUSIC`, with the mode, a 0 and the channels of each string: takes memory for the player and starts it. All
;; variables are cleared, as by `CLEAR`.
;;
;; The mode is 1 for the rhythm and 0 for none. Each of up to 9 strings of `PLAY` can have several channels, 9 in all,
;; or 6 with the rhythm.
;;
;; The parameters go to <LineBuffer>: the number of strings, the mode, the 0, and the channels.
;; In:    HL = the text after `MUSIC`
;; Errors: Syntax error, Illegal function call
.proc MusicStatement
    PUSH HL
    CALL IsMusicOn
    CALL Z,PrepareMusic
    LD HL,DefaultMusic
    LD DE,LineBuffer
    LD BC,12
    LDIR
    POP HL
    CALL IsStatementEnd
    JR Z,HaveParameters

    ; There are parameters. Clear those that may be missing.
    PUSH HL
    LD HL,LineBuffer
    LD DE,LineBuffer + 1
    LD BC,11
    LD [HL],0
    LDIR
    POP HL
    CALL ExpectOpen
    CP $2C
    JR Z,Second
    CALL EvaluateByte
    CP 2
    JP NC,InternalError::IllegalFunctionCall
    LD [LineBuffer + 1],A
    LD A,[HL]
    CP ')'
    JR Z,End
    Second:
    CALL ExpectComma
    CP $2C
    JR Z,Strings
    CALL EvaluateByte
    OR A
    JR NZ,Fail
    LD [LineBuffer + 2],A
    LD A,[HL]
    CP ')'
    JR Z,End

    ; The number of channels for each string.
    Strings:
    LD B,9
    PUSH HL
    LD HL,LineBuffer + 3
    EX [SP],HL
    LD C,0
    NextString:
    CALL ExpectComma
    PUSH BC
    CALL EvaluateByte
    POP BC
    OR A
    JR Z,Fail
    CP 10
    Fail:
    JP NC,InternalError::IllegalFunctionCall
    EX [SP],HL
    LD [HL],A
    INC HL
    INC C
    EX [SP],HL
    LD A,[HL]
    CP $29
    JR Z,StringsDone
    DJNZ NextString
    StringsDone:
    LD A,C
    LD [LineBuffer],A
    POP BC
    End:
    CALL ExpectClose
    JP NZ,InternalError::SyntaxError

    ; Check the number of channels. The rhythm takes 3, and the second parameter is added as if it were more.
    HaveParameters:
    PUSH HL
    LD HL,LineBuffer + 1
    LD A,[HL]
    AND 1
    LD D,A
    ADD A,A                             ; 3 for the rhythm
    ADD A,D
    INC HL
    ADD A,[HL]
    INC HL
    LD D,A
    LD A,[LineBuffer]
    LD B,A
    OR A
    JR Z,HaveSum
    XOR A
    NextCount:
    ADD A,[HL]
    INC HL
    DJNZ NextCount
    HaveSum:
    ADD A,D
    CP FM_CHANNELS + 1
    JR NC,Fail
    CALL CloseAllFiles

    ; Take the memory below the top, but only the first time.
    LD HL,[HighMemory]
    CALL IsMusicOn
    JR NZ,HaveWork
    LD DE,MUSIC_WORK_SIZE
    AND A
    SBC HL,DE
    LD [HighMemory],HL
    LD [MusicWork],HL
    LD A,[HookDiskSectors]              ; has a disk system set this hook?
    CP $C9                              ; `RET`: no
    JR Z,HaveWork
    LD [DiskMemoryTop],HL

    ; Start again with an empty stack below the work area. The text pointer stays on it.
    HaveWork:
    POP DE
    LD SP,HL
    PUSH DE
    CALL SetUpMusic

    ; BASIC has to set up its files and variables for less memory. Let it run <ResumeProgram>, a line that does so
    ; with `MAXFILES` and then goes on after this statement.
    LD HL,[CurrentLine]
    LD [OldLine],HL
    LD HL,ResumeProgram
    LD DE,Multiples
    LD BC,SetUpMusic - ResumeProgram
    LDIR
    LD A,[LastFile]
    LD [Multiples + 5],A                ; the number of files that there were
    POP HL
    LD A,L
    LD [Multiples + 13],A               ; where to go on, for the first `POKE`
    LD A,H
    LD [Multiples + 21],A               ; and for the second

    ; `MAXFILES` closes all files. Leave it one, in <LineBuffer>, which is not open.
    XOR A
    LD [LastFile],A
    LD HL,LineBuffer
    LD [FileTable],HL
    LD HL,LineBuffer + 2
    LD [LineBuffer],HL
    LD [HL],A
    LD HL,Multiples
    JP NextStatement
.endproc

;; A line of BASIC, in its codes, that goes into <Multiples>: `:MAXFILES=n:POKE &HF6C0,n:POKE &HF6C1,n:CONT`.
ResumeProgram:
    .byte ':', TOKEN_MAX, TOKEN_FILES, TOKEN_EQUAL, SHORT_INTEGER, 0
    .byte ':', TOKEN_POKE, HEX_CONSTANT
    .word OldText
    .byte ',', SHORT_INTEGER, 0
    .byte ':', TOKEN_POKE, HEX_CONSTANT
    .word OldText + 1
    .byte ',', SHORT_INTEGER, 0
    .byte ':', TOKEN_CONT
    .byte 0, 0, 0

;; Sets the player and the chip up for the parameters of `CALL MUSIC`. Interrupts are off afterwards.
;; In:    LineBuffer = the parameters, as <MusicStatement> leaves them
.proc SetUpMusic
    DI
    LD HL,LineBuffer
    LD A,[HL]
    LD [StringCount],A
    INC HL
    PUSH HL
    INC HL
    INC HL
    LD DE,StringChannels
    LD BC,9
    LDIR

    ; Work out a mask from the mode and the second parameter, which is always 0. Nothing uses it.
    POP HL
    LD B,[HL]
    INC HL
    LD A,[HL]
    LD HL,0
    OR A
    NextBit:
    JR Z,HaveBits
    SCF
    RR H
    RR L
    DEC A
    JR NextBit
    HaveBits:
    ADD HL,HL
    RL A
    LD L,H
    LD H,A
    LD A,B
    LD [MusicMode],A
    AND 1
    JR Z,HaveMask
    SRL H
    RR L
    SRL H
    RR L
    SRL H
    RR L
    HaveMask:
    EX DE,HL
    PUSH DE
    CALL SetUpStrings
    CALL ResetStrings
    CALL InstallHooks
    POP DE
    CALL SetUpChannels
    JP ResetDrumVolumes
.endproc

;; `CALL BGM`: says whether `PLAY` returns at once and the music goes on by itself, 1, or not, 0.
;; In:    HL = the text after `BGM`
;; Errors: Syntax error, Illegal function call
.proc BgmStatement
    CALL ReadByteArgument
    CP 2
    JP NC,InternalError::IllegalFunctionCall
    DEC A                               ; 0 for not to wait
    LD [PlayWaits],A
    RET
.endproc

;; Reads one number or two in parentheses.
;; In:    HL = the text
;; Out:   BC = the first, DE = the second, or the first if there is only one, A = the low byte of DE, HL = the text
;;   after it
;; Errors: Syntax error, Overflow
.proc ReadTwoArguments
    CALL ExpectOpen
    CALL EvaluateAddress
    LD A,[HL]
    CP ')'
    PUSH DE
    JR Z,End
    CALL ExpectComma
    CALL EvaluateAddress
    End:
    CALL ExpectClose
    POP BC
    LD A,E
    RET
.endproc

;; Checks the number of a voice. Nothing refers to this.
;; In:    DE = the number
;; Out:   carry = set if it is over 63
.proc CheckVoiceNumber
    LD A,D
    AND A
    SCF
    RET NZ
    LD A,E
    CP $40
    CCF
    RET
.endproc

;; Adds.
;; In:    A/HL = what to add
;; Out:   HL = the sum
;; Keeps: BC, DE
.proc AddAToHl
    ADD A,L
    LD L,A
    RET NC
    INC H
    RET
.endproc

;; `CALL STOPM`: stops the music.
;; In:    HL = the text after `STOPM`
;; Errors: Syntax error
.proc StopmStatement
    CALL IsStatementEnd
    JP NZ,InternalError::SyntaxError
    PUSH HL
    CALL StopMusic
    POP HL
    OR A
    RET
.endproc

;; `CALL AUDREG`: writes to a register of the FM chip. A third parameter, the MSX-AUDIO's channel, may only be 0.
;; In:    HL = the text after `AUDREG`
;; Errors: Syntax error, Illegal function call
.proc AudregStatement
    CALL ExpectOpen
    CALL EvaluateByte
    PUSH DE
    CALL ExpectComma
    CALL EvaluateByte
    PUSH DE
    LD A,[HL]
    CP ')'
    LD E,0
    JR Z,End
    CALL ExpectComma
    CALL EvaluateByte
    End:
    CALL ExpectClose
    LD A,E
    OR A
    JP NZ,InternalError::IllegalFunctionCall
    POP DE
    POP BC
    LD B,E
    CALL WriteFmRegister
    JP C,InternalError::IllegalFunctionCall
    RET
.endproc

;; Finds an array.
;; In:    HL = the text, with the array's name
;; Out:   BC = the first byte of its values, DE = the last, HL = the text after the name
;; Errors: Syntax error, Illegal function call for a string or when there is no such array
.proc FindArray
    LD A,1
    LD [SubscriptFlag],A
    CALL FindVariable
    JP NZ,InternalError::IllegalFunctionCall
    LD [SubscriptFlag],A
    LD A,[ValueType]
    CP 3                                ; a string
    JP Z,InternalError::IllegalFunctionCall

    ; DE was the array's length. It counts from its number of dimensions.
    EX DE,HL
    ADD HL,BC
    DEC HL
    EX DE,HL

    ; The sizes of the dimensions, 2 bytes each, come before the values.
    LD A,[BC]
    SCF
    RLA
    ADD A,C
    LD C,A
    RET NC
    INC B
    RET
.endproc

;; Asks whether a statement ends here.
;; In:    HL = the text
;; Out:   zero = set if so
;; Keeps: BC, DE
.proc IsStatementEnd
    DEC HL
    JP GetNextTextCharacter
.endproc

;; Ends `CALL PLAY`: puts the answer in its variable.
;; In:    HL = the answer, DE = the variable's address; the stack has the text pointer
;; Out:   HL = the text after the parenthesis
;; Errors: Syntax error, Type mismatch
.proc StoreAnswer
    CALL StoreInteger
    POP HL
    CALL ExpectClose
    RET
.endproc

;; Puts an integer in a numeric variable of any type.
;; In:    HL = the integer, DE = the variable's address, ValueType = its type
;; Errors: Type mismatch
.proc StoreInteger
    LD [Accumulator + 2],HL
    LD HL,ValueType
    LD A,[HL]
    CP 2                                ; an integer
    JR Z,Integer
    CP 4                                ; single precision
    JR Z,Single
    CP 8                                ; double precision
    JP NZ,InternalError::TypeMismatch
    LD [HL],2                           ; an integer
    PUSH DE
    CALL ConvertToType
    LD C,8
    JR Converted
    Single:
    LD [HL],2                           ; an integer
    PUSH DE
    CALL ConvertToType
    LD C,4
    Converted:
    POP DE
    LD HL,Accumulator
    JR Copy
    Integer:
    LD HL,Accumulator + 2
    LD C,2
    Copy:
    LD B,0
    LDIR
    RET
.endproc

;; `CALL PITCH`: tunes the FM voices, by the frequency of A in Hz. A second number is read, but does nothing.
;; In:    HL = the text after `PITCH`
;; Errors: Syntax error, Overflow, Illegal function call unless it is 410 to 459
.proc PitchStatement
    CALL ReadTwoArguments
    PUSH HL
    CALL SetPitch
    POP HL
    JP C,InternalError::IllegalFunctionCall
    RET
.endproc

;; `CALL TRANSPOSE`: moves the FM voices up or down by hundredths of a semitone. A second number is read, but does
;; nothing.
;; In:    HL = the text after `TRANSPOSE`
;; Errors: Syntax error, Overflow, Illegal function call for 12800 or more either way, but not for -32768,
;;   which counts as 0
.proc TransposeStatement
    CALL ReadTwoArguments
    PUSH HL
    CALL SetTransposition
    POP HL
    JP C,InternalError::IllegalFunctionCall
    RET
.endproc

.if MODEL = MODEL_FSA1ST
;; `CALL PCMPLAY`: plays samples from an array, from memory or from video RAM.
;;
;; The forms are `(array,length,rate)`, where the length may be left out, and `(@start,end,rate)`, with `,S` after the
;; rate for video RAM. The rate is 0 for 15.75 kHz to 3 for 3.9375 kHz.
;; In:    HL = the text after `PCMPLAY`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow, Type mismatch, Illegal function call
.proc PcmplayStatement
    LD DE,Bios::PlaySamples
    JR PcmrecStatement::Common
.endproc

;; `CALL PCMREC`: records samples to an array, to memory or to video RAM.
;;
;; The forms are those of <PcmplayStatement>, with two more numbers that may follow the rate: the level that starts the
;; recording, 0 to 127, and 1 to make silence shorter. The `S` for video RAM comes after them. Without them it needs
;; their commas, `(@start,end,rate,,,S)`, as <ReadRecordOptions> would take it for a variable with the level.
;; In:    HL = the text after `PCMREC`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow, Type mismatch, Illegal function call
.proc PcmrecStatement
    LD DE,Bios::RecordSamples
    Common:
    LD [LineBuffer],DE                  ; the routine of the BIOS
    XOR A
    LD [LineBuffer + 4],A
    LD [LineBuffer + 5],A
    CALL ExpectOpen

    ; An array, or addresses after an `@`?
    LD A,[HL]
    CP '@'
    JR Z,FromAddress
    CALL FindArrayLength

    ; The length of the samples can't be over the array's.
    CALL ExpectComma
    LD A,[HL]
    CP ','
    JR Z,HaveLength
    PUSH DE
    PUSH BC
    CALL EvaluateAddress
    POP BC
    EX [SP],HL
    OR A
    SBC HL,DE
    JP C,InternalError::IllegalFunctionCall
    POP HL
    HaveLength:
    PUSH BC
    PUSH DE
    CALL ExpectComma
    CALL EvaluateByte
    PUSH DE                             ; the rate
    CALL ReadRecordOptions
    POP DE
    CALL ExpectClose
    LD A,E
    CP 4                                ; one of the four rates
    JP NC,InternalError::IllegalFunctionCall
    LD [LineBuffer + 2],HL
    POP BC                              ; the length
    POP HL                              ; the start
    JR Start
    FromAddress:
    CALL CheckNextCharacter
    .byte '@'

    ; The first and the last address each have 17 bits at most.
    CALL EvaluateExpression
    PUSH HL
    CALL SplitAddress
    CALL CheckHigh
    EX [SP],HL
    PUSH BC
    CALL ExpectComma
    CALL EvaluateExpression
    PUSH HL
    CALL SplitAddress
    CALL CheckHigh
    EX [SP],HL
    PUSH BC
    CALL ExpectComma
    CALL EvaluateByte
    PUSH DE
    CALL ReadRecordOptions
    LD A,[HL]
    CP ','
    JR NZ,FromMemory
    CALL GetNextTextCharacter
    CALL CheckNextCharacter
    .byte 'S'
    CALL ExpectClose

    ; Video RAM: the stack has the rate, the last address and the first. The length is their difference and 1.
    LD [LineBuffer + 2],HL
    POP DE
    LD A,E                              ; the rate
    EX AF,AF'
    POP HL                              ; HL and A = the last address
    POP BC
    LD A,C
    POP DE                              ; BC and DE = the first
    POP BC
    LD B,A
    OR A
    SBC HL,DE
    SBC A,C
    JR C,Fail
    PUSH DE
    LD DE,1
    ADD HL,DE
    ADC A,0
    POP DE

    ; For the BIOS, E and HL have the start, and D and BC the length.
    EX DE,HL
    LD B,D
    LD D,A
    LD A,C
    LD C,E
    LD E,A
    EX AF,AF'
    CP 4
    JR NC,Fail
    SET 7,A                             ; bit 7: video RAM

    ; A is the rate and bit 7 for video RAM. The bits of the options join it.
    Start:
    PUSH BC
    LD BC,[LineBuffer + 4]
    OR C
    OR B
    POP BC
    LD IY,[LineBuffer]
    CALL JumpToRoutine
    JR NC,Done

    ; The error is either a rate that is too high or STOP. STOP ends the program, too, unless that is a cartridge's.
    DEC A
    JP Z,InternalError::IllegalFunctionCall
    LD A,[ProgramInRom]
    OR A
    JR NZ,Done
    LD A,3
    LD [BreakFlag],A
    Done:
    OR A
    LD HL,[LineBuffer + 2]
    RET
    JumpToRoutine:
    JP [IY]

    ; Main memory has only the first 64K.
    FromMemory:
    CALL ExpectClose
    LD [LineBuffer + 2],HL
    POP DE
    LD A,E
    EX AF,AF'
    POP HL
    POP BC
    LD A,C
    OR B
    JR NZ,Fail
    POP DE
    POP BC
    LD A,C
    OR B
    JR NZ,Fail
    SBC HL,DE
    JR C,Fail
    INC HL
    EX DE,HL
    LD C,E
    LD B,D
    EX AF,AF'
    CP 4
    JR C,Start
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; Checks the high part of an address for the samples.
;; In:    HL = the high 16 bits of the address
;; Errors: Illegal function call unless it is 0 or 1
.proc CheckHigh
    LD A,L
    AND $FE
    OR H
    JR NZ,PcmrecStatement::Fail
    RET
.endproc

;; Splits the value of an expression into the halves of an address.
;; In:    Accumulator = the value
;; Out:   HL = the high 16 bits, BC = the low ones
;; Errors: Type mismatch for a string, Overflow
.proc SplitAddress
    ; An integer is an address in the first 64K.
    CALL GetValueType
    LD BC,[Accumulator + 2]
    LD HL,0
    RET M
    JP Z,InternalError::TypeMismatch

    ; The high half is the value divided by 65536.
    LD HL,Accumulator
    LD DE,SplitValue
    LD BC,8
    LDIR
    LD HL,SizeOf64K
    LD DE,Argument
    LD C,8
    LDIR
    CALL Basic::DivideDouble
    AND A
    CALL Basic::RoundDown
    CALL AccumulatorToAddress
    PUSH DE

    ; The low half is the value less 65536 times the high half.
    EX DE,HL
    CALL FloatUnsigned
    CALL Basic::SingleToDouble
    LD BC,$6545
    LD DE,$6053
    CALL Basic::MultiplySingle
    LD HL,Accumulator
    LD DE,Argument
    LD BC,8
    LDIR
    LD HL,SplitValue
    LD DE,Accumulator
    LD C,8
    LDIR
    CALL Basic::SubtractDouble
    CALL AccumulatorToAddress
    LD C,E
    LD B,D
    POP HL
    RET
.endproc

;; 65536 as a double-precision number of BASIC.
SizeOf64K:
    .byte $45, $65, $53, $60, $00, $00, $00, $00

;; Reads the options of `CALL PCMREC` after the rate, if there are any: the level and the compression.
;; In:    HL = the text after the rate, the word at <LineBuffer> = the routine of the BIOS
;; Out:   the bits of the options for the BIOS at <LineBuffer> + 4 and + 5, HL = the text after them; for another
;;   statement than `CALL PCMREC` nothing changes
;; Errors: Syntax error, Overflow, Illegal function call
.proc ReadRecordOptions
    PUSH HL
    LD BC,Bios::RecordSamples
    LD HL,[LineBuffer]
    OR A
    SBC HL,BC
    POP HL
    RET NZ
    LD A,[HL]
    CP ','
    RET NZ
    CALL GetNextTextCharacter
    CP ','
    JR Z,Compression
    CALL EvaluateByte
    LD A,E
    CP $80
    JP NC,InternalError::IllegalFunctionCall
    AND $78                             ; bits 3 to 6: the level, in steps of 8
    LD [LineBuffer + 4],A
    Compression:
    CALL IsStatementEnd
    CP ','
    RET NZ
    CALL GetNextTextCharacter
    CP ','
    RET Z
    CALL EvaluateByte
    LD A,E
    CP 2
    JP NC,InternalError::IllegalFunctionCall
    ADD A,A                             ; bit 2
    ADD A,A
    LD [LineBuffer + 5],A
    RET
.endproc

;; `CALL PAUSE`: waits some milliseconds, 0 to 65535. CTRL+STOP ends it.
;; In:    HL = the text after `PAUSE`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Overflow
.proc PauseStatement
    CALL ExpectOpen
    CALL EvaluateAddress
    CALL ExpectClose
    PUSH HL
    CALL WaitMilliseconds
    POP HL
    OR A
    RET
.endproc

;; Waits by the turbo R's timer, or until CTRL+STOP is pressed.
;; In:    DE = the milliseconds
.proc WaitMilliseconds
    EX DE,HL
    LD DE,LONGEST_WAIT
    NextPart:
    OR A
    SBC HL,DE
    JR C,LastPart
    LD C,E
    CALL WaitForSlowTimer
    LD A,[BreakFlag]
    CP 3                                ; CTRL+STOP
    RET Z
    JR NextPart
    LastPart:
    ADD HL,DE
    LD A,L
    OR A
    RET Z
    LD C,L
    JP WaitForSlowTimer
.endproc
.endif

;; `CALL TEMPER`: chooses the temperament of the FM voices, 0 to 21.
;; In:    HL = the text after `TEMPER`
;; Errors: Syntax error, Illegal function call
.proc TemperStatement
    CALL ReadByteArgument
    LD C,A
    CALL SetTemperament
    JP C,InternalError::IllegalFunctionCall
    RET
.endproc

;; Finds the slot that is at $4000: this ROM's.
;; Out:   A = the slot, as <Bios::SelectSlot> takes it
;; Keeps: BC, DE, HL
.proc FindOwnSlot
    PUSH BC
    PUSH DE
    PUSH HL
    LD B,1                              ; page 1
    CALL FindSlotOfPage
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Finds the slot that is in a page now.
;; In:    B = the page, 0 to 3
;; Out:   A = the slot
.proc FindSlotOfPage
    IN A,[SlotSelect]
    CALL ShiftToPage
    AND 3
    LD E,A
    LD D,0
    LD HL,ExpandedSlots
    ADD HL,DE
    LD A,[HL]
    AND $80
    OR E
    RET P
    LD E,A
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    RLCA
    RLCA
    CALL ShiftToPage
    AND $0C
    OR E
    RET
.endproc

; retrocore: ignore=keeps:BC -- INC B and DEC B leave B as it was
;; Shifts a slot register right until a page's two bits are in place.
;; In:    A = the register, B = the page
;; Out:   A = the register shifted by twice the page
;; Keeps: BC, DE, HL
.proc ShiftToPage
    INC B
    DEC B
    RET Z
    PUSH BC
    Next:
    RRCA
    RRCA
    DJNZ Next
    POP BC
    RET
.endproc

;; Silences the chip and sets its channels up: voice 0, no transposition, and equal temperament.
.proc SetUpChannels
    CALL SilenceFm
    LD IX,FmChannels
    LD BC,FM_CHANNELS * 256
    NextChannel:
    LD A,C
    ADD A,FM_FREQUENCY                  ; the first of the channel's registers
    LD [IX + CHANNEL_REGISTER],A
    LD [IX + CHANNEL_VOLUME],4
    LD [IX + CHANNEL_FINE_VOLUME],0
    LD [IX + CHANNEL_PITCH],0
    LD [IX + CHANNEL_PITCH + 1],0
    LD [IX + CHANNEL_TRANSPOSE],0
    LD [IX + CHANNEL_TRANSPOSE + 1],0
    LD DE,CHANNEL_SIZE
    ADD IX,DE
    INC C
    DJNZ NextChannel
    LD A,[MusicMode]
    AND 1
    CALL NZ,SetUpRhythm
    LD C,9                              ; equal temperament
    CALL SetTemperament
    LD IX,FmChannels
    LD A,[MusicMode]
    AND 1
    LD B,FM_CHANNELS
    JR Z,NextVoice
    LD B,FM_RHYTHM_CHANNELS             ; the rhythm takes the others
    NextVoice:
    PUSH BC
    LD C,0
    CALL SetVoice
    POP BC
    LD DE,CHANNEL_SIZE
    ADD IX,DE
    DJNZ NextVoice
    RET
.endproc

;; Checks for a comma.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
.proc ExpectComma
    CALL CheckNextCharacter
    .byte ','
    RET
.endproc

;; Checks for an opening parenthesis.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
.proc ExpectOpen
    CALL CheckNextCharacter
    .byte '('
    RET
.endproc

;; Checks for a closing parenthesis.
;; In:    HL = the text
;; Out:   HL = the text after it, and as <CheckNextCharacter>
;; Errors: Syntax error
.proc ExpectClose
    CALL CheckNextCharacter
    .byte ')'
    RET
.endproc

;; `CALL VOICE`: sets the voices of the FM channels. Each is `@` and a number, or an array with a voice as <Voices> has
;; them. Those left out stay.
;;
;; They go to <LineBuffer>: for each channel its number, then 0 and the voice's number, or $FF and the array's address.
;; $FF is the end.
;; In:    HL = the text after `VOICE`
;; Errors: Syntax error, Illegal function call
.proc VoiceStatement
    CALL CheckNextCharacter
    .byte '('
    LD DE,LineBuffer
    LD B,FM_CHANNELS
    NextParameter:
    LD A,[HL]
    CP $2C
    JR Z,Omitted
    PUSH BC
    LD A,FM_CHANNELS
    SUB B
    LD [DE],A
    INC DE
    PUSH DE
    LD A,[HL]
    CALL ReadVoice
    LD A,0
    JR C,HaveKind
    CPL
    HaveKind:
    EX [SP],HL
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX [SP],HL
    POP DE
    POP BC
    LD A,[HL]
    CP ')'
    JR Z,End
    Omitted:
    CALL CheckNextCharacter
    .byte ','
    DJNZ NextParameter
    End:
    CALL CheckNextCharacter
    .byte ')'
    JP NZ,InternalError::SyntaxError
    LD A,$FF
    LD [DE],A
    CALL SetVoices
    JP C,InternalError::IllegalFunctionCall
    RET
.endproc

;; Sets the voices that <VoiceStatement> has read.
;; In:    LineBuffer = the voices
;; Out:   carry = clear; for a voice over 63 it doesn't return, see below
;; Keeps: HL
.proc SetVoices
    PUSH HL
    LD HL,LineBuffer
    Next:
    LD A,[HL]
    CP $FF
    JR Z,Done
    INC HL
    CALL FindChannelBlock
    LD A,[HL]
    INC HL
    OR A
    JR Z,Numbered
    LD C,[HL]                           ; the array's address
    INC HL
    LD B,[HL]
    PUSH HL
    CALL SetArrayVoice
    CALL NextChannelBlock
    JR Set
    Numbered:
    LD C,[HL]
    LD A,C
    CP FM_VOICE_COUNT
    CCF

    ; A bug: the text pointer is on the stack here, so this goes there. `CALL VOICE(*)` does that.
    RET C
    INC HL
    PUSH HL
    CALL SetVoice
    CALL NextChannelBlock
    Set:
    POP HL
    INC HL
    JR Next
    Done:
    POP HL
    OR A
    RET
.endproc

;; Goes to the next channel's block. <SetVoices> does this for nothing, as it finds each block by its number.
;; In:    IX = a channel's block
;; Out:   IX = the next one
;; Keeps: A, BC, DE, HL
.proc NextChannelBlock
    PUSH BC
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP BC
    RET
.endproc

;; Finds a channel's block.
;; In:    A = the channel, from 0 on
;; Out:   IX = its block
;; Keeps: BC, DE, HL
.proc FindChannelBlock
    LD IX,FmChannels
    OR A
    RET Z
    PUSH BC
    LD BC,CHANNEL_SIZE
    Next:
    ADD IX,BC
    DEC A
    JR NZ,Next
    POP BC
    RET
.endproc

;; `CALL VOICE COPY`: copies a voice, of 32 bytes, from <Voices>, <UserVoice> or an array to <UserVoice>, which is voice
;; 63, or an array.
;;
;; The parameters go to <LineBuffer>, 5 bytes each: $FF for an array and 0 for a voice, its address or number, and an
;; array's length.
;; In:    HL = the text after `VOICE COPY`
;; Errors: Syntax error, Illegal function call
.proc VoiceCopyStatement
    CALL CheckNextCharacter
    .byte '('
    CALL ReadVoice
    CCF                                 ; carry is set for a number
    SBC A,A
    LD [LineBuffer],A
    LD [LineBuffer + 1],DE
    LD [LineBuffer + 3],BC
    CALL CheckNextCharacter
    .byte ','
    CALL ReadVoice
    CCF
    SBC A,A
    LD [LineBuffer + 5],A
    LD [LineBuffer + 6],DE
    LD [LineBuffer + 8],BC
    JR NZ,End                           ; an array has no number to check
    LD A,E
    CP $20                              ; <CopyVoice> refuses the others but 63
    JR C,ReadVoice::Fail
    End:
    CALL CheckNextCharacter
    .byte ')'
    JP NZ,InternalError::SyntaxError
    PUSH HL

    ; Two arrays won't do.
    LD HL,LineBuffer
    LD A,[LineBuffer + 5]
    AND [HL]
    JR NZ,ReadVoice::Fail
    CALL CopyVoice
    JR C,ReadVoice::Fail
    POP HL
    RET
.endproc

;; Reads `@` and the number of a voice, or the name of an array.
;;
;; A `*` gives 255, which no statement takes.
;; In:    HL = the text, A = its first character
;; Out:   carry = set for a number: DE = the number; or carry = not set for an array: DE = its first byte, BC = its
;;   length, HL = the text after it
;; Errors: Syntax error, Illegal function call for a voice over 63 or an array of less than 32 bytes
.proc ReadVoice
    CP '@'
    JR Z,Numbered
    CP TOKEN_TIMES
    JR NZ,Array
    CALL GetNextTextCharacter
    LD DE,255
    SCF
    RET
    Numbered:
    CALL GetNextTextCharacter
    CALL EvaluateByte
    CP FM_VOICE_COUNT
    RET C
    Fail:
    JP InternalError::IllegalFunctionCall
    Array:
    CALL FindArrayLength
    LD A,E
    AND $E0                             ; 32 or more
    OR D
    JR Z,Fail
    PUSH DE
    LD E,C
    LD D,B
    POP BC
    RET
.endproc

;; Finds an array and its length.
;; In:    HL = the text, with the array's name
;; Out:   BC = the first byte of its values, DE = their length, HL = the text after the name
;; Errors: as <FindArray>
.proc FindArrayLength
    CALL FindArray
    EX DE,HL
    OR A
    SBC HL,BC
    INC HL
    EX DE,HL
    RET
.endproc

;; Copies a voice.
;; In:    LineBuffer = from where and where to, as <VoiceCopyStatement> has them
;; Out:   carry = set if it can't be
.proc CopyVoice
    LD A,[LineBuffer + 5]
    LD HL,[LineBuffer + 6]
    OR A
    JR NZ,HaveDestination
    LD A,L
    INC A
    SCF
    RET Z
    CP USER_VOICE + 1
    SCF
    RET NZ
    LD HL,UserVoice
    HaveDestination:
    PUSH HL
    LD A,[LineBuffer]
    LD HL,[LineBuffer + 1]
    OR A
    JR NZ,Copy

    ; The voices that are the chip's own instruments can't be copied.
    LD A,L
    CP $FF
    JR Z,Fail
    LD C,A
    CALL FindInstrument
    JR Z,Fail
    CALL FindVoice
    Copy:
    POP DE
    LD BC,FM_VOICE_SIZE
    DI
    LDIR
    OR A
    EI
    RET
    Fail:
    POP HL
    SCF
    RET
.endproc

;; Finds a voice.
;; In:    L = its number
;; Out:   HL = its 32 bytes, in <Voices> or, for 63, <UserVoice>
.proc FindVoice
    LD A,L
    CP USER_VOICE
    LD HL,UserVoice
    RET Z
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,Voices
    ADD HL,DE
    RET
.endproc
