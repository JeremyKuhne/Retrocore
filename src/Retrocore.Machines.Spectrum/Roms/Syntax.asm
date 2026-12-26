; retrocore: style=strict

;; The syntax of the statements: for each keyword the kinds of operands, as <SyntaxClass> has them, and the characters
;; between them, and the routine that runs it. INK and the other colors, LET and the tape's statements have no routine
;; here: their last operand's kind does it all.

;; The keywords' entries in the table that follows, from <Token::DEF_FN> on, each as the distance to it from here.
SyntaxOffsets:
    .byte DefFnSyntax - *
    .byte CatSyntax - *
    .byte FormatSyntax - *
    .byte MoveSyntax - *
    .byte EraseSyntax - *
    .byte OpenSyntax - *
    .byte CloseSyntax - *
    .byte MergeSyntax - *
    .byte VerifySyntax - *
    .byte BeepSyntax - *
    .byte CircleSyntax - *
    .byte InkSyntax - *
    .byte PaperSyntax - *
    .byte FlashSyntax - *
    .byte BrightSyntax - *
    .byte InverseSyntax - *
    .byte OverSyntax - *
    .byte OutSyntax - *
    .byte LprintSyntax - *
    .byte LlistSyntax - *
    .byte StopSyntax - *
    .byte ReadSyntax - *
    .byte DataSyntax - *
    .byte RestoreSyntax - *
    .byte NewSyntax - *
    .byte BorderSyntax - *
    .byte ContinueSyntax - *
    .byte DimSyntax - *
    .byte RemSyntax - *
    .byte ForSyntax - *
    .byte GoToSyntax - *
    .byte GoSubSyntax - *
    .byte InputSyntax - *
    .byte LoadSyntax - *
    .byte ListSyntax - *
    .byte LetSyntax - *
    .byte PauseSyntax - *
    .byte NextSyntax - *
    .byte PokeSyntax - *
    .byte PrintSyntax - *
    .byte PlotSyntax - *
    .byte RunSyntax - *
    .byte SaveSyntax - *
    .byte RandomizeSyntax - *
    .byte IfSyntax - *
    .byte ClsSyntax - *
    .byte DrawSyntax - *
    .byte ClearSyntax - *
    .byte ReturnSyntax - *
    .byte CopySyntax - *

;; The syntax of LET.
;; Also: P_LET (SPECROM)
LetSyntax:
    .byte SyntaxClass::VARIABLE, '=', SyntaxClass::EXPRESSION

;; The syntax of GO TO.
;; Also: P_GO_TO (SPECROM)
GoToSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word GoToStatement

;; The syntax of IF.
;; Also: P_IF (SPECROM)
IfSyntax:
    .byte SyntaxClass::NUMBER, Token::THEN, SyntaxClass::SPECIAL
    .word IfStatement

;; The syntax of GO SUB.
;; Also: P_GO_SUB (SPECROM)
GoSubSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word GoSubStatement

;; The syntax of STOP.
;; Also: P_STOP (SPECROM)
StopSyntax:
    .byte SyntaxClass::NONE
    .word StopStatement

;; The syntax of RETURN.
;; Also: P_RETURN (SPECROM)
ReturnSyntax:
    .byte SyntaxClass::NONE
    .word ReturnStatement

;; The syntax of FOR.
;; Also: P_FOR (SPECROM)
ForSyntax:
    .byte SyntaxClass::LETTER, '=', SyntaxClass::NUMBER, Token::TO, SyntaxClass::NUMBER, SyntaxClass::SPECIAL
    .word ForStatement

;; The syntax of NEXT.
;; Also: P_NEXT (SPECROM)
NextSyntax:
    .byte SyntaxClass::LETTER, SyntaxClass::NONE
    .word NextLoop

;; The syntax of PRINT.
;; Also: P_PRINT (SPECROM)
PrintSyntax:
    .byte SyntaxClass::SPECIAL
    .word PrintStatement

;; The syntax of INPUT.
;; Also: P_INPUT (SPECROM)
InputSyntax:
    .byte SyntaxClass::SPECIAL
    .word InputStatement

;; The syntax of DIM.
;; Also: P_DIM (SPECROM)
DimSyntax:
    .byte SyntaxClass::SPECIAL
    .word DimStatement

;; The syntax of REM.
;; Also: P_REM (SPECROM)
RemSyntax:
    .byte SyntaxClass::SPECIAL
    .word RemStatement

;; The syntax of NEW.
;; Also: P_NEW (SPECROM)
NewSyntax:
    .byte SyntaxClass::NONE
    .word New

;; The syntax of RUN.
;; Also: P_RUN (SPECROM)
RunSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RunStatement

;; The syntax of LIST.
;; Also: P_LIST (SPECROM)
ListSyntax:
    .byte SyntaxClass::SPECIAL
    .word ListStatement

;; The syntax of POKE.
;; Also: P_POKE (SPECROM)
PokeSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word PokeStatement

;; The syntax of RANDOMIZE.
;; Also: P_RANDOM (SPECROM)
RandomizeSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RandomizeStatement

;; The syntax of CONTINUE.
;; Also: P_CONT (SPECROM)
ContinueSyntax:
    .byte SyntaxClass::NONE
    .word ContinueProgram

;; The syntax of CLEAR.
;; Also: P_CLEAR (SPECROM)
ClearSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word ClearStatement

;; The syntax of CLS.
;; Also: P_CLS (SPECROM)
ClsSyntax:
    .byte SyntaxClass::NONE
    .word ClearScreen

;; The syntax of PLOT.
;; Also: P_PLOT (SPECROM)
PlotSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::NONE
    .word PlotStatement

;; The syntax of PAUSE.
;; Also: P_PAUSE (SPECROM)
PauseSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word PauseStatement

;; The syntax of READ.
;; Also: P_READ (SPECROM)
ReadSyntax:
    .byte SyntaxClass::SPECIAL
    .word ReadStatement::Start

;; The syntax of DATA.
;; Also: P_DATA (SPECROM)
DataSyntax:
    .byte SyntaxClass::SPECIAL
    .word DataStatement

;; The syntax of RESTORE.
;; Also: P_RESTORE (SPECROM)
RestoreSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RestoreStatement

;; The syntax of DRAW.
;; Also: P_DRAW (SPECROM)
DrawSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::SPECIAL
    .word DrawStatement

;; The syntax of COPY.
;; Also: P_COPY (SPECROM)
CopySyntax:
    .byte SyntaxClass::NONE
    .word CopyScreen

;; The syntax of LPRINT.
;; Also: P_LPRINT (SPECROM)
LprintSyntax:
    .byte SyntaxClass::SPECIAL
    .word LprintStatement

;; The syntax of LLIST.
;; Also: P_LLIST (SPECROM)
LlistSyntax:
    .byte SyntaxClass::SPECIAL
    .word LlistStatement

;; The syntax of SAVE.
;; Also: P_SAVE (SPECROM)
SaveSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of LOAD.
;; Also: P_LOAD (SPECROM)
LoadSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of VERIFY.
;; Also: P_VERIFY (SPECROM)
VerifySyntax:
    .byte SyntaxClass::TAPE

;; The syntax of MERGE.
;; Also: P_MERGE (SPECROM)
MergeSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of BEEP.
;; Also: P_BEEP (SPECROM)
BeepSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word BeepStatement

;; The syntax of CIRCLE.
;; Also: P_CIRCLE (SPECROM)
CircleSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::SPECIAL
    .word CircleStatement

;; The syntax of INK.
;; Also: P_INK (SPECROM)
InkSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of PAPER.
;; Also: P_PAPER (SPECROM)
PaperSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of FLASH.
;; Also: P_FLASH (SPECROM)
FlashSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of BRIGHT.
;; Also: P_BRIGHT (SPECROM)
BrightSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of INVERSE.
;; Also: P_INVERSE (SPECROM)
InverseSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of OVER.
;; Also: P_OVER (SPECROM)
OverSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of OUT.
;; Also: P_OUT (SPECROM)
OutSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word OutStatement

;; The syntax of BORDER.
;; Also: P_BORDER (SPECROM)
BorderSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word BorderStatement

;; The syntax of DEF FN.
;; Also: P_DEF_FN (SPECROM)
DefFnSyntax:
    .byte SyntaxClass::SPECIAL
    .word DefFnStatement

;; The syntax of OPEN #.
;; Also: P_OPEN (SPECROM)
OpenSyntax:
    .byte SyntaxClass::NUMBER, ',', SyntaxClass::STRING, SyntaxClass::NONE
    .word OpenStatement

;; The syntax of CLOSE #.
;; Also: P_CLOSE (SPECROM)
CloseSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word CloseStatement

;; The syntax of FORMAT.
;; Also: P_FORMAT (SPECROM)
FormatSyntax:
    .byte SyntaxClass::STRING, SyntaxClass::NONE
    .word MicrodriveStatement

;; The syntax of MOVE.
;; Also: P_MOVE (SPECROM)
MoveSyntax:
    .byte SyntaxClass::STRING, ',', SyntaxClass::STRING, SyntaxClass::NONE
    .word MicrodriveStatement

;; The syntax of ERASE.
;; Also: P_ERASE (SPECROM)
EraseSyntax:
    .byte SyntaxClass::STRING, SyntaxClass::NONE
    .word MicrodriveStatement

;; The syntax of CAT.
;; Also: P_CAT (SPECROM)
CatSyntax:
    .byte SyntaxClass::NONE
    .word MicrodriveStatement
