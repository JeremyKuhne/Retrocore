; retrocore: style=strict

;; The sound chip, and the music of `PLAY`, which the interrupt plays from three queues.

;; Writes a register of the sound chip.
;; Interrupts are on when it returns.
;; In: A = the register; E = the byte
;; Keeps: AF, BC, DE, HL
.proc WritePsg
    DI
    OUT [PsgSelect],A
    PUSH AF
    LD A,E
    .if MODEL >= MODEL_NMS8250
    EI
    .endif
    OUT [PsgWrite],A
    .if MODEL < MODEL_NMS8250
    EI
    .endif
    POP AF
    RET
.endproc

;; Reads the sound chip's port A, which has the joysticks and the cassette's input.
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadPortA
    LD A,PSG_PORT_A
.endproc

;; Reads a register of the sound chip.
;; In: A = the register
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadPsg
    OUT [PsgSelect],A
    IN A,[PsgRead]
    RET
.endproc

.if MODEL < MODEL_NMS8250
;; Beeps: a tone on voice A for about 0.04 seconds. The music stops.
.proc Beep
    XOR A                               ; the tone's period
    LD E,$55
    CALL WritePsg
    LD E,A
    INC A
    CALL WritePsg

    ; Only voice A sounds.
    LD E,$BE
    LD A,PSG_MIXER
    CALL WritePsg
    LD E,A                              ; E = 7, the volume
    INC A
    CALL WritePsg
    LD BC,2000
    CALL Delay
    JP InitializeSound
.endproc

;; Waits, 70 clocks for each count, with the MSX's wait in each opcode's fetch.
;; In: BC = the count
;; Out: BC = 0
.proc Delay
    DEC BC
    EX [SP],HL
    EX [SP],HL
    LD A,B
    OR C
    JR NZ,Delay
    RET
.endproc
.else
;; Beeps, with the sound that `SET BEEP` chose.
;; Keeps: IX
.proc Beep
    PUSH IX
    LD IX,Extension::Beep
    JP GoToExtension
.endproc

;; Turns the kana light, which is bit 7 of the sound chip's port B, on or off.
;; In: A = 0 to turn it off
;; Out: zero = set if A was 0
;; Keeps: C, DE, HL
.proc SetKanaLight
    PUSH AF
    LD A,PSG_PORT_B
    OUT [PsgSelect],A
    IN A,[PsgRead]
    AND $7F
    LD B,A
    POP AF
    OR A
    LD A,$80
    JR Z,Off
    XOR A
    Off:
    OR B
    OUT [PsgWrite],A
    RET
.endproc
.endif

;; Counts a voice's note down, and starts its next.
;;
;; The queue has packets: two bytes with the length of the rest in the first's top three bits and the ticks to the next
;; packet in the others, and then the rest. That is a tone's period in two bytes, with bits 7 and 6 of the first clear;
;; a volume, with bit 7 set, and bit 4 for the envelope's shape in its place; and an envelope's period, two bytes after
;; one with bit 6 set. 255 ends the music.
;; In: A = the voice, 0 to 2
.proc PlayVoiceTick
    LD B,A

    ; Count down.
    CALL VoiceBuffer
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC DE
    LD [HL],E
    INC HL
    LD [HL],D
    LD A,D
    OR E
    RET NZ

    ; Start the next packet.
    LD A,B
    LD [MusicQueue],A
    CALL GetMusicByte
    CP $FF
    JR Z,End
    LD D,A
    AND $E0                             ; the length
    RLCA
    RLCA
    RLCA
    LD C,A
    LD A,D
    AND $1F                             ; the ticks
    LD [HL],A
    CALL GetMusicByte
    DEC HL
    LD [HL],A
    INC C
    NextItem:
    DEC C
    RET Z
    CALL GetMusicByte
    LD D,A
    AND $C0
    JR NZ,NotTone

    ; A tone.
    CALL GetMusicByte
    LD E,A
    LD A,B
    RLCA
    CALL WritePsg
    INC A
    LD E,D
    CALL WritePsg
    DEC C
    JR NextItem
    NotTone:
    LD H,A
    AND $80
    JR Z,NoVolume

    ; A volume, or an envelope's shape.
    LD E,D
    LD A,B
    ADD A,PSG_VOLUME_A
    CALL WritePsg
    LD A,E
    AND $10
    LD A,PSG_ENVELOPE_SHAPE
    CALL NZ,WritePsg
    NoVolume:
    LD A,H
    AND $40
    JR Z,NextItem

    ; An envelope's period.
    CALL GetMusicByte
    LD D,A
    CALL GetMusicByte
    LD E,A
    LD A,PSG_ENVELOPE_PERIOD
    CALL WritePsg
    INC A
    LD E,D
    CALL WritePsg
    DEC C
    DEC C
    JR NextItem

    ; The voice's music has ended.
    End:
    LD A,B
    ADD A,PSG_VOLUME_A
    LD E,0
    CALL WritePsg
    INC B
    LD HL,MusicPlaying
    XOR A
    SCF
    NextBit:
    RLA
    DJNZ NextBit
    AND [HL]
    XOR [HL]
    LD [HL],A
.endproc

;; Starts the music that waits in the queues, unless some still plays.
.proc StartMusic
    LD A,[MusicPlaying]
    OR A
    RET NZ
    LD HL,PlaysWaiting
    LD A,[HL]
    OR A
    RET Z
    DEC [HL]

    ; All three voices' next packets come in the next interrupt.
    LD HL,1
    LD [VoiceA],HL
    LD [VoiceB],HL
    LD [VoiceC],HL
    LD A,%111
    LD [MusicPlaying],A
    RET
.endproc

;; Gets the next byte of the queue of the voice that plays, <MusicQueue>.
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc GetMusicByte
    LD A,[MusicQueue]
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetFromQueue
    JP CharacterOut::RestoreRegisters
.endproc
