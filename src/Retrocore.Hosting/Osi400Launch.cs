// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines;
using Retrocore.Machines.Osi;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Launches an Ohio Scientific Model 400 under the debugger, with a 6502 or a 6800.
/// </summary>
/// <remarks>
///  <para>
///   The launch's options are <c>model</c> (<c>6502</c>, the default, or <c>6800</c>), <c>monitor</c> (<c>65a</c> on
///   the 6502; <c>68a</c>, the 68A 8K at <c>$FE00</c> and the default, or <c>68a2</c>, at <c>$FF00</c>, on the 6800),
///   <c>bootProm</c> (the 6502's H/D/M boot PROM at <c>$FF00</c>), <c>pia</c> (the optional PIA at <c>$FD00</c>) and
///   <c>baudRate</c> (1 to 9600, the default).
///  </para>
///  <para>
///   The PROMs come from the ROM library. With a <c>romDirectory</c>, or <c>roms</c> as text, each is instead its
///   image there (or in <c>RETROCORE_OSI_ROMS</c>), <c>65A_FE00.bin</c>,
///   <c>68A2.bin</c> or <c>65A_boot_FF00.bin</c>, where it is there, and is otherwise built from the SDK's sources, in
///   <c>sdkRoms</c> or beside the host. The 68A 8K has no image; it is always built.
///  </para>
/// </remarks>
internal static class Osi400Launch
{
    /// <summary>
    ///  The 6502 model.
    /// </summary>
    internal const string M6502 = "6502";

    /// <summary>
    ///  The 6800 model.
    /// </summary>
    internal const string M6800 = "6800";

    /// <summary>
    ///  The library's hardware for the 6502's boot PROM.
    /// </summary>
    internal const string BootHardware = "osi400-boot";

    /// <summary>
    ///  The library's hardware for a 6800's board with its PROM at <c>$FF00</c>.
    /// </summary>
    internal const string SecondHardware = "osi400-6800-ff00";

    // Names the folder of the PROMs' dumps.
    private const string RomVariable = "RETROCORE_OSI_ROMS";

    /// <summary>
    ///  Builds a target from a launch configuration.
    /// </summary>
    /// <param name="args">The launch arguments.</param>
    /// <returns>The target, its CPU through the reset sequence and at the monitor's first instruction.</returns>
    /// <exception cref="ArgumentException">An argument is invalid.</exception>
    internal static IDebugTarget Launch(JsonObject args)
    {
        Osi400Configuration configuration = new()
        {
            BaudRate = args.Int("baudRate") ?? Osi400Configuration.MaximumBaudRate,
            Pia = args.Bool("pia") ?? false
        };

        string model = args.String("model") ?? M6502;
        List<string> images = LaunchRoms.Folders(args, RomVariable, folder: null);
        string sdk = Osi400SdkModules.SdkDirectory(args.FullPath("sdkRoms"));
        bool boot = args.Bool("bootProm") ?? false;
        string monitor = args.String("monitor") ?? (model == M6800 ? "68a" : "65a");
        LibraryRoms? library = LibraryRoms.For(args);
        IDebugTarget target;
        switch (model)
        {
            case M6502:
            {
                if (monitor != "65a") { throw new ArgumentException("The 6502's monitor is 65a."); }
                byte[] prom = Library("osi400-6502", "monitor")
                    ?? Image(Osi400SdkModules.Monitor65AImage)
                    ?? Build(() => Osi400SdkModules.Assemble65A(Path.Join(sdk, Osi400SdkModules.Monitor65ASource)));

                byte[] second = !boot
                    ? []
                    : Library(BootHardware, "boot")
                        ?? Image(Osi400SdkModules.BootImage)
                        ?? Build(() => Osi400SdkModules.AssembleBoot(Path.Join(sdk, Osi400SdkModules.BootSource)));

                target = new Osi400M6502DebugTarget(new Osi400M6502Machine(configuration, new(prom, second)))
                {
                    Library = library
                };

                break;
            }

            case M6800:
            {
                if (boot) { throw new ArgumentException("The boot PROM is the 6502's."); }
                string source = Path.Join(sdk, Osi400SdkModules.Monitor68ASource);
                byte[] prom = monitor switch
                {
                    "68a" => Library("osi400-6800", "monitor") ?? Build68A(source),
                    "68a2" => Library(SecondHardware, "monitor")
                        ?? Image(Osi400SdkModules.Monitor68A2Image)
                        ?? Build(() => Osi400SdkModules.Assemble68A(source, 0xFF)),
                    _ => throw new ArgumentException("The 6800's monitor is 68a or 68a2.")
                };

                target = new Osi400M6800DebugTarget(new Osi400M6800Machine(configuration, new(prom)), monitor)
                {
                    Library = library
                };

                break;
            }

            default:
                throw new ArgumentException($"model must be {M6502} or {M6800}.");
        }

        // The reset sequence runs, after which the monitor's first instruction is next.
        Osi400Machine machine = ((IOsi400DebugTarget)target).Machine;
        IMachineLifecycle lifecycle = machine;
        for (int cycle = 0; cycle < 64 && !lifecycle.AtResetEntry; cycle++) { machine.StepCycle(); }
        return target;

        byte[]? Library(string hardware, string socket) => library?.Choose(args, hardware).Read(socket);

        static byte[] Build68A(string source)
        {
            try
            {
                return Osi400SdkModules.Bytes(Osi400SdkModules.Assemble68A(source, 0xFE));
            }
            catch (MissingSourceException exception)
            {
                throw new MissingRomsException(
                    $"This copy of Retrocore has no source to build the 68a monitor from ({exception.SdkName}), which takes no dump. "
                        + "Set monitor to 68a2, and give its dump.",
                    exception);
            }
        }

        byte[] Build(Func<AssemblyResult> assemble) =>
            LaunchRoms.Built(args, RomVariable, folder: null, () => Osi400SdkModules.Bytes(assemble()));

        // A PROM's dump from the first folder that has it, or null for its build. One of the wrong size refuses the launch
        // from a folder it names, and is passed over in the others.
        byte[]? Image(string name)
        {
            foreach (string folder in images)
            {
                try
                {
                    if (Osi400SdkModules.Image(folder, name) is not { } image) { continue; }
                    LaunchRoms.Found(args);
                    return image;
                }
                catch (ArgumentException) when (!LaunchRoms.IsNamed(args, RomVariable, folder))
                {
                    // The next may have it.
                }
            }

            return null;
        }
    }
}
