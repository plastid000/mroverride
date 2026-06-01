import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'firebase_options.dart';
import 'controllers/alarm_controller.dart';
import 'controllers/pair_controller.dart';
import 'controllers/update_controller.dart'; // উপরে ইম্পোর্ট করবে

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // GetX Controllers
  Get.put(AlarmController());
  Get.put(PairController());
  Get.put(UpdateController()); // 🚨 নতুন কন্ট্রোলারটা এখানে অ্যাড করো

  runApp(const MrOverrideApp());
}

class MrOverrideApp extends StatelessWidget {
  const MrOverrideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'MR Override',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(
          0xFF0D0D0D,
        ), // MR Tech BD Minimal Dark
        primaryColor: Colors.greenAccent,
        colorScheme: const ColorScheme.dark(
          primary: Colors.greenAccent,
          secondary: Colors.redAccent,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AlarmController alarmController = Get.find<AlarmController>();
  final PairController pairController = Get.find<PairController>();
  final TextEditingController pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.sms,
      Permission.systemAlertWindow,
      Permission.ignoreBatteryOptimizations,
    ].request();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'MR OVERRIDE',
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: [
          // 🚨 Unlink Button 🚨
          Obx(
            () => pairController.isConnected.value
                ? IconButton(
                    icon: const Icon(Icons.link_off, color: Colors.redAccent),
                    onPressed: () =>
                        pairController.remoteDisconnect(), // Pure Unlink Method
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Obx(() {
            if (pairController.isConnected.value) {
              return _buildControlPanel();
            } else {
              return _buildPairingPanel();
            }
          }),
        ),
      ),
    );
  }

  Widget _buildPairingPanel() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.radar, size: 80, color: Colors.grey),
        const SizedBox(height: 20),
        const Text(
          "DEVICE NOT CONNECTED",
          style: TextStyle(color: Colors.grey, letterSpacing: 1.5),
        ),
        const SizedBox(height: 40),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: Colors.greenAccent.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            children: [
              const Text(
                "TARGET MODE",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.greenAccent,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                pairController.myPin.value.isEmpty
                    ? "------"
                    : pairController.myPin.value,
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 5,
                ),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => pairController.generateMyPin(),
                child: const Text("GENERATE RECEIVER PIN"),
              ),
            ],
          ),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Text(
            "OR",
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
          ),
        ),

        TextField(
          controller: pinController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 10,
            fontWeight: FontWeight.bold,
          ),
          decoration: InputDecoration(
            hintText: "ENTER PIN",
            counterText: "",
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 15),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
            ),
            onPressed: () => pairController.connectToDevice(pinController.text),
            child: const Text(
              "CONNECT TO DEVICE",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControlPanel() {
    // Dynamic text for connected device ID
    String displayPin = pairController.connectedTarget.value.isNotEmpty
        ? pairController.connectedTarget.value
        : pairController.myPin.value;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "CONNECTED PIN: $displayPin",
          style: const TextStyle(
            color: Colors.greenAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 50),
        Icon(
          alarmController.isAlarmRinging.value
              ? Icons.warning_rounded
              : Icons.radar_rounded,
          size: 120,
          color: alarmController.isAlarmRinging.value
              ? Colors.redAccent
              : Colors.greenAccent,
        ),
        const SizedBox(height: 40),

        SizedBox(
          width: double.infinity,
          height: 60,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: alarmController.isAlarmRinging.value
                  ? Colors.redAccent
                  : Colors.greenAccent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            onPressed: () {
              if (alarmController.isAlarmRinging.value) {
                alarmController.stopAlarm();
                pairController.sendRemoteCommand("STOP");
              } else {
                pairController.sendRemoteCommand("FIRE");
                Get.snackbar(
                  "Signal Sent",
                  "Triggering alarm on target device...",
                  snackPosition: SnackPosition.BOTTOM,
                );
              }
            },
            child: Text(
              alarmController.isAlarmRinging.value
                  ? 'STOP ALARM'
                  : 'TRIGGER TARGET DEVICE',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
