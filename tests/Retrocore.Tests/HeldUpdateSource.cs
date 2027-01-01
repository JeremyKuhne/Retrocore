// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Velopack;
using Velopack.Logging;
using Velopack.Sources;

namespace Retrocore.Tests;

/// <summary>
///  A place to update from that answers when a test says.
/// </summary>
internal sealed class HeldUpdateSource : IUpdateSource
{
    /// <summary>
    ///  Gets the answer: the versions there are, or a failure.
    /// </summary>
    internal TaskCompletionSource<VelopackAssetFeed> Answer { get; } = new();

    /// <inheritdoc/>
    public Task<VelopackAssetFeed> GetReleaseFeed(
        IVelopackLogger logger,
        string? appId,
        string channel,
        Guid? stagingId = null,
        VelopackAsset? latestLocalRelease = null) => Answer.Task;

    /// <inheritdoc/>
    public Task DownloadReleaseEntry(
        IVelopackLogger logger,
        VelopackAsset releaseEntry,
        string localFile,
        Action<int> progress,
        CancellationToken cancelToken = default) => throw new NotSupportedException();
}
