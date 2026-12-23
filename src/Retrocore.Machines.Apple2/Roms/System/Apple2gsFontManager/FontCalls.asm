; retrocore: style=strict
;; The calls for fonts and families.

;; CountFamilies: puts the number of families, all or the base families, in the caller's result.
;; Out: A = 0, carry = clear
.proc CountFamilies
    ;; <CHOOSE_BASE> for base families only.
    Choose = $09

    ;; The number.
    Result = $0B

    ;; The families that count.
    Count = $A0

    phd
    tcd
    lda Choose,s
    and #CHOOSE_BASE
    beq All
    jsr LockFamilies
    ldy #FAMILY_STATUS
    ldx #0
    stz Count

    ;; Is it a base family?
    Check:
    lda [Families],y
    and #STATUS_NOT_ON_DISK
    bne Next
    inc Count

    ;; Goes on with the next family.
    Next:
    jsr NextFamily
    inx
    cpx FamilyCount
    bne Check
    jsr UnlockFamilies
    lda Count
    bra End

    ;; All families count.
    All:
    lda FamilyCount

    ;; Stores the number.
    End:
    sta Result,s
    ldy #2
    jml EndCallWithoutError
.endproc

;; FindFamily: puts the number and the name of the family at a place in the list, or in a list of the base families,
;; in the caller's result.
;; Out: A = 0, carry = clear
.proc FindFamily
    ;; The pointer to the room for the name, or 0.
    Name = $09

    ;; The place, from 1 on.
    Position = $0D

    ;; <CHOOSE_BASE> for base families only.
    Choose = $0F

    ;; The family's number, or $FFFF.
    Result = $11

    ;; The base families so far.
    Count = $A0

    ;; Twice the place.
    Twice = $A2

    phd
    tcd
    jsr LockFamilies
    lda Choose,s
    and #CHOOSE_BASE
    bne Bases
    lda Position,s
    dec a
    cmp FamilyCount
    bcs None
    asl a
    sta Twice
    asl a
    clc
    adc Twice
    clc
    adc Families
    sta Families
    lda Families + 2
    adc #0
    sta Families + 2
    bra Found

    ;; Counts the base families.
    Bases:
    ldx #0
    stz Count
    ldy #FAMILY_STATUS

    ;; Is it a base family?
    Check:
    lda [Families],y
    and #STATUS_NOT_ON_DISK
    bne Next
    inc Count
    lda Count
    cmp Position,s
    beq Found

    ;; Goes on with the next family.
    Next:
    jsr NextFamily
    inx
    cpx FamilyCount
    bne Check

    ;; There are not so many.
    None:
    lda #$FFFF
    sta Result,s
    bra End

    ;; Stores its number, and its name if the program has room for it.
    Found:
    lda [Families]
    sta Result,s
    lda Name,s
    sta Source
    ora Name + 2,s
    beq End
    lda Name + 2,s
    sta Source + 2
    jsr LockNames
    ldy #FAMILY_NAME
    lda [Families],y
    clc
    adc NamesPointer
    sta NamesPointer
    lda NamesPointer + 2
    adc #0
    sta NamesPointer + 2
    lda [NamesPointer]
    and #$00FF
    tay
    dey

    ;; Copies a word of the name.
    CopyWord:
    lda [NamesPointer],y
    sta [Source],y
    dey
    beq CopyWord
    dey
    bpl CopyWord
    jsr UnlockNames

    ;; Ends the call.
    End:
    jsr UnlockFamilies
    ldy #8
    jml EndCallWithoutError
.endproc

;; GetFamInfo: puts the name and the status of a family in the caller's results.
;; Out: A = the error or 0, carry = set for an error
.proc GetFamInfo
    ;; The pointer to the room for the name, or 0.
    Name = $09

    ;; The family's number, 0 for the system font's.
    Number = $0D

    ;; The family's FamStatBits, or <STATUS_NOT_FOUND>.
    Result = $0F

    phd
    tcd
    lda Number,s
    tay

    ; A size that is valid.
    lda #$0100
    jsr CheckID
    bcc Find
    jmp FailWithThreeWords

    ;; The number is valid.
    Find:
    tya
    sta Number,s
    jsr LockFamilies
    ldx #0

    ;; Is it this family?
    Compare:
    lda [Families]
    cmp Number,s
    beq Found
    jsr NextFamily
    inx
    cpx FamilyCount
    bne Compare
    lda #STATUS_NOT_FOUND
    sta Result,s
    brl End

    ;; Stores its status, and its name if the program has room for it.
    Found:
    ldy #FAMILY_STATUS
    lda [Families],y
    sta Result,s
    lda Name,s
    sta Source
    ora Name + 2,s
    beq End
    lda Name + 2,s
    sta Source + 2
    jsr LockNames
    ldy #FAMILY_NAME
    clc
    lda NamesPointer
    adc [Families],y
    sta NamesPointer
    lda NamesPointer + 2
    adc #0
    sta NamesPointer + 2
    lda [NamesPointer]
    and #$00FF
    tay
    dey

    ;; Copies a word of the name.
    CopyWord:
    lda [NamesPointer],y
    sta [Source],y
    dey
    beq CopyWord
    dey
    bpl CopyWord
    jsr UnlockNames

    ;; Ends the call.
    End:
    jsr UnlockFamilies
    jmp EndWithThreeWords
.endproc

;; GetFamNum: puts the number of the family with a name in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc GetFamNum
    ;; The pointer to the name.
    Name = $09

    ;; The number, or $FFFF.
    Result = $0D

    ;; Twice the family's place.
    Twice = $A0

    ;; The name's length and first character.
    Start = $A2

    phd
    tcd
    lda Name,s
    sta Source
    lda Name + 2,s
    sta Source + 2
    lda [Source]
    sta Start
    and #$00FF
    bne Shorten
    ldx #ERROR_BAD_NAME
    jmp FailWithTwoWords

    ;; Counts only the characters that the list has.
    Shorten:
    cmp #LONGEST_NAME + 1
    bcc Find
    lda Start
    and #$FF00
    ora #LONGEST_NAME
    sta Start

    ;; Compares the names of the families.
    Find:
    jsr LockNames
    ldx #0

    ;; Compares the length and the first character.
    Compare:
    lda [NamesPointer]
    cmp Start
    bne Next
    and #$00FF
    tay
    dey

    ;; Compares a word of the rest, from the end.
    CompareWord:
    beq Found
    lda [NamesPointer],y
    cmp [Source],y
    bne Next
    dey
    dey
    bpl CompareWord

    ;; Stores the number of the family.
    Found:
    phx
    jsr LockFamilies
    pla
    asl a
    sta Twice
    asl a
    clc
    adc Twice
    tay
    lda [Families],y
    sta Result,s
    jsr UnlockFamilies
    bra End

    ;; Goes on with the next name.
    Next:
    jsr NextName
    inx
    cpx FamilyCount
    bne Compare
    lda #$FFFF
    sta Result,s

    ;; Ends the call.
    End:
    jsr UnlockNames
    jmp EndWithTwoWords
.endproc

;; AddFamily: adds a family to the list, which isn't a base family.
;; Out: A = the error or 0, carry = set for an error
.proc AddFamily
    ;; The pointer to the name.
    Name = $09

    ;; The family's number.
    Number = $0D

    ;; The bytes of the list of families with the new one.
    NewFamiliesSize = $A0

    ;; The bytes of the names with the new one.
    NewNamesSize = $A2

    phd
    tcd
    lda Number,s
    beq BadNumber
    cmp #$FFFF
    bne CheckName

    ;; The number isn't valid.
    BadNumber:
    ldx #ERROR_BAD_FAMILY
    jmp FailWithThreeWords

    ;; Has the name characters?
    CheckName:
    lda Name,s
    sta Source
    lda Name + 2,s
    sta Source + 2
    lda [Source]
    and #$00FF
    bne Grow
    ldx #ERROR_BAD_NAME
    jmp FailWithThreeWords

    ;; Makes room in the list of families.
    Grow:
    clc
    lda FamiliesSize
    adc #FAMILY_BYTES
    sta NewFamiliesSize
    pea 0
    pha
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc GrowNames
    tax
    jmp FailWithThreeWords

    ;; Makes room for the name.
    GrowNames:
    lda [Source]
    and #$00FF
    cmp #LONGEST_NAME + 1
    bcc HasLength
    lda #LONGEST_NAME

    ;; The length is one that the list takes.
    HasLength:
    inc a
    clc
    adc NamesSize
    sta NewNamesSize
    pea 0
    pha
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher

    ; The list of families gets its size back.
    bcc Store
    pha
    pea 0
    pei (FamiliesSize)
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    plx
    jmp FailWithThreeWords

    ;; Stores the family at the end of the list.
    Store:
    jsr LockFamilies
    jsr LockNames
    clc
    lda Families
    adc FamiliesSize
    sta Families
    lda Families + 2
    adc #0
    sta Families + 2
    clc
    lda NamesPointer
    adc NamesSize
    sta NamesPointer
    lda NamesPointer + 2
    adc #0
    sta NamesPointer + 2
    lda Number,s
    sta [Families]
    ldy #FAMILY_NAME
    lda NamesSize
    sta [Families],y
    iny
    iny
    lda #STATUS_PROGRAM_FAMILY
    ora #STATUS_NOT_ON_DISK
    sta [Families],y
    jsr CopyFamilyName
    jsr UnlockNames
    jsr UnlockFamilies
    lda NewFamiliesSize
    sta FamiliesSize
    lda NewNamesSize
    sta NamesSize
    inc FamilyCount
    jmp EndWithThreeWords
.endproc

;; InstallFont: finds the font that fits best, loads it if it isn't in memory, scales it if it has another size, and
;; makes it the port's font.
;;
;; Where no font fits, or an error comes up, it tries the system font's family with the size, then the system font's
;; style too, and at last the system font itself. It ends with the first error.
;; Out: A = the error or 0, carry = set for an error
.proc InstallFont
    ;; <SCALE_NEVER> to take the font that fits best as it is.
    ScaleWord = $09

    ;; The font's family, 0 for the system font's.
    Family = $0B

    ;; The font's style, and in the high byte its size.
    Style = $0D

    ;; The style to look for.
    WantedStyle = $AC

    ;; The size to look for, in the high byte.
    WantedSize = $AE

    ;; The family to look for.
    WantedFamily = $B0

    ;; The offset of the family's name in the names.
    FoundName = $B2

    ;; The font's status.
    FoundStatus = $B4

    ;; The first error, or 0.
    FirstError = $BA

    phd
    tcd
    stz FirstError
    lda Family,s
    tay
    lda Style,s
    jsr CheckID
    bcc Start
    jmp FailWithThreeWords

    ;; Stores what to look for.
    Start:
    sta Style,s
    and #$FF
    sta WantedStyle
    lda Style,s
    and #$FF00
    sta WantedSize
    tya
    sta Family,s
    sta WantedFamily

    ;; Finds the font that fits best.
    Find:
    jsr LockFonts
    jsr FindBest
    bcs TryAnother
    lda WantedSize
    xba
    sta WantedSize
    lda FindBest::BestSize
    xba
    sta FindBest::BestSize
    lda FindBest::BestSize
    cmp WantedSize
    beq Load
    lda ScaleWord,s
    and #SCALE_NEVER
    bne Load
    lda #GET_CURRENT
    jsr GetFont
    bcc Scale
    lda FirstError
    bne GiveUp
    stx FirstError

    ;; The font isn't there or can't be loaded: tries another.
    GiveUp:
    bra TryAnother

    ;; The font is there: makes one of the size.
    Scale:
    ldx FindBest::BestSize
    ldy WantedSize
    lda User
    jsl FIRMWARE_BANK + ScaleFont
    bcc Add
    ldx FirstError
    bne GiveUpScaling
    sta FirstError

    ;; The font can't be scaled: tries another.
    GiveUpScaling:
    bra TryAnother

    ;; Adds the scaled font to the list, and makes it the port's.
    Add:
    sta Source

    ; The new font is of the same family. As its status before the call, <InstallWithStats> gives that there was no
    ; such font, with the bits it would have had.
    ldy #FONT_ENTRY_NAME
    lda [FindBest::Best],y
    sta FoundName
    ldy #8
    lda [FindBest::Best],y
    sta FoundStatus
    ora #STATUS_NOT_FOUND + STATUS_NOT_ON_DISK + STATUS_PURGEABLE + STATUS_UNREAL
    and #$FFFF - STATUS_LOADED
    sta StatusBefore
    lda Source
    jsl FIRMWARE_BANK + AddScaledFont
    bcc SetPort
    ldx FirstError
    bne GiveUpAdding
    sta FirstError

    ;; There is no room in the list: tries another. <AddScaledFont> doesn't come back in that case.
    GiveUpAdding:
    bra TryAnother

    ;; Loads the font as it is, or has it if it is in memory.
    Load:
    lda #GET_ALL
    jsr GetFont
    bcc SetPort
    lda FirstError
    bne TryAnother
    stx FirstError

    ;; Tries the next best font.
    TryAnother:
    lda WantedFamily
    cmp SystemFamily
    bne TrySystemFamily
    lda SystemStyle

    ; Are all of the system font's styles among those that were looked for?
    and #$00FF
    eor #$FFFF
    ora WantedStyle
    cmp #$FFFF
    beq TakeSystemFont
    lda SystemStyle
    and #$00FF
    ora WantedStyle
    sta WantedStyle
    lda Style,s
    and #$FF00
    sta WantedSize
    brl Find

    ;; Looks for the system font's family.
    TrySystemFamily:
    lda SystemFamily
    sta WantedFamily
    lda Style,s
    and #$FF00
    sta WantedSize
    brl Find

    ;; Takes the system font.
    TakeSystemFont:
    jsl FIRMWARE_BANK + InstallSystemFont

    ;; The port's font has the ID, the style and the size that the program asked for.
    SetPort:
    lda Style,s
    pha
    lda Family + 2,s
    pha
    ldx #TOOL_SET_FONT_ID
    jsl ToolDispatcher
    lda Style,s
    and #$00FF
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    lda Style,s
    and #$FF00
    xba
    pha
    ldx #TOOL_SET_TEXT_SIZE
    jsl ToolDispatcher
    jsr UnlockFonts
    ldx FirstError
    beq End
    jmp FailWithThreeWords

    ;; Ends without an error.
    End:
    jmp EndWithThreeWords
.endproc

;; Has <LoadSysFont> make the system font the port's, as a call with an address on the stack.
.proc InstallSystemFont
    tdc
    jsl FIRMWARE_BANK + LoadSysFont
    rtl
.endproc

;; Finds the font that fits best, and leaves <Fonts> at its entry.
;; The family is in <InstallFont::WantedFamily>, the styles that the font may have in <InstallFont::WantedStyle>, and
;; the size in <InstallFont::WantedSize>.
;; Out: carry = set when no font fits
.proc FindBest
    ;; The pointer to the best entry so far, or 0.
    Best = $A0

    ;; Its style.
    BestStyle = $A4

    ;; Its size, in the high byte.
    BestSize = $A6

    ;; The style of the entry.
    ThisStyle = $A8

    ;; The size of the entry, in the high byte.
    ThisSize = $AA

    ;; How well the best entry fits.
    BestFit = $B2

    ;; How well the entry fits.
    ThisFit = $B4

    ;; The number of the entry.
    Index = $B6

    ;; The number of the best entry's styles.
    StyleCount = $B8

    stz Index
    stz BestFit
    stz BestStyle
    stz BestSize
    stz Best
    stz Best + 2

    ;; Is the font of the family?
    CheckFont:
    lda [Fonts]
    cmp InstallFont::WantedFamily
    beq CheckStyle
    brl Next

    ;; Are all its styles among those that are wanted?
    CheckStyle:
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$FF
    sta ThisStyle
    lda ThisStyle
    ora InstallFont::WantedStyle
    cmp InstallFont::WantedStyle
    beq CheckSize
    brl Next

    ;; Is it of the size?
    CheckSize:
    lda [Fonts],y
    and #$FF00
    sta ThisSize
    lda ThisSize
    cmp InstallFont::WantedSize
    bne CheckReal
    ldx #FIT_SAME_SIZE
    bra Compare

    ;; A font of another size must be better than the best, and real.
    CheckReal:
    lda BestFit
    cmp #FIT_SAME_SIZE
    bne CheckUnreal
    brl Next

    ;; A scaled font isn't scaled again.
    CheckUnreal:
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_UNREAL
    beq CheckDouble
    brl Next

    ;; Is it of twice the size?
    CheckDouble:
    lda ThisSize
    lsr a
    bit #$80
    bne CheckHalf
    cmp InstallFont::WantedSize
    bne CheckHalf
    ldx #FIT_DOUBLE_SIZE
    bra Compare

    ;; Is it of half the size?
    CheckHalf:
    lda ThisSize
    asl a
    cmp InstallFont::WantedSize
    bne CheckLarger
    ldx #FIT_HALF_SIZE
    bra Compare

    ;; Is it larger, and the smallest of these?
    CheckLarger:
    lda ThisSize
    cmp InstallFont::WantedSize
    bcc CheckSmaller
    ldx #FIT_LARGER
    cpx BestFit
    bne Compare
    lda ThisSize
    cmp BestSize
    bcc Take
    brl Next

    ;; It is smaller. Is it the largest of these?
    CheckSmaller:
    ldx #FIT_SMALLER
    cpx BestFit
    bne Compare
    lda ThisSize
    cmp BestSize
    bcs Take
    bra Next

    ;; A scaled or added font fits only if it has a handle. Whether its block was purged isn't checked here.
    Compare:
    stx ThisFit
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_NOT_ON_DISK
    beq CompareFit
    jsr GetFontHandle
    beq Next

    ;; Does it fit better than the best?
    CompareFit:
    ldx ThisFit
    cpx BestFit
    beq CompareStyles
    bcc Next
    stx BestFit
    bra Take

    ;; It fits as well: more styles win.
    CompareStyles:
    lda BestStyle
    jsr CountStyles
    sta StyleCount
    lda ThisStyle
    jsr CountStyles
    cmp StyleCount
    beq CompareMemory
    bcs Take
    bra Next

    ;; With as many styles, a font in memory wins.
    CompareMemory:
    jsr GetFontHandle
    beq Next
    jsr CheckBlock
    beq Next

    ;; It is the best. One with the style and the size ends the search, if it is in memory or can be read.
    Take:
    ; The style and the size that the program asked for, with this routine's return address on the stack too.
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    cmp InstallFont::Style + 2,s
    bne TakeAndGoOn
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_NOT_ON_DISK
    beq TakeAndEnd
    jsr GetFontHandle
    beq Next
    jsr CheckBlock
    beq Next

    ;; Nothing fits better.
    TakeAndEnd:
    lda Fonts
    sta Best
    lda Fonts + 2
    sta Best + 2
    lda ThisStyle
    sta BestStyle
    lda ThisSize
    sta BestSize
    bra Found

    ;; Stores it as the best so far.
    TakeAndGoOn:
    lda Fonts
    sta Best
    lda Fonts + 2
    sta Best + 2
    lda ThisStyle
    sta BestStyle
    lda ThisSize
    sta BestSize

    ;; Goes on with the next font.
    Next:
    jsr NextFont
    inc Index
    lda Index
    cmp FontCount
    beq End
    brl CheckFont

    ;; Was any font right?
    End:
    lda Best
    ora Best + 2
    beq None
    lda Best
    sta Fonts
    lda Best + 2
    sta Fonts + 2

    ;; Yes.
    Found:
    clc
    rts

    ;; No.
    None:
    sec
    rts
.endproc

;; Counts the styles.
;; In: A = the styles
;; Out: A = their number
.proc CountStyles
    ldy #0
    ldx #8

    ;; Is the next bit set?
    Next:
    lsr a
    bcc Count
    iny

    ;; Goes on with the next bit.
    Count:
    dex
    bne Next
    tya
    rts
.endproc

;; SetPurgeStat: has a font in memory be purgeable or not.
;; Out: A = the error or 0, carry = set for an error
.proc SetPurgeStat
    ;; <STATUS_PURGEABLE>, or 0.
    Status = $09

    ;; The font's family.
    Family = $0B

    ;; The font's style, and in the high byte its size.
    Style = $0D

    ;; The bit for the status.
    Purgeable = $A0

    phd
    tcd
    lda Family,s
    tay
    lda Style,s
    jsr CheckID
    bcc Start
    jmp FailWithThreeWords

    ;; The ID is valid.
    Start:
    sta Style,s
    tya
    sta Family,s
    lda Status,s
    and #STATUS_PURGEABLE
    sta Purgeable
    jsr LockFonts
    ldx #0
    ldy #FONT_ENTRY_STYLE

    ;; Is it this font?
    Compare:
    lda [Fonts]
    cmp Family,s
    bne Next
    lda [Fonts],y
    cmp Style,s
    beq Found

    ;; Goes on with the next font.
    Next:
    jsr NextFont
    inx
    cpx FontCount
    bne Compare
    ldx #ERROR_FONT_NOT_FOUND
    bra Fail

    ;; The system font can't be purgeable.
    Found:
    lda Purgeable
    beq Set
    jsr IsSystemFont
    bne Set
    ldx #ERROR_SYSTEM_FONT
    jmp Fail

    ;; Has the font be so, if it is in memory.
    Set:
    jsr GetFontHandle
    beq NotLoaded
    jsr CheckBlock
    beq NotLoaded
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #$FFFF - STATUS_PURGEABLE
    ora Purgeable
    sta [Fonts],y
    lda Purgeable
    beq SetBlock
    lda #2

    ;; Has the block be so: with 2, it goes before the blocks of level 1.
    SetBlock:
    pha
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    jsr UnlockFonts
    jmp EndWithThreeWords

    ;; It isn't in memory.
    NotLoaded:
    ldx #ERROR_FONT_NOT_LOADED

    ;; Ends with an error.
    Fail:
    phx
    jsr UnlockFonts
    plx
    jmp FailWithThreeWords
.endproc

;; CountFonts: puts the number of fonts that a FontSpecBits word and an ID choose in the caller's result.
;; Out: A = the error or 0, carry = set for an error
.proc CountFonts
    phd

    ; Four words, so that the parameters are where <FindChosen> has them.
    tcd
    pha
    pha
    pha
    pha
    jsr LockFonts

    ; With no place to stop at, <FindChosen> counts all fonts. It goes on below, and ends this call too.
    lda #$FFFF
.endproc

;; Finds the font at a place among those that a FontSpecBits word and an ID choose. For <CountFonts>, which it ends,
;; it counts them.
;; In: A = the place, or $FFFF to count
;; For a family or a size that isn't valid, it ends the caller's call with the error.
;; Out: carry = set when there are not so many
.proc FindChosen
    ;; The result of <CountFonts>, once its four words are gone.
    CountResult = $0F

    ;; The FontSpecBits.
    Choose = $11

    ;; The family, 0 for the system font's.
    Family = $13

    ;; The style, and in the high byte the size. With a family of 0, 0 is for the system font's.
    Style = $15

    ;; The place, or $FFFF.
    Place = $A2

    ;; The fonts so far.
    Count = $A4

    ;; The style.
    WantedStyle = $A6

    ;; The size, in the high byte.
    WantedSize = $A8

    sta Place
    lda Family,s
    bne CheckFamily
    lda SystemFamily
    sta Family,s
    lda Style,s
    bne CheckFamily
    lda SystemStyle
    sta Style,s

    ;; Is the family valid?
    CheckFamily:
    lda Choose,s
    and #CHOOSE_ANY_FAMILY
    bne CheckSize
    lda Family,s
    cmp #$FFFF
    bne CheckSize
    ldx #ERROR_BAD_FAMILY
    brl Fail

    ;; Is the size valid?
    CheckSize:
    lda Choose,s
    and #CHOOSE_ANY_SIZE
    bne Start
    lda Style,s
    and #$FF00
    bne Start
    ldx #ERROR_BAD_SIZE
    brl Fail

    ;; Starts with the first font.
    Start:
    lda Style,s
    and #$FF
    sta WantedStyle
    lda Style,s
    and #$FF00
    sta WantedSize
    stz Count
    ldx #0

    ;; Is the font still in memory?
    Next:
    ; A font whose block was purged counts as not in memory from now on.
    jsr GetFontHandle
    beq CheckMemory
    jsr CheckBlock
    bne CheckMemory
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #$FFFF - STATUS_LOADED
    sta [Fonts],y

    ;; A scaled or added font counts only while it is in memory.
    CheckMemory:
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_NOT_ON_DISK
    beq CheckLoaded
    lda [Fonts],y
    and #STATUS_LOADED
    beq GoOn

    ;; Must it be in memory?
    CheckLoaded:
    lda Choose,s
    and #CHOOSE_LOADED
    beq CheckReal
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_LOADED
    beq GoOn

    ;; Must it be real?
    CheckReal:
    lda Choose,s
    and #CHOOSE_REAL
    beq CompareFamily
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_UNREAL
    bne GoOn

    ;; Is it of the family, if that counts?
    CompareFamily:
    lda Choose,s
    and #CHOOSE_ANY_FAMILY
    bne CompareSize
    lda [Fonts]
    cmp Family,s
    bne GoOn

    ;; Is it of the size, if that counts?
    CompareSize:
    lda Choose,s
    and #CHOOSE_ANY_SIZE
    bne CompareStyle
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$FF00
    cmp WantedSize
    bne GoOn

    ;; Are its styles right?
    CompareStyle:
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$00FF
    tay
    ora WantedStyle
    cmp WantedStyle
    bne GoOn
    lda Choose,s
    and #CHOOSE_ANY_STYLE
    bne Take
    cpy WantedStyle
    bne GoOn

    ;; It is one of them.
    Take:
    inc Count
    lda Count
    cmp Place
    bne GoOn
    clc
    rts

    ;; Goes on with the next font.
    GoOn:
    jsr NextFont
    inx
    cpx FontCount
    beq End
    brl Next

    ;; There are no more.
    End:
    lda Place
    cmp #$FFFF
    beq StoreCount
    sec
    rts

    ;; Ends <CountFonts> with the number.
    StoreCount:
    jsr UnlockFonts
    pla
    pla
    pla
    pla
    lda Count
    sta CountResult,s
    jmp EndWithThreeWords

    ;; Ends either call with an error.
    Fail:
    phx
    jsr UnlockFonts
    plx

    ; The return address isn't used.
    pla
    lda Place
    cmp #$FFFF
    beq FailCount
    ldy #12
    jml EndCallWithPage

    ;; It is <CountFonts>, with two parameters.
    FailCount:
    pla
    pla
    pla
    jmp FailWithThreeWords
.endproc

;; FindFontStats: puts the ID and the status of the font at a place among those that a FontSpecBits word and an ID
;; choose in the program's record.
;; Out: A = the error or 0, carry = set for an error
.proc FindFontStats
    ;; The pointer to the record: the ID and the status.
    Record = $09

    ;; The place, from 1 on.
    Position = $0D

    ;; Not 0 to load the font, for <LoadFont>.
    Load = $A0

    phd
    tcd

    ; It doesn't load the font.
    lda #0

    ;; Finds the font.
    Find:
    sta Load
    lda Record,s
    sta Source
    lda Record + 2,s
    sta Source + 2
    jsr LockFonts
    lda Position,s
    beq NotFound
    jsr FindChosen
    bcc Found

    ;; There is no such font.
    NotFound:
    lda #STATUS_NOT_FOUND
    ldy #4
    sta [Source],y
    bra End

    ;; Loads it for <LoadFont>, and makes it the port's.
    Found:
    lda Load
    beq Store
    lda #GET_ALL
    jsr GetFont
    bcs Fail

    ;; Stores the ID and the status.
    Store:
    lda Record,s
    sta Source
    lda Record + 2,s
    sta Source + 2
    lda [Fonts]
    sta [Source]
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    sta [Source],y
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    ldy #4
    sta [Source],y

    ;; Ends the call.
    End:
    jsr UnlockFonts
    ldy #12
    jml EndCallWithoutError

    ;; Ends with an error.
    Fail:
    phx
    jsr UnlockFonts
    plx
    ldy #12
    jml EndCallWithPage
.endproc

;; LoadFont: does what <FindFontStats> does, and also loads the font and makes it the port's.
.proc LoadFont
    phd
    tcd
    lda #$FFFF
    jmp FindFontStats::Find
.endproc

;; LoadSysFont: makes the system font the port's.
;; Out: A = 0, carry = clear
.proc LoadSysFont
    phd
    tcd
    jsr LockFonts

    ;; Is it this font?
    Compare:
    jsr IsSystemFont
    beq Found
    jsr NextFont
    bra Compare

    ;; It is the system font.
    Found:
    lda #GET_ALL
    jsr GetFont
    jsr UnlockFonts
    ldy #0
    jml EndCallWithoutError
.endproc

;; AddFontVar: adds a font of the program's to the list, and makes it the port's.
;; Out: A = the error or 0, carry = set for an error
.proc AddFontVar
    ;; <STATUS_UNREAL> for a font that the Font Manager must not scale.
    Specs = $09

    ;; The font's handle.
    Handle = $0B

    ;; The bit for the status.
    Unreal = $A0

    ;; The bytes of the list with the new font.
    NewSize = $A2

    phd
    tcd
    lda Specs,s
    and #STATUS_UNREAL
    sta Unreal
    lda Handle,s
    sta FontHandle
    lda Handle + 2,s
    sta FontHandle + 2
    jsr LockFont
    jsr LockFamilies
    ldx #0
    ldy #FONT_FAMILY

    ;; Is the font of this family?
    Compare:
    lda [Families]
    cmp [FontPointer],y
    beq Add
    jsr NextFamily
    inx
    cpx FamilyCount
    bne Compare
    jsr UnlockFont
    jsr UnlockFamilies
    ldx #ERROR_FAMILY_NOT_FOUND
    jmp FailWithThreeWords

    ;; It is: makes room in the list.
    Add:
    lda FontsSize
    clc
    adc #FONT_ENTRY_BYTES
    sta NewSize
    pea 0
    pha
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc Store
    pha
    jsr UnlockFont
    jsr UnlockFamilies
    plx
    jmp FailWithThreeWords

    ;; Stores the font at the end of the list.
    Store:
    jsr LockFonts
    clc
    lda Fonts
    adc FontsSize
    sta Fonts
    lda Fonts + 2
    adc #0
    sta Fonts + 2
    ldy #FONT_STYLE
    lda [FontPointer],y
    and #$00FF
    pha
    iny
    iny
    lda [FontPointer],y
    and #$00FF
    xba
    ora 1,s
    ply
    ldy #FONT_ENTRY_STYLE
    sta [Fonts],y
    lda [Families]
    sta [Fonts]
    lda [Families],y
    iny
    iny
    sta [Fonts],y

    ; The font has no file.
    lda #0
    iny
    iny
    sta [Fonts],y
    ldy #4
    lda [Families],y
    and #STATUS_PROGRAM_FAMILY
    ora #STATUS_PROGRAM_FONT
    ora #STATUS_LOADED
    ora #STATUS_NOT_ON_DISK
    ora Unreal
    ldy #FONT_ENTRY_STATUS
    sta [Fonts],y
    iny
    iny
    lda Handle,s
    sta [Fonts],y
    iny
    iny
    lda Handle + 2,s
    sta [Fonts],y
    lda NewSize
    sta FontsSize
    inc FontCount

    ; The block isn't purgeable.
    pea 0
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    jsr SetPortFont
    jsr UnlockFont
    jsr UnlockFonts
    jsr UnlockFamilies
    jmp EndWithThreeWords
.endproc

;; FMSetSysFont: makes a font the system font. It loads it, and it is not purgeable.
;; Out: A = the error or 0, carry = set for an error
.proc FMSetSysFont
    ;; The font's family.
    Family = $09

    ;; The font's style, and in the high byte its size.
    Style = $0B

    phd
    tcd
    lda Family,s
    tay
    lda Style,s
    jsr CheckID
    bcc Start
    jmp FailWithTwoWords

    ;; The ID is valid.
    Start:
    sta Style,s
    tya
    sta Family,s
    jsr LockFonts
    ldx #0
    ldy #FONT_ENTRY_STYLE

    ;; Is it this font?
    Compare:
    lda [Fonts]
    cmp Family,s
    bne Next
    lda [Fonts],y
    cmp Style,s
    beq Found

    ;; Goes on with the next font.
    Next:
    jsr NextFont
    inx
    cpx FontCount
    bne Compare
    jsr UnlockFonts
    ldx #ERROR_FONT_NOT_FOUND
    jmp FailWithTwoWords

    ;; Loads it.
    Found:
    lda #GET_FOR_SYSTEM
    jsr GetFont
    bcc Set
    jmp FailWithTwoWords

    ;; Has QuickDraw II use it for new ports.
    Set:
    lda Family,s
    sta SystemFamily
    lda Style,s
    sta SystemStyle
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_SYS_FONT
    jsl ToolDispatcher
    jsr UnlockFonts
    jmp EndWithTwoWords
.endproc

;; FMGetSysFID: puts the ID of the system font in the caller's result.
;; Out: A = 0, carry = clear
.proc FMGetSysFID
    ;; The ID.
    Result = $09

    phd
    tcd
    lda SystemFamily
    sta Result,s
    lda SystemStyle
    sta Result + 2,s
    ldy #0
    jml EndCallWithoutError
.endproc

;; FMGetCurFID: puts the ID of the port's font in the caller's result.
;; Out: A = 0, carry = clear
.proc FMGetCurFID
    ;; The ID.
    Result = $09

    ;; The family, the style and the size of the font.
    FontLore = $A0

    phd
    tcd

    ; <GetFontLore>'s result, the parameters and the bytes to store.
    pha
    pea 0
    tdc
    clc
    adc #FontLore
    pha
    pea 6
    ldx #TOOL_GET_FONT_LORE
    jsl ToolDispatcher
    pla
    lda FontLore
    sta Result,s
    lda FontLore + 4
    and #$00FF
    xba
    sta FontLore + 4
    lda FontLore + 2
    and #$00FF
    ora FontLore + 4
    sta Result + 2,s
    ldy #0
    jml EndCallWithoutError
.endproc

;; Has a font be in memory, and maybe be the port's.
;; In: A = what to do, Fonts = the pointer to the font's entry
;; Out: carry = set for an error in X
.proc GetFont
    ;; The bytes of the font in its file.
    FontSize = $BE

    ;; What to do.
    How = $C2

    ;; The bytes of the family's name in the file.
    NameSize = $C0

    ;; The bytes of the file.
    FileSize = $C4

    sta How
    jsr GetFontHandle
    beq Load
    jsr CheckBlock
    beq Restore
    jsr LockFont
    bra HasFont

    ;; The font's block was purged: loads it again.
    Restore:
    jsr OpenFontFile
    bcc RestoreBlock
    rts

    ;; The file is open: makes room again.
    RestoreBlock:
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_RESTORE_HANDLE
    jsl ToolDispatcher
    bcc Read
    tax
    brl Fail

    ;; The font was never loaded.
    Load:
    jsr OpenFontFile
    bcc NewBlock
    rts

    ;; The file is open: makes a block.
    NewBlock:
    lda FontSize
    jsr MakeBlock
    bcc Store
    brl Fail

    ;; Stores the handle.
    Store:
    ldy #FONT_ENTRY_HANDLE
    sta FontHandle
    sta [Fonts],y
    iny
    iny
    txa
    sta FontHandle + 2
    sta [Fonts],y

    ;; Reads the font.
    Read:
    jsr LockFont
    lda FontPointer
    sta FilePointer
    lda FontPointer + 2
    sta FilePointer + 2
    lda FontSize
    sta FileCount
    stz FileCount + 2
    jsr ReadFile
    bcs FailReading
    jsr CloseFile
    bcs FailReading
    lda How
    and #GET_UNPURGEABLE
    bne KeepFont

    ; The font is in memory now, and purgeable.
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    sta StatusBefore
    ora #STATUS_PURGEABLE + STATUS_LOADED
    sta [Fonts],y
    pea 2
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    bra MakePort

    ;; The font is in memory.
    HasFont:
    lda How
    and #GET_LOADED_UNPURGEABLE
    beq MakePort

    ;; The font isn't purgeable from now on.
    KeepFont:
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    sta StatusBefore
    and #$FFFF - STATUS_PURGEABLE
    ora #STATUS_LOADED
    sta [Fonts],y
    pea 0
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    bra MakePort

    ;; Makes it the port's, if it is to be.
    MakePort:
    lda How
    and #GET_CURRENT
    beq End
    jsr SetPortFont

    ;; The font is there.
    End:
    jsr UnlockFont
    clc
    rts

    ;; Ends with an error of the file.
    FailReading:
    phx
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    plx

    ;; Ends with an error.
    Fail:
    phx
    jsr CloseFile
    plx
    sec
    rts
.endproc

;; Opens the file of a font, and goes to where the font starts in it, after the family's name.
;; Out: GetFont::FontSize = the bytes of the font, carry = set for an error in X
.proc OpenFontFile
    jsr LockArea
    jsr LockFiles
    ldy #FONT_ENTRY_FILE
    clc
    lda [Fonts],y
    adc Files
    sta Files
    lda Files + 2
    adc #0
    sta Files + 2
    jsr MakeFontPath
    lda Area
    clc
    adc #AREA_PATH
    sta FilePointer
    lda Area + 2
    adc #0
    sta FilePointer + 2
    jsr OpenFile
    bcc GetSize
    phx
    jsr UnlockFiles
    jsr UnlockArea
    plx
    rts

    ;; The file is open: reads its size.
    GetSize:
    jsr UnlockFiles
    jsr UnlockArea
    jsr GetFileSize
    lda FilePointer
    sta GetFont::FileSize
    bcs Fail
    jsr LockNames

    ; The list has 25 characters of the name at most: for such a name, the length is read from the file.
    ldy #FONT_ENTRY_NAME
    lda [Fonts],y
    tay
    lda [NamesPointer],y
    and #$00FF
    inc a
    sta GetFont::NameSize
    jsr UnlockNames
    lda GetFont::NameSize
    cmp #LONGEST_NAME + 1
    bne SetPlace
    tdc
    clc
    adc #GetFont::NameSize
    sta FilePointer
    stz FilePointer + 2
    lda #2
    sta FileCount
    stz FileCount + 2
    jsr ReadFile
    bcs Fail
    lda GetFont::NameSize
    and #$00FF
    inc a
    sta GetFont::NameSize

    ;; Goes to the place after the name.
    SetPlace:
    sec
    lda GetFont::FileSize
    sbc GetFont::NameSize
    sta GetFont::FontSize
    lda GetFont::NameSize
    sta FilePointer
    stz FilePointer + 2
    jsr SetFilePlace
    bcs Fail
    clc
    rts

    ;; Ends with an error.
    Fail:
    phx
    jsr CloseFile
    plx
    sec
    rts
.endproc

;; InstallWithStats: does what <InstallFont> does, and puts the ID and the status of the font that it took in the
;; program's record. The status is the one from before the call.
;; Out: A = the error or 0, carry = set for an error
.proc InstallWithStats
    ;; The pointer to the record.
    Record = $09

    ;; <SCALE_NEVER> to take the font that fits best as it is.
    ScaleWord = $0D

    ;; The font's family.
    Family = $0F

    ;; The font's style, and in the high byte its size.
    Style = $11

    ;; The family, the style and the size of the port's font.
    FontLore = $A0

    ;; The error of <InstallFont>, or 0.
    Error = $A6

    phd
    tcd
    lda ScaleWord,s
    tax
    lda Family,s
    tay
    lda Style,s
    pha
    phy
    phx
    jsl FIRMWARE_BANK + InstallWithPage
    sta Error
    pha
    pea 0
    tdc
    clc
    adc #FontLore
    pha
    pea 6
    ldx #TOOL_GET_FONT_LORE
    jsl ToolDispatcher
    pla
    lda Record,s
    sta Source
    lda Record + 2,s
    sta Source + 2
    lda FontLore
    sta [Source]
    lda FontLore + 4
    and #$00FF
    xba
    sta FontLore + 4
    lda FontLore + 2
    and #$00FF
    ora FontLore + 4
    ldy #2
    sta [Source],y
    lda StatusBefore
    ldy #4
    sta [Source],y
    ldx Error
    bne Fail
    ldy #10
    clc
    ldy #10
    jml EndCallWithoutError

    ;; Ends with the error.
    Fail:
    ldy #10
    sec
    jml EndCallWithPage
.endproc

;; Has <InstallFont> install a font, as a call with an address on the stack.
.proc InstallWithPage
    tdc
    jsl FIRMWARE_BANK + InstallFont
    rtl
.endproc
