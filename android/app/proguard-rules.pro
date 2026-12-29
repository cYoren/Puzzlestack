# R8 rules for Puzzlestack release builds.
#
# The Flutter Gradle plugin adds proguard-android-optimize.txt and its own
# flutter_proguard_rules.pro; this file adds the app-specific keeps.

# Flutter embedding and plugin entry points. GeneratedPluginRegistrant refers
# to these directly, but keeping the package protects reflective engine lookups
# and keeps every plugin callable through its method channel.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Google Play Billing (in_app_purchase_android). BillingClient constructs
# listeners and response objects across the IPC boundary; R8 cannot see those
# references when it shrinks the billing library.
-keep class com.android.billingclient.** { *; }
-keep class com.android.vending.billing.** { *; }

# This app does not use Flutter deferred components. These Flutter engine
# references are unreachable at runtime, so let R8 ignore and strip them
# instead of bundling deprecated Play Core libraries.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task
