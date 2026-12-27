; retrocore: style=strict

;; What the factory's tests share.

;; Sets the machine up, as <Start> does, but keeps the RAM. It comes back after <StartAgain> has gone to <OpenScreen>.
.proc SetUpForTests
    LD A,'R'
    EX AF,AF'
    JP StartAgain::ForTest
.endproc

;; Chooses the upper screen, with black characters on white.
.proc OpenScreen
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    SetColors:
    LD HL,PlainColorsText
    CALL PrintTestText
    RET
.endproc

;; The codes for black on white, and nothing else.
PlainColorsText:
    .byte Control::INK,0,Control::PAPER,7,Control::BRIGHT,0,Control::INVERSE,0,Control::OVER,0,Control::FLASH,0,TEXT_END

;; Waits for 25 interrupts, and leaves them off. Nothing uses it.
;; Keeps: BC, HL
.proc WaitHalfSecondStale
    PUSH BC
    PUSH HL
    LD B,25
    EI
    Wait:
    HALT
    DJNZ Wait
    POP HL
    POP BC
    DI
    RET
.endproc

;; Waits for 40 interrupts, and leaves them off.
.proc WaitAlmostASecond
    LD B,40
    EI
    Wait:
    HALT
    DJNZ Wait
    DI
    RET
.endproc

;; Waits without interrupts: 12,288 times 55 T-states, or 0.2 seconds.
.proc WaitFifthOfSecond
    LD HL,$3000
    Wait:
    DEC HL
    PUSH IX                             ; only for the time that they take
    POP IX
    LD A,L
    OR H
    JR NZ,Wait
    RET
.endproc

;; Waits until no key is down, and then for ENTER or SPACE, and beeps.
;; Out: carry = set for ENTER, clear for SPACE
;; Keeps: BC, DE, HL
.proc AskIfPassed
    PUSH HL
    PUSH DE
    PUSH BC
    LD BC,UlaPort
    WaitForNone:
    IN A,[C]                            ; all half rows at once
    AND KEYS_IN_ROW
    CP KEYS_IN_ROW
    JR NZ,WaitForNone
    Wait:
    CALL WaitForKeys
    CP ENTER_KEY
    SCF
    JR Z,Answered
    CP SPACE_KEY
    JR NZ,Wait
    Answered:
    PUSH AF
    CALL BeepForTest
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Waits until one or two keys are down.
;; Out: A, E, D = what <ScanKeys> gives
.proc WaitForKeys
    CALL ScanKeys
    RET
.endproc

;; Reads which keys are down, as 48 BASIC's own routine does, but again and again until there is one. With three keys
;; it starts again too.
;; Out: A, E = the key's number, $00 to $27; D = $FF, or a second key's number
.proc ScanKeys
    LD L,$2F
    LD DE,$FFFF
    LD BC,CAPS_SHIFT_ROW<<8|UlaPort
    NextHalfRow:
    IN A,[C]
    CPL
    AND KEYS_IN_ROW
    JR Z,HalfRowDone
    LD H,A
    LD A,L
    NextKeyDown:
    INC D
    JR NZ,ScanKeys                      ; a third key
    NextKey:
    SUB 8
    SRL H
    JR NC,NextKey
    LD D,E
    LD E,A
    JR NZ,NextKeyDown
    HalfRowDone:
    DEC L
    RLC B
    JR C,NextHalfRow
    LD A,E
    CP $FF
    RET NZ
    LD A,D
    CP $FF
    JR Z,ScanKeys
    RET
.endproc

;; Prints a text.
;; In: HL = the text, with <TEXT_END> after it
;; Out: HL = the end
.proc PrintTestText
    LD A,[HL]
    CP TEXT_END
    RET Z
    RST $10
    INC HL
    JR PrintTestText
.endproc

;; Sets the temporary ink and paper.
;; In: B = the ink; C = the paper
.proc SetInkAndPaper
    LD A,Control::INK
    RST $10
    LD A,B
    RST $10
    LD A,Control::PAPER
    RST $10
    LD A,C
    RST $10
    RET
.endproc

;; Prints a character.
;; In: A = the character
.proc PrintTestCharacterOnScreen
    CallBasic Basic48::Restart10
    RET
.endproc

;; Clears the screen, with black on white.
.proc ClearForTest
    CallBasic Basic48::ClearAll
    JP OpenScreen::SetColors
.endproc

;; Makes a short tone.
.proc BeepForTest
    LD HL,$0100
    LD DE,$A0
    ;; Makes a tone, and leaves interrupts off.
    WithLength:
    CALL TestBeep
    DI
    RET
.endproc

;; Reads whether SPACE is down. Nothing uses it; <ReadSpace> does the same.
;; Out: carry = clear if it is
.proc ReadSpaceStale
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET
.endproc

;; Reads whether SPACE is down.
;; Out: carry = clear if it is; A = not 0
.proc ReadSpace
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RR A
    RET
.endproc

;; Reads whether SPACE and SYMBOL SHIFT are down, and no other key of their half row. Nothing uses it.
;; Out: zero = set if they are
.proc ReadSpaceAndSymbolStale
    LD A,SPACE_ROW
    IN A,[UlaPort]
    OR ~KEYS_IN_ROW & $FF
    CP $FC
    RET
.endproc

;; Prints spaces. Nothing uses it.
;; In: D = how many
.proc PrintSpacesStale
    LD A,WHITE*8
    EX AF,AF'
    NextSpace:
    LD A,' '
    CALL PrintTestCharacterOnScreen
    DEC D
    JR NZ,NextSpace
    RET
.endproc
