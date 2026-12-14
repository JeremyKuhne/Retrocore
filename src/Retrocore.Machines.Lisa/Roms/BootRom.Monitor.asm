; retrocore: style=strict
;; LISA BOOT ROM: THE MONITOR
;;
;; The monitor (LBRM84, section 4.0), from $FE2544: the jump table's entry to it, the customer mode's alert and its
;; buttons, the service mode's options (display and set memory, call a program, loop on a test, adjust the video and
;; power cycle) and the line input they read their hex numbers from.


;; The monitor's entry for other software (LBRM84, section 5.0 and appendix C): saves the registers, clears the
;; power-up status and the ROM's flags, and enters the monitor without the Continue button (<RomFlags> bit 1).
;; In: d0 = an error code to show, its low word, or 0; a2 = an icon to show, or 0; a3 = a message to show, or 0
.proc Monitor
    bsr.w SaveRegisters
    clr.l d7
    clr.b [RomFlags].w
    bset #$01,[RomFlags].w
    ; Falls into EnterMonitor.
.endproc

;; The monitor (LBRM84, section 4.0), with the registers saved: turns the floppy controller's interrupts off, resets
;; the COPS, turns the mouse on with its pointer at the screen's middle, then draws the customer mode's alert box with
;; the icon, the error code and the message, and enters the customer mode.
;; In: d0 = an error code to show, its low word, or 0; a2 = an icon to show, or 0; a3 = a message to show, or 0
.proc EnterMonitor
    movem.l d0/a2-a3,-[a7]
    bsr.w DisableFloppyInterrupts
    bsr.w HoldCopsReset
    bsr.w ReleaseCopsReset
    bsr.w L_FE2FCC
    movem.l [a7]+,d0/a2-a3

    ; Entered here with the COPS set up: a new stack, the screen, the desktop's gray and the alert box.
    Alert:
    movea.w #InitialStack,a7
    movem.l d0/a2-a3,-[a7]
    bsr.w ShowScreen
    bsr.w L_FE30D6
    bsr.w L_FE3168
    movem.l [a7]+,d0/a2
    move.l a2,d1
    beq Code
    bsr.w L_FE352C

    ; The error code: below the icon, or at the icon's place without one.
    Code:
    tst.w d0
    beq Message
    move.l a2,d1
    bne BelowIcon
    moveq #$7E,d5
    moveq #$12,d6
    bsr.w DisplayErrorCode
    bra Message
    BelowIcon:
    bsr.w ShowErrorCode
    Message:
    movea.l [a7]+,a3
    move.l a3,d0
    beq CustomerMode
    bsr.w L_FE36DA
    ; Falls into CustomerMode.
.endproc

;; The monitor's customer mode (LBRM84, section 4.1): masks interrupts, sets the vectors, and offers the alert's
;; buttons as the menu's items: <Restart> (Apple-1) unless <RomFlags> bit 0 is set; Continue (Apple-2)
;; unless bit 1 is, or a fatal error is in the power-up status (a bit in $001E3FFA) or the memory test found an error
;; in the boot area (the second 128K); and Startup From... (Apple-3). Then waits for a choice, with Apple needed for
;; a key (bit 5); Startup From... goes to the boot menu.
.proc CustomerMode
    ori #$0700,sr
    bsr.w SetVectors
    clr.w [MenuItems].w
    andi.b #$0F,[RomFlags].w
    bset #$06,[RomFlags].w
    btst #$01,[RomFlags].w
    bne RestartButton
    move.l [PowerUpStatus].w,d0
    andi.l #$001E3FFA,d0
    bne Fatal
    tst.w [MemoryTestResults + 2].w
    bne Fatal
    movea.w #$2956,a1
    move.b #$F1,d0
    lea [ContinueText,pc],a3
    movea.w #$2CE8,a2
    clr.l d1
    bsr.w L_FE327A
    bra RestartButton
    Fatal:
    bset #$01,[RomFlags].w
    RestartButton:
    btst #$00,[RomFlags].w
    bne StartupButton
    movea.w #$1876,a1
    move.b #$F4,d0
    lea [RestartText,pc],a3
    movea.w #$1C08,a2
    clr.l d1
    bsr.w L_FE327A
    StartupButton:
    movea.w #$3A36,a1
    move.w #$00F2,d0
    lea [StartupFromText,pc],a3
    movea.w #$3DC8,a2
    moveq #-$01,d1
    bsr.w L_FE327A
    bsr.w L_FE300E
    bset #$05,[RomFlags].w
    Choose:
    bsr.w L_FE2C46
    bcs.w ContinueTests::CopsError
    bsr.w L_FE2FEA
    cmpi.b #$F2,d0
    bne NotStartup
    bsr.w L_FE30DA
    bra.w BootMenu
    NotStartup:
    btst #$00,[RomFlags].w
    bne ContinueTests
    cmpi.b #$F4,d0
    bne ContinueTests
    ; Falls into Restart.
.endproc

;; Restarts the power-up tests from the start, in setup mode, with the power-up status cleared: the jump table's first
;; entry, and the customer mode's Restart button.
.proc Restart
    clr.l d7
    tst.b [SetupOn]
    bra.w Reset::RestartTests
.endproc

;; The customer mode's other choices. Continue (Apple-2), when offered, redraws the desktop, keeps only the boot key,
;; menu key and warm start bits of the status, and goes on from the power-up status: an MMU error (bit 0) goes on at
;; the parallel VIA's test; with none of bits 0 to 19 and 23 it boots; otherwise, under the testing alert with the
;; mouse off ($70), a video error (bit 2) goes on at the parity logic's test, bits 7 to 14 (of which only the clock's
;; can be set with Continue offered) at the I/O slots', bits 15 and 16 (the serial ports) at the floppy controller's,
;; and any other (such as the keyboard disconnected) at the I/O board's. Apple-S enters the service mode; anything
;; else beeps.
;; In: d0 = the choice
.proc ContinueTests
    btst #$01,[RomFlags].w
    bne NotContinue
    cmpi.b #$F1,d0
    bne NotContinue
    bsr.w L_FE30DA
    andi.l #$70000000,d7
    move.l [PowerUpStatus].w,d0
    btst #$00,d0
    bne.w TestParallelVia
    andi.l #$008FFFFF,d0
    beq.w StartBoot::Choose
    move.l d0,-[a7]
    bsr.w L_FE3180
    move.b #$70,d0
    bsr.w SendCopsCommand
    move.l [a7]+,d0
    btst #$02,d0
    beq NotVideo
    movea.w #PROCESSOR_ICON,a1
    bsr.w L_FE3574
    bra.w TestParityLogic
    NotVideo:
    lsr.l #7,d0
    tst.b d0
    bne.w TestSlots
    lsr.l #2,d0
    tst.b d0
    beq IoBoard
    movea.w #IO_BOARD_ICON,a1
    bsr.w L_FE3574
    bra.w TestFloppyController
    IoBoard:
    tst.b [HardErrorDetectOn]
    bra.w TestIoBoard
    NotContinue:
    cmpi.b #$F6,d0
    beq.w ServiceMode
    bsr.w ErrorBeep
    bsr.w L_FE300E
    bra.w CustomerMode::Choose

    ; The COPS reported a failure (D0 = 52, the I/O board's, or 53, the keyboard's): shows it with the I/O board's icon.
    CopsError:
    lea [IoBoardImage,pc],a2
    suba.l a3,a3
    bra.w EnterMonitor::Alert

    ; Unreachable.
    clr.l d0
.endproc

;; Fills the screen, 32,760 bytes from <ScreenBase>, with a long word.
;; In: d0 = the long word
;; Out: a0 = after the screen
.proc FillScreen
    movea.l [ScreenBase].w,a0
    move.w #$1FFD,d1
    Fill:
    move.l d0,[a0]+
    dbf d1,Fill
    rts
.endproc

;; Waits for a key, or the mouse button, to go down.
;; Out: d0 = the key's code
.proc WaitKeyDown
    bsr.w L_FE2D38
    tst.b d0
    bpl WaitKeyDown
    rts
.endproc

;; Beeps for a choice or an input the monitor doesn't take.
.proc ErrorBeep
    moveq #$20,d0
    move.w #$00FA,d1
    moveq #$04,d2
    bsr.w Beep
    rts
.endproc

;; The character a key gives, from <KeyCharacters>.
;; In: d0 = the key's code, up or down
;; Out: d0 = the character, in the low byte, 0 for a key that gives none; or 2 for a code whose low 7 bits are below $20
;; Keeps: d1, a0
.proc KeyCharacter
    movem.l d1/a0,-[a7]
    lea [KeyCharacters,pc],a0
    move.w d0,d1
    andi.w #$007F,d1
    subi.w #$0020,d1
    bpl Character
    moveq #$02,d0
    bra Done
    Character:
    move.b [$00,a0,d1.w],d0
    Done:
    movem.l [a7]+,d1/a0
    rts
.endproc

;; The monitor's service mode (LBRM84, section 4.2), from the customer mode's Apple-S: the service mode's window and
;; the options menu, then each choice by its key or the mouse.
.proc ServiceMode
    bsr.w L_FE30DA
    bsr.w ShowServiceWindow
    bsr.w ShowOptions
    bsr.w L_FE300E

    ; Waits for an option; Quit goes back to the customer mode with Restart offered.
    Choose:
    bsr.w L_FE2C46
    bcs ContinueTests::CopsError
    bsr.w L_FE2FEA
    cmpi.b #$F4,d0
    beq.w DisplayMemory
    cmpi.b #$F1,d0
    beq.w SetMemory
    cmpi.b #$F2,d0
    beq.w CallProgram
    cmpi.b #$F3,d0
    beq.w LoopOnTest
    cmpi.b #$E4,d0
    beq.w AdjustVideo
    cmpi.b #$E1,d0
    beq.w ServicePowerCycle
    cmpi.b #$E2,d0
    bne Other
    bclr #$00,[RomFlags].w
    clr.l d0
    suba.l a2,a2
    suba.l a3,a3
    bra.w EnterMonitor::Alert
    Other:
    bra.w What
.endproc

;; Shows the service mode's options menu: <OptionsText>'s pull-down menu with <OptionTexts>, its items keyed by
;; <OptionKeys>.
.proc ShowOptions
    clr.w [MenuItems].w
    andi.b #$0F,[RomFlags].w
    moveq #$12,d0
    moveq #$07,d1
    mulu #$000B,d1
    lea [OptionsText,pc],a3
    bsr PullDownMenu
    moveq #$07,d4
    movea.w #$05A2,a1
    movea.w #$0658,a2
    lea [OptionTexts,pc],a3
    lea [OptionKeys,pc],a4
    bsr.w L_FE336A
    rts
.endproc

;; Draws a pull-down menu: clears the menu bar, the top 16 lines, draws the menu's box below it and its title at the
;; bar's left, inverted; notes a menu in <RomFlags> bit 7, which highlighting an item follows.
;; In: d0 = the box's width, in bytes; d1 = its height, in lines, less 2; a3 = the title
;; Keeps: d0, d1
.proc PullDownMenu
    movem.l d0-d1,-[a7]
    bset #$07,[RomFlags].w
    bsr.w L_FE3114
    addq.w #2,d1
    movea.w #$05A2,a1
    bsr.w L_FE31E6
    movea.w #$0111,a1
    bsr.w L_FE3406
    clr.l d1
    bsr.w L_FE3634
    suba.l a2,a3
    move.l a3,d2
    addq.w #2,d2
    andi.b #$FE,d2
    move.w d2,d0
    moveq #$0E,d1
    moveq #-$01,d2
    suba.w #$005B,a1
    bsr.w L_FE312E
    movem.l [a7]+,d0-d1
    rts
.endproc

;; Draws the service mode's window, titled <ServiceModeText>, and starts its output at its top line.
.proc ShowServiceWindow
    movea.w #$0EDA,a1
    moveq #$42,d0
    move.l #$00000140,d1
    lea [ServiceModeText,pc],a3
    bsr.w L_FE31C6
    move.w #$003E,[OutputLine].w
    move.w #$0018,[OutputColumn].w
    rts
.endproc

;; The service mode's Display Mem option (LBRM84, section 4.2.1): asks for an address, rounded down to even, and a
;; count of bytes, 4 hex digits after a space or after <CountPrompt>, 16 if none; then shows 16 bytes a line, the
;; address and eight words, until the count is used. An empty address ends it.
.proc DisplayMemory
    bsr.w AskAddress
    bcs.w What
    tst.w d3
    beq.w OptionDone
    bclr #$00,d2
    movea.l d2,a2
    bsr.w NextCharacter
    bcs AskCount
    cmpi.b #$20,d0
    beq Count
    AskCount:
    lea [CountPrompt,pc],a3
    bsr.w Prompt
    Count:
    moveq #$04,d1
    bsr.w ParseHex
    bcs.w What
    bsr.w NewLine
    tst.w d3
    beq Default
    bra Line
    Default:
    moveq #$10,d2
    Line:
    move.l a2,d0
    moveq #$08,d1
    bsr.w ShowHex
    addq.w #4,d6
    moveq #$08,d4
    Word:
    move.w [a2]+,d0
    moveq #$04,d1
    bsr.w ShowHex
    addq.w #1,d6
    subq.w #1,d4
    bne Word
    subq.l #8,d2
    subq.l #8,d2
    ble Done
    bsr.w NewLine
    bra Line
    Done:
    bsr.w NewLine
    bra.w OptionDone
.endproc

;; The service mode's Set Memory option (LBRM84, section 4.2.2): asks for an address, then values of up to 8 hex digits
;; after a space or after <DataPrompt>, each written to the next address: a byte for up to 2 digits, a word for up to
;; 4 and a long word for more, the address first rounded down to even for those.
.proc SetMemory
    bsr.w AskAddress
    bcs.w What
    tst.w d3
    beq.w OptionDone
    movea.l d2,a2
    bsr.w NextCharacter
    bcs AskData
    cmpi.b #$20,d0
    beq Value
    AskData:
    lea [DataPrompt,pc],a3
    bsr.w Prompt
    Value:
    moveq #$08,d1
    bsr.w ParseHex
    bcs.w What
    tst.w d3
    beq.w OptionDone
    cmpi.b #$02,d3
    bgt NotByte
    move.b d2,[a2]+
    bra Next
    NotByte:
    move.l a2,d0
    bclr #$00,d0
    movea.l d0,a2
    cmpi.b #$04,d3
    bgt Long
    move.w d2,[a2]+
    bra Next
    Long:
    move.l d2,[a2]+
    Next:
    bsr.w NextCharacter
    bcs Done
    cmpi.b #$20,d0
    bne.w What
    bra Value
    Done:
    bra.w OptionDone
.endproc

;; The service mode's Call Program option (LBRM84, section 4.2.3): asks for an address, rounded down to even, loads
;; D0-D7 and A0-A5 from <SavedRegisters> and calls it, with A6 the address; then saves the registers there again.
.proc CallProgram
    bsr.w AskAddress
    bcs.w What
    tst.w d3
    beq.w OptionDone
    bclr #$00,d2
    move.l d2,[SavedA6].w
    lea [SavedRegisters].w,a6
    movem.l [a6]+,d0-d7/a0-a5
    movea.l [SavedA6].w,a6
    jsr [a6]
    bsr.w SaveRegisters
    bra.w OptionDone
.endproc

;; The service mode's Loop On Test option (LBRM84, section 4.2.4): lists <TestMenuText> and asks for one hex digit, 1
;; to C; then shows the testing alert with the icon of the board under test (tests 1 to 4 the processor board's, 5 to
;; 10 the I/O board's, 11 memory's, 12 the slots'), notes the tests looping and goes to the test through
;; <LoopTests>.
.proc LoopOnTest
    bsr.w ShowServiceWindow
    bsr.w NewLine
    lea [TestMenuText,pc],a3
    moveq #$18,d4
    bsr.w L_FE3700
    lea [TestPrompt,pc],a3
    bsr.w Prompt
    bcs.w What
    tst.w d3
    bne Chosen
    bsr.w ShowServiceWindow
    bra.w OptionDone
    Chosen:
    subq.w #1,d3
    bne.w What
    moveq #$01,d1
    bsr.w ParseHex
    cmpi.b #$0C,d2
    bhi.w What
    subq.w #1,d2
    bmi.w What
    move.l d2,-[a7]
    bsr.w L_FE30DA
    bsr.w L_FE3180
    move.l [a7]+,d2
    cmpi.b #$04,d2
    bge NotProcessor
    movea.w #PROCESSOR_ICON,a1
    bra Run
    NotProcessor:
    cmpi.b #$0A,d2
    bge NotIoBoard
    movea.w #IO_BOARD_ICON,a1
    bra Run
    NotIoBoard:
    cmpi.b #$0B,d2
    bge Slots
    movea.w #MEMORY_ICON,a1
    bra Run
    Slots:
    movea.w #SLOTS_ICON,a1
    Run:
    bsr.w L_FE3574
    add.w d2,d2
    bset #StatusBit::LOOPING,d7
    lea [LoopTests,pc],a0
    adda.w [$00,a0,d2.w],a0
    jmp [a0]
.endproc

;; Loops on the MMU test, from the service mode's loop-on-test option: enters setup mode for it.
LoopMmuTest:
    tst.b [SetupOn]
    bra.w Reset::TestMmu

;; Loops on the memory test, from the service mode's loop-on-test option: first sets parameter memory's option for
;; the extended memory test and its boot device to 2, the ProFile, with a new checksum.
LoopMemoryTest:
    bset #$06,[ParameterOptions]
    moveq #$02,d0
    bsr.w SetParameterBootDevice
    bra.w MemoryTests::Start

;; One entry of <LoopTests>: where a test starts, as a signed word offset from the table.
;; Parameters:
;;   test = where the test starts
.macro LoopTest test
    .dbyt ((test) - LoopTests) & $FFFF
.endmacro

;; The tests the service mode's loop-on-test option runs, in the order <TestMenuText> numbers them, 1 to C.
LoopTests:
    LoopTest Reset::TestChecksum
    LoopTest LoopMmuTest
    LoopTest TestRetrace
    LoopTest TestParityLogic
    LoopTest TestParallelVia
    LoopTest TestKeyboardVia
    LoopTest StartCops
    LoopTest TestSerial
    LoopTest TestFloppyController
    LoopTest TestClock
    LoopTest LoopMemoryTest
    LoopTest TestSlotCards
.assert * - LoopTests = 12 * 2, "Twelve tests, a word each."

;; The service mode's Adjust Video option (LBRM84, section 4.2.5): a crosshatch of white lines on black, lines 0 and
;; every 28 from 27 to 363, and pixels 0 and every 45 from 44 to 719, so on all four edges; until a key or the mouse
;; button goes down.
.proc AdjustVideo
    moveq #-$01,d0
    bsr.w FillScreen
    clr.l d0
    bsr ClearScreenLine
    moveq #$1B,d0
    moveq #$1C,d1
    moveq #$0C,d2
    Rows:
    bsr ClearScreenLine
    add.w d1,d0
    dbf d2,Rows
    clr.l d0
    bsr ClearScreenColumn
    moveq #$2C,d0
    moveq #$2D,d1
    moveq #$0F,d2
    Columns:
    bsr ClearScreenColumn
    add.w d1,d0
    dbf d2,Columns
    bsr.w WaitKeyDown
    bra.w ServiceMode
.endproc

;; Clears a line of the screen, 90 bytes.
;; In: d0 = the line
;; Keeps: d0, d1, a0
.proc ClearScreenLine
    movem.l d0-d1/a0,-[a7]
    moveq #$5A,d1
    mulu d1,d0
    movea.l [ScreenBase].w,a0
    adda.l d0,a0
    Clear:
    clr.b [a0]+
    subq.w #1,d1
    bne Clear
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Clears a column of pixels down the screen, 364 lines.
;; In: d0 = the pixel's column
;; Keeps: d0-d3, a0
.proc ClearScreenColumn
    movem.l d0-d3/a0,-[a7]
    moveq #$08,d1
    divu d1,d0
    clr.l d2
    move.w d0,d2
    movea.l [ScreenBase].w,a0
    adda.l d2,a0
    swap d0
    sub.w d0,d1
    subq.w #1,d1
    moveq #$5A,d2
    move.w #$016C,d3
    Line:
    bclr d1,[a0]
    adda.l d2,a0
    subq.w #1,d3
    bne Line
    movem.l [a7]+,d0-d3/a0
    rts
.endproc

;; The service mode's Power Cycle option (LBRM84, section 4.2.6): redraws the desktop and starts power cycling at
;; its first pass.
.proc ServicePowerCycle
    bsr.w L_FE30DA
    bra.w PowerCycle::FirstPass
.endproc

;; Answers input the service mode doesn't take: beeps, shows <WhatPrompt> and goes back to the options menu.
.proc What
    bsr.w ErrorBeep
    lea [WhatPrompt,pc],a3
    bsr.w ShowDialogMessage
    bra OptionDone::Menu
.endproc

;; Ends a service mode option: clears the dialog box, then shows the options menu again and waits for the next.
.proc OptionDone
    bsr.w ClearDialog

    ; Entered here to keep the dialog box.
    Menu:
    bsr.w ShowOptions
    bsr.w L_FE300E
    bra.w ServiceMode::Choose
.endproc

;; Asks for input: draws the dialog box, shows a prompt in it below scan line 24, at column 24, and reads a line after
;; it.
;; In: a3 = the prompt
;; Out: d3 = the characters read; a0 = <InputLine>; a1 = after the characters
;; Keeps: d5, d6, a2
.proc Prompt
    movem.l d5-d6/a2,-[a7]
    bsr.w L_FE31B2
    move.w #$0018,d5
    move.w #$0018,d6
    bsr.w L_FE3418
    addq.w #2,d2
    move.w d2,[InputColumn].w
    bsr.w L_FE3700
    bsr.w ReadLine
    movem.l [a7]+,d5-d6/a2
    rts
.endproc

;; Reads a line from the keyboard into <InputLine>, showing it as it is typed, up to Return: Backspace takes back the
;; last character; a 49th character beeps instead.
;; In: d5 = the scan line the line shows at; d6 = its byte column
;; Out: d3 = the characters read; a0 = <InputLine>; a1 = after the characters
.proc ReadLine
    movea.l #InputLine,a0
    movea.l a0,a1
    clr.l d3
    Key:
    bsr.w WaitKeyDown
    bsr.w KeyCharacter
    tst.b d0
    beq Key
    cmpi.b #$08,d0
    bne NotBackspace
    tst.w d3
    beq Key
    subq.w #1,d3
    tst.b -[a1]
    bsr.w BackColumn
    bsr.w EraseCharacter
    bra Key
    NotBackspace:
    cmpi.b #$0D,d0
    beq Done
    cmpi.b #$30,d3
    blt Store
    bsr.w ErrorBeep
    bra Key
    Store:
    addq.w #1,d3
    bsr.w StoreCharacter
    bsr.w L_FE373A
    bra Key
    Done:
    rts
.endproc

;; Scrolls the service mode's window's text up a line of text, 10 scan lines: 270 lines of 66 bytes from column 24,
;; each from 10 lines below, from below scan line 72 on.
;; Out: d5 = 332, the window's last line of text; d6 = 24, its first column
;; Keeps: d0-d2, a0
.proc ScrollServiceWindow
    movem.l d0-d2/a0,-[a7]
    moveq #$48,d5
    moveq #$18,d6
    bsr.w L_FE371A
    movea.l a6,a0
    adda.w #$0384,a0
    move.w #$001B,d2
    Text:
    move.w #$000A,d1
    ScanLine:
    move.w #$0042,d0
    Copy:
    move.w [a0]+,[a6]+
    subq.w #2,d0
    bgt Copy
    addq.w #1,d5
    moveq #$18,d6
    bsr.w L_FE371A
    movea.l a6,a0
    adda.w #$0384,a0
    subq.w #1,d1
    bne ScanLine
    subq.w #1,d2
    bne Text
    move.w #$014C,d5
    move.w #$0018,d6
    movem.l [a7]+,d0-d2/a0
    rts
.endproc

;; Moves the service mode's output to the start of its next line, scrolling the window at its bottom.
;; Out: d5 = the line, in <OutputLine>; d6 = 24, in <OutputColumn>
.proc NewLine
    move.w [OutputLine].w,d5
    moveq #$18,d6
    addi.w #$000A,d5
    cmpi.w #$014C,d5
    ble Save
    bsr ScrollServiceWindow
    Save:
    move.w d5,[OutputLine].w
    move.w d6,[OutputColumn].w
    rts
.endproc

;; Moves back a column, but not before <InputColumn>.
;; In: d6 = the column
;; Out: d6 = the column before, or <InputColumn>
.proc BackColumn
    subq.w #1,d6
    cmp.w [InputColumn].w,d6
    bge Done
    move.w [InputColumn].w,d6
    Done:
    rts
.endproc

;; Erases the character at the column, drawing a space there, and stays at it.
;; In: d5 = the scan line; d6 = the column
;; Out: d0 = a space
.proc EraseCharacter
    move.w #$0020,d0
    bsr.w L_FE373A
    subq.w #1,d6
    rts
.endproc

;; Stores a character in <InputLine>, unless it is full.
;; In: d0 = the character; a1 = where it goes
;; Out: a1 = after it
.proc StoreCharacter
    move.l a2,-[a7]
    movea.w #InputLine + INPUT_LINE_SIZE,a2
    cmpa.l a1,a2
    beq Done
    move.b d0,[a1]+
    Done:
    movea.l [a7]+,a2
    rts
.endproc

;; Takes the next character of the line read.
;; In: a0 = the next character; a1 = after the last
;; Out: carry = set at the end; d0 = the character; a0 = after it
.proc NextCharacter
    cmpa.l a0,a1
    beq End
    move.b [a0]+,d0
    bra Done
    End:
    ori #$01,ccr
    Done:
    rts
.endproc

;; Asks for an address, with <AddressPrompt>: up to 8 hex digits.
;; Out: carry = set if the input isn't hex; d2 = the address; d3 = its digits, 0 for none; a0 = after them, at a space
;;      if one ends them; a1 = after the line
.proc AskAddress
    lea [AddressPrompt,pc],a3
    bsr.w Prompt
    moveq #$08,d1
    bsr ParseHex
    rts
.endproc

;; Reads a hex number from the line read, up to a space, the line's end or a number of digits; a space it leaves next.
;; In: d1 = the most digits; a0 = the next character; a1 = after the last
;; Out: carry = set for a character neither a digit, A to F, nor a space; d2 = the number; d3 = its digits; a0 = after
;;      them
.proc ParseHex
    clr.l d3
    clr.l d2
    Digit:
    bsr NextCharacter
    bcs Done
    cmpi.b #$20,d0
    bne NotSpace
    tst.b -[a0]
    bra Done
    NotSpace:
    cmpi.b #$30,d0
    blt Invalid
    cmpi.b #$39,d0
    bls Hex
    cmpi.b #$41,d0
    blt Invalid
    cmpi.b #$46,d0
    bgt Invalid
    Hex:
    bsr HexDigitValue
    lsl.l #4,d2
    or.b d0,d2
    addq.w #1,d3
    cmp.b d3,d1
    bne Digit
    Done:
    andi #$FE,ccr
    bra Return
    Invalid:
    ori #$01,ccr
    Return:
    rts
.endproc

;; The value of a hex digit, 0 to 9 or A to F.
;; In: d0 = the digit
;; Out: d0 = its value
.proc HexDigitValue
    cmpi.b #$40,d0
    bgt Letter
    subi.b #$30,d0
    bra Done
    Letter:
    subi.b #$41,d0
    addi.b #$0A,d0
    Done:
    rts
.endproc

;; Draws the dialog box and shows a message in it, below scan line 24, at column 24.
;; In: a3 = the message
;; Keeps: d0, d5, d6
.proc ShowDialogMessage
    movem.l d0/d5-d6,-[a7]
    bsr.w L_FE31B2
    move.w #$0018,d5
    move.w #$0018,d6
    bsr.w L_FE371A
    bsr.w L_FE3700
    movem.l [a7]+,d0/d5-d6
    rts
.endproc

;; Clears the dialog box: paints the desktop's gray over lines 17 to 40, under the menu bar.
.proc ClearDialog
    moveq #$5A,d0
    movea.w #$05FA,a6
    clr.l d1
    movea.l a6,a5
    move.l #$00000708,d1
    addi.l #$00000168,d1
    adda.l d1,a5
    bsr.w L_FE30EE
    rts
.endproc
