// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A drive holding a <see cref="ThrowingMedium"/> for history lookup failure tests.
/// </summary>
/// <param name="medium">The medium in the drive.</param>
internal sealed class ThrowingSlot(ThrowingMedium medium) : IDevice, IMediumSlot
{
    /// <inheritdoc/>
    public string Id => "test";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; } = new()
    {
        Name = "Test drive",
        Description = "Test drive",
        Controller = "Test",
    };

    /// <inheritdoc/>
    public MediaState? Media => new("test", "test", WriteProtected: false, Changed: false);

    /// <inheritdoc/>
    public DeviceActivity Activity => DeviceActivity.Idle;

    /// <inheritdoc/>
    public IMedium? Medium => medium;

    /// <inheritdoc/>
    public int MountGeneration => 1;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole) { }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => throw new NotSupportedException();

    /// <inheritdoc/>
    public IMedium? Unmount() => throw new NotSupportedException();
}
