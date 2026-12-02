package com.fynx.app

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity) is required by local_auth's
// Android biometric prompt (see local_auth_android's README) — the app-lock
// feature would crash on invoking the biometric dialog otherwise.
class MainActivity : FlutterFragmentActivity()
