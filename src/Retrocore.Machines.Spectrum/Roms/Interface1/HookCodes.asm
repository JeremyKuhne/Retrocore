; retrocore: style=strict

;; The hook codes: what a program can have this ROM do, with a `RST $08` and a <HookCode> after it.

;; Calls the routine for a hook code, and returns to the program after the code.
;; In: A = the code less <FIRST_HOOK_CODE>; HL = the code's address; stack = AF
.proc RunHookCode
    CP (HookRoutinesEnd-HookRoutines)/2
    JR C,IsHookCode
    RST $20
    .byte Interface1Error::HOOK_CODE
    IsHookCode:
    LD [IY],ErrorCode::OK
    SET PRINT_L_MODE,[IY+Flags-ErrorNumber]
    INC HL                              ; the program goes on after the code
    EX [SP],HL
    PUSH HL
    ADD A,A
    LD D,0
    LD E,A
    LD HL,HookRoutines
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP AF                              ; with the caller's A
    LD HL,LeaveRom
    PUSH HL
    EX DE,HL
    JP [HL]
.endproc

;; Calls a routine that the program has the address of in <HookAddress>, with this ROM in.
.proc CallShadowRom
    LD HL,[HookAddress]
    JP [HL]
.endproc

;; Does nothing more, as the system variables have been made by <HandleEntry>.
.proc DoNothing
    RET
.endproc

;; The routines of the hook codes, in the order of <HookCode>.
HookRoutines:
    .word ReadKey, PrintToScreen, ReceiveSerialByte, SendSerialByte, PrintToPrinter, TestKeys, SetMotor, OpenFile
    .word CloseFile, EraseFile, ReadNextRecord, WriteBuffer, ReadChosenRecord, ReadChosenSector, ReadNextSector
    .word WriteChosenSector
    .if VERSION = VERSION_1
    .word OpenFile                      ; this should be MakeMicrodriveChannel
    .else
    .word MakeMicrodriveChannel
    .endif
    .word RemoveMicrodriveChannel, MakeTemporaryNetworkChannel, CloseNetwork, GetNetworkPacket, SendPacket
    .word DoNothing, CallShadowRom
    .if VERSION = VERSION_2
    .word ReadNextDescriptor, OpenSerialBytes
    .endif
;; The end of <HookRoutines>.
HookRoutinesEnd:

;; Waits for a key.
;; Out: A = its character
.proc ReadKey
    EI
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    Wait:
    HALT
    CallMain MainRom::ReadKeyboard
    BIT NEW_KEY,[IY+Flags-ErrorNumber]
    JR Z,Wait
    LD A,[LastKey]
    RET
.endproc

;; Prints a character on the upper screen.
;; In: A = the character
.proc PrintToScreen
    PUSH AF
    LD A,UPPER_STREAM
    Print:
    LD HL,ScrollCount
    LD [HL],$FF                         ; the screen doesn't stop to ask
    CallMain MainRom::OpenChannel
    POP AF
    CallMain MainRom::Restart10
    RET
.endproc

;; Prints a character on the printer.
;; In: A = the character
.proc PrintToPrinter
    PUSH AF
    LD A,PRINTER_STREAM
    JR PrintToScreen::Print
.endproc

;; Tells whether a key is down.
;; Out: zero = none is
.proc TestKeys
    XOR A                               ; A = 0 selects all rows
    IN A,[UlaPort]
    AND KEYS_IN_ROW
    SUB KEYS_IN_ROW
    RET
.endproc

;; Reads the next record of a file of PRINT.
;; In: IX = the channel
;; Errors: End of file, File not found, Wrong file type, Microdrive not present, BREAK into program
.proc ReadNextRecord
    BIT LAST_RECORD,[IX+MicrodriveChannel::RECORD_FLAG]
    JR Z,HasNext
    LD [IY],ErrorCode::END_OF_FILE
    RST $28
    HasNext:
    INC [IX+MicrodriveChannel::RECORD]
.endproc

;; Reads the record of the number in MicrodriveChannel::RECORD, of a file of PRINT.
;; In: IX = the channel
;; Errors: File not found, Wrong file type, Microdrive not present, BREAK into program
.proc ReadChosenRecord
    CALL ReadRecord
    BIT SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    RET Z                               ; it's a file of PRINT
    CALL RemoveMicrodriveChannel
    RST $20
    .byte Interface1Error::WRONG_FILE_TYPE
.endproc

;; Closes a network channel: sends what it still has, and removes it.
;; In: IX = the channel, which is the current one too
.proc CloseNetwork
    CALL FlushNetwork
    PUSH IX
    POP HL
    LD BC,NETWORK_CHANNEL_SIZE
    CallMain MainRom::Reclaim
    RET
.endproc

;; Waits for a packet, and receives it.
;; In: IX = the channel
;; Out: carry = set if there is none, or it isn't for the channel; but in the first version it is always clear, as
;; <RestoreBorder> clears it
;; Errors: BREAK into program
.proc GetNetworkPacket
    LD A,[TransferBorder]
    OUT [UlaPort],A
    DI
    CALL WaitForScout
    JR NC,None
    CALL ReceivePacket
    JR NZ,None
    EI
    AND A
    JP RestoreBorder
    None:
    SCF
    EI
    JP RestoreBorder
.endproc

;; Reads the sector of the number in MicrodriveChannel::RECORD, with the motor on.
;; In: IX = the channel
;; Out: carry = set if it's broken or of a saved file, and then <ClearSector> has been called
;; Errors: File not found, BREAK into program
.proc ReadChosenSector
    LD HL,SECTORS_TO_LOOK_AT
    LD [SectorCount],HL
    Next:
    CALL ReadHeader
    LD A,[IX+MicrodriveChannel::SECTOR]
    CP [IX+MicrodriveChannel::RECORD]
    JR Z,ReadIt
    CALL CountSector
    JR NZ,Next
    RST $20
    .byte Interface1Error::FILE_NOT_FOUND
    ReadIt:
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL ReadRecordBlock
    CALL SumDescriptor
    JR NZ,Clear
    LD DE,MicrodriveChannel::DATA-MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumData
    JR NZ,Clear
    OR A
    BIT SAVED_FILE,[IX+MicrodriveChannel::RECORD_FLAG]
    RET Z                               ; it's of a file of PRINT
    Clear:
    CALL ClearSector
    SCF
    RET
.endproc

;; Reads the next sector, with the motor on.
;; In: IX = the channel
;; Out: carry = set if it's broken or of a saved file, and then <ClearSector> has been called
;; Errors: BREAK into program
.proc ReadNextSector
    LD HL,SECTORS_TO_LOOK_AT
    LD [SectorCount],HL
    CALL ReadHeader
    JR ReadChosenSector::ReadIt
.endproc

;; Writes the channel's record to the sector of the number in MicrodriveChannel::RECORD, with the motor on.
;; In: IX = the channel
;; Errors: File not found, Drive 'write' protected, BREAK into program
.proc WriteChosenSector
    LD HL,SECTORS_TO_LOOK_AT
    LD [SectorCount],HL
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::RECORD_PREAMBLE
    ADD HL,DE
    PUSH HL
    LD DE,PREAMBLE_SIZE
    ADD HL,DE
    CALL SumDescriptor
    LD DE,MicrodriveChannel::DATA-MicrodriveChannel::RECORD_FLAG
    ADD HL,DE
    CALL SumData
    Next:
    CALL ReadHeader
    LD A,[IX+MicrodriveChannel::SECTOR]
    CP [IX+MicrodriveChannel::RECORD]
    JR Z,TestProtection
    CALL CountSector
    JR NZ,Next
    RST $20
    .byte Interface1Error::FILE_NOT_FOUND
    TestProtection:
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Write
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Write:
    LD A,CONTROL_ERASE
    OUT [ControlPort],A
    LD BC,360                           ; the gap after the header
    CALL Wait
    POP HL
    CALL WriteBlock
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    CALL TestSectorBit
    LD A,B
    OR [HL]
    LD [HL],A
    RET
.endproc

;; Overwrites the data that have been read, and in the second version all from the header on but the last byte. It is as
;; a routine that clears them would be, but nothing puts a 0 in the first byte, so all get what that one has: the data's
;; first byte, or in the second version the header's flags.
;; In: IX = the channel
.proc ClearSector
    PUSH IX
    POP HL
    .if VERSION = VERSION_1
    LD DE,MicrodriveChannel::DATA
    .else
    LD DE,MicrodriveChannel::HEADER_FLAG
    .endif
    ADD HL,DE
    LD D,H
    LD E,L
    INC DE
    .if VERSION = VERSION_1
    LD BC,RECORD_SIZE-1
    .else
    LD BC,MICRODRIVE_CHANNEL_SIZE-MicrodriveChannel::HEADER_FLAG-2
    .endif
    LDIR
    RET
.endproc

.if VERSION = VERSION_2

;; Reads the first bytes of the next record, with the motor on. They are for a program that lists a cartridge's files.
;; In: IX = the channel
;; Out: carry = set if they're broken or the name starts with a 0, and then <ClearSector> has been called
;; Errors: BREAK into program
.proc ReadNextDescriptor
    CALL ReadHeader
    CALL ReadDescriptor
    JR NZ,Clear
    LD A,[IX+MicrodriveChannel::RECORD_NAME]
    OR A
    RET NZ
    Clear:
    CALL ClearSector
    SCF
    RET
.endproc

;; Makes a `b` channel of the serial port.
;; Out: DE = the channel
.proc OpenSerialBytes
    LD A,'B'
    LD [Device],A
    CALL MakeSerialChannel
    RET
.endproc
.endif
