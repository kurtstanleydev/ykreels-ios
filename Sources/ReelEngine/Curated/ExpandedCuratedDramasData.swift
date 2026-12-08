import Foundation
import ReelCore

/// Backward-compatible aliases pointing to verified v4 vertical drama entries.
public enum ExpandedCuratedDramasData {
    public static var finalBossDrama: Drama { CuratedCatalogData.janitorBillionaireStrikesBackDrama }
    public static var finalBossEpisodes: [Episode] { CuratedCatalogData.janitorBillionaireStrikesBackEpisodes }

    public static var ceoContractWifeDrama: Drama { CuratedCatalogData.marriedACeoReclaimedLegacyDrama }
    public static var ceoContractWifeEpisodes: [Episode] { CuratedCatalogData.marriedACeoReclaimedLegacyEpisodes }

    public static var cursedAlphaDrama: Drama { CuratedCatalogData.forbiddenAlphaDrama }
    public static var cursedAlphaEpisodes: [Episode] { CuratedCatalogData.forbiddenAlphaEpisodes }

    public static var fashionQueenDrama: Drama { CuratedCatalogData.queensOnlyGirlDrama }
    public static var fashionQueenEpisodes: [Episode] { CuratedCatalogData.queensOnlyGirlEpisodes }
}
