FROM python:3.12-slim-bookworm

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app
COPY templates ./templates

ENV PORT=8080 \
    BACKEND_URL=http://10.0.2.10:8000 \
    PYTHONUNBUFFERED=1
EXPOSE 8080
CMD ["python", "app/main.py"]
