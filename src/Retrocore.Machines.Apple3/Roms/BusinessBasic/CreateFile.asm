; retrocore: style=strict
; Making a file.

; Files: making a file.
.scope Files continued

;; Makes the file named at <SosCalls::Pathname> as an ordinary file of no size, of the type in <SosCalls::NewFileType>.
;;
;; <OpenNamed> calls it to make a missing file for `SAVE` and `OPEN`; the auxiliary type is whatever
;; <SosCalls::NewFileAuxType> holds.
;; See: <CreateWithOptions>
;; Also: CRTDO (BB13)
.proc CreateFile
    lda #0
    sta SosCalls::NewFileStorageType
    sta SosCalls::NewFileEnd
    sta SosCalls::NewFileEnd+1
    ; Falls into CreateWithOptions.
.endproc

;; Makes the file named at <SosCalls::Pathname> from <SosCalls::NewFileOptions>: its type, auxiliary type, storage type
;; and first end of file; an error ends the statement.
;; See: <SosCalls::MakeFileCall>
;; Also: CRTDO2 (BB13)
.proc CreateWithOptions
    ;; The length of `CREATE`'s option list.
    CREATE_OPTIONS = 8

    lda #<(SosCalls::NewFileOptions)
    sta SosCalls::CreateOptions
    lda #>(SosCalls::NewFileOptions)
    sta SosCalls::CreateOptions+1
    lda #CREATE_OPTIONS
    sta SosCalls::CreateOptionsLength
    ldy #SosCalls::CALL_CREATE
    sty SosCalls::NewFileEnd+2              ; SosCalls::CALL_CREATE is 0, which clears the size's top bytes
    sty SosCalls::NewFileEnd+3
    jmp SosCalls::MakeFileCall
    .assert SosCalls::CALL_CREATE = 0, "CreateWithOptions clears the end of file's top bytes with CREATE's index."
.endproc

.endscope
