"""
PantryChef - TTS Service
Primary:  gTTS (Google Text-to-Speech, requires internet)
Fallback: pyttsx3 (offline, requires espeak on Linux)
Dev:      edge-tts (Microsoft, free, high quality, async-native)

Fixes applied:
  - asyncio.get_event_loop() replaced with asyncio.get_running_loop()
  - pyttsx3 run in subprocess to avoid eventloop/threading conflicts
  - Robust error handling with per-engine fallback chain
  - Audio file validated after write (non-zero size check)
  - Path-safe filename generation
"""
import asyncio
import hashlib
import logging
import os
import re
from typing import Optional

from app.core.config import settings

logger = logging.getLogger(__name__)

# Maximum characters sent to TTS in one call (avoids timeouts on very long text)
TTS_MAX_CHARS = 3000


class TTSService:
    def __init__(self):
        self.output_dir = settings.TTS_OUTPUT_DIR
        os.makedirs(self.output_dir, exist_ok=True)
        self.engine = self._detect_engine()

    # ── Engine detection ────────────────────────────────────────

    def _detect_engine(self) -> str:
        for engine, check in [
            ("edge_tts", self._check_edge_tts),
            ("gtts",     self._check_gtts),
            ("pyttsx3",  self._check_pyttsx3),
        ]:
            if check():
                logger.info(f"✅ TTS engine: {engine}")
                return engine
        logger.warning("⚠️  No TTS engine found — audio will be silent placeholder")
        return "mock"

    def _check_edge_tts(self) -> bool:
        try:
            import edge_tts  # noqa: F401
            return True
        except ImportError:
            return False

    def _check_gtts(self) -> bool:
        try:
            import gtts  # noqa: F401
            return True
        except ImportError:
            return False

    def _check_pyttsx3(self) -> bool:
        try:
            import pyttsx3  # noqa: F401
            return True
        except ImportError:
            return False

    # ── Public API ──────────────────────────────────────────────

    async def generate_audio(self, text: str, session_id: str) -> Optional[str]:
        """
        Generate TTS audio, return absolute path to .mp3 file.
        Returns None only if every engine fails AND mock also fails.
        Results are cached by content hash.
        """
        text = self._sanitize_text(text)
        cache_key = hashlib.md5(text.encode()).hexdigest()[:16]
        # Filename: only alphanumeric + underscore — safe on all OSes
        safe_sid = re.sub(r"[^a-zA-Z0-9]", "_", session_id)
        filename  = f"recipe_{safe_sid}_{cache_key}.mp3"
        filepath  = os.path.join(self.output_dir, filename)

        if os.path.exists(filepath) and os.path.getsize(filepath) > 200:
            logger.info(f"TTS cache hit: {filename}")
            return filepath

        # Try primary engine, fall through on failure
        result = None
        if self.engine == "edge_tts":
            result = await self._edge_tts_generate(text, filepath)
        if result is None and self.engine in ("gtts", "edge_tts"):
            result = await self._gtts_generate(text, filepath)
        if result is None:
            result = await self._pyttsx3_generate(text, filepath)
        if result is None:
            result = self._mock_generate(filepath)

        return result

    # ── Engines ─────────────────────────────────────────────────

    async def _edge_tts_generate(self, text: str, filepath: str) -> Optional[str]:
        """
        edge-tts: Microsoft Azure voices, free, async-native, high quality.
        Install: pip install edge-tts
        """
        try:
            import edge_tts
            communicate = edge_tts.Communicate(text, voice="en-US-JennyNeural")
            await communicate.save(filepath)
            if self._valid_audio(filepath):
                logger.info(f"✅ edge-tts generated: {filepath}")
                return filepath
            logger.warning("edge-tts wrote empty file")
        except Exception as exc:
            logger.warning(f"edge-tts failed: {exc}")
        return None

    async def _gtts_generate(self, text: str, filepath: str) -> Optional[str]:
        """
        gTTS: Google Translate TTS.  Synchronous — runs in thread-pool executor
        so it never blocks the async event loop.
        """
        try:
            from gtts import gTTS

            def _blocking():
                tts = gTTS(text=text, lang=settings.TTS_LANGUAGE, slow=False)
                tts.save(filepath)

            loop = asyncio.get_running_loop()   # ← correct in Python 3.10+
            await loop.run_in_executor(None, _blocking)

            if self._valid_audio(filepath):
                logger.info(f"✅ gTTS generated: {filepath}")
                return filepath
            logger.warning("gTTS wrote empty file")
        except Exception as exc:
            logger.warning(f"gTTS failed: {exc}")
        return None

    async def _pyttsx3_generate(self, text: str, filepath: str) -> Optional[str]:
        """
        pyttsx3: offline, uses espeak/SAPI/nsss depending on OS.
        Runs in a subprocess to avoid the well-known pyttsx3 ↔ asyncio
        threading deadlock when called from an async context.
        """
        try:
            script = (
                "import pyttsx3, sys\n"
                "e = pyttsx3.init()\n"
                "e.setProperty('rate', 145)\n"
                "e.setProperty('volume', 0.95)\n"
                f"e.save_to_file({text!r}, {filepath!r})\n"
                "e.runAndWait()\n"
            )
            proc = await asyncio.create_subprocess_exec(
                "python", "-c", script,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE,
            )
            _, stderr = await asyncio.wait_for(proc.communicate(), timeout=60)
            if proc.returncode == 0 and self._valid_audio(filepath):
                logger.info(f"✅ pyttsx3 generated: {filepath}")
                return filepath
            logger.warning(f"pyttsx3 subprocess error: {stderr.decode()[:200]}")
        except asyncio.TimeoutError:
            logger.warning("pyttsx3 timed out after 60s")
        except Exception as exc:
            logger.warning(f"pyttsx3 failed: {exc}")
        return None

    def _mock_generate(self, filepath: str) -> str:
        """
        Writes a minimal but valid MP3 silence frame so audio players
        don't reject the file outright.
        """
        # 1 frame of MPEG1 Layer3 silence (128kbps, 44100Hz, stereo)
        silence = (
            b"\xff\xfb\x90\x00"   # sync word + header
            + b"\x00" * 413        # silent payload (1 frame)
        )
        try:
            with open(filepath, "wb") as fh:
                fh.write(silence)
            logger.info(f"🎭 Mock TTS placeholder: {filepath}")
        except OSError as exc:
            logger.error(f"Cannot write mock audio: {exc}")
            return None
        return filepath

    # ── Helpers ─────────────────────────────────────────────────

    @staticmethod
    def _sanitize_text(text: str) -> str:
        """Trim to TTS_MAX_CHARS and strip problematic Unicode."""
        text = text.strip()
        # Remove null bytes and control characters (breaks some TTS engines)
        text = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", " ", text)
        if len(text) > TTS_MAX_CHARS:
            # Cut at a sentence boundary if possible
            cut = text[:TTS_MAX_CHARS]
            last_period = cut.rfind(".")
            text = cut[:last_period + 1] if last_period > TTS_MAX_CHARS * 0.7 else cut
            logger.info(f"TTS text truncated to {len(text)} chars")
        return text

    @staticmethod
    def _valid_audio(filepath: str) -> bool:
        """Return True if file exists and is larger than a trivial stub."""
        return os.path.exists(filepath) and os.path.getsize(filepath) > 200

    def cleanup_old_files(self, max_files: int = 100):
        """Remove oldest TTS files once the cache grows too large."""
        try:
            files = sorted(
                [os.path.join(self.output_dir, f) for f in os.listdir(self.output_dir)
                 if f.endswith(".mp3")],
                key=os.path.getmtime,
            )
            for old in files[: max(0, len(files) - max_files)]:
                os.remove(old)
                logger.info(f"Cleaned TTS cache: {old}")
        except OSError as exc:
            logger.warning(f"TTS cleanup failed: {exc}")
