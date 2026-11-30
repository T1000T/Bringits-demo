FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /app
COPY main.py .
# Numeric non-root user so Kubernetes can verify runAsNonRoot.
USER 10001
EXPOSE 8080
CMD ["python", "main.py"]
