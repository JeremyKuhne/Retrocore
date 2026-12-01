// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Writes a SID trace from perfect6581 (https://github.com/libsidplayfp/perfect6581, MIT), a simulation of the 6581's
// netlist. It reads a trace's commands on standard input and writes the trace with each read's values from the
// netlist; lines starting "=" in the input, an older run's values, are dropped. See README.md.
//
//   # text        a comment, kept
//   w AA VV       write register AA with VV, one cycle
//   s N           N cycles with no access
//   r AA N        read register AA in each of N cycles, writing "=" lines of the values, run-length coded as VV*N
//
// Build it with perfect6581's sources, with the flags of perfect6581's Makefile:
//   cc -std=c99 -O2 -DNDEBUG -I<perfect6581> SidTrace.c <perfect6581>/perfect6581.c <perfect6581>/netlist_sim.c
// A blank line is kept; any other line is an error, as SidTraceTests finds it.

#include "perfect6581.h"

#include <stdio.h>
#include <stdlib.h>

// One cycle of the bus: a half cycle, then the access set up on the lines and the second half cycle, then the chip
// deselected.
static void writeRegister(void *chip, unsigned address, unsigned value)
{
    step(chip);
    setCs(chip, 0);
    setRw(chip, 0);
    writeAddress(chip, address);
    writeData(chip, value);
    step(chip);
    setCs(chip, 1);
}

static unsigned readRegister(void *chip, unsigned address)
{
    step(chip);
    setCs(chip, 0);
    setRw(chip, 1);
    writeAddress(chip, address);
    step(chip);
    unsigned value = readData(chip);
    setCs(chip, 1);
    return value;
}

// Writes a run of values, wrapping before 100 columns.
static void writeRun(unsigned value, unsigned count, unsigned *column)
{
    char text[24];
    int length = count == 1 ? snprintf(text, sizeof text, "%02X", value) : snprintf(text, sizeof text, "%02X*%u", value, count);
    if (*column == 0 || *column + 1 + length > 100)
    {
        printf("%s=", *column == 0 ? "" : "\n");
        *column = 1;
    }

    printf(" %s", text);
    *column += 1 + length;
}

int main(void)
{
    void *chip = initAndResetChip();
    char line[256];
    while (fgets(line, sizeof line, stdin))
    {
        unsigned address;
        unsigned value;
        unsigned count;
        if (line[0] == '=')
        {
            continue;
        }

        fputs(line, stdout);
        if (sscanf(line, "w %x %x", &address, &value) == 2)
        {
            writeRegister(chip, address, value);
        }
        else if (sscanf(line, "s %u", &count) == 1)
        {
            for (unsigned index = 0; index < count; index++)
            {
                step(chip);
                step(chip);
            }
        }
        else if (sscanf(line, "r %x %u", &address, &count) == 2 && count > 0)
        {
            unsigned column = 0;
            unsigned last = readRegister(chip, address);
            unsigned run = 1;
            for (unsigned index = 1; index < count; index++)
            {
                unsigned next = readRegister(chip, address);
                if (next == last)
                {
                    run++;
                    continue;
                }

                writeRun(last, run, &column);
                last = next;
                run = 1;
            }

            writeRun(last, run, &column);
            printf("\n");
        }
        else if (line[0] != '#' && line[0] != '\n' && line[0] != '\r')
        {
            fprintf(stderr, "Not a trace command: %s", line);
            return EXIT_FAILURE;
        }
    }

    return 0;
}
