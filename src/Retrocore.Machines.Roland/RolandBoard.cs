// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Mcs96;

namespace Retrocore.Machines.Roland;

/// <summary>
///  What the processor's bus reaches.
/// </summary>
internal struct RolandBoard : IIntel8098Bus
{
    private const int BankRegister = 0x0100;
    private const int OutputRegister = 0x0200;
    private const int DisplayDataRegister = 0x0300;
    private const int DisplayCommandRegister = 0x0380;
    private const int ReverbTimeRegister = 0x0400;
    private const int ReverbModeRegister = 0x0800;

    // The MT-32 has the sound chip's registers at the even addresses, and the CM-32L at every one.
    private readonly bool _hasByteRegisters;
    private readonly byte[] _firmware;
    private readonly byte[] _memory = new byte[0x8000];
    private readonly char[] _display = new char[RolandModule.DisplayLength];
    private int _bank;
    private readonly Queue<byte> _text = new();
    private byte _output;
    private byte _reverbTime;
    private byte _reverbMode;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="firmware">The firmware's ROM.</param>
    /// <param name="chip">The sound chip.</param>
    public RolandBoard(RolandModel model, byte[] firmware, La32 chip)
    {
        _hasByteRegisters = model == RolandModel.Cm32L;
        _firmware = firmware;
        Chip = chip;
        Reverb = new(model);
    }

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public La32 Chip { get; }

    /// <summary>
    ///  Gets the reverb.
    /// </summary>
    public RolandReverb Reverb { get; }

    /// <summary>
    ///  The processor's time.
    /// </summary>
    public ulong States;

    /// <summary>
    ///  The processor's time when the sample started.
    /// </summary>
    public ulong SampleStart;

    /// <summary>
    ///  Whether the cause of an interrupt has just been read, which lets go of the line for a moment.
    /// </summary>
    public bool CauseRead;

    /// <summary>
    ///  Gets the text on the display.
    /// </summary>
    public readonly string Display => new(_display);

    /// <summary>
    ///  Clears the memory and stops the sound, for the firmware to start again.
    /// </summary>
    public void Reset()
    {
        Array.Clear(_memory);
        Array.Fill(_display, ' ');
        _text.Clear();
        Chip.Reset();
        Reverb.Clear();
        _bank = 0;
        _output = _reverbTime = _reverbMode = 0;
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        switch (address >> 12)
        {
            case 0:
                return ReadDevice(address);
            case < 8:
                return _firmware[address];
            case < 12:
                // The window shows a quarter of the firmware's ROM, or half of the memory.
                int offset = ((_bank & 3) << 14) | (address & 0x3FFF);
                return (_bank & 0x10) != 0 ? _memory[((_bank & 1) ^ 1) << 14 | (address & 0x3FFF)] : _firmware[offset];
            default:
                return _memory[0x4000 | (address & 0x3FFF)];
        }
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= 0xC000)
        {
            _memory[0x4000 | (address & 0x3FFF)] = value;
        }
        else if (address >= 0x8000)
        {
            if ((_bank & 0x10) != 0) { _memory[((_bank & 1) ^ 1) << 14 | (address & 0x3FFF)] = value; }
        }
        else if (address < 0x1000)
        {
            WriteDevice(address, value);
        }
    }

    /// <summary>
    ///  Reads port 0's pins: the sound chip's timing line at P0.4, which is high for half of each sample.
    /// </summary>
    /// <returns>The pins' levels.</returns>
    public readonly byte ReadPort0() => (byte)(States - SampleStart < RolandModule.StatesPerSample / 2 ? 0xFF : 0xEF);

    /// <summary>
    ///  Converts an analog input: the volume knob, which is all the way up.
    /// </summary>
    /// <param name="channel">The channel.</param>
    /// <returns>The voltage.</returns>
    public readonly int ReadAnalog(int channel) => 1023;

    /// <inheritdoc/>
    public readonly void Transmit(byte value)
    {
    }

    private byte ReadDevice(ushort address)
    {
        if (address >= 0x0C00)
        {
            CauseRead = true;
            return Chip.ReadCause();
        }

        return (address & 0xFF80) switch
        {
            // No button is pressed.
            0x0200 => 0xFF,
            // The display is never busy.
            0x0280 or 0x0300 or 0x0380 => 0,
            _ => 0xFF,
        };
    }

    private void WriteDevice(ushort address, byte value)
    {
        if (address >= 0x0C00)
        {
            if (_hasByteRegisters)
            {
                Chip.Write(address & 0x1FF, value);
            }
            else if ((address & 1) == 0)
            {
                Chip.Write((address >> 1) & 0x1FF, value);
            }

            return;
        }

        switch (address)
        {
            case BankRegister:
                _bank = value;
                break;

            case OutputRegister:
                _output = value;

                // The CM-32L has no such bit: its bit 0 lights the MIDI message lamp.
                if (!_hasByteRegisters && (value & 2) != 0) { Reverb.Clear(); }

                SelectReverb();
                break;

            case DisplayDataRegister:
                _text.Enqueue(value);
                break;

            case DisplayCommandRegister:
                // The gate array keeps the characters until a command says where they go: 80h starts the display's left
                // ten, and C0h its right ten. The other commands shape the characters or show a cursor.
                if ((value & 0x80) != 0)
                {
                    int place = (value & 0x3F) + ((value & 0x40) != 0 ? RolandModule.DisplayLength / 2 : 0);
                    while (_text.TryDequeue(out byte character))
                    {
                        // Below 20h are the shapes that the firmware draws itself, a bar between the parts and the volume.
                        if (place < _display.Length) { _display[place++] = character < ' ' ? '|' : (char)character; }
                    }
                }

                break;

            case ReverbTimeRegister:
                _reverbTime = value;
                SelectReverb();
                break;

            case ReverbModeRegister:
                _reverbMode = value;
                SelectReverb();
                break;
        }
    }

    // The CM-32L has the same reverb fields, each a bit lower than in the MT-32.
    private readonly int ReverbShift => _hasByteRegisters ? 1 : 0;

    private readonly void SelectReverb()
    {
        int up = ReverbShift;
        int modeBits = _reverbMode << up;
        int timeBits = _reverbTime << up;
        int mode = (((_output << up) & 4) >> 1) | ((modeBits & 8) >> 3);
        int time = (timeBits >> 1) & 7;
        int level = (modeBits & 6) | ((timeBits >> 4) & 1);
        Reverb.Select(mode, time, level);
    }
}
