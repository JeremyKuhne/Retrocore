; retrocore: style=strict
; Copyright (c) 2026 Jeremy W Kuhne
; SPDX-License-Identifier: MIT
; See LICENSE file in the project root for full license information

; The boot sector of a disk that turns the printer's paper to the top of a page, then starts the disk in slot 6.
;
; The Print Shop prints pages of exactly 11 inches and wants the print head at the paper's perforation when it starts
; (The Print Shop's manual, "Test Paper Position"). Retrocore's paper starts half an inch further on, as one loads it
; to print text, so this feeds the rest of the first sheet. The first sheet stays blank.

.cpu Mos6502

; What the disk has to match.

;; The slot of the card with the printer.
PRINTER_SLOT = 1

;; The lines from where the paper starts to the next perforation: 10.5 inches, at the printer's 6 lines to the inch.
PAPER_LINES = 63

;; The Apple II's carriage return, with its high bit set.
RETURN = $8D

; The machine.

;; How many lines are left to feed.
LinesLeft = $06

;; The motor switch of the disk drive in slot 7, which this disk is in: a read turns it off.
MotorOff = $C0F8

;; The boot ROM of the Disk II controller in slot 6.
DiskBoot = $C600

;; Clears the screen.
;; Also: HOME (A2RM78)
Home = $FC58

;; Prints a character through the output hook.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78)
CharacterOut = $FDED

;; Has the output hook print on the screen again.
;; Also: SETVID (A2RM78)
SetScreen = $FE93

;; Has the output hook print through the card in a slot, as BASIC's PR# does.
;; In: A = the slot
;; Also: OUTPORT (A2RM78)
SetOutput = $FE95

.org $0800

    ; The controller's ROM loads as many sectors as the first byte says, and jumps to the second.
    .byte 1

;; Says what happens, feeds the paper, and starts the disk in slot 6.
.proc AlignPaper
    bit MotorOff
    jsr SetScreen
    jsr Home
    ldx #0
    NextCharacter:
    lda Message,x
    beq Feed
    jsr CharacterOut
    inx
    bne NextCharacter

    Feed:
    lda #PAPER_LINES
    sta LinesLeft
    lda #PRINTER_SLOT
    jsr SetOutput
    NextLine:
    lda #RETURN
    jsr CharacterOut
    dec LinesLeft
    bne NextLine

    jsr SetScreen
    jmp DiskBoot
.endproc

;; What the screen says while the paper moves, up to a zero.
Message:
    .hiascii "TURNING THE PAPER TO THE TOP OF A PAGE"
    .byte RETURN, 0

.assert * <= $0900, "The boot sector has 256 bytes."
