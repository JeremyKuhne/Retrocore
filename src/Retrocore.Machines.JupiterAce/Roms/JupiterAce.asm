; retrocore: style=strict

;; THE JUPITER ACE'S ROM ($0000-$1FFF)
;;
;; The 8K ROM of Jupiter Cantab's Jupiter Ace (1982): FORTH, by Steven Vickers, with the keyboard, the screen and the
;; tape. This file assembles all of it from the modules below, in the order of their addresses.
;;
;; FORTH's words are in a dictionary: the ROM's here, and the program's from <DictionaryStart>. Each has a header, a
;; code field and a parameter field, which `Interpreter.asm` describes. The code field has the address of the machine
;; code that runs the word.
;;
;; - <MainLoop> waits for a line and has <Line> run its words, or compile them.
;; - <ListCode> runs the words that `:` made, whose parameter field is a list of words. <Next> goes from one to the
;;   next.
;; - The data stack is in the memory after the dictionary and grows up, to <StackEnd>. The Z80's stack is the return
;;   stack, which has the places in the lists, and grows down from <MemoryEnd>.
;; - An error goes to <Restart20>, with its code after the restart, and from there to <Abort>, which empties both
;;   stacks.
;; - <Interrupt> has the keys go into the line that is typed.
;;
;; IX always has the address of <SystemVariables>, and IY that of <Next> or, with the checks of `SLOW`, of
;; <CheckStack::CheckedNext>.
;;
;; In the comments, `( n1 n2 -- n3 )` is what a word takes off the data stack and what it leaves there, the top on the
;; right. A `double` is two cells, with the high one on top; so is a `float`, a floating point number. A `flag` is 1 or
;; 0, and a `word` the address of a word's code field.
;;
;; The modules:
;;
;; - `Constants.asm` and `SystemVariables.asm`: the constants, layouts and macros, and FORTH's variables.
;; - `Restarts.asm` ($0000), `Keyboard.asm` ($013A) and `Print.asm` ($03EE): the start, the keys and the screen.
;; - `Interpreter.asm` ($044D): how words run, and how the typed line becomes words.
;; - `Stack.asm` ($0865), `Output.asm` ($0967) and `Arithmetic.asm` ($0C07): the words for numbers and text.
;; - `Defining.asm` ($0EAB) and `Structures.asm` ($11BB): the words that make words, and those for loops and conditions.
;; - `Redefine.asm` ($13F2) and `List.asm` ($1657): `REDEFINE`, `FORGET`, `EDIT` and `LIST`.
;; - `Tape.asm` ($1820), `FloatingPoint.asm` ($1AF4) and `Font.asm` ($1D7B).
;;
;; The names here are ours, and say what each does. The words' own names, and the variables' names from the manual
;; (ACEMAN), are in the comments.

.cpu Z80
.org $0000

.include "Constants.asm"
.include "SystemVariables.asm"
.include "Restarts.asm"
.include "Keyboard.asm"
.include "Print.asm"
.include "Interpreter.asm"
.include "Stack.asm"
.include "Output.asm"
.include "Arithmetic.asm"
.include "Defining.asm"
.include "Structures.asm"
.include "Redefine.asm"
.include "List.asm"
.include "Tape.asm"
.include "FloatingPoint.asm"
.include "Font.asm"
