# Architecture (proposed)
SwiftUI views -> session coordinator -> audio capture (AVAudioEngine) -> speech recognition adapter -> translation adapter -> rolling transcript. Use Apple's Speech and Translation frameworks where supported; evaluate a consent-based backend for unsupported languages and streaming quality. Never embed API secrets in the app. Track partial/final segments separately to avoid duplicate translations. Label machine translation and preserve original text where available; do not present uncertain religious translations as authoritative.

Prayer engine: date, location, time zone, calculation method and Asr convention -> daily schedule -> shared App Group -> WidgetKit timeline and local notifications. Qibla engine: great-circle bearing -> CoreLocation true heading -> relative direction, with calibration warnings. Current prototype implements only the mathematical bearing and manual input.

Testing: speech latency, noisy mosque acoustics, Arabic dialects, religious terminology, DST, high latitudes, permission denial, offline behavior, VoiceOver and widget timelines. No production service is configured.
