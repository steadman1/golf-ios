/// The feature layer (DESIGN §5.1, §6.5): Home (five tabs), Setup, Lobby,
/// Queues, Watch, PassPlay, Tournament, History, Aces, Profile, Friends,
/// Flags, Deck, Puzzles, Tutorial, RuleDraft, Account, Settings, Router.
///
/// Depends on `GolfTable`; the app target depends on this module.
public enum GolfFeaturesScaffold: Sendable {
    /// Compile-time marker pinning this module's name.
    public static let moduleName: String = "GolfFeatures"
}
