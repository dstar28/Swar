import json
import os
from pathlib import Path

from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from starlette.concurrency import run_in_threadpool

from .evaluation import InvalidAudioError, evaluate_recording


ALPHABET_REFERENCE_FILES = {
    "अ": "sounds/vowels/vowel_a.wav",
    "आ": "sounds/vowels/vowel_aa.wav",
    "इ": "sounds/vowels/vowel_i.wav",
    "ई": "sounds/vowels/vowel_ii.wav",
    "उ": "sounds/vowels/vowel_u.wav",
    "ऊ": "sounds/vowels/vowel_uu.wav",
    "ऋ": "sounds/vowels/vowel_r.wav",
    "ए": "sounds/vowels/vowel_e.wav",
    "ऐ": "sounds/vowels/vowel_ai.wav",
    "ओ": "sounds/vowels/vowel_o.wav",
    "औ": "sounds/vowels/vowel_au.wav",
    "अं": "sounds/vowels/anusvara.wav",
    "अः": "sounds/vowels/visarga.wav",
    "घ": "sounds/consonants/gha.wav",
    "ख": "sounds/consonants/kha.wav",
    "छ": "sounds/consonants/chha.wav",
    "ज": "sounds/consonants/ja.wav",
    "झ": "sounds/consonants/jha.wav",
    "ड": "sounds/consonants/da_retroflex.wav",
    "ढ": "sounds/consonants/dha_retroflex.wav",
    "ट": "sounds/consonants/ta_retroflex.wav",
    "त": "sounds/consonants/ta_dental.wav",
    "थ": "sounds/consonants/tha_dental.wav",
    "ध": "sounds/consonants/dha_dental.wav",
    "न": "sounds/consonants/na_dental.wav",
    "ब": "sounds/consonants/ba.wav",
    "म": "sounds/consonants/ma.wav",
    "र": "sounds/consonants/ra.wav",
    "ल": "sounds/consonants/la.wav",
    "व": "sounds/consonants/va.wav",
    "श": "sounds/consonants/sha.wav",
}

MAX_UPLOAD_BYTES = 10 * 1024 * 1024
ALLOWED_EXTENSIONS = {".wav", ".m4a", ".mp4", ".aac", ".webm", ".ogg", ".mp3", ".flac"}
DEFAULT_ASSETS_ROOT = Path(__file__).resolve().parents[1] / "assets"


def _assets_root() -> Path:
    return Path(os.environ.get("SWAR_ASSETS_DIR", str(DEFAULT_ASSETS_ROOT))).expanduser().resolve()


def _resolve_reference(reference_id: str) -> Path:
    return _resolve_references(reference_id)[0]


def _reference_manifest() -> dict[str, list[str]]:
    manifest_path = os.environ.get("SWAR_REFERENCE_MANIFEST")
    if not manifest_path:
        return {}
    try:
        manifest = json.loads(Path(manifest_path).expanduser().read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise HTTPException(
            status_code=500,
            detail=f"Could not read the configured reference manifest: {error}",
        ) from error
    if not isinstance(manifest, dict):
        raise HTTPException(status_code=500, detail="Reference manifest must be a JSON object.")
    return manifest


def _resolve_references(reference_id: str) -> list[Path]:
    relative_path: str
    allowed_roots: list[Path]
    if reference_id.startswith("alphabet:"):
        letter = reference_id.removeprefix("alphabet:")
        relative_path = ALPHABET_REFERENCE_FILES.get(letter, "")
        if not relative_path:
            raise HTTPException(status_code=404, detail="No standalone reference is available for this alphabet.")
        assets_root = _assets_root()
        allowed_roots = [
            (assets_root / "sounds" / "vowels").resolve(),
            (assets_root / "sounds" / "consonants").resolve(),
        ]
    elif reference_id.startswith("word:"):
        relative_path = reference_id.removeprefix("word:")
        if not relative_path.startswith("sounds/words/") or not relative_path.lower().endswith(".wav"):
            raise HTTPException(status_code=404, detail="Unknown word reference.")
        assets_root = _assets_root()
        allowed_roots = [(assets_root / "sounds" / "words").resolve()]
    else:
        raise HTTPException(status_code=404, detail="Unknown reference identifier.")

    manifest = _reference_manifest()
    relative_paths = manifest.get(reference_id, [relative_path])
    if (
        not isinstance(relative_paths, list)
        or not relative_paths
        or any(not isinstance(path, str) for path in relative_paths)
    ):
        raise HTTPException(
            status_code=500,
            detail=f"Reference manifest entry for {reference_id} must be a non-empty list of paths.",
        )

    reference_paths = []
    for path in dict.fromkeys(relative_paths):
        reference_path = (assets_root / path).resolve()
        if (
            reference_path.suffix.lower() != ".wav"
            or not any(root == reference_path.parent or root in reference_path.parents for root in allowed_roots)
            or not reference_path.is_file()
        ):
            raise HTTPException(
                status_code=404,
                detail=f"Reference audio is missing or outside its allowed asset directory: {path}",
            )
        reference_paths.append(reference_path)
    return reference_paths


def _cors_settings() -> tuple[list[str], str | None]:
    configured = os.environ.get("SWAR_CORS_ORIGINS")
    if configured is None:
        local_origin_pattern = (
            r"(?i)^https?://(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?$"
        )
        return [], local_origin_pattern

    origins = [origin.strip() for origin in configured.split(",") if origin.strip()]
    return origins, None


cors_origins, cors_origin_regex = _cors_settings()
app = FastAPI(title="Swar pronunciation evaluation")
app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_origin_regex=cors_origin_regex,
    allow_credentials=False,
    allow_methods=["POST", "GET"],
    allow_headers=["*"],
)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/evaluate")
async def evaluate(
    reference_id: str = Form(...),
    audio: UploadFile = File(...),
) -> dict[str, object]:
    reference_paths = _resolve_references(reference_id)
    suffix = Path(audio.filename or "").suffix.lower()
    if suffix not in ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=415, detail="Unsupported audio format.")

    content_type = (audio.content_type or "").split(";", maxsplit=1)[0].lower()
    allowed_content_types = {
        "application/octet-stream",
        "audio/aac",
        "audio/flac",
        "audio/mp4",
        "audio/mpeg",
        "audio/ogg",
        "audio/wav",
        "audio/webm",
        "audio/x-m4a",
        "audio/x-wav",
    }
    if content_type and content_type not in allowed_content_types:
        raise HTTPException(status_code=415, detail="The uploaded file is not a supported audio type.")

    chunks = []
    total_bytes = 0
    while True:
        chunk = await audio.read(64 * 1024)
        if not chunk:
            break
        total_bytes += len(chunk)
        if total_bytes > MAX_UPLOAD_BYTES:
            raise HTTPException(status_code=413, detail="Recording exceeds the 10 MB upload limit.")
        chunks.append(chunk)

    if total_bytes == 0:
        raise HTTPException(status_code=422, detail="Recording is empty.")

    try:
        result = await run_in_threadpool(
            evaluate_recording,
            reference_paths,
            b"".join(chunks),
            suffix,
        )
    except InvalidAudioError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error
    except ValueError as error:
        raise HTTPException(status_code=500, detail=str(error)) from error

    return {
        "reference_id": reference_id,
        "distance": result.distance,
        "similarity_score": result.similarity_score,
        "score_status": result.score_status,
        "feedback": result.feedback,
        "reference_count": len(reference_paths),
        "reference_distances": list(result.reference_distances),
        "accuracy_validated": False,
        "interpretation": (
            "Acoustic estimate mapped from expert ratings; not validated pronunciation accuracy."
            if result.score_status == "expert_calibrated"
            else "Heuristic acoustic similarity only; not validated pronunciation accuracy."
            if result.score_status == "heuristic"
            else "Uncalibrated acoustic distance; no pronunciation score is available."
        ),
    }
