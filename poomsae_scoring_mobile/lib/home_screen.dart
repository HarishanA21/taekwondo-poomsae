import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:poomsae_scoring_mobile/sixpointsinterface.dart';
import 'package:poomsae_scoring_mobile/screens/status_selection_screen.dart';
import 'services/judge_service.dart';

class HomeScreen extends StatefulWidget {
  final String roomId;
  final String judgeId;
  final String email;
  final String initialStatus;
  final Map<String, dynamic>? currentPlayer;
  final String? poomsae01;
  final String? poomsae02;
  final String? initialRound; // firstRound or secondRound

  const HomeScreen({
    super.key,
    required this.roomId,
    required this.judgeId,
    required this.email,
    required this.initialStatus,
    this.currentPlayer,
    this.poomsae01,
    this.poomsae02,
    this.initialRound,
  });

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final JudgeService _judgeService = JudgeService();
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();
  double score = 4.0;
  int minutes = 1;
  int seconds = 0;
  int confirmSeconds = 30;
  Timer? _timer;
  Timer? _confirmTimer;
  Timer? _blinkTimer;
  bool isTimeUp = false;
  bool showTimeOver = true;
  late AnimationController _animationController;
  String _currentStatus = 'Offline';
  String _currentRound = 'firstRound'; // firstRound or secondRound
  StreamSubscription? _timerSignalSubscription;
  StreamSubscription? _resetSignalSubscription;
  bool _hasSavedAccuracy = false;
  bool _timerStarted = false;
  DateTime? _screenStartTime; // Track when this screen was loaded

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.initialStatus;
    // Set round from widget parameter or default to firstRound
    if (widget.initialRound != null) {
      _currentRound = widget.initialRound!;
    }
    _screenStartTime = DateTime.now(); // Record when screen started
    print('🏠 HomeScreen initialized - Status: $_currentStatus, Round: $_currentRound (from signal: ${widget.initialRound})');
    _listenToTimerSignal();
    _listenToResetSignal();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }
  
  void _listenToTimerSignal() {
    _timerSignalSubscription?.cancel();
    _timerSignalSubscription = _databaseRef
        .child('rooms')
        .child(widget.roomId)
        .child('timerSignal')
        .onValue
        .listen((event) {
      if (!mounted || _screenStartTime == null) return;
      
      if (event.snapshot.exists) {
        final signal = event.snapshot.value;
        if (signal is Map) {
          final signalData = Map<String, dynamic>.from(signal);
          final action = signalData['action']?.toString();
          final round = signalData['round']?.toString();
          final remainingSeconds = signalData['remainingSeconds'];
          final timestamp = signalData['timestamp']?.toString();
          
          // Check if this is a NEW signal (came after screen was loaded)
          if (timestamp != null) {
            try {
              final signalTime = DateTime.parse(timestamp);
              if (signalTime.isBefore(_screenStartTime!)) {
                print('⚠️ Ignoring old timer signal - signal time: $signalTime, screen started: $_screenStartTime');
                return;
              }
              print('✅ New timer signal received - action: $action, round: $round, timestamp: $timestamp');
            } catch (e) {
              print('⚠️ Error parsing timer signal timestamp: $e');
              // If we can't parse timestamp, don't process to be safe
              return;
            }
          } else {
            // If no timestamp, don't process to avoid false positives
            print('⚠️ Timer signal has no timestamp - ignoring');
            return;
          }
          
          if (action == 'start' && remainingSeconds != null) {
            // Reset timer started flag if it's a new round
            final newRound = round ?? 'firstRound';
            if (newRound != _currentRound) {
              _timerStarted = false;
            }
            
            if (!_timerStarted) {
              print('⏱️ Starting timer - Round: $newRound, Seconds: $remainingSeconds');
              setState(() {
                _currentRound = newRound;
                final totalSecs = (remainingSeconds as num).toInt();
                this.minutes = totalSecs ~/ 60;
                this.seconds = totalSecs % 60;
                isTimeUp = false;
                _hasSavedAccuracy = false;
                _timerStarted = true;
              });
              startTimer();
            }
          } else if (action == 'stop') {
            // Stop the timer
            print('⏸️ Stopping timer');
            _timer?.cancel();
            if (remainingSeconds != null) {
              setState(() {
                final totalSecs = (remainingSeconds as num).toInt();
                this.minutes = totalSecs ~/ 60;
                this.seconds = totalSecs % 60;
                isTimeUp = false;
              });
            }
          }
        }
      }
    });
  }
  
  void _listenToResetSignal() {
    _resetSignalSubscription?.cancel();
    _resetSignalSubscription = _databaseRef
        .child('rooms')
        .child(widget.roomId)
        .child('resetSignal')
        .onValue
        .listen((event) {
      if (event.snapshot.exists && mounted && _screenStartTime != null) {
        final signal = event.snapshot.value;
        if (signal is Map) {
          final signalData = Map<String, dynamic>.from(signal);
          final timestamp = signalData['timestamp']?.toString();
          
          print('🔄 Reset signal detected - Timestamp: $timestamp, Screen started: $_screenStartTime');
          
          // Check if this is a NEW signal (came after screen was loaded)
          if (timestamp != null) {
            try {
              final signalTime = DateTime.parse(timestamp);
              
              // Only process if signal came AFTER screen was loaded (ignore old signals)
              if (signalTime.isBefore(_screenStartTime!)) {
                print('⚠️ Ignoring old reset signal - signal is older than screen load time');
                return;
              }
              
              print('✅ Processing new reset signal');
            } catch (e) {
              print('⚠️ Error parsing reset signal timestamp: $e');
              // If we can't parse timestamp, don't process to be safe
              return;
            }
          } else {
            // If no timestamp, don't process to avoid false positives
            print('⚠️ Reset signal has no timestamp - ignoring');
            return;
          }
          
          // Stop timers
          _timer?.cancel();
          _confirmTimer?.cancel();
          _blinkTimer?.cancel();
          
          // Navigate to status selection screen
          if (mounted) {
            print('🔄 Navigating to status selection screen due to reset signal');
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => StatusSelectionScreen(
                  roomId: widget.roomId,
                  judgeId: widget.judgeId,
                  email: widget.email,
                ),
              ),
            );
          }
        }
      }
    });
  }

  void startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (minutes == 0 && seconds == 0) {
        _timer?.cancel();
        setState(() => isTimeUp = true);
        startConfirmationTimer();
        startBlinking();
      } else {
        setState(() {
          if (seconds == 0) {
            minutes--;
            seconds = 59;
          } else {
            seconds--;
          }
        });
      }
    });
  }

  void startConfirmationTimer() {
    _confirmTimer?.cancel();
    _confirmTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (confirmSeconds == 0) {
        _confirmTimer?.cancel();
        navigateToNext();
      } else {
        setState(() => confirmSeconds--);
      }
    });
  }

  void startBlinking() {
    _blinkTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      setState(() => showTimeOver = !showTimeOver);
    });
  }

  void navigateToNext() async {
    _confirmTimer?.cancel();
    
    // Save accuracy score to Firebase before navigating
    if (!_hasSavedAccuracy) {
      try {
        // Get assignedJudgeId from the judge node
        final judgeSnapshot = await _databaseRef
            .child('rooms')
            .child(widget.roomId)
            .child('judges')
            .child(widget.judgeId)
            .get();
        
        if (!judgeSnapshot.exists) {
          throw Exception('Judge node not found');
        }
        
        final judgeData = judgeSnapshot.value as Map<dynamic, dynamic>;
        final assignedJudgeId = judgeData['assignedJudgeId']?.toString();
        
        if (assignedJudgeId == null || assignedJudgeId.isEmpty) {
          throw Exception('Assigned judge ID not found');
        }
        
        // Convert "Judge 01" to "Judge01" format
        final judgeKey = assignedJudgeId.replaceAll(' ', '');
        
        // Round score to 1 decimal place
        final roundedScore = double.parse(score.toStringAsFixed(1));
        
        // Determine path based on current round
        final path = _currentRound == 'firstRound' 
            ? 'judges/poomsae1_left/$judgeKey/Acc'
            : 'judges/poomsae2_right/$judgeKey/Acc';
        
        print('💾 Saving accuracy score - Round: $_currentRound, Path: $path, Score: $roundedScore');
        await _databaseRef.child(path).set(roundedScore);
        print('✅ Accuracy score saved: $roundedScore to $path');
        _hasSavedAccuracy = true;
      } catch (e) {
        print('❌ Error saving accuracy score: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error saving accuracy score: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
    
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => Sixpointsinterface(
            initialScore: score,
            roomId: widget.roomId,
            judgeId: widget.judgeId,
            currentRound: _currentRound,
            email: widget.email,
            currentPlayer: widget.currentPlayer,
            poomsae01: widget.poomsae01,
            poomsae02: widget.poomsae02,
          ),
        ),
      );
    }
  }

  void decreaseScore(double amount) {
    setState(() {
      score = (score - amount).clamp(0.0, 4.0);
    });
  }

  Future<void> _updateStatus(String newStatus) async {
    try {
      await _judgeService.updateJudgeStatus(
        roomId: widget.roomId,
        judgeId: widget.judgeId,
        status: newStatus,
      );
      if (mounted) {
        setState(() {
          _currentStatus = newStatus;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String get formattedTime =>
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

  Widget glowContainer(String label, double deduction, double screenWidth, double screenHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final containerHeight = constraints.maxHeight;
        return GestureDetector(
          onTap: () => decreaseScore(deduction),
          child: Container(
            margin: EdgeInsets.all(screenWidth * 0.015),
      decoration: BoxDecoration(
        gradient: LinearGradient(
                colors: [Colors.blue[800]!, Colors.blue[900]!],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
                boxShadow: [
                  BoxShadow(
                  color: Colors.blue[900]!.withOpacity(0.4),
                  spreadRadius: (screenWidth * 0.005).clamp(2.0, 5.0),
                  blurRadius: (screenWidth * 0.015).clamp(8.0, 15.0),
                  ),
                ],
              ),
              alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: GoogleFonts.acme(
                  fontSize: (containerHeight * 0.2).clamp(40.0, 80.0),
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget buildScoreSection(double screenWidth, double screenHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight;
        return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: [Colors.grey[50]!, Colors.grey[100]!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: (screenHeight * 0.01).clamp(5.0, 10.0)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Accuracy',
                          style: GoogleFonts.acme(
                            fontSize: (screenWidth * 0.05).clamp(20.0, 32.0),
                            color: Colors.blueGrey,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      SizedBox(height: (screenHeight * 0.002).clamp(1.0, 2.0)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          score.toStringAsFixed(1),
                          style: GoogleFonts.acme(
                            fontSize: (availableHeight * 0.22).clamp(45.0, 110.0),
                            color: Colors.blue[900],
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            shadows: [
                              Shadow(
                                color: Colors.blue.withOpacity(0.15),
                                blurRadius: 1,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: (screenHeight * 0.002).clamp(1.0, 2.0)),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Remaining time:',
                              style: GoogleFonts.acme(
                                fontSize: (screenWidth * 0.035).clamp(14.0, 20.0),
                                color: isTimeUp ? Colors.red[800] : Colors.blueGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(height: (screenHeight * 0.001).clamp(0.5, 2.0)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formattedTime,
                              style: GoogleFonts.acme(
                                fontSize: (screenWidth * 0.045).clamp(16.0, 24.0),
                                color: isTimeUp ? Colors.red[800] : Colors.blueGrey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
            ),
          ],
        ),
                      if (isTimeUp)
                        Padding(
                          padding: EdgeInsets.only(top: (screenHeight * 0.005).clamp(2.0, 5.0)),
                          child: AnimatedOpacity(
                            opacity: showTimeOver ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 500),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'TIME OVER',
                                style: GoogleFonts.acme(
                                  fontSize: (screenWidth * 0.022).clamp(10.0, 16.0),
                                  color: Colors.red[800],
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(height: (screenHeight * 0.01).clamp(5.0, 10.0)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Column(
                children: [
                  if (isTimeUp)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Confirmation: $confirmSeconds seconds',
                        style: GoogleFonts.acme(
                          fontSize: (screenWidth * 0.025).clamp(12.0, 18.0),
                          color: Colors.blueGrey[700],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  SizedBox(height: (screenHeight * 0.01).clamp(8.0, 15.0)),
                  Padding(
                    padding: EdgeInsets.only(bottom: (screenHeight * 0.03).clamp(20.0, 35.0)),
                    child: ElevatedButton(
                      onPressed: navigateToNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent[700],
                        padding: EdgeInsets.symmetric(
                          horizontal: (screenWidth * 0.1).clamp(40.0, 60.0),
                          vertical: (screenHeight * 0.008).clamp(4.0, 8.0),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular((screenWidth * 0.05).clamp(20.0, 35.0)),
                        ),
                        elevation: 8,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
        child: Text(
                          'NEXT',
                          style: GoogleFonts.acme(
                            fontSize: (screenWidth * 0.035).clamp(14.0, 20.0),
            color: Colors.white,
            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _confirmTimer?.cancel();
    _blinkTimer?.cancel();
    _timerSignalSubscription?.cancel();
    _resetSignalSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        
        final statusBarHeight = (screenHeight * 0.08).clamp(50.0, 80.0);
        final statusFontSize = (screenWidth * 0.03).clamp(14.0, 20.0);
        final buttonSize = (screenWidth * 0.15).clamp(100.0, 200.0);
        
        return Scaffold(
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            child: Column(
          children: [
                // Status Bar
                Container(
                  height: statusBarHeight,
                  width: double.infinity,
                  color: Colors.grey.shade900,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                        padding: EdgeInsets.only(left: screenWidth * 0.02),
                          child: Text(
                          'Status: $_currentStatus',
                          style: GoogleFonts.acme(
                            fontSize: statusFontSize,
                            color: _currentStatus == 'Active' 
                                ? Colors.green 
                                : Colors.orange,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          SizedBox(
                            width: buttonSize * 0.4,
                            height: statusBarHeight * 0.6,
                            child: ElevatedButton(
                              onPressed: () => _updateStatus('Active'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _currentStatus == 'Active' 
                                    ? Colors.green 
                                    : Colors.grey,
                                padding: EdgeInsets.zero,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Active',
                                  style: GoogleFonts.acme(
                                    fontSize: statusFontSize * 0.8,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.01),
                          SizedBox(
                            width: buttonSize * 0.4,
                            height: statusBarHeight * 0.6,
                            child: ElevatedButton(
                              onPressed: () => _updateStatus('Offline'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _currentStatus == 'Offline' 
                                    ? Colors.orange 
                                    : Colors.grey,
                                padding: EdgeInsets.zero,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Offline',
                                  style: GoogleFonts.acme(
                                    fontSize: statusFontSize * 0.8,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: screenWidth * 0.02),
                        ],
                      ),
                    ],
                  ),
                ),
                
                // Main Content
                Expanded(
                  child: SizedBox.expand(
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: glowContainer('0.3', 0.3, screenWidth, screenHeight),
                        ),
                        Expanded(
                          flex: 3,
                          child: buildScoreSection(screenWidth, screenHeight),
                        ),
                        Expanded(
                          flex: 2,
                          child: glowContainer('0.1', 0.1, screenWidth, screenHeight),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
