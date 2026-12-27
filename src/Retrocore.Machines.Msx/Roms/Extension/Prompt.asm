; retrocore: style=strict

;; BASIC's prompt, which the clock's memory may have.

;; Shows BASIC's prompt: "Ok", or <SetPrompt>'s text.
.proc ShowPrompt
    CALL StartNewLine
    CALL SelectTextBlock
    CALL ReadFirstClock
    CP CLOCK_TEXT_PROMPT
    LD HL,Basic::ReadyMessage
    JP NZ,PrintText
    NextCharacter:
    CALL ReadNextClockByte
    JR Z,NewLine
    RST $18
    LD A,B
    CP 13
    JR C,NextCharacter
    NewLine:
    JP PrintNewLine
.endproc
