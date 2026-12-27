; retrocore: style=strict

;; PLAY ($5746-$59E1)
;;
;; The `PLAY` statement with FM voices, and `CALL PLAY`, which asks whether music plays.
;;
;; BASIC's `PLAY` calls <HookPlayStatement> first, and <PlayFmStatement> then does its work instead. It is much like
;; BASIC's own: the strings are taken in turns, each until its queue has no room for more, and what is left of it is
;; kept in its block. But there are up to 12 strings: those for the FM channels, one for the rhythm, and the PSG's
;; three.
;;
;; A string's block is the same as those of BASIC's <VoiceA>, with a few bytes more. The PSG's strings use BASIC's, and
;; the others' are in the work area at <MusicWork>, as all queues are. <PlayVoice> has the string's number, from 0 on.
;;
;; The queue of an FM string has commands: a byte and what belongs to it, of which ticks have the low byte first.
;;
;; - $00 to $7F: plays a pitch, <PlayFmNote>. If the byte is not 0 the next has 256ths of a semitone. The ticks follow.
;; 0 is a rest.
;; - $80 to $8A: <TickCommands>.
;; - $C0 to $DF: plays the drums of the low 5 bits. The drums with an accent follow, and the ticks.
;; - $FF: the end.
;;
;; The PSG's queues are as in BASIC.

;; `CALL PLAY`: puts -1 in a variable if a string plays, or if any does for the string 0. Otherwise it puts 0 there.
;; In:    HL = the text after `PLAY`
;; Errors: Syntax error, Type mismatch, Illegal function call
.proc PlayingStatement
    CALL ReadFirstByte
    LD A,[StringTotal]
    CP E
    JP C,InternalError::IllegalFunctionCall
    LD A,E
    PUSH HL
    CALL IsPlaying
    EX [SP],HL
    CALL ExpectComma
    CALL FindVariable
    EX [SP],HL
    JP StoreAnswer
.endproc

;; Asks whether a string plays.
;; In:    A = the string from 1 on, or 0 for any
;; Out:   HL = $FFFF if so, or else 0
.proc IsPlaying
    LD HL,[StringsPlaying]
    OR A
    JR NZ,NextString
    LD A,H
    AND $1F
    OR L
    JR Z,Done
    LD A,$FF
    Done:
    LD L,A
    LD H,A
    RET
    NextString:
    SRL H
    RR L
    DEC A
    JR NZ,NextString
    SBC A,A                             ; carry has the string's bit
    JR Done
.endproc

;; Works out <Basic::CintFunction> with BASIC's ROM at $4000. The number may need the part of BASIC that is there, where
;; this ROM is now, so <PlayFmStatement> copies this to RAM at <CALL_CINT_PLACE>.
;; In:    Accumulator/ValueType = the number
;; Out:   HL = the integer
;; Errors: Type mismatch, Overflow
.proc CallCintCode
    LD A,[MusicSlot]
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,[ExpandedSlots]
    LD H,$40
    CALL Bios::SelectSlot
    POP HL
    POP DE
    POP BC
    CALL $2F8A

    ; This ROM's slot again.
    POP AF
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD H,$40
    CALL Bios::SelectSlot
    POP HL
    POP DE
    POP BC
    POP AF
    EI
    RET
.endproc

;; The string that takes the place of an empty one, which would be skipped without being counted as ended, so that
;; `PLAY` would never end.
BlankMusic:
    .byte " "

;; Does `PLAY` in BASIC's place: <HookPlayStatement> goes here.
;; In:    HL = the text after `PLAY`
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call, Out of memory, Internal error
.proc PlayHook
    CALL CheckStack
    CALL PlayFmStatement
    PUSH HL

    ; The hook's return would go on in BASIC's routine. Find that return address behind what <Bios::CallSlotInline>
    ; has on the stack, which is more for a secondary slot, and take it out.
    LD A,[MusicSlot]
    DI
    ADD A,A
    LD HL,8
    JR NC,HaveOffset
    LD L,16
    HaveOffset:
    ADD HL,SP
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,BASIC_PLAY_RETURN
    OR A
    SBC HL,DE
    JP NZ,InternalError                 ; this BASIC is another
    POP HL
    DEC HL
    LD D,H
    LD E,L
    INC DE
    INC DE
    LD A,[MusicSlot]
    ADD A,A
    LD BC,8
    JR NC,Move
    LD C,16
    Move:
    LDDR
    EI
    POP HL
    POP HL
    RET
.endproc

;; `PLAY`: turns strings of commands into notes.
;;
;; `#2,` or `#3,` in front means that the first strings are for the FM channels and the rhythm. Without it, or with
;; `#0,`, there are only the PSG's three, and each of the others gets <BlankMusic>.
;; In:    HL = the text after `PLAY`, A = its first character
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call, Out of memory
.proc PlayFmStatement
    CP '#'
    JR NZ,OnlyPsg
    CALL GetNextTextCharacter
    CALL EvaluateByte
    PUSH AF
    CALL ExpectComma
    POP AF

    ; 1 is MIDI for an MSX-AUDIO.
    OR A
    JR Z,OnlyPsg
    DEC A
    JR Z,WrongMode
    SUB 3
    JR C,WithFm
    WrongMode:
    JP InternalError::IllegalFunctionCall

    ; Nothing comes here. It would have been for that.
    INC A
    JR SetMode
    OnlyPsg:
    XOR A
    LD [PlayMode],A
    PUSH HL
    LD A,[FmStringTotal]
    OR A
    JR Z,BlanksDone
    LD B,A
    NextBlank:
    PUSH BC
    LD A,B
    DEC A
    CALL FindString
    LD DE,BlankMusic
    LD [HL],1                           ; its length, and then its address
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD D,H
    LD E,L
    LD BC,VOICE_STACK_END - VOICE_STRING - 6
    ADD HL,BC

    ; The stack that is kept for it is 4 bytes: a zero that ends the strings, and a length.
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP BC
    DJNZ NextBlank
    BlanksDone:
    POP HL
    XOR A
    LD [PlayStringCount],A
    LD A,[FmStringTotal]
    JR HaveFirst
    WithFm:
    XOR A                               ; the first string is the first FM channels'
    SetMode:
    LD [PlayMode],A
    XOR A
    LD [PlayStringCount],A

    ; Keep the stack pointer that each string starts with: below the text pointer and the string's number, which will
    ; be on the stack then, and four words more.
    HaveFirst:
    PUSH HL
    LD HL,-10 & $FFFF
    ADD HL,SP
    LD [PlaySavedStack],HL
    POP HL
    PUSH AF

    ; Work out the strings, and put each one's length and address in its block.
    NextString:
    PUSH HL
    LD HL,CallCintCode
    LD DE,CALL_CINT_PLACE
    LD BC,BlankMusic - CallCintCode
    LDIR
    POP HL
    CALL EvaluateExpression
    EX [SP],HL
    PUSH HL
    CALL FreeStringOperand
    CALL LoadBcde
    LD A,E
    OR A
    JR NZ,HaveString

    ; An empty one: E = 1, and D and C have the address of BlankMusic.
    LD DE,(<BlankMusic) * 256 + 1
    LD C,>BlankMusic
    HaveString:
    POP AF
    PUSH AF
    CALL FindTickFraction
    XOR A
    LD [IX],A
    POP AF
    PUSH AF
    CALL FindString
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD D,H
    LD E,L
    LD BC,VOICE_STACK_END - VOICE_STRING - 6
    ADD HL,BC
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP BC
    POP HL
    INC B
    LD A,[StringTotal]
    DEC A                               ; the last string
    CP B
    JR C,HaveStrings
    DEC HL
    CALL GetNextTextCharacter
    JR Z,EndMissing
    PUSH BC
    CALL ExpectComma
    JR NextString

    ; The strings without text end at once.
    EndMissing:
    LD A,B
    LD [PlayVoice],A
    PUSH BC
    PUSH HL
    CALL PutMode
    POP HL
    POP BC
    CALL EndVoice
    INC B
    LD A,[StringTotal]
    DEC A
    CP B
    JR NC,EndMissing
    HaveStrings:
    DEC HL
    CALL GetNextTextCharacter
    JP NZ,InternalError::SyntaxError
    PUSH HL

    ; Take all strings in turns.
    NextTurn:
    XOR A
    NextVoice:
    PUSH AF
    LD [PlayVoice],A

    ; The commands are those of the PSG for the last three strings, and of the rhythm for the one before them if it
    ; is used.
    LD C,A
    LD A,[StringTotal]
    SUB C
    SUB 4
    LD HL,PsgCommands
    JR C,HaveCommands
    LD HL,FmCommands
    JR NZ,HaveCommands
    LD A,[MusicMode]
    AND 1
    JR Z,HaveCommands
    LD HL,RhythmCommands
    HaveCommands:
    LD [MacroCommands],HL
    LD A,C
    LD B,A
    CALL HasVoiceRoom
    JP C,VoiceDone                      ; no room for another packet
    LD A,B
    CALL FindString
    LD A,[HL]
    OR A
    JP Z,VoiceDone                      ; it has ended

    ; Go on with its string, with its stack as it was.
    LD [MacroLength],A
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD [MacroText],DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD L,VOICE_STACK_END
    CALL FindPlayField
    PUSH HL
    LD HL,[PlaySavedStack]
    DEC HL
    POP BC
    DI                                  ; no interrupt may use the stack now
    CALL MoveBlockUp
    POP DE
    LD H,B
    LD L,C
    LD SP,HL
    EI

    ; Say first which mode the packets are for.
    CALL PutMode
    JP NextMacroCommand
    LeaveVoice:
    LD A,[MacroLength]
    OR A
    JR NZ,SaveVoice
    EndString:
    CALL EndVoice

    ; Keep the string's place, and its part of the stack.
    SaveVoice:
    LD A,[PlayVoice]
    CALL FindString
    LD A,[MacroLength]
    LD [HL],A
    INC HL
    LD DE,[MacroText]
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,0
    ADD HL,SP
    EX DE,HL
    LD HL,[PlaySavedStack]
    DI
    LD SP,HL
    POP BC
    POP BC
    POP BC
    PUSH HL
    OR A
    SBC HL,DE
    JR Z,NothingKept
    LD A,$F0                            ; over 15 bytes
    AND L
    OR H
    JP NZ,InternalError::IllegalFunctionCall
    LD L,VOICE_STACK_END
    CALL FindPlayField
    POP BC
    DEC BC
    CALL MoveBlockUp
    POP HL
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    JR VoiceDone
    NothingKept:
    POP BC
    POP BC
    VoiceDone:
    EI
    POP AF
    INC A
    LD HL,StringTotal
    CP [HL]
    JP C,NextVoice

    ; Stop if CTRL+STOP was typed.
    DI
    CALL IsStopTyped
    JR Z,Stop

    ; After the first turn the music can start.
    LD A,[PlayStringCount]
    RLCA
    JR C,CheckEnded
    LD HL,PlaysReady
    INC [HL]
    LD A,[HL]
    LD [PlaysWaiting],A
    CALL StartNextPlay
    CheckEnded:
    EI
    LD HL,PlayStringCount               ; bit 7 is set after the first turn
    SET 7,[HL]
    LD A,[HL]
    LD HL,StringsDone
    CP [HL]
    JP NZ,NextTurn

    ; All strings have ended. Wait for the music if <BgmStatement> wants that.
    LD A,[PlayWaits]
    OR A
    CALL NZ,WaitForMusic
    JR NC,Finish                        ; carry is set for CTRL+STOP
    Stop:
    CALL StopMusic
    EI
    Finish:
    POP HL
    RET
.endproc

;; Ends the music of the string in <PlayVoice>, and counts it in <PlayStringCount>.
;; Keeps: BC, HL
.proc EndVoice
    LD A,[PlayStringCount]
    INC A
    LD [PlayStringCount],A
    LD E,QUEUE_END
.endproc

;; Puts a byte in the queue of the string in <PlayVoice>, waiting for room.
;; In:    E = the byte
;; Keeps: BC, DE, HL
.proc PutInVoiceQueue
    PUSH HL
    PUSH BC
    TryAgain:
    PUSH DE
    LD A,[PlayVoice]
    DI
    CALL PutInQueue
    EI
    POP DE
    JR Z,TryAgain
    Done:
    POP BC
    POP HL
    RET
.endproc

;; Puts <PlayMode> in the queue of the last FM string if it isn't the one that was last put there.
.proc PutMode
    LD HL,PlayVoice
    LD A,[FmStringTotal]
    DEC A
    CP [HL]
    RET NZ
    LD A,[PlayMode]
    LD HL,PlayModeSent
    CP [HL]
    RET Z
    LD [HL],A
    LD A,QUEUE_MODE
    OR [HL]                             ; bit 0 is the mode
    LD E,A
.endproc

;; Puts a byte in the queue as <PutInVoiceQueue> does, but interrupts are off afterwards.
;; In:    E = the byte
;; Keeps: BC, DE, HL
.proc PutInFmQueue
    PUSH HL
    PUSH BC
    TryAgain:
    PUSH DE
    LD A,[PlayVoice]
    DI
    CALL PutInQueue
    POP DE
    JR NZ,PutInVoiceQueue::Done
    EI
    JR TryAgain
.endproc

;; Tells whether the queue of the string in <PlayVoice> has room for a packet.
;; Out:   carry = set if not
;; Keeps: BC
.proc HasVoiceRoom
    LD A,[PlayVoice]
    PUSH BC
    DI
    CALL GetQueueRoom
    EI
    POP BC
    CP 8
    RET
.endproc
