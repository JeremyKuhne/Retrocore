; retrocore: style=strict

;; The start of the +2A's and +3's editor ROM, with its interrupt and the routines that go from ROM to ROM, some of
;; which are copied to the RAM at $5B00.

;; The interrupt: lets ROM 3 do its work, and then sees to the disk drives' motor.
;;
;; Three returns wait on the stack: <SwapRom> goes to the interrupt's routine in ROM 3, that goes back to <SwapRom>, and
;; that goes to <Restart38::Done>.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc Restart38
    PUSH HL
    LD HL,Done
    PUSH HL
    LD HL,SwapRom
    PUSH HL
    LD HL,$0038                         ; the same place in ROM 3
    PUSH HL
    JP SwapRom
    Done:
    POP HL
    DI
    CALL TimeMotor
    EI
    RET
    .res $0066 - *                      ; not used
.endproc

;; What a non-maskable interrupt does, as in 48 BASIC: goes to <NmiRoutine>, if it isn't 0.
;; In: NmiRoutine = the routine
;; Keeps: BC, DE, IX, IY
.proc RestartNmi
    PUSH AF
    PUSH HL
    LD HL,[NmiRoutine]
    LD A,H
    OR L
    JR Z,Done
    JP [HL]
    Done:
    POP HL
    POP AF
    RETN
.endproc

;; Counts <MotorTimer> down at every second interrupt, and stops the disk drives' motor when it comes to 0.
;;
;; The timer is in page 7, which comes to $C000 for this. <BankSwitch> isn't changed, as interrupts are off. In +3 BASIC
;; the interrupt of ROM 3 has counted already, so the time goes twice as fast while this ROM is in place.
;; Keeps: AF, DE, HL, IX, IY
.proc TimeMotor
    PUSH AF
    PUSH BC
    LD BC,BankPort
    LD A,[BankSwitch]
    OR BANK_PAGE
    OUT [C],A
    LD A,[MotorTimer]
    OR A
    JR Z,Done
    LD A,[FrameCounter]
    BIT 0,A
    JR NZ,Done
    LD A,[MotorTimer]
    DEC A
    LD [MotorTimer],A
    JR NZ,Done
    LD BC,PlusPort
    LD A,[PlusSwitch]
    AND ~MOTOR_ON & $FF
    LD [PlusSwitch],A
    OUT [C],A
    Done:
    LD BC,BankPort
    LD A,[BankSwitch]
    OUT [C],A
    POP BC
    POP AF
    RET
.endproc

;; Goes to a routine of ROM 3, which comes back to <ReturnAddress>.
;; In: HL = its address; the stack has the caller's HL, which the routine gets
.proc CallBasicRoutine
    LD [CallTarget],HL
    LD HL,ReturnFromBasicRom
    EX [SP],HL
    PUSH HL
    LD HL,[CallTarget]
    EX [SP],HL
    JP SwapRom
.endproc

;; <SwapRom>, before it is copied. All up to <GoToErrorRoutine> goes to $5B00.
;;
;; Both bits of the ROM's number change, the low one first. <SwapSyntaxRom> starts at the second.
.proc SwapRomCode
    PUSH AF
    PUSH BC
    LD BC,BankPort
    LD A,[BankSwitch]
    XOR ROM_LOW
    DI
    LD [BankSwitch],A
    OUT [C],A
    LD BC,PlusPort
    LD A,[PlusSwitch]
    XOR ROM_HIGH
    LD [PlusSwitch],A
    OUT [C],A
    EI
    POP BC
    POP AF
    RET
.endproc

;; <ReturnFromBasicRom>, before it is copied.
.proc ReturnFromBasicRomCode
    CALL SwapRom
    PUSH HL
    LD HL,[ReturnAddress]
    EX [SP],HL
    RET
.endproc

;; <ReturnToSyntaxRom>, before it is copied.
.proc ReturnToSyntaxRomCode
    PUSH HL
    LD HL,SwapRom+Back-SwapRomCode      ; this routine's end
    EX [SP],HL
    PUSH AF
    PUSH BC
    JP SwapSyntaxRom
    Back:
    PUSH HL
    LD HL,[ReturnAddress]
    EX [SP],HL
    RET
.endproc

;; <HandleError>, before it is copied.
.proc HandleErrorCode
    DI
    XOR A
    LD BC,PlusPort
    OUT [C],A
    LD [PlusSwitch],A
    SET 4,A                             ; <ROM_LOW>: ROM 1, and page 0
    LD BC,BankPort
    OUT [C],A
    LD [BankSwitch],A
    EI
    JP SyntaxRom::GoToErrorRoutine
.endproc

;; Tests the RAM, and sets up everything there. The factory's test comes here too, for all but the RAM's test.
.proc Start
    ; Each of the eight pages, from 7 down to 0, comes to $C000 and is cleared.
    LD B,8
    NextPage:
    LD A,B
    EXX
    DEC A
    LD BC,BankPort
    OUT [C],A
    LD HL,PAGED_MEMORY
    LD DE,PAGED_MEMORY+1
    LD BC,PAGE_SIZE-1
    LD [HL],0
    LDIR
    EXX
    DJNZ NextPage

    ; An address of each page is tested with every bit, set alone and clear alone.
    XOR A
    LD HL,$DCBA
    LD BC,BankPort
    TestPage:
    LD DE,1<<8|8                        ; D = the bit, and E = how many are left
    OUT [C],A
    EX AF,AF'
    NextBit:
    LD A,D
    LD [HL],A
    LD A,[HL]
    AND D
    JP Z,RamError
    CPL
    LD [HL],A
    LD A,[HL]
    AND D
    JP NZ,RamError
    RLC D
    DEC E
    JR NZ,NextBit
    EX AF,AF'
    INC A
    CP 8
    JR NZ,TestPage

    ; The sound chip's port puts out, with all its lines at 1.
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    LD B,E
    LD A,$FF
    OUT [C],A
    JR StartAgain
.endproc

;; Showed a fault of the RAM on the 128, by its page's number. Nothing comes here; it is <RamError> now.
.proc RamErrorStale
    EXX
    LD A,B
    OUT [UlaPort],A
    Stop:
    JR Stop
.endproc

;; Goes on with the start.
;; In: C = the low byte of the sound chip's ports; D = the high byte of <SoundRegisterPort>; E = that of <SoundDataPort>
.proc StartAgain
    XOR A                               ; the factory's test has `R` in A' instead
    EX AF,AF'
    LD SP,$6000
    ;; <TestStart> comes here for a machine that is set up, and comes back before the screen is cleared.
    ForTest:
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    LD A,$FF                            ; no tones, no noise, and the port puts out
    OUT [C],A
    LD DE,SwapRom
    LD HL,SwapRomCode
    LD BC,Start-SwapRomCode
    LDIR
    LD A,$CF                            ; the code of `RST $08`
    LD [ErrorRestart],A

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
    LD HL,MachineFlags
    RES 7,[HL]
    LD HL,CopyLineFeed
    LD [HL],9                           ; 9/216 of an inch
    LD HL,BASIC_FONT-' '*8
    LD [FontBase],HL
    IM 1
    LD IY,ErrorNumber
    SET IN_128_BASIC,[IY+Flags-ErrorNumber]
    LD HL,MachineFlags
    RES 3,[HL]                          ; the parallel port
    SET 2,[HL]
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
    LD A,$54
    LD [LoadDrive],A
    LD [SaveDrive],A
    LD HL,ChannelData
    LD [ChannelsStart],HL
    LD DE,InitialChannels128
    LD BC,InitialStreams128-InitialChannels128
    EX DE,HL
    LDIR
    EX DE,HL
    DEC HL                              ; the byte before the program
    LD [DataPointer],HL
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
    LD BC,CopyrightText-InitialStreams128
    LDIR
    RES TO_PRINTER,[IY+Flags-ErrorNumber]
    LD [IY],$FF
    LD [IY+LowerLines-ErrorNumber],2
    EX AF,AF'
    CP 'R'
    JP Z,OpenScreen                     ; the factory's test goes on there
    LD HL,[LastRamByte]
    INC HL
    LD SP,HL
    EI
    CallBasic Basic48::ClearScreen
    CALL ShowTestPicture
    LD DE,CopyrightText
    CALL PrintText

    ; The editor starts with its menu.
    LD HL,EditorStack
    LD [OtherStack],HL
    CALL UseEditorStack
    LD A,WHITE*8
    LD [OtherTemporaryColors],A
    LD [OtherPermanentColors],A
    CALL UseBasicStack
    CallSyntax SyntaxRom::StartDrives
    CALL UseEditorStack
    LD [IY+LowerLines-ErrorNumber],2
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL StartEditor
    CALL UseBasicStack
    JP ShowMainMenu
.endproc
