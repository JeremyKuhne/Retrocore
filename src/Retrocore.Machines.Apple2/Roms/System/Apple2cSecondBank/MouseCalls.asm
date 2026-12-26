; retrocore: style=strict
;; The mouse's calls from the first bank in the IIc's ROMs from the third on, up to $C77F: from $C6C2 in ROMs 3
;; and 4, and from $C6CF in the IIc Plus's, which has a part of the self-test after them.

;; A call from the first bank to a mouse routine above $D000, with the ROM read in place of the language card's RAM.
;; Parameters:
;;   place = its address
;;   routine = the routine
.macro CallMouse place, routine
    .assert * = place, "A mouse call must stay where SecondBank has it."
    phx
    jsr SwitchRomIn
    phy
    jsr routine
    jmp ReturnWithLanguageCard
.endmacro

;; The mouse's calls for the first bank. Each keeps X, and returns with the carry as the routine does.
.scope MouseCalls

;; <Mouse::SetMouse> for the first bank.
SetMouse:
    CallMouse SecondBank::SetMouse, Mouse::SetMouse

;; <Mouse::ServeMouse> for the first bank.
ServeMouse:
    CallMouse SecondBank::ServeMouse, Mouse::ServeMouse

;; <Mouse::ReadMouse> for the first bank.
ReadMouse:
    CallMouse SecondBank::ReadMouse, Mouse::ReadMouse

;; <Mouse::ClearMouse> for the first bank.
ClearMouse:
    CallMouse SecondBank::ClearMouse, Mouse::ClearMouse

;; <Mouse::SetBounds> for the first bank.
SetBounds:
    CallMouse SecondBank::SetBounds, Mouse::SetBounds

;; <Mouse::HomeMouse> for the first bank.
HomeMouse:
    CallMouse SecondBank::HomeMouse, Mouse::HomeMouse

;; <ResetMouse> for the first bank.
ResetMouseCall:
    .if ROM_VERSION = 5
    .assert * = SecondBank::ResetMouse, "A mouse call must stay where SecondBank has it."
    phx
    jsr SwitchRomIn
    phy
    jsr ResetMouse

;; Returns to the first bank, for <MemoryCard::Start> too.
ReturnToFirst:
    jmp ReturnWithLanguageCard
    .else
    CallMouse SecondBank::ResetMouse, ResetMouse
    .endif

.endscope

    ; Unused.
    .res $C71C - *

; From here to $C762 the bytes are the same as in the first bank, where the writes to <RomBankToggle> run: the jumps
; here are where its calls arrive. A program has these calls at the first bank's `Mouse::SetMouse` up.
.scope MouseArrivals

;; For the first bank's SETMOUSE.
SetMouse:
    FromFirstBank MouseCalls::SetMouse

;; For the first bank's SERVEMOUSE.
ServeMouse:
    FromFirstBank MouseCalls::ServeMouse

;; For the first bank's READMOUSE.
ReadMouse:
    FromFirstBank MouseCalls::ReadMouse

;; For the first bank's CLEARMOUSE.
ClearMouse:
    FromFirstBank MouseCalls::ClearMouse

;; For the first bank's CLAMPMOUSE.
SetBounds:
    FromFirstBank MouseCalls::SetBounds

;; For the first bank's HOMEMOUSE.
HomeMouse:
    FromFirstBank MouseCalls::HomeMouse

;; For the first bank's INITMOUSE.
ResetMouse:
    FromFirstBank MouseCalls::ResetMouseCall

.endscope

;; Copies the interrupt vector to the language card's RAM, in the first bank: the write runs here, and then the first
;; bank's jump, which has the same bytes. The first bank's code keeps X.
.proc CopyInterruptVector
    sta RomBankToggle
    jmp CopyInterruptVectorInFirstBank
.endproc

;; The first bank's `CopyInterruptVectorAndReturn`.
CopyInterruptVectorInFirstBank = $CF9A

.scope MemoryCard continued

;; For the first bank's `MemoryCard::ReadBootBlock`.
StartArrival:
    FromFirstBank Start

;; Performs a call to the memory card for the first bank, which has written to <RomBankToggle> at the same address:
;; with the ROM read in place of the language card's RAM.
;;
;; It keeps the switch that puts the language card back for <MemoryCard::ReadBytes> too.
;; In: A = the call: twice SmartPort's command, plus the unit, or from <MemoryCard::FIRST_PRODOS_CALL> up the others
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Keeps: X
.proc CallFromFirst
    sta RomBankToggle
    phx
    jsr SwitchRomIn
    phy
    sty LanguageCardSwitch
    jsr Perform
    jmp ReturnWithLanguageCard
.endproc

.endscope
.if ROM_VERSION = 5

.scope SelfTest continued

;; Selects main memory, 40 columns, text and page one, and clears the page of the text screen that has the messages, for
;; <SelfTest::Failed>, which goes on at <SelfTest::Failed::Cleared>.
;; Keeps: X, carry
.proc ClearFailureText
    lda #' '
    ldy #RESET_SPAN

    ;; Turns a pair of switches off.
    SwitchOff:
    sta Store80Off - 2,y
    sta AuxZeroPageOff - 2,y
    dey
    dey
    bne SwitchOff
    sta TextOn
    sta Page2Off

    ;; Clears the page.
    ClearText:
    sta TextPage1 + $100,y
    iny
    bne ClearText
    jmp Failed::Cleared
.endproc

.endscope
.endif

    ; Unused.
    .res $C780 - *
