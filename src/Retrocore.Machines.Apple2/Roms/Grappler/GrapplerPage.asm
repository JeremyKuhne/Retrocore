; retrocore: style=strict
;; The card's own page, $Cn00, which is also the first page of bank 1 at $C800
;;
;; It runs at either place, so it reaches its own labels only with branches, and everything else at its address in
;; the shared space, which is this card's once $Cn00 has been read. Calls that leave the shared space to another card,
;; or to the IIe's internal firmware, are made from here, since this page is always there to come back to.

;; Where `PR#n` and `IN#n` send the first character, and Pascal 1.0 and CP/M initialize the card ($C800).
;;
;; The operand of its BCS, which never branches, is the SEC of <WarmEntry>: carry tells the two apart. The SEC at
;; $Cn05 and the CLC at $Cn07 are there only to be found, by programs that look for a card with Pascal 1.1's protocol.
;; In: A = the character
;; Keeps: A, X, Y
.proc ColdEntry
    clc
    ; BCS, to WarmEntry's SEC.
    .byte $B0
.endproc

;; Where the output hook points once the card is set up ($Cn02).
;; In: A = the character
;; Keeps: A, X, Y
.proc WarmEntry
    sec
    php
    sei
    .assert * = $C805, "Programs look for a SEC here."
    sec
    pha
    .assert * = $C807, "Programs look for a CLC here."
    clc
    bcc FindSlot
.endproc

    .byte 0                         ; unused

; The Pascal 1.1 identification and the routines' offsets.
.assert * = $C80B, "The identification must start at $Cn0B."
    ; A firmware card with the protocol; a printer card, and the Grappler+'s own number.
    .byte $01, $14
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus
    .byte $FF                       ; not 0: the protocol's optional routines are not here

;; Finds the page this runs in, from the return address a JSR leaves, and goes on with BASIC or Pascal 1.0.
;;
;; The byte the JSR calls is an RTS in <ExpansionRomSlot>, since the Monitor's own may be behind the language card. The
;; stack then holds the caller's flags, A, X and Y, which <LeaveFirmware> takes back.
.proc FindSlot
    txa
    pha
    tya
    pha
    cld
    lda #OPCODE_RTS
    sta ExpansionRomSlot
    jsr ExpansionRomSlot
    tsx
    lda StackPage,x
    cmp #>$C800
    beq StartOld

    ; BASIC. Interrupts go on as the caller had them, and carry is set for WarmEntry.
    sta ExpansionRomSlot
    lda StackPage + 4,x
    pha
    lda ExpansionRomSlot
    tax
    asl a
    asl a
    asl a
    asl a
    tay
    lda ExpansionRomOff
    plp
    cld
    jmp BasicOutput

    ; Pascal 1.0 or CP/M, whose X is the slot's page.
    StartOld:
    lda StackPage + 2,x
    tax
    jmp PascalInitializeOld
.endproc

.assert * <= $C84D, "Pascal 1.0's read must stay at $C84D."
    .res $C84D - *, $FF

;; Pascal 1.0's and CP/M's read ($C84D): a printer has nothing to read, so the character is 0.
;; In: X = $Cn
;; Keeps: X, Y
.proc PascalReadOld
    lda #0
    sta OldCharacter,x
    rts
.endproc

;; Pascal 1.1's initialize: sets the card up as <SetUpText> does.
;; In: X = $Cn, Y = $n0
;; Out: X = 0, for no error
.proc PascalInitialize
    stx ExpansionRomSlot
    bit ExpansionRomOff
    jmp StartPascal
.endproc

;; Pascal 1.1's write.
;; In: A = the character, X = $Cn, Y = $n0
;; Out: X = 0, for no error
.proc PascalWrite
    stx ExpansionRomSlot
    bit ExpansionRomOff
    jmp WriteFromPascal
.endproc

;; Pascal 1.1's read, which a printer does not have.
;; Out: X = 3, for a request that is not allowed
.proc PascalRead
    ;; Pascal's error for a request that a device does not do.
    BAD_MODE = 3

    ldx #BAD_MODE
    rts
.endproc

;; Pascal 1.1's status.
;; In: A = 0 to ask if the printer can take a character, or 1 if there is one to read, Y = $n0
;; Out: carry = set for yes, X = 0, for no error
.proc PascalStatus
    ldx #0
    lsr a
    bcs No
    lda PrinterStatus,y
    and #STATUS_LINES
    cmp #STATUS_READY
    beq Yes
    No:
    clc
    Yes:
    rts
.endproc

;; Shows the character in <GivenCharacter> on the 40-column screen, through the Monitor. <ShowOnScreen> calls it.
;; In: X = $Cn
;; Keeps: X, Y
.proc ShowIn40
    lda GivenCharacter
    jsr ScreenOut
    clv
    bvc TakeSpaceBack
.endproc

;; Shows the character in <GivenCharacter> on the 80-column screen, through its firmware. <ShowOnScreen> calls it.
;; In: X = $Cn
;; Keeps: X, Y
.proc ShowIn80
    lda GivenCharacter
    jsr Columns80Out
    ; Falls into TakeSpaceBack.
.endproc

;; Takes the shared space back for this card after another's firmware has run. Reading the next instruction, in the
;; card's page, gives it to the card.
;; In: X = $Cn
;; Keeps: X, Y
.proc TakeSpaceBack
    stx ExpansionRomSlot
    bit ExpansionRomOff
    ; Falls into BackToBank1.
.endproc

;; Returns to bank 1, which reading this page selects. Bank 2 ends by coming here, at <BANK_1_RETURN>.
;; Keeps: A, X, Y
.proc BackToBank1
    .assert * = $C800 + BANK_1_RETURN, "Bank 2 returns here."
    rts
.endproc
