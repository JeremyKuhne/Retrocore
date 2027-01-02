---
title: Sol-20 and Sol-10
short: Sol-20
maker: Processor Technology
group: Early personal computers
order: 4
years: 1976
machines: sol20, sol10
search: sol-20
pick: Sol
border: #101010
screen: sol.png
ready: It is ready when you see **&gt;**.
summary: A terminal and a computer in one blue case with walnut sides, at a time when others had switches.
guide: Sol.md
---
```listing
EN 0
21 00 CC 7D 77 23 7C FE D0 C2 03 00 C9/
EX 0
```

## What you typed

The Sol has no BASIC of its own. It has SOLOS, a small system that takes commands of two letters. `EN 0` enters a program at address 0, the slash ends it, and `EX 0` runs it.
It fills the screen's memory with every character that the Sol can show.

`DU 0 20` lists that part of memory, where you can see the program.

The **Sol-10** is the smaller model. It has 1 KB of memory, not at address 0, so enter the program at C900 there: `EN C900`, with `03 C9` in place of `03 00`, and `EX C900`.
