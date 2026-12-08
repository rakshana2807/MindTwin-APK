# MindTwin AI — Multilingual AI Wellness Assistant and Intelligent Monitoring Application

**MindTwin AI (Multilingual AI Wellness Assistant and Intelligent Monitoring Application)** is an adaptive Digital Twin mental wellness platform combining wearable physiological telemetry, multilingual AI emotion analysis, and a Flutter mobile application.

## Repository Structure

```text
MindTwin-APK/
├── Hardware module/               # ESP32 wearable band sensors (MAX30102, GSR, MPU6050, temperature) & BLE protocol
├── Software module - mobile app/  # MindTwin AI V02 Flutter mobile & web application
└── AI model module/               # XLM-RoBERTa emotion analysis model, FastAPI backend, and inference services
```

## Modules

### 1. [Hardware module](./Hardware%20module/README.md)
ESP32 wearable hardware documentation and sensor integration specs (MAX30102 PPG, GSR/EDA, MPU6050 motion, skin temperature, and BLE GATT telemetry streaming).

### 2. [Software module - mobile app](./Software%20module%20-%20mobile%20app/README.md)
Complete MindTwin AI V02 Flutter application (`com.mindtwin.ai.mindtwin_ai`), including:
- Firebase Authentication, Firestore sync, Private Video Check-in Storage, and Web/Android configuration
- Home Dashboard, Mood Tracking, Mindy AI Companion, Digital Twin & 3D Digital Garden, 14 Interactive & Guided Practices, Vitals BLE Scanner, Insights & Reports, and Profile settings

### 3. [AI model module](./AI%20model%20module/README.md)
AI backend architecture covering XLM-RoBERTa multilingual emotion analysis, FastAPI inference endpoints, Digital Twin modeling, and mobile integration contracts.

## Quick Start (Mobile App)

```bash
cd "Software module - mobile app"
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

## Excluded Credentials & Generated Artifacts
Sensitive configuration files and local build caches are strictly excluded via `.gitignore`:
- `google-services.json`, `GoogleService-Info.plist`, and Firebase service-account JSONs
- `.env` files, API secrets, `key.properties`, `.jks`, and `.keystore` signing keys
- `build/`, `.dart_tool/`, `.gradle/`, and compiled `.apk` / `.aab` artifacts
