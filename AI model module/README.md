# MindTwin AI — AI Model Module

*Part of MindTwin AI — **Wearable-Integrated Digital Twin-Based Personalised Mental Healthcare and Wellness Monitoring Platform***

This module represents the **AI-Powered Personalized Mental Wellness Digital Twin and Predictive Analytics** backend, including XLM-RoBERTa emotion analysis and FastAPI inference services.

## Scope & Architecture
- **Emotion Analysis Model (`XLM-RoBERTa`)**: Multilingual transformer-based NLP model fine-tuned for empathetic emotion and stress-signal understanding across English, Tamil, and Tanglish user inputs.
- **FastAPI Backend**: Python REST API serving Digital Twin analytics, mood/stress trend aggregation, and companion dialogue endpoints.
- **Model Inference**: Real-time inference pipeline combining conversational prompts, recent mood logs, and summarized wearable context into non-diagnostic wellness insights and companion responses.
- **Mobile & Cloud Integration**: Integrates with the Flutter mobile client in `../Software module - mobile app/` (which automatically falls back to configured Gemini or offline rule-based guardrails when local/cloud inference servers are unreachable).

## API Contract Integrated by Mobile App
- `GET /health` — Backend health check
- `POST /api/chat` & `POST /api/companion/chat` — Mindy multilingual wellness companion inference
- `GET /api/v1/digital-twin/profile` — Digital Wellness Twin baseline profile
- `GET /api/v1/digital-twin/summary` — Composite resilience & autonomic stability summary
- `GET /api/v1/digital-twin/trends` — Multi-day mood and physiological trends
- `POST /api/v1/digital-twin/update` — Sync new wellness & telemetry state

> Note: Backend server and XLM-RoBERTa training/inference files will be placed in this directory cleanly without mixing mobile UI assets.
