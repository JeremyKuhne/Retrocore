; retrocore: style=strict

;; The light pen, the mouse and the trackball.

.if MODEL < MODEL_FSA1ST
;; Subtracts the light pen's offset.
;; In: HL = the place, A = the offset, in bits 0 to 6
;; Out: HL = the difference, B = 0
;; Keeps: DE
.proc SubtractOffset
    LD B,0
    AND %01111111
    LD C,A
    SBC HL,BC
    RET
.endproc

;; Reads the light pen's switch.
;; Out: A = $FF if it's pressed, 0 if not
.proc ReadPenSwitch
    IN A,[LightPenStatus]
    CPL
    AND %1000
    RET Z
    LD A,$FF
    RET
.endproc

;; Checks if the light pen has seen the screen, and reads the place.
;; Out: A = $FF if there is a new place, in <LightPenX> and <LightPenY>; 0 if not
.proc ReadLightPen
    LD HL,LightPenX + 1                 ; the interrupt sets bit 7
    XOR A
    BIT 7,[HL]
    RET Z
    RES 7,[HL]
    IN A,[LightPenStatus]
    AND %111
    LD D,A
    IN A,[LightPenY8]
    LD L,A
    LD H,0
    IN A,[LightPenX8]
    SRL D
    RRA
    LD E,A
    RL H

    ; The interface looks for the pen from a little before this place on.
    PUSH HL
    PUSH DE
    LD BC,-3 & $FFFF
    ADD HL,BC
    EX DE,HL
    LD C,<-18
    ADD HL,BC
    LD A,E
    OUT [LightPenY8],A
    RR D
    ADC HL,HL
    LD A,L
    OUT [LightPenX8],A
    LD A,H
    OUT [LightPenStatus],A
    POP DE
    POP HL
    IN A,[LightPenStatus]
    AND %00100000
    RET Z
    LD A,[LightPenY + 1]
    CALL SubtractOffset
    LD BC,211
    CALL ClampAndStoreX
    LD A,L
    LD [LightPenY],A
    EX DE,HL
    LD A,[LightPenX + 1]
    CALL SubtractOffset
    LD BC,255
.endproc

;; Brings a place onto the screen, and makes it <LightPenX>.
;; In: HL = the place, BC = the greatest
;; Out: L = the place, A = $FF
;; Keeps: BC, DE
.proc ClampAndStoreX
    LD A,H
    RLA
    JR C,Negative
    PUSH HL
    SBC HL,BC
    POP HL
    JR C,StoreX
    LD L,C
    LD H,B
    .byte $DA                           ; JP C,nn, never taken: skips the next two bytes
    Negative:
    LD L,0
    StoreX:
    LD A,L
    LD [LightPenX],A
    LD A,$FF
    RET
.endproc

.endif

;; Reads the light pen, a mouse or a trackball, for `PAD`. A mouse and a trackball give how far they moved. The FS-A1ST
;; has no light pen.
;; In: A = what to read: 8 = whether the light pen has seen the screen, 9 = its X, 10 = its Y, 11 = its switch; 12, 13,
;;   14, 15 = whether there's a mouse at port 1, its X, its Y, 0; 16 to 19 = the same for port 2
;; Out: A = the value, $FF for yes, and in the FS-A1ST 0 for the light pen's
.proc ReadPointer
    .if MODEL < MODEL_FSA1ST
    CP 8
    JR Z,ReadLightPen
    CP 11
    JR Z,ReadPenSwitch
    .else
    CP 12
    JR C,Nothing
    .endif

    ; E = the sound chip's register 15; C and B = the bits of it that stay and those to set, to choose the port; L and H
    ; = the masks that make the strobe low, and high.
    LD E,15
    LD BC,%10111111
    LD HL,%00010000 << 8 | %11101111
    CP 12
    JR Z,ReadMouse
    LD BC,%01000000 << 8 | %11111111
    LD HL,%00100000 << 8 | %11011111
    CP 16
    JR Z,ReadMouse
    AND %11
    SUB 2
    LD A,[LightPenX]
    RET M
    LD A,[LightPenY]
    RET Z
    .if MODEL >= MODEL_FSA1ST
    Nothing:
    .endif
    XOR A
    RET

    ; Read six halves of a byte, with the strobe low and high in turn. The first is before it goes high. The FS-A1ST's
    ; timer gives the times, in units of 3.9 microseconds.
    ReadMouse:
    DI
    .if MODEL < MODEL_FSA1ST
    CALL StrobeLow
    CALL WaitLongAndRead::Read
    PUSH AF
    CALL StrobeHigh
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeLow
    CALL WaitLongAndRead::WaitAndRead
    PUSH AF
    CALL StrobeHigh
    CALL WaitLongAndRead::WaitAndRead
    PUSH AF
    CALL StrobeLow
    CALL WaitLongAndRead::WaitAndRead
    PUSH AF
    CALL StrobeHigh
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeLow
    CALL WaitPointer
    CALL StrobeHigh
    CALL WaitPointer
    CALL StrobeLow
    .else
    CALL StartTimer
    CALL StrobeLow
    CALL WaitLongAndRead::Read
    PUSH AF
    CALL StrobeHigh
    LD D,45
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeLow
    LD D,75
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeHigh
    LD D,105
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeLow
    LD D,135
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeHigh
    LD D,180
    CALL WaitLongAndRead
    PUSH AF
    CALL StrobeLow
    LD D,200
    CALL WaitPointer
    CALL StrobeHigh
    LD D,220
    CALL WaitPointer
    CALL StrobeLow
    .endif
    EI

    ; A mouse has sent X from the second one on, then Y, and now begins again. A trackball sends X while the strobe is
    ; low and Y while it is high, and 8 stands for no movement.
    POP AF
    POP HL
    POP DE
    POP BC
    XOR %1000
    SUB 2
    CP 13
    JR C,IsMouse
    POP AF
    CALL GetTrackballValue
    LD [LightPenY],A
    POP AF
    CALL GetTrackballValue
    JR StoreX
    IsMouse:
    LD A,D
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR H
    NEG
    LD [LightPenY],A
    POP AF
    POP DE
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR B
    NEG
    StoreX:
    LD [LightPenX],A
    LD A,$FF
    RET
.endproc

;; Turns a trackball's value into a number.
;; In: A = the value, 0 to 15, with 8 for 0
;; Out: A = the number, -8 to 7
;; Keeps: BC, DE, HL
.proc GetTrackballValue
    XOR %1000
    BIT 3,A
    RET Z
    OR %11110000
    RET
.endproc

;; Makes the strobe low.
;; In: BC, E, HL = as <ReadPointer> has them
;; Keeps: BC, DE, HL
.proc StrobeLow
    CALL ReadPortSettings
    AND L
    JR StrobeHigh::Write
.endproc

;; Makes the strobe high.
;; In: BC, E, HL = as <ReadPointer> has them
;; Keeps: BC, DE, HL
.proc StrobeHigh
    CALL ReadPortSettings
    OR H
    Write:
    PUSH AF
    LD A,E
    OUT [PsgSelect],A
    POP AF
    OUT [PsgWrite],A
    RET
.endproc

;; Waits, and reads four bits of the mouse.
;; In: BC = as <ReadPointer> has it, D = in the FS-A1ST, the time that <WaitPointer> takes
;; Out: A = the bits
;; Keeps: BC, DE, HL
.proc WaitLongAndRead
    .if MODEL < MODEL_FSA1ST
    CALL WaitPointer
    CALL WaitPointer
    WaitAndRead:
    .endif
    CALL WaitPointer
    Read:
    LD A,14
    CALL ReadPortSettings::ReadSound
    AND %1111
    RET
.endproc

;; Reads register 15 of the sound chip, and chooses the port in it.
;; In: BC, E = as <ReadPointer> has them
;; Out: A = the value to write
;; Keeps: BC, DE, HL
.proc ReadPortSettings
    LD A,E
    ;; In: A = the register, C = the bits to keep, B = the ones to set
    ReadSound:
    OUT [PsgSelect],A
    IN A,[PsgRead]
    AND C
    OR B
    RET
.endproc

.if MODEL < MODEL_FSA1ST
;; Waits a moment for the mouse.
;; Keeps: AF, BC, DE, HL
.proc WaitPointer
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    RET
.endproc
.else
;; Waits.
;; In: C = how long, in milliseconds
;; Keeps: BC, DE, HL
.proc WaitMilliseconds
    OUT [SystemTimerLow],A
    Wait:
    IN A,[SystemTimerHigh]
    CP C
    JP C,Wait
    RET
.endproc

;; Starts the timer for the mouse again, from 0.
;; Keeps: AF, BC, DE, HL
.proc StartTimer
    OUT [SystemTimerLow],A
    RET
.endproc

;; Waits until the timer has a value.
;; In: D = the value for <SystemTimerLow>
;; Out: A = the timer
;; Keeps: BC, DE, HL
.proc WaitPointer
    IN A,[SystemTimerLow]
    CP D
    JP C,WaitPointer
    RET
.endproc

;; Waits for 7 units of the timer, about 27 microseconds. Nothing calls it.
;; Out: A = the timer
;; Keeps: BC, DE, HL
.proc WaitShortly
    OUT [SystemTimerLow],A
    Wait:
    IN A,[SystemTimerLow]
    CP 7
    JP C,Wait
    RET
.endproc
.endif
