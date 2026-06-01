import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file_plus/open_file_plus.dart';

class UpdateController extends GetxController {
  final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

  var downloadProgress = 0.0.obs; // ডাউনলোডের শতকরা হার ট্র্যাক করবে
  var isDownloading = false.obs; // ডাউনলোড চলছে কি না

  @override
  void onInit() {
    super.onInit();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    try {
      await _remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(minutes: 1),
          minimumFetchInterval: const Duration(
            seconds: 0,
          ), // টেস্টিংয়ের জন্য ০ সেকেন্ড
        ),
      );

      await _remoteConfig.fetchAndActivate();

      String latestVersion = _remoteConfig.getString('latest_version');
      String downloadUrl = _remoteConfig.getString('apk_url');
      bool forceUpdate = _remoteConfig.getBool('force_update');

      if (latestVersion.isNotEmpty && downloadUrl.isNotEmpty) {
        _compareVersions(latestVersion, downloadUrl, forceUpdate);
      }
    } catch (e) {
      Get.log("Update Check Failed: $e");
    }
  }

  Future<void> _compareVersions(
    String latestVersion,
    String downloadUrl,
    bool forceUpdate,
  ) async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    String currentVersion = packageInfo.version;

    List<int> currentV = currentVersion.split('.').map(int.parse).toList();
    List<int> latestV = latestVersion.split('.').map(int.parse).toList();

    bool isUpdateAvailable = false;
    for (int i = 0; i < currentV.length; i++) {
      if (latestV[i] > currentV[i]) {
        isUpdateAvailable = true;
        break;
      }
    }

    if (isUpdateAvailable) {
      _showUpdateDialog(latestVersion, downloadUrl, forceUpdate);
    }
  }

  void _showUpdateDialog(String version, String url, bool forceUpdate) {
    Get.defaultDialog(
      title: "আপডেট এভেইলএবল!",
      titleStyle: const TextStyle(
        color: Colors.greenAccent,
        fontWeight: FontWeight.bold,
      ),
      backgroundColor: const Color(0xFF1E1E1E),
      barrierDismissible: !forceUpdate,
      content: Obx(() {
        return Column(
          children: [
            const Icon(
              Icons.system_update_rounded,
              size: 50,
              color: Colors.greenAccent,
            ),
            const SizedBox(height: 15),
            if (!isDownloading.value)
              Text(
                "নতুন ভার্সন $version ডাউনলোড করার জন্য প্রস্তুত।",
                style: const TextStyle(color: Colors.white),
              )
            else
              Column(
                children: [
                  Text(
                    "ডাউনলোড হচ্ছে: ${(downloadProgress.value * 100).toStringAsFixed(0)}%",
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: downloadProgress.value,
                    backgroundColor: Colors.grey[800],
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.greenAccent,
                    ),
                  ),
                ],
              ),
          ],
        );
      }),
      confirm: Obx(() {
        return isDownloading.value
            ? const SizedBox.shrink()
            : ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                ),
                onPressed: () => downloadAndInstallApk(url),
                child: const Text(
                  "ডাউনলোড করুন",
                  style: TextStyle(color: Colors.black),
                ),
              );
      }),
      cancel: forceUpdate || isDownloading.value
          ? null
          : TextButton(
              onPressed: () => Get.back(),
              child: const Text(
                "পরে করুন",
                style: TextStyle(color: Colors.grey),
              ),
            ),
    );
  }

  // 🚨 ইন-অ্যাপ ডাউনলোড এবং ইনস্টল ইঞ্জিন 🚨
  Future<void> downloadAndInstallApk(String url) async {
    try {
      isDownloading.value = true;
      downloadProgress.value = 0.0;

      // ১. লোকাল ক্যাশ ডিরেক্টরি পাথ নেওয়া
      Directory? tempDir = await getExternalStorageDirectory();
      String apkPath = "${tempDir!.path}/mr_override_update.apk";

      // ২. Dio দিয়ে ফাইল স্ট্রিম ডাউনলোড করা
      Dio dio = Dio();
      await dio.download(
        url,
        apkPath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            downloadProgress.value = (received / total);
          }
        },
      );

      isDownloading.value = false;
      Get.back(); // ডাউনলোডের ডায়ালগ বন্ধ করা

      // ৩. অ্যান্ড্রয়েড নেтивное প্যাকেজ ইনস্টলার ট্রিগার করা
      await _openApkInstaller(apkPath);
    } catch (e) {
      isDownloading.value = false;
      Get.log("Download/Install Error: $e");
      Get.snackbar(
        "Error",
        "ডাউনলোড ফাইল রাইট বা ইনস্টল করতে সমস্যা হয়েছে।",
        backgroundColor: Colors.redAccent,
      );
    }
  }

  Future<void> _openApkInstaller(String filePath) async {
    File file = File(filePath);
    if (await file.exists()) {
      // open_file_plus প্যাকেজ স্বয়ংক্রিয়ভাবে ওএস-কে বলবে ফাইলটি ইনস্টল করতে
      final result = await OpenFile.open(filePath);
      Get.log("Installer Status: ${result.message}");
    } else {
      Get.snackbar("Error", "APK ফাইলটি খুঁজে পাওয়া যায়নি।");
    }
  }
}
