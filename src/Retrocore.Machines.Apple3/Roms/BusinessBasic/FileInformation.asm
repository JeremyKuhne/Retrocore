; retrocore: style=strict
; The file information call.

; Files: the file information call.
.scope Files continued

;; Sets <SosCalls::Parameters> up for `GET_FILE_INFO` into <SosCalls::FileAccess>, all 11 bytes of it; the caller makes
;; the call.
;; Out: Y = the call's index, <SosCalls::CALL_GET_FILE_INFO>
;; Keeps: X
;; See: <SosCalls::GetFileInfo>, <SosCalls::SetUp>
;; Also: GETFISET (BB13)
.proc PrepareGetFileInfo
    ;; The length of `GET_FILE_INFO`'s list.
    FILE_INFO_LENGTH = $B

    lda #<(SosCalls::FileAccess)
    sta SosCalls::InformationAddress
    lda #>(SosCalls::FileAccess)
    sta SosCalls::InformationAddress+1
    lda #FILE_INFO_LENGTH
    sta SosCalls::CreateOptionsLength
    ldy #SosCalls::CALL_GET_FILE_INFO
    rts
.endproc

.endscope
