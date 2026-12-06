; retrocore: style=strict
; COMMODORE 4040 DOS: VECTORS

.scope Startup continued

;; TODO NMI
;; Also: NMI (D4040)
.proc Reinitialize
    jmp (NmiVector)
.endproc

.endscope

;; TODO PATCH
;; Also: PATCH (D4040)
PatchArea:
    .if REVISION = 1
    .byte "CBM80"
    .endif
    .assert * = $FFE9, "TODO"

;; TODO FCHKSM
;; Also: FCHKSM (D4040)
HighRomChecksum:
    .if REVISION = 1
    .byte $AE
    .else
    .byte $11
    .endif
;; TODO UBLOCK
;; Also: UBLOCK (D4040)
UserCommandVectors:
    .word Commands::UserRead
    .word Commands::UserWrite
    .word $1300 ; links to buffer #2
    .word $1303
    .word $1306
    .word $1309
    .word $130C
    .word $130F
    .word Startup::Reinitialize
    .word Startup::Reset
    .word Ieee::AtnInterrupt
