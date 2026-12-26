; retrocore: style=strict

;; The RS232 port, which channel P prints through, and FORMAT, which sets its speed. The port's lines are those of the
;; sound chip's own port: bit 2 tells the other side to wait, bit 3 is what is sent, bit 6 tells that the other side
;; isn't ready, and bit 7 is what comes in.

;; Calls a routine for channel P, and goes back to the ROM that wants it, through <SerialDone>.
;;
;; For an INPUT from the channel, which has the other ROM's editor waiting, it reads characters into the line up to
;; ENTER.
;; In: AF' = the character for output; HL = the routine
;; Out: AF = what the routine gives
;; Errors: End of file
.proc CallSerialRoutine
    EI
    EX AF,AF'
    .if MODEL = MODEL_PLUS3
    LD DE,BASIC_PRINTER_DONE
    .else
    LD DE,SerialDone
    .endif
    PUSH DE
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    PUSH HL
    LD HL,[ErrorStack]
    LD E,[HL]
    INC HL
    LD D,[HL]
    AND A
    LD HL,BASIC_EDITOR_ERROR
    SBC HL,DE
    JR NZ,OneCharacter                  ; it isn't from INPUT

    ; The rest of the other ROM's editor is taken off the stack.
    POP HL
    LD SP,[ErrorStack]
    POP DE                              ; <BASIC_EDITOR_ERROR>, and then the <ErrorStack> before
    POP DE
    LD [ErrorStack],DE
    NextCharacter:
    PUSH HL
    LD DE,Received
    PUSH DE
    JP [HL]                             ; with a return to <Received>
    Received:
    JR C,HaveCharacter                  ; there is a character
    JR Z,Wait                           ; not yet
    EndOfFile:
    CALL RaiseError
    .byte ErrorCode::END_OF_FILE
    Wait:
    POP HL
    JR NextCharacter
    HaveCharacter:
    CP Control::ENTER
    JR Z,LineDone
    LD HL,[ReturnAddress]
    PUSH HL
    CallBasic Basic48::InsertCharacterWithMode ; puts it in the line
    POP HL
    LD [ReturnAddress],HL
    POP HL
    JR NextCharacter
    LineDone:
    POP HL
    LD A,[BankSwitch]
    OR ROM_LOW                          ; INPUT is in the other ROM
    PUSH AF
    .if MODEL = MODEL_PLUS3
    JP BASIC_PRINTER_DONE
    .else
    JP SerialDone
    .endif
    OneCharacter:
    POP HL
    LD DE,OneDone
    PUSH DE
    JP [HL]                             ; with a return to <OneDone>
    OneDone:
    RET C
    RET Z
    JR EndOfFile
.endproc

;; The statement FORMAT "P";n: sets the RS232 port's speed.
;; Errors: Invalid baud rate, Invalid device, Nonsense in BASIC
.proc FormatStatement
    CallBasic Basic48::Restart18
    CallBasic Basic48::GetString
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,NameDone                       ; only the syntax is checked
    CallBasic Basic48::PopFive
    LD A,C
    DEC A
    OR B
    JR Z,TestName                       ; the name has one character
    CALL RaiseError
    .byte EditorError::INVALID_DEVICE
    TestName:
    LD A,[DE]
    AND ~$20 & $FF                      ; as a capital
    CP 'P'
    JP NZ,GetNumber::Nonsense
    NameDone:
    LD HL,[TextPointer]
    LD A,[HL]
    CP ';'
    JP NZ,GetNumber::Nonsense
    CallBasic Basic48::Restart20
    CallBasic Basic48::GetNumber
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,NumberDone
    CallBasic Basic48::GetWord
    LD [FormatRate],BC
    NumberDone:
    CallBasic Basic48::Restart18
    CP Control::ENTER
    JR Z,AtEnd
    CP ':'
    JP NZ,GetNumber::Nonsense
    AtEnd:
    CALL EndOfStatement
    LD BC,[FormatRate]
    LD A,B
    OR C
    JR NZ,RateGiven
    CALL RaiseError
    .byte EditorError::INVALID_BAUD_RATE
    RateGiven:
    LD HL,BaudRates
    NextRate:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    LD A,H
    CP $25
    JR NC,Found                         ; no rate is that high: it takes the last
    AND A
    SBC HL,BC
    JR NC,Found                         ; HL is not below the rate that was given
    EX DE,HL
    INC HL
    INC HL
    JR NextRate
    Found:
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [BitTime],DE
    RET
.endproc

;; The speeds, each with its <BitTime>.
BaudRates:
    .word 50, 2725
    .word 110, 1236
    .word 300, 451
    .word 600, 224
    .word 1200, 110
    .word 2400, 54
    .word 4800, 25
    .word 9600, 11

;; Reads a byte from the RS232 port, if one comes in a while.
;;
;; The other side may send one more before it sees that it has to wait. That goes to <SecondByte>.
;; Out: carry = set if there is a byte in A; zero = set if there is none
;; Errors: BREAK into program
.proc ReadSerial
    .if MODEL = MODEL_PLUS3
    LD HL,MachineFlags
    BIT PRINT_SERIAL,[HL]
    JP Z,NoPort                         ; nothing comes from the parallel port
    .endif
    LD HL,SecondByte
    LD A,[HL]
    AND A
    JR Z,NoSecondByte
    LD [HL],0
    INC HL
    LD A,[HL]
    SCF
    RET
    .if MODEL = MODEL_PLUS3
    NoPort:
    CallBasic Basic48::InvalidDevice
    RET
    .endif
    NoSecondByte:
    CALL TestBreak
    DI
    EXX
    LD DE,[BitTime]
    LD HL,[BitTime]                     ; HL' = half a bit's time, DE' = a bit's
    SRL H
    RR L
    OR A
    LD B,250                            ; how often it looks for a start bit
    EXX
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    IN A,[C]
    OR SOUND_PORT_INPUTS
    AND ~SERIAL_WAIT & $FF              ; the other side may send
    LD B,E
    OUT [C],A
    LD H,A
    TestLine:
    LD B,D
    IN A,[C]
    AND SERIAL_IN
    JR Z,Low
    NoStartBit:
    EXX
    DEC B
    EXX
    JR NZ,TestLine
    XOR A
    PUSH AF
    JR TellToWait

    ; A start bit is 0 for three looks in a row.
    Low:
    IN A,[C]
    AND SERIAL_IN
    JR NZ,NoStartBit
    IN A,[C]
    AND SERIAL_IN
    JR NZ,NoStartBit
    EXX
    LD BC,SoundRegisterPort
    LD A,$80                            ; the 1 comes out after eight bits
    EX AF,AF'
    NextBit:
    ADD HL,DE                           ; the first time, one and a half bits
    NOP
    NOP
    NOP
    NOP
    BitDelay:
    DEC HL
    LD A,H
    OR L
    JR NZ,BitDelay
    IN A,[C]
    AND SERIAL_IN
    JP Z,ZeroBit
    EX AF,AF'
    SCF
    RRA
    JR C,HaveByte                       ; that was the last
    EX AF,AF'
    JP NextBit
    ZeroBit:
    EX AF,AF'
    OR A
    RRA
    JR C,HaveByte
    EX AF,AF'
    JP NextBit
    HaveByte:
    SCF
    PUSH AF
    EXX
    TellToWait:
    LD A,H
    OR SERIAL_WAIT
    LD B,E
    OUT [C],A

    ; The rest of the last bit goes by. Then it looks for a second start bit, for three bits' time.
    EXX
    LD H,D
    LD L,E
    LD BC,7
    OR A
    SBC HL,BC
    StopDelay:
    DEC HL
    LD A,H
    OR L
    JR NZ,StopDelay
    LD BC,SoundRegisterPort
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
    TestSecond:
    IN A,[C]
    AND SERIAL_IN
    JR Z,SecondLow
    DEC HL
    LD A,H
    OR L
    JR NZ,TestSecond
    POP AF
    EI
    RET                                 ; there is none
    SecondLow:
    IN A,[C]
    AND SERIAL_IN
    JR NZ,TestSecond
    IN A,[C]
    AND SERIAL_IN
    JR NZ,TestSecond
    LD H,D
    LD L,E
    LD BC,2
    SRL H
    RR L
    OR A
    SBC HL,BC
    LD BC,SoundRegisterPort
    LD A,$80
    EX AF,AF'
    NextSecondBit:
    NOP
    NOP
    NOP
    NOP
    ADD HL,DE
    SecondBitDelay:
    DEC HL
    LD A,H
    OR L
    JR NZ,SecondBitDelay
    IN A,[C]
    AND SERIAL_IN
    JP Z,SecondZeroBit
    EX AF,AF'
    SCF
    RRA
    JR C,HaveSecond
    EX AF,AF'
    JP NextSecondBit
    SecondZeroBit:
    EX AF,AF'
    OR A
    RRA
    JR C,HaveSecond
    EX AF,AF'
    JP NextSecondBit
    HaveSecond:
    LD HL,SecondByte
    LD [HL],1
    INC HL
    LD [HL],A
    POP AF
    EI
    RET
.endproc

;; Sends a character through the RS232 port, as a printer takes it.
;;
;; Words are written out, the user's graphics are `?`, and of the control characters only ENTER, COMMA, AT and TAB do
;; something: AT goes to its column, and the colors are left out, with their operands.
;; In: A = the character
.proc PrintSerial
    .if MODEL = MODEL_PLUS3
    PUSH HL
    LD HL,MachineFlags
    BIT PRINT_WORDS,[HL]
    POP HL
    JP Z,SendSerialByte                 ; every byte goes out as it is
    .endif
    PUSH AF
    LD A,[OperandsLeft]
    OR A
    JR Z,NotOperand
    DEC A
    LD [OperandsLeft],A
    JR NZ,FirstOperand                  ; there is another operand to come
    POP AF
    JP GoToColumn
    FirstOperand:
    POP AF
    LD [ControlCode+1],A
    RET
    NotOperand:
    POP AF
    CP Token::SPECTRUM
    JR C,NotWord
    LD HL,[ReturnAddress]
    PUSH HL
    CallBasic Basic48::PrintTokenOrUser
    POP HL
    LD [ReturnAddress],HL
    SCF
    RET
    NotWord:
    LD HL,Flags
    RES NO_LEADING_SPACE,[HL]
    CP ' '
    JR NZ,SpaceFlagSet
    SET NO_LEADING_SPACE,[HL]
    SpaceFlagSet:
    CP $7F
    JR C,Plain
    LD A,'?'                            ; blocks, the user's graphics, and the copyright sign
    Plain:
    CP ' '
    JR C,Control
    InLine:
    PUSH AF
    LD HL,PrintPosition
    INC [HL]
    LD A,[PrintWidth]
    CP [HL]
    JR NC,SendIt                        ; it still fits
    CALL NewLine
    LD A,1
    LD [PrintPosition],A
    SendIt:
    POP AF
    JP SendSerialByte
    Control:
    CP Control::ENTER
    JR NZ,NotEnter
    NewLine:
    XOR A
    LD [PrintPosition],A
    LD A,Control::ENTER
    CALL SendSerialByte
    LD A,LINE_FEED
    JP SendSerialByte
    NotEnter:
    CP Control::COMMA
    JR NZ,NotComma

    ; A comma goes to the next column that divides by 8, or to the line's end.
    LD BC,[PrintPosition]               ; B = <PrintWidth>
    LD E,0
    NextColumn:
    INC E
    INC C
    LD A,C
    CP B
    JR Z,Spaces
    Divide:
    SUB 8
    JR Z,Spaces
    JR NC,Divide
    JR NextColumn
    Spaces:
    PUSH DE
    LD A,' '
    CALL PrintSerial
    POP DE
    DEC E
    RET Z
    JR Spaces
    NotComma:
    CP Control::AT
    JR Z,TwoOperands
    CP Control::TAB
    JR Z,TwoOperands
    CP Control::INK
    RET C
    JR Color
    TwoOperands:
    LD [ControlCode],A
    LD A,2
    LD [OperandsLeft],A
    RET
    Color:
    LD [ControlCode],A
    LD A,2                              ; INK to OVER have only one: the next character is lost
    LD [OperandsLeft],A
    RET
.endproc

;; Goes to a column, after the last operand of AT or TAB.
;; In: A = the operand; ControlCode = the control character and the operand before
.proc GoToColumn
    LD D,A
    LD A,[ControlCode]
    CP Control::AT
    JR Z,InWidth
    CP Control::TAB
    CCF
    RET NZ                              ; a color: nothing to do
    LD A,[ControlCode+1]                ; TAB's low byte
    LD D,A
    InWidth:
    LD A,[PrintWidth]
    CP D
    JR Z,TakeWidth
    JR NC,ColumnKnown                   ; the column is less than the width
    TakeWidth:
    LD B,A
    LD A,D
    SUB B
    LD D,A
    JR InWidth
    ColumnKnown:
    LD A,D
    OR A
    JP Z,PrintSerial::NewLine
    NextSpace:
    LD A,[PrintPosition]
    CP D
    RET Z
    PUSH DE
    LD A,' '
    CALL PrintSerial
    POP DE
    JR NextSpace
.endproc

;; Sends a byte through the RS232 port, when the other side is ready: a start bit, eight bits, and two stop bits.
;; In: A = the byte
;; Errors: BREAK into program
.proc SendSerialByte
    .if MODEL = MODEL_PLUS3
    PUSH HL
    LD HL,MachineFlags
    BIT PRINT_SERIAL,[HL]
    POP HL
    JP Z,SendParallelByte
    .endif
    PUSH AF
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    NotReady:
    CALL TestBreak
    IN A,[C]
    AND SERIAL_NOT_READY
    JR NZ,NotReady
    LD HL,[BitTime]
    LD DE,2                             ; what the loop takes besides
    OR A
    SBC HL,DE
    EX DE,HL
    POP AF
    CPL                                 ; each bit goes out as its opposite
    SCF                                 ; the start bit
    LD B,11
    DI
    NextBit:
    PUSH BC
    PUSH AF
    LD A,$FE
    LD H,D
    LD L,E
    LD BC,SoundDataPort
    JP NC,One
    AND ~SERIAL_OUT & $FF
    OUT [C],A
    JR BitDelay
    One:
    OR SERIAL_OUT
    OUT [C],A
    JR BitDelay
    BitDelay:
    DEC HL
    LD A,H
    OR L
    JR NZ,BitDelay
    NOP
    NOP
    NOP
    POP AF
    POP BC
    OR A                                ; the stop bits come in as 0
    RRA
    DJNZ NextBit
    EI
    RET
.endproc
