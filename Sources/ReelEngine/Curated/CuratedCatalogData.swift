import Foundation
import ReelCore

/// Pre-bundled, zero-latency v4 starter catalog containing 18 verified vertical AI & micro-dramas.
/// Matches `catalog.json` 100% with zero duplicate stream URLs and >=45s real episodes.
public enum CuratedCatalogData {
    public static let catalogVersion = 4
    public static let featuredDramaId = "married-a-ceo-reclaimed-legacy"

    static func makeEpisode(
        id: String,
        dramaId: String,
        ep: Int,
        title: String,
        synopsis: String,
        dur: Double,
        url: String,
        cover: String,
        quality: StreamQuality = .hd720p
    ) -> Episode {
        Episode(
            id: id,
            dramaId: dramaId,
            episodeNumber: ep,
            title: title,
            synopsis: synopsis,
            durationSeconds: dur,
            thumbnailURL: URL(string: cover),
            streamSources: [
                StreamSource(id: "\(id)-pri", url: URL(string: url)!, format: .mp4, quality: quality, isDefault: true)
            ],
            subtitles: [],
            isUnlocked: true,
            downloadState: .notDownloaded
        )
    }

    public static let allDramas: [Drama] = [
        marriedACeoReclaimedLegacyDrama,
        falseWeaklingTruePowerDrama,
        janitorBillionaireStrikesBackDrama,
        atlantisRisingTearsDrama,
        beggarHusbandDragonPrinceDrama,
        loserExHusbandGreatSaviorDrama,
        theSecondKeyDrama,
        maidsSecretHeirsDrama,
        rejectingPhoenixTamingDragonDrama,
        sheCameLuckyLittleStarDrama,
        theDonsDarlingDrama,
        roommateBenefitsDrama,
        youFiredATechGeniusDrama,
        tooLateToMissMeDrama,
        breakingMyBodyguardDrama,
        forbiddenAlphaDrama,
        privilegedNoblesDrama,
        queensOnlyGirlDrama
    ]

    public static let allCatalogItems: [DramaCatalogItem] = [
        DramaCatalogItem(drama: marriedACeoReclaimedLegacyDrama, episodes: marriedACeoReclaimedLegacyEpisodes),
        DramaCatalogItem(drama: falseWeaklingTruePowerDrama, episodes: falseWeaklingTruePowerEpisodes),
        DramaCatalogItem(drama: janitorBillionaireStrikesBackDrama, episodes: janitorBillionaireStrikesBackEpisodes),
        DramaCatalogItem(drama: atlantisRisingTearsDrama, episodes: atlantisRisingTearsEpisodes),
        DramaCatalogItem(drama: beggarHusbandDragonPrinceDrama, episodes: beggarHusbandDragonPrinceEpisodes),
        DramaCatalogItem(drama: loserExHusbandGreatSaviorDrama, episodes: loserExHusbandGreatSaviorEpisodes),
        DramaCatalogItem(drama: theSecondKeyDrama, episodes: theSecondKeyEpisodes),
        DramaCatalogItem(drama: maidsSecretHeirsDrama, episodes: maidsSecretHeirsEpisodes),
        DramaCatalogItem(drama: rejectingPhoenixTamingDragonDrama, episodes: rejectingPhoenixTamingDragonEpisodes),
        DramaCatalogItem(drama: sheCameLuckyLittleStarDrama, episodes: sheCameLuckyLittleStarEpisodes),
        DramaCatalogItem(drama: theDonsDarlingDrama, episodes: theDonsDarlingEpisodes),
        DramaCatalogItem(drama: roommateBenefitsDrama, episodes: roommateBenefitsEpisodes),
        DramaCatalogItem(drama: youFiredATechGeniusDrama, episodes: youFiredATechGeniusEpisodes),
        DramaCatalogItem(drama: tooLateToMissMeDrama, episodes: tooLateToMissMeEpisodes),
        DramaCatalogItem(drama: breakingMyBodyguardDrama, episodes: breakingMyBodyguardEpisodes),
        DramaCatalogItem(drama: forbiddenAlphaDrama, episodes: forbiddenAlphaEpisodes),
        DramaCatalogItem(drama: privilegedNoblesDrama, episodes: privilegedNoblesEpisodes),
        DramaCatalogItem(drama: queensOnlyGirlDrama, episodes: queensOnlyGirlEpisodes)
    ]
}
