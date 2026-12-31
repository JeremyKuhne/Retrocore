// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs: a 65C816 on the <see cref="Apple2gsBus"/>, with its memory, time, interrupts, keyboard,
///  mouse, video, sound, game port, disk drives, serial ports and slots.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/AppleIIgsHardware.md</c>. A step is one processor clock, whose length in
///   <see cref="Apple2gsClock"/> periods the bus gives.
///  </para>
///  <para>
///   The keyboard microcontroller runs Apple's firmware, with a keyboard and a mouse on its Apple Desktop Bus, or
///   without a dump of it is modeled from its documented commands, with only typed keys.
///  </para>
/// </remarks>
public sealed partial class Apple2gsMachine
{
    // RESB is held for at least two clocks.
    private const int ResetClocks = 2;
    private readonly IAdbController _adb;
    private bool _heldInReset;
    private ulong _seconds;
    private ulong _nextSecond;
    private ulong _nextDevice;
    private ulong _devicesNow;

    /// <summary>
    ///  Creates the machine at power-up, its processor about to take its reset.
    /// </summary>
    /// <param name="version">The ROM, which chooses the logic board.</param>
    /// <param name="rom">The ROM's image (see <see cref="Apple2gsBus"/>).</param>
    /// <param name="expansion">The memory expansion card's RAM in bytes.</param>
    /// <param name="characters">The character generator (see <see cref="Apple2gsVideo"/>), or empty for none.</param>
    /// <param name="adbFirmware">
    ///  The keyboard microcontroller's firmware, 3K for ROM 00 and 01 and 4K for ROM 03, or empty for none.
    /// </param>
    public Apple2gsMachine(
        Apple2gsRomVersion version,
        ReadOnlySpan<byte> rom,
        int expansion = 0,
        ReadOnlySpan<byte> characters = default,
        ReadOnlySpan<byte> adbFirmware = default)
    {
        Bus = new(version, rom, expansion, characters);
        Processor = new(Bus);
        _adb = new AdbStandIn(Bus.MegaII.Adb);
        if (!adbFirmware.IsEmpty) { _adb = new AdbMicrocontroller(Bus.MegaII, Bus.Clock, adbFirmware); }
        Bus.MegaII.Adb.Changing = SettleAdb;
        if (_adb is AdbMicrocontroller controller)
        {
            controller.Keyboard.Changing = SettleAdb;
            controller.Mouse.Changing = SettleAdb;
        }

        _nextSecond = SecondsToPeriods(1);
        Reset();
    }

    /// <summary>
    ///  Gets the memory, the registers and the time.
    /// </summary>
    public Apple2gsBus Bus { get; }

    /// <summary>
    ///  Gets the 65C816 as a debugger sees it.
    /// </summary>
    public ICpuDebugView Cpu => Processor;

    /// <summary>
    ///  Gets the keyboard on the Apple Desktop Bus, or <see langword="null"/> without the microcontroller's firmware.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Get it again to read the address, handler or service request setting: they may be a millisecond or so ahead of
    ///   the machine in one that was kept.
    ///  </para>
    /// </remarks>
    public AdbKeyboard? Keyboard
    {
        get
        {
            SettleAdb();
            return (_adb as AdbMicrocontroller)?.Keyboard;
        }
    }

    /// <summary>
    ///  Gets the mouse on the Apple Desktop Bus, or <see langword="null"/> without the microcontroller's firmware.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Get it again to read the address, handler or service request setting: they may be a millisecond or so ahead of
    ///   the machine in one that was kept.
    ///  </para>
    /// </remarks>
    public AdbMouse? Mouse
    {
        get
        {
            SettleAdb();
            return (_adb as AdbMicrocontroller)?.Mouse;
        }
    }

    /// <summary>
    ///  Gets the 65C816.
    /// </summary>
    internal W65C816Processor<Apple2gsBus> Processor { get; }

    /// <summary>
    ///  Resets the processor and the registers, as Control-Reset does, keeping the RAM.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        _adb.Reset();
        _nextDevice = 0;
        Processor.ResetAsserted = true;
        for (int clock = 0; clock < ResetClocks; clock++) { StepCycle(); }
        Processor.ResetAsserted = _heldInReset;
    }

    /// <summary>
    ///  Gets whether the keyboard microcontroller holds the reset line, as it does while Control-Reset is down.
    /// </summary>
    public bool IsHeldInReset => _heldInReset;

    /// <summary>
    ///  Runs one processor clock.
    /// </summary>
    public void StepCycle()
    {
        Bus.BeginClock();
        Processor.IrqAsserted = Bus.MegaII.InterruptRequest;
        Processor.StepCycle();
        if (!Bus.ClockMadeAccess)
        {
            if (Processor.LastClockRan)
            {
                Bus.FinishInternalClock(Processor.LastAddress, Processor.LastRwbLow, Processor.LastValue);
            }
            else { Bus.FinishIdleClock(); }
        }

        RunDevices();
    }

    /// <summary>
    ///  Types a key, which waits for those before it to be taken.
    /// </summary>
    /// <param name="code">The key's ASCII code.</param>
    public void QueueKey(byte code)
    {
        SettleAdb();
        _adb.Type(code);
    }

    // The start of a second, in clock periods from power-up, which the clock chip's count follows.
    private static ulong SecondsToPeriods(ulong seconds) =>
        seconds * (ulong)Apple2gsClock.Rate.Numerator / (ulong)Apple2gsClock.Rate.Denominator;

    private void RunDevices()
    {
        ulong now = Bus.Clock.Now;
        _devicesNow = now;
        if (now >= _nextDevice) { RunDueDevices(now); }
        else { Bus.MegaII.RunSerial(now); }
    }

    // Before a change that the keyboard microcontroller can see. It may have run ahead.
    private void SettleAdb()
    {
        _adb.Settle(_devicesNow);
        _nextDevice = 0;
    }

    private void RunDueDevices(ulong now)
    {
        MegaII megaII = Bus.MegaII;
        if (now >= _nextSecond)
        {
            _seconds++;
            _nextSecond = SecondsToPeriods(_seconds + 1);
            megaII.Vgc.Second();
        }

        megaII.RunSerial(now);
        _adb.Run(now);
        _nextDevice = Math.Min(_nextSecond, _adb.Next);
        if (_adb.HoldsReset == _heldInReset) { return; }

        // The microcontroller moved the reset line.
        _heldInReset = _adb.HoldsReset;
        if (_heldInReset)
        {
            Bus.Reset();
            _adb.Reset();
        }

        Processor.ResetAsserted = _heldInReset;
    }
}