; retrocore: style=strict

;; The test picture of the 128 and +2, for setting a television.

;; Shows the test picture and sounds a tone, for ever, if BREAK is down, as SPACE and CAPS SHIFT.
;;
;; Each line in the top third of the screen has "1986" eight times, once in each paper color, with "19" not bright and
;; "86" bright. The rest has the same colors, without dots.
.proc ShowTestPicture
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET C
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    RET C
    LD A,WHITE
    OUT [UlaPort],A
    LD A,SCREEN_STREAM
    CALL OpenChannel
    XOR A
    LD [ScreenFlags],A
    LD A,Control::AT
    RST $10
    XOR A
    RST $10
    XOR A
    RST $10

    ; Eight lines of the eight papers, from white to black, with a different ink on each line.
    LD E,8
    LD B,E
    LD D,B
    NextColor:
    LD A,B
    DEC A
    RL A
    RL A
    RL A
    ADD A,D
    DEC A
    LD [TemporaryColors],A
    LD HL,TestText
    LD C,E
    NextCharacter:
    LD A,[HL]
    RST $10
    INC HL
    DEC C
    JR NZ,NextCharacter
    DJNZ NextColor
    LD B,E
    DEC D
    JR NZ,NextColor

    ; The lower two thirds have no dots, but the same colors.
    LD HL,Screen+PART_SIZE
    LD D,H
    LD E,L
    INC DE
    XOR A
    LD [HL],A
    LD BC,2*PART_SIZE-1
    LDIR
    EX DE,HL
    LD DE,Colors+8*COLUMNS
    LD BC,16*COLUMNS
    LDIR

    ; A tone and a silence, again and again.
    DI
    Tone:
    LD DE,$0370                         ; the half waves
    LD L,WHITE
    HalfWave:
    LD BC,$99
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    LD A,L
    XOR SPEAKER
    LD L,A
    OUT [UlaPort],A
    DEC DE
    LD A,D
    OR E
    JR NZ,HalfWave
    LD BC,0
    Silence:
    DEC BC
    LD A,B
    OR C
    JR NZ,Silence
    MoreSilence:
    DEC BC
    LD A,B
    OR C
    JR NZ,MoreSilence
    JR Tone
.endproc

;; The test picture's text: eight characters with the codes.
TestText:
    .byte Control::BRIGHT,0,"19"
    .byte Control::BRIGHT,1,"86"
    .res $3D00 - *                      ; not used
