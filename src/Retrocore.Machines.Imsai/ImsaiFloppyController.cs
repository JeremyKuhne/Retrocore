// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  IMSAI's FIF floppy system: the IFM board, a computer of its own with an 8080 and its firmware, and the FIB board
///  with the drives.
/// </summary>
/// <remarks>
///  <para>
///   By the IFM's theory of operation in IMSAI's <i>Floppy Disk System</i> manual (1977, pp. 2-5 to 2-10). The firmware
///   does all the FIF does. The computer sends it a byte through port $FD, and the board holds the computer with HOLD
///   until the firmware takes it. The upper half of the IFM's addresses is a window onto the computer's memory: each
///   access there takes the computer's bus by HOLD for one byte.
///  </para>
///  <para>
///   The two CPUs' clocks are crystals of their own, both 2 MHz; here they run in step.
///  </para>
/// </remarks>
public sealed class ImsaiFloppyController
{
    /// <summary>
    ///  The firmware's size: two 1 KB EPROMs.
    /// </summary>
    public const int FirmwareSize = 0x800;

    /// <summary>
    ///  The port the computer sends commands to.
    /// </summary>
    public const byte Port = 0xFD;

    private const byte InterruptAcknowledge = 0x01;
    private const byte NotWriting = 0x02;

    private readonly ImsaiBus _computer;

    // The A3 shift register of the DMA logic, which the computer's clock steps.
    private bool _holds;
    private bool _granted;
    private bool _strobes;
    private bool _finishes;

    // The IFM's CPU has left its wait to move the window's byte.
    private bool _moving;

    /// <summary>
    ///  Creates the controller.
    /// </summary>
    /// <param name="computer">The computer's bus.</param>
    /// <param name="firmware">The firmware's 2 KB.</param>
    /// <param name="drives">The drives, 1-4.</param>
    internal ImsaiFloppyController(ImsaiBus computer, ReadOnlySpan<byte> firmware, int drives)
    {
        _computer = computer;
        Interface = new(drives);
        Bus = new(this, firmware);
        Processor = new(Bus);
    }

    /// <summary>
    ///  Gets the FIB board, with the drives.
    /// </summary>
    public ImsaiFloppyInterface Interface { get; }

    /// <summary>
    ///  Gets the IFM's bus.
    /// </summary>
    public ImsaiFloppyBus Bus { get; }

    /// <summary>
    ///  Gets the IFM's 8080.
    /// </summary>
    public I8080Processor<ImsaiFloppyBus> Processor { get; }

    /// <summary>
    ///  Gets whether a command byte waits for the firmware, with the computer held.
    /// </summary>
    public bool CommandPending { get; private set; }

    /// <summary>
    ///  Gets the last command byte the computer sent.
    /// </summary>
    public byte Command { get; private set; }

    /// <summary>
    ///  Gets or sets what follows <see cref="Processor"/>, called after each of its cycles.
    /// </summary>
    public Action? Stepped { get; set; }

    /// <summary>
    ///  Gets or sets what follows its resets, called after each.
    /// </summary>
    public Action? WasReset { get; set; }

    /// <summary>
    ///  Takes a command byte from the computer.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Send(byte value)
    {
        Command = value;
        CommandPending = true;
    }

    /// <summary>
    ///  Reads the command port, which lets the computer go on.
    /// </summary>
    /// <returns>The byte.</returns>
    internal byte Take()
    {
        CommandPending = false;
        return Command;
    }

    /// <summary>
    ///  Reads the computer's memory through the window.
    /// </summary>
    /// <param name="address">The IFM's address.</param>
    /// <returns>The byte.</returns>
    internal byte ReadComputer(ushort address)
    {
        _moving = false;
        return PeekComputer(address);
    }

    /// <summary>
    ///  Reads the computer's memory through the window, without a transfer.
    /// </summary>
    /// <param name="address">The IFM's address.</param>
    /// <returns>The byte.</returns>
    internal byte PeekComputer(ushort address) => _computer.Peek(ComputerAddress(address));

    /// <summary>
    ///  Writes the computer's memory through the window.
    /// </summary>
    /// <param name="address">The IFM's address.</param>
    /// <param name="value">The byte.</param>
    internal void WriteComputer(ushort address, byte value)
    {
        _moving = false;
        _computer.Deposit(ComputerAddress(address), value);
    }

    /// <summary>
    ///  Gets the computer's address behind one of the window.
    /// </summary>
    /// <param name="address">The IFM's address.</param>
    /// <returns>The computer's.</returns>
    internal ushort ComputerAddress(ushort address) => (ushort)((address & 0x7FFF) | Interface.WindowBase);

    /// <summary>
    ///  Resets the boards: the firmware starts again.
    /// </summary>
    internal void Reset()
    {
        CommandPending = false;
        _holds = _granted = _strobes = _finishes = _moving = false;
        Interface.Reset();
        Processor.Reset();
        WasReset?.Invoke();
    }

    /// <summary>
    ///  Advances the controller one CPU cycle, after one of the computer's.
    /// </summary>
    /// <param name="computer">The computer's CPU, whose HOLD line the controller drives.</param>
    internal void Tick(I8080Processor<ImsaiBus> computer)
    {
        // An access waits from the end of its T1; the window's asks for the bus until its byte has moved.
        bool waits = Processor.IsAddressOut;
        byte status = Processor.CycleStatus;
        ushort address = Processor.AddressBus;
        bool window = address >= 0x8000 && (status & InterruptAcknowledge) == 0;
        StepTransfer(asks: (window && waits) || _moving, computer.IsBusReleased);
        bool held = (computer.Signals & I8080Signals.Hold) != 0;
        if (held != _holds) { computer.Signals ^= I8080Signals.Hold; }

        bool board = waits && (address & 0xC000) == 0x4000 && (status & InterruptAcknowledge) == 0;
        bool writes = (status & NotWriting) == 0;
        Interface.Tick(board, address, writes, Processor.DataLatch);
        bool ready = !waits
            || (window ? _finishes : !board || Interface.IsReady(address, writes, Processor.DataLatch));

        I8080Signals signals = (ready ? I8080Signals.None : I8080Signals.Wait)
            | (Interface.Interrupts ? I8080Signals.InterruptRequest : I8080Signals.None);

        _moving |= window && waits && ready;
        if (signals != Processor.Signals) { Processor.Signals = signals; }
        Processor.StepCycle();
        Stepped?.Invoke();
    }

    // One of the computer's clocks: the board asks for HOLD, waits for HLDA, strobes the byte, and lets the IFM's CPU
    // finish. A command that waits keeps HOLD.
    private void StepTransfer(bool asks, bool released)
    {
        if (!asks && !CommandPending)
        {
            _holds = _granted = _strobes = _finishes = false;
            return;
        }

        if (_granted && asks)
        {
            _finishes = _strobes;
            _strobes = true;
            return;
        }

        _strobes = _finishes = false;
        _granted = _holds && released;
        _holds = true;
    }
}
