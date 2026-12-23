; retrocore: style=strict
;; The calls that start and end the Font Manager, with the lists of the fonts: from the file FONT.LISTS while it is
;; right, and otherwise from the fonts' files.

;; FMBootInit: does nothing.
;; Out: A = 0, carry = clear
.proc FMBootInit
    jmp EndPlain
.endproc

;; FMStartUp: makes the lists of the fonts and of their families. It reads the file FONT.LISTS, and checks the names
;; and the dates of the files in the fonts' folder against it. If anything differs, it reads all the fonts' files, and
;; writes the lists.
;;
;; The routines that make a block return NewHandle's error in X, but this call takes it from A, where the handle's
;; high word is by then.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error in A
.proc FMStartUp
    ;; The tool set's direct page. The tool set is not active yet.
    Page = $09

    ;; The program's user ID.
    ProgramUser = $0B

    cmp #0
    beq ClearNow
    ldx #ERROR_STARTED
    ldy #4
    jml EndCall

    ;; Clears the direct page.
    ClearNow:
    phd
    lda Page,s
    tcd
    ldx #$FE

    ;; Clears a word.
    ClearWord:
    stz Work,x
    dex
    dex
    bpl ClearWord
    lda ProgramUser,s
    sta User
    jsr MakeWorkArea
    bcc MakeBuffer
    tax
    jmp FailWithTwoWords

    ;; The work area is there.
    MakeBuffer:
    lda #BUFFER_BYTES
    jsr MakeBlock
    bcc MakeLists
    sta Error
    brl FailWithArea

    ;; The buffer is there.
    MakeLists:
    sta BufferHandle
    stx BufferHandle + 2
    jsr LockBuffer
    jsr AllocateLists
    bcc OpenLists
    sta Error
    brl FailWithBuffer

    ;; The blocks for the lists are there.
    OpenLists:
    jsr OpenListsFile
    bcc HasFile
    jsr OpenFolder
    bcc Rebuild
    sta Error
    brl FailWithLists

    ;; The file with the lists was there.
    HasFile:
    jsr OpenFolder
    bcc Check
    sta Error
    brl FailWithLists

    ;; The folder is open: is the file right?
    Check:
    jsr CheckLists
    bcc Use

    ;; Makes the lists from the files.
    Rebuild:
    jsr ReadFolder
    bcc Read
    brl FailWithFolder

    ;; Reads the fonts' files.
    Read:
    jsr BuildLists
    bcc Write
    sta Error
    brl FailWithFolder

    ;; Writes the lists to the file.
    Write:
    jsr WriteLists
    bra Finish

    ;; The file is right, and has the lists.
    Use:
    jsr ReadLists
    bcc Finish
    sta Error
    brl FailWithFolder

    ;; Closes the files, disposes of the buffer and the dates, and has the tool set be active.
    Finish:
    jsr CloseListsFile
    jsr CloseFolder
    jsr UnlockArea
    pei (BufferHandle + 2)
    pei (BufferHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (DatesHandle + 2)
    pei (DatesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda Page,s
    pea 0
    pea FONT_TOOL_SET
    pea 0
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    jmp EndWithTwoWords

    ;; Ends with an error, once the folder is open. An error of <ReadFolder> is lost, a bug of Apple's: the call gives
    ;; 0 or an older error, without its lists.
    FailWithFolder:
    jsr CloseFolder

    ;; Ends with an error, once the file with the lists is open.
    FailWithLists:
    jsr CloseListsFile
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (DatesHandle + 2)
    pei (DatesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends with an error, once the buffer is there.
    FailWithBuffer:
    pei (BufferHandle + 2)
    pei (BufferHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends with an error, once the work area is there.
    FailWithArea:
    pei (AreaHandle + 2)
    pei (AreaHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    ldx Error
    jmp FailWithTwoWords
.endproc

;; Makes the lists, with the ROM's font as the first and then from the start of each font's file.
;; Out: carry = set for an error in A
.proc BuildLists
    jsr LockFonts
    jsr LockFamilies
    jsr LockNames
    jsr LockFiles
    jsr KeepStarts
    pea 0
    tdc
    clc
    adc #RomFont
    pha
    ldx #TOOL_GET_ROM_FONT
    jsl ToolDispatcher
    lda RomFont + 14
    sta RomReach
    lda RomFont
    sta [Families]
    sta [Fonts]
    sta SystemFamily
    lda RomFont + 4
    xba
    ora RomFont + 2
    ldy #FONT_ENTRY_STYLE
    sta [Fonts],y
    sta SystemStyle
    lda #0
    sta [Families],y

    ; The first family's name is at the start of the names, and the first file name at the start of theirs.
    iny
    iny
    sta [Families],y
    sta [Fonts],y
    iny
    iny
    sta [Fonts],y
    iny
    iny
    lda #1
    sta [Fonts],y

    ; A family without a plain font isn't a base family.
    lda RomFont + 2
    beq StoreRom
    lda #STATUS_NOT_ON_DISK
    ldy #FAMILY_STATUS
    sta [Families],y

    ;; Stores the ROM font's handle, and the name of its family.
    StoreRom:
    ldy #FONT_ENTRY_HANDLE
    lda RomFont + 6
    sta [Fonts],y
    iny
    iny
    lda RomFont + 8
    sta [Fonts],y
    lda RomFont + 10
    sta Source
    lda RomFont + 12
    sta Source + 2
    jsr CopyFamilyName
    jsr NextFont
    jsr NextFamily
    jsr NextName
    jsr NextFile
    stz Index
    lda #1
    sta FamilyCount
    sta FontCount
    lda FileFonts
    bne ReadNext
    brl Finish

    ;; Reads the start of the next file: the family's name with its length, and then the font.
    ReadNext:
    jsr MakeFontPath
    lda Area
    clc
    adc #AREA_PATH
    sta FilePointer
    lda Area + 2
    adc #0
    sta FilePointer + 2
    jsr OpenFile
    bcc ReadStart
    rts

    ;; The file is open.
    ReadStart:
    lda #BUFFER_BYTES
    sta FileCount
    lda #0
    sta FileCount + 2
    lda Buffer
    sta FilePointer
    lda Buffer + 2
    sta FilePointer + 2
    jsr ReadFile
    bcc AddFont
    rts

    ;; Adds the font to the list of fonts.
    AddFont:
    sec
    lda Files
    sbc FilesStart
    ldy #FONT_ENTRY_FILE
    sta [Fonts],y

    ; The font's record is after the name.
    lda [Buffer]
    and #$00FF
    inc a
    inc a
    inc a
    tay
    lda [Buffer],y
    sta [Fonts]
    iny
    iny
    lda [Buffer],y
    and #$FF
    pha
    iny
    iny
    lda [Buffer],y
    and #$00FF
    xba
    ora 1,s
    ldy #FONT_ENTRY_STYLE
    sta [Fonts],y
    pla

    ; The font isn't in memory.
    lda #0
    ldy #FONT_ENTRY_STATUS
    sta [Fonts],y
    iny
    iny
    sta [Fonts],y
    iny
    iny
    sta [Fonts],y

    ; Is the family known?
    ldx #0
    ldy #0

    ;; Compares the next family's number.
    CompareFamily:
    lda [FamiliesStart],y
    cmp [Fonts]
    beq Known
    tya
    clc
    adc #FAMILY_BYTES
    tay
    inx
    cpx FamilyCount
    bne CompareFamily
    bra NewFamily

    ;; It is: the font has the family's name.
    Known:
    iny
    iny
    phy
    lda [FamiliesStart],y
    ldy #FONT_ENTRY_NAME
    sta [Fonts],y
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    ply
    and #$00FF
    bne EndFamily
    iny
    iny

    ; A plain font makes it a base family.
    lda #0
    sta [FamiliesStart],y

    ;; The family is right.
    EndFamily:
    brl EndFile

    ;; The family is new: adds it, with its name.
    NewFamily:
    sec
    lda NamesPointer
    sbc NamesStart
    ldy #FAMILY_NAME
    sta [Families],y
    ldy #FONT_ENTRY_NAME
    sta [Fonts],y
    lda Buffer
    sta Source
    lda Buffer + 2
    sta Source + 2
    jsr CopyFamilyName
    lda [Fonts]
    sta [Families]
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$00FF
    beq StoreFamily
    lda #STATUS_NOT_ON_DISK

    ;; Stores the family's status.
    StoreFamily:
    ldy #FAMILY_STATUS
    sta [Families],y
    inc FamilyCount
    jsr NextName
    jsr NextFamily

    ;; Closes the file.
    EndFile:
    jsr CloseFile
    bcc CountFile
    rts

    ;; Goes on with the next file's name.
    CountFile:
    jsr NextFile
    jsr NextFont
    inc FontCount
    inc Index
    lda Index
    cmp FileFonts
    beq Finish
    brl ReadNext

    ;; Has the lists' blocks take only the room that they need.
    Finish:
    jsr UnlockFonts
    jsr UnlockFamilies
    jsr UnlockNames
    jsr UnlockFiles
    jsr TrimLists
    rts
.endproc

;; Makes room in the lists for the ROM's font and as many fonts as there are files in the folder.
;; In: FolderCount = the number of files
;; Out: carry = set for an error in A
.proc GrowLists
    pea 0
    lda FolderCount
    inc a
    asl a
    sta CountTimes2
    asl a

    ; The files' names have 16 bytes each at most, the names of the families 26, the fonts' entries 14, the families'
    ; entries 6 and the dates 16.
    asl a
    sta CountTimes8
    asl a
    sta CountTimes16
    clc
    lda CountTimes16
    adc CountTimes8
    adc CountTimes2
    pha
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc FilesNames
    rts

    ;; The names of the families have room.
    FilesNames:
    jsr UnlockFiles
    jsr UnlockDates
    pea 0
    lda CountTimes16
    pha
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc FontEntries
    rts

    ;; The files' names have room.
    FontEntries:
    pea 0
    sec
    lda CountTimes16
    sbc CountTimes2
    pha
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc FamilyEntries
    rts

    ;; The list of fonts has room.
    FamilyEntries:
    pea 0
    sec
    lda CountTimes8
    sbc CountTimes2
    pha
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc FileDates
    rts

    ;; The list of families has room.
    FileDates:
    pea 0
    lda CountTimes16
    pha
    pei (DatesHandle + 2)
    pei (DatesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    rts
.endproc

;; Has each list's block take only the room that it needs, and stores the lists' sizes.
.proc TrimLists
    sec
    lda Files
    sbc FilesStart
    sta FilesSize
    pea 0
    pha
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    sec
    lda NamesPointer
    sbc NamesStart
    sta NamesSize
    pea 0
    pha
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    sec
    lda Families
    sbc FamiliesStart
    sta FamiliesSize
    pea 0
    pha
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    sec
    lda Fonts
    sbc FontsStart
    sta FontsSize
    pea 0
    pha
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    rts
.endproc

;; Stores the pointers to the starts of the lists.
.proc KeepStarts
    ldx #14

    ;; Copies a word.
    CopyWord:
    lda Files,x
    sta FilesStart,x
    dex
    dex
    bpl CopyWord
    rts
.endproc

;; Opens the fonts' folder.
;; Out: carry = set for an error in A
.proc OpenFolder
    ldy #AREA_PATH
    lda [Area],y
    and #$FF00
    ora #FOLDER_PATH_LENGTH
    sta [Area],y
    lda Area
    clc
    adc #AREA_PATH
    sta FilePointer
    lda Area + 2
    adc #0
    sta FilePointer + 2
    jsr OpenFile
    bcc Keep
    rts

    ;; Stores its reference number.
    Keep:
    lda FileNumber
    sta Folder
    rts
.endproc

;; Finds the fonts' files in the folder, and stores their names and their dates. The ROM's font is the first, with a
;; name of one zero byte and dates of 0.
;; Out: carry = set for an error in A
.proc ReadFolder
    lda Folder
    sta [Area]

    ; With a base and a displacement of 0, the call gives the number of entries.
    lda #0
    ldy #AREA_BASE
    sta [Area],y
    iny
    iny
    sta [Area],y
    jsr ReadEntry

    ; The next calls go on by one entry.
    lda #1
    ldy #AREA_BASE
    sta [Area],y
    iny
    iny
    sta [Area],y
    bcc Grow
    lda #0
    ldy #AREA_ENTRY
    sta [Area],y

    ;; Makes room for them.
    Grow:
    ldy #AREA_ENTRY
    lda [Area],y
    sta FolderCount
    jsr GrowLists
    bcc FirstFile
    rts

    ;; Stores the name and the dates of the ROM's font.
    FirstFile:
    jsr LockFiles
    jsr LockDates
    lda Dates
    sta DatesStart
    lda Dates + 2
    sta DatesStart + 2
    stz FileFonts
    lda #1
    sta [Files]
    lda #0
    ldy #2
    sta [Files],y
    jsr NextFile
    ldy #14
    lda #0

    ;; Clears a word of the dates.
    ClearDates:
    sta [Dates],y
    dey
    dey
    bpl ClearDates
    jsr NextDates

    ;; Reads the next entry.
    NextEntry:
    jsr ReadEntry
    bcc CheckEntry
    cmp #SYSTEM_ERROR_NO_ENTRY
    beq End
    cmp #SYSTEM_ERROR_BAD_CALL
    beq End
    sec
    rts

    ;; Is it a font's file, of type $C8 and auxiliary type 0?
    CheckEntry:
    ldy #AREA_NAME_LENGTH
    lda [Area],y
    and #$00FF
    sta EntryLength

    ; The length and the name are a string with one byte for the length.
    xba
    sta [Area],y
    ldy #AREA_FILE_TYPE
    lda [Area],y
    and #$00FF
    cmp #FILE_TYPE_FONT
    bne NextEntry
    ldy #AREA_AUXILIARY_TYPE
    lda [Area],y
    bne NextEntry
    iny
    iny
    lda [Area],y
    bne NextEntry
    inc FileFonts
    ldy EntryLength

    ;; Copies a word of the name.
    CopyName:
    lda [EntryName],y
    sta [Files],y
    dey
    beq CopyName
    dey
    bpl CopyName
    jsr NextFile
    ldy #14

    ;; Copies a word of the dates.
    CopyDates:
    lda [EntryDates],y
    sta [Dates],y
    dey
    dey
    bpl CopyDates
    jsr NextDates
    brl NextEntry

    ;; There are no more entries.
    End:
    lda Dates
    sec
    sbc DatesStart
    sta DatesSize
    jsr UnlockFiles
    jsr UnlockDates
    pea 0
    lda DatesSize
    pha
    pei (DatesHandle + 2)
    pei (DatesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    clc
    rts
.endproc

;; Makes the blocks for the lists, with 10 bytes each until their sizes are known.
;; Out: carry = set for an error
.proc AllocateLists
    lda #10
    jsr MakeBlock
    bcc MakeFamilies
    rts

    ;; Makes the next block.
    MakeFamilies:
    sta NamesHandle
    stx NamesHandle + 2
    lda #10
    jsr MakeBlock
    bcc MakeFonts
    sta Error
    bra DisposeNames

    ;; Makes the next block.
    MakeFonts:
    sta FamiliesHandle
    stx FamiliesHandle + 2
    lda #10
    jsr MakeBlock
    bcc MakeFiles
    sta Error
    bra DisposeFamilies

    ;; Makes the next block.
    MakeFiles:
    sta FontsHandle
    stx FontsHandle + 2
    lda #10
    jsr MakeBlock
    bcc MakeDates
    sta Error
    bra DisposeFonts

    ;; Makes the next block.
    MakeDates:
    sta FilesHandle
    stx FilesHandle + 2
    lda #10
    jsr MakeBlock
    bcc Made
    sta Error
    bra DisposeFiles

    ;; All blocks are there.
    Made:
    sta DatesHandle
    stx DatesHandle + 2
    clc
    rts

    ;; Disposes of the blocks that were made.
    DisposeFiles:
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Disposes of the list of fonts.
    DisposeFonts:
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Disposes of the list of families.
    DisposeFamilies:
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Disposes of the names.
    DisposeNames:
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda Error
    sec
    rts
.endproc

;; Closes the fonts' folder.
.proc CloseFolder
    lda Folder
    sta FileNumber
    jsr CloseFile
    rts
.endproc

;; Locks the files' dates, and loads the pointer to them.
.proc LockDates
    ldy #HANDLE_ATTRIBUTES
    lda [DatesHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [DatesHandle],y
    lda [DatesHandle]
    sta Dates
    ldy #2
    lda [DatesHandle],y
    sta Dates + 2
    rts
.endproc

;; Unlocks the files' dates.
.proc UnlockDates
    ldy #HANDLE_ATTRIBUTES
    lda [DatesHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [DatesHandle],y
    rts
.endproc

;; Goes on with the dates of the next file.
.proc NextDates
    lda Dates
    clc
    adc #DATE_BYTES
    sta Dates
    lda Dates + 2
    adc #0
    sta Dates + 2
    rts
.endproc

;; Finds the name of the folder's entry in the list from the file.
;; In: ListedName = the pointer to the first name
;; Out: A = the place of the file, carry = set when it isn't in the list
.proc FindFile
    lda FileFonts
    sta Index
    lda [EntryName]
    and #$00FF
    sta EntryLength

    ;; Compares the next name's length, and then its words from the end.
    Next:
    lda [ListedName]
    and #$00FF
    sta ListedLength
    cmp EntryLength
    bne Other
    dec a
    tay

    ;; Compares a word.
    CompareWord:
    lda [EntryName],y
    cmp [ListedName],y
    bne Other
    dey
    bmi Found
    beq Found
    dey
    bra CompareWord

    ;; It is another file: goes on with the next name.
    Other:
    dec Index
    beq NotFound
    lda ListedLength
    inc a
    clc
    adc ListedName
    sta ListedName
    bcc Again
    inc ListedName + 2

    ;; The pointer is right.
    Again:
    bra Next

    ;; It is this one.
    Found:
    lda FileFonts
    sec
    sbc Index
    clc
    rts

    ;; No name is left.
    NotFound:
    sec
    rts
.endproc

;; Reads the start of the file with the lists, the files' names and the dates, and compares them with the ROM's font
;; and the fonts' folder.
;; Out: carry = set when the file isn't right, which is then empty, or for an error in A, with the file as it was
.proc CheckLists
    lda ListsFile
    sta FileNumber
    lda #LISTS_BYTES
    sta FileCount
    lda #0
    sta FileCount + 2
    lda Buffer
    sta FilePointer
    lda Buffer + 2
    sta FilePointer + 2
    jsr ReadFile
    bcc CheckVersion
    rts

    ;; The start is there. Is it of this version?
    CheckVersion:
    lda [Buffer]
    cmp #LISTS_FILE_VERSION
    beq CheckReserved
    brl Wrong

    ;; Is the next word 0?
    CheckReserved:
    ldy #LISTS_RESERVED
    lda [Buffer],y
    cmp #0
    beq CheckRom
    brl Wrong

    ;; Is it for this ROM's font?
    CheckRom:
    pea 0
    tdc
    clc
    adc #RomFont
    pha
    ldx #TOOL_GET_ROM_FONT
    jsl ToolDispatcher
    lda RomFont
    ldy #LISTS_ROM_FAMILY
    cmp [Buffer],y
    beq CheckStyle
    brl Wrong

    ;; Is its style the same?
    CheckStyle:
    lda RomFont + 2
    ldy #LISTS_ROM_STYLE
    cmp [Buffer],y
    beq CheckSize
    brl Wrong

    ;; Is its size the same?
    CheckSize:
    lda RomFont + 4
    ldy #LISTS_ROM_SIZE
    cmp [Buffer],y
    beq ReadNames
    brl Wrong

    ;; Takes the sizes of the lists from the file, and reads the files' names.
    ReadNames:
    lda RomFont
    sta SystemFamily
    lda RomFont + 4
    xba
    ora RomFont + 2
    sta SystemStyle
    ldy #LISTS_FONTS
    lda [Buffer],y
    sta FontCount
    dec a
    sta FileFonts
    ldy #LISTS_FAMILIES
    lda [Buffer],y
    sta FamilyCount
    ldy #LISTS_FONT_BYTES
    lda [Buffer],y
    sta FontsSize
    ldy #LISTS_FAMILY_BYTES
    lda [Buffer],y
    sta FamiliesSize
    ldy #LISTS_NAME_BYTES
    lda [Buffer],y
    sta NamesSize
    ldy #LISTS_FILE_BYTES
    lda [Buffer],y
    sta FilesSize
    ldy #LISTS_DATE_BYTES
    lda [Buffer],y
    sta DatesSize
    pea 0
    lda FilesSize
    sta FileCount
    pha
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc ReadFiles
    rts

    ;; The names have room.
    ReadFiles:
    jsr LockFiles
    lda Files
    sta FilePointer
    lda Files + 2
    sta FilePointer + 2
    lda ListsFile
    sta FileNumber
    lda #0
    sta FileCount + 2
    jsr ReadFile
    bcc GrowDates
    sta Error
    jsr UnlockFiles
    lda Error
    sec
    rts

    ;; Reads the files' dates.
    GrowDates:
    pea 0
    lda DatesSize
    sta FileCount
    pha
    pei (DatesHandle + 2)
    pei (DatesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc ReadDates
    rts

    ;; The dates have room.
    ReadDates:
    jsr LockDates
    lda Dates
    sta FilePointer
    lda Dates + 2
    sta FilePointer + 2
    lda ListsFile
    sta FileNumber
    lda #0
    sta FileCount + 2
    jsr ReadFile
    bcc CompareFolder
    sta Error
    jsr UnlockFiles
    jsr UnlockDates
    lda Error
    sec
    rts

    ;; Compares the entries of the folder.
    CompareFolder:
    stz Matching
    lda Folder
    ldy #AREA_FOLDER
    sta [Area],y

    ;; Reads the next entry.
    NextEntry:
    jsr ReadEntry
    bcc CheckEntry
    cmp #SYSTEM_ERROR_NO_ENTRY
    beq EndOfFolder
    sec
    rts

    ;; Is it a font's file, of type $C8 and auxiliary type 0?
    CheckEntry:
    ldy #AREA_NAME_LENGTH
    lda [Area],y
    xba
    sta [Area],y
    ldy #AREA_FILE_TYPE
    lda [Area],y
    and #$00FF
    cmp #FILE_TYPE_FONT
    bne NextEntry
    ldy #AREA_AUXILIARY_TYPE
    lda [Area],y
    bne NextEntry
    iny
    iny
    lda [Area],y
    bne NextEntry

    ; Has the folder more fonts than the file?
    lda Matching
    cmp FileFonts
    beq Wrong
    inc Matching

    ; The first name, of the ROM's font, has two bytes.
    lda Files
    clc
    adc #2
    sta ListedName
    lda Files + 2
    bcc Find
    inc a

    ;; Is the file in the list?
    Find:
    sta ListedName + 2
    jsr FindFile
    bcc FindDates
    bra Wrong

    ;; Goes to its dates.
    FindDates:
    ; The first dates are the ROM font's.
    inc a
    asl a
    asl a
    asl a
    asl a
    clc
    adc Dates
    sta Source
    lda Dates + 2
    adc #0
    sta Source + 2
    ldy #14

    ;; Compares a word of the dates.
    CompareDates:
    lda [EntryDates],y
    cmp [Source],y
    beq CompareNext
    brl Wrong

    ;; It is the same.
    CompareNext:
    dey
    dey
    bpl CompareDates
    bra NextEntry

    ;; Has the folder as many fonts as the file?
    EndOfFolder:
    lda Matching
    cmp FileFonts
    bne Wrong
    jsr UnlockFiles
    jsr UnlockDates
    clc
    rts

    ;; The lists aren't right: goes back to the start of the folder, and makes the file empty.
    Wrong:
    jsr UnlockFiles
    jsr UnlockDates
    lda Folder
    sta FileNumber
    stz FilePointer + 2
    stz FilePointer
    jsr SetFilePlace
    lda ListsFile
    sta FileNumber
    jsr SetFilePlace
    lda ListsFile
    sta FileNumber
    jsr SetFileEnd
    lda #0
    sec
    rts
.endproc

;; Makes the work area.
;; Out: carry = set for an error in X
.proc MakeWorkArea
    lda #WORK_AREA_BYTES
    jsr MakeBlock
    bcc Copy
    rts

    ;; Copies the template.
    Copy:
    sta AreaHandle
    stx AreaHandle + 2
    jsr LockArea
    lda #WorkAreaTemplate & $FFFF
    sta Source
    lda #FIRMWARE_BANK >> 16
    sta Source + 2
    ldy #WORK_AREA_BYTES - 2

    ;; Copies a word.
    CopyWord:
    lda [Source],y
    sta [Area],y
    dey
    bmi SetPointers
    dey
    bra CopyWord

    ;; Stores the pointers to places in it.
    SetPointers:
    lda Area
    clc
    adc #AREA_NAME_ROOM
    sta Source
    ldy #AREA_NAME_POINTER
    sta [Area],y
    lda Area + 2
    bcc SetRoom
    inc a

    ;; The pointer to the room for a name is right.
    SetRoom:
    sta Source + 2
    iny
    iny
    sta [Area],y
    lda Source
    clc
    adc #AREA_NAME_LENGTH + 1 - AREA_NAME_ROOM
    sta EntryName
    lda Source + 2
    bcc SetName
    inc a

    ;; The pointer to a name is right.
    SetName:
    sta EntryName + 2
    lda Area
    clc
    adc #AREA_DATES
    sta EntryDates
    lda Area + 2
    bcc SetDates
    inc a

    ;; The pointer to the dates is right.
    SetDates:
    sta EntryDates + 2
    rts
.endproc

;; Opens the file with the lists, or makes an empty one.
;; Out: carry = set for an error in A, or with 0 in A for a new file
.proc OpenListsFile
    lda Area
    clc
    adc #AREA_LISTS_FILE
    sta Files
    lda Area + 2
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
    bcc Opened
    cmp #SYSTEM_ERROR_NOT_FOUND
    beq Make
    sec
    rts

    ;; Stores its reference number.
    Opened:
    lda FileNumber
    sta ListsFile
    clc
    rts

    ;; Makes the file.
    Make:
    ; The parameters are the pointer to the path, the rights, the type, the auxiliary type, the kind of storage, the
    ; date and the time.
    lda Area
    clc
    adc #AREA_PATH
    sta FileNumber
    lda Area + 2
    adc #0
    sta FilePointer
    lda #FILE_ACCESS
    sta FilePointer + 2
    lda #FILE_TYPE_BINARY
    sta FileCount
    lda #0
    sta FileCount + 2
    sta FileDone
    sta FileMade
    sta FileMade + 2
    lda #1
    sta FileDone + 2
    jsr MakeFile
    bcc OpenNew
    rts

    ;; Opens it.
    OpenNew:
    lda Area
    clc
    adc #AREA_PATH
    sta FilePointer
    lda Area + 2
    adc #0
    sta FilePointer + 2
    jsr OpenFile
    bcc New
    rts

    ;; Stores its reference number.
    New:
    lda FileNumber
    sta ListsFile
    lda #0
    sec
    rts
.endproc

;; Reads the lists from the file.
;; Out: carry = set for an error in A
.proc ReadLists
    pea 0
    lda FontsSize
    pha
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc GrowFamilies
    rts

    ;; The list of fonts has room.
    GrowFamilies:
    pea 0
    lda FamiliesSize
    pha
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc GrowNames
    rts

    ;; The list of families has room.
    GrowNames:
    pea 0
    lda NamesSize
    pha
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc Read
    rts

    ;; All have room: reads them.
    Read:
    jsr LockFonts
    jsr LockFamilies
    jsr LockNames
    lda ListsFile
    sta FileNumber
    lda Fonts
    sta FilePointer
    lda Fonts + 2
    sta FilePointer + 2
    stz FileCount + 2
    lda FontsSize
    sta FileCount
    jsr ReadFile
    bcs Exit
    lda Families
    sta FilePointer
    lda Families + 2
    sta FilePointer + 2
    lda FamiliesSize
    sta FileCount
    jsr ReadFile
    bcs Exit
    lda NamesPointer
    sta FilePointer
    lda NamesPointer + 2
    sta FilePointer + 2
    lda NamesSize
    sta FileCount
    jsr ReadFile
    bcs Exit

    ; The first entry gets the handle of the ROM's font.
    lda RomFont + 6
    ldy #FONT_ENTRY_HANDLE
    sta [Fonts],y
    lda RomFont + 8
    iny
    iny
    sta [Fonts],y
    jsr UnlockFonts
    jsr UnlockFamilies
    jsr UnlockNames
    clc
    rts

    ;; Returns.
    Exit:
    rts
.endproc

;; Closes the file with the lists.
.proc CloseListsFile
    lda ListsFile
    sta FileNumber
    jsr CloseFile
    rts
.endproc

;; Writes the lists to the file.
;; Out: carry = set for an error in A
.proc WriteLists
    lda #LISTS_FILE_VERSION
    sta [Buffer]
    lda #0
    ldy #LISTS_RESERVED
    sta [Buffer],y
    lda RomFont
    ldy #LISTS_ROM_FAMILY
    sta [Buffer],y
    lda RomFont + 2
    ldy #LISTS_ROM_STYLE
    sta [Buffer],y
    lda RomFont + 4
    ldy #LISTS_ROM_SIZE
    sta [Buffer],y
    lda FontCount
    ldy #LISTS_FONTS
    sta [Buffer],y
    lda FamilyCount
    ldy #LISTS_FAMILIES
    sta [Buffer],y
    lda FontsSize
    ldy #LISTS_FONT_BYTES
    sta [Buffer],y
    lda FamiliesSize
    ldy #LISTS_FAMILY_BYTES
    sta [Buffer],y
    lda NamesSize
    ldy #LISTS_NAME_BYTES
    sta [Buffer],y
    lda FilesSize
    ldy #LISTS_FILE_BYTES
    sta [Buffer],y
    lda DatesSize
    ldy #LISTS_DATE_BYTES
    sta [Buffer],y
    lda ListsFile
    sta FileNumber
    stz FileCount + 2
    lda #LISTS_BYTES
    sta FileCount
    lda Buffer
    sta FilePointer
    lda Buffer + 2
    sta FilePointer + 2
    jsr WriteFile
    bcc WriteFiles
    rts

    ;; The start is written.
    WriteFiles:
    lda FilesSize
    sta FileCount
    lda FilesStart
    sta FilePointer
    lda FilesStart + 2
    sta FilePointer + 2
    jsr WriteFile
    bcc WriteDates
    rts

    ;; The files' names are written.
    WriteDates:
    lda DatesSize
    sta FileCount
    lda DatesStart
    sta FilePointer
    lda DatesStart + 2
    sta FilePointer + 2
    jsr WriteFile
    bcc WriteFonts
    rts

    ;; The dates are written.
    WriteFonts:
    lda FontsSize
    sta FileCount
    lda FontsStart
    sta FilePointer
    lda FontsStart + 2
    sta FilePointer + 2
    jsr WriteFile
    bcc WriteFamilies
    rts

    ;; The list of fonts is written.
    WriteFamilies:
    lda FamiliesSize
    sta FileCount
    lda FamiliesStart
    sta FilePointer
    lda FamiliesStart + 2
    sta FilePointer + 2
    jsr WriteFile
    bcc WriteNames
    rts

    ;; The list of families is written.
    WriteNames:
    lda NamesSize
    sta FileCount
    lda NamesStart
    sta FilePointer
    lda NamesStart + 2
    sta FilePointer + 2
    jsr WriteFile
    rts
.endproc

;; FMShutDown: makes the ROM's font the system font, disposes of the fonts that it loaded or scaled from those, has
;; the ones that a program added or that were scaled from such fonts be purgeable, and disposes of the lists.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
.proc FMShutDown
    ;; The number of the font.
    Index = $A0

    phd
    tcd
    bne Stop
    ldx #ERROR_NOT_STARTED
    ldy #0
    jml EndCallWithPage

    ;; The tool set is active.
    Stop:
    jsr LockFonts
    ldy #FONT_ENTRY_HANDLE + 2
    lda [Fonts],y
    pha
    dey
    dey
    lda [Fonts],y
    pha
    ldx #TOOL_SET_SYS_FONT
    jsl ToolDispatcher
    stz Index
    bra Count

    ;; The next font: has it a block?
    NextBlock:
    jsr GetFontHandle
    beq Count

    ; The parameters for either call.
    pea 3
    lda FontHandle + 2
    pha
    lda FontHandle
    pha
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_PROGRAM_FONT
    bne Purge
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pla
    bra Count

    ;; The program's font stays, and becomes purgeable.
    Purge:
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher

    ;; Goes on with the next font.
    Count:
    jsr NextFont
    inc Index
    lda Index
    cmp FontCount
    bne NextBlock
    jsr UnlockFonts
    pei (FilesHandle + 2)
    pei (FilesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (FontsHandle + 2)
    pei (FontsHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (FamiliesHandle + 2)
    pei (FamiliesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (NamesHandle + 2)
    pei (NamesHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pei (AreaHandle + 2)
    pei (AreaHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda HasMenu
    beq End
    pei (MenuHandle + 2)
    pei (MenuHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Has the tool set not be active any more.
    End:
    pea 0
    pea FONT_TOOL_SET
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    ldy #0
    jml EndCallWithoutError
.endproc

;; FMVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
.proc FMVersion
    ;; The version.
    Result = $07

    lda #$0300
    sta Result,s
    jmp EndPlain
.endproc

;; FMReset: does nothing while the tool set isn't active, and returns an error otherwise.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
.proc FMReset
    cmp #0
    beq Exit
    ldx #ERROR_RESET
    ldy #0
    jml EndCall

    ;; Ends without an error.
    Exit:
    jmp EndPlain
.endproc

;; FMStatus: puts the tool set's work area in the caller's result. It is 0 for a tool set that isn't active.
;; In: A = the tool set's work area
;; Out: A = 0, carry = clear
.proc FMStatus
    ;; Not 0 if the tool set is active.
    Result = $07

    sta Result,s
    jmp EndPlain
.endproc
