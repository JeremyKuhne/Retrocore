// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Orbit: the board that merges characters into the image of a page, 16 scan-lines at a time, as fast as a laser
///  printer takes it. Its microcode, in the control RAM, runs as task 1.
/// </summary>
/// <remarks>
///  <para>
///   From R. F. Sproull's <i>Programmer's Guide to Orbit, the ROS Adapter, and the Dover Printer</i> (revised by D. C.
///   Swinehart, April 14, 1978), sections 1.1-1.3 and 1.5-1.9, and the listing of its standard microcode. No schematics
///   of the board are known.
///  </para>
///  <para>
///   <b>Bands</b> (sections 1.1 and 1.2). A band is 16 scan-lines of 4,096 bits. Characters go into one of two band
///   buffers, the image buffer, while the other, the output buffer, is read; reading a word clears it. When the last
///   word of the output buffer has been read, the two change places. Each scan-line is read from bit FA x 16 on. A
///   word waits in a register (ROB) in front of the reader, so what <c>OrbitOutputData</c> reads is a word behind.
///  </para>
///  <para>
///   <b>Characters</b> (section 1.5). The microcode sets a character's height, its place and its width, and sends its
///   raster, up its columns and from left to right. Each 1 bit puts the ink's bit for that place in the band. Until the
///   width runs out or the character comes to the edge of the band, the board is "in a character segment" (IACS).
///  </para>
///  <para>
///   <b>Wakeups</b> (section 1.9). The emulator's <c>SIO</c> with bit 13 starts the task and its <c>BLOCK</c> stops
///   it. While it runs it is awake, unless it has said to go away (GOAWAY), which lasts until the buffers change places;
///   the refresh timer, every 2 ms, wakes it even then. The board takes raster words into a FIFO, and the task sleeps
///   while it is full. The guide gives neither the FIFO's length nor the board's speed, so here each word is
///   merged as it comes and the FIFO is never full. The guide's measured speeds (section 4) come to about 8 cycles
///   a word, but the microcode's loop takes only 3, so a page too full for a real Orbit may print here. What the dynamic
///   memories lose without refreshing is not here either.
///  </para>
///  <para>
///   <b>The adapter</b> (sections 1.3 and 2, and R. E. Rider's <i>ROS Interface</i> memo of June 2, 1976). A bit of a
///   command or of the status takes four clocks. A command is 33 bits and 48 of silence; the status comes over and over,
///   257 bits and 320 of silence (the Dover's), and is unstable while it comes. Video goes in packets of 64 bits, 16
///   clocks each, and only while SLOTTAKE is set.
///  </para>
/// </remarks>
public sealed class AltoOrbit
{
    /// <summary>
    ///  The scan-lines of a band.
    /// </summary>
    public const int BandLines = 16;

    /// <summary>
    ///  The words of a scan-line in a band.
    /// </summary>
    public const int LineWords = 256;

    // The refresh timer: about 2 ms.
    private const int RefreshCycles = 2_000_000 / AltoDiskController.NanosecondsPerCycle;

    private const int CyclesPerBit = 4;
    private const int CommandCycles = 33 * CyclesPerBit;
    private const int CommandDeadCycles = 48 * CyclesPerBit;
    private const int StatusCycles = 257 * CyclesPerBit;
    private const int StatusDeadCycles = 320 * CyclesPerBit;
    private const int CyclesPerNibble = 4 * CyclesPerBit;
    private const int StatusNibbles = 64;
    private const int PacketCycles = 16;

    // F1 functions (section 1.9).
    private const int DeltaWordCountFunction = 0xC;
    private const int ReadWidthFunction = 0xD;
    private const int OutputDataFunction = 0xE;
    private const int StatusFunction = 0xF;

    // F2 functions.
    private const int SetWidthFunction = 0x8;
    private const int PlaceFunction = 0x9;
    private const int HeightFunction = 0xA;
    private const int FontDataFunction = 0xB;
    private const int InkFunction = 0xC;
    private const int ControlFunction = 0xD;
    private const int CommandFunction = 0xE;

    private const int Next7 = 0x4;

    private readonly ushort[][] _bands = [new ushort[BandLines * LineWords], new ushort[BandLines * LineWords]];
    private readonly ushort[] _ink = new ushort[16];
    private readonly byte[] _adapterStatus = new byte[StatusNibbles];

    private bool _run;
    private bool _goAway;
    private bool _refresh;
    private int _refreshTimer = RefreshCycles;

    // The buffer that takes the image, 0 for A.
    private int _imageBand;
    private bool _behind;

    // The character: where the next bit goes, the bits done of its column, and the columns left after it.
    private bool _inCharacter;
    private int _x;
    private int _y;
    private int _height;
    private int _done;
    private int _width;
    private int _bit;
    private int _words;

    // The output buffer's reader.
    private int _firstAddress;
    private int _readLine;
    private int _readWord;
    private ushort _readBuffer;

    // The adapter's dialogues.
    private bool _slotTake;
    private int _packetTimer;
    private int _statusAddress;
    private int _statusTimer;
    private ushort _command;
    private int _commandTimer;

    /// <summary>
    ///  Gets or sets what the board's cable goes to, or <see langword="null"/> for nothing, or a printer that is off.
    /// </summary>
    public IRosAdapter? Adapter { get; set; }

    /// <summary>
    ///  Gets the Orbit task's wakeup, bit 1.
    /// </summary>
    public ushort Wakeups => (ushort)(_run && (_refresh || !_goAway) ? 1 << AltoTasks.Orbit : 0);

    /// <summary>
    ///  Gets the hardware's status, as <c>OrbitStatus</c> reads it.
    /// </summary>
    public ushort Status
    {
        get
        {
            int status = _adapterStatus[_statusAddress];
            status |= _behind ? 0x10 : 0;
            status |= StatusStable ? 0x20 : 0;
            status |= _imageBand << 6;
            return (ushort)status;
        }
    }

    // The burst of 257 bits comes first, and then the silence.
    private bool StatusStable => Adapter is null || _statusTimer >= StatusCycles;

    /// <summary>
    ///  Gets a word of the band that takes the image.
    /// </summary>
    /// <param name="line">The scan-line, x, 0 to 15.</param>
    /// <param name="word">The word, y / 16.</param>
    /// <returns>The word, its lowest y first.</returns>
    public ushort ImageWord(int line, int word) => _bands[_imageBand][(line * LineWords) + word];

    /// <summary>
    ///  Boots the board, which only stops its task.
    /// </summary>
    public void Boot() => _run = false;

    /// <summary>
    ///  Does what the emulator's <c>SIO</c> says: bit 13 starts the Orbit's task.
    /// </summary>
    /// <param name="bus">The bus.</param>
    public void StartIo(ushort bus)
    {
        if ((bus & 0x4) != 0)
        {
            _run = true;
            _inCharacter = false;
        }
    }

    /// <summary>
    ///  Gets the bus as the board drives it.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>What the function reads, or all ones.</returns>
    public ushort ReadBus(in AltoTaskFunctions functions) => functions.Function1 switch
    {
        DeltaWordCountFunction => (ushort)_words,
        ReadWidthFunction => (ushort)((_bit << 12) | (_width & 0xFFF)),
        OutputDataFunction => _readBuffer,
        StatusFunction => Status,
        _ => 0xFFFF,
    };

    /// <summary>
    ///  Gets the bits the task's branch functions OR into NEXT: <c>OrbitStatus</c>, when the board isn't in a character
    ///  segment, and <c>OrbitHeight</c>, when the image buffer needs refreshing.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <returns>The bits.</returns>
    public int NextModifier(in AltoTaskFunctions functions) =>
        (functions.Function1 == StatusFunction && !_inCharacter)
            || (functions.Function2 == HeightFunction && _refresh)
                ? Next7
                : 0;

    /// <summary>
    ///  Carries out an instruction's functions at its end.
    /// </summary>
    /// <param name="functions">The instruction's task and functions.</param>
    /// <param name="bus">The bus.</param>
    public void Execute(in AltoTaskFunctions functions, ushort bus)
    {
        switch (functions.Function1)
        {
            case AltoFunction1.Block:
                _run = false;
                break;
            case OutputDataFunction:
                ReadOutput();
                break;
        }

        switch (functions.Function2)
        {
            case SetWidthFunction:
                _bit = bus >> 12;
                _width = bus & 0xFFF;
                _done = 0;
                _words = 0;
                _inCharacter = true;
                break;
            case PlaceFunction:
                _x = bus >> 12;
                _y = bus & 0xFFF;
                break;
            case HeightFunction:
                _height = 0x1000 - (bus & 0xFFF);
                break;
            case FontDataFunction:
                Merge(bus);
                break;
            case InkFunction:
                _ink[_x] = bus;
                break;
            case ControlFunction:
                Control(bus);
                break;
            case CommandFunction:
                SendCommand(bus);
                break;
        }
    }

    /// <summary>
    ///  Runs the board and what is on its cable for a cycle.
    /// </summary>
    public void Step()
    {
        if (--_refreshTimer == 0)
        {
            _refreshTimer = RefreshCycles;
            _refresh = true;
        }

        if (Adapter is not { } adapter)
        {
            return;
        }

        adapter.Step();
        ClockStatus(adapter);

        if (_commandTimer > 0 && --_commandTimer == CommandDeadCycles)
        {
            adapter.Command(_command);
        }

        if (_packetTimer > 0)
        {
            _packetTimer--;
        }
        else if (_slotTake && adapter.RequestsPacket)
        {
            SendPacket(adapter);
        }
    }

    private void Control(ushort control)
    {
        if ((control & 0x0001) != 0)
        {
            Reset();
            return;
        }

        if ((control & 0x0002) != 0)
        {
            _refresh = false;
        }

        if ((control & 0x0004) != 0)
        {
            _firstAddress = control >> 8;
        }
        else
        {
            _statusAddress = (control >> 8) & (StatusNibbles - 1);
        }

        _goAway |= (control & 0x0008) != 0;
        _behind &= (control & 0x0010) == 0;
        if ((control & 0x0080) != 0)
        {
            _slotTake = (control & 0x0040) != 0;
        }
    }

    // The dialogues with the adapter start again too: the next burst of status is a whole one.
    private void Reset()
    {
        _goAway = false;
        _behind = false;
        _inCharacter = false;
        _imageBand = 0;
        _words = 0;
        _firstAddress = 0;
        _readLine = 0;
        _readWord = 0;
        _slotTake = false;
        _packetTimer = 0;
        _commandTimer = 0;
        _statusTimer = StatusCycles;
    }

    // Each 1 of the word's bits, from the first the character uses, puts the ink in the band.
    private void Merge(ushort raster)
    {
        ushort[] band = _bands[_imageBand];
        while (_inCharacter)
        {
            if ((raster & (0x8000 >> _bit)) != 0)
            {
                int y = (_y + _done) & 0xFFF;
                ref ushort word = ref band[(_x * LineWords) + (y >> 4)];
                int place = 0x8000 >> (y & 0xF);
                word = (ushort)((word & ~place) | (_ink[_x] & place));
            }

            if (++_done == _height)
            {
                _done = 0;
                _inCharacter = _width != 0 && _x != BandLines - 1;
                _width = (_width - 1) & 0xFFF;
                _x = (_x + 1) & 0xF;
            }

            _bit = (_bit + 1) & 0xF;
            if (_bit == 0)
            {
                _words = (_words + 1) & 0xFFFF;
                return;
            }
        }
    }

    // Gives the reader the word that waits, and takes the next one from the band.
    private void ReadOutput() => _readBuffer = TakeWord(out _);

    private ushort TakeWord(out bool lastOfLine)
    {
        ref ushort word = ref _bands[_imageBand ^ 1][(_readLine * LineWords) + _readWord];
        ushort value = word;
        word = 0;
        lastOfLine = ++_readWord == LineWords;
        if (lastOfLine)
        {
            // FA counts only here.
            _readWord = _firstAddress;
            if (++_readLine == BandLines)
            {
                _readLine = 0;
                SwitchBuffers();
            }
        }

        return value;
    }

    private void SwitchBuffers()
    {
        _imageBand ^= 1;
        _behind |= !_goAway;
        _goAway = false;
    }

    // The packet's words come straight from the band, so a scan-line starts with a packet whatever ROB holds. The guide
    // doesn't say how the board does that; FA is a multiple of 4 so that a scan-line ends with one too.
    private void SendPacket(IRosAdapter adapter)
    {
        ulong video = 0;
        bool last = false;
        for (int word = 0; word < 4; word++)
        {
            _readBuffer = TakeWord(out bool ends);
            video = (video << 16) | _readBuffer;
            last |= ends;
        }

        adapter.Packet(video, last);
        _packetTimer = PacketCycles - 1;
    }

    // A command sent before the last one is over spoils it, as the two run together. One sent in the dead time is lost and
    // starts that again (K. Pier, ROS Adaptor Functional Description, December 29, 1976).
    private void SendCommand(ushort command)
    {
        if (Adapter is not { } adapter)
        {
            return;
        }

        if (_commandTimer == 0)
        {
            _command = command;
            _commandTimer = CommandCycles + CommandDeadCycles;
        }
        else
        {
            if (_commandTimer > CommandDeadCycles)
            {
                adapter.RejectCommand();
            }

            _commandTimer = CommandDeadCycles;
        }
    }

    private void ClockStatus(IRosAdapter adapter)
    {
        // The flag bit comes first, and each group of four is here when its last bit is.
        int bits = _statusTimer - CyclesPerBit;
        if (bits > 0 && bits % CyclesPerNibble == 0 && _statusTimer <= StatusCycles)
        {
            int nibble = (bits / CyclesPerNibble) - 1;
            _adapterStatus[nibble] = (byte)((adapter.Status(nibble >> 2) >> (12 - (4 * (nibble & 3)))) & 0xF);
        }

        if (++_statusTimer == StatusCycles + StatusDeadCycles)
        {
            _statusTimer = 0;
        }
    }
}
