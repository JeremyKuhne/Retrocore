; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the sound's driver ($4179B8-$417D27 and $436C88-$43701F)
;;
;; The driver .Sound, resource 'DRVR' 3. The hardware plays a byte of a buffer in memory (<SoundBase>) for each line of
;; the screen, <SOUND_WORDS> in a frame, so a task of the vertical blanking's (<SoundTask>) fills the buffer 60 times a
;; second. A write's data starts with a word that chooses one of three ways to make the sound (<SoundKind>).
;;
;; *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), has the driver and its records.

;; The word at the start of the data that is written to the sound's driver.
.enum SoundKind
    ;; Square waves, one tone of <SQUARE_TONE_BYTES> after the other. Any negative word has these.
    ;; Also: swMode (INSIDEMAC3)
    SQUARE = -1
    ;; A sound that is all in the data, a <FreeSound>.
    ;; Also: ffMode (INSIDEMAC3)
    FREE = 0
    ;; Up to four tones at once: the address of a <FourTones> follows. Any positive word has these.
    ;; Also: ftMode (INSIDEMAC3)
    FOUR_TONES = 1
.endenum

;; The data for <SoundKind::FREE>, as offsets.
.enum FreeSound
    ;; How far to go in the bytes for each line of the screen, in 65,536ths: a long. The documents call it "count".
    STEP = 2
    ;; The bytes, one for each level of the sound.
    ;; Also: waveBytes (INSIDEMAC3)
    BYTES = 6
.endenum

;; What the driver plays for <SoundKind::FOUR_TONES>, as offsets. The driver counts and keeps its place in it.
.enum FourTones
    ;; How many ticks it is to play yet: a word.
    ;; Also: duration (INSIDEMAC3)
    TICKS = 0
    ;; Of each of the four tones, how far to go in its 256 bytes for each line of the screen, in 65,536ths, and where it
    ;; is: two longs each. The addresses of the four tones' bytes follow.
    ;; Also: sound1Rate (INSIDEMAC3)
    TONES = 2
.endenum

;; The bytes of a square wave's tone: words for how many of the VIA's counts half a wave has, for the level, and for how
;; many ticks it plays.
SQUARE_TONE_BYTES = 6

;; Of <Via::AUXILIARY_CONTROL>: timer 1 makes a square wave on port B's bit 7.
TIMER_1_SQUARE_WAVE = %11000000

;; How many bytes the sound's buffer has. The sound's are the high ones of its words.
SOUND_BUFFER_BYTES = SOUND_WORDS * 2

;; Half of the words of sound in a frame.
HALF_SOUND = SOUND_WORDS / 2

;; Where the one tone that changes is put first: the buffer's word 70.
FIRST_TONE_WORD = 70

;; Where a free sound is put first: the buffer's word 32.
FIRST_FREE_WORD = 32

;; Of <SoundTimerStopped>: the driver has stopped the timer.
STOPPED_HERE_BIT = 7

;; The control call for the volume.
SET_VOLUME = 2

;; The calls that <SoundDriver> takes.
SOUND_CALLS = RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS
.if SE_ROM

;; What <QuietSound> fills the sound's buffer with: the middle of the levels.
SILENT_LEVEL = $80
.endif

    .if SE_ROM
    RomBlock 9, SoundDriver, XppDriver
    .else
    RomBlock 1, SoundDriver, SonyDriver
    .endif

;; The driver .Sound, from its <DriverHeader> on.
SoundDriver:
    DriverStart SoundDriver, SOUND_CALLS, OpenSound, PrimeSound, ControlSound, SoundStatus, CloseSound
    .byte 6, ".Sound", $20

;; Opens the sound's driver, with the volume of the settings.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc OpenSound
    move.l a1,[SoundDevice].w
    bsr QuietSound
    move.b [SPVolCtl].w,d0
    bsr.w SetSpeaker
    clr.b [SoundPlaying].w
    Done:
    moveq #0,d0
    rts
.endproc

;; Stops the sound, at a call that ends the driver's requests.
;; Out: d0 = 0, d1, a0-a1 = changed
;; Keeps: d4-d7, a4-a7
.proc StopSound
    clr.w [CurPitch].w
.endproc

;; Closes the sound's driver.
;; Out: d0 = 0, d1, a0-a1 = changed
;; Keeps: d4-d7, a4-a7
.proc CloseSound
    bsr StopTask
    bsr QuietSound
    bra OpenSound::Done
.endproc

;; Stops the square wave, and puts the same level in all of the sound's buffer.
;; Out: d0 = the level, 4 bytes of it, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc QuietSound
    .if SE_ROM
    move.b #SILENT_LEVEL,d0
    bsr FillWithLevel
    .else
    bsr FillWithFirst
    .endif

    ;; Stops timer 1, unless it is stopped.
    ;; Out: a0 = changed
    ;; Keeps: d0-d7, a1-a7
    StopTimer:
    movea.l [ViaAddress].w,a0
    tst.b [SoundTimerStopped].w
    bne Done
    andi.b #~TIMER_1_SQUARE_WAVE & $FF,[Via::AUXILIARY_CONTROL,a0]
    st [SoundTimerStopped].w
    Done:
    rts
.endproc

;; Takes <SoundTask> from the vertical blanking's queue.
;; Out: d0 = changed, a0-a1 = changed
.proc StopTask
    tst.b [SoundPlaying].w
    beq Done
    lea [SoundTask].w,a0
    Trap VRemove
    clr.b [SoundPlaying].w
    Done:
    rts
.endproc

;; Fills the sound's buffer with one byte, which makes no sound: its first, or, in the Macintosh SE, the last that was
;; played, <SoundLevel>, so that the change to it doesn't click. After four tones that is by a mistake a byte from
;; before the first tone's.
;; Out: d0 = the byte, 4 times, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc FillWithFirst
    .if SE_ROM
    move.b [SoundLevel].w,d0
    .else
    movea.l [SoundBase].w,a0
    move.b [a0],d0
    .endif
.endproc

;; Fills the sound's buffer with a byte, which is the square wave's height.
;; In: d0 = the level, a byte
;; Out: d0 = the level, 4 times, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc FillWithLevel
    move.b d0,[SoundLevel].w
    move.b d0,d1
    lsl.w #8,d0
    move.b d1,d0
    move.w d0,d1
    swap d0
    move.w d1,d0
    movea.l [SoundBase].w,a0

    ; Only the words' high bytes are the sound's: the low ones are for the speeds of the first Macintosh's disk drives.
    moveq #SOUND_BUFFER_BYTES / 16 - 1,d1
    NextBytes:
    movep.l d0,[0,a0]
    movep.l d0,[8,a0]
    adda.w #$0010,a0
    dbf d1,NextBytes
    movep.w d0,[0,a0]
    rts
.endproc

;; Sets the speaker's volume.
;; In: d0 = the volume, 0 to 7 in the low three bits
;; Out: d0 = those bits, a word, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc SetSpeaker
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.b [ViaBase + Via::BUFFER_A],d1
    andi.w #~PortA::VOLUME_MASK & $FF,d1
    andi.w #PortA::VOLUME_MASK,d0
    move.b d0,[SdVolume].w
    or.w d0,d1
    move.b d1,[ViaBase + Via::BUFFER_A]
    move [a7]+,sr
    rts
.endproc

;; Does a control call: 0 for nothing, <SET_VOLUME> for the volume, and any greater number to fill the buffer with a
;; level. <CONTROL_KILL> stops the sound.
;; In: a0 = the request, a1 = the driver's <DeviceEntry>
.proc ControlSound
    move.w [IoParam::CONTROL_CODE,a0],d0
    beq Done
    subq.w #SET_VOLUME,d0
    beq SetVolumeCall
    blt.w StopSound
    move.w [IoParam::CONTROL_PARAMETERS,a0],d0
    bsr FillWithLevel
    Done:
.endproc

;; Does a status call: nothing.
.proc SoundStatus
    bra.w EndSound::EndRequest
.endproc

;; Sets the volume, by a control call.
;; In: a0 = the request
.proc SetVolumeCall
    move.w [IoParam::CONTROL_PARAMETERS,a0],d0
    bsr SetSpeaker
    bra SoundStatus
.endproc

;; Starts a sound: a write to the driver.
;; In: a0 = the request
;; Out: d0 = 0
.proc PrimeSound
    ; Turns the sound on.
    bclr #PortB::SOUND_OFF_BIT,[ViaBase + Via::BUFFER_B]
    movea.l [IoParam::BUFFER,a0],a1
    tst.w [a1]+
    beq.w StartFreeSound
    bpl.w StartFourTones

    ;; Starts one tone of a square wave. A tone that has no ticks ends the sound. Its words go to D0, half a wave in the
    ;; VIA's counts, D1, the level, and D2, the ticks.
    ;; In: a0 = the request, a1 = the tone, <SQUARE_TONE_BYTES> of data
    ;; Out: d0 = 0
    StartTone:
    movem.w [a1]+,d0-d2
    tst.w d2
    beq.w EndSquareWave
    move.l a0,-[a7]

    ; Lets timer 1 run, unless a program has it.
    tst.b [SoundTimerStopped].w
    beq SetTimer
    bclr #STOPPED_HERE_BIT,[SoundTimerStopped].w
    beq TimerSet
    clr.b [SoundTimerStopped].w
    SetTimer:
    movea.l [ViaAddress].w,a0
    ori.b #TIMER_1_SQUARE_WAVE,[Via::AUXILIARY_CONTROL,a0]
    cmp.w [CurPitch].w,d0
    beq TimerSet
    move.b d0,[Via::TIMER_1_LOW,a0]
    ror.w #8,d0
    move.b d0,[Via::TIMER_1_HIGH,a0]
    ror.w #8,d0
    TimerSet:
    move.w d0,[CurPitch].w
    move.w d1,d0
    bsr.w FillWithLevel
    move.w d2,d0
    lea [NextTone,pc],a1
    bsr SetTask::SetTaskAfter
    movea.l [a7]+,a0
    addq.l #SQUARE_TONE_BYTES,[IoParam::ACTUAL,a0]

    ;; Ends the call: the request goes on.
    Started:
    moveq #0,d0
    rts
.endproc

;; Has a routine run at the next vertical blanking.
;; In: a1 = the routine
;; Out: d0, d1, a0 = changed
.proc SetTask
    moveq #1,d0

    ;; Has a routine run after some ticks.
    ;;
    ;; It clears the task's link also while the task is in the queue. Then the tasks that were added after it are no
    ;; longer found, and don't run any more. This happens at each tone of a square wave but the first.
    ;; In: d0 = the ticks, a word, a1 = the routine
    ;; Out: d0, d1, a0 = changed
    SetTaskAfter:
    lea [SoundTask].w,a0
    move.l a0,d1
    clr.l [a0]+
    move.w #VERTICAL_BLANKING_TASK,[a0]+
    move.l a1,[a0]+
    move.w d0,[a0]+
    clr.w [a0]
    tst.b [SoundPlaying].w
    bne Done
    st [SoundPlaying].w
    movea.l d1,a0
    Trap VInstall
    Done:
    rts
.endproc

;; <SoundTask>'s routine for a square wave: starts the next tone, or ends the sound.
.proc NextTone
    movea.l [SoundDevice].w,a1
    movea.l [DeviceEntry::FIRST_REQUEST,a1],a0
    move.l [IoParam::ACTUAL,a0],d0

    ; The tones start after <SoundKind>. The next one is there if the request has more than 4 bytes more.
    movea.l [IoParam::BUFFER,a0],a1
    adda.l d0,a1
    addq.l #2,a1
    addq.w #4,d0
    cmp.l [IoParam::COUNT,a0],d0
    blt.w PrimeSound::StartTone
.endproc

;; Ends a square wave.
.proc EndSquareWave
    bsr.w QuietSound::StopTimer
    clr.w [CurPitch].w
.endproc

;; Ends a sound, and the request.
.proc EndSound
    bsr.w StopTask
    bsr.w FillWithFirst

    ;; Ends a request with no error.
    ;; In: SoundDevice = the driver's
    EndRequest:
    moveq #0,d0
    movea.l [SoundDevice].w,a1
    movea.l [JIODone].w,a0
    jmp [a0]
.endproc

;; Starts a sound of four tones.
;; In: a1 = the address of the <FourTones>' address
;; Out: d0 = 0
.proc StartFourTones
    move.l [a1]+,[SoundPtr].w
    lea [PlayFourTones,pc],a1

    ;; Has <SoundTask> run a routine at the next vertical blanking.
    ;; In: a1 = the routine
    ;; Out: d0 = 0
    SetRoutine:
    bsr SetTask
    bra PrimeSound::Started
.endproc

;; Ends a sound of four tones: its ticks are over.
;; In: (a7) = all registers but A7, as <PlayFourTones> has kept them
.proc EndFourTones
    movem.l [a7]+,d0-d7/a0-a6
    bra EndSound
.endproc

;; <SoundTask>'s routine for four tones: makes the next frame's sound. Each of its bytes is a quarter of the sum of the
;; tones' bytes. If only the first tone moves, the others are summed once. At the end of the sound it ends the request,
;; and <EndRequest> doesn't keep all registers.
;; Out: d0-d2, a0-a1 = changed at the end of the sound
;; Keeps: d3-d7, a2-a6
.proc PlayFourTones
    movem.l d0-d7/a0-a6,-[a7]
    movea.l [SoundPtr].w,a6
    tst.w [a6]
    beq EndFourTones
    move.w #1,[SoundTask + Task::COUNT].w
    subq.w #1,[a6]+

    ; The tones' steps in D2, D4, D6 and A0, their places in D3, D5, D7 and A1, and the addresses of their bytes in A2
    ; to A5.
    movem.l [a6],d2-d7/a0-a5
    movea.l [SoundBase].w,a6

    ; A place's byte offset is in the low byte of its high word.
    move.l #$00FF0000,d1
    move.l a0,d0
    bne AllMove
    move.l d6,d0
    bne AllMove
    move.l d4,d0
    beq OneMoves

    ; The second half of the buffer, and then the first.
    AllMove:
    adda.w #HALF_SOUND * 2,a6
    move.w #2,-[a7]
    move.w #HALF_SOUND,-[a7]
    NextOfFour:
    clr.w d1
    add.l d2,d3
    add.l d4,d5
    add.l d6,d7
    adda.l a0,a1
    move.l d3,d0
    and.l d1,d0
    swap d0
    move.b [0,a2,d0.w],d1
    move.l d5,d0
    and.l d1,d0
    swap d0
    move.b [0,a3,d0.w],d0
    add.w d0,d1
    move.l d7,d0
    and.l d1,d0
    swap d0
    move.b [0,a4,d0.w],d0
    add.w d0,d1
    move.l a1,d0
    and.l d1,d0
    swap d0
    move.b [0,a5,d0.w],d0
    add.w d0,d1
    lsr.w #2,d1
    move.b d1,[a6]
    addq.w #2,a6
    subq.w #1,[a7]
    bne NextOfFour
    .if SE_ROM
    move.b [-2,a2],[SoundLevel].w ; a mistake: A2 isn't in the buffer, but has the first tone's bytes
    .endif
    movea.l [SoundBase].w,a6
    move.w #HALF_SOUND,[a7]
    subq.w #1,[2,a7]
    bne NextOfFour
    bra Made

    ; From <FIRST_TONE_WORD> on, and then what is before it.
    OneMoves:
    adda.w #FIRST_TONE_WORD * 2,a6
    move.w #2,-[a7]
    move.w #SOUND_WORDS - FIRST_TONE_WORD,-[a7]

    ; What the other three have together.
    move.l d5,d0
    and.l d1,d0
    swap d0
    move.b [0,a3,d0.w],d0
    move.w d0,-[a7]
    move.l d7,d0
    and.l d1,d0
    swap d0
    move.b [0,a4,d0.w],d0
    add.w d0,[a7]
    move.l a1,d0
    and.l d1,d0
    swap d0
    move.b [0,a5,d0.w],d0
    add.w d0,[a7]
    NextOfOne:
    clr.w d1
    add.l d2,d3
    move.l d3,d0
    and.l d1,d0
    swap d0
    move.b [0,a2,d0.w],d1
    add.w [a7],d1
    lsr.w #2,d1
    move.b d1,[a6]
    addq.w #2,a6
    subq.w #1,[2,a7]
    bne NextOfOne
    .if SE_ROM
    move.b [-2,a2],[SoundLevel].w ; a mistake: A2 isn't in the buffer, but has the first tone's bytes
    .endif
    movea.l [SoundBase].w,a6
    move.w #FIRST_TONE_WORD,[2,a7]
    subq.w #1,[4,a7]
    bne NextOfOne
    addq.w #2,a7

    ; Keeps the tones' places for the next time.
    Made:
    addq.w #4,a7
    movea.l [SoundPtr].w,a6
    addq.w #FourTones::TONES,a6
    movem.l d2-d7/a0-a1,[a6]
    movem.l [a7]+,d0-d7/a0-a6
    Done:
    rts
.endproc

;; Starts a sound that is all in the data.
;; Out: d0 = 0
.proc StartFreeSound
    movea.l [SoundDevice].w,a1
    clr.l [DeviceEntry::POSITION,a1]
    lea [PlayFreeSound,pc],a1
    bra.w StartFourTones::SetRoutine
.endproc

;; <SoundTask>'s routine for a <FreeSound>: makes the next frame's sound.
;;
;; When it gets to the end of the data, it ends the sound at once, before the frame that it has just made is played. In
;; the Macintosh SE it only ends the request, and goes on with the next request, if there is one, in the next frame.
.proc PlayFreeSound
    .if SE_ROM
    movea.l [SoundDevice].w,a1
    move.l [DeviceEntry::FIRST_REQUEST,a1],d0
    bne HasRequest
    bsr.w StopTask
    bsr.w FillWithFirst
    rts
    HasRequest:
    movea.l d0,a0
    move.l [IoParam::ACTUAL,a0],d0
    cmp.l [IoParam::COUNT,a0],d0
    blt Checked
    bsr.w EndSound
    bra PlayFreeSound
    Checked:
    .else
    bsr CheckEnd
    beq PlayFourTones::Done
    .endif
    move.l [DeviceEntry::POSITION,a1],d3
    move.w #1,[SoundTask + Task::COUNT].w
    move.l a4,-[a7]
    movea.l [IoParam::BUFFER,a0],a1
    addq.w #FreeSound::STEP,a1

    ; D1 is the step, A1 the next byte, A3 behind the last (by 6 bytes, since the count has the start of the data too),
    ; A2 the place in the buffer and A4 its end. D3 has the part of a byte that is left over.
    move.l [a1]+,d1
    movea.l a1,a3
    adda.l [IoParam::COUNT,a0],a3
    adda.l d0,a1
    movea.l [SoundBase].w,a2
    adda.w #FIRST_FREE_WORD * 2,a2
    lea [SOUND_BUFFER_BYTES - FIRST_FREE_WORD * 2,a2],a4
    clr.w -[a7]
    move.w #SOUND_WORDS - FIRST_FREE_WORD - 1,d2
    NextPart:
    moveq #0,d0
    NextByte:
    move.b [a1],[a2]
    addq.w #2,a2
    add.l d1,d3
    swap d3
    adda.w d3,a1
    add.w d3,d0
    clr.w d3
    swap d3
    cmpa.l a1,a3
    dble d2,NextByte
    add.l d0,[IoParam::ACTUAL,a0]

    ; After the buffer's end, the part before <FIRST_FREE_WORD>.
    tst.w [a7]+
    beq SecondPart
    tst.w d2
    bmi Made

    ; The data is at its end: zeros for the rest.
    FillRest:
    moveq #0,d0
    NextZero:
    move.b d0,[a2]
    addq.w #2,a2
    cmpa.l a2,a4
    bgt InBuffer
    movea.l [SoundBase].w,a2
    InBuffer:
    dbf d2,NextZero
    Made:
    movea.l [SoundDevice].w,a1
    move.l d3,[DeviceEntry::POSITION,a1]
    .if SE_ROM
    move.b [-2,a2],[SoundLevel].w
    .endif
    movea.l [a7]+,a4

    .if SE_ROM
    ; At the end the request ends, but the frame is still played.
    move.l [IoParam::ACTUAL,a0],d0
    cmp.l [IoParam::COUNT,a0],d0
    blt MoreToPlay
    bsr.w EndSound::EndRequest
    MoreToPlay:
    .else
    ;; Gets the sound's request, and ends it if all of it has been played.
    ;; Out: a0 = the request, d0 = how many bytes have been played, or 0, zero = set if there is no request or it has
    ;;   ended, a1 = the driver's <DeviceEntry>, or changed at the end of a request
    CheckEnd:
    movea.l [SoundDevice].w,a1
    move.l [DeviceEntry::FIRST_REQUEST,a1],d0
    beq NoRequest
    movea.l d0,a0
    move.l [IoParam::ACTUAL,a0],d0
    cmp.l [IoParam::COUNT,a0],d0
    blt Checked
    bsr.w EndSound
    NoRequest:
    moveq #0,d0
    Checked:
    .endif
    rts
    SecondPart:
    tst.w d2
    bmi FromStart
    addi.w #FIRST_FREE_WORD,d2
    bra FillRest
    FromStart:
    move.w #1,-[a7]
    movea.l [SoundBase].w,a2
    moveq #FIRST_FREE_WORD - 1,d2
    bra NextPart
.endproc
