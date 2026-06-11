import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../models/tournament.dart';
import '../models/player.dart';
import '../models/judge_credentials.dart';
import '../services/room_service.dart';
import 'scoring_display_screen.dart';
import 'tournament_results_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TournamentExecutionScreen extends StatefulWidget {
  final Tournament tournament;
  final String roomId;

  const TournamentExecutionScreen({
    super.key,
    required this.tournament,
    required this.roomId,
  });

  @override
  State<TournamentExecutionScreen> createState() => _TournamentExecutionScreenState();
}

class _TournamentExecutionScreenState extends State<TournamentExecutionScreen> {
  final RoomService _roomService = RoomService();
  
  String? _selectedPoomsae01;
  String? _selectedPoomsae02;
  final TextEditingController _roundTimeController = TextEditingController(text: '60');
  int _roundTimeSeconds = 60; // Default 60 seconds
  final TextEditingController _breakTimeController = TextEditingController(text: '30');
  int _breakTimeSeconds = 30; // Default 30 seconds break between rounds
  
  static const List<String> _poomsaeOptions = [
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
  
  List<String> get poomsaeOptions => _poomsaeOptions;
  
  // Judges status tracking
  List<JudgeCredentials> _judges = [];
  Map<String, dynamic> _connectedDevices = {};
  Map<String, String?> _judgeIdAssignments = {}; // deviceId -> assignedJudgeId
  Map<String, String> _previousStatuses = {}; // deviceId -> previous status
  StreamSubscription? _devicesSubscription;
  StreamSubscription? _playersSubscription;
  bool _isSyncing = false;
  bool _isJudgesStatusExpanded = false;
  Map<String, double> _playerScores = {}; // playerId -> totalScore
  Map<String, double> _playerFirstRoundScores = {}; // playerId -> firstRoundScore
  Map<String, double> _playerSecondRoundScores = {}; // playerId -> secondRoundScore
  Map<String, String> _playerStatuses = {}; // playerId -> status

  @override
  void initState() {
    super.initState();
    _loadJudges();
    _listenToConnectedDevices();
    _listenToPlayerScores();
    _loadRoundTime();
    _roundTimeController.addListener(_onRoundTimeChanged);
    _loadBreakTime();
    _breakTimeController.addListener(_onBreakTimeChanged);
  }
  
  @override
  void dispose() {
    _devicesSubscription?.cancel();
    _playersSubscription?.cancel();
    _roundTimeController.dispose();
    _breakTimeController.dispose();
    super.dispose();
  }
  
  Future<void> _loadRoundTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs != null) {
        final savedTime = prefs.getInt('roundTime_${widget.tournament.id}');
        if (savedTime != null && savedTime > 0) {
          if (mounted) {
            setState(() {
              _roundTimeSeconds = savedTime;
              _roundTimeController.text = savedTime.toString();
            });
          }
        }
      }
    } catch (e) {
      print('Error loading round time: $e');
      // Continue with default value if loading fails
    }
  }
  
  void _onRoundTimeChanged() {
    final timeText = _roundTimeController.text;
    if (timeText.isNotEmpty) {
      final time = int.tryParse(timeText);
      if (time != null && time > 0) {
        setState(() {
          _roundTimeSeconds = time;
        });
        // Save to SharedPreferences (async, don't await)
        SharedPreferences.getInstance().then((prefs) {
          if (prefs != null) {
            prefs.setInt('roundTime_${widget.tournament.id}', time).catchError((e) {
              print('Error saving round time: $e');
            });
          }
        }).catchError((e) {
          print('Error getting SharedPreferences: $e');
        });
      }
    }
  }

  Future<void> _loadBreakTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs != null) {
        final savedTime = prefs.getInt('breakTime_${widget.tournament.id}');
        if (savedTime != null && savedTime > 0) {
          if (mounted) {
            setState(() {
              _breakTimeSeconds = savedTime;
              _breakTimeController.text = savedTime.toString();
            });
          }
        }
      }
    } catch (e) {
      print('Error loading break time: $e');
      // Continue with default value if loading fails
    }
  }

  void _onBreakTimeChanged() {
    final timeText = _breakTimeController.text;
    if (timeText.isNotEmpty) {
      final time = int.tryParse(timeText);
      if (time != null && time > 0) {
        setState(() {
          _breakTimeSeconds = time;
        });
        // Save to SharedPreferences (async, don't await)
        SharedPreferences.getInstance().then((prefs) {
          if (prefs != null) {
            prefs.setInt('breakTime_${widget.tournament.id}', time).catchError((e) {
              print('Error saving break time: $e');
            });
          }
        }).catchError((e) {
          print('Error getting SharedPreferences: $e');
        });
      }
    }
  }

  void _listenToPlayerScores() {
    _playersSubscription?.cancel();
    _playersSubscription = FirebaseFirestore.instance
        .collection('tournaments')
        .doc(widget.tournament.id)
        .collection('players')
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        setState(() {
          for (var doc in snapshot.docs) {
            final data = doc.data();
            final playerId = doc.id;
            _playerScores[playerId] = (data['totalScore'] as num?)?.toDouble() ?? 0.0;
            _playerFirstRoundScores[playerId] = (data['firstRoundScore'] as num?)?.toDouble() ?? 0.0;
            _playerSecondRoundScores[playerId] = (data['secondRoundScore'] as num?)?.toDouble() ?? 0.0;
            _playerStatuses[playerId] = data['status']?.toString() ?? 'pending';
          }
        });
      }
    });
  }
  
  Future<void> _loadJudges() async {
    try {
      final roomData = await _roomService.getExistingRoomData(widget.roomId);
      if (roomData != null) {
        final firestoreData = roomData['firestore'] as Map<String, dynamic>;
        if (firestoreData['judges'] != null) {
          setState(() {
            _judges = (firestoreData['judges'] as List)
                .map((j) => JudgeCredentials.fromMap(j as Map<String, dynamic>))
                .toList();
          });
        }
      }
    } catch (e) {
      print('Error loading judges: $e');
    }
  }
  
  void _listenToConnectedDevices() {
    _devicesSubscription?.cancel();
    _devicesSubscription = _roomService.getConnectedDevicesStream(widget.roomId).listen((devices) {
      if (mounted) {
        final previousDevices = Map<String, dynamic>.from(_connectedDevices);
        
        setState(() {
          _connectedDevices = devices.map((key, value) {
            if (value is Map) {
              return MapEntry(key.toString(), Map<String, dynamic>.from(value));
            }
            return MapEntry(key.toString(), value);
          });
          
          // Load assigned judge IDs
          _loadAssignedJudgeIds();
          
          // Check for status changes and show notifications
          _checkStatusChanges(previousDevices);
        });
      }
    });
  }
  
  void _loadAssignedJudgeIds() {
    for (var entry in _connectedDevices.entries) {
      final judgeData = entry.value;
      if (judgeData is Map) {
        final judgeDataMap = Map<String, dynamic>.from(judgeData);
        final deviceId = judgeDataMap['deviceId']?.toString();
        final assignedJudgeId = judgeDataMap['assignedJudgeId']?.toString();
        
        if (deviceId != null && deviceId.isNotEmpty && 
            assignedJudgeId != null && assignedJudgeId.isNotEmpty) {
          _judgeIdAssignments[deviceId] = assignedJudgeId;
        }
      }
    }
  }
  
  void _checkStatusChanges(Map<String, dynamic> previousDevices) {
    for (var entry in _connectedDevices.entries) {
      final judgeData = entry.value;
      if (judgeData is Map) {
        final judgeDataMap = Map<String, dynamic>.from(judgeData);
        final deviceId = judgeDataMap['deviceId']?.toString();
        final currentStatus = judgeDataMap['status']?.toString() ?? 'Offline';
        final assignedJudgeId = judgeDataMap['assignedJudgeId']?.toString();
        
        if (deviceId != null && deviceId.isNotEmpty && assignedJudgeId != null) {
          final previousStatus = _previousStatuses[deviceId];
          
          // Check if status changed to Offline
          if (previousStatus != null && 
              previousStatus == 'Active' && 
              currentStatus == 'Offline') {
            // Show notification
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '$assignedJudgeId went offline',
                  style: GoogleFonts.acme(),
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 3),
              ),
            );
          }
          
          _previousStatuses[deviceId] = currentStatus;
        }
      }
    }
  }
  
  Future<void> _syncWithDatabase() async {
    setState(() => _isSyncing = true);
    try {
      await _roomService.syncCredentialsToRealtimeDatabase(widget.roomId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully synced with database!',
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error syncing: $e',
              style: GoogleFonts.acme(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }
  
  Future<void> _editJudgeId(String deviceId, String? currentJudgeId) async {
    // Find total judges count
    final totalJudges = _judges.length;
    final judgeIdOptions = List.generate(
      totalJudges,
      (index) => 'Judge ${(index + 1).toString().padLeft(2, '0')}',
    );
    
    String? selectedJudgeId = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: Text(
          'Edit Judge ID',
          style: GoogleFonts.acme(color: Colors.white),
        ),
        content: DropdownButton<String>(
          value: currentJudgeId,
          hint: Text(
            'Select Judge ID',
            style: GoogleFonts.acme(color: Colors.white70),
          ),
          isExpanded: true,
          dropdownColor: Colors.grey.shade800,
          style: GoogleFonts.acme(color: Colors.white),
          items: judgeIdOptions.map((id) {
            return DropdownMenuItem<String>(
              value: id,
              child: Text(id),
            );
          }).toList(),
          onChanged: (value) {
            Navigator.pop(context, value);
          },
        ),
      ),
    );
    
    if (selectedJudgeId != null && selectedJudgeId != currentJudgeId) {
      try {
        await _roomService.assignJudgeId(
          roomId: widget.roomId,
          deviceId: deviceId,
          assignedJudgeIdLabel: selectedJudgeId,
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Judge ID updated successfully!',
                style: GoogleFonts.acme(),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error updating judge ID: $e',
                style: GoogleFonts.acme(),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black,
              Colors.green.shade900,
              Colors.black,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.2),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.green.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.tournament.tournamentName.toUpperCase(),
                            style: GoogleFonts.acme(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            '${_formatDate(widget.tournament.tournamentDate)} • ${widget.tournament.competitionType}',
                            style: GoogleFonts.acme(
                              fontSize: 12,
                              color: Colors.green.shade300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tournament Info Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.green.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildInfoItem(
                                Icons.group,
                                'Teams',
                                widget.tournament.teams.length.toString(),
                                Colors.orange,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 50,
                              color: Colors.white.withOpacity(0.2),
                            ),
                            Expanded(
                              child: _buildInfoItem(
                                Icons.person,
                                'Players',
                                widget.tournament.players.length.toString(),
                                Colors.cyan,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      
                      // Round Time Input Section
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.blue.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ROUND TIME (SECONDS)',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _roundTimeController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: GoogleFonts.acme(
                                      fontSize: 18,
                                      color: Colors.white,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Enter time in seconds',
                                      hintStyle: GoogleFonts.acme(
                                        color: Colors.white70,
                                      ),
                                      filled: true,
                                      fillColor: Colors.white.withOpacity(0.1),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: Colors.blue.withOpacity(0.5),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: Colors.blue.withOpacity(0.5),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Colors.blue,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.blue),
                                  ),
                                  child: Text(
                                    _formatTime(_roundTimeSeconds),
                                    style: GoogleFonts.acme(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      
                      // Break Time Input Section (applied to every match)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BREAK TIME (SECONDS)',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _breakTimeController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: GoogleFonts.acme(
                                      fontSize: 18,
                                      color: Colors.white,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Enter break time in seconds',
                                      hintStyle: GoogleFonts.acme(
                                        color: Colors.white70,
                                      ),
                                      filled: true,
                                      fillColor: Colors.white.withOpacity(0.1),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: Colors.orange.withOpacity(0.5),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: Colors.orange.withOpacity(0.5),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(
                                          color: Colors.orange,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.orange),
                                  ),
                                  child: Text(
                                    _formatTime(_breakTimeSeconds),
                                    style: GoogleFonts.acme(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Poomsae Selection Section
                      Text(
                        'POOMSAE SELECTION',
                        style: GoogleFonts.acme(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 15),
                      
                      // Poomsae Dropdowns Row
                      Row(
                        children: [
                          // Poomsae 01 Dropdown
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 15),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.green.withOpacity(0.5),
                                  width: 1,
                                ),
                              ),
                              child: DropdownButton<String>(
                                value: _selectedPoomsae01,
                                hint: Text(
                                  'Poomsae 01',
                                  style: GoogleFonts.acme(
                                    fontSize: 14,
                                    color: Colors.white70,
                                  ),
                                ),
                                isExpanded: true,
                                underline: const SizedBox(),
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.green.shade300,
                                ),
                                dropdownColor: Colors.grey.shade900,
                                style: GoogleFonts.acme(
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                                items: poomsaeOptions.map((String poomsae) {
                                  return DropdownMenuItem<String>(
                                    value: poomsae,
                                    child: Text(poomsae),
                                  );
                                }).toList(),
                                onChanged: (String? newValue) {
                                  setState(() {
                                    _selectedPoomsae01 = newValue;
                                  });
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                          
                          // Poomsae 02 Dropdown
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 15),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.green.withOpacity(0.5),
                                  width: 1,
                                ),
                              ),
                              child: DropdownButton<String>(
                                value: _selectedPoomsae02,
                                hint: Text(
                                  'Poomsae 02',
                                  style: GoogleFonts.acme(
                                    fontSize: 14,
                                    color: Colors.white70,
                                  ),
                                ),
                                isExpanded: true,
                                underline: const SizedBox(),
                                icon: Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.green.shade300,
                                ),
                                dropdownColor: Colors.grey.shade900,
                                style: GoogleFonts.acme(
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                                items: poomsaeOptions.map((String poomsae) {
                                  return DropdownMenuItem<String>(
                                    value: poomsae,
                                    child: Text(poomsae),
                                  );
                                }).toList(),
                                onChanged: (String? newValue) {
                                  setState(() {
                                    _selectedPoomsae02 = newValue;
                                  });
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      
                      // Judges Status Section (Collapsible)
                      InkWell(
                        onTap: () {
                          setState(() {
                            _isJudgesStatusExpanded = !_isJudgesStatusExpanded;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.withOpacity(0.5),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isJudgesStatusExpanded
                                    ? Icons.keyboard_arrow_down
                                    : Icons.keyboard_arrow_right,
                                color: Colors.green.shade300,
                                size: 28,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'JUDGES STATUS',
                                style: GoogleFonts.acme(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      
                      // Expandable Content
                      if (_isJudgesStatusExpanded) ...[
                        const SizedBox(height: 15),
                        
                        // Sync Button
                        SizedBox(
                          width: double.infinity,
                          height: 45,
                          child: ElevatedButton.icon(
                            onPressed: _isSyncing ? null : _syncWithDatabase,
                            icon: _isSyncing
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.sync),
                            label: Text(
                              _isSyncing ? 'SYNCING...' : 'SYNC WITH DATABASE',
                              style: GoogleFonts.acme(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),
                        
                        // Judges List
                        (_judges.length == 0)
                            ? Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'No judges found. Loading...',
                                  style: GoogleFonts.acme(
                                    fontSize: 14,
                                    color: Colors.white70,
                                  ),
                                ),
                              )
                            : Column(
                                children: _judges.map((judge) {
                                  return _buildJudgeStatusCard(judge);
                                }).toList(),
                              ),
                      ],
                      
                      const SizedBox(height: 30),
                      
                      // Participants Section
                      Text(
                        'PARTICIPANTS',
                        style: GoogleFonts.acme(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 20),
                      
                      // Players List with Start and Withdraw Buttons
                      ...widget.tournament.players.map((player) {
                        return _buildPlayerCard(context, player);
                      }).toList(),

                      const SizedBox(height: 30),

                      // End Tournament -> show final results / podium
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _endTournament,
                          icon: const Icon(Icons.emoji_events),
                          label: Text(
                            'END TOURNAMENT',
                            style: GoogleFonts.acme(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade700,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Backup option: if something goes wrong during a performance, restart that
  // player's match from the very beginning. Clears the player's saved scores
  // and opens the scoring screen fresh.
  Future<void> _restartPlayer(Player player) async {
    if (_selectedPoomsae01 == null || _selectedPoomsae02 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please select both Poomsae before restarting',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Restart match?',
          style: GoogleFonts.acme(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          "This will clear ${player.name}'s scores and start the performance again from the beginning.",
          style: GoogleFonts.acme(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel', style: GoogleFonts.acme(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Restart', style: GoogleFonts.acme(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    // Reset the player's stored scores so the card flips back to "not started".
    try {
      await FirebaseFirestore.instance
          .collection('tournaments')
          .doc(widget.tournament.id)
          .collection('players')
          .doc(player.id)
          .set({
        'firstRoundScore': 0,
        'secondRoundScore': 0,
        'totalScore': 0,
        'status': 'pending',
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error resetting player: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Open the scoring screen fresh (admin presses Start there to begin).
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ScoringDisplayScreen(
            tournament: widget.tournament,
            roomId: widget.roomId,
            playerId: player.id,
            playerName: player.name,
            teamName: player.teamName,
            coachName: player.coachName,
            poomsae01: _selectedPoomsae01,
            poomsae02: _selectedPoomsae02,
            roundTimeSeconds: _roundTimeSeconds,
            breakTimeSeconds: _breakTimeSeconds,
          ),
        ),
      );
    }
  }

  void _endTournament() {
    // Rank every participant by their total score (highest first).
    final ranked = widget.tournament.players
        .map((player) => PlayerResult(
              name: player.name,
              teamName: player.teamName,
              score: _playerScores[player.id] ?? 0.0,
            ))
        .toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TournamentResultsScreen(
          tournamentId: widget.tournament.id,
          tournamentName: widget.tournament.tournamentName,
          results: ranked,
        ),
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String label, String value, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 30),
        const SizedBox(height: 10),
        Text(
          value,
          style: GoogleFonts.acme(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.acme(
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerCard(BuildContext context, Player player) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.green.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Player Icon
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.green.withOpacity(0.2),
              border: Border.all(
                color: Colors.green,
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.person,
              color: Colors.green,
              size: 30,
            ),
          ),
          const SizedBox(width: 15),
          
          // Player Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: GoogleFonts.acme(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.group,
                      size: 14,
                      color: Colors.orange.shade300,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      player.teamName,
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.orange.shade300,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Icon(
                      Icons.person_outline,
                      size: 14,
                      color: Colors.blue.shade300,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      player.coachName,
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.blue.shade300,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Action Buttons Column or Score Display
          _playerStatuses[player.id] == 'completed'
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // First Round Score
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '1st: ',
                          style: GoogleFonts.acme(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.blue, width: 1),
                          ),
                          child: Text(
                            _playerFirstRoundScores[player.id]?.toStringAsFixed(2) ?? '0.00',
                            style: GoogleFonts.acme(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Second Round Score
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '2nd: ',
                          style: GoogleFonts.acme(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.orange, width: 1),
                          ),
                          child: Text(
                            _playerSecondRoundScores[player.id]?.toStringAsFixed(2) ?? '0.00',
                            style: GoogleFonts.acme(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Final Score
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Final: ',
                          style: GoogleFonts.acme(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green, width: 2),
                          ),
                          child: Text(
                            _playerScores[player.id]?.toStringAsFixed(2) ?? '0.00',
                            style: GoogleFonts.acme(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Restart this performer's match from the beginning (backup)
                    SizedBox(
                      width: 150,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () => _restartPlayer(player),
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(
                          'RESTART',
                          style: GoogleFonts.acme(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    // Start Button
                    SizedBox(
                      width: 140,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          // Check if poomsae are selected
                          if (_selectedPoomsae01 == null || _selectedPoomsae02 == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Please select both Poomsae before starting',
                                  style: GoogleFonts.acme(),
                                ),
                                backgroundColor: Colors.orange,
                              ),
                            );
                            return;
                          }
                          
                          // Navigate to score display screen (signal will be sent from MainInterface when Start button is clicked)
                          if (mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ScoringDisplayScreen(
                                  tournament: widget.tournament,
                                  roomId: widget.roomId,
                                  playerId: player.id,
                                  playerName: player.name,
                                  teamName: player.teamName,
                                  coachName: player.coachName,
                                  poomsae01: _selectedPoomsae01,
                                  poomsae02: _selectedPoomsae02,
                                  roundTimeSeconds: _roundTimeSeconds,
                                  breakTimeSeconds: _breakTimeSeconds,
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'START',
                          style: GoogleFonts.acme(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    
                    // Withdraw Button
                    SizedBox(
                      width: 140,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          // TODO: Implement withdraw functionality
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Withdraw functionality will be implemented',
                                style: GoogleFonts.acme(),
                              ),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'WITHDRAW',
                          style: GoogleFonts.acme(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildJudgeStatusCard(JudgeCredentials judge) {
    // Find device data by email
    String? deviceId;
    Map<String, dynamic>? deviceData;
    String? assignedJudgeId;
    
    for (var entry in _connectedDevices.entries) {
      final dataRaw = entry.value;
      if (dataRaw is Map) {
        final data = Map<String, dynamic>.from(dataRaw);
        if (data['email'] == judge.email) {
          deviceId = data['deviceId']?.toString();
          deviceData = data;
          assignedJudgeId = data['assignedJudgeId']?.toString();
          break;
        }
      }
    }
    
    final status = deviceData?['status']?.toString() ?? 'Offline';
    final isActive = status == 'Active';
    final isOffline = status == 'Offline';
    final hasDeviceId = deviceId?.isNotEmpty ?? false;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive
              ? Colors.green
              : isOffline && hasDeviceId
                  ? Colors.orange
                  : Colors.grey.withOpacity(0.3),
          width: isActive || (isOffline && hasDeviceId) ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Status Indicator
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isActive
                      ? Colors.green
                      : isOffline && hasDeviceId
                          ? Colors.orange
                          : Colors.grey,
                ),
              ),
              const SizedBox(width: 10),
              
              // Judge ID
              Expanded(
                child: Row(
                  children: [
                    Text(
                      assignedJudgeId ?? 'Not Assigned',
                      style: GoogleFonts.acme(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (hasDeviceId) ...[
                      const SizedBox(width: 10),
                      IconButton(
                        onPressed: () => _editJudgeId(deviceId!, assignedJudgeId),
                        icon: const Icon(Icons.edit, size: 18, color: Colors.blue),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Edit Judge ID',
                      ),
                    ],
                  ],
                ),
              ),
              
              // Status Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.green.withOpacity(0.2)
                      : isOffline && hasDeviceId
                          ? Colors.orange.withOpacity(0.2)
                          : Colors.grey.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: GoogleFonts.acme(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isActive
                        ? Colors.green
                        : isOffline && hasDeviceId
                            ? Colors.orange
                            : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          
          // Credentials Section
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Credentials for Re-login:',
                  style: GoogleFonts.acme(
                    fontSize: 11,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Email: ${judge.email}',
                        style: GoogleFonts.acme(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: judge.email));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Email copied!',
                              style: GoogleFonts.acme(),
                            ),
                            backgroundColor: Colors.green,
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16, color: Colors.blue),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Password: ${judge.password}',
                        style: GoogleFonts.acme(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: judge.password));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Password copied!',
                              style: GoogleFonts.acme(),
                            ),
                            backgroundColor: Colors.green,
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16, color: Colors.blue),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Device Info
          if (hasDeviceId) ...[
            const SizedBox(height: 8),
            Text(
              'Device: ${deviceId!.substring(0, deviceId.length > 8 ? 8 : deviceId.length)}...',
              style: GoogleFonts.acme(
                fontSize: 11,
                color: Colors.white70,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
  
  String _formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

