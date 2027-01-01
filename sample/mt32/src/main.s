; retrocore: style=strict
;; Tune: the start of Beethoven's Ode to Joy on a Roland MT-32
;;
;; It finds the MIDI card, an MPU-401 or the LAPC-I, puts it in the UART mode, in which MIDI OUT sends each byte as the
;; program writes it, and plays the tune's rows to the PC's timer. Any other module on the card plays them too, with
;; the instruments that it has at those numbers.

.include <machine.inc>

;; The MPU-401's port for data, in both directions.
MIDI_DATA = $0330

;; The MPU-401's port for commands, and for its status when read.
MIDI_COMMAND = $0331

;; The status bit that is set while the unit can't take a byte.
MIDI_BUSY = $40

;; The status bit that is set while the unit has no byte for the computer.
MIDI_EMPTY = $80

;; The command for the UART mode.
MIDI_UART = $3F

;; What the unit answers to a command.
MIDI_ACKNOWLEDGE = $FE

;; The MIDI message that starts a note, with the channel in its low digit: then the key and how hard it is struck.
NOTE_ON = $90

;; The MIDI message that chooses an instrument, with the channel in its low digit: then its number.
PROGRAM = $C0

;; The MT-32 as it comes has its parts on the channels 2 to 9, and its drums on 10: MIDI counts them from 0.
MELODY = 1

;; The channel of the strings.
STRINGS = 2

;; The channel of the bass.
BASS = 3

;; The channel of the drums.
DRUMS = 9

;; The ticks of the PC's timer to a row, an eighth note: 0.22 seconds.
ROW_TICKS = 4

;; The voices that a row has notes for.
VOICES = 6

;; In a row, what lets a voice's note sound on.
HOLD = 0

;; What ends the tune.
END_OF_TUNE = $FF

; The keys, by MIDI's numbers.
G2 = 43
C3 = 48
D3 = 50
E4 = 64
G4 = 67
B4 = 71
C5 = 72
D5 = 74
E5 = 76
F5 = 77
G5 = 79

; The drums, by the MT-32's keys.
KICK = 36
SNARE = 38
HIHAT = 42
CRASH = 49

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
    mov  si,Instruments
    mov  cx,InstrumentsEnd - Instruments

    NextByte:
    lodsb
    call Send
    loop NextByte

    call PlayTune
    mov  si,Finished
    call Say

    ; A bare program has nothing to go back to.
    Stay:
    jmps Stay
.endproc

;; Looks for the card: it must take the command for the UART mode and answer it.
;; Out: carry = set if there is no card
;; Changes: AX, CX, DX
.proc FindCard
    mov  dx,MIDI_COMMAND
    xor  cx,cx

    WaitToWrite:
    in   al,dx
    test al,MIDI_BUSY
    jz   Free
    loop WaitToWrite
    jmps None

    Free:
    mov  al,MIDI_UART
    out  dx,al
    xor  cx,cx

    WaitForAnswer:
    in   al,dx
    test al,MIDI_EMPTY
    jz   Answered
    loop WaitForAnswer

    None:
    stc
    ret

    Answered:
    dec  dx
    in   al,dx
    cmp  al,MIDI_ACKNOWLEDGE
    jne  None
    clc
    ret
.endproc

;; Plays the tune's rows, a note or <HOLD> for each voice, to the timer's ticks.
;; Changes: AX, BX, DX, SI, DI, ES
.proc PlayTune
    xor  ax,ax
    mov  es,ax
    mov  si,Tune
    es
    mov  di,[TimerTicks]

    NextRow:
    cmp  byte [si],END_OF_TUNE
    je   LetGo
    xor  bx,bx

    NextVoice:
    lodsb
    call PlayNote
    inc  bx
    cmp  bx,VOICES
    jb   NextVoice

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
    xor  bx,bx

    NextRelease:
    call ReleaseNote
    inc  bx
    cmp  bx,VOICES
    jb   NextRelease
    ret
.endproc

;; Starts a note on a voice.
;; In: AL = the key, or <HOLD> to let the last one sound on; BX = the voice
;; Keeps: BX, SI, DI
;; Changes: AX, DX
.proc PlayNote
    or   al,al
    jz   Held
    push ax
    call ReleaseNote
    pop  ax
    mov  [bx+Keys],al
    mov  ah,[bx+Strengths]
    jmps SendNote

    Held:
    ret
.endproc

;; Lets a voice's key go: a note that is struck with no strength.
;; In: BX = the voice
;; Keeps: BX, SI, DI
;; Changes: AX, DX
.proc ReleaseNote
    mov  al,[bx+Keys]
    xor  ah,ah

    ; Goes on into SendNote.
.endproc

;; Sends a note's message.
;; In: AL = the key; AH = how hard it is struck; BX = the voice
;; Keeps: BX, SI, DI
;; Changes: AX, DX
.proc SendNote
    push ax
    mov  al,[bx+Channels]
    call Send
    pop  ax
    push ax
    call Send
    pop  ax
    mov  al,ah

    ; Goes on into Send.
.endproc

;; Sends a byte to MIDI OUT, once the unit can take it.
;; In: AL = the byte
;; Keeps: BX, CX, SI, DI
;; Changes: AX, DX
.proc Send
    mov  ah,al
    mov  dx,MIDI_COMMAND

    WaitToSend:
    in   al,dx
    test al,MIDI_BUSY
    jnz  WaitToSend
    dec  dx
    mov  al,ah
    out  dx,al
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

;; The key that each voice has down.
Keys:
    .byte C5, C5, C5, C3, KICK, HIHAT

.section RODATA

;; The instruments of the parts, by the MT-32's numbers from 0.
Instruments:
    .byte PROGRAM | MELODY, 88          ; Trumpet 1
    .byte PROGRAM | STRINGS, 48         ; Str Sect 1
    .byte PROGRAM | BASS, 64            ; Acou Bass 1
InstrumentsEnd:

;; The message that starts each voice's notes.
Channels:
    .byte NOTE_ON | MELODY, NOTE_ON | STRINGS, NOTE_ON | STRINGS, NOTE_ON | BASS, NOTE_ON | DRUMS, NOTE_ON | DRUMS

;; How hard each voice's notes are struck.
Strengths:
    .byte 100, 80, 80, 110, 110, 70

;; The rows, each an eighth note: the melody's, two of the strings', the bass's and two of the drums'.
Tune:
    .byte E5, C5, G4, C3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte E5, C5, G4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte F5, D5, G4, C3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte G5, E5, C5, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte G5, E5, C5, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte F5, D5, G4, D3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte E5, C5, G4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte D5, B4, G4, D3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte C5, G4, E4, C3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte C5, G4, E4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte D5, B4, G4, C3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte E5, C5, G4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte E5, C5, G4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, D3, HOLD, HOLD
    .byte D5, B4, G4, HOLD, HOLD, HOLD

    .byte D5, B4, G4, G2, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, D3, HOLD, HOLD
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HOLD

    .byte E5, C5, G4, C3, KICK, CRASH
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte E5, C5, G4, G2, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte F5, D5, G4, C3, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte G5, E5, C5, G2, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte G5, E5, C5, G2, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte F5, D5, G4, D3, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte E5, C5, G4, G2, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte D5, B4, G4, D3, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte C5, G4, E4, C3, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte C5, G4, E4, G2, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte D5, B4, G4, G2, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte E5, C5, G4, D3, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT

    .byte D5, B4, G4, G2, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte HOLD, HOLD, HOLD, D3, SNARE, HIHAT
    .byte C5, G4, E4, HOLD, HOLD, HIHAT

    .byte C5, G4, E4, C3, KICK, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte HOLD, HOLD, HOLD, G2, SNARE, HIHAT
    .byte HOLD, HOLD, HOLD, HOLD, HOLD, HIHAT
    .byte END_OF_TUNE

;; The tune's name.
Title:
    .byte "Ode to Joy", $0D, $0A, 0

;; What the program writes once it has played.
Finished:
    .byte "Done.", $0D, $0A, 0

;; What it writes without a card.
NoCard:
    .byte "There is no MPU-401.", $0D, $0A, 0
