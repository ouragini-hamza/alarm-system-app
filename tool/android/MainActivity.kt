package com.ouragini.alarm_system_app

import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sendSms" -> {
                        val number = call.argument<String>("number")
                        val message = call.argument<String>("message")
                        val subscriptionId = call.argument<Int>("subscriptionId") ?: -1
                        if (number.isNullOrBlank() || message.isNullOrBlank()) {
                            result.error("invalid_arguments", "Numéro ou message manquant.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val manager = if (subscriptionId >= 0) {
                                SmsManager.getSmsManagerForSubscriptionId(subscriptionId)
                            } else {
                                getSystemService(SmsManager::class.java)
                            }
                            manager.sendTextMessage(number, null, message, null, null)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("sms_send_failed", e.message, null)
                        }
                    }
                    "getSubscriptions" -> {
                        try {
                            val manager = getSystemService(TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
                            val sims = manager.activeSubscriptionInfoList.orEmpty().map {
                                mapOf(
                                    "id" to it.subscriptionId,
                                    "slot" to it.simSlotIndex,
                                    "name" to (it.displayName?.toString() ?: "SIM"),
                                    "carrier" to (it.carrierName?.toString() ?: "Opérateur")
                                )
                            }
                            result.success(sims)
                        } catch (e: Exception) {
                            result.error("sim_list_failed", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_EVENTS)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    smsEventSink = events
                }
                override fun onCancel(arguments: Any?) {
                    smsEventSink = null
                }
            })
    }

    companion object {
        const val SMS_CHANNEL = "com.ouragini.alarm_system_app/sms"
        const val SMS_EVENTS = "com.ouragini.alarm_system_app/sms_events"
        @Volatile var smsEventSink: EventChannel.EventSink? = null

        fun emitIncomingSms(number: String, message: String, timestamp: Long) {
            smsEventSink?.success(mapOf("number" to number, "message" to message, "timestamp" to timestamp))
        }
    }
}
