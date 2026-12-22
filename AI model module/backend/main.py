import os
import time
from collections import defaultdict, deque
from typing import Any, Deque, Dict, List, Optional

import httpx
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException, Request
from pydantic import BaseModel, Field

load_dotenv()

GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3-flash-preview").strip()
GEMINI_FALLBACK_MODELS = [
    m.strip()
    for m in os.getenv(
        "GEMINI_FALLBACK_MODELS",
        "gemini-3-flash-preview,gemini-3.1-flash-lite-preview",
    ).split(",")
    if m.strip()
]
FIREBASE_PROJECT_ID = os.getenv("FIREBASE_PROJECT_ID", "mindtwin-ai-3df38").strip()
RATE_LIMIT_REQUESTS = int(os.getenv("RATE_LIMIT_REQUESTS", "20"))
RATE_LIMIT_WINDOW_SECONDS = int(os.getenv("RATE_LIMIT_WINDOW_SECONDS", "60"))
ALLOW_UNAUTHENTICATED_DEV = (
    os.getenv("ALLOW_UNAUTHENTICATED_DEV", "false").lower() == "true"
)

_firebase_initialized = False
try:
    import firebase_admin
    from firebase_admin import auth as firebase_auth

    if not firebase_admin._apps:
        firebase_admin.initialize_app(options={"projectId": FIREBASE_PROJECT_ID})
    _firebase_initialized = True
except Exception:
    _firebase_initialized = False

# Sliding-window per-user rate limiter (keyed by verified Firebase UID)
_rate_limit_buckets: Dict[str, Deque[float]] = defaultdict(deque)


class ChatTurn(BaseModel):
    role: str = Field(..., pattern="^(user|assistant|model)$")
    content: str = Field(..., min_length=1, max_length=2000)


class CompanionChatRequest(BaseModel):
    messages: List[ChatTurn] = Field(..., min_length=1, max_length=20)
    user_name: str = Field(default="Friend", max_length=80)
    age_mode: str = Field(default="adult", max_length=20)
    language: str = Field(default="en", max_length=20)
    language_label: Optional[str] = Field(default=None, max_length=40)
    recent_mood: Optional[str] = Field(default=None, max_length=40)
    recent_stress: Optional[float] = Field(default=None, ge=0, le=10)
    activities_count: Optional[int] = Field(default=None, ge=0)
    recent_activity: Optional[str] = Field(default=None, max_length=80)
    wellbeing_score: Optional[float] = Field(default=None, ge=0, le=100)
    garden_xp: Optional[int] = Field(default=None, ge=0)
    dominant_mood_7d: Optional[str] = Field(default=None, max_length=40)
    average_stress_7d: Optional[float] = Field(default=None, ge=0, le=10)
    checkins_7d: Optional[int] = Field(default=None, ge=0)
    consistency_days_7d: Optional[int] = Field(default=None, ge=0)
    analysis_observation: Optional[str] = Field(default=None, max_length=500)
    consented_reflections: Optional[Any] = None


app = FastAPI(title="MindTwin AI Wellness Backend", version="1.0.0")


def verify_firebase_user(
    request: Request,
    authorization: Optional[str] = Header(default=None),
) -> str:
    """Verifies Firebase ID token from Authorization: Bearer <token> header."""
    if not authorization or not authorization.startswith("Bearer "):
        if ALLOW_UNAUTHENTICATED_DEV:
            return f"dev:{request.client.host if request.client else 'local'}"
        raise HTTPException(
            status_code=401,
            detail="Missing Firebase Authentication Bearer token.",
        )

    token = authorization.split(" ", 1)[1].strip()
    if not token:
        raise HTTPException(status_code=401, detail="Empty Bearer token.")

    if not _firebase_initialized:
        if ALLOW_UNAUTHENTICATED_DEV:
            return "dev:uninitialized-admin"
        raise HTTPException(
            status_code=503,
            detail="Firebase token verification is not configured on this server.",
        )

    try:
        decoded = firebase_auth.verify_id_token(token)
        uid = decoded.get("uid")
        if not uid:
            raise HTTPException(status_code=401, detail="Invalid Firebase token.")
        return str(uid)
    except HTTPException:
        raise
    except Exception:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired Firebase Authentication token.",
        )


def enforce_rate_limit(uid: str = Depends(verify_firebase_user)) -> str:
    """Applies sliding-window per-user request rate limiting."""
    now = time.monotonic()
    bucket = _rate_limit_buckets[uid]
    while bucket and (now - bucket[0]) > RATE_LIMIT_WINDOW_SECONDS:
        bucket.popleft()
    if len(bucket) >= RATE_LIMIT_REQUESTS:
        raise HTTPException(
            status_code=429,
            detail="Rate limit exceeded. Please wait a moment before sending another message.",
        )
    bucket.append(now)
    return uid


def _language_instruction(lang_code: str, label: Optional[str]) -> str:
    code = (lang_code or "en").lower()
    if code == "ta" or (label and "tamil" in label.lower()):
        return (
            "Respond naturally in Tamil using Tamil Unicode script (தமிழ்). "
            "Do NOT translate or switch to English unless the user explicitly asks."
        )
    if code == "tanglish" or (label and "tanglish" in label.lower()):
        return (
            "Respond naturally in conversational Tanglish "
            "(Tamil words written in English letters, warm and supportive)."
        )
    return "Respond naturally in warm, empathetic English."


def _build_system_instruction(payload: CompanionChatRequest) -> str:
    lang_rule = _language_instruction(payload.language, payload.language_label)
    context_parts: List[str] = []
    if payload.recent_mood:
        context_parts.append(f"Recent Mood: {payload.recent_mood}")
    if payload.recent_stress is not None:
        context_parts.append(f"Recent Stress: {payload.recent_stress}/10")
    if payload.wellbeing_score is not None:
        context_parts.append(f"Digital Twin Wellbeing: {payload.wellbeing_score}/100")
    if payload.dominant_mood_7d:
        context_parts.append(f"7-Day Dominant Mood: {payload.dominant_mood_7d}")
    if payload.average_stress_7d is not None:
        context_parts.append(f"7-Day Avg Stress: {payload.average_stress_7d}/10")
    if payload.analysis_observation:
        context_parts.append(f"Wellness Note: {payload.analysis_observation}")
    context_str = " | ".join(context_parts)

    return (
        "You are Mindy, an empathetic, non-diagnostic AI mental wellness companion "
        "in the MindTwin AI platform. Offer supportive reflections, grounding "
        "strategies, and gentle encouragement without making medical diagnoses.\n"
        f"User Name: {payload.user_name.strip() or 'Friend'}\n"
        f"Language Rule: {lang_rule} Preserve language across follow-ups.\n"
        + (f"Wellness Context: {context_str}\n" if context_str else "")
    )


@app.get("/health")
def health() -> Dict[str, Any]:
    return {
        "status": "healthy",
        "backend": "active",
        "ai_model": GEMINI_MODEL,
        "gemini_configured": bool(GEMINI_API_KEY),
        "auth_required": not ALLOW_UNAUTHENTICATED_DEV,
        "fallback_enabled": True,
    }


async def _call_gemini(payload: CompanionChatRequest) -> Dict[str, str]:
    if not GEMINI_API_KEY:
        raise HTTPException(
            status_code=503,
            detail="Server Gemini API key is not configured.",
        )

    contents = [
        {
            "role": "user" if m.role == "user" else "model",
            "parts": [{"text": m.content.strip()}],
        }
        for m in payload.messages[-10:]
    ]
    body = {
        "systemInstruction": {
            "parts": [{"text": _build_system_instruction(payload)}]
        },
        "contents": contents,
        "generationConfig": {"temperature": 0.7, "maxOutputTokens": 2048},
    }

    models_to_try = GEMINI_FALLBACK_MODELS or [GEMINI_MODEL]
    last_status = 502
    async with httpx.AsyncClient(timeout=22.0) as client:
        for model in models_to_try:
            url = (
                f"https://generativelanguage.googleapis.com/v1beta/models/"
                f"{model}:generateContent?key={GEMINI_API_KEY}"
            )
            try:
                resp = await client.post(url, json=body)
                last_status = resp.status_code
                if resp.status_code == 200:
                    data = resp.json()
                    parts = (
                        data.get("candidates", [{}])[0]
                        .get("content", {})
                        .get("parts", [])
                    )
                    text = "".join(
                        str(p.get("text", "")) for p in parts if isinstance(p, dict)
                    ).strip()
                    if text:
                        return {"reply": text, "model": model}
                elif resp.status_code in (401, 403):
                    raise HTTPException(
                        status_code=502,
                        detail="Upstream Gemini authentication failed.",
                    )
                elif resp.status_code == 429:
                    raise HTTPException(
                        status_code=429,
                        detail="Upstream Gemini quota reached. Please try again shortly.",
                    )
            except HTTPException:
                raise
            except Exception:
                last_status = 502

    raise HTTPException(
        status_code=502 if last_status >= 400 else 503,
        detail="Gemini upstream request failed.",
    )


@app.post("/api/chat")
@app.post("/api/companion/chat")
async def companion_chat(
    payload: CompanionChatRequest,
    _uid: str = Depends(enforce_rate_limit),
) -> Dict[str, Any]:
    result = await _call_gemini(payload)
    return {
        "reply": result["reply"],
        "provider": "gemini",
        "model": result["model"],
        "crisis_support": False,
    }
