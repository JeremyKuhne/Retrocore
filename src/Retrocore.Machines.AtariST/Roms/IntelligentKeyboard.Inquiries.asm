; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE INQUIRIES
;;
;; $FC59-$FCFD. The answers to the commands that ask how the program is set. IntelligentKeyboard.asm describes the
;; program as a whole.

; The inquiries. Each answers with the command that sets what it is asked. TellMouseOn and TellJoysticksOn answer 0 when
; what they are asked is on.

;; Tells what the buttons do ($87).
.proc TellButtonAction
    ldaa #$07
    ldx #ButtonAction
    ldab #2
    bra SendAnswer
.endproc

;; Tells what the mouse does ($88 to $8A).
.proc TellMouseMode
    ldaa MouseMode
    asla
    asla
    bcs Arrows
    asla
    bcs Position
    ldaa #$08
    ldab #1
    bra SendAnswer
    Arrows:
    ldaa #$0A
    ldx #ArrowStepsX
    ldab #3
    bra SendAnswer
    Position:
    ldaa #$09
    ldx #RightmostX
    ldab #5
    bra SendAnswer
.endproc

;; Tells the thresholds ($8B).
.proc TellThreshold
    ldaa #$0B
    ldx #ThresholdX
    ldab #3
    bra SendAnswer
.endproc

;; Tells the scales ($8C).
.proc TellScale
    ldaa #$0C
    ldx #ScaleX
    ldab #3
    bra SendAnswer
.endproc

;; Tells which way up and down count ($8F and $90).
.proc TellOrigin
    ldaa MouseMode
    lsra
    bcs Bottom
    ldaa #$10
    bra SendShortAnswer
    Bottom:
    ldaa #$0F
    bra SendShortAnswer
.endproc

;; Tells whether the mouse is on ($92).
.proc TellMouseOn
    ldaa MouseMode
    asla
    bcs IsOn
    ldaa #$12
    bra SendShortAnswer
    IsOn:
    clra
    bra SendShortAnswer
.endproc

;; Tells what the joysticks do ($94, $95 and $99).
.proc TellJoystickMode
    ldaa JoystickMode
    lsra
    lsra
    lsra
    bcs GivesArrows
    lsra
    bcs GivesEvents
    ldaa #$15
    bra SendShortAnswer
    GivesArrows:
    ldaa #$19
    ldx #RepeatTimes
    ldab #7
    bra SendAnswer
    GivesEvents:
    ldaa #$14
    bra SendShortAnswer
.endproc

;; Tells whether the joysticks are on ($9A).
.proc TellJoysticksOn
    tim #JOYSTICKS_ON,JoystickMode
    bne AreOn
    ldaa #$1A
    bra SendShortAnswer
    AreOn:
    clra
    bra SendShortAnswer
.endproc

;; Sends an inquiry's answer that is one byte.
;; In: A = the byte
.proc SendShortAnswer
    ldab #1
    ; Falls into SendAnswer.
.endproc

;; Sends an inquiry's answer: <STATUS_REPORT>, the command, its parameters and zeros, eight bytes in all.
;; In: A = the command, X = its parameters, B = their count and 1 more
.proc SendAnswer
    ;; The bytes after <STATUS_REPORT>, and 1 more.
    ANSWER_END = 8

    staa Work2
    stab Work1
    sei
    pshx
    ldaa #STATUS_REPORT
    clrb
    jsr QueueReport
    pulx
    ldaa Work2
    ldab Work1
    decb
    NextPart:
    jsr QueueReport
    ldab Work1
    incb
    cmpb #ANSWER_END
    beq Done
    stab Work1
    ldd #0                          ; a report of one byte, 0
    bra NextPart
    Done:
    cli
    jmp CommandDone
.endproc
