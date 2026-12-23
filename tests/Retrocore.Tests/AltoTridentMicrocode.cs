// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  A controller with one drive, and the two tasks' work.
/// </summary>
internal sealed class AltoTridentMicrocode
{
    /// <summary>
    ///  The control word that selects a drive.
    /// </summary>
    internal const int DriveWord = 0x7000;

    /// <summary>
    ///  The control word that seeks a cylinder.
    /// </summary>
    internal const int CylinderWord = 0x5000;

    /// <summary>
    ///  The control word that selects a head.
    /// </summary>
    internal const int HeadWord = 0x3000;

    /// <summary>
    ///  The control word that ends a read or write.
    /// </summary>
    internal const int ReleaseWord = 0x1000;

    // The control lines have the bit that selects the head.
    private const int ReadWord = 0x1044;

    /// <summary>
    ///  The control word that starts a write.
    /// </summary>
    internal const int WriteWord = 0x1084;

    /// <summary>
    ///  A control word's bit that waits for the next sector pulse.
    /// </summary>
    internal const int AtSector = 0x8000;

    /// <summary>
    ///  A sector's processor cycles.
    /// </summary>
    internal const int SectorCycles = 10_895;

    private readonly Queue<(ushort Word, bool Control)> _output = new();
    private readonly List<ushort> _input = [];
    private int _rest;

    /// <summary>
    ///  Starts a controller with a pack in its drive.
    /// </summary>
    /// <param name="model">The pack's model.</param>
    /// <param name="pack">The pack, or a blank one.</param>
    public AltoTridentMicrocode(TridentModel model, TridentPack? pack = null)
    {
        Controller = new(1);
        Pack = pack ?? new(model);
        Drive.Insert(Pack, "pack", TridentPackCodec.Name);
        Start();
    }

    /// <summary>
    ///  Gets the controller.
    /// </summary>
    public TridentController Controller { get; }

    /// <summary>
    ///  Gets the drive.
    /// </summary>
    public TridentDrive Drive => Controller.Drives[0];

    /// <summary>
    ///  Gets the pack.
    /// </summary>
    public TridentPack Pack { get; }

    /// <summary>
    ///  Sets RunEnable.
    /// </summary>
    public void Start() => Controller.StartIo(0x20);

    /// <summary>
    ///  Clears RunEnable, and what is to be sent.
    /// </summary>
    public void Stop()
    {
        _output.Clear();
        Controller.StartIo(0x10);
    }

    /// <summary>
    ///  Queues a control word.
    /// </summary>
    /// <param name="control">The word.</param>
    public void Send(int control) => _output.Enqueue(((ushort)control, true));

    /// <summary>
    ///  Queues data words.
    /// </summary>
    /// <param name="words">The words.</param>
    public void SendData(params ushort[] words)
    {
        foreach (ushort word in words)
        {
            _output.Enqueue((word, false));
        }
    }

    /// <summary>
    ///  Clears the controller's errors.
    /// </summary>
    public void ClearErrors() => Controller.Execute(new(AltoTasks.TridentOutput, AltoBusSource.None, 0, 0xE), 0);

    /// <summary>
    ///  Runs the controller and the two tasks.
    /// </summary>
    /// <param name="cycles">The processor cycles.</param>
    public void Run(int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            Controller.Step();
            if (_output.Count != 0 && (Controller.Wakeups & (1 << AltoTasks.TridentOutput)) != 0)
            {
                (ushort word, bool control) = _output.Dequeue();
                Controller.Execute(new(AltoTasks.TridentOutput, AltoBusSource.None, 0, control ? 0xA : 0xB), word);
            }

            // Four words a wakeup, with a cycle or more between them.
            if (_rest > 0)
            {
                _rest--;
            }
            else if ((Controller.Wakeups & (1 << AltoTasks.TridentInput)) != 0)
            {
                TakeInput();
                _rest = 2;
            }
        }
    }

    /// <summary>
    ///  Runs to a sector's pulse.
    /// </summary>
    /// <param name="sector">The sector, from the index pulse.</param>
    public void WaitForSector(int sector)
    {
        while (Controller.Sector == sector)
        {
            Run(1);
        }

        while (Controller.Sector != sector)
        {
            Run(1);
        }
    }

    /// <summary>
    ///  Seeks a cylinder and selects a head.
    /// </summary>
    /// <param name="cylinder">The cylinder.</param>
    /// <param name="head">The head.</param>
    public void Select(int cylinder, int head)
    {
        Send(CylinderWord | cylinder);
        Run(1000);
        while (!Drive.Ready)
        {
            Run(1);
        }

        Send(HeadWord | head);
        Run(1000);
    }

    /// <summary>
    ///  Writes a sector's header, label and data.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <param name="words">Its 1,036 words.</param>
    public void WriteSector(int sector, ushort[] words)
    {
        WaitForSector(sector - 1);
        Send(AtSector | ReleaseWord);
        foreach (int length in (int[])[2, 10, 1024])
        {
            Send(WriteWord);
            SendData((ushort)(length + 1), 1);
            SendData(words[..length]);
            words = words[length..];
        }

        Send(ReleaseWord);
        Run(2 * SectorCycles);
    }

    /// <summary>
    ///  Reads a sector's three blocks.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <returns>Each block's words, its two error words and their two remainders.</returns>
    public ushort[] ReadSector(int sector)
    {
        _input.Clear();
        WaitForSector(sector - 1);
        Send(AtSector | ReleaseWord);
        foreach (int length in (int[])[2, 10, 1024])
        {
            Send(ReadWord);
            SendData((ushort)(length + 1));
        }

        Send(ReleaseWord);
        Run(2 * SectorCycles);
        while (_input.Count < 1048)
        {
            TakeInput();
            Run(3);
        }

        return [.. _input];
    }

    /// <summary>
    ///  Reads a sector's header and has the controller compare it.
    /// </summary>
    /// <param name="sector">The sector.</param>
    /// <param name="first">The first word to compare.</param>
    /// <param name="second">The second.</param>
    public void CheckHeader(int sector, ushort first, ushort second)
    {
        WaitForSector(sector - 1);
        Send(AtSector | ReleaseWord);
        Send(ReadWord);
        SendData(3, first, second);
        Send(ReleaseWord);
        Run(2 * SectorCycles);
    }

    private void TakeInput()
    {
        AltoTaskFunctions read = new(AltoTasks.TridentInput, AltoBusSource.None, 0, AltoFunction2.StoreMemoryData);
        _input.Add(Controller.ReadBus(read));
        Controller.Execute(read, 0);
    }
}
