import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import '../models/tournament.dart';
import '../models/judge_credentials.dart';
import '../services/room_service.dart';
import '../auth/auth_service.dart';
import 'tournament_execution_screen.dart';

class RoomSetupScreen extends StatefulWidget {
  final Tournament tournament;

  const RoomSetupScreen({
    super.key,
    required this.tournament,
  });

  @override
  State<RoomSetupScreen> createState() => _RoomSetupScreenState();
}

class _RoomSetupScreenState extends State<RoomSetupScreen> {
  final RoomService _roomService = RoomService();
  final AuthService _authService = AuthService();
  final TextEditingController _judgeCountController = TextEditingController(text: '5');
  
  List<JudgeCredentials> _judges = [];
  String? _roomId;
  bool _isGenerating = false;
  bool _isCreatingRoom = false;
  Map<String, dynamic> _connectedDevices = {};
  Map<String, String?> _judgeIdAssignments = {}; // deviceId -> assignedJudgeId
  DateTime? _credentialsCreatedAt;

  StreamSubscription? _devicesSubscription;

  @override
  void initState() {
    super.initState();
    _judgeCountController.addListener(() {
      // Validate input
      final value = int.tryParse(_judgeCountController.text);
      if (value != null && (value < 1 || value > 20)) {
        _judgeCountController.text = value < 1 ? '1' : '20';
      }
    });
    _checkExistingRoom();
  }

  Future<void> _checkExistingRoom() async {
    try {
      final existingRoomId = await _roomService.getExistingRoomId(widget.tournament.id);
      if (existingRoomId != null) {
        final roomData = await _roomService.getExistingRoomData(existingRoomId);
        if (roomData != null) {
          setState(() {
            _roomId = existingRoomId;
            final firestoreData = roomData['firestore'] as Map<String, dynamic>;
            if (firestoreData['judges'] != null) {
              _judges = (firestoreData['judges'] as List)
                  .map((j) => JudgeCredentials.fromMap(j as Map<String, dynamic>))
                  .toList();
              // Update totalJudges in Realtime Database if not already set
              _roomService.updateTotalJudgesCount(existingRoomId, _judges.length);
            }
            if (firestoreData['credentialsCreatedAt'] != null) {
              _credentialsCreatedAt = DateTime.parse(firestoreData['credentialsCreatedAt']);
            }
          });
          _listenToConnectedDevices();
          
          // Clean up any invalid judge nodes (like "Judge 01" without credentials)
          _roomService.cleanupInvalidJudgeNodes(existingRoomId);
          
          // Sync credentials from Firestore to Realtime Database to ensure they match
          _roomService.syncCredentialsToRealtimeDatabase(existingRoomId);
          
          // Check if credentials need to be refreshed (after 24 hours)
          if (_roomService.shouldRefreshCredentials(_credentialsCreatedAt)) {
            _autoRefreshCredentials();
          }
        }
      }
    } catch (e) {
      print('Error checking existing room: $e');
    }
  }
  
  Future<void> _autoRefreshCredentials() async {
    if (_roomId == null || _judges.isEmpty) return;
    
    // Show a message that credentials are being refreshed
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Credentials expired. Refreshing automatically...',
          style: GoogleFonts.acme(),
        ),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 3),
      ),
    );
    
    await _refreshCredentials();
  }
  
  Future<void> _syncCredentials() async {
    if (_roomId == null) return;
    
    setState(() => _isGenerating = true);
    
    try {
      await _roomService.syncCredentialsToRealtimeDatabase(_roomId!);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Credentials synced successfully!',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error syncing credentials: $e',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isGenerating = false);
    }
  }

  @override
  void dispose() {
    _devicesSubscription?.cancel();
    _judgeCountController.dispose();
    super.dispose();
  }

  void _generateCredentials() {
    final count = int.tryParse(_judgeCountController.text) ?? 5;
    if (count < 1 || count > 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please enter a number between 1 and 20',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isGenerating = true;
    });

    // Generate credentials
    final credentials = _roomService.generateJudgeCredentials(count);
    
    setState(() {
      _judges = credentials;
      _credentialsCreatedAt = DateTime.now();
      _judgeIdAssignments.clear(); // Clear previous assignments
      _isGenerating = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Generated $count judge credentials',
          style: GoogleFonts.acme(),
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _refreshCredentials() async {
    if (_roomId == null) return;
    
    setState(() => _isGenerating = true);
    
    try {
      final count = _judges.length;
      final newCredentials = _roomService.generateJudgeCredentials(count);
      
      await _roomService.refreshRoomCredentials(_roomId!, newCredentials);
      
      // Verify sync after refresh
      await _roomService.syncCredentialsToRealtimeDatabase(_roomId!);
      
      setState(() {
        _judges = newCredentials;
        _credentialsCreatedAt = DateTime.now();
        _judgeIdAssignments.clear(); // Clear previous assignments
        _isGenerating = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Credentials refreshed successfully',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() => _isGenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error refreshing credentials: $e',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _createRoom() async {
    if (_judges.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please generate judge credentials first',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isCreatingRoom = true);

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not logged in');
      }

      final roomId = await _roomService.createRoom(
        tournamentId: widget.tournament.id,
        tournamentName: widget.tournament.tournamentName,
        judges: _judges,
        createdBy: user.uid,
      );

      setState(() {
        _roomId = roomId;
        _isCreatingRoom = false;
      });

      // Listen to connected devices
      _listenToConnectedDevices();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Room created successfully!',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() => _isCreatingRoom = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error creating room: $e',
            style: GoogleFonts.acme(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _listenToConnectedDevices() {
    if (_roomId == null) return;

    _devicesSubscription?.cancel();
    _devicesSubscription = _roomService.getConnectedDevicesStream(_roomId!).listen((devices) {
      if (mounted) {
        setState(() {
          // Convert LinkedMap to Map<String, dynamic>
          _connectedDevices = devices.map((key, value) {
            if (value is Map) {
              return MapEntry(key.toString(), Map<String, dynamic>.from(value));
            }
            return MapEntry(key.toString(), value);
          });
          
          // Load assigned judge IDs from database
          _loadAssignedJudgeIds();
        });
      }
    });
  }
  
  void _loadAssignedJudgeIds() {
    // Load assigned judge IDs from judge nodes in Realtime Database
    // The connected devices stream returns judge nodes, each with deviceId and assignedJudgeId
    for (var entry in _connectedDevices.entries) {
      final judgeData = entry.value;
      if (judgeData is Map) {
        final judgeDataMap = Map<String, dynamic>.from(judgeData);
        final deviceId = judgeDataMap['deviceId']?.toString();
        final assignedJudgeId = judgeDataMap['assignedJudgeId']?.toString();
        
        // Only load if deviceId exists (device is connected) and assignedJudgeId is set
        if (deviceId != null && deviceId.isNotEmpty && 
            assignedJudgeId != null && assignedJudgeId.isNotEmpty) {
          _judgeIdAssignments[deviceId] = assignedJudgeId;
        }
      }
    }
  }


  bool get _allJudgesActive {
    if (_judges.isEmpty || _roomId == null) return false;
    
    // Get all devices with Active status
    final activeDevices = <String>[];
    for (var entry in _connectedDevices.entries) {
      final deviceDataRaw = entry.value;
      if (deviceDataRaw is Map) {
        final deviceData = Map<String, dynamic>.from(deviceDataRaw);
        if (deviceData['status'] == 'Active' && deviceData['deviceId'] != null) {
          activeDevices.add(deviceData['deviceId'].toString());
        }
      }
    }
    
    // Must have all judges connected (all devices must be Active)
    if (activeDevices.length != _judges.length) return false;
    
    // Check if all active devices have assigned judge IDs
    for (var deviceId in activeDevices) {
      if (!_judgeIdAssignments.containsKey(deviceId) || 
          _judgeIdAssignments[deviceId] == null || 
          _judgeIdAssignments[deviceId]!.isEmpty) {
        return false;
      }
    }
    
    // Check that all judge IDs are assigned (allow reassignment/swapping)
    // Get all assigned judge IDs (including duplicates during reassignment)
    final assignedIds = _judgeIdAssignments.values
        .where((id) => id != null && id.isNotEmpty)
        .cast<String>()
        .toList();
    
    // Must have exactly the right number of assignments
    if (assignedIds.length != activeDevices.length) return false;
    
    // Check that all required judge IDs are present (Judge 01, Judge 02, etc.)
    final requiredJudgeIds = List.generate(
      _judges.length,
      (index) => 'Judge ${(index + 1).toString().padLeft(2, '0')}',
    );
    
    final assignedSet = assignedIds.toSet();
    // All required judge IDs must be assigned
    if (!requiredJudgeIds.every((id) => assignedSet.contains(id))) {
      return false;
    }
    
    return true;
  }
  
  int _getActiveDevicesCount() {
    int count = 0;
    for (var entry in _connectedDevices.entries) {
      final deviceDataRaw = entry.value;
      if (deviceDataRaw is Map) {
        final deviceData = Map<String, dynamic>.from(deviceDataRaw);
        if (deviceData['status'] == 'Active' && deviceData['deviceId'] != null) {
          count++;
        }
      }
    }
    return count;
  }
  
  int _getAssignedJudgeIdsCount() {
    return _judgeIdAssignments.values
        .where((id) => id != null && id.isNotEmpty)
        .length;
  }

  Future<void> _assignJudgeId(String deviceId, String? judgeId) async {
    if (_roomId == null) return;
    
    // If reassigning, remove the judge ID from the previous device (if any)
    if (judgeId != null) {
      // Find if this judge ID was previously assigned to another device
      final previousDeviceId = _judgeIdAssignments.entries
          .where((entry) => entry.key != deviceId && entry.value == judgeId)
          .map((entry) => entry.key)
          .firstOrNull;
      
      if (previousDeviceId != null) {
        // Remove assignment from previous device
        setState(() {
          _judgeIdAssignments[previousDeviceId] = null;
        });
        
        // Clear assignment in database for previous device
        try {
          await _roomService.clearJudgeIdAssignment(
            roomId: _roomId!,
            deviceId: previousDeviceId,
          );
        } catch (e) {
          print('Error clearing previous assignment: $e');
        }
      }
    }
    
    // Update assignment for current device
    setState(() {
      _judgeIdAssignments[deviceId] = judgeId;
    });
    
    if (judgeId != null) {
      try {
        await _roomService.assignJudgeId(
          roomId: _roomId!,
          deviceId: deviceId,
          assignedJudgeIdLabel: judgeId,
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error assigning judge ID: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else {
      // Clear assignment if null is selected
      try {
        await _roomService.clearJudgeIdAssignment(
          roomId: _roomId!,
          deviceId: deviceId,
        );
      } catch (e) {
        print('Error clearing assignment: $e');
      }
    }
  }

  void _startTournament() {
    if (_roomId == null) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => TournamentExecutionScreen(
          tournament: widget.tournament,
          roomId: _roomId!,
        ),
      ),
    );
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
              Colors.purple.shade900,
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
                  color: Colors.purple.withOpacity(0.2),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.purple.withOpacity(0.5),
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
                            'ROOM SETUP',
                            style: GoogleFonts.acme(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            widget.tournament.tournamentName,
                            style: GoogleFonts.acme(
                              fontSize: 12,
                              color: Colors.purple.shade300,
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
                      // Generate Credentials Section
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.purple.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GENERATE JUDGE CREDENTIALS',
                              style: GoogleFonts.acme(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 15),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _judgeCountController,
                                    keyboardType: TextInputType.number,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: InputDecoration(
                                      labelText: 'Number of Judges',
                                      labelStyle: TextStyle(color: Colors.white70),
                                      filled: true,
                                      fillColor: Colors.white.withOpacity(0.1),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(color: Colors.purple, width: 2),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton.icon(
                                  onPressed: _isGenerating ? null : _generateCredentials,
                                  icon: _isGenerating
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        )
                                      : const Icon(Icons.refresh),
                                  label: Text(
                                    _isGenerating ? 'GENERATING...' : 'GENERATE',
                                    style: GoogleFonts.acme(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      
                      // Judges List
                      if (_judges.isNotEmpty) ...[
                        Text(
                          'JUDGE CREDENTIALS',
                          style: GoogleFonts.acme(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 15),
                        ..._judges.map((judge) => _buildJudgeCard(judge)),
                        const SizedBox(height: 20),
                        
                        // Create Room Button
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isCreatingRoom || _roomId != null
                                ? null
                                : _createRoom,
                            icon: _isCreatingRoom
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.meeting_room),
                            label: Text(
                              _isCreatingRoom
                                  ? 'CREATING ROOM...'
                                  : _roomId != null
                                      ? 'ROOM CREATED'
                                      : 'CREATE ROOM',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _roomId != null ? Colors.green : Colors.purple,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      
                      // Connected Devices Section
                      if (_roomId != null) ...[
                        Text(
                          'CONNECTED DEVICES',
                          style: GoogleFonts.acme(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 15),
                        ..._judges.map((judge) => _buildDeviceCard(judge)),
                        const SizedBox(height: 20),
                        
                        // Sync Credentials Button (to ensure Firestore and Realtime DB match)
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isGenerating ? null : _syncCredentials,
                            icon: _isGenerating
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
                              'SYNC CREDENTIALS TO DATABASE',
                              style: GoogleFonts.acme(
                                fontSize: 16,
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
                        
                        // Refresh Credentials Button (if needed)
                        if (_credentialsCreatedAt != null && 
                            _roomService.shouldRefreshCredentials(_credentialsCreatedAt)) ...[
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: _isGenerating ? null : _refreshCredentials,
                              icon: _isGenerating
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : const Icon(Icons.refresh),
                              label: Text(
                                'REFRESH CREDENTIALS (Expired)',
                                style: GoogleFonts.acme(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        
                        // Continue Button
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton.icon(
                            onPressed: _allJudgesActive ? _startTournament : null,
                            icon: const Icon(Icons.play_circle_filled, size: 28),
                            label: Text(
                              _allJudgesActive
                                  ? 'CONTINUE'
                                  : 'WAITING (${_getActiveDevicesCount()}/${_judges.length} connected, ${_getAssignedJudgeIdsCount()}/${_judges.length} assigned)',
                              style: GoogleFonts.acme(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _allJudgesActive ? Colors.green : Colors.grey.shade700,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: _allJudgesActive ? 5 : 0,
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildJudgeCard(JudgeCredentials judge) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.purple.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person, color: Colors.purple.shade300, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email: ${judge.email}',
                      style: GoogleFonts.acme(
                        fontSize: 13,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Password: ${judge.password}',
                      style: GoogleFonts.acme(
                        fontSize: 12,
                        color: Colors.purple.shade300,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  // Copy credentials
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Credentials copied!',
                        style: GoogleFonts.acme(),
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                icon: const Icon(Icons.copy, color: Colors.white, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceCard(JudgeCredentials judge) {
    // Find device by judge email in connected devices
    String? deviceId;
    Map<String, dynamic>? deviceData;
    
    for (var entry in _connectedDevices.entries) {
      final dataRaw = entry.value;
      if (dataRaw is Map) {
        final data = Map<String, dynamic>.from(dataRaw);
        if (data['email'] == judge.email) {
          deviceId = data['deviceId']?.toString();
          deviceData = data;
          break;
        }
      }
    }
    
    final status = deviceData?['status']?.toString() ?? 'Offline';
    final isActive = status == 'Active';
    final isOffline = status == 'Offline';
    final hasDeviceId = deviceId != null && deviceId.isNotEmpty;
    // Get assigned judge ID from database first, then from local state
    final assignedJudgeIdFromDb = deviceData?['assignedJudgeId']?.toString();
    final assignedJudgeId = assignedJudgeIdFromDb ?? (hasDeviceId ? _judgeIdAssignments[deviceId] : null);
    
    // Update local state if database has a value
    if (hasDeviceId && assignedJudgeIdFromDb != null && assignedJudgeIdFromDb.isNotEmpty) {
      _judgeIdAssignments[deviceId] = assignedJudgeIdFromDb;
    }
    
    // Generate judge ID options based on total judges created
    // Show ALL judge IDs - they are replaceable/reassignable
    final totalJudges = _judges.length;
    final judgeIdOptions = List.generate(
      totalJudges,
      (index) => 'Judge ${(index + 1).toString().padLeft(2, '0')}',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isActive
            ? Colors.green.withOpacity(0.2)
            : isOffline && hasDeviceId
                ? Colors.orange.withOpacity(0.2)
                : Colors.white.withOpacity(0.1),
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isActive
                      ? Colors.green.withOpacity(0.3)
                      : isOffline && hasDeviceId
                          ? Colors.orange.withOpacity(0.3)
                          : Colors.grey.withOpacity(0.3),
                ),
                child: Icon(
                  isActive
                      ? Icons.check_circle
                      : isOffline && hasDeviceId
                          ? Icons.phone_android
                          : Icons.radio_button_unchecked,
                  color: isActive
                      ? Colors.green
                      : isOffline && hasDeviceId
                          ? Colors.orange
                          : Colors.grey,
                  size: 24,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      judge.email,
                      style: GoogleFonts.acme(
                        fontSize: 14,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isActive
                          ? 'Status: Active - Device: ${deviceId?.substring(0, 8) ?? "Unknown"}...'
                          : isOffline && hasDeviceId
                              ? 'Status: Offline - Device Connected'
                              : 'Waiting for device to connect...',
                      style: GoogleFonts.acme(
                        fontSize: 12,
                        color: isActive
                            ? Colors.green.shade300
                            : isOffline && hasDeviceId
                                ? Colors.orange.shade300
                                : Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          // Judge ID Assignment Dropdown (only for active devices)
          if (isActive && hasDeviceId) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'Assign Judge ID: ',
                  style: GoogleFonts.acme(
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
                Expanded(
                  child: DropdownButton<String>(
                    value: assignedJudgeId,
                    isExpanded: true,
                    dropdownColor: Colors.grey.shade900,
                    style: GoogleFonts.acme(
                      fontSize: 12,
                      color: Colors.white,
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Select Judge ID'),
                      ),
                      // Show all judge IDs - they are replaceable
                      ...judgeIdOptions.map((id) => DropdownMenuItem<String>(
                        value: id,
                        child: Row(
                          children: [
                            Text(id),
                            // Show indicator if assigned to another device
                            if (id != assignedJudgeId && 
                                _judgeIdAssignments.values.contains(id))
                              Padding(
                                padding: const EdgeInsets.only(left: 8.0),
                                child: Text(
                                  '(Currently: ${_judgeIdAssignments.entries.firstWhere((e) => e.value == id).key.substring(0, 8)}...)',
                                  style: GoogleFonts.acme(
                                    fontSize: 10,
                                    color: Colors.orange.shade300,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )),
                    ],
                    onChanged: (value) => _assignJudgeId(deviceId!, value),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

}

