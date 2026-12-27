; retrocore: style=strict

; Small services of the BIOS. An MSX2 and after has them earlier in the ROM.

;; Reads a row of the keyboard.
;; Interrupts are on when it returns.
;; In: A = the row
;; Out: A = 0 for each key that is down
;; Keeps: B, DE, HL
.proc ReadKeyRow
    LD C,A
    DI
    IN A,[KeyboardRow]
    AND $F0
    ADD A,C
    OUT [KeyboardRow],A
    .if MODEL >= MODEL_NMS8250
    EI
    .endif
    IN A,[KeyboardColumns]
    .if MODEL < MODEL_NMS8250
    EI
    .endif
    RET
.endproc

;; Asks whether output goes to a file.
;; Out: zero = clear if so
;; Keeps: BC, DE, HL
.proc IsFileOutput
    CALL HookIsFileOutput
    PUSH HL
    LD HL,[CurrentFile]
    LD A,L
    OR H
    POP HL
    RET
.endproc

;; Compares HL and DE.
;; Out: zero = set if they are equal; carry = set if HL is less than DE
;; Keeps: BC, DE, HL
.proc CompareWords
    LD A,H
    SUB D
    RET NZ
    LD A,L
    SUB E
    RET
.endproc

;; Finds a voice's control block, past its counter.
;; In: A = the voice, 0 to 2
;; Out: HL = the address of its <Voice::STRING_LENGTH>
;; Keeps: BC, DE
.proc VoiceBuffer
    LD L,Voice::STRING_LENGTH
    JR VoiceFieldOf
.endproc

;; Finds a place in the control block of the voice `PLAY` works on.
;; In: L = the place's offset
;; Out: HL = its address
;; Keeps: BC, DE
.proc VoiceField
    LD A,[PlayVoice]
.endproc

;; Finds a place in a voice's control block.
;; In: A = the voice, 0 to 2; L = the place's offset
;; Out: HL = its address
;; Keeps: BC, DE
.proc VoiceFieldOf
    PUSH DE
    LD DE,VoiceA
    LD H,0
    ADD HL,DE
    OR A
    JR Z,Found
    LD DE,VoiceB-VoiceA
    NextVoice:
    ADD HL,DE
    DEC A
    JR NZ,NextVoice
    Found:
    POP DE
    RET
.endproc
