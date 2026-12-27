; retrocore: style=strict

;; ERRORS, CALLS OF BASIC, AND THE STRINGS' BLOCKS ($6764-$68D9)
;;
;; BASIC's routines are at $4000 to $7FFF, as this ROM is, so <Bios::CallSlot> calls them. Their addresses are not
;; documented, but all MSX computers have them.

;; Reports Internal error.
;;
;; Each of the entries of this routine skips the others by a `LD BC,nn` that takes the next instruction for its number.
;; `CALL MUSIC`'s music stops at an error.
;; Entry: SyntaxError, IllegalFunctionCall, TypeMismatch, OutOfMemory = report those errors
.proc InternalError
    LD E,ERROR_INTERNAL
    .byte $01                           ; `LD BC,nn`: skips the next instruction
    LD E,ERROR_FILE_NOT_FOUND
    .byte $01
    LD E,ERROR_BAD_FILE_NAME
    .byte $01
    SyntaxError:
    LD E,ERROR_SYNTAX
    .byte $01
    IllegalFunctionCall:
    LD E,ERROR_ILLEGAL_FUNCTION_CALL
    .byte $01
    TypeMismatch:
    LD E,ERROR_TYPE_MISMATCH
    .byte $01
    LD E,ERROR_OVERFLOW
    .byte $01
    OutOfMemory:
    LD E,ERROR_OUT_OF_MEMORY
    CALL IsMusicOn
    PUSH DE
    CALL NZ,StopMusic
    POP DE
.endproc

;; <Basic::ReportError>.
;; In:    E = the error
.proc ReportError
    LD IX,Basic::ReportError
    JR CallBasic
.endproc

;; <Bios::InitializeSound>.
.proc InitializeSound
    LD IX,Bios::InitializeSound
    JR CallBasic
.endproc

;; <Basic::LoadVariable>.
.proc LoadVariable
    LD IX,Basic::LoadVariable
    JR CallBasic
.endproc

;; <Basic::ParseFileName>. Nothing refers to this.
.proc ParseFileName
    LD IX,Basic::ParseFileName
    JR CallBasic
.endproc

;; <Basic::FindVariable>.
.proc FindVariable
    LD IX,Basic::FindVariable
    JR CallBasic
.endproc

;; <Basic::ConvertToType>.
.proc ConvertToType
    LD IX,Basic::ConvertToType
    JR CallBasic
.endproc

.if MODEL = MODEL_FSA1ST
;; <Basic::FloatUnsigned>.
.proc FloatUnsigned
    LD IX,Basic::FloatUnsigned
    JR CallBasic
.endproc
.endif

;; Checks that the character at HL is the one after the `CALL`, and goes on as <GetNextTextCharacter>. It gives what
;; <GetNextTextCharacter> does.
;; In:    HL = the text
;; Errors: Syntax error
.proc CheckNextCharacter
    LD A,[HL]
    EX [SP],HL
    CP [HL]
    JP NZ,InternalError::SyntaxError
    INC HL
    EX [SP],HL
.endproc

;; <Basic::GetNextCharacter>.
.proc GetNextTextCharacter
    LD IX,Basic::GetNextCharacter
    JR CallBasic
.endproc

;; <Basic::EvaluateExpression>.
.proc EvaluateExpression
    LD IX,Basic::EvaluateExpression
    JR CallBasic
.endproc

;; <Basic::EvaluateAddress>.
.proc EvaluateAddress
    LD IX,Basic::EvaluateAddress
    JR CallBasic
.endproc

.if MODEL = MODEL_FSA1ST
;; <Basic::AccumulatorToAddress>.
.proc AccumulatorToAddress
    LD IX,Basic::AccumulatorToAddress
    JR CallBasic
.endproc
.endif

;; <Basic::EvaluateByte>.
.proc EvaluateByte
    LD IX,Basic::EvaluateByte
    JR CallBasic
.endproc

;; <Basic::NextStatement>.
.proc NextStatement
    LD IX,Basic::NextStatement
    JR CallBasic
.endproc

;; <Basic::CloseAllFiles>.
.proc CloseAllFiles
    LD IX,Basic::CloseAllFiles
    JR CallBasic
.endproc

;; <Basic::FreeStringOperand>.
.proc FreeStringOperand
    LD IX,Basic::FreeStringOperand
.endproc

;; Calls a routine of BASIC. It gives what the routine does, with interrupts on.
;; In:    IX = its address; the other registers are for the routine
.proc CallBasic
    LD IY,[ExpandedSlots - 1]           ; IY's high byte gets the slot of the main ROM
    CALL Bios::CallSlot
    EI
    RET
.endproc

;; Finds a string's block, past its counter.
;; In:    A = the string, from 0 on
;; Out:   HL = the address of its <VOICE_STRING>
;; Keeps: BC, DE
.proc FindString
    LD L,VOICE_STRING
    JR FindFieldOf
.endproc

;; Finds a place in the block of the string in <PlayVoice>.
;; In:    L = the place's offset
;; Out:   HL = its address
;; Keeps: BC, DE
.proc FindPlayField
    LD A,[PlayVoice]
.endproc

;; Finds a place in a string's block.
;;
;; The FM strings' blocks are in the work area. The PSG strings have BASIC's, from <VoiceA> on, except for the first two
;; bytes, the ticks to wait: those are in <PsgWaits>, as BASIC's own player would count them down.
;; In:    A = the string, from 0 on, L = the place's offset
;; Out:   HL = its address
;; Keeps: BC, DE
.proc FindFieldOf
    LD H,0
    PUSH DE
    LD E,A
    LD A,[StringTotal]
    SUB E
    SUB 4
    JR C,Psg
    LD A,E
    LD DE,WORK_STRINGS
    ADD HL,DE
    LD DE,[MusicWork]
    ADD HL,DE
    OR A
    JR Z,Done
    LD DE,STRING_SIZE
    JR Next
    Psg:
    CPL
    EX AF,AF'                           ; the PSG's voice, from 0 on
    LD A,L
    OR A
    JR NZ,NotWait
    EX AF,AF'
    LD HL,PsgWaits
    ADD A,A
    CALL AddAToHl
    POP DE
    XOR A
    RET
    NotWait:
    EX AF,AF'
    LD DE,VoiceA
    ADD HL,DE
    OR A
    JR Z,Done
    LD DE,VOICE_STACK_END + 1
    Next:
    ADD HL,DE
    DEC A
    JR NZ,Next
    Done:
    POP DE
    RET
.endproc

;; Moves a block of memory, from its last byte down.
;; In:    BC = the last byte, HL = where it goes, DE = the first byte
;; Out:   BC = where the first byte went, HL = DE
.proc MoveBlockUp
    PUSH BC
    EX [SP],HL
    POP BC
    Next:
    CALL CompareWords
    LD A,[HL]
    LD [BC],A
    RET Z
    DEC BC
    DEC HL
    JR Next
.endproc

;; Loads BC and DE from memory.
;; In:    HL = the address of E, D, C and B
;; Out:   HL = the address after them
;; Keeps: A
.proc LoadBcde
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    RET
.endproc

;; Starts the next `PLAY` in the queues, if none plays. Interrupts are off afterwards.
.proc StartNextPlay
    DI
    LD HL,[StringsPlaying]
    LD A,L
    OR H
    RET NZ
    LD HL,PlaysWaiting
    OR [HL]
    JR Z,BasicStarted
    DEC [HL]

    ; Let BASIC's own player count to 65535 instead of playing, but have it say that it plays.
    LD HL,$FFFF
    LD [VoiceA],HL
    LD [VoiceB],HL
    LD [VoiceC],HL
    INC HL
    INC HL
    LD [PsgWaits],HL
    LD [PsgWaits + 2],HL
    LD [PsgWaits + 4],HL
    LD A,$80 | 7
    LD [MusicPlaying],A
    BasicStarted:
    LD HL,PlaysReady
    LD A,[HL]
    OR A
    RET Z
    DEC [HL]
    LD A,[FmStringTotal]
    OR A
    JR Z,StringsStarted
    LD B,A
    LD HL,[MusicWork]
    LD DE,$01C8
    ADD HL,DE
    LD DE,39
    NextString:
    LD [HL],1                           ; a tick, and the first packet comes
    INC HL
    LD [HL],0
    DEC HL
    ADD HL,DE
    DJNZ NextString
    StringsStarted:
    LD HL,[AllStrings]
    LD [StringsPlaying],HL
    LD A,$FF
    LD [PlayStarted],A
    RET
.endproc

;; Checks that there is room for words on the stack.
;; In:    C = how many
;; Keeps: DE, HL
;; Errors: Out of memory
.proc CheckStackRoom
    PUSH HL
    LD HL,[ArraysEnd]
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD A,$E5
    LD A,$88                            ; less 120 bytes, for BASIC
    SUB L
    LD L,A
    LD A,$FF
    SBC A,H
    LD H,A
    JR C,Fail
    ADD HL,SP
    POP HL
    RET C
    Fail:
    JP InternalError::OutOfMemory
.endproc

;; Tells whether a character after a command can be the start of its number.
;; In:    A = the character
;; Out:   carry = set if so
;; Keeps: A, BC, DE, HL
.proc HasNumber
    CP '{'
    RET Z
    CP $7D                              ; {'}'}
    RET Z
    CP '>'
    RET Z
    CP '<'
    RET Z
    CP '&'
    RET Z
    CP '@'
    RET C
    CP 'Z' + 1
    CCF
    RET
.endproc

;; Tells the type of a value, as the BIOS's <Bios::GetValueType>. Only the FS-A1ST uses it.
;; Out:   A = the type less 3; negative for an integer, zero for a string, parity odd for single precision, or carry
;;   clear for double precision
.proc GetValueType
    LD A,[ValueType]
    CP 8                                ; double precision
    JR NC,Double
    SUB 3
    OR A
    SCF
    RET
    Double:
    SUB 3
    OR A
    RET
.endproc

;; Compares HL and DE.
;; Out:   zero = set if they are equal, carry = set if HL is lower
;; Keeps: BC, DE, HL
.proc CompareWords
    LD A,H
    SUB D
    RET NZ
    LD A,L
    SUB E
    RET
.endproc
