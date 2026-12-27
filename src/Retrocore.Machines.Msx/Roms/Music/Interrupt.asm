; retrocore: style=strict

;; THE PLAYER ($605B-$6488)
;;
;; The part of `PLAY` that runs in the timer interrupt: it counts each string's ticks, and does what is next in its
;; queue when they are over. The queues are filled by <PlayFmStatement>.
;;
;; The MSX-AUDIO's version of this can play through MIDI. That is left in part: when bit 0 of <TickMode> is set, notes,
;; voices, volumes and drums go to a routine at <MusicDriver> instead of the chip, with what it is in B. `PLAY`
;; never puts the command for that, <QUEUE_MODE> + 1, in a queue, and nothing here sets the routine.

;; Plays a tick of the music, and goes on with what the timer hook had before. <HookTimer> goes here.
;;
;; When an interrupt comes while this still works on the last one, it is only counted, and its tick is played after.
.proc MusicTick
    PUSH AF
    DI
    LD HL,MissedTicks
    LD A,[MusicBusy]
    OR A
    JR NZ,Finish
    NextTick:
    CPL
    LD [MusicBusy],A
    PUSH HL

    ; Play the first tick of the next `PLAY` at once when one ends.
    Play:
    XOR A
    LD [PlayStarted],A
    CALL PlayStrings
    LD A,[PlayStarted]
    OR A
    JR NZ,Play
    POP HL
    DI
    XOR A
    LD [MusicBusy],A
    DEC [HL]
    JP P,NextTick
    Finish:
    INC [HL]
    POP AF
    JP SavedTimerHook
.endproc

;; Plays a tick of all strings. Stops the music for CTRL+STOP, or if something else has stopped BASIC's.
.proc PlayStrings
    LD A,[MusicPlaying]
    OR A
    JR Z,Stop
    CALL IsStopTyped
    JR NZ,Go
    LD A,[MusicPlaying]
    AND $7F                             ; the PSG's strings that still play
    Stop:
    LD HL,[StringsPlaying]
    OR L
    OR H
    LD HL,PlaysReady
    OR [HL]
    CALL NZ,StopMusic
    RET
    Go:
    LD BC,[StringsPlaying]
    LD A,B
    OR C
    JR Z,Done

    ; Shift the bit of the highest string up to bit 15.
    LD L,C
    LD H,B
    LD A,[StringTotal]
    LD B,A
    LD A,16
    SUB B
    LD B,A
    NextShift:
    ADD HL,HL
    DJNZ NextShift
    LD A,[StringTotal]
    NextString:
    DEC A
    JP M,Done
    ADD HL,HL
    PUSH AF
    PUSH HL
    CALL C,PlayStringTick
    POP HL
    POP AF
    JR NextString
    Done:
    RET
.endproc

;; Plays a tick of a string.
;; In:    A = the string, from 0 on
.proc PlayStringTick
    LD [TickString],A
    DI
    LD L,0
    CALL FindFieldOf
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JR Z,Next                           ; its ticks are over
    DEC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    LD A,D
    OR E
    RET NZ
    INC HL
    Next:
    LD A,[FmStringTotal]
    LD B,A
    LD A,[TickString]
    CP B
    JP NC,PlayPsgPacket
.endproc

;; Does the next command in the queue of an FM string.
;; In:    HL = the address of the high byte of the ticks to wait, in the string's block
;; Entry: Decode = with the first byte in A
.proc NextCommand
    CALL GetByte
    RET Z
    Decode:
    INC A
    JP Z,TickEnd
    DEC A
    JP M,TickCommand

    ; A note, or a rest if the pitch is 0. DE = the pitch.
    PUSH HL
    LD D,A
    LD E,A
    JR Z,Note
    CALL GetByte
    LD E,A
    Note:
    LD L,STRING_PITCH
    CALL FindField
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    CALL GetByte
    LD C,A
    CALL GetByte
    LD [HL],A
    DEC HL
    LD [HL],C
    LD A,D
    OR A
    JP Z,ReleaseString
    CALL FindChannels                   ; IX = the string's first channel, B = how many it has
    LD L,VOICE_VOLUME
    CALL FindField
    LD C,[HL]                           ; the volume
    CALL IsMidiMode
    JP NZ,SendNote
    CALL IsRhythmString
    JP C,IgnoreRhythmNote
    NextChannel:
    PUSH BC
    PUSH DE
    CALL StartNote
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP DE
    POP BC
    DJNZ NextChannel
    RET
.endproc

;; Asks whether the music goes to <MusicDriver>.
;; Out:   zero = set if not
;; Keeps: A, BC, DE, HL
.proc IsMidiMode
    PUSH HL
    LD HL,TickMode
    BIT 0,[HL]
    POP HL
    RET
.endproc

;; <QUEUE_TIE>: goes on with the last note for as long as the next, if it has the same pitch. If it hasn't, this is an
;; ordinary note.
;;
;; What follows can be a note, or another command or a rest, before which this does nothing.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickTie
    CALL GetByte
    RET Z
    OR A
    JP M,NextCommand::Decode
    JR Z,NextCommand::Decode
    LD D,A
    CALL GetByte
    LD E,A
    PUSH HL
    LD L,STRING_PITCH
    CALL FindField
    LD A,E
    CP [HL]
    JR NZ,Compared
    INC HL
    LD A,D
    CP [HL]
    Compared:
    JP NZ,NextCommand::Note
    POP HL
    CALL GetByte
    LD C,A
    CALL GetByte
    LD [HL],A
    DEC HL
    LD [HL],C
    RET
.endproc

;; Does nothing for a note in the rhythm's string, which has only drums.
.proc IgnoreRhythmNote
    LD A,[UnusedInstrument]
    RET
    Return:
    RET
.endproc

;; Turns off the keys of the channels of the string in <TickString>.
.proc ReleaseString
    CALL IsRhythmString
    JR NC,Melody
    RET NZ                              ; the rhythm
    CALL IsMidiMode
    JP NZ,SendRelease
    JP IgnoreRhythmNote::Return
    Melody:
    CALL IsMidiMode
    JP NZ,SendRelease
    CALL FindChannels
    NextChannel:
    PUSH BC
    CALL ReleaseKey
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP BC
    DJNZ NextChannel
    RET
.endproc

;; Asks whether the string in <TickString> is an FM string for notes.
;; Out:   A = the string, carry = not set if so; if carry = set, zero = not set for the rhythm. It would be set for a
;;   string that the mode 2 adds, but <MusicStatement> doesn't allow that
;; Keeps: BC, DE
.proc IsRhythmString
    LD A,[TickString]
.endproc

;; <IsRhythmString>, for any string. It gives what <IsRhythmString> does.
;; In:    A = the string
;; Keeps: BC, DE
.proc IsRhythm
    LD HL,StringCount
    CP [HL]
    CCF
    RET NC
    PUSH AF
    LD A,[MusicMode]
    DEC A
    JR Z,Rhythm
    POP AF
    RET
    Rhythm:
    POP AF
    ADC A,A                             ; put the carry back and clear zero
    RRA
    RET
.endproc

;; Sets the voice of the channels of the string in <TickString>.
;; In:    C = the voice
.proc SetStringVoice
    CALL IsMidiMode
    JP NZ,SendVoice
    CALL IsRhythmString
    JR NC,Melody
    LD A,C
    LD [UnusedInstrument],A             ; only <IgnoreRhythmNote> reads it, for nothing
    RET
    Melody:
    PUSH BC
    CALL FindChannels
    POP DE
    LD C,E
    NextChannel:
    PUSH BC
    CALL ReleaseBeforeVoice
    POP BC
    PUSH BC
    CALL SetVoice
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP BC
    DJNZ NextChannel
    RET
.endproc

;; Finds the channels of the string in <TickString>.
;; Out:   IX = the first one's block, B = how many it has
.proc FindChannels
    LD A,[TickString]
    CALL IsRhythm
    JR NC,Melody
    JR Z,Melody
    LD IX,FmChannels + 6 * CHANNEL_SIZE
    LD B,FM_CHANNELS - FM_RHYTHM_CHANNELS
    RET
    Melody:
    LD HL,StringChannels
    OR A
    JR Z,HaveChannel

    ; Add up the channels of the strings before.
    LD B,A
    XOR A
    NextString:
    ADD A,[HL]
    INC HL
    DJNZ NextString
    HaveChannel:
    LD IX,FmChannels
    OR A
    JR Z,Done
    LD BC,CHANNEL_SIZE
    NextBlock:
    ADD IX,BC
    DEC A
    JR NZ,NextBlock
    Done:
    LD B,[HL]
    RET
.endproc

;; <QUEUE_END>: ends the string.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickEnd
    CALL ReleaseString
    LD L,STRING_PITCH
    CALL FindField
    LD [HL],0
    INC HL
    LD [HL],0
.endproc

;; Notes that the string in <TickString> doesn't play any more, and starts the next `PLAY` when it was the last.
.proc EndString
    LD A,[TickString]
    LD HL,1
    LD B,A
    OR A
    JR Z,HaveBit
    NextBit:
    ADD HL,HL
    DJNZ NextBit

    ; Clear its bit.
    HaveBit:
    EX DE,HL
    DI
    LD HL,[StringsPlaying]
    LD A,E
    AND L
    XOR L
    LD L,A
    LD A,D
    AND H
    XOR H
    LD H,A
    LD [StringsPlaying],HL
    JP StartNextPlay
.endproc

;; Does a command of a queue with bit 7 set.
;; In:    A = the command, HL = the address of the high byte of the ticks to wait
.proc TickCommand
    LD E,A
    AND QUEUE_DRUMS
    CP QUEUE_DRUMS
    JP Z,TickDrums
    LD A,E
    ADD A,A
    EX DE,HL
    ADD A,<TickCommands
    LD L,A
    LD A,0
    ADC A,>TickCommands
    LD H,A
    LD C,[HL]
    INC HL
    LD B,[HL]
    EX DE,HL
    PUSH BC                             ; go there
    RET
.endproc

;; The routines of the commands $80 to $8A.
TickCommands:
    .word TickRelease                   ; $80
    .word TickVolume                    ; <QUEUE_VOLUME>
    .word TickRegister                  ; <QUEUE_REGISTER>
    .word TickWait                      ; <QUEUE_WAIT>
    .word TickVoice                     ; <QUEUE_VOICE>
    .word TickFineVolume                ; <QUEUE_FINE_VOLUME>
    .word TickAccentVolume              ; <QUEUE_ACCENT_VOLUME>
    .word TickTie                       ; <QUEUE_TIE>
    .word TickSetMode                   ; <QUEUE_MODE>
    .word TickSetMode::Midi             ; <QUEUE_MODE> + 1
    .word SendByte                      ; $8A

;; <QUEUE_MODE>: chooses the FM chip.
;; Entry: Midi = for <QUEUE_MODE> + 1, which chooses <MusicDriver>
.proc TickSetMode
    XOR A
    .byte $01                           ; `LD BC,nn`: skips the next instruction
    Midi:
    LD A,1
    LD [TickMode],A
    JP NextCommand
.endproc

;; The command $80: turns the keys off. `PLAY` doesn't use it.
.proc TickRelease
    JP ReleaseString
.endproc

;; <QUEUE_VOLUME>: sets the volume. The next byte is that for notes, or the one for drums without an accent.
;; In:    HL = the address of the high byte of the ticks to wait
;; Entry: Done = goes on with the next command, with HL on the stack
.proc TickVolume
    PUSH HL
    CALL IsRhythmString
    POP HL
    JR NC,Melody
    JP NZ,TickDrumVolume
    JR Extra
    Melody:
    PUSH HL
    LD L,VOICE_VOLUME
    CALL FindField
    CALL GetByte
    LD [HL],A
    Done:
    POP HL
    JP NextCommand

    ; Never used: for the string of the mode 2.
    Extra:
    PUSH HL
    LD L,VOICE_VOLUME
    CALL FindField
    CALL GetByte
    LD [HL],A
    ADD A,A
    ADD A,A
    ADD A,3
    CALL AsWords
    JR Done
.endproc

;; <QUEUE_REGISTER>: writes to a register of the chip. Its number and the value follow.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickRegister
    PUSH HL
    CALL GetByte
    LD C,A
    CALL GetByte
    LD B,A
    CALL WriteFmRegister
    JR TickVolume::Done
.endproc

;; <QUEUE_WAIT>: waits. The ticks follow.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickWait
    CALL GetByte
    LD C,A
    CALL GetByte
    LD [HL],A
    DEC HL
    LD [HL],C
    RET
.endproc

;; <QUEUE_VOICE>: sets the voice. Its number follows.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickVoice
    PUSH HL
    CALL GetByte
    LD C,A
    CALL SetStringVoice
    JR TickVolume::Done
.endproc

;; <QUEUE_FINE_VOLUME>: sets the volume that is added to those of the notes or drums. It follows, from 0, the loudest,
;; to 63.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickFineVolume
    CALL IsMidiMode
    JP NZ,SendFineVolume
    PUSH HL
    CALL IsRhythmString
    JR NC,Melody
    JR Z,Extra
    CALL FindChannels                   ; for the rhythm, the block of channel 7
    LD B,1
    JR HaveChannels
    Melody:
    CALL FindChannels
    HaveChannels:
    CALL GetByte
    LD E,A
    NextChannel:
    PUSH BC
    PUSH DE
    CALL SetFineVolume
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP DE
    POP BC
    DJNZ NextChannel
    JR TickVolume::Done

    ; Never used: for the string of the mode 2.
    Extra:
    CALL GetByte
    LD E,A
    LD A,$3F
    SUB E
    CALL AsWords
    POP HL
    RET
.endproc

;; Puts a byte in BC and DE, for the MSX-AUDIO.
;; In:    A = the byte
;; Out:   BC/DE = the same
.proc AsWords
    LD C,A
    LD B,0
    LD E,A
    LD D,0
    RET
.endproc

;; <QUEUE_VOLUME> in the rhythm's string.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickDrumVolume
    PUSH HL
    LD L,STRING_DRUM_VOLUME
    CALL FindField
    CALL GetByte
    LD [HL],A
    LD E,A
    LD L,STRING_ACCENTS
    CALL FindField
    LD A,[HL]
    CPL                                 ; the drums without an accent
    CALL SetDrumVolumes
    JP TickVolume::Done
.endproc

;; <QUEUE_ACCENT_VOLUME>: sets the volume of the drums with an accent. It follows.
;; In:    HL = the address of the high byte of the ticks to wait
.proc TickAccentVolume
    PUSH HL
    LD L,STRING_ACCENT_VOLUME
    CALL FindField
    CALL GetByte
    LD [HL],A
    LD E,A
    LD L,STRING_ACCENTS
    CALL FindField
    LD A,[HL]
    CALL SetDrumVolumes
    JP TickVolume::Done
.endproc

;; Sets the volume of drums.
;; In:    A = the drums, in the low 5 bits, E = the volume, 0 to 30, 0 the loudest
;; Keeps: BC, DE, HL
.proc SetDrumVolumes
    AND $1F
    RET Z
    CALL IsMidiMode
    JP NZ,SendDrumVolumes
    PUSH BC
    PUSH DE
    LD C,A
    CALL SetDrumsVolume
    POP DE
    POP BC
    RET
.endproc

;; <QUEUE_DRUMS>: plays drums. Those with an accent follow, and the ticks.
;; In:    E = the command, HL = the address of the high byte of the ticks to wait
.proc TickDrums
    CALL GetByte
    LD D,A
    CALL GetByte
    LD C,A
    CALL GetByte
    LD [HL],A
    DEC HL
    LD [HL],C
    PUSH HL

    ; Set the volumes of the drums that have an accent now and had none the last time, or the other way round.
    LD L,STRING_ACCENTS
    CALL FindField
    LD A,D
    XOR [HL]
    JR Z,Play
    LD [HL],D
    PUSH DE
    PUSH AF
    AND D
    PUSH AF
    LD L,STRING_ACCENT_VOLUME
    CALL FindField
    LD E,[HL]
    POP AF
    CALL SetDrumVolumes
    LD A,D
    CPL
    LD D,A
    POP AF
    AND D
    PUSH AF
    LD L,STRING_DRUM_VOLUME
    CALL FindField
    LD E,[HL]
    POP AF
    CALL SetDrumVolumes
    POP DE
    Play:
    POP HL
    LD A,E
    AND $3F
    LD C,A
    CALL IsMidiMode
    JP NZ,SendDrums
    CALL StartDrums
    RET
.endproc

;; Takes a byte out of the queue of the string in <TickString>.
;; Out:   A = the byte, zero = set if there is none
;; Keeps: BC, DE, HL
.proc GetByte
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[TickString]
    DI
    CALL GetFromQueue
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Finds a place in the block of the string in <TickString>.
;; In:    L = its offset
;; Out:   HL = its address, interrupts are off
;; Keeps: BC, DE
.proc FindField
    LD A,[TickString]
    DI
    JP FindFieldOf
.endproc

;; Waits until the music is over, or CTRL+STOP was typed.
;; Out:   carry = set for CTRL+STOP; interrupts are on
.proc WaitForMusic
    EI
    CALL IsStopTyped
    SCF
    RET Z
    DI
    LD HL,[StringsPlaying]
    LD A,L
    OR H
    LD HL,PlaysReady
    OR [HL]
    JR NZ,WaitForMusic
    EI
    RET
.endproc

;; Asks whether CTRL+STOP was typed. For a program in a cartridge, whose CTRL+STOP doesn't work, the answer is no.
;; Out:   zero = set if so
;; Keeps: BC, DE, HL
.proc IsStopTyped
    LD A,[ProgramInRom]
    OR A
    RET NZ
    LD A,[BreakFlag]
    SUB 3
    OR A
    RET
.endproc

;; Sends a note to <MusicDriver>.
;; In:    DE = the pitch, C = the volume
.proc SendNote
    LD B,0
.endproc

;; Calls <MusicDriver>.
;; In:    B = what it is to do
;; Keeps: HL
.proc CallMusicDriver
    LD A,[TickString]
    PUSH HL
    CALL MusicDriver
    POP HL
    RET
.endproc

;; Tells <MusicDriver> to end the notes.
.proc SendRelease
    LD B,1
    JR CallMusicDriver
.endproc

;; Sends a voice to <MusicDriver>.
;; In:    C = the voice
.proc SendVoice
    LD B,2
    LD D,C
    JR CallMusicDriver
.endproc

;; Sends the volume of <QUEUE_FINE_VOLUME> to <MusicDriver>, as 3 for notes and 4 for the rhythm.
.proc SendFineVolume
    CALL GetByte
    LD D,A
    PUSH HL
    CALL IsRhythmString
    POP HL
    LD B,3
    JR NC,CallMusicDriver
    JR Z,CallMusicDriver
    LD B,4
    JR CallMusicDriver
.endproc

;; Sends the volume of drums to <MusicDriver>.
;; In:    A = the drums, E = the volume
;; Keeps: BC, DE, HL
.proc SendDrumVolumes
    PUSH BC
    PUSH DE
    LD D,A
    LD B,5
    CALL CallMusicDriver
    POP DE
    POP BC
    RET
.endproc

;; Sends drums to <MusicDriver>.
;; In:    C = the drums
.proc SendDrums
    LD B,6
    LD D,C
    JR CallMusicDriver
.endproc

;; The command $8A: sends a byte to <MusicDriver>, as 7.
.proc SendByte
    CALL GetByte
    LD D,A
    LD B,7
    JR CallMusicDriver
.endproc

;; Does the next packet in the queue of a PSG string.
;;
;; It has 2 bytes with the number of bytes that follow in the high 3 bits and the ticks in the rest. The volume is
;; first, with bit 7 set; an envelope's period follows if it has bit 6; and then comes the tone's period.
;; In:    A = the string, HL = the address of the high byte of the ticks to wait
.proc PlayPsgPacket
    LD A,[FmStringTotal]
    LD B,A
    LD A,[TickString]
    SUB B
    LD B,A                              ; B = the voice of the PSG
    CALL GetByte
    RET Z
    CP QUEUE_END
    JR Z,End
    LD D,A
    AND $E0
    RLCA
    RLCA
    RLCA
    LD C,A
    LD A,D
    AND $1F
    LD [HL],A
    CALL GetByte
    DEC HL
    LD [HL],A
    INC C
    NextPart:
    DEC C
    RET Z
    CALL GetByte
    LD D,A
    AND $C0
    JR NZ,Volume

    ; The tone's period.
    CALL GetByte
    LD E,A
    LD A,B
    RLCA
    CALL WritePsg
    INC A
    LD E,D
    CALL WritePsg
    DEC C
    JR NextPart
    Volume:
    LD H,A
    AND $80
    JR Z,Envelope
    LD E,D
    LD A,B
    ADD A,PSG_VOLUME_A
    CALL WritePsg
    LD A,E
    AND $10                             ; the volume is the envelope's
    LD A,PSG_ENVELOPE_SHAPE
    CALL NZ,WritePsg
    Envelope:
    LD A,H
    AND $40
    JR Z,NextPart
    CALL GetByte
    LD D,A
    CALL GetByte
    LD E,A
    LD A,PSG_ENVELOPE_PERIOD
    CALL WritePsg
    INC A
    LD E,D
    CALL WritePsg
    DEC C
    DEC C
    JR NextPart
    End:
    LD A,B
    ADD A,PSG_VOLUME_A
    LD E,0
    CALL WritePsg
    INC B

    ; Clear its bit in BASIC's flags, too.
    DI
    LD HL,MusicPlaying
    XOR A
    SCF
    NextBit:
    RLA
    DJNZ NextBit
    AND [HL]
    XOR [HL]
    LD [HL],A
    JP EndString
.endproc

;; Writes to a register of the sound chip. Interrupts are off afterwards.
;; In:    A = the register, E = the value
;; Keeps: A, BC, DE, HL
.proc WritePsg
    DI
    OUT [PsgSelect],A
    PUSH AF
    LD A,E
    OUT [PsgWrite],A
    POP AF
    RET
.endproc
