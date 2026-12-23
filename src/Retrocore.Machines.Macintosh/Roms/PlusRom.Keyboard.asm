; retrocore: style=strict
;; Macintosh Plus ROM: the keyboard driver ($402568-$4026EB)
;;
;; The keyboard is a computer of its own that only answers. The ROM sends it a command through the VIA's shift register
;; and gets a byte back, whose interrupt sends the next command: first <KEYBOARD_MODEL>, and from then on
;; <KEYBOARD_INQUIRY>, which the keyboard answers when a key changes, or after a quarter of a second. When nothing has
;; come for 32 ticks, it starts over. A keypad between the two says so with <KEYPAD_FOLLOWS>.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), chapter 2, has the commands and the answers.

;; The keyboard's command for the next change of a key.
KEYBOARD_INQUIRY = $10

;; The keyboard's command for a change of a key right away, or none.
KEYBOARD_INSTANT = $14

;; The keyboard's command for its model number.
KEYBOARD_MODEL = $16

;; The keyboard's answer when no key has changed.
NO_KEY = $7B

;; The keypad's answer when one of its own keys has changed.
KEYPAD_FOLLOWS = $79

;; What the keypad's keys have added to their codes.
KEYPAD_KEYS = $40

;; The bit of the VIA's interrupt flags that the shift register sets.
SHIFT_BIT = 2

;; The VIA's interrupts that the ROM turns on: the clock chip's second, the vertical blanking and the shift register.
VIA_INTERRUPTS = $87

;; Of <Via::AUXILIARY_CONTROL>, what the shift register does.
.enum ShiftRegister
    ;; Everything but the shift register's three bits.
    OTHERS_MASK = $E3
    ;; Shifts out at the computer's speed.
    OUT_AT_ONCE = $18
    ;; Shifts out with the keyboard's clock.
    OUT_BY_KEYBOARD = $1C
    ;; The bit that is set to shift out, and clear to shift in.
    OUT_BIT = 4
.endenum

;; How often <KeyboardInterrupt> loops before the shift register turns around, about a quarter of a millisecond.
TURNAROUND_LOOPS = 200

;; The event for a key going down.
;; Also: keyDown (INSIDEMAC3)
KEY_DOWN = 3

;; The event for a key going up.
;; Also: keyUp (INSIDEMAC3)
KEY_UP = 4

;; Sets up the keyboard driver. Goes on into <StartKeyboard>.
.proc InitKeyboard
    clr.b [KbdType].w
    clr.l [KeyboardAnswered].w
    bsr.w ClearKeys
    st [KeyboardAnswered].w
    lea [KeyboardInterrupt,pc],a0
    move.l a0,[Lvl1DT + SHIFT_BIT * 4].w
    clr.l [Key1Trans].w
    clr.l [Key2Trans].w
    lea [CheckKeyboard,pc],a0
    move.l a0,[KeyboardTask].w
.endproc

;; Asks the keyboard for its model number, with the VIA set up for its answer. Goes on into <SendToKeyboard>.
;; Keeps: d2-d7, a0, a2-a7
.proc StartKeyboard
    movea.l [ViaAddress].w,a1
    clr.b [Via::PERIPHERAL_CONTROL,a1]
    move.b #VIA_INTERRUPTS,[Via::INTERRUPT_ENABLE,a1]
    moveq #KEYBOARD_MODEL,d0
    st [KeyboardModelAwaited].w
.endproc

;; Sends the keyboard a command.
;; In: d0 = the command
;; Keeps: d0, d2-d7, a0, a2-a7
.proc SendToKeyboard
    movea.l [ViaAddress].w,a1
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.b [Via::AUXILIARY_CONTROL,a1],d1
    andi.b #ShiftRegister::OTHERS_MASK,d1
    move.w d1,-[a7]
    move.b d1,[Via::AUXILIARY_CONTROL,a1]

    ; Shifts zeros out, and stops while the data line is low, which tells the keyboard that a command is coming.
    clr.b [Via::SHIFT,a1]
    ori.b #ShiftRegister::OUT_AT_ONCE,d1
    move.b d1,[Via::AUXILIARY_CONTROL,a1]
    clr.b [Via::SHIFT,a1]
    nop
    move.w [a7]+,d1
    move.b d1,[Via::AUXILIARY_CONTROL,a1]
    ori.b #ShiftRegister::OUT_BY_KEYBOARD,d1
    move.b d1,[Via::AUXILIARY_CONTROL,a1]
    move.b d0,[Via::SHIFT,a1]
    move [a7]+,sr
    rts
.endproc

;; The VIA's handler for its shift register: a command is out, or the keyboard's answer is in.
;; In: a1 = <ViaBase>
.proc KeyboardInterrupt
    btst #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    beq Answer

    ; The command is out. Leaves the keyboard time to take the last bit, more on a faster computer, and listens.
    move.b #1 << SHIFT_BIT,[Via::INTERRUPT_FLAGS,a1]
    move.w #TURNAROUND_LOOPS,d0
    tst.b [CPUFlag].w
    beq Wait
    lsl.w #3,d0
    Wait:
    dbf d0,Wait
    bclr #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    move.b [Via::SHIFT,a1],d0 ; starts it
    rts
    Answer:
    st [KeyboardAnswered].w
    move.b [Via::SHIFT,a1],d0
    move.b d0,d3
    cmpi.b #NO_KEY,d0
    beq Inquire
    tst.b [KeyboardModelAwaited].w
    beq KeyOrKeypad
    move.b d0,[KbdType].w
    clr.b [KeyboardModelAwaited].w
    bra Inquire
    KeyOrKeypad:
    cmpi.b #KEYPAD_FOLLOWS,d0
    bne Key
    st [KeypadKey].w
    moveq #KEYBOARD_INSTANT,d0
    bra Send
    Inquire:
    moveq #KEYBOARD_INQUIRY,d0
    Send:
    bra.w SendToKeyboard

    ; A key: bit 7 is set when it went up, and bits 6 to 1 are its code.
    Key:
    moveq #$7F,d2
    and.b d0,d2
    lsr.b #1,d2
    tst.b [KeypadKey].w
    beq CodeFound
    addi.w #KEYPAD_KEYS,d2
    CodeFound:
    tst.b d3
    bpl Changed

    ; It went up: when it is the one that repeats, none does now.
    move.w [RepeatingKey].w,d1
    lsr.w #8,d1
    cmp.b d1,d2
    bne Changed
    clr.w [RepeatingKey].w
    Changed:
    move.l d2,-[a7]
    bsr TranslateKey
    move.l [a7]+,d2
    lsl.w #8,d2
    move.b d0,d2

    ; No character. The key is posted with <NoCharacter> in its place, but not when that is below 0, as it is unless a
    ; program has set it.
    bne HasCharacter
    move.b [NoCharacter].w,d0
    bmi Inquire
    st [NoCharacter].w
    move.b d0,d2
    HasCharacter:
    moveq #KEY_UP,d0
    tst.b d3
    bmi Post

    ; It went down, and is the one to repeat.
    moveq #KEY_DOWN,d0
    move.l [Ticks].w,[KeyDownTicks].w
    move.l [Ticks].w,[KeyRepeatTicks].w
    move.w d2,[RepeatingKey].w
    Post:
    movea.l d0,a0
    move.l d2,d0
    Trap PostEvent
    bra Inquire
.endproc

;; Notes a key in <KeysHeld> and has the keyboard's or the keypad's routine turn it into a character.
;; In: d2 = the key's code, d3 = its bit 7 is set when it went up
;; Out: d0 = the character, or 0 for none, also when there is no routine
.proc TranslateKey
    lea [KeysHeld].w,a0
    move.w d2,d1
    lsr.w #3,d1
    adda.w d1,a0
    bset d2,[a0]
    tst.b d3
    bpl Noted
    bclr d2,[a0]

    ; The routine gets the key's code in D2, and in D1 the two bytes that have Command, Shift, Caps Lock and Option.
    Noted:
    move.l [Key1Trans].w,-[a7]
    tst.b [KeypadKey].w
    beq RoutineFound
    move.l [Key2Trans].w,[a7]
    clr.b [KeypadKey].w
    RoutineFound:
    move.w [KeysHeld + 6].w,d1
    tst.l [a7]
    bne Call
    move.l [a7]+,d0
    Call:
    rts ; to the routine, if there is one
.endproc

;; The driver's task, which the vertical blanking's handler calls every 32 ticks. When the keyboard hasn't answered
;; since the last time, starts it again and forgets the keys that were held, going on into <ClearKeys>.
.proc CheckKeyboard
    tst.b [KeyboardAnswered].w
    bne ClearKeys::Done
    clr.b [KbdType].w
    bsr.w StartKeyboard
.endproc

;; Forgets the keys that were held: <KeysHeld> and <RepeatingKey>, which follows it.
;; Keeps: d1-d7, a1-a7
.proc ClearKeys
    lea [KeysHeld].w,a0
    moveq #(16 + 2) / 2 - 1,d0
    NextWord:
    clr.w [a0]+
    dbf d0,NextWord
    Done:
    clr.b [KeyboardAnswered].w
    rts
.endproc
