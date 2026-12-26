; retrocore: style=strict
;; Port 3's ROM page, $C300-$C3FF, the video firmware's: `BASIC`'s and Pascal's entries and the 128K routines, the ROM
;; switched in for the language card's RAM and back, and a character stored on the 40 or 80-column screen.

;; $Cn0C of port 3: an 80-column card.
PASCAL_VIDEO_CARD = $88

;; Port 3's page: the entries at the addresses that programs know.
.scope Port3

;; `PR#3`'s entry: turns the video firmware on in 80 columns, clears the screen and prints the character.
;;
;; At $C300.
;; In: A = the character to print
;; Also: C3ENTRY (IICREF84)
.proc FirstEntry
    .assert * = $C300, "Port3::FirstEntry must stay at $C300."
    pha
    phx
    phy
    bra Start
.endproc

;; `BASIC`'s input entry. Its sec, and <Port3::OutputEntry>'s clc, tell programs of Pascal's entries.
;;
;; At $C305.
;; In: A = the character under the cursor, Y = <CursorColumn>
;; Out: A = the key
;; Also: C3KEYIN (IICREF84)
.proc InputEntry
    .assert * = $C305, "Port3::InputEntry must stay at $C305."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $C307.
;; In: A = the character to print
;; Also: C3COUT1 (IICREF84)
.proc OutputEntry
    .assert * = $C307, "Port3::OutputEntry must stay at $C307."
    clc
    bra PrintOrRead
    nop
.endproc

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C30B.
PascalTable:
.assert * = $C30B, "Port3::PascalTable must stay at $C30B."
    .byte PASCAL_SIGNATURE, PASCAL_VIDEO_CARD
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus

;; Copies memory between main and auxiliary RAM (<CopyMainAux>), as on the IIe.
;;
;; At $C311.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
.proc AuxMove
    .assert * = $C311, "Port3::AuxMove must stay at $C311."
    jmp CopyMainAux
.endproc

;; Jumps to <TransferAddress> in main or auxiliary memory (<JumpMainAux>), as on the IIe.
;;
;; At $C314.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
.proc AuxTransfer
    .assert * = $C314, "Port3::AuxTransfer must stay at $C314."
    jmp JumpMainAux
.endproc

;; Turns the firmware on in 80 columns and clears the screen, then prints.
;;
;; The stack has Y, X and the character.
;; Also: BASICINIT (IICREF84)
.proc Start
    jsr ConnectVideo
    jsr SetEightyColumns
    jsr Home
    ply
    plx
    pla
    clc
    ; Falls into PrintOrRead.
.endproc

;; Prints or reads, by the carry: the Monitor's screen and keyboard routines do it for 40 or 80 columns.
;; In: carry = set to read a key, clear to print A
;; Also: BASICENT (IICREF84)
.proc PrintOrRead
    bcs Input
    ; Falls into Output.
.endproc

;; Prints A.
;; Also: BPRINT (IICREF84)
.proc Output
    jmp ScreenOutNoInverse
.endproc

;; Reads a key.
;; Also: BINPUT (IICREF84)
.proc Input
    jmp KeyboardIn
.endproc

;; Pascal's entry that starts the screen: <Pascal::Initialize>.
;; Also: JPINIT (IICREF84)
.proc PascalInitialize
    jmp Pascal::Initialize
.endproc

;; Pascal's entry that reads a key: <Pascal::Read>.
;; Also: JPREAD (IICREF84)
.proc PascalRead
    jmp Pascal::Read
.endproc

;; Pascal's entry that writes a character: <Pascal::Write>.
;; Also: JPWRITE (IICREF84)
.proc PascalWrite
    jmp Pascal::Write
.endproc

;; Pascal's entry that says whether the screen can take a character or there is a key: <Pascal::Status>.
;; Also: JPSTAT (IICREF84)
.proc PascalStatus
    jmp Pascal::Status
.endproc

.endscope

;; The byte at <ModelId> in the IIe's and the IIc's Monitors.
;; Also: GOODF8 (IICREF84)
MONITOR_IIE_FAMILY = $06

;; Copies the Monitor from ROM to the language card's RAM, when a program reads that RAM and what it has there is no
;; Monitor of the IIe or IIc, so that the hooks find the routines they need.
;; Keeps: X, Y
;; Also: COPYROM (IICREF84)
.proc CopyMonitorToRam
    lda #MONITOR_IIE_FAMILY
    cmp ModelId
    beq SwitchRomIn::Done
    jsr SwitchRomIn

    ; The output hook serves as the pointer.
    lda #>$F800
    sta OutputHookHigh
    stz OutputHook

    ;; Also: COPYROM2 (IICREF84)
    Next:
    lda (OutputHook)
    sta (OutputHook)
    inc OutputHook
    bne Next
    inc OutputHookHigh
    bne Next
    ; Falls into RestoreLanguageCard.
.endproc

;; Puts the language card back as <SwitchRomIn> found it, but for writes, which are on afterwards.
;; Keeps: A, X, Y
;; Also: RESETLC (IICREF84)
.proc RestoreLanguageCard
    phx
    ldx LanguageCardState
    bit LanguageCardRomWriteBank2,x
    bit LanguageCardRomWriteBank2,x
    plx
    rts
.endproc

;; Reads ROM at $D000-$FFFF and writes the language card's RAM, bank 2, and saves the switch that brings the card back.
;; It does not see whether writes were on.
;; Out: LanguageCardState = 0 or 2 for bank 2 and 8 or 10 for bank 1, of which 2 and 10 read RAM
;; Keeps: A, X, Y
;; Entry:
;;   Done = the return, which <CopyMonitorToRam> shares
;; Also: SETROM (IICREF84)
.proc SwitchRomIn
    phx
    ldx #0
    bit LanguageCardBank2State
    bmi TestRam
    ldx #LanguageCardRomWriteBank1 - LanguageCardRomWriteBank2

    ;; Also: NOT1 (IICREF84)
    TestRam:
    bit LanguageCardRamState
    bpl SwitchRom
    inx
    inx

    ;; Also: NOREAD (IICREF84)
    SwitchRom:
    bit LanguageCardRomWriteBank2
    bit LanguageCardRomWriteBank2
    stx LanguageCardState
    plx

    ;; Also: ROMOK (IICREF84)
    Done:
    rts
.endproc

;; Reads a byte of the screen holes' first eight in auxiliary memory, $0478-$047F, where the ports' settings are.
;; In: Y = the byte, 0-7
;; Out: A = the byte
;; Keeps: X, Y
;; Also: GETALT (IICREF84)
.proc ReadAuxiliaryHole
    ; The carry: reads came from auxiliary memory. Negative: 80STORE, which would take page one from main memory.
    lda AuxReadState
    asl a
    lda Store80State
    php
    sta Store80Off
    sta AuxReadOn
    lda LanguageCardState,y
    plp
    bcs RestoreStore80
    sta AuxReadOff

    ;; Also: GETALT1 (IICREF84)
    RestoreStore80:
    bpl Done
    sta Store80On

    ;; Also: GETALT2 (IICREF84)
    Done:
    rts
.endproc

;; Makes the character in A normal and a lowercase letter a capital.
;; In: A = the character
;; Out: A = the character
;; Keeps: X, Y
;; Entry:
;;   Letter = for a character that is normal already
;; Also: UPSHIFT0 (IICREF84)
.proc MakeUppercase
    ora #NORMAL_BIT

    ;; For a character that is normal already.
    ;; In: A = the character
    ;; Also: UPSHIFT (IICREF84)
    Letter:
    cmp #'z' + 1
    bcs Done
    cmp #'a'
    bcc Done
    and #<~('a' - 'A')

    ;; Also: X_UPSHIFT (IICREF84)
    Done:
    rts
.endproc

;; Prints the character in A as one typed, then turns escapes off again (<EndEscapes>): of its control
;; characters only Return, line feed, backspace and the bell are performed (<MODE_NO_ESCAPES>).
;; In: A = the character
;; Also: GETCOUT (IICREF84)
.proc EchoCharacter
    pha
    lda #MODE_NO_ESCAPES
    trb EightyColumns::Mode
    pla
    jsr CharacterOut
    jmp EndEscapes
.endproc

;; Stores the character in A at the cursor, whatever <InverseMask> says.
;; In: A = the character
;; Out: Y = the cursor's column
;; Keeps: X
;; Also: STORY (IICREF84)
.proc StoreAtCursorDirect
    jsr GetCursorColumn
    bra StoreInColumn
.endproc

;; Stores the character in A at the cursor, in inverse when <InverseMask> has bit 7 clear.
;; In: A = the character
;; Out: Y = the cursor's column
;; Keeps: X
;; Also: STORCH (IICREF84)
.proc StoreAtCursor
    jsr GetCursorColumn
    bit InverseMask
    bmi StoreInColumn
    and #<~NORMAL_BIT
    ; Falls into StoreInColumn.
.endproc

;; Stores the character in A in column Y of the cursor's line, in 40 or 80 columns.
;;
;; $40-$5F are MouseText in the alternate character set. With that set and <MODE_MOUSETEXT_OFF>, they go to the screen
;; as $00-$1F, the inverse capitals.
;; In: A = the character, Y = the column
;; Keeps: X, Y
;; Also: STORE (IICREF84)
.proc StoreInColumn
    phy
    ora #0
    bmi Store
    pha
    lda EightyColumns::Mode
    ror a
    pla
    bcc Store
    bit AlternateCharactersState
    bpl Store

    ; Of the inverse characters only $40-$5F lose bit 6: it comes back for one that has any of bits 5 and 6 without it.
    eor #MOUSETEXT_BIT
    bit #MOUSETEXT_RANGE
    beq Store
    eor #MOUSETEXT_BIT

    ;; Also: STORE1 (IICREF84)
    Store:
    bit Columns80State
    bpl Store40

    ; 80 columns: the even columns of the screen are in auxiliary memory, the odd ones in main memory. The window's left
    ; edge counts, and when it is odd its odd columns' bytes in auxiliary memory are one further.
    pha
    sta Store80On
    tya
    eor WindowLeft
    lsr a
    bcs HalveColumn
    lda Page2On
    iny

    ;; Also: STORE2 (IICREF84)
    HalveColumn:
    tya
    lsr a
    tay
    pla

    ;; Also: STORE3 (IICREF84)
    Store80:
    sta (TextBase),y
    bit Page2Off

    ;; Also: STORE4 (IICREF84)
    Done80:
    ply
    rts

    ;; Also: STORE5 (IICREF84)
    Store40:
    sta (TextBase),y
    ply
    rts

    ; Unused.
    .byte $00, $00, $00
.endproc

;; The bit that tells MouseText, $40-$5F, from the inverse capitals, $00-$1F.
MOUSETEXT_BIT = %01000000

;; The bits by which MouseText differs from the other inverse characters.
MOUSETEXT_RANGE = %01100000
