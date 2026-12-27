; retrocore: style=strict

;; The joysticks, paddles and touch pads, which are all on the sound chip's ports.

;; Reads a joystick or the cursor keys.
;; In: A = 0 for the cursor keys, or the joystick, 1 or 2
;; Out: A = the direction, 1 to 8 clockwise from up, 0 in the middle
.proc JoystickDirection
    DEC A
    JP M,CursorKeys
    CALL ReadJoystick
    LD HL,JoystickDirections
    Look:
    AND $0F
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    RET
    CursorKeys:
    CALL ReadSpaceRow
    RRCA
    RRCA
    RRCA
    RRCA
    LD HL,CursorDirections
    JR Look
.endproc

;; Reads a joystick's lines.
;; In: A = 0 for the first joystick, 1 for the second
;; Out: A = the lines: up, down, left, right and the buttons in bits 0 to 5, 0 if closed
;; Keeps: C, DE, HL
.proc ReadJoystick
    LD B,A
    LD A,PSG_PORT_B
    DI
    CALL ReadPsg
    DJNZ First
    AND $DF
    OR $4C
    JR Select
    First:
    AND $AF
    OR $03
    Select:
    OUT [PsgWrite],A
    CALL ReadPortA
    EI
    RET
.endproc

;; Reads the keyboard's row 8.
;; Out: A = the row: the space bar in bit 0, left, up, down and right in bits 4 to 7, 0 if down
;; Keeps: BC, DE, HL
.proc ReadSpaceRow
    DI
    IN A,[KeyboardRow]
    AND $F0
    ADD A,8
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    EI
    RET
.endproc

;; The direction for a joystick's four lines.
JoystickDirections:
    .byte $00, $05, $01, $00, $03, $04, $02, $03, $07, $06, $08, $07, $00, $05, $01, $00

;; The direction for the four cursor keys.
CursorDirections:
    .byte $00, $03, $05, $04, $01, $02, $00, $03, $07, $00, $06, $05, $08, $01, $07, $00

;; Reads a joystick's button or the space bar.
;; In: A = 0 for the space bar, 1 or 2 for a joystick's first button, 3 or 4 for its second
;; Out: A = 255 if it is down, 0 if not
.proc JoystickButton
    DEC A
    JP M,SpaceBar
    PUSH AF
    AND $01
    CALL ReadJoystick
    POP BC
    DEC B
    DEC B
    LD B,$10
    JP M,Mask
    LD B,$20
    Mask:
    AND B
    Result:
    SUB 1
    SBC A,A
    RET
    SpaceBar:
    CALL ReadSpaceRow
    AND $01
    JR Result
.endproc

;; Reads a paddle: starts its timer and counts until it ends. A turbo R has no paddles, and gives 0.
;; In: A = the paddle, 1 to 12; the odd ones are on the first joystick's plug
;; Out: A = its place, 0 to 255
.proc Paddle
    .if MODEL < MODEL_FSA1ST
    INC A
    AND A
    RRA
    PUSH AF

    ; The paddle's line.
    LD B,A
    XOR A
    SCF
    NextLine:
    RLA
    DJNZ NextLine
    LD B,A

    ; C is the line that starts the timer, and D and E choose the plug.
    POP AF
    LD C,$10
    LD DE,$03AF
    JR NC,Start
    LD C,$20
    LD DE,$4C9F
    Start:
    LD A,PSG_PORT_B
    DI
    CALL ReadPsg
    AND E
    OR D
    OR C
    OUT [PsgWrite],A
    XOR C
    OUT [PsgWrite],A
    LD A,PSG_PORT_A
    OUT [PsgSelect],A
    LD C,0
    Count:
    IN A,[PsgRead]
    AND B
    JR Z,Done
    INC C
    JP NZ,Count
    DEC C
    Done:
    EI
    LD A,C
    RET
    .else
    XOR A                               ; no paddle is read
    RET
    .endif
.endproc

.if MODEL = MODEL_FSA1ST
.include "StartProcessors.asm"
.endif

;; Reads a touch pad.
;; In: A = 0 to ask whether it is touched, 1 for X, 2 for Y, 3 for its button; 4 to 7 for the pad on the second plug; 8
;;   to 11 for the light pen, in an MSX2 and MSX2+, and 12 to 19 for the mice, in them and a turbo R, as
;;   <Extension::ReadPointer> takes it
;; Out: A = 255 for yes and 0 for no, or the place X or Y had when 0 last asked
.proc TouchPad
    .if MODEL >= MODEL_NMS8250
    CP 8
    JR C,Pad
    PUSH IX
    LD IX,Extension::ReadPointer
    JP GoToExtension
    Pad:
    .endif
    .if MODEL < MODEL_FSA1ST
    CP 4
    LD DE,$0CEC
    .else
    JP ReadPadOnZ80
    .byte 0, 0                          ; unused
    OnZ80:
    .endif
    JR C,Which                          ; D and E choose the plug
    LD DE,$03D3
    SUB 4
    Which:
    DEC A
    JP M,Ask
    DEC A
    LD A,[PadX]
    RET M
    LD A,[PadY]
    RET Z
    Ask:
    PUSH AF
    EX DE,HL
    LD [FileName],HL                    ; where WritePadLines finds D and E
    SBC A,A
    CPL
    AND $40
    LD C,A
    LD A,PSG_PORT_B
    DI
    CALL ReadPsg
    AND $BF
    OR C
    OUT [PsgWrite],A
    POP AF
    JP M,Again

    ; The button.
    CALL ReadPortA
    EI
    AND $08
    SUB 1
    SBC A,A
    RET

    ; Take the place twice, until both are within 5 of each other.
    Again:
    LD C,0
    CALL ReadPadByte
    CALL ReadPadByte
    JR C,Result
    CALL ReadPadPlace
    JR C,Result
    PUSH DE
    CALL ReadPadPlace
    POP BC
    JR C,Result
    LD A,B
    SUB D
    JR NC,PositiveX
    CPL
    INC A
    PositiveX:
    CP 5
    JR NC,Again
    LD A,C
    SUB E
    JR NC,PositiveY
    CPL
    INC A
    PositiveY:
    CP 5
    JR NC,Again
    LD A,D
    LD [PadX],A
    LD A,E
    LD [PadY],A
    Result:
    EI
    LD A,H
    SUB 1
    SBC A,A
    RET
.endproc

;; Reads X and Y from a touch pad.
;; Out: D = X; E = Y; carry = set if the pad isn't touched; HL = 0 in H
.proc ReadPadPlace
    LD C,PAD_CHANNEL_Y                  ; it gives X, asked for before
    CALL ReadPadByte
    RET C
    LD D,L
    PUSH DE
    LD C,0
    CALL ReadPadByte
    POP DE
    LD E,L
    XOR A
    LD H,A
    RET
.endproc

;; Exchanges a byte with a touch pad's converter, bit by bit: the last conversion comes while the next is asked for.
;; In: C = the lines that choose the channel to convert
;; Out: L = the byte; H = the port as last read; carry = set if the pad isn't touched
;; Keeps: C, E
.proc ReadPadByte
    CALL SelectPadChannel
    LD B,8
    LD D,C
    NextBit:
    RES 0,D                             ; the clock's line low
    RES 2,D
    CALL WritePadLines
    CALL ReadPortA                      ; bit 0: not touched, bit 2: the data
    LD H,A
    RRA
    RRA
    RRA
    RL L
    SET 0,D                             ; and high
    SET 2,D
    CALL WritePadLines
    DJNZ NextBit
    SET 4,D
    SET 5,D
    CALL WritePadLines
    LD A,H
    RRA
    RET
.endproc

;; Waits for a touch pad's last conversion to end, and sets the lines for <ReadPadByte>'s exchange.
;; In: C = the lines that choose the channel
;; Out: D = the lines' state
.proc SelectPadChannel
    LD A,$35
    OR C
    LD D,A
    CALL WritePadLines
    Wait:
    CALL ReadPortA
    AND $02
    JR Z,Wait
    RES 4,D
    RES 5,D
.endproc

;; Sets the lines of a touch pad's plug.
;; In: D = the lines' state for either plug, which <FileName>'s mask picks from
;; Keeps: BC, DE, HL
.proc WritePadLines
    PUSH HL
    PUSH DE
    LD HL,[FileName]
    LD A,L
    CPL
    AND D
    LD D,A
    LD A,PSG_PORT_B
    OUT [PsgSelect],A
    IN A,[PsgRead]
    AND L
    OR D
    OR H
    OUT [PsgWrite],A
    POP DE
    POP HL
    RET
.endproc
