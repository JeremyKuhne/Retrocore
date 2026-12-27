; retrocore: style=strict

;; STARTING AND STOPPING THE PLAYER ($6489-$65A5)

;; Works out from <StringCount> and <MusicMode> how many strings there are, and how large their queues can be.
.proc SetUpStrings
    XOR A
    LD [PlayWaits],A
    LD A,[StringCount]
    LD HL,MusicMode
    BIT 0,[HL]                          ; the rhythm's
    JR Z,HaveRhythm
    INC A
    HaveRhythm:
    BIT 1,[HL]                          ; another of the MSX-AUDIO, never here
    JR Z,HaveExtra
    INC A
    HaveExtra:
    LD [FmStringTotal],A

    ; The PSG's three are the last.
    ADD A,3
    LD [StringTotal],A
    LD B,A
    OR $80
    LD [StringsDone],A

    ; A bit for each.
    LD HL,0
    NextBit:
    SCF
    ADC HL,HL
    DJNZ NextBit
    LD [AllStrings],HL
    LD A,[FmStringTotal]
    LD HL,QueueMasks
    CALL AddAToHl
    LD A,[HL]
    LD [QueueMask],A
    LD HL,[MusicWork]
    LD DE,WORK_QUEUE_TABLES
    ADD HL,DE
    LD [MusicQueues],HL

    ; The interrupts have 60 or 50 ticks a second.
    LD A,[ExpandedSlots]
    LD HL,Bios::Version
    CALL Bios::ReadSlot
    AND $80
    LD HL,60 * 240
    JR Z,HaveTicks
    LD HL,50 * 240
    HaveTicks:
    LD [TempoTicks],HL
    RET
.endproc

;; The size of a queue less 1, for 0 to 9 FM strings.
QueueMasks:
    .byte 127, 63, 63, 63, 31, 31, 31, 31, 31, 31

;; Silences the PSG, empties all queues and gives the FM strings their defaults.
.proc ResetStrings
    CALL InitializeSound
    DI
    XOR A
    LD [MissedTicks],A
    LD [PlaysReady],A
    LD [MusicBusy],A
    LD [PlayMode],A
    LD [PlayModeSent],A
    LD [TickMode],A
    LD [UnusedInstrument],A
    LD L,A
    LD H,A
    LD [StringsPlaying],HL

    ; The queues follow each other in the work area.
    LD A,[StringTotal]
    LD B,A
    LD HL,[MusicWork]
    LD DE,WORK_QUEUES
    ADD HL,DE
    EX DE,HL
    NextQueue:
    PUSH BC
    PUSH DE
    LD A,[StringTotal]
    SUB B
    LD [TickString],A
    LD HL,QueueMask
    LD B,[HL]
    CALL InitializeQueue
    POP DE
    POP BC
    LD A,[QueueMask]
    INC A
    LD L,A
    LD H,0
    ADD HL,DE
    EX DE,HL
    DJNZ NextQueue

    ; The PSG's strings already have BASIC's defaults.
    LD A,[FmStringTotal]
    OR A
    JR Z,Done
    LD B,A
    NextString:
    PUSH BC
    LD A,B
    DEC A
    LD L,0
    CALL FindFieldOf
    EX DE,HL
    LD HL,StringDefaults
    LD BC,STRING_SIZE
    LDIR
    POP BC
    DJNZ NextString
    Done:
    XOR A
    LD [MusicPlaying],A
    RET
.endproc

;; Sets the volume of all drums to that of a new string.
.proc ResetDrumVolumes
    LD A,[MusicMode]
    AND 1
    RET Z
    LD A,[StringDefaults + STRING_DRUM_VOLUME]
    LD E,A
    LD A,ALL_DRUMS
    CALL SetDrumVolumes
    RET
.endproc

;; The block of an FM string at the start. The drums' volume here is the one of V8.
StringDefaults:
    .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte 14                            ; <STRING_DRUM_VOLUME>
    .byte 0, 0, 0, 0
    .byte 4                             ; <VOICE_OCTAVE>
    .byte 4                             ; <VOICE_LENGTH>
    .byte 120                           ; <VOICE_TEMPO>
    .byte 8                             ; <VOICE_VOLUME>
    .res 19
    .byte 8                             ; <STRING_GATE>

;; Stops the music, empties the queues and turns the keys of the FM strings off.
.proc StopMusic
    CALL ResetStrings
    CALL ResetDrumVolumes
    LD A,[FmStringTotal]
    CALL ReleaseStrings
    RET
.endproc

;; Turns off the keys of the FM strings.
;; In:    A = how many there are
.proc ReleaseStrings
    DEC A
    RET M
    LD [TickString],A
    PUSH AF
    CALL ReleaseString
    POP AF
    JR ReleaseStrings
.endproc
