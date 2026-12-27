; retrocore: style=strict

;; Reaching the cassette and MSX-DOS, whose routines need the other slots in their pages.
;;
;; The entries $401F to $4025 of SlotSwitch.asm do the work in page 1, while BASIC's ROM is in page 0.

;; Stops the clocks' interrupts and MIDI and notes the slots of the pages, before a call of BASIC's ROM.
;; Out: PageSlots = the slots, SavedClocks = the clocks that interrupted
.proc LeaveDriver
    DI
    LD A,Midb::TIMER_CONTROL
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    RRCA
    RRCA
    AND CLOCKS_ON
    LD [SavedClocks],A
    LD C,0
    CALL LoadClocks
    CALL SuspendMidi
    LD HL,0
    CALL ReadPageSlotEntry
    LD [PageSlots],A
    LD HL,$4000
    CALL ReadPageSlotEntry
    LD [PageSlots+1],A
    LD HL,$8000
    CALL ReadPageSlotEntry
    LD [PageSlots+2],A
    RET
.endproc

;; Puts the slots of pages 1 and 2 back and starts MIDI and the clocks again.
.proc ReturnToDriver
    DI
    LD HL,$4000
    LD A,[PageSlots+1]
    CALL SelectSlotEntry
    LD HL,$8000
    LD A,[PageSlots+2]
    CALL SelectSlotEntry
    CALL ResumeMidi
    LD A,[SavedClocks]
    LD C,A
    JP LoadClocks
.endproc

;; Loads the user's voices from the cassette's file `VOICE`: S-call $21.
;; Out: A = 0, or BASIC's error, or $FF if they are larger than the room
.proc ReadVoices
    CALL PrepareVoices
    JP ReadCassette
.endproc

;; Saves the user's voices in the cassette's file `VOICE`: S-call $22.
;; Out: A = 0, or BASIC's error
.proc WriteVoices
    CALL PrepareVoices
    JP WriteCassette
.endproc

;; Loads the event buffer from the cassette's file <Midb::EVENT_FILE>: S-call $23.
;; Out: A = 0, or BASIC's error, or $FF if it is larger than the room
.proc ReadEvents
    CALL PrepareEvents
    JP ReadCassette
.endproc

;; Saves the event buffer in the cassette's file <Midb::EVENT_FILE>: S-call $24.
;; Out: A = 0, or BASIC's error
.proc WriteEvents
    CALL PrepareEvents
    JP WriteCassette
.endproc

;; Gives BASIC's variables the user's voices as a file.
.proc PrepareVoices
    LD IX,[MidbPointer]
    LD IY,[SlotWorkPointer]
    LD L,[IX+Midb::USER_VOICES]
    LD H,[IX+Midb::USER_VOICES+1]
    LD [SaveEntry],HL
    EX DE,HL
    LD HL,USER_VOICES_SIZE
    LD [TransferSize],HL
    ADD HL,DE
    DEC HL
    LD [SaveEnd],HL
    LD HL,VoiceFileName
    JR PrepareEvents::CopyName
.endproc

;; The name of the cassette's file with voices.
VoiceFileName:
    .byte "VOICE "

;; Gives BASIC's variables the event buffer as a file.
.proc PrepareEvents
    LD IX,[MidbPointer]
    LD IY,[SlotWorkPointer]
    LD L,[IX+Midb::EVENT_BUFFER]
    LD H,[IX+Midb::EVENT_BUFFER+1]
    LD [SaveEntry],HL
    EX DE,HL
    LD L,[IX+Midb::EVENT_SIZE]
    LD H,[IX+Midb::EVENT_SIZE+1]
    LD [TransferSize],HL
    ADD HL,DE
    DEC HL
    LD [SaveEnd],HL
    LD HL,[MidbPointer]
    LD DE,Midb::EVENT_FILE
    ADD HL,DE
    CopyName:
    LD DE,FileName
    LD BC,6
    LDIR
    RET
.endproc

;; Reads the cassette's file.
;; Out: A = the error, or 0
.proc ReadCassette
    LD IX,ReadCassetteEntry
    JR WriteCassette::Call
.endproc

;; Writes the cassette's file.
;; Out: A = the error, or 0
.proc WriteCassette
    LD IX,WriteCassetteEntry
    ;; Calls the routine at IX.
    Call:
    CALL LeaveDriver
    LD IY,[SavedClocks]                 ; the slot of page 0, this ROM's, in its high byte
    CALL CallSlotEntry
    CALL ReturnToDriver
    LD A,[SavedDe]
    OR A
    RET
.endproc

;; Calls MSX-DOS, unless the driver or the disk is busy or there is no disk interface.
;; In: C = the function; A, B, DE, HL = what it takes
;; Out: carry = set if the call wasn't made; otherwise A, BC, DE, HL = the function's
.proc CallDisk
    DI
    PUSH AF
    PUSH HL
    LD A,[BusyFlags]
    BIT 0,A                             ; a call that sets up
    JP NZ,Busy
    JR Check
    ;; The same for the file driver, during its own call.
    ForDriver:
    DI
    PUSH AF
    PUSH HL
    Check:
    LD A,[DiskBusy]
    BIT 0,A
    JP NZ,Busy
    LD A,[BusyFlags]
    AND BUSY_ALL^SETUP_BUSY
    JP NZ,Busy
    LD A,[HookDiskSectors]
    CP OPCODE_RET                       ; `RET` without a disk interface
    JP Z,Busy
    LD HL,DiskBusy
    SET 0,[HL]

    ; Pass the registers to the call in page 1, and take the function's back.
    POP HL
    POP AF
    LD [SavedHl],HL
    LD [SavedDe],DE
    LD [SavedBc],BC
    PUSH AF
    POP HL
    LD [SavedAf],HL
    CALL LeaveDriver
    LD IX,CallDosEntry
    LD IY,[SavedClocks]                 ; this ROM's slot in its high byte
    CALL CallSlotEntry
    CALL ReturnToDriver
    LD DE,[SavedDe]
    LD BC,[SavedBc]
    LD HL,[SavedAf]
    PUSH HL
    POP AF
    LD HL,[SavedHl]
    PUSH HL
    LD HL,DiskBusy
    RES 0,[HL]
    POP HL
    OR A
    RET
    Busy:
    POP HL
    POP AF
    SCF
    RET
.endproc
