---
title: Apple-1
maker: Apple
group: Apple
order: 1
years: 1976
machines: apple1
search: apple-1
border: #04140a
ink: #5dff8c
screen: apple-1.png
ready: The screen clears, and **\\** shows that it is listening.
end: It runs until you reset the machine with **Ctrl+F12** (Control+F12 on a Mac).
summary: Steve Wozniak's first computer for sale: a bare board with a monitor of 256 bytes.
guide: Apple1.md
---
```listing
0:A9 0 AA 20 EF FF E8 8A 4C 2 0
0R
```

The Apple-1 has no BASIC of its own, only a monitor, a small program that reads and changes memory. The first line puts a program
of eleven bytes at address 0, and `0R` runs it. It prints every character, over and over, at the Apple-1's own slow pace.

## BASIC

Apple sold BASIC on a cassette. Here it is in memory already. Type `E000R` and press Enter, and BASIC answers with a **>**. Its programs have whole numbers only, and
end with the word END: `10 PRINT 2+2`, `20 END` and `RUN`.
