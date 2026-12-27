; retrocore: style=strict

;; The start of the second half: the program of BASIC's `CALL MUSIC`, which is in page 1.
;;
;; First come the entries, then the calls of BASIC's ROM and MSX-DOS, which put BASIC's ROM in page 0, where the driver
;; is otherwise.

;; The header that the BIOS looks for: the letters, no routine for the start, the statement's, and none for a device or
;; a program in BASIC.
CartridgeHeader:
    .byte "AB"
    .word 0, MusicStatement, 0, 0, 0, 0, 0

;; Starts the monitor. See <StartFromBasic>.
.proc StartFromBasicEntry
    JP StartFromBasic
.endproc

;; Starts it with the driver in operating mode 1.0. See <StartIn10>.
.proc StartIn10Entry
    JP StartIn10
.endproc

;; Starts it in operating mode 2.0. See <StartIn20>.
.proc StartIn20Entry
    JP StartIn20
.endproc

;; Puts BASIC's ROM in page 0. See <ShowBasic>.
.proc ShowBasicEntry
    JP ShowBasic
.endproc

;; Puts the slots back. See <HideBasic>.
.proc HideBasicEntry
    JP HideBasic
.endproc

;; Calls MSX-DOS. See <RunDosCall>.
.proc CallDosEntry
    JP RunDosCall
.endproc

;; Writes a cassette's file. See <WriteTapeFile>.
.proc WriteCassetteEntry
    JP WriteTapeFile
.endproc

;; Reads one. See <ReadTapeFile>.
.proc ReadCassetteEntry
    JP ReadTapeFile
.endproc

;; Checks a key's code for the keyboard's country. See <FilterKey>.
.proc FilterKeyEntry
    JP FilterKey
.endproc

;; Takes the statement that `CALL` looks for, if it is `MUSIC`.
;; In: HL = the text pointer
;; Out: carry = set if it isn't, and then HL = the text pointer
.proc MusicStatement
    DI
    PUSH HL
    LD HL,StatementText
    LD DE,StatementName
    LD B,5
    NextLetter:
    LD A,[DE]
    OR $20                              ; lower case
    CP [HL]
    JR NZ,Other
    INC HL
    INC DE
    DJNZ NextLetter

    ; Put page 1's slot, this ROM's, in page 0 too. Its secondary slot comes from <SecondarySlots>, from
    ; the entry for its primary slot.
    LD C,SlotSelect
    IN A,[C]
    RRCA
    RRCA
    AND 3
    LD E,A
    IN A,[C]
    AND $FC
    OR E
    LD B,A
    LD D,0
    LD HL,SecondarySlots
    ADD HL,DE
    LD A,[HL]
    RRCA
    RRCA
    AND 3
    LD D,A
    LD A,[HL]
    AND $FC
    OR D
    LD D,A

    ; Reach the secondary slot register in page 3 a moment.
    RRC E
    RRC E
    IN A,[C]
    AND $3F
    OR E
    OUT [C],A
    LD A,D
    LD [SecondarySlotRegister],A
    OUT [C],B
    JP StartFromBasicEntry
    Other:
    POP HL
    SCF
    RET
.endproc

;; The statement's name. <MusicStatement> compares only its letters.
StatementText:
    .byte "music"

;; Puts the first secondary slot of slot 0, which has BASIC's ROM, in page 0. Interrupts are off when it returns.
;; Out: B = the old <SlotSelect>; C = the same with slot 0 in page 3; D = the old secondary slots of slot 0
.proc ShowBasic
    DI
    IN A,[SlotSelect]
    LD B,A
    AND $FC
    LD H,A

    ; Slot 0's secondary slot register shows while it is in page 3.
    LD A,B
    AND $3F
    LD C,A
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD D,A
    AND $FC
    LD [SecondarySlotRegister],A
    LD L,A
    LD A,H
    OUT [SlotSelect],A
    LD A,L
    LD [SecondarySlots],A
    RET
.endproc

;; Puts the slots back after <ShowBasic>. Interrupts are off when it returns.
;; In: B, C, D = as <ShowBasic> gives them
.proc HideBasic
    DI
    LD A,C
    OUT [SlotSelect],A
    LD A,D
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    LD A,D
    LD [SecondarySlots],A
    RET
.endproc

;; Calls MSX-DOS with the registers that <CallDisk> keeps in <SavedAf> and after it, and leaves the function's there.
.proc RunDosCall
    CALL TakeHooks
    PUSH BC
    PUSH DE
    LD [SavedStack],SP
    LD HL,[SavedAf]
    PUSH HL
    POP AF
    LD BC,[SavedBc]
    LD DE,[SavedDe]
    LD HL,[SavedHl]
    CALL DOS_ENTRY
    ;; Ends a call that works in BASIC's slots: DE and A are what it gives.
    Finish:
    DI
    LD SP,[SavedStack]
    LD [SavedHl],HL
    LD [SavedDe],DE
    LD [SavedBc],BC
    PUSH AF
    POP HL
    LD [SavedAf],HL
    POP DE
    POP BC
    JP RestoreHooks
.endproc

;; Writes a file to the cassette as `BSAVE` does: the header, the name <FileName>, and the <TransferSize> bytes at
;; <SaveEntry>. The addresses in the file are 0 up.
;; Out: SavedDe = 0 in its low byte, or <TAPE_ERROR>
.proc WriteTapeFile
    CALL TakeHooks
    PUSH BC
    PUSH DE
    LD [SavedStack],SP
    LD A,TAPE_BINARY                    ; not 0, so a long header
    CALL StartTapeWrite
    LD A,TAPE_BINARY
    LD B,10
    NextMark:
    CALL WriteTapeByte
    DJNZ NextMark
    LD HL,FileName
    LD B,6
    NextLetter:
    LD A,[HL]
    INC HL
    CALL WriteTapeByte
    DJNZ NextLetter
    CALL StopTapeWrite
    XOR A                               ; a short header
    CALL StartTapeWrite
    CALL WriteTapeZero                  ; the first address, 0
    LD HL,[TransferSize]
    DEC HL
    CALL WriteTapeWord
    CALL WriteTapeZero                  ; the address to run, 0
    LD HL,[SaveEntry]
    LD BC,[TransferSize]
    NextByte:
    LD A,[HL]
    INC HL
    CALL WriteTapeByte
    JR C,Failed
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    LD E,0
    .byte $21                           ; LD HL,nn: skips the next two bytes
    Failed:
    LD E,TAPE_ERROR
    PUSH DE
    CALL StopTapeWrite
    POP DE
    JP RunDosCall::Finish
.endproc

;; Writes a word of 0 to the cassette.
;; Out: carry = set for an error in the second byte
.proc WriteTapeZero
    LD HL,0
.endproc

;; Writes HL to the cassette.
;; Out: carry = set for an error in the second byte
.proc WriteTapeWord
    LD A,L
    CALL WriteTapeByte
    LD A,H
.endproc

;; Writes a byte to the cassette.
;; In: A = the byte
;; Out: carry = set for an error
;; Keeps: BC, DE, HL
.proc WriteTapeByte
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL WriteTape
    JR C,Failed
    POP AF
    POP BC
    POP DE
    POP HL
    OR A
    RET
    Failed:
    POP AF
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

;; Reads a file from the cassette as `BLOAD` does: the file with the name <FileName>, to <SaveEntry>, if its size is not
;; more than <TransferSize>.
;; Out: SavedDe = 0 in its low byte, <TAPE_ERROR>, or <TAPE_TOO_LARGE>
.proc ReadTapeFile
    XOR A
    LD [BinaryRun],A

    ; Set bit 0 of <LoadFlags>, as BASIC has it while it loads a program.
    LD HL,LoadFlags
    LD A,[HL]
    PUSH AF
    SET 0,[HL]
    CALL LoadTapeFile
    POP AF
    LD [LoadFlags],A
    RET
.endproc

;; Does the work of <ReadTapeFile>.
.proc LoadTapeFile
    CALL TakeHooks
    PUSH BC
    PUSH DE
    LD [SavedStack],SP
    LD C,TAPE_BINARY
    LD IX,FIND_TAPE_FILE
    LD IY,[SlotOfBasic]                 ; BASIC's slot in its high byte
    CALL CallSlotEntry
    CALL StartTapeRead
    JR C,Failed

    ; Take the size from the first and last addresses.
    CALL ReadTapeWord
    EX DE,HL
    CALL ReadTapeWord
    INC HL
    OR A
    SBC HL,DE
    EX DE,HL
    LD HL,[TransferSize]
    OR A
    SBC HL,DE
    JR C,TooLarge
    CALL ReadTapeWord                   ; the address to run, which isn't used
    LD HL,[SaveEntry]
    NextByte:
    CALL ReadTapeByte
    LD [HL],A
    INC HL
    DEC DE
    LD A,E
    OR D
    JR NZ,NextByte
    LD E,0
    .byte $21                           ; LD HL,nn: skips the next two bytes
    Failed:
    LD E,TAPE_ERROR
    .byte $21                           ; and again
    TooLarge:
    LD E,TAPE_TOO_LARGE
    PUSH DE
    CALL StopTapeRead
    POP DE
    JP RunDosCall::Finish
.endproc

;; Reads a word from the cassette. An error ends the file.
;; Out: HL = the word
;; Keeps: BC, DE
.proc ReadTapeWord
    CALL ReadTapeByte
    LD L,A
    CALL ReadTapeByte
    LD H,A
    RET
.endproc

;; Reads a byte from the cassette. An error ends the file: it goes to <LoadTapeFile>'s end without the return address,
;; as <RunDosCall::Finish> loads the stack pointer.
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadTapeByte
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ReadTape
    POP BC
    POP DE
    POP HL
    RET NC
    JR LoadTapeFile::Failed
.endproc

;; Gets ready for BASIC's ROM: takes the hooks of the interrupt and of BASIC's errors, and puts BASIC's ROM in page 0.
;; Out: B, C, D = as <ShowBasic> gives them
.proc TakeHooks
    LD HL,[SlotWorkPointer]

    ; A disk error goes to <HookError> too.
    LD DE,HookError
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL

    ; Save the hooks and the vector.
    LD HL,HookInterrupt
    LD BC,5
    LDIR
    LD HL,HookError
    LD BC,5
    LDIR
    LD HL,[DiskErrorVector]
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL

    ; The interrupts of the FM unit are off, so the hook only ends an interrupt.
    PUSH DE
    LD HL,InterruptExit
    LD BC,.sizeof(InterruptExit)
    LDIR
    POP DE
    LD HL,HookInterrupt
    LD [HL],OPCODE_JP
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D

    ; An error goes to <ErrorExit>, by an `RST` with this ROM's slot and the address after it.
    LD HL,HookError
    LD [HL],OPCODE_RST_30
    INC HL
    LD A,[PageSlots]
    LD [HL],A
    INC HL
    LD DE,ErrorExit
    LD [HL],E
    INC HL
    LD [HL],D

    ; Without a disk interface the hook has `RET`, but any byte that shares a bit with that, as it does
    ; itself, passes for a disk's.
    LD A,[HookDiskSectors]
    AND OPCODE_RET
    JR Z,GetBasic
    LD HL,[SlotWorkPointer]
    LD [DiskErrorVector],HL
    GetBasic:
    JP ShowBasicEntry
.endproc

;; Ends an interrupt of the BIOS without its work. <TakeHooks> copies it to <SlotWork::INTERRUPT_EXIT>.
.proc InterruptExit
    IN A,[VdpControl]
    POP HL                              ; the hook's return address
    POP IX
    POP IY
    POP AF
    POP BC
    POP DE
    POP HL
    EXX
    EX AF,AF'
    POP AF
    POP BC
    POP DE
    POP HL
    DI
    RET
.endproc

;; Takes an error of BASIC or the disk: ends the call with A = <DOS_DISK_ERROR>.
.proc ErrorExit
    DI
    LD A,DOS_DISK_ERROR
    JP RunDosCall::Finish
.endproc

;; Puts the slots and the hooks back after <TakeHooks>.
;; In: B, C, D = as <ShowBasic> gives them
.proc RestoreHooks
    CALL HideBasicEntry
    LD HL,[SlotWorkPointer]
    INC HL
    INC HL
    LD DE,HookInterrupt
    LD BC,5
    LDIR
    LD DE,HookError
    LD BC,5
    LDIR
    LD A,[HookDiskSectors]
    AND OPCODE_RET
    JR Z,Return
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD [DiskErrorVector],DE
    Return:
    RET
.endproc
