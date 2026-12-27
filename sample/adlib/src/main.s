; retrocore: style=strict
;; Tune: the start of Beethoven's Ode to Joy on an Ad Lib card
;;
;; It looks for the card with the card's own timer, as Ad Lib's programs do, gives two voices their sounds, and plays
;; the tune's rows to the PC's timer. It uses the BIOS and the card's ports alone.

.include <machine.inc>
.include <machines/ibmpc/adlib.inc>

;; The voice of the tune.
MELODY = 0

;; The voice of the bass.
BASS = 1

;; The offset of the registers of a voice's second operator from its first one's.
SECOND = 3

;; The ticks of the PC's timer to a row, an eighth note: 0.22 seconds.
ROW_TICKS = 4

;; In a row, what lets a voice's note sound on.
HOLD = 0

;; What ends the tune.
END_OF_TUNE = $FF

;; Defines a note for the rows.
;; Parameters:
;;   Name = the note's name
;;   Octave = the octave, for the chip
;;   Number = the frequency number
.macro Note Name, Octave, Number
    Name = (* - Notes) / 2 + 1
    .word (ADLIB_KEY_ON << 8) | (Octave << 10) | Number
.endmacro

.section CODE

;; Plays the tune, or says that there is no card.
.proc Main
    mov  al,MODE_COLOR_80
    mov  ah,VIDEO_SET_MODE
    int  INT_VIDEO

    call FindCard
    jnc  Found
    mov  si,NoCard
    call Say
    jmps Stay

    Found:
    mov  si,Title
    call Say
    call SetSounds
    call PlayTune
    mov  si,Finished
    call Say

    ; A bare program has nothing to go back to.
    Stay:
    jmps Stay
.endproc

;; Looks for the card: its first timer must run out in the time of some reads, and not before it starts.
;; Out: carry = set if there is no card
;; Changes: AX, BX, CX, DX
.proc FindCard
    ; The timers stopped and the status clear.
    mov  ax,ADLIB_TIMER_CONTROL | (ADLIB_MASK_1 | ADLIB_MASK_2) << 8
    call WriteRegister
    mov  ax,ADLIB_TIMER_CONTROL | ADLIB_CLEAR_STATUS << 8
    call WriteRegister
    mov  dx,ADLIB_ADDRESS
    in   al,dx
    mov  bl,al

    ; One count of timer 1, 80 microseconds.
    mov  ax,ADLIB_TIMER_1 | $FF << 8
    call WriteRegister
    mov  ax,ADLIB_TIMER_CONTROL | (ADLIB_START_1 | ADLIB_MASK_2) << 8
    call WriteRegister
    mov  cx,200
    call WaitReads
    in   al,dx
    mov  bh,al

    mov  ax,ADLIB_TIMER_CONTROL | (ADLIB_MASK_1 | ADLIB_MASK_2) << 8
    call WriteRegister
    mov  ax,ADLIB_TIMER_CONTROL | ADLIB_CLEAR_STATUS << 8
    call WriteRegister

    and  bx,(ADLIB_TIMER_DONE | ADLIB_TIMER_1_DONE | ADLIB_TIMER_2_DONE) * $0101
    cmp  bx,(ADLIB_TIMER_DONE | ADLIB_TIMER_1_DONE) << 8
    je   HasCard
    stc
    ret

    HasCard:
    clc
    ret
.endproc

;; Clears the card's registers, then gives the voices their sounds.
;; Changes: AX, CX, DX, SI
.proc SetSounds
    mov  ax,$00F5

    NextClear:
    call WriteRegister
    dec  al
    jnz  NextClear

    mov  si,Sounds

    NextRegister:
    lodsw
    or   al,al
    jz   Set
    call WriteRegister
    jmps NextRegister

    Set:
    ret
.endproc

;; Plays the tune's rows, a note or <HOLD> for each voice, to the timer's ticks.
;; Changes: AX, BX, CX, DX, SI, DI, ES
.proc PlayTune
    xor  ax,ax
    mov  es,ax
    mov  si,Tune
    es
    mov  di,[TimerTicks]

    NextRow:
    lodsb
    cmp  al,END_OF_TUNE
    je   LetGo
    mov  bl,MELODY
    call PlayNote
    lodsb
    mov  bl,BASS
    call PlayNote

    ; The low word of the ticks is enough: the difference is right also when it wraps. Only at midnight, when the BIOS
    ; counts from 0 again, does a row last some seconds.
    add  di,ROW_TICKS

    WaitForRow:
    es
    mov  ax,[TimerTicks]
    sub  ax,di
    js   WaitForRow
    jmps NextRow

    LetGo:
    mov  bl,MELODY
    call ReleaseNote
    mov  bl,BASS
    jmps ReleaseNote
.endproc

;; Starts a note on a voice.
;; In: AL = the note, or <HOLD> to let the last one sound on; BL = the voice
;; Keeps: BL, SI, DI
;; Changes: AX, BH, CX, DX
.proc PlayNote
    or   al,al
    jz   Held

    ; The key let go, so that the note starts again.
    push ax
    call ReleaseNote
    pop  ax

    ; The note's word: the frequency's low byte, then the rest with the key.
    push si
    xor  ah,ah
    mov  si,ax
    add  si,ax
    mov  cx,[si+Notes-2]
    pop  si
    push cx
    mov  ah,cl
    mov  al,ADLIB_VOICE_FREQUENCY
    add  al,bl
    call WriteRegister
    pop  ax
    mov  [bx+Pitches],ah
    mov  al,ADLIB_VOICE_KEY
    add  al,bl
    jmps WriteRegister

    Held:
    ret
.endproc

;; Lets a voice's key go. Its note dies away at its pitch.
;; In: BL = the voice
;; Keeps: BL, SI, DI
;; Changes: AX, BH, CX, DX
.proc ReleaseNote
    xor  bh,bh
    mov  ah,[bx+Pitches]
    and  ah,$FF - ADLIB_KEY_ON
    mov  al,ADLIB_VOICE_KEY
    add  al,bl
    jmps WriteRegister
.endproc

;; Writes a register of the card, and waits as long as the chip needs.
;; In: AL = the register; AH = its value
;; Keeps: AX, BX, SI, DI
;; Changes: CX, DX
.proc WriteRegister
    mov  dx,ADLIB_ADDRESS
    out  dx,al
    mov  cx,ADLIB_ADDRESS_READS
    call WaitReads
    inc  dx
    xchg al,ah
    out  dx,al
    xchg al,ah
    dec  dx
    mov  cx,ADLIB_DATA_READS

    ; Goes on into WaitReads.
.endproc

;; Waits for some reads of the card's status.
;; In: CX = the reads; DX = <ADLIB_ADDRESS>
;; Keeps: AX, DX
;; Changes: CX
.proc WaitReads
    push ax

    NextRead:
    in   al,dx
    loop NextRead
    pop  ax
    ret
.endproc

;; Writes a text on the screen.
;; In: SI = the text, ending in a 0
;; Changes: AX, BX, BP, SI
.proc Say
    lodsb
    or   al,al
    jz   Written
    xor  bx,bx
    mov  ah,VIDEO_TELETYPE
    int  INT_VIDEO
    jmps Say

    Written:
    ret
.endproc

.section DATA

;; What each voice's <ADLIB_VOICE_KEY> had last, with its octave.
Pitches:
    .byte 0, 0

.section RODATA

;; The voices' sounds: a register and its value each, up to a 0.
Sounds:
    ; The tune's: the first operator strikes brightly and fades, and the second sings.
    .byte ADLIB_OPERATOR_PITCH + MELODY, $01
    .byte ADLIB_OPERATOR_LEVEL + MELODY, $17
    .byte ADLIB_OPERATOR_ATTACK + MELODY, $F3
    .byte ADLIB_OPERATOR_SUSTAIN + MELODY, $46
    .byte ADLIB_OPERATOR_PITCH + SECOND + MELODY, $21
    .byte ADLIB_OPERATOR_LEVEL + SECOND + MELODY, $00
    .byte ADLIB_OPERATOR_ATTACK + SECOND + MELODY, $C3
    .byte ADLIB_OPERATOR_SUSTAIN + SECOND + MELODY, $27
    .byte ADLIB_VOICE_CONNECTION + MELODY, $06

    ; The bass's, which is plucked.
    .byte ADLIB_OPERATOR_PITCH + BASS, $01
    .byte ADLIB_OPERATOR_LEVEL + BASS, $12
    .byte ADLIB_OPERATOR_ATTACK + BASS, $F4
    .byte ADLIB_OPERATOR_SUSTAIN + BASS, $75
    .byte ADLIB_OPERATOR_PITCH + SECOND + BASS, $01
    .byte ADLIB_OPERATOR_LEVEL + SECOND + BASS, $04
    .byte ADLIB_OPERATOR_ATTACK + SECOND + BASS, $F2
    .byte ADLIB_OPERATOR_SUSTAIN + SECOND + BASS, $56
    .byte ADLIB_VOICE_CONNECTION + BASS, $08
    .byte 0, 0

;; The notes, each the values of <ADLIB_VOICE_FREQUENCY> and <ADLIB_VOICE_KEY>.
Notes:
    Note LOW_C, 2, 345
    Note LOW_G, 2, 517
    Note MIDDLE_C, 4, 345
    Note MIDDLE_D, 4, 387
    Note MIDDLE_E, 4, 435
    Note MIDDLE_F, 4, 460
    Note MIDDLE_G, 4, 517

;; The rows, each an eighth note: the melody's note and the bass's.
Tune:
    .byte MIDDLE_E, LOW_C, HOLD, HOLD, MIDDLE_E, HOLD, HOLD, HOLD
    .byte MIDDLE_F, HOLD, HOLD, HOLD, MIDDLE_G, HOLD, HOLD, HOLD
    .byte MIDDLE_G, LOW_G, HOLD, HOLD, MIDDLE_F, HOLD, HOLD, HOLD
    .byte MIDDLE_E, HOLD, HOLD, HOLD, MIDDLE_D, HOLD, HOLD, HOLD
    .byte MIDDLE_C, LOW_C, HOLD, HOLD, MIDDLE_C, HOLD, HOLD, HOLD
    .byte MIDDLE_D, HOLD, HOLD, HOLD, MIDDLE_E, HOLD, HOLD, HOLD
    .byte MIDDLE_E, LOW_C, HOLD, HOLD, HOLD, HOLD, MIDDLE_D, HOLD
    .byte MIDDLE_D, LOW_G, HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte MIDDLE_E, LOW_C, HOLD, HOLD, MIDDLE_E, HOLD, HOLD, HOLD
    .byte MIDDLE_F, HOLD, HOLD, HOLD, MIDDLE_G, HOLD, HOLD, HOLD
    .byte MIDDLE_G, LOW_G, HOLD, HOLD, MIDDLE_F, HOLD, HOLD, HOLD
    .byte MIDDLE_E, HOLD, HOLD, HOLD, MIDDLE_D, HOLD, HOLD, HOLD
    .byte MIDDLE_C, LOW_C, HOLD, HOLD, MIDDLE_C, HOLD, HOLD, HOLD
    .byte MIDDLE_D, HOLD, HOLD, HOLD, MIDDLE_E, HOLD, HOLD, HOLD
    .byte MIDDLE_D, LOW_G, HOLD, HOLD, HOLD, HOLD, MIDDLE_C, HOLD
    .byte MIDDLE_C, LOW_C, HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte END_OF_TUNE

;; The tune's name.
Title:
    .byte "Ode to Joy", $0D, $0A, 0

;; What the program writes once it has played.
Finished:
    .byte "Done.", $0D, $0A, 0

;; What it writes without a card.
NoCard:
    .byte "There is no Ad Lib card.", $0D, $0A, 0
