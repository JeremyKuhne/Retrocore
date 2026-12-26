; retrocore: style=strict
;; The names of the people who made the machine, which `IN#1` types.

.scope Names

;; Types the names of four people, followed by a Return, into <InputBuffer>, and gives the hooks back to the keyboard
;; and the screen.
;;
;; The Return has bit 7 set and ends the loop. The first bank has pushed the character under the cursor, Y and X.
;; Out: A = a Return, X = its place in <InputBuffer>, Y = as it was pushed
.proc TypeNames
    .assert * = SecondBank::TypeNames, "Names::TypeNames must stay where SecondBank has it."
    jsr ResetBothHooks
    pla
    ply
    pla

    ; The character before the first counts as $FF, and X is one less than its place.
    lda #$FF
    tax

    ;; The next character.
    ;; Also: ZZNM2 (IICREF84)
    Next:
    inx
    eor NameCodes,x
    sta InputBuffer,x
    bpl Next
    jmp ReturnToOtherBank
.endproc

;; The text of <Names::TypeNames>, each byte exclusive-ored with the one before it: Rich Williams, Ernie Beernink, Mike
;; Askins, James Huston and Return.
;; Also: QTBL (IICREF84)
NameCodes:
    .byte $AD, $3B, $0A, $0B, $48, $77, $3E, $05, $00, $05, $08, $0C, $1E, $53
    .byte $65, $37, $1C, $07, $0C, $45, $62, $27, $00, $17, $1C, $07, $07, $05, $4B
    .byte $6D, $24, $02, $0E, $45, $61, $32, $18, $02, $07, $1D, $53
    .byte $6A, $2B, $0C, $08, $16, $53, $68, $3D, $06, $07, $1B, $01, $E3

.endscope
