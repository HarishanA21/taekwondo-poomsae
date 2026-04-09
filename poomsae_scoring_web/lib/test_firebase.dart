import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  print('🔥 Starting Firebase Test...');
  
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyALUM1evgvDzbzkSUjqbarhtso_rsP_veE",
      authDomain: "poomsaescoringjpura.firebaseapp.com",
      projectId: "poomsaescoringjpura",
      storageBucket: "poomsaescoringjpura.firebasestorage.app",
      messagingSenderId: "683431072124",
      appId: "1:683431072124:web:64141efef4ec7d939894f9",
      measurementId: "G-G6M2Y62R1B",
      databaseURL: "https://poomsaescoringjpura-default-rtdb.firebaseio.com"
    ),
  );
  
  print('✅ Firebase initialized successfully');
  
  runApp(FirebaseTestApp());
}

class FirebaseTestApp extends StatelessWidget {
  const FirebaseTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Firebase Test',
      home: FirebaseTestScreen(),
    );
  }
}

class FirebaseTestScreen extends StatefulWidget {
  const FirebaseTestScreen({super.key});

  @override
  _FirebaseTestScreenState createState() => _FirebaseTestScreenState();
}

class _FirebaseTestScreenState extends State<FirebaseTestScreen> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  String testResult = 'Connecting to Firebase...';
  Map<String, dynamic> retrievedData = {};
  bool isConnected = false;
  
  @override
  void initState() {
    super.initState();
    _testFirebaseConnection();
  }

  void _testFirebaseConnection() async {
    print('🔍 Testing Firebase Realtime Database connection...');
    
    try {
      // Test 1: Check connection to root
      print('\n📡 Test 1: Checking database root...');
      final rootSnapshot = await _database.get();
      print('Root exists: ${rootSnapshot.exists}');
      print('Root value: ${rootSnapshot.value}');
      
      if (rootSnapshot.exists) {
        setState(() {
          testResult = '✅ Connected to Firebase!\n\nRoot data found:\n${rootSnapshot.value}';
          isConnected = true;
        });
      } else {
        setState(() {
          testResult = '⚠️ Connected but database is empty!\n\nPlease add data to Firebase Console.';
          isConnected = true;
        });
      }
      
      // Test 2: Check judges path
      print('\n📡 Test 2: Checking judges path...');
      final judgesSnapshot = await _database.child('judges').get();
      print('Judges exists: ${judgesSnapshot.exists}');
      print('Judges value: ${judgesSnapshot.value}');
      
      if (judgesSnapshot.exists) {
        setState(() {
          retrievedData['judges'] = judgesSnapshot.value;
        });
      }
      
      // Test 3: Check poomsae1_left
      print('\n📡 Test 3: Checking poomsae1_left...');
      final poomsae1Snapshot = await _database.child('judges/poomsae1_left').get();
      print('Poomsae1 Left exists: ${poomsae1Snapshot.exists}');
      print('Poomsae1 Left value: ${poomsae1Snapshot.value}');
      
      if (poomsae1Snapshot.exists) {
        setState(() {
          retrievedData['poomsae1_left'] = poomsae1Snapshot.value;
        });
      }
      
      // Test 4: Check poomsae2_right
      print('\n📡 Test 4: Checking poomsae2_right...');
      final poomsae2Snapshot = await _database.child('judges/poomsae2_right').get();
      print('Poomsae2 Right exists: ${poomsae2Snapshot.exists}');
      print('Poomsae2 Right value: ${poomsae2Snapshot.value}');
      
      if (poomsae2Snapshot.exists) {
        setState(() {
          retrievedData['poomsae2_right'] = poomsae2Snapshot.value;
        });
      }
      
      // Test 5: Set up real-time listener
      print('\n📡 Test 5: Setting up real-time listener...');
      _database.child('judges/poomsae1_left').onValue.listen((event) {
        print('🔔 Real-time update received!');
        print('Data: ${event.snapshot.value}');
        
        if (event.snapshot.exists) {
          setState(() {
            testResult = '✅ Real-time updates working!\n\nLatest data:\n${event.snapshot.value}';
            retrievedData['latest_update'] = event.snapshot.value;
          });
        }
      }, onError: (error) {
        print('❌ Error in listener: $error');
        setState(() {
          testResult = '❌ Error: $error';
        });
      });
      
      print('\n✅ All tests completed! Check the app UI.');
      
    } catch (e) {
      print('❌ Error testing Firebase: $e');
      setState(() {
        testResult = '❌ Error connecting to Firebase:\n\n$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade900,
      appBar: AppBar(
        title: const Text('Firebase Realtime Database Test'),
        backgroundColor: Colors.blue.shade700,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Connection Status
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: isConnected ? Colors.green.shade700 : Colors.orange.shade700,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    isConnected ? Icons.check_circle : Icons.pending,
                    color: Colors.white,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isConnected ? 'Connected to Firebase' : 'Connecting...',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            // Test Result
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Test Result:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    testResult,
                    style: const TextStyle(fontSize: 14, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            // Retrieved Data
            if (retrievedData.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Retrieved Data:',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green.shade900),
                    ),
                    const SizedBox(height: 10),
                    ...retrievedData.entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${entry.key}:',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(
                              '${entry.value}',
                              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            
            const SizedBox(height: 20),
            
            // Instructions
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.yellow.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📝 Next Steps:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 10),
                  Text('1. Check the console messages above (and in browser console - F12)'),
                  Text('2. If "No data exists", add data to Firebase Console'),
                  Text('3. Import firebase_structure.json to Firebase'),
                  Text('4. Try changing values in Firebase Console to test real-time updates'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

