import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'alarm_controller.dart';

class PairController extends GetxController {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  var myPin = "".obs;
  var connectedTarget = "".obs;
  var isConnected = false.obs;

  late String myDeviceId; // 🚨 ডিভাইসের নিজস্ব পরিচয়

  @override
  void onInit() {
    super.onInit();
    _initializeDeviceId();
    _checkSavedConnection();
  }

  // অ্যাপ রান হওয়ার সময় একবার ইউনিক আইডি জেনারেট করে লোকালি সেভ করে নেবে
  Future<void> _initializeDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedId = prefs.getString('my_device_id');
    if (savedId == null) {
      myDeviceId = "DEV_${Random().nextInt(9999999)}";
      await prefs.setString('my_device_id', myDeviceId);
    } else {
      myDeviceId = savedId;
    }
  }

  Future<void> _checkSavedConnection() async {
    final prefs = await SharedPreferences.getInstance();
    String? target = prefs.getString('connected_target');
    if (target != null && target.isNotEmpty) {
      connectedTarget.value = target;
      isConnected.value = true;
      startListeningToCommands(target);
    }
  }

  void generateMyPin() {
    myPin.value = (Random().nextInt(900000) + 100000).toString();

    _db.child("paired_devices/${myPin.value}").set({
      "status": "pending",
      "command": "IDLE",
      "timestamp": ServerValue.timestamp,
    });

    startListeningToCommands(myPin.value);
  }

  Future<void> connectToDevice(String targetPin) async {
    if (targetPin.length != 6) {
      Get.snackbar("Error", "Invalid PIN format");
      return;
    }

    try {
      await _db.child("paired_devices/$targetPin").update({
        "status": "connected",
        "controller_id": "MR_TECH_ADMIN",
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('connected_target', targetPin);

      connectedTarget.value = targetPin;
      isConnected.value = true;

      startListeningToCommands(targetPin);

      Get.snackbar("Success", "Connected to Target Device!");
    } catch (e) {
      Get.log("Connection Error: $e");
    }
  }

  // 🚨 ইউনিভার্সাল লিসেনার: Echo-Cancellation লজিকসহ
  void startListeningToCommands(String pinToCheck) {
    _db.child("paired_devices/$pinToCheck").onValue.listen((event) {
      if (event.snapshot.exists) {
        var data = event.snapshot.value as Map;

        if (data['status'] == 'unlinked') {
          _clearLocalConnection();
          Get.snackbar(
            "Unlinked!",
            "The paired device has disconnected.",
            backgroundColor: Colors.redAccent,
            colorText: Colors.white,
          );
          return;
        }

        if (data['status'] == 'connected' && !isConnected.value) {
          isConnected.value = true;
        }

        String senderId = data['sender'] ?? "";

        // 🚨 লজিক: যদি কমান্ড FIRE হয় এবং আমি নিজে সেন্ডার না হই, তবেই আমি বাজবো!
        if (data['command'] == 'FIRE' && senderId != myDeviceId) {
          Get.find<AlarmController>().triggerOverrideAlarm();
          _db.child("paired_devices/$pinToCheck").update({
            "command": "IDLE",
            "sender": "",
          });
        } else if (data['command'] == 'STOP' && senderId != myDeviceId) {
          Get.find<AlarmController>().stopAlarm();
          _db.child("paired_devices/$pinToCheck").update({
            "command": "IDLE",
            "sender": "",
          });
        }
      }
    });
  }

  Future<void> remoteDisconnect() async {
    String activePin = connectedTarget.value.isNotEmpty
        ? connectedTarget.value
        : myPin.value;

    if (activePin.isNotEmpty) {
      await _db.child("paired_devices/$activePin").update({
        "status": "unlinked",
      });
      await _db.child("paired_devices/$activePin").remove();
    }

    await _clearLocalConnection();
  }

  Future<void> _clearLocalConnection() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(
      'connected_target',
    ); // শুধু কানেকশন ডিলিট হবে, ডিভাইস আইডি না
    isConnected.value = false;
    connectedTarget.value = "";
    myPin.value = "";
    Get.find<AlarmController>().stopAlarm();
  }

  // 🚨 COMMAND SENDER: টার্গেট ডিভাইসে সিগন্যাল পাঠানো (সাথে নিজের আইডিও পাঠানো)
  void sendRemoteCommand(String commandType) {
    String activePin = connectedTarget.value.isNotEmpty
        ? connectedTarget.value
        : myPin.value;
    if (activePin.isNotEmpty) {
      _db.child("paired_devices/$activePin").update({
        "command": commandType,
        "sender": myDeviceId, // আমি কমান্ড পাঠিয়েছি, এটা ট্যাগ করে দেওয়া হলো
        "command_time": ServerValue.timestamp,
      });
    }
  }
}
