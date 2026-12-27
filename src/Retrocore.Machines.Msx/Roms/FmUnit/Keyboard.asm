; retrocore: style=strict

;; The music keyboard: 49 keys. The lowest 19 can be kept from the melody, for the accompaniment: the 14 from the lowest
;; F up then choose its chord, and the 5 below do nothing.

;; Says where the music keyboard's notes go: K-call $00.
;; In: B = the queue, with bit 7 set, or less for none; C = 1 if its low keys choose the chord; D = the velocity
;; Out: A = 0, carry = clear
.proc LinkKeyboard
    CALL LockChannels
    PUSH AF
    PUSH DE
    PUSH BC

    ; End the notes and the chord of before. In operating mode 2.0 the notes go on: <LockChannels> keeps the R-call out.
    LD IX,[MidbPointer]
    LD A,[IX+Midb::KEYBOARD_QUEUE]
    BIT 7,A
    CALL NZ,StopKeyboardQueue
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    CALL NZ,ClearChord
    POP BC
    POP DE
    LD IX,[MidbPointer]
    LD [IX+Midb::KEYBOARD_QUEUE],B
    LD [IX+Midb::KEYBOARD_MODE],C
    LD [IX+Midb::KEYBOARD_VELOCITY],D
    LD HL,[WorkPointer]
    LD D,H
    LD E,L
    INC DE
    LD BC,Work::KEYED_CHORD-1
    LD [HL],0
    LDIR
    LD A,[IX+Midb::KEYBOARD_QUEUE]
    BIT 7,A
    CALL NZ,StopKeyboardQueue
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    CALL NZ,ClearChord

    ; A rhythm that waits should now wait for a key or for a chord as the keyboard is, but the test takes A,
    ; which has no such bits here, for B.
    LD B,[IX+Midb::RHYTHM_STATE]
    AND RHYTHM_WAITS
    JR Z,Done
    LD A,B
    AND RHYTHM_RUNS|$3C
    LD B,A
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    JR Z,ForKey
    SET 7,B
    JR StoreState
    ForKey:
    SET 6,B
    StoreState:
    LD [IX+Midb::RHYTHM_STATE],B
    Done:
    POP AF
    CALL UnlockChannels
    RST ReturnOk
.endproc

;; Stops the notes of the keyboard's queue.
;; In: A = the queue
.proc StopKeyboardQueue
    AND 7
    LD B,A
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    RET
.endproc

;; Ends the accompaniment's chord, and leaves the note C in <Midb::CHORD>.
.proc ClearChord
    LD C,0
    CALL SetChord
    LD C,$0E
    CALL ChangeChord
    RET
.endproc

;; Reads the music keyboard and sends the keys that changed to its queue, and the chord: K-call $01.
;; Out: A = 0, carry = clear
.proc ScanKeyboard
    ; Keep the last keys.
    LD IX,[MidbPointer]
    LD DE,[WorkPointer]
    LD HL,Work::KEYS_RELEASED
    ADD HL,DE
    EX DE,HL
    LD BC,9
    LDIR
    LD IY,[WorkPointer]
    LD B,3
    NextChordRow:
    LD A,[IY+Work::CHORD_KEYS]
    LD [IY+Work::OLD_CHORD_KEYS],A
    INC IY
    DJNZ NextChordRow
    LD HL,[WorkPointer]
    CALL ReadKeyboard
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    JR Z,Compare

    ; Take the lowest 19 keys out, which are rows 5 to 7 and the lowest C in row 8, and keep the chord's.
    LD HL,[WorkPointer]
    PUSH HL
    POP IY
    LD DE,Work::KEYS+5
    ADD HL,DE
    LD C,0
    LD A,[HL]
    LD [IY+Work::CHORD_KEYS],A
    LD [HL],C
    INC HL
    LD A,[HL]
    LD [IY+Work::CHORD_KEYS+1],A
    LD [HL],C
    INC HL
    LD A,[HL]
    AND $60                             ; the row's F sharp and F, the chord's lowest keys
    LD [IY+Work::CHORD_KEYS+2],A
    LD [HL],C
    INC HL
    LD [HL],C

    ; Find the keys that came up and those that went down.
    Compare:
    LD HL,[WorkPointer]
    LD IX,[WorkPointer]
    LD DE,Work::KEYS_RELEASED
    ADD IX,DE
    LD IY,[WorkPointer]
    LD DE,Work::KEYS_PRESSED
    ADD IY,DE
    XOR A
    PUSH AF
    LD B,9
    NextRow:
    LD A,[HL]
    LD E,A
    XOR $FF
    LD D,A
    LD A,E
    XOR [IX]
    LD C,A
    POP AF
    OR C
    PUSH AF
    LD A,C
    AND D
    LD [IX],A
    LD A,C
    AND E
    StorePressed:
    LD [IY],A
    INC HL
    INC IX
    INC IY
    DJNZ NextRow
    POP AF
    AND A
    JR Z,CheckChord

    ; Send them. The first bit is above the highest key's.
    LD HL,[WorkPointer]
    LD DE,Work::KEYS_RELEASED
    ADD HL,DE
    LD D,HIGHEST_KEY
    CALL SendKeys
    LD HL,[WorkPointer]
    LD DE,Work::KEYS_PRESSED
    ADD HL,DE
    LD D,EVENT_KEY_DOWN|HIGHEST_KEY
    CALL SendKeys
    CheckChord:
    LD IX,[MidbPointer]
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    JP Z,Done

    ; A chord changes when another of its keys goes down, and ends when none is.
    LD IY,[WorkPointer]
    LD A,[IY+Work::CHORD_KEYS]
    OR [IY+Work::CHORD_KEYS+1]
    OR [IY+Work::CHORD_KEYS+2]
    JP Z,NoChord
    LD B,3
    NextNew:
    LD A,[IY+Work::CHORD_KEYS]
    LD C,A
    XOR [IY+Work::OLD_CHORD_KEYS]
    AND C
    JR NZ,FindChord
    INC IY
    DJNZ NextNew
    JP Done

    ; The highest key is the chord's note.
    FindChord:
    LD BC,CHORD_KEY_BITS<<8|HIGHEST_CHORD_KEY
    LD D,CHORD_ON
    LD IX,[WorkPointer]
    LD H,[IX+Work::CHORD_KEYS+1]
    LD L,[IX+Work::CHORD_KEYS+2]
    LD A,[IX+Work::CHORD_KEYS]
    NextNote:
    RL L
    RL H
    RLA
    JR C,GotNote
    DEC C
    DJNZ NextNote
    LD C,0
    LD D,0
    JR GotChord
    GotNote:
    DEC B
    JR Z,GotChord

    ; A black key below it makes the chord minor, a white one adds the seventh.
    NextKind:
    RL L
    RL H
    RLA
    JR NC,NotDown
    PUSH AF
    PUSH HL
    LD A,B
    LD HL,BlackKeys
    RST AddToPointer
    LD A,[HL]
    LD E,A
    POP HL
    POP AF
    BIT 0,E
    JR Z,Seventh
    SET CHORD_MINOR_BIT,D
    JR NotDown
    Seventh:
    SET CHORD_SEVENTH_BIT,D
    NotDown:
    DJNZ NextKind
    GotChord:
    LD A,C
    AND $0F
    OR D
    JR Store
    NoChord:
    XOR A
    Store:
    LD C,A
    LD A,Work::KEYED_CHORD
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    CP C
    JR Z,Done
    LD [HL],C
    PUSH BC
    CALL ChordStartsRhythm
    POP BC
    PUSH BC
    LD HL,[MidbPointer]
    LD E,Midb::KEY_TRAP
    RST FetchField
    EX DE,HL
    LD A,TRAP_CHORD
    CALL CallTrap
    POP BC
    LD A,RealtimeCall::SET_CHORD
    RST CallRealtime
    JR NC,Done

    ; The queue is full.
    LD B,CHORD_QUEUE
    CALL DampAll
    LD D,ERROR_QUEUE_FULL|CHORD_QUEUE
    CALL CallErrorTrap
    Done:
    RST ReturnOk
.endproc

;; Sends the keys whose bits are set.
;; In: HL = the 9 rows; D = the highest key, with bit 7 set if they went down
.proc SendKeys
    LD C,9
    NextRow:
    LD A,[HL]
    INC HL
    LD B,8
    NextKey:
    RLCA
    CALL C,SendKey
    DEC D
    DJNZ NextKey
    DEC C
    JR NZ,NextRow
    RET
.endproc

;; Sends a key to the program's trap and the keyboard's queue.
;; In: D = the key, with bit 7 set for one that goes down
;; Keeps: A, BC, DE, HL
.proc SendKey
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD IX,[MidbPointer]
    PUSH DE
    CALL KeyStartsRhythm
    POP DE
    LD A,TRAP_KEY
    LD E,[IX+Midb::KEYBOARD_VELOCITY]
    LD L,[IX+Midb::KEY_TRAP]
    LD H,[IX+Midb::KEY_TRAP+1]
    PUSH DE
    CALL CallTrap
    POP DE
    LD A,[IX+Midb::KEYBOARD_QUEUE]
    BIT 7,A
    JR Z,Done
    AND 7
    LD B,A
    PUSH BC
    LD A,RealtimeCall::PUT_EVENT
    RST CallRealtime
    POP BC
    CALL C,KeyboardFull
    Done:
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Stops all sound and tells the program that the queue is full.
;; In: B = the queue
.proc KeyboardFull
    CALL DampAll
    LD A,B
    OR ERROR_QUEUE_FULL
    LD D,A
    JP CallErrorTrap
.endproc

;; Which of the chord's keys are black, from the lowest. <ScanKeyboard> counts the keyboard's unused bits too.
BlackKeys:
    .byte $00, $00, $01, $00, $00, $01, $00, $00, $01, $00
    .byte $00, $00, $01, $00, $01, $00, $00, $00, $01, $00

;; Reads which keys of the music keyboard are down: K-call $02.
;; In: DE = the address of 9 bytes for the rows, with the highest keys in the first
;; Out: A = 0, carry = clear
.proc ReadKeys
    EX DE,HL
    CALL ReadKeyboard
    RST ReturnOk
.endproc

;; Reads the music keyboard's rows, with a set bit for each key that is down.
;; In: HL = the address of 9 bytes
.proc ReadKeyboard
    LD BC,8<<8|$80
    NextRow:
    LD A,C
    LD [MusicKeyboard],A
    CALL WaitForRow
    LD A,[MusicKeyboard]
    XOR $FF
    LD [HL],A
    INC HL
    RRC C
    DJNZ NextRow

    ; The last row's bit 7 is the lowest C, which gets a byte of its own.
    RRCA
    AND $40
    LD [HL],A
    DEC HL
    RES 7,[HL]
    RET
.endproc

;; Waits a moment for the row chosen.
;; Keeps: A, BC, DE, HL
.proc WaitForRow
    CALL Return
    CALL Return
    Return:
    RET
.endproc

;; Sets the accompaniment's chord, and puts it in its queue unless the rhythm does that: R-call $04.
;; In: C = the chord, as in <Midb::CHORD>; without bit 7 the last one ends
;; Out: carry = set if the queue is full
.proc SetChord
    LD IX,[MidbPointer]
    LD A,[IX+Midb::CHORD]
    CP C
    JR Z,Done
    BIT 7,C
    JR NZ,Store
    BIT 7,A
    JR Z,Done
    AND $7F
    LD C,A
    Store:
    LD [IX+Midb::CHORD],C
    BIT 0,[IX+Midb::RHYTHM_PARTS]
    JR NZ,Done
    LD D,C
    LD B,CHORD_QUEUE
    JP PutEvent
    Done:
    RST ReturnOk
.endproc

;; Changes the chord but not whether it sounds: R-call $05.
;; In: C = the chord, as in <Midb::CHORD>
;; Out: carry = set if the queue is full
.proc ChangeChord
    LD IX,[MidbPointer]
    RES 7,C
    LD A,[IX+Midb::CHORD]
    AND $80
    OR C
    AND $BF
    LD [IX+Midb::CHORD],A
    LD D,A
    BIT 0,[IX+Midb::RHYTHM_PARTS]
    JP NZ,ReturnOk::Clear
    LD B,CHORD_QUEUE
    JP PutEvent
.endproc
