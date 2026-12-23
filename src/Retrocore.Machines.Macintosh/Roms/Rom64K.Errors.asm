; retrocore: style=strict
;; Macintosh 64K ROM: system errors ($400904-$400B1F)
;;
;; What happens when a program calls <SysError>, or the 68000 takes an exception (<KeepRegisters>): the registers are
;; kept, and an alert, "Sorry, a system error occurred", says so. The alerts are in a table, the resource 'DSAT' 0 of
;; the System file, which <DSAlertTab> points to: a word with how many entries it has, and for each entry its number,
;; its length and its bytes, which are an alert, a text, an icon, the buttons or a routine (<DrawAlertText>,
;; <WaitForButton>, <FindAlertEntry>). The first entry is the alert for the errors that have none.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the errors and the variables. The table's layout is from the code
;; here.

; What <SysError> has on the stack while an alert is on the screen.

;; The bytes of a drawing port.
;; Also: portRec (INSIDEMAC3)
PORT_BYTES = 108

;; The bytes for the drawing port, two pointers for its regions' handles, and QuickDraw's variables.
ALERT_FRAME_BYTES = $015A

;; How far QuickDraw's arrow cursor is below its variable for the current port.
QUICKDRAW_ARROW = 108

;; How far down the next line of an alert's text or of a button's is.
ALERT_LINE_HEIGHT = 14

;; The bytes of a button in the alerts' table: its text, its rectangle and its routine.
BUTTON_BYTES = 12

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

;; Gives an alert's drawing port its regions without the Memory Manager: both are <WideOpenRegion>. Two pointers after
;; the port are its handles.
;; In: a6 = the port, with room for the two pointers after it
;; Keeps: d0-d7, a2-a7
.proc MakeAlertRegions
    lea [DrawingPort::VISIBLE,a6],a1
    lea [PORT_BYTES,a6],a0
    move.l a0,[a1]+
    addq.w #4,a0
    move.l a0,[a1]+
    lea [WideOpenRegion,pc],a1
    move.l a1,[a0]
    subq.w #4,a0
    move.l a1,[a0]
    rts
.endproc

;; A region of a rectangle: its length and its rectangle, almost the largest there is.
WideOpenRegion:
    .dbyt REGION_BYTES
    .dbyt $8AD0, $8AD0, $7530, $7530

;; Beeps: the SysBeep trap.
;; In: 4(a7) = how long to beep, in ticks, less 1, a word
;; Out: a7 = after the word
;; Keeps: d0-d7, a1-a6
.proc SysBeep
    movem.l d0-d7/a1-a6,-[a7]

    ; The time is above the 14 registers and the return address.
    move.w [14 * 4 + 4,a7],d3
    suba.l a3,a3
    lea [Done,pc],a6
    bra.w SoundBell
    Done:
    movem.l [a7]+,d0-d7/a1-a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Shows a system error, or a line of the greeting: the SysError trap. An alert shows it, in a drawing port of its own
;; on the stack, and waits for a button if it has any. The error goes in <DSErrCode>. An error below 0 adds a line to
;; the alert that is there. Without the alerts' table, as before the startup has read the System file, this shows the
;; sad Macintosh instead. When the alert has no buttons, the registers are as they were when it ends.
;;
;; A button's routine starts with this routine's frame on the stack: <ALERT_FRAME_BYTES> above A7 are D0 to D7 and A0 to
;; A6, and after them the return address.
;; In: d0 = the error, such as <SystemError::GREETING>
.proc SysError
    movem.l d0-d7/a0-a7,[ErrorRegisters]

    ; After an exception but the interrupts' this is the status register and half of the program counter, or part of
    ; what a bus or an address error adds.
    RegistersKept:
    move.l [a7],[ErrorProgramCounter]
    movem.l d0-d7/a0-a6,-[a7]
    move.w d0,[DSErrCode].w
    tst.l [DSAlertTab].w

    ; No table: the sad Macintosh, with the test $F and the error's number.
    beq NoTable
    lea [-4,a7],a5
    suba.w #ALERT_FRAME_BYTES,a7
    movea.l a7,a6
    move.w d0,-[a7]
    pea [-4,a5]
    Trap InitGraf
    bsr MakeAlertRegions
    move.l a6,-[a7]
    Trap InitPort
    tst.w [a7]
    bmi BoxDrawn
    bsr.w DrawAlertBox

    ; Finds the error's alert, or the table's first entry, which is after a word and its own number and length.
    BoxDrawn:
    move.w [a7]+,d0
    bsr FindAlertEntry
    bne Found
    movea.l [DSAlertTab].w,a0
    addq.w #6,a0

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
    adda.w #ALERT_FRAME_BYTES,a7
    movem.l [a7]+,d0-d7/a0-a6
    rts

    ; Goes to the button's routine, with this frame still on the stack.
    RunButton:
    jmp [a0]
    NoTable:
    move.w d0,d1
    movea.w #SAD_MAC_ERROR,a4
    suba.l a3,a3
    bra.w ShowFailure
.endproc

;; Finds an entry of the alerts' table by its number.
;; In: d0 = the number, a word
;; Out: a0 = the entry's bytes, or 0, d0 = not 0 when it is there, zero = clear when it is there
;; Keeps: d2-d7, a1-a7
.proc FindAlertEntry
    movea.l [DSAlertTab].w,a0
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
;; In: a3 = the text's number, a word, or 0 for none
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

;; Draws the box of a system error's alert: a thin line around it, and a thick one outside, below and to
;; the right, as its shadow.
;; Keeps: d3-d7, a3-a7
.proc DrawAlertBox
    lea [AlertBox,pc],a2
    move.l a2,-[a7]
    Trap EraseRect
    move.l a2,-[a7]
    Trap FrameRect
    move.l #3 << 16 | 3,-[a7]
    Trap PenSize

    ; The bottom line and then the right one, both from 3 pixels in.
    move.w [Rectangle::LEFT,a2],-[a7]
    addq.w #3,[a7]
    move.w [Rectangle::BOTTOM,a2],-[a7]
    Trap MoveTo
    move.w [Rectangle::RIGHT,a2],-[a7]
    move.w [a7],-[a7]
    move.w [Rectangle::BOTTOM,a2],-[a7]
    Trap LineTo
    move.w [a2],-[a7]
    addq.w #3,[a7]
    Trap LineTo
    Trap PenNormal
    Done:
    rts
.endproc

;; The rectangle of an alert's box.
AlertBox:
    .dbyt ALERT_TOP, ALERT_LEFT, ALERT_BOTTOM, ALERT_RIGHT

;; Draws an alert's buttons and waits for a click on one. Their entry in the alerts' table is a word with how many there
;; are, and for each the number of its text, its rectangle and the number of its routine.
;; In: d0 = the buttons' number, a word, a5 = where the address of QuickDraw's variable for the current port is
;; Out: a0 = the routine of the button that was clicked, or 0, zero = set when the entry or the routine isn't there
;; Keeps: d4-d7, a4-a7
.proc WaitForButton
    bsr.w FindAlertEntry
    beq DrawAlertBox::Done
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
    btst #PortB::MOUSE_BUTTON_BIT,[ViaBase + Via::BUFFER_B]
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
    btst #PortB::MOUSE_BUTTON_BIT,[ViaBase + Via::BUFFER_B]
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
