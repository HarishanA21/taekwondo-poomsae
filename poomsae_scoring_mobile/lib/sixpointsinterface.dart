import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'screens/status_selection_screen.dart';
import 'home_screen.dart';

class Sixpointsinterface extends StatefulWidget {
  final double initialScore;
  final String? roomId;
  final String? judgeId;
  final String? currentRound;
  final String? email;
  final Map<String, dynamic>? currentPlayer;
  final String? poomsae01;
  final String? poomsae02;

  const Sixpointsinterface({
    super.key,
    required this.initialScore,
    this.roomId,
    this.judgeId,
    this.currentRound,
    this.email,
    this.currentPlayer,
    this.poomsae01,
    this.poomsae02,
  });

  @override
  _SixpointsinterfaceState createState() => _SixpointsinterfaceState();
}

class _SixpointsinterfaceState extends State<Sixpointsinterface> {
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();
  late double _accuracy;
  double? _speedPower;
  double? _strengthSpeed;
  double? _expression;
  String? _currentSection;
  final List<double> _scoreOptions = List.generate(20, (i) => (i + 1) * 0.1);
  final ScrollController _scrollController = ScrollController();
  bool _isWaitingForNextRound = false;
  StreamSubscription? _signalSubscription;
  int _waitingDotCount = 0;
  Timer? _waitingDotTimer;
  DateTime? _waitingStartTime; // Track when we started waiting

  @override
  void initState() {
    super.initState();
    _accuracy = widget.initialScore;
    _currentSection = 'Speed & Power';
    // Ensure waiting state is false when screen is first loaded
    _isWaitingForNextRound = false;
    _waitingStartTime = null;
    print('🎯 Sixpointsinterface initialized - Waiting: $_isWaitingForNextRound, Round: ${widget.currentRound}');
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _signalSubscription?.cancel();
    _waitingDotTimer?.cancel();
    super.dispose();
  }
  
  void _startWaitingDotAnimation() {
    _waitingDotTimer?.cancel();
    _waitingDotTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (mounted) {
        setState(() {
          _waitingDotCount = (_waitingDotCount + 1) % 6; // Cycle through 0-5 (6 dots)
        });
      }
    });
  }
  
  void _listenForNextRoundSignal() {
    if (widget.roomId == null) {
      print('⚠️ Cannot listen - roomId is null');
      return;
    }
    
    if (!_isWaitingForNextRound) {
      print('⚠️ Cannot listen - not waiting for next round');
      return;
    }
    
    print('🎧 Starting to listen for next round signal (waiting after ${widget.currentRound})...');
    _startWaitingDotAnimation();
    
    _signalSubscription?.cancel();
    _signalSubscription = _databaseRef
        .child('rooms')
        .child(widget.roomId!)
        .child('startSignal')
        .onValue
        .listen((event) {
      // Double check we're still waiting before processing
      if (!_isWaitingForNextRound || !mounted) {
        print('⚠️ Ignoring signal - not waiting ($_isWaitingForNextRound) or not mounted ($mounted)');
        return;
      }
      
      if (event.snapshot.exists) {
        final signal = event.snapshot.value;
        if (signal is Map) {
          final signalData = Map<String, dynamic>.from(signal);
          final round = signalData['round']?.toString();
          final timestamp = signalData['timestamp']?.toString();
          
          print('📡 Signal received in waiting UI - Round: $round, Current round: ${widget.currentRound}, Waiting: $_isWaitingForNextRound, Timestamp: $timestamp, Waiting started: $_waitingStartTime');
          
          // Ignore first round signals - we only want second round signals
          if (round == 'firstRound') {
            print('⚠️ Ignoring first round signal - we are waiting for second round');
            return;
          }
          
          // Only proceed if it's the second round signal (and we're waiting after first round)
          // Also check that this signal came AFTER we started waiting (to avoid old signals)
          if (round == 'secondRound' && 
              widget.currentRound == 'firstRound' && 
              _isWaitingForNextRound &&
              mounted &&
              _waitingStartTime != null) {
            
            // Check if signal timestamp is after we started waiting (ignore old signals)
            if (timestamp != null) {
              try {
                final signalTime = DateTime.parse(timestamp);
                if (signalTime.isBefore(_waitingStartTime!)) {
                  print('⚠️ Ignoring old signal - signal time: $signalTime, waiting started: $_waitingStartTime');
                  return;
                }
              } catch (e) {
                print('⚠️ Error parsing signal timestamp: $e');
              }
            }
            // Convert currentPlayer safely
            Map<String, dynamic>? currentPlayerMap;
            final playerData = signalData['currentPlayer'];
            if (playerData != null && playerData is Map) {
              currentPlayerMap = {};
              playerData.forEach((key, value) {
                final stringKey = key.toString();
                if (value is Map) {
                  final nestedMap = <String, dynamic>{};
                  value.forEach((k, v) {
                    nestedMap[k.toString()] = v;
                  });
                  currentPlayerMap![stringKey] = nestedMap;
                } else {
                  currentPlayerMap![stringKey] = value;
                }
              });
            }
            
            // Navigate back to HomeScreen for second round
            if (mounted) {
              _waitingDotTimer?.cancel();
              print('🔄 Navigating to HomeScreen for second round');
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => HomeScreen(
                    roomId: widget.roomId!,
                    judgeId: widget.judgeId!,
                    email: widget.email ?? '',
                    initialStatus: 'Active',
                    currentPlayer: currentPlayerMap ?? widget.currentPlayer ?? {},
                    poomsae01: signalData['poomsae01']?.toString() ?? widget.poomsae01,
                    poomsae02: signalData['poomsae02']?.toString() ?? widget.poomsae02,
                    initialRound: 'secondRound', // Explicitly set to secondRound
                  ),
                ),
              );
            }
          }
        }
      }
    });
  }
  
  Widget _buildWaitingUI(double screenWidth, double screenHeight) {
    final dots = List.filled(_waitingDotCount + 1, '.').join();
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Wait until the game begins$dots',
              style: GoogleFonts.acme(
                fontSize: (screenWidth * 0.06).clamp(20.0, 32.0),
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: (screenHeight * 0.02).clamp(15.0, 25.0)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Scores submitted successfully',
              style: GoogleFonts.acme(
                fontSize: (screenWidth * 0.04).clamp(16.0, 24.0),
                color: Colors.green,
              ),
            ),
          ),
          SizedBox(height: (screenHeight * 0.03).clamp(20.0, 30.0)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Waiting for second round...',
              style: GoogleFonts.acme(
                fontSize: (screenWidth * 0.035).clamp(14.0, 20.0),
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreBox(String label, String score, bool isActive, double screenWidth, double screenHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTap: () {
            if (label == 'Accuracy') return;
            setState(() {
              _currentSection = isActive ? null : label;
              if (isActive) _scrollController.jumpTo(0);
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: (screenHeight * 0.11).clamp(60.0, 100.0),
            margin: EdgeInsets.symmetric(vertical: (screenHeight * 0.01).clamp(5.0, 10.0)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
                colors: isActive
                    ? [Colors.blue.shade800, Colors.blue.shade900]
                    : [
                  Colors.white.withOpacity(0.1),
                  Colors.blue.shade400.withOpacity(0.3)
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
              borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(8.0, 15.0)),
              border: isActive
                  ? Border.all(color: Colors.cyanAccent, width: 2)
                  : null,
              boxShadow: isActive
                  ? [
                BoxShadow(
                  color: Colors.cyanAccent.withOpacity(0.3),
                  blurRadius: 15,
                  spreadRadius: 2,
                )
              ]
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: (screenWidth * 0.04).clamp(15.0, 30.0)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
              child: Text(
                label,
                        style: GoogleFonts.acme(
                          fontSize: (screenWidth * 0.045).clamp(18.0, 32.0),
                          color: isActive ? Colors.cyanAccent : Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                      ),
                    ),
                  ),
                  Container(
                    width: (screenWidth * 0.18).clamp(60.0, 120.0),
                    decoration: BoxDecoration(
                      color: isActive
                          ? Colors.black.withOpacity(0.4)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(6.0, 12.0)),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
              child: Text(
                score,
                          style: GoogleFonts.acme(
                            fontSize: (screenWidth * 0.05).clamp(18.0, 28.0),
                            color: isActive ? Colors.cyanAccent : Colors.white70,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
          ),
        );
      },
    );
  }

  Widget _buildScoreSelector(double screenWidth, double screenHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
    return Container(
          margin: EdgeInsets.only(bottom: (screenHeight * 0.02).clamp(10.0, 20.0)),
          padding: EdgeInsets.all((screenWidth * 0.03).clamp(10.0, 20.0)),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(8.0, 15.0)),
            border: Border.all(color: Colors.cyanAccent.withOpacity(0.5)),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Select $_currentSection Score',
                  style: GoogleFonts.acme(
                    fontSize: (screenWidth * 0.04).clamp(14.0, 20.0),
                    color: Colors.cyanAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(height: (screenHeight * 0.01).clamp(5.0, 10.0)),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _calculateColumnCount(constraints.maxWidth),
                  childAspectRatio: 1,
                  mainAxisSpacing: (screenWidth * 0.01).clamp(3.0, 8.0),
                  crossAxisSpacing: (screenWidth * 0.01).clamp(3.0, 8.0),
                ),
                itemCount: _scoreOptions.length,
                itemBuilder: (context, index) {
                  final score = _scoreOptions[index];
                  return InkWell(
                    onTap: () => _handleScoreSelection(score),
                    borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(6.0, 12.0)),
                    child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
                          colors: _getCurrentScore() == score
                              ? [Colors.cyanAccent, Colors.blueAccent]
                              : [Colors.blueGrey.shade800, Colors.blueGrey.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
                        borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(6.0, 12.0)),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            score.toStringAsFixed(1),
                            style: GoogleFonts.acme(
                              fontSize: (screenWidth * 0.035).clamp(12.0, 18.0),
                              color: _getCurrentScore() == score
                                  ? Colors.black
                                  : Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  int _calculateColumnCount(double width) {
    if (width > 600) return 10;
    if (width > 400) return 8;
    return 6;
  }

  double? _getCurrentScore() {
    switch (_currentSection) {
      case 'Speed & Power':
        return _speedPower;
      case 'Strength / Speed':
        return _strengthSpeed;
      case 'Expression of Energy':
        return _expression;
      default:
        return null;
    }
  }

  Widget _buildTotalScoreRow(double total, double screenWidth, {required TextStyle labelStyle, required TextStyle valueStyle}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: (screenWidth * 0.015).clamp(6.0, 12.0)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total Score :',
            style: labelStyle,
          ),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: (screenWidth * 0.03).clamp(10.0, 15.0),
              vertical: (screenWidth * 0.01).clamp(3.0, 6.0),
            ),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              (total).toStringAsFixed(2),
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }

  void _handleScoreSelection(double score) {
    setState(() {
      switch (_currentSection) {
        case 'Speed & Power':
          _speedPower = score;
          _currentSection = _strengthSpeed == null ? 'Strength / Speed' : null;
          break;
        case 'Strength / Speed':
          _strengthSpeed = score;
          _currentSection = _expression == null ? 'Expression of Energy' : null;
          break;
        case 'Expression of Energy':
          _expression = score;
          _currentSection = null;
          break;
      }
    });
  }

  bool get _allScoresSelected =>
      _speedPower != null && _strengthSpeed != null && _expression != null;

  Widget _buildScoreRow(String label, double score, double screenWidth) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: (screenWidth * 0.01).clamp(4.0, 8.0)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: GoogleFonts.acme(
                fontSize: (screenWidth * 0.04).clamp(14.0, 20.0),
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
      child: Text(
              score.toStringAsFixed(1),
              style: GoogleFonts.acme(
                fontSize: (screenWidth * 0.04).clamp(14.0, 20.0),
          fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final screenHeight = constraints.maxHeight;

        return Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: OrientationBuilder(
              builder: (context, orientation) {
                // Show waiting UI if waiting for next round
                if (_isWaitingForNextRound) {
                  print('🎯 Showing waiting UI - Round: ${widget.currentRound}, Waiting: $_isWaitingForNextRound');
                  return _buildWaitingUI(screenWidth, screenHeight);
                }
                
                print('🎯 Showing scoring UI - Round: ${widget.currentRound}, Waiting: $_isWaitingForNextRound');
                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: (screenWidth * 0.04).clamp(15.0, 25.0),
                        vertical: (screenHeight * 0.02).clamp(10.0, 20.0),
                      ),
                      child: Row(
          children: [
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: orientation == Orientation.portrait
                                  ? (screenWidth * 0.07).clamp(24.0, 40.0)
                                  : (screenHeight * 0.04).clamp(20.0, 30.0),
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
              child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Scoring Panel',
                                  style: GoogleFonts.acme(
                                    color: Colors.cyanAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: orientation == Orientation.portrait
                                        ? (screenWidth * 0.06).clamp(20.0, 32.0)
                                        : (screenHeight * 0.04).clamp(18.0, 28.0),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        physics: const BouncingScrollPhysics(),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: (screenWidth * 0.04).clamp(15.0, 25.0),
                            vertical: (screenHeight * 0.02).clamp(10.0, 20.0),
                          ),
                          child: Column(
                            children: [
                              _buildScoreBox('Accuracy', _accuracy.toStringAsFixed(1), false, screenWidth, screenHeight),
                              SizedBox(height: (screenHeight * 0.02).clamp(10.0, 20.0)),
                              _buildScoreBox(
                                'Speed & Power',
                                _speedPower?.toStringAsFixed(1) ?? '--',
                                _currentSection == 'Speed & Power',
                                screenWidth,
                                screenHeight,
                              ),
                              if (_currentSection == 'Speed & Power') _buildScoreSelector(screenWidth, screenHeight),
                              SizedBox(height: (screenHeight * 0.02).clamp(10.0, 20.0)),
                              _buildScoreBox(
                                'Strength / Speed',
                                _strengthSpeed?.toStringAsFixed(1) ?? '--',
                                _currentSection == 'Strength / Speed',
                                screenWidth,
                                screenHeight,
                              ),
                              if (_currentSection == 'Strength / Speed') _buildScoreSelector(screenWidth, screenHeight),
                              SizedBox(height: (screenHeight * 0.02).clamp(10.0, 20.0)),
                              _buildScoreBox(
                                'Expression of Energy',
                                _expression?.toStringAsFixed(1) ?? '--',
                                _currentSection == 'Expression of Energy',
                                screenWidth,
                                screenHeight,
                              ),
                              if (_currentSection == 'Expression of Energy') _buildScoreSelector(screenWidth, screenHeight),
                              if (_allScoresSelected)
                                Padding(
                                  padding: EdgeInsets.only(bottom: (screenHeight * 0.02).clamp(15.0, 25.0)),
                child: ElevatedButton(
                  onPressed: () {
                                      final total = (_accuracy + _speedPower! + _strengthSpeed! + _expression!);
                                      showDialog(
                                        context: context,
                                        builder: (context) => ResponsiveDialog(
                                          screen: Size(screenWidth, screenHeight),
                                          title: 'Confirm Scores',
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Divider(
                                                color: Colors.cyanAccent.withOpacity(0.5),
                                                thickness: 1,
                                              ),
                                              _buildScoreRow('Accuracy', _accuracy, screenWidth),
                                              _buildScoreRow('Speed & Power', _speedPower!, screenWidth),
                                              _buildScoreRow('Strength/Speed', _strengthSpeed!, screenWidth),
                                              _buildScoreRow('Expression', _expression!, screenWidth),
                                              Padding(
                                                padding: EdgeInsets.only(top: (screenWidth * 0.02).clamp(6.0, 12.0)),
                                                child: _buildTotalScoreRow(
                                                  total,
                                                  screenWidth,
                                                  labelStyle: GoogleFonts.acme(
                                                    fontSize: (screenWidth * 0.04).clamp(14.0, 20.0),
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.black,
                                                  ),
                                                  valueStyle: GoogleFonts.acme(
                                                    fontSize: (screenWidth * 0.045).clamp(16.0, 22.0),
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.black,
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
                                                  fontSize: (screenWidth * 0.035).clamp(14.0, 18.0),
                                                ),
                                              ),
                                            ),
                                            ElevatedButton(
                                              onPressed: () async {
                                                // Close dialog first
                                                Navigator.pop(context);
                                                
                                                // Wait a bit for dialog to close
                                                await Future.delayed(const Duration(milliseconds: 200));
                                                
                                                if (!mounted) return;
                                                
                                                try {
                                                  if (widget.roomId == null || widget.judgeId == null || widget.currentRound == null) {
                                                    if (mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(content: Text('Missing required information!')),
                                                      );
                                                    }
                                                    return;
                                                  }

                                                  // Round all values to 1 decimal place
                                                  final roundedSpeedPower = double.parse((_speedPower!).toStringAsFixed(1));
                                                  final roundedStrengthSpeed = double.parse((_strengthSpeed!).toStringAsFixed(1));
                                                  final roundedExpression = double.parse((_expression!).toStringAsFixed(1));

                                                  // Calculate pres score (total of speed, strength, expression)
                                                  final presScore = double.parse(
                                                      (roundedSpeedPower + roundedStrengthSpeed + roundedExpression)
                                                          .toStringAsFixed(1)
                                                  );

                                                  // Get assignedJudgeId from the judge node
                                                  final judgeSnapshot = await _databaseRef
                                                      .child('rooms')
                                                      .child(widget.roomId!)
                                                      .child('judges')
                                                      .child(widget.judgeId!)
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
                                                  
                                                  // Determine path based on current round
                                                  final path = widget.currentRound == 'firstRound' 
                                                      ? 'judges/poomsae1_left/$judgeKey/Pres'
                                                      : 'judges/poomsae2_right/$judgeKey/Pres';
                                                  
                                                  print('💾 Saving presentation score - Round: ${widget.currentRound}, Path: $path, Score: $presScore');
                                                  await _databaseRef.child(path).set(presScore);
                                                  
                                                  print('✅ Pres score saved: $presScore to $path');
                                                  
                                                  // Check if this is second round - if so, go back to status selection screen
                                                  if (widget.currentRound == 'secondRound') {
                                                    // Second round completed - navigate back to status selection screen
                                                    if (mounted) {
                                                      print('✅ Second round completed - navigating back to status selection screen');
                                                      Navigator.pushReplacement(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (context) => StatusSelectionScreen(
                                                            roomId: widget.roomId!,
                                                            judgeId: widget.judgeId!,
                                                            email: widget.email!,
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  } else {
                                                    // First round completed - show waiting UI for second round
                                                    if (mounted) {
                                                      setState(() {
                                                        _isWaitingForNextRound = true;
                                                        _waitingStartTime = DateTime.now(); // Record when we started waiting
                                                      });
                                                      
                                                      // Listen for next round signal
                                                      _listenForNextRoundSignal();
                                                      
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(content: Text('Scores saved successfully! Waiting for second round...')),
                                                      );
                                                    }
                                                  }
                                                } catch (e) {
                                                  if (mounted) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(content: Text('Error saving scores: $e')),
                                                    );
                                                  }
                                                }
                                              },
                                              child: Text(
                                                'Confirm',
                                                style: GoogleFonts.acme(
                                                  fontSize: (screenWidth * 0.035).clamp(14.0, 18.0),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                  },
                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.cyanAccent,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: (screenWidth * 0.08).clamp(25.0, 40.0),
                                        vertical: (screenHeight * 0.015).clamp(8.0, 12.0),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
                                      ),
                                      elevation: 5,
                                    ),
                                    child: Text(
                                      'SUBMIT',
                                      style: GoogleFonts.acme(
                                        color: Colors.black,
                                        fontSize: (screenWidth * 0.04).clamp(14.0, 20.0),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class ResponsiveDialog extends StatelessWidget {
  final Size screen;
  final String title;
  final Widget content;
  final List<Widget> actions;

  const ResponsiveDialog({
    super.key,
    required this.screen,
    required this.title,
    required this.content,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular((screen.width * 0.05).clamp(15.0, 25.0)),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: screen.width * 0.9,
          maxHeight: screen.height * 0.7,
        ),
        padding: EdgeInsets.all((screen.width * 0.03).clamp(10.0, 20.0)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: (screen.width * 0.05).clamp(18.0, 24.0),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: (screen.height * 0.01).clamp(5.0, 10.0)),
            Expanded(
              child: SingleChildScrollView(
                child: content,
              ),
            ),
            SizedBox(height: (screen.height * 0.01).clamp(5.0, 10.0)),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: actions,
            ),
          ],
        ),
      ),
    );
  }
}
