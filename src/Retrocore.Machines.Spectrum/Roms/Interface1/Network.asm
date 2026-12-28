; retrocore: style=strict

;; The network: up to 64 computers on one wire, which is active or at rest. It has <NetworkChannel>s.
;;
;; A packet starts with a scout, by which the sender takes the wire: a leader and the sender's station number, during
;; which it looks for others on the wire. Then the header, of 8 bytes, goes out, and after it up to 255 bytes of data.
;; The receiver answers both with a byte of 1, and without that the sender starts again. A packet for station 0 is for
;; all, and nobody answers it.
;;
;; The ROM writes 1 to the line to rest and 0 to be active, and reads it the other way around: 1 is active.

;; The input of a network channel.
;; Also: IN_N (SPECMD)
.proc ReadNetwork
    LD HL,ReceiveNetworkByte
    JP ReadFromChannel
.endproc

;; Gets a byte from the network: the channel's next one, or the first of the next packet.
;; Out: A = the byte; carry = set if there is one; zero = set if there is none yet, and clear with carry clear after the
;; last packet
;; Errors: Reading a 'write' file, BREAK into program
.proc ReceiveNetworkByte
    LD IX,[CurrentChannel]
    LD A,[IX+NetworkChannel::OUTPUT_LENGTH]
    AND A
    JR Z,NextInBuffer
    RST $20
    .byte Interface1Error::READING_WRITE_FILE
    NextInBuffer:
    LD A,[IX+NetworkChannel::INPUT_LENGTH]
    AND A
    JR Z,BufferEmpty                    ; the buffer is empty
    LD E,[IX+NetworkChannel::POSITION]
    DEC A
    SUB E
    JR C,BufferEmpty                    ; all of it has been read
    LD D,0
    INC E
    LD [IX+NetworkChannel::POSITION],E
    ADD IX,DE
    LD A,[IX+NetworkChannel::DATA-1]    ; the positions count from 1
    SCF
    RET
    BufferEmpty:
    LD A,[IX+NetworkChannel::KIND]
    AND A
    JR Z,WaitForPacket
    RET                                 ; the last packet has been read
    WaitForPacket:
    LD A,[TransferBorder]
    OUT [UlaPort],A
    DI
    TryAgain:
    CALL WaitForScout
    JR NC,NoPacket                      ; no scout came
    CALL ReceivePacket
    JR NZ,NoPacket                      ; the packet isn't for this channel, or it's broken
    EI
    CALL RestoreBorder
    LD [IX+NetworkChannel::POSITION],0
    LD A,[PacketKind]
    LD [IX+NetworkChannel::KIND],A
    JR NextInBuffer
    NoPacket:
    LD A,[IX+NetworkChannel::STATION]
    AND A
    JR Z,TryAgain                       ; for a message to all it waits until one comes
    EI
    CALL RestoreBorder
    AND 0                               ; zero is set, and carry is clear
    RET
.endproc

;; The output of a network channel: puts a byte in the buffer, and sends the buffer when it is full.
;; In: A = the byte
;; Errors: Writing to a 'read' file, BREAK into program
;; Also: OUT_N (SPECMD)
.proc WriteNetwork
    LD IX,[CurrentChannel]
    LD B,A
    LD A,[IX+NetworkChannel::INPUT_LENGTH]
    AND A
    LD A,B
    JR Z,Store
    RST $20
    .byte Interface1Error::WRITING_READ_FILE
    Store:
    LD E,[IX+NetworkChannel::OUTPUT_LENGTH]
    INC E
    JR NZ,HasRoom
    PUSH AF
    XOR A                               ; it isn't the last packet
    CALL SendPacketAndPause
    POP AF
    LD E,1                              ; the first byte of the next one
    HasRoom:
    LD [IX+NetworkChannel::OUTPUT_LENGTH],E
    LD D,0
    ADD IX,DE
    LD [IX+NetworkChannel::DATA-1],A
    RET
.endproc

;; Sends bytes, and waits for the receiver's answer unless they are for all.
;; In: HL = the bytes; E = their count; IX = the channel
;; Out: zero = the answer has come, or none is due
.proc SendAndGetAnswer
    CALL SendBytes
    LD A,[IX+NetworkChannel::STATION]
    AND A
    RET Z                               ; for all
    LD HL,NetworkResponse
    LD [HL],0
    LD E,1
    CALL ReceiveBytes
    RET NZ                              ; not in time
    LD A,[NetworkResponse]
    DEC A                               ; it has to be 1
    RET
.endproc

;; Sends the channel's buffer as a packet, and after one for all gives the receivers time for it.
;; In: IX = the channel; A = 1 for the last packet, and otherwise 0
;; Errors: BREAK into program
.proc SendPacketAndPause
    CALL SendPacket
    RET NZ
    JP PauseAfterSending
.endproc

;; Sends the channel's buffer as a packet, until it has been received.
;; In: IX = the channel; A = 1 for the last packet, and otherwise 0
;; Out: zero = the packet was for all
;; Errors: BREAK into program
.proc SendPacket
    LD [IX+NetworkChannel::KIND],A
    LD B,[IX+NetworkChannel::OUTPUT_LENGTH]
    LD A,[TransferBorder]
    OUT [UlaPort],A
    PUSH IX
    POP DE
    LD HL,NetworkChannel::DATA
    ADD HL,DE

    ; The data's checksum is their sum.
    XOR A
    SumData:
    ADD A,[HL]
    INC HL
    DJNZ SumData
    LD [IX+NetworkChannel::DATA_CHECKSUM],A
    LD HL,NetworkChannel::STATION
    ADD HL,DE
    PUSH HL

    ; The header's is that of the 7 bytes before it.
    LD B,NetworkChannel::HEADER_CHECKSUM-NetworkChannel::STATION
    XOR A
    SumHeader:
    ADD A,[HL]
    INC HL
    DJNZ SumHeader
    LD [HL],A
    DI
    SendAgain:
    CALL SendScout
    POP HL
    PUSH HL
    LD E,NETWORK_HEADER_SIZE
    CALL SendAndGetAnswer
    JR NZ,SendAgain
    PUSH IX
    POP HL
    LD DE,NetworkChannel::DATA
    ADD HL,DE
    LD E,[IX+NetworkChannel::OUTPUT_LENGTH]
    LD A,E
    AND A
    JR Z,Sent
    LD B,32                             ; the receiver needs some time after its answer
    Wait:
    DJNZ Wait
    CALL SendAndGetAnswer
    JR NZ,SendAgain
    Sent:
    INC [IX+NetworkChannel::BLOCK]
    JR NZ,Done
    INC [IX+NetworkChannel::BLOCK+1]
    Done:
    POP HL                              ; not needed any more
    CALL RestoreBorder
    EI
    LD A,[IX+NetworkChannel::STATION]
    AND A
    RET
.endproc

;; Waits for about 40 ms.
.proc PauseAfterSending
    LD DE,5376
    Next:
    DEC DE
    LD A,E
    OR D
    JR NZ,Next
    RET
.endproc

;; Receives a packet's header and its data, after its scout, if it is for this channel and the next one that it waits
;; for.
;; In: IX = the channel
;; Out: zero = the packet is in the channel; NetworkChannel::INPUT_LENGTH = its length
.proc ReceivePacket
    LD HL,PacketStation
    LD E,NETWORK_HEADER_SIZE
    CALL ReceiveBytes
    RET NZ
    LD HL,PacketStation
    XOR A
    LD B,NETWORK_HEADER_SIZE-1
    SumHeader:
    ADD A,[HL]
    INC HL
    DJNZ SumHeader
    CP [HL]
    RET NZ                              ; the checksum is wrong
    LD A,[PacketStation]
    AND A
    JR Z,ForAll
    CP [IX+NetworkChannel::OWN_STATION]
    RET NZ                              ; it's for another station
    LD A,[PacketSender]
    CP [IX+NetworkChannel::STATION]
    RET NZ                              ; it's from another station
    JR TestBlock
    ForAll:
    LD A,[IX+NetworkChannel::STATION]
    OR A
    RET NZ                              ; the channel is for messages from one station
    TestBlock:
    LD HL,[PacketBlock]
    LD E,[IX+NetworkChannel::BLOCK]
    LD D,[IX+NetworkChannel::BLOCK+1]
    AND A
    SBC HL,DE
    JR Z,Take                           ; it is the one that the channel waits for

    ; When an answer gets lost, the packet before is sent again. This is there to answer that one once more, but its
    ; number is lower by 1, and this test takes only one that is higher by 1: `DEC HL` should be `INC HL`.
    DEC HL
    LD A,H
    OR L
    RET NZ                              ; any other isn't taken
    CALL Take
    DEC [IX+NetworkChannel::BLOCK]      ; <Take> has counted it again, if its data came right
    JR NC,NotTaken                      ; DEC keeps carry, which <Take> clears, but maybe not if the data are wrong
    DEC [IX+NetworkChannel::BLOCK+1]
    NotTaken:
    OR 1
    RET
.endproc

;; Answers a packet's header, and receives the data.
;; In: IX = the channel
;; Out: zero = the data are in the channel's buffer
.proc Take
    LD A,[PacketStation]
    OR A
    CALL NZ,AnswerPacket                ; a packet for all has no answer
    LD A,[PacketLength]
    AND A
    JR Z,Received
    PUSH IX
    POP HL
    LD DE,NetworkChannel::DATA
    ADD HL,DE
    PUSH HL
    LD E,A
    CALL ReceiveBytes
    POP HL
    RET NZ
    LD A,[PacketLength]
    LD B,A
    LD A,[PacketDataChecksum]
    SumData:
    SUB [HL]
    INC HL
    DJNZ SumData
    RET NZ                              ; the checksum is wrong
    LD A,[PacketStation]
    AND A
    CALL NZ,AnswerPacket
    Received:
    LD A,[PacketLength]
    LD [IX+NetworkChannel::INPUT_LENGTH],A
    INC [IX+NetworkChannel::BLOCK]
    JR NZ,Done
    INC [IX+NetworkChannel::BLOCK+1]
    Done:
    CP A                                ; sets zero
    RET
.endproc

;; Opens a stream to the network.
.proc OpenNetwork
    CALL MakeNetworkChannel
    JP OpenStream
.endproc

;; Makes a network channel for one statement, and has the current channel be it.
;; Out: IX = the channel
.proc MakeTemporaryNetworkChannel
    CALL MakeNetworkChannel
    LD IX,[CurrentChannel]
    SET TEMPORARY_BIT,[IX+Channel::LETTER]
    RET
.endproc

;; Makes a channel of the network, as the last one, and has it be the current one.
;; In: Drive = the other station; OwnStation = this one
;; Out: DE = the channel
;; Errors: Out of memory
.proc MakeNetworkChannel
    LD HL,[ProgramStart]
    DEC HL
    LD BC,NETWORK_CHANNEL_SIZE
    PUSH BC
    .if VERSION = VERSION_2
    PUSH HL
    PUSH BC

    ; There has to be room for 80 bytes more.
    LD HL,[CalculatorTop]
    ADD HL,BC
    JP C,OutOfMemory
    LD BC,80
    ADD HL,BC
    JP C,OutOfMemory
    SBC HL,SP
    JP NC,OutOfMemory
    POP BC
    POP HL
    .endif
    CallMain MainRom::MakeRoom
    INC HL
    POP BC
    CALL MoveNames
    LD [CurrentChannel],HL
    EX DE,HL
    LD HL,NetworkChannelStart
    LD BC,NetworkChannelEnd-NetworkChannelStart
    LDIR
    LD A,[Drive]
    LD [DE],A
    INC DE
    LD A,[OwnStation]
    LD [DE],A                           ; the station that it is
    INC DE
    XOR A
    LD [DE],A
    LD H,D
    LD L,E
    INC DE
    LD BC,NETWORK_CHANNEL_SIZE-NetworkChannel::BLOCK-1 ; the rest is 0
    LDIR
    LD DE,[CurrentChannel]
    RET
    .if VERSION = VERSION_2
    OutOfMemory:
    LD [IY],ErrorCode::OUT_OF_MEMORY
    RST $28
    .endif
.endproc

;; The start of a <NetworkChannel>.
NetworkChannelStart:
    .word Entry08, Entry08
    .byte 'N'
    .word WriteNetwork, ReadNetwork
    .word NETWORK_CHANNEL_SIZE
;; The end of <NetworkChannelStart>.
NetworkChannelEnd:

;; Sends what a network channel still has, as the last packet, if it's one for output.
;; In: CurrentChannel = the channel
.proc FlushNetwork
    LD IX,[CurrentChannel]
    LD A,[IX+NetworkChannel::OUTPUT_LENGTH]
    AND A
    RET Z
    LD A,1                              ; 1 is for the last packet
    JP SendPacketAndPause
.endproc

;; Waits until the wire has been at rest for a while, which is a little different each time.
;; Uses: AF, B
.proc WaitForRest
    LD A,R
    OR %11000000
    LD B,A
    CALL TestRest
    JR C,WaitForRest
    RET
.endproc

;; Tells whether the wire stays at rest.
;; In: B = how many times to look
;; Out: carry = set if it was active
;; Errors: BREAK into program
.proc TestRest
    .if VERSION = VERSION_1
    LD A,SPACE_ROW
    IN A,[UlaPort]                      ; SPACE alone stops it
    RRCA
    JR NC,WaitForScout::Break
    .else
    CALL TestBreak
    .endif
    Next:
    PUSH BC                             ; only for the time that it takes
    POP BC
    IN A,[LinePort]
    RRCA
    RET C                               ; it's active
    DJNZ Next
    RET
.endproc

;; Waits for a scout: for the wire to become active after some rest.
;; In: IX = the channel
;; Out: carry = set after a scout; clear if none came in time
;; Errors: BREAK into program
.proc WaitForScout
    .if VERSION = VERSION_2
    CALL TestBreak
    .endif
    LD HL,450

    ; First it has to rest, or this could be the middle of a packet.
    WaitForRest:
    LD B,128
    CALL TestRest
    JR NC,WaitForStart
    DEC HL
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForRest
    LD A,[IX+NetworkChannel::STATION]
    AND A
    JR Z,WaitForRest                    ; for a message to all it waits until one comes
    RET
    WaitForStart:
    IN A,[LinePort]
    RRCA
    JR C,Started
    LD A,SPACE_ROW
    IN A,[UlaPort]
    .if VERSION = VERSION_1
    RRCA
    JR NC,Break
    .else
    OR $FF - 1                          ; now A is <CAPS_SHIFT_ROW> if SPACE is down, and $FF if not
    IN A,[UlaPort]
    RRA
    CALL NC,TestBreak
    .endif
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForStart
    LD A,[IX+NetworkChannel::STATION]
    AND A
    JR Z,WaitForStart                   ; for a message to all it waits until one comes
    RET
    .if VERSION = VERSION_1
    ;; Stops the program, as SPACE is down.
    Break:
    .else
    ; Nothing goes here in this version.
    .endif
    EI
    CALL RestoreBorder
    LD [IY],ErrorCode::BREAK_INTO_PROGRAM
    RST $28

    ; The rest of the scout goes by.
    Started:
    LD L,9
    NextBit:
    DEC L
    SCF                                 ; with carry set, for a scout
    RET Z
    LD B,14
    WaitForBit:
    DJNZ WaitForBit
    JR NextBit
.endproc

;; Takes the wire, once it's at rest: sends a leader, and this station's number from its highest bit on. If the wire
;; isn't as this has set it, another station sends a scout too, and this one waits and tries again.
;; Errors: BREAK into program
.proc SendScout
    CALL WaitForRest
    LD C,LinePort
    LD HL,9                             ; H = 0, to be active, and L = the count of bits
    LD A,[OwnStation]
    LD E,A
    IN A,[LinePort]
    RRCA
    JR C,SendScout                      ; another one was first
    NextBit:
    OUT [C],H
    LD D,H
    LD H,0
    RLC E                               ; H = the next bit of the number
    RL H
    LD B,8
    WaitForBit:
    DJNZ WaitForBit
    IN A,[LinePort]
    AND 1
    CP D                                ; what is read is the opposite of what was written
    JR Z,SendScout                      ; so another one has the wire
    DEC L
    JR NZ,NextBit
    LD A,1
    OUT [LinePort],A
    LD B,14
    WaitForEnd:
    DJNZ WaitForEnd
    RET
.endproc

;; Receives bytes from the network. The hardware makes the Z80 wait at each one's start, which times the bits that
;; follow.
;; In: HL = where to put them; E = their count, 0 for 256
;; Out: zero = they came; HL = the address after them
;; Also: INPAK (SPECMD)
.proc ReceiveBytes
    LD B,$FF
    WaitForStart:
    IN A,[LinePort]
    RRA
    JR C,Started                        ; it's active
    DJNZ WaitForStart
    INC B                               ; nothing came: zero is clear
    RET
    Started:
    LD B,E
    NextByte:
    LD E,$80                            ; the 1 comes out when there are eight bits
    LD A,CONTROL_NET_WAIT               ; the Z80 waits for the line
    OUT [ControlPort],A
    NOP
    NOP
    INC IX                              ; these only take time
    DEC IX
    INC IX
    DEC IX
    NextBit:
    LD A,0
    IN A,[LinePort]
    RRA
    RR E
    JP NC,NextBit
    LD [HL],E
    INC HL
    DJNZ NextByte
    CP A                                ; sets zero
    RET
.endproc

;; Answers a packet: sends a byte of 1.
.proc AnswerPacket
    LD A,1
    LD HL,NetworkResponse
    LD [HL],A
    LD E,A
.endproc

;; Sends bytes over the network, each after a start bit, with a stop bit.
;; In: HL = the bytes; E = their count, 0 for 256
;; Out: HL = the address after them
;; Also: OUTPAK (SPECMD)
.proc SendBytes
    XOR A
    OUT [LinePort],A                    ; active, for a start
    LD B,4
    WaitBefore:
    DJNZ WaitBefore
    NextByte:
    LD A,[HL]
    CPL
    SCF                                 ; the start bit, 1, goes first, and the stop bit, 0, comes in after the last
    RLA
    LD B,10
    NextBit:
    OUT [LinePort],A
    RRA
    AND A                               ; with carry clear, 0s come in after the byte: the stop bit
    DEC B
    LD D,0                              ; only for the time that it takes
    JP NZ,NextBit
    INC HL
    DEC E
    PUSH HL                             ; only for the time that it takes
    POP HL
    JP NZ,NextByte
    LD A,1
    OUT [LinePort],A                    ; the wire rests
    RET
.endproc
