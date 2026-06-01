import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:torch_light/torch_light.dart';
import 'package:vibration/vibration.dart';
import 'package:volume_controller/volume_controller.dart';

class AlarmController extends GetxController {
  static const platform = MethodChannel('com.mrtechbd.mroverride/alarm');

  final AudioPlayer _audioPlayer = AudioPlayer();
  var isAlarmRinging = false.obs;

  @override
  void onInit() {
    super.onInit();
    _listenToNativeSignals();
  }

  void _listenToNativeSignals() {
    platform.setMethodCallHandler((call) async {
      if (call.method == "startAlarm") {
        triggerOverrideAlarm();
      }
    });
  }

  Future<void> triggerOverrideAlarm() async {
    if (isAlarmRinging.value) return;
    isAlarmRinging.value = true;

    try {
      // 1. Double check Volume (Flutter Side)
      VolumeController.instance.showSystemUI = false;
      await VolumeController.instance.setVolume(1.0);

      // 2. Play Audio
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(AssetSource('audio/siren.mp3'));

      // 3. Vibrate continuously
      if (await Vibration.hasVibrator()) {
        Vibration.vibrate(pattern: [500, 1000, 500, 1000], repeat: 1);
      }

      // 4. Strobe Flashlight
      _startStrobeLight();
    } catch (e) {
      Get.log("Error in Trigger: $e");
    }
  }

  void _startStrobeLight() async {
    while (isAlarmRinging.value) {
      try {
        await TorchLight.enableTorch();
        await Future.delayed(const Duration(milliseconds: 200));
        await TorchLight.disableTorch();
        await Future.delayed(const Duration(milliseconds: 200));
      } catch (e) {
        break; // ডিভাইসে ফ্ল্যাশ না থাকলে লুপ ব্রেক করবে
      }
    }
  }

  void stopAlarm() {
    isAlarmRinging.value = false;
    _audioPlayer.stop();
    Vibration.cancel();
    TorchLight.disableTorch();
  }
}
