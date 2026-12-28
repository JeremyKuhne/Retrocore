; retrocore: style=strict

;; The picture, and the keyboard, which is read between two pictures.
;;
;; The Z80 makes the picture itself, so there is one only while BASIC waits for a key. While it waits, some of BASIC's
;; variables have another use: <Debounce>, <LastKey> and <MarginLines>.

;; Makes pictures, from the lower border of one on, until a key is down.
;;
;; A key counts when two pictures in a row have it, and after the one before it was up for some pictures, one for each
;; bit that is left in <Debounce>.
;; Out: C = the keyboard's half rows, bit 0 for A8 to bit 7 for A15, with a 0 for each that has a key down; B = the
;; keys, a 0 in bits 1 to 5 for one that is down, and in bit 0 for SHIFT; DE = 0
.proc ShowPictures
    CALL ShowText
    ;; Starts with the vertical pulse.
    FirstPicture:
    LD B,8
    Wait:
    DJNZ Wait                           ; only takes time
    LD HL,[FrameCounter]
    INC HL
    LD [FrameCounter],HL
    LD HL,$FFFF                         ; no key
    LD B,$FE                            ; the first half row, with SHIFT in bit 0
    LD C,B                              ; C = the port, <KeyboardPort>
    IN A,[C]
    OR 1                                ; leaves SHIFT out
    NextRow:
    OR $E0                              ; bits 0 to 4 are the keys
    LD D,A
    CPL                                 ; A = 0 if there is no key
    CP 1
    SBC A,A                             ; A = $FF for none
    OR B                                ; the row's place, if there is one
    AND L
    LD L,A
    LD A,H
    AND D
    LD H,A
    RLC B
    IN A,[C]                            ; this starts the vertical pulse too
    JR C,NextRow                        ; the 0 has not left B yet
    RRA                                 ; bit 0 of the first half row is SHIFT
    RL H                                ; to bit 0 of H
    RLA                                 ; bit 6, which is 0 for 60 pictures a second
    RLA
    RLA
    SBC A,A
    AND MARGIN_50-MARGIN_60
    ADD A,MARGIN_60
    LD [MarginLines],A
    LD BC,[LastKey]                     ; BC = the keys of the picture before
    LD [LastKey],HL
    LD A,B
    ADD A,-$FE & $FF                    ; carry = set if there was none, but for SHIFT; then the two always differ
    SBC HL,BC
    EX DE,HL                            ; DE = 0 if they are the same
    LD HL,Debounce
    LD A,[HL]
    OR D
    OR E
    RET Z                               ; the same key, and the wait is over
    LD A,B
    CP $FE
    SBC A,A                             ; A = $FF if there was a key
    LD B,DEBOUNCE                       ; a bit for each picture to wait
    OR [HL]
    AND B
    RRA                                 ; one less, unless there was a key
    LD [HL],A
    DEC B
    Delay:
    DJNZ Delay
    OUT [TapePort],A                    ; ends the vertical pulse
    LD A,-20 & $FF                      ; the refresh address for the upper border
    LD B,TEXT_LINES+1                   ; and the empty line that the text starts with, which is the border
    LD HL,[DisplayFile]
    SET 7,H                             ; the copy that is shown
    CALL ShowText
    LD A,-13 & $FF
    INC B                               ; B = 1, for the lower border
    DEC HL                              ; the last <NEWLINE>
    DEC [IY+MarginLines-ErrorNumber]    ; the lower border is a line shorter
    JR ShowPictures
.endproc

;; Runs the screen's text, which makes a part of the picture.
;;
;; It returns by <Interrupt>, after the last line.
;; In: HL = the text's shown copy; A = the refresh address for its first line; B = the lines of text; MarginLines = the
;; lines of dots of the first one
.proc ShowText
    LD C,[IY+MarginLines-ErrorNumber]
    LD R,A
    LD A,-35 & $FF                      ; the refresh address for the lines that follow, as <Interrupt> has it
    EI
    JP [HL]
.endproc
