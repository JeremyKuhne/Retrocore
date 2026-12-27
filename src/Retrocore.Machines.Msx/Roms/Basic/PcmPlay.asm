; retrocore: style=strict

;; The turbo R's PCM sound: playing, for <Bios::PlayPcm>, and the bytes' addresses, which recording needs too.

;; Plays PCM sound, for <Bios::PlayPcm>.
;;
;; A 0 and a count stand for as many samples of silence, 256 for a count of 0; any other byte is a sample.
;; Interrupts are on when it returns.
;;
;; In: A = the speed, 0 to 3 for a sample each 1 to 4 counts of 15.75 kHz, with bit 7 set for video RAM; HL = the first
;;   address, with bit 16 in E for video RAM; BC = the bytes, with bit 16 in D for video RAM
;; Out: carry = set if the STOP key ended it, with A = 2; HL = the address after the last byte
;; Entry: Finish = ends it, with the processor to go back to on the stack
;; Entry: Stopped = as Finish, for the STOP key
;; Entry: Fail = as Finish, with the reason in A
.proc PlaySamples
    CALL ResetSound
    EX AF,AF'

    ; The Z80 is too slow: change to the R800, and back at the end.
    CALL Bios::GetProcessor
    PUSH AF
    OR A
    LD A,1
    CALL Z,Bios::ChangeProcessor
    CALL SelectStopRow
    EX AF,AF'
    INC A                               ; negative = set for video RAM
    RES 7,A
    RES 2,A                             ; 4 is 0 for the counter's two bits
    EXX
    LD E,A
    EXX
    JP M,PlayVideoRam

    NextByte:
    IN A,[KeyboardColumns]
    AND $10
    JR Z,Stopped
    LD A,[HL]
    INC HL
    OR A
    JR Z,Silence
    CALL PlaySample
    CountByte:
    DEC BC
    LD A,B
    OR C
    JR NZ,NextByte
    Finish:
    OR A                                ; carry = clear
    HaveResult:
    EX AF,AF'
    POP AF
    OR A
    CALL Z,Bios::ChangeProcessor

    ;; Turns the converter to its middle and the machine's sound on.
    EndSound:
    LD A,$80
    OUT [PcmLevel],A
    LD A,$03
    OUT [PcmControl],A
    EX AF,AF'
    EI
    RET

    ;; Does so with nothing to give back. Interrupts are on when it returns.
    ;; Keeps: BC, DE, HL
    ResetSound:
    EX AF,AF'
    JR EndSound
    Stopped:
    LD A,2
    Fail:
    SCF
    JR HaveResult

    ; A 0 that is the last byte has no count.
    Silence:
    DEC BC
    LD A,C
    OR B
    JR Z,Finish
    PUSH BC
    LD B,[HL]
    INC HL
    CALL PlaySilence
    POP BC
    JR CountByte
.endproc

;; Plays from video RAM, for <PlaySamples>.
;;
;; In: HL, DE, BC = as there
.proc PlayVideoRam
    CALL SetPcmRead
    NextByte:
    IN A,[KeyboardColumns]
    AND $10
    JR Z,PlaySamples::Stopped
    IN A,[VdpData]
    OR A
    JR Z,Silence
    CALL PlaySample
    CountByte:
    CALL NextVramByte
    JR NC,NextByte
    JR PlaySamples::Finish
    Silence:
    CALL NextVramByte
    JR C,PlaySamples::Finish
    PUSH BC
    IN A,[VdpData]
    LD B,A
    CALL PlaySilence
    POP BC
    JR CountByte
.endproc

;; Plays silence.
;;
;; In: B = the samples, 0 for 256; E' = as <PlaySample> takes it
;; Out: B = 0
;; Keeps: C, DE, HL
.proc PlaySilence
    LD A,$80
    CALL PlaySample
    DJNZ PlaySilence
    RET
.endproc

;; Goes on to the next byte of video RAM that is played, and sets its address again every 256 bytes.
;;
;; In: HL = the address, with bit 16 in E; BC = the bytes left, with bit 16 in D
;; Out: HL, E, BC, D = those for the next; carry = set if there is none
.proc NextVramByte
    INC HL
    LD A,L
    OR A
    JR NZ,CountDown
    OR H
    JR NZ,SetAddress
    INC E
    SetAddress:
    CALL SetPcmRead
    JR CountDown

    ;; Stores a byte that is recorded.
    ;; In: A = the byte; IYH = 0 for RAM, and not for video RAM, whose address is set; HL = the address in RAM; BC, D =
    ;;   the bytes left
    ;; Out: HL, BC, D = those for the next; carry = set if there is none
    StoreByte:
    INC IYH
    DEC IYH
    JR NZ,InVideoRam
    LD [HL],A
    .byte $C2                           ; JP NZ,nn: skips the next two bytes
    InVideoRam:
    OUT [VdpData],A
    INC HL

    ; D and BC are one number.
    CountDown:
    DEC D
    LD A,B
    OR C
    DEC BC
    RET Z                               ; BC was 0: borrowed from D
    INC D
    LD A,B
    OR C
    OR D
    RET NZ
    SCF
    RET
.endproc

;; Sets the video chip to write from an address on.
;;
;; In: HL = the address, with bit 16 in E
;; Keeps: BC, DE, HL
.proc SetPcmWrite
    LD A,H
    AND $3F
    OR $40
    JR SetPcmRead::HaveHigh
.endproc

;; Sets the video chip to read from an address on.
;;
;; In: HL = the address, with bit 16 in E
;; Keeps: BC, DE, HL
.proc SetPcmRead
    LD A,H
    AND $3F
    HaveHigh:
    PUSH AF
    LD A,H
    AND $C0
    OR E
    RLCA
    RLCA
    OUT [VdpControl],A                  ; bits 14 to 16, to register 14
    LD A,$80 | 14
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    POP AF
    OUT [VdpControl],A
    RET
.endproc

;; Unused.
UnusedPcm:
    .byte 0
