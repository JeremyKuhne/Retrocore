// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The Commodore 128: the 8502 and the Z80 on one bus, which the MMU gives to one at a time.
/// </summary>
/// <remarks>
///  <para>
///   The guide's chapter 16 ("Processor switching"): the 128 powers up with the Z80 as master, the 8502 held; the Z80
///   runs its start-up from the BIOS ROM and starts the 8502 by setting the MCR's bit 0, which asserts the Z80's bus
///   request, the Z80 lets go of the bus, and the 8502, enabled, takes it. Clearing the bit gives the bus back, and
///   the 8502 is held and the Z80 resumes where it stopped. The 8502 shares the system's RESET with the Z80, so the
///   first time it runs it runs its reset sequence and takes its vector at <c>$FFFC</c> in the map the Z80 left
///   (the guide's chapter 13, "$FFFC RESET": "When the 8502 finally starts after a reset, the Kernal initialization
///   routine START always receives control"). In that map <c>$FFFC</c> is RAM: the BIOS points it at the 8502
///   start-up it copied to <c>$1100</c>, which selects the system map and enters the kernal.
///  </para>
///  <para>
///   The clock: a step is one 1 MHz cycle. The Z80 is clocked at 4 MHz only while the VIC-IIe's AEC is low, half of
///   each cycle (chapter 16, "Control interface" and figure 16-6), so it runs two T-states a step, about 2 MHz, before
///   the wait states its bus interface adds, which are left for the oracle traces to settle. The 8502's 2 MHz mode is
///   step D1c's, with the VIC-IIe's register that selects it.
///  </para>
/// </remarks>
internal sealed class C128Machine
{
    /// <summary>
    ///  Creates the machine at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    public C128Machine(C128Roms roms)
    {
        Bus = new(roms);
        Processor = new(Bus, ProcessorVariant.Mos6502);
        Z80 = new(Bus.Z80);
        Reset();
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public C128Bus Bus { get; }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public C128Mmu Mmu => Bus.Mmu;

    /// <summary>
    ///  Gets the 8502.
    /// </summary>
    public Processor<C128Bus> Processor { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<C128Z80Bus> Z80 { get; }

    /// <summary>
    ///  Gets whether the 8502 has run since the last reset.
    /// </summary>
    public bool ProcessorStarted { get; private set; }

    /// <summary>
    ///  Gets the 1 MHz cycles run since power-on.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Resets the machine, as the reset button does: both processors, the MMU and the port. The Z80 has the bus.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
        Z80.Reset();
        ProcessorStarted = false;
    }

    /// <summary>
    ///  Runs one 1 MHz cycle: two of the Z80's T-states while it has the bus, or one of the 8502's cycles.
    /// </summary>
    public void Step()
    {
        if (Mmu.Z80Enabled)
        {
            Z80.StepCycle();
            Z80.StepCycle();
        }
        else
        {
            ProcessorStarted = true;
            Processor.StepCycle();
        }

        Cycles++;
    }

    /// <summary>
    ///  Runs until a condition holds or a number of cycles has run.
    /// </summary>
    /// <param name="condition">The condition, checked after each cycle.</param>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Whether the condition came to hold.</returns>
    public bool RunUntil(Func<C128Machine, bool> condition, ulong maximumCycles)
    {
        for (ulong cycle = 0; cycle < maximumCycles; cycle++)
        {
            Step();
            if (condition(this))
            {
                return true;
            }
        }

        return false;
    }
}
