; retrocore: style=strict
;; <Initialize>, which takes memory from SOS, opens SYSTEM.PASCAL, sets up the p-machine and starts the system.

; What Initialize asks SOS for.

;; The SOS segment identification for <SystemFileBuffer>.
BUFFER_SEGMENT_ID = $16

;; The size of <SystemFileBuffer>, in pages: what SOS's open wants for a file's buffer.
BUFFER_PAGES = 4

;; The bank number SOS gives pages $00-$1F, which are always switched in.
INTERPRETER_PAGES_BANK = $0F

;; The segment identification for the two pages of segment tables, at <SegmentUses>.
TABLES_SEGMENT_ID = $11

;; The segment identification for the graphics area.
GRAPHICS_SEGMENT_ID = $15

;; The segment identification for the data.
DATA_SEGMENT_ID = $12

; Files.

;; Access for reading only, for <SOS_OPEN>.
ACCESS_READ = 1

;; Where SYSTEM.MISCINFO keeps the machine's options, a byte.
MISCINFO_OPTIONS = $3B

;; How far the graphics area's size is shifted up in <MISCINFO_OPTIONS>: it is in bits 3-5.
GRAPHICS_SIZE_SHIFT = 3

;; The graphics area's size, once it is shifted down.
GRAPHICS_SIZE_MASK = 7

;; The sizes of graphics area there are, 0 to 4.
GRAPHICS_SIZES = 5

;; The bytes of SYSTEM.MISCINFO that <Initialize> reads.
MISCINFO_READ_SIZE = $80

;; The segments a segment dictionary describes, 0-15. UCSD's MAXSEG (UCSD20) is the last of them, 15.
DICTIONARY_SEGMENTS = 16

;; The size of a dictionary entry: the segment's first block, counted from the file's start, then its size in bytes.
;; Also: SEGDESC (UCSD20)
DICTIONARY_ENTRY_SIZE = 4

;; Where a segment dictionary's block keeps the segments' numbers, two bytes for each segment, the number first.
DICTIONARY_NUMBERS = 256

.if VERSION < 100
; The files segments are read from, before 1.0.

;; The room for a pathname, in characters. `SetSegmentFile` does not check that one fits.
PATHNAME_ROOM = 80

;; <SegmentFileNames>' number for SYSTEM.PASCAL, which <Initialize> gives the segments in its dictionary.
SEGMENT_FILE_SYSTEM = 1

;; <SegmentFileNames>' number for the program, which `SetSegmentFile` sets.
SEGMENT_FILE_PROGRAM = 2
.endif

; Starting the system.

;; SYSTEM.PASCAL's segment 0, whose procedure 1 runs the system.
KERNEL_SEGMENT = 0

;; The procedure of segment 0 that <Initialize> calls.
SYSTEM_PROCEDURE = 1

;; The X-bytes an assembled procedure's own pointers have, `XBytes + $E1` up to `XBytes + $EF`, every other one: the
;; zero page the system leaves to assembled procedures.
PROCEDURE_X_BYTES = $E1

;; How many bytes apart the first and the last of <PROCEDURE_X_BYTES> are.
PROCEDURE_X_BYTES_SPAN = 14

;; A Pascal string: its length, then its characters.
;; Parameters:
;;   text = the string
.macro PascalString text
    .byte .strlen(text), text
.endmacro

.if VERSION < 110
;; The way in to <Initialize> before 1.1, which is past its data.
.proc StartInitialize
    jmp Initialize
.endproc
.endif

;; A SOS parameter list. Its first byte is the number of parameters.
CallParameters:
    .byte 0

;; <CallParameters>' first parameter, and the bytes of those after it, which each call lays out its own way.
CallParameter:
    .res 6

;; The options for opening SYSTEM.PASCAL: the access, the buffer's size in pages, and where its address is.
OpenOptions:
    .res 9

;; The address of <OpenOptions>.
OpenOptionsAddress:
    .word OpenOptions

;; The last of the options SYSTEM.PASCAL is opened with: where in zero page the buffer's address is.
BufferPointerAddress:
    .word SystemFileBuffer

.if VERSION >= 100
;; The unit that SYSCOM says the system was booted from.
BootUnit:
    .byte UNIT_BOOT_DISK
.endif

;; SYSTEM.PASCAL's pathname.
SystemFileName:
    PascalString ".D1/SYSTEM.PASCAL"
.if VERSION >= 100
    .res 15
.else

;; The program's pathname, which `SetSegmentFile` sets.
ProgramFileName:
    .res 1 + PATHNAME_ROOM

;; SYSTEM.LIBRARY's pathname.
LibraryFileName:
    PascalString ".D1/SYSTEM.LIBRARY"

;; The addresses of the pathnames of the files segments are read from, a word a file. File <SEGMENT_FILE_SYSTEM>'s is
;; the first.
SegmentFileNames = * - 2
.endif

;; The address of <SystemFileName>.
SystemFileNameAddress:
    .word SystemFileName
.if VERSION < 100
    .word ProgramFileName
    .word LibraryFileName
.endif

;; SYSTEM.MISCINFO's pathname.
MiscInfoName:
    PascalString ".D1/SYSTEM.MISCINFO"
.if VERSION >= 100
    .res 13
.endif

;; The address of <MiscInfoName>.
MiscInfoNameAddress:
    .word MiscInfoName

;; What to do when a file is not there: go to the start of the bottom line, beep, say it, and clear the rest of the
;; line. Before 1.0 it scrolls the screen up a line before the message and after it, and does not clear.
PutDiskMessage:
    .byte PutDiskMessageEnd - * - 1
.if VERSION >= 100
    .byte SCREEN_MOVE_CURSOR, 0, 23, Ascii::BEL
    .byte "Put Pascal system disk in built-in drive. Press RETURN.", SCREEN_CLEAR_LINE_END
.else
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_CR, ASCII_LF, Ascii::BEL
    .byte "Put Pascal system disk in built-in drive.  Press RETURN.", ASCII_CR, ASCII_LF
.endif

;; The end of <PutDiskMessage>.
PutDiskMessageEnd:

;; The address of <PutDiskMessage>.
PutDiskMessageAddress:
    .word PutDiskMessage

;; The last page of the graphics area, by its size. Page <BANK_PAGE> of bank 0 is its first.
GraphicsLastPages:
    .byte $21, $3F, $5F, $7F, $9F

.if VERSION >= 100
;; The graphics area's size in pages, by its size, for <SosGraphicsSize>.
GraphicsPages:
    .byte $00, $20, $40, $60, $80
.endif

;; How much of the data's end SYSCOM takes.
SyscomSize:
    .word .sizeof(SyscomRecord)

.if VERSION >= 100
;; Where <Initialize> reads SYSTEM.MISCINFO, and then SYSTEM.PASCAL's segment dictionary.
BootBuffer:
    .res BLOCK_SIZE

;; The address of <BootBuffer>.
BootBufferAddress:
    .word BootBuffer
.endif

;; The offset in SYSCOM of its segment table, <SyscomRecord::SEGMENT_TABLE>.
SegmentTableOffset:
    .word SyscomRecord::SEGMENT_TABLE

    ; The offset of SyscomRecord::MEMORY_TOP, which nothing reads.
    .word SyscomRecord::MEMORY_TOP

;; The address of <BreakFlag>, for <UNITCLEAR at StandardProcedures::UnitClear> to give <ConsoleInit>.
BreakFlagPointer:
    .word BreakFlag

.if VERSION >= 120
    ; The offset of SyscomRecord::MORE, which nothing reads.
    .word SyscomRecord::MORE
.endif

;; Takes memory from SOS, opens SYSTEM.PASCAL, sets up the p-machine's registers and tables, and starts the system by
;; calling procedure 1 of segment 0.
;;
;; An error from SOS that it has no answer to stops it in a loop, but for closing SYSTEM.PASCAL before 1.0.
;; SYSTEM.MISCINFO and SYSTEM.PASCAL can be missing: it asks for the disk and tries again.
.proc Initialize

    ;; SYSTEM.MISCINFO's options, and then <SyscomRecord::SEGMENT_TABLE>'s address.
    Options = Pointer

    ;; The address of SYSCOM's segment table.
    SegmentTable = Pointer

    ;; The segment table's entry being filled, while its number is worked into its address.
    TableEntry = Pointer2

    ;; The dictionary's entry for a segment's block and size.
    DictionaryEntry = ProcedureNumber

    ;; The dictionary's entry for the segment's number.
    NumberEntry = Buffer

    ; Empty the stack, keep the interpreter's bank, and forget the break key.
    ldx #$FF
    txs
    cld
    lda BANK_REGISTER
    and #BANK_MASK
    sta InterpreterBank
    lda #0
    sta BreakFlag

    ; Give back every segment taken before a restart.
    lda #1
    sta CallParameters
    lda #0
    sta CallParameter
    SosCall SOS_RELEASE_SEGMENT, CallParameters
    ReleaseFailed:
    bne ReleaseFailed

    ; Find the memory for SYSTEM.PASCAL's buffer, in one bank.
    lda #6
    sta CallParameters
    lda #0
    sta CallParameter
    lda #BUFFER_SEGMENT_ID
    sta CallParameter+1
    lda #<BUFFER_PAGES
    sta CallParameter+2
    lda #>BUFFER_PAGES
    sta CallParameter+3
    SosCall SOS_FIND_SEGMENT, CallParameters
    BufferFailed:
    bne BufferFailed

    ; Point SystemFileBuffer at it. In a bank's first two pages, go through the bank before, whose X-byte reaches it at
    ; $8000: an indirect address in page 0 of a bank reaches zero page instead. Before 1.0 the X-byte is always the bank
    ; before's.
    lda CallParameter+5
    sec
    sbc #BANK_PAGE
.if VERSION < 100
    ora #$80
    sta SystemFileBuffer+1
    lda #0
    sta SystemFileBuffer
    lda CallParameter+4
    sec
    sbc #1
    ora #$80
    sta XBytes+SystemFileBuffer+1
.else
.if VERSION >= 110
    cmp #2
.else
    ; 1.0 compares X, which is not the page.
    cpx #2
.endif
    bcs BufferInBank
    ora #$80
    sta SystemFileBuffer+1
    lda CallParameter+4
    sec
    sbc #1
    jmp SetBufferXByte

    BufferInBank:
    sta SystemFileBuffer+1
    lda CallParameter+4
    SetBufferXByte:
    ora #$80
    sta XBytes+SystemFileBuffer+1
    lda #0
    sta SystemFileBuffer
.endif

    ; Take the two pages of segment tables.
    lda #4
    sta CallParameters
    lda #INTERPRETER_PAGES_BANK
    sta CallParameter
    sta CallParameter+2
    ldx #>SegmentUses
    stx CallParameter+1
    inx
    stx CallParameter+3
    lda #TABLES_SEGMENT_ID
    sta CallParameter+4
    SosCall SOS_REQUEST_SEGMENT, CallParameters
    TablesFailed:
    bne TablesFailed

    ; Open SYSTEM.MISCINFO, asking for the disk until it is there.
    lda #4
    sta CallParameters
    lda MiscInfoNameAddress
    sta CallParameter
    lda MiscInfoNameAddress+1
    sta CallParameter+1
    lda #0
    sta CallParameter+3
    sta CallParameter+5
    lda #$80
    sta CallParameter+4
    OpenMiscInfo:
    SosCall SOS_OPEN, CallParameters
    beq ReadMiscInfo
    lda PutDiskMessageAddress+1
    pha
    lda PutDiskMessageAddress
    pha
    jsr ShowMessage
    jmp OpenMiscInfo

    ; Read it, and close it.
    ReadMiscInfo:
    lda #4
    sta CallParameters
    lda CallParameter+2
    sta CallParameter
.if VERSION >= 100
    lda BootBufferAddress
    sta CallParameter+1
    lda BootBufferAddress+1
    sta CallParameter+2
    lda #>MISCINFO_READ_SIZE
    sta CallParameter+4
.else
    lda #<BootBuffer
    sta CallParameter+1
    .assert <BootBuffer = 0 && >MISCINFO_READ_SIZE = 0, "Initialize stores one 0 for both."
    sta CallParameter+4
    lda #>BootBuffer
    sta CallParameter+2
.endif
    lda #<MISCINFO_READ_SIZE
    sta CallParameter+3
    SosCall SOS_READ, CallParameters
    ReadFailed:
    bne ReadFailed
    lda BootBuffer+MISCINFO_OPTIONS
    sta Options
    lda #1
    sta CallParameters
    SosCall SOS_CLOSE, CallParameters
    CloseFailed:
    bne CloseFailed

    ; Take the graphics area, of the size SYSTEM.MISCINFO asks for, and from 1.0 tell SOS its size.
    lda Options
    ror a
    ror a
    ror a
    .assert GRAPHICS_SIZE_SHIFT = 3, "Initialize shifts the options down GRAPHICS_SIZE_SHIFT bits."
    and #GRAPHICS_SIZE_MASK
    cmp #GRAPHICS_SIZES
    bcs FindData
    tax
    lda #4
    sta CallParameters
    lda #0
    sta CallParameter
    sta CallParameter+2
    lda #BANK_PAGE
    sta CallParameter+1
    lda GraphicsLastPages,x
    sta CallParameter+3
.if VERSION >= 100
    lda GraphicsPages,x
    sta SosGraphicsSize
.endif
    lda #GRAPHICS_SEGMENT_ID
    sta CallParameter+4
    SosCall SOS_REQUEST_SEGMENT, CallParameters
    GraphicsFailed:
    bne GraphicsFailed

    ; Find the largest free memory for the data. The first call asks for 255 pages; when there is no room for
    ; that, SOS puts the largest size there is in the list, for the second.
    FindData:
    lda #6
    sta CallParameters
    lda #1
    sta CallParameter
    lda #DATA_SEGMENT_ID
    sta CallParameter+1
    lda #$FF
    sta CallParameter+2
    lda #0
    sta CallParameter+3
    SosCall SOS_FIND_SEGMENT, CallParameters
    beq HasData
    SosCall SOS_FIND_SEGMENT, CallParameters
    DataFailed:
    bne DataFailed

    ; Keep where it is, and point DataBase and DataTop at its ends.
    HasData:
    lda CallParameter+4
    sta DataFirst
    lda CallParameter+5
    sta DataFirst+1
    lda CallParameter+6
    sta DataLast
    lda CallParameter+7
    sta DataLast+1
    lda CallParameter+8
    sta DataSegment
    lda DataFirst
    ora #$80
    sta XBytes+DataBase+1
    sta XBytes+DataTop+1

    ; The data starts a page up when it would start in page 0.
    lda DataFirst+1
    sec
    sbc #BANK_PAGE
    bne SetBasePage
    lda #1
    SetBasePage:
    sta DataBase+1
    lda #0
    sta DataBase

    ; The end is $80 pages up when it is in the next bank.
    lda DataLast+1
    sec
    sbc #BANK_PAGE
    sta DataTop+1
    lda DataFirst
    cmp DataLast
    beq SetTopLow
    lda DataTop+1
    ora #$80
    sta DataTop+1
    SetTopLow:
    lda #$FE
    sta DataTop

    ; Put SYSCOM at the end, and clear it.
    lda XBytes+DataBase+1
    sta XBytes+SyscomPointer+1
    sec
    lda DataTop
    sbc SyscomSize
    sta SyscomPointer
    lda DataTop+1
    sbc SyscomSize+1
    sta SyscomPointer+1
    lda SyscomPointer
    clc
    adc #2
    sta SyscomPointer
    bcc ClearSyscom
    inc SyscomPointer+1
    ClearSyscom:
    lda #0
    tay
    ClearByte:
    sta (SyscomPointer),y
    iny
    bne ClearByte
    inc SyscomPointer+1
    ClearLastByte:
    sta (SyscomPointer),y
    iny
    cpy #.sizeof(SyscomRecord) - 256
    bne ClearLastByte
    dec SyscomPointer+1

    ; Open SYSTEM.PASCAL, asking for the disk until it is there.
    lda #4
    sta CallParameters
    lda SystemFileNameAddress
    sta CallParameter
    lda SystemFileNameAddress+1
    sta CallParameter+1
    lda OpenOptionsAddress
    sta CallParameter+3
    lda OpenOptionsAddress+1
    sta CallParameter+4
    lda #4
    sta CallParameter+5
    lda #ACCESS_READ
    sta OpenOptions
    lda #BUFFER_PAGES
    sta OpenOptions+1
    lda BufferPointerAddress
    sta OpenOptions+2
    lda BufferPointerAddress+1
    sta OpenOptions+3
    OpenSystemFile:
    SosCall SOS_OPEN, CallParameters
    beq ReadDictionary
    lda PutDiskMessageAddress+1
    pha
    lda PutDiskMessageAddress
    pha
    jsr ShowMessage
    jmp OpenSystemFile

    ; Read its first block, the segment dictionary.
    ReadDictionary:
    lda CallParameter+2
    sta SystemFile
    lda #4
    sta CallParameters
    lda SystemFile
    sta CallParameter
.if VERSION >= 100
    lda BootBufferAddress
    sta CallParameter+1
    lda BootBufferAddress+1
    sta CallParameter+2
    lda #<BLOCK_SIZE
    sta CallParameter+3
.else
    lda #<BootBuffer
    sta CallParameter+1
    .assert <BootBuffer = <BLOCK_SIZE, "Initialize stores one 0 for both."
    sta CallParameter+3
    lda #>BootBuffer
    sta CallParameter+2
.endif
    lda #>BLOCK_SIZE
    sta CallParameter+4
    SosCall SOS_READ, CallParameters
    DictionaryFailed:
    bne DictionaryFailed
.if VERSION < 100

    ; Close the file: ReadSegment opens it again each time.
    lda #1
    sta CallParameters
    lda SystemFile
    sta CallParameter
    SosCall SOS_CLOSE, CallParameters
.endif

    ; Fill SYSCOM's segment table from it: point at the table, the dictionary's blocks and sizes, and its numbers.
    lda SyscomPointer
    clc
    adc SegmentTableOffset
    sta SegmentTable
    lda SyscomPointer+1
    adc SegmentTableOffset+1
    sta SegmentTable+1
    lda XBytes+SyscomPointer+1
    sta XBytes+SegmentTable+1
    sta XBytes+TableEntry+1
.if VERSION >= 100
    lda BootBufferAddress
    sta DictionaryEntry
    lda BootBufferAddress+1
    sta DictionaryEntry+1
    lda #0
    sta XBytes+DictionaryEntry+1
    lda BootBufferAddress
    sta NumberEntry
    lda BootBufferAddress+1
    sta NumberEntry+1
    .assert DICTIONARY_NUMBERS = 256, "Initialize steps a page to the dictionary's segment numbers."
    inc NumberEntry+1
    lda #0
.else
    lda #>BootBuffer
    sta DictionaryEntry+1
    lda #<BootBuffer
    sta DictionaryEntry
    sta XBytes+DictionaryEntry+1
    lda #>(BootBuffer + DICTIONARY_NUMBERS)
    sta NumberEntry+1
    lda #<(BootBuffer + DICTIONARY_NUMBERS)
    sta NumberEntry
.endif
    sta XBytes+NumberEntry+1
    ldx #0

    ; Take the segment's number. 0 means an unused entry, but for the first, segment 0's.
    NextSegment:
    ldy #0
    lda (NumberEntry),y
    cpx #0
    beq HasSegment
    cmp #0
    beq StepSegment

    ; Find its entry in SYSCOM, 6 bytes for each number.
    HasSegment:
    sta TableEntry
    sty TableEntry+1
    asl a
    clc
    adc TableEntry
    sta TableEntry
    asl TableEntry
    rol TableEntry+1
    lda SegmentTable
    clc
    adc TableEntry
    sta TableEntry
    lda SegmentTable+1
    adc TableEntry+1
    sta TableEntry+1

    ; It is in SYSTEM.PASCAL, a SOS file.
    ldy #SegmentEntry::UNIT
.if VERSION >= 100
    lda SystemFile
.else
    lda #SEGMENT_FILE_SYSTEM
.endif
    sta (TableEntry),y
    iny
    lda #1
    sta (TableEntry),y

    ; Copy its block and size.
    lda TableEntry
    clc
    adc #SegmentEntry::BLOCK
    sta TableEntry
    bcc CopyPlace
    inc TableEntry+1
    CopyPlace:
    ldy #0
    lda (DictionaryEntry),y
    sta (TableEntry),y
    iny
    lda (DictionaryEntry),y
    sta (TableEntry),y
    iny
    lda (DictionaryEntry),y
    sta (TableEntry),y
    iny
    lda (DictionaryEntry),y
    sta (TableEntry),y

    StepSegment:
    lda DictionaryEntry
    clc
    adc #DICTIONARY_ENTRY_SIZE
    sta DictionaryEntry
    bcc StepNumber
    inc DictionaryEntry+1
    StepNumber:
    lda NumberEntry
    clc
    adc #2
    sta NumberEntry
    bcc CountSegment
    inc NumberEntry+1
    CountSegment:
    inx
    cpx #DICTIONARY_SEGMENTS
    bne NextSegment

    ; No segment is in memory.
    ldx #0
    txa
    ClearUses:
    sta SegmentUses,x
    inx
    cpx #2 * MAX_SEGMENTS
    bcc ClearUses

    ; Start the program stack just below SYSCOM, and record it.
    lda SyscomPointer
    sta ProgramStackTop
    lda SyscomPointer+1
    sta ProgramStackTop+1
    lda ProgramStackTop
    sec
    sbc #2
    sta ProgramStackTop
    bcs SetFrame
    dec ProgramStackTop+1
    SetFrame:
    lda ProgramStackTop
    sta LocalFrame
    lda ProgramStackTop+1
    sta LocalFrame+1
    lda XBytes+DataBase+1
    sta XBytes+ProgramStackTop+1
    sta XBytes+LocalFrame+1
    sta XBytes+StringList+1
    ldy #SyscomRecord::MEMORY_TOP
    lda ProgramStackTop
    sta (SyscomPointer),y
    iny
    lda ProgramStackTop+1
    sta (SyscomPointer),y

    ; Start the heap at the bottom of the data.
    lda DataBase
    sta HeapTop
    lda DataBase+1
    sta HeapTop+1
    lda XBytes+DataBase+1
    sta XBytes+HeapTop+1

    ; Have the assembled procedures' own pointers reach the data.
    lda XBytes+DataBase+1
    ldx #PROCEDURE_X_BYTES_SPAN
    SetXByte:
    sta XBytes+PROCEDURE_X_BYTES,x
    dex
    dex
    bpl SetXByte

    ; Read segment 0, and enter its procedure 1.
    lda #KERNEL_SEGMENT
    jsr LoadSegment
    lda #SYSTEM_PROCEDURE
    sta ProcedureNumber
    jsr FindProcedureIn

    ; Its frame is the globals', and its own caller and its own outer level.
    ldy #MarkStack::STATIC_LINK
    lda LocalFrame
    sta GlobalFrame
    sta (LocalFrame),y
    ldy #MarkStack::DYNAMIC_LINK
    sta (LocalFrame),y
    lda LocalFrame+1
    sta GlobalFrame+1
    dey
    sta (LocalFrame),y
    ldy #MarkStack::DYNAMIC_LINK + 1
    sta (LocalFrame),y
    lda XBytes+DataBase+1
    sta XBytes+GlobalFrame+1

    ; Its parameter is SYSCOM's address.
    ldy #.sizeof(MarkStack)
    lda SyscomPointer
    sta (LocalFrame),y
    iny
    lda SyscomPointer+1
    sta (LocalFrame),y

    ; Set up what the handlers expect, and the unit SYSCOM says the system came from.
    lda #>Stack
    sta StackPointerPage
    ldx #0
    txa
    ClearDle:
    sta DleFlags,x
    inx
    cpx #UNIT_COUNT
    bne ClearDle
    ldy #SyscomRecord::BOOT_UNIT
.if VERSION >= 100
    lda BootUnit
.else
    lda #UNIT_BOOT_DISK
.endif
    sta (SyscomPointer),y

    ; Run it.
    jmp Fetch::Next
.endproc
