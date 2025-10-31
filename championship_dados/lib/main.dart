import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Extension to provide `firstWhereOrNull` functionality.
extension IterableExtension<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T element) test) {
    for (final T element in this) {
      if (test(element)) {
        return element;
      }
    }
    return null;
  }
}

/// Player Data Model
class Player {
  final String name;
  final String id; // Unique ID for player identification

  Player({required this.name, String? id}) : id = id ?? UniqueKey().toString();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Player && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

/// Match Data Model
class Match {
  final Player player1;
  final Player player2;
  Player? winner;
  bool isPlayed;

  Match({
    required this.player1,
    required this.player2,
    this.winner,
    this.isPlayed = false,
  });
}

/// Player statistics within a group stage.
class GroupPlayerStats {
  final Player player;
  int wins;
  int losses;
  int draws; // Not used in current game logic, but good for future expansion
  int points; // Points awarded for matches (e.g., 3 for a win)

  GroupPlayerStats({
    required this.player,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.points = 0,
  });
}

/// Group Data Model
class Group {
  final String name;
  final List<Player> players;
  final List<Match> groupMatches; // Matches specifically for this group
  final Map<Player, GroupPlayerStats> playerStats; // Stats for players in this group

  Group({
    required this.name,
    required this.players,
  })  : groupMatches = <Match>[],
        playerStats = {
          for (Player player in players) player: GroupPlayerStats(player: player)
        };
}

/// Represents the result of a completed tournament (champion and runner-up).
class TournamentResult {
  final Player champion;
  final Player runnerUp;

  TournamentResult({required this.champion, required this.runnerUp});
}

/// Enum to represent the current phase of the tournament.
enum TournamentPhase {
  playerRegistration,
  groupStage,
  knockoutStage,
  finished,
  mundialStage, // New phase for the "Mundial" special tournament
  worldCupStage, // New phase for the "Copa do Mundo" special tournament
}

/// Tournament State Management (using ChangeNotifier from provider package)
class TournamentProvider extends ChangeNotifier {
  List<Player> _initialPlayers; // Made mutable to allow adding players
  List<Player> _eligiblePlayersForNextRound =
      <Player>[]; // Players who are eligible to play in the *next* generated matches (for knockout)
  List<Match> _currentRoundMatches = <Match>[]; // Matches for the current knockout round being played
  final List<Match> _allMatches = <Match>[]; // All matches played/to be played throughout the tournament
  Player? _champion;
  int _currentRoundNumber = 0;
  bool _tournamentStarted = false;
  bool _isDarkMode = false; // Added for theme management

  // Group Stage specific fields
  List<Group> _groups = <Group>[];
  TournamentPhase _currentPhase = TournamentPhase.playerRegistration;
  final List<Match> _allGroupStageMatches = <Match>[]; // All matches in group stage

  // Title History
  final Map<String, int> _titleHistory;

  // New fields for Mundial and Copa do Mundo
  final List<TournamentResult> _pastTournamentResults =
      <TournamentResult>[]; // Stores champion and runner-up of past tournaments
  int _regularTournamentsCompletedCount = 0; // Counts how many regular tournaments have finished
  final Map<String, String> _playerCountryMap; // Player name to country mapping

  // Configuration for group stage
  static const int _playersPerGroup = 4; // Max players per group
  static const int _playersToAdvanceFromGroup = 2; // How many advance from each group
  static const int _mundialPlayersCount = 4; // Number of players for Mundial
  static const int _worldCupInterval = 5; // Every 5 regular tournaments for Copa do Mundo

  TournamentProvider(List<String> playerNames)
      : _initialPlayers = playerNames.map<Player>((String name) => Player(name: name)).toList(),
        _titleHistory = <String, int>{
          'Parazika': 1,
          'Pietra': 1,
          'Guedes': 1,
          'Miguel': 1, // Added Miguel's title as requested
        },
        _playerCountryMap = <String, String>{
          'Parazika': 'Brasil',
          'Pietra': 'Argentina',
          'Beatriz': 'Alemanha',
          'Josupizza': 'Venezuela', // Changed to Venezuela
          'Roberto': 'Japão',
          'Miguel': 'Espanha',
          'Guedes': 'Portugal',
          'John': 'Inglaterra',
          'Pereira': 'Bélgica',
          'Vitão': 'Holanda',
          'Kauã': 'Uruguai',
          'Ian': 'Itália',
          'Ruanzin': 'Suíça',
          'Bracinho': 'Dinamarca',
          'Arthur': 'México',
          'Laís': 'Coreia do Sul',
          'Guiguiris': 'Croácia',
          'Mathias': 'Estados Unidos',
          'Nah': 'Canadá',
          'Pedrin': 'Austrália',
        } {
    // Ensure all initial players have a country, assign a generic one if not specified
    for (final Player player in _initialPlayers) {
      if (!_playerCountryMap.containsKey(player.name)) {
        _playerCountryMap[player.name] = 'País Genérico ${_playerCountryMap.length + 1}';
      }
    }
  }

  // Getters
  List<Player> get allPlayers => _initialPlayers;
  List<Match> get currentRoundMatches => _currentRoundMatches;
  List<Match> get allMatches => _allMatches;
  Player? get champion => _champion;
  int get currentRoundNumber => _currentRoundNumber;
  bool get tournamentStarted => _tournamentStarted;
  bool get isDarkMode => _isDarkMode;
  TournamentPhase get currentPhase => _currentPhase;
  List<Group> get groups => _groups;
  List<Match> get allGroupStageMatches => _allGroupStageMatches;
  Map<String, int> get titleHistory => _titleHistory;
  List<TournamentResult> get pastTournamentResults => _pastTournamentResults;
  int get regularTournamentsCompletedCount => _regularTournamentsCompletedCount;
  Map<String, String> get playerCountryMap => _playerCountryMap;

  /// Returns true if the tournament has concluded (a champion is crowned or no more players).
  bool get isTournamentOver => _currentPhase == TournamentPhase.finished;

  /// Returns the next unplayed match based on the current tournament phase.
  Match? get nextMatchToPlay {
    if (_currentPhase == TournamentPhase.groupStage) {
      return _allGroupStageMatches.firstWhereOrNull((Match match) => !match.isPlayed);
    } else if (_currentPhase == TournamentPhase.knockoutStage ||
        _currentPhase == TournamentPhase.mundialStage ||
        _currentPhase == TournamentPhase.worldCupStage) {
      return _currentRoundMatches.firstWhereOrNull((Match match) => !match.isPlayed);
    }
    return null; // Not in an active match-playing phase
  }

  /// Returns the country name for a given player name.
  String getCountryForPlayer(String playerName) {
    return _playerCountryMap[playerName] ?? 'País Desconhecido';
  }

  /// Toggles the application's theme mode (light/dark).
  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  /// Adds a new player to the tournament participants list.
  /// Can only be called before the tournament starts (during player registration phase).
  void addPlayer(String playerName) {
    if (_currentPhase != TournamentPhase.playerRegistration) {
      return; // Cannot add players after tournament has started
    }
    final String trimmedName = playerName.trim();
    if (trimmedName.isNotEmpty) {
      final Player newPlayer = Player(name: trimmedName);
      _initialPlayers.add(newPlayer);
      // Assign a default country if not already mapped
      if (!_playerCountryMap.containsKey(newPlayer.name)) {
        _playerCountryMap[newPlayer.name] = 'País Genérico ${_playerCountryMap.length + 1}';
      }
      notifyListeners();
    }
  }

  /// Resets the tournament state to allow a new tournament to be started, keeping current players.
  void resetForNewTournament() {
    _tournamentStarted = false;
    _currentRoundNumber = 0;
    _allMatches.clear();
    _champion = null;
    _currentRoundMatches.clear();
    _allGroupStageMatches.clear();
    _groups.clear();
    _eligiblePlayersForNextRound.clear();
    _currentPhase = TournamentPhase.playerRegistration;
    // Do not clear _titleHistory, _pastTournamentResults, _regularTournamentsCompletedCount, _playerCountryMap here.
    notifyListeners();
  }

  /// Starts the tournament, setting up either group stage or directly knockout.
  void startTournament() {
    if (_tournamentStarted) return; // Only start once
    if (_initialPlayers.length < 2) {
      return; // Need at least 2 players to start a tournament
    }

    // Check if it's time for Copa do Mundo first based on regular tournaments completed
    if (_regularTournamentsCompletedCount > 0 && (_regularTournamentsCompletedCount % _worldCupInterval == 0)) {
      startCopaDoMundoTournament();
      return;
    }

    _tournamentStarted = true;
    _currentRoundNumber = 0;
    _allMatches.clear();
    _champion = null;
    _currentRoundMatches.clear();
    _allGroupStageMatches.clear();
    _groups.clear();
    _eligiblePlayersForNextRound.clear();

    // Decide if group stage is needed based on player count
    if (_initialPlayers.length >= _playersPerGroup * _playersToAdvanceFromGroup) {
      _currentPhase = TournamentPhase.groupStage;
      _setupGroupStage();
    } else {
      // Not enough players for a meaningful group stage, go straight to knockout
      _currentPhase = TournamentPhase.knockoutStage;
      _eligiblePlayersForNextRound = List<Player>.from(_initialPlayers);
      _generateNextRoundMatches(); // Generate first knockout round
    }
    notifyListeners();
  }

  /// Starts a special "Mundial" tournament with the last 4 eligible champions/runners-up.
  void startMundialTournament() {
    final List<Player> mundialPlayers = _getMundialEligiblePlayers();
    if (mundialPlayers.length < _mundialPlayersCount) {
      // Not enough unique players from history or initial players to form a Mundial bracket.
      // In a real app, this might show an error message.
      return;
    }

    _tournamentStarted = true; // Mark as started for the UI flow
    _currentPhase = TournamentPhase.mundialStage;
    _currentRoundNumber = 0;
    _allMatches.clear(); // Clear matches for this new tournament type
    _champion = null;
    _currentRoundMatches.clear();
    _allGroupStageMatches.clear();
    _groups.clear();

    _eligiblePlayersForNextRound = mundialPlayers;
    _generateNextRoundMatches(); // Generate semi-finals
    notifyListeners();
  }

  /// Starts a special "Copa do Mundo" tournament involving all registered players.
  void startCopaDoMundoTournament() {
    if (_initialPlayers.length < 2) {
      return; // Need at least 2 players for Copa
    }
    _tournamentStarted = true;
    _currentPhase = TournamentPhase.worldCupStage;
    _currentRoundNumber = 0;
    _allMatches.clear();
    _champion = null;
    _currentRoundMatches.clear();
    _allGroupStageMatches.clear();
    _groups.clear();

    _eligiblePlayersForNextRound = List<Player>.from(_initialPlayers);
    _generateNextRoundMatches(); // Generate first knockout round for Copa
    notifyListeners();
  }

  /// Helper to get unique players from a list, prioritizing recent ones, up to `count`.
  List<Player> _getUniquePlayers(List<Player> source, int count) {
    final List<Player> uniquePlayers = <Player>[];
    final Set<String> playerIds = <String>{};
    for (final Player p in source.reversed) {
      // Iterate in reverse to get most recent first
      if (!playerIds.contains(p.id)) {
        uniquePlayers.add(p);
        playerIds.add(p.id);
        if (uniquePlayers.length == count) break;
      }
    }
    return uniquePlayers;
  }

  /// Determines the 4 eligible players for the Mundial tournament.
  /// Prioritizes recent champions, then recent runners-up, filling with other players if necessary.
  List<Player> _getMundialEligiblePlayers() {
    final List<Player> candidates = <Player>[];
    // Collect all past champions and runners-up, most recent first
    for (final TournamentResult result in _pastTournamentResults.reversed) {
      candidates.add(result.champion);
      candidates.add(result.runnerUp);
    }

    List<Player> eligible = _getUniquePlayers(candidates, _mundialPlayersCount);

    // If not enough unique players from history, fill with other active players
    if (eligible.length < _mundialPlayersCount) {
      final List<Player> remainingPlayers = List<Player>.from(_initialPlayers)
          .where((Player p) => !eligible.any((Player e) => e.id == p.id))
          .toList()
        ..shuffle();
      while (eligible.length < _mundialPlayersCount && remainingPlayers.isNotEmpty) {
        eligible.add(remainingPlayers.removeLast());
      }
    }

    return eligible;
  }

  /// Sets up the group stage by dividing players into groups and generating round-robin matches.
  void _setupGroupStage() {
    final List<Player> shuffledPlayers = List<Player>.from(_initialPlayers)..shuffle();
    _groups.clear();

    // Determine the number of groups, ensuring at least one
    int groupCount = (shuffledPlayers.length / _playersPerGroup).ceil();
    if (groupCount == 0 && shuffledPlayers.isNotEmpty) {
      groupCount = 1;
    }
    if (shuffledPlayers.isEmpty) return; // No players, no groups needed

    final List<List<Player>> tempGroups = List<List<Player>>.generate(groupCount, (int index) => <Player>[]);

    // Distribute players into groups as evenly as possible
    for (int i = 0; i < shuffledPlayers.length; i++) {
      tempGroups[i % groupCount].add(shuffledPlayers[i]);
    }

    for (int i = 0; i < groupCount; i++) {
      final List<Player> groupPlayers = tempGroups[i];
      if (groupPlayers.isEmpty) continue; // Skip if a group ended up empty

      final Group group = Group(
        name: 'Grupo ${String.fromCharCode('A'.codeUnitAt(0) + i)}',
        players: groupPlayers,
      );
      _groups.add(group);

      // Generate round-robin matches for this group
      final List<Match> groupMatches = _generateRoundRobinMatches(groupPlayers);
      group.groupMatches.addAll(groupMatches);
      _allGroupStageMatches.addAll(groupMatches);
      _allMatches.addAll(groupMatches); // Add to overall match history
    }
    _currentRoundNumber = 1; // Group stage can be considered round 1
  }

  /// Helper to generate all unique round-robin matches for a given list of players.
  List<Match> _generateRoundRobinMatches(List<Player> players) {
    final List<Match> matches = <Match>[];
    if (players.length < 2) return matches; // Cannot form matches with less than 2 players

    for (int i = 0; i < players.length; i++) {
      for (int j = i + 1; j < players.length; j++) {
        matches.add(Match(player1: players[i], player2: players[j]));
      }
    }
    return matches;
  }

  /// Records the result of a match, updates the tournament state, and potentially advances to the next stage/round.
  void recordMatchResult(Match match, Player winner) {
    if (!match.isPlayed) {
      match.winner = winner;
      match.isPlayed = true;

      if (_currentPhase == TournamentPhase.groupStage) {
        // Find the group this match belongs to and update stats
        Group? targetGroup;
        for (final Group group in _groups) {
          if (group.players.contains(match.player1) && group.players.contains(match.player2)) {
            targetGroup = group;
            break;
          }
        }

        if (targetGroup != null) {
          // Update winner stats
          targetGroup.playerStats[winner]!.wins++;
          targetGroup.playerStats[winner]!.points += 3; // 3 points for a win

          // Update loser stats
          final Player loser = (winner == match.player1) ? match.player2 : match.player1;
          targetGroup.playerStats[loser]!.losses++;
        }

        // Check if all group matches are played
        final bool allGroupMatchesPlayed = _allGroupStageMatches.every((Match m) => m.isPlayed);
        if (allGroupMatchesPlayed) {
          _transitionToKnockoutStage();
        }
      } else if (_currentPhase == TournamentPhase.knockoutStage ||
          _currentPhase == TournamentPhase.mundialStage ||
          _currentPhase == TournamentPhase.worldCupStage) {
        // Collect winners for the next knockout round
        _eligiblePlayersForNextRound.add(winner);

        // Check if all matches in the current knockout round are played
        final bool allCurrentKnockoutMatchesPlayed = _currentRoundMatches.every((Match m) => m.isPlayed);

        if (allCurrentKnockoutMatchesPlayed) {
          _generateNextRoundMatches(); // Generate new matches for the next knockout stage
        }
      }
      notifyListeners();
    }
  }

  /// Helper method to update the champion's title count and record the tournament result.
  void _recordTournamentChampion(Player champion, Player runnerUp) {
    _titleHistory.update(champion.name, (int count) => count + 1, ifAbsent: () => 1);
    _pastTournamentResults.add(TournamentResult(champion: champion, runnerUp: runnerUp));
  }

  /// Transitions the tournament from the group stage to the knockout stage.
  void _transitionToKnockoutStage() {
    _currentPhase = TournamentPhase.knockoutStage;
    _currentRoundNumber = 0; // Reset round number for knockout stage
    _eligiblePlayersForNextRound.clear(); // Clear for advancing players from groups

    // Determine players advancing from each group
    for (final Group group in _groups) {
      final List<GroupPlayerStats> sortedStats = group.playerStats.values.toList()
        ..sort((GroupPlayerStats a, GroupPlayerStats b) => b.points.compareTo(a.points)); // Sort by points descending

      // Take top N players from each group to advance
      for (int i = 0; i < min(sortedStats.length, _playersToAdvanceFromGroup); i++) {
        _eligiblePlayersForNextRound.add(sortedStats[i].player);
      }
    }

    // Handle cases where not enough players advance for a full knockout bracket
    if (_eligiblePlayersForNextRound.length < 2) {
      // If only one player advanced, they are champion. If zero, find overall best by points.
      if (_eligiblePlayersForNextRound.isNotEmpty) {
        _champion = _eligiblePlayersForNextRound.first;
        // In this specific edge case (e.g. 1 player advances from groups, no matches),
        // there is no runner-up from a final match. Just record title for champion.
        _titleHistory.update(_champion!.name, (int count) => count + 1, ifAbsent: () => 1);
      } else {
        // Fallback: if no one advanced, find the player with the highest total points across all groups
        Player? overallBestPlayer;
        int maxPoints = -1;
        for (final Group group in _groups) {
          for (final GroupPlayerStats stats in group.playerStats.values) {
            if (stats.points > maxPoints) {
              maxPoints = stats.points;
              overallBestPlayer = stats.player;
            }
          }
        }
        _champion = overallBestPlayer;
        if (_champion != null) {
          _titleHistory.update(_champion!.name, (int count) => count + 1, ifAbsent: () => 1);
        }
      }
      _currentPhase = TournamentPhase.finished;
    } else {
      _generateNextRoundMatches(); // Start the first knockout round
    }
    notifyListeners();
  }

  /// Generates matches for the next knockout round based on the `_eligiblePlayersForNextRound`.
  void _generateNextRoundMatches() {
    if (_currentPhase != TournamentPhase.knockoutStage &&
        _currentPhase != TournamentPhase.mundialStage &&
        _currentPhase != TournamentPhase.worldCupStage) return;

    if (_eligiblePlayersForNextRound.isEmpty) {
      _champion = null;
      _currentRoundMatches.clear();
      _currentPhase = TournamentPhase.finished;
      notifyListeners();
      return;
    }

    if (_eligiblePlayersForNextRound.length == 1) {
      _champion = _eligiblePlayersForNextRound.first;
      _currentRoundMatches.clear(); // No more matches for this tournament

      Player? runnerUp;
      // The runner-up is the loser of the match that the champion won to become the sole remaining player.
      Match? finalMatch;
      for (int i = _allMatches.length - 1; i >= 0; i--) {
        if (_allMatches[i].isPlayed &&
            (_allMatches[i].player1 == _champion || _allMatches[i].player2 == _champion)) {
          // Found the most recent match the champion played and won
          // We need to ensure this is truly the 'final' match that led to the championship
          // By iterating backwards, we get the most recent *played* match involving the champion.
          // This implicitly assumes the last match the champion won is the decisive one.
          finalMatch = _allMatches[i];
          break;
        }
      }

      if (finalMatch != null && finalMatch.winner == _champion) {
        runnerUp = (finalMatch.player1 == _champion) ? finalMatch.player2 : finalMatch.player1;
      }

      if (_champion != null && runnerUp != null) {
        _recordTournamentChampion(_champion!, runnerUp);
      } else if (_champion != null) {
        // If champion is determined but no runner-up from a final match (e.g., initial single player, or multiple byes)
        // Record only the champion's title, but don't add to _pastTournamentResults for Mundial eligibility.
        _titleHistory.update(_champion!.name, (int count) => count + 1, ifAbsent: () => 1);
      }

      // Only increment regular tournament count if it's a regular knockout stage
      if (_currentPhase == TournamentPhase.knockoutStage) {
        _regularTournamentsCompletedCount++;
      }

      _currentPhase = TournamentPhase.finished; // Tournament phase is finished after a champion is crowned
      notifyListeners();
      return;
    }

    _currentRoundNumber++; // Increment knockout round number
    _currentRoundMatches.clear();
    _eligiblePlayersForNextRound.shuffle(); // Randomize pairings for fairness

    final List<Player> playersToPair = List<Player>.from(_eligiblePlayersForNextRound);
    _eligiblePlayersForNextRound.clear(); // Clear for collecting winners of this new round

    // Handle bye player if there's an odd number of players
    if (playersToPair.length % 2 != 0) {
      final Player byePlayer = playersToPair.removeLast(); // Last player gets a bye
      _eligiblePlayersForNextRound.add(byePlayer); // Bye player advances immediately
    }

    // Create matches from the remaining players
    for (int i = 0; i < playersToPair.length; i += 2) {
      final Match match = Match(
        player1: playersToPair[i],
        player2: playersToPair[i + 1],
      );
      _currentRoundMatches.add(match);
      _allMatches.add(match); // Keep track of all matches ever created
    }
    notifyListeners();
  }
}

/// The main function that starts the app
void main() => runApp(
      ChangeNotifierProvider<TournamentProvider>(
        create: (BuildContext context) => TournamentProvider(<String>[
          'Pietra',
          'Beatriz',
          'Josupizza',
          'Roberto',
          'Miguel',
          'Guedes',
          'John',
          'Pereira',
          'Vitão',
          'Kauã',
          'Ian',
          'Ruanzin',
          'Bracinho',
          'Arthur',
          'Laís',
          'Guiguiris',
          'Mathias',
          'Nah',
          'Pedrin',
          'Parazika',
        ]),
        builder: (BuildContext context, Widget? child) => const AplicativoJogodeDados(),
      ),
    );

/// Root (base) of the app. Defines the theme and initial flow.
class AplicativoJogodeDados extends StatelessWidget {
  const AplicativoJogodeDados({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TournamentProvider>(
      builder: (BuildContext context, TournamentProvider tournament, Widget? child) {
        return MaterialApp(
          title: 'Campeonato de Dados',
          theme: ThemeData(
            primarySwatch: Colors.blue,
            brightness: Brightness.light,
            visualDensity: VisualDensity.adaptivePlatformDensity,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
          ),
          darkTheme: ThemeData(
            primarySwatch: Colors.indigo,
            brightness: Brightness.dark,
            visualDensity: VisualDensity.adaptivePlatformDensity,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.indigo,
              foregroundColor: Colors.white,
            ),
            scaffoldBackgroundColor: Colors.grey[900],
            cardColor: Colors.grey[850],
            textTheme: const TextTheme(
              bodyLarge: TextStyle(color: Colors.white),
              bodyMedium: TextStyle(color: Colors.white70),
              titleLarge: TextStyle(color: Colors.white),
              titleMedium: TextStyle(color: Colors.white),
              titleSmall: TextStyle(color: Colors.white),
              labelLarge: TextStyle(color: Colors.white),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigoAccent,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          themeMode: tournament.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: const TournamentHomePage(),
        );
      },
    );
  }
}

/// Widget to display player name and their dice rolls.
class PlayerDiceColumn extends StatelessWidget {
  final String playerName;
  final List<int> diceRolls;
  final Map<int, String> imagesDados;

  const PlayerDiceColumn({
    super.key,
    required this.playerName,
    required this.diceRolls,
    required this.imagesDados,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
            child: Text(
              playerName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: diceRolls.map<Widget>((int valor) {
              return Padding(
                padding: const EdgeInsets.all(4.0),
                child: Image.network(
                  imagesDados[valor]!, // Get the URL from the map using the dice 'valor'
                  width: 50,
                  height: 50,
                  errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) =>
                      const Icon(Icons.error, size: 40),
                ),
              );
            }).toList(), // Convert the result back to a list of widgets
          ),
        ],
      ),
    );
  }
}

/// Main game screen for a single match.
class TelaJogodeDados extends StatefulWidget {
  final Player player1;
  final Player player2;
  final Function(Player winner) onMatchFinished; // Callback for when a match concludes
  final String displayPlayer1Name; // Name to show in UI for player 1 (can be country)
  final String displayPlayer2Name; // Name to show in UI for player 2 (can be country)

  const TelaJogodeDados({
    super.key,
    required this.player1,
    required this.player2,
    required this.onMatchFinished,
    required this.displayPlayer1Name, // Now required
    required this.displayPlayer2Name, // Now required
  });

  // Mapear as associações do número dado referente ao link (fixed malformed URLs)
  static const Map<int, String> imagensDados = <int, String>{
    1: 'https://i.imgur.com/1xqPfjc.png',
    2: 'https://i.imgur.com/5ClIegB.png',
    3: 'https://i.imgur.com/hjqY13x.png',
    4: 'https://i.imgur.com/CfJnQt0.png',
    5: 'https://i.imgur.com/6oWpSbf.png',
    6: 'https://i.imgur.com/drgfo7s.png',
  };

  @override
  State<TelaJogodeDados> createState() => _EstadoTelaJogoDeDados();
}

class _EstadoTelaJogoDeDados extends State<TelaJogodeDados> {
  final Random _aleatorio = Random(); // Random number generator
  List<int> _lancamentosJogador1 = <int>[1, 1, 1];
  List<int> _lancamentosJogador2 = <int>[1, 1, 1];
  String _mensagemResultado = ''; // Result message for the round

  /// Calculates the score for a list of dice rolls, applying multipliers for combinations.
  int _calcularPontuacao(List<int> lancamentos) {
    final int soma = lancamentos.reduce((int a, int b) => a + b);
    final int valoresUnicos = lancamentos.toSet().length; // `toSet` removes duplicates
    if (valoresUnicos == 1) {
      // Ex: [5,5,5]. Three identical = 3x the sum
      return soma * 3;
    } else if (valoresUnicos == 2) {
      // Ex: [4,4,1]. Two identical = 2x the sum
      return soma * 2;
    } else {
      return soma;
    }
  }

  /// Function called by the button to roll the dice.
  void _lancarDados() {
    setState(() {
      _lancamentosJogador1 = List<int>.generate(3, (int _) => _aleatorio.nextInt(6) + 1);
      _lancamentosJogador2 = List<int>.generate(3, (int _) => _aleatorio.nextInt(6) + 1);

      final int pontuacao1 = _calcularPontuacao(_lancamentosJogador1);
      final int pontuacao2 = _calcularPontuacao(_lancamentosJogador2);

      if (pontuacao1 > pontuacao2) {
        _mensagemResultado = '${widget.displayPlayer1Name} venceu ($pontuacao1 x $pontuacao2)';
        widget.onMatchFinished(widget.player1); // Report winner via callback
      } else if (pontuacao2 > pontuacao1) {
        _mensagemResultado = '${widget.displayPlayer2Name} venceu ($pontuacao2 x $pontuacao1)';
        widget.onMatchFinished(widget.player2); // Report winner via callback
      } else {
        _mensagemResultado = 'Empate! Joguem novamente.';
        // If it's a tie, don't call onMatchFinished, keep the button active.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool matchDecided = _mensagemResultado.contains('venceu');

    return Scaffold(
      appBar: AppBar(title: const Text('Jogo de Dados')),
      body: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              PlayerDiceColumn(
                playerName: widget.displayPlayer1Name,
                diceRolls: _lancamentosJogador1,
                imagesDados: TelaJogodeDados.imagensDados,
              ),
              PlayerDiceColumn(
                playerName: widget.displayPlayer2Name,
                diceRolls: _lancamentosJogador2,
                imagesDados: TelaJogodeDados.imagensDados,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            _mensagemResultado,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const Spacer(), // Pushes content upwards
          if (!matchDecided) // Show "Jogar Dados" button if match isn't decided
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton(
                onPressed: _lancarDados,
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                child: const Text('Jogar Dados'),
              ),
            ),
          if (matchDecided) // Show "Voltar ao Campeonato" button once match is decided
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // Go back to the tournament overview
                },
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                child: const Text('Voltar ao Campeonato'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Screen to display the title history of players.
class TitleHistoryScreen extends StatelessWidget {
  const TitleHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Histórico de Títulos'),
      ),
      body: Consumer<TournamentProvider>(
        builder: (BuildContext context, TournamentProvider tournament, Widget? child) {
          if (tournament.titleHistory.isEmpty) {
            return const Center(
              child: Text(
                'Nenhum título registrado ainda.',
                style: TextStyle(fontSize: 18),
              ),
            );
          }

          // Convert map to a list of entries for sorting
          final List<MapEntry<String, int>> sortedTitles = tournament.titleHistory.entries.toList();
          sortedTitles.sort((MapEntry<String, int> a, MapEntry<String, int> b) {
            final int countComparison = b.value.compareTo(a.value); // Descending count
            if (countComparison != 0) return countComparison;
            return a.key.compareTo(b.key); // Ascending name
          });

          return ListView.builder(
            itemCount: sortedTitles.length,
            itemBuilder: (BuildContext context, int index) {
              final MapEntry<String, int> entry = sortedTitles[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).primaryColor,
                    child: Text(
                      '${entry.value}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Text(
                    entry.key,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text('Títulos: ${entry.value}'),
                  trailing: const Icon(Icons.emoji_events),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Tournament Home Page
/// Displays tournament status, players, and allows advancing through matches.
class TournamentHomePage extends StatefulWidget {
  const TournamentHomePage({super.key});

  @override
  State<TournamentHomePage> createState() => _TournamentHomePageState();
}

class _TournamentHomePageState extends State<TournamentHomePage> {
  final TextEditingController _newPlayerController = TextEditingController();

  @override
  void dispose() {
    _newPlayerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TournamentProvider>(
      builder: (BuildContext context, TournamentProvider tournament, Widget? child) {
        Widget bodyContent;
        String appBarTitle;

        switch (tournament.currentPhase) {
          case TournamentPhase.playerRegistration:
            appBarTitle = 'Registro de Jogadores';
            bodyContent = _buildPlayerRegistration(tournament);
            break;
          case TournamentPhase.groupStage:
            appBarTitle = 'Fase de Grupos - Rodada ${tournament.currentRoundNumber}';
            bodyContent = _buildGroupStage(tournament);
            break;
          case TournamentPhase.knockoutStage:
            appBarTitle = 'Fase Eliminatória - Rodada ${tournament.currentRoundNumber}';
            bodyContent = _buildKnockoutStage(tournament, false); // Regular knockout
            break;
          case TournamentPhase.mundialStage:
            appBarTitle = 'Mundial de Dados - Rodada ${tournament.currentRoundNumber}';
            bodyContent = _buildKnockoutStage(tournament, false); // Mundial uses player names
            break;
          case TournamentPhase.worldCupStage:
            appBarTitle = 'Copa do Mundo - Rodada ${tournament.currentRoundNumber}';
            bodyContent = _buildKnockoutStage(tournament, true); // Copa uses country names
            break;
          case TournamentPhase.finished:
            appBarTitle = 'Campeonato Finalizado';
            bodyContent = _buildTournamentFinished(tournament);
            break;
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(appBarTitle),
            actions: <Widget>[
              IconButton(
                icon: Icon(tournament.isDarkMode ? Icons.light_mode : Icons.dark_mode),
                onPressed: tournament.toggleTheme,
              ),
              IconButton(
                icon: const Icon(Icons.history_edu), // Icon for title history
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const TitleHistoryScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          body: bodyContent,
        );
      },
    );
  }

  Widget _buildPlayerRegistration(TournamentProvider tournament) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Adicionar Jogadores:', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          TextField(
            controller: _newPlayerController,
            decoration: InputDecoration(
              labelText: 'Nome do Jogador',
              suffixIcon: IconButton(
                icon: const Icon(Icons.add),
                onPressed: () {
                  tournament.addPlayer(_newPlayerController.text);
                  _newPlayerController.clear();
                },
              ),
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (String value) {
              tournament.addPlayer(value);
              _newPlayerController.clear();
            },
          ),
          const SizedBox(height: 20),
          Text('Jogadores Registrados (${tournament.allPlayers.length}):',
              style: Theme.of(context).textTheme.titleLarge),
          Expanded(
            child: ListView.builder(
              itemCount: tournament.allPlayers.length,
              itemBuilder: (BuildContext context, int index) {
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${index + 1}')),
                    title: Text(tournament.allPlayers[index].name),
                    subtitle: Text(tournament.getCountryForPlayer(tournament.allPlayers[index].name)), // Show country
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.bottomCenter,
            child: ElevatedButton(
              onPressed: tournament.allPlayers.length >= 2 ? tournament.startTournament : null,
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
              child: const Text('Iniciar Campeonato'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupStage(TournamentProvider tournament) {
    final Match? nextMatch = tournament.nextMatchToPlay;
    final bool allGroupMatchesPlayed = tournament.allGroupStageMatches.every((Match m) => m.isPlayed);

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            children: tournament.groups.map<Widget>((Group group) {
              return Card(
                margin: const EdgeInsets.all(8.0),
                child: ExpansionTile(
                  title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: _buildGroupStatsTable(group),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text('Partidas do Grupo:', style: TextStyle(fontWeight: FontWeight.bold)),
                          ...group.groupMatches.map<Widget>((Match match) {
                            return ListTile(
                              title: Text('${match.player1.name} vs ${match.player2.name}'),
                              trailing: match.isPlayed
                                  ? Text('Vencedor: ${match.winner!.name}')
                                  : const Text('Aguardando'),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        if (!allGroupMatchesPlayed && nextMatch != null)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => TelaJogodeDados(
                      player1: nextMatch.player1,
                      player2: nextMatch.player2,
                      displayPlayer1Name: nextMatch.player1.name,
                      displayPlayer2Name: nextMatch.player2.name,
                      onMatchFinished: (Player winner) {
                        Provider.of<TournamentProvider>(context, listen: false)
                            .recordMatchResult(nextMatch, winner);
                        // No need to pop here, TelaJogodeDados handles its own navigation back
                      },
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
              child: const Text('Jogar Próxima Partida do Grupo'),
            ),
          ),
        if (allGroupMatchesPlayed && tournament.currentPhase == TournamentPhase.groupStage)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Todas as partidas do grupo foram jogadas. Avançando para a fase eliminatória...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
      ],
    );
  }

  Widget _buildGroupStatsTable(Group group) {
    // Sort player stats by points, then wins, then name
    final List<GroupPlayerStats> sortedStats = group.playerStats.values.toList()
      ..sort((GroupPlayerStats a, GroupPlayerStats b) {
        final int pointComparison = b.points.compareTo(a.points);
        if (pointComparison != 0) return pointComparison;
        final int winComparison = b.wins.compareTo(a.wins);
        if (winComparison != 0) return winComparison;
        return a.player.name.compareTo(b.player.name);
      });

    return Table(
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
      },
      border: TableBorder.all(color: Theme.of(context).dividerColor),
      children: <TableRow>[
        TableRow(
          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1)),
          children: const <Widget>[
            Padding(
                padding: EdgeInsets.all(8.0),
                child: Text('Jogador', style: TextStyle(fontWeight: FontWeight.bold))),
            Padding(
                padding: EdgeInsets.all(8.0),
                child: Text('V', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
            Padding(
                padding: EdgeInsets.all(8.0),
                child: Text('D', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
            Padding(
                padding: EdgeInsets.all(8.0),
                child: Text('Pts', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        ...sortedStats.map<TableRow>((GroupPlayerStats stats) {
          return TableRow(
            children: <Widget>[
              Padding(padding: const EdgeInsets.all(8.0), child: Text(stats.player.name)),
              Padding(padding: const EdgeInsets.all(8.0), child: Text('${stats.wins}', textAlign: TextAlign.center)),
              Padding(padding: const EdgeInsets.all(8.0), child: Text('${stats.losses}', textAlign: TextAlign.center)),
              Padding(padding: const EdgeInsets.all(8.0), child: Text('${stats.points}', textAlign: TextAlign.center)),
            ],
          );
        }).toList(),
      ],
    );
  }

  Widget _buildKnockoutStage(TournamentProvider tournament, bool useCountryNames) {
    final bool allCurrentRoundMatchesPlayed = tournament.currentRoundMatches.every((Match m) => m.isPlayed);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Rodada ${tournament.currentRoundNumber}',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: tournament.currentRoundMatches.length,
            itemBuilder: (BuildContext context, int index) {
              final Match match = tournament.currentRoundMatches[index];
              final String player1DisplayName =
                  useCountryNames ? tournament.getCountryForPlayer(match.player1.name) : match.player1.name;
              final String player2DisplayName =
                  useCountryNames ? tournament.getCountryForPlayer(match.player2.name) : match.player2.name;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: ListTile(
                  title: Text('$player1DisplayName vs $player2DisplayName',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: match.isPlayed
                      ? Text('Vencedor: ${useCountryNames ? tournament.getCountryForPlayer(match.winner!.name) : match.winner!.name}')
                      : const Text('Clique para jogar'),
                  trailing: match.isPlayed
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : const Icon(Icons.play_arrow),
                  onTap: match.isPlayed
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) => TelaJogodeDados(
                                player1: match.player1,
                                player2: match.player2,
                                displayPlayer1Name: player1DisplayName,
                                displayPlayer2Name: player2DisplayName,
                                onMatchFinished: (Player winner) {
                                  Provider.of<TournamentProvider>(context, listen: false)
                                      .recordMatchResult(match, winner);
                                },
                              ),
                            ),
                          );
                        },
                ),
              );
            },
          ),
        ),
        if (!allCurrentRoundMatchesPlayed && tournament.currentRoundMatches.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Aguardando conclusão de todas as partidas desta rodada para a próxima...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
      ],
    );
  }

  Widget _buildTournamentFinished(TournamentProvider tournament) {
    final bool canStartMundial = tournament.pastTournamentResults.length >= 2;
    final bool isTimeForCopa = tournament.regularTournamentsCompletedCount > 0 &&
        (tournament.regularTournamentsCompletedCount % TournamentProvider._worldCupInterval == 0);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.emoji_events, size: 100, color: Colors.amber),
            const SizedBox(height: 20),
            if (tournament.champion != null)
              Text(
                'O CAMPEÃO É:',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            if (tournament.champion != null)
              Text(
                tournament.champion!.name,
                style: Theme.of(context).textTheme.displayLarge?.copyWith(color: Colors.amber, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            if (tournament.champion == null)
              Text(
                'Campeonato concluído sem um campeão claro.',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: () {
                Provider.of<TournamentProvider>(context, listen: false).resetForNewTournament();
              },
              icon: const Icon(Icons.replay),
              label: const Text('Novo Campeonato'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                textStyle: const TextStyle(fontSize: 18),
              ),
            ),
            const SizedBox(height: 20),
            if (canStartMundial)
              ElevatedButton.icon(
                onPressed: () {
                  Provider.of<TournamentProvider>(context, listen: false).startMundialTournament();
                },
                icon: const Icon(Icons.group),
                label: const Text('Iniciar Mundial de Dados'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  textStyle: const TextStyle(fontSize: 18),
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                ),
              ),
            if (isTimeForCopa && tournament.currentPhase != TournamentPhase.worldCupStage) // Prevent showing if already in Copa phase
              Column(
                children: <Widget>[
                  const SizedBox(height: 20),
                  Text(
                    '${tournament.regularTournamentsCompletedCount} Campeonatos Regulares Concluídos!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () {
                      Provider.of<TournamentProvider>(context, listen: false).startCopaDoMundoTournament();
                    },
                    icon: const Icon(Icons.public),
                    label: const Text('Iniciar Copa do Mundo'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                      textStyle: const TextStyle(fontSize: 18),
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}