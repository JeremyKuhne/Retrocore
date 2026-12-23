; retrocore: style=strict
;; Macintosh Plus and SE ROMs: exceptions and system errors ($401082-$401451 and $4012C6-$401659)
;;
;; What happens when the 68000 takes an exception, or a program calls <SysError>: the registers are kept, and a debugger
;; or an alert, "Sorry, a system error occurred", says so. The alerts are in a table, the resource 'DSAT' 0 of the
;; System file, which <DSAlertTab> points to: a word with how many entries it has, and for each entry its number, its
;; length and its bytes, which are an alert, a text, an icon, the buttons or a routine (<DrawAlertText>,
;; <WaitForButton>, <FindAlertEntry>). The first entry is the alert for the errors that have none.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the errors and the variables. The table's layout is from the code
;; here.

; What <SysError> has on the stack while an alert is on the screen.

;; The bytes of a drawing port.
;; Also: portRec (INSIDEMAC3)
PORT_BYTES = 108

;; Of a drawing port, the top left of its bits' bounds.
;; Also: portBounds (INSIDEMAC3)
PORT_BOUNDS = 8

;; The bytes for the drawing port, two pointers for its regions' handles, and QuickDraw's variables.
ALERT_FRAME_BYTES = $015A

;; How far QuickDraw's arrow cursor is below its variable for the current port.
QUICKDRAW_ARROW = 108

;; How far down the next line of an alert's text or of a button's is.
ALERT_LINE_HEIGHT = 14

;; The bytes of a button in the alerts' table: its text, its rectangle and its routine.
BUTTON_BYTES = 12

;; The ticks between the two inversions of the menu bar when <SysBeep> can't sound.
FLASH_TICKS = 8

;; The bytes of a region that is a rectangle: its length, a word, and the rectangle.
REGION_BYTES = 10

;; The usual place of an alert's box: its top line.
ALERT_TOP = 64

;; The left edge of an alert's box, in its usual place.
ALERT_LEFT = 32

;; The line after an alert's box, in its usual place.
ALERT_BOTTOM = 190

;; The column after an alert's box, in its usual place.
ALERT_RIGHT = 480

;; What the sad Macintosh shows for its test when a system error has no alerts' table: 15, before the error's number.
SAD_MAC_ERROR = 15

;; Is there to tell the debugger of a message on the stack, whose bytes the caller put there, but only takes the message
;; off the stack. Nothing in the ROM calls this.
;; In: 4(a7) = the message's number, a word, 6(a7) = how many bytes follow, a word, 8(a7) = the bytes
;; Out: a7 = after the message
;; Keeps: d0-d7, a1-a6
.proc TellDebugger
    movem.l d0-d7/a0-a7,[ErrorRegisters]
    bset #DebuggerFlag::SHOWING_BIT,[Debugger].w
    link a6,#0
    lea [8,a6],a0
    move.w [a0]+,d0
    move.w [a0]+,[MessageBytes]
    bsr FindDebugger

    ; <DebuggerFlag::SHOWING_BIT> is set by now, so that <FindDebugger>'s addition overflows, or has a negative result:
    ; the branch is always taken, and the debugger is never told.
    ble NoDebugger
    bset #15,d0 ; a message, not an error
    jsr [a1]
    bra Told
    NoDebugger:
    moveq #-8,d0
    Told:
    unlk a6
    movem.l [ErrorRegisters],d0-d7/a0-a7
    movea.l [a7]+,a0
    adda.w [MessageBytes],a7
    addq.l #4,a7
    bclr #DebuggerFlag::SHOWING_BIT,[Debugger].w
    jmp [a0]
.endproc

;; Finds the debugger, and which errors go to it.
;; Out: a1 = the debugger, d2 = as a1, d3 = twice <Debugger>'s high byte, negative = set to send it every error, zero =
;; set when that byte has nothing but <DebuggerFlag::SHOWING_BIT>
;; Keeps: d0, d1, d4-d7, a0, a2-a7
.proc FindDebugger
    move.l [Debugger].w,d2
    and.l [Lo3Bytes].w,d2
    movea.l d2,a1
    move.b [Debugger].w,d3
    add.b d3,d3
    rts
.endproc

;; Shows an exception as a system error: its number is by which of the calls at <Exceptions> came here.
;; In: (a7) = the address after the call, 4(a7) = what the 68000 pushed
.proc HandleException
    move #INTERRUPTS_OFF,sr

    ; An error while another is shown keeps the registers of the first.
    tst.b [Debugger].w
    bmi RegistersKept
    movem.l d0-d7/a0-a7,[ErrorRegisters]
    RegistersKept:
    lea [Exceptions,pc],a0
    move.l [a7]+,d0
    sub.l a0,d0
    lsr.w #1,d0

    ; On a 68000 a bus or an address error has four more words, before the others: what it did, the address and the
    ; instruction.
    tst.b [CPUFlag].w
    bne AccessKept
    cmpi.w #SystemError::ADDRESS_ERROR,d0
    bgt AccessKept
    move.l [a7]+,[ErrorAccess]
    move.l [a7]+,[ErrorAccess + 4]
    AccessKept:
    tst.b [Debugger].w
    bmi Nested
    move.w [a7]+,[ErrorStatus]
    move.l [a7]+,[ErrorProgramCounter]
    bra Show
    Nested:
    addq.l #6,a7
    Show:
    bra SysError::Show
.endproc

;; The handlers of the 68000's exceptions, two bytes each, for <HandleException> to tell the error's number from. The
;; first ten have a vector each, the eleventh has several, and the twelfth has none.
Exceptions:
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException
    bsr HandleException

    ; <UnexpectedInterrupt> is the thirteenth.
    bsr HandleException

;; The handler of the interrupts that the ROM doesn't expect, such as the programmer's switch's.
UnexpectedInterrupt:
    bsr HandleException

;; Shows a system error, or a line of the greeting: the SysError trap. The debugger gets the errors that <Debugger> says
;; and always <SystemError::UNEXPECTED_INTERRUPT>; if it doesn't deal with the error, or isn't asked, an alert shows it.
;; When that ends, the registers are as they were.
;; In: d0 = the error, such as <SystemError::GREETING>
.proc SysError
    movem.l d0-d7/a0-a7,[ErrorRegisters]
    move sr,[ErrorStatus]
    move.l [a7]+,[ErrorProgramCounter]

    ; A 68010's or a 68020's return from an exception takes another word.
    tst.b [CPUFlag].w
    beq Show
    clr.w -[a7]
    Show:
    tst.b [Debugger].w
    bmi StackKept
    move.l a7,[ErrorStackPointer]
    StackKept:
    bset #DebuggerFlag::SHOWING_BIT,[Debugger].w
    move.w d0,[DSErrCode].w
    bsr.w FindDebugger
    bpl OnlyInterrupts
    bne Call
    OnlyInterrupts:
    cmpi.w #SystemError::UNEXPECTED_INTERRUPT,d0
    bne ShowAlert
    moveq #0,d0
    bra Call
    ShowAlert:
    lea [ShowSystemAlert,pc],a1
    Call:
    .if SE_ROM
    move.l a1,d1
    beq ShowAlert
    .endif
    jsr [a1]
    tst.w d0
    bne ShowAlert
    bclr #DebuggerFlag::SHOWING_BIT,[Debugger].w
    movem.l [ErrorRegisters],d0-d7/a0-a7
    move.l [ErrorProgramCounter],-[a7]
    move.w [ErrorStatus],-[a7]
    rte
.endproc

;; Gives an alert's drawing port its regions without the Memory Manager: both are the rectangular region that
;; <OpenAlertClip>, which this goes on into, makes at <Scratch20>. Two pointers after the port are its handles.
;; In: a6 = the port, with room for the two pointers after it
;; Keeps: d1-d7, a2-a7
.proc MakeAlertRegions
    lea [DrawingPort::VISIBLE,a6],a1
    lea [PORT_BYTES,a6],a0
    move.l a0,[a1]+
    addq.w #4,a0
    move.l a0,[a1]+
    lea [Scratch20].w,a1
    move.l a1,[a0]
    subq.w #4,a0
    move.l a1,[a0]
.endproc

;; Sets the region of <MakeAlertRegions> to everything that can be drawn to.
;; Keeps: d1-d7, a2-a7
.proc OpenAlertClip
    lea [Scratch20].w,a1
    lea [WideOpenRegion,pc],a0
    moveq #REGION_BYTES,d0
    Trap BlockMove
    rts
.endproc

;; A region of a rectangle: its length and its rectangle, the largest there is.
WideOpenRegion:
    .dbyt REGION_BYTES
    .dbyt $8001, $8001, $7FFF, $7FFF

.if SE_ROM = 0
;; Beeps, or flashes the menu bar if the sound driver is playing or the volume is 0: the SysBeep trap.
;; In: 4(a7) = how long to beep, in ticks, a word
;; Out: a7 = after the word
;; Keeps: d0-d7, a1-a6
.proc SysBeep
    movem.l d0-d7/a1-a6,-[a7]
    tst.b [SoundPlaying].w
    bne Flash
    tst.b [SdVolume].w
    bne Sound
    Flash:
    tst.b [NoWindows].w
    bne Done
    clr.l -[a7]
    Trap FlashMenuBar
    suba.l a0,a0
    addq.w #FLASH_TICKS,a0
    Trap Delay
    Trap FlashMenuBar
    bra Done

    ; The time is above the 14 registers and the return address.
    Sound:
    move.w [14 * 4 + 4,a7],d3
    lea [Done,pc],a6
    bra.w SoundBell
    Done:
    movem.l [a7]+,d0-d7/a1-a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc
.endif

;; Has drawing reach only the alert's rectangle, <DSAlertRect>: puts it in <MakeAlertRegions>'s region, in the port's
;; coordinates.
;; In: a5 = where the address of QuickDraw's variable for the current port is
;; Keeps: d3-d7, a2-a7
.proc ClipToAlert
    lea [DSAlertRect].w,a0
    lea [Scratch20 + 2].w,a1
    moveq #8,d0
    Trap BlockMove
    move.l a1,-[a7]

    ; The rectangle's top bit is <DrawAlertBox>'s.
    bclr #7,[a1]

    ; Moves the rectangle by the top left of the port's bits, down and across as one long.
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [PORT_BOUNDS,a0],-[a7]
    Trap OffsetRect
    rts
.endproc

;; Shows a system error's alert in a drawing port of its own on the stack, and waits for a button if it has any. The
;; error is <DSErrCode>. An error below 0 adds a line to the alert that is there. Without the alerts' table, as before
;; the startup has read the System file, this shows the sad Macintosh instead.
;;
;; A button's routine starts with this routine's frame on the stack: <ALERT_FRAME_BYTES> above A7 is what <CurMap> was,
;; and after it the return address.
;; Out: d0 = 0
.proc ShowSystemAlert
    move #INTERRUPTS_ON,sr

    ; The System file's resources are current while the alert shows.
    move.w [CurMap].w,-[a7]
    move.w [SysMap].w,[CurMap].w
    lea [-4,a7],a5
    suba.w #ALERT_FRAME_BYTES,a7
    movea.l a7,a6
    pea [-4,a5]
    move.b [NoQuickDraw].w,d3
    Trap InitGraf
    move.b d3,[NoQuickDraw].w
    .if SE_ROM
    bsr MakeAlertRegions
    .else
    bsr.w MakeAlertRegions
    .endif
    move.l a6,-[a7]
    Trap InitPort
    move.w [DSErrCode].w,-[a7]
    move.l [DSAlertTab].w,d7
    bne HasTable

    ; No table: the sad Macintosh, with the test $F and the error's number.
    .if SE_ROM
    moveq #0,d6
    move.w [a7]+,d6
    clr.w d7
    move.w #SAD_MAC_ERROR,d7
    jmp [ShowFailure].l
    .else
    move.w [a7]+,d1
    movea.w #SAD_MAC_ERROR,a4
    suba.l a3,a3
    bra.w ShowFailure
    .endif
    HasTable:
    move.w [a7],d0
    bmi BoxDrawn
    cmpi.w #SystemError::UNEXPECTED_INTERRUPT,d0
    beq.w ScreenDebugger
    bsr.w DrawAlertBox

    ; Finds the error's alert, or the table's first entry, which is after a word and its own number and length.
    BoxDrawn:
    bsr ClipToAlert
    move.w [a7]+,d0
    bsr FindAlertEntry
    bne Found
    movea.l d7,a0
    addq.l #6,a0

    ; An alert is five words: the numbers of its two texts, its icon, its routine and its buttons, or 0 for none.
    Found:
    movea.l a0,a3
    bsr DrawAlertText
    bsr DrawAlertText
    move.w [a3]+,d0
    beq IconDone
    bsr FindAlertEntry
    beq IconDone

    ; An icon's entry is its rectangle and its image. The image's address on the stack makes its handle.
    pea [8,a0]
    move.l a0,-[a7]
    pea [4,a7]
    Trap PlotIcon
    addq.w #4,a7
    IconDone:
    move.w [a3]+,d0
    beq RoutineDone
    bsr FindAlertEntry
    beq RoutineDone
    jsr [a0]
    RoutineDone:
    move.w [a3]+,d0
    beq Finish

    ; The buttons one number up are for a program that has a routine to resume with.
    tst.l [ResumeProc].w
    beq CountButtons
    addq.w #1,d0
    CountButtons:
    bsr.w WaitForButton
    bne RunButton
    Finish:
    bsr.w OpenAlertClip
    adda.w #ALERT_FRAME_BYTES,a7
    move.w [a7]+,[CurMap].w
    moveq #0,d0
    rts

    ; Goes to the button's routine, with this frame still on the stack.
    RunButton:
    move.l a0,-[a7]
    bsr.w OpenAlertClip
    rts
.endproc

;; Finds an entry of the alerts' table by its number.
;; In: d0 = the number, a word, d7 = the table, <DSAlertTab>
;; Out: a0 = the entry's bytes, or 0, d0 = not 0 when it is there, zero = clear when it is there
;; Keeps: d2-d7, a1-a7
.proc FindAlertEntry
    movea.l d7,a0
    move.w [a0]+,d1
    bra Count
    Next:
    cmp.w [a0]+,d0
    beq Found
    adda.w [a0]+,a0
    Count:
    dbf d1,Next
    moveq #0,d0
    suba.l a0,a0
    rts
    Found:
    moveq #-1,d0
    addq.w #2,a0
    rts
.endproc

;; Draws one of an alert's texts: where its first line starts, down and across, and then its characters, with a slash
;; between lines and a 0 at the end.
;; In: a3 = the text's number, a word, or 0 for none, d7 = the alerts' table
;; Out: a3 = after the word
;; Keeps: d4-d7, a4-a7
.proc DrawAlertText
    move.w [a3]+,d0
    beq Done
    bsr FindAlertEntry
    beq Done
    move.l [a0]+,d3
    movea.l a0,a2

    ; Looks for the line's end, and keeps what ended it.
    NextCharacter:
    move.b [a0]+,d0
    beq LineEnd
    cmpi.b #'/',d0
    bne NextCharacter
    LineEnd:
    move.b d0,-[a7]

    ; Draws the line, without the character that ended it.
    move.l a2,-[a7]
    clr.w -[a7]
    move.l a0,d0
    sub.l a2,d0
    subq.w #1,d0
    movea.l a0,a2
    move.w d0,-[a7]
    move.l d3,-[a7]
    Trap MoveTo
    Trap DrawText
    addi.l #ALERT_LINE_HEIGHT << 16,d3
    movea.l a2,a0
    move.b [a7]+,d0
    bne NextCharacter
    Done:
    rts
.endproc

;; Draws the box of a system error's alert, or goes to <AlertHook>'s routine instead, once. While <DSAlertRect>'s top
;; bit is set, the box is in its usual place, and the port keeps the screen's coordinates; when a caller has set another
;; rectangle, the port starts at its corner.
.proc DrawAlertBox
    move.l [AlertHook].w,d0
    ble NoHook
    move.l d0,-[a7]
    bset #7,[AlertHook].w
    rts
    NoHook:
    lea [DSAlertRect].w,a0
    btst #7,[DSAlertRect].w
    beq Moved
    UsualPlace:
    move.l #ALERT_TOP << 16 | ALERT_LEFT,[a0]+
    move.l #ALERT_BOTTOM << 16 | ALERT_RIGHT,[a0]
    subq.l #4,a0
    bsr DrawDoubleFrame
    bset #7,[DSAlertRect].w
    rts
    Moved:
    bsr DrawDoubleFrame
    move.l [DSAlertRect].w,-[a7]
    Trap MovePortTo
    rts
.endproc

;; Clears a rectangle and draws a dialog's frame in it: a thin line, and a thick one inside it.
;; In: a0 = the rectangle, whose coordinates are as before afterwards
;; Keeps: d3-d7, a2-a7
.proc DrawDoubleFrame
    ; The rectangle for each of the five calls.
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.l a0,-[a7]
    Trap EraseRect
    Trap FrameRect
    move.l #2 << 16 | 2,-[a7]
    Trap PenSize
    move.l #3 << 16 | 3,-[a7]
    Trap InsetRect
    Trap FrameRect
    move.l #$FFFDFFFD,-[a7]
    Trap InsetRect
    Trap PenNormal
    Done:
    rts
.endproc

;; Draws an alert's buttons and waits for a click on one. Their entry in the alerts' table is a word with how many there
;; are, and for each the number of its text, its rectangle and the number of its routine.
;; In: d0 = the buttons' number, a word, d7 = the alerts' table, a5 = where the address of QuickDraw's variable for the
;; current port is
;; Out: a0 = the routine of the button that was clicked, or 0, zero = set when the entry or the routine isn't there
;; Keeps: d4-d7, a4-a7
.proc WaitForButton
    bsr.w FindAlertEntry
    beq DrawDoubleFrame::Done
    movea.l a0,a2
    move.w [a0]+,d3
    movea.l a0,a3

    ; The text goes 4 pixels in, on a line 14 down.
    NextButton:
    move.l [2,a3],-[a7]
    addi.l #ALERT_LINE_HEIGHT << 16 | 4,[a7]
    Trap MoveTo
    move.w [a3],d0
    bsr.w FindAlertEntry

    ; The length that the entry has before its text is a word; its low byte makes it a Pascal string.
    subq.w #1,a0
    move.l a0,-[a7]
    Trap DrawString
    pea [2,a3]
    move.l #16 << 16 | 16,-[a7]
    Trap FrameRoundRect
    adda.w #BUTTON_BYTES,a3
    subq.w #1,d3
    bne NextButton

    ; An arrow for the cursor, which follows the mouse. The vertical blanking's tasks go on even if the error was in
    ; one.
    movea.l [a5],a0
    pea [-QUICKDRAW_ARROW,a0]
    Trap SetCursor
    Trap ShowCursor
    move #INTERRUPTS_ON,sr
    st [CursorFollows].w
    clr.b [VBLQueue].w
    WaitDown:
    .if SE_ROM
    tst.b [MouseButton].w
    .else
    btst #PortB::MOUSE_BUTTON_BIT,[ViaBase + Via::BUFFER_B]
    .endif
    bne WaitDown

    ; Which button the mouse is on.
    movea.l a2,a3
    move.w [a3]+,d3
    addq.w #2,a3
    TryButton:
    bsr IsMouseOnButton
    bne Track
    adda.w #BUTTON_BYTES,a3
    subq.w #1,d3
    bne TryButton
    bra WaitDown

    ; Inverts the button while the mouse is on it, until the mouse's button is up.
    Track:
    bsr InvertButton
    moveq #1,d3
    NextTrack:
    bsr IsMouseOnButton
    cmp.b d0,d3
    beq NoChange
    eori.w #1,d3
    bsr InvertButton
    NoChange:
    .if SE_ROM
    tst.b [MouseButton].w
    .else
    btst #PortB::MOUSE_BUTTON_BIT,[ViaBase + Via::BUFFER_B]
    .endif
    beq NextTrack
    tst.b d3
    beq WaitDown
    move.w [8,a3],d0
    bsr.w FindAlertEntry
    rts
.endproc

;; Tells whether the mouse is on an alert's button.
;; In: a3 = the button's rectangle
;; Out: d0 = 1 when it is, a byte, zero = clear when it is
;; Keeps: d3-d7, a2-a7
.proc IsMouseOnButton
    subq.w #2,a7
    move.l [MousePosition].w,-[a7]
    move.l a3,-[a7]
    Trap PtInRect
    move.b [a7]+,d0
    rts
.endproc

;; Inverts an alert's button.
;; In: a3 = the button's rectangle
;; Keeps: d3-d7, a2-a7
.proc InvertButton
    move.l a3,-[a7]
    move.l #16 << 16 | 16,-[a7]
    Trap InverRoundRect
    rts
.endproc
