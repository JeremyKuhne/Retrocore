; retrocore: style=strict
;
; TI-99/4 console ROM: the scan of the keyboard, the joysticks and the remote handsets
;
;; The TI-99/4's keyboard scan, which [the console ROM](Ti99Console.asm) includes in place of the TI-99/4A's.
;;
;; The 40 keys are the matrix' columns 0 to 4. In each, four rows are keys of the keyboard's left half, and the other
;; four of its right half, so that each half of 20 keys stands for one of the two handsets of the GPL Programmer's
;; Guide's appendix D. A key is a place from 1 to 20 in its half, which GROM has for each column and row.
;;
;; There are four handsets, with a word each at <HandsetStates>: the key's place with flags, and the joystick's place, a
;; Gray code for the way down and one for the way across. The remote handsets send theirs by <Interrupt::Handset>, and
;; the keyboard's halves are put in the first two by <ReadKeyboard>. SHIFT is in the left half, and counts for both.

;; Reads the keyboard or a handset, and a joystick with a single handset.
;;
;; In: KeyboardNumber = 0 for the whole keyboard and handsets 1 and 2, 1 to 4 for one handset, 1 and 2 for a half of the
;; keyboard and its joystick as well, or 5 for handsets 3 and 4 together.
;; Out: KeyCode = the key or $FF; JoystickY = the joystick, with a single handset; JoystickX = the same; GplStatus = the
;; condition bit for a new key.
;;
;; A mistake: when <ReadKeyboard> has found V, 6, Y, G or B down, it leaves 2 in the register that has the handset's
;; number, and the keyboard's joystick isn't read.
.proc Scan
    mov  R11, @ScanReturn
    bl   @OpCall::PushGromAddress
    movb @KeyboardNumber, R2
    srl  R2, 8
    jeq  WholeKeyboard
    ci   R2, 5
    jeq  RemoteKeyboard

    ; One handset: the key
    dec  R2
    mov  R2, R9
    sla  R9, 1
    bl   @TakeKey
    andi R1, $1FFF                  ; without the flags and the half
    clr  R3
    ci   R2, 2
    jhe  ShowHandset

    ; Its joystick: the four directions, and the button, which stands for a key when there is none
    li   R12, KEY_SELECT
    srl  R9, 1
    ai   R9, JOYSTICK_COLUMN
    ldcr @GplWs+19, 3
    li   R12, KEY_ROWS
    stcr R3, 5
    srl  R3, 9
    movb R1, R1
    jne  Directions
    joc  Directions

    LoadFireKey:
    li   R1, FIRE_PLACE << 8
    li   R0, STATUS_CONDITION << 8

    Directions:
    ; A remote handset's joystick counts when it isn't in the middle
    movb @GplWs+3, R4
    andi R4, $7700
    jne  ShowHandset
    movb @WiredJoystick(R3), @GplWs+3

    ShowHandset:
    mov  R1, R8
    sla  R8, 3
    srl  R8, 11
    movb @HandsetKeys(R8), @KeyCode
    mov  R8, R8
    jne  ShowJoystick
    clr  R0

    ShowJoystick:
    movb @GplWs+3, R8
    srl  R8, 12
    movb @JoystickAxis(R8), @JoystickY
    andi R1, $000F
    movb @JoystickAxis(R1), @JoystickX
    jmp  Finish

    ;; A joystick's place as a remote handset gives it, by the four switches of a wired one, which are 0 when they are
    ;; closed: left, right, down and up from the lowest bit.
    WiredJoystick:
    .byte $00, $00, $00, $00, $00, $66, $6E, $60
    .byte $00, $E6, $EE, $E0, $00, $06, $0E, $00

    RemoteKeyboard:
    li   R9, 4
    jmp  FirstHalf

    WholeKeyboard:
    clr  R9

    FirstHalf:
    ; A new key in either half, the right one first, or else the key that is down
    inct R9
    bl   @TakeKey
    jne  ShowKey
    dect R9
    bl   @TakeKey
    mov  R1, R1
    jne  ShowKey

    RightHalf:
    inct R9
    bl   @TakeKey

    ShowKey:
    srl  R1, 8
    ci   R1, SHIFT_ALONE
    jne  Translate
    bl   @ShowScreen
    jmp  RightHalf

    Translate:
    ai   R1, GROM_KEYS
    movb R1, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+3, @GROM_WRITE_ADDRESS(R13)
    movb *R13, @KeyCode

    Finish:
    bl   @OpReturn::PopGromAddress
    movb R0, @GplStatus
    jeq  Return
    bl   @ShowScreen

    Return:
    mov  @ScanReturn, R11
    b    *R11
.endproc

;; Shows the screen again, and starts its time over.
.proc ShowScreen
    clr  @ScreenTimeout
    movb @VdpRegister1, *R15
    movb @SearchGroms::ReadLink+1, *R15; $81
    b    *R11
.endproc

;; Puts the keyboard's keys in the first two of the <HandsetStates>.
;;
;; A half's state changes only for another key than the last one, so that its flags show whether <TakeKey> has had it.
;; SHIFT alone is a key too, and is written unless its state says that <TakeKey> has had it.
;; With no key down, the states are left alone when they are the remote handsets'.
;;
;; In: R9 = 0 to clear the left half's state when it has no key, or not 0 for the right half's, which goes
;; as well with 0 when <TakeKey> has had SHIFT alone.
.proc ReadKeyboard
    clr  R4
    clr  R8
    seto R5
    mpy  R4, R6                     ; R6 and R7 = 0
    li   R1, 5
    clr  R2

    ; Column 0, which has SHIFT
    li   R12, KEY_SELECT
    ldcr R8, 3
    ab   R14, R8
    li   R12, KEY_ROWS
    stcr R5, 8
    inv  R5
    jeq  NextColumn

    LoadShiftKey:
    li   R7, SHIFT_KEY
    coc  R7, R5
    jne  FirstRow
    li   R4, HANDSET_SHIFT << 8
    szc  @Scan::RemoteKeyboard+2, R14; <REMOTE_HANDSETS>
    szc  R7, R5

    FirstRow:
    clr  R7
    jmp  NextRow

    NextColumn:
    ; R8 = the column in its high byte, and the halves found in the low one
    li   R12, KEY_SELECT
    ldcr R8, 3
    ab   R14, R8
    seto R5
    li   R1, 5
    clr  R2

    StepColumn:
    ai   R6, 8
    mov  R6, R7
    li   R12, KEY_ROWS

    ReadRows:
    stcr R5, 8
    inv  R5
    jne  NextRow

    ColumnDone:
    cb   R8, @ReadRows+1            ; $05
    jne  NextColumn

    ; All five: a half without a key has none any more
    li   R1, HandsetStates
    coc  @Scan::RemoteKeyboard+2, R14; <REMOTE_HANDSETS>
    jeq  Return
    mov  R9, R9
    jne  KeepShift
    coc  @HalfFound, R8             ; the left one
    jeq  KeepShift
    mov  R4, R4
    jeq  NoLeftKey

    ; SHIFT alone is a key of its own
    cb   *R1, @OpFormat::Others+3   ; $E4: <SHIFT_ALONE>, which <TakeKey> has had
    jeq  TestRight
    movb @KeyIsDown, *R1            ; $04, SHIFT's place
    jmp  KeepShift

    NoLeftKey:
    movb @XmlTables+26, *R1         ; $C0

    KeepShift:
    soc  R4, *R1
    mov  R9, R9
    jeq  Return

    TestRight:
    coc  @HalfFound+2, R8           ; the right one
    jeq  Return
    movb @XmlTables+26, @HandsetStates+2; $C0

    Return:
    b    *R11

    NextRow:
    ; A column's rows from the highest: four of the left half, then four of the right
    dec  R1
    jne  TestRow
    inct R2

    TestRow:
    a    R5, R5
    joc  KeyIsDown
    jeq  ColumnDone

    StepRow:
    inc  R7
    jmp  NextRow

    KeyIsDown:
    ; Only the first key of a half counts
    clr  R0
    szc  @Scan::RemoteKeyboard+2, R14; <REMOTE_HANDSETS>
    coc  @HalfFound(R2), R8
    jeq  StepRow

    ; Its place, and whether it is the last one again, whatever the flags
    mov  R7, R12
    ai   R12, GROM_KEY_PLACES
    movb R12, @GROM_WRITE_ADDRESS(R13)
    movb @GplWs+25, @GROM_WRITE_ADDRESS(R13)
    soc  @HalfFound(R2), R8
    clr  R12
    movb *R13, R12
    movb R12, R0
    sb   @HandsetStates(R2), R12
    sla  R12, 3
    jeq  StepRow
    movb R0, @HandsetStates(R2)
    jmp  StepRow
.endproc

Unused0454:
    .dbyt $001F

;; With the byte after it, <GROM_ADDRESS>, which <SearchGroms> takes as a word.
GromAddressStart:
    .byte $1F

;; A handset's codes by the key's place, from none to 20.
HandsetKeys:
    .byte $FF
    .byte $13, $12, $11, $10
    .byte $07, $04, $01, $0F
    .byte $08, $05, $02, $00
    .byte $09, $06, $03, $0E
    .byte $0A, $0B, $0C, $0D

;; A joystick's way from the middle, by the Gray code of its place.
JoystickAxis:
    .byte 0, 1, 3, 2, 7, 6, 4, 5
    .byte 0, <-1, <-3, <-2, <-7, <-6, <-4, <-5

;; <ReadKeyboard>'s bits for a key in the left half and in the right one.
HalfFound:
    .dbyt $0001, $0002

;; Takes a handset's key, which is new the first time.
;;
;; In: R9 = twice the handset's number, from 0.
;; Out: R1 = the key's place in the high byte, 0 for none, with <HANDSET_SHIFT> and a $40 for the right one of two
;; handsets, and the joystick's in the low byte; R0 = <STATUS_CONDITION> in the high byte for a new key, or 0; zero =
;; set when it isn't new.
.proc TakeKey
    mov  R11, R3
    clr  R5
    mov  @HandsetStates(R9), R1
    jlt  Taken

    CopyShift:
    ; The left handset's SHIFT, for the right one as well
    mov  R9, R7
    andi R7, ~3
    szc  @LoadCondition+2, @HandsetStates+2(R7)
    mov  @HandsetStates(R7), R4
    sla  R4, 3
    jnc  TestNew
    soc  @LoadCondition+2, @HandsetStates+2(R7)

    TestNew:
    mov  @HandsetStates(R9), R1
    jlt  SetTaken

    LoadCondition:
    li   R5, STATUS_CONDITION << 8

    SetTaken:
    soc  @XmlTables+26, @HandsetStates(R9); $C000
    andi R1, $3FFF
    mov  R9, R0
    sra  R0, 2
    jnc  Return
    ori  R1, RIGHT_HANDSET << 8

    Return:
    mov  R5, R0
    b    *R3

    Taken:
    ; There may be another key by now. The keyboard has only handsets 1 and 2
    ci   R9, 2
    jgt  CopyShift
    bl   @ReadKeyboard
    jmp  CopyShift
.endproc
