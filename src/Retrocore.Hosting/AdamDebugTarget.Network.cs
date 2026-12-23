// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Coleco;

namespace Retrocore.Hosting;

// The Adam's 6801s, each a processor of its own beside the Z80.
internal sealed partial class AdamDebugTarget
{
    private M6801DebugProcessor[]? _network;
    private IReadOnlyList<IDebugProcessor>? _processors;
    private IReadOnlyList<DebugMemoryBank>? _banks;

    /// <summary>
    ///  Gets the 6801s the Adam has: the ADAMnet master's and the keyboard's always, then the Data Pack drive's, the
    ///  printer's and the disk drives' when they are connected.
    /// </summary>
    internal IReadOnlyList<M6801DebugProcessor> Network => _network ??= CreateNetwork();

    private M6801DebugProcessor[] CreateNetwork()
    {
        AdamBus bus = _machine.Bus;
        Action step = () => Processor.StepCycle();
        List<M6801DebugProcessor> views =
        [
            new(step, bus.Master, Adam6801Area.Master, "master", "ADAMnet master 6801"),
            new(step, bus.Keyboard.Processor, Adam6801Area.Keyboard, "keyboard", "Keyboard 6801")
        ];

        if (bus.DataPack is { } dataPack)
        {
            views.Add(new(step, dataPack.Processor, Adam6801Area.DataPack, "datapack", "Data Pack 6801"));
        }

        if (bus.Printer is { } printer)
        {
            views.Add(new(step, printer.Processor, Adam6801Area.Printer, "printer", "Printer 6801"));
        }

        if (bus.Disk is { } disk)
        {
            views.Add(new(step, disk.Processor, Adam6801Area.Disk1, "disk1", "Disk 1 6801"));
        }

        if (bus.Disk2 is { } disk2)
        {
            views.Add(new(step, disk2.Processor, Adam6801Area.Disk2, "disk2", "Disk 2 6801"));
        }

        return [.. views];
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The Z80, then each of the <see cref="Network"/>'s 6801s.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<IDebugProcessor> Processors => _processors ??= [this, .. Network];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each 6801's address space, named as its view's bank is, such as <c>keyboard:$0080</c>.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<DebugMemoryBank> Banks => _banks ??= [.. Network.Select(view => view.Bank)];

    // The firmware sources of the 6801s, where the SDK's build of each is the ROM the 6801 has.
    private void AddFirmware(DebugInfo debug, string? directory)
    {
        foreach (M6801DebugProcessor view in Network)
        {
            (string Source, Func<string, AssemblyResult> Assemble, int Origin, int Size) firmware = (Adam6801Area)view.Area switch
            {
                Adam6801Area.Master => (ColecoSdkModules.MasterSource, ColecoSdkModules.AssembleMaster,
                    ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize),
                Adam6801Area.Keyboard => (ColecoSdkModules.KeyboardSource, ColecoSdkModules.AssembleKeyboard,
                    ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize),
                Adam6801Area.Printer => (ColecoSdkModules.PrinterSource, ColecoSdkModules.AssemblePrinter,
                    ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize),
                Adam6801Area.DataPack => (ColecoSdkModules.DataPackSource, ColecoSdkModules.AssembleDataPack,
                    ColecoSdkModules.FirmwareOrigin, AdamRoms.MicrocontrollerSize),
                _ => (ColecoSdkModules.DiskSource, ColecoSdkModules.AssembleDisk,
                    ColecoSdkModules.DiskFirmwareOrigin, AdamRoms.DiskSize)
            };

            ColecoSdkModules.AddFirmware(
                debug,
                directory,
                firmware.Source,
                firmware.Assemble,
                view,
                firmware.Origin,
                firmware.Size,
                view.Area);
        }
    }
}
