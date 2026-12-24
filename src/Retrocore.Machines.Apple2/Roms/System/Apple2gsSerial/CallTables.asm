; retrocore: style=strict
;; The tables of the extended interface's calls, for <ExtendedCall>.

;; Each pair of calls' count of parameters, by the code over 2. The calls that do not exist have 0.
CallCounts:
    .byte 3, 0, 0, 3, 4, 3, 3, 0, 4, 4, 2, 4, 4

    ; Unused.
    .byte 0, 0, 0, 3, 3, 3, 3, 4, 0

;; The low byte of each pair's routine, less 1 for the rts that goes to it.
CallRoutinesLow:
    .lobytes ExtendedCall::ModeBitsCall - 1, ExtendedCall::BadCall - 1, ExtendedCall::BadCall - 1
    .lobytes PortStatusCall - 1, ChipRegisterCall - 1, HandshakeCall - 1
    .lobytes InterruptCall - 1, ExtendedCall::BadCall - 1, BufferCall::Get - 1
    .lobytes BufferCall - 1, FlushCall - 1, QueueStatusCall - 1
    .lobytes SendQueueCall - 1

;; The high byte of each pair's routine, as <CallRoutinesLow>.
CallRoutinesHigh:
    .hibytes ExtendedCall::ModeBitsCall - 1, ExtendedCall::BadCall - 1, ExtendedCall::BadCall - 1
    .hibytes PortStatusCall - 1, ChipRegisterCall - 1, HandshakeCall - 1
    .hibytes InterruptCall - 1, ExtendedCall::BadCall - 1, BufferCall::Get - 1
    .hibytes BufferCall - 1, FlushCall - 1, QueueStatusCall - 1
    .hibytes SendQueueCall - 1
