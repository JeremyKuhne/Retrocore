; retrocore: style=strict

;; The syntax of the statements: for each keyword the kinds of operands, as <SyntaxClass> has them, and the tokens
;; between them, and the routine that runs it. LET has no routine here: its last operand's kind does it all.

;; The keywords' entries in the table that follows, from <Token::LIST> on, each as the distance to it from here.
SyntaxOffsets:
    .byte ListSyntax - *
    .byte ReturnSyntax - *
    .byte ClsSyntax - *
    .byte DimSyntax - *
    .byte SaveSyntax - *
    .byte ForSyntax - *
    .byte GoToSyntax - *
    .byte PokeSyntax - *
    .byte InputSyntax - *
    .byte RandomiseSyntax - *
    .byte LetSyntax - *
    .byte UnusedSyntax - *
    .byte UnusedSyntax - *
    .byte NextSyntax - *
    .byte PrintSyntax - *
    .byte UnusedSyntax - *
    .byte CheckLine::NoError+1 - *      ; NEW, whose syntax is a part of that instruction
    .byte RunSyntax - *
    .byte StopSyntax - *
    .byte ContinueSyntax - *
    .byte IfSyntax - *
    .byte GoSubSyntax - *
    .byte LoadSyntax - *
    .byte ClearSyntax - *
    .byte RemSyntax - *
    .byte UnusedSyntax - *

;; The syntax of LET.
LetSyntax:
    .byte SyntaxClass::VARIABLE, Token::EQUAL, SyntaxClass::EXPRESSION

;; The syntax of GO TO.
GoToSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word GoToStatement

;; The syntax of IF.
IfSyntax:
    .byte SyntaxClass::NUMBER, Token::THEN, SyntaxClass::SPECIAL
    .word IfStatement

;; The syntax of GO SUB.
GoSubSyntax:
    .byte SyntaxClass::NUMBER, SyntaxClass::NONE
    .word GoSubStatement

;; The syntax of STOP.
StopSyntax:
    .byte SyntaxClass::NONE
    .word StopStatement

;; The syntax of RETURN.
ReturnSyntax:
    .byte SyntaxClass::NONE
    .word ReturnStatement

;; The syntax of FOR.
ForSyntax:
    .byte SyntaxClass::LETTER, Token::EQUAL, SyntaxClass::NUMBER, Token::TO, SyntaxClass::SPECIAL
    .word ForStatement

;; The syntax of NEXT.
NextSyntax:
    .byte SyntaxClass::LETTER, SyntaxClass::NONE
    .word NextStatement

;; The syntax of PRINT.
PrintSyntax:
    .byte SyntaxClass::SPECIAL
    .word PrintStatement

;; The syntax of INPUT.
InputSyntax:
    .byte SyntaxClass::VARIABLE, SyntaxClass::NONE
    .word InputStatement

;; The syntax of DIM.
DimSyntax:
    .byte SyntaxClass::LETTER, Token::OPEN_BRACKET, SyntaxClass::NUMBER, Token::CLOSE_BRACKET, SyntaxClass::NONE
    .word DimStatement

;; The syntax of REM.
RemSyntax:
    .byte SyntaxClass::SPECIAL
    .word EndOfStatement::SkipLine

;; The syntax of RUN.
RunSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RunStatement

;; The syntax of LIST.
ListSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word ListStatement

;; The syntax of POKE.
PokeSyntax:
    .byte SyntaxClass::NUMBER, Token::COMMA, SyntaxClass::SPECIAL
    .word PokeStatement

;; The syntax of RANDOMISE.
RandomiseSyntax:
    .byte SyntaxClass::NUMBER_OR_ZERO
    .word RandomiseStatement

;; The syntax of LOAD.
LoadSyntax:
    .byte SyntaxClass::NONE
    .word LoadStatement

;; The syntax of SAVE.
SaveSyntax:
    .byte SyntaxClass::NONE
    .word SaveStatement

;; The syntax of CONTINUE.
ContinueSyntax:
    .byte SyntaxClass::NONE
    .word ContinueStatement

;; The syntax of CLEAR.
ClearSyntax:
    .byte SyntaxClass::NONE
    .word ClearStatement

;; The syntax of CLS.
ClsSyntax:
    .byte SyntaxClass::NONE
    .word ClearScreen

;; The syntax of a keyword that doesn't exist.
UnusedSyntax:
    .byte SyntaxClass::SPECIAL
    .word EndOfStatement::NoStatement
