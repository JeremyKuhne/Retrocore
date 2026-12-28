; retrocore: style=strict

;; CLOSE #, and what closes the channels of a single statement.

.if VERSION = VERSION_2
;; The copyright.
Copyright:
    .byte $7F, " 1983 Sinclair Research Ltd MJB "
.endif
    .res $1708 - *,$FF                  ; not used

;; Where the Spectrum's ROM comes in from its CLOSE #, at the third `INC HL` of <MainRom::CloseChannel>. The first
;; instruction is that one.
;; In: A = twice the stream's number, and 6
.proc EntryClose
    INC HL
    RST $30                             ; the system variables may not be there yet
    SRL A
    SUB 3
    RES DISCARD,[IY+InterfaceFlags-ErrorNumber]
    CALL CloseStream
    JP FinishStatement
.endproc

;; Closes a stream, and its channel if it is one that this ROM has made.
;; In: A = the stream; InterfaceFlags = with <DISCARD> set if what the channel still has isn't to be sent
;; Uses: AF, BC, DE, HL, IX
.proc CloseStream
    CallMain MainRom::GetStreamGet
    LD A,C
    OR B
    RET Z                               ; it isn't open
    PUSH BC
    PUSH HL
    LD HL,[ChannelsStart]
    DEC HL
    ADD HL,BC
    EX [SP],HL                          ; the channel's address is on the stack

    ; The stream is as at the computer's start.
    CallMain MainRom::CloseStatement+6
    LD HL,[ChannelsStart]
    LD DE,STANDARD_CHANNELS_SIZE
    ADD HL,DE
    POP DE
    SCF
    SBC HL,DE
    POP BC
    RET NC                              ; it's one of the Spectrum's ROM's
    PUSH BC
    PUSH DE
    EX DE,HL
    LD [CurrentChannel],HL              ; it has the channel, for what sends the rest
    INC HL                              ; HL = the letter's address
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    .if VERSION = VERSION_2

    ; If BREAK stops the sending, <CloseTemporaryChannels> removes the channel, or if it is the serial port's, the next
    ; CLOSE # does so without sending again.
    SET TEMPORARY_BIT,[HL]
    .endif
    LD DE,Channel::LENGTH-Channel::LETTER
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE                             ; its size is on the stack, over its address and the stream's data
    .if VERSION = VERSION_1
    CP 'B'                              ; this is never so: a `b` channel has a `T` here too, and gets the last ENTER
    JR Z,IsSerial
    .endif
    CP 'T'
    JR NZ,NotText
    IsSerial:
    BIT DISCARD,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,RemoveChannel
    LD A,Control::ENTER                 ; ends the last line
    CALL SendSerialByte
    JR RemoveChannel
    NotText:
    CP 'N'
    JR NZ,NotNetwork
    BIT DISCARD,[IY+InterfaceFlags-ErrorNumber]
    JR NZ,RemoveChannel
    CALL FlushNetwork
    JR RemoveChannel
    NotNetwork:
    CP 'M'
    JR NZ,RemoveChannel
    POP DE
    POP IX
    POP DE                              ; the stack is as it was before the call
    BIT DISCARD,[IY+InterfaceFlags-ErrorNumber]
    JP Z,CloseFile
    JP RemoveMicrodriveChannel
    RemoveChannel:
    POP BC
    POP HL
    PUSH BC
    CallMain MainRom::Reclaim

    ; The streams of the channels after it move down.
    XOR A
    LD HL,Streams+6
    NextStream:
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    LD [ErrorPosition],HL
    POP BC                              ; BC = the size
    POP HL                              ; HL = the channel's distance from <ChannelsStart> and 1
    PUSH HL
    PUSH BC
    AND A
    SBC HL,DE
    JR NC,GoOn                          ; it's before that channel
    EX DE,HL
    AND A
    SBC HL,BC
    EX DE,HL
    LD HL,[ErrorPosition]
    LD [HL],E
    INC HL
    LD [HL],D
    GoOn:
    LD HL,[ErrorPosition]
    INC HL
    INC HL
    INC A
    CP STREAMS
    JR C,NextStream
    LD [IY+ErrorPosition+1-ErrorNumber],0 ; a line has no place for a `?`
    POP HL
    POP HL
    RES DISCARD,[IY+InterfaceFlags-ErrorNumber]
    RET
.endproc

;; Removes the channels of a single statement without writing what they still have, and stops the motors. The serial
;; port's stay.
.proc CloseTemporaryChannels
    LD IX,[ChannelsStart]
    LD DE,STANDARD_CHANNELS_SIZE
    ADD IX,DE
    NextChannel:
    LD A,[IX+Channel::OUTPUT]
    CP CHANNELS_END
    JR NZ,TestMicrodrive
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    XOR A
    JP SetMotor
    RET                                 ; not used
    TestMicrodrive:
    LD A,[IX+Channel::LETTER]
    CP 'M' | TEMPORARY
    JR NZ,TestNetwork
    CALL RemoveMicrodriveChannel
    JR CloseTemporaryChannels
    TestNetwork:
    CP 'N' | TEMPORARY
    JR NZ,GoOn
    LD BC,NETWORK_CHANNEL_SIZE
    PUSH IX
    POP HL
    CallMain MainRom::Reclaim
    JR CloseTemporaryChannels
    GoOn:
    LD E,[IX+Channel::LENGTH]
    LD D,[IX+Channel::LENGTH+1]
    ADD IX,DE
    JR NextChannel
.endproc
