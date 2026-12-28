; retrocore: style=strict

;; The picture between a program's interrupts, and the keyboard, which is read between two pictures.

;; Goes to the next byte that <SaveStatement> or <LoadStatement> has to do, or, after the last one, ends the statement.
;; In: HL = the byte's address
;; Out: HL = the next one's
.proc AdvanceOnTape
    INC HL
    EX DE,HL                            ; DE = the address
    LD HL,[EditLine]
    SCF
    SBC HL,DE
    EX DE,HL                            ; HL = the address again
    RET NC
    POP HL                              ; drops the return address: all is done
.endproc

;; Goes back to SLOW, if that is wanted and the machine can do it.
;;
;; A ZX80 with this ROM can't: it has no NMIs. The routine counts them for a moment to find out.
;; Also: SLOW_FAST (ZX81ROM)
.proc RestoreSpeed
    LD HL,DisplayFlags
    LD A,[HL]
    RLA                                 ; compares <SLOW_WANTED> with <SLOW_NOW>, by its place in the byte
    XOR [HL]
    RLA
    RET NC                              ; they are the same
    LD A,$7F                            ; the first NMI makes it negative
    EX AF,AF'
    LD B,17                             ; longer than a line of the picture
    OUT [KeyboardPort],A                ; starts the NMIs
    ;; Also: LOOP_11 (ZX81ROM)
    Wait:
    DJNZ Wait
    OUT [FastPort],A                    ; and stops them
    EX AF,AF'
    RLA                                 ; carry = set if there was one
    JR NC,OnlyFast
    SET SLOW_NOW,[HL]
    PUSH AF                             ; the registers that <EndBorder> takes back
    PUSH BC
    PUSH DE
    PUSH HL
    JR ShowPictures
    ;; Also: NO_SLOW (ZX81ROM)
    OnlyFast:
    RES SLOW_WANTED,[HL]
    RET
.endproc

;; Makes pictures, and reads the keyboard before each. In SLOW, it goes on with the program as soon as the first border
;; starts.
;;
;; In FAST it returns when a key is pressed; in SLOW that only sets <KEY_PRESSED>. In both it returns when
;; <FrameCounter> has counted down for PAUSE.
;; Also: DISPLAY_1 (ZX81ROM)
.proc ShowPictures
    LD HL,[FrameCounter]
    DEC HL
    ;; The high bit of <FrameCounter> isn't part of the count: it is set but for a PAUSE.
    ;; Also: DISPLAY_P (ZX81ROM)
    CountFrame:
    LD A,$7F
    AND H
    OR L
    LD A,H
    JR NZ,Counting                      ; the count isn't over
    RLA                                 ; carry = the count's own high bit, 0 at the end of a PAUSE
    JR StoreCount
    ;; Also: ANOTHER (ZX81ROM)
    Counting:
    LD B,[HL]                           ; only takes time
    SCF
    ;; Also: OVER_NC (ZX81ROM)
    StoreCount:
    LD H,A
    LD [FrameCounter],HL
    RET NC                              ; the PAUSE is over
    ;; Also: DISPLAY_2 (ZX81ROM)
    ReadKeys:
    CALL ReadKeyboard
    LD BC,[LastKey]
    LD [LastKey],HL                     ; HL = the keys that are down
    LD A,B                              ; $FF, no key, becomes 1
    ADD A,2                             ; sets carry for no key
    SBC HL,BC                           ; HL = 0 if they are the same as last time
    LD A,[Debounce]
    OR H                                ; and no key is waited for to go up
    OR L
    LD E,B
    LD B,11
    LD HL,DisplayFlags
    RES KEY_PRESSED,[HL]
    JR NZ,SetDebounce
    BIT SLOW_NOW,[HL]
    SET KEY_PRESSED,[HL]
    RET Z                               ; in FAST, back to what waits for a key
    DEC B
    NOP                                 ; takes the time of the way without a key
    SCF
    ;; Also: NO_KEY (ZX81ROM)
    SetDebounce:
    LD HL,Debounce
    CCF                                 ; carry = set when there is no new key
    RL B                                ; B = the time that is left, so that every way takes as long
    ;; Also: LOOP_B (ZX81ROM)
    Wait:
    DJNZ Wait
    LD B,[HL]
    LD A,E
    CP $FE                              ; carry = set if a key is down
    SBC A,A
    LD B,%11111
    OR [HL]
    AND B
    RRA                                 ; a bit goes out of <Debounce> with each picture without a key
    LD [HL],A
    OUT [TapePort],A                    ; ends the vertical pulse, which reading the keyboard started
    LD HL,[DisplayFile]                 ; the first line is a <NEWLINE> alone
    SET 7,H                             ; the copy of the text that the ULA shows
    CALL MakeBorder                     ; the top border
    LD A,R                              ; only takes time
    LD BC,25*256+1                      ; the first <NEWLINE> has one line of dots, and 24 lines of text follow
    LD A,$F5
    CALL RunText
    DEC HL                              ; HL = the last <NEWLINE>
    CALL MakeBorder                     ; the bottom border
    JP ShowPictures
.endproc

;; Makes a border, and goes on where it was called from when it is over.
;; In: HL = the address, in the copy from $C000, of a <NEWLINE>
;; Also: DISPLAY_3 (ZX81ROM)
.proc MakeBorder
    POP IX                              ; IX = where the picture goes on
    LD C,[IY+MarginLines-ErrorNumber]
    BIT SLOW_NOW,[IY+DisplayFlags-ErrorNumber]
    JR Z,WithoutProgram
    LD A,C
    NEG
    INC A
    EX AF,AF'                           ; AF' counts the lines, for <Nmi>
    OUT [KeyboardPort],A                ; starts the NMIs
    ;; Goes on with the program, while <Nmi> counts.
    EndBorder:
    POP HL
    POP DE
    POP BC
    POP AF
    RET
    ;; Also: DISPLAY_4 (ZX81ROM)
    WithoutProgram:
    LD A,$FC
    LD B,1                              ; one line of text, of C lines of dots
    CALL RunText
    DEC HL
    EX [SP],HL                          ; these two only take time
    EX [SP],HL
    JP [IX]
.endproc

;; Runs lines of the picture's text. The `RET` of <Interrupt> ends them.
;; In: A = the refresh address at the start, which says when the first line ends; HL = the text; B = its lines; C = the
;; lines of dots of the first one
;; Also: DISPLAY_5 (ZX81ROM)
.proc RunText
    LD R,A
    LD A,$DD                            ; the refresh address for the lines after the first
    EI
    JP [HL]
.endproc

;; Reads the keyboard, which also starts the picture's vertical pulse, and whether the television has 50 or 60 pictures
;; a second.
;; Out: L = the half rows with a key down, 0 for one; H = the keys' places in them, 0 for one, from bit 1 on, with SHIFT
;; in bit 0; <MarginLines> = the lines of a border
;; Also: KEYBOARD (ZX81ROM)
.proc ReadKeyboard
    LD HL,$FFFF
    LD BC,$FEFE                         ; the first half row, with SHIFT
    IN A,[C]
    OR 1                                ; SHIFT comes later
    ;; Also: EACH_LINE (ZX81ROM)
    NextRow:
    OR %11100000                        ; the bits without a key
    LD D,A
    CPL
    CP 1
    SBC A,A                             ; $FF if no key of the row is down
    OR B                                ; B has a 0 for the row
    AND L
    LD L,A
    LD A,H                              ; the places of all rows together
    AND D
    LD H,A
    RLC B
    IN A,[C]                            ; the next row, and after the eighth the first again
    JR C,NextRow
    RRA                                 ; carry = SHIFT
    RL H
    RLA
    RLA
    RLA                                 ; carry = the port's bit 6: 50 pictures a second
    SBC A,A
    AND $18
    ADD A,31                            ; 31 lines, or 55 with 50 pictures a second
    LD [MarginLines],A
    RET
.endproc

;; Stops a picture that is made in SLOW, for what needs the time. <RestoreSpeed> goes back.
;; Keeps: B, C, DE, HL
;; Also: SET_FAST (ZX81ROM)
.proc SetFast
    BIT SLOW_NOW,[IY+DisplayFlags-ErrorNumber]
    RET Z
    HALT                                ; waits for an NMI, so that this isn't in the middle of the text
    OUT [FastPort],A                    ; stops the NMIs
    RES SLOW_NOW,[IY+DisplayFlags-ErrorNumber]
    RET
.endproc
