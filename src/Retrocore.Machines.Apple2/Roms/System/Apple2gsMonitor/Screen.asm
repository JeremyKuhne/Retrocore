; retrocore: style=strict
;; The screen modes, the text window, the text screen's output and escape mode ($FB2F-$FCA7), most of it in the
;; firmware.

;; The first text line in mixed graphics, below the lo-res graphics' 40 rows.
MIXED_TEXT_TOP = 20

;; Sets text mode with a full window, and the lo-res and page-one switches for later graphics; clears <SavedStatus>.
;;
;; At $FB2F.
;; Out: SavedStatus = 0
;; Keeps: X
;; Also: INIT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc InitDisplay
    .assert * = $FB2F, "InitDisplay must stay at $FB2F."
    lda #0
    sta SavedStatus
    lda HiResOff
    lda Page2Off
    ; Falls into SetText.
.endproc

;; Sets text mode with a full window.
;;
;; At $FB39.
;; Keeps: X
;; Also: SETTXT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetText
    .assert * = $FB39, "SetText must stay at $FB39."
    lda TextOn
    lda #0
    beq SetWindow
.endproc

;; Sets mixed lo-res graphics with four text lines, and clears the graphics area.
;;
;; At $FB40. The text window is the four lines below the graphics.
;; Keeps: X
;; Also: SETGR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetGraphics
    .assert * = $FB40, "SetGraphics must stay at $FB40."
    lda TextOff
    lda MixedOn
    jsr LowRes::ClearTop
    lda #MIXED_TEXT_TOP
    ; Falls into SetWindow.
.endproc

;; Sets the text window from line A down, as wide as the screen, and moves the cursor to the bottom line.
;;
;; At $FB4B.
;; In: A = the window's top line
;; Out: WindowTop = A, WindowLeft = 0, WindowWidth = 40 or 80, WindowBottom = 24, CV = the bottom line
;; Keeps: X
;; Entry:
;;   WidthAndBottom = sets the window's width and bottom only
;; Also: SETWND (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetWindow
    .assert * = $FB4B, "SetWindow must stay at $FB4B."
    sta WindowTop
    lda #0
    sta WindowLeft

    ;; Sets the window's width and bottom, and moves the cursor to the bottom line.
    ;;
    ;; At $FB51.
    ;; Out: WindowWidth = 40 or 80, WindowBottom = 24, CV = the bottom line
    ;; Keeps: X
    ;; Also: SETWND2 (IIGSFR87)
    WidthAndBottom:
    .assert * = $FB51, "SetWindow::WidthAndBottom must stay at $FB51."
    ldy #FIRMWARE_SET_WINDOW
    bra Startup::RunFunction
.endproc

; What <IdentifyMachine> returns.

.if ROM_VERSION = 0

;; What <IdentifyMachine> returns in A: bits that say what the machine has.
MACHINE_FEATURES = $1F
.else

;; What <IdentifyMachine> returns in A: bits that say what the machine has.
MACHINE_FEATURES = $7F
.endif

;; What <IdentifyMachine> returns: three words, whose low bytes it loads into A, X and Y. A is <MACHINE_FEATURES>, X is
;; 0, and Y is the ROM's version.
MachineIdentity:
    .word MACHINE_FEATURES
    .word 0
    .word ROM_VERSION

;; Moves the cursor to a line.
;;
;; At $FB5B.
;; In: A = the line, 0-23
;; Out: CV = A, TextBase/TextBaseHigh = its base address (<VerticalTab>)
;; Keeps: X
;; Also: TABV (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc VerticalTabTo
    .assert * = $FB5B, "VerticalTabTo must stay at $FB5B."
    sta CV
    jmp VerticalTab
.endproc

; Startup: the machine's name.
.scope Startup continued

;; Clears the screen and shows "Apple IIgs" at the top center.
;;
;; At $FB60. ROM 01 shows the copyright notices and the ROM's version too.
;; Also: APPLEII (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ShowTitle
    .assert * = $FB60, "Startup::ShowTitle must stay at $FB60."
    jsr Home
    .if ROM_VERSION = 0
    ldy #TITLE_LENGTH

    ;; Copies a character of the title to the top line, from the last.
    ;; Also: STITLE (A2RM79, IIEROM82, IIETRM85)
    Loop:
    lda a:Title - 1,y
    sta TextPage1 + TITLE_COLUMN - 1,y
    dey
    bne Loop
    rts
    .elseif ROM_VERSION = 1
    ldy #FIRMWARE_SHOW_COPYRIGHT
    bra RunFunction
    .else
    ldy #FIRMWARE_SHOW_NAME
    bra RunFunction
    .endif
.endproc
.if ROM_VERSION != 0

;; The offsets in a slot's ROM where <Startup::MouseSignature> is compared. The firmware's power-up looks for the
;; mouse's firmware in the slots, and clears the byte at $07F8 plus its slot.
MouseSignatureOffsets:
    .byte $05, $07, $0B, $FB

;; What the mouse's firmware has at <Startup::MouseSignatureOffsets>; the last byte is the mouse's own.
MouseSignature:
    .byte $38, $18, $01, $D6
.endif

.endscope

;; Makes the soft entry vector valid: <SoftEntryCheck> = <SoftEntryVector>'s high byte exclusive-ored with $A5. Call it
;; after changing the vector.
;;
;; At $FB6F.
;; Out: SoftEntryCheck = the check byte for <SoftEntryVector>'s current high byte, A = the same
;; Keeps: X, Y, carry
;; Also: SETPWRC (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ValidateSoftEntry
    .assert * = $FB6F, "ValidateSoftEntry must stay at $FB6F."
    lda SoftEntryVector + 1
    eor #SOFT_ENTRY_CHECK
    sta SoftEntryCheck
    rts
.endproc

;; Screen output with the Control-S pause: when A is a carriage return and the user has typed Control-S, waits for
;; another key before printing. Then prints A (<ScreenOutDirect>).
;;
;; At $FB78.
;; In: A = the character
;; Uses: A, Y
;; Keeps: X
;; Entry:
;;   WaitForKey = waits for a key, then prints A
;; Also: VIDWAIT (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ScreenOutPausing
    .assert * = $FB78, "ScreenOutPausing must stay at $FB78."
    ; Only a carriage return with Control-S waiting pauses.
    cmp #KEY_RETURN
    bne Print
    ldy Keyboard
    bpl Print
    cpy #KEY_CONTROL_S
    bne Print
    bit KeyboardStrobe

    ;; Waits for a key and clears the strobe, except for Control-C, which stays in the keyboard latch for the program to
    ;; see. Then prints A.
    ;;
    ;; At $FB88.
    ;; Also: KBDWAIT (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    WaitForKey:
    .assert * = $FB88, "ScreenOutPausing::WaitForKey must stay at $FB88."
    ldy Keyboard
    bpl WaitForKey
    cpy #KEY_CONTROL_C
    beq Print
    bit KeyboardStrobe

    ;; Prints the character.
    ;; Also: NOWAIT (A2RM79, IIEROM82, IIETRM85)
    Print:
    bra ScreenOutDirect
.endproc

; Escape: the cursor keys I, J, K and M, which keep escape mode on, and the 8 key.
.scope Escape continued

;; Performs a cursor key's command, reads the next key, and goes on in escape mode (<Escape::NextKey>).
;;
;; The keys I, J, K and M become the commands D, B, A and C (<Escape::CursorKeyCommands>).
;; In: A = I, J, K or M
;; Also: ESCNOW (A2RM79, IIETRM85)
.proc CursorKey
    tay
    lda a:CursorKeyCommands - 'I',y
    jsr Perform
    jsr ReadEscapeKey
    ; Falls into NextKey.
.endproc

;; Handles a key in escape mode: I, J, K and M move the cursor and keep escape mode on; any other key is performed once
;; and ends it.
;; In: A = the key
;; Also: ESCNEW (A2RM79, IIEROM82, IIETRM85)
.proc NextKey
    cmp #'N'
    bcs Perform
    cmp #'I'
    bcc Perform
    cmp #'L'
    bne CursorKey
    ; Falls into Perform.
.endproc

;; Performs a key of escape mode: 8 turns 80 columns on (<Escape::TurnOnFirmware>), and the others are
;; <Escape::Command>'s.
;; In: A = the key
;; Also: ESCOLD (A2RM79, IIEROM82, IIETRM85)
.proc Perform
    cmp #'8'
    sec
    bne Command
    bra TurnOnFirmware
.endproc

.endscope

;; The model identification byte: $06, as on the IIe.
;;
;; At $FBB3. Programs tell the Apple IIgs from the Enhanced IIe with <IdentifyMachine>.
;; Also: VERSION (IIEROM82, IIETRM85, IIGSFR87), F8VERSION (IIEROM82, IIETRM85)
ModelId:
.assert * = $FBB3, "ModelId must stay at $FBB3."
    .byte $06

; Escape: the 8 key's command.
.scope Escape continued

;; Escape 8: turns the 80-column firmware on, when slot 3 has it, by printing a character for
;; <CheckOutputState> to act on. When slot 3 does not have it, <Escape::Command> gets a byte of that slot's ROM in place
;; of the key.
.proc TurnOnFirmware
    jsr Startup::CheckSlot3Rom
    bne Command
    jsr SetOutputState::TurnOn80Next
    jmp CancelLine
.endproc

.endscope

;; The first of the identification bytes that mark an Enhanced IIe or later: 0.
;;
;; At $FBBF.
;; Also: ZIDBYTE2 (IIGSFR87)
EnhancedId:
.assert * = $FBBF, "EnhancedId must stay at $FBBF."
    .byte $00

;; The second of the identification bytes that mark an Enhanced IIe or later: $E0.
;;
;; At $FBC0.
;; Also: ZIDBYTE (IIGSFR87)
EnhancedId2:
.assert * = $FBC0, "EnhancedId2 must stay at $FBC0."
    .byte $E0

;; Computes a text line's base address on page one, in 40 columns.
;;
;; At $FBC1.
;; In: A = the line, 0-23
;; Out: TextBase/TextBaseHigh = the line's address, A = its low byte, carry = clear
;; Keeps: X, Y
;; Also: BASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc BaseAddress
    .assert * = $FBC1, "BaseAddress must stay at $FBC1."
    pha

    ; The high byte: page one's, plus the line's page.
    lsr a
    and #LowRes::PAGE_OF_LINE
    ora #>TextPage1
    sta TextBaseHigh

    ; The low byte: $80 for an odd line (bit 0, now in the carry), plus $28 for each third.
    pla
    and #LowRes::THIRD_OF_LINE
    bcc StoreLow
    ; The carry is set, so this adds LowRes::ODD_LINE_OFFSET.
    adc #LowRes::ODD_LINE_OFFSET - 1

    ;; Stores the low byte and multiplies its third by five.
    ;; Also: BASCLC2 (A2RM79, IIEROM82, IIETRM85)
    StoreLow:
    sta TextBase
    asl a
    asl a
    ora TextBase
    sta TextBase
    rts
.endproc

;; Rings the bell when A is Control-G: the pitch and volume are the Control Panel's.
;;
;; At $FBD9, BELL1 in the earlier manuals; the Firmware Reference gives that name to <RingBell::Always>.
;; <ScreenOutDirect> sends here every control character it does not perform itself; all but Control-G are ignored.
;; In: A = the character
;; Keeps: X
;; Entry:
;;   Always = rings the bell whatever A holds
.proc RingBell
    .assert * = $FBD9, "RingBell must stay at $FBD9."
    cmp #KEY_BELL
    bne AdvanceCursor::Done

    ;; Rings the bell whatever A holds.
    ;;
    ;; At $FBDD.
    ;; Keeps: X
    ;; Also: BELL1 (IIGSFR87)
    Always:
    .assert * = $FBDD, "RingBell::Always must stay at $FBDD."
    ldy #FIRMWARE_BELL
    bra SetLineBase::ToFirmware
    ; Unused.
    nop

    ; Two entries of the earlier Monitors' bell, after its pause and in its tone. The Firmware Reference calls the first
    ; one BELL1.2.
    .assert * = $FBE2, "The second bell entry must stay at $FBE2."
    bra Always

    ;; Rings the bell. The earlier Monitors started their tone here with a count in Y, which is ignored.
    ;;
    ;; At $FBE4.
    ;; Keeps: X
    ;; Also: BELL2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    Tone:
    .assert * = $FBE4, "RingBell::Tone must stay at $FBE4."
    bra Always
.endproc

;; Waits until a game paddle's timer runs, then reads it.
;;
;; A paddle's input is 1 while its timer runs, as it always does with no paddle connected, and 0 once it has run out.
;; With a paddle connected and its timer run out, this waits for ever: nothing here starts the timer.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
.proc WaitForPaddle
    lda Paddle0,x
    bpl WaitForPaddle
    ; Falls into StartPaddle.
.endproc

;; Reads a game paddle at the slow speed, through the firmware.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
.proc StartPaddle
    ldy #FIRMWARE_READ_PADDLE
    bra SetLineBase::ToFirmware
.endproc
    ; Unused.
    .byte $00

;; Stores a character at the cursor, then moves the cursor right.
;;
;; At $FBF0.
;; In: A = the character, as the screen shows it
;; Keeps: X
;; Also: STORADV (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc StoreAndAdvance
    .assert * = $FBF0, "StoreAndAdvance must stay at $FBF0."
    ldy CursorColumn
    sta (TextBase),y
    ; Falls into AdvanceCursor.
.endproc

;; Moves the cursor right; at the window's right edge, starts a new line.
;;
;; At $FBF4.
;; Keeps: X
;; Entry:
;;   Done = the return that <CursorUp>, <RingBell> and <Escape::Command> share
;; Also: ADVANCE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc AdvanceCursor
    .assert * = $FBF4, "AdvanceCursor must stay at $FBF4."
    inc CursorColumn
    lda CursorColumn
    cmp WindowWidth
    bcs CarriageReturn

    ;; The return that <CursorUp>, <RingBell> and <Escape::Command> share.
    ;; Also: RTS3 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Prints a character at the cursor, or performs Return, line feed, backspace or the bell.
;;
;; At $FBFD. Characters below $80 are stored as they are (inverse and flashing); other control characters go to
;; <RingBell>, which ignores all but Control-G, after <CheckCursorCommand> has taken Control-^. <CheckOutputState> takes
;; the character first, and may keep it.
;; In: A = the character
;; Keeps: X
;; Entry:
;;   Checked = prints a character, after <CheckOutputState>
;; Also: VIDOUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ScreenOutDirect
    .assert * = $FBFD, "ScreenOutDirect must stay at $FBFD."
    bra ToCheckOutputState

    ;; Prints a character, after <CheckOutputState>.
    ;; In: A = the character, carry = set when it is $A0 or more
    Checked:
    bcs StoreAndAdvance
    tay
    bpl StoreAndAdvance

    ; The control characters.
    cmp #KEY_RETURN
    beq CarriageReturn
    cmp #KEY_LINE_FEED
    beq LineFeed
    cmp #KEY_BACKSPACE
    bne CheckCursorCommand
    ; Falls into Backspace.
.endproc

;; Moves the cursor left; at the window's left edge, to the end of the line above.
;;
;; At $FC10.
;; Keeps: X, Y
;; Also: BS (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Backspace
    .assert * = $FC10, "Backspace must stay at $FC10."
    phy
    ldy #FIRMWARE_CURSOR_LEFT
    jsr CallFirmware
    bmi BackToLineAbove
    ply
    rts
.endproc

;; Moves the cursor up a line unless it is on the window's top line.
;;
;; At $FC1A.
;; Keeps: X
;; Also: UP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87), CURSUP (A2RM78)
.proc CursorUp
    .assert * = $FC1A, "CursorUp must stay at $FC1A."
    lda WindowTop
    cmp CV
    bcs AdvanceCursor::Done
    dec CV
    ; Falls into VerticalTab.
.endproc

;; Sets <TextBase>/<TextBaseHigh> for the cursor's line, <CV>.
;;
;; At $FC22.
;; Keeps: X, Y
;; Also: VTAB (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc VerticalTab
    .assert * = $FC22, "VerticalTab must stay at $FC22."
    lda CV
    ; Falls into SetLineBase.
.endproc

;; Sets <TextBase>/<TextBaseHigh> for a line, offset by the window's left edge.
;;
;; At $FC24.
;; In: A = the line
;; Out: TextBase/TextBaseHigh = the line's address, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: VTABZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetLineBase
    .assert * = $FC24, "SetLineBase must stay at $FC24."
    ; The firmware takes the line in TextBase and the caller's Y in A.
    sta TextBase
    tya
    ldy #FIRMWARE_LINE_BASE

    ;; Goes to the firmware function in Y; the routines around it branch here too.
    ;; Also: XGOTOCX (IIEROM82)
    ToFirmware:
    jmp CallFirmware
.endproc

; Escape: the commands, @ and A-F.
.scope Escape continued

;; Added with the carry set, takes 2 off the command: each step of <Escape::Command> checks two more letters.
COMMAND_PAIR_STEP = $100 - 3

;; Performs an escape command: @ clears the window (<Home>), A, B, C and D move the cursor right, left, down and up, E
;; clears to the end of the line and F to the end of the window. Other keys do nothing.
;;
;; At $FC2C.
;; In: A = the key, carry = set
;; Also: ESC1 (A2RM78, IIEROM82, IIETRM85)
.proc Command
    .assert * = $FC2C, "Escape::Command must stay at $FC2C."
    eor #'@'
    beq Home

    ; A and B: each step takes 2 off, so the first letter is below 0 and the second 0.
    adc #COMMAND_PAIR_STEP
    bcc AdvanceCursor
    beq Backspace

    ; C and D.
    adc #COMMAND_PAIR_STEP
    bcc LineFeed
    beq CursorUp

    ; E and F; F falls into ClearToEndOfWindow.
    adc #COMMAND_PAIR_STEP
    bcc ClearToEndOfLine
    bne AdvanceCursor::Done
.endproc

.endscope

;; Clears from the cursor to the end of the window.
;;
;; At $FC42.
;; Keeps: X
;; Also: CLREOP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ClearToEndOfWindow
    .assert * = $FC42, "ClearToEndOfWindow must stay at $FC42."
    ldy #FIRMWARE_CLEAR_TO_END_OF_WINDOW
    bne SetLineBase::ToFirmware
.endproc

;; Prints a character on the screen: in 80 columns through the firmware, otherwise with the Control-S pause
;; (<ScreenOutPausing>). The end of <ScreenOutNoInverse>.
;;
;; At $FC46.
;; In: A = the character as given, Y = the character to print, SavedOutputY = the caller's Y
;; Out: Y = SavedOutputY
;; Keeps: X
.proc ScreenOutByWidth
    .assert * = $FC46, "ScreenOutByWidth must stay at $FC46."
    bit Columns80State
    bpl FortyColumns

    ; 80 columns: the firmware prints A.
    ldy #FIRMWARE_OUTPUT
    bra SetLineBase::ToFirmware

    ;; Prints Y's character with the Control-S pause, then restores the caller's Y.
    FortyColumns:
    tya
    pha
    jsr ScreenOutPausing
    pla
    ldy SavedOutputY
    rts
.endproc

;; Clears the window and puts the cursor at its top left.
;;
;; At $FC58.
;; Keeps: X
;; Also: HOME (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Home
    .assert * = $FC58, "Home must stay at $FC58."
    ldy #FIRMWARE_HOME
    bra SetLineBase::ToFirmware
.endproc

;; Goes to <CheckOutputState> with the character in the accumulator's high byte.
;; In: A = the character
.proc ToCheckOutputState
    xba
    jmp CheckOutputState
.endproc
    ; Unused.
    .byte $00, $00

;; Moves the cursor to the start of the next line.
;;
;; At $FC62.
;; Keeps: X
;; Also: CR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc CarriageReturn
    .assert * = $FC62, "CarriageReturn must stay at $FC62."
    lda #0
    sta CursorColumn
    ; Falls into LineFeed.
.endproc

;; Moves the cursor down a line, scrolling the window at its bottom.
;;
;; At $FC66.
;; Keeps: X
;; Also: LF (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc LineFeed
    .assert * = $FC66, "LineFeed must stay at $FC66."
    inc CV
    lda CV
    cmp WindowBottom
    bcc SetLineBase

    ; The bottom line: the cursor stays on it.
    dec CV
    ; Falls into Scroll.
.endproc

;; Scrolls the text window up one line and clears the bottom line.
;;
;; At $FC70.
;; Keeps: X
;; Also: SCROLL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Scroll
    .assert * = $FC70, "Scroll must stay at $FC70."
    ldy #FIRMWARE_SCROLL
    bra SetLineBase::ToFirmware
.endproc

;; The end of <ScreenOut>: applies <InverseMask> to a printable character, then prints it.
;; In: A = the character, carry = clear for a control character; the character pushed
;; Also: DOCOUT1 (IIETRM85)
.proc ApplyInverse
    bcc Print
    and InverseMask

    ;; Prints it, its push already done.
    ;; Also: DOCOUT2 (IIETRM85)
    Print:
    jmp ScreenOutNoInverse::Pushed
.endproc

;; The end of <Backspace> at the window's left edge: moves the cursor to the last column of the line above.
;;
;; The caller's Y is on the stack.
.proc BackToLineAbove
    lda WindowWidth
    ldy #FIRMWARE_CURSOR_TO_LINE_END
    jsr CallFirmware
    ply
    bra CursorUp
.endproc

; The states that <OutputState> holds, for the character printed next.

;; Control-^, with its high bit set: the character after it becomes the cursor.
KEY_CHANGE_CURSOR = Ascii::RS | $80

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = $81

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = $40

;; <OutputState>: a character has just become the cursor.
CURSOR_TAKEN = $01

;; Performs Control-^, which makes the next character printed the cursor; leaves other control characters to <RingBell>.
;; In: A = the character
.proc CheckCursorCommand
    cmp #KEY_CHANGE_CURSOR
    beq SetOutputState
    jmp RingBell
.endproc

;; Sets <OutputState> to <TAKE_CURSOR>.
;; Keeps: X, Y
;; Entry:
;;   TurnOn80Next = sets <OutputState> to <TURN_ON_80>
;;   Store = sets <OutputState> to A
.proc SetOutputState
    lda #TAKE_CURSOR
    bra Store

    ;; Sets <OutputState> to <TURN_ON_80>.
    TurnOn80Next:
    lda #TURN_ON_80

    ;; Sets <OutputState> to A.
    ;; In: A = the state
    Store:
    sta OutputState
    rts
.endproc

;; Prints the address in PC and decodes its instruction, through the firmware. Nothing here comes this way.
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: INSDS1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc PrintPcAndDecode
    ldy #FIRMWARE_PRINT_PC_AND_DECODE

    ;; Goes to the firmware function in Y; <Escape::ReadEscapeKey> and <TurnOn80> branch here.
    ToFirmware:
    bra SetLineBase::ToFirmware
.endproc
    ; Unused.
    .byte $00

;; Clears from the cursor to the end of the line.
;;
;; At $FC9C.
;; Keeps: X
;; Also: CLREOL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ClearToEndOfLine
    .assert * = $FC9C, "ClearToEndOfLine must stay at $FC9C."
    sec
    ; The opcode of BCC, which is not taken: its displacement is the clc.
    .byte $90
    ; Falls into ClearLineFrom, after its clc.
.endproc

;; Clears from column Y to the end of the line.
;;
;; At $FC9E.
;; In: Y = the column
;; Keeps: X
;; Also: CLREOLZ (IIEROM82, IIETRM85, IIGSFR87), CLEOLZ (A2RM78, A2RM79)
.proc ClearLineFrom
    .assert * = $FC9E, "ClearLineFrom must stay at $FC9E."
    clc
    sty ScrollBase

    ; ClearToEndOfLine comes with the carry set.
    ldy #FIRMWARE_CLEAR_TO_END_OF_LINE
    bcs SetLineBase::ToFirmware
    iny
    bra SetLineBase::ToFirmware
.endproc
.assert FIRMWARE_CLEAR_LINE_FROM = FIRMWARE_CLEAR_TO_END_OF_LINE + 1, "ClearLineFrom counts on this."
