// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.ProFile;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's built-in parallel port with a ProFile on it: the parallel port VIA's lines to the drive, and the
///  keyboard VIA's CRES/ that resets it.
/// </summary>
/// <remarks>
///  <para>
///   The lines are the manual's section 2.5.3 and MAME's wiring of its <c>applepp</c> port: port A carries the data
///   both ways; PB0 reads OCD (low while a drive is connected), PB1 and CA1 read BSY/, PB3 is DR/W/ (high while the
///   drive drives port A, low while the Lisa does), PB4 drives CMD/, and CA2, pulsed by an access to register 1 (port
///   A with handshake), is the data strobe PSTRB/. The keyboard VIA's PB7 drives CRES/ to the port, which holds the
///   drive's controller in reset while low, and which the 68000's RESET/ pulls low too (the manual's section 6.6;
///   the boot ROM resets the drive by taking PB7 low and then high). MAME takes the reset from the parallel port
///   VIA's PB7 instead, and LisaEm from the keyboard VIA's PB7 high.
///  </para>
///  <para>
///   Each strobe passes one byte: while DR/W/ is high the drive steps to its next byte, which it puts on port A for
///   the next read, and while it is low the drive takes the byte the Lisa drives. A strobe is an access to register 1
///   in CA2's pulse or handshake mode, or a write to the PCR that raises CA2 from manual low, as LisaEm counts them.
///   The drive samples port A when CMD/ rises, for the Lisa's answer to a handshake.
///  </para>
///  <para>
///   Not modeled: the parity line CB2 (the drive's odd parity of port A) and DEN/ (PB2), which enables the port's
///   drivers.
///  </para>
/// </remarks>
public sealed class LisaProFilePort
{
    /// <summary>
    ///  OCD, PB0: low while a drive is connected.
    /// </summary>
    public const byte OpenCableDetect = 0x01;

    /// <summary>
    ///  BSY/, PB1: low while the drive answers a handshake, or reads or writes a block.
    /// </summary>
    public const byte BusyLine = 0x02;

    /// <summary>
    ///  DR/W/, PB3: high while the drive drives port A.
    /// </summary>
    public const byte DriveWrites = 0x08;

    /// <summary>
    ///  CMD/, PB4: low to start a handshake.
    /// </summary>
    public const byte CommandLine = 0x10;

    /// <summary>
    ///  CRES/, the keyboard VIA's PB7: low to reset the drive.
    /// </summary>
    public const byte ResetLine = 0x80;

    private const byte PortAHandshake = 1;
    private const byte PeripheralControl = 12;

    private readonly Via6522 _parallelVia;
    private readonly Via6522 _keyboardVia;
    private bool _reset;

    /// <summary>
    ///  Creates the port with a drive that holds no image, as a port with no drive on it.
    /// </summary>
    /// <param name="parallelVia">The parallel port VIA.</param>
    /// <param name="keyboardVia">The keyboard VIA, whose PB7 drives CRES/.</param>
    /// <param name="clock">The machine's time, for the drive's activity and timing.</param>
    /// <param name="activityTime">How long a block shows as reading or writing, in the clock's unit.</param>
    /// <param name="ticksPerSecond">
    ///  The clock's ticks a second, for the drive's seek, rotation and transfer times, or 0 for a drive that answers
    ///  at once.
    /// </param>
    public LisaProFilePort(
        Via6522 parallelVia,
        Via6522 keyboardVia,
        Func<long> clock,
        long activityTime,
        long ticksPerSecond = 0)
    {
        ArgumentNullException.ThrowIfNull(parallelVia);
        ArgumentNullException.ThrowIfNull(keyboardVia);
        _parallelVia = parallelVia;
        _keyboardVia = keyboardVia;
        const string Controller = "Lisa parallel port";
        const bool TagsFirst = true;
        long rate = ticksPerSecond;
        Drive = new("profile", "ProFile", Controller, clock, activityTime, TagsFirst, s_formats, s_formats, rate, ProFileDrive.LisaBlanks);
        Update();
    }

    // The ProFile's image formats (ProFileImage): raw, as the hardware emulators keep theirs, named .image, and
    // LisaEm's DiskCopy 4.2 images, .dc42. The drive loads either kind whatever its name and saves it back as it
    // was; Save As goes by the new file's name.
    private static readonly string[] s_formats = ["image", "dc42"];

    /// <summary>
    ///  Gets the drive.
    /// </summary>
    public ProFileDrive Drive { get; }

    /// <summary>
    ///  Puts the drive's lines on the VIAs' inputs before an access to the parallel port VIA.
    /// </summary>
    public void BeforeAccess() => Update();

    /// <summary>
    ///  Passes a strobe the access made, then follows the Lisa's CMD/ and CRES/ and puts the drive's lines back.
    /// </summary>
    /// <param name="register">The parallel port VIA's register accessed.</param>
    /// <param name="write">Whether the access wrote.</param>
    /// <param name="controlBefore">The PCR before the access.</param>
    public void AfterAccess(byte register, bool write, byte controlBefore)
    {
        register &= 15;
        int mode = (controlBefore >> 1) & 7;
        int modeAfter = (_parallelVia.Peek(PeripheralControl) >> 1) & 7;
        bool raised = write && register == PeripheralControl && mode == 6 && modeAfter == 7;
        bool strobe = register == PortAHandshake ? mode is 4 or 5 : raised;
        if (strobe && Drive.Connected && !_reset)
        {
            if ((_parallelVia.PortBOutput & DriveWrites) != 0)
            {
                Drive.ReadData();
            }
            else
            {
                Drive.WriteData(_parallelVia.PortAOutput);
            }
        }

        Follow();
    }

    /// <summary>
    ///  Follows the Lisa's lines after they may have changed other than by an access to the parallel port VIA: a write
    ///  to the keyboard VIA, whose PB7 is CRES/, or a reset of the VIAs.
    /// </summary>
    public void LinesChanged() => Follow();

    /// <summary>
    ///  Resets the drive's controller, as CRES/ low does: it forgets any exchange, without finishing one it was
    ///  answering.
    /// </summary>
    public void Reset()
    {
        Drive.Reset();
        Drive.SetCommand(high: false);
        Update();
    }

    // The Lisa's lines to the drive: CRES/ resets it, and CMD/ low starts a handshake, the drive taking the Lisa's
    // answer from port A as CMD/ rises.
    private void Follow()
    {
        Drive.Settle();
        _reset = (_keyboardVia.PortBOutput & ResetLine) == 0;
        if (_reset)
        {
            Reset();
            return;
        }

        bool command = (_parallelVia.PortBOutput & CommandLine) == 0;
        if (command != Drive.CommandLine)
        {
            if (!command && Drive.Busy) { Drive.WriteData(_parallelVia.PortAOutput); }
            Drive.SetCommand(command);
        }

        Update();
    }

    /// <summary>
    ///  Gets the levels the drive puts on the parallel port VIA's ports now, without passing them to it.
    /// </summary>
    /// <param name="portA">Receives port A's inputs: the drive's data while it drives them, else <c>$FF</c>.</param>
    /// <param name="portB">Receives port B's inputs, with OCD and BSY/ as the drive has them.</param>
    public void PeekInputs(out byte portA, out byte portB)
    {
        bool connected = Drive.Connected;
        byte lines = (byte)((connected ? 0 : OpenCableDetect) | (connected && Drive.Busy ? 0 : BusyLine));
        portB = (byte)((_parallelVia.PortBInput & ~(OpenCableDetect | BusyLine)) | lines);
        bool driven = connected && (_parallelVia.PortBOutput & DriveWrites) != 0;
        portA = driven ? Drive.PeekData() : (byte)0xFF;
    }

    // The drive's lines to the Lisa: OCD, BSY/ on PB1 and CA1, and its byte on port A while it drives it.
    private void Update()
    {
        PeekInputs(out byte portA, out byte portB);
        if (_parallelVia.PortBInput != portB) { _parallelVia.PortBInput = portB; }
        _parallelVia.PortAInput = portA;
        bool busy = (portB & BusyLine) != 0;
        if (_parallelVia.CA1 != busy) { _parallelVia.CA1 = busy; }
    }
}
