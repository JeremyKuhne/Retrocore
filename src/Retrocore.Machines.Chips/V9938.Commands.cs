// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

// The commands, registers 32-46: writing register 46 starts one, and the chip works through it a byte or a dot at a
// time while it shows the picture. They see the video memory as one bitmap in the screen mode's coordinates.
public partial class V9938
{
    // The command codes, register 46's bits 4-7. A lower code stops the command that is running.
    private const int Point = 4;
    private const int PointSet = 5;
    private const int Search = 6;
    private const int DrawnLine = 7;
    private const int LogicalFill = 8;
    private const int LogicalMove = 9;
    private const int LogicalRead = 10;
    private const int LogicalWrite = 11;
    private const int ByteFill = 12;
    private const int ByteMove = 13;
    private const int ByteMoveDown = 14;
    private const int ByteWrite = 15;

    private int _command;

    // The source and destination across, in dots, or in bytes for the commands that move bytes, and what is left of
    // the command's line.
    private int _sourceX;
    private int _destinationX;
    private int _remaining;

    // LINE's distance from the next step along its short side.
    private int _lineError;

    // The tenths of a clock the command has had and not used.
    private int _commandClocks;

    // Status register 2's TR and BD, and 8 and 9's coordinate.
    private bool _transferReady;
    private bool _transferPending;
    private bool _borderFound;
    private int _borderX;

    /// <summary>
    ///  Gets whether a command is running, status register 2's CE.
    /// </summary>
    public bool IsCommandRunning => _command != 0;

    private int CommandCode => _registers[46] >> 4;

    private bool MovesBytes => _command >= ByteFill;

    // Register 45's directions and what else it says.
    private int StepX => (_registers[45] & 0x04) != 0 ? -1 : 1;

    private int StepY => (_registers[45] & 0x08) != 0 ? -1 : 1;

    private bool IsSourceExpansion => (_registers[45] & 0x10) != 0;

    private bool IsDestinationExpansion => (_registers[45] & 0x20) != 0;

    // The dots across in the bitmap modes, the dots in a byte as a power of two, and a dot's bits.
    private int BitmapWidth => CommandMode is V9938Mode.Graphic5 or V9938Mode.Graphic6 ? 512 : 256;

    private int DotShift => CommandMode switch
    {
        V9938Mode.Graphic7 => 0,
        V9938Mode.Graphic5 => 2,
        _ => 1
    };

    private int DotMask => CommandMode switch
    {
        V9938Mode.Graphic7 => 0xFF,
        V9938Mode.Graphic5 => 0x03,
        _ => 0x0F
    };

    private static bool IsBitmap(V9938Mode mode) =>
        mode is V9938Mode.Graphic4 or V9938Mode.Graphic5 or V9938Mode.Graphic6 or V9938Mode.Graphic7;

    // The width of a line in the units the command moves.
    private int CommandWidth => MovesBytes ? BitmapWidth >> DotShift : BitmapWidth;

    private void ResetCommands()
    {
        _command = 0;
        _commandClocks = 0;
        _transferReady = false;
        _transferPending = false;
        _borderFound = false;
        _borderX = 0;
    }

    private int GetNumber(int register, int mask) => ((_registers[register + 1] << 8) | _registers[register]) & mask;

    private void SetNumber(int register, int value, int mask)
    {
        value &= mask;
        _registers[register] = (byte)value;
        _registers[register + 1] = (byte)(value >> 8);
    }

    // Register 46 written: the command starts, or stops the one that is running.
    private void StartCommand()
    {
        _command = 0;
        _transferPending = false;
        _commandClocks = 0;
        int command = CommandCode;
        if (command < Point || !IsBitmap(CommandMode)) { return; }

        _command = command;
        _borderFound = command != Search && _borderFound;

        // Register 44 already has the first byte the processor sends.
        _transferPending = command is ByteWrite or LogicalWrite;
        if (_transferPending) { _transferReady = false; }
        _lineError = 0;
        StartCommandLine();
        if (command == DrawnLine)
        {
            _remaining = GetNumber(40, 0x3FF) + 1;
            _lineError = (GetNumber(40, 0x3FF) - 1) >> 1;
        }
    }

    // The tenths of a clock a byte or dot of the command takes with the screen off, with it on, and with it on but no
    // sprites, by command code. Neither book has them; these are the NTSC times of MAME's v9938.cpp, where 13,662 are
    // a line. They are averages, so the lines above and below the picture count as the screen's too. PSET and POINT
    // take a dot's time of LMMV.
    private static readonly int[][] s_stepClocks =
    [
        [873, 1135, 1056],
        [873, 1135, 1056],
        [818, 1025, 830],
        [1063, 1259, 1161],
        [873, 1135, 1056],
        [1160, 1599, 1172],
        [873, 1135, 1056],
        [873, 1135, 1056],
        [439, 549, 531],
        [818, 1111, 854],
        [586, 952, 610],
        [439, 549, 531]
    ];

    private int StepClocks =>
        s_stepClocks[_command - Point][!IsScreenOn ? 0 : (_registers[8] & 0x02) == 0 ? 1 : 2];

    // Goes back to the left of the command's rectangle, or its right when it works toward the left.
    private void StartCommandLine()
    {
        int shift = MovesBytes ? DotShift : 0;
        _sourceX = GetNumber(_command == ByteMoveDown ? 36 : 32, 0x1FF) >> shift;
        _destinationX = GetNumber(36, 0x1FF) >> shift;

        // YMMM has no width: it goes to the edge. A width of 0 is the most there is.
        int width = _command == ByteMoveDown ? 0 : GetNumber(40, 0x1FF) >> shift;
        _remaining = width == 0 ? 512 >> shift : width;
    }

    // Register 44 written: the byte or color a transfer is waiting for.
    private void WriteTransfer()
    {
        _transferReady = false;
        _transferPending = _command is ByteWrite or LogicalWrite;
    }

    private void StopCommand()
    {
        _command = 0;
        _transferPending = false;
        _registers[46] &= 0x0F;
    }

    private void RunCommand(int clocks)
    {
        if (_command == 0) { return; }
        _commandClocks += clocks * 10;
        int cost = StepClocks;
        while (_command != 0 && _commandClocks >= cost)
        {
            // A transfer waits for the processor to send a byte, or to read the last one.
            if (_command is ByteWrite or LogicalWrite ? !_transferPending : _command == LogicalRead && _transferReady)
            {
                _commandClocks = cost;
                return;
            }

            _commandClocks -= cost;
            StepCommand();
        }
    }

    // Does one byte or dot of the command.
    private void StepCommand()
    {
        int sourceY = GetNumber(34, 0x3FF);
        int destinationY = GetNumber(38, 0x3FF);
        switch (_command)
        {
            case Point:
                _registers[44] = (byte)ReadDot(_sourceX, sourceY, IsSourceExpansion);
                StopCommand();
                return;
            case PointSet:
                WriteDot(_destinationX, destinationY, _registers[44]);
                StopCommand();
                return;
            case Search:
                StepSearch(sourceY);
                return;
            case DrawnLine:
                StepLine(destinationY);
                return;
            case LogicalFill:
                WriteDot(_destinationX, destinationY, _registers[44]);
                break;
            case LogicalMove:
                WriteDot(_destinationX, destinationY, ReadDot(_sourceX, sourceY, IsSourceExpansion));
                break;
            case LogicalRead:
                _registers[44] = (byte)ReadDot(_sourceX, sourceY, IsSourceExpansion);
                _transferReady = true;
                break;
            case LogicalWrite:
                WriteDot(_destinationX, destinationY, _registers[44]);
                RequestTransfer();
                break;
            case ByteFill:
                WriteByte(_destinationX, destinationY, _registers[44]);
                break;
            case ByteMove:
            case ByteMoveDown:
                WriteByte(_destinationX, destinationY, ReadByte(_sourceX, sourceY));
                break;
            default:
                WriteByte(_destinationX, destinationY, _registers[44]);
                RequestTransfer();
                break;
        }

        AdvanceRectangle();
    }

    private void RequestTransfer()
    {
        _transferPending = false;
        _transferReady = true;
    }

    // Steps to the rectangle's next byte or dot, and from the end of its line, or the screen's edge, to the next line.
    // The registers for the lines, SY, DY and NY, change as the command goes.
    private void AdvanceRectangle()
    {
        bool hasSource = _command is LogicalMove or LogicalRead or ByteMove or ByteMoveDown;
        bool hasDestination = _command != LogicalRead;
        _sourceX += StepX;
        _destinationX += StepX;
        int width = CommandWidth;
        if (--_remaining > 0
            && (!hasSource || (uint)_sourceX < (uint)width)
            && (!hasDestination || (uint)_destinationX < (uint)width))
        {
            return;
        }

        bool ended = false;
        if (hasSource) { ended |= AdvanceLine(34); }
        if (hasDestination) { ended |= AdvanceLine(38); }
        int lines = (GetNumber(42, 0x3FF) - 1) & 0x3FF;
        SetNumber(42, lines, 0x3FF);
        if (ended || lines == 0)
        {
            if (_command != LogicalRead) { _transferReady = false; }
            StopCommand();
            return;
        }

        StartCommandLine();
    }

    // Steps SY or DY, and gives whether it went above line 0, which ends a command that works through a rectangle.
    // From the last line it goes on at 0.
    private bool AdvanceLine(int register)
    {
        int line = GetNumber(register, 0x3FF) + StepY;
        SetNumber(register, line, 0x3FF);
        return line < 0;
    }

    // Looks at one dot, for register 44's color, or with register 45's bit 1 for any other. The data book has the bit
    // the other way round; the handbook's PAINT (lists 4.18 and 4.19) stops at a line of the color with the bit clear.
    private void StepSearch(int sourceY)
    {
        bool wanted = (_registers[45] & 0x02) == 0;
        if ((ReadDot(_sourceX, sourceY, IsDestinationExpansion) == (_registers[44] & DotMask)) == wanted)
        {
            _borderFound = true;
            _borderX = _sourceX;
            StopCommand();
            return;
        }

        _sourceX += StepX;
        if ((uint)_sourceX >= (uint)BitmapWidth) { StopCommand(); }
    }

    // Draws one dot of a line, whose long side is register 40's dots and short side register 42's. The books don't say
    // when it steps along the short side; the count and where it starts, half the long side, are MAME's.
    private void StepLine(int destinationY)
    {
        WriteDot(_destinationX, destinationY, _registers[44]);
        bool ended = --_remaining == 0;
        bool alongY = (_registers[45] & 0x01) != 0;
        bool stepShort = false;
        if (!ended)
        {
            _lineError -= GetNumber(42, 0x1FF);
            if (_lineError < 0)
            {
                _lineError += GetNumber(40, 0x3FF);
                stepShort = true;
            }
        }

        // Above line 0 the line goes on at the last. DY ends a line past the last dot when the long side is down the
        // screen, and on it when it is across.
        if (alongY ? stepShort : !ended) { _destinationX += StepX; }
        if (alongY || stepShort) { AdvanceLine(38); }
        if (ended || (uint)_destinationX >= (uint)BitmapWidth) { StopCommand(); }
    }

    // The address of a byte in the bitmap: 128 bytes to a line, or 256 in GRAPHIC 6 and 7.
    // An X past the right edge, up to 511, counts from the left of the same line again.
    private int BitmapAddress(int column, int y)
    {
        int shift = CommandMode is V9938Mode.Graphic6 or V9938Mode.Graphic7 ? 8 : 7;
        return ((y << shift) | (column & ((1 << shift) - 1))) & AllBits;
    }

    private int ReadDot(int x, int y, bool expansion)
    {
        if (expansion) { return DotMask; }
        int shift = DotShift;
        return (ReadMemory(BitmapAddress(x >> shift, y)) >> DotPosition(x)) & DotMask;
    }

    // The bits below a dot's in its byte, whose first dot is its high bits.
    private int DotPosition(int x) => DotShift switch
    {
        0 => 0,
        1 => (~x & 1) * 4,
        _ => (~x & 3) * 2
    };

    // YMMM works within one memory, the destination's.
    private byte ReadByte(int column, int y)
    {
        bool expansion = _command == ByteMoveDown ? IsDestinationExpansion : IsSourceExpansion;
        return expansion ? (byte)0xFF : ReadMemory(BitmapAddress(column, y));
    }

    private void WriteByte(int column, int y, byte value)
    {
        if (!IsDestinationExpansion) { _memory[MemoryIndex(BitmapAddress(column, y))] = value; }
    }

    // Combines a color with the dot already there as register 46's bits 0-3 say; with bit 3, color 0 leaves the dot.
    private void WriteDot(int x, int y, int source)
    {
        int mask = DotMask;
        source &= mask;
        int operation = _registers[46] & 15;
        if (IsDestinationExpansion || ((operation & 8) != 0 && source == 0)) { return; }

        ref byte value = ref _memory[MemoryIndex(BitmapAddress(x >> DotShift, y))];
        int position = DotPosition(x);
        int destination = (value >> position) & mask;
        int result = (operation & 7) switch
        {
            0 => source,
            1 => source & destination,
            2 => source | destination,
            3 => source ^ destination,
            4 => ~source & mask,
            _ => destination
        };

        value = (byte)((value & ~(mask << position)) | (result << position));
    }
}
