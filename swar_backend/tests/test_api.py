import json
import re

from fastapi.testclient import TestClient
from fastapi import HTTPException

from swar_backend.main import (
    ALPHABET_REFERENCE_FILES,
    MAX_UPLOAD_BYTES,
    _cors_settings,
    _resolve_reference,
    _resolve_references,
    app,
    cors_origins,
    cors_origin_regex,
)


client = TestClient(app)


def test_default_cors_allows_local_flutter_web_ports(monkeypatch) -> None:
    monkeypatch.delenv("SWAR_CORS_ORIGINS", raising=False)
    origins, origin_regex = _cors_settings()

    assert origins == []
    assert origin_regex is not None
    assert re.fullmatch(origin_regex, "http://localhost:56893")
    assert re.fullmatch(origin_regex, "http://127.0.0.1:5000")
    assert re.fullmatch(origin_regex, "http://[::1]:8080")
    assert not re.fullmatch(origin_regex, "https://example.com")


def test_explicit_cors_origins_disable_localhost_regex(monkeypatch) -> None:
    monkeypatch.setenv(
        "SWAR_CORS_ORIGINS",
        "https://swar.example, https://admin.swar.example",
    )
    origins, origin_regex = _cors_settings()

    assert origins == ["https://swar.example", "https://admin.swar.example"]
    assert origin_regex is None


def test_flutter_web_preflight_matches_configured_cors() -> None:
    origin = "http://localhost:56893"
    response = client.options(
        "/evaluate",
        headers={
            "Origin": origin,
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "content-type",
        },
    )
    allowed = origin in cors_origins or (
        cors_origin_regex is not None
        and re.fullmatch(cors_origin_regex, origin) is not None
    )

    if allowed:
        assert response.status_code == 200
        assert response.headers["access-control-allow-origin"] == origin
    else:
        assert response.status_code == 400
        assert "access-control-allow-origin" not in response.headers


def test_available_alphabet_references_are_real_files() -> None:
    for letter in ALPHABET_REFERENCE_FILES:
        assert _resolve_reference(f"alphabet:{letter}").is_file()
    for letter in ("ख", "त", "ट"):
        assert _resolve_reference(f"alphabet:{letter}").is_file()
    assert set(ALPHABET_REFERENCE_FILES).issuperset({"ख", "त", "ट"})


def test_missing_standalone_references_are_not_substituted() -> None:
    for letter in ("क", "ग"):
        try:
            _resolve_reference(f"alphabet:{letter}")
        except HTTPException as error:
            assert error.status_code == 404
        else:
            raise AssertionError(f"Unexpected standalone reference for {letter}")


def test_word_reference_must_stay_inside_word_audio_assets() -> None:
    word_id = "word:sounds/words/vyanjan/02_kha_01_khaga.wav"
    assert _resolve_reference(word_id).is_file()

    try:
        _resolve_reference("word:sounds/words/../../consonants/kha.wav")
    except HTTPException as error:
        assert error.status_code == 404
    else:
        raise AssertionError("A path outside the word audio directory was accepted")


def test_reference_manifest_resolves_multiple_recordings(tmp_path, monkeypatch) -> None:
    assets_root = tmp_path / "assets"
    reference_directory = assets_root / "sounds" / "consonants"
    reference_directory.mkdir(parents=True)
    original_reference = _resolve_reference("alphabet:ख")
    (reference_directory / "kha.wav").write_bytes(original_reference.read_bytes())
    (reference_directory / "kha_speaker_b.wav").write_bytes(original_reference.read_bytes())
    manifest_path = tmp_path / "references.json"
    manifest_path.write_text(
        json.dumps(
            {
                "alphabet:ख": [
                    "sounds/consonants/kha.wav",
                    "sounds/consonants/kha_speaker_b.wav",
                ]
            }
        ),
        encoding="utf-8",
    )
    monkeypatch.setenv("SWAR_ASSETS_DIR", str(assets_root))
    monkeypatch.setenv("SWAR_REFERENCE_MANIFEST", str(manifest_path))

    references = _resolve_references("alphabet:ख")

    assert len(references) == 2
    assert all(path.is_file() for path in references)


def test_reference_manifest_rejects_paths_outside_asset_category(tmp_path, monkeypatch) -> None:
    assets_root = tmp_path / "assets"
    sounds = assets_root / "sounds"
    (sounds / "consonants").mkdir(parents=True)
    (sounds / "words").mkdir(parents=True)
    (sounds / "words" / "other.wav").write_bytes(b"not used by this test")
    manifest_path = tmp_path / "references.json"
    manifest_path.write_text(
        json.dumps({"alphabet:ख": ["sounds/words/other.wav"]}),
        encoding="utf-8",
    )
    monkeypatch.setenv("SWAR_ASSETS_DIR", str(assets_root))
    monkeypatch.setenv("SWAR_REFERENCE_MANIFEST", str(manifest_path))

    try:
        _resolve_references("alphabet:ख")
    except HTTPException as error:
        assert error.status_code == 404
    else:
        raise AssertionError("A reference outside the alphabet audio directories was accepted")


def test_empty_upload_is_rejected() -> None:
    response = client.post(
        "/evaluate",
        data={"reference_id": "alphabet:ख"},
        files={"audio": ("attempt.wav", b"", "audio/wav")},
    )
    assert response.status_code == 422
    assert response.json()["detail"] == "Recording is empty."


def test_unsupported_upload_extension_is_rejected() -> None:
    response = client.post(
        "/evaluate",
        data={"reference_id": "alphabet:ख"},
        files={"audio": ("attempt.exe", b"not audio", "application/octet-stream")},
    )
    assert response.status_code == 415


def test_oversized_upload_is_rejected() -> None:
    response = client.post(
        "/evaluate",
        data={"reference_id": "alphabet:ख"},
        files={
            "audio": (
                "attempt.wav",
                b"x" * (MAX_UPLOAD_BYTES + 1),
                "audio/wav",
            )
        },
    )
    assert response.status_code == 413


def test_corrupt_audio_is_rejected() -> None:
    response = client.post(
        "/evaluate",
        data={"reference_id": "alphabet:ख"},
        files={"audio": ("attempt.wav", b"not a wav file", "audio/wav")},
    )
    assert response.status_code == 422


def test_matching_reference_upload_returns_uncalibrated_acoustic_distance(monkeypatch) -> None:
    monkeypatch.delenv("SWAR_SCORE_CALIBRATION_FILE", raising=False)
    monkeypatch.delenv("SWAR_DTW_DISTANCE_SCALE", raising=False)
    reference = _resolve_reference("alphabet:ख")
    response = client.post(
        "/evaluate",
        data={"reference_id": "alphabet:ख"},
        files={"audio": ("attempt.wav", reference.read_bytes(), "audio/wav")},
    )
    assert response.status_code == 200
    result = response.json()
    assert result["reference_id"] == "alphabet:ख"
    assert result["distance"] == 0
    assert result["similarity_score"] is None
    assert result["score_status"] == "uncalibrated"
    assert result["reference_count"] == 1
    assert result["reference_distances"] == [0]
    assert result["accuracy_validated"] is False
    assert "no pronunciation score is available" in result["interpretation"]
