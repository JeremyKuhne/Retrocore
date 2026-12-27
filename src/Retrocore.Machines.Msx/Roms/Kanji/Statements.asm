; retrocore: style=strict

;; THE CALL STATEMENTS, AND THE MODES ($41AB-$4502)
;;
;; `CALL KANJI` and `CALL ANK` are here, with what the driver does in `WIDTH` and `SCREEN`. The statements for strings
;; are in `Kanji/Strings.asm`.

;; Runs a `CALL` statement of the driver. BASIC calls it with the statement's name in <StatementName>.
;; In:    HL = the text after the name
;; Out:   carry = clear if it was one of the driver's, HL = the text after the statement, or as it was if carry is set
.proc StatementHandler
    EI
    PUSH HL
    LD HL,StatementTable
    NextStatement:
    LD DE,StatementName
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,JumpToDe::Skip
    INC DE
    INC HL
    AND A
    JR NZ,Compare
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL JumpToDe                       ; calls the routine
    AND A
    RET
.endproc

;; Goes to a routine.
;; In:    DE = the routine's address
.proc JumpToDe
    PUSH DE
    RET

    ; Past this name, its 0 and its address. The table ends with an empty name.
    Skip:
    LD C,$FF
    XOR A
    CPIR
    INC HL
    INC HL
    CP [HL]
    JR NZ,StatementHandler::NextStatement
    POP HL
    SCF
    RET
.endproc

;; The statements: each one's name, a 0, and its routine's address.
StatementTable:
    .byte "PALETTE", 0
    .word PaletteStatement
    .byte "CLS", 0
    .word ClsStatement
    .byte "AKCNV", 0
    .word AkcnvStatement
    .byte "JIS", 0
    .word JisStatement
    .byte "SJIS", 0
    .word SjisStatement
    .byte "KACNV", 0
    .word KacnvStatement
    .byte "KEXT", 0
    .word KextStatement
    .byte "KINSTR", 0
    .word KinstrStatement
    .byte "KLEN", 0
    .word KlenStatement
    .byte "KMID", 0
    .word KmidStatement
    .byte "KNJ", 0
    .word KnjStatement
    .byte "KTYPE", 0
    .word KtypeStatement
    .byte "KANJI", 0
    .word KanjiStatement
    .byte "KANJI0", 0
    .word KanjiStatement
    .byte "KANJI1", 0
    .word KanjiStatement + 2
    .byte "KANJI2", 0
    .word KanjiStatement + 5
    .byte "KANJI3", 0
    .word KanjiStatement + 8
    .byte "ANK", 0
    .word AnkStatement
    .byte 0

;; `CALL KANJI` and `CALL KANJI0` to `CALL KANJI3`: starts the kanji driver, or changes its mode. `KANJI0` has
;; characters 16 dots wide and `KANJI1` 12, and `KANJI2` and `KANJI3` are the same with an interlaced picture, which
;; shows twice as many lines.
;;
;; The first time, memory is taken for the converter of kana to kanji, the MSX-JE of a cartridge if there is one and
;; otherwise the one of this ROM. BASIC's memory gets smaller for that, so its variables are cleared, and the statement
;; ends with a line of tokens that goes on with the program.
;;
;; Entry: `KanjiStatement` for `KANJI0`; two bytes on for `KANJI1`, five for `KANJI2` and eight for `KANJI3`. Each
;;   `LD A` but the first is the operand of an `LD BC`, which passes over it.
;; In:    HL = the text after the statement
;; Out:   HL = the same
.proc KanjiStatement
    XOR A
    .byte $01                           ; `LD BC,nn`: skips the next instruction
    LD A,$40
    .byte $01
    LD A,$80
    .byte $01
    LD A,$C0
.endproc

;; Sets a kanji mode, with the driver's hooks put in place.
;; In:    A = the mode in bits 6 and 7: bit 6 for characters 12 dots wide, and bit 7 for an interlaced picture; HL =
;;   BASIC's text, for a first time
;; Out:   HL = as it was, except after a first time, which goes on with the program as `CONT` would
.proc SetKanjiMode
    PUSH HL
    PUSH AF
    LD HL,HookTable
    CALL InstallHooks
    CALL GetDriverWork
    SET 5,[IX + DRIVER_SCREEN]
    POP BC

    ; 0 until the first `CALL KANJI`. The flags say so until the end.
    LD A,[IX + DRIVER_MODE]
    AND A
    PUSH AF
    LD [IX + DRIVER_MODE],B

    ; Asks <SetScreen> to set the mode again.
    LD A,SCREEN_CHANGED
    LD [LineEnds],A

    ; A kanji ROM of level 1 has a pattern of dots at a fixed place, and bit 3 says that there is one.
    XOR A
    OUT [KanjiLevel1Low],A
    LD A,2
    OUT [KanjiLevel1High],A
    LD HL,KanjiRomMark
    LD B,8
    CompareMark:
    IN A,[KanjiLevel1High]
    CP [HL]
    JR NZ,NoLevel1
    INC HL
    DJNZ CompareMark
    SET 3,[IX + DRIVER_MODE]

    ; Panasonic's ROM of characters 12 dots wide is a device of the expanded ports, whose number is $F7.
    NoLevel1:
    IN A,[DeviceSelect]
    PUSH AF
    LD A,NARROW_FONT_DEVICE
    OUT [DeviceSelect],A

    ; It is there if the port answers 8, the number inverted. If not, it is there all the same if block 1 has two
    ; bytes of 0 at its start, and eight at $0E5F that add up to $4C.
    LD B,1
    IN A,[DeviceSelect]
    CP 8
    JR Z,Checked12
    LD A,1
    OUT [NarrowFontBlock],A
    XOR A
    OUT [NarrowFontHigh],A
    OUT [NarrowFontLow],A
    LD B,A
    IN A,[NarrowFontData]
    LD C,A
    IN A,[NarrowFontData]
    OR C
    JR NZ,Checked12
    LD A,$0E
    OUT [NarrowFontHigh],A
    LD A,$5F
    OUT [NarrowFontLow],A
    LD C,0
    LD B,8
    PutByte:
    IN A,[NarrowFontData]
    ADD A,C
    LD C,A
    DJNZ PutByte
    CP $4C
    JR NZ,Checked12
    INC B
    Checked12:
    DJNZ CheckLevel2
    SET 4,[IX + DRIVER_MODE]

    ; Its characters of level 2, marked `AB` at $255E of block 2.
    CheckLevel2:
    LD B,1
    IN A,[DevicePort1]
    CP 8
    JR Z,CheckedLevel2
    LD A,2
    OUT [NarrowFontBlock],A
    LD A,$25
    OUT [NarrowFontHigh],A
    LD A,$5E
    OUT [NarrowFontLow],A
    DEC B
    IN A,[NarrowFontData]
    SUB $41
    LD C,A
    IN A,[NarrowFontData]
    SUB $42
    OR C
    JR NZ,CheckedLevel2
    INC B
    CheckedLevel2:
    DJNZ CheckKanjiRom2
    SET 6,[IX + DRIVER_SCREEN]

    ; The kanji ROM of level 2: eight bytes at a fixed place add up to $95.
    CheckKanjiRom2:
    POP AF
    CPL
    OUT [DeviceSelect],A
    LD A,$3E
    OUT [KanjiLevel2Low],A
    LD A,$35
    OUT [KanjiLevel2High],A
    LD BC,$0800
    AddKanjiByte:
    IN A,[KanjiLevel2High]
    ADD A,C
    LD C,A
    DJNZ AddKanjiByte
    CP $95
    JR NZ,NoLevel2
    LD HL,VideoFlags
    SET 6,[HL]

    ; Tells the disk system which bytes begin a character of two.
    NoLevel2:
    LD A,[HookDiskSectors]
    CP $C9
    JR Z,SetLine
    LD HL,$A080
    LD [DiskKanjiRange1],HL
    LD HL,$FDE0
    LD [DiskKanjiRange2],HL
    SetLine:
    CALL SetLineLength
    CALL HookTimerInterrupt
    POP AF
    POP HL
    JR NZ,StartKanjiScreen

    ; The first time: closes the files, and takes memory for a converter.
    LD [SwapValue],HL
    CALL HookExtendedBios
    LD IX,Basic::CloseAllFiles
    CALL Bios::CallBasic
    CALL FindJe
    CALL C,InstallOwnConverter
    PUSH AF
    CALL StartKanjiScreen
    POP AF
    LD HL,[SwapValue]
    RET C                               ; never: one of the two always takes its memory

    ; A line of tokens that sets the memory again, and then goes on where the program was.
    PUSH HL
    LD HL,[CurrentLine]
    LD [OldLine],HL
    LD HL,RestartLine
    LD DE,Multiples
    LD BC,27
    LDIR
    LD A,[LastFile]
    LD [Multiples + 5],A
    POP HL
    LD A,L
    LD [Multiples + 13],A
    LD A,H
    LD [Multiples + 21],A
    XOR A
    LD [LastFile],A

    ; Files are closed, so one empty block does for the time being.
    LD HL,LineBuffer
    LD [FileTable],HL
    LD HL,LineBuffer + 2
    LD [LineBuffer],HL
    LD [HL],A
    LD HL,Multiples
    LD IX,Basic::NextStatement
    JP Bios::CallBasic
.endproc

;; Sets the kanji screen up: it prints a character 0, which shows nothing, so that <HookCharacterOut> comes to
;; <CharacterOutHandler>.
.proc StartKanjiScreen
    XOR A
    LD IX,Bios::CharacterOut
    JP CallMainRom
.endproc

;; <SetLineLength>, except under MSX-DOS, where the line keeps its length.
.proc SetLineLengthOutsideDos
    LD A,[HookDiskSectors]
    CP $C9
    JR Z,SetLineLength

    ; MSX-DOS is taken to run if the disk system has a jump here.
    LD A,[DiskSwitchRoutine]
    CP $C3
    RET Z
.endproc

;; Sets <LineLength> for a kanji mode from the length of the ANK screen's line. In mode 0 it is 4/5 of <LineLength40>
;; with characters 16 dots wide and the same with 12, and in mode 1 it is <LineLength32> with 16 and 5/4 of it with 12.
;; In:    IX = the driver's work
;; Keeps: HL
.proc SetLineLength
    PUSH HL
    CALL GetAnkLineLength
    BIT 6,[IX + DRIVER_MODE]
    JR NC,NotLine32
    JR Z,Store

    ; Five quarters.
    LD E,A
    ADD A,A
    ADD A,A
    ADD A,E
    RRCA
    RRCA
    AND $3F
    JR Store
    NotLine32:
    JR NZ,Store

    ; Four fifths, rounded down.
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    LD DE,$FFFB                         ; -5
    LD A,$FF
    Divide:
    ADD HL,DE
    INC A
    JR C,Divide
    Store:
    LD [LineLength],A
    LD [IX + DRIVER_LINE_LENGTH],A
    POP HL
    RET
.endproc

;; BASIC in tokens: `:MAXFILES=0: POKE &HF6C0,0: POKE &HF6C1,0: CONT`. <SetKanjiMode> puts the number of files in it and
;; the address of the program's text, which goes where `CONT` finds it. `MAXFILES` sets BASIC's memory from the new
;; <HighMemory>, and clears the variables.
RestartLine:
    .byte ':', $CD, $B7, $EF, $0F, 0    ; `:MAXFILES=` and a byte
    .byte ':', $98, $0C                 ; `:POKE &H`
    .word $F6C0                         ; the low byte of what `CONT` keeps
    .byte ',', $0F, 0
    .byte ':', $98, $0C
    .word $F6C0 + 1                     ; its high byte
    .byte ',', $0F, 0
    .byte ':', $99, 0                   ; `:CONT`
    .byte 0, 0

;; The upper left quarter of the kanji ROM's character 128, which tells that there is one.
KanjiRomMark:
    .byte $00, $40, $20, $10, $08, $04, $02, $01

;; `CALL ANK`: turns the kanji driver off. The memory of the converter stays taken.
;; In:    HL = the text after the statement
;; Out:   HL = the same
.proc AnkStatement
    CALL GetDriverWork
    BIT 5,[IX + DRIVER_SCREEN]
    RET Z
    RES 5,[IX + DRIVER_SCREEN]
    PUSH HL
    LD HL,HookTable
    CALL RemoveHooks
    CALL UnhookTimerInterrupt
    CALL ResetPrinter

    ; The keys of <FunctionKeys> are BASIC's own again if a converter had them.
    CALL GetConverterWork
    JR Z,NotConverting
    BIT 0,[IY + CONVERTER_STATE]
    CALL NZ,RestoreFunctionKeys
    NotConverting:
    LD [IY + CONVERTER_STATE],0
    CALL GetAnkLineLength
    LD [LineLength],A
    LD A,24
    LD [ScreenLines],A

    ; A mode of 2 makes the BIOS set its text screen.
    LD A,2
    LD [ScreenMode],A
    LD IX,Bios::TextScreen
    CALL CallMainRom
    CALL ResetVdpModes
    LD A,[HookDiskSectors]
    CP $C9
    JR Z,Return
    LD HL,0
    LD [DiskKanjiRange1],HL
    LD [DiskKanjiRange2],HL
    Return:
    POP HL
    RET
.endproc

;; Gets the length of the line that BASIC has for the current text mode.
;; Out:   A = the length, and carry = clear with zero = set in mode 0, carry = set in mode 1
.proc GetAnkLineLength
    LD A,[TextMode]
    AND A
    LD A,[LineLength40]
    RET Z
    LD A,[LineLength32]
    SCF
    RET
.endproc

;; What <HookWidthStatement> calls: does `WIDTH` for the kanji screen, which takes 26 characters or more, up to 32 with
;; 16 dots and 40 with 12 on an MSX, and up to 64 and 80 on an MSX2.
;; In:    A = the width, and E = the same
;; Out:   A/E = 0 if it can't be, which BASIC gives an error for; otherwise it returns past the BASIC's statement
.proc WidthHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CP $1A
    JR C,Reject
    CALL GetDriverWork
    LD A,[ScreenMode]
    CP 2
    JR NC,Reject
    LD A,[Bios::Version + 2]
    AND A
    LD A,E
    JR NZ,Msx2
    BIT 6,[IX + DRIVER_MODE]
    JR NZ,Narrow
    CP $21
    JR C,Accept
    JR Reject
    Narrow:
    CP $29
    JR C,Accept
    JR Reject
    Msx2:
    BIT 6,[IX + DRIVER_MODE]
    JR NZ,Msx2Narrow
    CP $41
    JR C,Accept
    JR Reject
    Msx2Narrow:
    CP $51
    JR C,Accept
    Reject:
    XOR A
    LD E,A
    RET
    Accept:
    LD [LineLength],A

    ; With this bit <SetScreen> sees that the screen isn't one the BIOS set, and keeps <LineLength>.
    LD A,[VdpRegister0]
    OR 8
    LD [VdpRegister0],A
    CALL SetScreenAgain

    ; The last column where a comma of `PRINT` stops, 14 columns apart.
    LD A,[LineLength]
    FindZone:
    SUB $0E
    JR NC,FindZone
    ADD A,$1C
    CPL
    INC A
    ADD A,E
    LD [LastCommaColumn],A
    CALL ReturnPastBios
    RET
.endproc

;; What <HookScreenStatement> calls. If `SCREEN` has a mode, sprites come on and the picture isn't interlaced, as the
;; bits of the video chip for them are made 0.
;; In:    A = the character after `SCREEN`, and zero set if there is none
.proc ScreenHandler
    RET Z
    CP $2C
    RET Z
.endproc

;; Makes the bits for interlace and for two pages in turn 0 in the video chip's register 9, and the one that turns
;; sprites off in register 8. A TMS9918A has neither.
;; Keeps: AF
.proc ResetVdpModes
    PUSH AF
    LD A,[VdpRegister9]
    AND $F3
    LD C,9
    CALL WriteVdpOfMsx2
    LD A,[VdpRegister8]
    AND $FD
    LD C,8
    CALL WriteVdpOfMsx2
    POP AF
    RET
.endproc

;; Writes a register of the video chip, if the computer is an MSX2 or later.
;; In:    A = the value, C = the register
.proc WriteVdpOfMsx2
    LD B,A
    LD A,[SubRomSlot]
    AND A
    RET Z
    LD IX,Bios::WriteVdp
.endproc

;; Calls a routine of the BIOS with its ROM in page 1 as well. It gives what the routine does, with interrupts on.
;; In:    IX = the routine, and what it takes
.proc CallMainRom
    LD IY,[ExpandedSlots - 1]           ; the slot goes in the high byte
    CALL Bios::CallSlot
    EI
    RET
.endproc

;; Gets the slot this ROM is in, the one in page 1.
;; Out:   A = the slot, with bit 7 set and the secondary one in bits 2 and 3 if it is expanded; zero flag set if it is
;;   slot 0, not expanded
.proc GetThisSlot
    IN A,[SlotSelect]
    RRCA
    RRCA
    AND 3
    LD HL,ExpandedSlots
    LD B,0
    LD C,A
    ADD HL,BC
    OR [HL]
    RET P
    LD C,A
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    AND $0C
    OR C
    RET
.endproc
