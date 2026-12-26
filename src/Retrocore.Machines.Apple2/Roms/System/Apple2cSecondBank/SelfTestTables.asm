; retrocore: style=strict
;; The later IIc ROMs' self-test's tables and messages, $C82A-$C87F.

.scope SelfTest continued

;; The increments of the memory tests' patterns.
Patterns:
    .byte $53, $43, $2B, $29, $07
.assert * - Patterns = PATTERN_COUNT, "PATTERN_COUNT increments."

;; One entry of <SelfTest::SwitchesOff> or <SelfTest::SwitchesOn>: a soft switch, as its offset from
;; <SelfTest::SwitchBase>.
;; Parameters:
;;   switch = the soft switch's address
.macro SelfTestSwitch switch
    .byte switch - SwitchBase
.endmacro

;; One entry of <SelfTest::SwitchStates>: a switch's status read, as its offset from <Keyboard>, $C000.
;; Parameters:
;;   state = the status read's address
.macro SelfTestState state
    .byte state - Keyboard
.endmacro

; The address of the switch that turns the IOUDIS switch on when written, as its state is read there, and the one that
; turns it off, where the state of double hi-res is read.

;; Turns IOUDIS on, on a write. Bit 7 of a read is its state.
IouDisable = $C07E

;; Turns IOUDIS off, on a write. Bit 7 of a read is double hi-res's state, set after <Annunciator3On>.
IouEnable = $C07F

;; The switch that <SelfTest::SwitchTest> sets for a 0 bit, in three groups, each ended by a 0: the MMU's, then IOUDIS,
;; always on, and double hi-res, which needs it on; then the language card's ROM read and the IOU's; then IOUDIS.
SwitchesOff:
    .byte GROUP_END
    SelfTestSwitch LanguageCardBank1ReadOnly
    SelfTestSwitch AuxReadOff
    SelfTestSwitch AuxWriteOff
    SelfTestSwitch AuxZeroPageOff
    SelfTestSwitch Store80Off
    SelfTestSwitch IouDisable
.assert * - SwitchesOff = DOUBLE_HIRES_SWITCH, "Double hi-res's place."
    SelfTestSwitch Annunciator3Off
    .byte GROUP_END
.assert * - SwitchesOff = SECOND_GROUP, "The second group's start."
    SelfTestSwitch LanguageCardRomOnly
.assert * - SwitchesOff = FIRST_IOU_SWITCH, "The IOU's first switch."
    SelfTestSwitch TextOff
    SelfTestSwitch MixedOff
    SelfTestSwitch Page2Off
    SelfTestSwitch HiResOff
    SelfTestSwitch AlternateCharactersOff
    SelfTestSwitch Columns80Off
    .byte GROUP_END
.assert * - SwitchesOff = THIRD_GROUP, "The third group's start."
    SelfTestSwitch IouEnable

;; The switch that <SelfTest::SwitchTest> sets for a 1 bit, at each index of <SelfTest::SwitchStates>. Its first byte
;; also ends the last group of <SelfTest::SwitchesOff>.
SwitchesOn:
    .byte GROUP_END
    SelfTestSwitch LanguageCardBank2ReadOnly
    SelfTestSwitch AuxReadOn
    SelfTestSwitch AuxWriteOn
    SelfTestSwitch AuxZeroPageOn
    SelfTestSwitch Store80On
    SelfTestSwitch IouDisable
    SelfTestSwitch Annunciator3On
    .byte GROUP_END
    SelfTestSwitch LanguageCardBank2ReadWrite
    SelfTestSwitch TextOn
    SelfTestSwitch MixedOn
    SelfTestSwitch Page2On
    SelfTestSwitch HiResOn
    SelfTestSwitch AlternateCharactersOn
    SelfTestSwitch Columns80On
    .byte GROUP_END
    SelfTestSwitch IouDisable

;; The status read whose bit 7 must follow each switch <SelfTest::SwitchTest> sets, or <SelfTest::STATE_CLICK> for
;; IOUDIS where it is always on. The 0 that starts each group is where the checks stop.
SwitchStates:
    .byte GROUP_END
    SelfTestState LanguageCardBank2State
    SelfTestState AuxReadState
    SelfTestState AuxWriteState
    SelfTestState AuxZeroPageState
    SelfTestState Store80State
    .byte STATE_CLICK
    SelfTestState IouEnable
    .byte GROUP_END
    SelfTestState LanguageCardRamState
    SelfTestState TextState
    SelfTestState MixedState
    SelfTestState Page2State
    SelfTestState HiResState
    SelfTestState AlternateCharactersState
    SelfTestState Columns80State
    .byte GROUP_END
    SelfTestState IouDisable
    .byte GROUP_END

;; The index of the first switch of the first group: the language card's bank.
FIRST_GROUP = 1

;; The index of double hi-res among the switches.
DOUBLE_HIRES_SWITCH = 7

;; The index of the first switch of the second group: the language card's RAM read.
SECOND_GROUP = 9

;; The index of the first switch whose failure shows "IOU": `TEXT`. The second group's first switch is the MMU's.
FIRST_IOU_SWITCH = 10

;; The index of the third group's only switch.
THIRD_GROUP = 17

;; "RAM ZP", which <SelfTest::Failed> shows for page zero, and whose first four characters it shows for the rest of the
;; RAM.
RamZeroPageText:
    .byte "RAM ZP"

;; "MMU", which <SelfTest::Failed> shows for a switch of the MMU.
MmuText:
    .byte "MMU"

;; "IOU", which <SelfTest::Failed> shows for a switch of the IOU.
IouText:
    .byte "IOU"

;; "GLU", which <SelfTest::Failed> shows for the switches of the GLU, the chip that the IIe doesn't have.
GluText:
    .byte "GLU"

;; "System OK", which <SelfTest::ShowOk> shows when the self-test passes.
SystemOkText:
    .byte "System OK"

;; How many characters <SelfTest::SystemOkText> has.
SYSTEM_OK_LENGTH = * - SystemOkText

    ; Unused.
    .res $C880 - *

.endscope
