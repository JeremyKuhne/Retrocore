; retrocore: style=strict

;; The serial port. A `t` channel is for text: words are spelled out, and only the characters from a space on are sent,
;; with a line feed after each ENTER. A `b` channel is for bytes as they are.
;;
;; A bit lasts as long as a loop of <Baud> steps, which takes 52 + 26 x <Baud> clocks. On the line, 1 is a start bit, or
;; a data bit of 0. DTR and CTS are the two lines that say whether the other end and this one take a character.

;; Sets the baud rate, for FORMAT: the next one that <BaudRates> has, or the highest.
;; In: Drive = the rate
.proc SetBaudRate
    LD BC,[Drive]
    LD HL,BaudRates
    Next:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    LD A,H
    CP 19200 >> 8
    JR NC,Found                         ; it's the last
    AND A
    SBC HL,BC
    JR NC,Found                         ; as fast, or faster
    EX DE,HL
    INC HL
    INC HL
    JR Next
    Found:
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [Baud],DE
    JP FinishStatement
.endproc

;; The baud rates and their values for <Baud>.
BaudRates:
    .word 50, $0A82
    .word 110, $04C5
    .word 300, $01BE
    .word 600, $00DE
    .word 1200, $006E
    .word 2400, $0036
    .word 4800, $001A
    .word 9600, BAUD_9600
    .word 19200, $0005

;; Makes a channel of the serial port, as the last one.
;; In: Device = `T` or `B`
;; Out: DE = the channel
.proc MakeSerialChannel
    LD HL,[ProgramStart]
    DEC HL
    LD BC,SERIAL_CHANNEL_SIZE
    PUSH BC
    CallMain MainRom::MakeRoom
    POP BC
    PUSH DE
    CALL MoveNames
    POP DE
    LD HL,SerialChannelEnd-1
    LD BC,SERIAL_CHANNEL_SIZE
    LDDR
    INC DE
    LD A,[Device]
    CP 'B'
    RET NZ
    PUSH DE
    .if VERSION = VERSION_1
    LD HL,5
    ADD HL,DE
    .else
    LD HL,4
    ADD HL,DE
    LD [HL],'B'
    INC HL
    .endif
    LD DE,SendSerialByte
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,ReadSerialByte
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    RET
.endproc

;; Opens a stream to the serial port.
.proc OpenSerial
    CALL MakeSerialChannel
.endproc

;; Gives a stream to a channel, and ends the statement.
;; In: DE = the channel
.proc OpenStream
    LD HL,[ChannelsStart]
    DEC HL
    EX DE,HL
    AND A
    SBC HL,DE                           ; HL = its distance from <ChannelsStart> and 1
    EX DE,HL
    LD HL,Streams+6
    LD A,[Stream]
    RLCA
    LD C,A
    LD B,0
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    JP FinishStatement
.endproc

;; A channel `t` of the serial port, a <Channel>.
SerialChannel:
    .word Entry08, Entry08
    .byte 'T'
    .word PrintToSerial, ReadSerialText
    .word SERIAL_CHANNEL_SIZE
;; The end of <SerialChannel>.
SerialChannelEnd:

;; The input of a `t` channel.
.proc ReadSerialText
    LD HL,ReceiveText
    JP ReadFromChannel
.endproc

;; The input of a `b` channel.
.proc ReadSerialByte
    LD HL,ReceiveSerialByte
    JP ReadFromChannel
.endproc

;; Receives a character, of seven bits.
;; Out: A = the character; carry = set if there is one
.proc ReceiveText
    CALL ReceiveSerialByte
    RES 7,A
    RET
.endproc

;; Receives a byte from the serial port. It gives up after a while.
;;
;; Another byte may be on its way before the other end sees that CTS has gone. That one is received too, and waits in
;; <SerialByte> for the next call.
;; Out: A = the byte; carry = set if there is one; carry clear and zero set if there is none
;; Errors: BREAK into program
.proc ReceiveSerialByte
    LD HL,SerialWaiting
    LD A,[HL]
    AND A
    JR Z,Receive
    LD [HL],0                           ; it's the byte from last time
    INC HL
    LD A,[HL]
    SCF
    RET
    Receive:
    .if VERSION = VERSION_1
    LD A,SPACE_ROW
    IN A,[UlaPort]                      ; SPACE alone stops it
    RRCA
    JR C,NotBreak
    LD [IY],ErrorCode::BREAK_INTO_PROGRAM
    RST $28
    NotBreak:
    .else
    CALL TestBreak
    .endif
    DI
    LD A,[TransferBorder]
    OUT [UlaPort],A
    LD DE,[Baud]                        ; the bit's length
    LD HL,800                           ; how many times to look
    LD B,D
    LD C,E
    SRL B
    RR C                                ; BC = half of a bit
    LD A,CONTROL_CTS                    ; the other end may send
    OUT [ControlPort],A
    WaitForStart:
    IN A,[LinePort]
    RLCA                                ; the line is in bit 7
    JR NC,NotYet
    IN A,[LinePort]
    RLCA
    JR NC,NotYet
    IN A,[LinePort]
    RLCA
    JR NC,NotYet
    IN A,[LinePort]
    RLCA
    JR C,Start                          ; four times 1: it is a start bit
    NotYet:
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForStart
    PUSH AF                             ; with carry clear, for no byte
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    JR WaitForStop

    ; Each bit is read in its middle.
    Start:
    LD H,B
    LD L,C
    LD B,$80                            ; the 1 comes out when there are eight bits
    DEC HL
    DEC HL
    DEC HL
    NextBit:
    ADD HL,DE
    NOP
    WaitForBit:
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForBit
    ADD A,0                             ; only for the time that it takes
    IN A,[LinePort]
    RLCA
    RR B
    JR NC,NextBit
    LD A,CONTROL_IDLE                   ; no more bytes
    OUT [ControlPort],A
    LD A,B
    CPL                                 ; with carry set
    SCF
    PUSH AF
    WaitForStop:
    ADD HL,DE
    WaitAgain:
    DEC HL
    LD A,L
    OR H
    JR NZ,WaitAgain
    ADD HL,DE                           ; how often to look for another byte: 3 x <Baud> times
    ADD HL,DE
    ADD HL,DE
    WaitForNext:
    DEC HL
    LD A,L
    OR H
    JR Z,Done
    IN A,[LinePort]
    RLCA
    JR NC,WaitForNext
    IN A,[LinePort]
    RLCA
    JR NC,WaitForNext
    IN A,[LinePort]
    RLCA
    JR NC,WaitForNext
    IN A,[LinePort]
    RLCA
    JR NC,WaitForNext

    ; There is another start bit.
    LD H,D
    LD L,E
    SRL H
    RR L
    LD B,$80
    DEC HL
    DEC HL
    DEC HL
    NextOfSecond:
    ADD HL,DE
    NOP
    WaitForSecond:
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForSecond
    ADD A,0
    IN A,[LinePort]
    RLCA
    RR B
    JR NC,NextOfSecond
    LD HL,SerialWaiting
    LD [HL],1                           ; 1 is for a byte that waits
    INC HL
    LD A,B
    CPL
    LD [HL],A
    Done:
    CALL RestoreBorder
    POP AF
    EI
    RET
.endproc

;; The output of a `t` channel.
;; In: A = the character
.proc PrintToSerial
    CP Token::RND
    JR C,NotToken
    SUB Token::RND
    CallMain MainRom::PrintToken
    RET
    NotToken:
    .if VERSION = VERSION_1
    CP $7F
    JR C,IsAscii
    LD A,'?'                            ; no others have an ASCII code
    IsAscii:
    CP Control::ENTER
    JR NZ,NotEnter
    CALL SendSerialByte
    LD A,LINE_FEED
    JR SendSerialByte
    NotEnter:
    CP ' '                              ; the other codes do nothing
    RET C
    .else

    ; The words are printed with a space before them, unless there is one already.
    LD HL,Flags
    RES NO_LEADING_SPACE,[HL]
    CP ' '
    JR NZ,NotSpace
    SET NO_LEADING_SPACE,[HL]
    NotSpace:
    CP $7F
    JR C,IsAscii
    LD A,'?'                            ; no others have an ASCII code
    IsAscii:
    CP ' '
    JR C,ControlCharacter

    ; The line is <SerialWidth> characters wide.
    PUSH AF
    INC [IY+SerialColumn-ErrorNumber]
    LD A,[SerialWidth]
    CP [IY+SerialColumn-ErrorNumber]
    JR NC,HasPlace
    CALL NewLine
    LD [IY+SerialColumn-ErrorNumber],1
    HasPlace:
    POP AF
    JP SendSerialByte
    ControlCharacter:
    CP Control::ENTER
    JR NZ,NotEnter

    ; A new line.
    NewLine:
    LD [IY+SerialColumn-ErrorNumber],0
    LD A,Control::ENTER
    CALL SendSerialByte
    LD A,LINE_FEED
    JP SendSerialByte
    NotEnter:
    CP Control::COMMA
    JR NZ,NotComma

    ; PRINT's comma goes to the next column that is a multiple of 8.
    LD BC,[SerialColumn]                ; C = the column, B = the width
    LD E,0                              ; E = the spaces
    NextColumn:
    INC E
    INC C
    LD A,C
    CP B
    JR Z,PrintSpaces                    ; the line is full
    TestColumn:
    SUB TAB_WIDTH
    JR Z,PrintSpaces
    JR NC,TestColumn
    JR NextColumn
    PrintSpaces:
    PUSH DE
    LD A,' '
    CALL PrintToSerial
    POP DE
    DEC E
    RET Z
    JR PrintSpaces
    NotComma:
    CP Control::AT
    JR Z,TwoOperands
    CP Control::TAB
    JR Z,TwoOperands
    CP Control::INK                     ; the codes below it do nothing
    RET C
    LD DE,TakeLastOperand               ; the colors have one operand
    JR WaitForOperand
    TwoOperands:
    LD DE,TakeFirstOperand
    WaitForOperand:
    LD [ControlCode],A

    ; The operand is the channel's next character, so its output goes elsewhere for that.
    SetOutput:
    LD HL,[CurrentChannel]
    PUSH DE
    LD DE,Channel::OWN_OUTPUT
    ADD HL,DE
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    RET
    TakeFirstOperand:
    LD DE,TakeLastOperand
    LD [ControlCode+1],A
    JR SetOutput
    TakeLastOperand:
    LD DE,PrintToSerial
    CALL SetOutput
    LD D,A
    LD A,[ControlCode]
    CP Control::AT                      ; its last operand is the column
    JR Z,FitColumn
    CP Control::TAB                     ; its first is the column's low byte
    CCF
    RET NZ                              ; a color does nothing
    LD A,[ControlCode+1]
    LD D,A

    ; The column is in D: past the end of the line it counts from the start again.
    FitColumn:
    LD A,[SerialWidth]
    CP D
    JR Z,Reduce
    JR NC,GoToColumn
    Reduce:
    LD B,A
    LD A,D
    SUB B
    LD D,A
    JR FitColumn
    GoToColumn:
    LD A,D
    OR A
    JP Z,NewLine
    NextSpace:
    LD A,[SerialColumn]
    CP D
    RET Z
    PUSH DE
    LD A,' '
    CALL PrintToSerial
    POP DE
    JR NextSpace
    .endif
.endproc

;; Sends a byte through the serial port, once the other end takes one. It is the output of a `b` channel too.
;; In: A = the byte
;; Errors: BREAK into program
.proc SendSerialByte
    LD B,11                             ; a start bit, 8 bits of data and 2 stop bits
    CPL                                 ; the line has them the other way around
    LD C,A
    LD A,[TransferBorder]
    OUT [UlaPort],A
    LD A,CONTROL_SERIAL
    OUT [ControlPort],A
    CPL
    OUT [LinePort],A                    ; the line rests, at 0
    LD HL,[Baud]
    LD D,H
    LD E,L

    ; Waits for as long as a bit.
    WaitBefore:
    DEC DE
    LD A,D
    OR E
    JR NZ,WaitBefore
    WaitForDtr:
    .if VERSION = VERSION_1
    LD A,SPACE_ROW
    IN A,[UlaPort]
    OR $FF - 1                          ; now A is <CAPS_SHIFT_ROW> if SPACE is down, and $FF if not
    IN A,[UlaPort]
    RRA
    JP NC,ReportBreak
    .else
    CALL TestBreak
    .endif
    IN A,[ControlPort]
    AND DTR
    JR Z,WaitForDtr
    SCF                                 ; carry is the start bit
    DI
    NextBit:
    ADC A,0
    OUT [LinePort],A
    LD D,H
    LD E,L
    WaitForBit:
    DEC DE
    LD A,D
    OR E
    JR NZ,WaitForBit
    DEC DE                              ; only for the time that it takes
    XOR A
    SRL C                               ; zeros follow the data: the stop bits
    DJNZ NextBit
    EI
    LD A,1
    LD C,ControlPort
    LD B,CONTROL_IDLE
    OUT [LinePort],A
    OUT [C],B
    WaitAfter:
    DEC HL
    LD A,L
    OR H
    JR NZ,WaitAfter
.endproc

;; Gives the border its own color again. The second version keeps AF too, but the first loses A, and clears carry.
;; Keeps: BC, DE, HL
.proc RestoreBorder
    .if VERSION = VERSION_2
    PUSH AF
    .endif
    LD A,[BorderColor]
    AND PAPER_BITS
    RRCA
    RRCA
    RRCA
    OUT [UlaPort],A
    .if VERSION = VERSION_2
    POP AF
    .endif
    RET
.endproc

.if VERSION = VERSION_1

;; Reports that BREAK was down.
;; Errors: BREAK into program
.proc ReportBreak
    EI
    CALL RestoreBorder
    LD [IY],ErrorCode::BREAK_INTO_PROGRAM
    RST $28
.endproc
.endif
