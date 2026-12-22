; retrocore: style=strict
;; The BIOS's character devices: the printer, the remote line and the graphics screen, which read and write a byte at a
;; time.

;; Reads a byte from the printer.
;; Out: A = the byte, X = the I/O result
.proc PrinterRead
    lda PrinterDevice
    sta DeviceReadParameters::Device
    lda CharacterAddress
    sta DeviceReadParameters::Buffer
    lda CharacterAddress+1
    sta DeviceReadParameters::Buffer+1
    lda #1
    sta DeviceReadParameters::Count
    lda #0
    sta DeviceReadParameters::Count+1
    jsr DeviceRead
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Writes a byte to the printer.
;; In: A = the byte
;; Out: X = the I/O result
.proc PrinterWrite
    sta Character
    lda PrinterDevice
    sta DeviceWriteParameters::Device
    lda CharacterAddress
    sta DeviceWriteParameters::Buffer
    lda CharacterAddress+1
    sta DeviceWriteParameters::Buffer+1
    lda #1
    sta DeviceWriteParameters::Count
    lda #0
    sta DeviceWriteParameters::Count+1
    jsr DeviceWrite
    tax
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Resets the printer.
;; Out: X = the I/O result
.proc PrinterInit
    lda PrinterDevice
    sta DeviceRequestParameters::Device
    jmp ResetDevice
.endproc

;; The status of the printer: see <UnitRequest>.
.proc PrinterStatus
    lda PrinterDevice
    sta DeviceRequestParameters::Device
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

;; Reads a byte from the remote line.
;; Out: A = the byte, X = the I/O result
.proc RemoteRead
    lda RemoteInDevice
    sta DeviceReadParameters::Device
    lda CharacterAddress
    sta DeviceReadParameters::Buffer
    lda CharacterAddress+1
    sta DeviceReadParameters::Buffer+1
    lda #1
    sta DeviceReadParameters::Count
    lda #0
    sta DeviceReadParameters::Count+1
    jsr DeviceRead
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Writes a byte to the remote line.
;; In: A = the byte
;; Out: X = the I/O result
.proc RemoteWrite
    sta Character
    lda RemoteOutDevice
    sta DeviceWriteParameters::Device
    lda CharacterAddress
    sta DeviceWriteParameters::Buffer
    lda CharacterAddress+1
    sta DeviceWriteParameters::Buffer+1
    lda #1
    sta DeviceWriteParameters::Count
    lda #0
    sta DeviceWriteParameters::Count+1
    jsr DeviceWrite
    tax
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Resets the remote line.
;; Out: X = the I/O result
.proc RemoteInit
    lda RemoteInDevice
    sta DeviceRequestParameters::Device
    jmp ResetDevice
.endproc

;; The status of the remote line: see <UnitRequest>. A request for output goes to <RemoteOutDevice>.
.proc RemoteStatus
    lda RemoteInDevice
    sta DeviceRequestParameters::Device
    lda RemoteOutDevice
    sta UnitRequest::OutputDevice
    lda #1
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

;; Reads a byte from the graphics screen.
;; Out: A = the byte, X = the I/O result
.proc GraphicsRead
    lda GraphicsDevice
    sta DeviceReadParameters::Device
    lda CharacterAddress
    sta DeviceReadParameters::Buffer
    lda CharacterAddress+1
    sta DeviceReadParameters::Buffer+1
    lda #1
    sta DeviceReadParameters::Count
    lda #0
    sta DeviceReadParameters::Count+1
    jsr DeviceRead
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Writes a byte to the graphics screen.
;; In: A = the byte
;; Out: X = the I/O result
.proc GraphicsWrite
    sta Character
    lda GraphicsDevice
    sta DeviceWriteParameters::Device
    lda CharacterAddress
    sta DeviceWriteParameters::Buffer
    lda CharacterAddress+1
    sta DeviceWriteParameters::Buffer+1
    lda #1
    sta DeviceWriteParameters::Count
    lda #0
    sta DeviceWriteParameters::Count+1
    jsr DeviceWrite
    tax
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Resets the graphics screen.
;; Out: X = the I/O result
.proc GraphicsInit
    lda GraphicsDevice
    sta DeviceRequestParameters::Device
    jmp ResetDevice
.endproc

;; The status of the graphics screen: see <UnitRequest>.
.proc GraphicsStatus
    lda GraphicsDevice
    sta DeviceRequestParameters::Device
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc
