using Garethp.ModsOfMistriaInstallerLib.SpriteTags;
using Garethp.ModsOfMistriaInstallerLib.Utils;
using Tomlyn.Serialization;

namespace Garethp.ModsOfMistriaInstallerLib.Models.SDK;

public class SpriteMetaFile
{
    [TomlPropertyName("meta_properties")] public SpriteMetaFileProperties? Meta { get; set; }

    [TomlPropertyName("asset_properties")] public SpriteMetaFileAssetProperties? Asset { get; set; }

    public void Merge(SpriteMetaFile? newProperties)
    {
        if (newProperties is null) return;
        
        if (Meta is null)
            Meta = newProperties.Meta;
        else
            Meta.Merge(newProperties.Meta);

        if (Asset is null)
            Asset = newProperties.Asset;
        else
            Asset.Merge(newProperties.Asset);
    }
}

public class SpriteMetaFileProperties: MetaProperties
{
    [TomlPropertyName("replace_id")] public string? ReplaceId { get; set; }

    // Opt-in for a *_lut.png replacement: when true, the incoming LUT's unique colour columns are merged on top of the LUT already packed instead of replacing it. Absent/false means a plain replace (the default).
    [TomlPropertyName("lut_merge")] public bool? LutMerge { get; set; }

    public void Merge(SpriteMetaFileProperties? newProperties)
    {
        if (newProperties is null) return;

        if (!string.IsNullOrEmpty(newProperties.ReplaceId))
        {
            ReplaceId = newProperties.ReplaceId;
        }

        if (newProperties.LutMerge is not null)
        {
            LutMerge = newProperties.LutMerge;
        }

        Merge(newProperties as MetaProperties);
    }
}

public class SpriteMetaFileAssetProperties
{
    [TomlPropertyName("atlas")] public string? Atlas { get; set; }

    [TomlIgnore]
    public int FrameWidth
    {
        get => FrameSize[0];
        set => FrameSize[0] = value;
    }

    [TomlIgnore]
    public int FrameHeight
    {
        get => FrameSize[1];
        set => FrameSize[1] = value;
    }

    [TomlPropertyName("frame_size")] public List<int> FrameSize { get; set; } = [0, 0];

    [TomlPropertyName("dimensions")] public List<int>? Dimensions { get; set; }

    [TomlPropertyName("frame_len")] public int? FrameCount { get; set; }
    
    [TomlConverter(typeof(TomlSingleOrArrayConverter))]
    [TomlSingleOrArray]
    [TomlPropertyName("duration")] public List<double>? Duration { get; set; }

    [TomlPropertyName("offset")] public SpriteMetaFileAssetOffset? Offset { get; set; }
    
    [TomlPropertyName("filter_kind")] public string? Filter { get; set; }
    
    [TomlPropertyName("mipmap_filter_kind")] public string? MipmapFilter { get; set; }
    
    [TomlPropertyName("wrap")] public string? Wrap { get; set; }
    
    [TomlPropertyName("tags")] public List<string>? Tags { get; set; }

    public void Merge(SpriteMetaFileAssetProperties? newProperties)
    {
        if (newProperties is null) return;
        
        if (!string.IsNullOrEmpty(newProperties.Atlas)) Atlas = newProperties.Atlas;
        if (newProperties.FrameCount > 1) FrameCount = newProperties.FrameCount;
        if (newProperties.FrameWidth > 0) FrameWidth = newProperties.FrameWidth;
        if (newProperties.FrameHeight > 0) FrameHeight = newProperties.FrameHeight;
        if (newProperties.Duration is not null) Duration = newProperties.Duration;
        if (newProperties.Dimensions is not null) Dimensions = newProperties.Dimensions;
        if (newProperties.Filter is not null) Filter = newProperties.Filter;
        if (newProperties.MipmapFilter is not null) MipmapFilter = newProperties.MipmapFilter;
        if (newProperties.Wrap is not null) Wrap = newProperties.Wrap;
        // Tags carry the sprite's links to other sprites, so they merge by kind
        // and a tag the new properties do not mention stays.
        Tags = SpriteTagMerge.Merge(Tags, newProperties.Tags);

        if (Offset is null)
            Offset = newProperties.Offset;
        else
            Offset.Merge(newProperties.Offset);
    }
}

public class SpriteMetaFileAssetOffset
{
    [TomlPropertyName("horizontal")] public object? Horizontal { get; set; }

    [TomlPropertyName("vertical")] public object? Vertical { get; set; }

    public void Merge(SpriteMetaFileAssetOffset? newProperties)
    {
        if (newProperties is null) return;
        
        if (newProperties.Horizontal is not null) Horizontal = newProperties.Horizontal;
        if (newProperties.Vertical is not null) Vertical = newProperties.Vertical;
    }
}