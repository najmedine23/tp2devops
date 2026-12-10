"""ZAP baseline hook: import the FastAPI OpenAPI description (passive scan only)."""


def zap_started(zap, target):
    """Called by zap-baseline.py once ZAP is running."""
    zap.openapi.import_url(target.rstrip("/") + "/openapi.json")
