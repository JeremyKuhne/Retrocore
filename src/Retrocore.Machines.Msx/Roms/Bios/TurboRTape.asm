; retrocore: style=strict

; The turbo R has no cassette, and this is where the others have its routines.

;; What the cassette's entries do: they fail.
;; Out: carry = set
.proc NoCassette
    SCF
    RET
.endproc

;; Plays PCM sound from memory: <PlaySamples>. Interrupts are on when it returns.
;; In: A = the speed, 0 to 3 for 15.75 kHz to 3.9 kHz, with bit 7 set for video RAM; HL = the first byte; BC = the bytes
;; Out: carry = set if the STOP key ended it, with A = 2; HL = the address after the last byte
.proc PlayPcm
    LD IX,PlaySamples
    Call:
    CALL CallBasic
    EI
    RET
.endproc

;; Records PCM sound in memory: <RecordSamples>.
;; In: A = as <PlayPcm> takes it, with the level that starts it in bits 3 to 6, and bit 2 set to pack silence; HL, BC =
;;   as there
;; Out: carry = set if it stopped early: A = 1 for a speed that this processor can't do, 2 for the STOP key; HL = the
;;   address after the last byte
.proc RecordPcm
    LD IX,RecordSamples
    JR PlayPcm::Call
.endproc

;; Reads a touch pad for <TouchPad> with the Z80, for the time that takes, and goes back to the processor that ran.
;; In: A = 0 to 7, as <TouchPad> takes it
;; Out: A = as <TouchPad> gives it
.proc ReadPadOnZ80
    PUSH AF
    CALL GetProcessor
    LD L,A
    OR A
    LD A,0                              ; the Z80, and leave the light
    CALL NZ,ChangeProcessor
    POP AF
    PUSH HL
    CP 4
    LD DE,$0CEC
    CALL TouchPad::OnZ80
    POP HL
    PUSH AF
    LD A,L
    CALL ChangeProcessor
    POP AF
    RET
.endproc

;; Reads the video chip's status for the interrupt, and waits while the PAUSE key has the machine paused, which stops
;; the Z80 but not the R800.
;; Out: A = the status; negative = set if the video chip asked
.proc ReadInterruptStatus
    IN A,[VdpControl]
    AND A
    EX AF,AF'
    IN A,[PauseControl]
    RRCA
    JR NC,Done

    ; Paused: show its light, and mute the sound.
    LD A,[PauseSettings]
    OR $01
    OUT [PauseControl],A
    LD A,$01
    OUT [PcmControl],A
    Wait:
    IN A,[PauseControl]
    RRCA
    JR C,Wait
    LD A,[PauseSettings]
    OUT [PauseControl],A
    LD A,$03
    OUT [PcmControl],A
    Done:
    EX AF,AF'
    JP Interrupt::StatusRead
.endproc

;; Unused.
UnusedCassette:
    .res 276, $00
