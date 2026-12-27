; retrocore: style=strict

;; RETURNING PAST THE BIOS, AND THE KANJI SCREENS' MODES ($4503-$4736)
;;
;; A routine of a hook does the BIOS's work itself, and so has to return past what follows the hook's call. The hook
;; called it through the BIOS's call from slot to slot, whose return address and saved registers are on the stack in
;; between.

;; Makes the routine that called a hook of the BIOS end when its hook returns. The address it goes on at becomes that of
;; a `RET`, the last instruction of <WritePrimary>.
;;
;; It must be called from the hook's routine itself, before that puts anything on the stack.
;; Keeps: AF, BC, DE, HL
.proc ReturnPastBios
    PUSH HL
    PUSH AF

    ; A call to an expanded slot has eight bytes more on the stack. The slot is this ROM's, after the hook's `RST
    ; $30`.
    LD A,[HookTextScreen + 1]
    ADD A,A
    LD HL,12
    JR NC,PutAddress
    LD L,$14
    PutAddress:
    ADD HL,SP

    ; $F38B.
    LD [HL],$8B
    INC HL
    LD [HL],$F3
    POP AF
    POP HL
    RET
.endproc

;; As <ReturnPastBios>, but goes on somewhere in the BIOS.
;; In:    DE = the address
;; Keeps: AF, BC, DE, HL
.proc ReturnTo
    PUSH HL
    PUSH AF
    LD A,[HookTextScreen + 1]
    ADD A,A
    LD HL,12
    JR NC,PutAddress
    LD L,$14
    PutAddress:
    ADD HL,SP
    LD [HL],E
    INC HL
    LD [HL],D
    POP AF
    POP HL
    RET
.endproc

;; What <HookCharacterIn> calls: waits for a key, with kana and kanji typed through a converter.
;; Out:   A = the character
.proc CharacterInHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    LD DE,$0D0D                         ; $0D0D of the BIOS restores the registers other than A
    CALL ReturnTo
    CALL GetDriverWork

    ; The screen's mode is set first if it has changed.
    XOR A
    CALL SetScreen
.endproc

;; <ConvertKeys>, with <HookCharacterIn> closed so that it can call the BIOS's <Bios::CharacterIn>.
;; Out:   A = the character, IX = the driver's work
.proc ReadKey
    LD A,$C9
    LD [HookCharacterIn],A
    CALL GetDriverWork
    CALL ConvertKeys
    LD HL,HookCharacterIn
    LD [HL],$F7
    RET
.endproc

;; What <HookTextScreen> calls: goes back to the kanji text screen, unless bit 7 of <KanjiFlags> says to stay.
.proc TextScreenHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork
    LD A,[KanjiFlags]
    BIT 7,A
    RET NZ
    LD A,[TextMode]
    LD [ScreenMode],A
    LD A,[IX + DRIVER_LINE_LENGTH]
    LD [LineLength],A
.endproc

;; <SetScreen>, with the mode set even if it is the same, and no character about to be printed.
;; In:    IX = the driver's work
.proc SetScreenAgain
    LD A,SCREEN_CHANGED
    LD [LineEnds],A
.endproc

;; Sets the screen of the kanji driver, if the one that is set isn't that for <ScreenMode>. Text goes on SCREEN 2 on an
;; MSX; on an MSX2 it is SCREEN 5, or for a longer line SCREEN 7 with 128K of video RAM and SCREEN 6 with less. Graphics
;; keep their own mode, and get as many lines and columns of text as fit.
;;
;; The BIOS and other programs can have changed the mode, too: if the video chip has a mode of text or SCREEN 1, the
;; mode is set, with a line whose length comes from BASIC's.
;; In:    A = the character that is about to be printed, or 0, IX = the driver's work
;; Keeps: AF, BC, HL
.proc SetScreen
    PUSH AF

    ; The mode is in bits of registers 0 and 1: of SCREEN 0, with 40 or 80 columns, and SCREEN 1.
    LD A,[VdpRegister0]
    AND $0E
    JR Z,CheckRegister1
    CP 4
    JR NZ,NotText
    LD A,[VdpRegister1]
    AND $18
    JR IsText
    NotText:
    LD A,[LineEnds]
    CP SCREEN_CHANGED
    JR Z,ForceSet
    JR Compare
    CheckRegister1:
    LD A,[VdpRegister1]
    AND $18
    JR Z,TextWasSet
    IsText:
    CP $10
    JR NZ,NotText
    TextWasSet:
    CALL SetLineLengthOutsideDos

    ; No screen's number is $F, so what follows sets the screen.
    ForceSet:
    LD A,$FF
    LD [LineEnds],A
    LD A,[IX + DRIVER_SCREEN]
    OR $0F
    LD [IX + DRIVER_SCREEN],A
    Compare:
    PUSH HL
    LD A,[ScreenMode]
    CP 1
    JR NZ,NotScreen1
    XOR A                               ; the text screens are the same here
    NotScreen1:
    LD L,A
    LD A,[IX + DRIVER_SCREEN]
    LD H,A
    AND $F0
    OR L
    LD [IX + DRIVER_SCREEN],A
    LD A,H
    AND $0F
    CP L
    JP Z,Return
    PUSH DE
    PUSH BC

    ; It has changed.
    RES 5,[IX + DRIVER_MODE]
    LD A,L
    CP 2
    JR NC,GraphicMode
    SET 5,[IX + DRIVER_MODE]
    LD A,[Bios::Version + 2]
    AND A
    LD B,2
    JR Z,SetTextMode
    BIT 6,[IX + DRIVER_MODE]
    LD A,[LineLength]
    JR NZ,Narrow
    CP $21
    JR Choose
    Narrow:
    CP $29
    Choose:
    LD B,5
    JR C,SetTextMode

    ; <ScreenFlags> has the size of video RAM in bits 1 and 2.
    LD A,[ScreenFlags]
    AND 6
    CP 4
    LD B,7
    JR Z,SetTextMode
    DEC B
    SetTextMode:
    PUSH BC
    LD A,B
    CALL Bios::SetScreenMode
    XOR A
    LD [ScreenMode],A

    ; The bit that turns sprites off.
    LD A,[Bios::Version + 2]
    AND A
    LD A,[VdpRegister8]
    SET 1,A
    JR WriteSprites
    GraphicMode:
    LD B,A
    LD A,[IX + DRIVER_SCREEN]
    AND $F0
    OR B
    LD [IX + DRIVER_SCREEN],A
    LD A,$FF                            ; as many as there is room for
    LD [LineLength],A
    PUSH BC
    LD A,[Bios::Version + 2]
    AND A

    ; Sprites on.
    LD A,[VdpRegister8]
    RES 1,A
    WriteSprites:
    LD B,A
    LD C,8
    CALL NZ,Bios::WriteVdp
    POP AF
    DEC A
    LD C,A
    LD A,[IX + DRIVER_MODE]
    AND $F8
    OR C
    LD [IX + DRIVER_MODE],A
    RRCA
    RRCA
    AND $30
    SLA C
    OR C
    LD C,A

    ; A line in <ScreenSizes> for the video mode, in a part for the kanji mode.
    LD B,0
    LD HL,ScreenSizes
    ADD HL,BC
    LD A,[LineLength]
    CP $1A                              ; the least there is, for a line of any use
    JR NC,LimitLine
    LD A,$1A
    LD [LineLength],A
    LimitLine:
    CP [HL]
    JR C,LineIsSet
    LD A,[HL]
    LD [LineLength],A
    LineIsSet:
    LD B,A
    LD A,[ScreenMode]
    CP 2
    LD A,B
    JR NC,SetRows
    LD [IX + DRIVER_LINE_LENGTH],A
    SetRows:
    INC HL
    LD A,[HL]
    LD [ScreenLines],A

    ; An MSX has no interlaced picture. An MSX2 gets it, or not, for text, and for graphics only if <KanjiFlags>
    ; asks for it.
    LD A,[Bios::Version + 2]
    AND A
    JR Z,SetBorder
    LD A,[ScreenMode]
    CP 2
    JR C,SetInterlace
    LD A,[KanjiFlags]
    BIT 7,A
    JR Z,SetBorder
    SetInterlace:
    LD A,[IX + DRIVER_MODE]
    AND 7
    CP 4
    LD A,[VdpRegister2]
    JR C,NotInterlaced
    BIT 7,[IX + DRIVER_MODE]
    JR Z,NotInterlaced

    ; Lines come from pages 0 and 1 in turn, which needs page 1 as the one shown.
    OR $20
    LD B,A
    LD C,2
    CALL Bios::WriteVdp
    LD A,[VdpRegister9]
    OR $0C
    JR WriteRegister9
    NotInterlaced:
    AND $DF
    LD B,A
    LD C,2
    CALL Bios::WriteVdp
    LD A,[VdpRegister9]
    AND $F3
    WriteRegister9:
    LD B,A
    LD C,9
    CALL Bios::WriteVdp
    SetBorder:
    LD A,[VdpRegister7]
    AND $F0
    LD HL,BackgroundColor
    OR [HL]
    LD B,A
    LD C,7
    LD A,[ScreenMode]
    CP 2
    CALL C,Bios::WriteVdp
    LD HL,$0101
    LD [CursorRow],HL
    POP BC
    POP DE

    ; Text starts on a clear screen, but not twice if that is what is going to be printed.
    LD A,[ScreenMode]
    CP 2
    JR NC,Return
    POP HL
    POP AF
    PUSH AF
    PUSH HL
    CP CHAR_CLEAR_SCREEN
    LD A,CHAR_CLEAR_SCREEN
    CALL NZ,PrintCharacter
    Return:
    POP HL
    POP AF
    RET
.endproc

;; The most characters in a line and the lines of text, for SCREEN 1 to 8 (1 isn't used) in `KANJI0` to `KANJI3`.
ScreenSizes:
    .byte 0, 0, 32, 12, 8, 3, 32, 12, 32, 13, 64, 13, 64, 13, 32, 13    ; `KANJI0`
    .byte 0, 0, 40, 12, 10, 3, 40, 12, 40, 13, 80, 13, 80, 13, 40, 13   ; `KANJI1`
    .byte 0, 0, 32, 12, 8, 3, 32, 12, 32, 24, 64, 24, 64, 24, 32, 24    ; `KANJI2`
    .byte 0, 0, 40, 12, 10, 3, 40, 12, 40, 24, 80, 24, 80, 24, 40, 24   ; `KANJI3`

;; `CALL CLS`: clears the screen, as `CLS` does, but also with a kanji text screen.
;; In:    HL = the text after the statement
;; Out:   HL = the same, with a kanji text screen; the BIOS's <Bios::ClearScreen> can change it
.proc ClsStatement
    LD A,[ScreenMode]
    CP 2
    JR NC,UseBios
    CALL GetDriverWork
    BIT 5,[IX + DRIVER_SCREEN]
    JR Z,UseBios
    LD A,CHAR_CLEAR_SCREEN
    CALL SetScreen
    JR PrintCharacter
    UseBios:
    XOR A
    JP Bios::ClearScreen
.endproc
