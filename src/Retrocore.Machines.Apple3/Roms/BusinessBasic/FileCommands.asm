; retrocore: style=strict
; `RENAME`, `LOCK`, `UNLOCK` and `DELETE`.

; ---------------------------------------------------------------------------------------------------------------------
; `RENAME`, `LOCK`, `UNLOCK` and `DELETE`
; ---------------------------------------------------------------------------------------------------------------------

; Statements: `RENAME`, `UNLOCK`, `LOCK` and `DELETE`.
.scope Statements continued

;; `RENAME`: renames a file; `RENAME old, new`. Both names go in <NameBuffer>, the new one after the old.
;; Also: RENAME (BB13)
.proc Rename
    jsr Files::TakeName
    lda SosCalls::Pathname                  ; keep the old name's address
    pha
    lda SosCalls::Pathname+1
    pha
    jsr CheckComma
    inx                                     ; the new name goes after it
    jsr Files::TakeName::AtIndex
    lda SosCalls::Pathname
    sta SosCalls::NewPathname
    lda SosCalls::Pathname+1
    sta SosCalls::NewPathname+1
    pla
    sta SosCalls::Pathname+1
    pla
    sta SosCalls::Pathname
    ldy #SosCalls::CALL_RENAME
    jmp SosCalls::MakeFileCall
.endproc

;; `UNLOCK`: lets a file be read, written, renamed and destroyed (<Files::FILE_ACCESS_UNLOCKED>); `UNLOCK name`.
;; See: <Lock>
;; Also: UNLOCK (BB13)
.proc Unlock
    lda #Files::FILE_ACCESS_UNLOCKED
    .byte $2C                               ; BIT absolute skips Lock's LDA
    ; Falls into Lock.
.endproc

;; `LOCK`: lets a file only be read (<Files::FILE_ACCESS_LOCKED>); `LOCK name`.
;;
;; `SET_FILE_INFO` gets a one-byte list, so only the access changes.
;; In: A = the access, at <Unlock>
;; See: <Unlock>
;; Also: LOCK (BB13)
.proc Lock
    ;; The length of `SET_FILE_INFO`'s list: the access alone.
    ACCESS_ONLY = 1

    lda #Files::FILE_ACCESS_LOCKED
    sta SosCalls::FileAccess
    jsr Files::TakeName
    lda #<(SosCalls::FileAccess)
    sta SosCalls::InformationAddress
    lda #>(SosCalls::FileAccess)
    sta SosCalls::InformationAddress+1
    lda #ACCESS_ONLY                        ; the list's one byte
    sta SosCalls::CreateOptionsLength
    ldy #SosCalls::CALL_SET_FILE_INFO
    jmp SosCalls::MakeFileCall
.endproc

;; `DELETE`: destroys a file; `DELETE name`.
;; Also: DDELETE (BB13)
.proc Delete
    jsr Files::TakeName
    ldy #SosCalls::CALL_DESTROY
    jmp SosCalls::MakeFileCall
.endproc

.endscope
