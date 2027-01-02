---
title: Altair 8800
maker: MITS
group: Early personal computers
order: 2
years: 1975
machines: altair
search: altair
border: #141415
screen: altair.png
aspect: 1000/453
blank: Starts with its switches
needs: **It has no BASIC and no keyboard of its own.** You start with its switches, as people did in 1975.
ready: This is its terminal, and it stays blank. That's normal, because you work the Altair from its front panel, which comes next.
summary: The magazine-cover kit that started it all: a box of switches and lights, and no software.
guide: Altair8800.md
---

## Type a program in with the switches

The Altair had no keyboard. You set its switches and its lights answered. Select **Front Panel** at the bottom of the window. Click a numbered switch to put it up or down. In the bottom row, click the word for what you want: most of those switches have one above and another below. This program counts as fast as it can, and the lights A8 to A15 show the count.

1. Click **STOP**, and then **EXAMINE**, with all the numbered switches down.
2. Put up the switches in the first row of the table, and click **DEPOSIT**.
3. For each row after it, set the switches, and click **DEPOSIT NEXT**.
4. Put all the switches down, click **EXAMINE**, and then **RUN**.

| Byte | Switches up | What it does |
| --- | --- | --- |
| 1 | 5, 1, 0 | Adds one to a number |
| 2 | 6, 5, 4, 3, 2, 1 | Reads the memory at that number, which shows it on the lights |
| 3 | 7, 6, 1, 0 | Jumps to the address in the next two bytes |
| 4 | none | The address, 0 |
| 5 | none | |

## BASIC

Altair BASIC was the first thing that Microsoft sold. It isn't part of Retrocore, but it runs here from a file of its tape or disk. The full guide says how.
The window behind the panel is the terminal that it uses.
