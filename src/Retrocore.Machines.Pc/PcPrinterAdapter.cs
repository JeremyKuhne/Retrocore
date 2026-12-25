// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Printer Adapter: a printer port alone on a card, at ports <c>378h</c> to <c>37Fh</c>.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Printer Adapter" and its diagram, on page D-35, in the <i>IBM Personal Computer Technical Reference</i>
///   (April 1983). The card doesn't see A2, so its four ports are there twice. Its jumper stays as it ships, which
///   leaves <c>278h</c> to others.
///  </para>
/// </remarks>
public sealed class PcPrinterAdapter : IPcCard
{
    private const int FirstPort = 0x378;

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public PcPrinterPort Printer { get; } = new("ports 378h to 37Ah");

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public int InterruptRequests => Printer.Interrupt ? 1 << 7 : 0;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3F8) == FirstPort;

    /// <inheritdoc/>
    public byte ReadPort(int port) => Printer.Read(port & 3);

    /// <inheritdoc/>
    public void WritePort(int port, byte value) => Printer.Write(port & 3, value);

    /// <inheritdoc/>
    public void Clock() => Printer.Clock();

    /// <inheritdoc/>
    public void Reset() => Printer.Reset();
}
