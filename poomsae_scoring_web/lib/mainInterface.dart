import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/room_service.dart';
import '../screens/tournament_execution_screen.dart';
import '../models/tournament.dart';

class MainInterface extends StatefulWidget {
  final String? selectedPoomsae1;
  final String? selectedPoomsae2;
  final String? playerName;
  final String? teamName;
  final String? coachName;
  final String? roomId;
  final String? playerId;
  final Tournament? tournament;
  final int roundTimeSeconds;

  const MainInterface({
    super.key,
    this.selectedPoomsae1,
    this.selectedPoomsae2,
    this.playerName,
    this.teamName,
    this.coachName,
    this.roomId,
    this.playerId,
    this.tournament,
    this.roundTimeSeconds = 60,
  });

  @override
  _MainInterfaceState createState() => _MainInterfaceState();
}

class _MainInterfaceState extends State<MainInterface> with SingleTickerProviderStateMixin {
  late AnimationController _rotationController;
  late Animation<double> _rotationAnimation;
  Timer? _dotAnimationTimer;
  int _dotCount = 1;
  final RoomService _roomService = RoomService();

  // Database reference
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  // Judge scores - these will be updated from Firebase
  double rightJ1acc = 0.0, rightJ1pres = 0.0, rightJ2acc = 0.0, rightJ2pres = 0.0, rightJ3acc = 0.0, rightJ3pres = 0.0, rightJ4acc = 0.0, rightJ4pres = 0.0, rightJ5acc = 0.0, rightJ5pres = 0.0;
  double leftJ1acc = 0.0, leftJ1pres = 0.0, leftJ2acc = 0.0, leftJ2pres = 0.0, leftJ3acc = 0.0, leftJ3pres = 0.0, leftJ4acc = 0.0, leftJ4pres = 0.0, leftJ5acc = 0.0, leftJ5pres = 0.0;

  double totalPoints = 0.0, poomsae1AveAcc = 0.0, poomsae1AvePres = 0.0, poomsae1total = 0.0, poomsae2AveAcc = 0.0, poomsae2AvePres = 0.0, poomsae2total = 0.0;

  // Game state variables
  String gameState = 'idle'; // idle, firstRound, waitingFirstScore, showFirstResult, breakTime, prepareSecondRound, secondRound, waitingFinalScore, showFinalResult
  int remainingSeconds = 60; // Timer in seconds
  int get roundTimeSeconds => widget.roundTimeSeconds;
  bool isTimerRunning = false;
  bool showScores = false; // Control score visibility
  bool allScoresFilled = false; // Check if all 10 scores are non-zero
  bool showUpdateButton = false; // Show Update button when scores are ready
  
  @override
  void initState() {
    super.initState();
    
    // Initialize poomsae from widget parameters or default to 'Select'
    selectedPoomsae1 = widget.selectedPoomsae1 ?? 'Select';
    selectedPoomsae2 = widget.selectedPoomsae2 ?? 'Select';
    
    // Initialize rotation animation
    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rotationController, curve: Curves.easeInOut)
    );
    
    // Set up Firebase listeners for scores from mobile apps
    _setupFirebaseListeners();
    _startTimerTick();
    
    // Update UI to show selected poomsae
    setState(() {
      // Poomsae are already set from widget parameters
    });
  }
  
  @override
  void dispose() {
    _rotationController.dispose();
    _dotAnimationTimer?.cancel();
    super.dispose();
  }

  void _startTimerTick() {
    // Timer that ticks every second
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (isTimerRunning && mounted) {
        setState(() {
          if (remainingSeconds > 0) {
            remainingSeconds--;
          } else {
            isTimerRunning = false;
            // Handle what happens when timer reaches 0
            if (gameState == 'firstRound') {
              _waitForFirstScore();
            } else if (gameState == 'breakTime') {
              _prepareSecondRound();
            } else if (gameState == 'secondRound') {
              _waitForFinalScore();
            }
          }
        });
      }
      return mounted;
    });
  }

  void _startFirstRound() async {
    print('🎬 Starting First Round...');
    
    // Clear any old signals before starting
    if (widget.roomId != null) {
      try {
        await _database.child('rooms/${widget.roomId}/resetSignal').remove();
        await _database.child('rooms/${widget.roomId}/startSignal').remove();
        await _database.child('rooms/${widget.roomId}/timerSignal').remove();
        print('✅ Cleared old signals (reset, start, timer)');
      } catch (e) {
        print('⚠️ Error clearing old signals: $e');
      }
    }
    
    // Send start signal to mobile apps if roomId is available
    if (widget.roomId != null && widget.playerId != null) {
      try {
        await _roomService.sendStartSignal(
          roomId: widget.roomId!,
          judgeId: null, // null means signal is for all judges
          currentPlayer: {
            'id': widget.playerId!,
            'name': widget.playerName ?? '',
            'teamName': widget.teamName ?? '',
            'coachName': widget.coachName ?? '',
          },
          poomsae01: selectedPoomsae1,
          poomsae02: selectedPoomsae2,
          round: 'firstRound',
        );
        print('✅ Start signal sent to mobile apps');
      } catch (e) {
        print('❌ Error sending start signal: $e');
      }
    }
    
    // Send timer start signal to synchronize mobile timers
    if (widget.roomId != null) {
      try {
        await _database.child('rooms/${widget.roomId}/timerSignal').set({
          'action': 'start',
          'remainingSeconds': roundTimeSeconds,
          'round': 'firstRound',
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('✅ Timer start signal sent');
      } catch (e) {
        print('❌ Error sending timer signal: $e');
      }
    }
    
    // Reset all scores in Firebase to 0 before starting
    try {
      // Reset Poomsae 1 Left scores
      await _database.child('judges/poomsae1_left').set({
        'Judge01': {'Acc': 0, 'Pres': 0},
        'Judge02': {'Acc': 0, 'Pres': 0},
        'Judge03': {'Acc': 0, 'Pres': 0},
        'Judge04': {'Acc': 0, 'Pres': 0},
        'Judge05': {'Acc': 0, 'Pres': 0},
      });
      
      // Reset Poomsae 2 Right scores
      await _database.child('judges/poomsae2_right').set({
        'Judge01': {'Acc': 0, 'Pres': 0},
        'Judge02': {'Acc': 0, 'Pres': 0},
        'Judge03': {'Acc': 0, 'Pres': 0},
        'Judge04': {'Acc': 0, 'Pres': 0},
        'Judge05': {'Acc': 0, 'Pres': 0},
      });
      
      print('✅ Firebase scores cleared before starting round');
    } catch (e) {
      print('❌ Error clearing Firebase scores: $e');
    }
    
    // Reset local scores
    setState(() {
      leftJ1acc = 0.0; leftJ1pres = 0.0;
      leftJ2acc = 0.0; leftJ2pres = 0.0;
      leftJ3acc = 0.0; leftJ3pres = 0.0;
      leftJ4acc = 0.0; leftJ4pres = 0.0;
      leftJ5acc = 0.0; leftJ5pres = 0.0;
      
      rightJ1acc = 0.0; rightJ1pres = 0.0;
      rightJ2acc = 0.0; rightJ2pres = 0.0;
      rightJ3acc = 0.0; rightJ3pres = 0.0;
      rightJ4acc = 0.0; rightJ4pres = 0.0;
      rightJ5acc = 0.0; rightJ5pres = 0.0;
      
      totalPoints = 0.0;
      poomsae1AveAcc = 0.0;
      poomsae1AvePres = 0.0;
      poomsae1total = 0.0;
      poomsae2AveAcc = 0.0;
      poomsae2AvePres = 0.0;
      poomsae2total = 0.0;
      
      gameState = 'firstRound';
      remainingSeconds = roundTimeSeconds;
      isTimerRunning = true;
      showScores = false;
      allScoresFilled = false;
    });
    
    // Trigger rotation animation after state is set
    _rotationController.forward(from: 0);
  }

  void _stopTimer() async {
    setState(() {
      isTimerRunning = false;
    });
    
    // Send stop timer signal to mobile apps
    if (widget.roomId != null) {
      try {
        await _database.child('rooms/${widget.roomId}/timerSignal').set({
          'action': 'stop',
          'remainingSeconds': remainingSeconds,
          'round': gameState == 'firstRound' ? 'firstRound' : 'secondRound',
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('✅ Timer stop signal sent to mobile apps');
      } catch (e) {
        print('❌ Error sending stop timer signal: $e');
      }
    }
    
    // Auto-transition based on current state
    if (gameState == 'firstRound') {
      _waitForFirstScore();
    } else if (gameState == 'secondRound') {
      _waitForFinalScore();
    }
  }
  
  void _waitForFirstScore() {
    setState(() {
      gameState = 'waitingFirstScore';
      isTimerRunning = false;
      showScores = false;
      showUpdateButton = false;
    });
    _startDotAnimation();
  }
  
  void _updateFirstScore() {
    _stopDotAnimation();
    setState(() {
      gameState = 'showFirstResult';
      showScores = true;
      showUpdateButton = false;
    });
  }
  
  void _startBreakTime() {
    setState(() {
      gameState = 'breakTime';
      remainingSeconds = 30; // 30 seconds break
      isTimerRunning = true;
      showScores = false;
    });
  }
  
  void _prepareSecondRound() {
    setState(() {
      gameState = 'prepareSecondRound';
      isTimerRunning = false;
    });
  }
  
  void _waitForFinalScore() {
    setState(() {
      gameState = 'waitingFinalScore';
      isTimerRunning = false;
      showScores = false;
      showUpdateButton = false;
    });
    _startDotAnimation();
  }
  
  void _startDotAnimation() {
    _dotAnimationTimer?.cancel();
    _dotCount = 1;
    _dotAnimationTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (mounted && (gameState == 'waitingFirstScore' || gameState == 'waitingFinalScore')) {
        setState(() {
          _dotCount = (_dotCount % 6) + 1; // Cycle through 1 to 6 dots
        });
      } else {
        timer.cancel();
        _dotAnimationTimer = null;
      }
    });
  }
  
  void _stopDotAnimation() {
    _dotAnimationTimer?.cancel();
    _dotAnimationTimer = null;
  }
  
  void _updateFinalScore() {
    _stopDotAnimation();
    setState(() {
      gameState = 'showFinalResult';
      showScores = true;
      showUpdateButton = false;
    });
  }

  void _continueToSecondRound() async {
    // Handle different states when Continue is pressed
    if (gameState == 'showFirstResult') {
      // Start break time after first result shown
      _startBreakTime();
    } else if (gameState == 'prepareSecondRound') {
      // Start second round timer
      print('▶️ Starting Second Round Timer...');
      
      // Clear any old signals before starting second round
      if (widget.roomId != null) {
        try {
          await _database.child('rooms/${widget.roomId}/resetSignal').remove();
          await _database.child('rooms/${widget.roomId}/startSignal').remove();
          await _database.child('rooms/${widget.roomId}/timerSignal').remove();
          print('✅ Cleared old signals (reset, start, timer) before second round');
        } catch (e) {
          print('⚠️ Error clearing old signals: $e');
        }
      }
      
      // Send start signal for second round to mobile apps
      if (widget.roomId != null && widget.playerId != null) {
        try {
          await _roomService.sendStartSignal(
            roomId: widget.roomId!,
            judgeId: null, // null means signal is for all judges
            currentPlayer: {
              'id': widget.playerId!,
              'name': widget.playerName ?? '',
              'teamName': widget.teamName ?? '',
              'coachName': widget.coachName ?? '',
            },
            poomsae01: selectedPoomsae1,
            poomsae02: selectedPoomsae2,
            round: 'secondRound', // Different signal for second round
          );
          print('✅ Second round start signal sent to mobile apps');
        } catch (e) {
          print('❌ Error sending second round signal: $e');
        }
      }
      
      // Send timer start signal for second round
      if (widget.roomId != null) {
        try {
          await _database.child('rooms/${widget.roomId}/timerSignal').set({
            'action': 'start',
            'remainingSeconds': roundTimeSeconds,
            'round': 'secondRound',
            'timestamp': DateTime.now().toIso8601String(),
          });
          print('✅ Second round timer start signal sent');
        } catch (e) {
          print('❌ Error sending timer signal: $e');
        }
      }
      
      // Reset only Poomsae 2 (Right) scores in Firebase before second round
      try {
        await _database.child('judges/poomsae2_right').set({
          'Judge01': {'Acc': 0, 'Pres': 0},
          'Judge02': {'Acc': 0, 'Pres': 0},
          'Judge03': {'Acc': 0, 'Pres': 0},
          'Judge04': {'Acc': 0, 'Pres': 0},
          'Judge05': {'Acc': 0, 'Pres': 0},
        });
        
        print('✅ Poomsae 2 scores cleared before second round');
      } catch (e) {
        print('❌ Error clearing Poomsae 2 scores: $e');
      }
      
      setState(() {
        // Reset only right side local scores
        rightJ1acc = 0.0; rightJ1pres = 0.0;
        rightJ2acc = 0.0; rightJ2pres = 0.0;
        rightJ3acc = 0.0; rightJ3pres = 0.0;
        rightJ4acc = 0.0; rightJ4pres = 0.0;
        rightJ5acc = 0.0; rightJ5pres = 0.0;
        
        poomsae2AveAcc = 0.0;
        poomsae2AvePres = 0.0;
        poomsae2total = 0.0;
        
        gameState = 'secondRound';
        remainingSeconds = roundTimeSeconds;
        isTimerRunning = true;
      });
    }
  }

  void _endGame() async {
    setState(() {
      gameState = 'ended';
      isTimerRunning = false;
      showScores = true;
    });
    
    // Navigate back to tournament execution screen and update player score
    if (widget.tournament != null && widget.roomId != null && widget.playerId != null && mounted) {
      // Update player score in Firestore
      try {
        final firestore = FirebaseFirestore.instance;
        final playerRef = firestore
            .collection('tournaments')
            .doc(widget.tournament!.id)
            .collection('players')
            .doc(widget.playerId!);
        
        // Check if document exists, if not create it
        final playerDoc = await playerRef.get();
        if (!playerDoc.exists) {
          // Create the player document with initial data
          await playerRef.set({
            'id': widget.playerId!,
            'name': widget.playerName ?? '',
            'teamName': widget.teamName ?? '',
            'coachName': widget.coachName ?? '',
            'firstRoundScore': poomsae1total,
            'secondRoundScore': poomsae2total,
            'totalScore': totalPoints,
            'status': 'completed',
            'createdAt': DateTime.now().toIso8601String(),
          });
          print('✅ Player document created and scores saved: 1st=$poomsae1total, 2nd=$poomsae2total, Total=$totalPoints');
        } else {
          // Update existing document
          await playerRef.update({
            'firstRoundScore': poomsae1total,
            'secondRoundScore': poomsae2total,
            'totalScore': totalPoints,
            'status': 'completed',
          });
          print('✅ Player scores updated in Firestore: 1st=$poomsae1total, 2nd=$poomsae2total, Total=$totalPoints');
        }
      } catch (e) {
        print('❌ Error updating player score: $e');
        // Try to show error to user if possible
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error saving player score: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
      
      // Navigate back
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => TournamentExecutionScreen(
            tournament: widget.tournament!,
            roomId: widget.roomId!,
          ),
        ),
      );
    }
  }

  void _showResetDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: Text(
            'Reset Round',
            style: GoogleFonts.acme(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select reset option:',
                style: GoogleFonts.acme(
                  color: Colors.white70,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _resetFullRound();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: Text(
                    'Reset Full Round',
                    style: GoogleFonts.acme(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _resetSecondRoundOnly();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: Text(
                    'Reset Second Round Only',
                    style: GoogleFonts.acme(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.acme(
                  color: Colors.white70,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  
  void _resetFullRound() async {
    print('🔄 Resetting full round...');
    
    // Send reset signal to mobile apps
    if (widget.roomId != null) {
      try {
        await _database.child('rooms/${widget.roomId}/resetSignal').set({
          'action': 'resetFullRound',
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('✅ Reset signal sent to mobile apps');
      } catch (e) {
        print('❌ Error sending reset signal: $e');
      }
    }
    
    // Reset all scores in Firebase to 0
    try {
      // Reset Poomsae 1 Left scores
      await _database.child('judges/poomsae1_left').set({
        'Judge01': {'Acc': 0, 'Pres': 0},
        'Judge02': {'Acc': 0, 'Pres': 0},
        'Judge03': {'Acc': 0, 'Pres': 0},
        'Judge04': {'Acc': 0, 'Pres': 0},
        'Judge05': {'Acc': 0, 'Pres': 0},
      });
      
      // Reset Poomsae 2 Right scores
      await _database.child('judges/poomsae2_right').set({
        'Judge01': {'Acc': 0, 'Pres': 0},
        'Judge02': {'Acc': 0, 'Pres': 0},
        'Judge03': {'Acc': 0, 'Pres': 0},
        'Judge04': {'Acc': 0, 'Pres': 0},
        'Judge05': {'Acc': 0, 'Pres': 0},
      });
      
      print('✅ Firebase scores reset to 0');
    } catch (e) {
      print('❌ Error resetting Firebase scores: $e');
    }
    
    setState(() {
      gameState = 'idle';
      remainingSeconds = roundTimeSeconds;
      isTimerRunning = false;
      showScores = false;
      allScoresFilled = false;
      
      // Reset local scores
      leftJ1acc = 0.0; leftJ1pres = 0.0;
      leftJ2acc = 0.0; leftJ2pres = 0.0;
      leftJ3acc = 0.0; leftJ3pres = 0.0;
      leftJ4acc = 0.0; leftJ4pres = 0.0;
      leftJ5acc = 0.0; leftJ5pres = 0.0;
      
      rightJ1acc = 0.0; rightJ1pres = 0.0;
      rightJ2acc = 0.0; rightJ2pres = 0.0;
      rightJ3acc = 0.0; rightJ3pres = 0.0;
      rightJ4acc = 0.0; rightJ4pres = 0.0;
      rightJ5acc = 0.0; rightJ5pres = 0.0;
      
      totalPoints = 0.0;
      poomsae1AveAcc = 0.0;
      poomsae1AvePres = 0.0;
      poomsae1total = 0.0;
      poomsae2AveAcc = 0.0;
      poomsae2AvePres = 0.0;
      poomsae2total = 0.0;
    });
  }
  
  void _resetSecondRoundOnly() async {
    print('🔄 Resetting second round only...');
    
    // Send reset signal to mobile apps
    if (widget.roomId != null) {
      try {
        await _database.child('rooms/${widget.roomId}/resetSignal').set({
          'action': 'resetSecondRound',
          'timestamp': DateTime.now().toIso8601String(),
        });
        print('✅ Reset second round signal sent to mobile apps');
      } catch (e) {
        print('❌ Error sending reset signal: $e');
      }
    }
    
    // Reset only Poomsae 2 (Right) scores in Firebase to 0
    try {
      await _database.child('judges/poomsae2_right').set({
        'Judge01': {'Acc': 0, 'Pres': 0},
        'Judge02': {'Acc': 0, 'Pres': 0},
        'Judge03': {'Acc': 0, 'Pres': 0},
        'Judge04': {'Acc': 0, 'Pres': 0},
        'Judge05': {'Acc': 0, 'Pres': 0},
      });
      
      print('✅ Poomsae 2 scores reset to 0');
    } catch (e) {
      print('❌ Error resetting Poomsae 2 scores: $e');
    }
    
    setState(() {
      // Keep first round scores, reset only second round
      rightJ1acc = 0.0; rightJ1pres = 0.0;
      rightJ2acc = 0.0; rightJ2pres = 0.0;
      rightJ3acc = 0.0; rightJ3pres = 0.0;
      rightJ4acc = 0.0; rightJ4pres = 0.0;
      rightJ5acc = 0.0; rightJ5pres = 0.0;
      
      poomsae2AveAcc = 0.0;
      poomsae2AvePres = 0.0;
      poomsae2total = 0.0;
      
      // Recalculate total with only first round
      totalPoints = poomsae1total;
      
      // Set state to prepareSecondRound to show "Second Round" text
      gameState = 'prepareSecondRound';
      remainingSeconds = roundTimeSeconds;
      isTimerRunning = false;
      showScores = false;
    });
  }

  bool _checkLeftAccuracyFilled() {
    // Check if all 5 accuracy scores are non-zero
    return leftJ1acc != 0.0 && leftJ2acc != 0.0 && leftJ3acc != 0.0 && 
           leftJ4acc != 0.0 && leftJ5acc != 0.0;
  }
  
  bool _checkLeftPresentationFilled() {
    // Check if all 5 presentation scores are non-zero
    return leftJ1pres != 0.0 && leftJ2pres != 0.0 && leftJ3pres != 0.0 && 
           leftJ4pres != 0.0 && leftJ5pres != 0.0;
  }
  
  bool _checkRightAccuracyFilled() {
    return rightJ1acc != 0.0 && rightJ2acc != 0.0 && rightJ3acc != 0.0 && 
           rightJ4acc != 0.0 && rightJ5acc != 0.0;
  }
  
  bool _checkRightPresentationFilled() {
    return rightJ1pres != 0.0 && rightJ2pres != 0.0 && rightJ3pres != 0.0 && 
           rightJ4pres != 0.0 && rightJ5pres != 0.0;
  }
  
  void _checkIfAllScoresFilled() {
    // Check if all 10 scores (5 judges x 2 scores) are non-zero
    bool filled = leftJ1acc != 0.0 && leftJ1pres != 0.0 &&
                  leftJ2acc != 0.0 && leftJ2pres != 0.0 &&
                  leftJ3acc != 0.0 && leftJ3pres != 0.0 &&
                  leftJ4acc != 0.0 && leftJ4pres != 0.0 &&
                  leftJ5acc != 0.0 && leftJ5pres != 0.0;
    
    if (filled != allScoresFilled) {
      setState(() {
        allScoresFilled = filled;
      });
      print('All scores filled: $allScoresFilled');
    }
  }

  // Helper function to parse numbers from Firebase (handles both int and double)
  double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  // Get color for accuracy score (red for first/last in sorted array only, green for middle 3)
  Color _getLeftAccuracyColor(double score, int judgeIndex) {
    // Only apply color coding if all 5 accuracy scores are filled
    if (!_checkLeftAccuracyFilled()) {
      return Colors.orange; // Default color when not all filled
    }
    
    // Create list of scores with their original indices
    List<MapEntry<int, double>> indexedScores = [
      MapEntry(0, leftJ1acc),
      MapEntry(1, leftJ2acc),
      MapEntry(2, leftJ3acc),
      MapEntry(3, leftJ4acc),
      MapEntry(4, leftJ5acc),
    ];
    
    // Sort by score value
    indexedScores.sort((a, b) => a.value.compareTo(b.value));
    
    // Check if this judge's index is at position 0 (lowest) or 4 (highest) in sorted array
    int sortedIndex = indexedScores.indexWhere((entry) => entry.key == judgeIndex);
    
    if (sortedIndex == 0 || sortedIndex == 4) {
      return Colors.red;
    }
    return Colors.green;
  }
  
  Color _getLeftPresentationColor(double score, int judgeIndex) {
    // Only apply color coding if all 5 presentation scores are filled
    if (!_checkLeftPresentationFilled()) {
      return Colors.yellow; // Default color when not all filled
    }
    
    // Create list of scores with their original indices
    List<MapEntry<int, double>> indexedScores = [
      MapEntry(0, leftJ1pres),
      MapEntry(1, leftJ2pres),
      MapEntry(2, leftJ3pres),
      MapEntry(3, leftJ4pres),
      MapEntry(4, leftJ5pres),
    ];
    
    // Sort by score value
    indexedScores.sort((a, b) => a.value.compareTo(b.value));
    
    // Check if this judge's index is at position 0 (lowest) or 4 (highest) in sorted array
    int sortedIndex = indexedScores.indexWhere((entry) => entry.key == judgeIndex);
    
    if (sortedIndex == 0 || sortedIndex == 4) {
      return Colors.red;
    }
    return Colors.green;
  }
  
  Color _getRightAccuracyColor(double score, int judgeIndex) {
    // Only apply color coding if all 5 accuracy scores are filled
    if (!_checkRightAccuracyFilled()) {
      return Colors.orange; // Default color when not all filled
    }
    
    // Create list of scores with their original indices
    List<MapEntry<int, double>> indexedScores = [
      MapEntry(0, rightJ1acc),
      MapEntry(1, rightJ2acc),
      MapEntry(2, rightJ3acc),
      MapEntry(3, rightJ4acc),
      MapEntry(4, rightJ5acc),
    ];
    
    // Sort by score value
    indexedScores.sort((a, b) => a.value.compareTo(b.value));
    
    // Check if this judge's index is at position 0 (lowest) or 4 (highest) in sorted array
    int sortedIndex = indexedScores.indexWhere((entry) => entry.key == judgeIndex);
    
    if (sortedIndex == 0 || sortedIndex == 4) {
      return Colors.red;
    }
    return Colors.green;
  }
  
  Color _getRightPresentationColor(double score, int judgeIndex) {
    // Only apply color coding if all 5 presentation scores are filled
    if (!_checkRightPresentationFilled()) {
      return Colors.yellow; // Default color when not all filled
    }
    
    // Create list of scores with their original indices
    List<MapEntry<int, double>> indexedScores = [
      MapEntry(0, rightJ1pres),
      MapEntry(1, rightJ2pres),
      MapEntry(2, rightJ3pres),
      MapEntry(3, rightJ4pres),
      MapEntry(4, rightJ5pres),
    ];
    
    // Sort by score value
    indexedScores.sort((a, b) => a.value.compareTo(b.value));
    
    // Check if this judge's index is at position 0 (lowest) or 4 (highest) in sorted array
    int sortedIndex = indexedScores.indexWhere((entry) => entry.key == judgeIndex);
    
    if (sortedIndex == 0 || sortedIndex == 4) {
      return Colors.red;
    }
    return Colors.green;
  }

  String _getTimerDisplay() {
    int minutes = remainingSeconds ~/ 60;
    int seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _getMainBoxTitle() {
    switch (gameState) {
      case 'idle':
        return ''; // No title when showing "Round One"
      case 'firstRound':
        return 'First Round';
      case 'waitingFirstScore':
        return 'First Round';
      case 'showFirstResult':
        return 'First Round';
      case 'breakTime':
        return 'Break Time';
      case 'prepareSecondRound':
        return ''; // No title when showing "Second Round"
      case 'secondRound':
        return 'Second Round';
      case 'waitingFinalScore':
        return 'Final Score';
      case 'showFinalResult':
        return 'Final Score';
      default:
        return '';
    }
  }

  void _setupFirebaseListeners() {
    print('Setting up Firebase listeners...');
    
    // Listen for Poomsae 1 (Left side) - All judges
    _database.child('judges/poomsae1_left').onValue.listen((event) {
      print('=== Poomsae1 Left Event ===');
      print('Data exists: ${event.snapshot.exists}');
      print('Snapshot value: ${event.snapshot.value}');
      
      if (event.snapshot.exists) {
        try {
          final data = event.snapshot.value as Map<dynamic, dynamic>;
          print('Data map: $data');
          setState(() {
          // Judge 01
          if (data['Judge01'] != null) {
            final j1 = data['Judge01'] as Map<dynamic, dynamic>;
            leftJ1acc = _parseDouble(j1['Acc']);
            leftJ1pres = _parseDouble(j1['Pres']);
            print('Judge01 - Acc: $leftJ1acc, Pres: $leftJ1pres');
          }
          
          // Judge 02
          if (data['Judge02'] != null) {
            final j2 = data['Judge02'] as Map<dynamic, dynamic>;
            leftJ2acc = _parseDouble(j2['Acc']);
            leftJ2pres = _parseDouble(j2['Pres']);
            print('Judge02 - Acc: $leftJ2acc, Pres: $leftJ2pres');
          }
          
          // Judge 03
          if (data['Judge03'] != null) {
            final j3 = data['Judge03'] as Map<dynamic, dynamic>;
            leftJ3acc = _parseDouble(j3['Acc']);
            leftJ3pres = _parseDouble(j3['Pres']);
            print('Judge03 - Acc: $leftJ3acc, Pres: $leftJ3pres');
          }
          
          // Judge 04
          if (data['Judge04'] != null) {
            final j4 = data['Judge04'] as Map<dynamic, dynamic>;
            leftJ4acc = _parseDouble(j4['Acc']);
            leftJ4pres = _parseDouble(j4['Pres']);
            print('Judge04 - Acc: $leftJ4acc, Pres: $leftJ4pres');
          }
          
          // Judge 05
          if (data['Judge05'] != null) {
            final j5 = data['Judge05'] as Map<dynamic, dynamic>;
            leftJ5acc = _parseDouble(j5['Acc']);
            leftJ5pres = _parseDouble(j5['Pres']);
            print('Judge05 - Acc: $leftJ5acc, Pres: $leftJ5pres');
          }
          
          _calculateLeftScores();
          _checkIfAllScoresFilled(); // Check if all scores are filled
        });
        } catch (e) {
          print('Error parsing poomsae1_left data: $e');
        }
      } else {
        print('No data exists at judges/poomsae1_left');
      }
    }, onError: (error) {
      print('Error listening to poomsae1_left: $error');
    });

    // Listen for Poomsae 2 (Right side) - All judges
    _database.child('judges/poomsae2_right').onValue.listen((event) {
      print('=== Poomsae2 Right Event ===');
      print('Data exists: ${event.snapshot.exists}');
      print('Snapshot value: ${event.snapshot.value}');
      
      if (event.snapshot.exists) {
        try {
          final data = event.snapshot.value as Map<dynamic, dynamic>;
          print('Data map: $data');
          setState(() {
          // Judge 01
          if (data['Judge01'] != null) {
            final j1 = data['Judge01'] as Map<dynamic, dynamic>;
            rightJ1acc = _parseDouble(j1['Acc']);
            rightJ1pres = _parseDouble(j1['Pres']);
            print('Judge01 Right - Acc: $rightJ1acc, Pres: $rightJ1pres');
          }
          
          // Judge 02
          if (data['Judge02'] != null) {
            final j2 = data['Judge02'] as Map<dynamic, dynamic>;
            rightJ2acc = _parseDouble(j2['Acc']);
            rightJ2pres = _parseDouble(j2['Pres']);
            print('Judge02 Right - Acc: $rightJ2acc, Pres: $rightJ2pres');
          }
          
          // Judge 03
          if (data['Judge03'] != null) {
            final j3 = data['Judge03'] as Map<dynamic, dynamic>;
            rightJ3acc = _parseDouble(j3['Acc']);
            rightJ3pres = _parseDouble(j3['Pres']);
            print('Judge03 Right - Acc: $rightJ3acc, Pres: $rightJ3pres');
          }
          
          // Judge 04
          if (data['Judge04'] != null) {
            final j4 = data['Judge04'] as Map<dynamic, dynamic>;
            rightJ4acc = _parseDouble(j4['Acc']);
            rightJ4pres = _parseDouble(j4['Pres']);
            print('Judge04 Right - Acc: $rightJ4acc, Pres: $rightJ4pres');
          }
          
          // Judge 05
          if (data['Judge05'] != null) {
            final j5 = data['Judge05'] as Map<dynamic, dynamic>;
            rightJ5acc = _parseDouble(j5['Acc']);
            rightJ5pres = _parseDouble(j5['Pres']);
            print('Judge05 Right - Acc: $rightJ5acc, Pres: $rightJ5pres');
          }
          
          _calculateRightScores();
        });
        } catch (e) {
          print('Error parsing poomsae2_right data: $e');
        }
      } else {
        print('No data exists at judges/poomsae2_right');
      }
    }, onError: (error) {
      print('Error listening to poomsae2_right: $error');
    });
  }

  void _calculateLeftScores() {
    print('📊 Calculating Left Scores...');
    
    // Calculate average accuracy if all 5 accuracy scores are filled
    if (_checkLeftAccuracyFilled()) {
      List<double> accScores = [leftJ1acc, leftJ2acc, leftJ3acc, leftJ4acc, leftJ5acc];
      accScores.sort();
      
      // Always use indices [1], [2], [3] from sorted array (middle 3 positions)
      // Index [0] is lowest (RED), index [4] is highest (RED)
      poomsae1AveAcc = (accScores[1] + accScores[2] + accScores[3]) / 3;
      print('Left Acc Scores: $accScores');
      print('Left Avg Acc (middle 3 at indices 1,2,3): $poomsae1AveAcc');
    } else {
      poomsae1AveAcc = 0.0;
    }
    
    // Calculate average presentation if all 5 presentation scores are filled
    if (_checkLeftPresentationFilled()) {
      List<double> presScores = [leftJ1pres, leftJ2pres, leftJ3pres, leftJ4pres, leftJ5pres];
      presScores.sort();
      
      // Always use indices [1], [2], [3] from sorted array (middle 3 positions)
      // Index [0] is lowest (RED), index [4] is highest (RED)
      poomsae1AvePres = (presScores[1] + presScores[2] + presScores[3]) / 3;
      print('Left Pres Scores: $presScores');
      print('Left Avg Pres (middle 3 at indices 1,2,3): $poomsae1AvePres');
    } else {
      poomsae1AvePres = 0.0;
    }
    
    // Update total
    poomsae1total = poomsae1AveAcc + poomsae1AvePres;
    print('Poomsae1 Total: $poomsae1total');
    
    // Check if all left scores are filled and show Update button if in waitingFirstScore state
    if (gameState == 'waitingFirstScore' && poomsae1AveAcc != 0.0 && poomsae1AvePres != 0.0) {
      setState(() {
        showUpdateButton = true;
      });
      print('✅ All first round scores filled - Update button shown');
    }
    
    _calculateMainScore();
  }

  void _calculateRightScores() {
    print('📊 Calculating Right Scores...');
    
    // Calculate average accuracy if all 5 accuracy scores are filled
    if (_checkRightAccuracyFilled()) {
      List<double> accScores = [rightJ1acc, rightJ2acc, rightJ3acc, rightJ4acc, rightJ5acc];
      accScores.sort();
      
      // Always use indices [1], [2], [3] from sorted array (middle 3 positions)
      // Index [0] is lowest (RED), index [4] is highest (RED)
      poomsae2AveAcc = (accScores[1] + accScores[2] + accScores[3]) / 3;
      print('Right Acc Scores: $accScores');
      print('Right Avg Acc (middle 3 at indices 1,2,3): $poomsae2AveAcc');
    } else {
      poomsae2AveAcc = 0.0;
    }
    
    // Calculate average presentation if all 5 presentation scores are filled
    if (_checkRightPresentationFilled()) {
      List<double> presScores = [rightJ1pres, rightJ2pres, rightJ3pres, rightJ4pres, rightJ5pres];
      presScores.sort();
      
      // Always use indices [1], [2], [3] from sorted array (middle 3 positions)
      // Index [0] is lowest (RED), index [4] is highest (RED)
      poomsae2AvePres = (presScores[1] + presScores[2] + presScores[3]) / 3;
      print('Right Pres Scores: $presScores');
      print('Right Avg Pres (middle 3 at indices 1,2,3): $poomsae2AvePres');
    } else {
      poomsae2AvePres = 0.0;
    }
    
    // Update total
    poomsae2total = poomsae2AveAcc + poomsae2AvePres;
    print('Poomsae2 Total: $poomsae2total');
    
    // Check if all right scores are filled and show Update button if in waitingFinalScore state
    if (gameState == 'waitingFinalScore' && poomsae2AveAcc != 0.0 && poomsae2AvePres != 0.0) {
      setState(() {
        showUpdateButton = true;
      });
      print('✅ All final scores filled - Update button shown');
    }
    
    _calculateMainScore();
  }

  void _calculateMainScore() {
    print('🎯 Calculating Main Score...');
    // Total points is average of both round totals
    if (poomsae1total != 0.0 && poomsae2total != 0.0) {
      totalPoints = (poomsae1total + poomsae2total) / 2;
    } else if (poomsae1total != 0.0) {
      totalPoints = poomsae1total;
    } else if (poomsae2total != 0.0) {
      totalPoints = poomsae2total;
    } else {
      totalPoints = 0.0;
    }
    
    print('Final: 1st Round: $poomsae1total, 2nd Round: $poomsae2total, Average (Total): $totalPoints');
  }

  String? selectedPoomsae1;
  String? selectedPoomsae2;
  final List<String> poomsaeOptions = [
    'Taegeuk 1',
    'Taegeuk 2',
    'Taegeuk 3',
    'Taegeuk 4',
    'Taegeuk 5',
    'Taegeuk 6',
    'Taegeuk 7',
    'Taegeuk 8',
    'Koryo',
    'Keumgang',
    'Taebaek',
  ];

  Widget _buildCalculatingDots() {
    // Ensure _dotCount is valid (1-6), default to 1 if invalid
    int dotCount;
    try {
      dotCount = (_dotCount > 0 ? _dotCount : 1).clamp(1, 6);
    } catch (e) {
      dotCount = 1; // Fallback to 1 if _dotCount is undefined/null
    }
    final dots = List.filled(dotCount, '.').join();
    
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        dots,
        style: const TextStyle(
          fontSize: 100,
          fontWeight: FontWeight.bold,
          letterSpacing: 10,
          color: Colors.black,
        ),
      ),
    );
  }

  Widget buildScoreBox(String text, Color color, double size) {
    return Container(
      width: size,
      height: size,
      color: color,
        alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.all(size * 0.1),
          child: Text(
            text, 
            style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.bold), 
            textAlign: TextAlign.center
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final boxSize = size.width * 0.04;
    
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.blue,
        appBar: (gameState == 'idle' && widget.tournament != null) 
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () {
                  if (widget.tournament != null && widget.roomId != null && mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TournamentExecutionScreen(
                          tournament: widget.tournament!,
                          roomId: widget.roomId!,
                        ),
                      ),
                    );
                  }
                },
              ),
            )
          : null,
        body: Column(
          children: [
            // Header - 13%
            Container(
              height: size.height * 0.18,
              color: Colors.blue,
              alignment: Alignment.bottomCenter,
              padding: EdgeInsets.symmetric(
                horizontal: size.width * 0.02,
                vertical: size.height * 0.005,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: SizedBox(
                      width: size.width * 0.9,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                      child: Text(
                        "POOMSAE SCORING SYSTEM",
                        style: GoogleFonts.acme(
                          textStyle: TextStyle(
                            fontSize: (size.width * 0.2).clamp(60.0, 90.0),
                            color: Colors.white,
                            letterSpacing: 3,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      ),
                    ),
                  ),
                  SizedBox(height: size.height * 0.003),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        "J'PURA TAEKWONDO TEAM 24.25",
                        style: GoogleFonts.acme(
                          textStyle: TextStyle(
                            fontSize: (size.width * 0.03).clamp(16.0, 24.0),
                            color: Colors.black,
                            letterSpacing: 3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Display selected poomsae if available
                  if (selectedPoomsae1 != null && selectedPoomsae1 != 'Select') ...[
                    SizedBox(height: size.height * 0.003),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Poomsae 01: $selectedPoomsae1${selectedPoomsae2 != null && selectedPoomsae2 != 'Select' ? '  |  Poomsae 02: $selectedPoomsae2' : ''}',
                          style: GoogleFonts.acme(
                            textStyle: TextStyle(
                              fontSize: (size.width * 0.022).clamp(12.0, 18.0),
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            
            // Main Content - 65%
            Expanded(
              flex: 60,
              child: Container(
                color: Colors.blue,
                child: Row(
                  children: [
                    // Left Panel - Poomsae 1
                    Expanded(
                      flex: 2,
              child: Padding(
                        padding: EdgeInsets.all(size.width * 0.01),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // Display selected poomsae name only (yellow text)
                            if (selectedPoomsae1 != null && selectedPoomsae1 != 'Select')
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  selectedPoomsae1!,
                                  style: TextStyle(
                                    fontSize: (size.width * 0.03).clamp(18.0, 28.0),
                                    color: Colors.yellow,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            SizedBox(height: size.height * 0.01),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const SizedBox(height: 14), // Empty space instead of "J"
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const Text('Acc', style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const Text('Pres', style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            SizedBox(height: size.height * 0.001),
                            ...List.generate(5, (i) {
                              final judges = [
                                {'num': 'J1', 'acc': leftJ1acc, 'pres': leftJ1pres},
                                {'num': 'J2', 'acc': leftJ2acc, 'pres': leftJ2pres},
                                {'num': 'J3', 'acc': leftJ3acc, 'pres': leftJ3pres},
                                {'num': 'J4', 'acc': leftJ4acc, 'pres': leftJ4pres},
                                {'num': 'J5', 'acc': leftJ5acc, 'pres': leftJ5pres},
                              ];
                              final accScore = judges[i]['acc'] as double;
                              final presScore = judges[i]['pres'] as double;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    buildScoreBox(judges[i]['num'] as String, Colors.grey, boxSize),
                                    const SizedBox(width: 4),
                                    buildScoreBox(
                                      (gameState != 'idle' && gameState != 'waitingFirstScore' && accScore != 0.0) ? accScore.toStringAsFixed(2) : '', 
                                      _getLeftAccuracyColor(accScore, i), 
                                      boxSize
                                    ),
                                    const SizedBox(width: 4),
                                    buildScoreBox(
                                      (gameState != 'idle' && gameState != 'waitingFirstScore' && presScore != 0.0) ? presScore.toStringAsFixed(2) : '', 
                                      _getLeftPresentationColor(presScore, i), 
                                      boxSize
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    
                    // Center Panel - Main Score
                    Expanded(
                      flex: 3,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: AnimatedBuilder(
                              animation: _rotationAnimation,
                              builder: (context, child) {
                                return Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.001)
                                    ..rotateX(_rotationAnimation.value * 3.14159),
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.001)
                                      ..rotateX(-_rotationAnimation.value * 3.14159),
                                    child: Container(
                                      constraints: BoxConstraints(maxWidth: size.width * 0.28, maxHeight: size.height * 0.28),
                                      color: Colors.white,
                                      padding: EdgeInsets.all((size.width * 0.005).clamp(10.0, 20.0)),
                                      child: SingleChildScrollView(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            // Show different content based on game state
                                            if (gameState == 'idle')
                                              // Initial state: "Round One"
                                              const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'Round One', 
                                                  style: TextStyle(fontSize: 80, color: Colors.black, fontWeight: FontWeight.bold)
                                                ),
                                              )
                                            else if (gameState == 'prepareSecondRound')
                                              // Prepare second round: "Second Round" text
                                              const FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  'Second Round', 
                                                  style: TextStyle(fontSize: 80, color: Colors.black, fontWeight: FontWeight.bold)
                                                ),
                                              )
                                            else if (gameState == 'waitingFirstScore' || gameState == 'waitingFinalScore')
                                              // Waiting for scores: Show title and loading dots
                                              Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  FittedBox(
                                                    child: Text(_getMainBoxTitle(), style: const TextStyle(fontSize: 22, color: Colors.black, fontWeight: FontWeight.bold)),
                                                  ),
                                                  const SizedBox(height: 20),
                                                  _buildCalculatingDots(),
                                                ],
                                              )
                                            else ...[
                                              FittedBox(
                                                child: Text(_getMainBoxTitle(), style: const TextStyle(fontSize: 22, color: Colors.black, fontWeight: FontWeight.bold)),
                                              ),
                                              const SizedBox(height: 8),
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  (gameState == 'firstRound' || gameState == 'breakTime' || gameState == 'secondRound') 
                                                    ? _getTimerDisplay() 
                                                    : (gameState == 'showFirstResult') 
                                                      ? poomsae1total.toStringAsFixed(2)
                                                      : totalPoints.toStringAsFixed(2), 
                                                  style: const TextStyle(fontSize: 130, fontWeight: FontWeight.bold)
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          SizedBox(height: size.height * 0.015),
                          // Show 1st Round and 2nd Round scores when showing final result
                          if (gameState == 'showFinalResult' && poomsae1total != 0.0 && poomsae2total != 0.0)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('1st Round', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: size.width * 0.13,
                                      height: size.height * 0.13,
                                      color: Colors.white70,
                                      alignment: Alignment.center,
                                      child: FittedBox(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Text(
                                            poomsae1total.toStringAsFixed(2), 
                                            style: const TextStyle(fontSize: 65, fontWeight: FontWeight.bold)
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 20),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('2nd Round', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: size.width * 0.13,
                                      height: size.height * 0.13,
                                      color: Colors.white70,
                                      alignment: Alignment.center,
                                      child: FittedBox(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Text(
                                            poomsae2total.toStringAsFixed(2), 
                                            style: const TextStyle(fontSize: 65, fontWeight: FontWeight.bold)
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    
                    // Right Panel - Poomsae 2
                    Expanded(
                      flex: 2,
              child: Padding(
                        padding: EdgeInsets.all(size.width * 0.01),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // Display selected poomsae name only (yellow text)
                            if (selectedPoomsae2 != null && selectedPoomsae2 != 'Select')
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  selectedPoomsae2!,
                                  style: TextStyle(
                                    fontSize: (size.width * 0.03).clamp(18.0, 28.0),
                                    color: Colors.yellow,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            SizedBox(height: size.height * 0.01),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const Text('Pres', style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const Text('Acc', style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: boxSize,
                                  alignment: Alignment.center,
                                  child: const SizedBox(height: 14), // Empty space instead of "J"
                                ),
                              ],
                            ),
                            SizedBox(height: size.height * 0.001),
                            ...List.generate(5, (i) {
                              final judges = [
                                {'num': 'J1', 'acc': rightJ1acc, 'pres': rightJ1pres},
                                {'num': 'J2', 'acc': rightJ2acc, 'pres': rightJ2pres},
                                {'num': 'J3', 'acc': rightJ3acc, 'pres': rightJ3pres},
                                {'num': 'J4', 'acc': rightJ4acc, 'pres': rightJ4pres},
                                {'num': 'J5', 'acc': rightJ5acc, 'pres': rightJ5pres},
                              ];
                              final accScore = judges[i]['acc'] as double;
                              final presScore = judges[i]['pres'] as double;
                              // Show right side scores during second round, waiting for final, and after final Update
                              bool showRightScores = gameState == 'secondRound' || gameState == 'showFinalResult';
                              
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    buildScoreBox(
                                      (showRightScores && presScore != 0.0) ? presScore.toStringAsFixed(2) : '', 
                                      _getRightPresentationColor(presScore, i), 
                                      boxSize
                                    ),
                                    const SizedBox(width: 4),
                                    buildScoreBox(
                                      (showRightScores && accScore != 0.0) ? accScore.toStringAsFixed(2) : '', 
                                      _getRightAccuracyColor(accScore, i), 
                                      boxSize
                                    ),
                                    const SizedBox(width: 4),
                                    buildScoreBox(judges[i]['num'] as String, Colors.grey, boxSize),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Section - 22% (3-panel layout matching blue section)
            Container(
              height: size.height * 0.22,
              color: Colors.black,
              child: Row(
                children: [
                  // Left Panel - Poomsae 1 Details (directly below blue left table)
                  Expanded(
                    flex: 2,
              child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                                Column(
                      children: [
                                    const Text('Acc', style: TextStyle(color: Colors.orange, fontSize: 13, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: size.width * 0.055,
                                      height: size.height * 0.055,
                                      color: Colors.orange,
                                      alignment: Alignment.center,
                                      child: (_shouldShowLeftBottomPanel() && poomsae1AveAcc != 0.0) 
                                        ? FittedBox(child: Padding(padding: const EdgeInsets.all(5), child: Text(poomsae1AveAcc.toStringAsFixed(2), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold))))
                                        : null,
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                Column(
                      children: [
                                    const Text('Pres', style: TextStyle(color: Colors.yellow, fontSize: 13, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: size.width * 0.055,
                                      height: size.height * 0.055,
                                      color: Colors.yellow,
                                      alignment: Alignment.center,
                                      child: (_shouldShowLeftBottomPanel() && poomsae1AvePres != 0.0) 
                                        ? FittedBox(child: Padding(padding: const EdgeInsets.all(5), child: Text(poomsae1AvePres.toStringAsFixed(2), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold))))
                                        : null,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            FittedBox(child: Text(
                              (_shouldShowLeftBottomPanel() && poomsae1AveAcc != 0.0 && poomsae1AvePres != 0.0) ? '$selectedPoomsae1' : '', 
                              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)
                            )),
                            const SizedBox(height: 3),
                            Container(
                              constraints: BoxConstraints(maxWidth: size.width * 0.12, maxHeight: size.height * 0.05),
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: (_shouldShowLeftBottomPanel() && poomsae1AveAcc != 0.0 && poomsae1AvePres != 0.0) 
                                ? FittedBox(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(poomsae1total.toStringAsFixed(2), style: const TextStyle(fontSize: 60, fontWeight: FontWeight.bold)),
                                    ),
                                  )
                                : null,
                  ),
                ],
              ),
            ),
                  
                  // Center Panel - Control Buttons
                  Expanded(
                    flex: 3,
                    child: Container(
                      color: Colors.black,
              child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Show Update button when available
                          if (showUpdateButton)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 15),
                              child: _buildControlButton(
                                'Update', 
                                Colors.purple.shade700, 
                                gameState == 'waitingFirstScore' ? _updateFirstScore : _updateFinalScore
                              ),
                            ),
                          // Top 3 buttons
                          if (!showUpdateButton)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: _buildControlButton('Start', Colors.green.shade700, _canStart() ? _startFirstRound : null),
                                ),
                                SizedBox(width: size.width * 0.01),
                                Flexible(
                                  child: _buildControlButton('Stop', Colors.red.shade700, _stopTimer),
                                ),
                                SizedBox(width: size.width * 0.01),
                                Flexible(
                                  child: _buildControlButton('Continue', Colors.blue.shade700, _continueToSecondRound),
                                ),
                              ],
                            ),
                          if (!showUpdateButton)
                            const SizedBox(height: 15),
                          // Bottom 2 buttons
                          if (!showUpdateButton)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: _buildControlButton('End', Colors.orange.shade700, _endGame),
                                ),
                                SizedBox(width: size.width * 0.01),
                                Flexible(
                                  child: _buildControlButton('Reset', Colors.grey.shade700, _showResetDialog),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Right Panel - Poomsae 2 Details (directly below blue right table)
                  Expanded(
                    flex: 2,
                    child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                                Column(
                      children: [
                                    const Text('Acc', style: TextStyle(color: Colors.orange, fontSize: 13, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: size.width * 0.055,
                                      height: size.height * 0.055,
                                      color: Colors.orange,
                                      alignment: Alignment.center,
                                      child: (_shouldShowRightBottomPanel() && poomsae2AveAcc != 0.0) 
                                        ? FittedBox(child: Padding(padding: const EdgeInsets.all(5), child: Text(poomsae2AveAcc.toStringAsFixed(2), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold))))
                                        : null,
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                Column(
                      children: [
                                    const Text('Pres', style: TextStyle(color: Colors.yellow, fontSize: 13, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: size.width * 0.055,
                                      height: size.height * 0.055,
                                      color: Colors.yellow,
                                      alignment: Alignment.center,
                                      child: (_shouldShowRightBottomPanel() && poomsae2AvePres != 0.0) 
                                        ? FittedBox(child: Padding(padding: const EdgeInsets.all(5), child: Text(poomsae2AvePres.toStringAsFixed(2), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold))))
                                        : null,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            FittedBox(child: Text(
                              (_shouldShowRightBottomPanel() && poomsae2AveAcc != 0.0 && poomsae2AvePres != 0.0) ? '$selectedPoomsae2' : '', 
                              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)
                            )),
                            const SizedBox(height: 3),
                            Container(
                              constraints: BoxConstraints(maxWidth: size.width * 0.12, maxHeight: size.height * 0.05),
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: (_shouldShowRightBottomPanel() && poomsae2AveAcc != 0.0 && poomsae2AvePres != 0.0) 
                                ? FittedBox(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(poomsae2total.toStringAsFixed(2), style: const TextStyle(fontSize: 60, fontWeight: FontWeight.bold)),
                                    ),
                                  )
                                : null,
                            ),
                          ],
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _canStart() {
    // Check if both poomsae are selected (not "Select")
    return selectedPoomsae1 != null && selectedPoomsae1 != 'Select' && 
           selectedPoomsae2 != null && selectedPoomsae2 != 'Select';
  }
  
  bool _shouldShowLeftBottomPanel() {
    // Show left panel scores after Update button is clicked (showFirstResult) and keep visible
    return gameState == 'showFirstResult' || gameState == 'breakTime' || 
           gameState == 'prepareSecondRound' || gameState == 'secondRound' || 
           gameState == 'waitingFinalScore' || gameState == 'showFinalResult';
  }
  
  bool _shouldShowRightBottomPanel() {
    // Show right panel scores only after final Update button is clicked
    return gameState == 'showFinalResult';
  }

  Widget _buildControlButton(String label, Color color, VoidCallback? onPressed) {
    final size = MediaQuery.of(context).size;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: onPressed == null ? Colors.grey.shade400 : color,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(
            horizontal: (size.width * 0.03).clamp(20.0, 30.0),
            vertical: (size.height * 0.015).clamp(10.0, 15.0),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: onPressed == null ? 0 : 5,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: (size.width * 0.018).clamp(12.0, 16.0),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
