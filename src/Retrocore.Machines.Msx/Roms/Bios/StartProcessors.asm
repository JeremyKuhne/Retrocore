; retrocore: style=strict

;; Starts a turbo R after a reset, on whichever processor it is.
;;
;; After power on the Z80 silences the PCM sound and starts the R800, which comes here too, and goes back to the Z80 at
;; once: from then on each can go on where it left off. Any other reset only makes sure of the Z80.
.proc StartProcessors
    NOP
    IN A,[ResetStatus]
    BIT 7,A                             ; set if the computer had started
    JR Z,PowerOn
    LD A,$80                            ; the Z80, with the light
    CALL ChangeProcessor
    DI
    JR ToStart

    ; Bit 5 is the Z80's note to the R800.
    PowerOn:
    BIT 5,A
    JR NZ,StartR800
    OR $20
    OUT [ResetStatus],A
    LD A,$80
    OUT [PcmLevel],A
    LD A,$03
    OUT [PcmControl],A
    DEC A
    OUT [PauseControl],A                ; the PAUSE key may stop the Z80
    LD A,6
    OUT [SystemSelect],A
    LD HL,ProcessorModes+2              ; the R800 with the ROMs, and then the Z80
    LD BC,2 << 8 | SystemData
    OTIR
    ToStart:
    JP Start

    ; The R800's own start: to the Z80, whose registers aren't on a stack but in place.
    StartR800:
    IM 1
    XOR A
    JP ChangeProcessor::Switch
.endproc
