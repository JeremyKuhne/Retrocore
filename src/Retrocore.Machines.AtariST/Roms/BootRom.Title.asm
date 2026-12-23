; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE TITLE PICTURE
;;
;; The picture that asks for a disk, the loop that waits for the OK box to be clicked, what is done at each vertical
;; blanking, and the sounds. The picture is drawn on two screens in turn: one is shown while the other is drawn on, and
;; at a vertical blanking they change places. BootRom.asm describes the program as a whole.

;; Sets everything up for the picture and draws its background. Then it tries to start from a disk, says what to do, and
;; waits for the OK box or Return to try again, without end.
.proc ShowTitle
    bsr.w StopSound
    move.b [Resolution & BUS_LINES],d0
    and.w #RESOLUTION_BITS,d0
    cmp.b #HIGH_RESOLUTION,d0
    beq Monochrome

    ; A color monitor: the low resolution, with the small font.
    move.w #SMALL_FONT_BYTES,[FontLineBytes]
    move.w #SMALL_FONT_LINES,[FontLines]
    move.l #SmallFont,[Font]
    move.l #ColorPictures,[Pictures]
    move.w #160,d0
    move.w #100,d1
    move.w #4,d2
    move.w #LOW_LINE_BYTES,d3
    move.b #LOW_RESOLUTION,[Resolution & BUS_LINES]
    move.w #320 - 1,d4
    move.w #200 - 1,d5
    move.w #16,d6
    lea [ColorBoxes],a0
    bra HasScreen

    ; A monochrome monitor, with the tall font. Color 0 is white and color 1 black.
    Monochrome:
    move.w #TALL_FONT_BYTES,[FontLineBytes]
    move.w #TALL_FONT_LINES,[FontLines]
    move.l #TallFont,[Font]
    move.l #MonochromePictures,[Pictures]
    move.w #1,[Palette & BUS_LINES]
    move.w #320,d0
    move.w #200,d1
    move.w #1,d2
    move.w #HIGH_LINE_BYTES,d3
    move.w #640 - 1,d4
    move.w #400 - 1,d5
    move.w #2,d6
    lea [MonochromeBoxes],a0

    ; The mouse is in the middle of the screen.
    HasScreen:
    move.w d0,[MouseColumn]
    move.w d1,[MouseLine]
    move.w d2,[Planes]
    move.w d3,[LineBytes]
    move.w d4,[LastColumn]
    move.w d5,[LastLine]
    move.w d6,[Colors]
    lea [Boxes],a1
    move.w #8 - 1,d7
    NextBox:
    move.w [a0]+,[a1]+
    dbf d7,NextBox
    bsr.w MovePointer

    ; The two screens, of which the first is shown.
    move.l #FirstScreen,[_v_bas_ad]
    move.l #SecondScreen,[HiddenScreen]
    move.l #FirstScreen,[DrawnScreen]
    move.b #FirstScreen >> 16,[ScreenHigh & BUS_LINES]
    move.b #(FirstScreen >> 8) & $FF,[ScreenMiddle & BUS_LINES]

    ; The pointer is hidden until the picture is there.
    clr.b [PointerBusy]
    clr.w [FlipRequest]
    move.w #1,[PointerHidden]
    clr.w [PointerOver]
    bsr.w StartKeyboard
    bsr.w StartPointer

    ; The shapes that the pictures need, and then the background.
    lea [MaskShapes],a0
    bsr.w DrawPicture
    move.w [Planes],d0
    cmp.w #1,d0
    beq ColorsSet
    bsr.w SetColors
    ColorsSet:
    move.l [HiddenScreen],[DrawnScreen]
    movea.l [Pictures],a0
    movea.l [Picture::BACKGROUND,a0],a0
    bsr.w DrawPicture
    bsr.w RequestFlip
    bsr.w ShowPointer
    bra.w Start

    ; The loop: Return, or a button?
    Loop:
    tst.w [ReturnPressed]
    bne.w TryDisk
    move.b [MouseButtons],d7
    move.b d7,d0
    and.w #BUTTONS,d7
    beq Loop

    ; A button outside the message's box only clicks.
    btst #IN_OUTER_BOX_BIT,[PointerOver]
    bne InMessage
    and.w #BUTTONS_CHANGED,d0
    beq InMessage
    andi.b #$FF - BUTTONS_CHANGED,[MouseButtons]
    move.l #ErrorSound,[SoundPlace]
    bra Loop

    ; A button in the OK box shows it pressed.
    InMessage:
    btst #IN_INNER_BOX_BIT,[PointerOver]
    beq Loop
    move.w d7,-[a7]
    move.l [_v_bas_ad],[DrawnScreen]
    bsr.w HidePointer
    movea.l [Pictures],a0
    movea.l [Picture::OK_DOWN,a0],a0
    bsr.w DrawPicture
    bsr.w ShowPointer
    move.w [a7]+,d7

    ; If the pointer leaves the box with the button down, nothing is chosen.
    WhilePressed:
    btst #IN_INNER_BOX_BIT,[PointerOver]
    bne InBox
    move.l [_v_bas_ad],[DrawnScreen]
    bsr.w HidePointer
    movea.l [Pictures],a0
    movea.l [Picture::OK_UP,a0],a0
    bsr.w DrawPicture
    bsr.w ShowPointer
    bra.w Loop
    InBox:
    move.b [MouseButtons],d0
    and.w d7,d0
    bne WhilePressed
    move.l [_v_bas_ad],[DrawnScreen]
    bsr.w HidePointer
    movea.l [Pictures],a0
    movea.l [Picture::OK_UP,a0],a0
    bsr.w DrawPicture
    bsr.w ShowPointer

    ; The background alone, while the disk is tried.
    TryDisk:
    move.l [HiddenScreen],[DrawnScreen]
    movea.l [Pictures],a0
    movea.l [Picture::BACKGROUND,a0],a0
    bsr.w DrawPicture
    bsr.w ShowDrawnScreen

    ; The pointer is a bee as long as it takes.
    Start:
    move.l #BeeShape,[PointerShape]
    bsr.w SetPointerShape
    bsr.w StartFromDisk

    ; It has failed, or the boot sector's program has come back: what is to be done?
    move.w #Picture::CONNECT_DRIVE,d6
    cmp.w #BOOT_NO_DRIVE,d0
    beq HasMessage
    move.w #Picture::INSERT_DISK,d6
    HasMessage:
    move.w [Planes],d0
    cmp.w #1,d0
    beq TwoScreens

    ; In color, the message is drawn on the screen that is shown.
    move.l [_v_bas_ad],[DrawnScreen]
    bsr.w HidePointer
    movea.l [Pictures],a0
    movea.l [0,a0,d6.w],a0
    bsr.w DrawPicture
    bra MessageShown

    ; In monochrome, the background and the message are drawn on the other screen.
    TwoScreens:
    move.w d6,-[a7]
    move.l [HiddenScreen],[DrawnScreen]
    movea.l [Pictures],a0
    movea.l [Picture::BACKGROUND,a0],a0
    bsr.w DrawPicture
    move.w [a7]+,d6
    movea.l [Pictures],a0
    movea.l [0,a0,d6.w],a0
    bsr.w DrawPicture
    bsr.w HidePointer
    bsr.w RequestFlip

    ; The arrow again, and a bell.
    MessageShown:
    move.l #ArrowShape,[PointerShape]
    bsr.w SetPointerShape
    bsr.w ShowPointer
    move.l #BellSound,[SoundPlace]
    bra.w Loop
.endproc

;; <Boxes> for the monochrome picture.
MonochromeBoxes:
    .dbyt 120, 520, 95, 327 ; the message
    .dbyt 351, 388, 282, 302 ; the OK box, inside

;; <Boxes> for the color picture.
ColorBoxes:
    .dbyt 10, 310, 52, 164 ; the message
    .dbyt 189, 217, 140, 150 ; the OK box, inside

;; The monochrome pictures, in <Picture>'s order.
MonochromePictures:
    Long MonochromeOkDown
    Long MonochromeOkUp
    Long MonochromeBackground
    Long MonochromeConnect
    Long MonochromeInsert

;; The color pictures, in <Picture>'s order.
ColorPictures:
    Long ColorOkDown
    Long ColorOkUp
    Long ColorBackground
    Long ColorConnect
    Long ColorInsert

;; The picture's part of the vertical blanking interrupt: the screens, the pointer, the colors and the sound.
.proc DoPictureWork
    movem.l d0-d7/a0-a6,-[a7]
    bsr FlipScreens
    bsr.w MovePointerNow
    move.w [Planes],d0
    cmp.w #1,d0
    beq IsMonochrome
    bsr.w CycleColors
    IsMonochrome:
    bsr PlaySound
    movem.l [a7]+,d0-d7/a0-a6
    rts
.endproc

;; Has the two screens change places, if <FlipRequest> says so. The Shifter takes the address at its next picture.
;; Keeps: D1-D7, A0-A6
.proc FlipScreens
    bclr #FLIP_BIT,[FlipRequest]
    beq Done
    move.l [HiddenScreen],d0
    move.l [_v_bas_ad],[HiddenScreen]
    move.l d0,[_v_bas_ad]
    lsr.w #8,d0
    move.b d0,[ScreenMiddle & BUS_LINES]
    swap d0
    move.b d0,[ScreenHigh & BUS_LINES]
    Done:
    rts
.endproc

;; Shows the screen that was drawn on, with the pointer.
.proc ShowDrawnScreen
    bsr.w HidePointer
    bsr RequestFlip
    bsr.w ShowPointer
    rts
.endproc

;; Has the screens change places, and waits until they have.
.proc RequestFlip
    bset #FLIP_BIT,[FlipRequest]
    Wait:
    btst #FLIP_BIT,[FlipRequest]
    bne Wait
    rts
.endproc

;; Ends the sound list that plays, without silencing the sound chip.
.proc StopSound
    move.l #0,[SoundPlace]
    move.b #0,[SoundDelay]
    move.b #0,[SoundValue]
    rts
.endproc

;; Goes on with a sound list, at each vertical blanking: it sets registers up to the next wait. A list has pairs of a
;; register and a value, and the commands from <SOUND_SET> on. This is what the XBIOS call `Dosound` does in TOS.
.proc PlaySound
    movem.l d0/a0,-[a7]
    move.l [SoundPlace],d0
    beq.w Done

    ; Is there a wait?
    movea.l d0,a0
    move.b [SoundDelay],d0
    beq NextCommand
    subq.b #1,d0
    move.b d0,[SoundDelay]
    bra.w Done
    NextCommand:
    move.b [a0]+,d0
    bmi IsCommand

    ; A register and its value.
    move.b d0,[SoundSelect & BUS_LINES]
    cmpi.b #MIXER,d0
    bne WriteValue
    move.b [a0]+,d0
    ori.b #PORTS_ARE_OUTPUTS,d0
    move.b d0,[SoundWrite & BUS_LINES]
    bra NextCommand
    WriteValue:
    move.b [a0]+,[SoundWrite & BUS_LINES]
    bra NextCommand

    ; A command.
    IsCommand:
    addq.b #1,d0
    bpl IsWait
    cmpi.b #SOUND_SET + 1,d0
    bne NotSet
    move.b [a0]+,[SoundValue]
    bra NextCommand

    ; A sweep: this step's value is written, and the command stays the next until the last value has come.
    NotSet:
    cmpi.b #SOUND_SWEEP + 1,d0
    bne IsWait
    move.b [a0]+,[SoundSelect & BUS_LINES]
    move.b [a0]+,d0
    add.b d0,[SoundValue]
    move.b [a0]+,d0
    move.b [SoundValue],[SoundWrite & BUS_LINES]
    cmp.b [SoundValue],d0
    beq Suspend
    subq.w #SWEEP_BYTES,a0
    bra Suspend

    ; A wait, or the end.
    IsWait:
    move.b [a0]+,[SoundDelay]
    bne Suspend
    movea.w #0,a0
    Suspend:
    move.l a0,[SoundPlace]
    Done:
    movem.l [a7]+,d0/a0
    rts
.endproc

;; The sound with a message: a tone on voice A that fades away.
BellSound:
    .byte 0, $22
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .byte MIXER, $FE
    .byte 8, $10
    .byte 9, $00
    .byte 10, $00
    .byte 11, $00
    .byte 12, $20
    .byte 13, $09
    .byte SOUND_WAIT, 0

;; The sound for a click outside the message: <BellSound>, but shorter.
ErrorSound:
    .byte 0, $22
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .byte MIXER, $FE
    .byte 8, $10
    .byte 9, $00
    .byte 10, $00
    .byte 11, $00
    .byte 12, $06
    .byte 13, $09
    .byte SOUND_WAIT, 0
