; retrocore: style=strict

;; The start of the ROM: the restarts, the interrupt's address, the marks that programs look for, and the driver's
;; entries. The manual (MBIOSM) calls the entries by letters, as the comments here say. All but the monitor's are for
;; programs, which put the FM unit's slot in page 0 to call them.

;; Reads a word of a structure.
;; In: HL = the structure's address; E = the word's offset, 0 to 255
;; Out: DE = the word; HL = the address of its high byte
;; Keeps: A, BC
.proc FetchField
    LD D,0
    ;; Takes an offset of 16 bits in DE.
    FromOffset:
    ADD HL,DE
    ;; Takes the word's own address in HL.
    FromAddress:
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

    .res 1, $00                         ; not used

;; <RealtimeEntry> in one byte.
.proc CallRealtime
    JP Realtime
.endproc

    .res 1, $00

;; Reads a byte in any slot, as the BIOS's routine at this address does: see <ReadSlot>.
;; Also: RDSLT (MBIOSM)
.proc ReadSlotEntry
    JP ReadSlot
.endproc

    .res 1, $00

;; <SetupEntry> in one byte.
.proc CallSetup
    JP Setup
.endproc

    .res 1, $00

;; Writes a byte in any slot: see <WriteSlot>.
;; Also: WRSLT (MBIOSM)
.proc WriteSlotEntry
    JP WriteSlot
.endproc

    .res 1, $00

;; Ends a routine with no error. A `RST` to here takes one byte: it drops its own return and goes back to the routine's
;; caller.
;; Out: A = 0, carry = clear
;; Keeps: BC, DE, HL
.proc ReturnOk
    POP AF                              ; the return after the `RST`
    ;; The same for a routine that jumps or calls here.
    Clear:
    XOR A
    RET
.endproc

    .res 1, $00

;; Calls a routine in any slot: see <CallSlot>.
;; Also: CALSLT (MBIOSM)
.proc CallSlotEntry
    JP CallSlot
.endproc

    .res 5, $00

;; Puts a slot in a page: see <SelectSlot>.
;; Also: ENASLT (MBIOSM)
.proc SelectSlotEntry
    JP SelectSlot
.endproc

    .res 1, $00

;; Adds a byte to an address.
;; In: HL = the address; A = the byte
;; Out: HL = the sum; A = its low byte
;; Keeps: BC, DE
.proc AddToPointer
    ADD A,L
    LD L,A
    RET NC
    INC H
    RET
.endproc

    .res 3, $00

;; Calls the routine in any slot that the bytes after the `RST` give: see <CallSlotInline>.
;; Also: CALLF (MBIOSM)
.proc CallSlotInlineEntry
    JP CallSlotInline
.endproc

    .res 5, $00

;; Interrupts come here in mode 1, while the FM unit is in page 0.
.proc InterruptEntry
    JP Interrupt
.endproc

    .res 43, $FF

;; Goes back: nothing in an MSX uses this interrupt.
.proc NonMaskableInterrupt
    RETN
.endproc

;; Yamaha's copyright, which nothing shows.
Copyright:
    .byte "    (C) 1984 by YAMAHA  "

;; What tells programs that this is Yamaha's FM unit.
Signature:
    .byte "MCHFM0"

;; The hardware: 8 for the SFG-05.
HardwareType:
    .byte $08

;; Not used.
UnusedType:
    .byte $00

;; The driver's version: $10 for the SFG-05's, less for the SFG-01's.
SoftwareVersion:
    .byte $10
    .res 7, $00

;; Starts the driver in operating mode 1.0, which is the SFG-01's: the manual's I-call 1.0. See <StartDriver10>.
.proc Initialize10Entry
    JP StartDriver10
.endproc

;; Does what can't wait, such as sending notes: the manual's R-call. See <Realtime>.
.proc RealtimeEntry
    JP Realtime
.endproc

;; Works with the music keyboard: the manual's K-call. See <Keyboard>.
.proc KeyboardEntry
    JP Keyboard
.endproc

;; Plays the notes that wait in the queues: the manual's P-call. See <Play>.
.proc PlayEntry
    JP PlayCall
.endproc

;; Sets the instruments and the rest up: the manual's S-call. See <Setup>.
.proc SetupEntry
    JP Setup
.endproc

;; Serves an interrupt that another slot's routine took: the manual's IRQC-call. See <HandleInterrupt>.
.proc HandleInterruptEntry
    JP HandleInterrupt
.endproc

;; Starts the music monitor in operating mode 1.0. See <StartMonitor>.
.proc StartMonitor10Entry
    JP StartMonitor
.endproc

;; Reads a byte from MIDI: the manual's M-call. See <Receive>.
.proc ReceiveEntry
    JP Receive
.endproc

;; Starts the driver in operating mode 1.1, with its storage where the program says: the manual's I-call 1.1. See
;; <StartDriver>.
.proc Initialize11Entry
    JP StartDriver
.endproc

;; Starts the driver in operating mode 2.0, with the Z80's interrupt mode 2 and buffers for MIDI: the manual's I-call
;; 2.0. See <StartDriver>.
.proc Initialize20Entry
    JP StartDriver20
.endproc

;; Starts the music monitor as `CALL MUSIC` does.
.proc StartMonitor20Entry
    JP StartMonitor::In20
.endproc

;; Works with the MIDI buffers: the manual's F-call. See <Fifo>.
.proc FifoEntry
    JP Fifo
.endproc

;; Calls MSX-DOS: the manual's BDOS-call. See <CallDisk>.
.proc DiskEntry
    JP CallDisk
.endproc

;; Ends the driver's work: the manual's END-call. See <StopDriver>.
.proc StopEntry
    JP StopDriver
.endproc

;; Finds the slot that a page has: the manual's `RDPP.0`. See <ReadPageSlot>.
.proc ReadPageSlotEntry
    JP ReadPageSlot
.endproc

;; Turns an event into a MIDI message. See <EventToMidi>.
;; Also: EVCNV0 (MBIOSM)
.proc EventToMidiEntry
    JP EventToMidi
.endproc

;; Turns a MIDI message into an event. See <MidiToEvent>.
;; Also: EVCNV1 (MBIOSM)
.proc MidiToEventEntry
    JP MidiToEvent
.endproc

;; Checks a MIDI message for a note. See <CheckNote>.
.proc CheckNoteEntry
    JP CheckNote
.endproc

;; Entries that only return.
SpareEntries:
    .res 27, $C9

; The monitor calls the rest, its routines in this half of the ROM.

;; See <PrintScreen>.
.proc PrintScreenEntry
    JP PrintScreen
.endproc

;; See <FindRecordMemory>.
.proc FindRecordMemoryEntry
    JP FindRecordMemory
.endproc

;; See <LayOutMonitor>.
.proc LayOutMonitorEntry
    JP LayOutMonitor
.endproc

;; See <SetDefaults>.
.proc SetDefaultsEntry
    JP SetDefaults
.endproc

;; See <ReadComputerKey>.
.proc ReadComputerKeyEntry
    JP ReadComputerKey
.endproc

;; See <WaitComputerKey>.
.proc WaitComputerKeyEntry
    JP WaitComputerKey
.endproc

;; See <WaitKeyUp>.
.proc WaitKeyUpEntry
    JP WaitKeyUp
.endproc

;; See <ClearComputerKeys>.
.proc ClearComputerKeysEntry
    JP ClearComputerKeys
.endproc

;; See <ScanComputerKeys>.
.proc ScanComputerKeysEntry
    JP ScanComputerKeys
.endproc

;; See <SetUpAccompaniment>.
.proc SetUpAccompanimentEntry
    JP SetUpAccompaniment
.endproc

;; See <SetUpDriver>.
.proc SetUpDriverEntry
    JP SetUpDriver
.endproc

;; See <LoadChosenVoice>.
.proc LoadChosenVoiceEntry
    JP LoadChosenVoice
.endproc

;; See <LoadMonitorVoice>.
.proc LoadMonitorVoiceEntry
    JP LoadMonitorVoice
.endproc

;; See <FindSoloInstrument>.
.proc FindSoloInstrumentEntry
    JP FindSoloInstrument
.endproc

;; See <ReadVoiceLfo>.
.proc ReadVoiceLfoEntry
    JP ReadVoiceLfo
.endproc

;; See <FindAtLeast>.
.proc FindAtLeastEntry
    JP FindAtLeast
.endproc

;; See <FindVoice>.
.proc FindVoiceEntry
    JP FindVoice
.endproc

;; See <SetLfoRate>.
.proc SetLfoRateEntry
    JP SetLfoRate
.endproc

;; See <SetTremolo>.
.proc SetTremoloEntry
    JP SetTremolo
.endproc

;; See <SetVibrato>.
.proc SetVibratoEntry
    JP SetVibrato
.endproc

;; See <FindVoiceName>.
.proc FindVoiceNameEntry
    JP FindVoiceName
.endproc

;; See <FindChosenVoice>.
.proc FindChosenVoiceEntry
    JP FindChosenVoice
.endproc

;; The address of <VersionProgram>.
VersionPointer:
    .word VersionProgram

;; Writes a word in a structure.
;; In: HL = the structure's address; A = the word's offset; DE = the word
;; Out: HL = the address of its high byte
;; Keeps: BC, DE
.proc StoreField
    ADD A,L
    LD L,A
    JP NC,Store
    INC H
    Store:
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Calls the routine at HL, for a `CALL` to here.
.proc JumpToHl
    JP [HL]
.endproc

;; Starts the music monitor from another slot: finds the slot this ROM is in and calls the monitor there, with
;; interrupts in mode 1 again after it.
.proc StartMonitor
    LD IX,StartIn10Entry
    JR Call
    ;; Starts it in operating mode 2.0.
    In20:
    LD IX,StartIn20Entry
    Call:
    DI
    LD HL,0
    CALL ReadPageSlotEntry
    PUSH AF
    POP IY
    CALL CallSlotEntry
    IM 1
    RET
.endproc
