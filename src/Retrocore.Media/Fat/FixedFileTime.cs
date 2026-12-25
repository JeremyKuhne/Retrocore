// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Fat;

/// <summary>
///  A clock that always says midnight on January 1, 1986, so that a disk made of the same files is the same disk.
/// </summary>
internal sealed class FixedFileTime : TimeProvider
{
    /// <inheritdoc/>
    public override TimeZoneInfo LocalTimeZone => TimeZoneInfo.Utc;

    /// <inheritdoc/>
    public override DateTimeOffset GetUtcNow() => new(1986, 1, 1, 0, 0, 0, TimeSpan.Zero);
}
