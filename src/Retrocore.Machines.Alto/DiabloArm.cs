// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Diablo drive's arm: the cylinder it is on and the seek under way. A Model 31 drive has its own; a Model 44's two
///  packs share one.
/// </summary>
/// <param name="model">The drive's model.</param>
internal sealed class DiabloArm(DiabloModel model)
{
    private long _settleCycles;

    /// <summary>
    ///  Gets the cylinder the arm is on, or moving to.
    /// </summary>
    public int Cylinder { get; private set; }

    /// <summary>
    ///  Gets whether a seek is under way.
    /// </summary>
    public bool Seeking => _settleCycles != 0;

    /// <summary>
    ///  Starts a seek.
    /// </summary>
    /// <param name="cylinder">The cylinder, as the controller's nine lines give it.</param>
    /// <param name="restore">Whether to go to cylinder 0 instead.</param>
    /// <returns><see langword="false"/> for Logical Address Interlock: the arm stays.</returns>
    public bool Seek(int cylinder, bool restore)
    {
        cylinder &= model.CylinderMask;
        if (restore)
        {
            cylinder = 0;
        }
        else if (cylinder > model.LastCylinder)
        {
            return false;
        }

        int crossed = Math.Abs(cylinder - Cylinder);
        if (crossed != 0 || restore)
        {
            double milliseconds = model.SeekMilliseconds + (model.SeekRootMilliseconds * Math.Sqrt(crossed));
            _settleCycles = (long)(milliseconds * 1_000_000 / AltoDiskController.NanosecondsPerCycle);
        }

        Cylinder = cylinder;
        return true;
    }

    /// <summary>
    ///  Runs the arm for one processor cycle.
    /// </summary>
    public void Step()
    {
        if (_settleCycles > 0)
        {
            _settleCycles--;
        }
    }
}
