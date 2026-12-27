; retrocore: style=strict

;; Starting MIDI and its buffers.

;; Says where the MIDI buffers are: S-call $05. In operating modes 1.0 and 1.1 there are none.
;; In: BC = the address of 256 bytes for bytes to send, or 0; DE = that of 256 for those received, or 0
;; Out: A = 0, carry = clear
.proc DefineMidiBuffers
    DI
    LD A,[DriverMode]
    BIT 0,A
    JR NZ,In20
    LD HL,0
    PUSH HL
    PUSH HL
    JP LastByte
    In20:
    PUSH BC
    PUSH DE
    CALL ClearReceived
    LD HL,0
    LD [ReceiveBuffer],HL
    LD A,[MidiCommand]
    RES MIDI_RECEIVE_INTERRUPT_BIT,A
    LD [MidiCommand],A
    LD A,[MidiCommand]
    LD [MidiControl],A
    LD HL,[SendBuffer]
    LD A,L
    OR H
    JR Z,LastByte
    WaitSent:
    EI
    NOP
    DI
    LD A,[SentRead]
    LD C,A
    LD A,[SentWritten]
    CP C
    JR NZ,WaitSent
    LastByte:
    LD B,$B4
    WaitLast:
    DJNZ WaitLast
    POP HL
    LD [ReceiveBuffer],HL
    POP HL
    LD [SendBuffer],HL
.endproc

;; Resets the MIDI chip, and starts its receive interrupt if there is a buffer for it: S-call $0C.
;; Out: A = 0, carry = clear
.proc StartMidi
    DI
    LD C,MIDI_COMMAND
    LD HL,[ReceiveBuffer]
    LD A,L
    OR H
    JR Z,Load
    SET MIDI_RECEIVE_INTERRUPT_BIT,C
    Load:
    LD A,C
    LD [MidiCommand],A
    PUSH AF
    LD A,MIDI_RESET
    LD [MidiControl],A
    POP AF
    LD [MidiControl],A

    ; Give the MIDI chip the interrupts' vectors, <InterruptVectors>.
    LD A,<InterruptVectors
    LD [MidiVector],A
    LD A,<(InterruptVectors+2)
    LD [OtherVector],A
    LD A,>InterruptVectors
    LD I,A
    LD HL,TakeMidiInterrupt
    LD [InterruptVectors],HL
    LD HL,TakeInterrupt
    LD [InterruptVectors+2],HL
    CALL ClearSent
    CALL ClearReceived
    CALL EnableIn20
    RST ReturnOk
.endproc

;; Sends bytes to MIDI: R-call $20.
;; In: DE = their address; BC = how many
.proc SendMidi
    EX DE,HL
    NextByte:
    PUSH BC
    PUSH HL
    LD C,[HL]
    CALL SendMidiByte
    POP HL
    POP BC
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    RET
.endproc

;; Empties the buffer of bytes to send: F-call $01.
;; Out: A = 0
;; Keeps: BC, DE, HL
.proc ClearSent
    XOR A
    LD [SentRead],A
    LD [SentWritten],A
    RET
.endproc

;; Empties the buffer of received bytes and forgets the errors: F-call $00. A buffer that was full stays marked so,
;; as the code clears bit 0 in the place of <MIDI_BUFFER_FULL>.
;; Keeps: BC, DE, HL
.proc ClearReceived
    XOR A
    LD [ReceivedRead],A
    LD [ReceivedWritten],A
    LD A,[ReceiveStatus]
    AND $FF^MIDI_ERRORS^1
    LD [ReceiveStatus],A
    RET
.endproc

;; Forgets MIDI's errors: F-call $02.
;; Keeps: BC, DE, HL
.proc ClearErrors
    LD A,[ReceiveStatus]
    AND $FF^MIDI_ERRORS
    LD [ReceiveStatus],A
    RET
.endproc
