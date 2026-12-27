; retrocore: style=strict

;; MIDI in and out: the interrupts of operating mode 2.0, and the bytes.

;; Takes the MIDI chip's interrupt in operating mode 2.0: sends the next byte or stores one received.
.proc TakeMidiInterrupt
    PUSH AF
    LD A,[MidiCommand]
    AND MIDI_RECEIVE_INTERRUPT
    JP Z,Send
    LD A,[MidiControl]
    AND MIDI_RECEIVED
    JP NZ,StoreReceivedByte
    Send:
    PUSH HL
    PUSH DE
    LD HL,[SendBuffer]
    LD A,[SentRead]
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    LD [MidiData],A
    INC E
    LD A,E
    LD [SentRead],A
    LD A,[SentWritten]
    CP E
    JP NZ,Done

    ; The last byte: no more interrupts for sending.
    LD HL,MidiCommand
    LD A,[HL]
    AND $FF^MIDI_SEND_INTERRUPT
    LD [HL],A
    LD [MidiControl],A
    Done:
    LD HL,ReceiveStatus
    RES 1,[HL]                          ; clears the mark of a full receive buffer too
    POP DE
    POP HL
    POP AF
    EI
    RET
.endproc

;; Sends a byte to MIDI: R-call $21 and F-call $03.
;;
;; It waits while 128 bytes or more wait to go out.
;; In: C = the byte
.proc SendMidiByte
    JR Check
    Wait:
    EI
    NOP
    Check:
    DI
    LD HL,[SendBuffer]
    LD A,L
    OR H
    JR Z,Direct
    LD A,[SentRead]
    LD D,A
    LD A,[SentWritten]
    LD E,A
    SUB D
    JP M,Wait
    LD D,0
    ADD HL,DE
    LD [HL],C
    INC E
    LD A,E
    LD [SentWritten],A
    LD HL,MidiCommand
    LD A,[HL]
    OR MIDI_SEND_INTERRUPT
    LD [HL],A
    LD [MidiControl],A
    EI
    RET

    ; Without a buffer, wait for the chip.
    Direct:
    LD A,[MidiControl]
    RRCA
    JR NC,Direct
    LD A,C
    LD [MidiData],A
    RST ReturnOk
.endproc

;; Stores a byte received, for <TakeMidiInterrupt>.
;;
;; <Midb::RECEIVE_VECTOR> gets it first, in C, and sets carry to keep it out of the buffer. A message of one byte from
;; $F8 on is also sent on if <Midb::MIDI_THRU> says so.
.proc StoreReceivedByte
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[MidiData]
    LD C,A
    LD A,[MidiControl]
    AND MIDI_ERRORS
    JP NZ,Error
    LD HL,[MidbPointer]
    LD DE,Midb::RECEIVE_VECTOR
    ADD HL,DE
    LD A,[HL]
    LD E,A
    INC HL
    OR [HL]
    JP Z,Received
    LD H,[HL]
    LD L,E
    OR A
    CALL JumpToHl
    Received:
    JP C,SendOn
    LD HL,[ReceiveBuffer]
    LD A,[ReceivedWritten]
    LD E,A
    LD D,0
    ADD HL,DE
    LD [HL],C
    INC E
    LD A,E
    LD [ReceivedWritten],A
    LD HL,ReceiveStatus
    BIT MIDI_BUFFER_FULL_BIT,[HL]       ; full already
    JP NZ,Overflow
    LD A,[ReceivedRead]
    CP E
    JP NZ,SendOn
    SET MIDI_BUFFER_FULL_BIT,[HL]
    SendOn:
    LD A,C
    AND $F8
    XOR $F8
    JP NZ,Done
    LD HL,[ChannelsPointer]
    LD DE,Midb::MIDI_THRU-Midb::CHANNELS
    ADD HL,DE
    LD A,C
    AND 7
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    RLCA
    CALL C,PutMidiByte
    Done:
    POP BC
    POP DE
    POP HL
    POP AF
    EI
    RET
    Overflow:
    LD A,MIDI_OVERRUN
    ;; Notes the errors in A and empties the buffer.
    Error:
    LD HL,ReceiveStatus
    OR [HL]
    AND $FF^MIDI_BUFFER_FULL
    LD [HL],A
    LD A,[MidiCommand]
    OR MIDI_CLEAR_ERRORS
    LD [MidiControl],A
    XOR A
    LD [ReceivedRead],A
    LD [ReceivedWritten],A
    JR Done
.endproc

;; Puts a byte in the buffer to send, if there is one, without a look at how full it is.
;; In: C = the byte
;; Keeps: BC
.proc PutMidiByte
    LD HL,[SendBuffer]
    LD A,H
    OR L
    RET Z
    LD A,[SentWritten]
    LD E,A
    LD D,0
    ADD HL,DE
    LD [HL],C
    INC A
    LD [SentWritten],A
    LD A,[MidiCommand]
    OR MIDI_SEND_INTERRUPT
    LD [MidiCommand],A
    LD [MidiControl],A
    RET
.endproc

;; Reads a byte from MIDI: the M-call.
;; Out: E = bit 1 set for a byte in D, clear for none; and errors in <MIDI_ERRORS>
;; Keeps: BC, HL
.proc Receive
    DI
    LD DE,[ReceiveBuffer]
    LD A,E
    OR D
    JR Z,Direct
    PUSH HL
    EX DE,HL
    LD A,[ReceiveStatus]
    AND MIDI_BUFFER_FULL
    JR NZ,TakeByte
    LD A,[ReceivedRead]
    LD E,A
    LD A,[ReceivedWritten]
    CP E
    JR NZ,TakeByte
    LD A,[ReceiveStatus]
    AND MIDI_ERRORS
    LD E,A
    EI
    POP HL
    RET
    TakeByte:
    LD D,0
    ADD HL,DE
    LD D,[HL]
    INC E
    LD A,E
    LD [ReceivedRead],A
    LD HL,ReceiveStatus
    LD A,[HL]
    AND MIDI_ERRORS
    LD [HL],A
    OR MIDI_RECEIVED
    LD E,A
    EI
    POP HL
    RET
    Direct:
    LD A,[MidiControl]
    LD E,A
    BIT 1,A
    RET Z
    LD A,[MidiData]
    LD D,A
    LD A,E
    AND MIDI_ERRORS
    RET Z
    LD A,[MidiCommand]
    OR MIDI_CLEAR_ERRORS
    LD [MidiControl],A
    RET
.endproc
