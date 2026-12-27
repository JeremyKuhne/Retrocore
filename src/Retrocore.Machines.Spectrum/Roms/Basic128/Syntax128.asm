; retrocore: style=strict

;; The syntax of the statements, as in the other ROM: for each keyword the kinds of operands, as <SyntaxClass> has them,
;; and the characters between them, and the routine that runs it. Fifteen are still those of the other ROM. The rest are
;; here: those that read operands themselves, change the stack, or are 128 BASIC's own.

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
LetSyntax:
    .byte SyntaxClass::VARIABLE, '=', SyntaxClass::EXPRESSION

;; The syntax of GO TO.
GoToSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word Basic48::GoToStatement

;; The syntax of IF.
IfSyntax:
    .byte SyntaxClass::NUMBER, Token::THEN, SyntaxClass::SPECIAL_HERE
    .word IfStatement

;; The syntax of GO SUB.
GoSubSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE_HERE
    .word GoSubStatement

;; The syntax of STOP.
StopSyntax:
    .byte SyntaxClass::NONE
    .word Basic48::StopStatement

;; The syntax of RETURN.
ReturnSyntax:
    .byte SyntaxClass::NONE_HERE
    .word ReturnStatement

;; The syntax of FOR.
ForSyntax:
    .byte SyntaxClass::LETTER, '=', SyntaxClass::NUMBER, Token::TO, SyntaxClass::NUMBER, SyntaxClass::SPECIAL_HERE
    .word ForStatement

;; The syntax of NEXT.
NextSyntax:
    .byte SyntaxClass::LETTER, SyntaxClass::NONE
    .word Basic48::NextLoop

;; The syntax of PRINT.
PrintSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word PrintStatement

;; The syntax of INPUT.
InputSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word InputStatement

;; The syntax of DIM.
DimSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word DimStatement

;; The syntax of REM.
RemSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word RemStatement

;; The syntax of NEW.
NewSyntax:
    .byte SyntaxClass::NONE_HERE
    .word NewStatement128

;; The syntax of RUN.
RunSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO_HERE
    .word RunStatement

;; The syntax of LIST.
ListSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word ListStatement

;; The syntax of POKE.
PokeSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word Basic48::PokeStatement

;; The syntax of RANDOMIZE.
RandomizeSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word Basic48::RandomizeStatement

;; The syntax of CONTINUE.
ContinueSyntax:
    .byte SyntaxClass::NONE
    .word Basic48::ContinueProgram

;; The syntax of CLEAR.
ClearSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO_HERE
    .word ClearStatement

;; The syntax of CLS.
ClsSyntax:
    .byte SyntaxClass::NONE
    .word Basic48::ClearScreen

;; The syntax of PLOT.
PlotSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::NONE
    .word Basic48::PlotStatement

;; The syntax of PAUSE.
PauseSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word Basic48::PauseStatement

;; The syntax of READ.
ReadSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word NextReadItem::Start

;; The syntax of DATA.
DataSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word DataStatement

;; The syntax of RESTORE.
RestoreSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word Basic48::RestoreStatement

;; The syntax of DRAW.
DrawSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::SPECIAL_HERE
    .word DrawStatement

;; The syntax of COPY.
CopySyntax:
    .if MODEL = MODEL_PLUS3
    .byte SyntaxClass::SPECIAL_HERE
    .else
    .byte SyntaxClass::NONE_HERE
    .endif
    .word CopyStatement

;; The syntax of LPRINT.
LprintSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word LprintStatement

;; The syntax of LLIST.
LlistSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word LlistStatement

;; The syntax of SAVE.
SaveSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of LOAD.
LoadSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of VERIFY.
VerifySyntax:
    .byte SyntaxClass::TAPE

;; The syntax of MERGE.
MergeSyntax:
    .byte SyntaxClass::TAPE

;; The syntax of BEEP.
BeepSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word Basic48::BeepStatement

;; The syntax of CIRCLE.
CircleSyntax:
    .byte SyntaxClass::COLORS_AND_POINT, SyntaxClass::SPECIAL_HERE
    .word CircleStatement

;; The syntax of INK.
InkSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of PAPER.
PaperSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of FLASH.
FlashSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of BRIGHT.
BrightSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of INVERSE.
InverseSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of OVER.
OverSyntax:
    .byte SyntaxClass::COLOR

;; The syntax of OUT.
OutSyntax:
    .byte SyntaxClass::TWO_NUMBERS, SyntaxClass::NONE
    .word Basic48::OutStatement

;; The syntax of BORDER.
BorderSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word Basic48::BorderStatement

;; The syntax of DEF FN.
DefFnSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word DefFnStatement

;; The syntax of OPEN #.
OpenSyntax:
    .byte SyntaxClass::NUMBER, ',', SyntaxClass::STRING, SyntaxClass::NONE
    .word Basic48::OpenStatement

;; The syntax of CLOSE #.
CloseSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word Basic48::CloseStatement

;; The syntax of FORMAT.
FormatSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .if MODEL = MODEL_PLUS3
    .word DiskFormatStatement
    .else
    .word FormatStatement
    .endif

;; The syntax of MOVE.
MoveSyntax:
    .if MODEL = MODEL_PLUS3
    .byte SyntaxClass::STRING, Token::TO, SyntaxClass::STRING, SyntaxClass::NONE_HERE
    .else
    .byte SyntaxClass::STRING, ',', SyntaxClass::STRING, SyntaxClass::NONE_HERE
    .endif
    .word MoveStatement

;; The syntax of ERASE.
EraseSyntax:
    .if MODEL = MODEL_PLUS3
    .byte SyntaxClass::STRING, SyntaxClass::NONE_HERE
    .else
    .byte SyntaxClass::SPECIAL_HERE
    .endif
    .word EraseStatement

;; The syntax of CAT.
CatSyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word CatStatement

;; The syntax of SPECTRUM.
SpectrumSyntax:
    .byte SyntaxClass::NONE_HERE
    .word SpectrumStatement

;; The syntax of PLAY.
PlaySyntax:
    .byte SyntaxClass::SPECIAL_HERE
    .word PlayStatement
