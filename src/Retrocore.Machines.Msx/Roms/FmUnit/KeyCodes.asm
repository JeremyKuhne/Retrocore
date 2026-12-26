; retrocore: style=strict

;; Turning keys to pitches, and the driver's events to MIDI messages and back.
;;
;; A key's number, which the manual calls KC, is the sound chip's: the octave in bits 4 to 6 and the note in bits 0 to
;; 3, from C sharp, with 3, 7, 11 and 15 left out. A pitch counts semitones, as MIDI does.

;; Finds the pitch of a key.
;; In: A = the key
;; Out: A = the semitone
;; Keeps: BC, DE
.proc KeyToSemitone
    LD HL,KeySemitones
    RST AddToPointer
    LD A,[HL]
    RET
.endproc

;; Finds the key of a pitch.
;; In: A = the semitone
;; Out: A = the key
;; Keeps: BC, DE
.proc SemitoneToKey
    LD HL,SemitoneKeys
    RST AddToPointer
    LD A,[HL]
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Turns an event of a queue into a MIDI message.
;; In: D = the key, with bit 7 set for one that goes down; E = its velocity; C = the MIDI channel, 0 to 15
;; Out: C = the status byte of a note that starts; D = MIDI's key; E = its velocity, 0 for a key that comes up; carry =
;;   clear
;; Keeps: A, B, HL
.proc EventToMidi
    PUSH AF
    PUSH HL
    PUSH DE
    LD A,C
    AND $0F
    OR MIDI_NOTE_ON
    LD C,A
    LD E,D
    RES 7,E
    LD D,0
    LD HL,KeySemitones
    ADD HL,DE
    LD D,[HL]
    POP HL
    XOR A

    ; Halve the velocity, but not to 0. An odd one gives bit 7 too.
    BIT 7,H
    JR Z,GotVelocity
    LD A,L
    RRCA
    AND A
    JR NZ,GotVelocity
    INC A
    GotVelocity:
    LD E,A
    POP HL
    POP AF
    OR A
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Turns a MIDI message into an event of a queue.
;; In: C = the status byte; D = MIDI's key; E = the velocity
;; Out: carry = set if it isn't a note; D = the key, with bit 7 set for one that goes down; E = its velocity
;; Keeps: A, B, HL
.proc MidiToEvent
    CALL CheckNoteEntry
    RET C
    PUSH AF
    PUSH HL
    PUSH DE
    LD E,D
    LD D,0
    LD HL,SemitoneKeys
    ADD HL,DE
    POP DE
    LD D,[HL]
    LD A,E
    AND A
    JR Z,GotKey
    SET 7,D
    GotKey:
    RLC E
    RES 0,E
    POP HL
    POP AF
    OR A
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Checks that a MIDI message is a note.
;; In: C = the status byte; E = the velocity
;; Out: carry = set if not; for a note that ends C = a status byte for one that starts, and E = 0
;; Keeps: A, B, D, HL
.proc CheckNote
    PUSH AF
    LD A,C
    AND $F0
    CP MIDI_NOTE_ON
    JR Z,Note
    CP MIDI_NOTE_OFF
    JR NZ,Other
    SET 4,C
    LD E,0
    Note:
    POP AF
    OR A
    RET
    Other:
    POP AF
    SCF
    RET
.endproc

;; The semitone of each key, 128 of them.
KeySemitones:
    .byte $0D, $0E, $0F, $0F, $10, $11, $12, $12, $13, $14, $15, $15, $16, $17, $18, $18
    .byte $19, $1A, $1B, $1B, $1C, $1D, $1E, $1E, $1F, $20, $21, $21, $22, $23, $24, $24
    .byte $25, $26, $27, $27, $28, $29, $2A, $2A, $2B, $2C, $2D, $2D, $2E, $2F, $30, $30
    .byte $31, $32, $33, $33, $34, $35, $36, $36, $37, $38, $39, $39, $3A, $3B, $3C, $3C
    .byte $3D, $3E, $3F, $3F, $40, $41, $42, $42, $43, $44, $45, $45, $46, $47, $48, $48
    .byte $49, $4A, $4B, $4B, $4C, $4D, $4E, $4E, $4F, $50, $51, $51, $52, $53, $54, $54
    .byte $55, $56, $57, $57, $58, $59, $5A, $5A, $5B, $5C, $5D, $5D, $5E, $5F, $60, $60
    .byte $61, $62, $63, $63, $64, $65, $66, $66, $67, $68, $69, $69, $6A, $6B, $6C, $6C

;; The key of each semitone, 128 of them. The first one and those past the last octave are the same notes in another
;; octave.
SemitoneKeys:
    .byte $0E, $00, $01, $02, $04, $05, $06, $08, $09, $0A, $0C, $0D
    .byte $0E, $00, $01, $02, $04, $05, $06, $08, $09, $0A, $0C, $0D
    .byte $0E, $10, $11, $12, $14, $15, $16, $18, $19, $1A, $1C, $1D
    .byte $1E, $20, $21, $22, $24, $25, $26, $28, $29, $2A, $2C, $2D
    .byte $2E, $30, $31, $32, $34, $35, $36, $38, $39, $3A, $3C, $3D
    .byte $3E, $40, $41, $42, $44, $45, $46, $48, $49, $4A, $4C, $4D
    .byte $4E, $50, $51, $52, $54, $55, $56, $58, $59, $5A, $5C, $5D
    .byte $5E, $60, $61, $62, $64, $65, $66, $68, $69, $6A, $6C, $6D
    .byte $6E, $70, $71, $72, $74, $75, $76, $78, $79, $7A, $7C, $7D
    .byte $7E, $70, $71, $72, $74, $75, $76, $78, $79, $7A, $7C, $7D
    .byte $7E, $70, $71, $72, $74, $75, $76, $78
