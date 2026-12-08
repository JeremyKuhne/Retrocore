; retrocore: style=strict ignore=unlinked-name:PAL|SCREEN -- the television standard and the kernal call SCREEN in prose
; COMMODORE 64 KERNAL: THE SCREEN EDITOR AND THE KEYBOARD ($E500-$ED08)
;
; The screen is 25 rows of 40 columns, but the editor works in logical lines of up to two rows (80 characters): a line
; typed or printed past a row's end takes the row below. Editor::LineLinks holds one byte a row, which says whether the
; row starts a line and which page of screen memory it is in; Editor::Line points at the cursor's line, Editor::Column
; is the cursor's column in it, 0 to 79, and Editor::Row its row on the screen. Each character's colour is in the colour
; RAM at $D800, at the same offset as the character is in screen memory; Editor::ColourLine points at the cursor's line
; there.
;
; The 64's editor is the VIC-20's, for the VIC-II and two rows a line. Its three revisions differ here: -03 makes
; PlaceCursor point Editor::ColourLine at the line too, compares the cursor's row with the input row before going back
; to the line's start (FindInputRow), and clears rows in the text colour, where -02 clears them in the background colour
; and -01 in white; -02 and -03 also set the VIC-II's raster compare to line 311, for start-up's test of PAL.

.scope Editor continued

; The editor's first part: its constants, the kernal calls SCREEN, PLOT and IOBASE, start-up, the keyboard input and
; the end of ScreenOut.


; Character codes (PETSCII) the editor acts on. A control code with bit 7 set is the same key with SHIFT: shifted DEL
; is INST, shifted cursor down is cursor up, and so on.

;; A space.
SPACE_CHARACTER = $20

;; The quote, which turns quote mode on and off.
QUOTE_CHARACTER = $22

;; DEL, which deletes the character left of the cursor. Shifted ($94), it is INST, which opens a space at the cursor.
DELETE_CHARACTER = $14

;; Cursor down. Shifted ($91), cursor up.
CURSOR_DOWN = $11

;; RVS ON: the characters after it print reversed. Shifted ($92), RVS OFF.
REVERSE_ON = $12

;; HOME: the cursor to the top left. Shifted ($93), CLR, which clears the screen too.
CURSOR_HOME = $13

;; Cursor right. Shifted ($9D), cursor left.
CURSOR_RIGHT = $1D

;; CHR$(14): switches the screen to the character set with lower case.
LOWER_CASE = $0E

;; CHR$(142): switches back to the set with upper case and graphics.
UPPER_CASE = $8E

;; CHR$(8): locks the character set, so SHIFT with C= no longer switches it.
LOCK_CASE = $08

;; CHR$(9): unlocks the character set.
UNLOCK_CASE = $09

;; The code the RUN/STOP key gives without SHIFT.
STOP_KEY = $03

;; The code shifted RUN/STOP gives: <Input> types LOAD and RUN for it.
RUN_KEY = $83

;; Pi, as programs print it and as CHRIN returns it.
PI_CHARACTER = $FF

;; Pi as <Input> first converts it from its screen code, before it becomes <PI_CHARACTER>.
PI_FROM_SCREEN = $DE

;; A character code's bit 7: the shifted half of the codes, $80-$FF.
SHIFTED_BIT = $80

;; A character code's bit 6: with bit 5 clear, the code is a letter, $40-$5F, or with bit 7 too a graphic, $C0-$DF.
LETTER_GROUP = $40

;; The first of the codes $60-$7F, which print the graphics of $C0-$DF.
FIRST_DUPLICATE = $60

;; Clears bit 5, which turns the codes $60-$7F into the screen codes $40-$5F.
DUPLICATE_MASK = $DF

;; A code's bits 0-5: a character's place in its group of 64, which its screen code shares.
CHARACTER_BITS = $3F

; Screen codes, the bytes screen memory holds.

;; A screen code's bit 7: the character reversed.
SCREEN_REVERSED = $80

;; A screen code's bit 6: the character set's second quarter, the shifted characters ($40-$7F).
SCREEN_SHIFTED = $40

;; Pi's screen code.
PI_SCREEN_CODE = $5E

;; The characters shifted RUN/STOP types, the length of <RunKeyText>.
RUN_KEY_TEXT_LENGTH = 9

; The line links in LineLinks.

;; A link's bit 7: the row starts a logical line; clear, it continues the row above.
LINE_START = $80

;; A link's bits 0-1: the low bits of the row's page in screen memory, which <ScreenPage> is ORed onto; the colour
;; RAM's page for the row takes them too.
LINK_PAGE = $03

;; The byte after the last link, <ClearScreen>'s end marker: a line start, so a search down for one stops there.
LINKS_END = $FF

; The VIC-II.

;; The VIC-II's registers, $D000-$D02E, that <InitializeVic> sets.
VIC_REGISTER_COUNT = 47

;; <VicControl1> at start-up, in <VicSetup>: the display on, 25 rows, and the vertical scroll at 3, the rows' usual
;; place (bits 0-2).
VIC_CONTROL_START = VIC_DISPLAY_ON | VIC_TWENTY_FIVE_ROWS | 3

;; <VicMemorySetup> at start-up, in <VicSetup>: the screen at <ScreenMemory> (bits 4-7, in steps of 1K), and the
;; character set with upper case and graphics, which the VIC-II sees at $1000 (bits 1-3, in steps of 2K).
VIC_MEMORY_START = (ScreenMemory / $0400) << 4 | ($1000 / $0800) << 1

;; <CaseSwitchLock>'s bit 7: SHIFT with C= does not switch the character set.
CASE_LOCKED = $80

; The cursor.

;; Jiffies to the cursor's first blink at start-up. <Initialize> also puts it in <BlinkOff>, so the cursor does not
;; blink until input waits for a key.
BLINK_START = 12

;; Jiffies to the cursor's next blink after a character is put on the screen.
BLINK_AFTER_PRINT = 2

;; The colour codes in <ColourCodes>, one for each of the sixteen character colours.
COLOUR_CODE_COUNT = 16

; The keyboard. Its 64 keys are a matrix of 8 columns and 8 rows, on CIA 1: KeyboardColumns, its port A, drives the
; columns, a bit low for each column read, and KeyboardRows, its port B, reads the rows, a bit low for each key down in
; those columns. A key's matrix code is its column times 8 plus its row.

;; The matrix code <KeyDown> and <LastKey> hold when no key is down, which each key table maps to $FF.
NO_KEY = 64

;; <KeyboardRows> with no key down.
NO_ROWS = $FF

;; A key table's entry for a key with no character, which is not put in the buffer.
NO_CHARACTER = $FF

;; <KeyboardColumns> with only column 0 driven, the first the scan reads.
FIRST_COLUMN = $FE

;; The rows each column has.
MATRIX_ROWS = 8

;; <ShiftKeys>'s bit 0, and the left and right SHIFT keys' entry in <UnshiftedKeys>: SHIFT is down.
SHIFT_DOWN = 1

;; <ShiftKeys>'s bit 1, and the C= key's entry: the Commodore key is down.
COMMODORE_DOWN = 2

;; <ShiftKeys>'s bit 2, and the CTRL key's entry: CTRL is down.
CONTROL_DOWN = 4

;; <KeyboardColumns> with only column 7 driven: the column CTRL is in, at row 2.
CONTROL_COLUMN = $7F

;; <KeyboardRows> with only row 2 low: CTRL down, with nothing else in its column.
CONTROL_ALONE = $FB

;; <KeyboardColumns> with only column 7 driven: the column the STOP key is in, at row 7, which the jiffy clock's tick
;; reads for the STOP key. On the 64 it is CTRL's column too.
STOP_COLUMN = $7F

;; <ControlKeys>' entry in <KeyTables>, which CTRL picks with or without the other shift keys.
CONTROL_TABLE = 3

;; The keyboard buffer's size at start-up, in <KeyboardBufferSize>. <Initialize> also starts <RepeatDelay> at it.
KEYBOARD_BUFFER_LENGTH = 10

;; Jiffies a new key is held before it starts to repeat.
REPEAT_DELAY_JIFFIES = 16

;; Jiffies between the repeats of a held key.
REPEAT_JIFFIES = 4

;; The kernal call IOBASE: X and Y are the address of CIA 1, $DC00, so a program finds the I/O through the call
;; rather than by a fixed address.
;; Commodore's listings and *Mapping the Commodore 64* name it IOBASE (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalIoBase>.
;; Out:   X = $00, the low byte, Y = $DC, the high byte
;; Keeps: A
.proc IoBase
    ldx #<Cia1PortA
    ldy #>Cia1PortA
    rts
.endproc

;; The kernal call SCREEN: the screen's size, 40 columns by 25 rows.
;; *Mapping the Commodore 64* names it SCREEN (M64, M64C), the name of <KernalScreenSize>.
;; Out:   X = 40, the columns, Y = 25, the rows
;; Keeps: A
;; Also: SCRORG (K64R1, K64R2, K64R3)
.proc ScreenSize
    ldx #SCREEN_COLUMNS
    ldy #SCREEN_ROWS
    rts
.endproc

; retrocore: ignore=keeps:carry -- moving, carry comes clear, and PlaceCursor's sums stay below 256 for a valid column
;; The kernal call PLOT: reads the cursor's place, or moves the cursor.
;;
;; With carry clear the cursor moves to row X, column Y, which are not checked, and returns them as <Plot::Read>
;; does, so Y then is the column in the logical line: Y plus 40 when row X continues the line above.
;; Commodore's listings and *Mapping the Commodore 64* name it PLOT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalPlot>.
;; In:    carry = set to read the place, clear to move the cursor, X = the row, Y = the column (to move)
;; Out:   X = the cursor's row, 0-24, Y = its column in its logical line, 0-79
;; Keeps: carry
.proc Plot
    bcs Read
    stx Row
    sty Column
    jsr PlaceCursor

    ;; Reads the cursor's place back.
    ;; Also: PLOT10 (K64R1, K64R2, K64R3)
    Read:
    ldx Row
    ldy Column
    rts
.endproc

;; CINT: resets the devices and the VIC-II, sets the editor's variables, and clears the screen.
;;
;; The reset and the jump table's CINT entry call it, directly in -01 and through start-up's PAL test in -02 and -03;
;; BRK and RUN/STOP with RESTORE call it directly.
;; Commodore's listings and *Mapping the Commodore 64* name it CINT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalInitializeEditor>.
;; In:    ScreenPage = the screen's page, $04 from the RAM test at start-up
.proc Initialize
    jsr ResetDevices

    ; Not locked: SHIFT with C= switches the character set. The cursor isn't showing.
    lda #0
    sta CaseSwitchLock
    sta CursorShown

    ; The shift keys pick the key tables through SelectKeyTable.
    lda #<SelectKeyTable
    sta KeyTableSetup
    lda #>SelectKeyTable
    sta KeyTableSetup + 1

    ; The keyboard buffer's size, the key repeat's timing and the text colour.
    lda #KEYBOARD_BUFFER_LENGTH
    sta KeyboardBufferSize
    sta RepeatDelay
    lda #COLOUR_LIGHT_BLUE
    sta TextColour
    lda #REPEAT_JIFFIES
    sta RepeatInterval

    ; The cursor does not blink until input waits.
    lda #BLINK_START
    sta BlinkCountdown
    sta BlinkOff
    ; Falls into ClearScreen.
.endproc

;; Clears the screen: makes every row a line of its own, fills every row with spaces, and homes the cursor.
;;
;; The rows' colour is white in -01, the background colour in -02, and the text colour in -03 (<ClearRow>). Called
;; by CLR, shifted HOME.
;;
;; The 64's 26 links fill $D9-$F2, so the end marker this writes after them lands in <ColourLine>'s low byte, $F3, which
;; the first <ClearRow> overwrites: a slip from the VIC-20's code, where the marker follows its 24 links. The searches
;; down the links stop at the 26th, a line's start that nothing clears, before they would reach it.
;; In:    ScreenPage = the screen's page
;; Also: CLSR (K64R1, K64R2, K64R3)
.proc ClearScreen
    lda ScreenPage
    ora #LINE_START
    tay
    lda #0
    tax

    ;; Each row's link: a line's start, in the page the row starts in. 26 links, the last for a row just below the
    ;; screen, where the cursor may be for a moment before the screen scrolls.
    ;; Also: LPS1 (K64R1, K64R2, K64R3)
    NextLink:
    sty LineLinks,x
    clc
    adc #SCREEN_COLUMNS
    bcc SamePage
    iny

    ;; The next row starts in the same page as this one.
    ;; Also: LPS2 (K64R1, K64R2, K64R3)
    SamePage:
    inx
    cpx #SCREEN_ROWS + 1
    bne NextLink
    lda #LINKS_END
    sta LineLinks,x
    ldx #SCREEN_ROWS - 1

    ;; Clears the rows, from the bottom one up.
    ;; Also: CLEAR1 (K64R1, K64R2, K64R3)
    NextRow:
    jsr ClearRow
    dex
    bpl NextRow
    ; Falls into Home.
.endproc

;; HOME: moves the cursor to the top left.
;; Out:   Row = 0, Column = 0, Line = the top row's address, LineLength = the line's last column, ColourLine = the
;;          line's colour address (-03 only)
;; Also: NXTD (K64R1, K64R2, K64R3)
.proc Home
    ldy #0
    sty Column
    sty Row
    ; Falls into PlaceCursor.
.endproc

;; Finds the logical line the cursor is in, from <Row> and <Column>: the line's first row, the cursor's column in the
;; line, and the line's length.
;;
;; -03 points <ColourLine> at the line's colour too, through <SetColourPointer>, so that DEL from a line's first column
;; colours the line it goes to (<ScreenOut::NoInserts>); -01 and -02 leave <ColourLine> as it was, and return with
;; A = <LineLength>. To make room, -03 sets <Line> through <SetLinePointer>, the same code -01 and -02 have here.
;; In:    Row = the cursor's row, Column = its column in that row, or in the line from that row
;; Out:   Line = the line's first row's address, Column = the cursor's column in the line, LineLength = the line's last
;;          column, 39 or 79, ColourLine = the line's colour address (-03 only), A = <LineLength> (-01 and -02) or
;;          <ColourLine>'s high byte (-03), X = the row after the line, negative = set, zero = clear
;; Also: STUPT (K64R1, K64R2, K64R3)
.proc PlaceCursor
    ldx Row
    lda Column

    ;; Back up to the line's first row, adding 40 to the column for each row above the cursor's.
    ;; Also: FNDSTR (K64R1, K64R2, K64R3)
    FindLineStart:
    ldy LineLinks,x
    bmi LineStartFound
    clc
    adc #SCREEN_COLUMNS
    sta Column
    dex
    bpl FindLineStart

    ;; The line's first row is row X: <Line> = its address, from the page in its link and the low byte in <RowStarts>.
    ;; Also: STOK (K64R1, K64R2, K64R3)
    LineStartFound:
    .if REVISION <= 2
    lda LineLinks,x
    and #LINK_PAGE
    ora ScreenPage
    sta Line + 1
    lda RowStarts,x
    sta Line
    .else
    jsr SetLinePointer
    .endif
    lda #SCREEN_COLUMNS - 1
    inx

    ;; On down the rows that continue the line, adding 40 to its length for each.
    ;; Also: FNDEND (K64R1, K64R2, K64R3)
    FindLineEnd:
    ldy LineLinks,x
    bmi Done
    clc
    adc #SCREEN_COLUMNS
    inx
    bpl FindLineEnd

    ;; <LineLength> = the line's last column; -03 then points <ColourLine> at the line's colour.
    ;; Also: STDONE (K64R1, K64R2, K64R3)
    Done:
    sta LineLength
    .if REVISION = 3
    jmp SetColourPointer
    .else
    rts
    .endif
.endproc

.if REVISION = 3
;; -03's patch for keyboard input: leaves X alone when it is the input row, <InputRow>, and otherwise backs it up to the
;; first row of its line, for <Input> to compare with the input row.
;;
;; -01 and -02 always back up (<AdvanceCursor::FindLineStart>), so when input started on a line's second row, after a
;; prompt longer than a row, the row they find is never the input row, and the answer is read from the line's start,
;; prompt and all. Commodore's listing calls it the fix for INPUT with a prompt past 40 characters.
;; In:    X = the cursor's row
;; Out:   X = the cursor's row, if it is <InputRow>, or the first row of its line, with Line = that row's address
;; Keeps: Y
;; Also: FINPUT (K64R3)
.proc FindInputRow
    cpx InputRow
    beq Done
    jmp AdvanceCursor::FindLineStart

    ;; The cursor is on the input row: returns.
    ;; Also: FINPUX (K64R3)
    Done:
    rts
    nop                             ; fill, so the routines after stay where -02 has them
.endproc
.endif

;; Resets the devices and the VIC-II and homes the cursor, without clearing the screen.
;;
;; Nothing in the ROM calls it; the listing calls it the 'PANIC NMI ENTRY'.
;; Also: VPAN (K64R1, K64R2, K64R3)
.proc ResetScreen
    jsr ResetDevices
    jmp Home
.endproc

;; Makes the screen the output device and the keyboard the input device, and resets the VIC-II's registers.
;; Out:   OutputDevice = 3, the screen, InputDevice = 0, the keyboard, X = 0
;; Keeps: Y
;; Also: PANIC (K64R1, K64R2, K64R3)
.proc ResetDevices
    lda #DEVICE_SCREEN
    sta OutputDevice
    lda #DEVICE_KEYBOARD
    sta InputDevice
    ; Falls into InitializeVic.
.endproc

;; Loads the VIC-II's 47 registers from <VicSetup>.
;;
;; The table has 46 bytes, so the last register, sprite 7's colour, takes the byte after it: <RunKeyText>'s L, $4C,
;; which makes the colour 12, grey. A slip; no sprite is on at start-up.
;; Out:   X = 0
;; Keeps: Y
;; Also: INITV (K64R1, K64R2, K64R3)
.proc InitializeVic
    ldx #VIC_REGISTER_COUNT

    ;; Each register, from the last.
    ;; Also: PX4 (K64R1, K64R2, K64R3)
    Next:
    lda VicSetup - 1,x
    sta VicRegisters - 1,x
    dex
    bne Next
    rts
.endproc

;; Takes the first key from the keyboard buffer and moves the others up.
;;
;; The buffer must hold a key. The caller masks interrupts, so the keyboard scan does not add a key meanwhile; this
;; enables them again. GETIN from the keyboard comes here.
;; In:    KeyboardBufferCount = the keys in the buffer, 1 or more, interrupt = set
;; Out:   A = the key, Y = the key, carry = clear, interrupt = clear
;; Also: LP2 (K64R1, K64R2, K64R3, M64, M64C)
.proc TakeKey
    ldy KeyboardBuffer
    ldx #0

    ;; Moves each key up one.
    ;; Also: LP1 (K64R1, K64R2, K64R3)
    Shift:
    lda KeyboardBuffer + 1,x
    sta KeyboardBuffer,x
    inx
    cpx KeyboardBufferCount
    bne Shift
    dec KeyboardBufferCount
    tya
    cli
    clc
    rts
.endproc

;; CHRIN from the keyboard: the screen editor's line input.
;;
;; It prints each key typed (moving the cursor, editing the screen), until RETURN; then it reads the logical line the
;; cursor is in back from the screen, a character each call. The routine starts at the echo of a typed key; callers
;; enter at <Input::NextCharacter>, which saves X and Y for the return. When the cursor's line starts on <InputRow>, as
;; when INPUT's prompt is on it, the line is read from <InputColumn>, past the prompt; otherwise from its start. -03
;; also takes the line from <InputColumn> when the cursor is on <InputRow> itself, the line's second row when a prompt
;; filled the first (`FindInputRow`). Trailing spaces are left off. With the screen as the input device, CHRIN sets
;; <LineEnd> to the line's last column, so that column comes back as RETURN.
;; In:    A = the key to print (at the start), InputRow = the row input started on, InputColumn = the column
;; Out:   A = the character, RETURN at the line's end, carry = clear
;; Keeps: X, Y
;; Entry:
;;   NextCharacter = CHRIN's entry: the line's next character, after waiting for the line to be typed if none is
;;     being read (<InputFromScreen> = 0).
;; Also: LOOP4 (K64R1, K64R2, K64R3)
.proc Input
    jsr ScreenOut

    ;; Waits for a key in the buffer, with the cursor blinking; while it waits <ScrollDownOff> is 0, and with a key it
    ;; is non-zero, so a line typed past a row's end opens a new row below.
    ;; Also: LOOP3 (K64R1, K64R2, K64R3)
    WaitForKey:
    lda KeyboardBufferCount
    sta BlinkOff
    sta ScrollDownOff
    beq WaitForKey

    ; A key: the character under the cursor goes back, if the cursor is showing.
    sei
    lda CursorShown
    beq CursorRestored
    lda CharacterUnderCursor
    ldx ColourUnderCursor
    ldy #0
    sty CursorShown
    jsr Display

    ;; The cursor is off: takes the key.
    ;; Also: LP21 (K64R1, K64R2, K64R3)
    CursorRestored:
    jsr TakeKey
    cmp #RUN_KEY
    bne NotRun

    ; Shifted RUN/STOP: the buffer becomes LOAD and RUN, each with RETURN; any other keys in it are lost.
    ldx #RUN_KEY_TEXT_LENGTH
    sei
    stx KeyboardBufferCount

    ;; Copies <RunKeyText> into the buffer, from its last character, and waits again.
    ;; Also: LP23 (K64R1, K64R2, K64R3)
    TypeRun:
    lda RunKeyText - 1,x
    sta KeyboardBuffer - 1,x
    dex
    bne TypeRun
    beq WaitForKey

    ;; Any key but RETURN is printed, and the wait goes on.
    ;; Also: LP22 (K64R1, K64R2, K64R3)
    NotRun:
    cmp #CARRIAGE_RETURN
    bne Input
    ldy LineLength
    sty InputFromScreen

    ;; RETURN: back from the line's last column past the trailing spaces. Column 0 is not looked at.
    ;; Also: CLP5 (K64R1, K64R2, K64R3)
    FindLineEnd:
    lda (Line),y
    cmp #SPACE_CHARACTER
    bne LineEndFound
    dey
    bne FindLineEnd

    ;; <LineEnd> = the column after the last character. The line is then read from its start, or from <InputColumn> if
    ;; it is the line input started on.
    ;; Also: CLP6 (K64R1, K64R2, K64R3)
    LineEndFound:
    iny
    sty LineEnd
    ldy #0
    sty ScrollDownOff
    sty Column
    sty QuoteMode

    ; The input row has scrolled off the top (negative): from the start.
    lda InputRow
    bmi ReadScreen
    ldx Row
    .if REVISION <= 2
    ; -01 and -02: the first row of the cursor's line, compared with the input row.
    jsr AdvanceCursor::FindLineStart
    .else
    ; -03: the cursor's row, if it is the input row, or else its line's first row.
    jsr FindInputRow
    .endif
    cpx InputRow
    bne ReadScreen
    lda InputColumn
    sta Column
    cmp LineEnd
    bcc ReadScreen
    bcs LineDone

    ;; CHRIN's entry: saves Y and X, then waits for a line unless one is being read.
    ;; Also: LOOP5 (K64R1, K64R2, K64R3)
    NextCharacter:
    tya
    pha
    txa
    pha
    lda InputFromScreen
    beq WaitForKey

    ;; Reads the screen code at <Column> and converts it to a character code.
    ;; Also: LOP5 (K64R1, K64R2, K64R3)
    ReadScreen:
    ldy Column
    lda (Line),y

    ;; Keeps the screen code in <Character>, whose bits 5-7 the conversion tests.
    ;; Also: NOTONE (K64R1, K64R2, K64R3)
    SaveScreenCode:
    sta Character

    ;; The code's bits 0-5 stay. Shifted, <Character> gives the code's bit 7 (reversed) in carry, its bit 6 (shifted) in
    ;; negative and its bit 5 in overflow; a shifted screen code is a shifted character.
    ;; Also: LOP51 (K64R1, K64R2, K64R3)
    Convert:
    and #CHARACTER_BITS
    asl Character
    bit Character
    bpl CheckShift
    ora #SHIFTED_BIT

    ;; Inside quotes, a reversed screen code skips the letters' bit: $00-$1F come back as the control codes $00-$1F,
    ;; and $40-$5F as $80-$9F.
    ;; Also: LOP54 (K64R1, K64R2, K64R3)
    CheckShift:
    bcc CheckGraphic
    ldx QuoteMode
    bne Converted

    ;; Screen codes with bit 5 clear are the letters: $00-$1F become $40-$5F, and the shifted $40-$5F become $C0-$DF.
    ;; Codes with bit 5 set, $20-$3F and $60-$7F, become $20-$3F and $A0-$BF.
    ;; Also: LOP52 (K64R1, K64R2, K64R3)
    CheckGraphic:
    bvs Converted
    ora #LETTER_GROUP

    ;; The cursor moves on a column, and a quote turns quote mode on or off. The column at <LineEnd> comes back as
    ;; RETURN.
    ;; Also: LOP53 (K64R1, K64R2, K64R3)
    Converted:
    inc Column
    jsr ToggleQuote
    cpy LineEnd
    bne Return

    ;; The line's end: reading from the screen is over. RETURN is printed if the screen is the input device, or if the
    ;; output goes elsewhere: not when the keyboard is the input and the screen the output.
    ;; Also: CLP2 (K64R1, K64R2, K64R3)
    LineDone:
    lda #0
    sta InputFromScreen
    lda #CARRIAGE_RETURN
    ldx InputDevice
    cpx #DEVICE_SCREEN
    beq EchoReturn
    ldx OutputDevice
    cpx #DEVICE_SCREEN
    beq EndOfLine

    ;; Prints RETURN.
    ;; Also: CLP2A (K64R1, K64R2, K64R3)
    EchoReturn:
    jsr ScreenOut

    ;; A = RETURN, to return.
    ;; Also: CLP21 (K64R1, K64R2, K64R3)
    EndOfLine:
    lda #CARRIAGE_RETURN

    ;; Restores X and Y and returns the character, with pi as <PI_CHARACTER>.
    ;; Also: CLP1 (K64R1, K64R2, K64R3)
    Return:
    sta Character
    pla
    tax
    pla
    tay
    lda Character
    cmp #PI_FROM_SCREEN
    bne NotPi
    lda #PI_CHARACTER

    ;; Carry clear, and returns.
    ;; Also: CLP7 (K64R1, K64R2, K64R3)
    NotPi:
    clc
    rts
.endproc

; retrocore: ignore=keeps:A -- the LDA #QUOTE_CHARACTER runs only when CMP found A is that character, so it gives A back
;; A quote turns quote mode on or off.
;; In:    A = the character
;; Out:   QuoteMode = toggled, for a quote
;; Keeps: A, X, Y
;; Also: QTSWC (K64R1, K64R2, K64R3)
.proc ToggleQuote
    cmp #QUOTE_CHARACTER
    bne Done
    lda QuoteMode
    eor #1
    sta QuoteMode
    lda #QUOTE_CHARACTER

    ;; Returns.
    ;; Also: QTSWL (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; <ScreenOut>'s last step for a character with bit 7 set: adds <SCREEN_SHIFTED> to its screen code, then shows it as
;; <ShowCharacter::Unshifted> does.
;;
;; It is jumped to, inside <ScreenOut>, with its A, X and Y on the stack, and returns from it through
;; <ShowCharacter::Finish>.
;; In:    A = the character without bit 7, $20-$7F (at <ShowCharacter::Unshifted> and <ShowCharacter::Reversed>,
;;          the screen code)
;; Out:   A = the character <ScreenOut> was given, X = its X, Y = its Y, carry = clear, interrupt = clear
;; Entry:
;;   Unshifted = Shows the screen code as it is, reversed after RVS ON.
;;   Reversed = Shows the screen code reversed: a control code in quote mode or in an insert.
;;   Finish = <ScreenOut>'s return: restores Y, X and A, with carry clear and interrupts enabled; while inserts are
;;     open, quote mode is turned off. <ScreenOut> and the routines it jumps to end here.
;; Also: NXT33 (K64R1, K64R2, K64R3)
.proc ShowCharacter
    ora #SCREEN_SHIFTED

    ;; Shows the screen code as it is, reversed after RVS ON.
    ;; Also: NXT3 (K64R1, K64R2, K64R3)
    Unshifted:
    ldx Reverse
    beq UseInsert

    ;; Shows the screen code reversed: a control code in quote mode or in an insert.
    ;; Also: NC3 (K64R1, K64R2, K64R3)
    Reversed:
    ora #SCREEN_REVERSED

    ;; A character typed into an insert uses one of the spaces it opened.
    ;; Also: NVS (K64R1, K64R2, K64R3)
    UseInsert:
    ldx Inserts
    beq Show
    dec Inserts

    ;; Puts it at the cursor in <TextColour>, and moves the cursor on.
    ;; Also: NVS1 (K64R1, K64R2, K64R3)
    Show:
    ldx TextColour
    jsr Display
    jsr AdvanceCursor

    ;; <ScreenOut>'s return: restores Y, X and A, with carry clear and interrupts enabled; while inserts are open, quote
    ;; mode is turned off. <ScreenOut> and the routines it jumps to end here.
    ;; Also: LOOP2 (K64R1, K64R2, K64R3)
    Finish:
    pla
    tay
    lda Inserts
    beq RestoreRegisters
    lsr QuoteMode

    ;; Restores X and A.
    ;; Also: LOP2 (K64R1, K64R2, K64R3)
    RestoreRegisters:
    pla
    tax
    pla
    clc
    cli
    rts
.endproc

;; Moves the cursor on after a character is put on the screen, growing the line by a row past its last column.
;;
;; A line grows to two rows: while typing (<ScrollDownOff> non-zero) <InsertLine> opens a new row below; otherwise, as
;; when a program prints, the row below joins the line as it is, and the screen scrolls first if the line is at the
;; bottom. A line already 80 long ends, and the cursor goes to the next line.
;; In:    Column = the cursor's column, LineLength = the line's last column
;; Out:   Column = the cursor's new column, Row = its row, Line = its line's address,
;;   LineLength = the line's last column
;; Entry:
;;   JoinRow = Joins row X to the line above, makes the row below a line's start, and adds a row to <LineLength>
;;     (<InsertLine> enters here).
;;   FindLineStart = Points <Line> at the first row of row X's line (<Input> calls it in -01 and -02).
;; Also: WLOGIC (K64R1, K64R2, K64R3)
.proc AdvanceCursor
    jsr CheckRowForward
    inc Column
    lda LineLength
    cmp Column
    bcs Done
    cmp #LONGEST_LINE - 1
    beq LineFull
    lda ScrollDownOff
    beq GrowLine
    jmp InsertLine::FindLastRow

    ;; The line takes the row below as it is; if the cursor has gone below the bottom row (to row 25), the screen
    ;; scrolls up first.
    ;; Also: WLOG20 (K64R1, K64R2, K64R3)
    GrowLine:
    ldx Row
    cpx #SCREEN_ROWS
    bcc JoinRow
    jsr ScrollUp
    dec Row
    ldx Row

    ;; Joins row X to the line above, and makes the row below a line's start, in case it continued the line row X
    ;; belonged to (<InsertLine> enters here). The VIC-20 does the second step in a patch; the 64 has it in place.
    ;; Also: WLOG30 (K64R1, K64R2, K64R3)
    JoinRow:
    asl LineLinks,x
    lsr LineLinks,x
    inx
    lda LineLinks,x
    ora #LINE_START
    sta LineLinks,x
    dex

    ; The line is a row longer.
    lda LineLength
    clc
    adc #SCREEN_COLUMNS
    sta LineLength

    ;; Back to the first row of row X's line, which <SetLinePointer> points <Line> at (<Input> calls it in -01 and -02,
    ;; `FindInputRow` in -03). Row 0 is taken as a start without looking at its link.
    ;; Also: FINDST (K64R1, K64R2, K64R3)
    FindLineStart:
    lda LineLinks,x
    bmi LineStartFound
    dex
    bne FindLineStart

    ;; <Line> = that row's address.
    ;; Also: FINX (K64R1, K64R2, K64R3)
    LineStartFound:
    jmp SetLinePointer

    ;; The line is already 80 characters: the cursor goes to the next line's start.
    ;; Also: WLOG10 (K64R1, K64R2, K64R3)
    LineFull:
    dec Row
    jsr NextLine
    lda #0
    sta Column

    ;; Returns.
    ;; Also: WLGRTS (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Cursor left, or DEL, from the first column of a logical line: to the last column of the line above.
;;
;; On the top row it stays at column 0 and ends <ScreenOut>, dropping the caller's return.
;; In:    Row = the cursor's row
;; Out:   Row = the row above, Line = its line's address, LineLength = that line's last column, Column = the same,
;;          Y = the same, ColourLine = the line's colour address (-03 only)
;; Also: BKLN (K64R1, K64R2, K64R3)
.proc BackUpRow
    ldx Row
    bne Previous
    stx Column
    pla
    pla
    bne ShowCharacter::Finish       ; always: the return's high byte is not 0

    ;; The row above, at its line's last column.
    ;; Also: BKLN1 (K64R1, K64R2, K64R3)
    Previous:
    dex
    stx Row
    jsr PlaceCursor
    ldy LineLength
    sty Column
    rts
.endproc

.endscope

;; CHROUT to the screen: prints a character at the cursor, or carries out a control code: the cursor keys, HOME and
;; CLR, DEL and INST, RVS ON and OFF, the colours and the character sets.
;;
;; Inside quotes, and in the spaces INST opens, the control codes print as reversed characters instead, so a program
;; line can hold them. RETURN and shifted RETURN always act, and end quote mode, reverse and the inserts; DEL acts in
;; quote mode but not in an insert, and INST in an insert but not in quote mode.
;; It and the routines it jumps to end through <Editor::ShowCharacter::Finish>.
;; In:    A = the character
;; Out:   Editor::InputFromScreen = 0, carry = clear, interrupt = clear
;; Keeps: A, X, Y
;; Also: PRT (K64R1, K64R2, K64R3)
.proc ScreenOut
    .using Editor
    pha
    sta Editor::Character
    txa
    pha
    tya
    pha
    lda #0
    sta Editor::InputFromScreen
    ldy Editor::Column
    lda Editor::Character
    bpl *+5                         ; over the JMP: bit 7 clear
    jmp Shifted
    cmp #CARRIAGE_RETURN
    bne NotReturn
    jmp CarriageReturn

    ;; Not RETURN: a code below a space is a control code; the others print.
    ;; Also: NJT1 (K64R1, K64R2, K64R3)
    NotReturn:
    cmp #SPACE_CHARACTER
    bcc Control
    cmp #FIRST_DUPLICATE
    bcc ToScreenCode
    and #DUPLICATE_MASK
    bne Show                        ; always

    ;; $20-$5F become the screen codes $20-$3F and $00-$1F.
    ;; Also: NJT8 (K64R1, K64R2, K64R3)
    ToScreenCode:
    and #CHARACTER_BITS

    ;; A quote turns quote mode on or off, and the character is shown.
    ;; Also: NJT9 (K64R1, K64R2, K64R3)
    Show:
    jsr ToggleQuote
    jmp Editor::ShowCharacter::Unshifted

    ;; A control code: with an insert open it prints reversed.
    ;; Also: NTCN (K64R1, K64R2, K64R3)
    Control:
    ldx Editor::Inserts
    beq NoInserts
    jmp Editor::ShowCharacter::Reversed

    ;; DEL, or another control code. DEL from the line's first column goes to the end of the line above.
    ;;
    ;; There the space goes in that line's last column, and its colour through <Editor::ColourLine>. In -01 and -02
    ;; <Editor::BackUpRow> does not move <Editor::ColourLine>: it still points where it last did, normally at the line
    ;; the cursor left, so the colour lands in that line, a slip the VIC-20 has too. -03's <Editor::PlaceCursor> points
    ;; it at the new line.
    ;; Also: CNC3X (K64R1, K64R2, K64R3)
    NoInserts:
    cmp #DELETE_CHARACTER
    bne NotDelete
    tya
    bne Delete
    jsr BackUpRow
    jmp BlankLast

    ;; DEL: the cursor goes back one, up a row from a row's first column, and the rest of the line closes up.
    ;; Also: BAK1UP (K64R1, K64R2, K64R3)
    Delete:
    jsr CheckRowBack
    dey
    sty Editor::Column

    ;; Points <Editor::ColourLine> at the line's colour.
    ;; Also: BK1 (K64R1, K64R2, K64R3)
    PointColours:
    jsr SetColourPointer

    ;; Moves each character and its colour one left, to the line's end.
    ;; Also: BK15 (K64R1, K64R2, K64R3)
    CloseUp:
    iny
    lda (Editor::Line),y
    dey
    sta (Editor::Line),y
    iny
    lda (Editor::ColourLine),y
    dey
    sta (Editor::ColourLine),y
    iny
    cpy Editor::LineLength
    bne CloseUp

    ;; A space in <TextColour> at the line's end.
    ;; Also: BK2 (K64R1, K64R2, K64R3)
    BlankLast:
    lda #SPACE_CHARACTER
    sta (Editor::Line),y
    lda TextColour
    sta (Editor::ColourLine),y
    bpl DownDone                    ; always: a colour is below $80

    ;; Any other control code, in quote mode, prints reversed.
    ;; Also: NTCN1 (K64R1, K64R2, K64R3)
    NotDelete:
    ldx Editor::QuoteMode
    beq NotQuoted

    ;; In quote mode: reversed.
    ;; Also: CNC3 (K64R1, K64R2, K64R3)
    Quoted:
    jmp Editor::ShowCharacter::Reversed

    ;; RVS ON turns <Editor::Reverse> on. Each test below fails for a code that one before it carried out.
    ;; Also: NC3W (K64R1, K64R2, K64R3)
    NotQuoted:
    cmp #REVERSE_ON
    bne NotReverseOn
    sta Editor::Reverse

    ;; HOME. <Editor::Home> leaves A = the line's length, or in -03 the colour RAM's page, which none of the codes
    ;; tested after it is.
    ;; Also: NC1 (K64R1, K64R2, K64R3)
    NotReverseOn:
    cmp #CURSOR_HOME
    bne NotHome
    jsr Home

    ;; Cursor right: a column on, or past the line's end to the next line's start.
    ;; Also: NC2 (K64R1, K64R2, K64R3)
    NotHome:
    cmp #CURSOR_RIGHT
    bne NotRight
    iny
    jsr CheckRowForward
    sty Editor::Column
    dey
    cpy Editor::LineLength
    bcc RightDone
    dec Editor::Row
    jsr NextLine
    ldy #0

    ;; <Editor::Column> = Y.
    ;; Also: JPL4 (K64R1, K64R2, K64R3)
    SetColumn:
    sty Editor::Column

    ;; Cursor right is done.
    ;; Also: NCZ2 (K64R1, K64R2, K64R3)
    RightDone:
    jmp Editor::ShowCharacter::Finish

    ;; Cursor down: a row on in the line, or from its last row to the same column of the next line's first row.
    ;; Also: NCX2 (K64R1, K64R2, K64R3)
    NotRight:
    cmp #CURSOR_DOWN
    bne Colour
    clc
    tya
    adc #SCREEN_COLUMNS
    tay
    inc Editor::Row
    cmp Editor::LineLength
    bcc SetColumn
    beq SetColumn
    dec Editor::Row

    ;; The column in its row: the column less 40 until it would go below 0.
    ;; Also: CURS10 (K64R1, K64R2, K64R3)
    DownColumn:
    sbc #SCREEN_COLUMNS
    bcc DownToNextLine
    sta Editor::Column
    bne DownColumn

    ;; To the next logical line.
    ;; Also: GOTDWN (K64R1, K64R2, K64R3)
    DownToNextLine:
    jsr NextLine

    ;; Cursor down is done.
    ;; Also: JPL3 (K64R1, K64R2, K64R3)
    DownDone:
    jmp Editor::ShowCharacter::Finish

    ;; A colour code sets the colour; any code, through <Editor::CaseCodes>, may be one of the character set's.
    ;; Also: COLR1 (K64R1, K64R2, K64R3)
    Colour:
    jsr CheckColour
    jmp CaseCodes

    ;; A character with bit 7 set: a shifted character, or a shifted control code. <PI_CHARACTER> prints as its screen
    ;; code.
    ;; Also: NXTX (K64R1, K64R2, K64R3), KEEPIT (K64R1, K64R2, K64R3)
    Shifted:
    and #<~SHIFTED_BIT
    cmp #PI_CHARACTER ^ SHIFTED_BIT
    bne NotPi
    lda #PI_SCREEN_CODE

    ;; $A0-$FE print as the shifted screen codes, $40-$7F; $80-$9F are control codes.
    ;; Also: NXTX1 (K64R1, K64R2, K64R3), NXTXA (K64R1, K64R2, K64R3)
    NotPi:
    cmp #SPACE_CHARACTER
    bcc ShiftedControl
    jmp ShowCharacter

    ;; Shifted RETURN goes to the next line too, as RETURN does, even in quote mode.
    ;; Also: UHUH (K64R1, K64R2, K64R3)
    ShiftedControl:
    cmp #CARRIAGE_RETURN
    bne ShiftedNotReturn
    jmp CarriageReturn

    ;; In quote mode a shifted control code prints reversed. INST opens a space at the cursor.
    ;; Also: UP5 (K64R1, K64R2, K64R3)
    ShiftedNotReturn:
    ldx Editor::QuoteMode
    bne ShowShifted
    cmp #DELETE_CHARACTER
    bne NotInsert
    ldy Editor::LineLength
    lda (Editor::Line),y
    cmp #SPACE_CHARACTER
    bne InsertRow
    cpy Editor::Column
    bne OpenGap

    ;; The line's last column holds a character, or the cursor is on it: the line grows a row first, unless it already
    ;; has two, when INST does nothing.
    ;; Also: INS3 (K64R1, K64R2, K64R3)
    InsertRow:
    cpy #LONGEST_LINE - 1
    beq InsertDone
    jsr InsertLine

    ;; Moves the rest of the line one right, from its end.
    ;; Also: INS1 (K64R1, K64R2, K64R3)
    OpenGap:
    ldy Editor::LineLength
    jsr SetColourPointer

    ;; Each character and its colour, from the line's end back to the cursor.
    ;; Also: INS2 (K64R1, K64R2, K64R3)
    MoveRight:
    dey
    lda (Editor::Line),y
    iny
    sta (Editor::Line),y
    dey
    lda (Editor::ColourLine),y
    iny
    sta (Editor::ColourLine),y
    dey
    cpy Editor::Column
    bne MoveRight

    ; A space in the text colour at the cursor, and one more insert open.
    lda #SPACE_CHARACTER
    sta (Editor::Line),y
    lda TextColour
    sta (Editor::ColourLine),y
    inc Editor::Inserts

    ;; INST is done.
    ;; Also: INSEXT (K64R1, K64R2, K64R3)
    InsertDone:
    jmp Editor::ShowCharacter::Finish

    ;; With inserts open, a shifted control code prints reversed too.
    ;; Also: UP9 (K64R1, K64R2, K64R3)
    NotInsert:
    ldx Editor::Inserts
    beq NotInsertMode

    ;; Prints it reversed, as the shifted screen code it is under.
    ;; Also: UP6 (K64R1, K64R2, K64R3)
    ShowShifted:
    ora #SCREEN_SHIFTED
    jmp Editor::ShowCharacter::Reversed

    ;; Cursor up: a row up in the line, or from its first row to the line above. Nothing on the top row.
    ;; Also: UP2 (K64R1, K64R2, K64R3)
    NotInsertMode:
    cmp #CURSOR_DOWN
    bne NotUp
    ldx Editor::Row
    beq ShiftedDone
    dec Editor::Row
    lda Editor::Column
    sec
    sbc #SCREEN_COLUMNS
    bcc UpToPreviousLine
    sta Editor::Column
    bpl ShiftedDone                 ; always

    ;; Up past the line's first row: <Editor::PlaceCursor> finds the line above and the column in it.
    ;; Also: UPALIN (K64R1, K64R2, K64R3)
    UpToPreviousLine:
    jsr PlaceCursor
    bne ShiftedDone                 ; always: PlaceCursor returns zero clear

    ;; RVS OFF.
    ;; Also: NXT2 (K64R1, K64R2, K64R3)
    NotUp:
    cmp #REVERSE_ON
    bne NotReverseOff
    lda #0
    sta Editor::Reverse

    ;; Cursor left: a column back, up a row from a row's first column, or from the line's first column to the line
    ;; above's end.
    ;; Also: NXT6 (K64R1, K64R2, K64R3)
    NotReverseOff:
    cmp #CURSOR_RIGHT
    bne NotLeft
    tya
    beq LeftToPreviousRow
    jsr CheckRowBack
    dey
    sty Editor::Column
    jmp Editor::ShowCharacter::Finish

    ;; From the line's first column, to the end of the line above.
    ;; Also: BAKBAK (K64R1, K64R2, K64R3)
    LeftToPreviousRow:
    jsr BackUpRow
    jmp Editor::ShowCharacter::Finish

    ;; CLR clears the screen.
    ;; Also: NXT61 (K64R1, K64R2, K64R3)
    NotLeft:
    cmp #CURSOR_HOME
    bne ShiftedColour
    jsr ClearScreen

    ;; The shifted code is done.
    ;; Also: JPL2 (K64R1, K64R2, K64R3)
    ShiftedDone:
    jmp Editor::ShowCharacter::Finish

    ;; With bit 7 back, a colour code sets the colour; any code, through <Editor::CaseCodes::Shifted>, may be one of the
    ;; character set's.
    ;; Also: SCCL (K64R1, K64R2, K64R3)
    ShiftedColour:
    ora #SHIFTED_BIT
    jsr CheckColour
    jmp Editor::CaseCodes::Shifted
.endproc

.scope Editor continued

; The editor's second part: moving between lines, scrolling, and the screen's pointers.

;; Moves the cursor to the first row of the next logical line, scrolling the screen up when there is none below.
;;
;; <InputRow> is halved on the way (LSR), which turns a row that has scrolled off ($FF) into one no line starts on
;; ($7F); it halves an input row on the screen too, which looks unintended.
;; In:    Row = the cursor's row, Column = its column in its row (the callers set it)
;; Out:   Row = the next line's first row, Line = its address, LineLength = its last column, as <PlaceCursor> sets them
;; Also: NXLN (K64R1, K64R2, K64R3)
.proc NextLine
    lsr InputRow
    ldx Row

    ;; The next row; past the bottom, the screen scrolls up and X is the row after the cursor's line.
    ;; Also: NXLN2 (K64R1, K64R2, K64R3)
    NextRow:
    inx
    cpx #SCREEN_ROWS
    bne CheckRow
    jsr ScrollUp

    ;; On until a row that starts a line.
    ;; Also: NXLN1 (K64R1, K64R2, K64R3)
    CheckRow:
    lda LineLinks,x
    bpl NextRow
    stx Row
    jmp PlaceCursor
.endproc

;; RETURN, and shifted RETURN: ends inserts, reverse and quote mode, and goes to the next line's start; then ends
;; <ScreenOut>.
;; It is entered with <ScreenOut>'s A, X and Y still on the stack.
;; Also: NXT1 (K64R1, K64R2, K64R3)
.proc CarriageReturn
    ldx #0
    stx Inserts
    stx Reverse
    stx QuoteMode
    stx Column
    jsr NextLine

    ;; Ends <ScreenOut>.
    ;; Also: JPL5 (K64R1, K64R2, K64R3)
    Done:
    jmp ShowCharacter::Finish
.endproc

;; When the cursor is on the first column of one of its line's rows (0 or 40), <Row> moves up one, for a cursor about to
;; move back a column.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one less at a row's first column
;; Keeps: Y
;; Also: CHKBAK (K64R1, K64R2, K64R3)
.proc CheckRowBack
    ldx #ROWS_PER_LINE
    lda #0

    ;; Each row's first column.
    ;; Also: CHKLUP (K64R1, K64R2, K64R3)
    Next:
    cmp Column
    beq Back
    clc
    adc #SCREEN_COLUMNS
    dex
    bne Next
    rts

    ;; Up a row.
    ;; Also: BACK (K64R1, K64R2, K64R3)
    Back:
    dec Row
    rts
.endproc

;; When the cursor is on the last column of one of its line's rows (39 or 79), <Row> moves down one, for a cursor about
;; to move on a column.
;;
;; From the bottom row it goes to 25, below the screen, which the caller scrolls or steps back from; from 25 it
;; stays.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one more at a row's last column
;; Keeps: Y
;; Also: CHKDWN (K64R1, K64R2, K64R3)
.proc CheckRowForward
    ldx #ROWS_PER_LINE
    lda #SCREEN_COLUMNS - 1

    ;; Each row's last column.
    ;; Also: DWNCHK (K64R1, K64R2, K64R3)
    Next:
    cmp Column
    beq Down
    clc
    adc #SCREEN_COLUMNS
    dex
    bne Next
    rts

    ;; Down a row, unless already below the screen.
    ;; Also: DNLINE (K64R1, K64R2, K64R3)
    Down:
    ldx Row
    cpx #SCREEN_ROWS
    beq Done
    inc Row

    ;; Returns.
    ;; Also: DWNBYE (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; A colour code sets <TextColour> to its colour; any other code is left alone.
;; In:    A = the code
;; Out:   TextColour = the colour, 0-15, for a colour code, X = the colour, or $FF for another code
;; Keeps: A, Y
;; Also: CHKCOL (K64R1, K64R2, K64R3)
.proc CheckColour
    ldx #COLOUR_CODE_COUNT - 1

    ;; Each of the sixteen codes, from light grey's.
    ;; Also: CHK1A (K64R1, K64R2, K64R3)
    Next:
    cmp ColourCodes,x
    beq Found
    dex
    bpl Next
    rts

    ;; <TextColour> = the code's place in the table, which is its colour.
    ;; Also: CHK1B (K64R1, K64R2, K64R3)
    Found:
    stx TextColour
    rts
.endproc

;; The sixteen colour codes, by colour: black, white, red, cyan, purple, green, blue and yellow, which CTRL with 1 to
;; 8 types, then orange, brown, light red, dark grey, grey, light green, light blue and light grey, which C= with 1 to
;; 8 types.
;; Also: COLTAB (K64R1, K64R2, K64R3)
ColourCodes:
    .byte $90, $05, $1C, $9F, $9C, $1E, $1F, $9E
    .byte $81, $95, $96, $97, $98, $99, $9A, $9B
.assert * - ColourCodes = COLOUR_CODE_COUNT, "COLOUR_CODE_COUNT must be ColourCodes' length."

;; Scrolls the screen up by the top logical line, characters, colours and links, and clears the rows it frees.
;;
;; <InputRow> moves up with the text; <Row> and <LinkSave> move up one row less, so a one-row scroll leaves them as they
;; were, and a caller on row 25, below the screen, steps back to the bottom row itself. Holding CTRL slows the scroll
;; and empties the keyboard buffer.
;; In:    Row = the cursor's row
;; Out:   X = <Row>, KeyboardColumns = only the STOP key's column driven
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Entry:
;;   RestorePointers = Restores the pointers from the stack and returns (<InsertLine> ends here).
;; Also: SCROL (K64R1, K64R2, K64R3)
.proc ScrollUp
    lda StartAddress
    pha
    lda StartAddressHigh
    pha
    lda EndAddress
    pha
    lda EndAddressHigh
    pha

    ;; Up one row; again while the new top row continues a line.
    ;; Also: SCRO0 (K64R1, K64R2, K64R3)
    Again:
    ldx #$FF                        ; the first INX makes it row 0
    dec Row
    dec InputRow
    dec LinkSave

    ;; Copies each row from the row below it.
    ;; Also: SCR10 (K64R1, K64R2, K64R3)
    NextRow:
    inx
    jsr SetLinePointer
    cpx #SCREEN_ROWS - 1
    bcs ClearBottom
    lda RowStarts + 1,x
    sta StartAddress
    lda LineLinks + 1,x
    jsr CopyRow
    bmi NextRow                     ; always: CopyRow returns Y = $FF

    ;; Clears the bottom row.
    ;; Also: SCR41 (K64R1, K64R2, K64R3)
    ClearBottom:
    jsr ClearRow
    ldx #0

    ;; Moves each row's line start bit up a row; its page bits stay.
    ;; Also: SCRL5 (K64R1, K64R2, K64R3)
    NextLink:
    lda LineLinks,x
    and #<~LINE_START
    ldy LineLinks + 1,x
    bpl StoreLink
    ora #LINE_START

    ;; Stores the link.
    ;; Also: SCRL3 (K64R1, K64R2, K64R3)
    StoreLink:
    sta LineLinks,x
    inx
    cpx #SCREEN_ROWS - 1
    bne NextLink

    ; The cleared bottom row is a line of its own.
    lda LineLinks + SCREEN_ROWS - 1
    ora #LINE_START
    sta LineLinks + SCREEN_ROWS - 1
    lda LineLinks
    bpl Again
    inc Row
    inc LinkSave

    ; Is CTRL down, alone in its column? The column is driven again after, for the STOP key's test: on the 64 it is
    ; the same column, so the second write changes nothing.
    lda #CONTROL_COLUMN
    sta KeyboardColumns
    lda KeyboardRows
    cmp #CONTROL_ALONE
    php
    lda #STOP_COLUMN
    sta KeyboardColumns
    plp
    bne Done
    ldy #0

    ;; CTRL is down: a delay of about 256 by 256 loops, and the keyboard buffer emptied.
    ;; Also: MLP4 (K64R1, K64R2, K64R3)
    Delay:
    nop
    dex
    bne Delay
    dey
    bne Delay
    sty KeyboardBufferCount

    ;; X = the cursor's row.
    ;; Also: MLP42 (K64R1, K64R2, K64R3)
    Done:
    ldx Row

    ;; Restores the pointers the copies used, and returns (<InsertLine> ends here).
    ;; Also: PULIND (K64R1, K64R2, K64R3)
    RestorePointers:
    pla
    sta EndAddressHigh
    pla
    sta EndAddress
    pla
    sta StartAddressHigh
    pla
    sta StartAddress
    rts
.endproc

;; Opens a new row below the cursor's logical line, for the line to grow into: the rows below move down a row, the
;; bottom line falling off the screen, and the new row joins the line.
;;
;; When the line ends on the bottom row, the screen scrolls up instead.
;; In:    Row = the cursor's row
;; Out:   Line = the line's first row's address, LineLength = 40 more, LinkSave = the new row
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Entry:
;;   FindLastRow = Opens the row below the line row X is in (<AdvanceCursor> enters here, with X = <Row> less one, the
;;     row the cursor has just left).
;; Also: NEWLIN (K64R1, K64R2, K64R3)
.proc InsertLine
    ldx Row

    ;; Down to the row after the line's last: the row to open, in <LinkSave> (<AdvanceCursor> enters here).
    ;; Also: BMT1 (K64R1, K64R2, K64R3)
    FindLastRow:
    inx
    lda LineLinks,x
    bpl FindLastRow

    ;; The row to open is X.
    ;; Also: BMT2 (K64R1, K64R2, K64R3)
    LastRowFound:
    stx LinkSave
    cpx #SCREEN_ROWS - 1
    beq ScrollDown
    bcc ScrollDown

    ; The line ends on the bottom row: the screen scrolls up, and the row below the line joins it.
    jsr ScrollUp
    ldx LinkSave
    dex
    dec Row
    jmp AdvanceCursor::JoinRow

    ;; Saves the pointers the copies use, then moves the rows below down.
    ;; Also: NEWLX (K64R1, K64R2, K64R3)
    ScrollDown:
    lda StartAddress
    pha
    lda StartAddressHigh
    pha
    lda EndAddress
    pha
    lda EndAddressHigh
    pha
    ldx #SCREEN_ROWS

    ;; Each row from the row above it, from the bottom up to the row to open.
    ;; Also: SCD10 (K64R1, K64R2, K64R3)
    NextRow:
    dex
    jsr SetLinePointer
    cpx LinkSave
    bcc ClearOpenedRow
    beq ClearOpenedRow
    lda RowStarts - 1,x
    sta StartAddress
    lda LineLinks - 1,x
    jsr CopyRow
    bmi NextRow                     ; always: CopyRow returns Y = $FF

    ;; Clears the opened row.
    ;; Also: SCR40 (K64R1, K64R2, K64R3)
    ClearOpenedRow:
    jsr ClearRow
    ldx #SCREEN_ROWS - 2

    ;; Moves each row's line start bit down a row, from the bottom, to the opened row; its page bits stay.
    ;; Also: SCRD21 (K64R1, K64R2, K64R3)
    NextLink:
    cpx LinkSave
    bcc Done
    lda LineLinks + 1,x
    and #<~LINE_START
    ldy LineLinks,x
    bpl StoreLink
    ora #LINE_START

    ;; Stores the link.
    ;; Also: SCRD19 (K64R1, K64R2, K64R3)
    StoreLink:
    sta LineLinks + 1,x
    dex
    bne NextLink

    ;; Joins the opened row to the line, and restores the pointers through <ScrollUp::RestorePointers>.
    ;; Also: SCRD22 (K64R1, K64R2, K64R3)
    Done:
    ldx LinkSave
    jsr AdvanceCursor::JoinRow
    jmp ScrollUp::RestorePointers
.endproc

;; Copies a row's 40 characters and their colours to the row <Line> points at.
;; In:    A = the source row's link, StartAddress = the low byte of its address, Line = the destination's address
;; Out:   StartAddressHigh = the source row's page, EndAddress = its colour's address, ColourLine = the destination's
;;          colour address, Y = $FF, negative = set
;; Keeps: X
;; Also: SCRLIN (K64R1, K64R2, K64R3)
.proc CopyRow
    and #LINK_PAGE
    ora ScreenPage
    sta StartAddressHigh
    jsr ColourPointers
    ldy #SCREEN_COLUMNS - 1

    ;; Each column, from the last.
    ;; Also: SCD20 (K64R1, K64R2, K64R3)
    Next:
    lda (StartAddress),y
    sta (Line),y
    lda (EndAddress),y
    sta (ColourLine),y
    dey
    bpl Next
    rts
.endproc

;; Points <ColourLine> and <EndAddress> at the colour RAM for <Line> and for <StartAddress>, for a row copy.
;; In:    Line = the destination row's address, StartAddress = the source row's
;; Out:   ColourLine = the colour RAM address for <Line>, EndAddress = the one for <StartAddress>
;; Keeps: X, Y
;; Also: TOFROM (K64R1, K64R2, K64R3)
.proc ColourPointers
    jsr SetColourPointer
    lda StartAddress
    sta EndAddress
    lda StartAddressHigh
    and #LINK_PAGE
    ora #>ColourMemory
    sta EndAddressHigh
    rts
.endproc

;; Points <Line> at row X: the low byte from <RowStarts>, the page from the row's link.
;; In:    X = the row
;; Out:   Line = the row's address
;; Keeps: X, Y
;; Also: SETPNT (K64R1, K64R2, K64R3)
.proc SetLinePointer
    lda RowStarts,x
    sta Line
    lda LineLinks,x
    and #LINK_PAGE
    ora ScreenPage
    sta Line + 1
    rts
.endproc

;; Clears row X to spaces, in a colour each revision chooses differently.
;;
;; -01 makes the row white, whatever the text colour. -02 makes it the background colour, through the patch area's
;; `ClearCharacterColour`, so a character a program then pokes into screen memory there, without its colour, is
;; invisible. -03 makes it the text colour (<TextColour>), through `ClearCharacterColour` too, and writes each column's
;; colour before its space.
;; In:    X = the row
;; Out:   Line = the row's address, ColourLine = its colour's address, Y = $FF
;; Keeps: X
;; Also: CLRLN (K64R1, K64R2, K64R3)
.proc ClearRow
    ldy #SCREEN_COLUMNS - 1
    jsr SetLinePointer
    jsr SetColourPointer

    ;; Each column, from the last.
    ;; Also: CLR10 (K64R1, K64R2, K64R3)
    Next:
    .if REVISION = 3
    ; -03: the column's colour first, in the text colour.
    jsr ClearCharacterColour
    .endif
    lda #SPACE_CHARACTER
    sta (Line),y
    .if REVISION = 1
    ; -01: white.
    lda #COLOUR_WHITE
    sta (ColourLine),y
    .endif
    .if REVISION = 2
    ; -02: the background colour, in the space -01's two instructions took.
    jsr ClearCharacterColour
    nop
    .endif
    dey
    bpl Next
    rts
    .if REVISION = 3
    nop                             ; fill, so the routines after stay where -02 has them
    .endif
.endproc

;; Puts a screen code at the cursor in a colour, and restarts the cursor's blink, which comes back
;; <BLINK_AFTER_PRINT> jiffies later.
;; In:    A = the screen code, X = the colour, Line = the cursor's line, Column = the cursor's column
;; Out:   ColourLine = the line's colour RAM address, A = the colour, Y = <Column>
;; Keeps: X
;; Entry:
;;   AtCursor = Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks the
;;     cursor through it).
;; Also: DSPP (K64R1, K64R2, K64R3)
.proc Display
    tay
    lda #BLINK_AFTER_PRINT
    sta BlinkCountdown
    jsr SetColourPointer
    tya

    ;; Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks the cursor
    ;; through it).
    ;; Also: DSPP2 (K64R1, K64R2, K64R3)
    AtCursor:
    ldy Column
    sta (Line),y
    txa
    sta (ColourLine),y
    rts
.endproc

;; Points <ColourLine> at the colour RAM for <Line>: the same offset, in the colour RAM's page for the screen's.
;; In:    Line = a row's address in screen memory
;; Out:   ColourLine = its colour's address
;; Keeps: X, Y
;; Also: SCOLOR (K64R1, K64R2, K64R3)
.proc SetColourPointer
    lda Line
    sta ColourLine
    lda Line + 1
    and #LINK_PAGE
    ora #>ColourMemory
    sta ColourLine + 1
    rts
.endproc

.endscope

.scope Interrupts continued

; The interrupts' first part: the IRQ's jiffy routine, which the editor's file holds.

;; The cursor's blink: jiffies between its changes, 3 a second.
BLINK_JIFFIES = 20

;; The IRQ routine, <IrqVector>'s default, about 60 times a second from CIA 1's timer A: it ticks the clock, blinks the
;; cursor, runs or stops the cassette motor as the Datasette's keys say, and scans the keyboard.
;;
;; The IRQ's entry pushed A, X and Y before coming here through the vector; this restores them and returns from the
;; interrupt. A program that takes the vector over can end with a jump here, to keep the kernal's work.
;; Out:   A = the interrupted program's A, X = its X, Y = its Y, from the stack
;; Also: KEY (K64R1, K64R2, K64R3)
.proc Jiffy
    jsr KernalTickClock             ; ticks the clock and reads the STOP key

    ; The cursor blinks while input waits (Editor::BlinkOff = 0): each BLINK_JIFFIES it shows or hides.
    lda Editor::BlinkOff
    bne Cassette
    dec Editor::BlinkCountdown
    bne Cassette
    lda #BLINK_JIFFIES

    ;; Restarts the countdown to the next blink.
    ;; Also: REPDO (K64R1, K64R2, K64R3)
    SetCountdown:
    sta Editor::BlinkCountdown
    ldy Editor::Column
    lsr Editor::CursorShown
    ldx Editor::ColourUnderCursor
    lda (Editor::Line),y
    bcs Blink

    ; Showing: the character and its colour are saved, and it is shown reversed in the text colour.
    inc Editor::CursorShown
    sta Editor::CharacterUnderCursor
    jsr Editor::SetColourPointer
    lda (Editor::ColourLine),y
    sta Editor::ColourUnderCursor
    ldx TextColour
    lda Editor::CharacterUnderCursor

    ;; Reverses the character under the cursor: reversed to show the cursor, or back, in its own colour, to hide it.
    ;; Also: KEY5 (K64R1, K64R2, K64R3)
    Blink:
    eor #Editor::SCREEN_REVERSED
    jsr Editor::Display::AtCursor

    ;; The cassette: with none of its keys down, <CassetteMotorMode> is cleared and the motor turned off.
    ;; Also: KEY4 (K64R1, K64R2, K64R3)
    Cassette:
    lda ProcessorPort
    and #PORT_CASSETTE_SWITCH
    beq PlayDown
    ldy #0
    sty CassetteMotorMode
    lda ProcessorPort
    ora #PORT_CASSETTE_MOTOR_OFF
    bne SetMotor                    ; always

    ;; A key is down: the motor runs, unless a tape routine has it (<CassetteMotorMode> non-zero).
    ;; Also: KEY3 (K64R1, K64R2, K64R3)
    PlayDown:
    lda CassetteMotorMode
    bne Scan
    lda ProcessorPort
    and #PORT_CASSETTE_MOTOR_ON

    ;; Writes the motor's bit.
    ;; Also: KL24 (K64R1, K64R2, K64R3)
    SetMotor:
    sta ProcessorPort

    ;; Scans the keyboard.
    ;; Also: KL2 (K64R1, K64R2, K64R3)
    Scan:
    jsr Editor::ScanKeyboard

    ;; Clears CIA 1's interrupt flags by reading them, which ends its IRQ, restores the registers and returns from the
    ;; interrupt.
    ;; Also: KPREND (K64R1, K64R2, K64R3)
    Return:
    lda Cia1InterruptControl
    pla
    tay
    pla
    tax
    pla
    rti
.endproc

.endscope

.scope Editor continued

; The editor's third part: the keyboard scan, the key tables, the character set codes and the editor's tables.

;; The kernal call SCNKEY: scans the keyboard's matrix and puts a new key, or a held key's repeat, in the keyboard
;; buffer.
;;
;; It finds the shift keys down (<ShiftKeys>) and the last other key down (<KeyDown>), then jumps through
;; <KeyTableSetup>, normally to <SelectKeyTable>, which picks the key table for the shift keys and comes back at
;; <ScanKeyboard::Decode>. A new key starts the delay before repeating; a held key repeats as <KeyRepeat> says: bit 7
;; set, every key; bit 6 set, none; otherwise only the space, DEL and INST, and the cursor keys. A repeat goes in only
;; when the buffer is empty, and no key goes in a full buffer. <Interrupts::Jiffy> calls it each jiffy; a program that
;; turns the IRQ off can call it through the jump table.
;; Commodore's listings and *Mapping the Commodore 64* name it SCNKEY (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalScanKeyboard>.
;; Out:   LastKey = this scan's key and LastShiftKeys = its shift keys, written at <ScanKeyboard::StoreKey>: with no
;;          key, a new key, a held key with no character (<NO_CHARACTER>, unless <KeyRepeat>'s bit 7 or 6 is set), and a
;;          repeat that comes due with the buffer empty; every other scan, SHIFT with C= held among them, leaves them as
;;          they were, KeyboardColumns = only the STOP key's column driven
;; Entry:
;;   Decode = Looks the key up in <KeyTable> and buffers it, as new or repeating (<SelectKeyTable> comes back here).
;;   Done = Drives the STOP key's column for the clock's STOP test, and returns (<SelectKeyTable> ends here while SHIFT
;;     and C= stay down).
.proc ScanKeyboard
    lda #0
    sta ShiftKeys
    ldy #NO_KEY
    sty KeyDown

    ; Every column driven: no row low means no key at all.
    sta KeyboardColumns
    ldx KeyboardRows
    cpx #NO_ROWS
    beq ToStoreKey

    ; From column 0 (Y = 0, as A is), the keys' codes through the unshifted table, where the shift keys have their
    ; bits.
    tay
    lda #<UnshiftedKeys
    sta KeyTable
    lda #>UnshiftedKeys
    sta KeyTable + 1
    lda #FIRST_COLUMN
    sta KeyboardColumns

    ;; The next column: its pattern waits on the stack while the rows are read.
    ;; Also: SCN20 (K64R1, K64R2, K64R3)
    NextColumn:
    ldx #MATRIX_ROWS
    pha

    ;; Reads the column's rows, until two reads agree.
    ;; Also: SCN22 (K64R1, K64R2, K64R3)
    ReadRows:
    lda KeyboardRows
    cmp KeyboardRows
    bne ReadRows

    ;; Each row, from row 0: a bit low is a key down. A shift key adds its bit to <ShiftKeys>; the STOP key and the
    ;; codes above CTRL's are keys.
    ;; Also: SCN30 (K64R1, K64R2, K64R3)
    NextRow:
    lsr a
    bcs NextKey
    pha
    lda (KeyTable),y
    cmp #CONTROL_DOWN + 1
    bcs KeyFound
    cmp #STOP_KEY
    beq KeyFound
    ora ShiftKeys
    sta ShiftKeys
    bpl RowDone                     ; always

    ;; A key that isn't a shift key: <KeyDown> = its code; the last found wins.
    ;; Also: SPCK2 (K64R1, K64R2, K64R3)
    KeyFound:
    sty KeyDown

    ;; Takes the rows back.
    ;; Also: CKUT (K64R1, K64R2, K64R3)
    RowDone:
    pla

    ;; The next of the 64 keys, and the next column after a column's eighth row: its pattern from the stack, shifted
    ;; left with a 1 in. The scan stops at code 65, a row into a ninth pass that drives no column.
    ;; Also: CKIT (K64R1, K64R2, K64R3)
    NextKey:
    iny
    cpy #NO_KEY + 1
    bcs Shifts
    dex
    bne NextRow
    sec
    pla
    rol a
    sta KeyboardColumns
    bne NextColumn                  ; always: a 1 shifts in

    ;; Drops the column's pattern, and goes through <KeyTableSetup> to pick the table for the shift keys.
    ;; Also: CKIT1 (K64R1, K64R2, K64R3)
    Shifts:
    pla
    jmp (KeyTableSetup)

    ;; The key's character from <KeyTable>. A new key starts the delay before it repeats, and goes in the buffer.
    ;; Also: REKEY (K64R1, K64R2, K64R3)
    Decode:
    ldy KeyDown
    lda (KeyTable),y
    tax
    cpy LastKey
    beq SameKey
    ldy #REPEAT_DELAY_JIFFIES
    sty RepeatDelay
    bne StoreKey                    ; always

    ;; The same key as at the last scan: it repeats if <KeyRepeat> says every key does, never if it says none do.
    ;; Also: RPT10 (K64R1, K64R2, K64R3)
    SameKey:
    and #<~SHIFTED_BIT
    bit KeyRepeat
    bmi Repeat
    bvs Done
    cmp #NO_CHARACTER & <~SHIFTED_BIT

    ;; No key at all, still: on to <StoreKey>, which forgets the last key. Otherwise only the space, DEL and INST, and
    ;; the cursor keys repeat, shifted or not.
    ;; Also: SCNOUT (K64R1, K64R2, K64R3)
    ToStoreKey:
    beq StoreKey
    cmp #DELETE_CHARACTER
    beq Repeat
    cmp #SPACE_CHARACTER
    beq Repeat
    cmp #CURSOR_RIGHT
    beq Repeat
    cmp #CURSOR_DOWN
    bne Done

    ;; A held key that repeats: first the delay counts down.
    ;; Also: RPT20 (K64R1, K64R2, K64R3)
    Repeat:
    ldy RepeatDelay
    beq CountInterval
    dec RepeatDelay
    bne Done

    ;; Then <RepeatInterval> counts down, and at 0 the key goes in again, if the buffer is empty.
    ;; Also: RPT40 (K64R1, K64R2, K64R3)
    CountInterval:
    dec RepeatInterval
    bne Done
    ldy #REPEAT_JIFFIES
    sty RepeatInterval
    ldy KeyboardBufferCount
    dey
    bpl Done

    ;; Remembers the key and the shift keys.
    ;; Also: CKIT2 (K64R1, K64R2, K64R3)
    StoreKey:
    ldy KeyDown
    sty LastKey
    ldy ShiftKeys
    sty LastShiftKeys

    ;; Puts the character in the buffer, if it is one and there is room.
    ;; Also: CKIT3 (K64R1, K64R2, K64R3)
    BufferKey:
    cpx #NO_CHARACTER
    beq Done
    txa
    ldx KeyboardBufferCount
    cpx KeyboardBufferSize
    bcs Done

    ;; Into the buffer, at its end.
    ;; Also: PUTQUE (K64R1, K64R2, K64R3)
    PutInBuffer:
    sta KeyboardBuffer,x
    inx
    stx KeyboardBufferCount

    ;; Drives the STOP key's column, for the clock's STOP test, and returns.
    ;; Also: SCNRTS (K64R1, K64R2, K64R3)
    Done:
    lda #STOP_COLUMN
    sta KeyboardColumns
    rts
.endproc

;; <KeyTableSetup>'s default, which <ScanKeyboard> jumps to: SHIFT with C= switches the character set, once each time
;; they go down, unless <CaseSwitchLock> locks it; otherwise the shift keys pick <KeyTable>.
;;
;; It ends with a jump to <ScanKeyboard::Decode>, or to <ScanKeyboard::Done> while SHIFT and C= stay down, as a
;; replacement must. CTRL picks <ControlKeys> whatever else is down. With SHIFT and C= down, the key is looked up
;; unshifted.
;; In:    ShiftKeys = the shift keys down, LastShiftKeys = those at the last scan, KeyTable = <UnshiftedKeys>
;; Out:   KeyTable = the table for the shift keys
;; Also: SHFLOG (K64R1, K64R2, K64R3)
.proc SelectKeyTable
    lda ShiftKeys
    cmp #SHIFT_DOWN | COMMODORE_DOWN
    bne NotCaseSwitch
    cmp LastShiftKeys
    beq ScanKeyboard::Done
    lda CaseSwitchLock
    bmi Done

    ;; Switches the character set.
    ;; Also: SWITCH (K64R1, K64R2, K64R3)
    SwitchCase:
    lda VicMemorySetup
    eor #VIC_LOWER_CASE
    sta VicMemorySetup
    jmp Done

    ;; The table's entry is the shift keys times 2; with CTRL down, it is CTRL's, the fourth.
    ;; Also: KEYLG2 (K64R1, K64R2, K64R3)
    NotCaseSwitch:
    asl a
    cmp #CONTROL_DOWN * 2
    bcc NotControl
    lda #CONTROL_TABLE * 2

    ;; The table's address goes in <KeyTable>.
    ;; Also: NCTRL (K64R1, K64R2, K64R3), NOTKAT (K64R1, K64R2, K64R3)
    NotControl:
    tax
    lda KeyTables,x
    sta KeyTable
    lda KeyTables + 1,x
    sta KeyTable + 1

    ;; Back to <ScanKeyboard::Decode>.
    ;; Also: SHFOUT (K64R1, K64R2, K64R3)
    Done:
    jmp ScanKeyboard::Decode
.endproc

;; The key tables, by the shift keys down (<ShiftKeys> times 2): none, SHIFT, C=, and CTRL's.
;;
;; <SelectKeyTable> reaches all four: SHIFT with C= switches the character set and looks the key up unshifted, and
;; CTRL with any others picks the fourth.
;; Also: KEYCOD (K64R1, K64R2, K64R3)
KeyTables:
    .word UnshiftedKeys
    .word ShiftedKeys
    .word CommodoreKeys
    .word ControlKeys

;; The 64 keys' characters with no shift key down, by matrix code: a line for each column, its rows 0 to 7, then
;; <NO_CHARACTER> for <NO_KEY>.
;;
;; The shift keys hold their bits, and RUN/STOP its code, as <ScanKeyboard> reads them. Column 0 is DEL, RETURN, the
;; cursor keys and the function keys; column 7 holds 1, 2, Q, the space, CTRL, C= and RUN/STOP.
;; Also: MODE1 (K64R1, K64R2, K64R3)
UnshiftedKeys:
    .byte $14, $0D, $1D, $88, $85, $86, $87, $11
    .byte $33, $57, $41, $34, $5A, $53, $45, SHIFT_DOWN
    .byte $35, $52, $44, $36, $43, $46, $54, $58
    .byte $37, $59, $47, $38, $42, $48, $55, $56
    .byte $39, $49, $4A, $30, $4D, $4B, $4F, $4E
    .byte $2B, $50, $4C, $2D, $2E, $3A, $40, $2C
    .byte $5C, $2A, $3B, $13, SHIFT_DOWN, $3D, $5E, $2F
    .byte $31, $5F, CONTROL_DOWN, $32, $20, COMMODORE_DOWN, $51, STOP_KEY
    .byte NO_CHARACTER

;; The characters with SHIFT down, laid out as <UnshiftedKeys>.
;; Also: MODE2 (K64R1, K64R2, K64R3)
ShiftedKeys:
    .byte $94, $8D, $9D, $8C, $89, $8A, $8B, $91
    .byte $23, $D7, $C1, $24, $DA, $D3, $C5, SHIFT_DOWN
    .byte $25, $D2, $C4, $26, $C3, $C6, $D4, $D8
    .byte $27, $D9, $C7, $28, $C2, $C8, $D5, $D6
    .byte $29, $C9, $CA, $30, $CD, $CB, $CF, $CE
    .byte $DB, $D0, $CC, $DD, $3E, $5B, $BA, $3C
    .byte $A9, $C0, $5D, $93, SHIFT_DOWN, $3D, $DE, $3F
    .byte $21, $5F, CONTROL_DOWN, $22, $A0, COMMODORE_DOWN, $D1, RUN_KEY
    .byte NO_CHARACTER

;; The characters with C= down, laid out as <UnshiftedKeys>: the graphics on the keys' left, and on 1 to 8 the
;; second eight colours.
;; Also: MODE3 (K64R1, K64R2, K64R3)
CommodoreKeys:
    .byte $94, $8D, $9D, $8C, $89, $8A, $8B, $91
    .byte $96, $B3, $B0, $97, $AD, $AE, $B1, SHIFT_DOWN
    .byte $98, $B2, $AC, $99, $BC, $BB, $A3, $BD
    .byte $9A, $B7, $A5, $9B, $BF, $B4, $B8, $BE
    .byte $29, $A2, $B5, $30, $A7, $A1, $B9, $AA
    .byte $A6, $AF, $B6, $DC, $3E, $5B, $A4, $3C
    .byte $A8, $DF, $5D, $93, SHIFT_DOWN, $3D, $DE, $3F
    .byte $81, $5F, CONTROL_DOWN, $95, $A0, COMMODORE_DOWN, $AB, RUN_KEY
    .byte NO_CHARACTER

;; The character set codes, from <ScreenOut>, which jumps here with every control code it has not carried out:
;; CHR$(14) switches the screen to the set with lower case.
;;
;; Each code, and any other, ends <ScreenOut>. The codes act whether or not <CaseSwitchLock> locks SHIFT with C=. The
;; listing notes that the VIC-20's Japanese version had its kana table, CCTTA2, here.
;; In:    A = the code, the stack = <ScreenOut>'s A, X and Y
;; Entry:
;;   Shifted = CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9)
;;     unlocks it (<ScreenOut> enters here with a shifted code).
;; Also: LOWER (K64R1, K64R2, K64R3)
.proc CaseCodes
    cmp #LOWER_CASE
    bne Shifted
    lda VicMemorySetup
    ora #VIC_LOWER_CASE
    bne SetCharacterSet             ; always

    ;; CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9) unlocks it
    ;; (<ScreenOut> enters here with a shifted code).
    ;; Also: UPPER (K64R1, K64R2, K64R3)
    Shifted:
    cmp #UPPER_CASE
    bne Lock
    lda VicMemorySetup
    and #<~VIC_LOWER_CASE

    ;; Writes <VicMemorySetup>.
    ;; Also: ULSET (K64R1, K64R2, K64R3)
    SetCharacterSet:
    sta VicMemorySetup

    ;; Ends <ScreenOut>, through <ShowCharacter::Finish>.
    ;; Also: OUTHRE (K64R1, K64R2, K64R3)
    Done:
    jmp ShowCharacter::Finish

    ;; CHR$(8): <CaseSwitchLock>'s bit 7 set, locking the switch.
    ;; Also: LOCK (K64R1, K64R2, K64R3)
    Lock:
    cmp #LOCK_CASE
    bne Unlock
    lda #CASE_LOCKED
    ora CaseSwitchLock
    bmi StoreLock                   ; always

    ;; CHR$(9): its bit 7 cleared.
    ;; Also: UNLOCK (K64R1, K64R2, K64R3)
    Unlock:
    cmp #UNLOCK_CASE
    bne Done
    lda #<~CASE_LOCKED
    and CaseSwitchLock

    ;; Writes <CaseSwitchLock>, and ends <ScreenOut>.
    ;; Also: LEXIT (K64R1, K64R2, K64R3)
    StoreLock:
    sta CaseSwitchLock
    jmp ShowCharacter::Finish
.endproc

;; The characters with CTRL down, laid out as <UnshiftedKeys>: a letter's control code, $01-$1A; on 1 to 8 the first
;; eight colours, on 9 and 0 RVS ON and OFF.
;;
;; @, :, the pound sign, ;, the up arrow and = give $00 and $1B-$1F, so CTRL with ; moves the cursor right and with
;; the pound sign, the up arrow and = sets red, green and blue; the left arrow gives $06, which the editor does nothing
;; with. The other keys give none, the shift keys among them, which the scan reads from <UnshiftedKeys>.
;; Also: CONTRL (K64R1, K64R2, K64R3)
ControlKeys:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $1C, $17, $01, $9F, $1A, $13, $05, $FF
    .byte $9C, $12, $04, $1E, $03, $06, $14, $18
    .byte $1F, $19, $07, $9E, $02, $08, $15, $16
    .byte $12, $09, $0A, $92, $0D, $0B, $0F, $0E
    .byte $FF, $10, $0C, $FF, $FF, $1B, $00, $FF
    .byte $1C, $FF, $1D, $FF, $FF, $1F, $1E, $FF
    .byte $90, $06, $FF, $05, $FF, $FF, $11, $FF
    .byte NO_CHARACTER

;; The VIC-II's registers at start-up, for <InitializeVic>: no sprites, the screen on with 25 rows of 40 columns,
;; the screen at $0400 with the characters from $1000 (the set with upper case and graphics), no VIC-II interrupts,
;; and a light blue border round a blue background.
;;
;; -02 and -03 set the raster compare to line 311 and clear the VIC-II's interrupt flags, for start-up's test of
;; PAL: only a PAL VIC-II, with 312 lines, reaches line 311 and flags it. The table is one byte short of the 47
;; registers; <InitializeVic> says what the last one gets.
;; Also: TVIC (K64R1, K64R2, K64R3)
VicSetup:
    ; Registers 0-16: the sprites' places, all 0.
    .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ; 17-31: control (the screen on, 25 rows, the vertical scroll at its usual 3), the raster compare, the light
    ; pen, the sprites off, control 2 (40 columns), the memory setup, the interrupt flags and the interrupts off, and
    ; the sprites' settings.
.if REVISION = 1
    .byte VIC_CONTROL_START, 0, 0, 0, 0, VIC_FORTY_COLUMNS, 0, VIC_MEMORY_START, 0, 0, 0, 0, 0, 0, 0
.else
    ; -02 and -03: the raster compare at <Startup::PAL_ONLY_LINE>, its bit 8 in <VicControl1>'s bit 7, and the four
    ; interrupt flags cleared.
    .byte VIC_CONTROL_START | (>Startup::PAL_ONLY_LINE) * VIC_RASTER_BIT_8, <Startup::PAL_ONLY_LINE, 0, 0, 0
    .byte VIC_FORTY_COLUMNS, 0, VIC_MEMORY_START, VIC_INTERRUPT_FLAGS, 0, 0, 0, 0, 0, 0
.endif
    ; 32-45: the border and background colours (light blue and blue), the three extra background colours, the
    ; sprites' two shared colours, and sprites 0 to 6's colours. Sprite 7's, register 46, is not here.
    .byte COLOUR_LIGHT_BLUE, 6, 1, 2, 3, 4, 0, 1, 2, 3, 4, 5, 6, 7
.assert * - VicSetup = VIC_REGISTER_COUNT - 1, "VicSetup is one byte short of the VIC-II's registers."

;; What shifted RUN/STOP types: LOAD, RETURN, RUN, RETURN.
;;
;; Its first byte is also the VIC-II's register 46 at start-up (<InitializeVic>).
;; Also: RUNTB (K64R1, K64R2, K64R3)
RunKeyText:
    .byte "LOAD", $D, "RUN", $D
.assert * - RunKeyText = RUN_KEY_TEXT_LENGTH, "RUN_KEY_TEXT_LENGTH must be RunKeyText's length."
.assert RunKeyText = VicSetup + VIC_REGISTER_COUNT - 1, "InitializeVic reads RunKeyText's first byte as register 46."

;; The low byte of each row's address in screen memory; the row's link in <LineLinks> has its page.
;;
;; A screen anywhere on a kilobyte's boundary starts at a page's start, as $0400 does, so the same low bytes serve it.
;; Commodore's listing builds the table from LINZ0 to LINZ24, each row's address.
;; Also: LDTB2 (K64R1, K64R2, K64R3)
RowStarts:
    .byte <(ScreenMemory + 0 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 1 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 2 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 3 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 4 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 5 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 6 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 7 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 8 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 9 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 10 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 11 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 12 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 13 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 14 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 15 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 16 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 17 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 18 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 19 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 20 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 21 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 22 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 23 * SCREEN_COLUMNS)
    .byte <(ScreenMemory + 24 * SCREEN_COLUMNS)
.assert * - RowStarts = SCREEN_ROWS, "RowStarts has a byte for each row."
.endscope
