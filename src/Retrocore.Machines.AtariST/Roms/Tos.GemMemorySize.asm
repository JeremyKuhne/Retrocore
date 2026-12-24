; retrocore: style=strict
;; TOS: THE SIZE OF THE AES'S MEMORY
;;
;; How much of the AES's memory its start clears. Tos.AesStart.asm has the start, and Tos.EarlyAesStart.asm that of
;; TOS 1.00 and 1.02.

;; Tells how many words of the AES's memory to clear, less 1. That is one more than <GemData> has.
;; Out: d0 = the number, a word
.proc MeasureGemMemory
    link a6,#-4
    move.w #(GemMemory::WINDOWS + GEM_WINDOWS * WindowRecord::SIZE) >> 1,d0
    ReturnGem 0
.endproc
