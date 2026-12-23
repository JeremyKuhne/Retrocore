; retrocore: style=strict
;; What the calls share: the operating system's calls, the blocks, the entries of the lists, and the ends of the
;; calls.

;; Makes a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc MakeFile
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_CREATE
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Opens a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc OpenFile
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_OPEN
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Reads from a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc ReadFile
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_READ
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Writes to a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc WriteFile
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_WRITE
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Closes a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc CloseFile
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_CLOSE
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Sets the place in a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc SetFilePlace
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_SET_MARK
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Reads the size of a file, into <FilePointer>.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc GetFileSize
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_GET_END
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Sets the end of a file to <FilePointer>.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
.proc SetFileEnd
    pea 0
    tdc
    clc
    adc #FileNumber
    pha
    pea SYSTEM_SET_END
    jsl SystemStackEntry
    tax
    rts
.endproc

;; Reads the entry of the fonts' folder that the work area's parameters ask for.
;; Out: carry = set for an error in A
.proc ReadEntry
    pei (Area + 2)
    pei (Area)
    pea SYSTEM_GET_ENTRY
    jsl SystemStackEntry
    rts
.endproc

;; Makes a block that belongs to the program.
;; In: A = the bytes
;; Out: A = the low word of the handle, X = its high word or the error, carry = set for an error
.proc MakeBlock
    ldy #0
    phy
    phy
    phy
    pha
    pei (User)
    phy
    phy
    phy
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc Made
    tax
    pla
    pla
    rts

    ;; Returns the handle.
    Made:
    pla
    plx
    rts
.endproc

;; Loads the handle of an entry's font.
;; Out: zero = set when it has none
.proc GetFontHandle
    ldy #FONT_ENTRY_HANDLE
    lda [Fonts],y
    sta FontHandle
    iny
    iny
    lda [Fonts],y
    sta FontHandle + 2
    ora FontHandle
    rts
.endproc

;; Checks whether the font's block is still in memory.
;; Out: zero = set when it was purged
.proc CheckBlock
    lda [FontHandle]
    ldy #2
    ora [FontHandle],y
    rts
.endproc

;; Checks the ID of a font. A family of 0 becomes the system font's, and with a style and a size of 0 these do too.
;; In: Y = the family, A = the style, and in the high byte the size
;; Out: A = the style and the size, Y = the family, X = the error, carry = set for an error
.proc CheckID
    cpy #$FFFF
    bne CheckFamily
    ldx #ERROR_BAD_FAMILY
    sec
    rts

    ;; Is it the system font's family?
    CheckFamily:
    cpy #0
    bne CheckSize
    ldy SystemFamily
    cmp #0
    bne CheckSize
    lda SystemStyle
    clc
    rts

    ;; Is the size 0?
    CheckSize:
    pha
    and #$FF00
    bne Valid
    pla
    ldx #ERROR_BAD_SIZE
    sec
    rts

    ;; The ID is valid.
    Valid:
    pla
    clc
    rts
.endproc

;; Compares an entry's ID with the system font's.
;; Out: zero = set for the system font
.proc IsSystemFont
    lda [Fonts]
    cmp SystemFamily
    bne Exit
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    cmp SystemStyle

    ;; Returns.
    Exit:
    rts
.endproc

;; Copies a family's name, or as much of it as the list takes.
;; In: Source = the pointer to the name, NamesPointer = the place for it
.proc CopyFamilyName
    lda [Source]
    and #$00FF
    cmp #LONGEST_NAME + 1
    bcc Copy
    lda #LONGEST_NAME

    ;; The length is right.
    Copy:
    pha
    tay
    dey

    ;; Copies a word, from the end.
    CopyWord:
    lda [Source],y
    sta [NamesPointer],y
    dey
    beq CopyWord
    dey
    bpl CopyWord
    lda [NamesPointer]
    and #$FF00
    ora 1,s
    sta [NamesPointer]
    pla
    rts
.endproc

;; Makes the path of the file whose name <Files> points to.
.proc MakeFontPath
    lda Area
    clc
    adc #AREA_PATH_FILE
    sta Source
    lda Area + 2
    adc #0
    sta Source + 2
    lda [Files]
    and #$00FF
    tay
    clc
    adc #FOLDER_PATH_LENGTH + 1
    pha
    dey

    ;; Copies a word of the name, from the end.
    CopyWord:
    lda [Files],y
    sta [Source],y
    dey
    dey
    bpl CopyWord

    ; The slash goes where the name's length was.
    ldy #AREA_PATH_FILE
    lda [Area],y
    and #$FF00
    ora #'/'
    sta [Area],y
    ldy #AREA_PATH
    lda [Area],y
    and #$FF00
    ora 1,s
    sta [Area],y
    pla
    rts
.endproc

;; Makes a font the port's: QuickDraw II gets the font, enough room to draw its characters, and its ID, style and
;; size.
;; In: FontHandle = the handle, FontPointer = the pointer to the font, Fonts = the pointer to its entry
.proc SetPortFont
    pei (FontHandle + 2)
    pei (FontHandle)
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    ldy #FONT_VERSION
    lda [FontPointer],y
    cmp #$0100
    beq RomFont
    ldy #FONT_REACH
    lda [FontPointer],y
    bra SetRoom

    ;; The font's record is of version $0100, which has no reach: takes the one of the ROM's font. It is 0 when the
    ;; lists came from their file, a bug of Apple's: only <BuildLists> stores it.
    RomFont:
    lda RomReach

    ;; The parameters are the width and the height.
    SetRoom:
    pha
    clc
    lda [FontPointer]
    asl a
    adc #FONT_BOX_HEIGHT
    tay
    lda [FontPointer],y
    pha
    ldx #TOOL_INFLATE_TEXT_BUFFER
    jsl ToolDispatcher
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    pha
    lda [Fonts]
    pha
    ldx #TOOL_SET_FONT_ID
    jsl ToolDispatcher
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$00FF
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$FF00
    xba
    pha
    ldx #TOOL_SET_TEXT_SIZE
    jsl ToolDispatcher
    rts
.endproc

;; Goes on with the next file's name.
.proc NextFile
    lda [Files]
    and #$0F
    inc a
    clc
    adc Files
    sta Files
    lda Files + 2
    adc #0
    sta Files + 2
    rts
.endproc

;; Goes on with the next entry of the list of fonts.
.proc NextFont
    clc
    lda Fonts
    adc #FONT_ENTRY_BYTES
    sta Fonts
    lda Fonts + 2
    adc #0
    sta Fonts + 2
    rts
.endproc

;; Goes on with the next entry of the list of families.
.proc NextFamily
    clc
    lda Families
    adc #FAMILY_BYTES
    sta Families
    lda Families + 2
    adc #0
    sta Families + 2
    rts
.endproc

;; Goes on with the next family's name.
.proc NextName
    lda [NamesPointer]
    and #$00FF
    inc a
    clc
    adc NamesPointer
    sta NamesPointer
    lda NamesPointer + 2
    adc #0
    sta NamesPointer + 2
    rts
.endproc

;; Goes on with the next member of the list of families.
.proc NextMember
    clc
    lda MembersPointer
    adc #MEMBER_BYTES
    sta MembersPointer
    lda MembersPointer + 2
    adc #0
    sta MembersPointer + 2
    rts
.endproc

;; Goes on with the next family's number in the menu's order.
.proc NextMenuNumber
    clc
    lda MenuPointer
    adc #2
    sta MenuPointer
    lda MenuPointer + 2
    adc #0
    sta MenuPointer + 2
    rts
.endproc

;; Locks the files' names, and loads the pointer.
.proc LockFiles
    ldx #FilesHandle
    jmp LockBlock
.endproc

;; Unlocks the files' names.
.proc UnlockFiles
    ldx #FilesHandle
    jmp UnlockBlock
.endproc

;; Locks the list of fonts, and loads the pointer.
.proc LockFonts
    ldx #FontsHandle
    jmp LockBlock
.endproc

;; Unlocks the list of fonts.
.proc UnlockFonts
    ldx #FontsHandle
    jmp UnlockBlock
.endproc

;; Locks the list of families, and loads the pointer.
.proc LockFamilies
    ldx #FamiliesHandle
    jmp LockBlock
.endproc

;; Unlocks the list of families.
.proc UnlockFamilies
    ldx #FamiliesHandle
    jmp UnlockBlock
.endproc

;; Locks the families' names, and loads the pointer.
.proc LockNames
    ldx #NamesHandle
    jmp LockBlock
.endproc

;; Unlocks the families' names, unless there is a menu, whose items point to them.
.proc UnlockNames
    lda HasMenu
    beq Unlock
    rts

    ;; There is none.
    Unlock:
    ldx #NamesHandle
    jmp UnlockBlock
.endproc

;; Locks the font, and loads the pointer.
.proc LockFont
    ldx #FontHandle
    jmp LockBlock
.endproc

;; Unlocks the font.
.proc UnlockFont
    ldx #FontHandle
    jmp UnlockBlock
.endproc

;; Locks the buffer, and loads the pointer.
.proc LockBuffer
    ldx #BufferHandle
    jmp LockBlock
.endproc

;; Unlocks the buffer. Nothing calls it.
.proc UnlockBuffer
    ldx #BufferHandle
    jmp UnlockBlock
.endproc

;; Locks the members of the list of families, and loads the pointer.
.proc LockMembers
    ldx #MembersHandle
    jmp LockBlock
.endproc

;; Unlocks the members of the list of families.
.proc UnlockMembers
    ldx #MembersHandle
    jmp UnlockBlock
.endproc

;; Locks the families' numbers in the menu's order, and loads the pointer.
.proc LockMenu
    ldx #MenuHandle
    jmp LockBlock
.endproc

;; Unlocks the families' numbers in the menu's order.
.proc UnlockMenu
    ldx #MenuHandle
    jmp UnlockBlock
.endproc

;; Locks the work area, and loads the pointer.
.proc LockArea
    ldx #AreaHandle
    jmp LockBlock
.endproc

;; Unlocks the work area.
.proc UnlockArea
    ldx #AreaHandle
    jmp UnlockBlock
.endproc

;; Locks a block, and stores the pointer to it <POINTERS> bytes after its handle.
;; In: X = the place of the handle in the direct page
.proc LockBlock
    lda 0,x
    sta Work
    lda 2,x
    sta Work + 2
    ldy #HANDLE_ATTRIBUTES
    lda [Work],y
    ora #ATTRIBUTE_LOCKED
    sta [Work],y
    lda [Work]
    sta POINTERS,x
    ldy #2
    lda [Work],y
    sta POINTERS + 2,x
    rts
.endproc

;; Unlocks a block.
;; In: X = the place of the handle in the direct page
.proc UnlockBlock
    lda 0,x
    sta Work
    lda 2,x
    sta Work + 2
    ldy #HANDLE_ATTRIBUTES
    lda [Work],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [Work],y
    rts
.endproc

;; Ends a call without parameters and without an error.
;; Out: A = 0, carry = clear
.proc EndPlain
    ldy #0
    jml EndPlainCall
.endproc

;; Ends a call with 4 bytes of parameters, without an error.
;; Out: A = 0, carry = clear
.proc EndWithTwoWords
    ldy #4
    jml EndCallWithoutError
.endproc

;; Ends a call with 4 bytes of parameters.
;; In: X = the error
;; Out: A = the error, carry = set for an error
.proc FailWithTwoWords
    ldy #4
    jml EndCallWithPage
.endproc

;; Ends a call with 6 bytes of parameters, without an error.
;; Out: A = 0, carry = clear
.proc EndWithThreeWords
    ldy #6
    jml EndCallWithoutError
.endproc

;; Ends a call with 6 bytes of parameters.
;; In: X = the error
;; Out: A = the error, carry = set for an error
.proc FailWithThreeWords
    ldy #6
    jml EndCallWithPage
.endproc

;; Adds a font of <ScaleFont> to the list, and makes it the port's.
;; In: A = the low word of its handle, X = its high word
;; Out: carry = clear
;;
;; It doesn't come back when the list can't grow, a bug of Apple's: it takes 4 bytes more off the stack than it has
;; there, its return address among them.
.proc AddScaledFont
    ;; The bytes of the list with the new font.
    NewSize = $BC

    sta FontHandle
    stx FontHandle + 2
    jsr LockFont
    jsr UnlockFonts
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
    jsr LockFonts
    pla
    plx
    plx
    sec
    rtl

    ;; The list has room: stores the font at its end.
    Store:
    jsr LockFonts
    clc
    lda Fonts
    adc FontsSize
    sta Fonts
    lda Fonts + 2
    adc #0
    sta Fonts + 2
    ldy #FONT_FAMILY
    lda [FontPointer],y
    sta [Fonts]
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
    lda InstallFont::FoundStatus
    and #STATUS_PROGRAM_FONT + STATUS_PROGRAM_FAMILY
    ora #STATUS_NOT_ON_DISK + STATUS_UNREAL + STATUS_LOADED
    ldy #FONT_ENTRY_STATUS
    sta [Fonts],y
    lda InstallFont::FoundName
    ldy #FONT_ENTRY_NAME
    sta [Fonts],y
    lda #0
    ldy #FONT_ENTRY_FILE
    sta [Fonts],y
    lda FontHandle
    ldy #FONT_ENTRY_HANDLE
    sta [Fonts],y
    lda FontHandle + 2
    iny
    iny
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
    clc
    rtl
.endproc
