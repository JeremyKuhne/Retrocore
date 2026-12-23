; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE KEYS
;;
;; $F1B7-$F370. Reads the keys, a column at a time, and gives their codes. IntelligentKeyboard.asm describes the
;; program as a whole.

;; Reads a column of keys, the end of every second <TimerInterrupt>, and queues a code for each key that went down or
;; up. The mouse and the joysticks are cut off meanwhile, as <Port4> then selects columns.
;;
;; Control, the Shifts and Alternate each have a bit in <KeysDown>, so all of them can be down at once. Of the other
;; keys only <MOST_KEYS> can: a third one goes unnoticed until one of the two is let go.
.proc ScanColumn
    ldaa #PORTS_OFF
    staa Port2
    ldd ColumnSelect
    coma
    comb
    stab Port3
    ldab #$FF
    stab Port4Direction
    staa Port4
    ReadRows:
    ldaa Port1
    cmpa Port1
    bne ReadRows
    ldx #$FFFF
    stx Port3
    ldab #~PORTS_OFF & $FF
    stab Port2
    clrb
    stab Port4Direction
    coma
    bne TestModifier

    ; No key is down in the column: there is nothing to do unless one was.
    ldab KeysDown
    bne TestModifier
    jmp NextColumn

    TestModifier:
    staa RowsDown
    ldab ScannedColumn
    cmpb #FIRST_FULL_COLUMN
    bcc PollSerial

    ; Columns 1 to 4 each have one of Control, the left Shift, Alternate and the right Shift.
    decb
    ldx #ModifierBits
    abx
    ldaa 0,x
    staa ScanWork
    ldab #ModifierRows-ModifierBits
    abx
    ldaa 0,x
    abx
    ldab 0,x
    bra TestModifierRow

    ;; The bits in <KeysDown> of Control, the left Shift, Alternate and the right Shift, which are in columns 1 to 4.
    ModifierBits:
    .byte $04, $08, $10, $20

    ;; The row of each, as a bit.
    ModifierRows:
    .byte $10, $20, $40, $80

    ;; The code of each.
    ModifierKeys:
    .byte CONTROL_KEY, LEFT_SHIFT_KEY, ALTERNATE_KEY, RIGHT_SHIFT_KEY

    TestModifierRow:
    bita RowsDown
    beq ModifierUp
    coma
    anda RowsDown
    staa RowsDown
    ldaa ScanWork
    bita KeysDown
    bne ModifierDone
    oraa KeysDown
    staa KeysDown
    clra
    bra QueueModifier
    ModifierUp:
    ldaa KeysDown
    bita ScanWork
    beq ModifierDone
    ldaa ScanWork
    coma
    anda KeysDown
    staa KeysDown
    ldaa #KEY_UP
    QueueModifier:
    stab ScanWork
    oraa ScanWork
    clrb
    jsr QueueReport

    ; Column 1 has no key but Control.
    ModifierDone:
    ldaa ScannedColumn
    cmpa #1
    bne PollSerial
    jmp NextColumn

    ; This interrupt has kept the serial line's waiting, so take a byte that has come.
    PollSerial:
    ldaa SerialStatus
    bita #RECEIVE_READY | RECEIVE_ERROR
    beq TestHeldKeys
    bita #RECEIVE_ERROR
    beq TakeByte
    jsr ReceiveError
    bra TestHeldKeys
    TakeByte:
    jsr ReceiveByte

    ; Look for the held keys in this column. ScanWork is 0 when both are to be looked at, and B is the one.
    TestHeldKeys:
    ldab FreeHeldKey
    bmi NewKeys
    ldaa #1
    ldab KeysDown
    andb #HELD_KEYS
    decb
    cmpb #HELD_KEYS-1
    bne TestHeldKey
    clra
    clrb
    bra TestHeldKey
    NextHeldKey:
    ldab ScanWork
    bne TestRoom
    incb
    tba
    TestHeldKey:
    staa ScanWork
    ldx #HeldColumns
    abx
    ldaa 0,x
    cmpa ScannedColumn
    bne NextHeldKey

    ; HeldRows are two bytes before HeldColumns.
    dex
    dex
    ldaa 0,x
    bita RowsDown
    beq HeldKeyUp
    coma
    anda RowsDown
    staa RowsDown
    bra NextHeldKey

    ; It was let go: take its bit, B + 1, out of KeysDown.
    HeldKeyUp:
    incb
    comb
    andb KeysDown
    stab KeysDown
    jsr FindRoom
    jsr KeyCode
    oraa #KEY_UP
    clrb
    jsr QueueReport
    bra NextHeldKey

    ; What is left in RowsDown are new keys: take the lowest row's.
    NewKeys:
    ldaa RowsDown
    beq NextColumn
    ldab #1
    bra TestRow
    NextRow:
    aslb
    TestRow:
    lsra
    bcc NextRow
    tba
    stab ScanWork
    comb
    andb RowsDown
    stab RowsDown
    ldab FreeHeldKey
    andb #HELD_KEYS
    ldx #HeldRows
    abx
    staa 0,x
    inx
    inx
    ldaa ScannedColumn
    staa 0,x
    incb
    orab KeysDown
    stab KeysDown
    jsr FindRoom
    ldaa ScanWork
    jsr KeyCode
    clrb
    jsr QueueReport
    TestRoom:
    ldaa FreeHeldKey
    cmpa #MOST_KEYS
    bne NewKeys

    NextColumn:
    ldd ColumnSelect
    asld
    bcs FirstColumn
    inc ScannedColumn
    bra SetColumn
    FirstColumn:
    incb
    stab ScannedColumn
    incb
    SetColumn:
    std ColumnSelect
    jmp TimerInterrupt::SkipKeys
.endproc

;; Works out where the next key goes in <HeldRows>.
;; In: B = <KeysDown>
;; Out: B = <FreeHeldKey>, FreeHeldKey = the place
;; Keeps: A
.proc FindRoom
    andb #HELD_KEYS
    ldx #Places
    abx
    ldab 0,x
    stab FreeHeldKey
    rts

    ;; <FreeHeldKey>'s values: with no key, the first, the second and both.
    Places:
    .byte NO_KEYS, 1, 0, MOST_KEYS
.endproc

;; Gives the code of a key in <ScannedColumn>.
;; In: A = its row, as a bit
;; Out: A = the code
.proc KeyCode
    ldx #KeyCodes
    ldab ScannedColumn
    cmpb #FIRST_FULL_COLUMN
    bcs Read
    subb #FIRST_FULL_COLUMN-1
    aslb
    aslb
    aslb
    abx
    clrb
    bra TestRow
    NextRow:
    incb
    TestRow:
    lsra
    bcc NextRow
    Read:
    abx
    ldaa 0,x
    rts

    ;; The codes: for columns 1 to 4 the key in row 0, and from <FIRST_FULL_COLUMN> on a line of eight rows a column.
    KeyCodes:
    .byte $00, $00, $3B, $3C, $3D, $00, $00, $00 ; -, column 1's none, F1, F2, F3
    .byte $3E, $01, $02, $0F, $10, $1E, $60, $2C ; F4, Esc, 1, Tab, Q, A, the ISO key, Z
    .byte $3F, $03, $04, $11, $12, $1F, $20, $2D ; F5, 2, 3, W, E, S, D, X
    .byte $40, $05, $06, $13, $14, $21, $2E, $2F ; F6, 4, 5, R, T, F, C, V
    .byte $41, $07, $08, $15, $22, $23, $30, $31 ; F7, 6, 7, Y, G, H, B, N
    .byte $42, $09, $0A, $16, $17, $24, $25, $32 ; F8, 8, 9, U, I, J, K, M
    .byte $43, $0B, $0C, $18, $19, $26, $33, $39 ; F9, 0, -, O, P, L, the comma, the space bar
    .byte $44, $0D, $29, $1A, $1B, $27, $34, $3A ; F10, =, `, [, ], the semicolon, the period, Caps Lock
    .byte $62, $0E, $53, $52, $2B, $1C, $28, $35 ; Help, Backspace, Delete, Insert, \, Return, ', /
    .byte $61, $48, $47, $4B, $50, $4D, $6D, $70 ; Undo, up, Clr Home, left, down, right, keypad 1, 0
    .byte $63, $64, $67, $68, $6A, $6B, $6E, $71 ; keypad (, ), 7, 8, 4, 5, 2, .
    .byte $65, $66, $69, $4A, $6C, $4E, $6F, $72 ; keypad /, *, 9, -, 6, +, 3, Enter
.endproc
