import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../home_screen.dart';
import '../services/judge_service.dart';

class StatusSelectionScreen extends StatefulWidget {
  final String roomId;
  final String judgeId;
  final String email;

  const StatusSelectionScreen({
    super.key,
    required this.roomId,
    required this.judgeId,
    required this.email,
  });

  @override
  State<StatusSelectionScreen> createState() => _StatusSelectionScreenState();
}

class _StatusSelectionScreenState extends State<StatusSelectionScreen> {
  final JudgeService _judgeService = JudgeService();
  String _currentStatus = 'Offline';
  int _totalJudges = 0;
  int _activeJudges = 0;
  StreamSubscription? _judgesSubscription;
  StreamSubscription? _totalJudgesSubscription;
  StreamSubscription? _startSignalSubscription;
  int _dotCount = 0;
  Timer? _dotTimer;
  DateTime? _screenStartTime; // Track when screen was loaded

  @override
  void initState() {
    super.initState();
    _screenStartTime = DateTime.now(); // Record when screen started
    print('📱 StatusSelectionScreen initialized at $_screenStartTime');
    // Don't automatically set status to Offline - let user choose or preserve existing status
    // Only set to Offline if this is the first time (after login)
    // Check current status from database first
    _loadCurrentStatus();
    _listenToJudgesStatus();
    _listenToTotalJudgesCount();
    _listenToStartSignal();
    _startDotAnimation();
  }
  
  Future<void> _loadCurrentStatus() async {
    try {
      // Try to get current status from database
      final status = await _judgeService.getJudgeStatus(widget.roomId, widget.judgeId);
      if (status != null && mounted) {
        setState(() {
          _currentStatus = status;
        });
      } else {
        // If no status exists, default to Offline (first time)
        if (mounted) {
          _updateStatus('Offline');
        }
      }
    } catch (e) {
      print('⚠️ Error loading current status: $e');
      // Default to Offline if error
      if (mounted) {
        _updateStatus('Offline');
      }
    }
  }

  void _startDotAnimation() {
    _dotTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _dotCount = (_dotCount + 1) % 6; // Cycle through 0-5 (6 dots)
        });
      }
    });
  }

  void _listenToJudgesStatus() {
    _judgesSubscription = _judgeService.getAllJudgesStatusStream(widget.roomId).listen((judges) {
      if (mounted) {
        setState(() {
          _activeJudges = judges.values.where((judge) => judge['status'] == 'Active').length;
        });
      }
    });
  }
  
  void _listenToTotalJudgesCount() {
    _totalJudgesSubscription = _judgeService.getTotalJudgesCountStream(widget.roomId).listen((count) {
      if (mounted) {
        setState(() {
          _totalJudges = count;
        });
      }
    });
    // Also get initial count
    _judgeService.getTotalJudgesCount(widget.roomId).then((count) {
      if (mounted) {
        setState(() {
          _totalJudges = count;
        });
      }
    });
  }

  void _listenToStartSignal() {
    _startSignalSubscription?.cancel();
    _startSignalSubscription = _judgeService.getStartSignalStream(widget.roomId, widget.judgeId).listen((signal) {
      if (!mounted || _screenStartTime == null) return;
      
      print('📡 Start signal received: $signal');
      print('Current status: $_currentStatus, Screen started: $_screenStartTime');
      
      try {
        // Check if signal has timestamp and is NEW (came after screen was loaded)
        final timestamp = signal?['timestamp']?.toString();
        if (timestamp != null) {
          try {
            final signalTime = DateTime.parse(timestamp);
            if (signalTime.isBefore(_screenStartTime!)) {
              print('⚠️ Ignoring old start signal - signal time: $signalTime, screen started: $_screenStartTime');
              return;
            }
            print('✅ New start signal received - timestamp: $timestamp');
          } catch (e) {
            print('⚠️ Error parsing signal timestamp: $e');
            // If we can't parse timestamp, don't process to be safe
            return;
          }
        } else {
          // If no timestamp, don't process to avoid false positives
          print('⚠️ Start signal has no timestamp - ignoring');
          return;
        }
        
        if (signal != null && signal['currentPlayer'] != null && _currentStatus == 'Active') {
          print('✅ Conditions met - Navigating to scoring UI');
          
          // Safely convert currentPlayer to Map<String, dynamic>
          // Firebase returns _Map<Object?, Object?> which needs explicit conversion
          Map<String, dynamic>? currentPlayerMap;
          final playerData = signal['currentPlayer'];
          
          try {
            if (playerData != null) {
              // Convert any Map type to Map<String, dynamic>
              if (playerData is Map) {
                // Use explicit conversion to handle Firebase's _Map<Object?, Object?>
                currentPlayerMap = <String, dynamic>{};
                for (var entry in playerData.entries) {
                  final key = entry.key.toString();
                  final value = entry.value;
                  
                  // Handle nested maps recursively
                  if (value is Map) {
                    final nestedMap = <String, dynamic>{};
                    for (var nestedEntry in value.entries) {
                      nestedMap[nestedEntry.key.toString()] = nestedEntry.value;
                    }
                    currentPlayerMap[key] = nestedMap;
                  } else {
                    currentPlayerMap[key] = value;
                  }
                }
              } else {
                print('⚠️ playerData is not a Map: ${playerData.runtimeType}');
              }
            }
          } catch (e, stackTrace) {
            print('❌ Error converting currentPlayer: $e');
            print('Stack trace: $stackTrace');
            currentPlayerMap = null;
          }
          
          print('Player: $currentPlayerMap');
          print('Poomsae 01: ${signal['poomsae01']}');
          print('Poomsae 02: ${signal['poomsae02']}');
          print('Round: ${signal['round']}');
          
          // Get round from signal (default to firstRound if not specified)
          final round = signal['round']?.toString() ?? 'firstRound';
          print('📋 Round from signal: $round');
          
          // Navigate to home screen (scoring UI) when start signal is received with poomsae data
          if (mounted && currentPlayerMap != null) {
            // Create a HomeScreen that will listen to timer signal and set the round
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomeScreen(
                  roomId: widget.roomId,
                  judgeId: widget.judgeId,
                  email: widget.email,
                  initialStatus: _currentStatus,
                  currentPlayer: currentPlayerMap,
                  poomsae01: signal['poomsae01']?.toString(),
                  poomsae02: signal['poomsae02']?.toString(),
                  initialRound: round, // Pass round from signal
                ),
              ),
            );
          } else {
            print('⚠️ Cannot navigate: mounted=${mounted}, currentPlayerMap=$currentPlayerMap');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Error: Invalid player data received'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        } else {
          if (signal == null) {
            print('⚠️ Signal is null');
          } else if (signal['currentPlayer'] == null) {
            print('⚠️ currentPlayer is null in signal');
          } else if (_currentStatus != 'Active') {
            print('⚠️ Judge status is not Active (current: $_currentStatus)');
          }
        }
      } catch (e, stackTrace) {
        print('❌ Error processing start signal: $e');
        print('Stack trace: $stackTrace');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error loading scoring UI: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }, onError: (error) {
      print('❌ Error listening to start signal: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error receiving signal: $error'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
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

  @override
  void dispose() {
    _judgesSubscription?.cancel();
    _totalJudgesSubscription?.cancel();
    _startSignalSubscription?.cancel();
    _dotTimer?.cancel();
    super.dispose();
  }

  Widget _buildAnimatedDots(double screenWidth) {
    // Show dots from 1 to 6, cycling continuously
    final dotCount = _dotCount + 1;
    final dotSize = (screenWidth * 0.015).clamp(8.0, 12.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: List.generate(6, (index) {
        final isVisible = index < dotCount;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: (screenWidth * 0.015).clamp(4.0, 8.0)),
          child: Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isVisible ? Colors.white : Colors.white.withOpacity(0.2),
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;
        
        final buttonWidth = (screenWidth * 0.3).clamp(150.0, 300.0);
        final buttonHeight = (screenHeight * 0.1).clamp(60.0, 100.0);
        final fontSize = (screenWidth * 0.05).clamp(18.0, 32.0);
        final messageFontSize = (screenWidth * 0.04).clamp(16.0, 24.0);
        final borderRadius = (screenWidth * 0.02).clamp(10.0, 20.0);
        
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black,
                  Colors.blue.shade900,
                  Colors.black,
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Spacer(),
                  
                  // Status Selection Title
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Set Your Status',
                      style: GoogleFonts.acme(
                        fontSize: fontSize * 1.2,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2,
                        shadows: [
                          Shadow(
                            color: Colors.blue.withOpacity(0.8),
                            blurRadius: (screenWidth * 0.02).clamp(10.0, 20.0),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.05),
                  
                  // Status Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Active Button
                      Container(
                        width: buttonWidth,
                        height: buttonHeight,
                        decoration: BoxDecoration(
                          gradient: _currentStatus == 'Active'
                              ? LinearGradient(
                                  colors: [Colors.green, Colors.green.shade700],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(borderRadius),
                          boxShadow: _currentStatus == 'Active'
                              ? [
                                  BoxShadow(
                                    color: Colors.green.withOpacity(0.5),
                                    blurRadius: (screenWidth * 0.015).clamp(10.0, 20.0),
                                    spreadRadius: (screenWidth * 0.003).clamp(2.0, 5.0),
                                  ),
                                ]
                              : null,
                        ),
                        child: ElevatedButton(
                          onPressed: () => _updateStatus('Active'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _currentStatus == 'Active'
                                ? Colors.transparent
                                : Colors.grey.shade700,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(borderRadius),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Active',
                              style: GoogleFonts.acme(
                                fontSize: fontSize,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      
                      SizedBox(width: screenWidth * 0.05),
                      
                      // Offline Button
                      Container(
                        width: buttonWidth,
                        height: buttonHeight,
                        decoration: BoxDecoration(
                          gradient: _currentStatus == 'Offline'
                              ? LinearGradient(
                                  colors: [Colors.red, Colors.red.shade700],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(borderRadius),
                          boxShadow: _currentStatus == 'Offline'
                              ? [
                                  BoxShadow(
                                    color: Colors.red.withOpacity(0.5),
                                    blurRadius: (screenWidth * 0.015).clamp(10.0, 20.0),
                                    spreadRadius: (screenWidth * 0.003).clamp(2.0, 5.0),
                                  ),
                                ]
                              : null,
                        ),
                        child: ElevatedButton(
                          onPressed: () => _updateStatus('Offline'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _currentStatus == 'Offline'
                                ? Colors.transparent
                                : Colors.grey.shade700,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(borderRadius),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Offline',
                              style: GoogleFonts.acme(
                                fontSize: fontSize,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  SizedBox(height: screenHeight * 0.08),
                  
                  // Connected Judges Info
                  if (_totalJudges > 0)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Connected: $_activeJudges/$_totalJudges',
                        style: GoogleFonts.acme(
                          fontSize: messageFontSize * 0.8,
                          color: Colors.white70,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  
                  SizedBox(height: screenHeight * 0.05),
                  
                  // Wait Message with Animated Dots
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Wait until the game begins',
                          style: GoogleFonts.acme(
                            fontSize: messageFontSize,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      SizedBox(width: screenWidth * 0.01),
                      _buildAnimatedDots(screenWidth),
                    ],
                  ),
                  
                  Spacer(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

