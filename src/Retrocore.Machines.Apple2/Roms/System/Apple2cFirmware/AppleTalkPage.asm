; retrocore: style=strict
;; Port 7's ROM page in the second IIc ROM ($00), $C700-$C77F: the start from an AppleTalk network, through a device on
;; the disk port, and the way to a network driver in memory.
;;
;; The start does not work: <AppleTalk::StartOrCall> calls the wrong routine, so all it does is show
;; <AppleTalk::OfflineMessage>. The next ROM has the mouse's page here in its place.
.scope AppleTalk

;; $Cn0C of port 7: this firmware's kind of device.
PASCAL_APPLETALK = $9B

;; Set to <AppleTalk::PORT_PAGE> by a network driver in memory, for which <AppleTalk::DriverAddress> is then valid.
DriverPage = $047F

;; The address of the driver's entry less 1, low byte. Its high byte is at <AppleTalk::DriverAddressHigh>.
DriverAddress = $077F

;; The high byte of <AppleTalk::DriverAddress>.
DriverAddressHigh = $07FF

;; Holds the character while <AppleTalk::Enter> looks for a driver.
SavedCharacter = $0478

;; The address of the program that came from the network (2 bytes).
ProgramAddress = $CB

;; The page of port 7.
PORT_PAGE = $C7

;; The size of the message.
MESSAGE_SIZE = 17

;; `PR#7`'s and `IN#7`'s entry.
;;
;; At $C700.
;; In: A = the character to print, or the one under the cursor
.proc FirstEntry
    .assert * = $C700, "AppleTalk::FirstEntry must stay at $C700."
    ; Its operand is the bvs's opcode, $70, whose bit 6 sets overflow.
    bit Branch

    ;; Always taken.
    Branch:
    bvs Enter
.endproc

;; `BASIC`'s input entry.
;;
;; At $C705.
.proc InputEntry
    .assert * = $C705, "AppleTalk::InputEntry must stay at $C705."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $C707.
;; In: A = the character to print
.proc OutputEntry
    .assert * = $C707, "AppleTalk::OutputEntry must stay at $C707."
    clc
    clv
    bvc Enter
.endproc

;; Pascal's table: the signature, the kind of device, the entries for init, read, write and status, and a byte that is
;; not 0, for no optional ones.
;;
;; At $C70B.
PascalTable:
.assert * = $C70B, "AppleTalk::PascalTable must stay at $C70B."
    .byte PASCAL_SIGNATURE, PASCAL_APPLETALK
    .byte <PascalNone, <PascalNone, <PascalNone, <PascalNone
    .byte $88

;; Calls the network for a program.
;;
;; At $C712.
.proc CallNetwork
    .assert * = $C712, "AppleTalk::CallNetwork must stay at $C712."
    clc
    bra StartOrCall
.endproc

;; Starts the machine from the network, for `IN#7`: as at a reset, with interrupts off and the stack empty.
.proc Start
    sec
    sei
    ldx #$FF
    txs
    bra StartOrCall::Perform
.endproc

;; Pascal's four entries, which only answer that there is no such request.
;; Out: X = <PASCAL_BAD_REQUEST>, carry = set
;; Keeps: A, Y
.proc PascalNone
    sec
    ldx #PASCAL_BAD_REQUEST
    rts
.endproc

;; Goes on for `BASIC`: starts the machine when the input hook has this page, which is what `IN#7` sets, and otherwise
;; goes to the network driver, if there is one in memory.
;; In: A = the character to print
.proc Enter
    sta SavedCharacter
    lda #PORT_PAGE
    sta ExpansionRomSlot
    php
    cmp InputHookHigh
    beq Start
    plp
    eor DriverPage
    bne ShowOffline
    lda DriverAddressHigh
    pha
    lda DriverAddress
    pha
    lda SavedCharacter
    rts
.endproc

;; Calls the network, or starts from it, and then goes to the program that came.
;;
;; The routine meant is <CallAppleTalk>, which sets overflow for a start, and the carry when it failed. This calls
;; <Serial::ReadStatus> instead, 12 bytes on, which changes neither: overflow is still set from <AppleTalk::FirstEntry>
;; and the carry from <AppleTalk::Start>, so that a start always fails.
;; In: A = the port's page, carry = set to start
;; Entry:
;;   Perform = the same when <ExpansionRomSlot> has the page
.proc StartOrCall
    sta ExpansionRomSlot

    ;; The same when <ExpansionRomSlot> has the page.
    ;; In: carry = set to start
    Perform:
    jsr Serial::ReadStatus
    bvs CheckStart
    rts

    ;; For a start, goes to the program.
    CheckStart:
    bcs ShowOffline
    jmp (ProgramAddress)
.endproc

;; Shows <AppleTalk::OfflineMessage> on a clear 40-column screen, and stops.
.proc ShowOffline
    lda LanguageCardRomWriteBank2
    lda LanguageCardRomWriteBank2
    jsr SetNormal
    jsr InitDisplay
    jsr Home
    jsr SetScreen
    jsr SetKeyboard
    ldy #MESSAGE_SIZE - 1

    ;; The next character, from the last.
    Next:
    lda OfflineMessage,y
    sta DiskBoot::MessageLine,y
    dey
    bpl Next

    ;; Waits for a reset.
    Hang:
    bra Hang
.endproc

;; What <AppleTalk::ShowOffline> shows.
OfflineMessage:
    .byte "AppleTalk Offline"
.assert * - OfflineMessage = MESSAGE_SIZE, "The message has MESSAGE_SIZE characters."
.assert * = $C780, "AppleTalk's page ends at $C77F."

.endscope
