; retrocore: style=strict

;; The syntax of the statements: for each keyword the kinds of operands, as <SyntaxClass> has them, and the characters
;; between them, and the routine that runs it. LET has no routine here: its last operand's kind does it all.

;; The keywords' entries in the table that follows, from <Token::LPRINT> on, each as the distance to it from here.
SyntaxOffsets:
    .byte LprintSyntax - *
    .byte LlistSyntax - *
    .byte StopSyntax - *
    .byte SlowSyntax - *
    .byte FastSyntax - *
    .byte NewSyntax - *
    .byte ScrollSyntax - *
    .byte ContSyntax - *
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
    .byte RandSyntax - *
    .byte IfSyntax - *
    .byte ClsSyntax - *
    .byte UnplotSyntax - *
    .byte ClearSyntax - *
    .byte ReturnSyntax - *
    .byte CopySyntax - *

;; The syntax of LET.
;; Also: P_LET (ZX81ROM)
LetSyntax:
    .byte SyntaxClass::VARIABLE, '=', SyntaxClass::EXPRESSION

;; The syntax of GOTO.
;; Also: P_GOTO (ZX81ROM)
GoToSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word ContStatement::GoToStatement

;; The syntax of IF.
;; Also: P_IF (ZX81ROM)
IfSyntax:
    .byte SyntaxClass::NUMBER, Token::THEN, SyntaxClass::SPECIAL
    .word IfStatement

;; The syntax of GOSUB.
;; Also: P_GOSUB (ZX81ROM)
GoSubSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word GoSubStatement

;; The syntax of STOP.
;; Also: P_STOP (ZX81ROM)
StopSyntax:
    .byte SyntaxClass::NONE
    .word CheckLine::StopStatement

;; The syntax of RETURN.
;; Also: P_RETURN (ZX81ROM)
ReturnSyntax:
    .byte SyntaxClass::NONE
    .word ReturnStatement

;; The syntax of FOR.
;; Also: P_FOR (ZX81ROM)
ForSyntax:
    .byte SyntaxClass::LETTER, '=', SyntaxClass::NUMBER, Token::TO, SyntaxClass::NUMBER, SyntaxClass::SPECIAL
    .word ForStatement

;; The syntax of NEXT.
;; Also: P_NEXT (ZX81ROM)
NextSyntax:
    .byte SyntaxClass::LETTER, SyntaxClass::NONE
    .word NextStatement

;; The syntax of PRINT.
;; Also: P_PRINT (ZX81ROM)
PrintSyntax:
    .byte SyntaxClass::SPECIAL
    .word LprintStatement::PrintStatement

;; The syntax of INPUT.
;; Also: P_INPUT (ZX81ROM)
InputSyntax:
    .byte SyntaxClass::VARIABLE, SyntaxClass::NONE
    .word InputStatement

;; The syntax of DIM.
;; Also: P_DIM (ZX81ROM)
DimSyntax:
    .byte SyntaxClass::SPECIAL
    .word DimStatement

;; The syntax of REM.
;; Also: P_REM (ZX81ROM)
RemSyntax:
    .byte SyntaxClass::SPECIAL
    .word VariableToAssign::RemStatement

;; The syntax of NEW.
;; Also: P_NEW (ZX81ROM)
NewSyntax:
    .byte SyntaxClass::NONE
    .word NewStatement

;; The syntax of RUN.
;; Also: P_RUN (ZX81ROM)
RunSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RunProgram

;; The syntax of LIST.
;; Also: P_LIST (ZX81ROM)
ListSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word LlistStatement::ListStatement

;; The syntax of POKE.
;; Also: P_POKE (ZX81ROM)
PokeSyntax:
    .byte SyntaxClass::NUMBER, ',', SyntaxClass::NUMBER, SyntaxClass::NONE
    .word PokeStatement

;; The syntax of RAND.
;; Also: P_RAND (ZX81ROM)
RandSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RandStatement

;; The syntax of LOAD.
;; Also: P_LOAD (ZX81ROM)
LoadSyntax:
    .byte SyntaxClass::SPECIAL
    .word LoadStatement

;; The syntax of SAVE.
;; Also: P_SAVE (ZX81ROM)
SaveSyntax:
    .byte SyntaxClass::SPECIAL
    .word SaveStatement

;; The syntax of CONT.
;; Also: P_CONT (ZX81ROM)
ContSyntax:
    .byte SyntaxClass::NONE
    .word ContStatement

;; The syntax of CLEAR.
;; Also: P_CLEAR (ZX81ROM)
ClearSyntax:
    .byte SyntaxClass::NONE
    .word ClearStatement

;; The syntax of CLS.
;; Also: P_CLS (ZX81ROM)
ClsSyntax:
    .byte SyntaxClass::NONE
    .word ClearScreen

;; The syntax of PLOT.
;; Also: P_PLOT (ZX81ROM)
PlotSyntax:
    .byte SyntaxClass::NUMBER, ',', SyntaxClass::NUMBER, SyntaxClass::NONE
    .word PlotStatement

;; The syntax of UNPLOT.
;; Also: P_UNPLOT (ZX81ROM)
UnplotSyntax:
    .byte SyntaxClass::NUMBER, ',', SyntaxClass::NUMBER, SyntaxClass::NONE
    .word PlotStatement

;; The syntax of SCROLL.
;; Also: P_SCROLL (ZX81ROM)
ScrollSyntax:
    .byte SyntaxClass::NONE
    .word ScrollStatement

;; The syntax of PAUSE.
;; Also: P_PAUSE (ZX81ROM)
PauseSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word PauseStatement

;; The syntax of SLOW.
;; Also: P_SLOW (ZX81ROM)
SlowSyntax:
    .byte SyntaxClass::NONE
    .word SlowStatement

;; The syntax of FAST.
;; Also: P_FAST (ZX81ROM)
FastSyntax:
    .byte SyntaxClass::NONE
    .word FastStatement

;; The syntax of COPY.
;; Also: P_COPY (ZX81ROM)
CopySyntax:
    .byte SyntaxClass::NONE
    .word CopyScreen

;; The syntax of LPRINT.
;; Also: P_LPRINT (ZX81ROM)
LprintSyntax:
    .byte SyntaxClass::SPECIAL
    .word LprintStatement

;; The syntax of LLIST.
;; Also: P_LLIST (ZX81ROM)
LlistSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word LlistStatement
