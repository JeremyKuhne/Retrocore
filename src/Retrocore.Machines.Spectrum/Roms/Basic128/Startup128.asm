; retrocore: style=strict

;; The start of the 128 and the +2, and their NEW, with the table of this ROM's entries for the other ROM.

;; Tests the RAM, and sets up everything there.
.proc Start
    ; Each of the eight pages, from 7 down to 0, comes to $C000 and is cleared. Only its first byte is tested.
    LD B,8
    NextPage:
    LD A,B
    EXX
    DEC A
    LD BC,BankPort
    Test:
    OUT [C],A                           ; its page
    LD HL,PAGED_MEMORY
    LD DE,PAGED_MEMORY+1
    LD BC,PAGE_SIZE-1
    LD A,$FF
    LD [HL],A
    CP [HL]
    JR NZ,RamError
    XOR A
    LD [HL],A
    CP [HL]
    JR NZ,RamError
    LDIR
    EXX
    DJNZ NextPage
    LD [KeypadState],A                  ; not started
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    LD B,E
    LD A,$FF                            ; all lines at 1
    OUT [C],A
    JR StartSound
.endproc

    .byte 0                             ; not used

;; The way into this ROM for the other one. Its BASIC uses those that end a report or a statement, and the next. The
;; others are for machine code, or not used.
EditorEntries:
    JP CheckSyntax                      ; checks the edited line's syntax
    JP RunLine                          ; runs it
    JP CopyToPage7                      ; copies from the memory to page 7
    JP CopyFromPage7                    ; copies back
    JP EndWithoutError                  ; ends with the report OK
    JP Report::EndReport                ; ends a report
    JP StatementDone::EndStatement      ; ends a statement
    JP EndOfStatement::NextOne          ; goes on to the next one
    JP ScanKeypadStale                  ; was to scan the keypad
    JP PlayChannels                     ; plays music
    JP SendMidiByte                     ; sends a byte to a MIDI device
    JP ReadSerial                       ; reads the RS232 port
    JP PrintSerial                      ; sends a character or a word through it
    JP SendSerialByte                   ; sends a byte through it
    JP PrintScreen                      ; prints the screen

;; Was to scan the keypad: it calls <Basic48::GetKeypadCharacterMore> in the other ROM, where another routine may have
;; been. It isn't used.
.proc ScanKeypadStale
    CallBasic Basic48::GetKeypadCharacterMore
    RET
.endproc

;; Shows that the RAM has a fault, by the border's color, and stops.
;; In: B' = the page and 1
.proc RamError
    EXX
    LD A,B
    OUT [UlaPort],A
    Stop:
    JR Stop
.endproc

;; Goes on with the start: turns the sound chip off, and copies the routines to $5B00.
;; In: C = the low byte of the sound chip's ports; D = the high byte of <SoundRegisterPort>; E = that of
;; <SoundDataPort>
.proc StartSound
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    LD A,$FF                            ; no tones, no noise, and the port puts out
    OUT [C],A
    LD DE,SwapRom
    LD HL,SwapRomCode
    LD BC,GoToErrorRoutine - SwapRomCode
    LDIR
    LD A,$CF                            ; the code of `RST $08`
    LD [ErrorRestart],A
    LD SP,EditorStack

    ; The RAM disk is empty: its first entry starts at the first of its pages.
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD IX,FIRST_DISK_ENTRY
    LD [NextDiskEntry],IX
    LD [IX+DiskEntry::START],<PAGED_MEMORY
    LD [IX+DiskEntry::START+1],>PAGED_MEMORY
    LD [IX+DiskEntry::START+2],0        ; the first page
    LD HL,DISK_SIZE & $FFFF
    LD A,DISK_SIZE>>16
    LD [DiskSpace],HL
    LD [DiskSpace+2],A
    LD A,DISK_NONE
    CALL SelectDiskPage

    ; The user's characters are A to U of the font, at the end of the RAM.
    LD HL,TOP_OF_MEMORY
    LD [LastPhysicalByte],HL
    LD DE,BASIC_FONT+('V'-' ')*8-1
    LD BC,21*8
    EX DE,HL
    CallBasic Basic48::MakeRoomMove
    EX DE,HL
    INC HL
    LD [UserGraphics],HL
    DEC HL
    LD BC,64                            ; the sounds' lengths: 64 for an error, none for a key
    LD [RaspLength],BC
    LD [LastRamByte],HL
    ;; NEW starts here. The RAM disk stays, and what is above <LastRamByte>.
    KeepingRamDisk:
    LD HL,BASIC_FONT-' '*8
    LD [FontBase],HL
    LD HL,[LastRamByte]
    INC HL
    LD SP,HL
    IM 1
    LD IY,ErrorNumber
    SET IN_128_BASIC,[IY+Flags-ErrorNumber]
    EI
    LD HL,11                            ; 9600 baud
    LD [BitTime],HL
    XOR A
    LD [SecondByte],A
    LD [PrintPosition],A
    LD [OperandsLeft],A
    LD HL,ScreenRows-$16
    LD [OldRows],HL                     ; meant for the editor's page, but page 0 is there
    LD A,80
    LD [PrintWidth],A
    LD HL,10
    LD [FirstNewNumber],HL
    LD [NewNumberStep],HL

    ; The channels, the program, and the areas after it.
    LD HL,ChannelData
    LD [ChannelsStart],HL
    LD DE,InitialChannels128
    LD BC,InitialStreams128 - InitialChannels128
    EX DE,HL
    LDIR
    EX DE,HL
    DEC HL
    LD [DataPointer],HL                 ; the byte before the program
    INC HL
    LD [ProgramStart],HL
    LD [VariablesStart],HL
    LD [HL],VARIABLES_END               ; no program, and no variables
    INC HL
    LD [EditLine],HL
    LD [HL],Control::ENTER              ; an empty line
    INC HL
    LD [HL],VARIABLES_END
    INC HL
    LD [WorkspaceStart],HL
    LD [CalculatorStack],HL
    LD [CalculatorTop],HL
    LD A,WHITE*8                        ; black on white
    LD [PermanentColors],A
    LD [TemporaryColors],A
    LD [BorderColor],A
    XOR A
    LD [OtherPrintFlags],A              ; also meant for the editor's page
    LD A,WHITE
    OUT [UlaPort],A
    LD HL,5<<8|35                       ; 0.7 seconds, then ten characters a second
    LD [RepeatDelay],HL
    DEC [IY+KeySlots-ErrorNumber]       ; $FF: no key
    DEC [IY+KeySlots+4-ErrorNumber]
    LD HL,InitialStreams128
    LD DE,Streams
    LD BC,14
    LDIR
    RES TO_PRINTER,[IY+Flags-ErrorNumber]
    LD [IY],$FF
    LD [IY+LowerLines-ErrorNumber],2
    CallBasic Basic48::ClearScreen
    CallBasic Basic48::ShowTestPicture
    LD DE,CopyrightText
    CALL PrintText
    LD [IY+LowerLines-ErrorNumber],2
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]

    ; The editor starts with its menu.
    LD HL,EditorStack
    LD [OtherStack],HL
    CALL UseEditorStack
    LD A,WHITE*8
    LD [OtherTemporaryColors],A
    LD [OtherPermanentColors],A
    CALL StartEditor
    CALL UseBasicStack
    JP ShowMainMenu
.endproc
