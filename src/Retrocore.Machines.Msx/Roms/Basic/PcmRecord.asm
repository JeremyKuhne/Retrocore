; retrocore: style=strict

;; The turbo R's PCM sound: recording, for <Bios::RecordPcm>, and what playing shares with it. It is where the other
;; machines have the cassette's routines, and what is left of those are errors.

;; The CSAVE statement, which a machine without a cassette doesn't have.
;;
;; Errors: Syntax error
.proc CsaveStatement
    JP SyntaxError
.endproc

; retrocore: ignore=keeps -- the counter is read with the other registers
;; Puts a sample out when it is time for it.
;;
;; The counter that <PcmLevel> reads starts again with each sample written, and the sound changes with its next count.
;;
;; In: A = the sample; E' = the counts a sample lasts, 0 for four
;; Out: A = E'
;; Keeps: BC, DE, HL
.proc PlaySample
    OUT [PcmLevel],A
    WaitCount:
    IN A,[PcmLevel]
    OR A
    JR Z,WaitCount
    EXX
    WaitPeriod:
    IN A,[PcmLevel]
    CP E
    JR NZ,WaitPeriod
    EXX
    RET
.endproc

;; Selects the keyboard's row that has the STOP key, whose bit 4 is then in <KeyboardColumns>, 0 while it is down.
;; Interrupts are off when it returns.
;;
;; Keeps: BC, DE, HL
.proc SelectStopRow
    DI
    IN A,[KeyboardRow]
    AND $F0
    ADD A,7
    OUT [KeyboardRow],A
    RET
.endproc

;; Unused.
UnusedPlay:
    .byte 0, 0, 0, 0

;; BSAVE to the cassette, for <BsaveStatement>.
;;
;; Errors: Bad file name
.proc SaveMemoryToTape
    JP BadFileNameError
.endproc

;; Waits for a sound that is as loud as asked, and records from there on: the main part of <RecordSamples>.
;;
;; In: A = the counts a sample lasts, 0 for four; IY's low half = how far from the middle a sample must be; the stack =
;;   A again with negative set for video RAM, then <RecordSamples>'s A, HL, DE and BC, and the processor to go back to
.proc WaitAndRecord
    EXX
    LD E,A
    LD HL,$0C00                         ; H' = <PcmControl> for the microphone, L' = the count to wait for
    EXX
    Wait:
    IN A,[KeyboardColumns]
    AND $10
    JR NZ,CheckLevel                    ; the STOP key is up
    LD A,2

    ;; Drops what <RecordSamples> has on the stack, and fails with the reason in A.
    Fail:
    POP HL
    POP HL
    POP HL
    POP DE
    POP BC
    JP PlaySamples::Fail
    CheckLevel:
    CALL ReadSample
    SUB $80
    JP P,HaveLevel
    NEG
    HaveLevel:
    CP IYL
    JR C,Wait
    LD IYH,1                            ; not 0 for video RAM
    POP AF
    EX AF,AF'
    POP AF
    AND $04                             ; zero' = set to record without packing silence
    EX AF,AF'
    POP HL
    POP DE
    POP BC
    JP P,Record
    CALL SetPcmWrite
    JR Record::Start
.endproc

;; Unused.
UnusedRecord:
    .byte 0, 0

;; BLOAD from the cassette, for <BloadStatement>.
;;
;; Errors: Bad file name
.proc LoadMemoryFromTape
    JP BadFileNameError
.endproc

; retrocore: ignore=keeps:C -- ReadSample changes the other C
;; Measures how far from the middle the converter reads the middle, over four samples.
;;
;; Out: IX = the difference, with a sign, in its low half, for <ReadSample>
;; Keeps: C, IY
.proc MeasureOffset
    EXX
    LD E,1
    LD HL,$0800                         ; bit 2 clear: the reference instead of the filter's sound
    EXX
    LD HL,0
    LD D,H
    LD B,4
    LD IXL,0
    NextSample:
    CALL ReadSample
    LD E,A
    ADD HL,DE
    DJNZ NextSample

    ; HL = the average, rounded.
    INC HL
    INC HL
    SRL H
    RR L
    SRL H
    RR L
    LD A,L
    SUB $80
    LD IXL,A
    RET
.endproc

;; Unused.
UnusedOffset:
    .byte 0

;; The CLOAD statement, which a machine without a cassette doesn't have.
;;
;; Errors: Syntax error
.proc CloadStatement
    JP SyntaxError
.endproc

;; Records PCM sound, for <Bios::RecordPcm>.
;;
;; A sample is 1 to 255, with $80 for the middle. With silence packed, a 0 and a count stand for as many samples of the
;; middle, with 0 for 256.
;;
;; In: A = the speed, 0 to 3 for a sample each 1 to 4 counts of 15.75 kHz, with bit 7 set for video RAM, the level that
;;   starts it in bits 3 to 6, and bit 2 set to pack silence; HL = the first address, with bit 16 in E for video RAM;
;;   BC = the bytes, with bit 16 in D for video RAM
;; Out: carry = set if it stopped early: A = 1 for a speed that this processor can't do, 2 for the STOP key; HL = the
;;   address after the last byte
.proc RecordSamples
    EX AF,AF'
    LD A,$0C                            ; the microphone, through the filter, and no sound
    OUT [PcmControl],A
    LD A,$80
    OUT [PcmLevel],A

    ; The Z80 is too slow: change to the R800, and back at the end.
    CALL Bios::GetProcessor
    PUSH AF
    OR A
    LD A,1
    CALL Z,Bios::ChangeProcessor
    CALL SelectStopRow
    EX AF,AF'
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH AF
    AND $78
    LD IYL,A
    POP AF
    PUSH AF
    AND $83
    INC A                               ; negative = set for video RAM
    RES 7,A
    RES 2,A                             ; 4 is 0 for the counter's two bits
    PUSH AF
    DEC A
    JR NZ,HaveSpeed

    ; 15.75 kHz needs the R800 with the copies of the ROMs in RAM.
    CALL Bios::GetProcessor
    DEC A
    JR NZ,HaveSpeed
    INC A
    JP WaitAndRecord::Fail
    HaveSpeed:
    CALL MeasureOffset
    POP AF
    PUSH AF
    JP WaitAndRecord
.endproc

;; The rest of <WaitAndRecord>: records the samples.
;;
;; In: HL, D, BC = as <RecordSamples> has them; zero' = set to record without packing silence
;; Entry: Start = for video RAM, with its address set and 1 in IY's high half
.proc Record
    LD D,0
    LD IYH,D
    Start:
    EX AF,AF'
    JR Z,NextUnpacked

    NextSample:
    IN A,[KeyboardColumns]
    AND $10
    JR Z,Stopped
    CALL ReadSample
    CheckSilence:
    LD IXH,A
    SUB $7F                             ; $7F to $81 are silence
    CP 3
    JR NC,StoreSample
    LD A,C                              ; for the last byte, a sample is all there is room for
    DEC A
    OR B
    OR D
    JR NZ,CountSilence
    StoreSample:
    LD A,IXH
    StoreLast:
    CALL NextVramByte::StoreByte
    JR NC,NextSample
    Full:
    JP PlaySamples::Finish

    ; Count the samples of silence. After 256 of them, store a 0 and a 0, and go on as with another one.
    CountSilence:
    LD IYL,1
    NextSilent:
    CALL ReadSample
    SUB $7F
    CP 3
    JR NC,SilenceDone
    INC IYL
    JR NZ,NextSilent
    XOR A
    CALL NextVramByte::StoreByte
    XOR A
    CALL NextVramByte::StoreByte
    JR C,Full
    LD A,$80
    JR CheckSilence

    ; One sample of silence is stored as itself, and more as a 0 and their number. Then the sample that ended it.
    SilenceDone:
    ADD A,$7F
    LD IXH,A
    LD A,IYL
    DEC A
    LD A,$80
    JR Z,StoreCount
    XOR A
    CALL NextVramByte::StoreByte
    LD A,IYL
    StoreCount:
    CALL NextVramByte::StoreByte
    JR C,Full
    LD A,IXH
    JR StoreLast

    NextUnpacked:
    IN A,[KeyboardColumns]
    AND $10
    Stopped:
    JP Z,PlaySamples::Stopped
    CALL ReadSample
    CALL NextVramByte::StoreByte
    JR NC,NextUnpacked
    JR Full
.endproc

; retrocore: ignore=keeps -- it works in the other registers
;; Reads a sample when it is time for it.
;;
;; The converter only compares: the sample is held, and each bit from the highest is tried with <PcmLevel> and left set
;; if the sample is above.
;;
;; In: E' = the counts a sample lasts, 0 for four; L' = the count to wait for, unless E' is 0; H' = <PcmControl>; IX's
;;   low half = the converter's offset
;; Out: A = the sample, 1 to 255; L' = the count for the next
;; Keeps: BC, DE, HL, IX, IY
.proc ReadSample
    EXX
    LD A,E
    OR A
    JR NZ,Wait

    ; Four counts are a whole round of the counter: wait for its 0, and then for 1.
    WaitZero:
    IN A,[PcmLevel]
    OR A
    JR NZ,WaitZero
    LD L,1
    Wait:
    IN A,[PcmLevel]
    CP L
    JR NZ,Wait
    ADD A,E
    AND $03
    LD L,A

    LD C,PcmControl
    LD A,H
    OR $10                              ; hold the sample
    OUT [C],A
    LD A,$80
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit7
    AND $7F
    Bit7:
    OR $40
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit6
    AND $BF
    Bit6:
    OR $20
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit5
    AND $DF
    Bit5:
    OR $10
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit4
    AND $EF
    Bit4:
    OR $08
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit3
    AND $F7
    Bit3:
    OR $04
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit2
    AND $FB
    Bit2:
    OR $02
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit1
    AND $FD
    Bit1:
    OR $01
    OUT [PcmLevel],A
    IN [C]                              ; negative = set if the sample is above the level
    JP M,Bit0
    AND $FE
    Bit0:
    OUT [C],H                           ; follow the sound again

    ; Take the offset off, and keep the result from 1 to 255.
    LD C,IXL
    BIT 7,C
    JR NZ,OffsetBelow
    SUB C
    JR NC,NotZero
    LD A,1
    EXX
    RET
    OffsetBelow:
    SUB C
    JR C,NotZero
    LD A,255
    EXX
    RET
    NotZero:
    SUB 1                               ; a 0 becomes 1
    ADC A,1
    EXX
    RET
.endproc

;; Unused.
UnusedSample:
    .byte 0
