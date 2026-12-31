/// سكينة on the Android home screen.
///
/// A widget cannot run the app: the launcher draws it from a small layout and
/// the app is not open. So the app prepares what the widget shows — the times
/// for the coming weeks, the Hijri date and آية اليوم — and hands it over as one
/// JSON record. The native side stores that record and draws from it; when the
/// app is never opened again, the widget still has the days it needs.
///
/// Everything here is computed from the same settings and the same on-device
/// prayer calculation the app itself uses, so the widget and the app cannot
/// disagree about a time. Nothing leaves the phone, and nothing here runs when
/// the app is closed.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';
import 'package:sakina_prayer_wiring/prayer_wiring.dart';

part 'src/daily_ayah.dart';
part 'src/payload.dart';
part 'src/sync.dart';
