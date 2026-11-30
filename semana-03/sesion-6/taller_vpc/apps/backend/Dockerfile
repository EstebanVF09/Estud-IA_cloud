FROM python:3.12-slim-bookworm

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app

ENV PORT=8000 \
    PYTHONUNBUFFERED=1
EXPOSE 8000
CMD ["python", "app/main.py"]
