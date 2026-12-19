FROM python:3.12-slim
WORKDIR /app
COPY Backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && useradd --create-home manctalk
COPY Backend/server.py .
RUN mkdir -p /app/data && chown manctalk:manctalk /app/data
VOLUME ["/app/data"]
USER manctalk
ENV PORT=8080 PYTHONUNBUFFERED=1
EXPOSE 8080
CMD ["sh", "-c", "exec gunicorn --bind 0.0.0.0:${PORT:-8080} --workers 2 --threads 4 --timeout 25 --access-logfile /dev/null server:app"]
