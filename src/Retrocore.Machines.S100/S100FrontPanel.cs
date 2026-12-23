// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;

namespace Retrocore.Machines.S100;

/// <summary>
///  The front panel of an Altair 8800 or an IMSAI 8080: 16 switches, and the controls that stop the CPU, step it, and
///  examine and change memory through it.
/// </summary>
/// <remarks>
///  <para>
///   Both makers' panels work the same way, by MITS's <i>Altair 8800 Theory of Operation</i> (Display/Control Board
///   Operation) and the <i>IMSAI 8080 User Manual</i> (pp. 4-23 to 4-28) with the CP-A's schematic. The panel has no
///   access to the CPU's registers. It stops the CPU by holding READY low, so a stopped CPU waits inside a machine
///   cycle, with its address and the byte being read on the bus, which is what the lights show.
///  </para>
///  <para>
///   STOP acts at the next opcode fetch. SINGLE STEP lets one machine cycle finish, and the CPU stops in the next.
///   EXAMINE lets three through while the panel puts a <c>JMP</c> to the switches' address on the data bus in place
///   of memory, and EXAMINE NEXT lets one through with a <c>NOP</c>. DEPOSIT writes the low 8 switches at the address
///   on the bus, and DEPOSIT NEXT is EXAMINE NEXT and then DEPOSIT. All but RUN and STOP work only while the CPU is
///   stopped, and EXAMINE does what it says only when stopped in a fetch. A halted CPU makes no fetches, so STOP
///   and these wait until an interrupt or RESET ends the halt; RUN drops what waits, and the CPU stays halted.
///  </para>
///  <para>
///   The machine calls <see cref="Tick"/> after each CPU cycle while <see cref="IsActive"/>, and its bus reads
///   <see cref="DataOut"/> in place of memory and ports while <see cref="DrivesData"/>. An EXAMINE takes some 15
///   of those calls, and RUN and DEPOSIT wait for it. The machine has to run that long before any other switch.
///  </para>
///  <para>
///   <b>Not modeled:</b> the switches' debounce times, and an EXAMINE's bytes reaching the CPU in an interrupt's
///   acknowledge.
///  </para>
/// </remarks>
public sealed class S100FrontPanel
{
    private const byte OpcodeFetch = 0x20;
    private const byte Input = 0x40;
    private const byte NotWriting = 0x02;
    private const byte Output = 0x10;
    private const byte InterruptAcknowledge = 0x01;

    private bool _stopping;

    // RUN was pressed while an EXAMINE or DEPOSIT was in progress, which finishes first.
    private bool _starting;

    // The machine cycles still to let through, and the bytes the panel puts on the bus in them, first in the low byte.
    private int _cycles;
    private int _bytes;
    private bool _jams;
    private bool _deposit;

    /// <summary>
    ///  Creates a panel.
    /// </summary>
    /// <param name="running">Whether the CPU runs at power-on, rather than waiting at address 0.</param>
    public S100FrontPanel(bool running)
    {
        Running = running;
        IsActive = !running;
    }

    /// <summary>
    ///  Gets or sets the 16 address and data switches; a set bit is a switch up.
    /// </summary>
    public ushort Switches { get; set; }

    /// <summary>
    ///  Gets the high 8 switches, which <c>IN $FF</c> reads. MITS calls them the sense switches.
    /// </summary>
    public byte HighSwitches => (byte)(Switches >> 8);

    /// <summary>
    ///  Gets whether the panel lets the CPU run.
    /// </summary>
    public bool Running { get; private set; }

    /// <summary>
    ///  Gets whether the panel has work to do on each cycle: the CPU is stopped, stopping or starting.
    /// </summary>
    public bool IsActive { get; private set; }

    /// <summary>
    ///  Gets whether the panel puts its own byte on the data bus in place of memory's.
    /// </summary>
    public bool DrivesData { get; private set; }

    /// <summary>
    ///  Gets the byte the panel puts on the data bus while <see cref="DrivesData"/>.
    /// </summary>
    public byte DataOut { get; private set; }

    /// <summary>
    ///  RUN: the CPU goes on from where it stopped.
    /// </summary>
    public void Run()
    {
        _stopping = false;
        _starting = _cycles > 0 || _deposit || DrivesData;
        Running |= !_starting;
        IsActive = true;
    }

    /// <summary>
    ///  STOP: the CPU stops in its next opcode fetch.
    /// </summary>
    public void Stop()
    {
        _stopping = Running;
        _starting = false;
        IsActive = true;
    }

    /// <summary>
    ///  SINGLE STEP: one machine cycle finishes, and the CPU stops in the next.
    /// </summary>
    public void SingleStep() => Release(1, bytes: 0, jams: false);

    /// <summary>
    ///  EXAMINE: the CPU jumps to the address in the switches and stops there.
    /// </summary>
    public void Examine() => Release(3, 0xC3 | (Switches << 8), jams: true);

    /// <summary>
    ///  EXAMINE NEXT: the CPU moves to the next address, as a <c>NOP</c> does.
    /// </summary>
    public void ExamineNext() => Release(1, bytes: 0, jams: true);

    /// <summary>
    ///  DEPOSIT: writes the low 8 switches at the address on the bus. RAM takes it; elsewhere it is lost.
    /// </summary>
    public void Deposit() => _deposit = !Running;

    /// <summary>
    ///  DEPOSIT NEXT: moves to the next address, and writes the low 8 switches there.
    /// </summary>
    public void DepositNext()
    {
        ExamineNext();
        Deposit();
    }

    /// <summary>
    ///  Drops what a switch began, as RESET does.
    /// </summary>
    /// <param name="stops">
    ///  Whether RESET also stops the CPU, as it does on an IMSAI with the Rev. 4 modification.
    /// </param>
    public void Reset(bool stops)
    {
        _stopping = _starting = _jams = _deposit = DrivesData = false;
        _cycles = 0;
        if (stops) { Running = false; }
        IsActive = true;
    }

    /// <summary>
    ///  Holds or releases the CPU's READY line for its next cycle, and carries out the switches.
    /// </summary>
    /// <typeparam name="TBus">The machine's bus.</typeparam>
    /// <param name="processor">The CPU, which has just run a cycle.</param>
    public void Tick<TBus>(I8080Processor<TBus> processor) where TBus : class, IS100Bus
    {
        if (_stopping)
        {
            if (!processor.IsAddressOut || (processor.CycleStatus & OpcodeFetch) == 0)
            {
                // RUN may have come just before, with the CPU still held.
                processor.Signals &= ~I8080Signals.Wait;
                return;
            }

            _stopping = false;
            Running = false;
        }

        if (_starting && processor.IsWaiting)
        {
            // Halted, so what RUN waits for cannot happen.
            _cycles = 0;
            _deposit = _starting = DrivesData = false;
            Running = true;
        }

        if (Running)
        {
            processor.Signals &= ~I8080Signals.Wait;
            IsActive = false;
            return;
        }

        if (!processor.IsHeld)
        {
            processor.Signals |= I8080Signals.Wait;
            return;
        }

        DrivesData = false;
        if (_cycles > 0)
        {
            _cycles--;
            DrivesData = _jams;
            DataOut = (byte)_bytes;
            _bytes >>= 8;
            processor.Signals &= ~I8080Signals.Wait;
            return;
        }

        if (_deposit)
        {
            _deposit = false;

            // The CP-A holds the write strobe back in an output cycle, though not in an input one.
            if ((processor.CycleStatus & Output) == 0)
            {
                processor.Bus.Deposit(processor.AddressBus, (byte)Switches);
            }
        }

        if (_starting)
        {
            _starting = false;
            Running = true;
        }
    }

    /// <summary>
    ///  Gets what the lights show.
    /// </summary>
    /// <typeparam name="TBus">The machine's bus.</typeparam>
    /// <param name="processor">The CPU.</param>
    /// <returns>The lights.</returns>
    public S100PanelLights Lights<TBus>(I8080Processor<TBus> processor) where TBus : class, IS100Bus
    {
        byte status = processor.StatusLatch;
        ushort address = processor.AddressBus;
        byte data = processor.DataLatch;
        if (processor.IsHeld && (status & InterruptAcknowledge) != 0)
        {
            data = processor.InterruptData;
        }
        else if (processor.IsHeld && (status & NotWriting) != 0)
        {
            data = (status & Input) != 0 ? processor.Bus.PeekPort((byte)address) : processor.Bus.Peek(address);
        }

        return new(address, data, status, processor.InterruptEnable, Running, processor.IsHeld || processor.IsWaiting, processor.IsBusReleased);
    }

    private void Release(int cycles, int bytes, bool jams)
    {
        if (Running) { return; }
        _cycles = cycles;
        _bytes = bytes;
        _jams = jams;
        _deposit = false;
    }
}
