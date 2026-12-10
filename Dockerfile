FROM python:3.12-slim

WORKDIR /app

# Install exactly the versions recorded in uv.lock (the file Trivy scans).
COPY pyproject.toml uv.lock ./
RUN pip install --no-cache-dir uv==0.9.* \
    && uv export --frozen --no-hashes --no-emit-project -o /tmp/requirements.txt \
    && pip install --no-cache-dir -r /tmp/requirements.txt \
    && useradd --create-home --uid 10001 appuser

COPY main.py ./
USER appuser
EXPOSE 8000
HEALTHCHECK CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/')"
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
