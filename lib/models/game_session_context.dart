/// A context object that holds the parameters needed to start a game session.
/// This ensures strictly typed data passing between the Menu and Gameplay states.
class GameSessionContext {
  /// Whether this is a fresh new game generation.
  final bool isNewGame;

  /// The ID of the save slot to load. Null if [isNewGame] is true.
  final String? saveSlotId;

  const GameSessionContext.newGame() : isNewGame = true, saveSlotId = null;

  const GameSessionContext.load(this.saveSlotId) : isNewGame = false;

  @override
  String toString() =>
      'GameSessionContext(newGame: $isNewGame, slot: $saveSlotId)';
}
