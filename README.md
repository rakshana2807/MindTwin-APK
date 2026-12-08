# MindTwin AI 🧠🌿
### Adaptive Digital Twin-Based Personalized Mental Healthcare Platform
**Submodule 3: Multilingual AI Wellness Assistant and Intelligent Monitoring Application**  
*B.Tech Major Project • Phase II Hackathon & Production Deployment Guide*

---

## 🌟 Executive Overview
**MindTwin AI** is a next-generation personal mental healthcare platform integrating continuous non-invasive physiological telemetry with an adaptive Digital Wellness Twin model and an empathetic multilingual AI assistant named **Mindy**.

The application bridges the gap between physiological stress markers (autonomic arousal, heart rate, electrodermal activity) and cognitive-emotional self-awareness without diagnosing or prescribing medications.

---

## 🏗️ Architecture & Technology Stack

```
                          ┌─────────────────────────────────────┐
                          │         Flutter UI (M3)             │
                          │  Home • Mindy • Twin • Insights • Me │
                          └──────────────────┬──────────────────┘
                                             │
                                             ▼
                          ┌─────────────────────────────────────┐
                          │      Riverpod State Management      │
                          │  Auth • Mood • BLE • Twin • Mindy   │
                          └──────────────────┬──────────────────┘
                                             │
                                             ▼
                          ┌─────────────────────────────────────┐
                          │         Repositories Layer          │
                          │  AuthRepo • MoodRepo • WearableRepo │
                          └──────────────────┬──────────────────┘
                                             │
         ┌───────────────────┬───────────────┴───────────────┬───────────────────┐
         ▼                   ▼                               ▼                   ▼
┌─────────────────┐ ┌─────────────────┐             ┌─────────────────┐ ┌─────────────────┐
│ Firebase Auth & │ │  ESP32 BLE Band │             │ FastAPI Backend │ │ Gemini AI Engine│
│ Cloud Firestore │ │ (flutter_blue+) │             │ (Digital Twin)  │ │ (Mindy Chatbot) │
│  Local Cache    │ │ MAX30102 • GSR  │             │ /profile,/trends│ │ English/Tamil   │
└─────────────────┘ └─────────────────┘             └─────────────────┘ └─────────────────┘
```

- **Frontend Framework**: Flutter (Dart 3, Material Design 3, Responsive Android)
- **State Management**: Riverpod (`flutter_riverpod`)
- **Routing**: `go_router` with `StatefulShellRoute`
- **Charts**: `fl_chart`
- **Voice STT & TTS**: `speech_to_text`, `flutter_tts`
- **Wearable Communication**: `flutter_blue_plus`, `permission_handler`
- **Cloud Backend**: Firebase Authentication & Cloud Firestore (with `firestore.rules`)
- **Digital Twin REST API**: FastAPI backend integration
- **AI Wellness Engine**: Google Gemini API via secure proxy / configurable key with offline contextual dialogue fallback

---

## 🎨 Design System
- **Primary Color**: Soft Lavender (`#8B7CF6`)
- **Secondary Color**: Pastel Purple (`#C4B5FD`)
- **Background**: Soft Gray-White (`#F8F7FC`)
- **Card Background**: Clean White (`#FFFFFF`) with 20px border radius
- **Text Primary**: Dark Navy (`#24243A`)
- **Accent Mint**: Soft Mint (`#B8EBD0`)
- **Warning & Highlights**: Warm Amber / Coral
- **Theme Modes**: Full Light & Dark Theme Support

---

## 📱 Application Modules & Screens

### 1. Authentication & Onboarding
- **Animated Splash Screen**: Lavender pulse animation and automated session-based routing.
- **Welcome Screen**: Clean presentation with instant demo bypass for hackathon evaluations.
- **Registration**: Name, email, password, age, and preferred language.
- **Login & Forgot Password**: Secure credential validation with session persistence.

### 2. Personalized Wellness Dashboard (Home)
- **Time-Aware Greeting**: "Good morning / afternoon / evening, [User Name]".
- **Mood Check-in Quick Card**: 1-tap emoji selection (Happy, Calm, Neutral, Stressed, Sad, Anxious).
- **Vitals & Biometrics Overview**: Real-time Heart Rate, Estimated SpO2, Steps/Activity, Recent Mood, and Timestamp.
- **MindTwin Status Card**: Resilience score and synchronization health.
- **Mindy AI Card**: One-tap access to empathetic voice or text conversations.
- **Wearable Device Card**: Connection state, battery indicator, and last packet timestamp.
- **Daily Wellness Tip & Recent Activity Feed**.

### 3. Mood Check-in & History Module
- **Intensity Slider**: 1 to 10 scale (Mild to Intense).
- **Emotion Tags**: Selectable tags (*Peaceful, Energetic, Overwhelmed, Grateful, Tired, Restless, Focused*).
- **Reflective Notes**: Optional journal entries saved to Cloud Firestore schema.
- **Mood History Screen**: Filter by Today, Weekly, and Monthly with trend line chart and swipe-to-delete.

### 4. Mindy AI Multilingual Wellness Assistant
- **Supported Languages**: English, Tamil (`தமிழ்`), and Tanglish (Tamil in English script).
- **Voice Assistant**: Speech-to-Text microphone recording and Text-to-Speech audio reading.
- **Quick Suggested Prompts**:
  - *"I am feeling stressed."*
  - *"Help me relax."*
  - *"How was my wellness this week?"*
  - *"Give me a breathing exercise."*
  - *"I want to talk."*
- **Ethical Guardrails & Crisis Protocol**:
  - Never diagnoses mental health disorders.
  - Never prescribes medication.
  - Transparently identifies as an AI wellness companion.
  - Immediately detects crisis signals and presents verified 24/7 helplines (*Tele-MANAS: 14416 / 1800-891-4416, Vandrevala Foundation: +91 9999 666 555, Emergency: 112*).

### 5. My Digital Wellness Twin
- **Circular Wellness Visualization**: Custom animated Flutter `CustomPainter` rendering multi-layered rings:
  - *Resilience Index* (Outer Ring)
  - *Autonomic Stability* (Middle Ring from EDA & HR rhythm)
  - *Recovery State* (Inner Ring)
- **FastAPI Endpoints**:
  - `GET /api/v1/digital-twin/profile`
  - `GET /api/v1/digital-twin/summary`
  - `GET /api/v1/digital-twin/trends`
  - `POST /api/v1/digital-twin/update`
- **Algorithmic Transparency**: Non-diagnostic personal baseline calibration indicator.

### 6. ESP32 Wearable Band Integration (BLE)
- **Integrated Hardware Sensors**:
  - **MAX30102**: Heart Rate (bpm) and Estimated SpO2 (%).
  - **GSR Sensor**: Electrodermal Activity (EDA in $\mu\text{S}$).
  - **MPU6050**: Accelerometer & Gyroscope for motion detection and step tracking.
  - **Skin Temperature**: Thermal variations in $^\circ\text{C}$.
- **Bluetooth Low Energy (BLE)**:
  - Live scanning, discovery, and notification subscription.
  - Auto-reconnection handling.
  - **Configurable BLE Protocol**: Service UUID, Characteristic UUID, and Name Filter customizable directly in app settings.
- **Packet Format**:
  - JSON payload: `{"hr": 74.0, "spo2": 98.2, "eda": 3.4, "act": "Resting", "temp": 34.5, "bat": 86}`
  - CSV payload: `74.0, 98.2, 3.4, Resting, 34.5, 86`

### 7. Insights & Reports
- **Timeframe Filtering**: Daily, Weekly, and Monthly views.
- **High-Resolution Charts (`fl_chart`)**:
  - Resting Heart Rate rhythm line chart.
  - Activity movement breakdown bar chart.
- **Personalized Recommendations**: Algorithmic sleep hygiene, hydration, and relaxation tips.
- **PDF Report Export Simulation**: Instant export for personal logs or healthcare consultations.

### 8. Profile, Security & Demo Mode
- In-app profile editing (Name, Age, Language).
- Notification preferences toggle.
- Dark theme toggle.
- **Hackathon Demo Mode**: High-visibility banner and toggle ensuring smooth evaluation with simulated telemetry when physical ESP32 or external FastAPI servers are offline.
- Firebase session sign-out and complete account deletion workflow.

---

## 🔒 Firestore Database Schema & Security Rules

The application uses an isolated per-user hierarchical document model (`firestore.rules`):

```
users/{uid}
  ├── mood_entries/{entryId}
  ├── sensor_readings/{readingId}
  ├── chat_sessions/{sessionId}
  │     └── messages/{messageId}
  ├── wellness_reports/{reportId}
  └── device_connections/{deviceId}
```

Security is strictly enforced: `request.auth.uid == userId` ensures users can only read, write, or delete their own telemetry and wellness logs.

---

## 🚀 Getting Started & Execution

### Prerequisites
- Flutter SDK 3.x (Dart 3.x)
- Android Studio / Android SDK (for physical device or emulator testing)

### Installation
1. Clone or navigate to the repository directory:
   ```bash
   cd "c:\Users\Admin\OneDrive\Desktop\hacksprint - mobile app"
   ```
2. Install dependencies:
   ```bash
   flutter pub get
   ```
3. Run static code analysis:
   ```bash
   flutter analyze
   ```
4. Run automated test suite:
   ```bash
   flutter test
   ```
5. Run the application:
   ```bash
   flutter run
   ```

---

## 🧪 Hackathon Demo Quick Access
- **Instant Demo Account**:
  - Email: `alex.wellness@mindtwin.ai`
  - Password: `wellness123`
- Or simply tap **"Instant Demo Access"** on the Welcome screen!
- Built-in **"MindTwin ESP32 Band (Demo)"** appears in the BLE scanner for instant telemetry demonstration without requiring physical hardware.
