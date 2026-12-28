; retrocore: style=strict

;; MOVE from one stream or channel to another.

;; Copies all characters from the source to the destination, until the source ends.
.proc Move
    SET LOADING,[IY+InterfaceFlags-ErrorNumber] ; so that the end of the source isn't an error
    CALL OpenOperand
    LD HL,[ChannelsStart]
    PUSH HL
    .if VERSION = VERSION_1
    CALL SwapOperandsForMove
    CALL OpenOperand
    CALL SwapOperandsForMove
    .else
    CALL SwapOperands                   ; the destination, in the second set
    CALL OpenOperand
    CALL SwapOperands
    .endif
    POP DE                              ; its channel may have moved the source's, by a map before it
    LD HL,[ChannelsStart]
    OR A
    SBC HL,DE
    LD DE,[MoveChannel]
    ADD HL,DE
    LD [MoveChannel],HL
    NextCharacter:
    LD HL,[MoveChannel]
    LD [CurrentChannel],HL
    TryAgain:
    CallMain MainRom::ReadCharacter
    JR C,Print
    JR Z,TryAgain                       ; nothing yet
    JR AtEnd
    Print:
    LD HL,[MoveChannel2]
    LD [CurrentChannel],HL
    CallMain MainRom::Restart10
    JR NextCharacter
    AtEnd:
    RES LOADING,[IY+InterfaceFlags-ErrorNumber]
    LD HL,[ChannelsStart]
    PUSH HL
    .if VERSION = VERSION_1
    CALL SwapOperandsForMove
    CALL CloseOperand
    CALL SwapOperandsForMove
    .else
    CALL SwapOperands
    CALL CloseOperand
    CALL SwapOperands
    .endif
    POP DE                              ; the destination and its map may be gone, so the source has moved
    LD HL,[ChannelsStart]
    OR A
    SBC HL,DE
    LD DE,[MoveChannel]
    ADD HL,DE
    LD [MoveChannel],HL
    CALL CloseOperand
    CALL CloseTemporaryChannels
    RET
.endproc

;; Opens one side of MOVE. For a stream, that's the channel that it has.
;; Out: MoveChannel = the channel
.proc OpenOperand
    LD A,[Stream]
    INC A
    JR Z,IsDevice                       ; it isn't a stream
    DEC A
    CallMain MainRom::OpenChannel
    LD HL,[CurrentChannel]
    LD [MoveChannel],HL
    RET
    IsDevice:
    LD A,[Device]
    CP 'M'
    JR NZ,NotMicrodrive
    CALL OpenFile
    XOR A
    CALL SetMotor
    LD [MoveChannel],IX
    BIT SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    RET Z                               ; it's a file of PRINT
    RST $20
    .byte Interface1Error::WRONG_FILE_TYPE
    NotMicrodrive:
    CP 'N'
    JR NZ,NotNetwork
    CALL MakeTemporaryNetworkChannel
    LD [MoveChannel],IX
    RET
    NotNetwork:
    CP 'T'
    JR Z,Serial
    CP 'B'
    JR Z,Serial
    RST $20
    .byte Interface1Error::NONSENSE
    Serial:
    CALL MakeSerialChannel
    LD [MoveChannel],DE
    PUSH DE
    POP IX
    SET TEMPORARY_BIT,[IX+Channel::LETTER] ; nothing removes it, so it stays after MOVE
    RET
.endproc

;; Closes one side of MOVE, if it isn't a stream.
;; In: MoveChannel = the channel
.proc CloseOperand
    LD A,[Stream]
    INC A
    RET NZ
    LD A,[Device]
    CP 'M'
    JR NZ,NotMicrodrive
    LD IX,[MoveChannel]
    CALL CloseFile
    RET
    NotMicrodrive:
    CP 'N'
    RET NZ
    LD IX,[MoveChannel]
    LD [CurrentChannel],IX
    CALL FlushNetwork
    RET
.endproc

.if VERSION = VERSION_1

;; Swaps the two sets of operands, from <Drive> and from <Drive2>, as <SwapOperands> does.
.proc SwapOperandsForMove
    LD DE,Drive
    LD HL,Drive2
    LD B,Drive2-Drive
    Next:
    LD A,[DE]
    LD C,[HL]
    EX DE,HL
    LD [HL],C
    LD [DE],A
    EX DE,HL
    INC HL
    INC DE
    DJNZ Next
    RET
.endproc
.endif
