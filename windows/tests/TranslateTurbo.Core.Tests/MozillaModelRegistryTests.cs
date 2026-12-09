using TranslateTurbo.Core.Translation;
using Xunit;

namespace TranslateTurbo.Core.Tests;

public sealed class MozillaModelRegistryTests
{
    private const string SampleModelsJson = """
    {
      "baseUrl": "https://storage.googleapis.com/moz-fx-translations-data--303e-prod-translations-data",
      "models": {
        "de-en": [
          {
            "architecture": "tiny",
            "releaseStatus": "Nightly",
            "sourceLanguage": "de",
            "targetLanguage": "en",
            "files": {
              "model": { "path": "models/de-en/tiny/model.deen.bin.gz" },
              "vocab": { "path": "models/de-en/tiny/vocab.deen.spm.gz" }
            }
          },
          {
            "architecture": "base-memory",
            "releaseStatus": "Release",
            "sourceLanguage": "de",
            "targetLanguage": "en",
            "files": {
              "model": { "path": "models/de-en/rel/model.deen.intgemm.alphas.bin.gz", "uncompressedHash": "abc123" },
              "vocab": { "path": "models/de-en/rel/vocab.deen.spm.gz" },
              "lexicalShortlist": { "path": "models/de-en/rel/lex.50.50.deen.s2t.bin.gz" }
            }
          }
        ],
        "en-ru": [
          {
            "architecture": "base",
            "releaseStatus": "Release",
            "sourceLanguage": "en",
            "targetLanguage": "ru",
            "files": {
              "model": { "path": "models/en-ru/rel/model.enru.intgemm.alphas.bin.gz" },
              "srcvocab": { "path": "models/en-ru/rel/srcvocab.enru.spm.gz" },
              "trgvocab": { "path": "models/en-ru/rel/trgvocab.enru.spm.gz" }
            }
          }
        ]
      }
    }
    """;

    [Fact]
    public void ParsesReleaseModelsAndResolvesDirectAndEnglishPivotRoutes()
    {
        var registry = MozillaModelRegistry.Parse(SampleModelsJson);

        Assert.Equal(2, registry.ModelCount);

        var direct = registry.ResolveRoute("de", "en");
        Assert.NotNull(direct);
        Assert.True(direct.IsDirect);
        Assert.Single(direct.Steps);
        Assert.Equal("base-memory", direct.Steps[0].Architecture);
        Assert.Equal("model.deen.intgemm.alphas.bin", direct.Steps[0].Model.FileName);
        Assert.Equal("abc123", direct.Steps[0].Model.UncompressedSha256);
        Assert.NotNull(direct.Steps[0].LexicalShortlist);

        var pivot = registry.ResolveRoute("de", "ru");
        Assert.NotNull(pivot);
        Assert.False(pivot.IsDirect);
        Assert.True(pivot.RequiresPivot);
        Assert.Equal(2, pivot.Steps.Count);
        Assert.Equal(("de", "en"), (pivot.Steps[0].SourceLanguage, pivot.Steps[0].TargetLanguage));
        Assert.Equal(("en", "ru"), (pivot.Steps[1].SourceLanguage, pivot.Steps[1].TargetLanguage));
    }

    [Fact]
    public void GeneratesValidBergamotConfigYaml()
    {
        var yaml = MozillaModelRegistry.GenerateBergamotConfigYaml(
            "model.deen.intgemm.alphas.bin",
            "vocab.deen.spm",
            "vocab.deen.spm",
            "lex.50.50.deen.s2t.bin");

        Assert.Contains("relative-paths: true", yaml);
        Assert.Contains("  - model.deen.intgemm.alphas.bin", yaml);
        Assert.Contains("  - vocab.deen.spm", yaml);
        Assert.Contains("shortlist:", yaml);
        Assert.Contains("  - lex.50.50.deen.s2t.bin", yaml);
    }
}
