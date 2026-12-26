; retrocore: style=strict

;; The start of the computer, and NEW.

;; The statement NEW: starts again, but keeps what is above <LastRamByte>, the user's characters, and the lengths of the
;; editor's sounds.
;; Also: NEW (SPECROM)
.proc New
    DI
    LD A,$FF
    LD DE,[LastRamByte]
    EXX
    LD BC,[LastPhysicalByte]
    LD DE,[RaspLength]
    LD HL,[UserGraphics]
    EXX
.endproc

;; Finds the end of the RAM, and sets everything up.
;; In: A = 0 for a start, or $FF for NEW; DE = the last address to look at; for NEW, BC' = <LastPhysicalByte>, DE' =
;; <RaspLength> and what follows it, HL' = <UserGraphics>
;; Also: START_NEW (SPECROM)
.proc StartOrNew
    LD B,A
    LD A,WHITE
    OUT [UlaPort],A
    LD A,$3F                            ; the ULA reads at I and R: no RAM of its own there
    LD I,A
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    ;; Also: RAM_CHECK (SPECROM)
    CheckRam:
    LD H,D
    LD L,E

    ; All of the RAM gets 2s, down to $4000. Then each byte counts down to 0, up to one that doesn't.
    ;; Also: RAM_FILL (SPECROM)
    Fill:
    LD [HL],2
    DEC HL
    CP H                                ; $3F
    JR NZ,Fill
    ;; Also: RAM_READ (SPECROM)
    Test:
    AND A
    SBC HL,DE
    ADD HL,DE
    INC HL
    JR NC,TestDone
    DEC [HL]
    JR Z,TestDone
    DEC [HL]
    JR Z,Test
    ;; Also: RAM_DONE (SPECROM)
    TestDone:
    DEC HL                              ; HL = the last byte that works
    EXX
    LD [LastPhysicalByte],BC            ; for NEW
    LD [RaspLength],DE
    LD [UserGraphics],HL
    EXX
    INC B
    JR Z,SetUp

    ; A start: the user's characters are A to U of the font, at the end of the RAM.
    LD [LastPhysicalByte],HL
    LD DE,Font+('V'-' ')*8-1
    LD BC,21*8
    EX DE,HL
    LDDR
    EX DE,HL
    INC HL
    LD [UserGraphics],HL
    DEC HL
    LD BC,64                            ; the sounds' lengths: 64 for an error, none for a key
    LD [RaspLength],BC
    ;; Also: RAM_SET (SPECROM)
    SetUp:
    LD [LastRamByte],HL
    LD HL,Font-' '*8
    LD [FontBase],HL
    LD HL,[LastRamByte]
    LD [HL],GOSUB_END
    DEC HL
    LD SP,HL
    DEC HL
    DEC HL
    LD [ErrorStack],HL
    IM 1
    LD IY,ErrorNumber
    EI
    LD HL,ChannelData
    LD [ChannelsStart],HL
    LD DE,InitialChannels
    LD BC,InitialStreams-InitialChannels-2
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
    LD HL,5<<8|35                       ; 0.7 seconds, then ten characters a second
    LD [RepeatDelay],HL
    DEC [IY+KeySlots-ErrorNumber]       ; $FF: no key
    DEC [IY+KeySlots+4-ErrorNumber]
    LD HL,InitialStreams
    LD DE,Streams
    LD BC,14
    LDIR
    SET TO_PRINTER,[IY+Flags-ErrorNumber] ; so that the next call sets its place
    CALL ClearPrinterBuffer
    LD [IY+LowerLines-ErrorNumber],2
    CALL ClearScreen
    XOR A
    LD DE,CopyrightMessage
    CALL PrintMessage
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    JR MainLoop::WithoutListing
.endproc
