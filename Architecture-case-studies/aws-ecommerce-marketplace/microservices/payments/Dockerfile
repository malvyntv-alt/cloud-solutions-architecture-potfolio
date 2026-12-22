FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && useradd --create-home --uid 10001 payments
COPY main.py db.py auth.py start.py ./
EXPOSE 8080
CMD ["python", "start.py"]

USER payments
