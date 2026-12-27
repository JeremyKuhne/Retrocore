; retrocore: style=strict

;; The BIOS's entries for the console, the printer, the punch, the reader and the disk, and the devices behind them: the
;; keyboard and screen, the printer, and a serial interface.

.scope Console continued

;; Starts CP/M again: loads the command processor and the <BDOS>. It doesn't return.
.proc WarmStart
    CALL Bios::FirmwareJump
    .word Bios::LoadCpm
.endproc

;; Reads a character from the console.
;; Out: A = the character
.proc ReadConsole
    LD HL,ConsoleInputDevices
    JR UseDevice
.endproc

;; Writes a character to the console.
;; In: C = the character
.proc WriteConsole
    LD HL,ConsoleOutputDevices
    JR UseDevice
.endproc

;; Tells if the printer can take a character.
;; Out: A = $FF if it can, or 0
.proc PrinterReady
    LD HL,PrinterReadyDevices
    JR UseDevice
.endproc

;; Writes a character to the printer.
;; In: C = the character
.proc WritePrinter
    LD HL,PrinterDevices
    JR UseDevice
.endproc

;; Writes a character to the punch.
;; In: C = the character
.proc WritePunch
    LD HL,PunchDevices
    JR UseDevice
.endproc

;; Reads a character from the reader.
;; Out: A = the character
.proc ReadReader
    LD HL,ReaderDevices
    JR UseDevice
.endproc

;; Tells if the console has a character.
;; Out: A = $FF if it has, or 0
.proc ConsoleReady
    LD HL,ConsoleReadyDevices
    ; Falls into UseDevice.
.endproc

;; Runs a device's routine with the firmware's registers, and returns to the caller.
;; In: HL = the table for <GoToDevice>; C = the character to write
;; Out: A = what the device gives
.proc UseDevice
    CALL Bios::FirmwareJump
    .word GoToDevice
.endproc

;; Moves to track 0, and writes a changed sector.
;; Out: HL = <Extended::ReadSector>, so a program can find the extended jumps
.proc GoHome
    CALL Bios::CallFirmware
    .word Disk::GoHome
    LD HL,Extended::ReadSector
    RET
.endproc

;; Selects a drive.
;; In: C = the drive, 0 or 1; E = bit 0 is set if it was selected before
;; Out: HL = its <DriveHeader>, or 0 if there is no such drive or its disk can't be read
.proc SelectDrive
    CALL Bios::FirmwareJump
    .word Disk::SelectDrive
.endproc

;; Reads the record that was chosen.
;; Out: A = 0 if it was read
.proc ReadRecord
    CALL Bios::FirmwareJump
    .word Disk::ReadRecord
.endproc

;; Writes the record that was chosen.
;; In: C = the <RecordKind>, or 0
;; Out: A = 0 if it was written
.proc WriteRecord
    CALL Bios::FirmwareJump
    .word Disk::WriteRecord
.endproc

;; Gives characters that are read as if they were typed.
;; In: HL = the address of their count, up to 128, with the characters after it; A = 0 to forget them when a key is
;;   pressed, or $FF to keep them
.proc SetCommand
    LD [KeepsCommand],A
    LD BC,1+128
    LD DE,CommandCount
    LDIR
    LD HL,Command
    LD [CommandNext],HL
    RET
.endproc

;; Tells if a key was pressed. When it has been asked often without printing anything, the cursor is switched on.
;; Out: A = $FF for a key, or 0; carry = set for a key
.proc KeyReady
    LD HL,CursorDelay
    LD A,[HL]
    OR A
    JR Z,Test
    DEC [HL]
    CALL Z,Text::TurnCursorOn
    Test:
    CALL Keyboard::ReadCharacter
    CALL C,Keyboard::ReturnCharacter
    SBC A,A
    RET
.endproc

;; Reads a character from the keyboard, or from <Command>.
;; Out: A = the character
.proc ReadKey
    LD HL,CommandCount
    LD A,[HL]
    OR A
    JR Z,Wait
    CALL Keyboard::ReadCharacter
    JR NC,Command
    LD HL,KeepsCommand
    INC [HL]
    DEC [HL]
    RET NZ
    LD HL,CommandCount
    LD [HL],0
    RET
    Command:
    DEC [HL]
    LD HL,[CommandNext]
    LD A,[HL]
    INC HL
    LD [CommandNext],HL
    RET
    Wait:
    LD HL,CursorDelay
    LD A,[HL]
    OR A
    CALL NZ,Text::TurnCursorOn
    LD [HL],0
    JP Keyboard::WaitCharacter
.endproc

;; A device that has only the end of a file.
;; Out: A = CTRL-Z
.proc ReadEndOfFile
    LD A,Ascii::SUB
    RET
.endproc

;; Tells that a device is ready, for those that always are.
;; Out: A = $FF
;; Changes: nothing else
.proc IsAlwaysReady
    LD A,$FF
    ; Falls into Ignore.
.endproc

;; Writes to a device that does nothing.
.proc Ignore
    RET
.endproc

;; Writes a character to the screen, or obeys a control code.
;; In: C = the character
.proc WriteScreen
    LD HL,CursorDelay
    LD A,[HL]
    OR A
    CALL Z,Text::TurnCursorOff
    LD [HL],$FF
    LD A,C
    CALL Text::Output
    CP ' '
    RET NC

    ; After a control code the cursor may be outside the window. Drawing it rolls the window.
    CALL Text::GetCursor
    CALL Text::ValidateCursor
    RET C                               ; the window wouldn't roll
    CALL Text::PlaceCursor
    JP Text::RemoveCursor
.endproc

;; Tells if the printer port's printer can take a character.
;; Out: A = $FF if it can, or 0
.proc CentronicsReady
    CALL Machine::TestPrinterBusy
    CCF
    SBC A,A
    RET
.endproc

;; Sends a character to the printer at the printer port, and waits until it takes it.
;; In: C = the character
.proc WriteCentronics
    LD A,C
    CALL Machine::PrintCharacter
    RET C
    CALL PollBreak
    JR WriteCentronics
.endproc

;; Sets up the two channels of the serial interface and its timers.
;; In: HL = the bytes for the chip's registers 4, 5 and 3 of channel A, the same for channel B, and the three timers'
;;   counts, 2 bytes each: channel A's for sending and for receiving, and channel B's
.proc SetupSerial
    DI
    LD BC,Port::SERIAL_A
    LD DE,TransmitterA
    CALL SetChannel

    ; The other channel.
    INC BC
    INC BC
    INC DE
    CALL SetChannel
    LD A,$36                            ; timer 0: a square wave, both bytes of the count
    LD E,<Port::TIMER_LOW
    CALL SetTimer
    LD A,$76                            ; timer 1
    INC E
    CALL SetTimer
    LD A,$B6                            ; timer 2
    INC E
    CALL SetTimer
    EI
    RET
.endproc

;; Sets a timer of the serial interface.
;; In: HL = the address of the count; A = the timer's control word; E = the low byte of its port
;; Out: HL = the byte after the count
;; Changes: A, F, BC, HL
.proc SetTimer
    LD BC,Port::TIMER_CONTROL
    OUT [C],A
    LD C,E
    LD A,[HL]
    INC HL
    OUT [C],A
    LD A,[HL]
    INC HL
    OUT [C],A
    RET
.endproc

;; Sets up a channel of the serial chip.
;; In: HL = the bytes for registers 4, 5 and 3; BC = the control register; DE = where register 5 is noted
;; Out: HL = the byte after them
;; Changes: A, F, HL
.proc SetChannel
    LD A,$18                            ; the command that resets the channel
    OUT [C],A
    LD A,4                              ; register 4: the mode
    OUT [C],A
    LD A,[HL]
    INC HL
    OUT [C],A
    LD A,5                              ; register 5: sending
    OUT [C],A
    LD A,[HL]
    LD [DE],A
    INC HL
    OUT [C],A
    LD A,3                              ; register 3: receiving
    OUT [C],A
    LD A,[HL]
    INC HL
    OUT [C],A
    RET
.endproc

;; Tells if serial channel A has a character. If it has none, the other side may send for a moment.
;; Out: A = $FF for a character, or 0
.proc Input0Ready
    LD BC,Port::SERIAL_A
    LD HL,TransmitterA
    JR Input1Ready::Test
.endproc

;; Does the same as <Input0Ready> for channel B.
;; Out: A = $FF for a character, or 0
.proc Input1Ready
    LD BC,Port::SERIAL_B
    LD HL,TransmitterB
    Test:
    IN A,[C]
    RRCA                                ; carry = a character is there
    SBC A,A
    RET C
    CALL SetReady
    IN A,[C]
    RRCA
    SBC A,A
    JR SetNotReady
.endproc

;; Reads a character from serial channel A. CTRL-C on the keyboard ends the wait and starts CP/M again.
;; Out: A = the character, or CTRL-Z if this was typed on the keyboard while it waited
.proc ReadInput0
    LD BC,Port::SERIAL_A
    LD HL,TransmitterA
    JR ReadInput1::Read
.endproc

;; Does the same as <ReadInput0> for channel B.
;; Out: A = the character, or CTRL-Z
.proc ReadInput1
    LD BC,Port::SERIAL_B
    LD HL,TransmitterB
    Read:
    IN A,[C]
    RRCA
    JR C,Get
    CALL SetReady
    Wait:
    CALL PollKeyboard
    CP Ascii::SUB
    JR Z,SetNotReady
    IN A,[C]
    RRCA
    JR NC,Wait
    CALL SetNotReady
    Get:
    DEC BC                              ; the data register
    IN A,[C]
    RET
.endproc

;; Tells the other side not to send, with the line DTR.
;; In: BC = the channel's control register; HL = where its register 5 is noted
;; Changes: E
;; Keeps: A, F, HL
.proc SetNotReady
    LD E,0
    JR SetReady::Set
.endproc

;; Tells the other side to send, with the line DTR.
;; In: BC = the channel's control register; HL = where its register 5 is noted
;; Changes: E
;; Keeps: A, F, HL
.proc SetReady
    LD E,$80
    Set:
    DI
    PUSH AF
    LD A,5
    OUT [C],A
    LD A,[HL]
    AND $7F
    OR E
    OUT [C],A
    POP AF
    EI
    RET
.endproc

;; Tells if serial channel A can take a character.
;; Out: A = $FF if it can, or 0
.proc Output0Ready
    LD BC,Port::SERIAL_A
    JR ChannelReady
.endproc

;; Tells if serial channel B can take a character.
;; Out: A = $FF if it can, or 0
.proc Output1Ready
    LD BC,Port::SERIAL_B
    ; Falls into ChannelReady.
.endproc

;; Tells if a serial channel can take a character.
;; In: BC = its control register
;; Out: A = $FF if it can, or 0; carry = set if it can
.proc ChannelReady
    IN A,[C]
    AND 4                               ; the transmitter's buffer is empty
    RET Z
    SCF
    SBC A,A
    RET
.endproc

;; Sends a character to serial channel A. CTRL-C on the keyboard ends the wait and starts CP/M again.
;; In: C = the character
.proc WriteOutput0
    LD A,C
    LD BC,Port::SERIAL_A
    JR WriteOutput1::Write
.endproc

;; Does the same as <WriteOutput0> for channel B.
;; In: C = the character
.proc WriteOutput1
    LD A,C
    LD BC,Port::SERIAL_B
    Write:
    PUSH AF
    Wait:
    CALL PollBreak
    CALL ChannelReady
    JR NC,Wait
    POP AF
    DEC BC                              ; the data register
    OUT [C],A
    RET
.endproc

;; Tells if the reader has a character. The console asks this for BAT:.
;; Out: A = $FF if it has, or 0
.proc ReaderReady
    LD HL,ReaderReadyDevices
    JR GoToDevice
.endproc

;; Reads a character from the reader, for the console BAT:.
;; Out: A = the character
.proc ReadReaderDevice
    LD HL,ReaderDevices
    JR GoToDevice
.endproc

;; Writes a character to the printer, for the console BAT:.
;; In: C = the character
.proc WritePrinterDevice
    LD HL,PrinterDevices
    ; Falls into GoToDevice.
.endproc

;; Goes to the routine of the device that the I/O byte gives a logical device.
;; In: HL = a table: how often the I/O byte is rotated to the left for the device's 2 bits, and four routines
;; Out: DE, HL = changed for the routine
.proc GoToDevice
    LD B,[HL]
    INC HL
    LD A,[IO_BYTE]
    Rotate:
    RLCA
    DJNZ Rotate
    AND %110
    LD D,0
    LD E,A
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JP [HL]
.endproc

;; The console's status, for <GoToDevice>: TTY:, CRT:, BAT: and UC1:.
ConsoleReadyDevices:
    .byte 1
    .word Extended::Input0Ready, KeyReady, ReaderReady, Extended::Input1Ready

;; The console's input.
ConsoleInputDevices:
    .byte 1
    .word Extended::ReadInput0, ReadKey, ReadReaderDevice, Extended::ReadInput1

;; The console's output.
ConsoleOutputDevices:
    .byte 1
    .word Extended::WriteOutput0, WriteScreen, WritePrinterDevice, Extended::WriteOutput1

;; The printer's status: TTY:, CRT:, LPT: and UL1:.
PrinterReadyDevices:
    .byte 3
    .word Extended::Output0Ready, IsAlwaysReady, CentronicsReady, Extended::Output1Ready

;; The printer's output.
PrinterDevices:
    .byte 3
    .word Extended::WriteOutput0, WriteScreen, WriteCentronics, Extended::WriteOutput1

;; The punch's output: TTY:, PTP:, UP1: and UP2:.
PunchDevices:
    .byte 5
    .word Extended::WriteOutput0, Ignore, Extended::WriteOutput1, WriteScreen

;; The reader's status: TTY:, PTR:, UR1: and UR2:.
ReaderReadyDevices:
    .byte 7
    .word Extended::Input0Ready, IsAlwaysReady, Extended::Input1Ready, KeyReady

;; The reader's input.
ReaderDevices:
    .byte 7
    .word Extended::ReadInput0, ReadEndOfFile, Extended::ReadInput1, ReadKey

;; Looks for keys while a serial channel is waited for. CTRL-S waits for another key, and CTRL-C starts CP/M again.
;; Out: A = the character that was typed, or 0
;; Keeps: BC, HL
.proc PollKeyboard
    CALL PollBreak
    CP Ascii::DC3
    RET NZ
    PUSH HL
    PUSH BC
    CALL ReadKey
    POP BC
    POP HL
    RET
.endproc

;; Reads a character if there is one. CTRL-C starts CP/M again.
;; Out: A = the character, or 0
;; Keeps: BC, DE, HL
.proc PollBreak
    PUSH HL
    PUSH DE
    PUSH BC
    CALL KeyReady
    OR A
    JR Z,Done
    CALL ReadKey
    CP Ascii::ETX
    JR NZ,Done
    LD A,Message::BREAK
    CALL Messages::Show
    JP Bios::LoadCpm
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

    .byte $FF                           ; not used

.endscope
