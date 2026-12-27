; retrocore: style=strict

;; The test picture of the +2A and +3, and the keys that start the factory's tests from it.

;; Shows the test picture and sounds a tone, for ever, if BREAK is down, as SPACE and CAPS SHIFT.
;;
;; Each line in the top third of the screen has "1987" eight times, once in each paper color, with "19" not bright and
;; "87" bright. Below them are the same colors without characters. While the tone is silent, the keys of <KeyPrograms>
;; start hidden programs.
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
    CallBasic Basic48::OpenChannel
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

    ; A tone, and then a silence that looks for the keys, again and again.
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
    LD DE,$2000
    LD IX,KeyPrograms
    NextProgram:
    LD L,[IX]
    LD H,[IX+1]
    INC IX
    INC IX
    LD A,H
    OR L
    JR NZ,NextRow                       ; there is one more
    LD IX,KeyPrograms                   ; from the first one again
    JR NextProgram
    NextRow:
    INC HL                              ; the list starts a byte further on
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,B
    OR C
    JR Z,Run
    IN A,[C]
    AND KEYS_IN_ROW
    CP [HL]
    JR Z,NextRow
    DEC DE
    LD A,D
    OR E
    JR NZ,NextProgram
    JR Tone
    Run:
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC                             ; the program's address
    RET
.endproc

;; The keys that start a program: for each half row that counts, its port and the keys that must be up; then 0 and the
;; program.
;;
;; These are Q, A, Z, P, L and M, for the factory's tests.
TestKeys:
    .word $FBFE
    .byte ~$01 & KEYS_IN_ROW            ; Q
    .word $FDFE
    .byte ~$01 & KEYS_IN_ROW            ; A
    .word $FEFE
    .byte ~$02 & KEYS_IN_ROW            ; Z
    .word $DFFE
    .byte ~$01 & KEYS_IN_ROW            ; P
    .word $BFFE
    .byte ~$02 & KEYS_IN_ROW            ; L
    .word $7FFE
    .byte ~$04 & KEYS_IN_ROW            ; M
    .word 0, TestMachine

;; Shows that the RAM has a fault, and stops. The border has the bad bit's number as its color. For another page than 0
;; it changes between that and the color with the other bits.
;; In: E = 8 less the bit's number; A' = the page
;; Errors: it never returns
.proc RamError
    LD A,8
    SUB E
    EX AF,AF'
    AND A
    JR NZ,OtherPage
    EX AF,AF'
    OUT [UlaPort],A
    Stop:
    JR Stop
    OtherPage:
    EX AF,AF'
    LD C,A
    LD B,7
    XOR B
    LD B,A
    ShowBit:
    LD A,C
    OUT [UlaPort],A
    LD DE,0
    WaitLonger:
    DEC DE
    LD A,D
    OR E
    JR NZ,WaitLonger
    LD A,B
    OUT [UlaPort],A
    LD DE,$2AAA
    WaitShorter:
    DEC DE
    LD A,D
    OR E
    JR NZ,WaitShorter
    JR ShowBit
.endproc

;; E, U and A, for <ShowTapeInput>.
MeterKeys:
    .word $FBFE
    .byte ~$04 & KEYS_IN_ROW            ; E
    .word $DFFE
    .byte ~$08 & KEYS_IN_ROW            ; U
    .word $FDFE
    .byte ~$01 & KEYS_IN_ROW            ; A
    .word 0, ShowTapeInput

;; B and V, for a reset.
ResetKeys3:
    .word $7FFE
    .byte ~$10 & KEYS_IN_ROW            ; B
    .word $FEFE
    .byte ~$10 & KEYS_IN_ROW            ; V
    .word 0, Reset

;; The lists of keys, each address less 1, and 0 at the end.
KeyPrograms:
    .word TestKeys-1, MeterKeys-1, ResetKeys3-1, 0

;; The test picture's text: eight characters with the codes.
TestText:
    .byte Control::BRIGHT,0,"19"
    .byte Control::BRIGHT,1,"87"
