# MindTwin AI - Wearable-Integrated Digital Twin-Based Personalised Mental Healthcare and Wellness Monitoring Platform

## Problem Statement

Mental health concerns such as prolonged stress, burnout, emotional fatigue, and anxiety often build gradually before individuals notice recurring behavioral or emotional patterns. Many people, especially students and young adults, rely on brief, episodic clinical check-ins or retrospective self-reflection that fail to capture everyday mood fluctuations between appointments. At the same time, wearable-only health monitors become ineffective whenever users do not own dedicated sensor hardware or choose not to wear a device continuously, while single-language wellness tools often miss culturally relatable support for regional speakers. People need a stigma-free, daily usable, hardware-independent mental wellness companion that tracks wellbeing trends consistently and seamlessly integrates optional wearable telemetry when available.

## Description

**MindTwin AI** (*Wearable-Integrated Digital Twin-Based Personalised Mental Healthcare and Wellness Monitoring Platform*) is a personalised mental healthcare and wellness monitoring platform organized into three focused repository modules: **Software module - mobile app**, **AI model module**, and **Hardware module**.

Most of the platform's experience lives in the cross-platform mobile application inside `Software module - mobile app/`, which is designed to operate independently as a complete standalone software application. Every core feature—including the Personalised Digital Twin, **Mindy** multilingual AI wellness assistant, daily mood and stress tracking, advanced wellness insights, interactive cognitive games and guided activities, reflective journaling, video check-ins, and the 3D Digital Garden—works without an ESP32 wearable or any external hardware. Wearable sensors in `Hardware module/` are strictly optional and provide supplementary physiological and activity monitoring over Bluetooth Low Energy (BLE) when paired, so the software never depends on hardware availability.

At the core of the app is the **Personalised Digital Twin**, an adaptive user-centered representation that models mood history, consistency, resilience balance, recovery state, emotional trends, and optional autonomic telemetry patterns over time to surface tailored wellness summaries and predictive trend insights where implemented. Paired with **Mindy**—a multilingual AI wellness assistant communicating in English, Tamil, and Tanglish with safety-first crisis helpline guardrails—MindTwin AI guides users toward mindful self-awareness rather than clinical diagnosis or medication advice.

MindTwin AI also features an interactive **3D Digital Garden** that visually reflects the user's wellbeing journey alongside customizable plants, weather themes, and garden decorations. When recorded wellbeing patterns indicate a difficult or low period, flowers in the garden gradually lose their bloom, droop, and appear wilted; as recorded wellbeing improves, flowers gradually recover and bloom again. These garden changes offer a gentle, supportive visual representation of personal progress over time rather than a medical diagnosis or definitive measurement of mental health.

## Key Features

- **Personalised Digital Twin**: Longitudinal wellbeing profile tracking resilience, recovery balance, check-in consistency, emotional trends, and optional physiological telemetry.
- **Multilingual AI Wellness Assistant (Mindy)**: Empathetic conversational text and voice support across English, Tamil, and Tanglish with crisis signal detection and 24/7 helpline resources.
- **Daily Mood and Stress Check-ins**: Fast check-ins supporting mood selection, intensity ratings, emotion tags, reflective notes, and chronological history views.
- **Advanced Wellness Insights**: Daily, weekly, and monthly mood distribution, stress progression charts, activity breakdowns, personalized tips, and exportable wellness summaries.
- **Interactive 3D Digital Garden**: Editable 3D sanctuary whose plants droop/wilt during low wellbeing periods and gradually recover and bloom again as wellbeing improves.
- **Interactive Activities and Cognitive Games**: Fourteen curated wellness experiences spanning eleven interactive games, combined Focus & Meditation, Reflective Journaling, and Constructive Reframing.
- **Consented Video Check-ins**: Private self-reflection video check-ins with explicit consent, local offline queueing, and user-isolated Firebase Cloud Storage when configured.
- **Optional Wearable Integration**: Non-mandatory ESP32 BLE telemetry streaming for heart rate, estimated SpO2, electrodermal activity, skin temperature, and activity state, plus a built-in demo stream.

## Technologies Used

- **Core Mobile Application (Software Module)**: Flutter, Dart, Material Design 3, Riverpod (`flutter_riverpod`), GoRouter (`go_router`), `fl_chart`, `webview_flutter` (Three.js 3D rendering for Digital Twin and Digital Garden), `speech_to_text`, `flutter_tts`, `flutter_secure_storage`, `shared_preferences`.
- **Cloud Services & Storage**: Firebase Authentication, Cloud Firestore (per-user security rules), Firebase Cloud Storage (private video check-in storage where configured).
- **AI & Backend Services (AI Model Module)**: Python, FastAPI REST backend, Google Gemini API integration, and XLM-RoBERTa multilingual emotion analysis model integration.
- **Optional Wearable Hardware (Hardware Module)**: ESP32 microcontroller and Bluetooth Low Energy (`flutter_blue_plus`) with MAX30102, GSR, MPU6050, and skin temperature sensor protocol support.

## Tools Used

- **Android Studio**: Android development, SDK tooling, and emulator testing.
- **Visual Studio Code**: Source code editing across Dart, Flutter, and backend specs.
- **Antigravity**: AI-assisted coding, testing, and debugging.
- **Git and GitHub**: Version control and repository hosting.
- **Figma**: UI/UX design and screen layout planning.
- **Google Colab**: AI model experimentation and XLM-RoBERTa training.
- **Firebase Console**: Authentication, Firestore security rules, and Storage configuration.

## Team Members

| Name            | Roll Number  | Role                                                                          |
| --------------- | ------------ | ----------------------------------------------------------------------------- |
| Hema Varshini K | 7376252IT180 | Team Leader; Wearable-Based Physiological and Activity Monitoring System      |
| Reshma S        | 7376252EE174 | Wearable-Based Physiological and Activity Monitoring System                   |
| Pramooth K C    | 7376252AD271 | AI-Powered Personalized Mental Wellness Digital Twin and Predictive Analytics |
| Pooja P         | 7376252AD266 | AI-Powered Personalized Mental Wellness Digital Twin and Predictive Analytics |
| Rakshana R      | 7376252IT295 | Multilingual AI Wellness Assistant and Intelligent Monitoring Application     |
| Dharshini R     | 7376252CS160 | Multilingual AI Wellness Assistant and Intelligent Monitoring Application     |

## How to Run

To be added
