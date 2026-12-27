; retrocore: style=strict

;; The keypad of the 128 and +2, a separate one of 18 keys on a cable, with a controller of its own.
;;
;; The controller has two lines, which are bits of the sound chip's port: <KEYPAD_OUT> to it and <KEYPAD_IN> from it. It
;; sends a bit when it is asked for one, as the service manual describes:
;;
;; - <KEYPAD_IN> is high while the controller waits. This ROM puts <KEYPAD_OUT> high, and waits for <KEYPAD_IN> to be
;;   low.
;; - This ROM puts <KEYPAD_OUT> low, and <KEYPAD_IN> has the bit. Then <KEYPAD_OUT> is high and low again.
;;
;; In each scan the controller says for five groups of four keys whether they have changed, and gives those that have.
;; The three bytes from <KeypadState> on have a bit for each key. A scan is made in every second interrupt.

;; Chooses the sound chip's port register.
;; Out: C, D, E = the chip's port addresses, for this file's routines; H = the chip's mixer register; L = what the port
;; puts out, with the bits that are read at 1
.proc StartKeypad
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    IN H,[C]
    LD A,SoundRegister::PORT
    OUT [C],A
    IN A,[C]
    OR SOUND_PORT_INPUTS
    LD L,A
    RET
.endproc

;; Puts L out at the sound chip's port.
.proc WriteKeypad
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    LD B,E
    OUT [C],L
    RET
.endproc

;; Reads the sound chip's port.
;; Out: A = its bits, with <KEYPAD_IN>
.proc ReadKeypadPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    IN A,[C]
    RET
.endproc

;; Puts <KEYPAD_OUT> low.
.proc KeypadOutLow
    LD A,L
    AND ~KEYPAD_OUT & $FF
    LD L,A
    JR WriteKeypad
.endproc

;; Puts <KEYPAD_OUT> high.
.proc KeypadOutHigh
    LD A,L
    OR KEYPAD_OUT
    LD L,A
    JR WriteKeypad
.endproc

;; Waits.
;; In: B = how long, times 13 T-states
.proc KeypadDelay
    DJNZ KeypadDelay
    RET
.endproc

;; Waits longer.
;; In: B = how long, times about 270 T-states
.proc LongKeypadDelay
    PUSH BC
    LD B,16
    CALL KeypadDelay
    POP BC
    DJNZ LongKeypadDelay
    RET
.endproc

;; Waits for <KEYPAD_IN> to be low.
;; In: B = how many times to look
;; Out: zero = set if it is low
.proc WaitKeypadLow
    PUSH BC
    CALL ReadKeypadPort
    POP BC
    AND KEYPAD_IN
    JR Z,Done
    DJNZ WaitKeypadLow
    Done:
    RET
.endproc

;; Waits for <KEYPAD_IN> to be high.
;; In: B = how many times to look
;; Out: zero = clear if it is high
.proc WaitKeypadHigh
    PUSH BC
    CALL ReadKeypadPort
    POP BC
    AND KEYPAD_IN
    JR NZ,Done
    DJNZ WaitKeypadHigh
    Done:
    RET
.endproc

;; Gets a bit from the keypad.
;; Out: zero = set if it came, in bit 7 of A; otherwise <KeypadState> is 0, for a new start
.proc ReadKeypadBit
    CALL StartKeypad
    LD B,1
    JR ReadKeypadBits::NextBit
.endproc

;; Gets four bits from the keypad.
;; Out: zero = set if they came, in bits 4 to 7 of A with the last one in 7; otherwise <KeypadState> is 0, for a new
;; start
.proc ReadKeypadBits
    CALL StartKeypad
    LD B,4
    NextBit:
    PUSH BC
    CALL ReadKeypadPort
    POP BC
    AND KEYPAD_IN
    JR Z,Lost                           ; it doesn't wait for us
    XOR A
    Next:
    PUSH BC
    PUSH AF
    CALL KeypadOutHigh
    LD B,163
    CALL WaitKeypadLow
    JR NZ,NoAnswer
    CALL KeypadOutLow
    JR Pause
    .byte $FF,$FF                       ; not used
    Pause:
    LD B,43
    CALL KeypadDelay
    CALL ReadKeypadPort
    BIT KEYPAD_IN_BIT,A
    JR Z,Zero
    POP AF
    SCF
    JR Store
    Zero:
    POP AF
    SCF
    CCF
    Store:
    RRA
    PUSH AF
    CALL KeypadOutHigh
    LD B,38
    CALL KeypadDelay
    CALL KeypadOutLow
    LD B,35
    CALL KeypadDelay
    POP AF                              ; zero is still set, by the XOR A
    POP BC
    DJNZ Next
    RET
    NoAnswer:
    POP AF
    POP BC
    ;; The keypad isn't there, or isn't ready: it has to be started again.
    ;; Out: zero = clear; carry = clear
    Lost:
    CALL KeypadOutHigh
    XOR A
    LD [KeypadState],A
    INC A
    SCF
    CCF
    RET
.endproc

;; Sees that the keypad's controller has started, and starts to work with it when it has: 76 scans, or about 3 seconds,
;; after the first look, it has to answer a signal in time.
;; Out: zero = set if it can be asked for keys
.proc StartKeypadWork
    CALL StartKeypad
    LD A,[KeypadState]
    AND KEYPAD_WORKS
    JR NZ,Works
    CALL ReadKeypadPort
    AND KEYPAD_IN
    JR Z,ReadKeypadBits::Lost
    LD A,[KeypadState]
    AND A
    JR NZ,Count

    ; The first look.
    INC A
    LD [KeypadState],A
    LD A,76
    LD [KeypadState+1],A
    JR NotYet
    Count:
    LD A,[KeypadState+1]
    DEC A
    LD [KeypadState+1],A
    JR NZ,NotYet

    ; The controller has had its time.
    XOR A
    LD [KeypadState],A
    LD [KeypadState+1],A
    LD [KeypadState+2],A
    CALL KeypadOutLow
    LD B,33
    CALL WaitKeypadLow
    JR NZ,ReadKeypadBits::Lost
    CALL KeypadOutHigh
    LD B,36
    CALL WaitKeypadHigh
    JR Z,ReadKeypadBits::Lost
    CALL KeypadOutLow
    LD B,15
    CALL LongKeypadDelay
    CALL ReadKeypadBits
    JR NZ,ReadKeypadBits::Lost
    SET 7,A                             ; KEYPAD_WORKS
    AND $F0
    LD [KeypadState],A
    XOR A
    SRL A
    RET
    Works:
    XOR A
    SCF
    RET
    NotYet:
    XOR A
    INC A
    SCF
    RET
.endproc

;; Finds which key of the keypad is down.
;; Out: zero = set if there is at most one, and then E = its number and <KEYPAD_FIRST>, or $DA for none. The
;; keys have the numbers from 0 to 16, the shift key alone has 17, and a key with it 18 more than its own.
.proc ScanKeypad
    CALL StartKeypadWork
    LD A,[KeypadState]
    CPL
    AND KEYPAD_READY
    RET NZ                              ; there is no keypad, or not yet

    ; The five groups, the last byte's low half first. Only those that have changed come.
    LD IX,KeypadState+2
    LD B,5
    NextGroup:
    PUSH BC
    CALL ReadKeypadBit
    JP NZ,Failed
    BIT 7,A
    JR Z,GroupDone                      ; it has not changed
    CALL ReadKeypadBits
    JR NZ,Failed
    POP BC
    PUSH BC
    LD C,A
    LD A,[IX]
    BIT 0,B
    JR Z,HighHalf
    SRL C
    SRL C
    SRL C
    SRL C
    AND $F0
    JR Combine
    HighHalf:
    AND $0F
    Combine:
    OR C
    LD [IX],A
    GroupDone:
    POP BC
    BIT 0,B
    JR NZ,SameByte
    DEC IX
    SameByte:
    DJNZ NextGroup

    ; The key's bit, from 23 for the first byte's bit 7 down to 0 for the last one's bit 0.
    LD E,NO_BIT
    LD IX,KeypadState
    LD HL,KeypadKeyBits
    LD B,3
    NextByte:
    LD A,[IX]
    AND [HL]
    JR Z,ByteDone
    BIT 7,E
    JR Z,TwoKeys
    PUSH BC
    PUSH AF
    LD A,B
    JR Multiply
    .byte $FF,$FF                       ; not used
    Multiply:
    DEC A
    SLA A
    SLA A
    SLA A
    OR 7                                ; the number of the byte's bit 7
    LD B,A
    POP AF
    FindBit:
    SLA A
    JP C,Found
    DJNZ FindBit
    Found:
    LD E,B
    POP BC
    JR NZ,TwoKeys
    ByteDone:
    INC IX
    INC HL
    DJNZ NextByte

    ; The last byte's bit 2 is no key, and bit 3 is the shift key, so the numbers above them are 2 less.
    BIT 7,E
    JR NZ,Shift                         ; there is no key
    LD A,E
    AND $FC
    JR Z,Shift
    DEC E
    DEC E
    Shift:
    LD A,[KeypadState+2]
    AND KEYPAD_SHIFT
    JR Z,Done
    LD A,E
    AND $7F
    ADD A,KEYPAD_SHIFTED
    LD E,A
    Done:
    LD A,E
    ADD A,KEYPAD_FIRST-1                ; the lowest key's number is 1 here
    LD E,A
    XOR A
    RET
    Failed:
    POP BC
    RET
    TwoKeys:
    XOR A
    INC A
    RET
.endproc

;; The bits of the bytes from <KeypadState> on that are keys, but for the shift key.
KeypadKeyBits:
    .byte %00001111
    .byte %11111111
    .byte %11110010

;; Reads the keypad, for the interrupt, as <ReadKeyboard> does the keyboard: a new key's character, or one that repeats,
;; goes to <LastKey>, and <NEW_KEY> of <Flags> says so.
;;
;; It scans only in every second interrupt, so the times to repeat are halved. The two <KeySlots> are the same ones.
.proc ReadKeypad
    LD E,NO_BIT
    LD A,[FrameCounter]
    AND 1
    JR NZ,Slots
    CALL ScanKeypad
    RET NZ

    ; Counts the slots of the keypad's keys down. <ReadKeyboard> does too, so they start at twice the time.
    Slots:
    LD HL,KeySlots
    NextSlot:
    BIT 7,[HL]
    JR NZ,SlotDone                      ; it is free
    LD A,[HL]
    CP KEYPAD_FIRST
    JR C,SlotDone                       ; a key of the keyboard
    INC HL
    DEC [HL]
    DEC HL
    JR NZ,SlotDone
    LD [HL],$FF
    SlotDone:
    LD A,L
    LD HL,KeySlots+.sizeof(KeySlot)
    CP L
    JR NZ,NextSlot
    CALL CheckKeypadKey
    RET NZ

    ; The key can be in a slot already.
    LD A,E
    LD HL,KeySlots
    CP [HL]
    JR Z,Repeat
    EX DE,HL
    LD HL,KeySlots+.sizeof(KeySlot)
    CP [HL]
    JR Z,Repeat

    ; It goes in a free one, if there is one.
    BIT 7,[HL]
    JR NZ,NewKey
    EX DE,HL
    BIT 7,[HL]
    RET Z
    NewKey:
    LD E,A
    LD [HL],A
    INC HL
    LD [HL],2*KEY_UP_TIME
    INC HL
    LD A,[RepeatDelay]
    SRL A
    LD [HL],A
    INC HL
    CALL GetKeypadCharacter
    LD [HL],E
    Store:
    LD A,E
    LD [LastKey],A
    LD HL,Flags
    SET NEW_KEY,[HL]
    RET
    Repeat:
    INC HL
    LD [HL],2*KEY_UP_TIME
    INC HL
    DEC [HL]
    RET NZ
    LD A,[RepeatInterval]
    SRL A
    LD [HL],A
    INC HL
    LD E,[HL]
    JR Store
.endproc

;; Looks whether a key counts. While the keypad gives the editing keys, the shift key alone doesn't; while it gives
;; digits and signs, the keys with it don't.
;; In: E = the key, from <ScanKeypad>
;; Out: zero = set if it counts
.proc CheckKeypadKey
    LD A,E
    LD HL,MachineFlags
    BIT KEYPAD_DIGITS,[HL]
    JR Z,Editing
    CP KEYPAD_FIRST+KEYPAD_SHIFTED
    JR NC,No
    Yes:
    XOR A
    RET
    Editing:
    CP $80
    JR NC,No
    CP KEYPAD_FIRST+KEYPAD_SHIFTED-1
    JR NZ,Yes
    .res 16                             ; not used, but for going past it
    No:
    XOR A
    INC A
    RET
.endproc

;; Gets the character of a key of the keypad.
;; In: E = the key, from <ScanKeypad>
;; Out: E = the character
;; Keeps: BC, HL
.proc GetKeypadCharacter
    PUSH HL
    LD A,E
    SUB KEYPAD_FIRST
    LD D,0
    LD E,A
    LD HL,MachineFlags
    BIT KEYPAD_DIGITS,[HL]
    JR Z,Editing
    LD HL,KeypadDigits
    JR Get

    ; The keys with the shift key that are otherwise the same have the same entries.
    Editing:
    LD HL,KeypadEditKeys
    CP 17
    JR C,Get
    LD HL,KeypadDigits+14               ; 21 and 22, the shifted keys 3 and 4
    CP 21
    JR Z,Get
    CP 22
    JR Z,Get
    JR More
    .byte $00,$FF,$FF                   ; not used
    More:
    CP 23
    JR Z,Get                            ; the shifted key 5
    LD HL,KeypadDigits+5                ; 33 and 34, the shifted keys 15 and 16
    CP 33
    JR NC,Get
    LD HL,KeypadDigits                  ; the others, 18 before their places in KeypadEditKeys
    Get:
    ADD HL,DE
    LD E,[HL]
    POP HL
    RET
.endproc

;; The keypad's characters in the calculator, where it gives digits and signs. The last one is the shift key alone.
KeypadDigits:
    .byte '.',Control::ENTER,"321"
    .byte ")(*/-987+"
    .byte "6540"

;; The keypad's characters in the editor, and then the shifted keys 3 to 5, 15 and 16, which have others.
KeypadEditKeys:
    .byte EditorKey::LAST_LINE,Control::ENTER,EditorKey::FIRST_LINE
    .byte EditorKey::LINE_END,EditorKey::LINE_START,EditorKey::OTHER_SCREEN
    .byte EditorKey::DELETE_RIGHT,Key::UP,Key::DELETE
    .byte Key::EDIT,Key::RIGHT,Key::DOWN,Key::LEFT
    .byte EditorKey::TEN_DOWN,EditorKey::TEN_UP
    .byte EditorKey::NEXT_WORD,EditorKey::PREVIOUS_WORD
    .byte EditorKey::DELETE_TO_END,EditorKey::DELETE_TO_START,EditorKey::NOT_USED
    .byte EditorKey::DELETE_NEXT_WORD,EditorKey::DELETE_WORD

.assert KeypadDigits + 18 = KeypadEditKeys, "GetKeypadCharacter's offsets need the tables together."
