; retrocore: style=strict
;; BGRAF.INV: Business BASIC's graphics, an invokable module that draws through SOS's .GRAFIX driver.
;;
;; A program sets a mode with `PERFORM GRAFIXMODE(%MODE,%PAGE)`, shows it with `PERFORM GRAFIXON`, and draws with the
;; rest: they put their arguments after one of the driver's control codes and write that to the driver
;; (<WriteCommand>). A color, mode or size out of its range becomes the nearest in it (<GraphicsMode::ClampArgument>).
;; Text is drawn with `PRINT#` to a file opened as `.GRAFIX`.
;;
;; The driver needs its screen pages, from 8K to 32K at the start of the memory BASIC's programs are in. The first
;; procedure called opens the driver (<GraphicsMode::Prepare>), and a mode that needs more memory moves the program and
;; its variables up (<GraphicsMode::MoveProgram>). `PERFORM RELEASE` gives half of it back, or all of the last 8K.
;;
;; The names in this file's `Also:` sections are the ones Apple's code file keeps to call and link the procedures, of
;; which it keeps 8 characters; the rest are ours.

.include "ModuleCalls.asm"

; ---------------------------------------------------------------------------------------------------------------------
; The driver's control codes and status
; ---------------------------------------------------------------------------------------------------------------------

;; Makes the viewport the whole screen.
CODE_RESET_VIEWPORT = 1

;; Sets the viewport: left, right, bottom and top, 2 bytes each.
CODE_SET_VIEWPORT = 2

;; Changes the character set: its address and X-byte, then the width and height of a character.
CODE_CHARACTER_SET = 3

;; Draws a block of dots from memory: its address and X-byte, then five numbers of 2 bytes.
CODE_DRAW_BLOCK = 4

;; Shows the graphics screen.
CODE_SCREEN_ON = 15

;; Sets the graphics mode: one byte, 0 to 7.
CODE_MODE = 16

;; Makes a pen color replace any screen color.
CODE_RESET_COLOR_TABLE = 17

;; Sets what a pen color makes of a screen color: a mask of pen colors, a mask of screen colors, and the result.
CODE_SET_COLOR_TABLE = 18

;; Sets the pen's color: one byte.
CODE_PEN_COLOR = 19

;; Sets the color the viewport is cleared to: one byte.
CODE_FILL_COLOR = 20

;; Sets how dots combine with the screen: one byte, 0 to 7.
CODE_TRANSFER_MODE = 21

;; Draws a line from the pen to X and Y, 2 bytes each.
CODE_LINE = 24

;; Draws a dot at X and Y, 2 bytes each.
CODE_DOT = 25

;; Moves the pen to X and Y, 2 bytes each.
CODE_MOVE = 26

;; Fills the viewport with the fill color.
CODE_CLEAR_VIEWPORT = 28

;; The size of the settings the driver's status request 1 gives.
SETTINGS_SIZE = 150

;; The bit of a graphics mode for the second screen page.
SECOND_PAGE = 4

;; The driver's device type, a graphics screen.
GRAFIX_TYPE = $62

;; The driver's device subtype.
GRAFIX_SUBTYPE = 1

;; The low byte of the driver's manufacturer, Apple.
GRAFIX_MANUFACTURER = 1

;; The size of what SOS's information call gives of a device.
INFORMATION_SIZE = 11

;; The highest color, a pen's or a dot's.
HIGHEST_COLOR = 15

;; The system character set, in memory all banks share.
SYSTEM_FONT = $0C00

;; The type of a file with a picture of the screen, Apple's FOTO.
FILE_TYPE_PICTURE = 8

;; Where a picture has its graphics mode: a byte of the screen's memory that no row shows.
PICTURE_MODE = $78

;; The X-byte of the screen pages, in bank 0.
SCREEN_X_BYTE = $8F

;; The bits of a page count that <ReleaseMemory> keeps after halving one: whole 8K units, so half of 8K is none.
HALVED_PAGES = $60

; ---------------------------------------------------------------------------------------------------------------------
; Parts of the procedures
; ---------------------------------------------------------------------------------------------------------------------

;; Takes the return address off the stack, to reach the arguments under it, and keeps it in
;; <GraphicsMode::ReturnAddress>.
.macro PullReturnAddress
    PullWord GraphicsMode::ReturnAddress
.endmacro

;; Takes a word off the stack, the low byte first.
;; Parameters: destination = where to put it
.macro PullWord destination
    pla
    sta destination
    pla
    sta destination+1
.endmacro

;; Puts the return address back from <GraphicsMode::ReturnAddress> and returns.
.macro ReturnToBasic
    lda GraphicsMode::ReturnAddress+1
    pha
    lda GraphicsMode::ReturnAddress
    pha
    rts
.endmacro

;; Writes a control code to the driver, with the bytes already after it in <GraphicsMode::Command>.
;; Parameters:
;;   code = the control code
;;   size = the bytes to write, the code's among them
.macro WriteCommand code, size
    lda #code
    sta GraphicsMode::Command
    lda #size
    sta GraphicsMode::WriteCount
    jsr GraphicsMode::WriteDriver
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; The procedures
; ---------------------------------------------------------------------------------------------------------------------

;; `PERFORM GRAFIXMODE(%MODE,%PAGE)`: sets the graphics mode, 0 to 3, and the screen page, 1 or 2, that drawing uses,
;; and makes the viewport the whole screen.
;;
;; It moves the program up when the mode needs more memory. The procedure has what the others share: the driver's calls
;; and lists, the memory and the arguments.
;; In: S = the stack, with the arguments under the return address
;; Errors: SOS's, and OUT OF MEMORY = no room to move the program
;; Also: GRAFIXMO (BBINV)
.proc GraphicsMode
    PullReturnAddress
    PullWord Command                        ; the page
    lda #1
    ldx #0
    ldy #2
    jsr ClampArgument
    PullWord Arguments                      ; the mode, over the page's high byte
    lda #0
    ldx #1
    ldy #3
    jsr ClampArgument
    dec Command
    lda Command
    asl
    asl                                     ; SECOND_PAGE for page 2
    ora Arguments
    sta Arguments
    jsr Prepare
    ldx Arguments
    lda MemoryPages,X
    cmp GraphicsMemoryPages
    bcc SetMode
    beq SetMode
    jsr MoveProgram
    ldx Arguments
    lda MemoryPages,X
    sta GraphicsMemoryPages

    ;; There is memory for the mode: sets it.
    SetMode:
    WriteCommand CODE_MODE, 2
    WriteCommand CODE_RESET_VIEWPORT, 1
    ReturnToBasic

    ;; Brings an argument into a range: below it is the lowest value, and above it the highest.
    ;;
    ;; It then sets only the argument's low byte, so the high byte of one that was out of range stays.
    ;; In: A = the lowest value, Y = the highest, X = the argument's low byte, counted from <Command>
    ;; Uses: A, Lowest
    ;; Keeps: X, Y
    ;; Also: RANGECHK (BBINV)
    ClampArgument:
    sta Lowest
    sec
    lda Command,X
    sbc Lowest
    lda Command+1,X
    bpl CheckLowest

    ;; Too low, or below 0: the lowest value.
    TooLow:
    lda Lowest

    ;; Sets the argument's low byte.
    SetArgument:
    sta Command,X

    ;; The argument is in range.
    InRange:
    rts

    ;; Compares the high byte too with the lowest value's, then the argument with the highest.
    CheckLowest:
    sbc #0
    bcc TooLow
    tya
    sbc Command,X
    lda #0
    sbc Command+1,X
    bcs InRange
    tya
    bcc SetArgument                         ; always
    rts

    ;; Makes the driver ready, if this is the first call or the memory was all released.
    ;;
    ;; The first call finds the driver among SOS's devices, by its type, and opens it, whatever its name is. The memory
    ;; below the program counts as the driver's already. Then, and after `PERFORM RELEASE` left no memory, it resets the
    ;; driver and gets the memory its reset mode needs.
    ;; Out: Settings = the driver's, when it was not ready
    ;; Errors: SOS's, such as for no driver
    ;; Uses: A, X, Y
    ;; Also: INITCHK (BBINV)
    Prepare:
    lda DriverState
    bne NotReady
    rts

    ;; Not open, or without memory.
    NotReady:
    bpl ResetDriver
    lda #1
    sta InformationDevice

    ;; Looks at a device, and goes on past a number that has none.
    CheckDevice:
    jsr GetInformation
    bne NextDevice                          ; no device has the number
    ldx DeviceType
    cpx #GRAFIX_TYPE
    bne NextDevice
    ldx DeviceSubtype
    cpx #GRAFIX_SUBTYPE
    bne NextDevice
    ldx DeviceManufacturer
    cpx #GRAFIX_MANUFACTURER
    beq OpenDriver

    ;; Goes on to the next number, to 255.
    NextDevice:
    inc InformationDevice
    bne CheckDevice
    jmp ReportError                         ; the last number's error

    ;; Opens the device by the name SOS gave.
    OpenDriver:
    lda InformationDevice
    sta StatusDevice
    sta ControlDevice
    jsr OpenFile
    lda OpenReference
    sta ReadReference
    sta WriteReference
    lda ProgramStart+1                      ; the pages below the program, in whole 4K
    and #$F0
    sta GraphicsMemoryPages
    lda #$20
    jsr MoveProgram                         ; room for the first page, whatever the mode
    lda #$20
    sta GraphicsMemoryPages

    ;; Resets the driver to its own settings, and gets the memory for their mode.
    ResetDriver:
    jsr ControlDriver
    jsr GetSettings
    ldx SettingsMode
    lda MemoryPages,X
    jsr MoveProgram
    ldx SettingsMode
    lda MemoryPages,X
    sta GraphicsMemoryPages
    lda #0
    sta DriverState
    rts

    ;; Moves the program, its arrays and its variables, and everything that points into it, to the end of the graphics
    ;; memory. The caller sets <GraphicsMemoryPages> after.
    ;;
    ;; A pointer through BASIC's first bank pair counts from the start of the graphics memory, so the memory's pages
    ;; are the page the program goes to. With none, it goes to the start of BASIC's segment.
    ;; In: A = the pages of graphics memory wanted; GraphicsMemoryPages = the pages there are
    ;; Errors: OUT OF MEMORY = no room to move up
    ;; Uses: A, X, Y, Pointer1, SourceStart, MoveDistance
    ;; Also: BMOVCHK (BBINV)
    MoveProgram:
    cmp GraphicsMemoryPages
    bne Move
    rts

    ;; Works out how far the program goes: down for less memory.
    Move:
    dec ProgramStart                        ; the zero before the program goes too
    tay
    sta MoveDistance+1
    lda #0
    sta MoveDistance
    bcc MoveDown
    sta MoveDistanceXByte
    sec
    lda MoveDistance
    sbc ProgramStart
    sta MoveDistance
    lda MoveDistance+1
    sbc ProgramStart+1
    sta MoveDistance+1
    lda ProgramStart
    sta SourceStart
    lda ProgramStart+1
    sta SourceStart+1
    lda ProgramStartXByte
    sta SourceStartXByte
    lda #ROUTINE_OPEN_GAP
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    jmp MovePointers

    ;; Less memory: the program goes down, by a negative distance.
    MoveDown:
    sec
    lda MoveDistance
    sbc ProgramStart
    sta MoveDistance
    lda MoveDistance+1
    sbc ProgramStart+1
    sta MoveDistance+1
    tya
    bne SetNegative
    clc                                     ; no memory: to the segment's start
    lda MoveDistance
    adc SegmentStart
    sta MoveDistance
    lda MoveDistance+1
    adc SegmentStart+1
    sta MoveDistance+1

    ;; Sets the distance's X-byte, and where the program goes from and to.
    SetNegative:
    lda #$FE                                ; -$10000: each step of an X-byte is $8000
    sta MoveDistanceXByte
    lda ProgramStart
    sta Pointer1
    lda ProgramStart+1
    sta Pointer1+1
    lda ProgramStartXByte
    sta Pointer1XByte
    tya
    beq ToSegmentStart
    sta SourceStart+1
    lda #0
    sta SourceStart
    beq SetBank                             ; always

    ;; No memory: to the segment's start.
    ToSegmentStart:
    lda SegmentStart
    sta SourceStart
    lda SegmentStart+1
    sta SourceStart+1

    ;; Sets the destination's bank and moves the program.
    SetBank:
    lda SegmentStartXByte
    sta SourceStartXByte
    lda #ROUTINE_CLOSE_GAP
    sta ModuleRoutineNumber
    jsr ModuleCallJump

    ;; Moves what points into the program, besides what BASIC's routine moved.
    MovePointers:
    inc ProgramStart
    ldx #ProgramStart
    jsr MovePointer
    ldx #StoppedText
    jsr MovePointer
    ldx #DataPointer
    jsr MovePointer
    ldx #OnErrorText
    jsr MovePointer
    ldx #ErrorText
    jsr MovePointer
    ldy CurrentLine+1
    iny
    beq Moved                               ; a typed statement is not in the program
    ldx #TextPointer
    jsr MovePointer

    ;; Done.
    Moved:
    rts

    ;; Adds <MoveDistance> to a pointer.
    ;; In: X = the pointer's zero page address
    ;; Uses: A, Y
    ;; Keeps: X
    MovePointer:
    clc
    lda 0,X
    adc MoveDistance
    sta 0,X
    lda 1,X
    adc MoveDistance+1
    ldy X_BYTE_OFFSET,X
    jsr NormalizePage
    sta 1,X
    tya
    adc MoveDistanceXByte
    sta X_BYTE_OFFSET,X
    rts

    ;; Brings a pointer's page back into range after an add, as BASIC's own routine does.
    ;; In: A = the page, Y = the X-byte, carry = set for a carry out of the page
    ;; Out: A = the page, from <POINTER_PAGE_FIRST> to <POINTER_PAGE_LIMIT>-1, Y = the X-byte, carry = clear
    ;; Keeps: X
    NormalizePage:
    bcc NoCarry
    iny
    iny

    ;; Moves a page below the range up.
    NoCarry:
    cmp #POINTER_PAGE_FIRST
    bcs CheckLimit
    adc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    dey

    ;; Moves a page above the range down.
    CheckLimit:
    cmp #POINTER_PAGE_LIMIT
    bcc Normalized
    sbc #POINTER_PAGE_LIMIT-POINTER_PAGE_FIRST
    iny

    ;; Returns the page.
    Normalized:
    clc
    rts

    ;; Gets the driver's settings into <Settings>.
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSDSTAT (BBINV)
    GetSettings:
    brk
    .byte SOS_DEVICE_STATUS
    .word StatusList
    bne ReportError
    rts

    ;; Resets the driver to its own settings.
    ;; Errors: SOS's
    ;; Uses: A
    ControlDriver:
    brk
    .byte SOS_DEVICE_CONTROL
    .word ControlList
    bne ReportError
    rts

    ;; Gets a device's name and what it is, for the number in <InformationDevice>.
    ;; Out: A = SOS's error, zero = set for none
    GetInformation:
    brk
    .byte SOS_DEVICE_INFORMATION
    .word InformationList
    rts

    ;; Opens the driver.
    ;; Out: OpenReference = its reference number
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSOPEN (BBINV)
    OpenFile:
    brk
    .byte SOS_OPEN
    .word OpenList
    bne ReportError
    rts

    ;; Reads what <ReadList> says.
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSREAD (BBINV)
    ReadFile:
    brk
    .byte SOS_READ
    .word ReadList
    bne ReportError
    rts

    ;; Writes what <WriteList> says: <Command> to the driver, but for <SavePicture>.
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSWRITE (BBINV)
    WriteDriver:
    brk
    .byte SOS_WRITE
    .word WriteList
    bne ReportError
    rts

    ;; Closes the file whose number is in <CloseReference>.
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSCLOSE (BBINV)
    CloseFile:
    brk
    .byte SOS_CLOSE
    .word CloseList
    bne ReportError
    rts

    ;; Goes back to the start of the file whose number is in <MarkReference>.
    ;; Errors: SOS's
    ;; Uses: A
    ;; Also: SOSSMARK (BBINV)
    RewindFile:
    brk
    .byte SOS_SET_MARK
    .word MarkList
    bne ReportError
    rts

    ;; Ends the statement with the SOS error in A.
    ReportError:
    ldy #ROUTINE_REPORT_SOS_ERROR
    sty ModuleRoutineNumber
    jsr ModuleCallJump
    rts

    ;; Apple's notice, and two bytes that nothing reads.
    Copyright:
    .byte "BGRAF (C) APPLE 1980"
    .byte $6A, $10

    ;; Where the procedure returns to.
    ;; Also: RETADDR (BBINV)
    ReturnAddress:
    .word 0

    ;; Whether the driver is ready: 0 if so, bit 7 set when it isn't open, or 1 when all its memory was released.
    ;; Also: INITFLG (BBINV)
    DriverState:
    .byte $FF

    ;; The pages of memory each graphics mode needs, from the start of the graphics memory; the second screen page's
    ;; modes are after the first's.
    ;; Also: GPGSREQD (BBINV)
    MemoryPages:
    .byte $20, $40, $40, $40, $40, $80, $80, $80

    ;; The page each graphics mode's screen starts at.
    ;; Also: GBASADR (BBINV)
    ScreenPages:
    .byte $20, $20, $20, $20, $40, $60, $60, $60

    ;; What is written to the driver: a control code. A read puts its bytes here too.
    ;; Also: RWBUF (BBINV)
    Command:
    .byte 0

    ;; The bytes after the control code.
    Arguments:
    .res 12

    ;; <ClampArgument>'s lowest value, in the byte that is <DrawImage>'s last.
    Lowest:
    .byte 0

    ;; The status list: the size of the settings, which the driver reads, then the settings.
    SettingsList:
    .byte SETTINGS_SIZE

    ;; The driver's settings, which its status request 1 gives, with the graphics mode first. <LoadPicture> uses their
    ;; memory for other things.
    ;; Also: GSCB (BBINV)
    Settings:

    ;; The graphics mode, 0 to 7: <SECOND_PAGE> is set for the second screen page.
    SettingsMode:
    .byte 0

    .byte 0                                 ; how dots combine with the screen

    ;; The pen's X.
    SettingsX:
    .word 0

    ;; The pen's Y.
    SettingsY:
    .word 0
    .res SETTINGS_SIZE-6

    ;; The name of the device: SOS gives each device's here, and opens the last.
    DeviceName:
    .byte 7, ".GRAFIX         "

    ;; `D_STATUS`'s parameters: the device, the request for the settings, and where they go.
    StatusList:
    .byte 3

    ;; The device number in <StatusList>.
    StatusDevice:
    .byte 0, 1
    .word SettingsList

    ;; `D_CONTROL`'s parameters: the device, the request to reset it, and a list it doesn't use.
    ControlList:
    .byte 3

    ;; The device number in <ControlList>.
    ControlDevice:
    .byte 0, 0
    .word SettingsList

    ;; `D_INFO`'s parameters: the device, where its name and what it is go, and how much of that.
    InformationList:
    .byte 4

    ;; The device number in <InformationList>.
    InformationDevice:
    .byte 0
    .word DeviceName
    .word Information
    .byte INFORMATION_SIZE

    ;; What a device is: its slot and unit first.
    Information:
    .byte 0, 0

    ;; The device's type.
    DeviceType:
    .byte 0

    ;; The device's subtype.
    DeviceSubtype:
    .byte 0, 0
    .word 0

    ;; The low byte of the device's manufacturer.
    DeviceManufacturer:
    .word GRAFIX_MANUFACTURER
    .word 0

    ;; `OPEN`'s parameters: the name, and the reference number SOS gives.
    OpenList:
    .byte 4
    .word DeviceName

    ;; The reference number of the driver.
    OpenReference:
    .byte 0
    .word 0
    .byte 0

    ;; `READ`'s parameters: the file, where the bytes go, how many to read and how many it read.
    ;; Also: READPARM (BBINV)
    ReadList:
    .byte 4

    ;; The file's reference number in <ReadList>: the driver's, but for <LoadPicture>.
    ;; Also: RREFNUM (BBINV)
    ReadReference:
    .byte 0

    ;; Where the bytes go.
    ;; Also: RBUFADR (BBINV)
    ReadBuffer:
    .word Command

    ;; How many bytes to read: 0 of the driver, which gives one all the same.
    ;; Also: RBUFLEN (BBINV)
    ReadCount:
    .word 0
    .word 0

    ;; `WRITE`'s parameters: the file, where the bytes are, and how many.
    ;; Also: WRITEPAR (BBINV)
    WriteList:
    .byte 3

    ;; The file's reference number in <WriteList>: the driver's, but for <SavePicture>.
    ;; Also: WREFNUM (BBINV)
    WriteReference:
    .byte 0

    ;; Where the bytes are.
    ;; Also: WBUFADR (BBINV)
    WriteBuffer:
    .word Command

    ;; How many bytes to write.
    ;; Also: WBUFLEN (BBINV)
    WriteCount:
    .word 0

    ;; `CLOSE`'s parameters: the file.
    CloseList:
    .byte 1

    ;; The file's reference number in <CloseList>.
    ;; Also: CREFNUM (BBINV)
    CloseReference:
    .byte 0

    ;; `SET_MARK`'s parameters: the file, from its start, and 0 bytes on. That number has 4 bytes, and the other two are
    ;; the first of the attribute table, which are 0.
    MarkList:
    .byte 3

    ;; The file's reference number in <MarkList>.
    ;; Also: SREFNUM (BBINV)
    MarkReference:
    .byte 0, 0
    .word 0
    EndProcedure 81
.endproc

;; `PERFORM INITGRAFIX`: sets up the current mode for drawing: the viewport the whole screen, the pen at 0, 0, the color
;; table and the transfer mode the ones that draw the pen's color. The colors and the character set stay.
;; Errors: as <GraphicsMode>'s
;; Also: INITGRAF (BBINV)
.proc InitializeGraphics
    jsr GraphicsMode::Prepare
    WriteCommand CODE_RESET_VIEWPORT, 1
    lda #0
    sta GraphicsMode::Arguments
    sta GraphicsMode::Arguments+1
    sta GraphicsMode::Arguments+2
    sta GraphicsMode::Arguments+3
    WriteCommand CODE_MOVE, 5
    WriteCommand CODE_RESET_COLOR_TABLE, 1
    lda #0
    sta GraphicsMode::Arguments
    WriteCommand CODE_TRANSFER_MODE, 2
    rts
    EndProcedure 18
.endproc

;; `PERFORM GRAFIXON`: shows the graphics screen in place of the text. `TEXT` shows the text again.
;; Errors: as <GraphicsMode>'s
;; Also: GRAFIXON (BBINV)
.proc GraphicsOn
    jsr GraphicsMode::Prepare
    WriteCommand CODE_SCREEN_ON, 1
    rts
    EndProcedure 4
.endproc

;; `PERFORM NEWFONT(@ARRAY%(0),%WIDTH,%HEIGHT)`: draws characters with the character set in an integer array, each of
;; the size in dots.
;;
;; The driver keeps the array's address, so the characters are wrong once the array moves, as a change of the graphics
;; memory's size makes it do.
;; In: ReferencePointersXByte = the array's bank; its address and the sizes are on the stack
;; Errors: as <GraphicsMode>'s
;; Also: NEWFONT (BBINV)
.proc NewFont
    PullReturnAddress
    PullWord GraphicsMode::Arguments+5      ; the height
    PullWord GraphicsMode::Arguments+3      ; the width
    PullWord GraphicsMode::Arguments        ; the address
    lda ReferencePointersXByte
    sta GraphicsMode::Arguments+2
    jsr GraphicsMode::Prepare
    lda #0
    ldx #6
    ldy #$FF
    jsr GraphicsMode::ClampArgument
    lda #0
    ldx #4
    jsr GraphicsMode::ClampArgument
    lda GraphicsMode::Arguments+5
    sta GraphicsMode::Arguments+4
    WriteCommand CODE_CHARACTER_SET, 6
    ReturnToBasic
    EndProcedure 19
.endproc

;; `PERFORM SYSFONT`: draws characters with the system character set, 7 dots by 8.
;; Errors: as <GraphicsMode>'s
;; Also: SYSFONT (BBINV)
.proc SystemFont
    jsr GraphicsMode::Prepare
    lda #8
    sta GraphicsMode::Arguments+4
    lda #7
    sta GraphicsMode::Arguments+3
    lda #>SYSTEM_FONT
    sta GraphicsMode::Arguments+1
    lda #<SYSTEM_FONT
    sta GraphicsMode::Arguments
    sta GraphicsMode::Arguments+2           ; no X-byte
    WriteCommand CODE_CHARACTER_SET, 6
    rts
    EndProcedure 9
.endproc

;; `PERFORM DRAWIMAGE(@ARRAY%(0),%BYTES,%SKIPX,%SKIPY,%WIDTH,%HEIGHT)`: draws a block of dots from an integer array,
;; with its top left corner at the pen: how many bytes each row has, the dots and the rows to skip, and the size.
;; In: ReferencePointersXByte = the array's bank; its address and the numbers are on the stack
;; Errors: as <GraphicsMode>'s
;; Also: DRAWIMAG (BBINV)
.proc DrawImage
    PullReturnAddress
    PullWord GraphicsMode::Arguments+11
    PullWord GraphicsMode::Arguments+9
    PullWord GraphicsMode::Arguments+7
    PullWord GraphicsMode::Arguments+5
    PullWord GraphicsMode::Arguments+3
    PullWord GraphicsMode::Arguments
    lda ReferencePointersXByte
    sta GraphicsMode::Arguments+2
    jsr GraphicsMode::Prepare
    WriteCommand CODE_DRAW_BLOCK, 14
    ReturnToBasic
    EndProcedure 21
.endproc

;; `PERFORM XFROPTION(%OPTION)`: sets how a dot combines with the screen's: 0 replaces it, 1 is OR, 2 exclusive OR and 3
;; clears the pen's bits, and 4 to 7 are the same with the pen's color inverted.
;; In: S = the stack, with the argument under the return address
;; Errors: as <GraphicsMode>'s
;; Also: XFROPTIO (BBINV)
.proc TransferMode
    PullReturnAddress
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    lda #0
    ldx #1
    ldy #7
    jsr GraphicsMode::ClampArgument
    WriteCommand CODE_TRANSFER_MODE, 2
    ReturnToBasic
    EndProcedure 11
.endproc

;; `PERFORM VIEWPORT(%LEFT,%RIGHT,%BOTTOM,%TOP)`: draws only inside a part of the screen.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: VIEWPORT (BBINV)
.proc SetViewport
    PullReturnAddress
    PullWord GraphicsMode::Arguments+6
    PullWord GraphicsMode::Arguments+4
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    WriteCommand CODE_SET_VIEWPORT, 9
    ReturnToBasic
    EndProcedure 16
.endproc

;; `PERFORM SETCTAB(%PEN,%SCREEN,%RESULT)`: sets the color a dot becomes when a pen color is drawn over a screen color.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: SETCTAB (BBINV)
.proc SetColorTable
    PullReturnAddress
    PullWord GraphicsMode::Arguments+4
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    lda #0
    ldx #5
    ldy #HIGHEST_COLOR
    jsr GraphicsMode::ClampArgument
    lda #0
    ldx #3
    jsr GraphicsMode::ClampArgument
    lda #0
    ldx #1
    jsr GraphicsMode::ClampArgument
    jsr MakeMask
    ldx #3
    jsr MakeMask
    WriteCommand CODE_SET_COLOR_TABLE, 6
    ReturnToBasic

    ;; Makes a color the driver's mask of 16 colors with only that one: color 15 is the first byte's bit 7, and color 0
    ;; the second byte's bit 0.
    ;; In: X = the color, counted from <GraphicsMode::Command>
    ;; Uses: A, X, Y
    MakeMask:
    lda GraphicsMode::Command,X
    cmp #8
    and #7
    tay
    lda #0
    sta GraphicsMode::Command,X
    sta GraphicsMode::Command+1,X
    lda Bits,Y
    bcs StoreMask                           ; 8 to 15
    inx

    ;; Stores the color's bit.
    StoreMask:
    sta GraphicsMode::Command,X
    rts

    ;; Each bit of a byte.
    Bits:
    .byte 1, 2, 4, 8, $10, $20, $40, $80
    EndProcedure 24
.endproc

;; `PERFORM PENCOLOR(%COLOR)`: sets the color dots, lines and characters are drawn in, 0 to 15.
;; In: S = the stack, with the argument under the return address
;; Errors: as <GraphicsMode>'s
;; Also: PENCOLOR (BBINV)
.proc SetPenColor
    PullReturnAddress
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    lda #0
    ldx #1
    ldy #HIGHEST_COLOR
    jsr GraphicsMode::ClampArgument
    WriteCommand CODE_PEN_COLOR, 2
    ReturnToBasic
    EndProcedure 11
.endproc

;; `PERFORM FILLCOLOR(%COLOR)`: sets the color of <FillViewport>, and of the 0 bits of characters and images, 0 to 15.
;; In: S = the stack, with the argument under the return address
;; Errors: as <GraphicsMode>'s
;; Also: FILLCOLO (BBINV)
.proc SetFillColor
    PullReturnAddress
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    lda #0
    ldx #1
    ldy #HIGHEST_COLOR
    jsr GraphicsMode::ClampArgument
    WriteCommand CODE_FILL_COLOR, 2
    ReturnToBasic
    EndProcedure 11
.endproc

;; `PERFORM FILLPORT`: fills the viewport with the fill color.
;; Errors: as <GraphicsMode>'s
;; Also: FILLPORT (BBINV)
.proc FillViewport
    jsr GraphicsMode::Prepare
    WriteCommand CODE_CLEAR_VIEWPORT, 1
    rts
    EndProcedure 4
.endproc

;; `PERFORM MOVETO(%X,%Y)`: moves the pen without drawing. X counts from the left and Y from the bottom.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: MOVETO (BBINV)
.proc MoveTo
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    WriteCommand CODE_MOVE, 5
    ReturnToBasic
    EndProcedure 12
.endproc

;; `PERFORM MOVEREL(%X,%Y)`: moves the pen by a distance, without drawing.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: MOVEREL (BBINV)
.proc MoveRelative
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    ldx #1
    ldy #GraphicsMode::SettingsX-GraphicsMode::Settings
    jsr AddToPen
    ldx #3
    ldy #GraphicsMode::SettingsY-GraphicsMode::Settings
    jsr AddToPen
    WriteCommand CODE_MOVE, 5
    ReturnToBasic

    ;; Adds the pen's place to a distance.
    ;;
    ;; A sum past 32767 becomes 32767, and one below -32768 becomes -1, not the lowest number: just off the screen, on
    ;; the same side. The place takes the distance's place.
    ;; In: X = the distance, counted from <GraphicsMode::Command>; Y = the pen's X or Y, counted from
    ;;   <GraphicsMode::Settings>
    ;; Uses: A
    ;; Keeps: X, Y
    ;; Also: CALCABS (BBINV)
    AddToPen:
    clc
    lda GraphicsMode::Command,X
    adc GraphicsMode::Settings,Y
    sta GraphicsMode::Command,X
    lda GraphicsMode::Command+1,X
    adc GraphicsMode::Settings+1,Y
    sta GraphicsMode::Command+1,X
    bvc Added
    lda #$FF
    sta GraphicsMode::Command,X
    sta GraphicsMode::Command+1,X
    bcs Added                               ; two negative numbers
    lda #$7F
    sta GraphicsMode::Command+1,X

    ;; The sum is in place.
    Added:
    rts
    EndProcedure 24
.endproc

;; `PERFORM DOTAT(%X,%Y)`: moves the pen and draws a dot there.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: DOTAT (BBINV)
.proc DrawDot
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    WriteCommand CODE_DOT, 5
    ReturnToBasic
    EndProcedure 12
.endproc

;; `PERFORM DOTREL(%X,%Y)`: moves the pen by a distance and draws a dot there.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: DOTREL (BBINV)
.proc DrawDotRelative
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    ldx #1
    ldy #GraphicsMode::SettingsX-GraphicsMode::Settings
    jsr MoveRelative::AddToPen
    ldx #3
    ldy #GraphicsMode::SettingsY-GraphicsMode::Settings
    jsr MoveRelative::AddToPen
    WriteCommand CODE_DOT, 5
    ReturnToBasic
    EndProcedure 15
.endproc

;; `PERFORM LINETO(%X,%Y)`: draws a line from the pen to a place, and leaves the pen there.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: LINETO (BBINV)
.proc DrawLine
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    WriteCommand CODE_LINE, 5
    ReturnToBasic
    EndProcedure 12
.endproc

;; `PERFORM LINEREL(%X,%Y)`: draws a line from the pen to a distance from it, and leaves the pen there.
;; In: S = the stack, with the arguments under the return address
;; Errors: as <GraphicsMode>'s
;; Also: LINEREL (BBINV)
.proc DrawLineRelative
    PullReturnAddress
    PullWord GraphicsMode::Arguments+2
    PullWord GraphicsMode::Arguments
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    ldx #1
    ldy #GraphicsMode::SettingsX-GraphicsMode::Settings
    jsr MoveRelative::AddToPen
    ldx #3
    ldy #GraphicsMode::SettingsY-GraphicsMode::Settings
    jsr MoveRelative::AddToPen
    WriteCommand CODE_LINE, 5
    ReturnToBasic
    EndProcedure 15
.endproc

;; `PERFORM RELEASE`: gives graphics memory back to BASIC: 32K becomes 16K, 16K becomes 8K, and 8K becomes none.
;;
;; The mode stays, so a program first sets one that fits in what is left: the driver refuses to draw, or to change the
;; mode, without the memory its mode needs. With none left, the next procedure resets the driver and takes memory again
;; (<GraphicsMode::Prepare>).
;; Errors: as <GraphicsMode>'s
;; Also: RELEASE (BBINV)
.proc ReleaseMemory
    jsr GraphicsMode::Prepare
    lda GraphicsMemoryPages
    beq Done
    lsr
    and #HALVED_PAGES                       ; 8K's half is none
    sta GraphicsMode::Command
    jsr GraphicsMode::MoveProgram
    lda GraphicsMode::Command
    sta GraphicsMemoryPages
    bne Done
    inc GraphicsMode::DriverState

    ;; Returns.
    Done:
    rts
    EndProcedure 5
.endproc

;; `PERFORM GSAVE.NAME$`: writes the screen to a file of type <FILE_TYPE_PICTURE>, with the mode in it at
;; <PICTURE_MODE>.
;;
;; The file is all the memory the mode's first page needs, from the page drawing uses. The file is written with the
;; driver's parameters, which are put back at the end: SOS's error once the file is open, such as for a full disk, skips
;; that and leaves the file open. The next procedures then write to the file, not the driver, and not their commands but
;; the screen from where this did, or from the array for one with an `@` argument: they set only the low byte of the
;; length.
;; In: TextPointer = the name
;; Errors: as <GraphicsMode>'s, and <ERROR_TYPE_MISMATCH> = a file of another type
;; Also: GSAVE (BBINV)
.proc SavePicture
    jsr GraphicsMode::Prepare
    ldx #4

    ;; Keeps the write's parameters for the driver.
    KeepParameter:
    lda GraphicsMode::WriteReference,X
    sta GraphicsMode::Command,X
    dex
    bpl KeepParameter
    lda #ROUTINE_OPEN_FILE
    sta ModuleRoutineNumber
    lda #OPEN_AS_ALLOWED
    ldx #FILE_TYPE_PICTURE
    jsr ModuleCallJump
    sta GraphicsMode::WriteReference
    sta GraphicsMode::CloseReference
    lda #<ReferencePointers                 ; the screen is where this pointer points
    sta GraphicsMode::WriteBuffer
    lda #>ReferencePointers
    sta GraphicsMode::WriteBuffer+1
    sta GraphicsMode::WriteCount
    sta ReferencePointers
    lda #SCREEN_X_BYTE
    sta ReferencePointersXByte
    jsr GraphicsMode::GetSettings
    ldx GraphicsMode::SettingsMode
    lda GraphicsMode::ScreenPages,X
    sta ReferencePointers+1
    txa
    and #SECOND_PAGE-1
    tax
    ldy #PICTURE_MODE
    sta (ReferencePointers),Y
    lda GraphicsMode::MemoryPages,X
    sta GraphicsMode::WriteCount+1
    jsr GraphicsMode::WriteDriver
    jsr GraphicsMode::CloseFile
    ldx #4

    ;; Puts the write's parameters back.
    RestoreParameter:
    lda GraphicsMode::Command,X
    sta GraphicsMode::WriteReference,X
    dex
    bpl RestoreParameter
    rts
    EndProcedure 17
.endproc

;; `PERFORM GLOAD.NAME$`: reads a picture into the screen page drawing uses, in the picture's mode.
;;
;; It reads the start of the file first, for the mode at <PICTURE_MODE>, and sets that through <GraphicsMode> if it is
;; another. SOS's error once the file is open leaves the driver's read parameters and the size in
;; <GraphicsMode::SettingsList> changed, as in <SavePicture>.
;; In: TextPointer = the name
;; Errors: as <GraphicsMode>'s, and <ERROR_TYPE_MISMATCH> = a file of another type
;; Also: GLOAD (BBINV)
.proc LoadPicture
    ;; The picture's start, which the read puts in the driver's command, its settings and what follows.
    PictureStart = GraphicsMode::Command

    ;; The screen's mode, 0 to 3, and then the picture's. This and what follows are in the settings' memory, after the
    ;; picture's start.
    Mode = GraphicsMode::Settings+$71

    ;; <SECOND_PAGE> if drawing uses the second screen page, or 0.
    Page = Mode+1

    ;; The settings' size, which the read overwrites.
    KeptSize = Page+1

    ;; The read's parameters for the driver.
    KeptParameters = KeptSize+1

    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    lda GraphicsMode::SettingsMode
    and #SECOND_PAGE-1
    sta Mode
    lda GraphicsMode::SettingsMode
    and #SECOND_PAGE
    sta Page
    lda GraphicsMode::SettingsList
    sta KeptSize
    ldx #4

    ;; Keeps the read's parameters for the driver.
    KeepParameter:
    lda GraphicsMode::ReadReference,X
    sta KeptParameters,X
    dex
    bpl KeepParameter
    lda #ROUTINE_OPEN_FILE
    sta ModuleRoutineNumber
    lda #OPEN_READ
    ldx #FILE_TYPE_PICTURE
    jsr ModuleCallJump
    sta GraphicsMode::ReadReference
    sta GraphicsMode::CloseReference
    sta GraphicsMode::MarkReference
    lda #PICTURE_MODE+1
    sta GraphicsMode::ReadCount
    jsr GraphicsMode::ReadFile
    ldx PictureStart+PICTURE_MODE
    cpx Mode
    beq ReadScreen
    lda #0                                  ; the arguments, for GRAFIXMODE
    pha
    stx Mode
    txa
    pha
    lda #0
    pha
    lda Page
    lsr
    lsr
    adc #1                                  ; page 1 or 2; the carry is clear
    pha
    jsr GraphicsMode

    ;; Reads the whole picture into the screen.
    ReadScreen:
    lda #<ReferencePointers
    sta GraphicsMode::ReadBuffer
    lda #>ReferencePointers
    sta GraphicsMode::ReadBuffer+1
    sta GraphicsMode::ReadCount
    sta ReferencePointers
    lda #SCREEN_X_BYTE
    sta ReferencePointersXByte
    lda Mode
    ora Page
    tax
    lda GraphicsMode::ScreenPages,X
    sta ReferencePointers+1
    ldx Mode
    lda GraphicsMode::MemoryPages,X
    sta GraphicsMode::ReadCount+1
    jsr GraphicsMode::RewindFile
    jsr GraphicsMode::ReadFile
    jsr GraphicsMode::CloseFile
    lda KeptSize
    sta GraphicsMode::SettingsList
    ldx #4

    ;; Puts the read's parameters back.
    RestoreParameter:
    lda KeptParameters,X
    sta GraphicsMode::ReadReference,X
    dex
    bpl RestoreParameter
    rts
    EndProcedure 36
.endproc

;; `EXFN%.XYCOLOR`: the color of the dot under the pen, 0 to 15, or -1 when the pen is off the screen.
;; In: S = the stack, with the 4 bytes BASIC pushes for a result under the return address
;; Out: S = the stack, with the color on it, its low byte on top
;; Errors: as <GraphicsMode>'s
;; Also: XYCOLOR (BBINV)
.proc ColorAtPen
    PullReturnAddress
    pla                                     ; the room for a real, of which an integer takes two bytes
    pla
    pla
    pla
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::ReadFile
    lda GraphicsMode::Command
    bpl PushColor
    lda #$FF
    pha
    pha
    bne Return                              ; always

    ;; The low four bits are the color.
    PushColor:
    lda #0
    pha
    lda GraphicsMode::Command
    and #$0F
    pha

    ;; Returns.
    Return:
    ReturnToBasic
    EndProcedure 8
.endproc

;; `EXFN%.XLOC`: the pen's X.
;; In: S = the stack, with the 4 bytes BASIC pushes for a result under the return address
;; Out: S = the stack, with the X on it, its low byte on top
;; Errors: as <GraphicsMode>'s
;; Also: XLOC (BBINV)
.proc PenX
    PullReturnAddress
    pla                                     ; the room for a real, of which an integer takes two bytes
    pla
    pla
    pla
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    lda GraphicsMode::SettingsX+1
    pha
    lda GraphicsMode::SettingsX
    pha
    ReturnToBasic
    EndProcedure 8
.endproc

;; `EXFN%.YLOC`: the pen's Y.
;; In: S = the stack, with the 4 bytes BASIC pushes for a result under the return address
;; Out: S = the stack, with the Y on it, its low byte on top
;; Errors: as <GraphicsMode>'s
;; Also: YLOC (BBINV)
.proc PenY
    PullReturnAddress
    pla                                     ; the room for a real, of which an integer takes two bytes
    pla
    pla
    pla
    jsr GraphicsMode::Prepare
    jsr GraphicsMode::GetSettings
    lda GraphicsMode::SettingsY+1
    pha
    lda GraphicsMode::SettingsY
    pha
    ReturnToBasic
    EndProcedure 8
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry PenY
    ProcedureEntry PenX
    ProcedureEntry ColorAtPen
    ProcedureEntry LoadPicture
    ProcedureEntry SavePicture
    ProcedureEntry ReleaseMemory
    ProcedureEntry DrawLineRelative
    ProcedureEntry DrawLine
    ProcedureEntry DrawDotRelative
    ProcedureEntry DrawDot
    ProcedureEntry MoveRelative
    ProcedureEntry MoveTo
    ProcedureEntry FillViewport
    ProcedureEntry SetFillColor
    ProcedureEntry SetPenColor
    ProcedureEntry SetColorTable
    ProcedureEntry SetViewport
    ProcedureEntry TransferMode
    ProcedureEntry DrawImage
    ProcedureEntry SystemFont
    ProcedureEntry NewFont
    ProcedureEntry GraphicsOn
    ProcedureEntry InitializeGraphics
    ProcedureEntry GraphicsMode
    EndDictionary 24

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "GRAFIXMO", 1, 2
    ProcedureRecord "INITGRAF", 2, 0
    ProcedureRecord "GRAFIXON", 3, 0
    ProcedureRecord "NEWFONT ", 4, 3
    ProcedureRecord "SYSFONT ", 5, 0
    ProcedureRecord "DRAWIMAG", 6, 6
    ProcedureRecord "XFROPTIO", 7, 1
    ProcedureRecord "VIEWPORT", 8, 4
    ProcedureRecord "SETCTAB ", 9, 3
    ProcedureRecord "PENCOLOR", 10, 1
    ProcedureRecord "FILLCOLO", 11, 1
    ProcedureRecord "FILLPORT", 12, 0
    ProcedureRecord "MOVETO  ", 13, 2
    ProcedureRecord "MOVEREL ", 14, 2
    ProcedureRecord "DOTAT   ", 15, 2
    ProcedureRecord "DOTREL  ", 16, 2
    ProcedureRecord "LINETO  ", 17, 2
    ProcedureRecord "LINEREL ", 18, 2
    ProcedureRecord "RELEASE ", 19, 0
    ProcedureRecord "GSAVE   ", 20, 0
    ProcedureRecord "GLOAD   ", 21, 0
    FunctionRecord "XYCOLOR ", 22
    FunctionRecord "XLOC    ", 23
    FunctionRecord "YLOC    ", 24
