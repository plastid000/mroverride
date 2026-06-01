package com.mrtechbd.mroverride

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.telephony.SmsMessage
import android.util.Log

class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == "android.provider.Telephony.SMS_RECEIVED") {
            val bundle = intent.extras
            if (bundle != null) {
                val pdus = bundle["pdus"] as Array<*>
                for (pdu in pdus) {
                    val smsMessage = SmsMessage.createFromPdu(pdu as ByteArray)
                    val messageBody = smsMessage.messageBody

                    // Trigger Keyword
                    if (messageBody.contains("#MRTECH_WAKEUP#")) {
                        Log.d("MR_OVERRIDE", "Secret SMS Received!")
                        
                        // Force Volume to Max
                        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, maxVolume, 0)

                        // Send Signal to Flutter
                        val localIntent = Intent("TRIGGER_ALARM_FLUTTER")
                        context.sendBroadcast(localIntent)
                    }
                }
            }
        }
    }
}