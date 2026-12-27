; retrocore: style=strict

;; What the computer's start calls: the variables of the MSX2, the devices that are there, and the screen as the clock
;; chip's memory keeps it.

.if MODEL >= MODEL_FSA1WX
;; The notice of the BIOS's maker, which nothing shows.
Copyright:
    .byte "Copyright 1988 by ASCII corporation", 0
.endif

;; Sets up what an MSX2 has more than an MSX, at the computer's start: <Extension::Header> has its address.
.proc Initialize
    LD HL,VdpDefaults                   ; registers 0 to 7, and then 8 to 23
    LD DE,VdpRegister0
    LD BC,8
    LDIR
    LD DE,VdpRegister8
    .if MODEL < MODEL_FSA1WX
    LD BC,16
    .else
    LD C,16
    LDIR

    ; Registers 25 to 27, and the byte before them for register 24, which has no use.
    LD DE,VdpRegister25 - 1
    LD C,4
    .endif
    LDIR
    XOR A
    LD [DisplayPage],A
    LD [ActivePage],A
    CALL GetOwnSlot
    LD [ExtensionSlot],A

    ; BASIC looks the memory disk's errors up in <FindMemoryDiskError>.
    LD H,A
    LD L,$F7                            ; an RST $30, with the slot and the address after it
    LD [HookShowError],HL
    LD HL,FindMemoryDiskError
    LD [HookShowError+2],HL
    LD A,[ExpandedSlots]
    LD [MainSlot],A

    .if MODEL >= MODEL_FSA1WX
    ; Letters typed don't become kana yet, and 128K of video RAM is there.
    LD HL,ScreenFlags
    RES 1,[HL]
    SET 2,[HL]

    ; Make the hook of the extended BIOS and the two after it empty, unless a cartridge has used it already.
    LD A,[HooksReady]
    BIT 0,A
    JR NZ,HooksDone
    OR 1
    LD [HooksReady],A
    LD HL,HookExtended
    LD DE,HookExtended + 1
    LD BC,14
    LD [HL],OPCODE_RET
    LDIR
    HooksDone:
    .endif

    .if MODEL < MODEL_FSA1ST
    ; The light pen's distance from the screen's corner.
    LD A,$2C
    LD [LightPenX+1],A
    LD A,$26
    LD [LightPenY+1],A
    .endif

    LD A,$D3                            ; the television's picture and both sounds
    OUT [PictureOut],A
    .if MODEL < MODEL_FSA1WX
    CALL SetPictureOut
    .else
    LD [PictureControl],A
    .endif

    ; Look for a device of each kind in a cartridge, with the built-in one off. C gets a 0 bit for each that is there,
    ; which keeps the built-in one off. The first is the character ROM for kanji: what it has for character $80 is
    ; known.
    XOR A
    .if MODEL < MODEL_FSA1WX
    LD C,$FF
    OUT [KanjiColumn],A
    .else
    OUT [DeviceEnable],A
    LD C,$FF
    OUT [KanjiColumn],A
    .endif
    LD A,2
    OUT [KanjiRow],A
    LD HL,KanjiSample
    LD B,8
    NextKanjiByte:
    IN A,[KanjiRow]
    CP [HL]
    .if MODEL < MODEL_FSA1WX
    JR NZ,CheckAudio
    .else
    JR NZ,FirstKanjiDone
    .endif
    INC HL
    DJNZ NextKanjiByte
    RES 0,C

    .if MODEL >= MODEL_FSA1WX
    ; The rarer kanji have a ROM of their own.
    FirstKanjiDone:
    CALL CheckSecondKanji
    JR NZ,CheckAudio
    RES 1,C
    .endif

    ; MSX-AUDIO.
    CheckAudio:
    IN A,[AudioStatus]
    CP $FF
    JR Z,CheckPicture
    RES 2,C

    ; The control of the picture and the sound.
    CheckPicture:
    IN A,[PictureOut]
    AND $77
    CP $77
    JR Z,CheckMsxInterface
    RES 3,C

    ; The MSX interface.
    CheckMsxInterface:
    IN A,[MsxInterface]
    CP $FF
    JR Z,CheckSerial
    RES 4,C

    ; The serial interface: reset its 8251, and look at its status.
    CheckSerial:
    XOR A
    OUT [SerialControl],A
    PUSH AF
    POP AF
    OUT [SerialControl],A
    PUSH AF
    POP AF
    OUT [SerialControl],A
    PUSH AF
    POP AF
    LD A,$40                            ; the command for a reset
    OUT [SerialControl],A
    EX [SP],HL
    EX [SP],HL
    IN A,[SerialControl]
    AND $3F
    CP 5                                ; it is ready to send, and has nothing to send
    JR NZ,CheckLightPen
    RES 5,C

    ; The light pen.
    CheckLightPen:
    IN A,[LightPenControl]
    CP $FF

    JR Z,DevicesDone
    RES 6,C
    DevicesDone:
    LD A,C
    OUT [DeviceEnable],A

    .if MODEL >= MODEL_FSA1WX
    ; Note in <ScreenFlags> if the rarer kanji are there.
    CALL CheckSecondKanji
    JR NZ,KanjiNoted
    LD HL,ScreenFlags
    SET 6,[HL]
    KanjiNoted:
    .endif

    ; See if the clock chip's memory still has the settings: its first number is 10.
    CALL SelectSettingsBlock
    LD B,0
    CALL ReadNextClock
    CP CLOCK_SETTINGS_VALID
    JR Z,CheckSettings
    SetDefaults:
    CALL SetClockDefaults

    ; The width is 1 to 80, or to 32 on screen 1.
    CheckSettings:
    CALL SelectSettingsBlock
    LD B,3                              ; the screen's mode
    CALL ReadNextClock
    AND 1
    PUSH AF
    CALL ReadNextClockByte
    POP BC
    CP 80 + 1
    JP NC,SetDefaults
    OR A
    JP Z,SetDefaults
    DEC B
    JR NZ,SetAdjust
    CP 32 + 1
    JP NC,SetDefaults

    ; Move the picture as `SET ADJUST` did, and show the logo.
    SetAdjust:
    CALL SelectSettingsBlock
    LD B,1
    CALL ReadNextClock
    LD D,A
    CALL ReadNextClock
    LD E,A
    CALL AdjustPicture

    .if MODEL < MODEL_FSA1WX
    CALL ShowLogo

    ; Wait about two seconds and a half, and clear the first 16K of video RAM.
    LD B,2
    LD HL,0
    Wait:
    DEC HL
    LD A,L
    OR H
    JR NZ,Wait
    DJNZ Wait
    .else
    ; A reset, which leaves bit 7 of the port for that set, shows no logo and leaves the slots' memory alone.
    CALL ReadResetStatus
    RLCA
    JR C,LogoDone
    CALL CountMapperSegments
    PUSH HL
    CALL ClearCartridgeMarks
    POP HL
    CALL ShowLogo
    LogoDone:
    .if MODEL >= MODEL_FSA1ST
    ; Copy ROMs to RAM, for the R800.
    CALL CopyRomsToRam
    .endif

    ; Note that the computer has started, and clear the first 16K of video RAM.
    LD A,$80
    CALL WriteResetStatus
    .endif
    CALL ScreenOff
    XOR A
    .if MODEL >= MODEL_FSA1WX
    LD L,A
    LD H,A
    .endif
    LD BC,$4000
    CALL FillVram
    .if MODEL < MODEL_FSA1ST
    CALL StartScreen1
    JP InitializePalette
    .else
    CALL InitializePalette
    JP StartScreen1
    .endif
.endproc

;; Writes <ClockDefaults> to the clock chip's memory, and sets the clock up.
;;
;; The clock's block 0 is chosen when it returns.
.proc SetClockDefaults
    ; Blocks 2 and 3, with the clock stopped.
    LD HL,ClockDefaults
    LD C,2
    NextBlock:
    LD B,$0D
    LD A,4
    SUB C
    CALL WriteNextClock
    LD B,$0D
    NextRegister:
    LD A,$0D
    SUB B
    OUT [ClockSelect],A
    LD A,[HL]
    INC HL

    ; $FF stands for 0 in all the registers left in the block.
    CP $FF
    JR NZ,Write
    DEC HL
    XOR A
    Write:
    OUT [ClockData],A
    DJNZ NextRegister
    DEC C
    JR NZ,NextBlock

    ; Run the clock again, with nothing under test, its alarm's registers cleared and its pulses off. Hours go to 23.
    LD B,CLOCK_MODE
    LD A,CLOCK_RUNS
    CALL WriteNextClock
    XOR A                               ; <CLOCK_TEST>
    CALL WriteNextClock
    LD A,%1101
    CALL WriteNextClock
    LD A,1
    CALL SelectSettingsBlock::SelectBlock
    LD B,CLOCK_24_HOURS
    LD A,1
    JP WriteNextClock
.endproc

;; Shows BASIC's title, on the screen that the clock chip's memory asks for, with the function keys if it has them on.
.proc ShowTitle
    SCF
    CALL StartScreen::WithKeys

    ; The title is in two texts, the version last.
    LD HL,Basic::BasicMessage
    CALL PrintText
    LD HL,Basic::VersionMessage
    JP PrintText
.if MODEL >= MODEL_FSA1WX
.endproc

;; Looks for the character ROM of the rarer kanji, by the sum of one character's first 8 bytes.
;; Out: zero = set if it's there
;; Keeps: BC, DE, HL
.proc CheckSecondKanji
    PUSH BC
    LD A,$3E
    OUT [KanjiColumn2],A
    LD A,$35
    OUT [KanjiRow2],A
    LD BC,8 << 8                        ; 8 bytes, with the sum from 0 on
    AddByte:
    IN A,[KanjiRow2]
    ADD A,C
    LD C,A
    DJNZ AddByte
    CP $95
    POP BC
    RET
.endif
.endproc

;; Sets the screen up as the clock chip's memory has it: the mode, the width and the colors; and the keys' click, the
;; cassette's speed and the printer's kind. The function keys stay off.
;; Entry: WithKeys = with the function keys as the memory has them, for <ShowTitle>, which sets the carry
.proc StartScreen
    XOR A
    WithKeys:
    PUSH AF

    ; The mode is in bit 0, and interlacing in bit 1, which goes to the video chip's register 9.
    CALL SelectSettingsBlock
    LD B,3
    CALL ReadNextClock
    LD C,A
    AND 1
    POP DE
    PUSH AF
    PUSH DE
    PUSH BC
    LD A,C
    RLCA
    RLCA
    AND 8
    LD C,A
    LD A,[VdpRegister8+1]
    AND $F7
    OR C
    LD B,A
    LD C,9
    CALL WriteVdp
    POP BC
    CALL ReadNextClockByte
    LD E,A
    POP AF
    PUSH DE
    PUSH AF
    CALL ReadNextClock
    LD [ForegroundColor],A
    LD [DrawColor],A
    CALL ReadNextClock
    LD [BackgroundColor],A
    CALL ReadNextClock
    LD [BorderColor],A
    CALL ReadNextClock

    ; The switches: the function keys, the click, the printer without graphic characters, and the faster cassette.
    LD C,A
    RRC C
    SBC A,A
    LD B,A
    POP AF
    JR NC,StoreKeys
    LD A,B
    StoreKeys:
    LD [FunctionKeysShown],A
    RRC C
    SBC A,A
    LD [KeyClickEnabled],A
    BIT 1,C
    PUSH BC
    LD BC,5
    LD HL,Baud1200
    JR Z,CopySpeed
    LD HL,Baud2400
    CopySpeed:
    LD DE,CassetteZero
    LDIR
    POP BC
    RRC C
    SBC A,A
    LD [PlainPrinter],A

    ; The mode, with the first palette, and the width.
    POP DE
    POP AF
    LD [TextMode],A
    LD [ScreenMode],A
    PUSH DE
    CALL ChangeScreenMode
    POP DE
    JP SetWidth
    .if MODEL < MODEL_FSA1WX
    .byte 10, 0, 0, 1, 13, 1, 15, 4, 7, 3, $FF    ; unused: settings of the clock's memory, in an older form
    .elseif MODEL >= MODEL_FSA1ST
    .byte $C9                           ; a RET that nothing reaches
    .endif
.endproc

.if MODEL >= MODEL_FSA1WX
;; The registers 0 to 12 of the clock's block 2 for a clock whose contents aren't valid. $FF makes all of block 3 zero.
ClockDefaults:
    .byte $0A, $00, $00, $01, $0D, $01, $0F, $04
    .byte $07, $03, $FF
.endif

;; What a character ROM for kanji has in the 8 bytes from $1000 on, by which <Initialize> knows it.
KanjiSample:
    .byte %00000000, %01000000, %00100000, %00010000, %00001000, %00000100, %00000010, %00000001

;; Finds the slot in page 0, this ROM's.
;; Out: A = the slot, as <ReadSlot> takes it, with bit 7 set if slot 0 is expanded
;; Keeps: BC, HL
.proc GetOwnSlot
    PUSH BC
    PUSH HL
    IN A,[SlotSelect]
    AND 3
    LD C,A
    LD B,0
    LD HL,ExpandedSlots
    ADD HL,BC
    OR [HL]
    LD C,A
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    AND 3
    RLCA
    RLCA
    OR C
    POP HL
    POP BC
    RET
.endproc
