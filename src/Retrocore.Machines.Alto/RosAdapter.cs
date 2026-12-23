// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Dover's raster output scanner (ROS) adapter: it times the laser's scan-lines, asks the Orbit for their video and
///  passes commands and status between the Orbit and the printing engine.
/// </summary>
/// <remarks>
///  <para>
///   From section 2 of Sproull's <i>Programmer's Guide to Orbit, the ROS Adapter, and the Dover Printer</i> (April 14,
///   1978): its TTL adapter, "T", whose page sync delay counts groups of four scan-lines. The revision of mid-1978, the
///   Dover II, counts single ones. Xerox's Orbit program tells the two apart by the printer's serial number, above #400
///   for the later one (<i>Orbit/Dover Test Software</i>), and <see cref="DoverPrinter"/>'s is below that.
///  </para>
///  <para>
///   <b>Scan-lines</b> (sections 2.1 and 2.2). The motor speed register sets how fast the polygon turns, and each of its
///   32 facets draws a line. The beam takes 90% of a line's time to cross from the start-of-scan to the end-of-scan
///   detector, and the bit clock register says how many bits that is. The line sync
///   delay leaves a margin in groups of four bits before the video starts, and the line's video ends with the packet
///   the Orbit marks as its last.
///  </para>
///  <para>
///   <b>Pages.</b> The engine's page sync starts the page sync delay; then SendVideo comes on and the
///   adapter asks for video, until the video gate has counted its groups of four lines. Four packets of 64 bits wait in
///   its buffers. When the Orbit doesn't give one in time, the buffer underflow bit is set and the last packet is sent
///   again.
///  </para>
///  <para>
///   In test mode (command 1's bit 15) the page sync is the complement of its bit 12, and the motor control stands in
///   for the start-of-scan detector, on for half the line's time (section 2.5). That section's times leave out the
///   motor scale and come to 1.5 ms a line with the settings that the Orbit program prints with, but Xerox says that its
///   test mode, which has the same settings, simulates the printer's 280 us (<i>Orbit/Dover Test Software</i>). So the
///   lines keep their time here. The local modes, which draw graph paper without the Orbit, and the switches are left
///   out: the switches read 0.
///  </para>
///  <para>
///   <b>Damaged commands</b> are ignored and set the compare error bit, which the next command clears, as K. Pier's
///   <i>ROS Adaptor Functional Description</i> of December 29, 1976 has it for the MECL adapter. The cable here
///   has no line noise.
///  </para>
/// </remarks>
public sealed class RosAdapter : IRosAdapter
{
    // The clock behind the motor speed: 12.5 MHz.
    private const long CrystalNanoseconds = 80;

    // Section 2.2's motor equation, with the Dover's 24 clocks a turn and 32 facets: 256 x 24 / 32 crystal clocks a
    // line for each step of the register.
    private const long LineClocks = 192;

    // Six times as fast as the Dover's lines.
    private const long ShortestLine = 50_000;

    private const int PageDelayLines = 4;
    private const int Buffers = 4;
    private const int PacketBits = 64;

    // The most a line can hold: the bit clock register's 4,096 groups of four bits.
    private const int LineCapacity = 0x1000 * 4 / PacketBits;

    private readonly DoverPrinter _printer;
    private readonly Queue<(ulong Video, bool Last)> _buffers = new(Buffers);
    private readonly ulong[] _line = new ulong[LineCapacity];

    // The registers, by command code.
    private int _bitScale;
    private int _motorScale;
    private int _modes = 0x8;
    private int _bitClock;
    private int _motorSpeed;
    private int _lineSyncDelay;
    private int _pageSyncDelay;
    private int _externalCommand;
    private int _videoGate;
    private ushort _lastCommand;

    private bool _compareError;
    private bool _underflow;
    private bool _packetsOk;

    private long _now;
    private long _nextLine;
    private int _lineCount;
    private int _pageDelay;
    private int _gate;

    // The scan-line in progress.
    private bool _scanning;
    private long _nextPacket;
    private long _packetTime;
    private int _linePackets;
    private int _packetsPerLine;
    private (ulong Video, bool Last) _packet;

    /// <summary>
    ///  Creates the adapter of a printing engine.
    /// </summary>
    /// <param name="printer">The engine.</param>
    public RosAdapter(DoverPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        _printer = printer;
    }

    /// <summary>
    ///  Gets whether a page is under the beam and the adapter sends its video.
    /// </summary>
    public bool SendVideo { get; private set; }

    /// <inheritdoc/>
    public bool RequestsPacket => SendVideo && _buffers.Count < Buffers;

    // Command 1's low bits: 5 ExtendVideo (bit 10), 3 TestPageSync' (12), 2 CommandLocal (13), 1 CommandBeamOn (14) and
    // 0 TestMode (15).
    private bool ExtendVideo => (_modes & 0x20) != 0;

    private bool TestPageSync => (_modes & 0x8) == 0;

    private bool TestMode => (_modes & 0x1) != 0;

    // No motor turns fast enough for the registers' shortest lines, so a page's size stays within reason.
    private long LineNanoseconds =>
        Math.Max(((0x1000 - _motorSpeed) * LineClocks * CrystalNanoseconds) >> _motorScale, ShortestLine);

    private int BitsPerLine => (0x1000 - _bitClock) * 4;

    /// <inheritdoc/>
    public void Command(ushort command)
    {
        _lastCommand = command;
        _compareError = false;
        int argument = command & 0xFFF;
        switch (command >> 12)
        {
            case 0:
                _buffers.Clear();
                _underflow = false;
                _packetsOk = true;
                break;
            case 1:
                bool pageSync = TestMode && TestPageSync;
                _bitScale = argument >> 9;
                _motorScale = (argument >> 6) & 0x7;
                _modes = argument & 0x3F;
                if (TestMode && TestPageSync && !pageSync)
                {
                    PageSync();
                }

                break;
            case 2:
                _bitClock = argument;
                break;
            case 3:
                _motorSpeed = argument;
                break;
            case 4:
                _lineSyncDelay = argument;
                break;
            case 5:
                _pageSyncDelay = argument;
                break;
            case 6:
                bool request = (argument & ~_externalCommand & 0x1) != 0;
                _externalCommand = argument;
                if (request)
                {
                    _printer.RequestPrint();
                }

                break;
            case 7:
                _videoGate = argument;
                break;
        }
    }

    /// <inheritdoc/>
    public void RejectCommand() => _compareError = true;

    /// <inheritdoc/>
    public ushort Status(int word)
    {
        // Bit 3 of word 0 says that the printer's doors are closed.
        int status = word switch
        {
            0 => (SendVideo ? 0x8000 : 0) | (_printer.PrintMode ? 0x4000 : 0) | 0x1000,
            1 => _lastCommand,
            2 => (_bitScale << 12) | _bitClock,
            3 => (_motorScale << 12) | _motorSpeed,
            4 => (ExtendVideo ? 0x2000 : 0) | (TestPageSync ? 0 : 0x1000) | _lineSyncDelay,
            5 => ((_modes & 0x7) << 12) | _pageSyncDelay,
            6 => ErrorStatus | _externalCommand,
            7 => ((_lineCount & 0xF) << 12) | _videoGate,
            _ => _printer.Status(word - 8),
        };

        return (ushort)status;
    }

    private int ErrorStatus =>
        (_compareError ? 0x4000 : 0)
            | (_underflow ? 0x2000 : 0)
            | (_packetsOk ? 0x1000 : 0);

    /// <inheritdoc/>
    public void Packet(ulong video, bool lastOfLine) => _buffers.Enqueue((video, lastOfLine));

    /// <inheritdoc/>
    public void Step()
    {
        _now += AltoDiskController.NanosecondsPerCycle;
        if (_printer.Step(_now) && !TestMode)
        {
            PageSync();
        }

        if (_scanning && _now >= _nextPacket)
        {
            ScanPacket();
        }

        if (_now >= _nextLine)
        {
            StartLine();
        }
    }

    private void PageSync()
    {
        _pageDelay = (0x1000 - _pageSyncDelay) * PageDelayLines;
        SendVideo = false;
    }

    private void StartLine()
    {
        EndLine();
        long period = LineNanoseconds;
        _nextLine = Math.Max(_nextLine + period, _now);
        _lineCount++;
        if (_pageDelay > 0)
        {
            if (--_pageDelay == 0)
            {
                SendVideo = true;
                _gate = (0x1000 - _videoGate) * 4;
            }
        }
        else if (SendVideo && !ExtendVideo && --_gate <= 0)
        {
            SendVideo = false;
        }

        if (SendVideo)
        {
            long scan = TestMode ? period / 2 : period * 9 / 10;
            int margin = (0x1000 - _lineSyncDelay) * 4;
            _packetTime = Math.Max(scan * PacketBits / BitsPerLine, 1);
            _nextPacket = _now + (scan * margin / BitsPerLine);
            _packetsPerLine = Math.Max(BitsPerLine - margin, 0) / PacketBits;
            _linePackets = 0;
            _scanning = _packetsPerLine > 0;
        }
    }

    // The next 64 bits go to the laser.
    private void ScanPacket()
    {
        _nextPacket += _packetTime;
        if (_buffers.TryDequeue(out (ulong Video, bool Last) packet))
        {
            _packet = packet;
        }
        else
        {
            _underflow = true;
        }

        _line[_linePackets++] = _packet.Video;
        if (_packet.Last || _linePackets == _packetsPerLine)
        {
            EndLine();
        }
    }

    private void EndLine()
    {
        if (_scanning)
        {
            _scanning = false;
            _printer.Expose(
                _line.AsSpan(0, _linePackets),
                (0x1000 - _lineSyncDelay) * 4,
                BitsPerLine,
                LineNanoseconds);
        }
    }
}
