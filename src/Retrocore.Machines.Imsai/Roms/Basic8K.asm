; retrocore: style=strict
;; IMSAI's 8K BASIC, version 1.4 of May 19, 1977, for the IMSAI 8080, in the 8 KB at $0000. With <LARGE> it is 9K BASIC,
;; which also has a line editor and a cassette. It assembles byte-identically to z80pack's basic8k.hex, and with <LARGE>
;; to what IMSAI's source gives (ImsaiProgramSourceTests).
;;
;; <Commands::ReadCommand> takes each line typed: a line with a number goes into the program, and anything else runs at
;; once. The program is kept as it is typed, and <Commands::RunStatement> looks up each statement's word when it comes
;; to it.
;;
;; Numbers are binary, with 24 bits. <Expressions::Evaluate> puts an expression into prefix order above the program, and
;; works out each part as soon as an operator that binds no tighter follows it.
;;
;; IMSAI's source has two more switches, which are not carried here: CPM, for a BASIC that CP/M loads, and HUNTER, for a
;; BAUD command on an SIO that W. Harter of Coyote Computers modified. The names of the source are kept as historical
;; names, but for theirs.

.cpu I8080

.ifndef LARGE
;; 1 for 9K BASIC, or 0 for 8K.
LARGE = 0
.endif

.include "Basic8KEquates.asm"
.include "Basic8KStartup.asm"
.include "Basic8KCommands.asm"
.include "Basic8KStatements.asm"
.include "Basic8KFunctions.asm"
.include "Basic8KTexts.asm"
.include "Basic8KExpressions.asm"
.include "Basic8KConversion.asm"
.include "Basic8KArithmetic.asm"
.include "Basic8KVariables.asm"
.include "Basic8KTerminal.asm"
.include "Basic8KSupport.asm"
.include "Basic8KTables.asm"
.include "Basic8KSearch.asm"
.if LARGE
.include "Basic8KEditor.asm"
.include "Basic8KCassette.asm"
.endif
.include "Basic8KMemory.asm"
