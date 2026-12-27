; retrocore: style=strict

;; Video RAM: the character font, clearing the screen, addresses in all of it, and the colors.

;; Copies the character font to the pattern table.
.proc LoadFont
    CALL HookLoadFont
    LD HL,[PatternTable]
    CALL SetVramWrite
    LD A,[FontSlot]
    LD HL,[FontAddress]
    LD BC,$0800
    PUSH AF
    NextByte:
    POP AF
    PUSH AF
    PUSH BC
    DI
    CALL ReadAnySlot
    EI
    POP BC
    OUT [VdpData],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    POP AF
    RET
.endproc

;; Copies video RAM to memory, for the search on screen 10. An MSX2 doesn't use it.
;; In: HL = the address in video RAM, DE = the address in memory, BC = the count
.proc CopyFromVram
    CALL SetVramRead

    ; INIR counts in B: the low byte of the count comes first, and then 256 at a time.
    LD A,C
    OR A
    LD A,B
    LD B,C
    LD C,VdpData
    EX DE,HL
    JR Z,NextBlock
    INC A
    NextBlock:
    INIR
    DEC A
    JR NZ,NextBlock
    EX DE,HL
    RET
.endproc

;; Unused: copies memory to video RAM.
;; In: HL = the address in memory, DE = the address in video RAM, BC = the count
.proc CopyToVram
    EX DE,HL
    CALL SetVramWrite
    EX DE,HL
    LD A,C
    OR A
    LD A,B
    LD B,C
    LD C,VdpData
    JR Z,NextBlock
    INC A
    NextBlock:
    OTIR
    DEC A
    JR NZ,NextBlock
    EX DE,HL
    RET
.endproc

;; Copies a character's pattern from the font to <PatternWork>.
;; In: A = the character
.proc GetCharacterPattern
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[FontAddress]
    ADD HL,DE
    LD DE,PatternWork
    LD B,8
    LD A,[FontSlot]
    NextByte:
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ReadAnySlot
    EI
    POP BC
    POP DE
    POP HL
    LD [DE],A
    INC DE
    INC HL
    POP AF
    DJNZ NextByte
    RET
.endproc

;; Clears the screen in any mode.
.proc ClearScreen
    CALL CheckNewScreen
    JP Z,ClearScreen2
    JR NC,Bitmap

    ; Screens 0 to 3.
    CALL CheckTextScreen
    JP Z,ClearScreen2
    JP NC,ClearScreen3
    JR ClearTextScreen
    ;; Clears the page of a bitmap screen that BASIC draws on, with one command of the video chip.
    ;; Keeps: AF, BC, DE, HL
    Bitmap:
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    CALL WaitCommand
    LD A,[BackgroundColor]
    CALL SpreadColor
    CALL SetCommandColor

    ; From 0,0 on, 256 by 212 pixels, or 512 on screens 6 and 7.
    XOR A
    LD H,A
    LD L,A
    CALL SetDestination
    XOR A
    CALL SetCommandArgument
    LD A,[ScreenMode]
    AND 2
    LD DE,256
    .if MODEL < MODEL_FSA1WX
    JR Z,Fill
    LD DE,512
    Fill:
    LD HL,212
    .else
    JR Z,HaveWidth
    INC D

    ; A screen of 256 lines is cleared to its end.
    HaveWidth:
    LD A,[ScreenFlags]
    AND %10000
    LD HL,212
    JR Z,HaveLines
    LD HL,256
    HaveLines:
    .endif
    CALL SetCommandSize
    LD A,COMMAND_FILL_BYTES
    CALL StartCommand
    CALL WaitCommand
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Makes a byte of pixels, all of them in one color.
;; In: A = the color
;; Out: A = the byte for the mode
;; Keeps: C, DE, HL
.proc SpreadColor
    LD B,A
    .if MODEL >= MODEL_FSA1WX
    CALL CheckScreen10
    JR NZ,NotScreen10
    LD A,B
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR %1000                            ; the color is one of the palette's
    RET
    NotScreen10:
    .endif
    LD A,[ScreenMode]
    CP 8
    LD A,B
    RET Z
    RLCA
    RLCA
    RLCA
    RLCA
    OR B
    LD B,A

    ; On screen 6 a color has two bits, and the byte has four of them.
    LD A,[ScreenMode]
    CP 6
    LD A,B
    RET NZ
    RRCA
    RRCA
    OR B
    RET
.endproc

;; Clears a text screen, puts the cursor at its top left, and shows the function keys again.
.proc ClearTextScreen
    LD A,[ScreenMode]
    AND A
    LD HL,[NameTable]
    JR NZ,Screen1
    LD A,[LineLength]
    CP 40 + 1
    JR NC,Wide
    LD BC,40 * 24
    JR Fill
    Wide:
    LD BC,80 * 24
    JR Fill
    Screen1:
    LD BC,32 * 24
    Fill:
    LD A,' '
    CALL FillVram
    CALL HomeCursor

    ; No line goes on in the next.
    LD HL,LineEnds
    LD B,$18
    NextLine:
    LD [HL],B
    INC HL
    DJNZ NextLine
    JP RefreshFunctionKeys
.endproc

;; Clears screens 2 and 4: no pixel is set, and all of them have the background color.
.proc ClearScreen2
    CALL SetBorderColor
    LD BC,$1800                         ; the bytes of the patterns, and of the colors
    PUSH BC
    LD HL,[Screen2Colors]
    LD A,[BackgroundColor]
    CALL FillVram
    LD HL,[Screen2Patterns]
    POP BC
    XOR A
    Fill:
    JP FillVram
.endproc

;; Clears screen 3: each block has the background color.
.proc ClearScreen3
    CALL SetBorderColor
    LD HL,BackgroundColor
    LD A,[HL]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    LD HL,[Screen3Patterns]
    LD BC,$0600
    JR ClearScreen2::Fill
.endproc

;; Puts the cursor at the top left.
;; Keeps: AF, BC, DE
.proc HomeCursor
    LD HL,1 << 8 | 1
    LD [CursorRow],HL
    RET
.endproc

;; Unused: writes a byte in the first 16K of the page <ActivePage>.
;; In: HL = the address, A = the byte
.proc WriteFirst16K
    CALL MaskAddress
.endproc

;; Writes a byte anywhere in video RAM. Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage>, A = the byte
;; Keeps: AF, BC, DE, HL
.proc WriteVram
    PUSH AF
    CALL SetVramWrite
    POP AF
    OUT [VdpData],A
    RET
.endproc

;; Reads a byte in the first 16K of the page <ActivePage>, for screen 3's pixels.
;; In: HL = the address
;; Out: A = the byte, HL = the address in the 16K
;; Keeps: BC, DE
.proc ReadFirst16K
    CALL MaskAddress
.endproc

;; Reads a byte anywhere in video RAM. Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage>
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadVram
    CALL SetVramRead
    IN A,[VdpData]
    RET
.endproc

;; Keeps an address in video RAM's first 16K.
;; In: HL = the address
;; Out: HL = its low 14 bits
;; Keeps: AF, BC, DE
.proc MaskAddress
    PUSH AF
    LD A,H
    AND $3F
    LD H,A
    POP AF
    RET
.endproc

;; Readies the video chip for writing from an address of the whole of video RAM. Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage>
;; Keeps: BC, DE, HL
.proc SetVramWrite
    PUSH BC
    PUSH DE
    PUSH HL
    EX DE,HL
    CALL AddActivePage
    LD A,H
    AND $3F
    OR %01000000                        ; the address is for writing
    JR SetVramRead::Set
.endproc

;; Readies the video chip for reading from an address of the whole of video RAM. Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage>
;; Keeps: BC, DE, HL
.proc SetVramRead
    PUSH BC
    PUSH DE
    PUSH HL
    EX DE,HL
    CALL AddActivePage
    LD A,H
    AND $3F
    Set:
    PUSH AF

    ; Register 14 gets the address's bits 14 to 16.
    LD A,H
    AND $C0
    OR D
    RLCA
    RLCA
    DI
    OUT [VdpControl],A
    LD A,$80 | 14
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    POP AF
    OUT [VdpControl],A
    EI
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Finds an address of the page that BASIC draws on.
;; In: DE = the address in the page
;; Out: HL = the address's low 16 bits, D = its bit 16
.proc AddActivePage
    LD A,[ScreenMode]
    LD C,A
    LD A,[ActivePage]
    AND A
    LD HL,PageAddRoutines
    JP NZ,GoByMode::ModeInC
    EX DE,HL
    LD D,A                              ; A is 0
    RET
.endproc

;; What adds the page's place to an address in each mode, 0 to 8: the parts of <AddPage>.
PageAddRoutines:
    .word AddPage, AddPage::Pages16K, AddPage::Pages16K, AddPage::Pages16K, AddPage::Pages16K
    .word AddPage::Pages32K, AddPage::Pages32K, AddPage::Pages64K, AddPage::Pages64K

;; Adds the place of a page of video RAM to an address.
;; In: DE = the address, A = the page, but for screen 0
;; Out: HL = the address's low 16 bits, D = its bit 16
;; Entry: Pages64K = for screens 7 and 8, Pages32K = for screens 5 and 6, Pages16K = for screens 1 to 4
.proc AddPage
    ; Screen 0 has pages of 4K, or of 8K with 80 characters to a line.
    LD A,[LineLength]
    CP 40 + 1
    LD A,[ActivePage]
    JR C,Pages4K
    JR Pages8K
    Pages64K:
    ADD A,A
    Pages32K:
    ADD A,A
    Pages16K:
    ADD A,A
    Pages8K:
    ADD A,A
    Pages4K:
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD H,A
    LD A,0
    LD L,A
    ADC A,A
    ADD HL,DE
    LD D,A
    RET
.endproc

;; Puts the colors on the screen: the border's, and a text screen's too.
.proc SetColors
    CALL CheckBitmapScreen
    JP NC,SetBitmapColors
    CALL MaskColors
    DEC A

    ; Screen 1 has a byte of colors for each 8 characters.
    JP M,SetScreen0Colors
    PUSH AF
    CALL SetBorderColor
    POP AF
    RET NZ                              ; the other modes
    LD HL,BackgroundColor
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    LD HL,[Screen1Colors]
    LD BC,32
.endproc

;; Fills video RAM with a byte.
;; In: HL = the address, in <ActivePage>, BC = the count, A = the byte
;; Keeps: DE, HL
.proc FillVram
    PUSH AF
    CALL SetVramWrite
    LD A,C
    OR A
    JR Z,Fill
    INC B
    Fill:
    POP AF
    NextByte:
    OUT [VdpData],A
    DEC C
    JP NZ,NextByte
    DJNZ NextByte
    RET
.endproc

;; Sets the foreground's and background's colors of screen 0, which has no other border.
.proc SetScreen0Colors
    LD HL,BackgroundColor
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    JR SetBorderColor::FromA
.endproc

;; Sets the border of a bitmap screen. All but screen 8 have at most 16 colors.
;; In: A = the mode
.proc SetBitmapColors
    CP 8
    CALL NZ,MaskColors
.endproc

;; Sets the border's color.
.proc SetBorderColor
    LD A,[BorderColor]
    FromA:
    .if MODEL < MODEL_FSA1WX
    LD B,A
    LD C,7
    JP WriteVdp
    .else
    LD C,7
    JP ScreenOff::WriteFromA
    .endif
.endproc

;; Keeps the foreground's and background's colors under 16.
;; Keeps: AF, BC, DE, HL
.proc MaskColors
    PUSH AF
    LD A,[BackgroundColor]
    AND $0F
    LD [BackgroundColor],A
    LD A,[ForegroundColor]
    AND $0F
    LD [ForegroundColor],A
    POP AF
    RET
.endproc

;; Unused: clears the screen, for a statement at its end.
;; In: zero = set
.proc ClearScreenStatement
    RET NZ
    PUSH HL
    CALL ClearScreen
    POP HL
    RET
.endproc
