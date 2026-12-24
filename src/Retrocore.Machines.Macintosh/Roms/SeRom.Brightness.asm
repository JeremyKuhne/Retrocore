; retrocore: style=strict
;; Macintosh Classic ROM: the driver of the screen's brightness ($43E03C-$43E1BD)
;;
;; The Macintosh Classic has no knob for its brightness: the control panel Brightness sets it, with this driver,
;; `.Screen`. The brightness goes by the bytes of memory that set the speed of an old disk drive in the Macintosh Plus
;; and SE: each other byte from $3FFD01 on. The hardware makes a pulse for each of them, and the screen is as bright as
;; the pulses are long.

;; What `.Screen` keeps, as offsets from its address, which is at <DeviceEntry::STORAGE>.
.enum BrightnessVariable
    ;; The brightness, a word: 0 to 255.
    BRIGHTNESS = 0
    ;; What is called before each status call and before each control call: six bytes each, with an RTS, for a program
    ;; to put a jump there.
    BEFORE_STATUS = 2
    BEFORE_CONTROL = 8
    ;; How many bytes this has.
    SIZE = 14
.endenum

;; The status calls of `.Screen`: 'S' and a number.
.enum BrightnessStatus
    ;; Gives the brightness, a word.
    BRIGHTNESS = $5301
    ;; Gives a word, 255 if <SePortA::DRIVE_SELECT_BIT> is 0, or else 0. What the
    ;; line does in the Macintosh Classic isn't known.
    LINE = $5302
.endenum

;; The control calls of `.Screen`: 'C' and a number.
.enum BrightnessControl
    ;; Sets the brightness, a word.
    SET = $4301
    ;; Writes the brightness to the clock chip, for the next start.
    KEEP = $4302
    ;; Sets <SePortA::DRIVE_SELECT_BIT>, and clears it.
    LINE_ON = $4303
    LINE_OFF = $4304
.endenum

;; Where the brightness is in the clock chip's memory: one byte from $80 on.
BRIGHTNESS_PLACE = 1 << 16 | $80

;; The least brightness in the clock chip that the driver takes, and the one that it starts with otherwise.
LEAST_KEPT_BRIGHTNESS = $7A
USUAL_BRIGHTNESS = $A6

;; The bytes in memory that make the brightness: the first one, and how many there are, two bytes apart. It is always
;; at the end of the first 4 MB, whose addresses show the end of a smaller memory too.
BrightnessBytes = $3FFD01
BRIGHTNESS_BYTES = 370

;; How many levels there are.
BRIGHTNESS_LEVELS = 44

;; What `.Screen` takes: status calls and control calls.
SCREEN_TAKES = RomDriver::CONTROLS | RomDriver::ANSWERS

;; An entry in <BrightnessStatusCalls> or <BrightnessControlCalls>. The search goes on after an entry before it uses it.
;; Parameters:
;;   call = the call's number
;;   routine = its routine
.macro BrightnessCall call, routine
    .dbyt routine - * - 4, call
.endmacro

;; The driver `.Screen`, a <DriverHeader>.
ScreenDriver:
    DriverStart ScreenDriver, SCREEN_TAKES, OpenScreen, PrimeScreen, ControlScreen, ScreenStatus, CloseScreen

;; The name in its header.
ScreenDriverName:
    .byte 7, ".Screen"

;; The status calls, <BrightnessStatus>, and the error for others.
BrightnessStatusCalls:
    BrightnessCall BrightnessStatus::BRIGHTNESS, GiveBrightness
    BrightnessCall BrightnessStatus::LINE, GiveScreenLine
    Long ERROR_STATUS & $FFFFFFFF

;; The control calls, <BrightnessControl>, and the error for others.
BrightnessControlCalls:
    BrightnessCall BrightnessControl::SET, SetBrightness
    BrightnessCall BrightnessControl::KEEP, KeepBrightness
    BrightnessCall BrightnessControl::LINE_ON, SetScreenLine
    BrightnessCall BrightnessControl::LINE_OFF, ClearScreenLine
    Long ERROR_CONTROL & $FFFFFFFF

;; Opens `.Screen`: makes its variables, and sets the brightness that the clock chip has.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d2, a0, a2-a3 = changed
.proc OpenScreen
    moveq #BrightnessVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[DeviceEntry::STORAGE,a1]
    move.w [Return,pc],[BrightnessVariable::BEFORE_STATUS,a0]
    move.w [Return,pc],[BrightnessVariable::BEFORE_CONTROL,a0]

    ; Only the byte that comes counts.
    clr.w -[a7]
    movea.l a7,a0
    move.l #BRIGHTNESS_PLACE,d0
    move.l a1,-[a7]
    Trap ReadMoreSettings
    movea.l [a7]+,a1
    addq.l #2,a7
    moveq #0,d0
    move.b [a0],d0
    cmpi.b #LEAST_KEPT_BRIGHTNESS - 1,d0
    bhi Known
    move.w #USUAL_BRIGHTNESS,d0
    Known:
    movea.l [DeviceEntry::STORAGE,a1],a2
    bsr.w SetBrightness::Set
    moveq #0,d0
    Return:
    rts
.endproc

;; Refuses to close `.Screen`.
;; Out: d0 = <ERROR_CLOSE>
;; Keeps: d1-d7, a0-a7
.proc CloseScreen
    moveq #ERROR_CLOSE,d0
    rts
.endproc

;; Refuses calls that read or write. No one should come here, as the header doesn't take them.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = <ERROR_READ> or <ERROR_WRITE>
.proc PrimeScreen
    moveq #ERROR_READ,d0
    cmpi.b #Traps::Write & $FF,[IoParam::TRAP + 1,a0]
    bne EndCall
    moveq #ERROR_WRITE,d0
    EndCall:
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The routine for status calls: finds the call in <BrightnessStatusCalls>.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_STATUS>, d1, a2-a3 = changed
.proc ScreenStatus
    lea [BrightnessStatusCalls,pc],a3
    move.w [IoParam::CONTROL_CODE,a0],d1
    NextCall:
    move.l [a3]+,d0
    bmi EndCall
    cmp.w d0,d1
    bne NextCall
    swap d0
    movea.l [DeviceEntry::STORAGE,a1],a2
    jsr [BrightnessVariable::BEFORE_STATUS,a2]
    jsr [0,a3,d0.w]
    moveq #0,d0
    EndCall:
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The status call <BrightnessStatus::BRIGHTNESS>.
;; In: a0 = the request, an <IoParam>, a2 = <BrightnessVariable>
;; Keeps: d0-d7, a0-a7
.proc GiveBrightness
    move.w [a2],[IoParam::CONTROL_PARAMETERS,a0]
    rts
.endproc

;; The status call <BrightnessStatus::LINE>.
;; In: a0 = the request, an <IoParam>
;; Out: a3 = the VIA
;; Keeps: d0-d7, a0-a2, a4-a7
.proc GiveScreenLine
    clr.w [IoParam::CONTROL_PARAMETERS,a0]
    movea.l [ViaAddress].w,a3
    btst #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a3]
    seq [IoParam::CONTROL_PARAMETERS + 1,a0]
    rts
.endproc

;; The routine for control calls: finds the call in <BrightnessControlCalls>.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_CONTROL>, d1, a2-a3 = changed
.proc ControlScreen
    lea [BrightnessControlCalls,pc],a3
    move.w [IoParam::CONTROL_CODE,a0],d1
    NextCall:
    move.l [a3]+,d0
    bmi EndCall
    cmp.w d0,d1
    bne NextCall
    swap d0
    movea.l [DeviceEntry::STORAGE,a1],a2
    jsr [BrightnessVariable::BEFORE_CONTROL,a2]
    jsr [0,a3,d0.w]
    moveq #0,d0
    EndCall:
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The control call <BrightnessControl::SET>.
;; In: a0 = the request, an <IoParam>, a2 = <BrightnessVariable>
;; Out: d0-d1, a3 = changed
;; Keeps: d2-d7, a0-a2, a4-a7
.proc SetBrightness
    move.w [IoParam::CONTROL_PARAMETERS,a0],d0

    ;; Sets the brightness that <OpenScreen> has found.
    ;; In: d0 = the brightness, a word whose low byte counts, a2 = <BrightnessVariable>
    Set:
    andi.w #$FF,d0

    ; The level is this times <BRIGHTNESS_LEVELS> / 256.
    move.w d0,[a2]
    mulu #BRIGHTNESS_LEVELS,d0
    lsr.w #8,d0
    lea [Levels,pc],a3
    move.b [0,a3,d0.w],d0
    lea [BrightnessBytes].l,a3
    move.w #BRIGHTNESS_BYTES - 1,d1
    NextByte:
    move.b d0,[a3]
    addq.l #2,a3
    dbf d1,NextByte
    rts

    ;; What the bytes in memory have for each level. These follow a counter that shifts, so that the numbers
    ;; go up and down from one level to the next.
    Levels:
    .byte $1E, $2F, $17, $0B, $05, $22, $31, $38, $1C, $0E, $27, $13, $09, $24, $12, $29
    .byte $34, $1A, $2D, $36, $3B, $1D, $2E, $37, $1B, $0D, $26, $33, $19, $2C, $16, $2B
    .byte $15, $2A, $35, $3A, $3D, $3E, $3F, $1F, $0F, $07, $03, $01
.endproc

;; The control call <BrightnessControl::KEEP>.
;; In: a2 = <BrightnessVariable>
;; Out: d0-d1 = changed
;; Keeps: d2-d7, a0-a7
.proc KeepBrightness
    movem.l a0-a1,-[a7]
    subq.w #2,a7
    movea.l a7,a0
    move.w [a2],d0
    move.b d0,[a0]
    move.l #BRIGHTNESS_PLACE,d0
    Trap WriteMoreSettings
    addq.l #2,a7
    movem.l [a7]+,a0-a1
    rts
.endproc

;; The control call <BrightnessControl::LINE_ON>.
;; Out: a3 = the VIA
;; Keeps: d0-d7, a0-a2, a4-a7
.proc SetScreenLine
    movea.l [ViaAddress].w,a3
    bset #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a3]
    rts
.endproc

;; The control call <BrightnessControl::LINE_OFF>.
;; Out: a3 = the VIA
;; Keeps: d0-d7, a0-a2, a4-a7
.proc ClearScreenLine
    movea.l [ViaAddress].w,a3
    bclr #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a3]
    rts
.endproc
